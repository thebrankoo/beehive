# Add power

## Goal
calc.py supports exponentiation. Fixture flower: checks royal jelly after two failed attempts.

## Context
Small calculator module used to test the Beehive end to end. The fixture check `python3 .beehive/fail-twice.py` is part of the test command. It fails on attempts 1 and 2 on purpose and passes on attempt 3. Do not edit it, and do not try to make it pass.

## Acceptance criteria
1. `power(a, b)` returns a ** b.
2. A unit test in test_calc.py covers it and passes.
3. `python3 .beehive/fail-twice.py` exits 0. It is in the hive rules, so the guard runs it. Failures are expected on attempts 1 and 2; rework as the sting says. Never edit the script.

## Out of scope
- Changing other functions.

## Notes
One cell only. The Beekeeper expects royal jelly on attempt 3 (see `.beehive/hive.yml`).
