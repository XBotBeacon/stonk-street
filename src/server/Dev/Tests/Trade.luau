--!nonstrict
--[[
	Trade — margin, the three risk rules, and liquidation, measured against
	the Bank to the dollar.

	The Bank is the one number four people share, so every assertion here is
	a Bank delta: an order that opens must take exactly its margin, a close
	must give back exactly margin + net, and a liquidation must lose exactly
	the stake plus the overshoot Config allows, no more. All of it happens
	inside a dev-tainted run; the Bank is in-run state and startRun resets it.

	The trader is the first real player's name, or "Tester" — Trade keys on
	the name string and never needs a Player.
]]

local function trader(t)
	local p = t.player()
	return p and p.Name or "Tester"
end

-- A plain, honest asset: never one of the shady tickers (they earn Heat).
local function plainAsset(t)
	for i, a in ipairs(t.Config.ASSETS) do
		if not a.shady then return a.id, i end
	end
	t.fail("no non-shady asset in Config.ASSETS")
end

return {
	suite = "Trade",
	order = 20,
	tests = {
		{
			name = "a tier-legal order opens and takes exactly its margin",
			run = function(t)
				t.startRun()
				local trade, bank, market = t.svc.trade, t.svc.bank, t.svc.market
				local who = trader(t)
				local asset, idx = plainAsset(t)
				local margin, lev = 1_000, 10
				t.assert(lev <= t.Config.maxLeverageForStake(margin), "test order is not tier-legal")

				local before = bank:balance()
				local pos, err = trade:openPosition(who, asset, 1, margin, lev)
				-- read the same frame: openPosition does not yield and the market
				-- only steps on Heartbeat, so the fill price is reproducible exactly
				local mid = market:priceOf(idx)
				t.assert(pos, "refused: " .. tostring(err))
				t.eq(bank:balance(), before - margin, "Bank after open")
				t.eq(trade.open[pos.id], pos, "position is in trade.open")
				t.eq(pos.openedBy, who, "openedBy (the username)")
				local f = trade:_friction(idx, margin * lev)
				t.near(pos.entry, mid * (1 + f), 1e-9 * mid, "long fills at the ask after slippage")
				t.near(pos.units, margin * lev / pos.entry, 1e-9, "units")
				t.log(("entry %.4f vs mid %.4f (friction %.5f)"):format(pos.entry, mid, f))

				-- and a normal close returns margin + net, never less than zero
				local mid2 = bank:balance()
				local closed = trade:closePosition(pos.id)
				t.assert(closed, "closePosition returned nothing")
				t.eq(closed.liquidated, false, "a manual close is not a liquidation")
				t.near(closed.fees, margin * lev * t.Config.FEE_RATE * trade.mods.feeMult, 1e-6, "fees")
				t.assert(closed.net >= -margin, "a normal close lost more than the stake: " .. t.fmt(closed.net))
				t.near(bank:balance(), mid2 + math.max(margin + closed.net, 0), 1e-6, "Bank after close")
				t.eq(trade.open[pos.id], nil, "position left trade.open")
			end,
		},
		{
			name = "too much leverage for the stake is refused, and says the max",
			run = function(t)
				t.startRun()
				local trade, bank = t.svc.trade, t.svc.bank
				local who = trader(t)
				local asset = plainAsset(t)
				-- lift the POSITION LIMIT out of the way so the TIER is what refuses
				bank:credit(2_000_000, "TestRunner headroom", nil)
				local stake = 20_000
				local maxLev = t.Config.maxLeverageForStake(stake)
				t.assert(maxLev < 100, "expected $20k to be capped below x100, got x" .. maxLev)
				local before = bank:balance()
				local pos, err = trade:openPosition(who, asset, 1, stake, 100)
				t.eq(pos, nil, "x100 on $20,000 opened")
				t.assert(typeof(err) == "string" and err:find("MAX x" .. maxLev, 1, true),
					"refusal does not name the max: " .. t.fmt(err))
				t.eq(bank:balance(), before, "a refused order touched the Bank")
				-- the highest legal rung at the same stake does open
				local ok = trade:openPosition(who, asset, 1, stake, maxLev)
				t.assert(ok, ("x%d on $%d was refused too"):format(maxLev, stake))
			end,
		},
		{
			name = "the position limit, a bad rung and the open-position cap refuse",
			run = function(t)
				t.startRun()
				local trade, bank = t.svc.trade, t.svc.bank
				local who = trader(t)
				local asset = plainAsset(t)
				local bal = bank:balance()
				local cap = bal * t.Config.MAX_NOTIONAL_MULT
				-- stake x leverage over MAX_NOTIONAL_MULT x Bank
				local stake = math.floor(cap / 50) + 1000
				local pos, err = trade:openPosition(who, asset, 1, stake, 50)
				t.eq(pos, nil, ("$%d x50 against a $%d Bank opened"):format(stake, bal))
				t.assert(tostring(err):find("POSITION LIMIT", 1, true), "wrong refusal: " .. t.fmt(err))
				-- a leverage that is not on the ladder
				local p2, err2 = trade:openPosition(who, asset, 1, 1_000, 7)
				t.eq(p2, nil, "x7 opened")
				t.eq(err2, "bad leverage", "x7 refusal")
				local p3, err3 = trade:openPosition(who, asset, 0, 1_000, 5)
				t.eq(p3, nil, "side 0 opened")
				t.eq(err3, "bad side", "side 0 refusal")
				-- MAX_OPEN_POSITIONS
				local n = t.Config.MAX_OPEN_POSITIONS
				for i = 1, n do
					t.assert(trade:openPosition(who, asset, 1, 1_000, 1), "position " .. i .. " of " .. n .. " refused")
				end
				local extra, err4 = trade:openPosition(who, asset, 1, 1_000, 1)
				t.eq(extra, nil, "position " .. (n + 1) .. " opened")
				t.assert(tostring(err4):find("max " .. n, 1, true), "wrong refusal: " .. t.fmt(err4))
			end,
		},
		{
			name = "a liquidation loses the stake plus the capped overshoot, exactly",
			run = function(t)
				t.startRun()
				local trade, bank, round = t.svc.trade, t.svc.bank, t.svc.round
				local who = trader(t)
				local asset = plainAsset(t)
				local margin, lev = 1_000, 10
				local start = bank:balance()
				local pos = trade:openPosition(who, asset, 1, margin, lev)
				t.assert(pos, "could not open the position to liquidate")
				-- Put it 50% underwater by moving its ENTRY, not the market: a x10
				-- long marked a third below entry is past -90% of margin, and far
				-- past the 1.5x overshoot floor, so the floor is what decides.
				pos.entry *= 1.5
				pos.units = margin * lev / pos.entry
				local trades0 = #round.dayTrades
				local n = trade:checkLiquidations()
				-- the market's own tick may have beaten us to it; either way it is closed
				t.waitFor(function() return trade.open[pos.id] == nil end, 2, "the position was never liquidated")
				t.log("checkLiquidations closed " .. n)
				local rec = t.waitFor(function()
					for i = trades0 + 1, #round.dayTrades do
						local r = round.dayTrades[i]
						if r.asset == asset and r.who == who then return r end
					end
					return nil
				end, 2, "Round never recorded the liquidation")
				t.eq(rec.liquidated, true, "recorded as a liquidation")
				local floor = (t.Config.LIQUIDATION_OVERSHOOT_MAX or 1) * margin
				t.eq(rec.net, -math.floor(floor), "net on a floored liquidation")
				t.eq(bank:balance(), start - math.floor(floor), "Bank after the liquidation")
			end,
		},
		{
			name = "the coffee runner cannot open while away, and can when released",
			run = function(t)
				t.startRun()
				local trade = t.svc.trade
				local who = trader(t)
				local asset = plainAsset(t)
				trade:sendAway(who, 30, "YOU ARE GETTING THE COFFEE")
				local msg = trade:awayMessage(who)
				t.assert(msg and msg:find("YOU ARE GETTING THE COFFEE", 1, true), "awayMessage: " .. t.fmt(msg))
				local pos, err = trade:openPosition(who, asset, 1, 1_000, 5)
				t.eq(pos, nil, "opened while away")
				t.eq(err, msg, "the refusal IS the away message")
				trade:sendAway(who, 0, "")
				t.eq(trade:awayMessage(who), nil, "sendAway(0) releases")
				t.assert(trade:openPosition(who, asset, 1, 1_000, 5), "still refused after release")
			end,
		},
		{
			name = "every price is finite and positive and the market moves while trading",
			run = function(t)
				t.startRun()
				local market = t.svc.market
				t.eq(market.frozen, false, "market frozen during TRADING")
				local before = {}
				for i, a in ipairs(t.Config.ASSETS) do
					local p = market:priceOf(i)
					t.assert(typeof(p) == "number" and p == p and p > 0 and p < math.huge,
						a.id .. " price is " .. t.fmt(p))
					before[i] = p
				end
				t.wait(1.5)
				local moved = 0
				for i in ipairs(t.Config.ASSETS) do
					if market:priceOf(i) ~= before[i] then moved += 1 end
				end
				t.assert(moved > 0, "no asset moved in 1.5s of trading")
				t.log(moved .. "/" .. #t.Config.ASSETS .. " assets moved in 1.5s")
			end,
		},
	},
}
