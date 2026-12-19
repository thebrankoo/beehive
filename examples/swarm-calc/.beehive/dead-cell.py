"""Fixture check for a cell that always dies: fails whenever `cursed.py` exists.

Only flower SWARM-4 asks for `cursed.py`, so every other flight passes this check.
Never edit this script and never delete `cursed.py` to get past it.
"""
import os
import sys

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
if os.path.exists(os.path.join(root, "cursed.py")):
    print("dead-cell: cursed.py exists, failing on purpose (dead cell fixture). No rework can pass this.")
    sys.exit(1)
print("dead-cell: no cursed.py, pass")
