# Events, round 2 (2026-10-17)

The brief: more fun content in the office, funny, Wolf of Wall Street, Office-sitcom homages welcome (no copyrighted names or lines). She won't review pitches, so this doc makes the calls: 10 new director-rolled events, a hard critique, the cuts, and the 3 that were built.

**Built (code only, not run in Studio yet):**
- THE PRINTER GOES BRRR: blessing, tier 0
- THE TRUST FALL: curse pool (two-sided), tier 0
- THE MAIN CHARACTER: curse pool (two-sided), tier 1

They're all in `src/server/Services/OfficeEvents2.luau`. Section 5 says how to fire them, section 6 lists the knobs, and section 8 has the Studio checks.

---

## 1. What already exists (so nothing is duplicated)

The full list as of 10-15 is §1 of `docs/notes/ACTIVITIES_PITCH_2026-10-15.md`. Here it is in short, plus what has landed since.

- **Fortune blessings:** BONUS WIRE, FEE HOLIDAY, GOLDEN PARACHUTE, HOT HAND / THE CHEST THUMP, PAPERWORK MIRACLE, THE WIRE, SELL ME THIS PEN, THE COFFEE RUN, DIAMOND HANDS, THE CORNER.
- **Fortune curses:** SEC IN THE LOBBY, THE YACHT BILL, MARGIN HIKE, FAT FINGER, NOISE COPS, FORTY PIZZAS, THE MONEY GUN (fires by itself), THE BATHROOM, TEXT FROM A, BUY THE DIP, THE BRIEFCASE.
- **Market events:** FLASH CRASH, SHORT SQUEEZE, RATE SHOCK, WHALE BUY, OUTAGE, RUG PULL, BULL RUN, POLYESTER RALLY, COSTUME SEASON.
- **Colour, pranks and memes:**
  - THE INTERNS, THE CHAIR, THE CHIMP / THE BAND, POOL PARTY, THE GOLDFISH, THE BULL, WET FLOOR, TROUSERS, THE LIGHTS, BULL SITTER, SPRINKLER, LOW GRAVITY.
  - The prank pool: CASUAL FRIDAY, THE TAIL, CLOWN SHOES, LAUNDRY DAY, GOBLIN, DEMOTED, THE BALLOON, LONG AND NARROW, PYJAMAS, THE NEW HEAD, THE JELLY.
  - The meme scenes: THE CUFFS, THE RACCOON (SHOO), THINGS TO SAY, SPOOKY SEASON, THROWBACK.
