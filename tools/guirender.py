"""Redraw a tools/guidump.luau dump as HTML and screenshot it with headless
Chrome — the way to LOOK at in-game UI while Studio's screen_capture does
not work. Approximate (fonts are web stand-ins, 3D item photos are grey
boxes, unknown images are outlines) but every box, colour, gradient,
corner, stroke, rotation and string is the game's own.

    python tools/guirender.py dump.json out.png [--bg backdrop.png]

Known image ids (the V8 textures and icons) are drawn from local files; see
IMAGES below.
"""
import html, json, os, re, subprocess, sys

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CHROME = r"C:\Program Files\Google\Chrome\Application\chrome.exe"
TEX = os.path.join(REPO, "docs", "mockups", "tex")
ICO = os.path.join(REPO, "assets", "icons", "v8")
IMAGES = {
    "104938257328761": os.path.join(TEX, "sunburst_soft.png"),
    "121847767351388": os.path.join(TEX, "halftone_diamond.png"),
    "77268909261935": os.path.join(TEX, "sparkle.png"),
    "90788193579388": os.path.join(TEX, "halftone_round.png"),
    "95800254871615": os.path.join(TEX, "glow_circle.png"),
    "99807237724062": os.path.join(ICO, "ic_home.png"),
    "84545051009984": os.path.join(ICO, "ic_solo.png"),
    "89469592005676": os.path.join(ICO, "ic_shop.png"),
    "113755036189041": os.path.join(ICO, "ic_career.png"),
    "111532757291844": os.path.join(ICO, "ic_board.png"),
    "103000488586320": os.path.join(ICO, "ic_gear.png"),
    "134907964645880": os.path.join(ICO, "ic_play.png"),
    # REAL DEVICE (2026-10-21): the menu's cash icon (Config.MENU_CASH_ICON = Textures.Note)
    "113400738484573": os.path.join(REPO, "assets", "textures", "bill_100.png"),
    "140367103316385": os.path.join(REPO, "assets", "textures", "bundle_100.png"),
    # hotbar item icons (Config.HOTBAR_ICONS)
    "106350483737080": os.path.join(REPO, "assets", "icons", "hotbar", "BBH_Basketball.png"),
    "120188662095063": os.path.join(REPO, "assets", "icons", "hotbar", "CHM_Champagne.png"),
    "98483741639655": os.path.join(REPO, "assets", "icons", "hotbar", "CDR_Cider.png"),
    "96502512520082": os.path.join(REPO, "assets", "icons", "hotbar", "CGR_Cigar.png"),
    # ASSET PACK (2026-10-24): her shop icons and rank emblems (Config.ROBUX_ART / RANK_EMBLEMS)
    "74447555868882": os.path.join(REPO, "assets", "icons", "robux", "BUNDLE_EXECUTIVE.png"),
    "107387100251326": os.path.join(REPO, "assets", "icons", "robux", "BUNDLE_SIGNING_BONUS.png"),
    "79112955448374": os.path.join(REPO, "assets", "icons", "robux", "PASS_CHANT.png"),
    "73634707359384": os.path.join(REPO, "assets", "icons", "robux", "PASS_DESK_MOVES.png"),
    "126538657290888": os.path.join(REPO, "assets", "icons", "robux", "PASS_FLOOR_BOSS.png"),
    "126770416423252": os.path.join(REPO, "assets", "icons", "robux", "PASS_GOLD_FLEX.png"),
    "131604088893107": os.path.join(REPO, "assets", "icons", "robux", "PASS_LOADOUT.png"),
    "84939922167787": os.path.join(REPO, "assets", "icons", "robux", "PASS_WARDROBE.png"),
    "136946067724488": os.path.join(REPO, "assets", "icons", "robux", "PROD_BELL.png"),
    "103944534125481": os.path.join(REPO, "assets", "icons", "robux", "PROD_RAIN.png"),
    "91048180139584": os.path.join(REPO, "assets", "icons", "ranks", "RANK_INTERN.png"),
    "89568842000107": os.path.join(REPO, "assets", "icons", "ranks", "RANK_ANALYST.png"),
    "131415870399055": os.path.join(REPO, "assets", "icons", "ranks", "RANK_ASSOCIATE.png"),
    "130933414708020": os.path.join(REPO, "assets", "icons", "ranks", "RANK_VP.png"),
    "73688656217881": os.path.join(REPO, "assets", "icons", "ranks", "RANK_DIRECTOR.png"),
    "78081940184540": os.path.join(REPO, "assets", "icons", "ranks", "RANK_MD.png"),
    "77157740690356": os.path.join(REPO, "assets", "icons", "ranks", "RANK_PARTNER.png"),
}
SIZES = {}
try:
    from PIL import Image
    for k, p in IMAGES.items():
        if os.path.exists(p):
            SIZES[k] = Image.open(p).size
except Exception:
    pass

