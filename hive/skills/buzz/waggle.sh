#!/bin/sh
# Beehive waggle helper. The only place that knows the waggle line format.
# Writes one line (a waggle) per event to the flight's waggle log and shows the
# log in a readable form. Needs only a POSIX sh and standard tools.
#
# Usage:
#   waggle.sh start <flight folder> <session id> <flower id> [key=value ...]
#       Opens a run: the next run number of this log, recorded with the session id
#       in <flight folder>/waggle.open, and writes the `flight` waggle (phase
#       start). A run left open by a crashed flight is replaced. Prints `RUN <n>`.
#   waggle.sh end <flight folder> <session id> [result]
#       Writes the `flight` waggle (phase end) and closes the run.
#   waggle.sh say <flight folder> <session id> <text> [key=value ...]
#       A bee's own sentence (kind `said`, writer bee).
#   waggle.sh event <flight folder> <session id> <kind> [key=value ...]
#       Any waggle kind (the Queen's steps and `usage`; the hooks use it too with
#       writer=hook).
#   waggle.sh watch [flight folder or flower id] [--run <n>] [--once]
#       Prints each waggle of one run as one readable line, the newest run by
#       default, also from a finished log. Follows a run that is still open until
#       its end waggle (Ctrl-C stops it); --once prints what is there and returns.
#       With no argument it takes the newest flight folder that has a log. A
#       flower id is looked up in .beehive/flights/ of $CLAUDE_PROJECT_DIR (or the
#       current folder).
#
# Waggle log: <flight folder>/waggle.jsonl, one JSON object per line, appended whole
# in one write. Every line has run, t (UTC), kind and writer (hook, queen or bee),
# then the fields given as key=value. Kinds: sent step reported said flight receipt
# stung capped redone dead reused graded usage.
#
# Rules the helper keeps:
# - Nothing is written unless a run is open for the given session id. Any other
#   write is ignored, silently, with exit 0, so logging never breaks a bee or a flight.
# - Only the field names below are accepted, so a prompt, command or output has no
#   field to go in (exit 2, nothing written). Every text is cut at 200 characters.
# - Lines never hold a newline, a tab or any other control character.

set -u

KINDS=" sent step reported said flight receipt stung capped redone dead reused graded usage "
KEYS=" cell attempt role model effort royal_jelly bee what path count verdict summary risk duration tokens tool_uses reason by guard exit result flower swarm guards phase status grade names from with files text next commit writer "
NUMERIC=" attempt count duration tokens tool_uses swarm "
MAXLEN=200

die() { echo "waggle: $*" >&2; exit 2; }

now() { date -u +%Y-%m-%dT%H:%M:%SZ; }

# jstr <text>: the text cut at MAXLEN characters, one line, no control characters,
# escaped for a JSON string.
jstr() {
  printf '%s' "$1" | tr '\n\r\t' '   ' | tr -d '\000-\037\177' | cut -c "1-$MAXLEN" |
    sed -e 's/\\/\\\\/g' -e 's/"/\\"/g'
}

# open_run <flight> <session>: prints the run number and returns 0 when a run is
# open for that session; returns 1 otherwise.
open_run() {
  [ -f "$1/waggle.open" ] || return 1
  _s=$(sed -n 's/^session=//p' "$1/waggle.open")
  [ -n "$_s" ] && [ "$_s" = "$2" ] || return 1
  _r=$(sed -n 's/^run=//p' "$1/waggle.open")
  [ -n "$_r" ] || return 1
  printf '%s\n' "$_r"
}

check_session() {
  case $1 in
    '' | *[!A-Za-z0-9._-]*) die "the session id must be letters, digits, dot, dash or underscore" ;;
  esac
}

