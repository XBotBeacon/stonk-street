# BrokeStreet — Asset Manifest

Every prop in the game is **modelled in Blender**, not assembled from Roblox parts.
Roblox's own mesh generation (Cube 3D / `generate_mesh`) was tested and **fails
server-side** (`Failed to fetch image for model generation`), so Blender is the only
pipeline. It is also the better one — exact geometry, real bevels, full control.

---

## Pipeline

```
assets/blender/lib/bs.py        shared helpers: palette, primitives, bevel, taper,
                                join, export_fbx, render_preview, build()
assets/blender/props/<name>.py  one script per asset
assets/export/<Name>.fbx        FBX for Studio's 3D Importer
assets/preview/<Name>.png       render used for self-review
```

**Build one asset:**
```bash
"/c/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --python assets/blender/props/crt_monitor.py
```

**The self-review loop — this is the part that matters.** After every build, open
`assets/preview/<Name>.png` and actually look at it. Check: does the silhouette read
as the real object? Are parts floating, intersecting, or z-fighting? Are proportions
right? Fix and rebuild until it passes. Never hand over an asset you have not looked at.

---

## Non-negotiable rules

1. **Bevel everything.** `bs.build()` applies it. An unbevelled edge is what makes a
   prop look like a Roblox part. This single thing accounts for most of the quality gap.
2. **One object per flat colour.** Roblox imports each as its own MeshPart; colours are
   set by name in Luau. No textures, no UVs.
3. **Prefix every object with the asset name** — `CRT_Case`, `FAN_Cage`, `VM_Glass`.
   The Luau placement script matches on these.
4. **1 Blender unit = 1 Roblox stud.** Front faces `-Y`, `Z` is up, origin sits where
   the object rests (desk surface / floor).
5. **Use the `bs.PALETTE` keys.** Do not invent colours — the office has to read as
   one set.
6. **Keep it low-poly and flat-shaded.** Target under ~1500 faces per prop. Detail
   comes from *silhouette and bevels*, not polygon count.
7. **Screens, panels and anything that needs a live UI must be its own flat MeshPart**
   so Roblox can hang a SurfaceGui on a clean planar face.
8. **No Neon.** Only actual ceiling light panels are Neon in this game.

---

## Import into Roblox

Blender FBX → **Studio → Home → Import 3D**. One FBX can carry many objects and
imports as a single Model of MeshParts, so a whole batch is one manual step.
Object prefixes let a Luau script then split, colour and place them.

---

## Asset list

Status: ✅ done · 🟡 in progress · ⬜ not started

### Batch 1 — desk props (highest visibility, seen every round)
| Asset | Object prefix | Notes |
|---|---|---|
| ✅ CRT Monitor | `CRT_` | Flat top + tapered hump. `CRT_Screen` is a separate flat MeshPart for the SurfaceGui. |
| ✅ Keyboard | `KBD_` | Beige, chunky retro. Individual key blocks joined into one mesh; slight wedge profile; coiled cable stub. |
| ✅ Mouse | `MSE_` | Two-button retro puck, cable stub, subtle palm curve. |
| ✅ Desk Fan | `FAN_` | Round cage with visible blades inside, tilt head, weighted base, dial. Cage as a ring of thin spokes, not a transparent cylinder. |
| ✅ Desk Phone | `PHN_` | **Essential prop.** Corded office phone: handset in cradle, keypad, coiled cord, hold buttons. |
| ✅ Calculator | `CLC_` | Chunky desk calculator, angled body, keypad grid, small LCD strip. |

### Batch 2 — furniture
| Asset | Object prefix | Notes |
|---|---|---|
| ✅ Office Chair | `CHR_` | Teal. Padded seat + back with a visible seam, armrests, gas post, 5-star base with castors. User already likes the parts version — keep that silhouette, add real detail. |
| ✅ Desk | `DSK_` | Cream top with a rounded front lip, metal legs, modesty panel, cable grommet. |
| ✅ Filing Cabinet | `CAB_` | 3-drawer, recessed pulls, label holders, kick plate. |
| ✅ Trash Can | `TRC_` | Mesh-pattern or plain tapered bin, slight rim. |

