--!strict
--[[
	Heat — the meter that decides who gets arrested, and why that is fair.

	WIRED BY MAIN AS:
	    local Heat = require(Services.Heat)
	    local heat = Heat.new(bank)               -- Bank, because seizures are a
	                                              -- Bank mutation and C3 says every
	                                              -- one of those goes through Bank

	    -- after Shop is constructed (Shop needs Heat, Heat needs Shop's inventory,
	    -- so the loop is broken with a provider rather than a require):
	    heat:setInventoryProvider(function(itemId) return shop:has(itemId) end)

	    round:addPhaseListener(function(phase, payload) heat:onPhase(phase, payload) end)

	    -- inside the Heartbeat loop, after round:tick(dt):
	    heat:tick(dt)

	    -- a jailed player cannot trade. Before accepting ANY order:
	    if heat:isJailed(plr.Name) then
	        TradeResult:FireClient(plr, { kind = "error", message = heat:jailMessage(plr.Name) })
	        return
	    end

	    -- Shop calls heat:add(Config.HEAT_SOURCES key, playerName) itself.
	    -- Lane D's shredder can call heat:reduce(Config.INTERACT.SHREDDER.HEAT_RELIEF, ...)
	    -- Bail is a party decision, routed from the HUD's bail card (TradeRequest
	    -- { action = "bail", target = <username> }). Target is optional:
	    heat:bail(plr.Name, req.target)

	    -- THE LADDER (2026-09-29). The room reads the ladder and paces the
	    -- arrest through two providers, so neither service requires the other:
	    arrest:setPatrolProvider(function() return heat:patrolState() end)
	    heat:setArrestPacer(function(step, target) return arrest:readyFor(step, target) end)

	WHY THIS MODULE EXISTS

	Heat is the price tag on the only realistic way to beat a late-game quota.
	Two rules make it a decision instead of a tax, and both are load-bearing:

	  * CLEAN TRADING GENERATES ZERO HEAT. There is deliberately no passive
	    accrual anywhere in this file — no per-day tick, no "the SEC is watching
	    you anyway". Heat only ever arrives through Config.HEAT_SOURCES, which
	    means every point of it is traceable to something a named player chose to
	    buy. If you ever find yourself adding a drip, the item shop stops being a
	    choice and becomes a countdown.

	  * THE METER IS THE FIRM'S, THE ARREST IS YOURS. The investigation is
	    party-wide (Config.HEAT_SHARED) because the firm is what gets
	    investigated, but the cuffs land on the largest single contributor. Your
	    friend's greed raises the meter; your greed picks the victim. That split
	    is what turns the shop into an argument.

	THE LADDER (owner, 2026-09-29: "cops should start patrolling after about 25
	Heat, with higher and higher levels as you go up — so people know the
	consequences of their actions. Random arrest risk after 90.")

	A number on a HUD is not a consequence. A uniformed officer walking past
	your desk is. So the meter is read as a ladder of TIERS, each with a body
	count on the floor (the room staging lives in ArrestStaging; this file only
	decides which rung the firm is on):

	    25  WATCHED       one officer steps out of the lift and patrols
	    50  INVESTIGATED  two, and they stop to look at the suspect's desk
	    75  SURROUNDED    three; one stands at the lift doors
	    90  DANGER        a chance of arrest every second (see Heat.hazard)
	   100                the certain arrest, exactly as before

	The rungs have HYSTERESIS (Config.HEAT_LADDER.HYSTERESIS, default 5): you
	climb onto a rung at its number and only fall off it five points lower.
	Without it a shredder at 24/26 would march an officer out of the lift and
	back in again on every press.

	The patrol is sent home whenever the market is not open (patrolState reports
	zero officers outside TRADING), so the bell clears the floor and the next
	opening bell brings them back if the meter is still up.

	The arrest is fired as a SEQUENCE, not a result. Converge, ding, doors,
	walk, cuff, jail, release — spaced out so the client can play beats rather
	than snap a player into a cell. It is public, unskippable and slow on
	purpose: everyone else is still trading while it happens, which is the
	whole sting (DESIGN.md 8). Jail is a co-op problem, not a solo timeout.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

-- All four of these moved into Config at integration (constraint C1: Config is
-- the single source of truth). ARREST_BEATS in particular is shared with the
-- room staging in ArrestStaging.luau, and OFFSHORE_SHELTER is quoted to the
-- player in the shop description — both were drifting risks while they lived
-- here as locals.
local ARREST_BEATS     = Config.ARREST_BEATS
local OFFSHORE_SHELTER = Config.OFFSHORE_SHELTER
local BAIL_BASE        = Config.BAIL_BASE
local BAIL_DAY_SCALE   = Config.BAIL_DAY_SCALE

--[[
	The ladder's defaults. Config.HEAT_LADDER overrides every one of them (the
	lead merges it from merge2/heat.md); these exist so a Config without it
	still gets the owner's numbers rather than no ladder at all.

	`note` is the HUD's consequence line under the meter. Deadpan and short:
	the Heat card is 264 px wide and nothing on it may drop under 14 px, which
	is about 26 capitals; these are 22-24.
]]
local DEFAULT_TIERS = {
	{ at = 25, id = "WATCHED",      label = "WATCHED",      officers = 1, note = "AN OFFICER ON THE FLOOR" },
	{ at = 50, id = "INVESTIGATED", label = "INVESTIGATED", officers = 2, note = "THEY ARE WATCHING A DESK" },
	{ at = 75, id = "SURROUNDED",   label = "SURROUNDED",   officers = 3, note = "SOMEBODY IS ON THE LIFT" },
	{ at = 90, id = "DANGER",       label = "DANGER",       officers = 3, note = "IT COULD BE ANY SECOND" },
}

--[[
	How long each arrest beat may WAIT for the room before it goes anyway.

	The beats used to be fired on a fixed clock (Config.ARREST_BEATS `at`),
	and the room was expected to keep up. It could not: the officer stepped
	out at 2.5 s and was cuffing at 5.0 s, so he had 2.5 seconds to cross a
	floor that is ~50 studs from the lift to the desks, and the cuff beat
	simply teleported him the rest of the way. Then 1.2 s later the victim
	blinked into the cell. Nobody ever saw anybody walk anywhere.

	So the `at` spacing is kept as the MINIMUM between beats (every existing
	timing still holds as a floor) and a gated beat also waits for the room to
	say it is ready: the officer is at the victim (cuff), the victim has been
	walked into the lift and the doors have shut (jail), the patrol has closed
	in (ding). Each wait is capped, so a room that never answers — a missing
	rig, a pacer that was never wired, a victim who is somehow unreachable —
	costs a few seconds and never an arrest. Without a pacer at all, every gate
	is open and the old fixed clock is exactly what runs.
]]
-- jail: 20 covers the escort's own worst case (CUFF_HOLD 1 + ESCORT_TIMEOUT 14
-- + the last 3 s to the doors + 1.1 s of doors), so the cap only ever cuts in
-- when something is genuinely wrong.
-- ding: 4 s is ~56 studs at the patrol's closing speed, the far side of the
-- floor; a floor with no patrol on it is ready at once and loses nothing.
local GATE_DEFAULTS: { [string]: number } = { ding = 4, cuff = 15, jail = 20 }

