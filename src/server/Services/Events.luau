--!strict
--[[
	Events — the seven ways the market stops playing fair.

	WIRED BY MAIN AS:
	    local Events = require(Services.Events)
	    local events = Events.new(trade)          -- Trade, for "held" scope and
	                                              -- for squeezing shorts out

	    -- Events does not own Market.luau, so price impulses leave through a
	    -- handler. Market:shock() applies the asset's newsSensitivity, which is
	    -- intentional here too: BNN lurching harder than GOLD in a flash crash
	    -- is character, not a bug.
	    events:setShockHandler(function(assetId, fraction)
	        market:shock(assetId, fraction)
	    end)

	    round:addPhaseListener(function(phase, payload) events:onPhase(phase, payload) end)

	    -- inside the Heartbeat loop, after round:tick(dt):
	    events:tick(dt)

	    -- EXCHANGE_OUTAGE only means anything if Main enforces it. Before
	    -- accepting ANY order (open, close, closeAll):
	    if events:isTradingLocked() then
	        TradeResult:FireClient(plr, { kind = "error", message = events:lockMessage() })
	        return
	    end

	    -- Shop routes its manipulation items through the same pipeline:
	    shop:setManipulator(function(assetId, fraction, duration, recover, label)
	        events:manipulate(assetId, fraction, duration, recover, label)
	    end)

	WHY THIS MODULE EXISTS

	A random walk is fair and therefore boring: nothing ever happens TO you, it
	only happens. Events are the moments the game reaches out and does something
	to the whole room at once, and in a shared-bank co-op that "at once" is the
	entire point (DESIGN.md Q-A).

	The single most important thing in this file is the TELEGRAPH. Every event
	fires a warning Config.EVENT_TELEGRAPH_TIME (3.5s) before it lands. Those
	three and a half seconds are when four people shout at each other about
	whether to close. Land the event without them and you have a number that
	changed; land it with them and you have a story. Nothing in here may
	shortcut the telegraph, not even the Shop's own manipulation items.

	WHAT THE TELEGRAPH SAYS, AND WHY THAT CHANGED

	It used to say "A VERY LARGE ORDER IS SITTING ON THE BOOK" and stop there.
	The payload carried no assets — only _land did — so the player was told
	something was coming and given no way to act on it, and by the time the
	ticker arrived the spike had already happened. A warning you cannot trade on
	is decoration, and the owner said so out loud: "what does it mean when it
	says that someone placed a large order? Like, does that have anything to do
	with the game?"

	So the scope is now resolved BEFORE the telegraph, the resolved assets ride
	in the telegraph payload, and the copy names the ticker in the sentence
	itself — "UNUSUAL SIZE HITTING THE OIL BOOK". The 3.5s is a real chance to
	get in front of it.

	The tension is kept by what is still withheld. The telegraph says WHAT and
	roughly WHERE. It never says how big, and it never says exactly when: no
	magnitude, no duration, no countdown to the tick. Knowing OIL is about to
	move is an edge; knowing it moves 8.5% in 3.5 seconds is a free trade.

	One consequence worth naming: for "held" scope the resolve happens at
	telegraph time, so RUG_PULL now warns the party about the exact asset they
	are concentrated in. That is the intended reading — the event exists to
	punish concentration, and being able to bail out of it in 3.5 seconds is the
	skill the punishment is measuring.

	Other decisions worth explaining:

	  * SCHEDULED UP FRONT, NOT ROLLED PER TICK. At the opening bell the day
	    decides how many events it gets and when. Rolling every frame produces
	    clusters and empty days; scheduling lets us honour EVENT_MIN_SPACING and
	    keep the last stretch of the day clean so an event cannot land with no
	    time left to react to it.

	  * SHUFFLE-BAG PER DAY. An event cannot repeat inside one day. Two flash
	    crashes in five minutes reads as a broken script rather than a bad market.

	  * IMPULSES, NOT PRICE WRITES. Events never set a price. They push the same
	    shock channel the news uses, which keeps the market model the only thing
	    that decides what a price is (server authority, and one writer).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

-- Price impulses leave as a plain fractional move (0.03 = "about +3%").
-- MarketModel owns the decay arithmetic and the anchor shift; this file
-- deliberately knows nothing about either.

-- TODO(config): Config.EVENT_RECOVER_SECONDS — how long the partial retrace of
-- a "ramp" event takes once the ramp itself has finished.
local RECOVER_SECONDS = 6

-- TODO(config): Config.EVENT_DRIFT_FLOOR — minimum per-second drift magnitude a
-- "drift" event works with. OIL's configured drift is exactly 0 and GOLD's is
-- almost 0, so flipping the sign of the real number would leave a FED RATE
-- SHOCK doing visibly nothing to two of five assets.
local DRIFT_FLOOR = 0.00015

-- TODO(config): Config.EVENT_WINDOW — the part of the trading day events may
-- land in. Nothing in the first 20s (the room is still sitting down) and
-- nothing in the last 40s (no time left to react is not drama, it is a tax).
local WINDOW_START = 20
local WINDOW_END_MARGIN = 40

-- ─────────────────────────────────────────────────────────────────────
-- EVENT COPY — three beats per event: telegraph, land, end.
--
-- TODO(config): Config.EVENT_COPY — this whole block belongs in Config next to
-- Config.EVENTS. It cannot live there yet for two reasons. First, this lane
-- does not own Config.luau. Second, and more importantly, Config's strings are
-- static and a telegraph has to be BUILT at runtime from the assets the scope
-- resolved to — "one" and "held" do not know their ticker until 3.5s before the
-- event. So each entry is a pair, not a string:
--
--   broad   used when the event covers the whole board
--   narrow  a format string; %s is the resolved ticker list
--
-- Config.EVENTS.telegraph / .headline / .blurb are the fallbacks and still
-- apply to any event id missing from this table (Shop's MANIPULATION writes
-- its own, and it names its asset already).
--
-- Rules for anything added here:
--   * The telegraph names WHAT and roughly WHERE. Never a magnitude, never a
--     duration, never a countdown.
--   * Each event has to read as a small story across the three beats. The end
--     copy is not a formality; without it the banner just vanishes and the
--     player never learns that the thing which mugged them is finished.
--   * Deadpan (docs/DESIGN_SYSTEM.md 8). The situation is absurd; the wire
--     reports it flatly.
-- ─────────────────────────────────────────────────────────────────────
local EVENT_COPY = {
	FLASH_CRASH = {
		telegraph = {
			broad = "SELL ORDERS STACKING UP ON EVERY BOOK ON THE FLOOR",
			narrow = "SELL ORDERS STACKING UP ON %s",
		},
		land = {
			broad = "FLASH CRASH — EVERYTHING IS FALLING",
			narrow = "FLASH CRASH — %s IS FALLING",
		},
		blurb = "Everything dumps, then claws back about half.",
		ending = {
			broad = "THE SELLING HAS STOPPED. NOBODY WILL SAY WHY IT STARTED.",
			narrow = "%s: THE SELLING HAS STOPPED. NOBODY WILL SAY WHY.",
		},
	},

	SHORT_SQUEEZE = {
		telegraph = {
			broad = "BORROW RATES SPIKING. SHORTS ARE BEING CALLED IN",
			narrow = "BORROW RATES ON %s SPIKING. SHORTS ARE BEING CALLED IN",
		},
		land = {
			broad = "SHORT SQUEEZE — THE BOARD IS GOING VERTICAL",
			narrow = "SHORT SQUEEZE — %s IS GOING VERTICAL",
		},
		blurb = "Anyone short is about to find out.",
		ending = {
			broad = "BORROW RATES NORMALISING. THE SQUEEZE IS DONE.",
			narrow = "%s BORROW RATES NORMALISING. THE SQUEEZE IS DONE.",
		},
	},

	FED_SHOCK = {
		telegraph = {
			-- The one event where the direction genuinely is not knowable in
			-- advance: the trend INVERTS, so which way depends on the day you
			-- are already having. Naming the breadth is the actionable part —
			-- whatever you are holding, you are holding it backwards in a
			-- moment. GOLD is called out because its beta is negative and the
			-- hedge is the trade.
			broad = "UNSCHEDULED CENTRAL BANK STATEMENT. EVERY BOOK WILL TURN",
			narrow = "UNSCHEDULED CENTRAL BANK STATEMENT. %s WILL TURN",
		},
		land = {
			broad = "RATE SHOCK — THE TREND JUST INVERTED ON EVERY ASSET",
			narrow = "RATE SHOCK — THE TREND JUST INVERTED ON %s",
		},
		blurb = "Whatever was working is now working against you.",
		ending = {
			broad = "THE STATEMENT IS OVER. THE NEW TREND HOLDS UNTIL THE BELL.",
			narrow = "THE STATEMENT IS OVER. %s HOLDS THIS TREND UNTIL THE BELL.",
		},
	},

	WHALE_BUY = {
		telegraph = {
			broad = "UNUSUAL SIZE HITTING EVERY BOOK ON THE FLOOR",
			narrow = "UNUSUAL SIZE HITTING THE %s BOOK",
		},
		land = {
			broad = "WHALE BUY — SOMEONE HAS MORE MONEY THAN YOU",
			narrow = "WHALE BUY — SOMEONE JUST TOOK EVERY %s OFFER",
		},
		blurb = "One order, filled at any price it had to pay.",
		ending = {
			broad = "THE ORDER IS FILLED. THE BOOK IS THIN WHERE IT WAS.",
			narrow = "%s: THE ORDER IS FILLED. THE BOOK IS THIN WHERE IT WAS.",
		},
	},

	EXCHANGE_OUTAGE = {
		-- This is the one that MUST be unmistakable at all three beats. Trading
		-- is genuinely locked and a player who does not understand why will
		-- think the game broke. So the telegraph says the exact thing to do
		-- about it — close now — the land says plainly that orders are being
		-- refused, and the end says it is over in the same words.
		telegraph = {
			broad = "EXCHANGE CONNECTIVITY FAILING. CLOSE NOW OR RIDE IT OUT",
			narrow = "EXCHANGE CONNECTIVITY FAILING ON %s. CLOSE NOW OR RIDE IT OUT",
		},
		land = {
			broad = "OUTAGE — ORDERS ARE NOT BEING ACCEPTED. YOU CANNOT CLOSE.",
			narrow = "OUTAGE ON %s — ORDERS ARE NOT BEING ACCEPTED.",
		},
		blurb = "The game is not broken. The exchange is. Your positions ride it out without you.",
		ending = {
			broad = "EXCHANGE BACK ONLINE. ORDERS ARE BEING ACCEPTED AGAIN.",
			narrow = "%s BACK ONLINE. ORDERS ARE BEING ACCEPTED AGAIN.",
		},
	},

	RUG_PULL = {
		telegraph = {
			broad = "INSIDERS ARE MOVING SIZE ONTO EVERY EXCHANGE AT ONCE",
			narrow = "INSIDERS ARE MOVING %s ONTO AN EXCHANGE",
		},
		land = {
			broad = "RUG PULL — THE FLOOR JUST LEFT",
			narrow = "RUG PULL — THE FLOOR JUST LEFT UNDER %s",
		},
		blurb = "An asset you actually hold craters. Concentration punished.",
		ending = {
			broad = "THE SELLING HAS STOPPED. THERE IS LESS LEFT TO SELL.",
			narrow = "%s: THE SELLING HAS STOPPED. THERE IS LESS LEFT TO SELL.",
		},
	},

	-- Shop's Pump & Dump Kit, Spoofing Bot and Boiler Room Line all arrive here.
	-- They write their own telegraph and headline in :manipulate() because both
	-- are built from the asset the buyer picked, so only the closing beat is
	-- needed — without it a bought move just stops and nobody on the floor ever
	-- finds out it was over.
	MANIPULATION = {
		ending = {
			broad = "THE UNUSUAL FLOW HAS STOPPED. NOBODY HAS OWNED UP.",
			narrow = "%s: THE UNUSUAL FLOW HAS STOPPED. NOBODY HAS OWNED UP.",
		},
	},

	-- EVENTS BATCH (2026-10-02, docs/MEMES_2026_09.md). POLYESTER: the
	-- month's word for anything that looks expensive and is cheap. The rally
	-- looks expensive. It gives back more than it made (recover > 1).
	POLYESTER_RALLY = {
		telegraph = {
			broad = "A MAN WITH A RING LIGHT HAS MENTIONED EVERY BOOK ON THE FLOOR",
			narrow = "A MAN WITH A RING LIGHT HAS MENTIONED %s",
		},
		land = {
			broad = "POLYESTER RALLY — IT LOOKS EXPENSIVE",
			narrow = "POLYESTER RALLY — %s LOOKS EXPENSIVE",
		},
		blurb = "It went up very fast. Check the label.",
		ending = {
			broad = "THE RALLY HAS BEEN WASHED. IT SHRANK.",
			narrow = "%s HAS BEEN WASHED. IT SHRANK.",
		},
	},

	-- Halloween pulled forward a month (September's trend reports), and
	-- this year everybody is going as the same thing.
	COSTUME_SEASON = {
		telegraph = {
			broad = "THE COSTUME SHOPS HAVE OPENED A MONTH EARLY",
			narrow = "THE COSTUME SHOPS HAVE OPENED A MONTH EARLY. %s IS ON THE PHONE",
		},
		land = {
			broad = "EVERYBODY IS GOING AS A BANANA",
			narrow = "EVERYBODY IS GOING AS A BANANA. %s IS SOLD OUT",
		},
		blurb = "It is the second of October. The costumes are already gone.",
		ending = {
			broad = "THE BANANA COSTUMES ARE GONE. THE RALLY WENT WITH THEM.",
			narrow = "%s: THE COSTUMES ARE GONE. SO IS THE QUEUE.",
		},
	},

	BULL_RUN = {
		telegraph = {
			broad = "BIDS STACKING UP ON EVERY BOOK ON THE FLOOR",
			narrow = "BIDS STACKING UP ON %s",
		},
		land = {
			broad = "BULL RUN — EVERYTHING IS GOING UP",
			narrow = "BULL RUN — %s IS GOING UP",
		},
		blurb = "The rare gift. Do not waste it.",
		ending = {
			broad = "THE BIDS ARE GONE. WHAT YOU HAVE, YOU HAVE.",
			narrow = "%s: THE BIDS ARE GONE. WHAT YOU HAVE, YOU HAVE.",
		},
	},
}

-- TODO(config): Config.EVENT_END_COPY — deadpan closing lines per kind. Only
-- reached by an event id absent from EVENT_COPY above; Shop's MANIPULATION is
-- the live case.
local END_COPY = {
	lock  = "TRADING RESTORED. ORDERS ARE BEING ACCEPTED AGAIN.",
	ramp  = "%s — OVER",
	shock = "%s — OVER",
	drift = "%s — THE TREND HOLDS UNTIL THE BELL",
}

-- TODO(config): Config.EVENT_BOARD_PHRASE — what a whole-board event is called
-- in copy. Used when an event's targets cover every asset, which is the case
-- the `broad` strings above exist for.
local BOARD_PHRASE = "EVERY BOOK ON THE FLOOR"

local Events = {}
Events.__index = Events

--[[
	OCT4 P2: the EventDirector (Services/EventDirector) gates the day's
	SCHEDULED events (`natural = true` rows from _scheduleDay) at their
	telegraph: refused, the row is pushed back RETRY seconds and asks again,
	until it would land past the window or has waited MAX_DEFER, then it is
	dropped. fireNow (tests, the dev panel) and manipulate (bought) are never
	refused; a manipulation is recorded so the next random event spaces after
	it. With no director module, everything is granted, as before.
]]
local function director(): any?
	local ok, d = pcall(function()
		local m = script.Parent:FindFirstChild("EventDirector")
		return if m then (require(m) :: any).get() else nil
	end)
	return if ok then d else nil
end

function Events.new(trade)
	local self = setmetatable({}, Events)
	self.trade = trade
	self.rng = (function() local ok, r = pcall(function() return (require(script.Parent:FindFirstChild("EventDirector") :: any) :: any).seeded("Events") end) return if ok and r then r else Random.new() end)() -- 2026-10-05: seeded per service, never constant
	self.eventRemote = Remotes.get("MarketEvent")

	self._shockHandler = nil :: ((string, number) -> ())?
	self._trading = false
	self._elapsed = 0                 -- seconds into the trading day
	self._day = 0
	self._difficulty = Config.DIFFICULTIES[2]

	self._scheduled = {} :: { any }   -- events waiting to telegraph / land
	self._active = {} :: { any }      -- events currently doing something
	self._firedToday = {} :: { [string]: boolean }
	self._locks = 0                   -- nested lock count; 0 means open

	return self
end

function Events:setShockHandler(fn: (string, number) -> ())
	self._shockHandler = fn
end

-- ── price plumbing ─────────────────────────────────────────────────

function Events:_shock(assetId: string, fraction: number)
	if not self._shockHandler then return end
	if fraction == 0 then return end
	self._shockHandler(assetId, fraction)
end

function Events:_assetExists(assetId: string): boolean
	for _, a in ipairs(Config.ASSETS) do
		if a.id == assetId then return true end
	end
	return false
end

function Events:_allAssetIds(): { string }
	local out = {}
	for _, a in ipairs(Config.ASSETS) do table.insert(out, a.id) end
	return out
end

function Events:_randomAssetId(): string
	local all = self:_allAssetIds()
	return all[self.rng:NextInteger(1, #all)]
end

-- Assets the party actually has money in. RUG_PULL exists to punish exactly the
-- "he put the whole bank into one stock" behaviour the pitch is built on, so it
-- has to find the stock rather than pick one and hope.
function Events:_heldAssetIds(): { string }
	local seen = {}
	local out = {}
	if self.trade and typeof(self.trade.open) == "table" then
		for _, p in pairs(self.trade.open) do
			if typeof(p) == "table" and typeof(p.assetId) == "string" and not seen[p.assetId] then
				seen[p.assetId] = true
				table.insert(out, p.assetId)
			end
		end
	end
	return out
end

function Events:_resolveScope(scope: any): { string }
	if scope == "all" then
		return self:_allAssetIds()
	elseif scope == "one" then
		return { self:_randomAssetId() }
	elseif scope == "held" then
		local held = self:_heldAssetIds()
		if #held == 0 then
			-- flat party: fall back to "one" so the event still happens
			return { self:_randomAssetId() }
		end
		return { held[self.rng:NextInteger(1, #held)] }
	elseif typeof(scope) == "string" and self:_assetExists(scope) then
		return { scope }
	end
	return self:_allAssetIds()
end

-- ── scheduling ─────────────────────────────────────────────────────

--[[
	THE DAY RAMP. An event may only fire if its severity is inside what today
	allows — see Config.EVENT_TIERS and Config.maxEventTier.

	This sits alongside `minDay` rather than replacing it. They answer
	different questions: `minDay` is "this event makes no sense before the
	run has some shape to it", the tier is "this event is allowed to hurt
	this much yet". An event can be held back by either.

	Tier 0 events — the ones that are not harmful — are never gated, so day
	one still has WHALE_BUY and BULL_RUN in it. A day one with nothing in it
	at all is not a gentle day, it is a dead one.
]]
function Events:_eligible(): { any }
	local maxTier = Config.maxEventTier(self._day, self._difficulty and self._difficulty.id)
	local out = {}
	for _, def in ipairs(Config.EVENTS) do
		local tier = Config.eventTierOf(def.id) or 0
		if self._day >= (def.minDay or 1)
			and tier <= maxTier
			and not self._firedToday[def.id] then
			table.insert(out, def)
		end
	end
	return out
end

function Events:_pickWeighted(pool: { any }): any?
	if #pool == 0 then return nil end
	-- 2026-10-05: the director's variety picker (shuffle bag over the
	-- weights; never twice a day; rarely two days running)
	local d = director()
	if d and d.pick then return d:pick("MARKET", pool) end
	local total = 0
	for _, def in ipairs(pool) do total += (def.weight or 1) end
	local r = self.rng:NextNumber() * total
	local acc = 0
	for _, def in ipairs(pool) do
		acc += (def.weight or 1)
		if r <= acc then return def end
	end
	return pool[#pool]
end

-- How many events this day gets. EVENT_CHANCE_PER_DAY is the base expectation;
-- difficulty scales it, and on WOLF (0.65 * 1.70 = 1.105) that reads as "one
-- guaranteed, and a 10% chance of a second" rather than a probability that
-- silently saturates at 1.
function Events:_rollCount(): number
	local expected = Config.EVENT_CHANCE_PER_DAY * (self._difficulty.eventChanceMult or 1)
	local guaranteed = math.floor(expected)
	local remainder = expected - guaranteed
	local n = guaranteed
	if self.rng:NextNumber() < remainder then n += 1 end
	return n
end

function Events:_scheduleDay()
	table.clear(self._scheduled)
	table.clear(self._firedToday)

	local dayLength = Config.PHASE_DURATION.TRADING
	local first = WINDOW_START + Config.EVENT_TELEGRAPH_TIME
	local last = dayLength - WINDOW_END_MARGIN
	if last <= first then return end

	local count = self:_rollCount()
	local times = {}
	for _ = 1, count do
		table.insert(times, self.rng:NextNumber(first, last))
	end
	table.sort(times)

	-- enforce EVENT_MIN_SPACING by pushing each event later; anything shoved
	-- past the window is dropped rather than crammed into the closing bell
	local previous = -math.huge
	for _, t in ipairs(times) do
		local at = math.max(t, previous + Config.EVENT_MIN_SPACING)
		if at > last then break end

		local def = self:_pickWeighted(self:_eligible())
		if not def then break end
		self._firedToday[def.id] = true
		previous = at

		table.insert(self._scheduled, {
			def = def,
			at = at,
			telegraphed = false,
			natural = true,       -- OCT4 P2: asks the director
			planned = at,
		})
	end
end

-- OCT4 P2: may this scheduled row telegraph now? Refused: pushed back.
-- Returns false when the row was dropped or pushed (the caller skips it).
function Events:_directorGate(s: any, i: number): boolean
	if not s.natural then return true end
	local d = director()
	if not d then return true end
	local def = s.def
	local hold = (tonumber(def.duration) or 8) + RECOVER_SECONDS
	if d:request(def.id, nil, { lead = Config.EVENT_TELEGRAPH_TIME, seconds = hold }) then
		return true
	end
	local DC = (Config :: any).EVENT_DIRECTOR or {}
	local nextAt = self._elapsed + Config.EVENT_TELEGRAPH_TIME + (DC.RETRY or 2)
	local last = Config.PHASE_DURATION.TRADING - WINDOW_END_MARGIN
	if nextAt > last or nextAt - (s.planned or s.at) > (DC.MAX_DEFER or 75) then
		table.remove(self._scheduled, i)
		return false
	end
	s.at = nextAt
	return false
end

-- ── broadcast ──────────────────────────────────────────────────────

--[[
	Every packet is SIGNED before it leaves.

	Three pipelines can put a banner on screen — this one, Fortune and News —
	and until now they were indistinguishable from the player's seat, which is
	most of why "an event fired and I do not know what caused it" was a fair
	complaint. `source` says which system spoke; `tier` says how much it is
	allowed to hurt. Alerts renders both.
]]
function Events:_fire(payload)
	payload.source = "THE MARKET"
	payload.tier = Config.eventTierOf(payload.id) or 0
	self.eventRemote:FireAllClients(payload)
end

-- How a list of tickers reads in a sentence. A whole-board event is named as
-- the board rather than as ten comma-separated tickers, which is both shorter
-- and the thing a player actually needs to hear.
function Events:_targetPhrase(targets: { string }?): (string, boolean)
	if not targets or #targets == 0 then
		return BOARD_PHRASE, true
	end
	if #targets >= #Config.ASSETS then
		return BOARD_PHRASE, true
	end
	if #targets == 1 then
		return targets[1], false
	end
	local list = table.clone(targets)
	table.sort(list)
	local head = table.concat(list, ", ", 1, #list - 1)
	return head .. " AND " .. list[#list], false
end

-- Pick the copy for one beat. `slot` is "telegraph" | "land" | "ending".
-- Falls back to the static Config string for any event id this file has no
-- entry for — Shop's MANIPULATION, which supplies its own and already names
-- its asset.
function Events:_copy(def, slot: string, targets: { string }?, fallback: string?): string
	local entry = EVENT_COPY[def.id]
	local pair = entry and entry[slot]
	if not pair then
		return fallback or def.label or "MARKET EVENT"
	end
	local phrase, isBoard = self:_targetPhrase(targets)
	if isBoard then
		return pair.broad
	end
	return (pair.narrow:format(phrase))
end

-- The telegraph. `assets` is the whole point of this function: the player is
-- told WHICH book is about to move while there is still time to do something
-- about it. Magnitude and duration are deliberately absent — see the header.
function Events:_telegraph(def, targets)
	self:_fire({
		phase = "telegraph",
		id = def.id,
		label = def.label,
		text = self:_copy(def, "telegraph", targets, def.telegraph),
		tint = def.tint,
		kind = def.kind,
		assets = targets,
		inSeconds = Config.EVENT_TELEGRAPH_TIME,
		hold = Config.EVENT_BANNER_HOLD,
	})
end

function Events:_land(def, targets)
	local entry = EVENT_COPY[def.id]
	self:_fire({
		phase = "land",
		id = def.id,
		label = def.label,
		text = self:_copy(def, "land", targets, def.headline),
		blurb = (entry and entry.blurb) or def.blurb,
		tint = def.tint,
		kind = def.kind,
		assets = targets,
		duration = def.duration or 0,
		hold = Config.EVENT_BANNER_HOLD,
	})
end

function Events:_end(def, targets)
	local text = self:_copy(def, "ending", targets, nil)
	if not EVENT_COPY[def.id] then
		local template = END_COPY[def.kind] or "%s — OVER"
		text = if template:find("%%s") then template:format(def.label) else template
	end
	self:_fire({
		phase = "end",
		id = def.id,
		label = def.label,
		text = text,
		tint = def.tint,
		assets = targets,
	})
end

-- ── activation ─────────────────────────────────────────────────────

-- `targets` is passed in by the caller because the scope was already resolved
-- at telegraph time — the warning and the hit MUST name the same assets or the
-- telegraph is a lie. Only re-resolve if nothing was handed over.
function Events:_activate(def, targets)
	targets = targets or self:_resolveScope(def.scope)
	self:_land(def, targets)

	if def.kind == "shock" then
		for _, assetId in ipairs(targets) do
			self:_shock(assetId, def.magnitude or 0)
		end
		table.insert(self._active, {
			def = def, kind = "hold", targets = targets,
			elapsed = 0, duration = Config.EVENT_BANNER_HOLD,
		})

	elseif def.kind == "ramp" then
		table.insert(self._active, {
			def = def, kind = "ramp", targets = targets,
			elapsed = 0, duration = math.max(def.duration or 1, 0.1),
			magnitude = def.magnitude or 0,
			applied = 0,
			recover = def.recover or 0,
			stage = "ramp",
		})
		-- SHORT_SQUEEZE: the squeeze IS the liquidation. Check immediately so
		-- anyone short finds out at the same moment as everybody else.
		if def.squeezeShorts then
			self:_squeeze()
		end

	elseif def.kind == "lock" then
		self._locks += 1
		table.insert(self._active, {
			def = def, kind = "lock", targets = targets,
			elapsed = 0, duration = math.max(def.duration or 1, 0.1),
		})

	elseif def.kind == "drift" then
		-- Per-asset drift delta, applied every tick for the rest of the day.
		-- MarketModel has no drift setter and Events may not add one, so the
		-- trend change is delivered through the same impulse channel.
		local deltas = {}
		for _, assetId in ipairs(targets) do
			for _, a in ipairs(Config.ASSETS) do
				if a.id == assetId then
					local base = (a.drift or 0) * Config.MARKET_TICK_RATE
					local signed = if base >= 0
						then math.max(base, DRIFT_FLOOR)
						else math.min(base, -DRIFT_FLOOR)
					local target = (if def.driftFlip then -signed else signed) * (def.driftBoost or 1)
					deltas[assetId] = target - base
					break
				end
			end
		end
		table.insert(self._active, {
			def = def, kind = "drift", targets = targets,
			deltas = deltas, elapsed = 0, duration = math.huge,
		})
	end
end

function Events:_squeeze()
	if self.trade and typeof(self.trade.checkLiquidations) == "function" then
		self.trade:checkLiquidations()
	end
end

-- ── per-frame ──────────────────────────────────────────────────────

function Events:_stepActive(a, dt: number)
	a.elapsed += dt

	if a.kind == "ramp" then
		if a.stage == "ramp" then
			local progress = math.clamp(a.elapsed / a.duration, 0, 1)
			local want = a.magnitude * progress
			local delta = want - a.applied
			if delta ~= 0 then
				for _, assetId in ipairs(a.targets) do
					self:_shock(assetId, delta)
				end
				a.applied = want
			end
			if a.def.squeezeShorts then self:_squeeze() end
			if progress >= 1 then
				if a.recover > 0 then
					a.stage = "recover"
					a.elapsed = 0
					a.duration = RECOVER_SECONDS
					a.magnitude = -a.magnitude * a.recover
					a.applied = 0
				else
					return true
				end
			end
		else
			local progress = math.clamp(a.elapsed / a.duration, 0, 1)
			local want = a.magnitude * progress
			local delta = want - a.applied
			if delta ~= 0 then
				for _, assetId in ipairs(a.targets) do
					self:_shock(assetId, delta)
				end
				a.applied = want
			end
			if progress >= 1 then return true end
		end

	elseif a.kind == "drift" then
		for assetId, perSecond in pairs(a.deltas) do
			self:_shock(assetId, perSecond * dt)
		end
		-- runs until the bell; cleared in onPhase

	elseif a.kind == "lock" then
		if a.elapsed >= a.duration then
			self._locks = math.max(self._locks - 1, 0)
			return true
		end

	elseif a.kind == "hold" then
		if a.elapsed >= a.duration then return true end
	end

	return false
end

function Events:tick(dt: number)
	if not self._trading then return end
	self._elapsed += dt

	-- telegraph, then land
	local i = 1
	while i <= #self._scheduled do
		local s = self._scheduled[i]
		if not s.telegraphed and self._elapsed >= s.at - Config.EVENT_TELEGRAPH_TIME
			and not self:_directorGate(s, i) then
			-- OCT4 P2: refused by the director (pushed back, or dropped)
			if self._scheduled[i] == s then i += 1 end
			continue
		end
		if not s.telegraphed and self._elapsed >= s.at - Config.EVENT_TELEGRAPH_TIME then
			s.telegraphed = true
			-- Resolve the scope HERE, not at landing. "one" and "held" pick an
			-- asset, and that asset has to be in the warning or the warning is
			-- not actionable. The same list is handed to _activate below.
			s.targets = self:_resolveScope(s.def.scope)
			self:_telegraph(s.def, s.targets)
		end
		if self._elapsed >= s.at then
			table.remove(self._scheduled, i)
			self:_activate(s.def, s.targets)
		else
			i += 1
		end
	end

	-- advance anything already landed
	local j = 1
	while j <= #self._active do
		local a = self._active[j]
		local finished = self:_stepActive(a, dt)
		if finished then
			table.remove(self._active, j)
			self:_end(a.def, a.targets)
		else
			j += 1
		end
	end
end

-- ── lifecycle ──────────────────────────────────────────────────────

function Events:onPhase(phase: string, payload)
	if payload then
		if typeof(payload.day) == "number" then self._day = payload.day end
		if typeof(payload.difficulty) == "string" then
			for _, d in ipairs(Config.DIFFICULTIES) do
				if d.id == payload.difficulty then self._difficulty = d break end
			end
		end
	end

	if phase == Config.PHASE.TRADING then
		self._trading = true
		self._elapsed = 0
		table.clear(self._active)
		self._locks = 0
		self:_scheduleDay()
	else
		if self._trading then
			-- close out anything still running so the client's banner does not
			-- hang there through SETTLEMENT
			for _, a in ipairs(self._active) do
				self:_end(a.def, a.targets)
			end
		end
		self._trading = false
		table.clear(self._scheduled)
		table.clear(self._active)
		self._locks = 0
	end
end

-- ── queries / external effects ─────────────────────────────────────

-- Main MUST consult this before accepting an order, or EXCHANGE_OUTAGE is a
-- banner that lies.
function Events:isTradingLocked(): boolean
	return self._locks > 0
end

function Events:lockMessage(): string
	return "Exchange outage: orders are not being accepted."
end

-- Queue one Config.EVENTS row now (tests and the dev panel), exactly the way
-- _scheduleDay queues one: Events' own tick telegraphs, lands and ends it.
function Events:fireNow(id: string): boolean
	if not self._trading then return false end
	for _, def in ipairs(Config.EVENTS) do
		if def.id == id then
			table.insert(self._scheduled, {
				def = def,
				at = (self._elapsed or 0) + Config.EVENT_TELEGRAPH_TIME,
				telegraphed = false,
			})
			return true
		end
	end
	return false
end

function Events:activeIds(): { string }
	local out = {}
	for _, a in ipairs(self._active) do table.insert(out, a.def.id) end
	return out
end

-- Shop's manipulation items (Pump & Dump Kit, Spoofing Bot, Boiler Room Line)
-- ride the same rails as a real event: same impulse channel, same party-wide
-- banner. Deliberately NOT silent — "who bought the pump kit?!" is the point
-- (DESIGN.md Q-B), and a manipulated candle that looked organic would teach
-- players to distrust the chart itself.
function Events:manipulate(assetId: string, fraction: number, duration: number, recover: number?, label: string?)
	if not self:_assetExists(assetId) then return false, "unknown asset" end
	if typeof(fraction) ~= "number" or fraction ~= fraction then return false, "bad magnitude" end
	if not self._trading then return false, "market is closed" end

	local def = {
		id = "MANIPULATION",
		label = label or "UNUSUAL ACTIVITY",
		kind = "ramp",
		scope = assetId,
		magnitude = math.clamp(fraction, -0.35, 0.35),
		duration = math.clamp(duration or 10, 1, 60),
		recover = math.clamp(recover or 0, 0, 3),
		telegraph = "ORDER FLOW ON " .. assetId .. " LOOKS WRONG",
		headline = assetId .. " IS MOVING AND NOBODY WILL SAY WHY",
		blurb = "Someone on this floor paid for that.",
		tint = if fraction >= 0 then "up" else "down",
	}

	-- Even a bought move telegraphs, and it names its asset like everything
	-- else does — "ORDER FLOW ON BNN LOOKS WRONG" is what makes the rest of the
	-- floor turn round and ask who paid for it (DESIGN.md Q-B). Resolved once
	-- so the warning and the hit cannot disagree.
	local targets = { assetId }
	-- OCT4 P2: bought, so never refused; recorded so random events space after it
	local d = director()
	if d then d:note("MANIPULATION", def.duration + RECOVER_SECONDS) end
	self:_telegraph(def, targets)
	task.delay(Config.EVENT_TELEGRAPH_TIME, function()
		if self._trading then
			self:_activate(def, targets)
		end
	end)
	return true
end

return Events
