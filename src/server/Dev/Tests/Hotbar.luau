--!nonstrict
--[[
	Hotbar — OCT6 F4 (2026-10-06). The custom 3-slot hotbar's server half:
	Services/Inventory (the cap, stacking, the bag, HOTBAR FULL) and every
	giver routed through it. The pure logic is also checked without Roblox
	by `lune run tools/inventory_check.luau`; these run on a real player.

	Every test stashes the player's own hotbar into the bag first and puts
	it back afterwards; test tools are named BS_TEST_* and removed.
	The client (client/Hotbar.client.luau) is measured by hand: see the
	ISSUES.md entry "2026-10-06 — F4".
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local function Inventory()
	return require(ServerScriptService.Server.Services.Inventory)
end

local function testTool(name)
	local t = Instance.new("Tool")
	t.Name = name
	t.ToolTip = name
	t.CanBeDropped = false
	local h = Instance.new("Part")
	h.Name = "Handle"
	h.Size = Vector3.new(0.4, 0.4, 0.4)
	h.CanCollide = false
	h.Parent = t
	return t
end

-- Empty the player's hotbar into the bag; returns a function that puts it back.
local function clearHotbar(t, Inv, plr)
	local snap = Inv.snapshot(plr)
	local keys = {}
	for _, s in pairs(snap.slots) do table.insert(keys, s.key) end
	for _, k in ipairs(keys) do Inv.stash(plr, k) end
	t.eq(Inv.snapshot(plr).distinct, 0, "hotbar emptied for the test")
	return function()
		for _, k in ipairs({ "BS_TEST_A", "BS_TEST_B", "BS_TEST_C", "BS_TEST_D", "BS_TEST_SNACK" }) do
			Inv.remove(plr, k)
		end
		for _, k in ipairs(keys) do pcall(Inv.unstash, plr, k, false) end
	end
end

return {
	suite = "Hotbar",
	order = 97,
	tests = {
		{
			name = "installed: Inventory started, the remote exists, Interactables routes through it, Config.HOTBAR",
			run = function(t)
				local Inv = Inventory()
				t.assert(ReplicatedStorage.Remotes:FindFirstChild("HotbarEvent"), "no Remotes.HotbarEvent")
				local interact = t.needService("interact")
				t.assert(interact.inventory == Inv, "interact.inventory is not Services/Inventory")
				t.assert(interact._giveTool and interact._carries, "Interactables:_giveTool/_carries missing")
				t.eq(t.Config.HOTBAR.SLOTS, 3, "Config.HOTBAR.SLOTS")
				t.eq(Inv.slots(), 3, "Inventory.slots()")
				for id, tpl in pairs(interact.toolTemplates) do
					t.assert(typeof(tpl:GetAttribute("BSLabel")) == "string", id .. " template has no BSLabel")
				end
			end,
		},
		{
			name = "spawn: never more than 3 in the hotbar, the kit fills SPAWN_FILL, the rest is in the bag",
			run = function(t)
				local Inv = Inventory()
				local plr = t.needCharacter()
				local snap = Inv.snapshot(plr)
				t.log(("hotbar %d distinct, bag %d"):format(snap.distinct, #snap.bag))
				t.assert(snap.distinct <= 3, "more than 3 distinct in the hotbar: " .. snap.distinct)
				local n = 0
				for _, c in ipairs(plr.Backpack:GetChildren()) do if c:IsA("Tool") then n += 1 end end
				for _, c in ipairs(plr.Character:GetChildren()) do if c:IsA("Tool") then n += 1 end end
				t.assert(n <= 3, "more than 3 Tool instances in Backpack + Character: " .. n)
				for i, s in pairs(snap.slots) do
					t.assert(i >= 1 and i <= 3, "a slot outside 1..3: " .. tostring(i))
					t.log(("slot %d: %s x%d"):format(i, s.label, s.count))
				end
			end,
		},
		{
			name = "the owner (2026-10-06): no free tools — an unowned tool is never given, an owned one arrives at once",
			run = function(t)
				local Inv = Inventory()
				local plr = t.needCharacter()
				local interact = t.needService("interact")
				t.eq(t.Config.cosmeticOwnershipEnforced(), true, "ownership enforced")
				t.assert(interact.ownershipCheck ~= nil, "Main wired no ownership check")
				t.assert(interact.giveOwnedTool, "Interactables:giveOwnedTool missing")
				t.cleanup(clearHotbar(t, Inv, plr))
				local save = t.needService("save")
				local tested = 0
				for id, tpl in pairs(interact.toolTemplates) do
					local owns = save:ownsCosmetic(plr, id)
					t.log(("%s: owned %s, _owns %s"):format(id, tostring(owns), tostring(interact:_owns(plr, id))))
					if not owns and not (interact.gifts[plr.UserId] or {})[id] then
						t.eq(interact:_owns(plr, id), false, id .. ": not owned but _owns says yes")
						t.eq(interact:giveOwnedTool(plr, id), false, id .. ": given without owning it")
						t.eq(Inv.has(plr, tpl.Name), nil, id .. " is in the inventory")
						-- a gift (what a pass or a Robux round does) makes it yours
						interact.gifts[plr.UserId] = interact.gifts[plr.UserId] or {}
						interact.gifts[plr.UserId][id] = true
						t.cleanup(function()
							local g = interact.gifts[plr.UserId]
							if g then g[id] = nil end
							Inv.remove(plr, tpl.Name)
						end)
						t.eq(interact:giveOwnedTool(plr, id), true, id .. ": gifted, not given")
						t.assert(Inv.has(plr, tpl.Name) ~= nil, id .. ": not in the hotbar or bag")
						tested += 1
						if tested >= 2 then break end
					end
				end
				t.log(("%d unowned tool(s) checked"):format(tested))
			end,
		},
		{
			-- (2026-10-21): a 4th is never refused now; it goes in THE BAG with
			-- the small IN THE BAG toast. overflow = "refuse" keeps the old rule.
			name = "the cap: 3 distinct, a 4th goes IN THE BAG (toast + badge), refuse only when asked",
			run = function(t)
				local Inv = Inventory()
				local plr = t.needCharacter()
				t.cleanup(clearHotbar(t, Inv, plr))
				for i, k in ipairs({ "BS_TEST_A", "BS_TEST_B", "BS_TEST_C" }) do
					local tool = testTool(k)
					local ok, why = Inv.give(plr, tool, { unique = true })
					t.assert(ok, k .. ": " .. tostring(why))
					t.eq(tool:GetAttribute("BSSlot"), i, k .. " slot")
					t.eq(tool.Parent, plr.Backpack, k .. " in the Backpack")
				end
				local fourth = testTool("BS_TEST_D")
				local ok, why = Inv.give(plr, fourth, { unique = true })
				t.eq(ok, true, "the 4th is kept")
				t.eq(why, "bagged", "why")
				t.eq((Inv.has(plr, "BS_TEST_D")), "bag", "it is in the bag")
				t.eq(Inv.snapshot(plr).distinct, 3, "still 3")
				t.eq(#Inv.snapshot(plr).bag, 1, "the bag (the BAG badge's count) has it")
				local toast = Inv._lastToast(plr)
				t.assert(typeof(toast) == "table", "no toast was sent")
				t.eq(toast.style, "bag", "the small bag toast")
				t.eq(toast.head, "IN THE BAG", "toast head")
				t.eq(toast.sub, "BS_TEST_D", "toast names the thing")
				Inv.remove(plr, "BS_TEST_D")
				local refused = testTool("BS_TEST_D")
				ok, why = Inv.give(plr, refused, { unique = true, overflow = "refuse" })
				t.eq(ok, false, "overflow = refuse")
				t.eq(why, "full", "why")
				t.eq(refused.Parent, nil, "the refused one is gone")
				local paid = testTool("BS_TEST_D")
				ok, why = Inv.give(plr, paid, { unique = true, overflow = "bag" })
				t.eq(why, "bagged", "a paid 4th")
				t.eq((Inv.has(plr, "BS_TEST_D")), "bag", "it is in the bag")
			end,
		},
		{
			-- HOOP v3 (2026-10-15): the basketball LEAVES on a shot and comes
			-- back; its slot is held (Inventory.hold) while it is in the air
			name = "a held slot: kept free while its thing is away, counted in the cap, refilled by the same thing",
			run = function(t)
				local Inv = Inventory()
				local plr = t.needCharacter()
				t.cleanup(clearHotbar(t, Inv, plr))
				t.cleanup(function() Inv.unhold(plr, "BS_TEST_A") end)
				local a = testTool("BS_TEST_A")
				t.eq(select(2, Inv.give(plr, a, { unique = true })), "given", "A")
				t.eq(a:GetAttribute("BSSlot"), 1, "A's slot")
				-- A goes away (as the ball does): held, then taken out
				t.assert(Inv.hold(plr, "BS_TEST_A", 1), "hold")
				for _, x in ipairs(Inv.detach(plr, "BS_TEST_A")) do x:Destroy() end
				t.eq(plr:GetAttribute("BSHotbarAway"), 1, "BSHotbarAway names the kept slot")
				-- a new thing does not take the kept slot
				local b = testTool("BS_TEST_B")
				t.eq(select(2, Inv.give(plr, b, { unique = true })), "given", "B")
				t.eq(b:GetAttribute("BSSlot"), 2, "B skipped the kept slot")
				local c = testTool("BS_TEST_C")
				t.eq(select(2, Inv.give(plr, c, { unique = true })), "given", "C")
				t.eq(c:GetAttribute("BSSlot"), 3, "C's slot")
				-- the kept slot counts: a 4th distinct thing goes in the bag
				-- (2026-10-21), and an EQUIP give swaps B or C out, never the kept slot
				local d = testTool("BS_TEST_D")
				local ok, why = Inv.give(plr, d, { unique = true })
				t.eq(ok, true, "a 4th while A is away is kept")
				t.eq(why, "bagged", "why")
				t.eq(plr:GetAttribute("BSHotbarAway"), 1, "the slot is still kept for A")
				local e = testTool("BS_TEST_E")
				t.cleanup(function() Inv.remove(plr, "BS_TEST_E") end)
				ok, why = Inv.give(plr, e, { unique = true, equip = true })
				t.eq(why, "given", "an equip give with a full hotbar swaps")
				t.assert(e:GetAttribute("BSSlot") == 2 or e:GetAttribute("BSSlot") == 3, "the swap took slot 2 or 3, got "
					.. tostring(e:GetAttribute("BSSlot")))
				t.eq(plr:GetAttribute("BSHotbarAway"), 1, "the kept slot survives the swap")
				Inv.remove(plr, "BS_TEST_E")
				for _, k in ipairs({ "BS_TEST_B", "BS_TEST_C" }) do
					if Inv.has(plr, k) == "bag" then Inv.unstash(plr, k, false) end
				end
				t.eq(Inv.canTake(plr), false, "canTake while A is away and two others are carried")
				t.eq(Inv.canTake(plr, "BS_TEST_A"), true, "canTake for the thing that is away")
				-- A comes back: its own slot, the hold gone, no toast needed
				local a2 = testTool("BS_TEST_A")
				t.eq(select(2, Inv.give(plr, a2, { unique = true, quiet = true })), "given", "A again")
				t.eq(a2:GetAttribute("BSSlot"), 1, "A came back to its slot")
				t.eq(plr:GetAttribute("BSHotbarAway"), nil, "BSHotbarAway cleared")
				t.eq(Inv.snapshot(plr).distinct, 3, "three things")
			end,
		},
		{
			name = "stacking: one slot, a count, and the next one steps into the hand when the top is used",
			run = function(t)
				local Inv = Inventory()
				local plr, char = t.needCharacter()
				t.cleanup(clearHotbar(t, Inv, plr))
				local a = testTool("BS_TEST_SNACK")
				local b = testTool("BS_TEST_SNACK")
				local c = testTool("BS_TEST_SNACK")
				t.eq(select(2, Inv.give(plr, a, { unique = false, equip = true })), "given", "first")
				t.eq(select(2, Inv.give(plr, b, { unique = false })), "stacked", "second")
				t.eq(select(2, Inv.give(plr, c, { unique = false })), "stacked", "third")
				t.eq(a:GetAttribute("BSStackCount"), 3, "count")
				t.eq(Inv.snapshot(plr).distinct, 1, "one slot")
				t.eq(a.Parent, char, "the top is in the hand")
				a:Destroy()
				local nextOne = t.waitFor(function()
					local h = char:FindFirstChild("BS_TEST_SNACK")
					return h ~= a and h or nil
				end, 2, "the next one never came into the hand")
				t.eq(nextOne:GetAttribute("BSSlot"), 1, "same slot")
				t.eq(nextOne:GetAttribute("BSStackCount"), 2, "count after one used")
			end,
		},
		{
			name = "the bag: put away the held stack, take it out; TAKE OUT into a full hotbar swaps (2026-10-21)",
			run = function(t)
				local Inv = Inventory()
				local plr, char = t.needCharacter()
				t.cleanup(clearHotbar(t, Inv, plr))
				for _, k in ipairs({ "BS_TEST_A", "BS_TEST_B" }) do Inv.give(plr, testTool(k), { unique = true }) end
				Inv.give(plr, testTool("BS_TEST_C"), { unique = true, equip = true })
				t.eq(Inv.stash(plr), true, "stash the held one")
				t.eq((Inv.has(plr, "BS_TEST_C")), "bag", "C in the bag")
				Inv.give(plr, testTool("BS_TEST_D"), { unique = true })
				-- nothing in the hand: the last slot (D, slot 3) goes in the bag
				local ok, why = Inv.unstash(plr, "BS_TEST_C")
				t.eq(ok, true, "take out into a full hotbar swaps: " .. tostring(why))
				t.eq((Inv.has(plr, "BS_TEST_D")), "bag", "D went in the bag")
				t.eq((Inv.has(plr, "BS_TEST_C")), "hotbar", "C is out")
				t.eq(Inv.snapshot(plr).distinct, 3, "still 3")
				t.eq((Inv._lastToast(plr) or {}).sub, "BS_TEST_D", "the toast names what went in the bag")
				t.waitFor(function() return char:FindFirstChild("BS_TEST_C") end, 2, "C is not in the hand")
				-- with C in the hand, taking D out swaps C (the held one) back
				ok = Inv.unstash(plr, "BS_TEST_D")
				t.eq(ok, true, "take D out")
				t.eq((Inv.has(plr, "BS_TEST_C")), "bag", "the HELD one went in the bag")
				ok = Inv.unstash(plr, "BS_TEST_C")
				t.eq(ok, true, "and C back again")
				t.waitFor(function() return char:FindFirstChild("BS_TEST_C") end, 2, "C is not in the hand")
				-- the remote, as the client sends it
				Inv._onRequest(plr, { act = "stash" })
				t.eq((Inv.has(plr, "BS_TEST_C")), "bag", "stash over the remote")
				Inv._onRequest(plr, { act = "take", key = "BS_TEST_C" })
				t.eq((Inv.has(plr, "BS_TEST_C")), "hotbar", "take over the remote")
			end,
		},
		{
			name = "givers: a snack lands in the hand and a second one stacks; a full hotbar bags a paid snack",
			run = function(t)
				local Inv = Inventory()
				local interact = t.needService("interact")
				local plr, char = t.needCharacter()
				t.cleanup(clearHotbar(t, Inv, plr))
				local spec = t.Config.PURCHASES.SNACKS[1]
				local key = "SNK_" .. spec.id
				t.cleanup(function() Inv.remove(plr, key) end)
				t.eq(interact:giveSnack(plr, spec), true, "giveSnack 1")
				t.waitFor(function() return char:FindFirstChild(key) end, 2, "the snack is not in the hand")
				t.eq(interact:giveSnack(plr, spec), true, "giveSnack 2")
				t.eq(Inv.count(plr, key), 2, "two of them")
				t.eq(Inv.snapshot(plr).distinct, 1, "one slot")
				Inv.remove(plr, key)
				for _, k in ipairs({ "BS_TEST_A", "BS_TEST_B", "BS_TEST_C" }) do Inv.give(plr, testTool(k), { unique = true }) end
				t.eq(interact:giveSnack(plr, spec), true, "giveSnack into a full hotbar is still delivered")
				-- (2026-10-21): a bought snack goes to the hand (equip), so the
				-- last slot's thing goes in the bag instead of the snack
				t.eq((Inv.has(plr, key)), "hotbar", "the paid snack is in the hotbar")
				t.eq((Inv.has(plr, "BS_TEST_C")), "bag", "the last slot's thing went in the bag")
			end,
		},
		{
			name = "givers: a station with a full hotbar lends today's one into the hand and bags the held thing (2026-10-21)",
			run = function(t)
				local Inv = Inventory()
				local interact = t.needService("interact")
				t.assert(interact.takeFromStation, "Stations not installed")
				local plr = t.needCharacter()
				t.cleanup(clearHotbar(t, Inv, plr))
				local name = interact.toolTemplates.CIGAR.Name
				local mine = Inv.detach(plr, name)
				local takenBefore = interact.stationTaken[plr.Name]
				t.cleanup(function()
					Inv.remove(plr, name)
					for _, c in ipairs(mine) do Inv.give(plr, c, { quiet = true, overflow = "bag" }) end
					interact.stationTaken[plr.Name] = takenBefore
				end)
				interact.stationTaken[plr.Name] = nil
				for _, k in ipairs({ "BS_TEST_A", "BS_TEST_B", "BS_TEST_C" }) do Inv.give(plr, testTool(k), { unique = true }) end
				local ok, what = interact:takeFromStation(plr, "CIGAR")
				t.eq(ok, true, "a full hotbar still borrows: " .. tostring(what))
				t.eq(what, "borrowed", "borrowed")
				t.eq((Inv.has(plr, name)), "hotbar", "the cigar is in the hotbar")
				t.eq((Inv.has(plr, "BS_TEST_C")), "bag", "the last slot's thing went in the bag")
				t.eq(Inv.snapshot(plr).distinct, 3, "still 3")
			end,
		},
		{
			name = "pickDisplaced (2026-10-21): the held stack first, else the highest slot, never a kept slot",
			run = function(t)
				local Inv = Inventory()
				local slots = { [1] = "A", [2] = "B", [3] = "C" }
				t.eq(Inv.pickDisplaced(slots, "B", nil, "D"), "B", "the held one")
				t.eq(Inv.pickDisplaced(slots, nil, nil, "D"), "C", "nothing held: the last slot")
				t.eq(Inv.pickDisplaced({ [1] = "A", [2] = "B" }, nil, { BALL = 3 }, "D"), "B", "a kept slot is skipped")
				t.eq(Inv.pickDisplaced({ [1] = "A" }, "A", { BALL = 1 }, "D"), nil, "the hand's thing in a kept slot cannot move")
				t.eq(Inv.pickDisplaced(slots, "D", nil, "D"), "C", "the thing coming in is never displaced")
				t.eq(Inv.pickDisplaced({}, nil, nil, "D"), nil, "nothing to move")
			end,
		},
		{
			name = "basketball (2026-10-21): TAKE A BALL with a full hotbar puts it in the hand and bags the held thing",
			run = function(t)
				local Inv = Inventory()
				local interact = t.needService("interact")
				local plr, char = t.needCharacter()
				t.cleanup(clearHotbar(t, Inv, plr))
				local hoop = interact.hoops and interact.hoops[1]
				if not hoop or not interact._hoopBallTool then t.skip("no hoop in this server") end
				t.cleanup(function() Inv.remove(plr, "BBH_Basketball") end)
				for _, k in ipairs({ "BS_TEST_A", "BS_TEST_B" }) do Inv.give(plr, testTool(k), { unique = true }) end
				Inv.give(plr, testTool("BS_TEST_C"), { unique = true, equip = true })
				local ok, why = interact:_giveTool(plr, interact:_hoopBallTool(hoop), { unique = true, equip = true })
				t.eq(ok, true, "the ball: " .. tostring(why))
				t.waitFor(function() return char:FindFirstChild("BBH_Basketball") end, 2, "the ball is not in the hand")
				t.eq((Inv.has(plr, "BS_TEST_C")), "bag", "the held thing went in the bag")
				t.eq(Inv.snapshot(plr).distinct, 3, "still 3")
			end,
		},
		{
			name = "gold flex lend: the gun goes in the bag on a full hotbar and leaves from the bag too",
			run = function(t)
				local Inv = Inventory()
				local interact = t.needService("interact")
				local plr = t.needCharacter()
				t.cleanup(clearHotbar(t, Inv, plr))
				local name = interact.toolTemplates.MONEY_GUN.Name
				local mine = Inv.detach(plr, name)
				local gifts = interact.gifts[plr.UserId] and table.clone(interact.gifts[plr.UserId]) or nil
				t.cleanup(function()
					Inv.remove(plr, name)
					interact.gifts[plr.UserId] = gifts
					for _, c in ipairs(mine) do Inv.give(plr, c, { quiet = true, overflow = "bag" }) end
				end)
				for _, k in ipairs({ "BS_TEST_A", "BS_TEST_B", "BS_TEST_C" }) do Inv.give(plr, testTool(k), { unique = true }) end
				t.eq(interact:lend(plr, "MONEY_GUN", true), true, "lend on")
				t.eq((Inv.has(plr, name)), "bag", "the lent gun is in the bag")
				-- lend(false) only removes it when the gun is not owned some other way
				interact:lend(plr, "MONEY_GUN", false)
				if not interact:_owns(plr, "MONEY_GUN") then
					t.eq((Inv.has(plr, name)), nil, "lend off took it out of the bag")
				else
					t.log("the player owns the gun anyway (ownership not enforced): it stays")
				end
			end,
		},
	},
}
