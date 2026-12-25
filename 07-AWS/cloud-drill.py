"""Run a local release drill. Python 3.8+, no packages or cloud account."""
import json
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from http.client import HTTPConnection
from threading import Thread
from time import monotonic

class App(BaseHTTPRequestHandler):
    def do_GET(self):
        code, data = 404, {"error": "unknown path"}
        if self.path == "/":
            code, data = 200, {"alive": True}
        elif self.path == "/api/v1/issues":
            code, data = (200, [{"id": 101}]) if self.server.release == "v1" else (
                503, {"error": "dependency unavailable"})
        body = json.dumps(data).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass

def probe(server, path):
    conn = HTTPConnection(*server.server_address, timeout=3)
    start = monotonic()
    try:
        conn.request("GET", path)
        response = conn.getresponse()
        body = json.loads(response.read())
        print(server.release, path, response.status, round((monotonic()-start)*1000, 2), "ms", body)
        return response.status, body
    finally:
        conn.close()

def check(server):
    root, _ = probe(server, "/")
    code, data = probe(server, "/api/v1/issues")
    return root == 200 and code == 200 and data == [{"id": 101}]

with ThreadingHTTPServer(("127.0.0.1", 0), App) as server:
    worker = Thread(target=server.serve_forever, daemon=True)
    worker.start()
    try:
        server.release = "v1"
        if not check(server):
            raise SystemExit("No good baseline")
        server.release = "v2"
        if check(server):
            raise SystemExit("Expected the injected failure")
        print("Regression detected. Restoring v1.")
        server.release = "v1"
        if not check(server):
            raise SystemExit("Recovery failed")
        print("PASS: issue 101 is readable again")
    finally:
        server.shutdown()
        worker.join()
