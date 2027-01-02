"""Talks to the carrier who drives our parcels."""
import http.client
import json
import time
import urllib.error
import urllib.request
import uuid


TRIES = 4
LONGEST_WAIT = 30


class CarrierError(Exception):
    pass


class Carrier:
    def __init__(self, url, sleep=time.sleep):
        self.url = url
        self.sleep = sleep

    def _call(self, method, path, body=None, key=None):
        for attempt in range(1, TRIES + 1):
            request = urllib.request.Request(self.url + path, method=method)
            if body is not None:
                request.data = json.dumps(body).encode()
                request.add_header("Content-Type", "application/json")
            if key is not None:
                request.add_header("Idempotency-Key", key)
            wait = 2 ** (attempt - 1)
            try:
                with urllib.request.urlopen(request, timeout=10) as answer:
                    return json.load(answer)
            except urllib.error.HTTPError as e:
                if e.code != 429 and e.code < 500:
                    raise CarrierError(str(e)) from e
                error, asked = e, e.headers.get("Retry-After") or ""
                if asked.isdigit():
                    wait = min(int(asked), LONGEST_WAIT)
            except (OSError, http.client.HTTPException) as e:
                error = e
            if attempt < TRIES:
                self.sleep(wait)
        raise CarrierError(str(error)) from error

    def status(self, number):
        return self._call("GET", "/parcels/" + number)["status"]

    def book(self, number, weight):
        """Books a ride and returns its id."""
        return self._call("POST", "/rides", {"number": number, "weight": weight}, key=str(uuid.uuid4()))["id"]
