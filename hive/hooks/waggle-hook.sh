#!/bin/sh
# Beehive waggle hook. One script for every hook event of the plugin: it writes the
# facts about each bee run (sent, step, reported) to the flight's waggle log through
# the waggle helper, and prints the "sent" line in the main terminal when the Queen
# sends a bee. Needs only a POSIX sh, awk and standard tools (no jq, no Python).
#
# Rules it keeps:
# - Does nothing unless a run is open for the session that fired the hook (the open
#   run is found through $CLAUDE_PROJECT_DIR, never the hook's working folder), so
#   other sessions and anything outside a flight leave no trace.
# - Acts only for agents whose type starts with `beehive:bee-`.
# - Reads only the first line of the Queen's bee prompt (the `Waggle:` line). A prompt,
#   a command, a command output or file content never reaches the log: a tool
#   milestone is the tool kind and a path; a Bash call is only a guard run started or
#   finished (the guard runner was called) or "ran a command".
# - Never fails a hook: every problem ends in exit 0 and no output.
#
# Join of a bee to its cell: the Queen's Agent call (PreToolUse) carries the prompt;
# SubagentStart marks the start and carries the bee id (agent_id). The call is paired
# with the oldest pending call of the same agent type. Every hook inside the bee
# carries the bee id, so its milestones get the cell and attempt. State between hook
# calls is in <flight folder>/waggle.hook/.
#
# State files and the hook input are read with awk (see jfields): no JSON library.

set -u

PAYLOAD=$(cat 2>/dev/null) || exit 0
[ -n "$PAYLOAD" ] || exit 0
[ -n "${CLAUDE_PROJECT_DIR:-}" ] || exit 0

HERE=$(cd "$(dirname "$0")" 2>/dev/null && pwd) || exit 0
WAGGLE=$HERE/../skills/buzz/waggle.sh
[ -f "$WAGGLE" ] || exit 0

# jfields <key>...: prints key=value for the first string value of each key found in
# the hook input (`"key":"value"`). A key inside a text can only appear escaped
# (\"key\":), so it never matches. Decodes \" and \; a \n becomes the byte 001.
jfields() {
  printf '%s' "$PAYLOAD" | awk -v keys="$*" '
    BEGIN { n = split(keys, K, " ") }
    {
      s = $0
      for (k = 1; k <= n; k++) {
        pat = "\"" K[k] "\":\""
        p = index(s, pat)
        if (p == 0) continue
        i = p + length(pat); out = ""; len = length(s)
        while (i <= len) {
          c = substr(s, i, 1)
          if (c == "\\") {
            d = substr(s, i + 1, 1)
            if (d == "n") out = out "\001"
            else if (d == "t" || d == "r") out = out " "
            else out = out d
            i += 2
          } else if (c == "\"") break
          else { out = out c; i++ }
        }
        print K[k] "=" out
      }
    }'
}

F=$(jfields session_id hook_event_name agent_id agent_type tool_name tool_use_id file_path command model prompt level last_assistant_message)
get() { printf '%s\n' "$F" | sed -n "s/^$1=//p" | head -n 1; }

SESSION=$(get session_id)
case $SESSION in '' | *[!A-Za-z0-9._-]*) exit 0 ;; esac

