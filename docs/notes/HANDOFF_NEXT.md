# HANDOFF — THE NEXT SESSION (written 2026-09-30, end of a very long session)

> **STATUS, 2026-09-30 (day): everything in §3 below is DONE** — the five
> failures fixed, PRANKS built (10 + liquidation face, 13 tests), the seven
> LARP stunts + THE PARTY + THE WATCH / THE ICE built (tests in
> Dev/Tests/Stunts.luau), the Floor place synced and re-coloured (left open,
> UNPUBLISHED). Two more bugs found and fixed on the way: every worn cosmetic
> was detached from the body (Wardrobe welds) and patrol officers sat in the
> traders' chairs. Details and the final test count: the top entry of
> docs/notes/ISSUES.md. This file is kept as the record of what was asked.
> **The live to-do list is now `docs/notes/HANDOFF_WHATS_LEFT.md`.**

You are picking up STONK STREET (internal name BrokeStreet), a Roblox co-op
Wolf-of-Wall-Street trading game. Owner: **Andrew** (Roblox UserId
OWNER_USER_ID). She is **away** while you work — nobody will
answer questions. Make sensible calls, write them down, keep going.

Read, in this order, and do not skip:
1. `docs/notes/HANDOFF_CONTINUE.md` §2 (rules) and §3 (architecture).
2. The TOP entries of `docs/notes/ISSUES.md` (everything dated 2026-09-29 / -30).
3. This file.

---

## 0. Ground rules that cost the last session hours

- **Rojo** (`rojo serve`, port 34890) live-syncs `src/` into the open Studio
  place, but the Studio plugin drops on every Play and often isn't connected.
  **Always resync before a playtest** with the repo's own tool:
  `python tools/syncserve.py` (localhost:8777) + paste `tools/resync.luau`
  into the Studio MCP in **Edit**. It compares byte counts (CR-stripped too)
  and only rewrites stale scripts. Then Play.
- **Syntax-check every file you touch**:
  `~/.rokit/tool-storage/lune-org/lune/0.10.5/lune.exe run tools/syntaxcheck.luau <files>`
- **Measure, never look.** `screen_capture` times out. Read positions, sizes,
  TextBounds from the datamodel.
- **A Studio playtest writes to the REAL DataStore**, BUT every Studio run is
  now dev-tainted (`Config.DEV.STUDIO_RUNS_COUNT = false`) → no Cash, no
  history, no leaderboard. Leave that on.
- **Config.luau is append-only** (add blocks immediately before the final
  `return Config`; set existing keys by assignment).
- Luau traps: a statement starting with `(` right after a line ending in `)`
  kills the server (use a local); `x and nil or y` is ALWAYS y (use
  if-then-else); a field and a method with the same name collide; set
  TextWrapped before TextScaled; the Humanoid re-enables its torso CanCollide
  (use `shared/ActorCollision.actor(model)` so rigs never block players);
  `Model:GetBoundingBox()`/`GetPivot()` go STALE for a PrimaryPart-less model
  whose parts move by physics (measure the parts); `GetPartBoundsInBox` tests
  bounding boxes, `GetPartsInPart` tests geometry; a WeldConstraint records its
  offset when it activates (use a Weld with C0 for things placed before
  parenting); **catalog R15 rigs from CreateHumanoidModelFromDescription use
  AnimationConstraint + BallSocket joints, not Motor6D** (pose via the
  constraint's Attachment0).
- PG-13, deadpan copy, no exclamation marks, navy + gold + WHITE text, nothing
  under 14px at 1393x841, grey the label never the value.

## 1. How to run and read the tests (do this first, and last)

In a Studio **Play** session (Server datamodel):
```lua
local hook = game:GetService("ServerStorage").BS_Debug
hook:Invoke("tests", "start", nil)           -- or "Scenes", or "Scenes/<exact name>"
return hook:Invoke("tests", "summary")        -- poll until it no longer starts with RUNNING
hook:Invoke("tests", "report")                -- full results incl. per-test logs
```
A full run is ~95 tests / ~6 minutes; the MCP call times out after ~60 s, so
start, then poll in short calls. The dev panel (F2 in game) has a TESTS tab too.

## 2. State of the world (2026-09-30)

- **Two places**, same experience (GameId 10768166472), group OWNER_GROUP_ID:
  MENU "Broke Street" 75778569375588, GAME "Floor" 131847111382039.
  Matchmaking across them is coded (launch tickets in MemoryStore, save
  handoff, teleport retries, return trip) — **not yet proven live** (Studio
  cannot teleport). The dev panel's MATCHMAKING → SELF-TEST proves it from a
  live menu server. Checklist: `docs/notes/PUBLISH_SECOND_PLACE.md`.
- **The Floor place is BEHIND.** Only Broke Street has today's code. The Floor
  place needs: open it in Studio, resync all scripts with the tool, and re-run
  `PropColors.apply(ServerStorage.PropLibrary)` (its batch-8 props were
  imported but 66 parts are uncoloured because its PropColors was stale).
  Do NOT publish either place — the owner publishes.
- **Open Cloud key** is in `.env` (asset read/write, game-pass, dev-product).
  `python tools/roblox_assets.py upload <file>` uploads to the group and logs
  the id in `assets/uploaded.json`; insert Models in Studio with
  `InsertService:LoadAsset(id)` (Edit mode). Never print the key.
- **Batch 8 props** (money gun, BUY BUY BUY placard, DJ booth, disco ball,
  sparkler bottle, the gold watch, the rented saloon) are imported into
  Broke Street's PropLibrary (asset 112712846294676). The money gun uses the
  mesh now.
- **The cast**: `NpcFactory` builds 21 R15 catalog rigs at boot into
  ServerStorage.SetPieces (SEC_Agent, SET_Officer, INT_Intern(_2,_3),
  NPC_Waiter, NPC_Plumber, NPC_Pitchman, NPC_Bodyguard, NPC_Courier,
  NPC_HypeMan(_2.._5), NPC_BottleGirl(_2,_3), NPC_Sunbather(_2,_3)) from the
  owner's catalog ids (`Config.NPC_LOOK`). ServerStorage.COP_Officer (R6, the
  arrest cop she loves) is untouched. Costumes for players:
  `NpcFactory.applyCostume(humanoid, kind) -> restoreFn?` with kinds FAT_SUIT,
  HOT_DOG, HORSE, UNICORN_CENTAUR, GOBLIN, CAT_TAIL, POOP_CHAIN, CLOWN_FEET,
  UGLY_FACE, MEME_HEAD, HEART_BOXERS, POOP_UNDIES, POOL. Read its header.
