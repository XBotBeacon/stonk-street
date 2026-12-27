# BrokeStreet — Design System

The reference frames gave us one look for the *world*. This document defines the
rest — especially the screens, where there was no reference at all beyond frame
05 — so that every new panel, prop and menu comes out looking like the same game.

Rule of thumb for anything new: **would it look at home on the floor of a 1990s
trading firm that is having a very bad week?**

---

## 1. The three surfaces

Everything in BrokeStreet lives on one of three surfaces, and they never blend.

| Surface | What it is | Palette | Type |
|---|---|---|---|
| **The Room** | walls, furniture, props | warm-neutral greys, cream, teal | none — it is physical |
| **The Screens** | terminals, quota board, TV, ticker | near-black, LED green/red | monospace + heavy sans |
| **The Overlay** | HUD, splashes, shop, lobby | dark glass over the room | heavy sans, gold accents |

The Room is lit and soft. The Screens are emissive and hard. The Overlay floats
above both and is always semi-transparent so you can still see the floor.

---

## 2. Colour

### Room (physical props — `assets/blender/lib/bs.py` PALETTE)
```
beige       224 218 202    cream       232 226 213    beige_dark  203 196 180
dark         58  62  70    darker       32  35  42    metal       176 182 190
teal         63 168 184    white       245 245 242    wood        122  90  62
cork        198 156 101    terracotta  188 104  74    bronze      118  82  43
gold        212 175  55    brass       180 141  69    orange      230 113  35
money_green  71 115  81    navy         38  50  74    glass       196 224 242
```
Walls are blue-grey, banded: lighter below a trim line at 7 studs, darker above.
Floors are flat mid-grey. Ceilings are white with recessed panel lights.

**Gold is the trap colour.** A saturated lemon reads as yellow plastic on
anything larger than a button. Use `bronze` for statues, `brass` for fittings,
`gold` only for small highlights and UI accents.

### Screens (emissive)
```
bg          11  15  23     panel       18  24  36     line        34  44  62
ink        228 236 248     dim        124 142 168
up          46 204  64     down       231  76  60     flat       150 165 185
LED up      60 240  90     LED down   255  72  64     LED ink    246 250 255
accent     245 179   1  (gold, for the asset in focus and splash titles)
```
LED variants are only for the physical ticker and quota board, which are meant
to look like real LED hardware. In-app UI uses the softer up/down pair.

### Meaning is fixed
Green is always up or good. Red is always down, loss, or arrest. Gold is always
money or focus. **Never use green or red decoratively** — on a trading floor
those two colours are information, and spending them on ornament makes the
screens harder to read.

---

## 3. Type

| Role | Font | Notes |
|---|---|---|
| Numbers — prices, PnL, money | `Code` | Monospace so digits do not jitter as they change. Non-negotiable. |
| Labels, buttons, headings | `GothamBold` | |
| Big moments — splash, DAY N | `GothamBlack` | Used sparingly; it loses impact if everything shouts. |
| Body, secondary | `Gotham` | |

**Every changing number is monospace.** A price flicking between `1015.48` and
`999.02` in a proportional font shifts the whole row and reads as noise.

Always `TextScaled`. Set `TextWrapped = false` on anything short — `TextScaled`
turns wrapping on, which is what split "DAY 1" onto two lines.

---

## 4. Screen layout

The terminal (frame 05) sets the grammar every other screen follows:

```
┌─────────────────────────────────────────┬──────────────────┐
│  HEADER: where you are, what time it is │                  │
├─────────────────────────────────────────┤   ASSET RAIL     │
│                                         │   name · price   │
│            CHART                        │   · change       │
│            (the biggest thing)          ├──────────────────┤
│                                         │   ORDER ENTRY    │
│                                    axis │   stake / lev    │
│                                         │   BUY  x  SELL   │
├─────────────────────────────────────────┴──────────────────┤
│  POSITIONS — one row each, with a close button             │
└────────────────────────────────────────────────────────────┘
```

Principles:
- **The chart is always the largest element.** It is what the game is about.
- **Actions live bottom-right**, under the thumb / near the mouse rest.
- **State lives top-left**, where you glance without looking.
- **Destructive actions are red and never adjacent to a confirm.**
- 12px gutters, 8px corner radius on panels, no drop shadows.

### Wide-short screens
The quota board and ticker are far wider than they are tall. Stack them in
**shallow horizontal bands**, never in blocks — a 3-stud-tall screen has room
for about four bands and nothing else.

---

## 5. Motion

| Thing | Timing | Why |
|---|---|---|
| Ticker scroll | continuous, 0.055 strip-widths/sec | slow enough to read |
| Chart redraw | 8–12 Hz | per-frame is wasted; below 6 Hz feels laggy |
| Trade splash | 1.1s hold, 0.5s fade | long enough to register, short enough not to block |
| Phase change | instant, no transition | the clock is information, not decoration |

**Nothing eases in the world; everything eases on screens.** Physical props snap.
UI uses `TweenService` with default easing.

---

## 6. Sound *(not built yet — spec)*

| Event | Character |
|---|---|
| Trade opened | short mechanical click, low |
| Trade closed, profit | bright two-note rise |
| Liquidation | dull thunk, no music sting |
| Quota met | brass, short |
| Collapse | one long low note, then silence |
| Heat rising | a ticking that speeds up — the only persistent sound |
| Elevator ding | the most important sound in the game |

The elevator ding must be instantly recognisable and must never play for any
other reason. It is the sound of someone getting arrested.

---

## 7. Making new props

Covered in full by `assets/ASSETS.md`. The short version:

1. **Bevel every hard edge.** This is the single biggest difference between a
   modelled prop and a Roblox part.
2. **One object per flat colour**, named with the asset prefix.
3. **Check scale against a 6.60-stud player** before you finish. Write the
   percentage down. Most mistakes here have been scale mistakes.
4. **Anything that will show live data is its own flat MeshPart**, so a
   SurfaceGui gets a clean planar face.
5. **Look at the render.** A script that runs is not an asset that looks good.

---

## 8. Writing

The game is funny because the *situation* is absurd, not because the UI is
winking at you. Error messages are deadpan. The joke is that this is all being
taken completely seriously.

- ✅ `Insufficient funds: need 99,999,999, have 0`
- ❌ `Oops! Looks like you're a bit short there, champ!`

Two exceptions where the game is allowed to be openly silly: the news headlines,
and anything printed on the currency.

**Never use gambling language.** Not bet, wager, gamble, jackpot, spin, or
casino — this is both a tone decision and a Roblox policy requirement
(see DESIGN.md §10a).
