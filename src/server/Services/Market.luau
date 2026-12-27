--!strict
--[[
	Market — owns the simulation and replicates it.

	Bandwidth: only current prices go over the wire, as a flat array, at
	Config.MARKET_BROADCAST_HZ. Candles are rebuilt client-side from that stream,
	which is how real charts work and far cheaper than shipping OHLC every tick.
	A joiner gets one MarketInit with full history so their chart is not empty.

	WIRED BY MAIN AS:

	    local market = Market.new()
	    market:warmUp()

	    -- Difficulty changes what the MARKET does, not just what the quota
	    -- costs: how much momentum outweighs value (so whether a trend holds
	    -- or gets faded), how often things happen for no reason and how hard,
	    -- and how much the board moves as one. See MarketModel's header. Round
	    -- already owns the chosen row, so hand it over — pass the ROW from
	    -- Config.DIFFICULTIES, not its id string:
	    market:setDifficulty(round.difficulty)

	    -- Timing is no longer delicate: the model reads every difficulty term
	    -- on each step, so a row handed over mid-day takes effect immediately
	    -- and contradicts nothing. (It used to have to land before startDay(),
	    -- because that was when an asset rolled its formation for the day.
	    -- There are no formations any more — see MarketModel's header.) The
	    -- natural home is still Round:_beginPrep(), one line after the quota is
	    -- computed, with Round:setDifficulty() forwarding it.
	    --
	    -- Never calling it is safe: the model defaults to Config.DIFFICULTIES[2]
	    -- (Broker), which every other number in the game is tuned against.

	WHAT DOES NOT GO OVER THE WIRE: MarketModel:structureOf(). Where fair value
	is, how stretched price is from it, which way the crowd leans and where the
	remembered levels sit is the answer to the only question the game asks. It
	is exposed here for server-side debugging and tuning only. initPayload() and
	the tick packet must stay price-only.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local MarketModel = require(Shared.MarketModel)
local ShadyTape = require(Shared.ShadyTape)

local Market = {}
Market.__index = Market

-- `gap` (2026-10-04): a shady ticker's bar that "went missing". It keeps its
-- slot and its real OHLC; only the drawing skips it. See shared/ShadyTape.
type Candle = { o: number, h: number, l: number, c: number, gap: boolean? }

function Market.new()
	local self = setmetatable({}, Market)
	self.model = MarketModel.new(Config.ASSETS)
	self.model:setDayLength(Config.PHASE_DURATION.TRADING)
	self.candles = {} :: { { Candle } }
	self.working = {} :: { Candle? }
	for i = 1, #Config.ASSETS do
		self.candles[i] = {}
		self.working[i] = nil
	end
	self.tickEvent = Remotes.get("MarketTick")
	self.phaseEvent = Remotes.get("MarketPhase")
	self.lastPhase = nil :: string?
	self.initEvent = Remotes.get("MarketInit")
	self.simAccum, self.bcastAccum, self.candleAccum = 0, 0, 0
	self.frozen = false
	self.tickListeners = {} :: { () -> () }
	self.gapRng = Random.new()
	self.forceGap = {} :: { [number]: boolean }   -- dev / tests: the next bar goes missing
	self.gapLog = {} :: { any }                   -- { at, asset, n } for the tests
	return self
end

function Market:priceOf(index: number): number
	return self.model.state[index].price
end

-- Pass-through so callers never have to reach into `market.model`. Accepts a
-- row of Config.DIFFICULTIES. See the WIRED BY MAIN AS block above.
function Market:setDifficulty(difficulty)
	self.model:setDifficulty(difficulty)
end

-- Server-side debugging only. Deliberately not replicated — see the header.
-- Takes an index or a ticker, so it is usable straight from a command bar.
function Market:structureOf(asset: number | string)
	local i = if typeof(asset) == "number" then asset else self:indexOf(asset :: string)
	if not i then
		return nil
	end
	return self.model:structureOf(i)
end

-- Old name, same table. There are no chart patterns any more; the model works
-- in forces and the shapes are residue. Kept so a tuning script or a command
-- bar habit from before the rewrite still resolves.
function Market:patternOf(asset: number | string)
	return self:structureOf(asset)
end

function Market:indexOf(assetId: string): number?
	for i, a in ipairs(Config.ASSETS) do
		if a.id == assetId then return i end
	end
	return nil
end

function Market:onTick(fn: () -> ())
	table.insert(self.tickListeners, fn)
end

function Market:_accumulate()
	local p = self.model:prices()
	for i = 1, #p do
		local w = self.working[i]
		if not w then
			self.working[i] = { o = p[i], h = p[i], l = p[i], c = p[i] }
		else
			w.c = p[i]
			if p[i] > w.h then w.h = p[i] end
			if p[i] < w.l then w.l = p[i] end
		end
	end
end

--[[
	Close every working bar. For a shady ticker (Config.ASSETS[].shady) the
	bar just closed may "go missing": flagged `gap = true`, kept in place with
	its real numbers (2026-10-04, HANDOFF §2 item 7). Never two in a row, so
	it is always a one-bar hole. Live (not the warm-up), the indices that went
	missing go to every client on MarketPhase as `{ gap = { i, ... } }` — a
	packet with no `phase` field, which nothing else reads — and MarketStore
	flags its own newest closed bar for that asset to match.
]]
function Market:_pushCandles(quiet: boolean?)
	local keep = Config.CHART_VISIBLE_CANDLES * 4
	local gaps: { number }? = nil
	for i = 1, #Config.ASSETS do
		local w = self.working[i]
		if w then
			local list = self.candles[i]
			local shade = ShadyTape.shadeOf(i)
			if shade then
				local prev = list[#list]
				local roll = self.forceGap[i] == true or self.gapRng:NextNumber() < ShadyTape.gapChance(shade)
				if roll and not ShadyTape.isGap(prev) then
					w.gap = true
					self.forceGap[i] = nil
					gaps = gaps or {}
					table.insert(gaps :: { number }, i)
				end
			end
			table.insert(list, w)
			while #list > keep do table.remove(list, 1) end
			self.working[i] = nil
		end
	end
	if gaps and not quiet then
		for _, i in ipairs(gaps) do
			table.insert(self.gapLog, { at = os.clock(), asset = i, n = #self.candles[i] })
		end
		while #self.gapLog > 64 do table.remove(self.gapLog, 1) end
		self.phaseEvent:FireAllClients({ gap = gaps })
	end
end

-- Dev panel / tests: the next bar this asset closes goes missing (shady only).
function Market:devGap(asset: number | string): string
	local i = if typeof(asset) == "number" then asset else self:indexOf(asset :: string)
	if not i or not ShadyTape.shadeOf(i) then return "refused: NOT A SHADY TICKER" end
	self.forceGap[i] = true
	return "the next " .. Config.ASSETS[i].id .. " bar goes missing"
end

function Market:initPayload()
	local assets = {}
	for i, a in ipairs(Config.ASSETS) do
		assets[i] = {
			id = a.id, name = a.name, color = a.color,
			price = self.model.state[i].price,
			candles = self.candles[i],
		}
	end
	return {
		assets = assets,
		candleSeconds = Config.CANDLE_SECONDS,
		visibleCandles = Config.CHART_VISIBLE_CANDLES,
		regime = self.model.regime,
		marketPhase = (self.model:phase()),
	}
end

function Market:warmUp()
	local dt = 1 / Config.MARKET_TICK_RATE
	-- only enough history to fill the visible chart; a longer warm-up just
	-- gives the walk more room to drift away from the configured prices
	for _ = 1, Config.CHART_VISIBLE_CANDLES + 6 do
		for _ = 1, Config.CANDLE_SECONDS * Config.MARKET_TICK_RATE do
			self.model:step(dt)
			self:_accumulate()
		end
		self:_pushCandles(true)
	end
	self.model:startDay()
end

--[[
	The join payload: full candle history, so an arriving player's chart is not
	empty.

	Fired TWICE, and the second one is not a mistake. This is a one-shot sent
	from Players.PlayerAdded, which on the server can run before the joining
	player's LocalScripts have loaded, let alone connected to the remote. When
	that happens the payload is fired into nothing and the history is gone for
	the session.

	The client is built so that costs it only history and never the live market
	(see client/UI/MarketStore.luau — it bootstraps from the continuous tick
	stream and treats this as enrichment), but "your chart has no past for the
	whole run" is still a bad outcome for a race we can simply re-run. So it
	goes out again a few seconds later, by which time the client is certainly
	listening. The store replaces history rather than appending, so a payload
	that arrives twice is harmless.

	Cost is one extra packet per join, not per tick.
]]
-- TODO(config): MARKET_INIT_RETRY — seconds before the second-chance resend
local INIT_RETRY_DELAY = 4

function Market:sendInit(plr: Player)
	local payload = self:initPayload()
	self.initEvent:FireClient(plr, payload)

	task.delay(INIT_RETRY_DELAY, function()
		-- rebuilt, not reused: four seconds of candles have closed since, and
		-- a stale payload would hand the client a gap it cannot see
		if plr.Parent then
			self.initEvent:FireClient(plr, self:initPayload())
		end
	end)
end

function Market:setFrozen(v: boolean)
	self.frozen = v
end

function Market:startDay()
	self.model:startDay()
end

function Market:shock(assetId: string, magnitude: number): boolean
	local i = self:indexOf(assetId)
	if not i then return false end
	self.model:applyShock(i, magnitude * (Config.ASSETS[i].newsSensitivity or 1))
	return true
end

function Market:step(dt: number)
	if self.frozen then return end
	local SIM_DT = 1 / Config.MARKET_TICK_RATE
	local BCAST_DT = 1 / Config.MARKET_BROADCAST_HZ

	self.simAccum += dt
	self.bcastAccum += dt
	self.candleAccum += dt

	while self.simAccum >= SIM_DT do
		self.simAccum -= SIM_DT
		self.model:step(SIM_DT)
		self:_accumulate()
	end

	if self.candleAccum >= Config.CANDLE_SECONDS then
		self.candleAccum -= Config.CANDLE_SECONDS
		self:_pushCandles()
	end

	-- the named trend phase goes out only when it changes
	local mp = (self.model:phase())
	if mp ~= self.lastPhase then
		self.lastPhase = mp
		self.phaseEvent:FireAllClients({ phase = mp })
	end

	if self.bcastAccum >= BCAST_DT then
		self.bcastAccum -= BCAST_DT
		self.tickEvent:FireAllClients(self.model:prices())
		for _, fn in ipairs(self.tickListeners) do fn() end
	end
end

return Market
