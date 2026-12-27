# STONK STREET — Image Style Guide

**Written 2026-10-06. Supersedes `docs/notes/ICON_BRIEF.md`.** That brief listed 38
icons in a flat-vector style. The game has grown to 100+ images since (stunts,
the Robux suits, five new Robux rows, 13 badges, 7 ranks, the lanyard, the
store page). This file replaces it.

Part 1 is the look: one schematic every image follows. Part 2 is the master
prompt (the style block) you paste before every prompt. Part 3 has one prompt
per image. Part 4 is the checklist.

Sources: `src/shared/Config.luau` and `ConfigLate.luau` (every id below is a
real Config id), `docs/DESIGN_SYSTEM.md`, the owner's taste rules in
`docs/notes/OCT3_BUILD_PLAN.md`, `reference/frames/` (ignore the caption overlays),
`docs/notes/NAMING_AND_THUMBNAILS.md`, `docs/notes/STORE_PAGE.md`, `docs/notes/BADGES_SETUP.md`,
`docs/notes/MONETIZATION_SETUP.md`.

---

# PART 1 — THE STYLE

## 1.1 The look in one sentence

> **An expensive product photo of something slightly stupid.** One object,
> lit like a watch advert, on deep navy, with a gold rim light. The joke is in
> the object, never in a caption.

Why this look:

- **It matches the world.** The reference frames (05, 10, 14) and the in-game
  Blender props are smooth, bevelled, softly shaded 3D. Not flat vector, not
  voxel, not blocky studs. A shop icon that looks like the prop you get in the
  game is the "reuse the real thing, never a look-alike" rule applied to art.
  This is why the flat-vector look from the old brief is dropped.