### Batch 3 — set pieces
| Asset | Object prefix | Notes |
|---|---|---|
| ✅ Vending Machine | `VM_` | Frame 11. Glass front, spiral coils, product rows, keypad panel, red coin button, delivery flap, branding header. `VM_Glass` separate. |
| ✅ Cash Counter | `CSH_` | Frame 12. **Hardest prop.** Boxy counting machine, hopper with a fanned bill stack, keypad, small display, output tray. `CSH_Display` separate for a live count. |
| ✅ Elevator | `ELV_` | Frame 03. Two doors with a centre seam, brushed frame, call button panel, and `ELV_Indicator` as a flat MeshPart for the floor number. |
| ✅ Bathroom Set | `BTH_` | Toilet, cistern, sink, mirror, stall partition + door. The bathroom is currently an empty box. |

### Batch 4 — dressing
| Asset | Object prefix | Notes |
|---|---|---|
| ✅ Potted Plant | `PLT_` | Current parts version looks bad. Layered leaf fronds, tapered pot with a rim, soil. |
| ✅ Framed Certificate | `FCT_` / `FCTS_` | Frame 01. Mitred frame, mat board, inset print, one with a gold seal. Current version looks bad. |
| ✅ Wall Clock | `CLK_` | Frame 10. Round bezel, face, hands. |
| ✅ Notice Board | `NTB_` | Frame 10. Cork board, frame, sticky notes, pinned sheets. |
| ✅ Water Cooler | `WTR_` | Bottle, tap, drip tray. |

### Later (explicitly deferred by Andrew)
Watch display box · trophies · FLEX money gun (done in Batch 8: a Blender mesh Tool) · basketball hoop
refinement · skyline backdrop art

---

## The monitor screen — how the live terminal works

Andrew asked whether the screen should be a live UI or just an image.

**Live, not an image.** `CRT_Screen` is a separate flat MeshPart, so:

- A **SurfaceGui** on its front face renders a *compact* terminal — chart plus two or
  three price rows — that updates in real time. That is what lets you glance at the
  market while walking around, and see a teammate's screen from across the floor.
- Pressing **E** opens the *same UI module* as a fullscreen **ScreenGui** with the
  full frame-05 layout.

One module, two render targets — not two separate things to maintain. An image can't
show live prices, and live prices are the whole game.

---

## Review log

**Preview fidelity fix (important).** Blender defaults to the **AgX** view transform,
which desaturates and lifts darks — `dark` legs rendered as pale grey and `beige` read
as white, so previews could not be trusted for colour. `bs.py` now forces
`view_transform = "Standard"`, and world ambient was cut to 0.30 strength. Any preview
rendered before this fix is unreliable; rebuild before judging colour.
(The light energy scaling with `radius^2` is *correct* — lights sit at distances
proportional to radius and irradiance falls off with distance squared.)

**Palette additions:** `cork`, `terracotta`, `wood`, `navy`.
The notice board's cork panel and the plant pot were both recoloured — cork was
rendering near-white beside the white sheets, and the pot was bright red rather than
the terracotta in frame 06.

**Vending machine coils — FIXED.** The snacks looked like crumpled blobs. The packets
were fine; the fault was the coils: `steps_per_turn=8` made each revolution render as a
visible octagon, and `prof=3` gave the wire a *triangular* cross-section. Now 12 steps
per turn with a 4-sided wire at 0.055 radius, and packets bumped to 0.68x0.24x1.06 so
they read as the subject. 2364 faces, back under budget.

**Accepted rule deviations** (both are good calls, documented in their scripts):
- Keycaps (keyboard, phone, calculator) and the fan's grille wire carry no bevel
  modifier. Keycaps are tapered frustums — the taper *is* the chamfer and catches light
  the same way at 6 faces per key instead of ~26. Bevelling 87 keycaps would have put
  the keyboard past 2300 faces.
- The plant's three leaf MeshParts skip bevelling: they are 0.03-thick blades where an
  edge bevel is invisible but multiplies face count sevenfold (3208 -> 453).

**Contact sheet:** `assets/preview/_CONTACT_SHEET.png`, regenerate with
`python assets/contact_sheet.py`. Use it to review the whole set at once.

---

## Import pipeline — what actually happens in Studio

