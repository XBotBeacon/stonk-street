-- lune run tools/f2_staging_check.luau
-- OCT6 F2 (2026-10-06): the pure rules behind the camera / staging fixes
-- (src/shared/StagingRules.luau), checked without Roblox, plus the numbers
-- in ConfigLate's OCT6 F2 block. The Studio suites (Dev/Tests/Spectacle,
-- Dev/Tests/OfficeDrills, Dev/Tests/Memes) measure the real things.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local S = luau.load(fs.readFile("src/shared/StagingRules.luau"), { debugName = "StagingRules" })()
local late = fs.readFile("src/shared/ConfigLate.luau")

local fails = 0
local function ok(cond: boolean, msg: string)
	if cond then print("ok   " .. msg) else fails += 1; print("FAIL " .. msg) end
end
local function near(a: number, b: number, msg: string)
	ok(math.abs(a - b) < 1e-3, ("%s (got %.4f, want %.4f)"):format(msg, a, b))
end
local function cfgNum(key: string): number
	local v = string.match(late, key:gsub("%.", "%%.") .. "%s*=%s*([%d%.]+)")
	assert(v, "ConfigLate has no " .. key)
	return tonumber(v) :: number
end

-- ── THE ASSEMBLE SHOT: the open side ─────────────────────────────────
do
	local clear = {}
	for k = 1, 24 do clear[k] = 10 end
	for k = 3, 7 do clear[k] = 2 end    -- a wall / desks on that side
	local span = math.ceil(220 / 15)    -- 15 steps = 225 degrees
	local s = S.bestSweepStart(clear, span)
	local hitsWall = false
	for k = 0, span do
		local i = ((s - 1 + k) % 24) + 1
		if clear[i] < 10 then hitsWall = true end
	end
	ok(not hitsWall, "the 220-degree sweep starts on the open side (start step " .. s .. ")")
	-- a wall everywhere but one gap: the sweep with the best worst case
	local c2 = {}
	for k = 1, 24 do c2[k] = 3 + (k % 5) end
	local s2 = S.bestSweepStart(c2, span)
	local worst2 = math.huge
	for k = 0, span do worst2 = math.min(worst2, c2[((s2 - 1 + k) % 24) + 1]) end
	local bestWorst = 0
	for st = 1, 24 do
		local w = math.huge
		for k = 0, span do w = math.min(w, c2[((st - 1 + k) % 24) + 1]) end
		bestWorst = math.max(bestWorst, w)
	end
	near(worst2, bestWorst, "no other start has a more open worst step")
	local flat = {}
	for k = 1, 24 do flat[k] = 7 end
	ok(S.bestSweepStart(flat, span) == 1, "an open room: any start (the first)")
	near(S.orbitLift(10, 10, 3.5), 0, "not pulled in: no rise")
	near(S.orbitLift(10, 2, 3.5), 3.5, "pulled hard in: the full rise")
	local mid = S.orbitLift(10, 8, 3.5)
	ok(mid > 0 and mid < 3.5, ("pulled a little: some rise (%.2f)"):format(mid))
end