local function ladder(): any
	local l = (Config :: any).HEAT_LADDER
	return if type(l) == "table" then l else {}
end

local function num(v: any, fallback: number): number
	return if type(v) == "number" then v else fallback
end

local function tiers(): { any }
	local t = ladder().TIERS
	if type(t) == "table" and #t > 0 then return t end
	return DEFAULT_TIERS
end

local Heat = {}
Heat.__index = Heat

--[[
	THE DANGER CURVE — the per-second hazard of a random arrest between the
	DANGER rung (90) and the certain arrest (100).

	    lambda(h) = HAZARD_FROM * (HAZARD_TO / HAZARD_FROM) ^ ((h - FROM) / (100 - FROM))
	    P(arrest in this one-second roll) = 1 - exp(-lambda)

	Geometric, not linear: every point of Heat above 90 multiplies the risk by
	the same factor (x1.37 per point at the defaults, 1/120 -> 1/5), so one
	more tick always FEELS worse than the last one did, and the curve arrives
	at the certain arrest at 100 already at a five-second mean — there is no
	cliff between 99 and 100, only the last step of a slope. A linear ramp
	spends most of 90-99 feeling nearly safe and then falls off a wall.

	Expected time to a random arrest while SITTING at a level (measured with
	scratchpad/heat/pace.luau, Broker, defaults):

	    Heat 90   lambda 0.0083/s   0.83% a second   mean 120 s   22% within 30 s
	    Heat 92          0.0157/s   1.56%            mean  64 s   38%
	    Heat 95          0.0408/s   4.00%            mean  25 s   71%
	    Heat 97          0.0771/s   7.42%            mean  13 s   90%
	    Heat 99          0.1455/s   13.6%            mean   7 s   99%

	So 90 is a live risk you can still act on (shred, close the position, bribe
	tonight) and 99 is a matter of seconds. Climbing THROUGH the band on a
	shady position, the chance of being picked before 100: 42% at 1.1 Heat/s
	(all-in NRML), 67% at 0.55/s (half the firm), 89% at 0.275/s — the slower
	you creep, the more rolls you give it, which is right.

	Rolled once per DANGER.TICK (1 s) of TRADING only, never while an arrest
	is already running, never in the shop.
]]
function Heat.hazard(h: number): number
	local D = ladder().DANGER or {}
	local from = num(D.FROM, 90)
	local top = Config.ARREST_THRESHOLD
	if h < from or h >= top then return 0 end
	local a = math.max(num(D.HAZARD_FROM, 1 / 120), 1e-9)
	local b = math.max(num(D.HAZARD_TO, 1 / 5), a)
	local span = math.max(top - from, 1e-6)
	return a * (b / a) ^ ((h - from) / span)
