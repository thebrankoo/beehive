import unittest

from shapes import area_square


class ShapesTests(unittest.TestCase):
    def test_area_square(self):
        self.assertEqual(area_square(3), 9)


if __name__ == "__main__":
    unittest.main()
