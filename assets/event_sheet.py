"""Contact sheet for just the Batch 6 event props (assets/preview/_EVENT_PROPS.png).

The full sheet is 34 office props deep; this one shows the event set on its own
so it can be reviewed as a set. Run: python assets/event_sheet.py

Any other set:  python assets/event_sheet.py _BATCH8 MGN_MoneyGun MGN_MoneyGun_side ...
(first argument is the output name, the rest are preview basenames, in order).
"""
import os
import sys
from PIL import Image, ImageDraw, ImageFont

PREV = "assets/preview"
NEW = ["PEN_Pen", "FSH_Goldfish", "SUN_Sunglasses", "FLM_Flamingo",
       "RNG_RingFloat", "BAL_BeachBall", "UMB_Parasol", "LNG_Lounger",
       "COO_Cooler", "CHM_Chimp", "SOU_Sousaphone", "SNR_SnareDrum",
       "TPT_Trumpet", "CYM_Cymbals", "SHK_Shako", "BOT_FBIBoat",
       "WIR_CashTape"]
OUT_NAME = "_EVENT_PROPS"
if len(sys.argv) > 2:
    OUT_NAME, NEW = sys.argv[1], sys.argv[2:]
CELL, COLS, PAD, LABEL = 300, 5, 8, 24
rows = (len(NEW) + COLS - 1) // COLS
sheet = Image.new("RGB", (COLS * (CELL + PAD) + PAD,
                          rows * (CELL + LABEL + PAD) + PAD), (20, 26, 42))
d = ImageDraw.Draw(sheet)
try:
    font = ImageFont.truetype("arial.ttf", 16)
except Exception:
    font = ImageFont.load_default()
for i, name in enumerate(NEW):
    p = os.path.join(PREV, name + ".png")
    r, c = divmod(i, COLS)
    x, y = PAD + c * (CELL + PAD), PAD + r * (CELL + LABEL + PAD)
    if os.path.exists(p):
        sheet.paste(Image.open(p).convert("RGB")
                    .resize((CELL, CELL), Image.LANCZOS), (x, y))
    d.text((x + 3, y + CELL + 4), name, font=font, fill=(212, 175, 55))
out = os.path.join(PREV, OUT_NAME + ".png")
sheet.save(out)
print("WROTE", out, sheet.size)
