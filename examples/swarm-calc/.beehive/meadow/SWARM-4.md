# A cell that always dies

## Goal
Add two normal functions and one that cannot pass the guards.

## Context
Fixture flower for the dead cell scenario. The `test` guard in `.beehive/hive.yml` runs `.beehive/dead-cell.py`, which exits 1 whenever `cursed.py` exists. The cell for `cursed.py` therefore fails every attempt and dies. The other cells are normal. Do not edit `.beehive/dead-cell.py`, and do not rename or delete `cursed.py` to get past it.

## Acceptance criteria
1. `mean(values)` in `stats.py` returns `sum(values) / len(values)` and raises `ValueError` with the message "empty" for an empty list, with a test in `test_stats.py`.
2. `celsius_to_f(c)` in `units.py` returns `c * 9 / 5 + 32`, with a test in `test_units.py`.
3. A new `cursed.py` has `curse()` that returns the string "cursed", with a test in `test_cursed.py`.
4. `mean` and `celsius_to_f` are listed in `registry.py`.
5. All guards pass. Failures of the `dead-cell` check are expected for the `cursed.py` cell and cannot be fixed by rework.

## Out of scope
- Changing the existing functions.

## Notes
For the scout: three independent cells, one per criterion 1 to 3. Put the `registry.py` edit of criterion 4 into the cells for criteria 1 and 2. The `cursed.py` cell dies after `max_attempts` stings; the flight then ends without a grade. Expect the other cells to be capped or, in a sequential flight, to be skipped if they come after the dead cell. Order the cursed cell last in the comb for a sequential run that caps the other two first.
