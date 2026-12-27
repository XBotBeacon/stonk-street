--!strict
--[[
	PaperToss — PAPER TOSS (2026-10-22; docs/PAPER_TOSS_2026-10-22.md).

	The owner said other sports could join mini golf between trading days.
	This is the second one: the classic office game. Take a memo from the
	stack on THE MEMO DESK (TAKE A MEMO), hold, let go in the green, and the
	crumpled memo goes in a wastebasket. A desk fan blows a crosswind that
	changes every throw and moves the green, so you aim off it.

	The pure half: no Roblox APIs (lune loads it: tools/papertoss_check.luau).
	Points are plain { x, y, z } arrays so the same maths runs in lune, on the
	server (Services/PaperToss) and on every client (PaperToss.client).

	  PaperToss.cfg() / PaperToss.K(key) / PaperToss.KK(group, key)
	        Config.PAPER_TOSS over DEFAULT (lune: DEFAULT, or setConfig)
	  PaperToss.BINS, DESK, CABINET      where the set piece stands (world)
	  PaperToss.windOf(r1, r2)           { level 0..LEVELS, yaw } from two rolls
	  PaperToss.windParts(wind, yaw)     along (+ = behind you), cross (+ = to your right)
	  PaperToss.greenAt(along)           the hold (s) at the green's middle
	  PaperToss.calmAt()                 the same with the fan off
	  PaperToss.greenHalf(dist, cross)   the green's half-width (s)
	  PaperToss.grade(held, dist, along, cross)   PERFECT / GOOD / EARLY / LATE, err
	  PaperToss.hold(claimed, served)    the hold the server believes
	  PaperToss.outcome(held, dist, along, cross, roll, roll2)
	        SWISH / RIM_IN / RIM_OUT / SHORT / LONG / BLOWN, side, grade
	  PaperToss.pick(feet, bins, sight?, want?, aimYaw?)   the bin a toss goes to
	  PaperToss.arc(from, rim, outcome, side, seed, opts)  the scripted flight
	  PaperToss.luckBase(binLuck, outcome, streak)          the luck seconds asked for
	  PaperToss.footprints() / PaperToss.placementProblems(keepOuts, holeRects, floor)
	  PaperToss.WORDS                    the callouts (deadpan, no exclamation marks)
]]

local PaperToss = {}

export type V = { number }

