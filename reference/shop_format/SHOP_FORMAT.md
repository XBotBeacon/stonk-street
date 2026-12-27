# SHOP FORMAT — reference

Three screenshots of **Andrew's own earlier game** (a Roblox dice/kitten
incremental), supplied 2026-09-27 as a reference for **shop layout**, not for
art direction.

| file | what it shows |
|---|---|
| `01_gamepass_grid.png` | the `~Gamepasses~` section: a two-up card grid, `OWNED` state |
| `02_starter_pack_and_characters.png` | a **bundle** card whose contents are shown as tiles, and a wide "hero" item banner |
| `03_packs_codes_currency.png` | two wide pack cards, the **CODES** panel, and a currency section header |

Her words, transcribed:

> "This is my old game. This is also, like, childish and funny. This is more a
> bit more serious. It's still a fun game, but, like, the stud texture doesn't
> need to be there. But I take inspiration of, like, the format. And the
> halftone usage and like these dashing lines. The dashing lines look pretty
> good, I can't lie. And if you look in the difference in the headers, the
> headers have different changing colors. Is that something we're gonna add?
> Maybe not, but I'm just saying, like, take inspiration."

---

## TAKE — the format

### 1. Card anatomy: art left, title top-left, copy right, action bottom-right
This is the one genuinely good idea in these screenshots and it should be
copied almost exactly. The eye lands on the oversized title, sweeps right
across the right-aligned description, and finishes on the price. Every card is
scanned in the same order, so a grid of twelve reads as fast as a grid of two.

```
┌──────────────────────────────────────────────┐
│ TITLE                                        │
│  ▓▓▓▓            description, right-aligned, │
│  ▓art▓            two or three short lines   │
│  ▓▓▓▓                                        │
│                                 ┌──────────┐ │
│                                 │  price   │ │
└─────────────────────────────────┴──────────┴─┘
```

### 2. The state lives where the action was
`OWNED` replaces the price chip **in the same slot**, at the same size, in
green. Nothing moves, nothing greys out, no separate badge in a corner. You
learn one place to look.

### 3. Price chips carry their currency glyph
The Robux hex sits inside the chip next to the number. Applies directly: the
Cash tier gets a `$` chip, the Bank tier gets a different one, and the two can
never be confused at a glance — which matters more here than it did there,
because Stonk Street has **three** currencies (Bank, Cash, Robux) and mixing
them up is a design failure, not a typo.

### 4. Bundles show their contents as tiles
`02` is the pattern: a bundle card holds three bordered tiles, each with its own
art and a label under it, and the bundle's own title and price sit to the right.
Nobody has to read a comma-separated list to find out what they are buying.

### 5. Sections with centred banded headers
Not the tildes. The *banding* — a full-width strip of contrasting surface with a
centred tracked title — is what makes a long scroller navigable.

### 6. The CODES panel
Not a format idea at all, an idea we do not have: a labelled input, a REDEEM
button, and a status line under it that says what happened. Stonk Street has no
codes feature. It is standard Roblox retention, it costs almost nothing, and
`03` is a working layout for it.

### 7. Halftone, and the dashed diagonals
Both wanted explicitly. Translated out of the kid-game palette:

- **Halftone** — a dot field at low opacity inside a card, denser toward one
  corner. In navy-on-navy it reads as printed paper stock, which is *exactly*
  the register this game wants (it is a currency-and-certificates game). This
  is the single cheapest way to stop a flat rounded rectangle reading as a
  template.
- **Dashed diagonals** — short parallel strokes raked at a constant angle,
  used as an accent behind the art slot. In gold at low opacity they read as
  engraving hatch marks on a banknote rather than as speed lines.

Both belong at **8–14% opacity**. In the reference they are at full strength
because the game is loud; here they are texture, not pattern.

### 8. The shifting header gradient
Compare the header bar in `01` (cyan → purple) with `02` (purple → cyan): it is
animating. She flagged it as "maybe not" and she is right to hesitate — at that
speed and saturation it is a toy.

**But slowed right down and desaturated it is not a toy.** A navy → deep-gold
sweep crossing the shop header over ~20 seconds is the kind of thing that reads
as expensive rather than as childish, because the eye never catches it moving.
Worth building with the speed and the two stops as tunable constants so it can
be turned off in one edit if she hates it.

---

## DO NOT TAKE

- **The Roblox stud texture.** Her call, and the correct one. It is the single
  strongest "this is a Roblox game for children" signal in the frame.
- **The tildes** (`~Gamepasses~`). Same reason.
- **The cartoon black outline on every glyph.** Stonk Street separates type by
  weight, size and tracking. An outline is what you reach for when the type is
  sitting on an unpredictable background; these cards will not have one.
- **Rainbow category colour.** Green/blue/pink/purple cards mean nothing there.
  In this game green and red are **taken** — they mean up and down
  (`DESIGN_SYSTEM` §2) — and a pink card would be the only pink pixel in the
  build. Cards are navy; **gold is the only accent**; green appears only on
  `OWNED`, where it means "you have it" and nothing is being priced.
- **Character-collection framing.** "EXCLUSIVE CHARACTERS", "ELITE PRESTIGE
  UNIT". Wrong genre and wrong voice — this game's copy is deadpan.

---

## The one-line version

Steal the **skeleton** — card anatomy, state-in-the-action-slot, currency
chips, content tiles, banded sections, the codes panel. Throw away the
**surface** — studs, outlines, rainbow, tildes. Keep the **texture ideas**
(halftone, dashed hatch, a slow gradient) and run them at a tenth of the
volume.
