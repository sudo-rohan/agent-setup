from parcels.inbox import hand_over, inbox, page
from parcels.store import Store
from parcels.tracking import new_parcel

def shop(*parcels):
    store = Store("none.json")
    for number, customer in parcels: store.add(new_parcel(number, customer, "ams", "1000", 1))
    return store

store = shop(("P1", "ann"), ("P2", "bob"), ("P3", "ann"))
assert inbox(store, "ann") == ["P3", "P1"]
assert inbox(store, "bob") == ["P2"], "nobody else's parcels"
assert inbox(store, "cat") == []
hand_over(store, "P3", "bob")
assert inbox(store, "ann") == ["P1"], "the parcel is gone for the one who had it"
assert inbox(store, "bob") == ["P3", "P2"]
store.add(new_parcel("P4", "ann", "ams", "1000", 1))
assert inbox(store, "ann") == ["P4", "P1"], "a new parcel shows up"
shared = ["P9"]
assert inbox(store, "ann", shared) == ["P9", "P4", "P1"] and shared == ["P9"], "what the caller passed stays as it was"
assert inbox(store, "ann") == ["P4", "P1"], "what was shared once isn't shared for good"
inbox(store, "ann").clear()
assert inbox(store, "ann") == ["P4", "P1"], "the caller can't change the next answer"
other = shop(("X1", "ann"))
assert inbox(other, "ann") == ["X1"], "another store has other parcels"
many = shop(*[("N%02d" % i, "dan") for i in range(25)])
assert page(many, "dan", 2) == ["N24", "N23", ""]
assert len(inbox(many, "dan")) == 25 and page(many, "dan", 30) == inbox(many, "dan")
