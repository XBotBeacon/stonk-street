> **2026-10-06: the live handoff is now `docs/notes/HANDOFF_2026-10-06.md` — start there.**

# HANDOFF — WHAT IS LEFT (written 2026-09-30, end of the evening session)

STONK STREET (internal name BrokeStreet), a Roblox co-op Wolf-of-Wall-Street
trading game. Owner: **Andrew** (Roblox UserId OWNER_USER_ID).
Group OWNER_GROUP_ID, experience GameId 10768166472.

This replaces `docs/notes/HANDOFF_NEXT.md` as the live to-do list; that file is
kept as the record of the last brief, and everything in it is done. Read the
TOP THREE entries of `docs/notes/ISSUES.md` for what was built most recently and why.

---

## 0. State of the world, right now

- **Last full test run (Broke Street): 259 / 260**, 2026-10-05, after the
  open-items sweep (L1a/L1b/L2/L3a/L3b, Blender 12-16, the light show, shady
  tickers, SeatSafe); the one failure (a stale SeatPart after the photo) was
  fixed in SeatSafe and every suite that uses it re-ran **62 / 62** — see
  docs/notes/ISSUES.md "2026-10-05 — verified together, final". Config is SPLIT
  (Config.luau + ConfigLate.luau). The place must be SAVED after this.
- Before that: **211 / 211**, 2026-10-04, after the
  owner's second playtest fixes (P1 white-out + FACEPLATE, P2 EventDirector,
  P3 real bodies / chimp back / VERA sign / banana peels), first run, no
  re-runs, 1559 s — see docs/notes/ISSUES.md "2026-10-04 — verified together" (P2's
  stall on the chimp test was a Studio stall, not the peels).
  Before that: 204 tests, 2026-10-03 evening, after
  the owner's playtest fixes (W1-W5) and the verify pass: 201/204 on the code
  as handed over, then 196/204 after the fixes with 7 of the 8 fails killed by
  ~5-min Studio stalls (each ran 336-369 s; the environment, not the code) and
  every failed test green on targeted re-run — see docs/notes/ISSUES.md "2026-10-03
  (playtest) — verified together". A test failing in ~340 s is a stall: re-run
  it. Before that: 191 / 191, 2026-10-03, after the October build (see §2
  item 0). Before that: 123 / 124, 2026-10-01, after the
  tutorial and batch 11. The one failure was the casual-Friday test rejecting
  the real-Friday blurb (a test bug, fixed; it and World re-ran 9 / 9).
- **Both places have identical code.** MENU "Broke Street" 75778569375588
  and GAME "Floor" 131847111382039. Every script in both matches `src/`.
- **Nothing is published.** The Floor place was synced in a second Studio
  window and left OPEN AND UNSAVED. If that window is closed without
  publishing, its sync is lost — redo it with §1's resync plus the batch-9
  import and `PropColors.apply` (both recorded in docs/notes/ISSUES.md).
- **Rojo** is serving (`rojo serve default.project.json`, port 34890) and
  `python tools/syncserve.py` (port 8777) was running. Both may be gone by the
  time you read this.

## 1. How to work here (do not skip)

- Read `docs/notes/HANDOFF_CONTINUE.md` §2 (rules) and §3 (architecture) once.
- **Code** lives in `src/` and reaches Studio by Rojo. The plugin drops its
  connection when Play starts. Before every playtest, run the resync: start
  `python tools/syncserve.py`, then paste `tools/resync.luau` into the Studio
  MCP in **Edit**. It now compares file CONTENT, not byte counts (the old
  check silently missed same-length edits).
- **Syntax-check every file you touch:**
  `~/.rokit/tool-storage/lune-org/lune/0.10.5/lune.exe run tools/syntaxcheck.luau <files>`
- **Tests:** in a Play session (Server datamodel)
  ```lua
  local hook = game:GetService("ServerStorage").BS_Debug
  hook:Invoke("tests", "start", nil)       -- or "Suite", "Suite/exact name", or "A | B | C"
  hook:Invoke("tests", "summary")          -- poll; a full run is ~118 tests / ~10 min
  hook:Invoke("tests", "report")
  ```
  The MCP call times out at ~60 s: start, then poll in short calls.
