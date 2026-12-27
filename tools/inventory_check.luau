-- lune run tools/inventory_check.luau
-- OCT6 F4 (2026-10-06): logic checks for src/server/Services/Inventory.luau
-- over a small fake of the Roblox instance tree (Parent, children,
-- attributes, AncestryChanged/ChildAdded, Humanoid:EquipTool) and a manual
-- task queue. No Roblox, no Studio. What it cannot check (replication, the
-- real respawn order, the client) is in the Studio suite Dev/Tests/Hotbar.
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local fails, passes = 0, 0
local function check(cond, msg)
	if cond then passes += 1 else fails += 1; print("FAIL " .. msg) end
end
local function eq(a, b, msg)
	check(a == b, ("%s: got %s, want %s"):format(msg, tostring(a), tostring(b)))
end

-- ── a task queue we flush by hand ─────────────────────────────────────
local queue = {}
local fakeTask = {
	defer = function(fn, ...) table.insert(queue, { fn, table.pack(...) }) end,
	spawn = function(fn, ...) fn(...) end,
	delay = function(_, fn, ...) table.insert(queue, { fn, table.pack(...) }) end,
	wait = function() end,
}
local function flush()
	for _ = 1, 50 do
		if #queue == 0 then return end
		local q = queue
		queue = {}
		for _, j in ipairs(q) do j[1](table.unpack(j[2], 1, j[2].n)) end
	end
end

-- ── signals ───────────────────────────────────────────────────────────
local function Signal()
	local s = { conns = {} }
	function s:Connect(fn)
		local c = { fn = fn, connected = true }
		function c:Disconnect() self.connected = false end
		table.insert(s.conns, c)
		return c
	end
	function s:Fire(...)
		for _, c in ipairs(table.clone(s.conns)) do
			if c.connected then c.fn(...) end
		end
	end
	return s
end

-- ── instances ─────────────────────────────────────────────────────────
local INST = {}
local Inst = {}
local IS = {
	Tool = { Tool = true }, Folder = { Folder = true }, Backpack = { Backpack = true },
	Model = { Model = true }, Humanoid = { Humanoid = true }, Player = { Player = true },
	RemoteEvent = { RemoteEvent = true }, Part = { Part = true, BasePart = true },
	Service = {}, ModuleScript = { ModuleScript = true },
}

local function new(class, name)
	local raw = {
		ClassName = class, Name = name or class, _parent = nil, _children = {}, _attr = {},
		_destroyed = false, AncestryChanged = Signal(), Destroying = Signal(), ChildAdded = Signal(), ChildRemoved = Signal(),
		AttributeChanged = Signal(), ToolTip = "",
	}
	local o = setmetatable({}, Inst)
	INST[o] = raw
	return o
end

local function isAncestor(a, b) -- is a an ancestor of b
	local p = INST[b]._parent
	while p do
		if p == a then return true end
		p = INST[p]._parent
	end
	return false
end

local function setParent(o, p)
	local r = INST[o]
	if r._destroyed and p ~= nil then error("parent locked") end
	local old = r._parent
	if old == p then return end
	if old then
		local list = INST[old]._children
		for i, c in ipairs(list) do if c == o then table.remove(list, i) break end end
	end
	r._parent = p
	if p then table.insert(INST[p]._children, o) end
	if old then INST[old].ChildRemoved:Fire(o) end
	r.AncestryChanged:Fire(o, p)
	if p then INST[p].ChildAdded:Fire(o) end
end

Inst.__index = function(o, k)
	local r = INST[o]
	if k == "Parent" then return r._parent end
	local v = r[k]
	if v ~= nil then return v end
	return Inst[k]
end
Inst.__newindex = function(o, k, v)
	if k == "Parent" then setParent(o, v) return end
	INST[o][k] = v
end
Inst.__tostring = function(o) return INST[o].Name end

function Inst.IsA(o, c)
	local cls = INST[o].ClassName
	return cls == c or (IS[cls] and IS[cls][c]) == true
end
function Inst.GetChildren(o) return table.clone(INST[o]._children) end
function Inst.FindFirstChild(o, n)
	for _, c in ipairs(INST[o]._children) do if INST[c].Name == n then return c end end
	return nil
end
Inst.WaitForChild = Inst.FindFirstChild
function Inst.FindFirstChildOfClass(o, cls)
	for _, c in ipairs(INST[o]._children) do if INST[c].ClassName == cls then return c end end
	return nil