The FBX imports **correctly oriented and correctly scaled**. Two traps cost real time:

**1. `PrimaryPart` hijacks `WorldPivot`.** The imported MeshParts each carry a baked
-90 deg X rotation (the FBX axis conversion lives in the part CFrames, not in the
geometry). `Model.WorldPivot` is *slaved to `PrimaryPart`* when one is set, so
`PivotTo()` snapped every model to that part's rotation and laid the props on their
backs. **Fix: leave `PrimaryPart` nil** and set `WorldPivot` explicitly to the
bottom-centre. `PivotTo()` is then a pure move.

**2. Do not diagnose orientation from a screenshot of overlapping props.** An earlier
"everything is lying down" read was actually new props spawned on top of the old
part-built placeholders at the same coordinates. Measure a world-axis AABB in Luau
first; only then look. Clear placeholders *before* placing.

### Colour
`src/shared/PropColors.luau` is generated from `assets/colormap/*.json`, which
`bs.build()` emits by reading each mesh's actual material RGB. 216/216 objects
coloured, 0 missed. Regenerate after any rebuild — never hand-edit it.

### Where things live in the place
- `ServerStorage.PropLibrary` — 19 clean, anchored, coloured templates to clone
- `ServerStorage.ImportBackup` — the raw 216-part import, kept as a backup
- `Workspace.BrokeStreet_Map.Furnishings` — the placed office

### In-place rescales (applied to the templates)
`CRT_Monitor` x0.78, `KBD_Keyboard` x0.88, `PHN_DeskPhone` x0.85, `FAN_DeskFan` x0.85.
The monitor was 1.44x the desk height; reference frame 14 has it ~1.0x.

---

## Batch 5 — systems, flex, crime and arrest (15 assets)

| Asset | Prefix | Height vs 6.60 player | Notes |
|---|---|---|---|
| ✅ Quota Board | `QTA_` | 103% | The co-op focal point. `QTA_Screen` flat for the SurfaceGui. |
| ✅ Wall TV | `TV_` | 89% | `TV_Screen` flat. Bezel is the panel slab's border, so no mitre seams. |
| ✅ Ticker Strip | `TKR_` | 20% | 20 studs wide. `TKR_Face` flat, nothing modelled on top of it. |
| ✅ Shredder | `SHR_` | 49% | Real boolean feed slot. `SHR_Bin` is glass-keyed → auto-transparent. |
| ✅ Safe | `SAF_` | 68% | `SAF_Door` separate for animation. Door furniture must weld to the DOOR, not the body. |
| ✅ Printer / Fax | `PRN_` | 37% | Desk-mounted. `PRN_Display` flat. |
| ✅ Bull Statue | `BUL_` | 75% | Lobby centrepiece, **bronze**. 10 iterations — the side silhouette earned them. |
| ✅ Trophy Shelf | `TRP_` | 45% | Cup, mini bull, gold phone, framed note (`TRP_NoteFace` flat for a decal). |
| ✅ Watch Box | `WCH_` | 25% closed / 51% open | Lid modelled open. `WCH_Glass` auto-transparent. |
| ✅ Shady Stall | `SHD_` | 114% | Kiosk, not a table — shutter, awning, pendant lamp. `SHD_Sign` flat. |
| ✅ Cash Stack | `CSK_` | single 1% → brick 12% | Four variants. Green faces are flat decal targets. |
| ✅ Briefcase | `BRF_` | 16% closed / 45% open | Lid open, three full-size bundles. |
| ✅ Jail Cell | `JAI_` | bars 145% | Bars deliberately fat so they don't read as wire. |
| ✅ Mugshot Board | `MUG_` | chart 117% | Chart marked in real feet — a player's head lands on the 6ft rule. |
| ✅ Basketball Hoop | `BBH_` | rim at 124% | Replaces the bad part-built one. Net is a real diamond mesh. |

### Palette changes made during this batch
- **`gold` was a saturated lemon** (245,179,1) that read as yellow plastic on any
  large surface. Softened to a true metallic gold (212,175,55).
- Added **`bronze`** — the bull is a bronze statue, not a gold one.
- Added **`orange`** — the hoop rim and ball had to use `red` and `terracotta`
  because there was no orange; on a real hoop those are near-identical hues.
