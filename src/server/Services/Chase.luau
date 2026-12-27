--!strict
--[[
	Chase (2026-10-21) — an NPC goes to a PLAYER, who may be moving.

	The owner, of GRR MONDAYS: the bear "goes to the spot where she was when
	the event started, then to later stale positions". Every "go to the
	player" walk planned ONE path to where she stood when it was planned and
	walked all of it (the bear, the HR rep, the ghost, the briefcase
	collector), or a couple of legs of it (the firefighter, the officer),
	before looking again. A player who keeps moving was chased to where she
	had been.

	Chase.run walks the same paths (the caller's own `move`: SetPieces'
	_glide for a gliding prop like the bear, _walkPath for a Humanoid rig)
	but looks at her LIVE position every CHECK_EVERY seconds while it walks:

	  * she is in reach            -> stop: "reached"
	  * she moved more than DRIFT  -> stop this leg, plan again from here
	    from the leg's goal           to where she is NOW ("never walk to an
	                                  old position")
	  * no stand-off spot near her -> wait a moment and try again; after
	    has a path                    MAX_FAILS in a row: "unreachable"
	  * she is gone (left, dead)   -> "gone"
	  * DEADLINE seconds           -> "timeout"
	  * the scene ended (alive())  -> "dead"

	Whatever the answer, a Humanoid rig is told to stop where it stands
	(MoveTo its own position), so nothing keeps walking to an old point.
	The caller decides what a give-up looks like (the bear photographs from
	where he stopped; the firefighter leaves).

	API
	  Chase.run(sp, m, opts) -> (ok: boolean, why: string)
	    sp      the SetPieces instance (its _nav and _standOff)
	    m       the NPC model
	    opts = {
	      target   : () -> Vector3?   her live position (nil: gone)
	      alive    : () -> boolean    the scene is still on
	      move     : (path, legAlive) -> boolean   walk a path; must stop when legAlive() is false
	      reach    : number           close enough (horizontal studs)
	      radii    : { number }?      stand-off rings (default reach-1 .. reach+3)
	      nav      : ((goal) -> any)? the grid (default sp:_nav(navWidth))
	      navWidth : number?          1.6
	      legs     : number?          only the first `legs` points of each path
	      drift, checkEvery, deadline, maxFails : number?   (Config.CHASE)
	      navKey   : ((goal) -> string?)?  PRELIVE (2026-10-22): when `nav`
	                 depends on the goal (wider bounds for a player outside
	                 ROAM), its key; the grid is rebuilt when the key changes
	      stats    : table?           filled: legs, repaths, goals, navBuilds (tests)
	      log      : ((string, Vector3?) -> ())?
	    }
	  Chase.drifted(goal, live, drift) -> boolean     (pure)

	PRELIVE (2026-10-22): THE GRID IS BUILT ONCE PER CHASE. Every re-plan
	used to rebuild the whole nav grid (sp:_nav: ~418 box overlaps plus a
	raycast each), and a chase re-plans every DRIFT studs, checked every
	0.3 s: about 2,500 spatial queries a second per chasing NPC. Now the
	grid is built on the first plan and reused. It is rebuilt only after a
	plan that found no stand-off spot (something moved; the next try gets a
	fresh grid, as every try did before) or when `navKey` says the bounds
	changed. _standOff still checks the end spot live.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any

local Chase = {}

local function cfg(): any
	return Config.CHASE or {}
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- has she moved far enough from the leg's goal to plan again?
function Chase.drifted(goal: Vector3, live: Vector3, drift: number): boolean
	return flat(live - goal).Magnitude > drift
end

local function stop(m: Model)
	local hum = m:FindFirstChildOfClass("Humanoid")
	if hum and m.Parent then
		pcall(function() hum:MoveTo(m:GetPivot().Position) end)
	end
end

function Chase.run(sp: any, m: Model, o: any): (boolean, string)
	local C = cfg()
	local drift = tonumber(o.drift) or tonumber(C.DRIFT) or 2.5
	local every = tonumber(o.checkEvery) or tonumber(C.CHECK_EVERY) or 0.3
	local deadline = os.clock() + (tonumber(o.deadline) or tonumber(C.DEADLINE) or 25)
	local maxFails = tonumber(o.maxFails) or tonumber(C.MAX_FAILS) or 3
	local reach = tonumber(o.reach) or 3
	local slack = tonumber(o.slack) or 0.6
	local radii = o.radii or { math.max(reach - 1, 0.5), reach, reach + 1.5, reach + 3 }
	local farRing = 0
	for _, r in ipairs(radii) do farRing = math.max(farRing, r) end
	local stats = o.stats or {}
	stats.legs, stats.repaths, stats.goals = 0, 0, {}
	local log = o.log or function(_: string, _p: Vector3?) end

	local function finish(ok: boolean, why: string): (boolean, string)
		stop(m)
		stats.why = why
		log("chase: " .. why, if m.Parent then m:GetPivot().Position else nil)
		return ok, why
	end

	local fails = 0
	-- PRELIVE (2026-10-22): the cached grid and its key (see the header)
	local nav: any = nil
	local navKey: string? = nil
	stats.navBuilds = 0
	while true do
		if not o.alive() or not m.Parent then return finish(false, "dead") end
		if os.clock() > deadline then return finish(false, "timeout") end
		local goal = o.target()
		if not goal then return finish(false, "gone") end
		local here = m:GetPivot().Position
		if flat(goal - here).Magnitude <= reach + slack then return finish(true, "reached") end

		local key: string? = if o.navKey then o.navKey(goal) else nil
		if nav == nil or key ~= navKey then
			nav = if o.nav then o.nav(goal) else sp:_nav(tonumber(o.navWidth) or 1.6)
			navKey = key
			stats.navBuilds += 1
		end
		local path = sp:_standOff(nav, flat(here), flat(goal), radii, tonumber(o.tries) or 8)
		if not path then
			nav = nil -- PRELIVE (2026-10-22): a failed plan gets a fresh grid next time
			fails += 1
			log(("no stand-off near her (%d/%d)"):format(fails, maxFails), goal)
			if fails >= maxFails then return finish(false, "unreachable") end
			task.wait(every * 2)
			continue
		end
		fails = 0
		if o.legs and #path > o.legs then
			local cut = {}
			for i = 1, o.legs do cut[i] = path[i] end
			path = cut
		end
		stats.legs += 1
		table.insert(stats.goals, goal)
		log(("leg %d: %d points"):format(stats.legs, #path), path[#path])

		local repath, arrived = false, false
		local lastCheck = os.clock()
		local function legAlive(): boolean
			if not o.alive() or not m.Parent then return false end
			local now = os.clock()
			if now > deadline then return false end
			if now - lastCheck >= every then
				lastCheck = now
				local live = o.target()
				if not live then
					repath = true -- the loop says "gone"
					return false
				end
				if flat(live - m:GetPivot().Position).Magnitude <= reach + slack then
					arrived = true
					return false
				end
				if Chase.drifted(goal, live, drift) then
					repath = true
					return false
				end
			end
			return true
		end

		local t0 = os.clock()
		local walked = o.move(path, legAlive)
		if arrived then return finish(true, "reached") end
		-- a path that was already walked (one point) returns at once: never spin
		if os.clock() - t0 < 0.03 then task.wait(every) end
		if repath then
			stats.repaths += 1
			continue
		end
		if not o.alive() or not m.Parent then return finish(false, "dead") end
		if walked and not o.legs then
			-- the whole path is walked and she did not drift: the stand-off
			-- spot (somewhere on the rings around her) is close enough
			local live = o.target()
			if live and flat(live - m:GetPivot().Position).Magnitude <= farRing + slack + 0.5 then
				return finish(true, "reached")
			end
		end
		if not walked then task.wait(0.05) end
	end
end

return Chase
