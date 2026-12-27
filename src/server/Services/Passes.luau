--!strict
--[[
	Passes — what four of the Robux passes actually give (lane L3a, 2026-10-04).

	Each row in Config.ROBUX promises something before it is bought. This
	service, with Save (loadouts, the typed nameplate) and Wardrobe (four
	suits), is what makes those promises true, so each row's
	Config.PURCHASES.DELIVERS flag can be honest:

	  PASS_WARDROBE    "Four suits that should not be worn to work."
	                   Wardrobe builds them (SUIT_VELVET, SUIT_LAME,
	                   SUIT_PYJAMAS, SUIT_VELOUR, Config.PASS_COSMETICS);
	                   Save wears them only while the pass is owned (the
	                   ownership hook is set here). A grant re-dresses.

	  PASS_GOLD_FLEX   "A gold finish for the money gun, and the notes it
	                   fires carry your face." Every MGN_MoneyGun this player
	                   holds or carries is gilded (polished gold, a glint);
	                   the Player attribute BSGoldFlex tells every client to
	                   print the shooter's avatar headshot on the notes
	                   (client/Interact.client.luau, the MONEY_SHOT branch).

	  PASS_LOADOUT     "Save three full loadouts and switch between them in
	                   the shop." Save:saveLoadout / wearLoadout, gated here;
	                   the menu shop's LOADOUTS section is the switcher.

	  PASS_FLOOR_BOSS  "The corner desk, gold on everything, and a nameplate
	                   you type yourself." The corner desk is Studio geometry
	                   (Furnishings.FBD_CornerDesk, built from code by Services/CornerDesk at boot when missing)
	                   reserved for owners: anyone else who sits is stood up
	                   beside it. While an owner sits, EVERYTHING at the desk
	                   turns gold (desk, chair, monitor, phone, lamp, rug, and
	                   the owner's own desk props), and the wedge and the
	                   plaque carry their nameplate.

	── THE NAMEPLATE AND MODERATION (OPEN_ITEMS A20) ───────────────────
	Player-typed text on an object other players can read. Every time it is
	shown it goes through TextService:FilterStringAsync(text, userId,
	PublicChat) and GetNonChatStringForBroadcastAsync — never the raw text,
	never a cached result from another session. If the filter errors, the
	plate shows the player's DisplayName instead (never the raw text). Typing
	is rate-limited, capped at Config.PASSES.PLATE_MAX characters, and text
	the filter will not pass at all is refused rather than stored.

	── OWNERSHIP ───────────────────────────────────────────────────────
	Always Purchases: `ownsPassCached` (non-yielding, for anything that runs
	on a spawn or a sync) or `ownsPass` (yields, for a request). Studio dev
	grants live in Purchases (`devGrantPass`), so everything sees them the
	same way. Nothing this service gives is written into `cosmetics`.

	── WIRED BY MAIN (one guarded block) ───────────────────────────────
	    local passes = Passes.new({ purchases = purchases, save = save })
	    passes:start()
	    passes:registerDevActions(devPanel)
	Everything comes in through deps; the test suite builds one over fakes.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Names = require(Shared:WaitForChild("Names"))

local PS = (Config :: any).PASSES or {}

local GOLD: Color3 = PS.GOLD or Color3.fromRGB(236, 186, 48)
local GOLD_REFLECT: number = tonumber(PS.GOLD_REFLECT) or 0.32
local CORNER = tostring(PS.CORNER_DESK or "FBD_CornerDesk")
local PLATE_REST = tostring(PS.PLATE_REST or "RESERVED")
local PLAQUE_REST = tostring(PS.PLAQUE_REST or "THE CORNER DESK")
local PLATE_COOLDOWN = 3   -- seconds between nameplate edits, per player

local SKU = {
	WARDROBE = "PASS_WARDROBE",
	GOLD = "PASS_GOLD_FLEX",
	LOADOUT = "PASS_LOADOUT",
	BOSS = "PASS_FLOOR_BOSS",
}

local Passes = {}
Passes.__index = Passes
Passes.SKU = SKU

export type Deps = {
	purchases: any,
	save: any,
	wardrobe: any?,   -- told to re-scan stations when the desk is built at boot
	interactables: any?, -- M1 (2026-10-05): Gold Flex lends the money gun (Interactables:lend)
	-- tests: replace the moderation call and the Studio check
	filter: ((string, number) -> string)?,
	isStudio: (() -> boolean)?,
	clock: (() -> number)?,
}

function Passes.new(deps: Deps)
	local self = setmetatable({}, Passes)
	self.purchases = deps.purchases
	self.save = deps.save
	self.wardrobe = deps.wardrobe
	self.interactables = deps.interactables   -- M1 (2026-10-05)
	self.lent = {} :: { [number]: boolean }   -- M1: userId -> the gun is on loan from the pass
	self.filterFn = deps.filter or function(text: string, userId: number): string
		local result = TextService:FilterStringAsync(text, userId, Enum.TextFilterContext.PublicChat)
		return result:GetNonChatStringForBroadcastAsync()
	end
	self.isStudio = deps.isStudio or function() return RunService:IsStudio() end
	self.clock = deps.clock or os.clock

	self.desk = nil :: Model?
	self.seat = nil :: Seat?
	self.boss = nil :: Player?        -- the owner sitting at the corner desk
	self.gilded = {} :: { [Instance]: boolean }
	self.plateCache = {} :: { [number]: { raw: string, shown: string } }
	self.lastPlateEdit = {} :: { [number]: number }
	self.conns = {} :: { RBXScriptConnection }
	self.started = false
	return self
end

-- ─────────────────────────────────────────────────────────────────────
-- ownership
-- ─────────────────────────────────────────────────────────────────────
function Passes:ownsCached(plr: Player, sku: string): boolean
	local pu = self.purchases
	if not pu then return false end
	local ok, res = pcall(function() return pu:ownsPassCached(plr, sku) end)
	return ok and res == true
end

-- Yields on a cache miss for a pass with a real id.
function Passes:owns(plr: Player, sku: string): boolean
	if self:ownsCached(plr, sku) then return true end
	local pu = self.purchases
	if not pu then return false end
	local ok, res = pcall(function() return pu:ownsPass(plr, sku) end)
	return ok and res == true
end

-- ─────────────────────────────────────────────────────────────────────
-- gold: one finish for the gun and the desk. The original look is kept in
-- attributes on each part, so taking it off is exact.
-- ─────────────────────────────────────────────────────────────────────
local KEEP = { "Bills", "Bore", "Muzzle", "Screen", "Engraving" }

local function keepsItsColour(p: BasePart): boolean
	if p:GetAttribute("BSNoGild") then return true end
	if p.Transparency >= 0.95 then return true end
	for _, k in ipairs(KEEP) do
		if string.find(p.Name, k, 1, true) then return true end
	end
	return false
end

function Passes.gildPart(p: BasePart)
	if p:GetAttribute("BSGilt") or keepsItsColour(p) then return end
	p:SetAttribute("BSGilt", true)
	p:SetAttribute("BSGiltColor", p.Color)
	p:SetAttribute("BSGiltMaterial", p.Material.Name)
	p:SetAttribute("BSGiltReflect", p.Reflectance)
	p.Color = GOLD
	p.Material = Enum.Material.Foil
	p.Reflectance = GOLD_REFLECT
end

function Passes.ungildPart(p: BasePart)
	if not p:GetAttribute("BSGilt") then return end
	local c = p:GetAttribute("BSGiltColor")
	local m = p:GetAttribute("BSGiltMaterial")
	local r = p:GetAttribute("BSGiltReflect")
	if typeof(c) == "Color3" then p.Color = c end
	if typeof(m) == "string" then
		local ok, mat = pcall(function() return (Enum.Material :: any)[m] end)
		if ok and mat then p.Material = mat end
	end
	if typeof(r) == "number" then p.Reflectance = r end
	p:SetAttribute("BSGilt", nil)
	p:SetAttribute("BSGiltColor", nil)
	p:SetAttribute("BSGiltMaterial", nil)
	p:SetAttribute("BSGiltReflect", nil)
end

function Passes.gild(root: Instance)
	if root:IsA("BasePart") then Passes.gildPart(root) end
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") then Passes.gildPart(d) end
	end
end

function Passes.ungild(root: Instance)
	if root:IsA("BasePart") then Passes.ungildPart(root) end
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") then Passes.ungildPart(d) end
	end
end

-- ═════════════════════════════════════════════════════════════════════
-- PASS_GOLD_FLEX
-- ═════════════════════════════════════════════════════════════════════
local GLINT = "BS_GoldGlint"

local function isMoneyGun(inst: Instance): boolean
	return inst:IsA("Tool") and (inst:GetAttribute("BSCosmetic") == "MONEY_GUN" or inst.Name == "MGN_MoneyGun")
end

function Passes:_finishGun(tool: Tool, on: boolean)
	if on then
		Passes.gild(tool)
		local handle = tool:FindFirstChild("Handle") or tool:FindFirstChild("MGN_Body") or tool:FindFirstChildWhichIsA("BasePart")
		if handle and not handle:FindFirstChild(GLINT) then
			-- a little light and a slow glint: polished, not lit up
			local glow = Instance.new("PointLight")
			glow.Name = GLINT
			glow.Color = GOLD
			glow.Brightness = 0.7
			glow.Range = 5
			glow.Parent = handle
			local spark = Instance.new("ParticleEmitter")
			spark.Name = GLINT .. "Spark"
			spark.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			spark.Color = ColorSequence.new(GOLD)
			spark.LightEmission = 0.8
			spark.Size = NumberSequence.new(0.12, 0)
			spark.Lifetime = NumberRange.new(0.35, 0.6)
			spark.Rate = 2.5
			spark.Speed = NumberRange.new(0.2, 0.5)
			spark.SpreadAngle = Vector2.new(180, 180)
			spark.Parent = handle
		end
		tool:SetAttribute("BSGoldFlex", true)
	else
		Passes.ungild(tool)
		for _, d in ipairs(tool:GetDescendants()) do
			if d.Name == GLINT or d.Name == GLINT .. "Spark" then d:Destroy() end
		end
		tool:SetAttribute("BSGoldFlex", nil)
	end
end

-- Re-state the gun finish and the face attribute for one player. Cheap and
-- idempotent: runs on spawn, on every tool landing in the backpack, and
-- whenever the pass changes hands.
function Passes:refreshGoldFlex(plr: Player)
	local on = self:ownsCached(plr, SKU.GOLD)
	plr:SetAttribute("BSGoldFlex", if on then true else nil)
	-- M1 (2026-10-05), quick win Q3: the pass INCLUDES the money gun, lent
	-- while it is owned, so a buyer without the Cash gun is never sold a
	-- finish for nothing. Taken back (only if it was on loan) when it ends.
	local it = self.interactables
	if it and it.lend then
		if on then
			local okL = pcall(function() it:lend(plr, "MONEY_GUN", true) end)
			if okL then self.lent[plr.UserId] = true end
		elseif self.lent[plr.UserId] then
			self.lent[plr.UserId] = nil
			pcall(function() it:lend(plr, "MONEY_GUN", false) end)
		end
	end
	-- (a list built by insert: a table literal with a nil in it stops ipairs)
	local places: { Instance } = {}
	for _, w in ipairs({ "Backpack", "StarterGear" }) do
		local f = plr:FindFirstChild(w)
		if f then table.insert(places, f) end
	end
	if plr.Character then table.insert(places, plr.Character) end
	for _, where in ipairs(places) do
		for _, c in ipairs(where:GetChildren()) do
			if isMoneyGun(c) then self:_finishGun(c :: Tool, on) end
		end
	end
end

function Passes:_watchPlayer(plr: Player)
	local function onTool(c: Instance)
		if isMoneyGun(c) then
			-- whatever the gun did on the way here, it arrives finished
			self:_finishGun(c :: Tool, self:ownsCached(plr, SKU.GOLD))
		end
	end
	local function watchContainer(where: Instance?)
		if not where then return end
		table.insert(self.conns, where.ChildAdded:Connect(onTool))
	end
	local function onChar(char: Model)
		watchContainer(char)
		watchContainer(plr:WaitForChild("Backpack", 10))
		task.defer(function() self:refreshGoldFlex(plr) end)
	end
	table.insert(self.conns, plr.CharacterAdded:Connect(onChar))
	if plr.Character then onChar(plr.Character) end
	-- a real pass id: ask once now so the cache knows by the first shot
	task.spawn(function()
		local row = Config.robuxBySku(SKU.GOLD)
		if row and (tonumber(row.id) or 0) > 0 then
			self:owns(plr, SKU.GOLD)
			self:refreshGoldFlex(plr)
		end
	end)
end

-- ═════════════════════════════════════════════════════════════════════
-- PASS_FLOOR_BOSS: the nameplate
-- ═════════════════════════════════════════════════════════════════════

-- Run text through the moderation filter. (ok, shown). Never yields the raw
-- text back on failure.
function Passes:filter(text: string, userId: number): (boolean, string)
	local ok, res = pcall(self.filterFn, text, userId)
	if ok and typeof(res) == "string" then return true, res end
	return false, ""
end

local function allHashed(s: string): boolean
	return s:gsub("[#%s]", "") == ""
end

-- What the corner desk says for this player: their filtered nameplate, or
-- their DisplayName if they never typed one or the filter is down. YIELDS
-- (the filter is a web call); cached per raw text for the session.
function Passes:plateFor(plr: Player): string
	local raw = ""
	if self.save and self.save.plateOf then
		local ok, r = pcall(function() return self.save:plateOf(plr) end)
		if ok and typeof(r) == "string" then raw = r end
	end
	if raw == "" then return string.upper(Names.of(plr)) end
	local hit = self.plateCache[plr.UserId]
	if hit and hit.raw == raw then return hit.shown end
	local ok, shown = self:filter(raw, plr.UserId)
	if not ok or allHashed(shown) then
		return string.upper(Names.of(plr))
	end
	shown = string.upper(shown)
	self.plateCache[plr.UserId] = { raw = raw, shown = shown }
	return shown
end

--[[
	Type a nameplate. Owner only, rate-limited, filtered BEFORE it is stored:
	text the filter refuses outright is not kept. An empty string clears it
	(the plate goes back to your DisplayName). Returns the reply the shop's
	panel prints.
]]
function Passes:setPlate(plr: Player, text: any): any
	-- PRELIVE (2026-10-22): the teleport window (Save:inTransit): never filtered, never engraved
	local sv: any = self.save
	if sv and sv.inTransit and sv:inTransit(plr) then
		return { ok = false, message = sv.IN_TRANSIT_MESSAGE or "The trip is under way. Try again when you land." }
	end
	if not self:owns(plr, SKU.BOSS) then
		return { ok = false, message = "The nameplate comes with The Floor Boss pass" }
	end
	local now = self.clock()
	local last = self.lastPlateEdit[plr.UserId]
	if last and now - last < PLATE_COOLDOWN then
		return { ok = false, message = "One nameplate every few seconds" }
	end
	self.lastPlateEdit[plr.UserId] = now

	local SaveMod = (self.save :: any)
	local clean = if SaveMod and SaveMod.cleanPlate then SaveMod.cleanPlate(text)
		else (typeof(text) == "string" and text or "")
	if clean == "" then
		self.save:setPlate(plr, "")
		self.plateCache[plr.UserId] = nil
		self:_renderDesk()
		return { ok = true, message = "Cleared. The desk says your name.", shown = string.upper(Names.of(plr)) }
	end
	local ok, shown = self:filter(clean, plr.UserId)
	if not ok then
		return { ok = false, message = "The filter is not answering. Nothing was engraved." }
	end
	if allHashed(shown) then
		return { ok = false, message = "That will not engrave. Try something else." }
	end
	self.save:setPlate(plr, clean)
	shown = string.upper(shown)
	self.plateCache[plr.UserId] = { raw = clean, shown = shown }
	self:_renderDesk()
	return { ok = true, message = "Engraved: " .. shown, shown = shown }
end

-- ═════════════════════════════════════════════════════════════════════
-- PASS_FLOOR_BOSS: the corner desk
-- ═════════════════════════════════════════════════════════════════════
function Passes:_findDesk(): Model?
	local map = workspace:FindFirstChild("BrokeStreet_Map")
	local where: Instance = map and map:FindFirstChild("Furnishings") or workspace
	local d = where:FindFirstChild(CORNER, true)
	if d and d:IsA("Model") then return d end
	d = workspace:FindFirstChild(CORNER, true)
	return if d and d:IsA("Model") then d else nil
end

local function setEngraving(desk: Model, text: string, rest: boolean)
	for _, g in ipairs(desk:GetDescendants()) do
		if g:IsA("TextLabel") and g.Parent and g.Parent:IsA("SurfaceGui") and g.Parent.Name == "FBD_Engraving" then
			local isPlaque = g.Parent.Parent ~= nil and g.Parent.Parent.Name == "FBD_Plaque"
			if rest then
				g.Text = if isPlaque then PLAQUE_REST else PLATE_REST
			else
				g.Text = text
			end
		end
	end
end

-- Everything the desk shows, from who is sitting there. YIELDS (the filter).
function Passes:_renderDesk()
	local desk = self.desk
	if not desk or not desk.Parent then return end
	local boss = self.boss
	if boss and boss.Parent then
		Passes.gild(desk)
		self:_gildProps(true)
		local text = self:plateFor(boss)
		-- still the same boss after the yield
		if self.boss == boss then setEngraving(desk, text, false) end
		desk:SetAttribute("BSFloorBoss", boss.Name)
	else
		Passes.ungild(desk)
		self:_gildProps(false)
		setEngraving(desk, "", true)
		desk:SetAttribute("BSFloorBoss", nil)
	end
end

-- The boss's own desk props (Wardrobe parks them in Workspace.BS_DeskProps,
-- tagged with the station's name). Gold on everything means those too.
function Passes:_gildProps(on: boolean)
	local f = workspace:FindFirstChild("BS_DeskProps")
	if not f or not self.desk then return end
	for _, m in ipairs(f:GetChildren()) do
		if m:GetAttribute("BSStation") == self.desk.Name then
			if on then Passes.gild(m) else Passes.ungild(m) end
		end
	end
end

-- Stand a non-owner up and put them beside the chair, so the seat does not
-- take them straight back.
function Passes:_standUp(hum: Humanoid)
	local seat = self.seat
	if not seat then return end
	--[[
		Measured 2026-10-05, the hard way: un-seating a client-owned Humanoid
		from the server leaves its SeatPart pointing at this seat for good
		(and Seat:Sit then refuses that player here until they respawn) if
		it is done the same frame they sat, if the SeatWeld is destroyed, or
		if the seat is Disabled while they are still on it. What works: let
		the client finish sitting, then hum.Sit = false; only once the seat
		is empty, disable it for a moment and move them beside the chair.
	]]
	task.spawn(function()
		task.wait(0.3)
		if seat.Occupant ~= hum then return end
		-- 2026-10-05: the shared helper (Services/SeatSafe) does exactly this:
		-- Sit = false until the seat is empty, never the weld
		local SeatSafe = require(script.Parent:WaitForChild("SeatSafe"))
		SeatSafe.standUp(hum, { timeout = 1.5 })
		if seat.Occupant == hum then return end
		seat.Disabled = true
		task.delay(1.2, function()
			if self.seat == seat then seat.Disabled = false end
		end)
		local char = hum.Parent
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local beside = seat.CFrame * CFrame.new(3.4, 1.6, 0)
			root.CFrame = CFrame.lookAt(beside.Position, beside.Position + seat.CFrame.LookVector * -1)
		end
	end)
end

-- OCT6 F5: a non-owner who sat in the corner desk is told whose it is
-- (client/HowToUse.client draws PurchaseUpdate "reserved"). Rate-limited.
function Passes:_tellReserved(plr: Player)
	self.reservedTold = self.reservedTold or {}
	local cool = tonumber((((Config :: any).HOW_TO_USE or {}).RESERVED_COOLDOWN)) or 8
	local last = self.reservedTold[plr.UserId]
	if last and self.clock() - last < cool then return end
	self.reservedTold[plr.UserId] = self.clock()
	local pu = self.purchases
	if pu and pu._push then
		pcall(function() pu:_push(plr, { kind = "reserved" }) end)
	end
end

function Passes:_onOccupant()
	local seat = self.seat
	if not seat then return end
	local hum = seat.Occupant
	if not hum then
		if self.boss then
			self.boss = nil
			self:_renderDesk()
		end
		return
	end
	local plr = Players:GetPlayerFromCharacter(hum.Parent)
	if not plr then
		-- an NPC: the corner desk is not theirs either
		self:_standUp(hum)
		return
	end
	task.spawn(function()
		if not self:owns(plr, SKU.BOSS) then
			if seat.Occupant == hum then
				self:_standUp(hum)
				self:_tellReserved(plr) -- OCT6 F5
			end
			return
		end
		if seat.Occupant ~= hum then return end
		self.boss = plr
		self:_renderDesk()
	end)
end

function Passes:_bindDesk(): boolean
	local desk = self:_findDesk()
	if not desk then
		-- built from code, so it can never be lost with an unsaved place
		local okB, res = pcall(function()
			local mod = script.Parent:FindFirstChild("CornerDesk")
			assert(mod, "no Services.CornerDesk module")
			local m, report = (require(mod) :: any).build()
			print("[Passes] built " .. tostring(report))
			return m
		end)
		if okB and res then
			desk = res
			-- Wardrobe scanned the stations before the desk existed
			local w = self.wardrobe
			if w and w._watchStations then pcall(function() w:_watchStations() end) end
		else
			warn(("[Passes] no %s and it could not be built — THE FLOOR BOSS has no desk to give: %s"):format(CORNER, tostring(res)))
			return false
		end
	end
	assert(desk, "corner desk")
	-- 2026-10-05 (Blender batch 16): a desk saved in the place gets the
	-- meshes too (a fresh build already has them); no-op without PropLibrary
	pcall(function()
		local mod = script.Parent:FindFirstChild("CornerDesk")
		if mod then (require(mod) :: any).dress(desk) end
	end)
	self.desk = desk
	local seat = desk:FindFirstChild("FBD_Seat", true)
	if not seat or not seat:IsA("Seat") then
		warn("[Passes] the corner desk has no FBD_Seat")
		return false
	end
	self.seat = seat
	table.insert(self.conns, seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		self:_onOccupant()
	end))
	-- the boss's desk props arrive after they sit (Wardrobe), gild them too
	local function watchProps(f: Instance)
		table.insert(self.conns, f.ChildAdded:Connect(function(m)
			task.defer(function()
				if self.boss and m.Parent and m:GetAttribute("BSStation") == desk.Name then Passes.gild(m) end
			end)
		end))
	end
	local f = workspace:FindFirstChild("BS_DeskProps")
	if f then
		watchProps(f)
	else
		local c: RBXScriptConnection? = nil
		c = workspace.ChildAdded:Connect(function(x)
			if x.Name == "BS_DeskProps" then
				watchProps(x)
				if c then c:Disconnect() end
			end
		end)
		table.insert(self.conns, c :: RBXScriptConnection)
	end
	self:_renderDesk()
	if seat.Occupant then self:_onOccupant() end
	return true
end

-- ═════════════════════════════════════════════════════════════════════
-- a pass changed hands (bought, joined owning it, a Studio grant)
-- ═════════════════════════════════════════════════════════════════════
function Passes:onPass(plr: Player, sku: string)
	if sku == SKU.GOLD then
		self:refreshGoldFlex(plr)
	elseif sku == SKU.WARDROBE or sku == SKU.LOADOUT then
		-- re-dress (Save:sync -> Wardrobe:apply) and repaint the shop
		if self.save and self.save.sync then self.save:sync(plr) end
	elseif sku == SKU.BOSS then
		if self.seat and self.seat.Occupant and self.seat.Occupant.Parent == plr.Character then
			self:_onOccupant()
		end
		if self.save and self.save.sync then self.save:sync(plr) end
	end
end

function Passes:start()
	if self.started then return end
	self.started = true

	-- Save's two hooks: who may WEAR a Robux suit, who may use loadouts
	local pu = self.purchases
	if self.save and self.save.setPassOwnership then
		self.save:setPassOwnership(function(plr: Player, id: string): boolean
			return pu ~= nil and pu:passOwnsCosmetic(plr, id) == true
		end)
		self.save:setLoadoutGate(function(plr: Player): boolean
			return self:owns(plr, SKU.LOADOUT)
		end)
	end

	if pu then
		pu:addPassListener(function(plr: Player, sku: string)
			self:onPass(plr, sku)
		end)
		pu:setQueryHandler("plate.set", function(plr: Player, req: any)
			return self:setPlate(plr, req.text)
		end)
	end

	Players.PlayerAdded:Connect(function(plr) self:_watchPlayer(plr) end)
	for _, plr in ipairs(Players:GetPlayers()) do task.spawn(function() self:_watchPlayer(plr) end) end
	Players.PlayerRemoving:Connect(function(plr)
		self.plateCache[plr.UserId] = nil
		self.lastPlateEdit[plr.UserId] = nil
		self.lent[plr.UserId] = nil   -- M1 (2026-10-05)
		if self.reservedTold then self.reservedTold[plr.UserId] = nil end -- OCT6 F5
		if self.boss == plr then
			self.boss = nil
			task.spawn(function() self:_renderDesk() end)
		end
	end)

	task.spawn(function() self:_bindDesk() end)
end

-- ═════════════════════════════════════════════════════════════════════
-- dev panel (DATA: the four Studio grants; STUNTS: sit me at the desk)
-- ═════════════════════════════════════════════════════════════════════
function Passes:devGrant(plr: Player, sku: string, on: boolean?): (boolean, string)
	if not self.isStudio() then return false, "Studio only" end
	return self.purchases:devGrantPass(plr, sku, on)
end

function Passes:devSitAtDesk(plr: Player): (boolean, string)
	if not self.isStudio() then return false, "Studio only" end
	local seat = self.seat
	if not seat then return false, "No corner desk in this map." end
	local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
	if not hum then return false, "No character." end
	if seat.Occupant and seat.Occupant ~= hum then return false, "Someone is at the corner desk." end
	seat:Sit(hum)
	return true, if self:ownsCached(plr, SKU.BOSS) then "At the corner desk." else "Sat you down. Without the pass you will be stood up."
end

function Passes:registerDevActions(dp: any)
	if not dp or not dp._add then return end
	local rows = {
		{ id = "data.devWardrobe", sku = SKU.WARDROBE, label = "THE WARDROBE PASS (FREE)", sub = "Studio grant: the four suits in the shop" },
		{ id = "data.devGoldFlex", sku = SKU.GOLD, label = "GOLD FLEX KIT (FREE)", sub = "Studio grant: the gold gun, your face on the notes" },
		{ id = "data.devLoadout", sku = SKU.LOADOUT, label = "EXTRA LOADOUT SLOTS (FREE)", sub = "Studio grant: the shop's three loadouts" },
		{ id = "data.devFloorBoss", sku = SKU.BOSS, label = "THE FLOOR BOSS (FREE)", sub = "Studio grant: the corner desk and the nameplate" },
	}
	for _, r in ipairs(rows) do
		dp:_add({ id = r.id, group = "DATA", label = r.label, sub = r.sub,
			mutates = false, studioOnly = true, service = "passes",
			run = function(ctx, plr, _a)
				return ctx.svc.passes:devGrant(plr, r.sku, true)
			end })
	end
	dp:_add({ id = "data.devPassesOff", group = "DATA", label = "TAKE THE FOUR PASSES BACK",
		sub = "ends the Studio grants above", mutates = false, studioOnly = true, service = "passes",
		run = function(ctx, plr, _a)
			for _, r in ipairs(rows) do ctx.svc.passes:devGrant(plr, r.sku, false) end
			return true, "The four Studio grants are gone. Nothing was saved."
		end })
	dp:_add({ id = "stunt.cornerDesk", group = "STUNTS", label = "SIT ME AT THE CORNER DESK",
		sub = "THE FLOOR BOSS: gold, and your nameplate", mutates = false, studioOnly = true, service = "passes",
		run = function(ctx, plr, _a)
			return ctx.svc.passes:devSitAtDesk(plr)
		end })
end

function Passes:describe(): string
	return ("Passes: corner desk %s, boss %s"):format(
		if self.desk then "bound" else "MISSING",
		if self.boss then self.boss.Name else "none")
end

return Passes
