--!nonstrict
--[[
	PaperToss — PAPER TOSS, the server half (2026-10-22;
	docs/PAPER_TOSS_2026-10-22.md). The second intermission sport, beside THE
	BACK NINE: crumple a memo, throw it in a wastebasket, mind the fan.

	Built and wired by Main (guarded, after Interactables): it uses
	Interactables' remote, budget, tools, Inventory and luck handler
	(`interact.toss = this`, so Interactables routes kind TOSS here with the
	WHOLE request after its budget, slot and act-length gates):

	  use / take   at THE MEMO DESK (TAKE A MEMO): a crumpled memo (Inventory,
	               unique, in the hand) and your fan for the next throw.
	  charge / cancel   the hoop's two-remote hold
	  toss         { held, bin, aim }: the hold checked the hoop's way
	               (PaperToss.hold, HOLD_SLACK); the target is the client's
	               pick if it is in range and seen, else the bin you look at
	               (aim), else the nearest (PaperToss.pick, chest-to-rim rays);
	               the fan's along / cross on that line; the server's roll;
	               FX.TOSS_THROW to everyone (every client flies the same
	               scripted arc, shared/PaperToss.arc). The memo LEAVES the
	               hand and the hotbar (Inventory.hold keeps its slot), lands,
	               FX.TOSS_SCORE tells the thrower, and a fresh memo comes
	               back into the same slot RETURN_TIME later ("you crumple
	               another one"), if you are still near the bins.

	Between trading days only: IntermissionActivities' TOSS row (Main's
	phase listener calls our onPhase with `open`). Open builds the set piece
	(THE MEMO DESK with the stack, the fan, the sticky note; three bins, one
	on a filing cabinet); close settles any memo in the air, takes every memo
	back, clears the streaks (a streak is per intermission) and destroys the
	set piece: nothing is left on the floor. A live MENU never builds it.

	Luck: tiny (PaperToss.luckBase: a swish at the cabinet 4 s, the window
	3 s, the printer 0; every 5th in a row +4 s), halved for every lucky toss
	in WINDOW, nothing under MIN_GRANT, BANKED and paid at the next bell
	like golf's. No run going (the lobby, the menu place): nothing.

	Looks: Cash cosmetics of kind `tossball` (Save, through `setLooks`):
	paint only, the roll never reads them.

	Replicated state:
	  player     BSTossWindLevel, BSTossWindYaw (your fan for the next throw),
	             BSTossStreak (makes in a row, this intermission)
	  character  BSSeatGuard while a memo is in the hand (Services/Putt's
	             seat guard reads it: no chair takes you mid-throw)
	  the set    Workspace.BS_PaperToss (BSTossBin = i on each bin, PTS_Rim
	             parts, BSTossFan on the fan, the stack tagged TOSS)
	  kit        ReplicatedStorage.BS_TossKit: the ball, one per look
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Defs = require(Shared:WaitForChild("InteractDefs"))
local Toss = require(Shared:WaitForChild("PaperToss"))

local function soft(name: string): any
	local ok, mod = pcall(function() return require(Shared:WaitForChild(name, 5) :: ModuleScript) end)
	return if ok then mod else nil
end
local PropMesh: any = soft("PropMesh")
local Activities: any = soft("IntermissionActivities")
local PlaceRole: any = soft("PlaceRole")

local function floorHere(): boolean
	if not PlaceRole then return true end
	local ok, yes = pcall(PlaceRole.hostsFloor)
	return not ok or yes == true
end

local ID = Defs.ID
local FX = Defs.FX
local MEMO = "TOSS_MEMO"
local MEMO_LABEL = "A CRUMPLED MEMO"
local SET_NAME = "BS_PaperToss"
local KIT_NAME = "BS_TossKit"
local TOSS_FLOOR = 0.35 -- s between two tosses (the hold itself is longer)

local K, KK = Toss.K, Toss.KK
local function cfg(): any
	return Toss.cfg()
end

local function studioLog(fmt: string, ...)
	if RunService:IsStudio() then print("[PaperToss] " .. fmt:format(...)) end
end

local function rgb(t: any, fallback: Color3): Color3
	if typeof(t) == "Color3" then return t end
	if typeof(t) == "table" and #t >= 3 then return Color3.fromRGB(t[1], t[2], t[3]) end
	return fallback
end

local PAPER = Color3.fromRGB(246, 244, 236)
local INK = Color3.fromRGB(150, 156, 170)
local NAVY = Color3.fromRGB(27, 39, 80)
local WIRE = Color3.fromRGB(46, 52, 64)

local S = {}
S.__index = S

function S.new(deps: any)
	local self = setmetatable({}, S)
	self.it = deps and (deps.interactables or deps.it)
	self.round = deps and deps.round or (self.it and self.it.round)
	self.recs = {} :: { [string]: any } -- Player.Name -> the thrower
	self.rng = Random.new()
	self.token = 0
	self.open = false
	self.forced = nil :: boolean? -- the dev panel's OPEN IT NOW, until the next phase
	self.set = nil :: Model?
	self.bins = {} :: { any }
	self.stack = nil :: BasePart?
	self.note = nil :: any
	self.luckLog = {} :: { [string]: { number } }
	self.bankedLuck = {} :: { [string]: number }
	self.looks = nil :: any
	self.today = { best = 0, bestBy = "", bestBin = "", streak = 0, streakBy = "" }
	self.conns = {} :: { RBXScriptConnection }
	if cfg().ENABLED == false then return self end
	assert(self.it and self.it.effect, "PaperToss needs Interactables")

	self:_publishKit()
	local okT, tool = pcall(function() return self:_buildMemoTool(nil) end)
	if okT and tool then self.template = tool else warn("[PaperToss] the memo failed to build: " .. tostring(tool)) end

	if Activities then
		Activities.register({
			id = "TOSS",
			name = "PAPER TOSS",
			phases = cfg().OPEN_PHASES,
			onPhase = function(phase: string, payload: any, open: boolean)
				self:onPhase(phase, payload, open)
			end,
		})
	end
	local phase = self:_phase()
	self:_setOpen(self:_openIn(phase), "boot")
	if PlaceRole and not floorHere() then
		pcall(PlaceRole.whenFloor, function()
			if cfg().ENABLED ~= false then self:_setOpen(self:_openIn(self:_phase()), "floor live") end
		end)
	end

	-- the watcher: the seat guard flag, players gone (4 Hz)
	local acc = 0
	table.insert(self.conns, RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.25 then return end
		acc = 0
		local ok, err = pcall(function() self:_watch() end)
		if not ok then warn("[PaperToss] watch: " .. tostring(err)) end
	end))
	table.insert(self.conns, Players.PlayerRemoving:Connect(function(plr)
		self:onPlayerRemoving(plr)
	end))
	return self
end

function S:_phase(): string?
	local it = self.it
	local p = it and it.phase
	if not p and self.round then
		local ok, q = pcall(function() return self.round.phase end)
		if ok then p = q end
	end
	return p
end

function S:_openIn(phase: string?): boolean
	if self.forced ~= nil then return self.forced end
	if Activities and Activities.get and Activities.get("TOSS") then return Activities.isOpen("TOSS", phase) end
	local w = cfg().OPEN_PHASES or Toss.DEFAULT.OPEN_PHASES
	return w[phase or "LOBBY"] == true
end

function S:setLooks(fns: any)
	self.looks = fns
end

-- the equipped tossball skin id (or nil = the house memo)
function S:_skinOf(plr: Player): string?
	local L = self.looks
	if not (L and L.equipped) then return nil end
	local ok, eq = pcall(L.equipped, plr)
	if not ok or typeof(eq) ~= "table" then return nil end
	local id = eq.tossball
	if typeof(id) == "string" and (cfg().SKINS or {})[id] then return id end
	return nil
end

-- ═══════════════════════════════════════════════════════════════════════
-- THE BALL: PTP_Ball (Blender) on a host part, else a Parts crumple
-- ═══════════════════════════════════════════════════════════════════════
local CRUMPLE = { -- facet directions and turns: a fixed crumple, the same on every machine
	{ 0.8, 0.5, 0.2, 20 }, { -0.6, 0.7, -0.3, -35 }, { 0.1, -0.4, 0.9, 50 }, { -0.3, 0.2, -0.95, 10 },
	{ 0.5, -0.85, -0.2, -60 }, { -0.9, -0.2, 0.4, 75 }, { 0.2, 0.95, 0.25, -15 },
}

local function inert(p: BasePart)
	p.CanCollide, p.CanQuery, p.CanTouch, p.Massless, p.CastShadow = false, false, false, true, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
end

local function weldTo(host: BasePart, p: BasePart)
	p.Anchored = false
	local w = Instance.new("Weld")
	w.Part0, w.Part1 = host, p
	w.C0 = host.CFrame:ToObjectSpace(p.CFrame)
	w.Parent = p
end

function S:_ballHost(skinId: string?): BasePart
	local r = tonumber(K("BALL_R")) or 0.2
	local host = Instance.new("Part")
	host.Name = "PTS_Ball"
	host.Shape = Enum.PartType.Ball
	host.Size = Vector3.one * (r * 2)
	host.Color = PAPER
	host.Material = Enum.Material.SmoothPlastic
	inert(host)
	host.Anchored = true
	local skin = PropMesh and PropMesh.attach and PropMesh.attach("PTP_Ball", host, { fit = Vector3.one * (r * 2.1), hide = true })
	if skin then
		host:SetAttribute("BSTossFrom", "PTP_Ball")
	else
		-- the Parts crumple: a paper sphere with flat facets standing proud
		for k, f in ipairs(CRUMPLE) do
			local d = Vector3.new(f[1], f[2], f[3]).Unit
			local facet = Instance.new("Part")
			facet.Name = if k <= 2 then "PTP_BallInk" else "PTP_BallFacet"
			facet.Size = Vector3.new(r * 1.05, r * 0.8, 0.02)
			facet.CFrame = CFrame.lookAt(d * (r * 0.93), d * 2) * CFrame.Angles(0, 0, math.rad(f[4]))
			facet.Color = if k <= 2 then INK else PAPER
			facet.Material = Enum.Material.SmoothPlastic
			inert(facet)
			facet.Parent = host
			weldTo(host, facet)
		end
		host:SetAttribute("BSTossFrom", "Parts")
	end
	self:_skinBall(host, skinId)
	return host
end

-- paint only: the gold leaf, the performance review's red ink
function S:_skinBall(host: BasePart, skinId: string?)
	if not skinId then return end
	local Sk = (cfg().SKINS or {})[skinId]
	if not Sk then return end
	host:SetAttribute("BSTossSkin", skinId)
	local body = rgb(Sk.body, PAPER)
	local all = { host }
	for _, d in ipairs(host:GetDescendants()) do
		if d:IsA("BasePart") then table.insert(all, d) end
	end
	for _, p in ipairs(all) do
		local ink = string.find(p.Name, "Ink", 1, true) ~= nil
		if ink and Sk.ink then
			p.Color = rgb(Sk.ink, p.Color)
		else
			p.Color = body
		end
		if p:IsA("MeshPart") then pcall(function() (p :: MeshPart).TextureID = "" end) end
		if Sk.metal then
			p.Material = Enum.Material.Metal
			p.Reflectance = tonumber(Sk.reflect) or 0.15
		end
	end
	if Sk.ink then
		-- the review's red marker: two strokes across the ball (seen in the hand and in flight)
		local r = host.Size.X / 2
		for k, a in ipairs({ 25, -40 }) do
			local line = Instance.new("Part")
			line.Name = "PTP_BallInk" .. k
			line.Shape = Enum.PartType.Cylinder
			line.Size = Vector3.new(0.025, r * 2 + 0.01, r * 2 + 0.01)
			line.CFrame = host.CFrame * CFrame.Angles(0, math.rad(a), math.rad(70 * k))
			line.Color = rgb(Sk.ink, Color3.fromRGB(196, 38, 38))
			line.Material = Enum.Material.SmoothPlastic
			inert(line)
			line.Parent = host
			weldTo(host, line)
		end
	end
end

-- ReplicatedStorage.BS_TossKit: the ball per look, for every client's flights
function S:_publishKit()
	local old = ReplicatedStorage:FindFirstChild(KIT_NAME)
	if old then old:Destroy() end
	local kit = Instance.new("Folder")
	kit.Name = KIT_NAME
	local function put(name: string, skinId: string?)
		local ok, b = pcall(function() return self:_ballHost(skinId) end)
		if ok and b then
			b.Name = name
			b.Parent = kit
		end
	end
	put("Ball", nil)
	for id in pairs(cfg().SKINS or {}) do put("Ball_" .. id, id) end
	kit.Parent = ReplicatedStorage
end

-- THE TOOL: the ball is the Handle
function S:_buildMemoTool(skinId: string?): Tool
	local tool = Instance.new("Tool")
	tool.Name = MEMO
	tool.ToolTip = MEMO_LABEL
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool:SetAttribute("BSLabel", MEMO_LABEL)
	tool:SetAttribute("BSTossMemo", true)
	local host = self:_ballHost(skinId)
	host.Name = "Handle"
	host.Anchored = false
	host.Parent = tool
	tool.Grip = CFrame.new(0, -0.05, 0.1)
	if not skinId then
		local store = ServerStorage:FindFirstChild("BrokeStreet_Tools")
		if not store then
			store = Instance.new("Folder")
			store.Name = "BrokeStreet_Tools"
			store.Parent = ServerStorage
		end
		local old = store:FindFirstChild(MEMO)
		if old then old:Destroy() end
		local copy = tool:Clone()
		copy.Parent = store
	end
	return tool
end

function S:_giveMemo(plr: Player, equip: boolean, quiet: boolean?): boolean
	local okB, tool = pcall(function() return self:_buildMemoTool(self:_skinOf(plr)) end)
	if not okB or not tool then
		warn("[PaperToss] memo: " .. tostring(tool))
		return false
	end
	local ok = self.it:_giveTool(plr, tool, { unique = true, equip = equip, quiet = quiet, label = MEMO_LABEL })
	return ok == true
end

function S:_takeMemoBack(plr: Player)
	local inv = self.it.inventory
	if inv then
		pcall(inv.unhold, plr, MEMO)
		pcall(inv.remove, plr, MEMO)
	end
	for _, where in ipairs({ plr:FindFirstChildOfClass("Backpack"), plr.Character }) do
		if where then
			for _, t in ipairs(where:GetChildren()) do
				if t:IsA("Tool") and t.Name == MEMO then t:Destroy() end
			end
		end
	end
end

-- ═══════════════════════════════════════════════════════════════════════
-- THE SET PIECE (built on open, destroyed on close)
-- ═══════════════════════════════════════════════════════════════════════
local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, colour: Color3, mat: Enum.Material?, solid: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = colour
	p.Material = mat or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = solid == true
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function surfaceText(host: BasePart, face: Enum.NormalId, lines: { any }, ppsOpt: number?): { TextLabel }
	local g = Instance.new("SurfaceGui")
	g.Name = "BS_TossGui"
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = ppsOpt or 60
	g.LightInfluence = 0.3
	g.Parent = host
	local out = {}
	local y = 0
	for _, L in ipairs(lines) do
		local t = Instance.new("TextLabel")
		t.Name = L.name or "Line"
		t.BackgroundTransparency = 1
		t.Position = UDim2.fromScale(0.06, y)
		t.Size = UDim2.fromScale(0.88, L.h)
		t.Font = L.font or Enum.Font.GothamBold
		t.TextColor3 = L.colour or NAVY
		t.TextScaled = true
		t.TextWrapped = true
		t.TextXAlignment = L.align or Enum.TextXAlignment.Center
		t.Text = L.text or ""
		t.Parent = g
		y += L.h
		table.insert(out, t)
	end
	return out
end

function S:_build()
	local old = Workspace:FindFirstChild(SET_NAME)
	if old then old:Destroy() end
	local set = Instance.new("Model")
	set.Name = SET_NAME
	local D = Toss.DESK
	local top = D.top
	-- THE MEMO DESK: its front (-z) faces south, toward the bins; throwers stand in front of it
	local deskCf = CFrame.new(D.x, 0, D.z)
	local desk = Instance.new("Model")
	desk.Name = "PTS_Desk"
	desk.Parent = set
	local LAM = Color3.fromRGB(214, 206, 190)
	local LEG = Color3.fromRGB(40, 44, 52)
	part(desk, "PTS_DeskTop", Vector3.new(D.w, 0.18, D.d), deskCf * CFrame.new(0, top - 0.09, 0), LAM, Enum.Material.Wood, true)
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			part(desk, "PTS_DeskLeg", Vector3.new(0.14, top - 0.18, 0.14),
				deskCf * CFrame.new(sx * (D.w / 2 - 0.2), (top - 0.18) / 2, sz * (D.d / 2 - 0.2)), LEG, Enum.Material.Metal, true)
		end
	end
	-- the front panel says what to do (her golf rule: every sign says what to do)
	local panel = part(desk, "PTS_DeskPanel", Vector3.new(D.w - 0.5, 1.1, 0.06),
		deskCf * CFrame.new(0, top - 0.75, -(D.d / 2 - 0.25)), NAVY, Enum.Material.SmoothPlastic, false)
	surfaceText(panel, Enum.NormalId.Front, {
		{ text = "PAPER TOSS", h = 0.42, font = Enum.Font.LuckiestGuy, colour = Color3.new(1, 1, 1) },
		{ text = "TAKE A MEMO · HOLD · LET GO IN THE GREEN", h = 0.3, colour = Color3.fromRGB(220, 226, 238) },
		{ text = "MIND THE FAN", h = 0.22, colour = Color3.fromRGB(154, 166, 196) },
	}, 80)

	-- the memo stack (TAKE A MEMO): PTM_Memos, else a stack of sheets
	local stackCf = deskCf * CFrame.new(-1.3, top, -0.15)
	local stack = part(desk, "PTS_Stack", Vector3.new(0.95, 0.32, 0.72), stackCf * CFrame.new(0, 0.16, 0), PAPER, Enum.Material.SmoothPlastic, false)
	local memo = PropMesh and PropMesh.clone and PropMesh.clone("PTM_Memos")
	if memo then
		memo:PivotTo(stackCf)
		memo.Parent = desk
		stack.Transparency = 1
	else
		for k = 1, 5 do
			local s = part(desk, "PTS_Sheet", Vector3.new(0.92, 0.02, 0.7),
				stackCf * CFrame.new(0, 0.33 + k * 0.004, 0) * CFrame.Angles(0, math.rad((k % 3 - 1) * 4), 0), PAPER, nil, false)
			s.CanQuery = false
		end
		for k = 1, 4 do
			part(desk, "PTS_Line", Vector3.new(if k == 1 then 0.35 else 0.66, 0.006, 0.035),
				stackCf * CFrame.new(if k == 1 then -0.2 else 0, 0.36, -0.22 + k * 0.1), if k == 1 then NAVY else INK, nil, false)
		end
	end
	stack:SetAttribute(Defs.ATTR_KIND, ID.TOSS)
	stack:SetAttribute(Defs.ATTR_SLOT, 1)
	stack:SetAttribute(Defs.ATTR_PROMPT_PART, stack.Name)
	self.stack = stack

	-- the fan: FAN_DeskFan, else Parts (every client turns it to its own wind and spins its blades)
	local fanCf = deskCf * CFrame.new(1.35, top, 0.1)
	local fan = PropMesh and PropMesh.clone and PropMesh.clone("FAN_DeskFan")
	if fan then
		fan:PivotTo(fanCf)
	else
		fan = Instance.new("Model")
		fan.Name = "PTS_Fan"
		part(fan, "FAN_Base", Vector3.new(0.9, 0.12, 0.9), fanCf * CFrame.new(0, 0.06, 0), Color3.fromRGB(236, 234, 226), nil, false)
		part(fan, "FAN_Stem", Vector3.new(0.14, 0.9, 0.14), fanCf * CFrame.new(0, 0.55, 0), Color3.fromRGB(236, 234, 226), nil, false)
		local cage = part(fan, "FAN_Cage", Vector3.new(0.12, 1.2, 1.2), fanCf * CFrame.new(0, 1.3, 0) * CFrame.Angles(0, math.rad(90), 0),
			Color3.fromRGB(200, 204, 210), Enum.Material.Metal, false)
		cage.Shape = Enum.PartType.Cylinder
		cage.Transparency = 0.55
		local hub = part(fan, "FAN_Blades", Vector3.new(0.18, 0.18, 0.18), fanCf * CFrame.new(0, 1.3, -0.02), Color3.fromRGB(70, 74, 82), nil, false)
		for k = 0, 2 do
			local b = part(fan, "FAN_Blade", Vector3.new(0.26, 0.5, 0.03),
				hub.CFrame * CFrame.Angles(0, 0, math.rad(k * 120)) * CFrame.new(0, 0.27, 0), Color3.fromRGB(90, 140, 190), nil, false)
			b.Anchored = false
			weldTo(hub, b)
		end
		fan.WorldPivot = fanCf -- the base's middle: every client turns it about here
	end
	fan.Name = "PTS_Fan"
	fan:SetAttribute("BSTossFan", true)
	fan.Parent = set

	-- the sticky note: BEST TOSS TODAY, in marker, propped on the desk's back edge
	local noteCf = deskCf * CFrame.new(-0.05, top + 0.78, D.d / 2 - 0.35) * CFrame.Angles(math.rad(12), 0, 0)
	local note = part(desk, "PTS_Note", Vector3.new(1.5, 1.5, 0.04), noteCf, Color3.fromRGB(255, 226, 92), Enum.Material.SmoothPlastic, false)
	part(desk, "PTS_NoteProp", Vector3.new(0.1, 0.9, 0.1), deskCf * CFrame.new(-0.05, top + 0.45, D.d / 2 - 0.2), LEG, Enum.Material.Metal, false)
	local MARK = Color3.fromRGB(32, 38, 60)
	local labels = surfaceText(note, Enum.NormalId.Front, {
		{ name = "Head", text = "BEST TOSS TODAY", h = 0.2, font = Enum.Font.PermanentMarker, colour = Color3.fromRGB(150, 40, 40) },
		{ name = "Best", text = "NOBODY YET", h = 0.26, font = Enum.Font.PermanentMarker, colour = MARK },
		{ name = "Where", text = "", h = 0.16, font = Enum.Font.PermanentMarker, colour = MARK },
		{ name = "Gap", text = "", h = 0.06 },
		{ name = "Streak", text = "", h = 0.18, font = Enum.Font.PermanentMarker, colour = MARK },
	}, 100)
	self.note = { part = note, best = labels[2], where = labels[3], streak = labels[5] }

	-- THE BINS
	self.bins = {}
	local deskAt = Vector3.new(D.x, 0, D.z)
	for i, b in ipairs(Toss.BINS) do
		local base = Vector3.new(b.x, 0, b.z)
		-- the bin's front faces the desk (where the throws come from)
		local look = Vector3.new(deskAt.X - base.X, 0, deskAt.Z - base.Z)
		local face = CFrame.lookAt(base, base + (if look.Magnitude > 0.1 then look.Unit else Vector3.zAxis))
		local stand = 0
		local holder = Instance.new("Model")
		holder.Name = "PTS_Bin" .. i
		holder:SetAttribute("BSTossBin", i)
		holder:SetAttribute("BSTossName", b.name)
		holder.Parent = set
		local y0 = 0
		if b.stand == "cabinet" then
			local C = Toss.CABINET
			local cab = PropMesh and PropMesh.clone and PropMesh.clone("CAB_Cabinet")
			if cab then
				cab:PivotTo(face)
				local _, size = PropMesh.localBounds(cab)
				y0 = size.Y
				stand = math.max(size.X, size.Z) / 2
				cab.Parent = holder
			else
				local CAB = Color3.fromRGB(220, 214, 200)
				part(holder, "CAB_Body", Vector3.new(C.w, C.h, C.d), face * CFrame.new(0, C.h / 2, 0), CAB, Enum.Material.Metal, true)
				for k = 1, 3 do
					local yk = C.h * (k - 0.5) / 3.2 + 0.25
					part(holder, "CAB_Drawer", Vector3.new(C.w - 0.16, C.h / 3.4, 0.04), face * CFrame.new(0, yk, -C.d / 2 - 0.01),
						Color3.fromRGB(230, 225, 212), Enum.Material.Metal, false)
					part(holder, "CAB_Pull", Vector3.new(0.5, 0.08, 0.08), face * CFrame.new(0, yk + 0.25, -C.d / 2 - 0.06),
						Color3.fromRGB(32, 35, 42), Enum.Material.Metal, false)
				end
				y0 = C.h
				stand = math.max(C.w, C.d) / 2
			end
		end
		local binCf = face * CFrame.new(0, y0, 0)
		local mesh = PropMesh and PropMesh.clone and PropMesh.clone("PTB_Bin")
		if mesh then
			mesh:PivotTo(binCf)
			mesh.Parent = holder
			local wire = PropMesh.part(mesh, "PTB_Wire")
			if wire then wire.Material = Enum.Material.Metal end
		else
			-- the Parts wastebasket: a navy rim, wire bars, a wire floor
			local R, H = Toss.BIN_R, Toss.BIN_H
			local n = 16
			for k = 0, n - 1 do
				local a = k / n * 2 * math.pi
				local mid = (k + 0.5) / n * 2 * math.pi
				local rimSeg = part(holder, "PTB_Rim", Vector3.new(2 * R * math.sin(math.pi / n) + 0.03, 0.09, 0.09),
					binCf * CFrame.Angles(0, -mid, 0) * CFrame.new(0, H - 0.045, -R), NAVY, Enum.Material.SmoothPlastic, false)
				rimSeg.CastShadow = false
				local bar = part(holder, "PTB_Wire", Vector3.new(0.035, H - 0.12, 0.035),
					binCf * CFrame.Angles(0, -a, 0) * CFrame.new(0, (H - 0.1) / 2 + 0.06, -(R * 0.86)) * CFrame.Angles(math.rad(-4), 0, 0),
					WIRE, Enum.Material.Metal, false)
				bar.CastShadow = false
			end
			local floorDisc = part(holder, "PTB_Floor", Vector3.new(0.05, R * 1.6, R * 1.6), binCf * CFrame.new(0, 0.05, 0) * CFrame.Angles(0, 0, math.rad(90)),
				WIRE, Enum.Material.Metal, false)
			floorDisc.Shape = Enum.PartType.Cylinder
		end
		-- the collider (invisible, so a player cannot stand in a bin) and the rim marker
		local hit = part(holder, "PTS_Hit", Vector3.new(Toss.BIN_R * 1.7, Toss.BIN_H, Toss.BIN_R * 1.7), binCf * CFrame.new(0, Toss.BIN_H / 2, 0),
			Color3.new(), nil, true)
		hit.Transparency = 1
		local rim = part(holder, "PTS_Rim", Vector3.new(0.2, 0.2, 0.2), binCf * CFrame.new(0, Toss.BIN_H, 0), Color3.new(), nil, false)
		rim.Transparency = 1
		table.insert(self.bins, { i = i, def = b, model = holder, rim = rim, rimPos = rim.Position, stand = stand, made = 0 })
	end

	set.Parent = Workspace
	CollectionService:AddTag(stack, Defs.TAG)
	self.set = set
	self:_syncNote()
end

function S:_destroySet()
	if self.set then self.set:Destroy() end
	local stray = Workspace:FindFirstChild(SET_NAME)
	if stray then stray:Destroy() end
	self.set, self.stack, self.note = nil, nil, nil
	self.bins = {}
end

function S:_syncNote()
	local n = self.note
	if not n then return end
	local t = self.today
	if t.best > 0 then
		n.best.Text = ("%d STUDS · %s"):format(math.floor(t.best + 0.5), t.bestBy)
		n.where.Text = t.bestBin
	else
		n.best.Text = "NOBODY YET"
		n.where.Text = ""
	end
	n.streak.Text = if t.streak > 1 then ("%d IN A ROW · %s"):format(t.streak, t.streakBy) else ""
end

-- ═══════════════════════════════════════════════════════════════════════
-- OPEN / CLOSE
-- ═══════════════════════════════════════════════════════════════════════
function S:onPhase(phase: string, payload: any?, open: boolean?)
	if cfg().ENABLED == false then return end
	self.forced = nil -- the dev panel's OPEN IT NOW lasts until the next phase
	if phase == Config.PHASE.PREP then
		local newRun = typeof(payload) == "table" and payload.newRun == true
		if not newRun and typeof(payload) ~= "table" then
			local okD, day = pcall(function() return self.round and self.round.day end)
			newRun = okD and day == 1
		end
		if newRun then
			self.today = { best = 0, bestBy = "", bestBin = "", streak = 0, streakBy = "" }
			self:_syncNote()
		end
	end
	-- PAPER TOSS (2026-10-23): close (which lands any memo still in the air and
	-- banks its luck) BEFORE paying the bank. Paying first left a swish that
	-- landed at the bell banked until the NEXT day's bell (measured in Studio:
	-- "SWISH at CABINET ... luck 4 (bell)" with no "paid at the bell" line).
	local want = if open ~= nil then open else self:_openIn(phase)
	self:_setOpen(want, phase)
	if phase == Config.PHASE.TRADING then
		local ok, err = pcall(function() self:_payBanked() end)
		if not ok then warn("[PaperToss] banked luck: " .. tostring(err)) end
	end
