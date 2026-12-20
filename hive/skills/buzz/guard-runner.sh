#!/bin/sh
# Beehive guard runner. Runs the Beekeeper's guards for one cell or the harvest,
# writes the guard log and a receipt. Needs only a POSIX sh and git.
#
# Usage:
#   guard-runner.sh start <workdir> <guard list> <log> <receipt>
#       Starts the guards in the background, detached, and returns at once.
#       Guards run in order from <workdir>, each with its timeout, and stop at the
#       first guard that does not exit 0. A guard over its timeout is stopped (its
#       own process group and the processes it started, nothing else) and recorded
#       as exit `timeout`. A guard that ends in the same second its timeout runs
#       out may also count as `timeout`. The runner gets a process group of its
#       own where the shell allows it (job control or setsid); where neither
#       works, ending the caller's process group can end the run too.
#   guard-runner.sh wait <receipt>
#       Blocks for at most BEEHIVE_GUARD_WAIT seconds (default 150, max 160, so it
#       stays under the 180 second Bash cap on bee commands). Exit 3 and
#       `RUNNING: ...` while the guards still run: call wait again. Otherwise it
#       prints the summary (exit 0 for PASS, 1 for FAIL). Exit 4 for a run that was
#       stopped or died. A second wait on a finished run prints the same summary.
#   guard-runner.sh check <receipt> <workdir> <guard list>
#       Prints `MATCH PASS`, `MATCH FAIL` or `STALE` (no receipt, another guard
#       list, another tree, an unfinished run, or a directory outside git). The
#       reason for STALE goes to stderr.
#   guard-runner.sh stop <receipt>
#       Stops that one run (its runner and the running guard's process group) and
#       nothing else.
#
# The receipt path names the run. Run state lives in `<receipt>.run/`.
#
# Guard list format (plain text, one entry per guard, blank lines and `#` lines
# are skipped; `run` is a single line; `timeout` is optional, seconds, default 300):
#   guard: build
#   run: <build command>
#   timeout: 120
#
#   guard: unit tests
#   run: <test command>
#
# Guard log format, one section per guard that ran:
#   ## <name>
#   run: <command>
#   exit: <code>
#   <full output>
#
# The receipt records the verdict, each exit code, the guard list it ran and the
# tree fingerprint: the git tree id of the working directory as it would be
# committed (tracked changes plus untracked files that are not ignored), made
# with a temporary index so the real index is never touched.

set -u

DEFAULT_TIMEOUT=300
KILL_GRACE=3

case $0 in
  /*) SELF=$0 ;;
  */*) SELF=$(pwd)/$0 ;;
  *) SELF=$(command -v -- "$0") ;;
esac

die() { echo "guard-runner: $*" >&2; exit 2; }