# fields <key=value ...>: sets FIELDS (the JSON fields, with a leading comma) and
# WRITER. Exits 2 on a field name that is not allowed.
fields() {
  FIELDS=
  for _a in "$@"; do
    case $_a in
      *=*) ;;
      *) die "expected key=value, got '$_a'" ;;
    esac
    _k=${_a%%=*}
    _v=${_a#*=}
    case $KEYS in
      *" $_k "*) ;;
      *) die "field '$_k' is not allowed in a waggle" ;;
    esac
    if [ "$_k" = writer ]; then
      case $_v in hook | queen | bee) WRITER=$_v ;; *) die "writer must be hook, queen or bee" ;; esac
      continue
    fi
    case $NUMERIC in
      *" $_k "*)
        case $_v in
          '' | *[!0-9]*) FIELDS="$FIELDS,\"$_k\":\"$(jstr "$_v")\"" ;;
          *) FIELDS="$FIELDS,\"$_k\":$_v" ;;
        esac ;;
      *) FIELDS="$FIELDS,\"$_k\":\"$(jstr "$_v")\"" ;;
    esac
  done
}

# append <flight> <run> <kind> <writer> <fields>: one whole line, one append.
append() {
  printf '{"run":%s,"t":"%s","kind":"%s","writer":"%s"%s}\n' "$2" "$(now)" "$3" "$4" "$5" >> "$1/waggle.jsonl"
}

# --- write side ------------------------------------------------------------

