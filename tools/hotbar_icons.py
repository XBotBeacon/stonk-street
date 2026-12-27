"""Flat hotbar item icons (2026-10-11). The owner: the 3D champagne in the
slot "doesn't look the best. It maybe should just be the icon". One clean
sticker per hotbar item: flat fills, one highlight, a dark navy outline
round the whole silhouette (so it reads on the navy slot AND on the white
held slot), transparent background, 256 px.

    python tools/hotbar_icons.py            -> assets/icons/hotbar/*.png + _sheet.png

File names are the TOOL NAMES (Config.HOTBAR_ICONS is keyed the same way).
BAG.png is a white glyph (tinted in game), not a sticker.
"""
import math, os
from PIL import Image, ImageDraw, ImageFilter, ImageChops

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(REPO, "assets", "icons", "hotbar")
S = 1024            # draw size (supersampled)
FINAL = 256
INK = (10, 16, 32, 255)
OUTLINE = 34        # px at S


def rgb(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def layer():
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def rot(im, deg, cx=S / 2, cy=S / 2):
    return im.rotate(deg, resample=Image.BICUBIC, center=(cx, cy))


def sticker(fill, details=None, outline=OUTLINE):
    """fill: RGBA layer of the coloured shapes. details: dark lines drawn on
    top. Returns the final 256 px icon with a navy outline round it all."""
    a = fill.split()[3].point(lambda v: 255 if v > 40 else 0)
    # MaxFilter(33) grows 16 px; repeat it for a thick ring
    steps = max(1, outline // 16)
    grow = a
    for _ in range(steps):
        grow = grow.filter(ImageFilter.MaxFilter(33))
    grow = grow.filter(ImageFilter.GaussianBlur(2))
    base = Image.new("RGBA", (S, S), INK)
    base.putalpha(grow)
    # a soft drop under it
    shadow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    sh = Image.new("RGBA", (S, S), (0, 0, 0, 255))
    sh.putalpha(grow.point(lambda v: v * 0.35))
    shadow.paste(sh, (0, 18), sh)
    out = Image.alpha_composite(shadow, base)
    out = Image.alpha_composite(out, fill)
    if details is not None:
        out = Image.alpha_composite(out, details)
    return fit(out)


def fit(im, margin=0.07):
    """Crop to the content and centre it in the square with a margin."""
    bb = im.split()[3].getbbox()
    if not bb:
        return im.resize((FINAL, FINAL), Image.LANCZOS)
    c = im.crop(bb)
    w, h = c.size
    side = max(w, h) / (1 - 2 * margin)
    sq = Image.new("RGBA", (int(side), int(side)), (0, 0, 0, 0))
    sq.paste(c, (int((side - w) / 2), int((side - h) / 2)))
    return sq.resize((FINAL, FINAL), Image.LANCZOS)


def rrect(d, box, r, fill):
    d.rounded_rectangle(box, radius=r, fill=fill)


# ── the items ─────────────────────────────────────────────────────────

def basketball():
    f, d = layer()
    c, r = S / 2, 380
    d.ellipse((c - r, c - r, c + r, c + r), fill=rgb("F07A2A"))
    d.ellipse((c - r + 60, c - r + 40, c + r - 200, c + r - 260), fill=rgb("FF9A4D"))
    t, dd = layer()
    w = 26
    dd.line((c - r, c, c + r, c), fill=INK, width=w)
    dd.line((c, c - r, c, c + r), fill=INK, width=w)
    dd.arc((c - r - 300, c - r + 40, c - 60, c + r - 40), -50, 50, fill=INK, width=w)
    dd.arc((c + 60, c - r + 40, c + r + 300, c + r - 40), 130, 230, fill=INK, width=w)
    # keep the seams inside the ball
    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).ellipse((c - r, c - r, c + r, c + r), fill=255)
    t.putalpha(ImageChops.multiply(t.split()[3], mask))
    return sticker(f, t)


def bottle(body, foil, label, label_ink, mark):
    f, d = layer()
    cx = S / 2
    # body + shoulders + neck
    rrect(d, (cx - 175, 430, cx + 175, 940), 80, rgb(body))
    d.polygon([(cx - 175, 510), (cx - 62, 330), (cx + 62, 330), (cx + 175, 510)], fill=rgb(body))
    rrect(d, (cx - 62, 150, cx + 62, 420), 30, rgb(body))
    # foil
    rrect(d, (cx - 70, 110, cx + 70, 380), 34, rgb(foil))
    rrect(d, (cx - 70, 340, cx + 70, 390), 10, rgb(foil))
    # label
    rrect(d, (cx - 150, 590, cx + 150, 800), 26, rgb(label))
    # highlight
    rrect(d, (cx - 140, 480, cx - 100, 900), 20, (255, 255, 255, 70))
    rrect(d, (cx - 50, 140, cx - 25, 360), 12, (255, 255, 255, 90))
    t, dd = layer()
    mark(dd, cx, 695, label_ink)
    return sticker(rot(f, -18), rot(t, -18))


def champagne():
    def mark(dd, x, y, ink):
        dd.ellipse((x - 46, y - 46, x + 46, y + 46), outline=rgb(ink), width=16)
        dd.line((x - 90, y - 72, x + 90, y - 72), fill=rgb(ink), width=12)
        dd.line((x - 90, y + 72, x + 90, y + 72), fill=rgb(ink), width=12)
    return bottle("1F5B3A", "E9B949", "F4EBD4", "1F5B3A", mark)


def cider():
    def mark(dd, x, y, ink):  # an apple
        dd.ellipse((x - 58, y - 44, x + 4, y + 56), fill=rgb("76B03A"))
        dd.ellipse((x - 4, y - 44, x + 58, y + 56), fill=rgb("76B03A"))
        dd.line((x, y - 44, x + 14, y - 80), fill=rgb("5A3A1A"), width=12)
        dd.ellipse((x + 14, y - 86, x + 56, y - 60), fill=rgb("4E8F2A"))
    return bottle("C98A2A", "76B03A", "FFF6E0", "C98A2A", mark)


def cigar():
    f, d = layer()
    y0, y1 = 440, 584
    rrect(d, (130, y0, 860, y1), 72, rgb("8A5530"))
    d.rectangle((790, y0, 860, y1), fill=rgb("8A5530"))
    # ash + ember
    d.rectangle((830, y0 + 4, 900, y1 - 4), fill=rgb("BFB8AE"))
    rrect(d, (880, y0 + 4, 930, y1 - 4), 22, rgb("FF6A2B"))
    d.rectangle((880, y0 + 30, 910, y1 - 30), fill=rgb("FFB347"))
    # band
    d.rectangle((300, y0 - 6, 380, y1 + 6), fill=rgb("C9302C"))
    d.rectangle((316, y0 - 6, 364, y1 + 6), fill=rgb("E9B949"))
    rrect(d, (170, y0 + 22, 780, y0 + 50), 14, (255, 255, 255, 60))
    # smoke
    sm, sd = layer()
    for i, (x, y, r) in enumerate([(930, 360, 46), (880, 270, 36), (940, 190, 28)]):
        sd.ellipse((x - r, y - r, x + r, y + r), fill=rgb("E6EAF2"))
    f = Image.alpha_composite(sm, f)
    t, dd = layer()
    for x in (520, 660):
        dd.line((x, y0 + 30, x - 30, y1 - 30), fill=(60, 30, 12, 140), width=10)
    return sticker(rot(f, 28), rot(t, 28))


def money_gun():
    f, d = layer()
    # bills fanning out of the top
    for i, ang in enumerate((-18, 0, 18)):
        b, bd = layer()
        rrect(bd, (300, 120, 560, 470), 18, rgb("4DBE6A") if i != 1 else rgb("5ED17A"))
        bd.ellipse((390, 250, 470, 340), outline=rgb("2E8A47"), width=14)
        b = rot(b, ang, 430, 470)
        f = Image.alpha_composite(f, b)
    d = ImageDraw.Draw(f)
    # the gun
    rrect(d, (170, 430, 860, 640), 60, rgb("E5484D"))
    rrect(d, (780, 470, 930, 600), 30, rgb("C93A3F"))      # muzzle
    d.polygon([(260, 600), (450, 600), (420, 900), (230, 900)], fill=rgb("E5484D"))  # grip
    rrect(d, (225, 840, 430, 920), 30, rgb("C93A3F"))
    rrect(d, (220, 460, 760, 500), 20, (255, 255, 255, 80))
    # trigger guard
    t, dd = layer()
    dd.arc((420, 560, 600, 760), 0, 180, fill=INK, width=26)
    dd.line((560, 640, 540, 700), fill=INK, width=22)
    rrect(dd, (300, 520, 700, 548), 12, (90, 10, 20, 150))
    return sticker(rot(f, 8), rot(t, 8))


def cheque():
    f, d = layer()
    rrect(d, (90, 300, 934, 724), 34, rgb("F7F2E2"))
    d.rectangle((90, 300, 934, 380), fill=rgb("3E8E5A"))
    rrect(d, (90, 300, 934, 380), 34, rgb("3E8E5A"))
    d.rectangle((90, 350, 934, 380), fill=rgb("3E8E5A"))
    rrect(d, (640, 470, 880, 560), 18, rgb("E3F2E6"))
    t, dd = layer()
    dd.rectangle((150, 470, 560, 488), fill=rgb("9AA3B5"))
    dd.rectangle((150, 540, 500, 558), fill=rgb("9AA3B5"))
    dd.rectangle((150, 640, 420, 652), fill=rgb("9AA3B5"))
    # a scribbled signature
    pts = [(560 + i * 14, 640 - 26 * math.sin(i * 0.9)) for i in range(22)]
    dd.line(pts, fill=rgb("2A4A9A"), width=12, joint="curve")
    # $ in the amount box
    dd.text((690, 452), "$", fill=rgb("2E7A47"), font=_font(110))
    return sticker(rot(f, -10), rot(t, -10))


def brick_phone():
    f, d = layer()
    cx = S / 2
    rrect(d, (cx - 40, 70, cx + 10, 300), 20, rgb("2B2F38"))          # antenna
    rrect(d, (cx - 170, 220, cx + 170, 950), 70, rgb("3A3F4B"))
    rrect(d, (cx - 120, 290, cx + 120, 470), 22, rgb("9FD36A"))       # screen
    rrect(d, (cx - 150, 240, cx - 110, 900), 20, (255, 255, 255, 50))
    for r in range(4):
        for c in range(3):
            x = cx - 90 + c * 90
            y = 560 + r * 90
            rrect(d, (x - 32, y - 24, x + 32, y + 24), 12, rgb("D8DCE6"))
    t, dd = layer()
    dd.rectangle((cx - 90, 340, cx + 60, 356), fill=rgb("3A6A22"))
    dd.rectangle((cx - 90, 390, cx + 20, 406), fill=rgb("3A6A22"))
    return sticker(rot(f, -12), rot(t, -12))


def crisps():
    f, d = layer()
    d.polygon([(250, 200), (774, 200), (740, 860), (284, 860)], fill=rgb("F2C14E"))
    for x in range(260, 780, 52):
        d.polygon([(x, 200), (x + 26, 160), (x + 52, 200)], fill=rgb("F2C14E"))
        d.polygon([(x + 10, 860), (x + 36, 900), (x + 52, 860)], fill=rgb("F2C14E"))
    d.ellipse((380, 420, 640, 640), fill=rgb("D2392F"))
    d.ellipse((430, 470, 590, 590), fill=rgb("F7D78A"))
    rrect(d, (300, 240, 350, 820), 20, (255, 255, 255, 80))
    return sticker(rot(f, -8))


def pretzel():
    f, d = layer()
    t, dd = layer()
    col = rgb("C9772E")
    w = 110
    dd.arc((180, 260, 560, 760), 120, 420, fill=col, width=w)
    dd.arc((464, 260, 844, 760), 120, 420, fill=col, width=w)
    dd.line((300, 720, 620, 400), fill=col, width=w)
    dd.line((724, 720, 404, 400), fill=col, width=w)
    f = t
    s, sd = layer()
    for (x, y) in [(300, 380), (720, 380), (420, 600), (600, 600), (250, 560), (780, 560), (512, 470)]:
        sd.rounded_rectangle((x - 16, y - 12, x + 16, y + 12), 5, fill=(255, 255, 255, 230))
    return sticker(f, s)


def chocolate():
    f, d = layer()
    rrect(d, (220, 150, 804, 880), 40, rgb("6B3B22"))          # bar
    for r in range(3):
        for c in range(2):
            x0, y0 = 280 + c * 250, 210 + r * 150
            rrect(d, (x0, y0, x0 + 220, y0 + 120), 18, rgb("80492A"))
    d.polygon([(200, 560), (824, 470), (824, 900), (200, 900)], fill=rgb("D2392F"))  # wrapper
    d.rectangle((200, 680, 824, 740), fill=rgb("F2C14E"))
    rrect(d, (240, 190, 290, 520), 20, (255, 255, 255, 60))
    return sticker(rot(f, -14))


def peanuts():
    f, d = layer()
    for (x, y, a) in [(430, 560, 30), (610, 450, -35)]:
        p, pd = layer()
        col = rgb("D9B27C")
        pd.ellipse((x - 230, y - 120, x + 10, y + 120), fill=col)
        pd.ellipse((x - 10, y - 130, x + 240, y + 130), fill=col)
        pd.rectangle((x - 120, y - 92, x + 120, y + 92), fill=col)
        pd.ellipse((x - 200, y - 90, x - 60, y - 50), fill=(255, 255, 255, 70))
        pts = [(x - 180, y - 30), (x - 120, y + 40), (x - 40, y - 10), (x + 60, y + 50), (x + 150, y - 20)]
        pd.line(pts, fill=(150, 104, 56, 255), width=14, joint="curve")
        f = Image.alpha_composite(f, rot(p, a, x, y))
    return sticker(f)


def mints():
    f, d = layer()
    c = S / 2
    col = rgb("2AB3A6")
    # the wrapper twists
    d.polygon([(c - 250, c), (c - 430, c - 150), (c - 400, c), (c - 430, c + 150)], fill=rgb("CFF3EE"))
    d.polygon([(c + 250, c), (c + 430, c - 150), (c + 400, c), (c + 430, c + 150)], fill=rgb("CFF3EE"))
    r = 280
    d.ellipse((c - r, c - r, c + r, c + r), fill=(255, 255, 255, 255))
    for k in range(6):
        a0 = k * 60
        d.pieslice((c - r, c - r, c + r, c + r), a0, a0 + 30, fill=col)
    d.ellipse((c - 80, c - 80, c + 80, c + 80), fill=(255, 255, 255, 255))
    d.ellipse((c - 200, c - 220, c - 90, c - 150), fill=(255, 255, 255, 140))
    return sticker(f)


def gum():
    f, d = layer()
    rrect(d, (160, 300, 864, 720), 40, rgb("F7F4FA"))
    d.rectangle((160, 440, 864, 580), fill=rgb("FF7EB6"))
    for i in range(4):
        x = 640 + i * 60
        rrect(d, (x, 220, x + 46, 320), 10, rgb("F7F4FA"))
    rrect(d, (200, 330, 820, 360), 14, (255, 255, 255, 120))
    return sticker(rot(f, -10))


def bag_glyph():
    """THE BAG: a money sack, white, for tinting. A $ is cut out of it."""
    f, d = layer()
    c = S / 2
    W = (255, 255, 255, 255)
    d.ellipse((c - 340, 360, c + 340, 970), fill=W)                  # the sack
    d.polygon([(c - 110, 300), (c + 110, 300), (c + 220, 470), (c - 220, 470)], fill=W)
    # the ruffle above the tie
    d.polygon([(c - 90, 300), (c - 230, 120), (c + 230, 120), (c + 90, 300)], fill=W)
    for x in (-170, -60, 60, 170):
        d.ellipse((c + x - 80, 70, c + x + 80, 190), fill=W)
    cut, cd = layer()
    cd.rounded_rectangle((c - 170, 268, c + 170, 300), 14, fill=W)   # the tie
    cd.text((c - 118, 480), "$", fill=W, font=_font(420))
    a = ImageChops.subtract(f.split()[3], cut.split()[3])
    out = Image.new("RGBA", (S, S), (255, 255, 255, 0))
    out.putalpha(a)
    return fit(out, 0.04)


def _font(px):
    from PIL import ImageFont
    for name in ("arialbd.ttf", "seguibl.ttf", "Arial Bold.ttf"):
        try:
            return ImageFont.truetype(name, px)
        except Exception:
            pass
    return ImageFont.load_default()


# 2026-10-11: no tobacco, alcohol or weapon shapes. The cigar icon earned
# the owner's account a Roblox moderation warning ("alcohol, drugs, tobacco
# products ... weapon"). Champagne, cigar and money gun are left out on purpose.
ICONS = {
    "BBH_Basketball": basketball,
    "CDR_Cider": cider,
    "CHQ_Cheque": cheque,
    "BRK_BrickPhone": brick_phone,
    "SNK_A1": crisps,
    "SNK_A2": pretzel,
    "SNK_A3": chocolate,
    "SNK_B1": peanuts,
    "SNK_B2": mints,
    "SNK_B3": gum,
    "BAG": bag_glyph,
}

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    made = []
    for name, fn in ICONS.items():
        im = fn()
        im.save(os.path.join(OUT, name + ".png"))
        made.append((name, im))
        print("wrote", name)
    # a contact sheet on the two slot colours, for looking at
    cell = 140
    sheet = Image.new("RGBA", (cell * len(made), cell * 2), (0, 0, 0, 255))
    sd = ImageDraw.Draw(sheet)
    for i, (name, im) in enumerate(made):
        for row, bg in enumerate(((34, 49, 94, 255), (232, 238, 249, 255))):
            sd.rounded_rectangle((i * cell + 6, row * cell + 6, i * cell + cell - 6, row * cell + cell - 6), 16, fill=bg)
            small = im.resize((100, 100), Image.LANCZOS)
            if name == "BAG":
                tint = Image.new("RGBA", small.size, (207, 218, 245, 255) if row == 0 else (22, 34, 74, 255))
                tint.putalpha(small.split()[3])
                small = tint
            sheet.alpha_composite(small, (i * cell + 20, row * cell + 20))
    sheet.save(os.path.join(OUT, "_sheet.png"))
    print("sheet", os.path.join(OUT, "_sheet.png"))
