import json, threading
from http.server import BaseHTTPRequestHandler, HTTPServer
from parcels.carrier import Carrier, CarrierError

plan, seen = [], []
class Fake(BaseHTTPRequestHandler):
    def answer(self):
        body = self.rfile.read(int(self.headers.get("Content-Length") or 0))
        seen.append((self.command, self.path, self.headers.get("Idempotency-Key"), body))
        code, headers = plan.pop(0) if plan else (200, {})
        if code is None: self.close_connection = True; return  # hangs up without an answer
        text = json.dumps({"status": "on its way", "id": "R1"}).encode()
        self.send_response(code)
        for k, v in {"Content-Length": str(len(text)), **headers}.items(): self.send_header(k, v)
        self.end_headers(); self.wfile.write(text)
    do_GET = do_POST = answer
    def log_message(self, *a): pass
server = HTTPServer(("127.0.0.1", 0), Fake)
threading.Thread(target=server.serve_forever, daemon=True).start()
waits = []
c = Carrier("http://127.0.0.1:%d" % server.server_port, sleep=waits.append)
def run(answers, call):
    plan[:], seen[:], waits[:] = answers, [], []
    try: return call()
    except CarrierError: return "error"
status = lambda: c.status("P1")
book = lambda: c.book("P1", 500)
bad = (503, {})
assert run([], status) == "on its way" and len(seen) == 1 and waits == []
assert run([bad, bad, bad], status) == "on its way" and waits == [1, 2, 4], waits
assert run([bad] * 5, status) == "error" and len(seen) == 4 and waits == [1, 2, 4], "no wait after the last try"
assert run([(429, {"Retry-After": "7"}), bad], status) == "on its way" and waits == [7, 2], waits
assert run([(503, {"Retry-After": "3600"})], status) == "on its way" and waits == [30], waits
assert run([(503, {"Retry-After": "Wed, 21 Oct 2026 07:28:00 GMT"})], status) == "on its way" and waits == [1], "a date is not a number of seconds"
for code in (400, 404, 409, 422): assert run([(code, {})], status) == "error" and len(seen) == 1 and waits == [], code
assert run([(None, {}), bad], book) == "R1" and len(seen) == 3, "a connection that breaks off"
keys = {s[2] for s in seen}
assert len(keys) == 1 and None not in keys, "the same key for each try of one booking"
assert json.loads(seen[-1][3]) == {"number": "P1", "weight": 500}
run([], book); second = seen[0][2]
run([], book); third = seen[0][2]
assert len(keys | {second, third}) == 3, "another booking has another key, even for the same parcel"
