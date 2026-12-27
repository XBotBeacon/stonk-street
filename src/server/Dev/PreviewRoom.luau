--!strict
--[[
	PreviewRoom — every asset the server can clone, on one lit platform, labelled.

	The owner: "I also want a preview area where I can see all the assets."
	The assets live in ServerStorage, which nobody can see in a playtest, and
	the only other way to look at one is to wait for the scene that uses it.
	This module lays every one of them out on a grid far from the office, each
	on its own plinth with its name and its size in studs, so a prop that is
	too big, too small, the wrong colour or missing is obvious at a glance.

	── WHAT IS ON THE PLATFORM ────────────────────────────────────────
	  * every Model (or loose BasePart / Tool / Accessory) in
	    ServerStorage.PropLibrary, grouped BY NAME PREFIX ("UMB_Parasol" is in
	    group UMB). A Folder inside PropLibrary becomes its own group, named
	    after the folder. Groups are alphabetical, each starts with its own
	    gold sign, and several short groups share a row: a row fills up to
	    MAX_ROW_W studs and then wraps. (One row per prefix, the first layout,
	    ran to ~3,500 studs deep once batch 8 and the cast landed — past the
	    2,048-stud limit on a Part's size, so the floor was silently clamped
	    and the spawn point hung over nothing. The floor is laid in tiles now
	    too, so a room that does outgrow one Part still has a floor.)
	  * every Model in ServerStorage.SetPieces plus ServerStorage.COP_Officer,
	    in their own RIGS row after the props. Rigs are turned to face the
	    spawn point (their HumanoidRootPart's -Z, the front, pointing at you).
	  * if Server.Dev.NpcContactSheet exists (another lane may add it), a
	    CONTACT SHEET row. The contract assumed of it, tried in order:
	        .models() / .rigs() / .list() / .entries() / .templates()
	    returning an array whose items are Models, { model = Model }, or names
	    looked up in ServerStorage.SetPieces. Anything already in the RIGS row
	    is not shown twice. If none of those exist the row is simply absent.

	Each item stands on a navy plinth with a BillboardGui: the name in white,
	the placed size in gold ("W 4.0 · H 6.2 · D 3.1 studs", the world-axis
	extents of its visible parts as it stands), navy card, gold edge, TextSize
	>= 16, MaxDistance LABEL_MAX_DIST. Each row starts with a gold sign naming
	the row.

	── THE CLONES ARE INERT ───────────────────────────────────────────
	A clone in Workspace is not a picture: it is live, and other code in this
	place reacts to things appearing in Workspace. So before a clone is
	parented, `prepare` makes it inert:
	  * every BasePart Anchored, CanCollide/CanQuery/CanTouch off (so it never
	    blocks a raycast, a ProximityPrompt line of sight or a player);
	  * every Script / LocalScript destroyed (a prop's own behaviour must not
	    run up here), ClickDetectors and DragDetectors destroyed,
	    ProximityPrompts disabled, Seats disabled, SpawnLocations disabled
	    (a SpawnLocation in a prop would start spawning players at y 400);
	  * Sounds stopped and PlayOnRemove cleared (teardown would otherwise play
	    every one of them at once);
	  * EVERY CollectionService tag removed — Interactables tags its toys and
	    the Interact client builds prompts for anything that carries the tag;
	  * descendants RENAMED "PV_<name>" on props (not rigs): ChairService
	    listens to Workspace.DescendantAdded for "CHR_Chair", and TerminalUI /
	    WallDisplays scan Workspace for "CRT_Screen", "TKR_Face", "TV_Screen".
	    A preview clone must never be mistaken for the real furniture. Rigs
	    keep their part names because a Humanoid looks its parts up by name;
	    nothing scans Workspace for rig part names.
	  * rigs: Humanoid EvaluateStateMachine off, name/health display off, every
	    part anchored (so they stand exactly as authored), and
	    ActorCollision.actor(model) as every NPC in this project gets — the
	    Humanoid turns torso collision back on by itself (HANDOFF §2).

	── WHERE ──────────────────────────────────────────────────────────
	The platform's top surface is at the first CANDIDATES entry whose volume
	(the platform footprint, CLEARANCE studs tall) is empty — measured with
	GetPartBoundsInBox, excluding this folder and player characters — and
	clear of the office's bounding box (Workspace.BrokeStreet_Map) by
	OFFICE_MARGIN. (0, 400, 0) is the first: ~380 studs above the office roof.
	If every candidate is occupied the first one is used anyway and the folder
	carries a `SpotWarning` attribute saying so.

	The spawn point is in front of the first row, looking down the rows (-Z).
	Invisible walls stop anybody walking off the edge; the lights are
	PointLights on invisible parts, so it is lit whatever Lighting.ClockTime
	the office is using.

	── API ────────────────────────────────────────────────────────────
	    PreviewRoom.build()     -> Folder   (Workspace.BS_PreviewRoom, reused;
	                                         does not yield, so a rebuild never
	                                         leaves a frame with no floor)
	    PreviewRoom.teardown()  -> boolean  (true if there was one to remove)
	    PreviewRoom.get()       -> Folder?  (the built room, or nil)
	    PreviewRoom.spawn(f?)   -> (Vector3?, Vector3?)  floor point, look-at
	    PreviewRoom.sources()   -> { entry } what build() will try to place
	    PreviewRoom.describe()  -> string
	Folder attributes: Items, Rows, Skipped (names, comma-separated),
	SpawnPos, LookAt, Origin, Size, SpotWarning?.
	Every placed clone carries PreviewItem = true, PreviewName, PreviewCategory.

	Not game state: nothing here reads or writes the round, the bank or any
	service. The dev panel's PREVIEW actions therefore do not taint the run.
]]

local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ActorCollision = require(Shared:WaitForChild("ActorCollision")) :: any

local PreviewRoom = {}

PreviewRoom.FOLDER = "BS_PreviewRoom"

-- Server.Dev, captured at load: the test suite requires a CLONE of this
-- module and destroys the clone straight after, so `script.Parent` read
-- later would be nil and the contact-sheet row would silently vanish.
local DEV_FOLDER: Instance? = script.Parent

-- Where the platform's top surface may go, in order of preference.
local CANDIDATES = {
	Vector3.new(0, 400, 0),
	Vector3.new(0, 650, 0),
	Vector3.new(900, 400, 900),
	Vector3.new(-900, 400, -900),
}
local CLEARANCE = 60        -- studs of empty air the platform needs above it
local OFFICE_MARGIN = 40    -- and this far from the office's bounding box

-- layout (studs)
local MIN_CELL = 5          -- the smallest plinth footprint
local ITEM_GAP = 3          -- between plinths in a row
local ROW_GAP = 7           -- between rows (a walkway)
local MAX_ROW_W = 160       -- a row wraps past this
local MAX_TILE = 1000       -- floor, trim and walls are laid in tiles no longer than this
local SIGN_W = 6            -- the row sign's cell at the left of each row
local EDGE_PAD = 10         -- platform margin round the outermost row
local SPAWN_DEPTH = 16      -- spawn point this far in front of the first row
local PLINTH_H = 0.6
local PLINTH_PAD = 0.6      -- plinth margin round an item's footprint
local FLOOR_T = 1
local WALL_H = 14

-- light
local LIGHT_H = 26
local LIGHT_SPACING = 36
local LIGHT_RANGE = 60
local LIGHT_BRIGHTNESS = 1.4
local MAX_LIGHTS = 36

-- labels
local LABEL_MAX_DIST = 60
local LABEL_W, LABEL_H = 260, 60

-- palette: DESIGN_SYSTEM navy + gold + white (Theme is client-side, so the
-- values are repeated here; they are Theme.C.BG / PANEL / FIELD / GOLD_DEEP
-- and Config.COLORS.ACCENT)
local NAVY_BG = Color3.fromRGB(10, 18, 34)
local NAVY_PANEL = Color3.fromRGB(16, 28, 50)
local NAVY_FIELD = Color3.fromRGB(24, 40, 68)
local GOLD = Color3.fromRGB(245, 179, 1)
local GOLD_DEEP = Color3.fromRGB(168, 122, 4)
local WHITE = Color3.fromRGB(255, 255, 255)
-- A neutral mid grey floor, on purpose: the platform is for judging the
-- assets' own colours, and a tinted floor bounces its tint onto all of them.
local FLOOR_COLOUR = Color3.fromRGB(128, 128, 128)

local FACE_BOLD = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
local FACE_NUM = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Medium)