FONTS = {
    "BuilderSans": "'Inter', 'Segoe UI', sans-serif",
    "GothamSSm": "'Montserrat', 'Segoe UI', sans-serif",
    "Gotham": "'Montserrat', 'Segoe UI', sans-serif",
    "LuckiestGuy": "'Luckiest Guy', cursive",
    "RobotoMono": "'Roboto Mono', monospace",
    "Oswald": "'Oswald', sans-serif",
    "FredokaOne": "'Fredoka', sans-serif",
}


def rgba(hexs, a=1.0):
    h = hexs.lstrip("#")
    r, g, b = int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)
    return f"rgba({r},{g},{b},{max(0.0, min(1.0, a)):.3f})"


def rich(text, is_rich):
    if not is_rich:
        return html.escape(text).replace("\n", "<br>")
    # keep <font color>, <b>, <i>; escape the rest
    out = []
    pos = 0
    for m in re.finditer(r"<(/?)(font|b|i|br)([^>]*)>", text):
        out.append(html.escape(text[pos:m.start()]))
        close, tag, attrs = m.group(1), m.group(2), m.group(3)
        if tag == "font":
            if close:
                out.append("</span>")
            else:
                c = re.search(r'color\s*=\s*"([^"]+)"', attrs)
                out.append(f'<span style="color:{c.group(1)}">' if c else "<span>")
        elif tag == "br":
            out.append("<br>")
        else:
            out.append(f"<{close}{tag}>")
        pos = m.end()
    out.append(html.escape(text[pos:]))
    return "".join(out).replace("\n", "<br>")


def radius(n):
    cr = n.get("cr")
    if not cr:
        return 0
    s, o = cr
    return min(s * min(n["w"], n["h"]) + o, min(n["w"], n["h"]) / 2)


def gradient_css(n, base_hex, base_a):
    g = n["gr"]
    # Roblox: Rotation 0 = left->right, 90 = top->bottom; CSS: 90deg = left->right
    deg = (g["r"] + 90) % 360
    stops = sorted(set([t for t, _ in g["c"]] + [t for t, _ in g["t"]]))

    def at(keys, t):
        for i in range(len(keys) - 1):
            t0, v0 = keys[i]
            t1, v1 = keys[i + 1]
            if t0 <= t <= t1:
                f = 0 if t1 == t0 else (t - t0) / (t1 - t0)
                return v0, v1, f
        return keys[-1][1], keys[-1][1], 0

    parts = []
    bh = base_hex.lstrip("#")
    br, bgc, bb = int(bh[0:2], 16), int(bh[2:4], 16), int(bh[4:6], 16)
    for t in stops:
        c0, c1, f = at(g["c"], t)
        a0 = [int(c0[i:i + 2], 16) for i in (0, 2, 4)]
        a1 = [int(c1[i:i + 2], 16) for i in (0, 2, 4)]
        col = [a0[i] + (a1[i] - a0[i]) * f for i in range(3)]
        # the gradient MULTIPLIES the fill colour
        col = [col[0] * br / 255, col[1] * bgc / 255, col[2] * bb / 255]
        t0, t1, f2 = at(g["t"], t)
        tr = t0 + (t1 - t0) * f2
        a = (1 - tr) * base_a
        parts.append(f"rgba({col[0]:.0f},{col[1]:.0f},{col[2]:.0f},{a:.3f}) {t * 100:.1f}%")
    return f"linear-gradient({deg}deg, {', '.join(parts)})"


