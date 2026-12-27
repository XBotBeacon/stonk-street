--!strict
--[[
	Inventory — OCT6 F4 (2026-10-06). The ONE way a player is given a Tool.

	The owner's playtest: the Roblox backpack/hotbar "does not work the best".
	It is replaced by a custom 3-slot hotbar (client/Hotbar.client.luau) and
	this server API, which every giver goes through (Interactables' cosmetic
	kit, the hoop, the snack, A ROUND FOR THE FLOOR, the GOLD FLEX lend, the
	stations). It enforces two rules:

	  * THREE DISTINCT THINGS. (2026-10-21) A fourth is never refused any
	    more: it goes in THE BAG with a small "IN THE BAG" toast, and the
	    BAG badge counts it. A give that asks to `equip` (the putter, a
	    borrowed station tool, the basketball) makes room instead: the held
	    stack (else the last slot's) goes in the bag and the new thing takes
	    its slot, in the hand. TAKE OUT with a full hotbar swaps the same
	    way. Only `opts.overflow = "refuse"` still says HOTBAR FULL
	    (Config.HOTBAR.AUTO_BAG = false brings the old refusal back).
	  * STACKING. Two of the same thing (two cereal bars) are ONE slot with a
	    count. Only the top of a stack is a real Tool in the Backpack; the
	    rest wait, as real Tools, in ServerStorage. When the top one goes
	    (eaten, thrown, taken back at the bell) the next one takes its slot,
	    in the hand if the last one was in the hand.

	THE BAG is where things go that do not fit: a per-player shelf, kept
	across respawns, that the hotbar opens (B / D-pad left / the BAG pill).
	TAKE OUT moves a stack back into a free slot; PUT AWAY (Backspace, or the
	bag's button) moves the held stack into the bag. Owned cosmetics past
	SPAWN_FILL go straight in the bag at spawn, so one slot is always free
	for what you pick up.

	API (module functions; the module starts itself when first required):
	  Inventory.give(plr, tool, opts?) -> (ok, why)
	      opts = { unique?, equip?, quiet?, overflow? = "bag", label?, key? }
	      why  = "given" | "stacked" | "have" | "bagged" | "full" | "stackfull" | "nobody"
	      A refused tool is DESTROYED; never touch it again after a false.
	  Inventory.giveToBag(plr, tool) -> (ok, why)  quietly into the bag (spawn kit overflow)
	  Inventory.has(plr, key) -> ("hotbar" | "bag" | nil, Tool?)
	  Inventory.count(plr, key) -> number          (hotbar + bag)
	  Inventory.canTake(plr, key?) -> boolean      would a new thing fit?
	  Inventory.remove(plr, key) -> number         destroys hotbar, spares, bag
	  Inventory.detach(plr, key) -> { Tool }       takes them out WITHOUT destroying (tests)
	  Inventory.stash(plr, key?) -> (ok, why)      the held stack (or `key`) into the bag
	  Inventory.unstash(plr, key) -> (ok, why)     a bag stack into a free slot, in the hand
	  Inventory.snapshot(plr) -> { slots = {[i]={key,label,count}}, bag = {...}, held = {[key]=slot} }
	  Inventory.hold(plr, key, slot) / Inventory.unhold(plr, key)
	      HOOP v3 (2026-10-15): keep `slot` free for `key` while the thing is
	      away (the basketball in the air). The slot counts as used, so
	      nothing else takes it and a 4th thing is still refused; the next
	      give() of `key` lands back in it. The player's BSHotbarAway
	      attribute names the slot, for the client's hotbar. A respawn and
	      leaving drop every hold.
	  Inventory.toast(plr, head, sub?) · Inventory.toastFull(plr)
	  Inventory.keyOf(tool) -> string              BSStackKey attribute, else tool.Name

	Attributes the client reads on the top Tool of a stack:
	  BSSlot (1..3) · BSStackCount · BSLabel (the slot's name)

	A Tool that arrives in a Backpack or Character WITHOUT going through
	give() (StarterPack, a lane that forgot) is admitted the same way a
	moment later: stacked, slotted, or bagged with the toast. Nothing ever
	gets a fourth slot.

	The remote: ReplicatedStorage.Remotes.HotbarEvent, created here.
	  C->S { act = "hello" | "stash" | "take", key? }  (RemoteGuard: rate + types)
	  S->one { kind = "toast", head, sub } · { kind = "bag", items = {{key,label,count}} }
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any

local Inventory = {}

-- ─────────────────────────────────────────────────────────────────────
-- config (Config.HOTBAR, with defaults so a missing block never breaks it)
-- ─────────────────────────────────────────────────────────────────────
local function cfg(): any
	return (Config :: any).HOTBAR or {}
end
function Inventory.slots(): number
	return math.clamp(math.floor(tonumber(cfg().SLOTS) or 3), 1, 9)
end
local function maxStack(): number
	return math.max(1, math.floor(tonumber(cfg().MAX_STACK) or 9))
end
local function line(id: string, fallbackHead: string, fallbackSub: string): (string, string)
	local L = cfg().LINES or {}
	local row = L[id]
	if typeof(row) == "table" then
		return tostring(row.head or fallbackHead), tostring(row.sub or fallbackSub)
	end
	return fallbackHead, fallbackSub
end

-- ─────────────────────────────────────────────────────────────────────
-- state
-- ─────────────────────────────────────────────────────────────────────
type BagEntry = { key: string, tools: { Tool } }
type State = {
	spares: { [string]: { Tool } },
	bag: { BagEntry },
	held: { [string]: number }, -- HOOP v3 (2026-10-15): key -> the slot kept free for it (Inventory.hold)
	resetting: boolean,
	folder: Folder,
	conns: { RBXScriptConnection },
}

local states: { [Player]: State } = {}
local admitted: { [Tool]: Player } = setmetatable({}, { __mode = "k" }) :: any
local lastHeld: { [Tool]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local moving: { [Tool]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local toolConns: { [Tool]: RBXScriptConnection } = setmetatable({}, { __mode = "k" }) :: any

local remote: RemoteEvent? = nil
local root: Folder? = nil

local function rootFolder(): Folder
	if root and root.Parent then return root end
	local f = ServerStorage:FindFirstChild("BS_Inventory")
	if not f then
		f = Instance.new("Folder")
		f.Name = "BS_Inventory"
		f.Parent = ServerStorage
	end
	root = f :: Folder
	return f :: Folder
end

local function stateOf(plr: Player): State
	local s = states[plr]
	if s then return s end
	local folder = Instance.new("Folder")
	folder.Name = "u" .. tostring(plr.UserId)
	folder.Parent = rootFolder()
	s = { spares = {}, bag = {}, held = {}, resetting = false, folder = folder, conns = {} }
	states[plr] = s
	return s :: State
end

function Inventory.keyOf(tool: Tool): string
	local k = tool:GetAttribute("BSStackKey")
	if typeof(k) == "string" and k ~= "" then return k end
	return tool.Name
end

local function labelOf(tool: Tool): string
	local l = tool:GetAttribute("BSLabel")
	if typeof(l) == "string" and l ~= "" then return l end
	if tool.ToolTip ~= "" then return tool.ToolTip end
	return tool.Name
end

local function alive(t: Tool?): boolean
	return t ~= nil and t.Parent ~= nil
end

local function backpackOf(plr: Player): Backpack?
	return plr:FindFirstChildOfClass("Backpack")
end

local function inHotbar(plr: Player, t: Tool): boolean
	local p = t.Parent
	if p == nil then return false end
	return p == backpackOf(plr) or (plr.Character ~= nil and p == plr.Character)
end

-- every Tool in the Backpack and the Character, in that order
local function liveTools(plr: Player): { Tool }
	local out = {}
	local bp = backpackOf(plr)
	if bp then
		for _, c in ipairs(bp:GetChildren()) do
			if c:IsA("Tool") then table.insert(out, c) end
		end
	end
	local char = plr.Character
	if char then
		for _, c in ipairs(char:GetChildren()) do
			if c:IsA("Tool") then table.insert(out, c) end
		end
	end
	return out
end

-- key -> the top Tool of that stack in the hotbar (admitted ones first)
local function liveByKey(plr: Player, except: Tool?): { [string]: Tool }
	local map = {}
	for _, t in ipairs(liveTools(plr)) do
		if t ~= except then
			local k = Inventory.keyOf(t)
			if not map[k] or (admitted[t] and not admitted[map[k]]) then map[k] = t end
		end
	end
	return map
end

-- HOOP v3 (2026-10-15): a held slot (Inventory.hold) is a thing that is
-- away, not gone: it counts as one of the three, unless it is `forKey`
-- coming back
local function distinct(plr: Player, except: Tool?, forKey: string?): number
	local n = 0
	local live = liveByKey(plr, except)
	for _ in pairs(live) do n += 1 end
	local s = states[plr]
	if s then
		for k in pairs(s.held) do
			if k ~= forKey and not live[k] then n += 1 end
		end
	end
	return n
end

local function freeSlot(plr: Player, except: Tool?, forKey: string?): number?
	local used = {}
	for _, t in ipairs(liveTools(plr)) do
		if t ~= except then
			local s = tonumber(t:GetAttribute("BSSlot"))
			if s then used[s] = true end
		end
	end
	local st = states[plr]
	if st then
		for k, sl in pairs(st.held) do
			if k ~= forKey then used[sl] = true end
		end
	end
	for i = 1, Inventory.slots() do
		if not used[i] then return i end
	end
	return nil
end

local function pruneSpares(s: State, key: string): { Tool }
	local list = s.spares[key] or {}
	for i = #list, 1, -1 do
		if not alive(list[i]) then table.remove(list, i) end
	end
	s.spares[key] = list
	return list
end

local function pruneBag(s: State)
	for i = #s.bag, 1, -1 do
		local e = s.bag[i]
		for j = #e.tools, 1, -1 do
			if not alive(e.tools[j]) then table.remove(e.tools, j) end
		end
		if #e.tools == 0 then table.remove(s.bag, i) end
	end
end

local function bagFind(s: State, key: string): (BagEntry?, number?)
	pruneBag(s)
	for i, e in ipairs(s.bag) do
		if e.key == key then return e, i end
	end
	return nil, nil
end

local function setCount(plr: Player, top: Tool)
	local s = stateOf(plr)
	local n = 1 + #pruneSpares(s, Inventory.keyOf(top))
	top:SetAttribute("BSStackCount", n)
end

-- ─────────────────────────────────────────────────────────────────────
-- talking to the owner's client
-- ─────────────────────────────────────────────────────────────────────
local lastToast: { [Player]: any } = setmetatable({}, { __mode = "k" }) :: any
-- (2026-10-21): the last toast sent to `plr` (the Hotbar suite reads it)
function Inventory._lastToast(plr: Player): any
	return lastToast[plr]
end

local function send(plr: Player, msg: any)
	if typeof(msg) == "table" and msg.kind == "toast" then lastToast[plr] = msg end
	local r = remote
	if r and plr.Parent then
		pcall(function() r:FireClient(plr, msg) end)
	end
end

function Inventory.toast(plr: Player, head: string, sub: string?)
	send(plr, { kind = "toast", head = head, sub = sub or "" })
end

local function bagItems(plr: Player): { any }
	local s = stateOf(plr)
	pruneBag(s)
	local items = {}
	for _, e in ipairs(s.bag) do
		table.insert(items, { key = e.key, label = labelOf(e.tools[1]), count = #e.tools })
	end
	return items
end

local function sendBag(plr: Player)
	send(plr, { kind = "bag", items = bagItems(plr) })
end

-- (2026-10-21): "IN THE BAG", small, by the BAG key (Hotbar.client's chip)
local function toastBagged(plr: Player, label: string?)
	local h, sub = line("IN_BAG", "IN THE BAG", "")
	send(plr, { kind = "toast", style = "bag", head = h, sub = if label and label ~= "" then label else sub })
end
Inventory._toastBagged = toastBagged

local function autoBag(): boolean
	return cfg().AUTO_BAG ~= false
end
Inventory.autoBag = autoBag

local function toastFull(plr: Player, bagged: boolean, label: string?)
	if bagged then
		toastBagged(plr, label)
	else
		local h, s = line("FULL", "HOTBAR FULL", "Three things. You have two hands.")
		Inventory.toast(plr, h, s)
	end
end

-- the refusal on its own, for a giver that checks canTake() first
function Inventory.toastFull(plr: Player)
	toastFull(plr, false)
end

-- ─────────────────────────────────────────────────────────────────────
-- the hotbar's own bookkeeping
-- ─────────────────────────────────────────────────────────────────────
local onLeft: (Player, Tool) -> ()

local function equip(plr: Player, tool: Tool)
	local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 then
		pcall(function() hum:EquipTool(tool) end)
		-- 2026-10-06: remember it now; under deferred signals the
		-- AncestryChanged that would say so can arrive after a Destroy()
		if tool.Parent == plr.Character then lastHeld[tool] = true end
	end
end

-- Make `tool` the top of its stack in `slot`, and watch it leave.
local function admit(plr: Player, tool: Tool, slot: number)
	admitted[tool] = plr
	tool:SetAttribute("BSSlot", slot)
	if tool:GetAttribute("BSLabel") == nil then
		tool:SetAttribute("BSLabel", labelOf(tool))
	end
	local old = toolConns[tool]
	if old then old:Disconnect() end
	toolConns[tool] = tool.AncestryChanged:Connect(function()
		if moving[tool] then return end
		if inHotbar(plr, tool) then
			lastHeld[tool] = plr.Character ~= nil and tool.Parent == plr.Character
			return
		end
		-- deferred: a Destroy() mid-handler, and a respawn, settle first
		task.defer(function()
			if moving[tool] or inHotbar(plr, tool) then return end
			onLeft(plr, tool)
		end)
	end)
	-- 2026-10-06: under deferred signals a Destroy() disconnects the handler
	-- above before its queued AncestryChanged runs, so the next one in the
	-- stack never stepped up (Hotbar suite, "stacking"). Destroying is the
	-- one event Roblox still delivers for a destroyed instance.
	tool.Destroying:Connect(function()
		if moving[tool] then return end
		-- still parented here: whether it was in the hand is read now (a
		-- deferred equip may not have reached the AncestryChanged handler)
		if plr.Character ~= nil and tool.Parent == plr.Character then lastHeld[tool] = true end
		task.defer(function()
			if admitted[tool] == plr then onLeft(plr, tool) end
		end)
	end)
	lastHeld[tool] = plr.Character ~= nil and tool.Parent == plr.Character
	setCount(plr, tool)
end

-- The top of a stack left the hotbar (eaten, thrown, destroyed, taken
-- back). The next one in the stack takes the same slot.
onLeft = function(plr: Player, tool: Tool)
	local c = toolConns[tool]
	if c then c:Disconnect() toolConns[tool] = nil end
	if admitted[tool] ~= plr then return end
	admitted[tool] = nil
	local s = states[plr]
	if not s or s.resetting or not plr.Parent then return end
	local key = Inventory.keyOf(tool)
	local slot = tonumber(tool:GetAttribute("BSSlot")) or freeSlot(plr)
	local wasHeld = lastHeld[tool] == true
	local list = pruneSpares(s, key)
	-- someone put another of the same straight back (a re-give): that is the top now
	local still = liveByKey(plr)[key]
	if still then
		if not admitted[still] then admit(plr, still, tonumber(still:GetAttribute("BSSlot")) or slot or 1) end
		return
	end
	local nextTool = table.remove(list, 1)
	if not nextTool or not slot then return end
	local bp = backpackOf(plr)
	if not bp then
		table.insert(list, 1, nextTool)
		return
	end
	moving[nextTool] = true
	nextTool.Parent = bp
	moving[nextTool] = nil
	admit(plr, nextTool, slot)
	if wasHeld then equip(plr, nextTool) end
end

-- ─────────────────────────────────────────────────────────────────────
-- giving
-- ─────────────────────────────────────────────────────────────────────
local putInBag: (Player, State, Tool, string) -> ()

--[[
	(2026-10-21) MAKE ROOM. The stack to move into the bag so `forKey` can
	have a slot: the one in the hand, else the highest slot (never a slot
	kept for a thing that is away, Inventory.hold). Pure over a snapshot so
	the Hotbar suite checks the rule: `slots` = { [slot] = key }, `heldKey`
	the key in the hand (or nil), `away` = { [key] = slot }. Returns the key
	to bag, or nil when nothing can move.
]]
function Inventory.pickDisplaced(slots: { [number]: string }, heldKey: string?, away: { [string]: number }?, forKey: string?): string?
	local kept = {}
	for k, sl in pairs(away or {}) do
		if k ~= forKey then kept[sl] = true end
	end
	if heldKey and heldKey ~= forKey then
		for sl, k in pairs(slots) do
			if k == heldKey and not kept[sl] then return k end
		end
	end
	local best, bestSlot = nil, -1
	for sl, k in pairs(slots) do
		if k ~= forKey and not kept[sl] and sl > bestSlot then best, bestSlot = k, sl end
	end
	return best
end

-- Bag one stack to free a slot for `forKey`. Returns (slot, the bagged label).
local function makeRoom(plr: Player, s: State, forKey: string, except: Tool?): (number?, string?)
	local slots: { [number]: string } = {}
	local tops: { [string]: Tool } = {}
	for k, t in pairs(liveByKey(plr, except)) do
		local sl = tonumber(t:GetAttribute("BSSlot"))
		if sl then
			slots[sl] = k
			tops[k] = t
		end
	end
	local char = plr.Character
	local inHand = char and char:FindFirstChildOfClass("Tool")
	local heldKey = if inHand and inHand ~= except then Inventory.keyOf(inHand) else nil
	local key = Inventory.pickDisplaced(slots, heldKey, s.held, forKey)
	if not key then return nil, nil end
	local top = tops[key]
	local slot = tonumber(top:GetAttribute("BSSlot"))
	local label = labelOf(top)
	-- the whole stack goes, as PUT AWAY does
	local spares = pruneSpares(s, key)
	s.spares[key] = {}
	local c = toolConns[top]
	if c then
		c:Disconnect()
		toolConns[top] = nil
	end
	putInBag(plr, s, top, key)
	local e = bagFind(s, key)
	if e then
		for _, t in ipairs(spares) do table.insert(e.tools, t) end
	end
	top:SetAttribute("BSStackCount", nil)
	return slot, label
end
local function isUnique(tool: Tool, opts: any): boolean
	if opts and opts.unique ~= nil then return opts.unique == true end
	-- a cosmetic is one of a kind: a second money gun is nothing
	return tool:GetAttribute("BSCosmetic") ~= nil
end

putInBag = function(plr: Player, s: State, tool: Tool, key: string)
	moving[tool] = true
	tool:SetAttribute("BSSlot", nil)
	tool.Parent = s.folder
	moving[tool] = nil
	admitted[tool] = nil
	local e = bagFind(s, key)
	if e then
		table.insert(e.tools, tool)
	else
		table.insert(s.bag, { key = key, tools = { tool } })
	end
end

function Inventory.give(plr: Player, tool: Tool, opts: any?): (boolean, string)
	local o = opts or {}
	if typeof(tool) ~= "Instance" or not tool:IsA("Tool") then return false, "nobody" end
	if typeof(plr) ~= "Instance" or not plr:IsA("Player") or not plr.Parent then
		tool:Destroy()
		return false, "nobody"
	end
	local bp = backpackOf(plr)
	if not bp then
		tool:Destroy()
		return false, "nobody"
	end
	local s = stateOf(plr)
	if typeof(o.key) == "string" then tool:SetAttribute("BSStackKey", o.key) end
	if typeof(o.label) == "string" then tool:SetAttribute("BSLabel", o.label) end
	if tool:GetAttribute("BSLabel") == nil then tool:SetAttribute("BSLabel", labelOf(tool)) end
	local key = Inventory.keyOf(tool)
	local unique = isUnique(tool, o)
	-- HOOP v3 (2026-10-15): a hold is for the thing coming back; if another
	-- of it is already carried (step 1 or 2), the kept slot is let go
	if s.held[key] and (liveByKey(plr, tool)[key] or bagFind(s, key)) then
		s.held[key] = nil
		Inventory._syncAway(plr)
	end

	-- 1. already in the hotbar: stack it (or it is one of a kind: keep the one you have)
	local live = liveByKey(plr, tool)[key]
	if live then
		if unique then
			tool:Destroy()
			if o.equip then equip(plr, live) end
			return true, "have"
		end
		local list = pruneSpares(s, key)
		if 1 + #list >= maxStack() then
			tool:Destroy()
			if not o.quiet then
				local h, sub = line("STACK_FULL", "THAT IS ENOUGH", "Nine is plenty.")
				Inventory.toast(plr, h, sub)
			end
			return false, "stackfull"
		end
		moving[tool] = true
		tool:SetAttribute("BSSlot", nil)
		tool.Parent = s.folder
		moving[tool] = nil
		table.insert(list, tool)
		if not admitted[live] then
			admit(plr, live, tonumber(live:GetAttribute("BSSlot")) or freeSlot(plr, live) or 1)
		end
		setCount(plr, live)
		if o.equip then equip(plr, live) end
		return true, "stacked"
	end

	-- 2. in the bag already
	local entry = bagFind(s, key)
	if entry then
		if unique then
			tool:Destroy()
			return true, "have"
		end
		table.insert(entry.tools, tool)
		moving[tool] = true
		tool.Parent = s.folder
		moving[tool] = nil
		-- room in the hotbar: the whole stack comes out with it
		if distinct(plr) < Inventory.slots() then
			Inventory.unstash(plr, key, o.equip == true)
			return true, "stacked"
		end
		-- (2026-10-21): wanted in the hand: make room (the swap) and take it out
		if o.equip and autoBag() and o.overflow ~= "refuse" then
			local okU = Inventory.unstash(plr, key, true)
			if okU then return true, "stacked" end
		end
		if not o.quiet then toastFull(plr, true, labelOf(tool)) end
		sendBag(plr)
		return true, "bagged"
	end

	-- 3. a new thing: is there a slot? HOOP v3 (2026-10-15): a held key
	-- (Inventory.hold) comes back into the slot kept for it
	local heldSlot: number? = s.held[key]
	local slot: number? = nil
	if heldSlot then
		for _, t in ipairs(liveTools(plr)) do
			if t ~= tool and tonumber(t:GetAttribute("BSSlot")) == heldSlot then heldSlot = nil break end
		end
		s.held[key] = nil
		Inventory._syncAway(plr)
	end
	if heldSlot then
		slot = heldSlot
	elseif distinct(plr, tool, key) < Inventory.slots() then
		slot = freeSlot(plr, tool, key)
	end
	-- (2026-10-21): a full hotbar never refuses. Wanted in the hand: the held
	-- (or last) stack goes in the bag and this takes its slot. Otherwise this
	-- goes in the bag. Only overflow = "refuse" (or AUTO_BAG off) refuses.
	local swappedOut: string? = nil
	if not slot and o.equip and autoBag() and o.overflow ~= "refuse" then
		slot, swappedOut = makeRoom(plr, s, key, tool)
	end
	if not slot then
		if o.overflow == "bag" or (autoBag() and o.overflow ~= "refuse") then
			putInBag(plr, s, tool, key)
			if not o.quiet then toastFull(plr, true, labelOf(tool)) end
			sendBag(plr)
			return true, "bagged"
		end
		tool:Destroy()
		if not o.quiet then toastFull(plr, false) end
		return false, "full"
	end
	if swappedOut then
		if not o.quiet then toastBagged(plr, swappedOut) end
		sendBag(plr)
	end
	moving[tool] = true
	tool.Parent = bp
	moving[tool] = nil
	admit(plr, tool, slot)
	if o.equip then equip(plr, tool) end
	return true, "given"
end

-- Straight into the bag, quietly (the spawn kit past SPAWN_FILL). A
-- one-of-a-kind thing already carried is dropped. (ok, why)
function Inventory.giveToBag(plr: Player, tool: Tool): (boolean, string)
	if typeof(plr) ~= "Instance" or not plr:IsA("Player") or not plr.Parent then
		tool:Destroy()
		return false, "nobody"
	end
	local s = stateOf(plr)
	if tool:GetAttribute("BSLabel") == nil then tool:SetAttribute("BSLabel", labelOf(tool)) end
	local key = Inventory.keyOf(tool)
	if isUnique(tool, nil) and (liveByKey(plr, tool)[key] or bagFind(s, key)) then
		tool:Destroy()
		return true, "have"
	end
	putInBag(plr, s, tool, key)
	sendBag(plr)
	return true, "bagged"
end

-- Would a NEW thing (or one more of `key`) fit right now?
function Inventory.canTake(plr: Player, key: string?): boolean
	if key then
		local live = liveByKey(plr)[key]
		if live then return true end
	end
	return distinct(plr, nil, key) < Inventory.slots()
end

-- HOOP v3 (2026-10-15): keep a slot free while its thing is away
function Inventory._syncAway(plr: Player)
	local s = states[plr]
	local slot: number? = nil
	if s then
		for _, sl in pairs(s.held) do
			slot = if slot then math.min(slot, sl) else sl
		end
	end
	if plr.Parent then plr:SetAttribute("BSHotbarAway", slot) end
end

function Inventory.hold(plr: Player, key: string, slot: number?): boolean
	if typeof(plr) ~= "Instance" or not plr:IsA("Player") or not plr.Parent then return false end
	local n = tonumber(slot)
	if not n or n < 1 or n > Inventory.slots() then return false end
	local s = stateOf(plr)
	s.held[key] = math.floor(n)
	Inventory._syncAway(plr)
	return true
end

function Inventory.unhold(plr: Player, key: string)
	local s = states[plr]
	if not s or s.held[key] == nil then return end
	s.held[key] = nil
	Inventory._syncAway(plr)
end

function Inventory.has(plr: Player, key: string): (string?, Tool?)
	local live = liveByKey(plr)[key]
	if live then return "hotbar", live end
	local s = states[plr]
	if s then
		local e = bagFind(s, key)
		if e then return "bag", e.tools[1] end
	end
	return nil, nil
end

function Inventory.count(plr: Player, key: string): number
	local n = 0
	for _, t in ipairs(liveTools(plr)) do
		if Inventory.keyOf(t) == key then n += 1 end
	end
	local s = states[plr]
	if s then
		n += #pruneSpares(s, key)
		local e = bagFind(s, key)
		if e then n += #e.tools end
	end
	return n
end

-- Everything of `key`, out of the hotbar, the spares and the bag, NOT
-- destroyed (parent nil). The caller owns them now.
function Inventory.detach(plr: Player, key: string): { Tool }
	local out = {}
	local s = stateOf(plr)
	local list = pruneSpares(s, key)
	s.spares[key] = {}
	for _, t in ipairs(list) do moving[t] = true t.Parent = nil moving[t] = nil table.insert(out, t) end
	for _, t in ipairs(liveTools(plr)) do
		if Inventory.keyOf(t) == key then
			moving[t] = true
			t.Parent = nil
			moving[t] = nil
			admitted[t] = nil
			local c = toolConns[t]
			if c then c:Disconnect() toolConns[t] = nil end
			t:SetAttribute("BSSlot", nil)
			table.insert(out, t)
		end
	end
	local e, i = bagFind(s, key)
	if e and i then
		table.remove(s.bag, i)
		for _, t in ipairs(e.tools) do moving[t] = true t.Parent = nil moving[t] = nil table.insert(out, t) end
		sendBag(plr)
	end
	return out
end

function Inventory.remove(plr: Player, key: string): number
	local tools = Inventory.detach(plr, key)
	for _, t in ipairs(tools) do t:Destroy() end
	return #tools
end

-- The held stack (or the stack of `key`) into the bag.
function Inventory.stash(plr: Player, key: string?): (boolean, string)
	local s = stateOf(plr)
	local top: Tool? = nil
	if key then
		top = liveByKey(plr)[key]
	else
		local char = plr.Character
		top = char and char:FindFirstChildOfClass("Tool") or nil
	end
	if not top then return false, "nothing" end
	local k = Inventory.keyOf(top)
	local spares = pruneSpares(s, k)
	s.spares[k] = {}
	local c = toolConns[top]
	if c then c:Disconnect() toolConns[top] = nil end
	putInBag(plr, s, top, k)
	local e = bagFind(s, k)
	if e then
		for _, t in ipairs(spares) do table.insert(e.tools, t) end
	end
	top:SetAttribute("BSStackCount", nil)
	sendBag(plr)
	return true, "stashed"
end

-- A bag stack into a free slot (in the hand unless `noEquip`... `equipIt` defaults true).
function Inventory.unstash(plr: Player, key: string, equipIt: boolean?): (boolean, string)
	local s = stateOf(plr)
	local e, i = bagFind(s, key)
	if not e or not i then return false, "nothing" end
	local bp = backpackOf(plr)
	if not bp then return false, "nobody" end
	local live = liveByKey(plr)[key]
	local freed: number? = nil
	if not live and distinct(plr) >= Inventory.slots() then
		-- (2026-10-21): TAKE OUT with a full hotbar swaps: the held (or last)
		-- stack goes in the bag, this one takes its slot. No more "put
		-- something in the bag first".
		local swapped: string? = nil
		if autoBag() then
			-- this entry leaves the bag first, so makeRoom's bagging cannot merge into it
			table.remove(s.bag, i)
			freed, swapped = makeRoom(plr, s, key, nil)
			table.insert(s.bag, math.min(i, #s.bag + 1), e)
		end
		if not freed then
			local h, sub = line("FULL_TAKE", "HOTBAR FULL", "Put something in the bag first.")
			Inventory.toast(plr, h, sub)
			return false, "full"
		end
		toastBagged(plr, swapped)
		local e2, i2 = bagFind(s, key)
		if not e2 or not i2 then return false, "nothing" end
		e, i = e2, i2
	end
	table.remove(s.bag, i)
	local tools = e.tools
	if live then
		-- already a stack of it in the hotbar: these join it
		local list = pruneSpares(s, key)
		for _, t in ipairs(tools) do table.insert(list, t) end
		setCount(plr, live)
		if equipIt ~= false then equip(plr, live) end
	else
		local top = table.remove(tools, 1) :: Tool
		local slot = freed or freeSlot(plr) or 1
		s.spares[key] = tools
		moving[top] = true
		top.Parent = bp
		moving[top] = nil
		admit(plr, top, slot)
		if equipIt ~= false then equip(plr, top) end
	end
	sendBag(plr)
	return true, "taken"
end

function Inventory.snapshot(plr: Player): any
	local slots = {}
	for k, t in pairs(liveByKey(plr)) do
		local sl = tonumber(t:GetAttribute("BSSlot")) or 0
		slots[sl] = { key = k, label = labelOf(t), count = tonumber(t:GetAttribute("BSStackCount")) or 1 }
	end
	local held = {}
	local hs = states[plr]
	if hs then
		for k, sl in pairs(hs.held) do held[k] = sl end
	end
	return { slots = slots, bag = bagItems(plr), distinct = distinct(plr), held = held }
end

-- ─────────────────────────────────────────────────────────────────────
-- strays: a Tool that arrived without going through give()
-- ─────────────────────────────────────────────────────────────────────
local function admitStray(plr: Player, tool: Tool)
	if admitted[tool] or moving[tool] then return end
	if not inHotbar(plr, tool) then return end
	local s = stateOf(plr)
	if s.resetting then return end
	local key = Inventory.keyOf(tool)
	local live = liveByKey(plr, tool)[key]
	if live and admitted[live] then
		if isUnique(tool, nil) then
			tool:Destroy()
			return
		end
		-- the same thing again: it joins the stack
		moving[tool] = true
		tool:SetAttribute("BSSlot", nil)
		tool.Parent = s.folder
		moving[tool] = nil
		table.insert(pruneSpares(s, key), tool)
		setCount(plr, live)
		return
	end
	local slot = if distinct(plr, tool) < Inventory.slots() then freeSlot(plr, tool) else nil
	if not slot then
		putInBag(plr, s, tool, key)
		toastFull(plr, true, labelOf(tool))
		sendBag(plr)
		return
	end
	admit(plr, tool, slot)
end

local watched: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function watchContainer(plr: Player, s: State, where: Instance)
	if watched[where] then return end
	watched[where] = true
	table.insert(s.conns, where.ChildAdded:Connect(function(c)
		if c:IsA("Tool") and not admitted[c] and not moving[c] then
			task.defer(admitStray, plr, c)
		end
	end))
	for _, c in ipairs(where:GetChildren()) do
		if c:IsA("Tool") and not admitted[c] then task.defer(admitStray, plr, c) end
	end
end

local function onPlayer(plr: Player)
	local s = stateOf(plr)
	local function onChar(char: Model)
		s.resetting = false
		watchContainer(plr, s, char)
		local bp = plr:FindFirstChildOfClass("Backpack") or plr:WaitForChild("Backpack", 10)
		if bp then watchContainer(plr, s, bp) end
		sendBag(plr)
	end
	table.insert(s.conns, plr.CharacterAdded:Connect(onChar))
	table.insert(s.conns, plr.CharacterRemoving:Connect(function()
		-- the body (and Roblox's backpack) is going: the stacks go with it,
		-- like the default backpack. The bag stays.
		s.resetting = true
		for k, list in pairs(s.spares) do
			for _, t in ipairs(list) do if t.Parent then t:Destroy() end end
			s.spares[k] = {}
		end
		-- HOOP v3 (2026-10-15): whatever was away does not come back to a new body
		table.clear(s.held)
		Inventory._syncAway(plr)
	end))
	if plr.Character then task.spawn(onChar, plr.Character) end
end

local function onLeaving(plr: Player)
	local s = states[plr]
	if not s then return end
	for _, c in ipairs(s.conns) do c:Disconnect() end
	s.folder:Destroy()
	states[plr] = nil
end

-- ─────────────────────────────────────────────────────────────────────
-- the remote
-- ─────────────────────────────────────────────────────────────────────
local ACTS = { hello = true, stash = true, take = true }

local function onRequest(plr: Player, req: any)
	if typeof(req) ~= "table" then return end
	local act = req.act
	if typeof(act) ~= "string" or not ACTS[act] then return end
	if act == "hello" then
		sendBag(plr)
	elseif act == "stash" then
		local key = req.key
		if key ~= nil and (typeof(key) ~= "string" or #key > 64) then return end
		Inventory.stash(plr, key)
	elseif act == "take" then
		local key = req.key
		if typeof(key) ~= "string" or #key > 64 then return end
		Inventory.unstash(plr, key, true)
	end
end
Inventory._onRequest = onRequest -- tests

local started = false
function Inventory.start()
	if started or not RunService:IsServer() then return end
	started = true
	local folder = ReplicatedStorage:WaitForChild("Remotes", 10)
	if folder then
		local ev = folder:FindFirstChild("HotbarEvent")
		if not ev then
			ev = Instance.new("RemoteEvent")
			ev.Name = "HotbarEvent"
			ev.Parent = folder
		end
		remote = ev :: RemoteEvent
		local okG, Guard = pcall(function() return require(script.Parent:FindFirstChild("RemoteGuard") :: any) :: any end)
		local handler: (any, any) -> ()
		if okG and Guard and Guard.wrap then
			handler = Guard.wrap("HotbarEvent", onRequest)
		else
			handler = function(p: any, r: any) pcall(onRequest, p, r) end
		end
		(ev :: RemoteEvent).OnServerEvent:Connect(handler)
	end
	Players.PlayerAdded:Connect(onPlayer)
	Players.PlayerRemoving:Connect(onLeaving)
	for _, p in ipairs(Players:GetPlayers()) do task.spawn(onPlayer, p) end
end

if RunService:IsServer() then
	task.spawn(function()
		local ok, err = pcall(Inventory.start)
		if not ok then warn("[Inventory] failed to start: " .. tostring(err)) end
	end)
end

return Inventory
