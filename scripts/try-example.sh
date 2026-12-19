#!/usr/bin/env bash
# Copy the tiny-calc example to a temp folder and make it a git repo.
# The plugin is loaded from this repo's hive/ with --plugin-dir, so edits show up on the next launch.
# Usage: scripts/try-example.sh [dest]   (default: /tmp/beehive-tiny-calc)
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEST="${1:-/tmp/beehive-tiny-calc}"

rm -rf "$DEST"
cp -R "$ROOT/examples/tiny-calc" "$DEST"
cd "$DEST"
git init -q -b main
git add -A
git commit -qm "tiny-calc baseline"

echo "Ready: $DEST"
echo "  cd $DEST && claude --plugin-dir $ROOT/hive --permission-mode acceptEdits"
echo "  then: /beehive:buzz .beehive/meadow/CALC-1.md"
echo "  royal jelly fixture: /beehive:buzz .beehive/meadow/CALC-2.md (fixture check fails attempts 1 and 2, royal jelly on attempt 3)"
