--!strict
--[[
	Fortune — firm-wide blessings and curses, and the bull that makes them
	happen more often.

	Owner's design (2026-09-27): during a trading day random things happen to
	the FIRM — a client wires a thank-you, an SEC agent turns up in the lobby,
	Saturday's yacht bill arrives. Each roll is a blessing or a curse at
	Config.FORTUNE.GOOD_CHANCE. Rubbing the bull does not make you luckier; it
	makes the day LOUDER: the event rate is multiplied by BULL_MULT for the rest
	of the day, in both directions. It counts once per firm per day, however
	many people rub it however many times.

	The catalog is Config.FORTUNE_EVENTS. Every effect is applied through a
	service that already owns that number — Bank for money, Heat for heat,
	Trade.mods for trading rules — so nothing here keeps its own copy of state
	that another system also believes it owns.

	Announcements reuse the MarketEvent remote and Alerts' banner (telegraph ->
	land -> end), with tint "up" for a blessing and "down" for a curse.

	WIRED BY MAIN AS:
	    local fortune = Fortune.new({ bank = bank, trade = trade, heat = heat, round = round })
	    fortune:onPhase(phase, payload)  -- from the phase hook
	    fortune:tick(dt)                 -- from the Heartbeat
	    fortune:isTradingLocked() / fortune:lockMessage()  -- in orderBlocked
	    interactables:setBullHandler(function(plr) return fortune:rubBull(plr.Name) end)
	    fortune:setSurfaceHandler(function(name, on) news:setSurfaceEnabled(name, on) end)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Names = require(Shared.Names)
local Remotes = require(Shared.Remotes)

local Fortune = {}
Fortune.__index = Fortune

local F = Config.FORTUNE
--[[
	COLOUR — the second, independent roll.

	Cosmetic events used to be ordinary FORTUNE_EVENTS rows with a `kind` the
	dispatcher does not recognise, so they sat in the blessing pool and could
	fire INSTEAD of a real blessing. With one of them (the interns) that was a
	17% dilution and nobody noticed. With the comedy slate it would have been
	60%: six times in ten a blessing would land as nothing, the game would feel
	stingier, and no single change would explain why.

	So they get their own budget. It rolls on its own clock, has its own gap and
	its own telegraph, never touches `sinceLast`, and can fire while a Fortune
	event is already telegraphed. Same reasoning that already puts the interns
	outside the single-scene lock: chaos is allowed to happen DURING something
	else.

	Announcements keep the `FORTUNE_` id prefix so Alerts and SetPieces need no
	changes — the only thing that differs is which budget paid for it.
]]
local C = (Config :: any).COLOUR or {}
local COLOUR_EVENTS = (Config :: any).COLOUR_EVENTS or {}

--[[
	OCT4 P2: the EventDirector (Services/EventDirector) gates the RANDOM rolls
	below (the Fortune budget and the colour budget): its tier filter runs on
	the pool before the pick, then the pick asks for the floor. trigger(id),
	triggerColour(id) and the debug hook are never gated (dev panel, tests);
	triggerSide (the answered phone) is recorded as a forced start. With no
	director module, everything is granted, as before.
]]
-- B24 (2026-10-04): the accusation's queue (see _land's `accuse`)
local ACCUSE_LEAD = 3      -- s before it: no new random roll (a 2.5 s telegraph would land on it)
local ACCUSE_CLEAR = 4.5   -- s a banner holds the screen
local ACCUSE_WAIT = 8      -- s at most it waits for the screen

local function director(): any?
	local ok, d = pcall(function()
		local m = script.Parent:FindFirstChild("EventDirector")
		return if m then (require(m) :: any).get() else nil
	end)
	return if ok then d else nil
end

-- 2026-10-15: a row may carry `weight` (the pool pick; default 1). The colour
-- pool stays flat.
local function rowWeight(e: any): number
	return tonumber(e and e.weight) or 1
end

