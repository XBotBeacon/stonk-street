--!strict
--[[
	InteractDefs — the shared vocabulary of "the funny stuff".

	The interactables are the one system where the server and the client each
	own half of the same object. The server owns truth (who may touch what, how
	much was counted, whether the ball went in) and the client owns spectacle
	(bills fluttering, confetti, the digits climbing). Those two halves have to
	agree on names, and this is the only place those names are written down.

	Three things live here and nothing else:

	  1. IDs and effect names. If the server fires an effect string the client
	     has never heard of, nothing happens and nobody finds out for a week.
	     Both sides index this table instead of typing string literals.

	  2. Prompt copy and reach. The prompt distance the client renders and the
	     distance the server validates against MUST come from one number, or
	     you get a prompt you can press and a server that says no. The server
	     adds REACH_SLACK on top for latency; that slack is deliberate and is
	     the only place a player gets the benefit of the doubt.

	  3. bestFace(). Copied in spirit from WallDisplays: the imported meshes
	     carry a baked rotation, so a screen's big flat face is usually Top or
	     Right in part-local terms. Picking a SurfaceGui face by DIRECTION put
	     the quota board's GUI on a 0.1-stud edge and it rendered black
	     (ISSUES.md). Pick by largest outward-facing AREA instead.

	There is no state in this file and it never reaches into Workspace. It is
	required by both the server service and the client controller.
]]

local Config = require(script.Parent.Config)

local InteractDefs = {}

-- ─────────────────────────────────────────────────────────────────────
-- IDENTITY
-- The tag is how the server tells the client "this instance is a toy".
-- Find-or-build means the client cannot know in advance whether it is
-- looking at a real imported mesh or a placeholder made of Parts, so it
-- never looks up props by name — it only ever reacts to the tag.
-- ─────────────────────────────────────────────────────────────────────
InteractDefs.TAG            = "BS_Interact"
InteractDefs.ATTR_KIND      = "BSKind"        -- which interactable this is
InteractDefs.ATTR_SLOT      = "BSSlot"        -- which instance of it (desk 1..4)
InteractDefs.ATTR_PLACEHOLDER = "BSPlaceholder" -- true = built from Parts tonight
InteractDefs.ATTR_PROMPT_PART = "BSPromptPart"  -- name of the child to hang the prompt on

-- Interactable ids. These strings cross the remote, so they are short and
-- they never change once a client is running.
InteractDefs.ID = {
	MONEY_GUN    = "MONEY_GUN",
	CASH_COUNTER = "CASH_COUNTER",
	NEWSPAPER    = "NEWSPAPER",
	HOOP         = "HOOP",
	HOOP_BALL    = "HOOP_BALL",
	HOOP_BOARD   = "HOOP_BOARD",   -- the streak board: renders, never requests
	SHREDDER     = "SHREDDER",
	DESK_FLIP    = "DESK_FLIP",
	VENDING      = "VENDING",
	SNACK        = "SNACK",
	CIGAR        = "CIGAR",
	CHAMPAGNE    = "CHAMPAGNE",
	PHONE_SLAM   = "PHONE_SLAM",
	BULL_RUB     = "BULL_RUB",
	PUTT         = "PUTT",         -- PUTT (2026-10-15): the putting green at its owner's desk
	-- MINI GOLF (2026-10-16): THE BACK NINE (Services/Golf, client/GolfShot)
	GOLF         = "GOLF",         -- the rack (THE PRO SHOP): TAKE A PUTTER; every golf act rides on this kind
	GOLF_BALL    = "GOLF_BALL",    -- your own ball on the course: PUTT (only its owner sees the prompt)
	TOSS         = "TOSS",         -- PAPER TOSS (2026-10-22): THE MEMO DESK (TAKE A MEMO); every toss act rides on this kind
}

-- Effect names carried by InteractEffect. One per visible thing that happens.
InteractDefs.FX = {
	MONEY_SHOT    = "MONEY_SHOT",     -- a burst of bills left a muzzle
	COUNT_BEGIN   = "COUNT_BEGIN",    -- the counter started on a bundle
	COUNT_DONE    = "COUNT_DONE",     -- the counter finished; here is the true total
	COUNT_SYNC    = "COUNT_SYNC",     -- late joiner / correction
	PAPER_OPEN    = "PAPER_OPEN",     -- somebody raised the newspaper
	PAPER_PAGE    = "PAPER_PAGE",     -- page turned
	PAPER_CLOSE   = "PAPER_CLOSE",
	PAPER_NEWS    = "PAPER_NEWS",     -- fresh headlines pushed to an open paper
	HOOP_SCORE    = "HOOP_SCORE",     -- it went in
	HOOP_STREAK   = "HOOP_STREAK",    -- streak value changed (incl. reset to 0)
	HOOP_SHOT     = "HOOP_SHOT",      -- HOOP v2 (2026-10-14): a shot left a hand; every client flies the same arc
	HOOP_NOPE     = "HOOP_NOPE",      -- HOOP v2: the shooter only: no shot ("far" / "sight"), the ball stays in hand
	SHRED         = "SHRED",          -- confetti, and a little less Heat
	DESK_FLIP     = "DESK_FLIP",
	DESK_RESET    = "DESK_RESET",
	VEND          = "VEND",
	SNACK_EAT     = "SNACK_EAT",
	CIGAR_PUFF    = "CIGAR_PUFF",
	CHAMPAGNE     = "CHAMPAGNE",
	PHONE_SLAM    = "PHONE_SLAM",
	BULL_RUB      = "BULL_RUB",
	DENIED        = "DENIED",         -- server said no; a small local nudge only
	MONEY_RAIN    = "MONEY_RAIN",     -- M1 (2026-10-05): MAKE IT RAIN, one note at each point, buyer's face
	-- PUTT (2026-10-15): the desk putt (Services/Putt, client/PuttShot)
	PUTT_READY    = "PUTT_READY",     -- the putter only: you are over the ball, the meter is yours
	PUTT_NOPE     = "PUTT_NOPE",      -- the putter only: not now ("rolling" / "busy")
	PUTT_ROLL     = "PUTT_ROLL",      -- everyone: the ball rolls; every client draws the same path
	PUTT_SCORE    = "PUTT_SCORE",     -- everyone: it dropped (the streak, the luck)
	-- MINI GOLF (2026-10-16): THE BACK NINE (Services/Golf, client/GolfShot)
	GOLF_READY    = "GOLF_READY",     -- the golfer only: you are over your ball, aim and power are yours
	GOLF_NOPE     = "GOLF_NOPE",      -- the golfer only: not now (why = "far" / "rolling" / "full" / ...)
	GOLF_STROKE   = "GOLF_STROKE",    -- everyone: a stroke; every client rolls a copy along the samples
	GOLF_HOLED    = "GOLF_HOLED",     -- everyone: a hole finished (holed, or the mulligan at the cap)
	GOLF_ROUND    = "GOLF_ROUND",     -- everyone: a round finished (the round card, the board)
	GOLF_QUIT     = "GOLF_QUIT",      -- everyone: a round abandoned (the ball goes)
	-- PAPER TOSS (2026-10-22): Services/PaperToss, client/PaperToss
	TOSS_THROW    = "TOSS_THROW",     -- everyone: a memo left a hand; every client flies the same arc
	TOSS_NOPE     = "TOSS_NOPE",      -- the thrower only: no toss (why = "far" / "sight" / "closed" / ...)
	TOSS_SCORE    = "TOSS_SCORE",     -- the thrower only: it landed (the streak, the luck banked)
}

-- ─────────────────────────────────────────────────────────────────────
-- PROMPTS
-- Deadpan copy. The situation is the joke (DESIGN_SYSTEM §8) — the prompt
-- is just a label on a machine. Never "Wanna flip a desk, champ?".
-- ─────────────────────────────────────────────────────────────────────
export type PromptSpec = {
	action: string,
	object: string,
	dist: number,
	hold: number,
	key: Enum.KeyCode?,
	ownerOnly: string?, -- MINI GOLF (2026-10-16): the prompt shows only for the player named in this attribute
}