- Added **`money_green`** — `green` is a lime that reads as felt, not banknote.
  Cash stack, briefcase and cash counter moved over.
- Added **`brass`** for small fittings, since softened gold is too pale for them.

### Build-time guard added
`bs.build()` now prints **`NEGSCALE`** for any object with a negative
`matrix_world.determinant()`. A negative scale flips winding, so the mesh renders
inside-out in Roblox — but Eevee has backface culling off, so the *preview looks
fine* and the bug ships silently. This was caught on the quota board's frame and
bezel (built with `FRONT - BACK` instead of `BACK - FRONT`). All 34 props audited: clean.

### Face-count convention (was ambiguous)
The number `bs.build()` prints is **pre-modifier**. Real exported geometry is
higher once bevels bake — the full 34-prop set is 71,555 faces across 422
MeshParts. Budgets in this file refer to the pre-modifier number.

### Streaming
`Workspace.StreamingEnabled` is now **false**. One 110x96 room with 4 players gains
nothing from streaming, and it actively broke startup scans — `TerminalUI` found
zero screens because the desks had not streamed in when it first looked.

### Export folders

| Folder | Contents | Use when |
|---|---|---|
| `assets/export/` | All 34 individual prop FBXs | Re-importing one prop after an edit |
| `assets/export/_BrokeStreet_AllProps.fbx` | All 34 props, 422 MeshParts, 3.73 MB | A clean slate — but delete existing prop Models first or you get duplicates |
| **`assets/export/NewProps/`** | **The 15 Batch-5 props + `_BrokeStreet_NewProps.fbx` (206 MeshParts, 2.02 MB)** | **Adding Batch 5 to a place that already has Batch 1-4. No duplicates.** |

Build a named subset yourself:
```
blender -b --python assets/blender/bundle.py -- SetName ASSET_A ASSET_B ...
```
It writes `assets/export/<SetName>/_BrokeStreet_<SetName>.fbx`.

### Batch 5 placement (done)

Quota board on the **east wall** — the only run long enough for 14.2 studs, and it
faces the whole trading floor. Wall clock moved to z=-4 to make room.
Bull statue centres the open floor. Shady stall sits on a **red carpet** (frame 15).
Basketball hoop replaces the part-built one. Printer got its own desk.
Filing cabinets moved into the bank room — the west wall was full.

**Jail is a separate space** at `Workspace.BrokeStreet_Jail`, sited at (220, 0):
a 34x28 concrete room with harsher bare-bulb lighting, the cell, the mugshot setup,
and a disabled `JailSpawn` for teleporting an arrested player in.

### Gotcha: require() caches ModuleScripts
Applying colours returned **0 coloured / 206 missed** even though the synced
`PropColors` source was correct. `require()` caches by ModuleScript identity, and
this session had already required the older 216-entry version. Cloning the module
(new identity) forces re-evaluation. Do that whenever a synced module is updated
mid-session.

---

## Batch 6 — THE EVENTS (17 assets)

Built for the event slate in `docs/notes/HANDOFF_EVENTS.md`. Source scripts:
`pen.py`, `goldfish.py`, `sunglasses.py`, `flamingo.py`, `pool_party.py`
(five assets), `chimp.py`, `marching_band.py` (five assets), `fbi_boat.py`,
`cash_tape.py`.

**Import set:** `assets/export/EventProps/_BrokeStreet_EventProps.fbx`
— 17 props, 98 MeshParts, 1.50 MB. One 3D Import, no duplicates against
Batches 1–5.

**Contact sheet:** `assets/preview/_EVENT_PROPS.png`, regenerate with
`python assets/event_sheet.py`.

