"""Fixture check for royal jelly: fails until the Queen has stung cell C1 of flight CALC-2 twice.

Stateless (it matches the sting heading `## Attempt <n> - stung by ...` that the Queen writes): attempt 1 has no sting, attempt 2 has "Attempt 1" in the sting, attempt 3 has "Attempt 2".
It passes (exit 0) outside flight CALC-2, so other flowers are not affected.
"""
import os
import sys

here = os.path.dirname(os.path.abspath(__file__))
flight = os.path.join(here, "flights", "CALC-2")
if not os.path.isdir(flight):
    print("fail-twice: not flying CALC-2, pass")
    sys.exit(0)
sting = os.path.join(flight, "cells", "C1.sting.md")
text = open(sting).read() if os.path.exists(sting) else ""
if "Attempt 2 " in text:
    print("fail-twice: stung twice already, pass")
    sys.exit(0)
print("fail-twice: failing on purpose (royal jelly fixture). Fix nothing; the next attempt will pass.")
sys.exit(1)
