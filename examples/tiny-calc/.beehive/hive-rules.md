# Hive rules
## Build
python3 -m py_compile calc.py
## Lint
none
## Test
python3 -m unittest -v
python3 .beehive/fail-twice.py
## Fast test (optional)
none
## Project rules
- Plain Python 3, standard library only.
- Every public function has a unit test in test_calc.py.