def node_html(n, px, py, depth=0):
    x, y, w, h = n["x"] - px, n["y"] - py, n["w"], n["h"]
    st = [f"left:{x}px", f"top:{y}px", f"width:{w}px", f"height:{h}px"]
    if n.get("r"):
        st.append(f"transform:rotate({n['r']}deg)")
    r = radius(n)
    if r:
        st.append(f"border-radius:{r:.1f}px")
    # CORNERS (2026-10-18): Roblox clips to the RECTANGLE, never to the
    # UICorner, so the kids go in a square overflow box (CSS overflow:hidden
    # on a rounded box would round them and hide a real leak)
    if "bg" in n:
        a = 1 - n.get("bt", 0)
        if "gr" in n:
            st.append(f"background:{gradient_css(n, n['bg'], a)}")
        else:
            st.append(f"background:{rgba(n['bg'], a)}")
    inner = ""
    s = n.get("st")
    # 2026-10-11: a Contextual stroke on a node with no text is drawn on the
    # border by Roblox too (the tutorial's gold ring was missing from renders)
    if s and (s["m"] == "b" or not n.get("tx")):
        st.append(f"box-shadow:0 0 0 {s['t']}px {rgba(s['c'], 1 - s['a'])}")
    if n.get("im"):
        iid = n["im"]
        it = 1 - n.get("it", 0)
        if iid in IMAGES and os.path.exists(IMAGES[iid]):
            url = "file:///" + IMAGES[iid].replace("\\", "/")
            tint = n.get("ic")
            ir = n.get("ir")
            sc = n.get("sc", "St")
            if ir and iid in SIZES:
                sw, sh = SIZES[iid]
                ox, oy, rw, rh = ir
                kx, ky = w / max(rw, 1), h / max(rh, 1)
                bgsz = f"{sw * kx:.1f}px {sh * ky:.1f}px"
                bgpos = f"{-ox * kx:.1f}px {-oy * ky:.1f}px"
            else:
                bgsz = {"Fi": "contain", "Cr": "cover"}.get(sc, "100% 100%")
                bgpos = "center"
            if tint and tint.lower() != "ffffff":
                inner += (f'<div style="position:absolute;inset:0;opacity:{it:.3f};background:{rgba(tint)};'
                          f'-webkit-mask:url({url}) {bgpos}/{bgsz} no-repeat;border-radius:inherit"></div>')
            else:
                inner += (f'<div style="position:absolute;inset:0;opacity:{it:.3f};background:url({url}) '
                          f'{bgpos}/{bgsz} no-repeat;border-radius:inherit"></div>')
        else:
            inner += ('<div style="position:absolute;inset:0;border:1px dashed rgba(255,255,255,.35);'
                      'border-radius:inherit"></div>')
    if n.get("vpf"):
        inner += ('<div style="position:absolute;inset:8%;border-radius:12px;background:rgba(0,0,0,.18);'
                  'display:grid;place-items:center;font:700 10px Inter;color:rgba(255,255,255,.6)">3D</div>')
    if n.get("tx"):
        fam, wt = (n.get("f", "BuilderSans:400").split(":") + ["400"])[:2]
        ff = FONTS.get(fam, "'Inter', sans-serif")
        xa, ya = n.get("a", "LC")
        jc = {"L": "flex-start", "C": "center", "R": "flex-end"}[xa]
        ai = {"T": "flex-start", "C": "center", "B": "flex-end"}[ya]
        ta = {"L": "left", "C": "center", "R": "right"}[xa]
        tstyle = (f"position:absolute;inset:0;display:flex;justify-content:{jc};align-items:{ai};"
                  f"text-align:{ta};font-family:{ff};font-weight:{wt};font-size:{n['ts']}px;line-height:1.12;"
                  f"color:{rgba(n['tc'], 1 - n.get('tt', 0))};")
        if not n.get("wr"):
            tstyle += "white-space:pre;"
        if s and s["m"] == "c":
            tstyle += f"-webkit-text-stroke:{s['t']}px {rgba(s['c'], 1 - s['a'])};paint-order:stroke fill;"
        inner += f'<div style="{tstyle}"><span>{rich(n["tx"], n.get("rt"))}</span></div>'
    kids = sorted(n.get("k", []), key=lambda k: k.get("z", 1))
    kh = "".join(node_html(k, n["x"], n["y"], depth + 1) for k in kids)
    if n.get("clip") and kh:
        kh = f'<div style="position:absolute;left:0;top:0;width:{w}px;height:{h}px;overflow:hidden">{kh}</div>'
    inner += kh
    return f'<div title="{html.escape(n.get("n", ""))}" style="position:absolute;{";".join(st)}">{inner}</div>'


def render(dump_path, out_png, bg=None):
    d = json.load(open(dump_path, encoding="utf-8"))
    vw, vh = int(d["vp"][0]), int(d["vp"][1])
    # AbsolutePosition is measured below the topbar inset; a full-screen
    # root sits at y = -inset. Shift everything back onto the screen.
    ox, oy = d.get("origin", [0, 0])
    roots = sorted(d["k"], key=lambda k: k.get("z", 1))
    body = "".join(node_html(k, ox, oy) for k in roots)
    zoom = float(d.get("zoom", 1))
    backdrop = (f"background:url(file:///{bg.replace(chr(92), '/')}) center/cover" if bg else
                "background:radial-gradient(60% 50% at 20% 70%,#3c5a8c,transparent 70%),"
                "radial-gradient(40% 40% at 80% 25%,#8a6a30,transparent 70%),linear-gradient(#2a3a5a,#121a2e)")
    page = ("<!doctype html><html><head><meta charset='utf-8'>"
            "<link rel='stylesheet' href='https://fonts.googleapis.com/css2?family=Inter:wght@400;500;600;700;800;900"
            "&family=Luckiest+Guy&family=Roboto+Mono:wght@500;700&family=Montserrat:wght@500;700;900&family=Oswald:wght@400;500;600;700&display=swap'>"
            f"</head><body style='margin:0;width:{vw}px;height:{vh}px;position:relative;overflow:hidden;zoom:{zoom};{backdrop}'>"
            f"{body}</body></html>")
    vw, vh = int(vw * zoom + 0.5), int(vh * zoom + 0.5)
    html_path = os.path.splitext(out_png)[0] + ".html"
    open(html_path, "w", encoding="utf-8").write(page)
    subprocess.run([CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars", "--allow-file-access-from-files",
                    f"--window-size={vw},{vh}", "--virtual-time-budget=6000",
                    "--screenshot=" + os.path.abspath(out_png),
                    "file:///" + os.path.abspath(html_path).replace("\\", "/")], capture_output=True)
    print("rendered", out_png, vw, "x", vh, "nodes", d.get("n"))


if __name__ == "__main__":
    a = sys.argv[1:]
    bg = None
    if "--bg" in a:
        i = a.index("--bg")
        bg = a[i + 1]
        del a[i:i + 2]
    render(a[0], a[1], bg)
