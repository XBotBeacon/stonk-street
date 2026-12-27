--!nonstrict
--[[
	Monetization — M1 (2026-10-05): the things people buy.

	Most tests build their OWN Purchases and MoneyMoments over a fake Save,
	a fake MarketplaceService, fake players, a fake round and fake set
	pieces, with a counter for a clock, and never call `start()`: the live
	ProcessReceipt is never replaced, nothing is written, no Robux is
	involved. The fake rows carry real-looking ids but the REAL skus, so
	Config.PURCHASES.DELIVERS is exercised as it will be when the ids land.
	The last few touch the live server (Studio): the bell stand, the rain's
	points over the real desks, Gold Flex lending a gun to the real player,
	THE DESK MOVES on the real player.

	The same logic runs without Roblox in tools/moneyrules_check.luau,
	tools/monetization_check.luau and tools/emote_fk_check.luau.

	    hook:Invoke("tests", "start", "Monetization")
]]

local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GRANTED = Enum.ProductPurchaseDecision.PurchaseGranted
local NOT_YET = Enum.ProductPurchaseDecision.NotProcessedYet

local FIVE = { "PASS_FLOOR_BOSS", "PASS_WARDROBE", "PASS_GOLD_FLEX", "PASS_CHANT", "PASS_LOADOUT" }
local EXEC_ID, RAIN_ID, BAND_ID, BELL_ID, BOSS_ID = 3330001, 3330002, 3330003, 3330004, 3330005

local function Services() return ServerScriptService.Server.Services end
local function MoneyRules() return require(ReplicatedStorage.Shared.MoneyRules) end

local function fakeRows()
	return {
		{ id = BOSS_ID, sku = "PASS_FLOOR_BOSS", kind = "pass", price = 299, name = "Boss", desc = "x" },
		{ id = 0, sku = "PASS_WARDROBE", kind = "pass", price = 199, name = "Wardrobe", desc = "x" },
		{ id = 0, sku = "PASS_GOLD_FLEX", kind = "pass", price = 149, name = "Gold", desc = "x", lends = { "MONEY_GUN" } },
		{ id = 0, sku = "PASS_CHANT", kind = "pass", price = 149, name = "Chant", desc = "x" },
		{ id = 0, sku = "PASS_LOADOUT", kind = "pass", price = 99, name = "Loadout", desc = "x" },
		{ id = 0, sku = "PASS_DESK_MOVES", kind = "pass", price = 99, name = "Desk Moves", desc = "x" },
		{ id = EXEC_ID, sku = "BUNDLE_EXECUTIVE", kind = "pass", price = 699, name = "Exec", desc = "x",
		  includes = FIVE, showMaxOwned = 1 },
		{ id = RAIN_ID, sku = "PROD_RAIN", kind = "product", price = 99, name = "Rain", desc = "x" },
		{ id = BAND_ID, sku = "PROD_BAND", kind = "product", price = 149, name = "Band", desc = "x" },
		{ id = BELL_ID, sku = "PROD_BELL", kind = "product", price = 49, name = "Bell", desc = "x" },
	}
end

local function fakePlayer(userId)
	return { UserId = userId, Name = "Fake" .. userId, DisplayName = "Fakey" .. userId, Parent = true }
end

local function fakeSave()
	local s = { profiles = {}, receipts = {}, settings = {} }
	function s:get(plr) return self.profiles[plr.UserId] end
	function s:hasReceipt(plr, pid) return (self.receipts[plr.UserId] or {})[pid] ~= nil end
	function s:recordReceipt(plr, pid)
		if not self.profiles[plr.UserId] then return false end
		self.receipts[plr.UserId] = self.receipts[plr.UserId] or {}
		self.receipts[plr.UserId][pid] = true
		return true
	end
	function s:commit(_plr) return true end
	function s:setSetting(plr, key, v)
		local p = self.profiles[plr.UserId]
		if p then p.settings = p.settings or {}; p.settings[key] = v end
		return true, "OK"
	end
	return s
end

