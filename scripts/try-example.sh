#!/usr/bin/env bash
# Copy the tiny-calc example to a temp folder and make it a git repo.
# The plugin is loaded from this repo's hive/ with --plugin-dir, so edits show up on the next launch.
# Usage: scripts/try-example.sh [--example <name>] [--no-guards | --bare] [dest]
#   --example picks a folder under examples/ (default tiny-calc, other: swarm-calc).
#   Default dest: /tmp/beehive-<name>
# --no-guards sets `guards: []` in the copy, to check the no-guards warning.
# --bare removes the .beehive folder, to check /beehive:init on a fresh repo.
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
if [ "${1:-}" = "--no-guards" ]; then NO_GUARDS=1; shift; fi
if [ "${1:-}" = "--bare" ]; then BARE=1; shift; fi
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
git init -q -b main
git add -A
git commit -qm "$EXAMPLE baseline"

echo "Ready: $DEST"
echo "  cd $DEST && claude --plugin-dir $ROOT/hive --permission-mode acceptEdits"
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
