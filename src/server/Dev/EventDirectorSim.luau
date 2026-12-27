--!nonstrict
--[[
	EventDirectorSim — OCT4 P2. A whole run of trading days, in a fraction of
	a second, against a FRESH EventDirector on a fake clock.

	Every random scheduler that asks the live director is modelled here with
	its own Config numbers and its own way of asking — Fortune and colour
	(Poisson rolls; refused = the pick waits its turn), the market's Events (planned
	up front, refused = pushed back), OfficeComedy / OfficeDrills / the
	sneeze / the morning chain (defer), the forklift (retry), the assemble
	shot (a condition that keeps asking), VERA's tips and the desk phone
	(ambient), a bought stunt (forced). The services' scene code is not run:
	the director only ever sees "may this start now?", which is exactly what
	is being measured.

	Each day also gets a margin call (a blocker that is on for 20-40 s) and a
	liquidation (noteLiquidation), so the test can assert nothing started
	inside either.

	No Roblox globals: the clock, the rng and the spawn are injected, so this
	runs in Studio (Dev/Tests/EventDirector) and under lune (tools) alike.

	    local Sim = require(Dev.EventDirectorSim)
	    local res = Sim.run(EventDirectorModule, Config, { seed = 7, days = 7 })
	    res.days[d] = { day, budget, maxTier, starts = {...}, ambient = {...},
	                    margin = {from, to}, liquidation = at, counted = n }
	    Sim.check(res, Config) -> { problems }   -- the rules, as assertions
	    Sim.variety(results, Config) -> stats    -- 2026-10-05: shares, coverage

	2026-10-05 (fewer, more varied events): every random pool picks through
	D:pick (the shuffle bag), the daily coins meet the director's
	never-twice-a-day / rest-after-yesterday rule, the soft budget is
	modelled, and a SOLO player's BIG HEAD morning is modelled too (it was
	missing: alone, the best trader got it every profitable day). Each
	result carries `offered` (every kind some pool or plan put forward).

	OCT6 F1 (2026-10-06, "VERITY always pops up at the start of the round,
	GRR MONDAYS always pops up"): GRR MONDAYS and VERA follow the director's
	run plan (D:runPlan(), rule 11); VERA's arrival is an ambient
	"VERA_ARRIVES" on her planned day and her tips come only after it; the
	phone's first ring, the morning debrief's chance and window follow
	Config. `Sim.newRig(...)` + `opts.rig` run several runs back to back on
	ONE director (the server memory: never GRR two runs in a row), and
	`Sim.runStarts(results, seconds)` lists what happened in each run's
	first seconds.
]]

local Sim = {}

-- a Park-Miller generator with Random's two methods
function Sim.makeRng(seed: number)
	local state = math.floor(seed) % 2147483647
	if state <= 0 then state += 2147483646 end
	local r = {}
	function r:NextNumber(a: number?, b: number?): number
		state = (state * 16807) % 2147483647
		local x = state / 2147483647
		if a ~= nil and b ~= nil then return a + (b - a) * x end
		return x
	end
	function r:NextInteger(a: number, b: number): number
		return math.min(a + math.floor(self:NextNumber() * (b - a + 1)), b)
	end
	return r
end

local function num(v: any, d: number): number
	local n = tonumber(v)
	if n == nil then return d end
	return n
end

-- OCT6 F1: one director on one fake clock, reusable across runs (a server)
function Sim.newRig(Director: any, Config: any, seed: number, diffId: string?): any
	local S: any = { t = 0, phase = "LOBBY", day = 0, left = 0, marginOn = nil, diff = diffId or "Broker" }
	S.D = Director.new({
		config = Config,
		clock = function() return S.t end,
		rng = Sim.makeRng(seed * 104729 + 1),
		spawn = function(fn) fn() end,
		state = function() return S.phase, S.day, S.left, S.diff end,
	})
	S.D:addBlocker("margin call", function() return S.marginOn end, 60)
	return S
end

