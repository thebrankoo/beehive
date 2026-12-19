import unittest

import registry
import shapes
import stats
import units


class RegistryTests(unittest.TestCase):
    def test_every_name_is_a_function(self):
        for name in registry.NAMES:
            found = [m for m in (shapes, stats, units) if callable(getattr(m, name, None))]
            self.assertEqual(len(found), 1, name)

    def test_names_are_unique(self):
        self.assertEqual(len(registry.NAMES), len(set(registry.NAMES)))


if __name__ == "__main__":
    unittest.main()