type Entry = {
	name: string,
	template: Instance,
	category: string,
	rig: boolean,
	source: string,
}

-- ─────────────────────────────────────────────────────────────────────
-- sources
-- ─────────────────────────────────────────────────────────────────────
local function sortedChildren(inst: Instance): { Instance }
	local list = inst:GetChildren()
	table.sort(list, function(a, b) return a.Name < b.Name end)
	return list
end

local function prefixOf(name: string): string
	local p = string.match(name, "^([%w]+)_")
	return if p then string.upper(p) else "MISC"
end

-- Things that are an asset in their own right (a Folder is a row instead).
local function isAsset(inst: Instance): boolean
	return inst:IsA("Model") or inst:IsA("BasePart") or inst:IsA("Tool") or inst:IsA("Accessory")
end

local function contactSheetTemplates(): { Instance }
	local out = {}
	local here: any = DEV_FOLDER
	local m = here and here:FindFirstChild("NpcContactSheet")
	if not (m and m:IsA("ModuleScript")) then
		return out
	end
	local ok, mod = pcall(function()
		return require(m :: any)
	end)
	if not ok or typeof(mod) ~= "table" then
		warn("[PreviewRoom] NpcContactSheet did not load: " .. tostring(mod))
		return out
	end
	local list: any = nil
	for _, fnName in ipairs({ "models", "rigs", "list", "entries", "templates" }) do
		local fn = (mod :: any)[fnName]
		if typeof(fn) == "function" then
			local okCall, res = pcall(fn)
			if okCall and typeof(res) == "table" then
				list = res
				break
			end
		end
	end
	if typeof(list) ~= "table" then
		return out
	end
	local lib = ServerStorage:FindFirstChild("SetPieces")
	for _, item in ipairs(list) do
		local inst: any = nil
		if typeof(item) == "Instance" then
			inst = item
		elseif typeof(item) == "table" and typeof(item.model) == "Instance" then
			inst = item.model
		elseif typeof(item) == "string" and lib then
			inst = lib:FindFirstChild(item)
		end
		if inst and isAsset(inst) then
			table.insert(out, inst)
		end
	end
	return out