| Asset | Prefix | Event | Size | Origin |
|---|---|---|---|---|
| ✅ Pen | `PEN_` | 6.6 SELL ME THIS PEN | 1.05 long | desk surface |
| ✅ Goldfish bowl | `FSH_` | 6.9 THE GOLDFISH | 1.28 across | desk surface |
| ✅ Sunglasses | `SUN_` | 6.8 THE POOL PARTY | 1.44 lens span | bridge centre |
| ✅ Flamingo | `FLM_` | 6.8 THE POOL PARTY | 5.3 long, 3.9 tall | floor |
| ✅ Ring float | `RNG_` | 6.8 | 3.9 across | floor |
| ✅ Beach ball | `BAL_` | 6.8 | 2.1 across | floor |
| ✅ Parasol | `UMB_` | 6.8 | 7.1 tall, 6.3 canopy | floor |
| ✅ Lounger | `LNG_` | 6.8 | 6.0 long | floor |
| ✅ Cooler | `COO_` | 6.8 | 2.6 wide, lid open | floor |
| ✅ Chimp | `CHM_` | 6.4 THE CHIMP | 3.96 tall | floor |
| ✅ Sousaphone | `SOU_` | 6.7 THE MARCHING BAND | 2.1 bell | left shoulder |
| ✅ Snare drum | `SNR_` | 6.7 | 1.24 across | drum centre |
| ✅ Trumpet | `TPT_` | 6.7 | 2.5 long | mouthpiece |
| ✅ Cymbals | `CYM_` | 6.7 | 1.44 across | between the plates |
| ✅ Shako | `SHK_` | 6.7 | 2.1 with plume | brim / top of head |
| ✅ FBI boat | `BOT_` | 6.12 THE FBI BOAT | 16.4 long | **waterline** |
| ✅ Cash tape | `WIR_` | 6.1 THE WIRE | 2.7 wide panel | torso centre |

### Origins are NOT all on the floor in this batch
Batches 1–5 were furniture, so "origin where the object rests" always meant the
floor. Half of Batch 6 is **worn or held**, and for those the origin is the
attachment point — the mouthpiece, the bridge of the glasses, the centre of a
torso. The table above is the reference; each script's docstring repeats it with
the exact weld line. Getting this wrong is the difference between a trumpeter
and a man walking beside a floating trumpet.

`BOT_FBIBoat`'s origin is the **waterline**, not the keel: the keel sits 1.75
below y=0 on purpose so the boat drops onto a water plane with no offset maths.

### Palette additions
`pink`, `pink_dark` (inflatables), `sky` (pool water, beach-ball panel, light
bar), `water` (deep water), `fur`, `fur_dark` (the chimp), `black` (a true matte
black — `darker` is a navy-black and reads blue on tyres and lenses).

### New shared helpers in `bs.py`
- **`tube(name, pts, radii, color)`** — sweeps a circular profile along a path
  with a per-point radius. The organic workhorse: the flamingo neck, the chimp's
  limbs, brass tubing. Uses **parallel transport** for the profile frame; a
  fixed up-vector flips when the path passes through vertical — which the
  flamingo neck and the chimp's arms both do — and the tube turns inside-out.
- **`arc(p0, p1, bulge, steps)`** — a quadratic bend, for feeding `tube`.
- **`blob(name, size, loc, color, r)`** — a rounded mass (a heavily bevelled
  cube). Bodies, skulls, shoulders. More controllable than a squashed sphere.
- **`render_preview(..., pad=)`** and `build(..., pad=)` — pulls the preview
  camera back. The default 3.0×radius framing assumes a roughly cubic prop; a
  long thin one (pen, boat, parasol) had half of itself outside the frame.

### `PropColors.luau` now has a generator
`ASSETS.md` always said that file was generated and must never be hand-edited,
but the generator was never committed — so the next person adding props had the
choice of hand-editing 400 lines or guessing. It is now
**`python assets/propcolors.py`**. Run it after any rebuild. 520 objects,
10 glassy, 1 translucent.

It also adds `PropColors.Translucent`: parts that are not glass-coloured but
still have to be seen through. The rule is any name ending `_Water`, and it
exists because an opaque water disc on the fishbowl hid the fish, which is the
entire point of that prop.

### How to import a batch — the whole procedure

1. **Delete the old copies first.** Re-importing on top of an existing set
   gives you two of everything at the same coordinates, and the second one is
   invisible until you move the first. For the event props that means deleting
   `Workspace._BrokeStreet_EventProps` and any `ServerStorage.PropLibrary`
   entries for the same props. (The script in step 3 clears PropLibrary for
   you; it cannot clean up copies left loose in Workspace.)
