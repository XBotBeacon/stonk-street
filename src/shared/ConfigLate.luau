--[[
	ConfigLate (2026-10-05). The second half of Config.

	Config.luau passed Studio's 200,000-byte limit for a script's Source
	(202,099 bytes): Rojo and the resync cannot write it whole. Everything
	appended from "OCT3 LANE A" onward was moved here VERBATIM and is applied
	by Config.luau at the exact point it used to sit, so the order of every
	assignment is unchanged.

	The append-only rule now applies HERE: add new blocks at the end of the
	function body, immediately before the final `end`. Change existing keys by
	assignment. Keep this file under ~150 KB too; when it grows, start a
	ConfigLate2 and chain it the same way.
]]
return function(Config: any)
-- ═════════════════════════════════════════════════════════════════════
-- OCT3 LANE A — bodies: RAGDOLL, THE CRAWL, BULLET TIME, THE SNEEZE
-- Services/Bodies.luau (+ client/Bodies.client.luau, shared/BulletTime.luau).
-- ═════════════════════════════════════════════════════════════════════
-- The owner supplies the sneeze. 0 = play nothing. When she gives an id,
-- verify it: ContentProvider:PreloadAsync + Sound.TimeLength > 0.
Config.SOUNDS.SNEEZE_ID = Config.SOUNDS.SNEEZE_ID or 0
Config.BODIES = {
	RAGDOLL = {
		ON_LIQUIDATION = true,  -- a liquidation: BULLET TIME, then the ragdoll and the drag
		MAX_SECONDS = 40,       -- hard ceiling on any ragdoll, whoever asked for it
		SLIDE_PUSH = 11,        -- studs/s out of the chair, forward and down
		FRICTION = 0.06,        -- limbs while limp: they slide, they do not stick
		DENSITY = 0.3,          -- limbs while limp: light enough for two interns
		GET_UP = 1.0,           -- seconds lying still after the drag before you get up
	},
	DRAG = {
		WALK_SPEED = 6,         -- the interns, dragging (they walk in at 14)
		ROPE = 1.2,             -- hand-to-ankle, studs
		TIMEOUT = 26,           -- the whole drag gives up after this
	},
	BULLET_TIME = {
		SECONDS = 3.4,          -- the orbit; RAGDOLL takes over at the end
		ORBIT_DEG = 210,        -- how far round the camera goes
		RADIUS = 8.5,           -- studs from the body
		HEIGHT = 1.6,           -- camera height above the root
		NUMBERS = 9,            -- red loss numbers flying past
		MISS = 1.6,             -- closest a number passes the body (studs); they never hit
	},
	CRAWL = {
		VEND_CHANCE = 0.15,     -- one free vend in this many is the expired energy drink
		SECONDS = 30,           -- legs locked
		WALK_SPEED = 4,         -- crawling
		CARRY_SECONDS = 15,     -- a teammate puts you down after this at the latest
		YEAR = 2019,            -- printed on the can
	},
	SNEEZE = {
		DAY_CHANCE = 0.6,       -- chance a trading day has one sneeze in it
		WINDOW = { 0.2, 0.8 },  -- when, as a fraction of the day
		NPC_SHARE = 0.4,        -- an NPC sneezes (if one is near a desk), else a player
		RADIUS = 10,            -- props this close to the sneezer's desk blow
		MAX_PROPS = 12,
		MAX_SIZE = 3.0,         -- studs; a prop bigger than this (the keyboard) does not blow
		PAPERS = 8,             -- loose sheets that blow off the desk as well
		PUSH = 24,              -- studs/s, away from the face (capped: no tunnelling)
		SETTLE = 4,             -- seconds, then everything is frozen where it landed
	},
}

-- OCT3 LANE D2 — spectacle: THE MONEY PILE, THE BURN, THE ASSEMBLE SHOT,
-- THE GROUP PHOTO (Services/Spectacle + Services/StuntsSpectacle).
table.insert(Config.COSMETICS, { id = "THE_BURN", name = "The Burn", cost = 30_000, kind = "stunt",
	desc = "A pile of money, set on fire, on the balcony. Every note says PROP. The fire department comes anyway." })
Config.STUNTS.FLEX.THE_BURN = {
	SECONDS = 24,           -- the whole stunt; you are back at your desk after it
	LADDER_AT = 10,         -- the fire department's ladder starts to rise
	SPRAY_AT = 14,          -- the foam goes on
	OUT_AT = 19,            -- the fire is out; smoke till the end
	STACKS = 10,            -- banded stacks in the pile
	SINGLES = 14,           -- loose notes round it
}
Config.SPECTACLE = {
	MONEY_PILE = {
		DAY_CHANCE = 0.45,      -- chance a trading day has the forklift in it
		WINDOW = { 0.25, 0.6 }, -- when, as a fraction of the day
		PER_BRICK = 2_000,      -- one wrapped brick of cash per this much of the firm
		MIN_BRICKS = 1,
		MAX_BRICKS = 140,
		BAD_DAY_POWER = 3,      -- below the day's opening bank the pile shrinks by (firm/open)^this
		SPEED = 9,              -- forklift studs/s
		CENTRE = { -42, 2 },    -- the break room: the vending-machine corner (x, z)
	},
	ASSEMBLE = {
		MIN_PLAYERS = 1,
		MIN_PROFIT = 250,       -- each player's day (realised + open) must be at least this
		HOLD = 1.5,             -- seconds everybody has to stay in profit
		NOT_BEFORE = 20,        -- seconds into the day
		NOT_AFTER = 15,         -- seconds before the bell
		SECONDS = 6.5,          -- the orbit
		DIP = 0.02,             -- every ticker, as the shot lands
	},
	GROUP_PHOTO = {
		DELAY = 0.8,            -- after the bell, so the bell's own restores land first
		COUNT = 2.6,            -- seconds posed before the flash
		HOLD = 1.6,             -- seconds after the flash
		MAX_FRAMES = 14,        -- on the gallery wall (two rows of seven)
	},
}

-- ═════════════════════════════════════════════════════════════════════
-- OCT3 LANE C1 — office comedy I: GRR MONDAYS, ANOTHER MANGO, REPLY ALL
-- (Services/OfficeComedy, an extension of SetPieces). None of the three has
-- a banner: a printer, a laugh, an email. Own schedule (no Fortune telegraph).
-- ═════════════════════════════════════════════════════════════════════
Config.OFFICE_COMEDY = {
	GRR_MONDAYS = {
		AT_MIN = 25, AT_MAX = 55,   -- seconds into DAY 1's trading (day 1 only)
		FLIGHT = 1.1,               -- the white-out glob, printer to victim (P1: white-out, not toner)
		ARC = 7,                    -- how high it arcs, studs
		BURST_RATE = 260,           -- the printer's burst of white-out (particles/s for 0.45 s)
		DUST_RATE = 3,              -- white-out flecks still coming off them all day
		PHOTO_DELAY = 2,            -- then the intern with the phone comes up
		PHOTO_REACH = 4.5,
		TV_HOLD = 12,
		CAPTION = "First day. The printer had been waiting.",   -- unused since P1: the TV reads TV_CAPTION (default in OfficeComedy)
		FOOT = "PHOTOGRAPHED BY AN INTERN",
	},
	MANGO = {
		CHANCE = 0.45,              -- per day from MIN_DAY, at most once a run
		MIN_DAY = 2,
		AT_MIN = 60, AT_MAX = 180,
		CROWD = 8,                  -- NPCs who come up to watch, then laugh
		SAW = 5,                    -- seconds he tries to cut it
		BEAT = 1.3,                 -- silence after he asks
		LAUGH = 12,                 -- far too long. That is the joke.
		LINE_GAP = 1.1,
		SECOND_SAW = 8,
		STAND_OFF = 1.1,
		WALK_SPEED = 12,
		ASK = "Can I get another mango?",
		THANKS = "Thank you.",
		LAUGH_LINES = {
			"HAHAHAHA", "ANOTHER mango", "hahaha I can't", "he said another",
			"HAHAHA stop", "my stomach", "ANOTHER ONE", "hahahahaha",
			"I have to sit down", "another. mango.", "HAHAHAHAHA", "he asked so nicely",
		},
	},
	REPLY_ALL = {
		CHANCE = 0.5,               -- per day
		AT_MIN = 40, AT_MAX = 230,
		HOLD = 14,                  -- seconds each email stays on the terminal
		RECALL_AFTER = 5,
		REPLY_AFTER = 4,
		TO = "ALL STAFF (214)",
		RECALL = "%s would like to recall the message.",
		IT = "IT SUPPORT",
		IT_LINE = "Please stop replying all.",
		REPLIES = { "Please remove me from this list.", "unsubscribe", "Who is this.", "Seen." },
		-- { subject, body }. Scripted only: never chat text.
		LINES = {
			{ "RE: Q3 TARGETS", "sent from the bathroom" },
			{ "RE: COMPLIANCE TRAINING", "can someone tell me what a short is. asking for me" },
			{ "RE: FIRE DRILL THURSDAY", "is the fire drill optional if I am up" },
			{ "RE: WELCOME OUR NEW INTERN", "he is better looking than all of us and I want it on record" },
			{ "RE: KITCHEN ETIQUETTE", "the yoghurt was mine. I am not sorry" },
			{ "RE: LUNCH ORDER", "I will have whatever the bull is having" },
			{ "RE: RISK REVIEW", "what is a stop loss and why does everyone keep saying it to me" },
			{ "RE: DRESS CODE", "the tie was a choice. a bad one. moving on" },
			{ "RE: ANNUAL REVIEW", "please ignore my last eleven trades. they were practice" },
			{ "RE: OFFICE BIRTHDAY", "happy birthday to whoever this is. who is this" },
			{ "RE: MARKET OUTLOOK", "I have gone all in on a feeling. update to follow" },
			{ "RE: TEAM BUILDING", "can I bring my mum" },
			{ "RE: SEC INQUIRY", "I was never here. delete this. how do you delete this" },
			{ "RE: ALL HANDS", "on mute. in the car. crying a normal amount" },
			{ "RE: Q3 TARGETS", "mum the work laptop is doing the thing again" },
			{ "RE: PARKING", "whoever parked across three spaces, it was me, I am leaving it" },
		},
	},
}

-- OCT3 LANE C2 — office comedy II: FIRE DRILL, THE HR MEETING, THE ELEVATOR
-- (Services/OfficeDrills, an extension of SetPieces). Natural, no banners:
-- not Fortune rows (a Fortune telegraph is a banner), so each trading day
-- rolls its own: each event at CHANCE, at most MAX_PER_DAY, between EARLIEST
-- seconds in and LATEST_LEFT seconds before the bell, MIN_GAP apart.
Config.OFFICE_DRILLS = {
	SCHEDULE = {
		CHANCE = { FIRE_DRILL = 0.22, HR_MEETING = 0.28, ELEVATOR = 0.28 },
		MAX_PER_DAY = 1, EARLIEST = 30, LATEST_LEFT = 50, MIN_GAP = 45,
	},
	FIRE_DRILL = {
		SECONDS = 50,          -- the strobes run this long (or until the last carry)
		GRACE = 12,            -- seconds to get to the lift before the firefighters come
		EVAC_RADIUS = 12,      -- studs from the lift doors that count as evacuated
		DESK_RADIUS = 7,       -- studs from a terminal that count as "still at it"
		MAX_FIREFIGHTERS = 4,
		WALK_SPEED = 14, CARRY_SPEED = 10,
		CARRY_LIFT = 1.9,      -- the carried root, above his
	},
	HR_MEETING = {
		SECONDS = 20,          -- the gesturing
		ROOM = 10,             -- the glass room's side, studs
		NEAR = Vector3.new(-15, 0, 24),   -- the open floor between the bank room and the lift
		WALK_SPEED = 9,
		STICKER = "I WAS HEARD",
		TOAST = "IT WENT WELL.",
	},
	ELEVATOR = {
		SECONDS = 10,          -- of nothing
		CAR_AT = Vector3.new(-220, 0, 0),   -- the car is built here, off the map (the jail is at +220)
		WALK_SPEED = 8,
		LINE = "Good talk.",
	},
}

-- OCT3 LANE D1 — THE SNAP, THE MONEY BELT, THE PUMP (Services/StuntsFlex).
-- LARP stunts in the `stunt` slot, once a day each, like THE EDIT.
local D1_STUNTS = {
	{ id = "SNAP", name = "The Snap", cost = 36_000, kind = "stunt",
	  desc = "You rise from behind your desk in a storm and snap into three suits, then a gold one. The interns film it. The storm was rented." },
	{ id = "MONEY_BELT", name = "The Money Belt", cost = 26_000, kind = "stunt",
	  desc = "An intern waddles in wrapped in cash and unwraps it onto your desk one stack at a time. Every stack says PROP." },
	{ id = "THE_PUMP", name = "The Pump", cost = 30_000, kind = "stunt",
	  desc = "A man from the gym puts you on the floor for push-ups. A ticker with your name on it rallies, and so do your arms. Then it dumps." },
}
for _, item in ipairs(D1_STUNTS) do
	table.insert(Config.COSMETICS, item)
end
Config.STUNTS.FLEX.SNAP = {
	SECONDS = 17,                    -- up, four snaps, down
	RISE = 4,                        -- studs the platform lifts you
	RISE_TIME = 2.5,                 -- seconds up (and down again)
	SNAP_AT = { 4, 6.6, 9.2, 11.8 }, -- seconds in: suit, suit, suit, gold
	INTERNS = 3,                     -- filming it on their phones
	INTERN_DIST = 6.5,
	RAIN_RATE = 420,                 -- the sprinkler's own rate
	KEEP_GOLD = true,                -- the gold suit stays on until the bell
	THUNDER_ID = 0,                  -- owner to supply; 0 plays nothing
	-- SUITS: optional override, { name, shirt, pants, layered = { { id, type } }, gold? }.
	-- Unset uses NpcFactory's catalog ids (pinstripe, grey, black tie, gold).
}
Config.STUNTS.FLEX.MONEY_BELT = {
	STACKS = 10,         -- stacks wrapped round the intern
	WADDLE_SPEED = 3,    -- studs/s, lift to desk
	ROLL = 0.2,          -- radians of side-to-side roll
	ROLL_HZ = 1.5,
	PEEL_EVERY = 0.7,    -- seconds a stack
	WALK_OFF = 10,       -- studs/s once he is unwrapped
}
Config.STUNTS.FLEX.THE_PUMP = {
	RALLY_MIN = 12, RALLY_MAX = 22,   -- seconds the ticker rallies (how long it holds)
	PEAK_MIN = 0.6, PEAK_MAX = 1.4,   -- its gain at the top (+60% .. +140%)
	DUMP = 2.5, DUMP_TO = -0.35,      -- seconds to dump, and where it ends
	ARM_GAIN = 0.85,                  -- arm thickness per +100%
	ARM_MAX = 2.3,                    -- never thicker than this
	AFTER = 3,                        -- seconds on the floor after the dump
	PUSHUP_PERIOD = 1.3,
	BRO_SPEED = 12,
	BOARD_HEIGHT = 4.6,               -- the ticker board over the desk
	SAMPLE = 0.45,                    -- seconds per chart point
	HISS_ID = 0,                      -- owner to supply; 0 plays nothing
	HISS_VOLUME = 0.7,
}

-- ═════════════════════════════════════════════════════════════════════
-- OCT3 LANE B — mechanics: GG FRICKING EZ, BOSS FIGHT, IT'S ME IT'S VERA,
-- THE CHEST THUMP, and the PASS_CHANT emotes (Services/Mechanics,
-- Services/MechanicsEmotes, client/Mechanics + UI/BossBar, UI/Vera,
-- UI/ChantPad). Two-sided events: the bull (rubbed today) is luck.
-- ═════════════════════════════════════════════════════════════════════
Config.MECHANICS = {
	GG = {
		BIG_WIN_MIN = 4_000,     -- a close this big (or BIG_WIN_QUOTA of today's quota) offers SAY IT
		BIG_WIN_QUOTA = 0.08,
		OFFER_SECONDS = 9,       -- the button's life
		JINX_SECONDS = 20,       -- how long your next position is jinxed
		DROP_CHANCE = 0.7,       -- it drops hard
		BULL_DROP_CHANCE = 0.5,  -- ...once the bull is rubbed today
		DROP_MOVE = 0.035,       -- the drop: a market shock against your side
		HIT_FROM = 4, HIT_TO = 14, -- seconds into the jinx the drop lands
		HEADLINE = "%s SAID GG FRICKING EZ",
		BLURB = "Somebody told them not to say that.",
	},
	BOSS = {
		CALL_AT = 0.6,    -- loss / collateral that calls the margin (liquidation is 0.9)
		MAINT = 0.5,      -- the maintenance line; HP = loss / MAINT - collateral
		ADD_SHARE = 0.34, -- one ADD MARGIN press posts this share of the fight's max HP
		ROUND_TO = 100,
		TICK = 0.25,
		WON_TEXT = "MARGIN CALL HAS BEEN DEFEATED", WON_BLURB = "It will be back.",
		LOST_TEXT = "THE MARGIN CALL TOOK THE POSITION", LOST_BLURB = "It does not get tired.",
	},
	VERA = {
		GREET_AT = 15,                -- seconds into the day she says hello
		TIPS_AT = { 60, 140, 215 },   -- helpful, worse, wrong
		JITTER = 8,
		CHATTER_AT = 95,              -- "Consider taking profit." if it is true
		TIP_SECONDS = 15,             -- a tip's life on screen
		DELAY = 6,                    -- seconds from FOLLOW to the move
		STAKE_FRAC = 0.05,            -- a followed tip stakes this much of the Bank (down the ladder)
		BULL_BONUS = 0.15,            -- the bull makes her this much more right
		STAGES = {
			{ LEVERAGE = 5,   RIGHT = 0.6, MOVE = 0.02, TEXT = "Consider a small %s on %s. x%d.",
			  RIGHT_LINE = "See.", WRONG_LINE = "Hm. That was the market." },
			{ LEVERAGE = 100, RIGHT = 0.5, MOVE = 0.03, TEXT = "Consider 100x. Go %s on %s.",
			  RIGHT_LINE = "Told you.", WRONG_LINE = "That one is on you." },
			{ LEVERAGE = 100, RIGHT = 0.5, MOVE = 0.04, TEXT = "Go %s on %s. x%d. I would.",
			  RIGHT_LINE = "I know.", WRONG_LINE = "I'm still here." },
		},
		HELLO = "Hi. The firm has installed me. I'm VERA.",
		MORNING = "Good morning. I'm still VERA.",
		TAKE_PROFIT = "Consider taking profit on %s.",
		NAME_1 = "It's me.",
		NAME_2 = "It's VERA.",
		FOLLOW = "FOLLOW", IGNORE = "NO THANKS",
		FOLLOWED = "Okay. Watch.", FOLLOWED_WRONG = "Good.",
		IGNORED = "Okay.", IGNORED_WRONG = "I'll ask again.",
		BLOCKED = "The desk will not take it right now.",
		REFUSED = "They said no. Not my fault.",
	},
	CHANT = {
		BEATS = 8, PERIOD = 0.62,     -- the thump
		LEAD = 2.2,                   -- seconds of count-in before beat 1
		WINDOW = 0.22,                -- either side of the beat
		LATENCY = 0.3,                -- extra allowed after it, for the trip to the server
		KEEP = 5,                     -- beats you need to have kept it
		FLOOR_SHARE = 0.6,            -- share of the floor that must keep it
		NO_MISS_SECONDS = 10,         -- the window: a losing close books at break-even
		MENTOR_WAIT = 12,             -- the beat starts without him after this
		MENTOR_SECONDS = 14,
		EMOTE_SECONDS = 5,            -- a PASS_CHANT emote's length
		THUMP_ID = 0,                 -- owner to supply; 0 = a slowed DESK_FLIP thud
		DRUM_ID = 0,                  -- owner to supply; 0 = a quieter DESK_FLIP
		HUM_ID = 0,                   -- owner to supply; 0 plays nothing
		BELL_ID = 0,                  -- owner to supply; 0 plays nothing (never the lift DING)
		WON = "THE FLOOR KEPT THE BEAT. NOBODY CAN MISS FOR %d SECONDS.",
		LOST = "THE FLOOR LOST THE BEAT.",
	},
}
-- The four emotes exist (MechanicsEmotes: CHEST_THUMP, HUM, DESK_DRUM,
-- THE_BELL) and Mechanics:emote refuses anyone without the pass.
Config.PURCHASES.DELIVERS.PASS_CHANT = true

-- OCT3 PLAYTEST W5 — the Floor Desk: the TV's own LIVE segment.
-- Owner (2026-10-03 playtest): the TV / LIVE announcements should pop up a
-- lot more, about every 20-35 s of trading, never two on top of each other.
-- The feed (NEWS_INTERVAL) is untouched; the Floor Desk is a SECOND clock in
-- News that airs a deadpan in-house bulletin (Headlines.BULLETIN) on every
-- surface at once: the TV cuts to the podium, the bottom-left LIVE card, the
-- phone's NEWS app. Bulletins never move a price and carry no signal.
--   MIN/MAX  seconds of trading between bulletins (exact, never deferred)
--   HOLD     seconds the TV stays on the podium for one
--   GAP      no feed post lands within this many seconds either side of one
--   TV_GAP   the same for a post from SET_PIECES.BROADCAST.SOURCE, which can
--            take the podium itself (its hold is 9 s), so the TV never cuts
--            from one announcement straight over another
Config.NEWS_BULLETIN = { MIN = 20, MAX = 35, HOLD = 8, GAP = 5, TV_GAP = 10 }
-- weight 0 and no SIGNAL/NOISE pool: the feed's draw can never pick it. It
-- is listed so the phone and the LIVE card find its name, handle and tint.
table.insert(Config.NEWS_SOURCES, { id = "DESK", handle = "@FloorDeskLive", display = "Floor Desk",
	weight = 0, tint = Color3.fromRGB(212, 168, 62), verified = true })

-- OCT3 PLAYTEST W4 — looks: THE MONEY BELT intern wears more, smaller,
-- layered stacks (17 spots on him, the chest and back get a second layer),
-- peeled a little faster so the deposit takes about the same time.
Config.STUNTS.FLEX.MONEY_BELT.STACKS = 24
Config.STUNTS.FLEX.MONEY_BELT.PEEL_EVERY = 0.4

-- OCT4 P3 — VERA's name: she says it in a chat bubble when she comes in,
-- and plays her song from her body if the owner sets one (0 = nothing).
Config.MECHANICS.VERA.ARRIVE = "It's me. It's VERA."
Config.MECHANICS.VERA.SONG_ID = 0

-- OCT4 P2 — THE EVENT DIRECTOR (Services/EventDirector). The owner got three
-- events at once on day 1. Every random scheduler now asks one director
-- before it starts anything; the services keep their own odds, this only
-- gates and spaces them. Dev-panel buttons and tests bypass it.
--   BUDGET      starts per day {min, max}, rolled at the opening bell; index
--               = run day (after day 1 shifted by EVENT_RAMP_SHIFT), last
--               entry for every later day
--   MAX_TIER    the loudest intensity allowed that day (same index)
--   GAP         seconds between any two starts (GAP_DAY1 on the first day)
--   BREATH      seconds after an event ends before the next may start
--   QUIET_*     nothing starts in the first / lands in the last seconds
--   PACE        the k-th start waits for QUIET_START + k * slot * PACE
--   RETRY / MAX_DEFER   a scheduled event that was refused asks again every
--               RETRY s, for at most MAX_DEFER s, then is dropped
--   LIQUIDATION_COOLDOWN  seconds after any liquidation that count as its beat
--   AMBIENT_GAP no terminal pop-up (VERA, the phone) this soon after a start
--   SECONDS     how long each kind holds the floor (after its telegraph) when
--               it never says done; DEFAULT_SECONDS otherwise, MAX_HOLD cap
--   WILD        intensity of a harmless-but-loud scene (EVENT_TIERS is harm;
--               the director uses the higher of the two). Not EVENT_TIERS:
--               colour rows must stay tier 0 there (Config suite).
Config.EVENT_DIRECTOR = {
	ENABLED = true,
	BUDGET = { { 2, 3 }, { 3, 4 }, { 3, 5 }, { 4, 5 }, { 4, 6 }, { 5, 6 }, { 5, 7 } },
	MAX_TIER = { 1, 2, 2, 3 },
	GAP = 25, GAP_DAY1 = 40,
	BREATH = 6,
	QUIET_START = 20, QUIET_END = 15,
	PACE = 0.6,
	RETRY = 2, MAX_DEFER = 75,
	LIQUIDATION_COOLDOWN = 8,
	AMBIENT_GAP = 6,
	DEFAULT_SECONDS = 20, MAX_HOLD = 75,
	SECONDS = {
		-- Fortune (after its 4 s telegraph)
		CLIENT_TIP = 8, FEE_HOLIDAY = 10, PARACHUTE = 8, HOT_HAND = 22, LOST_FILE = 8,
		SEC_LOBBY = 30, YACHT_BILL = 8, MARGIN_HIKE = 10, FAT_FINGER = 8, NOISE_COPS = 20,
		WIRE = 25, PEN_PITCH = 25, COFFEE_RUN = 30, PIZZAS = 20, MONEY_GUN_LOOSE = 15,
		BATHROOM = 15, TEXT_FROM_A = 12,
		-- colour (after its 2.5 s telegraph)
		INTERN_SWARM = 16, CHAIR_THIEF = 25, CHIMP = 30, CHIMP_BACK = 30, CHIMP_BAND = 30,
		POOL_PARTY = 32, GOLDFISH = 30, BULL_DRESSED = 8, WET_FLOOR = 15, TROUSERS = 20,
		LIGHTS_OUT = 10, BULL_SITTER = 12, SPRINKLER = 16, LOW_GRAVITY = 15,
		PRANK_CASUAL_FRIDAY = 20, PRANK_TAIL = 10, PRANK_CLOWN_SHOES = 10, PRANK_LAUNDRY_DAY = 10,
		PRANK_GOBLIN_BULL = 15, PRANK_DEMOTED = 12, PRANK_BALLOON = 10, PRANK_LONG_NARROW = 12,
		CUFFS = 20, RACCOON = 25, THINGS_TO_SAY = 30, SPOOKY_SEASON = 25, THROWBACK = 14,
		-- their own schedules
		GRR_MONDAYS = 40, ANOTHER_MANGO = 45, REPLY_ALL = 25,
		FIRE_DRILL = 55, HR_MEETING = 40, ELEVATOR = 30,
		MONEY_PILE = 35, ASSEMBLE_SHOT = 9, SNEEZE = 12, CRAWL = 30, MORNING_DEBRIEF = 12,
	},
	WILD = {
		POOL_PARTY = 2, CHIMP_BAND = 2, LOW_GRAVITY = 2, PRANK_CASUAL_FRIDAY = 2, FIRE_DRILL = 2,
		CHIMP = 1, CHIMP_BACK = 1, SPRINKLER = 1, LIGHTS_OUT = 1, TROUSERS = 1,
		PRANK_LAUNDRY_DAY = 1, PRANK_DEMOTED = 1, PRANK_LONG_NARROW = 1, CUFFS = 1, SPOOKY_SEASON = 1,
		GRR_MONDAYS = 1, ANOTHER_MANGO = 1, HR_MEETING = 1, ELEVATOR = 1,
		MONEY_PILE = 1, SNEEZE = 1, CRAWL = 1, ASSEMBLE_SHOT = 1,
	},
}

-- DESK PHONE CADENCE (2026-10-04): ring-ring, pause. Interactables plays
-- RING_SOUND this many times back to back, then waits RING_PAUSE seconds.
-- The owner will replace RING_SOUND with her own (single-ring) id.
Config.DESK_CALLS.RINGS_PER_CYCLE = 2
Config.DESK_CALLS.RING_PAUSE = 1.6

-- ═════════════════════════════════════════════════════════════════════
-- THE SOUND BANK (2026-10-04) — every sound the owner uploaded, by name.
-- Played by shared/SoundBank.luau (server and client). THIS is where the
-- owner tunes: trim (start/stop, seconds into the file), volume, fadeOut
-- (seconds of fade before stop), looped, gap (silence between loops),
-- pitchVar (± random PlaybackSpeed), range (studs a positional sound carries).
-- `where` is the soundboard's sub line: what plays it. id 0 = a silent slot.
-- `duck` = the background music dips under it (client/Audio).
-- All ids are owned by the group; lengths measured in Studio 2026-10-04.
-- Peaks below were measured with PlaybackLoudness at 30 Hz in Studio.
-- ═════════════════════════════════════════════════════════════════════
Config.SOUND_BANK = {
	-- music / long beds
	["mog-song"]       = { id = 102921372839906, length = 13.45, start = 0, stop = 7, fadeOut = 1.2, volume = 0.55, duck = true,
		where = "walk-up music: the MANGO intern walking up, THE GLOW UP, THE SNAP rise" },
	["larp-song"]      = { id = 116036878166801, length = 9.03, volume = 0.35, fadeOut = 1.5, duck = true, range = 120,
		where = "under the LARP stunts (one at a time), cut to the stunt's length" },
	["drumroll"]       = { id = 74445309256910, length = 10.06, start = 3.4, stop = 8.9, fadeOut = 0.4, volume = 0.6, duck = true,
		-- the file builds from 0.2 s; 3.4-8.9 is the loud roll and the crash at 7.5
		where = "THE CHIMP / THE CHIMP BAND arriving (3 in 4)" },
	["war-drums"]      = { id = 133918375989442, length = 12.07, start = 0, stop = 5, fadeOut = 1.0, volume = 0.55, duck = true,
		where = "THE CHIMP / THE CHIMP BAND arriving, the dramatic one (1 in 4). Never BOSS FIGHT" },
	["verity-greeting"] = { id = 88923506171284, length = 7.64, start = 0, stop = 6.6, fadeOut = 0.6, volume = 0.8, duck = true, range = 90,
		where = "VERA arriving, on her ball" },
	["elevator-music"] = { id = 127318813311835, length = 0, volume = 0.45, looped = true, fadeOut = 1.0, duck = true,
		where = "THE ELEVATOR's ride, in the car (DID NOT LOAD 2026-10-04: unwired)" },
	["chest-thump"]    = { id = 102654799429454, length = 14.81, start = 0, stop = 14, fadeOut = 1.5, volume = 0.7, duck = true, range = 90,
		-- a long thump-hum clip, not one thump: played ONCE per chant / emote,
		-- cut to its length; the per-beat thud stays the slowed DESK_FLIP
		where = "THE CHEST THUMP: the mentor's chant, and the CHEST THUMP emote" },
	["gg-ez"]          = { id = 108328828208556, length = 7.20, volume = 0.8,
		where = "GG FRICKING EZ: SAY IT pressed (everyone hears it)" },
	["corporate-lofi"] = { id = 97341498331988, length = 108.98, volume = 1, looped = true,
		where = "background music on the trading floor (client, MUSIC slider)" },
	["woofWoof"]       = { id = 110657456041864, length = 106.94, volume = 1, looped = true,
		where = "the MENU / lobby music (client, MUSIC slider)" },
	-- one-shots
	["sneeze"]         = { id = 97940066636199, length = 2.33, volume = 0.9, range = 80,
		where = "THE SNEEZE, at the sneezer (the blast lands on BODIES.SNEEZE.PEAK)" },
	["ringing-phone"]  = { id = 71260706986955, length = 4.64, start = 0, stop = 2.1, volume = 0.8, range = 80,
		-- the ring is 0.1-1.9 s; the rest of the file is silence
		where = "the desk phone: twice, a pause, repeat" },
	["get-another-mango"] = { id = 100624553867982, length = 5.30, start = 0, stop = 1.2, fadeOut = 0.2, volume = 1, range = 90,
		-- the line is 0.2-0.9 s; the 3.7 s bursts after it are cut
		where = "ANOTHER MANGO: the intern's line, with his chat bubble" },
	["crowd-laughter"] = { id = 87291423326152, length = 4.52, volume = 0.55, pitchVar = 0.08, range = 90,
		where = "ANOTHER MANGO: the floor laughing (3 plays, staggered, different NPCs)" },
	["grr-mondays"]    = { id = 76552206888754, length = 5.29, volume = 1,
		where = "GRR MONDAYS: the FACEPLATE post going up (every phone)" },
	["camera"]         = { id = 116834891972447, length = 0.88, volume = 0.8, range = 80,
		where = "a camera flash: the bear's photos, THE GROUP PHOTO" },
	["woosh"]          = { id = 134208153412039, length = 0.33, volume = 0.7, range = 70,
		where = "FACEPLATE SEND; each SNAP outfit change" },
	["typing"]         = { id = 72465535925123, length = 0, volume = 0.5,
		where = "the bear typing in FACEPLATE (DID NOT LOAD 2026-10-04: unwired)" },
	["record-scratch"] = { id = 74315191121134, length = 0.94, volume = 0.8, range = 160,
		where = "a liquidation, the instant before BULLET TIME" },
	["slow-swoosh"]    = { id = 76968203409322, length = 3.08, volume = 0.8, range = 160,
		where = "BULLET TIME" },
	["roblox-death"]   = { id = 73199459117899, length = 1.00, start = 0.45, stop = 1.0, volume = 0.8, range = 120,
		-- the "oof" is at 0.6 s in the file: trimmed so it lands on the drop
		where = "a liquidated body dropping into the ragdoll" },
	["thud-impact"]    = { id = 111054895176094, length = 2.14, start = 0, stop = 1.2, fadeOut = 0.3, volume = 0.8, range = 70,
		where = "a body hitting the floor (the crawl, a put-down, the fire drill) and the SNEEZE desk landing" },
	["ouch"]           = { id = 81386941526956, length = 1.10, volume = 0.8, range = 70, where = "a banana peel slip" },
	["ouch-oof"]       = { id = 108840491170952, length = 4.99, start = 0, stop = 1.6, fadeOut = 0.2, volume = 0.8, range = 70,
		where = "a banana peel slip (the first two ouches of four)" },
	["bark-fart"]      = { id = 77912604932723, length = 1.22, volume = 0.8, range = 70, where = "a banana peel slip (the rare one)" },
	["smoke-detector"] = { id = 121593231848538, length = 1.06, start = 0, stop = 0.8, gap = 0.25, looped = true, volume = 0.45, range = 160,
		where = "FIRE DRILL: the alarm, from the ceiling, until the drill ends" },
	["siren-whorn"]    = { id = 120812472121486, length = 10.21, start = 1.5, stop = 7.5, fadeOut = 1.5, volume = 0.6, range = 140,
		where = "THE BURN: the fire department arriving" },
	["forklift"]       = { id = 132763965562382, length = 8.10, volume = 0.5, looped = true, fadeOut = 0.4, range = 80,
		-- it is a reversing beeper (a beep every ~1.1 s)
		where = "THE MONEY PILE: the forklift, while it drives and tips" },
	["fairy-dust"]     = { id = 126047739840631, length = 7.06, start = 0, stop = 3, fadeOut = 0.8, volume = 0.6, range = 70,
		-- the sparkle is over by 2.2 s; the rest of the file is silence
		where = "THE GLOW UP: the aura" },
	["air-horn"]       = { id = 100252420144121, length = 1.72, volume = 0.6, range = 120, where = "THE PUMP: the rally's peak" },
	["applepay"]       = { id = 129618367431873, length = 1.41, volume = 0.7, range = 70,
		where = "a Robux purchase going through; THE MONEY BELT's last stack" },
	["gta-notification"] = { id = 123362467069469, length = 0.86, volume = 0.8, where = "TEXT FROM A: the phone buzz" },
	["notification"]   = { id = 112623758592512, length = 4.62, start = 0, stop = 1.5, fadeOut = 0.5, volume = 0.6,
		where = "REPLY ALL: the email arriving" },
	["what-a-good-boy"] = { id = 139207987890062, length = 1.68, volume = 0.9, range = 70,
		where = "PROPOSED: THE HR MEETING, the I WAS HEARD sticker" },
	-- on the soundboard, not wired (the owner will say)
	["ding"]           = { id = 84029369331469, length = 2.95, volume = 0.7, where = "???" },
	["audiojoiner"]    = { id = 134943322505581, length = 2.43, volume = 0.7, where = "???" },
	["censored-name"]  = { id = 95095657357688, length = 0.61, volume = 0.7, where = "???" },
	["pvz-newspaper"]  = { id = 126876503805492, length = 1.18, volume = 0.7, where = "???" },
	["rihanna-rude-boy"] = { id = 92520857791590, length = 0, volume = 0.5,
		where = "DID NOT LOAD; a commercial song: never wired" },
	-- silent slots, waiting for the owner's audio
	BOSS_MUSIC = { id = 0, length = 0, volume = 0.4, looped = true, fadeOut = 1.0, where = "BOSS FIGHT, looped while the bar is up" },
	BGM        = { id = 0, length = 0, volume = 1, looped = true, where = "spare background-music slot" },
}

-- The soundboard's order (dev panel, NEW tab, SOUNDBOARD).
Config.SOUND_BOARD = {
	"rihanna-rude-boy", "drumroll", "censored-name", "slow-swoosh", "verity-greeting", "mog-song", "woosh",
	"roblox-death", "war-drums", "get-another-mango", "grr-mondays", "ringing-phone", "applepay", "fairy-dust",
	"ding", "thud-impact", "crowd-laughter", "record-scratch", "elevator-music", "larp-song", "camera", "ouch",
	"ouch-oof", "sneeze", "forklift", "bark-fart", "typing", "siren-whorn", "gta-notification", "air-horn",
	"notification", "what-a-good-boy", "audiojoiner", "pvz-newspaper", "smoke-detector",
	"chest-thump", "gg-ez", "corporate-lofi", "woofWoof",
}

-- Which sound each moment plays. A name, a list of { name, weight } (one is
-- picked), or false (silent). Swap any of these to re-wire without code.
Config.SOUND_USE = {
	SNEEZE = "sneeze",
	DESK_FLIP_LAND = "thud-impact",
	LIQUIDATION = "record-scratch",
	BULLET_TIME = "slow-swoosh",
	LIQUIDATED_DROP = "roblox-death",
	BODY_DROP = "thud-impact",                 -- the crawl, a carry put-down, the fire drill put-down
	PEEL_SLIP = { { "ouch", 4 }, { "ouch-oof", 4 }, { "bark-fart", 2 } },
	DESK_RING = "ringing-phone",
	MOG = "mog-song",
	MOG_EVENTS = { ANOTHER_MANGO = true, GLOW_UP = true, SNAP = true },
	MANGO_LINE = "get-another-mango",
	MANGO_LAUGH = "crowd-laughter",
	GRR_POST = "grr-mondays",
	PHOTO_FLASH = "camera",
	FACEPLATE_TYPING = false,                  -- "typing" did not load (2026-10-04)
	FACEPLATE_SEND = "woosh",
	SNAP_CHANGE = "woosh",
	VERA_ARRIVAL = "verity-greeting",
	CHIMP = { { "drumroll", 3 }, { "war-drums", 1 } },
	CHEST_THUMP = "chest-thump",
	GG_EZ = "gg-ez",
	BOSS_MUSIC = "BOSS_MUSIC",                 -- a silent slot until the owner sends one
	PURCHASE_OK = "applepay",
	MONEY_BELT_LAST = "applepay",
	TEXT_FROM_A = "gta-notification",
	REPLY_ALL = "notification",
	HR_STICKER = "what-a-good-boy",            -- PROPOSED
	ELEVATOR_RIDE = false,                     -- "elevator-music" did not load (2026-10-04)
	FIRE_DRILL = "smoke-detector",
	BURN_FIRE_DEPT = "siren-whorn",
	MONEY_PILE_FORKLIFT = "forklift",
	GLOW_UP_AURA = "fairy-dust",
	PUMP_PEAK = "air-horn",
	LARP = "larp-song",
	BGM_FLOOR = "corporate-lofi",
	BGM_MENU = "woofWoof",
}
-- the LARP stunts the song plays under, and each one's length (the song is
-- cut to this if shorter; it is never looped)
Config.SOUND_USE.LARP_STUNTS = {
	SCREENSHOT = 7, JET_SET = 40, RENTAL = 45, BOXES = 12, COURSE = 45, FOLLOWERS = 12,
	THE_EDIT = 15, MONEY_BELT = 20, THE_BURN = 24,
}
-- seconds after the laugh starts that each crowd-laughter play begins
-- (the file is ~3.4 s of laughing; three of them cover most of the 12 s)
Config.SOUND_USE.MANGO_LAUGH_AT = { 0, 3.2, 7.0 }
-- seconds after the line's sound starts that his bubble shows
Config.SOUND_USE.MANGO_BUBBLE_AT = 0.15
-- a liquidation: the scratch, then this long before BULLET TIME starts
Config.SOUND_USE.SCRATCH_LEAD = 0.45
-- the chimp's drums start this long after the lift opens
Config.SOUND_USE.CHIMP_AT = 0