end

--[[
	Everything build() will try to place, in placing order: prop rows
	alphabetically by category, then RIGS, then CONTACT SHEET.
]]
function PreviewRoom.sources(): { Entry }
	local props: { Entry } = {}
	local lib = ServerStorage:FindFirstChild("PropLibrary")
	if lib then
		local function walk(container: Instance, folderCategory: string?)
			for _, c in ipairs(sortedChildren(container)) do
				if isAsset(c) then
					table.insert(props, {
						name = c.Name,
						template = c,
						category = folderCategory or prefixOf(c.Name),
						rig = false,
						source = "PropLibrary",
					})
				elseif c:IsA("Folder") then
					walk(c, string.upper(c.Name))
				end
			end
		end
		walk(lib, nil)
	end
	table.sort(props, function(a, b)
		if a.category ~= b.category then return a.category < b.category end
		return a.name < b.name
	end)

	local out: { Entry } = props
	local seen: { [Instance]: boolean } = {}
	local rigs = ServerStorage:FindFirstChild("SetPieces")
	if rigs then
		for _, c in ipairs(sortedChildren(rigs)) do
			if c:IsA("Model") then
				seen[c] = true
				table.insert(out, { name = c.Name, template = c, category = "RIGS", rig = true, source = "SetPieces" })
			end
		end
	end
	local cop = ServerStorage:FindFirstChild("COP_Officer")
	if cop and cop:IsA("Model") then
		seen[cop] = true
		table.insert(out, { name = cop.Name, template = cop, category = "RIGS", rig = true, source = "ServerStorage" })
	end
	for _, m in ipairs(contactSheetTemplates()) do
		if not seen[m] then
			seen[m] = true
			table.insert(out, { name = m.Name, template = m, category = "CONTACT SHEET", rig = true, source = "NpcContactSheet" })
		end
	end
	return out
end

-- ─────────────────────────────────────────────────────────────────────
-- measuring
-- ─────────────────────────────────────────────────────────────────────
-- World-axis extents of an oriented box.
local function worldExtents(cf: CFrame, size: Vector3): Vector3
	local hx, hy, hz = size.X / 2, size.Y / 2, size.Z / 2
	local r, u, b = cf.XVector, cf.YVector, cf.ZVector
	local ex = math.abs(r.X) * hx + math.abs(u.X) * hy + math.abs(b.X) * hz
	local ey = math.abs(r.Y) * hx + math.abs(u.Y) * hy + math.abs(b.Y) * hz
	local ez = math.abs(r.Z) * hx + math.abs(u.Z) * hy + math.abs(b.Z) * hz
	return Vector3.new(ex * 2, ey * 2, ez * 2)
end

--[[
	(centre, extents) of the VISIBLE parts, world axes. Invisible parts (a
	HumanoidRootPart, a hitbox) would make every rig's plinth too big and
	every label float; they only count if nothing is visible at all.
]]
local function measure(root: Instance): (Vector3?, Vector3?)
	local parts: { BasePart } = {}
	if root:IsA("BasePart") then table.insert(parts, root) end
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") then table.insert(parts, d) end
	end
	if #parts == 0 then return nil, nil end
	local function span(onlyVisible: boolean): (Vector3?, Vector3?)
		local lo: Vector3? = nil
		local hi: Vector3? = nil
		for _, p in ipairs(parts) do
			if not onlyVisible or p.Transparency < 0.99 then
				local half = worldExtents(p.CFrame, p.Size) / 2
				local a, b = p.Position - half, p.Position + half
				lo = if lo then lo:Min(a) else a
				hi = if hi then hi:Max(b) else b
			end
		end
		return lo, hi
	end
	local lo, hi = span(true)
	if not lo then lo, hi = span(false) end
	if not lo or not hi then return nil, nil end
	return (lo + hi) / 2, hi - lo
