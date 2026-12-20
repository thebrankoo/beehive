#!/bin/sh
# Test for the waggle helper (hive/skills/buzz/waggle.sh).
# Drives start, end, say, event and watch against flight folders in a temp folder.
# Usage: sh tests/waggle-test.sh   (exits non-zero when any case fails)
# Set WAGGLE=<path> to test another copy of the helper.

ROOT=$(cd "$(dirname "$0")/.." && pwd)
WAGGLE=${WAGGLE:-"$ROOT/hive/skills/buzz/waggle.sh"}
SH=sh
T=$(mktemp -d "${TMPDIR:-/tmp}/waggle-test.XXXXXX")
T=$(cd "$T" && pwd -P)
FAILS=0
CASES=0

cleanup() { rm -rf "$T"; }
trap cleanup EXIT INT TERM

waggle() { "$SH" "$WAGGLE" "$@"; }

fail() { echo "  FAIL: $*"; FAILS=$((FAILS + 1)); }

begin() { CASES=$((CASES + 1)); echo "case: $*"; }

expect_has() {
  case "$1" in
    *"$2"*) ;;
    *) fail "$3: expected to find [$2] in:"; printf '%s\n' "$1" | sed 's/^/    | /' ;;
  esac
}

expect_lacks() {
  case "$1" in
    *"$2"*) fail "$3: did not expect [$2] in:"; printf '%s\n' "$1" | sed 's/^/    | /' ;;
    *) ;;
  esac
}

expect_eq() {
  if [ "$1" != "$2" ]; then fail "$3: expected [$2], got [$1]"; fi
}

lines() { if [ -f "$1" ]; then wc -l < "$1" | tr -d ' '; else echo 0; fi; }

# ---------------------------------------------------------------------------

begin "nothing is written outside an open run"
F="$T/none/flights/X-1"
waggle say "$F" s1 "hello"; expect_eq "$?" 0 "say exit status"
waggle event "$F" s1 sent cell=C1 attempt=1 role=worker; expect_eq "$?" 0 "event exit status"
waggle end "$F" s1; expect_eq "$?" 0 "end exit status"
if [ -e "$F/waggle.jsonl" ]; then fail "a log was written without a run"; fi
mkdir -p "$F"
waggle say "$F" s1 "hello"
if [ -e "$F/waggle.jsonl" ]; then fail "a log was written in an existing folder without a run"; fi
waggle start "$F" s1 X-1 >/dev/null
waggle end "$F" s1 passed
before=$(lines "$F/waggle.jsonl")
waggle say "$F" s1 "after the end"
waggle event "$F" s1 capped cell=C1
expect_eq "$(lines "$F/waggle.jsonl")" "$before" "log lines after the run ended"

# ---------------------------------------------------------------------------

begin "another session id is ignored"
F="$T/session/flights/X-2"
waggle start "$F" sess-one X-2 >/dev/null
waggle say "$F" sess-two "not mine"; expect_eq "$?" 0 "say exit status"
waggle event "$F" sess-two stung cell=C1 by=guard
waggle end "$F" sess-two
expect_eq "$(lines "$F/waggle.jsonl")" 1 "only the start line"
[ -f "$F/waggle.open" ] || fail "another session closed the run"
waggle say "$F" sess-one "mine"
expect_eq "$(lines "$F/waggle.jsonl")" 2 "own session writes"
OUT=$(waggle start "$F" 'bad id' X-2 2>&1); expect_eq "$?" 2 "start with a bad session id"

# ---------------------------------------------------------------------------

begin "text is cut at 200 characters"
F="$T/cut/flights/X-3"
waggle start "$F" s3 X-3 >/dev/null
LONG=$(awk 'BEGIN { for (i = 0; i < 300; i++) printf "a" }')
waggle say "$F" s3 "$LONG" cell=C1
waggle event "$F" s3 stung cell=C1 by=inspector reason="$LONG"
SAID=$(grep '"kind":"said"' "$F/waggle.jsonl")
A200=$(awk 'BEGIN { for (i = 0; i < 200; i++) printf "a" }')
expect_has "$SAID" "\"text\":\"$A200\"" "said text is 200 characters"
expect_lacks "$SAID" "${A200}a" "said text has no 201st character"
STUNG=$(grep '"kind":"stung"' "$F/waggle.jsonl")
expect_has "$STUNG" "\"reason\":\"$A200\"" "reason is 200 characters"
expect_lacks "$STUNG" "${A200}a" "reason has no 201st character"

# ---------------------------------------------------------------------------

