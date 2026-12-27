"""Build a labelled contact sheet of all asset previews for fast review."""
import os, glob
from PIL import Image, ImageDraw, ImageFont

PREV = "assets/preview"
CELL, COLS, PAD, LABEL = 300, 5, 8, 22

# one primary view per asset (skip _front/_side/_low/_top/_back variants)
prims = sorted(p for p in glob.glob(os.path.join(PREV, "*.png"))
               if not os.path.basename(p).startswith("_")
               if not any(os.path.basename(p)[:-4].endswith(s)
                          for s in ("_front", "_side", "_low", "_top", "_back", "_high", "_left", "_close")))

rows = (len(prims) + COLS - 1) // COLS
W = COLS * (CELL + PAD) + PAD
H = rows * (CELL + LABEL + PAD) + PAD
sheet = Image.new("RGB", (W, H), (30, 32, 38))
d = ImageDraw.Draw(sheet)
try:
    font = ImageFont.truetype("arial.ttf", 15)
except Exception:
    font = ImageFont.load_default()

for i, path in enumerate(prims):
    r, c = divmod(i, COLS)
    x = PAD + c * (CELL + PAD)
    y = PAD + r * (CELL + LABEL + PAD)
    im = Image.open(path).convert("RGB").resize((CELL, CELL), Image.LANCZOS)
    sheet.paste(im, (x, y))
    name = os.path.basename(path)[:-4]
    d.text((x + 3, y + CELL + 3), name, fill=(235, 235, 235), font=font)

out = "assets/preview/_CONTACT_SHEET.png"
sheet.save(out)
print("SHEET", out, sheet.size, "assets:", len(prims))
