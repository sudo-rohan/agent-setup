"""Keeps parcels in a JSON file."""
import json
import os


class Store:
    def __init__(self, path):
        self.path = path
        self.parcels = {}
        if os.path.exists(path):
            with open(path, encoding="utf-8") as f:
                self.parcels = {p["number"]: p for p in json.load(f)}

    def add(self, parcel):
        if parcel["number"] in self.parcels:
            raise ValueError("parcel %s exists already" % parcel["number"])
        self.parcels[parcel["number"]] = parcel

    def get(self, number):
        return self.parcels[number]

    def all(self):
        return sorted(self.parcels.values(), key=lambda p: p["number"])

    def save(self):
        with open(self.path, "w", encoding="utf-8") as f:
            json.dump(self.all(), f, indent=2)
