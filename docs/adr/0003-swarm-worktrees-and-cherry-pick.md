# Swarm uses manual worktrees and cherry-picks, and bees never resolve conflicts

With `swarm` above 1 the Queen fills independent cells at the same time. Each cell gets its own git worktree under the flight folder (`.beehive/flights/<ID>/worktrees/C<n>`, branch `hive-cell/<ID>/C<n>`), created by the Queen with `git worktree add` from the comb branch HEAD. When a cell is capped, the Queen commits it in the worktree and cherry-picks that one commit onto the comb branch, one at a time in comb order, then removes the worktree and cell branch.

We chose this over three alternatives:

- `isolation: worktree` on the bees. It branches from the default branch, not the comb branch HEAD, so a cell would not see the honey of the cells it depends on.
- Workers sharing one working tree. Parallel edits and guard runs would trample each other.
- Letting a bee merge and resolve conflicts. A conflict resolved by a cheap bee is unreviewed code that skips the cell's guard and inspector.

## Consequences

- The Queen owns every git operation on the comb branch. Workers still never commit.
- The branch is `hive-cell/<ID>/C<n>` because a ref `hive/<ID>/C<n>` would clash with the comb branch `hive/<ID>`.
- The scout declares `Depends on:` and `## Expected files` per cell. The Queen starts cells that are ready and never runs two cells with overlapping expected files at once.
- A cherry-pick conflict is aborted so the comb branch is never left half-merged. The cell gets a sting naming the clashing cell and files and is redone from a fresh worktree off the new comb HEAD as its next attempt. Nobody resolves conflicts.
- A dead cell in a swarm stops new cells, lets running cells finish and merge, stashes the dead cell's changes and lists unstarted cells in `harvest.md`. No grader runs.
- Guards of different cells can clash on shared ports and caches, so `swarm_guards: serial` runs them one at a time and `/beehive:init` warns when it is not set.
- Leftover worktrees or cell branches from an interrupted flight stop a later flight before any bee, and nothing is deleted automatically. Flight resume is not built.
