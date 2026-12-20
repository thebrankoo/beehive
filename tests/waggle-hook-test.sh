#!/bin/sh
# Test for the waggle hook (hive/hooks/waggle-hook.sh).
# Feeds it hook input shaped like the real payloads of Claude Code (field names and
# order captured from a headless run, paths and ids scrubbed) and checks the waggle
# log and the terminal output. Uses the waggle helper to open the run.
# Usage: sh tests/waggle-hook-test.sh   (exits non-zero when any case fails)

ROOT=$(cd "$(dirname "$0")/.." && pwd)
HOOK=${HOOK:-"$ROOT/hive/hooks/waggle-hook.sh"}
WAGGLE="$ROOT/hive/skills/buzz/waggle.sh"
T=$(mktemp -d "${TMPDIR:-/tmp}/waggle-hook-test.XXXXXX")
T=$(cd "$T" && pwd -P)
FAILS=0
CASES=0
trap 'rm -rf "$T"' EXIT INT TERM

fail() { echo "  FAIL: $*"; FAILS=$((FAILS + 1)); }
begin() { CASES=$((CASES + 1)); echo "case: $*"; }
expect_has() { case "$1" in *"$2"*) ;; *) fail "$3: expected [$2] in:"; printf '%s\n' "$1" | sed 's/^/    | /' ;; esac; }
expect_lacks() { case "$1" in *"$2"*) fail "$3: did not expect [$2] in:"; printf '%s\n' "$1" | sed 's/^/    | /' ;; *) ;; esac; }
expect_eq() { [ "$1" = "$2" ] || fail "$3: expected [$2], got [$1]"; }
lines() { if [ -f "$1" ]; then wc -l < "$1" | tr -d ' '; else echo 0; fi; }

# Fresh project with a flight folder and an open run for session S1.
setup() {
  P="$T/p$CASES"
  F="$P/.beehive/flights/X-1"
  mkdir -p "$F"
  sh "$WAGGLE" start "$F" S1 X-1 >/dev/null
  LOG="$F/waggle.jsonl"
}

# hook <json>: runs the hook as Claude Code does (project folder variable set, working
# folder = the flight folder, input on stdin). Sets OUT.
hook() {
  OUT=$(cd "$F" && printf '%s' "$1" | CLAUDE_PROJECT_DIR="$P" CLAUDE_PLUGIN_ROOT="$ROOT/hive" sh "$HOOK"; echo "exit=$?")
}

# Payload builders. $1 session, $2 agent id (empty for the Queen), $3 agent type.
head_json() {
  _a=
  [ -z "$2" ] || _a="\"agent_id\":\"$2\",\"agent_type\":\"$3\","
  printf '{"session_id":"%s","transcript_path":"/x/t.jsonl","cwd":"/x/work","prompt_id":"p1","permission_mode":"default",%s' "$1" "$_a"
}
queen_pre() { # session, prompt text (JSON-escaped), subagent type, model
  printf '%s"effort":{"level":"medium"},"hook_event_name":"PreToolUse","tool_name":"Agent","tool_input":{"description":"send a bee","prompt":"%s","subagent_type":"%s","model":"%s","run_in_background":false},"tool_use_id":"toolu_01AAA"}' "$(head_json "$1" "" "")" "$2" "$3" "$4"
}
start_json() { printf '%s"hook_event_name":"SubagentStart"}' "$(head_json "$1" "$2" "$3")"; }
tool_pre() { # session, id, type, tool, tool_input json
  printf '%s"effort":{"level":"high"},"hook_event_name":"PreToolUse","tool_name":"%s","tool_input":%s,"tool_use_id":"toolu_01BBB"}' "$(head_json "$1" "$2" "$3")" "$4" "$5"
}
tool_post() { # session, id, type, tool, tool_input json, response json
  printf '%s"effort":{"level":"high"},"hook_event_name":"PostToolUse","tool_name":"%s","tool_input":%s,"tool_response":%s,"tool_use_id":"toolu_01BBB"}' "$(head_json "$1" "$2" "$3")" "$4" "$5" "$6"
}
stop_json() { # session, id, type, last message (JSON-escaped)
  printf '%s"effort":{"level":"high"},"hook_event_name":"SubagentStop","stop_hook_active":false,"last_assistant_message":"%s","background_tasks":[],"session_crons":[]}' "$(head_json "$1" "$2" "$3")" "$4"
}

BEE=beehive:bee-worker
ID=a1b2c3d4e5f60718

# ---------------------------------------------------------------------------