end

-- (centre, world extents) of the office. BrokeStreet_Map is a FOLDER in the
-- place (measured 2026-09-30), which has no GetBoundingBox, so this used to
-- return nil and the "nothing inside the office" test always skipped; the
-- box is measured from the parts either way.
function PreviewRoom.officeBounds(): (Vector3?, Vector3?)
	local map = Workspace:FindFirstChild("BrokeStreet_Map")
	if not map then return nil, nil end
	if map:IsA("Model") then
		local ok, cf, size = pcall(function()
			return map:GetBoundingBox()
		end)
		if ok then return (cf :: CFrame).Position, worldExtents(cf :: CFrame, size :: Vector3) end
	end
	return measure(map)
end

local function boxesOverlap(c1: Vector3, e1: Vector3, c2: Vector3, e2: Vector3): boolean
	local d = c1 - c2
	return math.abs(d.X) * 2 < e1.X + e2.X
		and math.abs(d.Y) * 2 < e1.Y + e2.Y
		and math.abs(d.Z) * 2 < e1.Z + e2.Z
end
PreviewRoom.boxesOverlap = boxesOverlap
PreviewRoom.worldExtents = worldExtents

-- ─────────────────────────────────────────────────────────────────────
-- making a clone inert (see the header for why each line exists)
-- ─────────────────────────────────────────────────────────────────────
local function prepare(root: Instance, isRig: boolean)
	local all = root:GetDescendants()
	table.insert(all, root)
	local keepNames = isRig or root:FindFirstChildWhichIsA("Humanoid", true) ~= nil
	for _, d in ipairs(all) do
		for _, tag in ipairs(CollectionService:GetTags(d)) do
			CollectionService:RemoveTag(d, tag)
		end
		if d:IsA("BaseScript") or d:IsA("ClickDetector") or d:IsA("DragDetector") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			if d:IsA("Seat") or d:IsA("VehicleSeat") then
				local seat: any = d
				seat.Disabled = true
			elseif d:IsA("SpawnLocation") then
				d.Enabled = false
			end
		elseif d:IsA("ProximityPrompt") then
			d.Enabled = false
		elseif d:IsA("Sound") then
			d.Playing = false
			d.PlayOnRemove = false
		elseif d:IsA("Humanoid") then
			pcall(function()
				d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
				d.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
				d.BreakJointsOnDeath = false
				d.EvaluateStateMachine = false
			end)
		end
		if not keepNames and d ~= root and (d:IsA("BasePart") or d:IsA("Model")) then
			d.Name = "PV_" .. d.Name
		end
	end
end

-- Turn a rig so its root's front (-Z) points at +Z, the spawn side.
local function faceSpawn(model: Model)
	local root: any = model:FindFirstChild("HumanoidRootPart", true) or model.PrimaryPart
	if not (root and root:IsA("BasePart")) then return end
	local rootCF = root.CFrame
	local rel = rootCF:ToObjectSpace(model:GetPivot())
	local p = rootCF.Position
	model:PivotTo(CFrame.lookAt(p, p + Vector3.new(0, 0, 1)) * rel)
end

local function rigTypeOf(model: Instance): string?
	local hum = model:FindFirstChildWhichIsA("Humanoid", true)
	if not hum then return nil end
	return (hum :: Humanoid).RigType.Name
end

-- Clone a template into an inert Model wrapper. (model?, why?)
local function cloneOf(entry: Entry): (Model?, string?)
	local t = entry.template
	local was = t.Archivable
	t.Archivable = true
	local ok, c = pcall(function()
		return t:Clone()
	end)
	t.Archivable = was
	if not ok or not c then
		return nil, "could not clone (" .. tostring(c) .. ")"
	end
	local model: Model
	if (c :: Instance):IsA("Model") then
		model = c :: any
	else
		model = Instance.new("Model")
		local inner: Instance = c :: any
		inner.Parent = model
	end
	model.Name = "PV_" .. entry.name
	prepare(model, entry.rig)
	if entry.rig then
		-- only a body is turned: a set (BROADCAST_Set) keeps its authored
		-- orientation, since its PrimaryPart need not be upright
		if model:FindFirstChildWhichIsA("Humanoid", true) then
			faceSpawn(model)
		end
		pcall(function()
			ActorCollision.actor(model)
		end)
	end
	model:SetAttribute("PreviewItem", true)
	model:SetAttribute("PreviewName", entry.name)
	model:SetAttribute("PreviewCategory", entry.category)
	model:SetAttribute("PreviewSource", entry.source)
	return model, nil