- **Dev panel** (F2): ~110 actions incl. PREVIEW → OPEN PREVIEW ROOM (a
  gallery at y=400 of every prop and rig, plus the cast contact sheet),
  MATCHMAKING, EVENTS (every Config row), SCENES, STUNTS, HEAT, ENDINGS, TESTS.
- **Heat ladder**: patrols at 25/50/75, random arrest risk 90+, a polished
  arrest sequence (tests pass). `Config.HEAT_LADDER.NOTICE_MULT = 2` doubles
  shady accrual below 25 (the owner said 25 took too long).
- Scenes reworked per the owner (bathroom barrier+cones+tape+sign+banners,
  trousers with heart boxers, GERALD the goldfish carried out, the chimp
  roams and drops banana peels, the flood, chimp band, intern on the bull,
  sprinkler, low gravity). The pen is a pitchman NPC. Notifications use the
  real fonts. The PA has new lines.

## 3. YOUR JOB — build these, in this order

The owner, verbatim-ish: *"Generate more ideas — like we have people in poop
stained undies, come on. There are so many funny things we can do, let us do
it. You are not using your ideas!"* and *"We do need more LARP events — on the
more serious side — look into what people do online."* Two previous workers on
these ran out of usage before writing a single file; start fresh.

### 3.1 Pranks (new file `src/server/Services/Pranks.luau` + tests `src/server/Dev/Tests/Pranks.luau`)
Use `NpcFactory.applyCostume` (require the module directly; it depends on no
service). Every costume is restored at the bell, on respawn/leave, and at run
end. Wire in Main (construction, `fortune:onEvent` routing, phase listener,
providers) and add Config rows (COLOUR_EVENTS + EVENT_TIERS = 0, copy the
existing rows). Add a PRANKS group to the dev panel (`Services/DevPanel.luau`,
follow its registry pattern; mutating actions taint the run). Build ALL of:
1. CASUAL FRIDAY — every player in a random costume (HOT_DOG / HORSE /
   FAT_SUIT / UNICORN_CENTAUR / GOBLIN) for 45 s. "IT IS CASUAL FRIDAY" / "It is Tuesday."
2. THE DEBRIEF CHAIN — the day's biggest loser (per-player day P&L; find it in
   Round's debrief data) wears POOP_CHAIN all next day. "[NAME] IS WEARING THE CHAIN TODAY" / "Yesterday was noted." Skip solo.
3. LIQUIDATION FACE — a liquidated player's head becomes UGLY_FACE (1 in 4
   MEME_HEAD) until their next profitable close or the bell. Toast: "YOU LOOK HOW THAT FELT."
4. THE TAIL — CAT_TAIL on a random player until the bell; the banner goes to
   everyone EXCEPT the victim: "SOMEBODY HAS PINNED A TAIL ON [NAME]" / "Do not tell them."