function Sim.run(Director: any, Config: any, opts: any?)
	local o = opts or {}
	local seed = num(o.seed, 1)
	local days = math.floor(num(o.days, 7))
	local dt = num(o.dt, 0.25)
	local diffId = o.difficulty or "Broker"
	local players = math.floor(num(o.players, 2))
	local rng = Sim.makeRng(seed * 7919 + 13)

	local diff
	for _, d in ipairs(Config.DIFFICULTIES) do
		if d.id == diffId then diff = d end
	end
	local chanceMult = (diff and diff.eventChanceMult) or 1

	local dayLen = num(Config.PHASE_DURATION.TRADING, 300)
	local S = o.rig or Sim.newRig(Director, Config, seed, diffId)
	S.diff = diffId
	local D = S.D

	local F, C = Config.FORTUNE, Config.COLOUR or {}
	local DC = Config.EVENT_DIRECTOR or {}
	local OC, OD = Config.OFFICE_COMEDY or {}, Config.OFFICE_DRILLS or {}
	local SP, B = Config.SPECTACLE or {}, Config.BODIES or {}
	local V = (Config.MECHANICS or {}).VERA or {}
	local CALLS = Config.DESK_CALLS or {}
	local PRK = Config.PRANKS or {}
	local mangoThisRun = false
	local veraArrived = false   -- OCT6 F1: has she come in this run

	local result = { seed = seed, difficulty = diffId, days = {}, offered = {} }
	local function offer(kind: string) result.offered[kind] = true end

	for d = 1, days do
		-- PREP, then the opening bell
		S.phase, S.day, S.left = "PREP", d, 0
		S.t += 12
		D:tick(0)
		S.phase, S.left = "TRADING", dayLen
		D:tick(0)
		local runPlan = D:runPlan()   -- OCT6 F1: this run's GRR / VERA
		local elapsed = 0
		local ambient = {}

		-- ── the day's bad moments ──
		local mFrom = rng:NextNumber(40, 230)
		local mTo = mFrom + rng:NextNumber(20, 40)
		local liqAt = rng:NextNumber(30, 260)
		local liqNoted = false

		-- ── Fortune + colour (Poisson; refused = the roll is lost) ──
		local sinceLast, sinceColour = math.huge, math.huge
		local colourFired = {}
		local waitingRoll, waitingColour = false, false
		local alive = function() return S.phase == "TRADING" and S.day == d end
		local function fortuneRoll()
			local good = rng:NextNumber() < F.GOOD_CHANCE
			local pool = {}
			for _, e in ipairs(Config.FORTUNE_EVENTS) do
				if (e.good == true) == good then
					local okTier = e.good == true or (Config.eventTierOf(e.id) or 3) <= Config.maxEventTier(d, diffId)
					if okTier and D:allows(e.id) then table.insert(pool, e) end
				end
			end
			if #pool == 0 or waitingRoll then return end
			for _, e in ipairs(pool) do offer(e.id) end
			local def = D:pick(if good then "FORTUNE_GOOD" else "FORTUNE_BAD", pool, function() return 1 end)
			if not def then return end
			waitingRoll = true
			D:defer(def.id, nil, { lead = F.TELEGRAPH, onDrop = function() waitingRoll = false end }, alive, function()
				waitingRoll = false
				sinceLast = 0
			end)
		end
		local function colourRoll()
			local pool = {}
			for _, e in ipairs(Config.COLOUR_EVENTS) do
				if not (e.once and colourFired[e.id]) and D:allows(e.id) then table.insert(pool, e) end
			end
			if #pool == 0 or waitingColour then return end
			for _, e in ipairs(pool) do offer(e.id) end
			local def = D:pick("COLOUR", pool, function() return 1 end)
			if not def then return end
			waitingColour = true
			D:defer(def.id, nil, { lead = num(C.TELEGRAPH, 2.5), onDrop = function() waitingColour = false end }, alive, function()
				waitingColour = false
				colourFired[def.id] = true
				sinceColour = 0
			end)
		end

		-- ── the market: planned at the bell, gated at the telegraph ──
		local market = {}
		do
			local expected = Config.EVENT_CHANCE_PER_DAY * chanceMult
			local n = math.floor(expected)
			if rng:NextNumber() < expected - n then n += 1 end
			local first, last = 20 + Config.EVENT_TELEGRAPH_TIME, dayLen - 40
			local times = {}
			for _ = 1, n do table.insert(times, rng:NextNumber(first, last)) end
			table.sort(times)
			local prev = -math.huge
			local fired = {}
			for _, at in ipairs(times) do
				at = math.max(at, prev + Config.EVENT_MIN_SPACING)
				if at > last then break end
				local pool = {}
				for _, e in ipairs(Config.EVENTS) do
					if d >= (e.minDay or 1) and (Config.eventTierOf(e.id) or 0) <= Config.maxEventTier(d, diffId)
						and not fired[e.id] then
						table.insert(pool, e)
					end
				end
				if #pool == 0 then break end
				for _, e in ipairs(pool) do offer(e.id) end
				local def = D:pick("MARKET", pool)
				if not def then break end
				fired[def.id] = true
				prev = at
				table.insert(market, { def = def, at = at, planned = at })
			end
		end

		-- ── the deferred schedulers ──
		local timed = {} -- { at, fn }
		local function later(at: number, fn: () -> ()) table.insert(timed, { at = at, fn = fn }) end
		-- OfficeComedy
		if d == 1 and runPlan and runPlan.grr then
			local at = rng:NextNumber(num((OC.GRR_MONDAYS or {}).AT_MIN, 25), num((OC.GRR_MONDAYS or {}).AT_MAX, 55))
			offer("GRR_MONDAYS")
			local reserved = D:reserve("GRR_MONDAYS")
			later(at, function() D:defer("GRR_MONDAYS", nil, { reserved = reserved or nil }, alive, function() end) end)
		end
		if d >= num((OC.MANGO or {}).MIN_DAY, 2) and not mangoThisRun and rng:NextNumber() < num((OC.MANGO or {}).CHANCE, 0.45) then
			mangoThisRun = true
			offer("ANOTHER_MANGO")
			later(rng:NextNumber(60, 180), function()
				D:defer("ANOTHER_MANGO", nil, { onDrop = function() mangoThisRun = false end }, alive, function() end)
			end)
		end
		if rng:NextNumber() < num((OC.REPLY_ALL or {}).CHANCE, 0.5) then
			offer("REPLY_ALL")
			later(rng:NextNumber(40, 230), function() D:defer("REPLY_ALL", nil, nil, alive, function() end) end)
		end
		-- OfficeDrills: each at its chance, at most MAX_PER_DAY
		do
			local Sch = OD.SCHEDULE or {}
			local ids = { "FIRE_DRILL", "HR_MEETING", "ELEVATOR" }
			for i = #ids, 2, -1 do
				local j = rng:NextInteger(1, i)
				ids[i], ids[j] = ids[j], ids[i]
			end
			local n = 0
			for _, id in ipairs(ids) do
				if n >= num(Sch.MAX_PER_DAY, 1) then break end
				if rng:NextNumber() < num((Sch.CHANCE or {})[id], 0) then
					n += 1
					offer(id)
					later(rng:NextNumber(num(Sch.EARLIEST, 30), dayLen - num(Sch.LATEST_LEFT, 50)), function()
						D:defer(id, nil, nil, alive, function() end)
					end)
				end
			end
		end
		-- Bodies: the sneeze
		local SNZ = B.SNEEZE or {}
		if rng:NextNumber() < num(SNZ.DAY_CHANCE, 0.6) then
			offer("SNEEZE")
			local w = SNZ.WINDOW or { 0.2, 0.8 }
			later(dayLen * rng:NextNumber(w[1], w[2]), function() D:defer("SNEEZE", nil, nil, alive, function() end) end)
		end
		-- Pranks: the morning debrief (a free start), from day 2: the CHAIN
		-- for the worst (a room of 2+), the BIG HEAD for the best (also solo:
		-- any day the one player finished up, modelled as 70%)
		-- OCT6 F1: each is a chance (MORNING_CHANCE / BIG_HEAD_CHANCE), at a
		-- time in MORNING_WINDOW
		local chain = players >= 2 and rng:NextNumber() < num(PRK.MORNING_CHANCE, 1)
		local bigHead = (players >= 2 or rng:NextNumber() < 0.7) and rng:NextNumber() < num(PRK.BIG_HEAD_CHANCE, 1)
		if d >= 2 and (chain or bigHead) then
			offer("MORNING_DEBRIEF")
			local mw = PRK.MORNING_WINDOW
			local mAt = if type(mw) == "table" then rng:NextNumber(num(mw[1], 4), num(mw[2], mw[1] or 4))
				else num(PRK.MORNING_DELAY, 4)
			later(mAt, function()
				D:defer("MORNING_DEBRIEF", 0, { free = true }, alive, function() end)
			end)
		end
		-- Spectacle: the forklift (retry) and the assemble shot (a condition)
		local MP = SP.MONEY_PILE or {}
		local pileAt = nil
		if rng:NextNumber() < num(MP.DAY_CHANCE, 0.45) then
			offer("MONEY_PILE")
			local w = MP.WINDOW or { 0.25, 0.6 }
			pileAt = rng:NextNumber(w[1], w[2]) * dayLen
		end
		local pileDue = pileAt
		local assembleFrom = if rng:NextNumber() < 0.3 then rng:NextNumber(30, 250) else nil
		if assembleFrom then offer("ASSEMBLE_SHOT") end
		local assembleDone = false
		-- a bought stunt (forced)
		local stuntAt = if rng:NextNumber() < 0.4 then rng:NextNumber(25, 270) else nil
		-- ambient: VERA's tips (per player) and the desk phone
		-- OCT6 F1: only once she is installed (runPlan.vera), as Mechanics does
		local pv = runPlan and runPlan.vera
		local arriveAt = if pv and not veraArrived and d == pv.day then math.max(pv.at, num(V.MIN_TIP_AT, 0)) else nil
		local veraToday = veraArrived or arriveAt ~= nil
		local tips = {}
		for p = 1, players do
			tips[p] = {}
			if veraToday then
				local minAt = if arriveAt then math.max(num(V.MIN_TIP_AT, 0), arriveAt + num(V.ARRIVE_LEAD, 25)) else num(V.MIN_TIP_AT, 0)
				for i, base in ipairs(V.TIPS_AT or { 60, 140, 215 }) do
					tips[p][i] = base + rng:NextNumber(-num(V.JITTER, 8), num(V.JITTER, 8))
				end
				local shift = math.max(minAt - (tips[p][1] or minAt), 0)
				for i = 1, #tips[p] do tips[p][i] += shift end
			end
		end
		local firstLo = num(CALLS.FIRST_MIN, num(CALLS.FIRST_AFTER, 25))
		local firstHi = math.max(num(CALLS.FIRST_MAX, firstLo + 10), firstLo)
		local nextRing = firstLo + rng:NextNumber() * (firstHi - firstLo)

		-- ── the day ──
		while S.left > 0 do
			S.t += dt
			S.left -= dt
			local left = S.left
			elapsed += dt
			S.marginOn = if elapsed >= mFrom and elapsed < mTo then ("margin call day " .. d) else nil
			if not liqNoted and elapsed >= liqAt then
				liqNoted = true
				D:noteLiquidation()
			end
			D:tick(dt)

			-- timed schedulers
			for i = #timed, 1, -1 do
				if elapsed >= timed[i].at then
					local job = table.remove(timed, i)
					job.fn()
				end
			end

			-- Fortune / colour rolls
			sinceLast += dt
			sinceColour += dt
			if elapsed >= F.QUIET_START and left >= F.QUIET_END + F.TELEGRAPH and sinceLast >= F.MIN_GAP then
				local window = math.max(dayLen - F.QUIET_START - F.QUIET_END, 1)
				if rng:NextNumber() < F.PER_DAY / window * chanceMult * dt then fortuneRoll() end
			end
			local qs, qe, tel = num(C.QUIET_START, 12), num(C.QUIET_END, 12), num(C.TELEGRAPH, 2.5)
			if elapsed >= qs and left >= qe + tel and sinceColour >= num(C.MIN_GAP, 18) then
				local window = math.max(dayLen - qs - qe, 1)
				if rng:NextNumber() < num(C.PER_DAY, 2.2) / window * dt then colourRoll() end
			end

			-- the market rows, gated at their telegraph
			for i = #market, 1, -1 do
				local s = market[i]
				if elapsed >= s.at - Config.EVENT_TELEGRAPH_TIME then
					local hold = num(s.def.duration, 8) + 6
					if D:request(s.def.id, nil, { lead = Config.EVENT_TELEGRAPH_TIME, seconds = hold }) then
						table.remove(market, i)
					else
						local nextAt = elapsed + Config.EVENT_TELEGRAPH_TIME + num(DC.RETRY, 2)
						if nextAt > dayLen - 40 or nextAt - s.planned > num(DC.MAX_DEFER, 75) then
							table.remove(market, i)
						else
							s.at = nextAt
						end
					end
				end
			end

			-- the forklift
			if pileAt and elapsed >= pileAt then
				if D:request("MONEY_PILE") then
					pileAt = nil
				elseif elapsed - pileDue > num(DC.MAX_DEFER, 75) then
					pileAt = nil
				else
					pileAt = elapsed + num(DC.RETRY, 2)
				end
			end
			-- the assemble shot: every 0.5 s while everybody is in profit
			if assembleFrom and not assembleDone and elapsed >= assembleFrom
				and elapsed >= 20 and left >= 15 and (elapsed * 2) % 1 < dt * 2 then
				if D:request("ASSEMBLE_SHOT") then assembleDone = true end
			end
			-- a stunt somebody bought
			if stuntAt and elapsed >= stuntAt then
				stuntAt = nil
				D:note("STUNT_CONFETTI_CANNON", 24)
			end
			-- VERA, every 0.5 s (OCT6 F1: she comes in first, once, for the floor)
			if arriveAt and not veraArrived and elapsed >= arriveAt and (elapsed * 2) % 1 < dt * 2 then
				if D:request("VERA_ARRIVES", 0, { ambient = true }) then
					veraArrived = true
					table.insert(ambient, { kind = "VERA_ARRIVES", at = elapsed })
				end
			end
			if veraArrived and (elapsed * 2) % 1 < dt * 2 then
				for p = 1, players do
					local due = tips[p][1]
					if due and elapsed >= due then
						if D:request("VERA_TIP", 0, { ambient = true }) then
							table.remove(tips[p], 1)
							table.insert(ambient, { kind = "VERA_TIP", at = elapsed })
						end
					end
				end
			end
			-- the desk phone
			if elapsed >= nextRing then
				if D:request("DESK_CALL", 0, { ambient = true }) then
					table.insert(ambient, { kind = "DESK_CALL", at = elapsed })
					nextRing = elapsed + num(CALLS.GAP_MIN, 45) + rng:NextNumber() * (num(CALLS.GAP_MAX, 80) - num(CALLS.GAP_MIN, 45))
				else
					nextRing = elapsed + 3
				end
			end
		end

		-- the bell
		S.marginOn = nil
		local rec = D.today
		S.phase = "SETTLEMENT"
		D:tick(0)
		local counted = 0
		for _, s in ipairs(rec.starts) do
			if s.counted then counted += 1 end
		end
		table.insert(result.days, {
			day = d, budget = rec.budget, maxTier = rec.maxTier, starts = rec.starts,
			ambient = ambient, margin = { mFrom, mTo }, liquidation = liqAt,
			counted = counted, denied = rec.denied, dropped = rec.dropped,
			softBudget = rec.softBudget, soft = rec.soft,
			plan = runPlan,
		})
		S.t += 100 -- settlement, debrief, shop
	end
	-- the run is over: back to the lobby (a next run on this rig is a new run)
	S.phase, S.day, S.left = "LOBBY", 0, 0
	D:tick(0)
	S.t += 30
	result.plan = D.run
	return result
