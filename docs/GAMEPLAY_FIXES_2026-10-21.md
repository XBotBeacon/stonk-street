# GAMEPLAY FIXES — 2026-10-21

The owner played the **published** game on her phone and sent eight problems. This was a **code-only** pass: Roblox Studio was not opened (another agent had it), nothing was uploaded or published, and **no suite has been run yet**. Every changed file passes `stylua --syntax luau`. A Studio pass must run the suites and the checks listed under each item.

New config is one block at the end of `src/shared/ConfigLate.luau` (from line 3066, "GAMEPLAY FIXES"). New files: `src/server/Services/Chase.luau`, `src/server/Services/Showroom.luau`, `src/client/Showroom.client.luau`.

Suites to run: `Purchases`, `Hotbar`, `Hoop`, `OfficeComedy`, `Tester`, `Matchmaking`, then `OfficeGames`, `OfficeDrills`, `Putt`, `Golf`, `LeavingDo`, `FaultHunt`, `LobbyReturn` (these touch changed code), then the full suite.

---

## 1. The vending machine (full pass)

### 1a. Only "TAKE A JELLY" showed; there was no BROWSE

**Cause.** There were two causes, and both had to be fixed.
* **The rings were drawn on top of each other.** BROWSE (`Purchases.client`) and TAKE A JELLY (`Services/OfficeGames`) both hang on the same part, `VM_Keypad`. `PromptStyle.client` draws every prompt as a custom BillboardGui on its prompt's parent, with no offset. So two prompts on one part were drawn on exactly the same spot, with the newer one (the jelly) on top. You could only see or tap the jelly. Roblox's default prompts stack themselves, but our custom ones did not.
* **On touch, Roblox shows only one prompt.** Exclusivity `OnePerButton` shows one prompt per input "button", and a phone has only one: a tap. So even when the rings were apart, her phone showed whichever one Roblox picked.
* **Why nobody saw it in Studio.** `Purchases.client` was gated on `PlaceRole.isGame()`. Studio plays as the MENU place and runs the day locally, so BROWSE never existed in a playtest. OfficeGames.client had the same bug earlier and was fixed with the same rule.

The BROWSE key was not the problem. BROWSE is E and the jelly is F, so they never clashed on a keyboard.

