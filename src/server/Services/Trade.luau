--!strict
--[[
	Trade — positions, leverage, liquidation, PnL.

	All arithmetic is server-side. The client sends an intent ("buy BTC, $50k,
	x25") and gets back a result; it never computes a price or a profit.

	The core relationship, and the reason the game works:
	    pnl = margin * leverage * (priceNow / priceEntry - 1) * side

	Base asset moves are deliberately small (a 2% day is a big day). Leverage is
	what turns that into a number worth shouting about. A 2% move at x50 is
	+100% on the margin. That is why LEVERAGE, not volatility, is the drama dial.

	Liquidation wipes only the position's margin, never the whole Bank, so a bad
	trade is loud and survivable rather than run-ending.
]]

local Trade = {}
Trade.__index = Trade

-- money in a rejection message, so "$1250000 IS TOO BIG" reads as a number
local function comma(n: number): string
	local t = tostring(math.floor(n))
	local out = t:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

export type Position = {
	id: number,
	assetIndex: number,
	assetId: string,
	side: number,          -- 1 long, -1 short
	margin: number,
	leverage: number,
	entry: number,
	units: number,
	openedBy: string,
	openedAt: number,
}

export type Closed = {
	position: Position,
	exit: number,
	gross: number,
	fees: number,
	net: number,
	pctOnMargin: number,
	liquidated: boolean,
	refunded: boolean?,
}

function Trade.new(config, bank, market)
	local self = setmetatable({}, Trade)
	self.config = config
	self.bank = bank
	self.market = market
	self.open = {} :: { [number]: Position }
	self.nextId = 1
	self.closedListeners = {} :: { (Closed) -> () }
	-- Temporary rule changes from fortune events (Fortune.luau). Each has a
	-- neutral default so Trade behaves identically when nothing is active.
	self.mods = {
		feeMult = 1,        -- FEE HOLIDAY sets 0
		maxLeverage = nil :: number?, -- MARGIN HIKE caps it
		winBonus = 0,       -- HOT HAND: +fraction on a winning close's profit
		refundNextLiq = false, -- GOLDEN PARACHUTE
	}
	-- Players who are not at their desk right now, keyed on Player.Name (the
	-- identity, never the DisplayName). See Trade:sendAway.
	self.away = {} :: { [string]: { untilAt: number, message: string } }
	return self
end

--[[
	AWAY FROM THE DESK. The coffee run's volunteer cannot trade for
	Config.COFFEE.AWAY seconds, and that has to be true on the SERVER — a
	greyed-out button is a suggestion, not a rule, and a client that ignores
	it would otherwise get to have the coffee bonus and its trades both.

	It lives here rather than in Interactables because this is the file that
	says yes or no to an order, and rather than in Main's orderBlocked alone
	because openPosition is also reachable from the debug hook: the lock
	should not depend on which door the order came in by. Main's orderBlocked
	asks awayMessage() as well, so a close and a closeAll are refused with
	the same words — you cannot close a position from the coffee shop either.

	Liquidations are deliberately NOT blocked. checkLiquidations calls
	closePosition directly and never passes through here, so a position can
	still blow up while its owner is queueing for lattes. That is the joke
	the coffee run is built on.

	`seconds <= 0` releases the player at once; the closing bell does that.
]]
function Trade:sendAway(who: string, seconds: number, message: string?)
	if typeof(who) ~= "string" then return end
	local s = tonumber(seconds) or 0
	if s <= 0 then
		self.away[who] = nil
		return
	end
	self.away[who] = {
		untilAt = os.clock() + s,
		message = (typeof(message) == "string" and message ~= "") and message or "AWAY FROM THE DESK",
	}
end

-- Nil if `who` may trade; otherwise the refusal, with the time left in it,
-- because "no" with no number is what sends a player back to guessing.
function Trade:awayMessage(who: string): string?
	local a = self.away[who]
	if not a then return nil end
	local left = a.untilAt - os.clock()
	if left <= 0 then
		self.away[who] = nil
		return nil
	end
	return ("%s — BACK IN %ds"):format(a.message, math.ceil(left))
end

function Trade:clearAway()
	table.clear(self.away)
end

function Trade:onClosed(fn: (Closed) -> ())
	table.insert(self.closedListeners, fn)
end

function Trade:_assetIndex(assetId: string): number?
	for i, a in ipairs(self.config.ASSETS) do
		if a.id == assetId then return i end
	end
	return nil
end

function Trade:countFor(who: string): number
	local n = 0
	for _, p in pairs(self.open) do
		if p.openedBy == who then n += 1 end
	end
	return n
end

-- The fraction a fill is worse than mid: spread (per asset) plus slippage
-- (per $1M of notional). See Config RISK.
function Trade:_friction(assetIndex: number, notional: number): number
	local a = self.config.ASSETS[assetIndex]
	local vol = (a and a.volatility) or 0.004
	local spread = (self.config.SPREAD_BASE or 0) * math.sqrt(vol / 0.004)
	local slip = (self.config.SLIPPAGE_PER_M or 0) * (notional / 1_000_000)
	return spread + slip
end

--[[
	The most leverage the desk will write against a position of this size.

	Walks Config.MARGIN_TIERS, which is ordered smallest notional first, and
	returns the first tier the position fits inside. A position bigger than
	every tier gets the last one.

	Note the recursion in the problem: the notional you are allowed depends on
	the leverage, and the leverage depends on the notional. It is resolved by
	asking the question the player actually asks — "I want to put up THIS much
	stake, how much leverage can I have?" — so the caller passes the stake and
	the tier is found by testing each rung from the top down. That is also the
	order the terminal needs it in to grey out chips.
]]
function Trade:maxLeverageForStake(margin: number): number
	return self.config.maxLeverageForStake(margin)
end

-- The price you would actually get closing this position right now.
function Trade:_exitPrice(p: Position): number
	local mid = self.market:priceOf(p.assetIndex)
	return mid * (1 - p.side * self:_friction(p.assetIndex, p.margin * p.leverage))
end

-- current profit on a position, before fees, marked at the exit price — so
-- a fresh high-leverage position shows the spread it has to earn back
function Trade:unrealised(p: Position): number
	return p.margin * p.leverage * ((self:_exitPrice(p) / p.entry) - 1) * p.side
end

function Trade:openPosition(who: string, assetId: string, side: number, margin: number, leverage: number)
	-- first, before any other check: somebody at the coffee shop has not got
	-- a stake or a leverage worth validating (see Trade:sendAway)
	local away = self:awayMessage(who)
	if away then return nil, away end

	local idx = self:_assetIndex(assetId)
	if not idx then return nil, "unknown asset" end
	if side ~= 1 and side ~= -1 then return nil, "bad side" end

	local ok = false
	for _, l in ipairs(self.config.LEVERAGE_LADDER) do
		if l == leverage then ok = true break end
	end
	if not ok then return nil, "bad leverage" end
	if self.mods.maxLeverage and leverage > self.mods.maxLeverage then
		return nil, ("MARGIN HIKE — MAX x%d RIGHT NOW"):format(self.mods.maxLeverage)
	end

	-- S1 (2026-10-05): NaN passes `margin <= 0` (every NaN comparison is
	-- false) and then every later guard too; a 0/0 margin wiped the Bank.
	if typeof(margin) ~= "number" or margin ~= margin or margin == math.huge then return nil, "bad stake" end
	if margin <= 0 then return nil, "bad stake" end
	local cap = self.bank:balance() * (self.config.MAX_NOTIONAL_MULT or math.huge)
	if margin * leverage > cap then
		return nil, ("POSITION LIMIT — STAKE × LEVERAGE MAX $%d"):format(math.floor(cap))
	end

	--[[
		MARGIN TIERS. Size or leverage, not both — the rule every real
		leveraged desk runs. See Config.MARGIN_TIERS for the measurements this
		is tuned against.

		The message names the leverage you CAN have at this stake rather than
		just refusing, because "no" with no number is what sends a player back
		to guessing.
	]]
	local tierMax = self:maxLeverageForStake(margin)
	if leverage > tierMax then
		return nil, ("$%s IS TOO BIG FOR x%d — MAX x%d AT THIS SIZE")
			:format(comma(math.floor(margin)), leverage, tierMax)
	end
	if self:countFor(who) >= self.config.MAX_OPEN_POSITIONS then
		return nil, ("max %d open positions"):format(self.config.MAX_OPEN_POSITIONS)
	end

	--[[
		BACKSTOP: never accept an order that is already dead.

		Spread and slippage are charged on the fill and again at the mark, and
		slippage scales with notional, so a large enough position is past the
		liquidation threshold the instant it opens. Before this check the game
		would accept that order, take the whole margin, and liquidate on the
		next tick with no way for the player to react — strictly worse than the
		exploit the size limits were added to prevent.

		With Config.MARGIN_TIERS in place this should be unreachable, so it
		says as much in the message: if a player ever sees it, the tiers have a
		hole in them.
	]]
	local f = self:_friction(idx, margin * leverage)
	local openDrawdown = leverage * (1 - ((1 - f) / (1 + f)))
	local room = (self.config.LIQUIDATION_THRESHOLD or 0.9)
		* (self.config.MAX_OPEN_DRAWDOWN_FRAC or 0.5)
	if openDrawdown >= room then
		return nil, ("TOO BIG FOR THIS MARKET — THE FILL ALONE COSTS %d%% OF YOUR STAKE")
			:format(math.floor(openDrawdown * 100))
	end

	-- margin leaves the shared Bank the moment the position opens. This is what
	-- makes one player's oversized bet everyone else's problem.
	local took, err = self.bank:debit(margin, ("margin %s x%d"):format(assetId, leverage), who)
	if not took then return nil, err end

	-- filled at the ask (long) or the bid (short), after slippage
	local entry = self.market:priceOf(idx) * (1 + side * self:_friction(idx, margin * leverage))
	local p: Position = {
		id = self.nextId,
		assetIndex = idx,
		assetId = assetId,
		side = side,
		margin = margin,
		leverage = leverage,
		entry = entry,
		units = (margin * leverage) / entry,
		openedBy = who,
		openedAt = os.clock(),
	}
	self.open[p.id] = p
	self.nextId += 1
	pcall(function() require(script.Parent.Analytics).tradeOpened(who, assetId, leverage, margin) end) -- S3
	return p
end

function Trade:closePosition(id: number, liquidated: boolean?): (Closed?, string?)
	local p = self.open[id]
	if not p then return nil, "no such position" end
	self.open[id] = nil

	local exit = self:_exitPrice(p)
	local gross = p.margin * p.leverage * ((exit / p.entry) - 1) * p.side
	local notional = p.margin * p.leverage
	local fees = notional * self.config.FEE_RATE * self.mods.feeMult

	-- A normal close can never lose more than the stake. A LIQUIDATION loses
	-- the whole stake, and a gap through the level (checked at 6 Hz, so fast
	-- candles overshoot) can lose more — that overshoot is taken from the Bank.
	-- OCT3 LANE B (BOSS FIGHT): margin posted on a margin call
	-- (Mechanics:addMargin) is collateral too: it absorbs losses and comes
	-- back on the close. 0 for every position nobody topped up.
	local held = p.margin + math.max(tonumber((p :: any).topUp) or 0, 0)
	local net
	if liquidated then
		local floorNet = -held * (self.config.LIQUIDATION_OVERSHOOT_MAX or 1)
		net = math.min(math.max(gross - fees, floorNet), -held)
	else
		net = math.max(gross - fees, -held)
	end
	-- fortune modifiers: a bonus on a winning close, a refunded liquidation
	local refunded = false
	if net > 0 and self.mods.winBonus > 0 then
		net += math.floor(net * self.mods.winBonus)
	elseif liquidated and self.mods.refundNextLiq then
		self.mods.refundNextLiq = false
		refunded = true
		net = 0
	end
	-- OCT3 LANE B (THE CHEST THUMP): while the floor kept the beat, a losing
	-- close of a position held from before the window books at break-even.
	-- Liquidations still happen. Mechanics sets and clears mods.noMiss.
	local noMiss = (self.mods :: any).noMiss
	local missed = false
	if not liquidated and net < 0 and noMiss and os.clock() < noMiss.untilAt and p.openedAt <= noMiss.from then
		net = 0
		missed = true
	end
	local returned = math.max(held + net, 0)

	if returned > 0 then
		self.bank:credit(returned, ("close %s"):format(p.assetId), p.openedBy)
	end
	local overshoot = -(held + net)
	if overshoot > 0 then
		local take = math.min(math.floor(overshoot), self.bank:balance())
		if take > 0 then
			self.bank:debit(take, ("liquidation shortfall %s"):format(p.assetId), p.openedBy)
		end
		net = -held - take
	end

	local closed: Closed = {
		position = p,
		exit = exit,
		gross = gross,
		fees = fees,
		net = net,
		pctOnMargin = net / math.max(p.margin, 1) * 100,
		liquidated = liquidated or false,
		refunded = refunded,
	}
	-- OCT3 LANE B: the chant's window turned this loss into a break-even
	if missed then (closed :: any).noMiss = true end
	for _, fn in ipairs(self.closedListeners) do
		task.spawn(fn, closed)
	end
	return closed
end

-- called every market tick: force-close anything past the liquidation threshold
function Trade:checkLiquidations()
	local doomed = {}
	for id, p in pairs(self.open) do
		local pnl = self:unrealised(p)
		-- OCT3 LANE B: a margin-call top-up pushes the line further away
		if pnl <= -(p.margin + (tonumber((p :: any).topUp) or 0)) * self.config.LIQUIDATION_THRESHOLD then
			table.insert(doomed, id)
		end
	end
	for _, id in ipairs(doomed) do
		self:closePosition(id, true)
	end
	return #doomed
end

function Trade:closeAllFor(who: string): number
	local ids = {}
	for id, p in pairs(self.open) do
		if p.openedBy == who then table.insert(ids, id) end
	end
	for _, id in ipairs(ids) do self:closePosition(id) end
	return #ids
end

function Trade:closeEverything(): number
	local ids = {}
	for id in pairs(self.open) do table.insert(ids, id) end
	for _, id in ipairs(ids) do self:closePosition(id) end
	return #ids
end

-- compact snapshot for the client's positions table
function Trade:snapshotFor(who: string)
	local out = {}
	for _, p in pairs(self.open) do
		if p.openedBy == who then
			table.insert(out, {
				id = p.id,
				asset = p.assetId,
				side = p.side,
				margin = p.margin,
				leverage = p.leverage,
				entry = p.entry,
				pnl = math.floor(self:unrealised(p)),
			})
		end
	end
	table.sort(out, function(a, b) return a.id < b.id end)
	return out
end

--[[
	Heat per second being earned right now by holding shady positions.

	Scaled by margin/bank rather than by notional, because the honest question
	is "how much of the FIRM is in this", and margin is what actually left the
	Bank. A token position barely registers; betting the firm ticks hard.

	Returns 0 when nothing shady is open, which is the overwhelmingly common
	case, so the caller can skip cheaply.
]]
function Trade:shadyHeatRate(): (number, string?)
	local SH = (self.config :: any).SHADY
	if not SH then return 0, nil end

	--[[
		The denominator is the WHOLE firm, not what is left in the Bank.

		Margin leaves the Bank the moment a position opens, so dividing by the
		balance alone made a half-bank position read as 100% exposure: stake
		$100k of $200k and the Bank is $100k, so margin/bank is 1.0. Measured
		that way it charged the full rate for half the risk, and going all in
		read as over 100% and silently clamped.

		Capital committed plus capital idle is what "how much of the firm is in
		this" actually means.
	]]
	local committed = 0
	for _, p in pairs(self.open) do committed += p.margin end
	local firm = math.max(self.bank:balance() + committed, 1)

	local rate, worst, worstAmt = 0, nil, -1
	for _, p in pairs(self.open) do
		local a = self.config.ASSETS[p.assetIndex]
		local level = a and tonumber(a.shady)
		if level then
			local per = SH.HEAT_PER_SEC[level] or 0
			local share = math.clamp(p.margin / firm, 0, 1)
			local add = per * share
			rate += add
			-- whoever has the most on the line wears it in the breakdown
			if add > worstAmt then worstAmt, worst = add, p.openedBy end
		end
	end
	return rate, worst
end

function Trade:openProfit(): number
	local total = 0
	for _, p in pairs(self.open) do
		total += self:unrealised(p)
	end
	return total
end

return Trade