2. **Studio → Home → Import 3D**, pick the batch FBX. For the events that is
   `assets/export/EventProps/_BrokeStreet_EventProps.fbx`. It arrives as one
   flat Model in Workspace with every MeshPart in it, uncoloured and unsplit.
3. **In EDIT MODE**, paste `assets/import_props.luau` into the command bar and
   run it. It splits the flat Model into one Model per prop by name prefix,
   anchors everything, sets each `WorldPivot` to the bottom-centre, colours
   every part from `PropColors`, puts the cash art on every cash face from
   `Textures`, and parks the lot in `ServerStorage.PropLibrary`.

   It refuses to run in Play mode — anything built in the Server datamodel
   during a playtest is discarded the moment you stop — and it is safe to
   re-run, because it replaces rather than duplicates.
4. **Read the printout.** `coloured N, MISSED 0` is the pass. A non-zero MISSED
   means `PropColors` is stale: re-run `python assets/propcolors.py` and check
   Rojo has synced. An `UNCLAIMED` warning means a prefix is missing from the
   `PROPS` table at the top of the script.

The script does **not** place anything in the world. Placement is a design
decision per event and belongs in `SetPieces`; `PropLibrary` holds clean
templates to clone, which is what Batches 1-5 did.

### Textures and audio
- `python assets/textures/make_textures.py` generates ALL the 2D art — the
  currency (loose bills *and* banded-bundle faces) and the wall certificates —
  and writes its own contact sheets (`_BILLS.png`, `_BUNDLES.png`,
  `_TEXTURES.png`). Ids go in `src/shared/Textures.luau`.
  The loop is: edit the generator → re-run it → serve `assets/textures/` over
  HTTP (`python -m http.server 8731` from that folder) → upload → update ids.
- **Two kinds of cash art, and picking the wrong one is the easy mistake.**
  `Textures.Bills` is a single loose note, for money in the air — the money gun
  only. `Textures.Bundles` is the top note of a banded brick with a printed
  currency strap, for everything static. Which prop gets which is decided by
  GEOMETRY, not taste: any mesh that already carries modelled strap geometry
  (`CSK_BandStrap`, `CSK_BrickWrap`) takes the plain bill, or the printed strap
  crosses the real one at whatever angle the decal lands.
  `Textures.CashFaces` is the map and explains every choice;
  `Textures.applyCash(root)` does the dressing in one Edit-mode pass, the same
  shape as `PropColors.apply`.

### Three bugs worth not repeating
1. **`bmesh` face centres are in LOCAL space.** `cut_above(bowl, world_z)` cut
   nothing — the threshold landed above the sphere's own top — and the "bowl"
   built as a sealed ball that still looked plausible in preview. Subtract the
   object origin.
2. **`bs.taper` only ever narrows toward the HIGH end of an axis.** Tapering a
   cylinder to make a pen nib gave a nib that flared outward like a trumpet.
   Use a real cone primitive, rotated. Do **not** mirror vertices to fix it.
3. **Vertex mirroring flips face winding.** The cymbal pair was built by
   mirroring the lower plate in Z. That renders inside-out in Roblox while
   looking perfect in Eevee, which does not cull backfaces — and the `NEGSCALE`
   guard cannot see it, because the object's matrix determinant is unchanged.
   Build both mirror profiles directly.

---

## Batch 8 — the money gun, and the nightlife / flex kit (7 assets)

Source: `assets/blender/props/batch8.py` (all seven; `-- NAME ...` builds a
subset). **Import set:** `assets/export/Batch8/_BrokeStreet_Batch8.fbx` — 7
props, 66 MeshParts, 0.78 MB. **Contact sheet:** `assets/preview/_BATCH8.png`
(`python assets/event_sheet.py _BATCH8 <preview names...>` — the sheet script
now takes an output name and a list).