-- ── THE ELEVATOR: <= 4 s from the boss appearing to the doors ─────────
do
	local E = {
		APPEAR_PAUSE = cfgNum("Config.OFFICE_DRILLS.ELEVATOR.APPEAR_PAUSE"),
		WALK_SPEED = cfgNum("Config.OFFICE_DRILLS.ELEVATOR.WALK_SPEED"),
		MAX_WALK_SPEED = cfgNum("Config.OFFICE_DRILLS.ELEVATOR.MAX_WALK_SPEED"),
		WALK_BUDGET = cfgNum("Config.OFFICE_DRILLS.ELEVATOR.WALK_BUDGET"),
		DOOR_BEAT = cfgNum("Config.OFFICE_DRILLS.ELEVATOR.DOOR_BEAT"),
	}
	local target = cfgNum("Config.OFFICE_DRILLS.ELEVATOR.TARGET")
	ok(target <= 4, "the target is the owner's 4 s")
	-- 0.2: SetPieces:_walkTo polls arrival every 0.2 s (the worst lateness)
	for _, len in ipairs({ 0, 6, 20, 40, 57.6, 80, 140 }) do
		local speed, secs, cut = S.elevatorPace(len, E)
		local total = S.elevatorTimeline(E, secs) + 0.2
		ok(total <= target, ("walk %5.1f studs: %.1f studs/s for %.2f s%s, doors at %.2f s"):format(
			len, speed, secs, if cut then " (cut by the fade)" else "", total))
		ok(speed >= E.WALK_SPEED - 1e-6 and speed <= E.MAX_WALK_SPEED + 1e-6, "  speed inside WALK_SPEED..MAX_WALK_SPEED")
		if not cut then near(speed * secs, len, "  an uncut walk goes all the way") end
	end
	local _, _, cutShort = S.elevatorPace(10, E)
	ok(not cutShort, "a short walk is never cut")
	local _, _, cutLong = S.elevatorPace(120, E)
	ok(cutLong, "a walk across the whole office is cut by the fade")
	ok(E.WALK_SPEED >= 16, "he walks at least as fast as a player (was 8)")
end

-- ── THE BURN: the spot along the window, nearest first ───────────────
do
	local xs = S.nearestOrder(10, -46, 46, 1.5)
	near(xs[1], 10, "your own x first")
	ok(math.abs(xs[2] - 10) <= 1.5 + 1e-6 and math.abs(xs[3] - 10) <= 1.5 + 1e-6, "then a step either side")
	local inside = true
	for _, x in ipairs(xs) do if x < -46 - 1e-6 or x > 46 + 1e-6 then inside = false end end
	ok(inside, "never past the ends of the window (" .. #xs .. " candidates)")
	near(S.nearestOrder(60, -46, 46, 1.5)[1], 46, "standing past the end: the end first")
	local gap = cfgNum("Config.STUNTS.FLEX.THE_BURN.INSIDE_GAP")
	ok(gap >= 1.2, "you stand far enough in from the glass that your body is not in it")
end

-- ── THE MONEY PILE: the load is real bricks ──────────────────────────
do
	local n, l = S.loadLayout(1, 4, 5)
	ok(n == 1 and l == 1, "a sad day: one brick on the forks")
	n, l = S.loadLayout(7, 4, 5)
	ok(n == 7 and l == 2, "seven bricks, two layers")
	n, l = S.loadLayout(140, 4, 5)
	ok(n == 20 and l == 5, "a rich day: capped at 4 x 5 on the pallet")
	ok(not string.find(fs.readFile("src/server/Services/Spectacle.luau"), "Enum.Material.Glass", 1, true),
		"no glass placeholder load left in Spectacle")
end

-- ── THE GROUP PHOTO: the camera is never inside the camcorder ────────
do
	-- assets/blender/props/batch13.py: the hood is lathed from 0.70 to 0.88
	-- in front of the body's centre (the PHO_Camera pivot)
	local HOOD_END = 0.70 + 0.18
	local NEAR = 0.1
	local clearD = cfgNum("Config.SPECTACLE.GROUP_PHOTO.LENS_CLEAR")
	local push = cfgNum("Config.SPECTACLE.GROUP_PHOTO.PUSH")
	local a, b = S.photoStart(clearD, push)
	ok(0.4 < HOOD_END, "the old start (0.4 in front of the pivot) was inside the hood: the ring")
	ok(a > HOOD_END + NEAR, ("the shot starts %.2f in front, past the hood (%.2f) and the near plane"):format(a, HOOD_END))
	ok(b > a, "it still pushes in")
end

print(if fails == 0 then "\nall good" else ("\n%d failed"):format(fails))
process.exit(if fails > 0 then 1 else 0)