begin "no prompt, command text or output has a field to go in"
F="$T/priv/flights/X-4"
waggle start "$F" s4 X-4 >/dev/null
before=$(lines "$F/waggle.jsonl")
for field in prompt command cmd output stdout stderr content code diff; do
  OUT=$(waggle event "$F" s4 step cell=C1 what="ran a command" "$field=SECRET-TEXT" 2>&1); STATUS=$?
  expect_eq "$STATUS" 2 "field $field exit status"
  expect_has "$OUT" "not allowed" "field $field message"
done
OUT=$(waggle event "$F" s4 step "SECRET-TEXT" 2>&1); expect_eq "$?" 2 "bare text exit status"
OUT=$(waggle event "$F" s4 nonsense cell=C1 2>&1); expect_eq "$?" 2 "unknown kind exit status"
OUT=$(waggle event "$F" s4 step writer=intruder 2>&1); expect_eq "$?" 2 "unknown writer exit status"
expect_eq "$(lines "$F/waggle.jsonl")" "$before" "nothing written for rejected input"
expect_lacks "$(cat "$F/waggle.jsonl")" "SECRET-TEXT" "log"

# ---------------------------------------------------------------------------

begin "every waggle is one line, quotes and control characters are escaped"
F="$T/esc/flights/X-5"
waggle start "$F" s5 X-5 >/dev/null
waggle say "$F" s5 'she said "hi" \ and
then a new line	and a tab' cell=C1 attempt=2
expect_eq "$(lines "$F/waggle.jsonl")" 2 "two lines"
LINE=$(tail -n 1 "$F/waggle.jsonl")
expect_has "$LINE" '"text":"she said \"hi\" \\ and then a new line and a tab"' "escaped text"
expect_has "$LINE" '"attempt":2' "attempt is a number"
expect_has "$LINE" '"writer":"bee"' "say is written by a bee"
if printf '%s' "$LINE" | LC_ALL=C grep -q '[[:cntrl:]]'; then fail "a control character is in the line"; fi
OUT=$(waggle watch "$F" --once)
expect_has "$OUT" 'she said "hi" \ and then a new line and a tab' "watch shows the text unescaped"

# ---------------------------------------------------------------------------

begin "a re-run adds a new numbered run to the same log"
F="$T/rerun/flights/X-6"
OUT=$(waggle start "$F" s6 X-6)
expect_eq "$OUT" "RUN 1" "first run"
waggle say "$F" s6 "first"
waggle end "$F" s6 passed
OUT=$(waggle start "$F" s6b X-6 swarm=3)
expect_eq "$OUT" "RUN 2" "second run"
waggle say "$F" s6 "old session, ignored"
waggle say "$F" s6b "second"
waggle end "$F" s6b failed
OUT=$(waggle start "$F" s6c X-6)
expect_eq "$OUT" "RUN 3" "third run"
expect_eq "$(grep -c '"run":1,' "$F/waggle.jsonl")" 3 "run 1 lines"
expect_eq "$(grep -c '"run":2,' "$F/waggle.jsonl")" 3 "run 2 lines"
expect_eq "$(grep -c '"run":3,' "$F/waggle.jsonl")" 1 "run 3 lines"
expect_has "$(grep '"run":2,' "$F/waggle.jsonl" | head -n 1)" '"swarm":3' "start options"
expect_has "$(cat "$F/waggle.jsonl")" '"first"' "run 1 kept"
# A run left open by a crash is replaced by the next start, and has no end line.
waggle start "$F" s6d X-6 >/dev/null
OUT=$(waggle watch "$F" --run 3 --once)
expect_has "$OUT" "run 3 did not finish" "a run with no end line"

# ---------------------------------------------------------------------------

begin "all 13 waggle kinds can be written and are shown by watch"
F="$T/kinds/flights/X-7"
waggle start "$F" s7 X-7 swarm=1 guards=yes >/dev/null
waggle event "$F" s7 sent writer=hook cell=C1 attempt=1 role=worker model=sonnet effort=medium royal_jelly=no bee=a1b2c3
waggle event "$F" s7 step writer=hook cell=C1 attempt=1 role=worker what=edited path=calc.py
waggle event "$F" s7 reported writer=hook cell=C1 attempt=1 role=worker verdict=DONE summary="added add()" effort=medium duration=42
waggle say "$F" s7 "I will add the function first" cell=C1 attempt=1 role=worker
waggle event "$F" s7 receipt cell=C1 attempt=1 verdict="MATCH PASS" next="no guard bee"
waggle event "$F" s7 stung cell=C1 attempt=1 by=guard guard=test exit=1 reason="test failed"
waggle event "$F" s7 capped cell=C1 attempt=2 commit=abc1234
waggle event "$F" s7 redone cell=C2 attempt=2 reason="cherry-pick conflict" with=C1 files=calc.py
waggle event "$F" s7 dead cell=C3 reason="three stings"
waggle event "$F" s7 reused names=build,test from=C2
waggle event "$F" s7 graded risk=LOW reason="small diff"
waggle event "$F" s7 usage bee=a1b2c3 tokens=18000 tool_uses=7 duration=42
waggle end "$F" s7 passed
expect_eq "$(lines "$F/waggle.jsonl")" 14 "log lines (start, 12 kinds, end)"
for kind in sent step reported said flight receipt stung capped redone dead reused graded usage; do
  expect_has "$(cat "$F/waggle.jsonl")" "\"kind\":\"$kind\"" "kind $kind in the log"
