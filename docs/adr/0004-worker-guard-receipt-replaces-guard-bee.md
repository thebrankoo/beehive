# A worker's guard run counts as the guard verdict when its receipt matches the tree

Before this, every cell ran its guards twice: the worker ran them before reporting DONE, then the guard bee ran the same guards again on the same tree. The second run found nothing the first had not, and cost time and a bee call per cell and attempt.

Now the worker's run through the guard runner leaves a receipt (verdict, exit codes, the guard list and a fingerprint of the working tree). After a worker reports DONE, the Queen runs the runner's `check` on that receipt, in the cell's working directory (the repo root or the cell's worktree), with the current cell guard list:

- `MATCH PASS`: the guard step passed, the inspector is next, no guard bee.
- `MATCH FAIL`: the cell is stung from the receipt's summary (failing guard, exit code, at most 15 error lines, log path), the next attempt starts, no guard bee.
- `STALE`: the guard bee runs as before. It is the fallback.

The receipt belongs to one cell and one attempt (`cells/C<n>.a<k>.worker.receipt`), so an earlier attempt's receipt is never looked at for a later one. Stings, attempts and royal jelly count as before. The guard bee still runs when there is no receipt: with `swarm_guards: serial` workers run no guards, outside git `check` is always `STALE`, and a harvest guard that is not on the cell list (`when: harvest`) has no worker run, so it goes through the guard bee. Harvest guards with `when: both` can reuse the last cell's receipt (see below).

## Why a match is enough

The fingerprint is the git tree the working directory would commit (tracked changes plus untracked files that are not ignored), taken before and after the run. A worker that edits after its last guard run, or a run during which the tree changed, never matches. The guard list is compared too, so an edited guard also gives `STALE`. The worker is told the last guard run must come after its last edit.

## Consequences

- The guard bee becomes a fallback instead of a step every cell goes through. The "guard before inspector" order stays: no inspector runs on a cell whose guards did not pass, whoever ran them.
- The worker iterates on the narrowest checks it can find in the repo, the hive rules or its brief, and runs the full cell guards once when the change is done (again only after a fix). Beehive names none of those checks, so it stays stack agnostic.
- `harvest.md` shows `guard: receipt` or `guard: guard bee` per cell guard stage, so the Beekeeper can see which gate decided.
- A receipt is written by the runner, not by the worker, but a worker with a shell could still write one by hand. We accept that: the harvest only guards run through the guard bee on the whole comb branch, the harvest inspector reads the whole diff, and the inspector still reads the diff of every cell. If it ever matters, the receipt can carry a secret the Queen hands to the runner.
- The Queen now runs two runner commands itself (`check`, and `wait` on a finished receipt to read its summary). Both are read only; the Queen still never starts a run or runs a guard.
- At harvest a sequential flight reuses the guards that already passed on the identical code. The Queen runs `check` on the last cell's worker receipt from the repo root with the cell guard list. A `MATCH PASS` means every cell guard passed on exactly the tree the comb branch HEAD has, so the `when: both` guards are not run again; `when: harvest` guards still run, and with none left no guard bee is sent. No new runner command is needed, because `check` already compares the guard list and the tree. A swarm flight never reuses (its receipts were taken in worktrees, so the trees differ), nor does a flight whose last cell the guard bee guarded, nor any `STALE` result. `harvest.md` says `harvest guards reused: <names> (tree of C<n>)` only when something was reused. The harvest inspection always runs. Harvest guards are not run again after an extra fix cell, so the extra cell's own cell guards and inspection gate it as before.
