-- OCT6 F6: lune logic check for the owner's outfits (no Studio).
--   lune run tools/outfits_check.luau
-- Loads Config (+ ConfigLate) and NpcFactory against stubs and checks:
-- every OUTFITS id is wired where docs/OUTFITS.md says, nothing HELD is
-- wired, every new costume kind describes something, CASUAL_KINDS are real
-- kinds, the new cast rows exist with their items, and THE PYJAMAS row.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local fails = 0
local function check(cond: any, msg: string)
	if cond then print("ok   " .. msg) else fails += 1 print("FAIL " .. msg) end
end

local proxy
local pm = {}
pm.__index = function() return proxy end
pm.__call = function() return proxy end
for _, op in ipairs({ "__add", "__sub", "__mul", "__div", "__unm", "__mod", "__pow", "__idiv" }) do pm[op] = function() return proxy end end
pm.__eq = function() return false end
pm.__lt = function() return false end
pm.__le = function() return false end
pm.__tostring = function() return "proxy" end
proxy = setmetatable({}, pm)

local real = { print = print, pairs = pairs, ipairs = ipairs, type = type, typeof = function(v) return type(v) end,
	tostring = tostring, tonumber = tonumber, table = table, string = string, math = math, assert = assert, error = error,
	pcall = pcall, select = select, next = next, setmetatable = setmetatable, getmetatable = getmetatable,
	rawget = rawget, rawset = rawset, os = os, utf8 = utf8, bit32 = bit32, warn = function() end }

local function newEnv(scriptObj: any)
	local env = setmetatable({ script = scriptObj }, { __index = function(_, k)
		local v = real[k]
		if v ~= nil then return v end
		return proxy
	end })
	for _, g in ipairs({ "Color3", "Vector3", "Vector2", "CFrame", "UDim2", "UDim", "Enum", "NumberRange", "NumberSequence",
		"ColorSequence", "Font", "TweenInfo", "BrickColor", "Instance", "Ray", "Rect", "NumberSequenceKeypoint",
		"ColorSequenceKeypoint", "DateTime", "task", "game", "workspace", "PhysicalProperties", "Faces", "Axes", "Random" }) do
		rawset(env, g, proxy)
	end
	for k, v in pairs(real) do rawset(env, k, v) end
	return env
end

-- Config
local cfgEnv = newEnv({ Parent = { WaitForChild = function(_, n) return n end } })
cfgEnv.require = function(n)
	if n == "ConfigLate" then
		return luau.load(fs.readFile("src/shared/ConfigLate.luau"), { debugName = "ConfigLate", environment = cfgEnv })()
	end
	error("unexpected require " .. tostring(n))
end
local okC, Config = pcall(function()
	return luau.load(fs.readFile("src/shared/Config.luau"), { debugName = "Config", environment = cfgEnv })()
end)
check(okC, "Config + ConfigLate load: " .. (if okC then "" else tostring(Config)))
if not okC then process.exit(1) end

