--!nonstrict
--[[
	HeadFit — W4 (2026-10-03 playtest). Things worn on a head, fitted to the
	head that is actually there.

	The owner's playtest: THE PUMP's sweatband sat across the gym bro's eyes
	(a box 1.06 x the head's Size, centred 0.18 up — a mesh head's Size is not
	where its face is), and THE GLOW UP's shades were grey slabs in a gold bar
	on her avatar, a big furry cat. Head Size is a bounding box, not a head.

	So everything here is MEASURED, in the head's own frame (-Z is the face):
	  * the face line from FaceFrontAttachment (where the avatar's creator put
	    the face), the top of the head by a ray straight down onto it;
	  * the head's outline at any height by rays cast inward from all round,
	    against the head and its Hair / Face accessories (hair is part of the
	    silhouette a band or an arm must go round; hats and ears are not —
	    a cat's ears must not stretch a sweatband);
	  * how far forward the face comes at the lenses by a grid of rays.
	Rays need CanQuery on: it is switched on for the cast and put back.

	Builders return welded Parts (a Weld with C0 — a WeldConstraint records its
	offset late), unanchored, massless, no collision / query / touch, no
	shadow, so a worn thing never changes how a character moves.
	PLACEHOLDERS (2026-10-15): the shades wear the Blender wayfarer
	(SWF_Wayfarer, via shared/PropMesh) when the server has it, see
	HeadFit.shades; the Parts are the fallback (and the client's build).
]]

local HeadFit = {}

-- Batch 12 (2026-10-04) gave the round shades Blender wire rims; OCT6 F3a
-- replaced the round shades with the wayfarer, whose Blender skin
-- (SWF_Wayfarer) is used when the server has it (shared/PropMesh); Parts
-- otherwise
local PropMesh: any = (function()
	local ok, mod = pcall(function() return require(script.Parent:WaitForChild("PropMesh", 2) :: ModuleScript) end)
	return if ok then mod else nil
end)()

local GOLD = Color3.fromRGB(245, 179, 1)
local LENS = Color3.fromRGB(14, 15, 20)
-- B8: the most the lens plane may stand in front of the eye line, studs
HeadFit.MAX_PROUD = 0.25

-- the parts whose surface counts, and the head itself
local function surfaceParts(head: BasePart, withAccessories: boolean): { BasePart }
	local list = { head }
	local char = head.Parent
	if withAccessories and char then
		for _, acc in ipairs(char:GetChildren()) do
			if acc:IsA("Accessory") then
				local ok, kind = pcall(function() return acc.AccessoryType end)
				local t = ok and kind or nil
				if t == Enum.AccessoryType.Hair or t == Enum.AccessoryType.Face then
					local h = acc:FindFirstChild("Handle")
					if h and h:IsA("BasePart") and h.Transparency < 0.9 then table.insert(list, h) end
				end
			end
		end
	end
	return list
end

--[[
	A caster in the head's frame: cast(fromLocal, dirLocal) -> hit position in
	head space, or nil. Call done() to put CanQuery back.
]]
--[[
	A head whose collision is a box (a MeshPart with Box fidelity, or an old
	Part head with a SpecialMesh) answers rays as its box, corners and all —
	measured 2026-10-03: the rigs' torsos and limbs are Box. Such a head is
	measured as the ellipse inside its box instead (a Roblox head is a
	rounded cylinder that touches its box's sides), and only its accessories
	are cast at.
]]
local function boxy(head: BasePart): boolean
	if head:IsA("MeshPart") then
		return head.CollisionFidelity == Enum.CollisionFidelity.Box
	end
	return head:FindFirstChildOfClass("SpecialMesh") ~= nil
end
HeadFit.boxy = boxy

-- the ellipse inside the head's box, at direction (dx, dz)
local function ellipseR(s: Vector3, dx: number, dz: number): number
	local ex, ez = s.X / 2, s.Z / 2
	return 1 / math.sqrt((dx / ex) ^ 2 + (dz / ez) ^ 2)
end

local function caster(head: BasePart, withAccessories: boolean)
	local parts = surfaceParts(head, withAccessories)
	if boxy(head) then table.remove(parts, 1) end
	local saved = {}
	for _, p in ipairs(parts) do
		saved[p] = p.CanQuery
		p.CanQuery = true
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = parts
	local cf = head.CFrame
	local function cast(from: Vector3, dir: Vector3): Vector3?
		local r = workspace:Raycast(cf:PointToWorldSpace(from), cf:VectorToWorldSpace(dir), params)
		return r and cf:PointToObjectSpace(r.Position) or nil
	end
	local function done()
		for p, v in pairs(saved) do
			if p.Parent then p.CanQuery = v end
		end
	end
	return cast, done
end

-- direction `a` radians round from the face (0 = front, +pi/2 = the head's +X)
local function dirAt(a: number): Vector3
	return Vector3.new(math.sin(a), 0, -math.cos(a))
end

--[[
	The landmarks, head space: eyeY (the lens line), topY (the top of the head
	itself), faceZ (the face's front at eye level, centre), the eye-level
	half-widths left / right.
]]
function HeadFit.landmarks(head: BasePart): any
	local s = head.Size
	local R = s.Magnitude + 4
	local cast, done = caster(head, false)
	local face = head:FindFirstChild("FaceFrontAttachment")
	local faceY = if face and face:IsA("Attachment") then face.Position.Y else 0
	local top = if boxy(head) then nil else cast(Vector3.new(0, R, 0), Vector3.new(0, -2 * R, 0))
	local topY = top and top.Y or s.Y / 2
	if topY <= faceY + 0.05 then topY = math.max(faceY + 0.3, s.Y / 2) end
	-- the classic face's eyes sit a little above the face attachment
	local eyeY = faceY + (topY - faceY) * 0.15
	local front = cast(Vector3.new(0, eyeY, -R), Vector3.new(0, 0, 2 * R))
	done()
	local faceZ = front and front.Z or -s.Z / 2
	if boxy(head) then faceZ = math.min(faceZ, -s.Z / 2) end
	return {
		faceY = faceY, topY = topY, eyeY = eyeY,
		faceZ = faceZ,
		size = s,
	}
end

--[[
	The head's outline at height `y`, `n` directions round from the face:
	{ { a = angle, r = distance from the head's vertical axis } }. Rays come
	inward from outside, so r is the outermost surface in that direction.
	A direction that misses falls back to the Size ellipse.
]]
function HeadFit.ring(head: BasePart, y: number, n: number, withAccessories: boolean?): { any }
	local s = head.Size
	local R = s.Magnitude + 4
	local cast, done = caster(head, withAccessories ~= false)
	local isBoxy = boxy(head)
	local out = {}
	for i = 0, n - 1 do
		local a = i / n * 2 * math.pi
		local d = dirAt(a)
		local hit = cast(Vector3.new(0, y, 0) + d * R, -d * 2 * R)
		local r
		if hit then
			r = Vector3.new(hit.X, 0, hit.Z).Magnitude
			if isBoxy then r = math.max(r, ellipseR(s, d.X, d.Z)) end
		else
			r = ellipseR(s, d.X, d.Z)
		end
		table.insert(out, { a = a, r = r })
	end
	done()
	return out
end

-- the deepest (most forward, most negative Z) face point over a grid
-- (`withAccessories` false: the head alone, no Hair / Face accessory)
function HeadFit.frontAt(head: BasePart, xs: { number }, ys: { number }, withAccessories: boolean?): number?
	local R = head.Size.Magnitude + 4
	local cast, done = caster(head, withAccessories ~= false)
	local isBoxy = boxy(head)
	local best = nil
	for _, x in ipairs(xs) do
		for _, y in ipairs(ys) do
			local hit = cast(Vector3.new(x, y, -R), Vector3.new(0, 0, 2 * R))
			if hit and (best == nil or hit.Z < best) then best = hit.Z end
			if isBoxy then
				local s = head.Size
				local u = math.clamp(x / (s.X / 2), -1, 1)
				local z = -(s.Z / 2) * math.sqrt(1 - u * u)
				if best == nil or z < best then best = z end
			end
		end
	end
	done()
	return best
end

local function piece(parent: Instance, name: string, size: Vector3, colour: Color3, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	if shape then p.Shape = shape end
	p.Size = size
	p.Color = colour
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = false
	p.Massless = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = parent
	return p
end

-- place `p` at `off` in head space and weld it there
local function wear(head: BasePart, p: BasePart, off: CFrame)
	p.CFrame = head.CFrame * off
	local w = Instance.new("Weld")
	w.Part0 = head
	w.Part1 = p
	w.C0 = off
	w.Parent = p
end
HeadFit.wear = wear

-- a bar from a to b (head space), `t` thick
local function bar(head: BasePart, parent: Instance, name: string, a: Vector3, b: Vector3, t: number, colour: Color3): Part
	local len = (b - a).Magnitude
	local p = piece(parent, name, Vector3.new(t, t, math.max(len, 0.01)), colour)
	local mid = (a + b) / 2
	local off = if len > 1e-3 then CFrame.lookAt(mid, b) else CFrame.new(mid)
	wear(head, p, off)
	return p
end

--[[
	A ring round the head at height `y` (head space), `height` tall, `thick`
	proud of the surface, following the measured outline (`n` segments, each
	turned along the outline there). Returns the segments.
]]
function HeadFit.band(head: BasePart, parent: Instance, name: string, y: number, height: number, thick: number,
	colour: Color3, n: number?, withAccessories: boolean?): { Part }
	local count = n or 16
	local ring = HeadFit.ring(head, y, count, withAccessories)
	local pts = {}
	for i, e in ipairs(ring) do
		pts[i] = dirAt(e.a) * (e.r + thick / 2) + Vector3.new(0, y, 0)
	end
	local out = {}
	for i = 1, count do
		local prev = pts[(i - 2) % count + 1]
		local nxt = pts[i % count + 1]
		local tangent = nxt - prev
		local w = tangent.Magnitude / 2 * 1.12
		local p = piece(parent, name, Vector3.new(w, height, thick), colour)
		-- X along the outline, Z outward
		local outward = Vector3.new(pts[i].X, 0, pts[i].Z).Unit
		local right = tangent.Unit
		local off = CFrame.fromMatrix(pts[i], right, Vector3.yAxis)
		if off.ZVector:Dot(outward) < 0 then off = CFrame.fromMatrix(pts[i], -right, Vector3.yAxis) end
		wear(head, p, off)
		table.insert(out, p)
	end
	return out
end

-- where a forehead band goes: above the brow, below the crown of the head
function HeadFit.foreheadY(head: BasePart): (number, number)
	local L = HeadFit.landmarks(head)
	local span = L.topY - L.eyeY
	local height = math.clamp(span * 0.3, 0.12, 0.34)
	return L.eyeY + span * 0.5, height
end

--[[
	Sunglasses — OCT6 F3a (the owner's playtest, 2026-10-06, image 10): the
	round gold wire rims were "too circular — make them more mog". Now an
	angular wayfarer: two dark, slightly glossy trapezoid lenses (a straight
	wide top, the outer side running in toward the bottom), each in a THICK
	glossy black frame with a heavier brow bar that sweeps up at the outer
	corner, a thick straight bridge, gold studs at the hinges and a thin
	gold line along each brow (it is THE GLOW UP), and thick black arms that
	follow the side of the head back past the ear.

	Still fitted by measurement, as W4 / B8: sized from the head's measured
	width at eye level, the lens plane in front of the most forward point of
	the face behind each lens, never more than MAX_PROUD in front of the
	eye line.

	Pieces (all welded to the head, Weld + C0):
	  `nameLens`          the two lens blocks (X = thickness, Y = height,
	                      Z = width across the face)
	  `nameLens`.."Tip"   the wedge that makes each lens a trapezoid
	  `nameFrame`         the frame bars round each lens, the bridge, the arms
	  `nameFrame`.."Stud" / .."Trim"   the gold hinge studs and brow lines
	When the PropLibrary has the Blender wayfarer (`SWF_Wayfarer`, batch
	OCT6-F3a: SWF_RimR / SWF_RimL / SWF_LensR / SWF_LensL / SWF_Bridge), each
	piece is fitted to the box of the Parts it stands for and the Parts go
	invisible (they stay: they are what the tests measure).
	Returns { parts, lenses, rims (the frame bars), frame = the measurements }.
]]
local FRAME_BLACK = Color3.fromRGB(16, 16, 20)
HeadFit.SHADES_STYLE = "wayfarer"

-- a MeshPart out of a PropLibrary prop, fitted to `size` (head axes) and
-- worn at `off`; nil when the PropLibrary does not have it
local function fittedMesh(head: BasePart, parent: Instance, prop: string, partName: string, name: string,
	size: Vector3, off: CFrame, colour: Color3): BasePart?
	local tpl = PropMesh and PropMesh.template(prop)
	local src = tpl and tpl:FindFirstChild(partName, true)
	if not (src and src:IsA("BasePart")) then return nil end
	local holder = Instance.new("Model")
	local p = src:Clone()
	p.Parent = holder
	holder.WorldPivot = CFrame.new(p.Position)
	PropMesh.fit(holder, size)
	-- the template's own rotation (the importer's, if any) is kept
	local rot = holder.WorldPivot:ToObjectSpace(p.CFrame).Rotation
	p.Name = name
	p.Color = colour
	p.Anchored = false
	p.Massless = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = parent
	holder:Destroy()
	wear(head, p, off * rot)
	return p
end

-- a flat bar from a to b in a plane of constant Z (head space): `w` wide in
-- the plane, `d` deep, its ends run on by w/2 so corners close
local function flatBar(head: BasePart, parent: Instance, name: string, a: Vector3, b: Vector3, w: number, d: number,
	colour: Color3): Part
	local along = Vector3.new(b.X - a.X, b.Y - a.Y, 0)
	local len = along.Magnitude
	along = if len > 1e-4 then along / len else Vector3.xAxis
	local perp = Vector3.new(-along.Y, along.X, 0)
	local p = piece(parent, name, Vector3.new(len + w, w, d), colour)
	p.Reflectance = 0.1
	wear(head, p, CFrame.fromMatrix((a + b) / 2, along, perp))
	return p
end

function HeadFit.shades(head: BasePart, parent: Instance, nameLens: string?, nameFrame: string?): any
	local L = HeadFit.landmarks(head)
	local y = L.eyeY
	local N = 24
	local ring = HeadFit.ring(head, y, N, true)
	local function rAt(a: number): number
		local i = math.floor(((a % (2 * math.pi)) / (2 * math.pi)) * N + 0.5) % N + 1
		return ring[i].r
	end
	local rRight, rLeft = rAt(math.pi / 2), rAt(-math.pi / 2)
	local width = rRight + rLeft
	local cx = (rRight - rLeft) / 2
	local lensName = nameLens or "SHD_Lens"
	local frameName = nameFrame or "SHD_Frame"

	-- the wayfarer's proportions (lensW across, lensH tall)
	local lensW = math.clamp(width * 0.35, 0.3, 1.0)
	local lensH = lensW * 0.64
	local slant = lensW * 0.2                       -- the outer side runs in this much by the bottom
	local rim = math.max(0.05, lensW * 0.12)        -- THICK (the round rims were 0.07 x the lens)
	local brow = rim * 1.6                          -- the top bar, heavier still
	local lift = rim * 0.7                          -- the brow sweeps up at the outer corner
	local depth = math.max(0.06, rim * 0.9)
	local sep = math.clamp(width * 0.205, lensW / 2 + rim * 0.9, width * 0.3)   -- centre to each lens centre
	local lensT = 0.04

	-- in front of everything behind the lenses (a snout, a fur ruff, a nose)
	local xs, ys = {}, {}
	for _, k in ipairs({ -1, 1 }) do
		for _, f in ipairs({ -0.45, 0, 0.45 }) do table.insert(xs, cx + k * sep + f * lensW) end
	end
	for _, f in ipairs({ -0.4, 0, 0.4 }) do table.insert(ys, y + f * lensH) end
	local front = HeadFit.frontAt(head, xs, ys) or L.faceZ
	local z = front - 0.03 - depth / 2   -- the frame's back face clears the face
	-- B8: never more than MAX_PROUD in front of the eye line (a long snout
	-- pokes through under the bridge, which is how glasses sit on a snout)
	local eyeLine = HeadFit.frontAt(head, { cx - sep, cx + sep }, { y }, false) or L.faceZ
	local clamped = z < eyeLine - HeadFit.MAX_PROUD
	if clamped then z = eyeLine - HeadFit.MAX_PROUD end

	local parts, lenses, rims = {}, {}, {}
	local meshed = PropMesh ~= nil and PropMesh.has("SWF_Wayfarer")
	local fz = z - 0.012   -- the frame a hair in front of the lens: the lens sits inset
	for _, k in ipairs({ -1, 1 }) do
		local c = Vector3.new(cx + k * sep, y, z)
		-- a point in this lens's frame: u outward (away from the nose), v up
		local function at(u: number, v: number, zz: number?): Vector3
			return Vector3.new(c.X + k * u, c.Y + v, zz or fz)
		end
		-- the lens: a block from the inner side to where the outer side
		-- ends at the bottom, and a wedge for the slanted outer side
		local blockW = lensW - slant
		local lens = piece(parent, lensName, Vector3.new(lensT, lensH, blockW), LENS)
		lens.Reflectance = 0.12   -- glossy; 0.35 read as grey slabs in a bright office
		wear(head, lens, CFrame.new(at(-slant / 2, 0, z)) * CFrame.Angles(0, math.pi / 2, 0))
		local tip = Instance.new("WedgePart")
		tip.Name = lensName .. "Tip"
		tip.Size = Vector3.new(lensT, lensH, slant)
		tip.Color = LENS
		tip.Reflectance = 0.12
		tip.Material = Enum.Material.SmoothPlastic
		tip.Anchored = false
		tip.Massless = true
		tip.CanCollide = false
		tip.CanQuery = false
		tip.CanTouch = false
		tip.CastShadow = false
		tip.Parent = parent
		-- the wedge's right angle at the block's outer top corner, its slope
		-- down to the block's outer bottom: +Y down, +Z inward
		wear(head, tip, CFrame.fromMatrix(at(lensW / 2 - slant / 2, 0, z), Vector3.new(0, 0, -k), Vector3.new(0, -1, 0)))
		table.insert(parts, lens)
		table.insert(parts, tip)
		table.insert(lenses, lens)

		-- the frame: brow (heavy, swept up outside), outer side, bottom, inner side
		local TI, TO = at(-lensW / 2, lensH / 2 + brow * 0.25), at(lensW / 2, lensH / 2 + brow * 0.25 + lift)
		local BO, BI = at(lensW / 2 - slant, -lensH / 2), at(-lensW / 2, -lensH / 2)
		local bars = {
			flatBar(head, parent, frameName, TI, TO, brow, depth, FRAME_BLACK),
			flatBar(head, parent, frameName, at(lensW / 2, lensH / 2), BO, rim, depth, FRAME_BLACK),
			flatBar(head, parent, frameName, BO, BI, rim * 0.9, depth, FRAME_BLACK),
			flatBar(head, parent, frameName, BI, at(-lensW / 2, lensH / 2), rim, depth, FRAME_BLACK),
		}
		-- the gold: a thin line along the brow's front, a stud at the hinge
		local trimZ = fz - depth / 2 - 0.006
		local trim = flatBar(head, parent, frameName .. "Trim", at(-lensW / 2 + rim * 0.4, lensH / 2 + brow * 0.42, trimZ),
			at(lensW / 2 - rim * 0.2, lensH / 2 + brow * 0.42 + lift, trimZ), math.max(0.018, rim * 0.18), 0.012, GOLD)
		trim.Reflectance = 0.2
		local stud = piece(parent, frameName .. "Stud", Vector3.new(0.014, rim * 0.5, rim * 0.5), GOLD, Enum.PartType.Cylinder)
		stud.Reflectance = 0.25
		wear(head, stud, CFrame.new(at(lensW / 2 + rim * 0.05, lensH / 2 + lift * 0.6, trimZ)) * CFrame.Angles(0, math.pi / 2, 0))
		for _, b in ipairs(bars) do
			table.insert(parts, b)
			table.insert(rims, b)
		end
		table.insert(parts, trim)
		table.insert(parts, stud)

		-- the Blender wayfarer over the Parts, each piece fitted to the box
		-- of the Parts it stands for (u -W/2-rim/2 .. W/2+rim/2, v bottom of
		-- the bottom bar .. top of the brow)
		if meshed then
			local u0, u1 = -lensW / 2 - rim / 2, lensW / 2 + rim / 2
			local v0, v1 = -lensH / 2 - rim * 0.45, lensH / 2 + brow * 0.75 + lift
			local centre = at((u0 + u1) / 2, (v0 + v1) / 2)
			local side = if k > 0 then "R" else "L"
			local rimMesh = fittedMesh(head, parent, "SWF_Wayfarer", "SWF_Rim" .. side, frameName .. "Mesh",
				Vector3.new(u1 - u0, v1 - v0, depth), CFrame.new(centre), FRAME_BLACK)
			local lensMesh = fittedMesh(head, parent, "SWF_Wayfarer", "SWF_Lens" .. side, lensName .. "Mesh",
				Vector3.new(lensW, lensH, lensT), CFrame.new(at(0, 0, z)), LENS)
			if rimMesh then
				rimMesh.Reflectance = 0.1
				for _, b in ipairs(bars) do b.Transparency = 1 end
				table.insert(parts, rimMesh)
			end
			if lensMesh then
				lensMesh.Reflectance = 0.12
				lens.Transparency = 1
				tip.Transparency = 1
				table.insert(parts, lensMesh)
			end
		end
	end

	-- the bridge: one thick straight bar between the lenses' inner sides,
	-- a little above their centres
	local inner = sep - lensW / 2
	local by = y + lensH * 0.22
	local bridge = flatBar(head, parent, frameName, Vector3.new(cx - inner, by, fz), Vector3.new(cx + inner, by, fz),
		rim * 0.95, depth, FRAME_BLACK)
	table.insert(parts, bridge)
	if meshed then
		local m = fittedMesh(head, parent, "SWF_Wayfarer", "SWF_Bridge", frameName .. "Mesh",
			Vector3.new(inner * 2 + rim, rim * 0.95, depth), CFrame.new(cx, by, fz), FRAME_BLACK)
		if m then
			m.Reflectance = 0.1
			bridge.Transparency = 1
			table.insert(parts, m)
		end
	end

	-- the arms: from each hinge (the frame's outer top corner) round the
	-- measured side of the head (a little proud of it) to just behind the
	-- ear line. Thick, black.
	local ay = y + lensH / 2 + lift * 0.5
	for _, k in ipairs({ -1, 1 }) do
		local hinge = Vector3.new(cx + k * (sep + lensW / 2 + rim * 0.5), ay, fz)
		-- OCT6 LEAD: on a squarish head the hinge can sit inside the outline
		-- at its own angle (a 1.5-stud cube: 0.107 in), and the arm cut the
		-- corner. Start it on the outline, proud like the rest of the arm.
		do
			local ah = math.atan2(hinge.X, -hinge.Z)
			local r = Vector3.new(hinge.X, 0, hinge.Z).Magnitude
			local want = rAt(ah) + 0.04
			if r > 1e-3 and r < want then
				local s = want / r
				hinge = Vector3.new(hinge.X * s, ay, hinge.Z * s)
			end
		end
		local pts = { hinge }
		for _, deg in ipairs({ 40, 47, 55, 65, 75, 95, 108 }) do   -- OCT6 LEAD: 40-65 dense, so a square corner is followed, not cut
			local a = k * math.rad(deg)
			local p = dirAt(a) * (rAt(a) + 0.04)
			table.insert(pts, Vector3.new(p.X, ay, p.Z))
		end
		-- drop the contour points still in front of the hinge
		local kept = { pts[1] }
		for i = 2, #pts do
			if pts[i].Z > pts[1].Z + 0.02 then table.insert(kept, pts[i]) end
		end
		for i = 1, #kept - 1 do
			local arm = bar(head, parent, frameName, kept[i], kept[i + 1], rim * 0.75, FRAME_BLACK)
			arm.Reflectance = 0.1
			table.insert(parts, arm)
		end
	end
	return {
		parts = parts, lenses = lenses, rims = rims,
		frame = { style = "wayfarer", eyeY = y, topY = L.topY, width = width, lensW = lensW, lensH = lensH,
			lensD = lensW, slant = slant, rim = rim, sep = sep, z = z, front = front, cx = cx,
			eyeLine = eyeLine, clamped = clamped, meshed = meshed },
	}
end

--[[
	B9 (2026-10-04, L2): a helmet (the firefighters'), fitted like the EZ
	crown — not from head.Size. A half-ellipsoid dome whose rim sits on the
	measured outline a little above the brow (`seat`), centred and sized on
	that outline so every direction of it is inside the dome by GAP, and tall
	enough that the head never pokes through higher up (rings checked at
	three more heights); a brim (an elliptical disc, longer at the back) at
	the rim. Hair counts as head here (a helmet goes over it).

	    HeadFit.helmet(head, parent, { name?, brimName?, colour?, gap?, brimOut?, brimBack? })
	      -> { dome, brim, parts, fit = { seatY, cx, cz, ax, az, hy, gap, gaps = { per direction } },
	           surface = fn(upFrac, angle) -> head-space point on the dome }

	The returned `fit.gaps` are the dome's surface minus the head's outline at
	the seat, 16 directions: what the tests assert on.
]]
HeadFit.HELMET_GAP = 0.03
function HeadFit.helmet(head: BasePart, parent: Instance, opts: any?): any
	local o = opts or {}
	local gap = o.gap or HeadFit.HELMET_GAP
	local L = HeadFit.landmarks(head)
	local span = math.max(L.topY - L.eyeY, 0.2)
	local seatY = L.eyeY + span * 0.5
	local N = 16
	local ring = HeadFit.ring(head, seatY, N, true)
	local function rr(i: number): number return ring[(i % N) + 1].r end
	local rF, rR, rB, rL = rr(0), rr(N / 4), rr(N / 2), rr(3 * N / 4)
	local cx, cz = (rR - rL) / 2, (rB - rF) / 2
	local ax, az = (rR + rL) / 2, (rF + rB) / 2
	-- the outline's points, head space, at a height
	local function pts(rg: { any }): { Vector3 }
		local out = {}
		for _, e in ipairs(rg) do
			local d = dirAt(e.a)
			table.insert(out, Vector3.new(d.X * e.r, 0, d.Z * e.r))
		end
		return out
	end
	local function worst(list: { Vector3 }): number
		local w = 0
		for _, p in ipairs(list) do
			w = math.max(w, math.sqrt(((p.X - cx) / ax) ^ 2 + ((p.Z - cz) / az) ^ 2))
		end
		return w
	end
	-- every direction of the seat's outline inside the ellipse
	local s0 = worst(pts(ring))
	ax, az = ax * s0, az * s0
	-- tall enough: higher rings stay inside the narrowing dome
	local hy = span * 0.5 + 0.12
	for _, f in ipairs({ 0.3, 0.6, 0.85 }) do
		local y = seatY + (L.topY - seatY) * f
		local sk = worst(pts(HeadFit.ring(head, y, 12, true)))
		local dy = y - seatY
		if sk > 0.94 then
			ax, az = ax * sk / 0.94, az * sk / 0.94
			sk = 0.94
		end
		hy = math.max(hy, dy / math.sqrt(1 - sk * sk))
	end
	local AX, AZ, HY = ax + gap, az + gap, hy + gap
	local colour = o.colour or Color3.fromRGB(170, 24, 24)
	local dome = piece(parent, o.name or "HLM_Dome", Vector3.new(AX * 2, HY * 2, AZ * 2), colour)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = dome
	wear(head, dome, CFrame.new(cx, seatY, cz))
	-- the brim: an elliptical disc at the rim, further out at the back
	local out, back = o.brimOut or 0.22, o.brimBack or 0.45
	local D = math.max(AZ * 2 + out + back, (AX + out) * 2)
	local brim = piece(parent, o.brimName or "HLM_Brim", Vector3.new(0.08, D, D), colour, Enum.PartType.Cylinder)
	wear(head, brim, CFrame.new(cx, seatY - 0.03, cz + (back - out) / 2) * CFrame.Angles(0, 0, math.pi / 2))
	--[[
		The Blender helmet (batch 13, FIR_HelmetMesh: dome, comb, long back
		brim, shield holder and shield) when the server has it: its dome is
		scaled to the fitted ellipsoid (rim on the seat line, half-widths AX /
		AZ, height HY) and welded to the head; the Parts dome and brim stay as
		invisible carriers (they ARE the measured fit: tests read them).
		Its red parts take `colour`. Mapped through each part's own axes
		(PropMesh), so the import's rotation / X mirror do not matter.
	]]
	local mesh = nil
	if o.mesh ~= false and PropMesh and PropMesh.has and PropMesh.has(o.meshName or "FIR_HelmetMesh") then
		local okM, errM = pcall(function()
			local m = PropMesh.clone(o.meshName or "FIR_HelmetMesh", "FIR_HelmetDome", Vector3.zero)
			if not m then return end
			local d = PropMesh.part(m, "FIR_HelmetDome")
			-- the dome's extent on the pivot's axes (centre at the origin)
			local rel = m:GetPivot():ToObjectSpace(d.CFrame)
			local h = d.Size / 2
			local r, u, l = rel.RightVector, rel.UpVector, rel.LookVector
			local ext = Vector3.new(
				math.abs(r.X) * h.X + math.abs(u.X) * h.Y + math.abs(l.X) * h.Z,
				math.abs(r.Y) * h.X + math.abs(u.Y) * h.Y + math.abs(l.Y) * h.Z,
				math.abs(r.Z) * h.X + math.abs(u.Z) * h.Y + math.abs(l.Z) * h.Z)
			m.WorldPivot = CFrame.new(rel.Position - Vector3.new(0, ext.Y, 0))   -- the dome's rim, centre
			PropMesh.scale(m, Vector3.new(AX / ext.X, HY / (2 * ext.Y), AZ / ext.Z))
			for _, q in ipairs(PropMesh.parts(m)) do
				if q.Name == "FIR_HelmetDome" or q.Name == "FIR_HelmetComb" or q.Name == "FIR_HelmetBrim" then
					q.Color = colour
				end
				q.CastShadow = false
			end
			m:PivotTo(head.CFrame * CFrame.new(cx, seatY, cz))
			PropMesh.weld(m, head)
			m.Name = (o.name or "HLM_Dome") .. "Mesh"
			m.Parent = parent
			dome.Transparency = 1
			brim.Transparency = 1
			mesh = m
		end)
		if not okM then warn("[HeadFit] helmet mesh: " .. tostring(errM)) end
	end
	local gaps = {}
	for i = 0, N - 1 do
		local e = ring[i + 1]
		local d = dirAt(e.a)
		-- the dome's surface along this direction from the head's axis
		local lo, hi = 0, 10
		for _ = 1, 30 do
			local mid = (lo + hi) / 2
			local q = d * mid
			if ((q.X - cx) / AX) ^ 2 + ((q.Z - cz) / AZ) ^ 2 <= 1 then lo = mid else hi = mid end
		end
		gaps[i + 1] = lo - e.r
	end
	local function surface(upFrac: number, angle: number): Vector3
		local dy = HY * math.clamp(upFrac, 0, 0.999)
		local k = math.sqrt(1 - (dy / HY) ^ 2)
		local d = dirAt(angle)
		local lo, hi = 0, 10
		for _ = 1, 30 do
			local mid = (lo + hi) / 2
			local q = d * mid
			if ((q.X - cx) / (AX * k)) ^ 2 + ((q.Z - cz) / (AZ * k)) ^ 2 <= 1 then lo = mid else hi = mid end
		end
		return Vector3.new(0, seatY + dy, 0) + d * lo
	end
	return {
		dome = dome, brim = brim, parts = { dome, brim }, mesh = mesh,
		fit = { seatY = seatY, cx = cx, cz = cz, ax = AX, az = AZ, hy = HY, gap = gap, gaps = gaps },
		surface = surface,
	}
end

return HeadFit
