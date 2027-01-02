"""What the depots see each morning."""
from .dates import clock, day_of
from .tracking import delivered_at, is_late


def daily(store, depot, day):
    """The parcels that a depot delivered on a day, first one first."""
    done = [(delivered_at(p), p) for p in store.all() if p["depot"] == depot and delivered_at(p)]
    done = [(at, p) for at, p in done if day_of(at, depot) == day]
    return ["%s %s %s" % (clock(at, depot), p["number"], p["zip"]) for at, p in sorted(done, key=lambda d: d[0])]


def busiest_day(store, depot):
    """The day with the most deliveries. If there are several, the first."""
    days = {}
    for p in store.all():
        if p["depot"] == depot and delivered_at(p):
            day = day_of(delivered_at(p), depot)
            days[day] = days.get(day, 0) + 1
    return min(days, key=lambda d: (-days[d], d)) if days else None


def late(store, now):
    return [p["number"] for p in store.all() if is_late(p, now)]
