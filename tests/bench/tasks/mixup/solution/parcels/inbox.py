"""The list of parcels that a customer sees in the app."""


def inbox(store, customer, also=()):
    """The numbers of a customer's parcels, newest first. also holds parcels that somebody shared with them."""
    return sorted([*also, *(p["number"] for p in store.all() if p["customer"] == customer)], reverse=True)


def hand_over(store, number, customer):
    """Gives a parcel to another customer, for example when it was addressed wrongly."""
    store.get(number)["customer"] = customer


def page(store, customer, size=20):
    """The first page of the list, with an empty line at the end if there is more."""
    numbers = inbox(store, customer)
    return numbers[:size] + [""] if len(numbers) > size else numbers
