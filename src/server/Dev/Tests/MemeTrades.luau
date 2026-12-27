--!nonstrict
--[[
	MemeTrades (2026-10-15) — DIAMOND HANDS and BUY THE DIP, measured on the
	real thing: the Bank before and after, the shocks the market was actually
	sent, the hand parts on the real character, the crisps on the real desk.

	  rows          both rows in Fortune's pools, quiet, tiered, weighted,
	                held by the director, deadpan; DIAMOND HANDS stays out of
	                the random pool while nobody holds anything
	  held          nobody sells: the bonus is booked exactly once, diamond
	                hands on the holder, off at the bell
	  sold          a liquidation does not count; a close does: no bonus,
	                paper hands on the seller, named; off at the bell
	  dip bounce    the dip is one shock, a long is a buyer (a short is not,
	                a second long is the same buyer), the bounce is one shock
	  dip slide     nobody buys: it keeps dipping, the intern ate it
	  dip odds      base + each buyer + luck, capped
	  crisps        the first buyer's desk gets a cloche, the lid comes up,
	                crisps on the desk top; gone at the bell (needs a player)
	  the bell      mid-window: no bonus, no second move
]]

local Players = game:GetService("Players")

local function mt(t) return t.needService("memeTrades") end

local function override(t, tbl, key, value)
	local was = tbl[key]
	tbl[key] = value
	t.cleanup(function() tbl[key] = was end)
end

local function recordShocks(t, m)
	local got = {}
	local orig = m.shockHandler
	m.shockHandler = function(assetId, fraction)
		table.insert(got, { asset = assetId, fraction = fraction })
	end
	t.cleanup(function() m.shockHandler = orig end)
	return got
end

local function rowOf(C, id)
	for _, e in ipairs(C.FORTUNE_EVENTS) do
		if e.id == id then return e end
	end
	return nil
end

local function hasBang(v, seen)
	seen = seen or {}
	if typeof(v) == "string" then return string.find(v, "!", 1, true) ~= nil end
	if typeof(v) ~= "table" or seen[v] then return false end
	seen[v] = true
	for _, x in pairs(v) do
		if hasBang(x, seen) then return true end
	end
	return false
end

local function sens(C, assetId)
	for _, a in ipairs(C.ASSETS) do
		if a.id == assetId then return math.max(tonumber(a.newsSensitivity) or 1, 0.05) end
	end
	return 1
end

local function fresh(t, m)
	t.startRun()
	m:_clearAll("test")
	local f = t.svc.fortune
	if f then
		local was, luck = f.bullRubbed, f.luckUntil
		f.bullRubbed = false
		f.luckUntil = 0
		t.cleanup(function() f.bullRubbed = was f.luckUntil = luck end)
	end
	t.cleanup(function() m:_clearAll("test") end)
end

-- the trader: the real player if there is one, else the run's first name
local function trader(t): string
	local p = t.player()
	if p then return p.Name end
	return (t.svc.round.roster or {})[1] or "Tester"
end

local function open(t, who, assetId, side, margin, lev)
	local trade = t.svc.trade
	local pos, err = trade:openPosition(who, assetId, side, margin or 1000, lev or 5)
	t.assert(pos, "could not open: " .. tostring(err))
	t.cleanup(function() if trade.open[pos.id] then trade:closePosition(pos.id) end end)
	return pos
end

local function sentSince(m, id, mark)
	local out = {}
	for _, e in ipairs(m.sent) do
		if e.at >= mark and e.id == "MEME_" .. id then table.insert(out, e) end
	end
	return out
end

local function paidSince(m, mark)
	local n, sum = 0, 0
	for _, e in ipairs(m.paid) do
		if e.at >= mark then n += 1 sum += e.amount end
	end
	return n, sum
end

