--!nonstrict
--[[
	PropMesh — Blender props in place of Parts placeholders (batch 12,
	2026-10-04). Every builder that used to assemble a prop out of Parts now
	asks here first, and keeps its Parts version as the fallback when the
	PropLibrary does not have the mesh (a place that was never imported, a
	test place, the client).

	Server only: the templates live in ServerStorage.PropLibrary. On the
	client every call returns nil, which means "use the Parts".

	Two ways in:

	  PropMesh.clone(name, ref, refAt)
	      A free-standing copy, every part anchored and inert, its WorldPivot
	      set so the template's reference point sits at `refAt` in the
	      pivot's frame. `ref` names a part (its Position — the centre of its
	      bounds — is the reference) or is nil (the template's own pivot, the
	      bottom-centre the importer gave it). That is how a mesh lands in
	      the frame the Parts builder used: e.g. the raccoon's RCN_Head is a
	      plain ellipsoid whose centre the Parts raccoon put at (0, 1.33,
	      -0.82). The copy is then moved to the origin, the frame every Parts
	      builder starts from.

	  PropMesh.attach(name, host, opts)
	      A copy welded onto an existing part (`host`) — the knife's blade,
	      the energy drink, VERA's ball, a stack of notes. The reference
	      (opts.ref, a part name, else the bounds centre) goes to
	      host.CFrame * (opts.at or identity). opts.fit scales the copy to a
	      box (Vector3, in the host's axes) first; opts.hide makes the host
	      invisible (its SurfaceGuis, prompts and physics all stay — that is
	      the point: the Parts logic keeps working, the mesh is the skin).
	      Welds are Welds with C0 (WeldConstraints record their offset
	      late), in the welded part; the copy's parts are unanchored,
	      massless, no collision / query / touch, so a skin never changes
	      how anything moves. The copy (a Model) is parented to the host.

	Trap (import_props.luau, trap 2): every imported MeshPart carries a
	baked -90 deg X rotation, so its Size.Y is the prop's depth. Nothing here
	reads a mesh's Size on world axes; fit() maps each part's own axes
	through its rotation.
]]

local RunService = game:GetService("RunService")

local PropMesh = {}

function PropMesh.template(name: string): Model?
	if not RunService:IsServer() then return nil end
	local ok, lib = pcall(function()
		return game:GetService("ServerStorage"):FindFirstChild("PropLibrary")
	end)
	if not ok or not lib then return nil end
	local t = lib:FindFirstChild(name)
	if t and t:IsA("Model") then return t end
	return nil
end

function PropMesh.has(name: string): boolean
	return PropMesh.template(name) ~= nil
end

local function parts(m: Instance): { BasePart }
	local out = {}
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then table.insert(out, d) end
	end
	return out
end
PropMesh.parts = parts

local function inert(p: BasePart)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
end

-- a copy, anchored and inert, pivot on the reference; nil if missing
local function copy(name: string, ref: string?): (Model?, Vector3?)
	local tpl = PropMesh.template(name)
	if not tpl then return nil, nil end
	local m = tpl:Clone()
	for _, p in ipairs(parts(m)) do
		p.Anchored = true
		inert(p)
	end
	local at: Vector3
	if ref then
		local r = m:FindFirstChild(ref, true)
		if not (r and r:IsA("BasePart")) then
			m:Destroy()
			warn("[PropMesh] " .. name .. " has no reference part " .. ref)
			return nil, nil
		end
		at = r.Position
	else
		at = tpl.WorldPivot.Position
	end
	m.WorldPivot = CFrame.new(at)
	m:SetAttribute("BSMesh", name)
	return m, at
end

--[[
	A free-standing copy whose pivot is the Parts builder's frame, at the
	origin. `refAt`: where the reference sits in that frame (default 0).
]]
function PropMesh.clone(name: string, ref: string?, refAt: Vector3?): Model?
	local m = copy(name, ref)
	if not m then return nil end
	m.WorldPivot = m.WorldPivot * CFrame.new(-(refAt or Vector3.zero))
	m:PivotTo(CFrame.new())
	return m
end

