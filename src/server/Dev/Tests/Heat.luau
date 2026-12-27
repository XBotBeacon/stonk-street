--!nonstrict
--[[
	Heat — the ladder, the patrol and the arrest as a cut (2026-09-29).

	What is measured:
	  * each rung sends exactly its officers out of the lift (1 / 2 / 3), each
	    first seen at the lift's step-out spot, inside ARRIVE_BY seconds
	  * a rung dropped sends its officers home, with the 5-point hysteresis
	    holding them in between
	  * no officer part can collide with a player (BS_Actors x BS_Players)
	  * no patrol arrival rings the ding (ArrestStaging.dingCount)
	  * the bell clears every patrol and closes the doors
	  * at Heat 95 with a fixed seed, the DANGER roll arrests on exactly the
	    second the same seed predicts
	  * an arrest on the real player: the patrol closes in before the ding,
	    the officer walks, the victim is walked to the lift and put in the
	    cell, and release puts them back where they were cuffed with control

	Every heat gain here is attributed to "Ghost", a username nobody in the
	server has, so the patrol's suspect and any DANGER arrest land on nobody.
	Only the last test moves the real player, and it gives them back.

	These need Main's two ladder lines (merge2/heat.md). Without them they
	SKIP with that reason rather than failing for a reason that is not code.
]]

local PhysicsService = game:GetService("PhysicsService")
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))  -- OCT6 OWNER

local GHOST = "Ghost"
local ARRIVE_BY = 10      -- three officers: 1.1 s of doors + 2 x 1.6 s apart + slack
local BELL_BY = 11        -- ArrestStaging BELL_EXIT (8) + the watchdog + a poll

local function services(t)
	local heat = t.needService("heat")
	local arrest = t.needService("arrest")
	if not arrest.setPatrolProvider or arrest._patrolProvider == nil then
		t.skip("Main does not wire arrest:setPatrolProvider yet (merge2/heat.md)")
	end
	return heat, arrest
end

-- Heat to exactly `value`, all of it attributed to GHOST.
-- Move the meter straight to `value` from where it is. NOT reduce-to-zero-
-- then-accrue: the detour through 0 legitimately drops the rung, so the
-- hysteresis test measured the detour, not the hysteresis (72 read as
-- INVESTIGATED because the meter had just been at 0).
local function setHeat(t, heat, value)
	local mult = (heat.difficulty and heat.difficulty.heatMult) or 1
	if mult <= 0 then mult = 1 end
	if value < heat.value then
		heat:reduce(heat.value - value, "TestRunner")
	elseif value > heat.value then
		heat:accrue((value - heat.value) / mult, "TestRunner", GHOST)
	end
	t.near(heat.value, value, 0.01, "Heat set")
end

local function freshFloor(t, arrest, heat)
	arrest:clearPatrol(true)
	t.cleanup(function()
		heat:setSeed(nil)
		-- let an arrest this test started finish before the next test's run
		-- (under the runner's 12 s cleanup timeout; the tests that arrest
		-- already wait for the cell themselves)
		local deadline = os.clock() + 10
		while (heat._arresting or arrest:isActive()) and os.clock() < deadline do task.wait(0.1) end
		arrest:clearPatrol(true)
	end)
end

local function onDuty(arrest)
	local n = 0
	for _, row in ipairs(arrest:patrolReport()) do
		if not row.leaving and row.model and row.model.Parent then n += 1 end
	end
	return n
end

