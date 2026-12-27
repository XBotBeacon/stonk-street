-- lune run tools/howtouse_check.luau
-- OCT6 F5 (2026-10-06): shared/HowToUse under lune with a fake Config, plus
-- a static read of the real Config / ConfigLate source: every Robux sku and
-- every cosmetic slot has a HOW line, and every line fits on one card strip.
-- The Studio suite Dev/Tests/ShopHelp runs the same against the real Config.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local fails = 0
local function eq(a, b, msg)
	if a ~= b then
		fails += 1
		print(("FAIL %s: got %s, want %s"):format(msg, tostring(a), tostring(b)))
	else
		print("ok   " .. msg)
	end
end

-- `typeof` is a Roblox global; lune's luau.load environment has it via the roblox lib only
local env = setmetatable({ typeof = type }, { __index = _G })
local HowToUse = luau.load(fs.readFile("src/shared/HowToUse.luau"), { debugName = "HowToUse", environment = env })()

-- ── the logic, on a fake Config ────────────────────────────────────────
local cfg = {
	STUNTS = { KEY = "G" },
	COSMETICS = {
		{ id = "FERN", name = "The Fern", kind = "desk" },
		{ id = "CONFETTI", name = "The Confetti Cannon", kind = "stunt" },
		{ id = "MONEY_GUN", name = "FLEX Money Gun", kind = "tool" },
		{ id = "ODD", name = "Odd", kind = "nowhere" },
	},
	PASS_COSMETICS = { { id = "SUIT_VELVET", name = "The Smoking Jacket", kind = "outfit", pass = "PASS_WARDROBE" } },
	ROBUX = { { sku = "PASS_FLOOR_BOSS", name = "The Floor Boss" }, { sku = "PROD_RAIN", name = "Make It Rain" } },
	HOW_TO_USE = {
		KICKER = "HOW TO USE",
		SKU = {
			PASS_FLOOR_BOSS = { cap = "SIT", text = "The gold corner desk", steps = { "a", "b" }, action = "WARDROBE" },
			PROD_RAIN = { cap = "WHERE", text = "The vending machine" },
		},
		SLOT = {
			desk = { cap = "DESK", text = "EQUIP. On your desk", steps = { "one" } },
			stunt = { cap = "FIRE IT", text = "EQUIP. Press {stunt} once a day", steps = { "press {stunt}" } },
			outfit = { cap = "WEAR IT", text = "EQUIP. You wear it", steps = { "x" } },
		},
		ITEM = { MONEY_GUN = { cap = "HOLD IT", text = "In your hotbar" } },
	},
}
function cfg.robuxBySku(sku)
	for _, r in ipairs(cfg.ROBUX) do if r.sku == sku then return r end end
	return nil
end