InteractDefs.PROMPTS = {
	[InteractDefs.ID.CASH_COUNTER] = { action = "FEED THE BUNDLE", object = "CASH COUNTER",  dist = 9,  hold = 0 },
	[InteractDefs.ID.NEWSPAPER]    = { action = "SIT DOWN",        object = "",              dist = 8,  hold = 0 },
	[InteractDefs.ID.HOOP]         = { action = "TAKE A BALL",     object = "",              dist = 12, hold = 0 },
	[InteractDefs.ID.HOOP_BALL]    = { action = "PICK UP",         object = "",              dist = 8,  hold = 0 },
	[InteractDefs.ID.SHREDDER]     = { action = "SHRED THE PAPERWORK", object = "SHREDDER",  dist = 8,  hold = 0.35 },
	[InteractDefs.ID.DESK_FLIP]    = { action = "FLIP THE DESK",   object = "",              dist = 10, hold = 0.45 },
	-- 2026-10-11: the machine's one prompt opens its menu (Purchases.client
	-- builds it, not Interact.client); dist is still what _vend checks
	[InteractDefs.ID.VENDING]      = { action = "BROWSE",          object = "VENDING MACHINE", dist = 9, hold = 0 },
	[InteractDefs.ID.SNACK]        = { action = "EAT IT",          object = "",              dist = 7,  hold = 0 },
	[InteractDefs.ID.PHONE_SLAM]   = { action = "SLAM THE PHONE",  object = "",              dist = 9,  hold = 0 },
	[InteractDefs.ID.BULL_RUB]     = { action = "RUB THE BULL",    object = "",              dist = 9,  hold = 0 },
	[InteractDefs.ID.PUTT]         = { action = "PUTT",            object = "",              dist = 6,  hold = 0 }, -- PUTT (2026-10-15)
	-- MINI GOLF (2026-10-16): the rack, and your own ball (only you see its prompt)
	[InteractDefs.ID.GOLF]         = { action = "TAKE A PUTTER",   object = "THE PRO SHOP",  dist = 6,  hold = 0 },
	[InteractDefs.ID.GOLF_BALL]    = { action = "PUTT",            object = "",              dist = 5,  hold = 0, ownerOnly = "BSGolfOwner" },
	[InteractDefs.ID.TOSS]         = { action = "TAKE A MEMO",     object = "THE MEMO DESK", dist = 7,  hold = 0 }, -- PAPER TOSS (2026-10-22)
} :: { [string]: PromptSpec }

-- Prompt copy the desk swaps to after you have just been liquidated. Same
-- action, louder. The client owns this swap; it is pure presentation.
InteractDefs.DESK_RAGE_ACTION = "FLIP THE DESK"
InteractDefs.DESK_RAGE_WINDOW = 22   -- seconds after a liquidation the desk stays hot

--[[
	PC OR FLIP, BY WHERE YOU LOOK (2026-10-11). At a desk, "Your PC" and
	FLIP THE DESK are both on E, and ProximityPrompts are OnePerButton, so
	Roblox showed whichever it picked: the owner had to look at the ceiling
	to get her PC. Her rule: 0 deg is straight ahead; from the knob (-25 by
	default) up to 90 is the PC, anything below it (looking down at the
	desk top) is the flip. The boundary itself is the PC: the PC wins ties.

	Pure, so it is tested (Tests/DeskPrompt) and TradingTerminal.client is
	only the wiring. A NaN pitch (a camera with no look) is the PC, the
	harmless one. The threshold is Config.DESK_LOOK_DOWN_DEG.
]]
function InteractDefs.deskPromptFor(pitchDeg: number, threshold: number?): string
	local th = tonumber(threshold) or tonumber((Config :: any).DESK_LOOK_DOWN_DEG) or -25
	if typeof(pitchDeg) ~= "number" or pitchDeg ~= pitchDeg then return "PC" end
	-- 2026-10-11: a hair of slack so the tie really is the PC's: a camera
	-- pitched to exactly -25 reads back as -25.0000001 through asin.
	return if pitchDeg < th - 1e-4 then "FLIP" else "PC"
end

-- A look vector's pitch in degrees: 0 level, +90 straight up, -90 down.
function InteractDefs.pitchOf(look: Vector3): number
	local m = look.Magnitude
	if m < 1e-6 or m ~= m then return 0 end
	return math.deg(math.asin(math.clamp(look.Y / m, -1, 1)))
end

-- Latency slack the SERVER adds on top of a prompt's own distance before it
-- rejects a request. A player who legitimately pressed E while walking away
-- should not be told no because a packet took 200ms.
InteractDefs.REACH_SLACK = 7

-- Anti-spam. A client may not exceed this many InteractRequests per second
-- regardless of what it is asking for. Cooldowns are per-interactable on top.
InteractDefs.REQUEST_BUDGET = 25
InteractDefs.REQUEST_REFILL = 12   -- tokens restored per second

-- ─────────────────────────────────────────────────────────────────────
-- COOLDOWNS  (per player, per interactable)
-- Anything not listed here is uncooled. Config.INTERACT owns the numbers
-- that are design decisions; these are anti-spam floors, which is why they
-- live with the anti-spam budget rather than in the tuning file.
-- TODO(config): Config.INTERACT has no COOLDOWN for the counter, vending,
-- phone, bull or hoop dispenser. These are the spam floors used tonight.
-- ─────────────────────────────────────────────────────────────────────
InteractDefs.COOLDOWN = {
	[InteractDefs.ID.CASH_COUNTER] = 0.75,
	[InteractDefs.ID.VENDING]      = 1.50,
	[InteractDefs.ID.PHONE_SLAM]   = 0.90,
	[InteractDefs.ID.BULL_RUB]     = 1.20,
	[InteractDefs.ID.HOOP]         = 1.00,
	[InteractDefs.ID.HOOP_BALL]    = 0.40,
	[InteractDefs.ID.PUTT]         = 0.40,   -- PUTT (2026-10-15): stepping up to the ball; the putt has its own floor
	[InteractDefs.ID.GOLF]         = 1.00,   -- MINI GOLF (2026-10-16): the rack; strokes have their own floor
	[InteractDefs.ID.GOLF_BALL]    = 0.30,   -- MINI GOLF (2026-10-16): stepping up to your ball
	[InteractDefs.ID.TOSS]         = 1.00,   -- PAPER TOSS (2026-10-22): the memo stack; tosses have their own floor
	[InteractDefs.ID.NEWSPAPER]    = 0.60,
	[InteractDefs.ID.SNACK]        = 0.30,
	[InteractDefs.ID.SHREDDER]     = Config.INTERACT.SHREDDER.SHRED_TIME,
	[InteractDefs.ID.DESK_FLIP]    = Config.INTERACT.DESK_FLIP.COOLDOWN,
	[InteractDefs.ID.CIGAR]        = Config.INTERACT.CIGAR.PUFF_TIME,
	[InteractDefs.ID.CHAMPAGNE]    = Config.INTERACT.CHAMPAGNE.SPRAY_TIME,
}

-- ─────────────────────────────────────────────────────────────────────
-- HARD CAPS on anything that spawns a Part.
-- Four players spamming every prop at once is the design load, not the
-- worst case. Each of these is a POOL SIZE, not a spawn allowance: when the
-- pool is full the oldest entry is recycled, so the part count is flat
-- forever no matter how long the trigger is held.
-- ─────────────────────────────────────────────────────────────────────
InteractDefs.CAPS = {
	BILLS        = Config.INTERACT.MONEY_GUN.MAX_BILLS,  -- 220, client-local pool
	CONFETTI     = 160,   -- TODO(config): Config.INTERACT.SHREDDER.CONFETTI is per-shred (26)
	COUNT_BILLS  = 10,    -- loose notes flicking through the counter, per machine
	CORKS        = 8,
	BALLS        = 4,     -- live physics basketballs on the whole server (unused since HOOP v2, 2026-10-14: no physics balls)
	SNACKS       = 8,
	DOCUMENTS    = 4,     -- sheets in transit into shredders
}

-- ─────────────────────────────────────────────────────────────────────
-- PLACEHOLDER GEOMETRY
-- Scale sanity, all measured against the 6.60-stud player (DESIGN_SYSTEM §7).
-- Most past mistakes in this project were scale mistakes, so every size that
-- a placeholder uses is written here with its percentage rather than being
-- guessed at the call site.
-- ─────────────────────────────────────────────────────────────────────
InteractDefs.PLAYER_HEIGHT = 6.60

