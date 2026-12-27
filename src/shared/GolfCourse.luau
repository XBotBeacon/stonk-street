--!strict
--[[
	GolfCourse — THE BACK NINE (MINI GOLF, 2026-10-16;
	docs/MINIGOLF_DESIGN_2026-10-16.md). The pure core, shared by the server
	(Services/Golf decides every roll), every client (the aim line, the
	obstacles turning on the server clock) and the lune sweep
	(tools/golf_sim_check.luau).

	Nothing here touches Workspace, and the sim uses plain numbers only, so
	it runs under lune. Vector3 appears only in the world helpers at the end.

	── THE FRAME ─────────────────────────────────────────────────────────
	Course-local (u, v): u = +X (east), v = +Z (north), origin the course's
	south-west corner. world = ORIGIN + (u, y, v), ORIGIN (-54, 0, -25.5).
	Heights: `h` is the ball centre above its rest height on the felt (felt
	top 0.2 + ball r 0.2 = centre y 0.4); the pit is h -0.15, the ramp lip
	h 0.5, the loop top h 2.4.

	── THE API ───────────────────────────────────────────────────────────
	  GolfCourse.HOLES[i]                 the five holes (§2 of the design)
	  GolfCourse.walls(i)                 the hole's physics walls
	  GolfCourse.power(held)              the meter's ping-pong, 0..1
	  GolfCourse.pingPong(t, period)      the same, any period
	  GolfCourse.speed(p)                 V_MIN + p (V_MAX - V_MIN)
	  GolfCourse.hold(claimed, served)    the hoop's hold rule (HOLD_SLACK)
	  GolfCourse.aimError(p)              sigma in degrees (FORCED above 0.88)
	  GolfCourse.bladeAngle(T) / windmillShut(T) / doorGap(T) / chairAt(T)
	  GolfCourse.simulate(i, start, yaw, s0, T0, rng) -> result
	        start = { u, v }, yaw in radians (GolfCourse.dirOf), T0 the server
	        time of contact, rng a seed number or a function -> [0, 1).
	        result = { pts = { u, v, h, u, v, h, ... } at SAMPLE_HZ,
	                   ev = { { t, kind, u, v } }, rest = { u, v },
	                   outcome = "IN" | "REST" | "PIT", t = seconds, lip = bool }
	  GolfCourse.preview(i, pos, yaw)     the aim line: the first rail hit and
	        ONE bounce stub (static walls only)
	  GolfCourse.scoreWord(strokes, par, capped?) / relLabel(n) / roundTitle(rel)
	  GolfCourse.rng(seed)                a deterministic Park-Miller stream

	GOLF v2 (2026-10-21; docs/MINIGOLF_V2_2026-10-21.md): the five holes are
	spread round the office. Each keeps its own (u, v) frame as tuned (the
	sim above never changed); HOLES[i].place puts it in the world:
	  GolfCourse.toWorldXZ(i, u, v) / toLocalXZ(i, X, Z) / dirToWorld / rotOf
	  GolfCourse.yawToWorld(i, yaw) / yawToLocal(i, yaw)   the aim's two frames
	  GolfCourse.rectOf(i) / holeDistXZ / holeAtXZ / feltAtXZ   footprints
	  GolfCourse.KEEP_OUT, FLOOR, EVAC      the survey the placement is held to
	  GolfCourse.openIn(phase)              the course is out between trading days
	  GolfCourse.meterColour(p) / percent(p)   the POWER meter's fill and readout
	  GolfCourse.at(i, u, v, h?, y?) / localOf(i, pos) / vec / rotCF / box(i) /
	  onCourse(pos, pad) / legacyWorld (the old one-course frame)   (Roblox only)
	GolfCourse.world (one course frame) is gone: every caller names its hole.
]]

local GolfCourse = {}

-- ═══════════════════════════════════════════════════════════════════════
-- TUNE: Config.INTERACT.GOLF (ConfigLate), with these defaults so the
-- module also runs without Roblox (lune) and a missing key never breaks it.
-- Keep in step with the ConfigLate block.
-- ═══════════════════════════════════════════════════════════════════════
local DEFAULT: any = {
	ENABLED = true,
	ORIGIN = { -54, 0, -25.5 },
	FELT_Y = 0.2, BALL_R = 0.2, CUP_R = 0.42,
	ADDRESS_DIST = 5, MAX_GOLFERS = 8,
	METER = { PERIOD = 2.2, TAP_TIME = 0.12, HOLD_SLACK = 0.08, FORCED_FROM = 0.88 },
	AIM = { ERR_BASE_DEG = 0.4, ERR_FORCED_DEG = 2.5, POWER_JITTER = 0.02,
		MOUSE_DEG_PX = 0.25, FINE = 0.25, KEY_DEG_S = 40, STICK_DEG_S = 90, TOUCH_DEG_PX = 0.3,
		LINE_MAX = 10, BOUNCE_STUB = 2.5 },
	PHYS = { V_MIN = 2, V_MAX = 16, FRICTION = 4.6, RAIL_E = 0.78, RAIL_T = 0.95, REST_V = 0.25,
		V_CAPTURE = 7, DT = 1 / 240, SAMPLE_HZ = 30, MAX_T = 14,
		RAMP_DECEL = 14, AIR_G = 30, LAND_KEEP = 0.8, SHRED_FRICTION = 30, SHRED_POWER = 0.55,
		PIT_CLIMB = 2.5, LOOP_V = 8.5, LOOP_G = 30, LOOP_COST = 20, LOOP_BACK = 0.8 },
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
	ROUND = { CAP_OVER_PAR = 3 },
	-- GOLF v2 (2026-10-21): the course is out only between trading days (her call:
	-- "distracting" during trading). Every other phase despawns it; rounds park.
	OPEN_PHASES = { LOBBY = true, DEBRIEF = true, SHOP = true, PREP = true },
}
GolfCourse.DEFAULT = DEFAULT

local CFG: any = nil
do
	local ok, mod = pcall(function()
		return require((script :: any).Parent.Config) :: any
	end)
	if ok and type(mod) == "table" then CFG = mod end
end
local override: any = nil

-- tests: run against a table instead of Config (nil = back to Config)
function GolfCourse.setTune(t: any)
	override = t
end

local function root(): any
	if override then return override end
	local g = CFG and CFG.INTERACT and CFG.INTERACT.GOLF
	return g or DEFAULT
end

-- one key of one group, the default when it is missing
local function K(group: string?, key: string): any
	local r = root()
	local v: any
	if group then
		local g = r[group]
		v = g and g[key]
		if v == nil then v = DEFAULT[group] and DEFAULT[group][key] end
	else
		v = r[key]
		if v == nil then v = DEFAULT[key] end
	end
	return v
end
GolfCourse.K = K

local function obst(name: string, key: string): any
	local o = root().OBST
	local g = o and o[name]
	local v = g and g[key]
	if v == nil then v = DEFAULT.OBST[name][key] end
	return v
end
GolfCourse.obst = obst