-- THE SNEEZE: seconds after the sneeze sound starts that the blast lands.
-- Measured (2026-10-04): bursts at 0.33 s ("ah"), 0.85 s (the loudest, 203)
-- and 1.77 s (a short one). 0.85 is the ACHOO; try 1.75 if it is the third.
Config.BODIES.SNEEZE.PEAK = 0.85

-- Background music (client/Audio). Each player's MUSIC slider scales it.
Config.MUSIC = {
	FLOOR_VOLUME = 0.25,   -- the trading floor's music at a full MUSIC slider
	MENU_VOLUME = 0.3,     -- the menu / lobby
	DUCK = 0.5,            -- multiplied in while a `duck` sound plays
	DUCK_TIME = 0.6,       -- seconds to dip / come back
	FADE_TIME = 2.5,       -- seconds to fade out at settlement, and back in
	-- phases the floor music is silent in (settlement, the day's card, the end)
	SILENT_IN = { SETTLEMENT = true, DEBRIEF = true, COLLAPSE = true, CASHOUT = true },
}

-- what the old slots now are (kept so older readers still see an id)
Config.SOUNDS.SNEEZE_ID = Config.SOUND_BANK["sneeze"].id
Config.DESK_CALLS.RING_SOUND = Config.SOUND_BANK["ringing-phone"].id
Config.MECHANICS.VERA.SONG_ID = Config.SOUND_BANK["verity-greeting"].id

-- (2026-10-04) The owner: she is VERITY, not VERA, and carries no sign.
-- Internal ids (Config.MECHANICS.VERA, UI/Vera, MechanicsVera) stay.
Config.MECHANICS.VERA.HELLO = "Hi. The firm has installed me. I'm Verity."
Config.MECHANICS.VERA.MORNING = "Good morning. I'm still Verity."
Config.MECHANICS.VERA.NAME_2 = "It's Verity."
Config.MECHANICS.VERA.ARRIVE = "It's me. It's Verity."

-- (2026-10-04) The owner: "make everything a bit louder". One knob per
-- kind, multiplied on top of each sound's own volume (SoundBank, UI/Sfx)
-- and the music's (client/Audio). 1 = as tuned before.
Config.AUDIO_GAIN = { SFX = 1.3, MUSIC = 1.3 }

-- (2026-10-04) audiojoiner is a CASH REGISTER (the owner identified it).
-- It rings up THE MONEY BELT's last stack; applepay stays on Robux purchases.
Config.SOUND_BANK["audiojoiner"].where = "cash register: THE MONEY BELT's last stack"
Config.SOUND_USE.MONEY_BELT_LAST = "audiojoiner"

-- (2026-10-04) THE LIGHT SHOW SPREADS (HANDOFF §2 item 6). The entourage
-- walks in under cool white lasers that follow you for SECONDS; the
-- followers' lasers fire on arrival and again with every round of applause.
-- Palettes: Stunts SHOW_COLOURS escort / feed, client WASHES escort / feed.
Config.STUNTS.ENTOURAGE.SHOW = { SECONDS = 10, BEAMS = 4, RANGE = 16 }
Config.STUNTS.FLEX.FOLLOWERS.SHOW = { SECONDS = 12, BEAMS = 4, RANGE = 14 }

-- (2026-10-04) SHADY TICKERS, FINISHED (HANDOFF §2 item 7; shared/ShadyTape).
-- GAP_CHANCE: per closed 3 s candle, the bar goes missing (never two running).
-- LIE: the phone list's sparkline for a shady ticker — SMOOTH radius and
-- BLEND toward it, ROSY (share of each dip filled in), TILT (start lowered,
-- fraction of the range), MAX (most any point moves, fraction of the range).
Config.SHADY.GAP_CHANCE = { [1] = 0.012, [2] = 0.025 }
Config.SHADY.LIE = {
	[1] = { SMOOTH = 1, BLEND = 0.5, ROSY = 0.20, TILT = 0.05, MAX = 0.25 },
	[2] = { SMOOTH = 2, BLEND = 0.6, ROSY = 0.30, TILT = 0.08, MAX = 0.25 },
}
Config.SHADY.WITHHELD = "[SOURCE WITHHELD]"

-- OCT3 LANE L3b (2026-10-04): the leaving do, the FBI rigs, the stations, the pool
-- THE LEAVING DO (Services/SetPiecesParty): the CASHOUT ending's party on the
-- floor. INTERNS dancing in a RING round the cake; confetti every
-- CONFETTI_EVERY s; the lasers are Stunts' "party" show (BEAMS); the bull in
-- its sunglasses. Lasts the CASHOUT phase (SECONDS falls back to it).
Config.LEAVING_DO_SCENE = {
	ON = true, INTERNS = 6, RING = 5.5, HOP_MIN = 0.7, HOP_MAX = 1.6,
	CONFETTI_EVERY = 3.5, BEAMS = 10, BANNER = "GOOD LUCK IN YOUR NEW ROLE",
}
Config.SOUND_USE.LEAVING_DO = "air-horn"
-- THE FBI BOAT card: two posed NpcFactory rigs on the deck (FBI_AGENTS.RIG,
-- scaled by SCALE in the card). Published to ReplicatedStorage.SetPieceModels.
Config.FBI_AGENTS = { RIG = "NPC_Bodyguard", FALLBACK = "SEC_Agent", SCALE = 0.85 }
-- POOL PARTY: whoever walks into the water wears the POOL costume (sunglasses
-- over what they have on) until the bell, through Pranks (restored exactly).
Config.POOL_COSTUME = { ON = true, CHECK = 0.25, ABOVE = 7 }
-- THE STATIONS (Services/Stations): take one cigar from the humidor / one
-- bottle from the ice bucket, borrowed until the bell (PER_DAY per player).
Config.STATIONS = { ON = true, DIST = 8, HOLD = 0.3, KEY = "F", PER_DAY = 1 }


-- ═════════════════════════════════════════════════════════════════════
-- L3a (2026-10-04): THE FOUR PASSES DELIVER
-- PASS_WARDROBE, PASS_GOLD_FLEX, PASS_LOADOUT, PASS_FLOOR_BOSS. Services/
-- Passes (+ Wardrobe, Save, Purchases). Ownership is always asked of
-- Purchases (ownsPassCached); nothing a pass gives is written into the
-- profile's `cosmetics`, so a refunded or dev-granted pass leaves nothing
-- behind. ISSUES 2026-10-04 "L3a: the four passes deliver".
-- ═════════════════════════════════════════════════════════════════════

-- THE WARDROBE's four suits. A separate list on purpose: Config.COSMETICS
-- is the Cash tier and everything that reads it sells by Cash. Worn exactly
-- like SUIT_NAVY (Wardrobe: BodyColors + the lapel piece; A11 for real
-- Shirt/Pants). `pass` is the ownership check.
Config.PASS_COSMETICS = {
	{ id = "SUIT_VELVET", name = "The Smoking Jacket", kind = "outfit", pass = "PASS_WARDROBE",
	  desc = "Burgundy crushed velvet. Made for a room with a fireplace. This room has a printer." },
	{ id = "SUIT_LAME", name = "The Gold Lamé", kind = "outfit", pass = "PASS_WARDROBE",
	  desc = "Gold, head to toe. Visible from the lift. Also from the street." },
	{ id = "SUIT_PYJAMAS", name = "The Silk Pyjamas", kind = "outfit", pass = "PASS_WARDROBE",
	  desc = "Navy silk, white piping. Nobody can prove you came straight from bed." },
	{ id = "SUIT_VELOUR", name = "The Velour Tracksuit", kind = "outfit", pass = "PASS_WARDROBE",
	  desc = "Purple velour and a gold zip. For the gym you have never been to." },
}

function Config.passCosmetic(id: any)
	if typeof(id) ~= "string" then return nil end
	for _, c in ipairs(Config.PASS_COSMETICS) do
		if c.id == id then return c end
	end
	return nil
end

Config.PASSES = {
	LOADOUT_SLOTS = 3,          -- PASS_LOADOUT: "three full loadouts"
	PLATE_MAX = 20,             -- characters a typed nameplate may hold
	-- THE CORNER DESK (Studio geometry, Workspace.BrokeStreet_Map.Furnishings)
	CORNER_DESK = "FBD_CornerDesk",
	PLATE_REST = "RESERVED",    -- the wedge while no Floor Boss is sitting
	PLAQUE_REST = "THE CORNER DESK",
	GOLD = Color3.fromRGB(236, 186, 48),
	GOLD_REFLECT = 0.32,
	-- GOLD FLEX: the face on the note (an avatar headshot, rbxthumb)
	FACE_PX = 150,
}

-- Description edits, so each row says exactly what it delivers (Roblox: a
-- pass must deliver what its description says). Proposed in the L3a report.
--   WARDROBE: "Stacks with the Cash suits" could be read as two suits at
--             once; the suit slot holds one.
--   GOLD_FLEX: the pass is the FINISH; the gun itself is the Cash item.
--   LOADOUT:  the switcher is in the shop (menu), not at the desk.
Config.robuxBySku("PASS_WARDROBE").desc = "Four suits that should not be worn to work. Worn one at a time, like the Cash suits."
Config.robuxBySku("PASS_GOLD_FLEX").desc = "A gold finish for the money gun, and the notes it fires carry your face."
Config.robuxBySku("PASS_LOADOUT").desc = "Save three full loadouts and switch between them in the shop."
Config.robuxBySku("PASS_FLOOR_BOSS").note = "The nameplate is filtered. Everything else is gold."

-- Built and measured (Dev/Tests/Passes): each row now delivers exactly what
-- its description says. Still id 0: nothing is on sale until the ids exist.
Config.PURCHASES.DELIVERS.PASS_WARDROBE = true
Config.PURCHASES.DELIVERS.PASS_GOLD_FLEX = true
Config.PURCHASES.DELIVERS.PASS_LOADOUT = true
Config.PURCHASES.DELIVERS.PASS_FLOOR_BOSS = true

-- ── L1b (2026-10-04): a ticker colour per asset, chosen for TYPE ──────
-- `color` is a WORLD-PROP colour (OIL is near-black, STONK is literally
-- green, BNN red). `uiColor` is what a ticker SYMBOL is lettered in on the
-- terminal, the desk monitors and the wall: never green, never red (those two
-- mean up and down), all distinct from each other (CIE76 dE >= 25), and all
-- at least 5.9:1 against the terminal navy (10,18,34). Measured by the
-- Terminal test suite (server/Dev/Tests/Terminal.luau). Read with
-- Config.assetInk(asset).
do
	local UI_COLOR = {
		BTC   = Color3.fromRGB(255, 152, 56),  -- orange
		GOLD  = Color3.fromRGB(236, 190, 70),  -- gold
		OIL   = Color3.fromRGB(168, 192, 236), -- steel
		BNN   = Color3.fromRGB(255, 246, 150), -- lemon
		STONK = Color3.fromRGB(80, 212, 240),  -- cyan
		AERO  = Color3.fromRGB(204, 132, 255), -- violet
		DOGZ  = Color3.fromRGB(255, 138, 208), -- pink
		MOON  = Color3.fromRGB(96, 170, 255),  -- azure
		VOLT  = Color3.fromRGB(120, 134, 255), -- indigo
		BRIK  = Color3.fromRGB(230, 176, 136), -- sand
		BLDG  = Color3.fromRGB(214, 216, 190), -- putty
		NRML  = Color3.fromRGB(232, 180, 240), -- lilac
	}
	for _, a in ipairs(Config.ASSETS) do
		if UI_COLOR[a.id] then a.uiColor = UI_COLOR[a.id] end
	end
end

function Config.assetInk(a: any): Color3
	return (typeof(a) == "table" and typeof(a.uiColor) == "Color3") and a.uiColor
		or Color3.fromRGB(245, 179, 1)
end


-- ═════════════════════════════════════════════════════════════════════
-- (2026-10-05) SOUNDS COME FROM EVERYWHERE NOW. The owner: "the sounds seem
-- like they're coming from random places … you have to be looking in a
-- certain direction". Bank sounds are GLOBAL by default (no 3D panning, no
-- distance roll-off); shared/SoundBank explains. Tune here:
--   GLOBAL   x every non-positional bank sound's volume (1 = as tuned)
--   NEAR     a positional sound's full-volume radius (studs) unless its
--            bank entry has its own `near`
--   OTHERS   a PERSONAL sound: what everyone else hears (x; 0 = nothing)
--   PERSONAL SOUND_USE keys about one player's body: they hear it full,
--            everyone else at OTHERS
--   PRIVATE  SOUND_USE keys only that player hears
-- (Phone texts, a purchase and FACEPLATE are client-played: already yours.)
-- ═════════════════════════════════════════════════════════════════════
Config.SOUND_PLAY = {
	GLOBAL = 1,
	NEAR = 30,
	OTHERS = 0.45,
	PERSONAL = {
		LIQUIDATION = true, BULLET_TIME = true, LIQUIDATED_DROP = true,
		BODY_DROP = true, PEEL_SLIP = true,
	},
	-- the HR room is glass: everyone can see in, nobody can hear
	PRIVATE = { HR_STICKER = true },
}
-- The two kept positional, on purpose:
-- the desk phone (Interactables): WHICH desk is ringing is the point. Full
-- volume across most of the floor (near 45), panned so you can find it.
Config.SOUND_BANK["ringing-phone"].positional = true
Config.SOUND_BANK["ringing-phone"].near = 45
Config.SOUND_BANK["ringing-phone"].range = 220
-- the forklift's reversing beeper: it is a moving thing in the break room;
-- the beep says where it is. Never faint (near 50) inside the office.
Config.SOUND_BANK["forklift"].positional = true
Config.SOUND_BANK["forklift"].near = 50
Config.SOUND_BANK["forklift"].range = 220

-- ═════════════════════════════════════════════════════════════════════
-- 2026-10-05 — PACING: fewer, more varied events (Services/EventDirector
-- rules 7-10). The owner: "a lot of events ... the same events ... it's just
-- certain ones that play". Measured (EventDirectorSim, 40 seeds x 7 days):
-- 13-16 things a 300 s day, two thirds of them VERA's tips and the phone,
-- and ten daily schedulers (the morning debrief, sneeze, reply all, money
-- pile, assemble shot, the drills...) taking ~60% of the real starts.
--   BUDGET       main starts per ramp day (was 2-3 ... 5-7)
--   SOFT_BUDGET  the daily auto-rolls (SOFT) + the ambient pop-ups (the
--                phone, VERA: SOFT_ONCE = her three beats pay once a day)
--   SOFT_GAP     seconds between two ambient soft pop-ups
--   VARIETY      never twice a day (except REPEATS); fired yesterday ->
--                allowed today at YESTERDAY, two days ago at TWO_DAYS;
--                DAY_CHANCE from DAY_CHANCE_FROM (VERA: not every day);
--                EVERY_DAY kinds never rest; the shuffle bag: a pool member
--                that had its turn weighs BAG_USED until BAG_FILL of the
--                pool has had one
-- ═════════════════════════════════════════════════════════════════════
do
	local ED = Config.EVENT_DIRECTOR
	ED.BUDGET = { { 2, 2 }, { 2, 3 }, { 3, 3 }, { 3, 4 }, { 3, 4 }, { 4, 5 }, { 4, 5 } }
	ED.SOFT_BUDGET = { { 2, 3 }, { 3, 3 }, { 3, 4 }, { 3, 4 }, { 3, 4 }, { 4, 5 }, { 4, 5 } }
	ED.SOFT_GAP = 20
	ED.SOFT = { SNEEZE = true, REPLY_ALL = true, MONEY_PILE = true, ASSEMBLE_SHOT = true,
		VERA_TIP = true, DESK_CALL = true }
	ED.SOFT_ONCE = { VERA_TIP = true }
	ED.VARIETY = {
		YESTERDAY = 0.15, TWO_DAYS = 0.5,
		BAG_USED = 0.05, BAG_FILL = 0.75,
		REPEATS = { VERA_TIP = true, DESK_CALL = true, CRAWL = true },
		EVERY_DAY = { DESK_CALL = true, CRAWL = true },
		DAY_CHANCE = { VERA_TIP = 0.5 },   -- VERA is not every day (day 1 included)
		DAY_CHANCE_FROM = 1,
	}
	-- the daily coins, lowered (each still rests the day after it fired)
	Config.BODIES.SNEEZE.DAY_CHANCE = 0.35            -- was 0.6
	Config.SPECTACLE.MONEY_PILE.DAY_CHANCE = 0.3      -- was 0.45
	Config.OFFICE_COMEDY.REPLY_ALL.CHANCE = 0.3       -- was 0.5
	Config.OFFICE_DRILLS.SCHEDULE.CHANCE = { FIRE_DRILL = 0.14, HR_MEETING = 0.18, ELEVATOR = 0.18 } -- was .22/.28/.28
	-- the phone: ~3 calls a day, not ~5 (and each one is a soft start)
	Config.DESK_CALLS.GAP_MIN = 70                    -- was 45
	Config.DESK_CALLS.GAP_MAX = 115                   -- was 80