end
function Inst.FindFirstChildWhichIsA(o, cls)
	for _, c in ipairs(INST[o]._children) do if Inst.IsA(c, cls) then return c end end
	return nil
end
function Inst.GetAttribute(o, k) return INST[o]._attr[k] end
function Inst.SetAttribute(o, k, v)
	INST[o]._attr[k] = v
	INST[o].AttributeChanged:Fire(k)
end
function Inst.IsDescendantOf(o, a) return isAncestor(a, o) end
function Inst.Destroy(o)
	local r = INST[o]
	for _, c in ipairs(table.clone(r._children)) do Inst.Destroy(c) end
	r.Destroying:Fire()
	setParent(o, nil)
	r._destroyed = true
end
function Inst.Clone(o)
	local r = INST[o]
	local c = new(r.ClassName, r.Name)
	INST[c].ToolTip = r.ToolTip
	for k, v in pairs(r._attr) do INST[c]._attr[k] = v end
	for _, ch in ipairs(r._children) do Inst.Clone(ch).Parent = c end
	return c
end

local function fakeTypeof(v)
	if INST[v] then return "Instance" end
	return typeof(v)
end

-- ── the world ─────────────────────────────────────────────────────────
local Players = new("Service", "Players")
local playersList = {}
INST[Players].PlayerAdded = Signal()
INST[Players].PlayerRemoving = Signal()
INST[Players].GetPlayers = function() return table.clone(playersList) end
local ReplicatedStorage = new("Service", "ReplicatedStorage")
local ServerStorage = new("Service", "ServerStorage")
local RunService = new("Service", "RunService")
INST[RunService].IsServer = function() return true end
local Shared = new("Folder", "Shared"); Shared.Parent = ReplicatedStorage
local ConfigModule = new("ModuleScript", "Config"); ConfigModule.Parent = Shared
local Remotes = new("Folder", "Remotes"); Remotes.Parent = ReplicatedStorage
local Services = new("Folder", "Services")
local scriptInst = new("ModuleScript", "Inventory"); scriptInst.Parent = Services

local fired = {}
local CONFIG = { HOTBAR = { SLOTS = 3, MAX_STACK = 3, LINES = {} } }

local game = setmetatable({}, { __index = function(_, k)
	if k == "GetService" then
		return function(_, n)
			return ({ Players = Players, ReplicatedStorage = ReplicatedStorage, ServerStorage = ServerStorage, RunService = RunService })[n]
		end
	end
	return nil
end })

local fakeInstance = {
	new = function(cls)
		local o = new(cls)
		if cls == "RemoteEvent" then
			INST[o].OnServerEvent = Signal()
			INST[o].FireClient = function(_, plr, msg) table.insert(fired, { plr = plr, msg = msg }) end
		end
		return o
	end,
}

local env = setmetatable({
	game = game, script = scriptInst, task = fakeTask, Instance = fakeInstance, typeof = fakeTypeof,
	require = function(m)
		if m == ConfigModule then return CONFIG end
		return nil
	end,
	warn = function(...) print("warn", ...) end,
}, { __index = _G })

local src = fs.readFile("src/server/Services/Inventory.luau")
local Inventory = luau.load(src, { debugName = "Inventory", environment = env })()

-- a player with a body
local function makePlayer(name, id)
	local p = new("Player", name)
	INST[p].UserId = id
	INST[p].CharacterAdded = Signal()
	INST[p].CharacterRemoving = Signal()
	p.Parent = Players
	local bp = new("Backpack", "Backpack"); bp.Parent = p
	local char = new("Model", name)
	local hum = new("Humanoid")
	INST[hum].Health = 100
	INST[hum].EquipTool = function(_, t)
		for _, c in ipairs(char:GetChildren()) do if c:IsA("Tool") then c.Parent = bp end end
		t.Parent = char
	end
	INST[hum].UnequipTools = function()
		for _, c in ipairs(char:GetChildren()) do if c:IsA("Tool") then c.Parent = bp end end
	end
	hum.Parent = char
	INST[p].Character = char
	table.insert(playersList, p)
	INST[Players].PlayerAdded:Fire(p)
	flush()
	return p, bp, char, hum
end

local function tool(name, attrs)
	local t = new("Tool", name)
	INST[t].ToolTip = name
	for k, v in pairs(attrs or {}) do t:SetAttribute(k, v) end
	local h = new("Part", "Handle"); h.Parent = t
	return t
end

local function lastToast(plr)
	for i = #fired, 1, -1 do
		local f = fired[i]
		if f.plr == plr and f.msg.kind == "toast" then return f.msg end
	end
	return nil