end

-- The chance that one roll of `dt` seconds at Heat `h` arrests somebody.
function Heat.dangerChance(h: number, dt: number): number
	return 1 - math.exp(-Heat.hazard(h) * dt)
end

function Heat.new(bank)
	local self = setmetatable({}, Heat)
	self.bank = bank
	self.heatEvent = Remotes.get("HeatChanged")
	self.arrestEvent = Remotes.get("ArrestEvent")

	self.value = 0
	self.contrib = {} :: { [string]: number }

	self.day = 0
	self.difficulty = Config.DIFFICULTIES[2]

	self._jailed = {} :: { [string]: number }   -- name -> seconds remaining
	-- S1 (2026-10-05, perf audit): a leaver's attribution row goes with
	-- them. `contrib` is also cleared every new run and on every arrest.
	-- `_jailed` is NOT cleared on leave on purpose: it empties itself when
	-- the sentence runs out (tick) and at every new run, and clearing it on
	-- leave would let a rejoin walk out of the cell.
	Players.PlayerRemoving:Connect(function(plr)
		self.contrib[plr.Name] = nil
	end)
	self._arresting = false
	self._inventory = nil :: ((string) -> boolean)?
	self._stepListeners = {} :: { (string, { [string]: any }) -> () }

	-- the ladder
	self.tier = 0                -- 0 = below the first rung
	self._phase = nil :: string?
	self._trading = false
	-- DANGER rolls. A seeded Random so a test can pin the outcome
	-- (Heat:setSeed); dangerRolls counts them so a test can see they happened.
	self.rng = Random.new()
	self._dangerAccum = 0
	self.dangerRolls = 0
	-- the arrest sequence: a pacer from the room, and a generation counter so
	-- a run that ends mid-arrest can stop the rest of the beats landing
	self._pacer = nil :: ((string, string) -> boolean)?
	self._arrestSeq = 0

	return self
end

--[[
	Subscribe to the arrest beats on the SERVER side.

	`_fireStep` already broadcasts each beat to clients so they can play the
	sequence, but the room itself has to react too — the elevator has to ding
	and open, an officer has to walk out, and the victim has to end up in the
	cell. That staging lives in ArrestStaging, which deliberately knows nothing
	about heat attribution, so it listens here instead of being called directly.

	Added at integration rather than by the lane that wrote this file: the
	alternative was for Main to monkey-patch `_fireStep`, which would have
	broken silently the first time this module was touched.

	Two steps exist only for the room and are ignored by the client strip
	(Alerts has no card for them): "converge" (fired before the ding, so the
	patrol already on the floor closes in first) and "abort" (the run ended
	mid-arrest; put everybody back).
]]
function Heat:onStep(fn: (string, { [string]: any }) -> ())
	table.insert(self._stepListeners, fn)
	return fn
end

-- Breaks the Shop <-> Heat cycle: Heat asks a question, it does not hold a
-- reference to the shop.
function Heat:setInventoryProvider(fn: (string) -> boolean)
	self._inventory = fn
end

function Heat:_owns(itemId: string): boolean
	if not self._inventory then return false end
	local ok, result = pcall(self._inventory, itemId)
	return ok and result == true
end