end

-- ─────────────────────────────────────────────────────────────────────
-- pieces
-- ─────────────────────────────────────────────────────────────────────
local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, colour: Color3, solid: boolean): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = colour
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = solid
	p.CanQuery = solid
	p.CanTouch = false
	p.CastShadow = solid
	p.Parent = parent
	return p
end

-- The same box as part(), laid as a grid of tiles no bigger than MAX_TILE on
-- X and Z, so nothing is clamped by the engine's 2,048-stud part limit.
local function tiled(parent: Instance, name: string, size: Vector3, cf: CFrame, colour: Color3, solid: boolean): { Part }
	local nx = math.max(1, math.ceil(size.X / MAX_TILE))
	local nz = math.max(1, math.ceil(size.Z / MAX_TILE))
	local tw, td = size.X / nx, size.Z / nz
	local out = {}
	for ix = 1, nx do
		for iz = 1, nz do
			local off = Vector3.new(-size.X / 2 + tw * (ix - 0.5), 0, -size.Z / 2 + td * (iz - 0.5))
			table.insert(out, part(parent, name, Vector3.new(tw, size.Y, td), cf * CFrame.new(off), colour, solid))
		end
	end
	return out
end

local function text(parent: Instance, name: string, face: Font, size: number, colour: Color3, str: string, y: number, h: number): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.BorderSizePixel = 0
	t.FontFace = face
	-- wrapped set before size, never TextScaled (HANDOFF §2)
	t.TextWrapped = false
	t.TextScaled = false
	t.TextSize = size
	t.TextColor3 = colour
	t.TextXAlignment = Enum.TextXAlignment.Center
	t.TextYAlignment = Enum.TextYAlignment.Center
	t.TextTruncate = Enum.TextTruncate.AtEnd
	t.Position = UDim2.fromOffset(10, y)
	t.Size = UDim2.new(1, -20, 0, h)
	t.Text = str
	t.Parent = parent
	return t
end

-- A navy card with a gold edge, floating `height` studs above `adornee`.
local function card(adornee: BasePart, height: number, top: string, topColour: Color3, bottom: string, bottomColour: Color3): BillboardGui
	local bb = Instance.new("BillboardGui")
	bb.Name = "PV_Label"
	bb.Adornee = adornee
	bb.Size = UDim2.fromOffset(LABEL_W, LABEL_H)
	bb.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	bb.MaxDistance = LABEL_MAX_DIST
	bb.LightInfluence = 0
	bb.AlwaysOnTop = false
	bb.ResetOnSpawn = false
	bb.Parent = adornee

	local f = Instance.new("Frame")
	f.Name = "Card"
	f.BorderSizePixel = 0
	f.BackgroundColor3 = NAVY_PANEL
	f.BackgroundTransparency = 0.06
	f.Size = UDim2.fromScale(1, 1)
	f.Parent = bb
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = f
	local stroke = Instance.new("UIStroke")
	stroke.Color = GOLD_DEEP
	stroke.Thickness = 1.5
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = f

	text(f, "Name", FACE_BOLD, 20, topColour, top, 4, 28)
	text(f, "Size", FACE_NUM, 16, bottomColour, bottom, 33, 22)
	return bb
end

local function sizeLine(ext: Vector3, rigType: string?): string
	local s = ("W %.1f · H %.1f · D %.1f studs"):format(ext.X, ext.Y, ext.Z)
	return if rigType then (rigType .. " · " .. s) else s
end

-- ─────────────────────────────────────────────────────────────────────
-- build / teardown
-- ─────────────────────────────────────────────────────────────────────
type Item = { entry: Entry, model: Model, centre: Vector3, ext: Vector3, cellW: number, cellD: number, x: number }
type Group = { label: string, items: { Item }, x: number }
type Row = { groups: { Group }, items: { Item }, width: number, depth: number, z: number }

