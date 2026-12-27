# Office games (2026-10-15)

Four bits from the shortlist in `docs/notes/ACTIVITIES_PITCH_2026-10-15.md` §5: THE JELLY, THE SHAKE, THE CORNER and THE BRIEFCASE.
**This is code only. None of it has been run in Studio yet**, so the Studio checks at the end are the first real look.
THE CARPET was cut at build time: the office has JumpHeight 0, so nobody can get onto a desk.

Everything sits in one service, `src/server/Services/OfficeGames.luau`, built in the MemeTrades mould:
- The Fortune rows are `quiet`. Fortune telegraphs them and rolls them through the EventDirector, and this service draws the named beats.
- No new remotes and no uploads. Beats are MarketEvent packets:
  - **THE FIRM:** a phone push.
  - **THE FLOOR:** goes into the phone's MESSAGES with a badge.
  - **toast:** the actor's own one-liner.
  - THE CORNER's TV uses the `SetPiece` remote with `kind = "screensaver"`.
- No gold in any of the four. The copy is deadpan, with no exclamation marks; the tests check this.

## 1. THE JELLY (activity, plus the solo prank row PRANK_JELLY)

**The gag:** somebody's desk phone is set in a block of lime jelly, and then it rings.

**How it plays:**
- **Take one:** at the vending machine, **TAKE A JELLY** (F, hold 0.4 s). You get one per player per trading day. A translucent lime block is welded under your right hand, and you get the toast "A JELLY. Lime." If it's still unused after 60 s, it goes: "YOU PUT THE JELLY DOWN SOMEWHERE."
- **Set it:** while you hold one, every desk phone shows **PUT THE PHONE IN IT** (F, hold 0.8 s). Only holders see this prompt.
  - The phone gets a `JLY_Jelly` block: Glass, lime, Transparency 0.35, sized to the phone's box plus PAD, with its bottom flush with the phone's base.
  - The phone model gets `BSJellied`. At most 2 phones can be jellied at once.
  - A THE FLOOR line names who did it, and the line depends on who it was (see the copy in the pitch).
- **The ring:** DeskCalls weights a jellied phone `RING_BIAS` (4) in its pick. Each ring logs "THE PHONE IN THE JELLY IS RINGING" (THE FLOOR). On every ring the client wobbles the jelly (Size × 1.06 / 0.92 / 1.06 and back with a Back ease), keeping its bottom on the desk.
- **Answering:** the phone's normal ANSWER prompt is hidden. **DIG IT OUT** (E, hold 1.8 s) breaks the jelly into 6 lime cubes on the desk top, which stay until the bell. Then the normal call card opens. A plain answer press on a jellied phone is swallowed. Unanswered means the normal missed call, plus "THE PHONE IN THE JELLY RANG OUT".
- **Solo:** PRANK_JELLY, a colour row (tier 0, `once`, quiet).
  - Telegraph: "AN INTERN IS COMING UP IN THE LIFT WITH A BOWL".
  - An intern comes up in the lift carrying a jelly, walks to a trader's desk and sets the phone: "[B]'S PHONE IS IN JELLY. The intern has gone back down."
  - That phone rings 15–25 s later.
- **The bell:** every jelly, held jelly, cube and attribute is removed, and the prompts go off. Leaving or respawning also drops a held jelly.

## 2. THE SHAKE (activity)

**The gag:** the snack is stuck. You shake the machine.

**How it plays:**
- 15% of free vends stick. The snack hangs anchored behind the glass, 1.6 studs above the flap, and the vender gets the toast "IT IS STUCK."
- **SHAKE IT** (R, no hold, 0.45 s cooldown per player) rocks the machine ±3° about its front-bottom edge.
  - The tip is rolled first, from the 3rd shake: 10%, or 4% while lucky.
  - Then the drop: 22%, or 35% while lucky.
  - A dropped snack falls out of the flap and joins the normal EAT IT snacks.
