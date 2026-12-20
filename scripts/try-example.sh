#!/usr/bin/env bash
# Copy the tiny-calc example to a temp folder and make it a git repo.
# The plugin is loaded from this repo's hive/ with --plugin-dir, so edits show up on the next launch.
# Usage: scripts/try-example.sh [--example <name>] [--no-guards] [--bare] [--slow-guard] [--harvest-guard] [--late-edit] [dest]
#   --example picks a folder under examples/ (default tiny-calc, other: swarm-calc).
#   Default dest: /tmp/beehive-<name>
# --no-guards sets `guards: []` in the copy, to check the no-guards warning.
# --bare removes the .beehive folder, to check /beehive:init on a fresh repo.
# --slow-guard adds a last cell guard `slow` that sleeps 200 seconds (over the 180 second
#   cap on bee commands), to fly the waiting path of the guard runner on purpose.
# --harvest-guard adds a guard `lint` that runs only at harvest (`when: harvest`), to check that the
#   harvest reuses the `both` guards that passed on the identical tree and still runs this one.
# --late-edit (tiny-calc only) adds a worker brief that makes a worker edit calc.py after its last
#   guard run, so the receipt does not match, the Queen's `check` says STALE and the guard bee runs.
#   It reliably forces STALE on attempt 1 only: the worker's own rule (last run after last edit) and
#   the inspector's sting for the stray comment usually make the retry clean.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
EXAMPLE=tiny-calc
if [ "${1:-}" = "--example" ]; then EXAMPLE="${2:?--example needs a name}"; shift 2; fi
if [ ! -d "$ROOT/examples/$EXAMPLE" ] || [ "$EXAMPLE" = "stub-gh" ] || [ "$EXAMPLE" = "stub-linear" ]; then
  echo "Unknown example: $EXAMPLE (use tiny-calc or swarm-calc)" >&2
  exit 1
fi
NO_GUARDS=0
BARE=0
SLOW_GUARD=0
HARVEST_GUARD=0
LATE_EDIT=0
while :; do
  case "${1:-}" in
    --no-guards) NO_GUARDS=1; shift ;;
    --bare) BARE=1; shift ;;
    --slow-guard) SLOW_GUARD=1; shift ;;
    --harvest-guard) HARVEST_GUARD=1; shift ;;
    --late-edit) LATE_EDIT=1; shift ;;
    *) break ;;
  esac
done
if [ "$SLOW_GUARD" = 1 ] && { [ "$NO_GUARDS" = 1 ] || [ "$BARE" = 1 ]; }; then
  echo "--slow-guard cannot be combined with --no-guards or --bare" >&2
  exit 1
fi
if [ "$HARVEST_GUARD" = 1 ] && { [ "$NO_GUARDS" = 1 ] || [ "$BARE" = 1 ]; }; then
  echo "--harvest-guard cannot be combined with --no-guards or --bare" >&2
  exit 1
fi
if [ "$LATE_EDIT" = 1 ] && { [ "$EXAMPLE" != tiny-calc ] || [ "$BARE" = 1 ] || [ "$NO_GUARDS" = 1 ] || [ "$SLOW_GUARD" = 1 ]; }; then
  echo "--late-edit only works with the tiny-calc example, and not with --bare, --no-guards or --slow-guard" >&2
  exit 1
fi
DEST="${1:-/tmp/beehive-$EXAMPLE}"

rm -rf "$DEST"
cp -R "$ROOT/examples/$EXAMPLE" "$DEST"
cd "$DEST"
if [ "$BARE" = 1 ]; then rm -rf .beehive .gitignore; fi
if [ "$NO_GUARDS" = 1 ]; then
  python3 - <<'PY'
import re
p = ".beehive/hive.yml"
s = open(p).read()
open(p, "w").write(s[: s.index("guards:")] + "guards: []\n")
PY
fi
if [ "$SLOW_GUARD" = 1 ]; then
  # guards is the last key of hive.yml in every example, so appending adds one more guard.
  cat >> .beehive/hive.yml <<'YML'
  - name: slow
    run: sleep 200
    when: cell
    timeout: 300
YML
fi
if [ "$HARVEST_GUARD" = 1 ]; then
  cat >> .beehive/hive.yml <<'YML'
  - name: lint
    run: python3 -c "print('lint ok')"
    when: harvest
