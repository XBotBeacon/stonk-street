--!nonstrict
--[[
	CornerDesk — THE FLOOR BOSS's corner desk, built from code (lane L3a, 2026-10-04).

	Built FROM CODE so it cannot be lost: Services/Passes calls
	CornerDesk.build() at boot whenever Furnishings has no FBD_CornerDesk
	(an Edit-mode build that was never saved is exactly how the first one
	disappeared). tools/build_corner_desk.luau runs the same function in
	Edit if the owner wants it saved into the place file as well.

	WHERE: the window-side corner on the hoop's side of the floor (+X, -Z).
	Measured free before placing (GetPartBoundsInBox, 4-stud grid):
	x 28..48, z -44..-16 is empty; the hoop is at x 51..57, z -37.4..-34.6,
	5.6 up; the streak board is on the east wall above 7.7; the window sill
	is the face at z -48. The desk top is centred at (44, 3.07, -40.5) — the
	same top height and size (10 x 0.26 x 5.33) as every TraderStation's
	DSK_Top, so Wardrobe's desk/shelf/floor spots land on it unchanged.
	The chair is on the window side and faces +Z, into the room, like every
	other station: the boss sits behind the traders and looks at the floor.

	NAMES: everything is FBD_*. Nothing here is DSK_Desk, DSK_Top, CHR_Chair
	or CHR_VehicleSeat, so the desk flip, the sneeze, the interns' chairs,
	VERITY's landing spots, the station counts in the World test and every
	other system that scans those names leave this desk alone. The seat is a
	plain Seat (FBD_Seat), not a swivel chair: the corner desk does not roll.

	BLENDER (2026-10-05, batch 16): the desk, the chair, the monitor and the
	lamp are Blender meshes (FBD_MeshDesk / FBD_MeshChair / FBD_MeshMonitor /
	FBD_MeshLamp in ServerStorage.PropLibrary). CornerDesk.dress() clones them
	into the desk's own frame (found from FBD_Top) and hides the Parts they
	cover. The Parts stay as the invisible hosts — the collisions, the Seat,
	the lamp's PointLight, FBD_Top for Wardrobe's spots — and carry
	BSNoGild, so the Floor Boss's gold goes on the meshes (Passes.gild keeps
	each part's own colour / material / reflectance in attributes, so
	ungilding restores the meshes exactly). The engraved plaque and the
	RESERVED wedge and the screen stay visible Parts. No PropLibrary (a test
	place, an unimported place): dress() does nothing and the Parts show.

	PLACEHOLDERS (2026-10-14): the keyboard and the phone are the office's
	own Blender props too (KBD_Keyboard, PHN_DeskPhone), scaled whole so
	their body is as wide as the block it covers and stood on the desk top
	(KIT below). Renamed FBD_MeshKeyboard / FBD_MeshPhone: a model named
	PHN_DeskPhone anywhere in the map becomes an Interactables phone.
]]

local CornerDesk = {}

local PropMesh: any = (function()
	local ok, mod = pcall(function()
		return require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("PropMesh", 5) :: ModuleScript)
	end)
	return if ok then mod else nil
end)()