end

function S:_setOpen(open: boolean, why: string?)
	if open and not floorHere() then open = false end
	if open == self.open and ((open and self.set ~= nil) or (not open and self.set == nil)) then return end
	self.open = open
	if open then
		local ok, err = pcall(function() self:_build() end)
		if not ok then
			warn("[PaperToss] the set failed to build: " .. tostring(err))
			self:_destroySet()
			self.open = false
		end
	else
		for _, rec in pairs(self.recs) do
			local ok, err = pcall(function() self:_park(rec) end)
			if not ok then warn("[PaperToss] park: " .. tostring(err)) end
		end
		self:_destroySet()
	end
	studioLog("the bins are %s (%s)", if self.open then "OUT" else "AWAY", tostring(why))
end

-- the bell: a memo in the air lands now, the memo goes back, the streak ends
function S:_park(rec: any)
	local f = rec.flying
	if f and f.settle then pcall(f.settle) end
	rec.flying = nil
	rec.chargeAt = nil
	rec.away = nil
	rec.streak = 0
	local plr = rec.plr
	if plr and plr.Parent then
		self:_takeMemoBack(plr)
		plr:SetAttribute("BSTossStreak", nil)
		local char = plr.Character
		if char then char:SetAttribute("BSSeatGuard", nil) end
	end
