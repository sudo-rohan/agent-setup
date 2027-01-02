import os, tempfile
from parcels import reports
from parcels.store import Store
from parcels.tracking import is_late, new_parcel, record

def utc(day, hour, minute=0):  # January 2026
    return 1767225600 + (day - 1) * 86400 + hour * 3600 + minute * 60

store = Store(os.path.join(tempfile.mkdtemp(), "p.json"))
def add(number, depot, at=None, due=None):
    p = new_parcel(number, "ann", depot, "1000", 1, due)
    store.add(p)
    if at: record(p, "delivered", at)
    return p

add("A1", "akl", utc(1, 19))      # 08:00 on the 2nd in Auckland
add("A2", "akl", utc(2, 3))       # 16:00 on the 2nd
add("A3", "akl", utc(2, 11, 30))  # 00:30 on the 3rd
add("S1", "sfo", utc(3, 4))       # 20:00 on the 2nd in San Francisco
add("M1", "ams", utc(2, 23, 30))  # 00:30 on the 3rd in Amsterdam
assert reports.daily(store, "akl", "2026-01-02") == ["08:00 A1 1000", "16:00 A2 1000"]
assert reports.daily(store, "akl", "2026-01-01") == []
assert reports.daily(store, "akl", "2026-01-03") == ["00:30 A3 1000"]
assert reports.daily(store, "sfo", "2026-01-02") == ["20:00 S1 1000"]
assert reports.daily(store, "ams", "2026-01-03") == ["00:30 M1 1000"]
assert reports.busiest_day(store, "akl") == "2026-01-02", "the busiest day has the same mistake"
# So does the question of whether something is late.
assert is_late(add("A4", "akl", due="2026-01-02"), utc(2, 12)), "it is the 3rd in Auckland"
assert not is_late(add("S2", "sfo", due="2026-01-02"), utc(3, 4)), "it is still the 2nd in San Francisco"
assert not is_late(add("S3", "sfo", utc(3, 7), due="2026-01-02"), utc(9, 0)), "delivered on the day itself"
assert is_late(add("A5", "akl", utc(2, 12), due="2026-01-02"), utc(9, 0))
assert reports.late(store, utc(3, 4)) == ["A4", "A5"]
