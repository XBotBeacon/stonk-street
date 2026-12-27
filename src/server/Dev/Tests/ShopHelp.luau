--!nonstrict
--[[
	ShopHelp — OCT6 F5 (2026-10-06): the shop says what things do and where.

	Her playtest: "Where do I equip the wardrobe stuff? What happens with
	Gold Flex? Extra loadout slots — I think it's infinite. What is the Floor
	Boss? What is the corner desk for?"

	  * every Robux row and every cosmetic has a one-line HOW strip that fits
	  * every pass (and every Cash slot) has a HOW TO USE card
	  * the loadouts say three, and there are three
	  * the corner desk's plaque reads RESERVED · FLOOR BOSS at rest (live)
	  * a non-owner stood up from it is told whose it is, rate-limited

	The client half (the strip on the cards, MY WARDROBE, the card itself)
	cannot be reached from here: ISSUES.md lists what to measure by hand.
	The same rules run without Roblox in tools/howtouse_check.luau.

	    hook:Invoke("tests", "start", "ShopHelp")
]]

local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local function HowToUse() return require(ReplicatedStorage.Shared.HowToUse) end
local function Services() return ServerScriptService.Server.Services end

return {
	suite = "ShopHelp",
	order = 96,
	tests = {
		{
			name = "every Robux row has a HOW line that fits one card strip; every pass has a card",
			run = function(t)
				local C = t.Config
				local H = HowToUse()
				for _, r in ipairs(C.ROBUX) do
					local h = H.forSku(r.sku)
					t.assert(h ~= nil, r.sku .. " has a HOW_TO_USE.SKU row")
					t.assert(#h.text > 0 and (utf8.len(h.text) or 99) <= H.LINE_MAX,
						("%s strip fits (%d chars): %s"):format(r.sku, utf8.len(h.text) or -1, h.text))
					if r.kind == "pass" then
						local card = H.card(r.sku)
						t.assert(card and #card.steps >= 2, r.sku .. " has a HOW TO USE card with steps")
						t.eq(card.title, r.name, r.sku .. " card title")
					end
				end
			end,
		},
		{
			name = "every cosmetic (Cash and Wardrobe) has a HOW line and a card",
			run = function(t)
				local C = t.Config
				local H = HowToUse()
				local n = 0
				for _, list in ipairs({ C.COSMETICS, C.PASS_COSMETICS or {} }) do
					for _, it in ipairs(list) do
						n += 1
						local h = H.forItem(it.id)
						t.assert(h ~= nil, it.id .. " (" .. tostring(it.kind) .. ") has a HOW line")
						t.assert((utf8.len(h.text) or 99) <= H.LINE_MAX, it.id .. " strip fits: " .. h.text)
						t.assert(not string.find(h.text, "{", 1, true), it.id .. " has no unfilled {placeholder}")
						t.assert(H.card(it.id) ~= nil, it.id .. " has a HOW TO USE card")
					end
				end
				t.log(("%d cosmetics checked"):format(n))
			end,
		},
		{
			name = "loadouts: three, and the copy says three",
			run = function(t)
				local C = t.Config
				t.eq(C.PASSES.LOADOUT_SLOTS, 3, "LOADOUT_SLOTS")
				local row = C.robuxBySku("PASS_LOADOUT")
				t.assert(string.find(row.name, "Three", 1, true), "the pass name says three: " .. row.name)
				t.assert(string.find(string.lower(row.desc), "three", 1, true), "the description says three")
				t.assert(string.find(C.HOW_TO_USE.LOADOUT_SUB, "Three", 1, true), "the section header says three")
				local exec = C.robuxBySku("BUNDLE_EXECUTIVE")
				t.assert(string.find(exec.desc, row.name, 1, true), "the Executive Package names it the same way")
			end,
		},
		{
			name = "a non-owner stood up from the corner desk is told once, then not again for a while",
			run = function(t)
				local Passes = require(Services().Passes)
				local pushes = {}
				local fakePu = {}
				function fakePu:_push(plr, payload) table.insert(pushes, { plr = plr, payload = payload }) end
				local now = 100
				local p = Passes.new({ purchases = fakePu, clock = function() return now end })
				local plr = { UserId = 424242, Name = "Fake424242" }
				p:_tellReserved(plr)
				t.eq(#pushes, 1, "told the first time")
				t.eq(pushes[1].payload.kind, "reserved", "the push kind")
				now += 1
				p:_tellReserved(plr)
				t.eq(#pushes, 1, "not again a second later")
				now += (t.Config.HOW_TO_USE.RESERVED_COOLDOWN or 8)
				p:_tellReserved(plr)
				t.eq(#pushes, 2, "told again after the cooldown")
			end,
		},
		{
			name = "LIVE: the corner desk's plaque reads RESERVED · FLOOR BOSS at rest",
			run = function(t)
				t.needStudio()
				local passes = t.needService("passes")
				local desk = passes.desk
				t.assert(desk and desk.Parent, "the corner desk is bound")
				if passes.boss then t.skip("somebody is sitting at it") end
				local plaque = desk:FindFirstChild("FBD_Plaque", true)
				t.assert(plaque, "FBD_Plaque")
				local g = plaque:FindFirstChild("FBD_Engraving")
				local label = g and g:FindFirstChild("Name")
				t.assert(label and label:IsA("TextLabel"), "the plaque's engraving")
				t.eq(label.Text, t.Config.PASSES.PLAQUE_REST, "the plaque text")
				t.eq(label.Text, "RESERVED · FLOOR BOSS", "her words")
				t.assert(label.TextFits, "the words fit the plaque (TextScaled, TextFits)")
				t.log(("plaque %s, text bounds %s"):format(tostring(plaque.Size), tostring(label.TextBounds)))
			end,
		},
		{
			-- OCT6 OWNER (the five new items)
			name = "the Money Spread, the Black Polo and the Money Stacks: Cash, cheap, in their slots, each with its HOW row and card",
			run = function(t)
				local C = t.Config
				local H = HowToUse()
				local want = { MONEY_SPREAD = "outfit", BLACK_POLO = "outfit", MONEY_PILE = "waist" }
				local byId = {}
				for _, c in ipairs(C.COSMETICS) do byId[c.id] = c end
				local slot = C.slotInfo("waist")
				t.assert(slot and slot.worn == true, "no worn waist slot")
				for id, kind in pairs(want) do
					local c = byId[id]
					t.assert(c, id .. " is not a Cash cosmetic")
					t.eq(c.kind, kind, id .. " slot")
					t.assert(c.cost > 0 and c.cost <= 10000, id .. " is not cheap: " .. tostring(c.cost))
					t.assert(not string.find(c.desc, "!", 1, true), id .. " has an exclamation mark")
					t.assert(type(c.asset) == "number" and c.asset > 0, id .. " has no Marketplace asset")
					t.assert(C.HOW_TO_USE.ITEM[id], id .. " has no HOW_TO_USE.ITEM row of its own")
					local h = H.forItem(id)
					t.assert(h and (utf8.len(h.text) or 99) <= H.LINE_MAX, id .. " strip fits")
					local card = H.card(id)
					t.assert(card and #card.steps >= 2, id .. " has a HOW TO USE card")
					t.eq(card.title, c.name, id .. " card title")
				end
			end,
		},
	},
}
