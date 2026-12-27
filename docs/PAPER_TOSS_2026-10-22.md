# PAPER TOSS: the second intermission sport (2026-10-22)

**What she said:** other sports could join mini golf between trading days. This is the second one: the classic office game. You take a memo from a stack, crumple it, and throw it in a wastebasket while a desk fan blows across the room.

**Status.** Code, Blender models and one upload. **Studio was not opened by this lane.** Nothing was synced and nothing was published (the publish hold: one file to both places, when she says).
- Every Roblox-side file parses with stylua and compiles with lune. Selene finds no undefined names.
- The pure maths passes under lune: 11/11 checks (`lune run tools/papertoss_check.luau`).
- `tools/howtouse_check.luau` still reports ALL PASS.
- **The Studio pass in §10 has not been run.**

**Pictures** (`docs/mockups/papertoss/`):
- `hud.html` with `hud_{aim,perfect,card,blown,tail}_{desk,phone}.png`: the HUD mock (the wind chip, the meter with the moved green and the calm tick, the target line, the cards). Rendered with headless Chrome and self-reviewed before the port. After the first look, the callout card was moved into ShotFX's own lane (the meter waits while a card is up, as it does for the hoop), and the phone chip was narrowed from 0.20 to 0.15.
- `bins_map.html` / `bins_map.png`: the east floor, top-down and to scale. Its geometry is exported from `PaperToss.luau` and `GolfCourse.luau` by lune (`bins_map.json`), so the picture is what the code builds.
- `assets/preview/PTB_Bin*.png`, `PTP_Ball*.png`, `PTM_Memos*.png`: the Blender previews.

---

## 1. How it plays
1. **TAKE A MEMO** at THE MEMO DESK. This is the E prompt on the memo stack (kind `TOSS`, 7 studs). It gives you a crumpled memo: a Tool in your hand that takes one hotbar slot.
2. **The HUD** appears while the memo is in your hand. It is the hoop's meter (`UI/ShotMeter`, the same sizes):
   - **the green** is for the bin you look at (within 35° of the camera), else the nearest bin in range;
   - **your fan moves it.** A headwind moves it later, a tailwind earlier, and a crosswind narrows it;
   - **a thin calm tick** marks where the green would sit with the fan off. The distance between the tick and the green is the wind, so you aim off it;
   - **over the meter, the wind chip:** an arrow showing how the fan blows across your screen, then `FAN 2` (FAN in grey, the number in white; `FAN OFF` when calm);
   - **under the meter:** `THE CABINET BIN · 15 STUDS`.
3. **Hold** click, R2 or the round TOSS key on touch, and **let go in the green.**
   - The body turns to the bin while you hold, and prompts wait while you charge (`PromptGate` key `PaperToss`).
   - Held to the end, it lets go by itself and goes long. A tap is no toss.
   - The release flashes PERFECT / GOOD in white or EARLY / LATE in grey. **The flash has no gold.**
4. **The flight is the same on every screen.** The server sends the outcome and a seed. `PaperToss.arc` turns them into one scripted flight:
   - a lob from over the right shoulder;
   - **bowed upwind** by the crosswind: it goes out into the wind and the wind brings it back, so you see it aimed off;
   - a paper flutter (zero at both ends);
   - then the tail: down into the bin, a pop on the lip, a kick off it, or a small hop on the floor.
5. **The memo leaves your hand AND the hotbar.** `Inventory.hold` keeps its slot, as the hoop's ball does. A fresh memo comes back into the same slot 0.45 s after the flight ends ("you crumple another one"), if you are still within 55 studs of the desk. If the hand is busy, it goes into the slot.
6. **Litter.** A make stays in its bin as a little pile (up to 6 per bin, on each client). A miss lies on the floor for 25 s. All of it goes when the bins are put away.
7. **The fan** is THE MEMO DESK's desk fan. Every client turns it to its **own** wind, spins the blades by the level and streams three ribbons (red, white, red) off the cage. Each player sees their own fan. That is deliberate: the wind changes every throw, per player.

