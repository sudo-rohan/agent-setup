"""What we send to the partner who does the last mile. They read these names, so they can't change."""


def export(store):
    return [{"number": p["number"], "zip": p["zip"], "weight": p["weight"]} for p in store.all()]


def find_by_zip(store, prefix):
    """Used by the service desk."""
    return [p["number"] for p in store.all() if p["zip"].startswith(prefix)]
