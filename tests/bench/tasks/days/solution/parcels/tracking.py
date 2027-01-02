"""What has happened to a parcel."""
from .dates import day_of


def new_parcel(number, customer, depot, zip, weight, due=None):
    return {"number": number, "customer": customer, "depot": depot, "zip": zip,
            "weight": weight, "due": due, "events": []}


def record(parcel, what, at):
    parcel["events"].append({"what": what, "at": at})


def status(parcel):
    return parcel["events"][-1]["what"] if parcel["events"] else "announced"


def delivered_at(parcel):
    for event in parcel["events"]:
        if event["what"] == "delivered":
            return event["at"]
    return None


def is_late(parcel, now):
    """due is a day, such as "2027-01-02". A parcel is late from the day after."""
    if parcel["due"] is None:
        return False
    return day_of(delivered_at(parcel) or now, parcel["depot"]) > parcel["due"]
