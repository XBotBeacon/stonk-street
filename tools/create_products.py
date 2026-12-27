"""
create_products.py — create STONK STREET's gamepasses and developer products
through Roblox Open Cloud. WRITTEN 2026-10-02, NEVER RUN.

Creating a priced product is Andrew's call, so this script does nothing
unless you pass --create. Without it, it prints the plan and exits without a
single network call. The list below is docs/MONETIZATION_SETUP.md; keep them
in step.

    python tools/create_products.py                 # print the plan (no network)
    python tools/create_products.py --create        # create the READY rows
    python tools/create_products.py --create --all  # also the five passes whose
                                                    # content is NOT built yet (don't)

It prints each new id and the exact line to paste into
src/shared/Config.luau (Config.ROBUX is append-only: the paste goes in a block
before the final `return Config`, see MONETIZATION_SETUP.md §3).

The key is read from %USERPROFILE%\\.stonkstreet.env first, then the repo's
.env (same as tools/roblox_assets.py) and is never printed. The key needs the
game-pass:write and developer-product:write scopes on universe
ROBLOX_UNIVERSE_ID.

Endpoints (Open Cloud, checked against the docs on 2026-10-02 — if Roblox has
moved them, the error body is printed and nothing else happens):
    POST https://apis.roblox.com/game-passes/v1/universes/{u}/game-passes
         multipart: name, description, price, isForSale, imageFile (optional)
    POST https://apis.roblox.com/developer-products/v2/universes/{u}/developer-products
         multipart: name, description, price, isForSale
"""

import json
import os
import sys
import urllib.error
import urllib.request
import uuid

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# sku, kind, name, price (R$), description, ready
# Updated 2026-10-24: every SKU in Config.ROBUX at the OCT6 PRICES, descriptions
# copied from Config/ConfigLate, and all 14 deliver (Config.PURCHASES.DELIVERS).
ROWS = [
    ("PASS_FLOOR_BOSS", "pass", "The Floor Boss", 99,
     "The corner desk, gold on everything, and a nameplate you type yourself.", True),
    ("PASS_WARDROBE", "pass", "The Wardrobe", 79,
     "Four suits that should not be worn to work. Stacks with the Cash suits.", True),
    ("PASS_GOLD_FLEX", "pass", "Gold Flex Kit", 49,
     "A gold money gun, and the notes it fires carry your face.", True),
    ("BUNDLE_SIGNING_BONUS", "pass", "The Signing Bonus", 49,
     "Your first day, dressed. Three Cash items, unlocked outright.", True),
    ("PASS_COURSE", "pass", "The Corner Office Course Pass", 39,
     "THE CORNER OFFICE PUTTER (navy, gold sight line), a ticker-tape trail, a gold flag when you hole out, and a LAST tick on the power meter.", True),
    ("PASS_CHANT", "pass", "The Chant", 35,
     "The chest-thump, the hum, and two more. Everyone on the floor can hear it.", True),
    ("PASS_LOADOUT", "pass", "Extra Loadout Slots", 25,
     "Save three full loadouts and switch between them at the desk.", True),
    ("PASS_DESK_MOVES", "pass", "The Desk Moves", 25,
     "Four office emotes: the slow clap, the phone to the ear, the desk lean and the finger guns.", True),
    ("BUNDLE_EXECUTIVE", "pass", "The Executive Package", 179,
     "All five passes in one: The Floor Boss, The Wardrobe, Gold Flex Kit, The Chant and Extra Loadout Slots.", True),
    ("PROD_BAND", "product", "The Band", 39,
     "The band (chimpanzees, in shakos) comes out of the lift, marches one lap of the floor and goes back in. The banner says who hired them.", True),
    ("PROD_RAIN", "product", "Make It Rain", 25,
     "For 20 seconds notes fall from the ceiling over every desk on the floor, each with your face on it. The banner says who paid.", True),
    ("PROD_ROUND", "product", "A Round For The Floor", 15,
     "Everyone on the floor gets a bottle, and the banner says who bought it.", True),
    ("PROD_BELL", "product", "Ring The Bell", 10,
     "You ring the brass bell by the lift. Everyone on the floor hears it, and the banner says it was you.", True),
    ("PROD_SNACK", "product", "A Snack From The Machine", 5,
     "Six labelled buttons. You get the one you pressed. You can hold it and eat it.", True),
]
ICONS = os.path.join(REPO, "assets", "icons", "robux")  # <SKU>.png, 512x512 (docs/ASSETPACK_2026-10-24.md)