cmd_start() {
  [ $# -ge 3 ] || die "usage: start <flight folder> <session id> <flower id> [key=value ...]"
  flight=$1 session=$2 flower=$3
  shift 3
  check_session "$session"
  WRITER=queen
  fields "flower=$flower" phase=start "$@"
  mkdir -p "$flight" || die "cannot create $flight"
  last=$(tail -n 1 "$flight/waggle.jsonl" 2>/dev/null | sed -n 's/^{"run":\([0-9][0-9]*\),.*/\1/p')
  run=$(( ${last:-0} + 1 ))
  printf 'session=%s\nrun=%s\n' "$session" "$run" > "$flight/waggle.open.tmp" &&
    mv "$flight/waggle.open.tmp" "$flight/waggle.open" || die "cannot open the run in $flight"
  append "$flight" "$run" flight "$WRITER" "$FIELDS"
  echo "RUN $run"
}

cmd_end() {
  [ $# -ge 2 ] || die "usage: end <flight folder> <session id> [result]"
  flight=$1 session=$2
  shift 2
  run=$(open_run "$flight" "$session") || exit 0
  WRITER=queen
  if [ $# -gt 0 ]; then fields phase=end "result=$1"; else fields phase=end; fi
  append "$flight" "$run" flight "$WRITER" "$FIELDS"
  rm -f "$flight/waggle.open"
}

cmd_say() {
  [ $# -ge 3 ] || die "usage: say <flight folder> <session id> <text> [key=value ...]"
  flight=$1 session=$2 text=$3
  shift 3
  WRITER=bee
  fields "text=$text" "$@"
  run=$(open_run "$flight" "$session") || exit 0
  append "$flight" "$run" said "$WRITER" "$FIELDS"
}

cmd_event() {
  [ $# -ge 3 ] || die "usage: event <flight folder> <session id> <kind> [key=value ...]"
  flight=$1 session=$2 kind=$3
  shift 3
  case $KINDS in *" $kind "*) ;; *) die "unknown waggle kind '$kind'" ;; esac
  WRITER=queen
  fields "$@"
  run=$(open_run "$flight" "$session") || exit 0
  append "$flight" "$run" "$kind" "$WRITER" "$FIELDS"
}

# --- read side -------------------------------------------------------------

# show: reads waggle lines on stdin, prints one readable line each.
show() {
  awk '
    function parse(line,    i, len, key, j, val, c) {
      split("", v); n = 0
      sub(/^\{/, "", line); sub(/\}$/, "", line)
      i = 1; len = length(line)
      while (i <= len) {
        if (substr(line, i, 1) == ",") { i++; continue }
        j = index(substr(line, i + 1), "\"")
        key = substr(line, i + 1, j - 1)
        i = i + j + 2
        val = ""
        if (substr(line, i, 1) == "\"") {
          i++
          while (i <= len) {
            c = substr(line, i, 1)
            if (c == "\\") { val = val substr(line, i + 1, 1); i += 2 }
            else if (c == "\"") { i++; break }
            else { val = val c; i++ }
          }
        } else {
          while (i <= len && substr(line, i, 1) != ",") { val = val substr(line, i, 1); i++ }
        }
        v[key] = val; order[++n] = key
      }
    }
    {
      parse($0)
      who = ""
      if (v["cell"] != "") who = v["cell"]
      if (v["attempt"] != "") who = who (who == "" ? "" : " ") "a" v["attempt"]
      if (v["role"] != "") who = who (who == "" ? "" : " ") v["role"]
      rest = ""
      if (v["kind"] == "said") rest = v["text"]
      else {
        for (k = 1; k <= n; k++) {
          key = order[k]
          if (key == "run" || key == "t" || key == "kind" || key == "writer" || key == "cell" || key == "attempt" || key == "role") continue
          rest = rest (rest == "" ? "" : "  ") key "=" v[key]
        }
      }
      sep = ""
      if (rest != "") sep = (who != "" ? " | " : "| ")
      printf "%s  %-5s %-8s %s%s%s\n", substr(v["t"], 12, 8), v["writer"], v["kind"], who, sep, rest
    }'
}

cmd_watch() {
  target= want= once=0
  while [ $# -gt 0 ]; do
    case $1 in
      --run) [ $# -ge 2 ] || die "--run needs a number"; want=$2; shift ;;
      --once) once=1 ;;
      -*) die "unknown option $1" ;;
      *) [ -z "$target" ] || die "usage: watch [flight folder or flower id] [--run <n>] [--once]"; target=$1 ;;
    esac
    shift
  done
  case $want in *[!0-9]*) die "--run needs a number" ;; esac
  base=${CLAUDE_PROJECT_DIR:-$(pwd)}/.beehive/flights
  if [ -z "$target" ]; then
    for _d in $(ls -t "$base" 2>/dev/null); do
      [ -f "$base/$_d/waggle.jsonl" ] && { target=$base/$_d; break; }
    done
    [ -n "$target" ] || die "no flight with a waggle log in $base"
  elif [ -d "$target" ]; then
    :
  elif [ -d "$base/$target" ]; then
    target=$base/$target
  else
    die "no flight folder for '$target'"
  fi
  log=$target/waggle.jsonl
  [ -f "$log" ] || die "no waggle log at $log"
  flower=$(basename "$target")
  if [ -z "$want" ]; then
    want=$(tail -n 1 "$log" | sed -n 's/^{"run":\([0-9][0-9]*\),.*/\1/p')
    [ -n "$want" ] || die "the waggle log at $log has no runs"
  fi
  prefix="{\"run\":$want,"
  grep -q -F "$prefix" "$log" || die "run $want is not in $log"

  open=0
  [ "$(sed -n 's/^run=//p' "$target/waggle.open" 2>/dev/null)" = "$want" ] && open=1

  echo "flight $flower, run $want"
  shown=0
  while :; do
    total=$(wc -l < "$log" | tr -d ' ')
    if [ "$total" -gt "$shown" ]; then
      sed -n "$((shown + 1)),${total}p" "$log" | grep -F "$prefix" | show
      shown=$total
    fi
    if grep -F "$prefix" "$log" | grep -q '"kind":"flight".*"phase":"end"'; then
      echo "run $want ended"
      return 0
    fi
    [ "$open" = 1 ] || { echo "run $want did not finish"; return 0; }
    [ "$once" = 0 ] || { echo "run $want is still open"; return 0; }
    [ "$(sed -n 's/^run=//p' "$target/waggle.open" 2>/dev/null)" = "$want" ] || {
      echo "run $want did not finish"
      return 0
    }
    sleep 1
  done
}

cmd=${1:-}
[ $# -gt 0 ] && shift
case $cmd in
  start) cmd_start "$@" ;;
  end) cmd_end "$@" ;;
  say) cmd_say "$@" ;;
  event) cmd_event "$@" ;;
  watch) cmd_watch "$@" ;;
  *) die "usage: waggle.sh start|end|say|event|watch ... (see the top of this file)" ;;
esac
