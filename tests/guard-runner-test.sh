#!/bin/sh
# Test for the guard runner (hive/skills/buzz/guard-runner.sh).
# Builds scratch git repos in a temp folder and drives start, wait, check and stop.
# Usage: sh tests/guard-runner-test.sh   (exits non-zero when any case fails)
# Set GUARD_RUNNER=<path> to test another copy of the runner.

ROOT=$(cd "$(dirname "$0")/.." && pwd)
RUNNER=${GUARD_RUNNER:-"$ROOT/hive/skills/buzz/guard-runner.sh"}
SH=sh
T=$(mktemp -d "${TMPDIR:-/tmp}/guard-runner-test.XXXXXX")
T=$(cd "$T" && pwd -P)
FAILS=0
CASES=0

cleanup() { rm -rf "$T"; }
trap cleanup EXIT INT TERM

runner() { "$SH" "$RUNNER" "$@"; }

fail() { echo "  FAIL: $*"; FAILS=$((FAILS + 1)); }

begin() { CASES=$((CASES + 1)); echo "case: $*"; }

# expect_has <text> <needle> <what>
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

# new_repo <dir>: a git repo with one committed file and an ignored folder.
new_repo() {
  mkdir -p "$1"
  git -C "$1" init -q -b main
  git -C "$1" config user.email test@example.com
  git -C "$1" config user.name test
  printf 'one\n' > "$1/a.txt"
  printf 'ignored/\n' > "$1/.gitignore"
  git -C "$1" add -A
  git -C "$1" commit -qm base
}

# wait_done <receipt>: call wait until the run is no longer running (at most 30 tries).
wait_done() {
  _i=0
  while [ $_i -lt 30 ]; do
    OUT=$(runner wait "$1" 2>&1); STATUS=$?
    [ "$STATUS" -ne 3 ] && return 0
    _i=$((_i + 1))
  done
  fail "run behind $1 never finished"
}

# ---------------------------------------------------------------------------

begin "all guards pass"
R="$T/pass"; F="$T/pass-flight"; mkdir -p "$F"
new_repo "$R"
cat > "$F/guards.txt" <<'EOF'
guard: build
run: echo building
timeout: 20

guard: test
run: echo testing; echo second line
EOF
runner start "$R" "$F/guards.txt" "$F/guard.md" "$F/receipt.txt" >/dev/null 2>&1
expect_eq "$?" 0 "start exit status"
wait_done "$F/receipt.txt"
expect_eq "$STATUS" 0 "wait exit status"
expect_has "$OUT" "VERDICT: PASS" "wait summary"
expect_has "$OUT" "Guards: build=0, test=0" "wait summary"
expect_has "$OUT" "Log: $F/guard.md" "wait summary"
LOG=$(cat "$F/guard.md")
expect_eq "$(grep -c '^## ' "$F/guard.md")" 2 "log sections"
expect_has "$LOG" "## build
run: echo building
exit: 0
building" "log build section"
expect_has "$LOG" "## test
run: echo testing; echo second line
exit: 0
testing
second line" "log test section"
AGAIN=$(runner wait "$F/receipt.txt" 2>&1)
expect_eq "$AGAIN" "$OUT" "second wait"
expect_eq "$(runner check "$F/receipt.txt" "$R" "$F/guards.txt")" "MATCH PASS" "check"

# ---------------------------------------------------------------------------

begin "the second guard fails"
R="$T/fail"; F="$T/fail-flight"; mkdir -p "$F"
new_repo "$R"
cat > "$F/guards.txt" <<EOF
guard: build
run: echo built

guard: test
run: i=1; while [ \$i -le 30 ]; do echo "test_\$i.py:\$i: error number \$i"; i=\$((i + 1)); done; exit 7