begin "a full bee run is tagged with the cell and attempt from the Waggle line"
setup
hook "$(queen_pre S1 'Waggle: C2 a1\nSECRET-PROMPT-TEXT do the thing' $BEE sonnet)"
expect_has "$OUT" '"systemMessage":"waggle sent: C2 a1 worker (sonnet)"' "sent line in the terminal"
expect_has "$OUT" "exit=0" "exit status"
hook "$(start_json S1 $ID $BEE)"
hook "$(tool_pre S1 $ID $BEE Read '{"file_path":"/x/a.py"}')"
hook "$(tool_pre S1 $ID $BEE Read '{"file_path":"/x/b.py"}')"
hook "$(tool_pre S1 $ID $BEE Grep '{"pattern":"SECRET-PATTERN"}')"
hook "$(tool_pre S1 $ID $BEE Edit '{"file_path":"/x/calc.py","old_string":"SECRET-OLD","new_string":"SECRET-NEW"}')"
hook "$(tool_pre S1 $ID $BEE Bash '{"command":"echo SECRET-COMMAND"}')"
hook "$(tool_pre S1 $ID $BEE Bash '{"command":"sh /p/guard-runner.sh start /w /g /l /r"}')"
hook "$(tool_pre S1 $ID $BEE Bash '{"command":"sh /p/guard-runner.sh wait /r"}')"
hook "$(tool_post S1 $ID $BEE Bash '{"command":"sh /p/guard-runner.sh wait /r"}' '{"stdout":"PASS SECRET-OUTPUT","stderr":""}')"
hook "$(stop_json S1 $ID $BEE 'STATUS: DONE\n\nSECRET-REPORT-BODY')"
LOGTXT=$(cat "$LOG")
expect_has "$LOGTXT" '"kind":"sent","writer":"hook","role":"worker","bee":"'$ID'","cell":"C2","attempt":1' "sent waggle"
expect_has "$LOGTXT" '"kind":"step","writer":"hook","role":"worker","bee":"'$ID'","cell":"C2","attempt":1,"what":"read","count":3' "reads collapse into one"
expect_has "$LOGTXT" '"what":"edited","path":"/x/calc.py"' "edit milestone with path"
expect_has "$LOGTXT" '"what":"ran a command"' "other command"
expect_has "$LOGTXT" '"what":"guard run started"' "guard run started"
expect_has "$LOGTXT" '"what":"guard run finished"' "guard run finished"
expect_has "$LOGTXT" '"kind":"reported","writer":"hook","role":"worker","bee":"'$ID'","cell":"C2","attempt":1,"verdict":"DONE","effort":"high","duration":' "reported waggle"
expect_eq "$(printf '%s\n' "$LOGTXT" | grep -c '"what":"read"')" 1 "one read milestone"
expect_eq "$(printf '%s\n' "$LOGTXT" | grep -c '"what":"ran a command"')" 1 "one plain command milestone"
expect_lacks "$LOGTXT" SECRET "nothing from a prompt, command, pattern, edit or output"
expect_lacks "$LOGTXT" echo "command text"

begin "reads before the stop are flushed once at the end"
setup
hook "$(queen_pre S1 'Waggle: C1 a1' $BEE sonnet)"
hook "$(start_json S1 $ID $BEE)"
hook "$(tool_pre S1 $ID $BEE Read '{"file_path":"/x/a.py"}')"
hook "$(tool_pre S1 $ID $BEE Read '{"file_path":"/x/b.py"}')"
hook "$(stop_json S1 $ID $BEE 'STATUS: BLOCKED')"
LOGTXT=$(cat "$LOG")
expect_has "$LOGTXT" '"what":"read","count":2' "flush on stop"
expect_has "$LOGTXT" '"verdict":"BLOCKED"' "verdict"

begin "a guard wait that is still RUNNING is not a milestone; only runner calls get a Bash milestone"
setup
hook "$(queen_pre S1 'Waggle: C1 a1' beehive:bee-guard haiku)"
hook "$(start_json S1 $ID beehive:bee-guard)"
hook "$(tool_post S1 $ID beehive:bee-guard Bash '{"command":"sh /p/guard-runner.sh wait /r"}' '{"stdout":"RUNNING"}')"
expect_lacks "$(cat "$LOG")" "guard run finished" "RUNNING wait"
hook "$(tool_pre S1 $ID beehive:bee-guard Bash '{"command":"cat /etc/passwd | head"}')"
expect_has "$(cat "$LOG")" '"what":"ran a command"' "plain command"
expect_lacks "$(cat "$LOG")" passwd "command text"

begin "a missing Waggle line gives an untagged bee run and no failure"
setup
hook "$(queen_pre S1 'Please do the work, no header' $BEE sonnet)"
expect_has "$OUT" '"systemMessage":"waggle sent: worker (sonnet)"' "sent line without tag"
expect_has "$OUT" "exit=0" "exit status"
hook "$(start_json S1 $ID $BEE)"
hook "$(tool_pre S1 $ID $BEE Edit '{"file_path":"/x/calc.py"}')"
hook "$(stop_json S1 $ID $BEE 'STATUS: DONE')"
LOGTXT=$(cat "$LOG")
expect_has "$LOGTXT" '"kind":"sent","writer":"hook","role":"worker","bee":"'$ID'","model":"sonnet"' "untagged sent"
expect_lacks "$(printf '%s\n' "$LOGTXT" | grep '"kind":"sent"')" '"cell"' "no cell on an untagged sent"
expect_has "$LOGTXT" '"kind":"reported"' "reported without tag"
expect_has "$OUT" "exit=0" "exit status"

