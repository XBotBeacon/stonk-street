--!strict
--[[
	Screensaver (OFFICE GAMES, 2026-10-15) — THE CORNER's path maths. Pure:
	no instances, no clock, so the server plans, every client draws the same
	path, and the tests measure it. docs/OFFICE_GAMES_2026-10-15.md.

	The box is normalised: the logo's top-left corner lives in
	[0, W] x [0, H] with W = 1 - LW and H = 1 - LH. Every TV, whatever its
	aspect, draws the same path in Scale.

	A bouncing logo is a straight line in the UNFOLDED plane (reflection is
	a fold), so "the logo's corner touches a screen corner" means "the
	unfolded line passes through a lattice point (i*W, j*H)", and the logo's
	distance to the nearest screen corner is the unfolded distance to the
	nearest lattice point. That is all the planner does:

	  HIT    pick hitAt and a velocity, then put the line through the
	         lattice point at hitAt (x0, y0 solved backwards). Which corner
	         it is follows from the lattice point's parity. Retried until no
	         earlier approach comes within EARLY of a corner.
	  MISS   twice by a hair: the line is aimed along a lattice vector D and
	         turned by asin(2d / |D|), so it passes one lattice point at
	         perpendicular distance d (= NEAR_MISS) and the next one at d on
	         the other side, |D| / speed later. Retried until nothing else
	         comes within d/2 in [0, SECONDS].

	    local plan = Screensaver.plan(seed, hit, Config.OFFICE_GAMES.CORNER)
	    local x, y, bounces = Screensaver.at(plan, t)
]]

local Screensaver = {}

local EARLY = 0.08 -- a hit plan never comes this close to a corner before hitAt
local STEP = 0.01 -- s, the numeric check's step (0.002 of the screen at speed)

-- fold the unfolded coordinate u into [0, w]
local function tri(u: number, w: number): number
	if w <= 0 then return 0 end
	local m = u % (2 * w)
	return if m <= w then m else 2 * w - m
end
Screensaver.tri = tri

local function n(v: any, d: number): number
	local x = tonumber(v)
	return if x == nil then d else x
end

local function box(cfg: any): (number, number)
	return 1 - n(cfg.LW, 0.26), 1 - n(cfg.LH, 0.12)
end
Screensaver.box = box

-- distance from the logo's corner (x, y) to the nearest screen corner
function Screensaver.cornerDist(x: number, y: number, W: number, H: number): number
	local dx = math.min(x, W - x)
	local dy = math.min(y, H - y)
	return math.sqrt(dx * dx + dy * dy)
end

-- where the logo is at t (seconds since t0), and how many walls it has hit.
-- A hit plan freezes in its corner from hitAt on.
function Screensaver.at(plan: any, t: number): (number, number, number)
	local W, H = plan.W, plan.H
	local tt = math.max(t, 0)
	if plan.hit and tt >= plan.hitAt then tt = plan.hitAt end
	local ux = plan.x0 + plan.vx * tt
	local uy = plan.y0 + plan.vy * tt
	local bx = math.abs(math.floor(ux / W) - math.floor(plan.x0 / W))
	local by = math.abs(math.floor(uy / H) - math.floor(plan.y0 / H))
	return tri(ux, W), tri(uy, H), bx + by
end

-- the closest approach to any corner over [a, b]: (distance, time)
function Screensaver.closest(plan: any, a: number, b: number): (number, number)
	local best, at = math.huge, a
	local t = a
	while t <= b + 1e-9 do
		local x, y = Screensaver.at(plan, t)
		local d = Screensaver.cornerDist(x, y, plan.W, plan.H)
		if d < best then best, at = d, t end
		t += STEP
	end
	return best, at
end

-- every local minimum of the corner distance under `below`, in order:
-- { { t, d } }
function Screensaver.approaches(plan: any, below: number, a: number?, b: number?): { { number } }
	local out = {}
	local t0, t1 = a or 0, b or plan.seconds
	local prev2, prev1 = math.huge, math.huge
	local t = t0
	while t <= t1 + STEP do
		local x, y = Screensaver.at(plan, t)
		local d = Screensaver.cornerDist(x, y, plan.W, plan.H)
		if prev1 < below and prev1 <= prev2 and prev1 <= d then
			table.insert(out, { t - STEP, prev1 })
		end
		prev2, prev1 = prev1, d
		t += STEP
	end
	return out
end

local function speeds(cfg: any): (number, number)
	local s = cfg.SPEED
	if typeof(s) == "table" then return n(s[1], 0.17), n(s[2], 0.12) end
	return 0.17, 0.12
