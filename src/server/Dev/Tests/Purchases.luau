--!nonstrict
--[[
	Purchases — the receipt handler and pass ownership, with nothing real.

	Every test builds its OWN Purchases with a fake Save, a fake
	MarketplaceService, fake players and fake rows, and never calls
	`start()`: the live ProcessReceipt is never replaced, no DataStore is
	written, no Robux is involved and no web call is made. Time is a counter
	and waiting is free, so the whole suite runs in well under a second.

	The fake rows have real-looking ids (the real Config.ROBUX ids are all 0)
	but the REAL skus, so Config.robuxOnSale and Config.PURCHASES.DELIVERS are
	exercised exactly as they will be on the day the ids land.

	Two tests at the end touch the live server: the compliance asserts on the
	real Config, and the two Interactables deliveries on the real player.
]]

local GRANTED = Enum.ProductPurchaseDecision.PurchaseGranted
local NOT_YET = Enum.ProductPurchaseDecision.NotProcessedYet

local SNACK_ID, ROUND_ID, BUNDLE_ID, WARDROBE_ID = 1110001, 1110002, 2220001, 2220002

local function fakeRows(C)
	local bundle = C.robuxBySku("BUNDLE_SIGNING_BONUS")
	return {
		{ id = SNACK_ID, sku = "PROD_SNACK", kind = "product", price = 25, name = "A Snack", desc = "x" },
		{ id = ROUND_ID, sku = "PROD_ROUND", kind = "product", price = 75, name = "A Round", desc = "x" },
		{ id = BUNDLE_ID, sku = "BUNDLE_SIGNING_BONUS", kind = "pass", price = 149, name = "Bundle", desc = "x",
		  contents = bundle and bundle.contents or { "SUIT_NAVY", "SHADES", "FERN" } },
		-- an id, but the content is not built: must never be on sale. (It was
		-- PASS_WARDROBE until 2026-10-04, when the wardrobe was built and its
		-- DELIVERS flipped; a sku with no DELIVERS entry plays the part now.)
		{ id = WARDROBE_ID, sku = "PASS_NOT_BUILT", kind = "pass", price = 199, name = "Not built", desc = "x" },
		-- no id at all
		{ id = 0, sku = "PASS_CHANT", kind = "pass", price = 149, name = "Chant", desc = "x" },
	}
end

local function fakePlayer(userId)
	return { UserId = userId, Name = "Fake" .. userId, DisplayName = "Fake", Parent = true }
end

local function fakeSave()
	local s = { profiles = {}, receipts = {}, commits = 0, failCommit = false, order = {} }
	function s:get(plr) return self.profiles[plr.UserId] end
	function s:hasReceipt(plr, pid)
		local r = self.receipts[plr.UserId]
		return r ~= nil and r[pid] ~= nil
	end
	function s:recordReceipt(plr, pid)
		if not self.profiles[plr.UserId] then return false end
		self.receipts[plr.UserId] = self.receipts[plr.UserId] or {}
		self.receipts[plr.UserId][pid] = true
		table.insert(self.order, "record")
		return true
	end
	function s:commit(_plr)
		self.commits += 1
		table.insert(self.order, "commit")
		return not self.failCommit
	end
	return s
end

local function fakeMarket()
	local m = { calls = 0, owned = {}, failTimes = 0 }
	function m:UserOwnsGamePassAsync(_userId, passId)
		self.calls += 1
		if self.failTimes > 0 then
			self.failTimes -= 1
			error("HTTP 500 (fake)")
		end
		return self.owned[passId] == true
	end
	return m
end

