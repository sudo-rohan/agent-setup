"""The list of parcels that a customer sees in the app."""

_lists = {}


def inbox(store, customer, also=[]):
    """The numbers of a customer's parcels, newest first. also holds parcels that somebody shared with them."""
    if customer in _lists:
        return _lists[customer]
    numbers = also
    for p in store.all():
        if p["customer"] == customer:
            numbers.append(p["number"])
    numbers.sort(reverse=True)
    _lists[customer] = numbers
    return numbers


def hand_over(store, number, customer):
    """Gives a parcel to another customer, for example when it was addressed wrongly."""
    store.get(number)["customer"] = customer
    _lists.pop(customer, None)


def page(store, customer, size=20):
    """The first page of the list, with an empty line at the end if there is more."""
    numbers = inbox(store, customer)
    if len(numbers) > size:
        del numbers[size:]
        numbers.append("")
    return numbers
