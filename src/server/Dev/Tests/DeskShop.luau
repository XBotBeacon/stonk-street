--!nonstrict
--[[
	DeskShop — OCT6 DESK SHOP (2026-10-07): the owner's call on the six
	switched-off clean items. Two finished, four cut.

	  * the four cut items are gone from the stock and cannot be bought
	  * COFFEE: bought -> the next day a cup on every desk, every walk speed
	    x WALK_MULT, the terminal's attribute says COFFEE -> the bell takes
	    it all back -> the day after is plain
	  * SECOND_MONITOR: bought -> the next day a second screen on every desk,
	    beside the first, on the desk, not inside the station -> still there
	    the day after (it is for the run) -> gone when the run ends

	The client half (the chart on the second screen, COFFEE DAY on the
	session card, the banner) is measured in the Client datamodel by hand.

	    hook:Invoke("tests", "start", "DeskShop")
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local CUT = { "EXTRA_SLOT", "FAST_EXEC", "INDICATORS", "BIG_STEPS" }

local function row(C, id)
	for _, it in ipairs(C.SHOP_ITEMS) do
		if it.id == id then return it end
	end
	return nil
end

local function baseWalk()
	return if StarterPlayer.CharacterWalkSpeed > 0 then StarterPlayer.CharacterWalkSpeed else 16
end

local function perkFolder()
	local map = workspace:FindFirstChild("BrokeStreet_Map")
	return (map or workspace):FindFirstChild("BS_DeskPerks")
end

local function count(prefix)
	local f = perkFolder()
	local n, list = 0, {}
	if not f then return 0, list end
	for _, c in ipairs(f:GetChildren()) do
		if string.sub(c.Name, 1, #prefix) == prefix then
			n += 1
			table.insert(list, c)
		end
	end
	return n, list
end

local function stationsWithScreens()
	local n = 0
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("Model") and d.Name:match("^TraderStation_") and d:FindFirstChild("CRT_Screen", true)
			and d:FindFirstChild("DSK_Top", true) then
			n += 1
		end
	end
	return n
end

local function attr()
	return tostring(workspace:GetAttribute("BS_DeskPerks") or "")
end

-- the bell, money in the Bank, and the item bought
local function buy(t, id)
	local shop, bank = t.svc.shop, t.svc.bank
	t.bell()
	bank:credit(60_000, "TestRunner desk shop", nil)
	local who = (t.player() and t.player().Name) or "Tester"
	local ok, msg = shop:purchase(who, id)
	t.assert(ok, ("buy %s: %s"):format(id, tostring(msg)))
	return shop
end

local function cleanup(t)
	t.cleanup(function()
		local shop = t.svc.shop
		if shop and shop._perksEndRun then pcall(shop._perksEndRun, shop) end
	end)
end

return {
	suite = "DeskShop",
	order = 96,
	tests = {
		{
			name = "the four cut items are off the shelf and cannot be bought",
			run = function(t)
				local C = t.Config
				for _, id in ipairs(CUT) do
					t.eq(row(C, id), nil, id .. " still in SHOP_ITEMS")
					t.eq(C.shopItemLive(id), false, id .. " live")
					local kept = false
					for _, it in ipairs(C.SHOP_ITEMS_CUT or {}) do
						if it.id == id then kept = true end
					end
					t.assert(kept, id .. " is not in SHOP_ITEMS_CUT")
				end
				for _, id in ipairs({ "COFFEE", "SECOND_MONITOR" }) do
					local it = row(C, id)
					t.assert(it ~= nil, id .. " is not on sale")
					t.eq(C.shopItemLive(id), true, id .. " live")
					t.eq(it.cat, "clean", id .. " cat")
					local how = C.HOW_TO_USE.ITEM[id]
					t.assert(how and #how.text > 0 and #how.text <= 36, id .. " HOW strip")
				end
				t.eq(row(C, "COFFEE").cost, 4_000, "COFFEE price")
				t.eq(row(C, "SECOND_MONITOR").cost, 28_000, "SECOND_MONITOR price")
				t.eq(#C.SHOP_ITEMS, 8, "six shady + two clean")

				t.startRun()
				cleanup(t)
				t.bell()
				local bank, shop = t.svc.bank, t.svc.shop
				bank:credit(100_000, "TestRunner desk shop", nil)
				local before = bank:balance()
				for _, id in ipairs(CUT) do
					local ok, msg = shop:purchase("Tester", id)
					t.eq(ok, false, "bought cut item " .. id)
					t.log(id .. ": " .. tostring(msg))
				end
				t.eq(bank:balance(), before, "a refused cut item touched the Bank")
				t.svc.round:stopRun()
			end,
		},
		{
			name = "COFFEE: bought, poured the next day (cups, walk speed), gone at the bell",
			timeout = 60,
			run = function(t)
				local C = t.Config
				t.startRun()
				cleanup(t)
				local plr = t.player()
				local _, _, hum = t.character(plr)
				if hum then hum.WalkSpeed = baseWalk() end

				local shop = buy(t, "COFFEE")
				t.eq(shop:has("COFFEE"), true, "owned after buying")
				local okUse = shop:use("Tester", "COFFEE", nil)
				t.eq(okUse, false, "COFFEE used by hand")
				t.eq(shop:has("COFFEE"), true, "a refused use spent it")
				t.eq(count("BS_DeskCoffee_"), 0, "cups before the next day")
				t.eq(shop.perks and shop.perks.coffee or false, false, "coffee on in the shop")

				t.nextDay()
				local s = shop.perks
				t.eq(s.coffee, true, "coffee on the next day")
				t.eq(shop:has("COFFEE"), false, "the cup was not spent")
				local stations = stationsWithScreens()
				local cups = count("BS_DeskCoffee_")
				t.log(("%d cups on %d desks; %s"):format(cups, stations, table.concat(s.log, " | ")))
				t.assert(cups >= 1, "no cup on any desk")
				t.eq(cups, stations, "a cup on every desk")
				t.assert(string.find(attr(), "COFFEE", 1, true), "BS_DeskPerks: " .. attr())
				t.eq(s.lastBanner, "TERRIBLE COFFEE ON EVERY DESK", "the banner")
				if hum and hum.Parent then
					t.near(hum.WalkSpeed, baseWalk() * C.DESK_PERKS.COFFEE.WALK_MULT, 0.01, "walk speed on coffee")
				end
				-- every cup stands on its desk top
				local _, list = count("BS_DeskCoffee_")
				for _, m in ipairs(list) do
					local mug = m.PrimaryPart
					t.assert(mug and mug.CanCollide == false and mug.CanQuery == false, m.Name .. " collides or queries")
				end

				t.bell()
				t.eq(s.coffee, false, "coffee still on after the bell")
				t.eq(count("BS_DeskCoffee_"), 0, "cups left after the bell")
				t.eq(string.find(attr(), "COFFEE", 1, true), nil, "BS_DeskPerks after the bell: " .. attr())
				if hum and hum.Parent then
					t.near(hum.WalkSpeed, baseWalk(), 0.01, "walk speed after the bell")
				end

				t.nextDay()
				t.eq(s.coffee, false, "coffee on the day after, unbought")
				t.eq(count("BS_DeskCoffee_"), 0, "cups the day after")
				t.svc.round:stopRun()
			end,
		},
		{
			name = "SECOND_MONITOR: bought, a second screen beside every first one, for the run",
			timeout = 60,
			run = function(t)
				local C = t.Config
				t.startRun()
				cleanup(t)
				local shop = buy(t, "SECOND_MONITOR")
				t.eq(count("BS_SecondMonitor_"), 0, "monitors before the next day")
				local again = shop:purchase("Tester", "SECOND_MONITOR")
				t.eq(again, false, "bought twice")

				t.nextDay()
				local s = shop.perks
				local stations = stationsWithScreens()
				local n, list = count("BS_SecondMonitor_")
				t.log(("%d monitors on %d desks; %s"):format(n, stations, table.concat(s.log, " | ")))
				t.assert(n >= 1, "no second monitor anywhere")
				t.eq(n, stations, "a second monitor on every desk")
				t.assert(string.find(attr(), "SECOND_MONITOR", 1, true), "BS_DeskPerks: " .. attr())
				t.eq(s.lastBanner, "A SECOND SCREEN ON EVERY DESK", "the banner")

				local T = C.DESK_PERKS.SECOND_MONITOR
				for _, m in ipairs(list) do
					local glass = m:FindFirstChild("CRT_Screen")
					t.assert(glass and glass:GetAttribute("BS_SecondMonitor") == true, m.Name .. " has no tagged CRT_Screen")
					t.eq(m.Parent and m.Parent.Name, "BS_DeskPerks", m.Name .. " parked outside the stations")
					local st = workspace:FindFirstChild(m:GetAttribute("Station"), true)
					local first = st and st:FindFirstChild("CRT_Screen", true)
					local top = st and st:FindFirstChild("DSK_Top", true)
					t.assert(first and top, m.Name .. ": station " .. tostring(m:GetAttribute("Station")))
					local apart = (m.PrimaryPart.Position - first.Position)
					local flatApart = Vector3.new(apart.X, 0, apart.Z).Magnitude
					t.assert(flatApart >= T.WIDTH / 2 + first.Size.X / 2,
						("%s sits %.2f from the first screen"):format(m.Name, flatApart))
					local surface = top.Position.Y + top.Size.Y / 2
					t.assert(m.PrimaryPart.Position.Y - T.HEIGHT / 2 >= surface - 0.01,
						("%s is in the desk (bottom %.2f, top %.2f)"):format(m.Name, m.PrimaryPart.Position.Y - T.HEIGHT / 2, surface))
					local rel = top.CFrame:PointToObjectSpace(m.PrimaryPart.Position)
					t.log(("%s: %.2f studs from the first screen, desk-local (%.2f, %.2f, %.2f)")
						:format(m.Name, flatApart, rel.X, rel.Y, rel.Z))
				end

				t.bell()
				t.nextDay()
				t.eq(count("BS_SecondMonitor_"), stations, "monitors on the day after (for the run)")
				t.eq(s.monitor, true, "monitor perk on the day after")

				t.svc.round:stopRun()
				t.eq(count("BS_SecondMonitor_"), 0, "monitors after the run")
				t.eq(attr(), "", "BS_DeskPerks after the run")
				t.eq(s.monitor, false, "monitor perk after the run")
			end,
		},
	},
}