--[[
	The room's side of the arrest pacing. fn(step, targetName) -> ready.
	See GATE_DEFAULTS for why and what it gates. Returning anything but
	`false` (or throwing) counts as ready: a broken pacer must never be able
	to hold an arrest hostage.
]]
function Heat:setArrestPacer(fn: (string, string) -> boolean)
	self._pacer = fn
end

-- Tests pin the DANGER rolls with a seed; nil goes back to an unseeded one.
function Heat:setSeed(seed: number?)
	self.rng = if seed then Random.new(seed) else Random.new()
	self._dangerAccum = 0
end

-- ── the ladder ─────────────────────────────────────────────────────

--[[
	Re-read which rung the meter is on. Called after EVERY change to `value`
	and before the broadcast, so the HUD's tier label and the patrol count can
	never disagree with the number.

	Climb first, then fall: a jump from 10 to 80 lands on rung 3 in one call,
	and a drop to 0 (the arrest resets the meter) comes all the way down.
]]
function Heat:_updateTier()
	local list = tiers()
	local hyst = num(ladder().HYSTERESIS, 5)
	local t = math.clamp(self.tier, 0, #list)
	while t < #list and self.value >= num(list[t + 1].at, math.huge) do
		t += 1
	end
	while t > 0 and self.value < num(list[t].at, 0) - hyst do
		t -= 1
	end
	self.tier = t
end

function Heat:tierInfo(): any
	if self.tier <= 0 then return nil end
	return tiers()[self.tier]
end

-- The name on the file: the largest attributed contributor, or nil. Unlike
-- _largestContributor there is no random fallback — this is polled twice a
-- second, and a suspect who changes every poll is not a suspect.
function Heat:_suspect(): string?
	local best, bestN = nil, 0
	for name, n in pairs(self.contrib) do
		if n > bestN then best, bestN = name, n end
	end
	return best
end

--[[
	What the room should look like right now. ArrestStaging polls this (Main
	wires it as the patrol provider) instead of being told, so it can never
	miss a change: a tier that rose and fell inside one frame, a phase that
	moved while an officer was mid-walk, a server that just booted.

	`officers` is already zero outside TRADING — the bell sends the patrol
	home and that is decided here, next to the phase, not in the staging.
	`terminal` means the run is over (or was never running): tear down now,
	no walking.
]]
function Heat:patrolState()
	local def = self:tierInfo()
	local officers = if def then math.max(math.floor(num(def.officers, 0)), 0) else 0
	if not self._trading then officers = 0 end
	local P = Config.PHASE
	local phase = self._phase
	return {
		tier = self.tier,
		id = def and def.id or nil,
		officers = officers,
		trading = self._trading == true,
		phase = phase,
		terminal = phase == nil or phase == P.LOBBY or phase == P.COLLAPSE or phase == P.CASHOUT,
		suspect = self:_suspect(),
		arresting = self._arresting,
		value = self.value,
	}
end

-- ── the meter ──────────────────────────────────────────────────────

--[[
	`custody` and `bailPrice` ride along so the client can offer bail. They
	used to be nowhere: Heat:bail worked and Main accepted { action = "bail" },
	but the only thing a client ever learned about the cell was the arrest
	beats, which a player joining mid-sentence never saw, and the price was not
	in any packet at all. The snapshot goes out on every HeatChanged AND in
	every state push (Main's stateFor, twice a second), so this is enough on
	its own for the bail card to be right within half a second of anything.

	`custody` is sorted by username, which is the same order Heat:bail picks
	its default target in, so a client that sends no target and a client that
	shows custody[1] agree on who is being bought out.

	`tier` / `tierLabel` / `tierNote` / `officers` / `suspect` are the ladder,
	for the HUD's Heat card. `suspect` is a USERNAME (shared/Names renders it).
]]
function Heat:snapshot()
	local contributions = {}
	for name, n in pairs(self.contrib) do
		contributions[name] = math.floor(n + 0.5)
	end
	local custody = {}
	for _, name in ipairs(self:jailedPlayers()) do
		table.insert(custody, { name = name, secondsLeft = math.ceil(self._jailed[name] or 0) })
	end
	local def = self:tierInfo()
	return {
		value = math.floor(self.value + 0.5),
		max = Config.HEAT_MAX,
		contributions = contributions,
		custody = custody,
		bailPrice = self:bailPrice(),
		tier = self.tier,
		tierId = def and def.id or nil,
		tierLabel = def and (def.label or def.id) or nil,
		tierNote = def and def.note or nil,
		officers = if def then num(def.officers, 0) else 0,
		suspect = self:_suspect(),
	}
end

function Heat:_broadcast(extra: { [string]: any }?)
	local payload = self:snapshot()
	if extra then for k, v in pairs(extra) do payload[k] = v end end
	self.heatEvent:FireAllClients(payload)
end

function Heat:get(): number
	return self.value
end

-- The ONLY way heat goes up. `sourceKey` must be a Config.HEAT_SOURCES key, so
-- no caller can invent an amount and no caller can add heat anonymously.
function Heat:add(sourceKey: string, who: string?): number
	local base = Config.HEAT_SOURCES[sourceKey]
	if typeof(base) ~= "number" then
		warn(("[Heat] unknown heat source %q — ignored"):format(tostring(sourceKey)))
		return self.value
	end

	local amount = base * (self.difficulty.heatMult or 1)
	self.value = math.clamp(self.value + amount, 0, Config.HEAT_MAX)
	if who then
		self.contrib[who] = (self.contrib[who] or 0) + amount
	end

	self:_updateTier()
	self:_broadcast({ delta = amount, source = sourceKey, who = who })
	self:_checkArrest()
	return self.value
end

-- Regulator Bribe, the shredder, anything that buys the meter down. Relief is
-- NOT attributed away from anyone: you cannot launder your way off the top of
-- the contribution table, only lower the meter for everybody.
--[[
	Add a RAW amount of Heat, rather than a named source with a fixed size.

	`Heat:add` exists for one-off events with a known cost from
	Config.HEAT_SOURCES. This is for the continuous kind: holding a shady
	position earns Heat per second, so the amount is a rate times a dt and
	there is no table entry that could describe it.

	Still goes through the difficulty multiplier and still broadcasts, so the
	meter and the contribution breakdown behave identically either way.
]]
function Heat:accrue(amount: number, reason: string?, who: string?): number
	amount = tonumber(amount) or 0
	if amount <= 0 then return self.value end
	amount *= (self.difficulty.heatMult or 1)
	self.value = math.clamp(self.value + amount, 0, Config.HEAT_MAX)
	if who then
		self.contrib[who] = (self.contrib[who] or 0) + amount
	end
	self:_updateTier()
	self:_broadcast({ delta = amount, source = reason or "SHADY_POSITION", who = who })
	self:_checkArrest()
	return self.value
end

--[[
	GETTING NOTICED IS QUICK; BUILDING A CASE IS NOT.

	Owner, 2026-09-29: "it takes a while to get to 25 — maybe that's an issue".
	Measured (scratchpad/heat/pace.luau): a tenth of the firm in NRML took 227 s
	to reach the first rung — most of a 300 s day with nothing on the floor to
	say it was happening — while half the firm in NRML reaching the arrest in
	~3 minutes (HANDOFF_CONTINUE §4) is the calibrated number everybody likes.

	Raising the rate would shorten both. So only the stretch BELOW the first
	rung is sped up: shady accrual counts NOTICE_MULT times over until the
	meter reaches the WATCHED rung, and at the normal rate from there on. The
	officer turns up sooner; the distance from the officer to the cuffs is the
	distance it always was. Only the continuous shady accrual is boosted —
	every named source (the shop, the phone, the SEC) keeps its fixed size,
	and the dev panel's exact +N buttons are untouched.

	Returns the pre-difficulty amount to hand to accrue(). NOTICE_MULT absent
	or <= 1 is the old behaviour exactly.
]]
function Heat:_noticeBoost(raw: number): number
	local m = num(ladder().NOTICE_MULT, 1)
	if m <= 1 or raw <= 0 then return raw end
	local first = tiers()[1]
	local rung = first and num(first.at, 0) or 0
	local d = self.difficulty.heatMult or 1
	if d <= 0 then return raw end
	local room = rung - self.value          -- Heat still below the first rung
	if room <= 0 then return raw end
	if raw * m * d <= room then return raw * m end
	-- this tick crosses the rung: the part below it counts x m, the rest x 1
	local rawBelow = room / (d * m)
	return room / d + (raw - rawBelow)
end

--[[
	Where the continuous Heat comes from. Main wires this to Trade.

	A provider rather than a reference, for the same reason every other
	cross-service link in this codebase is one: Heat must not know what a
	position is, and Trade must not know what Heat is.
	fn() -> (heatPerSecond: number, whoToBlame: string?)
]]
function Heat:setExposureProvider(fn: () -> (number, string?))
	self._exposure = fn
end

function Heat:reduce(amount: number, reason: string?, who: string?): number
	local n = tonumber(amount)
	if not n or n <= 0 then return self.value end
	self.value = math.clamp(self.value - n, 0, Config.HEAT_MAX)
	self:_updateTier()
	self:_broadcast({ delta = -n, source = reason or "relief", who = who })
	return self.value
end

function Heat:_largestContributor(): string?
	local best, bestN = nil, -math.huge
	for name, n in pairs(self.contrib) do
		if n > bestN then best, bestN = name, n end
	end
	if best then return best end

	-- Nobody attributed (a scripted or debug heat gain). Somebody still has to
	-- answer for it; pick a player who is present rather than dropping it.
	local players = Players:GetPlayers()
	if #players > 0 then
		return players[math.random(1, #players)].Name
	end
	return nil
end

-- ── arrest ─────────────────────────────────────────────────────────

function Heat:_checkArrest()
	if self._arresting then return end
	if self.value < Config.ARREST_THRESHOLD then return end
	local target = self:_largestContributor()
	if not target then return end
	self:_arrest(target)
end

function Heat:_seize(target: string): (number, boolean)
	local fraction = Config.JAIL_CASH_PENALTY
	local sheltered = self:_owns("OFFSHORE")
	if sheltered then
		fraction *= (1 - OFFSHORE_SHELTER)
	end
	local taken = self.bank:seize(fraction, "arrest seizure", target)
	return taken, sheltered
end

function Heat:_fireStep(step: string, target: string, index: number, extra: { [string]: any }?)
	local payload: { [string]: any } = {
		step = step,
		target = target,
		index = index,
		total = #ARREST_BEATS + 1,   -- the beats, plus release
		value = math.floor(self.value + 0.5),
		max = Config.HEAT_MAX,
		jailSeconds = Config.JAIL_DURATION,
	}
	if extra then for k, v in pairs(extra) do payload[k] = v end end
	self.arrestEvent:FireAllClients(payload)

	-- The room reacts on the same beat the clients do. A listener that throws
	-- must not be able to strand an arrest half-played, so each is isolated —
	-- same reasoning as Round's phase listeners.
	for _, fn in ipairs(self._stepListeners) do
		local ok, err = pcall(fn, step, payload)
		if not ok then
			warn(("[Heat] arrest step listener failed on %s: %s"):format(step, tostring(err)))
		end
	end
end

function Heat:_ready(step: string, target: string): boolean
	local fn = self._pacer
	if not fn then return true end
	local ok, ready = pcall(fn, step, target)
	return (not ok) or ready ~= false
end

-- Wait for the room, at most `cap` seconds. False if the arrest was cancelled
-- (the run ended) while waiting.
function Heat:_gate(seq: number, step: string, target: string, cap: number): boolean
	local deadline = os.clock() + cap
	while os.clock() < deadline do
		if self._arrestSeq ~= seq then return false end
		if self:_ready(step, target) then return true end
		task.wait(0.1)
	end
	return self._arrestSeq == seq
end

-- One beat's own effects: the seizure on the cuff, the cell and the reset on
-- jail. Unchanged from when the beats were task.delays.
function Heat:_runBeat(beat: any, index: number, target: string)
	local text = beat.text
	if text:find("%%s") then text = text:format(target) end
	local extra: { [string]: any } = { text = text }

	if beat.step == "cuff" then
		local taken, sheltered = self:_seize(target)
		extra.seized = taken
		extra.sheltered = sheltered
		extra.bank = self.bank:balance()
		if sheltered then
			extra.note = "Offshore account held. Some of it never left."
		end

	elseif beat.step == "jail" then
		self._jailed[target] = Config.JAIL_DURATION

		-- The investigation closes with the arrest. Resetting here and
		-- not at release is deliberate: the party gets to keep trading
		-- with a clean meter while one of them is in the cell, which is
		-- exactly the trade the shop was offering all along.
		self.value = 0
		table.clear(self.contrib)
		self._arresting = false
		self:_updateTier()
		self:_broadcast({ arrestOf = target, reset = true })
		extra.bank = self.bank:balance()
	end

	self:_fireStep(beat.step, target, index, extra)
end

--[[
	The sequence. One thread, beats in order, each at least its Config `at`
	after the ding (the spacing is a floor, see GATE_DEFAULTS) and, for the
	gated ones, not before the room is ready. Time spent waiting on the room
	slides every later beat by the same amount, so the configured gaps between
	beats are always preserved.

	This used to be one task.delay per beat, scheduled up front "so a slow
	frame cannot swallow one". A single ordered loop cannot swallow one either
	— a slow frame delays the next beat, it never skips it — and it is the
	only shape in which a beat can wait for the room.

	`cause` is "DANGER" for a random arrest in the 90s, nil for the certain one.
]]
function Heat:_arrest(target: string, cause: string?)
	if self._arresting then return end   -- never two sequences at once
	self._arresting = true
	self._arrestSeq += 1
	local seq = self._arrestSeq
	local caps = ladder().GATES
	if type(caps) ~= "table" then caps = {} end

	task.spawn(function()
		-- Before the ding: the patrol already on the floor closes in on the
		-- name on the file. No text — the client strip ignores this step.
		self:_fireStep("converge", target, 0, { cause = cause })

		local start = os.clock()
		local slip = 0
		for index, beat in ipairs(ARREST_BEATS) do
			local due = start + (tonumber(beat.at) or 0) + slip
			while os.clock() < due do
				if self._arrestSeq ~= seq then return end
				task.wait(math.clamp(due - os.clock(), 0, 0.1))
			end
			if self._arrestSeq ~= seq then return end

			local cap = num(caps[beat.step], GATE_DEFAULTS[beat.step] or 0)
			if cap > 0 then
				local waited = os.clock()
				if not self:_gate(seq, beat.step, target, cap) then return end
				slip += os.clock() - waited
			end

			self:_runBeat(beat, index, target)
		end
	end)
end

--[[
	The run ended (or a new one began) mid-arrest. Stop the remaining beats
	and tell the room to put everybody back. Before this, a sequence begun
	late in a run kept firing into the next one: a "jail" beat six seconds
	after stopRun put somebody in the cell of a run that had not started.
]]
function Heat:_cancelArrest(reason: string)
	if not self._arresting then return end
	self._arrestSeq += 1
	self._arresting = false
	self:_fireStep("abort", "", 0, { reason = reason })
end

function Heat:_release(target: string, bailedBy: string?, paid: number?)
	self._jailed[target] = nil
	local text = if bailedBy
		then ("%s posted bail for %s. The firm is out the money."):format(bailedBy, target)
		else ("%s is released. No charges stuck. This time."):format(target)
	self:_fireStep("release", target, #ARREST_BEATS + 1, {
		text = text,
		bailedBy = bailedBy,
		paid = paid,
		bank = self.bank:balance(),
	})
	-- The meter did not move, but `custody` in the snapshot did. Without this
	-- the bail card would sit on screen until the next state push.
	self:_broadcast({ released = target, bailedBy = bailedBy })
end

-- ── jail ───────────────────────────────────────────────────────────

function Heat:isJailed(playerName: string): boolean
	return self._jailed[playerName] ~= nil
end

function Heat:jailMessage(playerName: string): string
	local left = self._jailed[playerName]
	if not left then return "Order rejected." end
	return ("In custody: %d seconds remaining. The market does not wait."):format(math.ceil(left))
end

function Heat:jailedPlayers(): { string }
	local out = {}
	for name in pairs(self._jailed) do table.insert(out, name) end
	table.sort(out)
	return out
end

function Heat:bailPrice(): number
	return math.floor(BAIL_BASE * (1 + BAIL_DAY_SCALE * math.max(self.day - 1, 0)))
end

-- Teammates buying you out, from the same pool the quota measures. That is the
-- decision: is he worth it, today, with this quota? (DESIGN.md Q-C.)
--
-- `targetName` is optional and is only ever a request: the bail card sends the
-- name it is showing, so two people in the cell cannot turn a click on one
-- into a payment for the other. Omitted, it is the first username in the
-- cell, which is the order `custody` is sent in.
function Heat:bail(payerName: string, targetName: string?): (boolean, string?)
	local prisoners = self:jailedPlayers()
	if #prisoners == 0 then
		return false, "Nobody is in custody."
	end
	local target = prisoners[1]
	if targetName ~= nil then
		if self._jailed[targetName] == nil then
			return false, "They are not in custody any more."
		end
		target = targetName
	end
	if target == payerName then
		return false, "You cannot post your own bail from in there."
	end

	local price = self:bailPrice()
	local ok, err = self.bank:debit(price, ("bail for %s"):format(target), payerName)
	if not ok then
		return false, err or "Insufficient funds."
	end

	self:_release(target, payerName, price)
	return true, ("Bail posted: $%d."):format(price)
end

-- ── lifecycle ──────────────────────────────────────────────────────

function Heat:onPhase(phase: string, payload)
	self._phase = phase
	-- shady exposure only earns Heat while the market is open; see tick().
	-- The patrol follows the same flag (patrolState), so the bell clears the
	-- floor and the DANGER rolls stop with the market.
	self._trading = (phase == Config.PHASE.TRADING)
	if not self._trading then
		self._shadyAccum = 0
		self._dangerAccum = 0
	end

	if payload then
		if typeof(payload.difficulty) == "string" then
			for _, d in ipairs(Config.DIFFICULTIES) do
				if d.id == payload.difficulty then self.difficulty = d break end
			end
		end

		if payload.newRun then
			self:_cancelArrest("new run")
			self.value = 0
			table.clear(self.contrib)
			table.clear(self._jailed)
			self._arresting = false
			self.day = 0
			self:_updateTier()
		end

		if typeof(payload.day) == "number" then
			-- day rollover: lie low and it cools (Config.HEAT_DECAY_PER_DAY)
			if payload.day > self.day and self.day > 0 and self.value > 0 then
				self.value = math.clamp(self.value - Config.HEAT_DECAY_PER_DAY, 0, Config.HEAT_MAX)
				self:_updateTier()
				self:_broadcast({ delta = -Config.HEAT_DECAY_PER_DAY, source = "decay" })
			end
			self.day = payload.day
		end
	end

	-- The run is over, however it ended. CASHOUT is as terminal as COLLAPSE,
	-- and a player who was in the cell when the firm cashed out would
	-- otherwise still be in it in the lobby afterwards. An arrest still
	-- playing is stopped first, so it cannot put anybody back in afterwards.
	if phase == Config.PHASE.COLLAPSE or phase == Config.PHASE.CASHOUT
		or phase == Config.PHASE.LOBBY then
		self:_cancelArrest("run over")
		for _, name in ipairs(self:jailedPlayers()) do
			self:_release(name, nil)
		end
	end
end

function Heat:tick(dt: number)
	--[[
		Shady exposure, applied once a second rather than every frame. The
		meter broadcasts on every change and sixty packets a second would be
		absurd; a one-second granularity is invisible on a meter that takes
		tens of seconds to fill.

		Only while TRADING: a position held across the settlement bell is
		force-closed anyway, and accruing Heat during the shop phase would
		punish people for a position they cannot close.
	]]
	if self._exposure and self._trading then
		self._shadyAccum = (self._shadyAccum or 0) + dt
		local every = ((Config :: any).SHADY or {}).TICK or 1
		if self._shadyAccum >= every then
			self._shadyAccum -= every
			local ok, rate, who = pcall(self._exposure)
			if ok and type(rate) == "number" and rate > 0 then
				self:accrue(self:_noticeBoost(rate * every), "SHADY_POSITION", who)
			end
		end
	end

	--[[
		DANGER: a roll every DANGER.TICK seconds while the meter sits in the
		band below the certain arrest. The accumulator restarts whenever the
		meter leaves the band, so the first roll is always one full tick after
		entering it — which is what lets a seeded test predict the exact roll.
	]]
	local D = ladder().DANGER or {}
	local from = num(D.FROM, 90)
	if self._trading and not self._arresting
		and self.value >= from and self.value < Config.ARREST_THRESHOLD then
		local every = math.max(num(D.TICK, 1), 0.05)
		self._dangerAccum += dt
		while self._dangerAccum >= every and not self._arresting do
			self._dangerAccum -= every
			self.dangerRolls += 1
			if self.rng:NextNumber() < Heat.dangerChance(self.value, every) then
				local target = self:_largestContributor()
				if target then
					self:_arrest(target, "DANGER")
				end
			end
		end
	else
		self._dangerAccum = 0
	end

	if next(self._jailed) == nil then return end
	local done = {}
	for name, left in pairs(self._jailed) do
		local remaining = left - dt
		if remaining <= 0 then
			table.insert(done, name)
		else
			self._jailed[name] = remaining
		end
	end
	-- release is driven off tick rather than task.delay so bail can cut a
	-- sentence short without leaving a stale timer to fire afterwards
	for _, name in ipairs(done) do
		self:_release(name, nil)
	end
end

return Heat
