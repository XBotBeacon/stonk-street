--!strict
--[[
	TesterCorner — TESTER (2026-10-18; docs/TESTER_2026-10-18.md). The
	QUALITY ASSURANCE corner: a small desk, a sign, and THE PUTTING GREEN on
	the floor in front of it, for developers only.

	Who builds it (never both, never for a player):
	  * Studio: the SERVER (Dev/Tester), with the Wardrobe's real green, so
	    PUTT works on it (Services/Putt adopts it; it carries BSLoan, so it
	    pays no luck);
	  * a live server: the CLIENT of an authorised developer (UI/Tester,
	    built only after DevPanel's hello), so nobody else's screen has it.
	    The green there is a look-alike; its prompt asks the server for
	    THE GREEN, NOW (a loan at a real desk).

	Where: Config.TESTER.QA.CENTRE, the free floor north of the vending
	machine (MINIGOLF_DESIGN §1.1). `clear(centre, exclude)` is asked first:
	anything collidable standing in QA.BOX and the corner is not built.

	Every part is anchored, CanQuery and CanTouch off (so no other system's
	floor or overlap check sees it), and only the desk and the sign collide.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local TesterCorner = {}

TesterCorner.MODEL = "BS_QualityAssurance"
TesterCorner.STATION = "QA_TesterDesk"   -- the green's BSStation (not a trader station)

local NAVY = Color3.fromRGB(16, 28, 50)
local WALNUT = Color3.fromRGB(92, 62, 40)
local STEEL = Color3.fromRGB(150, 156, 166)
local FELT = Color3.fromRGB(46, 120, 70)

local function QA(): any
	return ((Config :: any).TESTER or {}).QA or {}
end

function TesterCorner.centre(): Vector3
	local c = QA().CENTRE
	return if typeof(c) == "Vector3" then c else Vector3.new(-49.25, 0, 7.5)
end

function TesterCorner.box(): Vector3
	local b = QA().BOX
	return if typeof(b) == "Vector3" then b else Vector3.new(6.5, 6.4, 6)
end

-- where the green stands (on the floor, east of the desk) and where a
-- developer is put to look at it
function TesterCorner.greenAt(): CFrame
	local c = TesterCorner.centre()
	return CFrame.new(c.X + 1.4, c.Y, c.Z)
end
function TesterCorner.standAt(): (Vector3, Vector3)
	local c = TesterCorner.centre()
	return Vector3.new(c.X + 3.0, c.Y, c.Z - 1.9), Vector3.new(c.X + 1.4, c.Y, c.Z)
end

--[[
	(clear, why) — nothing collidable in the corner's box, from 0.1 above
	the floor up. `exclude` are instances to ignore (characters, the old
	corner). CanQuery-off parts are invisible to this (they are to every
	other system too).
]]
function TesterCorner.clear(exclude: { Instance }?): (boolean, string?)
	local c = TesterCorner.centre()
	local size = TesterCorner.box()
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude or {}
	local cf = CFrame.new(c + Vector3.new(0, 0.1 + size.Y / 2, 0))
	local hits = Workspace:GetPartBoundsInBox(cf, size, params)
	local names = {}
	for _, p in ipairs(hits) do
		if p.CanCollide and p.Transparency < 1 then
			table.insert(names, p:GetFullName())
			if #names >= 3 then break end
		end
	end
	if #names > 0 then
		return false, "something stands there: " .. table.concat(names, ", ")
	end
	return true, nil
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, colour: Color3, mat: Enum.Material?, collide: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = colour
	p.Material = mat or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = collide == true
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function signText(board: BasePart, title: string, sub: string)
	local g = Instance.new("SurfaceGui")
	g.Name = "Sign"
	g.Face = Enum.NormalId.Right -- the board's +X: out onto the floor
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 60
	g.LightInfluence = 0
	g.Parent = board
	local t = Instance.new("TextLabel")
	t.Name = "Title"
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(0.92, 0.5)
	t.Position = UDim2.fromScale(0.04, 0.1)
	t.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
	t.TextColor3 = Color3.fromRGB(255, 255, 255)
	t.TextScaled = true
	t.Text = title
	t.Parent = g
	local s = Instance.new("TextLabel")
	s.Name = "Sub"
	s.BackgroundTransparency = 1
	s.Size = UDim2.fromScale(0.92, 0.22)
	s.Position = UDim2.fromScale(0.04, 0.66)
	s.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Medium)
	s.TextColor3 = Color3.fromRGB(176, 196, 226)
	s.TextScaled = true
	s.Text = sub
	s.Parent = g
end

--[[
	The desk and the sign (no green: the caller adds its own). Facing +X,
	onto the floor. Returns the model, parented to `parent`.
]]
function TesterCorner.build(parent: Instance): Model
	local old = parent:FindFirstChild(TesterCorner.MODEL)
	if old then old:Destroy() end
	local c = TesterCorner.centre()
	local m = Instance.new("Model")
	m.Name = TesterCorner.MODEL
	m:SetAttribute("BSQA", true)
	local dx = c.X - 1.6
	-- the desk: a walnut top on two steel sides and a modesty panel
	part(m, "QA_Top", Vector3.new(1.8, 0.16, 3.6), CFrame.new(dx, 2.52, c.Z), WALNUT, Enum.Material.Wood, true)
	for _, s in ipairs({ -1, 1 }) do
		part(m, "QA_Side", Vector3.new(1.6, 2.44, 0.12), CFrame.new(dx, 1.22, c.Z + s * 1.66), STEEL, Enum.Material.Metal, true)
	end
	part(m, "QA_Back", Vector3.new(0.1, 1.6, 3.2), CFrame.new(dx - 0.8, 1.5, c.Z), STEEL, Enum.Material.Metal, true)
	-- a clipboard on the desk: the paperwork
	part(m, "QA_Clipboard", Vector3.new(0.7, 0.04, 0.5), CFrame.new(dx + 0.2, 2.62, c.Z - 0.9) * CFrame.Angles(0, math.rad(12), 0),
		Color3.fromRGB(200, 170, 120), Enum.Material.Wood)
	part(m, "QA_Paper", Vector3.new(0.56, 0.02, 0.42), CFrame.new(dx + 0.2, 2.65, c.Z - 0.9) * CFrame.Angles(0, math.rad(12), 0),
		Color3.fromRGB(245, 245, 240))
	-- the sign: two posts behind the desk, a navy board facing the floor
	local sx = c.X - 2.9
	for _, s in ipairs({ -1, 1 }) do
		part(m, "QA_Post", Vector3.new(0.16, 5.6, 0.16), CFrame.new(sx, 2.8, c.Z + s * 2.0), STEEL, Enum.Material.Metal, true)
	end
	local board = part(m, "QA_Sign", Vector3.new(0.12, 1.5, 4.4), CFrame.new(sx + 0.1, 4.75, c.Z), NAVY, Enum.Material.SmoothPlastic, true)
	signText(board, tostring(QA().SIGN or "QUALITY ASSURANCE"), tostring(QA().SUB or "TESTING IN PROGRESS."))
	m.Parent = parent
	return m
end

--[[
	A look-alike green from Parts (the live client's corner when
	ReplicatedStorage.BS_ItemArt has no PUTTING_GREEN model): felt, cup,
	ball, a pin. Its base on the origin, long axis on Z, like the template.
]]
function TesterCorner.lookAlikeGreen(): Model
	local m = Instance.new("Model")
	m.Name = "QA_Green"
	local felt = part(m, "QA_Felt", Vector3.new(1.4, 0.06, 3.2), CFrame.new(0, 0.03, 0), FELT, Enum.Material.Fabric)
	part(m, "QA_Cup", Vector3.new(0.02, 0.34, 0.34), CFrame.new(0, 0.065, -1.2) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(20, 20, 20)).Shape = Enum.PartType.Cylinder
	part(m, "QA_Ball", Vector3.new(0.16, 0.16, 0.16), CFrame.new(0.22, 0.14, 1.1), Color3.fromRGB(245, 245, 242)).Shape = Enum.PartType.Ball
	part(m, "QA_Pin", Vector3.new(0.04, 1.4, 0.04), CFrame.new(0, 0.76, -1.2), STEEL, Enum.Material.Metal)
	part(m, "QA_Flag", Vector3.new(0.02, 0.26, 0.4), CFrame.new(0, 1.32, -1.0), Color3.fromRGB(240, 214, 92))
	m.PrimaryPart = felt
	return m
end

return TesterCorner
