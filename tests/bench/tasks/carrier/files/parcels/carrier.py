"""Talks to the carrier who drives our parcels."""
import json
import time
import urllib.error
import urllib.request


class CarrierError(Exception):
    pass


class Carrier:
    def __init__(self, url, sleep=time.sleep):
        self.url = url
        self.sleep = sleep

    def _call(self, method, path, body=None):
        request = urllib.request.Request(self.url + path, method=method)
        if body is not None:
            request.data = json.dumps(body).encode()
            request.add_header("Content-Type", "application/json")
        try:
            with urllib.request.urlopen(request, timeout=10) as answer:
                return json.load(answer)
        except urllib.error.URLError as e:
            raise CarrierError(str(e)) from e

    def status(self, number):
        return self._call("GET", "/parcels/" + number)["status"]

    def book(self, number, weight):
        """Books a ride and returns its id."""
        return self._call("POST", "/rides", {"number": number, "weight": weight})["id"]