- **Measure, never look.** `screen_capture` does not work here. Read sizes,
  positions and `TextBounds` from the datamodel. Client UI can be measured
  directly with the MCP in the **Client** datamodel during Play.
- **Every Studio run is dev-tainted** (no Cash, no leaderboard). Leave it so.
- `Config.luau` is append-only — and SPLIT since 2026-10-05 (it passed Studio's
  200,000-byte script limit): new blocks go at the end of `src/shared/ConfigLate.luau`'s
  function body, before its final `end`.
- **Assets:** Blender 5.2 (`/c/Program Files/Blender Foundation/Blender 5.2/blender.exe`),
  one script per batch in `assets/blender/props/`, `bundle.py` to bundle,
  `python assets/propcolors.py` to regenerate colours,
  `python tools/roblox_assets.py upload <fbx>` (Open Cloud key in `.env`,
  never print it), then `InsertService:LoadAsset(id)` in Edit and the import
  logic in `assets/import_props.luau`. Batch 10 (the Maybach-style SUV and the
  marquee sign, rebuilt over batch 9's names) is the latest worked example:
  asset 101787786741559.
- Luau traps that cost hours: a statement starting with `(` after a line
  ending in `)`; `x and nil or y` is always y; set TextWrapped before
  TextScaled; WeldConstraints record their offset late (use a Weld with C0,
  and for accessories put the Weld IN THE PART, not the Handle);
  `GetPartBoundsInBox` ignores CanQuery-false parts; rigs in ServerStorage
  never settle their AnimationConstraint joints (measure a clone in
  Workspace); imported MeshParts carry a baked -90° X rotation, so their
  Size.Y is depth.
- Owner's taste (memory has more): navy + gold + WHITE text, grey only for
  labels, nothing under 14 px at 1393x841, deadpan copy, no exclamation marks,
  PG-13. No pixel-sized BillboardGuis for world labels (they change size with
  zoom). Women NPCs on the slim body. Hero props in Blender, not Parts.
  Implement ideas; do not just list them.

---

## 2. What is left, in priority order

### 🆕 0. The October build (2026-10-03) — what it added, and what she owes it
**Full suite after it: 191 / 191** (Broke Street, 1322.9 s). Detail, every
lane's entry and the integration pass: the top eight entries of docs/notes/ISSUES.md;
the plan and shared rules: `docs/notes/OCT3_BUILD_PLAN.md`.

Added (21 events, seven lanes, all built and tested):
- Bodies (A): RAGDOLL, THE CRAWL (the expired energy drink), BULLET TIME,
  THE SNEEZE. `Bodies:ragdoll(target, secs)` is a shared API.
- Mechanics (B): GG FRICKING EZ, BOSS FIGHT (margin-call health bar), IT'S
  ME, IT'S VERA (the terminal assistant), THE CHEST THUMP + four PASS_CHANT
  emotes.
- Office (C1/C2): GRR MONDAYS (printer CYAN ink — changed from black by the
  integration pass, blackface risk), ANOTHER MANGO, REPLY ALL, FIRE DRILL
  (limp carry), THE HR MEETING, THE ELEVATOR.
- Flex (D1/D2): THE SNAP, THE MONEY BELT, THE PUMP, THE MONEY PILE, THE BURN,
  THE ASSEMBLE SHOT, THE GROUP PHOTO.
- Lane V ran the 2026-10-02 batch (11 meme events + the Robux shop) in
  Studio for the first time and fixed what it found.
- Integration: server joint poses now show on catalog bodies on every client
  (`shared/PoseTag`); several stunt / scene poses were invisible before.

**Publish hold (owner, 2026-10-02): still ON.** Nothing is published until
more events are added and the Robux shop is finished; then she publishes the
one Broke Street file to both places (§2 item 2).

**Monetization:** `PASS_CHANT` is now DELIVERABLE (`DELIVERS.PASS_CHANT =
true`: the chest thump, the hum, the desk drum, the bell, gated on the pass).
It needs only its real game-pass id in `Config.ROBUX` to go on sale. The
other passes still deliver nothing and stay NOT YET.

**Sound ids she must supply** (0 = silent / fallback; verify each with
`PreloadAsync` + `TimeLength > 0`): `Config.SOUNDS.SNEEZE_ID`,
`Config.STUNTS.FLEX.SNAP.THUNDER_ID`, `Config.STUNTS.FLEX.THE_PUMP.HISS_ID`,
`Config.MECHANICS.CHANT.HUM_ID`, `Config.MECHANICS.CHANT.BELL_ID`, and
optionally `CHANT.THUMP_ID` / `CHANT.DRUM_ID` (they fall back to DESK_FLIP).

**Blender TODOs** (Parts now): MNG_Mango, MNG_Knife, GRR_Phone, GRR_Toner;
the FIR_Firefighter outfit, HR_GlassRoom, ELV_Car, HR_Sticker;
SNK_EnergyDrink, SNZ_Paper; the EZ crown; the storm cloud, snap platform,
rented-storm sign, interns' phones, cash stacks + mummy wrap, gold lapels,
ticker board, sweatband; PIL_Forklift, BRN_Ladder, BRN_Deck, PHO_Tripod,
the gallery frame; RCN_Raccoon, SPK_Pumpkin, TTS_Flipchart, CUF_Cuffs, the
ghost's sheet, THE EDIT's screen wall.

**Wants her eyes** (measured, never seen): the cyan ink on a body and on the
TV; the limp carry; BULLET TIME, the assemble orbit, the photo's lens cut and
the elevator hold (all RenderStepped cameras); the drag, the crawl, the sneeze
wind-up; VERA's faces; the boss bar's new place (it can now cover the bottom
of an event banner — there is no free band at the top); the suits, storm,
plank and mummy; the stand-in poses and the photo frame; the fire through the
glass; every pose the integration pass made visible for the first time.

### ✅ 1. Run the full suite once — DONE: 122 / 122 (2026-09-30 night)
Recorded at the top of docs/notes/ISSUES.md. Run it again after any change.

### 🔴 2. Publishing (the owner does this; you prepare it)
**ON HOLD 2026-10-02 (owner):** nothing is published until more events are
added and the shop's Robux monetization is finished.
**PLAN CHANGED 2026-10-02 (owner):** the Floor place is no longer synced by
hand. All work happens in Broke Street, and she publishes that SAME file to
both places. PlaceRole picks MENU / GAME from `game.PlaceId`, so one file
serves both. Verified 2026-10-02 in Broke Street: resync `same=79 changed=[]`,
PropLibrary 71 models / 685 parts with batches 8-11 all present, zero
default-grey parts, no stray import models in Workspace. The bullets below
are the old per-place route, kept for reference.

- Both places need publishing. The owner publishes; do NOT publish yourself.
- Before she does: re-verify the Floor place matches `src/` (resync reports
  `changed=[]`) and that its `ServerStorage.PropLibrary` has `SUV_Rental` and
  `HSG_HypeSign` (batch 10, asset 101787786741559) with no default-grey parts.
- Checklist: `docs/notes/PUBLISH_SECOND_PLACE.md`.

### 🔴 3. Prove matchmaking live
Launch tickets, save handoff, teleport retries and the return trip are coded
and unit-tested, but Studio cannot teleport, so the round trip between the two
places has never run for real. After publishing: dev panel (F2) → MATCHMAKING
→ SELF-TEST from a live menu server, then a real two-player launch.

### ✅ 4. Content she supplied that nothing used — DONE 2026-09-30 (night)
Plumber (bathroom shut), courier (THE WIRE, caught or not), three sunbathers
(pool party), the pizza (intern swarm), all five hype men (random). See the
top of docs/notes/ISSUES.md. Still unused: the `POOL` costume (NpcFactory).

### ✅ 5. Parts placeholders — DONE 2026-10-01 (batch 11)
Cigar, cheque, brick phone, streak board are Blender meshes (asset
87482498645802), imported into Broke Street. The GAME place still needs the
batch 9, 10 and 11 imports (the owner is holding the second place until the
first is done).

### ✅ 5b. First-run tutorial — DONE 2026-10-01
`src/client/UI/Tutorial.luau` on the real Terminal; `settings.tutorial` in Save;
dev panel DATA: PLAY THE TUTORIAL / SHOW THE TUTORIAL AGAIN. Wrapped in a film
(`UI/TutorialFilm`): no menu first, your avatar walks out of the lift to a desk
and into the screen, the lesson, then THE INTERNS knock you over, black, menu.
The camera framing is the one part not measurable through the MCP.

### ✅ 6. More of the light show — DONE 2026-10-04
THE ENTOURAGE: four cool-white "escort" lasers + one ice-blue spot that ride
with you (`_lightShow` opt `follow`) for `Config.STUNTS.ENTOURAGE.SHOW.SECONDS`
(10), then take themselves down (opt `seconds`); the men in suits stay.
THE FOLLOWERS: four "feed" lasers over the back row, lit for SHOW.SECONDS (12,
the LARP song) and again for every round of applause (`_showEnabled`). Both
send a short client wash (`pulse = true`: the client hands the room back to a
party / jet set wash that was already on). Stunts suite 16/16. docs/notes/ISSUES.md
"2026-10-04 — the light show spreads; shady tickers finished".

### ✅ 7. Shady tickers — DONE 2026-10-04
`shared/ShadyTape`: the phone MARKET list's sparkline for BLDG / NRML lies
(smoother, rosier, ends on the real price, never more than 25% of the range
off); a missing bar is a candle flagged `gap = true` that KEEPS its slot and
OHLC (server rolls it in `Market:_pushCandles`, clients hear `{ gap = {i} }` on
MarketPhase; the overlay and the desk monitors leave the slot empty, the SMA
reads through it); every headline naming BLDG / NRML (11 new ones) goes out as
`[SOURCE WITHHELD]`. Dev panel MARKET → LOSE THE NEXT BAR. Shady suite 4/4.

### 🟡 8. Feel calls that want a playtest, not a measurement
- **Trend phases** are still `PHASE_MIN 45 / PHASE_MAX 110` s on a 300 s day
  (the old "y = x graphs" note). She did not follow the question; it was
  re-asked plainly ("do the charts look like long straight ramps?"). A
  simulated Broker day today already zig-zags; only change it if she says
  they look like ramps. Halving both is the first try if so.
- ✅ Wolf is bigger (her "yes"): Wolf day range 10.6 -> 14.8%. docs/notes/ISSUES.md.
- ✅ Casual Friday is the poop-stained undies, on everybody (her call).

### 🟡 9. Smaller open items (re-check before acting; some notes are old)
- OHLC strip / position rows: ~10 labels render at 13 px. Her call: "If it
  fits it fits" — leave them. Her rule from now on: size and place UI in
  SCALE, not offset.
- Dev panel: the 15 tabs exactly fill the rail at 841 tall; a 16th falls off
  with no scrollbar. Give the rail a scrollbar before adding a tab.
- Leaderboards tie at the day cap and become a pure bank ranking. Probably
  fine; nobody decided.
- **Audio** is parked by the owner. If it comes back, verify every id loads
  (`PreloadAsync`, `TimeLength > 0`) before committing it.
- `docs/notes/HANDOFF_CONTINUE.md` §5 and older ISSUES entries list UI polish
  (desk monitors, loading screen, the order ticket preview). Many may be done;
  measure before touching.

---

## 3. Where the recent work lives

| what | where |
|---|---|
| Pranks (10 + liquidation face) | `src/server/Services/Pranks.luau`, tests `Dev/Tests/Pranks.luau` |
| LARP stunts, party, light show | `src/server/Services/Stunts.luau` (THE LARP STUNTS section), `src/client/Stunts.client.luau`, tests `Dev/Tests/Stunts.luau` |
| The watch / the ice | `src/server/Services/Wardrobe.luau` (`wrist` / `neck` slots) |
| Cast, costumes, slim body, mesh sign | `src/server/Services/NpcFactory.luau`, `Config.NPC_LOOK` (`WOMAN_BODY`, `HEADS.woman`) |
| Scene fixes (chimp, band loop, chair thief, seats) | `src/server/Services/SetPieces.luau`, `ArrestStaging.luau` |
| Blender sources | `assets/blender/props/batch10.py` (SUV_Rental, HSG_HypeSign; batch9.py superseded) |
| Tuning | `Config.PRANKS`, `Config.STUNTS.FLEX`, the colour rows `PRANK_*` |
| Owner's catalog list | `Config.NPC_LOOK` (all ids verified, 2026-09-29) |

## 4. Finish line for whoever picks this up
Full suite green and recorded in docs/notes/ISSUES.md, both places synced and verified,
and a short summary to the owner of what was built and what is still open.
Do not publish; the owner publishes.