end
local function lastBag(plr)
	for i = #fired, 1, -1 do
		local f = fired[i]
		if f.plr == plr and f.msg.kind == "bag" then return f.msg.items end
	end
	return nil
end

-- ════════════════════════════════════════════════════════════════════
local plr, bp, char, hum = makePlayer("Ann", 1)
eq(Remotes:FindFirstChild("HotbarEvent") ~= nil, true, "the remote exists")

-- three distinct things fit, in slots 1..3
local gun = tool("MGN_MoneyGun", { BSCosmetic = "MONEY_GUN" })
local ok, why = Inventory.give(plr, gun)
eq(ok, true, "gun given"); eq(why, "given", "gun why"); eq(gun:GetAttribute("BSSlot"), 1, "gun slot")
local bottle = tool("CHM_Champagne", { BSCosmetic = "CHAMPAGNE" })
ok, why = Inventory.give(plr, bottle, { equip = true })
eq(why, "given", "bottle"); eq(bottle.Parent, char, "bottle in the hand"); eq(bottle:GetAttribute("BSSlot"), 2, "bottle slot")

-- a second money gun is nothing (one of a kind)
local gun2 = tool("MGN_MoneyGun", { BSCosmetic = "MONEY_GUN" })
ok, why = Inventory.give(plr, gun2)
eq(why, "have", "second gun"); eq(INST[gun2]._destroyed, true, "second gun destroyed")

-- snacks stack in slot 3
local s1 = tool("SNK_A", { BSLabel = "Cereal Bar" })
ok, why = Inventory.give(plr, s1, { unique = false })
eq(why, "given", "snack 1"); eq(s1:GetAttribute("BSSlot"), 3, "snack slot")
local s2 = tool("SNK_A")
ok, why = Inventory.give(plr, s2, { unique = false })
eq(why, "stacked", "snack 2 stacks"); eq(s1:GetAttribute("BSStackCount"), 2, "count 2")
check(s2.Parent ~= bp and s2.Parent ~= char, "the spare is not in the backpack")
local s3 = tool("SNK_A")
Inventory.give(plr, s3, { unique = false })
eq(s1:GetAttribute("BSStackCount"), 3, "count 3")
local s4 = tool("SNK_A")
ok, why = Inventory.give(plr, s4, { unique = false })
eq(ok, false, "past MAX_STACK refused"); eq(why, "stackfull", "stackfull")
eq(Inventory.count(plr, "SNK_A"), 3, "count() = 3")

-- a 4th distinct thing: refused with HOTBAR FULL
local ball = tool("BBH_Basketball")
ok, why = Inventory.give(plr, ball, { unique = true })
eq(ok, false, "4th refused"); eq(why, "full", "full")
eq(INST[ball]._destroyed, true, "refused ball destroyed")
local t = lastToast(plr)
eq(t and t.head, "HOTBAR FULL", "the toast")
eq(Inventory.canTake(plr), false, "canTake new = false")
eq(Inventory.canTake(plr, "SNK_A"), true, "canTake more snack = true")

