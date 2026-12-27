# ICON BRIEF — 38 shop icons

> **SUPERSEDED 2026-10-06 by `docs/IMAGE_STYLE_GUIDE.md`** (one style for all
> 103 images, a prompt per image, the checklist). Kept for history only; do
> not generate from this file.

**For Andrew to generate.** Every item in both shops currently draws a
**procedural placeholder** (`ShopKit.placeholderArt`), so the shop is complete
and usable as it stands — nothing here is blocking. This is the list to work
through when you want the real thing, with a prompt per icon you can paste
straight into an image generator.

> *"If you want icons, honestly, just put placeholders right now. But make the
> placeholders look thought out at least. And then if you want any icons, make
> a separate file of what icons you want with a sample description on how I
> should prompt it."*

---

## 0. What the placeholders do now, so you can judge what to replace

Not grey boxes. Each slot has a **glyph family** drawn from a few rectangles
and circles, and a hash of the item id picks the variant — rotation, offset,
and one of three gold tints. So all six desk items read as desk items, no two
are identical, and the item's first two letters sit in the corner at 45%
opacity so a placeholder still identifies itself in a grid of thirty.

| slot | the placeholder glyph |
|---|---|
| `tool` | a raked shaft with a grip |
| `outfit` | two angled lapels and a collar |
| `accessory` | a ring |
| `flair` | a plate with two engraved lines |
| `desk` | an object standing on a surface |
| `shelf` | two shelves with something on the upper one |
| `floor` | a low wide object under a display case |
| `stunt` | a five-armed burst |
| pass / product | a stack of three |

**They are 44% of the shop page's instance count** (577 of 1,314). Every real
icon that lands replaces ~14 Frames with one `ImageLabel`, so this list is a
performance win as well as an art one.

---

## 1. The house prompt — paste this in front of every item prompt

Generators drift badly across a 38-image set unless the style is restated every
time. This block is the style; the per-item line is the subject.

```
A single game UI icon. Centred subject on a transparent background, no scene,
no ground plane, no text, no border, no logo, no watermark.

Style: flat vector illustration with soft interior shading. Bold simplified
shapes, thick confident silhouette, readable at 72 pixels.

Palette, strictly: deep navy (#0A1222, #101C32) for shadow and dark mass,
warm gold (#F5B301, #A87A04) for metal and highlights, off-white (#F2EFE4) for
paper and light surfaces, one muted green (#2E7D32) ONLY if the subject is
money. No other hues. No neon, no gradient backgrounds, no rainbow.

Mood: 1980s Wall Street excess, played completely straight. Expensive and
slightly absurd. Not cartoonish, not cute, no outlines drawn in black, no
Roblox studs, no blocky voxel look.

Square composition, subject filling about 80% of the frame.
```

**Aspect / size:** square, 512×512, transparent PNG.
**File name:** `<ITEM_ID>.png`, in `assets/icons/`.