guard: lint
run: touch $F/lint-ran
EOF
runner start "$R" "$F/guards.txt" "$F/guard.md" "$F/receipt.txt" >/dev/null 2>&1
wait_done "$F/receipt.txt"
expect_eq "$STATUS" 1 "wait exit status"
expect_has "$OUT" "VERDICT: FAIL" "wait summary"
expect_has "$OUT" "Guards: build=0, test=7" "wait summary"
expect_lacks "$OUT" "lint=" "wait summary"
expect_has "$OUT" "Failed: test (exit 7)" "wait summary"
expect_has "$OUT" "Errors:" "wait summary"
ERRS=$(printf '%s\n' "$OUT" | sed '1,/^Errors:$/d')
expect_eq "$(printf '%s\n' "$ERRS" | wc -l | tr -d ' ')" 15 "error lines"
expect_has "$ERRS" "test_30.py:30: error number 30" "error lines"
if [ -e "$F/lint-ran" ]; then fail "the guard after the failing one ran"; fi
expect_eq "$(grep -c '^## ' "$F/guard.md")" 2 "log sections"
expect_has "$(cat "$F/guard.md")" "exit: 7" "log"
expect_eq "$(grep -c '^test_.*error number' "$F/guard.md")" 30 "full output in the log"
expect_eq "$(runner check "$F/receipt.txt" "$R" "$F/guards.txt")" "MATCH FAIL" "check"

# ---------------------------------------------------------------------------

begin "a guard over its timeout"
R="$T/slow"; F="$T/slow-flight"; mkdir -p "$F"
new_repo "$R"
cat > "$F/guards.txt" <<EOF
guard: hang
run: sleep 60 & echo \$! > $F/child.pid; echo started; wait
timeout: 2
EOF
runner start "$R" "$F/guards.txt" "$F/guard.md" "$F/receipt.txt" >/dev/null 2>&1
wait_done "$F/receipt.txt"
expect_eq "$STATUS" 1 "wait exit status"
expect_has "$OUT" "Guards: hang=timeout" "wait summary"
expect_has "$OUT" "Failed: hang (exit timeout)" "wait summary"
expect_has "$(cat "$F/guard.md")" "exit: timeout" "log"
CHILD=$(cat "$F/child.pid" 2>/dev/null)
if [ -z "$CHILD" ]; then fail "the guard did not record its child"
elif kill -0 "$CHILD" 2>/dev/null; then fail "the guard's child $CHILD is still running"; kill "$CHILD"
fi
expect_eq "$(runner check "$F/receipt.txt" "$R" "$F/guards.txt")" "MATCH FAIL" "check"

# ---------------------------------------------------------------------------

begin "a run longer than the wait bound"
R="$T/long"; F="$T/long-flight"; mkdir -p "$F"
new_repo "$R"
printf 'guard: long\nrun: sleep 5; echo finished\n' > "$F/guards.txt"
runner start "$R" "$F/guards.txt" "$F/guard.md" "$F/receipt.txt" >/dev/null 2>&1
BEFORE=$(date +%s)
OUT=$(BEEHIVE_GUARD_WAIT=2 runner wait "$F/receipt.txt" 2>&1); STATUS=$?
TOOK=$(( $(date +%s) - BEFORE ))
expect_eq "$STATUS" 3 "first wait exit status"
expect_has "$OUT" "RUNNING" "first wait"
if [ "$TOOK" -gt 4 ]; then fail "first wait took $TOOK s with a bound of 2 s"; fi
expect_eq "$(runner check "$F/receipt.txt" "$R" "$F/guards.txt" 2>/dev/null)" "STALE" "check on an unfinished run"
OUT=$(BEEHIVE_GUARD_WAIT=10 runner wait "$F/receipt.txt" 2>&1); STATUS=$?
expect_eq "$STATUS" 0 "later wait exit status"
expect_has "$OUT" "VERDICT: PASS" "later wait"
expect_has "$OUT" "Guards: long=0" "later wait"

# ---------------------------------------------------------------------------

# pass_run <repo> <flight>: a finished passing run on <repo>.
pass_run() {
  printf 'guard: ok\nrun: true\n' > "$2/guards.txt"
  runner start "$1" "$2/guards.txt" "$2/guard.md" "$2/receipt.txt" >/dev/null 2>&1
  wait_done "$2/receipt.txt"
}

check_says() { runner check "$F/receipt.txt" "$R" "$F/guards.txt" 2>/dev/null; }