InteractDefs.SIZE = {
	-- FLEX money gun. A chunky toy blaster: ~1.7 studs long = 26% of a player.
	GUN_GRIP    = Vector3.new(0.34, 0.86, 0.42),
	GUN_BODY    = Vector3.new(0.42, 0.52, 1.50),
	GUN_HOPPER  = Vector3.new(0.86, 0.66, 0.30),

	-- A Stonk Street note. A real banknote is 0.58 x 0.24 studs, which is
	-- invisible in flight, so the fictional currency is deliberately oversized
	-- to ~11% of player height. DESIGN §10a: the money is visibly not real.
	--
	-- The ratio MUST match the artwork or the decal stretches. The art is
	-- 512 x 240 = 2.13:1; this part was 0.78 x 0.30 = 2.6:1 and carried a
	-- comment claiming that was the artwork's ratio. It never was — every note
	-- the money gun has ever fired has been squashed by 18% along its length.
	BILL        = Vector3.new(0.78, 0.02, 0.366),  -- 2.13:1, matching bill_100.png
	CONFETTI    = Vector3.new(0.18, 0.02, 0.09),

	-- Open broadsheet: 2.2 x 1.6 studs = 24% of a player. Held two-handed.
	PAPER_PAGE  = Vector3.new(2.20, 1.60, 0.03),

	-- A4 sheet, 0.80 x 1.10 studs.
	DOCUMENT    = Vector3.new(0.80, 1.10, 0.02),

	-- Matches the BBH_Ball mesh already in the hoop model (0.84 studs = a
	-- real 24cm basketball at this project's 1 stud = 0.27m).
	BALL        = 0.84,

	-- Wall scoreboard beside the hoop: 6 x 3 studs = 45% of a player tall.
	STREAK_BOARD = Vector3.new(6.0, 3.0, 0.25),

	-- Vending snack packet: 0.70 x 0.90 = 14% of a player.
	SNACK       = Vector3.new(0.70, 0.90, 0.18),

	-- Cigar 0.58 long (a real 15cm cigar), champagne magnum 1.30 tall (20%).
	CIGAR       = Vector3.new(0.12, 0.12, 0.58),
	BOTTLE_BODY = Vector3.new(0.36, 0.90, 0.36),
	BOTTLE_NECK = Vector3.new(0.16, 0.44, 0.16),
	CORK        = Vector3.new(0.14, 0.18, 0.14),
}

-- The office palette (assets/blender/lib/bs.py PALETTE, via DESIGN_SYSTEM §2).
-- Placeholders use it so a Part-built stand-in still reads as the same room,
-- and so the later geometry pass is a swap rather than a repaint.
InteractDefs.COLOR = {
	beige       = Color3.fromRGB(224, 218, 202),
	cream       = Color3.fromRGB(232, 226, 213),
	beige_dark  = Color3.fromRGB(203, 196, 180),
	dark        = Color3.fromRGB(58, 62, 70),
	darker      = Color3.fromRGB(32, 35, 42),
	metal       = Color3.fromRGB(176, 182, 190),
	teal        = Color3.fromRGB(63, 168, 184),
	white       = Color3.fromRGB(245, 245, 242),
	gold        = Color3.fromRGB(212, 175, 55),
	brass       = Color3.fromRGB(180, 141, 69),
	orange      = Color3.fromRGB(230, 113, 35),
	money_green = Color3.fromRGB(71, 115, 81),
	navy        = Color3.fromRGB(38, 50, 74),
	red         = Color3.fromRGB(205, 50, 45),
}

-- ─────────────────────────────────────────────────────────────────────
-- SOUND
-- No custom audio has been uploaded for this project yet, so everything
-- here is an ENGINE BUILT-IN (rbxasset://sounds/...). Those ship inside the
-- client, so they always load, never 404 and never need moderation — which
-- matters more tonight than them being the right sound.
-- TODO(config): real audio ids belong in Config (or a Sounds module) once
-- somebody uploads them. Every play call is wrapped so a dead id is silent
-- rather than an error.
-- ─────────────────────────────────────────────────────────────────────
--[[
	Sounds.

	The `rbxasset://` entries are engine built-ins: always available, never
	moderated, and serviceable rather than good. Four have been upgraded to
	real library audio, and those four ids were each LOADED AND CONFIRMED TO
	PLAY in this place before being written down — Roblox's audio privacy rules
	silently block a lot of third-party audio inside someone else's experience,
	so an unverified id is worse than the built-in it replaced. Verify the same
	way before adding any more.

	Deliberately NOT here: the elevator ding. It lives in `Config.SOUNDS` and is
	played only by ArrestStaging, because docs/DESIGN_SYSTEM.md §6 requires that
	it never play for any other reason. Do not add it to this table.
]]
InteractDefs.SOUNDS = {
	-- upgraded, verified
	RIFFLE   = "rbxassetid://9114409576",   -- File Folder Movement 5 (Pro Sound Effects)
	PAPER    = "rbxassetid://9118834542",   -- Scrapbook Open 1 — the newspaper page turn
	THUD     = "rbxassetid://9113437465",   -- Big Thuds Wall Impact 1 — dull, no musical sting
	LAND     = "rbxassetid://9113437538",   -- Big Thuds Wall Impact 2 — the desk landing

	-- the toys. All four verified loading in this place, with their measured
	-- lengths, because a dead id is silent and silence reads as "not
	-- implemented yet" rather than as a bug.
	PFFT     = "rbxassetid://9113044829",   -- Aerosol Spray 11, 0.34s — one money-gun shot
	RIFFLE_L = "rbxassetid://9113044461",   -- Aerosol Spray 7, 0.46s — the paper layer under it
	CORK     = "rbxassetid://9119210557",   -- Sliding Tube Doinks 28, 0.66s — airy suction pop
	FIZZ     = "rbxassetid://9113045715",   -- Aerosol Spray Can 4, 2.34s — the foam behind the cork

	-- still engine built-ins; no verified library equivalent was found
	PING     = "rbxasset://sounds/electronicpingshort.wav",
	CLICK    = "rbxasset://sounds/switch.wav",
	POP      = "rbxasset://sounds/action_jump.mp3",
}

-- ─────────────────────────────────────────────────────────────────────
-- NEWSPAPER
-- The masthead is fixed; the headlines are NOT. They come from the live news
-- service through Interactables:setHeadlineProvider(). That is the entire
-- joke: it is a real information channel that happens to be in a toilet
-- stall, so reading it on the loo is a genuine (if undignified) edge.
-- This fallback is what you see when nothing has been wired yet.
-- ─────────────────────────────────────────────────────────────────────
InteractDefs.PAPER_MASTHEAD = "THE STONK STREET JOURNAL"
InteractDefs.PAPER_FALLBACK = {
	"NO WIRE FEED — PRESSES IDLE",
	"MARKET OPENS SHORTLY",
	"NOTHING HAS HAPPENED YET TODAY",
	"EDITION PRINTED BEFORE THE NEWS ARRIVED",
	"SEE THE TELEVISION ON THE WEST WALL",
}

-- ─────────────────────────────────────────────────────────────────────
-- FACE PICKING  (ISSUES.md: "Quota board rendered black")
--
-- A SurfaceGui has to go on the face with the largest OUTWARD-FACING AREA,
-- not the face that happens to point the right way. The imported MeshParts
-- carry a baked rotation from the FBX axis conversion, so a screen's big flat
-- face is frequently Top or Right in part-local terms. Choosing by direction
-- alone put the quota board's GUI on a 0.1-stud edge and it rendered black.
--
-- `away` is the direction the screen should be readable FROM. Callers pass
-- it explicitly where they know it (a machine's operator side) and omit it
-- where the part's offset from its model's pivot is a good enough guess.
-- ─────────────────────────────────────────────────────────────────────
local FACES = {
	Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Top,
	Enum.NormalId.Bottom, Enum.NormalId.Left, Enum.NormalId.Right,
}

local function faceArea(size: Vector3, f: Enum.NormalId): number
	if f == Enum.NormalId.Front or f == Enum.NormalId.Back then return size.X * size.Y end
	if f == Enum.NormalId.Top or f == Enum.NormalId.Bottom then return size.X * size.Z end
	return size.Z * size.Y
end

function InteractDefs.bestFace(part: BasePart, away: Vector3?): Enum.NormalId
	local dir = away
	if not dir or dir.Magnitude < 0.05 then
		local model = part:FindFirstAncestorOfClass("Model")
		local centre = model and model:GetPivot().Position or part.Position
		dir = part.Position - centre
	end
	local d = dir :: Vector3
	if d.Magnitude < 0.05 then
		d = part.CFrame.LookVector * -1
	end
	if d.Magnitude < 0.05 then
		return Enum.NormalId.Front
	end
	d = d.Unit

	local best, bestScore = Enum.NormalId.Front, -math.huge
	for _, f in ipairs(FACES) do
		local n = part.CFrame:VectorToWorldSpace(Vector3.FromNormalId(f))
		local dot = n:Dot(d)
		if dot > 0.2 then
			-- area dominates; alignment only breaks ties between big faces
			local score = faceArea(part.Size, f) * (0.35 + dot)
			if score > bestScore then
				bestScore, best = score, f
			end
		end
	end
	return best
end

-- Everything the server may be asked to do, as a set, so a malformed or
-- hostile request is rejected by lookup instead of by a chain of ifs.
local KNOWN: { [string]: boolean } = {}
for _, id in pairs(InteractDefs.ID) do
	KNOWN[id] = true
end

function InteractDefs.isKind(s: any): boolean
	return typeof(s) == "string" and KNOWN[s] == true
end

-- ─────────────────────────────────────────────────────────────────────
-- THE SHOT, v2 (HOOP v2, 2026-10-14; docs/BASKETBALL_REDESIGN_2026-10-14.md).
-- The 2026-10-11 launch formula (hoopPower / hoopDirection: a camera aim
-- and a physics ball) went with the physics ball. A shot is now a timed
-- hold, a server roll and a scripted arc, and all of it is pure functions
-- here, so the server, every client and the Hoop suite compute the same:
--
--   hoopGreenHalf(dist)              the green window's half-width, seconds
--   hoopGreenAt()                    the hold that hits the green's middle
--   hoopGrade(held, dist)            PERFECT / GOOD / EARLY / LATE + the error
--   hoopOutcome(held, dist, roll)    SWISH / RIM_IN / RIM_OUT / AIRBALL + side
--   hoopHold(claimed, served)        the hold the server believes
--   hoopPick(feet, rims, sight)      the rim a shot goes to
--   hoopArc(from, rim, outcome, side, seed, opts)   the flight, by time
--
-- Every number is Config.INTERACT.HOOP.SHOT (ConfigLate).
-- ─────────────────────────────────────────────────────────────────────
local function shotCfg(): any
	return (Config.INTERACT.HOOP :: any).SHOT or {}
end

local function finite(n: any): boolean
	return typeof(n) == "number" and n == n and n < math.huge and n > -math.huge
end

local function finiteVec(v: any): boolean
	return typeof(v) == "Vector3" and finite(v.X) and finite(v.Y) and finite(v.Z) and v.Magnitude < 1e5
end

--[[
	(2026-10-21) DEEP SHOTS. The owner: past the old 48-stud MAX_RANGE a shot
	was refused (TOO FAR). Now it happens, with the windows shrinking to
	"super duper small" (still possible). From MAX_RANGE to DEEP_RANGE the
	green's half-width goes from what it is at MAX_RANGE down to
	GREEN_HALF_DEEP, GOOD_MULT down to GOOD_MULT_DEEP and a GOOD release's
	make chance down to GOOD_MAKE_DEEP. DEEP_RANGE is the hard cap (the
	room); a clear look at the rim is still required. Inside MAX_RANGE
	nothing changed. `hoopDeepK(dist)` is 0 inside MAX_RANGE, 1 at DEEP_RANGE.
]]
function InteractDefs.hoopHardRange(): number
	local S = shotCfg()
	local maxR = S.MAX_RANGE or 48
	local deepR = tonumber(S.DEEP_RANGE)
	return if deepR and deepR > maxR then deepR else maxR
end

function InteractDefs.hoopDeepK(dist: number): number
	local S = shotCfg()
	local maxR = S.MAX_RANGE or 48
	local hard = InteractDefs.hoopHardRange()
	if hard <= maxR or not finite(dist) or dist <= maxR then return 0 end
	return math.clamp((dist - maxR) / (hard - maxR), 0, 1)
end

function InteractDefs.hoopGreenHalf(dist: number): number
	local S = shotCfg()
	local near, far = S.NEAR_DIST or 8, S.FAR_DIST or 40
	local d = if finite(dist) then dist else far
	local k = math.clamp((d - near) / math.max(far - near, 1e-3), 0, 1)
	local a, b = S.GREEN_HALF_NEAR or 0.075, S.GREEN_HALF_FAR or 0.03
	local half = a + (b - a) * k
	-- (2026-10-21) past MAX_RANGE: down to GREEN_HALF_DEEP at DEEP_RANGE
	local kd = InteractDefs.hoopDeepK(d)
	if kd > 0 then
		local deep = math.min(tonumber(S.GREEN_HALF_DEEP) or 0.008, half)
		half = half + (deep - half) * kd
	end
	return half
end

-- (2026-10-21): the white GOOD band's width as a multiple of the green's half,
-- GOOD_MULT inside MAX_RANGE, shrinking to GOOD_MULT_DEEP at DEEP_RANGE
function InteractDefs.hoopGoodMult(dist: number): number
	local S = shotCfg()
	local m = S.GOOD_MULT or 2.5
	local kd = InteractDefs.hoopDeepK(dist)
	if kd > 0 then
		local deep = math.max(math.min(tonumber(S.GOOD_MULT_DEEP) or 1.6, m), 1)
		m = m + (deep - m) * kd
	end
	return m
end

function InteractDefs.hoopGreenAt(): number
	local S = shotCfg()
	return (S.GREEN_AT or 0.8) * (S.METER_TIME or 0.85)
end

-- How a hold of `held` seconds from `dist` studs reads: "PERFECT" inside
-- the green, "GOOD" inside the white band, else "EARLY" / "LATE". Also the
-- signed error (held - the green's middle) and whether it was held to the
-- auto-release. A junk hold counts as zero (the earliest release there is).
function InteractDefs.hoopGrade(held: any, dist: number): (string, number, boolean)
	local S = shotCfg()
	local maxHold = (S.METER_TIME or 0.85) + (S.OVERHOLD or 0.25)
	local h = if finite(held) then math.clamp(held, 0, maxHold) else 0
	local e = h - InteractDefs.hoopGreenAt()
	if h >= maxHold - 1e-3 then return "LATE", e, true end
	local half = InteractDefs.hoopGreenHalf(dist)
	local ae = math.abs(e)
	if ae <= half then return "PERFECT", e, false end
	if ae <= half * InteractDefs.hoopGoodMult(dist) then return "GOOD", e, false end -- (2026-10-21) deep shots shrink it
	return (if e < 0 then "EARLY" else "LATE"), e, false
end

-- The server's roll. `roll` is one draw in 0..1 (junk counts as 1: a miss).
-- Returns the outcome, the side a miss goes ("short" for early, "long" for
-- late) and the grade. Green always swishes; good is a coin weighted by
-- distance (rim-in, else rim-out); outside good is the lucky rattle, else a
-- rim-out; past AIRBALL_ERR (or held to the auto-release) it is an airball.
function InteractDefs.hoopOutcome(held: any, dist: number, roll: any): (string, string, string)
	local S = shotCfg()
	local grade, e, over = InteractDefs.hoopGrade(held, dist)
	local side = if e < 0 then "short" else "long"
	local r = if finite(roll) then math.clamp(roll, 0, 1) else 1
	if over or math.abs(e) > (S.AIRBALL_ERR or 0.3) then return "AIRBALL", side, grade end
	if grade == "PERFECT" then
		local p = S.PERFECT_MAKE or 1
		if p >= 1 or r < p then return "SWISH", side, grade end
		return "RIM_OUT", side, grade
	end
	local chance = S.BAD_MAKE or 0.04
	if grade == "GOOD" then
		local near, far = S.NEAR_DIST or 8, S.FAR_DIST or 40
		local d = if finite(dist) then dist else far
		local k = math.clamp((d - near) / math.max(far - near, 1e-3), 0, 1)
		local a, b = S.GOOD_MAKE_NEAR or 0.7, S.GOOD_MAKE_FAR or 0.2
		chance = a + (b - a) * k
		-- (2026-10-21) a deep GOOD rattles in less and less
		local kd = InteractDefs.hoopDeepK(d)
		if kd > 0 then
			local deep = math.min(tonumber(S.GOOD_MAKE_DEEP) or 0.08, chance)
			chance = chance + (deep - chance) * kd
		end
	end
	if r < chance then return "RIM_IN", side, grade end
	return "RIM_OUT", side, grade
end

-- The hold the server believes. `served` is its own clock between the
-- "charge" and the "shoot" packets (true, but carrying network jitter);
-- `claimed` is the client's own measure (smooth, but the client's word).
-- The claim is taken only within HOLD_SLACK of the served time, so a forged
-- PERFECT still needs a real hold of about the right length. Clamped to
-- 0..METER_TIME + OVERHOLD.
function InteractDefs.hoopHold(claimed: any, served: number): number
	local S = shotCfg()
	local maxHold = (S.METER_TIME or 0.85) + (S.OVERHOLD or 0.25)
	local h = if finite(served) then served else 0
	if finite(claimed) and math.abs(claimed - h) <= (S.HOLD_SLACK or 0.2) then h = claimed end
	return math.clamp(h, 0, maxHold)
end

-- Which rim a shot from `feet` goes to: the nearest one inside MAX_RANGE
-- (horizontal studs) that `sight(i)` says the shooter can see. The server
-- passes a raycast, the client the same raycast for its hint, the tests a
-- stub. Returns (index, distance), or (nil, the nearest distance, why):
-- "far" (nothing in range) or "sight" (in range, but no clear look).
function InteractDefs.hoopPick(feet: any, rims: { Vector3 }, sight: ((number) -> boolean)?): (number?, number, string?)
	if not finiteVec(feet) then return nil, math.huge, "far" end
	-- (2026-10-21): the hard cap is DEEP_RANGE (the room); past MAX_RANGE a
	-- shot is a DEEP one (hoopDeepK), no longer refused
	local range = InteractDefs.hoopHardRange()
	local order: { { i: number, d: number } } = {}
	for i, r in ipairs(rims) do
		if finiteVec(r) then
			table.insert(order, { i = i, d = Vector3.new(r.X - feet.X, 0, r.Z - feet.Z).Magnitude })
		end
	end
	table.sort(order, function(a, b) return a.d < b.d end)
	local nearest = if order[1] then order[1].d else math.huge
	local inRange = false
	for _, o in ipairs(order) do
		if o.d > range then break end
		inRange = true
		if not sight or sight(o.i) then return o.i, o.d, nil end
	end
	return nil, nearest, if inRange then "sight" else "far"
end

-- ── the scripted flight ──
export type HoopArc = {
	at: (number) -> Vector3,  -- where the ball is t seconds after it leaves the hand
	flight: number,           -- s, hand -> the rim / the lip / the board (an airball short: the floor)
	through: number?,         -- s, the ball's centre drops through the rim's centre (makes only)
	total: number,            -- s, until it comes to rest on the floor
	rest: Vector3,            -- where it comes to rest (the pass back starts here)
	apexY: number,            -- the top of the shot (world Y)
	events: { { t: number, kind: string, at: Vector3 } }, -- "rim" "board" "swish" "bounce"
}

-- HOOP v2 (2026-10-15): the ring and the board as MEASURED on the real mesh
-- in Play (BBH_Rim 1.80 x 0.18 x 1.80: the tube's centre line is 0.81 out
-- and the tube is 0.09 thick; the board's front, BBH_BoardTrim, is 0.98
-- behind the rim's centre). The old LIP 0.62 put the ball's centre 0.31
-- from the tube's (it must be 0.51: ball + tube), so a rim shot sat INSIDE
-- the metal, and BOARD_BACK 0.70 put it 0.14 into the board. The server
-- measures its own hoop and sends ring / tube / board in HOOP_SHOT
-- (opts.ring, opts.tube, opts.board); these are the fallbacks.
local RING_R     = 0.81   -- studs, rim centre -> the tube's centre line
local TUBE_R     = 0.09   -- studs, the tube's radius
local BOARD_GAP  = 0.98   -- studs, rim centre -> the board's face
local LIP_IN     = 0.12   -- studs: a rim shot's ball sits this far inside the tube's line, on top of it
local NET_DROP   = 1.5    -- studs through the net
local FALL_G     = 110    -- studs/s², the scripted fall (slower than 196.2, so a drop reads)

-- A parabola from a (u = 0) to b (u = 1) whose top is `peakY` (or the
-- higher end, if that is higher). Horizontal motion is linear in u, so u
-- may run past 1 to keep falling along the same curve. Also returns the
-- top and the curvature, for solving where it meets the floor.
-- HOOP v2 (2026-10-15): `fall`, if given, is the most horizontal studs the
-- way down may take. Under this office's 12-stud ceiling a long shot's
-- apex is low, so a plain parabola came into the rim at 21° from 35 studs
-- and went through the front of the ring (measured: 0.34 from the tube's
-- centre, the ball + tube is 0.51). With `fall` the top moves toward b and
-- the two halves get their own curvature (they still meet level at the top).
local function lob(a: Vector3, b: Vector3, peakY: number, fall: number?): ((number) -> Vector3, number, number)
	local top = math.max(peakY, a.Y, b.Y)
	local ra = math.sqrt(math.max(top - a.Y, 0))
	local rb = math.sqrt(math.max(top - b.Y, 0))
	local us = if ra + rb > 1e-6 then ra / (ra + rb) else 0
	local span = Vector3.new(b.X - a.X, 0, b.Z - a.Z).Magnitude
	if fall and span > 1e-3 then us = math.clamp(math.max(us, 1 - fall / span), 0, 0.97) end
	local k = if us > 1e-6 then (top - a.Y) / (us * us) else (top - b.Y)
	local k2 = if us < 1 - 1e-6 then (top - b.Y) / ((1 - us) * (1 - us)) else k
	return function(u: number): Vector3
		local p = a:Lerp(b, u)
		local kk = if u <= us then k else k2
		return Vector3.new(p.X, top - kk * (u - us) * (u - us), p.Z)
	end, top, math.max(k, 1e-6)
end

local function fallTime(h: number): number
	return math.sqrt(2 * math.max(h, 0.05) / FALL_G)
end

local function yaw(v: Vector3, deg: number): Vector3
	return CFrame.Angles(0, math.rad(deg), 0):VectorToWorldSpace(v)
end

--[[
	The whole flight of one shot, as a function of time. `seed` picks the
	small things (which way a rim-out kicks, how wide an airball goes), so
	every client given the same packet draws the same ball. `opts`:
	ceilingY (the apex stays CEILING_CLEAR under it), floorY (the bounces),
	outward (the hoop's facing: rim -> away from the board), and (HOOP v2,
	2026-10-15) ring / tube / board: the measured ring's centre-line radius,
	its tube radius and the board face's distance behind the rim centre.
	Makes cross the rim centre at `through`: SWISH at the end of the main
	arc, RIM_IN after a hop on the lip. RIM_OUT hits the front lip (short)
	or the back lip (long) and kicks out into the room; AIRBALL passes
	AIRBALL_SHORT in front of the rim (short) or comes off the backboard
	(long). Every one ends in BOUNCES floor bounces.
]]
function InteractDefs.hoopArc(from: Vector3, rim: Vector3, outcome: string, side: string, seed: any, opts: any?): HoopArc
	local S = shotCfg()
	local o = opts or {}
	local rng = Random.new(math.floor(tonumber(seed) or 0) % 2147483647)
	local ballR = (InteractDefs.SIZE.BALL or 0.84) / 2

	local flat = Vector3.new(rim.X - from.X, 0, rim.Z - from.Z)
	local span = flat.Magnitude
	local fwd = if span > 0.05 then flat.Unit else Vector3.new(0, 0, -1)
	local out = -fwd
	if finiteVec(o.outward) then
		local w = o.outward :: Vector3
		w = Vector3.new(w.X, 0, w.Z)
		if w.Magnitude > 0.05 then out = w.Unit end
	end
	local across = out:Cross(Vector3.yAxis).Unit
	local floorY = if finite(o.floorY) then o.floorY else math.min(from.Y, rim.Y) - 4
	local restY = floorY + ballR

	local flight = math.clamp((S.FLIGHT_BASE or 0.55) + (S.FLIGHT_PER_STUD or 0.022) * span,
		S.FLIGHT_BASE or 0.55, S.FLIGHT_MAX or 1.4)
	local base = math.max(from.Y, rim.Y)
	local apexY = base + math.min((S.APEX_BASE or 3) + (S.APEX_PER_STUD or 0.18) * span, S.APEX_MAX or 9)
	if finite(o.ceilingY) then apexY = math.min(apexY, o.ceilingY - (S.CEILING_CLEAR or 1.2)) end
	apexY = math.max(apexY, base + 0.5)

	local segs: { { t0: number, t1: number, f: (number) -> Vector3 } } = {}
	local events: { { t: number, kind: string, at: Vector3 } } = {}
	local now = 0
	local function add(dur: number, f: (number) -> Vector3)
		local d = math.max(dur, 1e-3)
		table.insert(segs, { t0 = now, t1 = now + d, f = f })
		now += d
	end
	local function mark(kind: string, at: Vector3)
		table.insert(events, { t = now, kind = kind, at = at })
	end
	-- BOUNCES hops along `dir`, each lower, shorter and quicker than the last
	local function bounces(p: Vector3, dir: Vector3): Vector3
		local at = p
		local h, d, t = 1.4, 1.6, S.BOUNCE_T or 0.3
		for _ = 1, (S.BOUNCES or 2) do
			local land = at + dir * d
			add(t, (lob(at, land, restY + h)))
			mark("bounce", land)
			at = land
			h *= 0.45
			d *= 0.55
			t *= 0.6
		end
		return at
	end

	-- HOOP v2 (2026-10-15): the real ring and board (the server measures
	-- them; see RING_R), and the steepest-allowed way in: the main arc comes
	-- down at MIN_ENTRY degrees or steeper, so a make clears the front of
	-- the ring under a low ceiling, and a rim shot sits ON the tube
	-- (its centre ball + tube from the tube's centre line), not inside it.
	local ringR = if finite(o.ring) and o.ring > 0.2 then o.ring else RING_R
	local tubeR = if finite(o.tube) and o.tube >= 0 then o.tube else TUBE_R
	local boardGap = if finite(o.board) and o.board > ringR then o.board else BOARD_GAP
	local entry = math.tan(math.rad(math.clamp(S.MIN_ENTRY or 45, 10, 80)))
	local function fallTo(b: Vector3): number
		return 2 * math.max(apexY - b.Y, 0.05) / entry
	end
	local lipIn = math.min(LIP_IN, ballR + tubeR - 0.01)
	local lipR = ringR - lipIn
	local lipUp = math.sqrt(math.max((ballR + tubeR) ^ 2 - lipIn * lipIn, 0))

	local through: number? = nil
	local rest: Vector3 = rim
	local lipH = fwd * (if side == "short" then -lipR else lipR)
	-- the back of the ring is 0.08 off the board: a ball on the back lip is
	-- held off the board by its own radius, and sits on the tube there
	local intoBoard = lipH:Dot(-out)
	if intoBoard > boardGap - ballR then
		lipH -= -out * (intoBoard - (boardGap - ballR))
		local gap = math.max(ringR - lipH.Magnitude, 0)
		lipUp = math.sqrt(math.max((ballR + tubeR) ^ 2 - gap * gap, 0))
	end
	local lip = rim + lipH + Vector3.new(0, lipUp, 0)
	if outcome == "SWISH" or outcome == "RIM_IN" then
		if outcome == "SWISH" then
			add(flight, (lob(from, rim, apexY, fallTo(rim))))
		else
			add(flight, (lob(from, lip, apexY, fallTo(lip))))
			mark("rim", lip)
			add(S.RIM_POP_T or 0.28, (lob(lip, rim, lip.Y + (S.RIM_POP or 0.6))))
		end
		through = now
		mark("swish", rim)
		local below = rim - Vector3.new(0, NET_DROP, 0)
		add(S.SWISH_DROP_T or 0.22, function(u: number): Vector3
			return rim:Lerp(below, u * (0.6 + 0.4 * u))
		end)
		-- out of the net and back into the room (never on through the wall)
		local dir = yaw(out, rng:NextNumber(-30, 30))
		local land = Vector3.new(below.X, restY, below.Z) + dir * 0.4
		add(fallTime(below.Y - restY), (lob(below, land, below.Y)))
		mark("bounce", land)
		rest = bounces(land, dir)
	elseif outcome == "RIM_OUT" then
		add(flight, (lob(from, lip, apexY, fallTo(lip))))
		mark("rim", lip)
		local sgn = if rng:NextNumber() < 0.5 then -1 else 1
		local kick = yaw(out, sgn * rng:NextNumber(15, 65))
		local land = Vector3.new(lip.X, restY, lip.Z) + kick * (S.RIM_OUT_KICK or 3)
		-- (2026-10-15: off the BACK lip the ball crosses the ring on its way
		-- out, so it pops higher there; 0.9 went through the side of the ring)
		local pop = if side == "long" then 2.2 else 0.9
		add((S.RIM_OUT_T or 0.45) + fallTime(lip.Y - restY), (lob(lip, land, lip.Y + pop)))
		mark("bounce", land)
		rest = bounces(land, kick)
	elseif side == "long" then
		-- AIRBALL, late: off the backboard above the rim, back out into the room
		-- (2026-10-15: the ball's centre a ball's radius off the board's face,
		-- and high enough, 1.6 up, that the way back out clears the ring)
		local board = rim - out * (boardGap - ballR) + Vector3.new(0, 1.6, 0) + across * rng:NextNumber(-1, 1)
		add(flight, (lob(from, board, apexY, fallTo(board))))
		mark("board", board)
		local dir = yaw(out, rng:NextNumber(-35, 35))
		local land = Vector3.new(board.X, restY, board.Z) + dir * ((S.AIRBALL_SHORT or 2.5) + 1.5)
		add(0.25 + fallTime(board.Y - restY), (lob(board, land, board.Y + 0.8)))
		mark("bounce", land)
		rest = bounces(land, dir)
	else
		-- AIRBALL, early: one lob that comes down AIRBALL_SHORT in front of
		-- the rim, on the floor (it crosses rim height well short of it)
		local land = Vector3.new(rim.X, restY, rim.Z) - fwd * (S.AIRBALL_SHORT or 2.5)
			+ across * rng:NextNumber(-0.6, 0.6)
		add(flight + 0.6 * fallTime(rim.Y - restY), (lob(from, land, apexY)))
		mark("bounce", land)
		rest = bounces(land, fwd)
	end

	local total = now
	local function at(t: number): Vector3
		local tt = if finite(t) then math.clamp(t, 0, total) else 0
		for _, s in ipairs(segs) do
			if tt <= s.t1 then
				return s.f(math.clamp((tt - s.t0) / (s.t1 - s.t0), 0, 1))
			end
		end
		return segs[#segs].f(1)
	end

	return {
		at = at,
		flight = flight,
		through = through,
		total = total,
		rest = rest,
		apexY = apexY,
		events = events,
	}
end

-- Which tier a make from `dist` horizontal studs is (Config.INTERACT.HOOP.TIERS).
function InteractDefs.hoopTier(dist: number): (number, { max: number, label: string, say: string })
	local tiers = Config.INTERACT.HOOP.TIERS
	for i, row in ipairs(tiers) do
		if dist < row.max then return i, row end
	end
	return #tiers, tiers[#tiers]
end

-- ─────────────────────────────────────────────────────────────────────
-- THE PUTT (PUTT, 2026-10-15; docs/PUTT_2026-10-15.md). The owner: "golf
-- works in a similar way" to the basketball. The putting green at its
-- owner's desk takes a timed hold on the hoop's own meter, a server roll
-- and a scripted roll that every client draws the same:
--
--   puttGreenAt() / puttGreenHalf(dist)   the green band (tight for a long
--                                         putt, wide for a short one)
--   puttGrade(held, dist)                 PERFECT / GOOD / EARLY / LATE
--   puttOutcome(held, dist, roll)         IN / LIP_OUT / SHORT / LONG
--   puttHold(claimed, served)             the hold the server believes
--   puttTee(orig, cup, k)                 tee k (1 nearest .. #TEES the
--                                         green's own ball spot)
--   puttPath(tee, cup, outcome, seed, opts)   the roll, by time
--
-- Numbers: Config.INTERACT.PUTT (ConfigLate). The meter's timing (METER_TIME,
-- OVERHOLD, TAP_TIME, GREEN_AT, GOOD_MULT, HOLD_SLACK) is the hoop's unless
-- PUTT sets its own.
-- ─────────────────────────────────────────────────────────────────────
local function puttCfg(): any
	return (Config.INTERACT :: any).PUTT or {}
end

local function puttNum(key: string, fallback: number): number
	local v = puttCfg()[key]
	if finite(v) then return v end
	local h = shotCfg()[key]
	if finite(h) then return h end
	return fallback
end

-- (METER_TIME, OVERHOLD, TAP_TIME) of the putt's meter
function InteractDefs.puttMeter(): (number, number, number)
	return puttNum("METER_TIME", 0.85), puttNum("OVERHOLD", 0.25), puttNum("TAP_TIME", 0.12)
end

function InteractDefs.puttGoodMult(): number
	return puttNum("GOOD_MULT", 2.5)
end

function InteractDefs.puttGreenAt(): number
	return puttNum("GREEN_AT", 0.8) * puttNum("METER_TIME", 0.85)
end

function InteractDefs.puttGreenHalf(dist: number): number
	local P = puttCfg()
	local near, far = P.NEAR_DIST or 1, P.FAR_DIST or 2.3
	local d = if finite(dist) then dist else far
	local k = math.clamp((d - near) / math.max(far - near, 1e-3), 0, 1)
	local a, b = P.GREEN_HALF_NEAR or 0.1, P.GREEN_HALF_FAR or 0.04
	return a + (b - a) * k
end

function InteractDefs.puttGrade(held: any, dist: number): (string, number, boolean)
	local meterTime, overhold = InteractDefs.puttMeter()
	local maxHold = meterTime + overhold
	local h = if finite(held) then math.clamp(held, 0, maxHold) else 0
	local e = h - InteractDefs.puttGreenAt()
	if h >= maxHold - 1e-3 then return "LATE", e, true end
	local half = InteractDefs.puttGreenHalf(dist)
	local ae = math.abs(e)
	if ae <= half then return "PERFECT", e, false end
	if ae <= half * InteractDefs.puttGoodMult() then return "GOOD", e, false end
	return (if e < 0 then "EARLY" else "LATE"), e, false
end

-- The server's roll (`roll` one draw in 0..1; junk counts as 1, a miss).
-- Green always drops. Good drops on a coin weighted by distance, else it
-- lips out. Outside good: early is SHORT, late (or held to the end) LONG.
-- Returns (outcome, grade).
function InteractDefs.puttOutcome(held: any, dist: number, roll: any): (string, string)
	local P = puttCfg()
	local grade, e, over = InteractDefs.puttGrade(held, dist)
	if over then return "LONG", grade end
	if grade == "PERFECT" then return "IN", grade end
	if grade == "GOOD" then
		local r = if finite(roll) then math.clamp(roll, 0, 1) else 1
		local near, far = P.NEAR_DIST or 1, P.FAR_DIST or 2.3
		local d = if finite(dist) then dist else far
		local k = math.clamp((d - near) / math.max(far - near, 1e-3), 0, 1)
		local a, b = P.GOOD_MAKE_NEAR or 0.6, P.GOOD_MAKE_FAR or 0.25
		if r < a + (b - a) * k then return "IN", grade end
		return "LIP_OUT", grade
	end
	return (if e < 0 then "SHORT" else "LONG"), grade
end

-- The hold the server believes: the client's claim only within HOLD_SLACK
-- of the server's own time between "charge" and "putt" (as hoopHold).
function InteractDefs.puttHold(claimed: any, served: number): number
	local meterTime, overhold = InteractDefs.puttMeter()
	local h = if finite(served) then served else 0
	if finite(claimed) and math.abs(claimed - h) <= puttNum("HOLD_SLACK", 0.2) then h = claimed end
	return math.clamp(h, 0, meterTime + overhold)
end

-- Tee k on the line from the cup out to the green's own ball spot `orig`
-- (TEES are fractions of that distance; the last is the spot itself).
function InteractDefs.puttTee(orig: Vector3, cup: Vector3, k: number): Vector3
	local tees = puttCfg().TEES or { 0.45, 0.72, 1 }
	local i = math.clamp(math.floor(tonumber(k) or 1), 1, #tees)
	local frac = tonumber(tees[i]) or 1
	local flat = Vector3.new(orig.X - cup.X, 0, orig.Z - cup.Z)
	local p = Vector3.new(cup.X, orig.Y, cup.Z) + flat * frac
	return Vector3.new(p.X, orig.Y, p.Z)
end

-- the tee a desk's streak putts from: one further back for every make in a row
function InteractDefs.puttTeeFor(streak: number): number
	local tees = puttCfg().TEES or { 0.45, 0.72, 1 }
	return math.clamp(math.floor(tonumber(streak) or 0) + 1, 1, #tees)
end

-- studs -> feet, one decimal (1 stud = 0.27 m, InteractDefs.SIZE.BALL's scale)
function InteractDefs.puttFeet(studs: number): number
	local per = tonumber(puttCfg().FT_PER_STUD) or 0.886
	return math.floor((tonumber(studs) or 0) * per * 10 + 0.5) / 10
end

--[[
	(2026-10-16): the felt's height along the line. The mesh green is not
	flat: a ramp climbs 0.12 studs (nearly a ball) to a raised plateau round
	the cup, and a flat roll went through it. Services/Putt measures it once
	per green: surf = { from, step, ys }, ys[i] the felt's top at
	u = from - (i - 1) * step studs before the cup along `f` (negative past
	it). Returns the ball's centre Y over p, or nil with no profile (flat).
]]
function InteractDefs.puttSurfY(surf: any, cup: Vector3, f: Vector3, p: Vector3, ballR: number): number?
	if typeof(surf) ~= "table" or typeof(surf.ys) ~= "table" or #surf.ys < 2 then return nil end
	local from, step = surf.from, surf.step
	if not (finite(from) and finite(step) and step > 0) then return nil end
	local n = #surf.ys
	local u = Vector3.new(cup.X - p.X, 0, cup.Z - p.Z):Dot(f)
	local k = math.clamp((from - u) / step, 0, n - 1)
	local i = math.floor(k)
	local a, b = surf.ys[i + 1], surf.ys[math.min(i + 2, n)]
	if not (finite(a) and finite(b)) then return nil end
	return a + (b - a) * (k - i) + ballR
end

export type PuttPath = {
	at: (number) -> Vector3, -- where the ball is t seconds after the strike
	roll: number,            -- s, IN: over the cup; else until it stops on the felt (LONG: reaches the end)
	through: number?,        -- s, IN only: the ball is over the cup and drops
	total: number,           -- s, until it is at rest
	rest: Vector3,
	onGreen: number,         -- s, until this the ball is on the felt (LONG leaves it here)
	events: { { t: number, kind: string, at: Vector3 } }, -- "tap" "drop" "lip" "edge" "bounce" "stop"
}

--[[
	The whole roll of one putt, by time. `tee` is the ball's centre at rest
	on the felt; only `cup`'s X and Z count. `seed` picks the break (a small
	bow to one side) and where a miss ends, so every client draws the same
	ball. opts = { ballR, cupR, edge (studs from the cup's centre on to the
	far end of the felt, along the line), halfW (the felt's half-width about
	the line), floorY (the floor past the end), surf (the felt's height,
	puttSurfY; 2026-10-16) }.
	  IN       a straight roll with a small break, easing out, still moving
	           over the cup: it drops (`through`).
	  SHORT    eases out to a stop short of the cup.
	  LONG     skims past the cup's edge, runs off the end of the felt, drops
	           to the floor and rolls a hand's width.
	  LIP_OUT  rolls onto the cup's edge, circles round it, and stops just
	           off it.
	Until `onGreen` every point is inside the felt (clamped, so a short
	green never throws the ball through its own edge).
]]
function InteractDefs.puttPath(tee: Vector3, cup: Vector3, outcome: string, seed: any, opts: any?): PuttPath
	local P = puttCfg()
	local o = opts or {}
	local rng = Random.new(math.floor(tonumber(seed) or 0) % 2147483647)
	local ballR = if finite(o.ballR) and o.ballR > 0.01 then o.ballR else 0.065
	local cupR = if finite(o.cupR) and o.cupR > ballR then o.cupR else math.max(0.17, ballR * 1.3)
	local flat = Vector3.new(cup.X - tee.X, 0, cup.Z - tee.Z)
	local d = math.max(flat.Magnitude, 0.05)
	local f = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
	local side = f:Cross(Vector3.yAxis).Unit
	local y = tee.Y
	local edge = if finite(o.edge) and o.edge > 0 then o.edge else cupR + 0.3
	local halfW = if finite(o.halfW) and o.halfW > ballR then o.halfW else 0.7
	local lmax = math.max(halfW - ballR, 0)
	local amax = d + math.max(edge - ballR, 0)
	local floorY = if finite(o.floorY) then math.min(o.floorY, y - ballR) else y - ballR - 0.06
	local sgn = if rng:NextNumber() < 0.5 then -1 else 1
	local brk = (P.BREAK or 0.05) * rng:NextNumber(0.5, 1) * sgn
	-- (2026-10-16): every point sits on the felt's own height (opts.surf)
	local surf = o.surf
	local function lift(q: Vector3): Vector3
		local sy = InteractDefs.puttSurfY(surf, cup, f, q, ballR)
		return if sy then Vector3.new(q.X, sy, q.Z) else q
	end
	local cupAt = lift(Vector3.new(cup.X, y, cup.Z))

	-- a point `a` along the line and `l` across it, on the felt
	local function pt(a: number, l: number): Vector3
		return lift(tee + f * math.clamp(a, -0.2, amax) + side * math.clamp(l, -lmax, lmax))
	end
	-- 0..1 -> 0..1, easing out; c = 1 comes to a stop, c < 1 is still moving at the end
	local function ease(u: number, c: number): number
		if c >= 0.999 then return 1 - (1 - u) * (1 - u) end
		return (1 - (1 - c * u) ^ 2) / (1 - (1 - c) ^ 2)
	end
	local function rollT(dist: number): number
		return (P.ROLL_BASE or 0.55) + (P.ROLL_PER_STUD or 0.3) * dist
	end

	local segs: { { t0: number, t1: number, f: (number) -> Vector3 } } = {}
	local events: { { t: number, kind: string, at: Vector3 } } = {}
	local now = 0
	local function add(dur: number, fn: (number) -> Vector3)
		local dd = math.max(dur, 1e-3)
		table.insert(segs, { t0 = now, t1 = now + dd, f = fn })
		now += dd
	end
	local function mark(kind: string, at: Vector3)
		table.insert(events, { t = now, kind = kind, at = at })
	end
	-- a roll along the line from (a0, l0) to (a1, l1), bowing `bow` across
	local function roll(a0: number, a1: number, l0: number, l1: number, bow: number, dur: number, c: number)
		add(dur, function(u: number): Vector3
			local s = ease(u, c)
			return pt(a0 + (a1 - a0) * s, l0 + (l1 - l0) * s + bow * 4 * s * (1 - s))
		end)
	end

	mark("tap", tee)
	local through: number? = nil
	local rest = tee
	local onGreen = 0
	if outcome == "IN" then
		roll(0, d, 0, 0, brk, rollT(d), P.MAKE_EASE or 0.6)
		through = now
		mark("drop", cupAt)
		onGreen = now
		local sink = 2 * ballR + 0.04
		add(0.14, function(u: number): Vector3
			return cupAt - Vector3.new(0, sink * u * u, 0)
		end)
		rest = cupAt - Vector3.new(0, sink, 0)
	elseif outcome == "LIP_OUT" then
		-- onto the edge a little off-centre, round it, and off
		local th0 = sgn * math.rad(rng:NextNumber(15, 35))
		local function rim(th: number, dip: number): Vector3
			return lift(cupAt + (-f * math.cos(th) + side * math.sin(th)) * cupR) - Vector3.new(0, dip, 0)
		end
		roll(0, d - cupR * math.cos(th0), 0, cupR * math.sin(th0), brk * 0.5, rollT(d) * 0.95, 0.75)
		mark("lip", rim(th0, 0))
		-- it ends on the near half or the side (never thrown on past the cup)
		local th1 = sgn * math.rad(rng:NextNumber(250, 330))
		local sweep = th1 - th0
		add(P.LIP_T or 0.5, function(u: number): Vector3
			local s = ease(u, 0.85)
			return rim(th0 + sweep * s, ballR * 0.35 * math.sin(math.pi * s))
		end)
		local radial = -f * math.cos(th1) + side * math.sin(th1)
		local tangent = (f * math.sin(th1) + side * math.cos(th1)) * (if sweep >= 0 then 1 else -1)
		local out = (radial + tangent).Unit
		local p1 = rim(th1, 0)
		-- back into the line's frame, on the felt
		local rel = (p1 + out * (P.LIP_EXIT or 0.14)) - tee
		local p2 = pt(rel:Dot(f), rel:Dot(side))
		add(0.3, function(u: number): Vector3
			return p1:Lerp(p2, ease(u, 1))
		end)
		onGreen = now
		mark("stop", p2)
		rest = p2
	elseif outcome == "SHORT" then
		local gap = math.max(cupR + ballR + 0.05, d * rng:NextNumber(0.18, 0.4))
		local a1 = math.max(d - gap, d * 0.25)
		local l1 = cupR * rng:NextNumber(-0.3, 0.3)
		roll(0, a1, 0, l1, brk * (a1 / d), rollT(a1) * 1.05, 1)
		onGreen = now
		rest = pt(a1, l1)
		mark("stop", rest)
	else
		-- LONG: past the cup's edge (it must not drop), off the end of the felt
		local miss = sgn * (cupR + ballR * 0.7)
		local lEnd = math.clamp(miss * (amax / d), -lmax, lmax)
		if math.abs(lEnd * d / amax) < cupR + 0.01 then
			-- a narrow felt: wide of the cup from the start instead
			lEnd = math.clamp(miss, -lmax, lmax)
		end
		local wideEarly = math.abs(lEnd * d / amax) < cupR + 0.01
		add(rollT(amax) * 0.9, function(u: number): Vector3
			local s = ease(u, P.LONG_EASE or 0.55)
			-- across: in proportion to the way along (the line through the
			-- cup's edge), or straight out wide on a felt too narrow for that
			local l = if wideEarly then lEnd * math.min(s * 4, 1) else lEnd * s
			return pt(amax * s, l)
		end)
		local p0 = pt(amax, lEnd)
		onGreen = now
		mark("edge", p0)
		local h = math.max((p0.Y - ballR) - floorY, 0) -- (2026-10-16): from the felt's height at the end
		local fall = math.max(math.sqrt(2 * math.max(h, 0.02) / (P.FALL_G or 60)), 0.08)
		local land = p0 + f * ((P.OFF_SPEED or 0.8) * fall) - Vector3.new(0, h, 0)
		add(fall, function(u: number): Vector3
			return p0:Lerp(Vector3.new(land.X, p0.Y, land.Z), u) - Vector3.new(0, h * u * u, 0)
		end)
		mark("bounce", land)
		local stop = land + f * (P.OFF_ROLL or 0.15)
		add(0.3, function(u: number): Vector3
			return land:Lerp(stop, ease(u, 1))
		end)
		mark("stop", stop)
		rest = stop
	end

	local total = now
	local function at(t: number): Vector3
		local tt = if finite(t) then math.clamp(t, 0, total) else 0
		for _, s in ipairs(segs) do
			if tt <= s.t1 then
				return s.f(math.clamp((tt - s.t0) / (s.t1 - s.t0), 0, 1))
			end
		end
		return segs[#segs].f(1)
	end

	return {
		at = at,
		roll = if through then through :: number else onGreen,
		through = through,
		total = total,
		rest = rest,
		onGreen = onGreen,
		events = events,
	}
end

return InteractDefs
