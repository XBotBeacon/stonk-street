"""Upload assets to the STONK STREET group through Roblox Open Cloud.

Why this exists: both places are GROUP-owned, and an image uploaded to a
personal account silently never renders in a group place (that is why the
currency art once never appeared). Until now every image and every FBX had to
be uploaded by hand through Asset Manager / Import 3D. With a group API key,
this does it directly and records what it uploaded.

    python tools/roblox_assets.py check
    python tools/roblox_assets.py upload assets/textures/out/banknote.png
    python tools/roblox_assets.py upload assets/export/Batch8/MGN_MoneyGun.fbx --name "MGN_MoneyGun"
    python tools/roblox_assets.py list

The key is read from %USERPROFILE%\\.stonkstreet.env first, then the repo's
.env. It is NEVER printed, logged or written anywhere else.

Types, from the file extension:
    .png .jpg .jpeg .bmp .tga  -> Decal  (the result is a DECAL id; an
                                  ImageLabel / Texture needs the IMAGE id
                                  behind it — resolve it in Studio with
                                  InsertService:LoadAsset(id) and read the
                                  Decal's .Texture)
    .mp3 .ogg .wav .flac       -> Audio
    .fbx .gltf .glb .rbxm .rbxmx -> Model (insert with InsertService / the
                                  Studio MCP insert_asset; no Import 3D click)

The API key needs, in Creator Dashboard > Open Cloud > API Keys, created
under the GROUP (not your personal account):
    Assets API  ->  asset:read, asset:write
and the group's experience access is not needed for uploads.
"""
import hashlib, json, mimetypes, os, sys, time, urllib.error, urllib.request, uuid

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LOG = os.path.join(REPO, "assets", "uploaded.json")
API = "https://apis.roblox.com"

TYPES = {
    ".png": ("Decal", "image/png"), ".jpg": ("Decal", "image/jpeg"), ".jpeg": ("Decal", "image/jpeg"),
    ".bmp": ("Decal", "image/bmp"), ".tga": ("Decal", "image/tga"),
    ".mp3": ("Audio", "audio/mpeg"), ".ogg": ("Audio", "audio/ogg"), ".wav": ("Audio", "audio/wav"),
    ".flac": ("Audio", "audio/flac"),
    ".fbx": ("Model", "model/fbx"), ".gltf": ("Model", "model/gltf+json"), ".glb": ("Model", "model/gltf-binary"),
    ".rbxm": ("Model", "model/x-rbxm"), ".rbxmx": ("Model", "model/x-rbxm"),
}


def load_env():
    env = {}
    for path in (os.path.join(os.path.expanduser("~"), ".stonkstreet.env"), os.path.join(REPO, ".env")):
        if not os.path.exists(path):
            continue
        with open(path, encoding="utf-8") as f:
            for line in f:
                line = line.strip()
                if not line or line.startswith("#") or "=" not in line:
                    continue
                k, v = line.split("=", 1)
                env.setdefault(k.strip(), v.strip())
    for k in ("ROBLOX_API_KEY", "ROBLOX_GROUP_ID"):
        if os.environ.get(k):
            env[k] = os.environ[k]
    return env


def fail(msg):
    print("ERROR: " + msg)
    sys.exit(1)


def request(method, url, key, body=None, headers=None):
    h = {"x-api-key": key}
    h.update(headers or {})
    req = urllib.request.Request(url, data=body, method=method, headers=h)
    try:
        with urllib.request.urlopen(req, timeout=120) as r:
            return r.status, json.loads(r.read().decode() or "{}")
    except urllib.error.HTTPError as e:
        text = e.read().decode(errors="replace")
        # never echo the request, which carries the key; the body is Roblox's reply
        return e.code, {"error": text[:600]}


def need_key(env):
    key = env.get("ROBLOX_API_KEY", "")
    if not key:
        fail("no ROBLOX_API_KEY. Paste it into .env (repo root) after 'ROBLOX_API_KEY='.")
    return key


def cmd_check(env):
    key = need_key(env)
    print("key: present (%d chars, not shown)" % len(key))
    print("group: " + env.get("ROBLOX_GROUP_ID", "(missing)"))
    status, data = request("POST", API + "/api-keys/v1/introspect", key,
                           json.dumps({"apiKey": key}).encode(), {"Content-Type": "application/json"})
    if status != 200:
        print("introspect: HTTP %d %s" % (status, data.get("error", "")))
        print("(If this fails but uploads work, the key is fine — introspection is a convenience.)")
        return
    print("name: %s" % data.get("name"))
    print("enabled: %s  expired: %s" % (data.get("enabled"), data.get("expired")))
    for s in data.get("scopes", []) or []:
        print("scope: %s %s" % (s.get("name"), ",".join(s.get("operations", []) or [])))