# The flight folder with an open run for this session.
FLIGHT=
for _o in "$CLAUDE_PROJECT_DIR"/.beehive/flights/*/waggle.open; do
  [ -f "$_o" ] || continue
  if grep -q -x "session=$SESSION" "$_o" 2>/dev/null; then FLIGHT=$(dirname "$_o"); break; fi
done
[ -n "$FLIGHT" ] || exit 0

EVENT=$(get hook_event_name)
AGENT_ID=$(get agent_id)
AGENT_TYPE=$(get agent_type)
TOOL=$(get tool_name)
STATE=$FLIGHT/waggle.hook

PREFIX=beehive:bee-
case $AGENT_TYPE in "$PREFIX"*) ROLE=${AGENT_TYPE#"$PREFIX"} ;; *) ROLE= ;; esac
case $ROLE in *[!a-z]*) ROLE= ;; esac

log() { sh "$WAGGLE" event "$FLIGHT" "$SESSION" "$@" writer=hook >/dev/null 2>&1 || true; }


# header <prompt>: sets CELL and ATTEMPT from the first line of a Queen prompt.
header() {
  CELL= ATTEMPT=
  _line=$(printf '%s' "$1" | tr '\001' '\n' | sed -n '1p')
  case $_line in
    'Waggle:'*)
      for _w in ${_line#Waggle:}; do
        case $_w in
          C[0-9]*) case ${_w#C} in *[!0-9]*) ;; *) CELL=$_w ;; esac ;;
          a[0-9]*) case ${_w#a} in *[!0-9]*) ;; *) ATTEMPT=${_w#a} ;; esac ;;
        esac
      done ;;
  esac
}

now_s() { date +%s; }

# flush_reads <bee id> <tag args...>: writes the one collapsed read milestone.
flush_reads() {
  _rf=$STATE/reads.$1
  [ -f "$_rf" ] || return 0
  _n=$(cat "$_rf" 2>/dev/null)
  rm -f "$_rf"
  [ -n "$_n" ] || return 0
  shift
  log step "$@" what=read count="$_n"
}


# --- the Queen's own Agent call ---------------------------------------------
if [ "$TOOL" = Agent ] && [ -z "$AGENT_ID" ]; then
  # Only for a beehive bee: the type is in the tool input (subagent_type).
  SUB=$(jfields subagent_type | sed -n 's/^subagent_type=//p')
  case $SUB in "$PREFIX"*) ;; *) exit 0 ;; esac
  CALLROLE=${SUB#"$PREFIX"}
  case $CALLROLE in '' | *[!a-z]*) exit 0 ;; esac
  case $EVENT in
    PreToolUse)
      header "$(get prompt)"
      mkdir -p "$STATE" 2>/dev/null || exit 0
      _id=$(get tool_use_id)
      case $_id in '' | *[!A-Za-z0-9_-]*) _id=$(now_s) ;; esac
      # pending call: type, cell, attempt, model, call id (one line, oldest first by name)
      _stamp=$(date +%s)$$
      printf '%s %s %s %s\n' "$CALLROLE" "${CELL:--}" "${ATTEMPT:--}" "$(get model | tr -d ' ')" > "$STATE/pending.$_stamp.$_id" 2>/dev/null
      _msg="sent: ${CELL:+$CELL }${ATTEMPT:+a$ATTEMPT }$CALLROLE"
      _m=$(get model)
      [ -z "$_m" ] || _msg="$_msg ($_m)"
      case $_msg in *[\"\\]*) exit 0 ;; esac
      printf '{"systemMessage":"waggle %s"}\n' "$_msg"
      ;;
  esac
  exit 0
fi

[ -n "$ROLE" ] || exit 0
[ -n "$AGENT_ID" ] || exit 0
case $AGENT_ID in *[!A-Za-z0-9_-]*) exit 0 ;; esac

TAGFILE=$STATE/bee.$AGENT_ID

case $EVENT in
  SubagentStart)
    mkdir -p "$STATE" 2>/dev/null || exit 0
    CELL=- ATTEMPT=- MODEL=
    # oldest pending call of this role
    for _p in "$STATE"/pending.*; do
      [ -f "$_p" ] || continue
      read -r _r _c _a _m < "$_p" || continue
      if [ "$_r" = "$ROLE" ]; then
        CELL=$_c ATTEMPT=$_a MODEL=${_m:-}
        rm -f "$_p"
        break
      fi
    done
    printf '%s %s %s\n' "$CELL" "$ATTEMPT" "$(now_s)" > "$TAGFILE" 2>/dev/null
    set -- role="$ROLE" bee="$AGENT_ID"
    [ "$CELL" = - ] || set -- "$@" cell="$CELL"
    [ "$ATTEMPT" = - ] || set -- "$@" attempt="$ATTEMPT"
    [ -z "$MODEL" ] || set -- "$@" model="$MODEL"
    log sent "$@"
    ;;

  PreToolUse | PostToolUse | PostToolUseFailure)
    [ -f "$TAGFILE" ] || exit 0
    read -r CELL ATTEMPT STARTED < "$TAGFILE" || exit 0
    set -- role="$ROLE" bee="$AGENT_ID"
    [ "$CELL" = - ] || set -- "$@" cell="$CELL"
    [ "$ATTEMPT" = - ] || set -- "$@" attempt="$ATTEMPT"
    case $TOOL in
      Read | Grep | Glob | LS)
        [ "$EVENT" = PreToolUse ] || exit 0
        _n=$(cat "$STATE/reads.$AGENT_ID" 2>/dev/null)
        printf '%s\n' $(( ${_n:-0} + 1 )) > "$STATE/reads.$AGENT_ID" 2>/dev/null
        ;;
      Edit | MultiEdit | Write | NotebookEdit)
        [ "$EVENT" = PreToolUse ] || exit 0
        flush_reads "$AGENT_ID" "$@"
        case $TOOL in Write) _what=wrote ;; *) _what=edited ;; esac
        _path=$(get file_path)
        if [ -n "$_path" ]; then log step "$@" what=$_what path="$_path"; else log step "$@" what=$_what; fi
        ;;
      Bash)
        _cmd=$(get command)
        case $_cmd in
          *guard-runner.sh*' start '*)
            [ "$EVENT" = PreToolUse ] || exit 0
            flush_reads "$AGENT_ID" "$@"
            log step "$@" what="guard run started" ;;
          *guard-runner.sh*' wait '*)
            [ "$EVENT" != PreToolUse ] || exit 0
            # still running: the wait came back with RUNNING; not a milestone
            case $PAYLOAD in *RUNNING*) exit 0 ;; esac
            flush_reads "$AGENT_ID" "$@"
            log step "$@" what="guard run finished" ;;
          *)
            [ "$EVENT" = PreToolUse ] || exit 0
            flush_reads "$AGENT_ID" "$@"
            log step "$@" what="ran a command" ;;
        esac
        ;;
    esac
    ;;

  SubagentStop)
    [ -f "$TAGFILE" ] || exit 0
    read -r CELL ATTEMPT STARTED < "$TAGFILE" || exit 0
    set -- role="$ROLE" bee="$AGENT_ID"
    [ "$CELL" = - ] || set -- "$@" cell="$CELL"
    [ "$ATTEMPT" = - ] || set -- "$@" attempt="$ATTEMPT"
    flush_reads "$AGENT_ID" "$@"
    VERDICT= RISK=
    _msg=$(get last_assistant_message | tr '\001' '\n')
    VERDICT=$(printf '%s\n' "$_msg" | sed -n -E 's/^[[:space:]*`]*(STATUS|VERDICT|COMB):[[:space:]*`]*//p' | head -n 1)
    RISK=$(printf '%s\n' "$_msg" | sed -n -E 's/^[[:space:]*`]*RISK:[[:space:]*`]*//p' | head -n 1)
    [ -z "$VERDICT" ] || set -- "$@" verdict="$VERDICT"
    [ -z "$RISK" ] || set -- "$@" risk="$RISK"
    _e=$(get level)
    [ -z "$_e" ] || set -- "$@" effort="$_e"
    case ${STARTED:-} in '' | *[!0-9]*) ;; *) set -- "$@" duration=$(( $(now_s) - STARTED )) ;; esac
    log reported "$@"
    rm -f "$TAGFILE" "$STATE/reads.$AGENT_ID" 2>/dev/null
    ;;
esac
exit 0