## 2. The window (and the parking)
- `IntermissionActivities` row `TOSS` ("PAPER TOSS"), with the same window as golf: **LOBBY, DEBRIEF, SHOP, PREP**. It is closed while TRADING, SETTLEMENT, COLLAPSE and CASHOUT. The `PAPER_TOSS.OPEN_PHASES` table can change it.
- PaperToss registers **with** an `onPhase`. Main's existing phase listener (`Activities.notify`) opens and closes it, so Interactables does not drive it. This is the hook the golf v2 doc described.
- **Open** builds the set piece (`Workspace.BS_PaperToss`): the desk, the stack, the fan, the sticky note, three bins and the cabinet.
- **Close (the bell):**
  - a memo in the air lands at once (it counts once);
  - every memo is taken back;
  - the streak ends (a streak is per intermission);
  - the seat-guard flag clears;
  - the set piece is destroyed.
  - Nothing is left on the floor, and each client clears its litter when the set goes.
- A live MENU (`PlaceRole.hostsFloor` false) never builds it. A local fallback run (`BS_FloorLive`) brings it out, as it does for golf.
- **Requests while closed:** TAKE A MEMO and a toss are refused with `TOSS_NOPE closed` ("THE BINS ARE PUT AWAY").

## 3. Where it stands (the bins map)
`PaperToss.BINS` and `PaperToss.DESK` are world x, z, floor y 0. See `bins_map.png`.

| Piece | World (x, z) | From the desk's stand spot | Where | Luck |
|---|---|---|---|---|
| THE MEMO DESK (4.4 x 2.2, top 2.6) | (39, −9.6) | stand at (39, −12.9) | between the east desks and the printer's desk | |
| THE PRINTER BIN (the easy one) | (47.5, −16.4) | 10.9 | south of the printer's desk | 0 |
| THE CABINET BIN (the trick shot) | (30.8, −22.2), rim on the cabinet top (~5.9) | 15.0 | on a filing cabinet north of the arrest aisle | 4 s |
| THE WINDOW BIN (the far one) | (31.5, −44.4) | 35.6 | by the south windows, west of the corner desk | 3 s |

**Clearances** (checked by lune and by the pure suite with `PaperToss.placementProblems`):
- every footprint is at least 2 studs from every `GolfCourse.KEEP_OUT` rectangle;
- at least 3 studs from every golf footprint;
- on the floor, 1.5 in from the walls;
- outside the fire drill's ring.
- **The near misses:**
  - the printer bin is 2.6 from the printer's desk;
  - the cabinet bin is 3.4 from the east desks and 3.1 from the arrest aisle;
  - the desk is 4.4 from the puddle zone.
- **The throw to the window bin crosses over hole 3's felt.** Nothing there stands higher than the loop, and the flight passes well above it. Golfers walking under it are fine: nothing collides.
- **The hoop:** the whole east floor is in the hoop's 48-stud range. The bins are north and west of where hoop shooters stand (in front of the rim at about x 48, z −33). The bins' parts are CanQuery false, so they never block the hoop's sight ray.
- **Studio test "(live)"** runs `GetPartBoundsInBox` over every footprint (y 0.3…6) and names anything of the map that stands there.

## 4. The fan (the numbers she will feel)
Per throw, the server rolls YOUR fan:
- 15% of throws it is off;
- otherwise it is FAN 1, 2 or 3, blowing any way round.

It is replicated as `BSTossWindLevel` / `BSTossWindYaw` and re-rolled when each memo lands. On the throw line:
- `along` is how much is behind you;
- `cross` is how much blows to your right.

| | at the printer bin, 10.9 studs | at the cabinet bin, 15.0 | at the window bin, 35.6 |
|---|---|---|---|
| calm | green at 70%, ±77 ms | 70%, ±70 ms | 70%, ±36 ms |
| FAN 3 in your face | 85%, ±77 ms | 85%, ±70 ms | 85%, ±36 ms |
| FAN 3 behind you | 55%, ±77 ms | 55%, ±70 ms | 55%, ±36 ms |
| FAN 3 across | 70%, ±49 ms | 70%, ±45 ms | 70%, ±25 ms |

- The meter fills once in 0.9 s; the calm green's middle is 0.63 s. `SHIFT` is 0.045 s per level and `SHRINK` is 12% per level.
- The green is never tighter than ±25 ms (`HALF_MIN`).
- The white "good" band is 2.4× the green.