local b = HowToUse.forSku("PASS_FLOOR_BOSS", cfg)
eq(b and b.cap, "SIT", "a sku's cap")
eq(b and b.action, "WARDROBE", "a sku's action")
eq(HowToUse.forSku("NOPE", cfg), nil, "an unknown sku has no line")
eq(HowToUse.forItem("FERN", cfg).text, "EQUIP. On your desk", "a Cash item takes its slot's line")
eq(HowToUse.forItem("CONFETTI", cfg).text, "EQUIP. Press G once a day", "{stunt} is the stunt key")
eq(HowToUse.forItem("CONFETTI", cfg).steps[1], "press G", "{stunt} in a step")
eq(HowToUse.forItem("MONEY_GUN", cfg).text, "In your hotbar", "an ITEM row overrides the slot")
eq(HowToUse.forItem("ODD", cfg), nil, "an item in no known slot has no line (and no error)")
eq(HowToUse.forItem("SUIT_VELVET", cfg).cap, "WEAR IT", "a Wardrobe suit is found in PASS_COSMETICS")
local c1 = HowToUse.card("PASS_FLOOR_BOSS", cfg)
eq(c1 and c1.title, "The Floor Boss", "a pass card is titled with the row's name")
eq(c1 and #c1.steps, 2, "a pass card carries its steps")
eq(HowToUse.card("PROD_RAIN", cfg), nil, "a floor product without steps gets no card")
local c2 = HowToUse.card("FERN", cfg)
eq(c2 and c2.title, "The Fern", "a Cash card is titled with the item's name")
eq(c2 and c2.kicker, "HOW TO USE", "the kicker")
eq(HowToUse.card("MONEY_GUN", cfg), nil, "an override without steps: no card")
eq(HowToUse.card(nil, cfg), nil, "nil is no card")

-- ── the real copy, read from the source ───────────────────────────────
local late = fs.readFile("src/shared/ConfigLate.luau")
local base = fs.readFile("src/shared/Config.luau")
local s0 = string.find(late, "Config.HOW_TO_USE = {", 1, true)
assert(s0, "Config.HOW_TO_USE not found in ConfigLate")
local block = string.sub(late, s0, (string.find(late, "Config.PASSES.PLAQUE_REST", s0, true)))

local longest, n = 0, 0
for text in string.gmatch(block, 'text = "([^"]*)"') do
	n += 1
	local len = utf8.len(text) or #text
	if len > longest then longest = len end
	if len > HowToUse.LINE_MAX then
		fails += 1
		print(("FAIL strip too long (%d > %d): %s"):format(len, HowToUse.LINE_MAX, text))
	end
end
-- OCT6 OWNER (the five new items): rows added later by assignment
-- (`Config.HOW_TO_USE.SLOT.waist = { ... text = "..." ... }`, one line each)
-- count too, and their strips are held to the same length
local assigned = {}
for line in string.gmatch(late, "[^\n]+") do
	local where, key = string.match(line, "^%s*Config%.HOW_TO_USE%.(%u+)%.([%w_]+) = {")
	if where then
		assigned[where .. "." .. key] = true
		local text = string.match(line, 'text = "([^"]*)"')
		if text then
			n += 1
			local len = utf8.len(text) or #text
			if len > longest then longest = len end
			if len > HowToUse.LINE_MAX then
				fails += 1
				print(("FAIL strip too long (%d > %d): %s"):format(len, HowToUse.LINE_MAX, text))
			end
		end
	end
end
print(("ok   %d strip lines, the longest %d characters (max %d)"):format(n, longest, HowToUse.LINE_MAX))

-- every Robux sku has a SKU row
local skus = {}
for _, src in ipairs({ base, late }) do
	for sku in string.gmatch(src, 'sku = "([%u_]+)", kind = "') do skus[sku] = true end
end
for sku in pairs(skus) do
	-- GOLF v2 (2026-10-21): a late one-line `Config.HOW_TO_USE.SKU.X = { ... }` counts, like SLOT rows
	if not string.find(block, "\n\t\t" .. sku .. " = {", 1, true) and not assigned["SKU." .. sku] then
		fails += 1
		print("FAIL no HOW_TO_USE.SKU row for " .. sku)
	end
end
-- every cosmetic kind has a SLOT row
local kinds = {}
for _, src in ipairs({ base, late }) do
	for kind in string.gmatch(src, 'cost = [%d_]+, kind = "(%a+)"') do kinds[kind] = true end
end
for kind in pairs(kinds) do
	if not string.find(block, "\n\t\t" .. kind .. " = {", 1, true) and not assigned["SLOT." .. kind] then
		fails += 1
		print("FAIL no HOW_TO_USE.SLOT row for kind " .. kind)
	end
end
-- OCT6 OWNER: every Marketplace (`asset`) cosmetic has its own ITEM row
local na = 0
for id in string.gmatch(late, 'id = "([%u_]+)", name = "[^"]*", cost = [%d_]+, kind = "%a+",%s*asset = ') do
	na += 1
	if not assigned["ITEM." .. id] then
		fails += 1
		print("FAIL no HOW_TO_USE.ITEM row for the Marketplace cosmetic " .. id)
	end
end
print(("ok   %d Marketplace cosmetics have an ITEM row"):format(na))
local ns, nk = 0, 0
for _ in pairs(skus) do ns += 1 end
for _ in pairs(kinds) do nk += 1 end
print(("ok   %d skus and %d slots checked for a row"):format(ns, nk))
eq(string.find(late, 'Config.PASSES.PLAQUE_REST = "RESERVED · FLOOR BOSS"', 1, true) ~= nil, true, "the plaque at rest")

print(if fails == 0 then "ALL PASS" else ("%d FAILED"):format(fails))
process.exit(if fails > 0 then 1 else 0)