end

-- ═════════════════════════════════════════════════════════════════════
-- S3 — ANALYTICS AND ERROR REPORTING (Services/Analytics.luau, docs/ANALYTICS.md)
-- Roblox AnalyticsService: onboarding funnel, Cash economy, run progression,
-- rate-limited custom events, deduplicated error reports. Roblox drops every
-- event sent from Studio, so in Studio the module sends NOTHING and only
-- keeps (and, with STUDIO_LOG, prints) a debug log: playtests never reach
-- the Creator Dashboard.
--   ENABLED            false = the whole module is silent (hooks stay no-ops)
--   STUDIO_LOG         print each would-be event in Studio ("[Analytics:studio]")
--   BUDGET_SHARE       Roblox allows 120 + 20 x CCU requests a minute per
--                      server; we use this share of it and drop the rest
--   OPTIONAL_SHARE     custom events and errors may only use this share of
--                      OUR budget, so the funnel/economy/progression never starve
--   CUSTOM_PER_MIN     one player, one custom event name, per minute
--   ERROR_PER_MIN      error events sent per minute per server (both sides)
--   ERROR_REPEAT_S     a signature already sent is re-sent (with its new
--                      count) at most this often
--   ERROR_SIGS_MAX     distinct error signatures sent per server, ever
--   ERROR_RING         errors kept for the dev panel (INFO · ERROR LOG)
--   CLIENT_ERR_PER_MIN / CLIENT_ERR_SESSION / CLIENT_STEPS_SESSION
--                      what one client may send on ClientTelemetry
--   TUTORIAL_STEPS     the tutorial's "n / 7" count. The onboarding step
--                      NUMBERS after the tutorial depend on it: change it
--                      only together with Tutorial.luau (see ANALYTICS.md)
--   NEW_WAIT           seconds to wait for a profile before "Joined" decides
--                      whether this player is new (unknown = new)
-- ═════════════════════════════════════════════════════════════════════
Config.ANALYTICS = {
	ENABLED = true,
	STUDIO_LOG = true,
	BUDGET_SHARE = 0.6,
	OPTIONAL_SHARE = 0.6,
	CUSTOM_PER_MIN = 6,
	ERROR_PER_MIN = 6,
	ERROR_REPEAT_S = 600,
	ERROR_SIGS_MAX = 60,
	ERROR_RING = 50,
	CLIENT_ERR_PER_MIN = 5,
	CLIENT_ERR_SESSION = 20,
	CLIENT_STEPS_SESSION = 40,
	TUTORIAL_STEPS = 7,
	NEW_WAIT = 20,
}

-- ═════════════════════════════════════════════════════════════════════
-- S2 (2026-10-05) — RETENTION: badges, the daily login streak, the three
-- daily challenges, the career rank, the group reward, the weekly boards.
-- Logic: shared/RetentionRules.luau (pure, lune-checked) and
-- server/Services/Retention.luau. Owner setup: docs/BADGES_SETUP.md.
-- All Cash here is persistent CASH (cosmetics only), never Bank.
-- ═════════════════════════════════════════════════════════════════════

--[[
	BADGES. Every id is 0 until the owner creates the badge on the Creator
	Dashboard and pastes its id here (same pattern as Config.ROBUX). An id of
	0 is never awarded, but the profile still RECORDS that the player earned
	it, so on the day the id lands everyone who already earned it is awarded
	it on their next join. `key` is what the profile stores: never rename one.
]]
Config.BADGES = {
	{ key = "WELCOME",       id = 0, name = "First Day of Work",
	  desc = "Joined the firm. Nobody checked the references." },
	{ key = "FIRST_DAY",     id = 0, name = "Made Quota",
	  desc = "Survived a trading day. The number was met. Just." },
	{ key = "SEVEN_QUOTAS",  id = 0, name = "A Full Week",
	  desc = "Met quota on seven days in total. The firm has started to expect it." },
	{ key = "LIQUIDATED",    id = 0, name = "Margin of Error",
	  desc = "Had a position liquidated. The desk kept the stake. That is what the desk does." },
	{ key = "ARRESTED",      id = 0, name = "Assisting With Enquiries",
	  desc = "Taken out of the office in handcuffs. The lift was on time for once." },
	{ key = "LEAVING_DO",    id = 0, name = "The Leaving Do",
	  desc = "Cashed out a run at the last bell. Somebody brought a cake." },
	{ key = "HUNDRED_X",     id = 0, name = "Times One Hundred",
	  desc = "Closed a x100 trade in profit. Compliance would like a word." },
	{ key = "GG_EZ",         id = 0, name = "Somebody Said It",
	  desc = "Said GG FRICKING EZ on the floor. Somebody told them not to." },
	{ key = "MET_VERA",      id = 0, name = "It's Me",
	  desc = "Met Vera properly. The assistant is still installed." },
	{ key = "BOSS_DEFEATED", id = 0, name = "Margin Call Defeated",
	  desc = "Beat a margin call. It will be back." },
	{ key = "BULL_RUB",      id = 0, name = "For Luck",
	  desc = "Rubbed the bull. The bull did not comment." },
	{ key = "STREAK_7",      id = 0, name = "Seven Mornings",
	  desc = "Came in seven days in a row. HR has noted the attendance." },
	{ key = "RANK_VP",       id = 0, name = "Vice President",
	  desc = "Promoted to Vice President. There are four hundred of them." },
}

function Config.badgeByKey(key: any)
	if typeof(key) ~= "string" then return nil end
	for _, b in ipairs(Config.BADGES) do
		if b.key == key then return b end
	end
	return nil
end

--[[
	THE CAREER. A rank from lifetime stats: days survived (quota met) AND
	lifetime Cash, both required. Shown on the menu's TODAY card and engraved
	under the name on a worn nameplate. Never affects the market.
]]
Config.CAREER_RANKS = {
	{ id = "INTERN",    name = "Intern",              days = 0,   cash = 0 },
	{ id = "ANALYST",   name = "Analyst",             days = 3,   cash = 10_000 },
	{ id = "ASSOCIATE", name = "Associate",           days = 10,  cash = 50_000 },
	{ id = "VP",        name = "Vice President",      days = 25,  cash = 150_000 },
	{ id = "DIRECTOR",  name = "Director",            days = 50,  cash = 400_000 },
	{ id = "MD",        name = "Managing Director",   days = 100, cash = 1_000_000 },
	{ id = "PARTNER",   name = "Partner",             days = 200, cash = 2_500_000 },
}

--[[
	THE DAILY LOGIN STREAK and THE THREE DAILY CHALLENGES.
	  DAY_SECONDS       the day boundary is UTC midnight (server clock only)
	  STREAK_CASH       Cash for day 1, 2, ... of a streak; past the end the
	                    last value repeats. A missed UTC day resets to day 1.
	  CHALLENGES_PER_DAY how many are drawn from POOL each UTC day (the same
	                    three for that player all day, on every server)
	  POOL              `event` is what Services/Retention counts; `target`
	                    how many; `cash` paid the moment it completes
	  GROUP_RECHECK     seconds between a player's "I joined" re-checks
]]
Config.RETENTION = {
	DAY_SECONDS = 86_400,
	STREAK_CASH = { 1_000, 1_500, 2_000, 2_500, 3_000, 4_000, 5_000 },
	CHALLENGES_PER_DAY = 3,
	POOL = {
		{ id = "GREEN_5",  event = "closeGreen",      target = 5, cash = 2_000,
		  text = "Close 5 trades in profit" },
		{ id = "SHORT_3",  event = "closeShortGreen", target = 3, cash = 2_500,
		  text = "Close 3 shorts in profit" },
		{ id = "MARGIN_1", event = "bossWon",         target = 1, cash = 3_000,
		  text = "Survive a margin call" },
		{ id = "BULL_1",   event = "bullRub",         target = 1, cash = 1_500,
		  text = "Rub the bull" },
		{ id = "QUOTA_2",  event = "quota",           target = 2, cash = 3_000,
		  text = "Make quota twice" },
		{ id = "BIG_1",    event = "bigClose",        target = 1, cash = 2_500,
		  text = "Close one trade at +50% or better" },
		{ id = "LEVER_1",  event = "highLeverGreen",  target = 1, cash = 2_500,
		  text = "Close a x50 or bigger trade in profit" },
	},
	BIG_CLOSE_PCT = 50,        -- bigClose: net on margin, percent
	HIGH_LEVER = 50,           -- highLeverGreen: leverage at least this
	GROUP_RECHECK = 10,
	WEEK_BOARD_PREFIX = "BrokeStreetWeek_v1_",  -- + "solo_2026W41" (ISO week, UTC)
}

