# Parallel and dependent cells

## Goal
Add three independent functions to the three modules, then a report that uses two of them.

## Context
swarm-calc has `shapes.py`, `stats.py`, `units.py` and `registry.py`. Fixture flower for the parallel scenario: three cells that need nothing from each other, and one cell that needs two of them.

## Acceptance criteria
1. `area_circle(r)` in `shapes.py` returns `3.14159 * r * r`.
2. `mean(values)` in `stats.py` returns `sum(values) / len(values)` and raises `ValueError` with the message "empty" for an empty list.
3. `celsius_to_f(c)` in `units.py` returns `c * 9 / 5 + 32`.
4. A new `report.py` has `summary(values, r)` that returns the string `"mean=<mean> area=<area_circle>"` using `stats.mean` and `shapes.area_circle`.
5. Every new function has a test in the test file of its module (`test_report.py` for `report.py`). `area_circle`, `mean` and `celsius_to_f` are also listed in `registry.py`; `summary` is not.
6. All guards pass.

## Out of scope
- Changing the existing functions.

## Notes
For the scout: criteria 1 to 3 are independent cells (one module each), criterion 4 is a cell that depends on the cells for 1 and 2. Add each registry name in the same cell as its function, so the three module cells also touch `registry.py`: list it among their expected files if you want them serialised, or leave it out to see a conflict redo. Either is a valid run.