| Asset | Prefix | Size (studs) | Origin / pivot | Faces pre / baked |
|---|---|---|---|---|
| ✅ Money gun | `MGN_` | 2.10 long, 1.92 tall, 1.26 bell | bottom-centre (unused: it is a Tool, see below) | 774 / 3046 |
| ✅ BUY BUY BUY placard | `SGN_Buy` | 3.6 x 2.3 board, 4.56 tall | bottom of the stick | 42 / 378 |
| ✅ DJ booth | `DJ_` | 5.80 x 2.44 x 3.72 | floor | 496 / 2736 |
| ✅ Disco ball | `DSC_` | 2.2 ball, 3.96 overall | **TOP** of the ceiling plate | 836 / 1636 |
| ✅ Sparkler bottle | `BTL_` | 0.76 across, 2.58 tall | base of the bottle | 290 / 1314 |
| ✅ The Watch | `WCH_The` | 1.64 across, 1.24 case | **centre of the bracelet loop** (the wrist) | 1842 / 3402 |
| ✅ The Rented Saloon | `CAR_` | 17.4 x 6.7 x 5.0 | floor, under the tyres | 1068 / 4204 |

The watch's pre-modifier count is over the ~1500 guide only because its
bracelet chamfer is applied in the script (1 segment) rather than left to the
build's 2-segment bevel — which is what took it from 5322 baked faces to 3402.

### Prefixes are no longer four characters
`import_props.luau` split an import by `name:sub(1, 4)`. `SGN_BuyBuyBuy` would
have been filed under `SGN_OutOfOrder`, `WCH_TheWatch` under the watch box, and
`DJ_` matches nothing at four characters. The split now takes the **longest
matching key** in `PROPS`, so `SGN_Buy` beats `SGN_` and Batch 7 is untouched.
Every Batch 8 part name is also unique across all colormaps — `PropColors.Map`
is keyed by part name alone, so a second `SGN_Face` would recolour the first.

