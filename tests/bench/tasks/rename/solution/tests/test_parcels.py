import os
import tempfile
import unittest

from parcels import partner, reports
from parcels.store import Store
from parcels.tracking import is_late, new_parcel, record, status

NOON = 1767355200  # 2026-01-02, 12:00 in UTC


class Parcels(unittest.TestCase):
    def setUp(self):
        self.folder = tempfile.TemporaryDirectory()
        self.addCleanup(self.folder.cleanup)
        self.store = Store(os.path.join(self.folder.name, "parcels.json"))

    def add(self, number, depot="ams", postcode="1012AB", due=None):
        parcel = new_parcel(number, "ann", depot, postcode, 500, due)
        self.store.add(parcel)
        return parcel

    def test_status(self):
        parcel = self.add("P1")
        self.assertEqual(status(parcel), "announced")
        record(parcel, "delivered", NOON)
        self.assertEqual(status(parcel), "delivered")

    def test_saves(self):
        self.add("P1")
        self.store.save()
        self.assertEqual(Store(self.store.path).get("P1")["postcode"], "1012AB")

    def test_daily(self):
        record(self.add("P1"), "delivered", NOON)
        self.assertEqual(reports.daily(self.store, "ams", "2026-01-02"), ["13:00 P1 1012AB"])
        self.assertEqual(reports.busiest_day(self.store, "ams"), "2026-01-02")

    def test_late(self):
        parcel = self.add("P1", due="2026-01-01")
        self.assertTrue(is_late(parcel, NOON))
        self.assertEqual(reports.late(self.store, NOON), ["P1"])

    def test_partner(self):
        self.add("P1")
        self.assertEqual(partner.export(self.store), [{"number": "P1", "zip": "1012AB", "weight": 500}])
        self.assertEqual(partner.find_by_postcode(self.store, "10"), ["P1"])


if __name__ == "__main__":
    unittest.main()