- **The tip:** the machine falls 82° forward about its front-bottom edge in 0.45 s.
  - Its parts go into the `BS_Actors` collision group, so nobody is trapped.
  - Anyone within 6 studs in front is ragdolled (`Bodies:ragdoll`, 3.5 s, pushed outward).
  - BROWSE and TAKE A JELLY go off, and an open vending panel closes.
  - THE FLOOR line is "THE VENDING MACHINE HAS FALLEN ON [NAME]. The snack is fine.", or "...HAS FALLEN OVER. Nobody was under it. This time."
- **LIFT IT** (E): one player holds it for 4 s, or two players each hold 1 s within 1.5 s of each other. It tweens back up over 0.6 s.
  - Half the time the snack is still stuck. Otherwise it drops.
  - If nobody lifts it, it stands itself up after 20 s (was 45: while it is down there is no BROWSE).
- A snack that never drops is removed after 90 s, with the toast "IT LIVES THERE NOW."
- **The bell:** the machine goes back to its exact saved pivot, the prompts are restored, and the stuck snack goes.

## 3. THE CORNER (Fortune blessing, quiet, tier 0)

**The gag:** the office TV goes to the bouncing screensaver logo, and the floor watches to see if it hits the corner.

**How it plays:**
- **Telegraph** (THE FIRM): "THE TV HAS GONE TO THE SCREENSAVER".
- **Land:** the server decides first: hit at `CHANCE`, 0.35. `shared/Screensaver.luau` plans the path and every TV draws the same one in Scale.
  - The STONK STREET wordmark is text, so there's no image. It changes colour on every wall, with no gold.
  - THE FIRM push says "IT IS GOING TO HIT THE CORNER. Everybody is watching the TV."
- **A hit:** the logo's corner touches a screen corner exactly at `hitAt` (13–19 s), then three white flashes, a 1.5 s hold, and the TVs cut back. The firm gets `LUCK` (45 s) of the bull's luck through `fortune:addLuck`, which feeds TEXT FROM A, BUY THE DIP, VERA, GG EZ and THE SHAKE. THE FIRM push: "IT HIT THE CORNER. Everybody is lucky for 45 seconds."
- **A miss:** it misses by a hair twice, 0.025 of the screen each time, about 5–8 s apart. Then a THE FLOOR line: "IT DID NOT HIT THE CORNER. It was very close. Nobody is talking about it." Nothing else changes.
- **How the path is planned:** the path is a straight line in the unfolded plane, aimed past two lattice corners at ±d. The maths was checked on 200 seeds: every hit lands exactly, every miss comes no closer than 0.025, and every miss passes twice.
- **Variety:**
  - It never rolls on a day THROWBACK fired or a TRAMP broadcast aired.
  - If the TV is busy (throwback card, podium, bulletin), the land waits up to 12 s for it.
  - **The bell:** `clearFx` and `screensaverEnd` hide it, and no luck is added after the bell.

## 4. THE BRIEFCASE (Fortune curse, quiet, tier 1)

**The gag:** a briefcase on a desk; the lift is coming for it. Somebody has to be holding it when the doors open, and holding it gets you noticed.

**How it plays:**
- **Telegraph** (THE FIRM): "THERE IS A BRIEFCASE ON A DESK. NOBODY KNOWS WHOSE IT IS".
- **Land:**
  - The case is `BRF_Briefcase` from PropLibrary; if that's missing it falls back to `BAG_MeshBag`, and if both are missing the row never rolls.
  - It's scaled to 1.7 studs long and stood upright (it is an open case of cash, lid up) on a clear patch (SetPieces' `_deskSpot`) of a random trader's desk. The desks are usually full, so it then stands on the floor beside that trader's chair.
  - **PICK IT UP** (E, hold 0.3 s).
  - THE FIRM push: "THE LIFT IS COMING FOR THE BRIEFCASE. Somebody has to be holding it at the doors. Holding it gets noticed."
  - The lift comes 16–28 s later, and nobody is told when.