end

--[[
	OCT6 F1: what happened in each run's first `seconds` (day 1): every
	start and every ambient pop-up, in order. -> { { kinds = {..}, key = "A,B" } }
]]
function Sim.runStarts(results: { any }, seconds: number): { any }
	local out = {}
	for _, res in ipairs(results) do
		local d1 = res.days[1]
		local list = {}
		if d1 then
			for _, s in ipairs(d1.starts) do
				if s.at <= seconds then table.insert(list, { kind = s.kind, at = s.at }) end
			end
			for _, a in ipairs(d1.ambient) do
				if a.at <= seconds then table.insert(list, { kind = a.kind, at = a.at }) end
			end
		end
		table.sort(list, function(a, b) return a.at < b.at end)
		local kinds = {}
		for _, e in ipairs(list) do table.insert(kinds, e.kind) end
		table.insert(out, { kinds = kinds, key = table.concat(kinds, ","), plan = res.plan })
	end
	return out
end

--[[
	The owner's rules, as checks. Returns a list of problems (empty = all
	held). `forced` starts (a stunt a player bought) are the only ones
	allowed anywhere, and even after one the next start keeps the gap.
]]
function Sim.check(res: any, Config: any): { string }
	local DC = Config.EVENT_DIRECTOR or {}
	local dayLen = num(Config.PHASE_DURATION.TRADING, 300)
	local qs, qe = num(DC.QUIET_START, 20), num(DC.QUIET_END, 15)
	local cool = num(DC.LIQUIDATION_COOLDOWN, 8)
	local budgets = DC.BUDGET or {}
	local repeats = (DC.VARIETY or {}).REPEATS or {}
	local problems = {}
	local function bad(fmt: string, ...)
		if #problems < 40 then table.insert(problems, ("seed %d %s: "):format(res.seed, res.difficulty) .. fmt:format(...)) end
	end
	for _, dd in ipairs(res.days) do
		local gap = if dd.day <= 1 then num(DC.GAP_DAY1, num(DC.GAP, 25)) else num(DC.GAP, 25)
		local prevAt = nil
		for _, s in ipairs(dd.starts) do
			local natural = s.why ~= "force"
			if prevAt and natural and s.at - prevAt < gap - 1e-6 then
				bad("day %d: %s started %.2f s after the previous start (gap %d)", dd.day, s.kind, s.at - prevAt, gap)
			end
			prevAt = s.at
			if natural then
				if s.at < qs - 1e-6 then bad("day %d: %s started at %.1f s, inside the quiet start", dd.day, s.kind, s.at) end
				if s.at > dayLen - qe + 1e-6 then bad("day %d: %s started at %.1f s, inside the quiet end", dd.day, s.kind, s.at) end
				if s.at >= dd.margin[1] and s.at < dd.margin[2] then
					bad("day %d: %s started at %.1f s during the margin call (%.1f-%.1f)", dd.day, s.kind, s.at, dd.margin[1], dd.margin[2])
				end
				if s.at >= dd.liquidation and s.at < dd.liquidation + cool then
					bad("day %d: %s started at %.1f s, %.1f s after a liquidation", dd.day, s.kind, s.at, s.at - dd.liquidation)
				end
				if s.tier > dd.maxTier then bad("day %d: %s is tier %d, the day allows %d", dd.day, s.kind, s.tier, dd.maxTier) end
				if dd.day == 1 and s.tier > 1 then bad("day 1: %s is tier %d", s.kind, s.tier) end
			end
		end
		if dd.counted > dd.budget then bad("day %d: %d budgeted starts, budget %d", dd.day, dd.counted, dd.budget) end
		-- 2026-10-05: the soft budget, and never the same event twice in a day
		if dd.soft and dd.softBudget and dd.soft > dd.softBudget then
			bad("day %d: %d soft starts, soft budget %d", dd.day, dd.soft, dd.softBudget)
		end
		local seen = {}
		for _, s in ipairs(dd.starts) do
			if s.why ~= "force" and not repeats[s.kind] then
				if seen[s.kind] then bad("day %d: %s started twice", dd.day, s.kind) end
				seen[s.kind] = true
			end
		end
		if dd.day == 1 then
			local b = budgets[1] or { 2, 3 }
			if dd.counted > b[2] then bad("day 1: %d starts, the most allowed is %d", dd.counted, b[2]) end
		end
		for _, a in ipairs(dd.ambient) do
			if a.at < qs - 1e-6 or a.at > dayLen - qe + 1e-6 then bad("day %d: ambient %s at %.1f s in a quiet window", dd.day, a.kind, a.at) end
			if a.at >= dd.margin[1] and a.at < dd.margin[2] then bad("day %d: ambient %s at %.1f s during the margin call", dd.day, a.kind, a.at) end
		end
	end
	return problems
