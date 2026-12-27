--!nonstrict
--[[
	EventDirector — OCT4 P2. "Events at the best times, not the worst."

	Three kinds of test:
	  * the SIMULATION (Dev/EventDirectorSim): whole 7-day runs on a fake
	    clock, every random scheduler modelled with its own Config numbers,
	    a margin call and a liquidation planted in every day. Asserts the
	    owner's rules on every start: never two starts within the gap, none
	    in the quiet windows, none during the margin call or a liquidation
	    beat, day 1 within its budget and all tier <= 1, every day within its
	    budget and its tier, and later days busier than day 1.
	  * the RULES, one by one, on a fresh director with a hand-driven clock.
	  * the LIVE wiring: the singleton is wired, the schedulers carry their
	    hooks, and while the test runner runs everything is bypassed (that is
	    why no other suite can be refused by it).
	  * 2026-10-05 VARIETY + VOLUME: over 7-day runs no event starts twice
	    in a day, every event some pool offered appears, no single event is
	    over 20% of a run's fires, almost nothing repeats on consecutive
	    days, and the whole floor does far less a day than the 13-16 things
	    measured before; plus the rules (already today, rest after
	    yesterday, the shuffle bag, the soft budget) one by one.

	  * OCT6 F1 (2026-10-06, "VERITY always pops up at the start of the
	    round. GRR MONDAYS always pops up."): 20 runs back to back on ONE
	    director (a server): no single thing in more than 60% of the runs'
	    first 90 s, the openings differ, GRR MONDAYS on some runs and never
	    two in a row, VERA on some runs and never in a day's first minute;
	    plus the run plan, forceRun and the day's opening (rules 11-12).

	Pure: no run, no world, no players — except the live check, which only
	reads.
]]

local SSS = game:GetService("ServerScriptService")

local function fresh(m: ModuleScript): any
	-- a clone, so a resynced edit is picked up without a server restart
	local c = m:Clone()
	c.Parent = m.Parent
	local ok, res = pcall(require, c)
	c:Destroy()
	if not ok then error(res, 0) end
	return res
end

local function modules(): (any, any)
	local server = SSS:FindFirstChild("Server")
	local D = fresh(server.Services.EventDirector)
	local Sim = fresh(server.Dev.EventDirectorSim)
	return D, Sim
end

-- OCT6 F1: the rule tests below are about other rules; the day's opening
-- (FIRST_START, rule 12) would refuse their "clear moment", so they run on
-- the live Config without it unless they ask for it
local function noOpening(C: any): any
	local ed = table.clone(C.EVENT_DIRECTOR)
	ed.FIRST_START = nil
	return setmetatable({ EVENT_DIRECTOR = ed }, { __index = C })
end

-- a director on a hand-driven clock, wired to a hand-driven day
local function rig(t: any, D: any, Sim: any, day: number?, keepOpening: boolean?)
	local h = { t = 1000, phase = "TRADING", day = day or 1, left = 300 }
	local d = D.new({
		config = if keepOpening then t.Config else noOpening(t.Config),
		clock = function() return h.t end,
		rng = Sim.makeRng(42),
		spawn = function(fn) fn() end,
		state = function() return h.phase, h.day, h.left, "Broker" end,
	})
	function h.at(elapsed: number)
		-- move the day clock to `elapsed` seconds in (and the wall clock with it)
		local now = 300 - h.left
		h.t += elapsed - now
		h.left = 300 - elapsed
		d:tick(0)
	end
	d:tick(0)
	return d, h
end

return {
	suite = "EventDirector",
	order = 12,
	tests = {
		{
			name = "simulation: 7-day runs, every rule holds on every start",
			timeout = 60,
			run = function(t)
				local D, Sim = modules()
				local C = t.Config
				local DC = C.EVENT_DIRECTOR
				local problems = {}
				local perDay, seedsRun = {}, 0
				local maxDay1 = 0
				for _, diff in ipairs({ "Intern", "Broker", "WolfOfWallSt" }) do
					for seed = 1, 20 do
						local res = Sim.run(D, C, { seed = seed, days = 7, difficulty = diff })
						for _, p in ipairs(Sim.check(res, C)) do table.insert(problems, p) end
						if diff == "Broker" then
							seedsRun += 1
							for _, dd in ipairs(res.days) do
								perDay[dd.day] = (perDay[dd.day] or 0) + dd.counted
								if dd.day == 1 then
									maxDay1 = math.max(maxDay1, dd.counted)
									t.assert(#dd.starts >= 1, ("seed %d: day 1 had nothing at all"):format(seed))
								end
							end
						end
						if seed % 5 == 0 then task.wait() end
					end
				end
				local line = {}
				for d = 1, 7 do table.insert(line, ("d%d %.2f"):format(d, perDay[d] / seedsRun)) end
				t.log("Broker, budgeted starts per day (avg of " .. seedsRun .. "): " .. table.concat(line, "  "))
				t.assert(#problems == 0, ("%d rule breaks, first: %s"):format(#problems, tostring(problems[1])))
				t.assert(maxDay1 <= DC.BUDGET[1][2], ("day 1 had %d starts (max %d)"):format(maxDay1, DC.BUDGET[1][2]))
				t.assert(perDay[7] > perDay[1], ("day 7 (%.2f) is not busier than day 1 (%.2f)")
					:format(perDay[7] / seedsRun, perDay[1] / seedsRun))
			end,
		},
		{
			name = "variety + volume: no repeats in a day, everything gets a turn, nothing dominates",
			timeout = 60,
			run = function(t)
				local D, Sim = modules()
				local C = t.Config
				local DC = C.EVENT_DIRECTOR
				for _, players in ipairs({ 2, 1 }) do
					local everyRun = {}
					for _, diff in ipairs({ "Intern", "Broker", "WolfOfWallSt" }) do
						local results, problems = {}, {}
						for seed = 1, 20 do
							local res = Sim.run(D, C, { seed = seed, days = 7, difficulty = diff, players = players })
							for _, p in ipairs(Sim.check(res, C)) do table.insert(problems, p) end
							table.insert(results, res)
							table.insert(everyRun, res)
							if seed % 5 == 0 then task.wait() end
						end
						local v = Sim.variety(results, C)
						local tag = ("%s, %d player%s"):format(diff, players, if players == 1 then "" else "s")
						-- the rules (incl. never twice a day, the soft budget) on every start
						t.assert(#problems == 0, ("%s: %d rule breaks, first: %s"):format(tag, #problems, tostring(problems[1])))
						-- no single event over 20% of any one run's fires
						t.assert(v.maxRunShare <= 0.20, ("%s: %s was %.1f%% of a run's fires"):format(
							tag, tostring(v.maxRunKind), v.maxRunShare * 100))
						-- consecutive days: rare (it was ~24 per 100 fires)
						t.assert(v.consecutivePer100 <= 5, ("%s: %.1f consecutive-day repeats per 100 fires"):format(
							tag, v.consecutivePer100))
						-- volume: day 1 about two, the floor far quieter than the 13-16 a day measured before
						t.assert((v.perDay[1] or 0) <= DC.BUDGET[1][2] + 1, ("%s: day 1 had %.2f starts"):format(tag, v.perDay[1] or 0))
						local all = 0
						for d = 1, 7 do all += v.allPerDay[d] or 0 end
						t.assert(all / 7 <= 11, ("%s: %.1f things a day (everything, ambient included)"):format(tag, all / 7))
						if diff == "Broker" then
							local line = {}
							for d = 1, 7 do table.insert(line, ("%.1f"):format(v.allPerDay[d] or 0)) end
							t.log(("%s: everything per day %s; top share %.1f%% (%s); %.1f consecutive / 100")
								:format(tag, table.concat(line, " "), v.maxRunShare * 100, tostring(v.maxRunKind), v.consecutivePer100))
						end
					end
					-- every event some pool or plan offered fired at least once, over the
					-- 60 seven-day runs (a single run has ~25 fires for ~70 kinds)
					local all = Sim.variety(everyRun, C)
					t.assert(#all.missing == 0, ("%d player(s): offered but never fired: %s"):format(
						players, table.concat(all.missing, ", ")))
				end
			end,
		},
		{
			name = "rules: already today, rest after yesterday, the shuffle bag, the soft budget",
			run = function(t)
				local D, Sim = modules()
				local DC = t.Config.EVENT_DIRECTOR
				local V = DC.VARIETY
				local d, h = rig(t, D, Sim, 2)
				d.budget = 9
				h.at(30)
				local ok, why = d:request("GOLDFISH", nil, { seconds = 2 })
				t.assert(ok, "GOLDFISH refused at a clear moment: " .. tostring(why))
				h.at(30 + DC.GAP + DC.BREATH + 2)
				ok, why = d:request("GOLDFISH")
				t.assert(not ok and why == "already today", "twice in a day: " .. tostring(why))
				-- a deferred ask of it is dropped at once, not after MAX_DEFER
				local dropped = nil
				d:defer("GOLDFISH", nil, { onDrop = function(w) dropped = w end }, nil, function() end)
				t.eq(dropped, "already today", "a deferred repeat was not dropped at once")
				-- the phone is one mechanic: it rings again (soft gap apart)
				ok, why = d:request("DESK_CALL", 0, { ambient = true })
				t.assert(ok, "the phone refused: " .. tostring(why))
				h.at(30 + DC.GAP + DC.BREATH + 2 + DC.SOFT_GAP + 1)
				ok, why = d:request("DESK_CALL", 0, { ambient = true })
				t.assert(ok, "the phone could not ring twice: " .. tostring(why))

				-- rest after yesterday: allowed at about YESTERDAY, two days ago about TWO_DAYS
				local function rate(ago: number): number
					local n = 0
					for _ = 1, 400 do
						d.mem.lastKey.TEST_KIND = d.dayKey - ago
						d.rest.TEST_KIND = nil
						if not d:resting("TEST_KIND") then n += 1 end
					end
					return n / 400
				end
				local r1, r2, r3 = rate(1), rate(2), rate(3)
				t.assert(math.abs(r1 - V.YESTERDAY) < 0.08, ("fired yesterday: allowed %.2f, want ~%.2f"):format(r1, V.YESTERDAY))
				t.assert(math.abs(r2 - V.TWO_DAYS) < 0.1, ("two days ago: allowed %.2f, want ~%.2f"):format(r2, V.TWO_DAYS))
				t.eq(r3, 1, "three days ago should never rest")
				-- the next day: GOLDFISH is allowed again or resting, never "already today"
				h.day = 3
				d:tick(0)
				h.at(30)
				ok, why = d:request("GOLDFISH", nil, { seconds = 2 })
				t.assert(ok or why == "resting today", "the day after: " .. tostring(why))

				-- the shuffle bag: one pick a day from a pool of 8 for 40 days
				local pool = { "BAG_A", "BAG_B", "BAG_C", "BAG_D", "BAG_E", "BAG_F", "BAG_G", "BAG_H" }
				local picks = {}
				for day = 4, 43 do
					h.day = day
					d:tick(0)
					local k = d:pick("TEST_BAG", pool)
					t.assert(k ~= nil, "the bag gave nothing on day " .. day)
					d:_remember(k)
					table.insert(picks, k)
				end
				local consec, worst = 0, 8
				for i = 1, #picks do
					if i > 1 and picks[i] == picks[i - 1] then consec += 1 end
					if i >= 6 then
						local seen, n = {}, 0
						for j = i - 5, i do if not seen[picks[j]] then seen[picks[j]] = true n += 1 end end
						worst = math.min(worst, n)
					end
				end
				t.assert(consec <= 1, ("the bag repeated a pick on consecutive days %d times: %s"):format(consec, table.concat(picks, " ")))
				t.assert(worst >= 5, ("a 6-day window had only %d different picks: %s"):format(worst, table.concat(picks, " ")))

				-- the soft budget: a soft scene spends it (not the main budget), the phone and VERA too
				local s, sh = rig(t, D, Sim, 3)
				s.budget = 9
				s.softBudget = 3
				s.rest.VERA_TIP = false
				sh.at(30)
				ok, why = s:request("SNEEZE", nil, { seconds = 2 })
				t.assert(ok and why == "soft", "the sneeze is not soft: " .. tostring(why))
				t.eq(s.started, 0, "a soft scene spent the main budget")
				t.eq(s.softUsed, 1, "the soft scene was not counted")
				local t1 = 30 + DC.SOFT_GAP + 1
				sh.at(t1)
				ok, why = s:request("VERA_TIP", 0, { ambient = true })
				t.assert(ok, "VERA refused: " .. tostring(why))
				sh.at(t1 + 1)
				ok, why = s:request("VERA_TIP", 0, { ambient = true })
				t.assert(ok, "VERA's second terminal refused: " .. tostring(why))
				t.eq(s.softUsed, 2, "VERA paid twice in one day")
				ok, why = s:request("DESK_CALL", 0, { ambient = true })
				t.assert(not ok and why == "soft gap", "the phone right on top of VERA: " .. tostring(why))
				sh.at(t1 + 1 + DC.SOFT_GAP + 1)
				ok, why = s:request("DESK_CALL", 0, { ambient = true })
				t.assert(ok, "the phone refused after the soft gap: " .. tostring(why))
				sh.at(t1 + 1 + 2 * (DC.SOFT_GAP + 1))
				ok, why = s:request("DESK_CALL", 0, { ambient = true })
				t.assert(not ok and why == "soft budget", "past the soft budget: " .. tostring(why))
				ok, why = s:request("REPLY_ALL")
				t.assert(not ok and why == "soft budget", "a soft scene past the soft budget: " .. tostring(why))
				-- the main budget is untouched by all of that
				ok, why = s:request("CHIMP")
				t.assert(ok, "a main event refused after the soft ones: " .. tostring(why))
			end,
		},
		{
			name = "rules: quiet windows, one at a time, breath, gap",
			run = function(t)
				local D, Sim = modules()
				local DC = t.Config.EVENT_DIRECTOR
				local d, h = rig(t, D, Sim, 2)
				d.budget = 9 -- this test is about time, not the budget
				h.at(DC.QUIET_START - 1)
				local ok, why = d:request("WIRE")
				t.assert(not ok and why == "quiet start", "granted in the quiet start: " .. tostring(why))
				h.at(DC.QUIET_START + 1)
				ok, why = d:request("WIRE", nil, { seconds = 10 })
				t.assert(ok, "refused at a clear moment: " .. tostring(why))
				h.at(DC.QUIET_START + 5)
				ok, why = d:request("CHIMP")
				t.assert(not ok and string.find(why, "busy", 1, true) ~= nil, "two at once: " .. tostring(why))
				-- ended at +11; breath runs to +17; the gap to +21 + GAP
				h.at(DC.QUIET_START + 13)
				ok, why = d:request("CHIMP")
				t.assert(not ok, "no breath after the end: " .. tostring(why))
				h.at(DC.QUIET_START + 1 + DC.GAP - 1)
				ok, why = d:request("CHIMP")
				t.assert(not ok and why == "gap", "inside the gap: " .. tostring(why))
				h.at(DC.QUIET_START + 1 + DC.GAP + 0.5)
				ok, why = d:request("CHIMP")
				t.assert(ok, "refused after the gap: " .. tostring(why))
				-- done() frees the floor early (the gap still applies)
				d:done("CHIMP")
				t.eq(d.active, nil, "done did not release the floor")
				-- quiet end, with a telegraph's lead counted
				h.at(300 - DC.QUIET_END - 2)
				ok, why = d:request("GOLDFISH", nil, { lead = 4 })
				t.assert(not ok and why == "quiet end", "would land in the quiet end: " .. tostring(why))
				h.phase = "SHOP"
				d:tick(0)
				ok, why = d:request("GOLDFISH")
				t.assert(not ok and why == "market closed", "granted with the market shut: " .. tostring(why))
			end,
		},
		{
			name = "rules: day-1 budget and tier, pace, reservation",
			run = function(t)
				local D, Sim = modules()
				local DC = t.Config.EVENT_DIRECTOR
				local d, h = rig(t, D, Sim, 1)
				t.assert(d.budget >= DC.BUDGET[1][1] and d.budget <= DC.BUDGET[1][2], "day-1 budget " .. d.budget)
				t.eq(d.maxTierToday, DC.MAX_TIER[1], "day-1 max tier")
				t.assert(not d:allows("POOL_PARTY"), "the pool party (WILD 2) is allowed on day 1")
				t.assert(not d:allows("FED_SHOCK"), "FED_SHOCK (harm 2) is allowed on day 1")
				t.assert(d:allows("CHIMP") and d:allows("REPLY_ALL"), "mild ones refused on day 1")
				h.at(30)
				local ok, why = d:request("POOL_PARTY")
				t.assert(not ok and string.find(why, "tier", 1, true) ~= nil, "pool party granted on day 1: " .. tostring(why))
				-- the reservation skips the pace and is counted
				t.assert(d:reserve("GRR_MONDAYS"), "GRR could not reserve")
				ok, why = d:request("GRR_MONDAYS", nil, { seconds = 5 })
				t.assert(ok and why == "reserved", "reserved start refused: " .. tostring(why))
				t.eq(d.started, 1, "the reserved start was not counted")
				-- the pace: the second start waits for its slot
				local slot = (300 - DC.QUIET_START - DC.QUIET_END) / d.budget
				local earliest = DC.QUIET_START + slot * DC.PACE
				h.at(math.max(earliest - 1, 30 + DC.GAP_DAY1 + 1))
				if 300 - h.left < earliest then
					ok, why = d:request("WIRE", nil, { seconds = 5 })
					t.assert(not ok and string.find(why, "pace", 1, true) ~= nil, "no pace: " .. tostring(why))
				end
				-- then spend the rest; the next one past the budget is refused
				local at = math.max(earliest, 30 + DC.GAP_DAY1) + 1
				local kinds = { "WIRE", "CHIMP", "GOLDFISH", "PEN_PITCH", "INTERN_SWARM", "CLIENT_TIP" }
				local k = 0
				while d.started < d.budget do
					h.at(at)
					k += 1
					ok, why = d:request(kinds[k], nil, { seconds = 5 })
					t.assert(ok, ("%s refused at %.0f before the budget was spent: %s"):format(kinds[k], at, tostring(why)))
					at += math.max(DC.GAP_DAY1, slot * DC.PACE) + 1
				end
				h.at(math.min(at, 300 - DC.QUIET_END - 1))
				ok, why = d:request("LOST_FILE")
				t.assert(not ok and why == "budget", "past the budget: " .. tostring(why))
				t.assert(not d:reserve("ANOTHER_MANGO"), "reserved past the budget")
			end,
		},
		{
			name = "rules: bad moments, liquidation, ambient, force, defer, bypass",
			run = function(t)
				local D, Sim = modules()
				local DC = t.Config.EVENT_DIRECTOR
				local d, h = rig(t, D, Sim, 3)
				d.budget = 9
				local margin = nil
				d:addBlocker("margin call", function() return margin end, 60)
				-- force: always, even in the quiet start, and recorded
				h.at(5)
				local ok, why = d:request("STUNT_PARTY", 0, { force = true, seconds = 10 })
				t.assert(ok and why == "force", "a forced start was refused: " .. tostring(why))
				t.eq(d.active and d.active.kind, "STUNT_PARTY", "a forced start is not recorded")
				-- a margin call
				h.at(40)
				margin = { who = "Tester" }
				ok, why = d:request("CHIMP")
				t.assert(not ok and why == "bad moment: margin call", "granted during a margin call: " .. tostring(why))
				ok = d:request("VERA_TIP", 0, { ambient = true })
				t.assert(not ok, "an ambient pop-up during a margin call")
				-- a deferred one waits for the margin call to end, then fires
				local fired, dropped = 0, nil
				d:defer("REPLY_ALL", nil, { seconds = 5 }, nil, function() fired += 1 end)
				h.at(50)
				t.eq(fired, 0, "the deferred one fired during the margin call")
				margin = nil
				h.at(53)
				t.eq(fired, 1, "the deferred one did not fire when the floor was clear")
				-- a liquidation is a bad moment for LIQUIDATION_COOLDOWN
				local liq = 53 + DC.GAP + 6
				h.at(liq)
				d:noteLiquidation()
				ok, why = d:request("CHIMP")
				t.assert(not ok and why == "bad moment: liquidation", "granted on a liquidation: " .. tostring(why))
				h.at(liq + DC.LIQUIDATION_COOLDOWN + 0.5)
				-- ambient: granted, not held, not counted
				local before = d.started
				ok, why = d:request("DESK_CALL", 0, { ambient = true })
				t.assert(ok, "ambient refused on a clear floor: " .. tostring(why))
				t.eq(d.started, before, "an ambient start was counted")
				t.eq(d.active and d.active.kind or nil, nil, "an ambient start held the floor")
				-- a defer that never gets the floor is dropped after MAX_DEFER
				local from = liq + DC.LIQUIDATION_COOLDOWN + 0.5
				margin = { who = "Tester" }
				d:defer("SNEEZE", nil, { onDrop = function(w) dropped = w end }, nil, function() fired += 1 end)
				h.at(from + DC.MAX_DEFER + 3)
				t.eq(dropped, "waited too long", "the starved defer was not dropped")
				t.eq(fired, 1, "the starved defer fired anyway")
				-- a blocker stuck on past its maxHold stops blocking
				h.at(from + DC.MAX_DEFER + 4)
				ok, why = d:request("CHIMP")
				t.assert(ok, "a stuck blocker still blocks after its maxHold: " .. tostring(why))
				-- bypass (the test runner): everything, unrecorded
				d:setBypass(function() return true end)
				ok, why = d:request("POOL_PARTY")
				t.assert(ok and why == "bypass", "bypass refused: " .. tostring(why))
				-- unwired (Main's block failed): everything
				local loose = D.new({ config = t.Config, rng = Sim.makeRng(1), spawn = function(fn) fn() end })
				ok, why = loose:request("FIRE_DRILL")
				t.assert(ok, "an unwired director refused: " .. tostring(why))
			end,
		},
		{
			name = "run start: 20 runs on one server, nothing in > 60% of the first 90 s, GRR and VERA only sometimes",
			timeout = 60,
			run = function(t)
				local D, Sim = modules()
				local C = t.Config
				local RB = C.EVENT_DIRECTOR.RUN_BEATS
				local V = C.MECHANICS.VERA
				local lines = {}
				for _, setup in ipairs({ { 11, 2 }, { 23, 1 }, { 37, 2 } }) do
					local seed, players = setup[1], setup[2]
					local S = Sim.newRig(D, C, seed, "Broker")
					local results = {}
					for run = 1, 20 do
						local res = Sim.run(D, C, { seed = seed * 100 + run, days = 3, players = players, rig = S })
						for _, p in ipairs(Sim.check(res, C)) do t.assert(false, "run " .. run .. ": " .. p) end
						table.insert(results, res)
					end
					local opens = Sim.runStarts(results, 90)
					-- 1. no single thing in more than 60% of the runs' first 90 s
					local inRuns, keys, distinct = {}, {}, 0
					for _, o in ipairs(opens) do
						local seen = {}
						for _, k in ipairs(o.kinds) do
							if not seen[k] then seen[k] = true inRuns[k] = (inRuns[k] or 0) + 1 end
						end
						if not keys[o.key] then keys[o.key] = 0 distinct += 1 end
						keys[o.key] += 1
					end
					local topKind, topN = "nothing", 0
					for k, n in pairs(inRuns) do
						t.assert(n / #opens <= 0.6, ("seed %d: %s is in %d of %d runs' first 90 s"):format(seed, k, n, #opens))
						if n > topN then topKind, topN = k, n end
					end
					-- 2. the openings vary: many different ones, none the rule
					local topKey, topKeyN = "", 0
					for k, n in pairs(keys) do if n > topKeyN then topKey, topKeyN = k, n end end
					t.assert(distinct >= 6, ("seed %d: only %d different openings in 20 runs"):format(seed, distinct))
					t.assert(topKeyN / #opens <= 0.5, ("seed %d: the opening [%s] in %d of %d runs"):format(seed, topKey, topKeyN, #opens))
					-- 3. GRR MONDAYS: some runs, never two in a row; VERA: some runs, never the first minute
					local grr, vera, prevGrr = 0, 0, false
					for run, res in ipairs(results) do
						local plan = res.plan
						t.assert(plan ~= nil, "no run plan")
						if plan.grr then
							grr += 1
							t.assert(not prevGrr, ("seed %d: GRR MONDAYS two runs in a row (run %d)"):format(seed, run))
						end
						prevGrr = plan.grr == true
						if plan.vera then vera += 1 end
						local arrivedDay = nil
						for _, dd in ipairs(res.days) do
							for _, a in ipairs(dd.ambient) do
								if a.kind == "VERA_ARRIVES" then
									arrivedDay = dd.day
									t.assert(a.at >= 60, ("seed %d run %d: VERA came in %.0f s into day %d"):format(seed, run, a.at, dd.day))
								elseif a.kind == "VERA_TIP" then
									t.assert(arrivedDay ~= nil, ("seed %d run %d: a VERA tip on day %d before she arrived"):format(seed, run, dd.day))
									t.assert(a.at >= V.MIN_TIP_AT, ("seed %d run %d: a VERA tip %.0f s in"):format(seed, run, a.at))
								end
							end
							for _, s in ipairs(dd.starts) do
								if s.kind == "GRR_MONDAYS" then
									t.assert(dd.day == 1 and plan.grr, ("seed %d run %d: GRR MONDAYS off-plan (day %d)"):format(seed, run, dd.day))
								end
							end
						end
					end
					t.assert(grr >= 1 and grr <= 10, ("seed %d: GRR MONDAYS in %d of 20 runs (chance %.2f)"):format(seed, grr, RB.GRR_CHANCE))
					t.assert(vera >= 2 and vera <= 16, ("seed %d: VERA in %d of 20 runs"):format(seed, vera))
					table.insert(lines, ("seed %d (%dp): %d openings, top [%s] %d/20, most common thing %s %d/20, GRR %d/20, VERA %d/20")
						:format(seed, players, distinct, topKey, topKeyN, topKind, topN, grr, vera))
					task.wait()
				end
				for _, l in ipairs(lines) do t.log(l) end
			end,
		},
		{
			name = "rules: the run plan (GRR / VERA per run), forceRun, the day's opening",
			run = function(t)
				local D, Sim = modules()
				local DC = t.Config.EVENT_DIRECTOR
				local RB = DC.RUN_BEATS
				local d, h = rig(t, D, Sim, 1, true)
				local plan = d:runPlan()
				t.assert(plan and plan.run == 1, "no plan for the first run")
				-- the opening: inside FIRST_START; normal starts wait, ambient / free / reserved do not
				t.assert(d.firstStart >= DC.FIRST_START[1] and d.firstStart <= DC.FIRST_START[2],
					("first start %.1f outside %d-%d"):format(d.firstStart, DC.FIRST_START[1], DC.FIRST_START[2]))
				d.firstStart = 60
				h.at(30)
				local ok, why = d:request("GOLDFISH")
				t.assert(not ok and string.find(why, "opening", 1, true) ~= nil, "a start before the opening: " .. tostring(why))
				ok, why = d:request("DESK_CALL", 0, { ambient = true })
				t.assert(ok, "the opening held an ambient pop-up: " .. tostring(why))
				ok, why = d:request("MORNING_DEBRIEF", 0, { free = true, seconds = 3 })
				t.assert(ok, "the opening held a free start: " .. tostring(why))
				h.at(61 + DC.GAP_DAY1)
				ok, why = d:request("GOLDFISH", nil, { seconds = 3 })
				t.assert(ok, "refused after the opening: " .. tostring(why))
				-- a new run (day 1 again after a lobby) plans again; GRR never two in a row
				local prev = plan.grr
				local grr, vera, runs = 0, 0, 200
				for _ = 1, runs do
					h.phase = "LOBBY"
					d:tick(0)
					h.phase, h.day, h.left = "TRADING", 1, 300
					d:tick(0)
					local p = d:runPlan()
					if p.grr then
						grr += 1
						t.assert(not prev, "GRR MONDAYS planned two runs in a row")
					end
					prev = p.grr
					if p.vera then
						vera += 1
						t.assert(p.vera.day >= RB.VERA_DAYS[1] and p.vera.day <= RB.VERA_DAYS[2], "VERA's day " .. p.vera.day)
						t.assert(p.vera.at >= 60 and p.vera.at >= RB.VERA_AT[1] and p.vera.at <= RB.VERA_AT[2], "VERA's time " .. p.vera.at)
					end
				end
				t.eq(d.runMem.runs, runs + 1, "runs counted")
				-- GRR: chance c, never twice running -> about c / (1 + c) of runs
				local want = RB.GRR_CHANCE / (1 + RB.GRR_CHANCE)
				t.assert(math.abs(grr / runs - want) < 0.09, ("GRR in %.2f of runs, want ~%.2f"):format(grr / runs, want))
				t.assert(vera / runs > 0.2 and vera / runs < 0.6, ("VERA in %.2f of runs"):format(vera / runs))
				t.log(("200 runs: GRR %.2f (want ~%.2f), VERA %.2f"):format(grr / runs, want, vera / runs))
				-- a day that is not day 1 never re-plans
				local p1 = d:runPlan()
				h.day = 2
				d:tick(0)
				t.assert(d:runPlan() == p1, "day 2 re-planned the run")
				-- forceRun: the NEXT run's plan
				d:forceRun({ grr = true, vera = { day = 1, at = 75 } })
				t.assert(d:runPlan() == p1, "forceRun changed the running run")
				h.phase = "LOBBY"
				d:tick(0)
				h.phase, h.day, h.left = "TRADING", 1, 300
				d:tick(0)
				local pf = d:runPlan()
				t.assert(pf.grr == true and pf.vera and pf.vera.day == 1 and pf.vera.at == 75 and pf.forced, "forceRun ignored")
				t.eq(d.runForce, nil, "forceRun outlived its run")
				d:forceRun({ grr = false, vera = false })
				h.phase = "LOBBY"
				d:tick(0)
				h.phase, h.day = "TRADING", 1
				d:tick(0)
				pf = d:runPlan()
				t.assert(pf.grr == false and pf.vera == nil, "forceRun could not turn them off")
				t.assert(string.find(d:report(), "this run:", 1, true) ~= nil, "the report does not show the run plan")
			end,
		},
		{
			name = "live: wired, every scheduler hooked, bypassed while tests run",
			run = function(t)
				local dir = t.svc.director
				t.assert(dir ~= nil, "svc.director missing (Main's OCT4 P2 block)")
				t.assert(dir.wired == true, "the live director is not wired")
				t.assert(#dir.blockers >= 10, "only " .. #dir.blockers .. " bad-moment blockers wired")
				local ok, why = dir:request("POOL_PARTY")
				t.assert(ok and why == "bypass", "the live director is not bypassed during a test: " .. tostring(why))
				t.assert(dir.pick ~= nil and dir.mem ~= nil and dir.softBudget ~= nil, "the live director has no variety picker / soft budget")
				t.assert(dir:pick("LIVE_CHECK", { "A", "B" }) ~= nil, "bypassed pick returned nothing")
				local f, e, m = t.svc.fortune, t.svc.events, t.svc.mechanics
				t.assert(f and f._autoTrigger and f._autoColour, "Fortune's rolls are not routed")
				t.assert(e and e._directorGate, "Events' schedule is not gated")
				if m then t.assert(m._veraMayTip ~= nil, "VERA's tips are not gated") end
				-- OCT6 F1: the run plan is live and VERA reads it
				t.assert(dir.runPlan ~= nil and dir:runPlan() ~= nil, "the live director has no run plan")
				if m then t.assert(m._veraRun ~= nil and m._veraArrives ~= nil, "VERA does not read the run plan") end
				t.log(dir:report())
			end,
		},
	},
}
