--!nonstrict
--[[
	BathroomGags (2026-10-21). The owner, after playing live: "there's a
	small toilet and a big toilet; make other funny stuff in there; more
	funny add-ons." Six straight-faced fittings for an absurd trading-floor
	bathroom. Deadpan copy, no exclamation marks, nothing gross.
	docs/WORLD_2026-10-21.md.

	  THE EXECUTIVE WASHROOM   a gold-plated six-panel door on the east wall
	                           in a walnut architrave, KEY HOLDERS ONLY.
	                           TRY THE DOOR: it is locked (a rattle, a line,
	                           the plate beside it counts today's attempts).
	                           One try in DOOR.CRACK_ODDS it opens a crack on
	                           a warm light for a moment, and shuts.
	  THE HAND DRYER           a chrome turbine on the east wall. DRY HANDS
	                           blows you across the room (the client pushes
	                           its own character: BSDryerBlast / BSDryerDir on
	                           the Player) and flaps your hair. It also blows
	                           any glitter off your hands.
	  THE WASHROOM TERMINAL    a market terminal on a swing arm beside the
	                           mirror. The live tickers (the client draws it:
	                           BathroomGags.client, tag BS_BathroomTerminal).
	  THE SOAP                 a gold dispenser by the sink. USE SOAP: gold
	                           glitter on both hands for SOAP.SECONDS.
	  THE SIGN                 EMPLOYEES MUST WASH HANDS / ESPECIALLY YOU,
	                           KEVIN, over the mirror.
	  STALL ONE                DO NOT DISTURB / ON A CALL WITH TOKYO on the
	                           first stall door, a phone murmur inside (off
	                           while somebody really sits there). KNOCK: a
	                           reply from inside.

	Placement is measured, not assumed: each wall fitting is put where a ray
	from inside the room meets BrokeStreet_Map.Rooms / Shell, and the vanity
	ones line up with the mirror (BTH_MirrorFrame). Every Blender mesh
	(world21.py, BGG_*) has a Parts fallback, so this works before the
	import. Prompts are built here on the server (the OfficeGames pattern),
	always on; the toasts go out as MarketEvent { phase = "toast" }.

	── WIRED BY MAIN AS (one guarded pcall) ────────────────────────────
	    local bg = BathroomGags.new({ round = round, setPieces = setPieces })
	    round:addPhaseListener(function(p, pl) bg:onPhase(p, pl) end)
	    bg:registerDevActions(devPanel); bg:start()

	Records the tests read: built, attempts, lastDoor, lastDry, lastSoap,
	lastKnock, sent.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local PropMesh: any = (function()
	local ok, mod = pcall(function() return require(Shared:WaitForChild("PropMesh", 5) :: ModuleScript) end)
	return if ok then mod else nil
end)()

local BathroomGags = {}
BathroomGags.__index = BathroomGags

BathroomGags.FOLDER = "BrokeStreet_BathroomGags"
BathroomGags.TERMINAL_TAG = "BS_BathroomTerminal"
BathroomGags.PROMPT_TAG = "BS_BathroomPrompt"
-- the bathroom, measured 2026-09-29 / 10-17 (x 26..55, z 13..48; the
-- doorway in the south wall x 38..44)
BathroomGags.BOX = { x0 = 26, x1 = 55, z0 = 13, z1 = 48 }

local function BG(): any
	return (Config :: any).BATHROOM_GAGS or {}
end

local function num(v: any, d: number): number
	local n = tonumber(v)
	return if n == nil then d else n
end

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local GOLD = rgb(212, 175, 55)
local WALNUT = rgb(92, 58, 34)
local BRONZE = rgb(62, 46, 34)
local BRASS = rgb(180, 141, 69)
local NAVY = rgb(16, 28, 50)
local INK = rgb(32, 35, 42)
local CREAM = rgb(240, 236, 224)
local ENAMEL = rgb(240, 240, 236)
local CHROME = rgb(209, 213, 219)
local DARK = rgb(40, 42, 48)
local GLOW = rgb(255, 214, 140)
local FACE = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
local FACE_HEAVY = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)

-- ── defaults (Config.BATHROOM_GAGS overrides each) ───────────────────
local DOOR_LINES = {
	"Locked. The key is held by a committee.",
	"Locked. There is a waiting list for the waiting list.",
	"Locked. You hear a string quartet.",
	"Locked. A calm voice inside says occupied.",
	"Locked. Your access level has been noted.",
	"Locked. The handle is warmer than it should be.",
}
local CRACK_LINE = "It opened a crack. For a moment, you saw a fountain."
local DRY_LINES = {
	"Your hands are dry. Your eyebrows have moved.",
	"Rated for light aircraft.",
	"Your hair is now parted on the other side.",
	"Dry. Also, briefly, airborne.",
}
local GLITTER_GONE = "The glitter is now on the ceiling."
local SOAP_LINES = {
	"Premium soap. It does not come off.",
	"Gold-flake formula. Charged to the firm.",
	"Your hands now outperform the market.",
}
local KNOCK_REPLIES = {
	"Not now. Tokyo is up.",
	"A voice says he will call you back after the close.",
	"They are discussing the yen. It is going well.",
	"One moment, please. He is on with Osaka now.",
	"Occupied. It has been occupied since Tuesday.",
}
local KNOCK_REAL = "Somebody really is in there. They are reading the paper."
BathroomGags.DOOR_LINES = DOOR_LINES
BathroomGags.DRY_LINES = DRY_LINES
BathroomGags.SOAP_LINES = SOAP_LINES
BathroomGags.KNOCK_REPLIES = KNOCK_REPLIES

local function lines(t: any, fallback: { string }): { string }
	if typeof(t) == "table" and #t > 0 then return t end
	return fallback
end

function BathroomGags.new(deps: any?)
	local self = setmetatable({}, BathroomGags)
	local d = deps or {}
	self.round = d.round
	self.setPieces = d.setPieces
	self.market = Remotes.get("MarketEvent")
	self.rng = Random.new()
	self.built = nil
	self.attempts = 0
	self.lastDoor = nil
	self.lastDry = nil
	self.lastSoap = nil
	self.lastKnock = nil
	self.sent = {}
	self.cool = {} -- "kind:Player.Name" -> os.clock()
	self.lineAt = {} -- kind -> next line index
	self.glitter = {} -- Player.Name -> { emitters, untilAt }
	self.forceCrack = false
	self.doorBusy = false
	return self
end

-- ═════════════════════════════════════════════════════════════════════
-- small helpers
-- ═════════════════════════════════════════════════════════════════════
local function rootOf(plr: Player): BasePart?
	local c = plr.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	local r = c and c:FindFirstChild("HumanoidRootPart")
	if not hum or hum.Health <= 0 or not r then return nil end
	return r :: BasePart
end

local function inert(p: BasePart)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	inert(p)
	p.Parent = parent
	return p
end

-- a text face on the Front of `host` (PixelsPerStud, so it never stretches)
local function face(host: BasePart, pps: number): SurfaceGui
	local g = Instance.new("SurfaceGui")
	g.Name = "BGG_Face"
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = pps
	g.LightInfluence = 0.6
	g.Parent = host
	return g
end

local function label(parent: Instance, name: string, text: string, color: Color3, pos: UDim2, size: UDim2,
	font: Font?): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.Position = pos
	t.Size = size
	t.FontFace = font or FACE
	t.Text = text
	t.TextColor3 = color
	t.TextScaled = true
	t.Parent = parent
	return t
end

function BathroomGags:_folder(): Folder
	local f = workspace:FindFirstChild(BathroomGags.FOLDER)
	if not f then
		f = Instance.new("Folder")
		f.Name = BathroomGags.FOLDER
		f.Parent = workspace
	end
	return f :: Folder
end

function BathroomGags:_toast(plr: Player?, text: string)
	table.insert(self.sent, { at = os.clock(), to = plr and plr.Name, text = text })
	if #self.sent > 60 then table.remove(self.sent, 1) end
	if plr and plr.Parent then
		self.market:FireClient(plr, { phase = "toast", id = "BATHROOM_TOAST", text = text, hold = 3.6 })
	end
end

-- the next line of a list, in turn (a player trying twice hears two lines)
function BathroomGags:_line(kind: string, list: { string }): string
	local i = self.lineAt[kind] or self.rng:NextInteger(1, #list)
	self.lineAt[kind] = (i % #list) + 1
	return list[i]
end

-- a silent slot until it has an id (BATHROOM_GAGS.SOUNDS.<key> = { id, volume, range, trim })
function BathroomGags:_sound(key: string, at: Instance?, looped: boolean?): Sound?
	local s = (BG().SOUNDS or {})[key]
	local id = s and tonumber(s.id) or 0
	if id <= 0 or not at then return nil end
	local snd = Instance.new("Sound")
	snd.Name = "BGG_" .. key
	snd.SoundId = "rbxassetid://" .. tostring(id)
	snd.Volume = num(s.volume, 0.6)
	snd.RollOffMaxDistance = num(s.range, 40)
	snd.RollOffMinDistance = num(s.near, 6)
	snd.RollOffMode = Enum.RollOffMode.InverseTapered
	snd.Looped = looped == true
	if typeof(s.trim) == "table" and tonumber(s.trim[1]) and tonumber(s.trim[2]) then
		snd.PlaybackRegionsEnabled = true
		snd.PlaybackRegion = NumberRange.new(s.trim[1], s.trim[2])
		if looped then snd.LoopRegion = NumberRange.new(s.trim[1], s.trim[2]) end
	end
	snd.Parent = at
	snd:Play()
	if not looped then
		task.delay(num(s.life, 10), function()
			if snd.Parent then snd:Destroy() end
		end)
	end
	return snd
end

-- per player per kind; true = allowed now (and starts the cooldown)
function BathroomGags:_cool(kind: string, plr: Player, seconds: number): boolean
	local key = kind .. ":" .. plr.Name
	local now = os.clock()
	if self.cool[key] and now - self.cool[key] < seconds then return false end
	self.cool[key] = now
	return true
end

local PAD = { [Enum.KeyCode.E] = Enum.KeyCode.ButtonX }
function BathroomGags:_prompt(host: Instance, name: string, action: string, object: string, hold: number,
	dist: number?): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.Name = name
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = hold
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.GamepadKeyCode = PAD[Enum.KeyCode.E]
	p.MaxActivationDistance = dist or 7
	p.RequiresLineOfSight = false
	p.Parent = host
	CollectionService:AddTag(p, BathroomGags.PROMPT_TAG)
	return p
end

local function nearEnough(plr: Player, at: Vector3, dist: number): boolean
	local r = rootOf(plr)
	return r ~= nil and (r.Position - at).Magnitude <= dist
end

-- ═════════════════════════════════════════════════════════════════════
-- measuring the room
-- ═════════════════════════════════════════════════════════════════════
local function map(): Instance?
	return workspace:FindFirstChild("BrokeStreet_Map")
end

local function bathPart(name: string): { BasePart }
	local out = {}
	local m = map()
	local set = m and m:FindFirstChild("BTH_BathroomSet", true)
	if not set then return out end
	for _, d in ipairs(set:GetDescendants()) do
		if d:IsA("BasePart") and d.Name == name then table.insert(out, d) end
	end
	return out
end
BathroomGags._bathPart = bathPart

-- a part's world box (MeshParts carry the importer's baked rotation)
local function worldBox(p: BasePart): (Vector3, Vector3)
	local cf, h = p.CFrame, p.Size / 2
	local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
	local ext = Vector3.new(
		math.abs(r.X) * h.X + math.abs(u.X) * h.Y + math.abs(l.X) * h.Z,
		math.abs(r.Y) * h.X + math.abs(u.Y) * h.Y + math.abs(l.Y) * h.Z,
		math.abs(r.Z) * h.X + math.abs(u.Z) * h.Y + math.abs(l.Z) * h.Z)
	return cf.Position - ext, cf.Position + ext
end
BathroomGags.worldBox = worldBox

-- where a ray from inside the room meets a wall (Rooms / Shell only)
local function wallHit(from: Vector3, dir: Vector3): (Vector3?, Vector3?)
	local m = map()
	if not m then return nil, nil end
	local list = {}
	for _, n in ipairs({ "Rooms", "Shell" }) do
		local f = m:FindFirstChild(n)
		if f then table.insert(list, f) end
	end
	if #list == 0 then return nil, nil end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = list
	params.RespectCanCollide = false
	local hit = workspace:Raycast(from, dir.Unit * 24, params)
	if hit then return hit.Position, hit.Normal end
	return nil, nil
end

-- a wall frame: origin on the wall surface at `y`, LookVector into the room
-- (the BGG_ models' front is -Z, their wall plane z 0). `fallback` is the
-- plane to use when nothing is hit.
local function wallFrame(from: Vector3, dir: Vector3, y: number, fallback: Vector3): CFrame
	local at, n = wallHit(from, dir)
	if not at or not n then
		at, n = fallback, -dir.Unit
	end
	-- keep the normal horizontal and on an axis (the walls are)
	local nn = Vector3.new(n.X, 0, n.Z)
	if math.abs(nn.X) >= math.abs(nn.Z) then
		nn = Vector3.new(math.sign(nn.X), 0, 0)
	else
		nn = Vector3.new(0, 0, math.sign(nn.Z))
	end
	local p = Vector3.new(at.X, y, at.Z)
	return CFrame.lookAt(p, p + nn)
end
BathroomGags.wallFrame = wallFrame

-- a template copy at `frame` (anchored, inert), or nil (then the Parts)
local function mesh(name: string, ref: string, refAt: Vector3, frame: CFrame, parent: Instance): Model?
	if not PropMesh then return nil end
	local ok, m = pcall(PropMesh.clone, name, ref, refAt)
	if not ok or not m then return nil end
	m:PivotTo(frame)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then inert(d) end
	end
	m.Parent = parent
	return m
end

local function look(m: Instance, name: string, color: Color3, mat: Enum.Material, refl: number?)
	local p = m:FindFirstChild(name, true)
	if p and p:IsA("BasePart") then
		p.Color = color
		p.Material = mat
		p.Reflectance = refl or 0
	end
end

-- ═════════════════════════════════════════════════════════════════════
-- the build
-- ═════════════════════════════════════════════════════════════════════
function BathroomGags:start()
	if BG().ENABLED == false then return end
	local ok, err = pcall(function() self:build() end)
	if not ok then warn("[BathroomGags] build failed: " .. tostring(err)) end
	-- glitter wears off; the murmur follows the stall's seat
	local acc = 0
	self.beat = RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.5 then return end
		acc = 0
		self:_expireGlitter()
		self:_syncMurmur()
	end)
	Players.PlayerRemoving:Connect(function(plr)
		self.glitter[plr.Name] = nil
		for k in pairs(self.cool) do
			if string.sub(k, -#plr.Name - 1) == ":" .. plr.Name then self.cool[k] = nil end
		end
	end)
end

function BathroomGags:onPhase(phase: string, _payload: any)
	if phase == Config.PHASE.PREP then
		self.attempts = 0
		self:_writeAttempts()
	end
end

function BathroomGags:build()
	local old = workspace:FindFirstChild(BathroomGags.FOLDER)
	if old then old:Destroy() end
	local f = self:_folder()
	self.built = {}
	local B = BathroomGags.BOX
	local midZ = (B.z0 + B.z1) / 2

	-- the vanity: the mirror's x, its top, its back plane
	local mirror = bathPart("BTH_MirrorFrame")[1]
	local disp = bathPart("BTH_DispenserBody")[1]
	local mLo, mHi = Vector3.new(40.1, 2.9, 46.0), Vector3.new(42.9, 6.1, 46.2)
	if mirror then mLo, mHi = worldBox(mirror) end
	local mirrorX = (mLo.X + mHi.X) / 2
	-- the wall behind the vanity; the fittings line up with whichever is
	-- nearer the room: the wall, or the mirror's back
	local northFrame = wallFrame(Vector3.new(38.3, 4.6, midZ), Vector3.new(0, 0, 1), 4.6, Vector3.new(38.3, 4.6, 46.2))
	local vanityZ = math.min(northFrame.Position.Z, mHi.Z)
	local function vanity(x: number, y: number): CFrame
		local p = Vector3.new(x, y, vanityZ)
		return CFrame.lookAt(p, p + Vector3.new(0, 0, -1))
	end

	-- 1. THE EXECUTIVE WASHROOM, on the east wall
	local doorZ = num(BG().DOOR and BG().DOOR.Z, 30)
	local doorFrame = wallFrame(Vector3.new(48, 4, doorZ), Vector3.new(1, 0, 0), 0, Vector3.new(55, 0, doorZ))
	self.built.door = self:_buildDoor(f, doorFrame)

	-- 2. THE HAND DRYER, on the east wall toward the north
	local dryZ = num(BG().DRYER and BG().DRYER.Z, 41)
	local dryFrame = wallFrame(Vector3.new(48, 3.9, dryZ), Vector3.new(1, 0, 0), 3.9, Vector3.new(55, 3.9, dryZ))
	self.built.dryer = self:_buildDryer(f, dryFrame)

	-- 3. THE WASHROOM TERMINAL, left of the mirror (between the last stall
	--    and the mirror's frame)
	local termX = num(BG().TERMINAL and BG().TERMINAL.X, mLo.X - 1.8)
	self.built.terminal = self:_buildTerminal(f, vanity(termX, 4.6))

	-- 4. THE SOAP, between the mirror and the paper towels
	local soapX = mHi.X + 0.72
	if disp then
		local dLo = worldBox(disp)
		soapX = (mHi.X + dLo.X) / 2
	end
	self.built.soap = self:_buildSoap(f, vanity(soapX, 3.45))

	-- 5. THE SIGN, over the mirror
	self.built.kevin = self:_buildKevin(f, vanity(mirrorX, mHi.Y + 0.95))

	-- 6. STALL ONE, the westmost stall door
	local doors = bathPart("BTH_StallDoor")
	table.sort(doors, function(a, b) return a.Position.X < b.Position.X end)
	if doors[1] then
		self.built.stall = self:_buildStall(f, doors[1], midZ)
	end
	self:_writeAttempts()
	return self.built
end

-- ── 1. the door ──────────────────────────────────────────────────────
function BathroomGags:_buildDoor(f: Folder, frame: CFrame): any
	local model = Instance.new("Model")
	model.Name = "BGG_ExecutiveWashroom"
	model.Parent = f
	local moving: { BasePart } = {}
	local m = mesh("BGG_ExecDoor", "BGG_DOR_Frame", Vector3.new(0, 4.815, -0.275), frame, model)
	if m then
		look(m, "BGG_DOR_Frame", WALNUT, Enum.Material.Wood)
		look(m, "BGG_DOR_Leaf", GOLD, Enum.Material.Foil, 0.1)
		look(m, "BGG_DOR_Hardware", BRONZE, Enum.Material.Metal, 0.1)
		look(m, "BGG_DOR_Led", rgb(205, 50, 45), Enum.Material.Neon)
		for _, n in ipairs({ "BGG_DOR_Leaf", "BGG_DOR_Hardware", "BGG_DOR_Led" }) do
			local p = m:FindFirstChild(n, true)
			if p and p:IsA("BasePart") then table.insert(moving, p) end
		end
	else
		-- the Parts door: a walnut architrave, a gold leaf, a lever, a lock
		for _, b in ipairs({
			{ Vector3.new(0.6, 8.9, 0.28), Vector3.new(-2.5, 4.45, -0.14) },
			{ Vector3.new(0.6, 8.9, 0.28), Vector3.new(2.5, 4.45, -0.14) },
			{ Vector3.new(5.6, 0.6, 0.28), Vector3.new(0, 8.9, -0.14) },
			{ Vector3.new(6.2, 0.42, 0.55), Vector3.new(0, 9.42, -0.275) },
		}) do
			part(model, "BGG_DOR_Frame", b[1], frame * CFrame.new(b[2]), WALNUT, Enum.Material.Wood)
		end
		table.insert(moving, part(model, "BGG_DOR_Leaf", Vector3.new(4.36, 8.56, 0.16), frame * CFrame.new(0, 4.3, -0.14),
			GOLD, Enum.Material.Foil))
		table.insert(moving, part(model, "BGG_DOR_Hardware", Vector3.new(0.78, 0.12, 0.14), frame * CFrame.new(1.4, 3.6, -0.3),
			BRONZE, Enum.Material.Metal))
		table.insert(moving, part(model, "BGG_DOR_Hardware", Vector3.new(0.46, 0.96, 0.06), frame * CFrame.new(1.72, 4.75, -0.25),
			BRONZE, Enum.Material.Metal))
		table.insert(moving, part(model, "BGG_DOR_Led", Vector3.new(0.12, 0.12, 0.04), frame * CFrame.new(1.72, 5.05, -0.3),
			rgb(205, 50, 45), Enum.Material.Neon))
	end

	-- KEY HOLDERS ONLY, a brass plate on the leaf (it swings with it)
	local plate = part(model, "BGG_KeyPlate", Vector3.new(1.8, 0.44, 0.04), frame * CFrame.new(0, 6.25, -0.27), BRASS,
		Enum.Material.Metal)
	local g = face(plate, 120)
	label(g, "Text", "KEY HOLDERS ONLY", rgb(44, 30, 18), UDim2.fromScale(0.06, 0.16), UDim2.fromScale(0.88, 0.68))
	table.insert(moving, plate)

	-- the header over the cornice
	local header = part(model, "BGG_Header", Vector3.new(5.4, 0.78, 0.08), frame * CFrame.new(0, 10.3, -0.04), WALNUT,
		Enum.Material.Wood)
	label(face(header, 90), "Text", "EXECUTIVE WASHROOM", rgb(206, 170, 96), UDim2.fromScale(0.05, 0.14),
		UDim2.fromScale(0.9, 0.72), FACE_HEAVY)

	-- today's attempts, an enamel plate on the handle side
	local tally = part(model, "BGG_Attempts", Vector3.new(1.4, 0.8, 0.04), frame * CFrame.new(3.85, 4.7, -0.02), ENAMEL)
	local tg = face(tally, 120)
	local frameUi = Instance.new("UIStroke")
	frameUi.Color = INK
	frameUi.Thickness = 3
	frameUi.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	local bg = Instance.new("Frame")
	bg.BackgroundTransparency = 1
	bg.Size = UDim2.fromScale(1, 1)
	bg.Parent = tg
	frameUi.Parent = bg
	label(bg, "Title", "ATTEMPTS TODAY", INK, UDim2.fromScale(0.08, 0.08), UDim2.fromScale(0.84, 0.3))
	local count = label(bg, "Count", "0", INK, UDim2.fromScale(0.1, 0.4), UDim2.fromScale(0.8, 0.52), FACE_HEAVY)

	-- the light from inside: hidden behind the leaf until it opens
	local glow = part(model, "BGG_Glow", Vector3.new(4.2, 8.4, 0.03), frame * CFrame.new(0, 4.3, -0.035), GLOW,
		Enum.Material.Neon)
	glow.Transparency = 1
	local light = Instance.new("PointLight")
	light.Color = GLOW
	light.Brightness = 2
	light.Range = 12
	light.Shadows = false
	light.Enabled = false
	light.Parent = glow

	local host = part(model, "BGG_DoorHost", Vector3.new(4.4, 7, 0.4), frame * CFrame.new(0, 3.6, -0.7), WALNUT)
	host.Transparency = 1
	local prompt = self:_prompt(host, "TryDoor", "TRY THE DOOR", "EXECUTIVE WASHROOM", 0, 8)
	prompt.Triggered:Connect(function(plr)
		self:tryDoor(plr)
	end)

	local hinge = frame * CFrame.new(-2.18, 0, -0.14)
	local rel = {}
	for i, p in ipairs(moving) do rel[i] = hinge:ToObjectSpace(p.CFrame) end
	return {
		model = model, frame = frame, hinge = hinge, moving = moving, rel = rel, glow = glow, light = light,
		count = count, prompt = prompt, host = host, plate = plate, header = header, tally = tally,
	}
end

function BathroomGags:_writeAttempts()
	local d = self.built and self.built.door
	if d and d.count then d.count.Text = tostring(self.attempts) end
end

-- the leaf at `deg` degrees open (into the room, about the hinge)
function BathroomGags:_swing(deg: number)
	local d = self.built and self.built.door
	if not d then return end
	local rot = d.hinge * CFrame.Angles(0, math.rad(deg), 0)
	for i, p in ipairs(d.moving) do
		if p.Parent then p.CFrame = rot * d.rel[i] end
	end
end

function BathroomGags:_animate(seconds: number, fn: (number) -> ())
	local t0 = os.clock()
	while true do
		local a = math.min((os.clock() - t0) / seconds, 1)
		fn(a)
		if a >= 1 then break end
		RunService.Heartbeat:Wait()
	end
end

--[[
	TRY THE DOOR. Returns { attempts, crack, line }. opts.crack forces the
	crack (dev, tests), opts.skipReach skips the distance check, opts.wait
	runs the animation inline (tests).
]]
function BathroomGags:tryDoor(plr: Player?, opts: any?): any?
	local o = opts or {}
	local D = BG().DOOR or {}
	local d = self.built and self.built.door
	if not d then return nil end
	if plr and not o.skipReach and not nearEnough(plr, d.host.Position, 12) then return nil end
	if plr and not o.force and not self:_cool("door", plr, num(D.COOLDOWN, 1.2)) then return nil end
	if self.doorBusy and not o.force then return nil end
	self.attempts += 1
	self:_writeAttempts()
	local crack = o.crack == true or self.forceCrack or self.rng:NextNumber() < 1 / math.max(num(D.CRACK_ODDS, 40), 1)
	self.forceCrack = false
	local line = if crack then (D.CRACK_LINE or CRACK_LINE) else self:_line("door", lines(D.LINES, DOOR_LINES))
	local rec = { at = os.clock(), who = plr and plr.Name, attempts = self.attempts, crack = crack, line = line, done = false }
	self.lastDoor = rec
	self:_toast(plr, line)
	self.doorBusy = true
	local function run()
		if crack then
			self:_sound("DOOR_OPEN", d.host)
			d.glow.Transparency = 0
			d.light.Enabled = true
			local open = num(D.CRACK_DEGREES, 14)
			self:_animate(0.35, function(a) self:_swing(open * (1 - (1 - a) ^ 2)) end)
			task.wait(num(D.CRACK_SECONDS, 1.6))
			self:_animate(0.3, function(a) self:_swing(open * (1 - a * a)) end)
			self:_sound("DOOR_SHUT", d.host)
		else
			self:_sound("DOOR", d.host)
			self:_animate(0.36, function(a) self:_swing(0.9 * math.sin(a * math.pi * 6) * (1 - a)) end)
		end
		self:_swing(0)
		d.glow.Transparency = 1
		d.light.Enabled = false
		self.doorBusy = false
		rec.done = true
	end
	if o.wait then run() else task.spawn(run) end
	return rec
end

-- ── 2. the dryer ─────────────────────────────────────────────────────
function BathroomGags:_buildDryer(f: Folder, frame: CFrame): any
	local model = Instance.new("Model")
	model.Name = "BGG_HandDryer"
	model.Parent = f
	local m = mesh("BGG_Dryer", "BGG_DRY_Plate", Vector3.new(0, 0, -0.03), frame, model)
	if m then
		look(m, "BGG_DRY_Body", CHROME, Enum.Material.Metal, 0.3)
		look(m, "BGG_DRY_Nozzle", DARK, Enum.Material.SmoothPlastic)
		look(m, "BGG_DRY_Plate", ENAMEL, Enum.Material.SmoothPlastic)
	else
		part(model, "BGG_DRY_Plate", Vector3.new(1.24, 1.12, 0.06), frame * CFrame.new(0, 0, -0.03), ENAMEL)
		part(model, "BGG_DRY_Body", Vector3.new(1.1, 0.92, 0.74), frame * CFrame.new(0, 0.06, -0.44), CHROME, Enum.Material.Metal)
		part(model, "BGG_DRY_Nozzle", Vector3.new(0.5, 0.2, 0.34), frame * CFrame.new(0, -0.46, -0.6), DARK)
	end
	-- the blast: a small emitter part under the nozzle, pointing out and down
	local nozzle = (frame * CFrame.new(0, -0.6, -0.75)).Position
	local out = frame.LookVector
	local jet = part(model, "BGG_DryerJet", Vector3.new(0.2, 0.2, 0.2),
		CFrame.lookAt(nozzle, nozzle + (out * 0.8 + Vector3.new(0, -0.6, 0)).Unit), DARK)
	jet.Transparency = 1
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "BGG_Air"
	pe.EmissionDirection = Enum.NormalId.Front
	pe.Enabled = false
	pe.Rate = 0
	pe.Speed = NumberRange.new(18, 28)
	pe.SpreadAngle = Vector2.new(22, 22)
	pe.Lifetime = NumberRange.new(0.25, 0.45)
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(1, 0.7) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
	pe.Color = ColorSequence.new(rgb(235, 240, 245))
	pe.Drag = 4
	pe.Parent = jet
	local gold = pe:Clone()
	gold.Name = "BGG_GlitterOff"
	gold.Color = ColorSequence.new(rgb(245, 197, 66), rgb(255, 232, 150))
	gold.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	gold.LightEmission = 0.7
	gold.Size = NumberSequence.new(0.18)
	gold.Lifetime = NumberRange.new(0.8, 1.4)
	gold.Acceleration = Vector3.new(0, 12, 0)
	gold.Parent = jet

	local host = part(model, "BGG_DryerHost", Vector3.new(1.6, 1.4, 1.2), frame * CFrame.new(0, -0.5, -1.0), DARK)
	host.Transparency = 1
	local prompt = self:_prompt(host, "Dry", "DRY HANDS", "HAND DRYER", num(BG().DRYER and BG().DRYER.HOLD, 0.3), 7)
	prompt.Triggered:Connect(function(plr)
		self:dry(plr)
	end)
	return { model = model, frame = frame, normal = out, air = pe, glitterOff = gold, host = host, prompt = prompt }
end

--[[
	DRY HANDS. The push is the client's (its own character): the Player gets
	BSDryerDir (the wall's normal, flat) and BSDryerBlast (a counter). The
	glitter, if any, goes. Returns the record, or nil (cooldown / reach).
]]
function BathroomGags:dry(plr: Player, opts: any?): any?
	local o = opts or {}
	local D = BG().DRYER or {}
	local d = self.built and self.built.dryer
	if not d or not plr then return nil end
	if not o.skipReach and not nearEnough(plr, d.host.Position, 10) then return nil end
	if not o.force and not self:_cool("dry", plr, num(D.COOLDOWN, 4)) then return nil end
	local hadGlitter = self.glitter[plr.Name] ~= nil
	local line = self:_line("dry", lines(D.LINES, DRY_LINES))
	if hadGlitter then
		self:_clearGlitter(plr.Name)
		line = D.GLITTER_LINE or GLITTER_GONE
		d.glitterOff:Emit(40)
	end
	d.air:Emit(num(D.PUFFS, 36))
	self:_sound("DRYER", d.host)
	plr:SetAttribute("BSDryerDir", d.normal)
	plr:SetAttribute("BSDryerBlast", (tonumber(plr:GetAttribute("BSDryerBlast")) or 0) + 1)
	self:_toast(plr, line)
	local rec = { at = os.clock(), who = plr.Name, dir = d.normal, glitterGone = hadGlitter, line = line }
	self.lastDry = rec
	return rec
end

-- ── 3. the terminal ──────────────────────────────────────────────────
function BathroomGags:_buildTerminal(f: Folder, frame: CFrame): any
	local model = Instance.new("Model")
	model.Name = "BGG_WashroomTerminal"
	model.Parent = f
	local m = mesh("BGG_Terminal", "BGG_TRM_Screen", Vector3.new(0, 0.06, -1.105), frame, model)
	if m then
		look(m, "BGG_TRM_Arm", rgb(150, 158, 170), Enum.Material.Metal, 0.1)
		look(m, "BGG_TRM_Case", rgb(22, 24, 30), Enum.Material.SmoothPlastic)
		look(m, "BGG_TRM_Screen", rgb(10, 14, 24), Enum.Material.SmoothPlastic)
		look(m, "BGG_TRM_Keys", rgb(58, 60, 66), Enum.Material.SmoothPlastic)
		look(m, "BGG_TRM_KeysHot", rgb(232, 170, 40), Enum.Material.SmoothPlastic)
	else
		part(model, "BGG_TRM_Arm", Vector3.new(0.14, 0.14, 0.9), frame * CFrame.new(0, 0, -0.45), rgb(150, 158, 170), Enum.Material.Metal)
		part(model, "BGG_TRM_Case", Vector3.new(2.05, 1.35, 0.16), frame * CFrame.new(0, 0.04, -1.02), rgb(22, 24, 30))
		part(model, "BGG_TRM_Keys", Vector3.new(1.8, 0.08, 0.55), frame * CFrame.new(0, -1.0, -0.7), rgb(58, 60, 66))
		part(model, "BGG_TRM_KeysHot", Vector3.new(1.65, 0.05, 0.09), frame * CFrame.new(0, -0.95, -0.86), rgb(232, 170, 40))
	end
	-- the screen: a Gui host 0.02 in front of the glass; the client draws it
	local screen = part(model, "BGG_TermScreen", Vector3.new(1.85, 1.12, 0.02), frame * CFrame.new(0, 0.06, -1.13),
		rgb(10, 14, 24))
	screen.Transparency = 1
	local g = face(screen, 220)
	g.Name = "BGG_TermGui"
	g.LightInfluence = 0
	g:SetAttribute("BSRows", num(BG().TERMINAL and BG().TERMINAL.ROWS, 5))
	CollectionService:AddTag(screen, BathroomGags.TERMINAL_TAG)
	return { model = model, frame = frame, screen = screen, gui = g }
end

-- ── 4. the soap ──────────────────────────────────────────────────────
function BathroomGags:_buildSoap(f: Folder, frame: CFrame): any
	local model = Instance.new("Model")
	model.Name = "BGG_Soap"
	model.Parent = f
	local m = mesh("BGG_Soap", "BGG_SOP_Body", Vector3.new(0, 0, -0.22), frame, model)
	if m then
		look(m, "BGG_SOP_Body", GOLD, Enum.Material.Foil, 0.1)
		look(m, "BGG_SOP_Window", rgb(232, 196, 96), Enum.Material.Glass)
		look(m, "BGG_SOP_Lever", CHROME, Enum.Material.Metal, 0.3)
	else
		part(model, "BGG_SOP_Body", Vector3.new(0.6, 0.92, 0.42), frame * CFrame.new(0, 0, -0.22), GOLD, Enum.Material.Foil)
		part(model, "BGG_SOP_Lever", Vector3.new(0.42, 0.12, 0.24), frame * CFrame.new(0, -0.4, -0.4), CHROME, Enum.Material.Metal)
	end
	local host = part(model, "BGG_SoapHost", Vector3.new(0.9, 1.2, 0.8), frame * CFrame.new(0, -0.1, -0.6), GOLD)
	host.Transparency = 1
	local prompt = self:_prompt(host, "Soap", "USE SOAP", "PREMIUM SOAP", 0, 6)
	prompt.Triggered:Connect(function(plr)
		self:soap(plr)
	end)
	return { model = model, frame = frame, host = host, prompt = prompt }
end

local function hands(char: Model): { BasePart }
	local out = {}
	for _, n in ipairs({ "RightHand", "LeftHand", "Right Arm", "Left Arm" }) do
		local p = char:FindFirstChild(n)
		if p and p:IsA("BasePart") then table.insert(out, p) end
		if #out == 2 then break end
	end
	return out
end
BathroomGags.hands = hands

function BathroomGags:_clearGlitter(name: string)
	local g = self.glitter[name]
	self.glitter[name] = nil
	if g then
		for _, e in ipairs(g.emitters) do
			if e.Parent then e:Destroy() end
		end
	end
end

function BathroomGags:_expireGlitter()
	local now = os.clock()
	for name, g in pairs(self.glitter) do
		if now >= g.untilAt then self:_clearGlitter(name) end
	end
end

--[[
	USE SOAP: gold glitter on both hands for SOAP.SECONDS (again: longer).
	Returns the record, or nil.
]]
function BathroomGags:soap(plr: Player, opts: any?): any?
	local o = opts or {}
	local S = BG().SOAP or {}
	local d = self.built and self.built.soap
	if not d or not plr then return nil end
	if not o.skipReach and not nearEnough(plr, d.host.Position, 9) then return nil end
	if not o.force and not self:_cool("soap", plr, num(S.COOLDOWN, 1.5)) then return nil end
	local char = plr.Character
	if not char then return nil end
	local secs = num(o.seconds, num(S.SECONDS, 90))
	local g = self.glitter[plr.Name]
	if g then
		g.untilAt = os.clock() + secs
	else
		g = { emitters = {}, untilAt = os.clock() + secs }
		for _, h in ipairs(hands(char)) do
			local e = Instance.new("ParticleEmitter")
			e.Name = "BGG_Glitter"
			e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			e.Color = ColorSequence.new(rgb(245, 197, 66), rgb(255, 232, 150))
			e.LightEmission = 0.7
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.16), NumberSequenceKeypoint.new(1, 0) })
			e.Lifetime = NumberRange.new(0.6, 1.0)
			e.Rate = num(S.RATE, 7)
			e.Speed = NumberRange.new(0.4, 1.2)
			e.SpreadAngle = Vector2.new(180, 180)
			e.Acceleration = Vector3.new(0, -2, 0)
			e.Parent = h
			table.insert(g.emitters, e)
		end
		self.glitter[plr.Name] = g
	end
	self:_sound("SOAP", d.host)
	local line = self:_line("soap", lines(S.LINES, SOAP_LINES))
	self:_toast(plr, line)
	local rec = { at = os.clock(), who = plr.Name, emitters = #g.emitters, untilAt = g.untilAt, line = line }
	self.lastSoap = rec
	return rec
end

-- ── 5. the sign ──────────────────────────────────────────────────────
function BathroomGags:_buildKevin(f: Folder, frame: CFrame): BasePart
	local K = BG().KEVIN or {}
	local sign = part(f, "BGG_KevinSign", Vector3.new(3.6, 1.15, 0.06), frame * CFrame.new(0, 0, -0.03), ENAMEL)
	local g = face(sign, 110)
	local bg = Instance.new("Frame")
	bg.BackgroundTransparency = 1
	bg.Size = UDim2.fromScale(1, 1)
	bg.Parent = g
	local stroke = Instance.new("UIStroke")
	stroke.Color = NAVY
	stroke.Thickness = 4
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = bg
	label(bg, "Line1", K.TITLE or "EMPLOYEES MUST WASH HANDS", NAVY, UDim2.fromScale(0.05, 0.1), UDim2.fromScale(0.9, 0.46),
		FACE_HEAVY)
	label(bg, "Line2", K.LINE or "ESPECIALLY YOU, KEVIN", rgb(150, 36, 36), UDim2.fromScale(0.18, 0.6),
		UDim2.fromScale(0.64, 0.28))
	return sign
end

-- ── 6. stall one ─────────────────────────────────────────────────────
function BathroomGags:_buildStall(f: Folder, door: BasePart, roomZ: number): any
	local lo, hi = worldBox(door)
	local toward = if roomZ < door.Position.Z then -1 else 1
	local frontZ = if toward < 0 then lo.Z else hi.Z
	local x = door.Position.X + 0.5
	local p = Vector3.new(x, 4.5, frontZ + toward * 0.025)
	local cf = CFrame.lookAt(p, p + Vector3.new(0, 0, toward))
	local card = part(f, "BGG_DoNotDisturb", Vector3.new(0.78, 1.2, 0.03), cf, CREAM)
	local g = face(card, 160)
	label(g, "Line1", "DO NOT DISTURB", NAVY, UDim2.fromScale(0.08, 0.12), UDim2.fromScale(0.84, 0.36), FACE_HEAVY)
	local rule = Instance.new("Frame")
	rule.BackgroundColor3 = NAVY
	rule.BorderSizePixel = 0
	rule.Position = UDim2.fromScale(0.2, 0.52)
	rule.Size = UDim2.fromScale(0.6, 0.015)
	rule.Parent = g
	label(g, "Line2", "ON A CALL WITH TOKYO", INK, UDim2.fromScale(0.1, 0.6), UDim2.fromScale(0.8, 0.26))
	-- the murmur comes from inside the stall
	local inside = Vector3.new(door.Position.X, 3, door.Position.Z - toward * 2)
	local speaker = part(f, "BGG_StallInside", Vector3.new(0.2, 0.2, 0.2), CFrame.new(inside), DARK)
	speaker.Transparency = 1
	local host = part(f, "BGG_StallHost", Vector3.new(2.4, 4, 0.4), CFrame.new(door.Position.X, 3.4, frontZ + toward * 0.4), DARK)
	host.Transparency = 1
	local prompt = self:_prompt(host, "Knock", "KNOCK", "OCCUPIED", 0, 7)
	prompt.Triggered:Connect(function(plr)
		self:knock(plr)
	end)
	return { card = card, door = door, inside = inside, speaker = speaker, host = host, prompt = prompt, murmur = nil }
end

-- the toilet seat inside stall one (Interactables builds the Seats). Found
-- once and kept; a miss is looked for again at most every 10 s.
function BathroomGags:_stallSeat(): Seat?
	local st = self.built and self.built.stall
	if not st then return nil end
	if st.seat and st.seat.Parent then return st.seat end
	if st.seatLookedAt and os.clock() - st.seatLookedAt < 10 then return nil end
	st.seatLookedAt = os.clock()
	local best, bestD = nil, 4
	for _, d in ipairs(bathPart("BTH_ToiletSit")) do
		local dist = (Vector3.new(d.Position.X, 0, d.Position.Z) - Vector3.new(st.inside.X, 0, st.inside.Z)).Magnitude
		if d:IsA("Seat") and dist < bestD then best, bestD = d, dist end
	end
	-- Interactables may have put the seats beside the meshes, not inside the set
	if not best then
		local m = map()
		if m then
			for _, d in ipairs(m:GetDescendants()) do
				if d:IsA("Seat") and d.Name == "BTH_ToiletSit" then
					local dist = (Vector3.new(d.Position.X, 0, d.Position.Z) - Vector3.new(st.inside.X, 0, st.inside.Z)).Magnitude
					if dist < bestD then best, bestD = d, dist end
				end
			end
		end
	end
	st.seat = best
	return best
end

function BathroomGags:stallOccupied(): boolean
	local seat = self:_stallSeat()
	return seat ~= nil and seat.Occupant ~= nil
end

-- the murmur plays while nobody really sits in stall one
function BathroomGags:_syncMurmur()
	local st = self.built and self.built.stall
	if not st then return end
	local want = not self:stallOccupied()
	if want and not (st.murmur and st.murmur.Parent) then
		st.murmur = self:_sound("MURMUR", st.speaker, true)
	elseif not want and st.murmur then
		st.murmur:Destroy()
		st.murmur = nil
	end
end

--[[
	KNOCK on stall one: a knock, then (REPLY_DELAY s later) a reply from
	inside. Returns the record (its `reply` is set straight away).
]]
function BathroomGags:knock(plr: Player?, opts: any?): any?
	local o = opts or {}
	local K = BG().STALL or {}
	local st = self.built and self.built.stall
	if not st then return nil end
	if plr and not o.skipReach and not nearEnough(plr, st.host.Position, 10) then return nil end
	if plr and not o.force and not self:_cool("knock", plr, num(K.COOLDOWN, 2.5)) then return nil end
	local real = self:stallOccupied()
	local reply = if real then (K.REAL_LINE or KNOCK_REAL) else self:_line("knock", lines(K.REPLIES, KNOCK_REPLIES))
	local rec = { at = os.clock(), who = plr and plr.Name, reply = reply, real = real, sent = false }
	self.lastKnock = rec
	self:_sound("KNOCK", st.host)
	local function answer()
		rec.sent = true
		self:_toast(plr, reply)
	end
	if o.now then answer() else task.delay(num(K.REPLY_DELAY, 0.9), answer) end
	return rec
end

-- ═════════════════════════════════════════════════════════════════════
-- dev panel
-- ═════════════════════════════════════════════════════════════════════
function BathroomGags:registerDevActions(dp: any)
	if not dp or not dp._add then return end
	local function add(def)
		def.service = "bathroomGags"
		def.group = def.group or "SCENES"
		def.section = def.section or "BATHROOM GAGS"
		def.mutates = true
		def.studioOnly = true
		dp:_add(def)
	end
	add({ id = "bath.crack", label = "OPEN THE EXECUTIVE WASHROOM", sub = "the gold door opens a crack, once",
		run = function(ctx, plr, _a)
			local r = ctx.svc.bathroomGags:tryDoor(plr, { crack = true, skipReach = true, force = true })
			return r ~= nil, if r then "It opened a crack." else "No door was built."
		end })
	add({ id = "bath.dry", label = "THE HAND DRYER, ON ME", sub = "the blast and the hair, wherever you stand",
		run = function(ctx, plr, _a)
			local r = ctx.svc.bathroomGags:dry(plr, { skipReach = true, force = true })
			return r ~= nil, if r then r.line else "No dryer was built."
		end })
	add({ id = "bath.soap", label = "GOLD SOAP, ON ME", sub = "glitter on both hands",
		run = function(ctx, plr, _a)
			local r = ctx.svc.bathroomGags:soap(plr, { skipReach = true, force = true })
			return r ~= nil, if r then r.line else "No soap was built."
		end })
	add({ id = "bath.knock", label = "KNOCK ON STALL ONE", sub = "the reply from Tokyo",
		run = function(ctx, plr, _a)
			local r = ctx.svc.bathroomGags:knock(plr, { skipReach = true, force = true, now = true })
			return r ~= nil, if r then r.reply else "No stall."
		end })
end

function BathroomGags:describe(): string
	local b = self.built or {}
	local n = 0
	for _ in pairs(b) do n += 1 end
	return ("BathroomGags: %d fittings built (door %s, dryer %s, terminal %s, soap %s, sign %s, stall %s)"):format(n,
		tostring(b.door ~= nil), tostring(b.dryer ~= nil), tostring(b.terminal ~= nil), tostring(b.soap ~= nil),
		tostring(b.kevin ~= nil), tostring(b.stall ~= nil))
end

return BathroomGags
