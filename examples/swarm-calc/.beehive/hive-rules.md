# Hive rules
- Plain Python 3, standard library only.
- Every public function has a unit test in the test file that matches its module (`stats.py` and `test_stats.py`).
- Every function in a module is listed in `registry.py`, and `test_registry.py` checks the list.
- Guards (build, tests) live in .beehive/hive.yml, not here.
