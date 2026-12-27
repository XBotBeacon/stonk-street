--!nonstrict
--[[
	GolfCourseBuild — THE BACK NINE, built from code at boot (MINI GOLF,
	2026-10-16; docs/MINIGOLF_DESIGN_2026-10-16.md §1.3, §6).

	The CornerDesk pattern: Services/Golf calls GolfCourseBuild.build() when
	it starts, so the course cannot be lost by an Edit build that was never
	saved. tools/build_golf.luau runs the same function in Edit, for a look.

	EVERYTHING COMES FROM shared/GolfCourse: the felt slabs, the rails along
	every physics wall, the windmill, the loop, the lift front, the chair
	rail, the cups, flags and plaques. The visuals and the physics walls
	cannot drift apart: a rail's inner face is the wall line.

	MESH FIRST. Each prop asks PropMesh for its GLF_ model (phase A's
	_BrokeStreet_Golf bundle in ServerStorage.PropLibrary) and keeps a Parts
	version as the fallback, so the course works before the meshes land:
	  GLF_RailStraight (stretched along each wall), GLF_TeeMat, GLF_Cup,
	  GLF_Flag, GLF_TeePlaque, GLF_Ramp, GLF_ShredPit, GLF_Windmill (its
	  GLF_WM_Hub turns), GLF_Loop, GLF_LiftFront (GLF_LF_DoorL / R slide),
	  GLF_ChairRail, GLF_ProShop, GLF_Board, GLF_BallReturn. Hole 5's chair
	  is a copy of the office's own CHR_Chair at 0.8 (renamed, stripped of
	  its seat), else Parts.

	PHYSICS (§1.3): only the felt collides (a 0.2 slab you step onto). Every
	other part is CanCollide / CanQuery / CanTouch false: the ball is
	scripted, the bodies step over the rails.

	FOR THE CLIENT (GolfShot.client turns the movers on the server clock and
	draws the SurfaceGuis), attributes on the built instances:
	  BSGolfMover  "hub" | "doorL" | "doorR" | "chair" | "flag"   (+ BSGolfHome,
	               the CFrame at rest; the hub also BSGolfAxle)
	  BSGolfFace   "board" | "header" | "plaque" | "flag" | "ticker" | "led" |
	               "hr" | "loopsign" | "mail"   (+ BSFaceDir, the way it faces)
	  BSGolfHole   the hole number
	The rack is tagged BS_Interact (kind GOLF, BSSlot 1, BSGolfRole "rack").
	The board model (GLF_Board) carries the BEST TODAY attributes (Golf).

	GOLF v2 (2026-10-21): every hole is built in ITS OWN FRAME (GolfCourse.at /
	rotCF / vec, from HOLES[i].place): W, facing, box and V below read the hole
	being built (CUR), so every piece, mesh or Part, turns with its hole and the
	rails still sit on the walls the sim uses. A literal direction (a face's
	BSFaceDir, a loop rail's tangent) goes through V. New: the NEXT sign at each
	cup end (BSGolfFace "next", BSGolfNext = the next hole), facing the lane.
	The course is built and destroyed by Services/Golf with the phase now.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GolfCourse = require(Shared:WaitForChild("GolfCourse"))
local Defs = require(Shared:WaitForChild("InteractDefs"))

local PropMesh: any = (function()
	local ok, mod = pcall(function() return require(Shared:WaitForChild("PropMesh", 5) :: ModuleScript) end)
	return if ok then mod else nil
end)()

local GolfCourseBuild = {}
GolfCourseBuild.NAME = "GLF_Course"

-- the house palette (design §6)
local NAVY = Color3.fromRGB(27, 39, 80)
local FELT = Color3.fromRGB(46, 107, 69)
local RAIL = Color3.fromRGB(233, 237, 246)
local BRASS = Color3.fromRGB(170, 118, 46)
local WALNUT = Color3.fromRGB(92, 58, 34)
local NOTE = Color3.fromRGB(207, 227, 196)
local NOTE_INK = Color3.fromRGB(46, 90, 58)
local STEEL = Color3.fromRGB(163, 170, 182)
local DARK = Color3.fromRGB(22, 24, 30)
local RUBBER = Color3.fromRGB(40, 44, 52)
local PAPER = Color3.fromRGB(236, 232, 220)
local TEAL = Color3.fromRGB(46, 160, 150)

local FY = 0.2 -- the felt's top

-- GOLF v2 (2026-10-21): the hole being built; W / ROT / V / facing are in its frame
local CUR = 1
local function W(u: number, y: number, v: number): Vector3
	return GolfCourse.at(CUR, u, v, nil, y)
end
local function ROT(): CFrame
	return GolfCourse.rotCF(CUR)
end
-- a direction (x = +u, y = up, z = +v) in the hole's frame, in the world
local function V(x: number, y: number, z: number): Vector3
	return GolfCourse.vec(CUR, x, y, z)
end

-- a rotation whose -Z (a Blender model's front) points along (du, dv) of the hole's frame
local function facing(du: number, dv: number): CFrame
	return ROT() * CFrame.Angles(0, math.atan2(-du, -dv), 0)
end
-- the same for a prop placed in world terms (the rack, the board)
local function facingWorld(dx: number, dz: number): CFrame
	return CFrame.Angles(0, math.atan2(-dx, -dz), 0)
end

local function inert(p: BasePart)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = true
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, colour: Color3,
	mat: Enum.Material?, cls: string?): BasePart
	local p = Instance.new(cls or "Part") :: BasePart
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = colour
	p.Material = mat or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	inert(p)
	p.Parent = parent
	return p
end

local function group(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

-- a mesh copy pivoted (its template pivot, the bottom centre) at `at`; nil if missing
local stats = { mesh = 0, parts = 0, missing = {} :: { string } }
local function mesh(name: string, at: CFrame, parent: Instance, newName: string?): Model?
	if not (PropMesh and PropMesh.clone) then return nil end
	local ok, m = pcall(PropMesh.clone, name)
	if not ok or not m then
		if not table.find(stats.missing, name) then table.insert(stats.missing, name) end
		return nil
	end
	m:PivotTo(at)
	m.Name = newName or name
	m.Parent = parent
	stats.mesh += 1
	return m
end

-- a right-triangle prism, flat on the deck: the right angle at pc, legs to pa and pb
local function triangle(parent: Instance, name: string, pc: Vector3, pa: Vector3, pb: Vector3, thick: number, colour: Color3)
	local ea, eb = pa - pc, pb - pc
	local a, b = ea.Magnitude, eb.Magnitude
	local vY, vZ = ea.Unit, -eb.Unit
	local vX = vY:Cross(vZ)
	local centre = pc + vY * (a / 2) - vZ * (b / 2)
	local cf = CFrame.fromMatrix(centre, vX, vY, vZ)
	return part(parent, name, Vector3.new(thick, a, b), cf, colour, Enum.Material.SmoothPlastic, "WedgePart")
end

-- a flat box on the floor from (u0, v0) to (u1, v1), y0..y1
local function box(parent: Instance, name: string, u0: number, u1: number, v0: number, v1: number, y0: number, y1: number,
	colour: Color3, mat: Enum.Material?): BasePart
	return part(parent, name, Vector3.new(math.abs(u1 - u0), y1 - y0, math.abs(v1 - v0)),
		CFrame.new(W((u0 + u1) / 2, (y0 + y1) / 2, (v0 + v1) / 2)) * ROT(), colour, mat)
end

local function face(p: BasePart, kind: string, dir: Vector3, hole: number?)
	p:SetAttribute("BSGolfFace", kind)
	p:SetAttribute("BSFaceDir", dir)
	if hole then p:SetAttribute("BSGolfHole", hole) end
end

local function mover(inst: Instance, kind: string, hole: number, home: CFrame)
	inst:SetAttribute("BSGolfMover", kind)
	inst:SetAttribute("BSGolfHole", hole)
	inst:SetAttribute("BSGolfHome", home)
end

-- MINI GOLF (2026-10-17): a mesh panel's SurfaceGui goes on an invisible Part laid
-- 0.01 over the face (docs/MINIGOLF_MODELS_2026-10-16.md §0, §2): the imported
-- MeshParts carry a baked -90 deg X, and a tilted face is not a box face.
-- `centre` / `normal` are in the model's authoring frame `origin`. `thick` puts
-- the Part's two big faces on both sides of a thin panel (the flag). Returns the
-- Part and the face's world normal.
local function overlay(parent: Instance, name: string, origin: CFrame, centre: Vector3, w: number, h: number,
	normal: Vector3, thick: number?): (BasePart, Vector3)
	local n = origin:VectorToWorldSpace(normal.Unit)
	local up = if math.abs(n.Y) > 0.95 then Vector3.zAxis else Vector3.yAxis
	local at = origin:PointToWorldSpace(centre) + n * (if thick then 0 else 0.01)
	local p = part(parent, name, Vector3.new(w, h, thick or 0.01), CFrame.lookAt(at, at + n, up), DARK)
	p.Transparency = 1
	p.CastShadow = false
	return p, n
end

-- ═══════════════════════════════════════════════════════════════════════
-- the pieces
-- ═══════════════════════════════════════════════════════════════════════

-- the felt: one slab per lane (hole 1: the green, the approach, the pit tray)
local function buildFelt(holeM: Model, i: number)
	local h = GolfCourse.HOLES[i]
	local L = h.lane
	local function piece(name: string, u0: number, u1: number, v0: number, v1: number, top: number)
		if u1 - u0 < 1e-3 or v1 - v0 < 1e-3 then return end
		local p = box(holeM, name, u0, u1, v0, v1, 0, top, FELT, Enum.Material.Fabric)
		p.CanCollide = true -- the one thing on the course that collides
		p.CanQuery = true
	end
	-- MINI GOLF (2026-10-17): a plain 1.0 square cut round the cup (GLF_CupCollar
	-- fills it with its round hole; models doc GLF_Cup), four Parts, no CSG
	local cu, cv = h.cup[1], h.cup[2]
	local function slab(name: string, v0: number, v1: number, top: number)
		if cv - 0.5 < v0 or cv + 0.5 > v1 then
			piece(name, L[1], L[2], v0, v1, top)
			return
		end
		piece(name, L[1], L[2], v0, cv - 0.5, top)
		piece(name, L[1], L[2], cv + 0.5, v1, top)
		piece(name, L[1], cu - 0.5, cv - 0.5, cv + 0.5, top)
		piece(name, cu + 0.5, L[2], cv - 0.5, cv + 0.5, top)
	end
	if h.pit then
		slab("GLF_Felt", L[3], h.pit.v0, FY)
		slab("GLF_FeltApproach", h.pit.v1, L[4], FY)
	else
		slab("GLF_Felt", L[3], L[4], FY)
	end
end

-- the rails: one along every wall whose edge is a rail, its inner face on the wall line
local function buildRails(holeM: Model, i: number)
	local railM = group(holeM, "GLF_Rails")
	for _, w in ipairs(GolfCourse.walls(i)) do
		if not w.rail or w.ground then continue end
		local a, b = w.a, w.b
		local len = w.len
		local mid = { (a[1] + b[1]) / 2 - w.nu * 0.125, (a[2] + b[2]) / 2 - w.nv * 0.125 }
		-- X along the wall, -Z... the rail's own frame: X along, Z across (out is -n)
		local along = V(w.tu, 0, w.tv) -- GOLF v2: the wall's direction in the hole's frame
		local up = Vector3.yAxis
		local back = along:Cross(up) -- the Z axis
		local cf = CFrame.fromMatrix(W(mid[1], 0, mid[2]), along, up, back)
		-- MINI GOLF (2026-10-17): the rail stands outside the felt, on the bare floor:
		-- pivot at y 0 and Y x 0.5/0.3 so its top is 0.5 (models doc, the rail kit)
		local m = mesh("GLF_RailStraight", cf, railM, "GLF_Rail")
		if m and PropMesh.fit then
			-- stretch along X only, about the pivot (the bar's bottom centre)
			m:PivotTo(CFrame.new())
			local _, have = PropMesh.localBounds(m)
			PropMesh.scale(m, Vector3.new((len + 0.25) / math.max(have.X, 1e-4), 0.5 / math.max(have.Y, 1e-4), 1))
			m:PivotTo(cf)
		else
			stats.parts += 1
			part(railM, "GLF_Rail", Vector3.new(len + 0.25, 0.5, 0.25), cf * CFrame.new(0, 0.25, 0), RAIL)
			-- a navy cap line on top
			part(railM, "GLF_RailCap", Vector3.new(len + 0.25, 0.04, 0.08), cf * CFrame.new(0, 0.52, 0), NAVY)
		end
	end
end

local function buildTee(holeM: Model, i: number)
	local h = GolfCourse.HOLES[i]
	local at = CFrame.new(W(h.tee[1], FY, h.tee[2])) * facing(h.dir[1], h.dir[2])
	if not mesh("GLF_TeeMat", at, holeM) then
		stats.parts += 1
		-- 1.8 across the line, 1.0 along it
		local p = part(holeM, "GLF_TeeMat", Vector3.new(1.8, 0.05, 1.0), at * CFrame.new(0, 0.025, 0), RUBBER)
		p.Material = Enum.Material.Rubber
		part(holeM, "GLF_TeeEdge", Vector3.new(1.84, 0.04, 1.04), at * CFrame.new(0, 0.015, 0), NAVY)
		for k = -1, 1 do
			part(holeM, "GLF_TeeDot", Vector3.new(0.1, 0.02, 0.1), at * CFrame.new(k * 0.5, 0.055, 0), RAIL)
		end
	end
end

local function buildCupAndFlag(holeM: Model, i: number)
	local h = GolfCourse.HOLES[i]
	local cup = W(h.cup[1], FY, h.cup[2])
	local r = GolfCourse.K(nil, "CUP_R")
	local cupM = mesh("GLF_Cup", CFrame.new(cup) * ROT(), holeM)
	if cupM then
		-- MINI GOLF (2026-10-17): the well's floor is 0.1 under the office floor, so the
		-- floor showed grey 0.2 down the cup: a dark disc on it closes the well
		part(cupM, "GLF_CupFloor", Vector3.new(0.01, r * 2 + 0.04, r * 2 + 0.04),
			CFrame.new(cup.X, 0.006, cup.Z) * CFrame.Angles(0, 0, math.pi / 2), DARK, nil, "Part").Shape =
			Enum.PartType.Cylinder
	else
		stats.parts += 1
		local disc = CFrame.new(cup) * CFrame.Angles(0, 0, math.pi / 2)
		part(holeM, "GLF_CupRim", Vector3.new(0.012, r * 2 + 0.08, r * 2 + 0.08), disc * CFrame.new(0.004, 0, 0), RAIL, nil, "Part").Shape =
			Enum.PartType.Cylinder
		part(holeM, "GLF_CupLiner", Vector3.new(0.014, r * 2, r * 2), disc * CFrame.new(0.008, 0, 0), DARK, nil, "Part").Shape =
			Enum.PartType.Cylinder
	end
	-- the flag: a pole in the cup and a navy pennant (the number is a SurfaceGui)
	-- MINI GOLF (2026-10-17): the pole foot stands on the well floor, 0.27 under the rim
	local flag: Instance? = mesh("GLF_Flag", CFrame.new(cup - Vector3.new(0, 0.27, 0)) * ROT(), holeM, "GLF_Flag_" .. i)
	local cloth: BasePart? = nil
	local clothDir = V(0, 0, -1)
	if flag then
		-- both sides of the pennant: a Part as thick as the cloth (models doc §2)
		local fm0 = flag :: Model
		cloth, clothDir = overlay(fm0, "GLF_FlagClothGui", fm0:GetPivot(), Vector3.new(0.33, 2.17, 0), 0.6, 0.4, Vector3.new(0, 0, -1), 0.026)
	else
		stats.parts += 1
		local fm = group(holeM, "GLF_Flag_" .. i)
		local pole = part(fm, "GLF_FlagPole", Vector3.new(2.4, 0.05, 0.05), CFrame.new(cup + Vector3.new(0, 1.2, 0)) * CFrame.Angles(0, 0, math.pi / 2), RAIL, nil, "Part")
		pole.Shape = Enum.PartType.Cylinder
		cloth = part(fm, "GLF_FlagCloth", Vector3.new(0.6, 0.4, 0.03), CFrame.new(cup + V(0.3, 2.2, 0)) * facing(0, -1), NAVY)
		fm.WorldPivot = CFrame.new(cup)
		flag = fm
	end
	local fm = flag :: Model
	mover(fm, "flag", i, fm:GetPivot())
	if cloth then face(cloth, "flag", clothDir, i) end
end

local function buildPlaque(holeM: Model, i: number)
	local h = GolfCourse.HOLES[i]
	local P = h.plaque
	local dir = V(P[3], 0, P[4])
	local at = CFrame.new(W(P[1], 0, P[2])) * facing(P[3], P[4])
	local m = mesh("GLF_TeePlaque", at, holeM, "GLF_TeePlaque_" .. i)
	local plate: BasePart? = nil
	if m then
		-- MINI GOLF (2026-10-17): the face is tilted back 25 deg; the pivot (the stake's
		-- foot) is 0.04 behind the authoring origin
		plate = overlay(m, "GLF_PlaqueFaceGui", m:GetPivot() * CFrame.new(0, 0, -0.04), Vector3.new(0, 0.877, 0.004),
			0.84, 0.44, Vector3.new(0, 0.423, -0.906))
	else
		stats.parts += 1
		local pm = group(holeM, "GLF_TeePlaque_" .. i)
		part(pm, "GLF_PlaqueStake", Vector3.new(0.08, 1.0, 0.08), at * CFrame.new(0, 0.5, 0), BRASS, Enum.Material.Metal)
		-- the plate leans back a little toward the reader
		plate = part(pm, "GLF_PlaqueFace", Vector3.new(0.9, 0.5, 0.05), at * CFrame.new(0, 1.15, 0) * CFrame.Angles(math.rad(-20), 0, 0), NAVY)
	end
	if plate then face(plate, "plaque", if m then (plate :: BasePart).CFrame.LookVector else dir, i) end
end

-- hole 1: the ramp, the pit of shredded paper
local function buildIPO(holeM: Model)
	local h = GolfCourse.HOLES[1]
	local L, R, Pt = h.lane, h.ramp, h.pit
	local width = L[2] - L[1]
	local um = (L[1] + L[2]) / 2
	-- the ramp: rises toward the south (-v), felt top, a white lip stripe
	-- MINI GOLF (2026-10-17): unrotated (the mesh's ball runs -Z = south), was turned pi
	local rampAt = CFrame.new(W(um, FY, R.v0)) * facing(0, -1)
	if not mesh("GLF_Ramp", rampAt, holeM) then
		stats.parts += 1
		local len = R.v0 - R.v1
		-- a WedgePart rises toward its +Z; +Z = world -Z (south) here
		local w = part(holeM, "GLF_RampWedge", Vector3.new(width, R.top, len),
			CFrame.new(W(um, FY + R.top / 2, (R.v0 + R.v1) / 2)) * ROT() * CFrame.Angles(0, math.pi, 0), FELT, Enum.Material.Fabric, "WedgePart")
		w.CanCollide = false
		part(holeM, "GLF_RampLip", Vector3.new(width, 0.03, 0.1), CFrame.new(W(um, FY + R.top + 0.01, R.v1 + 0.05)) * ROT(), RAIL)
		box(holeM, "GLF_RampFace", L[1], L[2], R.v1 - 0.02, R.v1, 0, FY + R.top, NAVY)
	end
	-- the pit: a tray 0.15 under the felt, full of shreds
	-- MINI GOLF (2026-10-17): the mesh's pivot is the tray's top, flush with the felt
	local pitAt = CFrame.new(W(um, FY, (Pt.v0 + Pt.v1) / 2)) * ROT()
	if not mesh("GLF_ShredPit", pitAt, holeM) then
		stats.parts += 1
		local tray = box(holeM, "GLF_PitTray", L[1], L[2], Pt.v0, Pt.v1, 0, FY - Pt.depth, DARK)
		tray.CanCollide = true
		tray.CanQuery = true
		local rng = Random.new(1016)
		for k = 1, 36 do
			local u = L[1] + 0.15 + rng:NextNumber() * (width - 0.3)
			local v = Pt.v0 + 0.1 + rng:NextNumber() * (Pt.v1 - Pt.v0 - 0.2)
			local s = part(holeM, "GLF_PitShred", Vector3.new(0.04, 0.02, 0.45),
				CFrame.new(W(u, FY - Pt.depth + 0.02 + (k % 3) * 0.015, v)) * CFrame.Angles(0, rng:NextNumber() * math.pi, 0),
				if k % 4 == 0 then NOTE else PAPER)
			s.CastShadow = false
		end
	end
end

-- hole 2: the windmill (the hub turns on every client)
local function buildWindmill(holeM: Model)
	local h = GolfCourse.HOLES[2]
	local wm = h.windmill
	local um = (wm.u0 + wm.u1) / 2
	local axle = W(wm.hub[1], wm.hub[2], wm.plane)
	-- MINI GOLF (2026-10-17): the mesh's origin is the base's bottom on the FLOOR (y 0),
	-- so the axle is at y 3.2 and a blade straight down reaches y 0.29 (was on the felt, +0.2)
	local m = mesh("GLF_Windmill", CFrame.new(W(um, 0, (wm.v0 + wm.v1) / 2)) * ROT(), holeM)
	local hub: Instance? = nil
	local ticker: BasePart? = nil
	local tickerDir = V(0, 0, -1)
	-- GOLF v2 (2026-10-21): the axle's frame turns with the hole (its Z = the hole's v)
	local axleCF = CFrame.new(axle) * ROT()
	if m then
		-- MINI GOLF (2026-10-17): the hub is THREE moving parts (frame, notes, print;
		-- models doc §5.1): one Model pivoted on the axle turns them together. The
		-- blades are authored as an X, so the client turns it by bladeAngle - pi/4.
		local frame = PropMesh.part(m, "GLF_WM_Hub")
		if frame then
			axle = (frame :: BasePart).Position
			local spin = Instance.new("Model")
			spin.Name = "GLF_WM_HubSpin"
			for _, nm in ipairs({ "GLF_WM_Hub", "GLF_WM_HubNotes", "GLF_WM_HubPrint" }) do
				local p = PropMesh.part(m, nm)
				if p then p.Parent = spin end
			end
			axleCF = CFrame.new(axle) * ROT()
			spin.WorldPivot = axleCF
			spin.Parent = m
			spin:SetAttribute("BSGolfPhase", -math.pi / 4)
			hub = spin
		end
		ticker, tickerDir = overlay(m, "GLF_WM_TickerGui", m:GetPivot(), Vector3.new(0, 1.60, -1.05), 3.0, 0.32, Vector3.new(0, 0, -1))
	else
		stats.parts += 1
		local wmM = group(holeM, "GLF_Windmill")
		local top = FY + wm.height
		local tunTop = FY + wm.tunnelH
		box(wmM, "GLF_WM_Base", wm.u0, wm.tunnel[1], wm.v0, wm.v1, FY, top, NAVY)
		box(wmM, "GLF_WM_Base", wm.tunnel[2], wm.u1, wm.v0, wm.v1, FY, top, NAVY)
		box(wmM, "GLF_WM_Lintel", wm.tunnel[1], wm.tunnel[2], wm.v0, wm.v1, tunTop, top, NAVY)
		box(wmM, "GLF_WM_Trim", wm.u0, wm.u1, wm.v0 - 0.02, wm.v1 + 0.02, top - 0.08, top, RAIL)
		box(wmM, "GLF_WM_TunnelDark", wm.tunnel[1] + 0.01, wm.tunnel[2] - 0.01, wm.v0 + 0.3, wm.v1 - 0.3, FY, tunTop - 0.01, DARK)
		-- the tower: a tapered stack of three navy blocks, white trim
		for k = 0, 2 do
			local wdt = 2.6 - k * 0.45
			local dep = 1.6 - k * 0.2
			box(wmM, "GLF_WM_Tower", um - wdt / 2, um + wdt / 2, (wm.v0 + wm.v1) / 2 - dep / 2, (wm.v0 + wm.v1) / 2 + dep / 2,
				top + k * 0.8, top + (k + 1) * 0.8, NAVY)
			box(wmM, "GLF_WM_TowerTrim", um - wdt / 2 - 0.02, um + wdt / 2 + 0.02, (wm.v0 + wm.v1) / 2 - dep / 2 - 0.02,
				(wm.v0 + wm.v1) / 2 + dep / 2 + 0.02, top + (k + 1) * 0.8 - 0.05, top + (k + 1) * 0.8, RAIL)
		end
		-- the brass roof: two wedges, a ridge east-west
		local roofY = top + 2.4
		local rw, rd, rh = 1.5, 1.4, 1.0
		local vc = (wm.v0 + wm.v1) / 2
		part(wmM, "GLF_WM_Roof", Vector3.new(rw, rh, rd / 2), CFrame.new(W(um, roofY + rh / 2, vc - rd / 4)) * ROT(), BRASS, Enum.Material.Metal, "WedgePart")
		part(wmM, "GLF_WM_Roof", Vector3.new(rw, rh, rd / 2), CFrame.new(W(um, roofY + rh / 2, vc + rd / 4)) * ROT() * CFrame.Angles(0, math.pi, 0), BRASS,
			Enum.Material.Metal, "WedgePart")
		-- the ticker band on the tower's south face (the SurfaceGui is the client's)
		ticker = part(wmM, "GLF_WM_Ticker", Vector3.new(1.9, 0.32, 0.05), CFrame.new(W(um, top + 0.45, vc - 0.83)) * facing(0, -1), DARK)
		-- the hub: a cap and four blades, each a fan of three banknotes; blade 0 straight down
		local hubM = group(wmM, "GLF_WM_Hub")
		local capP = part(hubM, "GLF_WM_HubCap", Vector3.new(0.25, 0.55, 0.55), axleCF * CFrame.new(0, 0, -0.1) * CFrame.Angles(0, math.pi / 2, 0), BRASS,
			Enum.Material.Metal, "Part")
		capP.Shape = Enum.PartType.Cylinder
		for b = 0, 3 do
			local a = b * math.pi / 2
			for f = -1, 1 do
				local fan = a + math.rad(f * 11)
				-- the note's long axis from the hub outward; blade 0 points down (-Y)
				-- the tip at wm.tip (2.9) from the axle: the lowest tip y 0.3
				local mid = wm.tip - wm.bladeL / 2
				local cf = axleCF * CFrame.Angles(0, 0, fan) * CFrame.new(0, -mid, -0.02 * (f + 2))
				local note = part(hubM, "GLF_WM_Note", Vector3.new(wm.bladeW, wm.bladeL, 0.03), cf, NOTE)
				note.CastShadow = false
				part(hubM, "GLF_WM_NoteInk", Vector3.new(wm.bladeW * 0.6, wm.bladeL * 0.7, 0.035), cf, NOTE_INK).CastShadow = false
			end
		end
		hubM.WorldPivot = axleCF
		hub = hubM
	end
	if hub then
		local home = if hub:IsA("Model") then (hub :: Model):GetPivot() else (hub :: BasePart).CFrame
		mover(hub, "hub", 2, home)
		hub:SetAttribute("BSGolfAxle", axleCF) -- GOLF v2: turned with the hole; the client spins about its Z
	end
	if ticker then face(ticker, "ticker", tickerDir, 2) end
end

-- hole 3: the dead decking beside the funnels, the loop
local function buildLoop(holeM: Model)
	local h = GolfCourse.HOLES[3]
	local L, lp = h.lane, h.loop
	local deck = group(holeM, "GLF_Deck")
	local y0, y1 = FY, FY + 0.15
	local thick = y1 - y0
	-- west and east of the channel: a block and two triangles each
	for _, side in ipairs({ { L[1], lp.u0 }, { lp.u1, L[2] } }) do
		local ua, ub = side[1], side[2]
		box(deck, "GLF_Decking", ua, ub, lp.vOut, lp.vIn, y0, y1, NAVY)
		local outer = if ua == L[1] then ua else ub
		local inner = if ua == L[1] then ub else ua
		local ym = (y0 + y1) / 2
		-- north triangle: the right angle at (outer, vIn), legs to (inner, vIn) and (outer, 14.4)
		triangle(deck, "GLF_Decking", W(outer, ym, lp.vIn), W(inner, ym, lp.vIn), W(outer, ym, 14.4), thick, NAVY)
		triangle(deck, "GLF_Decking", W(outer, ym, lp.vOut), W(inner, ym, lp.vOut), W(outer, ym, 8.4), thick, NAVY)
	end
	-- the loop: two rails round a ring (radius r + ball r), a base strip, a stand
	-- MINI GOLF (2026-10-17): the mesh's origin is the felt top under the ring (ring centre y 1.6)
	local m = mesh("GLF_Loop", CFrame.new(W((lp.u0 + lp.u1) / 2, FY, lp.centre)) * facing(0, -1), holeM)
	local sign: BasePart? = nil
	local signDir = V(1, 0, 0)
	if m then
		-- the =A1+1 plaque faces +Z, toward the tee
		sign, signDir = overlay(m, "GLF_LoopPlaqueGui", m:GetPivot(), Vector3.new(0, 3.19, 0.025), 1.1, 0.36, Vector3.new(0, 0, 1))
	else
		stats.parts += 1
		local loopM = group(holeM, "GLF_Loop")
		local uc = (lp.u0 + lp.u1) / 2
		local R = lp.r + GolfCourse.K(nil, "BALL_R")
		local N = 24
		local seg = 2 * math.pi * R / N + 0.04
		for k = 0, N - 1 do
			local phi = (k + 0.5) / N * 2 * math.pi
			local v = lp.centre - R * math.sin(phi)
			local y = lp.y - R * math.cos(phi)
			-- the tangent in the v-y plane at phi: (dv, dy) = (-cos, sin)
			local tangent = V(0, math.sin(phi), -math.cos(phi))
			local out = V(0, -math.cos(phi), -math.sin(phi)) -- from the centre outward
			local side = lp.side / 2 * (1 - math.cos(phi))
			for _, du in ipairs({ -0.45, 0.45 }) do
				local p = W(uc + du + side, y, v)
				part(loopM, "GLF_LoopRail", Vector3.new(0.08, 0.08, seg), CFrame.fromMatrix(p + out * 0.04, V(1, 0, 0), out, tangent), RAIL)
			end
			local p = W(uc + side, y, v) + out * 0.06
			part(loopM, "GLF_LoopTrack", Vector3.new(0.9, 0.04, seg), CFrame.fromMatrix(p, V(1, 0, 0), out, tangent), NAVY)
		end
		-- the stand: two white legs east of the ring and a plaque panel
		for _, dv in ipairs({ -0.9, 0.9 }) do
			part(loopM, "GLF_LoopLeg", Vector3.new(0.12, 2.0, 0.12), CFrame.new(W(lp.u1 + 0.35, FY + 1.0, lp.centre + dv)), RAIL)
		end
		sign = part(loopM, "GLF_LoopStand", Vector3.new(0.05, 0.4, 1.0), CFrame.new(W(lp.u1 + 0.45, FY + 2.05, lp.centre)) * ROT(), NAVY)
	end
	if sign then face(sign, "loopsign", signDir, 3) end
end

-- hole 4: the lift front, its doors (they slide on every client)
local function buildLift(holeM: Model)
	local h = GolfCourse.HOLES[4]
	local L, lf = h.lane, h.lift
	local top = FY + 3.2
	local doorH = 2.0
	local m = mesh("GLF_LiftFront", CFrame.new(W(lf.plane, FY, lf.meet)) * facing(-1, 0), holeM)
	local doorL: Instance?, doorR: Instance?, panel: BasePart? = nil, nil, nil
	local panelDir = V(-1, 0, 0)
	if m then
		doorL = PropMesh.part(m, "GLF_LF_DoorL")
		doorR = PropMesh.part(m, "GLF_LF_DoorR")
		-- MINI GOLF (2026-10-17): the LED's SurfaceGui on an overlay (model -Z = world -X)
		panel, panelDir = overlay(m, "GLF_LF_PanelGui", m:GetPivot(), Vector3.new(0, 2.72, -0.48), 1.1, 0.44, Vector3.new(0, 0, -1))
	else
		stats.parts += 1
		local lm = group(holeM, "GLF_LiftFront")
		box(lm, "GLF_LF_Frame", lf.u0, lf.u1, L[3], lf.gapV[1], FY, top, STEEL, Enum.Material.Metal)
		box(lm, "GLF_LF_Frame", lf.u0, lf.u1, lf.gapV[2], L[4], FY, top, STEEL, Enum.Material.Metal)
		box(lm, "GLF_LF_Frame", lf.u0, lf.u1, lf.gapV[1], lf.gapV[2], FY + doorH, top, STEEL, Enum.Material.Metal)
		box(lm, "GLF_LF_Inside", lf.plane + 0.08, lf.u1 - 0.05, lf.gapV[1] + 0.02, lf.gapV[2] - 0.02, FY, FY + doorH, DARK)
		panel = part(lm, "GLF_LF_Panel", Vector3.new(0.05, 0.4, 1.0), CFrame.new(W(lf.u0 - 0.03, FY + doorH + 0.55, lf.meet)) * ROT(), DARK)
		local half = (lf.gapV[2] - lf.gapV[1]) / 2
		doorL = part(lm, "GLF_LF_DoorL", Vector3.new(0.08, doorH, half), CFrame.new(W(lf.plane, FY + doorH / 2, lf.meet - half / 2)) * ROT(), STEEL, Enum.Material.Metal)
		doorR = part(lm, "GLF_LF_DoorR", Vector3.new(0.08, doorH, half), CFrame.new(W(lf.plane, FY + doorH / 2, lf.meet + half / 2)) * ROT(), STEEL, Enum.Material.Metal)
	end
	if doorL then mover(doorL, "doorL", 4, (doorL :: BasePart).CFrame) end
	if doorR then mover(doorR, "doorR", 4, (doorR :: BasePart).CFrame) end
	if panel then face(panel, "led", panelDir, 4) end
end

-- the office's own swivel chair at 0.8, stripped of its seat; nil if there is none
local function officeChair(): Model?
	local map = Workspace:FindFirstChild("BrokeStreet_Map")
	local src = map and map:FindFirstChild("CHR_Chair", true)
	if not (src and src:IsA("Model")) then return nil end
	local ok, c = pcall(function() return src:Clone() end)
	if not ok or not c then return nil end
	local m = c :: Model
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("Seat") or d:IsA("VehicleSeat") then
			-- keep its look as a plain part
			local p = Instance.new("Part")
			p.Name = d.Name .. "_Look"
			p.Size, p.CFrame, p.Color, p.Material, p.Transparency = d.Size, d.CFrame, d.Color, d.Material, d.Transparency
			p.Parent = d.Parent
			d:Destroy()
		elseif d:IsA("BaseScript") or d:IsA("ProximityPrompt") or d:IsA("Constraint") or d:IsA("JointInstance")
			or d:IsA("WeldConstraint") or d:IsA("Attachment") or d:IsA("BodyMover") then
			d:Destroy()
		end
	end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then inert(d) end
	end
	m.PrimaryPart = nil
	m:ScaleTo(0.8)
	-- MINI GOLF (2026-10-17): measured, the office chair's five-star base at 0.8 reaches
	-- 1.13 (castors), not the sim's R 0.95: the ball sank 0.18 into the spokes before
	-- it bounced. Scale on until the castors' radius is R.
	local castors = m:FindFirstChild("CHR_Castors", true) or m:FindFirstChild("CHR_Base", true)
	if castors and castors:IsA("BasePart") then
		local _, size = m:GetBoundingBox()
		local cf = castors.CFrame
		local h = castors.Size / 2
		local r = 0
		for _, sx in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				for _, sy in ipairs({ -1, 1 }) do
					local wv = cf:VectorToWorldSpace(Vector3.new(sx * h.X, sy * h.Y, sz * h.Z))
					r = math.max(r, math.abs(wv.X), math.abs(wv.Z))
				end
			end
		end
		local R = GolfCourse.obst("CHAIR", "R")
		if r > R * 1.03 and size.Magnitude > 0 then m:ScaleTo(m:GetScale() * R / r) end
	end
	return m
end

-- hole 5: the chair rail, the HR post, the chair
local function buildHR(holeM: Model)
	local h = GolfCourse.HOLES[5]
	local L = h.lane
	local cu = h.chair.u
	local mid = (GolfCourse.obst("CHAIR", "V0") + GolfCourse.obst("CHAIR", "V1")) / 2
	-- MINI GOLF (2026-10-17): unrotated (the slot runs along model Z = v; it was turned
	-- 90 deg across the lane); the HR SurfaceGui on an overlay over GLF_HRPanel (-X)
	local railM = mesh("GLF_ChairRail", CFrame.new(W(cu, FY, (L[3] + L[4]) / 2)) * ROT(), holeM)
	local hr: BasePart? = nil
	local hrDir = V(-1, 0, 0)
	if railM then
		hr, hrDir = overlay(railM, "GLF_HRPanelGui", railM:GetPivot(), Vector3.new(-0.09, 0.86, 2.25), 0.52, 0.34, Vector3.new(-1, 0, 0))
	end
	if not railM then
		stats.parts += 1
		local rm = group(holeM, "GLF_ChairRail")
		box(rm, "GLF_RailSlot", cu - 0.12, cu + 0.12, L[3], L[4], FY, FY + 0.012, DARK)
		box(rm, "GLF_HRPostBody", cu - 0.15, cu + 0.15, L[4] + 0.28, L[4] + 0.58, 0, 1.3, NAVY)
		hr = part(rm, "GLF_HRPost", Vector3.new(0.05, 0.35, 0.5), CFrame.new(W(cu - 0.18, 1.05, L[4] + 0.43)) * ROT(), RAIL)
	end
	if hr then face(hr, "hr", hrDir, 5) end
	-- the chair, its base centre at (cu, mid) on the felt
	local base = CFrame.new(W(cu, FY, mid)) * ROT()
	local chair = officeChair()
	if chair then
		local cf, size = chair:GetBoundingBox()
		chair.WorldPivot = CFrame.new(cf.Position - Vector3.new(0, size.Y / 2, 0))
		chair:PivotTo(base)
		chair.Name = "GLF_HRChair"
		chair.Parent = holeM
		stats.mesh += 1
	else
		stats.parts += 1
		local cm = group(holeM, "GLF_HRChair")
		local R = GolfCourse.obst("CHAIR", "R")
		local disc = part(cm, "GLF_ChairBase", Vector3.new(0.12, R * 2, R * 2), base * CFrame.new(0, 0.12, 0) * CFrame.Angles(0, 0, math.pi / 2), DARK, nil, "Part")
		disc.Shape = Enum.PartType.Cylinder
		for k = 0, 4 do
			part(cm, "GLF_ChairLeg", Vector3.new(0.12, 0.1, R * 0.95), base * CFrame.Angles(0, k * 2 * math.pi / 5, 0) * CFrame.new(0, 0.08, -R * 0.5), DARK)
		end
		part(cm, "GLF_ChairPost", Vector3.new(0.14, 0.9, 0.14), base * CFrame.new(0, 0.6, 0), STEEL, Enum.Material.Metal)
		part(cm, "GLF_ChairSeat", Vector3.new(1.3, 0.2, 1.3), base * CFrame.new(0, 1.1, 0), TEAL, Enum.Material.Fabric)
		part(cm, "GLF_ChairBack", Vector3.new(1.2, 1.1, 0.16), base * CFrame.new(0, 1.75, 0.6), TEAL, Enum.Material.Fabric)
		cm.WorldPivot = base
		chair = cm
	end
	local cm = chair :: Model
	mover(cm, "chair", 5, cm:GetPivot())
end

--[[
	GOLF v2 (2026-10-21): THE NEXT SIGN at a cup's end: a stake and a navy
	panel (the client writes NEXT · HOLE 3 · CIRCULAR REFERENCE and an arrow
	turned toward that hole's tee, from where the reader stands). Parts only:
	no new mesh, no upload.
]]
local function buildNextSign(holeM: Model, i: number)
	local h = GolfCourse.HOLES[i]
	local S = h.nextSign
	if not S or not GolfCourse.HOLES[i + 1] then return end
	local at = CFrame.new(W(S[1], 0, S[2])) * facing(S[3], S[4])
	local sm = group(holeM, "GLF_NextSign_" .. i)
	part(sm, "GLF_NextStake", Vector3.new(0.08, 1.25, 0.08), at * CFrame.new(0, 0.625, 0), BRASS, Enum.Material.Metal)
	local panel = part(sm, "GLF_NextPanel", Vector3.new(1.3, 0.62, 0.05), at * CFrame.new(0, 1.45, 0) * CFrame.Angles(math.rad(-12), 0, 0), NAVY)
	local look = panel.CFrame.LookVector
	face(panel, "next", look, i)
	panel:SetAttribute("BSGolfNext", i + 1)
	stats.parts += 1
end

-- THE PRO SHOP rack: tagged, the prompt TAKE A PUTTER on its stand
-- (GOLF v2: the rack and the board stay where 10-16 put them, in the old course frame)
local function buildRack(parent: Instance): Model
	local at = CFrame.new(GolfCourse.legacyWorld(GolfCourse.RACK[1], GolfCourse.RACK[2], 0)) * facingWorld(1, 0)
	local m = mesh("GLF_ProShop", at, parent, "GLF_ProShop")
	if not m then
		stats.parts += 1
		local rm = group(parent, "GLF_ProShop")
		part(rm, "GLF_RackStand", Vector3.new(1.0, 1.0, 0.6), at * CFrame.new(0, 0.5, 0), NAVY)
		part(rm, "GLF_RackRim", Vector3.new(1.04, 0.06, 0.64), at * CFrame.new(0, 1.0, 0), BRASS, Enum.Material.Metal)
		for k = -1, 1 do
			part(rm, "GLF_RackPutter", Vector3.new(0.06, 1.3, 0.06), at * CFrame.new(k * 0.3, 1.45, 0.1), STEEL, Enum.Material.Metal)
			part(rm, "GLF_RackHead", Vector3.new(0.14, 0.1, 0.3), at * CFrame.new(k * 0.3, 2.1, 0.05), BRASS, Enum.Material.Metal)
		end
		local bucket = part(rm, "GLF_RackBucket", Vector3.new(0.4, 0.45, 0.45), at * CFrame.new(0.75, 0.2, 0) * CFrame.Angles(0, 0, math.pi / 2), STEEL, Enum.Material.DiamondPlate, "Part")
		bucket.Shape = Enum.PartType.Cylinder
		m = rm
	end
	local rack = m :: Model
	rack:SetAttribute(Defs.ATTR_KIND, Defs.ID.GOLF)
	rack:SetAttribute(Defs.ATTR_SLOT, 1)
	rack:SetAttribute("BSGolfRole", "rack")
	local stand = rack:FindFirstChild("GLF_RackStand", true)
	rack:SetAttribute(Defs.ATTR_PROMPT_PART, if stand then "GLF_RackStand" else nil)
	return rack
end

-- the course board: walnut posts, a header and a face (SurfaceGuis, the client's), facing +X
local function buildBoard(parent: Instance): Model
	local at = CFrame.new(GolfCourse.legacyWorld(GolfCourse.BOARD[1], GolfCourse.BOARD[2], 0)) * facingWorld(1, 0)
	local m = mesh("GLF_Board", at, parent, "GLF_Board")
	local faceP: BasePart?, header: BasePart? = nil, nil
	if m then
		-- MINI GOLF (2026-10-17): overlays over the mesh's flat faces (model -Z = world +X)
		faceP = overlay(m, "GLF_BoardFaceGui", m:GetPivot(), Vector3.new(0, 3.10, -0.01), 3.4, 2.02, Vector3.new(0, 0, -1))
		header = overlay(m, "GLF_BoardHeaderGui", m:GetPivot(), Vector3.new(0, 4.55, -0.01), 3.4, 0.62, Vector3.new(0, 0, -1))
	else
		stats.parts += 1
		local bm = group(parent, "GLF_Board")
		for _, dx in ipairs({ -1.95, 1.95 }) do
			part(bm, "GLF_BoardPost", Vector3.new(0.22, 5.0, 0.22), at * CFrame.new(dx, 2.5, 0), WALNUT, Enum.Material.Wood)
		end
		faceP = part(bm, "GLF_BoardFace", Vector3.new(3.68, 2.2, 0.08), at * CFrame.new(0, 2.1, 0), NAVY)
		header = part(bm, "GLF_BoardHeader", Vector3.new(3.68, 0.85, 0.08), at * CFrame.new(0, 3.75, 0), NAVY)
		part(bm, "GLF_BoardFrame", Vector3.new(3.9, 3.5, 0.05), at * CFrame.new(0, 2.85, 0.06), WALNUT, Enum.Material.Wood)
		part(bm, "GLF_BoardCap", Vector3.new(4.3, 0.3, 0.5), at * CFrame.new(0, 5.15, 0), WALNUT, Enum.Material.Wood, "Part")
		m = bm
	end
	local dir = Vector3.new(1, 0, 0)
	if faceP then face(faceP, "board", dir) end
	if header then face(header, "header", dir) end
	return m :: Model
end

local function buildReturn(parent: Instance)
	-- GOLF v2 (2026-10-21): beside the last hole's cup, in its frame, facing back up the lane
	CUR = GolfCourse.RETURN_HOLE
	local F = GolfCourse.RETURN_FACE
	local at = CFrame.new(W(GolfCourse.RETURN[1], 0, GolfCourse.RETURN[2])) * facing(F[1], F[2])
	local m = mesh("GLF_BallReturn", at, parent, "GLF_BallReturn")
	local label: BasePart? = nil
	if m then
		-- MINI GOLF (2026-10-17): the INTERNAL MAIL label panel, not the whole box
		label = overlay(m, "GLF_ReturnLabelGui", m:GetPivot(), Vector3.new(0, 0.58, -0.312), 0.6, 0.24, Vector3.new(0, 0, -1))
	else
		stats.parts += 1
		local rm = group(parent, "GLF_BallReturn")
		label = part(rm, "GLF_ReturnBox", Vector3.new(0.8, 1.0, 0.6), at * CFrame.new(0, 0.5, 0), STEEL, Enum.Material.Metal)
		part(rm, "GLF_ReturnSlot", Vector3.new(0.5, 0.06, 0.04), at * CFrame.new(0, 0.85, -0.31), DARK)
	end
	if label then face(label, "mail", at.LookVector) end -- GOLF v2: the box's front, up the lane
end

--[[
	Build (or rebuild) the course. Returns (model, report). `parentArg`
	defaults to Workspace.BrokeStreet_Map.Furnishings.
]]
function GolfCourseBuild.build(parentArg: Instance?): (Model, string)
	stats = { mesh = 0, parts = 0, missing = {} }
	local map = Workspace:FindFirstChild("BrokeStreet_Map")
	local parent = parentArg or (map and map:FindFirstChild("Furnishings")) or map or Workspace
	local old = parent:FindFirstChild(GolfCourseBuild.NAME)
	if old then old:Destroy() end

	local model = Instance.new("Model")
	model.Name = GolfCourseBuild.NAME
	model:SetAttribute("BSBuiltBy", "Services/GolfCourseBuild (MINI GOLF 2026-10-16, GOLF v2 2026-10-21)")

	for i = 1, #GolfCourse.HOLES do
		CUR = i -- GOLF v2: every piece below is in hole i's frame
		local holeM = group(model, ("GLF_Hole%d"):format(i))
		holeM:SetAttribute("BSGolfHole", i)
		holeM:SetAttribute("BSGolfRot", GolfCourse.rotOf(i))
		buildFelt(holeM, i)
		buildRails(holeM, i)
		buildTee(holeM, i)
		buildCupAndFlag(holeM, i)
		buildPlaque(holeM, i)
		if i == 1 then buildIPO(holeM) end
		if i == 2 then buildWindmill(holeM) end
		if i == 3 then buildLoop(holeM) end
		if i == 4 then buildLift(holeM) end
		if i == 5 then buildHR(holeM) end
		buildNextSign(holeM, i)
	end
	local props = group(model, "GLF_Props")
	local rack = buildRack(props)
	local board = buildBoard(props)
	buildReturn(props)
	model.Parent = parent
	-- tag last, with every attribute set (Interact.client builds the prompt on the tag)
	CollectionService:AddTag(rack, Defs.TAG)
	board:SetAttribute("BSGolfRole", "board")

	local report = ("[GolfCourseBuild] %s built: %d mesh piece(s), %d Parts piece(s)%s"):format(
		model:GetFullName(), stats.mesh, stats.parts,
		if #stats.missing > 0 then (" (no mesh yet: %s)"):format(table.concat(stats.missing, ", ")) else "")
	model:SetAttribute("BSGolfMeshes", stats.mesh)
	model:SetAttribute("BSGolfParts", stats.parts)
	return model, report
end

-- the built course's pieces, for the service and the tests
function GolfCourseBuild.find(): Model?
	local map = Workspace:FindFirstChild("BrokeStreet_Map")
	local furn = map and map:FindFirstChild("Furnishings")
	local m = (furn and furn:FindFirstChild(GolfCourseBuild.NAME)) or (map and map:FindFirstChild(GolfCourseBuild.NAME, true))
		or Workspace:FindFirstChild(GolfCourseBuild.NAME, true)
	return if m and m:IsA("Model") then m else nil
end

return GolfCourseBuild