local function flatDist(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function solidParts(model: Instance): { string }
	local bad = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			local ok, collides = pcall(function()
				return PhysicsService:CollisionGroupsAreCollidable(d.CollisionGroup, "BS_Players")
			end)
			if not ok or collides then
				table.insert(bad, ("%s[%s]"):format(d.Name, d.CollisionGroup))
			end
		end
	end
	return bad
end

return {
	suite = "Heat",
	order = 55,
	tests = {
		{
			name = "each rung sends its officers out of the lift",
			slow = true,
			run = function(t)
				local heat, arrest = services(t)
				t.startRun()
				freshFloor(t, arrest, heat)
				local liftOut = arrest:_liftOut()
				for _, case in ipairs({ { 30, 1, "WATCHED" }, { 55, 2, "INVESTIGATED" }, { 80, 3, "SURROUNDED" } }) do
					local value, want, id = case[1], case[2], case[3]
					local t0 = os.clock()
					setHeat(t, heat, value)
					t.eq(heat:patrolState().id, id, "rung at Heat " .. value)
					t.waitFor(function() return arrest:patrolCount() == want end, ARRIVE_BY,
						("%d officer(s) at Heat %d (have %d)"):format(want, value, arrest:patrolCount()))
					t.log(("Heat %d: %d officer(s) out in %.1fs"):format(value, want, os.clock() - t0))
					task.wait(1.0)
					t.eq(arrest:patrolCount(), want, "officers a second later at Heat " .. value)
					for _, row in ipairs(arrest:patrolReport()) do
						t.assert(row.spawnPos and flatDist(row.spawnPos, liftOut) <= 1.5,
							("%s first appeared %s, not at the lift %s"):format(row.name, t.fmt(row.spawnPos), t.fmt(liftOut)))
					end
				end
				local roles = {}
				for _, row in ipairs(arrest:patrolReport()) do roles[row.slot] = row.role end
				t.eq(roles[3], "post", "SURROUNDED's third officer stands at the lift")
				t.eq(roles[1], "patrol", "officer 1 patrols")
			end,
		},
		{
			-- OCT6 OWNER: "the current one looks minimal". The patrol is
			-- NpcFactory's dressed R15 SET_Officer (her police hat + vest,
			-- Config.OUTFITS.POLICE) on the R15 walk; COP_Officer (R6) is the
			-- fallback, and the arrest's own officer stays COP_Officer.
			name = "the patrol is the dressed R15 officer (hat + vest)",
			slow = true,
			timeout = 60,
			run = function(t)
				local heat, arrest = services(t)
				local ServerStorage = game:GetService("ServerStorage")
				-- NpcFactory builds at boot (Main); give it time to publish
				t.waitFor(function()
					local f = ServerStorage:FindFirstChild("SetPieces")
					return f ~= nil and f:GetAttribute("NpcFactoryDone") == true
				end, 25, "NpcFactory never finished (ServerStorage.SetPieces.NpcFactoryDone)")
				t.startRun()
				freshFloor(t, arrest, heat)
				setHeat(t, heat, 30)
				t.waitFor(function() return arrest:patrolCount() == 1 end, ARRIVE_BY, "one officer at Heat 30")
				t.log(("patrol rig: %s (%s)"):format(tostring(arrest.patrolRig), tostring(arrest.patrolRigWhy)))
				local row = arrest:patrolReport()[1]
				local m = row and row.model
				t.assert(m ~= nil, "no patrol model")
				t.eq(m:GetAttribute("BSOfficerRig"), "SET_Officer",
					"patrol rig (fell back because: " .. tostring(arrest.patrolRigWhy) .. ")")
				local hum = m:FindFirstChildOfClass("Humanoid")
				t.assert(hum and hum.RigType == Enum.HumanoidRigType.R15, "the patrol officer is not R15")
				t.eq(m:GetAttribute("CopHat"), true, "the police hat is on")
				t.eq(m:GetAttribute("CopVest"), true, "the police vest is on")
				local acc = 0
				for _, c in ipairs(m:GetChildren()) do
					if c:IsA("Accessory") then acc += 1 end
				end
				t.assert(acc >= 2, ("only %d accessories on the patrol officer"):format(acc))
				-- standing, not floating or sunk (the R15 feet rule)
				task.wait(1.5)
				local foot = m:FindFirstChild("LeftFoot")
				if foot and foot:IsA("BasePart") then
					local bottom = foot.Position.Y - foot.Size.Y / 2
					t.log(("left foot bottom at y %.2f"):format(bottom))
					t.assert(math.abs(bottom) < 1.0, ("feet at y %.2f, not on the floor"):format(bottom))
				end
				-- a track is running (idle or walk) from the R15 defaults
				local animator = hum and hum:FindFirstChildOfClass("Animator")
				local ids = {}
				if animator then
					for _, tr in ipairs(animator:GetPlayingAnimationTracks()) do
						table.insert(ids, tr.Animation and tr.Animation.AnimationId or "?")
					end
				end
				t.log("playing: " .. table.concat(ids, ", "))
				t.assert(#ids > 0, "the patrol officer plays no animation")

				-- the fallback: a missing R15 template gives COP_Officer and says why
				local O = Config.OFFICERS
				t.assert(type(O) == "table", "Config.OFFICERS missing (ConfigLate not synced?)")
				local was = O.PATROL_RIG
				t.cleanup(function() O.PATROL_RIG = was end)
				O.PATROL_RIG = "SET_Officer_DoesNotExist"
				local tpl, name, why = arrest:_patrolTemplate()
				O.PATROL_RIG = was
				t.eq(name, "COP_Officer", "fallback rig")
				t.assert(tpl ~= nil, "ServerStorage.COP_Officer is missing (the fallback)")
				t.log("fallback reason: " .. tostring(why))
			end,
		},
		{
			name = "no officer can collide with a player",
			run = function(t)
				local heat, arrest = services(t)
				t.startRun()
				freshFloor(t, arrest, heat)
				setHeat(t, heat, 80)
				t.waitFor(function() return arrest:patrolCount() == 3 end, ARRIVE_BY, "three officers")
				local parts = 0
				for _, row in ipairs(arrest:patrolReport()) do
					local bad = solidParts(row.model)
					t.assert(#bad == 0, row.name .. " collides with BS_Players: " .. table.concat(bad, ", "))
					for _, d in ipairs(row.model:GetDescendants()) do
						if d:IsA("BasePart") then parts += 1 end
					end
				end
				t.log(("%d officer parts, none collidable with BS_Players"):format(parts))
				t.assert(parts > 0, "no officer parts to check")
			end,
		},
		{
			-- 2026-09-30: patrol officers brushed traders' VehicleSeats and sat
			-- down in them (Patrol1 at 11 s, Patrol2 at 20 s), and a seated
			-- officer cannot walk — he missed the converge of the next arrest.
			name = "no officer sits down in a trader's chair",
			slow = true,
			timeout = 45,
			run = function(t)
				local heat, arrest = services(t)
				t.startRun()
				freshFloor(t, arrest, heat)
				setHeat(t, heat, 80)
				t.waitFor(function() return arrest:patrolCount() == 3 end, ARRIVE_BY, "three officers")
				for _, row in ipairs(arrest:patrolReport()) do
					local hum = row.model:FindFirstChildOfClass("Humanoid")
					t.assert(hum and not hum:GetStateEnabled(Enum.HumanoidStateType.Seated),
						row.name .. " is allowed to sit")
				end
				local sat = {}
				local t0 = os.clock()
				while os.clock() - t0 < 22 do
					for _, row in ipairs(arrest:patrolReport()) do
						local hum = row.model and row.model:FindFirstChildOfClass("Humanoid")
						if hum and hum.SeatPart then sat[row.name] = hum.SeatPart:GetFullName() end
					end
					task.wait(0.25)
				end
				local list = {}
				for name, seat in pairs(sat) do table.insert(list, name .. " in " .. seat) end
				t.assert(#list == 0, "an officer sat down: " .. table.concat(list, "; "))
			end,
		},
		{
			name = "no patrol arrival rings the ding",
			run = function(t)
				local heat, arrest = services(t)
				t.startRun()
				freshFloor(t, arrest, heat)
				local dings = arrest.dingCount
				local arrivals = arrest.patrolArrivals
				local sawOpen = false
				t.connect(game:GetService("RunService").Heartbeat, function()
					if arrest.doorsOpen then sawOpen = true end
				end)
				setHeat(t, heat, 80)
				t.waitFor(function() return arrest:patrolCount() == 3 end, ARRIVE_BY, "three officers")
				t.eq(arrest.patrolArrivals - arrivals, 3, "patrol arrivals counted")
				t.eq(arrest.dingCount - dings, 0, "dings during three patrol arrivals")
				t.assert(sawOpen, "the doors never opened for the officers")
				t.waitFor(function() return not arrest.doorsOpen end, 6, "doors closed behind them")
			end,
		},
		{
			name = "a rung dropped sends officers home, with hysteresis",
			slow = true,
			run = function(t)
				local heat, arrest = services(t)
				t.startRun()
				freshFloor(t, arrest, heat)
				setHeat(t, heat, 80)
				t.waitFor(function() return arrest:patrolCount() == 3 end, ARRIVE_BY, "three officers")
				-- 72 is inside SURROUNDED's band (75 - 5 = 70): nobody moves
				setHeat(t, heat, 72)
				task.wait(3)
				t.eq(onDuty(arrest), 3, "officers on duty at 72 (hysteresis)")
				-- 60: INVESTIGATED; the lift post goes home
				local t0 = os.clock()
				setHeat(t, heat, 60)
				t.waitFor(function() return arrest:patrolCount() == 2 end, 22, "down to two at Heat 60")
				t.log(("60: one officer gone in %.1fs"):format(os.clock() - t0))
				for _, row in ipairs(arrest:patrolReport()) do
					t.assert(row.slot ~= 3, "the lift post should be the one that left")
				end
				t0 = os.clock()
				setHeat(t, heat, 10)
				t.waitFor(function() return arrest:patrolCount() == 0 end, 22, "nobody left at Heat 10")
				t.log(("10: floor clear in %.1fs"):format(os.clock() - t0))
				t.waitFor(function() return not arrest.doorsOpen end, 4, "doors closed after the last one")
				t.eq(arrest._holds, 0, "no door holds left")
			end,
		},
		{
			name = "the bell clears every patrol",
			run = function(t)
				local heat, arrest = services(t)
				t.startRun()
				freshFloor(t, arrest, heat)
				setHeat(t, heat, 55)
				t.waitFor(function() return arrest:patrolCount() == 2 end, ARRIVE_BY, "two officers")
				local t0 = os.clock()
				t.bell()
				t.eq(heat:patrolState().officers, 0, "officers wanted after the bell")
				t.waitFor(function() return arrest:patrolCount() == 0 end, BELL_BY, "patrol still on the floor after the bell")
				t.log(("floor clear %.1fs after the bell"):format(os.clock() - t0))
				t.waitFor(function() return not arrest.doorsOpen end, 3, "doors left open after the bell")
				task.wait(2)
				t.eq(arrest:patrolCount(), 0, "an officer came back during the shop")
			end,
		},
		{
			name = "at Heat 95 a seeded DANGER roll arrests on the predicted second",
			slow = true,
			run = function(t)
				local heat, arrest = services(t)
				t.startRun()
				freshFloor(t, arrest, heat)
				local p = heat.dangerChance(95, 1)
				t.near(p, 1 - math.exp(-heat.hazard(95)), 1e-9, "per-roll chance")
				-- find a seed whose first success is on roll 2..8, with the same
				-- Random the service will use
				local seed, k = nil, nil
				for s = 1, 2000 do
					local r = Random.new(s)
					local n = 0
					repeat n += 1 until r:NextNumber() < p or n > 8
					if n >= 2 and n <= 8 then seed, k = s, n break end
				end
				t.assert(seed ~= nil, "no seed in 1..2000 lands on roll 2..8")
				t.log(("seed %d: p = %.4f per second, predicts roll %d"):format(seed, p, k))
				local dings = arrest.dingCount
				local rolls0 = heat.dangerRolls
				heat:setSeed(seed)
				setHeat(t, heat, 95)
				local t0 = os.clock()
				t.waitFor(function() return heat._arresting end, k + 4, "no DANGER arrest")
				local at = os.clock() - t0
				t.log(("arrested %.2fs after Heat 95 (predicted %d s)"):format(at, k))
				t.eq(heat.dangerRolls - rolls0, k, "rolls taken")
				t.assert(at >= k - 0.5 and at <= k + 1.2, ("arrest at %.2fs, expected %d s"):format(at, k))
				t.waitFor(function() return arrest.dingCount - dings == 1 end, 5, "the arrest's ding")
				t.waitFor(function() return heat:isJailed(GHOST) end, 12, "Ghost reached the cell")
				t.eq(heat.value, 0, "the meter resets with the arrest")
				t.eq(arrest.dingCount - dings, 1, "exactly one ding for one arrest")
			end,
		},
		{
			name = "an arrest walks the player to the lift, into the cell, and back",
			slow = true,
			timeout = 120,
			run = function(t)
				local heat, arrest = services(t)
				if heat._pacer == nil then
					t.skip("Main does not wire heat:setArrestPacer yet (merge2/heat.md)")
				end
				local plr, _char, root, hum = t.needCharacter()
				t.startRun()
				freshFloor(t, arrest, heat)
				t.cleanup(function()
					-- whatever happened, the player leaves this test free
					if heat:isJailed(plr.Name) then heat:_release(plr.Name, nil) end
					local _, r, h = t.character(plr)
					if r then r.Anchored = false end
					if h then h.WalkSpeed = 16 h.JumpPower = 50 end
				end)

				-- two officers on the floor first, so there is a patrol to close in
				setHeat(t, heat, 55)
				t.waitFor(function() return arrest:patrolCount() == 2 end, ARRIVE_BY, "two officers")
				task.wait(2)

				local dings = arrest.dingCount
				local log0 = #arrest.stepLog
				local _, rStart = t.character(plr)
				local before = {}
				for _, row in ipairs(arrest:patrolReport()) do
					if row.pos and rStart then before[row.name] = flatDist(row.pos, rStart.Position) end
				end
				local t0 = os.clock()
				heat:_arrest(plr.Name)
				local function stepAt(name)
					for i = #arrest.stepLog, 1, -1 do
						local e = arrest.stepLog[i]
						if e.step == name and e.at >= t0 then return e.at - t0 end
					end
					return nil
				end

				-- converge -> ding: the patrol is round the victim when the lift rings
				t.waitFor(function() return stepAt("ding") end, 6, "no ding")
				local _, r0 = t.character(plr)
				local nearest = math.huge
				for _, row in ipairs(arrest:patrolReport()) do
					if row.role ~= "post" and row.pos and r0 then
						local d = flatDist(row.pos, r0.Position)
						local was = before[row.name]
						nearest = math.min(nearest, d)
						t.log(("%s: %.1f studs from the victim at converge, %.1f at the ding (%.1f s)")
							:format(row.name, was or -1, d, stepAt("ding") or -1))
						t.assert(d <= 9 or (was and d < was - 3), ("%s did not close in: %.1f -> %.1f studs")
							:format(row.name, was or -1, d))
					end
				end
				t.assert(nearest <= 9, ("no officer within 9 studs at the ding (nearest %.1f)"):format(nearest))
				t.eq(arrest.dingCount - dings, 1, "one ding")

				-- walk: he steps out at the lift and is not solid
				t.waitFor(function() return arrest.cop ~= nil end, 6, "no arresting officer")
				local cop = arrest.cop
				t.assert(flatDist(cop:GetPivot().Position, arrest:_liftOut()) <= 2.5, "he did not step out of the lift")
				local bad = solidParts(cop)
				t.assert(#bad == 0, "the arresting officer collides with players: " .. table.concat(bad, ", "))

				-- cuff: frozen, facing him, and he is standing at them
				t.waitFor(function() return stepAt("cuff") end, 22, "no cuff beat")
				local _, r1, h1 = t.character(plr)
				t.eq(h1 and h1.WalkSpeed, 0, "WalkSpeed at the cuff")
				if arrest.cop and r1 then
					local d = flatDist(arrest.cop:GetPivot().Position, r1.Position)
					t.assert(d <= 6, ("officer %.1f studs away at the cuff"):format(d))
				end
				local cuffedAt = arrest.jailReturn[plr.UserId]
				t.assert(cuffedAt ~= nil, "no return spot recorded at the cuff")

				-- escort: anchored, a pace behind him
				local sawCarry, worstGap = false, 0
				t.connect(game:GetService("RunService").Heartbeat, function()
					local _, r = t.character(plr)
					local c = arrest.cop
					if r and r.Anchored and c and c.Parent then
						sawCarry = true
						worstGap = math.max(worstGap, flatDist(r.Position, c:GetPivot().Position))
					end
				end)

				-- jail: in the cell, free to move in it
				t.waitFor(function() return heat:isJailed(plr.Name) end, 30, "never reached the cell")
				local tJail = os.clock() - t0
				t.log(("beats: ding %.1f  cuff %.1f  jail %.1f s"):format(stepAt("ding") or -1, stepAt("cuff") or -1, tJail))
				t.assert(sawCarry, "the player was never walked to the lift")
				-- 3.0 on the leash; the first carried frame can still be at the cuff
				-- distance (the officer stops at 4.5)
				t.assert(worstGap <= 5.0, ("the victim fell %.1f studs behind"):format(worstGap))
				t.log(("worst leash gap %.2f studs"):format(worstGap))
				local _, r2, h2 = t.character(plr)
				local jail = workspace:FindFirstChild("BrokeStreet_Jail")
				local spawnPart = jail and jail:FindFirstChild("JailSpawn")
				if spawnPart and r2 then
					t.assert(flatDist(r2.Position, spawnPart.Position) <= 8, "not in the cell: " .. t.fmt(r2.Position))
				end
				t.eq(r2 and r2.Anchored, false, "anchored in the cell")
				t.eq(h2 and h2.WalkSpeed, 16, "WalkSpeed in the cell")
				t.eq(arrest.cop, nil, "the officer is gone")
				t.eq(arrest:isActive(), false, "the sequence is over")
				t.eq(arrest.dingCount - dings, 1, "still one ding")

				-- release: back where they were cuffed, in charge of themselves
				heat:_release(plr.Name, nil)
				task.wait(0.3)
				local _, r3, h3 = t.character(plr)
				t.assert(r3 and flatDist(r3.Position, cuffedAt.Position) <= 1.5,
					"not returned to the cuff spot: " .. t.fmt(r3 and r3.Position))
				t.eq(r3 and r3.Anchored, false, "anchored after release")
				t.eq(h3 and h3.WalkSpeed, 16, "WalkSpeed after release")
				t.eq(h3 and h3.JumpPower, 50, "JumpPower after release")
				t.log(("%d arrest beats logged"):format(#arrest.stepLog - log0))
			end,
		},
	},
}
