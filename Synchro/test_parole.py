import math
import unittest
from analyser import courbe, RATE


class TestParole(unittest.TestCase):
    def test_pauses(self):
        pause = [0] * (RATE // 2)
        son = [int(5000 * math.sin(i * 2 * math.pi * 440 / RATE)) for i in range(RATE)]
        piste = courbe(pause + son + pause + son)
        v = piste['Parole']
        self.assertEqual(piste['secondes'], 3)
        self.assertEqual(len(v), 91)
        self.assertEqual(v[:16], [0.] * 16)
        self.assertGreater(v[20], .9)
        self.assertEqual(v[55], 0.)
        self.assertGreater(v[65], .9)
        self.assertEqual(v[-1], 0.)
        self.assertTrue(all(0 <= x <= 1 for x in v))

    def test_invalide(self):
        for pcm in ([], [0] * RATE, [1] * RATE):
            with self.assertRaises(ValueError):
                courbe(pcm)


if __name__ == '__main__':
    unittest.main()