5. CLOWN SHOES — CLOWN_FEET on a random player. "[NAME]'S SHOES HAVE ARRIVED" / "They were expensive."
6. LAUNDRY DAY — a random player in POOP_UNDIES for the day. "[NAME] HAS COME IN ON LAUNDRY DAY" / "Everybody is to act normal."
7. THE GOBLIN ON THE BULL — a goblin-costumed intern climbs the bull and stays till the bell.
8. Three more of your own, same spirit (happens TO players, or so stupid it needs no setup).
Names: key on Player.Name, render with `Names.upperForUser`.

### 3.2 LARP flex stunts + the nightlife party (extend `Services/Stunts.luau`, `client/Stunts.client.luau`, `Services/Wardrobe.luau`)
LARPing (2026) = fake-flexing a life you can't afford. What people fake
online: supercars rented by the hour, staged private-jet photo sets, empty
luxury boxes, prop money for "course" shoots, EDITED P&L SCREENSHOTS, bought
followers. Played straight, deadpan; the firm is broke. No real brands. New
purchasable stunts (Config.COSMETICS kind="stunt", Cash) — build all:
THE SCREENSHOT (a phone-screenshot banner with a wildly inflated day and the
real ledger number in small print), THE JET SET (a jet-cabin photo set from
Parts + photographer NPC + a like-counter that climbs then drops 90%),
THE RENTAL (CAR_RentedSaloon delivered by the lift with a rental agent, then
collected — "THE CAR HAS TO BE BACK BY FIVE."), THE BOXES (empty luxury bags;
"LOOK INSIDE" prompt), THE COURSE (ring light, prop money labelled "PROP — NOT
LEGAL TENDER", interns sit in rows), THE FOLLOWERS (six identical interns
applaud when the bank goes up), and THE PARTY (warm partial lights-down,
DSC_DiscoBall drops, DJ_Booth + a DJ, NPC_HypeMan with SGN_BuyBuyBuy placards,
NPC_BottleGirl carrying BTL_Sparkler with a sparkler ParticleEmitter; PG-13).
Flex wearables (Wardrobe): WCH_TheWatch on the wrist ("It is on loan. The shop
has your passport."), the iced chains as a neck slot ("Iced out. The ice is
acrylic."). Extend `src/server/Dev/Tests/Stunts.luau` for every new thing.

### 3.0 FIRST: the five failing tests (full run 2026-09-30: 89 passed, 5 failed, 1 skipped / 95)
Fix these before building anything new. Each is a REAL finding unless noted.
1. `Scenes/the chimp roams…` — "the chimp glided through a desk: TraderStation_4 DSK_Top/DSK_Frame".
   The route planner in SetPieces (the clear-floor grid) lets a route clip
   TraderStation_4's desk. Passed on an earlier run → route-dependent. Widen the
   clearance or re-sample the pulled-tight path; don't loosen the test.
2. `Scenes/the chair thief really sits in a seat` — no intern ever occupies a
   CHR_VehicleSeat. Started failing when NpcFactory made INT_Intern an R15
   catalog rig (AnimationConstraint joints, ScaleTo'd to 2.35 studs). Check
   `seat:Sit(hum)` with the new rig (Humanoid state, the SeatWeld, the tiny
   scaled hip height) — fix in SetPieces:chairThief.
3. `Scenes/the chimp band…` — "two chimps came within 1.54 studs of each other".
   Enforce Config.SET_PIECES.BAND.SPACING along the route in SetPieces:chimpBand.
4. `Stunts/the lobster lands on the desk…` — "plate's underside vs DSK_Top
   expected 3.20, got 2.975". TEST issue: the lunch is now a silver cloche whose
   dome is a sphere mesh centred on the plate, deliberately sunk 0.225 into the
   plate/desk. Measure the `Rim`/`Plate` parts' underside, not the min of all parts.
5. `Preview/the spawn is on the floor…` — "no floor under the spawn point
   (0, 400, 1781.97)". The new cast + costume mannequin rows made the preview
   room's layout far longer than its platform; fix PreviewRoom.luau's layout
   (wrap rows / grow the platform / put the spawn in front of row 1).

### 3.3 Finish the loose ends
- Sync the Floor place (see §2) and re-colour its PropLibrary.
- The `the intern swarm…`/`Gerald…` tests were flaky under load — if the full
  run shows flakes, harden the test (not by loosening what it proves).
- Log everything in docs/notes/ISSUES.md under a new dated heading at the TOP.

## 4. Finish line

When you are done: run the FULL test suite one last time in Broke Street and
record the pass/fail count in docs/notes/ISSUES.md. **Do not publish, do not shut the
computer down** — the session that started you handles that. End with a short
summary of what you built and what failed.