## 5. The outcomes and the callouts
The server rolls these (`PaperToss.outcome`; `Random` on the server, logged in Studio as one `[PaperToss]` line per toss):

| Release | Outcome | Card (ShotFX title card) |
|---|---|---|
| PERFECT (in the green) | SWISH, every time | **NOTHING BUT BIN** (white; the rule is gold only from 25+ studs, which means the window bin) |
| GOOD | RIM_IN at 75% (near) to 30% (far), else RIM_OUT | **FILED** / quiet grey **REJECTED** |
| EARLY / LATE, FAN ≥1.2 across | BLOWN at 75% × \|cross\| / 3, downwind | quiet grey **GONE WITH THE FAN** (sub `15 STUDS · FAN 3`) |
| EARLY / LATE, near the band | a 3% rattle in (RIM_IN), else RIM_OUT | FILED / REJECTED |
| EARLY / LATE, past 0.16 s off | SHORT / LONG | quiet grey **SHORT** / **LONG** |
| held to the end | LONG (or BLOWN) | |

- Deadpan, no exclamation marks.
- A make's chip reads `IN A ROW 3 · LUCK AT THE BELL +4s`: labels grey, values white, and the luck value gold, which is ShotFX's rule.
- A make gives a small shake (AMP 0.04, ROT 0.3°, 0.18 s) and a white paper puff out of the bin on a swish.
- **The streak** is makes in a row this intermission (`BSTossStreak`). A miss resets it, and so does the bell.
- **The sticky note** (`PTS_Note`, a yellow square propped on the back of THE MEMO DESK, in PermanentMarker):
  - `BEST TOSS TODAY` / `35 STUDS · BEACON` / `BY THE WINDOWS`;
  - `5 IN A ROW · BEACON`.
  - It resets with a new run (day 1's PREP), like golf's board.
- **The desk's front panel** says what to do: `PAPER TOSS` / `TAKE A MEMO · HOLD · LET GO IN THE GREEN` / `MIND THE FAN`.

## 6. Luck (tiny, rate-limited, banked to the bell; never pay-to-win)
- **What a make asks for** (`PaperToss.luckBase`):
  - a swish asks for the bin's luck (cabinet 4 s, window 3 s, printer 0);
  - a rattle in asks for half;
  - every 5th make in a row adds 4 s.
  - A miss asks for nothing.
- **The decay** is golf's policy: halved for every lucky toss in the last 300 s, and nothing under 2 s. In practice: 4, then 2, then nothing for five minutes.
- **The toss is closed while TRADING,** so luck is **banked** and paid at the next bell (`_payBanked` on TRADING), through Interactables' luck handler (Fortune.addLuck keeps the longer window, never stacks).
- With no run going (the lobby), nothing is paid.
- Looks never touch any of it.

## 7. Looks (Cash, the shop's DESK tab)
- A new slot, kind `tossball` ("THE PAPER BALL", order 15, not worn), so it lands in the DESK tab with golf's.
- `HOW_TO_USE.SLOT.tossball` is set.

| id | name | Cash | what |
|---|---|---|---|
| TOSS_BALL_REVIEW | The Performance Review | 2,000 | your memo with red marker strokes (the ink patches go red, plus two red strokes) |
| TOSS_BALL_GOLD | The Gold Memo | 12,000 | the crumpled memo in gold leaf (metal, reflectance 0.2): the deliberate flex, so gold stays rare |

- **Paint only.** The roll (`PaperToss.outcome`) has no look in it.
- The look is read from `save:equippedOf(plr).tossball` (wired in Main) when each memo is made, and travels in TOSS_THROW as `skin`. Every client flies the matching ball from `ReplicatedStorage.BS_TossKit` (`Ball`, `Ball_TOSS_BALL_GOLD`, `Ball_TOSS_BALL_REVIEW`).
- **The card pictures** use `ITEM_ART_MODEL = { "PTP_Ball" }`. They draw nothing until the bundle is imported (the card keeps its stand-in).

## 8. The models and the upload
`assets/blender/props/papertoss22.py` follows the world21 / batch19 pipeline (bs + batch12 helpers, previews, colormaps, REF lines). It was built, previewed, critiqued and built again:
- the wires went from 0.016 to 0.022 so they read at distance;
- the crumple got deeper;
- the type bands got bigger;
- the memo stack went from six 0.045 slabs to eight 0.028 sheets, and the clip's lower jaw (which poked under the floor) was dropped.

| Model | Parts | Tris | Size (studs) | Pivot |
|---|---|---|---|---|
| PTB_Bin | PTB_Wire (20 uprights, 5 hoops, the wire floor), PTB_Rim (navy), PTB_Foot (navy) | 4,656 | 1.67 across, 1.71 tall; rim r 0.78 at 1.66–1.71 | bottom-centre |
| PTP_Ball | PTP_BallBody (paper), PTP_BallInk (grey type patches; red for the review) | 392 | ~0.45 | (fitted to its ball part by the code) |
| PTM_Memos | PTM_Pad (8 sheets), PTM_Bar (navy), PTM_Lines (grey), PTM_Clip, PTM_ClipWire | 1,216 | 0.97 × 0.35 × 0.83 | bottom-centre |

- **Reused, not rebuilt:**
  - `FAN_DeskFan`: its `FAN_Blades` spin; the Parts fan is the fallback;
  - `CAB_Cabinet`, under the cabinet bin, measured at runtime for its height (Parts cabinet 1.6 × 4.2 × 2.2 as the fallback).
- **The upload:** `_BrokeStreet_Toss22.fbx` (3 props, 10 MeshParts, 3,270 faces, 0.15 MB). `python tools/roblox_assets.py check` passed (group OWNER_GROUP_ID). Uploaded with `tools/roblox_assets.py`:
  - **Model `rbxassetid://94333259308035`**;
  - recorded in `assets/uploaded.json` with a note.
- **`src/shared/PropColors.luau`** was regenerated with `python assets/propcolors.py`. The diff is exactly the 10 new names.
- **`assets/import_props.luau`:** `PTB_ = "PTB_Bin"`, `PTP_ = "PTP_Ball"`, `PTM_ = "PTM_Memos"`.
- Nothing regulated, no text and no brands.

**Studio import (Edit mode, her Studio; nothing here touches live data):**
1. Insert the model: `game:GetService("InsertService"):LoadAsset(94333259308035)`, then parent its child to Workspace. Or use Import 3D on `assets/export/Toss22/_BrokeStreet_Toss22.fbx`.
2. Paste `assets/import_props.luau` into the command bar (Edit). It splits PTB_Bin / PTP_Ball / PTM_Memos into `ServerStorage.PropLibrary`, colours them from PropColors and deletes the husk.
3. Check `ServerStorage.PropLibrary.PTB_Bin`, `.PTP_Ball` and `.PTM_Memos` (and that `FAN_DeskFan` and `CAB_Cabinet` are there).
4. Save the place (her step; one file to both places when she publishes).

Without the import, everything still works: every piece has a Parts fallback (a wire basket of Parts, a faceted paper sphere, a stack of sheets).

## 9. Files
**New**
- `src/shared/PaperToss.luau`: the pure half. Config access, the bins map, the fan, the green, the roll, the hold, the target, the arc, the luck, the placement check, the words.
- `src/server/Services/PaperToss.luau`: the server. It builds and destroys the set, handles take / charge / toss, the slot hold and the return, the landing, the streak, the sticky note, the luck (banked), the seat-guard flag, the looks, the kit, and the dev hooks (`devOpen`, `devGive`, `standSpot`).
- `src/client/PaperToss.client.luau`: the HUD, the input, the flights for everyone, the litter, the fan, the cards, and the Studio probe `BS_TossProbe`.
- `src/server/Dev/PaperTossChecks.luau`: the pure checks (lune and Studio).
- `src/server/Dev/Tests/PaperToss.luau`: the Studio suite.
- `tools/papertoss_check.luau`: the lune runner (it also prints the feel table in §4).
- `assets/blender/props/papertoss22.py`, `assets/export/{PTB_Bin,PTP_Ball,PTM_Memos}.fbx`, `assets/export/Toss22/_BrokeStreet_Toss22.fbx`, `assets/preview/PT*.png`, `assets/colormap/PT*.json`.
- `docs/mockups/papertoss/*`.

**Changed** (each hunk marked `PAPER TOSS (2026-10-22)`)

| File | What |
|---|---|
| `src/shared/ConfigLate2.luau` | one block before the final `end`: `Config.PAPER_TOSS`, the `tossball` slot, two Cash items, HOW_TO_USE, ITEM_ART_MODEL, four UI_SOUNDS (existing clips at low trims: ask her) |
| `src/shared/InteractDefs.luau` | `ID.TOSS`, `FX.TOSS_THROW / TOSS_NOPE / TOSS_SCORE`, `PROMPTS[TOSS]` (TAKE A MEMO · THE MEMO DESK, 7 studs), `COOLDOWN[TOSS]` 1.0 |
| `src/server/Services/Interactables.luau` | 3 lines in `_onRequest`: kind TOSS goes to `self.toss:request` with the whole request |
| `src/server/Main.server.luau` | a guarded block after golf's looks: build PaperToss, `setLooks`, `interactables.toss`, `svc.paperToss` |
| `src/shared/IntermissionActivities.luau` | the header names PAPER TOSS as the second activity (comment only) |
| `src/server/Services/Putt.luau` | 2 lines in the seat guard: a character with `BSSeatGuard` (a memo in the hand) guards empty seats like a putter |
| `src/server/Dev/Tests/RemoteFuzz.luau` | TOSS junk: acts, holds, bins, aims (NaN / inf) |
| `src/server/Dev/Tester.luau` + `src/server/Services/DevPanel.luau` | three rows in TESTER / PLAYTEST "12 · GOLF & TOYS": **PAPER TOSS: OPEN IT NOW**, **TELEPORT TO THE BINS**, **GIVE ME A MEMO** |
| `src/shared/PropColors.luau` | regenerated: the 10 new part names |
| `assets/import_props.luau` | the three prefixes |
| `assets/uploaded.json` | the upload |

**Sounds** (per the sound-feedback loop, every one is "ask her"):
- `TOSS_THROW` is the PAPER clip at 0.30;
- `TOSS_RIM` is the golf-ball-on-concrete tap at 0.30;
- `TOSS_IN` is PAPER at 0.45;
- `TOSS_FLOOR` is PAPER at 0.18.
- No new clips were uploaded.

## 10. Tests
**lune** (`lune run tools/papertoss_check.luau`): 11/11.
- the fan's levels and signs;
- the green moves and narrows;
- 504 green releases all SWISH;
- GOOD / SHORT / LONG / held-to-the-end / NaN / string holds;
- BLOWN only in a crosswind, only on a bad release, downwind;
- the hold slack;
- the target (range, sight, the client's pick, the look cone, standing on a bin);
- **1,620 flights** sampled at 60 Hz: makes rest in the bin, misses on the floor outside the rim and outside the cabinet, under the ceiling, never through the floor, no jump over 1.6 studs, the same seed giving the same path;
- the upwind bow and the downwind blow;
- the luck;
- the placement against the golf survey.

**Studio** (`hook:Invoke("tests", "run", "PaperToss")`), suite order 64:
- the 11 pure checks;
- **config:** `PAPER_TOSS` equals `PaperToss.DEFAULT`; the kind, prompt, FX, slot and looks;
- **window:** registered; closed while TRADING; OPEN IT NOW builds 3 bins, the tagged stack, the fan and the note; the close leaves no set, no memo and no streak, and TAKE A MEMO is refused;
- **(live):** nothing of the map on a footprint;
- **(e2e):** a held PERFECT. The memo leaves the hand, `BSHotbarAway` is set, spam mid-flight does nothing, exactly one landing, SWISH, streak 1, a fresh memo in the same slot, and the seat-guard flag is on;
- **(e2e) fakes:** no charge, a forged PERFECT on a 0.15 s hold;
- **(e2e) the close mid-flight:** one landing, nothing back, the streak, the seat guard and the hotbar hold all clear;
- **luck:** 4 banked, then 2, then cooldown, 6 paid at the bell, nothing with no run;
- **looks:** the kit, the review's red ink, the gold memo's metal.

RemoteFuzz gains five TOSS rows.

## 11. The Studio checks (in order; Studio data is read-only)
1. **Sync, then Play** (BROKER solo; `round:startRun` for the phases).
   - Expect `[PaperToss] 3 bins, OUT` and `[PaperToss] the bins are OUT (boot)` in the lobby.
   - Run `tests start "PaperToss"`, then RemoteFuzz, Golf, Putt, Hoop, Hotbar, Tester, DevPanel, Config, ShopHelp, CardArt and UiCorners.
2. **The import (§8),** then look in Edit, one capture at a time:
   - the bins stand on the floor and the cabinet;
   - the memo stack sits on the desk top, not floating;
   - the fan is on the desk;
   - the sticky note reads from the stand spot (its SurfaceGui is on the face toward the bins).
   - If the note reads mirrored or from behind, flip its `Face` in `_build`.
3. **Placement:** the "(live)" test, then walk round.
   - Is anything of the real map on or right by the desk, the cabinet or the window bin? The survey had nothing there, but it had no small furniture.
   - Watch the arrest aisle (the cops walk z −27.2 up to x 29) and the hoop shooters.
4. **A real throw** (F2 → PLAYTEST → 12 · GOLF & TOYS → PAPER TOSS: OPEN IT NOW, then TELEPORT TO THE BINS, then E on the stack):
   - the meter, the wind chip and the arrow (does it point the way the ribbons stream?) and the calm tick;
   - hold and release in the green at each bin;
   - read the `[PaperToss]` lines: `held` against `client` within about 0.05 s, and the green's `half` as in §4;
   - the flight bows upwind and comes in;
   - the memo leaves the hand and the hotbar slot fades, then a fresh memo comes back in the same slot;
   - the litter piles in the bin;
   - the cards.
5. **The bell:** throw in SHOP and let the day start mid-flight.
   - The memo lands once, the memo goes, and the set and the litter are gone.
   - At DEBRIEF they come back, the note keeps today's best, and the streak starts again.
   - At the TRADING bell after a cabinet swish, `[PaperToss] … banked luck +4s paid at the bell`.
6. **Phone (844x390):**
   - the TOSS key above the jump button;
   - the chip at 0.43, the meter at 0.60 and the hint at 0.665;
   - the 13 px floor;
   - CornerLint at 0 (the calm tick stands proud of the track: decoration).
7. **A chair:** with a memo in hand, walk past the east desks' chairs. Nothing seats you within 5 studs; drop the memo and you can sit.
8. **Looks:** buy or equip The Performance Review and The Gold Memo (Shop, DESK tab).
   - The memo in the hand and in the flight wears them.
   - A second client sees the thrower's look.
9. **A second client:** the same flight, the same outcome and the same rest. Each client turns the fan to its own wind (by design).

## 12. Risks
- **Nothing ran in Studio.**
  - First-run fixes are likely: strict-mode type noise in the client, the sticky note's face and lean, the Parts bin's rim segments, and the FAN_DeskFan blades' spin axis (turned about the fan's look axis through the blades' centre; if the mesh's blades sit off-axis, they wobble).
  - The cabinet's mesh height comes from its bounds.
- **The map:** the bins are on survey-clear floor that nobody has looked at in person. Test "(live)" and a walk will tell. If something is there, move `PaperToss.BINS` / `DESK` and re-run lune (its placement check holds them to the survey).
- **Per-player wind on a shared fan:** two players at the desk each see the fan pointing their own way. That is deliberate (the wind changes every throw, per player), but she may want one shared fan. That would mean a server-rolled wind per throw window, not per player.
- **The client picks the bin you look at;** the server checks range and line of sight (two rays to points 2.5 and 5 studs over the rim). A bin behind a wall is "NO CLEAR LOOK AT A BIN".
- **Seat guard:** a memo in the hand disables empty chairs within 5 studs (the Putt guard), so you can't sit while holding one. Put it away to sit.
- **Luck** is tiny but real, so the far and cabinet bins are a small luck farm between days. The decay (halved per grant in 300 s) caps it near 6 s per five minutes plus the streak bonus. Golf banks at the same bell; Fortune keeps the longer window, so the two never stack.
- **Sounds** are borrowed placeholders at low trims. She should hear each one.
- **The upload is the group's model asset.** It renders only after the import (§8) in her open Studio and a save. Until then the Parts fallbacks show.
- **Another agent was editing TestRunner and test files** while this lane worked. My hunks there are RemoteFuzz (five rows, re-read right before editing) and a new suite file. Nothing in TestRunner was touched.