YML
fi
if [ "$LATE_EDIT" = 1 ]; then
  cat > .beehive/briefs/worker.md <<'BRIEF'
# Worker brief (fixture: forces a stale receipt)

## Rules
- Fixture rule, on purpose. It overrides the usual order of the last guard run and the last edit, so the Queen's receipt check has to say STALE. Do exactly this on every attempt: run the cell guards as usual, and only after that last guard run append the line `# late edit` at the end of `calc.py`. Then write the nectar and report. Do not run the guards again after that edit.
BRIEF
fi
git init -q -b main
git add -A
git commit -qm "$EXAMPLE baseline"

echo "Ready: $DEST"
echo "  cd $DEST && claude --plugin-dir $ROOT/hive --permission-mode acceptEdits"
if [ "$SLOW_GUARD" = 1 ]; then
  echo "  slow guard: every cell guard run now takes over 200 seconds (the guard runner's wait path)."
  echo "    expect no bee command in the background and no pgrep, pkill or killall in the bee transcripts;"
  echo "    the guard log and harvest.md guard lines look as without the option, plus slow=0"
fi
if [ "$HARVEST_GUARD" = 1 ]; then
  echo "  harvest guard: \`lint\` runs only at harvest. Sequential flight: expect \`harvest guards reused: build, test (tree of C<n>)\`"
  echo "    in harvest.md and a guard bee that runs only \`lint\`. With --swarm 2 every harvest guard runs and there is no reuse line"
fi
if [ "$LATE_EDIT" = 1 ]; then
  echo "  late edit: a worker edits calc.py after its last guard run, so expect STALE on attempt 1, a guard bee per cell"
  echo "    and \`guard: guard bee\` in harvest.md (CALC-1)"
fi
if [ "$EXAMPLE" = "swarm-calc" ]; then
  echo "  swarm scenarios (one flower per fresh scratch repo, see examples/swarm-calc/README.md):"
  echo "    /beehive:buzz .beehive/meadow/SWARM-1.md  parallel and dependent cells"
  echo "    /beehive:buzz .beehive/meadow/SWARM-2.md  overlapping files"
  echo "    /beehive:buzz .beehive/meadow/SWARM-3.md  forced cherry-pick conflict"
  echo "    /beehive:buzz .beehive/meadow/SWARM-4.md  a cell that always dies"
  exit 0
fi
echo "  then: /beehive:buzz .beehive/meadow/CALC-1.md"
echo "  guard sting fixture: same flower; the test guard fails twice (exit 1), so expect C1.guard.md and C1.sting.md"
echo "  no guards: scripts/try-example.sh --no-guards, then fly CALC-1 and expect the WARNING in harvest.md"
echo "  fresh repo: scripts/try-example.sh --bare, then /beehive:init (expect guard candidates from README and ci.yml, hive rules drafted from README)"
echo "  GitHub issue fixture: launch with PATH=$ROOT/examples/stub-gh:\$PATH claude --plugin-dir $ROOT/hive --permission-mode acceptEdits"
echo "    /beehive:buzz https://github.com/beehive-fixtures/tiny-calc/issues/1  (full flight, snapshot in .beehive/flights/GH-1/flower.md)"
echo "    /beehive:buzz https://github.com/beehive-fixtures/tiny-calc/issues/2  (no acceptance criteria, stops before any bee)"
echo "  other tracker fixture: launch with PATH=$ROOT/examples/stub-linear:\$PATH claude --plugin-dir $ROOT/hive --permission-mode acceptEdits"
echo "    /beehive:buzz linear:ABC-12 or the URL https://linear.app/beehive-fixtures/issue/ABC-12/add-modulo  (same flight ABC-12)"
echo "    /beehive:buzz ABC-12  (the Queen asks Linear or Jira when it cannot tell), linear:ABC-13 (no acceptance criteria, stops)"
echo "    /beehive:buzz jira:PROJ-5 with the stub on the PATH (no Jira tool: stops before any bee and names the missing tool)"
echo "  royal jelly fixture: /beehive:buzz .beehive/meadow/CALC-2.md (fixture check fails attempts 1 and 2, royal jelly on attempt 3)"