### If a generator will not hold the palette
Two things fix it more reliably than more adjectives: put the hex values in the
prompt **twice** (once as a list, once next to the subject — "a gold #F5B301
pocket watch"), and add `--no background, --no text` style negatives if the
tool supports them. Failing that, generate it loose and recolour — these are
flat two-tone shapes and a recolour is thirty seconds each.

---

## 2. CASH TIER — 30 icons

Ordered by slot, matching the shop's own section order.

### `tool` — what is in your hand

| id | item | prompt subject line |
|---|---|---|
| `MONEY_GUN` | FLEX Money Gun | *a chunky gold-plated toy pistol with a wide banknote hopper on top, a few green notes escaping the muzzle, three-quarter view* |
| `CIGAR` | Celebration Cigar | *a single lit cigar with a gold paper band, a glowing orange ember at the tip and one curl of smoke, angled* |
| `CHAMPAGNE` | Champagne Bottle | *a dark champagne bottle with a gold foil neck and a gold label, cork out, one small spray of bubbles* |
| `BIG_CHEQUE` | The Oversized Cheque | *an absurdly oversized novelty bank cheque, off-white paper with a gold border and illegible ruled lines, held at a slight angle* |
| `BRICK_PHONE` | The Brick Phone | *a 1980s brick mobile phone, matte navy body, gold keypad, long stubby aerial extended, three-quarter view* |

### `outfit` — the suit

| id | item | prompt subject line |
|---|---|---|
| `SUIT_NAVY` | Navy Pinstripe | *a navy pinstripe suit jacket on an invisible torso, gold pinstripes, wide lapels, white pocket square, front view* |
| `SUIT_CREAM` | Cream Double-Breasted | *a cream double-breasted suit jacket on an invisible torso, gold buttons in two rows, wide peak lapels, front view* |

### `accessory` — worn

| id | item | prompt subject line |
|---|---|---|
| `SHADES` | Gold Aviators | *gold-framed aviator sunglasses, dark navy lenses, front view, slight perspective* |
| `WATCH` | Obnoxious Watch | *an enormous gold wristwatch with a chunky link bracelet and an off-white dial, far too large, three-quarter view* |
| `SUSPENDERS` | The Suspenders | *a pair of bright red clip-on braces laid in a shallow V, gold metal clips, seen flat* |
| `SLICKBACK` | The Slickback | *a wet-look slicked-back hairstyle as a floating hairpiece, dark navy with gold sheen highlights, no face, three-quarter view* |

### `flair` — the nameplate

| id | item | prompt subject line |
|---|---|---|
| `NAMEPLATE_GOLD` | Gold Nameplate | *a polished gold desk nameplate on a wedge base, blank engraved surface, no readable text, three-quarter view* |
| `NAMEPLATE_BRASS` | The Brass Nameplate | *a dull brass desk nameplate on a wedge base, visibly cheaper than gold, blank engraved surface, no readable text, three-quarter view* |

### `desk` — the centrepiece on your desk

| id | item | prompt subject line |
|---|---|---|
| `FERN` | The Fern | *a small potted fern in a plain terracotta pot, visibly dying, three drooping brown-tipped fronds, front view* |
| `SECOND_PHONE` | The Second Phone | *a navy 1980s desk telephone with a coiled cord and a gold dial, handset resting in the cradle, three-quarter view* |
| `GOLD_KEYBOARD` | The Gold Keyboard | *a solid gold-plated computer keyboard, blank keys with no letters, shallow three-quarter view from above* |
| `DESK_BULL` | The Desk Bull | *a small gold charging-bull statuette on a navy marble base, head lowered, horns forward, three-quarter view* |
| `TROPHY` | The Trophy | *a gold two-handled trophy cup on a navy plinth, blank engraving plate with no readable text, front view* |
| `WATCH_TRAY` | The Watch Tray | *a shallow navy velvet tray holding six identical gold wristwatches in two rows, seen from above at an angle* |

### `shelf` — behind you, at head height

| id | item | prompt subject line |
|---|---|---|
| `OWN_ICE_BUCKET` | The Ice Bucket | *a gold champagne ice bucket on a small stand, ice cubes and one dark bottle neck protruding, beads of condensation, three-quarter view* |
| `OWN_HUMIDOR` | Your Own Humidor | *an open dark wood cigar humidor lined in gold, a neat row of cigars inside, lid raised, three-quarter view* |
| `MODEL_YACHT` | The Model Yacht | *a small display model of a sleek white motor yacht on a gold cradle stand, navy hull stripe, side view* |
| `AWARD_WALL` | The Award Wall | *a tight cluster of eleven small framed certificates in gold frames, overlapping, off-white blank paper with no readable text, front view* |

### `floor` — standing beside your desk

| id | item | prompt subject line |
|---|---|---|
| `PUTTING_GREEN` | The Putting Green | *a short strip of green putting felt with a gold cup and a small flag, one white golf ball beside it, three-quarter view* |
| `SAFE` | The Floor Safe | *a chest-height navy steel floor safe with a gold combination dial and gold hinges, heavy door standing slightly ajar, interior dark and empty, three-quarter view* |
| `SUPERCAR` | The Supercar | *a tiny gold sports car, comically small, sitting on a navy plinth inside a clear glass display case with a gold frame, three-quarter view* |

`GOLD_KEYBOARD`: a full keyboard's keys turn to mush at 72px. If it does, ask
for *"six oversized blank gold keys"* instead of a whole keyboard.

`SUPERCAR` is the one to get right. **The joke is the scale**, so the case and
plinth have to read as a museum display while the car reads as a toy. If the
generator makes a normal car in a big case, ask for *"a display case far too
large for the tiny car inside it"*.

### `stunt` — one a day

| id | item | prompt subject line |
|---|---|---|
| `CONFETTI_CANNON` | The Confetti Cannon | *a handheld gold party cannon firing a burst of gold and off-white confetti diagonally upward, side view* |
| `LOBSTER_LUNCH` | The Lobster Lunch | *a whole cooked lobster on an off-white plate under a raised gold cloche, the cloche floating just above, three-quarter view* |
| `PA_ANNOUNCEMENT` | The PA Announcement | *a gold ceiling-mounted public-address horn speaker on a short bracket, three curved sound lines coming from it, side view* |
| `ENTOURAGE` | The Entourage | *three identical navy-suited men standing in a tight row, shown as flat silhouettes with gold tie details, no faces, front view* |

`ENTOURAGE`: **no faces.** Faces at 72px become mush and the joke is that they
are interchangeable.

---

## 3. ROBUX TIER — 8 icons

These sell the game, so they carry more of the load than a desk fern. Worth
generating several of each and picking.

| sku | item | prompt subject line |
|---|---|---|
| `PASS_FLOOR_BOSS` | The Floor Boss | *a gold executive desk chair seen from the front, tall back, wide arms, standing on a small navy dais, one gold nameplate on the floor beside it* |
| `PASS_WARDROBE` | The Wardrobe | *four suit jackets on a gold clothes rail, seen from the front, each a different loud pattern in navy gold and cream, no faces* |
| `PASS_GOLD_FLEX` | Gold Flex Kit | *a fully gold-plated toy money pistol with gold banknotes fanning out of the muzzle, three-quarter view, brighter and glossier than the standard one* |
| `PASS_CHANT` | The Chant | *a navy-suited figure shown as a flat silhouette with one fist against the chest, three gold motion arcs radiating outward, no face, front view* |
| `PASS_LOADOUT` | Extra Loadout Slots | *three gold-framed empty equipment slots arranged in a row, each an outlined rounded square with a faint navy interior, front view* |
| `BUNDLE_SIGNING_BONUS` | The Signing Bonus | *a gold gift box with the lid lifting off, a navy suit lapel, gold sunglasses and a small green plant emerging from inside, three-quarter view* |
| `PROD_SNACK` | A Snack From The Machine | *a single foil crisp packet in navy and gold with a blank label and no readable text, standing upright, front view* |
| `PROD_ROUND` | A Round For The Floor | *four champagne flutes raised together in a tight cluster, gold liquid, a few bubbles, seen from slightly below* |

---

## 4. Bonus — the two that are not icons

Both are **texture tiles**, not icons, and both would replace Frame-built
approximations in `ShopKit` — which is where the remaining 24% of the page's
instance count lives.

| what | prompt | why |
|---|---|---|
| **halftone tile** | *a seamless tiling halftone dot pattern, small evenly spaced round dots, warm gold on transparent, dots about 6 pixels across with 18 pixels between centres, no gradient, no variation* | Replaces up to 24 Frames per section header with one tiled `ImageLabel`. Must tile seamlessly — say so twice. |
| **engraving hatch tile** | *a seamless tiling diagonal hatch pattern of thin parallel gold lines at 38 degrees on transparent, lines 3 pixels thick with 22 pixels between them, banknote engraving style, no variation* | Same for the "dashing lines". |

If either comes back non-tiling, the Frame version stays — it works, it is just
heavier. Not worth chasing.

---

## 5. How to drop them in

1. Save as `assets/icons/<ID>.png`, 512×512, transparent.
2. Upload as Decals and collect the ids.
3. Add them to a map keyed by item id, same shape as `src/shared/Textures.luau`
   (which already does exactly this for the currency art, including the
   uploaded-id table and the "verify it loads before committing it" rule).
4. `ShopKit.placeholderArt` grows one branch: if the id has an image, make an
   `ImageLabel`; otherwise draw the glyph. **Partial sets work** — the shop can
   run half real and half placeholder without looking broken, because the
   placeholder is a designed shape rather than a missing-asset box.

**Verify every id loads before committing it** — `PreloadAsync`, then check it
actually resolved. A dead image id renders as nothing, and nothing reads as
"not implemented yet" rather than as a bug. This has already bitten this
project with audio.