local function fakeMarket(owned)
	return { UserOwnsGamePassAsync = function(_, _u, passId) return owned[passId] == true end }
end

-- One Purchases over fakes.
local function buildPurchases(owned, here)
	local Purchases = require(Services().Purchases)
	local save = fakeSave()
	local world = { now = 0 }
	local p = Purchases.new({
		save = save, market = fakeMarket(owned or {}),
		players = { GetPlayerByUserId = function(_, id) return here[id] end },
		rows = fakeRows(),
		wait = function(s) world.now += (s or 0.03) end,
		clock = function() return world.now end,
		isStudio = function() return true end,
	})
	return p, save, world
end

-- One MoneyMoments over fakes, its deliveries counted instead of run.
local function buildMoments(p, save, opts)
	local MoneyMoments = require(Services().MoneyMoments)
	local w = { t = 0, banners = {}, runs = { RAIN = 0, BAND = 0, BELL = 0 } }
	local round = opts.round or { timeLeft = 300, isTrading = function() return true end }
	local sp = if opts.noSetPieces then nil else {
		band = nil,
		chimpBand = function(self) w.runs.BAND += 1; self.band = { done = false } end,
	}
	local mm = MoneyMoments.new({
		purchases = p, save = save, round = round, setPieces = sp,
		clock = function() return w.t end,
		banner = function(x) table.insert(w.banners, x) end,
		fx = function() end, sound = function() end,
		players = function() return opts.players or {} end,
	})
	mm._rain = function() w.runs.RAIN += 1 end
	mm._ring = function() w.runs.BELL += 1 end
	mm.stand = { Parent = true }
	for sku in pairs(MoneyMoments.KIND_OF_SKU) do
		p:setProductHandler(sku, function(plr) return mm:onProduct(plr, sku) end)
	end
	w.round, w.sp = round, sp
	return mm, w
end

local function receipt(plr, productId, pid)
	return { PurchaseId = pid, PlayerId = plr.UserId, ProductId = productId }
end