--[[
	Each mesh: the template, its reference part and where that part's centre
	sits in the desk frame, the group it goes in, the Parts it covers, and
	the material per mesh-part name (first match wins; else SmoothPlastic).
]]
local MESHES = {
	{ name = "FBD_MeshDesk", ref = "FBD_DK_Top", at = Vector3.new(0, 3.07, 0), group = "FBD_Desk",
		hide = { FBD_Top = true, FBD_TopTrim = true, FBD_Pedestal = true, FBD_Handle = true, FBD_Modesty = true } },
	{ name = "FBD_MeshChair", ref = "FBD_CH_Seat", at = Vector3.new(0, 1.75, -4.6), group = "FBD_Chair",
		hide = { FBD_Seat = true, FBD_Back = true, FBD_BackTrim = true, FBD_Arm = true, FBD_ArmPost = true,
			FBD_Post = true, FBD_Foot = true } },
	{ name = "FBD_MeshMonitor", ref = "FBD_MN_Bezel", at = Vector3.new(3.9, 4.6, 1.9), group = "FBD_Monitor",
		hide = { FBD_MonBase = true, FBD_MonNeck = true, FBD_MonBezel = true } },
	{ name = "FBD_MeshLamp", ref = "FBD_LP_Base", at = Vector3.new(-3.4, 3.24, 0.4), group = "FBD_Kit",
		hide = { FBD_LampBase = true, FBD_LampPost = true, FBD_LampShade = true } },
}
local MATERIAL = {
	{ "_Pad", Enum.Material.Leather }, { "FBD_CH_Seat", Enum.Material.Leather }, { "FBD_CH_Back", Enum.Material.Leather },
	{ "FBD_CH_Wings", Enum.Material.Leather }, { "FBD_CH_Arms", Enum.Material.Leather },
	{ "_Edge", Enum.Material.Metal }, { "_Pulls", Enum.Material.Metal }, { "_Tooling", Enum.Material.Metal },
	{ "FBD_CH_Trim", Enum.Material.Metal }, { "FBD_CH_Base", Enum.Material.Metal }, { "FBD_MN_Line", Enum.Material.Metal },
	{ "FBD_LP_Base", Enum.Material.Metal }, { "FBD_LP_Stem", Enum.Material.Metal }, { "FBD_LP_Trim", Enum.Material.Metal },
	{ "FBD_LP_Bulb", Enum.Material.Neon },
	{ "FBD_DK_", Enum.Material.Wood },
}

--[[
	PLACEHOLDERS (2026-10-14): the office props on the kit. Each: the
	template, the name its copy goes by, its body part (scaled, uniformly, to
	`width` across), and the bottom centre of the block it covers in the desk
	frame (the body's X/Z there, the whole prop's bottom on the desk top).
	Both face -Z, the chair side, as the templates do.
]]
local KIT = {
	{ name = "KBD_Keyboard", as = "FBD_MeshKeyboard", body = "KBD_Case", width = 2.6, at = Vector3.new(0, 3.2, -1.4),
		group = "FBD_Kit", hide = { FBD_Keyboard = true } },
	{ name = "PHN_DeskPhone", as = "FBD_MeshPhone", body = "PHN_Body", width = 0.9, at = Vector3.new(-2.8, 3.2, -1.1),
		group = "FBD_Kit", hide = { FBD_PhoneBody = true, FBD_PhoneHandset = true } },
}

-- the bounds of one part in the frame `pv`: (centre, size)
local function partBounds(p: BasePart, pv: CFrame): (Vector3, Vector3)
	local rel = pv:ToObjectSpace(p.CFrame)
	local h = p.Size / 2
	local r, u, l = rel.RightVector, rel.UpVector, rel.LookVector
	local ext = Vector3.new(
		math.abs(r.X) * h.X + math.abs(u.X) * h.Y + math.abs(l.X) * h.Z,
		math.abs(r.Y) * h.X + math.abs(u.Y) * h.Y + math.abs(l.Y) * h.Z,
		math.abs(r.Z) * h.X + math.abs(u.Z) * h.Y + math.abs(l.Z) * h.Z)
	return rel.Position, ext * 2
end

-- a KIT prop, scaled and pivoted on the bottom centre under its body; nil
-- when the PropLibrary does not have it
local function kitMesh(spec: any): Model?
	local m = PropMesh.clone(spec.name)
	if not m then return nil end
	local body = PropMesh.part(m, spec.body)
	if not body then
		warn("[CornerDesk] " .. spec.name .. " has no " .. spec.body)
		m:Destroy()
		return nil
	end
	local _, bs = partBounds(body, m:GetPivot())
	PropMesh.scale(m, spec.width / math.max(bs.X, 1e-4))
	local bc = partBounds(body, m:GetPivot())
	local c, size = PropMesh.localBounds(m)
	m.WorldPivot = m:GetPivot() * CFrame.new(bc.X, c.Y - size.Y / 2, bc.Z)
	m.Name = spec.as
	return m
end