end

function S:devOpen(on: boolean): (boolean, string)
	if cfg().ENABLED == false then return false, "PAPER_TOSS.ENABLED is false" end
	if on and not floorHere() then return false, "this server hosts no floor (a live MENU)" end
	self.forced = on
	self:_setOpen(on, "dev")
	return true, if on then "The bins are out until the next phase change." else "The bins are put away."
end

-- ═══════════════════════════════════════════════════════════════════════
-- THE THROWERS
-- ═══════════════════════════════════════════════════════════════════════
function S:_rec(plr: Player): any
	local rec = self.recs[plr.Name]
	if rec and rec.plr ~= plr then rec = nil end
	if not rec then
		rec = { name = plr.Name, plr = plr, streak = 0, chargeAt = nil, lastToss = -math.huge, away = nil, flying = nil }
		self.recs[plr.Name] = rec
		self:_rollWind(rec)
	end
	return rec
end

function S:_rollWind(rec: any)
	rec.wind = Toss.windOf(self.rng:NextNumber(), self.rng:NextNumber())
	local plr = rec.plr
	if plr and plr.Parent then
		plr:SetAttribute("BSTossWindLevel", rec.wind.level)
		plr:SetAttribute("BSTossWindYaw", rec.wind.yaw)
	end
end

function S:_nope(plr: Player, why: string, extra: any?)
	local p = { fx = FX.TOSS_NOPE, why = why }
	if typeof(extra) == "table" then
		for k, v in pairs(extra) do p[k] = v end
	end
	self.it.effect:FireClient(plr, p)
