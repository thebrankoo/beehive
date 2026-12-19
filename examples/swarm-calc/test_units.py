import unittest

from units import km_to_m


class UnitsTests(unittest.TestCase):
    def test_km_to_m(self):
        self.assertEqual(km_to_m(2), 2000)


if __name__ == "__main__":
    unittest.main()
