# swarm-calc

A small Python project used as a Beehive test project for parallel cells (swarm, parent ticket #16). Three independent modules (`shapes.py`, `stats.py`, `units.py`) and a `registry.py` that lists every function by name.

## Conventions

- Python standard library only, no third-party packages.
- Every function has a test in the test file of its module.
- Every function is listed in `registry.py`.
- Keep functions small and pure.

## Checks

```
python3 -m compileall -q .
python3 -m unittest discover -v
```

## Flying the scenarios

Set up a scratch repo and start Claude Code in it:

```
scripts/try-example.sh --example swarm-calc
cd /tmp/beehive-swarm-calc && claude --plugin-dir <this repo>/hive --permission-mode acceptEdits
```

Fly one flower per fresh scratch repo (rerun the script between scenarios): a second flight in the same repo branches from the first flight's comb branch.

Without swarm every scenario runs sequentially and should end as described under "Sequential result". With swarm (`swarm: <n>` in `.beehive/hive.yml` or `--swarm <n>` on the command) the "Swarm result" column is what to check in `harvest.md`, the comb branch history, `git worktree list` and `git branch --list 'hive-cell/*'`. SWARM-1 to SWARM-3 are built so far (try `--swarm 2`); SWARM-4 ends the flight failed and leave their worktrees.

| Scenario | Command | Sequential result | Swarm result |
| --- | --- | --- | --- |
| Parallel and dependent | `/beehive:buzz .beehive/meadow/SWARM-1.md` | Flight passes, one commit per cell, `report.py` cell comes after the cells it needs | Independent cells run together, the dependent cell starts after they cap, no worktree left |
| Overlapping files | `/beehive:buzz .beehive/meadow/SWARM-2.md` | Flight passes | The two `stats.py` cells run one after the other, `harvest.md` says why |
| Forced conflict | `/beehive:buzz .beehive/meadow/SWARM-3.md` | Flight passes, no conflict | One cherry-pick conflicts on the `registry.py` line, the cell is redone as a new attempt, `harvest.md` notes it |
| Dead cell | `/beehive:buzz .beehive/meadow/SWARM-4.md` | The `cursed.py` cell dies after `max_attempts` stings, flight ends, no grader | Cells in flight when it dies still merge, its dependents are listed as not started, no grader |

### Slow guard

`scripts/try-example.sh --example swarm-calc --slow-guard` adds a cell guard `slow` (`sleep 200`, over the 180 second cap on bee commands). Fly SWARM-1 with `--swarm 3` on it: every cell's guard run takes over 200 seconds, the runs must never stop or wait on each other, and no bee may use `pgrep`, `pkill` or `killall`.

### The flowers

- `SWARM-1` (parallel): `area_circle` in `shapes.py`, `mean` in `stats.py`, `celsius_to_f` in `units.py` (three independent cells), then `report.py` that uses `mean` and `area_circle` (a dependent cell).
- `SWARM-2` (overlap): `median` and `mode` in `stats.py`, plus `miles_to_km` in `units.py`. The two `stats.py` cells touch the same files and must never run at once.
- `SWARM-3` (conflict): `area_circle` in `shapes.py` and `median` in `stats.py`. The scout is told to list only the module and test files, but both cells must also add their name to the one line in `registry.py`. The file lists look disjoint, so the two cells may start together, and the second cherry-pick conflicts. This is the forced conflict.
- `SWARM-4` (dead cell): `mean` in `stats.py`, `celsius_to_f` in `units.py`, and `cursed.py`. The `test` guard runs `.beehive/dead-cell.py`, which fails whenever `cursed.py` exists, so the `cursed.py` cell stings three times and dies.

Each flower holds a scout hint ("Notes") that says how to split it. The scout may still plan differently; check the comb before judging the run.
