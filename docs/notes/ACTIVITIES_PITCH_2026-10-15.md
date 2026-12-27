# Activities and events pitch (2026-10-15)

This is research and design only. No code, Config or place was changed. Nothing here needs an upload.
The brief: add more fun activities and events in the office vibe. Office-sitcom homages are welcome. It must be funny and fit Wolf of Wall Street.
She won't review the pitches, so this doc makes the calls: 14 pitches, a hard critique, a shortlist of 5 with build specs, and the cuts.

**Shortlist:**
- THE JELLY: activity, M
- THE SHAKE: activity, S
- THE CORNER: event, S
- THE BRIEFCASE: event, M
- ~~THE CARPET: event, S~~ **CUT 2026-10-15** at build time: the office has JumpHeight 0, so nobody can get onto a desk.

The other four are built: see `docs/notes/OFFICE_GAMES_2026-10-15.md`.

---

## 1. What already exists (so nothing is duplicated)

Sources: Config / ConfigLate (FORTUNE_EVENTS, COLOUR_EVENTS, PRANKS, the shop rows), the header blocks of every event service, InteractDefs, docs/notes/EVENTS_2026-10-15.md and docs/notes/MEMES_2026_09.md.

**Fortune blessings:**
- BONUS WIRE (CLIENT_TIP)
- FEE HOLIDAY
- GOLDEN PARACHUTE
- HOT HAND, whose body is THE CHEST THUMP
- PAPERWORK MIRACLE (LOST_FILE)
- THE WIRE: the courier in a coat that doesn't fit, which costs Heat either way
- SELL ME THIS PEN
- THE COFFEE RUN
- DIAMOND HANDS

**Fortune curses:**
- SEC IN THE LOBBY
- THE YACHT BILL
- MARGIN HIKE
- FAT FINGER
- NOISE COPS
- FORTY PIZZAS
- THE MONEY GUN (it fires by itself)
- THE BATHROOM
- TEXT FROM A (UNKNOWN NUMBER)
- BUY THE DIP

**Market events:** FLASH CRASH, SHORT SQUEEZE, RATE SHOCK, WHALE BUY, OUTAGE, RUG PULL, BULL RUN, POLYESTER RALLY and COSTUME SEASON (the banana).

**Colour scenes (SetPieces):**
- THE INTERNS
- THE CHAIR (an intern in your chair)
- THE CHIMP and THE CHIMP returning
- THE BAND (the chimps)
- THE POOL PARTY (the floor under water)
- THE GOLDFISH (GERALD)
- THE BULL (in sunglasses)
- THE WET FLOOR
- TROUSERS
- THE LIGHTS
- THE BULL SITTER
- THE SPRINKLER
- LOW GRAVITY
- Visitors: the SEC agent, the noise cops, the TRAMP broadcast on the TV

**Pranks:**
- CASUAL FRIDAY (the costume pool)
- THE TAIL
- CLOWN SHOES
- LAUNDRY DAY
- THE GOBLIN on the bull
- DEMOTED
- THE BALLOON ("SORRY FOR YOUR LOSS")
- LONG AND NARROW
- THE PYJAMAS
- THE NEW HEAD
- LIQUIDATION FACE
- the morning CHAIN and BIG HEAD
- MORNING DEBRIEF