def multipart(fields, file_field, filename, content, ctype):
    boundary = "----stonk" + uuid.uuid4().hex
    out = []
    for name, value in fields.items():
        out.append(("--%s\r\nContent-Disposition: form-data; name=\"%s\"\r\n\r\n%s\r\n" % (boundary, name, value)).encode())
    out.append(("--%s\r\nContent-Disposition: form-data; name=\"%s\"; filename=\"%s\"\r\nContent-Type: %s\r\n\r\n"
                % (boundary, file_field, filename, ctype)).encode())
    out.append(content)
    out.append(("\r\n--%s--\r\n" % boundary).encode())
    return b"".join(out), "multipart/form-data; boundary=" + boundary


def cmd_upload(env, path, name=None, desc=""):
    key = need_key(env)
    group = env.get("ROBLOX_GROUP_ID") or fail("no ROBLOX_GROUP_ID in .env")
    ext = os.path.splitext(path)[1].lower()
    if ext not in TYPES:
        fail("don't know how to upload %s files" % ext)
    atype, ctype = TYPES[ext]
    with open(path, "rb") as f:
        content = f.read()
    digest = hashlib.sha256(content).hexdigest()
    log = json.load(open(LOG, encoding="utf-8")) if os.path.exists(LOG) else []
    for row in log:
        if row.get("sha256") == digest and row.get("assetId"):
            print("already uploaded: %s -> %s %s" % (path, row["type"], row["assetId"]))
            return row["assetId"]

    display = (name or os.path.splitext(os.path.basename(path))[0])[:50]
    req = {"assetType": atype, "displayName": display, "description": desc or "STONK STREET",
           "creationContext": {"creator": {"groupId": str(group)}}}
    body, btype = multipart({"request": json.dumps(req)}, "fileContent", os.path.basename(path), content, ctype)
    status, data = request("POST", API + "/assets/v1/assets", key, body, {"Content-Type": btype})
    if status not in (200, 201):
        fail("upload refused: HTTP %d %s" % (status, data.get("error", data)))
    op = data.get("operationId") or (data.get("path", "").split("/")[-1])
    asset_id = (data.get("response") or {}).get("assetId")
    for _ in range(60):
        if asset_id:
            break
        time.sleep(2)
        status, data = request("GET", API + "/assets/v1/operations/" + op, key)
        if status == 200 and data.get("done"):
            asset_id = (data.get("response") or {}).get("assetId")
            if not asset_id:
                fail("operation finished without an asset id: %s" % json.dumps(data)[:400])
    if not asset_id:
        fail("timed out waiting for operation %s" % op)

    log.append({"file": os.path.relpath(path, REPO).replace(os.sep, "/"), "type": atype, "name": display,
                "assetId": str(asset_id), "sha256": digest, "at": time.strftime("%Y-%m-%d %H:%M")})
    os.makedirs(os.path.dirname(LOG), exist_ok=True)
    with open(LOG, "w", encoding="utf-8") as f:
        json.dump(log, f, indent=2)
    print("uploaded %s -> %s rbxassetid://%s" % (path, atype, asset_id))
    if atype == "Decal":
        print("  (a DECAL id: resolve the image id in Studio before using it on an ImageLabel)")
    return asset_id


def cmd_list():
    if not os.path.exists(LOG):
        print("nothing uploaded yet")
        return
    for row in json.load(open(LOG, encoding="utf-8")):
        print("%-6s %-14s %s  (%s)" % (row["type"], row["assetId"], row["file"], row["at"]))


if __name__ == "__main__":
    args = sys.argv[1:]
    if not args or args[0] in ("-h", "--help"):
        print(__doc__)
    elif args[0] == "check":
        cmd_check(load_env())
    elif args[0] == "list":
        cmd_list()
    elif args[0] == "upload" and len(args) >= 2:
        name = args[args.index("--name") + 1] if "--name" in args else None
        desc = args[args.index("--desc") + 1] if "--desc" in args else ""
        cmd_upload(load_env(), args[1], name, desc)
    else:
        print(__doc__)