end

local function heldByBeat(plr: Player): boolean
	local char = plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (root and hum) or hum.Health <= 0 then return true end
	return (root :: BasePart).Anchored or hum.PlatformStand or hum.SeatPart ~= nil
end

function S:request(plr: Player, slot: number, act: string, req: any)
	if cfg().ENABLED == false then return end
	if typeof(req) ~= "table" then req = {} end
	if not (self.open and self.set) then
		if act == "use" or act == "take" or act == "toss" then
			self:_nope(plr, "closed")
		end
		return
	end
	if act == "use" or act == "take" then
		self:_take(plr)
	elseif act == "charge" then
		local rec = self.recs[plr.Name]
		if rec and rec.plr == plr and not rec.away and self.it:_holding(plr, MEMO) then rec.chargeAt = os.clock() end
	elseif act == "cancel" then
		local rec = self.recs[plr.Name]
		if rec then rec.chargeAt = nil end
	elseif act == "toss" then
		self:_toss(plr, req)
	end
end

function S:_take(plr: Player)
	local stack = self.stack
	if not stack or not stack.Parent then return end
	if not self.it:_near(plr, stack, ID.TOSS) then return end
	if not self.it:_cooled(plr, ID.TOSS) then return end
	local rec = self:_rec(plr)
	if rec.away then return end -- your memo is in the air; another is coming
	if heldByBeat(plr) then return self:_nope(plr, "held") end
	if self.it:_holding(plr, MEMO) then return end
	if self.it:_carries(plr, MEMO) then
		-- in the hotbar or the bag: into the hand
		local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
		local bp = plr:FindFirstChildOfClass("Backpack")
		local t = bp and bp:FindFirstChild(MEMO)
		if t and hum then
			pcall(function() hum:EquipTool(t) end)
		elseif self.it.inventory then
			pcall(self.it.inventory.unstash, plr, MEMO, true)
		end
		return
	end
	if self:_giveMemo(plr, true) then
		studioLog("%s took a memo (FAN %s)", plr.Name, Toss.windText(rec.wind.level))
	end
