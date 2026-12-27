--!strict
--[[
	MarketStore — the client's one copy of what the market is doing.

	WHY THIS EXISTS

	Four surfaces used to read the market, and all four implemented the intake
	privately: TerminalUI (desk monitors), WallDisplays (tickers / quota board),
	TradingTerminal (the overlay) and HUD (the phone's MARKET app). Each one
	connected MarketTick and MarketInit itself and kept its own assets, prices,
	opens, candles, working candle and `ready` flag.

	That is four copies of one piece of logic, and it went wrong in three
	separate ways:

	  1. THE RACE. MarketInit is a one-shot fired from Players.PlayerAdded on
	     the server. It can — and regularly does — land before a LocalScript in
	     StarterPlayerScripts has connected to it. A surface that treats
	     MarketInit as a PRECONDITION is then dead for the whole session, not
	     intermittently within one. This was discovered and patched three times
	     in three files; TerminalUI never got the patch, which is why the four
	     desk monitors were dead on some sessions and fine on others. Measured:
	     camera parked 6 studs in front of a monitor on the correct face for 90
	     frames — 3 frames drawing, 53 at Size 0, both price labels reading "—".

	  2. THREE CANDLE CLOCKS. TerminalUI and TradingTerminal each ran their own
	     `candleClock` off Heartbeat, started whenever that script happened to
	     load. The desk monitor and the overlay therefore closed candles at
	     different moments and could disagree about the shape of the last bar.

	  3. TWO MEANINGS OF "OPEN". TradingTerminal reset `opens` to the live price
	     when TRADING began, so its rail showed the move since the bell — which
	     is what reference frame 05 shows. WallDisplays never reset anything, so
	     the wall ticker showed the move since whenever that client first heard
	     a price. Same "%" glyph on two surfaces, two different numbers.

	THE RULE THIS FILE OBEYS

	    Bootstrap from the CONTINUOUS stream. Treat the one-shot as enrichment.

	MarketTick arrives at Config.MARKET_BROADCAST_HZ forever, so it cannot be
	missed; prices and `ready` come from it. Static per-asset metadata (id,
	name, colour, tick size) comes from Config.ASSETS, which is replicated code
	and cannot race at all. MarketInit is then pure bonus: it is the only
	carrier of candle HISTORY, so when it lands the chart gains a past, and when
	it does not the chart simply builds one from live ticks. Nothing is ever
	gated on it. (Market:sendInit also re-fires it a few seconds after the join
	as a second chance — see its header — but this module does not rely on that
	either.)

	WHAT IT OWNS

	  * prices / opens — current price and the day-open baseline
	  * candles / working — the shared history and the live bar being built
	  * one candle clock, on one Heartbeat connection, for the whole client
	  * marketPhase — the model's named trend phase
	  * ink — asset colours lifted to a readable luminance (see below)

	WHAT IT DOES NOT OWN

	Anything a surface derives for itself: the phone's sparkline downsample, the
	overlay's indicator maths, a board's formatted strings. Those are
	presentation and they belong to the surface. This module is the truth, not
	the rendering of it.

	PERFORMANCE CONTRACT

	The two files with a measured optimisation pass behind them — WallDisplays
	and TerminalUI — must not get slower because of this module, so:

	  * The four exported tables are STABLE. `MarketStore.prices` is the same
	    table object for the life of the session; only its entries change. A
	    consumer can hold a reference and index it in a draw loop with no
	    allocation, which is exactly what TradingTerminal's `view` does.
	  * Nothing is copied on read. `candles(i)` hands back the live list and
	    callers window into it with index arithmetic, as TerminalUI already did.
	  * Subscribers are called once per event, not once per surface per frame.
	    There is no polling cost: a surface that draws on its own cadence should
	    keep doing that and just read the tables.

	READ-ONLY BY CONVENTION. Luau has no cheap way to freeze these without
	paying for a proxy on every index, and a proxy in a draw loop is exactly
	what the perf passes were fighting. Do not write to them.

	USAGE

	    local MarketStore = require(script.Parent.UI.MarketStore)

	    -- poll (draw loops, the common case)
	    if MarketStore.isReady() then
	        local p = MarketStore.prices[i]
	        local list = MarketStore.candles[i]
	        local live = MarketStore.working[i]
	    end

	    -- push (surfaces that only redraw when something changed)
	    local stop = MarketStore.subscribe(function(kind)
	        -- kind: "tick" | "init" | "candle" | "dayOpen" | "phase"
	    end)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local MarketTick = Remotes.get("MarketTick")
local MarketInit = Remotes.get("MarketInit")
local MarketPhase = Remotes.get("MarketPhase")
local PhaseChanged = Remotes.get("PhaseChanged")

-- `gap` (2026-10-04): a shady ticker's bar that went missing. It keeps its
-- slot and its real numbers — indicators read straight through it — and every
-- chart simply does not draw it. See shared/ShadyTape.
export type Candle = { o: number, h: number, l: number, c: number, gap: boolean? }

local N = #Config.ASSETS

--[[
	How much history the client keeps, per asset.

	The hungriest consumer is the overlay chart at Config.CHART_VISIBLE_CANDLES,
	and TradingTerminal already kept 3x that so a scroll back has somewhere to
	go. The desk monitors only ever draw 24, so one shared list at the overlay's
	depth serves everybody and still costs LESS than before: TerminalUI kept its
	own 72 and TradingTerminal its own 300, side by side, of the same bars.

	The server keeps CHART_VISIBLE_CANDLES * 4 and ships all of it in the init
	payload, so an arriving payload is trimmed to this on ingest rather than
	quietly growing the client's copy past what any surface can draw.
]]
local KEEP = Config.CHART_VISIBLE_CANDLES * 3

--[[
	Asset colours are WORLD-PROP colours. Config.ASSETS[].color was picked for
	physical objects on the floor, and OIL's (70,70,76) is a dark grey that
	simply does not exist as type on a navy screen. The hue is kept and the
	luminance lifted until the label clears a readability floor.

	This lives here rather than in Theme because Theme is the UI kit and has no
	opinion about assets — but it lives in ONE place now instead of being
	written out again in every file that letters a ticker. Computed once at
	load, because it is a pure function of data that never changes.
]]
-- TODO(config): ASSET_INK_MIN_LUMA — the floor a ticker label must clear
local INK_MIN_LUMA = 0.62

local function liftInk(c: Color3): Color3
	local luma = 0.2126 * c.R + 0.7152 * c.G + 0.0722 * c.B
	if luma >= INK_MIN_LUMA then
		return c
	end
	local t = math.clamp((INK_MIN_LUMA - luma) / math.max(1 - luma, 1e-3), 0, 1)
	return c:Lerp(Color3.new(1, 1, 1), t)
end

-- ── state ──────────────────────────────────────────────────────────
-- Every one of these tables is created once here and never replaced. See the
-- performance contract in the header.

local prices: { number } = {}
local opens: { number } = {}
local candles: { { Candle } } = {}
local working: { Candle? } = {}
local ink: { Color3 } = {}
local priceFormat: { string } = {}

for i = 1, N do
	candles[i] = {}
	local a = Config.ASSETS[i]
	-- (L1b, 2026-10-04) Config.ASSETS[].uiColor is chosen for type — never
	-- green or red, readable on navy — so it is used as is. The lift stays for
	-- an asset somebody adds without one.
	ink[i] = (typeof(a.uiColor) == "Color3") and a.uiColor or liftInk(a.color)
	-- Decimals follow the asset's own tick size, so a 0.01-tick asset does not
	-- render two digits of noise it cannot actually move by.
	local tick = tonumber(a.tickSize) or 0.01
	local dec = (tick > 0) and math.clamp(math.ceil(-math.log(tick, 10) - 1e-9), 0, 6) or 2
	priceFormat[i] = "%." .. dec .. "f"
end

local ready = false
local marketPhase: string? = nil
local candleSeconds = Config.CANDLE_SECONDS
local candleClock = 0
local sawInit = false

local listeners: { (string) -> () } = {}

local MarketStore = {}

MarketStore.prices = prices
MarketStore.opens = opens
MarketStore.candles = candles
MarketStore.working = working
-- Static per-asset metadata, straight from Config. Available at require time,
-- which is the whole point: a surface can letter its titles before a single
-- packet has arrived, instead of showing "—" until the network catches up.
MarketStore.assets = Config.ASSETS
MarketStore.ink = ink
MarketStore.format = priceFormat

-- ── notification ───────────────────────────────────────────────────
-- Errors in one subscriber must not stop the others, and must not kill the
-- remote handler that is mid-dispatch — a thrown error inside an
-- OnClientEvent callback silently disconnects nothing but does abort the rest
-- of this fan-out, which would make one bad surface look like a dead market.
local function emit(kind: string)
	for _, fn in ipairs(listeners) do
		local ok, err = pcall(fn, kind)
		if not ok then
			warn(("[MarketStore] subscriber error on '%s': %s"):format(kind, tostring(err)))
		end
	end
end

--[[
	Subscribe to market changes. Returns a function that unsubscribes.

	`kind` is one of:
	  "tick"     prices moved (Config.MARKET_BROADCAST_HZ)
	  "init"     history landed, or landed again
	  "candle"   the working bar closed and was pushed into history
	  "dayOpen"  the bell rang; `opens` was rebased to the live prices
	  "phase"    the model's named trend phase changed
	  "gap"      a shady ticker's newest closed bar went missing (2026-10-04)

	Poll instead of subscribing if you already redraw on a cadence — a draw loop
	reading MarketStore.prices costs nothing and cannot fall behind.
]]
function MarketStore.subscribe(fn: (string) -> ()): () -> ()
	table.insert(listeners, fn)
	return function()
		local at = table.find(listeners, fn)
		if at then table.remove(listeners, at) end
	end
end

-- ── accessors ──────────────────────────────────────────────────────
-- True once ANY price has arrived, from either channel. Never gated on the
-- one-shot — that is the bug this module exists to delete.
function MarketStore.isReady(): boolean
	return ready
end

function MarketStore.count(): number
	return N
end

function MarketStore.price(i: number): number?
	return prices[i]
end

function MarketStore.open(i: number): number?
	return opens[i]
end

-- The move since the opening bell, in percent. Zero rather than nil when the
-- baseline is missing, so a caller can format it without branching.
function MarketStore.changePct(i: number): number
	local p, o = prices[i], opens[i]
	if not p or not o then return 0 end
	return (p - o) / math.max(o, 1e-6) * 100
end

-- The newest bar: the live one if a tick has landed since the last close,
-- otherwise the most recent closed one.
function MarketStore.last(i: number): Candle?
	local w = working[i]
	if w then return w end
	local list = candles[i]
	return list and list[#list] or nil
end

function MarketStore.marketPhase(): string?
	return marketPhase
end

-- How long a candle is, per the server. Taken from the init payload when one
-- has arrived so the client's bars line up with the server's, falling back to
-- the shared config otherwise.
function MarketStore.candleSeconds(): number
	return candleSeconds
end

-- Whether the history one-shot was ever caught. Diagnostic only: no surface
-- should change behaviour on this, and a false here with isReady() true is the
-- normal, handled case — it means the chart is building its own past.
function MarketStore.hasHistory(): boolean
	return sawInit
end

function MarketStore.formatPrice(i: number, v: number): string
	return string.format(priceFormat[i] or "%.2f", v)
end

-- ── intake ─────────────────────────────────────────────────────────
--[[
	The continuous stream. This is the bootstrap path and the only one that is
	allowed to set `ready`.

	Bounded by #Config.ASSETS rather than #snap deliberately: the snapshot is
	wire data, the config is code, and looping the config means a short or
	malformed packet can never shrink the store's idea of how many assets exist.
]]
MarketTick.OnClientEvent:Connect(function(snap)
	if type(snap) ~= "table" then return end
	for i = 1, N do
		local v = tonumber(snap[i])
		if v then
			prices[i] = v
			-- First price seen becomes the baseline until the bell rebases it.
			-- Without this the rail reads +0.00% on a mid-day join instead of
			-- dividing by nil.
			if not opens[i] then opens[i] = v end
			local w = working[i]
			if not w then
				working[i] = { o = v, h = v, l = v, c = v }
			else
				w.c = v
				if v > w.h then w.h = v end
				if v < w.l then w.l = v end
			end
		end
	end
	ready = true
	emit("tick")
end)

--[[
	The one-shot, as enrichment.

	It carries the only thing the tick stream cannot: candle HISTORY. Everything
	else in the payload is either already known from Config or already arriving
	on the stream, so a missed init costs the chart its past and nothing else.

	It can arrive more than once (Market:sendInit re-fires it a few seconds
	after the join). Later payloads REPLACE history rather than appending,
	because the server's list is authoritative and any bars the client built in
	the gap are a strictly worse version of the same interval.
]]
MarketInit.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then return end

	if type(payload.marketPhase) == "string" then
		marketPhase = payload.marketPhase
	end
	local cs = tonumber(payload.candleSeconds)
	if cs and cs > 0 then candleSeconds = cs end

	local list = payload.assets
	if type(list) ~= "table" then return end

	for i = 1, N do
		local a = list[i]
		if type(a) == "table" then
			local px = tonumber(a.price)
			if px then
				prices[i] = px
				if not opens[i] then opens[i] = px end
				ready = true
			end
			if type(a.candles) == "table" and #a.candles > 0 then
				-- Rebuild in place: the exported table must stay the same
				-- object, and the server ships up to CHART_VISIBLE_CANDLES * 4
				-- while no surface can draw more than KEEP.
				local dst = candles[i]
				table.clear(dst)
				local src = a.candles
				local from = math.max(1, #src - KEEP + 1)
				for k = from, #src do
					local c = src[k]
					if type(c) == "table" then
						table.insert(dst, { o = c.o, h = c.h, l = c.l, c = c.c, gap = (c.gap == true) or nil })
					end
				end
				sawInit = true
			end
		end
	end

	emit("init")
end)

-- The model's named trend phase. Not the run phase — see PhaseChanged below.
-- (2026-10-04) The same remote carries `{ gap = { i, ... } }` when the server
-- closes a shady ticker's bar as missing: this client flags ITS newest closed
-- bar for that asset (the one covering the same few seconds) to match. In
-- place — nothing is removed, so nothing shifts. Never two in a row.
MarketPhase.OnClientEvent:Connect(function(p)
	if type(p) == "table" and type(p.gap) == "table" then
		local any_ = false
		for _, i in ipairs(p.gap) do
			local list = (type(i) == "number") and candles[i] or nil
			local n = list and #list or 0
			if list and n > 0 and not (n > 1 and list[n - 1].gap) then
				list[n].gap = true
				any_ = true
			end
		end
		if any_ then emit("gap") end
	end
	if type(p) == "table" and type(p.phase) == "string" and p.phase ~= marketPhase then
		marketPhase = p.phase
		emit("phase")
	end
end)

--[[
	The run phase, and the one thing this module takes from it: the bell.

	"% change" on every surface means the move since the opening bell, which is
	what the numbers in reference frame 05 are — a day's move, not an all-time
	one. The overlay terminal already did this and the wall ticker did not, so
	the two disagreed on screen. Rebasing here is what makes them agree, and it
	is the reason this module listens to a run remote at all.
]]
local lastRunPhase: string? = nil
PhaseChanged.OnClientEvent:Connect(function(p)
	if type(p) ~= "table" then return end
	local phase = p.phase
	if type(phase) ~= "string" then return end
	local was = lastRunPhase
	lastRunPhase = phase
	if phase == Config.PHASE.TRADING and was ~= Config.PHASE.TRADING then
		for i = 1, N do
			if prices[i] then opens[i] = prices[i] end
		end
		emit("dayOpen")
	end
end)

-- ── the candle clock ───────────────────────────────────────────────
--[[
	One clock for the whole client. TerminalUI and TradingTerminal each used to
	run this loop, which meant two clocks started at two different moments
	closing the same bars at two different times.

	Candles accumulate whether or not anything is being drawn, so opening the
	terminal shows a chart with a past rather than an empty box.
]]
RunService.Heartbeat:Connect(function(dt)
	if not ready then return end
	candleClock += dt
	if candleClock < candleSeconds then return end
	candleClock -= candleSeconds

	local closed = false
	for i = 1, N do
		local w = working[i]
		if w then
			local list = candles[i]
			table.insert(list, w)
			while #list > KEEP do table.remove(list, 1) end
			working[i] = nil
			closed = true
		end
	end
	if closed then emit("candle") end
end)

return MarketStore
