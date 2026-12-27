"""Localhost-only resync server for when the Rojo plugin has dropped.

GET /manifest      -> JSON list of {inst, cls, file, bytes, lf} computed fresh from disk
GET /file?p=<rel>  -> raw bytes of src/<rel>
GET /stamp         -> {hash, files}: the build stamp of the code on disk now (tools/stamp.py)

Mapping mirrors default.project.json. Pair with tools/resync.luau (paste into
the Studio MCP / command bar in EDIT mode). Binds 127.0.0.1 only.
"""
import http.server, json, os, sys, urllib.parse

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
try:
    import stamp  # the build stamp (tools/stamp.py); optional
except Exception:  # pragma: no cover
    stamp = None

ROOT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "src")
MOUNTS = {
    "shared": "ReplicatedStorage.Shared",
    "server": "ServerScriptService.Server",
    "client": "StarterPlayer.StarterPlayerScripts.Client",
    "replicatedfirst": "ReplicatedFirst.Boot",
}
CR = bytes([13])


def manifest():
    out = []
    for top, inst_root in MOUNTS.items():
        base = os.path.join(ROOT, top)
        for dirpath, _, files in os.walk(base):
            for fn in files:
                if not fn.endswith(".luau"):
                    continue
                full = os.path.join(dirpath, fn)
                rel_dir = os.path.relpath(dirpath, base)
                parts = [] if rel_dir == "." else rel_dir.replace(os.sep, "/").split("/")
                if fn.endswith(".server.luau"):
                    name, cls = fn[:-len(".server.luau")], "Script"
                elif fn.endswith(".client.luau"):
                    name, cls = fn[:-len(".client.luau")], "LocalScript"
                else:
                    name, cls = fn[:-len(".luau")], "ModuleScript"
                with open(full, "rb") as fh:
                    raw = fh.read()
                out.append({
                    "inst": ".".join([inst_root] + parts + [name]),
                    "cls": cls,
                    "file": os.path.relpath(full, ROOT).replace(os.sep, "/"),
                    "bytes": len(raw),
                    # Rojo sometimes strips CR on sync; the same file then
                    # reads this many bytes in Studio. Either count is current.
                    "lf": len(raw.replace(CR, b"")),
                })
    return out


class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        u = urllib.parse.urlparse(self.path)
        if u.path == "/manifest":
            # a resync always carries a fresh build stamp
            if stamp:
                try:
                    stamp.write()
                except Exception:
                    pass
            body = json.dumps(manifest()).encode()
        elif u.path == "/stamp":
            digest, n = stamp.compute() if stamp else ("unknown", 0)
            body = json.dumps({"hash": digest, "files": n}).encode()
        elif u.path == "/file":
            rel = urllib.parse.parse_qs(u.query)["p"][0]
            full = os.path.normpath(os.path.join(ROOT, rel))
            if not full.startswith(ROOT):
                self.send_response(403); self.end_headers(); return
            with open(full, "rb") as f:
                body = f.read()
        else:
            self.send_response(404); self.end_headers(); return
        self.send_response(200)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *a):
        pass


def stamp_watch():
    # keep src/shared/BuildStamp.luau current while serving, so Rojo's live
    # sync carries it too (it only rewrites the file when the hash moves)
    import time
    while True:
        try:
            stamp.write()
        except Exception:
            pass
        time.sleep(3)


if __name__ == "__main__":
    if stamp:
        import threading
        threading.Thread(target=stamp_watch, daemon=True).start()
    http.server.ThreadingHTTPServer(("127.0.0.1", 8777), H).serve_forever()