begin "check after the tree or the guard list changes"
R="$T/stale"; F="$T/stale-flight"; mkdir -p "$F"
new_repo "$R"
pass_run "$R" "$F"
expect_eq "$(check_says)" "MATCH PASS" "check before any change"
mkdir -p "$R/ignored"; echo cache > "$R/ignored/build.out"
expect_eq "$(check_says)" "MATCH PASS" "check after adding an ignored file"
echo two >> "$R/a.txt"
expect_eq "$(check_says)" "STALE" "check after editing a tracked file"
git -C "$R" checkout -q a.txt
expect_eq "$(check_says)" "MATCH PASS" "check after undoing the edit"
echo new > "$R/b.txt"
expect_eq "$(check_says)" "STALE" "check after adding an untracked file"
rm "$R/b.txt"
printf 'guard: ok\nrun: true\ntimeout: 60\n' > "$F/guards.txt"
expect_eq "$(check_says)" "STALE" "check after changing a guard's timeout"
printf 'guard: ok\nrun: true \n' > "$F/guards.txt"
expect_eq "$(check_says)" "STALE" "check after changing a guard's command"
printf 'guard: ok\nrun: true\n\nguard: more\nrun: true\n' > "$F/guards.txt"
expect_eq "$(check_says)" "STALE" "check after adding a guard"
printf '# same guard, other layout\nguard: ok\ntimeout: 300\nrun: true\n' > "$F/guards.txt"
expect_eq "$(check_says)" "MATCH PASS" "check with the same guard list in another layout"

# ---------------------------------------------------------------------------

begin "the real index stays the same"
R="$T/index"; F="$T/index-flight"; mkdir -p "$F"
new_repo "$R"
echo staged >> "$R/a.txt"; git -C "$R" add a.txt
echo unstaged >> "$R/a.txt"
echo untracked > "$R/c.txt"
STAGE_BEFORE=$(git -C "$R" ls-files --stage; git -C "$R" diff --cached)
STATUS_BEFORE=$(git -C "$R" status --porcelain)
pass_run "$R" "$F"
expect_eq "$(check_says)" "MATCH PASS" "check"
expect_eq "$(git -C "$R" ls-files --stage; git -C "$R" diff --cached)" "$STAGE_BEFORE" "staged state"
expect_eq "$(git -C "$R" status --porcelain)" "$STATUS_BEFORE" "git status"

# ---------------------------------------------------------------------------

begin "two runs in two worktrees, one stopped"
R="$T/swarm"; F="$T/swarm-flight"; mkdir -p "$F/C1" "$F/C2"
new_repo "$R"
git -C "$R" worktree add -q -b cell-1 "$T/wt1" main
git -C "$R" worktree add -q -b cell-2 "$T/wt2" main
for c in 1 2; do
  printf 'guard: slow\nrun: echo $$ > %s/guard.pid; sleep 4; echo done\n' "$F/C$c" > "$F/C$c/guards.txt"
  runner start "$T/wt$c" "$F/C$c/guards.txt" "$F/C$c/guard.md" "$F/C$c/receipt.txt" >/dev/null 2>&1
done
sleep 1
PID1=$(cat "$F/C1/guard.pid" 2>/dev/null)
OUT=$(runner stop "$F/C1/receipt.txt" 2>&1)
expect_has "$OUT" "STOPPED" "stop"
if [ -z "$PID1" ]; then fail "the first run's guard did not record its pid"
elif kill -0 "$PID1" 2>/dev/null; then fail "the stopped run's guard $PID1 is still running"; kill "$PID1"
fi
OUT=$(runner wait "$F/C1/receipt.txt" 2>&1); STATUS=$?
expect_eq "$STATUS" 4 "wait on the stopped run"
expect_has "$OUT" "STOPPED" "wait on the stopped run"
expect_eq "$(runner check "$F/C1/receipt.txt" "$T/wt1" "$F/C1/guards.txt" 2>/dev/null)" "STALE" "check on the stopped run"
wait_done "$F/C2/receipt.txt"
expect_eq "$STATUS" 0 "wait on the other run"
expect_has "$OUT" "Guards: slow=0" "wait on the other run"
expect_eq "$(runner check "$F/C2/receipt.txt" "$T/wt2" "$F/C2/guards.txt")" "MATCH PASS" "check on the other run"
echo edit >> "$T/wt1/a.txt"
expect_eq "$(runner check "$F/C2/receipt.txt" "$T/wt2" "$F/C2/guards.txt")" "MATCH PASS" "check after an edit in the other worktree"

