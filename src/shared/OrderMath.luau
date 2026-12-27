--!strict
--[[
	OrderMath — the ORDER PREVIEW's numbers, written out of Trade.luau's rules.

	(L1b, 2026-10-04.) The terminal's order ticket shows, BEFORE you commit:
	the position size, the estimated fill, the fee and the liquidation price.
	Every one of them has to be the number the server will actually use, or
	the preview is a lie with a gold border. So nothing here is a new rule —
	each function is a line of `server/Services/Trade.luau`, and the Terminal
	test suite (`server/Dev/Tests/Terminal.luau`) opens real positions through
	a real Trade instance and checks that the server liquidates exactly where
	`liqMid` says it will (one tick either side).

	The derivation, so the next person does not have to redo it:

	  friction  f      = SPREAD_BASE * sqrt(vol / 0.004) + SLIPPAGE_PER_M * notional / 1e6
	                     (Trade:_friction; the same notional at open and at the mark)
	  fill      entry  = mid0 * (1 + side * f)                (Trade:openPosition)
	  mark      exit   = mid  * (1 - side * f)                (Trade:_exitPrice)
	  pnl              = margin * lev * (exit / entry - 1) * side   (Trade:unrealised)
	  liquidated when  pnl <= -margin * LIQUIDATION_THRESHOLD (Trade:checkLiquidations)

	  => (exit / entry - 1) * side <= -T / lev
	  => exit <= entry * (1 - T/lev)   (long)     exit >= entry * (1 + T/lev)   (short)
	  => mid_liq = entry * (1 - side * T / lev) / (1 - side * f)

	The fee is notional * FEE_RATE * feeMult, charged on the CLOSE
	(Trade:closePosition) — the preview shows it as the cost of the round trip
	it is, and says so.

	Pure functions of Config and numbers: no services, safe on both sides.
]]

local OrderMath = {}

export type Preview = {
	notional: number,   -- margin x leverage: the position's size in dollars
	units: number,      -- how much of the asset that buys at the fill
	friction: number,   -- spread + slippage, as a fraction of mid
	fill: number,       -- the estimated entry price
	fee: number,        -- charged when it closes
	liq: number,        -- the MID price at which the server liquidates it
	liqMove: number,    -- how far mid has to travel to get there, as a fraction (negative = down)
}

-- Trade:_friction, for an asset table rather than an index
function OrderMath.friction(config: any, asset: any, notional: number): number
	local vol = (asset and asset.volatility) or 0.004
	local spread = (config.SPREAD_BASE or 0) * math.sqrt(vol / 0.004)
	local slip = (config.SLIPPAGE_PER_M or 0) * (notional / 1_000_000)
	return spread + slip
end

-- Trade:openPosition's fill
function OrderMath.fill(mid: number, side: number, f: number): number
	return mid * (1 + side * f)
end

-- Trade:closePosition's fee
function OrderMath.fee(config: any, notional: number, feeMult: number?): number
	return notional * (config.FEE_RATE or 0) * (feeMult or 1)
end

-- The MID at which Trade:checkLiquidations closes a position with this entry.
-- `topUp` is margin posted on a margin call (BOSS FIGHT), which moves the line.
function OrderMath.liqMid(config: any, entry: number, side: number, leverage: number, f: number, topUp: number?, margin: number?): number
	local T = config.LIQUIDATION_THRESHOLD or 0.9
	local held = 1
	if topUp and margin and margin > 0 then
		held = (margin + math.max(topUp, 0)) / margin
	end
	return entry * (1 - side * T * held / leverage) / (1 - side * f)
end

function OrderMath.preview(config: any, asset: any, mid: number, side: number, margin: number, leverage: number, feeMult: number?): Preview
	local notional = margin * leverage
	local f = OrderMath.friction(config, asset, notional)
	local fill = OrderMath.fill(mid, side, f)
	local liq = OrderMath.liqMid(config, fill, side, leverage, f)
	return {
		notional = notional,
		units = (fill > 0) and notional / fill or 0,
		friction = f,
		fill = fill,
		fee = OrderMath.fee(config, notional, feeMult),
		liq = liq,
		liqMove = (mid > 0) and (liq / mid - 1) or 0,
	}
end

return OrderMath