-- the bounds of `m`'s parts in its pivot's frame: (centre, size)
local function localBounds(m: Model): (Vector3, Vector3)
	local pv = m:GetPivot()
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, p in ipairs(parts(m)) do
		local rel = pv:ToObjectSpace(p.CFrame)
		local h = p.Size / 2
		local r, u, l = rel.RightVector, rel.UpVector, rel.LookVector
		local ext = Vector3.new(
			math.abs(r.X) * h.X + math.abs(u.X) * h.Y + math.abs(l.X) * h.Z,
			math.abs(r.Y) * h.X + math.abs(u.Y) * h.Y + math.abs(l.Y) * h.Z,
			math.abs(r.Z) * h.X + math.abs(u.Z) * h.Y + math.abs(l.Z) * h.Z)
		lo = lo:Min(rel.Position - ext)
		hi = hi:Max(rel.Position + ext)
	end
	return (lo + hi) / 2, hi - lo
end
PropMesh.localBounds = localBounds

--[[
	Scale `m` about its pivot by `s` per pivot axis (a Vector3, or a number
	for all three). Each part's size is scaled along its OWN axes by the
	factor of the pivot axis it lies along (the rotations here are all
	axis-aligned: the importer's -90 deg X and the designs' own).
]]
function PropMesh.scale(m: Model, s: Vector3 | number)
	local sv: Vector3 = if typeof(s) == "number" then Vector3.one * s else s :: Vector3
	local pv = m:GetPivot()
	for _, p in ipairs(parts(m)) do
		local rel = pv:ToObjectSpace(p.CFrame)
		local function f(v: Vector3): number
			return math.abs(v.X) * sv.X + math.abs(v.Y) * sv.Y + math.abs(v.Z) * sv.Z
		end
		p.Size = Vector3.new(p.Size.X * f(rel.RightVector), p.Size.Y * f(rel.UpVector), p.Size.Z * f(rel.LookVector))
		p.CFrame = pv * (CFrame.new(rel.Position * sv) * rel.Rotation)
	end
end

-- Scale `m` (about its pivot) so its bounds are `size`.
function PropMesh.fit(m: Model, size: Vector3)
	local _, have = localBounds(m)
	PropMesh.scale(m, Vector3.new(size.X / math.max(have.X, 1e-4), size.Y / math.max(have.Y, 1e-4),
		size.Z / math.max(have.Z, 1e-4)))
end

-- Weld every part of `m` (already where it should be) to `host`.
function PropMesh.weld(m: Model, host: BasePart)
	for _, p in ipairs(parts(m)) do
		p.Anchored = false
		p.Massless = true
		inert(p)
		local w = Instance.new("Weld")
		w.Name = "BS_MeshWeld"
		w.Part0 = host
		w.Part1 = p
		w.C0 = host.CFrame:ToObjectSpace(p.CFrame)
		w.Parent = p
	end
	m.Parent = host
end

function PropMesh.attach(name: string, host: BasePart, opts: any?): Model?
	local o = opts or {}
	local m = copy(name, o.ref)
	if not m then return nil end
	if not o.ref then
		-- the bounds centre
		local c = localBounds(m)
		m.WorldPivot = m.WorldPivot * CFrame.new(c)
	end
	if o.fit then PropMesh.fit(m, o.fit) end
	if o.scale then PropMesh.scale(m, o.scale) end
	m:PivotTo(host.CFrame * (o.at or CFrame.identity))
	if o.anchored then
		-- an anchored host moved by PivotTo with the rest of its model
		m.Parent = host
	else
		PropMesh.weld(m, host)
	end
	if o.hide then host.Transparency = 1 end
	return m
end

-- a part of a copy, by name (first match, any depth)
function PropMesh.part(m: Instance?, name: string): BasePart?
	local p = m and m:FindFirstChild(name, true)
	return if p and p:IsA("BasePart") then p else nil
end

-- Set one material on every part of `m` except those whose name contains
-- any of `except`.
function PropMesh.material(m: Instance, mat: Enum.Material, except: { string }?)
	for _, p in ipairs(parts(m)) do
		local skip = false
		for _, e in ipairs(except or {}) do
			if string.find(p.Name, e, 1, true) then skip = true break end
		end
		if not skip then p.Material = mat end
	end
end

return PropMesh
