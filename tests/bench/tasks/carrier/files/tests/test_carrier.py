import unittest

from parcels.carrier import Carrier, CarrierError


class NoConnection(unittest.TestCase):
    def test_gives_up(self):
        with self.assertRaises(CarrierError):
            Carrier("http://127.0.0.1:1", sleep=lambda seconds: None).status("P1")
