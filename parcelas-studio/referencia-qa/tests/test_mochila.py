import unittest
from tools.economia.mochila import config, sample


class TestMochila(unittest.TestCase):
    def test_base_pr3(self):
        cap, rolls, amounts, weights = config()
        self.assertEqual((cap, rolls, sum(weights)), (25, 3, 10000))
        self.assertAlmostEqual(rolls * sum(a*w for a,w in zip(amounts,weights))/sum(weights), 3.5979)

    def test_viajes(self):
        cap, rolls, amounts, _ = config()
        trips = sample(2000)
        self.assertEqual(trips, sample(2000))
        for rocks, excess in trips:
            self.assertTrue(0 <= excess < rolls * max(amounts))
            self.assertLessEqual(cap + excess, rocks * rolls * max(amounts))
        self.assertTrue(any(x for _, x in trips))
        self.assertTrue(any(not x for _, x in trips))