--[[
	THE GROUP REWARD (LAUNCH_AUDIT P1-10). Free for members of the owning
	group, checked on the server (IsInGroup / GetGroupsAsync, pcall'd). Worn
	like a Robux suit: never written into `cosmetics`, so leaving the group
	takes it off. Built in Services/Wardrobe (the lanyard and its card).
]]
Config.GROUP_REWARD = {
	GROUP_ID = 0,   -- the owning group's id (set before publishing; 0 = off)
	ITEM = { id = "GROUP_LANYARD", name = "The Company Lanyard", kind = "neck", group = true,
	  desc = "Free for members of the group. It opens no doors. It has your rank on it." },
}

-- The lanyard is looked up through the same door as the Robux suits, so
-- Save's equip / sanitise / equippedOf and Wardrobe treat it the same way.
-- Not added to PASS_COSMETICS: the shop sells that list for Robux.
do
	local base = Config.passCosmetic
	function Config.passCosmetic(id: any)
		local hit = if base then base(id) else nil
		if hit then return hit end
		if id == Config.GROUP_REWARD.ITEM.id then return Config.GROUP_REWARD.ITEM end
		return nil
	end
end

-- ═════════════════════════════════════════════════════════════════════
-- M1 (2026-10-05) — THINGS PEOPLE BUY (docs/MONETIZATION_PLAN_2026-10.md)
-- Five new Robux rows, all id = 0 (the owner creates them; prices are her
-- call — docs/MONETIZATION_SETUP.md §6). Server: Services/MoneyMoments
-- (the three floor-wide moments, the bell stand, the first-purchase card),
-- Purchases (THE EXECUTIVE PACKAGE's `includes`, Gold Flex's `lends`),
-- Mechanics + shared/EmotePoses (THE DESK MOVES). Client:
-- client/MoneyMoments.client.luau, UI/MoneyCard. Pure rules:
-- shared/MoneyRules. Live prices: shared/RobuxPrice.
--
-- Every moment is COSMETIC: no price, Bank, Heat, quota, event or call odds
-- move, nothing is random, and trading never freezes (unlike NOISE_COPS).
-- ═════════════════════════════════════════════════════════════════════
do
	local function add(row: any)
		if Config.robuxBySku(row.sku) then return end   -- a second apply is a no-op
		table.insert(Config.ROBUX, row)
	end
	-- `switch = false`: not counted by Config.allPassIdsSet (below), so the
	-- ownership switch still turns on the day the original six ids exist.
	add({ id = 0, sku = "PASS_DESK_MOVES", kind = "pass", price = 99,
	  name = "The Desk Moves",
	  desc = "Four office emotes: the slow clap, the phone to the ear, the desk lean and the finger guns.",
	  note = "Emotes. Everyone on the floor can see them.", switch = false })
	-- [HER CALL] the price. The five bought one at a time are 895 R$.
	add({ id = 0, sku = "BUNDLE_EXECUTIVE", kind = "pass", price = 699,
	  name = "The Executive Package",
	  desc = "All five passes in one: The Floor Boss, The Wardrobe, Gold Flex Kit, The Chant and Extra Loadout Slots.",
	  note = "The five are 895 bought one at a time.",
	  includes = { "PASS_FLOOR_BOSS", "PASS_WARDROBE", "PASS_GOLD_FLEX", "PASS_CHANT", "PASS_LOADOUT" },
	  showMaxOwned = 1,   -- the card is shown only to players owning at most one of the five
	  switch = false })
	-- floor-wide moments: `at` is where they are sold on the floor
	add({ id = 0, sku = "PROD_RAIN", kind = "product", price = 99, at = "floor",
	  name = "Make It Rain",
	  desc = "For 20 seconds notes fall from the ceiling over every desk on the floor, each with your face on it. The banner says who paid.",
	  note = "Props. The Bank does not move." })
	add({ id = 0, sku = "PROD_BAND", kind = "product", price = 149, at = "floor",
	  name = "The Band",
	  desc = "The band (chimpanzees, in shakos) comes out of the lift, marches one lap of the floor and goes back in. The banner says who hired them.",
	  note = "Trading carries on. Nobody knows why." })
	add({ id = 0, sku = "PROD_BELL", kind = "product", price = 49, at = "bell",
	  name = "Ring The Bell",
	  desc = "You ring the brass bell by the lift. Everyone on the floor hears it, and the banner says it was you.",
	  note = "Nothing happens. That is the bell." })

	Config.robuxBySku("PROD_SNACK").at = "machine"
	Config.robuxBySku("PROD_ROUND").at = "floor"

	-- Q3: GOLD FLEX delivers what it says even to a buyer without the Cash
	-- gun. The pass LENDS the money gun while it is owned (Purchases:
	-- passOwnsCosmetic, Interactables:lend); nothing is written into the
	-- profile, so a refund leaves nothing behind. (A known exception to
	-- "Robux never buys what Cash buys", like the Signing Bonus.)
	local gold = Config.robuxBySku("PASS_GOLD_FLEX")
	gold.lends = { "MONEY_GUN" }
	gold.desc = "A gold money gun, yours while you own the pass, and the notes it fires carry your face."
	gold.note = "If you bought the Cash gun as well, that one turns gold too."
	-- Q4: Robux compared to Cash is not a "cheaper"
	Config.robuxBySku("BUNDLE_SIGNING_BONUS").note = "About six days of Cash, on day one."

	Config.PURCHASES.DELIVERS.PASS_DESK_MOVES = true    -- Mechanics: the four emotes, gated on this pass
	Config.PURCHASES.DELIVERS.BUNDLE_EXECUTIVE = true   -- Purchases: owning it owns the five
	Config.PURCHASES.DELIVERS.PROD_RAIN = true          -- MoneyMoments:rain
	Config.PURCHASES.DELIVERS.PROD_BAND = true          -- MoneyMoments:band (SetPieces:chimpBand)
	Config.PURCHASES.DELIVERS.PROD_BELL = true          -- MoneyMoments:bell (the stand is built at boot)

	-- the Config.luau compliance asserts ran before these rows existed: again
	for _, r in ipairs(Config.ROBUX) do
		assert(r.desc and #r.desc > 0, ("Config.ROBUX %s has no description"):format(tostring(r.sku)))
		assert(r.kind == "pass" or r.kind == "product", ("Config.ROBUX %s has an unknown kind"):format(tostring(r.sku)))
		assert(r.cash == nil and r.cashMult == nil and r.multiplier == nil,
			("Config.ROBUX %s sells Cash or a multiplier — ruled out"):format(tostring(r.sku)))
		assert(r.kind ~= "product" or (r.contents == nil and r.includes == nil and r.lends == nil),
			("Config.ROBUX %s is a developer product with permanent contents"):format(tostring(r.sku)))
		assert(Config.PURCHASES.DELIVERS[r.sku] ~= nil,
			("Config.ROBUX %s has no Config.PURCHASES.DELIVERS entry"):format(tostring(r.sku)))
		if r.includes then
			for _, sku in ipairs(r.includes) do
				local inc = Config.robuxBySku(sku)
				assert(inc and inc.kind == "pass" and inc.includes == nil,
					("Config.ROBUX %s includes %s, which is not a single pass"):format(tostring(r.sku), tostring(sku)))
			end
		end
	end

	-- The ownership switch counts the original passes only (see `switch`).
	function Config.allPassIdsSet(): boolean
		local n = 0
		for _, r in ipairs(Config.ROBUX) do
			if r.kind == "pass" and r.switch ~= false then
				n += 1
				if (tonumber(r.id) or 0) <= 0 then return false end
			end
		end
		return n > 0
	end
end

-- Q2: the menu shop's GAMEPASSES order. The cheapest door first (the
-- Signing Bonus), then the Floor Boss, which anchors the price of the rest.
-- Rows not named keep their Config.ROBUX order after these (MoneyRules.shopOrder).
Config.ROBUX_SHOP_ORDER = {
	"BUNDLE_SIGNING_BONUS", "PASS_FLOOR_BOSS", "BUNDLE_EXECUTIVE", "PASS_WARDROBE", "PASS_GOLD_FLEX",
	"PASS_CHANT", "PASS_DESK_MOVES", "PASS_LOADOUT",
	"PROD_BELL", "PROD_SNACK", "PROD_ROUND", "PROD_RAIN", "PROD_BAND",
}

--[[
	THE FLOOR-WIDE MOMENTS (Services/MoneyMoments). One queue per server:
	one at a time, GAP seconds after a rain or the band (BELL_GAP after the
	bell) before the next starts, and nothing starts in the last BELL_GUARD
	seconds before a trading day's bell. A purchase is granted at once and
	queued; the buyer is told how many are ahead of them.
	  RAIN   SECONDS long; every EVERY s one note over each desk (PER_DESK),
	         HEIGHT studs above the desk top (lower if the ceiling is), SPREAD
	         studs either side, falling at FALL studs/s, lasting LIFE s
	  BAND   SECONDS: SetPieces:chimpBand's length (the route sets the speed)
	  BELL   SWINGS rocks of the bell; the stand stands STAND_FROM_LIFT studs
	         out of the lift mouth and SIDE studs to one side (searched free)
	  VOLUME a trim per moment, for the sound feedback loop
]]
Config.MONEY_MOMENTS = {
	GAP = 45,
	BELL_GAP = 8,
	BELL_GUARD = 15,
	QUEUE_MAX = 8,           -- the shops stop offering a moment past this many waiting
	RAIN = { SECONDS = 20, EVERY = 0.5, PER_DESK = 1, HEIGHT = 9, SPREAD = 2.6, FALL = 3.5, LIFE = 7, VOLUME = 1 },
	BAND = { SECONDS = 25, VOLUME = 1 },
	BELL = { SWINGS = 3, VOLUME = 1, STAND_FROM_LIFT = 7, SIDE = 7, NAME = "BEL_BellStand" },
	-- the PA banner. {name} is the buyer's DisplayName, upper case.
	LINES = {
		RAIN = { kicker = "MAKE IT RAIN", by = "COURTESY OF {name}", text = "The ceiling is paying out. The Bank has not moved." },
		BAND = { kicker = "THE BAND", by = "HIRED BY {name}", text = "Nobody knows why. Trading carries on." },
		BELL = { kicker = "THE BELL", by = "RUNG BY {name}", text = "Somebody has rung the bell. Nothing has happened." },
	},
	QUEUED = "Paid. %d ahead of you. It starts when the floor is clear.",
	NEXT = "Paid. You are next.",
}
-- sounds (each one goes to the owner for feedback; trims are the VOLUMEs above)
Config.SOUND_USE.MONEY_RAIN = "audiojoiner"   -- the cash register, global, as the notes start
Config.SOUND_USE.MONEY_BELL = "ding"          -- PLACEHOLDER until the BELL slot has her audio
Config.SOUND_BANK["ding"].where = "PLACEHOLDER: RING THE BELL (M1). Is it a bell? If not, unwire it"

--[[
	THE FIRST-PURCHASE CARD (quick win Q6). Once per player, ever: in the
	SHOP phase after their first survived day, if they own no pass, one
	dismissible card offering SKU. No timer. The profile's settings.offerSeen
	(an additive Save setting, 0 / 1) is set the moment it is shown and on
	any purchase, so it never comes back.
]]
Config.FIRST_OFFER = {
	SKU = "BUNDLE_SIGNING_BONUS",
	PHASE = "SHOP",
	DELAY = 3,              -- seconds into the SHOP phase (after THE SHOP IS OPEN card)
	KICKER = "BEFORE YOU GO BACK IN",
	LINE = "You survived a day. The firm noticed your suit.",
}
-- THE DESK MOVES: the slow clap's clap. The owner to supply; 0 plays nothing.
Config.MECHANICS.CHANT.CLAP_ID = Config.MECHANICS.CHANT.CLAP_ID or 0

-- ═════════════════════════════════════════════════════════════════════
-- OCT6 F5 — the shop says what things do and where they go.
-- Her playtest: "Where do I equip the wardrobe stuff? What happens with
-- Gold Flex? Extra loadout slots — I think it's infinite. What is the
-- Floor Boss? What is the corner desk for?"
--
-- Config.HOW_TO_USE is read by shared/HowToUse (pure) and drawn by:
--   * every menu shop card: one strip along the bottom, `cap` (the grey
--     label) + `text` (white). Keep `text` to ~34 characters: it is ONE line.
--   * UI/HowToCard: the HOW TO USE card after a purchase / grant. `steps`
--     (two or three short lines, white); `action` names a button that opens
--     the right place in the menu ("WARDROBE" = the shop's MY WARDROBE view).
--     A row with no `steps` gets no card (the floor products: the moment
--     itself is the receipt).
-- SKU rows key on Config.ROBUX skus, ITEM rows on a cosmetic id (overrides),
-- SLOT rows on a cosmetic `kind` (the default for every Cash item).
-- "{stunt}" in any text is replaced by Config.STUNTS.KEY.
-- "in your hotbar" is the word lane F4's custom 3-slot hotbar uses.
-- ═════════════════════════════════════════════════════════════════════
Config.HOW_TO_USE = {
	KICKER = "HOW TO USE",
	WARDROBE_BUTTON = "MY WARDROBE",         -- the shop's button and the card's
	SKU = {
		PASS_FLOOR_BOSS = { cap = "SIT", text = "The gold corner desk, by the window",
			steps = {
				"Walk to the corner desk by the window. Its plaque says RESERVED · FLOOR BOSS.",
				"Sit. Everything at it turns gold and the plate says your name.",
				"Type your own plate: Shop > My Wardrobe > THE NAMEPLATE.",
			}, action = "WARDROBE" },
		PASS_WARDROBE = { cap = "WEAR IT", text = "Shop > My Wardrobe > EQUIP",
			steps = {
				"Four suits are in My Wardrobe now.",
				"Press EQUIP on one. One suit at a time.",
				"You wear it on the floor.",
			}, action = "WARDROBE" },
		PASS_GOLD_FLEX = { cap = "IN HAND", text = "Your money gun turns gold",
			steps = {
				"On the floor the money gun is in your hotbar. It is gold.",
				"Fire it. Every note carries your face.",
				"Bought the Cash gun as well? That one is gold too.",
			} },
		PASS_CHANT = { cap = "PRESS", text = "T on the floor: the emote pad",
			steps = {
				"On the floor press T, or THE CHANT bottom left.",
				"Pick one. Everyone on the floor hears it.",
			} },
		PASS_DESK_MOVES = { cap = "PRESS", text = "T on the floor: the emote pad",
			steps = {
				"On the floor press T, or the pill bottom left.",
				"Pick one of the four. Everyone can see it.",
			} },
		PASS_LOADOUT = { cap = "SWITCH", text = "Shop > My Wardrobe > Loadouts",
			steps = {
				"Three slots. That is all of them.",
				"Put on what you want, then SAVE it into a slot.",
				"WEAR puts the whole outfit back on in one press.",
			}, action = "WARDROBE" },
		BUNDLE_SIGNING_BONUS = { cap = "WEAR IT", text = "Shop > My Wardrobe > EQUIP",
			steps = {
				"The navy suit, the aviators and the fern are yours.",
				"Press EQUIP on each one. The fern stands on your desk while you sit.",
			}, action = "WARDROBE" },
		BUNDLE_EXECUTIVE = { cap = "USE", text = "Each of the five, where it says",
			steps = {
				"Suits, loadouts, the nameplate: Shop > My Wardrobe.",
				"The corner desk: sit at it. The money gun: gold, in your hotbar.",
				"The emotes: press T on the floor.",
			}, action = "WARDROBE" },
		PROD_SNACK = { cap = "WHERE", text = "The vending machine, on the floor" },
		PROD_ROUND = { cap = "WHERE", text = "The vending machine, on the floor" },
		PROD_RAIN = { cap = "WHERE", text = "The vending machine, on the floor" },
		PROD_BAND = { cap = "WHERE", text = "The vending machine, on the floor" },
		PROD_BELL = { cap = "WHERE", text = "The brass bell by the lift" },
	},
	-- Cash items, by slot. Buying a Cash item equips it (Save:buyCosmetic).
	SLOT = {
		tool = { cap = "HOLD IT", text = "EQUIP. It is in your hotbar",
			steps = { "It is on: EQUIPPED on its card. One in your hand at a time.",
				"On the floor it is in your hotbar. Press its number to hold it." } },
		outfit = { cap = "WEAR IT", text = "EQUIP. You wear it on the floor",
			steps = { "It is on: EQUIPPED on its card. One suit at a time.", "You wear it on the floor." } },
		accessory = { cap = "WEAR IT", text = "EQUIP. You wear it on the floor",
			steps = { "It is on: EQUIPPED on its card. One per slot.", "You wear it on the floor." } },
		wrist = { cap = "WEAR IT", text = "EQUIP. On your wrist on the floor",
			steps = { "It is on: EQUIPPED on its card.", "You wear it on the floor." } },
		neck = { cap = "WEAR IT", text = "EQUIP. Round your neck on the floor",
			steps = { "It is on: EQUIPPED on its card.", "You wear it on the floor." } },
		flair = { cap = "WEAR IT", text = "EQUIP. It floats over your head",
			steps = { "It is on: EQUIPPED on its card.", "On the floor it floats over your head, with your name on it." } },
		desk = { cap = "DESK", text = "EQUIP. On your desk while you sit",
			steps = { "It is on: EQUIPPED on its card. One centrepiece.", "Sit at any desk on the floor. It is there while you sit." } },
		shelf = { cap = "DESK", text = "EQUIP. Behind your chair, sitting",
			steps = { "It is on: EQUIPPED on its card.", "Sit at any desk on the floor. It is behind you while you sit." } },
		floor = { cap = "DESK", text = "EQUIP. Beside your desk, sitting",
			steps = { "It is on: EQUIPPED on its card.", "Sit at any desk on the floor. It stands beside you while you sit." } },
		stunt = { cap = "FIRE IT", text = "EQUIP. Press {stunt} once a day",
			steps = { "It is on: EQUIPPED on its card. One stunt at a time.",
				"On the floor press {stunt} while the market is open. Once a day." } },
	},
	ITEM = {},
	-- the LOADOUTS section: three, and the word "three" is on everything
	LOADOUT_SUB = "Three saved outfits. Not more.",
	LOADOUT_HOW = { cap = "HOW", text = "SAVE what you have on. WEAR it later" },
	-- the shop's wardrobe view
	WARDROBE_LINE = "Everything you own, with its EQUIP button. One per slot.",
	SHOP_LINE = "Back to everything for sale.",
	EMPTY = "Nothing yet. The fern is 1,000 Cash.",
	-- the corner desk, to a non-owner who sat in it (PurchaseUpdate "reserved")
	RESERVED_KICKER = "RESERVED · FLOOR BOSS",
	RESERVED_LINE = "The corner desk comes with The Floor Boss pass. It is in the shop.",
	RESERVED_COOLDOWN = 8,   -- seconds between two of those, per player
}

-- (e) the plaque on the front of the corner desk, at rest (Services/Passes
-- writes it; the wedge on top still says PLATE_REST, "RESERVED")
Config.PASSES.PLAQUE_REST = "RESERVED · FLOOR BOSS"

-- (d) "Extra Loadout Slots" read as infinite. [HER CALL] the name; the id is
-- still 0, so the pass is created with this name (MONETIZATION_SETUP §2).
do
	local lo = Config.robuxBySku("PASS_LOADOUT")
	lo.name = "Three Loadout Slots"
	lo.desc = "Three saved outfits, not more. Save what you have on into a slot; WEAR puts it all back on in one press."
	lo.note = "Convenience. Changes nothing you can do."
	local ex = Config.robuxBySku("BUNDLE_EXECUTIVE")
	ex.desc = "All five passes in one: The Floor Boss, The Wardrobe, Gold Flex Kit, The Chant and Three Loadout Slots."
end


-- ═════════════════════════════════════════════════════════════════════
-- OCT6 F2 — camera and staging (the owner's 2026-10-06 playtest).
-- Pure maths in shared/StagingRules; ISSUES "2026-10-06 — F2".
-- ═════════════════════════════════════════════════════════════════════
-- THE GROUP PHOTO: the camera starts this far in front of the camcorder's
-- pivot (its lens hood ends 0.88 in front; starting at 0.4 put the camera
-- INSIDE the hood: the dark ring that "whooshed in and out"), then pushes.
Config.SPECTACLE.GROUP_PHOTO.LENS_CLEAR = 1.3
Config.SPECTACLE.GROUP_PHOTO.PUSH = 0.6
Config.SPECTACLE.GROUP_PHOTO.FLASH_FADE = 0.55   -- seconds the white flash takes to clear
-- THE ASSEMBLE SHOT: the open side, and up over the furniture when pulled in
Config.SPECTACLE.ASSEMBLE.SWEEP_DEG = 220
Config.SPECTACLE.ASSEMBLE.MAX_LIFT = 3.5      -- studs it may rise when a wall/desk pulls it in
-- THE MONEY PILE: real cash bricks ride in on the forks (no placeholder box)
Config.SPECTACLE.MONEY_PILE.LOAD_PER_LAYER = 4
Config.SPECTACLE.MONEY_PILE.LOAD_LAYERS = 5
-- THE ELEVATOR: short. The boss appears beside you (the lift side), a quick
-- walk, the doors (the fade). Target: <= 4 s from him appearing to the doors.
Config.OFFICE_DRILLS.ELEVATOR.APPEAR_PAUSE = 0.5   -- he stands there; you look at him
Config.OFFICE_DRILLS.ELEVATOR.WALK_SPEED = 16      -- studs/s (was 8)
Config.OFFICE_DRILLS.ELEVATOR.MAX_WALK_SPEED = 24
Config.OFFICE_DRILLS.ELEVATOR.WALK_BUDGET = 2.4    -- seconds of walking at most; longer is cut by the fade
Config.OFFICE_DRILLS.ELEVATOR.DOOR_BEAT = 0.45     -- at the doors: the fade to black
Config.OFFICE_DRILLS.ELEVATOR.TARGET = 4           -- the test's ceiling, seconds
-- THE BURN: you stay INSIDE at the window; the fire is on the balcony outside
Config.STUNTS.FLEX.THE_BURN.INSIDE_GAP = 1.6       -- studs from the glass's inner face to your root
for _, c in ipairs(Config.COSMETICS) do
	if c.id == "THE_BURN" then
		c.desc = "A pile of money, set on fire, outside your window. Every note says PROP. The fire department comes anyway."
	end
end
-- SPOOKY SEASON: readable. Full-size pumpkins (on the floor by a desk when
-- the desk is full), an adult-height ghost who comes quicker, a deeper wash.
Config.SET_PIECES.SPOOKY.GHOST_SPEED = 12
Config.SET_PIECES.SPOOKY.GHOST_TEMPLATES = { "NPC_Courier", "NPC_Plumber", "INT_Intern" }
Config.SET_PIECES.SPOOKY.FLOOR_SCALE = 1.3        -- a floor pumpkin, bigger than a desk one
Config.SET_PIECES.SPOOKY.MIN_DESK_SCALE = 0.8     -- smaller than this on a desk reads as nothing: floor instead


-- ═════════════════════════════════════════════════════════════════════
-- OCT6 F1 — randomness and the liquidation beat (the owner's 2026-10-06
-- playtest: "I keep getting the same events. VERITY always pops up at the
-- start of the round. GRR MONDAYS always pops up." Both WERE guaranteed:
-- GRR MONDAYS reserved a day-1 slot every run; VERA greeted every player
-- 15 s into every day and came out of the lift at once).
--   EVENT_DIRECTOR.RUN_BEATS  rolled once per run (EventDirector rule 11):
--     GRR_CHANCE       a run has GRR MONDAYS (day 1) at this chance
--     GRR_NEVER_TWICE  never two runs in a row on one server (and never the
--                      same victim twice running when anyone else is there)
--     VERA_CHANCE      VERA is installed this run at this chance ...
--     VERA_AGAIN       ... or this one, if she was in the last run
--     VERA_DAYS        {first, last}: the run day she arrives on (a short run
--                      can end before she comes: then she does not)
--     VERA_AT          {min, max} seconds into that day: never the first minute
--   EVENT_DIRECTOR.FIRST_START  {min, max}: each day, no normal or soft start
--                      before a moment rolled here (rule 12)
--   OFFICE_COMEDY.GRR_MONDAYS.AT_MIN/AT_MAX  when on day 1 (was 25-55 s)
--   MECHANICS.VERA.MIN_TIP_AT  none of her tips before this many seconds into
--                      any day; ARRIVE_LEAD: her first tip waits this long
--                      after she arrives. On later days she says MORNING
--                      only with the day's first tip (no 15 s greeting)
--   PRANKS.MORNING_CHANCE / BIG_HEAD_CHANCE  the debrief was every day anyone
--                      won or lost; MORNING_WINDOW {min, max} s after the bell
--   DESK_CALLS.FIRST_MIN / FIRST_MAX  the first ring of a day (was 25-35 s)
-- ═════════════════════════════════════════════════════════════════════
do
	local ED = Config.EVENT_DIRECTOR
	ED.RUN_BEATS = {
		GRR_CHANCE = 0.3, GRR_NEVER_TWICE = true,
		VERA_CHANCE = 0.5, VERA_AGAIN = 0.3,
		VERA_DAYS = { 1, 3 },
		VERA_AT = { 70, 170 },
	}
	ED.FIRST_START = { 20, 75 }
	-- her arrival asks as an ambient start (never during a bad moment) and
	-- never rests: the day she was planned for is the only day she can come
	ED.VARIETY.EVERY_DAY.VERA_ARRIVES = true
	Config.OFFICE_COMEDY.GRR_MONDAYS.AT_MIN = 40
	Config.OFFICE_COMEDY.GRR_MONDAYS.AT_MAX = 140
	Config.MECHANICS.VERA.MIN_TIP_AT = 60
	Config.MECHANICS.VERA.ARRIVE_LEAD = 25
	Config.PRANKS.MORNING_CHANCE = 0.5      -- THE CHAIN for the worst of yesterday
	Config.PRANKS.BIG_HEAD_CHANCE = 0.4     -- THE BIG HEAD for the best
	Config.PRANKS.MORNING_WINDOW = { 20, 80 }
	Config.DESK_CALLS.FIRST_MIN = 50
	Config.DESK_CALLS.FIRST_MAX = 170
end

--[[
	OCT6 F1 — THE LIQUIDATION BEAT, as rules (Services/Bodies, decided by
	shared/LiquidationRules). The owner: "LIQUIDATE ME and BULLET TIME look
	good. But we need a more concise system on when they pop up and when you
	actually get dragged to the elevator." Before: EVERY liquidation was the
	whole beat (scratch, bullet time, ragdoll, two interns, the lift).
	Each liquidation of a player is ONE of:
	  NONE   inside COOLDOWN s of that player's last beat, or while a camera
	         beat / staging holds them (the elevator, the group photo, the
	         assemble shot, an arrest, an anchored body, a crawl)
	  SMALL  limp on the spot for SMALL_SECONDS, then up (the oof only)
	  BIG    the record scratch + BULLET TIME, then limp BIG_SECONDS, then up.
	         BIG = lost at least BIG_MIN_LOSS and (BIG_SHARE of the Bank it
	         came out of, or opened at BIG_LEVERAGE or more)
	  DRAG   a BIG one that is ALSO at least DRAG_SHARE of the Bank (or
	         DRAG_LEVERAGE), the player's worst liquidation of the day so far,
	         and their first drag today (DRAG_PER_DAY): the whole beat, the
	         interns drag them to the lift
	The dev panel's LIQUIDATE ME is always the whole beat (DRAG).
]]
Config.BODIES.LIQUIDATION = {
	COOLDOWN = 60,
	BIG_MIN_LOSS = 500,
	BIG_SHARE = 0.08,
	BIG_LEVERAGE = 25,
	DRAG_SHARE = 0.2,
	DRAG_LEVERAGE = 100,
	DRAG_PER_DAY = 1,
	SMALL_SECONDS = 2.5,
	BIG_SECONDS = 4,
}


-- OCT6 F4 — the custom 3-slot hotbar (Services/Inventory, client/Hotbar.client).
-- Three DISTINCT things; the same thing stacks in one slot. A fourth is
-- refused (or, if it was paid for / gifted, goes in THE BAG) with the toast.
Config.HOTBAR = {
	SLOTS = 3,
	MAX_STACK = 9,
	-- owned cosmetics put in the hotbar at spawn, in this order; past
	-- SPAWN_FILL they go quietly in the bag so one slot is free for what
	-- you pick up (the ball, a station's cigar, a snack)
	SPAWN_FILL = 2,
	KIT_ORDER = { "MONEY_GUN", "CHAMPAGNE", "CIGAR", "BIG_CHEQUE", "BRICK_PHONE" },
	LINES = {
		FULL = { head = "HOTBAR FULL", sub = "Three things. You have two hands." },
		BAGGED = { head = "HOTBAR FULL", sub = "It went in the bag." },
		FULL_TAKE = { head = "HOTBAR FULL", sub = "Put something in the bag first." },
		STACK_FULL = { head = "THAT IS ENOUGH", sub = "Nine is plenty." },
	},
	TOAST_SECONDS = 2.6,
}


-- OCT6 F3a — stunt looks (the owner's playtest, 2026-10-06).
-- THE GLOW UP: the fan intern stood too close; she walks backwards farther out.
Config.STUNTS.FLEX.GLOW_UP.FAN_AHEAD = 5.6
-- THE SNAP: classic shirts and trousers only (a layered jacket wrapped over
-- the fur on her head and "extrapolated over my face"). true brings the
-- layered jackets back.
Config.STUNTS.FLEX.SNAP.LAYERED = false
-- THE PUMP: the arms must read on a bulky avatar — more growth, a throb at
-- the top of each rep (PULSE, a fraction of the arm), a real push-up
-- (PUSHUP_DIP degrees down, elbows bending). Was ARM_GAIN 0.85 / ARM_MAX 2.3.
Config.STUNTS.FLEX.THE_PUMP.ARM_GAIN = 1.25
Config.STUNTS.FLEX.THE_PUMP.ARM_MAX = 3.0
Config.STUNTS.FLEX.THE_PUMP.PULSE = 0.1
Config.STUNTS.FLEX.THE_PUMP.PUSHUP_DIP = 14
-- THE MONEY BELT: the carrier is NpcFactory's woman intern on the slim body
-- (INT_Intern if she is not built).
Config.STUNTS.FLEX.MONEY_BELT.RIG = "NPC_BeltIntern"


-- ═════════════════════════════════════════════════════════════════════
-- OCT6 F6 — THE OWNER'S OUTFITS (docs/OUTFITS.md: every id, where it is
-- used, and what Roblox's catalog API said it is, checked 2026-10-06).
-- Swap an id HERE; the NPC_LOOK entries below are built from these.
-- ═════════════════════════════════════════════════════════════════════
Config.OUTFITS = {
	-- SET_Officer (THE CUFFS, the NOISE COPS pair). Never COP_Officer.
	POLICE = {
		HAT = 122897770780809,     -- "Black Police Hat" (Hat)
		VEST = 129735699670242,    -- "South Korean police vest 1.0" (Front accessory)
		SHIRT = 16311871726,       -- "Police shirt" (classic shirt)
		PANTS = 4944607821,        -- "Police Pants" (classic pants)
	},
	-- FIR_Firefighter (FIRE DRILL, THE BURN). No helmet in it: the HeadFit helmet stays.
	FIRE_SUIT = 78731897442387,    -- "Firefighter Fire Protection Suit Uniform" (layered jacket, full suit)
	-- GRR MONDAYS' photographer. A BODY bundle (not a suit): these are its parts.
	TEDDY = {
		BUNDLE = 78763821673645,   -- "Teddy Bear" (body-parts bundle)
		Head = 72721313288792, Torso = 110189624120634,
		LeftArm = 119254605054334, RightArm = 134240098862950,
		LeftLeg = 138085376336864, RightLeg = 106291868995616,
		HEIGHT = 3.2,              -- studs, head top to soles (the old bear was ~3.2)
		FUR = Color3.fromRGB(196, 150, 104),
	},
	-- the cleanup crew (layered suits; the face is one of NPC_LOOK.HEADS)
	HAZMAT = {
		YELLOW = 12632572946,      -- "Yellow Hazmat Science Suit" (layered jacket)
		RED = 11698958726,         -- "Red Space Hazmat Suit" (layered jacket)
	},
	-- the prank costume pool (NpcFactory.applyCostume kinds)
	COSTUME = {
		DINO = 11941741105,        -- "Orange Giant Dinosaur Inflatable Suit Dino" (layered jacket)
		CRASH_DUMMY = 12306775481, -- "Normal Test Dummy Suit" (layered shirt)
		FAT_CARTOON = { BUNDLE = 17659261740109, Head = 90952965564950, Torso = 135761428241603,
			LeftArm = 87254415545789, RightArm = 90455152916910, LeftLeg = 70411319181981, RightLeg = 80376073392021 },
		KITTEN = { BUNDLE = 41371572578363, Head = 92368709427282, Torso = 119929611291244,
			LeftArm = 105953601548958, RightArm = 76462063943744, LeftLeg = 77295090009157, RightLeg = 103279317893347 },
		SPIDER = { BUNDLE = 6045808799025, Head = 103620329632060, Torso = 130522128666193,
			LeftArm = 115098852904525, RightArm = 109313207033004, LeftLeg = 70396110737836, RightLeg = 138620340420438 },
		SKELETON = { BUNDLE = 175363092789834, Head = 82824597949061, Torso = 122895743559735,
			LeftArm = 98101952423300, RightArm = 107925828814159, LeftLeg = 97614069130523, RightLeg = 135031992813193 },
		BAT_HEAD = 127788745429250,  -- "Batman Head" (Hat)
		BAT_SHIRT = 11057744650,     -- "Batman Shirt" (classic shirt)
		-- The owner's pants id 110776939170691 is "Poop Stained Hearts" (the
		-- POOP_UNDIES item already in the game), not the bat pants. This is the
		-- shirt's own matching "Batman Pants" (classic pants), from its description.
		BAT_PANTS = 11057778886,
		PYJAMAS = 16092670534,       -- "black and white pajamas" (classic pants)
	},
	CAPES = {
		GOLD = 77801570678203,       -- "Tung Tung Sahur God Cape" (back): THE GLOW UP, for the stunt
	},
	-- Checked and NOT wired (the lead's calls; docs/OUTFITS.md says why).
	HELD = {
		CAESARS_BOX = 114110200543520,    -- a real brand, not a fit (lead)
	},
	-- Avatar animation PACKS (bundles). The ids are the pack's catalog
	-- animation assets; NpcFactory resolves them to playable AnimationIds by
	-- building the rig from a HumanoidDescription that carries them.
	ANIM_PACKS = {
		WORM = { BUNDLE = 222352108593375, Idle = 78488419976707, Walk = 139084919449716, Run = 132205783157536 },
		HANDSTAND = { BUNDLE = 54114110658153, Idle = 119718678619654, Walk = 120779828540112, Run = 74743923335305 },
		FROLIC = { BUNDLE = 187220161497039, Idle = 78600194872183, Walk = 84897656536327, Run = 111979474495160 },
		FURRY = { BUNDLE = 145077181619782, Idle = 122017321744523, Walk = 124732270095091, Run = 78822241982559 },
	},
	-- the cleanup crew, after GRR MONDAYS' printer (and THE SNEEZE's desk). No banner.
	HAZMAT_BEAT = {
		ENABLED = true,
		AFTER_GRR = true,
		AFTER_SNEEZE = true,
		SNEEZE_CHANCE = 0.5, -- not after every sneeze
		DELAY = 3,           -- seconds after the scene is over
		WALK_SPEED = 9,
		WORK = 9,            -- seconds mopping / inspecting
	},
	-- "just there": an intern does the worm / a handstand walk / a frolic
	-- across the floor and goes back down. No banner. At most one a day,
	-- asked through the EventDirector as an ambient, SOFT kind (F1's pacing).
	AMBIENT = {
		ENABLED = true,      -- false: never (a pack whose walk did not resolve is skipped anyway)
		CHANCE = 0.4,        -- per trading day
		AT_MIN = 50, AT_MAX = 220,
		PACKS = { "WORM", "HANDSTAND", "FROLIC", "FURRY" },
		RIGS = { WORM = "INT_Worm", HANDSTAND = "INT_Handstand", FROLIC = "INT_Frolic", FURRY = "INT_Furry" },
		SPEED = { WORM = 5, HANDSTAND = 7, FROLIC = 9, FURRY = 9 },
		ACROSS = 34,         -- studs out from the lift, at most
		PAUSE = 2.5,         -- seconds at the far end
	},
}
do
	local O = Config.OUTFITS
	local L = Config.NPC_LOOK
	L.ITEMS.police_hat = { id = O.POLICE.HAT, type = "Hat" }
	L.ITEMS.police_vest = { id = O.POLICE.VEST, type = "Front" }
	L.CLASSIC.police_shirt = O.POLICE.SHIRT
	L.CLASSIC.police_pants = O.POLICE.PANTS
	L.ITEMS.fire_suit = { id = O.FIRE_SUIT, type = "Jacket" }
	L.ITEMS.hazmat_yellow = { id = O.HAZMAT.YELLOW, type = "Jacket" }
	L.ITEMS.hazmat_red = { id = O.HAZMAT.RED, type = "Jacket" }
	L.ITEMS.dino_suit = { id = O.COSTUME.DINO, type = "Jacket" }
	L.ITEMS.crash_dummy = { id = O.COSTUME.CRASH_DUMMY, type = "Shirt" }
	L.ITEMS.bat_head = { id = O.COSTUME.BAT_HEAD, type = "Hat" }
	L.ITEMS.gold_cape = { id = O.CAPES.GOLD, type = "Back" }
	L.CLASSIC.bat_shirt = O.COSTUME.BAT_SHIRT
	L.CLASSIC.bat_pants = O.COSTUME.BAT_PANTS
	L.CLASSIC.pyjamas = O.COSTUME.PYJAMAS
	-- body bundles: the dynamic head in HEADS, the five limbs as <KEY>_BODY
	local function body(key: string, b: any)
		L.HEADS[key] = b.Head
		L[string.upper(key) .. "_BODY"] = { Torso = b.Torso, LeftArm = b.LeftArm, RightArm = b.RightArm,
			LeftLeg = b.LeftLeg, RightLeg = b.RightLeg }
	end
	body("teddy", O.TEDDY)
	body("fat_cartoon", O.COSTUME.FAT_CARTOON)
	body("kitten", O.COSTUME.KITTEN)
	body("spider", O.COSTUME.SPIDER)
	body("skeleton", O.COSTUME.SKELETON)
end
-- CASUAL FRIDAY: the owner's costume pool; the poop undies stay in it
Config.PRANKS.CASUAL_KINDS = { "POOP_UNDIES", "DINO", "CRASH_DUMMY", "FAT_CARTOON", "KITTEN", "SPIDER",
	"SKELETON", "BAT_HERO" }
-- THE PYJAMAS: somebody came in in their pyjamas, till the bell (a quiet
-- colour row: Pranks draws the named banner)
table.insert(Config.COLOUR_EVENTS, { id = "PRANK_PYJAMAS", label = "THE DRESS CODE", quiet = true,
	kind = "cosmetic", once = true,
	telegraph = "SOMEBODY HAS COME STRAIGHT FROM BED",
	headline = "SOMEBODY HAS COME IN IN THEIR PYJAMAS", blurb = "They said they were working from home." })
Config.EVENT_TIERS.PRANK_PYJAMAS = 0
Config.EVENT_DIRECTOR.SECONDS.PRANK_PYJAMAS = 10
Config.EVENT_DIRECTOR.SECONDS.AMBIENT_INTERN = 20
-- the ambient intern spends a SOFT slot (never a big event's), once a day
Config.EVENT_DIRECTOR.SOFT = Config.EVENT_DIRECTOR.SOFT or {}
Config.EVENT_DIRECTOR.SOFT.AMBIENT_INTERN = true

-- ═════════════════════════════════════════════════════════════════════
-- OCT6 OWNER — her decisions of 2026-10-06 (docs/HANDOFF_2026-10-06.md §2)
-- ═════════════════════════════════════════════════════════════════════
-- The hotbar starts EMPTY: no free tools. You hold what you bought with
-- Cash (Config.COSMETICS kind "tool") or a pass gives / lends you. Worn and
-- desk cosmetics were already owner-only by construction. Owners get up to
-- SPAWN_FILL of theirs in the hotbar at spawn, the rest in the bag.
Config.ENFORCE_COSMETIC_OWNERSHIP = true
-- Small liquidations: stay seated. At the desk a SMALL one is a slump over
-- the desk (EmotePoses LIQ_SLUMP) and the oof; off the chair it is still
-- the short limp. "ragdoll" = the old slide out of the chair. BIG / DRAG
-- unchanged.
Config.BODIES.LIQUIDATION.SMALL_SEATED = "slump"
-- THE GROUP PHOTO only when the run FAILS (the bell that misses the quota)
Config.SPECTACLE.GROUP_PHOTO.ONLY_ON_FAIL = true

-- ═════════════════════════════════════════════════════════════════════
-- OCT6 PRICES (2026-10-06)
-- ═════════════════════════════════════════════════════════════════════
-- The owner's re-price: many cheap things, scaling up to the few that
-- matter. Snacks about 5, the starter pack 49, nothing near 400.
-- docs/MONETIZATION_SETUP.md §0 is the table she creates them from. These
-- are the fallback prices; once an id exists the shop shows the dashboard
-- price (shared/RobuxPrice), so the dashboard must match this table.
do
	local PRICES = {
		-- products: repeatable
		PROD_SNACK = 5,
		PROD_BELL = 10,
		PROD_ROUND = 15,
		PROD_RAIN = 25,
		PROD_BAND = 39,
		-- passes: one-time
		PASS_LOADOUT = 25,
		PASS_DESK_MOVES = 25,
		PASS_CHANT = 35,
		PASS_GOLD_FLEX = 49,
		PASS_WARDROBE = 79,
		PASS_FLOOR_BOSS = 99,
		-- bundles
		BUNDLE_SIGNING_BONUS = 49,
		BUNDLE_EXECUTIVE = 179,
	}
	for sku, price in pairs(PRICES) do
		local row = Config.robuxBySku(sku)
		assert(row ~= nil, ("OCT6 PRICES: %s is not in Config.ROBUX"):format(sku))
		row.price = price
	end
	-- THE EXECUTIVE PACKAGE: the five passes in one, for less than the five.
	-- The card shows to owners of at most one of them, so it must also be a
	-- saving for someone who already has the dearest one.
	local ex = Config.robuxBySku("BUNDLE_EXECUTIVE")
	local sum, dearest = 0, 0
	for _, sku in ipairs(ex.includes) do
		local p = Config.robuxBySku(sku).price
		sum += p
		dearest = math.max(dearest, p)
	end
	assert(ex.price < sum - dearest, "OCT6 PRICES: the Executive Package must cost less than any four of its five")
	ex.note = ("The five are %d bought one at a time."):format(sum)
end


-- OCT6 OWNER: the hum is her chest-thump recording (the thump and the hum
-- are one clip, SoundBank "chest-thump"). It loops under the pass emotes;
-- the floor chant plays it once through the SoundBank instead.
Config.MECHANICS.CHANT.HUM_ID = 102654799429454

-- ═════════════════════════════════════════════════════════════════════
-- OCT6 OWNER (officers / money gun)
-- ═════════════════════════════════════════════════════════════════════
-- THE MONEY GUN'S NOTES (client/Interact.client.luau, makeBill). The owner:
-- "weird black bars" on the flying bills. See ISSUES.md 2026-10-06.
Config.MONEY_GUN_NOTE = {
	-- the bill's own body colour: its 0.02-stud EDGES are all of it that
	-- shows, and in money_green those edges were dark slivers on every
	-- tumbling note. Paper, like a real note's edge.
	EDGE = Color3.fromRGB(232, 242, 234),
	-- a brightness lift on the printed faces (Decal.Color3 above 1 brightens):
	-- the ink and the downward-facing face stop reading as black. 1 = off.
	LIFT = 1.3,
	-- the bar-free art, assets/textures/bill_100_air.png. "" = the current
	-- Textures.Note (which has the solid ink title bar). After uploading it
	-- through Asset Manager (group-owned), put the IMAGE id here:
	-- "rbxassetid://<id>".
	IMAGE = "",
}

-- THE PATROL (Services/ArrestStaging.luau). The owner: "whatever you think
-- is best — the current one looks minimal". Heat's patrol is the dressed R15
-- officer (NpcFactory's SET_Officer: her police hat, vest, shirt, trousers);
-- the arrest itself keeps COP_Officer (R6), the sequence she signed off on.
Config.OFFICERS = {
	PATROL_RIG = "SET_Officer",   -- in ServerStorage.SetPieces, built by NpcFactory
	FALLBACK_RIG = "COP_Officer", -- in ServerStorage; used (with one warning) if the R15 one is not ready
	R15_ANIM_SPEED = 9,           -- walk track speed = WalkSpeed / this (SetPieces' R15 visitors use 9)
}

-- ═════════════════════════════════════════════════════════════════════
-- OCT6 VERA PRONOUN — the owner: Verity is a "he" (Lovity is the "she").
-- The ARG never gives the AI a gender; the fandom says "he". VERA's own
-- lines are first person; the two Floor Desk headlines (shared/Headlines)
-- say HE / HIS. This is the soundboard's label for his greeting.
-- ═════════════════════════════════════════════════════════════════════
Config.SOUND_BANK["verity-greeting"].where = "VERA arriving, on his ball"



-- OCT6 OWNER: the bar-free money-gun note, uploaded to the group
-- (decal 89791724285590 -> image 85610020040595)
Config.MONEY_GUN_NOTE.IMAGE = "rbxassetid://85610020040595"

-- ═════════════════════════════════════════════════════════════════════
-- OCT6 OWNER: the five new items (2026-10-06). Ids checked on the economy
-- API; docs/OUTFITS.md lists them. "Anything you deem good, people can get
-- fake injured too."
--   * the arm cast: after a BIG or DRAG liquidation, once they are back up,
--     till the bell (Services/Bodies `_injure`, NpcFactory kind ARM_CAST,
--     through Pranks' stack: restored exactly). No banner. R6: skipped.
--   * THE MONEY BELT's carrier (NPC_BeltIntern): the money shorts and the
--     Money Stacks Pile round her waist; the tie shirt stays. With the pile
--     on, StuntsFlex's mummy wrap leaves the hip stack off (it sat on it).
--   * the Wardrobe: the Money Spread jacket, the Black Polo and the Money
--     Stacks Pile as Cash cosmetics (Marketplace accessories, `asset`).
-- ═════════════════════════════════════════════════════════════════════
do
	local O = Config.OUTFITS
	local L = Config.NPC_LOOK
	O.NEW_ITEMS = {
		MONEY_SPREAD = 133629496141460, -- "Money Spread" (67 layered Jacket)
		MONEY_SHORTS = 117775991629010, -- "Money Flex Y2K Dollar Cash Black Leather Shorts" (66 layered Shorts)
		MONEY_PILE = 70444946854077,    -- "Money Stacks Pile" (47 Waist)
		ARM_CAST = 112255513946974,     -- "Arm Cast By AllStar" (65 layered Shirt)
		BLACK_POLO = 137824447866948,   -- "Black Polo Shirt" (65 layered Shirt)
	}
	O.INJURY = {
		ENABLED = true,
		ARM_CAST = O.NEW_ITEMS.ARM_CAST,
		ON = { big = true, drag = true },   -- liquidation tiers (shared/LiquidationRules)
		UP_WAIT = 10,                       -- seconds to wait for them to get up before giving up
	}
	-- THE MONEY BELT's carrier. LEGS: the colour under the shorts ("skin" =
	-- bare legs; "trousers" keeps the old trouser paint).
	O.BELT_LOOK = { ENABLED = true, SHORTS = true, PILE = true, LEGS = "skin" }
	L.ITEMS.arm_cast = { id = O.INJURY.ARM_CAST, type = "Shirt" }
	L.ITEMS.money_shorts = { id = O.NEW_ITEMS.MONEY_SHORTS, type = "Shorts" }
	L.ITEMS.money_pile = { id = O.NEW_ITEMS.MONEY_PILE, type = "Waist" }
	L.ITEMS.money_spread = { id = O.NEW_ITEMS.MONEY_SPREAD, type = "Jacket" }
	L.ITEMS.black_polo = { id = O.NEW_ITEMS.BLACK_POLO, type = "Shirt" }

	-- The Wardrobe. `asset` = a Marketplace accessory the Wardrobe fetches
	-- (Services/Wardrobe, the MARKET lane); `accessoryType` its
	-- Enum.AccessoryType name; `layered` = layered clothing (R15 only; an
	-- R6 body goes without it). The jacket and the polo are worn instead
	-- of a suit (the `outfit` slot: one at a time); the pile has a slot of
	-- its own, so it goes with a suit.
	local ITEMS = {
		{ id = "BLACK_POLO", name = "The Black Polo", cost = 3_000, kind = "outfit",
		  asset = O.NEW_ITEMS.BLACK_POLO, accessoryType = "Shirt", layered = true,
		  desc = "A plain black polo, worn instead of a suit. Casual, on a trading floor, on purpose." },
		{ id = "MONEY_PILE", name = "The Money Stacks", cost = 5_000, kind = "waist",
		  asset = O.NEW_ITEMS.MONEY_PILE, accessoryType = "Waist", layered = false,
		  desc = "Stacks of cash, worn round the waist. It is not a money belt. It is several." },
		{ id = "MONEY_SPREAD", name = "The Money Spread", cost = 7_000, kind = "outfit",
		  asset = O.NEW_ITEMS.MONEY_SPREAD, accessoryType = "Jacket", layered = true,
		  desc = "A jacket of fanned-out notes, worn instead of a suit. Every note is sewn on." },
	}
	for _, item in ipairs(ITEMS) do
		table.insert(Config.COSMETICS, item)
	end
	table.insert(Config.COSMETIC_SLOTS, { kind = "waist", label = "ROUND YOUR WAIST", order = 11, worn = true })
	-- the shop's HOW strip and card (OCT6 F5); one line each, <= 36 characters
	Config.HOW_TO_USE.SLOT.waist = { cap = "WEAR IT", text = "EQUIP. Round your waist on the floor", steps = { "It is on: EQUIPPED on its card.", "You wear it on the floor, with a suit." } }
	Config.HOW_TO_USE.ITEM.BLACK_POLO = { cap = "WEAR IT", text = "EQUIP. Worn instead of a suit", steps = { "It is on: EQUIPPED on its card. It takes the suit's slot.", "You wear it on the floor." } }
	Config.HOW_TO_USE.ITEM.MONEY_SPREAD = { cap = "WEAR IT", text = "EQUIP. Worn instead of a suit", steps = { "It is on: EQUIPPED on its card. It takes the suit's slot.", "You wear it on the floor." } }
	Config.HOW_TO_USE.ITEM.MONEY_PILE = { cap = "WEAR IT", text = "EQUIP. Round your waist on the floor", steps = { "It is on: EQUIPPED on its card.", "You wear it on the floor, with a suit." } }
end


-- OCT6 LEAD: THE BURN's inside spot cleared the glass but not the sill (a
-- 2-stud ledge from z -50 to -48, inner face 0.8 in from the glass's inner
-- face). At 1.6 the 2.4-deep clear box reached 0.4 into the sill at every x,
-- so no spot along the wall ever counted as clear (Spectacle burn test,
-- measured 2026-10-06). 2.1 keeps the box 0.1 off the sill.
Config.STUNTS.FLEX.THE_BURN.INSIDE_GAP = 2.1


-- OCT6 OWNER: her prompt pick "C" (docs/mockups/ui_directions.html), for
-- every ProximityPrompt: client/PromptStyle.client.luau draws the gold hold
-- ring. ENABLED = false gives Roblox's default prompt back.
Config.PROMPT_STYLE = {
	ENABLED = true,
	RING_OF_SCREEN = 0.07,   -- ring diameter as a share of the screen height (59 px at 841)
	MIN_RING = 44,           -- px, so a thumb can hold it on a phone
}


-- OCT6 CAREER: one reward per rank, claimed once from the CAREER tab
-- (UI/MenuCareer, Services/Retention `profile.careerClaim`). Ranks are
-- earned, never bought; these are existing Cash cosmetics (Config.COSMETICS)
-- and Cash. `item` is granted outright, never equipped; if the player already
-- owns it the claim pays its shop price in Cash instead. `cash` is paid as
-- persistent Cash. Claimed ids live in the profile (retention.career).
-- `art` picks the drawn picture on the sticker card.
Config.CAREER_REWARDS = {
	INTERN    = { item = "FERN",        art = "plant" },
	ANALYST   = { item = "SUIT_NAVY",   art = "suit" },
	ASSOCIATE = { cash = 10_000,        art = "bills" },
	VP        = { item = "THE_WATCH",   art = "watch" },
	DIRECTOR  = { item = "DESK_BULL",   art = "bull" },
	MD        = { item = "MODEL_YACHT", art = "yacht" },
	PARTNER   = { item = "SUPERCAR", cash = 250_000, art = "car" },
}

-- OCT6 SHOP B: the shop in the owner's picked look (round-1 "B" mock: navy
-- grid panel, ticker tape, LED money, tilted sticker cards, stamps). Read by
-- client/UI/ShopKit.luau; every key has the same fallback there.
Config.SHOP_B = {
	ROTATION_MIN = 0.8,      -- degrees: the smallest tilt of a sticker card
	ROTATION_MAX = 1.8,      -- degrees: the largest (odd LayoutOrder tilts left, even right)
	HOVER_SCALE = 1.035,     -- sticker pop on hover (UIScale)
	PRESS_SCALE = 0.96,      -- squash on press
	TICKER_PX_S = 70,        -- ticker tape speed, screen px per second
	SHINE_EVERY = 4.5,       -- seconds between shine sweeps on the featured card
	ROBUX_ICON = "",         -- "rbxassetid://…" from the owner; "" draws a white diamond
	FEATURED_SKU = "BUNDLE_SIGNING_BONUS",  -- the menu shop's hero card
	FEATURED_STAMP = "STARTER DEAL",
}


-- OCT6 LEAD: the Robux icon on every R$ button is Roblox's own (the white
-- hexagon shipped with every client, rbxasset://; loads in Studio, measured).
-- Replace with the owner's art when she sends one.
Config.SHOP_B.ROBUX_ICON = "rbxasset://textures/ui/common/robux@3x.png"


-- OCT6 CIDER / STATIONS (the owner, 2026-10-07)
-- A ROUND FOR THE FLOOR (Robux) pours SPARKLING CIDER, not champagne:
-- alcohol sold for Robux pushes the age rating. Champagne stays a Cash item
-- (COSMETICS CHAMPAGNE). The cider tool: Interactables "8c", gift-only.
Config.robuxBySku("PROD_ROUND").desc = "Everyone on the floor gets a bottle of sparkling cider, and the banner says who bought it."
-- The humidor and the ice bucket LEND till the bell (Services/Stations):
-- anyone may take today's one; an owner's stacks on their own; only the
-- lent one goes back at the bell.
Config.STATIONS.LENT_TIP = "Borrowed from the boss. Back at the bell."

-- OCT6 DESK SHOP (the owner, 2026-10-07): of the six switched-off clean
-- items, FINISH two and CUT four (MONETIZATION_PROPOSAL §3.1, her call).
--   COFFEE          Terrible Coffee, 4,000 Bank, one use per day bought.
--                   Poured at the next opening bell (PREP): a cup on every
--                   desk and everyone walks WALK_MULT faster till the
--                   closing bell. The proposal's "+25% move speed for one
--                   day", made floor-wide because the Bank is.
--   SECOND_MONITOR  Second Monitor, 28,000 Bank, the rest of the run. The
--                   proposal's rescope: a second physical screen on every
--                   desk, beside the first, live-charting the asset after
--                   the one the first screen shows.
-- Both live in Services/DeskPerks (installed into Shop). Off at run end.
-- CUT 2026-10-07: EXTRA_SLOT, FAST_EXEC, INDICATORS, BIG_STEPS. Taken out of
-- Config.SHOP_ITEMS (nothing saves shop inventory; it is per run), kept in
-- SHOP_ITEMS_CUT for the record, and still `false` in SHOP_ITEM_LIVE (belt
-- and braces). A stale client asking for one gets "Unknown item".
Config.DESK_PERKS = {
	COFFEE = {
		WALK_MULT = 1.25,      -- the day's walk speed, x StarterPlayer's
		SWEEP_AFTER = { 5, 15, 30 },  -- seconds after the bell: un-boost any leftover
		BANNER_DELAY = 1.5,    -- seconds into PREP before the banner (after the day banner)
	},
	SECOND_MONITOR = {
		WIDTH = 2.5, HEIGHT = 1.75, DEPTH = 0.18,  -- the panel, studs
		GAP = 0.3,             -- studs of air between the two monitors
		TOE_IN_DIST = 5,       -- it turns to face a point this far in front of the first screen
		SIDE = "left",         -- tried first; "right" holds Wardrobe's desk slot
	},
}
do
	local keep, cut = {}, {}
	local CUT = { EXTRA_SLOT = true, FAST_EXEC = true, INDICATORS = true, BIG_STEPS = true }
	for _, item in ipairs(Config.SHOP_ITEMS) do
		if CUT[item.id] then table.insert(cut, item) else table.insert(keep, item) end
	end
	Config.SHOP_ITEMS = keep
	Config.SHOP_ITEMS_CUT = cut   -- cut 2026-10-07; read by nothing but the tests
	for _, item in ipairs(keep) do
		if item.id == "COFFEE" then
			item.desc = "Everyone walks 25% faster tomorrow. Tastes like the carpet."
		elseif item.id == "SECOND_MONITOR" then
			item.desc = "A second screen on every desk, for the rest of the run."
		end
	end
end
Config.SHOP_ITEM_LIVE.EXTRA_SLOT = false   -- cut 2026-10-07
Config.SHOP_ITEM_LIVE.FAST_EXEC = false    -- cut 2026-10-07
Config.SHOP_ITEM_LIVE.INDICATORS = false   -- cut 2026-10-07
Config.SHOP_ITEM_LIVE.BIG_STEPS = false    -- cut 2026-10-07
Config.SHOP_ITEM_LIVE.COFFEE = true
Config.SHOP_ITEM_LIVE.SECOND_MONITOR = true
Config.HOW_TO_USE.ITEM.COFFEE = { cap = "TOMORROW", text = "Every desk, the next day", steps = { "Bought once for the whole floor, from the shared Bank.", "At the next opening bell a cup is on every desk.", "Everyone walks 25% faster until the closing bell." } }
Config.HOW_TO_USE.ITEM.SECOND_MONITOR = { cap = "ON THE DESK", text = "Every desk, rest of the run", steps = { "Bought once for the whole floor, from the shared Bank.", "From the next day every desk has a second screen.", "It charts the asset after the one beside it, till the run ends." } }


-- OCT6 ITEM ART (2026-10-07): the pictures on the shop / CAREER cards
-- (client/UI/ItemArt, server Services/ItemArt). First match wins:
--   ITEM_ART[id]          the owner's uploaded image, "rbxassetid://…".
--                         Fill these as the 103 images arrive; "" or
--                         missing falls through.
--   (Marketplace `asset`) the catalog thumbnail, automatically.
--   (the real model)      a ViewportFrame photo: the Wardrobe props / worn
--                         pieces and the tool templates automatically, plus
--                         ITEM_ART_MODEL[id] = { names } — the first name
--                         found in ServerStorage.PropLibrary / Props_Drinks
--                         / SetPieces.
--   (nothing)             the drawn stand-in.
-- ITEM_ART_ALIAS[id] = otherId borrows that item's picture.
-- ITEM_ART_VIEW[id] = { yaw = 32, pitch = 20, zoom = 1 } turns / zooms a
-- photo (yaw: degrees round from the model's -Z face; zoom > 1 is closer).
Config.ITEM_ART = {}
Config.ITEM_ART_MODEL = {
	-- stunts: their hero prop
	LOBSTER_LUNCH = { "LUN_Cloche" },
	JET_SET = { "JET_MeshCabin" },
	RENTAL = { "SUV_Rental", "CAR_RentedSaloon" },
	BOXES = { "BAG_MeshBag" },
	COURSE = { "CRS_MeshRingLight" },
	PARTY = { "DSC_DiscoBall", "DJ_Booth" },
	SCREENSHOT = { "DSL_Camera", "PHO_Camera" },
	THE_EDIT = { "EDT_Screen" },
	THE_PUMP = { "PMP_TickerBoard" },
	SNAP = { "SNP_StormCloud" },
	MONEY_BELT = { "BNK_NoteStack" },
	FOLLOWERS = { "SPH_Phone" },
	ENTOURAGE = { "NPC_Bodyguard" },
	-- Robux rows
	PASS_FLOOR_BOSS = { "FBD_MeshDesk" },
	PROD_SNACK = { "SNK_Can" },
	PROD_RAIN = { "BNK_NoteStack" },
	PROD_BAND = { "SOU_Sousaphone", "SHK_Shako" },
	-- the desk shop (Bank)
	COFFEE = { "TRY_CoffeeTray" },
	SECOND_MONITOR = { "FBD_MeshMonitor" },
	BRIBE = { "BNK_NoteStack" },
	INSIDER_TIP = { "SNZ_PaperSheet" },
	-- the CAREER strip's Cash rewards (MenuCareer asks for "CAREER_CASH")
	CAREER_CASH = { "BNK_NoteStack" },
}
Config.ITEM_ART_ALIAS = {
	PASS_WARDROBE = "SUIT_LAME",
	PASS_GOLD_FLEX = "MONEY_GUN",
	BUNDLE_SIGNING_BONUS = "SUIT_NAVY",
	BUNDLE_EXECUTIVE = "PASS_FLOOR_BOSS",
	PROD_ROUND = "CIDER",          -- it pours sparkling cider (ISSUES 10-07)
	BOILER_ROOM = "BRICK_PHONE",
}
Config.ITEM_ART_VIEW = {}

-- OCT6 POLISH (2026-10-07): the menu's one style (docs/UI_POLISH_2026-10-07.md).
-- Knobs only; the look itself lives in UI/Theme (slab), Menu, ShopKit.
Config.MENU_POLISH = {
	LOGO_TITLE_PX = 62,   -- the wordmark on the title screen (was 26)
	LOGO_PX = 40,         -- the wordmark on every other screen
	-- the rail's icons: id -> "rbxassetid://..." (empty: a drawn glyph on a disc)
	RAIL_ICONS = {},
	-- NEW / HOT / RARE ribbons on shop cards, ONLY where true: id -> "NEW"
	RIBBONS = {},
	-- the CAREER badge photo's light (nil keeps the defaults in MenuCareer)
	BADGE_LIGHT = nil,
}
-- calmer motion: slower tape, rarer shine, a smaller tilt
Config.SHOP_B.TICKER_PX_S = 50
Config.SHOP_B.SHINE_EVERY = 7
Config.SHOP_B.ROTATION_MIN = 0.6
Config.SHOP_B.ROTATION_MAX = 1.4


-- OCT6 ICONS (2026-10-07): art reused from the owner's other game, uploaded
-- to the group (assets/icons/from_spin/, docs/ASSET_SOURCES.md). IMAGE ids.
-- The menu / shop read Config.UI_ICONS where a slot exists; "" = drawn.
Config.UI_ICONS = Config.UI_ICONS or {}
Config.UI_ICONS.CHECK = "rbxassetid://101806551099675"       -- owned / claimed
Config.UI_ICONS.GIFT = "rbxassetid://125314868045737"        -- gifts, the starter pack
Config.UI_ICONS.TAB_PASSES = "rbxassetid://122361487948049"  -- the PASSES tab (gold star ticket)
Config.ITEM_ART = Config.ITEM_ART or {}
Config.ITEM_ART.THE_ICE = "rbxassetid://98889821795715"      -- three diamonds (THE ICE)


-- OCT6 TONE (2026-10-07): the owner found the ring prompt "too loud, the E
-- too big": smaller ring (59 -> ~42 px at 841), thin outlines, Builder Sans.
Config.PROMPT_STYLE.RING_OF_SCREEN = 0.05
Config.PROMPT_STYLE.MIN_RING = 36


-- OCT6 TONE (2026-10-07): the menu "too fun, not formal enough, too loud".
-- Calmer card motion and a tilt of at most 0.8 deg (ShopKit clamps to 0.8
-- as well); the look itself is in UI/Theme, Menu, ShopKit, MenuRetention,
-- MenuCareer.
Config.SHOP_B.ROTATION_MIN = 0.3
Config.SHOP_B.ROTATION_MAX = 0.8
Config.SHOP_B.HOVER_SCALE = 1.02
Config.SHOP_B.PRESS_SCALE = 0.98
Config.SHOP_B.SHINE_EVERY = 10


-- V8 MENU (2026-10-09): the approved mock (docs/mockups/menu_v8.html):
-- layout v7 + card B, gold made rare. The look lives in UI/Theme (V8
-- block), Menu, MenuRetention, ShopKit. IMAGE ids, uploaded to the group.
Config.MENU_V8 = {
	-- how the CURRENT page is marked in the rail and the tabs:
	--   "A" white glass   "B" sky blue   "C" quiet navy (gold only in the logo)
	ACTIVE = "A",   -- the owner's pick (2026-10-09), "torn between A and C"; C is the fallback
	-- the owner's card textures (docs/mockups/tex)
	TEX = {
		SUNBURST = "rbxassetid://104938257328761",
		HALFTONE = "rbxassetid://121847767351388",
		SPARKLE = "rbxassetid://77268909261935",
		DOTS = "rbxassetid://90788193579388",
		GLOW = "rbxassetid://95800254871615",
	},
	-- the rail icons (white, tinted in code)
	ICONS = {
		HOME = "rbxassetid://99807237724062",
		SOLO = "rbxassetid://84545051009984",
		SHOP = "rbxassetid://89469592005676",
		CAREER = "rbxassetid://113755036189041",
		LEADERBOARD = "rbxassetid://111532757291844",
		SETTINGS = "rbxassetid://103000488586320",
		PLAY = "rbxassetid://134907964645880",
	},
	-- the title screen's THIS WEEK banner (a Robux sku; opens the shop's PASSES)
	FEATURE_SKU = "BUNDLE_EXECUTIVE",
	FEATURE_EYEBROW = "THIS WEEK",
}


-- V8 PAYDAY (2026-10-09): the end-of-run paycheck (Services/Payday, the
-- menu's UI/Payday; mock docs/mockups/payout_v1.html, the owner's yes).
-- Every line is Cash; nothing here touches the Bank. The days and the
-- over-quota lines are the old formula (CASH_PER_DAY, CASH_OVERFLOW_RATE),
-- the rest is what a run earned on top.
Config.PAYDAY = {
	BOSS_CASH = 3_000,          -- team: someone beat a Margin Call
	HOT_FREE_CASH = 2_000,      -- team: Heat reached HOT_AT and nobody was arrested
	HOT_AT = 0.6,               --   of ARREST_THRESHOLD
	CLEAN_CASH = 2_000,         -- personal: your own Heat stayed under CLEAN_UNDER
	CLEAN_UNDER = 0.5,          --   of ARREST_THRESHOLD (your share of the meter)
	MVP_CASH = 1_500,           -- personal: most profit closed (parties of 2+)
	LEGAL_FEES = 2_000,         -- personal: arrested this run (taken off the subtotal)
	NO_BUST_MULT = 1.1,         -- team: nobody was liquidated
	-- one personal side job per player per run, drawn at the opening bell
	SIDE_JOBS = {
		{ id = "GREEN_3", event = "closeGreen", target = 3, cash = 1_500, text = "Close 3 trades in profit" },
		{ id = "SHORT_1", event = "closeShortGreen", target = 1, cash = 1_500, text = "Close a short in profit" },
		{ id = "BIG_1", event = "bigClose", target = 1, cash = 1_500, text = "Close a trade at +50% or better" },
		{ id = "LEVER_1", event = "highLeverGreen", target = 1, cash = 1_500, text = "Close a x50 trade in profit" },
		{ id = "BULL_1", event = "bullRub", target = 1, cash = 1_500, text = "Rub the bull for luck" },
		{ id = "BOSS_1", event = "bossWon", target = 1, cash = 1_500, text = "Beat a margin call yourself" },
	},
}

-- CARD ART (2026-10-10): the card-art audit. Blender photo models
-- (assets/blender/props/card_art.py, ServerStorage.PropLibrary.ART_*) for
-- the cards that were blank (no model) or unreadable at card size: a blank
-- phone (FOLLOWERS), a blank screen (THE_EDIT), a grey slab (SNAP), an empty
-- frame (THE_PUMP). The old name stays second, so a place without the
-- import still shows what it showed. The owner's review the same day: the
-- belt keeps BNK_NoteStack ("we had a better one before"), and PASS_LOADOUT
-- is three of the approved suit-on-hanger photos side by side (ItemArt).
for id, name in pairs({
	CONFETTI_CANNON = "ART_CONFETTI_CANNON", PA_ANNOUNCEMENT = "ART_PA_ANNOUNCEMENT",
	GLOW_UP = "ART_GLOW_UP", THE_BURN = "ART_THE_BURN", MONEY_PILE = "ART_MONEY_PILE",
	PASS_CHANT = "ART_PASS_CHANT",
	PASS_DESK_MOVES = "ART_PASS_DESK_MOVES", PROD_BELL = "ART_PROD_BELL",
	SNAP = "ART_SNAP", THE_PUMP = "ART_THE_PUMP",
	LOBSTER_LUNCH = "ART_LOBSTER_LUNCH",   -- was the closed cloche alone (a grey dome)
	THE_EDIT = "ART_THE_EDIT", FOLLOWERS = "ART_FOLLOWERS",
}) do
	local old = Config.ITEM_ART_MODEL[id]
	local list = { name }
	if typeof(old) == "table" then
		for _, n in ipairs(old) do table.insert(list, n) end
	end
	Config.ITEM_ART_MODEL[id] = list
end


-- HOTBAR ICONS (2026-10-11): flat item icons for client/Hotbar's slots and
-- THE BAG's rows, keyed by TOOL NAME (or BSStackKey). The owner: the 3D
-- champagne in the slot "doesn't look the best. It maybe should just be the
-- icon". Source PNGs: assets/icons/hotbar/ (tools/hotbar_icons.py). An item
-- missing here keeps its 3D picture. IMAGE ids (resolved from the decals).
-- Not here yet: uploaded as DECALS but the image id behind them could not
-- be resolved (LoadAsset 403: the upload key's user came back "moderated"
-- mid-batch) -- (MGN_MoneyGun 72549907391987: do NOT use, see below), CHQ_Cheque 77432562433764,
-- BRK_BrickPhone 138489456992337, SNK_A1 100179780222631. Not uploaded at
-- all: SNK_A2..SNK_B3 and BAG (the bag key's sack; without it the key
-- shows the word BAG). Add each IMAGE id here once it resolves and loads.
Config.HOTBAR_ICONS = Config.HOTBAR_ICONS or {}
for k, v in pairs({
	BBH_Basketball = "rbxassetid://106350483737080",
	CDR_Cider = "rbxassetid://98483741639655",
	-- NEVER AGAIN (2026-10-11): the cigar icon (96502512520082) got the
	-- owner's account a Roblox moderation warning: "Roblox does not permit
	-- illegal or regulated content in any form. This can include alcohol,
	-- drugs, tobacco products". The champagne icon (120188662095063) is the
	-- same category and was pulled before it drew a second strike. Do not
	-- upload images of tobacco, alcohol or weapons; those items keep their
	-- 3D pictures. MGN_MoneyGun (a gun shape) is held back for the same reason.
}) do
	Config.HOTBAR_ICONS[k] = v
end


-- DESK: PC OR FLIP BY WHERE YOU LOOK (2026-10-11). The owner: "you have to
-- look to the ceiling to interact with your PC because flip the desk takes
-- over". Camera pitch in degrees (0 = level, -90 = straight down): at or
-- above this, "Your PC" is the E prompt at a desk; below it (looking down
-- at the desk top), FLIP THE DESK is. Her estimate, so a knob.
-- InteractDefs.deskPromptFor reads it; TradingTerminal.client applies it.
Config.DESK_LOOK_DOWN_DEG = -25


-- THE BELL (2026-10-11): the plaque says what the bell is for, one line,
-- deadpan; SOON_TEXT is the toast when RING THE BELL is pressed while
-- PROD_BELL is not on sale (the prompt now always shows; it used to be
-- missing, and the owner: "nothing happens, there's no option to ring it").
if typeof(Config.MONEY_MOMENTS) == "table" and typeof(Config.MONEY_MOMENTS.BELL) == "table" then
	Config.MONEY_MOMENTS.BELL.PLAQUE = "RING IT. THE FLOOR HEARS. NOTHING HAPPENS."
	Config.MONEY_MOMENTS.BELL.SOON_TEXT = "The bell is not for sale yet. Nothing would have happened anyway."
end


-- THE VENDING MACHINE'S MENU (2026-10-11). The owner: "vending machines
-- doesn't have a menu to buy things yet". One prompt (BROWSE) opens the
-- machine's panel (client/UI/VendingPanel). The FREE row: each drops its
-- own Blender model out of the flap (Interactables:_vend, `act` = the id;
-- the free-snack cooldown is unchanged, InteractDefs.COOLDOWN.VENDING).
-- `model` is a ServerStorage.PropLibrary name (a coloured block if it is
-- missing); `art` is the ITEM_ART_MODEL key the panel's picture uses.
-- CAN first: the expired energy drink (THE CRAWL) can only come out of it.
-- `size` is the physics part the model is welded over (the model's own
-- footprint: SNK_Can as Bodies sizes it, the bag and bar per assets/ASSETS.md).
Config.VENDING_FREE = {
	{ id = "CAN",   name = "A Can",           line = "Cold. Probably.",     model = "SNK_Can",      art = "VEND_CAN",
	  colour = "teal",   size = Vector3.new(0.5, 0.95, 0.5) },
	{ id = "CHIPS", name = "A Bag Of Crisps", line = "Mostly air.",         model = "SNK_ChipsBag", art = "VEND_CHIPS",
	  colour = "red",    size = Vector3.new(0.7, 0.9, 0.18) },
	{ id = "BAR",   name = "A Chocolate Bar", line = "Already open. Fine.", model = "SNK_Bar",      art = "VEND_BAR",
	  colour = "orange", size = Vector3.new(0.44, 0.95, 0.14) },
}
Config.VENDING_WALK_AWAY = 14   -- studs from the machine before its panel closes itself
Config.ITEM_ART_MODEL = Config.ITEM_ART_MODEL or {}
Config.ITEM_ART_MODEL.VEND_CAN = { "SNK_Can" }
Config.ITEM_ART_MODEL.VEND_CHIPS = { "SNK_ChipsBag" }
Config.ITEM_ART_MODEL.VEND_BAR = { "SNK_Bar" }


-- THE RESKIN (2026-10-11, docs/RESKIN_2026-10-11.md). The cigar icon drew
-- the owner's account a moderation warning ("...alcohol, drugs, tobacco
-- products..."). Her call: same jokes, safe props. The cigar is a gold-foil
-- CHOCOLATE cigar, the champagne is sparkling cider, the humidor holds
-- chocolates. Only what a player READS changes here: ids (CIGAR, CHAMPAGNE,
-- OWN_HUMIDOR...) are save keys and stay. The look is shared/SafeProps.
for _, row in ipairs(Config.COSMETICS or {}) do
	if row.id == "CIGAR" then
		row.name = "Chocolate Cigar"
		row.desc = "Gold foil, a band, the full ceremony. It is chocolate."
	elseif row.id == "CHAMPAGNE" then
		row.name = "Celebration Cider"
		row.desc = "Sparkling cider. Pops like it cost more than it did."
	elseif row.id == "OWN_HUMIDOR" then
		row.name = "The Chocolate Humidor"
		row.desc = "The boss has one on his desk. Now the shelf behind you has one too. It is chocolate."
	elseif row.id == "OWN_ICE_BUCKET" then
		row.desc = "Ice, a bottle of cider, and condensation that never runs."
	end
end
-- the Wardrobe pass's velvet suit: a smoking jacket is a garment, but the
-- word is the one thing on the card that says tobacco. The fireplace joke stays.
for _, row in ipairs(Config.PASS_COSMETICS or {}) do
	if row.id == "SUIT_VELVET" then row.name = "The Velvet Jacket" end
end

-- LOBBY SURVIVES A RUN (2026-10-12, Party.luau "THE WAY BACK"). The owner:
-- the lobby should come back from the game with the same people in it.
-- The GAME server writes the party's return descriptor under a random id
-- before the trip home; the MENU servers rebuild the lobby from it.
Config.PARTY.RETURN_MAP   = "BrokeStreetReturn_v1" -- MemoryStore: return descriptors, keyed by return id
Config.PARTY.RETURN_TTL   = 600  -- seconds a descriptor lives (teleports + the handoff retries fit easily)
Config.PARTY.RETURN_GRACE = 30   -- seconds after the lobby re-forms that slow members' slots are held and the host is restored
Config.PARTY.RETURN_STALE = 300  -- seconds after the run ended that a descriptor is still honoured


-- HOTBAR: 3D PICTURES ONLY (2026-10-14). The owner, of the basketball's flat
-- icon in the hotbar: "a freaking weird looking basketball, not the actual
-- 3D image style that we've been using". Every hotbar key and BAG row now
-- uses the item's 3D picture (Hotbar's ViewportFrame path), so all of them
-- match. The uploaded flat icons (BBH_Basketball 106350483737080, CDR_Cider
-- 98483741639655) are kept here for the record only.
Config.HOTBAR_ICONS = {}

-- PLACEHOLDERS (2026-10-14): THE SLICKBACK is a real catalogue hair, not
-- three blocks (Services/Wardrobe, the MARKET lane). This is the ONE id to
-- swap for her own hair: any Marketplace Hair accessory id. 0 = the item is
-- worn as nothing (and the Wardrobe warns), never a placeholder. Default:
-- NpcFactory's long_slickback, the hair the cast already wears.
Config.SLICKBACK_HAIR_ID = 88628972815271
for _, row in ipairs(Config.COSMETICS or {}) do
	if row.id == "SLICKBACK" and Config.SLICKBACK_HAIR_ID > 0 then
		row.asset = Config.SLICKBACK_HAIR_ID
		row.accessoryType = "Hair"
		row.layered = false
	end
end

-- TELEPORT SPEED (2026-10-14): Party prints one "[Party:timing]" line per
-- stage of START -> the floor (MENU and GAME servers), for the live
-- two-account test in docs/TELEPORT_SPEED_2026-10-14.md. false = silent.
Config.PARTY.TIMING_LOG = true

-- HOOP v2 (2026-10-14) — BASKETBALL REDESIGN (docs/BASKETBALL_REDESIGN_2026-10-14.md):
-- a timed release, a server roll, a scripted arc. The old power/aim keys
-- (SHOT_MIN/MAX_POWER, CHARGE_TIME, ARC_LIFT, PREVIEW_*, BALL_LIFETIME) go
-- unused; LUCK_*, TIERS, STREAK_RESET, SHOT_COOLDOWN and CINE_* (the slow
-- replay's own timing) are unchanged and still read from Config.INTERACT.HOOP.
Config.INTERACT.HOOP.SHOT = {
	-- the meter
	METER_TIME      = 0.85,  -- s, empty -> full (fills once; no ping-pong)
	OVERHOLD        = 0.25,  -- s held at full before it auto-releases as a late brick
	TAP_TIME        = 0.12,  -- s, a release quicker than this is no shot
	GREEN_AT        = 0.80,  -- the green band's centre, as a fraction of the meter (0.68 s)
	GREEN_HALF_NEAR = 0.075, -- s, half-width of green at NEAR_DIST (a 150 ms window)
	GREEN_HALF_FAR  = 0.030, -- s, half-width of green at FAR_DIST (60 ms, ~4 frames)
	GOOD_MULT       = 2.5,   -- the white "good" band = green half-width x this
	NEAR_DIST       = 8,     -- studs (= LUCK_MIN_DIST): the window starts shrinking here
	FAR_DIST        = 40,    -- studs: the window stops shrinking here
	MAX_RANGE       = 48,    -- studs, feet -> rim horizontally; past this, no shot

	-- the roll (server)
	PERFECT_MAKE    = 1.00,  -- green always goes in (swish)
	GOOD_MAKE_NEAR  = 0.70,  -- good release at NEAR_DIST (rim-in, else rim-out)
	GOOD_MAKE_FAR   = 0.20,  -- good release at FAR_DIST
	BAD_MAKE        = 0.04,  -- outside good: the lucky rattle
	AIRBALL_ERR     = 0.30,  -- s off the green centre (or overheld) -> airball
	HOLD_SLACK      = 0.20,  -- s, client hold vs server-timed remotes before the server's own wins

	-- the flight (every client, scripted)
	WINDUP          = 0.18,  -- s, release -> ball leaves the hand (the hop; hides the round-trip)
	FLIGHT_BASE     = 0.55,  -- s
	FLIGHT_PER_STUD = 0.022, -- s per horizontal stud (20 studs = 0.99 s)
	FLIGHT_MAX      = 1.40,  -- s
	APEX_BASE       = 3.0,   -- studs above the higher of hand and rim
	APEX_PER_STUD   = 0.18,
	APEX_MAX        = 9.0,   -- studs; also clamped by a ceiling raycast
	CEILING_CLEAR   = 1.2,   -- studs kept under whatever the apex raycast hits
	MIN_ENTRY       = 45,    -- HOOP v2 (2026-10-15): degrees; the shot comes down into the rim at least this steep
	                         -- (under the 12-stud ceiling a 35-stud parabola came in at 21° and through the ring)
	HOP_SPEED       = 24,    -- HOOP v2 (2026-10-15): studs/s up on release (JumpHeight is 0 in the office, so
	                         -- Humanoid Jumping did nothing); 24 = a 1.5-stud hop, top at 0.12 s
	BLEND_T         = 0.15,  -- HOOP v2 (2026-10-15): s, the shooter's ball eases from the real hand onto the arc
	SWISH_DROP_T    = 0.22,  -- s, through the net
	RIM_POP         = 0.6,   -- studs, a rim-in's hop on the lip
	RIM_POP_T       = 0.28,  -- s
	RIM_OUT_KICK    = 3.0,   -- studs, a rim-out bounces this far away
	RIM_OUT_T       = 0.45,  -- s
	AIRBALL_SHORT   = 2.5,   -- studs short (early) / long (late) of the rim
	BOUNCES         = 2,     -- floor bounces after a miss
	BOUNCE_T        = 0.30,  -- s for the first bounce; each next one x0.6

	-- the return
	RETURN_TIME     = 0.60,  -- s, the pass back to the shooter's hands
	RETURN_APEX     = 2.5,   -- studs
	RETURN_MAX_DIST = 60,    -- studs; further than this and the ball is not returned

	-- the camera
	REPLAY_MIN_DIST = 28,    -- studs: slow replay only for DEEP THREE and HALF-COURT
	REPLAY_COOLDOWN = 20,    -- s between replays for one player
	PERFECT_FOV     = 4,     -- degrees of FOV punch on a PERFECT release
}

-- HOOP v2 (2026-10-14): the shot's sounds, played by HoopShot.client through
-- UI/Sfx. No verified clank / bounce / release clip is in the bank yet, so
-- these are silent slots with their trims ready: ask her for each one (the
-- sound-feedback loop), try candidates on the dev soundboard first.
-- HOOP_SWISH (Config.luau) is still id 0 as well.
Config.UI_SOUNDS.HOOP_CLANK   = Config.UI_SOUNDS.HOOP_CLANK   or { id = 0, volume = 0.55, from = "TODO(audio): ball on the rim (RIM_IN / RIM_OUT) — ask her" }
Config.UI_SOUNDS.HOOP_BOUNCE  = Config.UI_SOUNDS.HOOP_BOUNCE  or { id = 0, volume = 0.40, from = "TODO(audio): ball on the floor, each bounce — ask her" }
Config.UI_SOUNDS.HOOP_PERFECT = Config.UI_SOUNDS.HOOP_PERFECT or { id = 0, volume = 0.50, from = "TODO(audio): the PERFECT release tick — ask her" }
Config.UI_SOUNDS.HOOP_BOARD   = Config.UI_SOUNDS.HOOP_BOARD   or { id = 0, volume = 0.50, from = "TODO(audio): a long airball off the backboard — ask her" }

-- ═════════════════════════════════════════════════════════════════════
-- MOBILE HUD v2 (2026-10-14): the approved phone HUD (docs/mockups/
-- mobile_hud/sheet.png + notify.png). Read by client/UI/HudZones (the zone
-- rects), HudQueue (one pop-up at a time), HUDPanel (the strip), Phone (the
-- put-away scale), Alerts (title card, phone push) and TerminalLayout.
-- Compact screens only (Screen.isCompact: under 600 real px tall). Every
-- number is REAL screen px unless it says otherwise.
-- ═════════════════════════════════════════════════════════════════════
Config.MOBILE_HUD = {
	-- Roblox's own top-left buttons (menu, chat, mic) on an EMULATED phone;
	-- a real device reads GuiService.TopbarInset instead
	ROBLOX_BUTTONS = { W = 230, H = 44 },
	STRIP = { W = 360, W_NARROW = 188, H = 36, Y = 4, CLEAR = 8 }, -- CLEAR: px kept off Roblox's buttons
	TOAST = { W = 360, H = 24, GAP = 6 },          -- one line, GAP under the strip
	CENTRE = { W = 400, H = 160, Y = 78 },        -- the centre slot: one item at a time
	STATUS = { W = 96, H = 28, Y = 8, EDGE = 4 }, -- the heat chip, top-right
	PHONE_PEEK_SCALE = 0.55,   -- the put-away handset (was 0.8): 320 -> 176 wide
	TAP_MIN = 44,              -- real px: the smallest tap anywhere on a phone
	TERMINAL_GAP = 4,          -- px between Roblox's buttons and the terminal panel
	QUEUE = {
		STALE = 20,      -- s waiting in the queue before it drops to the phone
		DAY = 3,         -- the DAY title card
		CALL = 8,        -- a call until tapped, at most this, then a missed call
		EVENT = 4,       -- a market event push
		FIRM = 4,        -- other THE FIRM pushes (settlement, debrief, shop)
		QUOTA = 3,       -- the quota warning, one line in the toast lane
		CUTIN_MAX = 14,  -- an arrest / liquidation cut-in never holds longer
	},
	PUSH = { W = 380, TILE = 34 },                -- the light-glass phone push
	TITLE = { DAY_PX = 44, FADE = 0.45 },        -- the DAY title card
}

-- ═════════════════════════════════════════════════════════════════════
-- ONE HUD (2026-10-14): the owner, after the phone verify: "for desktop I
-- want you to use the same conventions as mobile ... I like the mobile
-- version WAY better". The phone HUD above runs on desktop and iPad too,
-- every number times one factor (client/UI/HudZones.scale).
-- ═════════════════════════════════════════════════════════════════════
Config.MOBILE_HUD.DESKTOP = true               -- false = the old desktop HUD (the rollback switch)
Config.MOBILE_HUD.DESKTOP_HOTBAR_LEFT = true   -- the hotbar docks bottom-left on desktop too; false = centred
-- the factor: screen height / REF_H, clamped (1393x841 -> 1.6, 1024x768 -> 1.46)
Config.MOBILE_HUD.DESKTOP_SCALE = { REF_H = 525, MIN = 1, MAX = 1.8 }
-- Roblox's top-left buttons on an EMULATED desktop screen (a real one reads
-- GuiService.TopbarInset): menu, chat and the mic, 58 tall
Config.MOBILE_HUD.DESKTOP_BUTTONS = { W = 208, H = 58 } -- measured: Studio TopbarInset.Min.X 208, inset 58

-- ONE HUD (2026-10-15): the loose ends (HANDOFF §14). While the desk
-- terminal is open the top strip, the hotbar and the put-away phone step
-- aside (false = they stay, dimmed under its scrim, as before), and a
-- cut-in (arrest, liquidation) is a slim line across the terminal's header:
-- H of the header's height, its text capped at MAX_PX logical px.
Config.MOBILE_HUD.TERMINAL_ASIDE = true
Config.MOBILE_HUD.CUTIN_LINE = { H = 0.62, MAX_PX = 22 }

-- ═════════════════════════════════════════════════════════════════════
-- MEME TRADES (2026-10-15): DIAMOND HANDS and BUY THE DIP. Two Fortune
-- rows (quiet: Services/MemeTrades draws the named beats and owns the
-- effect). docs/EVENTS_2026-10-15.md. `weight` is the row's share of its
-- Fortune pool (default 1); the director's VARIETY still rests a row the day
-- after it fired and never fires it twice in a day.
-- ═════════════════════════════════════════════════════════════════════
table.insert(Config.FORTUNE_EVENTS, {
	id = "DIAMOND_HANDS", good = true, kind = "diamondHands", quiet = true, weight = 1.5,
	label = "DIAMOND HANDS",
	telegraph = "THE GROUP CHAT IS TYPING",
	headline = "NOBODY SELLS",
	blurb = "Hold every position and the firm gets paid.",
})
Config.EVENT_TIERS.DIAMOND_HANDS = 0
table.insert(Config.FORTUNE_EVENTS, {
	-- two-sided (a dip, then a bounce or a slide): the curse pool, tier 1,
	-- like TEXT FROM A. Its telegraph is a MARKETS push.
	id = "BUY_THE_DIP", good = false, kind = "buyTheDip", quiet = true, weight = 1.5,
	tint = "warn", source = "THE MARKET",
	label = "THE DIP",
	telegraph = "SOMETHING ON THE BOARD IS GOING RED",
	headline = "BUY THE DIP",
	blurb = "One ticker is down. Somebody has to buy it.",
})
Config.EVENT_TIERS.BUY_THE_DIP = 1
-- how long each holds the floor after its telegraph (EventDirector)
Config.EVENT_DIRECTOR.SECONDS.DIAMOND_HANDS = 34
Config.EVENT_DIRECTOR.SECONDS.BUY_THE_DIP = 26
Config.MEME_TRADES = {
	DIAMOND_HANDS = {
		SECONDS = 30,        -- the hold window
		MIN_SECONDS = 8,     -- shorter than this (late in the day): called off
		MIN_LEFT = 8,        -- the window ends at least this long before the bell
		BONUS = 0.05,        -- of today's quota, booked once if nobody sells (CLIENT_TIP is 0.08)
		-- the hands, till the bell
		DIAMOND = { COLOUR = Color3.fromRGB(190, 236, 255), MATERIAL = "Glass",
			TRANSPARENCY = 0.3, REFLECTANCE = 0.45, SPARKLES = true },
		PAPER = { COLOUR = Color3.fromRGB(246, 244, 236), MATERIAL = "SmoothPlastic",
			TRANSPARENCY = 0, REFLECTANCE = 0,
			SHEET = "SNZ_PaperSheet", SHEET_SCALE = 1.5, SHEET_TILT = 20 },
	},
	BUY_THE_DIP = {
		DIP = 0.06,          -- the drop on one ticker (newsSensitivity divided out)
		WINDOW = 15,         -- seconds in which a new LONG on it makes you a buyer
		RESOLVE = 5,         -- seconds after the window before it bounces or slides
		MIN_LEFT = 6,        -- the resolve lands at least this long before the bell
		BASE_CHANCE = 0.45,  -- the bounce with no buyers
		PER_BUYER = 0.15,    -- + each player who bought (solo: 0.60 at best)
		LUCK = 0.15,         -- + while Fortune is lucky (the bull, a made shot)
		MAX_CHANCE = 0.85,
		BOUNCE = 0.06,       -- up, if it bounces
		SLIDE = 0.04,        -- further down, if it does not
		-- the delivery to the first buyer's desk
		CLOCHE = "LUN_Cloche", BAG = "SNK_ChipsBag",
		BAG_HEIGHT = 0.9,    -- studs: the crisps at desk size
		WALK_SPEED = 12, LIFT_DELAY = 1.2, LIFT = 1.6, LID_HOLD = 1.4,
	},
}

-- HOOP v3 (2026-10-15): the make's feel (docs/HANDOFF_2026-10-10.md §16).
-- The owner: "the text for scoring should be nicer", "more screen shake and
-- some VFX to the net". Read by HoopShot.client and UI/ShotFX.
Config.INTERACT.HOOP.SHOT.SHAKE = {
	TIME      = 0.22,  -- s at NEAR_DIST; grows with distance up to MAX_TIME
	MAX_TIME  = 0.32,  -- s, never longer (the owner: tasteful, under ~0.35)
	AMP       = 0.09,  -- studs of camera jolt at NEAR_DIST (8)
	ROT       = 0.6,   -- degrees of camera jolt at NEAR_DIST
	FAR_MULT  = 2.0,   -- x at FAR_DIST (40) and past it
	PERFECT   = 1.35,  -- x on a PERFECT release
}
Config.INTERACT.HOOP.SHOT.NET = {
	STRETCH   = 0.38,  -- the net's height grows by this fraction on a make, then springs back
	SQUEEZE   = 0.12,  -- and narrows by this fraction
	TIME      = 0.42,  -- s, the ripple
	SPARKS    = 22,    -- particles off the rim on a make (PERFECT / deep: x1.6, gold)
	PUFF      = 10,    -- a soft white puff down through the net
	GLOW_TIME = 0.6,   -- s, the gold glow round the rim (PERFECT or a deep three)
	GLOW_TIER = 4,     -- the tier from which a make glows (4 = DEEP THREE)
}
-- the shooter's make callout: a boxless title card under HudQueue's centre
-- slot (title in Luckiest Guy, a thin rule, a mono line, one luck chip),
-- drawn in phone px and grown by HudZones' k on bigger screens
Config.INTERACT.HOOP.CALLOUT = {
	HOLD      = 1.9,   -- s on screen before it fades
	FADE      = 0.35,
	POP       = 1.22,  -- the title's scale-pop start (to 1, Back out over 0.24 s)
	TITLE_PX  = 34,    -- phone px; x k on desktop (54 at 1393x841)
	SUB_PX    = 12,
	CHIP_PX   = 22,    -- the chip's height
	GAP       = 8,     -- under the centre slot
}

-- ═════════════════════════════════════════════════════════════════════
-- OFFICE GAMES (2026-10-15): THE JELLY, THE SHAKE, THE CORNER, THE
-- BRIEFCASE (Services/OfficeGames; docs/OFFICE_GAMES_2026-10-15.md). The
-- rows are quiet: the service draws the named beats. THE CARPET was cut
-- (JumpHeight 0: nobody can get on a desk). No gold anywhere in the four.
-- ═════════════════════════════════════════════════════════════════════
-- THE JELLY's solo row: an intern comes up in the lift and does it to you
table.insert(Config.COLOUR_EVENTS, { id = "PRANK_JELLY", label = "THE JELLY", quiet = true,
	kind = "cosmetic", once = true,
	telegraph = "AN INTERN IS COMING UP IN THE LIFT WITH A BOWL",
	headline = "SOMEBODY'S PHONE IS IN JELLY", blurb = "It is lime." })
Config.EVENT_TIERS.PRANK_JELLY = 0
Config.EVENT_DIRECTOR.SECONDS.PRANK_JELLY = 30
Config.EVENT_DIRECTOR.WILD.PRANK_JELLY = 1
table.insert(Config.FORTUNE_EVENTS, {
	id = "THE_CORNER", good = true, kind = "corner", quiet = true, weight = 1,
	label = "THE CORNER",
	telegraph = "THE TV HAS GONE TO THE SCREENSAVER",
	headline = "IT IS GOING TO HIT THE CORNER",
	blurb = "Everybody is watching the TV.",
})
Config.EVENT_TIERS.THE_CORNER = 0
Config.EVENT_DIRECTOR.SECONDS.THE_CORNER = 28
table.insert(Config.FORTUNE_EVENTS, {
	-- two-sided (paid, or Heat with a name on it): the curse pool, tier 1
	id = "THE_BRIEFCASE", good = false, kind = "briefcase", tint = "warn", quiet = true, weight = 1,
	label = "THE BRIEFCASE",
	telegraph = "THERE IS A BRIEFCASE ON A DESK. NOBODY KNOWS WHOSE IT IS",
	headline = "THE LIFT IS COMING FOR THE BRIEFCASE",
	blurb = "Somebody has to be holding it at the doors.",
})
Config.EVENT_TIERS.THE_BRIEFCASE = 1
Config.EVENT_DIRECTOR.SECONDS.THE_BRIEFCASE = 36
Config.OFFICE_GAMES = {
	JELLY = {
		PER_DAY = 1,          -- jellies per player per trading day
		TAKE_HOLD = 0.4,      -- TAKE A JELLY (F) at the vending machine
		SET_HOLD = 0.8,       -- PUT THE PHONE IN IT (F) at a desk phone
		DIG_HOLD = 1.8,       -- DIG IT OUT (E) on a ringing jellied phone
		HELD_SECONDS = 60,    -- unused this long: put down somewhere
		MAX_JELLIED = 2,      -- phones in jelly at once
		RING_BIAS = 4,        -- a jellied idle phone's weight in DeskCalls' pick (others 1)
		FORCE_RING = { 15, 25 }, -- the prank row: that phone rings this many s after the intern
		COLOUR = Color3.fromRGB(130, 205, 70),
		TRANSPARENCY = 0.35,  -- Glass; the phone must read through it
		REFLECTANCE = 0.05,
		PAD = Vector3.new(0.3, 0.8, 0.3), -- the block round the phone's box (no cords). OFFICE GAMES (2026-10-15): was (0.5, 0.4, 0.5), a slab into the keyboard
		HELD_SIZE = Vector3.new(1.1, 0.8, 1.1),
		WOBBLE = { 1.06, 0.92, 0.09, 0.14 }, -- size x (XZ, Y), out s, back s (client)
		CUBES = 6, CUBE = 0.3, -- what is left on the desk after DIG IT OUT
		VICTIM_RADIUS = 8,    -- nobody seated: the nearest player this close is [B]
		WALK_SPEED = 12,      -- the prank intern
	},
	SHAKE = {
		STUCK_CHANCE = 0.15,  -- of free vends
		STUCK_RISE = 1.6,     -- studs above the flap, at the coil
		STUCK_INSET = 0.35,   -- studs behind the front, inside the glass
		SHAKE_COOLDOWN = 0.45,
		ROCK_DEG = 3, ROCK_TIME = 0.08,
		DROP_CHANCE = 0.22, DROP_LUCKY = 0.35, -- per shake
		TIP_AFTER = 3,        -- the tip is possible from this shake on
		TIP_CHANCE = 0.10, TIP_LUCKY = 0.04,
		TIP_DEG = 82, TIP_TIME = 0.45,
		UNDER_RADIUS = 6,     -- studs in front of the edge: under it
		RAGDOLL_SECONDS = 3.5,
		LIFT_SOLO = 4,        -- one player, held
		LIFT_PAIR = 1.0,      -- two players, each held this long
		PAIR_WINDOW = 1.5,    -- ... within this many s of each other
		LIFT_TIME = 0.6,
		STILL_STUCK = 0.5,    -- stood up: chance the snack is still in there
		DOWN_MAX = 20,        -- nobody lifts it: it stands itself up. OFFICE GAMES (2026-10-15): was 45; down means no BROWSE, the Robux snack shop
		STUCK_TIMEOUT = 90,   -- never dropped: IT LIVES THERE NOW
	},
	CORNER = {
		CHANCE = 0.35,
		SECONDS = 24,
		HIT_AT = { 13, 19 },
		LW = 0.26, LH = 0.12, -- the wordmark's box, in screen fractions
		SPEED = { 0.17, 0.12 }, -- screen fractions per second
		NEAR_MISS = 0.025,
		LUCK = 45,            -- s of the bull's luck on a hit
		MIN_LEFT = 6,
		TV_WAIT = 12,         -- the TV is busy (THROWBACK, a broadcast): the land waits this long at most
		TEXT = "STONK STREET",
		COLOURS = { Color3.fromRGB(245, 245, 242), Color3.fromRGB(90, 200, 250), Color3.fromRGB(255, 95, 120),
			Color3.fromRGB(120, 220, 120), Color3.fromRGB(180, 140, 255) },
	},
	BRIEFCASE = {
		MODEL = "BRF_Briefcase", FALLBACK = "BAG_MeshBag",
		LENGTH = 1.7,         -- studs, the case's longest side
		LIFT_AT = { 16, 28 }, -- s after the land; nobody is told
		FAST_LIFT = 8,        -- the dev panel's fast lift
		HEAT_PER_SEC = 0.7,   -- while held, in the holder's name (28 s is about 20)
		PAY = 0.06,           -- of quota, held at the doors (WIRE 0.07, CLIENT_TIP 0.08)
		WALK_MULT = 0.8,
		LIFT_RADIUS = 12,     -- studs from the lift doors
		SEC_HEAT = 18,        -- found: on the last holder (= SEC_AUDIT)
		UNTOUCHED_HEAT = 10,  -- found, never touched: the firm's
		TAKE_RADIUS = 6,
		PICK_HOLD = 0.3, PUT_HOLD = 0.2, TAKE_HOLD = 0.6,
		LINE_GAP = 3,         -- the put-down / taken lines, at most one per this many s
		MIN_LEFT = 35,        -- s of the day it needs
		WALK_SPEED = 11,
		COURIER_RIG = "NPC_Courier", SEC_RIG = "SEC_Agent",
	},
	-- silent slots (id 0) until she picks a clip; trim = { start, stop } s
	SOUNDS = {
		JELLY_TAKE = { id = 0, volume = 0.7, trim = nil },
		JELLY_SET = { id = 0, volume = 0.8, trim = nil },
		JELLY_DIG = { id = 0, volume = 0.8, trim = nil },
		SHAKE = { id = 0, volume = 0.8, trim = nil },
		TIP = { id = 0, volume = 1.0, trim = nil },
	},
}

-- ═════════════════════════════════════════════════════════════════════
-- PUTT (2026-10-15): THE PUTTING GREEN takes putts (docs/PUTT_2026-10-15.md).
-- The owner: "golf works in a similar way" to the basketball. The green
-- stays at its owner's desk when they stand up (Wardrobe), anyone can PUTT
-- on it: the hoop's meter, a server roll (IN / LIP OUT / SHORT / LONG), a
-- scripted roll every client draws (InteractDefs.puttPath). Services/Putt,
-- client/PuttShot. The meter's timing is HOOP.SHOT's (METER_TIME, OVERHOLD,
-- TAP_TIME, GREEN_AT, GOOD_MULT, HOLD_SLACK) unless a key of the same name
-- is set here.
-- ═════════════════════════════════════════════════════════════════════
Config.INTERACT.PUTT = {
	ENABLED         = true,  -- false: the green is a cosmetic again (gone when you stand, no PUTT)
	-- the tees: fractions of the green's own ball spot -> cup distance (about
	-- 2.3 studs on the 3.2-stud felt). Each make in a row moves the ball one
	-- tee further back; a miss brings it to the first.
	TEES            = { 0.45, 0.72, 1.0 },
	FT_PER_STUD     = 0.886, -- the callout's feet (1 stud = 0.27 m)
	-- the green band: wide from the nearest tee, tight from the back
	-- (2026-10-16): measured on the mesh green, whose ball spot is 1.07 studs
	-- from the cup (tees 0.48 / 0.77 / 1.07). At 1.0 / 2.3 (the Parts green's)
	-- every tee was inside NEAR_DIST, so the window never tightened.
	NEAR_DIST       = 0.5,   -- studs, tee -> cup: GREEN_HALF_NEAR at and inside this
	FAR_DIST        = 1.05,  -- studs: GREEN_HALF_FAR at and past this
	GREEN_HALF_NEAR = 0.10,  -- s, half-width of the green (a 200 ms window)
	GREEN_HALF_FAR  = 0.04,  -- s (80 ms)
	GOOD_MAKE_NEAR  = 0.60,  -- a GOOD release drops this often from NEAR_DIST, else it lips out
	GOOD_MAKE_FAR   = 0.25,
	-- the roll (InteractDefs.puttPath)
	ROLL_BASE       = 0.55,  -- s, + ROLL_PER_STUD per stud of roll
	ROLL_PER_STUD   = 0.30,
	BREAK           = 0.05,  -- studs, the most the line bows to one side
	MAKE_EASE       = 0.6,   -- < 1: still moving over the cup (1 = stops dead)
	LONG_EASE       = 0.55,
	LIP_T           = 0.5,   -- s round the cup's edge on a lip-out
	LIP_EXIT        = 0.14,  -- studs it rolls off the edge after
	FALL_G          = 60,    -- studs/s², off the end of the felt (scripted, slow so it reads)
	OFF_SPEED       = 0.8,   -- studs/s across the floor as it drops
	OFF_ROLL        = 0.15,  -- studs it rolls on the floor
	-- the server
	WINDUP          = 0.15,  -- s from the release to the strike (the backswing)
	RETURN_MIN      = 2.0,   -- s from the strike: the ball is back on the tee no sooner
	RETURN_PAUSE    = 0.5,   -- s it rests where it stopped first
	COOLDOWN        = 1.0,   -- s between one player's putts (the ball's return is the real limit)
	ADDRESS_TIME    = 12,    -- s over the ball without charging before the green lets you go
	-- the reward: a per-day desk streak (the floating "3 IN A ROW"), and a
	-- very small luck nudge through the hoop's Fortune.addLuck path
	LUCK = {
		ENABLED   = true,   -- the switch
		SECONDS   = 5,      -- a quarter of a short hoop make (HOOP.LUCK_BASE 20)
		DECAY     = 0.5,    -- x for every lucky putt by the same player inside WINDOW
		WINDOW    = 90,     -- s
		MIN_GRANT = 2,      -- s; under this after the decay, nothing
	},
	STREAK_MIN      = 2,     -- the floating count shows from this many in a row
	-- the make's feel (client)
	SPARKS          = 16,    -- the gold puff out of the cup, for everyone nearby
	SEE_DIST        = 80,    -- studs: past this a client does not draw someone's putt
	SHAKE           = { AMP = 0.03, ROT = 0.25, TIME = 0.16 }, -- the putter's camera on a make (a third of a short hoop make)
}
-- silent slots until she picks a clip (the sound-feedback loop)
Config.UI_SOUNDS.PUTT_TAP = Config.UI_SOUNDS.PUTT_TAP or { id = 0, volume = 0.5, from = "TODO(audio): a putter on a golf ball — ask her" }
Config.UI_SOUNDS.PUTT_CUP = Config.UI_SOUNDS.PUTT_CUP or { id = 0, volume = 0.6, from = "TODO(audio): a ball dropping into a cup — ask her" }

-- BLENDER 17 (2026-10-16): the putt cards' feet. The mini green's tees are
-- 0.48 / 0.77 / 1.07 studs from the cup; at 1.9 ft a stud they read
-- 0.9 / 1.5 / 2.0 FT, as designed (0.886 gave 0.4 / 0.7 / 0.9).
Config.INTERACT.PUTT.FT_PER_STUD = 1.9

-- MINI GOLF (2026-10-16): THE BACK NINE (docs/MINIGOLF_DESIGN_2026-10-16.md,
-- docs/MINIGOLF_CODE_2026-10-16.md). shared/GolfCourse keeps the same
-- numbers as its defaults (lune runs without Config); change both.
Config.INTERACT.GOLF = {
	ENABLED = true,
	ORIGIN = Vector3.new(-54, 0, -25.5),   -- the course's SW corner; u = +X, v = +Z
	FELT_Y = 0.2, BALL_R = 0.2, CUP_R = 0.42,
	ADDRESS_DIST = 5, MAX_GOLFERS = 8,
	METER = { PERIOD = 2.2, TAP_TIME = 0.12, HOLD_SLACK = 0.08, FORCED_FROM = 0.88 },
	AIM = { ERR_BASE_DEG = 0.4, ERR_FORCED_DEG = 2.5, POWER_JITTER = 0.02,
		MOUSE_DEG_PX = 0.25, FINE = 0.25, KEY_DEG_S = 40, STICK_DEG_S = 90, TOUCH_DEG_PX = 0.3,
		LINE_MAX = 10, BOUNCE_STUB = 2.5 },
	PHYS = { V_MIN = 2, V_MAX = 16, FRICTION = 4.6, RAIL_E = 0.78, RAIL_T = 0.95, REST_V = 0.25,
		V_CAPTURE = 7, DT = 1 / 240, SAMPLE_HZ = 30, MAX_T = 14,
		-- AIR_G 30, not the design's 70: measured with the lune sweep, 70
		-- needs 86% to clear the pit (into FORCED); 30 clears from 67%,
		-- the design's "about 65-85%" read
		RAMP_DECEL = 14, AIR_G = 30, LAND_KEEP = 0.8, SHRED_FRICTION = 30, SHRED_POWER = 0.55,
		PIT_CLIMB = 2.5,   -- studs/s it needs to climb out over the pit's south edge
		LOOP_V = 8.5, LOOP_G = 30, LOOP_COST = 20, LOOP_BACK = 0.8 },
	SWING = { DOWNSWING = 0.16, FOLLOW = 0.22, LAG_MAX = 0.25 },
	OBST = {
		WINDMILL = { PERIOD = 6, BLADES = 4, SHUT_DEG = 21, E = 0.45, SPREAD_DEG = 12 },
		LIFT = { PERIOD = 5, SHUT = 1.2, MOVE = 0.6, GAP = 1.4, MIN_GAP = 0.62, E = 0.5 },
		-- (2026-10-17) softened: 4 knocks in one hole in testing. Slower (max 1.05 studs/s,
		-- was 1.43) and a deader knock (E 0.6 -> 0.35, PUSH 0.8 -> 0.4), so a hit stops the
		-- ball by the chair instead of firing it back. Lune sweep, aim-at-the-cup play: 6-stroke
		-- holes 11.9% -> 5.9%, mean 3.06 -> 2.86; timed play 1.89; aces about 11% either way.
		CHAIR = { PERIOD = 6.0, V0 = 1.25, V1 = 3.25, R = 0.95, E = 0.35, PUSH = 0.4 },
	},
	ROUND = { CAP_OVER_PAR = 3, NEXT_TEE_DELAY = 2.0, IDLE_ABANDON = 180, LEAVE_DIST = 30, LEAVE_GRACE = 15,
		PUTTER_BACK_DELAY = 3, STROKE_FLOOR = 0.4 },
	LUCK = { ENABLED = true, HOLE_IN_ONE = 15, UNDER_PAR = 10, WINDOW = 300, DECAY = 0.5, MIN_GRANT = 3 },
	CAMERA = { BALL_CAM = true, BACK = 7, UP = 4.2, AHEAD = 5, CEIL = 10.8, ZOOM_MAX = 14, EASE = 0.25 },
	SHAKE = { AMP = 0.06, ROT = 0.4, TIME = 0.22, ACE = 1.6 },
	SEE_DIST = 80,
	-- THE EXECUTIVE PUTTER: the shaft's lie at ADDRESS from the grip (a
	-- starting point; phase C measures PTR_HeadCentre against the ball)
	-- MINI GOLF (2026-10-17): measured with GLF_Putter on her avatar: the face sits 2.41 in
	-- front of the root and 0.12 to its right, so the ball is 0.13 toward the target from
	-- the body's centre (was 1.45 / 0.15: GolfShot's slide sat at 1.10-1.17, a default R15 pinned at 1.5)
	PUTTER = { LIE_DEG = 70, SHAFT = 2.9, STANCE_BACK = 2.41, STANCE_ALONG = -0.13, FACE_GAP = 0.05 },
}
-- silent slots, ask her for each one (the sound feedback loop); unknown clips go on the dev soundboard
for _, k in ipairs({ "GOLF_TAP", "GOLF_CUP", "GOLF_RAIL", "GOLF_BLADE", "GOLF_DING", "GOLF_LOOP",
	"GOLF_SHRED", "GOLF_CHAIR", "GOLF_FLAG" }) do
	Config.UI_SOUNDS[k] = Config.UI_SOUNDS[k] or { id = 0, volume = 0.6, from = "TODO(audio): MINI GOLF " .. k .. " — ask her" }
end

-- ═════════════════════════════════════════════════════════════════════
-- EVENTS R2 (2026-10-17): THE PRINTER GOES BRRR, THE TRUST FALL, THE MAIN
-- CHARACTER (Services/OfficeEvents2; docs/EVENTS_ROUND2_2026-10-17.md).
-- Quiet Fortune rows: the service draws the named beats. No gold, no
-- uploads, no new remotes. The other seven pitches were cut (see the doc).
-- ═════════════════════════════════════════════════════════════════════
table.insert(Config.FORTUNE_EVENTS, {
	-- free money, then inflation: longs like it, shorts were warned
	id = "MONEY_PRINTER", good = true, kind = "moneyPrinter", quiet = true, weight = 1,
	label = "THE PRINTER",
	telegraph = "THE PRINTER IS MAKING A NOISE IT HAS NEVER MADE",
	headline = "THE PRINTER IS PRINTING MONEY",
	blurb = "Grab it. Every note is inflation.",
})
Config.EVENT_TIERS.MONEY_PRINTER = 0
table.insert(Config.FORTUNE_EVENTS, {
	-- two-sided (luck, or a fee and a ragdoll): the curse pool, tier 0
	id = "TRUST_FALL", good = false, kind = "trustFall", tint = "warn", quiet = true, weight = 1,
	label = "THE TRUST FALL",
	telegraph = "HR HAS BOOKED A TEAM-BUILDING EXERCISE",
	headline = "SOMEBODY IS GOING TO FALL BACKWARDS",
	blurb = "Stand on the tape behind them.",
})
Config.EVENT_TIERS.TRUST_FALL = 0
table.insert(Config.FORTUNE_EVENTS, {
	-- two-sided (closes count twice, win or lose): the curse pool, tier 1
	id = "MAIN_CHARACTER", good = false, kind = "mainCharacter", tint = "warn", quiet = true, weight = 1,
	label = "THE MAIN CHARACTER",
	telegraph = "SOMEBODY HAS FOUND THE SPOTLIGHT",
	headline = "SOMEBODY IS THE MAIN CHARACTER",
	blurb = "Every trade they close counts twice.",
})
Config.EVENT_TIERS.MAIN_CHARACTER = 1
-- how long each holds the floor after its telegraph (EventDirector)
Config.EVENT_DIRECTOR.SECONDS.MONEY_PRINTER = 18
Config.EVENT_DIRECTOR.SECONDS.TRUST_FALL = 18
Config.EVENT_DIRECTOR.SECONDS.MAIN_CHARACTER = 30
Config.EVENT_DIRECTOR.WILD.TRUST_FALL = 1 -- somebody ends up on the floor
Config.OFFICE_EVENTS_2 = {
	PRINTER = {
		MODEL = "PRN_Printer",  -- the map's printer (GRR MONDAYS' white-out comes out of it too)
		SECONDS = 12,           -- how long it prints
		MIN_LEFT = 8,           -- s of the day left after it stops
		GRAB = 0.004,           -- of today's quota, a grab
		MAX_TOTAL = 0.08,       -- of quota, the most it prints for the firm (CLIENT_TIP is 0.08)
		GRAB_HOLD = 0.15,       -- GRAB IT (E)
		GRAB_COOLDOWN = 0.5,    -- s between one player's grabs
		PROMPT_DIST = 8,
		INFLATION = {
			BASE = 0.015,       -- every ticker up this much when it stops ...
			PER_GRAB = 0.0015,  -- ... plus this per grab
			MAX = 0.05,         -- capped here
			GOLD_MULT = 2,      -- gold moves this many times as far
		},
		NOTES = { RATE = 26, SPEED = { 7, 12 }, SIZE = 0.7, LIFETIME = { 1.6, 2.4 }, SPREAD = 35, FALL = 0.12, DRAG = 1.2 },
		JIGGLE = 0.04,          -- studs the printer shakes while printing (0 = still)
	},
	TRUST_FALL = {
		COUNTDOWN = 10,         -- s from the land to the fall
		MIN_LEFT = 20,
		SPOT_BACK = 3.0,        -- studs behind the faller, the tape
		CATCH_RADIUS = 2.6,     -- studs from the tape that count as catching
		TILT_DEG = 32, TILT_TIME = 0.35, CAUGHT_HOLD = 1.2, -- the caught lean
		LUCK = 40,              -- s of the bull's luck when caught
		FEE = 0.03,             -- of quota, the team-building weekend when dropped
		RAGDOLL_SECONDS = 3, PUSH = 7, -- the drop
		INTERN_RIG = "INT_Intern", INTERN_SPEED = 18,
		INTERN_CHANCE = 0.5,    -- solo: the intern catches ...
		INTERN_LUCK = 0.3,      -- ... + this while the firm is lucky
		TAPE_COLOUR = Color3.fromRGB(240, 238, 230), TAPE_SIZE = Vector3.new(0.22, 0.02, 1.7),
		MAX_HOLD = 25,          -- the watchdog: nobody is held longer
	},
	MAIN = {
		SECONDS = 25,           -- the episode
		MIN_SECONDS = 10,       -- shorter (late in the day): not started
		MIN_LEFT = 8,
		MULT = 2,               -- a close counts this many times
		CAP = 0.08,             -- of quota, the most extra each way in an episode
		PLOT_ARMOUR = true,     -- while lucky, a loss counts once
		HOLDER_WEIGHT = 2,      -- somebody holding a position is this much likelier to be picked
		BIG_LEVERAGE = 25,      -- an opening at this leverage or more gets its own line
		LINE_GAP = 3.0, TRADE_GAP = 1.0, IDLE_AFTER = 4, NEAR = 6, FILLER_AFTER = 6,
		BUBBLE_ABOVE = 2.4,
		LIGHT = { UP = 6, BRIGHTNESS = 6, RANGE = 16, ANGLE = 45, COLOUR = Color3.fromRGB(255, 244, 222), SHADOWS = true },
		-- the narrator: {N} the main character, {A} the ticker, {L} the leverage, {M} somebody else
		LINES = {
			INTRO = { "This is {N}. {N} works here.", "This is {N}. Nobody asked for this.",
				"Meet {N}. {N} trades for a living. Technically." },
			OPEN = { "{N} has opened a trade on {A}. {N} has a good feeling about it.",
				"{N} is in {A} now. {N} did some research. A video.",
				"{N} has opened {A}. The music would swell here, if there was any." },
			OPEN_BIG = { "{N} has opened {A} at x{L}. {N} has not told anyone.",
				"x{L} on {A}. {N} is calm. {N} is not calm." },
			WIN = { "It worked. {N} will be mentioning this.", "{N} closed {A} green. {N} is already telling people.",
				"Green. {N} knew it would be. {N} did not know it would be." },
			LOSS = { "It did not work. {N} is acting like that was the plan.",
				"{N} closed {A} red. The narrator has nothing to add.",
				"That was {A}. {N} will not be talking about {A} again." },
			LIQUIDATED = { "{N} has been liquidated. This was not in the script.",
				"The market has written {N} out of this scene." },
			ARMOUR = { "{N} lost on {A}. But this is {N}'s story. It counts once." },
			FELL = { "{N} is on the floor. The episode continues.", "{N} has fallen over. This will be cut from the trailer." },
			SIT = { "{N} has sat down. The chair has seen things.", "{N} sits. A decision has been made about sitting." },
			STAND = { "{N} has stood up. For no reason.", "{N} stands. Nobody knows why yet. Including {N}." },
			WALK = { "{N} is walking somewhere. With purpose.", "{N} is going somewhere important. Probably the vending machine.",
				"{N} walks across the floor like it owes them money." },
			IDLE = { "{N} is standing very still. Thinking about money.", "{N} has not moved. {N} is buffering.",
				"{N} is staring at a chart. The chart is staring back." },
			NEAR = { "{N} is standing next to {M}. {M} is not in this episode.",
				"{N} has found {M}. {M} has not noticed the spotlight.", "{M} is here. {M} is an extra." },
			FILLER = { "{N} does not know there is a spotlight.", "{N} is having a normal one.",
				"The narrator would like to point out that {N} is still here.",
				"Nothing is happening. {N} is the main character anyway." },
			OUTRO = { "And that was the episode.", "That was {N}. Same time tomorrow." },
		},
	},
	-- silent slots (id 0) until she picks a clip; trim = { start, stop } s
	SOUNDS = {
		PRINTER = { id = 0, volume = 0.8, trim = nil },
		CATCH = { id = 0, volume = 0.7, trim = nil },
		THUD = { id = 0, volume = 0.9, trim = nil },
	},
}

-- (2026-10-17) EVENTS R2, measured in Play: the knee-high intern's catch. At TILT_DEG 32 the
-- faller hung a stud over his head; at 60 her back rests on his raised hands (measured 0.00-0.02).
Config.OFFICE_EVENTS_2.TRUST_FALL.INTERN_TILT_DEG = 60

-- TESTER (2026-10-18): docs/TESTER_2026-10-18.md. The dev panel's TESTER tab
-- and PLAYTEST "12 · GOLF & TOYS" (Dev/Tester.luau). Loans are session-only:
-- never saved, never owned, gone when you leave.
Config.TESTER = {
	ENABLED = true,
	-- where TELEPORT TO THE BACK NINE stands you, in the course's (u, v): off
	-- the felt, north-east of THE PRO SHOP rack (u 16.7, v 16.6), within its
	-- prompt. Tried in order; the first spot with nothing standing on it wins.
	COURSE_SPOTS = { { 18.2, 18.1 }, { 18.4, 15.2 }, { 17.9, 19.4 } },
	HOOP_BACK = 7,          -- TELEPORT TO THE HOOP: studs out from the rim
	SEAT_WAIT = 3,          -- SIT AT MY DESK: seconds to be seated
	GREEN_WAIT = 4,         -- ... and for the green to be placed and adopted
	-- the QUALITY ASSURANCE corner: free floor north of the vending machine
	-- (MINIGOLF_DESIGN §1.1: x -54..-36, z -26..12 was empty; the course took
	-- z <= -8). Built server-side in Studio only, client-side for a developer
	-- in a live server; skipped if anything stands in BOX.
	QA = {
		ENABLED = true,
		LIVE_CLIENT = true,
		CENTRE = Vector3.new(-49.25, 0, 7.5),  -- the floor centre of the corner
		BOX = Vector3.new(6.5, 6.4, 6),         -- checked from y 0.1 up
		SIGN = "QUALITY ASSURANCE",
		SUB = "TESTING IN PROGRESS. NOTHING HERE IS FOR SALE.",
	},
}

-- ═════════════════════════════════════════════════════════════════════
-- SOUNDS (2026-10-18): the silent slots filled from the Creator Store
-- (docs/SOUNDS_2026-10-18.md). Every id below was loaded in a Play client
-- (PreloadAsync: Success, IsLoaded, TimeLength > 0) and its peak measured
-- with PlaybackLoudness, so the volumes sit with the existing mix (a peak x
-- volume of about 60-110; CLICK is 45, WIN_S 97). None of it is the owner's
-- call yet: each one is a question for her (the sound-feedback loop). The
-- alternates are on the dev soundboard as "<SLOT> · option B/C"; option A is
-- the one in use. Swap an id here to re-wire; 0 = silent again.
-- "PSE" = Pro Sound Effects (Roblox's licensed library); "user" = a public
-- Creator Store upload by another creator (free, but it could be taken down
-- one day; a PSE alternate sits beside each one).
-- ═════════════════════════════════════════════════════════════════════
do
	local UI = Config.UI_SOUNDS
	local function ui(key: string, id: number, volume: number, from: string)
		UI[key] = { id = id, volume = volume, from = from }
	end
	-- the hoop (HoopShot.client, UI/Sfx: untrimmed, so the onsets matter)
	ui("HOOP_SWISH", 86727361356764, 0.35, "user: Basketball Hoop Swish (Qwertyezeu), 0.83 s, hits at 0.02 s - ask her")
	ui("HOOP_CLANK", 109078978624679, 0.30, "user: hit rim basketball sfx brick (Axellatic), 2.59 s - ask her")
	ui("HOOP_BOUNCE", 9113342352, 0.35, "PSE: Basketball On Concrete 68, 0.65 s - ask her")
	ui("HOOP_PERFECT", 9126073001, 0.70, "PSE: Synth Sparkle Tone High Pitch Bell Ding, 1.16 s - ask her")
	ui("HOOP_BOARD", 9113897410, 0.60, "PSE: Construction Cone Impact 15 (rubber on a tailgate), 0.65 s - ask her")
	-- the putting green (PuttShot.client; the lip-out plays PUTT_TAP at half)
	ui("PUTT_TAP", 9114626660, 0.60, "PSE: Golf Ball Impact On Concrete 1, 0.26 s - ask her")
	ui("PUTT_CUP", 104702472600935, 0.80, "user: Golf Ball Entering a Hole (The_Pigeon2008), 1.29 s - ask her")
	-- THE BACK NINE (GolfShot.client; GOLF_FLAG plays at x0.6; GOLF_DING is not played by the code yet)
	ui("GOLF_TAP", 9114626982, 0.55, "PSE: Golf Ball Impact On Concrete 9, 0.26 s - ask her")
	ui("GOLF_CUP", 104702472600935, 0.80, "user: Golf Ball Entering a Hole (The_Pigeon2008), 1.29 s - ask her")
	ui("GOLF_RAIL", 9120888980, 0.30, "PSE: Wood Hits Board Impacts On Fence Post 7, 0.50 s - ask her")
	ui("GOLF_BLADE", 9120885468, 0.35, "PSE: Wood Hit Giant Wood Beam Dull Thuds 7, 0.91 s - ask her")
	ui("GOLF_LOOP", 9119694443, 0.40, "PSE: Swish By Blowing Air Hissing Tubular 4, 1.43 s - ask her")
	ui("GOLF_SHRED", 7492344019, 0.30, "user: (CRBFGFF) Shredder (Kwerke_Individual), 1.05 s - ask her")
	ui("GOLF_CHAIR", 9117143509, 1.00, "PSE: Office Chair 2 (roll, bump, turn), 1.18 s - ask her")
	ui("GOLF_FLAG", 9113819190, 0.60, "PSE: Cloth Flap 1 (whump), 0.63 s - ask her")
	ui("GOLF_DING", 9126073318, 0.60, "PSE: Synth Sparkle Tone Bell Ding, 1.60 s (not played by the code yet) - ask her")

	-- the office games (Services/OfficeGames:_sound, at the prop; trim = { start, stop } s)
	local OG = Config.OFFICE_GAMES.SOUNDS
	OG.JELLY_TAKE = { id = 87295773843957, volume = 0.9, trim = nil } -- user: SLIME SQUISHY 1 (Dreamy's Studio), 0.48 s
	OG.JELLY_SET = { id = 9126209045, volume = 1.0, trim = nil } -- PSE: Wet Newspaper Squish 1, 1.27 s
	OG.JELLY_DIG = { id = 9120649408, volume = 0.9, trim = nil } -- PSE: Wet Newspaper Squish 9, 2.15 s
	OG.SHAKE = { id = 118468839326732, volume = 0.55, trim = { 0, 1.0 } } -- user: Vending Machine being shaken (111909jak, "free to use"), 2.61 s
	OG.TIP = { id = 9119374761, volume = 0.3, trim = { 0, 3.0 } } -- PSE: Soda Cans Drop Onto Concrete Floor 1, 4.91 s
	-- EVENTS R2 (Services/OfficeEvents2:_sound)
	local OE = Config.OFFICE_EVENTS_2.SOUNDS
	OE.PRINTER = { id = 9125699413, volume = 0.4, trim = { 0.5, 3.29 } } -- PSE: Computer Printer Whirring Burst, 3.29 s (starts at 0.6)
	OE.CATCH = { id = 9113730239, volume = 0.5, trim = nil } -- PSE: Catch Ball 1 (grab and bounce), 0.93 s
	OE.THUD = { id = 9113480915, volume = 0.45, trim = nil } -- PSE: Body Fall Thud 2, 1.08 s

	-- THE SNAP's thunder (client StuntsFlex, one per bolt) and THE PUMP's hiss
	Config.STUNTS.FLEX.SNAP.THUNDER_ID = 9120016037 -- PSE: Thunder Cracks Big Rumbling Blasts 1, 8.78 s (peak 2.9 s in)
	Config.STUNTS.FLEX.SNAP.THUNDER_VOLUME = 0.4
	Config.STUNTS.FLEX.THE_PUMP.HISS_ID = 9120066168 -- PSE: Tire Deflate 1 (rapid air blast), 1.99 s
	Config.STUNTS.FLEX.THE_PUMP.HISS_VOLUME = 0.8
	-- THE BELL emote (MechanicsEmotes). HUM stays silent (no free vocal hum);
	-- THUMP and DRUM keep their slowed DESK_FLIP fallbacks.
	Config.MECHANICS.CHANT.BELL_ID = 9125485591 -- PSE: Desk Bell Counter Service Single Ringing Ding, 4.53 s (never the lift DING)
	Config.MECHANICS.CHANT.VOLUMES = { BELL_ID = 0.5 }

	-- the bank: BOSS FIGHT's music, the lift ride, the bear typing
	local BANK = Config.SOUND_BANK
	BANK.BOSS_MUSIC = { id = 1846897126, length = 30.04, volume = 0.7, looped = true, fadeOut = 1.0,
		where = "BOSS FIGHT, looped while the bar is up. APM (Roblox music library): Dramatic Confrontation 2 - ask her" }
	BANK["elevator-music"] = { id = 1841647742, length = 60.33, volume = 0.3, looped = true, fadeOut = 1.0, duck = true,
		where = "THE ELEVATOR's ride, in the car. APM (Roblox music library): Life in an Elevator 30 (was 127318813311835, did not load)" }
	BANK["typing"] = { id = 9116157899, length = 4.28, start = 0.5, stop = 4.2, volume = 0.6,
		where = "the bear typing in FACEPLATE, looped. PSE: Keyboard Typing 42 (was 72465535925123, did not load)" }
	Config.SOUND_USE.ELEVATOR_RIDE = "elevator-music"
	Config.SOUND_USE.FACEPLATE_TYPING = "typing"

	-- THE SOUNDBOARD: option A (in use) and the alternates, per slot, so she can
	-- pick by ear (dev panel > PLAYTEST > 4 · SOUND). { letter, id, length, volume, what }
	local ALTS = {
		{ "HOOP_SWISH", { "A", 86727361356764, 0.83, 0.35, "user: Basketball Hoop Swish" },
			{ "B", 9113342695, 2.10, 1.0, "PSE: Basketball Swishes 2 (net at 0.8 s)" },
			{ "C", 9113343148, 2.60, 1.0, "PSE: Basketball Swishes 9 (net at 0.9 s)" } },
		{ "HOOP_CLANK", { "A", 109078978624679, 2.59, 0.30, "user: hit rim basketball sfx brick" },
			{ "B", 9116673678, 1.46, 0.12, "PSE: Metal Impact Heavy Clunking Hit" },
			{ "C", 9113946965, 2.42, 0.70, "PSE: Corrugated Roof Impact On Thin Metal 1" } },
		{ "HOOP_BOUNCE", { "A", 9113342352, 0.65, 0.35, "PSE: Basketball On Concrete 68" },
			{ "B", 9113329573, 0.68, 0.20, "PSE: Basketball 3 (hard floor)" },
			{ "C", 377958030, 0.87, 0.60, "user: Basketball Bounce (Kloreone)" } },
		{ "HOOP_PERFECT", { "A", 9126073001, 1.16, 0.70, "PSE: Synth Sparkle Bell Ding" },
			{ "B", 9119540859, 0.28, 0.50, "PSE: Squelch Beep Futuristic Synth Beep 8" },
			{ "C", 9126073318, 1.60, 0.60, "PSE: Synth Sparkle Bell Ding (longer)" } },
		{ "HOOP_BOARD", { "A", 9113897410, 0.65, 0.60, "PSE: Construction Cone Impact 15" },
			{ "B", 9113903775, 0.68, 0.90, "PSE: Construction Cone Impact 3" },
			{ "C", 9120918417, 1.57, 0.40, "PSE: Wood Knock On Wooden Door 3" } },
		{ "PUTT_TAP", { "A", 9114626660, 0.26, 0.60, "PSE: Golf Ball Impact On Concrete 1" },
			{ "B", 9118628761, 0.42, 0.30, "PSE: Rock Impacts 9 (granite and wood)" },
			{ "C", 9114626982, 0.26, 0.60, "PSE: Golf Ball Impact On Concrete 9" } },
		{ "PUTT_CUP", { "A", 104702472600935, 1.29, 0.80, "user: Golf Ball Entering a Hole" },
			{ "B", 9117461132, 2.03, 1.0, "PSE: Plastic Cup 1 (knocked over)" },
			{ "C", 9113709437, 2.31, 0.90, "PSE: Can Lid Drop 6" } },
		{ "GOLF_TAP", { "A", 9114626982, 0.26, 0.55, "PSE: Golf Ball Impact On Concrete 9" },
			{ "B", 9114626665, 0.27, 0.55, "PSE: Golf Ball Impact On Concrete 3" },
			{ "C", 9114626237, 0.24, 0.90, "PSE: Golf Ball Impact On Concrete 8" } },
		{ "GOLF_CUP", { "A", 104702472600935, 1.29, 0.80, "user: Golf Ball Entering a Hole" },
			{ "B", 9117461132, 2.03, 1.0, "PSE: Plastic Cup 1" },
			{ "C", 9113709437, 2.31, 0.90, "PSE: Can Lid Drop 6" } },
		{ "GOLF_RAIL", { "A", 9120888980, 0.50, 0.30, "PSE: Wood Hits Board On Fence Post 7" },
			{ "B", 9126267420, 0.80, 0.50, "PSE: Wood Hit Giant Wood Beam 1" },
			{ "C", 9120885468, 0.91, 0.35, "PSE: Wood Hit Giant Wood Beam 7" } },
		{ "GOLF_BLADE", { "A", 9120885468, 0.91, 0.35, "PSE: Wood Hit Giant Wood Beam 7" },
			{ "B", 9113225986, 0.86, 0.20, "PSE: Axe Impact Thuddy Hits On Wood Floor 5" },
			{ "C", 9126267420, 0.80, 0.50, "PSE: Wood Hit Giant Wood Beam 1" } },
		{ "GOLF_LOOP", { "A", 9119694443, 1.43, 0.40, "PSE: Swish By Blowing Air Hissing Tubular 4" },
			{ "B", 12222200, 0.20, 0.90, "Roblox: swoosh.wav" },
			{ "C", 9119742027, 0.21, 1.0, "PSE: Swoosh Pack High End 18" } },
		{ "GOLF_SHRED", { "A", 7492344019, 1.05, 0.30, "user: (CRBFGFF) Shredder" },
			{ "B", 9117231735, 6.58, 1.0, "PSE: Paper Shredder 1 (long)" },
			{ "C", 9117231779, 6.24, 1.0, "PSE: Paper Shredder 2 (long)" } },
		{ "GOLF_CHAIR", { "A", 9117143509, 1.18, 1.0, "PSE: Office Chair 2 (roll, bump)" },
			{ "B", 9117143754, 2.35, 1.0, "PSE: Office Chair 1 (rolls on hard floor)" },
			{ "C", 9114460304, 1.56, 0.30, "PSE: Fist Pounds Table 8" } },
		{ "GOLF_FLAG", { "A", 9113819190, 0.63, 0.60, "PSE: Cloth Flap 1" },
			{ "B", 9113819490, 0.55, 0.70, "PSE: Cloth Flap 6" },
			{ "C", 9113819689, 0.59, 0.90, "PSE: Cloth Flap 12" } },
		{ "GOLF_DING", { "A", 9126073318, 1.60, 0.60, "PSE: Synth Sparkle Bell Ding" },
			{ "B", 9125485591, 4.53, 0.45, "PSE: Desk Bell Counter Service Ding" } },
		{ "JELLY_TAKE", { "A", 87295773843957, 0.48, 0.90, "user: SLIME SQUISHY 1" },
			{ "B", 9126209045, 1.27, 1.0, "PSE: Wet Newspaper Squish 1" },
			{ "C", 9114887859, 4.78, 0.90, "PSE: Jellyfish Movement Large Mass Of Jiggles 3" } },
		{ "JELLY_SET", { "A", 9126209045, 1.27, 1.0, "PSE: Wet Newspaper Squish 1" },
			{ "B", 137866583821455, 1.58, 1.0, "user: goop slime sound effect" },
			{ "C", 9120649408, 2.15, 0.90, "PSE: Wet Newspaper Squish 9" } },
		{ "JELLY_DIG", { "A", 9120649408, 2.15, 0.90, "PSE: Wet Newspaper Squish 9" },
			{ "B", 9120649423, 1.79, 1.0, "PSE: Wet Newspaper Squish 8" },
			{ "C", 137866583821455, 1.58, 1.0, "user: goop slime sound effect" } },
		{ "SHAKE", { "A", 118468839326732, 2.61, 0.55, "user: Vending Machine being shaken (in use trimmed to 1 s)" },
			{ "B", 9119632719, 6.46, 1.0, "PSE: Steel Locker Rhythmic Hand Jiggle Shake 1" },
			{ "C", 9126156370, 1.33, 0.30, "PSE: Vehicle Door Handle Jiggling Rattling" } },
		{ "TIP", { "A", 9119374761, 4.91, 0.30, "PSE: Soda Cans Drop Onto Concrete Floor 1 (in use trimmed to 3 s)" },
			{ "B", 9114061873, 2.82, 0.35, "PSE: Desk Drop Slide Knock Over 3 (crash at 0.8 s)" },
			{ "C", 9116673678, 1.46, 0.12, "PSE: Metal Impact Heavy Clunking Hit" } },
		{ "PRINTER", { "A", 9125699413, 3.29, 0.40, "PSE: Computer Printer Whirring Burst (in use from 0.5 s)" },
			{ "B", 72398371195925, 4.89, 0.80, "user: Printer Printing Sound SFX" },
			{ "C", 9117899858, 5.12, 0.70, "PSE: Printer Start 2 (prints at 3.3 s)" } },
		{ "CATCH", { "A", 9113730239, 0.93, 0.50, "PSE: Catch Ball 1" },
			{ "B", 9113819689, 0.59, 0.90, "PSE: Cloth Flap 12" },
			{ "C", 9113819190, 0.63, 0.60, "PSE: Cloth Flap 1" } },
		{ "THUD", { "A", 9113480915, 1.08, 0.45, "PSE: Body Fall Thud 2" },
			{ "B", 9113475004, 1.33, 0.90, "PSE: Body Fall Master 10" },
			{ "C", 9113481839, 0.83, 0.90, "PSE: Body Fall Wood 2" } },
		{ "THUNDER", { "A", 9120016037, 8.78, 0.40, "PSE: Thunder Cracks Big Rumbling Blasts 1" },
			{ "B", 9120016256, 7.44, 0.80, "PSE: Thunder Cracks Big Rumbling Blasts 3" },
			{ "C", 9126082854, 5.13, 0.60, "PSE: Synth Thunder Cracks Explosion Booms" } },
		{ "HISS", { "A", 9120066168, 1.99, 0.80, "PSE: Tire Deflate 1 (rapid air blast)" },
			{ "B", 9120065569, 2.00, 0.60, "PSE: Tire Deflate 2 (slow, pop then air)" } },
		{ "BELL", { "A", 9125485591, 4.53, 0.50, "PSE: Desk Bell Counter Service Single Ding" },
			{ "B", 9125485659, 4.70, 0.45, "PSE: Desk Bell Counter Service Single Ding (another take)" },
			{ "C", 9113584010, 3.16, 0.30, "PSE: Brass Hand Bell 4 (rapid)" } },
		{ "BOSS_MUSIC", { "A", 1846897126, 30.04, 0.70, "APM: Dramatic Confrontation 2" },
			{ "B", 132347366936691, 173.90, 0.20, "DistroKid (Roblox music library): Boss Fight!" },
			{ "C", 139732156978834, 110.32, 0.30, "DistroKid (Roblox music library): Boss Battle" } },
		{ "ELEVATOR", { "A", 1841647742, 60.33, 0.30, "APM: Life in an Elevator 30" },
			{ "B", 1841647093, 211.11, 0.30, "APM: Life in an Elevator (full)" } },
		{ "TYPING", { "A", 9116157899, 4.28, 0.60, "PSE: Keyboard Typing 42" },
			{ "B", 131944804697356, 5.43, 0.35, "user: Keyboard Typing (SinAwake)" },
			{ "C", 6673959878, 2.64, 0.50, "user: keyboard typing sound (CChilly1)" } },
	}
	Config.SOUND_ALTS = ALTS
	for _, row in ipairs(ALTS) do
		for i = 2, #row do
			local o = row[i]
			local name = ("%s · option %s"):format(row[1], o[1])
			BANK[name] = { id = o[2], length = o[3], volume = o[4],
				where = ("AUDITION %s: %s%s"):format(row[1], o[5], if o[1] == "A" then " (IN USE)" else " (alternate)") }
			table.insert(Config.SOUND_BOARD, name)
		end
	end
end

-- GAMEPLAY FIXES (2026-10-21), docs/GAMEPLAY_FIXES_2026-10-21.md.
-- PromptStyle: prompts on one part stand side by side, this fraction of a
-- billboard's width apart (the vending machine's BROWSE / TAKE A JELLY)
Config.PROMPT_STYLE.STACK_STEP = 0.7
-- the hotbar: a 4th thing goes in THE BAG ("IN THE BAG"), never refused;
-- an equip give swaps the held stack out. false = the old HOTBAR FULL
Config.HOTBAR.AUTO_BAG = true
Config.HOTBAR.LINES.IN_BAG = { head = "IN THE BAG", sub = "" }
-- basketball: past MAX_RANGE (48) a shot is DEEP, not refused, up to
-- DEEP_RANGE (studs, the room's hard cap; a clear look is still needed).
-- The windows shrink to these at DEEP_RANGE: green +/-8 ms (16 ms, one
-- frame at 60 fps: super duper small, still makeable)
Config.INTERACT.HOOP.SHOT.DEEP_RANGE = 96
Config.INTERACT.HOOP.SHOT.GREEN_HALF_DEEP = 0.008
Config.INTERACT.HOOP.SHOT.GOOD_MULT_DEEP = 1.6
Config.INTERACT.HOOP.SHOT.GOOD_MAKE_DEEP = 0.08
-- an NPC going to a moving player (Services/Chase): looks at her live
-- position every CHECK_EVERY s, re-plans when she moved DRIFT studs from
-- the leg's goal, gives up after MAX_FAILS unreachable looks or DEADLINE s
Config.CHASE = { DRIFT = 2.5, CHECK_EVERY = 0.3, MAX_FAILS = 3, DEADLINE = 25, GHOST_REPLANS = 4 }
-- the desk putt's SEAT GUARD (Services/Putt): empty seats within RADIUS of a
-- player who is putting / holding a putter / on a green (+GREEN_PAD) are
-- Disabled, so a phone's thumbstick cannot sit her in the chair
Config.INTERACT.PUTT = Config.INTERACT.PUTT or {}
Config.INTERACT.PUTT.SEAT_GUARD = { ON = true, RADIUS = 5, GREEN_PAD = 1.5, HZ = 5 }
-- THE SHOWROOM (Services/Showroom): the bank room's displays. LOOK CLOSER
-- (KEY) opens the card; TRY ON lends for TRY_SECONDS (never saved); BUY is
-- Cash. A preview ends WALK_AWAY studs from its display.
Config.SHOWROOM = {
	ON = true, ROOM = "THE SHOWROOM", ACTION = "LOOK CLOSER", KEY = "G", DIST = 9,
	TRY_SECONDS = 45, WALK_AWAY = 30,
	DISPLAYS = {
		{ model = "WCH_WatchBox", title = "THE WATCH BOX", items = { "THE_WATCH", "WATCH", "THE_ICE", "WATCH_TRAY" } },
		{ model = "CGR_CigarBox", title = "THE HUMIDOR", items = { "CIGAR", "OWN_HUMIDOR" } },
		{ model = "CHM_IceBucket", title = "THE ICE BUCKET", items = { "CHAMPAGNE", "OWN_ICE_BUCKET" } },
	},
}
-- quick match: the registry scan's size, and how many lobbies are tried
-- before she gets her own (Party:quickMatch)
Config.PARTY.QUICK_SCAN = 48
Config.PARTY.QUICK_TRIES = 3


-- GOLF v2 (2026-10-21): THE BACK NINE between trading days, spread round the
-- office, the clear meter, and its looks (docs/MINIGOLF_V2_2026-10-21.md).
-- OPEN_PHASES: where the course is out (also IntermissionActivities' GOLF row).
-- SKINS: paint only (Services/Golf, GolfShot); the sim never reads them.
-- PASS_COURSE (THE CORNER OFFICE COURSE PASS): id 0 until she makes it.
do
	local G = Config.INTERACT and Config.INTERACT.GOLF
	if G then
		G.OPEN_PHASES = { LOBBY = true, DEBRIEF = true, SHOP = true, PREP = true }
		G.PASS_SKU = "PASS_COURSE"
		G.PASS = { PUTTER = "GOLF_PUTTER_CORNER", TRAIL = "GOLF_TRAIL_TICKER" }
		G.SKINS = {
			-- putters: head / shaft / grip / insert / line colours, metal = a polished head and shaft
			GOLF_PUTTER_GOLD = { head = { 212, 172, 64 }, shaft = { 226, 190, 92 }, grip = { 22, 24, 30 }, insert = { 150, 112, 34 },
				line = { 245, 245, 242 }, metal = true, reflect = 0.2 },
			GOLF_PUTTER_CORNER = { head = { 27, 39, 80 }, shaft = { 205, 210, 220 }, grip = { 92, 58, 34 }, insert = { 245, 245, 242 },
				line = { 232, 184, 74 }, metal = true, reflect = 0.12 },
			-- balls: a body and thin rings (off = along the ring's axis, a fraction of r; yaw / roll in degrees)
			GOLF_BALL_PINSTRIPE = { body = { 27, 39, 80 }, line = { 245, 245, 242 },
				rings = { { c = { 245, 245, 242 }, off = -0.55 }, { c = { 245, 245, 242 }, off = 0.55 } } },
			GOLF_BALL_QUARTERLY = { body = { 245, 245, 242 }, line = { 27, 39, 80 },
				rings = { { c = { 236, 76, 70 }, yaw = 60 }, { c = { 46, 160, 98 }, yaw = 120 }, { c = { 27, 39, 80 }, roll = 90 } } },
			GOLF_BALL_BULL = { body = { 46, 140, 88 }, line = { 245, 245, 242 },
				rings = { { c = { 245, 245, 242 }, w = 0.05, roll = 90 } } },
			GOLF_BALL_STRESS = { body = { 240, 214, 92 }, line = { 27, 39, 80 } },
			-- trails: two colours (head, tail), alpha at the head, life in seconds, glow 0..1
			GOLF_TRAIL_CHALK = { trail = { { 245, 245, 242 }, { 200, 204, 214 } }, alpha = 0.3, life = 0.5 },
			GOLF_TRAIL_RECEIPT = { trail = { { 236, 232, 220 }, { 180, 172, 150 } }, alpha = 0.2, life = 0.7 },
			GOLF_TRAIL_TICKER = { trail = { { 94, 242, 154 }, { 34, 184, 98 } }, alpha = 0.15, life = 0.6, glow = 0.6 },
		}
	end
	-- three small slots, worn on the course (not on the body, not at the desk)
	if Config.COSMETIC_SLOTS then
		local have = {}
		for _, s in ipairs(Config.COSMETIC_SLOTS) do have[s.kind] = true end
		if not have.putter then table.insert(Config.COSMETIC_SLOTS, { kind = "putter", label = "THE PUTTER", order = 12, worn = false }) end
		if not have.golfball then table.insert(Config.COSMETIC_SLOTS, { kind = "golfball", label = "THE GOLF BALL", order = 13, worn = false }) end
		if not have.golftrail then table.insert(Config.COSMETIC_SLOTS, { kind = "golftrail", label = "THE BALL'S TRAIL", order = 14, worn = false }) end
	end
	-- the Cash sinks (no crossover: Cash buys paint, never a stroke)
	local GOLF_ITEMS = {
		{ id = "GOLF_PUTTER_GOLD", name = "The Gold Putter", cost = 15_000, kind = "putter",
			desc = "THE EXECUTIVE PUTTER in gold. It putts exactly the same. Nobody believes that." },
		{ id = "GOLF_BALL_STRESS", name = "The Stress Ball", cost = 2_500, kind = "golfball",
			desc = "A lemon golf ball for the course. It has been squeezed. It will not say by whom." },
		{ id = "GOLF_BALL_PINSTRIPE", name = "The Pinstripe", cost = 3_000, kind = "golfball",
			desc = "A navy golf ball with a white pinstripe. It wears a suit to the course." },
		{ id = "GOLF_BALL_QUARTERLY", name = "The Quarterly", cost = 3_500, kind = "golfball",
			desc = "A white golf ball split like a pie chart. Every slice is up on the quarter." },
		{ id = "GOLF_BALL_BULL", name = "The Bull Market", cost = 4_000, kind = "golfball",
			desc = "A green golf ball with a white band. It only rolls one way, allegedly." },
		{ id = "GOLF_TRAIL_CHALK", name = "The Chalk Line", cost = 5_000, kind = "golftrail",
			desc = "Your golf ball leaves a white chalk line as it rolls. Everyone sees the line you took." },
		{ id = "GOLF_TRAIL_RECEIPT", name = "The Receipt", cost = 6_000, kind = "golftrail",
			desc = "Your golf ball leaves a long paper trail as it rolls. Compliance has questions." },
	}
	if Config.COSMETICS then
		local have = {}
		for _, c in ipairs(Config.COSMETICS) do have[c.id] = true end
		for _, it in ipairs(GOLF_ITEMS) do
			if not have[it.id] then table.insert(Config.COSMETICS, it) end
		end
	end
	-- the pass (one-time, cheap, cosmetic or convenience; never a better stroke)
	if Config.ROBUX and not (Config.robuxBySku and Config.robuxBySku("PASS_COURSE")) then
		table.insert(Config.ROBUX, { id = 0, sku = "PASS_COURSE", kind = "pass", price = 39,
			name = "The Corner Office Course Pass",
			desc = "THE CORNER OFFICE PUTTER (navy, gold sight line), a ticker-tape trail, a gold flag when you hole out, and a LAST tick on the power meter.",
			note = "Looks and a reminder. The ball rolls the same for everyone.", switch = false })
	end
	if Config.PURCHASES and Config.PURCHASES.DELIVERS then Config.PURCHASES.DELIVERS.PASS_COURSE = true end
	-- how to use (one line each: tools/howtouse_check.luau reads the assignments)
	if Config.HOW_TO_USE then
		Config.HOW_TO_USE.SLOT = Config.HOW_TO_USE.SLOT or {}
		Config.HOW_TO_USE.SKU = Config.HOW_TO_USE.SKU or {}
		Config.HOW_TO_USE.SLOT.putter = { cap = "ON THE COURSE", text = "EQUIP. Yours at the pro shop", steps = { "Equip it here (Shop > My Wardrobe).", "Between trading days, take a putter at THE PRO SHOP by hole 1.", "That putter is this one. It putts exactly the same." }, action = "WARDROBE" }
		Config.HOW_TO_USE.SLOT.golfball = { cap = "ON THE COURSE", text = "EQUIP. Your ball on the course", steps = { "Equip it here (Shop > My Wardrobe).", "Your next ball on THE BACK NINE wears it.", "It rolls exactly the same." }, action = "WARDROBE" }
		Config.HOW_TO_USE.SLOT.golftrail = { cap = "ON THE COURSE", text = "EQUIP. Behind your ball as it rolls", steps = { "Equip it here (Shop > My Wardrobe).", "Putt on THE BACK NINE between trading days.", "Everyone watching sees the line." }, action = "WARDROBE" }
		Config.HOW_TO_USE.SKU.PASS_COURSE = { cap = "PLAY", text = "The putter, the trail, the gold flag", steps = { "Between trading days, take a putter at THE PRO SHOP by hole 1.", "It is THE CORNER OFFICE PUTTER. The meter marks your LAST stroke.", "Your ball leaves ticker tape. Hole out and the flag goes gold." } }
	end
	-- the cards' pictures: the putter's own 3D picture, the ball's mesh
	Config.ITEM_ART_ALIAS = Config.ITEM_ART_ALIAS or {}
	Config.ITEM_ART_MODEL = Config.ITEM_ART_MODEL or {}
	Config.ITEM_ART_ALIAS.PASS_COURSE = "GOLF_PUTTER"
	Config.ITEM_ART_ALIAS.GOLF_PUTTER_GOLD = "GOLF_PUTTER"
	for _, id in ipairs({ "GOLF_BALL_STRESS", "GOLF_BALL_PINSTRIPE", "GOLF_BALL_QUARTERLY", "GOLF_BALL_BULL", "GOLF_TRAIL_CHALK", "GOLF_TRAIL_RECEIPT" }) do
		Config.ITEM_ART_MODEL[id] = Config.ITEM_ART_MODEL[id] or { "GLF_Ball" }
	end
end

-- ═════════════════════════════════════════════════════════════════════
-- WORLD (2026-10-21): the street under the office windows
-- (client/CityView.client.luau, shared/CityPlan.luau, server/CityKit.server.luau)
-- and the bathroom gags (Services/BathroomGags.luau + its client).
-- docs/WORLD_2026-10-21.md.
-- ═════════════════════════════════════════════════════════════════════
Config.CITY_VIEW = {
	ENABLED = true,
	GROUND_Y = -76.5, -- only a fallback: the street goes where the skyline's towers stand
	BUILD_CHUNK = 150, -- parts built per frame at boot
	KIT_WAIT = 10, -- seconds to wait for ReplicatedStorage.BS_CityKit before building Parts
	TRAFFIC = {
		ENABLED = true,
		HZ = 30, -- steps a second while a car is in view
		LOW_HZ = 15, -- on LOW EFFECTS
		FAR = 450, -- further than this a car moves at FAR_HZ
		FAR_HZ = 10,
		MAX_DIST = 1400,
		PER_LANE = 5, -- the avenue's 4 lanes
		FAR_PER_LANE = 3, -- the far street's 2 lanes
		SPEEDS = { 14, 11, 12, 15 }, -- studs a second: slow, it is Manhattan
		FAR_SPEEDS = { 9, 10 },
		SPAN = 600, -- a lane loops from -SPAN to SPAN
	},
	BILLBOARD = { ENABLED = true, PPS = 16, BRIGHTNESS = 1.3, SCROLL = 40, TEXT_EVERY = 3 },
}

Config.BATHROOM_GAGS = {
	-- the copy (LINES, REPLIES, CRACK_LINE...) defaults to Services/BathroomGags.luau;
	-- set DOOR.LINES / DRYER.LINES / SOAP.LINES / STALL.REPLIES here to override
	ENABLED = true,
	DOOR = {
		Z = 30, -- on the east wall
		COOLDOWN = 1.2,
		CRACK_ODDS = 40, -- one try in this many opens it a crack
		CRACK_DEGREES = 14,
		CRACK_SECONDS = 1.6,
	},
	DRYER = {
		Z = 41, -- on the east wall, toward the north
		HOLD = 0.3,
		COOLDOWN = 4,
		PUSH = 46, -- studs a second, away from the wall
		UP = 6,
		PUSH_SECONDS = 0.35,
		PUSH_FORCE = 60000,
		HAIR_SECONDS = 1.0,
		PUFFS = 36,
	},
	SOAP = {
		SECONDS = 90,
		RATE = 7,
		COOLDOWN = 1.5,
	},
	STALL = {
		COOLDOWN = 2.5,
		REPLY_DELAY = 0.9,
	},
	TERMINAL = { ROWS = 5, TEXT_EVERY = 2, RANGE = 40, FOOT = "MARKETS NEVER CLOSE. NEITHER DOES THIS." },
	KEVIN = { TITLE = "EMPLOYEES MUST WASH HANDS", LINE = "ESPECIALLY YOU, KEVIN" },
	-- First guesses for her ear (the sound-feedback loop). NOT loaded in a
	-- Play client yet: the Studio pass checks each with PreloadAsync. 0 = quiet.
	-- The alternates are on the soundboard (PLAYTEST > 4 · SOUND), rows
	-- "BATHROOM_<KEY> · option A/B/C".
	SOUNDS = {
		DOOR = { id = 9114829600, volume = 0.5, range = 40 }, -- PSE Hotel Door 4 (the locked rattle)
		DOOR_OPEN = { id = 9126073318, volume = 0.45, range = 40 }, -- PSE Synth Sparkle Bell Ding (verified 10-18)
		DOOR_SHUT = { id = 9114829386, volume = 0.45, range = 40 }, -- PSE Hotel Door 5
		DRYER = { id = 138634086098479, volume = 0.5, range = 50, trim = { 0, 2.5 } }, -- user: Vortice Hand Dryer SFX
		SOAP = { id = 9126073001, volume = 0.45, range = 30 }, -- PSE Synth Sparkle Bell Ding (verified 10-18)
		KNOCK = { id = 9120918417, volume = 0.7, range = 40 }, -- PSE Wood Knock On Door 3 (verified 10-18)
		MURMUR = { id = 9117303408, volume = 0.16, range = 16, near = 3 }, -- PSE Phone Operator Voices 2, looped
	},
}

-- the bathroom's clips and their alternates on the soundboard
do
	local BANK = Config.SOUND_BANK
	local BOARD = Config.SOUND_BOARD
	local rows = {
		{ "DRYER", { "A", 138634086098479, 9, 0.5, "user: Vortice Hand Dryer SFX (in use trimmed to 2.5 s)" },
			{ "B", 9116247468, 14, 0.4, "PSE: Leaf Blower 3" },
			{ "C", 110306510816849, 7, 0.5, "user: Xlerator hand dryer sound" } },
		{ "MURMUR", { "A", 9117303408, 9, 0.3, "PSE: Phone Operator Voices Enter Number 2 (looped, quiet, in the stall)" },
			{ "B", 9117303644, 10, 0.3, "PSE: Phone Operator Voices Enter Number 3" },
			{ "C", 9119995134, 36, 0.3, "PSE: Theater Walla 2" } },
		{ "DOOR", { "A", 9114829600, 2, 0.5, "PSE: Hotel Door 4 (the locked rattle)" },
			{ "B", 9116720917, 3, 0.5, "PSE: Metal Latch 9" },
			{ "C", 9114881909, 3, 0.5, "PSE: Iron Door Latch 5" } },
		{ "DOOR_SHUT", { "A", 9114829386, 2, 0.45, "PSE: Hotel Door 5" } },
		{ "KNOCK", { "A", 9120918417, 2, 0.7, "PSE: Wood Knock On Wooden Door 3" },
			{ "B", 9120918534, 2, 0.7, "PSE: Wood Knock On Wooden Door 6" } },
		{ "SOAP", { "A", 9126073001, 1.16, 0.45, "PSE: Synth Sparkle Bell Ding" },
			{ "B", 9125986205, 18, 0.4, "PSE: Sparkle Tone Constant Shimmer" },
			{ "C", 117011707307950, 1, 0.5, "user: Glitter Sparkle Magic Sound" } },
	}
	if typeof(BANK) == "table" and typeof(BOARD) == "table" then
		for _, row in ipairs(rows) do
			for i = 2, #row do
				local o = row[i]
				local name = ("BATHROOM_%s · option %s"):format(row[1], o[1])
				if BANK[name] == nil then
					BANK[name] = { id = o[2], length = o[3], volume = o[4],
						where = ("AUDITION BATHROOM_%s: %s%s"):format(row[1], o[5], if o[1] == "A" then " (IN USE)" else " (alternate)") }
					table.insert(BOARD, name)
				end
			end
		end
	end
end

end
