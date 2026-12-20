# A worker's guard run counts as the guard verdict when its receipt matches the tree

Before this, every cell ran its guards twice: the worker ran them before reporting DONE, then the guard bee ran the same guards again on the same tree. The second run found nothing the first had not, and cost time and a bee call per cell and attempt.

Now the worker's run through the guard runner leaves a receipt (verdict, exit codes, the guard list and a fingerprint of the working tree). After a worker reports DONE, the Queen runs the runner's `check` on that receipt, in the cell's working directory (the repo root or the cell's worktree), with the current cell guard list:

- `MATCH PASS`: the guard step passed, the inspector is next, no guard bee.
- `MATCH FAIL`: the cell is stung from the receipt's summary (failing guard, exit code, at most 15 error lines, log path), the next attempt starts, no guard bee.
- `STALE`: the guard bee runs as before. It is the fallback.

The receipt belongs to one cell and one attempt (`cells/C<n>.a<k>.worker.receipt`), so an earlier attempt's receipt is never looked at for a later one. Stings, attempts and royal jelly count as before. The guard bee still runs when there is no receipt: with `swarm_guards: serial` workers run no guards, outside git `check` is always `STALE`, and the harvest guards have no worker run, so they always go through the guard bee.

## Why a match is enough

The fingerprint is the git tree the working directory would commit (tracked changes plus untracked files that are not ignored), taken before and after the run. A worker that edits after its last guard run, or a run during which the tree changed, never matches. The guard list is compared too, so an edited guard also gives `STALE`. The worker is told the last guard run must come after its last edit.

## Consequences

- The guard bee becomes a fallback instead of a step every cell goes through. The "guard before inspector" order stays: no inspector runs on a cell whose guards did not pass, whoever ran them.
- The worker iterates on the narrowest checks it can find in the repo, the hive rules or its brief, and runs the full cell guards once when the change is done (again only after a fix). Beehive names none of those checks, so it stays stack agnostic.
- `harvest.md` shows `guard: receipt` or `guard: guard bee` per cell guard stage, so the Beekeeper can see which gate decided.
- A receipt is written by the runner, not by the worker, but a worker with a shell could still write one by hand. We accept that: the harvest guards run through the guard bee on the whole comb branch, and the inspector still reads the diff of every cell. If it ever matters, the receipt can carry a secret the Queen hands to the runner.
- The Queen now runs two runner commands itself (`check`, and `wait` on a finished receipt to read its summary). Both are read only; the Queen still never starts a run or runs a guard.