**Fix.**
* `src/shared/PlaceRole.luau:103` adds `PlaceRole.hostsFloor()`, which is `not (isMenu() and canTeleport())`. `Purchases.client.luau:42-45` and `OfficeGames.client.luau` now gate on it, so BROWSE exists in Studio playtests too.
* `src/client/PromptStyle.client.luau:159` **STACKING.** Prompts that share a parent now stand side by side, centred on it. The order comes from the `BSStackOrder` attribute (then the name), and the spacing is `Config.PROMPT_STYLE.STACK_STEP` (0.7 of a billboard's width). When one prompt goes, the rest close up (`:346`, `:391`). The fix is general: it also covers the humidor's TAKE A CIGAR and the new LOOK CLOSER.
* `Purchases.client.luau:202` makes BROWSE `AlwaysShow` with `BSStackOrder` 1 and explicit pad X. `Services/OfficeGames.luau:948` makes TAKE A JELLY (order 2) and SHAKE IT (order 3) `AlwaysShow` as well, so a phone shows all of them.

**Opening on touch.** Tapping the BROWSE ring calls `InputHoldBegin`. The hold is 0, so the prompt triggers, and `panel:setOpen(true)` runs. This is the same path as every other prompt she already taps.

### 1b. Prompts, keys, touch and pad (audited)

| Prompt | Key | Pad | When | Touch |
|---|---|---|---|---|
| BROWSE (Purchases.client) | E | X | machine standing | AlwaysShow, stacked 1st |
| TAKE A JELLY (OfficeGames) | F | Y | machine standing | AlwaysShow, stacked 2nd |
| SHAKE IT (OfficeGames) | R | B | a snack is stuck | AlwaysShow, stacked 3rd |
| LIFT IT (OfficeGames) | E | X | machine on its front (BROWSE is hidden then) | OnePerButton (alone) |

The map's dead "Use" prompt on `VM_Panel` is still destroyed at boot (`OfficeGames.luau:918`). A test now checks that it never comes back.

### 1c. The panel (UI/VendingPanel)

* **Opening and closing.** It opens on the prompt. It closes on Esc, Backspace, E or pad B, on its CLOSE button (with a thumb-sized hit pad), when you walk 14 studs away, and when the machine falls. When it closes, BROWSE comes back (`onClosed`).
* **The free snacks.** Each one sends `InteractRequest VENDING act=id`, and the server enforces reach, the 1.5 s cooldown and the snack cap. `Purchases.client.luau:93` adds a belt-and-braces client reach check: a press out of the server's reach now says "Step closer to the machine." instead of doing nothing. I measured that the current numbers (9 + slack 7, against the 14-stud walk-away) leave no real gap, so this only matters if those numbers ever change.
* **The Robux snack.** The row reads `Config.robuxBySku("PROD_SNACK")`. With **product id 0** it is not on sale, so live shows **NOT YET** (greyed) and Studio shows **STUDIO: FREE** (the dev grant). It shows "NOT YET", never "id 0". **This needs her:** the real PROD_SNACK product id (with the rest of the Robux ids).

### 1d. Stuck snack, SHAKE IT and the tip, with BROWSE present

* When a snack sticks (`st.stuck`), SHAKE IT turns on and stacks third, beside BROWSE and the jelly.
* When the machine tips (`BSVendDown`):
  * BROWSE turns off (`OfficeGames.client`'s 0.25 s check), and so do the jelly and the shake.
  * LIFT IT (E) is the only prompt left.
  * An open panel closes itself (`Purchases.client` Heartbeat).
  * When the machine is stood up, BROWSE comes back.
* The vend gate (`vendAllowed`) still refuses a free snack while the machine is down.
* None of this logic changed. Only the prompts' exclusivity and stacking did.

### 1e. Flagged for the UI agent (not edited: UI files are theirs)

* **The panel's look.** `UI/VendingPanel.luau` is the older V8 slab panel: a navy panel, chunky tiles and a green FREE key. It predates the light-glass phone-push cards of ONE HUD. The UI agent should restyle it to match: glass, the title card type and the corner rules. Also check the compact layout's CLOSE with a real thumb.
* **Pad B does two things.** With a snack stuck, SHAKE IT is on pad B, and B also closes the panel. Pressing B to close might also shake the machine. Suggestion: move SHAKE IT's pad button to DPadUp (a one-line change in OfficeGames' `PAD_KEYS`), or have the panel sink B.
* **The prompt rings are sized from the screen.** On a 390-tall phone, three stacked rings span about 3 × 0.7 × 4 × 36 px ≈ 300 px. Look at it on her phone. If it is too wide, `STACK_STEP` 0.6 is the knob.

**Tests** (`src/server/Dev/Tests/Purchases.luau`, "VENDING (2026-10-21)"):
* the `hostsFloor` rule, and that it is true in Studio;
* BROWSE's copy;
* for every machine: the jelly on F, shake on R, lift on E, the jelly's pad button not X, jelly and shake AlwaysShow with stack orders 2 and 3;
* no dead "ProximityPrompt" on the machine.

**Studio checks**
1. In Play, walk up to the machine. BROWSE (E) and TAKE A JELLY (F) should stand side by side, BROWSE on the left.
2. Emulate a phone (Device: iPhone). Both rings should show, and tapping BROWSE should open the panel.
3. Stick a snack (shake path). SHAKE IT should be a third ring.
4. Tip the machine (dev panel "THE SHAKE: TIP IT ON ME"). Only LIFT IT should show. Stand the machine up and BROWSE should come back.
5. Press a free snack and see it drop. The Robux row should read STUDIO: FREE.

---

## 2. A full hotbar never refuses: it goes IN THE BAG

**Cause.**
* `Inventory.give` refused a 4th distinct thing ("HOTBAR FULL") unless the giver passed `overflow = "bag"`.
* The basketball, the putter, the station's cigar and cider and the lent tools did not pass it.
* The bag's TAKE OUT into a full hotbar said "Put something in the bag first."
* `Stations` pre-checked `canTake` and refused.

**Fix** (`src/server/Services/Inventory.luau`):
* `:599`: a give into a full hotbar is **never refused**.
  * If the give asks to **equip** (the putter, TAKE A BALL, the station's borrowed cigar or cider, a bought snack), it **swaps**: the stack in the hand goes into the bag (or, with an empty hand, the highest slot's stack), and the new thing takes that slot, in the hand.
  * Otherwise the new thing goes in the bag.
  * Only `overflow = "refuse"` (or `Config.HOTBAR.AUTO_BAG = false`) gives the old refusal back.
* `:423`: the pure rule `Inventory.pickDisplaced(slots, heldKey, away, forKey)` picks what to move. It never takes a slot held for something that is away (`Inventory.hold`: the basketball in the air). `makeRoom` moves the whole stack, the same way PUT AWAY does.
* `:573`: something that is already in the bag, wanted in the hand, comes out with the same swap.
* `:782`: **TAKE OUT** into a full hotbar swaps the same way.
* `:305`: the toast is `{ kind = "toast", style = "bag", head = "IN THE BAG", sub = <the thing's name> }`. The bag list is re-sent, so the **BAG badge** count updates. `Inventory._lastToast(plr)` exists for the tests.
* `src/client/Hotbar.client.luau:434`: the new small **IN THE BAG chip**, dark glass over the BAG key with the item's name, about 2 s. The badge pops when it appears. The big HOTBAR FULL card is only used for a refusal now.
* `Services/Stations.luau:219`: the `canTake` refusal only runs with AUTO_BAG off.
* `Services/Interactables.luau:2967`: TAKE A BALL is `equip = true`, so the ball lands in the hand.
* **Golf** is unchanged (`Golf._givePutter` is already `equip`), so the putter swaps in. Golf files were not touched.

**The basketball's slot hold still works.**
* A held slot counts as used.
* `pickDisplaced` skips it.
* The pass back still lands in its own slot (the `heldSlot` path is unchanged).

**Tests** (`src/server/Dev/Tests/Hotbar.luau`):
* the cap (a 4th goes in the bag, with the toast and the bag count; `refuse` still refuses);
* the held slot (a 4th goes in the bag, and an equip-swap never takes the kept slot);
* TAKE OUT swaps (the held one first);
* the station lends into a full hotbar;
* a bought snack goes to the hand;
* `pickDisplaced`;
* TAKE A BALL with a full hotbar.

**Studio checks**
1. Carry 3 things and press TAKE A BALL. The ball should be in the hand, the held thing in the bag, the chip should read IN THE BAG · <name>, and the badge should go +1.
2. Shoot. The slot should stay kept (faded) and the ball should come back to it.
3. Open the bag, TAKE OUT with 3 carried: it should swap.
4. Pick up a 4th unequipped thing (a lent tool with `overflow` unset). It should go in the bag.

---

## 3. The basketball: deep shots instead of TOO FAR

**Cause.**
* `Defs.hoopPick` refused any rim past `MAX_RANGE` (48) with "far", so the client flashed TOO FAR.
* The green window also stopped shrinking at `FAR_DIST` (40).

**Fix** (`src/shared/InteractDefs.luau:458`):
* **New functions.** `hoopHardRange()` is `DEEP_RANGE` (96, the room's cap). `hoopDeepK(dist)` is 0 inside MAX_RANGE and 1 at DEEP_RANGE.
* **The shrink.** Past MAX_RANGE:
  * the green half-width falls to `GREEN_HALF_DEEP` 0.008 s (16 ms, about one frame at 60 fps: "super duper small", still possible);
  * `hoopGoodMult` falls from 2.5 to `GOOD_MULT_DEEP` 1.6;
  * a GOOD release's make chance falls to `GOOD_MAKE_DEEP` 0.08 (`:556`).
* **Inside 48 studs nothing changed.**
* `hoopPick` (`:588`) now caps at the hard range. A clear look at the rim is still required ("sight"), so walls and the room still limit the shot.
* `client/HoopShot.client.luau`: the bands are drawn with `Defs.hoopGoodMult(dist)` (`:408`), so the client's good band matches the server's. The hint reads `NN STUDS · DEEP · TINY WINDOW` (`:696`).
* `Services/Interactables.luau:3037/:3140`: the away record carries the shot's distance. The ball's return reach is now `max(RETURN_MAX_DIST, dist + 15)`. Before this, a deep shot's ball (resting under the rim, more than 60 studs from a shooter who never moved) would never have come back.

**Config:** `Config.INTERACT.HOOP.SHOT.DEEP_RANGE = 96`, `GREEN_HALF_DEEP = 0.008`, `GOOD_MULT_DEEP = 1.6`, `GOOD_MAKE_DEEP = 0.08`.

**Tests** (`src/server/Dev/Tests/Hoop.luau`):
* updated: the window test (to 160 studs, and the deep floor), the pick test (deep is accepted; past the hard cap is "far"; deep and blocked is "sight"), and the refused-shot test (it now also shrinks DEEP_RANGE);
* new "DEEP": deepK, the shrinking green and good band, never widening, a green still swishes from mid-deep and from DEEP_RANGE, a MAX_RANGE green is not PERFECT deep, and a deep GOOD rattles in less;
* new "DEEP" server: with test ranges (MAX 6, DEEP 30, RETURN 5), a 12-stud shot is taken, the away record carries the distance, and the ball comes back.

**Studio checks**
1. Stand 60 studs from the hoop with a clear look. The hint should read DEEP · TINY WINDOW and the meter's green should be a sliver.
2. A green release should swish.
3. The ball should come back.
4. Behind a wall: NO CLEAR LOOK. Past 96 studs: TOO FAR.

---

## 4. GRR MONDAYS: the bear chases her live position (and every other "go to the player" NPC)

**Cause.**
* The bear planned one path to where she stood (`_standOff` around her root) and glided the whole path, then looked again, up to 4 times. So he went to where she was when the event started, then to later stale spots.
* The firefighter and the officer walked two legs of a path to an old spot before looking again.
* The HR rep, the ghost and the briefcase collector planned exactly once.

**Fix:** a new `src/server/Services/Chase.luau`, `Chase.run(sp, m, opts)`.
* It walks the caller's own `move` (the bear's `_glide`, a rig's `_walkPath`).
* Every `CHECK_EVERY` (0.3 s) it reads her **live** position:
  * if she is in reach, it stops;
  * if she has moved `DRIFT` (2.5 studs) from the leg's goal, it **stops the leg and re-plans from where it is**, so it never finishes a walk to an old spot;
  * if there is no stand-off spot near her, it tries again, and after `MAX_FAILS` (3) gives up as "unreachable";
  * if she is gone, the result is "gone"; at `DEADLINE` it is "timeout"; when the scene ends it is "dead".
* A Humanoid rig is always told to stop where it stands.
* Config: `Config.CHASE`.

Where it is used:

| NPC | File:line | Before | Give-up |
|---|---|---|---|
| THE BEAR (GRR MONDAYS) | `OfficeComedy.luau:832` | 4 whole paths to stale spots | photographs from where he stopped (`rec.chaseWhy`) |
| Firefighter (fire drill) | `OfficeDrills.luau:673` | 2 legs per look | leaves (unchanged check) |
| HR rep | `OfficeDrills.luau:1056` | one path, once | leaves (unchanged check) |
| Compliance officer (cuffs) | `SetPiecesMemes.luau:309` | 2 legs per look | `rec.why` "no path" / "deadline", as before |
| The ghost (stands behind you) | `SetPiecesMemes.luau:1149` | one path to "behind her", once | re-plans up to `GHOST_REPLANS` (4) when she drifts |
| Briefcase collector (THE BRIEFCASE) | `OfficeGames.luau:1825` | one path to the holder's old spot | goes back down; the case stays |

**Checked and not changed:**
* **The waiter (THE LOBSTER LUNCH, Stunts).** He walks to the owner's DESK, which does not move.
* **The mango waiter.** He walks to a desk spot.
* **The courier and the interns (THE INTERN, MemeTrades).** They go to a desk or a fixed node, not to a player.
* **The SEC visit.** It walks to fixed staging.

**Tests** (`src/server/Dev/Tests/OfficeComedy.luau`, "chase (2026-10-21)"), over a fake set piece:
* she starts 30 studs one way, then steps 30 the other way; the NPC ends near her live spot, **never comes within 15 studs of the old one**, and re-planned;
* unreachable after exactly MAX_FAILS tries;
* "gone" when she leaves; "dead" when the scene ends;
* `Chase.drifted`;
* the wiring exists.

**Studio checks**
1. Fire GRR MONDAYS (dev panel). Once the bear is out of the lift, keep walking around the floor. He should turn and follow, re-planning about every 0.3 s, not go to where you were. `rec.chase.repaths` > 0 on the record.
2. Run THE BRIEFCASE and walk off holding the case. The collector should follow you.
3. Run the HR rep while you walk. He should follow you.

---

## 5. The putt and chair mix-up on mobile

**Cause.**
* No chair has a RIDE or SIT prompt; ChairRide only binds mouse drag and spin buttons *after* you sit.
* The trigger is **touch-sitting**. Every swivel chair's `CHR_VehicleSeat` (2.2 × 2.2, CanTouch) seats anyone whose body brushes it. A desk green sits on the floor right beside the chair. On a phone, lining up a putt with the thumbstick brushes the seat, she sits, and the VehicleSeat then drives ("rides") with that same thumbstick.
* On top of that, on touch `OnePerButton` showed just one prompt. Near a desk, that was often the desk's PC or FLIP THE DESK rather than PUTT.

**Fix.**
* `src/server/Services/Putt.luau:119` **THE SEAT GUARD**, at 5 Hz.
  * **When it guards.** While a player is putting (over a ball), holding a putter, or standing on a green's footprint plus 1.5 studs, every empty seat within 5 studs of them is `Disabled`.
  * **How.** Disabled is the server's own property, so a touch cannot seat her. Each such seat is marked `BSPuttGuard` and given back the moment nobody is guarding.
  * **What it never touches.** An occupied seat (disabling it would throw the sitter out), or a seat something else disabled.
  * **Rule and knobs.** The pure rule is `Putt.guards(info)`. Config: `Config.INTERACT.PUTT.SEAT_GUARD`.
* `Putt.luau:581`: pressing PUTT while seated stands her up first (`SeatSafe`).
* `src/client/Interact.client.luau:626`: the PUTT prompts (the desk green and the golf ball) get `BSPromptPriority` 10 and `BSTouchAlways`.
* `PromptStyle.client.luau:360/420` adds two generic rules:
  * on a touch-first device, `BSTouchAlways` prompts are `AlwaysShow` (on a keyboard they stay OnePerButton, because two AlwaysShow prompts on one key would both fire);
  * a higher `BSPromptPriority` hides any lower ring that overlaps it on screen (and its button), so a tap lands on PUTT, not on the PC or FLIP ring.

**Trade-off.** Standing on a green's footprint blocks the chairs within 5 studs. To sit at your own desk, step off the green first; the guard releases within 0.2 s. A seated player is never guarded, so sitting at the desk and standing up work as before.

**Tests** (`src/server/Dev/Tests/Tester.luau`, "PUTT SEAT GUARD"):
* `Putt.guards`;
* a real tick: a test Seat 3.6 studs from a "putting" player is disabled and marked, a seat 40 studs away is untouched, both are given back when she stops, and a seat someone else disabled is kept disabled.

**Studio checks**
1. Emulate a phone. At a trader desk with a green, walk the thumbstick along the chair while over the ball. She should not sit.
2. Tap PUTT. The ring should always show, and the PC/FLIP ring next to it should hide while they overlap.
3. Step off the green and walk into the chair. She should sit.

---

## 6. The QA corner is Studio-only

**Cause.** In a live server, an authorised developer's own client drew the QUALITY ASSURANCE corner beside the vending machine (`UI/Tester.buildLiveCorner`), with a look-alike green whose prompt ran THE GREEN, NOW. She saw it live and asked why it was there.

**Fix.**
* `src/client/UI/Tester.luau:266`: the client never builds it outside Studio.
* `src/server/Dev/Tester.luau:501`: `Tester.qaAllowed(isStudio)` (pure) gates `buildCorner` (`:513`) and `toQA` (`:558`). In live, the row "TELEPORT TO QUALITY ASSURANCE" stays registered (the PLAYTEST list resolves) but refuses with "Studio-only".
* The tester panel's TRY ON, TAKE OFF, THE GREEN, NOW, the golf rows and the hoop rows are unchanged.

**Tests:** `Tester` "QA (2026-10-21)" checks `qaAllowed(false) == false` and that the tester API is still there.

**Studio check:** the corner still builds in Studio (`[Tester] QUALITY ASSURANCE built`).

**Live check, after the publish:** her own screen should not show the corner.

---

## 7. The cigar and watch room becomes THE SHOWROOM

**Which room.** It is the bank room, the boss's office, in `BrokeStreet_Map.Furnishings`. On the boss's desk: `WCH_WatchBox`, `CGR_CigarBox` (the humidor, x -37.1) and `CHM_IceBucket` (x -42.8), with the briefcase and the cash counter. The humidor and ice bucket already lent one chocolate cigar or one cider a day (Stations); the watch box did nothing.

**Why a showroom.** In Wolf of Wall Street, money is spent in rooms like this: the watch, the cigar, the ice bucket. The game's Cash sink is cosmetics ("sinks = cosmetics"), but cosmetics could only be bought in the MENU place. So the room becomes the firm's boutique, on the floor where the money is made.

I considered other uses (a "boss's office" with a quota pep talk, or a "vault" for the Bank). I rejected them: both touch the run economy or the Bank, and the economy rule is that Cash never becomes Bank.

**What it does** (`src/server/Services/Showroom.luau`, `src/client/Showroom.client.luau`, wired in `Main.server.luau:1756`):
* **LOOK CLOSER (G; pad LB).**
  * The prompt is on each display: THE WATCH BOX (The Watch, Obnoxious Watch, The Ice, The Watch Tray), THE HUMIDOR (the Chocolate Cigar, Your Own Humidor) and THE ICE BUCKET (the Cider, The Ice Bucket). The list is `Config.SHOWROOM.DISPLAYS`.
  * It is AlwaysShow and stacked beside the station's TAKE A CIGAR / BOTTLE, whose prompt now stacks second (`Stations.luau:127`).
* **INSPECT.**
  * The camera eases to a close-up of the display, and is put back exactly on close.
  * The card at the bottom reads THE SHOWROOM · <display>: the name, the price in Cash (or OWNED), and where it goes, with < > to step through the case.
* **TRY ON.** A free, time-limited preview for **everyone**.
  * **The loan.** Worn things use the tester's session-only path, `Wardrobe:lend`: memory only, never saved, never owned, with `BSLoan` on every piece.
  * **When it ends.** It is taken back after `TRY_SECONDS` (45), when she walks 30 studs from the display, on a respawn, or when she leaves.
  * **Clearly marked.** A top chip reads `TRYING ON · THE WATCH · 0:41 · NOT YOURS YET`, and the player carries the attribute `BSTryOn`.
  * **Desk things** (the tray, the humidor, the bucket) are lent to her desk; they show when she sits.
  * **The cigar and the cider** are HOLD ONE, which uses the existing station lend (one a day, back at the bell).
* **BUY.** Press twice (BUY, then CONFIRM $x). This calls `Save:buyCosmetic`, Cash only, the same path as the MENU shop's card. The look is applied at once, and a tool is handed over (`giveOwnedTool`).
  * "Opens the shop at that item" is not possible in GAME, because the shop lives in the MENU place's UI. The card is that item's shop entry instead.
  * The server re-checks every request: the display is real, the item is in that case, and she is within reach.
* **The chocolate cigar is usable** (`src/client/Interact.client.luau:1397/:1708`). Using it is "take a bite": every screen sees the holder's right arm come up to the mouth and back, and a puff of **cocoa powder** (brown dust that falls) comes off the tip. There is no smoke and no lit ember. It stays PG.

**Tests** (`src/server/Dev/Tests/Purchases.luau`, "SHOWROOM (2026-10-21)"):
* `tryMode`;
* every display item is a real Cash cosmetic;
* the prompts are G and AlwaysShow;
* a try from 60 studs and an item not in the case are refused;
* a try at the case is a Wardrobe loan with `BSTryOn`, never owned, with no profile write;
* TAKE OFF clears it;
* a short TRY_SECONDS times out by itself.

**Studio checks**
1. In Play, walk into the bank room. LOOK CLOSER (G) should show beside TAKE A CIGAR (F).
2. Press LOOK CLOSER. The camera should go to a close-up and the card should come up.
3. TRY ON The Watch: it should be on the wrist with the chip. After 45 s, or on walking out, it should go.
4. BUY with enough Cash: it should stay, and the profile should own it.
5. HOLD ONE on the humidor, then use the cigar: the arm should come to the mouth with a brown puff.
6. Check the camera comes back on CLOSE and on Esc.
7. **Her look:** whether G is the right key. The `WCH_WatchBox` prompt's host is the box's biggest part; check that the ring sits sensibly.

---

## 8. QUICK MATCH speed

**Profile (code).**
* **Client.** `MenuController` sent `quickMatch` and kept the PLAY screen until the server's lobby push came back.
* **Server.** `Party:quickMatch` ran its MemoryStore calls one after another:
  * `leave` (an UpdateAsync, only if she was in a lobby);
  * then the registry scan (`GetRangeAsync` of up to 48 records);
  * then one UpdateAsync per lobby tried, with no cap;
  * then `create` (an UpdateAsync).
* **Typical cost.** About 0.1-0.3 s per call, so 0.3-1.2 s typically, and several seconds on a slow MemoryStore minute, all with nothing on screen.
* **Not the cause.** There are no fixed sleeps and no polling in this path. `POLL_INTERVAL` only refreshes lobbies she is already in.

**Fix.**
* `src/server/Services/Party.luau:1756`:
  * the leave and the registry scan run **side by side**;
  * the lobby she is leaving is excluded from the candidates, so she is never put straight back into it;
  * at most `Config.PARTY.QUICK_TRIES` (3) lobbies are tried before she gets her own.
* **Timing lines.** `[Party:timing] unix=… +Xs QUICK MATCH <name>: …` at: request in, left, registry scan answered, each join, and created.
* **Data safety is unchanged.** Every join is still the guarded `Registry:update`. A failed scan falls back exactly as before. FAULT HUNT's "unknown is not gone" (the `get`/poll rules) is untouched.
* **Optimistic UI** (`src/client/MenuController.client.luau:412`):
  * QUICK MATCH opens the **LOBBY screen at once**: her in seat 1, the code `· · · ·`, the status "Finding a desk...".
  * START, READY and the difficulty wait for the real lobby. LEAVE during the wait leaves the real one when it lands.
  * The server's lobby push replaces the placeholder.
  * An error, or no answer in 15 s, puts PLAY back with the message.
  * The client prints `[Party:timing] client QUICK MATCH: real lobby shown after X s`.
  * `UI/Menu.luau` was not edited: the placeholder is an ordinary lobby view.

**Tests** (`src/server/Dev/Tests/Matchmaking.luau`, "QUICK MATCH (2026-10-21)"), over a registry where every call takes 0.3 s:
* quick match takes under 0.78 s (serial was 0.9), and the scan and the leave start together;
* she is not rejoined into the lobby she left;
* the fullest public lobby with room wins;
* no more than QUICK_TRIES refusals before her own lobby.

**Live check, after the publish:** press QUICK MATCH. The LOBBY screen should be instant. Read F9 (Server) for the `QUICK MATCH` lines and F9 (Client) for "real lobby shown after".

---

## Risks

* **Not run.** Nothing here has been run in Studio; the suites are listed at the top.
* **The swap is new behaviour.** An equip give into a full hotbar moves the held thing into the bag. A giver that relied on the old "full" refusal now succeeds. I grepped every `_giveTool` / `Inventory.give` caller, and the only `canTake` refusal was Stations.
* **The seat guard can block a chair.** It disables empty seats within 5 studs of anyone standing on a green. A player wanting the chair beside a green must step off it first.
* **PromptStyle stacking changes every prompt that shares a part** (the vending machine, the humidor and ice bucket, and any others in the map). It needs a visual pass on desktop and on a phone. The focus rule only acts when a prompt has `BSPromptPriority` (PUTT).
* **The Showroom sells cosmetics in GAME.** That is a Cash spend mid-run through `Save:buyCosmetic`, the same safety (autosave and handoff) as the MENU. The preview uses `Wardrobe:lend`, which is now reachable by everyone. It is limited to the configured items and checked for reach, and the previous tester loan of the same kind is replaced while it lasts.
* **The briefcase collector can now give up.** He leaves without the case if she is unreachable for 25 s; before, he walked to a stale spot and took it anyway.
* **The cigar bite moves a local Motor6D C0** on every client. If the Animate script or a pose system also writes that C0, they will fight for 1 s.
* **Two agents shared files.** OfficeGames, Interactables, Stations, Main, ConfigLate and Purchases.client were edited by others today. Each of my edits was an exact-match replace, which refuses on any drift, and was parse-checked after.
