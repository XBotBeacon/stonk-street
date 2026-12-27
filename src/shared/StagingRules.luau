--!strict
--[[
	StagingRules — OCT6 F2 (the owner's 2026-10-06 playtest: camera and
	staging). The pure numbers behind four fixes, so they can be checked
	without Roblox (tools/f2_staging_check.luau, lune) and by the Studio
	suites. No services, no instances, no Roblox datatypes.

	  bestSweepStart(clear, sweepSteps) -> step
	      THE ASSEMBLE SHOT orbits 220 degrees round the group. `clear[k]` is
	      how far the lens can get from the group's centre at step k (k = 1..n,
	      evenly round the circle) before it meets the map. Returns the step
	      (1-based) to START the sweep at so the worst step of the sweep is as
	      open as possible (ties: the most open sweep overall). The open side.
	  orbitLift(want, got, maxLift) -> number
	      when the lens is pulled in (got < want), raise it this much so it
	      looks down over the furniture instead of sitting in it.
	  elevatorPace(pathLen, E) -> (speed, seconds, cut)
	      THE ELEVATOR's walk to the lift: the boss walks at E.WALK_SPEED, up
	      to E.MAX_WALK_SPEED, to fit E.WALK_BUDGET seconds. If even the top
	      speed does not fit, `cut` is true: walk the budget, then the screen
	      goes to black at the doors (the fade covers the rest of the way).
	  elevatorTimeline(E, walkSeconds) -> number
	      seconds from the boss appearing to the doors closing (the fade):
	      APPEAR_PAUSE + walk + DOOR_BEAT. The owner's target is <= 4 s.
	  nearestOrder(x, lo, hi, step) -> { number }
	      candidate x positions along a wall, nearest `x` first, inside lo..hi
	      (THE BURN looks for a clear spot inside the window near you).
	  loadLayout(bricks, perLayer, maxLayers) -> (count, layers)
	      THE MONEY PILE's load on the pallet: how many cash bricks ride in
	      on the forks (one per heap brick, capped), in how many layers.
	  photoStart(lensClear, push) -> (start, finish)
	      THE GROUP PHOTO's camera, as distances in front of the camcorder's
	      pivot (toward the group): it starts clear of the lens hood and
	      pushes in from there, never through the hood.
]]

local StagingRules = {}

function StagingRules.bestSweepStart(clear: { number }, sweepSteps: number): number
	local n = #clear
	if n == 0 then return 1 end
	local span = math.clamp(math.floor(sweepSteps), 0, n - 1)
	local best, bestMin, bestSum = 1, -math.huge, -math.huge
	for s = 1, n do
		local mn, sum = math.huge, 0
		for k = 0, span do
			local v = clear[((s - 1 + k) % n) + 1]
			mn = math.min(mn, v)
			sum += v
		end
		if mn > bestMin + 1e-6 or (math.abs(mn - bestMin) <= 1e-6 and sum > bestSum + 1e-6) then
			best, bestMin, bestSum = s, mn, sum
		end
	end
	return best
end

function StagingRules.orbitLift(want: number, got: number, maxLift: number): number
	if got >= want - 1e-3 or want <= 0 then return 0 end
	local short = (want - got) / want
	return math.clamp(short * maxLift * 1.6, 0, maxLift)
end

function StagingRules.elevatorPace(pathLen: number, E: any): (number, number, boolean)
	local base = tonumber(E.WALK_SPEED) or 16
	local top = math.max(tonumber(E.MAX_WALK_SPEED) or 24, base)
	local budget = math.max(tonumber(E.WALK_BUDGET) or 2.4, 0.1)
	local len = math.max(pathLen, 0)
	local speed = math.clamp(len / budget, base, top)
	local seconds = len / speed
	if seconds <= budget + 1e-6 then return speed, seconds, false end
	return top, budget, true
end

function StagingRules.elevatorTimeline(E: any, walkSeconds: number): number
	return (tonumber(E.APPEAR_PAUSE) or 0.5) + walkSeconds + (tonumber(E.DOOR_BEAT) or 0.5)
end

function StagingRules.nearestOrder(x: number, lo: number, hi: number, step: number): { number }
	local out = {}
	local s = math.max(step, 0.1)
	local x0 = math.clamp(x, lo, hi)
	table.insert(out, x0)
	local k = 1
	while true do
		local added = false
		local a, b = x0 - k * s, x0 + k * s
		if a >= lo - 1e-6 then table.insert(out, a) added = true end
		if b <= hi + 1e-6 then table.insert(out, b) added = true end
		if not added then break end
		k += 1
	end
	return out
end

function StagingRules.loadLayout(bricks: number, perLayer: number, maxLayers: number): (number, number)
	local per = math.max(math.floor(perLayer), 1)
	local cap = per * math.max(math.floor(maxLayers), 1)
	local count = math.clamp(math.floor(bricks), 1, cap)
	return count, math.ceil(count / per)
end

function StagingRules.photoStart(lensClear: number, push: number): (number, number)
	local start = math.max(lensClear, 0)
	return start, start + math.max(push, 0)
end

return StagingRules