local function hand(char)
	return char and (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm"))
end

return {
	suite = "MemeTrades",
	order = 61,
	tests = {
		{
			name = "rows: both in Fortune's pools, quiet, tiered, weighted, held by the director, deadpan",
			run = function(t)
				local C = t.Config
				local m = mt(t)
				local dh, dip = rowOf(C, "DIAMOND_HANDS"), rowOf(C, "BUY_THE_DIP")
				t.assert(dh and dip, "a row is missing from FORTUNE_EVENTS")
				t.eq(dh.good, true, "DIAMOND_HANDS is a blessing")
				t.eq(dip.good, false, "BUY_THE_DIP is two-sided: the curse pool")
				t.eq(dh.quiet, true, "DIAMOND_HANDS quiet")
				t.eq(dip.quiet, true, "BUY_THE_DIP quiet")
				t.eq(dip.source, "THE MARKET", "the dip telegraphs as a MARKETS push")
				t.eq(C.EVENT_TIERS.DIAMOND_HANDS, 0, "DIAMOND_HANDS tier")
				t.eq(C.EVENT_TIERS.BUY_THE_DIP, 1, "BUY_THE_DIP tier")
				t.assert(tonumber(dh.weight) and tonumber(dip.weight), "weights")
				t.assert(C.EVENT_DIRECTOR.SECONDS.DIAMOND_HANDS >= C.MEME_TRADES.DIAMOND_HANDS.SECONDS,
					"the director holds the floor for less than the window")
				t.assert(C.EVENT_DIRECTOR.SECONDS.BUY_THE_DIP >= C.MEME_TRADES.BUY_THE_DIP.WINDOW + C.MEME_TRADES.BUY_THE_DIP.RESOLVE,
					"the director holds the floor for less than the dip")
				t.assert(not hasBang(dh) and not hasBang(dip) and not hasBang(C.MEME_TRADES), "a ! in the copy")
				-- the random pool: DIAMOND HANDS needs somebody holding something
				fresh(t, m)
				local f = t.svc.fortune
				t.eq(f:_applicable(dh), false, "DIAMOND_HANDS rolls with nothing held")
				open(t, trader(t), C.ASSETS[1].id, 1)
				t.eq(f:_applicable(dh), true, "DIAMOND_HANDS refused with a position open")
			end,
		},
		{
			name = "held: nobody sells, the bonus is booked once, diamond hands on, off at the bell",
			timeout = 40,
			run = function(t)
				local m = mt(t)
				local C = t.Config
				fresh(t, m)
				override(t, C.MEME_TRADES.DIAMOND_HANDS, "SECONDS", 3)
				-- 2026-10-15 (Studio verify): a short window is under MIN_SECONDS (8) and was called off
				override(t, C.MEME_TRADES.DIAMOND_HANDS, "MIN_SECONDS", 1)
				local who = trader(t)
				open(t, who, C.ASSETS[1].id, 1)
				local plr = Players:FindFirstChild(who)
				local char = plr and plr.Character
				local h = hand(char)
				local mat0 = h and h.Material
				local bank = t.svc.bank
				local b0 = bank:balance()
				local mark = os.clock()
				local land = t.fortuneLand("DIAMOND_HANDS")
				t.eq(land.quiet, true, "the land is quiet")
				local rec = t.waitFor(function() return m.lastDiamond and m.lastDiamond.at >= mark and m.lastDiamond end, 3, "no window")
				t.assert(rec.holders[who], "the holder was not counted")
				t.eq(#sentSince(m, "DIAMOND_HANDS", mark), 1, "the push")
				t.waitFor(function() return rec.result ~= nil end, 8, "never resolved")
				t.eq(rec.result, "held", "the result")
				local bonus = m:diamondBonus()
				t.assert(bonus > 0, "no bonus to pay")
				t.eq(rec.paid, bonus, "paid")
				t.wait(1.5)
				local n, sum = paidSince(m, mark)
				t.eq(n, 1, "credits booked")
				t.eq(sum, bonus, "credited")
				t.eq(bank:balance() - b0, bonus, "the Bank moved by something else too")
				t.eq(#sentSince(m, "DIAMOND_HANDS_PAID", mark), 1, "the PAID push")
				for _, e in ipairs(m.sent) do t.assert(not hasBang(e.text) and not hasBang(e.blurb), "a ! in " .. e.id) end
				if h then
					t.eq(m:handsOf(who), "diamond", "the hands")
					t.eq(h.Material, Enum.Material.Glass, "the hand is not glass")
					t.assert(h:FindFirstChild("BS_DiamondGlint"), "no glint")
					t.bell()
					t.waitFor(function() return m:handsOf(who) == nil end, 3, "the hands stayed after the bell")
					t.eq(h.Material, mat0, "the hand's material did not come back")
					t.assert(not h:FindFirstChild("BS_DiamondGlint"), "the glint stayed")
				else
					t.log("no character: the hands were not checked")
				end
			end,
		},
		{
			name = "sold: a liquidation does not count, a close does; no bonus, paper hands on the seller",
			timeout = 40,
			run = function(t)
				local m = mt(t)
				local C = t.Config
				fresh(t, m)
				override(t, C.MEME_TRADES.DIAMOND_HANDS, "SECONDS", 4)
				-- 2026-10-15 (Studio verify): a short window is under MIN_SECONDS (8) and was called off
				override(t, C.MEME_TRADES.DIAMOND_HANDS, "MIN_SECONDS", 1)
				local who = trader(t)
				local trade = t.svc.trade
				local p1 = open(t, who, C.ASSETS[1].id, 1)
				local p2 = open(t, who, C.ASSETS[2].id, -1)
				local mark = os.clock()
				t.fortuneLand("DIAMOND_HANDS")
				local rec = t.waitFor(function() return m.lastDiamond and m.lastDiamond.at >= mark and m.lastDiamond end, 3, "no window")
				-- a liquidation, as Trade reports it (not a real one: that would
				-- start bullet time and the ragdoll on the tester)
				m:onTradeClosed({ position = p1, liquidated = true, net = -p1.margin })
				t.wait(0.4)
				t.assert(not rec.broken and not rec.sellers[who], "a liquidation counted as a sale")
				trade:closePosition(p2.id)                -- a sale
				t.waitFor(function() return rec.broken end, 2, "the sale did not break it")
				t.eq(rec.sellerOrder[1], who, "the seller")
				local sold = sentSince(m, "DIAMOND_HANDS_SOLD", mark)
				t.eq(#sold, 1, "the SOLD push")
				t.log(sold[1].text .. " / " .. sold[1].blurb)
				t.waitFor(function() return rec.result ~= nil end, 8, "never resolved")
				t.eq(rec.result, "sold", "the result")
				t.eq(rec.paid, 0, "paid with a seller")
				t.eq((paidSince(m, mark)), 0, "a credit was booked")
				local plr = Players:FindFirstChild(who)
				local h = hand(plr and plr.Character)
				if h then
					t.eq(m:handsOf(who), "paper", "the hands")
					local c0 = C.MEME_TRADES.DIAMOND_HANDS.PAPER.COLOUR
					t.assert((Vector3.new(h.Color.R, h.Color.G, h.Color.B) - Vector3.new(c0.R, c0.G, c0.B)).Magnitude < 0.02, "the hand is not paper white")
					t.bell()
					t.waitFor(function() return m:handsOf(who) == nil end, 3, "paper hands stayed after the bell")
					t.assert(not h:FindFirstChild("BS_PaperHand", true), "the sheet stayed")
				end
			end,
		},
		{
			name = "dip bounce: one dip, a long is a buyer (a short is not), one bounce",
			timeout = 30,
			run = function(t)
				local m = mt(t)
				local C = t.Config
				local B = C.MEME_TRADES.BUY_THE_DIP
				fresh(t, m)
				local shocks = recordShocks(t, m)
				override(t, B, "WINDOW", 2.5)
				override(t, B, "RESOLVE", 0.5)
				override(t, B, "BASE_CHANCE", 1)
				override(t, B, "MAX_CHANCE", 1)
				local mark = os.clock()
				t.fortuneLand("BUY_THE_DIP")
				local rec = t.waitFor(function() return m.lastDip and m.lastDip.at >= mark and m.lastDip end, 3, "no dip")
				t.eq(#shocks, 1, "the dip")
				t.eq(shocks[1].asset, rec.asset, "the dip's ticker")
				t.near(shocks[1].fraction, -B.DIP / sens(C, rec.asset), 1e-9, "the dip's size")
				t.eq(#sentSince(m, "BUY_THE_DIP", mark), 1, "the MARKETS push")
				local who = trader(t)
				open(t, who, rec.asset, -1)                -- a short is not a buyer
				open(t, who, rec.asset, 1)
				open(t, who, rec.asset, 1)                 -- the same buyer twice
				t.waitFor(function() return rec.buyerOrder[1] == who end, 2, "the long was not a buyer")
				t.waitFor(function() return rec.resolved end, 6, "never resolved")
				t.eq(#rec.buyerOrder, 1, "buyers")
				t.eq(rec.bounced, true, "at chance 1 it must bounce")
				t.wait(1)
				t.eq(#shocks, 2, "moves")
				t.near(shocks[2].fraction, B.BOUNCE / sens(C, rec.asset), 1e-9, "the bounce")
				t.eq(#sentSince(m, "BUY_THE_DIP_BOUNCE", mark), 1, "the bounce push")
				for _, e in ipairs(m.sent) do t.assert(not hasBang(e.text) and not hasBang(e.blurb), "a ! in " .. e.id) end
			end,
		},
		{
			name = "dip slide: nobody buys, it keeps dipping, the intern ate it",
			timeout = 30,
			run = function(t)
				local m = mt(t)
				local C = t.Config
				local B = C.MEME_TRADES.BUY_THE_DIP
				fresh(t, m)
				local shocks = recordShocks(t, m)
				override(t, B, "WINDOW", 1.5)
				override(t, B, "RESOLVE", 0.3)
				override(t, B, "BASE_CHANCE", 0)
				override(t, B, "PER_BUYER", 0)
				override(t, B, "LUCK", 0)
				local mark = os.clock()
				t.fortuneLand("BUY_THE_DIP")
				local rec = t.waitFor(function() return m.lastDip and m.lastDip.at >= mark and m.lastDip end, 3, "no dip")
				t.waitFor(function() return rec.resolved end, 5, "never resolved")
				t.eq(rec.bounced, false, "at chance 0 it bounced")
				t.eq(#rec.buyerOrder, 0, "buyers")
				t.eq(rec.delivery, nil, "crisps with no buyer")
				t.wait(0.5)
				t.eq(#shocks, 2, "moves")
				t.near(shocks[2].fraction, -B.SLIDE / sens(C, rec.asset), 1e-9, "the slide")
				t.eq(#sentSince(m, "BUY_THE_DIP_SLIDE", mark), 1, "the slide push")
				t.eq(#sentSince(m, "BUY_THE_DIP_EATEN", mark), 1, "the intern ate it")
			end,
		},
		{
			name = "dip odds: base, each buyer, luck, capped",
			run = function(t)
				local m = mt(t)
				local B = t.Config.MEME_TRADES.BUY_THE_DIP
				fresh(t, m)
				override(t, B, "BASE_CHANCE", 0.45)
				override(t, B, "PER_BUYER", 0.15)
				override(t, B, "LUCK", 0.15)
				override(t, B, "MAX_CHANCE", 0.85)
				t.near(m:dipChance(0), 0.45, 1e-9, "no buyers")
				t.near(m:dipChance(1), 0.60, 1e-9, "one buyer (solo)")
				t.near(m:dipChance(4), 0.85, 1e-9, "four buyers, capped")
				t.svc.fortune.bullRubbed = true
				t.near(m:dipChance(1), 0.75, 1e-9, "one buyer, the bull rubbed")
			end,
		},
		{
			name = "crisps: the first buyer's desk gets the cloche, the lid comes up, gone at the bell",
			slow = true,
			timeout = 90,
			run = function(t)
				local m = mt(t)
				local C = t.Config
				local B = C.MEME_TRADES.BUY_THE_DIP
				t.needService("setPieces")
				local plr = t.needCharacter()
				local lib = game:GetService("ServerStorage"):FindFirstChild("PropLibrary")
				if not (lib and lib:FindFirstChild(B.BAG)) then t.skip("PropLibrary has no " .. tostring(B.BAG)) end
				fresh(t, m)
				recordShocks(t, m)
				override(t, B, "WINDOW", 60)          -- the delivery, not the odds
				local mark = os.clock()
				t.fortuneLand("BUY_THE_DIP")
				local rec = t.waitFor(function() return m.lastDip and m.lastDip.at >= mark and m.lastDip end, 3, "no dip")
				open(t, plr.Name, rec.asset, 1)
				local d = t.waitFor(function() return rec.delivery end, 3, "no delivery")
				t.waitFor(function() return d.stage == "revealed" or d.stage == "done" or d.stage == "error" or d.stage == "no desk" end,
					60, "the delivery stalled at " .. tostring(d.stage))
				t.assert(d.stage ~= "error" and d.stage ~= "no desk", "the delivery: " .. tostring(d.stage))
				local bag = d.bag
				t.assert(bag and bag.Parent, "no crisps on the desk")
				local top = d.desk and d.desk:FindFirstChild("DSK_Top", true)
				if top then
					local bcf, bs = bag:GetBoundingBox()
					local gap = (bcf.Position.Y - bs.Y / 2) - (top.Position.Y + top.Size.Y / 2)
					t.log(("crisps %.2f x %.2f x %.2f, %.3f above the desk top"):format(bs.X, bs.Y, bs.Z, gap))
					t.assert(math.abs(gap) < 0.15, ("the crisps float or sink: %.3f"):format(gap))
				end
				-- 2026-10-15 (Studio verify): what stays of the cloche (napkin,
				-- cutlery) went under the cash counter; it must be clear of the desk's things
				if d.cloche and d.cloche.Parent then
					local op = OverlapParams.new()
					op.FilterType = Enum.RaycastFilterType.Exclude
					op.FilterDescendantsInstances = { d.cloche, bag, top, d.intern }
					local hits = {}
					for _, p in ipairs(d.cloche:GetDescendants()) do
						if p:IsA("BasePart") then
							for _, h in ipairs(workspace:GetPartsInPart(p, op)) do
								if h.Transparency < 0.95 then table.insert(hits, p.Name .. "/" .. h.Name) end
							end
						end
					end
					t.log(("the place setting (%s spot): %s"):format(tostring(d.spot), if #hits == 0 then "clear" else table.concat(hits, "; ")))
					t.eq(#hits, 0, "the place setting is inside " .. tostring(hits[1]))
				end
				t.eq(#sentSince(m, "BUY_THE_DIP_DELIVERED", mark), 1, "the delivery message")
				t.bell()
				t.waitFor(function() return bag.Parent == nil end, 3, "the crisps stayed after the bell")
				t.assert(not (d.intern and d.intern.Parent), "the intern stayed after the bell")
			end,
		},
		{
			name = "the bell mid-window: no bonus, no second move",
			timeout = 30,
			run = function(t)
				local m = mt(t)
				local C = t.Config
				fresh(t, m)
				local shocks = recordShocks(t, m)
				override(t, C.MEME_TRADES.DIAMOND_HANDS, "SECONDS", 3)
				-- 2026-10-15 (Studio verify): a short window is under MIN_SECONDS (8) and was called off
				override(t, C.MEME_TRADES.DIAMOND_HANDS, "MIN_SECONDS", 1)
				override(t, C.MEME_TRADES.BUY_THE_DIP, "WINDOW", 1.5)
				override(t, C.MEME_TRADES.BUY_THE_DIP, "RESOLVE", 0.5)
				open(t, trader(t), C.ASSETS[1].id, 1)
				local mark = os.clock()
				t.fortuneLand("DIAMOND_HANDS")
				local rec = t.waitFor(function() return m.lastDiamond and m.lastDiamond.at >= mark and m.lastDiamond end, 3, "no window")
				t.bell()
				t.wait(4)
				t.eq(rec.paid, 0, "paid after the bell")
				t.eq((paidSince(m, mark)), 0, "a credit after the bell")
				fresh(t, m)
				local mark2 = os.clock()
				t.fortuneLand("BUY_THE_DIP")
				local dip = t.waitFor(function() return m.lastDip and m.lastDip.at >= mark2 and m.lastDip end, 3, "no dip")
				t.bell()
				t.wait(3)
				t.eq(dip.resolved, false, "resolved after the bell")
				t.eq(#shocks, 1, "a move after the bell")
			end,
		},
	},
}