PaperToss.DEFAULT = {
	ENABLED = true,
	OPEN_PHASES = { LOBBY = true, DEBRIEF = true, SHOP = true, PREP = true },
	-- the meter (the hoop's: fills once; let go in the green)
	METER_TIME = 0.90,
	OVERHOLD = 0.25,
	TAP_TIME = 0.12,
	GREEN_AT = 0.70, -- the calm green's middle, a fraction of the meter (0.63 s)
	GREEN_HALF_NEAR = 0.085, -- s at NEAR_DIST
	GREEN_HALF_FAR = 0.035, -- s at FAR_DIST
	HALF_MIN = 0.025, -- s, never tighter (a strong crosswind at the far bin)
	GOOD_MULT = 2.4,
	NEAR_DIST = 6,
	FAR_DIST = 36,
	MIN_RANGE = 2.5,
	MAX_RANGE = 40,
	CONE_DEG = 35, -- the bin you look at, within this of the camera's look
	HOLD_SLACK = 0.20,
	-- the roll
	GOOD_MAKE_NEAR = 0.75,
	GOOD_MAKE_FAR = 0.30,
	BAD_MAKE = 0.03,
	AIR_ERR = 0.16, -- s off the green's middle: past this a miss is SHORT / LONG, not the rim
	-- the fan
	WIND = {
		LEVELS = 3, -- FAN 1..3 (0 = off)
		CALM_CHANCE = 0.15,
		SHIFT = 0.045, -- s the green moves per level of headwind (later) / tailwind (earlier)
		SHRINK = 0.12, -- the green narrows by this per level of crosswind
		BLOWN_MIN = 1.2, -- crosswind (levels) from which a bad release can be blown away
		BLOWN_CHANCE = 0.75, -- x |cross| / LEVELS
		DRIFT = 0.45, -- studs the flight bows upwind per level of crosswind (you aim off it)
		BLOWN_DIST = 4.5, -- studs downwind a BLOWN memo lands
	},
	-- the flight (every client, scripted)
	WINDUP = 0.15,
	FLIGHT_BASE = 0.45,
	FLIGHT_PER_STUD = 0.024,
	FLIGHT_MAX = 1.35,
	APEX_BASE = 2.0,
	APEX_PER_STUD = 0.16,
	APEX_MAX = 9.0, -- studs over the higher end
	CEILING_CLEAR = 1.2,
	WOBBLE = 0.10, -- studs: a paper ball flutters
	WOBBLE_HZ = 3.0,
	BALL_R = 0.2,
	SWISH_T = 0.16,
	RIM_POP = 0.45,
	RIM_T = 0.30,
	RIM_KICK = 1.6,
	MISS_SHORT = 2.0,
	MISS_LONG = 2.4,
	HOP = 0.22,
	HOP_T = 0.22,
	HOP_DIST = 0.5,
	-- the memo back in the hand ("you crumple another one")
	RETURN_TIME = 0.45,
	RETURN_MAX_DIST = 55,
	-- luck: tiny, banked to the bell like golf's, never pay-to-win
	LUCK = { ENABLED = true, STREAK_AT = 5, STREAK = 4, DECAY = 0.5, WINDOW = 300, MIN_GRANT = 2 },
}

-- ── config ─────────────────────────────────────────────────────────────
local override: any = nil
function PaperToss.setConfig(c: any)
	override = c
end

local live: any = nil
local function cfgTable(): any
	if override then return override end
	if live == nil then
		live = false
		local ok, Config = pcall(function()
			return (require :: any)((script :: any).Parent:FindFirstChild("Config"))
		end)
		if ok and type(Config) == "table" and type(Config.PAPER_TOSS) == "table" then live = Config.PAPER_TOSS end
	end
	return live or PaperToss.DEFAULT
end
function PaperToss.cfg(): any
	return cfgTable()
end
function PaperToss.K(key: string): any
	local v = cfgTable()[key]
	if v == nil then v = (PaperToss.DEFAULT :: any)[key] end
	return v
end
function PaperToss.KK(group: string, key: string): any
	local g = cfgTable()[group]
	local v = type(g) == "table" and g[key] or nil
	if v == nil then
		local d = (PaperToss.DEFAULT :: any)[group]
		v = type(d) == "table" and d[key] or nil
	end
	return v
end
local K, KK = PaperToss.K, PaperToss.KK

-- ── the set piece (world x, z; floor y 0) ──────────────────────────────
--[[
	The east floor, measured against GolfCourse.KEEP_OUT and the five golf
	footprints (tools/papertoss_check.luau and the Studio test hold it to
	them): THE MEMO DESK between the east desks and the printer, the easy bin
	south of the printer's desk, the trick bin on a filing cabinet north of
	the arrest aisle, the far bin by the south windows. Every throw from the
	desk crosses open floor (hole 3's felt is under the far bin's arc; nothing
	of it stands higher than the loop's 3 studs, well under the flight).
]]
PaperToss.BINS = {
	{ id = "PRINTER", name = "THE PRINTER BIN", where = "BY THE PRINTER", x = 47.5, z = -16.4, stand = "floor", luck = 0 },
	{ id = "CABINET", name = "THE CABINET BIN", where = "ON THE FILING CABINET", x = 30.8, z = -22.2, stand = "cabinet", luck = 4 },
	{ id = "WINDOW", name = "THE WINDOW BIN", where = "BY THE WINDOWS", x = 31.5, z = -44.4, stand = "floor", luck = 3 },
}
PaperToss.BIN_R = 0.78 -- the rim's radius (the ball must land inside it)
PaperToss.BIN_H = 1.7 -- the basket's height
PaperToss.BIN_DEPTH = 1.45 -- rim to the inside floor
-- THE MEMO DESK: its middle, its size (along x, z) and its top's height
PaperToss.DESK = { x = 39, z = -9.6, w = 4.4, d = 2.2, top = 2.6 }
-- the cabinet under THE CABINET BIN (a Parts fallback when CAB_Cabinet is not in the PropLibrary)
PaperToss.CABINET = { w = 1.6, d = 2.2, h = 4.2 }

-- ── maths ──────────────────────────────────────────────────────────────
local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end
local function clamp(x: number, a: number, b: number): number
	if x ~= x then return a end
	return math.max(a, math.min(b, x))
end
local function num(x: any, d: number): number
	local n = tonumber(x)
	if n == nil or n ~= n or n == math.huge or n == -math.huge then return d end
	return n
end

-- a flat direction from a yaw: yaw 0 = +z, yaw pi/2 = +x
function PaperToss.dirOf(yaw: number): (number, number)
	return math.sin(yaw), math.cos(yaw)
end
function PaperToss.yawOf(dx: number, dz: number): number
	return math.atan2(dx, dz)
end

-- the seeded roll every machine shares (Park-Miller; exact in doubles)
function PaperToss.rng(seed: number): () -> number
	local s = math.floor(math.abs(num(seed, 1))) % 2147483647
	if s <= 0 then s = 1 end
	return function(): number
		s = (s * 16807) % 2147483647
		return (s - 1) / 2147483646
	end
end

-- ── the fan ────────────────────────────────────────────────────────────
export type Wind = { level: number, yaw: number }

-- from two rolls in [0, 1): CALM_CHANCE of the fan off, else FAN 1..LEVELS, any way round
function PaperToss.windOf(r1: number, r2: number): Wind
	local levels = math.max(1, math.floor(num(KK("WIND", "LEVELS"), 3)))
	r1, r2 = clamp(num(r1, 0), 0, 0.999999), clamp(num(r2, 0), 0, 0.999999)
	local calm = num(KK("WIND", "CALM_CHANCE"), 0.15)
	local level = 0
	if r1 >= calm then
		level = 1 + math.floor((r1 - calm) / math.max(1 - calm, 1e-6) * levels)
		level = math.min(level, levels)
	end
	return { level = level, yaw = r2 * 2 * math.pi - math.pi }
end

-- along: + = the fan is behind you (a tailwind), - = in your face;
-- cross: + = it blows to your right. In fan levels.
function PaperToss.windParts(wind: any, throwYaw: number): (number, number)
	if type(wind) ~= "table" then return 0, 0 end
	local level = clamp(num(wind.level, 0), 0, 10)
	local wx, wz = PaperToss.dirOf(num(wind.yaw, 0))
	local fx, fz = PaperToss.dirOf(num(throwYaw, 0))
	local along = (wx * fx + wz * fz) * level
	local cross = (wx * -fz + wz * fx) * level -- right of forward (fx, fz) is (-fz, fx)
	return along, cross
end

function PaperToss.windText(level: number): string
	level = math.floor(num(level, 0))
	return if level <= 0 then "OFF" else tostring(level)
end

-- ── the meter ──────────────────────────────────────────────────────────
function PaperToss.meter(): (number, number, number)
	return num(K("METER_TIME"), 0.9), num(K("OVERHOLD"), 0.25), num(K("TAP_TIME"), 0.12)
end

function PaperToss.calmAt(): number
	return num(K("GREEN_AT"), 0.7) * num(K("METER_TIME"), 0.9)
end

function PaperToss.greenAt(along: number?): number
	local mt = num(K("METER_TIME"), 0.9)
	local at = PaperToss.calmAt() - num(KK("WIND", "SHIFT"), 0.045) * num(along, 0)
	return clamp(at, 0.3 * mt, 0.88 * mt)
end

function PaperToss.greenHalf(dist: number, cross: number?): number
	local nearD, farD = num(K("NEAR_DIST"), 6), num(K("FAR_DIST"), 36)
	local t = clamp((num(dist, nearD) - nearD) / math.max(farD - nearD, 1e-6), 0, 1)
	local h = lerp(num(K("GREEN_HALF_NEAR"), 0.085), num(K("GREEN_HALF_FAR"), 0.035), t)
	h *= math.max(1 - num(KK("WIND", "SHRINK"), 0.12) * math.abs(num(cross, 0)), 0)
	return math.max(h, num(K("HALF_MIN"), 0.025))
end

function PaperToss.goodMult(): number
	return num(K("GOOD_MULT"), 2.4)
end

-- (grade, err): err = held - the green's middle, seconds (- early, + late)
function PaperToss.grade(held: number, dist: number, along: number?, cross: number?): (string, number)
	local h = num(held, 0 / 0)
	if h ~= h then return "EARLY", -math.huge end
	local err = h - PaperToss.greenAt(along)
	local half = PaperToss.greenHalf(dist, cross)
	local a = math.abs(err)
	if a <= half then return "PERFECT", err end
	if a <= half * PaperToss.goodMult() then return "GOOD", err end
	return if err < 0 then "EARLY" else "LATE", err
end

-- the hold the server believes: the client's own clock if it agrees with the
-- server's time between the two remotes to within HOLD_SLACK, else the server's
function PaperToss.hold(claimed: any, served: number): number
	local s = math.max(num(served, 0), 0)
	if type(claimed) ~= "number" then return s end
	local c = claimed :: number
	if c ~= c or c == math.huge or c == -math.huge then return s end
	if math.abs(c - s) <= num(K("HOLD_SLACK"), 0.2) then return math.max(c, 0) end
	return s
end

--[[
	THE ROLL. (outcome, side, grade)
	  PERFECT                     -> SWISH (NOTHING BUT BIN), every time
	  GOOD                        -> RIM_IN at GOOD_MAKE (near -> far), else RIM_OUT
	  EARLY / LATE in a crosswind -> BLOWN (GONE WITH THE FAN) at
	                                 BLOWN_CHANCE x |cross| / LEVELS, from BLOWN_MIN
	  EARLY / LATE, near the band -> BAD_MAKE of a rattle in, else RIM_OUT
	  EARLY / LATE past AIR_ERR   -> SHORT (early) / LONG (late)
	  held to the end             -> LONG (or BLOWN); a NaN hold is SHORT
	side: front / back (the rim), short / long, left / right (blown, downwind)
]]
function PaperToss.outcome(held: any, dist: number, along: number?, cross: number?, roll: number?, roll2: number?): (string, string, string)
	local r1, r2 = num(roll, 0.5), num(roll2, 0.5)
	local c = num(cross, 0)
	local h = num(held, 0 / 0)
	local downwind = if c >= 0 then "right" else "left"
	local levels = math.max(num(KK("WIND", "LEVELS"), 3), 1)
	local function blown(): boolean
		local a = math.abs(c)
		if a < num(KK("WIND", "BLOWN_MIN"), 1.2) then return false end
		return r2 < num(KK("WIND", "BLOWN_CHANCE"), 0.75) * math.min(a / levels, 1)
	end
	if h ~= h then return "SHORT", "short", "EARLY" end
	local mt, over = num(K("METER_TIME"), 0.9), num(K("OVERHOLD"), 0.25)
	local grade, err = PaperToss.grade(h, dist, along, c)
	if h >= mt + over - 1e-6 then
		if blown() then return "BLOWN", downwind, "LATE" end
		return "LONG", "long", "LATE"
	end
	if grade == "PERFECT" then return "SWISH", "", grade end
	local nearD, farD = num(K("NEAR_DIST"), 6), num(K("FAR_DIST"), 36)
	if grade == "GOOD" then
		local t = clamp((num(dist, nearD) - nearD) / math.max(farD - nearD, 1e-6), 0, 1)
		local chance = lerp(num(K("GOOD_MAKE_NEAR"), 0.75), num(K("GOOD_MAKE_FAR"), 0.3), t)
		local side = if err < 0 then "front" else "back"
		if r1 < chance then return "RIM_IN", side, grade end
		return "RIM_OUT", side, grade
	end
	if blown() then return "BLOWN", downwind, grade end
	if math.abs(err) > num(K("AIR_ERR"), 0.16) then
		return if err < 0 then "SHORT" else "LONG", if err < 0 then "short" else "long", grade
	end
	local side = if err < 0 then "front" else "back"
	if r1 < num(K("BAD_MAKE"), 0.03) then return "RIM_IN", side, grade end
	return "RIM_OUT", side, grade
end

function PaperToss.isMake(outcome: string?): boolean
	return outcome == "SWISH" or outcome == "RIM_IN"
end

PaperToss.WORDS = {
	SWISH = "NOTHING BUT BIN",
	RIM_IN = "FILED",
	RIM_OUT = "REJECTED",
	SHORT = "SHORT",
	LONG = "LONG",
	BLOWN = "GONE WITH THE FAN",
}

-- ── the target ─────────────────────────────────────────────────────────
--[[
	(index, dist, why). Bins in [MIN_RANGE, MAX_RANGE] (flat, feet to rim)
	that `sight(i)` can see. `want` (the client's pick) wins if it is one of
	them; else the one nearest the camera's look `aimYaw` within CONE_DEG;
	else the nearest. why = "far" (none in range) / "sight" (none seen) /
	"near" (only one at your feet).
]]
function PaperToss.pick(feet: V, bins: { V }, sight: ((number) -> boolean)?, want: any, aimYaw: number?): (number?, number, string?)
	local minR, maxR = num(K("MIN_RANGE"), 2.5), num(K("MAX_RANGE"), 40)
	local cands: { { i: number, d: number, yaw: number } } = {}
	local nearest, anyNear = math.huge, false
	for i, b in ipairs(bins) do
		local dx, dz = b[1] - feet[1], b[3] - feet[3]
		local d = math.sqrt(dx * dx + dz * dz)
		if d == d then
			nearest = math.min(nearest, d)
			if d < minR then
				anyNear = true
			elseif d <= maxR then
				if sight == nil or sight(i) then
					table.insert(cands, { i = i, d = d, yaw = math.atan2(dx, dz) })
				end
			end
		end
	end
	if #cands == 0 then
		if anyNear then return nil, nearest, "near" end
		local inRange = false
		for _, b in ipairs(bins) do
			local dx, dz = b[1] - feet[1], b[3] - feet[3]
			local d = math.sqrt(dx * dx + dz * dz)
			if d >= minR and d <= maxR then inRange = true end
		end
		return nil, nearest, if inRange then "sight" else "far"
	end
	local w = tonumber(want)
	if w then
		for _, c in ipairs(cands) do
			if c.i == w then return c.i, c.d, nil end
		end
	end
	local a = tonumber(aimYaw)
	if a and a == a then
		local cone = math.rad(num(K("CONE_DEG"), 35))
		local best, bestOff = nil, math.huge
		for _, c in ipairs(cands) do
			local off = math.abs((c.yaw - a + math.pi) % (2 * math.pi) - math.pi)
			if off <= cone and off < bestOff then best, bestOff = c, off end
		end
		if best then return best.i, best.d, nil end
	end
	table.sort(cands, function(x, y) return x.d < y.d end)
	return cands[1].i, cands[1].d, nil
end

-- ── the flight ─────────────────────────────────────────────────────────
export type Arc = {
	at: (number) -> V, -- seconds since the memo left the hand
	flight: number, -- the hand to the first touch (the rim, the bin, the floor)
	total: number, -- the hand to rest
	rest: V,
	inBin: boolean,
	through: number?, -- a make: when it is down in the bin
	apex: number,
	events: { { t: number, kind: string, at: V } }, -- rim / in / floor
}

local function add(a: V, b: V, k: number?): V
	local s = k or 1
	return { a[1] + b[1] * s, a[2] + b[2] * s, a[3] + b[3] * s }
end

--[[
	from: where the memo leaves the hand; rim: the rim's centre (its top).
	opts: binR, depth (rim to the inside floor), floorY, ceilingY, cross,
	stand (the half-depth of what the bin stands on: a raised bin's SHORT
	falls in front of its cabinet), ballR. The main flight is a parabola to
	the outcome's end point, bowed UPWIND by the crosswind (so it comes in on
	the wind: you aimed off it), with a flutter that is zero at both ends;
	then the tail: down into the bin, a pop on the lip, a kick off it, or a
	small hop on the floor.
]]
function PaperToss.arc(from: V, rim: V, outcome: string, side: string?, seed: number, opts: any?): Arc
	local o = opts or {}
	local rnd = PaperToss.rng(seed)
	local ballR = num(o.ballR, num(K("BALL_R"), 0.2))
	local binR = num(o.binR, PaperToss.BIN_R)
	local depth = num(o.depth, PaperToss.BIN_DEPTH)
	local floorY = num(o.floorY, 0)
	local cross = clamp(num(o.cross, 0), -10, 10)
	local standHalf = math.max(num(o.stand, 0), 0)
	local dx, dz = rim[1] - from[1], rim[3] - from[3]
	local dist = math.sqrt(dx * dx + dz * dz)
	local fx, fz = 0, 1
	if dist > 1e-4 then fx, fz = dx / dist, dz / dist end
	local F: V = { fx, 0, fz }
	local R: V = { -fz, 0, fx }
	local restY = floorY + ballR * 0.8 -- a paper ball sits a little squashed

	local flight = clamp(num(K("FLIGHT_BASE"), 0.45) + num(K("FLIGHT_PER_STUD"), 0.024) * dist, 0.3, num(K("FLIGHT_MAX"), 1.35))
	local sideSign = if side == "back" then 1 else -1
	local E: V
	local kind = outcome
	if outcome == "SWISH" then
		E = { rim[1], rim[2] + ballR * 0.2, rim[3] }
	elseif outcome == "RIM_IN" or outcome == "RIM_OUT" then
		E = add({ rim[1], rim[2] + ballR, rim[3] }, F, sideSign * binR * 0.9)
	elseif outcome == "SHORT" then
		E = add({ rim[1], restY, rim[3] }, F, -(num(K("MISS_SHORT"), 2) + standHalf))
	elseif outcome == "LONG" then
		E = add({ rim[1], restY, rim[3] }, F, num(K("MISS_LONG"), 2.4) + standHalf)
	else -- BLOWN: aimed at the bin, it lands on the floor downwind
		kind = "BLOWN"
		E = add({ rim[1], restY, rim[3] }, F, -(0.6 + standHalf))
	end
	local blownSign = if side == "left" then -1 else 1
	local blownDist = num(KK("WIND", "BLOWN_DIST"), 4.5)

	-- the top: over the higher end, under the ceiling
	local hi = math.max(from[2], E[2])
	local top = hi + math.min(num(K("APEX_BASE"), 2) + num(K("APEX_PER_STUD"), 0.16) * dist, num(K("APEX_MAX"), 9))
	local ceil = tonumber(o.ceilingY)
	if ceil and ceil == ceil then top = math.min(top, ceil - num(K("CEILING_CLEAR"), 1.2)) end
	top = math.max(top, hi + 0.6)
	-- y(s) = (1-s) y0 + s y1 + 4 h s (1-s): its peak is `top` when h is chosen so
	local y0, y1 = from[2], E[2]
	local hpk = top - (y0 + y1) / 2
	local function solveH(): number
		-- max over s of the curve, by a few samples, then scale h to hit top
		local h = math.max(hpk, 0.3)
		for _ = 1, 3 do
			local m = -math.huge
			for k = 0, 20 do
				local s = k / 20
				m = math.max(m, (1 - s) * y0 + s * y1 + 4 * h * s * (1 - s))
			end
			if m > 1e-6 then h += (top - m) end
		end
		return math.max(h, 0.3)
	end
	local H = solveH()
	local drift = num(KK("WIND", "DRIFT"), 0.45) * cross
	local wob = num(K("WOBBLE"), 0.1)
	local hz = num(K("WOBBLE_HZ"), 3)
	local ph1, ph2 = rnd() * 2 * math.pi, rnd() * 2 * math.pi

	local function main(t: number): V
		local s = clamp(t / flight, 0, 1)
		local p: V = {
			from[1] + (E[1] - from[1]) * s,
			(1 - s) * y0 + s * y1 + 4 * H * s * (1 - s),
			from[3] + (E[3] - from[3]) * s,
		}
		-- aimed off: it bows upwind and the wind brings it back (zero at both ends)
		local off = -drift * 4 * s * (1 - s)
		if kind == "BLOWN" then off = blownSign * blownDist * s * s end
		p = add(p, R, off)
		-- the flutter
		local env = math.sin(math.pi * s)
		local w1 = wob * env * math.sin(2 * math.pi * hz * t + ph1)
		local w2 = wob * 0.6 * env * math.sin(2 * math.pi * hz * 1.3 * t + ph2)
		p = add(p, R, w1)
		p[2] += w2
		return p
	end
	local landAt = main(flight)

	-- the tail
	local events: { { t: number, kind: string, at: V } } = {}
	local segs: { { t0: number, t1: number, f: (number) -> V } } = {}
	local t = flight
	local function seg(dur: number, f: (number) -> V)
		table.insert(segs, { t0 = t, t1 = t + dur, f = f })
		t += dur
	end
	local function hopTo(a: V, b: V, height: number, dur: number)
		seg(dur, function(u: number): V
			return { a[1] + (b[1] - a[1]) * u, a[2] + (b[2] - a[2]) * u + 4 * height * u * (1 - u), a[3] + (b[3] - a[3]) * u }
		end)
	end
	local bottom: V = { rim[1], rim[2] - depth + ballR, rim[3] }
	local rest: V = landAt
	local inBin = false
	local through: number? = nil
	local swishT = num(K("SWISH_T"), 0.16)
	if outcome == "SWISH" then
		table.insert(events, { t = flight, kind = "in", at = landAt })
		local a = landAt
		seg(swishT, function(u: number): V
			return { a[1] + (bottom[1] - a[1]) * u, a[2] + (bottom[2] - a[2]) * u * u, a[3] + (bottom[3] - a[3]) * u }
		end)
		through = flight + swishT * 0.5
		rest, inBin = bottom, true
		table.insert(events, { t = t, kind = "bottom", at = bottom })
	elseif outcome == "RIM_IN" then
		table.insert(events, { t = flight, kind = "rim", at = landAt })
		local over: V = { rim[1], rim[2] + ballR * 0.5, rim[3] }
		hopTo(landAt, over, num(K("RIM_POP"), 0.45), num(K("RIM_T"), 0.3))
		table.insert(events, { t = t, kind = "in", at = over })
		local a = over
		seg(swishT, function(u: number): V
			return { a[1] + (bottom[1] - a[1]) * u, a[2] + (bottom[2] - a[2]) * u * u, a[3] + (bottom[3] - a[3]) * u }
		end)
		through = t - swishT * 0.5
		rest, inBin = bottom, true
		table.insert(events, { t = t, kind = "bottom", at = bottom })
	elseif outcome == "RIM_OUT" then
		table.insert(events, { t = flight, kind = "rim", at = landAt })
		-- off the lip and away from the bin, on the side it hit, a little sideways by the seed
		local lat = (rnd() - 0.5) * 1.2
		local out = add(add({ landAt[1], restY, landAt[3] }, F, sideSign * num(K("RIM_KICK"), 1.6)), R, lat)
		if standHalf > 0 and sideSign < 0 then out = add(out, F, -standHalf) end -- off a cabinet: in front of it
		hopTo(landAt, out, num(K("RIM_POP"), 0.45), num(K("RIM_T"), 0.3) * 1.5)
		table.insert(events, { t = t, kind = "floor", at = out })
		local b = add(out, F, sideSign * num(K("HOP_DIST"), 0.5))
		hopTo(out, b, num(K("HOP"), 0.22), num(K("HOP_T"), 0.22))
		table.insert(events, { t = t, kind = "floor", at = b })
		rest = b
	else
		-- SHORT / LONG / BLOWN: the floor, one small hop on, rest
		table.insert(events, { t = flight, kind = "floor", at = landAt })
		local fwd = if outcome == "BLOWN" then R else F
		local k = if outcome == "BLOWN" then blownSign else 1
		local b = add(landAt, fwd, k * num(K("HOP_DIST"), 0.5))
		hopTo(landAt, b, num(K("HOP"), 0.22), num(K("HOP_T"), 0.22))
		table.insert(events, { t = t, kind = "floor", at = b })
		rest = b
	end
	local total = t

	local function at(tt: number): V
		local q = num(tt, 0)
		if q <= flight then return main(math.max(q, 0)) end
		for _, s in ipairs(segs) do
			if q <= s.t1 then
				local u = clamp((q - s.t0) / math.max(s.t1 - s.t0, 1e-6), 0, 1)
				return s.f(u)
			end
		end
		return rest
	end
	return {
		at = at,
		flight = flight,
		total = total,
		rest = rest,
		inBin = inBin,
		through = through,
		apex = top,
		events = events,
	}
end

-- ── luck ───────────────────────────────────────────────────────────────
-- the seconds a make asks for, before the decay (Services/PaperToss): the
-- bin's own (a swish all of it, a rattle in half), plus STREAK on every
-- STREAK_AT-th make in a row. A miss asks for nothing.
function PaperToss.luckBase(binLuck: number, outcome: string, streak: number): number
	if not PaperToss.isMake(outcome) then return 0 end
	local base = math.max(num(binLuck, 0), 0)
	if outcome == "RIM_IN" then base = math.floor(base / 2) end
	local at = math.max(math.floor(num(KK("LUCK", "STREAK_AT"), 5)), 1)
	local n = math.floor(num(streak, 0))
	if n > 0 and n % at == 0 then base += math.max(num(KK("LUCK", "STREAK"), 4), 0) end
	return base
end

-- ── the placement ──────────────────────────────────────────────────────
-- every piece's footprint (world x0, x1, z0, z1, name)
function PaperToss.footprints(): { { any } }
	local out = {}
	local D = PaperToss.DESK
	table.insert(out, { "THE MEMO DESK", D.x - D.w / 2, D.x + D.w / 2, D.z - D.d / 2, D.z + D.d / 2 })
	for _, b in ipairs(PaperToss.BINS) do
		local hw = PaperToss.BIN_R + 0.1
		local hd = hw
		if b.stand == "cabinet" then
			hw = math.max(hw, PaperToss.CABINET.w / 2)
			hd = math.max(hd, PaperToss.CABINET.d / 2)
		end
		table.insert(out, { b.name, b.x - hw, b.x + hw, b.z - hd, b.z + hd })
	end
	return out
end

-- the gap between two rectangles (0 if they touch or overlap)
function PaperToss.rectGap(a: { any }, b: { any }): number
	local dx = math.max(b[2] - a[3], a[2] - b[3], 0)
	local dz = math.max(b[4] - a[5], a[4] - b[5], 0)
	return math.sqrt(dx * dx + dz * dz)
end

--[[
	The problems with the placement (an empty list is a pass): every
	footprint on the floor (FLOOR, 1.5 in from the walls), at least
	CLEAR_KEEP from every keep-out and CLEAR_HOLE from every golf footprint.
	keepOuts: GolfCourse.KEEP_OUT ({ name, x0, x1, z0, z1 }); holeRects:
	{ { name, x0, x1, z0, z1 } }; floor: { x0, x1, z0, z1 }.
]]
PaperToss.CLEAR_KEEP = 2
PaperToss.CLEAR_HOLE = 3
function PaperToss.placementProblems(keepOuts: { { any } }, holeRects: { { any } }, floor: { number }?): { string }
	local out = {}
	local f = floor or { -55, 55, -48, 48 }
	for _, p in ipairs(PaperToss.footprints()) do
		if p[2] < f[1] + 1.5 or p[3] > f[2] - 1.5 or p[4] < f[3] + 1.5 or p[5] > f[4] - 1.5 then
			table.insert(out, ("%s is off the floor"):format(p[1]))
		end
		for _, k in ipairs(keepOuts) do
			local g = PaperToss.rectGap(p, k)
			if g < PaperToss.CLEAR_KEEP then
				table.insert(out, ("%s is %.1f from %s (needs %.1f)"):format(p[1], g, tostring(k[1]), PaperToss.CLEAR_KEEP))
			end
		end
		for _, h in ipairs(holeRects) do
			local g = PaperToss.rectGap(p, h)
			if g < PaperToss.CLEAR_HOLE then
				table.insert(out, ("%s is %.1f from %s (needs %.1f)"):format(p[1], g, tostring(h[1]), PaperToss.CLEAR_HOLE))
			end
		end
	end
	return out
end

return PaperToss
