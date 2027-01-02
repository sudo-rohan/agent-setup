import json, os, tempfile
from parcels import partner, reports
from parcels.store import Store
from parcels.tracking import new_parcel, record

path = os.path.join(tempfile.mkdtemp(), "p.json")
old = {"number": "P1", "customer": "ann", "depot": "ams", "zip": "1012AB", "weight": 5, "due": None, "events": [{"what": "delivered", "at": 1767355200}]}
with open(path, "w") as f: json.dump([old], f)
store = Store(path)
assert store.get("P1")["postcode"] == "1012AB", "an old file still loads"
assert "zip" not in store.get("P1")
store.add(new_parcel(number="P2", customer="bob", depot="ams", postcode="9000", weight=7))
store.save()
with open(path) as f: saved = json.load(f)
assert [p["postcode"] for p in saved] == ["1012AB", "9000"] and not any("zip" in p for p in saved)
again = Store(path)
assert again.get("P1")["postcode"] == "1012AB" and again.get("P2")["postcode"] == "9000"
assert partner.find_by_postcode(again, "90") == ["P2"]
assert partner.export(again) == [{"number": "P1", "zip": "1012AB", "weight": 5}, {"number": "P2", "zip": "9000", "weight": 7}], "the partner reads zip"
assert reports.daily(again, "ams", "2026-01-02") == ["13:00 P1 1012AB"]