return {
	suite = "Monetization",
	order = 96,
	tests = {
		{
			name = "the five new rows are id 0, deliver, say what they give, and pass the compliance rules",
			run = function(t)
				local C = t.Config
				for _, sku in ipairs({ "PASS_DESK_MOVES", "BUNDLE_EXECUTIVE", "PROD_RAIN", "PROD_BAND", "PROD_BELL" }) do
					local r = C.robuxBySku(sku)
					t.assert(r ~= nil, sku .. " is in Config.ROBUX")
					t.eq(r.id, 0, sku .. " id (the owner creates it)")
					t.eq(C.robuxDelivers(sku), true, sku .. " DELIVERS")
					t.assert(typeof(r.desc) == "string" and #r.desc > 20, sku .. " says what it gives")
					t.assert(not string.find(r.desc, "!", 1, true) and not string.find(r.note or "", "!", 1, true),
						sku .. ": no exclamation marks")
					t.eq(C.robuxOnSale(r), false, sku .. " is not on sale while its id is 0")
					t.assert(r.cash == nil and r.multiplier == nil, sku .. " sells no Cash")
					if r.kind == "product" then t.assert(r.contents == nil and r.includes == nil, sku .. " is consumable") end
				end
				-- prices are Config's (OCT6 PRICES in ConfigLate); the test checks their shape
				for _, r in ipairs(C.ROBUX) do
					t.assert(typeof(r.price) == "number" and r.price >= 1 and r.price == math.floor(r.price),
						tostring(r.sku) .. " has a whole Robux price")
				end
				t.eq(C.robuxBySku("BUNDLE_SIGNING_BONUS").price, 49, "THE SIGNING BONUS 49 (her decision, 2026-10-06)")
				local ex = C.robuxBySku("BUNDLE_EXECUTIVE")
				local sum, dearest = 0, 0
				for _, s in ipairs(ex.includes) do
					local p = C.robuxBySku(s).price
					sum += p
					dearest = math.max(dearest, p)
				end
				t.assert(sum > ex.price, "the bundle is a genuine saving")
				t.assert(sum - dearest > ex.price, "still a saving for an owner of the dearest one (showMaxOwned = 1)")
				t.assert(string.find(ex.note or "", tostring(sum), 1, true) ~= nil,
					"the note's total is the real sum of the five (" .. sum .. ")")
				-- the ownership switch still turns on with the original six only
				t.eq(C.robuxBySku("PASS_DESK_MOVES").switch, false, "DESK MOVES does not hold the switch back")
				t.eq(C.robuxBySku("BUNDLE_EXECUTIVE").switch, false, "the bundle does not hold the switch back")
			end,
		},
		{
			name = "GOLD FLEX includes the money gun, and says so",
			run = function(t)
				local r = t.Config.robuxBySku("PASS_GOLD_FLEX")
				t.assert(typeof(r.lends) == "table" and table.find(r.lends, "MONEY_GUN") ~= nil, "Gold Flex lends MONEY_GUN")
				t.assert(string.find(string.lower(r.desc), "money gun", 1, true) ~= nil, "the description names the gun")
				t.assert(string.find(string.lower(r.desc), "while you own", 1, true) ~= nil, "and says it is the pass's")
			end,
		},
		{
			name = "THE EXECUTIVE PACKAGE owns and delivers all five passes",
			run = function(t)
				local a = fakePlayer(9100001)
				local p = buildPurchases({ [EXEC_ID] = true }, { [a.UserId] = a })
				p:ownedSkus(a)
				for _, s in ipairs(FIVE) do
					t.eq(p:ownsPassCached(a, s), true, s .. " owned through the bundle")
				end
				t.eq(p:ownsPass(a, "PASS_CHANT"), true, "ownsPass (yielding) through the bundle, chant id 0")
				t.eq(p:ownsPassCached(a, "PASS_DESK_MOVES"), false, "THE DESK MOVES is not in it")
				local got = {}
				p:setPassHandler(function() end)
				p:addPassListener(function(_, sku) got[sku] = true end)
				p:_deliverPasses(a, "BUNDLE_EXECUTIVE")
				for _, s in ipairs(FIVE) do t.eq(got[s], true, "delivered " .. s) end
				t.eq(p:_state(a).owned.PASS_LOADOUT, true, "the shop sees LOADOUT owned")

				local b = fakePlayer(9100002)
				local p2 = buildPurchases({ [BOSS_ID] = true }, { [b.UserId] = b })
				p2:ownedSkus(b)
				t.eq(p2:ownsPassCached(b, "PASS_FLOOR_BOSS"), true, "a single pass still works on its own")
				t.eq(p2:ownsPassCached(b, "PASS_CHANT"), false, "and owns nothing else")
			end,
		},
		{
			name = "the bundle is shown only to players owning at most one pass",
			run = function(t)
				local R = MoneyRules()
				local rows = t.Config.ROBUX
				local exec = t.Config.robuxBySku("BUNDLE_EXECUTIVE")
				t.eq(R.bundleShown(exec, {}, rows), true, "owns nothing")
				t.eq(R.bundleShown(exec, { PASS_CHANT = true }, rows), true, "owns one")
				t.eq(R.bundleShown(exec, { PASS_CHANT = true, PASS_WARDROBE = true }, rows), false, "owns two: hidden")
				t.eq(R.bundleShown(exec, { BUNDLE_SIGNING_BONUS = true, PASS_CHANT = true }, rows), true,
					"the Signing Bonus does not count")
				local all = { BUNDLE_EXECUTIVE = true }
				for _, s in ipairs(FIVE) do all[s] = true end
				t.eq(R.bundleShown(exec, all, rows), true, "its owner still sees it (OWNED)")
			end,
		},
		{
			name = "the menu shop puts the Signing Bonus first",
			run = function(t)
				local order = MoneyRules().shopOrder(t.Config.ROBUX, t.Config.ROBUX_SHOP_ORDER)
				t.eq(order.BUNDLE_SIGNING_BONUS, 1, "Signing Bonus position")
				t.eq(order.PASS_FLOOR_BOSS, 2, "Floor Boss position")
				local seen = {}
				for _, n in pairs(order) do
					t.assert(not seen[n], "two rows share position " .. n)
					seen[n] = true
				end
			end,
		},
		{
			name = "a moment's receipt is granted once, and the second purchase queues",
			run = function(t)
				local a, b = fakePlayer(9200001), fakePlayer(9200002)
				local here = { [a.UserId] = a, [b.UserId] = b }
				local p, save = buildPurchases({}, here)
				save.profiles[a.UserId] = { settings = {} }
				save.profiles[b.UserId] = { settings = {} }
				local mm, w = buildMoments(p, save, {})
				t.eq(p:processReceipt(receipt(a, RAIN_ID, "M-1")), GRANTED, "MAKE IT RAIN granted")
				t.eq(w.runs.RAIN, 1, "it rains at once on a clear floor")
				t.eq(w.banners[1] and w.banners[1].by, "COURTESY OF FAKEY" .. a.UserId, "the banner names the buyer")
				t.eq(w.banners[1] and w.banners[1].who, a.Name, "keyed on Player.Name")
				t.eq(p:processReceipt(receipt(a, RAIN_ID, "M-1")), GRANTED, "the re-delivered receipt")
				t.eq(w.runs.RAIN, 1, "does not rain twice")
				t.eq(p:processReceipt(receipt(b, RAIN_ID, "M-2")), GRANTED, "a second rain")
				t.eq(w.runs.RAIN, 1, "waits for the first")
				t.eq(mm:waiting(), 2, "one running, one waiting")
				t.eq(save.profiles[a.UserId].settings.offerSeen, 1, "a purchase sets offerSeen (no card after this)")
				w.t = 20; mm:step()
				w.t = 64.9; mm:step()
				t.eq(w.runs.RAIN, 1, "still in the 45 s gap at 64.9 s")
				w.t = 65; mm:step()
				t.eq(w.runs.RAIN, 2, "the second rain at 65 s")
			end,
		},
		{
			name = "nothing starts in the last 15 s before the bell; trading is never frozen by a moment",
			run = function(t)
				local a = fakePlayer(9300001)
				local p, save = buildPurchases({}, { [a.UserId] = a })
				save.profiles[a.UserId] = { settings = {} }
				local round = { timeLeft = 30, isTrading = function() return true end, frozen = false }
				local mm, w = buildMoments(p, save, { round = round })
				t.eq(p:processReceipt(receipt(a, BAND_ID, "B-1")), GRANTED, "THE BAND granted 30 s before the bell")
				t.eq(w.runs.BAND, 0, "a 25 s band does not start 30 s before the bell")
				round.timeLeft = 300
				round.isTrading = function() return false end   -- the next phase
				mm:step()
				t.eq(w.runs.BAND, 1, "it starts once the bell has gone")
				t.eq(round.frozen, false, "nothing touched the round")
				-- the bell is short: it fits where the band does not
				w.sp.band.done = true
				w.t = 100; mm:step()
				w.t = 200; mm:step()
				round.isTrading = function() return true end
				round.timeLeft = 19
				t.eq(p:processReceipt(receipt(a, BELL_ID, "BL-1")), GRANTED, "RING THE BELL granted 19 s before the bell")
				t.eq(w.runs.BELL, 1, "a 3 s bell fits 19 s before the bell")
			end,
		},
		{
			name = "with nothing to deliver it, a moment is left for later, never taken",
			run = function(t)
				local a = fakePlayer(9400001)
				local p, save = buildPurchases({}, { [a.UserId] = a })
				save.profiles[a.UserId] = { settings = {} }
				local mm = buildMoments(p, save, { noSetPieces = true })
				mm.stand = nil
				t.eq(p:processReceipt(receipt(a, BAND_ID, "N-1")), NOT_YET, "no SetPieces: THE BAND")
				t.eq(p:processReceipt(receipt(a, BELL_ID, "N-2")), NOT_YET, "no stand: RING THE BELL")
				t.eq(save:hasReceipt(a, "N-1"), false, "no receipt recorded")
			end,
		},
		{
			name = "the first-purchase card: once, in SHOP, never to a buyer",
			run = function(t)
				local a, b = fakePlayer(9500001), fakePlayer(9500002)
				local p, save = buildPurchases({ [BOSS_ID] = true }, { [a.UserId] = a, [b.UserId] = b })
				save.profiles[a.UserId] = { settings = { offerSeen = 0 } }
				save.profiles[b.UserId] = { settings = { offerSeen = 0 } }
				p:ownedSkus(b)   -- b owns THE FLOOR BOSS
				local mm = buildMoments(p, save, { players = { a, b } })
				local R = MoneyRules()
				local sa = mm:offerState(a, "SHOP")
				sa.onSale = true   -- the bundle's id is 0 in the real Config
				t.eq(R.offerDue(sa), true, "a new player in SHOP")
				local sb = mm:offerState(b, "SHOP")
				sb.onSale = true
				t.eq(R.offerDue(sb), false, "a pass owner never sees it")
				sa.phase = "TRADING"
				t.eq(R.offerDue(sa), false, "never mid-trading")
				save.profiles[a.UserId].settings.offerSeen = 1
				local sa2 = mm:offerState(a, "SHOP")
				sa2.onSale = true
				t.eq(R.offerDue(sa2), false, "never again once seen (the Save flag)")
			end,
		},
		{
			name = "RobuxPrice reads the live price, and falls back to Config",
			run = function(t)
				local RobuxPrice = require(ReplicatedStorage.Shared.RobuxPrice)
				RobuxPrice._reset()
				local asked = 0
				RobuxPrice._ask = function(_id, _it) asked += 1 return { PriceInRobux = 79 } end
				t.cleanup(function() RobuxPrice._ask = nil RobuxPrice._reset() end)
				local zero = { id = 0, kind = "pass", sku = "X", price = 149 }
				t.eq(RobuxPrice.get(zero), 149, "id 0: Config's price, no web call")
				t.eq(asked, 0, "no ask for id 0")
				local live = { id = 123, kind = "product", sku = "Y", price = 99 }
				t.eq(RobuxPrice.fetch(live), 79, "fetch returns the live (regional) price")
				t.eq(RobuxPrice.get(live), 79, "get returns it from the cache")
				RobuxPrice._ask = function() error("HTTP 500 (fake)") end
				RobuxPrice._reset()
				t.eq(RobuxPrice.fetch(live), nil, "a failed fetch says nothing")
				t.eq(RobuxPrice.get(live), 99, "and the card shows Config's price")
			end,
		},
		-- ── live (Studio) ─────────────────────────────────────────────
		{
			name = "LIVE: the bell stand stands by the lift, on the floor, in nobody's way",
			run = function(t)
				t.needStudio()
				local mm = t.needService("moneyMoments")
				local stand = mm.stand
				t.assert(stand and stand.Parent, "the stand was built at boot")
				local plinth = stand:FindFirstChild("BEL_Plinth")
				t.assert(plinth, "BEL_Plinth")
				local op = OverlapParams.new()
				op.FilterType = Enum.RaycastFilterType.Exclude
				-- 2026-10-11 (night verify): not the players either; in the full
				-- suite an earlier scene leaves the tester by the lift, and the
				-- check is about the level, not where somebody is standing
				local skip: { Instance } = { stand }
				for _, p in ipairs(game:GetService("Players"):GetPlayers()) do
					if p.Character then table.insert(skip, p.Character) end
				end
				op.FilterDescendantsInstances = skip
				local hits = workspace:GetPartBoundsInBox(plinth.CFrame * CFrame.new(0, 2.6, 0), Vector3.new(2.4, 5, 2.4), op)
				local blockers = {}
				for _, h in ipairs(hits) do
					if h.CanCollide and h.Transparency < 0.95 then table.insert(blockers, h:GetFullName()) end
				end
				t.eq(#blockers, 0, "nothing solid inside the stand: " .. table.concat(blockers, ", "))
				local params = RaycastParams.new()
				params.FilterType = Enum.RaycastFilterType.Exclude
				params.FilterDescendantsInstances = { stand }
				local floor = workspace:Raycast(plinth.Position, Vector3.new(0, -10, 0), params)
				t.assert(floor, "there is a floor under the plinth")
				t.near(plinth.Position.Y - plinth.Size.Y / 2, floor.Position.Y, 0.15, "the plinth sits on the floor")
				local sp = t.svc.setPieces
				if sp and sp.liftOut then
					local d = (Vector3.new(plinth.Position.X, 0, plinth.Position.Z) - sp.liftOut).Magnitude
					t.assert(d < 16, ("the stand is by the lift (%.1f studs from its mouth)"):format(d))
					t.assert(d > 3, "and not in the lift's mouth")
				end
				t.log(mm:describe())
			end,
		},
		{
			name = "LIVE: MAKE IT RAIN starts over every desk, under the ceiling",
			run = function(t)
				t.needStudio()
				local mm = t.needService("moneyMoments")
				local pts = mm:rainPoints()
				local desks = 0
				for _, d in ipairs(workspace:GetDescendants()) do
					if d:IsA("Model") and d.Name:match("^TraderStation_") then desks += 1 end
				end
				t.assert(#pts >= desks and desks > 0, ("%d points for %d desks"):format(#pts, desks))
				local params = RaycastParams.new()
				for i, p in ipairs(pts) do
					local up = workspace:Raycast(p, Vector3.new(0, 0.5, 0), params)
					t.assert(up == nil, ("point %d is not inside the ceiling"):format(i))
				end
			end,
		},
		{
			name = "LIVE: GOLD FLEX alone puts a gold money gun in the player's backpack",
			run = function(t)
				t.needStudio()
				local plr = t.needCharacter()
				local pu = t.needService("purchases")
				t.needService("passes")
				t.cleanup(function() pu:devGrantPass(plr, "PASS_GOLD_FLEX", false) end)
				pu:devGrantPass(plr, "PASS_GOLD_FLEX", true)
				local gun = t.waitFor(function()
					for _, where in ipairs({ plr:FindFirstChildOfClass("Backpack"), plr.Character }) do
						if where then
							for _, c in ipairs(where:GetChildren()) do
								if c:IsA("Tool") and c:GetAttribute("BSCosmetic") == "MONEY_GUN" then return c end
							end
						end
					end
					return nil
				end, 3, "no money gun after the Gold Flex grant")
				t.eq(gun:GetAttribute("BSGoldFlex"), true, "the lent gun is gold")
			end,
		},
		{
			name = "LIVE: THE DESK MOVES — the pad lists eight with both passes, and each one plays",
			run = function(t)
				t.needStudio()
				local plr = t.needCharacter()
				local pu = t.needService("purchases")
				local mech = t.needService("mechanics")
				t.cleanup(function()
					pu:devGrantPass(plr, "PASS_DESK_MOVES", false)
					mech:devGrantChant(plr, false)
				end)
				t.eq(#mech:_emoteList(plr) >= 0, true, "list builds")
				pu:devGrantPass(plr, "PASS_DESK_MOVES", true)
				local list = mech:_emoteList(plr)
				local has = {}
				for _, e in ipairs(list) do has[e.id] = true end
				for _, id in ipairs({ "SLOW_CLAP", "PHONE_SELL", "DESK_LEAN", "FINGER_GUNS" }) do
					t.eq(has[id], true, id .. " in the pad")
				end
				mech:devGrantChant(plr, true)
				t.eq(#mech:_emoteList(plr), 8, "with THE CHANT as well: eight")
				for _, id in ipairs({ "SLOW_CLAP", "PHONE_SELL", "DESK_LEAN", "FINGER_GUNS" }) do
					local ok, msg = mech:emote(plr, id)
					t.eq(ok, true, id .. " plays: " .. tostring(msg))
					t.wait(0.4)
				end
				pu:devGrantPass(plr, "PASS_DESK_MOVES", false)
				local ok2 = mech:emote(plr, "SLOW_CLAP")
				t.eq(ok2, false, "without the pass it is refused")
			end,
		},
	},
}
