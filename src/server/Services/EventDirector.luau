--!nonstrict
--[[
	EventDirector — OCT4 P2 (2026-10-04). "Events at the best times, not the
	worst."

	The owner's second playtest got THREE events at once on day 1. Every
	random scheduler in the game rolled on its own clock and none of them knew
	the others existed: Fortune's blessings/curses, Fortune's colour rows, the
	market's Events, OfficeComedy, OfficeDrills, Spectacle's forklift and the
	assemble shot, Bodies' sneeze, the expired drink, VERA's tips, the desk
	phone, the morning chain. Each one was individually spaced; together they
	stacked.

	This is the one place they all ASK. It does not decide WHAT happens or how
	often a service wants to — every service keeps its own odds, pools and
	feel. It only says yes or no to "may this start now?", and on a yes it
	holds the floor for that event's length.

	── THE RULES (Config.EVENT_DIRECTOR) ───────────────────────────────

	  1. One at a time. A granted event holds the floor for its SECONDS (+ its
	     telegraph lead), or until `done(kind)`. Then BREATH seconds of nothing.
	  2. GAP seconds between any two starts (GAP_DAY1 on the first day).
	  3. Quiet windows: nothing starts in the first QUIET_START seconds of the
	     trading day or lands in the last QUIET_END (a telegraph's lead counts:
	     it must LAND before the quiet end).
	  4. Bad moments: nothing starts while a blocker says so — a margin call /
	     boss fight, a liquidation beat (bullet time, the ragdoll and the drag,
	     plus LIQUIDATION_COOLDOWN after any liquidation), an arrest, a camera
	     beat (the elevator, the group photo, the assemble shot, bullet time),
	     or another scene still running. Main wires them (addBlocker). A
	     blocker holding continuously past its maxHold stops blocking: a
	     record a scene forgot to close must not silence the rest of the run.
	  5. The ramp. A per-day BUDGET of starts, rolled at the opening bell
	     (day 1: 2-3), and a MAX_TIER of intensity (day 1: tier <= 1). Both
	     indexed by the run day, shifted by Config.EVENT_RAMP_SHIFT after day 1
	     (Wolf ramps sooner, Intern later). Intensity = the highest of the
	     caller's tier, Config.EVENT_TIERS (harm) and EVENT_DIRECTOR.WILD
	     (how loud a harmless scene is: the pool party is harmless and wild).
	  6. PACE: the k-th budgeted start of the day waits until
	     QUIET_START + k * (usable day / budget) * PACE, so a small budget is
	     spread over the day instead of spent in the first two minutes.

	  Request flavours:
	    normal    counts against the budget and the pace, holds the floor
	    reserved  `reserve(kind)` at plan time took a budget slot for it (the
	              day-1 signature, GRR MONDAYS); skips the pace
	    free      holds the floor and sets the gap, never touches the budget
	              (the morning chain: a ritual, not a roll)
	    ambient   small terminal/phone things (VERA's tips, the ringing phone,
	              the expired can appearing): only the quiet windows, the bad
	              moments and "not while something is running" apply; nothing
	              is held and nothing counted
	    force     dev panel, tests, and things players CAUSED (a stunt bought,
	              the phone answered, the can drunk): always granted, but the
	              start is recorded so the next random event spaces after it

	── VARIETY + VOLUME (2026-10-05, "I'm getting the same events") ─────

	  7. Never twice in one day: a kind that started today is refused
	     ("already today") — except VARIETY.REPEATS (the phone, VERA's three
	     beats, the vended can), which are one mechanic, not one event.
	  8. Rarely two days running: the first ask of a day rolls whether the
	     kind RESTS today — fired yesterday: allowed at VARIETY.YESTERDAY,
	     two days ago at TWO_DAYS. VARIETY.DAY_CHANCE gives a kind a base
	     chance on top (VERA: not every day). A resting kind is refused all
	     day ("resting today"); a deferred ask of it is dropped at once.
	     Memory is per server (dayKey), so it carries across runs too.
	  9. pick(poolKey, pool): every random pool (Fortune blessings / curses,
	     colour rows, market rows) picks HERE. A sliding shuffle bag: a
	     member that had its turn weighs VARIETY.BAG_USED until BAG_FILL of
	     the rest of its pool has had a turn since. Already-today, resting
	     and over-tier members are left out before the pick. (`poolKey`
	     names the pool in logs; the memory is per kind.)
	 10. The SOFT budget: the daily auto-rolls (SOFT: the sneeze, reply all,
	     the money pile, the assemble shot) and the ambient pop-ups (the
	     phone, VERA) spend SOFT_BUDGET instead of BUDGET, so they never
	     eat the big events' slots and the floor is not constantly busy.
	     A SOFT scene still holds the floor and keeps the GAP; an ambient
	     soft pop-up keeps SOFT_GAP from the last one. SOFT_ONCE kinds
	     (VERA_TIP) pay once a day: her three beats are one event.

	── RUN BEATS (OCT6 F1, the 2026-10-06 playtest: "VERITY always pops up at
	   the start of the round. GRR MONDAYS always pops up.") ─────────────

	 11. Once per RUN (the opening bell of day 1) the director rolls the
	     run's signature beats, RUN_BEATS: whether GRR MONDAYS happens this
	     run (GRR_CHANCE, never two runs in a row on one server), and
	     whether VERA is installed this run, on which day and when
	     (VERA_CHANCE, or VERA_AGAIN after a run she was in; VERA_DAYS,
	     VERA_AT: never the first minute). `runPlan()` hands it out;
	     OfficeComedy and Mechanics read it. Before, both were every run.
	 12. The opening: each day rolls FIRST_START {min, max}; no normal or
	     soft start happens before it ("opening"), so the first thing of a
	     day is not always whatever asked first at QUIET_START. Ambient,
	     free, reserved and forced starts are not held by it.

	  BYPASS: while `setBypass(fn)` returns true (Main: the test runner is
	  running) every request is granted, unrecorded. Dev-panel buttons and
	  tests call the services' fire functions directly and never reach here.
	  UNWIRED: until Main calls `wire(...)` every request is granted, so a
	  failed Main block can never silence the game.

	── API ─────────────────────────────────────────────────────────────

	    local D = require(Services.EventDirector).get()   -- the live singleton
	    D:request(kind, tier?, opts?) -> (granted, reason)
	        opts: { seconds?, lead?, ambient?, free?, force? }
	    D:done(kind)                      release the floor early
	    D:defer(kind, tier?, opts?, alive?, fire) -> granted now?
	        ask now and every RETRY s until granted (fire() runs, spawned),
	        alive() is false, the day ends, or MAX_DEFER (opts.maxDefer) passes
	        (opts.onDrop() runs). For things scheduled at a time.
	    D:reserve(kind, tier?) -> boolean / D:unreserve(kind)
	    D:allows(kind, tier?) -> boolean  tier only: filter a pool before picking
	    D:note(kind, seconds?)            = request(kind, 0, { force = true })
	    D:noteLiquidation()
	    D:addBlocker(name, fn, maxHold?)  fn() -> truthy token while it is a bad
	                                      moment (a new token restarts maxHold)
	    D:setBypass(fn) · D:wire(stateFn) stateFn() -> (phase, day, timeLeft, difficultyId)
	    D:tick(dt)                        Heartbeat: syncs the day, runs defers
	    D:report() -> string · D.history  per day: budget, maxTier, starts
	    D:pick(poolKey, pool, weightOf?) -> row?   the variety picker (rule 9)
	    D:resting(kind) -> boolean        sits today out (rule 8)
	    EventDirector.seeded(name) -> Random   clock-µs xor name hash, never constant
	    D:runPlan() -> { run, grr, vera = { day, at }? }   this run's beats (rule 11)
	    D:forceRun(fields?)               tests: the NEXT run's plan takes these
	                                      fields (vera = false: not this run)

	  EventDirector.new({ config, clock, rng, spawn, state }) builds an
	  isolated one (the simulation test); `.get()` is the live one.
]]

local EventDirector = {}
EventDirector.__index = EventDirector

local the: any = nil

local function num(v: any, d: number): number
	local n = tonumber(v)
	if n == nil then return d end
	return n
end

-- Every event RNG is seeded from the wall clock in microseconds XOR a hash
-- of the service's name, XOR a counter: two services built in the same frame
-- never share a sequence, and nothing is ever seeded with a constant.
local seedCount = 0
local function hashName(s: string): number
	local h = 5381
	for i = 1, #s do h = (h * 33 + string.byte(s, i)) % 2147483647 end
	return h
end
function EventDirector.seeded(name: string?): any
	seedCount += 1
	local clock = if tick then tick() else os.clock()
	local micros = math.floor((clock * 1e6) % 2147483647)
	local seed = bit32.bxor(micros, hashName(tostring(name or "?")), (seedCount * 7919) % 2147483647)
	return Random.new(seed)
end

local function liveConfig(): any
	local RS = game:GetService("ReplicatedStorage")
	return require(RS:WaitForChild("Shared"):WaitForChild("Config"))
end

function EventDirector.new(opts: any?)
	local o = opts or {}
	local self = setmetatable({}, EventDirector)
	self.Config = o.config or liveConfig()
	self.clock = o.clock or os.clock
	self.rng = o.rng or EventDirector.seeded("EventDirector")
	self.spawn = o.spawn or task.spawn
	self.stateFn = o.state
	self.wired = o.state ~= nil
	self.bypassFn = nil
	self.blockers = {}
	self.trading = false
	self.day = 0
	self.dayKey = 0
	self.left = 0
	self.elapsed = 0
	self.lastLiquidation = -math.huge
	self.defers = {}
	self.log = {}
	self.history = {}
	self.lastBlockScan = -math.huge
	-- variety memory (rules 7-9): kind -> the dayKey / turn it last started
	self.mem = { turn = 0, lastKey = {}, lastTurn = {} }
	-- OCT6 F1 rule 11: the run's beats, and what the last run had
	self.runMem = { runs = 0, lastGrr = false, lastVera = false }
	self.run = nil
	self.runForce = nil
	self.firstStart = 0
	self:_resetDay(0, nil)
	return self
end

function EventDirector.get()
	if not the then the = EventDirector.new() end
	return the
end

function EventDirector:cfg(): any
	return (self.Config :: any).EVENT_DIRECTOR or {}
end

-- ─────────────────────────────────────────────────────────────────────
-- wiring
-- ─────────────────────────────────────────────────────────────────────
function EventDirector:wire(stateFn: () -> (string, number, number, string?))
	self.stateFn = stateFn
	self.wired = true
	self:_sync()
end

function EventDirector:setBypass(fn: () -> boolean)
	self.bypassFn = fn
end

function EventDirector:addBlocker(name: string, fn: () -> any, maxHold: number?)
	table.insert(self.blockers, { name = name, fn = fn, maxHold = maxHold })
end

function EventDirector:noteLiquidation()
	self.lastLiquidation = self.clock()
end

function EventDirector:_bypassed(): boolean
	if self:cfg().ENABLED == false or not self.wired then return true end
	local fn = self.bypassFn
	if not fn then return false end
	local ok, res = pcall(fn)
	return ok and res == true
end

-- ─────────────────────────────────────────────────────────────────────
-- the day
-- ─────────────────────────────────────────────────────────────────────
function EventDirector:_rampDay(day: number, diffId: string?): number
	if day <= 1 then return 1 end
	local shifts = (self.Config :: any).EVENT_RAMP_SHIFT or {}
	return math.max(day + num(shifts[tostring(diffId or "")], 0), 2)
end

function EventDirector:_resetDay(day: number, diffId: string?)
	local C = self:cfg()
	self.dayKey += 1
	self.day = day
	local r = self:_rampDay(math.max(day, 1), diffId)
	local budgets = C.BUDGET or { { 2, 3 } }
	local b = budgets[math.min(r, #budgets)] or { 2, 3 }
	local lo, hi = math.floor(num(b[1], 2)), math.floor(num(b[2], b[1] or 3))
	self.budget = if hi > lo then self.rng:NextInteger(lo, hi) else lo
	self.budgetRange = { lo, hi }
	local tiers = C.MAX_TIER or { 1 }
	self.maxTierToday = num(tiers[math.min(r, #tiers)], 3)
	local softs = C.SOFT_BUDGET or { { 3, 4 } }
	local sb = softs[math.min(r, #softs)] or { 3, 4 }
	local slo, shi = math.floor(num(sb[1], 3)), math.floor(num(sb[2], sb[1] or 4))
	self.softBudget = if shi > slo then self.rng:NextInteger(slo, shi) else slo
	self.softUsed = 0
	self.softPaid = {}
	self.lastSoft = -math.huge
	self.firedToday = {}
	self.rest = {}
	self.started = 0
	self.reserved = {}
	self.reservedCount = 0
	self.active = nil
	self.lastStart = -math.huge
	self.lastEnd = -math.huge
	-- OCT6 F1 rule 12: when the day's first normal start may come
	local fs = C.FIRST_START
	if type(fs) == "table" and day > 0 then
		local flo, fhi = num(fs[1], 0), num(fs[2], fs[1] or 0)
		self.firstStart = if fhi > flo then self.rng:NextNumber(flo, fhi) else flo
	else
		self.firstStart = 0
	end
	-- OCT6 F1 rule 11: a new run (its first opening bell) rolls its beats
	if day == 1 then self:_planRun() end
	self:_flushDefers("day over")
	self.lastDenied = {}
	if day > 0 then
		if day == 1 then table.clear(self.history) end
		self.today = { day = day, budget = self.budget, maxTier = self.maxTierToday,
			softBudget = self.softBudget, soft = 0, ambient = {},
			starts = {}, denied = 0, dropped = {} }
		table.insert(self.history, self.today)
		if #self.history > 20 then table.remove(self.history, 1) end
	else
		self.today = nil
	end
end

function EventDirector:_state(): (string?, number, number, string?)
	if self.stateFn then
		local ok, phase, day, left, diff = pcall(self.stateFn)
		if ok then return phase, num(day, 0), num(left, 0), diff end
	end
	return nil, 0, 0, nil
end

function EventDirector:_sync()
	if not self.stateFn then return end
	local phase, day, left, diff = self:_state()
	local trading = phase == (self.Config :: any).PHASE.TRADING
	if trading and (not self.trading or day ~= self.day) then
		self:_resetDay(day, diff)
	elseif not trading and self.trading then
		self:_flushDefers("day over")
		self.active = nil
	end
	self.trading = trading
	local dayLen = num(((self.Config :: any).PHASE_DURATION or {}).TRADING, 300)
	self.left = left
	self.elapsed = dayLen - left
end

-- Main's phase listener calls this too, so a day boundary is seen on the
-- exact beat even before the next Heartbeat.
function EventDirector:onPhase(_phase: string?, _payload: any?)
	self:_sync()
end

-- ─────────────────────────────────────────────────────────────────────
-- intensity
-- ─────────────────────────────────────────────────────────────────────
function EventDirector:tierOf(kind: string, tier: number?): number
	local C = self:cfg()
	local harm = (self.Config :: any).EVENT_TIERS or {}
	local wild = C.WILD or {}
	return math.max(num(tier, 0), num(harm[kind], 0), num(wild[kind], 0))
end

function EventDirector:maxTier(): number
	self:_sync()
	return self.maxTierToday
end

-- Tier only. For pickers: drop what today cannot have BEFORE choosing, so a
-- refused wild pick does not cost the roll a mild one could have used.
function EventDirector:allows(kind: string, tier: number?): boolean
	if self:_bypassed() then return true end
	self:_sync()
	return self:tierOf(kind, tier) <= self.maxTierToday
end

-- ─────────────────────────────────────────────────────────────────────
-- variety (rules 7-10)
-- ─────────────────────────────────────────────────────────────────────
function EventDirector:_variety(): any
	return self:cfg().VARIETY or {}
end

function EventDirector:_repeats(kind: string): boolean
	return ((self:_variety().REPEATS or {}) :: any)[kind] == true
end

function EventDirector:_soft(kind: string): boolean
	return ((self:cfg().SOFT or {}) :: any)[kind] == true
end

-- rule 8: does this kind sit today out? Rolled once, on its first ask.
function EventDirector:resting(kind: string): boolean
	local r = self.rest[kind]
	if r ~= nil then return r end
	local V = self:_variety()
	local chance = 1
	local base = (V.DAY_CHANCE or {})[kind]
	if base ~= nil and self.day >= num(V.DAY_CHANCE_FROM, 2) then chance = num(base, 1) end
	if not (V.EVERY_DAY or {})[kind] then
		local last = self.mem.lastKey[kind]
		local ago = if last then self.dayKey - last else math.huge
		if ago == 1 then
			chance *= num(V.YESTERDAY, 0.15)
		elseif ago == 2 then
			chance *= num(V.TWO_DAYS, 0.5)
		end
	end
	r = chance < 1 and self.rng:NextNumber() >= chance
	self.rest[kind] = r
	return r
end

function EventDirector:_remember(kind: string)
	self.mem.turn += 1
	self.mem.lastTurn[kind] = self.mem.turn
	self.mem.lastKey[kind] = self.dayKey
	self.firedToday[kind] = true
end

local function weighted(rng: any, list: { any }, w: { number }): any?
	if #list == 0 then return nil end
	local total = 0
	for _, x in ipairs(w) do total += x end
	if total <= 0 then return list[rng:NextInteger(1, #list)] end
	local r = rng:NextNumber() * total
	local acc = 0
	for i, e in ipairs(list) do
		acc += w[i]
		if r <= acc then return e end
	end
	return list[#list]
end

--[[
	Rule 9: the one random picker. `pool` is a list of rows with an `id`
	(or plain kind strings); `weightOf(row)` defaults to row.weight or 1.
	Returns nil when nothing in the pool may happen today. Bypassed (tests,
	an unwired director): a plain weighted pick, no memory.
]]
function EventDirector:pick(poolKey: string, pool: { any }, weightOf: ((any) -> number)?): any?
	local function idOf(e: any): string
		return if type(e) == "table" then tostring(e.id) else tostring(e)
	end
	local function baseW(e: any): number
		local w = if weightOf then weightOf(e) else (if type(e) == "table" then e.weight else nil)
		return math.max(num(w, 1), 0)
	end
	if #pool == 0 then return nil end
	if self:_bypassed() then
		local w = {}
		for i, e in ipairs(pool) do w[i] = baseW(e) end
		return weighted(self.rng, pool, w)
	end
	self:_sync()
	local cands = {}
	for _, e in ipairs(pool) do
		local k = idOf(e)
		if not (self.firedToday[k] and not self:_repeats(k))
			and self:tierOf(k) <= self.maxTierToday and not self:resting(k) then
			table.insert(cands, e)
		end
	end
	if #cands == 0 then return nil end
	local V = self:_variety()
	-- a sliding shuffle bag: a member is "in the bag" again once BAG_FILL of
	-- the rest of the pool has had a turn since its own
	local need = math.ceil((#pool - 1) * num(V.BAG_FILL, 0.75))
	local function used(k: string): boolean
		local mine = self.mem.lastTurn[k]
		if not mine then return false end
		local since = 0
		for _, e in ipairs(pool) do
			local o = self.mem.lastTurn[idOf(e)]
			if o and o > mine then since += 1 end
		end
		return since < need
	end
	local w = {}
	for i, e in ipairs(cands) do
		w[i] = baseW(e) * (if used(idOf(e)) then num(V.BAG_USED, 0.05) else 1)
	end
	return weighted(self.rng, cands, w)
end

-- ─────────────────────────────────────────────────────────────────────
-- OCT6 F1 rule 11: the run's signature beats
-- ─────────────────────────────────────────────────────────────────────
function EventDirector:_planRun(): any
	local R = self:cfg().RUN_BEATS or {}
	local m = self.runMem
	m.runs += 1
	local rng = self.rng
	local grr = rng:NextNumber() < num(R.GRR_CHANCE, 1)
	if m.lastGrr and R.GRR_NEVER_TWICE ~= false then grr = false end
	local chance = if m.lastVera then num(R.VERA_AGAIN, num(R.VERA_CHANCE, 1)) else num(R.VERA_CHANCE, 1)
	local vera = nil
	if rng:NextNumber() < chance then
		local days, at = R.VERA_DAYS or { 1, 1 }, R.VERA_AT or { 60, 60 }
		local dlo, dhi = math.floor(num(days[1], 1)), math.floor(num(days[2], days[1] or 1))
		local alo, ahi = num(at[1], 60), num(at[2], at[1] or 60)
		vera = {
			day = if dhi > dlo then rng:NextInteger(dlo, dhi) else dlo,
			at = if ahi > alo then rng:NextNumber(alo, ahi) else alo,
		}
	end
	local plan: any = { run = m.runs, grr = grr, vera = vera }
	local f = self.runForce
	self.runForce = nil
	if type(f) == "table" then
		if f.grr ~= nil then plan.grr = f.grr == true end
		if f.vera == false then
			plan.vera = nil
		elseif type(f.vera) == "table" then
			plan.vera = { day = num(f.vera.day, 1), at = num(f.vera.at, 60) }
		end
		plan.forced = true
	end
	m.lastGrr = plan.grr == true
	m.lastVera = plan.vera ~= nil
	self.run = plan
	return plan
end

function EventDirector:runPlan(): any
	self:_sync()
	if not self.run then self:_planRun() end
	return self.run
end

function EventDirector:forceRun(fields: any?)
	self.runForce = fields
end

-- ─────────────────────────────────────────────────────────────────────
-- the floor
-- ─────────────────────────────────────────────────────────────────────
function EventDirector:_activeNow(): any?
	local a = self.active
	if a and self.clock() >= a.untilAt then
		self.lastEnd = a.untilAt
		self.active = nil
		a = nil
	end
	return a
end

function EventDirector:_blocked(): string?
	local now = self.clock()
	for _, b in ipairs(self.blockers) do
		local ok, v = pcall(b.fn)
		if ok and v ~= nil and v ~= false then
			if b.token ~= v or b.since == nil then
				b.token = v
				b.since = now
			end
			if not b.maxHold or now - b.since < b.maxHold then
				return b.name
			end
		else
			b.token = nil
			b.since = nil
		end
	end
	if now - self.lastLiquidation < num(self:cfg().LIQUIDATION_COOLDOWN, 8) then
		return "liquidation"
	end
	return nil
end

function EventDirector:_gap(): number
	local C = self:cfg()
	if self.day <= 1 then return num(C.GAP_DAY1, num(C.GAP, 25)) end
	return num(C.GAP, 25)
end

function EventDirector:_decide(kind: string, tier: number?, opts: any): (boolean, string)
	local C = self:cfg()
	if opts.force then return true, "force" end
	if not self.trading then return false, "market closed" end

	-- rules 7 + 8: variety. Both hold all day (a deferred ask drops at once).
	if self.firedToday[kind] and not self:_repeats(kind) then return false, "already today" end
	if self:resting(kind) then return false, "resting today" end

	local qs, qe = num(C.QUIET_START, 20), num(C.QUIET_END, 15)
	if self.elapsed < qs then return false, "quiet start" end
	if self.left - num(opts.lead, 0) < qe then return false, "quiet end" end

	local bad = self:_blocked()
	if bad then return false, "bad moment: " .. bad end

	local active = self:_activeNow()
	if active then return false, "busy: " .. tostring(active.kind) end
	local now = self.clock()

	local soft = self:_soft(kind)
	if opts.ambient then
		-- the moment a scene lands is not the moment for a pop-up either
		if now - self.lastStart < num(C.AMBIENT_GAP, 6) then return false, "just started" end
		if soft and not self.softPaid[kind] then
			if self.softUsed >= self.softBudget then return false, "soft budget" end
			if now - self.lastSoft < num(C.SOFT_GAP, 20) then return false, "soft gap" end
		end
		return true, "ambient"
	end

	-- OCT6 F1 rule 12: the day's opening is not always the same moment
	if not opts.free and not ((self.reserved[kind] or 0) > 0) and self.elapsed < self.firstStart then
		return false, ("opening (%ds)"):format(math.floor(self.firstStart))
	end

	if now - self.lastEnd < num(C.BREATH, 6) then return false, "breath" end
	if now - self.lastStart < self:_gap() then return false, "gap" end

	local t = self:tierOf(kind, tier)
	if t > self.maxTierToday then
		return false, ("tier %d > %d on day %d"):format(t, self.maxTierToday, self.day)
	end

	if opts.free then return true, "free" end

	-- rule 10: the daily auto-rolls spend the soft budget, never the main one
	if soft then
		if self.softUsed >= self.softBudget then return false, "soft budget" end
		return true, "soft"
	end

	if (self.reserved[kind] or 0) > 0 then return true, "reserved" end
	if self.started + self.reservedCount >= self.budget then return false, "budget" end

	-- PACE: spread a small budget over the day
	local dayLen = num(((self.Config :: any).PHASE_DURATION or {}).TRADING, 300)
	local usable = math.max(dayLen - qs - qe, 1)
	local slot = usable / math.max(self.budget, 1)
	local earliest = qs + self.started * slot * num(C.PACE, 0.6)
	if self.started > 0 and self.elapsed < earliest then
		return false, ("pace (%ds)"):format(math.floor(earliest))
	end
	return true, "ok"
end

-- refusals that hold for the rest of the day: a deferred ask stops waiting
local TERMINAL = { ["already today"] = true, ["resting today"] = true, ["soft budget"] = true }
EventDirector.TERMINAL = TERMINAL

function EventDirector:_logIt(kind: string, ok: boolean, why: string)
	if not ok then
		-- a resting kind asked every half second is not a refusal worth counting
		if self.today and not TERMINAL[why] then self.today.denied += 1 end
		-- a deferred ask repeats every couple of seconds; log a reason once
		if self.lastDenied[kind] == why then return end
		self.lastDenied[kind] = why
	else
		self.lastDenied[kind] = nil
	end
	table.insert(self.log, { at = math.floor(self.elapsed * 10) / 10, day = self.day, kind = kind, ok = ok, why = why })
	if #self.log > 200 then table.remove(self.log, 1) end
end

function EventDirector:_start(kind: string, tier: number?, opts: any, why: string)
	local C = self:cfg()
	local secs = num(opts.seconds, num((C.SECONDS or {})[kind], num(C.DEFAULT_SECONDS, 20)))
	secs = math.min(secs, num(C.MAX_HOLD, 75)) + num(opts.lead, 0)
	local now = self.clock()
	self.active = { kind = kind, startedAt = now, untilAt = now + secs }
	self.lastStart = now
	local counted = false
	self:_remember(kind)
	if why == "soft" then
		self.softUsed += 1
		self.lastSoft = now
		if self.today then self.today.soft += 1 end
	end
	if why == "reserved" then
		self.reserved[kind] -= 1
		self.reservedCount -= 1
		self.started += 1
		counted = true
	elseif why == "ok" then
		self.started += 1
		counted = true
	end
	if self.today then
		table.insert(self.today.starts, { kind = kind, at = self.elapsed, tier = self:tierOf(kind, tier),
			counted = counted, soft = why == "soft", why = why, hold = secs })
	end
end

function EventDirector:request(kind: string, tier: number?, opts: any?): (boolean, string)
	local o = opts or {}
	if self:_bypassed() then return true, "bypass" end
	self:_sync()
	local ok, why = self:_decide(kind, tier, o)
	self:_logIt(kind, ok, why)
	if ok then pcall(function() require(script.Parent.Analytics).eventFired(kind, tier) end) end -- S3
	if ok and not o.ambient then
		self:_start(kind, tier, o, why)
	elseif ok then
		-- an ambient pop-up: nothing held; remembered, and a soft one paid
		self:_remember(kind)
		if self:_soft(kind) and not self.softPaid[kind] then
			self.softUsed += 1
			self.lastSoft = self.clock()
			if self.today then self.today.soft += 1 end
			if ((self:cfg().SOFT_ONCE or {}) :: any)[kind] then self.softPaid[kind] = true end
		end
		if self.today then
			table.insert(self.today.ambient, { kind = kind, at = self.elapsed })
		end
	end
	return ok, why
end

function EventDirector:note(kind: string, seconds: number?): boolean
	return (self:request(kind, 0, { force = true, seconds = seconds }))
end

function EventDirector:done(kind: string)
	local a = self.active
	if a and a.kind == kind then
		self.lastEnd = math.min(self.clock(), a.untilAt)
		self.active = nil
	end
end

function EventDirector:reserve(kind: string, tier: number?): boolean
	if self:_bypassed() then return true end
	self:_sync()
	if not self.trading then return false end
	if self:tierOf(kind, tier) > self.maxTierToday then return false end
	if self.firedToday[kind] or self:resting(kind) then return false end
	if self.started + self.reservedCount >= self.budget then return false end
	self.reserved[kind] = (self.reserved[kind] or 0) + 1
	self.reservedCount += 1
	self:_logIt(kind, true, "reserve")
	return true
end

function EventDirector:unreserve(kind: string)
	if (self.reserved[kind] or 0) > 0 then
		self.reserved[kind] -= 1
		self.reservedCount -= 1
	end
end

-- ─────────────────────────────────────────────────────────────────────
-- deferred asks (things scheduled for a time)
-- ─────────────────────────────────────────────────────────────────────
function EventDirector:_tryDefer(e: any): string
	if e.alive then
		local ok, live = pcall(e.alive)
		if not ok or not live then return "dead" end
	end
	local granted, why = self:request(e.kind, e.tier, e.opts)
	if not granted and TERMINAL[why] then
		e.deadWhy = why
		return "dead"
	end
	if granted then
		self.spawn(function()
			local ok, err = pcall(e.fire)
			if not ok then warn("[EventDirector] " .. tostring(e.kind) .. ": " .. tostring(err)) end
		end)
		return "fired"
	end
	e.nextTry = self.clock() + num(self:cfg().RETRY, 2)
	return "wait"
end

function EventDirector:defer(kind: string, tier: number?, opts: any?, alive: (() -> boolean)?, fire: () -> ()): boolean
	local o = opts or {}
	local e = { kind = kind, tier = tier, opts = o, alive = alive, fire = fire,
		deadline = self.clock() + num(o.maxDefer, num(self:cfg().MAX_DEFER, 75)),
		dayKey = self.dayKey, nextTry = 0 }
	local r = self:_tryDefer(e)
	if r == "fired" then return true end
	if r == "dead" then
		self:_drop(e, e.deadWhy or "cancelled")
		return false
	end
	e.dayKey = self.dayKey   -- a request may have just opened the day
	table.insert(self.defers, e)
	return false
end

function EventDirector:_drop(e: any, why: string)
	if e.opts and e.opts.reserved then self:unreserve(e.kind) end
	if self.today and e.dayKey == self.dayKey then
		table.insert(self.today.dropped, { kind = e.kind, why = why, at = self.elapsed })
	end
	if e.opts and e.opts.onDrop then pcall(e.opts.onDrop, why) end
end

function EventDirector:_flushDefers(why: string)
	local list = self.defers
	self.defers = {}
	for _, e in ipairs(list) do self:_drop(e, why) end
end

function EventDirector:tick(_dt: number?)
	self:_sync()
	local now = self.clock()
	-- keep the blockers' "since" honest even when nobody is asking
	if now - self.lastBlockScan >= 0.5 then
		self.lastBlockScan = now
		self:_blocked()
	end
	local i = 1
	while i <= #self.defers do
		local e = self.defers[i]
		if e.dayKey ~= self.dayKey or not self.trading then
			table.remove(self.defers, i)
			self:_drop(e, "day over")
		elseif now >= e.deadline then
			table.remove(self.defers, i)
			self:_drop(e, "waited too long")
		elseif now >= e.nextTry then
			local r = self:_tryDefer(e)
			if r == "fired" or r == "dead" then
				table.remove(self.defers, i)
				if r == "dead" then self:_drop(e, e.deadWhy or "cancelled") end
			else
				i += 1
			end
		else
			i += 1
		end
	end
end

-- ─────────────────────────────────────────────────────────────────────
-- reading it
-- ─────────────────────────────────────────────────────────────────────
function EventDirector:report(): string
	self:_sync()
	local a = self:_activeNow()
	local lines = {
		("EventDirector: %s, day %d, %ds in, budget %d/%d used (+%d reserved), soft %d/%d, tier <= %d, %d waiting%s"):format(
			if self:_bypassed() then "BYPASSED" else "on", self.day, math.floor(self.elapsed),
			self.started, self.budget, self.reservedCount, self.softUsed, self.softBudget, self.maxTierToday, #self.defers,
			if a then (", holding for %s %ds"):format(a.kind, math.floor(a.untilAt - self.clock())) else ""),
	}
	-- OCT6 F1: this run's beats and today's opening
	local rp = self.run
	if rp then
		table.insert(lines, ("this run: GRR MONDAYS %s · VERA %s · today's first start not before %ds"):format(
			if rp.grr then "yes (day 1)" else "no",
			if rp.vera then ("day %d at %ds"):format(rp.vera.day, math.floor(rp.vera.at)) else "not this run",
			math.floor(self.firstStart or 0)))
	end
	local bad = self:_blocked()
	if bad then table.insert(lines, "bad moment now: " .. bad) end
	if self.today then
		local s = {}
		for _, st in ipairs(self.today.starts) do
			table.insert(s, ("%s@%d(%s)"):format(st.kind, math.floor(st.at), st.why))
		end
		table.insert(lines, "today: " .. (if #s > 0 then table.concat(s, ", ") else "nothing yet")
			.. (" · %d refusals"):format(self.today.denied))
		local resting = {}
		for k, r in pairs(self.rest) do if r then table.insert(resting, k) end end
		table.sort(resting)
		if #resting > 0 then table.insert(lines, "resting today: " .. table.concat(resting, ", ")) end
	end
	return table.concat(lines, "\n")
end

return EventDirector
