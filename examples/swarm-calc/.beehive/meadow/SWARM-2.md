# Overlapping files

## Goal
Add two functions that live in the same module, and one that does not.

## Context
Fixture flower for the overlap scenario: two cells must edit `stats.py` and `test_stats.py`, so they overlap on files and must run one after the other.

## Acceptance criteria
1. `median(values)` in `stats.py` returns the middle value of the sorted list (the mean of the two middle values for an even count) and raises `ValueError` with the message "empty" for an empty list.
2. `mode(values)` in `stats.py` returns the most common value (the smallest one on a tie) and raises `ValueError` with the message "empty" for an empty list.
3. `miles_to_km(m)` in `units.py` returns `m * 1.609344`.
4. Every new function has a test in the test file of its module and is listed in `registry.py`.
5. All guards pass.

## Out of scope
- Changing the existing functions.

## Notes
For the scout: criteria 1 and 2 are separate cells on purpose, and both list `stats.py` and `test_stats.py` as expected files. Criterion 3 is independent of them. Do not merge criteria 1 and 2 into one cell.
