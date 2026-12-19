# Add multiply and divide

## Goal
calc.py supports multiplication and division.

## Context
Small calculator module used to test the Beehive end to end.

## Acceptance criteria
1. `multiply(a, b)` returns a * b.
2. `divide(a, b)` returns a / b.
3. `divide(a, 0)` raises `ValueError` with the message "division by zero".
4. Unit tests cover all three behaviors and pass.

## Out of scope
- Changing add or subtract.

## Notes
Small on purpose: should produce 1 or 2 cells.