-- a 4th PAID thing goes in the bag
local cheque = tool("CHQ_Cheque", { BSCosmetic = "BIG_CHEQUE" })
ok, why = Inventory.give(plr, cheque, { overflow = "bag" })
eq(ok, true, "paid 4th ok"); eq(why, "bagged", "bagged")
eq(Inventory.has(plr, "CHQ_Cheque"), "bag", "has() says bag")
local items = lastBag(plr)
eq(items and #items, 1, "bag message has 1 item")
eq(lastToast(plr).sub, "It went in the bag.", "bag toast")

-- eat a snack (equip it, destroy it): the next one takes its slot, in the hand
hum:EquipTool(s1)
flush()
s1:Destroy()
flush()
local top = nil
for _, c in ipairs(char:GetChildren()) do if c.Name == "SNK_A" then top = c end end
check(top ~= nil and top ~= s1, "the next snack is in the hand")
eq(top and top:GetAttribute("BSSlot"), 3, "same slot")
eq(top and top:GetAttribute("BSStackCount"), 2, "count 2 after eating")

-- the bag: full hotbar refuses TAKE OUT; put the held stack away, then take out
ok, why = Inventory.unstash(plr, "CHQ_Cheque")
eq(ok, false, "take out with a full hotbar refused"); eq(lastToast(plr).sub, "Put something in the bag first.", "take-out toast")
ok = Inventory.stash(plr) -- the held snack stack
eq(ok, true, "stash held")
eq(Inventory.has(plr, "SNK_A"), "bag", "snacks in the bag")
eq(Inventory.count(plr, "SNK_A"), 2, "both snacks in the bag")
ok, why = Inventory.unstash(plr, "CHQ_Cheque")
eq(ok, true, "cheque out"); eq(cheque.Parent, char, "cheque in the hand"); eq(cheque:GetAttribute("BSSlot"), 3, "cheque slot 3")

-- a snack bought while snacks are in the bag and the hotbar is full: joins the bag stack
local s5 = tool("SNK_A")
ok, why = Inventory.give(plr, s5, { overflow = "bag", unique = false })
eq(why, "bagged", "joins the bag stack"); eq(Inventory.count(plr, "SNK_A"), 3, "3 in the bag")

-- remote: junk is ignored, take works
Inventory._onRequest(plr, "junk")
Inventory._onRequest(plr, { act = "take", key = 5 })
Inventory._onRequest(plr, { act = "nope" })
Inventory._onRequest(plr, { act = "stash", key = "CHQ_Cheque" })
eq(Inventory.has(plr, "CHQ_Cheque"), "bag", "stash by key over the remote")
Inventory._onRequest(plr, { act = "take", key = "SNK_A" })
eq(Inventory.has(plr, "SNK_A"), "hotbar", "take over the remote")
local snapshot = Inventory.snapshot(plr)
eq(snapshot.distinct, 3, "3 distinct")
eq(snapshot.slots[3] and snapshot.slots[3].count, 3, "the stack came out whole")

-- a stray Tool (not via give) in a full hotbar goes in the bag
local stray = tool("TMP_Stray")
stray.Parent = bp
flush()
eq(Inventory.has(plr, "TMP_Stray"), "bag", "stray bagged")
-- a stray duplicate of a stack joins it
local stray2 = tool("SNK_A")
stray2.Parent = bp
flush()
eq(Inventory.snapshot(plr).slots[3].count, 4, "stray snack joined the stack")
eq(Inventory.snapshot(plr).distinct, 3, "still 3 distinct")

-- remove() takes everything of a key
eq(Inventory.remove(plr, "SNK_A") >= 4, true, "remove snacks")
eq(Inventory.has(plr, "SNK_A"), nil, "no snacks")
eq(Inventory.canTake(plr), true, "a slot is free again")

-- detach() hands tools back intact
local d = Inventory.detach(plr, "CHM_Champagne")
eq(#d, 1, "detach 1"); eq(d[1].Parent, nil, "detached has no parent"); eq(INST[d[1]]._destroyed, false, "not destroyed")
ok, why = Inventory.give(plr, d[1])
eq(why, "given", "given back")

-- giveToBag: quietly, one-of-a-kind dedupe
local phone = tool("BRK_BrickPhone", { BSCosmetic = "BRICK_PHONE" })
local nToasts = #fired
ok, why = Inventory.giveToBag(plr, phone)
eq(why, "bagged", "giveToBag")
local phone2 = tool("BRK_BrickPhone", { BSCosmetic = "BRICK_PHONE" })
ok, why = Inventory.giveToBag(plr, phone2)
eq(why, "have", "giveToBag dedupes")
local toasted = false
for i = nToasts + 1, #fired do if fired[i].msg.kind == "toast" then toasted = true end end
eq(toasted, false, "giveToBag never toasts")

-- respawn: spares die with the body, the bag stays
local sA = tool("SNK_B"); Inventory.give(plr, sA, { unique = false })
local sB = tool("SNK_B"); Inventory.give(plr, sB, { unique = false })
INST[plr].CharacterRemoving:Fire(char)
for _, c in ipairs(bp:GetChildren()) do c:Destroy() end
for _, c in ipairs(char:GetChildren()) do if c:IsA("Tool") then c:Destroy() end end
flush()
eq(INST[sB]._destroyed, true, "the spare snack went with the body")
eq(Inventory.has(plr, "BRK_BrickPhone"), "bag", "the bag survives a respawn")
INST[plr].CharacterAdded:Fire(char)
flush()
eq(Inventory.snapshot(plr).distinct, 0, "empty hotbar after respawn")

-- leaving cleans up
INST[Players].PlayerRemoving:Fire(plr)
eq(ServerStorage:FindFirstChild("BS_Inventory"):FindFirstChild("u1"), nil, "the per-player folder is gone")

print(("inventory_check: %d passed, %d failed"):format(passes, fails))
if fails > 0 then error("inventory_check failed") end