end

local function finite(x: any, lim: number): number?
	if typeof(x) ~= "number" or x ~= x or math.abs(x) > lim then return nil end
	return x
end

function S:_rayParams(): RaycastParams
	local ex: { Instance } = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then table.insert(ex, p.Character) end
	end
	if self.set then table.insert(ex, self.set) end
	for _, n in ipairs({ "BrokeStreet_LocalFX", "BS_TossFX" }) do
		local f = Workspace:FindFirstChild(n)
		if f then table.insert(ex, f) end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ex
	params.RespectCanCollide = true
	params.IgnoreWater = true
	return params
end

-- a lob comes in from above: seen if the chest sees a point over the rim
function S:_sight(chest: Vector3, rim: Vector3, params: RaycastParams): boolean
	for _, up in ipairs({ 2.5, 5 }) do
		local to = rim + Vector3.new(0, up, 0)
		if Workspace:Raycast(chest, to - chest, params) == nil then return true end
	end
	return false
end

function S:_toss(plr: Player, req: any)
	local rec = self.recs[plr.Name]
	if not rec or rec.plr ~= plr then return end
	local now = os.clock()
	local t0 = rec.chargeAt
	rec.chargeAt = nil
	if not t0 or rec.away then return end
	local tool = self.it:_holding(plr, MEMO)
	if not tool then return end
	if now - rec.lastToss < TOSS_FLOOR then return end
	local char = plr.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (hrp and hum) or hum.Health <= 0 then return end

	local served = now - t0
	local held = Toss.hold(req.held, served)
	local _, _, tap = Toss.meter()
	if held < tap then return end -- a tap is no toss

	-- the feet on the floor, the chest for the look
	local drop = hrp.Size.Y / 2 + hum.HipHeight
	local params = self:_rayParams()
	local feet = hrp.Position - Vector3.new(0, drop, 0)
	local ground = Workspace:Raycast(hrp.Position, Vector3.new(0, -(drop + 6), 0), params)
	if ground then feet = Vector3.new(feet.X, ground.Position.Y, feet.Z) end
	local chest = feet + Vector3.new(0, drop + 1.5, 0)
	local rims: { { number } } = {}
	for i, b in ipairs(self.bins) do
		local p = if b.rim and b.rim.Parent then b.rim.Position else b.rimPos
		rims[i] = { p.X, p.Y, p.Z }
	end
	local aim = finite(req.aim, 1e4)
	local idx, dist, why = Toss.pick({ feet.X, feet.Y, feet.Z }, rims, function(i: number): boolean
		local r = rims[i]
		return self:_sight(chest, Vector3.new(r[1], r[2], r[3]), params)
	end, finite(req.bin, 100), aim)
	if not idx then
		self:_nope(plr, why or "far", { dist = if dist < math.huge then dist else nil })
		return
	end
	rec.lastToss = now
	local bin = self.bins[idx]
	local rimPos = Vector3.new(rims[idx][1], rims[idx][2], rims[idx][3])
	dist = math.floor(dist * 10 + 0.5) / 10
	local throwYaw = Toss.yawOf(rimPos.X - feet.X, rimPos.Z - feet.Z)
	local wind = rec.wind or { level = 0, yaw = 0 }
	local along, cross = Toss.windParts(wind, throwYaw)
	local outcome, side, grade = Toss.outcome(held, dist, along, cross, self.rng:NextNumber(), self.rng:NextNumber())
	local seed = self.rng:NextInteger(1, 1073741823)
	local fx, fz = Toss.dirOf(throwYaw)
	local facing = Vector3.new(fx, 0, fz)
	local right = Vector3.new(-fz, 0, fx)
	local from = feet + Vector3.new(0, drop + 2.0, 0) + facing * 0.5 + right * 0.6 -- over the right shoulder
	-- the room: the lowest ceiling along the line, the floor under the bin
	local ceil: number? = nil
	for _, k in ipairs({ 0.3, 0.5, 0.7 }) do
		local p = from:Lerp(rimPos, k)
		local up = Workspace:Raycast(Vector3.new(p.X, math.max(from.Y, rimPos.Y) + 0.3, p.Z), Vector3.new(0, 14, 0), params)
		if up and (ceil == nil or up.Position.Y < ceil) then ceil = up.Position.Y end
	end
	local down = Workspace:Raycast(rimPos + Vector3.new(0, 0.5, 0), Vector3.new(0, -30, 0), params)
	local floorY = if down then down.Position.Y else feet.Y
	local arc = Toss.arc({ from.X, from.Y, from.Z }, rims[idx], outcome, side, seed, {
		ceilingY = ceil, floorY = floorY, cross = cross, stand = bin.stand,
	})
	local windup = tonumber(K("WINDUP")) or 0.15
	local skin = self:_skinOf(plr)

	-- the memo leaves the hand AND the hotbar; its slot waits for the next one
	self.token += 1
	local token = self.token
	local away = { token = token, slot = tonumber(tool:GetAttribute("BSSlot")), char = char }
	rec.away = away
	local inv = self.it.inventory
	local gone = false
	if inv and away.slot then
		local ok = pcall(function()
			inv.hold(plr, MEMO, away.slot)
			for _, t in ipairs(inv.detach(plr, MEMO)) do t:Destroy() end
		end)
		gone = ok and tool.Parent == nil
	end
	if not gone then tool:Destroy() end

	self.it:_fire(FX.TOSS_THROW, {
		who = plr.Name, -- identity; clients render DisplayName
		bin = idx,
		from = from,
		rim = rimPos,
		outcome = outcome,
		side = side,
		grade = grade,
		seed = seed,
		ceilingY = ceil,
		floorY = floorY,
		cross = cross,
		along = along,
		stand = bin.stand,
		dist = dist,
		held = held,
		windup = windup,
		skin = skin,
		level = wind.level,
	})
	studioLog("%s held %.3f (client %s, server %.3f) err %+.3f half %.3f dist %.1f FAN %d along %+.2f cross %+.2f -> %s %s %s at %s",
		plr.Name, held, tostring(req.held), served, held - Toss.greenAt(along), Toss.greenHalf(dist, cross), dist,
		wind.level, along, cross, grade, outcome, side, bin.def.id)

	-- the landing: the streak, the note, the luck (banked), the thrower's card
	local settled = false
	local function settle()
		if settled then return end
		settled = true
		if rec.flying and rec.flying.token == token then rec.flying = nil end
		local ok, err = pcall(function() self:_landed(rec, bin, dist, outcome, cross) end)
		if not ok then warn("[PaperToss] landed: " .. tostring(err)) end
	end
	rec.flying = { token = token, settle = settle }
	local landT = windup + (if arc.through then arc.through :: number else arc.flight)
	task.delay(landT, settle)
	-- the next memo: crumpled and in the hand
	task.delay(windup + arc.total + (tonumber(K("RETURN_TIME")) or 0.45), function()
		self:_giveBack(rec, away, bin)
	end)