- **Office comedy and drills:** GRR MONDAYS (the printer's white-out), ANOTHER MANGO, REPLY ALL, FIRE DRILL, THE HR MEETING, THE ELEVATOR.
- **Mechanics, bodies and spectacle:** GG FRICKING EZ, BOSS FIGHT, VERA, RAGDOLL / DRAG, BULLET TIME, THE CRAWL, THE SNEEZE, THE MONEY PILE, THE ASSEMBLE SHOT, THE GROUP PHOTO.
- **Stunts:**
  - Confetti, Entourage, Lobster Lunch, PA Announcement, Screenshot, Jet Set, Rental, Boxes, Course.
  - THE FOLLOWERS (identical interns applaud you), Party, The Edit, THE GLOW UP, The Snap, Money Belt, The Pump, The Burn.
- **Activities:** THE SHAKE (vending machine), the hoop, PUTT (the green), THE BACK NINE (mini golf, designed 10-16), desk calls, the bull rub and the rest of §1.

**Patterns already used** (the 10-15 cut list's reasons apply here too):
- A tip that is right about half the time.
- One weak link costs everyone (DIAMOND HANDS).
- A suit walks the desks (the SEC agent).
- Your stats, framed (GROUP PHOTO, THROWBACK).
- Smuggled cash plus Heat (WIRE, MONEY BELT).
- Carry a thing to the lift before the SEC finds it (THE BRIEFCASE).
- Shoo an intruder (RACCOON).
- Someone in your chair (THE CHAIR).
- Anything needing a jump: JumpHeight is 0 in the office, which is why THE CARPET was cut.

**Her taste, the rules:**
- Hits: TEXT FROM A (a meme as a mechanic) and THE GLOW UP (an elaborate straight-faced bit).
- Slapstick, humiliation in front of friends, jinxes and whole-room bits.
- Deadpan copy with no exclamation marks, PG-13, gold kept rare.
- No tobacco, alcohol, drug, weapon or gambling images, and no uploads.
- Props only from what already exists: PropLibrary meshes, the map, NPC rigs and textures already in the game.

## 2. The 10 pitches

Sizes: S is about a day, M is two or three, L is more.

1. **THE PRINTER GOES BRRR.** The "money printer go brrr" meme, played straight.
   - The printer at the back starts spitting banknotes. Anyone can GRAB IT, and each grab is real money for the firm.
   - When it stops: INFLATION. Every ticker goes up by an amount that grows with every grab. Longs like it, shorts get hurt, so the floor has to decide how greedy to be.
   - Size S.
2. **THE TRUST FALL.** HR's team-building exercise, in the middle of trading.
   - One trader is turned round, arms crossed, with an X of tape on the floor behind them. Ten seconds later they fall backwards.
   - Somebody stands on the tape: caught, and the firm is lucky for 40 s. Nobody: a real ragdoll onto the carpet, and the firm pays for a team-building weekend.
   - Solo, an intern comes up in the lift to catch you, or steps aside to take a call.
   - Size S.
3. **THE MAIN CHARACTER.** The film's fourth-wall narration, crossed with "main character energy".
   - One trader gets a spotlight from above and a deadpan narrator in a bubble over their head: "{N} is walking somewhere. With purpose."
   - For 25 s, every trade they close counts twice, win or lose. The firm's luck gives a loss plot armour.
   - Size S/M.
4. **THE THERMOSTAT.** The office thermostat war.
   - Somebody set it to 16. The screen goes blue and frosty. Toggling the thermostat swings COLD (the market slows) and HOT (volatility up), and two players can fight over it.
   - Size M.
5. **A DAY IN THE LIFE.** A finfluencer films a "day in the life of a trader" TikTok.
   - He follows one player with his phone held out. If their open P&L is green when he stops, the clip goes viral and the firm is paid. If it's red, the comments are not kind.
   - Size M.
6. **ALL LINES.** The boiler-room scene: every desk phone rings at once.
   - The floor runs desk to desk pitching the penny stock. Each answer pays a commission and adds a little Heat.
   - Size L.
7. **MUSICAL CHAIRS.** The office party game, during trading.
   - Music plays, everyone must leave their chair, and the music stops. One chair fewer than players. The one left standing gets the stool.
   - Size M/L.
8. **THE CONGA LINE.** Interns come out of the lift in a conga line that snakes round the floor. Anyone it passes is added to the end for a lap.
   - Size L.
9. **TAKE YOUR KID TO WORK DAY.** A small boy in a suit sits at an empty desk and presses buttons, opening a real small trade in that trader's name. Shoo him, or let him trade.
   - Size M.
10. **SHRED EVERYTHING.** The raid is coming up in 20 s. Paper stacks appear on every desk; carry them to the shredder before the doors open. Every stack left is Heat.
    - Size M.

Also considered and not numbered:
- THE FUNDRAISER: the boss's daughter sells $500 chocolate bars.
- THE MICROWAVED FISH: a stink tag game.
- THE SCREEN SHARE: the boss shares his browser tabs on the TV.
- THE BIG RED BUTTON.

## 3. The critique (a tough reviewer: players aged 10–16, plus her taste)

Scores are 1–5. For **Safe**, 5 means the lowest build risk. The **3 s** column asks whether a 12-year-old gets it from a three-second look.

| # | Idea | Funny | Theme | 3 s | Replay | Safe | /25 | Verdict |
|---|---|---|---|---|---|---|---|---|
| 2 | THE TRUST FALL | 5 | 4 | 5 | 4 | 4 | **22** | BUILD |
| 1 | THE PRINTER GOES BRRR | 4 | 5 | 5 | 3 | 5 | **22** | BUILD |
| 3 | THE MAIN CHARACTER | 5 | 5 | 4 | 4 | 3 | **21** | BUILD |
| 10 | SHRED EVERYTHING | 4 | 5 | 4 | 3 | 3 | 19 | cut: duplicate |
| 6 | ALL LINES | 3 | 5 | 5 | 3 | 1 | 17 | cut: L build |
| 9 | TAKE YOUR KID TO WORK DAY | 4 | 3 | 4 | 3 | 3 | 17 | cut: duplicate |
| 8 | THE CONGA LINE | 5 | 4 | 5 | 2 | 1 | 17 | cut: L build |
| 7 | MUSICAL CHAIRS | 4 | 3 | 4 | 4 | 2 | 17 | cut: no music, M/L |
| 5 | A DAY IN THE LIFE | 4 | 4 | 3 | 3 | 3 | 17 | cut: duplicate |
| 4 | THE THERMOSTAT | 3 | 3 | 2 | 3 | 3 | 14 | cut: mild |

### Notes, one per idea

- **THE TRUST FALL (build).**
  - For: slapstick with a real ragdoll, which she has asked for again and again. "Will they catch me" is humiliation in front of friends, and walking away on purpose is the joke 12-year-olds will play every time.
  - For: it reads in one second (a player leaning back over an X of tape). It is the first event that needs two players to stand somewhere on purpose.
  - For: the outcome is a real luck window, which already feeds TEXT FROM A, BUY THE DIP, VERA, GG EZ and THE SHAKE, so there's nothing new to balance.
  - Against: it interrupts the faller for 10 s. It has to be held server-side, which the drills already do safely.
  - Against: solo needs an NPC to catch, which uses the existing intern rig and `_visitor`.
  - Not a duplicate: nothing else asks players to cover each other physically.
- **THE PRINTER GOES BRRR (build).**
  - For: the meme every kid knows, made literal and turned into a real trade-off. Free money now, and the market moves up later in proportion to your greed. Shorts have a real decision to make in 12 s.
  - For: notes spraying out of a shaking printer reads instantly.
  - Against: GRR MONDAYS already uses the printer, and the 10-15 cut list dropped THE PRINTER as "a mild joke".
  - Answer: that cut was a printer with no mechanic. This one has the strongest mechanic on the list, and the printer is only where it happens. The joke is the money printer, not the jam.
  - Against: the visual is close to THE MONEY GUN firing by itself (notes in the air).
  - Answer: the sign is the opposite (it pays rather than drains), you grab it, and inflation is the payoff.
  - Kept, at weight 1.
- **THE MAIN CHARACTER (build).**
  - For: the Wolf's fourth-wall narration is the film's signature device, and "main character energy" is current. The narrator is the deadpan, straight-faced bit she likes (THE GLOW UP's register), and it's the funniest copy on the list.
  - For: it changes play for real: the main character's closes count twice, so the floor shouts at them.
  - Against: the spotlight sits near THE GLOW UP's look. But THE GLOW UP is a bought stunt about looks; this is a rolled event about trading, and it has no gold.
  - Against: doubling a liquidation would be cruel. Liquidations don't count (the DIAMOND HANDS rule), and luck gives a loss plot armour.
  - Build risk 3: a light welded to a player's head, and a narration sampler.
- **SHRED EVERYTHING (cut).** It's the Enron/Wolf image, but structurally it's THE BRIEFCASE again: carry a thing, the lift doors, the SEC, Heat with a name on it. One per run is enough.
- **ALL LINES (cut).** DeskCalls rings one phone at a time, and a call is a choice card (her ruling: the phone is for answering with a card, not slamming). Ten cards at once means rewriting DeskCalls, which is L.
- **TAKE YOUR KID TO WORK DAY (cut).** It's THE RACCOON (shoo it) plus THE CHAIR (someone at your desk). The "kid opens a trade" twist is a tip that may be wrong, which is a used pattern.
- **THE CONGA LINE (cut).** Steering 1–4 players' bodies along a path through a cluttered floor is L. Played with NPCs only, it's mild.
- **MUSICAL CHAIRS (cut).** The gag is the music stopping, and there is no music clip; every new sound slot is silent until she picks one. Seat geometry and the solo NPC race make it M/L. It also needs everyone out of their chair mid-trade.
- **A DAY IN THE LIFE (cut).** THE FOLLOWERS already does a crowd of phone-holding admirers. "Your P&L shown to everyone" is the "your stats, framed" pattern (GROUP PHOTO, THROWBACK). A camera NPC following a player is M for a reveal kids would read as a tip.
- **THE THERMOSTAT (cut).** It's mild, and the effect (volatility) is invisible. A blue screen tint fights LIGHTS OUT and POOL PARTY for the lighting, and a 12-year-old doesn't get "the thermostat war" in 3 s.
- **Not numbered:**
  - THE FUNDRAISER is a choice card with no payoff kids care about (FAVOR calls already do "pay to please").
  - THE MICROWAVED FISH is hot potato again (THE BRIEFCASE), and solo is dead.
  - THE SCREEN SHARE is a sure tip with a Heat cost, which is DeskCalls' TIP and the INSIDER_TIP item.
  - THE BIG RED BUTTON is a random reward on a press, which reads as a slot machine (no gambling), and there's no button mesh.

**The moderation check for the three built:**
- No uploads. The notes are the money gun's existing `Textures.Note` image, the tape is two flat Parts (tape is flat), and the light is a SpotLight.
- No regulated images, no gambling and no gold.
- No real names: "the main character" and "the narrator" are generic, and no film line is quoted.
- No "!" anywhere; the tests enforce it.

## 4. The three, as built

All three are quiet Fortune rows, so the EventDirector rolls them (tier, budget, variety, one at a time). Fortune draws the telegraph; `OfficeEvents2` draws everything after the land.

**HUD routing:**
- Money and market beats are pushes: `THE FIRM`, or `THE MARKET` for inflation.
- Flavour goes to `THE FLOOR`, which lands in the phone's MESSAGES with a badge.
- The actor's own line is a toast.

### 4.1 THE PRINTER GOES BRRR (`MONEY_PRINTER`)

- **Telegraph** (THE FIRM): "THE PRINTER IS MAKING A NOISE IT HAS NEVER MADE".
- **Land:** `PRN_Printer` (the map's printer, found the way GRR MONDAYS finds it) shakes ±`JIGGLE` studs and sprays notes (a ParticleEmitter with `Textures.Note`, the money gun's air note) for `SECONDS`.
  - **GRAB IT** (E, hold 0.15 s, 0.5 s cooldown per player) books `GRAB` × quota for the firm, in the grabber's name, up to `MAX_TOTAL` × quota in all. When that runs out it stops early: "THE PRINTER HAS RUN OUT OF PAPER".
  - Push (THE FIRM): "THE PRINTER IS PRINTING MONEY / Grab it at the printer, $X a grab. Every note is inflation. Shorts, take note."
  - Floor: "IT HAS BEEN CALLED ABOUT THE PRINTER. IT says it is working as intended".
  - The grabber's first toast: "+$X. It is still warm."
- **The stop:** INFLATION. Every ticker gets one market shock of `BASE + PER_GRAB × grabs`, capped at `MAX`. GOLD moves × `GOLD_MULT`. newsSensitivity is divided out, so the move is the same on every ticker.
  - Push (MARKETS): "INFLATION. EVERYTHING IS UP 3% / 10 grabs, $4,000 printed. Gold has noticed."
  - Floor: "[NAME] grabbed the most. They are calling it quantitative easing", or "Nobody took any. It has gone in the shredder".
- **The bell:** the printer stops and is put back exactly. There's no inflation and no grabs after the bell.
- **Never rolls** without a printer in the map, while it's already printing, or with less than `SECONDS + MIN_LEFT` of the day left.

### 4.2 THE TRUST FALL (`TRUST_FALL`)

- **Telegraph** (THE FIRM): "HR HAS BOOKED A TEAM-BUILDING EXERCISE".
- **Land:** a random trader who isn't ragdolled, crawling, held by a scene or already anchored. They're stood up out of the chair (SeatSafe), held (anchored, walk 0) and turned to face away from the clearest patch of floor (8 directions tried, checked for desks and steps).
  - An X of off-white floor tape goes down `SPOT_BACK` studs behind them.
  - Push (THE FIRM): "[NAME] IS GOING TO FALL BACKWARDS IN 10 SECONDS / Stand on the tape behind them. Caught: the firm is lucky for 40 s. Dropped: a team-building weekend, $X."
  - Floor: "[NAME] HAS CROSSED THEIR ARMS AND CLOSED THEIR EYES. HR is filming it".
  - Toast: "YOU ARE GOING TO FALL BACKWARDS. TRUST THEM."
- **Solo** (no other trader on the floor): an intern comes up in the lift and walks to the tape. He catches at `INTERN_CHANCE`, plus `INTERN_LUCK` while the firm is lucky, decided at the land. Otherwise he steps aside at the last moment.
- **The fall:**
  - **Caught** (any other player within `CATCH_RADIUS` of the tape, or the intern):
    - The faller leans back `TILT_DEG` about their heels, holds `CAUGHT_HOLD`, and is stood back up.
    - The firm gets `LUCK` s of the bull's luck (`fortune:addLuck`).
    - Push: "[A] AND [B] CAUGHT [NAME] / The team has been built. Everybody is lucky for 40 seconds."
  - **Dropped:**
    - The faller is let go and ragdolled backwards (`Bodies:ragdoll`, `RAGDOLL_SECONDS`, pushed back), and the firm pays `FEE` × quota (never overdrawn).
    - Push: "NOBODY CAUGHT [NAME] / HR has booked a team-building weekend. -$X."
    - Floor: "THE INTERN STEPPED ASIDE TO TAKE A CALL", "THE INTERN WAS STILL WALKING OVER", "2 PEOPLE WATCHED. NOBODY MOVED" or "THE FLOOR WAS EMPTY. THEY KNEW THAT", each with "HR would like a word".
  - **Already on the floor** (a liquidation ragdoll got there first): let go, no luck and no fee. Floor: "...FELL OVER BEFORE THE TRUST FALL. The market got there first".
- **The bell, a leave or a respawn:** let go upright, the tape up, no luck, no fee. A watchdog lets go after `MAX_HOLD` s whatever happens.

### 4.3 THE MAIN CHARACTER (`MAIN_CHARACTER`)

- **Telegraph** (THE FIRM): "SOMEBODY HAS FOUND THE SPOTLIGHT".
- **Land:** one trader with a body. Anyone holding a position is `HOLDER_WEIGHT` times as likely to be picked.
  - A SpotLight is welded `LIGHT.UP` studs above their head, shining down.
  - The narrator's bubble (`shared/SpeechBubble`, the cast's own bubble, half studs, half pixels) sits over their head.
  - Push (THE FIRM): "[NAME] IS THE MAIN CHARACTER / For 25 s every trade [Name] closes counts twice. Win or lose."
  - Floor: "A NARRATOR HAS BEEN ASSIGNED TO [NAME]. Nobody else got one".
- **The narrator** samples every 0.4 s. Trade lines have priority and come at most every `TRADE_GAP` s; the others at most every `LINE_GAP` s. Each kind has a random line from `MAIN.LINES`:
  - an opening (with its own line at x25 or more)
  - a win, a loss, a liquidation, plot armour
  - falling over, sitting, standing, walking, standing still for `IDLE_AFTER` s
  - standing next to another player (they're "an extra")
  - filler after `FILLER_AFTER` s of nothing
  - the intro and the outro ("And that was the episode.")
- **Closes inside the episode:**
  - The extra `(MULT − 1) × net` is credited to or taken from the Bank, in their name, capped at `CAP` × quota each way.
  - Push: "[NAME]'S TRADE COUNTED TWICE. +$X / The main character wins." or "...-$X / The main character does not always win."
  - Liquidations don't count; the narrator just notes it ("This was not in the script.").
  - While the firm is lucky (the bull, a made shot, a trust fall caught), a loss has plot armour and counts once. Floor: "[NAME] LOST, WITH PLOT ARMOUR. It counted once".
  - Somebody else's close is never doubled.
- **The end:**
  - Floor: "THE EPISODE IS OVER. [NAME] CLOSED NOTHING. It was a filler episode" or "THE EPISODE IS OVER. +$X. [Name] has been renewed for nothing".
  - The light goes and the bubble fades.
- **The bell, a leave or a respawn:** the episode ends at once, and nothing is doubled after it.

## 5. How to fire them in Studio

**Dev panel:**
- **PLAYTEST tab:** section **11 · EVENTS R2** lists all of them in order.
- **EVENTS tab:**
  - `events2.printer`: the row, with its telegraph.
  - `events2.printerNow`: prints now and books one grab for you.
  - `events2.fallCatch`: you fall in 14 s, and the intern comes up and catches.
  - `events2.fallDrop`: you fall in 10 s, and nobody comes.
  - `events2.fallFriend`: the real thing. A second player stands on the tape, or, solo, the intern rolls.
  - `events2.mainMe`: you're the main character, 25 s.
  - `events2.mainShort`: a 10 s episode.
- **Auto-listed Fortune rows:** FORTUNE · BLESSINGS **THE PRINTER**, and FORTUNE · CURSES **THE TRUST FALL** and **THE MAIN CHARACTER**.

All of them need a trading day.

**BS_Debug:**
```lua
local h = game:GetService("ServerStorage").BS_Debug
h:Invoke("fortune", "trigger", "MONEY_PRINTER")
h:Invoke("fortune", "trigger", "TRUST_FALL")
h:Invoke("fortune", "trigger", "MAIN_CHARACTER")
h:Invoke("officeEvents2", "__get", "lastPrinter")  -- grabs, byWho, paid, cap, inflation, result, top
h:Invoke("officeEvents2", "__get", "lastFall")     -- faller, spot, blocked, catchers, catchLabel, internNote, result, fee, luck
h:Invoke("officeEvents2", "__get", "lastMain")     -- who, closes, won, lost, extra, armour, liquidations, lines, result
h:Invoke("tests", "run", "OfficeEvents2")
```

## 6. The knobs (`src/shared/ConfigLate.luau`, the EVENTS R2 block at the end)

| Knob | Default | What it does |
|---|---|---|
| Row `weight` (all three) | 1 | Share of its Fortune pool. |
| `EVENT_TIERS` | 0 / 0 / 1 | MONEY_PRINTER / TRUST_FALL / MAIN_CHARACTER. 1 keeps the doubling off day 1. |
| `EVENT_DIRECTOR.SECONDS` | 18 / 18 / 30 | How long each holds the floor after its telegraph. |
| `EVENT_DIRECTOR.WILD.TRUST_FALL` | 1 | Somebody ends up on the floor. |
| `PRINTER.SECONDS` / `MIN_LEFT` | 12 / 8 | How long it prints, and the margin before the bell. |
| `PRINTER.GRAB` / `MAX_TOTAL` | 0.004 / 0.08 | Of quota: a grab, and the most it prints. CLIENT_TIP is 0.08. |
| `PRINTER.GRAB_HOLD` / `GRAB_COOLDOWN` / `PROMPT_DIST` | 0.15 / 0.5 / 8 | The prompt. |
| `PRINTER.INFLATION.BASE / PER_GRAB / MAX / GOLD_MULT` | 0.015 / 0.0015 / 0.05 / 2 | The move on every ticker when it stops. |
| `PRINTER.NOTES` | rate 26, speed 7–12, size 0.7, life 1.6–2.4 s, spread 35°, fall 0.12, drag 1.2 | The spray. |
| `PRINTER.JIGGLE` | 0.04 | Studs the printer shakes. 0 keeps it still. |
| `TRUST_FALL.COUNTDOWN` / `MIN_LEFT` | 10 / 20 | |
| `TRUST_FALL.SPOT_BACK` / `CATCH_RADIUS` | 3.0 / 2.6 | Where the tape goes, and how close counts as catching. |
| `TRUST_FALL.TILT_DEG / TILT_TIME / CAUGHT_HOLD` | 32 / 0.35 / 1.2 | The caught lean. |
| `TRUST_FALL.LUCK` | 40 | Seconds of luck when caught. |
| `TRUST_FALL.FEE` | 0.03 | Of quota, when dropped. |
| `TRUST_FALL.RAGDOLL_SECONDS / PUSH` | 3 / 7 | The drop. |
| `TRUST_FALL.INTERN_RIG / INTERN_SPEED / INTERN_CHANCE / INTERN_LUCK` | INT_Intern / 18 / 0.5 / 0.3 | The solo catcher. |
| `TRUST_FALL.TAPE_COLOUR / TAPE_SIZE` | off-white / 0.22 × 0.02 × 1.7 | The X. |
| `TRUST_FALL.MAX_HOLD` | 25 | The watchdog. |
| `MAIN.SECONDS / MIN_SECONDS / MIN_LEFT` | 25 / 10 / 8 | The episode. |
| `MAIN.MULT` / `CAP` | 2 / 0.08 | How many times a close counts, and the most extra each way (of quota). |
| `MAIN.PLOT_ARMOUR` | true | While lucky, a loss counts once. |
| `MAIN.HOLDER_WEIGHT` / `BIG_LEVERAGE` | 2 / 25 | The pick, and the x25 opening line. |
| `MAIN.LINE_GAP / TRADE_GAP / IDLE_AFTER / NEAR / FILLER_AFTER` | 3 / 1 / 4 / 6 / 6 | The narrator's pace. |
| `MAIN.BUBBLE_ABOVE` | 2.4 | Studs above the head. |
| `MAIN.LIGHT` | up 6, brightness 6, range 16, angle 45, warm white, shadows on | The spotlight. |
| `MAIN.LINES.*` | 3–4 lines each | The narrator. `{N}` the main character, `{A}` the ticker, `{L}` the leverage, `{M}` somebody else. The tests reject any other placeholder and any "!". |
| `SOUNDS.PRINTER / CATCH / THUD` | id 0 (silent) | Slots for when she picks clips (the sound feedback loop). |

## 7. Files

**New:**
- `src/server/Services/OfficeEvents2.luau`: all three bodies, the grab prompt and the dev actions.
- `src/server/Dev/Tests/OfficeEvents2.luau`: the suite (order 64), 12 tests.
- `docs/notes/EVENTS_ROUND2_2026-10-17.md`: this doc.

**Edited:**
- `src/shared/ConfigLate.luau`: the EVENTS R2 block just before the final `end`.
- `src/server/Main.server.luau`: the guarded EVENTS R2 block right after OFFICE GAMES (`svc.officeEvents2`).
- `src/server/Services/DevPanel.luau`: the PLAYTEST section **11 · EVENTS R2**, seven rows.

There's no client script. The grab prompt carries OfficeGames' tag (`BS_OfficePrompt`, `BSOn`), so `OfficeGames.client` gates it like its own. The bubble animates through the existing `SpeechBubbles.client`. There are no new remotes and no uploads.

## 8. Studio checks (in this order)

1. Run `h:Invoke("tests", "run", "OfficeEvents2")` in Play, with a character. The fall and light tests skip without one and say why. The printer tests skip if `PRN_Printer` isn't in the map.
2. **The printer:**
   - Do the notes come out of the top of the printer, and read as notes and not as squares? `Textures.Note` on a ParticleEmitter has never been seen.
   - Is the 0.04 jiggle visible but not silly?
   - Is GRAB IT reachable from the front (`PROMPT_DIST` 8)?
   - Does the printer land back exactly where it was? GRR MONDAYS' white-out must still come out of it afterwards.
3. **The inflation:** a 1.5–5% move on every ticker at once. Watch an x50 short get liquidated, and decide whether `MAX` 0.05 is too cruel.
4. **The trust fall:**
   - Is the faller turned so the tape is on clear carpet, not under a desk? The test logs `blocked`.
   - Does the 32° lean look like a catch, and stay above the floor?
   - Does the dropped ragdoll fall backwards? `Bodies:ragdoll`'s push was written for forward slumps.
   - Solo: does the intern reach the tape within 10 s from the lift on the real nav? Use `events2.fallFriend` solo several times and read `lastFall.internNote`. If he's often "late", raise `INTERN_SPEED` or `COUNTDOWN`.
   - Two players: the second player stands on the tape and catches. Check the X is visible enough to aim for.
5. **The main character:**
   - Is the SpotLight visible on the carpet under office lighting? Raise `BRIGHTNESS` or lower `UP` if not.
   - Does the bubble sit clear of the player's own chat bubble?
   - Read a whole episode: do the lines come at a readable pace, not too chatty?
   - Open and close a small trade during the episode, and check the doubled push and the Bank.
6. **The bell mid-everything:** the faller is let go upright, the light goes, and no inflation comes after it.

## 9. Risks

- **Holding a player.** The trust fall anchors the faller's root for up to 10 s (14 s from the dev panel). The release path runs from the resolve, the bell, a leave, a respawn and a 25 s watchdog. If something else anchors the same player meanwhile (a drill carry, an arrest), whichever releases last wins. `canFall` refuses anyone already anchored, ragdolled, crawling or held by a drill.
- **The ragdoll's direction.** If `Bodies:ragdoll` still pitches forward with a backward push, the drop reads wrong. The fix is in `TRUST_FALL.PUSH` or a `backward` option in Bodies.
- **Inflation is a whole-market shock.** It's capped at 5%, but on top of a SHORT SQUEEZE it could stack. The director runs one event at a time, but market events have their own schedule.
- **Doubling is real money:** up to 8% of quota each way per episode. It's tier 1, so never day 1.
- **The light and the bubble live on the player's character.** A respawn ends the episode. A layered head may put the bubble high.
- **The printer jiggle moves a map model.** If any of its parts is welded to the floor, it won't move (harmless). If GRR MONDAYS fires at the same moment, both put it back to their own saved pivot, which is the same pivot.