# ---------------------------------------------------------------------------

begin "no receipt, or a directory outside git"
R="$T/plain"; F="$T/plain-flight"; mkdir -p "$R" "$F"
expect_eq "$(runner check "$F/receipt.txt" "$T/pass" "$T/pass-flight/guards.txt" 2>/dev/null)" "STALE" "check with no receipt"
printf 'guard: ok\nrun: echo outside\n' > "$F/guards.txt"
runner start "$R" "$F/guards.txt" "$F/guard.md" "$F/receipt.txt" >/dev/null 2>&1
wait_done "$F/receipt.txt"
expect_has "$OUT" "VERDICT: PASS" "wait outside git"
expect_eq "$(runner check "$F/receipt.txt" "$R" "$F/guards.txt" 2>/dev/null)" "STALE" "check outside git"
expect_eq "$(runner check "$T/pass-flight/receipt.txt" "$R" "$T/pass-flight/guards.txt" 2>/dev/null)" "STALE" \
  "check of a git receipt against a directory outside git"

# ---------------------------------------------------------------------------

begin "receipts per attempt, and a second wait on a finished run"
R="$T/attempts"; F="$T/attempts-flight"; mkdir -p "$F"
new_repo "$R"
printf 'guard: ok\nrun: grep -q fixed a.txt\n' > "$F/guards.txt"
runner start "$R" "$F/guards.txt" "$F/C1.a1.log" "$F/C1.a1.receipt" >/dev/null 2>&1
OUT1=$(wait_done "$F/C1.a1.receipt" 2>&1)
expect_eq "$(runner check "$F/C1.a1.receipt" "$R" "$F/guards.txt" 2>/dev/null)" "MATCH FAIL" "attempt 1 receipt"
OUT2=$(runner wait "$F/C1.a1.receipt" 2>&1); STATUS=$?
expect_eq "$STATUS" 1 "second wait on a finished failing run"
expect_has "$OUT2" "Failed: ok (exit 1)" "second wait"
expect_has "$OUT2" "Log: $F/C1.a1.log" "second wait"
expect_eq "$(runner check "$F/C1.a2.receipt" "$R" "$F/guards.txt" 2>/dev/null)" "STALE" "attempt 2 before its own run"
echo fixed >> "$R/a.txt"
expect_eq "$(runner check "$F/C1.a1.receipt" "$R" "$F/guards.txt" 2>/dev/null)" "STALE" "attempt 1 receipt after the fix"
runner start "$R" "$F/guards.txt" "$F/C1.a2.log" "$F/C1.a2.receipt" >/dev/null 2>&1
wait_done "$F/C1.a2.receipt" >/dev/null 2>&1
expect_eq "$(runner check "$F/C1.a2.receipt" "$R" "$F/guards.txt" 2>/dev/null)" "MATCH PASS" "attempt 2 receipt"
expect_eq "$(runner check "$F/C1.a1.receipt" "$R" "$F/guards.txt" 2>/dev/null)" "STALE" "attempt 1 receipt never matches attempt 2"

# ---------------------------------------------------------------------------

begin "a bad guard list"
F="$T/bad-flight"; mkdir -p "$F"
printf 'guard: build\ntimeout: 20\n' > "$F/guards.txt"
OUT=$(runner start "$T/pass" "$F/guards.txt" "$F/guard.md" "$F/receipt.txt" 2>&1); STATUS=$?
expect_eq "$STATUS" 2 "start exit status"
expect_has "$OUT" "guard 'build' has no run line" "start names the reason"
if [ -e "$F/receipt.txt.run" ]; then fail "start began a run on a bad list"; fi
printf 'guard: ok\nrun: true\n\nguard: ok\nrun: false\n' > "$F/guards.txt"
OUT=$(runner start "$T/pass" "$F/guards.txt" "$F/guard.md" "$F/receipt.txt" 2>&1)
expect_has "$OUT" "guard name 'ok' is used twice" "start names the reason"

# ---------------------------------------------------------------------------

echo
if [ "$FAILS" -eq 0 ]; then
  echo "guard runner: $CASES cases passed"
  exit 0
fi
echo "guard runner: $FAILS failed checks in $CASES cases"
exit 1