end

function S:_landed(rec: any, bin: any, dist: number, outcome: string, cross: number)
	local plr = rec.plr
	if not plr or plr.Parent == nil then return end
	local make = Toss.isMake(outcome)
	if make then
		rec.streak += 1
		bin.made += 1
	else
		rec.streak = 0
	end
	plr:SetAttribute("BSTossStreak", if rec.streak > 0 then rec.streak else nil)
	local t = self.today
	if make and dist > t.best then
		t.best, t.bestBy, t.bestBin = dist, plr.DisplayName, bin.def.where
	end
	if rec.streak > t.streak then t.streak, t.streakBy = rec.streak, plr.DisplayName end
	self:_syncNote()
	local secs, why = 0, nil
	local base = Toss.luckBase(bin.def.luck or 0, outcome, rec.streak)
	if base > 0 then secs, why = self:_luck(rec.name, base) end
	self:_rollWind(rec) -- the fan moves for the next throw
	self.it.effect:FireClient(plr, {
		fx = FX.TOSS_SCORE,
		outcome = outcome,
		dist = dist,
		bin = bin.i,
		where = bin.def.where,
		streak = rec.streak,
		luck = secs,
		why = why,
		cross = cross,
	})
	studioLog("%s: %s at %s, %d in a row, luck %s (%s)", rec.name, outcome, bin.def.id, rec.streak, tostring(secs), tostring(why))
