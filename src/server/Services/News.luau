--!strict
--[[
	News — the information layer, and the only reason reading anything matters.

	WIRED BY MAIN AS:
	    local News = require(Services.News)
	    local news = News.new()

	    -- News never touches Market directly (it does not own that file). It hands
	    -- price impulses out through this handler and Main decides where they go.
	    -- Market:shock() already multiplies by the asset's newsSensitivity, which
	    -- is exactly the scaling DESIGN.md 5 asks for — so wire it plainly:
	    news:setShockHandler(function(assetId, fraction)
	        market:shock(assetId, fraction)
	    end)

	    round:addPhaseListener(function(phase, payload) news:onPhase(phase, payload) end)

	    -- inside the Heartbeat loop, after round:tick(dt):
	    news:tick(dt)

	    -- Shop reads the next post for the Insider Tip:
	    shop:setPeekProvider(function() return news:peekNext() end)

	    -- Lane D's toilet newspaper reads live headlines:
	    news:recentHeadlines(Config.INTERACT.NEWSPAPER.HEADLINES_SHOWN)

	    -- THE BATHROOM shuts the toilet newspaper for the rest of the day:
	    fortune:setSurfaceHandler(function(name, on) news:setSurfaceEnabled(name, on) end)
	    news:onSurfaceChanged(function(name, on) ... end) -- props follow this

	WHY THIS MODULE EXISTS

	The market is a random walk. On its own it is weather: you can watch it, you
	cannot read it. News is the thing that makes watching into reading, and it
	only works because of two deliberate frictions.

	  * THE LEAD TIME. A signal post fires NOW and the price reacts
	    Config.NEWS_LEAD_TIME (4s) LATER. Those four seconds are the entire skill
	    ceiling of the game. Collapse that gap and the headline becomes a
	    scoreboard instead of an edge. Everything in here is arranged around
	    protecting it.

	  * THE NOISE. Only Config.NEWS_SIGNAL_RATIO (45%) of posts move anything at
	    all. The rest move NOTHING, ever, and that is load-bearing (DESIGN.md 5):
	    a feed where every post pays is a button that prints money, and a button
	    that prints money is not a skill. The noise is what gives the signal a
	    price.

	Two smaller decisions worth explaining:

	  * SHUFFLE-BAG, NOT RANDOM-PICK. Headlines are drawn from bags that empty
	    before they refill, and signal/noise is drawn from a bag too. Pure random
	    picking produces runs — three identical headlines in a day reads as a bug,
	    and a stretch of nine straight noise posts makes players stop reading, at
	    which point the whole layer is dead. Bags give the intended ratio locally,
	    not just on average over a run nobody will play that long.

	  * THE PROSE LIVES IN Shared.Headlines, NOT IN CONFIG. Config keeps the
	    dials — the ratio, the lead time, the interval, the source weights. The
	    pools are large (a feed of 43 posts repeats inside two days, and a
	    headline you recognise is a headline you stop reading) and large pools
	    make Config unreadable. Config.NEWS_SIGNAL / Config.NEWS_NOISE are
	    superseded and nothing in this file touches them.

	  * THE CLIENT IS NEVER TOLD WHICH IS WHICH. The `signal` flag exists in the
	    server-side record and is stripped before the remote fires. If it ever
	    leaks the game is over: a client could colour signals gold and the feed
	    becomes free money. This is the one security rule in this file and it is
	    enforced in exactly one place, _clientView().
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Headlines = require(Shared.Headlines)
local ShadyTape = require(Shared.ShadyTape)

-- Price impulses leave as a plain fractional move (0.03 = "about +3%").
-- MarketModel owns the decay arithmetic and the anchor shift; this file
-- deliberately knows nothing about either.

-- TODO(config): Config.NEWS_BAG_SIZE — how many posts one signal/noise bag
-- covers. 20 is small enough that the 45% ratio is felt inside a single day
-- (a day holds roughly 20-30 posts) and large enough not to alternate.
local BAG_SIZE = 20

-- TODO(config): Config.NEWS_HISTORY — how many posts to keep for the toilet
-- newspaper and late joiners.
local HISTORY_KEEP = 24

--[[
	THE THREE SURFACES a post can be read on. Any of them can be taken off the
	floor with setSurfaceEnabled, and all of them come back at the next PREP —
	a closure is "for the rest of the day", never longer.

	  PHONE      the feed on the handheld, plus the toast. NewsPost remote.
	  TV         the lower third. Same NewsPost remote as the phone.
	  NEWSPAPER  the toilet newspaper. Pulled through recentHeadlines.

	A closed surface only stops being READABLE. The post still happens, still
	goes into history and still moves the market after its lead time — the news
	did not stop, you just cannot see it from there. That is the cost.

	PHONE and TV share one remote, so it is only withheld when BOTH are closed;
	nothing closes either of them yet. The newspaper is the one with a user
	(THE BATHROOM), and it is gated server-side, in recentHeadlines, so the
	client needs no new code to read as shut.
]]
local SURFACES = { PHONE = true, TV = true, NEWSPAPER = true }

-- What the toilet newspaper prints while the bathroom is shut. An edition that
-- says it is closed rather than a blank page: blank reads as a bug. One page
-- is HEADLINES_SHOWN lines; the rest fill later pages if the caller asks.
local CLOSED_EDITION = {
	"OUT OF ORDER",
	"THIS EDITION HAS BEEN WITHDRAWN",
	"BACK TOMORROW",
	"A PLUMBER HAS BEEN CALLED",
	"NO FURTHER NEWS WILL BE PRINTED HERE TODAY",
	"THERE IS NO OTHER BATHROOM",
}

local News = {}
News.__index = News

local function shuffle(list: { any }, rng: Random)
	for i = #list, 2, -1 do
		local j = rng:NextInteger(1, i)
		list[i], list[j] = list[j], list[i]
	end
end

function News.new()
	local self = setmetatable({}, News)
	self.rng = Random.new()
	self.postEvent = Remotes.get("NewsPost")

	self._shockHandler = nil :: ((string, number) -> ())?
	self._active = false          -- true only inside TRADING
	self._timer = 0               -- seconds until the next post
	self._tradingLeft = 0         -- our own copy of the phase clock
	self._nextId = 1

	self._pending = {} :: { any } -- signals waiting out their lead time
	self._history = {} :: { any } -- server-side records, WITH the signal flag
	self._next = nil :: any       -- the post that is already decided (peekNext)

	self._bags = {} :: { [string]: { any } }
	self._classBag = {} :: { any }

	self._postListeners = {} :: { (any) -> () }

	self._closed = {} :: { [string]: boolean } -- surfaces off the floor today
	self._surfaceListeners = {} :: { (string, boolean) -> () }

	-- THE FLOOR DESK (OCT3 PLAYTEST W5): the bulletin clock. See _scheduleBulletin.
	self._bulletinTimer = math.huge  -- seconds until the next bulletin
	self._sinceBulletin = math.huge  -- seconds since the last one
	self._bulletinBag = {} :: { string }
	self._elapsed = 0                -- seconds of trading today, for the log
	self.airLog = {} :: { any }      -- { at, kind = "feed"|"bulletin", source } for the tests

	return self
end

-- ── wiring ─────────────────────────────────────────────────────────

-- Main connects this to Market:shock. News deliberately has no reference to
-- the market: it produces information, not prices.
--[[
	Watch every post as it goes out. fn(record) where record is the SERVER
	record: text, display, handle, source, signal, effects, timestamp. Called
	after the clients have theirs, inside a pcall.
]]
function News:onPost(fn: (any) -> ())
	table.insert(self._postListeners, fn)
end

function News:setShockHandler(fn: (string, number) -> ())
	self._shockHandler = fn
end

-- ── surfaces ───────────────────────────────────────────────────────

--[[
	Take a surface off the floor (false) or put it back (true). Unknown names
	warn and do nothing. Listeners hear only real changes, inside a pcall —
	SetPieces uses that to put the cone and the sign on the bathroom door.
]]
function News:setSurfaceEnabled(name: string, enabled: boolean)
	if not SURFACES[name] then
		warn("[News] no surface called " .. tostring(name))
		return
	end
	local closed = not enabled
	if (self._closed[name] == true) == closed then return end
	self._closed[name] = if closed then true else nil
	for _, fn in ipairs(self._surfaceListeners) do
		local ok, err = pcall(fn, name, enabled)
		if not ok then warn("[News] surface listener errored: " .. tostring(err)) end
	end
end

function News:isSurfaceEnabled(name: string): boolean
	return SURFACES[name] == true and not self._closed[name]
end

-- fn(name, enabled), on every real change, including the PREP reopen.
function News:onSurfaceChanged(fn: (string, boolean) -> ())
	table.insert(self._surfaceListeners, fn)
end

function News:_reopenAll()
	for name in pairs(self._closed) do
		self:setSurfaceEnabled(name, true)
	end
end

-- ── bags ───────────────────────────────────────────────────────────

function News:_sourceById(id: string)
	for _, s in ipairs(Config.NEWS_SOURCES) do
		if s.id == id then return s end
	end
	return nil
end

-- One bag per (class, source). Refills itself when empty, so a headline never
-- repeats until every headline that source has of that class has been used.
-- With ~100 LCT signals that means a player can trade for an hour without
-- seeing the same wire twice, which is the whole reason the pools moved out of
-- Config and got six times bigger.
function News:_draw(class: string, srcId: string)
	local key = class .. ":" .. srcId
	local bag = self._bags[key]
	if not bag or #bag == 0 then
		local pool = Headlines.pool(class, srcId)
		if not pool then return nil end
		bag = table.clone(pool)
		shuffle(bag, self.rng)
		self._bags[key] = bag
	end
	return table.remove(bag)
end

-- Signal/noise is drawn from a bag too, so the 45% is a real 45% inside a
-- single day rather than a coin that can land noise eleven times running.
function News:_drawClass(): string
	if #self._classBag == 0 then
		local signals = math.floor(BAG_SIZE * Config.NEWS_SIGNAL_RATIO + 0.5)
		for i = 1, BAG_SIZE do
			table.insert(self._classBag, i <= signals)
		end
		shuffle(self._classBag, self.rng)
	end
	return if table.remove(self._classBag) then "SIGNAL" else "NOISE"
end

-- Weighted pick over the sources that can actually SPEAK in this class.
--
-- @TradingMemes is always noise (DESIGN.md 5 — "Trading Memes posts → pure
-- noise, always"), and that is expressed as a data fact: it simply has no
-- SIGNAL entries in Headlines. Before, the draw picked a source by weight and
-- then, finding its bag empty, walked Config.NEWS_SOURCES in ORDER and took
-- the first source with anything in it — so every signal that should have been
-- a Memes post silently became a Tramp post, whatever the weights said.
-- Filtering first keeps the weights honest within each class.
--
-- The knock-on, stated plainly because it is a real tuning consequence: a
-- source barred from signal speaks less overall than its Config weight
-- suggests. Memes is weight 3 of 10 but only draws inside the ~55% of posts
-- that are noise, so it lands about 17% of the feed rather than 30%.
function News:_drawSource(class: string)
	local eligible = {}
	local total = 0
	for _, s in ipairs(Config.NEWS_SOURCES) do
		if Headlines.pool(class, s.id) then
			table.insert(eligible, s)
			total += (s.weight or 1)
		end
	end
	if #eligible == 0 then return nil end

	local r = self.rng:NextNumber() * total
	local acc = 0
	for _, s in ipairs(eligible) do
		acc += (s.weight or 1)
		if r <= acc then return s end
	end
	return eligible[#eligible]
end

-- Decide the next post NOW, before it is due. This is what makes the Insider
-- Tip possible: the shop cannot reveal a headline that has not been chosen.
function News:_prepareNext()
	local class = self:_drawClass()
	local source = self:_drawSource(class)
	local entry = if source then self:_draw(class, source.id) else nil

	-- _drawSource already excludes sources with nothing to say in this class,
	-- so this only trips if Headlines is empty for the class entirely. Fall
	-- through rather than skipping the post: a silent feed is worse than an
	-- off-weight one.
	if not entry then
		for _, s in ipairs(Config.NEWS_SOURCES) do
			entry = self:_draw(class, s.id)
			if entry then source = s break end
		end
	end
	if not entry or not source then
		self._next = nil
		return
	end

	self._next = {
		id = self._nextId,
		source = source.id,
		handle = source.handle,
		display = source.display,
		text = entry.text,
		signal = class == "SIGNAL",
		effects = entry.effects,
	}
	self:_withhold(self._next)
	self._nextId += 1
end

--[[
	(2026-10-04) THE WIRE WILL NOT COVER THEM. A post that names a shady
	ticker (BLDG, NRML — by id, by name, or by moving one) goes out as
	[SOURCE WITHHELD]: source "WITHHELD", no handle, so every client falls
	back to plain white and no verified tick, the TV wire prints the words,
	the podium never takes it, and the Insider Tip reveals the same blank.
	The real voice is kept server-side only (`trueSource`) for the tests.
	Done when the post is DECIDED, so every reader sees one version of it.
]]
function News:_withhold(record: any)
	if not record or record.bulletin then return end
	local shady = ShadyTape.namesShady(record.text, record.effects)
	if not shady then return end
	record.trueSource = record.source
	record.source = ShadyTape.WITHHELD_ID
	record.display = ShadyTape.WITHHELD
	record.handle = ""
	record.withheld = shady
end

-- ── posting ────────────────────────────────────────────────────────

-- The ONE place a post is allowed to become a client payload. `signal` and
-- `effects` are dropped here and nowhere else, because the moment the client
-- can tell a signal from noise, reading the feed stops being a skill.
local function clientView(record)
	return {
		id = record.id,
		source = record.source,
		handle = record.handle,
		display = record.display,
		text = record.text,
		timestamp = record.timestamp,
	}
end

function News:_shock(assetId: string, fraction: number)
	if not self._shockHandler then return end
	if fraction == 0 then return end
	self._shockHandler(assetId, fraction)
end

function News:_applyEffects(record)
	if not record.effects then return end
	for assetId, fraction in pairs(record.effects) do
		if typeof(assetId) == "string" and typeof(fraction) == "number" then
			self:_shock(assetId, fraction)
		end
	end
end

function News:_post()
	if not self._next then self:_prepareNext() end
	local record = self._next
	self._next = nil
	if not record then return end

	record.timestamp = os.time()
	table.insert(self.airLog, { at = self._elapsed, kind = "feed", source = record.source })
	table.insert(self._history, record)
	while #self._history > HISTORY_KEEP do table.remove(self._history, 1) end

	-- the phone and the TV share this remote; withhold it only if both are shut
	if not (self._closed.PHONE and self._closed.TV) then
		self.postEvent:FireAllClients(clientView(record))
	end

	-- Listeners get the SERVER record, signal flag and all. That is why this
	-- is a server-side listener list and not a second remote: SetPieces has
	-- to see `signal` in order to decide, deliberately, not to leak it — see
	-- its bigShare comment. Anything wired here is trusted with the flag.
	for _, fn in ipairs(self._postListeners) do
		local ok, err = pcall(fn, record)
		if not ok then warn("[News] post listener errored: " .. tostring(err)) end
	end

	-- The lead time. Four seconds where the room knows something the chart does
	-- not. Do not collapse this.
	if record.signal and record.effects then
		table.insert(self._pending, { at = Config.NEWS_LEAD_TIME, record = record })
	end
end

function News:_resetTimer()
	local iv = Config.NEWS_INTERVAL
	self._timer = self.rng:NextNumber(iv.MIN, iv.MAX)
	-- A fresh feed slot yields to the bulletin that is already booked. Done
	-- here, at the moment it is set, so the Insider Tip's countdown is a
	-- promise that does not move afterwards.
	local gap, after = self:_bulletinGaps()
	local b = self._bulletinTimer
	if self:_bulletinWillAir(b) and self._timer > b - gap and self._timer < b + after then
		self._timer = b + after
	end
end

-- ── the Floor Desk (OCT3 PLAYTEST W5) ──────────────────────────────
--[[
	The owner's playtest: the TV / LIVE announcements should come "a lot
	more, about every 20-35 s, never two on top of each other". The feed
	already posts every NEWS_INTERVAL; what she meant is the LIVE moment —
	the TV cutting to the podium — which only the loudest Tramp signals ever
	earned, a few times a day. So the Floor Desk is a SECOND clock: every
	NEWS_BULLETIN.MIN-MAX seconds of trading it airs a deadpan bulletin about
	the firm (Headlines.BULLETIN) on every surface at once.

	THE SPACING RULE. A bulletin is never deferred past MAX — its cadence is
	the thing she asked for. The FEED yields instead: no feed post lands
	within GAP seconds either side of a bulletin (TV_GAP for the source that
	can take the podium itself), so two LIVE cards never arrive together and
	the TV never cuts from one announcement straight over another. Both
	clocks are resolved when a slot is SET, never when it fires, so a feed
	countdown, once told to anyone, does not move: a bulletin booked into a
	feed post's window is slid to the near edge of that window (inside
	MIN-MAX), and only if neither edge fits does the feed post move.

	Bulletins carry no signal and no effects, go through the same remote and
	the same clientView as every post, and never touch the signal/noise bag
	or the Insider Tip.
]]
local function bulletinCfg(): (number, number, number, number, number)
	local b = (Config :: any).NEWS_BULLETIN or {}
	return b.MIN or 20, b.MAX or 35, b.HOLD or 8, b.GAP or 5, b.TV_GAP or 10
end

-- (before, after): how far the pending feed post must stay from a bulletin.
function News:_bulletinGaps(): (number, number)
	local _, _, _, gap, tvGap = bulletinCfg()
	local sp = (Config :: any).SET_PIECES
	local podium = (sp and sp.BROADCAST and sp.BROADCAST.SOURCE) or "TRAMP"
	if self._next and self._next.source == podium then
		return tvGap, tvGap
	end
	return gap, gap
end

-- A bulletin due in `inSeconds` only airs if the day is still open by then.
function News:_bulletinWillAir(inSeconds: number): boolean
	local _, _, hold = bulletinCfg()
	return inSeconds < math.huge and self._tradingLeft - inSeconds > hold
end

function News:_scheduleBulletin()
	local lo, hi = bulletinCfg()
	local b = self.rng:NextNumber(lo, hi)
	local gap, after = self:_bulletinGaps()
	local f = self._timer
	-- the feed post at f forbids a bulletin in (f - after, f + gap)
	if b > f - after and b < f + gap then
		local early, late = f - after, f + gap
		local okEarly, okLate = early >= lo, late <= hi
		if okEarly and (not okLate or (b - early) <= (late - b)) then
			b = early
		elseif okLate then
			b = late
		else
			-- neither edge fits inside MIN-MAX (only possible for a podium-
			-- source post, whose window is wider): the feed post moves
			self._timer = b + after
		end
	end
	self._bulletinTimer = b
end

function News:_drawBulletin(): string?
	if #self._bulletinBag == 0 then
		local pool = (Headlines :: any).BULLETIN
		if typeof(pool) ~= "table" or #pool == 0 then return nil end
		self._bulletinBag = table.clone(pool)
		shuffle(self._bulletinBag, self.rng)
	end
	return table.remove(self._bulletinBag)
end

function News:_postBulletin()
	local text = self:_drawBulletin()
	if not text then return end
	local src = nil
	for _, s in ipairs(Config.NEWS_SOURCES) do
		if s.id == "DESK" then src = s break end
	end
	local record = {
		id = self._nextId,
		source = "DESK",
		handle = if src then src.handle else "@FloorDeskLive",
		display = if src then src.display else "Floor Desk",
		text = text,
		signal = false,
		bulletin = true,
		timestamp = os.time(),
	}
	self._nextId += 1
	table.insert(self._history, record)
	while #self._history > HISTORY_KEEP do table.remove(self._history, 1) end
	table.insert(self.airLog, { at = self._elapsed, kind = "bulletin", source = "DESK" })

	if not (self._closed.PHONE and self._closed.TV) then
		self.postEvent:FireAllClients(clientView(record))
	end
	-- SetPieces hears `bulletin = true` and cuts the TV to the podium for it
	for _, fn in ipairs(self._postListeners) do
		local ok, err = pcall(fn, record)
		if not ok then warn("[News] post listener errored: " .. tostring(err)) end
	end
end

-- Dev panel / tests: air one now. The clock is left alone.
function News:debugBulletin()
	self:_postBulletin()
end

-- ── lifecycle ──────────────────────────────────────────────────────

function News:onPhase(phase: string, payload)
	local trading = phase == Config.PHASE.TRADING
	if trading then
		self._active = true
		self._tradingLeft = (payload and payload.timeLeft) or Config.PHASE_DURATION.TRADING
		self._elapsed = 0
		table.clear(self.airLog)
		self._bulletinTimer = math.huge
		self._sinceBulletin = math.huge
		self:_prepareNext()
		self:_resetTimer()
		self:_scheduleBulletin()
	else
		self._active = false
		self._tradingLeft = 0
		-- A headline whose price reaction would land after the closing bell has
		-- nothing left to move: the market is frozen and the day is already
		-- scored. Drop it rather than letting it leak into tomorrow.
		table.clear(self._pending)
	end

	-- a new day (or no run at all) puts every surface back on the floor
	if phase == Config.PHASE.PREP or phase == Config.PHASE.LOBBY then
		self:_reopenAll()
	end

	if payload and payload.newRun then
		table.clear(self._history)
		table.clear(self._bags)
		table.clear(self._classBag)
		self._nextId = 1
	end
end

function News:tick(dt: number)
	-- pending effects run on their own clock
	local i = 1
	while i <= #self._pending do
		local p = self._pending[i]
		p.at -= dt
		if p.at <= 0 then
			self:_applyEffects(p.record)
			table.remove(self._pending, i)
		else
			i += 1
		end
	end

	if not self._active then return end
	self._tradingLeft -= dt
	self._elapsed += dt

	-- The Floor Desk first, on its own clock. It never waits for the feed;
	-- the feed was already booked around it (see _scheduleBulletin).
	self._sinceBulletin += dt
	self._bulletinTimer -= dt
	if self._bulletinTimer <= 0 then
		local _, _, hold = bulletinCfg()
		if self._tradingLeft > hold then
			self:_postBulletin()
			self._sinceBulletin = 0
		end
		self:_scheduleBulletin()
	end

	-- stop posting once there is no room left for a reaction; a headline with
	-- no time to pay out is just a lie
	if self._tradingLeft <= Config.NEWS_LEAD_TIME + 1 then return end

	self._timer -= dt
	if self._timer <= 0 then
		self:_post()
		-- next post decided first: how far it must keep from a bulletin
		-- depends on whether it is a podium-source post
		self:_prepareNext()
		self:_resetTimer()
	end
end

-- ── queries ────────────────────────────────────────────────────────

-- Lane D's toilet newspaper. Newest first, and client-safe: the newspaper is
-- a real information channel, which is the only reason the joke lands, but it
-- is not a cheat sheet.
function News:recentHeadlines(n: number?): { any }
	local out: { any } = {}
	-- Shut: print the closed edition instead. The paper re-pulls every few
	-- seconds, so one already open turns over to this without a new remote.
	if self._closed.NEWSPAPER then
		local count = math.clamp(math.floor(tonumber(n) or 3), 1, #CLOSED_EDITION)
		for i = 1, count do
			table.insert(out, { text = CLOSED_EDITION[i], closed = true })
		end
		return out
	end
	if #self._history == 0 then return out end
	local count = math.clamp(math.floor(tonumber(n) or 3), 1, #self._history)
	for i = #self._history, #self._history - count + 1, -1 do
		local rec = self._history[i]
		if rec then table.insert(out, clientView(rec)) end
	end
	return out
end

-- The Insider Tip. SERVER-SIDE ONLY — the caller decides what reaches a
-- client. Shop sends the headline, the countdown and (because that is exactly
-- what 18k of Bank and 14 Heat buys) which way it moves. That is a paid,
-- one-use, Heat-generating reveal of ONE post, which is a different thing from
-- labelling the whole feed.
function News:peekNext(): any?
	if not self._active then return nil end
	if not self._next then return nil end
	local n = self._next

	local movers = {}
	if n.signal and n.effects then
		for assetId, fraction in pairs(n.effects) do
			table.insert(movers, { asset = assetId, dir = if fraction >= 0 then 1 else -1 })
		end
		table.sort(movers, function(a, b) return a.asset < b.asset end)
	end

	return {
		text = n.text,
		display = n.display,
		handle = n.handle,
		source = n.source,
		inSeconds = math.max(self._timer, 0),
		leadTime = Config.NEWS_LEAD_TIME,
		signal = n.signal,
		movers = movers,
	}
end

function News:isActive(): boolean
	return self._active
end

return News