abs_path() {
  case $1 in
    /*) printf '%s\n' "$1" ;;
    *) printf '%s/%s\n' "$(pwd)" "$1" ;;
  esac
}

# --- guard list ------------------------------------------------------------

# list_err prints the reason to stderr: canon_list runs in a command
# substitution, so a variable set there would not reach the caller.
list_err() { echo "guard-runner: guard list: $*" >&2; return 1; }

list_flush() {
  [ "$_have" = 1 ] || return 0
  [ -n "$_name" ] || list_err "a guard without a name" || return 1
  [ -n "$_run" ] || list_err "guard '$_name' has no run line" || return 1
  [ -n "$_tmo" ] || _tmo=$DEFAULT_TIMEOUT
  case $_tmo in
    *[!0-9]*) list_err "guard '$_name': timeout '$_tmo' is not a whole number of seconds"; return 1 ;;
  esac
  [ "$_tmo" -ge 1 ] || list_err "guard '$_name': timeout must be at least 1" || return 1
  case "
$_names
" in
    *"
$_name
"*) list_err "guard name '$_name' is used twice"; return 1 ;;
  esac
  _names="$_names
$_name"
  printf 'guard: %s\ntimeout: %s\nrun: %s\n' "$_name" "$_tmo" "$_run"
  _count=$((_count + 1))
  _have=0
}

# canon_list <file>: prints the guard list in canonical form (three lines per
# guard: guard, timeout, run). Returns 1 and prints the reason to stderr on a bad list.
canon_list() {
  [ -f "$1" ] || list_err "no guard list at $1" || return 1
  _name= _run= _tmo= _have=0 _count=0 _ln=0 _names=
  while IFS= read -r _line || [ -n "$_line" ]; do
    _ln=$((_ln + 1))
    case $_line in
      '' | '#'*) ;;
      'guard: '*)
        list_flush || return 1
        _name=${_line#guard: } _run= _tmo= _have=1 ;;
      'run: '*)
        [ "$_have" = 1 ] || list_err "line $_ln: run before any guard line" || return 1
        [ -z "$_run" ] || list_err "line $_ln: guard '$_name' has two run lines" || return 1
        _run=${_line#run: } ;;
      'timeout: '*)
        [ "$_have" = 1 ] || list_err "line $_ln: timeout before any guard line" || return 1
        [ -z "$_tmo" ] || list_err "line $_ln: guard '$_name' has two timeout lines" || return 1
        _tmo=${_line#timeout: } ;;
      *) list_err "line $_ln: expected 'guard: ', 'run: ' or 'timeout: '"; return 1 ;;
    esac
  done < "$1"
  list_flush || return 1
  [ "$_count" -gt 0 ] || list_err "the guard list has no guards" || return 1
}

# --- tree fingerprint ------------------------------------------------------

# fingerprint <dir>: prints the git tree id of the whole working tree of the repo
# or worktree that holds <dir>. Returns 1 outside git.
fingerprint() (
  cd "$1" 2>/dev/null || exit 1
  top=$(git rev-parse --show-toplevel 2>/dev/null) || exit 1
  [ -n "$top" ] || exit 1
  cd "$top" || exit 1
  real=$(git rev-parse --git-path index 2>/dev/null) || exit 1
  case $real in /*) ;; *) real=$top/$real ;; esac
  tmp=$(mktemp -d "${TMPDIR:-/tmp}/beehive-fp.XXXXXX") || exit 1
  if [ -f "$real" ]; then cp "$real" "$tmp/index" || { rm -rf "$tmp"; exit 1; }; fi
  if GIT_INDEX_FILE=$tmp/index git add -A . >/dev/null 2>&1; then
    GIT_INDEX_FILE=$tmp/index git write-tree 2>/dev/null
    s=$?
  else
    s=1
  fi
  rm -rf "$tmp"
  exit $s
)

# --- run state -------------------------------------------------------------

state_dir() { printf '%s.run\n' "$1"; }

read_status() { cat "$1/status" 2>/dev/null || echo none; }

set_status() {
  printf '%s\n' "$2" > "$1/status.tmp" && mv "$1/status.tmp" "$1/status"
}

alive() { [ -n "$1" ] && kill -0 "$1" 2>/dev/null; }

# --- processes -------------------------------------------------------------
#
# Each guard should get a process group of its own. `set -m` gives one in bash
# and zsh, but dash and other ash shells refuse it without a terminal; there
# `setsid` (Linux) gives one. Whatever the shell, stopping a guard also signals
# its whole process tree, read from `ps` before the first signal, so the runner
# never touches a process that is not part of its own run.

# launch_mode: jc (set -m makes groups), setsid, or plain (no group of its own).
launch_mode() {
  if ( set -m; sleep 5 & p=$!
       g=$(ps -o pgid= -p "$p" | tr -d ' ')
       kill "$p"
       [ "$g" = "$p" ] ) >/dev/null 2>&1; then
    echo jc
  elif command -v setsid >/dev/null 2>&1; then
    echo setsid
  else
    echo plain
  fi
}

# launcher <mode>: the command to put in front of a background job.
launcher() { [ "$1" = setsid ] && echo setsid; return 0; }

# tree_pids <pid>: <pid> and every process below it.
tree_pids() {
  ps -A -o pid= -o ppid= 2>/dev/null | awk -v root="$1" '
    { parent[$1] = $2; n++; pids[n] = $1 }
    END {
      keep[root] = 1; changed = 1
      while (changed) {
        changed = 0
        for (i = 1; i <= n; i++) {
          p = pids[i]
          if (!(p in keep) && (parent[p] in keep)) { keep[p] = 1; changed = 1 }
        }
      }
      for (p in keep) print p
    }'
}

# signal_tree <signal> <pid> <pids>: signals <pid>'s process group when <pid>
# leads one, and every pid in <pids>.
signal_tree() {
  _sig=$1 _lead=$2
  shift 2
  if [ "$(ps -o pgid= -p "$_lead" 2>/dev/null | tr -d ' ')" = "$_lead" ]; then
    kill -s "$_sig" "-$_lead" 2>/dev/null
  fi
  for _p in "$@"; do kill -s "$_sig" "$_p" 2>/dev/null; done
}

# signal_whole_tree <signal> <pid>: <pid>'s group and its tree, read now.
signal_whole_tree() {
  [ -n "$2" ] || return 0
  # shellcheck disable=SC2046
  signal_tree "$1" "$2" $(tree_pids "$2")
}

# stop_tree <pid>: TERM to <pid>, its group and its tree, KILL to what is left
# after a grace period.
stop_tree() {
  [ -n "$1" ] && alive "$1" || return 0
  _tree=$(tree_pids "$1")
  # shellcheck disable=SC2086
  signal_tree TERM "$1" $_tree
  _n=0
  while alive "$1" && [ $_n -lt "$KILL_GRACE" ]; do sleep 1; _n=$((_n + 1)); done
  # shellcheck disable=SC2086
  signal_tree KILL "$1" $_tree
}

# --- start -----------------------------------------------------------------

cmd_start() {
  [ $# -eq 4 ] || die "usage: start <workdir> <guard list> <log> <receipt>"
  workdir=$(cd "$1" 2>/dev/null && pwd -P) || die "no working directory at $1"
  list=$(abs_path "$2")
  log=$(abs_path "$3")
  receipt=$(abs_path "$4")
  canon=$(canon_list "$list") || die "bad guard list $list"
  state=$(state_dir "$receipt")
  if [ "$(read_status "$state")" = running ] && alive "$(cat "$state/pid" 2>/dev/null)"; then
    die "a run is still going for $receipt: wait for it or stop it first"
  fi
  mkdir -p "$(dirname "$log")" "$(dirname "$receipt")" || die "cannot create folders for $log and $receipt"
  rm -rf "$state"
  rm -f "$receipt"
  mkdir -p "$state" || die "cannot create $state"
  printf '%s\n' "$canon" > "$state/list"
  printf '%s\n' "$workdir" > "$state/workdir"
  printf '%s\n' "$log" > "$state/log"
  : > "$log" || die "cannot write the log at $log"
  mode=$(launch_mode)
  printf '%s\n' "$mode" > "$state/mode"
  set_status "$state" running
  # The runner gets its own process group when the shell allows it, so ending
  # the caller's group (a bee's Bash call) does not reach the guards.
  [ "$mode" = jc ] && set -m
  # shellcheck disable=SC2046
  nohup $(launcher "$mode") sh "$SELF" _run "$receipt" </dev/null >/dev/null 2>"$state/runner.err" &
  echo $! > "$state/pid"
  set +m
  echo "STARTED: $receipt"
  echo "Next: sh $SELF wait $receipt"
}

# --- the background runner -------------------------------------------------

GUARD_PID=
WATCH_PID=

on_stop() {
  trap '' TERM INT HUP
  signal_whole_tree TERM "$WATCH_PID"
  stop_tree "$GUARD_PID"
  set_status "$STATE" stopped
  exit 143
}

# trim_errors <output file>: at most 15 trimmed lines that show the error.
trim_errors() {
  errs=$(grep -i -E 'error|fail|assert|exception|traceback|panic|fatal|:[0-9]+' "$1" 2>/dev/null |
    sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' | grep -v '^$' | tail -n 15 | cut -c 1-200)
  if [ -z "$errs" ]; then
    errs=$(sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' "$1" 2>/dev/null |
      grep -v '^$' | tail -n 15 | cut -c 1-200)
  fi
  [ -n "$errs" ] || errs="(no output)"
  printf '%s\n' "$errs"
}

cmd_run() {
  receipt=$1
  STATE=$(state_dir "$receipt")
  workdir=$(cat "$STATE/workdir")
  log=$(cat "$STATE/log")
  trap on_stop TERM INT HUP
  mode=$(cat "$STATE/mode" 2>/dev/null)
  [ "$mode" = jc ] && set -m
  cd "$workdir" || { set_status "$STATE" stopped; exit 1; }
  tree_before=$(fingerprint "$workdir") || tree_before=none

  results=
  verdict=PASS
  failed_name=
  failed_code=
  failed_out=
  i=0
  exec 3< "$STATE/list"
  while IFS= read -r l1 <&3 && IFS= read -r l2 <&3 && IFS= read -r l3 <&3; do
    i=$((i + 1))
    name=${l1#guard: }
    tmo=${l2#timeout: }
    run=${l3#run: }
    out=$STATE/out.$i
    rm -f "$STATE/timedout"
    # shellcheck disable=SC2046
    $(launcher "$mode") sh -c "$run" </dev/null >"$out" 2>&1 &
    GUARD_PID=$!
    # Watchdog: on timeout it marks the run and stops the guard's group and tree.
    ( trap - TERM INT HUP
      sleep "$tmo"
      : > "$STATE/timedout"
      stop_tree "$GUARD_PID" ) </dev/null >/dev/null 2>&1 &
    WATCH_PID=$!
    wait "$GUARD_PID"
    code=$?
    if [ -f "$STATE/timedout" ]; then
      code=timeout
      wait "$WATCH_PID"
    else
      signal_whole_tree TERM "$WATCH_PID"
      wait "$WATCH_PID" 2>/dev/null
    fi
    WATCH_PID=
    GUARD_PID=
    {
      printf '## %s\nrun: %s\nexit: %s\n' "$name" "$run" "$code"
      cat "$out"
      [ -s "$out" ] && [ "$(tail -c 1 "$out")" != "" ] && echo
    } >> "$log"
    results="${results:+$results, }$name=$code"
    if [ "$code" != 0 ]; then
      verdict=FAIL failed_name=$name failed_code=$code failed_out=$out
      break
    fi
  done
  exec 3<&-

  tree_after=$(fingerprint "$workdir") || tree_after=none
  tree=$tree_before
  [ "$tree_before" = "$tree_after" ] || tree=none

  {
    echo "VERDICT: $verdict"
    echo "Guards: $results"
    [ "$verdict" = FAIL ] && echo "Failed: $failed_name (exit $failed_code)"
    echo "Log: $log"
    if [ "$verdict" = FAIL ]; then
      echo "Errors:"
      trim_errors "$failed_out"
    fi
  } > "$STATE/summary"

  {
    echo "# Beehive guard receipt, written by the guard runner. Read it with: guard-runner.sh check"
    echo "verdict: $verdict"
    echo "tree: $tree"
    echo "workdir: $workdir"
    echo "results: $results"
    echo "log: $log"
    echo "list:"
    cat "$STATE/list"
  } > "$receipt.tmp" && mv "$receipt.tmp" "$receipt"
  set_status "$STATE" done
}

# --- wait ------------------------------------------------------------------

cmd_wait() {
  [ $# -eq 1 ] || die "usage: wait <receipt>"
  receipt=$(abs_path "$1")
  state=$(state_dir "$receipt")
  [ -d "$state" ] || die "no run was started for $receipt"
  bound=${BEEHIVE_GUARD_WAIT:-150}
  case $bound in '' | *[!0-9]*) bound=150 ;; esac
  [ "$bound" -le 160 ] || bound=160
  waited=0
  while :; do
    case $(read_status "$state") in
      done)
        cat "$state/summary"
        if grep -q '^VERDICT: PASS$' "$state/summary"; then exit 0; fi
        exit 1 ;;
      stopped)
        echo "STOPPED: the run for $receipt was stopped before it finished"
        exit 4 ;;
      running)
        if ! alive "$(cat "$state/pid" 2>/dev/null)"; then
          sleep 1
          [ "$(read_status "$state")" = running ] || continue
          echo "DIED: the run for $receipt ended without a result"
          exit 4
        fi ;;
      *) die "unknown run state in $state" ;;
    esac
    if [ "$waited" -ge "$bound" ]; then
      echo "RUNNING: guards still running after ${waited} s. Call wait again."
      exit 3
    fi
    sleep 1
    waited=$((waited + 1))
  done
}

# --- check -----------------------------------------------------------------

stale() { echo "STALE"; echo "guard-runner: stale: $*" >&2; exit 0; }

cmd_check() {
  [ $# -eq 3 ] || die "usage: check <receipt> <workdir> <guard list>"
  receipt=$(abs_path "$1")
  state=$(state_dir "$receipt")
  [ -f "$receipt" ] || stale "no receipt at $receipt"
  if [ -d "$state" ] && [ "$(read_status "$state")" != done ]; then
    stale "the run for $receipt has not finished"
  fi
  tree=$(sed -n 's/^tree: //p' "$receipt")
  verdict=$(sed -n 's/^verdict: //p' "$receipt")
  [ -n "$tree" ] && [ "$tree" != none ] || stale "the receipt has no tree (outside git, or the tree changed during the run)"
  now=$(fingerprint "$2") || stale "$2 is not inside a git working tree"
  [ "$now" = "$tree" ] || stale "the working tree changed since the run"
  canon=$(canon_list "$(abs_path "$3")") || stale "bad guard list $3"
  ran=$(sed '1,/^list:$/d' "$receipt")
  [ "$canon" = "$ran" ] || stale "the guard list differs from the one the run used"
  case $verdict in
    PASS) echo "MATCH PASS" ;;
    FAIL) echo "MATCH FAIL" ;;
    *) stale "the receipt has no verdict" ;;
  esac
}

# --- stop ------------------------------------------------------------------

cmd_stop() {
  [ $# -eq 1 ] || die "usage: stop <receipt>"
  receipt=$(abs_path "$1")
  state=$(state_dir "$receipt")
  [ -d "$state" ] || die "no run was started for $receipt"
  if [ "$(read_status "$state")" != running ]; then
    echo "NOT RUNNING: the run for $receipt already ended ($(read_status "$state"))"
    exit 0
  fi
  pid=$(cat "$state/pid" 2>/dev/null)
  # The runner stops its own guard when it gets TERM. If it does not end in
  # time, its whole tree gets KILL.
  alive "$pid" && kill -s TERM "$pid" 2>/dev/null
  n=0
  while alive "$pid" && [ $n -lt 10 ]; do sleep 1; n=$((n + 1)); done
  alive "$pid" && signal_whole_tree KILL "$pid"
  [ "$(read_status "$state")" = done ] || set_status "$state" stopped
  echo "STOPPED: $receipt"
}

cmd=${1:-}
[ $# -gt 0 ] && shift
case $cmd in
  start) cmd_start "$@" ;;
  wait) cmd_wait "$@" ;;
  check) cmd_check "$@" ;;
  stop) cmd_stop "$@" ;;
  _run) cmd_run "$@" ;;
  *) die "usage: guard-runner.sh start|wait|check|stop ... (see the top of this file)" ;;
esac
