--!strict
--[[
	DevPanel — the one door from a client into the developer tooling.

	A Studio playtest could already do all of this through ServerStorage.BS_Debug
	and the command bar. What it could not do was let the owner stand on the
	floor of a LIVE server with three friends and say "fire the chimp now", or
	run the test suite in the real place with real latency. This module is that,
	and because it is a door from the client into the server, most of this
	header is about who is allowed through it and what they can reach once they
	are.

	── THE SECURITY MODEL ─────────────────────────────────────────────

	  1. AUTHORISED ON EVERY REQUEST, SERVER-SIDE. Not once at join, not by a
	     flag the client holds. Every DevRequest runs `_authorised(plr)` before
	     it looks at anything else in the packet:
	         Studio                          -> allowed (RunService:IsStudio())
	         live, Config.DEV.LIVE = false   -> refused, always
	         live, UserId in DEV.USER_IDS    -> allowed
	         live, rank in DEV.GROUP_ID >= DEV.MIN_RANK -> allowed
	         (PRELIVE 2026-10-22: MIN_RANK is 255, the owner; never lower)
	     The group rank is a yielding web call, so it is cached per UserId for
	     the session (a FAILED lookup is retried after RANK_RETRY seconds rather
	     than cached as a refusal forever). The consequence worth knowing: a
	     rank change mid-session is not seen until that player rejoins.

	  2. THE CLIENT IS NEVER TRUSTED FOR ANYTHING. It sends an action id and an
	     args table. The id is looked up in a FIXED registry built here at
	     construction; nothing in the packet is ever used as a method name, a
	     service name, a player name or an amount without passing a typed
	     schema first (enum lists, number ranges, whole-number checks). There is
	     no "call service X method Y" path from a client, on purpose — that is
	     what BS_Debug is, and BS_Debug is Studio-only and has no remote.

	  3. UNAUTHORISED PLAYERS GET NOTHING. No hello, so their client builds no
	     UI at all (not a hidden one — none). A privileged request from them
	     gets a flat "Not authorised." and is logged ONCE per player per server,
	     so a spamming client cannot flood the console. `op = "hello"` is the
	     one question anybody may ask ("am I a dev?"), and an unauthorised
	     player's answer is `nil`, unlogged, identical to the remote not
	     existing.

	  4. EVERY MUTATING ACTION TAINTS THE RUN — before AND after it runs.
	     Round:markDevTainted means the run pays no Cash, writes no history and
	     never reaches a leaderboard (Main's ending listener checks it). BEFORE,
	     because several actions can reach an ending synchronously (NEXT DAY on
	     the final day cashes out inside the call, and the listener that pays
	     runs inside `_enter`). AFTER, because START RUN resets the flag as part
	     of starting — tainting only before would leave a dev-started run clean.
	     The three ENDINGS additionally REFUSE to run if the taint did not take:
	     an ending on an untainted run pays real Cash into the caller's real
	     profile, which is exactly the accident this whole system exists to stop.

	  5. STUDIO-ONLY STAYS STUDIO-ONLY. The DATA actions (Save:devReset,
	     Save:devDropRuns), the stunts (Stunts:devFire / devTip) and the pen and
	     coffee takes (Interactables:debugTake) are guarded on IsStudio INSIDE
	     their own services. They are flagged `studioOnly` here as well, so a
	     live panel shows them greyed with the reason instead of a button that
	     fails, and so the refusal comes from this module in plain words. This
	     module never routes round a service's own Studio guard.

	  6. RATE LIMITED per player, server-side (RATE for anything that does
	     something, QUERY for reads). The client throttles its own clicks too,
	     but that is manners, not security.

	  7. ONE BROKEN ACTION CANNOT THROW OUT OF THE HANDLER. Every action runs in
	     pcall, and so does the whole request. A service that is missing in
	     this server (SetPieces, Stunts and Interactables are all guarded loads
	     in Main) makes its actions refuse with the service's name rather than
	     erroring. The error text goes back to an AUTHORISED caller only;
	     anybody else gets "Not authorised." (S1, 2026-10-05).

	  8. WHERE, NOT JUST WHO (S1, 2026-10-05). Config.DEV.LIVE stays true on
	     purpose — the owner uses MATCHMAKING SELF-TEST and INFO live — but a
	     dev in a PUBLIC server must not be able to fire events, move the
	     Bank, arrest people, preview, grant items or run the tests on
	     strangers. Services/DevGate decides, on EVERY request:
	         Studio                                            -> everything
	         private/reserved server, every player a developer -> everything
	         anywhere else                                     -> READ-ONLY only
	     READ-ONLY = `mutates == false`, not studioOnly, and one of: group
	     INFO, an id ending ".state" / ".report", `liveSafe = true`, or
	     mm.selfTest (reserves an empty server and deletes its ticket; it
	     touches no run). Everything else — every mutating action, the
	     PREVIEW room, the ENDINGS take-downs, the station takes, the data
	     grants, RUN TESTS — is refused with the reason, and greyed in the
	     list ("PRIVATE SERVER ONLY"). Dev/TestRunner checks DevGate again in
	     its own refusal. BANK, HEAT and MARKET actions are also
	     `requiresTaint`: if the run cannot be marked dev-tainted they refuse.

	── WHAT IS IN THE REGISTRY ────────────────────────────────────────
	Groups, in tab order: PLAYTEST, TESTER (2026-10-18, Dev/Tester), RUN, EVENTS, SCENES, STUNTS, PRANKS, PEN/COFFEE, HEAT,
	BANK, MARKET, ENDINGS, DATA, MATCHMAKING, PREVIEW, INFO. TESTS is a tab on the
	client, driven by the `tests` / `runTests` ops, because it streams rather
	than returns. Its suite buttons come from runner:list(), which discovers
	every module in Server.Dev.Tests on each call, so a new suite (Preview)
	gets its button with no edit here or on the client.

	MATCHMAKING. SELF-TEST is Party:selfTest — reserve a GAME server, write
	its launch ticket, read it back, delete it — and prints the multi-line
	report in the log. It is `mutates = false`: nothing about a run changes,
	and a reserved server nobody teleports to never starts. SOLO TELEPORT NOW
	is Party:solo(you, "Intern"), the real button: in a live server it
	reserves a floor server and teleports you there, and THAT run is a real
	one on another server (it pays out like any solo run, exactly as pressing
	SOLO in the menu would — this panel adds no new way to earn anything). In
	Studio, or when the reserve fails, it runs the day here, and that path
	starts a run in THIS server, so it is `mutates = true` and taints it.

	PREVIEW. Server.Dev.PreviewRoom lays every PropLibrary / SetPieces asset
	out on a lit platform far above the office. OPEN builds it if missing,
	remembers where your character stood, and puts you on the platform facing
	the first row; BACK puts you exactly where you were. These are
	`mutates = false` ON PURPOSE: they touch a Workspace folder nobody else
	uses and the calling dev's own character position, and nothing in the
	round, the bank, the market or any service — tainting would throw away a
	real run for looking at a lamp. In the MENU role the character is frozen
	CLIENT-side (MenuController anchors the root, zeroes WalkSpeed/Jump, sinks
	movement input, and holds the camera Scriptable), so the server cannot
	undo it: OPEN also sends DevEvent `preview` and the dev-panel client
	snapshots and releases each piece, restoring the exact snapshot on BACK
	(see client/DevPanel.client.luau, "THE PREVIEW ROOM").

	The EVENTS lists are built from Config at construction —
	Config.FORTUNE_EVENTS, Config.COLOUR_EVENTS and Config.EVENTS (the market
	table) — so a new row appears on the panel with no edit here. One button per
	row, because "fire the chimp" should be one click and not a dropdown.

	Market events have no public trigger in Events.luau. They are queued the
	way `_scheduleDay` queues them (a row in `_scheduled` due one telegraph from
	now), so they telegraph, land and end through Events' own tick exactly like
	a natural one. Nothing here shortcuts the telegraph; Events' header says
	nothing may.

	THE DAY CLOCK. FREEZE sets Round.timeLeft to a day and re-broadcasts; it
	deliberately does NOT re-enter TRADING through `_enter`, because every
	phase listener would hear a second TRADING — Events would re-roll the day's
	schedule and Stunts would re-arm everybody's once-a-day. Events, Fortune and
	News keep their own day clocks and are not affected, which is the point: the
	day keeps happening, it just never ends. UNFREEZE puts back what was left.

	NEXT DAY walks Round's own methods in order (settle, debrief, shop, prep,
	trading) and stops honestly where the real loop would: a short day is left
	to collapse, and the final day cashes out. `_settle` called by hand does not
	schedule the collapse — Round:tick does that — so this module schedules it,
	the same task.delay Round uses, or the run would sit in SETTLEMENT forever.

	── THE PROTOCOL ───────────────────────────────────────────────────
	    DevRequest { op = "hello" }                -> hello packet, or nil
	    DevRequest { op = "list" }                 -> { ok, groups, actions, tests }
	    DevRequest { op = "run", id, args }        -> { ok, message }
	    DevRequest { op = "tests" }                -> { ok, available, running, tests }
	    DevRequest { op = "runTests", filter }     -> { ok, message }  (then streams)
	    DevEvent   { kind = "hello", dev = true, ... }       S->one, authorised only
	    DevEvent   { kind = "test", result }                 S->requester, per test
	    DevEvent   { kind = "testsDone", summary }           S->requester
	    DevEvent   { kind = "log", who, display, id, ok, message }  S->other devs
	    DevEvent   { kind = "preview", on, target?, back? }  S->the dev being moved
	               (on = true: release the menu freeze, stand at `target`;
	                on = false: restore the snapshot, stand at `back`)

	The runner contract (Server.Dev.TestRunner, another lane's file):
	    runner:list()                    -> { { id, suite, name } }
	    runner:run(filter?, onProgress)  -> { passed, failed, skipped, results }
	    runner:isRunning()               -> boolean
	`runner` may be nil; the TESTS tab says so.

	WIRED BY MAIN AS:
	    local devPanel = require(Services.DevPanel).new({ svc = svc, runner = testRunner })
	    -- inside a pcall: developer tooling must never stop a live server booting
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local PlaceRole = require(Shared.PlaceRole)
local Format = require(Shared.Format)

local DEV: any = (Config :: any).DEV or {}
local IS_STUDIO = RunService:IsStudio()

-- Anything that does something: at least GAP apart, at most MAX per WINDOW.
local RATE = { GAP = 0.2, WINDOW = 10, MAX = 30 }
-- Reads (list, tests, hello): looser, but still bounded.
local QUERY = { GAP = 0.05, WINDOW = 10, MAX = 60 }
-- A failed group-rank lookup is retried after this many seconds.
local RANK_RETRY = 60
-- A "frozen" day: long enough that nobody will ever see the bell.
local FREEZE_SECONDS = 24 * 3600
-- The teammate who does not exist, for arresting without losing a player.
local GHOST = "DEV_GHOST"

local MAX_MESSAGE = 1500
local MAX_DETAIL = 2000
local MAX_RESULTS_IN_SUMMARY = 300

-- TESTER (2026-10-18): TESTER second (Dev/Tester: golf, toys, every cosmetic on loan)
local GROUPS = { "PLAYTEST", "TESTER", "RUN", "EVENTS", "SCENES", "STUNTS", "PRANKS", "PEN/COFFEE", "HEAT", "BANK", "MARKET", "ENDINGS",
	"DATA", "MATCHMAKING", "PREVIEW", "INFO" }

--[[
	THE PLAYTEST TAB (2026-10-05; was the NEW tab): exactly the owner's
	playtest checklist, in her order, so she never hunts through tabs. Each
	row is an ALIAS of an action registered in its home group: no logic lives
	here. `targets` are tried in order and the first registered one wins.
	Resolved at list time, because Mechanics, Passes and the late Main blocks
	register their actions after _build. The sub line is WHAT TO LOOK FOR,
	not how it is wired; it wraps (the rows carry `wrap`). Row ids stay
	"new.<i>" internally. Dev/Tests/DevPanel.luau checks every row resolves.
]]
local LOOK_LIQUIDATE = "bullet time spins around you, numbers readable; ragdoll + ankle drag looks funny, no clipping"
local LOOK_SHOT = "everyone in frame, camera not in a wall, back in your chair after; try while running"
local NEW_LIST: { any } = {
	-- 0. set up
	{ "0 · SET UP", "START RUN", "a fresh run, day 1, you at your desk", { "run.start" } },
	{ "0 · SET UP", "BEGIN TRADING", "the market opens; most rows below need it", { "run.beginTrading" } },
	{ "0 · SET UP", "FREEZE DAY CLOCK", "the bell never comes while you test", { "run.freeze" } },
	{ "0 · SET UP", "UNFREEZE DAY CLOCK", "the day runs again", { "run.unfreeze" } },
	{ "0 · SET UP", "STAND EVERYONE UP", "undo ragdolls, crawls, the sneeze's props", { "bodies.tidy" } },
	{ "0 · SET UP", "STOP THE SOUNDBOARD", "silence whatever the board is playing", { "sound.stop" } },
	-- 1. camera shots
	{ "1 · CAMERA SHOTS", "LIQUIDATE ME", LOOK_LIQUIDATE, { "bodies.liquidation" } },
	{ "1 · CAMERA SHOTS", "BULLET TIME ONLY", "the orbit alone; your camera normal after", { "bodies.bullet_time" } },
	{ "1 · CAMERA SHOTS", "THE GROUP PHOTO", LOOK_SHOT, { "scene.groupPhoto" } },
	{ "1 · CAMERA SHOTS", "THE ASSEMBLE SHOT", LOOK_SHOT, { "scene.assemble" } },
	{ "1 · CAMERA SHOTS", "THE ELEVATOR", "10 s of silence framed well; camera normal after; try while running", { "scene.elevator" } },
	-- 2. on your avatar
	{ "2 · ON YOUR AVATAR", "THE GLOW UP", "the shades sit on your face", { "stunt.glowUp" } },
	{ "2 · ON YOUR AVATAR", "GG FRICKING EZ", "press SAY IT; the crown sits on your head", { "mech.gg" } },
	{ "2 · ON YOUR AVATAR", "GRR MONDAYS", "the white-out, the bear's photo, the FACEPLATE post, the TV card", { "scene.grrMondays" } },
	{ "2 · ON YOUR AVATAR", "WIPE THE INK OFF", "you look like you again", { "scene.tonerOff" } },
	{ "2 · ON YOUR AVATAR", "THE SNAP", "four suits, one per snap", { "stunt.snap" } },
	{ "2 · ON YOUR AVATAR", "THE PUMP", "the arms inflate; the push-up pose", { "stunt.pump" } },
	{ "2 · ON YOUR AVATAR", "LONG AND NARROW", "you, stretched for 60 s, then back", { "prank.LONG_NARROW" } },
	-- 3. the new models
	{ "3 · THE NEW MODELS", "IT'S ME IT'S VERITY", "the ball hops, sits on your desk, wrong face, chat bubble", { "mech.vera" } },
	{ "3 · THE NEW MODELS", "THE RACCOON", "on your desk, and reads as a raccoon", { "scene.raccoon" } },
	{ "3 · THE NEW MODELS", "SHOO", "the raccoon leaves, and will not hurry", { "scene.shoo" } },
	{ "3 · THE NEW MODELS", "THE CUFFS", "the officer; the cuffs on your wrists", { "scene.cuffs" } },
	{ "3 · THE NEW MODELS", "SPOOKY SEASON", "pumpkins and the ghost, nothing inside a desk", { "scene.spooky" } },
	{ "3 · THE NEW MODELS", "THINGS TO SAY", "the mentor's flipchart reads cleanly", { "scene.thingsToSay" } },
	{ "3 · THE NEW MODELS", "ANOTHER MANGO", "the intern, the mango, the laughing floor", { "scene.anotherMango" } },
	{ "3 · THE NEW MODELS", "THE MONEY PILE", "the forklift, the stack, the NPC on top", { "scene.moneyPile" } },
	{ "3 · THE NEW MODELS", "THE BURN", "the fire, the PROP notes, the fire department", { "stunt.burn" } },
	{ "3 · THE NEW MODELS", "THE CHIMP", "his little suit and tie; the jacket back clean", { "scene.chimp" } },
	{ "3 · THE NEW MODELS", "A BANANA PEEL", "in front of you: walk onto it", { "scene.peel" } },
	{ "3 · THE NEW MODELS", "THE WARDROBE PASS (FREE)", "the four suits, in the shop", { "data.devWardrobe" } },
	{ "3 · THE NEW MODELS", "GOLD FLEX KIT (FREE)", "the gold gun, your face on the notes", { "data.devGoldFlex" } },
	{ "3 · THE NEW MODELS", "EXTRA LOADOUT SLOTS (FREE)", "three loadouts, in the shop", { "data.devLoadout" } },
	{ "3 · THE NEW MODELS", "THE FLOOR BOSS (FREE)", "the nameplate panel, in the shop", { "data.devFloorBoss" } },
	{ "3 · THE NEW MODELS", "SIT ME AT THE CORNER DESK", "desk turns gold, nameplate shows", { "stunt.cornerDesk" } },
	-- 4. sound (the soundboard rows are appended below)
	{ "4 · SOUND", "THE SNEEZE (YOU)", "the desk flip lands on the ACHOO", { "bodies.sneeze" } },
	{ "4 · SOUND", "ANOTHER MANGO", "the line is not cut off", { "scene.anotherMango" } },
	{ "4 · SOUND", "RING A DESK PHONE", "ring-ring, pause", { "calls.ring" } },
	{ "4 · SOUND", "THE HR MEETING", "\"what a good boy\" at the sticker", { "scene.hrMeeting" } },
	{ "4 · SOUND", "STOP THE SOUNDBOARD", "stops whatever the soundboard is playing", { "sound.stop" } },
	"SOUNDBOARD",
	-- 5. pacing
	{ "5 · PACING", "EVENT DIRECTOR REPORT", "today's budget, starts and refusals. Then play days 1–3 with the panel closed", { "dir.report" } },
	-- 6. screens
	{ "6 · SCREENS", "BOSS FIGHT", "the bar never covers a banner", { "mech.boss" } },
	{ "6 · SCREENS", "REPLY ALL", "the email on every terminal", { "scene.replyAll" } },
	{ "6 · SCREENS", "TEXT FROM A", "the tip, as a text on your phone", { "fortune.TEXT_FROM_A", "colour.TEXT_FROM_A", "market.TEXT_FROM_A" } },
	{ "6 · SCREENS", "AIR A FLOOR DESK BULLETIN", "the TV, the LIVE card, the phone", { "news.bulletin" } },
	-- 7. two players
	{ "7 · TWO PLAYERS", "THE GROUP PHOTO", "both of you in frame, both back in your chairs", { "scene.groupPhoto" } },
	{ "7 · TWO PLAYERS", "THE ASSEMBLE SHOT", "both of you in the orbit", { "scene.assemble" } },
	{ "7 · TWO PLAYERS", "FIRE DRILL", "whoever stays at a desk is carried out", { "scene.fireDrill" } },
	{ "7 · TWO PLAYERS", "THE CHEST THUMP", "both get the beat; keep it together", { "mech.chant" } },
	{ "7 · TWO PLAYERS", "CASH OUT (THE LEAVING DO)", "the card and the party, on both screens", { "end.cashout" } },
	{ "7 · TWO PLAYERS", "ARREST A GHOST TEAMMATE", "the cuff beat, the bail card on both", { "heat.arrestGhost" } },
	{ "7 · TWO PLAYERS", "POST BAIL", "paid from the Bank; the cell empties", { "heat.bail" } },
	-- 8. money -- M1 (2026-10-05): what people buy (Services/MoneyMoments). All free in Studio.
	{ "8 · MONEY", "MAKE IT RAIN (FREE)", "20 s of notes over every desk, your face on each; banner COURTESY OF you; the register rings once", { "money.rain" } },
	{ "8 · MONEY", "THE BAND (FREE)", "the chimps lap the floor; you can still trade the whole time; banner HIRED BY you", { "money.band" } },
	{ "8 · MONEY", "STAND ME AT THE BELL", "a brass bell by the lift, not in anybody's way; plaque reads cleanly", { "money.toBell" } },
	{ "8 · MONEY", "RING THE BELL (FREE)", "the bell rocks, everyone hears it (placeholder: is \"ding\" a bell?), banner RUNG BY you", { "money.bell" } },
	{ "8 · MONEY", "TWO RAINS AT ONCE", "the second waits; it starts 45 s after the first ends, not on top of it", { "money.queueTwo" } },
	{ "8 · MONEY", "THE DESK MOVES (FREE)", "four new rows in the emote list: slow clap, sell, desk lean, finger guns", { "money.deskMoves" } },
	{ "8 · MONEY", "THE SLOW CLAP", "palms meet in front of the chest; slow", { "money.emote.SLOW_CLAP" } },
	{ "8 · MONEY", "SELL", "the right hand at the ear, the left hand out", { "money.emote.PHONE_SELL" } },
	{ "8 · MONEY", "THE DESK LEAN", "leaning back, both hands behind the head, not through it", { "money.emote.DESK_LEAN" } },
	{ "8 · MONEY", "FINGER GUNS", "both arms out pointing, two little kicks", { "money.emote.FINGER_GUNS" } },
	{ "8 · MONEY", "THE EXECUTIVE PACKAGE (FREE)", "all five at once: suits, gold gun, the chant, loadouts, the corner desk", { "money.executive" } },
	{ "8 · MONEY", "GOLD FLEX, NO CASH GUN", "the pass alone puts a gold money gun in your backpack", { "money.goldFlex" } },
	{ "8 · MONEY", "THE FIRST-PURCHASE CARD", "one card, no timer, CLOSE works, navy and gold", { "money.offer" } },
	{ "8 · MONEY", "TAKE THE M1 PASSES BACK", "the emotes, the bundle and the gun go away", { "money.passesOff" } },
	{ "8 · MONEY", "MONEY MOMENTS STATUS", "the queue, the gap, the stand", { "money.status" } },
	-- 9. OCT6 F6: the owner's outfits (docs/OUTFITS.md)
	{ "9 · OUTFITS", "THE CUFFS (POLICE OUTFIT)", "the officer in the police hat, vest, shirt and trousers", { "scene.cuffs" } },
	{ "9 · OUTFITS", "FIRE DRILL (TURNOUT SUIT)", "the firefighter in the khaki suit with the yellow bands; the helmet sits on his head", { "scene.fireDrill" } },
	{ "9 · OUTFITS", "GRR MONDAYS (THE TEDDY)", "the catalog teddy takes the photo, phone in its paw; then the hazmat crew", { "scene.grrMondays" } },
	{ "9 · OUTFITS", "THE HAZMAT CREW", "yellow and red suits, faces showing; one mops, one meters, they leave", { "scene.hazmat" } },
	{ "9 · OUTFITS", "THE GLOW UP (GOLD CAPE)", "the gold cape for the stunt, gone after", { "stunt.glowUp" } },
	{ "9 · OUTFITS", "AMBIENT: THE WORM", "an intern does the worm across the floor and goes back down", { "scene.ambient.WORM" } },
	{ "9 · OUTFITS", "AMBIENT: HANDSTAND", "a handstand walk across the floor", { "scene.ambient.HANDSTAND" } },
	{ "9 · OUTFITS", "AMBIENT: FROLIC", "the animal frolic, tail wag", { "scene.ambient.FROLIC" } },
	{ "9 · OUTFITS", "AMBIENT: FURRY", "the furry walk", { "scene.ambient.FURRY" } },
	{ "9 · OUTFITS", "CASUAL FRIDAY (THE POOL)", "everybody in one of her costumes for 45 s, then back exactly", { "prank.CASUAL_FRIDAY" } },
	{ "9 · OUTFITS", "THE PYJAMAS", "your trousers are pyjamas till the bell", { "prank.PYJAMAS" } },
	{ "9 · OUTFITS", "DINO", "the inflatable dinosaur", { "prank.costume.DINO" } },
	{ "9 · OUTFITS", "CRASH DUMMY", "the crash-test dummy suit", { "prank.costume.CRASH_DUMMY" } },
	{ "9 · OUTFITS", "FAT CARTOON", "the fat cartoon body and head", { "prank.costume.FAT_CARTOON" } },
	{ "9 · OUTFITS", "KITTEN", "the little kitten", { "prank.costume.KITTEN" } },
	{ "9 · OUTFITS", "SPIDER", "the spider", { "prank.costume.SPIDER" } },
	{ "9 · OUTFITS", "SKELETON", "the brick skeleton", { "prank.costume.SKELETON" } },
	{ "9 · OUTFITS", "BAT HERO", "the bat head, shirt and trousers", { "prank.costume.BAT_HERO" } },
	{ "9 · OUTFITS", "TAKE IT ALL OFF", "you look exactly like you again", { "prank.clear" } },
	-- 10. OFFICE GAMES (2026-10-15): docs/OFFICE_GAMES_2026-10-15.md
	{ "10 · OFFICE GAMES", "THE JELLY: GIVE ME ONE", "a lime jelly in your right hand; desk phones offer PUT THE PHONE IN IT (F)", { "office.jellyMe" } },
	{ "10 · OFFICE GAMES", "THE JELLY: THE NEAREST PHONE", "the phone reads through the lime block; the block sits on the desk, not in it", { "office.jellyNearest" } },
	{ "10 · OFFICE GAMES", "THE JELLY: RING IT", "the jelly wobbles on every ring; DIG IT OUT is a 1.8 s hold, then the call card", { "office.ringJelly" } },
	{ "10 · OFFICE GAMES", "THE JELLY: THE INTERN", "an intern comes up with a bowl and does your phone; it rings 15-25 s later", { "colour.PRANK_JELLY", "fortune.PRANK_JELLY" } },
	{ "10 · OFFICE GAMES", "THE SHAKE: STICK MY NEXT VEND", "the snack hangs behind the glass; SHAKE IT (R) rocks the machine", { "office.stickNext" } },
	{ "10 · OFFICE GAMES", "THE SHAKE: TIP IT ON ME", "it falls forward onto you, you go limp, nobody is trapped, BROWSE goes", { "office.tipNow" } },
	{ "10 · OFFICE GAMES", "THE SHAKE: STAND IT UP", "back exactly where it was", { "office.standUp" } },
	{ "10 · OFFICE GAMES", "THE CORNER (HIT)", "every TV: the wordmark bounces, changes colour, hits the corner, three flashes", { "office.cornerHit" } },
	{ "10 · OFFICE GAMES", "THE CORNER (MISS)", "it misses by a hair, twice, and nobody is talking about it", { "office.cornerMiss" } },
	{ "10 · OFFICE GAMES", "THE BRIEFCASE (FAST)", "a case on a desk; the lift comes 8 s after the land", { "office.briefcaseFast" } },
	{ "10 · OFFICE GAMES", "THE BRIEFCASE IN MY HAND", "carried handle up, you walk slower; walk it to the lift", { "office.briefcaseToMe" } },
	-- 11. EVENTS R2 (2026-10-17): docs/EVENTS_ROUND2_2026-10-17.md
	{ "11 · EVENTS R2", "THE PRINTER GOES BRRR", "notes spray out of the printer, which shakes; GRAB IT (E); then every ticker goes up", { "events2.printer", "fortune.MONEY_PRINTER" } },
	{ "11 · EVENTS R2", "THE PRINTER, NOW", "no telegraph; one grab booked for you; inflation 12 s later", { "events2.printerNow" } },
	{ "11 · EVENTS R2", "TRUST FALL (THE INTERN CATCHES)", "you are turned round; an X of tape behind you; the intern walks over and catches the lean", { "events2.fallCatch" } },
	{ "11 · EVENTS R2", "TRUST FALL (NOBODY)", "you fall backwards onto the floor, a real ragdoll, and the fee is booked", { "events2.fallDrop" } },
	{ "11 · EVENTS R2", "TRUST FALL (TWO PLAYERS)", "the other player stands on the tape and catches you", { "events2.fallFriend" } },
	{ "11 · EVENTS R2", "THE MAIN CHARACTER", "a spotlight from above, the narrator's bubble over your head; open and close a trade", { "events2.mainMe", "fortune.MAIN_CHARACTER" } },
	{ "11 · EVENTS R2", "THE MAIN CHARACTER (10 s)", "a short episode: the light and the bubble, and the last line", { "events2.mainShort" } },
	-- 12. TESTER (2026-10-18): docs/TESTER_2026-10-18.md (Dev/Tester; every cosmetic is in the TESTER tab)
	{ "12 · GOLF & TOYS", "THE GREEN, NOW", "lends the green, sits you at a free desk, stands you beside it: press E (PUTT)", { "tester.greenNow" } },
	{ "12 · GOLF & TOYS", "LEND ME THE PUTTING GREEN", "a LOAN chip top right; nothing is saved or bought; sit at a desk and it is there", { "tester.lendGreen" } },
	{ "12 · GOLF & TOYS", "SIT AT MY DESK (THEN STAND)", "a free trader desk; the green appears on the floor right of it and stays when you stand", { "tester.sitDesk" } },
	{ "12 · GOLF & TOYS", "END LOAN", "every loan off; you look exactly as before; the chip goes", { "tester.endLoan" } },
	{ "12 · GOLF & TOYS", "TELEPORT TO THE BACK NINE", "beside THE PRO SHOP rack, on the floor, not the felt; TAKE A PUTTER is there", { "tester.toCourse" } },
	{ "12 · GOLF & TOYS", "GIVE ME A PUTTER", "THE EXECUTIVE PUTTER in your hotbar", { "tester.putter" } },
	{ "12 · GOLF & TOYS", "START A ROUND AT HOLE", "your ball on that tee, the scorecard up; a DEV round never reaches the board", { "tester.startHole" } },
	{ "12 · GOLF & TOYS", "SKIP TO THE NEXT HOLE", "the ball moves to the next tee; after 5, the round card", { "tester.skipHole" } },
	{ "12 · GOLF & TOYS", "RESET MY BALL", "back on this hole's tee, 0 strokes", { "tester.resetBall" } },
	{ "12 · GOLF & TOYS", "TOGGLE BALL CAM", "the camera follows your ball on the next stroke (C does the same)", { "tester.ballCam" } },
	{ "12 · GOLF & TOYS", "OBSTACLE TIMING OVERLAY", "over the windmill, the lift doors and the chair: OPEN / SHUT and the seconds to the next", { "tester.overlay" } },
	{ "12 · GOLF & TOYS", "TELEPORT TO THE HOOP", "in front of the hoop, facing it", { "tester.toHoop" } },
	{ "12 · GOLF & TOYS", "GIVE ME A BASKETBALL", "the ball in your hotbar; shoot as usual", { "tester.ball" } },
	{ "12 · GOLF & TOYS", "TELEPORT TO QUALITY ASSURANCE", "the testing corner by the vending machine: a desk, the green, the sign", { "tester.toQA" } },
	-- PAPER TOSS (2026-10-22): docs/PAPER_TOSS_2026-10-22.md
	{ "12 · GOLF & TOYS", "PAPER TOSS: OPEN IT NOW", "the bins, THE MEMO DESK and the fan out in any phase, until the next phase change", { "tester.tossOpen" } },
	{ "12 · GOLF & TOYS", "PAPER TOSS: TELEPORT TO THE BINS", "in front of THE MEMO DESK by the printer; TAKE A MEMO (E)", { "tester.toBins" } },
	{ "12 · GOLF & TOYS", "PAPER TOSS: GIVE ME A MEMO", "a crumpled memo in your hand; hold, let go in the green", { "tester.memo" } },
}

--[[
	THE SOUNDBOARD (2026-10-04): in the PLAYTEST tab's SOUND section, at the
	"SOUNDBOARD" marker. One row per sound in Config.SOUND_BOARD (the owner
	cannot tell them apart by name): click and it plays once, untrimmed,
	globally; the previous soundboard sound stops. Sub: length · where it
	plays. The rows alias `sound.<name>` actions registered in INFO.
]]
do
	local bank = (Config :: any).SOUND_BANK or {}
	local rows = {}
	for _, name in ipairs((Config :: any).SOUND_BOARD or {}) do
		local d = bank[name]
		if d then
			local len = tonumber(d.length) or 0
			local sub = ("%s s · %s"):format(if len > 0 then ("%.2f"):format(len) else "0", tostring(d.where or "???"))
			table.insert(rows, { "4 · SOUND", string.upper(name), sub, { "sound." .. name } })
		end
	end
	local at = table.find(NEW_LIST, "SOUNDBOARD") :: number
	table.remove(NEW_LIST, at)
	for i = #rows, 1, -1 do table.insert(NEW_LIST, at, rows[i]) end
end

-- The difficulty SOLO TELEPORT NOW launches on (the button says so).
local SOLO_DIFFICULTY = "Intern"
-- A character's pivot is clamped to this many studs above its feet when it is
-- stood on the preview platform (a measured value outside it is a broken rig).
local STAND_MIN, STAND_MAX = 1, 12

local NO_RUNNER = "No test runner in this server. ServerScriptService.Server.Dev.TestRunner is missing or failed to load."

-- S1 (2026-10-05): see header rule 8
local DevGate = require(script.Parent:WaitForChild("DevGate") :: ModuleScript) :: any
local RemoteGuard = require(script.Parent:WaitForChild("RemoteGuard") :: ModuleScript) :: any
local LIVE_READ_ONLY_IDS = { ["mm.selfTest"] = true }
local function readOnly(def: any): boolean
	if def.mutates ~= false or def.studioOnly then return false end
	if def.liveSafe == true or LIVE_READ_ONLY_IDS[def.id] then return true end
	if def.group == "INFO" then return true end
	local id = tostring(def.id)
	return id:sub(-6) == ".state" or id:sub(-7) == ".report"
end

local DevPanel = {}
DevPanel.__index = DevPanel
-- the PLAYTEST rows, read by Dev/Tests/DevPanel.luau (every row must resolve)
DevPanel.PLAYTEST_LIST = NEW_LIST

-- ─────────────────────────────────────────────────────────────────────
-- small helpers
-- ─────────────────────────────────────────────────────────────────────
local function clip(s: any, n: number): string
	local str = tostring(s)
	if #str > n then
		return str:sub(1, n - 3) .. "..."
	end
	return str
end

local function money(n: any): string
	local v = tonumber(n)
	if not v then return tostring(n) end
	local ok, s = pcall(Format.money, v)
	return if ok then tostring(s) else tostring(v)
end

local function enumArg(key: string, label: string, options: { string }, default: string?): any
	return { key = key, label = label, kind = "enum", options = options, default = default or options[1] }
end

local function numArg(key: string, label: string, min: number, max: number, step: number, default: number): any
	return { key = key, label = label, kind = "number", min = min, max = max, step = step, default = default }
end

--[[
	Check a client's args against the action's schema. Returns (true, clean)
	or (false, reason). Only keys in the schema are ever read; anything else
	in the packet is ignored. A missing key takes the schema's default.
]]
local function validateArgs(schema: { any }?, raw: any): (boolean, any)
	local out = {}
	if not schema or #schema == 0 then
		return true, out
	end
	if raw ~= nil and typeof(raw) ~= "table" then
		return false, "Arguments must be a table."
	end
	local given = raw or {}
	for _, a in ipairs(schema) do
		local v = given[a.key]
		if v == nil then v = a.default end
		if a.kind == "enum" then
			if typeof(v) ~= "string" or not table.find(a.options, v) then
				return false, ("%s: not one of the options."):format(a.label)
			end
		elseif a.kind == "number" then
			if typeof(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then
				return false, ("%s must be a number."):format(a.label)
			end
			if v < a.min or v > a.max then
				return false, ("%s must be between %s and %s."):format(a.label, tostring(a.min), tostring(a.max))
			end
			if (a.step or 1) >= 1 and v ~= math.floor(v) then
				return false, ("%s must be a whole number."):format(a.label)
			end
		else
			return false, "Malformed schema."
		end
		out[a.key] = v
	end
	return true, out
end

-- A copy of a test result that is safe to put on a remote: plain values only,
-- and a detail string that cannot be a megabyte.
local function cleanResult(r: any): any
	if typeof(r) ~= "table" then
		return { id = tostring(r), ok = false, detail = "malformed result" }
	end
	return {
		id = tostring(r.id),
		ok = r.ok == true,
		skipped = r.skipped == true or nil,
		ms = tonumber(r.ms) or 0,
		detail = if r.detail ~= nil then clip(r.detail, MAX_DETAIL) else nil,
	}
end

-- ─────────────────────────────────────────────────────────────────────
-- construction
-- ─────────────────────────────────────────────────────────────────────
function DevPanel.new(deps: any)
	local self = setmetatable({}, DevPanel) :: any
	self.svc = (deps and deps.svc) or {}
	self.runner = deps and deps.runner or nil

	self.actions = {} :: { any }       -- ordered registry
	self.byId = {} :: { [string]: any }
	self.rankCache = {} :: { [number]: any }   -- userId -> { rank, at, failed }
	self.refusedLogged = {} :: { [number]: boolean }
	self.rateState = {} :: { [number]: any }
	self.devs = {} :: { [Player]: boolean }
	self.testRun = nil :: any           -- the one test run allowed at a time
	self.frozen = nil :: any            -- { day, left } while the day clock is frozen
	self.previewers = {} :: { [Player]: any }  -- dev -> { back = CFrame, conn } while in the preview room
	self.previewMod = nil :: any        -- Server.Dev.PreviewRoom, loaded on first use

	self.event = Remotes.get("DevEvent")
	self.request = Remotes.fn("DevRequest")

	self:_build()

	self.request.OnServerInvoke = RemoteGuard.expose("DevRequest", function(plr: Player, req: any)
		-- S1 (2026-10-05): the shared RemoteGuard bucket first
		if not RemoteGuard.allow(plr, "DevRequest") then return nil end
		local ok, res = pcall(function()
			return self:_handle(plr, req)
		end)
		if not ok then
			warn("[DevPanel] request failed: " .. tostring(res))
			-- S1: internal error text only ever goes to an authorised dev
			local okA, allowed = pcall(function() return (self:_authorised(plr)) end)
			if okA and allowed then
				return { ok = false, message = "Internal error: " .. clip(res, 300) }
			end
			return { ok = false, message = "Not authorised." }
		end
		return res
	end)

	Players.PlayerAdded:Connect(function(plr)
		self:_greet(plr)
	end)
	for _, plr in ipairs(Players:GetPlayers()) do
		self:_greet(plr)
	end
	Players.PlayerRemoving:Connect(function(plr)
		self.devs[plr] = nil
		self.rateState[plr.UserId] = nil
		local rec = self.previewers[plr]
		if rec then
			if rec.conn then rec.conn:Disconnect() end
			self.previewers[plr] = nil
		end
	end)

	print(("[DevPanel] up — %d actions, runner %s, %s"):format(
		#self.actions, if self.runner then "present" else "absent",
		if IS_STUDIO then "Studio (everyone authorised)"
			elseif DEV.LIVE then "live (Config.DEV allow-list)"
			else "live, disabled (Config.DEV.LIVE = false)"))
	return self
end

-- ─────────────────────────────────────────────────────────────────────
-- authorisation
-- ─────────────────────────────────────────────────────────────────────
function DevPanel:_rankOf(plr: Player): number?
	local gid = tonumber(DEV.GROUP_ID)
	if not gid or gid <= 0 then return nil end
	local c = self.rankCache[plr.UserId]
	if c and (not c.failed or os.clock() - c.at < RANK_RETRY) then
		return c.rank
	end
	local ok, rank = pcall(function()
		return plr:GetRankInGroup(gid)
	end)
	if ok and typeof(rank) == "number" then
		self.rankCache[plr.UserId] = { rank = rank, at = os.clock(), failed = false }
		return rank
	end
	self.rankCache[plr.UserId] = { rank = nil, at = os.clock(), failed = true }
	return nil
end

-- (allowed, how) — `how` names the route, for INFO and the console.
function DevPanel:_authorised(plr: any): (boolean, string)
	if typeof(plr) ~= "Instance" or not plr:IsA("Player") or plr.Parent ~= Players then
		return false, "not a player"
	end
	if IS_STUDIO then
		return true, "Studio"
	end
	if DEV.LIVE ~= true then
		return false, "Config.DEV.LIVE is off"
	end
	if typeof(DEV.USER_IDS) == "table" and table.find(DEV.USER_IDS, plr.UserId) then
		return true, "Config.DEV.USER_IDS"
	end
	local rank = self:_rankOf(plr)
	-- PRELIVE (2026-10-22): owner-only (rank 255); DevGate.rankAllowed is the one rule
	if rank and DevGate.rankAllowed(rank) then
		return true, ("group rank %d"):format(rank)
	end
	return false, "not on the allow-list"
end

function DevPanel:_logRefusal(plr: any, what: any)
	local uid = (typeof(plr) == "Instance" and plr:IsA("Player")) and plr.UserId or 0
	if self.refusedLogged[uid] then return end
	self.refusedLogged[uid] = true
	warn(("[DevPanel] refused %s (%d): not authorised (asked for %s). Logged once."):format(
		(typeof(plr) == "Instance" and plr.Name) or "?", uid, clip(what, 40)))
end

-- true if this request may proceed under the bucket `rule`
function DevPanel:_rateOk(plr: Player, bucket: string, rule: any): boolean
	local st = self.rateState[plr.UserId]
	if not st then
		st = {}
		self.rateState[plr.UserId] = st
	end
	local b = st[bucket]
	local now = os.clock()
	if not b then
		b = { last = -math.huge, windowStart = now, count = 0 }
		st[bucket] = b
	end
	if now - b.last < rule.GAP then return false end
	if now - b.windowStart > rule.WINDOW then
		b.windowStart = now
		b.count = 0
	end
	if b.count >= rule.MAX then return false end
	b.count += 1
	b.last = now
	return true
end

function DevPanel:_helloPacket(plr: Player, how: string): any
	return {
		kind = "hello",
		dev = true,
		studio = IS_STUDIO,
		key = if typeof(DEV.KEY) == "string" then DEV.KEY else "F2",
		role = PlaceRole.get(),
		place = PlaceRole.describe(),
		runner = self.runner ~= nil,
		how = how,
	}
end

function DevPanel:_greet(plr: Player)
	task.spawn(function()
		local ok, how = self:_authorised(plr)
		if not ok then return end
		self.devs[plr] = true
		self:_send(plr, self:_helloPacket(plr, how))
		print(("[DevPanel] %s is a developer here (%s)"):format(plr.Name, how))
	end)
end

function DevPanel:_send(plr: Player, payload: any)
	if plr.Parent ~= Players then return end
	pcall(function()
		self.event:FireClient(plr, payload)
	end)
end

-- Tell every OTHER developer in the server what somebody just did, so two
-- people driving one floor can see each other's buttons.
function DevPanel:_echo(from: Player, id: string, result: any)
	for p in pairs(self.devs) do
		if p ~= from and p.Parent == Players then
			self:_send(p, {
				kind = "log", who = from.Name, display = from.DisplayName,
				id = id, ok = result.ok, message = result.message,
			})
		end
	end
end

-- Mark the run. Returns true only if Round now says it is tainted.
function DevPanel:_taint(id: string): boolean
	local round = self.svc.round
	if not round then return false end
	local ok = pcall(function()
		round:markDevTainted("DevPanel " .. id)
	end)
	return ok and round.devTainted == true
end

-- ─────────────────────────────────────────────────────────────────────
-- the request handler
-- ─────────────────────────────────────────────────────────────────────
function DevPanel:_handle(plr: Player, req: any): any
	if typeof(req) ~= "table" then
		return { ok = false, message = "Malformed request." }
	end
	local op = req.op

	if op == "hello" then
		if not self:_rateOk(plr, "query", QUERY) then return nil end
		local ok, how = self:_authorised(plr)
		if not ok then return nil end
		self.devs[plr] = true
		return self:_helloPacket(plr, how)
	end

	local allowed = self:_authorised(plr)
	if not allowed then
		self:_logRefusal(plr, op)
		return { ok = false, message = "Not authorised." }
	end

	if op == "list" then
		if not self:_rateOk(plr, "query", QUERY) then return { ok = false, message = "Slow down." } end
		return self:_list()
	elseif op == "tests" then
		if not self:_rateOk(plr, "query", QUERY) then return { ok = false, message = "Slow down." } end
		return self:_testsInfo()
	elseif op == "run" then
		if not self:_rateOk(plr, "run", RATE) then return { ok = false, message = "Slow down." } end
		return self:_run(plr, req.id, req.args)
	elseif op == "runTests" then
		if not self:_rateOk(plr, "run", RATE) then return { ok = false, message = "Slow down." } end
		return self:_runTests(plr, req.filter)
	end
	return { ok = false, message = "Unknown request." }
end

function DevPanel:_list(): any
	local out = {}
	local gateOk = self:_gate() -- S1 (2026-10-05)
	for i, a in ipairs(self.actions) do
		local allowedHere = not (a.studioOnly and not IS_STUDIO)
		local missing = a.service and self.svc[a.service] == nil
		local gated = allowedHere and not gateOk and not readOnly(a)
		if gated then allowedHere = false end
		out[i] = {
			id = a.id,
			group = a.group,
			section = a.section,
			label = a.label,
			sub = a.sub,
			args = a.args,
			mutates = a.mutates == true,
			studioOnly = a.studioOnly == true,
			needsRun = a.needsRun == true,
			needsTrading = a.needsTrading == true,
			confirm = a.confirm == true,
			allowed = allowedHere and not missing and a.blocked == nil,
			why = if gated then "PRIVATE SERVER ONLY"
				elseif not allowedHere then "STUDIO ONLY"
				elseif missing then (tostring(a.service) .. " NOT LOADED")
				elseif a.blocked ~= nil then tostring(a.blocked) -- TESTER (2026-10-18)
				else nil,
			-- TESTER (2026-10-18): a second button on the row (TAKE OFF), and
			-- rows that only exist to be that button (not drawn on their own)
			alt = if typeof(a.alt) == "string" then a.alt else nil,
			altLabel = if typeof(a.altLabel) == "string" then a.altLabel else nil,
			hidden = a.hidden == true or nil,
		}
	end
	-- the PLAYTEST tab: an alias row per NEW_LIST entry whose target is registered,
	-- carrying the target's gates so the button greys out exactly like it
	local byTarget = {}
	for _, row in ipairs(out) do byTarget[row.id] = row end
	for i, n in ipairs(NEW_LIST) do
		local target = self:_newTarget(i)
		local t = target and byTarget[target]
		if t then
			table.insert(out, {
				id = "new." .. i, group = "PLAYTEST", section = n[1], label = n[2], sub = n[3], wrap = true,
				args = t.args, mutates = t.mutates, studioOnly = t.studioOnly,
				needsRun = t.needsRun, needsTrading = t.needsTrading, confirm = t.confirm,
				allowed = t.allowed, why = t.why,
			})
		end
	end
	local tests = { available = self.runner ~= nil, running = self:_testsRunning() }
	return { ok = true, groups = GROUPS, actions = out, tests = tests, studio = IS_STUDIO }
end

-- The registered action id a PLAYTEST row stands for, or nil if none of its
-- targets exists in this server.
function DevPanel:_newTarget(index: number): string?
	local n = NEW_LIST[index]
	if not n then return nil end
	for _, id in ipairs(n[4]) do
		if self.byId[id] then return id end
	end
	return nil
end

function DevPanel:_run(plr: Player, id: any, rawArgs: any): any
	-- a PLAYTEST-tab row runs the action it aliases, gates and all
	if typeof(id) == "string" and string.sub(id, 1, 4) == "new." then
		local target = self:_newTarget(tonumber(string.sub(id, 5)) or 0)
		if not target then
			return { ok = false, message = "That row's action is not registered in this server." }
		end
		return self:_run(plr, target, rawArgs)
	end
	local result: any
	local def = if typeof(id) == "string" and #id <= 80 then self.byId[id] else nil
	local idStr = if typeof(id) == "string" then clip(id, 80) else "?"

	local gateOk, gateWhy = true, ""
	if def and not readOnly(def) then gateOk, gateWhy = self:_gate() end -- S1 (2026-10-05)
	if not def then
		result = { ok = false, message = "Unknown action." }
	elseif def.studioOnly and not IS_STUDIO then
		result = { ok = false, message = def.label .. " is Studio-only. This is a live server." }
	elseif not gateOk then
		result = { ok = false, message = DevGate.REFUSAL:format(gateWhy) }
	else
		local okArgs, args = validateArgs(def.args, rawArgs)
		local round = self.svc.round
		if not okArgs then
			result = { ok = false, message = tostring(args) }
		elseif def.service and self.svc[def.service] == nil then
			result = { ok = false, message = ("%s is not running in this server."):format(tostring(def.service)) }
		elseif def.needsRun and not (round and round.running) then
			result = { ok = false, message = "No run is active. Start one first." }
		elseif def.needsTrading and not (round and round.phase == Config.PHASE.TRADING) then
			result = { ok = false, message = "The market is closed. That only works during TRADING." }
		else
			local tainted = true
			if def.mutates then
				tainted = self:_taint(def.id)
			end
			if def.requiresTaint and not tainted then
				result = { ok = false, message = "Could not mark the run DEV-TAINTED. Refused: this would pay out for real." }
			else
				local okCall, ok, message = pcall(def.run, self, plr, args)
				if not okCall then
					result = { ok = false, message = "Failed: " .. clip(ok, 400) }
				else
					result = {
						ok = ok == true,
						message = clip(if message ~= nil then message elseif ok then "Done." else "Refused.", MAX_MESSAGE),
					}
				end
				if def.mutates then
					self:_taint(def.id)
				end
			end
		end
	end

	print(("[DevPanel] %s ran %s -> %s"):format(plr.Name, idStr, result.message))
	if def then
		self:_echo(plr, def.id, result)
	end
	return result
end

-- ─────────────────────────────────────────────────────────────────────
-- tests
-- ─────────────────────────────────────────────────────────────────────
function DevPanel:_testsRunning(): boolean
	if self.testRun then return true end
	local r = self.runner
	if not r then return false end
	local ok, busy = pcall(function()
		return r:isRunning()
	end)
	return ok and busy == true
end

function DevPanel:_testsInfo(): any
	local r = self.runner
	if not r then
		return { ok = false, available = false, running = false, message = NO_RUNNER }
	end
	local ok, list = pcall(function()
		return r:list()
	end)
	if not ok or typeof(list) ~= "table" then
		return { ok = false, available = true, running = self:_testsRunning(),
			message = "runner:list() failed: " .. clip(list, 300) }
	end
	local tests = {}
	for _, t in ipairs(list) do
		if typeof(t) == "table" then
			table.insert(tests, { id = tostring(t.id), suite = tostring(t.suite), name = tostring(t.name) })
		end
	end
	return { ok = true, available = true, running = self:_testsRunning(), tests = tests }
end

-- S1 (2026-10-05): may destructive tooling run in THIS server right now?
function DevPanel:_gate(): (boolean, string)
	if IS_STUDIO then return true, "Studio" end
	return DevGate.mutationsAllowed(function(p) return (self:_authorised(p)) end)
end

function DevPanel:_runTests(plr: Player, filter: any): any
	local r = self.runner
	if not r then
		return { ok = false, message = NO_RUNNER }
	end
	local gateOk, gateWhy = self:_gate() -- S1 (2026-10-05)
	if not gateOk then
		return { ok = false, message = DevGate.REFUSAL:format(gateWhy) }
	end
	if filter ~= nil and (typeof(filter) ~= "string" or #filter > 80) then
		return { ok = false, message = "Bad filter." }
	end
	if filter == "" then filter = nil end
	if self:_testsRunning() then
		return { ok = false, message = "A test run is already going. One at a time." }
	end

	local label = if filter then ("suite " .. filter) else "all tests"
	self.testRun = { by = plr.Name, filter = filter, started = os.clock() }
	-- tests drive the real services; whatever run they touch does not count
	self:_taint("tests")
	print(("[DevPanel] %s ran tests (%s)"):format(plr.Name, label))

	task.spawn(function()
		local started = os.clock()
		local okRun, summary = pcall(function()
			return r:run(filter, function(result)
				self:_send(plr, { kind = "test", result = cleanResult(result) })
			end)
		end)
		self:_taint("tests")
		self.testRun = nil

		local s: any
		if okRun and typeof(summary) == "table" then
			s = {
				passed = tonumber(summary.passed) or 0,
				failed = tonumber(summary.failed) or 0,
				skipped = tonumber(summary.skipped) or 0,
				filter = filter,
				ms = math.floor((os.clock() - started) * 1000),
			}
			if typeof(summary.results) == "table" and #summary.results <= MAX_RESULTS_IN_SUMMARY then
				local rs = {}
				for _, x in ipairs(summary.results) do
					table.insert(rs, cleanResult(x))
				end
				s.results = rs
			end
		else
			s = { passed = 0, failed = 0, skipped = 0, filter = filter,
				ms = math.floor((os.clock() - started) * 1000),
				error = clip(summary, 500) }
		end
		print(("[DevPanel] %s tests (%s) -> %d passed, %d failed, %d skipped%s"):format(
			plr.Name, label, s.passed, s.failed, s.skipped,
			if s.error then (" · runner error: " .. s.error) else ""))
		self:_send(plr, { kind = "testsDone", summary = s })
	end)

	return { ok = true, message = ("Running %s."):format(label) }
end

-- ─────────────────────────────────────────────────────────────────────
-- the registry
-- ─────────────────────────────────────────────────────────────────────
function DevPanel:_add(def: any)
	if typeof(def.id) ~= "string" or self.byId[def.id] then
		warn("[DevPanel] duplicate or malformed action id, skipped: " .. tostring(def.id))
		return
	end
	-- S1 (2026-10-05): money, heat and the market only move on a run that is
	-- provably dev-tainted (never paid, never ranked)
	if def.mutates and def.requiresTaint == nil
		and (def.group == "BANK" or def.group == "HEAT" or def.group == "MARKET")
	then
		def.requiresTaint = true
	end
	table.insert(self.actions, def)
	self.byId[def.id] = def
end

--[[
	Walk the day forward through Round's own methods, stopping where the real
	loop would stop. See the header: a failed `_settle` called by hand has no
	collapse scheduled, so this schedules the same one Round:tick would.
]]
local function advanceDay(ctx: any, r: any): (boolean, string)
	local P = Config.PHASE
	local ph = r.phase
	ctx.frozen = nil

	if ph == P.PREP then
		r:_beginTrading()
		return true, ("Day %d of %d: trading. Quota %s."):format(r.day, r:dayCap(), money(r.quota))
	end

	if ph == P.TRADING then
		local passed = r:_settle()
		if not passed then
			task.delay(Config.PHASE_DURATION.SETTLEMENT, function()
				if r.phase == P.SETTLEMENT then r:_collapse() end
			end)
			return true, ("Day %d settled SHORT by %s. The firm collapses when settlement ends (%ds)."):format(
				r.day, money(math.max((r.quota or 0) - r.bank:balance(), 0)), Config.PHASE_DURATION.SETTLEMENT)
		end
		ph = P.SETTLEMENT
	end

	if ph == P.SETTLEMENT then
		local last = r.history and r.history[#r.history]
		if not (last and last.passed) then
			return false, "This day failed. The collapse is already on its way."
		end
		if r:isFinalDay() then
			r:_cashOut()
			return true, "Final day passed. CASHOUT. Tainted: no Cash, no history, no leaderboard."
		end
		r:_debrief()
		ph = P.DEBRIEF
	end

	if ph == P.DEBRIEF then
		r:_enter(P.SHOP, Config.PHASE_DURATION.SHOP)
		ph = P.SHOP
	end

	if ph == P.SHOP then
		if r.day >= r:dayCap() then
			return false, "That was the last day. There is no day after it."
		end
		r:_beginPrep()
		r:_beginTrading()
		return true, ("Day %d of %d: trading. Quota %s."):format(r.day, r:dayCap(), money(r.quota))
	end

	return false, ("Nothing to advance from %s."):format(tostring(ph))
end

-- End the run on a collapse card. Positions closed and the market frozen
-- first, because the real collapse only ever follows a settlement that did
-- both.
local function collapseNow(ctx: any): (boolean, string)
	local r = ctx.svc.round
	ctx.frozen = nil
	r.trade:closeEverything()
	r.market:setFrozen(true)
	r:_collapse()
	return true, "COLLAPSE. Tainted: no Cash, no history, no leaderboard."
end

local function heatLine(h: any): string
	return ("Heat %d/%d"):format(math.floor(h:get() + 0.5), Config.HEAT_MAX)
end

-- ─────────────────────────────────────────────────────────────────────
-- the preview room (see the header, PREVIEW)
-- ─────────────────────────────────────────────────────────────────────
-- Server.Dev.PreviewRoom, required on first use inside a pcall: a broken
-- preview module must not take the rest of the panel with it.
function DevPanel:_previewRoom(): (any, string?)
	if self.previewMod then return self.previewMod, nil end
	local here: any = script
	local server = here.Parent and here.Parent.Parent
	local dev = server and server:FindFirstChild("Dev")
	local m = dev and dev:FindFirstChild("PreviewRoom")
	if not (m and m:IsA("ModuleScript")) then
		return nil, "Server.Dev.PreviewRoom is missing in this server."
	end
	local ok, mod = pcall(function()
		return require(m :: any)
	end)
	if not ok or typeof(mod) ~= "table" then
		return nil, "PreviewRoom failed to load: " .. clip(mod, 300)
	end
	self.previewMod = mod
	return mod, nil
end

-- Out of a seat, so a pivot does not drag the desk chair to y 400 with you.
-- 2026-10-05: through SeatSafe (Sit = false until the seat is empty); the old
-- weld:Destroy() could leave hum.SeatPart stuck on the chair for good.
local SeatSafe = require(script.Parent:WaitForChild("SeatSafe"))
local function unseat(char: Model)
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then SeatSafe.standUp(hum) end
end

-- The CFrame that stands `char` on `floor`, facing `lookAt` (level).
local function standOn(char: Model, floor: Vector3, lookAt: Vector3): CFrame
	local lift = 3
	local ok, cf, size = pcall(function()
		return char:GetBoundingBox()
	end)
	if ok then
		local feet = (cf :: CFrame).Position.Y - (size :: Vector3).Y / 2
		lift = math.clamp(char:GetPivot().Position.Y - feet, STAND_MIN, STAND_MAX)
	end
	local p = floor + Vector3.new(0, lift + 0.25, 0)
	local look = Vector3.new(lookAt.X, p.Y, lookAt.Z)
	if (look - p).Magnitude < 0.01 then
		return CFrame.new(p)
	end
	return CFrame.lookAt(p, look)
end

-- Stand one dev on the platform. Records where they were only the FIRST
-- time, so OPEN twice (or a REBUILD) never makes BACK return to the platform.
function DevPanel:_previewPut(plr: Player, room: any): (boolean, string)
	local char = plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (char and root and root:IsA("BasePart")) then
		return false, "You have no character to move."
	end
	local floor, lookAt = room.spawn()
	if not floor or not lookAt then
		return false, "The preview room has no spawn point (build it again)."
	end
	unseat(char)
	if root.AssemblyRootPart and not root.AssemblyRootPart:IsDescendantOf(char) then
		return false, "You are welded to something that is not you (a chair?). Stand up first."
	end

	local rec = self.previewers[plr]
	if not rec then
		rec = { back = char:GetPivot() }
		-- a respawn lands in the office on its own; forget the trip and tell
		-- the client, so it drops its snapshot of the old character
		rec.conn = plr.CharacterAdded:Connect(function()
			local r = self.previewers[plr]
			if r then
				if r.conn then r.conn:Disconnect() end
				self.previewers[plr] = nil
				self:_send(plr, { kind = "preview", on = false })
			end
		end)
		self.previewers[plr] = rec
	end

	local target = standOn(char, floor, lookAt)
	if Workspace.StreamingEnabled then
		pcall(function()
			plr:RequestStreamAroundAsync(target.Position, 5)
		end)
	end
	-- the client releases the menu freeze and pivots too (it owns the
	-- character's physics); the server pivot is what a GAME-role client
	-- without any freeze relies on
	self:_send(plr, { kind = "preview", on = true, target = target })
	char:PivotTo(target)
	return true, ""
end

function DevPanel:_previewBack(plr: Player): (boolean, string)
	local rec = self.previewers[plr]
	if not rec then
		return false, "You are not in the preview room."
	end
	if rec.conn then rec.conn:Disconnect() end
	self.previewers[plr] = nil
	local char = plr.Character
	if char then
		unseat(char)
		if Workspace.StreamingEnabled then
			pcall(function()
				plr:RequestStreamAroundAsync(rec.back.Position, 5)
			end)
		end
		char:PivotTo(rec.back)
	end
	self:_send(plr, { kind = "preview", on = false, back = rec.back })
	local p = rec.back.Position
	return true, ("Back where you were (%.0f, %.0f, %.0f)."):format(p.X, p.Y, p.Z)
end

function DevPanel:_previewCount(): number
	local n = 0
	for p in pairs(self.previewers) do
		if p.Parent == Players then n += 1 end
	end
	return n
end

function DevPanel:_build()
	local P = Config.PHASE
	local add = function(def: any) self:_add(def) end

	-- ═══════════════════════════════════════════════════════════════
	-- RUN
	-- ═══════════════════════════════════════════════════════════════
	add({
		id = "run.state", group = "RUN", label = "SHOW STATE", mutates = false, service = "round",
		run = function(ctx, _plr, _a)
			local r, b, h = ctx.svc.round, ctx.svc.bank, ctx.svc.heat
			-- built with inserts, not a constructor: a nil in the middle of an
			-- array constructor ends ipairs early and silently drops the rest
			local clean = {}
			table.insert(clean, ("phase %s"):format(tostring(r.phase)))
			table.insert(clean, ("day %d/%d"):format(r.day or 0, r:dayCap()))
			table.insert(clean, ("quota %s"):format(money(r.quota or 0)))
			table.insert(clean, ("bank %s"):format(money(b and b:balance() or 0)))
			table.insert(clean, if h then heatLine(h) else "heat ?")
			table.insert(clean, ("time left %ds"):format(math.floor(math.max(r.timeLeft or 0, 0))))
			table.insert(clean, ("running %s"):format(tostring(r.running == true)))
			table.insert(clean, ("difficulty %s"):format(r.difficulty and r.difficulty.id or "?"))
			if ctx.frozen then table.insert(clean, "CLOCK FROZEN") end
			table.insert(clean, if r.devTainted
				then ("TAINTED (" .. tostring(r.devTaintReason) .. ")") else "not tainted")
			if h then
				local jailed = h:jailedPlayers()
				if #jailed > 0 then
					table.insert(clean, "in custody: " .. table.concat(jailed, ", "))
				end
			end
			return true, table.concat(clean, " · ")
		end,
	})

	local diffIds = {}
	local defaultDiff = nil
	for _, d in ipairs(Config.DIFFICULTIES) do
		table.insert(diffIds, d.id)
		if d.id == "Broker" then defaultDiff = d.id end
	end
	add({
		id = "run.start", group = "RUN", label = "START RUN", mutates = true, service = "round",
		args = { enumArg("difficulty", "DIFFICULTY", diffIds, defaultDiff) },
		run = function(ctx, _plr, a)
			local names = {}
			for _, p in ipairs(Players:GetPlayers()) do table.insert(names, p.Name) end
			ctx.frozen = nil
			ctx.svc.round:startRun(names, a.difficulty)
			local note = if PlaceRole.isMenu() then " MENU role: the lobby was not told." else ""
			return true, ("Run started on %s, %d on the roster. Day 1, PREP.%s"):format(a.difficulty, #names, note)
		end,
	})
	add({
		id = "run.beginTrading", group = "RUN", label = "BEGIN TRADING", mutates = true,
		service = "round", needsRun = true,
		run = function(ctx, _plr, _a)
			local r = ctx.svc.round
			if r.phase ~= P.PREP then
				return false, ("Trading begins from PREP. It is %s. Use NEXT DAY."):format(tostring(r.phase))
			end
			r:_beginTrading()
			return true, ("Day %d: the bell. Trading."):format(r.day)
		end,
	})
	add({
		id = "run.freeze", group = "RUN", label = "FREEZE DAY CLOCK", mutates = true,
		service = "round", needsTrading = true,
		run = function(ctx, _plr, _a)
			local r = ctx.svc.round
			if not ctx.frozen then
				ctx.frozen = { day = r.day, left = r.timeLeft }
			end
			r.timeLeft = FREEZE_SECONDS
			r:_broadcast()
			return true, ("Day clock frozen with %ds on it. The bell will not ring until you unfreeze."):format(
				math.floor(ctx.frozen.left))
		end,
	})
	add({
		id = "run.unfreeze", group = "RUN", label = "UNFREEZE DAY CLOCK", mutates = true,
		service = "round", needsTrading = true,
		run = function(ctx, _plr, _a)
			local r = ctx.svc.round
			local left = Config.PHASE_DURATION.TRADING
			if ctx.frozen and ctx.frozen.day == r.day then
				left = math.max(ctx.frozen.left, 5)
			end
			ctx.frozen = nil
			r.timeLeft = left
			r:_broadcast()
			return true, ("Day clock running. %ds left."):format(math.floor(left))
		end,
	})
	add({
		id = "run.clock", group = "RUN", label = "SET TIME LEFT", mutates = true,
		service = "round", needsRun = true,
		args = { numArg("seconds", "SECONDS", 5, 3600, 5, 30) },
		run = function(ctx, _plr, a)
			local r = ctx.svc.round
			if r.phase == P.LOBBY then return false, "No phase to set a clock on." end
			ctx.frozen = nil
			r.timeLeft = a.seconds
			r:_broadcast()
			return true, ("%s now has %ds left."):format(tostring(r.phase), a.seconds)
		end,
	})
	add({
		id = "run.skipShop", group = "RUN", label = "SKIP TO SHOP", mutates = true,
		service = "round", needsRun = true,
		run = function(ctx, _plr, _a)
			local r = ctx.svc.round
			if r.phase == P.SHOP then return false, "Already in the shop." end
			if r:isFinalDay() then
				return false, "This is the final day. There is no shop after it."
			end
			ctx.frozen = nil
			r.trade:closeEverything()
			r.market:setFrozen(true)
			r:_enter(P.SHOP, Config.PHASE_DURATION.SHOP)
			return true, ("Day %d skipped to SHOP. Nothing was settled and the quota was not checked."):format(r.day)
		end,
	})
	add({
		id = "run.nextDay", group = "RUN", label = "NEXT DAY", mutates = true,
		service = "round", needsRun = true,
		sub = "settle, debrief, shop, prep, trading",
		run = function(ctx, _plr, _a)
			return advanceDay(ctx, ctx.svc.round)
		end,
	})
	add({
		id = "run.stop", group = "RUN", label = "STOP RUN", mutates = true, service = "round",
		confirm = true, sub = "back to LOBBY, never pays",
		run = function(ctx, _plr, _a)
			local r = ctx.svc.round
			if not r.running and r.phase == P.LOBBY then
				return false, "No run to stop."
			end
			ctx.frozen = nil
			r:stopRun()
			return true, "Run stopped. LOBBY. Nothing was paid."
		end,
	})

	-- ═══════════════════════════════════════════════════════════════
	-- EVENTS — built from Config, so new rows appear on their own
	-- ═══════════════════════════════════════════════════════════════
	local fortuneTel = (Config.FORTUNE and Config.FORTUNE.TELEGRAPH) or 4
	add({
		id = "fortune.randomGood", group = "EVENTS", section = "FORTUNE", label = "RANDOM BLESSING",
		mutates = true, service = "fortune", needsTrading = true,
		run = function(ctx, _plr, _a)
			local f = ctx.svc.fortune
			if f.pending then return false, "A fortune event is already telegraphed." end
			f:triggerSide(true)
			if not f.pending then return false, "No blessing applies right now." end
			return true, ("Telegraphed %s."):format(tostring(f.pending.def.id))
		end,
	})
	add({
		id = "fortune.randomBad", group = "EVENTS", section = "FORTUNE", label = "RANDOM CURSE",
		mutates = true, service = "fortune", needsTrading = true,
		run = function(ctx, _plr, _a)
			local f = ctx.svc.fortune
			if f.pending then return false, "A fortune event is already telegraphed." end
			f:triggerSide(false)
			if not f.pending then return false, "No curse applies right now." end
			return true, ("Telegraphed %s."):format(tostring(f.pending.def.id))
		end,
	})
	for _, e in ipairs(Config.FORTUNE_EVENTS or {}) do
		local eid = e.id
		if typeof(eid) == "string" then
			add({
				id = "fortune." .. eid, group = "EVENTS",
				section = if e.good then "FORTUNE · BLESSINGS" else "FORTUNE · CURSES",
				label = tostring(e.label or eid), sub = eid,
				mutates = true, service = "fortune", needsTrading = true,
				run = function(ctx, _plr, _a)
					ctx.svc.fortune:trigger(eid)
					return true, ("Telegraphed FORTUNE %s. Lands in %ss."):format(eid, tostring(fortuneTel))
				end,
			})
		end
	end
	local colourTel = ((Config :: any).COLOUR and (Config :: any).COLOUR.TELEGRAPH) or 2.5
	for _, e in ipairs((Config :: any).COLOUR_EVENTS or {}) do
		local eid = e.id
		if typeof(eid) == "string" then
			add({
				id = "colour." .. eid, group = "EVENTS", section = "COLOUR",
				label = tostring(e.label or eid), sub = eid,
				mutates = true, service = "fortune", needsTrading = true,
				run = function(ctx, _plr, _a)
					ctx.svc.fortune:triggerColour(eid)
					return true, ("Telegraphed COLOUR %s. Lands in %ss."):format(eid, tostring(colourTel))
				end,
			})
		end
	end
	for _, e in ipairs(Config.EVENTS or {}) do
		local eid = e.id
		local def = e
		if typeof(eid) == "string" then
			add({
				id = "market." .. eid, group = "EVENTS", section = "MARKET",
				label = tostring(e.label or eid), sub = eid,
				mutates = true, service = "events", needsTrading = true,
				run = function(ctx, _plr, _a)
					local ev = ctx.svc.events
					if not ev._trading then
						return false, "The market events clock is not running."
					end
					-- queued exactly as _scheduleDay queues one: Events' own tick
					-- telegraphs it, lands it and ends it
					table.insert(ev._scheduled, {
						def = def,
						at = (ev._elapsed or 0) + Config.EVENT_TELEGRAPH_TIME,
						telegraphed = false,
					})
					return true, ("Queued MARKET %s. Telegraph now, lands in %ss."):format(
						eid, tostring(Config.EVENT_TELEGRAPH_TIME))
				end,
			})
		end
	end
	add({
		id = "news.post", group = "EVENTS", section = "THE FLOOR", label = "POST A HEADLINE NOW",
		mutates = true, service = "news", needsTrading = true,
		run = function(ctx, _plr, _a)
			ctx.svc.news:_post()
			return true, "Headline posted."
		end,
	})
	-- OCT3 PLAYTEST W5: one Floor Desk bulletin now (TV podium, LIVE card, phone)
	add({
		id = "news.bulletin", group = "EVENTS", section = "THE FLOOR", label = "AIR A FLOOR DESK BULLETIN",
		mutates = true, service = "news", needsTrading = true,
		run = function(ctx, _plr, _a)
			if not ctx.svc.news.debugBulletin then return false, "News has no Floor Desk." end
			ctx.svc.news:debugBulletin()
			return true, "Bulletin aired."
		end,
	})
	add({
		id = "calls.ring", group = "EVENTS", section = "THE FLOOR", label = "RING A DESK PHONE",
		mutates = true, service = "calls", needsTrading = true,
		run = function(ctx, _plr, _a)
			local c = ctx.svc.calls
			if c.ringing then return false, ("Phone %d is already ringing."):format(c.ringing.slot) end
			c:_ring()
			if not c.ringing then return false, "No phones on the floor to ring." end
			return true, ("Phone %d is ringing."):format(c.ringing.slot)
		end,
	})

	-- ═══════════════════════════════════════════════════════════════
	-- SCENES
	-- ═══════════════════════════════════════════════════════════════
	local scenes = {
		{ "poolParty", "POOL PARTY", function(sp) sp:poolParty() end },
		{ "bullDressed", "THE BULL, IN SUNGLASSES", function(sp) sp:bullDressed() end },
		{ "chimp", "THE CHIMP", function(sp) sp:chimp(false) end },
		{ "chimpBack", "THE CHIMP, BACK", function(sp) sp:chimp(true) end },
		{ "goldfish", "GERALD THE GOLDFISH", function(sp) sp:goldfish() end },
		{ "chimpBand", "THE CHIMP BAND", function(sp) sp:chimpBand() end },
		{ "bullSitter", "THE INTERN ON THE BULL", function(sp) sp:bullSitter() end },
		{ "sprinkler", "THE SPRINKLER", function(sp) sp:sprinkler() end },
		{ "lowGravity", "LOW GRAVITY", function(sp) sp:lowGravity() end },
		{ "chairThief", "THE CHAIR THIEF", function(sp) sp:chairThief() end },
		{ "wetFloor", "WET FLOOR", function(sp) sp:wetFloor() end },
		{ "lightsOut", "LIGHTS OUT", function(sp) sp:lightsOut() end },
		{ "trousers", "TROUSERS", function(sp) sp:trousers() end },
	}
	for _, s in ipairs(scenes) do
		local name, label, fn = s[1], s[2], s[3]
		add({
			id = "scene." .. name, group = "SCENES", section = "VISITORS AND DRESSING", label = label,
			mutates = true, service = "setPieces",
			run = function(ctx, _plr, _a)
				fn(ctx.svc.setPieces)
				local note = if ctx.svc.round and ctx.svc.round.phase ~= P.TRADING
					then " Outside TRADING: no bell will tidy it up." else ""
				return true, ("Staged %s.%s"):format(label, note)
			end,
		})
	end
	-- OCT4 verify: one of the chimp's banana peels, 4 studs in front of you
	-- (P3's slip): walk onto it. It stays until the bell, like his.
	add({
		id = "scene.peel", group = "SCENES", section = "VISITORS AND DRESSING", label = "A BANANA PEEL",
		sub = "in front of you: walk onto it", mutates = true, service = "setPieces",
		run = function(ctx, plr, _a)
			local sp = ctx.svc.setPieces
			local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root then return false, "You have no body to slip." end
			if not sp._peel then return false, "SetPieces has no banana peels." end
			local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
			if look.Magnitude < 0.1 then look = Vector3.new(0, 0, -1) end
			local at = root.Position + look.Unit * 4
			local peel = sp:_peel(Vector3.new(at.X, 0, at.Z), math.random() * 2 * math.pi)
			if not peel then return false, "No clear floor 4 studs in front of you. Turn and try again." end
			return true, "A banana peel, 4 studs ahead. Walk onto it."
		end,
	})
	-- EVENTS BATCH (2026-10-02): this month's scenes (SetPiecesMemes). The
	-- ones with a victim pick YOU; the rows themselves are under EVENTS · COLOUR.
	local monthly = {
		{ "cuffs", "THE CUFFS", "an officer, on you", function(sp, plr) return sp:cuffs(plr) ~= nil end },
		{ "raccoon", "THE RACCOON", "on your desk", function(sp, plr) return sp:raccoon(plr) ~= nil end },
		{ "shoo", "SHOO THE RACCOON", "as you", function(sp, plr) return sp:shooRaccoon(plr) end },
		{ "thingsToSay", "THINGS TO SAY", "the mentor", function(sp, _plr) return sp:thingsToSay() end },
		{ "spooky", "SPOOKY SEASON", "pumpkins and a ghost", function(sp, _plr) return sp:spookySeason() end },
		{ "throwback", "WHAT I LOOKED LIKE WHEN", "you, on the TV", function(sp, plr) return sp:throwback(plr) ~= nil end },
	}
	for _, s in ipairs(monthly) do
		local name, label, sub, fn = s[1], s[2], s[3], s[4]
		add({
			id = "scene." .. name, group = "SCENES", section = "THIS MONTH", label = label, sub = sub,
			mutates = true, service = "setPieces",
			run = function(ctx, plr, _a)
				local sp = ctx.svc.setPieces
				if not sp[name == "shoo" and "shooRaccoon" or name] then return false, "SetPiecesMemes is not installed." end
				local ok = fn(sp, plr)
				local note = if ctx.svc.round and ctx.svc.round.phase ~= P.TRADING
					then " Outside TRADING: no bell will tidy it up." else ""
				return ok == true, (if ok then "Staged " else "Refused: one is already out, or nobody to do it to. ") .. label .. "." .. note
			end,
		})
	end
	-- OCT3 LANE C1: the office, no banners (Services/OfficeComedy). Victims are you.
	local officeC1 = {
		{ "grrMondays", "GRR MONDAYS", "the printer, on you", function(sp, plr) return sp:grrMondays(plr) ~= nil end },
		{ "tonerOff", "WIPE THE TONER OFF", "you", function(sp, plr) return sp:_tonerOff(plr.Name, "dev") end },
		{ "anotherMango", "ANOTHER MANGO", "the intern, the floor", function(sp, _plr) return sp:anotherMango() end },
		{ "replyAll", "REPLY ALL", "from you, to everyone", function(sp, plr) return sp:replyAll(plr) ~= nil end },
	}
	for _, s in ipairs(officeC1) do
		local name, label, sub, fn = s[1], s[2], s[3], s[4]
		add({
			id = "scene." .. name, group = "SCENES", section = "THE OFFICE", label = label, sub = sub,
			mutates = true, service = "setPieces",
			run = function(ctx, plr, _a)
				local sp = ctx.svc.setPieces
				if not sp.grrMondays then return false, "OfficeComedy is not installed." end
				local ok = fn(sp, plr)
				local note = if ctx.svc.round and ctx.svc.round.phase ~= P.TRADING
					then " Outside TRADING: no bell will tidy it up." else ""
				return ok == true, (if ok then "Staged " else "Refused: one is already running, or nobody to do it to. ") .. label .. "." .. note
			end,
		})
	end
	-- OCT3 LANE C2: drills, no banners (Services/OfficeDrills). Victims are you;
	-- the fire drill carries out anybody still at a terminal after its grace.
	local officeC2 = {
		{ "fireDrill", "FIRE DRILL", "stay at your desk", function(sp, _plr) return sp:fireDrill() end },
		{ "hrMeeting", "THE HR MEETING", "you, in the glass room", function(sp, plr) return sp:hrMeeting(plr) ~= nil end },
		{ "elevator", "THE ELEVATOR", "you and the boss", function(sp, plr) return sp:elevator(plr) ~= nil end },
	}
	for _, s in ipairs(officeC2) do
		local name, label, sub, fn = s[1], s[2], s[3], s[4]
		add({
			id = "scene." .. name, group = "SCENES", section = "THE OFFICE", label = label, sub = sub,
			mutates = true, service = "setPieces",
			run = function(ctx, plr, _a)
				local sp = ctx.svc.setPieces
				if not sp.fireDrill then return false, "OfficeDrills is not installed." end
				local ok = fn(sp, plr)
				local note = if ctx.svc.round and ctx.svc.round.phase ~= P.TRADING
					then " Outside TRADING: no bell will tidy it up." else ""
				return ok == true, (if ok then "Staged " else "Refused: one is already running, or nobody to do it to. ") .. label .. "." .. note
			end,
		})
	end
	-- OCT3 LANE D2: spectacle, no banners (Services/Spectacle). Studio-only staging.
	local spectacleD2 = {
		{ "moneyPile", "THE MONEY PILE", "the forklift, the real bank", "devPile" },
		{ "assemble", "THE ASSEMBLE SHOT", "everybody, then the dip", "devAssemble" },
		{ "groupPhoto", "THE GROUP PHOTO", "everybody, the lobby", "devPhoto" },
		{ "hangPhoto", "HANG THE PHOTOS", "the gallery wall", "devHang" },
	}
	for _, s in ipairs(spectacleD2) do
		local name, label, sub, method = s[1], s[2], s[3], s[4]
		add({
			id = "scene." .. name, group = "SCENES", section = "SPECTACLE", label = label, sub = sub,
			mutates = true, service = "spectacle", studioOnly = true,
			run = function(ctx, _plr, _a)
				local sp = ctx.svc.spectacle
				if not sp then return false, "Spectacle is not installed." end
				local msg = tostring(sp[method](sp))
				local ok = string.sub(msg, 1, 7) ~= "refused" and msg ~= "Studio-only"
				return ok, label .. ": " .. msg
			end,
		})
	end
	add({
		id = "scene.interns", group = "SCENES", section = "THE INTERNS", label = "RELEASE THE INTERNS",
		mutates = true, service = "setPieces",
		args = { numArg("n", "HOW MANY", 1, 8, 1, 6), numArg("seconds", "SECONDS", 2, 40, 1, 14) },
		run = function(ctx, _plr, a)
			ctx.svc.setPieces:interns(a.n, a.seconds)
			local out = ctx.svc.setPieces.internsOut
			return true, ("Interns released: %d asked for %ds, %d on the floor."):format(
				a.n, a.seconds, if typeof(out) == "table" then #out else 0)
		end,
	})
	add({
		id = "scene.bathroomShut", group = "SCENES", section = "THE BATHROOM", label = "SHUT THE BATHROOM",
		mutates = true, service = "setPieces",
		run = function(ctx, _plr, _a)
			-- News owns the surface; SetPieces follows it (Main wires the two)
			if ctx.svc.news then
				ctx.svc.news:setSurfaceEnabled("NEWSPAPER", false)
			else
				ctx.svc.setPieces:setBathroomShut(true)
			end
			return true, "Bathroom shut. The newspaper is off the floor until PREP."
		end,
	})
	add({
		id = "scene.bathroomOpen", group = "SCENES", section = "THE BATHROOM", label = "OPEN THE BATHROOM",
		mutates = true, service = "setPieces",
		run = function(ctx, _plr, _a)
			if ctx.svc.news then
				ctx.svc.news:setSurfaceEnabled("NEWSPAPER", true)
			else
				ctx.svc.setPieces:setBathroomShut(false)
			end
			return true, "Bathroom open."
		end,
	})

	-- ═══════════════════════════════════════════════════════════════
	-- STUNTS — Stunts:devFire/devTip are Studio-only inside the service
	-- ═══════════════════════════════════════════════════════════════
	local stunts = {
		{ "confetti", "CONFETTI CANNON", "CONFETTI_CANNON" },
		{ "entourage", "THE ENTOURAGE", "ENTOURAGE" },
		{ "lunch", "LOBSTER LUNCH", "LOBSTER_LUNCH" },
		-- the LARP stunts (2026-09-30)
		{ "screenshot", "THE SCREENSHOT", "SCREENSHOT" },
		{ "jetSet", "THE JET SET", "JET_SET" },
		{ "rental", "THE RENTAL", "RENTAL" },
		{ "boxes", "THE BOXES", "BOXES" },
		{ "course", "THE COURSE", "COURSE" },
		{ "followers", "THE FOLLOWERS", "FOLLOWERS" },
		{ "party", "THE PARTY", "PARTY" },
		-- EVENTS BATCH (2026-10-02)
		{ "theEdit", "THE EDIT", "THE_EDIT" },
		{ "glowUp", "THE GLOW UP", "GLOW_UP" },
		-- OCT3 LANE D1 (Services/StuntsFlex)
		{ "snap", "THE SNAP", "SNAP" },
		{ "moneyBelt", "THE MONEY BELT", "MONEY_BELT" },
		{ "pump", "THE PUMP", "THE_PUMP" },
		-- OCT3 LANE D2 (Services/StuntsSpectacle)
		{ "burn", "THE BURN", "THE_BURN" },
	}
	for _, s in ipairs(stunts) do
		local name, label, stuntId = s[1], s[2], s[3]
		add({
			id = "stunt." .. name, group = "STUNTS", label = label, sub = stuntId,
			mutates = true, service = "stunts", studioOnly = true,
			run = function(ctx, plr, _a)
				local msg = ctx.svc.stunts:devFire(plr.Name, stuntId, nil, false)
				return string.sub(tostring(msg), 1, 5) == "fired", msg
			end,
		})
	end
	local paLines = ((Config :: any).STUNTS and (Config :: any).STUNTS.PA and (Config :: any).STUNTS.PA.LINES) or {}
	add({
		id = "stunt.pa", group = "STUNTS", label = "THE PA", sub = "PA_ANNOUNCEMENT",
		mutates = true, service = "stunts", studioOnly = true,
		args = { numArg("line", "LINE", 1, math.max(#paLines, 1), 1, 1) },
		run = function(ctx, plr, a)
			local msg = ctx.svc.stunts:devFire(plr.Name, "PA_ANNOUNCEMENT", a.line, false)
			return string.sub(tostring(msg), 1, 5) == "fired", ("%s (line %d)"):format(tostring(msg), a.line)
		end,
	})
	add({
		id = "stunt.tip", group = "STUNTS", label = "TIP YOUR OWN WAITER", sub = "needs a lobster lunch out",
		mutates = true, service = "stunts", studioOnly = true,
		run = function(ctx, plr, _a)
			local msg = ctx.svc.stunts:devTip(plr.Name, plr.Name)
			return tostring(msg) == "tipped", msg
		end,
	})
	add({
		id = "stunt.state", group = "STUNTS", label = "STUNT STATE", mutates = false, service = "stunts",
		run = function(ctx, plr, _a)
			local st = ctx.svc.stunts
			return true, ("%s · you today: %s"):format(st:describe(), tostring(st:usedToday(plr.Name)))
		end,
	})

	-- ═══════════════════════════════════════════════════════════════
	-- PRANKS — Services/Pranks. "ON YOU" ones dress the caller; the
	-- Fortune rows themselves are under EVENTS · COLOUR (PRANK_*).
	-- ═══════════════════════════════════════════════════════════════
	local pranks = {
		{ "CASUAL_FRIDAY", "CASUAL FRIDAY", "everybody, 45s", false },
		{ "GOBLIN_BULL", "THE GOBLIN ON THE BULL", "till the bell", false },
		{ "TAIL", "THE TAIL", "on you", true },
		{ "CLOWN_SHOES", "CLOWN SHOES", "on you", true },
		{ "LAUNDRY_DAY", "LAUNDRY DAY", "on you", true },
		{ "DEMOTED", "DEMOTED TO INTERN", "on you, 60s", true },
		{ "BALLOON", "THE BALLOON", "on you", true },
		{ "CHAIN", "THE DEBRIEF CHAIN", "on you", true },
		{ "BIG_HEAD", "THE BIG HEAD", "on you", true },
		{ "FACE", "LIQUIDATION FACE", "on you", true },
		{ "LONG_NARROW", "LONG AND NARROW", "on you, 60s", true },
		{ "PYJAMAS", "THE PYJAMAS", "on you, till the bell", true },   -- OCT6 F6
	}
	for _, s in ipairs(pranks) do
		local prankId, label, sub, onYou = s[1], s[2], s[3], s[4]
		add({
			id = "prank." .. prankId, group = "PRANKS", section = if onYou then "ON YOU" else "THE ROOM",
			label = label, sub = sub, mutates = true, service = "pranks",
			run = function(ctx, plr, _a)
				local msg = ctx.svc.pranks:devFire(prankId, if onYou then plr.Name else nil)
				local note = if ctx.svc.round and ctx.svc.round.phase ~= P.TRADING
					then " Outside TRADING: no bell will take it off." else ""
				return string.sub(tostring(msg), 1, 5) == "fired", tostring(msg) .. note
			end,
		})
	end
	add({
		id = "prank.clear", group = "PRANKS", section = "TIDY", label = "TAKE IT ALL OFF",
		sub = "every costume and balloon", mutates = true, service = "pranks",
		run = function(ctx, _plr, _a)
			local n = ctx.svc.pranks:clearAll()
			return true, ("Took off %d thing(s)."):format(n)
		end,
	})
	add({
		id = "prank.state", group = "PRANKS", section = "TIDY", label = "PRANK STATE", mutates = false, service = "pranks",
		run = function(ctx, plr, _a)
			local pr = ctx.svc.pranks
			return true, ("%s · you: %s"):format(pr:describe(), table.concat(pr:wearing(plr.Name), ", "))
		end,
	})
	-- OCT6 F6: the owner's outfits. Every costume kind on you (restored by
	-- TAKE IT ALL OFF or the bell), the hazmat crew, the ambient interns.
	do
		local okF, NpcFactory = pcall(function() return require(script.Parent:WaitForChild("NpcFactory", 5) :: any) end)
		for _, kind in ipairs(okF and NpcFactory and NpcFactory.F6_COSTUMES or {}) do
			add({
				id = "prank.costume." .. kind, group = "PRANKS", section = "THE OWNER'S OUTFITS",
				label = string.gsub(kind, "_", " "), sub = "on you, till TAKE IT ALL OFF", mutates = true, service = "pranks",
				run = function(ctx, plr, _a)
					local pr = ctx.svc.pranks
					if not pr.devCostume then return false, "Pranks has no devCostume." end
					local msg = pr:devCostume(kind, plr.Name)
					return string.sub(tostring(msg), 1, 5) == "fired", tostring(msg)
				end,
			})
		end
	end
	add({
		id = "scene.hazmat", group = "SCENES", section = "THE OFFICE", label = "THE HAZMAT CREW",
		sub = "two suits up the lift, the printer", mutates = true, service = "setPieces",
		run = function(ctx, _plr, _a)
			local sp = ctx.svc.setPieces
			if not sp.hazmatCrew then return false, "OfficeOutfits is not installed." end
			local ok = sp:hazmatCrew("dev")
			return ok, if ok then "Staged THE HAZMAT CREW." else "Refused: a crew is already out."
		end,
	})
	for _, pack in ipairs({ "WORM", "HANDSTAND", "FROLIC", "FURRY" }) do
		add({
			id = "scene.ambient." .. pack, group = "SCENES", section = "JUST THERE", label = "AMBIENT: " .. pack,
			sub = "an intern crosses the floor, no banner", mutates = true, service = "setPieces",
			run = function(ctx, _plr, _a)
				local sp = ctx.svc.setPieces
				if not sp.ambientIntern then return false, "OfficeOutfits is not installed." end
				local ok, why = sp:ambientIntern(pack)
				return ok == true, if ok then ("Staged the %s intern."):format(pack) else ("Refused: " .. tostring(why))
			end,
		})
	end
	-- OCT3 LANE A: bodies (Services/Bodies). No tab: under PRANKS · BODIES.
	-- Victims are you; LIQUIDATION and the sneeze need a TRADING day.
	local bodyActs = {
		{ "RAGDOLL", "RAGDOLL", "you, limp for 6 s" },
		{ "LIQUIDATION", "LIQUIDATE ME (THE WHOLE BEAT)", "bullet time, ragdoll, two interns" },
		{ "BULLET_TIME", "BULLET TIME ONLY", "your camera, 3.4 s" },
		{ "CRAWL", "THE CRAWL", "the expired drink, on you" },
		{ "SNEEZE", "THE SNEEZE (YOU)", "stand by a desk" },
		{ "SNEEZE_NPC", "THE SNEEZE (AN NPC)", "an NPC near a desk, else a player" },
		{ "TIDY", "STAND EVERYONE UP", "ragdolls, crawls, the sneeze's props" },
		-- OCT6 F1: the liquidation rules' two lesser beats, and the rules
		{ "LIQUIDATION_SMALL", "LIQUIDATE ME (SMALL)", "limp on the spot 2.5 s, back up" },
		{ "LIQUIDATION_BIG", "LIQUIDATE ME (BIG, NO DRAG)", "bullet time, limp 4 s, back up" },
		{ "LIQUIDATION_RULES", "LIQUIDATION RULES", "when small, big, the drag; the last decision" },
	}
	for _, s in ipairs(bodyActs) do
		local bodyId, label, sub = s[1], s[2], s[3]
		add({
			id = "bodies." .. string.lower(bodyId), group = "PRANKS", section = "BODIES",
			label = label, sub = sub, mutates = true, service = "bodies",
			run = function(ctx, plr, _a)
				local msg = ctx.svc.bodies:devFire(bodyId, plr.Name)
				return string.sub(tostring(msg), 1, 5) == "fired", tostring(msg)
			end,
		})
	end
	add({
		id = "bodies.state", group = "PRANKS", section = "BODIES", label = "BODIES STATE", mutates = false, service = "bodies",
		run = function(ctx, _plr, _a)
			return true, ctx.svc.bodies:describe()
		end,
	})

	-- ═══════════════════════════════════════════════════════════════
	-- PEN / COFFEE — Interactables:debugTake is Studio-only in the service
	-- ═══════════════════════════════════════════════════════════════
	local function eventSummary(it: any): string
		local s = it:eventState()
		return ("pen %s (pitchman %s, %ds) · coffee %s (%ds) · runner %s"):format(
			if s.penLive then "LIVE" else "off", if s.pitchman then "on the floor" else "not here", math.floor(s.penLeft or 0),
			if s.coffeeLive then "LIVE" else "off", math.floor(s.coffeeLeft or 0),
			tostring(s.runner or "none"))
	end
	add({
		id = "prop.pen", group = "PEN/COFFEE", label = "SELL HIM THE PEN", sub = "as you, no reach check",
		mutates = true, service = "interact", studioOnly = true,
		run = function(ctx, plr, a)
			local it = ctx.svc.interact
			if not it:eventState().penLive then
				return false, "Nobody is selling a pen. Fire FORTUNE PEN_PITCH first."
			end
			local msg = it:debugTake("PEN_PITCH", plr.Name, 1)
			return string.sub(tostring(msg), 1, 2) == "ok", ("%s · %s"):format(tostring(msg), eventSummary(it))
		end,
	})
	add({
		id = "prop.coffee", group = "PEN/COFFEE", label = "TAKE THE COFFEE", sub = "as you, no reach check",
		mutates = true, service = "interact", studioOnly = true,
		run = function(ctx, plr, _a)
			local it = ctx.svc.interact
			if not it:eventState().coffeeLive then
				return false, "No coffee tray out. Fire FORTUNE COFFEE_RUN first."
			end
			local msg = it:debugTake("COFFEE_RUN", plr.Name)
			return string.sub(tostring(msg), 1, 2) == "ok", ("%s · %s"):format(tostring(msg), eventSummary(it))
		end,
	})
	add({
		id = "prop.state", group = "PEN/COFFEE", label = "EVENT PROP STATE", mutates = false, service = "interact",
		run = function(ctx, _plr, _a)
			return true, eventSummary(ctx.svc.interact)
		end,
	})

	-- ═══════════════════════════════════════════════════════════════
	-- HEAT & ARREST
	-- ═══════════════════════════════════════════════════════════════
	for _, n in ipairs({ 10, 25, 50 }) do
		add({
			id = "heat.add" .. n, group = "HEAT", section = "THE METER", label = ("ADD %d HEAT"):format(n),
			sub = "attributed to you", mutates = true, service = "heat",
			run = function(ctx, plr, _a)
				local h = ctx.svc.heat
				local before = h:get()
				-- accrue multiplies by difficulty; divide it back out so the
				-- meter moves by exactly the number on the button
				local mult = (h.difficulty and h.difficulty.heatMult) or 1
				if mult <= 0 then mult = 1 end
				h:accrue(n / mult, "DEV PANEL", plr.Name)
				return true, ("Heat %d -> %d."):format(math.floor(before + 0.5), math.floor(h:get() + 0.5))
			end,
		})
	end
	add({
		id = "heat.clear", group = "HEAT", section = "THE METER", label = "CLEAR HEAT",
		mutates = true, service = "heat",
		run = function(ctx, _plr, _a)
			local h = ctx.svc.heat
			local before = h:get()
			if before <= 0 then return false, "Heat is already 0." end
			h:reduce(before, "DEV PANEL", nil)
			return true, ("Heat %d -> %d."):format(math.floor(before + 0.5), math.floor(h:get() + 0.5))
		end,
	})
	add({
		id = "heat.arrestGhost", group = "HEAT", section = "ARREST", label = "ARREST A GHOST TEAMMATE",
		sub = GHOST, mutates = true, service = "heat",
		run = function(ctx, _plr, _a)
			local h = ctx.svc.heat
			if h._arresting then return false, "An arrest is already running." end
			h:_arrest(GHOST)
			return true, ("Arrest sequence started on %s. The seizure is real Bank money."):format(GHOST)
		end,
	})
	add({
		id = "heat.arrestMe", group = "HEAT", section = "ARREST", label = "ARREST ME",
		mutates = true, service = "heat",
		run = function(ctx, plr, _a)
			local h = ctx.svc.heat
			if h._arresting then return false, "An arrest is already running." end
			if h:isJailed(plr.Name) then return false, "You are already in custody." end
			h:_arrest(plr.Name)
			return true, ("Arrest sequence started on %s."):format(plr.Name)
		end,
	})
	add({
		id = "heat.bail", group = "HEAT", section = "ARREST", label = "POST BAIL", sub = "paid from the Bank, by you",
		mutates = true, service = "heat",
		run = function(ctx, plr, _a)
			local h = ctx.svc.heat
			local target = nil
			for _, name in ipairs(h:jailedPlayers()) do
				if name ~= plr.Name then target = name break end
			end
			if not target then
				if h:isJailed(plr.Name) then
					return false, "Only you are in custody, and you cannot bail yourself. Use RELEASE."
				end
				return false, "Nobody is in custody."
			end
			local ok, msg = h:bail(plr.Name, target)
			return ok == true, ("%s (%s)"):format(tostring(msg), target)
		end,
	})
	add({
		id = "heat.release", group = "HEAT", section = "ARREST", label = "RELEASE EVERYONE", sub = "free, no bail",
		mutates = true, service = "heat",
		run = function(ctx, _plr, _a)
			local h = ctx.svc.heat
			local jailed = h:jailedPlayers()
			if #jailed == 0 then return false, "Nobody is in custody." end
			for _, name in ipairs(jailed) do
				h:_release(name, nil)
			end
			return true, "Released: " .. table.concat(jailed, ", ")
		end,
	})

	-- ═══════════════════════════════════════════════════════════════
	-- BANK — the in-run shared balance only; persistent Cash is not here
	-- ═══════════════════════════════════════════════════════════════
	for _, n in ipairs({ 10_000, 100_000 }) do
		add({
			id = "bank.credit" .. n, group = "BANK", label = "CREDIT " .. money(n),
			sub = "shared run bank, attributed to you", mutates = true, service = "bank",
			run = function(ctx, plr, _a)
				local b = ctx.svc.bank
				b:credit(n, "DEV PANEL", plr.Name)
				return true, ("Credited %s. Bank %s."):format(money(n), money(b:balance()))
			end,
		})
	end
	for _, n in ipairs({ 10_000, 100_000 }) do
		add({
			id = "bank.debit" .. n, group = "BANK", label = "DEBIT " .. money(n),
			sub = "shared run bank, attributed to you", mutates = true, service = "bank",
			run = function(ctx, plr, _a)
				local b = ctx.svc.bank
				local ok, err = b:debit(n, "DEV PANEL", plr.Name)
				if not ok then return false, tostring(err or "Refused.") end
				return true, ("Debited %s. Bank %s."):format(money(n), money(b:balance()))
			end,
		})
	end

	-- ═══════════════════════════════════════════════════════════════
	-- MARKET
	-- ═══════════════════════════════════════════════════════════════
	local assetIds = {}
	for _, a in ipairs(Config.ASSETS) do table.insert(assetIds, a.id) end
	for _, dir in ipairs({ 1, -1 }) do
		add({
			id = if dir > 0 then "market.shockUp" else "market.shockDown",
			group = "MARKET", section = "PRICE",
			label = if dir > 0 then "SHOCK +5%" else "SHOCK -5%",
			sub = "scaled by the asset's news sensitivity",
			mutates = true, service = "market",
			args = { enumArg("asset", "ASSET", assetIds, assetIds[1]) },
			run = function(ctx, _plr, a)
				local ok = ctx.svc.market:shock(a.asset, 0.05 * dir)
				if not ok then return false, ("Market refused a shock on %s."):format(a.asset) end
				return true, ("Shocked %s %s5%%."):format(a.asset, if dir > 0 then "+" else "-")
			end,
		})
	end
	-- (2026-10-04) shady tickers: watch a bar go missing on the chart
	add({
		id = "market.shadyGap", group = "MARKET", section = "PRICE", label = "LOSE THE NEXT BAR",
		sub = "BLDG / NRML only: the next candle goes missing", mutates = true, service = "market",
		args = { enumArg("asset", "ASSET", { "NRML", "BLDG" }, "NRML") },
		run = function(ctx, _plr, a)
			local r = ctx.svc.market:devGap(a.asset)
			return not r:find("^refused"), r
		end,
	})
	add({
		id = "market.closeAll", group = "MARKET", section = "POSITIONS", label = "CLOSE EVERY POSITION",
		sub = "everybody's, at market", mutates = true, service = "trade",
		run = function(ctx, _plr, _a)
			local n = ctx.svc.trade:closeEverything()
			return true, ("Closed %s position(s)."):format(tostring(n))
		end,
	})

	-- ═══════════════════════════════════════════════════════════════
	-- ENDINGS — refused unless the taint took (see header, rule 4)
	-- ═══════════════════════════════════════════════════════════════
	add({
		id = "end.collapse", group = "ENDINGS", label = "COLLAPSE", sub = "the ordinary card",
		mutates = true, requiresTaint = true, confirm = true, service = "round", needsRun = true,
		run = function(ctx, _plr, _a)
			return collapseNow(ctx)
		end,
	})
	add({
		id = "end.boat", group = "ENDINGS", label = "HIGH-HEAT COLLAPSE", sub = "the FBI boat",
		mutates = true, requiresTaint = true, confirm = true, service = "round", needsRun = true,
		run = function(ctx, _plr, _a)
			local h = ctx.svc.heat
			local need = ((Config :: any).ENDINGS and (Config :: any).ENDINGS.FBI_BOAT_HEAT) or 60
			if h and h:get() < need then
				-- set directly, not accrued: accruing would run the arrest
				-- check, and the boat is about the meter, not the cell
				h.value = need
				h:_broadcast({ source = "DEV PANEL" })
			end
			local ok, msg = collapseNow(ctx)
			return ok, msg .. (" Heat at the end: %d."):format(math.floor((h and h:get() or 0) + 0.5))
		end,
	})
	add({
		id = "end.cashout", group = "ENDINGS", label = "CASH OUT", sub = "survived: the leaving do",
		mutates = true, requiresTaint = true, confirm = true, service = "round", needsRun = true,
		run = function(ctx, _plr, _a)
			ctx.frozen = nil
			ctx.svc.round:_cashOut()
			return true, "CASHOUT. Tainted: no Cash, no history, no leaderboard."
		end,
	})

	-- ═══════════════════════════════════════════════════════════════
	-- DATA — Studio only, here AND inside Save
	-- ═══════════════════════════════════════════════════════════════
	add({
		id = "data.dropRuns", group = "DATA", label = "DROP MY LAST RUNS", sub = "Save:devDropRuns, recomputes stats",
		mutates = true, studioOnly = true, confirm = true, service = "save",
		args = { numArg("n", "RUNS", 1, 50, 1, 1) },
		run = function(ctx, plr, a)
			local ok, msg = ctx.svc.save:devDropRuns(plr, a.n)
			return ok == true, tostring(msg)
		end,
	})
	add({
		id = "data.reset", group = "DATA", label = "RESET MY PROFILE", sub = "Save:devReset, clears cosmetics and codes",
		mutates = true, studioOnly = true, confirm = true, service = "save",
		args = { enumArg("cash", "CASH AFTER", { "0", "10000", "100000", "1000000" }, "0") },
		run = function(ctx, plr, a)
			local ok, msg = ctx.svc.save:devReset(plr, tonumber(a.cash) or 0)
			return ok == true, tostring(msg)
		end,
	})

	-- the first-run tutorial (client-side; see UI/Tutorial). PLAY runs it on
	-- your screen now; SHOW AGAIN clears the seen flag, so it comes up the
	-- next time this profile reaches the menu.
	add({
		id = "data.tutorial", group = "DATA", label = "PLAY THE TUTORIAL",
		sub = "runs the first-run tutorial on your screen", mutates = false,
		run = function(ctx, plr, _a)
			ctx:_send(plr, { kind = "tutorial" })
			return true, "Playing the tutorial. The panel closes for it."
		end,
	})
	add({
		id = "data.tutorialReset", group = "DATA", label = "SHOW THE TUTORIAL AGAIN",
		sub = "clears settings.tutorial, so the next menu shows it", mutates = true, service = "save",
		run = function(ctx, plr, _a)
			local ok, msg = ctx.svc.save:setSetting(plr, "tutorial", 0)
			-- LIVE BUG 2026-10-11: the tutorial is now only due for a profile
			-- with no runs (Save:tutorialDue), so a replay needs its own flag.
			-- In Studio the live profile is read-only: this lasts the session.
			if ok then ctx.svc.save:setSetting(plr, "tutorialAgain", 1) end
			return ok == true, if ok then "Cleared. It comes up the next time you reach the menu." else tostring(msg)
		end,
	})

	-- ═══════════════════════════════════════════════════════════════
	-- MATCHMAKING — see the header
	-- ═══════════════════════════════════════════════════════════════
	add({
		id = "mm.selfTest", group = "MATCHMAKING", label = "MATCHMAKING SELF-TEST",
		sub = "reserve a GAME server, write and read its ticket, clean up",
		-- not a run mutation: nothing in Round/Bank/Market moves, the ticket
		-- is deleted, and a reserved server nobody joins never boots
		mutates = false, service = "party",
		run = function(ctx, _plr, _a)
			local ok, report = ctx.svc.party:selfTest()
			return ok == true, tostring(report)
		end,
	})
	add({
		id = "mm.solo", group = "MATCHMAKING", label = "SOLO TELEPORT NOW (INTERN)",
		sub = "the real SOLO button, as you",
		-- the local path starts a run in THIS server; taint it like START RUN
		mutates = true, confirm = true, service = "party",
		run = function(ctx, plr, _a)
			local teleports = PlaceRole.canTeleport()
			local wasRunning = ctx.svc.round ~= nil and ctx.svc.round.running == true
			ctx.svc.party:solo(plr, SOLO_DIFFICULTY)
			if teleports then
				return true, ("SOLO on %s: reserving a floor server and teleporting you (place %d). "
					.. "That run is a real one on another server and pays out like any solo run. "
					.. "If the reserve fails, the day runs here instead."):format(
					string.upper(SOLO_DIFFICULTY), Config.PLACES.GAME)
			end
			local why = if IS_STUDIO then "Studio cannot reserve or teleport"
				else "Config.PLACES.GAME is 0"
			return true, ("SOLO on %s ran LOCALLY (%s): %s"):format(
				string.upper(SOLO_DIFFICULTY), why,
				if wasRunning then "a run was already going here, so Party joined it instead of starting one."
					else "the day starts in this server, dev-tainted.")
		end,
	})
	add({
		id = "mm.state", group = "MATCHMAKING", label = "PARTY STATE", mutates = false, service = "party",
		run = function(ctx, _plr, _a)
			return true, ctx.svc.party:describe()
		end,
	})

	-- ═══════════════════════════════════════════════════════════════
	-- PREVIEW — every asset on one platform. mutates = false on all four:
	-- they touch Workspace.BS_PreviewRoom and the caller's own position,
	-- never the round, the bank, the market or a service (see the header)
	-- ═══════════════════════════════════════════════════════════════
	local function roomOr(ctx: any): (any, string?)
		local room, why = ctx:_previewRoom()
		if not room then return nil, why or "PreviewRoom is not available." end
		return room, nil
	end
	add({
		id = "preview.open", group = "PREVIEW", label = "OPEN PREVIEW ROOM",
		sub = "builds it if missing, stands you on it", mutates = false,
		run = function(ctx, plr, _a)
			local room, why = roomOr(ctx)
			if not room then return false, why end
			local built = false
			if not room.get() then
				room.build()
				built = true
			end
			local ok, msg = ctx:_previewPut(plr, room)
			if not ok then return false, msg end
			local note = if PlaceRole.isMenu()
				then " MENU role: the menu is hidden and you can walk until BACK."
				else ""
			return true, ("%s %s. BACK TO THE OFFICE puts you where you were.%s"):format(
				if built then "Built and opened." else "Opened.", room.describe(), note)
		end,
	})
	add({
		id = "preview.back", group = "PREVIEW", label = "BACK TO THE OFFICE", mutates = false,
		run = function(ctx, plr, _a)
			return ctx:_previewBack(plr)
		end,
	})
	add({
		id = "preview.rebuild", group = "PREVIEW", label = "REBUILD PREVIEW ROOM",
		sub = "re-reads the libraries; anyone on it is re-stood", mutates = false,
		run = function(ctx, _plr, _a)
			local room, why = roomOr(ctx)
			if not room then return false, why end
			-- build() reuses the folder and does not yield, so nobody standing
			-- on the platform sees a frame without a floor
			room.build()
			local moved = 0
			for p in pairs(ctx.previewers) do
				if p.Parent == Players and ctx:_previewPut(p, room) then moved += 1 end
			end
			return true, ("Rebuilt. %s%s"):format(room.describe(),
				if moved > 0 then (" Re-stood %d developer(s) at the new spawn."):format(moved) else "")
		end,
	})
	add({
		id = "preview.close", group = "PREVIEW", label = "CLOSE PREVIEW ROOM",
		sub = "sends everyone on it back first", mutates = false,
		run = function(ctx, _plr, _a)
			local room, why = roomOr(ctx)
			if not room then return false, why end
			local sent = 0
			local list = {}
			for p in pairs(ctx.previewers) do table.insert(list, p) end
			for _, p in ipairs(list) do
				if ctx:_previewBack(p) then sent += 1 end
			end
			local had = room.teardown()
			if not had and sent == 0 then return false, "There is no preview room to close." end
			return true, ("Preview room removed.%s"):format(
				if sent > 0 then (" Sent %d developer(s) back first."):format(sent) else "")
		end,
	})
	add({
		id = "preview.state", group = "PREVIEW", label = "PREVIEW ROOM STATE", mutates = false,
		run = function(ctx, _plr, _a)
			local room, why = roomOr(ctx)
			if not room then return false, why end
			local names = {}
			for p in pairs(ctx.previewers) do
				if p.Parent == Players then table.insert(names, p.Name) end
			end
			return true, ("%s · on it: %s"):format(room.describe(),
				if #names > 0 then table.concat(names, ", ") else "nobody")
		end,
	})

	-- ═══════════════════════════════════════════════════════════════
	-- INFO — read only, never taints
	-- ═══════════════════════════════════════════════════════════════
	add({
		id = "info.whoami", group = "INFO", label = "WHY AM I ALLOWED", mutates = false,
		run = function(ctx, plr, _a)
			local _, how = ctx:_authorised(plr)
			return true, ("%s (%d): %s."):format(plr.Name, plr.UserId, how)
		end,
	})
	add({
		id = "info.place", group = "INFO", label = "PLACE ROLE", mutates = false,
		run = function(_ctx, _plr, _a)
			return true, PlaceRole.describe()
		end,
	})
	add({
		id = "info.party", group = "INFO", label = "PARTY", mutates = false, service = "party",
		run = function(ctx, _plr, _a)
			return true, ctx.svc.party:describe()
		end,
	})
	add({
		id = "info.server", group = "INFO", label = "SERVER", mutates = false,
		run = function(_ctx, _plr, _a)
			return true, ("JobId %s · PlaceId %d · PrivateServerId %s · owner %d · %d player(s) · up %ds · %s"):format(
				if game.JobId ~= "" then game.JobId else "(none, Studio)",
				game.PlaceId,
				if game.PrivateServerId ~= "" then game.PrivateServerId else "(public)",
				game.PrivateServerOwnerId,
				#Players:GetPlayers(),
				math.floor(workspace.DistributedGameTime),
				if IS_STUDIO then "Studio" else "live")
		end,
	})
	add({
		id = "info.services", group = "INFO", label = "WHICH SERVICES LOADED", mutates = false,
		run = function(ctx, _plr, _a)
			local names = { "round", "market", "trade", "bank", "heat", "news", "events", "fortune", "calls",
				"shop", "save", "party", "arrest", "setPieces", "interact", "stunts", "wardrobe" }
			local up, down = {}, {}
			for _, n in ipairs(names) do
				if ctx.svc[n] ~= nil then table.insert(up, n) else table.insert(down, n) end
			end
			return true, ("up: %s · missing: %s · runner: %s"):format(
				table.concat(up, ", "), if #down > 0 then table.concat(down, ", ") else "none",
				if ctx.runner then "present" else "absent")
		end,
	})
	add({
		id = "info.events", group = "INFO", label = "WHAT IS HAPPENING", mutates = false,
		run = function(ctx, _plr, _a)
			local parts = {}
			local ev, f, c, sp = ctx.svc.events, ctx.svc.fortune, ctx.svc.calls, ctx.svc.setPieces
			if ev then
				local active = ev:activeIds()
				table.insert(parts, "market events active: " .. (if #active > 0 then table.concat(active, ", ") else "none"))
				table.insert(parts, ("queued: %d"):format(#(ev._scheduled or {})))
			end
			if f then
				table.insert(parts, "fortune pending: " .. (if f.pending then tostring(f.pending.def.id) else "none"))
				table.insert(parts, "colour pending: " .. (if f.pendingColour then tostring(f.pendingColour.def.id) else "none"))
				table.insert(parts, "bull rubbed: " .. tostring(f.bullRubbed == true))
			end
			if c then
				table.insert(parts, "phone: " .. (if c.ringing then ("ringing " .. tostring(c.ringing.slot)) else "quiet"))
			end
			if sp then
				table.insert(parts, "scene: " .. tostring(sp.scene or "none"))
			end
			return true, table.concat(parts, " · ")
		end,
	})
	add({
		id = "info.save", group = "INFO", label = "SAVE STATUS", mutates = false, service = "save",
		run = function(ctx, _plr, _a)
			return true, ctx.svc.save:describe()
		end,
	})

	-- ROBUX (2026-10-02). No new tab — the rail is full — so the status read
	-- sits in INFO and the two Studio-only grants sit in DATA. The grants run
	-- the real delivery with no receipt and no charge (Purchases:devGrant).
	add({
		id = "info.purchases", group = "INFO", label = "ROBUX STATUS", mutates = false, service = "purchases",
		run = function(ctx, _plr, _a)
			return true, ctx.svc.purchases:describe()
		end,
	})
	add({
		id = "data.devRound", group = "DATA", label = "A ROUND FOR THE FLOOR (FREE)",
		sub = "Purchases:devGrant — the real delivery, no receipt", mutates = false, studioOnly = true,
		service = "purchases",
		run = function(ctx, plr, _a)
			local ok, msg = ctx.svc.purchases:devGrant(plr, "PROD_ROUND")
			return ok == true, tostring(msg)
		end,
	})
	-- THE SOUNDBOARD (2026-10-04): every bank sound, once, untrimmed, global
	do
		local okSB, SoundBank = pcall(function()
			return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SoundBank", 5) :: ModuleScript)
		end)
		if okSB and SoundBank then
			local SB: any = SoundBank
			local bank = (Config :: any).SOUND_BANK or {}
			add({
				id = "sound.stop", group = "INFO", section = "SOUNDBOARD", label = "STOP THE SOUNDBOARD",
				mutates = false, studioOnly = true,
				run = function(ctx, _plr, _a)
					local s = ctx.boardSound
					ctx.boardSound = nil
					if s then SB.stop(s, 0) return true, "Stopped." end
					return true, "Nothing was playing."
				end,
			})
			for _, name in ipairs((Config :: any).SOUND_BOARD or {}) do
				local d = bank[name]
				if d then
					add({
						id = "sound." .. name, group = "INFO", section = "SOUNDBOARD", label = string.upper(name),
						sub = tostring(d.where or "???"), mutates = false, studioOnly = true,
						run = function(ctx, _plr, _a)
							if ctx.boardSound then SB.stop(ctx.boardSound, 0) end
							ctx.boardSound = nil
							if (tonumber(d.id) or 0) <= 0 then return false, name .. " has no id." end
							local snd = SB.play(name, nil, { untrimmed = true, name = "BS_Soundboard" })
							ctx.boardSound = snd
							if not snd then return false, "Could not play " .. name .. "." end
							return true, ("Playing %s (%s, %s s)."):format(name, tostring(d.id),
								if (tonumber(d.length) or 0) > 0 then tostring(d.length) else "did not load")
						end,
					})
				end
			end
		end
	end
	add({
		id = "data.devSnack", group = "DATA", label = "A SNACK FROM THE MACHINE (FREE)",
		sub = "Purchases:devGrant — the snack you last pressed", mutates = false, studioOnly = true,
		service = "purchases",
		run = function(ctx, plr, _a)
			local ok, msg = ctx.svc.purchases:devGrant(plr, "PROD_SNACK")
			return ok == true, tostring(msg)
		end,
	})
end

function DevPanel:describe(): string
	local devs = 0
	for p in pairs(self.devs) do
		if p.Parent == Players then devs += 1 end
	end
	return ("DevPanel: %d actions, %d developer(s) here, runner %s, tests %s"):format(
		#self.actions, devs, if self.runner then "present" else "absent",
		if self:_testsRunning() then "RUNNING" else "idle")
end

return DevPanel