**Meme scenes (SetPiecesMemes):** THE CUFFS, THE RACCOON (SHOO), THINGS TO SAY (the mentor's flipchart), SPOOKY SEASON (the ghost intern), and WHAT I LOOKED LIKE WHEN (THROWBACK, on the TV).

**Office comedy (unannounced):** GRR MONDAYS (the printer's white-out, the bear, FACEPLATE), ANOTHER MANGO and REPLY ALL.

**Office drills (unannounced):** FIRE DRILL (the firefighter carry), THE HR MEETING (the glass room, a sticker) and THE ELEVATOR ("Good talk.").

**Spectacle:** THE MONEY PILE (the forklift), THE ASSEMBLE SHOT and THE GROUP PHOTO (the worst trade, the gallery wall).

**Bodies:**
- RAGDOLL and DRAG (two interns, the lift)
- BULLET TIME
- THE CRAWL (an expired energy drink from the vending machine)
- THE SNEEZE, with the desk flipping on its own

**Mechanics:**
- GG FRICKING EZ (the jinx and the crown)
- BOSS FIGHT (MARGIN CALL)
- IT'S ME, VERA (three tips a day)
- THE CHEST THUMP
- PASS_CHANT emotes (thump, hum, desk drum, bell)

**Other systems:**
- DeskCalls: about 200 scripts across TIP, PITCH, FAVOR, WARNING and WILDCARD.
- Heat ladder: WATCHED, INVESTIGATED, SURROUNDED and DANGER; then the ding, the cuffs, jail, bail and the FBI boat.
- The leaving-do party.
- Payday.

**Stunts:**
- Confetti Cannon, Entourage, Lobster Lunch, PA Announcement
- Screenshot, Jet Set, Rental, Boxes, Course, Followers, Party
- The Edit, The Glow Up, The Snap, Money Belt, The Pump, The Burn

**Activities on the floor (Interactables and others):**
- Money gun, cash counter, newspaper
- The hoop (v2 meter, streak board)
- The shredder (a little less Heat)
- Desk flip
- The vending machine (free: can, crisps, bar), and eating the snack
- Cigar, cider
- Desk phone: slam, or answer a ringing call
- Bull rub (luck)
- Chair ride and spin
- The lift
- The shady stall, desk perks, wardrobe
- The putting green: a bought floor prop. It is decoration only; you can't putt.
- Robux products: Bell, Round, Rain, Band, Snack

**Patterns already used, so new ideas must not repeat them:**
- "Your worst trade, framed or captioned": GROUP PHOTO, THROWBACK.
- "A tip that is right about half the time": TEXT FROM A, VERA, desk-call TIP.
- "One weak link costs everyone": DIAMOND HANDS.
- "A suit walks the desks": SEC agent.
- "A holiday a month early": SPOOKY SEASON.
- "Smuggled cash plus Heat": THE WIRE, MONEY BELT.

## 2. What she likes, and her rules

- **Hits:** TEXT FROM A (a meme as a mechanic: a two-sided bet, with the bull as luck) and THE GLOW UP (an elaborate, straight-faced visual bit).
- **Also liked:** MONEY BELT, THE PUMP, THE CRAWL, RAGDOLL, GROUP PHOTO and BOSS FIGHT. She favours slapstick, humiliation in front of friends, jinx mechanics and whole-room bits.
- **Said no to:** THE STARE (NPCs staring) and FANUM TAX. She called the first pitch list weak.
- **Rules:**
  - PG-13, deadpan copy, no exclamation marks.
  - Gold stays rare.
  - Never tobacco, alcohol, drugs or weapons in any visual.
  - No gambling imagery.
  - No real people's likenesses or names.
  - No copyrighted character names or quotes. Homages and archetypes are fine.
  - Toilet humour is welcome.
  - Hero props come from Blender, never Parts. A Parts prop reads as bad to her, unless the object really is a box.
  - No offset-sized world billboards.
- **Assets:** only meshes already in `ServerStorage.PropLibrary`. That means the ~162 models the 10-15 audit counted, the same list as `assets/export`. Otherwise use NPC acting, text, lighting or existing props.

## 3. The 14 pitches

Sizes: S is about a day, M two or three, L more.
"(a)" is an activity you can do any time; "(b)" is an event the director rolls.

### 1. THE JELLY (a), with a solo event
- **Gag:** the oldest office prank there is. Somebody's desk phone is set in a block of lime jelly, and then it rings.
- **Plays:**
  - Take a jelly from the vending machine (one per player per day) and walk across the floor holding it, in front of everyone.
  - At any desk phone: PUT THE PHONE IN IT. That phone is now inside a wobbling lime cube.
  - The next desk call prefers that phone. The jelly wobbles in time with every ring.
  - Answering takes DIG IT OUT, a 1.8 s hold, before the call card. Too slow and the call is missed.
  - Solo: a prank row has an intern come up in the lift and do it to you.
- **Changes:** the real call flow (a missed call means no tip, pitch or favour). Otherwise cosmetic.
- **Fit:** strong in co-op, with revenge pranks. Solo works through the intern.
- **Assets:** PHN_DeskPhone (in the place). The jelly is a translucent lime Glass block, and a jelly mould really is a box, so Parts are honest here.
- **Size:** M

### 2. THE SHAKE (a)
- **Gag:** the snack is stuck. Everybody knows what happens if you shake a vending machine.
- **Plays:**
  - 15% of free vends stick.
  - SHAKE IT rocks the machine. Each shake has a chance to drop the snack, and after the third shake a chance to tip.
  - A tip lands the machine on the shaker (a real ragdoll) and blocks the floor's only vending machine.
  - LIFT IT takes two players for 1 s, or one player for 4 s. Half the time the snack is still stuck after that.
  - The bull's luck helps the drop and lowers the tip chance.
- **Changes:** slapstick. Vending is blocked while the machine is down. The bull (luck) matters.
- **Fit:** solo works. Co-op adds the two-person lift and the humiliation.
- **Assets:** the vending machine (VM_VendingMachine, already on the map) and the existing snacks. Bodies:ragdoll already exists.
- **Size:** S

### 3. THE PAPER PLANE (a)
- **Gag:** trading floors are knee-deep in paper. Fold a trade slip into a plane and throw it at a colleague's head.
- **Plays:** aim and throw. A plane that lands on a desk delivers a preset memo (SELL / HOLD / LOOK AT BNN / WHO TOOK MY CHAIR), which is quick-chat for players without chat.
- **Fit:** co-op.
- **Assets:** SNZ_PaperSheet. There is no plane mesh.
- **Size:** M

### 4. THE LAP (a)
- **Gag:** the office olympics. A desk-chair time trial round the floor, between traffic cones.
- **Plays:** drive the chair through CON_Cone gates, and the time goes on the board: "FLOOR RECORD 41.2 s. Set during trading hours."
- **Fit:** co-op leaderboard.
- **Assets:** CON_Cone and the chairs.
- **Size:** M/L (chair physics)

### 5. THE PRINTER (a)
- **Gag:** the printer at the back is always jammed. Hit it.
- **Plays:** a repeatable HIT IT prompt. Each hit has a chance to unjam it, and it spits out one deadpan memo sheet.
- **Assets:** PRN_Printer and SNZ_PaperSheet.
- **Size:** S

### 6. DECLARE IT (a)
- **Gag:** the regional-manager type's famous move. When the firm is badly behind quota, anyone can walk to the middle of the floor and declare bankruptcy out loud.
- **Plays:** a terminal button appears in the last minute when the day is under 50% of quota. Pressing it stops every NPC, and an accountant walks over and explains that's not how it works.
- **Changes:** nothing.
- **Assets:** NPC acting.
- **Size:** S

### 7. THE WATER COOLER (a)
- **Gag:** office gossip, where the more people heard it, the less true it is.
- **Plays:** stand at the cooler to overhear a ticker rumour. Each extra person at the cooler makes it less reliable.
- **Assets:** WTR_WaterCooler. No code references it, so it needs checking in PropLibrary.
- **Size:** S

### 8. THE CORNER (b)
- **Gag:** the office TV goes to the bouncing screensaver logo, and the whole floor stops trading to see if it hits the corner. (The sitcom homage, with our own logo, not the disc one.)
- **Plays:**
  - Every TV shows the STONK STREET wordmark bouncing and changing colour on each wall.
  - The server has already decided whether it hits. If it doesn't, it misses by a hair, twice.
  - A hit gives the firm LUCK for 45 s, the same luck the bull gives, which already feeds TEXT FROM A, BUY THE DIP, GG EZ, VERA and the shake.
- **Fit:** solo and co-op; it's a whole-room moment.
- **Assets:** none. It's the existing TVs, through the THROWBACK overlay route.
- **Size:** S

### 9. THE BRIEFCASE (b)
- **Gag:** an unmarked briefcase is on somebody's desk. The lift is coming for it. Somebody has to be holding it when the doors open, and nobody wants to be.
- **Plays:**
  - PICK IT UP and carry it. Holding it adds Heat in your name every second, and the arrest falls on the biggest contributor.
  - Put it down and somebody else has to pick it up: hot potato.
  - Whoever holds it at the lift when the doors open books the firm a bonus.
  - If it's left lying around, the SEC finds it, with the last holder's fingerprints on it.
- **Changes:** Bank, and Heat with a name on it.
- **Fit:** co-op is the hot potato. Solo is a real risk-or-ignore choice.
- **Assets:** BRF_Briefcase (in assets/export but referenced nowhere, so verify it). Fallback: BAG_MeshBag. The visitor rigs come from SetPieces.
- **Size:** M

### 10. THE FLOOR AWARDS (b)
- **Gag:** the boss's homemade award night, in the middle of trading. A framed certificate for everyone, for the worst thing they did.
- **Plays:** the boss walks desk to desk putting framed certificates down: "SHORTEST HOLD: 3 SECONDS", "MOST CALLS IGNORED", "RUBBED THE BULL 14 TIMES".
- **Assets:** FCT_FramedCertificate is on the north wall but referenced nowhere. Alternatively GAL_Frame.
- **Size:** M/L (stats from five services)

### 11. THE DESK IN THE BATHROOM (b)
- **Gag:** the classic prank. HR has moved somebody's whole desk into the bathroom.
- **Plays:** their desk vanishes from the floor, and a perfect copy, nameplate and all, sits in a stall. Their station's prompts move with it.
- **Assets:** FBD_MeshDesk, FBD_MeshChair, CRT_Monitor, KBD_Keyboard, PHN_DeskPhone and BTH_BathroomSet.
- **Size:** L

### 12. CORPORATE (b)
- **Gag:** somebody from corporate is on the floor. Look busy.
- **Plays:** a suit walks desk to desk reading screens. If you're not seated, or you're red, he writes your name down (+Heat). If everyone looks busy, he leaves a bonus.
- **Assets:** NPC rigs and a clipboard.
- **Size:** M

### 13. ON MUTE (b)
- **Gag:** a whale client is on speaker. Nobody make a sound.
- **Plays:** for 15 s, any jump, desk flip, phone slam or money-gun shot is "noise". One noise and the deal is lost: "THE CLIENT HEARD [NAME] JUMP." If nobody makes a noise, the firm is paid a bonus.
- **Assets:** none.
- **Size:** S

### 14. THE CARPET (b)
- **Gag:** the carpet cleaners have just been. For 15 s nobody may touch the carpet. The whole floor stands on the desks in suits, which is the most Wolf of Wall Street image there is.
- **Plays:**
  - 3 s to get up. Chairs are on the carpet, so even seated traders have to climb.
  - Anyone who touches the carpet leaves a trail of muddy footprints that leads straight to them and stays till the bell.
  - If nobody touches it, the firm is paid a bonus.
- **Fit:** solo and co-op. Floor-is-lava is native Roblox play.
- **Assets:** MOP_Mop (the cleaners hold mops, as in WET FLOOR). The footprints are flat Parts (prints are flat).
- **Size:** S

Also considered and not numbered:
- **THE DOCUMENTARY:** a camera crew, crash zooms on the TV and the look-to-camera.
- **SECRET SANTA IN OCTOBER:** a gift swap.

Both are in the cut list.

## 4. The critique (a tough reviewer: players aged 10–16, plus her taste)

The scores are 1–5. For **Safe**, 5 means the lowest build risk.
The "3 s" column asks whether a 12-year-old gets it from a 3-second look.

| # | Idea | Funny | Theme | 3 s | Replay | Safe | /25 | Verdict |
|---|---|---|---|---|---|---|---|---|
| 1 | THE JELLY | 5 | 4 | 4 | 4 | 4 | **21** | KEEP |
| 8 | THE CORNER | 5 | 4 | 5 | 3 | 4 | **21** | KEEP |
| 14 | THE CARPET | 4 | 4 | 5 | 4 | 4 | **21** | ~~KEEP~~ CUT at build (JumpHeight 0) |
| 9 | THE BRIEFCASE | 4 | 5 | 4 | 4 | 3 | **20** | KEEP (guard vs WIRE) |
| 2 | THE SHAKE | 4 | 3 | 5 | 3 | 4 | **19** | KEEP |
| 12 | CORPORATE | 3 | 5 | 4 | 3 | 3 | 18 | cut |
| 5 | THE PRINTER | 3 | 4 | 4 | 2 | 4 | 17 | cut |
| 13 | ON MUTE | 3 | 3 | 4 | 3 | 4 | 17 | cut |
| 3 | THE PAPER PLANE | 3 | 4 | 3 | 4 | 2 | 16 | cut |
| 6 | DECLARE IT | 3 | 4 | 3 | 1 | 5 | 16 | cut |
| 10 | THE FLOOR AWARDS | 4 | 4 | 3 | 3 | 2 | 16 | cut |
| 4 | THE LAP | 2 | 3 | 4 | 4 | 2 | 15 | cut |
| 7 | THE WATER COOLER | 2 | 4 | 2 | 3 | 4 | 15 | cut |
| 11 | DESK IN THE BATHROOM | 4 | 4 | 2 | 2 | 2 | 14 | cut |

### Notes, one per idea

- **THE JELLY.**
  - For: the funniest image on the list, a phone wobbling in lime jelly with every ring, and it touches a real system (missed calls cost real tips).
  - For: kids will prank each other every day, and they can see who did it, because the jelly is carried across the room in front of everyone.
  - Against: two prompts on the vending machine, and a held object.
  - Against: the jelly is Parts. That's fine only because jelly is a box; it must be Glass and translucent, not a grey block.
  - Kept.
- **THE CORNER.**
  - For: a known meme and a known sitcom moment, and the room genuinely stops.
  - For: the outcome is a real luck window, which already feeds five systems. There's nothing new to balance.
  - Against: players inside the terminal can't see the TV. Mitigation: the push tells them to look, and the 24 s window gives them time to close the terminal. Choosing to stop trading to watch the screensaver is the joke.
  - Against: replay is only 3. Keep it rare (weight 1, never twice a day).
  - Kept.
- **THE CARPET.**
  - For: everyone in suits standing on their desks is the Wolf image. The muddy-footprint trail that leads exactly to the offender is humiliation in front of friends, done straight-faced.
  - Against: its structure is DIAMOND HANDS (one weak link, no bonus). It's physical, not a trade rule, but it must never land on the same day as DIAMOND HANDS, and never with WET FLOOR, POOL PARTY or LOW GRAVITY.
  - Kept.
- **THE BRIEFCASE.**
  - For: the only idea that turns Heat's "the arrest falls on whoever generated the most" rule into a game players feel. Hot potato is a top-tier kid mechanic.
  - Against: the theme overlaps THE WIRE (smuggled cash + Heat + the SEC) and MONEY BELT. The difference is that here the players carry it.
  - Kept, with a hard rule: never on a day WIRE fired, and the reverse.
- **THE SHAKE.**
  - For: readable in 1 second, and slapstick with a ragdoll, which she has asked for again and again.
  - Against: it's office-only, with little Wolf in it. It's a second vending gag after THE CRAWL, but a different one (the machine, not the drink).
  - Kept as the cheap, high-hit-rate activity.
- **CORPORATE.**
  - A suit with a clipboard walking the desks reads as the SEC agent again, and "look busy or lose the bonus" is DIAMOND HANDS again. Two duplicates in one idea.
- **THE PRINTER.**
  - GRR MONDAYS already owns the printer, and desk flip already covers rage at office equipment. Without a mechanic it's a mild joke.
- **ON MUTE.**
  - It's a DIAMOND HANDS clone with nothing to see. In a public lobby someone jumps in the first second every time, so it never succeeds and stops being funny.
- **THE PAPER PLANE.**
  - It needs a plane mesh (a flat sheet doesn't read as a plane), which means Blender, and that's outside the brief. It also needs aim and flight code.
- **DECLARE IT.**
  - It's a caption-only joke (her named dislike), it works once, and 10-year-olds don't know the scene.
- **THE FLOOR AWARDS.**
  - It's the third "your stats, framed" bit after GROUP PHOTO and THROWBACK. It needs counters in five services. The certificate mesh is referenced nowhere.
  - An M/L build for a caption joke.
- **THE LAP.**
  - A race isn't a joke, and chair physics on a cluttered floor is a known pit.
- **THE WATER COOLER.**
  - It would be the fourth "tip that may be wrong" (TEXT FROM A, VERA, desk calls). "Gossip gets less true" is funny to designers, not to players; the odds are invisible.
- **DESK IN THE BATHROOM.**
  - Hiding a live trading station (prompts, chair, SurfaceGuis, desk perks) is L. The bathroom is a side room nobody looks into, and the phone terminal makes it cosmetic anyway.

## 5. The shortlist: build specs

All five go into one new server service, `src/server/Services/OfficeGames.luau`. It follows the MemeTrades pattern:
- Fortune rows are `quiet`; this service draws the named beats.
- It's wired by Main inside one guarded `pcall` after MemeTrades: `svc.officeGames`.
- It has `registerDevActions(devPanel)`.
- Its records are for the tests.
- Its config is one **OFFICE GAMES** block appended at the very end of `src/shared/ConfigLate.luau`. Config.luau is never edited.

One new pure module, `src/shared/Screensaver.luau`, holds THE CORNER's path maths so it can be tested.
There are no new remotes:
- Beats are MarketEvent packets through `_say` (copied from MemeTrades).
- The TV uses the `SetPiece` remote with `kind = "screensaver"` (WallDisplays already routes `kind`).
- Prompts use the existing `BS_Interact` tag and two new ids in InteractDefs.

**HUD routing, the same for all five** (src/client/UI/HudQueue.luau):
- **Market- or money-relevant:** `source = "THE FIRM"`, a phone push at `PRI.EVENT` (4 s). It waits while the terminal is open, and goes stale into the phone after 20 s.
- **Flavour (who did what):** `source = "THE FLOOR"`. It's posted to the phone's MESSAGES with a badge and never pops up.
- **The actor's own one-liner:** `HudQueue.toast`, through the existing per-player toast that OfficeDrills uses for the carried player.

**Copy rules for every line:** caps headline, sentence-case blurb, no "!", the situation is the joke, and nobody explains the meme.
**Sound:** each gets silent `SoundBank` slots (id 0) with trims. Per the sound feedback loop she hears each one later, and unknown clips go on the dev soundboard.
**Gold:** none in any of the five.

---

### 5.1 THE JELLY (activity + solo prank row), size M

**Behaviour**

1. **Take it.**
   - The vending machine gets a second prompt, `TAKE A JELLY`, with `KeyCode.F` so E stays `BROWSE`. Hold 0.4 s.
   - It's allowed once per player per trading day (`PER_DAY = 1`), and not while you already hold one.
   - The server welds a jelly to your RightHand: a Part `JLY_Held` sized (1.1, 0.8, 1.1), Glass, Color (130, 205, 70), Transparency 0.3, Massless, CanCollide off.
   - Toast to you: "A JELLY. Lime."
2. **Carry it.**
   - While you hold it, every desk phone shows `PUT THE PHONE IN IT` (hold 0.8 s), but only on your screen. The server creates the prompt disabled, and Interact.client enables it locally when `BSJellyHolder == LocalPlayer.Name`.
   - After `HELD_SECONDS = 60` unused, it's removed. Toast: "YOU PUT THE JELLY DOWN SOMEWHERE."
3. **Set it.**
   - The phone gets a `JLY_Jelly` Part, the phone's bounding box plus (0.5, 0.4, 0.5), bottom flush with the phone base, Glass, the lime colour, Transparency 0.3, Reflectance 0.05, anchored.
   - The phone model gets `BSJellied = true`.
   - Limits: one jelly per phone, and at most `MAX_JELLIED = 2` phones at once.
4. **The ring.**
   - DeskCalls picks a jellied idle phone with weight `RING_BIAS = 4`.
   - While `BSRinging` is set on a jellied phone, the client wobbles the jelly on each ring pulse: Size × (1.06, 0.92, 1.06) over 0.09 s, then back over 0.14 s (EasingStyle.Back). No server tween.
5. **Dig it out.**
   - While jellied, the ringing phone's prompt reads `DIG IT OUT` with HoldDuration 1.8 (normally `ANSWER`).
   - On completion the jelly is destroyed, 6 lime cubes of 0.3 studs drop on the desk top and stay till the bell, `BSJellied` is cleared, and the call card opens through the normal `answer` path. RING_TIME stays 15 s.
   - Unanswered means the normal missed call.
6. **Solo or quiet days: the prank row `PRANK_JELLY`** (a COLOUR_EVENTS row through the Pranks table, `once`, `quiet`, tier 0).
   - An intern comes up in the lift (`_visitor`) holding `JLY_Held`, walks to the desk of a random trading player (`Stunts:_deskFor`), and sets the phone.
   - Then DeskCalls is asked to ring that phone in `FORCE_RING = {15, 25}` s.
7. **The bell, a respawn or leaving:** every jelly, held jelly, cube and attribute is removed, and the prompts are restored.

**Numbers (ConfigLate `OFFICE_GAMES.JELLY`)**

`PER_DAY 1`, `TAKE_HOLD 0.4`, `SET_HOLD 0.8`, `DIG_HOLD 1.8`, `HELD_SECONDS 60`, `MAX_JELLIED 2`, `RING_BIAS 4`, `FORCE_RING {15,25}`, `COLOUR (130,205,70)`, `TRANSPARENCY 0.3`, `PAD (0.5,0.4,0.5)`, `WOBBLE {1.06,0.92,0.09,0.14}`, `CUBES 6`.
Director: `EVENT_DIRECTOR.SECONDS.PRANK_JELLY = 30`, `WILD.PRANK_JELLY = 1`.

**Copy**

| Beat | Route | Headline / blurb |
|---|---|---|
| The prank row's telegraph | Fortune colour telegraph | AN INTERN IS COMING UP IN THE LIFT WITH A BOWL |
| A player sets it | THE FLOOR | [A] HAS PUT [B]'S PHONE IN JELLY / HR has been told. HR is fine with it. |
| Their own phone | THE FLOOR | [A] HAS PUT THEIR OWN PHONE IN JELLY / Nobody asked them to. |
| No one at that desk | THE FLOOR | THE PHONE ON DESK [N] IS IN JELLY / It is lime. Nobody knows why. |
| The intern did it | THE FLOOR | [B]'S PHONE IS IN JELLY / The intern has gone back down. |
| It rings | THE FLOOR | THE PHONE IN THE JELLY IS RINGING / It has been ringing for a while. |
| Dug out | THE FLOOR | [B] HAS DUG OUT THE PHONE / It is still a bit lime. |
| Missed | THE FLOOR | THE PHONE IN THE JELLY RANG OUT / They will call back. They will not. |

[B] is the player seated at the desk or nearest it (within 8 studs) at the moment it's set. Otherwise the desk-number line is used.

**Props:** PHN_DeskPhone (already on each desk). The jelly is two Parts, which is honest, since a jelly mould is a box. There's no mesh and no upload.

**Tests** (`src/server/Dev/Tests/OfficeGames.luau`, suite `OfficeGames`)

- `jelly take`: one per day; a second take is refused; it's welded to the RightHand; gone after HELD_SECONDS (overridden to 2).
- `jelly set`: the box encloses the phone's bounding box (measured with `t.geo`); the bottom is within 0.05 of the phone base; `BSJellied`; MAX_JELLIED is honoured.
- `jelly ring`: with RING_BIAS overridden to 1000, the next call rings the jellied phone; the prompt reads DIG IT OUT with hold 1.8; after `answer` the jelly is gone, the cubes are on the desk top, and the call card was sent.
- `jelly missed`: no answer means DeskCalls records a missed call and the flavour line is sent.
- `prank row`: in COLOUR_EVENTS, quiet, once, tier 0, and its copy has no "!".
- `the bell`: everything is removed and the prompts are restored. Leaving mid-carry cleans up too.

**Dev panel:** EVENTS → `office.jellyMe` ("give me a jelly"), `office.jellyNearest` ("put the nearest phone in jelly"), `office.ringJelly` ("ring a jellied phone now"), and the auto-listed COLOUR row **THE JELLY**.
BS_Debug: `h:Invoke("officeGames","__get","lastJelly")`.

---

### 5.2 THE SHAKE (activity), size S

**Behaviour**

1. In `Interactables:_vend`, after the existing CRAWL hook, a free vend sticks with `STUCK_CHANCE`. A JELLY never sticks.
   - The snack is created anchored just inside the glass at the coil level: `v.flap.Position + Vector3.yAxis * STUCK_RISE`. Measure that it's inside the machine's bounding box and visible.
   - The machine gets `BSStuck`. Toast to the vender: "IT IS STUCK."
2. A `SHAKE IT` prompt (hold 0) shows on the machine while it's stuck, with a per-player cooldown of `SHAKE_COOLDOWN`. Each shake:
   - **The rock:** the machine pivots about its front-bottom edge by +ROCK_DEG, then −ROCK_DEG, then 0, with ROCK_TIME per leg. The server anchors a CFrameValue and tweens it into PivotTo, so everyone sees it.
   - **The drop:** probability `DROP_CHANCE`, or `DROP_LUCKY` while `fortune:isLucky()`. The snack un-anchors and falls out of the flap through the normal snack path (EAT IT).
   - **The tip:** from shake number `TIP_AFTER`, probability `TIP_CHANCE` (or `TIP_LUCKY` while lucky). The tip is rolled before the drop.
3. **The tip.**
   - The machine rotates `TIP_DEG` forward about the same edge over `TIP_TIME` (Quad In). Its parts get ActorCollision while down, so nobody is trapped.
   - If the shaker is still within 6 studs in front: `Bodies:ragdoll(shaker, RAGDOLL_SECONDS, { push = outward * 6 })`.
   - The BROWSE and TAKE A JELLY prompts are disabled, and an open VendingPanel is closed.
4. **Down.**
   - A `LIFT IT` prompt appears: hold `LIFT_SOLO` for one player, or two different players each completing a `LIFT_PAIR` hold within `PAIR_WINDOW`.
   - Lifting tweens it back over 0.6 s.
   - With `STILL_STUCK` chance the snack is still stuck (`BSStuck` stays), or else it drops.
   - After `DOWN_MAX` s untouched, it stands itself up (the fallback).
5. **Stuck too long:** after `STUCK_TIMEOUT` with no drop, the snack is removed. Toast: "IT LIVES THERE NOW."
6. **The bell:** the machine's exact saved pivot is written back, the prompts are restored, and the stuck snack is removed.

**Numbers (`OFFICE_GAMES.SHAKE`)**

`STUCK_CHANCE 0.15`, `STUCK_RISE 1.6`, `SHAKE_COOLDOWN 0.45`, `ROCK_DEG 3`, `ROCK_TIME 0.08`, `DROP_CHANCE 0.22`, `DROP_LUCKY 0.35`, `TIP_AFTER 3`, `TIP_CHANCE 0.10`, `TIP_LUCKY 0.04`, `TIP_DEG 82`, `TIP_TIME 0.45`, `RAGDOLL_SECONDS 3.5`, `LIFT_SOLO 4`, `LIFT_PAIR 1.0`, `PAIR_WINDOW 1.5`, `STILL_STUCK 0.5`, `DOWN_MAX 45`, `STUCK_TIMEOUT 90`.
The expected outcome over a long shake series: most snacks drop within 4 shakes, and roughly 1 in 4 shake sessions ends in a tip. Tune after she plays.

**Copy**

| Beat | Route | Line |
|---|---|---|
| It sticks | toast (the vender) | IT IS STUCK. |
| The tip, with the shaker under it | THE FLOOR | THE VENDING MACHINE HAS FALLEN ON [NAME] / The snack is fine. |
| The tip, with nobody under it | THE FLOOR | THE VENDING MACHINE HAS FALLEN OVER / Nobody was under it. This time. |
| Lifted by two | THE FLOOR | [A] AND [B] HAVE STOOD THE VENDING MACHINE UP / The snack is still in there. *(or: The snack fell out.)* |
| Lifted by one | THE FLOOR | [A] HAS STOOD THE VENDING MACHINE UP ALONE / It took a while. |
| It gives up | toast | IT LIVES THERE NOW. |

There's no FIRM push: no money moves.

**Props:** the vending machine on the map (VM_VendingMachine) and the snack meshes SNK_ChipsBag, SNK_Bar and SNK_Can. There are no new props.

**Tests**

- `stuck`: with STUCK_CHANCE overridden to 1, a vend leaves an anchored snack inside the machine's bounding box and the SHAKE IT prompt on.
- `drop`: with DROP_CHANCE 1, one shake un-anchors the snack, which gets the EAT IT tag.
- `tip`: with TIP_CHANCE 1 and TIP_AFTER 1, the machine's up-vector is within 10° of horizontal after TIP_TIME + 0.2; `Bodies:isRagdolled(player)` (needs a character); BROWSE is disabled.
- `lift`: a solo hold of LIFT_SOLO restores the pivot within 0.01 studs and 0.5°.
- `luck`: with `fortune:addLuck(30)`, the drop and tip odds switch to the lucky values (read through a pure `oddsFor` helper).
- `the bell mid-tip`: the exact pivot is restored, the prompts are back, the snack is gone.

**Dev panel:** `office.stickNext` ("my next vend sticks"), `office.tipNow` ("tip the machine on me"), `office.standUp`.

---

### 5.3 THE CORNER (event: Fortune blessing, quiet, tier 0), size S

**Behaviour**

1. **Telegraph** (Fortune's 4 s; source THE FIRM): "THE TV HAS GONE TO THE SCREENSAVER".
2. **Land.**
   - Server: `hit = math.random() < CHANCE`.
   - `Screensaver.plan(seed, hit)` returns `{x0, y0, vx, vy, hitAt, corner}` in a normalised box: the logo's top-left is in [0, 1−LW] × [0, 1−LH]. Every TV, whatever its aspect, draws the same path.
   - **On a hit**, it picks `hitAt` in `HIT_AT` and a corner, then solves x0 and y0 backwards with triangle-wave reflection so the logo's corner touches the screen corner exactly at `hitAt`.
   - **On a miss**, it solves the same path and offsets y0 by `NEAR_MISS`, so the logo misses the corner by a hair. It also checks that no other corner contact happens within [0, SECONDS] (the planner retries the seed up to 20 times).
   - It fires `SetPiece {kind="screensaver", t0=workspace:GetServerTimeNow(), plan, seconds=SECONDS}` to all clients.
3. **Client** (WallDisplays: a new `Screensaver` overlay like Throwback, one per TV):
   - A black screen. The wordmark "STONK STREET" is a TextLabel in Theme's display font, white, sized LW × LH in Scale.
   - On each wall contact the colour cycles through `COLOURS` (no gold).
   - Position comes from `Screensaver.at(plan, now − t0)`, so late joiners and every TV agree.
   - On a hit: three 0.12 s white flashes, then it holds for 1.5 s.
   - It cuts back after `SECONDS`. The bell's `clearFx` hides it.
4. **Resolve at `hitAt + 0.3` s** (server):
   - Hit: `fortune:addLuck(LUCK)`, plus a FIRM push.
   - Miss: a FLOOR message only, and nothing else changes.
5. **Variety:** never on the same day as THROWBACK or a TRAMP broadcast (the TV is busy), through `fortune:setApplicable`. If the TV overlay is already showing something, the land waits for it.

**Numbers (`OFFICE_GAMES.CORNER`)**

`CHANCE 0.35`, `SECONDS 24`, `HIT_AT {13, 19}`, `LW 0.26`, `LH 0.12`, `SPEED {0.17, 0.12}` (screen fractions per second), `NEAR_MISS 0.025`, `LUCK 45`, `COLOURS { white, (90,200,250), (255,95,120), (120,220,120), (180,140,255) }`.
Row: `id = "THE_CORNER"`, good = true, kind = "corner", quiet, weight 1, `EVENT_TIERS.THE_CORNER = 0`, `EVENT_DIRECTOR.SECONDS.THE_CORNER = 28`.

**Copy**

| Beat | Route | Headline / blurb |
|---|---|---|
| Telegraph | THE FIRM | THE TV HAS GONE TO THE SCREENSAVER |
| Land | THE FIRM push | IT IS GOING TO HIT THE CORNER / Everybody is watching the TV. |
| Hit | THE FIRM push | IT HIT THE CORNER / Everybody is lucky for 45 seconds. |
| Miss | THE FLOOR | IT DID NOT HIT THE CORNER / It was very close. Nobody is talking about it. |

**Props:** none. It's the existing office TVs (WallDisplays' `tvs`), with no upload and no image. The wordmark is text.

**Tests**

- `plan maths` (pure, 200 seeds): every hit plan puts the logo corner within 0.002 of a screen corner at hitAt. Every miss plan's closest corner approach over [0, SECONDS] is ≥ NEAR_MISS/2, and its first close approach is between 0.02 and 0.03.
- `at() is deterministic`: the same plan and t give the same position; the logo stays inside the box for t in [0, SECONDS].
- `row`: blessing pool, quiet, tier 0, no "!", director seconds set.
- `hit`: with CHANCE 1, `fortune:luckLeft()` is ≥ LUCK − 1 after hitAt + 0.5; one FIRM packet.
- `miss`: with CHANCE 0, luckLeft is unchanged; one FLOOR packet; no FIRM push.
- `the bell mid-bounce`: no luck is added after the bell, and `clearFx` was sent.

**Dev panel:** the auto-listed FORTUNE · BLESSINGS row **THE CORNER**, plus `office.cornerHit` and `office.cornerMiss`, which force the outcome so she can see both.

---

### 5.4 THE BRIEFCASE (event: Fortune curse, quiet, tier 1), size M

It's a curse because it's two-sided and there's no free money.

**Behaviour**

1. **Telegraph** (THE FIRM): "THERE IS A BRIEFCASE ON A DESK. NOBODY KNOWS WHOSE IT IS".
2. **Land.**
   - `BRF_Briefcase` is cloned from PropLibrary (fallback `BAG_MeshBag`; skip the event if both are missing) onto the desk top of a random trading player's desk, keyboard side, flat. Measure that it rests on the top and doesn't intersect the monitor.
   - Prompt `PICK IT UP`, hold 0.3.
   - `liftAt` is rolled in `LIFT_AT`. Nobody is told the number.
   - Optional: the lift's floor indicator from THE ELEVATOR counts up over `liftAt` (client).
3. **Holding.**
   - Weld to RightHand with the handle up. WalkSpeed × `WALK_MULT`.
   - Every 0.5 s: `heat:accrue(HEAT_PER_SEC * 0.5, "BRIEFCASE", holder)`. That's personal contribution, and the arrest picks the biggest contributor.
   - The holder sees `PUT IT DOWN` (hold 0.2) and drops it at their feet. Anyone else within 6 studs of the holder sees `TAKE IT` (hold 0.6), which transfers it. Show each prompt only to the right players, the same way as the jelly's.
   - It's dropped automatically if the holder dies, sits down, is ragdolled, arrested or carried, or leaves. `lastHolder` is kept.
4. **The lift, at `liftAt`.**
   - The doors open silently. **No ding: the ding means an arrest.**
   - **If someone holding it is within `LIFT_RADIUS` of the door line** (z≈47.67, x≈0.69, SetPieces' measurements): a visitor in dark glasses steps out (the WIRE courier rig via `_visitor`), takes it, and goes back in. The firm is credited `PAY × quota` with `who = holder`.
   - **Otherwise:** the SEC agent visitor steps out, walks to the case, picks it up and leaves. `heat:accrue(SEC_HEAT, "BRIEFCASE", lastHolder)`. If nobody ever touched it: `heat:accrue(UNTOUCHED_HEAT, "BRIEFCASE", nil)`.
5. **Guards:**
   - `setApplicable`: needs at least one trading player, and never on a day `director.firedToday.WIRE` is set. WIRE gets the mirror guard.
   - The director's `addBlocker` is held while an arrest is staged (an arrest always wins the lift). If an arrest starts mid-window, the case is quietly removed and nothing is paid or charged.
6. **The bell:** the case is removed, WalkSpeed restored, the welds cleared. Heat accrued so far stays, as all Heat does.

**Numbers (`OFFICE_GAMES.BRIEFCASE`)**

`LIFT_AT {16, 28}`, `HEAT_PER_SEC 0.7` (a full 28 s hold is about 20 Heat), `PAY 0.06` (WIRE 0.07, CLIENT_TIP 0.08), `WALK_MULT 0.8`, `LIFT_RADIUS 12`, `SEC_HEAT 18` (= SEC_AUDIT), `UNTOUCHED_HEAT 10`, `TAKE_RADIUS 6`, `MIN_LEFT 35` (the day must have at least this left).
Row: `id = "THE_BRIEFCASE"`, good = false, kind = "briefcase", tint = "warn", quiet, weight 1, `EVENT_TIERS.THE_BRIEFCASE = 1`, `EVENT_DIRECTOR.SECONDS.THE_BRIEFCASE = 36`.

**Copy**

| Beat | Route | Headline / blurb |
|---|---|---|
| Telegraph | THE FIRM | THERE IS A BRIEFCASE ON A DESK. NOBODY KNOWS WHOSE IT IS |
| Land | THE FIRM push | THE LIFT IS COMING FOR THE BRIEFCASE / Somebody has to be holding it at the doors. Holding it gets noticed. |
| First pick-up | THE FLOOR | [NAME] HAS PICKED UP THE BRIEFCASE / They are holding it like a sandwich. |
| Put down | THE FLOOR (at most one every 3 s) | [NAME] HAS PUT THE BRIEFCASE DOWN / Very carefully. Nobody is looking at it. |
| Taken | THE FLOOR (at most one every 3 s) | [A] HAS TAKEN THE BRIEFCASE FROM [B] / [B] did not argue. |
| Got through | THE FIRM push | THE BRIEFCASE HAS GONE TO SWITZERLAND. +$X / [NAME] was holding it. The SEC has made a note. |
| Found | THE FIRM push (warn) | THE SEC HAS FOUND A BRIEFCASE / It has [NAME]'s fingerprints on it. |
| Found, untouched | THE FIRM push (warn) | THE SEC HAS FOUND A BRIEFCASE / It has the firm's name on it. |

**Props:** BRF_Briefcase. It's in assets/export and referenced nowhere, so **check it's in PropLibrary first** (read-only search). The fallback is BAG_MeshBag, which is in the place. The visitor rigs are SetPieces' own (the WIRE courier and the SEC agent). Nothing new.

**Tests**

- `row`: the curse pool, quiet, tier 1, no "!", seconds set, and not applicable after WIRE fired today (and the reverse).
- `prop`: the case rests on the desk top: its bottom is within 0.1 of the top surface, and it doesn't overlap the monitor (`t.geo`).
- `hold heat`: holding for 4 s (needs a character) raises `heat.contrib[holder]` by ≈ 2.8 ± 0.4; WalkSpeed is × 0.8 and restored on put-down.
- `through`: the holder is teleported inside LIFT_RADIUS, `liftAt` is overridden to 2, and the bank is +PAY × quota exactly once.
- `found`: with no holder at liftAt, contrib[lastHolder] is +18. With nobody having touched it, firm Heat is +10 with no contributor.
- `arrest wins`: an arrest staged mid-window removes the case with no pay and no charge.
- `the bell`: the case is gone, speed restored, no pay after the bell.

**Dev panel:** the auto-listed FORTUNE · CURSES row **THE BRIEFCASE**, plus `office.briefcaseFast` (liftAt = 8 s) and `office.briefcaseToMe` (puts it in your hand).

---

### 5.5 THE CARPET (event: Fortune blessing, quiet, tier 0), size S — CUT

> **Cut 2026-10-15, at build time.** The office sets JumpHeight to 0, so nobody can climb onto a desk and the only way to "get off the carpet" does not exist. The spec below is kept for the record; nothing of it was built (no row, no Config, no code).

**Behaviour**

1. **Telegraph** (THE FIRM): "THE CARPET CLEANERS HAVE COME UP IN THE LIFT".
   - Two cleaner NPCs (the intern rig, holding `MOP_Mop`, as WET FLOOR dresses them) step out to RECEPTION (−2.6, 0, 40.5) and (4.0, 0, 40.5), facing the floor.
2. **Land** (THE FIRM push): "GET OFF THE CARPET".
   - `GRACE` s, then the `SECONDS` window.
3. **Sampling** (server, every `SAMPLE` s, per trading player). A player is **on the carpet** when either:
   - `hum.SeatPart ~= nil` (the chair is on the carpet), or
   - `hum.FloorMaterial ~= Air` and feet height `root.Y − (hum.HipHeight + root.Size.Y/2) ≤ FLOOR_Y + FEET_TOL`.

   Exempt: anyone ragdolled (`Bodies:isRagdolled`), anchored or staged (an arrest, a drill carry, THE ELEVATOR, THE CRAWL), or dead. The market did that, not you.
   - **Measure `FLOOR_Y` once in Studio** (read-only) and pin it. RECEPTION's y = 0 suggests 0.
   - **Measure that a default jump reaches a desk top** from the floor and from a chair.
4. **First touch per player:**
   - They're named (FLOOR).
   - One cleaner turns to face them and stays turned. It's deadpan, and it's not THE STARE: one NPC, one turn.
   - While they're on the carpet and for 0.6 s after, a footprint is laid every `PRINT_EVERY` studs travelled: a flat Part `PRINT_SIZE`, colour `PRINT_COLOUR`, alternating left and right 0.35 studs off the path, yaw along the travel direction, CanCollide/CanQuery/CanTouch off. They stay till the bell, up to `MAX_PRINTS` per player.
   - A seated offender gets two short wheel streaks under the chair instead.
5. **End of the window:**
   - Nobody touched it: the firm is credited `BONUS × quota` (FIRM push). The cleaners nod and leave.
   - Anyone touched it: no bonus (FIRM push). The cleaners leave, and the prints stay till the bell.
6. **Guards (`setApplicable`):** never on a day DIAMOND_HANDS, WET_FLOOR, POOL_PARTY, SPRINKLER or LOW_GRAVITY fired, and not while any of them are on the floor. It needs at least `MIN_LEFT` s of the day left.
7. **The bell:** the prints are removed and the cleaners leave. No bonus after the bell.

**Numbers (`OFFICE_GAMES.CARPET`)**

`GRACE 3`, `SECONDS 15`, `SAMPLE 0.2`, `FEET_TOL 0.6`, `FLOOR_Y 0` (measure), `BONUS 0.04`, `PRINT_EVERY 1.6`, `PRINT_SIZE (0.45, 0.02, 0.95)`, `PRINT_COLOUR (92, 64, 40)`, `MAX_PRINTS 80`, `MIN_LEFT 30`.
Row: `id = "THE_CARPET"`, good = true, kind = "carpet", quiet, weight 1, `EVENT_TIERS.THE_CARPET = 0`, `EVENT_DIRECTOR.SECONDS.THE_CARPET = 26`.

**Copy**

| Beat | Route | Headline / blurb |
|---|---|---|
| Telegraph | THE FIRM | THE CARPET CLEANERS HAVE COME UP IN THE LIFT |
| Land | THE FIRM push | GET OFF THE CARPET / Three seconds. Desks are fine. Chairs are on the carpet. |
| Walked on it | THE FLOOR | [NAME] HAS WALKED ON THE CARPET / The cleaners followed the footprints. It did not take long. |
| Stayed seated | THE FLOOR | [NAME] STAYED IN THEIR CHAIR / The chair is on the carpet. |
| Clean | THE FIRM push | THE CARPET IS SPOTLESS. +$X / The cleaners have left a card. |
| Ruined | THE FIRM push | THE CARPET IS RUINED / No bonus. The footprints are staying. |

**Props:** MOP_Mop (in the place; WET FLOOR uses it) and the existing intern rigs. The footprints are flat Parts, which is honest, since a print is flat. There's no upload.

**Tests**

- `row`: the blessing pool, quiet, tier 0, no "!", seconds set, the guard days honoured.
- `sampler` (pure helper `onCarpet(state)`): seated is true; Air is false; feet at FLOOR_Y + 0.5 is true; feet at a desk-top height is false; ragdolled is exempt.
- `clean`: with every player stood on a desk (needs a character: teleport onto the measured desk top), the bank is +BONUS × quota exactly once.
- `touched`: a player kept on the floor is named, no bonus, prints ≥ 3 after walking 6 studs, every print within 0.05 of FLOOR_Y.
- `jump reach`: from the floor beside a desk, a scripted jump lands on the desk top (`t.geo`). If not, the event must not ship.
- `the bell mid-window`: the prints are gone, the cleaners are gone, no credit.

**Dev panel:** the auto-listed FORTUNE · BLESSINGS row **THE CARPET**, plus `office.carpetShort` (SECONDS = 6, for a quick look).

---

### Shared wiring checklist (for whoever builds it)

- `Main.server.luau`: one guarded block after MEME TRADES:
  `OfficeGames.new({ trade, bank, round, fortune, heat, setPieces, interactables, calls, bodies, director })`, plus `onPhase`, `fortune:onEvent`, `registerDevActions`, `start`.
- `Interactables`: the hooks are `setVendStuckHook`, the jelly and briefcase prompt ids (`JELLY`, `JELLY_SET`, `SHAKE`, `LIFT_VM`, `BRIEFCASE`), `isJellied(slot)`, and the answer-prompt override. Every new prompt string goes in `InteractDefs.PROMPTS`.
- `DeskCalls`: `RING_BIAS` for jellied phones and `ringSoon(slot, seconds)`.
- `WallDisplays.client`: `kind == "screensaver"` routed to a new `UI/Screensaver.luau` overlay. `clearFx` hides it.
- `Interact.client`: local prompt gating by `BSJellyHolder` and `BSBriefcaseHolder`.
- The DevPanel showcase table (line ~268): add rows for the five.
- Copy goes through `hasBang` in the row tests, as in MemeTrades.
- Studio is read-only for live data: tests only, through DEV-TAINTED runs.

## 6. The cut list

- **THE CARPET** (cut at build time, 2026-10-15): JumpHeight is 0 in the office, so a desk cannot be climbed and the event has no way to win.

- **THE PAPER PLANE:** needs a plane mesh (a flat sheet doesn't read as a plane), plus aim and flight code. Outside "existing meshes only".
- **THE LAP:** a race isn't a joke, and chair physics on a cluttered floor is a known pit (M/L).
- **THE PRINTER:** a mild joke. GRR MONDAYS already owns the printer, and desk flip already covers smashing office equipment.
- **DECLARE IT:** a caption-only joke she'd call weak, it works once, and most 10–16s don't know the scene.
- **THE WATER COOLER:** a fourth "tip that may be wrong" after TEXT FROM A, VERA and desk calls, with invisible odds.
- **THE FLOOR AWARDS:** the third "your stats, framed" after GROUP PHOTO and THROWBACK. It needs counters in five services, and its certificate mesh is referenced nowhere. An M/L build for a caption joke.
- **DESK IN THE BATHROOM:** an L build (hiding a live station), and the bathroom is a side room nobody sees.
- **CORPORATE:** reads as the SEC agent again, and plays as DIAMOND HANDS again.
- **ON MUTE:** a DIAMOND HANDS clone with nothing to see. Trolls end it in the first second every time.
- **THE DOCUMENTARY** (crash zoom on the TV, look-to-camera): L (live renders or camera control). It fights BULLET TIME for the camera, and THROWBACK already owns "your face on the TV".
- **SECRET SANTA IN OCTOBER:** repeats SPOOKY SEASON's "a holiday a month early". The gift reveal drifts toward loot-box feel.

## 7. Moderation and taste check (all five)

- **Uploads:** none. Every visual is an existing PropLibrary mesh, a map prop, an NPC rig, a Glass block or flat Parts, or TV text.
- **Regulated content:** no tobacco, alcohol, drugs or weapons. The briefcase holds implied cash, and the game is already full of cash.
- **Gambling:** no dice, chips, cards or slots. THE CORNER is a screensaver, not a wheel, and there's no bet UI.
- **Names:** no real people or brands. "Jelly", not the brand. The screensaver shows our own wordmark, not the disc logo. No sitcom names or quotes.
- **Gold:** none in any of the five.
- **Copy:** deadpan, with no exclamation marks. The row tests enforce it with `hasBang`.