begin "scout, harvest and grader headers carry no cell"
setup
hook "$(queen_pre S1 'Waggle: harvest\nrest' beehive:bee-inspector opus)"
hook "$(start_json S1 $ID beehive:bee-inspector)"
expect_has "$OUT" "exit=0" "exit status"
expect_lacks "$(grep '"kind":"sent"' "$LOG")" '"cell"' "harvest has no cell"

begin "other sessions, ended runs and runs that are not open write nothing"
setup
hook "$(queen_pre S2 'Waggle: C1 a1' $BEE sonnet)"
expect_eq "$OUT" "exit=0" "another session: no output"
hook "$(start_json S2 $ID $BEE)"
hook "$(tool_pre S2 $ID $BEE Edit '{"file_path":"/x/calc.py"}')"
hook "$(stop_json S2 $ID $BEE 'STATUS: DONE')"
expect_eq "$(lines "$LOG")" 1 "only the flight start line after another session"
sh "$WAGGLE" end "$F" S1 passed
BEFORE=$(lines "$LOG")
hook "$(queen_pre S1 'Waggle: C1 a1' $BEE sonnet)"
expect_eq "$OUT" "exit=0" "ended run: no output"
hook "$(start_json S1 $ID $BEE)"
hook "$(stop_json S1 $ID $BEE 'STATUS: DONE')"
expect_eq "$(lines "$LOG")" "$BEFORE" "lines after the run ended"
P2="$T/never"; mkdir -p "$P2/.beehive/flights/Y-1"
OUT=$(cd "$P2/.beehive/flights/Y-1" && printf '%s' "$(start_json S1 $ID $BEE)" | CLAUDE_PROJECT_DIR="$P2" sh "$HOOK"; echo "exit=$?")
if [ -e "$P2/.beehive/flights/Y-1/waggle.jsonl" ] || [ -e "$P2/.beehive/flights/Y-1/waggle.hook" ]; then fail "wrote into a flight with no open run"; fi
OUT=$(printf '%s' "$(start_json S1 $ID $BEE)" | env -u CLAUDE_PROJECT_DIR sh "$HOOK"; echo "exit=$?")
expect_eq "$OUT" "exit=0" "no project folder variable"

begin "non-bee agents and the Queen's other calls write nothing"
setup
hook "$(queen_pre S1 'Waggle: C1 a1' general-purpose sonnet)"
expect_eq "$OUT" "exit=0" "non-bee Agent call: no output"
hook "$(start_json S1 ffff0000ffff0000 general-purpose)"
hook "$(tool_pre S1 ffff0000ffff0000 general-purpose Edit '{"file_path":"/x/a.py"}')"
hook "$(stop_json S1 ffff0000ffff0000 general-purpose 'STATUS: DONE')"
hook "$(tool_pre S1 "" "" Edit '{"file_path":"/x/a.py"}')"
hook "$(tool_pre S1 "" "" Bash '{"command":"ls"}')"
expect_eq "$(lines "$LOG")" 1 "only the flight start line"
if [ -d "$F/waggle.hook" ] && [ -n "$(ls "$F/waggle.hook" 2>/dev/null)" ]; then fail "state left for a non-bee"; fi

begin "text is capped at 200 characters"
setup
hook "$(queen_pre S1 'Waggle: C1 a1' $BEE sonnet)"
hook "$(start_json S1 $ID $BEE)"
LONG=$(printf 'd%.0s' $(seq 1 400))
hook "$(tool_pre S1 $ID $BEE Edit '{"file_path":"/'$LONG'/calc.py"}')"
hook "$(stop_json S1 $ID $BEE "STATUS: $(printf 'x%.0s' $(seq 1 400))")"
PATHLEN=$(sed -n 's/.*"path":"\([^"]*\)".*/\1/p' "$LOG" | awk '{ print length($0) }')
expect_eq "$PATHLEN" 200 "path length"
VLEN=$(sed -n 's/.*"verdict":"\([^"]*\)".*/\1/p' "$LOG" | awk '{ print length($0) }')
expect_eq "$VLEN" 200 "verdict length"

begin "the call is paired with the bee by role, oldest first, so two bees of different roles at once keep their own tags"
setup
hook "$(queen_pre S1 'Waggle: harvest' beehive:bee-guard haiku)"
hook "$(queen_pre S1 'Waggle: harvest' beehive:bee-inspector sonnet)"
hook "$(start_json S1 aaaa1111aaaa1111 beehive:bee-inspector)"
hook "$(start_json S1 bbbb2222bbbb2222 beehive:bee-guard)"
expect_has "$(grep 'aaaa1111aaaa1111' "$LOG")" '"role":"inspector"' "inspector id"
expect_has "$(grep 'aaaa1111aaaa1111' "$LOG")" '"model":"sonnet"' "inspector model"
expect_has "$(grep 'bbbb2222bbbb2222' "$LOG")" '"model":"haiku"' "guard model"

echo
echo "$CASES cases, $FAILS failures"
[ "$FAILS" -eq 0 ]
