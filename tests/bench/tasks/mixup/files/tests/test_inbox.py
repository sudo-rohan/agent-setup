import unittest

from parcels.inbox import inbox
from parcels.store import Store
from parcels.tracking import new_parcel


class Inbox(unittest.TestCase):
    def test_own_parcels(self):
        store = Store("does-not-exist.json")
        store.add(new_parcel("P1", "test-ann", "ams", "1012AB", 500))
        store.add(new_parcel("P2", "test-ann", "ams", "1012AB", 500))
        self.assertEqual(inbox(store, "test-ann"), ["P2", "P1"])