--[[
	Put the Blender meshes on a desk (a fresh build or one saved in the
	place). Safe to call twice. Returns how many meshes went on.
]]
function CornerDesk.dress(model: Model): number
	-- PLACEHOLDERS (2026-10-14): each mesh on its own (the kit props do
	-- not need the desk's), so the guard is PropMesh itself
	if not (PropMesh and PropMesh.has) then return 0 end
	local top = model:FindFirstChild("FBD_Top", true)
	if not (top and top:IsA("BasePart")) then return 0 end
	-- the desk frame: floor level under the top's centre, the top's axes
	local frame = top.CFrame * CFrame.new(0, -3.07, 0)
	local n = 0
	local specs = table.clone(MESHES)
	for _, spec in ipairs(KIT) do table.insert(specs, spec) end
	for _, spec in ipairs(specs) do
		local group = model:FindFirstChild(spec.group) or model
		if not group:FindFirstChild(spec.as or spec.name) then
			local m = if spec.as then kitMesh(spec) else PropMesh.clone(spec.name, spec.ref, spec.at)
			if m then
				m:PivotTo(if spec.as then frame * CFrame.new(spec.at) else frame)
				for _, p in ipairs(PropMesh.parts(m)) do
					local mat = Enum.Material.SmoothPlastic
					for _, rule in ipairs(MATERIAL) do
						if string.find(p.Name, rule[1], 1, true) then mat = rule[2] break end
					end
					if p.Material ~= Enum.Material.Glass and p.Material ~= Enum.Material.Neon then p.Material = mat end
					if mat == Enum.Material.Metal then p.Reflectance = 0.15 end
					p.CastShadow = true
				end
				-- the lamp's bulb is a light, not furniture: it stays lit for the boss too
				local bulb = m:FindFirstChild("FBD_LP_Bulb", true)
				if bulb then bulb:SetAttribute("BSNoGild", true) end
				m.Parent = group
				for _, d in ipairs(group:GetDescendants()) do
					if d:IsA("BasePart") and spec.hide[d.Name] and not d:IsDescendantOf(m) then
						d.Transparency = 1
						d:SetAttribute("BSNoGild", true)
						d:SetAttribute("BSMeshHost", spec.name)
					end
				end
				n += 1
			end
		end
	end
	if n > 0 then model:SetAttribute("BSMeshes", n) end
	return n
end

-- the desk's frame: floor level under the centre of the top
CornerDesk.ORIGIN = CFrame.new(44, 0, -40.5)
CornerDesk.NAME = "FBD_CornerDesk"

--[[
	Build it under `furn` (default: the map's Furnishings), replacing any
	previous one. Returns (model, one-line measured report).
]]
function CornerDesk.build(furnArg: Instance?): (Model, string)
local map = workspace:FindFirstChild("BrokeStreet_Map")
local furn = furnArg or (map and map:FindFirstChild("Furnishings"))
assert(furn, "no BrokeStreet_Map.Furnishings")

local old = furn:FindFirstChild(CornerDesk.NAME)
if old then old:Destroy() end

local D = CornerDesk.ORIGIN

local WOOD = Color3.fromRGB(74, 46, 30)
local WOOD_DARK = Color3.fromRGB(56, 34, 22)
local BRASS = Color3.fromRGB(181, 141, 69)
local LEATHER = Color3.fromRGB(28, 34, 58)
local BLACK = Color3.fromRGB(22, 24, 30)
local RUG = Color3.fromRGB(24, 32, 56)

local model = Instance.new("Model")
model.Name = "FBD_CornerDesk"
model:SetAttribute("BSBuiltBy", "tools/build_corner_desk.luau (L3a 2026-10-04)")

local function group(name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = model
	return m
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, colour: Color3,
	mat: Enum.Material?, collide: boolean?, cls: string?): BasePart
	local p = Instance.new(cls or "Part") :: BasePart
	p.Name = name
	p.Size = size
	p.CFrame = D * cf
	p.Color = colour
	p.Material = mat or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = collide == true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function engraving(p: BasePart, face: Enum.NormalId, text: string)
	local g = Instance.new("SurfaceGui")
	g.Name = "FBD_Engraving"
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 64
	g.LightInfluence = 1
	g.Parent = p
	local t = Instance.new("TextLabel")
	t.Name = "Name"
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(0.92, 0.8)
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = UDim2.fromScale(0.5, 0.5)
	t.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
	t.TextColor3 = Color3.fromRGB(28, 22, 6)
	t.Text = text
	-- TextWrapped BEFORE TextScaled (the other order clears TextScaled)
	t.TextWrapped = false
	t.TextScaled = true
	t.Parent = g
end

-- ── the desk ──
local desk = group("FBD_Desk")
part(desk, "FBD_Top", Vector3.new(10, 0.26, 5.33), CFrame.new(0, 3.07, 0), WOOD, Enum.Material.Wood, true)
part(desk, "FBD_TopTrim", Vector3.new(10.1, 0.08, 5.43), CFrame.new(0, 2.9, 0), BRASS, Enum.Material.Metal)
for _, x in ipairs({ -3.5, 3.5 }) do
	part(desk, "FBD_Pedestal", Vector3.new(2.8, 2.86, 4.9), CFrame.new(x, 1.43, 0), WOOD_DARK, Enum.Material.Wood, true)
	for _, y in ipairs({ 0.7, 1.5, 2.3 }) do
		part(desk, "FBD_Handle", Vector3.new(0.8, 0.08, 0.08), CFrame.new(x, y, -2.49), BRASS, Enum.Material.Metal)
	end
end
part(desk, "FBD_Modesty", Vector3.new(4.2, 2.4, 0.2), CFrame.new(0, 1.65, 2.3), WOOD_DARK, Enum.Material.Wood, true)
-- the plaque on the front, facing the room (+Z is the part's Back face)
local plaque = part(desk, "FBD_Plaque", Vector3.new(4.4, 0.8, 0.08), CFrame.new(0, 2.05, 2.44), BRASS, Enum.Material.Metal)
plaque.Reflectance = 0.2
engraving(plaque, Enum.NormalId.Back, "RESERVED · FLOOR BOSS") -- OCT6 F5 (Config.PASSES.PLAQUE_REST; Passes rewrites it at rest)

-- the wedge on top, front edge, leaning back, readable from the floor
local wedge = group("FBD_Plate")
part(wedge, "FBD_PlateBase", Vector3.new(2.8, 0.14, 0.5), CFrame.new(0, 3.27, 2.3), WOOD_DARK, Enum.Material.Wood)
local plate = part(wedge, "FBD_PlateFace", Vector3.new(2.8, 0.5, 0.1),
	CFrame.new(0, 3.55, 2.32) * CFrame.Angles(math.rad(-18), 0, 0), BRASS, Enum.Material.Metal)
plate.Reflectance = 0.2
plate.Name = "FBD_Plate"
engraving(plate, Enum.NormalId.Back, "RESERVED")

-- ── the monitor (one, back right, turned to the chair) ──
local mon = group("FBD_Monitor")
local yaw = CFrame.Angles(0, math.rad(20), 0)
part(mon, "FBD_MonBase", Vector3.new(1.0, 0.08, 0.8), CFrame.new(3.9, 3.24, 1.75) * yaw, BLACK, Enum.Material.Metal)
part(mon, "FBD_MonNeck", Vector3.new(0.15, 0.9, 0.15), CFrame.new(3.9, 3.7, 1.9) * yaw, BLACK, Enum.Material.Metal)
part(mon, "FBD_MonBezel", Vector3.new(2.4, 1.5, 0.12), CFrame.new(3.9, 4.6, 1.9) * yaw, BLACK, Enum.Material.SmoothPlastic)
local screen = part(mon, "FBD_Screen", Vector3.new(2.2, 1.3, 0.02), CFrame.new(3.9, 4.6, 1.9) * yaw * CFrame.new(0, 0, -0.07),
	Color3.fromRGB(16, 24, 40), Enum.Material.Glass)
screen:SetAttribute("BSNoGild", true)

-- ── keyboard, phone, lamp ──
local kit = group("FBD_Kit")
part(kit, "FBD_Keyboard", Vector3.new(2.6, 0.1, 0.8), CFrame.new(0, 3.25, -1.4), BLACK)
part(kit, "FBD_PhoneBody", Vector3.new(0.9, 0.18, 0.7), CFrame.new(-2.8, 3.29, -1.1), BLACK)
part(kit, "FBD_PhoneHandset", Vector3.new(0.8, 0.15, 0.22), CFrame.new(-2.8, 3.45, -1.3), BLACK)
part(kit, "FBD_LampBase", Vector3.new(0.6, 0.08, 0.6), CFrame.new(-3.4, 3.24, 0.4), BRASS, Enum.Material.Metal)
part(kit, "FBD_LampPost", Vector3.new(0.08, 1.0, 0.08), CFrame.new(-3.4, 3.7, 0.4), BRASS, Enum.Material.Metal)
local shade = part(kit, "FBD_LampShade", Vector3.new(1.2, 0.3, 0.45), CFrame.new(-3.4, 4.25, 0.25), LEATHER)
local bulb = Instance.new("PointLight")
bulb.Color = Color3.fromRGB(255, 214, 160)
bulb.Brightness = 0.8
bulb.Range = 7
bulb.Parent = shade

-- ── the chair (window side, faces +Z into the room) ──
local chair = group("FBD_Chair")
-- a Seat sits you facing its LookVector (-Z of the part); turned round so
-- the boss faces the desk and the floor
local seat = part(chair, "FBD_Seat", Vector3.new(2.4, 0.5, 2.3), CFrame.new(0, 1.75, -4.6) * CFrame.Angles(0, math.pi, 0),
	LEATHER, Enum.Material.SmoothPlastic, true, "Seat")
part(chair, "FBD_Back", Vector3.new(2.5, 3.4, 0.45), CFrame.new(0, 3.6, -5.85), LEATHER, Enum.Material.SmoothPlastic, true)
part(chair, "FBD_BackTrim", Vector3.new(2.6, 0.12, 0.5), CFrame.new(0, 5.35, -5.85), BRASS, Enum.Material.Metal)
for _, x in ipairs({ -1.35, 1.35 }) do
	part(chair, "FBD_Arm", Vector3.new(0.3, 0.2, 2.0), CFrame.new(x, 2.6, -4.6), LEATHER)
	part(chair, "FBD_ArmPost", Vector3.new(0.2, 0.8, 0.2), CFrame.new(x, 2.15, -4.1), BRASS, Enum.Material.Metal)
end
part(chair, "FBD_Post", Vector3.new(0.35, 1.2, 0.35), CFrame.new(0, 0.95, -4.6), BRASS, Enum.Material.Metal)
part(chair, "FBD_Foot", Vector3.new(2.6, 0.16, 0.3), CFrame.new(0, 0.3, -4.6), BLACK, Enum.Material.Metal)
part(chair, "FBD_Foot", Vector3.new(0.3, 0.16, 2.6), CFrame.new(0, 0.3, -4.6), BLACK, Enum.Material.Metal)
assert(seat:IsA("Seat"))

-- ── the rug: navy stays navy, the border goes gold with everything else ──
local rug = group("FBD_Rug")
local r = part(rug, "FBD_RugField", Vector3.new(13, 0.04, 10.5), CFrame.new(0, 0.02, -1.5), RUG, Enum.Material.Fabric)
r:SetAttribute("BSNoGild", true)
r.CanQuery = false
r.CanTouch = false
for _, spec in ipairs({
	{ Vector3.new(13, 0.05, 0.3), CFrame.new(0, 0.025, 3.6) },
	{ Vector3.new(13, 0.05, 0.3), CFrame.new(0, 0.025, -6.6) },
	{ Vector3.new(0.3, 0.05, 10.5), CFrame.new(6.35, 0.025, -1.5) },
	{ Vector3.new(0.3, 0.05, 10.5), CFrame.new(-6.35, 0.025, -1.5) },
}) do
	local b = part(rug, "FBD_RugBorder", spec[1], spec[2], BRASS, Enum.Material.Fabric)
	b.CanQuery = false
	b.CanTouch = false
end

model.Parent = furn
-- the Blender meshes over the Parts, when the PropLibrary has them
local meshes = 0
pcall(function() meshes = CornerDesk.dress(model) end)

-- report what was built, measured
local n = 0
for _, d in ipairs(model:GetDescendants()) do if d:IsA("BasePart") then n += 1 end end
local cf, size = model:GetBoundingBox()
return model, ("FBD_CornerDesk: %d parts (%d Blender meshes), centre (%.2f, %.2f, %.2f), size (%.2f, %.2f, %.2f)"):format(
	n, meshes, cf.X, cf.Y, cf.Z, size.X, size.Y, size.Z)
end

return CornerDesk