done
expect_has "$(grep '"kind":"sent"' "$F/waggle.jsonl")" '"writer":"hook"' "writer hook"
expect_has "$(grep '"kind":"usage"' "$F/waggle.jsonl")" '"tokens":18000' "tokens as a number"
OUT=$(waggle watch "$F")
for kind in sent step reported said flight receipt stung capped redone dead reused graded usage; do
  expect_has "$OUT" " $kind " "watch shows kind $kind"
done
expect_eq "$(printf '%s\n' "$OUT" | wc -l | tr -d ' ')" 16 "watch lines (header, 14 waggles, footer)"

# ---------------------------------------------------------------------------

begin "watch prints one readable line per waggle, newest run by default"
F="$T/watch/flights/X-8"
waggle start "$F" w1 X-8 >/dev/null
waggle event "$F" w1 sent cell=C1 attempt=1 role=worker model=sonnet
waggle end "$F" w1 passed
waggle start "$F" w2 X-8 >/dev/null
waggle event "$F" w2 stung cell=C2 attempt=3 by=inspector reason="missing docstring"
waggle end "$F" w2 failed
OUT=$(waggle watch "$F"); STATUS=$?
expect_eq "$STATUS" 0 "watch on a finished log"
expect_has "$OUT" "flight X-8, run 2" "header names flight and run"
expect_has "$OUT" "stung" "newest run line"
expect_has "$OUT" "C2 a3 | by=inspector  reason=missing docstring" "readable fields"
expect_lacks "$OUT" "sent" "the first run is not shown"
expect_has "$OUT" "run 2 ended" "footer"
OUT=$(waggle watch "$F" --run 1)
expect_has "$OUT" "flight X-8, run 1" "header for run 1"
expect_has "$OUT" "C1 a1 worker | model=sonnet" "run 1 line"
expect_lacks "$OUT" "stung" "run 2 is not shown"
OUT=$(waggle watch "$F" --run 9 2>&1); expect_eq "$?" 2 "a run that is not in the log"
# Flower id and no argument resolve against the project's flights folder.
P="$T/watch-project"
mkdir -p "$P/.beehive/flights"
cp -R "$T/watch/flights/X-8" "$P/.beehive/flights/X-8"
OUT=$(cd "$P" && waggle watch X-8)
expect_has "$OUT" "flight X-8, run 2" "watch by flower id"
OUT=$(cd "$P" && waggle watch)
expect_has "$OUT" "flight X-8, run 2" "watch with no argument takes the newest flight"
OUT=$(cd "$T" && waggle watch NOPE 2>&1); expect_eq "$?" 2 "unknown flower"

# ---------------------------------------------------------------------------

begin "watch follows an open run until it ends"
F="$T/follow/flights/X-9"
waggle start "$F" f1 X-9 >/dev/null
waggle say "$F" f1 "before watch"
OUT=$(waggle watch "$F" --once)
expect_has "$OUT" "before watch" "line before the follow"
expect_has "$OUT" "run 1 is still open" "once on an open run"
waggle watch "$F" > "$T/follow.out" 2>&1 &
WPID=$!
sleep 2
waggle say "$F" f1 "while watching"
waggle end "$F" f1 passed
_i=0
while kill -0 "$WPID" 2>/dev/null && [ $_i -lt 15 ]; do sleep 1; _i=$((_i + 1)); done
if kill -0 "$WPID" 2>/dev/null; then
  kill "$WPID" 2>/dev/null
  fail "watch did not stop after the run ended"
fi
OUT=$(cat "$T/follow.out")
expect_has "$OUT" "while watching" "line written during the watch"
expect_has "$OUT" "run 1 ended" "footer after the end"

# ---------------------------------------------------------------------------

echo
if [ "$FAILS" -eq 0 ]; then
  echo "waggle helper: $CASES cases passed"
  exit 0
fi
echo "waggle helper: $FAILS failed checks in $CASES cases"
exit 1