end

local function window(cfg: any): (number, number)
	local w = cfg.HIT_AT
	if typeof(w) == "table" then return n(w[1], 13), n(w[2], 19) end
	return 13, 19
end

local function hitPlan(rng: Random, cfg: any, W: number, H: number, secs: number): any
	local sx, sy = speeds(cfg)
	local lo, hi = window(cfg)
	local plan: any = nil
	for _ = 1, 20 do
		local vx = sx * (0.92 + 0.16 * rng:NextNumber()) * (if rng:NextNumber() < 0.5 then -1 else 1)
		local vy = sy * (0.92 + 0.16 * rng:NextNumber()) * (if rng:NextNumber() < 0.5 then -1 else 1)
		local T = lo + (hi - lo) * rng:NextNumber()
		local i = math.ceil(vx * T / W)
		local j = math.ceil(vy * T / H)
		local x0 = math.clamp(i * W - vx * T, 0, W)
		local y0 = math.clamp(j * H - vy * T, 0, H)
		plan = {
			hit = true, W = W, H = H, x0 = x0, y0 = y0, vx = vx, vy = vy,
			hitAt = T, resolveAt = T, seconds = secs,
			corner = { if i % 2 == 0 then 0 else 1, if j % 2 == 0 then 0 else 1 },
		}
		if (Screensaver.closest(plan, 0, math.max(T - 0.6, 0))) >= EARLY then return plan end
	end
	return plan
end

local function missPlan(rng: Random, cfg: any, W: number, H: number, secs: number): any
	local sx, sy = speeds(cfg)
	local lo, hi = window(cfg)
	local d = n(cfg.NEAR_MISS, 0.025)
	local plan: any = nil
	for _ = 1, 20 do
		local a = if rng:NextNumber() < 0.5 then 1 else 2
		local dx = (if rng:NextNumber() < 0.5 then -1 else 1) * a * W
		local dy = (if rng:NextNumber() < 0.5 then -1 else 1) * H
		local L = math.sqrt(dx * dx + dy * dy)
		local s = math.sqrt(sx * sx + sy * sy) * (0.95 + 0.1 * rng:NextNumber())
		local gap = L / s
		local t1lo = math.max(4, lo - 6)
		local t1hi = math.min(hi, secs - 1.5 - gap)
		if t1hi < t1lo then continue end
		local T1 = t1lo + (t1hi - t1lo) * rng:NextNumber()
		-- turned off the lattice vector so the two lattice points sit at +d and -d
		local th = math.asin(math.clamp(2 * d / L, -1, 1))
		local ux, uy = dx / L, dy / L
		local vxh = ux * math.cos(th) - uy * math.sin(th)
		local vyh = ux * math.sin(th) + uy * math.cos(th)
		local vx, vy = s * vxh, s * vyh
		local nx, ny = -vyh, vxh
		local i = math.ceil((vx * T1 + d * nx) / W)
		local j = math.ceil((vy * T1 + d * ny) / H)
		local x0 = i * W - vx * T1 - d * nx
		local y0 = j * H - vy * T1 - d * ny
		if x0 < 0 or x0 > W or y0 < 0 or y0 > H then continue end
		local T2 = T1 + (dx * vxh + dy * vyh) / s
		plan = {
			hit = false, W = W, H = H, x0 = x0, y0 = y0, vx = vx, vy = vy,
			hitAt = T1, misses = { T1, T2 }, resolveAt = T2, seconds = secs,
			corner = { if i % 2 == 0 then 0 else 1, if j % 2 == 0 then 0 else 1 },
		}
		local close = Screensaver.closest(plan, 0, secs)
		local first = Screensaver.approaches(plan, 0.05)[1]
		if close >= d / 2 and first and first[2] >= 0.02 and first[2] <= 0.03 then return plan end
	end
	return plan
end

--[[
	The plan for a seed: { hit, W, H, x0, y0, vx, vy, hitAt, resolveAt,
	seconds, corner = { cx, cy } (0 = left/top, 1 = right/bottom),
	misses = { t1, t2 } (miss only) }. Plain numbers and tables, so it
	crosses the remote as is.
]]
function Screensaver.plan(seed: number, hit: boolean, cfg: any?): any
	local c = cfg or {}
	local W, H = box(c)
	local secs = n(c.SECONDS, 24)
	local rng = Random.new(math.floor(seed))
	if hit then return hitPlan(rng, c, W, H, secs) end
	return missPlan(rng, c, W, H, secs)
end

return Screensaver