### Pivots are no longer all bottom-centre
`import_props.luau` has a `PIVOTS` table: `"top"` for something that hangs
(the disco ball: `PivotTo(CFrame.new(x, 12, z))` — the drop ceiling's underside
is y = 12.00, and the ball's underside then lands at ~8.05), or a **part name**
whose centre becomes the pivot (the watch: `WCH_TheBracelet`, i.e. the wrist).

### Import-script bug fixed: the pivot bounding box ignored the baked rotation
The script computed each part's extent as `Position ± Size/2` on WORLD axes.
Every imported MeshPart carries the baked -90° X rotation, so `Size` is in
Blender's Z-up axes and `Size.Y` is the prop's *depth*: a tall thin part put
the "bottom" halfway up (2.1 studs off the floor for the placard's stick). The
extent is now `|R|·Size/2`, which is correct for any rotation. **Only props
imported from now on are affected.** Templates already in PropLibrary keep
whatever pivot they were given; if you re-import an older batch with this
script, its pivots move to the true bottom-centre, so re-measure any SetPieces
offset tuned against the old pivot.

### Marker parts — how a point survives the FBX
A MeshPart's `Position` is the centre of its own bounds, so a tiny symmetric
cube carries an exact point through export, import and `ScaleTo`. Code puts an
Attachment there. Both sit **inside** solid geometry, so they are invisible
even un-hidden. They carry no bevel (`no_bevel`: a bevel is +48 faces on a cube
nobody sees).
- `MGN_Muzzle` — behind the bell's bore plate, on its axis. → `Muzzle`
- `BTL_Spark` — inside the tip of the fountain cone. → `Spark` (the
  ParticleEmitter). The part has the baked rotation, so set the Attachment's
  `WorldCFrame` from the model's pivot rotation, not its own CFrame, or the
  emitter's "Top" fires sideways.

### The money gun is a Tool, not a placed prop
It replaces the Parts placeholder in `Interactables:_buildTools` through the
same path as the champagne: `findImported` + `bodyFromModel`, an invisible
proxy Handle at the bounding-box centre. The grip is read off `MGN_Grip`'s
centre and the muzzle off `MGN_Muzzle`, so re-exporting the art cannot move
either. Modelled pointing -Y, which arrives as -Z: the placeholder's barrel
direction, so `tool.Grip` needs no rotation. The spray is untouched — its
origin and aim come from the character, not from the attachment.

### SurfaceGui targets (flat MeshParts)
`SGN_BuyFace` ("BUY BUY BUY"), `DJ_Front` (the booth fascia), `CAR_PlateF` /
`CAR_PlateR`, `WCH_TheDial`. With the baked rotation a Blender -Y face is
part-local **-Y (`Bottom`)**, +Y is `Top`; use the largest-outward-area picker
the WallDisplays / quota-board fix uses rather than hard-coding a face.

### Generic on purpose
No badges, logos or text modelled anywhere. The saloon's grille is a low, wide
frame with two horizontal bars — not vertical slats, a split pair or a shield.
The watch has no crown logo and no dial text. The bottle label is a plain cream
band with gold rules.

### Preview note
`WCH_TheGlass` has its preview material's Alpha at 0.25 so the render shows
the dial the way Roblox will (PropColors makes glass 0.55 transparent). The
colormap reads Base Color only, so the game is unaffected.

---

## Wardrobe cosmetics redo (2026-10-09) — `wrd_cosmetics.py`

The seven `WRD_*` builders left `batch16.py` for
`assets/blender/props/wrd_cosmetics.py` (`-- NAME ...` builds a subset). The
originals (FBX, colormap JSON, `batch16.py.bak`) are in `assets/export/_old/`.
Every build now writes two previews: `<NAME>.png` and `<NAME>_card.png` (a 3/4
front angle like the shop card's ViewportFrame). `_WRD_THUMBS.png` shows all
of them at the card's ~100 px — judge silhouettes there.

- **Supercar**: just the car, no case. Lofted body sections with sculpted
  fenders, boolean wheel arches with dark liners, a gold roof over a dark
  canopy. New parts `_Rims`, `_Lights`, `_Tail` (Marble/Trim/Glass/Posts gone).
- **Desk bull**: primitives fused with a voxel remesh + smooth + decimate
  (`remesh_fuse`), horns added after so their tips stay sharp. That is the fix
  for "lumpy blobs": one casting, no seams between masses.
- **Yacht**: hull lofted from stations; the navy stripe is a bisected slice of
  a 3 mm fatter hull (`_band`), so it follows the sheer exactly.
- **Safe**: door ajar 32 deg on a right-hand hinge so the dial faces the room.
  Gotcha: `bs.join` keeps the first object's origin, so bake (`apply_xf(o)`)
  before rotating a joined part about a hinge, or it swings about its centre.
- **Suit display** (new): `WRD_SUIT_DISPLAY` and `_ZIP`, recoloured in code.

## Wardrobe cosmetics batch 2 (2026-10-09) — `wrd_cosmetics2.py`

The rest of the Parts-box cosmetics, the worn items' card photos, and the
vending-machine snack. `-- NAME ...` builds a subset; two previews each
(`<NAME>.png`, `<NAME>_card.png`); `_WRD2_THUMBS.png` shows them all at ~100 px.

- **Props** (`WRD_<ID>`, origin bottom-centre): PUTTING_GREEN (1.4 x 3.2, cup end
  at -Y), GOLD_KEYBOARD, OWN_HUMIDOR (lid open), SECOND_PHONE, WATCH_TRAY,
  AWARD_WALL (2 gold + 9 black frames; each print is its own flat object
  `WRD_AWARD_WALL_Paper1..11`, like the Parts version's `Paper1..11` — add them
  to `Textures.CertFaces` for the certificate art).
- **Card displays** (`WRD_<ID>_DISPLAY`): SHADES, WATCH, SUSPENDERS, SLICKBACK,
  NAMEPLATE_GOLD / _BRASS (`_Face` = flat engraving target), GROUP_LANYARD
  (`_Card` = flat name/rank target). Text targets are axis-aligned slabs facing -Y.
- **Snacks** (centred, held): `SNK_Can` rebuilt at the old 0.5 x 0.95 —
  `SNK_CanBody` is still the ref part and is now exactly centred; new parts
  `SNK_CanStripe`, `SNK_CanMouth`. New `SNK_ChipsBag` (0.70 x 0.90) and
  `SNK_Bar` (0.44 x 0.95). `SNK_Can` was removed from `batch12.py`'s BUILDS so
  a batch12 rebuild cannot overwrite it; the old FBX/JSON are in `export/_old/`.
- **Slickback hairline**: cut along the zero contour of a function (plane +
  widow's peak + temples + sideburns) by splitting crossing edges, not by
  deleting faces — deleting faces left a staircase edge.