- **It matches the overlay.** The shop and menu are navy glass with gold
  accents and white text (frame 05 and the owner's screenshots). Navy behind
  the object means the icon sits *in* the card, not stuck on top of it.
- **It is deadpan.** A luxury-ad light on a dying fern is funny because the
  photo takes it seriously. That is DESIGN_SYSTEM §8: the situation is the
  joke, nobody winks.

## 1.2 The fixed values (never change these between images)

| What | Value | Why |
|---|---|---|
| **Render style** | stylised 3D, smooth matte surfaces, every edge bevelled, soft clay-like shading, slightly chunky toy proportions | matches the Blender props and the Roblox avatars in the frames |
| **Subject** | ONE hero object (a group only when the item IS a group, e.g. six watches) | one focal point reads at 64 px; two compete |
| **Camera** | 3/4 view: camera about 25° above, object turned about 30° to the left, long lens (around 85 mm), almost no perspective distortion | the same angle on all 100 images is what makes them a set |
| **Framing** | subject fills about 75% of the frame width, centred, sitting slightly high so its shadow fits underneath | |
| **Background** | flat deep navy `#0A1222`, a faint darker vignette at the corners, nothing else: no room, no table, no floor line | the card is navy, so the art melts into it; a background scene turns to mush at 64 px |
| **Key light** | soft, warm-white, top-left | |
| **Rim light** | warm gold `#E8B84A`, from behind-right, a thin bright edge down the right side and top of the object | the gold rim is the house signature; it also separates a dark object from a dark background |
| **Shadow** | one soft contact shadow directly under the object, short, no long cast shadows | keeps the silhouette clean |
| **Saturation** | medium. Gold is a deep warm metal, never lemon yellow | DESIGN_SYSTEM §2: "gold is the trap colour"; lemon reads as plastic |
| **Text** | **none, ever.** No letters, numbers, logos, price tags with numbers, labels with words | generators misspell, text is unreadable at 64 px, and the UI already prints the name under the art |
| **Faces** | only where the face is the point (the bull, Vera, the chimp). People are faceless mannequins or seen from behind | human faces turn to mush small; faceless also keeps it PG and avoids looking like any real person |

### The palette

| Role | Hex | Use |
|---|---|---|
| Background | `#0A1222` | every image |
| Navy object | `#101C32`, `#26324A` | suits, phones, safes, velvet |
| Gold metal | `#D4AF37` (base), `#F5CF6A` (highlight), `#7A5A12` (shadow) | metal, trims, rims |
| UI gold | `#F5B301` | only in frame templates, matches the shop's gold lines |
| Brass | `#B48D45` | cheaper metal (the brass nameplate, the bell, the bull statue) |
| Off-white | `#F2EFE4` | paper, shirts, cream suit, ceramics |
| Money green | `#477351` | banknotes ONLY |
| Up green / down red | `#2ECC40` / `#E74C3C` | ONLY when the image is about up or down (a chart, a liquidation). DESIGN_SYSTEM §2: green and red are information |

**Exception: an item's own colour wins.** The money gun is red in the game,
the suspenders are red, the velvet jacket is burgundy, the tracksuit is
purple. Draw the real item. Everything *around* it stays navy and gold.

## 1.3 How the tiers read: the frame templates

The generator draws the **object only**. The tier frame is a separate PNG,
drawn once, laid over every image of that tier (in an editor before upload,
or in-game as a second ImageLabel on top). That way 100 images get exactly the
same frame, which no generator can do on its own.

| Tier | Frame | Looks like | Template file |
|---|---|---|---|
| **Cash item** (bought with Cash) | **navy plate** | a rounded-square navy plate, 1 px dark-gold hairline, faint diagonal engraving hatch in the top-left corner (the shop's existing hatch) | `FRAME_CASH.png` |
| **Robux pass** (one-time) | **gold frame** | the same rounded square with a thick bevelled gold border and small gold corner rivets | `FRAME_PASS.png` |
| **Robux product** (repeatable) | **ticket stub** | a cream-edged ticket shape: navy body, half-circle notches cut in the left and right edges, a perforated dashed gold line near the bottom | `FRAME_PRODUCT.png` |
| **Badge** | **gold rim coin** | a circle with a gold coin-edge rim (fine milled ridges), navy inside | `FRAME_BADGE.png` |
| **Career rank** | **engraved medallion** | drawn per rank (Part 3.8): a round enamel medallion whose metal and pips climb with the rank | no template |
| **Group reward** | **navy plate** + a single gold lanyard-clip notch at top centre | `FRAME_CASH.png` is fine; the notch is optional |

Pass cosmetics (the four Robux suits) use `FRAME_PASS`. Bundle contents and
the Executive Package's five tiles **reuse** the existing item art. No new
images.

## 1.4 Sizes, safe areas, where each one goes

| Use | Export size | Background | Safe area | Shown at |
|---|---|---|---|---|
| Shop card art (Cash, pass suits, lanyard) | **512×512** PNG | **transparent** (cut out from the navy render) | subject inside the central 432×432 (40 px margin) | 72 px (`ShopKit` ART box) |
| Robux pass icon, uploaded to Roblox | **512×512** PNG | **opaque**: art + `FRAME_PASS` baked in | subject inside a central **400 px circle**: Roblox crops pass images to a circle in some places | 150 px on the store, 72 px in our shop |
| Robux product icon, uploaded | **512×512** PNG | opaque: art + `FRAME_PRODUCT` | same 400 px circle | as above |
| Badge, uploaded | **512×512** PNG | opaque: art + `FRAME_BADGE` | subject inside a central **360 px circle** (Roblox crops to a circle; the rim takes the rest) | 150 px on the badge list |
| Career rank emblem | **512×512** master, export **256×256** | transparent | the medallion fills the 256; symbol inside its central 60% | 24–48 px (menu CAREER card, nameplate) |
| Loadout slot art | 512×512 | transparent | central 432 | 72 px |
| Game icon | **512×512** PNG | opaque navy, full bleed | subject inside the central 420×420 (Roblox rounds the corners) | 150 px and down to about 50 px in lists |
| Thumbnails | **1920×1080** PNG | full scene | subject in the central 1600×900; text band in the bottom third or top third | about **256 px wide** on a phone |
| Menu spot icons | 256×256 | transparent | central 216 | 32 px |
| Shop header banner | **2048×192** | opaque navy | left 55% kept empty for "THE SHOP" text | full width of the header |
| Frame templates | 512×512 | transparent | n/a | n/a |

**Two exports, one generation.** For everything sold for Robux: render once,
then save `<SKU>.png` (transparent, for the in-game card) and
`<SKU>_store.png` (navy background + frame, for the Creator Dashboard).

### File naming

`<ID>.png`, where ID is the exact Config id, so code can look the image up
by the id it already has:

| Kind | Name | Folder |
|---|---|---|
| Cash cosmetic / pass suit / lanyard | `<COSMETIC id>.png`, e.g. `MONEY_GUN.png`, `SUIT_VELVET.png`, `GROUP_LANYARD.png` | `assets/icons/` |
| Robux row | `<sku>.png` + `<sku>_store.png`, e.g. `PASS_FLOOR_BOSS.png` | `assets/icons/` |
| Badge | `BADGE_<key>.png`, e.g. `BADGE_BULL_RUB.png` (prefixed: the keys `FIRST_DAY` and `RANK_VP` look like other things) | `assets/icons/badges/` |
| Rank | `RANK_<id>.png`, e.g. `RANK_VP.png` | `assets/icons/ranks/` |
| Loadout | `LOADOUT_1.png` … `LOADOUT_3.png` | `assets/icons/` |
| Frame | `FRAME_CASH.png` etc. | `assets/icons/frames/` |
| Menu | `MENU_<name>.png` | `assets/icons/menu/` |
| Game icon | `GAME_ICON.png` | `assets/store/` |
| Thumbnails | `THUMB_<letter>_<name>.png`, e.g. `THUMB_A_ELEVATOR.png` | `assets/store/` |

**Upload through the Asset Manager with the place open**, so the images
belong to the group (OWNER_GROUP_ID). `src/shared/Textures.luau` explains why:
images uploaded from a personal account silently do not load in a group game.

## 1.5 Layout schematics

### An icon tile (shop card art, 512×512)

```
 0                                                   512
 ┌─────────────────────────────────────────────────────┐ 0
 │  FRAME (template, on top)                           │
 │   ┌─────────────────────────────────────────────┐   │ 40   ← 40 px margin:
 │   │ ////  engraving hatch (Cash plate only)     │   │        nothing important
 │   │ //                          rim light ──┐   │   │        out here
 │   │                 ╭────────────╮          │   │   │
 │   │                 │            │▌ ← gold  │   │   │
 │   │  key light      │   HERO     │▌   edge  ┘   │   │
 │   │  (top-left) ──► │   OBJECT   │▌             │   │
 │   │                 │  ~75% wide │              │   │
 │   │                 │  3/4 view  │              │   │
 │   │                 ╰────────────╯              │   │
 │   │               ░░░░░░░░░░░░░░░ ← soft        │   │
 │   │                                contact      │   │
 │   │   BACKGROUND #0A1222             shadow     │   │
 │   │   (transparent in the shop export)          │   │
 │   └─────────────────────────────────────────────┘   │ 472
 │        ( ·  ·  400 px circle: Robux / badge  · · )  │
 └─────────────────────────────────────────────────────┘ 512
   NO TEXT anywhere. The item name is printed by the UI, under the tile.
```

### A thumbnail (1920×1080)

```
 0                                                                  1920
 ┌──────────────────────────────────────────────────────────────────────┐ 0
 │  160 px margin: no text, no faces cut here                           │
 │   ┌──────────────────────────────────────────────────────────────┐   │ 90
 │   │                                                              │   │
 │   │   background: the office, out of focus, darker, navy-graded  │   │
 │   │                                                              │   │
 │   │                    ┌────────────────────┐                    │   │
 │   │                    │   ONE SUBJECT      │  ← fills ~45% of   │   │
 │   │                    │   (a face, or a    │    the height,     │   │
 │   │                    │   thing with one)  │    gold rim light  │   │
 │   │                    └────────────────────┘                    │   │
 │   │                                                              │   │
 │   │  ╔════════════════════════════════════════╗                  │   │
 │   │  ║  TEXT BAND: max 3 words, Luckiest Guy, ║ ← added in an    │   │
 │   │  ║  white + one gold word, on navy band   ║   editor, never  │   │
 │   │  ╚════════════════════════════════════════╝   by the AI      │   │
 │   └──────────────────────────────────────────────────────────────┘   │ 990
 └──────────────────────────────────────────────────────────────────────┘ 1080
   Test it at 256 px wide on a phone. If the subject is unclear, crop tighter.
```

## 1.6 Do and don't

| Do | Because |
|---|---|
| Shrink every image to **64 px** and look at it before saving | 72 px is the real size in the shop; if you cannot tell what it is, nobody can |
| One big shape with one clear silhouette | silhouettes survive shrinking; detail does not |
| Put the joke in the object (a dying fern, a tiny car in a huge case, a blank sticker on a money stack) | the owner's rule: "memes as mechanics or straight-faced visual bits" |
| Keep the gold rim light on every image | it is what makes 100 separate images read as one shop |
| Generate 4, pick 1 | cheaper than fixing a bad one |
| Use the in-game colour of the item | the icon must match what the player gets |

| Don't | Because |
|---|---|
| Any text, numbers, letters, logos, watermarks | misspelt, unreadable at 64 px, and the UI prints the name already |
| Real brands (no car badges, no watch brands, no bag logos, no famous bull statue exactly copied, no real money) | Roblox rules, and DESIGN.md: nothing real |
| Real people or lookalikes (no actor from the film, no public figures) | taste rule + Roblox rules |
| Tiny detail: keyboards with every key, crowds, wallpapers | turns to grey noise at 64 px |
| Grey as the main colour | the owner's taste: grey reads as unfinished AI work |
| Lemon yellow "gold" | reads as plastic |
| Green or red as decoration | they mean up and down in this game |
| Scenes, rooms, floors, tables behind the object | noise at 64 px |
| Gambling imagery (dice, chips, slot machines, cards, roulette) | DESIGN_SYSTEM §8 and Roblox policy |
| Anything not PG-13 (blood, weapons that look real, smoking that looks glamorous up close: keep the cigar a prop-like object, no person smoking it) | PG-13 |
| The Robux logo in the art | it is Roblox's mark; the UI shows the R$ price |

---

# PART 2 — THE MASTER PROMPT

Paste the right preamble in front of the subject text. Where a prompt below
says `[PREAMBLE A]`, paste block A word for word. Generators drift over a long
set unless the style is restated in every prompt.

### PREAMBLE A — item icon (Cash items, passes, products, suits, lanyard, loadouts)

```
A single game shop icon. Stylised 3D render, smooth matte surfaces, every edge softly bevelled, soft clay-like shading, slightly chunky toy proportions, like a premium mobile-game item render. ONE object only, centred, filling about 75% of the frame width, three-quarter view: camera about 25 degrees above, object turned 30 degrees to the left, long lens, almost no perspective distortion. Background: plain flat deep navy (#0A1222) with a faint darker vignette, nothing else, no floor, no table, no room. Lighting: soft warm-white key light from the top left, a thin bright warm gold rim light (#E8B84A) from behind on the right edge, one short soft contact shadow under the object. Colours: deep navy, warm deep metallic gold (#D4AF37, not lemon yellow), off-white (#F2EFE4); medium saturation. Mood: a luxury product advertisement played completely straight for something slightly ridiculous. Clean bold silhouette that is readable at 64 pixels. No text, no letters, no numbers, no logos anywhere. Square 1:1.
```

### PREAMBLE B — badge and rank (round)

```
A single round game badge emblem. Stylised 3D render, smooth matte and polished metal surfaces, softly bevelled edges, soft clay-like shading. Everything important sits inside a centred circle that takes up the middle 70% of the image; the corners are empty. Front view, very slight tilt. Background: plain flat deep navy (#0A1222). Lighting: soft warm-white key light from the top left, warm gold rim light (#E8B84A) from behind on the right. Colours: deep navy, warm deep metallic gold (#D4AF37, not lemon yellow), off-white (#F2EFE4); medium saturation. One simple symbol, bold silhouette, readable at 48 pixels. Deadpan, serious, like an official corporate medal for something silly. No text, no letters, no numbers, no logos. Square 1:1.
```

### PREAMBLE C — thumbnails (16:9 scenes)

```
A 16:9 promotional key art still for a Roblox game. Stylised 3D render matching Roblox characters: smooth rounded blocky-but-soft avatar bodies, simple expressive cartoon faces, clean bevelled props, soft global illumination. Setting: a slightly shabby 1990s office trading floor, blue-grey walls, grey carpet, white ceiling panel lights, beige computer monitors. Colour grade: deep navy shadows, warm gold highlights, gold rim light on the main subject, background darker and out of focus. One clear subject that reads at 256 pixels wide, cinematic shallow depth of field. Leave the bottom third calm for a text band added later. No text, no letters, no numbers, no logos, no user interface, no real brands, no real people.
```

### PREAMBLE D — menu art (spot icons, banner)

```
Game menu art. Stylised 3D render, smooth matte surfaces, softly bevelled edges, soft clay-like shading. Plain flat deep navy (#0A1222) background. Soft warm-white key light from the top left, thin warm gold rim light (#E8B84A) from the right. Colours: deep navy, warm deep metallic gold (#D4AF37, not lemon yellow), off-white. Very simple, bold silhouette, readable at 32 pixels. Deadpan, expensive-looking. No text, no letters, no numbers, no logos.
```

### NEGATIVE PROMPT — paste into every negative field (`[NEG]` below)

```
text, letters, words, numbers, typography, logo, watermark, signature, brand, label with writing, price tag numbers, caption, border, frame, user interface, multiple objects, cluttered, busy background, room, floor, table, landscape, photorealistic human, real person, celebrity, realistic face, blurry, low resolution, jpeg artifacts, noisy, grainy, lemon yellow, neon, rainbow, pastel, grey dominant, washed out, voxel, Minecraft style, Roblox studs, lego, flat vector, line art, black outlines, anime, hand drawn sketch, gambling, dice, casino chips, playing cards, slot machine, blood, gore, weapon realism
```

If the generator has no negative field, add at the end of the prompt:
`Do not include any text, numbers or logos.` and repeat the background hex.

### Tool notes

- **Midjourney:** add `--ar 1:1 --style raw --s 50` (thumbnails `--ar 16:9`); put
  `[NEG]` after `--no` (comma list). `--sref` the first approved icon on every
  later one: it locks the style better than words.
- **DALL·E / ChatGPT images / Gemini:** paste preamble + subject as one
  paragraph. Ask for "transparent background" only if the tool supports it;
  otherwise keep the navy and cut it out afterwards.
- **Stable Diffusion / Flux:** CFG 5–6, 30 steps, same seed for a whole tier
  helps consistency.
- **Cutting out for the transparent export:** any background remover, then
  check the gold rim light survived on the edge.

### Variant: Roblox's own generators (Studio)

Roblox's Studio generators (Texture Generator, Material Generator, the
Assistant's mesh/texture tools) make **surface textures for 3D models**, not
2D shop icons, so they are not the tool for Parts 3.1–3.10. Use them for the
**in-world** version of an item, so the prop matches its icon. Prompt shape:

```
Surface texture for a stylised Roblox prop: [material, e.g. polished warm gold metal #D4AF37 with soft bevel highlights | deep navy crushed velvet #101C32 | worn brass #B48D45 with light tarnish]. Smooth, clean, low detail, soft clay-like shading, matches a premium mobile game. No text, no logos, no pattern unless stated.
```

And the two flat UI tiles the old brief proposed (they replace Frame-built
hatching in `ShopKit`): *"seamless tiling diagonal hatch of thin parallel gold
lines at 38 degrees on transparent, banknote engraving style, perfectly
uniform, seamless"* and *"seamless tiling halftone of small evenly spaced
round gold dots on transparent, perfectly uniform, seamless"*. Optional; the
Frame version works.

---

# PART 3 — THE PROMPTS

Every prompt = the preamble named in it + the subject text. Every negative =
`[NEG]` + the extra words given. The **deadpan** line under some prompts is
for you, not the generator: it is the joke the image has to land.

## 3.0 Frame templates (make these first)

These are simple shapes. **Drawing them by hand in Photopea / Figma is
faster and more exact than generating them**; prompts are here if you prefer.
Export 512×512 transparent, centre empty (transparent) so the art shows
through.

#### `FRAME_CASH.png` — Cash tier plate
512×512 · transparent centre · overlay on every Cash item
```
A square game item frame, rounded corners, deep navy (#101C32) plate with a 1-pixel thin dark gold (#A87A04) hairline border, faint diagonal engraving hatch lines only in the top-left corner, the centre completely empty and transparent. Flat, clean, front view, no text, no logo. Square 1:1.
```
Negative: `[NEG]`, object, subject in the middle, thick border, ornament

#### `FRAME_PASS.png` — Robux pass gold frame
512×512 · transparent centre
```
A square game item frame, rounded corners, a thick bevelled polished gold (#D4AF37) border about 6% of the width, four small round gold rivets in the corners, a thin bright gold inner line, the centre completely empty and transparent. Stylised 3D, soft shading, warm gold rim light. No text, no logo. Square 1:1.
```
Negative: `[NEG]`, object in the centre, gems, filigree, crown

#### `FRAME_PRODUCT.png` — Robux product ticket stub
512×512 · transparent centre
```
A square game item frame shaped like a ticket stub: deep navy body, a thin off-white (#F2EFE4) outer edge, a half-circle notch cut into the middle of the left edge and the right edge, a perforated dashed gold line running across near the bottom, the centre completely empty and transparent. Flat, clean, front view. No text, no numbers, no logo. Square 1:1.
```
Negative: `[NEG]`, admit one, writing, serial number, barcode

#### `FRAME_BADGE.png` — badge coin rim
512×512 · transparent centre
```
A circular coin rim for a game badge: a polished warm gold (#D4AF37) ring about 7% of the diameter with a finely milled coin edge, a thin bright inner gold line, the circle touching the image edges, the centre completely empty and transparent, the four corners transparent. Stylised 3D, soft shading. No text, no stars, no logo. Square 1:1.
```
Negative: `[NEG]`, writing around the rim, laurel, stars

---

## 3.1 Cash items: IN YOUR HAND (`tool`)

#### `MONEY_GUN.png` — FLEX Money Gun
512×512 · transparent · Cash · tool
Subject: the red toy money gun, notes fanning out.
```
[PREAMBLE A]
Subject: a chunky glossy red plastic toy money gun, exactly like a party cash-spraying pistol, with a wide slot on top and a short stubby barrel, side panel blank and smooth. Four pale green banknotes (#477351) with a blank oval where a portrait would be fan out of the muzzle in a neat arc. The red is the item's real colour; everything around it stays navy and gold.
```
Negative: `[NEG]`, real gun, metal firearm, realistic weapon, writing on the gun, dollar signs

#### `CIGAR.png` — Celebration Cigar
512×512 · transparent · Cash · tool
Subject: one fat cigar with a blank gold band, ember glowing.
```
[PREAMBLE A]
Subject: a single fat brown cigar lying at a diagonal, far too long, a plain blank gold paper band near one end, the other end with a soft glowing orange ember and one thin curl of pale smoke. Resting on nothing.
```
Negative: `[NEG]`, person, mouth, hand, ashtray, cigarette, writing on the band

#### `CHAMPAGNE.png` — Champagne Bottle
512×512 · transparent · Cash · tool
Subject: dark bottle, gold foil, cork mid-air.
```
[PREAMBLE A]
Subject: a dark green-black champagne bottle standing upright, gold foil neck, a blank off-white label with a thin gold border, the cork floating just above the open neck with a small crown of white foam between them.
```
Negative: `[NEG]`, brand label, writing on the label, glasses, ice bucket

#### `BIG_CHEQUE.png` — The Oversized Cheque
512×512 · transparent · Cash · tool
Subject: a huge novelty cheque and a normal-sized pen.
```
[PREAMBLE A]
Subject: an absurdly oversized novelty presentation cheque made of thick off-white card with a gold border and blank ruled lines where the writing would go, standing at an angle. Leaning against its bottom corner, a single normal-sized gold ballpoint pen, tiny next to it, so the cheque reads as enormous.
```
Negative: `[NEG]`, handwriting, amount, bank name, signature, numbers

Deadpan: the pen is for scale.

#### `BRICK_PHONE.png` — The Brick Phone
512×512 · transparent · Cash · tool
Subject: a 1980s brick mobile, aerial up.
```
[PREAMBLE A]
Subject: a 1980s brick mobile phone, chunky navy (#26324A) body, off-white rubber keypad with blank keys, a long stubby black aerial fully extended, standing upright.
```
Negative: `[NEG]`, smartphone, screen content, digits on keys, brand

---

## 3.2 Cash items: THE SUIT (`outfit`)

#### `SUIT_NAVY.png` — Navy Pinstripe
512×512 · transparent · Cash · outfit
Subject: navy pinstripe jacket on an invisible body.
```
[PREAMBLE A]
Subject: a navy (#101C32) pinstripe suit jacket with fine gold pinstripes, wide lapels, crisp white shirt collar and a gold tie, a white pocket square, worn by an invisible body so the jacket holds its shape with nobody inside, front three-quarter view, from the shoulders to the hips.
```
Negative: `[NEG]`, head, face, hands, mannequin, hanger

#### `SUIT_CREAM.png` — Cream Double-Breasted
512×512 · transparent · Cash · outfit
Subject: cream double-breasted jacket, gold buttons.
```
[PREAMBLE A]
Subject: a cream (#F2EFE4) double-breasted suit jacket, two rows of gold buttons, wide peak lapels, a navy tie on a white shirt, worn by an invisible body so it holds its shape with nobody inside, front three-quarter view, shoulders to hips.
```
Negative: `[NEG]`, head, face, hands, mannequin, hanger, white on white

---

## 3.3 Cash items: WORN (`accessory`), THE NAMEPLATE (`flair`), ON YOUR WRIST / ROUND YOUR NECK

#### `SHADES.png` — Gold Aviators
512×512 · transparent · Cash · accessory
Subject: gold aviators, navy lenses.
```
[PREAMBLE A]
Subject: a pair of gold-framed aviator sunglasses, dark navy mirrored lenses with one gold highlight streak across them, arms folded open, front three-quarter view.
```
Negative: `[NEG]`, face, eyes, brand on the lens

#### `WATCH.png` — Obnoxious Watch
512×512 · transparent · Cash · accessory
Subject: an enormous gold watch.
```
[PREAMBLE A]
Subject: an enormous gold wristwatch with a chunky link bracelet whose links are as thick as bricks, a dial as big as a saucer, off-white face with simple gold baton markers and two gold hands, no numerals. Lying in a loose curl, three-quarter view.
```
Negative: `[NEG]`, numerals, brand name, crown logo, wrist, arm

#### `SUSPENDERS.png` — The Suspenders
512×512 · transparent · Cash · accessory
Subject: red braces AND a belt.
```
[PREAMBLE A]
Subject: a pair of bright red clip-on braces laid in a V shape, gold metal clips, and threaded through the bottom of them a brown leather belt with a gold buckle, buckled, as if worn together.
```
Negative: `[NEG]`, person, trousers, mannequin
Deadpan: worn with a belt, which defeats both of them.

#### `SLICKBACK.png` — The Slickback
512×512 · transparent · Cash · accessory
Subject: a floating wet-look hairpiece with a comb in it.
```
[PREAMBLE A]
Subject: a glossy wet-look slicked-back hairstyle as a floating hairpiece with no head under it, near-black brown with strong gold sheen highlights, perfectly rigid, a small gold comb stuck in the back of it, three-quarter view.
```
Negative: `[NEG]`, head, face, wig stand, mannequin, scalp

#### `NAMEPLATE_GOLD.png` — Gold Nameplate
512×512 · transparent · Cash · flair
Subject: polished gold wedge nameplate, blank.
```
[PREAMBLE A]
Subject: a polished gold desk nameplate on a wedge-shaped base, the front face blank and mirror-bright, sitting on a thin navy marble foot, three-quarter view.
```
Negative: `[NEG]`, engraved name, writing, desk

#### `NAMEPLATE_BRASS.png` — The Brass Nameplate
512×512 · transparent · Cash · flair
Subject: the cheaper one, and it shows.
```
[PREAMBLE A]
Subject: a dull brass (#B48D45) desk nameplate on a wedge-shaped base, blank face, slightly tarnished at the edges, one of its two corner screws missing, the plate very slightly crooked, three-quarter view.
```
Negative: `[NEG]`, engraved name, writing, shiny gold
Deadpan: everyone can tell from across the floor.

#### `THE_WATCH.png` — The Watch (ON YOUR WRIST)
512×512 · transparent · Cash · wrist
Subject: a heavy diver's watch with a loan tag tied on.
```
[PREAMBLE A]
Subject: a heavy gold-and-navy diver's wristwatch with a chunky bezel and a navy dial with gold markers, no numerals, lying flat, and tied to its strap with string a small off-white paper luggage tag, blank, like a shop's loan tag.
```
Negative: `[NEG]`, writing on the tag, numerals, brand, crown logo
Deadpan: it is on loan; the shop has your passport.

#### `THE_ICE.png` — The Ice (ROUND YOUR NECK)
512×512 · transparent · Cash · neck
Subject: an iced-out chain that is visibly acrylic.
```
[PREAMBLE A]
Subject: a thick gold chain necklace with a big pendant shaped like a bull's head, both covered in large chunky clear stones that are obviously cheap acrylic, slightly cloudy plastic with moulding seams, one stone missing leaving an empty socket. Laid in a loose loop, pendant at the front.
```
Negative: `[NEG]`, neck, person, real diamonds sparkle, brand, letters

---

## 3.4 Cash items: ON YOUR DESK (`desk`)

#### `FERN.png` — The Fern
512×512 · transparent · Cash · desk
Subject: a small dying fern, lit like a jewel.
```
[PREAMBLE A]
Subject: a small potted fern in a plain terracotta pot, visibly dying: three drooping fronds with brown crispy tips, one fallen leaf lying beside the pot. Lit beautifully, as if it were an expensive product.
```
Negative: `[NEG]`, healthy plant, flowers, desk
Deadpan: it is not doing well; nobody has claimed it.

#### `WATCH_TRAY.png` — The Watch Tray
512×512 · transparent · Cash · desk
Subject: six identical gold watches in a velvet tray.
```
[PREAMBLE A]
Subject: a shallow open watch tray lined with navy velvet, holding six identical gold wristwatches in two neat rows of three on little velvet cushions, seen from above at an angle.
```
Negative: `[NEG]`, numerals, brand, crown logo, glass lid

#### `TROPHY.png` — The Trophy
512×512 · transparent · Cash · desk
Subject: a gold cup with a blank plate and a price sticker.
```
[PREAMBLE A]
Subject: a gold two-handled trophy cup on a navy plinth, the engraving plate blank, and a small round white price sticker, blank, still stuck on the side of the plinth.
```
Negative: `[NEG]`, engraving, writing, numbers on the sticker, figurine on top
Deadpan: it does not say who awarded it. (You did.)

#### `GOLD_KEYBOARD.png` — The Gold Keyboard
512×512 · transparent · Cash · desk
Subject: six oversized solid gold keys.
```
[PREAMBLE A]
Subject: a short section of a computer keyboard made of solid polished gold: six oversized blank gold keys in two rows on a thick gold base, one key pressed slightly down, three-quarter view from above.
```
Negative: `[NEG]`, letters on keys, full keyboard, many small keys

#### `DESK_BULL.png` — The Desk Bull
512×512 · transparent · Cash · desk
Subject: a small bronze charging bull, nose polished.
```
[PREAMBLE A]
Subject: a small bronze (#76522B) charging-bull statuette, head lowered, horns forward, on a navy marble base; the tip of its nose and horns rubbed bright gold from handling while the rest stays dark bronze. Three-quarter view.
```
Negative: `[NEG]`, famous statue replica, plaque, writing

#### `SECOND_PHONE.png` — The Second Phone
512×512 · transparent · Cash · desk
Subject: a ringing desk phone that is unplugged.
```
[PREAMBLE A]
Subject: a navy 1980s desk telephone with a gold dial, the off-white handset jumping up out of its cradle as if ringing, two short curved ring lines beside it, and its cord hanging loose and unplugged at the back, the plug dangling in the air.
```
Negative: `[NEG]`, digits on the dial, wall socket, second phone
Deadpan: rings whenever the first one does; cannot be answered.

---

## 3.5 Cash items: BEHIND YOU (`shelf`)

#### `OWN_HUMIDOR.png` — Your Own Humidor
512×512 · transparent · Cash · shelf
```
[PREAMBLE A]
Subject: an open dark polished wood cigar humidor, lid raised, lined in gold, a neat row of brown cigars inside each with a blank gold band, three-quarter view.
```
Negative: `[NEG]`, writing on the bands, brand, smoke

#### `OWN_ICE_BUCKET.png` — The Ice Bucket
512×512 · transparent · Cash · shelf
```
[PREAMBLE A]
Subject: a gold champagne ice bucket with two ring handles, full of clear ice cubes, the dark neck of a bottle with gold foil sticking out, perfect frozen beads of condensation on the outside that never run. Three-quarter view.
```
Negative: `[NEG]`, label, brand, glasses, stand

#### `AWARD_WALL.png` — The Award Wall
512×512 · transparent · Cash · shelf
```
[PREAMBLE A]
Subject: a tight overlapping cluster of five small certificates in gold picture frames, off-white paper with only a faint blank gold seal shape on each, two big frames and three noticeably smaller ones, front view, slight angle.
```
Negative: `[NEG]`, writing, names, text on certificates, wall
Deadpan: eleven certificates; nine are for attendance. (Five read at 64 px; eleven do not.)

#### `MODEL_YACHT.png` — The Model Yacht
512×512 · transparent · Cash · shelf
```
[PREAMBLE A]
Subject: a small display model of a sleek white motor yacht with a navy hull stripe, resting on a gold cradle stand, and propped against the stand a folded glossy brochure showing only a blurred photo of the same yacht. Side three-quarter view.
```
Negative: `[NEG]`, writing on the brochure, sea, water, name on the hull

---

## 3.6 Cash items: BESIDE THE DESK (`floor`)

#### `SUPERCAR.png` — The Supercar
512×512 · transparent · Cash · floor
Subject: a tiny gold car in a display case far too big for it.
```
[PREAMBLE A]
Subject: a tall museum-style glass display case with a gold frame on a navy plinth, far too large for what is inside it: a tiny gold sports car, the size of a toy, sitting in the middle of the empty case floor. Three-quarter view.
```
Negative: `[NEG]`, full-size car, real car brand, badge, logo, several cars
Deadpan: the joke is the scale. If it makes a normal car, ask for "a display case far too large for the tiny car inside it".

#### `PUTTING_GREEN.png` — The Putting Green
512×512 · transparent · Cash · floor
```
[PREAMBLE A]
Subject: a very short strip of green putting felt, barely longer than a shoe, with a gold cup hole far too close to the end, a tiny blank gold flag, and one white golf ball. Three-quarter view.
```
Negative: `[NEG]`, golf course, grass field, writing on the flag

#### `SAFE.png` — The Floor Safe
512×512 · transparent · Cash · floor
```
[PREAMBLE A]
Subject: a chest-height navy steel floor safe with a gold combination dial (no numbers) and gold hinges, the heavy door standing ajar, the inside visibly completely empty. Three-quarter view.
```
Negative: `[NEG]`, money inside, gold bars inside, numbers on the dial
Deadpan: empty, and ajar on purpose.

---

## 3.7 Cash items: ONCE A DAY (`stunt`)

Stunts are the elite items, so they carry the "lasers on elite stunts" taste:
a little more light play, the same single-object rule.

#### `CONFETTI_CANNON.png` — The Confetti Cannon
```
[PREAMBLE A]
Subject: a handheld gold party confetti cannon tube firing a burst of gold and off-white confetti diagonally up and to the right, side view.
```
Negative: `[NEG]`, hand, person, real cannon, gun
512×512 · transparent · Cash · stunt

#### `ENTOURAGE.png` — The Entourage
512×512 · transparent · Cash · stunt
```
[PREAMBLE A]
Subject: three identical tall figures in navy suits with gold ties and black sunglasses standing shoulder to shoulder in a tight row, smooth faceless mannequin heads, hands folded in front, front view, perfectly symmetrical.
```
Negative: `[NEG]`, facial features, mouths, guns, earpieces with text
Deadpan: they do not speak and will not explain themselves. No faces: the joke is that they are interchangeable.

#### `LOBSTER_LUNCH.png` — The Lobster Lunch
512×512 · transparent · Cash · stunt
```
[PREAMBLE A]
Subject: a whole red cooked lobster on an off-white plate, a polished gold cloche floating just above it as if just lifted, and beside the plate a small empty gold tip saucer. Three-quarter view.
```
Negative: `[NEG]`, waiter, hand, restaurant, coins with numbers
Deadpan: he waits for a tip.

#### `PA_ANNOUNCEMENT.png` — The PA Announcement
512×512 · transparent · Cash · stunt
```
[PREAMBLE A]
Subject: a gold public-address horn speaker on a short ceiling bracket, the bell of the horn pointing down and right, three curved gold sound arcs coming out of it. Side view.
```
Negative: `[NEG]`, microphone, person, speech bubble with writing

#### `SCREENSHOT.png` — The Screenshot
512×512 · transparent · Cash · stunt
```
[PREAMBLE A]
Subject: a smartphone standing upright, its screen showing one huge bright green upward arrow filling the screen, and along the very bottom edge of the screen one tiny thin grey strip like fine print.
```
Negative: `[NEG]`, numbers, chart labels, app interface, brand, hand
Deadpan: the number has been improved; the real one is in the small print.

#### `JET_SET.png` — The Jet Set
512×512 · transparent · Cash · stunt
```
[PREAMBLE A]
Subject: a cream leather private-jet seat and an oval aircraft window, revealed as a stage set: seen from a three-quarter back angle so the plain plywood back of the window wall and a wooden prop brace holding it up are clearly visible.
```
Negative: `[NEG]`, real aircraft, airline logo, people, sky scene
Deadpan: it is plywood.

#### `RENTAL.png` — The Rental
512×512 · transparent · Cash · stunt
```
[PREAMBLE A]
Subject: a glossy black luxury SUV with no badges, half under a gold dust cover that is sliding off it, and hanging from its wing mirror a large blank off-white paper rental tag on a string. Three-quarter front view.
```
Negative: `[NEG]`, car brand, badge, grille logo, number plate, writing on the tag
Deadpan: the car has to be back by five.

#### `BOXES.png` — The Boxes
512×512 · transparent · Cash · stunt
```
[PREAMBLE A]
Subject: a neat group of six crisp luxury shopping bags in navy and cream with gold rope handles, completely blank with no logo, one bag tipped over on its side showing it is empty inside.
```
Negative: `[NEG]`, brand, logo, writing, tissue paper with print
Deadpan: a shop with no name; anybody may look inside.

#### `COURSE.png` — The Course
512×512 · transparent · Cash · stunt
```
[PREAMBLE A]
Subject: a round ring light on a tripod, and in front of it a neat stack of green banknotes (#477351) held by a paper band with a big blank bright sticker on it, the kind that would say "prop".
```
Negative: `[NEG]`, writing on the sticker, person, camera brand, numbers on the notes
Deadpan: the money is a prop and says so. Generators cannot spell, so the sticker is blank; it still reads as a label.

#### `FOLLOWERS.png` — The Followers
512×512 · transparent · Cash · stunt
```
[PREAMBLE A]
Subject: a row of three identical small intern figures in white shirts and navy lanyards, faceless smooth heads, all clapping in exactly the same pose, with three more identical ones behind them as darker silhouettes. Front view.
```
Negative: `[NEG]`, facial features, crowd, writing on lanyards

#### `PARTY.png` — The Party
512×512 · transparent · Cash · stunt
```
[PREAMBLE A]
Subject: a mirrored disco ball hanging on a short chain from a single white square office ceiling tile, throwing small gold light flecks around it.
```
Negative: `[NEG]`, dance floor, people, DJ, neon colours, rainbow
Deadpan: it is a weekday afternoon. The ceiling tile is the joke.

#### `THE_EDIT.png` — The Edit
512×512 · transparent · Cash · stunt
```
[PREAMBLE A]
Subject: three small beige office monitors stacked in a pyramid, each screen showing one bright green upward arrow, with two thin bright gold laser beams crossing in front of them in an X.
```
Negative: `[NEG]`, numbers, charts with labels, person, neon rainbow lasers

#### `GLOW_UP.png` — The Glow Up
512×512 · transparent · Cash · stunt
```
[PREAMBLE A]
Subject: a cheap white plastic desk fan blowing hard, and floating in its wind a pair of gold aviator sunglasses, lit from above by a narrow cone of warm gold spotlight.
```
Negative: `[NEG]`, person, face, hair, brand on the fan
Deadpan: the wind machine is an intern with a desk fan.

#### `THE_BURN.png` — The Burn
512×512 · transparent · Cash · stunt
```
[PREAMBLE A]
Subject: a small neat pile of banded green banknote stacks on fire with tidy stylised orange flames, each band with a blank bright sticker, and standing right beside the pile a red fire extinguisher.
```
Negative: `[NEG]`, writing on the stickers, numbers on notes, smoke filling the frame, person
Deadpan: every note says PROP; the fire department comes anyway.

#### `SNAP.png` — The Snap
512×512 · transparent · Cash · stunt
```
[PREAMBLE A]
Subject: one hand mid finger-snap, white shirt cuff with a gold cufflink, a small bright gold spark at the point of the snap, and one small dark storm cloud floating just above the hand.
```
Negative: `[NEG]`, face, full person, rings with writing, extra fingers

#### `MONEY_BELT.png` — The Money Belt
512×512 · transparent · Cash · stunt
```
[PREAMBLE A]
Subject: a wide belt made entirely of banded green banknote stacks joined in a ring, standing upright like a tyre, each band with a blank bright sticker, a gold buckle at the front.
```
Negative: `[NEG]`, person, writing on stickers, numbers on notes

#### `THE_PUMP.png` — The Pump
512×512 · transparent · Cash · stunt
```
[PREAMBLE A]
Subject: a gold barbell whose bar is bent into one sharp peak in the middle, like a price chart that rallies straight up and then crashes straight down, a heavy gold weight plate on each end.
```
Negative: `[NEG]`, person, gym, numbers on plates, chart labels
Deadpan: the ticker rallies, so do your arms, then it dumps.

---

## 3.8 Robux tier

### Pass cosmetics (THE WARDROBE's four suits) — `FRAME_PASS`

#### `SUIT_VELVET.png` — The Smoking Jacket
512×512 · transparent · pass suit (PASS_WARDROBE)
```
[PREAMBLE A]
Subject: a burgundy crushed velvet smoking jacket with black satin shawl lapels and a gold tasselled belt, worn by an invisible body so it holds its shape with nobody inside, front three-quarter view, shoulders to hips.
```
Negative: `[NEG]`, head, hands, fireplace, room

#### `SUIT_LAME.png` — The Gold Lamé
512×512 · transparent · pass suit
```
[PREAMBLE A]
Subject: a suit jacket made of shiny gold lamé fabric, reflective and crinkled, worn by an invisible body so it holds its shape with nobody inside, a gold tie on a gold shirt, front three-quarter view, shoulders to hips.
```
Negative: `[NEG]`, head, hands, sequins with letters

#### `SUIT_PYJAMAS.png` — The Silk Pyjamas
512×512 · transparent · pass suit
```
[PREAMBLE A]
Subject: a navy silk pyjama shirt with crisp white piping on the collar, cuffs and pocket, worn by an invisible body so it holds its shape with nobody inside, one pillow crease across the front, front three-quarter view.
```
Negative: `[NEG]`, head, hands, bed, monogram

#### `SUIT_VELOUR.png` — The Velour Tracksuit
512×512 · transparent · pass suit
```
[PREAMBLE A]
Subject: a purple velour tracksuit top with a chunky gold zip pulled halfway down, worn by an invisible body so it holds its shape with nobody inside, front three-quarter view.
```
Negative: `[NEG]`, head, hands, sports brand, stripes logo, writing

### Passes — `FRAME_PASS`, two exports each (`<sku>.png` + `<sku>_store.png`)

#### `PASS_FLOOR_BOSS.png` — The Floor Boss (299 R$)
512×512 · pass · circle-safe
```
[PREAMBLE A]
Subject: a tall gold executive desk chair behind a navy corner desk with gold trim, a blank polished gold nameplate on the desk, and a short gold velvet-rope barrier in front of the desk. Everything inside a centred circle. Three-quarter view.
```
Negative: `[NEG]`, person, writing on the nameplate, office room

#### `PASS_WARDROBE.png` — The Wardrobe (199 R$)
512×512 · pass · circle-safe
```
[PREAMBLE A]
Subject: a short gold clothes rail holding four jackets on gold hangers, side by side: a burgundy velvet smoking jacket, a shiny gold lamé jacket, a navy silk pyjama shirt with white piping, a purple velour track top. Front view, inside a centred circle.
```
Negative: `[NEG]`, people, mannequins, shop, writing
(The four must match `SUIT_VELVET`, `SUIT_LAME`, `SUIT_PYJAMAS`, `SUIT_VELOUR`.)

#### `PASS_GOLD_FLEX.png` — Gold Flex Kit (149 R$)
512×512 · pass · circle-safe
```
[PREAMBLE A]
Subject: the same chunky toy money gun as the red one, but fully gold-plated and glossy, with gold-tinted banknotes fanning out of the muzzle, the front note showing a blank oval portrait frame. Side three-quarter view, inside a centred circle.
```
Negative: `[NEG]`, real gun, realistic weapon, face on the note, writing

#### `PASS_CHANT.png` — The Chant (149 R$)
512×512 · pass · circle-safe
```
[PREAMBLE A]
Subject: a faceless smooth mannequin torso in a navy suit, one fist pressed against its chest, three gold concentric sound rings pulsing out from the fist. Front view, inside a centred circle.
```
Negative: `[NEG]`, facial features, real person, musical notes with letters

#### `PASS_LOADOUT.png` — Three Loadout Slots (99 R$)
512×512 · pass · circle-safe
```
[PREAMBLE A]
Subject: a short gold rail with exactly three gold coat hangers hanging from it, evenly spaced, each with a small navy tag, and the rail ending in a neat gold stop so there is clearly no room for a fourth. Front view, inside a centred circle.
```
Negative: `[NEG]`, clothes, numbers, writing on the tags
Deadpan: three, not more.

#### `PASS_DESK_MOVES.png` — The Desk Moves (99 R$)
512×512 · pass · circle-safe
```
[PREAMBLE A]
Subject: two hands mid slow-clap, white shirt cuffs with gold cufflinks, just above the edge of a navy desk with a gold trim strip. Front view, inside a centred circle.
```
Negative: `[NEG]`, face, full body, extra fingers, writing

#### `BUNDLE_SIGNING_BONUS.png` — The Signing Bonus (149 R$)
512×512 · pass (bundle) · circle-safe
```
[PREAMBLE A]
Subject: a navy gift box with a gold ribbon, its lid lifting off, and coming out of it: the lapel of a navy pinstripe suit jacket, a pair of gold aviator sunglasses resting on the rim, and a small dying fern in a terracotta pot. Three-quarter view, inside a centred circle.
```
Negative: `[NEG]`, gift tag with writing, confetti, people
(Its contents are `SUIT_NAVY`, `SHADES`, `FERN`: same look as those three icons.)

#### `BUNDLE_EXECUTIVE.png` — The Executive Package (699 R$)
512×512 · pass (bundle) · circle-safe
```
[PREAMBLE A]
Subject: a navy leather briefcase with gold corners and gold clasps, its lid slightly open, and in a neat row on top of the lid five small square gold tiles. Three-quarter view, inside a centred circle.
```
Negative: `[NEG]`, the word executive, writing, logos on tiles, money spilling

### Developer products — `FRAME_PRODUCT`, two exports each

#### `PROD_SNACK.png` — A Snack From The Machine (25 R$)
512×512 · product · circle-safe
```
[PREAMBLE A]
Subject: a single foil crisp packet in navy and gold, a blank label panel, slightly crumpled, standing upright, one crisp lying beside it. Front view, inside a centred circle.
```
Negative: `[NEG]`, brand, writing, nutrition label, vending machine

#### `PROD_ROUND.png` — A Round For The Floor (75 R$)
512×512 · product · circle-safe
```
[PREAMBLE A]
Subject: four champagne flutes raised and clinking together in a tight cluster, pale gold sparkling liquid, a few bubbles, seen from slightly below. Inside a centred circle.
```
Negative: `[NEG]`, hands, people, bottle label, writing

#### `PROD_BELL.png` — Ring The Bell (49 R$)
512×512 · product · circle-safe
```
[PREAMBLE A]
Subject: a polished brass (#B48D45) bell hanging in a small brass yoke on a short navy post, a red pull rope hanging from its clapper, the bell tilted mid-swing with two short curved ring lines beside it. Three-quarter view, inside a centred circle.
```
Negative: `[NEG]`, church, tower, writing, stock exchange logo

#### `PROD_RAIN.png` — Make It Rain (99 R$)
512×512 · product · circle-safe
```
[PREAMBLE A]
Subject: a shower of pale green banknotes (#477351) falling and tumbling down from the top of the frame, one note large in the front, face-on, with a blank gold oval portrait frame in its middle. Inside a centred circle.
```
Negative: `[NEG]`, face in the oval, real currency, president, numbers, writing

#### `PROD_BAND.png` — The Band (149 R$)
512×512 · product · circle-safe
```
[PREAMBLE A]
Subject: a stylised friendly cartoon chimpanzee marching side-on, wearing a navy marching-band jacket with gold piping and a tall shako hat with a gold plume, playing a small brass trumpet, one knee raised mid-step, completely serious expression. Inside a centred circle.
```
Negative: `[NEG]`, realistic ape, scary, crowd, writing on the drum, flags
Deadpan: trading carries on; nobody knows why.

---

## 3.9 The group reward

#### `GROUP_LANYARD.png` — The Company Lanyard
512×512 · transparent · group reward · `FRAME_CASH`
```
[PREAMBLE A]
Subject: a navy fabric lanyard with a gold metal clip, and hanging from it a blank white plastic ID card with one thin gold stripe across the top and three small gold bars in the lower corner, as if marking a rank. The card is very slightly too big for the clip.
```
Negative: `[NEG]`, photo, face, name, barcode, writing, company logo
Deadpan: it opens no doors.

---

## 3.10 Loadouts (the three LOADOUTS cards in My Wardrobe)

Shown on the three loadout cards. One family, the count is the difference.

#### `LOADOUT_1.png`
512×512 · transparent · loadout slot 1
```
[PREAMBLE A]
Subject: one empty gold coat hanger hanging from a single short gold hook, with one small round gold tag tied to it. Front view.
```
Negative: `[NEG]`, clothes, numbers, writing on the tag

#### `LOADOUT_2.png`
```
[PREAMBLE A]
Subject: one empty gold coat hanger hanging from a single short gold hook, with two small round gold tags tied to it side by side. Front view.
```
Negative: `[NEG]`, clothes, numbers, writing on the tags
512×512 · transparent · loadout slot 2

#### `LOADOUT_3.png`
```
[PREAMBLE A]
Subject: one empty gold coat hanger hanging from a single short gold hook, with three small round gold tags tied to it side by side. Front view.
```
Negative: `[NEG]`, clothes, numbers, writing on the tags
512×512 · transparent · loadout slot 3

(Optional. If the cards already read clearly as "1 / 2 / 3", skip these.)

---

## 3.11 Badges (13) — PREAMBLE B, `FRAME_BADGE`

Every badge is uploaded as `BADGE_<key>.png`: art + `FRAME_BADGE`, opaque
navy, subject inside the central 360 px circle. The ideas from
`docs/notes/BADGES_SETUP.md` are kept where they had no text; the ones that relied
on text ("GOOD LUCK", "x100", "GG", "VICE PRESIDENT") are redrawn so the
object says it.

#### `BADGE_WELCOME.png` — First Day of Work
```
[PREAMBLE B]
Subject: a blank white paper visitor badge in a clear plastic sleeve on a navy lanyard with a gold clip, hanging straight.
```
Negative: `[NEG]`, writing, name, photo

#### `BADGE_FIRST_DAY.png` — Made Quota
```
[PREAMBLE B]
Subject: a single gold bar of a bar chart rising to just touch a thin dashed gold target line, barely clearing it by a hair, with a small gold tick mark above.
```
Negative: `[NEG]`, numbers, axis labels, many bars

#### `BADGE_SEVEN_QUOTAS.png` — A Full Week
```
[PREAMBLE B]
Subject: a small off-white desk calendar page on a navy stand, marked with seven thick gold tally strokes (a bundle of five crossed through, then two).
```
Negative: `[NEG]`, dates, numbers, month name, writing

#### `BADGE_LIQUIDATED.png` — Margin of Error
```
[PREAMBLE B]
Subject: a single red (#E74C3C) price candlestick falling out through the bottom of the circle, tilted, with short motion lines above it.
```
Negative: `[NEG]`, numbers, chart labels, green, several candles

#### `BADGE_ARRESTED.png` — Assisting With Enquiries
```
[PREAMBLE B]
Subject: a pair of gold handcuffs hanging off a round brass elevator call button whose downward arrow is lit warm white.
```
Negative: `[NEG]`, person, police badge with writing, numbers, floor display

#### `BADGE_LEAVING_DO.png` — The Leaving Do
```
[PREAMBLE B]
Subject: a small rectangular white sheet cake with one lit candle stuck slightly off-centre, a crooked squiggle of gold icing across the top that is not words.
```
Negative: `[NEG]`, writing in icing, letters, numbers, party hats

#### `BADGE_HUNDRED_X.png` — Times One Hundred
```
[PREAMBLE B]
Subject: a chunky gold control lever pushed all the way to the very top of its slot, where the slot glows red, the rest of the slot navy.
```
Negative: `[NEG]`, numbers, x100, markings, labels

#### `BADGE_GG_EZ.png` — Somebody Said It
```
[PREAMBLE B]
Subject: an empty white speech bubble with a small gold crown sitting tilted on its top corner.
```
Negative: `[NEG]`, letters in the bubble, GG, writing, emoji

#### `BADGE_MET_VERA.png` — It's Me
```
[PREAMBLE B]
Subject: a round bright yellow (#FFD60A) smiley assistant face with pink blush cheeks and navy dot eyes, smiling, except one eye is slightly too big and slightly too low, and the smile is a little too wide.
```
Negative: `[NEG]`, scary, horror, teeth, blood, emoji brand
(Vera's real colours are in `PropColors.luau`: body `#FFD60A`, cheeks `#F8826B`, ink `#0A1222`.)

#### `BADGE_BOSS_DEFEATED.png` — Margin Call Defeated
```
[PREAMBLE B]
Subject: a horizontal health bar with a gold frame, completely empty except a thin last sliver of red at the left end, the frame cracked through the middle.
```
Negative: `[NEG]`, numbers, skull, monster, writing

#### `BADGE_BULL_RUB.png` — For Luck
```
[PREAMBLE B]
Subject: the head of a dark bronze bull statue, front view, horns forward, its nose rubbed bright shining gold while the rest stays dark bronze.
```
Negative: `[NEG]`, hand, full body, plaque, writing

#### `BADGE_STREAK_7.png` — Seven Mornings
```
[PREAMBLE B]
Subject: an off-white paper punch card standing upright with seven neat round holes punched in a row, each hole rimmed with a glint of gold.
```
Negative: `[NEG]`, writing, numbers, dates, coffee shop logo

#### `BADGE_RANK_VP.png` — Vice President
```
[PREAMBLE B]
Subject: one polished brass door plate, blank, in sharp focus at the front, and behind it a long row of identical blank brass door plates receding into the distance.
```
Negative: `[NEG]`, writing on plates, names, people
Deadpan: there are four hundred of them.

---

## 3.12 Career ranks (7) — PREAMBLE B, engraved medallion

One family: a round enamel medallion. **Two things climb with the rank so
it reads at 24 px without text:** the metal of the rim (paper → steel →
brass → gold → gold + laurel) and the number of small gold pips along the
bottom arc (1 to 7). The symbol in the middle is the job. Export
`RANK_<id>.png`, 256×256 transparent (cut out). Shown on the menu CAREER
card and engraved under the name on a worn nameplate.

Shared wording, already inside each prompt: *a round medallion, the symbol
engraved in raised relief in the centre, N small round gold pips in an arc
along the bottom edge.*

#### `RANK_INTERN.png` — Intern (0 days)
```
[PREAMBLE B]
Subject: a round medallion made of thick off-white card with a plain thin paper edge, a paper coffee cup engraved in raised relief in the centre, 1 small round gold pip at the bottom edge.
```
Negative: `[NEG]`, writing, numbers, coffee brand

#### `RANK_ANALYST.png` — Analyst (3 days)
```
[PREAMBLE B]
Subject: a round medallion of navy enamel with a brushed steel rim, a desk calculator engraved in raised relief in the centre, 2 small round gold pips in an arc along the bottom edge.
```
Negative: `[NEG]`, digits, writing, numbers on keys

#### `RANK_ASSOCIATE.png` — Associate (10 days)
```
[PREAMBLE B]
Subject: a round medallion of navy enamel with a brass rim, a necktie engraved in raised relief in the centre, 3 small round gold pips in an arc along the bottom edge.
```
Negative: `[NEG]`, writing, numbers

#### `RANK_VP.png` — Vice President (25 days)
```
[PREAMBLE B]
Subject: a round medallion of navy enamel with a polished brass rim, a small blank door plate engraved in raised relief in the centre, 4 small round gold pips in an arc along the bottom edge.
```
Negative: `[NEG]`, writing, numbers, letters on the plate

#### `RANK_DIRECTOR.png` — Director (50 days)
```
[PREAMBLE B]
Subject: a round medallion of navy enamel with a gold rim, a fountain pen engraved in raised relief in the centre, 5 small round gold pips in an arc along the bottom edge.
```
Negative: `[NEG]`, writing, numbers, ink text

#### `RANK_MD.png` — Managing Director (100 days)
```
[PREAMBLE B]
Subject: a round medallion of navy enamel with a thick polished gold rim with fine engraved lines, an ornate key engraved in raised relief in the centre, 6 small round gold pips in an arc along the bottom edge.
```
Negative: `[NEG]`, writing, numbers

#### `RANK_PARTNER.png` — Partner (200 days)
```
[PREAMBLE B]
Subject: a round medallion of solid polished gold framed by a gold laurel wreath, a bull's head engraved in raised relief in the centre, 7 small round gold pips in an arc along the bottom edge.
```
Negative: `[NEG]`, writing, numbers, crown, gems

---

## 3.13 The game icon

#### `GAME_ICON.png` — the experience icon
512×512 · opaque navy, full bleed · subject inside the central 420
```
A square game icon for a Roblox game. Stylised 3D render, smooth polished metal, softly bevelled edges. Subject: the head of a gold charging bull, front view, head slightly lowered, horns curving forward toward the viewer, lit hard: strong warm gold rim light all round the silhouette, deep shadows, the nose polished brightest. Background: deep navy (#0A1222) with a soft darker vignette, nothing else. Fills about 80% of the frame, centred. Bold, simple, iconic, readable at 50 pixels. No text, no letters, no numbers, no logos. Square 1:1.
```
Negative: `[NEG]`, full body, famous statue replica, wall street sign, money, multiple objects
(NAMING_AND_THUMBNAILS: "the bull's head or the SS monogram, gold on navy, no text". The monogram has letters, so draw it in vector, not by AI, if you want it as a B test.)

---

## 3.14 Thumbnails (6) — PREAMBLE C, 1920×1080

**Read this first.** Roblox thumbnails must show the real game. Treat these
prompts as the **staging and grading brief** for an in-game capture (private
server, every ScreenGui off, as STORE_PAGE §5 says). If you use a generator,
use it **image-to-image over a real capture** to grade and light it, not to
invent the scene. The text is added afterwards in an editor: Luckiest Guy,
white with one gold word, on a navy band if the background is busy. Never by
the generator.

Order of priority: **A and B ship together, then C**; D, E, F rotate in.

#### `THUMB_A_ELEVATOR.png` — THE ELEVATOR · text: HE'S HERE FOR YOU
```
[PREAMBLE C]
Subject: a police officer stepping out of an open office lift, backlit by bright light from inside the lift so he reads as a dark silhouette with a strong gold rim light. Low camera, lift centred. In the left foreground, large and out of focus, the back of a trader's head in a navy suit, turning to look.
```
Negative: `[NEG]`, gun drawn, violence, real police logo, text on the uniform, face of a real person

#### `THUMB_B_ONE_BANK.png` — TWO FACES, ONE NUMBER · text: ONE BANK ACCOUNT
```
[PREAMBLE C]
Subject: two traders at neighbouring desks, split composition: on the left one celebrating with both fists in the air, big grin; on the right one with head in hands. Between them, an empty space at the centre left clear for a large gold number graphic to be added later.
```
Negative: `[NEG]`, numbers, screens with UI, chart labels

#### `THUMB_C_CARRIED_OUT.png` — CARRIED OUT · text: ONE x100 TRADE
```
[PREAMBLE C]
Subject: side-on view of a liquidated trader in a navy suit being dragged by the ankles across the grey carpet toward an open lift on the right edge of the frame, still clutching a beige keyboard, while the other traders at their desks do not look up.
```
Negative: `[NEG]`, injury, blood, violence, real logos

#### `THUMB_D_SNEEZE.png` — THE SNEEZE · text: BLESS YOU
```
[PREAMBLE C]
Subject: a trading desk frozen at the top of a flip in mid-air, monitors and loose papers flying, the trader who sneezed frozen mid-sneeze with eyes shut, two traders beside recoiling.
```
Negative: `[NEG]`, injury, fluids, gross, text on screens

#### `THUMB_E_MONEY_GUN.png` — THE MONEY GUN · text: none, or GET RICH
```
[PREAMBLE C]
Subject: a trader in a gold suit and gold aviator sunglasses standing on a desk, firing a red toy money gun straight at the camera, pale green banknotes filling the frame, big grin.
```
Negative: `[NEG]`, real gun, real currency, president portrait, numbers

#### `THUMB_F_CELL.png` — THE CELL · text: DAY 3
```
[PREAMBLE C]
Subject: a trader in a navy suit behind grey jail bars, both hands on the bars, a flat resigned expression; behind and out of focus, the bright office carrying on without them.
```
Negative: `[NEG]`, prison violence, numbers, real logos

---

## 3.15 Menu art — PREAMBLE D

The menu already has its strongest images elsewhere: **reuse** them rather
than draw look-alikes. The CAREER line shows `RANK_<id>.png`; the LOGIN
STREAK line can show `BADGE_STREAK_7.png`; the Cash pill keeps its text.
These six are the only new menu pictures.

#### `MENU_SHOP_BANNER.png` — behind THE SHOP header strip
2048×192 · opaque · left 55% empty for the "THE SHOP / YOUR CASH" text
```
[PREAMBLE D]
A very wide 2048 by 192 banner. The left 55% is plain deep navy, empty. On the right side, a soft gold-lit row of a few shop items in silhouette, small and evenly spaced: a money gun, a champagne bottle, a dying fern, a tiny car in a display case, a gold trophy. They fade into the navy toward the left. Very subtle, low contrast so white text on the left stays readable.
```
Negative: `[NEG]`, busy, bright, text area filled, shelves, room

#### `MENU_PITCH_01.png` — ONE BANK ACCOUNT
256×256 · transparent · beside pitch line 01
```
[PREAMBLE D]
Subject: a single gold key on a ring with four small navy tags hanging from it.
```
Negative: `[NEG]`, writing on tags, numbers

#### `MENU_PITCH_02.png` — FIVE MINUTES A DAY
```
[PREAMBLE D]
Subject: a gold stopwatch, front view, its single hand near the top, no numerals on the face.
```
Negative: `[NEG]`, numerals, digits, brand
256×256 · transparent

#### `MENU_PITCH_03.png` — THE NEWS IS FOUR SECONDS EARLY
```
[PREAMBLE D]
Subject: a folded off-white newspaper with blank grey bars instead of headlines, a small gold stopwatch lying on top of it.
```
Negative: `[NEG]`, readable headlines, letters, masthead, numbers
256×256 · transparent

#### `MENU_PITCH_04.png` — HEAT IS A CHOICE
```
[PREAMBLE D]
Subject: a round brass elevator call button with its downward arrow glowing warm red.
```
Negative: `[NEG]`, numbers, floor display, writing
256×256 · transparent

#### `MENU_TODAY.png` — TODAY'S THREE
```
[PREAMBLE D]
Subject: a small navy clipboard with a gold clip holding an off-white sheet with three empty tick boxes in a column, the first box ticked in gold.
```
Negative: `[NEG]`, writing, lines of text, numbers
256×256 · transparent

---

# PART 4 — THE CHECKLIST

Status for every row: **needed**. Priority: **P1** = sells or shows most
(Robux, the icon, A/B thumbnails, frames, the most-seen Cash items);
**P2** = the rest of the shop and badges; **P3** = optional polish.

### Frames (4)
| # | File | Config id | Where it appears | Pri | Status |
|---|---|---|---|---|---|
| 1 | FRAME_CASH.png | (tier) | over every Cash item + lanyard | P1 | needed |
| 2 | FRAME_PASS.png | (tier) | over every pass + pass suit, baked into `_store` | P1 | needed |
| 3 | FRAME_PRODUCT.png | (tier) | over every product, baked into `_store` | P1 | needed |
| 4 | FRAME_BADGE.png | (tier) | baked into every badge upload | P1 | needed |

### Cash cosmetics (45) — `Config.COSMETICS`, menu SHOP > THE SHOP and MY WARDROBE
| # | File | Config id | Section (slot label) | Pri | Status |
|---|---|---|---|---|---|
| 5 | MONEY_GUN.png | MONEY_GUN | IN YOUR HAND | P1 | needed |
| 6 | CIGAR.png | CIGAR | IN YOUR HAND | P2 | needed |
| 7 | CHAMPAGNE.png | CHAMPAGNE | IN YOUR HAND | P2 | needed |
| 8 | BIG_CHEQUE.png | BIG_CHEQUE | IN YOUR HAND | P2 | needed |
| 9 | BRICK_PHONE.png | BRICK_PHONE | IN YOUR HAND | P2 | needed |
| 10 | SUIT_NAVY.png | SUIT_NAVY | THE SUIT (+ Signing Bonus tile) | P1 | needed |
| 11 | SUIT_CREAM.png | SUIT_CREAM | THE SUIT | P2 | needed |
| 12 | SHADES.png | SHADES | WORN (+ Signing Bonus tile) | P1 | needed |
| 13 | WATCH.png | WATCH | WORN | P2 | needed |
| 14 | SUSPENDERS.png | SUSPENDERS | WORN | P2 | needed |
| 15 | SLICKBACK.png | SLICKBACK | WORN | P2 | needed |
| 16 | NAMEPLATE_GOLD.png | NAMEPLATE_GOLD | THE NAMEPLATE | P2 | needed |
| 17 | NAMEPLATE_BRASS.png | NAMEPLATE_BRASS | THE NAMEPLATE | P2 | needed |
| 18 | FERN.png | FERN | ON YOUR DESK (+ Signing Bonus tile, empty-wardrobe line) | P1 | needed |
| 19 | WATCH_TRAY.png | WATCH_TRAY | ON YOUR DESK | P2 | needed |
| 20 | TROPHY.png | TROPHY | ON YOUR DESK | P2 | needed |
| 21 | GOLD_KEYBOARD.png | GOLD_KEYBOARD | ON YOUR DESK | P2 | needed |
| 22 | DESK_BULL.png | DESK_BULL | ON YOUR DESK | P2 | needed |
| 23 | SECOND_PHONE.png | SECOND_PHONE | ON YOUR DESK | P2 | needed |
| 24 | OWN_HUMIDOR.png | OWN_HUMIDOR | BEHIND YOU | P2 | needed |
| 25 | OWN_ICE_BUCKET.png | OWN_ICE_BUCKET | BEHIND YOU | P2 | needed |
| 26 | AWARD_WALL.png | AWARD_WALL | BEHIND YOU | P2 | needed |
| 27 | MODEL_YACHT.png | MODEL_YACHT | BEHIND YOU | P2 | needed |
| 28 | SUPERCAR.png | SUPERCAR | BESIDE THE DESK | P1 | needed |
| 29 | PUTTING_GREEN.png | PUTTING_GREEN | BESIDE THE DESK | P2 | needed |
| 30 | SAFE.png | SAFE | BESIDE THE DESK | P2 | needed |
| 31 | CONFETTI_CANNON.png | CONFETTI_CANNON | ONCE A DAY | P2 | needed |
| 32 | ENTOURAGE.png | ENTOURAGE | ONCE A DAY | P2 | needed |
| 33 | LOBSTER_LUNCH.png | LOBSTER_LUNCH | ONCE A DAY | P2 | needed |
| 34 | PA_ANNOUNCEMENT.png | PA_ANNOUNCEMENT | ONCE A DAY | P2 | needed |
| 35 | SCREENSHOT.png | SCREENSHOT | ONCE A DAY | P2 | needed |
| 36 | JET_SET.png | JET_SET | ONCE A DAY | P2 | needed |
| 37 | RENTAL.png | RENTAL | ONCE A DAY | P2 | needed |
| 38 | BOXES.png | BOXES | ONCE A DAY | P2 | needed |
| 39 | COURSE.png | COURSE | ONCE A DAY | P2 | needed |
| 40 | FOLLOWERS.png | FOLLOWERS | ONCE A DAY | P2 | needed |
| 41 | PARTY.png | PARTY | ONCE A DAY | P1 | needed |
| 42 | THE_EDIT.png | THE_EDIT | ONCE A DAY | P2 | needed |
| 43 | GLOW_UP.png | GLOW_UP | ONCE A DAY | P1 | needed |
| 44 | THE_BURN.png | THE_BURN | ONCE A DAY | P2 | needed |
| 45 | SNAP.png | SNAP | ONCE A DAY | P2 | needed |
| 46 | MONEY_BELT.png | MONEY_BELT | ONCE A DAY | P2 | needed |
| 47 | THE_PUMP.png | THE_PUMP | ONCE A DAY | P2 | needed |
| 48 | THE_WATCH.png | THE_WATCH | ON YOUR WRIST | P2 | needed |
| 49 | THE_ICE.png | THE_ICE | ROUND YOUR NECK | P2 | needed |

### Pass cosmetics (4) — `Config.PASS_COSMETICS`, MY WARDROBE + THE WARDROBE pass card
| # | File | Config id | Where | Pri | Status |
|---|---|---|---|---|---|
| 50 | SUIT_VELVET.png | SUIT_VELVET | THE SUIT (pass) | P1 | needed |
| 51 | SUIT_LAME.png | SUIT_LAME | THE SUIT (pass) | P1 | needed |
| 52 | SUIT_PYJAMAS.png | SUIT_PYJAMAS | THE SUIT (pass) | P1 | needed |
| 53 | SUIT_VELOUR.png | SUIT_VELOUR | THE SUIT (pass) | P1 | needed |

### Group reward (1) — `Config.GROUP_REWARD.ITEM`
| # | File | Config id | Where | Pri | Status |
|---|---|---|---|---|---|
| 54 | GROUP_LANYARD.png | GROUP_LANYARD | SHOP > JOIN THE GROUP card; ROUND YOUR NECK | P1 | needed |

### Robux (13) — `Config.ROBUX`, SHOP > GAMEPASSES (order: `ROBUX_SHOP_ORDER`) + Creator Dashboard (`_store` export)
| # | File(s) | Config sku | Where | Pri | Status |
|---|---|---|---|---|---|
| 55 | BUNDLE_SIGNING_BONUS(.png, _store.png) | BUNDLE_SIGNING_BONUS | GAMEPASSES card 1; dashboard pass | P1 | needed |
| 56 | PASS_FLOOR_BOSS | PASS_FLOOR_BOSS | GAMEPASSES; dashboard pass | P1 | needed |
| 57 | BUNDLE_EXECUTIVE | BUNDLE_EXECUTIVE | GAMEPASSES (owners of ≤1 pass); dashboard pass | P1 | needed |
| 58 | PASS_WARDROBE | PASS_WARDROBE | GAMEPASSES; dashboard pass | P1 | needed |
| 59 | PASS_GOLD_FLEX | PASS_GOLD_FLEX | GAMEPASSES; dashboard pass | P1 | needed |
| 60 | PASS_CHANT | PASS_CHANT | GAMEPASSES; dashboard pass | P1 | needed |
| 61 | PASS_DESK_MOVES | PASS_DESK_MOVES | GAMEPASSES; dashboard pass | P1 | needed |
| 62 | PASS_LOADOUT | PASS_LOADOUT | GAMEPASSES; LOADOUTS section; dashboard pass | P1 | needed |
| 63 | PROD_BELL | PROD_BELL | GAMEPASSES (products); bell stand prompt; dashboard product | P1 | needed |
| 64 | PROD_SNACK | PROD_SNACK | products; vending machine; dashboard product | P1 | needed |
| 65 | PROD_ROUND | PROD_ROUND | products; floor; dashboard product | P1 | needed |
| 66 | PROD_RAIN | PROD_RAIN | products; floor; dashboard product | P1 | needed |
| 67 | PROD_BAND | PROD_BAND | products; floor; dashboard product | P1 | needed |

### Loadouts (3) — `Config.PASSES.LOADOUT_SLOTS`, MY WARDROBE > LOADOUTS
| # | File | Config id | Where | Pri | Status |
|---|---|---|---|---|---|
| 68 | LOADOUT_1.png | LOADOUT slot 1 | LOADOUTS card 1 | P3 | needed |
| 69 | LOADOUT_2.png | LOADOUT slot 2 | LOADOUTS card 2 | P3 | needed |
| 70 | LOADOUT_3.png | LOADOUT slot 3 | LOADOUTS card 3 | P3 | needed |

### Badges (13) — `Config.BADGES`, Creator Dashboard > Badges (and the experience page badge list)
| # | File | Config key | Name | Pri | Status |
|---|---|---|---|---|---|
| 71 | BADGE_WELCOME.png | WELCOME | First Day of Work | P2 | needed |
| 72 | BADGE_FIRST_DAY.png | FIRST_DAY | Made Quota | P2 | needed |
| 73 | BADGE_SEVEN_QUOTAS.png | SEVEN_QUOTAS | A Full Week | P2 | needed |
| 74 | BADGE_LIQUIDATED.png | LIQUIDATED | Margin of Error | P2 | needed |
| 75 | BADGE_ARRESTED.png | ARRESTED | Assisting With Enquiries | P2 | needed |
| 76 | BADGE_LEAVING_DO.png | LEAVING_DO | The Leaving Do | P2 | needed |
| 77 | BADGE_HUNDRED_X.png | HUNDRED_X | Times One Hundred | P2 | needed |
| 78 | BADGE_GG_EZ.png | GG_EZ | Somebody Said It | P2 | needed |
| 79 | BADGE_MET_VERA.png | MET_VERA | It's Me | P2 | needed |
| 80 | BADGE_BOSS_DEFEATED.png | BOSS_DEFEATED | Margin Call Defeated | P2 | needed |
| 81 | BADGE_BULL_RUB.png | BULL_RUB | For Luck | P2 | needed |
| 82 | BADGE_STREAK_7.png | STREAK_7 | Seven Mornings (+ menu LOGIN STREAK) | P2 | needed |
| 83 | BADGE_RANK_VP.png | RANK_VP | Vice President | P2 | needed |

### Career ranks (7) — `Config.CAREER_RANKS`, menu PLAY > CAREER card; worn nameplate
| # | File | Config id | Name | Pri | Status |
|---|---|---|---|---|---|
| 84 | RANK_INTERN.png | INTERN | Intern | P2 | needed |
| 85 | RANK_ANALYST.png | ANALYST | Analyst | P2 | needed |
| 86 | RANK_ASSOCIATE.png | ASSOCIATE | Associate | P2 | needed |
| 87 | RANK_VP.png | VP | Vice President | P2 | needed |
| 88 | RANK_DIRECTOR.png | DIRECTOR | Director | P2 | needed |
| 89 | RANK_MD.png | MD | Managing Director | P2 | needed |
| 90 | RANK_PARTNER.png | PARTNER | Partner | P2 | needed |

### Store page (7) — Creator Dashboard > Configure > Basic Info / Thumbnails
| # | File | Concept (STORE_PAGE §5) | Overlay text | Pri | Status |
|---|---|---|---|---|---|
| 91 | GAME_ICON.png | the bull's head | none | P1 | needed |
| 92 | THUMB_A_ELEVATOR.png | A · THE ELEVATOR | HE'S HERE FOR YOU | P1 | needed |
| 93 | THUMB_B_ONE_BANK.png | B · TWO FACES, ONE NUMBER | ONE BANK ACCOUNT | P1 | needed |
| 94 | THUMB_C_CARRIED_OUT.png | C · CARRIED OUT | ONE x100 TRADE | P2 | needed |
| 95 | THUMB_D_SNEEZE.png | D · THE SNEEZE | BLESS YOU | P2 | needed |
| 96 | THUMB_E_MONEY_GUN.png | E · THE MONEY GUN | none / GET RICH | P2 | needed |
| 97 | THUMB_F_CELL.png | F · THE CELL | DAY 3 | P2 | needed |

### Menu (6) — `src/client/UI/Menu.luau`
| # | File | Config / UI hook | Where | Pri | Status |
|---|---|---|---|---|---|
| 98 | MENU_SHOP_BANNER.png | SHOP > THE SHOP header | behind the header strip | P2 | needed |
| 99 | MENU_PITCH_01.png | PLAY pitch 01 | beside ONE BANK ACCOUNT | P3 | needed |
| 100 | MENU_PITCH_02.png | PLAY pitch 02 | beside FIVE MINUTES A DAY | P3 | needed |
| 101 | MENU_PITCH_03.png | PLAY pitch 03 | beside THE NEWS IS FOUR SECONDS EARLY | P3 | needed |
| 102 | MENU_PITCH_04.png | PLAY pitch 04 | beside HEAT IS A CHOICE | P3 | needed |
| 103 | MENU_TODAY.png | `Config.RETENTION` | TODAY'S THREE header | P3 | needed |

**Total: 103 images** (4 frames, 45 Cash, 4 pass suits, 1 lanyard, 13 Robux,
3 loadouts, 13 badges, 7 ranks, 1 icon, 6 thumbnails, 6 menu). The 13 Robux
rows each get a second export (`_store.png`) from the same render.

### Not covered, on purpose
- **The desk shop** (`Config.SHOP_ITEMS`: Insider Tip, Pump & Dump Kit,
  Spoofing Bot, Boiler Room Line, Offshore Account, Regulator Bribe, and the
  six "clean" upgrades). It is the in-run Bank shop in `DeskShop.luau`, not
  the menu shop. Same style applies if it gets art later; ask and the prompts
  follow the same pattern.
- **Bundle and Executive Package content tiles**: they reuse the item art.
- **The banknote** (`Textures.luau`): already drawn.

## How to drop them in (same as the old brief, still true)

1. Save as `assets/icons/<ID>.png` (folders above).
2. Upload through **View → Asset Manager → Images** with the place open, so
   the group owns them. Collect the ids.
3. Add a map keyed by item id, same shape as `src/shared/Textures.luau`.
4. `ShopKit.placeholderArt` grows one branch: if the id has an image, make an
   `ImageLabel` (plus the tier frame ImageLabel); otherwise draw the glyph.
   Partial sets work.
5. **Verify every id loads in a playtest** (`PreloadAsync`, check
   `AssetFetchStatus.Success`). A dead id renders as nothing.
