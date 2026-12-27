--!nonstrict
--[[
	Terminal — lane L1b, 2026-10-04: the trading terminal's numbers and
	layout, the parts that can be measured without a screen.

	  ticker ink     Config.ASSETS[].uiColor: every asset has one, none is
	                 green or red, all distinct, all readable on the navy
	  order preview  shared/OrderMath against a REAL Trade instance (the
	                 server module, with a stub Bank and a stub Market whose
	                 mid the test sets): the fill, the fee and the
	                 liquidation price the terminal shows are where the server
	                 fills, charges and liquidates — one part in a million
	                 either side of the line
	  coffee         sendAway puts awayUntil (server time) and the message in
	                 the exact state a player is sent (Main's stateFor), and
	                 release puts 0 back
	  layout         UI/TerminalLayout for a table of windows: the mode, the
	                 real-pixel size of a 14-logical caption, the chart the
	                 largest panel, the candles a usable height, and the bands
	                 summing inside the shell

	The client half (TextFits, overlaps, real AbsoluteSizes at each window)
	is the probe in ISSUES.md "2026-10-04 — L1b: the terminal".
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")

local function orderMath()
	return require(ReplicatedStorage.Shared.OrderMath)
end

local function tradeModule()
	return require(ServerScriptService.Server.Services.Trade)
end

local function layout()
	return require(StarterPlayer.StarterPlayerScripts.Client.UI.TerminalLayout)
end

-- ── colour helpers ────────────────────────────────────────────────────
local function lin(c: number): number
	return if c <= 0.04045 then c / 12.92 else ((c + 0.055) / 1.055) ^ 2.4
end
local function luma(c: Color3): number
	return 0.2126 * lin(c.R) + 0.7152 * lin(c.G) + 0.0722 * lin(c.B)
end
local function contrast(a: Color3, b: Color3): number
	local la, lb = luma(a), luma(b)
	if la < lb then la, lb = lb, la end
	return (la + 0.05) / (lb + 0.05)
end
local function lab(c: Color3): (number, number, number)
	local r, g, b = lin(c.R), lin(c.G), lin(c.B)
	local X = (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047
	local Y = 0.2126 * r + 0.7152 * g + 0.0722 * b
	local Z = (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883
	local function f(v) return if v > 0.008856 then v ^ (1 / 3) else 7.787 * v + 16 / 116 end
	return 116 * f(Y) - 16, 500 * (f(X) - f(Y)), 200 * (f(Y) - f(Z))
end

-- ── a Trade instance on stubs ─────────────────────────────────────────
local function sandbox(t)
	local mids = {}
	for i, a in ipairs(t.Config.ASSETS) do mids[i] = a.startPrice end
	local bank = { bal = 1e12 }
	function bank:balance() return self.bal end
	function bank:debit(n) self.bal -= n return true end
	function bank:credit(n) self.bal += n return true end
	local market = {}
	function market:priceOf(i) return mids[i] end
	local trade = tradeModule().new(t.Config, bank, market)
	return trade, mids
end

return {
	suite = "Terminal",
	order = 98,
	tests = {
		{
			name = "every asset has a ticker colour: never green or red, distinct, readable on navy",
			run = function(t)
				local NAVY = Color3.fromRGB(10, 18, 34)
				local list = {}
				for _, a in ipairs(t.Config.ASSETS) do
					local c = a.uiColor
					t.assert(typeof(c) == "Color3", a.id .. " has no uiColor")
					t.eq(t.Config.assetInk(a), c, a.id .. " assetInk")
					local h, s = c:ToHSV()
					local deg = h * 360
					t.assert(not (s > 0.25 and deg >= 75 and deg <= 165), ("%s is green (hue %.0f sat %.2f)"):format(a.id, deg, s))
					t.assert(not (s > 0.25 and (deg < 15 or deg > 345)), ("%s is red (hue %.0f sat %.2f)"):format(a.id, deg, s))
					local cr = contrast(c, NAVY)
					t.assert(cr >= 4.5, ("%s contrast %.1f:1 on navy"):format(a.id, cr))
					table.insert(list, { a.id, c })
				end
				local worst, wa, wb = math.huge, "", ""
				for i = 1, #list do
					for j = i + 1, #list do
						local L1, A1, B1 = lab(list[i][2])
						local L2, A2, B2 = lab(list[j][2])
						local d = math.sqrt((L1 - L2) ^ 2 + (A1 - A2) ^ 2 + (B1 - B2) ^ 2)
						if d < worst then worst, wa, wb = d, list[i][1], list[j][1] end
					end
				end
				t.log(("closest pair %s / %s dE %.1f"):format(wa, wb, worst))
				t.assert(worst >= 20, ("%s and %s are too alike (dE %.1f)"):format(wa, wb, worst))
			end,
		},
		{
			name = "the order preview's fill, fee and liquidation price are where the server puts them",
			run = function(t)
				local OM = orderMath()
				local C = t.Config
				local trade, mids = sandbox(t)
				local cases, checked = 0, 0
				for i, a in ipairs(C.ASSETS) do
					if not a.shady then
						for _, side in ipairs({ 1, -1 }) do
							for _, stake in ipairs({ 1_000, 50_000, 500_000 }) do
								local lev = C.maxLeverageForStake(stake)
								for _, L in ipairs({ C.LEVERAGE_LADDER[1], lev }) do
									cases += 1
									local mid = a.startPrice * (0.9 + 0.2 * ((i * 7 + stake) % 11) / 11)
									mids[i] = mid
									local pv = OM.preview(C, a, mid, side, stake, L)
									local pos, err = trade:openPosition("Tester", a.id, side, stake, L)
									if not pos then
										-- the backstop refuses an order that is dead on arrival;
										-- the preview has nothing to promise there
										t.log(("%s %d $%d x%d refused: %s"):format(a.id, side, stake, L, tostring(err)))
										continue
									end
									checked += 1
									t.near(pos.entry, pv.fill, math.abs(pv.fill) * 1e-12, ("%s fill"):format(a.id))
									t.near(trade:_friction(i, stake * L), pv.friction, 1e-15, "friction")

									-- one part in a million on the safe side: still open
									mids[i] = pv.liq * (1 + side * 1e-6)
									trade:checkLiquidations()
									t.assert(trade.open[pos.id] ~= nil, ("%s side %d x%d liquidated ABOVE the preview's line %.6f"):format(a.id, side, L, pv.liq))
									-- and one part in a million past it: gone
									mids[i] = pv.liq * (1 - side * 1e-6)
									trade:checkLiquidations()
									t.assert(trade.open[pos.id] == nil, ("%s side %d x%d survived past the preview's line %.6f"):format(a.id, side, L, pv.liq))
								end
							end
						end
					end
				end
				t.log(("%d orders checked of %d"):format(checked, cases))
				t.assert(checked >= 40, "too few orders opened to mean anything: " .. checked)

				-- the fee the server charges on the close is the preview's fee
				local i = 1
				mids[i] = C.ASSETS[i].startPrice
				local pv = OM.preview(C, C.ASSETS[i], mids[i], 1, 5_000, 5)
				local pos = trade:openPosition("Tester", C.ASSETS[i].id, 1, 5_000, 5)
				t.assert(pos, "fee test order refused")
				local closed = trade:closePosition(pos.id)
				t.near(closed.fees, pv.fee, 1e-9, "fee on close")
				t.log(("fee $%.2f on $%d notional"):format(pv.fee, pv.notional))
			end,
		},
		{
			name = "a margin-call top-up moves the line where OrderMath says",
			run = function(t)
				local OM = orderMath()
				local C = t.Config
				local trade, mids = sandbox(t)
				local a = C.ASSETS[1]
				mids[1] = a.startPrice
				local pos = trade:openPosition("Tester", a.id, 1, 10_000, 10)
				t.assert(pos, "refused")
				pos.topUp = 4_000
				local f = OM.friction(C, a, 100_000)
				local liq = OM.liqMid(C, pos.entry, 1, 10, f, 4_000, 10_000)
				mids[1] = liq * (1 + 1e-6)
				trade:checkLiquidations()
				t.assert(trade.open[pos.id] ~= nil, "liquidated above the topped-up line")
				mids[1] = liq * (1 - 1e-6)
				trade:checkLiquidations()
				t.assert(trade.open[pos.id] == nil, "survived past the topped-up line")
			end,
		},
		{
			name = "the coffee runner's state carries awayUntil and the message, then 0",
			run = function(t)
				local stateFor = t.svc.stateFor
				t.assert(type(stateFor) == "function", "Main did not register svc.stateFor")
				local trade = t.svc.trade
				local who = (t.player() and t.player().Name) or "Tester"
				local fake = { Name = who }
				trade:sendAway(who, 12, "YOU ARE GETTING THE COFFEE")
				t.cleanup(function() trade:sendAway(who, 0, "") end)
				local s = stateFor(fake)
				local left = (tonumber(s.awayUntil) or 0) - workspace:GetServerTimeNow()
				t.log(("awayUntil is %.2f s ahead, msg '%s'"):format(left, tostring(s.awayMsg)))
				t.assert(left > 11 and left <= 12.05, "awayUntil is " .. t.fmt(left) .. " s ahead, wanted ~12")
				t.assert(tostring(s.awayMsg):find("COFFEE", 1, true), "awayMsg: " .. t.fmt(s.awayMsg))
				trade:sendAway(who, 0, "")
				local s2 = stateFor(fake)
				t.eq(s2.awayUntil, 0, "awayUntil after release")
				t.eq(s2.awayMsg, "", "awayMsg after release")
			end,
		},
		{
			name = "the terminal's canvas and bands at every window size",
			run = function(t)
				local TL = layout()
				local G = t.Config.UI.GUTTER
				local posFixed = 12 * 2 + 26 + 6 + 32 + 8 + 30 + 4
				local rows = t.Config.MAX_OPEN_POSITIONS
				-- { w, h, interface scale, topbar inset, expected mode, min real px of a 14-logical caption }
				local cases = {
					{ 1393, 841, 1, 36, "wide", 14 },     -- the owner's window
					{ 1366, 768, 1, 36, "wide", 14 },
					{ 1920, 1080, 1, 36, "wide", 14 },
					{ 2560, 1440, 1, 36, "wide", 14 },
					{ 1024, 768, 1, 36, "wide", 14 },
					{ 1366, 768, 1.5, 36, "compact", 14 }, -- INTERFACE SCALE max
					{ 1366, 768, 0.75, 36, "wide", 10 },   -- INTERFACE SCALE min: the player asked for small
					{ 1393, 841, 1.25, 36, "compact", 14 },
					{ 844, 390, 1, 58, "compact", 10 },    -- a phone, landscape (points)
					{ 667, 375, 1, 36, "compact", 10 },    -- a small phone
					{ 800, 900, 1, 36, "narrow", 14 },     -- a tall thin window
					{ 390, 844, 1, 58, "narrow", 9 },      -- a phone held upright
				}
				for _, v in ipairs(cases) do
					local c = TL.canvas(v[1], v[2], v[3], v[4])
					local b = TL.bands(c, G, posFixed, 34, rows)
					local tag = ("%dx%d u%.2f"):format(v[1], v[2], v[3])
					t.log(("%s: %s scale %.3f canvas %dx%d chart %dx%d plot %d right %dx%d pos %d (rows %d) 14->%.1f px"):format(
						tag, c.mode, c.scale, c.w, c.h, b.chartW, b.chartH, b.plotH, b.rightW, b.rightH, b.posH, b.rowH, 14 * c.scale))
					t.eq(c.mode, v[5], tag .. " mode")
					t.assert(14 * c.scale >= v[6] - 1e-6, ("%s: a 14 caption is %.1f px"):format(tag, 14 * c.scale))
					t.assert(c.w >= TL.MIN_W, tag .. " canvas narrower than MIN_W")
					-- the top of the shell clears Roblox's topbar
					t.assert(c.shellY * c.scale >= v[4], ("%s: shell top %.0f px under the %d px topbar"):format(tag, c.shellY * c.scale, v[4]))
					-- the shell is on the screen
					t.assert((c.shellX + c.shellW) * c.scale <= v[1] + 1 and (c.shellY + c.shellH) * c.scale <= v[2] + 1, tag .. " shell off screen")
					-- the chart is the largest panel and the candles are usable
					t.assert(b.chartW * b.chartH >= b.rightW * b.rightH * (c.mode == "wide" and 0.95 or 0.75), tag .. " chart is not the largest element")
					t.assert(b.plotH >= 100, ("%s: candles only %d tall"):format(tag, b.plotH))
					-- positions fit where they go
					if b.posDocked then
						t.assert(b.bodyH > 0 and b.bodyY + b.bodyH + G + b.posH <= c.shellH - 2 * G + 1, tag .. " bands overflow the shell")
					else
						t.assert(b.posH <= b.chartH - G - 46 + 1, ("%s: positions %d do not fit over the chart %d"):format(tag, b.posH, b.chartH - G - 46))
					end
				end
			end,
		},
		{
			-- PHONE (2026-10-11): the landscape-phone path, with a notch and
			-- Roblox's buttons as the client passes them (UI/Screen)
			name = "the terminal on a phone: header in the strip, thumb-sized controls",
			run = function(t)
				local TL = layout()
				local G = t.Config.UI.GUTTER
				local rows = t.Config.MAX_OPEN_POSITIONS
				-- { w, h, topbar inset, notch, right edge of Roblox's buttons }
				for _, v in ipairs({ { 844, 390, 58, 47, 208 }, { 667, 375, 58, 47, 208 }, { 926, 428, 58, 47, 160 } }) do
					local c = TL.canvas(v[1], v[2], 1, v[3], { safeX = v[4], barL = v[5] })
					local b = TL.bands(c, G, 0, 34, rows)
					local tag = ("%dx%d"):format(v[1], v[2])
					local s = c.scale
					t.log(("%s: scale %.2f canvas %dx%d header from %d px, body from %d px, chart %dx%d, right %d, rows %d"):format(
						tag, s, c.w, c.h, (c.shellX + G + (c.hdrLeft or 0)) * s, (c.shellY + G + b.bodyY) * s, b.chartW, b.chartH, b.rightW, b.rowH))
					t.assert(c.phone == true, tag .. " is not on the phone path")
					t.assert(14 * s >= 11 - 1e-6, ("%s: a 14 caption is %.1f px"):format(tag, 14 * s))
					t.assert((c.touch or 0) * s >= 44 - 1e-6, tag .. " touch row under 44 px")
					-- the shell is inside the notches
					t.assert(c.shellX * s >= v[4] - 1 and (c.shellX + c.shellW) * s <= v[1] - v[4] + 1, tag .. " shell in the notch")
					-- the header starts right of Roblox's buttons, and ends in its strip
					t.assert((c.shellX + G + (c.hdrLeft or 0)) * s >= v[5], tag .. " header under Roblox's buttons")
					t.assert((c.shellY + G + (c.hdrH or 0)) * s <= v[3] + 1, tag .. " header taller than the strip")
					-- the body starts below the strip
					t.assert((c.shellY + G + b.bodyY) * s >= v[3], tag .. " body under the strip")
					-- the order funnel fits with room for the rail, and six chips are ~a thumb wide
					local orderH = TL.phoneOrderH(c.touch)
					t.assert(b.rightH >= orderH + G + 60, ("%s: right column %d < order %d + rail"):format(tag, b.rightH, orderH))
					local chip = (b.rightW - 2 * TL.PHONE_ORDER.pad) / 6 * s
					t.assert(chip >= 40, ("%s: leverage chips %.1f px wide"):format(tag, chip))
					t.assert(b.plotH >= 100, ("%s: candles only %d tall"):format(tag, b.plotH))
					t.assert(b.posH <= b.chartH - G - 56 + 1, ("%s: positions %d over a %d chart"):format(tag, b.posH, b.chartH))
					t.assert(b.rowH * s >= 40 * s - 1e-6, tag .. " position rows under PHONE_ROW_MIN")
				end
			end,
		},
		{
			-- MOBILE HUD v2 (2026-10-14): the approved layout (docs/mockups/
			-- mobile_hud/sheet.png §4). The client now passes `topBelow`
			-- (Roblox's buttons' bottom, 44, + 4) on every phone, so the panel
			-- starts UNDER the buttons instead of beside them. The test above
			-- still pins the 10-11 barL path, which TerminalLayout keeps.
			name = "MOBILE HUD v2: the terminal under Roblox's buttons, inside the notches",
			run = function(t)
				local TL = layout()
				local G = t.Config.UI.GUTTER
				local rows = t.Config.MAX_OPEN_POSITIONS
				-- { w, h, topbar inset, notch, home bar }
				for _, v in ipairs({ { 844, 390, 58, 47, 21 }, { 844, 390, 58, 47, 0 }, { 667, 375, 58, 0, 0 }, { 926, 428, 58, 47, 21 } }) do
					local c = TL.canvas(v[1], v[2], 1, v[3], { safeX = v[4], safeBottom = v[5], barL = 230, topBelow = 48 })
					local b = TL.bands(c, G, 0, 34, rows)
					local tag = ("%dx%d home %d"):format(v[1], v[2], v[5])
					local s = c.scale
					t.log(("%s: scale %.2f shell y %.0f px, header %.0f px tall, body %d logical, right %d, rows %d"):format(
						tag, s, c.shellY * s, (c.hdrH or 0) * s, b.bodyH, b.rightH, b.rowH))
					t.assert(c.phone == true, tag .. " is not on the phone path")
					t.assert(c.shellY * s >= 48 - 1e-6, tag .. " panel starts under y 48 (Roblox's buttons + 4)")
					t.eq(c.hdrLeft, 0, tag .. " header starts at the panel's left")
					t.assert((c.hdrH or 0) * s >= 44 - 1e-6, tag .. " header (CLOSE) under 44 px")
					t.assert(c.shellX * s >= v[4] - 1 and (c.shellX + c.shellW) * s <= v[1] - v[4] + 1, tag .. " panel in the notch")
					t.assert((c.shellY + c.shellH) * s <= v[2] - v[5] + 1, tag .. " panel on the home bar")
					t.assert((c.touch or 0) * s >= 44 - 1e-6, tag .. " touch row under 44 px")
					local orderH = TL.phoneOrderH(c.touch)
					t.assert(b.rightH >= orderH + G + 40, ("%s: right column %d < order %d + a rail row"):format(tag, b.rightH, orderH))
					local chip = (b.rightW - 2 * TL.PHONE_ORDER.pad) / 6 * s
					t.assert(chip >= 40, ("%s: leverage chips %.1f px wide"):format(tag, chip))
					t.assert(b.plotH >= 100, ("%s: candles only %d tall"):format(tag, b.plotH))
					t.assert(b.posH <= b.chartH - G - 56 + 1, ("%s: positions %d over a %d chart"):format(tag, b.posH, b.chartH))
					t.assert(b.rowH >= TL.PHONE_ROW_FLOOR, tag .. " position rows under PHONE_ROW_FLOOR")
				end
			end,
		},
		{
			-- ONE HUD (2026-10-14), the owner: the phone's MARKETS list showed
			-- "half of one option or 1/4 of it". At least 2.5 rows show, so the
			-- cut-off one says there is more, with every thumb row still 44.
			name = "ONE HUD: the phone's MARKETS list shows 2.5+ rows",
			run = function(t)
				local TL = layout()
				local G = t.Config.UI.GUTTER
				local rows = t.Config.MAX_OPEN_POSITIONS
				for _, v in ipairs({ { 844, 390, 47, 0 }, { 844, 390, 47, 21 }, { 667, 375, 0, 0 }, { 926, 428, 47, 21 } }) do
					local c = TL.canvas(v[1], v[2], 1, 58, { safeX = v[3], safeBottom = v[4], barL = 230, topBelow = 48 })
					local b = TL.bands(c, G, 0, 34, rows)
					local n = TL.phoneRailRows(b.rightH, c.touch)
					local tag = ("%dx%d home %d"):format(v[1], v[2], v[4])
					t.log(("%s: %.2f rows of MARKETS, order %d, right %d"):format(tag, n, TL.phoneOrderH(c.touch), b.rightH))
					t.assert(TL.railUp(c), tag .. " the list does not run up beside the header")
					t.assert(n >= 2.5, ("%s: only %.2f rows of MARKETS"):format(tag, n))
					t.assert(c.touch * c.scale >= 44 - 1e-6, tag .. " a thumb row under 44 px")
					t.assert(14 * c.scale >= 11 - 1e-6, tag .. " a 14 caption under 11 px")
				end
			end,
		},
	},
}