-- ═══════════════════════════════════════════════════════════════════════
-- THE COURSE DATA (design §2), all in (u, v)
-- `poly` is the felt boundary, counter-clockwise (the felt on the left of
-- every edge); every edge is a rail. `noRail[k]` = edge k (poly[k] ->
-- poly[k+1]) is the face of a block (the windmill base, a lift jamb), so
-- the builder draws the block, not a rail. `extra` are walls that are not
-- part of the boundary (the ramp's lip face: one-sided, at ground only).
-- ═══════════════════════════════════════════════════════════════════════
export type Hole = { [string]: any }

GolfCourse.HOLES = {
	{
		id = 1, name = "THE IPO", par = 2, line = "Going public. Clear the shredder.",
		villain = "THE SHREDDER", dir = { 0, -1 },
		tee = { 14.0, 16.4 }, cup = { 14.5, 6.6 },
		lane = { 12.25, 15.75, 5.0, 17.25 },
		poly = { { 12.25, 5.0 }, { 15.75, 5.0 }, { 15.75, 17.25 }, { 12.25, 17.25 } },
		noRail = {},
		extra = { { a = { 15.75, 11.6 }, b = { 12.25, 11.6 }, ground = true, noCaps = true, kind = "lip" } },
		ramp = { v0 = 12.9, v1 = 11.6, top = 0.5 },
		pit = { v0 = 9.4, v1 = 11.6, depth = 0.15 },
		plaque = { 16.15, 16.4, -1, 0 }, -- u, v, the face's direction (du, dv)
		-- GOLF v2 (2026-10-21): where the hole stands (its lane centre in world x, z;
		-- rot degrees, a multiple of 90, turning +u toward +v), the plain words for
		-- the plaque, the scorecard's WHERE line and the NEXT sign at the cup end
		place = { x = -40, z = -14.375, rot = 0 }, -- unmoved: the pro shop's own hole
		how = "RAMP IT. CLEAR THE SHREDDER.",
		where = "BY THE PRO SHOP",
		nextSign = { 16.3, 5.4, -1, 0 },
	},
	{
		id = 2, name = "CASH FLOW", par = 3, line = "Timing is everything. Ask anyone.",
		villain = "THE WINDMILL", dir = { 0, 1 },
		tee = { 9.0, 6.1 }, cup = { 9.0, 16.0 },
		lane = { 6.75, 11.25, 5.0, 17.25 },
		poly = {
			{ 6.75, 5.0 }, { 11.25, 5.0 }, { 11.25, 10.4 }, { 9.6, 10.4 }, { 9.6, 12.4 }, { 11.25, 12.4 },
			{ 11.25, 17.25 }, { 6.75, 17.25 }, { 6.75, 12.4 }, { 8.4, 12.4 }, { 8.4, 10.4 }, { 6.75, 10.4 },
		},
		noRail = { [3] = true, [4] = true, [5] = true, [9] = true, [10] = true, [11] = true },
		extra = {},
		windmill = { u0 = 6.75, u1 = 11.25, v0 = 10.4, v1 = 12.4, height = 2.0,
			tunnel = { 8.4, 9.6 }, tunnelH = 1.0, plane = 10.2, hub = { 9.0, 3.2 }, tip = 2.9,
			bladeW = 0.7, bladeL = 2.75 },
		plaque = { 11.75, 5.6, -1, 0 },
		place = { x = -27.75, z = -38.5, rot = 0 }, -- GOLF v2: the south windows, west
		how = "WAIT FOR THE GAP. THROUGH THE TUNNEL.",
		where = "BY THE WINDOWS, WEST",
		nextSign = { 11.8, 16.6, -1, 0 },
	},
	{
		id = 3, name = "CIRCULAR REFERENCE", par = 2, line = "It has happened before.",
		villain = "THE LOOP", dir = { 0, -1 },
		tee = { 3.25, 16.4 }, cup = { 4.3, 6.4 },
		lane = { 0.5, 6.0, 5.0, 17.25 },
		poly = {
			{ 0.5, 5.0 }, { 6.0, 5.0 }, { 6.0, 8.4 }, { 3.85, 9.9 }, { 3.85, 12.9 }, { 6.0, 14.4 },
			{ 6.0, 17.25 }, { 0.5, 17.25 }, { 0.5, 14.4 }, { 2.65, 12.9 }, { 2.65, 9.9 }, { 0.5, 8.4 },
		},
		noRail = {},
		extra = {},
		loop = { u0 = 2.65, u1 = 3.85, vIn = 12.9, vOut = 9.9, centre = 11.4, r = 1.2, y = 1.6, side = 0.5 },
		plaque = { 6.4, 16.9, -1, 0 },
		place = { x = 40, z = -25, rot = 180 }, -- GOLF v2: the east floor, by the printer
		how = "LOOP THE LOOP · DON'T GO SOFT",
		where = "BY THE PRINTER",
		nextSign = { 6.45, 5.5, -1, 0 },
	},
	{
		id = 4, name = "GOING UP", par = 2, line = "The doors are not your friend.",
		villain = "THE LIFT", dir = { 1, 0 },
		tee = { 1.5, 2.25 }, cup = { 6.7, 2.7 },
		lane = { 0.5, 7.75, 0.5, 4.0 },
		poly = {
			{ 0.5, 0.5 }, { 3.7, 0.5 }, { 3.7, 1.55 }, { 4.7, 1.55 }, { 4.7, 0.5 }, { 7.75, 0.5 },
			{ 7.75, 4.0 }, { 4.7, 4.0 }, { 4.7, 2.95 }, { 3.7, 2.95 }, { 3.7, 4.0 }, { 0.5, 4.0 },
		},
		noRail = { [2] = true, [3] = true, [4] = true, [8] = true, [9] = true, [10] = true },
		extra = {},
		lift = { u0 = 3.7, u1 = 4.7, plane = 4.2, gapV = { 1.55, 2.95 }, meet = 2.25 },
		plaque = { 1.5, 4.5, 0, -1 },
		place = { x = 18.5, z = 43, rot = 0 }, -- GOLF v2: the lift lobby, east, by the real lift
		how = "GO WHEN THE DOORS OPEN.",
		where = "BY THE LIFT",
		nextSign = { 8.3, 1.2, -1, 0 },
	},
	{
		id = 5, name = "HUMAN RESOURCES", par = 3, line = "HR is in the area.",
		villain = "HR", dir = { 1, 0 },
		tee = { 9.25, 2.25 }, cup = { 14.7, 1.8 },
		lane = { 8.25, 15.75, 0.5, 4.0 },
		poly = { { 8.25, 0.5 }, { 15.75, 0.5 }, { 15.75, 4.0 }, { 8.25, 4.0 } },
		noRail = {},
		extra = {},
		chair = { u = 12.0 },
		plaque = { 9.25, 4.5, 0, -1 },
		place = { x = -18, z = 42.5, rot = 180 }, -- GOLF v2: the lift lobby, west, toward HR
		how = "TIME IT PAST THE CHAIR.",
		where = "BY THE BANK ROOM",
	},
}
local HOLES = GolfCourse.HOLES

GolfCourse.PAR_TOTAL = 12
GolfCourse.COUNT = #HOLES
-- GOLF v2 (2026-10-21): the holes are spread round the office (HOLES[i].place),
-- so there is no one course box any more: GolfCourse.box(i) is hole i's.
-- The rack and the board stay where the 10-16 course had them, in the old
-- course frame (ORIGIN; GolfCourse.legacyWorld): beside hole 1's tee.
GolfCourse.RACK = { 16.7, 16.6 } -- legacy frame
GolfCourse.BOARD = { 16.3, 14.0 } -- legacy frame; faces +X (onto the floor)
-- the ball return: beside the LAST hole's cup, in that hole's own frame
GolfCourse.RETURN = { 16.6, 1.8 }
GolfCourse.RETURN_HOLE = 5
GolfCourse.RETURN_FACE = { -1, 0 } -- GOLF v2: faces back up the lane (it faced the floor)
-- the balls' tints, by order on the course
GolfCourse.BALL_TINTS = {
	{ 245, 245, 242 }, { 27, 39, 80 }, { 46, 160, 150 }, { 236, 112, 99 },
	{ 240, 214, 92 }, { 182, 160, 220 }, { 150, 222, 186 }, { 112, 128, 144 },
}
GolfCourse.TINT_NAMES = { "WHITE", "NAVY", "TEAL", "CORAL", "LEMON", "LILAC", "MINT", "SLATE" }

-- the walls of hole i: { a = {u,v}, b = {u,v}, n = inward normal, t = unit along,
-- len, ground?, noCaps?, kind, rail }. Built once.
type Wall = { a: { number }, b: { number }, nu: number, nv: number, tu: number, tv: number, len: number,
	ground: boolean, noCaps: boolean, kind: string, rail: boolean }
local wallCache: { [number]: { Wall } } = {}

local function makeWall(a: { number }, b: { number }, opts: any): Wall
	local du, dv = b[1] - a[1], b[2] - a[2]
	local len = math.sqrt(du * du + dv * dv)
	local tu, tv = du / len, dv / len
	return {
		a = a, b = b, tu = tu, tv = tv, nu = -tv, nv = tu, len = len, -- the left normal: into the felt
		ground = opts.ground == true, noCaps = opts.noCaps == true,
		kind = opts.kind or "rail", rail = opts.rail ~= false,
	}
end

function GolfCourse.walls(i: number): { Wall }
	local c = wallCache[i]
	if c then return c end
	local hole = HOLES[i]
	local out: { Wall } = {}
	local poly = hole.poly
	for k = 1, #poly do
		local a, b = poly[k], poly[k % #poly + 1]
		table.insert(out, makeWall(a, b, { rail = not hole.noRail[k] }))
	end
	for _, e in ipairs(hole.extra) do
		table.insert(out, makeWall(e.a, e.b, e))
	end
	wallCache[i] = out
	return out
end

-- is (u, v) inside hole i's felt polygon
function GolfCourse.inside(i: number, u: number, v: number): boolean
	local poly = HOLES[i].poly
	local inside = false
	local j = #poly
	for k = 1, #poly do
		local a, b = poly[k], poly[j]
		if (a[2] > v) ~= (b[2] > v) then
			local x = (b[1] - a[1]) * (v - a[2]) / (b[2] - a[2]) + a[1]
			if u < x then inside = not inside end
		end
		j = k
	end
	return inside
end

-- the distance from (u, v) to the nearest wall of hole i (ground walls included)
function GolfCourse.wallDist(i: number, u: number, v: number): number
	local best = math.huge
	for _, w in ipairs(GolfCourse.walls(i)) do
		local pu, pv = u - w.a[1], v - w.a[2]
		local s = math.clamp(pu * w.tu + pv * w.tv, 0, w.len)
		local qu, qv = w.a[1] + w.tu * s, w.a[2] + w.tv * s
		best = math.min(best, math.sqrt((u - qu) ^ 2 + (v - qv) ^ 2))
	end
	return best
end

-- the three spots on a tee mat: centre and +-0.5 across the line
function GolfCourse.teeSpots(i: number): { { number } }
	local h = HOLES[i]
	local au, av = -h.dir[2], h.dir[1]
	local t = h.tee
	return { { t[1], t[2] }, { t[1] + au * 0.5, t[2] + av * 0.5 }, { t[1] - au * 0.5, t[2] - av * 0.5 } }
end

-- the hole whose felt (u, v) is on, or nil
function GolfCourse.holeAt(u: number, v: number): number?
	for i = 1, #HOLES do
		if GolfCourse.inside(i, u, v) then return i end
	end
	return nil
end

-- ═══════════════════════════════════════════════════════════════════════
-- AIM, POWER, NOISE
-- ═══════════════════════════════════════════════════════════════════════

-- yaw <-> direction, in (u, v) = world (X, Z): dir = (cos yaw, sin yaw)
function GolfCourse.dirOf(yaw: number): (number, number)
	return math.cos(yaw), math.sin(yaw)
end
function GolfCourse.yawOf(du: number, dv: number): number
	return math.atan2(dv, du)
end

-- the cursor's ping-pong: 0 at 0, 1 at period/2, 0 at period (and on)
function GolfCourse.pingPong(t: number, period: number): number
	if typeof(t) ~= "number" or t ~= t or t <= 0 then return 0 end
	if t == math.huge then return 0 end
	local per = if typeof(period) == "number" and period > 0 then period else 2.2
	local x = (t / per * 2) % 2
	return 1 - math.abs(x - 1)
end

function GolfCourse.power(held: number): number
	return GolfCourse.pingPong(held, K("METER", "PERIOD"))
end

function GolfCourse.speed(p: number): number
	local lo, hi = K("PHYS", "V_MIN"), K("PHYS", "V_MAX")
	return lo + math.clamp(p, 0, 1) * (hi - lo)
end

-- the hoop's rule: the client's hold only within HOLD_SLACK of the
-- server's own gap between "charge" and "stroke"
function GolfCourse.hold(claimed: any, served: number): number
	local slack = K("METER", "HOLD_SLACK")
	if typeof(served) ~= "number" or served ~= served or served < 0 or served == math.huge then served = 0 end
	if typeof(claimed) ~= "number" then return served end
	local c = claimed :: number
	if c ~= c or c == math.huge or c == -math.huge or c < 0 then return served end
	if math.abs(c - served) <= slack then return c end
	return served
end

-- a stroke is anything held at least TAP_TIME
function GolfCourse.isStroke(held: number): boolean
	return typeof(held) == "number" and held == held and held >= K("METER", "TAP_TIME")
end

-- the aim error's sigma, degrees: grows only in the FORCED end of the bar
function GolfCourse.aimError(p: number): number
	local from = K("METER", "FORCED_FROM")
	local base, forced = K("AIM", "ERR_BASE_DEG"), K("AIM", "ERR_FORCED_DEG")
	return base + forced * math.max(0, p - from) / math.max(1 - from, 1e-6)
end

-- a deterministic stream in [0, 1): Park-Miller (exact in doubles)
function GolfCourse.rng(seed: number): () -> number
	local s = math.floor(math.abs(tonumber(seed) or 1)) % 2147483646 + 1
	return function(): number
		s = (s * 48271) % 2147483647
		return (s - 1) / 2147483646
	end
end

-- one standard normal from the stream (Box-Muller)
function GolfCourse.gauss(r: () -> number): number
	local a = math.max(r(), 1e-12)
	local b = r()
	return math.sqrt(-2 * math.log(a)) * math.cos(2 * math.pi * b)
end

-- the server's noise on a stroke: (yaw, s0) after the aim error and the
-- power jitter, from the same stream the sim then uses
function GolfCourse.noisy(yaw: number, p: number, r: () -> number): (number, number)
	local sigma = math.rad(GolfCourse.aimError(p))
	local y = yaw + GolfCourse.gauss(r) * sigma
	local j = K("AIM", "POWER_JITTER")
	local s0 = GolfCourse.speed(p) * (1 + j * (2 * r() - 1))
	return y, s0
end

-- ═══════════════════════════════════════════════════════════════════════
-- THE MOVING OBSTACLES, on the server clock (every screen agrees)
-- ═══════════════════════════════════════════════════════════════════════

local function phaseOf(T: number, period: number): number
	return (T % period) / period
end

-- blade 0's angle from straight down, radians, clockwise seen from the tee
function GolfCourse.bladeAngle(T: number): number
	return 2 * math.pi * phaseOf(T, obst("WINDMILL", "PERIOD"))
end

function GolfCourse.windmillShut(T: number): boolean
	local n = obst("WINDMILL", "BLADES")
	local step = 2 * math.pi / n
	local m = GolfCourse.bladeAngle(T) % step
	local s = math.rad(obst("WINDMILL", "SHUT_DEG"))
	return m < s or m > step - s
end

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- the lift doors' gap, 0 .. GAP, eased: shut, opening, open, closing
function GolfCourse.doorGap(T: number): number
	local per = obst("LIFT", "PERIOD")
	local shut, move, gap = obst("LIFT", "SHUT"), obst("LIFT", "MOVE"), obst("LIFT", "GAP")
	local x = T % per
	local open = per - shut - 2 * move
	if x < shut then return 0 end
	x -= shut
	if x < move then return gap * smooth(x / move) end
	x -= move
	if x < open then return gap end
	x -= open
	return gap * (1 - smooth(x / move))
end

-- may a ball at v cross the door plane at T
function GolfCourse.doorPass(T: number, v: number): boolean
	local g = GolfCourse.doorGap(T)
	return g >= obst("LIFT", "MIN_GAP") and math.abs(v - HOLES[4].lift.meet) <= g / 2 - 0.2
end

-- the chair's base centre v and its v-speed at T (it runs on u = chair.u)
function GolfCourse.chairAt(T: number): (number, number)
	local per = obst("CHAIR", "PERIOD")
	local v0, v1 = obst("CHAIR", "V0"), obst("CHAIR", "V1")
	local mid, amp = (v0 + v1) / 2, (v1 - v0) / 2
	local a = 2 * math.pi * phaseOf(T, per)
	return mid + amp * math.sin(a), amp * 2 * math.pi / per * math.cos(a)
end

-- the floor number on the lift's LED (counts up, one floor a cycle)
function GolfCourse.liftFloor(T: number): number
	return 30 + math.floor(T / obst("LIFT", "PERIOD")) % 40
end

-- ═══════════════════════════════════════════════════════════════════════
-- THE SWEPT CIRCLE: the earliest time t in [0, 1] the ball (centre p, r)
-- moving by d touches a wall (the wall offset by r, round caps at the
-- ends). One-sided: only from the felt side.
-- ═══════════════════════════════════════════════════════════════════════
local function sweep(walls: { Wall }, pu: number, pv: number, du: number, dv: number, r: number,
	inAir: boolean): (number?, number, number, Wall?)
	local bestT: number? = nil
	local bnu, bnv = 0, 0
	local bw: Wall? = nil
	for _, w in ipairs(walls) do
		if w.ground and inAir then continue end
		-- the face
		local dist0 = (pu - w.a[1]) * w.nu + (pv - w.a[2]) * w.nv
		local dn = du * w.nu + dv * w.nv
		if dn < 0 and dist0 >= r - 1e-7 then
			local t = (dist0 - r) / -dn
			if t <= 1 and (bestT == nil or t < bestT) then
				local qu, qv = pu + du * t, pv + dv * t
				local s = (qu - w.a[1]) * w.tu + (qv - w.a[2]) * w.tv
				if s >= 0 and s <= w.len then
					bestT, bnu, bnv, bw = math.max(t, 0), w.nu, w.nv, w
				end
			end
		end
		-- the caps (a ball coming round a corner)
		if not w.noCaps then
			for _, c in ipairs({ w.a, w.b }) do
				local mu, mv = pu - c[1], pv - c[2]
				local A = du * du + dv * dv
				local B = 2 * (mu * du + mv * dv)
				local C = mu * mu + mv * mv - r * r
				if A > 1e-12 and B < 0 and C >= -1e-7 then
					local disc = B * B - 4 * A * C
					if disc >= 0 then
						local t = (-B - math.sqrt(disc)) / (2 * A)
						if t >= -1e-7 and t <= 1 and (bestT == nil or t < bestT) then
							local qu, qv = pu + du * t, pv + dv * t
							local nu, nv = qu - c[1], qv - c[2]
							local m = math.sqrt(nu * nu + nv * nv)
							if m > 1e-9 then
								bestT, bnu, bnv, bw = math.max(t, 0), nu / m, nv / m, w
							end
						end
					end
				end
			end
		end
	end
	return bestT, bnu, bnv, bw
end

-- push the centre out of any wall it overlaps (a start pressed into a rail,
-- the chair squeezing it): on the felt side only
local function unpenetrate(walls: { Wall }, pu: number, pv: number, r: number, inAir: boolean): (number, number)
	for _ = 1, 3 do
		local moved = false
		for _, w in ipairs(walls) do
			if w.ground and inAir then continue end
			local ru, rv = pu - w.a[1], pv - w.a[2]
			local s = ru * w.tu + rv * w.tv
			local d = ru * w.nu + rv * w.nv
			if s >= 0 and s <= w.len and d < r and d > -r then
				pu += w.nu * (r - d + 1e-6)
				pv += w.nv * (r - d + 1e-6)
				moved = true
			elseif not w.noCaps then
				for _, c in ipairs({ w.a, w.b }) do
					local mu, mv = pu - c[1], pv - c[2]
					local m = math.sqrt(mu * mu + mv * mv)
					if m < r - 1e-6 and m > 1e-9 and (mu * w.nu + mv * w.nv) > 0 then
						pu = c[1] + mu / m * (r + 1e-6)
						pv = c[2] + mv / m * (r + 1e-6)
						moved = true
					end
				end
			end
		end
		if not moved then break end
	end
	return pu, pv
end

local function round2(x: number): number
	return math.floor(x * 100 + 0.5) / 100
end

-- ═══════════════════════════════════════════════════════════════════════
-- THE NO-REST ZONES: where a ball may not stop, and where it goes instead
-- ═══════════════════════════════════════════════════════════════════════
function GolfCourse.noRest(i: number, u: number, v: number): (number, number, string?)
	local h = HOLES[i]
	local r = K(nil, "BALL_R")
	if h.windmill then
		local w = h.windmill
		if u > w.tunnel[1] and u < w.tunnel[2] and v > w.v0 - 0.05 and v < w.v1 + 0.05 then
			return (w.tunnel[1] + w.tunnel[2]) / 2, w.v1 + 0.25, "tunnel"
		end
		if v > 9.6 and v < 10.4 then return u, 9.5, "blades" end
	end
	if h.loop then
		local L = h.loop
		if u > L.u0 and u < L.u1 and v > L.vOut and v < L.vIn then
			return (L.u0 + L.u1) / 2, L.vIn + 0.2, "channel"
		end
	end
	if h.lift then
		local L = h.lift
		if u > L.u0 - r + 0.01 and u < L.u1 + r - 0.01 and v > L.gapV[1] and v < L.gapV[2] then
			if u < L.plane then return L.u0 - r - 0.05, v, "doors" end
			return L.u1 + r + 0.05, v, "doors"
		end
	end
	if h.chair then
		local R = obst("CHAIR", "R")
		local cu = h.chair.u
		if u > cu - R and u < cu + R then
			if u < cu then return cu - R - r - 0.05, v, "chair" end
			return cu + R + r + 0.05, v, "chair"
		end
	end
	return u, v, nil
end

-- ═══════════════════════════════════════════════════════════════════════
-- THE SIM (design §3.3): fixed step DT, a swept circle against the walls,
-- the zones. Pure and deterministic: the same arguments give the same
-- result, bit for bit.
-- ═══════════════════════════════════════════════════════════════════════
export type Result = {
	pts: { number },
	ev: { any },
	rest: { number },
	outcome: string,
	t: number,
	lip: boolean,
	hole: number,
}

function GolfCourse.simulate(i: number, start: { number }, yaw: number, s0: number, T0: number, rngIn: any): Result
	local hole = HOLES[i]
	assert(hole, "no hole " .. tostring(i))
	local rnd: () -> number = if type(rngIn) == "function" then rngIn else GolfCourse.rng(tonumber(rngIn) or 1)
	local walls = GolfCourse.walls(i)

	local r = K(nil, "BALL_R")
	local cupR = K(nil, "CUP_R")
	local DT = K("PHYS", "DT")
	local FRICTION = K("PHYS", "FRICTION")
	local RAIL_E, RAIL_T = K("PHYS", "RAIL_E"), K("PHYS", "RAIL_T")
	local REST_V = K("PHYS", "REST_V")
	local V_CAPTURE = K("PHYS", "V_CAPTURE")
	local MAX_T = K("PHYS", "MAX_T")
	local RAMP_DECEL, AIR_G, LAND_KEEP = K("PHYS", "RAMP_DECEL"), K("PHYS", "AIR_G"), K("PHYS", "LAND_KEEP")
	local SHRED_F, PIT_CLIMB = K("PHYS", "SHRED_FRICTION"), K("PHYS", "PIT_CLIMB")
	local LOOP_V, LOOP_G, LOOP_COST, LOOP_BACK = K("PHYS", "LOOP_V"), K("PHYS", "LOOP_G"), K("PHYS", "LOOP_COST"), K("PHYS", "LOOP_BACK")
	local stride = math.max(1, math.floor(1 / (DT * K("PHYS", "SAMPLE_HZ")) + 0.5))

	local pu, pv = tonumber(start[1]) or hole.tee[1], tonumber(start[2]) or hole.tee[2]
	if yaw ~= yaw or yaw == math.huge or yaw == -math.huge then yaw = 0 end
	if s0 ~= s0 or s0 < 0 then s0 = 0 end
	s0 = math.min(s0, 60)
	local du, dv = math.cos(yaw), math.sin(yaw)
	local vu, vv = du * s0, dv * s0
	local h = 0.0
	local air = false
	local vy = 0.0
	local landed = false -- the first landing after the lip keeps LAND_KEEP; the hop after it does not
	local inPit = false
	local lip = false
	local inCup = false -- inside the cup's radius this pass (one lip / horseshoe per pass)

	local ramp, pit = hole.ramp, hole.pit
	local wm, loop, lift, chair = hole.windmill, hole.loop, hole.lift, hole.chair
	local chairR = if chair then obst("CHAIR", "R") else 0
	local chairE, chairPush = obst("CHAIR", "E"), obst("CHAIR", "PUSH")
	local wmE, wmSpread = obst("WINDMILL", "E"), math.rad(obst("WINDMILL", "SPREAD_DEG"))
	local liftE = obst("LIFT", "E")

	local pts: { number } = {}
	local ev: { any } = {}
	local function sample()
		table.insert(pts, round2(pu))
		table.insert(pts, round2(pv))
		table.insert(pts, round2(h))
	end
	local function event(t: number, kind: string)
		table.insert(ev, { t = math.floor(t * 1000 + 0.5) / 1000, kind = kind, u = round2(pu), v = round2(pv) })
	end

	-- a scripted stretch (the loop, the cup's drop): pos(tau) for `dur`, then done()
	local script: any = nil

	-- start: in the pit? on the ramp?
	pu, pv = unpenetrate(walls, pu, pv, r, false)
	if pit and pv >= pit.v0 and pv < pit.v1 then
		inPit = true
		h = -pit.depth
	elseif ramp and pv > ramp.v1 and pv <= ramp.v0 then
		h = ramp.top * (ramp.v0 - pv) / (ramp.v0 - ramp.v1)
	end

	local outcome = "REST"
	local t = 0.0
	local step = 0
	sample()
	local lastRail = -1
	local lastChair = -1

	while true do
		step += 1
		t = step * DT
		local T = T0 + t

		if script then
			local tau = t - script.t0
			if tau >= script.dur then
				script.done()
				script = nil
			else
				pu, pv, h = script.at(tau)
			end
		else
			local speed = math.sqrt(vu * vu + vv * vv)
			-- friction (none in the air)
			if not air then
				local f = if inPit then SHRED_F else FRICTION
				local ns = speed - f * DT
				if ns <= 0 then
					vu, vv = 0, 0
				else
					vu, vv = vu * ns / speed, vv * ns / speed
				end
				-- the ramp pushes back down (north) while on it
				if ramp and not inPit and pv > ramp.v1 and pv <= ramp.v0 then
					vv += RAMP_DECEL * DT
				end
			end
			speed = math.sqrt(vu * vu + vv * vv)
			-- at rest (a ball never rests on the ramp: it rolls back down)
			local onSlope = ramp ~= nil and not inPit and pv > ramp.v1 and pv <= ramp.v0
			if not air and speed < REST_V and not onSlope then
				break
			end

			-- move, with the swept rails
			local ou, ov = pu, pv
			local rem = 1.0
			for _ = 1, 4 do
				local mu, mv = vu * DT * rem, vv * DT * rem
				local tHit, nu, nv, w = sweep(walls, pu, pv, mu, mv, r, air)
				if not tHit then
					pu += mu
					pv += mv
					break
				end
				pu += mu * tHit + nu * 1e-6
				pv += mv * tHit + nv * 1e-6
				local vn = vu * nu + vv * nv
				if vn < 0 then
					local tu, tv = vu - vn * nu, vv - vn * nv
					vu = tu * RAIL_T - vn * RAIL_E * nu
					vv = tv * RAIL_T - vn * RAIL_E * nv
					if -vn > 0.6 and t - lastRail > 0.05 then
						lastRail = t
						event(t, "rail")
					end
				end
				rem *= (1 - tHit)
				if rem < 1e-6 then break end
			end

			-- ── hole 1: the ramp, the flight, the pit ──
			if ramp and pit then
				if air then
					vy -= AIR_G * DT
					h += vy * DT
					local overPit = pv >= pit.v0 and pv < pit.v1
					if overPit and h <= -pit.depth then
						air = false
						inPit = true
						h = -pit.depth
						local cap = math.sqrt(2 * SHRED_F * 0.2)
						local s = math.sqrt(vu * vu + vv * vv)
						if s > cap then vu, vv = vu * cap / s, vv * cap / s end
						event(t, "pit")
					elseif not overPit and h <= 0 then
						h = 0
						if not landed then
							landed = true
							vu, vv = vu * LAND_KEEP, vv * LAND_KEEP
							event(t, "land")
							local hop = math.min(0.2 * math.abs(vy), 1.4)
							if hop > 0.4 then
								vy = hop
							else
								air = false
							end
						else
							air = false
						end
						if air == false then vy = 0 end
					end
				else
					local onRamp = not inPit and pv > ramp.v1 and pv <= ramp.v0
					if onRamp then
						h = ramp.top * (ramp.v0 - pv) / (ramp.v0 - ramp.v1)
					elseif not inPit and ov > ramp.v1 and pv <= ramp.v1 and vv < 0 then
						-- off the lip: launch at the ramp's own angle
						air = true
						landed = false
						h = ramp.top
						vy = math.abs(vv) * ramp.top / (ramp.v0 - ramp.v1)
						event(t, "ramp")
					elseif inPit then
						if pv < pit.v0 then
							-- climbing out over the pit's south edge
							local s = math.sqrt(vu * vu + vv * vv)
							if vv < 0 and s > PIT_CLIMB then
								local k = math.sqrt(s * s - PIT_CLIMB * PIT_CLIMB) / s
								vu, vv = vu * k, vv * k
								inPit = false
								h = 0
							else
								pv = pit.v0 + 1e-4
								vv = math.abs(vv) * 0.3
							end
						else
							h = -pit.depth
						end
					elseif pv >= pit.v0 and pv < pit.v1 then
						-- rolled in from the green
						inPit = true
						h = -pit.depth
						event(t, "pit")
					else
						h = 0
					end
				end
			end

			-- ── hole 2: the windmill's blades across the tunnel ──
			if wm and not air then
				local crossed = (ov < wm.plane and pv >= wm.plane) or (ov > wm.plane and pv <= wm.plane)
				if crossed and pu > wm.tunnel[1] and pu < wm.tunnel[2] and GolfCourse.windmillShut(T) then
					pu, pv = ou, ov
					vv = -vv * wmE
					local a = (rnd() * 2 - 1) * wmSpread
					local c, s = math.cos(a), math.sin(a)
					vu, vv = vu * c - vv * s, vu * s + vv * c
					event(t, "blade")
				end
			end

			-- ── hole 3: the loop ──
			if loop and not air then
				local inChannel = pu > loop.u0 and pu < loop.u1
				local south = ov > loop.vIn and pv <= loop.vIn and vv < 0
				local north = ov < loop.vOut and pv >= loop.vOut and vv > 0
				if inChannel and (south or north) then
					local s = math.sqrt(vu * vu + vv * vv)
					local sgn = if south then -1 else 1 -- along v
					local entryV = if south then loop.vIn else loop.vOut
					local u0 = pu
					local hu, hv = vu / s, vv / s
					local straight = (loop.vIn - loop.vOut) / 2
					local ring = 2 * math.pi * loop.r
					local function along(x: number): (number, number, number)
						-- x studs along the track from the entry
						if x < straight then
							return u0, entryV + sgn * x, 0
						elseif x < straight + ring then
							local phi = (x - straight) / loop.r
							local side = loop.side / 2 * (1 - math.cos(phi))
							return u0 + side, loop.centre + sgn * loop.r * math.sin(phi), loop.r * (1 - math.cos(phi))
						end
						return u0, loop.centre + sgn * (x - straight - ring), 0
					end
					local t0 = t
					if s >= LOOP_V then
						local total = straight * 2 + ring
						local out = math.sqrt(math.max(s * s - LOOP_COST, 0.25))
						event(t, "loop")
						script = {
							t0 = t0, dur = total / s,
							at = function(tau: number) return along(tau * s) end,
							done = function()
								pu, pv, h = u0, entryV + sgn * (straight * 2), 0
								-- the track straightens the line: half the angle it came in at
								local a = math.atan2(hu, math.abs(hv)) * 0.5
								vu, vv = math.sin(a) * out, sgn * math.cos(a) * out
							end,
						}
					else
						local hmax = math.min(s * s / (2 * LOOP_G), loop.r * (1 - math.cos(0.9 * math.pi)))
						local phiMax = math.acos(math.clamp(1 - hmax / loop.r, -1, 1))
						local reach = straight + phiMax * loop.r
						local dur = LOOP_BACK
						event(t, "loopfail")
						script = {
							t0 = t0, dur = dur,
							at = function(tau: number) return along(reach * math.sin(math.pi * tau / dur)) end,
							done = function()
								pu, pv, h = u0, entryV - sgn * 0.02, 0
								vu, vv = -hu * s * 0.7, -hv * s * 0.7
							end,
						}
					end
				end
			end

			-- ── hole 4: the lift doors ──
			if lift and not air then
				local crossed = (ou < lift.plane and pu >= lift.plane) or (ou > lift.plane and pu <= lift.plane)
				if crossed and pv > lift.gapV[1] and pv < lift.gapV[2] and not GolfCourse.doorPass(T, pv) then
					pu, pv = ou, ov
					vu = -vu * liftE
					event(t, "door")
				end
			end

			-- ── hole 5: the chair ──
			if chair and not air then
				local cv, cvv = GolfCourse.chairAt(T)
				local nu, nv = pu - chair.u, pv - cv
				local m = math.sqrt(nu * nu + nv * nv)
				local reach = chairR + r
				if m < reach then
					if m < 1e-6 then nu, nv, m = (if vu >= 0 then -1 else 1), 0, 1 end
					nu, nv = nu / m, nv / m
					-- the normal part bounces relative to the moving chair (e);
					-- the chair's own sideways motion swats the ball along (PUSH)
					local rn = vu * nu + (vv - cvv) * nv
					if rn < 0 then
						local cn = cvv * nv
						vu -= (1 + chairE) * rn * nu
						vv -= (1 + chairE) * rn * nv
						vu += chairPush * (0 - cn * nu)
						vv += chairPush * (cvv - cn * nv)
						if t - lastChair > 0.3 then
							lastChair = t
							event(t, "chair")
						end
					end
					pu, pv = chair.u + nu * (reach + 1e-4), cv + nv * (reach + 1e-4)
					-- the walls win over the chair; a squeezed ball goes out sideways
					local qu, qv = unpenetrate(walls, pu, pv, r, false)
					if math.abs(qu - pu) + math.abs(qv - pv) > 1e-6 then
						pu, pv = qu, qv
						local side = if pu >= chair.u then 1 else -1
						if math.sqrt((pu - chair.u) ^ 2 + (pv - cv) ^ 2) < reach then
							pu = chair.u + side * math.sqrt(math.max(reach * reach - (pv - cv) ^ 2, 0)) + side * 1e-3
							pu, pv = unpenetrate(walls, pu, pv, r, false)
						end
					end
				end
			end

			-- ── the cup ──
			if not air and not inPit and not script then
				local cu, cv = hole.cup[1], hole.cup[2]
				local d = math.sqrt((pu - cu) ^ 2 + (pv - cv) ^ 2)
				local s = math.sqrt(vu * vu + vv * vv)
				if d < cupR then
					if s < V_CAPTURE then
						outcome = "IN"
						event(t, "cup")
						local fu, fv = pu, pv
						local t0 = t
						script = {
							t0 = t0, dur = 0.25,
							at = function(tau: number)
								local k = tau / 0.25
								return fu + (cu - fu) * k, fv + (cv - fv) * k, -0.35 * k * k
							end,
							done = function()
								pu, pv, h = cu, cv, -0.35
								vu, vv = 0, 0
							end,
						}
					elseif not inCup then
						inCup = true
						local sign = if rnd() < 0.5 then -1 else 1
						local a: number
						if d < 0.5 * cupR then
							a = math.rad(15 + 20 * rnd()) * sign
							vu, vv = vu * 0.75, vv * 0.75
							event(t, "lip")
							lip = true
						else
							-- the horseshoe: round the rim, away from the cup's centre
							local cross = (pu - cu) * vv - (pv - cv) * vu
							sign = if cross >= 0 then -1 else 1
							a = math.rad(40 + 30 * rnd()) * sign
							vu, vv = vu * 0.8, vv * 0.8
							event(t, "lip")
							lip = true
						end
						local c, sn = math.cos(a), math.sin(a)
						vu, vv = vu * c - vv * sn, vu * sn + vv * c
					end
				elseif d > cupR + 0.05 then
					inCup = false
				end
			end
		end

		if step % stride == 0 then sample() end
		if outcome == "IN" and script == nil then break end
		if t >= MAX_T then break end
	end

	-- at rest: off any no-rest zone, and never in a wall
	if outcome ~= "IN" then
		pu, pv = round2(pu), round2(pv) -- the zones are judged on the rest the clients get
		local nu2, nv2, why = GolfCourse.noRest(i, pu, pv)
		if why then
			pu, pv = nu2, nv2
			h = 0
			if inPit then inPit = false end
			table.insert(ev, { t = math.floor(t * 1000 + 0.5) / 1000, kind = "moved", u = round2(pu), v = round2(pv), why = why })
		end
		pu, pv = unpenetrate(walls, pu, pv, r, false)
		pu, pv = round2(pu), round2(pv)
		if inPit then
			outcome = "PIT"
			h = -(pit :: any).depth
		elseif ramp and pv > ramp.v1 and pv <= ramp.v0 then
			h = ramp.top * (ramp.v0 - pv) / (ramp.v0 - ramp.v1)
		else
			h = 0
		end
	end
	sample()
	return {
		pts = pts,
		ev = ev,
		rest = { round2(pu), round2(pv) },
		outcome = outcome,
		t = t,
		lip = lip,
		hole = i,
	}
end

-- did this roll lip out and stop near the cup (the LIP OUT quiet line)
function GolfCourse.lipNear(i: number, res: Result): boolean
	if not res.lip or res.outcome == "IN" then return false end
	local c = HOLES[i].cup
	return math.sqrt((res.rest[1] - c[1]) ^ 2 + (res.rest[2] - c[2]) ^ 2) <= 1.5
end

-- the striker's quiet line for a roll, or nil (design §5.2)
function GolfCourse.quietLine(i: number, res: Result): (string?, string?)
	if res.outcome == "IN" then return nil, nil end
	local seen: { [string]: boolean } = {}
	for _, e in ipairs(res.ev) do seen[e.kind] = true end
	if res.outcome == "PIT" then
		return "IN THE SHREDDER", ("NEXT STROKE %d%%"):format(math.floor(K("PHYS", "SHRED_POWER") * 100 + 0.5))
	end
	if seen.blade then return "BLOCKED", "THE WINDMILL HAS A MEETING" end
	if seen.loopfail then return "#REF!", "IT CAME BACK" end
	if seen.door then return "DOORS CLOSING", "TAKE THE NEXT ONE" end
	if seen.chair then return "HR WOULD LIKE A WORD", nil end
	if GolfCourse.lipNear(i, res) then return "LIP OUT", "TOO FIRM" end
	return nil, nil
end

-- the pose after a roll that did not drop (Golf sets it, GolfPoses draws it)
function GolfCourse.restPose(i: number, res: Result): string
	if res.outcome == "PIT" then return "MISS" end
	local seen: { [string]: boolean } = {}
	for _, e in ipairs(res.ev) do seen[e.kind] = true end
	if seen.loopfail then return "MISS" end
	if seen.blade or seen.door or seen.chair then return "SHRUG" end
	if GolfCourse.lipNear(i, res) then return "LIPOUT" end
	return "CARRY"
end

-- ═══════════════════════════════════════════════════════════════════════
-- THE AIM LINE (client only): the first rail hit, at most LINE_MAX, and ONE
-- bounce stub. Static walls only; nothing about obstacles or timing.
-- ═══════════════════════════════════════════════════════════════════════
function GolfCourse.preview(i: number, pos: { number }, yaw: number): any
	local walls = GolfCourse.walls(i)
	local r = K(nil, "BALL_R")
	local maxL = K("AIM", "LINE_MAX")
	local stub = K("AIM", "BOUNCE_STUB")
	local du, dv = math.cos(yaw), math.sin(yaw)
	local pu, pv = pos[1], pos[2]
	local stat: { Wall } = {}
	for _, w in ipairs(walls) do
		if not w.ground then table.insert(stat, w) end
	end
	local t, nu, nv = sweep(stat, pu, pv, du * maxL, dv * maxL, r, false)
	if not t then
		return { from = { pu, pv }, to = { pu + du * maxL, pv + dv * maxL }, hit = nil, bounce = nil }
	end
	local hu, hv = pu + du * maxL * t, pv + dv * maxL * t
	local dn = du * nu + dv * nv
	local bu, bv = du - 2 * dn * nu, dv - 2 * dn * nv
	local su, sv = hu + nu * 1e-4, hv + nv * 1e-4
	local t2 = sweep(stat, su, sv, bu * stub, bv * stub, r, false)
	local k = t2 or 1
	return {
		from = { pu, pv },
		to = { hu, hv },
		hit = { hu, hv },
		normal = { nu, nv },
		bounce = { hu + bu * stub * k, hv + bv * stub * k },
	}
end

-- ═══════════════════════════════════════════════════════════════════════
-- WORDS
-- ═══════════════════════════════════════════════════════════════════════
function GolfCourse.scoreWord(strokes: number, par: number, capped: boolean?): string
	if capped then return "TAKE THE MULLIGAN" end
	if strokes == 1 then return "HOLE IN ONE" end
	local d = strokes - par
	if d <= -2 then return "EAGLE" end
	if d == -1 then return "BIRDIE" end
	if d == 0 then return "PAR" end
	if d == 1 then return "BOGEY" end
	if d == 2 then return "DOUBLE BOGEY" end
	return "TRIPLE BOGEY"
end

-- gold only for HOLE IN ONE and EAGLE (gold must be rare)
function GolfCourse.wordGold(word: string): boolean
	return word == "HOLE IN ONE" or word == "EAGLE"
end

-- "E", "-1", "+2"
function GolfCourse.relLabel(n: number): string
	if n == 0 then return "E" end
	if n < 0 then return ("-%d"):format(-n) end
	return ("+%d"):format(n)
end

-- the round card's title: "2 UNDER" / "EVEN PAR" / "3 OVER"
function GolfCourse.roundTitle(rel: number): string
	if rel == 0 then return "EVEN PAR" end
	if rel < 0 then return ("%d UNDER"):format(-rel) end
	return ("%d OVER"):format(rel)
end

-- the scorecard string "1,3,-,-,-" <-> { 1, 3 }
function GolfCourse.cardString(card: { [number]: number }): string
	local out = {}
	for k = 1, #HOLES do
		out[k] = if card[k] then tostring(card[k]) else "-"
	end
	return table.concat(out, ",")
end
function GolfCourse.parseCard(s: any): { [number]: number }
	local out: { [number]: number } = {}
	if typeof(s) ~= "string" then return out end
	local k = 0
	for part in string.gmatch(s, "[^,]+") do
		k += 1
		local n = tonumber(part)
		if n then out[k] = n end
	end
	return out
end
-- strokes and par over the holes played: (strokes, par, thru)
function GolfCourse.cardTotals(card: { [number]: number }): (number, number, number)
	local s, p, n = 0, 0, 0
	for k = 1, #HOLES do
		if card[k] then
			s += card[k]
			p += HOLES[k].par
			n += 1
		end
	end
	return s, p, n
end

-- distance tee -> cup, studs
function GolfCourse.length(i: number): number
	local h = HOLES[i]
	return math.sqrt((h.cup[1] - h.tee[1]) ^ 2 + (h.cup[2] - h.tee[2]) ^ 2)
end

-- ═══════════════════════════════════════════════════════════════════════
-- GOLF v2 (2026-10-21): WHERE EACH HOLE STANDS (pure; lune runs these)
-- Every hole keeps its own (u, v) frame exactly as tuned: the sim, the walls
-- and the obstacles never change. HOLES[i].place puts that frame in the
-- office: the lane's centre at world (x, z), turned `rot` degrees (a multiple
-- of 90; +u turns toward +v). Config.INTERACT.GOLF.PLACES[i] overrides it.
--   world X = x + du cos(rot) - dv sin(rot)    (du, dv) = (u, v) - lane centre
--   world Z = z + du sin(rot) + dv cos(rot)
-- A yaw (radians, (u, v) = (cos, sin)) turns the same way: world = local + rot.
-- ═══════════════════════════════════════════════════════════════════════
local function exactCS(deg: number): (number, number)
	local k = deg / 90
	if k == math.floor(k) then
		local q = k % 4
		if q == 0 then return 1, 0 end
		if q == 1 then return 0, 1 end
		if q == 2 then return -1, 0 end
		return 0, -1
	end
	local a = math.rad(deg)
	return math.cos(a), math.sin(a)
end

function GolfCourse.placeOf(i: number): any
	local o = root().PLACES
	local p = (type(o) == "table" and o[i]) or HOLES[i].place or { x = 0, z = 0, rot = 0 }
	return p
end

-- (x, z, cu, cv, cos, sin, rotDeg) of hole i's frame
local function frame(i: number): (number, number, number, number, number, number, number)
	local h = HOLES[i]
	local P = GolfCourse.placeOf(i)
	local L = h.lane
	local rot = tonumber(P.rot) or 0
	local c, s = exactCS(rot)
	return tonumber(P.x) or 0, tonumber(P.z) or 0, (L[1] + L[2]) / 2, (L[3] + L[4]) / 2, c, s, rot
end

function GolfCourse.toWorldXZ(i: number, u: number, v: number): (number, number)
	local x, z, cu, cv, c, s = frame(i)
	local du, dv = u - cu, v - cv
	return x + du * c - dv * s, z + du * s + dv * c
end

function GolfCourse.toLocalXZ(i: number, X: number, Z: number): (number, number)
	local x, z, cu, cv, c, s = frame(i)
	local dx, dz = X - x, Z - z
	return cu + dx * c + dz * s, cv - dx * s + dz * c
end

-- a direction in hole i's (u, v) as a world (x, z) direction
function GolfCourse.dirToWorld(i: number, du: number, dv: number): (number, number)
	local _, _, _, _, c, s = frame(i)
	return du * c - dv * s, du * s + dv * c
end

function GolfCourse.rotOf(i: number): number
	local _, _, _, _, _, _, rot = frame(i)
	return rot
end

-- the aim: the client and the camera work in world yaw, the sim in the hole's
function GolfCourse.yawToWorld(i: number, yaw: number): number
	return yaw + math.rad(GolfCourse.rotOf(i))
end
function GolfCourse.yawToLocal(i: number, yaw: number): number
	return yaw - math.rad(GolfCourse.rotOf(i))
end

-- hole i's footprint in world (x0, x1, z0, z1): the lane plus its rails, the
-- plaque, the NEXT sign, the HR post and (the last hole) the ball return
GolfCourse.PAD = 0.6
function GolfCourse.rectOf(i: number): (number, number, number, number)
	local h = HOLES[i]
	local L = h.lane
	local pts = { { L[1], L[3] }, { L[2], L[3] }, { L[2], L[4] }, { L[1], L[4] } }
	if h.plaque then table.insert(pts, { h.plaque[1], h.plaque[2] }) end
	if h.nextSign then table.insert(pts, { h.nextSign[1], h.nextSign[2] }) end
	if h.chair then table.insert(pts, { h.chair.u, L[4] + 0.6 }) end
	if i == GolfCourse.RETURN_HOLE then table.insert(pts, { GolfCourse.RETURN[1], GolfCourse.RETURN[2] }) end
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, p in ipairs(pts) do
		local X, Z = GolfCourse.toWorldXZ(i, p[1], p[2])
		x0, x1, z0, z1 = math.min(x0, X), math.max(x1, X), math.min(z0, Z), math.max(z1, Z)
	end
	local pad = GolfCourse.PAD
	return x0 - pad, x1 + pad, z0 - pad, z1 + pad
end

-- the flat distance from world (X, Z) to hole i's footprint (0 inside)
function GolfCourse.holeDistXZ(i: number, X: number, Z: number): number
	local x0, x1, z0, z1 = GolfCourse.rectOf(i)
	local dx = math.max(x0 - X, 0, X - x1)
	local dz = math.max(z0 - Z, 0, Z - z1)
	return math.sqrt(dx * dx + dz * dz)
end

-- the hole whose footprint (+ pad) holds world (X, Z), or nil
function GolfCourse.holeAtXZ(X: number, Z: number, pad: number?): number?
	for i = 1, #HOLES do
		if GolfCourse.holeDistXZ(i, X, Z) <= (pad or 0) then return i end
	end
	return nil
end

-- is world (X, Z) on any hole's felt (the hole, or nil)
function GolfCourse.feltAtXZ(X: number, Z: number): number?
	for i = 1, #HOLES do
		local u, v = GolfCourse.toLocalXZ(i, X, Z)
		if GolfCourse.inside(i, u, v) then return i end
	end
	return nil
end

-- the office floor and what the holes must keep off (world x0, x1, z0, z1),
-- from the 10-21 survey (docs/MINIGOLF_V2_2026-10-21.md §2). The pure check
-- "29 placement" holds every hole's footprint to these.
GolfCourse.FLOOR = { -55, 55, -48, 48 }
GolfCourse.KEEP_OUT = {
	{ "the vending machine and its fall (THE SHAKE)", -54.5, -44.4, -4.1, 0.1 },
	{ "the QA corner (TESTER)", -52.5, -46, 4.5, 10.5 },
	{ "the money pile at its biggest", -49, -35, -4.4, 8.4 },
	{ "the bank-room door lane", -44, -38, -2, 15 },
	{ "the shady stall and its carpet", -54.8, -37, -45, -27 },
	{ "the west trader desks", -32.6, -19.4, -26.7, -7.3 },
	{ "the shredder", -34.7, -32.3, -17.9, -16.1 },
	{ "the arrest aisle (z -27.17, x -35..29)", -35, 29, -27.6, -26.7 },
	{ "the bull and THE ASSEMBLE ring", -10.5, 5.3, -14.4, 0.9 },
	{ "the spawn", -5, 5, -1, 9 },
	{ "the interns' ROAM / the stunt floor", -30, 26, -26, 38 },
	{ "the east trader desks", 13.4, 26.6, -26.7, -7.3 },
	{ "the printer's desk", 45.3, 50.7, -13, -3 },
	{ "the water cooler", 51.6, 53.6, 1, 3 },
	{ "the east plant", 46.1, 51.9, 6.2, 11.8 },
	{ "the corner desk and its rug", 37.5, 50.5, -47.2, -36.8 },
	{ "the bathroom approach (the flood)", 36.5, 45.5, 6, 13 },
	{ "the puddle zone east", 28, 46, -4, 11 },
	{ "the bathroom", 26, 55, 13, 48 },
	{ "the bank room", -55, -26, 13, 48 },
	{ "the HR room", -20.5, -9.5, 18.5, 31.5 },
	{ "the lift and reception", -8, 8, 38, 48 },
	{ "the bell stand", 5.8, 9.5, 38.8, 42.5 },
	{ "the SW plant", -51.9, -46.1, -45.8, -40.2 },
}
-- the fire drill gathers within this of the lift doors (x, z, radius)
GolfCourse.EVAC = { 0.69, 47.67, 12 }

-- is the course out in this phase (the intermissions and the lobby)
function GolfCourse.openIn(phase: any): boolean
	local t = root().OPEN_PHASES
	if type(t) ~= "table" then t = DEFAULT.OPEN_PHASES end
	if phase == nil then phase = "LOBBY" end
	return t[phase] == true
end

-- the next hole's tee in world (x, z) from hole i, or nil after the last
function GolfCourse.nextTeeXZ(i: number): (number?, number?)
	local n = HOLES[i + 1]
	if not n then return nil, nil end
	return GolfCourse.toWorldXZ(i + 1, n.tee[1], n.tee[2])
end

--[[
	GOLF v2 (2026-10-21): THE POWER METER's fill. Her note: the meter "wasn't
	clear" (grey the whole time). The fill now runs grey (low) -> yellow ->
	orange -> bright red (max) with the power; the FORCED zone keeps its own
	hatching over it. Returns r, g, b (0..255). Pure: lune checks the ramp.
]]
GolfCourse.METER_RAMP = {
	{ 0.00, 150, 156, 170 }, -- grey
	{ 0.10, 150, 156, 170 },
	{ 0.35, 250, 222, 80 }, -- yellow (the mock: a longer grey ran khaki at 30%)
	{ 0.65, 248, 146, 44 }, -- orange
	{ 0.90, 255, 46, 46 }, -- bright red
	{ 1.00, 255, 46, 46 },
}
function GolfCourse.meterColour(p: number): (number, number, number)
	local R = GolfCourse.METER_RAMP
	if type(p) ~= "number" or p ~= p then p = 0 end
	p = math.clamp(p, 0, 1)
	for k = 2, #R do
		local a, b = R[k - 1], R[k]
		if p <= b[1] then
			local f = if b[1] > a[1] then (p - a[1]) / (b[1] - a[1]) else 1
			return math.floor(a[2] + (b[2] - a[2]) * f + 0.5), math.floor(a[3] + (b[3] - a[3]) * f + 0.5),
				math.floor(a[4] + (b[4] - a[4]) * f + 0.5)
		end
	end
	local z = R[#R]
	return z[2], z[3], z[4]
end

-- the readout that follows the cursor: "64%"
function GolfCourse.percent(p: number): string
	if type(p) ~= "number" or p ~= p then p = 0 end
	return ("%d%%"):format(math.floor(math.clamp(p, 0, 1) * 100 + 0.5))
end

-- ═══════════════════════════════════════════════════════════════════════
-- WORLD (Roblox only)
-- ═══════════════════════════════════════════════════════════════════════
local function origin(): (number, number, number)
	local o = root().ORIGIN or DEFAULT.ORIGIN
	if typeof(o) == "Vector3" then return o.X, o.Y, o.Z end
	return o[1], o[2], o[3]
end

-- GOLF v2 (2026-10-21): the world point of (u, v) on hole i, at ball-centre
-- height + h (or, with `y`, at y). GolfCourse.world (one course frame) is
-- gone on purpose: every caller names its hole, and a stale call errors.
function GolfCourse.at(i: number, u: number, v: number, h: number?, y: number?): Vector3
	local X, Z = GolfCourse.toWorldXZ(i, u, v)
	local fy = K(nil, "FELT_Y") + K(nil, "BALL_R")
	return Vector3.new(X, if y then y else fy + (h or 0), Z)
end

function GolfCourse.localOf(i: number, p: Vector3): (number, number)
	return GolfCourse.toLocalXZ(i, p.X, p.Z)
end

-- a direction in hole i's (u, up, v) as a world Vector3
function GolfCourse.vec(i: number, du: number, dy: number, dv: number): Vector3
	local x, z = GolfCourse.dirToWorld(i, du, dv)
	return Vector3.new(x, dy, z)
end

-- the rotation that takes the hole's frame (X = +u, Z = +v) to the world
function GolfCourse.rotCF(i: number): CFrame
	return CFrame.Angles(0, -math.rad(GolfCourse.rotOf(i)), 0)
end

-- the old one-course frame (ORIGIN): the rack, the board and the tester's
-- spots (Config.TESTER.COURSE_SPOTS) are still written in it
function GolfCourse.legacyWorld(u: number, v: number, y: number?): Vector3
	local ox, oy, oz = origin()
	return Vector3.new(ox + u, oy + (y or 0), oz + v)
end
function GolfCourse.legacyLocal(p: Vector3): (number, number)
	local ox, _, oz = origin()
	return p.X - ox, p.Z - oz
end

-- hole i's footprint as (centre, half sizes), y 0..6 (nil = hole 1)
function GolfCourse.box(i: number?): (Vector3, Vector3)
	local x0, x1, z0, z1 = GolfCourse.rectOf(i or 1)
	return Vector3.new((x0 + x1) / 2, 3, (z0 + z1) / 2), Vector3.new((x1 - x0) / 2, 3, (z1 - z0) / 2)
end

-- the hole whose footprint (+ pad) holds pos, or nil (THE BRIEFCASE's guard)
function GolfCourse.onCourse(pos: Vector3, pad: number?): number?
	return GolfCourse.holeAtXZ(pos.X, pos.Z, pad)
end

return GolfCourse