end

--[[
	2026-10-05: variety over many runs. `results` = Sim.run results (one
	difficulty). Counts every non-forced, non-repeating start ("a fire"):
	  share[kind]     fires of kind / all fires (pooled over the runs)
	  maxRunShare     the worst single run's top kind share (+ which)
	  missing         offered somewhere, never fired in any run
	  consecutive     fires of a kind the day after it fired (per 100 fires)
	  perDay[d]       fires per day d (avg) · softPerDay[d] · ambientPerDay[d]
]]
function Sim.variety(results: { any }, Config: any): any
	local DC = Config.EVENT_DIRECTOR or {}
	local repeats = (DC.VARIETY or {}).REPEATS or {}
	local count, total = {}, 0
	local offered = {}
	local maxRunShare, maxRunKind = 0, nil
	local consec = 0
	local perDay, softPerDay, ambPerDay, allPerDay = {}, {}, {}, {}
	for _, res in ipairs(results) do
		for k in pairs(res.offered or {}) do offered[k] = true end
		local runCount, runTotal = {}, 0
		local prev = {}
		for _, dd in ipairs(res.days) do
			local today = {}
			for _, s in ipairs(dd.starts) do
				if s.why ~= "force" and not repeats[s.kind] then
					count[s.kind] = (count[s.kind] or 0) + 1
					runCount[s.kind] = (runCount[s.kind] or 0) + 1
					total += 1
					runTotal += 1
					perDay[dd.day] = (perDay[dd.day] or 0) + 1
					if prev[s.kind] then consec += 1 end
					today[s.kind] = true
				end
			end
			softPerDay[dd.day] = (softPerDay[dd.day] or 0) + (dd.soft or 0)
			ambPerDay[dd.day] = (ambPerDay[dd.day] or 0) + #dd.ambient
			allPerDay[dd.day] = (allPerDay[dd.day] or 0) + #dd.starts + #dd.ambient
			prev = today
		end
		for k, n in pairs(runCount) do
			if runTotal > 0 and n / runTotal > maxRunShare then maxRunShare, maxRunKind = n / runTotal, k end
		end
	end
	local share, missing = {}, {}
	for k, n in pairs(count) do share[k] = n / math.max(total, 1) end
	for k in pairs(offered) do
		if not count[k] and not repeats[k] then table.insert(missing, k) end
	end
	table.sort(missing)
	local n = math.max(#results, 1)
	for d, v in pairs(perDay) do perDay[d] = v / n end
	for d, v in pairs(softPerDay) do softPerDay[d] = v / n end
	for d, v in pairs(ambPerDay) do ambPerDay[d] = v / n end
	for d, v in pairs(allPerDay) do allPerDay[d] = v / n end
	return { share = share, total = total, missing = missing, maxRunShare = maxRunShare, maxRunKind = maxRunKind,
		consecutivePer100 = 100 * consec / math.max(total, 1), perDay = perDay, softPerDay = softPerDay,
		ambientPerDay = ambPerDay, allPerDay = allPerDay }
end

return Sim