-- One Purchases over fakes. Returns (purchases, save, market, plr, world).
local function build(t)
	local Purchases = require(game:GetService("ServerScriptService").Server.Services.Purchases)
	local save, market = fakeSave(), fakeMarket()
	local plr = fakePlayer(9000001)
	local here = { [plr.UserId] = plr }
	local world = { now = 0, granted = 0, grantedTo = {} }
	local p = Purchases.new({
		save = save,
		market = market,
		players = { GetPlayerByUserId = function(_, id) return here[id] end },
		rows = fakeRows(t.Config),
		wait = function(s) world.now += (s or 0.03) end,
		clock = function() return world.now end,
	})
	local function grant(who, receipt, row)
		-- the PurchaseId must NOT be recorded yet when the grant runs
		world.recordedBeforeGrant = save:hasReceipt(who, receipt.PurchaseId)
		table.insert(save.order, "grant")
		world.granted += 1
		table.insert(world.grantedTo, row.sku)
		return true
	end
	p:setProductHandler("PROD_SNACK", grant)
	p:setProductHandler("PROD_ROUND", grant)
	world.here = here
	return p, save, market, plr, world
end

local function receipt(plr, productId, pid)
	return { PurchaseId = pid, PlayerId = plr.UserId, ProductId = productId, CurrencySpent = 25 }
end