end

-- the next memo, in the same slot, if you are still here (and still you)
function S:_giveBack(rec: any, away: any, bin: any)
	if rec.away ~= away then return end
	rec.away = nil
	local plr = rec.plr
	if not plr or plr.Parent == nil then return end
	local inv = self.it.inventory
	local function unhold()
		if inv then pcall(inv.unhold, plr, MEMO) end
	end
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (self.open and self.set) or char ~= away.char or not (hum and root) or hum.Health <= 0 then
		return unhold()
	end
	local D = Toss.DESK
	local reach = tonumber(K("RETURN_MAX_DIST")) or 55
	local p = root.Position
	local nearDesk = Vector3.new(p.X - D.x, 0, p.Z - D.z).Magnitude <= reach
	if not nearDesk then return unhold() end
	if self.it:_carries(plr, MEMO) then return unhold() end
	local handFree = char:FindFirstChildOfClass("Tool") == nil
	self:_giveMemo(plr, handFree, true)
	unhold()
end

-- ═══════════════════════════════════════════════════════════════════════
-- LUCK (golf's policy: halved per lucky toss in WINDOW; banked to the bell)
-- ═══════════════════════════════════════════════════════════════════════
function S:_runLive(): boolean
	local r = self.round
	if not r then return false end
	local ok, on = pcall(function() return r.running == true end)
	return ok and on == true
end

function S:_luck(who: string, base: number): (number, string?)
	if KK("LUCK", "ENABLED") ~= true then return 0, "off" end
	if not Players:FindFirstChild(who) then return 0, "gone" end
	local live = self.it:_tradingLive()
	if not live and not self:_runLive() then return 0, "offclock" end
	local handler = self.it._luckHandler
	if not handler then return 0, "unwired" end
	local now = os.clock()
	local log = self.luckLog[who] or {}
	for k = #log, 1, -1 do
		if now - log[k] > (tonumber(KK("LUCK", "WINDOW")) or 300) then table.remove(log, k) end
	end
	self.luckLog[who] = log
	local seconds = math.floor(base * (tonumber(KK("LUCK", "DECAY")) or 0.5) ^ #log + 0.5)
	if seconds < (tonumber(KK("LUCK", "MIN_GRANT")) or 2) then return 0, "cooldown" end
	if not live then
		self.bankedLuck[who] = (self.bankedLuck[who] or 0) + seconds
		table.insert(log, now)
		return seconds, "bell"
	end
	local ok, err = pcall(handler, seconds)
	if not ok then
		warn("[PaperToss] luck handler: " .. tostring(err))
		return 0, "unwired"
	end
	table.insert(log, now)
	return seconds, nil
end

function S:_payBanked()
	local handler = self.it._luckHandler
	local paid = self.bankedLuck
	self.bankedLuck = {}
	if not handler then return end
	for who, s in pairs(paid) do
		if s > 0 and Players:FindFirstChild(who) then
			local ok, err = pcall(handler, s)
			if ok then
				studioLog("%s: banked luck +%ds paid at the bell", who, s)
			else
				warn("[PaperToss] luck handler: " .. tostring(err))
			end
		end
	end
end

-- ═══════════════════════════════════════════════════════════════════════
function S:_watch()
	for name, rec in pairs(self.recs) do
		local plr = rec.plr
		if not plr or plr.Parent == nil then
			self.recs[name] = nil
			continue
		end
		local char = plr.Character
		if char then
			local holding = self.open and self.it:_holding(plr, MEMO) ~= nil
			if (char:GetAttribute("BSSeatGuard") == true) ~= holding then
				char:SetAttribute("BSSeatGuard", if holding then true else nil)
			end
		end
	end
end

function S:onPlayerRemoving(plr: Player)
	local rec = self.recs[plr.Name]
	if rec then
		rec.away, rec.flying = nil, nil
		self.recs[plr.Name] = nil
	end
	-- the luck log stays (keyed on the name): rejoining does not reset the decay
end

-- probes and tests
function S:list(): { any }
	local out = {}
	for _, rec in pairs(self.recs) do
		table.insert(out, { name = rec.name, streak = rec.streak, away = rec.away ~= nil, flying = rec.flying ~= nil,
			level = rec.wind and rec.wind.level, yaw = rec.wind and rec.wind.yaw })
	end
	return out
end

function S:_recOf(name: string): any
	return self.recs[name]
end

-- the dev panel: a memo in the hand, wherever you are (the bins must be out)
function S:devGive(plr: Player): (boolean, string)
	if not (self.open and self.set) then return false, "The bins are away in this phase. OPEN IT NOW first." end
	local rec = self:_rec(plr)
	if rec.away then return false, "Your memo is in the air; another is coming." end
	if self.it:_carries(plr, MEMO) then return true, "You already have a memo." end
	if not self:_giveMemo(plr, true) then return false, "No room for the memo (hotbar and bag full?)." end
	return true, ("A memo in your hand. FAN %s."):format(Toss.windText(rec.wind.level))
end

-- where to stand: in front of THE MEMO DESK, facing the bins
function S:standSpot(): (Vector3, Vector3)
	local D = Toss.DESK
	return Vector3.new(D.x, 0, D.z - D.d / 2 - 2.2), Vector3.new(Toss.BINS[2].x, 2, Toss.BINS[2].z)
end

function S:describe(): string
	return ("[PaperToss] %d bins, %s"):format(#Toss.BINS, if self.open then "OUT" else "away")
end

function S:destroy()
	for _, c in ipairs(self.conns) do c:Disconnect() end
	table.clear(self.conns)
	self:_destroySet()
end

return S
