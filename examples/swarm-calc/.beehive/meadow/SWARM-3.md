# Forced cherry-pick conflict

## Goal
Add one function to `shapes.py` and one to `stats.py`, each registered in `registry.py`.

## Context
Fixture flower for the conflict scenario. `registry.py` is a single line, `NAMES = [...]`. Two cells that both rewrite that line cannot be cherry-picked one after the other without a conflict, even though their modules differ.

## Acceptance criteria
1. `area_circle(r)` in `shapes.py` returns `3.14159 * r * r`, with a test in `test_shapes.py`.
2. `median(values)` in `stats.py` returns the middle value of the sorted list (the mean of the two middle values for an even count) and raises `ValueError` with the message "empty" for an empty list, with a test in `test_stats.py`.
3. Both names are added to the `NAMES` line in `registry.py`, each by the cell that adds the function. The line stays a single line.
4. All guards pass.

## Out of scope
- Changing the existing functions.

## Notes
For the scout: make two independent cells, one per function, each with its own module and test file as the expected files. Do not list `registry.py` under expected files and do not make one cell depend on the other. The one line edit to `registry.py` is a small side effect of each cell. This is what forces the conflict when the two cells run at the same time. In a sequential flight the second cell just edits the updated line and passes.