return {
	suite = "Purchases",
	order = 95,
	tests = {
		{
			name = "SHOWROOM (2026-10-21): every display item is a real cosmetic; TRY ON is a loan (never saved), BUY is Cash",
			run = function(t)
				local Showroom = require(game:GetService("ServerScriptService").Server.Services.Showroom)
				t.eq(Showroom.tryMode("wrist"), "wear", "a watch is worn")
				t.eq(Showroom.tryMode("shelf"), "desk", "a humidor goes on the desk")
				t.eq(Showroom.tryMode("tool"), "hold", "the cigar is held")
				t.eq(Showroom.tryMode("stunt"), nil, "a stunt is not tried on")
				local SR = t.Config.SHOWROOM
				t.assert(typeof(SR) == "table" and typeof(SR.DISPLAYS) == "table", "no Config.SHOWROOM.DISPLAYS")
				for _, d in ipairs(SR.DISPLAYS) do
					for _, id in ipairs(d.items) do
						local it = Showroom.findItem(id)
						t.assert(it, "not a cosmetic: " .. tostring(id))
						t.eq(it.pass, nil, id .. " is a Robux item (the showroom sells for Cash)")
					end
				end
				local sr = t.svc and t.svc.showroom
				if not sr or #sr.displays == 0 then t.skip("no showroom displays in this place (map props missing?)") end
				local plr, char, root = t.needCharacter()
				local home = root.CFrame
				local save = t.needService("save")
				local w = t.needService("wardrobe")
				t.cleanup(function()
					sr:untry(plr, true)
					if root.Parent then root.CFrame = home end
				end)
				local rec
				for _, r in ipairs(sr.displays) do
					t.eq(r.prompt.KeyboardKeyCode, Enum.KeyCode.G, r.def.model .. " prompt key")
					-- (2026-10-22): OnePerButton on a keyboard (one G, one card), AlwaysShow on touch via PromptStyle
					t.eq(r.prompt.Exclusivity, Enum.ProximityPromptExclusivity.OnePerButton, r.def.model .. " is one per G on a keyboard")
					t.eq(r.prompt:GetAttribute("BSTouchAlways"), true, r.def.model .. " shows on touch (BSTouchAlways)")
					for _, id in ipairs(r.items) do
						if Showroom.tryMode((Showroom.findItem(id) or {}).kind) == "wear" and not save:ownsCosmetic(plr, id) then
							rec = { r = r, id = id }
						end
					end
				end
				if not rec then t.skip("every wearable on display is already owned") end
				-- from far away: refused
				root.CFrame = rec.r.host.CFrame + Vector3.new(0, 0, 60)
				task.wait(0.1)
				local ok, msg = sr:try(plr, rec.r.index, rec.id)
				t.eq(ok, false, "a try from 60 studs: " .. tostring(msg))
				-- a stranger item on this display: refused
				ok = sr:try(plr, rec.r.index, "NOT_AN_ITEM")
				t.eq(ok, false, "an item not on the display")
				-- at the case: a loan
				root.CFrame = rec.r.host.CFrame + Vector3.new(0, 2, 3)
				task.wait(0.1)
				local before = save.dirty and save.dirty[plr.UserId]
				ok, msg = sr:try(plr, rec.r.index, rec.id)
				t.eq(ok, true, "TRY ON at the case: " .. tostring(msg))
				local lent = false
				for _, id in pairs(w:loansOf(plr)) do if id == rec.id then lent = true end end
				t.assert(lent, "the wardrobe has no loan of " .. rec.id)
				t.eq(plr:GetAttribute("BSTryOn"), rec.id, "the BSTryOn mark")
				t.eq(save:ownsCosmetic(plr, rec.id), false, "a try-on is never owned")
				t.eq(save.dirty and save.dirty[plr.UserId], before, "a try-on dirtied the profile")
				sr:untry(plr)
				for _, id in pairs(w:loansOf(plr)) do t.assert(id ~= rec.id, "the loan stayed after TAKE OFF") end
				t.eq(plr:GetAttribute("BSTryOn"), nil, "the mark is cleared")
				-- the timer: a short TRY_SECONDS takes it back by itself
				local secs = SR.TRY_SECONDS
				SR.TRY_SECONDS = 0.3
				t.cleanup(function() SR.TRY_SECONDS = secs end)
				sr:try(plr, rec.r.index, rec.id)
				t.waitFor(function() return plr:GetAttribute("BSTryOn") == nil end, 3, "the try-on never timed out")
				SR.TRY_SECONDS = secs
			end,
		},
		{
			name = "VENDING (2026-10-21): BROWSE exists wherever the floor runs, and shares the machine with TAKE A JELLY",
			run = function(t)
				local RS = game:GetService("ReplicatedStorage")
				local PlaceRole = require(RS.Shared.PlaceRole)
				local Defs = require(RS.Shared.InteractDefs)
				-- the client's gate (Purchases.client, OfficeGames.client): Studio runs the day as MENU
				-- PRELIVE (2026-10-22): or a local run started here (BS_FloorLive)
				t.eq(PlaceRole.hostsFloor(), workspace:GetAttribute(PlaceRole.FLOOR_ATTR) == true
					or not (PlaceRole.isMenu() and PlaceRole.canTeleport()), "hostsFloor rule")
				if game:GetService("RunService"):IsStudio() then
					t.eq(PlaceRole.hostsFloor(), true, "Studio hosts the floor, so BROWSE is built in a playtest")
				end
				t.eq(Defs.PROMPTS[Defs.ID.VENDING].action, "BROWSE", "the machine's prompt copy")
				local og = t.svc and t.svc.officeGames
				if not og or not og.vms then t.skip("OfficeGames is not running (no vending prompts to check)") end
				local n = 0
				for _, st in pairs(og.vms) do
					n += 1
					local jelly, shake, lift = st.jellyPrompt, st.shakePrompt, st.liftPrompt
					t.eq(jelly.KeyboardKeyCode, Enum.KeyCode.F, "TAKE A JELLY is F (BROWSE is E)")
					t.eq(shake.KeyboardKeyCode, Enum.KeyCode.R, "SHAKE IT is R")
					t.eq(lift.KeyboardKeyCode, Enum.KeyCode.E, "LIFT IT is E (only while BROWSE is gone: the machine is down)")
					t.assert(jelly.GamepadKeyCode ~= Enum.KeyCode.ButtonX, "TAKE A JELLY's pad button clashes with BROWSE's X")
					t.eq(jelly.Exclusivity, Enum.ProximityPromptExclusivity.AlwaysShow, "TAKE A JELLY AlwaysShow (touch)")
					t.eq(shake.Exclusivity, Enum.ProximityPromptExclusivity.AlwaysShow, "SHAKE IT AlwaysShow (touch)")
					t.eq(jelly:GetAttribute("BSStackOrder"), 2, "the jelly stacks after BROWSE (1)")
					t.eq(shake:GetAttribute("BSStackOrder"), 3, "the shake stacks third")
					for _, d in ipairs(st.model:GetDescendants()) do
						if d:IsA("ProximityPrompt") then
							t.assert(d.Name ~= "ProximityPrompt", "a dead map prompt is back on the machine: " .. d:GetFullName())
						end
					end
				end
				t.assert(n > 0, "no vending machine records")
			end,
		},
		{
			name = "a receipt is granted once, and its PurchaseId is saved before PurchaseGranted",
			run = function(t)
				local p, save, _m, plr, world = build(t)
				save.profiles[plr.UserId] = {}
				local d = p:processReceipt(receipt(plr, SNACK_ID, "R-1"))
				t.eq(d, GRANTED, "first delivery")
				t.eq(world.granted, 1, "grants after the first delivery")
				t.eq(world.recordedBeforeGrant, false, "the id was recorded before the grant ran")
				t.eq(table.concat(save.order, ","), "grant,record,commit", "order of grant / record / durable write")
				t.eq(save:hasReceipt(plr, "R-1"), true, "PurchaseId recorded")

				-- Roblox re-delivers: granted again, never paid again
				local d2 = p:processReceipt(receipt(plr, SNACK_ID, "R-1"))
				t.eq(d2, GRANTED, "duplicate delivery")
				t.eq(world.granted, 1, "grants after the duplicate (must stay 1)")
				t.eq(p.stats.duplicate, 1, "duplicate counter")

				-- a different receipt for the same product is a new purchase
				t.eq(p:processReceipt(receipt(plr, SNACK_ID, "R-2")), GRANTED, "second purchase")
				t.eq(world.granted, 2, "grants after a second, distinct purchase")
			end,
		},
		{
			name = "the same receipt arriving twice at once is deferred, not granted twice",
			run = function(t)
				local p, save, _m, plr, world = build(t)
				save.profiles[plr.UserId] = {}
				p.inFlight["R-9"] = true   -- the first copy is mid-grant
				t.eq(p:processReceipt(receipt(plr, SNACK_ID, "R-9")), NOT_YET, "second copy while the first is in flight")
				t.eq(world.granted, 0, "grants")
				p.inFlight["R-9"] = nil
				t.eq(p:processReceipt(receipt(plr, SNACK_ID, "R-9")), GRANTED, "after the first finished")
				t.eq(world.granted, 1, "grants")
			end,
		},
		{
			name = "a buyer who has left, or whose profile never loads, gets NotProcessedYet",
			run = function(t)
				local p, save, _m, plr, world = build(t)
				local gone = fakePlayer(9000002)
				t.eq(p:processReceipt(receipt(gone, SNACK_ID, "R-gone")), NOT_YET, "player not in this server")
				-- here, but no profile within PROFILE_WAIT
				t.eq(p:processReceipt(receipt(plr, SNACK_ID, "R-noprofile")), NOT_YET, "profile never loaded")
				t.assert(world.now >= (t.Config.PURCHASES.PROFILE_WAIT or 10), "did not wait PROFILE_WAIT: " .. t.fmt(world.now))
				t.eq(world.granted, 0, "grants")
				t.eq(save.commits, 0, "writes")
				-- leaves mid-wait
				world.here[plr.UserId] = plr
				plr.Parent = nil
				t.eq(p:processReceipt(receipt(plr, SNACK_ID, "R-left")), NOT_YET, "left while waiting")
				t.eq(world.granted, 0, "grants")
			end,
		},
		{
			name = "a failed save is NotProcessedYet, and the retry writes without granting again",
			run = function(t)
				local p, save, _m, plr, world = build(t)
				save.profiles[plr.UserId] = {}
				save.failCommit = true
				t.eq(p:processReceipt(receipt(plr, ROUND_ID, "R-5")), NOT_YET, "store refused the write")
				t.eq(world.granted, 1, "the grant ran once")
				save.failCommit = false
				t.eq(p:processReceipt(receipt(plr, ROUND_ID, "R-5")), GRANTED, "re-delivery after the store recovered")
				t.eq(world.granted, 1, "grants after the re-delivery (must stay 1)")
				t.eq(save.commits, 2, "writes: the failed one and the retry")
			end,
		},
		{
			name = "id 0, unknown ids and undelivered rows are never on sale and never granted",
			run = function(t)
				local p, save, market, plr, world = build(t)
				local C = t.Config
				save.profiles[plr.UserId] = {}
				t.eq(p:processReceipt(receipt(plr, 0, "R-zero")), NOT_YET, "ProductId 0")
				t.eq(p:processReceipt(receipt(plr, 4242, "R-unknown")), NOT_YET, "a product id nothing matches")
				t.eq(world.granted, 0, "grants")
				t.eq(save:hasReceipt(plr, "R-zero"), false, "nothing recorded for a refused receipt")

				t.eq(p:onSale(p:rowBySku("PASS_CHANT")), false, "pass with id 0 on sale")
				t.eq(p:onSale(p:rowBySku("PASS_NOT_BUILT")), false, "pass with an id but no content on sale")
				t.eq(p:onSale(p:rowBySku("BUNDLE_SIGNING_BONUS")), true, "bundle with an id on sale")
				t.eq(p:ownsPass(plr, "PASS_CHANT"), false, "ownsPass on an id-0 row")
				t.eq(market.calls, 0, "web calls for an id-0 pass")

				-- and the real catalogue: every row is id 0 today, so nothing is on sale
				for _, r in ipairs(C.ROBUX) do
					if (tonumber(r.id) or 0) == 0 then
						t.eq(C.robuxOnSale(r), false, r.sku .. " on sale with id 0")
					end
				end
				local any = false
				for _, r in ipairs(C.ROBUX) do any = any or C.robuxOnSale(r) end
				t.eq(C.robuxLive(), any, "robuxLive agrees with robuxOnSale")
			end,
		},
		{
			name = "a grant that errors or refuses records nothing",
			run = function(t)
				local p, save, _m, plr, _world = build(t)
				save.profiles[plr.UserId] = {}
				p:setProductHandler("PROD_SNACK", function() error("no interactables (fake)") end)
				t.eq(p:processReceipt(receipt(plr, SNACK_ID, "R-err")), NOT_YET, "grant errored")
				p:setProductHandler("PROD_SNACK", function() return false end)
				t.eq(p:processReceipt(receipt(plr, SNACK_ID, "R-false")), NOT_YET, "grant returned false")
				t.eq(save:hasReceipt(plr, "R-err") or save:hasReceipt(plr, "R-false"), false, "recorded a failed grant")
				t.eq(save.commits, 0, "writes")
			end,
		},
		{
			name = "pass ownership: retried, cached, a no expires, a purchase flips it",
			run = function(t)
				local p, save, market, plr, world = build(t)
				local P = t.Config.PURCHASES
				save.profiles[plr.UserId] = {}
				market.owned[BUNDLE_ID] = true
				market.failTimes = 2
				t.eq(p:ownsPass(plr, "BUNDLE_SIGNING_BONUS"), true, "owns after two failed lookups")
				t.eq(market.calls, 3, "lookups (2 failures + 1 answer)")
				t.eq(p:ownsPass(plr, "BUNDLE_SIGNING_BONUS"), true, "second ask")
				t.eq(market.calls, 3, "lookups after a cached yes (must not grow)")
				t.eq(p:passOwnsCosmetic(plr, "SHADES"), true, "bundle content counts as owned (§4 Robux half)")
				t.eq(p:passOwnsCosmetic(plr, "MONEY_GUN"), false, "a cosmetic the bundle does not contain")

				-- every lookup failing is not cached as a no
				local q, _s2, m2, plr2 = build(t)
				m2.failTimes = 99
				t.eq(q:ownsPass(plr2, "BUNDLE_SIGNING_BONUS"), false, "all lookups failed")
				t.eq(m2.calls, P.OWNS_RETRIES, "attempts")
				t.eq(q.passCache[plr2.UserId]["BUNDLE_SIGNING_BONUS"], nil, "a failure cached as an answer")

				-- a real no is cached for OWNS_FALSE_TTL, then asked again
				local r, _s3, m3, plr3, w3 = build(t)
				t.eq(r:ownsPass(plr3, "BUNDLE_SIGNING_BONUS"), false, "does not own")
				t.eq(r:ownsPass(plr3, "BUNDLE_SIGNING_BONUS"), false, "does not own, cached")
				t.eq(m3.calls, 1, "lookups inside the TTL")
				w3.now += P.OWNS_FALSE_TTL + 1
				m3.owned[BUNDLE_ID] = true
				t.eq(r:ownsPass(plr3, "BUNDLE_SIGNING_BONUS"), true, "asked again after the TTL")
				t.eq(m3.calls, 2, "lookups after the TTL")

				-- buying it: PromptGamePassPurchaseFinished flips the cache and delivers
				local s4, _sv4, m4, plr4 = build(t)
				_sv4.profiles[plr4.UserId] = {}
				local delivered = {}
				s4:setPassHandler(function(_who, sku) table.insert(delivered, sku) end)
				t.eq(s4:ownsPassCached(plr4, "BUNDLE_SIGNING_BONUS"), false, "cached before buying")
				s4:_onPassPurchaseFinished(plr4, BUNDLE_ID, true)
				t.eq(s4:ownsPassCached(plr4, "BUNDLE_SIGNING_BONUS"), true, "cached after buying")
				t.eq(table.concat(delivered, ","), "BUNDLE_SIGNING_BONUS", "delivered")
				t.eq(m4.calls, 0, "web calls (the purchase event is the answer)")
				-- an owned pass whose content is not built is never delivered
				s4:_onPassPurchaseFinished(plr4, WARDROBE_ID, true)
				t.eq(#delivered, 1, "deliveries after an undelivered pass")
				-- a dismissed prompt changes nothing
				s4:_onPassPurchaseFinished(plr4, BUNDLE_ID, false)
				t.eq(#delivered, 1, "deliveries after a dismissed prompt")
				t.log(("now=%.1f"):format(world.now))
			end,
		},
		{
			name = "the snack is the button you pressed",
			run = function(t)
				local p, _save, _m, plr = build(t)
				local S = t.Config.PURCHASES.SNACKS
				t.eq(#S, 6, "six labelled buttons")
				t.eq(p:snackFor(plr).id, S[1].id, "nothing pressed")
				t.eq(p:setSnackChoice(plr, S[4].id), true, "press " .. S[4].id)
				t.eq(p:snackFor(plr).id, S[4].id, "snack after pressing")
				t.eq(p:setSnackChoice(plr, "Z9"), false, "a button that does not exist")
				t.eq(p:snackFor(plr).id, S[4].id, "a bad press changed it")
				t.eq(p:handleQuery(plr, { action = "snack", id = S[6].id }).ok, true, "through the remote's handler")
				t.eq(p:snackFor(plr).id, S[6].id, "after the remote")
			end,
		},
		{
			name = "compliance: every row says what it gives, no Cash, products consumable, enforcement off",
			run = function(t)
				local C = t.Config
				local passes, products = 0, 0
				for _, r in ipairs(C.ROBUX) do
					t.assert(typeof(r.desc) == "string" and #r.desc > 0, r.sku .. " has no description")
					t.eq(r.cash, nil, r.sku .. ".cash")
					t.assert(C.PURCHASES.DELIVERS[r.sku] ~= nil, r.sku .. " has no DELIVERS entry")
					if r.kind == "product" then
						products += 1
						t.eq(r.contents, nil, r.sku .. " (a product) has permanent contents")
					else
						passes += 1
					end
				end
				-- M1 (2026-10-05) appended more rows; the original eight must still be there
				for sku, kind in pairs({ PASS_FLOOR_BOSS = "pass", PASS_WARDROBE = "pass", PASS_GOLD_FLEX = "pass",
					PASS_CHANT = "pass", PASS_LOADOUT = "pass", BUNDLE_SIGNING_BONUS = "pass",
					PROD_SNACK = "product", PROD_ROUND = "product" }) do
					local r = C.robuxBySku(sku)
					t.assert(r ~= nil, sku .. " is missing from Config.ROBUX")
					t.eq(r and r.kind, kind, sku .. ".kind")
				end
				t.assert(passes >= 6 and products >= 2, ("passes %d, products %d"):format(passes, products))
				-- 2026-10-06 the owner: the hotbar starts empty, so ownership is on
				t.eq(C.ENFORCE_COSMETIC_OWNERSHIP, true, "ENFORCE_COSMETIC_OWNERSHIP")
				t.eq(C.cosmeticOwnershipEnforced(), true, "enforcement is on")
				local live = t.svc.purchases
				t.assert(live ~= nil, "Main did not build Purchases")
				t.eq(live.started, true, "Purchases started (ProcessReceipt bound)")
				t.assert(live.productHandlers.PROD_SNACK and live.productHandlers.PROD_ROUND, "Main registered both product handlers")
				t.log(live:describe())
			end,
		},
		{
			name = "the deliveries: a snack in your hand, a bottle for everybody",
			run = function(t)
				local interact = t.needService("interact")
				local plr, char = t.needCharacter()
				local spec = t.Config.PURCHASES.SNACKS[3]
				local before = interact.gifts[plr.UserId]
				t.cleanup(function()
					interact.gifts[plr.UserId] = before
					for _, where in ipairs({ plr:FindFirstChildOfClass("Backpack"), plr.Character }) do
						local s = where and where:FindFirstChild("SNK_" .. spec.id)
						if s then s:Destroy() end
					end
				end)
				t.eq(interact:giveSnack(plr, spec), true, "giveSnack")
				local tool = t.waitFor(function()
					return char:FindFirstChild("SNK_" .. spec.id)
						or (plr:FindFirstChildOfClass("Backpack") and plr:FindFirstChildOfClass("Backpack"):FindFirstChild("SNK_" .. spec.id))
				end, 3, "the snack never arrived")
				t.assert(tostring(tool.ToolTip):find(spec.name, 1, true), "tooltip names the snack: " .. t.fmt(tool.ToolTip))
				t.eq(tool:GetAttribute("BSSnack"), spec.id, "BSSnack")
				t.eq(tool.Handle.Size, require(game:GetService("ReplicatedStorage").Shared.InteractDefs).SIZE.SNACK, "handle size")

				local n = interact:giveRound(plr)
				t.eq(n, #t.players(), "bottles handed out")
				-- OCT6 CIDER (the owner, 2026-10-07): the Robux round pours sparkling
				-- cider, never champagne (alcohol for Robux pushes the age rating)
				local cider = interact.toolTemplates.CIDER
				t.assert(cider, "no CIDER tool template")
				t.eq(cider:GetAttribute("BSLabel"), "Sparkling Cider", "the cider's hotbar label")
				t.assert(not tostring(cider.ToolTip):lower():find("champagne", 1, true), "the cider's tooltip says champagne")
				-- THE RESKIN (2026-10-11): the Cash bottle is cider too, and the
				-- gift has exactly one label (the template's red one is gone)
				local bought = interact.toolTemplates.CHAMPAGNE
				t.assert(bought and not tostring(bought:GetAttribute("BSLabel")):lower():find("champagne", 1, true),
					"the CHAMPAGNE tool's label still says champagne")
				t.eq(cider:FindFirstChild("CHM_Label"), nil, "the gift cider kept the red label")
				t.eq(interact.gifts[plr.UserId] and interact.gifts[plr.UserId].CIDER, true, "the cider is a gift (owned even when enforced)")
				t.eq(interact:_owns(plr, "CIDER"), true, "_owns CIDER")
				t.eq(interact:_carries(plr, cider.Name), true, "the cider is in the hotbar or the bag")
				t.assert(not tostring(t.Config.robuxBySku("PROD_ROUND").desc):lower():find("champagne", 1, true),
					"PROD_ROUND's desc says champagne")
				t.assert(tostring(t.Config.robuxBySku("PROD_ROUND").desc):lower():find("sparkling cider", 1, true),
					"PROD_ROUND's desc does not say sparkling cider")
				t.cleanup(function()
					local g = interact.gifts[plr.UserId]
					if g then g.CIDER = nil end
					if interact.inventory then pcall(interact.inventory.remove, plr, cider.Name) end
				end)
			end,
		},
		-- S1 (2026-10-05) ─────────────────────────────────────────────
		{
			name = "S1: a profile that can never be saved is not granted at all (NotProcessedYet, no effect)",
			run = function(t)
				local p, save, _m, plr, world = build(t)
				save.profiles[plr.UserId] = {}
				local can = false
				function save:canCommit(_plr) return can end
				t.eq(p:processReceipt(receipt(plr, SNACK_ID, "R-S1a")), NOT_YET, "unsaveable profile")
				t.eq(world.granted, 0, "the effect ran for a receipt that cannot be made durable")
				t.eq(save:hasReceipt(plr, "R-S1a"), false, "recorded")
				can = true
				t.eq(p:processReceipt(receipt(plr, SNACK_ID, "R-S1a")), GRANTED, "once the profile can be saved")
				t.eq(world.granted, 1, "grants")
			end,
		},
		{
			name = "S1: the effect runs once per PurchaseId even when the record step fails after it",
			run = function(t)
				local p, save, _m, plr, world = build(t)
				save.profiles[plr.UserId] = {}
				local realRecord = save.recordReceipt
				local failRecord = true
				function save:recordReceipt(who, pid)
					if failRecord then return false end
					return realRecord(self, who, pid)
				end
				t.eq(p:processReceipt(receipt(plr, ROUND_ID, "R-S1b")), NOT_YET, "record refused")
				t.eq(world.granted, 1, "the effect ran once")
				failRecord = false
				t.eq(p:processReceipt(receipt(plr, ROUND_ID, "R-S1b")), GRANTED, "re-delivery")
				t.eq(world.granted, 1, "the re-delivery ran the effect AGAIN (double round)")
				t.eq(save:hasReceipt(plr, "R-S1b"), true, "recorded on the re-delivery")
			end,
		},
		{
			name = "S1: the real Save's receipt path end to end over a fake store (record + write before Granted, retry idempotent)",
			run = function(t)
				local Save = require(game:GetService("ServerScriptService").Server.Services.Save)
				local store = { data = {}, writes = 0, fail = 0 }
				function store:UpdateAsync(key, fn)
					if self.fail > 0 then self.fail -= 1; error("502 (fake)") end
					local old = self.data[key]
					local new = fn(if old then table.clone(old) else nil)
					if new == nil then return nil end
					self.data[key] = new
					self.writes += 1
					return new
				end
				local s = Save.new({ passive = true, store = store, profileSync = { FireClient = function() end },
					jobId = "PURCH_TEST", wait = function() end, clock = os.clock, isStudio = function() return false end,
					budget = function() return 100 end, kick = function() end })
				local plr = fakePlayer(9000077)
				s:_load(plr)
				local Purchases = require(game:GetService("ServerScriptService").Server.Services.Purchases)
				local granted = 0
				local here = { [plr.UserId] = plr }
				local p = Purchases.new({ save = s, rows = fakeRows(t.Config), market = fakeMarket(),
					players = { GetPlayerByUserId = function(_, id) return here[id] end },
					wait = function() end, clock = os.clock })
				p:setProductHandler("PROD_SNACK", function() granted += 1; return true end)
				store.fail = 99
				t.eq(p:processReceipt(receipt(plr, SNACK_ID, "R-S1c")), NOT_YET, "store down")
				t.eq(granted, 1, "effect once")
				store.fail = 0
				t.eq(p:processReceipt(receipt(plr, SNACK_ID, "R-S1c")), GRANTED, "store back")
				t.eq(granted, 1, "effect again on the retry")
				t.assert(store.data["p_" .. plr.UserId].profile.receipts["R-S1c"], "PurchaseId not in the STORED profile")
				t.eq(p:processReceipt(receipt(plr, SNACK_ID, "R-S1c")), GRANTED, "third delivery")
				t.eq(granted, 1, "effect on the third delivery")
				-- the player leaves: the profile is gone, the receipt waits
				s.profiles[plr.UserId] = nil
				here[plr.UserId] = nil
				t.eq(p:processReceipt(receipt(plr, SNACK_ID, "R-S1d")), NOT_YET, "buyer gone")
			end,
		},
	},
}
