"""A tiny local sink for tools/guidump.luau: POST a body to
http://127.0.0.1:8778/<name> and it is written to docs/mockups/_dumps/<name>.
Studio's plugin context (execute_luau) can reach localhost, which keeps a
big JSON dump out of the chat.

    python tools/dumpsink.py
"""
import http.server, os, re

ROOT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "docs", "mockups", "_dumps")
os.makedirs(ROOT, exist_ok=True)


class H(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        name = re.sub(r"[^A-Za-z0-9_.-]", "_", self.path.strip("/")) or "dump.json"
        n = int(self.headers.get("Content-Length", "0"))
        body = self.rfile.read(n)
        with open(os.path.join(ROOT, name), "wb") as f:
            f.write(body)
        self.send_response(200)
        self.end_headers()
        self.wfile.write(b"ok %d" % len(body))

    def log_message(self, *a):
        pass


http.server.ThreadingHTTPServer(("127.0.0.1", 8778), H).serve_forever()