local O = Config.OUTFITS
local L = Config.NPC_LOOK
check(type(O) == "table", "Config.OUTFITS exists")
check(L.ITEMS.police_hat.id == O.POLICE.HAT and L.ITEMS.police_vest.type == "Front", "police hat / vest in NPC_LOOK.ITEMS")
check(L.CLASSIC.police_shirt == 16311871726 and L.CLASSIC.police_pants == 4944607821, "police shirt / trousers in CLASSIC")
check(L.ITEMS.fire_suit.id == 78731897442387, "fire suit")
check(L.HEADS.teddy == 72721313288792 and L.TEDDY_BODY.Torso == 110189624120634, "teddy head + body")
check(L.TEDDY_BODY.Head == nil, "a body table has no Head (the head is HEADS)")
check(L.ITEMS.hazmat_yellow.id == 12632572946 and L.ITEMS.hazmat_red.id == 11698958726, "hazmat suits")
check(L.CLASSIC.bat_pants == 11057778886, "bat pants are the Batman Pants, not the poop-stained hearts")
check(L.ITEMS.poop_undies.id == 110776939170691, "poop undies untouched")
check(L.ITEMS.gold_cape.id == 77801570678203, "the gold cape")
local held = {}
for _, id in pairs(O.HELD) do held[id] = true end
local wired = {}
for k, it in pairs(L.ITEMS) do if held[it.id] then table.insert(wired, "ITEMS." .. k) end end
for k, id in pairs(L.CLASSIC) do if held[id] then table.insert(wired, "CLASSIC." .. k) end end
for k, id in pairs(L.HEADS) do if held[id] then table.insert(wired, "HEADS." .. k) end end
check(#wired == 0, "nothing HELD is wired " .. table.concat(wired, ","))
local row = nil
for _, e in ipairs(Config.COLOUR_EVENTS) do if e.id == "PRANK_PYJAMAS" then row = e end end
check(row and row.kind == "cosmetic" and row.quiet and Config.EVENT_TIERS.PRANK_PYJAMAS == 0, "PRANK_PYJAMAS row, tier 0")
check(Config.EVENT_DIRECTOR.SOFT.AMBIENT_INTERN == true and Config.EVENT_DIRECTOR.SOFT.SNEEZE == true,
	"AMBIENT_INTERN is SOFT (and the existing SOFT kinds are still there)")
check(Config.EVENT_DIRECTOR.SECONDS.AMBIENT_INTERN == 20, "AMBIENT_INTERN hold seconds")

-- NpcFactory against stubs
local nfEnv = newEnv({ Parent = proxy })
nfEnv.require = function() return Config end
nfEnv.game = { GetService = function() return proxy end }
nfEnv.Random = { new = function()
	return { NextInteger = function(_, a, _b) return a end, NextNumber = function() return 0.5 end }
end }
nfEnv.Enum = setmetatable({}, { __index = function(_, k)
	return setmetatable({}, { __index = function(_, kk) return k .. "." .. kk end })
end })
local okN, NF = pcall(function()
	return luau.load(fs.readFile("src/server/Services/NpcFactory.luau"), { debugName = "NpcFactory", environment = nfEnv })()
end)
check(okN, "NpcFactory loads: " .. (if okN then "" else tostring(NF)))
if not okN then process.exit(1) end

for _, kind in ipairs(NF.F6_COSTUMES) do
	local c = NF.costume(kind)
	local n = 0
	if c then
		n = #c.accessories
		for _ in pairs(c.bodyParts) do n += 1 end
		if c.shirt then n += 1 end
		if c.pants then n += 1 end
	end
	check(c ~= nil and n > 0, ("%s describes %d thing(s)"):format(kind, n))
end
local fat = NF.costume("FAT_CARTOON")
check(fat.bodyParts.Head == 90952965564950 and fat.bodyParts.Torso == 135761428241603, "FAT_CARTOON: head + torso")
local bat = NF.costume("BAT_HERO")
check(bat.shirt == 11057744650 and bat.pants == 11057778886 and bat.stripLayered and #bat.accessories == 1, "BAT_HERO")
local pj = NF.costume("PYJAMAS")
check(pj.pants == 16092670534 and pj.stripPants, "PYJAMAS")
local gob = NF.costume("GOBLIN")
check(gob.bodyParts.Torso == L.GOBLIN_BODY.Torso, "GOBLIN body still the goblin's (body = true)")
for _, kind in ipairs(Config.PRANKS.CASUAL_KINDS) do
	check(NF.costume(kind) ~= nil, "CASUAL_KINDS " .. kind .. " is a costume")
end

local names = {}
for _, s in ipairs(NF.CAST) do names[s.name] = s end
check(names.SET_Officer and table.find(names.SET_Officer.wear, "police_hat") and names.SET_Officer.shirt == "police_shirt",
	"SET_Officer row wears the police kit")
check(names.NPC_TeddyBear and names.NPC_TeddyBear.body == "TEDDY_BODY" and names.NPC_TeddyBear.height == 3.2, "NPC_TeddyBear row")
check(names.NPC_Hazmat and names.NPC_Hazmat_2 and names.NPC_Hazmat.head ~= nil, "the hazmat rows have a face")
for _, pack in ipairs(O.AMBIENT.PACKS) do
	local s = names[O.AMBIENT.RIGS[pack]]
	check(s and s.anims and s.anims.Walk == O.ANIM_PACKS[pack].Walk, pack .. " intern row carries its walk")
end

-- OCT6 OWNER: the Caesars box stays held
check(O.HELD.CAESARS_BOX == 114110200543520, "Caesars box still HELD")

-- OCT6 OWNER: the five new items
local NI = O.NEW_ITEMS
check(type(NI) == "table" and NI.ARM_CAST == 112255513946974 and NI.MONEY_SPREAD == 133629496141460
	and NI.MONEY_SHORTS == 117775991629010 and NI.MONEY_PILE == 70444946854077 and NI.BLACK_POLO == 137824447866948,
	"OUTFITS.NEW_ITEMS: the five ids")
check(O.INJURY and O.INJURY.ENABLED == true and O.INJURY.ARM_CAST == NI.ARM_CAST and O.INJURY.ON.big and O.INJURY.ON.drag
	and not O.INJURY.ON.small, "OUTFITS.INJURY: on for big and drag only")
check(L.ITEMS.arm_cast.id == NI.ARM_CAST and L.ITEMS.arm_cast.type == "Shirt", "arm_cast in ITEMS (layered Shirt)")
local cast = NF.costume("ARM_CAST")
check(cast and #cast.accessories == 1 and cast.accessories[1].AssetId == NI.ARM_CAST and cast.accessories[1].IsLayered
	and cast.accessories[1].Order == 12, "ARM_CAST: the cast, layered, over a jacket")
check(table.find(NF.F6_COSTUMES, "ARM_CAST") ~= nil, "ARM_CAST is in F6_COSTUMES (the restore test and the dev rows)")
local belt = names.NPC_BeltIntern
check(belt and belt.shirt == "tie_and_shirt" and table.find(belt.wear, "money_shorts") and table.find(belt.wear, "money_pile"),
	"NPC_BeltIntern: tie shirt + money shorts + the pile")
check(belt and belt.paint.legs == "skin" and belt.body == "WOMAN_BODY", "NPC_BeltIntern: bare legs, slim body")
check(L.ITEMS.money_pile.type == "Waist" and L.ITEMS.money_shorts.type == "Shorts", "money pile / shorts types")
local byId = {}
for _, c in ipairs(Config.COSMETICS) do byId[c.id] = c end
for id, want in pairs({ MONEY_SPREAD = { "outfit", NI.MONEY_SPREAD, "Jacket", true },
	BLACK_POLO = { "outfit", NI.BLACK_POLO, "Shirt", true }, MONEY_PILE = { "waist", NI.MONEY_PILE, "Waist", false } }) do
	local c = byId[id]
	check(c and c.kind == want[1] and c.asset == want[2] and c.accessoryType == want[3] and c.layered == want[4]
		and c.cost > 0 and c.cost <= 10000 and not string.find(c.desc, "!", 1, true),
		id .. ": a Cash cosmetic, its asset, cheap, deadpan")
	check(Config.HOW_TO_USE.ITEM[id] ~= nil, id .. " has a HOW_TO_USE.ITEM row")
end
local waistSlot = false
for _, s in ipairs(Config.COSMETIC_SLOTS) do if s.kind == "waist" and s.worn then waistSlot = true end end
check(waistSlot and Config.HOW_TO_USE.SLOT.waist ~= nil, "the waist slot (worn) and its HOW row")

print(if fails == 0 then "ALL OK" else (fails .. " FAILED"))
process.exit(if fails == 0 then 0 else 1)
