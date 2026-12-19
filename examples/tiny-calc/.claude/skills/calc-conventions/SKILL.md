---
name: calc-conventions
description: Conventions for adding or changing operations in calc.py and test_calc.py. Use when adding a calculator function, handling invalid input, or writing calculator tests.
---

# calc-conventions

- Operations are plain module-level functions taking `a, b`.
- Invalid input raises `ValueError` with a lowercase message, never returns None.
- Each function gets one test class in `test_calc.py`, named `Test<FunctionName>`, with an error-path test when it can raise.