function Fortune.new(deps)
	local self = setmetatable({}, Fortune)
	self.bank = deps.bank
	self.trade = deps.trade
	self.heat = deps.heat
	self.round = deps.round
	self.remote = Remotes.get("MarketEvent")
	self.rng = (function() local ok, r = pcall(function() return (require(script.Parent:FindFirstChild("EventDirector") :: any) :: any).seeded("Fortune") end) return if ok and r then r else Random.new() end)() -- 2026-10-05: seeded per service, never constant

	self.trading = false
	self.elapsed = 0
	self.sinceLast = math.huge
	self.bullRubbed = false
	self.bullBy = nil :: string?
	-- 2026-10-11: timed luck (a made basketball shot). Counts as a rubbed bull
	-- for the ODDS of two-sided events, never for how often events come.
	self.luckUntil = 0
	self.pending = nil :: any -- an event telegraphed but not landed yet
	self.sinceColour = math.huge
	self.pendingColour = nil :: any -- a colour event, on its own budget
	self.timers = {} :: { { left: number, undo: () -> (), id: string, label: string } }
	self.lockUntil = 0
	self.lockText = ""
	self.clock = 0
	self.listeners = {} :: { (any) -> () }
	-- Bumped at the opening AND the closing bell. A delayed beat (the
	-- bathroom's accusation) captures it and dies if it has moved, so nothing
	-- scheduled on day N can land after the bell or into day N+1.
	self.dayToken = 0
	self.accused = nil :: string? -- username of the last person accused; debug read
	-- 2026-10-15: id -> fn(row) -> false keeps a row out of the random pools (setApplicable)
	self.applicableHooks = {} :: { [string]: (any) -> boolean }

	--[[
		Every event in both tables must be classified in Config.EVENT_TIERS.
		Checked here, loudly, once: an unclassified event silently defaults to
		ungated everywhere else, which means a MAJOR curse landing on day one
		with nothing to show it should not have. Cheaper to read a warning at
		startup than to find it in a playtest.
	]]
	local missing = {}
	for _, e in ipairs(Config.FORTUNE_EVENTS) do
		if Config.eventTierOf(e.id) == nil then table.insert(missing, e.id) end
	end
	for _, e in ipairs(Config.EVENTS) do
		if Config.eventTierOf(e.id) == nil then table.insert(missing, e.id) end
	end
	for _, e in ipairs(COLOUR_EVENTS) do
		if Config.eventTierOf(e.id) == nil then table.insert(missing, e.id) end
	end
	if #missing > 0 then
		warn("[Fortune] unclassified events (add to Config.EVENT_TIERS): " .. table.concat(missing, ", "))
	else
		print(("[Fortune] %d fortune + %d market + %d colour events, all classified")
			:format(#Config.FORTUNE_EVENTS, #Config.EVENTS, #COLOUR_EVENTS))
	end
	return self
end

-- ── the bull ────────────────────────────────────────────────────────────

-- Returns true if THIS rub is the one that counted today.
--[[
	Watch every announcement this service makes.

	Fortune is the authority on what is happening to the firm, and the banner
	is only one way of saying it. SetPieces uses this to act the same beats
	out physically. The listener gets the EXACT payload the clients get — no
	private shape, so nothing here can drift out of step with the banner — and
	is called inside a pcall, because a listener that throws must not stop the
	event landing.
]]
function Fortune:onEvent(fn: (any) -> ())
	table.insert(self.listeners, fn)
end

-- The one place an announcement leaves this service. Everything is signed on
-- the way out; see the matching note in Events:_fire.
function Fortune:_announce(payload: any)
	if payload.source == nil then
		payload.source = "THE FIRM"
	end
	if payload.tier == nil and type(payload.id) == "string" then
		-- ids cross the wire as FORTUNE_<id>; the tier table is keyed on the
		-- bare id, the same key the Config tables use
		payload.tier = Config.eventTierOf((payload.id:gsub("^FORTUNE_", ""))) or 0
	end
	-- A `quiet` land reaches the listeners but not the screen: the row's own
	-- service draws the banner, because only it knows who the banner is
	-- about (Pranks: "[NAME] IS WEARING THE CHAIN TODAY").
	if not payload.quiet then
		self.remote:FireAllClients(payload)
	end
	-- B24: the accusation waits for a clear screen. A quiet land counts too:
	-- its own service draws the banner a moment later (measured: THROWBACK)
	self.lastBannerAt = os.clock()
	for _, fn in ipairs(self.listeners) do
		local ok, err = pcall(fn, payload)
		if not ok then warn("[Fortune] listener errored: " .. tostring(err)) end
	end
end

function Fortune:rubBull(who: string): boolean
	if self.bullRubbed then
		return false
	end
	self.bullRubbed = true
	self.bullBy = who
	self:_announce({
		phase = "land",
		id = "BULL_RUBBED",
		source = "THE BULL",
		label = "THE BULL HAS BEEN RUBBED",
		-- `who` is the USERNAME and stays that way in self.bullBy above, because
		-- that is identity. The banner gets the display name. See shared/Names.
		text = ("%s RUBBED THE BULL"):format(Names.upperForUser(who)),
		blurb = "Fortune events are twice as likely for the rest of today. Good AND bad.",
		tint = Color3.fromRGB(245, 179, 1),
		hold = 3.5,
	})
	return true
end

function Fortune:bullRubbedToday(): boolean
	return self.bullRubbed
end

--[[
	Luck (owner, 2026-10-11: a made shot "just provides better luck"). The
	bull is the luck in this game; a lucky window is the bull's odds without
	the bull's louder day. Windows don't stack past the longest one; the bell
	ends it (see onPhase).
]]
function Fortune:addLuck(seconds: number)
	self.luckUntil = math.max(self.luckUntil, self.clock + math.max(seconds, 0))
end

function Fortune:luckLeft(): number
	return math.max(0, self.luckUntil - self.clock)
end

function Fortune:isLucky(): boolean
	return self.bullRubbed or self.clock < self.luckUntil
end

-- ── phase + tick ────────────────────────────────────────────────────────

function Fortune:onPhase(phase: string, _payload)
	if phase == Config.PHASE.PREP then
		-- a new day: the bull can be rubbed again, nothing is pending
		self.bullRubbed = false
		self.bullBy = nil
		self.pending = nil
		self.pendingColour = nil
		self.colourFiredToday = {}
	end
	local wasTrading = self.trading
	self.trading = (phase == Config.PHASE.TRADING)
	if self.trading ~= wasTrading then
		self.dayToken += 1
	end
	if self.trading and not wasTrading then
		self.elapsed = 0
		-- OCT4 P2: a roll waiting on the director died with yesterday
		self.waitingRoll = nil
		self.waitingColour = nil
		self.sinceLast = math.huge
		-- Colour starts its first gap already spent, so the office can be funny
		-- early in a day rather than waiting out a cooldown from nothing.
		self.sinceColour = math.huge
	elseif wasTrading and not self.trading then
		-- the bell ends every timed effect; nothing leaks into the shop
		self:_clearTimers()
		self.pending = nil
		self.pendingColour = nil
		self.lockUntil = 0
		self.luckUntil = 0
	end
end

function Fortune:tick(dt: number)
	self.clock += dt

	-- timed effects run down whatever the phase
	for k = #self.timers, 1, -1 do
		local t = self.timers[k]
		t.left -= dt
		if t.left <= 0 then
			table.remove(self.timers, k)
			pcall(t.undo)
			self:_announce({ phase = "end", id = t.id, text = t.label .. " — OVER" })
		end
	end

	if not self.trading then
		return
	end
	self.elapsed += dt
	self.sinceLast += dt

	-- Colour first, and deliberately outside the early return below: a Fortune
	-- event sitting in telegraph must not stop the office being funny.
	self:_tickColour(dt)

	if self.pending then
		self.pending.left -= dt
		if self.pending.left <= 0 then
			local ev = self.pending.def
			self.pending = nil
			self:_land(ev)
		end
		return
	end

	local dayLen = Config.PHASE_DURATION.TRADING or 300
	local left = dayLen - self.elapsed
	if self.elapsed < F.QUIET_START or left < F.QUIET_END + F.TELEGRAPH then
		return
	end
	if self.sinceLast < F.MIN_GAP then
		return
	end

	-- Poisson rate per second, spread over the part of the day that can host
	-- an event. Difficulty's eventChanceMult applies, as it does to the market.
	local window = math.max(dayLen - F.QUIET_START - F.QUIET_END, 1)
	local diff = self.round and self.round.difficulty
	local rate = F.PER_DAY / window * ((diff and diff.eventChanceMult) or 1)
	if self.bullRubbed then
		rate *= F.BULL_MULT
	end
	if self.rng:NextNumber() < rate * dt then
		self:_autoTrigger()
	end
end

--[[
	OCT4 P2: the random Fortune roll, through the director. Same coin, same
	pool, same pick as trigger(); the director's tier filter thins the pool
	first, then the pick asks for the floor. Refused, the pick WAITS ITS TURN
	(director:defer: asks again every RETRY s, for at most MAX_DEFER) and
	this budget does not roll again while it waits — a refused roll that was
	simply lost let the planned schedulers take every free slot, and the
	chimp never came. Granted late, the pick is re-checked (_applicable) and
	lands as a normal trigger(id).
]]
function Fortune:_autoTrigger()
	if self.waitingRoll then return end
	if os.clock() < (self.accuseHoldUntil or 0) then return end   -- B24
	local d = director()
	local good = self.rng:NextNumber() < F.GOOD_CHANCE
	local pool = {}
	for _, e in ipairs(Config.FORTUNE_EVENTS) do
		if (e.good == true) == good and self:_applicable(e) and (not d or d:allows(e.id)) then
			table.insert(pool, e)
		end
	end
	if #pool == 0 then return end
	-- 2026-10-05: the director's variety picker (shuffle bag, never twice a
	-- day, rarely two days running); nil = nothing on this side may run today
	local def = if d then d:pick(if good then "FORTUNE_GOOD" else "FORTUNE_BAD", pool, rowWeight)
		else pool[self.rng:NextInteger(1, #pool)]
	if not def then return end
	if not d then self:trigger(def.id) return end
	local token = self.dayToken
	self.waitingRoll = def.id
	d:defer(def.id, nil, {
		lead = F.TELEGRAPH,
		onDrop = function() if self.waitingRoll == def.id then self.waitingRoll = nil end end,
	}, function()
		-- the test runner's quiet pushes `elapsed` far below zero
		return self.trading and self.dayToken == token and self.elapsed >= 0
	end, function()
		if self.waitingRoll == def.id then self.waitingRoll = nil end
		if self.pending or not self.trading or not self:_applicable(def) then
			d:done(def.id)
			return
		end
		self:trigger(def.id)
	end)
end

-- OCT4 P2: the random colour roll, through the director (as above).
function Fortune:_autoColour()
	if self.waitingColour then return end
	if os.clock() < (self.accuseHoldUntil or 0) then return end   -- B24
	local d = director()
	local pool = {}
	for _, e in ipairs(COLOUR_EVENTS) do
		if not (e.once and self.colourFiredToday and self.colourFiredToday[e.id])
			and (not d or d:allows(e.id)) then
			table.insert(pool, e)
		end
	end
	if #pool == 0 then return end
	-- 2026-10-05: the director's variety picker (as above)
	local def = if d then d:pick("COLOUR", pool, function() return 1 end) else pool[self.rng:NextInteger(1, #pool)]
	if not def then return end
	if not d then self:triggerColour(def.id) return end
	local token = self.dayToken
	self.waitingColour = def.id
	d:defer(def.id, nil, {
		lead = C.TELEGRAPH or 2.5,
		onDrop = function() if self.waitingColour == def.id then self.waitingColour = nil end end,
	}, function()
		return self.trading and self.dayToken == token and self.elapsed >= 0
	end, function()
		if self.waitingColour == def.id then self.waitingColour = nil end
		if self.pendingColour or not self.trading then
			d:done(def.id)
			return
		end
		self:triggerColour(def.id)
	end)
end

--[[
	The colour budget: its own clock, its own gap, its own telegraph.

	Deliberately shorter and more frequent than Fortune's. These cost nothing,
	so they can afford to be common — that is the whole point of paying for them
	out of a separate pot.
]]
function Fortune:_tickColour(dt: number)
	if #COLOUR_EVENTS == 0 then return end
	self.sinceColour += dt

	if self.pendingColour then
		self.pendingColour.left -= dt
		if self.pendingColour.left <= 0 then
			local ev = self.pendingColour.def
			self.pendingColour = nil
			self:_land(ev)
		end
		return
	end

	local dayLen = Config.PHASE_DURATION.TRADING or 300
	local qs = C.QUIET_START or 12
	local qe = C.QUIET_END or 12
	local tel = C.TELEGRAPH or 2.5
	local left = dayLen - self.elapsed
	if self.elapsed < qs or left < qe + tel then return end
	if self.sinceColour < (C.MIN_GAP or 18) then return end

	local window = math.max(dayLen - qs - qe, 1)
	local rate = (C.PER_DAY or 2.2) / window
	if self.rng:NextNumber() < rate * dt then
		self:_autoColour()
	end
end

-- Roll and telegraph one colour event. `id` forces a specific one (testing).
function Fortune:triggerColour(id: string?)
	local def
	if id then
		for _, e in ipairs(COLOUR_EVENTS) do
			if e.id == id then def = e break end
		end
	else
		local pool = {}
		for _, e in ipairs(COLOUR_EVENTS) do
			-- `once` rows fire at most once per day, so a callback like HE'S
			-- BACK cannot become the whole day's comedy on a bad roll.
			if not (e.once and self.colourFiredToday and self.colourFiredToday[e.id]) then
				table.insert(pool, e)
			end
		end
		if #pool == 0 then return end
		def = pool[self.rng:NextInteger(1, #pool)]
	end
	if not def then return end

	self.colourFiredToday = self.colourFiredToday or {}
	self.colourFiredToday[def.id] = true
	self.sinceColour = 0
	local tel = C.TELEGRAPH or 2.5
	self.pendingColour = { def = def, left = tel }
	self:_announce({
		phase = "telegraph",
		id = "FORTUNE_" .. def.id,
		label = def.label,
		text = def.telegraph,
		inSeconds = tel,
		good = true,
	})
end

-- Roll and telegraph an event. `id` forces a specific one (testing).
function Fortune:trigger(id: string?)
	local def
	if id then
		for _, e in ipairs(Config.FORTUNE_EVENTS) do
			if e.id == id then def = e break end
		end
		-- so `fortune trigger <COLOUR_ID>` works from the debug hook as well
		if not def then
			for _, e in ipairs(COLOUR_EVENTS) do
				if e.id == id then def = e break end
			end
		end
	else
		local good = self.rng:NextNumber() < F.GOOD_CHANCE
		local pool = {}
		for _, e in ipairs(Config.FORTUNE_EVENTS) do
			if (e.good == true) == good and self:_applicable(e) then
				table.insert(pool, e)
			end
		end
		if #pool == 0 then return end
		def = pool[self.rng:NextInteger(1, #pool)]
	end
	if not def then return end
	self.sinceLast = 0
	self.pending = { def = def, left = F.TELEGRAPH }
	self:_announce({
		phase = "telegraph",
		id = "FORTUNE_" .. def.id,
		label = def.label,
		text = def.telegraph,
		inSeconds = F.TELEGRAPH,
		good = def.good,
		-- 2026-10-15: a row may name its app (BUY THE DIP: THE MARKET); nil = THE FIRM
		source = (def :: any).source,
	})
end

-- A blessing (true) or a curse (false) right now, bypassing the timer — the
-- desk phone uses this when a favour pays off or a wildcard is accepted.
function Fortune:triggerSide(good: boolean)
	if self.pending or not self.trading then return end
	local pool = {}
	for _, e in ipairs(Config.FORTUNE_EVENTS) do
		if (e.good == true) == good and self:_applicable(e) then
			table.insert(pool, e)
		end
	end
	if #pool == 0 then return end
	-- OCT4 P2: a player caused this one (they answered the phone); never
	-- refused, but recorded, so the next random event spaces after it.
	-- 2026-10-05: picked for variety too (falls back to any if all rest)
	local d = director()
	local def = (d and d:pick(if good then "FORTUNE_GOOD" else "FORTUNE_BAD", pool, rowWeight))
		or pool[self.rng:NextInteger(1, #pool)]
	if d then d:note(def.id) end
	self:trigger(def.id)
end

-- Skip events that would do nothing right now (a fat finger with no open
-- positions, a parachute when one is already armed).
function Fortune:_applicable(e): boolean
	--[[
		THE DAY RAMP, curses only. A blessing is never held back — good things
		are allowed on day one, and gating them would make an early run feel
		emptier rather than kinder.

		The day and the difficulty come from Round, which is the only authority
		on either. If Round is not wired (a bare Studio harness), the ramp is
		skipped rather than guessed at: an unguarded event is a better failure
		than a run where nothing can ever happen.
	]]
	if e.good ~= true and self.round then
		local tier = Config.eventTierOf(e.id)
		if tier == nil then
			warn("[Fortune] " .. tostring(e.id) .. " has no entry in Config.EVENT_TIERS; treating it as MAJOR")
			tier = 3
		end
		local diffId = self.round.difficulty and self.round.difficulty.id
		if tier > Config.maxEventTier(self.round.day or 1, diffId) then
			return false
		end
	end

	-- 2026-10-15: the row's own service may say "not now" (MemeTrades:
	-- DIAMOND HANDS needs somebody holding something)
	local hook = self.applicableHooks and self.applicableHooks[e.id]
	if hook then
		local ok, res = pcall(hook, e)
		if ok and res == false then return false end
	end

	if e.kind == "fatFinger" then
		return next(self.trade.open) ~= nil
	elseif e.kind == "parachute" then
		return not self.trade.mods.refundNextLiq
	elseif e.kind == "heatDown" then
		return self.heat:get() > 0
	elseif e.kind == "tip" then
		-- a tip nobody can act on is a banner that lies
		return self.shockHandler ~= nil
	elseif e.id == "COFFEE_RUN" then
		-- The joke is a standoff: somebody has to go so the others get paid.
		-- Alone there is nobody to be paid, so it is only ever a loss (15s
		-- off the terminal, or 5 Heat) — it needs a second person in the room.
		return #Players:GetPlayers() >= 2
	end
	return true
end

-- ── effects ─────────────────────────────────────────────────────────────

function Fortune:_quota(): number
	return math.max(tonumber(self.round and self.round.quota) or 0, 20_000)
end

function Fortune:_timed(def, undo: () -> ())
	table.insert(self.timers, { left = def.duration or 30, undo = undo, id = "FORTUNE_" .. def.id, label = def.label })
end

function Fortune:_clearTimers()
	for _, t in ipairs(self.timers) do
		pcall(t.undo)
	end
	table.clear(self.timers)
end

function Fortune:_land(def)
	local kind = def.kind
	local mods = self.trade.mods
	local detail = def.blurb

	if kind == "bank" then
		local amt = math.floor(self:_quota() * (def.amount or 0) / 100) * 100
		if amt > 0 then
			self.bank:credit(amt, "fortune " .. def.id, nil)
			detail = ("%s  +$%d"):format(def.blurb, amt)
		elseif amt < 0 then
			local take = math.min(-amt, self.bank:balance())
			if take > 0 then
				self.bank:debit(take, "fortune " .. def.id, nil)
			end
			detail = ("%s  -$%d"):format(def.blurb, take)
		end

	elseif kind == "wire" then
		--[[
			THE WIRE. Two outcomes, and which one happens is not Fortune's
			call — it depends on whether the SEC agent is on the floor at this
			exact moment, which only SetPieces knows.

			So Fortune ASKS, through a hook Main wires up. Same one-way shape as
			setPieces:setDoorHandler: the service that owns the fact answers the
			question, and nothing about scenes leaks in here. With no hook
			wired (a bare harness) she always gets through, which is the safe
			failure — a free payout beats an unexplained penalty.

			It adds Heat either way. Smuggling cash through your own office for
			a payout with no downside was the one event in the slate that was
			pure upside for committing a crime.
		]]
		local W = (Config :: any).WIRE or {}
		local caught = false
		if self.caughtHook then
			local ok, res = pcall(self.caughtHook)
			caught = ok and res == true
		end
		local quota = self:_quota()
		if caught then
			local owed = math.floor(quota * (def.amount or 0)
				* (W.CAUGHT_MULT or 2) / 100) * 100
			local take = math.min(owed, self.bank:balance())
			if take > 0 then
				self.bank:debit(take, "fortune " .. def.id .. " caught", nil)
			end
			self.heat:add(W.HEAT_CAUGHT or "BRIBE")
			detail = ("%s  -$%d"):format(def.caughtBlurb or def.blurb, take)
			def = setmetatable({ headline = def.caughtHeadline or def.headline },
				{ __index = def })
		else
			local amt = math.floor(quota * (def.amount or 0) / 100) * 100
			if amt > 0 then
				self.bank:credit(amt, "fortune " .. def.id, nil)
			end
			self.heat:add(W.HEAT_OK or "OFFSHORE")
			detail = ("%s  +$%d"):format(def.blurb, amt)
		end

	elseif kind == "drain" then
		--[[
			A charge PER SECOND for `duration`, not a one-off.

			The joke in THE MONEY GUN is the meter running while four people
			decide whose job it is to get up, and a single lump sum has no
			meter. `stopDrain` lets whoever solves it end it early — that is
			the entire interaction.
		]]
		local perSec = math.floor(self:_quota() * (def.amount or 0) / 100) * 100
		local left = def.duration or 10
		self.drainToken = (self.drainToken or 0) + 1
		local token = self.drainToken
		task.spawn(function()
			while left > 0 and self.drainToken == token and self.trading do
				task.wait(1)
				if self.drainToken ~= token or not self.trading then break end
				local take = math.min(perSec, self.bank:balance())
				if take > 0 then
					self.bank:debit(take, "fortune " .. def.id, nil)
				end
				left -= 1
			end
		end)

	elseif kind == "fees" then
		local prev = mods.feeMult
		mods.feeMult = def.amount or 0
		self:_timed(def, function() mods.feeMult = prev end)

	elseif kind == "leverage" then
		mods.maxLeverage = def.amount or 10
		self:_timed(def, function() mods.maxLeverage = nil end)

	elseif kind == "winBonus" then
		mods.winBonus = def.amount or 0.1
		self:_timed(def, function() mods.winBonus = 0 end)

	elseif kind == "parachute" then
		mods.refundNextLiq = true

	elseif kind == "heat" then
		self.heat:add(def.amount, nil)

	elseif kind == "heatDown" then
		self.heat:reduce(def.amount or 10, "fortune " .. def.id, nil)

	elseif kind == "lock" then
		if typeof(def.amount) == "string" then
			self.heat:add(def.amount, nil)
		end
		self.lockUntil = self.clock + (def.duration or 10)
		self.lockText = def.headline
		self:_timed(def, function() end)

	elseif kind == "tip" then
		--[[
			TEXT FROM A (2026-10-02, the month's "Text From A" format: shady
			anonymous texts signed -A). An unknown number names a ticker and a
			direction. TIP.DELAY seconds later it moves TIP.MOVE one way or the
			other. Two-sided, and the bull is luck (the owner's rule for
			two-sided events): A is right at RIGHT_CHANCE, or BULL_RIGHT_CHANCE
			once somebody has rubbed the bull today. Rolled NOW, so the test and
			the debrief can read what A knew; nothing on the wire says it.
		]]
		local T = (Config :: any).TEXT_FROM_A or {}
		local assets = Config.ASSETS
		local a = assets[self.rng:NextInteger(1, #assets)]
		local up = self.rng:NextNumber() < 0.5
		local p = if self:isLucky() then (T.BULL_RIGHT_CHANCE or 0.75) else (T.RIGHT_CHANCE or 0.5)
		local right = self.rng:NextNumber() < p
		local tip = { asset = a.id, up = up, right = right, chance = p, token = self.dayToken, landed = false }
		self.lastTip = tip
		def = setmetatable({
			headline = ('"%s IS GOING %s. -A"'):format(a.id, if up then "UP" else "DOWN"),
			-- playtest 2026-10-03 (W2): the ticker and direction travel with the
			-- packet so the client can put A's text on the phone. What A KNOWS
			-- (right/wrong) never does.
			tipInfo = { asset = a.id, up = up },
		}, { __index = def })
		detail = def.blurb
		task.delay(T.DELAY or 9, function()
			if self.dayToken ~= tip.token or not self.trading or self.lastTip ~= tip then return end
			local dir = if up == right then 1 else -1
			if self.shockHandler then
				-- W2 (playtest 2026-10-03): A's move is MOVE on whichever ticker A
				-- names. Market:shock multiplies by newsSensitivity, so a calm
				-- ticker (NRML, 0.25) only moved 1.5% and the owner could not tell
				-- it had happened; the sensitivity is divided back out here.
				local ok, err = pcall(self.shockHandler, a.id, dir * (T.MOVE or 0.06) / math.max((a :: any).newsSensitivity or 1, 0.05))
				if not ok then warn("[Fortune] tip shock: " .. tostring(err)) end
			end
			tip.landed = true
			tip.moved = dir
			self:_announce({
				phase = "end", id = "FORTUNE_" .. def.id, label = def.label,
				text = if right then ("A WAS RIGHT ABOUT %s"):format(a.id)
					else ("A WAS WRONG ABOUT %s"):format(a.id),
				blurb = if right then "A has not been in touch since." else "A has changed their number.",
				tint = if right then "up" else "down",
				-- W2: the move as it was booked, for the phone's follow-up text
				tip = { asset = a.id, up = up, right = right, dir = dir,
					pct = dir * (T.MOVE or 0.06) },
			})
		end)

	elseif kind == "fatFinger" then
		-- the firm's largest open position loses `amount` of its size at a
		-- bad price: implemented as closing it and reopening the remainder
		-- would churn fees, so instead the loss is booked directly
		local worst, size = nil, 0
		for _, p in pairs(self.trade.open) do
			local n = p.margin * p.leverage
			if n > size then worst, size = p, n end
		end
		if worst then
			local cut = math.floor(worst.margin * (def.amount or 0.5))
			worst.margin -= cut
			worst.units = (worst.margin * worst.leverage) / worst.entry
			-- the cut portion is closed at a price 2% worse than mid
			local refund = math.max(math.floor(cut * (1 - 0.02 * worst.leverage)), 0)
			if refund > 0 then
				self.bank:credit(refund, "fat finger " .. worst.assetId, worst.openedBy)
			end
			detail = ("%s  (%s x%d, -$%d)"):format(def.blurb, worst.assetId, worst.leverage, cut - refund)
		end
	end

	self:_announce({
		phase = "land",
		id = "FORTUNE_" .. def.id,
		label = def.label,
		text = def.headline,
		blurb = detail,
		-- a row may name its own tint (TEXT FROM A is neither: "warn")
		tint = def.tint or (def.good and "up" or "down"),
		good = def.good,
		-- which News surface this takes off the floor, if any; SetPieces keys
		-- the cone and the sign on it
		shuts = def.shuts,
		-- the row's service draws its own (named) banner; see _announce
		quiet = if def.quiet then true else nil,
		-- TEXT FROM A (W2): the named ticker, for the phone
		tip = (def :: any).tipInfo,
	})

	--[[
		THE BATHROOM's two follow-ups, both driven by fields on the row so any
		later event can reuse them.

		`shuts` takes a News surface off the floor for the rest of the day.
		Fortune does not know what News is: it asks through a handler Main
		wires, and News puts every surface back at the next PREP on its own.

		`accuse` is the second beat — a banner, `accuse` seconds later, naming
		somebody. The day token is captured now and checked on the far side of
		the wait, so a beat scheduled before the bell dies at the bell.
	]]
	if typeof(def.shuts) == "string" and self.surfaceHandler then
		local ok, err = pcall(self.surfaceHandler, def.shuts, false)
		if not ok then warn("[Fortune] surface handler errored: " .. tostring(err)) end
	end
	if typeof(def.accuse) == "number" then
		local token = self.dayToken
		--[[
			B24 (2026-10-04, L2): a colour telegraph landing in the same second
			overwrote the accusation (the banner shows the newest). Now the
			accusation is QUEUED: from ACCUSE_LEAD s before it, no new random
			Fortune or colour roll starts (here, and through the EventDirector
			as the "accusation" blocker, which holds every random scene); at
			its time it waits for any telegraph still pending to land and for
			the last banner to have had ACCUSE_CLEAR s on screen (at most
			ACCUSE_WAIT s); after it, the hold stays ACCUSE_CLEAR s more.
		]]
		self:_accuseBlocker()
		task.delay(math.max(def.accuse - ACCUSE_LEAD, 0), function()
			if self.dayToken ~= token or not self.trading then return end
			self.accuseHoldUntil = os.clock() + ACCUSE_LEAD + ACCUSE_WAIT + ACCUSE_CLEAR
		end)
		task.delay(def.accuse, function()
			if self.dayToken ~= token or not self.trading then return end
			local giveUp = os.clock() + ACCUSE_WAIT
			while (self.pending or self.pendingColour or os.clock() - (self.lastBannerAt or -math.huge) < ACCUSE_CLEAR)
				and os.clock() < giveUp do
				task.wait(0.2)
				if self.dayToken ~= token or not self.trading then return end
			end
			self:_accuse(def)
			self.accuseHoldUntil = os.clock() + ACCUSE_CLEAR
		end)
	end
end

-- Somebody in the run, at random. Prefers the roster members who are actually
-- in the server; falls back to anyone in the server, then to the roster by
-- name (a Studio harness started with a made-up roster). Returns a USERNAME.
function Fortune:_suspect(): string?
	local pool = {}
	local roster = self.round and self.round.roster
	if typeof(roster) == "table" then
		for _, name in ipairs(roster) do
			if typeof(name) == "string" and Players:FindFirstChild(name) then
				table.insert(pool, name)
			end
		end
	end
	if #pool == 0 then
		for _, plr in ipairs(Players:GetPlayers()) do
			table.insert(pool, plr.Name)
		end
	end
	if #pool == 0 and typeof(roster) == "table" then
		for _, name in ipairs(roster) do
			if typeof(name) == "string" then table.insert(pool, name) end
		end
	end
	if #pool == 0 then return nil end
	return pool[self.rng:NextInteger(1, #pool)]
end

-- The second beat. No evidence. No appeal.
-- B24: the director holds every random scene while an accusation is queued
-- or on screen (registered once; a director-less server just skips it)
function Fortune:_accuseBlocker()
	if self._accuseBlockerOn then return end
	local d = director()
	if not d or not d.addBlocker then return end
	self._accuseBlockerOn = true
	d:addBlocker("accusation", function()
		local u = self.accuseHoldUntil or 0
		return if os.clock() < u then u else nil
	end, ACCUSE_LEAD + ACCUSE_WAIT + ACCUSE_CLEAR + 2)
end

function Fortune:_accuse(def)
	local who = self:_suspect()
	if not who then return end
	self.accused = who
	self:_announce({
		phase = "land",
		id = "FORTUNE_" .. def.id .. "_ACCUSED",
		label = def.label,
		-- `who` is identity and travels as the username; the banner renders
		-- the display name. See shared/Names.
		who = who,
		text = ("IT WAS %s."):format(Names.upperForUser(who)),
		blurb = "The matter is closed.",
		tint = "down",
		good = false,
		-- the bare id is `<id>_ACCUSED`, which has no tier of its own
		tier = Config.eventTierOf(def.id) or 0,
	})
end

-- ── trading lock (checked by Main's orderBlocked) ───────────────────────

--[[
	Let something else answer "was the courier caught?".

	Main wires this to SetPieces, which is the only service that knows whether
	the SEC agent is on the floor. One-way: Fortune asks, SetPieces answers, and
	no scene state is stored here.
]]
-- TEXT FROM A moves a price through this (Main wires market:shock).
function Fortune:setShockHandler(fn: (string, number) -> ())
	self.shockHandler = fn
end

-- 2026-10-15: fn(row) -> false keeps a row out of the random pools (never
-- out of trigger(id): the dev panel and the tests can always fire it).
function Fortune:setApplicable(id: string, fn: (any) -> boolean)
	self.applicableHooks = self.applicableHooks or {}
	self.applicableHooks[id] = fn
end

function Fortune:setCaughtHook(fn: () -> boolean)
	self.caughtHook = fn
end

--[[
	Let something else take a News surface off the floor.

	Main wires this to News:setSurfaceEnabled. fn(surface, enabled). Fortune
	only ever closes; News reopens everything at the next PREP by itself, so
	"for the rest of the day" is News' rule, not a timer here.
]]
function Fortune:setSurfaceHandler(fn: (string, boolean) -> ())
	self.surfaceHandler = fn
end

-- End a `drain` early. Whoever picked the money gun up calls this.
function Fortune:stopDrain()
	self.drainToken = (self.drainToken or 0) + 1
end

function Fortune:isTradingLocked(): boolean
	return self.clock < self.lockUntil
end

function Fortune:lockMessage(): string
	return self.lockText ~= "" and self.lockText or "FLOOR FROZEN"
end

return Fortune