def load_env():
    env = {}
    for path in (os.path.join(os.path.expanduser("~"), ".stonkstreet.env"), os.path.join(REPO, ".env")):
        if os.path.exists(path):
            with open(path, encoding="utf-8") as f:
                for line in f:
                    line = line.strip()
                    if not line or line.startswith("#") or "=" not in line:
                        continue
                    k, v = line.split("=", 1)
                    env.setdefault(k.strip(), v.strip())
    for k in ("ROBLOX_API_KEY", "ROBLOX_UNIVERSE_ID"):
        if os.environ.get(k):
            env[k] = os.environ[k]
    return env


def multipart(fields, image=None):
    boundary = "----stonk" + uuid.uuid4().hex
    out = []
    for k, v in fields.items():
        out.append(("--%s\r\nContent-Disposition: form-data; name=\"%s\"\r\n\r\n%s\r\n" % (boundary, k, v)).encode("utf-8"))
    if image:
        with open(image, "rb") as f:
            data = f.read()
        out.append(("--%s\r\nContent-Disposition: form-data; name=\"imageFile\"; filename=\"%s\"\r\n"
                    "Content-Type: image/png\r\n\r\n" % (boundary, os.path.basename(image))).encode("utf-8") + data + b"\r\n")
    out.append(("--%s--\r\n" % boundary).encode("utf-8"))
    return b"".join(out), "multipart/form-data; boundary=" + boundary


def icon_for(sku):
    path = os.path.join(ICONS, sku + ".png")
    return path if os.path.exists(path) else None


def create(key, universe, kind, name, price, desc, sku=""):
    if kind == "pass":
        url = "https://apis.roblox.com/game-passes/v1/universes/%s/game-passes" % universe
    else:
        url = "https://apis.roblox.com/developer-products/v2/universes/%s/developer-products" % universe
    body, ctype = multipart({"name": name, "description": desc, "price": str(price), "isForSale": "true"}, icon_for(sku))
    req = urllib.request.Request(url, data=body, method="POST",
                                 headers={"x-api-key": key, "Content-Type": ctype})
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            data = json.loads(r.read().decode("utf-8") or "{}")
    except urllib.error.HTTPError as e:
        print("  FAILED %s: HTTP %d %s" % (name, e.code, e.read().decode("utf-8", "replace")[:400]))
        return None
    # field names differ between the two APIs; take whichever is present
    for k in ("gamePassId", "productId", "developerProductId", "id"):
        if data.get(k):
            return data[k]
    print("  created %s but the reply had no id I recognise: %s" % (name, json.dumps(data)[:400]))
    return None


def main():
    args = set(sys.argv[1:])
    rows = [r for r in ROWS if r[5] or "--all" in args]
    print("STONK STREET products (%d):" % len(rows))
    for sku, kind, name, price, desc, ready in rows:
        print("  %-22s %-7s %4d R$  %s%s%s" % (sku, kind, price, name, "" if ready else "   (content NOT built)",
                                               "" if icon_for(sku) else "   (no icon)"))
    if "--create" not in args:
        print("\nPlan only. Nothing was created. Pass --create to create these.")
        return
    env = load_env()
    key = env.get("ROBLOX_API_KEY", "")
    universe = env.get("ROBLOX_UNIVERSE_ID", "")
    if not key or not universe:
        sys.exit("no ROBLOX_API_KEY / ROBLOX_UNIVERSE_ID in .env")
    pastes = []
    for sku, kind, name, price, desc, _ready in rows:
        new_id = create(key, universe, kind, name, price, desc, sku)
        if new_id:
            print("  %s -> %s" % (sku, new_id))
            pastes.append('Config.robuxBySku("%s").id = %s' % (sku, new_id))
    if pastes:
        print("\nPaste into src/shared/Config.luau, in a block before the final `return Config`:\n")
        print("\n".join(pastes))


if __name__ == "__main__":
    main()