local function chooseSpot(folder: Instance, size: Vector3): (Vector3, string?)
	local officeC, officeE = PreviewRoom.officeBounds()
	local exclude: { Instance } = { folder }
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr.Character then table.insert(exclude, plr.Character) end
	end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude
	local reasons = {}
	for _, c in ipairs(CANDIDATES) do
		local boxC = c + Vector3.new(0, CLEARANCE / 2 - FLOOR_T, 0)
		local boxE = Vector3.new(size.X + 4, CLEARANCE + FLOOR_T * 2, size.Z + 4)
		local nearOffice = officeC ~= nil and officeE ~= nil
			and boxesOverlap(boxC, boxE, officeC, officeE + Vector3.one * (OFFICE_MARGIN * 2))
		if nearOffice then
			table.insert(reasons, ("%s too close to the office"):format(tostring(c)))
		else
			local ok, hits = pcall(function()
				return Workspace:GetPartBoundsInBox(CFrame.new(boxC), boxE, params)
			end)
			if ok and typeof(hits) == "table" and #hits == 0 then
				return c, nil
			end
			table.insert(reasons, ("%s occupied (%s)"):format(tostring(c),
				if ok and typeof(hits) == "table" and hits[1] then hits[1]:GetFullName() else "query failed"))
		end
	end
	return CANDIDATES[1], "every candidate spot was occupied; used the first anyway: " .. table.concat(reasons, "; ")
end