- **Holding:**
  - The case is carried open in front of the body at the belt (welded to the root), handle towards the holder. You walk at 0.8×.
  - Every 0.5 s, `heat:accrue(0.35, "BRIEFCASE", holder)` books Heat in your name, so the arrest picks the biggest contributor.
  - The holder sees **PUT IT DOWN** (hold 0.2 s), which drops it at their feet. Anyone else within 6 studs sees **TAKE IT** (hold 0.6 s).
  - The case drops automatically if the holder dies, sits, is ragdolled, crawls, is anchored (staged), leaves or respawns.
  - The THE FLOOR lines are rate-limited to one every 3 s.
- **At the doors** (silent: SetPieces' `_visitor`, never the ding):
  - **The holder is within 12 studs of the lift:** the firm is paid `PAY × quota` (6%) once, in the holder's name: "THE BRIEFCASE HAS GONE TO SWITZERLAND. +$X". The courier comes out of the lift, takes it from them and goes back down.
  - **Otherwise:** the SEC agent comes out, walks to the case and takes it.
    - If someone has held it, the last holder is charged `SEC_HEAT` (18): "It has [NAME]'s fingerprints on it."
    - If nobody touched it, the firm is charged `UNTOUCHED_HEAT` (10) with no contributor.
- **Guards:**
  - It never rolls on a day THE WIRE fired, and THE WIRE never rolls on a briefcase day (a mirror hook on `WIRE`).
  - It needs a trader on the floor and at least 35 s of the day left.
  - An arrest that starts mid-window removes the case quietly: nothing is paid or charged.
- **The bell:** the case is removed, the walk speed restored, and nothing is paid or charged. Heat accrued so far stays.

## How to fire them in Studio

**Dev panel:**
- **PLAYTEST tab:** the section **10 · OFFICE GAMES** lists every one in order.
- **EVENTS tab:**
  - `office.jellyMe`
  - `office.jellyNearest`
  - `office.ringJelly`
  - `office.stickNext`
  - `office.tipNow`
  - `office.standUp`
  - `office.cornerHit` / `office.cornerMiss`, which force the outcome
  - `office.briefcaseFast`, which brings the lift 8 s after the land
  - `office.briefcaseToMe`
- **Auto-listed rows:** FORTUNE · BLESSINGS **THE CORNER**, FORTUNE · CURSES **THE BRIEFCASE**, and COLOUR **THE JELLY**.
- Everything except the vending ones needs a trading day.

**BS_Debug:**
```lua
local h = game:GetService("ServerStorage").BS_Debug
h:Invoke("fortune", "trigger", "THE_CORNER")
h:Invoke("fortune", "trigger", "THE_BRIEFCASE")
h:Invoke("fortune", "trigger", "PRANK_JELLY")
h:Invoke("officeGames", "__get", "lastJelly")    -- slot, by, victim, rings, dug, cubes, box/phoneBox
h:Invoke("officeGames", "__get", "lastShake")    -- stuck, events (each shake's odds and outcome), tipped, lifted
h:Invoke("officeGames", "__get", "lastCorner")   -- hit, seed, plan, result, luck
h:Invoke("officeGames", "__get", "lastCase")     -- liftAt, holder, lastHolder, heat, result, paid, charged
h:Invoke("tests", "run", "OfficeGames")
```

## Tunable knobs (`src/shared/ConfigLate.luau`, the OFFICE GAMES block at the end)

| Knob | Default | What it does |
|---|---|---|
| `JELLY.PER_DAY` | 1 | Jellies per player per trading day. |
| `JELLY.TAKE_HOLD / SET_HOLD / DIG_HOLD` | 0.4 / 0.8 / 1.8 | The three holds. |
| `JELLY.HELD_SECONDS` | 60 | How long an unused jelly lasts. |
| `JELLY.MAX_JELLIED` | 2 | Phones in jelly at once. |
| `JELLY.RING_BIAS` | 4 | A jellied phone's weight in the ring pick. |
| `JELLY.FORCE_RING` | {15, 25} | When the prank row's phone rings. |
| `JELLY.COLOUR / TRANSPARENCY / REFLECTANCE / PAD` | lime / 0.35 / 0.05 / (0.3, 0.8, 0.3) | The block, round the phone without its cords, down to the desk top (§17 of the handoff). |
| `JELLY.WOBBLE` | {1.06, 0.92, 0.09, 0.14} | XZ scale, Y scale, out s, back s. |
| `JELLY.CUBES / CUBE` | 6 / 0.3 | What's left on the desk after the dig. |
| `SHAKE.STUCK_CHANCE` | 0.15 | Share of free vends that stick. |
| `SHAKE.STUCK_RISE / STUCK_INSET` | 1.6 / 0.35 | Where the stuck snack hangs. |
| `SHAKE.DROP_CHANCE / DROP_LUCKY` | 0.22 / 0.35 | Drop odds per shake. |
| `SHAKE.TIP_AFTER / TIP_CHANCE / TIP_LUCKY` | 3 / 0.10 / 0.04 | Tip odds per shake. |
| `SHAKE.ROCK_DEG / ROCK_TIME` | 3 / 0.08 | The rock. |
| `SHAKE.TIP_DEG / TIP_TIME / RAGDOLL_SECONDS / UNDER_RADIUS` | 82 / 0.45 / 3.5 / 6 | The fall. |
| `SHAKE.LIFT_SOLO / LIFT_PAIR / PAIR_WINDOW / LIFT_TIME` | 4 / 1.0 / 1.5 / 0.6 | The lift. |
| `SHAKE.STILL_STUCK / DOWN_MAX / STUCK_TIMEOUT` | 0.5 / 20 / 90 | After the lift, and the fallbacks. DOWN_MAX was 45: down means no BROWSE. |
| `CORNER.CHANCE` | 0.35 | Chance of a hit. |
| `CORNER.SECONDS / HIT_AT` | 24 / {13, 19} | The window. |
| `CORNER.LW / LH / SPEED` | 0.26 / 0.12 / {0.17, 0.12} | The wordmark and its pace, in screen fractions. |
| `CORNER.NEAR_MISS` | 0.025 | How close a miss gets. |
| `CORNER.LUCK` | 45 | Seconds of luck on a hit. |
| `CORNER.TV_WAIT / COLOURS / TEXT` | 12 / five colours / "STONK STREET" | |
| `BRIEFCASE.LIFT_AT` | {16, 28} | When the lift comes. |
| `BRIEFCASE.HEAT_PER_SEC` | 0.7 | Heat per second while held (about 20 for a full hold). |
| `BRIEFCASE.PAY` | 0.06 | Share of quota paid at the doors. |
| `BRIEFCASE.WALK_MULT` | 0.8 | Walk speed while holding. |
| `BRIEFCASE.LIFT_RADIUS / TAKE_RADIUS` | 12 / 6 | |
| `BRIEFCASE.SEC_HEAT / UNTOUCHED_HEAT` | 18 / 10 | The SEC charges. |
| `BRIEFCASE.LENGTH` | 1.7 | The case's longest side, in studs. |
| `BRIEFCASE.MIN_LEFT / LINE_GAP / FAST_LIFT` | 35 / 3 / 8 | |
| `SOUNDS.*` | id 0 (silent) | The slots JELLY_TAKE, JELLY_SET, JELLY_DIG, SHAKE and TIP, with volume and trim, for when she picks clips. |
| Row `weight` (THE_CORNER, THE_BRIEFCASE) | 1 | |
| `EVENT_TIERS` | 0 / 1 / 0 | THE_CORNER / THE_BRIEFCASE / PRANK_JELLY. |
| `EVENT_DIRECTOR.SECONDS` | 28 / 36 / 30 | THE_CORNER / THE_BRIEFCASE / PRANK_JELLY. |
| `EVENT_DIRECTOR.WILD.PRANK_JELLY` | 1 | |

## Files

**New:**
- `src/server/Services/OfficeGames.luau`: all four bodies, the prompts and the dev actions.
- `src/shared/Screensaver.luau`: THE CORNER's path maths, pure.
- `src/client/OfficeGames.client.luau`: who sees which prompt, the jelly wobble, the phone's own prompt hidden while jellied, and BROWSE off while the machine is down.
- `src/client/UI/Screensaver.luau`: the TV overlay.
- `src/server/Dev/Tests/OfficeGames.luau`: the suite, 25 tests.

**Edited:**
- `src/server/Services/Interactables.luau`: two hook lines in `_vend`, plus `setVendHooks` and `adoptSnack`. The phone's answer handler is wrapped from outside, not edited.
- `src/server/Services/DeskCalls.luau`: `setSlotWeight`, `ringSoon`, `ringNow`, `onRingEvent`, and the `missed` log.
- `src/client/WallDisplays.client.luau`: routes `screensaver` and `screensaverEnd`; `clearFx` hides it.
- `src/client/Purchases.client.luau`: an open vending panel closes, and BROWSE stays off, while `BSVendDown` is set.
- `src/server/Main.server.luau`: the guarded OFFICE GAMES block after MEME TRADES (`svc.officeGames`).
- `src/server/Services/DevPanel.luau`: the PLAYTEST section **10 · OFFICE GAMES**.
- `src/shared/ConfigLate.luau`: the OFFICE GAMES block before the final `end`.
- `docs/notes/ACTIVITIES_PITCH_2026-10-15.md`: THE CARPET is marked as cut.

**Where it departs from the pitch:**
- InteractDefs was off-limits during this build, so the prompts are built on the server and gated by attributes, not tagged through InteractDefs.
- The jelly is Transparency 0.35, not 0.3, so the phone reads through it.
- The sound slots live in `OFFICE_GAMES.SOUNDS`, not SOUND_BANK. An id-0 bank entry could trip the Sounds suite.
- The lift's floor indicator for THE BRIEFCASE was optional and isn't built.

## Studio checks (in this order)

1. Run `h:Invoke("tests", "run", "OfficeGames")` in Play, with a character. Most tests need one; without it they skip and say why.
2. **The jelly:**
   - Does the phone read through the lime block? Is the block on the desk and not in it?
   - Does the held jelly sit under the hand rather than inside the arm?
   - Is the wobble visible from the next desk?
   - Do the 6 cubes sit on the desk top, clear of the keyboard and monitor? They're placed in a ring around the phone without an overlap check.
3. **The phone prompt:** with a jelly on a ringing phone, only DIG IT OUT shows. Interact.client's ANSWER is hidden by OfficeGames.client every 0.25 s, so check it doesn't flicker.
4. **The vending machine:**
   - Is the stuck snack visible behind the glass on the real mesh? `STUCK_RISE` and `STUCK_INSET` were set for the Parts placeholder's measurements. The `shake stuck` test only checks the snack is inside the bounding box.
   - Do the 3° rock and the 82° tip turn about the front-bottom edge, so the machine doesn't sink through the floor?
   - Does the map's `VM_VendingMachine` move as one piece under `PivotTo`? If any part is welded to the floor, it won't.
   - With the machine down, is BROWSE gone?
5. **The prompt keys** on the machine: BROWSE is E, TAKE A JELLY is F, SHAKE IT is R, and LIFT IT is E (only while the machine is down). Check they don't hide each other on a gamepad (X / Y / B).
6. **The briefcase:**
   - Which way up is the `BRF_Briefcase` mesh? "Flat" and "handle up" are guessed from its box (thinnest side down; carried on its edge), so the handle may end up at the bottom or the side.
   - Is it clear of the monitor? The `case prop` test logs every overlap.
   - Is `BRF_Briefcase` actually in PropLibrary? The test log names whichever mesh was used.
7. **THE CORNER:**
   - Look at a TV for a whole hit and a whole miss (`office.cornerHit` / `office.cornerMiss`). Does the wordmark fit the 0.26 × 0.12 box at the TV's aspect?
   - Watch the colour change at each wall.
   - Check the throwback card and the podium still work afterwards.
8. **Two players:** the briefcase hot potato (TAKE IT shows only for the other player; PUT IT DOWN only for the holder), and the two-person LIFT IT.
