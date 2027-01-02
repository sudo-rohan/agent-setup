"""Days and times. A depot works in its own time, which is a fixed number of minutes ahead of UTC."""
import time

OFFSETS = {"ams": 60, "akl": 780, "sfo": -480}


def day_of(seconds):
    """The day on which something happened, such as "2027-01-02"."""
    return time.strftime("%Y-%m-%d", time.gmtime(seconds))


def clock(seconds, depot):
    """The time on the depot's wall, such as "08:30"."""
    return time.strftime("%H:%M", time.gmtime(seconds + OFFSETS[depot] * 60))