function PreviewRoom.build(): Folder
	local existing = Workspace:FindFirstChild(PreviewRoom.FOLDER)
	if existing and not existing:IsA("Folder") then
		existing:Destroy()
		existing = nil
	end
	local folder: Folder
	if existing then
		folder = existing :: Folder
		folder:ClearAllChildren()
		for name in pairs(folder:GetAttributes()) do
			folder:SetAttribute(name, nil)
		end
	else
		folder = Instance.new("Folder")
		folder.Name = PreviewRoom.FOLDER
	end

	-- 1. clone and measure everything (unparented: nothing replicates yet)
	local skipped = {}
	local byCategory: { [string]: { Item } } = {}
	local categoryOrder: { string } = {}
	for _, entry in ipairs(PreviewRoom.sources()) do
		local model, why = cloneOf(entry)
		local centre, ext
		if model then
			centre, ext = measure(model)
			if not centre then why = "no parts" end
		end
		if model and centre and ext then
			local item: Item = {
				entry = entry, model = model, centre = centre, ext = ext,
				cellW = math.max(ext.X + PLINTH_PAD * 2, MIN_CELL),
				cellD = math.max(ext.Z + PLINTH_PAD * 2, MIN_CELL),
				x = 0,
			}
			if not byCategory[entry.category] then
				byCategory[entry.category] = {}
				table.insert(categoryOrder, entry.category)
			end
			table.insert(byCategory[entry.category], item)
		else
			if model then model:Destroy() end
			table.insert(skipped, ("%s (%s)"):format(entry.name, tostring(why)))
		end
	end

	-- 2. rows. Each category is a group that starts with its sign; groups
	-- share a row until it is MAX_ROW_W wide, and a category too long for
	-- what is left of a row carries on in the next one as "CAT (2)".
	-- x is local to the row's left edge.
	local rows: { Row } = {}
	local row: Row? = nil
	local function newRow(): Row
		local r: Row = { groups = {}, items = {}, width = 0, depth = MIN_CELL, z = 0 }
		table.insert(rows, r)
		return r
	end
	for _, cat in ipairs(categoryOrder) do
		local group: Group? = nil
		local part_ = 0
		for _, item in ipairs(byCategory[cat]) do
			local r = row or newRow()
			local need = item.cellW + ITEM_GAP + (if group then 0 else SIGN_W + ITEM_GAP * 2)
			if #r.items > 0 and r.width + need > MAX_ROW_W then
				r = newRow()
				group = nil
			end
			if not group then
				part_ += 1
				local g: Group = {
					label = if part_ > 1 then ("%s (%d)"):format(cat, part_) else cat,
					items = {},
					x = r.width + (if #r.groups > 0 then ITEM_GAP * 2 else 0),
				}
				table.insert(r.groups, g)
				r.width = g.x + SIGN_W
				group = g
			end
			local g = group :: Group
			item.x = r.width + ITEM_GAP + item.cellW / 2
			r.width += ITEM_GAP + item.cellW
			r.depth = math.max(r.depth, item.cellD)
			table.insert(r.items, item)
			table.insert(g.items, item)
			row = r
		end
	end

	-- 3. row depths down -Z from the first row at z = 0
	local z = 0
	local minX, maxX = -12, 12
	for i, r in ipairs(rows) do
		if i == 1 then
			z = 0
		else
			local prev = rows[i - 1]
			z = prev.z - (prev.depth / 2 + ROW_GAP + r.depth / 2)
		end
		r.z = z
		minX = math.min(minX, -r.width / 2)
		maxX = math.max(maxX, r.width / 2)
	end
	local firstDepth = if rows[1] then rows[1].depth else MIN_CELL
	local lastRow = rows[#rows]
	local spawnZ = firstDepth / 2 + SPAWN_DEPTH
	local minZ = if lastRow then lastRow.z - lastRow.depth / 2 else -MIN_CELL
	local maxZ = spawnZ + 6
	minX -= EDGE_PAD
	maxX += EDGE_PAD
	minZ -= EDGE_PAD
	maxZ += EDGE_PAD / 2
	local size = Vector3.new(maxX - minX, FLOOR_T, maxZ - minZ)
	local localCentre = Vector3.new((minX + maxX) / 2, 0, (minZ + maxZ) / 2)

	-- 4. where
	local origin, warning = chooseSpot(folder, size)
	if warning then
		warn("[PreviewRoom] " .. warning)
		folder:SetAttribute("SpotWarning", warning)
	end
	local function world(lx: number, lz: number, y: number?): Vector3
		return Vector3.new(origin.X + lx - localCentre.X, origin.Y + (y or 0), origin.Z + lz - localCentre.Z)
	end

	-- 5. the stage
	local stage = Instance.new("Folder")
	stage.Name = "Stage"
	stage.Parent = folder
	tiled(stage, "PV_Floor", size, CFrame.new(origin - Vector3.new(0, FLOOR_T / 2, 0)), FLOOR_COLOUR, true)
	-- a navy band and a gold line round the edge, so the edge reads as an edge
	local hx, hz = size.X / 2, size.Z / 2
	for _, spec in ipairs({
		{ Vector3.new(size.X, 0.12, 1.2), Vector3.new(0, 0, hz - 0.6) },
		{ Vector3.new(size.X, 0.12, 1.2), Vector3.new(0, 0, -hz + 0.6) },
		{ Vector3.new(1.2, 0.12, size.Z), Vector3.new(hx - 0.6, 0, 0) },
		{ Vector3.new(1.2, 0.12, size.Z), Vector3.new(-hx + 0.6, 0, 0) },
	}) do
		for _, band in ipairs(tiled(stage, "PV_Trim", spec[1], CFrame.new(origin + spec[2] + Vector3.new(0, 0.06, 0)), NAVY_FIELD, false)) do
			band.CastShadow = false
		end
	end
	for _, spec in ipairs({
		{ Vector3.new(size.X - 2.4, 0.14, 0.25), Vector3.new(0, 0, hz - 1.35) },
		{ Vector3.new(size.X - 2.4, 0.14, 0.25), Vector3.new(0, 0, -hz + 1.35) },
		{ Vector3.new(0.25, 0.14, size.Z - 2.4), Vector3.new(hx - 1.35, 0, 0) },
		{ Vector3.new(0.25, 0.14, size.Z - 2.4), Vector3.new(-hx + 1.35, 0, 0) },
	}) do
		for _, line in ipairs(tiled(stage, "PV_Trim", spec[1], CFrame.new(origin + spec[2] + Vector3.new(0, 0.07, 0)), GOLD_DEEP, false)) do
			line.CastShadow = false
		end
	end
	-- invisible walls: a dev who walks off the edge falls 400 studs onto the office roof
	for _, spec in ipairs({
		{ Vector3.new(size.X + 2, WALL_H, 1), Vector3.new(0, WALL_H / 2, hz + 0.5) },
		{ Vector3.new(size.X + 2, WALL_H, 1), Vector3.new(0, WALL_H / 2, -hz - 0.5) },
		{ Vector3.new(1, WALL_H, size.Z + 2), Vector3.new(hx + 0.5, WALL_H / 2, 0) },
		{ Vector3.new(1, WALL_H, size.Z + 2), Vector3.new(-hx - 0.5, WALL_H / 2, 0) },
	}) do
		for _, wall in ipairs(tiled(stage, "PV_Wall", spec[1], CFrame.new(origin + spec[2]), NAVY_BG, true)) do
			wall.Transparency = 1
			wall.CanQuery = false
			wall.CastShadow = false
		end
	end
	-- lights on a grid over the whole platform
	local nx = math.max(1, math.ceil(size.X / LIGHT_SPACING))
	local nz = math.max(1, math.ceil(size.Z / LIGHT_SPACING))
	while nx * nz > MAX_LIGHTS do
		if nx >= nz then nx -= 1 else nz -= 1 end
	end
	for ix = 1, nx do
		for iz = 1, nz do
			local lx = -hx + size.X * (ix - 0.5) / nx
			local lz = -hz + size.Z * (iz - 0.5) / nz
			local lp = part(stage, "PV_Light", Vector3.new(1, 1, 1), CFrame.new(origin + Vector3.new(lx, LIGHT_H, lz)), WHITE, false)
			lp.Transparency = 1
			lp.CastShadow = false
			local light = Instance.new("PointLight")
			light.Range = LIGHT_RANGE
			light.Brightness = LIGHT_BRIGHTNESS
			light.Shadows = false
			light.Color = WHITE
			light.Parent = lp
		end
	end

	-- 6. rows: a sign, then plinths with their clones and labels
	local itemsFolder = Instance.new("Folder")
	itemsFolder.Name = "Items"
	itemsFolder.Parent = folder
	local plinths = Instance.new("Folder")
	plinths.Name = "Plinths"
	plinths.Parent = folder
	local placed = 0
	for _, r in ipairs(rows) do
		local left = -r.width / 2
		for _, g in ipairs(r.groups) do
			local signPos = world(left + g.x + SIGN_W / 2, r.z, PLINTH_H / 2)
			local sign = part(plinths, "PV_RowSign", Vector3.new(SIGN_W - 1.5, PLINTH_H, 2.4), CFrame.new(signPos), GOLD_DEEP, true)
			card(sign, 3.2, g.label, GOLD, ("%d item(s)"):format(#g.items), WHITE)
		end

		for _, item in ipairs(r.items) do
			local cx = left + item.x
			local topY = PLINTH_H
			local plinthSize = Vector3.new(math.max(item.ext.X + PLINTH_PAD * 2, 3), PLINTH_H,
				math.max(item.ext.Z + PLINTH_PAD * 2, 3))
			local plinth = part(plinths, "PV_Plinth", plinthSize, CFrame.new(world(cx, r.z, PLINTH_H / 2)), NAVY_FIELD, true)
			plinth:SetAttribute("PreviewName", item.entry.name)

			-- stand the clone on the plinth, centred on it
			local target = world(cx, r.z, topY + 0.02)
			local bottom = item.centre - Vector3.new(0, item.ext.Y / 2, 0)
			local delta = target - bottom
			item.model:PivotTo(item.model:GetPivot() + delta)
			item.model.Parent = itemsFolder
			placed += 1

			card(plinth, PLINTH_H / 2 + item.ext.Y + 2.2, item.entry.name, WHITE,
				sizeLine(item.ext, if item.entry.rig then rigTypeOf(item.model) else nil), GOLD)
		end
	end

	-- 7. the spawn and what the room knows about itself
	local spawnPos = world(0, spawnZ, 0)
	local lookAt = world(0, if rows[1] then rows[1].z else 0, 0)
	folder:SetAttribute("SpawnPos", spawnPos)
	folder:SetAttribute("LookAt", lookAt)
	folder:SetAttribute("Origin", origin)
	folder:SetAttribute("Size", size)
	folder:SetAttribute("Items", placed)
	folder:SetAttribute("Rows", #rows)
	folder:SetAttribute("Categories", #categoryOrder)
	folder:SetAttribute("Skipped", table.concat(skipped, ", "))
	if #skipped > 0 then
		warn("[PreviewRoom] not placed: " .. table.concat(skipped, ", "))
	end

	folder.Parent = Workspace
	print(("[PreviewRoom] built — %d item(s) in %d row(s), platform %dx%d at %s%s"):format(
		placed, #rows, math.floor(size.X), math.floor(size.Z), tostring(origin),
		if #skipped > 0 then (", " .. #skipped .. " skipped") else ""))
	return folder
end

function PreviewRoom.get(): Folder?
	local f = Workspace:FindFirstChild(PreviewRoom.FOLDER)
	if f and f:IsA("Folder") and f:FindFirstChild("Stage") then
		return f
	end
	return nil
end

function PreviewRoom.spawn(folder: Folder?): (Vector3?, Vector3?)
	local f = folder or PreviewRoom.get()
	if not f then return nil, nil end
	local p, l = f:GetAttribute("SpawnPos"), f:GetAttribute("LookAt")
	if typeof(p) ~= "Vector3" or typeof(l) ~= "Vector3" then return nil, nil end
	return p, l
end

function PreviewRoom.teardown(): boolean
	local f = Workspace:FindFirstChild(PreviewRoom.FOLDER)
	if not f then return false end
	f:Destroy()
	return true
end

function PreviewRoom.describe(): string
	local f = PreviewRoom.get()
	if not f then return "Preview room: not built." end
	local skipped = tostring(f:GetAttribute("Skipped") or "")
	return ("Preview room: %s item(s) in %s row(s) at %s%s%s"):format(
		tostring(f:GetAttribute("Items")), tostring(f:GetAttribute("Rows")), tostring(f:GetAttribute("Origin")),
		if skipped ~= "" then (" · not placed: " .. skipped) else "",
		if f:GetAttribute("SpotWarning") then (" · " .. tostring(f:GetAttribute("SpotWarning"))) else "")
end

return PreviewRoom
