--!strict
--[[
	Wardrobe — the thing that makes a cosmetic visible.

	Until this existed you could buy a cream double-breasted suit, the
	purchase survived a rejoin, and you looked exactly the same. Thirty items
	in `Config.COSMETICS`, `profile.equipped` persisted correctly by slot, and
	**nothing anywhere read it.**

	── THREE DELIVERY LANES, BECAUSE A SLOT IS NOT A PLACE ────────────
	`Save:equip` keys `profile.equipped` by the item's `kind`, one per kind.
	But a slot says what you chose, not where the thing goes, and the eight
	slots land in three completely different places:

	  WORN   `outfit` `accessory` `flair` `wrist` `neck`
	         An `Accessory` welded to the character, or BodyColors for a suit.
	         (`wrist` and `neck` since 2026-09-30: THE WATCH and THE ICE.)
	         Rebuilt on every spawn, because a character is a new model.

	  DESK   `desk` `shelf` `floor`
	         A prop at the trader station you are SITTING AT. There is no
	         player-to-desk assignment anywhere in this game and inventing one
	         would touch Party, Round and spawning — so the binding is the
	         chair: sit down and your things are there, stand up and they are
	         not. That is also the better read. It is your desk while you are
	         at it.

	  HELD   `tool`
	         Not this module's job. `Interactables` already builds and grants
	         tools; it just needed its ownership hook wired, which Main now
	         does.

	`stunt` has no delivery at all and is not handled here — those four items
	need a `SetPieces` scene and SetPieces belongs to the events lane
	(docs/HANDOFF_EVENTS.md). They are sold and they do nothing yet.

	── EVERYTHING IS BUILT FROM PARTS (seven desk props: Blender, batch 16) ─
	No cosmetic mesh has ever been uploaded for this project. Same position
	`Interactables` is in with the money gun and the cigar, and the same
	answer: build a readable silhouette from a handful of parts, keep each one
	under about six, and leave the swap to a mesh as a one-line change per
	item. `docs/ICON_BRIEF.md` covers the shop icons; these are the props.

	Colours come from `InteractDefs.COLOR`, which is the palette every other
	prop in the building already uses. A wardrobe with its own greens is how a
	floor stops looking like one room.

	── WIRING (Main owns all of it; this service requires nothing) ────
	    local wardrobe = Wardrobe.new()
	    wardrobe:setEquippedProvider(function(plr) return save:equippedOf(plr) end)
	    wardrobe:start()
	    save:onChanged(function(plr) wardrobe:apply(plr) end)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Defs = require(Shared:WaitForChild("InteractDefs"))
-- Same resolver the notification banners use, so the plate reads the display
-- name and not the raw username, like every other surface in the game.
local Names = require(Shared:WaitForChild("Names"))
-- THE RESKIN (2026-10-11, docs/RESKIN_2026-10-11.md): the humidor holds
-- chocolate cigars, the ice bucket a bottle of cider. Guarded.
local SafeProps: any = (function()
	local ok, mod = pcall(function() return require(Shared:WaitForChild("SafeProps", 5) :: ModuleScript) end)
	return if ok then mod else nil
end)()

local CLR = Defs.COLOR

-- PLACEHOLDERS (2026-10-14): THE SHADES on the body are HeadFit's wayfarer.
-- Guarded: no HeadFit, the template's blocks are worn as before.
local HeadFit: any = (function()
	local ok, mod = pcall(function() return require(Shared:WaitForChild("HeadFit", 5) :: ModuleScript) end)
	return if ok then mod else nil
end)()

--[[
	Blender batch 16 (2026-10-05): seven desk cosmetics are meshes when
	ServerStorage.PropLibrary has `WRD_<id>` (DESK_BULL, TROPHY, SUPERCAR,
	MODEL_YACHT, SAFE, OWN_ICE_BUCKET, FERN). The template is the mesh
	copy, bottom-centre on the origin like every Parts builder here, closed
	off by the same `finish`. No PropLibrary (a test place, the client):
	the Parts builder below, exactly as before.
]]
local PropMesh: any = (function()
	local ok, mod = pcall(function() return require(Shared:WaitForChild("PropMesh", 5) :: ModuleScript) end)
	return if ok then mod else nil
end)()
local MESH_MATERIAL: { { any } } = {
	{ "_Gold", Enum.Material.Metal, 0.45 }, { "_Trim", Enum.Material.Metal, 0.4 }, { "_Posts", Enum.Material.Metal, 0.45 },
	{ "_Plate", Enum.Material.Metal, 0.4 }, { "_Handles", Enum.Material.Metal, 0.45 }, { "_Rings", Enum.Material.Metal, 0.45 },
	{ "_Foil", Enum.Material.Foil }, { "_Cradle", Enum.Material.Metal, 0.4 }, { "_Mast", Enum.Material.Metal, 0.3 },
	{ "_Marble", Enum.Material.Marble }, { "_Stand", Enum.Material.Marble }, { "_Slate", Enum.Material.Slate },
	{ "_Step", Enum.Material.Slate }, { "_Body", Enum.Material.Metal, 0.1 }, { "_Door", Enum.Material.Metal, 0.1 },
	{ "_Fronds", Enum.Material.Grass }, { "_Tips", Enum.Material.Grass }, { "_Soil", Enum.Material.Ground },
	{ "_Bottle", Enum.Material.Glass, 0.2 },
	{ "_Rims", Enum.Material.Metal, 0.3 }, { "_Wing", Enum.Material.SmoothPlastic }, -- V8 supercar (no case)
	{ "_Tail", Enum.Material.SmoothPlastic }, { "_Canopy", Enum.Material.Glass, 0.15 },
	-- V8 batch 2
	{ "_TurfLight", Enum.Material.Grass }, { "_Turf", Enum.Material.Grass }, { "_Velvet", Enum.Material.Fabric },
	{ "_Cushions", Enum.Material.Fabric }, { "_Steel", Enum.Material.Metal, 0.3 }, { "_Pin", Enum.Material.Metal, 0.3 },
	{ "_Putter", Enum.Material.Metal, 0.3 }, { "_Keys", Enum.Material.Metal, 0.35 }, { "_Case", Enum.Material.Metal, 0.35 },
	{ "_Mods", Enum.Material.Metal, 0.3 }, { "_Box", Enum.Material.Wood }, { "_Lid", Enum.Material.Wood },
	{ "_Board", Enum.Material.Wood }, { "_Cedar", Enum.Material.Wood },
}
local function meshProp(id: string): Model?
	if not PropMesh then return nil end
	local m = PropMesh.clone("WRD_" .. id)
	if not m then return nil end
	m.Name = id
	for _, p in ipairs(PropMesh.parts(m)) do
		p.Anchored = false
		p.Massless = true
		if p.Material ~= Enum.Material.Glass and p.Material ~= Enum.Material.Neon then
			for _, r in ipairs(MESH_MATERIAL) do
				if string.find(p.Name, r[1], 1, true) then
					p.Material = r[2]
					if r[3] then p.Reflectance = r[3] end
					break
				end
			end
		end
	end
	-- THE RESKIN: WRD_OWN_HUMIDOR_Cigars / _Bands, WRD_OWN_ICE_BUCKET_Bottle / _Label
	if SafeProps then pcall(SafeProps.apply, m) end
	return m
end

local Wardrobe = {}
Wardrobe.__index = Wardrobe

--[[
	Where a desk-lane prop sits, relative to the station's `DSK_Top` part.

	── WHY DSK_Top AND NOT THE STATION ITSELF ─────────────────────────
	The obvious frame is `station:GetPivot()`, and it is wrong in a way that
	is invisible until you measure twice. `TraderStation_*` models have **no
	PrimaryPart**, so their pivot is derived from the BOUNDING BOX — and
	parenting a prop into the station grows that box and moves the pivot.

	Measured: with three props parented in, station 2's own pivot had shifted
	so far that `DSK_Top` read at rel (9.56, 0.12, 7.94) against the (0.79,
	0.06, 1.79) that the three clean stations all reported. Every prop placed
	after the first landed about 1.3 studs off, and re-placing them drifted
	them further each time.

	Worse, it is not only this service's problem: `Interactables` (DESK_FLIP)
	and `SetPieces` both read those same station pivots, so leaving props
	parented inside would have quietly moved the ground under two other
	systems. Hence both halves of the fix — frame off the anchored `DSK_Top`,
	and park the props in their own Workspace folder so the station model is
	never touched at all.

	Offsets measured against a clean station; all four are identical and
	DSK_Top carries no rotation of its own.

	  desk   the one clear patch on the top, right of the monitor
	  shelf  the back-left corner. "Behind you" in the shop copy is
	         aspirational: there is no shelf in the station and inventing wall
	         geometry is a Studio job, not a runtime one
	  floor  on the floor to the right of the desk
]]
local SPOT = {
	-- Y is the SURFACE. `finish` roots every prop at its own origin with its
	-- base at y=0, so the prop stands on this point rather than centring on it.
	desk  = CFrame.new(2.108, 0.125, 0.913),
	shelf = CFrame.new(-4.692, 0.125, 2.113) * CFrame.Angles(0, math.rad(18), 0),
	floor = CFrame.new(6.208, -3.035, 0.013) * CFrame.Angles(0, math.rad(-20), 0),
}

-- Props live here, never inside the station. See the note above.
local PROP_FOLDER = "BS_DeskProps"

-- wrist and neck (2026-09-30): the LARP wearables, slots of their own so they
-- can be worn with an `accessory`
local WORN_KINDS = { outfit = true, accessory = true, flair = true, wrist = true, neck = true,
	waist = true }   -- OCT6 OWNER: the Money Stacks Pile's slot
local DESK_KINDS = { desk = true, shelf = true, floor = true }

local TEMPLATE_FOLDER = "BS_Wardrobe"

-- PUTT (2026-10-15): THE PUTTING GREEN stays at the desk when its owner
-- stands up (anyone can putt on it; Services/Putt). It goes when the owner
-- sits at another desk, takes it off, or leaves, or when someone else sits
-- at that desk with a `floor` thing of their own. Config.INTERACT.PUTT.ENABLED
-- false: it is a desk prop like the rest again.
local function staysAtDesk(id: string): boolean
	if id ~= "PUTTING_GREEN" then return false end
	local P = (Config.INTERACT :: any).PUTT
	return P ~= nil and P.ENABLED ~= false
end
local TAG = "BSWardrobe"        -- every instance this service creates carries it

-- ─────────────────────────────────────────────────────────────────────
-- part helpers
-- ─────────────────────────────────────────────────────────────────────
local function part(parent: Instance, name: string, size: Vector3, colour: Color3, cf: CFrame?, shape: Enum.PartType?): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = colour
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then p.Shape = shape end
	p.CFrame = cf or CFrame.new()
	p.Parent = parent
	return p
end

local function shiny(p: BasePart, reflect: number?)
	p.Material = Enum.Material.Metal
	p.Reflectance = reflect or 0.25
end

local function glass(p: BasePart)
	p.Material = Enum.Material.Glass
	p.Transparency = 0.72
	p.Reflectance = 0.15
end

--[[
	Close a prop off: give it an explicit invisible root at the model's own
	ORIGIN, weld everything to it, anchor it.

	The first version used one of the visible parts as the PrimaryPart and it
	was wrong in two ways that only a measurement showed:

	  1. **A rotated part makes PivotTo destroy the rotation.** Several of
	     these props are built on a cylinder, and a cylinder's round axis is
	     X, so the base part carries a 90° roll. `Model:PivotTo(spot)` sets
	     the PrimaryPart's CFrame to `spot` outright — which threw that roll
	     away and laid the fern's pot on its side.
	  2. **A visible part's centre is not the model's base.** Placing by the
	     pot's centre buried it half-way into the desk.

	An origin root fixes both at once, for every prop, with no per-prop
	offsets to keep in step: every builder lays its parts out around (0,0,0)
	with the base at y=0, so `PivotTo(spot)` puts the base exactly on the
	surface, upright.
]]
local function finish(model: Model): Model
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(0.2, 0.2, 0.2)
	root.Transparency = 1
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.Massless = true
	root.CFrame = CFrame.new()
	root.Parent = model

	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d ~= root then
			local w = Instance.new("WeldConstraint")
			w.Part0 = root
			w.Part1 = d
			w.Parent = root
		end
	end
	model.PrimaryPart = root
	root.Anchored = true
	return model
end

-- ─────────────────────────────────────────────────────────────────────
-- WORN — accessories
--
-- An Accessory whose Handle contains an Attachment NAMED FOR a character
-- attachment is welded there automatically by Humanoid:AddAccessory, with the
-- two attachments aligned. So the Attachment's own CFrame is the offset, and
-- that is how a watch ends up on a forearm when this R15 rig has no wrist
-- attachment — it hangs off LeftGripAttachment and steps back up the arm.
--
-- Verified against the live rig, not assumed: Head has HatAttachment,
-- HairAttachment, FaceFrontAttachment and FaceCenterAttachment; UpperTorso
-- has NeckAttachment, BodyFrontAttachment, BodyBackAttachment and the two
-- collars; LowerTorso has the three waist points; hands have Grip. There is
-- NO LeftWristAttachment on this rig.
-- ─────────────────────────────────────────────────────────────────────
local function accessory(name: string, attachTo: string, offset: CFrame): (Accessory, BasePart)
	local acc = Instance.new("Accessory")
	acc.Name = name
	acc.AccessoryType = Enum.AccessoryType.Unknown

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.2, 0.2, 0.2)
	handle.Transparency = 1
	handle.CanCollide = false
	handle.CanQuery = false
	handle.CanTouch = false
	handle.Massless = true
	handle.Parent = acc

	local att = Instance.new("Attachment")
	att.Name = attachTo
	att.CFrame = offset
	att.Parent = handle

	return acc, handle
end

--[[
	Glue a decorative part onto an accessory's handle.

	A Weld with an explicit C0, NOT a WeldConstraint. Measured 2026-09-30: a
	WeldConstraint in a template records its offset when it ACTIVATES, which
	is when the clone is parented into the character — and the accessory's
	RigidConstraint only moves the handle to the body on the next physics
	step, after that. So every visible part stayed where the template was
	built and only the invisible handle went to the character: SHADES' lenses
	6.45 studs from the face, SUSPENDERS 5.68, WATCH 7.04. Every worn item in
	this file had been invisible-on-the-body since it was written. A Weld's C0
	is the offset, full stop, whenever it activates.

	And the Weld lives in the PART, not the Handle: with them under the
	Handle, Humanoid:AddAccessory deleted two of the five (SHADES' lenses
	fell to the floor; the bridge and arms stayed). Measured, not guessed;
	the engine's accessory code evidently clears some joints on the Handle.
]]
local function onHandle(handle: BasePart, name: string, size: Vector3, colour: Color3, cf: CFrame, shape: Enum.PartType?): BasePart
	local p = part(handle.Parent :: Instance, name, size, colour, nil, shape)
	p.CFrame = handle.CFrame * cf
	local w = Instance.new("Weld")
	w.Name = "BS_Fix"
	w.Part0 = handle
	w.Part1 = p
	w.C0 = cf
	w.Parent = p
	return p
end

--[[
	BLENDER 17 (2026-10-16): a mesh skin on a worn accessory
	(docs/BLENDER_BATCH_2026-10-16.md §3). The PropLibrary copy is placed
	with its `ref` part at `at` in the handle's frame, then its parts are
	moved into the accessory and welded with a BS_Fix Weld in the part (the
	onHandle way: AddAccessory clears joints on the Handle). The Parts stay
	(names, SurfaceGuis, tests) but go invisible. nil = no mesh: the Parts
	are worn, as before.
]]
local function skinWorn(acc: Accessory, h: BasePart, meshName: string, ref: string, at: CFrame): { [string]: BasePart }?
	if not PropMesh then return nil end
	local ok, m = pcall(PropMesh.attach, meshName, h, { ref = ref, at = at })
	if not (ok and m) then return nil end
	local out: { [string]: BasePart } = {}
	for _, p in ipairs(PropMesh.parts(m)) do
		local old = p:FindFirstChild("BS_MeshWeld")
		if old then old:Destroy() end
		p.Anchored = false
		p.Massless = true
		p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		p.CastShadow = false
		local w = Instance.new("Weld")
		w.Name = "BS_Fix"
		w.Part0 = h
		w.Part1 = p
		w.C0 = h.CFrame:ToObjectSpace(p.CFrame)
		w.Parent = p
		p.Parent = acc
		out[p.Name] = p
	end
	m:Destroy()
	for _, d in ipairs(acc:GetChildren()) do
		if d:IsA("BasePart") and d.Name ~= "Handle" and not out[d.Name] then
			d.Transparency = 1
			d.CastShadow = false
		end
	end
	acc:SetAttribute("BSMesh", meshName)
	return out
end

local function dress(p: BasePart?, colour: Color3, mat: Enum.Material, reflect: number?)
	if not p then return end
	p.Color = colour
	p.Material = mat
	p.Reflectance = reflect or 0
end

local WORN: { [string]: () -> Accessory } = {}

--[[
	PLACEHOLDERS (2026-10-14): THE SHADES are worn as the Blender wayfarer
	(SWF_Wayfarer, OCT6 F3a), fitted to the head that is actually there by
	shared/HeadFit, the same pair THE GLOW UP puts on. The five blocks below
	stay in the TEMPLATE only, as the shop card's fallback when there is no
	WRD_SHADES_DISPLAY; fitShades (after AddAccessory) throws them away on
	the body. No SWF_Wayfarer in PropLibrary: HeadFit's fitted Parts pair.
]]
WORN.SHADES = function()
	local acc, h = accessory("SHADES", "FaceFrontAttachment", CFrame.new(0, 0.06, -0.14))
	acc:SetAttribute("BSHeadFit", "shades")
	local l = onHandle(h, "LensL", Vector3.new(0.42, 0.26, 0.06), Color3.fromRGB(20, 22, 28), CFrame.new(-0.26, 0, 0))
	local r = onHandle(h, "LensR", Vector3.new(0.42, 0.26, 0.06), Color3.fromRGB(20, 22, 28), CFrame.new(0.26, 0, 0))
	l.Reflectance, r.Reflectance = 0.35, 0.35
	l.Material, r.Material = Enum.Material.Glass, Enum.Material.Glass
	shiny(onHandle(h, "Bridge", Vector3.new(0.16, 0.05, 0.05), CLR.gold, CFrame.new(0, 0.06, 0)), 0.45)
	shiny(onHandle(h, "ArmL", Vector3.new(0.05, 0.05, 0.46), CLR.gold, CFrame.new(-0.46, 0.04, 0.22)), 0.45)
	shiny(onHandle(h, "ArmR", Vector3.new(0.05, 0.05, 0.46), CLR.gold, CFrame.new(0.46, 0.04, 0.22)), 0.45)
	return acc
end

-- PLACEHOLDERS (2026-10-14): THE SLICKBACK is a real catalogue hair now, not
-- three SmoothPlastic blocks (on the owner it read as a dark block floating
-- over her head). Its id is ONE constant, Config.SLICKBACK_HAIR_ID (end of
-- ConfigLate), which puts `asset` on the row, so it rides the MARKET lane
-- below like the Money Stacks. There is deliberately no WORN.SLICKBACK: if the
-- hair cannot be fetched she wears nothing and _loadMarket warns once, never
-- a block. While it is worn her own hair is put away (stashHair, below).

--[[
	THE TWO WATCHES (rebuilt 2026-10-10, assets/blender/props/watches.py).

	Until now both hung off a GRIP attachment "and stepped back up the
	forearm" — measured on the owner's avatar they did not: the Obnoxious
	Watch was a block on the back of the hand and The Watch's dial pointed
	down past the fingers. And a fixed-size band cannot fit avatars whose
	forearms differ by a factor of two.

	So now: the mesh (PropLibrary.WCH_ObnoxiousWatch / WCH_TheWatch) is built
	in a WRIST FRAME — the bracelet ring's centre at the origin, the forearm
	along Y, the dial facing -Z — and the accessory's attachment matches no
	body attachment on purpose. After AddAccessory, fitWrist (below) welds
	the handle to the FOREARM at the wrist joint, measures that forearm with
	rays, stretches the bracelet round it and slides the head out onto the
	stretched ring, dial facing away from the body. Obnoxious on the left
	(accessory slot), The Watch on the right (wrist slot), so both can be
	worn. Falls back to parts in the same frame when the mesh is missing.
]]
local function wristWatch(id: string, meshName: string, side: string, metal: Color3, dial: Color3): Accessory
	local acc, h = accessory(id, "BS_" .. side .. "Wrist", CFrame.new())
	acc:SetAttribute("BSWrist", side)
	local lib = ServerStorage:FindFirstChild("PropLibrary")
	local src = lib and lib:FindFirstChild(meshName)
	if src and src:IsA("Model") then
		local m = src:Clone()
		m:PivotTo(h.CFrame)                 -- the pivot is the bracelet's centre (import_props PIVOTS)
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = false
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
				d.Massless = true
				if d.Name:sub(-8) == "Bracelet" then d:SetAttribute("BSBand", true) end
				if d.Reflectance > 0 or d.Name:find("Case") or d.Name:find("Bracelet") then
					d.Material = Enum.Material.Metal
				end
				local w = Instance.new("Weld")
				w.Name = "BS_Fix"
				w.Part0 = h
				w.Part1 = d
				w.C0 = h.CFrame:ToObjectSpace(d.CFrame)
				w.Parent = d
				d.Parent = acc
			end
		end
		m:Destroy()
	else
		local band = onHandle(h, "Bracelet", Vector3.new(1.11, 0.3, 1.11), metal, CFrame.new())
		shiny(band, 0.5)
		band:SetAttribute("BSBand", true)
		shiny(onHandle(h, "Case", Vector3.new(0.6, 0.6, 0.16), metal, CFrame.new(0, 0, -0.6)), 0.6)
		onHandle(h, "Dial", Vector3.new(0.46, 0.46, 0.02), dial, CFrame.new(0, 0, -0.69)).Material = Enum.Material.SmoothPlastic
	end
	return acc
end

WORN.WATCH = function()
	-- the Obnoxious Watch: all gold, fluted bezel, green dial
	return wristWatch("WATCH", "WCH_ObnoxiousWatch", "Left", CLR.gold, Color3.fromRGB(10, 74, 46))
end

-- THE WATCH (wrist slot): "It is on loan. The shop has your passport."
-- Platinum, a bezel of stones, a blue dial.
WORN.THE_WATCH = function()
	return wristWatch("THE_WATCH", "WCH_TheWatch", "Right", Color3.fromRGB(209, 213, 219), Color3.fromRGB(18, 42, 107))
end

--[[
	Put a wristWatch on its forearm and fit it (see the block above).

	The forearm is measured with rays, not read off its Size: a MeshPart's
	box is much bigger than the arm inside it (the owner's LowerArm is a
	1.06 x 1.30 box round a ~0.7 x 0.8 wrist, measured 2026-10-10). Rays
	from four sides at three heights across the band, against that one part
	only; the band clears the widest of them. The weld is to the forearm,
	not the hand, so the watch stays put when the wrist bends.
]]
local WRIST_CLEAR = 0.03       -- studs between the skin and the inside of the band
local WRIST_MIN, WRIST_MAX = 0.22, 0.75   -- inner half-width clamps (a probe that misses never makes a hula hoop)
local BAND_THICK = 0.055       -- the bracelet's thickness (watches.py T)

local function axisExtents(cf: CFrame, size: Vector3): Vector3
	local h = size * 0.5
	local x, y, z = cf.XVector, cf.YVector, cf.ZVector
	return Vector3.new(
		math.abs(x.X) * h.X + math.abs(y.X) * h.Y + math.abs(z.X) * h.Z,
		math.abs(x.Y) * h.X + math.abs(y.Y) * h.Y + math.abs(z.Y) * h.Z,
		math.abs(x.Z) * h.X + math.abs(y.Z) * h.Y + math.abs(z.Z) * h.Z)
end

local function fitWrist(acc: Accessory, char: Model, side: string): boolean
	local h = acc:FindFirstChild("Handle") :: BasePart?
	local arm = (char:FindFirstChild(side .. "LowerArm") or char:FindFirstChild(side .. " Arm")) :: BasePart?
	if not (h and arm) then return false end

	-- the band, and its nominal half-extents in the handle's frame
	local band: BasePart?, bandWeld: Weld?
	for _, d in ipairs(acc:GetDescendants()) do
		if d:IsA("BasePart") and d:GetAttribute("BSBand") then
			band = d
			bandWeld = d:FindFirstChild("BS_Fix") :: Weld?
		end
	end
	if not (band and bandWeld) then return false end
	local nominal = axisExtents(bandWeld.C0, band.Size)

	-- the wrist joint in the forearm's frame (R6: a quarter-stud up from the end)
	local wrist = arm:FindFirstChild(side .. "WristRigAttachment") :: Attachment?
	local joint = if wrist then wrist.CFrame.Position else Vector3.new(0, -arm.Size.Y / 2 + 0.25, 0)
	local yMid = joint.Y + nominal.Y + 0.02          -- the band's bottom edge just above the joint

	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { arm }
	local reach = { px = -math.huge, nx = -math.huge, pz = -math.huge, nz = -math.huge }
	local hits = 0
	for _, dy in ipairs({ -nominal.Y, 0, nominal.Y }) do
		local c = Vector3.new(joint.X, yMid + dy, joint.Z)
		for key, dir in pairs({ px = Vector3.xAxis, nx = -Vector3.xAxis, pz = Vector3.zAxis, nz = -Vector3.zAxis }) do
			local from = arm.CFrame:PointToWorldSpace(c + dir * 3)
			local hit = workspace:Raycast(from, arm.CFrame:VectorToWorldSpace(-dir * 6), rp)
			if hit then
				reach[key] = math.max(reach[key], arm.CFrame:PointToObjectSpace(hit.Position):Dot(dir) - c:Dot(dir))
				hits += 1
			end
		end
	end
	for key, v in pairs(reach) do
		if v == -math.huge then reach[key] = 0.33 end   -- a side no ray found: a typical wrist
	end
	local cx = joint.X + (reach.px - reach.nx) / 2
	local cz = joint.Z + (reach.pz - reach.nz) / 2
	local hx = math.clamp((reach.px + reach.nx) / 2 + WRIST_CLEAR, WRIST_MIN, WRIST_MAX)
	local hz = math.clamp((reach.pz + reach.nz) / 2 + WRIST_CLEAR, WRIST_MIN, WRIST_MAX)

	-- the handle's frame on the forearm: yaw so the dial (-Z) points away
	-- from the body (Left: arm -X, Right: arm +X). Then the handle's X is
	-- the arm's Z and its Z the arm's X.
	local yaw = if side == "Left" then math.pi / 2 else -math.pi / 2
	local wantX, wantZ = hz + BAND_THICK, hx + BAND_THICK   -- outer half-extents in the handle's frame

	-- stretch the band: each of its own axes takes the handle axis it lies along
	local c0 = bandWeld.C0
	local s = band.Size
	local function want(axis: Vector3, cur: number): number
		local ax, az = math.abs(axis.X), math.abs(axis.Z)
		if ax > 0.9 then return cur * wantX / nominal.X end
		if az > 0.9 then return cur * wantZ / nominal.Z end
		return cur
	end
	band.Size = Vector3.new(want(c0.XVector, s.X), want(c0.YVector, s.Y), want(c0.ZVector, s.Z))

	-- slide the head out (or in) onto the stretched ring
	local shift = wantZ - nominal.Z
	for _, d in ipairs(acc:GetDescendants()) do
		if d:IsA("Weld") and d.Name == "BS_Fix" and d.Part1 ~= band then
			d.C0 = CFrame.new(0, 0, -shift) * d.C0
		end
	end

	-- AddAccessory found no matching attachment and may have welded the
	-- handle to the head; replace that with the forearm
	for _, j in ipairs(h:GetChildren()) do
		if j:IsA("JointInstance") or j:IsA("RigidConstraint") or j:IsA("WeldConstraint") then j:Destroy() end
	end
	for _, j in ipairs(char:GetDescendants()) do
		-- (not the watch's own BS_Fix welds, which hold its parts to the handle)
		if j:IsA("JointInstance") and j.Name ~= "BS_Fix" and (j.Part0 == h or j.Part1 == h) then j:Destroy() end
	end
	local w = Instance.new("Weld")
	w.Name = "BS_WristWeld"
	w.Part0 = arm
	w.Part1 = h
	w.C0 = CFrame.new(cx, yMid, cz) * CFrame.Angles(0, yaw, 0)
	w.Parent = h
	acc:SetAttribute("BSWristFit", string.format("%d rays, wrist %.2f x %.2f", hits, hx * 2, hz * 2))
	return true
end

--[[
	PLACEHOLDERS (2026-10-14): put THE SHADES on as the fitted wayfarer
	(see WORN.SHADES). The pieces are welded to the HEAD (Weld + C0, HeadFit's
	way) but parented into the accessory, so clearWorn takes them off with it.
	The template's blocks go only once the fitted pair is on.
]]
local function fitShades(acc: Accessory, char: Model): boolean
	local head = char:FindFirstChild("Head") :: BasePart?
	if not (HeadFit and head and head:IsA("BasePart")) then return false end
	local fit = HeadFit.shades(head, acc, "SHD_Lens", "SHD_Frame")
	if not (fit and fit.parts and #fit.parts > 0) then return false end
	local keep: { [Instance]: boolean } = {}
	for _, p in ipairs(fit.parts) do keep[p] = true end
	for _, d in ipairs(acc:GetChildren()) do
		if d:IsA("BasePart") and d.Name ~= "Handle" and not keep[d] and d:FindFirstChild("BS_Fix") then
			d:Destroy()
		end
	end
	acc:SetAttribute("BSShadesFit", if fit.frame and fit.frame.meshed then "wayfarer mesh" else "wayfarer parts")
	return true
end

--[[
	BLENDER 17 (2026-10-16): fit a chest mesh (the suit fronts, the
	suspenders, the lanyard, THE ICE) to the torso that is actually there.

	The meshes are authored on the R15 block (front face 0.5 in front of
	NeckAttachment, top at its height; BodyFront on the front face, the top
	0.8 above it). Measured on bodies 10-16, that is right for the default
	block rig's front and badly wrong for a shaped torso: on the owner's
	avatar NeckAttachment sits 0.1 BEHIND the torso's centre and the
	chest stands 0.86 forward, so every neck piece was 0.2-0.46 inside the
	chest, and the suspenders' shoulder bend floated 0.3 over her shoulders.
	On the default R15, BodyFront is 0.21 below the centre, so the bend was
	0.26 inside the shoulders.

	So: the mesh's own back surface (where it faces the chest) and underside
	(where it lies over the shoulders) are sampled once per mesh with rays on
	an anchored copy; the torso's front and top are measured with rays; and
	the piece is tilted about its top-front edge (the way a jacket hangs off
	a chest) and moved so the nearest sample sits CHEST_TUNE.clear off the
	surface: never inside. A neck piece may also sit higher than its contact
	(a collar stays round the neck rather than sliding down a rounded chest),
	at a cost per stud it moves. The placement with the smallest mean gap +
	cost wins, cached per torso shape. Applied to every BS_Fix weld (the
	invisible Parts too, so the lanyard's Engraving follows its card). Rigid:
	on a rounded torso the edges stand off.
]]
local CHEST_FIT: { [string]: { front: number, top: number, free: boolean? } } = {
	SUT_SuitFront = { front = -0.5, top = 0 },
	SUT_ZipFront = { front = -0.5, top = 0 },
	LAN_Lanyard = { front = -0.5, top = 0 },
	ICE_Chain = { front = -0.5, top = 0 },
	-- the braces sit on the shoulders wherever those are
	SPD_Suspenders = { front = 0, top = 0.8, free = true },
}
local CHEST_TUNE = {
	clear = 0.012,                         -- studs between a mesh and the body
	tilts = { 0, 6, 12, 18, 24 },          -- degrees about the top-front edge
	floors = { -0.45, -0.3, -0.15, 0 },    -- a neck piece's lowest dy tried
	dyMin = -0.45, dyMax = 0.45, dzMin = -0.7, dzMax = 0.4,
	dyCost = 1,                            -- score per stud a neck piece moves up or down
	maxFront = 40, maxTop = 24,            -- samples used per fit
}
local chestSamples: { [string]: any } = {}
local chestCache: { [string]: any } = {}
local chestCacheN = 0

-- every k-th item, at most n
local function thin(list: { Vector3 }, n: number): { Vector3 }
	if #list <= n then return list end
	local out = {}
	local step = #list / n
	for i = 1, n do table.insert(out, list[math.floor((i - 1) * step) + 1]) end
	return out
end

-- the mesh's back (chest contact) and underside (shoulder contact) points,
-- in the handle's frame
local function meshSamples(acc: Accessory, meshName: string, spec: { front: number, top: number }): any
	if chestSamples[meshName] then return chestSamples[meshName] end
	local far = CFrame.new(0, 4000, 0)
	local temp = Instance.new("Model")
	temp.Name = "_BS_ChestSample"
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, d in ipairs(acc:GetChildren()) do
		local w = d:IsA("BasePart") and d.Name ~= "Handle" and d.Transparency < 1 and d:FindFirstChild("BS_Fix")
		if w and w:IsA("Weld") then
			local c = (d :: BasePart):Clone()
			c:ClearAllChildren()
			c.Anchored = true
			c.CanCollide, c.CanTouch, c.CanQuery = false, false, true
			c.Transparency = 1
			c.CFrame = far * w.C0
			c.Parent = temp
			local e = axisExtents(w.C0, c.Size)
			lo = lo:Min(w.C0.Position - e)
			hi = hi:Max(w.C0.Position + e)
		end
	end
	temp.Parent = workspace
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { temp }
	local front, top = {}, {}
	for i = 0, 8 do
		local x = lo.X + (hi.X - lo.X) * (i + 0.5) / 9
		for j = 0, 10 do
			local y = lo.Y + (hi.Y - lo.Y) * (j + 0.5) / 11
			local hit = workspace:Raycast(far:PointToWorldSpace(Vector3.new(x, y, hi.Z + 1)),
				far:VectorToWorldSpace(Vector3.new(0, 0, lo.Z - hi.Z - 2)), rp)
			local q = hit and far:PointToObjectSpace(hit.Position)
			if q and q.Z <= spec.front + 0.12 then table.insert(front, q) end
		end
		for k = 0, 6 do
			local z = lo.Z + (hi.Z - lo.Z) * (k + 0.5) / 7
			local hit = workspace:Raycast(far:PointToWorldSpace(Vector3.new(x, lo.Y - 1, z)),
				far:VectorToWorldSpace(Vector3.new(0, hi.Y - lo.Y + 2, 0)), rp)
			local q = hit and far:PointToObjectSpace(hit.Position)
			if q and q.Y >= spec.top - 0.15 then table.insert(top, q) end
		end
	end
	temp:Destroy()
	local out = { front = thin(front, CHEST_TUNE.maxFront), top = thin(top, CHEST_TUNE.maxTop) }
	chestSamples[meshName] = out
	return out
end

local function fitChest(acc: Accessory, char: Model): boolean
	local meshName = acc:GetAttribute("BSMesh")
	local spec = if typeof(meshName) == "string" then CHEST_FIT[meshName] else nil
	if not spec then return false end
	local torso = (char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")) :: BasePart?
	local h = acc:FindFirstChild("Handle") :: BasePart?
	local accAtt = h and h:FindFirstChildWhichIsA("Attachment")
	local bodyAtt = torso and accAtt and torso:FindFirstChild(accAtt.Name)
	if not (torso and h and accAtt and bodyAtt and bodyAtt:IsA("Attachment")) then return false end
	local S = meshSamples(acc, meshName :: string, spec)
	if #S.front < 4 then return false end
	local T = CHEST_TUNE
	-- the handle's frame in the torso's
	local H = bodyAtt.CFrame * accAtt.CFrame:Inverse()
	local key = table.concat({ meshName :: string, tostring(torso.Size), tostring(H),
		if torso:IsA("MeshPart") then torso.MeshId else "part" }, "|")
	local best = chestCache[key]
	if not best then
		local tcf = torso.CFrame
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Include
		rp.FilterDescendantsInstances = { torso }
		local function frontZ(x: number, y: number): number?
			local hit = workspace:Raycast(tcf:PointToWorldSpace(Vector3.new(x, y, -4)), tcf:VectorToWorldSpace(Vector3.new(0, 0, 8)), rp)
			return hit and tcf:PointToObjectSpace(hit.Position).Z
		end
		local function topY(x: number, z: number): number?
			local hit = workspace:Raycast(tcf:PointToWorldSpace(Vector3.new(x, 4, z)), tcf:VectorToWorldSpace(Vector3.new(0, -8, 0)), rp)
			return hit and tcf:PointToObjectSpace(hit.Position).Y
		end
		-- dz so the nearest chest sample is `clear` off; nil = no sample over the torso
		local function solveZ(M: CFrame): number?
			local need = math.huge
			for _, q in ipairs(S.front) do
				local p = M * q
				local f = frontZ(p.X, p.Y)
				if f then need = math.min(need, f - T.clear - p.Z) end
			end
			return if need < math.huge then need else nil
		end
		local function solveY(M: CFrame): number?
			local need = -math.huge
			for _, q in ipairs(S.top) do
				local p = M * q
				local t = topY(p.X, p.Z)
				if t then need = math.max(need, t + T.clear - p.Y) end
			end
			return if need > -math.huge then need else nil
		end
		local pivot = Vector3.new(0, spec.top, spec.front)
		local floors = if spec.free then { T.dyMin } else T.floors
		for _, deg in ipairs(T.tilts) do
			local R = CFrame.new(pivot) * CFrame.Angles(math.rad(deg), 0, 0) * CFrame.new(-pivot)
			for _, floor in ipairs(floors) do
				local dy, dz = math.max(0, floor), 0
				local ok = false
				for _ = 1, 3 do
					local nz = solveZ(CFrame.new(0, dy, dz) * H * R)
					if not nz then break end
					ok = true
					dz = math.clamp(dz + nz, T.dzMin, T.dzMax)
					local ny = solveY(CFrame.new(0, dy, dz) * H * R)
					if ny then dy = math.clamp(math.max(dy + ny, floor), T.dyMin, T.dyMax) end
				end
				if ok then
					-- never inside the chest after the last shoulder move
					local nz = solveZ(CFrame.new(0, dy, dz) * H * R)
					if nz and nz < 0 then dz = math.clamp(dz + nz, T.dzMin, T.dzMax) end
					local M = CFrame.new(0, dy, dz) * H * R
					local gapF, nF, minF = 0, 0, math.huge
					for _, q in ipairs(S.front) do
						local p = M * q
						local f = frontZ(p.X, p.Y)
						if f then
							gapF += math.min(f - p.Z, 0.5)
							minF = math.min(minF, f - p.Z)
							nF += 1
						end
					end
					local gapT, nT, minT = 0, 0, math.huge
					for _, q in ipairs(S.top) do
						local p = M * q
						local t = topY(p.X, p.Z)
						if t then
							gapT += math.clamp(p.Y - t, -0.5, 0.5)
							minT = math.min(minT, p.Y - t)
							nT += 1
						end
					end
					gapF = gapF / math.max(nF, 1)
					gapT = if nT > 0 then gapT / nT else 0
					local score = gapF + gapT + (if spec.free then 0 else T.dyCost * math.abs(dy))
					if not best or score < best.score - 0.002 then
						best = { score = score, deg = deg, dy = dy, dz = dz, gapF = gapF, gapT = gapT,
							minF = minF, minT = if nT > 0 then minT else 0, R = R }
					end
				end
			end
		end
		if not best then return false end
		chestCacheN += 1
		if chestCacheN > 200 then
			chestCache, chestCacheN = {}, 0
		end
		chestCache[key] = best
	end
	-- move every piece: C0' = H^-1 * T(dy, dz) * H * R * C0
	local X = H:Inverse() * CFrame.new(0, best.dy, best.dz) * H * best.R
	for _, d in ipairs(acc:GetDescendants()) do
		if d:IsA("Weld") and d.Name == "BS_Fix" and d.Part0 == h then
			d.C0 = X * d.C0
		end
	end
	acc:SetAttribute("BSChestFit", string.format("tilt %d, dy %.2f, dz %.2f, chest gap min %.3f avg %.3f, shoulder gap min %.3f avg %.3f",
		best.deg, best.dy, best.dz, best.minF, best.gapF, best.minT, best.gapT))
	return true
end
-- (the tests and the body probe call it on a rig that is not a player;
-- CHEST_TUNE is live, chestReset() drops the cached fits after a change)
Wardrobe.fitChest = fitChest
Wardrobe.CHEST_TUNE = CHEST_TUNE
function Wardrobe.chestReset()
	chestCache, chestCacheN = {}, 0
	table.clear(chestSamples)
end

--[[
	THE ICE (neck slot): "Iced out. The ice is acrylic." Fifteen clear stones
	in a U across the chest from the collar, and a bigger one hanging at the
	bottom, off NeckAttachment (UpperTorso's, at the top of the chest). Glass,
	a little blue, very reflective. Acrylic is not cheap to model either.
]]
local ICE = Color3.fromRGB(222, 236, 255)

WORN.THE_ICE = function()
	local acc, h = accessory("THE_ICE", "NeckAttachment", CFrame.new())
	local n = 15
	for i = 0, n - 1 do
		local f = i / (n - 1) * 2 - 1                        -- -1 .. 1 across
		local x = f * 0.46
		local y = -0.08 - 0.5 * (1 - f * f)                 -- dips down the chest
		local z = -0.5 - 0.06 * (1 - f * f)                 -- and sits on it
		local stone = onHandle(h, "Stone", Vector3.new(0.13, 0.13, 0.13), ICE,
			CFrame.new(x, y, z) * CFrame.Angles(0, 0, math.rad(45)))
		stone.Material = Enum.Material.Glass
		stone.Transparency = 0.15
		stone.Reflectance = 0.55
	end
	local pendant = onHandle(h, "Pendant", Vector3.new(0.34, 0.34, 0.1), ICE,
		CFrame.new(0, -0.8, -0.58) * CFrame.Angles(0, 0, math.rad(45)))
	pendant.Material = Enum.Material.Glass
	pendant.Transparency = 0.1
	pendant.Reflectance = 0.6
	-- BLENDER 17 (2026-10-16): the acrylic tennis chain and the $ pendant
	local m = skinWorn(acc, h, "ICE_Chain", "ICE_Pendant", CFrame.new(0, -0.9, -0.585))
	if m then
		dress(m.ICE_Chain, CLR.gold, Enum.Material.Metal, 0.45)
		dress(m.ICE_Pendant, CLR.gold, Enum.Material.Metal, 0.45)
		dress(m.ICE_Stones, ICE, Enum.Material.Glass, 0.55)
		if m.ICE_Stones then m.ICE_Stones.Transparency = 0.15 end
		dress(m.ICE_Socket, Color3.fromRGB(20, 22, 28), Enum.Material.SmoothPlastic)
	end
	return acc
end

WORN.SUSPENDERS = function()
	local acc, h = accessory("SUSPENDERS", "BodyFrontAttachment", CFrame.new(0, 0, -0.08))
	for _, x in ipairs({ -0.34, 0.34 }) do
		local strap = onHandle(h, "Strap", Vector3.new(0.26, 1.60, 0.08), CLR.red, CFrame.new(x, 0.10, 0))
		strap.Material = Enum.Material.Fabric
		shiny(onHandle(h, "Clip", Vector3.new(0.24, 0.12, 0.10), CLR.brass, CFrame.new(x, -0.66, 0)), 0.4)
	end
	-- BLENDER 17 (2026-10-16): braces over the shoulders, brass slides and clips
	local m = skinWorn(acc, h, "SPD_Suspenders", "SPD_Straps", CFrame.new(0, 0.065, 0.127))
	if m then
		-- authored for an identity offset (§3.0); the BS_Fix C0s are
		-- handle-relative, so they need no change
		(h:FindFirstChildWhichIsA("Attachment") :: Attachment).CFrame = CFrame.new()
		dress(m.SPD_Straps, CLR.red, Enum.Material.Fabric)
		dress(m.SPD_Brass, CLR.brass, Enum.Material.Metal, 0.4)
	end
	return acc
end

--[[
	The nameplate.

	A physical brass or gold plate floating above the head with your display
	name engraved on it. Above the head rather than on the desk, which is what
	the shop copy originally implied, for two reasons: there is no
	player-to-desk assignment to hang it off, and a nameplate is only flair if
	other people can read it from across the floor.

	`Names.display` is the same resolver the notification banners use, so the
	plate says the display name and not the raw username like everything else does.
]]
local function nameplate(id: string, metal: Color3, reflect: number): (Accessory, BasePart)
	local acc, h = accessory(id, "HatAttachment", CFrame.new(0, -1.25, 0))
	local plate = onHandle(h, "Plate", Vector3.new(2.60, 0.52, 0.16), metal, CFrame.new())
	shiny(plate, reflect)
	local wedge = onHandle(h, "Base", Vector3.new(2.60, 0.14, 0.42), metal, CFrame.new(0, -0.31, 0))
	shiny(wedge, reflect)

	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local gui = Instance.new("SurfaceGui")
		gui.Name = "Engraving"
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 64
		gui.AlwaysOnTop = false
		gui.Parent = plate

		local t = Instance.new("TextLabel")
		t.Name = "Name"
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 1)
		t.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
		t.TextColor3 = Color3.fromRGB(28, 22, 6)
		t.Text = "—"
		-- TextWrapped BEFORE TextScaled. The other order silently clears
		-- TextScaled and this place's default TextSize is 8. See Theme's note.
		t.TextWrapped = false
		t.TextScaled = true
		t.Parent = gui
	end
	-- BLENDER 17 (2026-10-16): the framed plate on its stepped foot; the
	-- Engravings stay on the invisible Parts plate, in front of NPL_Face
	local m = skinWorn(acc, h, "NPL_Nameplate", "NPL_Face", CFrame.new())
	if m then
		dress(m.NPL_Face, metal, Enum.Material.Metal, reflect)
		dress(m.NPL_Plate, metal, Enum.Material.Metal, reflect)
		if id == "NAMEPLATE_BRASS" then
			dress(m.NPL_Base, Color3.fromRGB(93, 46, 28), Enum.Material.Wood)
		else
			dress(m.NPL_Base, Color3.fromRGB(20, 20, 22), Enum.Material.SmoothPlastic)
		end
	end
	return acc, plate
end

WORN.NAMEPLATE_GOLD  = function() return (nameplate("NAMEPLATE_GOLD", CLR.gold, 0.55)) end
WORN.NAMEPLATE_BRASS = function() return (nameplate("NAMEPLATE_BRASS", CLR.brass, 0.3)) end

--[[
	The suits.

	Two halves, because Roblox has no way to dress a character without an
	uploaded Shirt and Pants asset:

	  1. BodyColors on the torso, arms and legs. This is what actually reads
	     as "wearing a suit" at floor distance.
	  2. A lapel-and-tie piece on NeckAttachment, which is what stops it
	     reading as "painted".

	When a real Shirt/Pants pair is uploaded this becomes two asset ids and
	the accessory can stay. Recorded in ISSUES.
]]
--[[
	L3a (2026-10-04): THE WARDROBE pass's four suits (Config.PASS_COSMETICS),
	built exactly the way SUIT_NAVY is — BodyColors plus the lapel piece — so
	A11's real Shirt/Pants swap is the same two ids per suit. Two optional
	fields for what a suit that should not be worn to work needs:
	  lapelMat   the lapel's material (velvet reads as Fabric, lamé as Foil)
	  zip        no tie or knot: a thin strip down the front instead (the
	             tracksuit's zip, the pyjamas' piping)
]]
local SUITS = {
	SUIT_NAVY  = { cloth = CLR.navy,  shirt = CLR.white, tie = CLR.red },
	SUIT_CREAM = { cloth = CLR.cream, shirt = CLR.white, tie = CLR.navy },
	SUIT_VELVET  = { cloth = Color3.fromRGB(104, 22, 40), shirt = Color3.fromRGB(22, 22, 26),
		tie = CLR.gold, lapelMat = Enum.Material.Fabric },
	SUIT_LAME    = { cloth = Color3.fromRGB(226, 178, 52), shirt = Color3.fromRGB(22, 22, 26),
		tie = Color3.fromRGB(22, 22, 26), lapelMat = Enum.Material.Foil },
	SUIT_PYJAMAS = { cloth = Color3.fromRGB(44, 62, 120), shirt = Color3.fromRGB(44, 62, 120),
		tie = CLR.white, zip = true },
	SUIT_VELOUR  = { cloth = Color3.fromRGB(92, 46, 132), shirt = Color3.fromRGB(92, 46, 132),
		tie = CLR.gold, zip = true },
}

local function suitAccessory(id: string): Accessory
	local spec = SUITS[id]
	local acc, h = accessory(id, "NeckAttachment", CFrame.new(0, -0.34, -0.26))
	local shirt = onHandle(h, "Shirt", Vector3.new(0.62, 0.86, 0.10), spec.shirt, CFrame.new())
	shirt.Material = Enum.Material.SmoothPlastic
	if spec.zip then
		-- a zip (or piping) down the middle, and a collar of the same
		local zip = onHandle(h, "Zip", Vector3.new(0.06, 0.92, 0.06), spec.tie, CFrame.new(0, -0.02, -0.06))
		shiny(zip, 0.3)
		onHandle(h, "Collar", Vector3.new(0.66, 0.10, 0.12), spec.tie, CFrame.new(0, 0.42, -0.02))
	else
		local tie = onHandle(h, "Tie", Vector3.new(0.20, 0.74, 0.06), spec.tie, CFrame.new(0, -0.06, -0.06))
		tie.Material = Enum.Material.Fabric
		onHandle(h, "Knot", Vector3.new(0.24, 0.18, 0.10), spec.tie, CFrame.new(0, 0.36, -0.05))
	end
	for _, x in ipairs({ -0.52, 0.52 }) do
		local lapel = onHandle(h, "Lapel", Vector3.new(0.44, 0.96, 0.10), spec.cloth,
			CFrame.new(x, -0.04, 0.02) * CFrame.Angles(0, 0, math.rad(x < 0 and 9 or -9)))
		lapel.Material = spec.lapelMat or Enum.Material.Fabric
		if spec.lapelMat == Enum.Material.Foil then lapel.Reflectance = 0.25 end
	end
	-- BLENDER 17 (2026-10-16): the jacket front (shirt V, tie, lapels) or the
	-- zip front, recoloured per suit
	local m = if spec.zip
		then skinWorn(acc, h, "SUT_ZipFront", "SUT_ZipBody", CFrame.new(0, -0.78, -0.506))
		else skinWorn(acc, h, "SUT_SuitFront", "SUT_Shirt", CFrame.new(0, -0.44, -0.515))
	if m then
		-- authored for an identity offset (§3.0)
		(h:FindFirstChildWhichIsA("Attachment") :: Attachment).CFrame = CFrame.new()
		local mat = spec.lapelMat or Enum.Material.Fabric
		local r = if mat == Enum.Material.Foil then 0.25 else 0
		dress(m.SUT_Lapels, spec.cloth, mat, r)
		dress(m.SUT_ZipBody, spec.cloth, mat, r)
		dress(m.SUT_Shirt, spec.shirt, Enum.Material.SmoothPlastic)
		dress(m.SUT_Collar, spec.shirt, Enum.Material.SmoothPlastic)
		dress(m.SUT_Tie, spec.tie, Enum.Material.Fabric)
		dress(m.SUT_ZipTrim, spec.tie, Enum.Material.SmoothPlastic)
		dress(m.SUT_ZipTeeth, spec.tie, Enum.Material.SmoothPlastic)
		dress(m.SUT_Square, CLR.white, Enum.Material.SmoothPlastic)
		dress(m.SUT_Buttons, spec.cloth:Lerp(Color3.new(), 0.45), Enum.Material.SmoothPlastic)
	end
	return acc
end

WORN.SUIT_NAVY  = function() return suitAccessory("SUIT_NAVY") end
WORN.SUIT_CREAM = function() return suitAccessory("SUIT_CREAM") end
WORN.SUIT_VELVET  = function() return suitAccessory("SUIT_VELVET") end
WORN.SUIT_LAME    = function() return suitAccessory("SUIT_LAME") end
WORN.SUIT_PYJAMAS = function() return suitAccessory("SUIT_PYJAMAS") end
WORN.SUIT_VELOUR  = function() return suitAccessory("SUIT_VELOUR") end
Wardrobe.SUITS = SUITS

--[[
	S2 (2026-10-05): THE COMPANY LANYARD — the group reward
	(Config.GROUP_REWARD.ITEM, kind "neck", worn while the player is in the
	group; Services/Retention answers the ownership check). A navy strap
	off NeckAttachment, the way THE_ICE hangs, and a white card on the chest
	with the name and the career rank on it (filled in _applyWorn, like the
	nameplate). Parts for now: Blender TODO in ISSUES.
]]
WORN.GROUP_LANYARD = function()
	local acc, h = accessory("GROUP_LANYARD", "NeckAttachment", CFrame.new())
	for _, x in ipairs({ -0.2, 0.2 }) do
		local strap = onHandle(h, "Strap", Vector3.new(0.07, 0.86, 0.04), CLR.navy,
			CFrame.new(x, -0.42, -0.5) * CFrame.Angles(0, 0, math.rad(x < 0 and -12 or 12)))
		strap.Material = Enum.Material.Fabric
	end
	shiny(onHandle(h, "Clip", Vector3.new(0.12, 0.1, 0.05), CLR.gold, CFrame.new(0, -0.86, -0.56)), 0.4)
	local card = onHandle(h, "Card", Vector3.new(0.5, 0.64, 0.03), CLR.white, CFrame.new(0, -1.2, -0.58))
	card.Material = Enum.Material.SmoothPlastic
	onHandle(h, "Band", Vector3.new(0.5, 0.12, 0.035), CLR.gold, CFrame.new(0, -0.94, -0.58))
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Engraving"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 160
	gui.Parent = card
	for _, spec in ipairs({ { "Name", 0.12, 0.34 }, { "Rank", 0.56, 0.26 } }) do
		local t = Instance.new("TextLabel")
		t.Name = spec[1]
		t.BackgroundTransparency = 1
		t.Position = UDim2.fromScale(0.06, spec[2])
		t.Size = UDim2.fromScale(0.88, spec[3])
		t.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
		t.TextColor3 = CLR.navy
		t.Text = ""
		t.TextWrapped = false   -- BEFORE TextScaled (see the nameplate)
		t.TextScaled = true
		t.Parent = gui
	end
	-- BLENDER 17 (2026-10-16): strap, clip, holder and card; the Engraving
	-- stays on the invisible Parts Card, 0.01 in front of LAN_Card
	local m = skinWorn(acc, h, "LAN_Lanyard", "LAN_Card", CFrame.new(0, -1.2, -0.5725))
	if m then
		dress(m.LAN_Strap, CLR.navy, Enum.Material.Fabric)
		dress(m.LAN_Clip, CLR.gold, Enum.Material.Metal, 0.4)
		dress(m.LAN_Card, CLR.white, Enum.Material.SmoothPlastic)
		dress(m.LAN_Stripe, CLR.navy, Enum.Material.SmoothPlastic)
		dress(m.LAN_Holder, Color3.fromRGB(225, 232, 240), Enum.Material.Glass)
		if m.LAN_Holder then m.LAN_Holder.Transparency = 0.55 end
	end
	return acc
end

-- ─────────────────────────────────────────────────────────────────────
-- DESK / SHELF / FLOOR — props
--
-- Each builder returns a Model whose PrimaryPart sits at the model's own
-- origin, on its base, so placing it is one SetPivot against SPOT. Keep them
-- small: the clear patch on the desk is about 1.5 studs wide.
-- ─────────────────────────────────────────────────────────────────────
local PROPS: { [string]: () -> Model } = {}

local function newModel(name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	return m
end

PROPS.FERN = function()
	local m = newModel("FERN")
	local pot = part(m, "Pot", Vector3.new(0.62, 0.52, 0.62), Color3.fromRGB(150, 88, 62), CFrame.new(0, 0.26, 0), Enum.PartType.Cylinder)
	pot.CFrame = CFrame.new(0, 0.26, 0) * CFrame.Angles(0, 0, math.rad(90))
	part(m, "Soil", Vector3.new(0.10, 0.54, 0.54), Color3.fromRGB(58, 44, 34), CFrame.new(0, 0.50, 0) * CFrame.Angles(0, 0, math.rad(90)), Enum.PartType.Cylinder)
	-- three fronds, drooping, brown at the tips. It is not doing well.
	for i = 1, 3 do
		local a = math.rad(i * 120)
		local droop = math.rad(52 + i * 6)
		local f = part(m, "Frond" .. i, Vector3.new(0.09, 0.62, 0.22), Color3.fromRGB(78, 104, 62),
			CFrame.new(math.sin(a) * 0.16, 0.78, math.cos(a) * 0.16) * CFrame.Angles(droop, a, 0))
		f.Material = Enum.Material.Grass
		local tip = part(m, "Tip" .. i, Vector3.new(0.08, 0.20, 0.20), Color3.fromRGB(122, 96, 52),
			f.CFrame * CFrame.new(0, -0.38, 0))
		tip.Material = Enum.Material.Grass
	end
	finish(m)
	return m
end

PROPS.WATCH_TRAY = function()
	local m = newModel("WATCH_TRAY")
	local tray = part(m, "Tray", Vector3.new(1.30, 0.12, 0.80), Color3.fromRGB(28, 34, 58), CFrame.new(0, 0.06, 0))
	tray.Material = Enum.Material.Fabric
	part(m, "Lip", Vector3.new(1.34, 0.08, 0.84), CLR.darker, CFrame.new(0, 0.14, 0))
	-- six identical watches, two rows of three. You are wearing a seventh.
	for r = 0, 1 do
		for c = 0, 2 do
			local w = part(m, "W", Vector3.new(0.22, 0.06, 0.22), CLR.gold,
				CFrame.new(-0.40 + c * 0.40, 0.17, -0.18 + r * 0.36), Enum.PartType.Cylinder)
			w.CFrame = CFrame.new(-0.40 + c * 0.40, 0.17, -0.18 + r * 0.36) * CFrame.Angles(0, 0, math.rad(90))
			shiny(w, 0.5)
		end
	end
	finish(m)
	return m
end

PROPS.TROPHY = function()
	local m = newModel("TROPHY")
	local base = part(m, "Base", Vector3.new(0.66, 0.22, 0.66), CLR.darker, CFrame.new(0, 0.11, 0))
	base.Material = Enum.Material.Slate
	shiny(part(m, "Plate", Vector3.new(0.50, 0.12, 0.04), CLR.gold, CFrame.new(0, 0.13, -0.34)), 0.4)
	shiny(part(m, "Stem", Vector3.new(0.14, 0.36, 0.14), CLR.gold, CFrame.new(0, 0.40, 0)), 0.5)
	shiny(part(m, "Cup", Vector3.new(0.52, 0.46, 0.52), CLR.gold, CFrame.new(0, 0.80, 0)), 0.5)
	for _, x in ipairs({ -0.34, 0.34 }) do
		shiny(part(m, "Handle", Vector3.new(0.08, 0.34, 0.14), CLR.gold, CFrame.new(x, 0.82, 0)), 0.5)
	end
	finish(m)
	return m
end

PROPS.GOLD_KEYBOARD = function()
	local m = newModel("GOLD_KEYBOARD")
	local body = part(m, "Case", Vector3.new(1.40, 0.10, 0.52), CLR.gold, CFrame.new(0, 0.05, 0))
	shiny(body, 0.45)
	-- six oversized blank keys; a full key grid is mush at prop scale
	for i = 0, 5 do
		shiny(part(m, "Key", Vector3.new(0.18, 0.06, 0.18), CLR.brass,
			CFrame.new(-0.55 + i * 0.22, 0.13, 0)), 0.3)
	end
	finish(m)
	return m
end

PROPS.DESK_BULL = function()
	local m = newModel("DESK_BULL")
	local base = part(m, "Base", Vector3.new(0.78, 0.14, 0.50), Color3.fromRGB(28, 34, 58), CFrame.new(0, 0.07, 0))
	base.Material = Enum.Material.Marble
	local body = part(m, "Body", Vector3.new(0.62, 0.30, 0.28), CLR.gold, CFrame.new(0, 0.30, 0))
	shiny(body, 0.5)
	shiny(part(m, "Head", Vector3.new(0.24, 0.22, 0.24), CLR.gold, CFrame.new(-0.36, 0.26, 0)), 0.5)
	for _, z in ipairs({ -0.11, 0.11 }) do
		shiny(part(m, "Horn", Vector3.new(0.05, 0.16, 0.05), CLR.gold,
			CFrame.new(-0.44, 0.38, z) * CFrame.Angles(math.rad(z * 180), 0, math.rad(-28))), 0.5)
		for _, x in ipairs({ -0.20, 0.22 }) do
			shiny(part(m, "Leg", Vector3.new(0.07, 0.18, 0.07), CLR.gold, CFrame.new(x, 0.15, z)), 0.5)
		end
	end
	finish(m)
	return m
end

PROPS.SECOND_PHONE = function()
	local m = newModel("SECOND_PHONE")
	local body = part(m, "Body", Vector3.new(0.86, 0.18, 0.62), CLR.navy, CFrame.new(0, 0.09, 0))
	local dial = part(m, "Dial", Vector3.new(0.04, 0.30, 0.30), CLR.gold, nil, Enum.PartType.Cylinder)
	-- A cylinder's round axis is X, so a dial lying flat on the phone face is
	-- rotated onto Z. Every vertical cylinder in this file does the same.
	dial.CFrame = CFrame.new(0.14, 0.19, 0.06) * CFrame.Angles(0, 0, math.rad(90))
	shiny(dial, 0.4)
	local cradle = part(m, "Handset", Vector3.new(0.72, 0.16, 0.20), CLR.darker, CFrame.new(0, 0.26, -0.18))
	cradle.Material = Enum.Material.SmoothPlastic
	for _, x in ipairs({ -0.28, 0.28 }) do
		part(m, "Ear", Vector3.new(0.18, 0.16, 0.24), CLR.darker, CFrame.new(x, 0.28, -0.18))
	end
	finish(m)
	return m
end

PROPS.OWN_HUMIDOR = function()
	local m = newModel("OWN_HUMIDOR")
	local box = part(m, "Box", Vector3.new(1.00, 0.34, 0.66), Color3.fromRGB(78, 46, 28), CFrame.new(0, 0.17, 0))
	box.Material = Enum.Material.Wood
	local lid = part(m, "Lid", Vector3.new(1.02, 0.10, 0.68), Color3.fromRGB(64, 38, 22),
		CFrame.new(0, 0.50, -0.30) * CFrame.Angles(math.rad(-62), 0, 0))
	lid.Material = Enum.Material.Wood
	part(m, "Liner", Vector3.new(0.92, 0.04, 0.58), CLR.gold, CFrame.new(0, 0.34, 0))
	-- THE RESKIN (2026-10-11): chocolate cigars, each in a gold-foil band
	local CHOC = if SafeProps then SafeProps.CHOCOLATE else Color3.fromRGB(92, 54, 32)
	for i = 0, 4 do
		local c = part(m, "Cigar", Vector3.new(0.09, 0.09, 0.54), CHOC,
			CFrame.new(-0.34 + i * 0.17, 0.39, 0))
		local band = part(m, "Band", Vector3.new(0.10, 0.10, 0.07), CLR.gold, c.CFrame * CFrame.new(0, 0, -0.12))
		band.Material = Enum.Material.Foil
	end
	finish(m)
	return m
end

PROPS.OWN_ICE_BUCKET = function()
	local m = newModel("OWN_ICE_BUCKET")
	local bucket = part(m, "Bucket", Vector3.new(0.78, 0.66, 0.78), CLR.gold, CFrame.new(0, 0.33, 0), Enum.PartType.Cylinder)
	bucket.CFrame = CFrame.new(0, 0.33, 0) * CFrame.Angles(0, 0, math.rad(90))
	shiny(bucket, 0.5)
	for i = 1, 4 do
		local a = math.rad(i * 90 + 20)
		local ice = part(m, "Ice", Vector3.new(0.18, 0.16, 0.18), Color3.fromRGB(214, 232, 240),
			CFrame.new(math.sin(a) * 0.18, 0.68, math.cos(a) * 0.18) * CFrame.Angles(0, a, math.rad(14)))
		glass(ice)
		ice.Transparency = 0.35
	end
	-- THE RESKIN (2026-10-11): an amber cider bottle, not a green wine one
	local neck = part(m, "Bottle", Vector3.new(0.22, 0.62, 0.22), Color3.fromRGB(214, 150, 48), CFrame.new(0.06, 0.92, -0.02) * CFrame.Angles(math.rad(12), 0, math.rad(-8)))
	neck.Material = Enum.Material.Glass
	neck.Reflectance = 0.2
	part(m, "Foil", Vector3.new(0.24, 0.14, 0.24), CLR.gold, neck.CFrame * CFrame.new(0, 0.34, 0))
	finish(m)
	return m
end

PROPS.AWARD_WALL = function()
	local m = newModel("AWARD_WALL")
	local back = part(m, "Backing", Vector3.new(1.40, 1.00, 0.06), CLR.darker, CFrame.new(0, 0.50, 0))
	back.Transparency = 1
	-- eleven small frames, overlapping. Nine are for attendance.
	local rng = Random.new(11)
	for i = 1, 11 do
		local x = -0.52 + ((i - 1) % 4) * 0.35 + rng:NextNumber(-0.04, 0.04)
		local y = 0.22 + math.floor((i - 1) / 4) * 0.32 + rng:NextNumber(-0.03, 0.03)
		local f = part(m, "Frame" .. i, Vector3.new(0.30, 0.24, 0.04), CLR.gold,
			CFrame.new(x, y, 0) * CFrame.Angles(0, 0, rng:NextNumber(-0.06, 0.06)))
		shiny(f, 0.35)
		local paper = part(m, "Paper" .. i, Vector3.new(0.23, 0.17, 0.02), CLR.cream, f.CFrame * CFrame.new(0, 0, 0.02))
		paper.Material = Enum.Material.SmoothPlastic
	end
	finish(m)
	return m
end

PROPS.MODEL_YACHT = function()
	local m = newModel("MODEL_YACHT")
	local cradle = part(m, "Cradle", Vector3.new(1.10, 0.10, 0.34), CLR.gold, CFrame.new(0, 0.05, 0))
	shiny(cradle, 0.4)
	local hull = part(m, "Hull", Vector3.new(1.30, 0.26, 0.34), CLR.white, CFrame.new(0, 0.24, 0))
	hull.Material = Enum.Material.SmoothPlastic
	part(m, "Stripe", Vector3.new(1.30, 0.06, 0.36), CLR.navy, CFrame.new(0, 0.14, 0))
	local bow = part(m, "Bow", Vector3.new(0.34, 0.26, 0.34), CLR.white, CFrame.new(0.72, 0.24, 0) * CFrame.Angles(0, math.rad(45), 0))
	bow.Material = Enum.Material.SmoothPlastic
	part(m, "House", Vector3.new(0.58, 0.22, 0.28), CLR.cream, CFrame.new(-0.10, 0.48, 0))
	part(m, "Glass", Vector3.new(0.50, 0.10, 0.30), Color3.fromRGB(40, 70, 96), CFrame.new(-0.10, 0.52, 0))
	finish(m)
	return m
end

PROPS.SUPERCAR = function()
	-- V8 (2026-10-09): just the car, no case (the owner: "it should just be
	-- the car"). The Blender mesh WRD_SUPERCAR is the real one; this Parts
	-- copy is only the fallback for a place without PropLibrary.
	local m = newModel("SUPERCAR")
	local body = part(m, "CarBody", Vector3.new(2.20, 0.30, 0.96), CLR.gold, CFrame.new(0, 0.30, 0))
	shiny(body, 0.6)
	part(m, "CarCabin", Vector3.new(0.90, 0.22, 0.80), Color3.fromRGB(24, 28, 36), CFrame.new(-0.05, 0.56, 0))
	for _, x in ipairs({ -0.72, 0.72 }) do
		for _, z in ipairs({ -0.46, 0.46 }) do
			local w = part(m, "Wheel", Vector3.new(0.14, 0.36, 0.36), CLR.darker, CFrame.new(x, 0.18, z), Enum.PartType.Cylinder)
			w.CFrame = CFrame.new(x, 0.18, z) * CFrame.Angles(0, math.rad(90), 0)
		end
	end
	finish(m)
	return m
end

PROPS.PUTTING_GREEN = function()
	local m = newModel("PUTTING_GREEN")
	local felt = part(m, "Felt", Vector3.new(1.40, 0.06, 3.20), Color3.fromRGB(46, 120, 58), CFrame.new(0, 0.03, 0))
	felt.Material = Enum.Material.Grass
	local cup = part(m, "Cup", Vector3.new(0.34, 0.04, 0.34), CLR.darker, CFrame.new(0, 0.07, -1.20), Enum.PartType.Cylinder)
	cup.CFrame = CFrame.new(0, 0.07, -1.20) * CFrame.Angles(0, 0, math.rad(90))
	shiny(part(m, "Pin", Vector3.new(0.04, 0.90, 0.04), CLR.metal, CFrame.new(0, 0.50, -1.20)), 0.3)
	part(m, "Flag", Vector3.new(0.02, 0.22, 0.30), CLR.red, CFrame.new(0, 0.84, -1.05))
	local ball = part(m, "Ball", Vector3.new(0.16, 0.16, 0.16), CLR.white, CFrame.new(0.22, 0.12, 1.10), Enum.PartType.Ball)
	ball.Material = Enum.Material.SmoothPlastic
	finish(m)
	return m
end

PROPS.SAFE = function()
	local m = newModel("SAFE")
	local body = part(m, "Body", Vector3.new(1.60, 2.00, 1.40), CLR.navy, CFrame.new(0, 1.00, 0))
	body.Material = Enum.Material.Metal
	body.Reflectance = 0.1
	-- the door, standing open. Empty, and ajar on purpose.
	-- hinged on the left rear corner and swung open 58 degrees
	local doorCF = CFrame.new(-0.78, 1.00, -0.66)
		* CFrame.Angles(0, math.rad(-58), 0)
		* CFrame.new(0.08, 0, 0.65)
	local door = part(m, "Door", Vector3.new(0.16, 1.84, 1.30), CLR.navy, doorCF)
	door.Material = Enum.Material.Metal
	local dial = part(m, "Dial", Vector3.new(0.10, 0.40, 0.40), CLR.gold, nil, Enum.PartType.Cylinder)
	dial.CFrame = doorCF * CFrame.new(0.13, 0, 0.20)
	shiny(dial, 0.55)
	for _, y in ipairs({ 0.45, 1.55 }) do
		shiny(part(m, "Hinge", Vector3.new(0.18, 0.22, 0.18), CLR.gold, CFrame.new(-0.78, y, -0.62)), 0.4)
	end
	local cavity = part(m, "Cavity", Vector3.new(1.30, 1.70, 1.10), Color3.fromRGB(8, 10, 16), CFrame.new(0.10, 1.00, 0))
	cavity.Material = Enum.Material.SmoothPlastic
	finish(m)
	return m
end

--[[
	OCT6 OWNER (the five new items): THE MARKET LANE. A Cash cosmetic with
	`asset` (a Marketplace accessory id, Config.COSMETICS) is not built from
	Parts: its Accessory is fetched once, in the background, the proven way
	(NpcFactory's): a HumanoidDescription carrying just that item, built
	into a throwaway R15 rig with Players:CreateHumanoidModelFromDescription;
	the Accessory is lifted out and kept as the template (InsertService is
	the fallback). Worn like every other WORN template: cloned, tagged,
	AddAccessory, torn down by clearWorn, snapshotted by Pranks' costumes.
	A `layered` item needs R15: an R6 body goes without it, quietly.
	Templates are cached per asset id for the server's life.
]]
local MARKET_CACHE: { [number]: Accessory } = {}
local MARKET_ORDER: { [string]: number } = { Shirt = 9, Sweater = 10, Jacket = 11, Pants = 5, Shorts = 6, DressSkirt = 7, TShirt = 8 }

local function fetchMarket(assetId: number, accType: string, layered: boolean): Accessory?
	local cached = MARKET_CACHE[assetId]
	if cached then return cached end
	local enumType = (Enum.AccessoryType :: any)[accType]
	local found: Accessory? = nil
	if enumType then
		local desc = Instance.new("HumanoidDescription")
		local e: any = { AssetId = assetId, AccessoryType = enumType, IsLayered = layered }
		if layered then e.Order = MARKET_ORDER[accType] or 10 end
		local okSet = pcall(function() desc:SetAccessories({ e }, true) end)
		if okSet then
			local ok, model = pcall(function()
				return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
			end)
			if ok and model then
				for _, c in ipairs(model:GetChildren()) do
					if c:IsA("Accessory") then
						found = c
						break
					end
				end
				if found then found.Parent = nil end
				model:Destroy()
			end
		end
		desc:Destroy()
	end
	if not found then
		local ok, asset = pcall(function()
			return game:GetService("InsertService"):LoadAsset(assetId)
		end)
		if ok and asset then
			local acc = asset:FindFirstChildWhichIsA("Accessory", true)
			if acc then
				acc.Parent = nil
				found = acc
			end
			asset:Destroy()
		end
	end
	if not found then return nil end
	-- the weld to the throwaway rig goes; AddAccessory makes its own
	local handle = found:FindFirstChild("Handle")
	if handle then
		for _, w in ipairs(handle:GetChildren()) do
			if w:IsA("JointInstance") or w:IsA("WeldConstraint") or w:IsA("RigidConstraint") then w:Destroy() end
		end
	end
	MARKET_CACHE[assetId] = found
	return found
end

-- ─────────────────────────────────────────────────────────────────────
function Wardrobe.new()
	local self = setmetatable({}, Wardrobe)

	self.equippedProvider = nil :: ((Player) -> { [string]: string })?
	self.stations = {} :: { Model }
	self.seatConns = {} :: { RBXScriptConnection }
	self.seatedAt = {} :: { [number]: Model }   -- userId -> station
	self.savedColors = {} :: { [number]: any }  -- userId -> their own skin, before any suit
	self.devLent = {} :: { [number]: { [string]: string } } -- PUTT (2026-10-15) loans; TESTER (2026-10-18): session-only, lend/unlend
	self.started = false

	self.folder = ServerStorage:FindFirstChild(TEMPLATE_FOLDER)
	if self.folder then self.folder:Destroy() end
	self.folder = Instance.new("Folder")
	self.folder.Name = TEMPLATE_FOLDER
	self.folder.Parent = ServerStorage

	self:_buildTemplates()
	return self
end

function Wardrobe:_buildTemplates()
	self.worn = {} :: { [string]: Accessory }
	self.props = {} :: { [string]: Model }

	local built, skipped = 0, {}
	-- both tiers: the Cash catalogue and (L3a) the Robux-only suits
	local all = table.clone(Config.COSMETICS)
	for _, item in ipairs((Config :: any).PASS_COSMETICS or {}) do table.insert(all, item) end
	-- S2 (2026-10-05): the group lanyard (worn while in the group)
	local groupItem = (Config :: any).GROUP_REWARD and (Config :: any).GROUP_REWARD.ITEM
	if groupItem then table.insert(all, groupItem) end
	self.marketQueue = {} :: { any }   -- OCT6 OWNER: the MARKET lane
	for _, item in ipairs(all) do
		local id = tostring(item.id)
		local kind = tostring(item.kind or "")
		if WORN_KINDS[kind] and (item :: any).asset then
			-- OCT6 OWNER: a Marketplace accessory, fetched in the background
			table.insert(self.marketQueue, item)
		elseif WORN_KINDS[kind] then
			local fn = WORN[id]
			if fn then
				local ok, acc = pcall(fn)
				if ok and acc then
					acc:SetAttribute(TAG, id)
					acc.Parent = self.folder
					self.worn[id] = acc
					built += 1
				else
					table.insert(skipped, id .. " (builder errored: " .. tostring(acc) .. ")")
				end
			else
				table.insert(skipped, id .. " (" .. kind .. ", no builder)")
			end
		elseif DESK_KINDS[kind] then
			local fn = PROPS[id]
			local meshed = meshProp(id)
			if meshed then
				fn = function() return finish(meshed :: Model) end
			end
			if fn then
				local ok, m = pcall(fn)
				if ok and m then
					m:SetAttribute(TAG, id)
					m.Parent = self.folder
					self.props[id] = m
					built += 1
				else
					table.insert(skipped, id .. " (builder errored: " .. tostring(m) .. ")")
				end
			else
				table.insert(skipped, id .. " (" .. kind .. ", no builder)")
			end
		end
		-- `tool` is Interactables' job; `stunt` has no delivery at all
	end

	print(("[Wardrobe] %d templates built"):format(built))
	if #skipped > 0 then
		--[[
			Loud on purpose. A cosmetic with no builder is sold in the shop,
			marked owned, and invisible forever — exactly the bug this whole
			service exists to fix — and it would otherwise be silent.
		]]
		warn(("[Wardrobe] %d wearable cosmetic(s) have NO BUILDER and will be invisible: %s")
			:format(#skipped, table.concat(skipped, ", ")))
	end
	-- OCT6 OWNER: the MARKET lane loads off the boot thread
	if #self.marketQueue > 0 then
		task.spawn(function() self:_loadMarket() end)
	end
end

-- OCT6 OWNER (the five new items): fetch every `asset` item's Accessory
-- (fetchMarket above), then re-dress whoever has one equipped. Yields.
-- `marketState[id]` = "loading" | "ok" | "failed" (the tests read it).
function Wardrobe:_loadMarket()
	self.marketState = self.marketState or {} :: { [string]: string }
	local failed = {}
	for _, item in ipairs(self.marketQueue or {}) do
		local id = tostring(item.id)
		self.marketState[id] = "loading"
		local master = fetchMarket(tonumber(item.asset) or 0, tostring(item.accessoryType or ""), item.layered == true)
		if master then
			local acc = master:Clone()
			acc.Name = id
			acc:SetAttribute(TAG, id)
			acc:SetAttribute("BSMarketAsset", tonumber(item.asset))
			acc:SetAttribute("BSLayered", item.layered == true)
			acc.Parent = self.folder
			self.worn[id] = acc
			self.marketState[id] = "ok"
		else
			self.marketState[id] = "failed"
			table.insert(failed, id .. " (" .. tostring(item.asset) .. ")")
		end
	end
	if #failed > 0 then
		warn(("[Wardrobe] %d Marketplace cosmetic(s) could not be fetched and will be invisible: %s")
			:format(#failed, table.concat(failed, ", ")))
	end
	if self.started then
		for _, plr in ipairs(Players:GetPlayers()) do
			task.spawn(function() self:apply(plr) end)
		end
	end
end

function Wardrobe:setEquippedProvider(fn: (Player) -> { [string]: string })
	self.equippedProvider = fn
end

function Wardrobe:_equipped(plr: Player): { [string]: string }
	local out: { [string]: string } = {}
	if self.equippedProvider then
		local ok, res = pcall(self.equippedProvider, plr)
		if ok and typeof(res) == "table" then out = res end
	end
	-- PUTT (2026-10-15): a Studio loan wears over the profile (never saved)
	local lent = self.devLent[plr.UserId]
	if lent then
		out = table.clone(out)
		for kind, id in pairs(lent) do out[kind] = id end
	end
	return out
end

--[[
	PUTT (2026-10-15): STUDIO ONLY. Wear a cosmetic without buying or saving
	it (Studio's data is read-only), so the desk putt can be tried and tested:
	    local hook = game:GetService("ServerStorage").BS_Debug
	    hook:Invoke("wardrobe", "devLend", game.Players.<you>, "PUTTING_GREEN")
	then sit at any desk. `id` nil gives every loan back.
]]
function Wardrobe:devLend(plr: Player, id: string?): (boolean, string?)
	if not RunService:IsStudio() then return false, "Studio only" end
	if id == nil then return self:unlend(plr, nil) end
	return self:lend(plr, id)
end

-- TESTER (2026-10-18): every cosmetic the game knows, by id: the Cash list,
-- the Robux suits and the group lanyard (what _buildTemplates builds)
function Wardrobe.findItem(id: any): any
	if typeof(id) ~= "string" then return nil end
	for _, item in ipairs(Config.COSMETICS) do
		if item.id == id then return item end
	end
	for _, item in ipairs((Config :: any).PASS_COSMETICS or {}) do
		if item.id == id then return item end
	end
	local g = (Config :: any).GROUP_REWARD and (Config :: any).GROUP_REWARD.ITEM
	if g and g.id == id then return g end
	return nil
end

--[[
	TESTER (2026-10-18): THE LOAN. Wear a cosmetic for this session without
	owning it. NO STUDIO CHECK HERE: the caller authorises (Dev/Tester runs
	only after DevPanel:_authorised on every request; devLend above keeps
	BS_Debug Studio-only). What makes it safe in a live server:
	  * it lives in self.devLent and nowhere else: not the profile, not
	    Save, not a DataStore. Save:equippedOf, ownsCosmetic, loadouts and
	    the shop never see it (they read the profile);
	  * it is gone when the player leaves (_onPlayerRemoving);
	  * whatever it puts out carries BSLoan = true (Putt pays no luck on a
	    loaned green).
	Only the slots this service delivers: worn and desk kinds. A `tool` or a
	`stunt` is refused (Dev/Tester handles those its own way).
]]
function Wardrobe:lend(plr: Player, id: string): (boolean, string?)
	if typeof(plr) ~= "Instance" or not plr:IsA("Player") then return false, "no player" end
	local item = Wardrobe.findItem(id)
	if not item then return false, "no cosmetic " .. tostring(id) end
	local kind = tostring(item.kind or "")
	if not (WORN_KINDS[kind] or DESK_KINDS[kind]) then
		return false, ("%s is a %s; the wardrobe does not dress those"):format(tostring(id), kind)
	end
	local lent = self.devLent[plr.UserId] or {}
	lent[kind] = id
	self.devLent[plr.UserId] = lent
	self:apply(plr)
	return true, kind
end

-- TESTER (2026-10-18): give a loan back. `id` nil gives every loan back;
-- otherwise only that item's slot, and only if that item is what is lent.
function Wardrobe:unlend(plr: Player, id: string?): (boolean, string?)
	if typeof(plr) ~= "Instance" or not plr:IsA("Player") then return false, "no player" end
	local lent = self.devLent[plr.UserId]
	if id == nil then
		self.devLent[plr.UserId] = nil
		self:apply(plr)
		return true, nil
	end
	local item = Wardrobe.findItem(id)
	local kind = item and tostring(item.kind or "")
	if not (lent and kind and lent[kind] == id) then return false, "not on loan" end
	lent[kind] = nil
	if next(lent) == nil then self.devLent[plr.UserId] = nil end
	self:apply(plr)
	return true, kind
end

-- TESTER (2026-10-18): a copy of this player's loans, kind -> id
function Wardrobe:loansOf(plr: Player): { [string]: string }
	local lent = self.devLent[plr.UserId]
	return if lent then table.clone(lent) else {}
end

local function isLoan(lent: { [string]: string }?, kind: any, id: any): boolean
	return lent ~= nil and typeof(kind) == "string" and lent[kind] ~= nil and lent[kind] == id
end

-- ─────────────────────────────────────────────────────────────────────
-- WORN
-- ─────────────────────────────────────────────────────────────────────
local function clearWorn(char: Model)
	for _, d in ipairs(char:GetChildren()) do
		if d:IsA("Accessory") and d:GetAttribute(TAG) then
			d:Destroy()
		end
	end
end

--[[
	PLACEHOLDERS (2026-10-14): a Marketplace HAIR (THE SLICKBACK) replaces the
	player's own hair instead of stacking on it. Her own hair accessories are
	parked in ServerStorage.BS_HairStash.<UserId> while it is worn and put
	back on the same character when it comes off. A new character brings its
	own hair, so a stash from an old body is just thrown away.

	Hair = AccessoryType Hair, or (old uploads, typed Unknown) a Handle that
	hangs off HairAttachment. Our own tagged accessories are never touched.
]]
local HAIR_STASH = "BS_HairStash"

local function isOwnHair(d: Instance): boolean
	if not d:IsA("Accessory") or d:GetAttribute(TAG) then return false end
	if d.AccessoryType == Enum.AccessoryType.Hair then return true end
	local h = d:FindFirstChild("Handle")
	return h ~= nil and h:FindFirstChild("HairAttachment") ~= nil
end

local function stashHair(plr: Player, char: Model, wearingHair: boolean)
	local root = ServerStorage:FindFirstChild(HAIR_STASH)
	if not root then
		root = Instance.new("Folder")
		root.Name = HAIR_STASH
		root.Parent = ServerStorage
	end
	local key = tostring(plr.UserId)
	local box = root:FindFirstChild(key) :: Instance?
	local owner = box and box:FindFirstChild("BSChar") :: ObjectValue?
	if box and not (owner and owner.Value == char) then
		box:Destroy()   -- an old body's hair; this character has its own
		box = nil
	end
	if wearingHair then
		for _, d in ipairs(char:GetChildren()) do
			if isOwnHair(d) then
				if not box then
					local f = Instance.new("Folder")
					f.Name = key
					local o = Instance.new("ObjectValue")
					o.Name = "BSChar"
					o.Value = char
					o.Parent = f
					f.Parent = root
					box = f
				end
				d.Parent = box
			end
		end
	elseif box then
		-- same body, so each one's own weld to this head still holds
		for _, d in ipairs(box:GetChildren()) do
			if d:IsA("Accessory") then d.Parent = char end
		end
		box:Destroy()
	end
end

--[[
	Apply the worn slots to a character.

	Everything is torn down and rebuilt rather than diffed. Three accessories
	is not worth a diff, and a diff is how a stale accessory survives a swap.

	BodyColors are captured on first touch and restored when no suit is
	equipped, so taking a suit off puts the player's own skin back rather than
	leaving them navy forever.
]]
function Wardrobe:_applyWorn(plr: Player, equipped: { [string]: string })
	local char = plr.Character
	if not char then return end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum then return end

	clearWorn(char)

	local body = char:FindFirstChildOfClass("BodyColors")
	if body then
		local saved = self.savedColors[plr.UserId]
		if not saved then
			saved = {
				Torso = body.TorsoColor3, LeftArm = body.LeftArmColor3, RightArm = body.RightArmColor3,
				LeftLeg = body.LeftLegColor3, RightLeg = body.RightLegColor3,
			}
			self.savedColors[plr.UserId] = saved
		end
		local suit = SUITS[tostring(equipped.outfit or "")]
		if suit then
			body.TorsoColor3 = suit.cloth
			body.LeftArmColor3 = suit.cloth
			body.RightArmColor3 = suit.cloth
			body.LeftLegColor3 = suit.cloth
			body.RightLegColor3 = suit.cloth
		else
			body.TorsoColor3 = saved.Torso
			body.LeftArmColor3 = saved.LeftArm
			body.RightArmColor3 = saved.RightArm
			body.LeftLegColor3 = saved.LeftLeg
			body.RightLegColor3 = saved.RightLeg
		end
	end

	local wearingHair = false   -- PLACEHOLDERS (2026-10-14): a Marketplace hair is on
	local headFits: { Accessory } = {}   -- PLACEHOLDERS (2026-10-14): SHADES, fitted after the hair swap
	for kind in pairs(WORN_KINDS) do
		local id = equipped[kind]
		local template = id and self.worn[id]
		-- OCT6 OWNER: layered Marketplace clothing needs an R15 body
		if template and template:GetAttribute("BSLayered") == true and hum.RigType ~= Enum.HumanoidRigType.R15 then
			template = nil
		end
		if template then
			local acc = template:Clone()
			if isLoan(self.devLent[plr.UserId], kind, id) then acc:SetAttribute("BSLoan", true) end -- TESTER (2026-10-18)
			-- the nameplate says who you are, and it says it the way the
			-- notification banners do
			local plate = acc:FindFirstChild("Plate")
			if plate then
				for _, g in ipairs(plate:GetChildren()) do
					if g:IsA("SurfaceGui") then
						local t = g:FindFirstChildWhichIsA("TextLabel")
						if t then t.Text = Names.of(plr) end
						-- S2 (2026-10-05): the career rank, engraved under the
						-- name (Services/Retention sets BSRank from lifetime stats)
						local rank = plr:GetAttribute("BSRank")
						if t and typeof(rank) == "string" and rank ~= "" then
							t.Size = UDim2.fromScale(1, 0.64)
							local r = t:Clone()
							r.Name = "Rank"
							r.Text = string.upper(rank)
							r.Position = UDim2.fromScale(0.1, 0.64)
							r.Size = UDim2.fromScale(0.8, 0.32)
							r.Parent = g
							-- ASSET PACK (2026-10-24): the rank's tie emblem, in
							-- the margin left of the engraved rank line
							local img = if (Config :: any).rankEmblem then (Config :: any).rankEmblem(rank) else ""
							if img ~= "" then
								local em = Instance.new("ImageLabel")
								em.Name = "RankEmblem"
								em.BackgroundTransparency = 1
								em.BorderSizePixel = 0
								em.ScaleType = Enum.ScaleType.Fit
								em.Image = img
								em.AnchorPoint = Vector2.new(1, 0.5)
								em.Position = UDim2.fromScale(0.1, 0.8)
								em.Size = UDim2.fromScale(0, 0.3)
								em.ZIndex = r.ZIndex
								local ar = Instance.new("UIAspectRatioConstraint")
								-- square on the PLATE: the plate gui is PixelsPerStud
								-- (64, measured), so 1 is square; a FixedSize canvas
								-- would be stretched over the face, so correct for it
								local ps = if plate:IsA("BasePart") then plate.Size else nil
								local cs = g.CanvasSize
								ar.AspectRatio = if g.SizingMode == Enum.SurfaceGuiSizingMode.FixedSize and ps and ps.X > 0 and cs.Y > 0
									then (ps.Y / cs.Y) / (ps.X / cs.X)
									else 1
								ar.AspectType = Enum.AspectType.ScaleWithParentSize
								ar.DominantAxis = Enum.DominantAxis.Height
								ar.Parent = em
								em.Parent = g
							end
						end
					end
				end
			end
			-- S2: the group lanyard's card carries the name and the rank
			local card = acc:FindFirstChild("Card")
			local eng = card and card:FindFirstChild("Engraving")
			if eng then
				local n = eng:FindFirstChild("Name") :: TextLabel?
				local r = eng:FindFirstChild("Rank") :: TextLabel?
				if n then n.Text = string.upper(Names.of(plr)) end
				if r then r.Text = string.upper(tostring(plr:GetAttribute("BSRank") or "Intern")) end
			end
			local ok, err = pcall(function() hum:AddAccessory(acc) end)
			-- 2026-10-10: the watches go on the forearm, fitted (fitWrist)
			local wristSide = acc:GetAttribute("BSWrist")
			if ok and typeof(wristSide) == "string" then
				local fitted, ferr = pcall(fitWrist, acc, char, wristSide)
				if not fitted then warn(("[Wardrobe] could not fit %s: %s"):format(tostring(id), tostring(ferr))) end
			end
			-- BLENDER 17 (2026-10-16): the chest meshes, fitted to this torso
			if ok and CHEST_FIT[tostring(acc:GetAttribute("BSMesh"))] then
				local fitted, ferr = pcall(fitChest, acc, char)
				if not fitted then warn(("[Wardrobe] could not fit %s: %s"):format(tostring(id), tostring(ferr))) end
			end
			if not ok then
				warn(("[Wardrobe] could not attach %s: %s"):format(tostring(id), tostring(err)))
				acc:Destroy()
			elseif acc:GetAttribute("BSMarketAsset") and acc.AccessoryType == Enum.AccessoryType.Hair then
				wearingHair = true
			elseif acc:GetAttribute("BSHeadFit") then
				table.insert(headFits, acc)
			end
		end
	end
	-- her own hair comes off under THE SLICKBACK and goes back on after it
	local okHair, errHair = pcall(stashHair, plr, char, wearingHair)
	if not okHair then warn("[Wardrobe] hair swap failed: " .. tostring(errHair)) end
	for _, acc in ipairs(headFits) do
		local fitted, ferr = pcall(fitShades, acc, char)
		if not fitted then warn("[Wardrobe] could not fit SHADES: " .. tostring(ferr)) end
	end
end

-- ─────────────────────────────────────────────────────────────────────
-- DESK
-- ─────────────────────────────────────────────────────────────────────
-- The anchored desk top, which is the only stable frame on a station.
-- L3a: the corner desk's top is FBD_Top (named apart so the sneeze, VERITY
-- and the set pieces leave the Floor Boss's desk alone); same size, same
-- frame, so SPOT works on it unchanged.
local function deskTopOf(station: Model): BasePart?
	local top = station:FindFirstChild("DSK_Top", true) or station:FindFirstChild("FBD_Top", true)
	return (top and top:IsA("BasePart")) and top or nil
end

function Wardrobe:_propFolder(): Folder
	local f = workspace:FindFirstChild(PROP_FOLDER)
	if not f then
		f = Instance.new("Folder")
		f.Name = PROP_FOLDER
		f.Parent = workspace
	end
	return f
end

-- Clear whatever this service put out for one station. PUTT (2026-10-15):
-- `keep(prop)` true leaves that one where it is.
function Wardrobe:_clearStation(station: Model, keep: ((Instance) -> boolean)?)
	for _, d in ipairs(self:_propFolder():GetChildren()) do
		if d:GetAttribute("BSStation") == station.Name and not (keep and keep(d)) then d:Destroy() end
	end
end

-- PUTT (2026-10-15): a prop of this owner's left standing at a desk (the
-- green) goes once they sit at ANOTHER desk, or, while they stand, once it
-- is no longer what they wear in that slot.
function Wardrobe:_dropStaying(userId: number, station: Model?, equipped: { [string]: string })
	for _, d in ipairs(self:_propFolder():GetChildren()) do
		if d:GetAttribute("BSOwner") == userId and d:GetAttribute("BSStays") == true then
			local here = station ~= nil and d:GetAttribute("BSStation") == (station :: Model).Name
			local kind = d:GetAttribute("BSDeskKind")
			local worn = typeof(kind) == "string" and equipped[kind] == d:GetAttribute(TAG)
			if not here and (station ~= nil or not worn) then d:Destroy() end
		end
	end
end

-- TESTER (2026-10-18): BSLoan on every desk prop of this player's that is
-- lent and not theirs (a green left standing outlives the sit that placed it)
function Wardrobe:_markLoans(plr: Player)
	local lent = self.devLent[plr.UserId]
	for _, d in ipairs(self:_propFolder():GetChildren()) do
		if d:GetAttribute("BSOwner") == plr.UserId then
			d:SetAttribute("BSLoan", if isLoan(lent, d:GetAttribute("BSDeskKind"), d:GetAttribute(TAG)) then true else nil)
		end
	end
end

function Wardrobe:_applyDesk(plr: Player, equipped: { [string]: string })
	local station = self.seatedAt[plr.UserId]
	self:_dropStaying(plr.UserId, station, equipped) -- PUTT (2026-10-15)
	self:_markLoans(plr) -- TESTER (2026-10-18)
	if not station or not station.Parent then return end
	-- PUTT (2026-10-15): what this sitter wears, by slot. A prop of theirs
	-- already here and still worn is KEPT (this runs on every profile sync,
	-- and a re-cloned green would drop a putt and flicker its prompt), and
	-- someone else's green left standing here stays unless this sitter has a
	-- `floor` thing of their own.
	local want: { [string]: string } = {}
	for kind in pairs(DESK_KINDS) do
		local id = equipped[kind]
		if id and self.props[id] then want[kind] = id end
	end
	local have: { [string]: boolean } = {}
	self:_clearStation(station, function(d: Instance): boolean
		local kind = d:GetAttribute("BSDeskKind")
		if typeof(kind) ~= "string" then return false end
		if d:GetAttribute("BSOwner") == plr.UserId then
			if want[kind] == d:GetAttribute(TAG) and not have[kind] then
				have[kind] = true
				return true
			end
			return false
		end
		return d:GetAttribute("BSStays") == true and want[kind] == nil
	end)

	local top = deskTopOf(station)
	if not top then
		warn(("[Wardrobe] %s has no DSK_Top; desk props cannot be placed"):format(station.Name))
		return
	end

	local folder = self:_propFolder()
	for kind in pairs(DESK_KINDS) do
		local id = want[kind]
		local template = id and self.props[id]
		if template and not have[kind] then
			local m = template:Clone()
			m:SetAttribute(TAG, id)
			m:SetAttribute("BSOwner", plr.UserId)
			m:SetAttribute("BSStation", station.Name)
			m:SetAttribute("BSDeskKind", kind) -- PUTT (2026-10-15)
			if staysAtDesk(id :: string) then m:SetAttribute("BSStays", true) end
			if isLoan(self.devLent[plr.UserId], kind, id) then m:SetAttribute("BSLoan", true) end -- TESTER (2026-10-18)
			m:PivotTo(top.CFrame * SPOT[kind])
			m.Parent = folder
		end
	end
end

--[[
	The chair IS the binding.

	Nothing in this game assigns a player to a desk, and inventing an
	assignment would touch Party, Round and spawning for a cosmetic feature.
	Watching Occupant instead costs one connection per station and gives the
	better behaviour anyway: your things are at the desk you are at.

	Occupant is a Humanoid or nil, so the player is resolved from the
	Humanoid's character rather than trusted from anywhere else.
]]
function Wardrobe:_watchStations()
	for _, c in ipairs(self.seatConns) do c:Disconnect() end
	table.clear(self.seatConns)
	table.clear(self.stations)

	-- L3a: the Floor Boss's corner desk binds the same way (your desk props
	-- are on it while you sit there)
	local corner = tostring(((Config :: any).PASSES or {}).CORNER_DESK or "")
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("Model") and (d.Name:match("^TraderStation_") or (corner ~= "" and d.Name == corner)) then
			table.insert(self.stations, d)
		end
	end
	table.sort(self.stations, function(a, b) return a.Name < b.Name end)

	-- TESTER (2026-10-18): ChairService makes each trader chair's
	-- CHR_VehicleSeat AFTER this ran at boot, so the trader desks had no seat
	-- here and no desk prop (the green included) was ever placed at them. A
	-- station with no seat yet binds the first one that appears.
	local function bind(station: Model, seat: any)
		self:_clearStation(station)
		local conn = seat:GetPropertyChangedSignal("Occupant"):Connect(function()
			self:_onOccupant(station, seat.Occupant)
		end)
		table.insert(self.seatConns, conn)
		if seat.Occupant then
			task.defer(function() self:_onOccupant(station, seat.Occupant) end)
		end
	end
	for _, station in ipairs(self.stations) do
		local seat: any = nil
		for _, d in ipairs(station:GetDescendants()) do
			if d:IsA("Seat") or d:IsA("VehicleSeat") then seat = d break end
		end
		if not seat then
			local pending: RBXScriptConnection? = nil
			pending = station.DescendantAdded:Connect(function(d)
				if (d:IsA("Seat") or d:IsA("VehicleSeat")) and pending then
					pending:Disconnect()
					pending = nil
					bind(station, d)
				end
			end)
			table.insert(self.seatConns, pending :: RBXScriptConnection)
		end
		if seat then
			bind(station, seat) -- (someone may already be sitting when this service starts)
		end
	end
	print(("[Wardrobe] watching %d trader station(s)"):format(#self.stations))
end

function Wardrobe:_onOccupant(station: Model, occupant: Humanoid?)
	if occupant then
		local char = occupant.Parent
		local plr = char and Players:GetPlayerFromCharacter(char)
		if plr then
			self.seatedAt[plr.UserId] = station
			self:_applyDesk(plr, self:_equipped(plr))
		end
		return
	end

	-- stood up: clear the station, and forget whoever we had here.
	-- PUTT (2026-10-15): except the green, which stays at the desk
	for userId, st in pairs(self.seatedAt) do
		if st == station then self.seatedAt[userId] = nil end
	end
	self:_clearStation(station, function(d: Instance): boolean
		return d:GetAttribute("BSStays") == true
	end)
end

-- ─────────────────────────────────────────────────────────────────────
-- public
-- ─────────────────────────────────────────────────────────────────────
--[[
	Re-dress a player from scratch. Cheap enough to call on every profile
	change, which is exactly what Main does — `Save:onChanged` fires on every
	sync, so equipping in the shop shows up on the character immediately with
	no extra remote.
]]
function Wardrobe:apply(plr: Player)
	if not plr or not plr.Parent then return end
	local equipped = self:_equipped(plr)
	self:_applyWorn(plr, equipped)
	self:_applyDesk(plr, equipped)
end

function Wardrobe:_onPlayerAdded(plr: Player)
	local function onChar(_char: Model)
		-- A beat for the Humanoid and BodyColors to exist. Same 0.4 the tool
		-- grant in Interactables uses, for the same reason.
		task.wait(0.4)
		self:apply(plr)
	end
	plr.CharacterAdded:Connect(onChar)
	if plr.Character then task.spawn(onChar, plr.Character) end
end

function Wardrobe:_onPlayerRemoving(plr: Player)
	-- PUTT (2026-10-15): everything of theirs, wherever it stands (the green
	-- may be at a desk they left), and nobody else's
	for _, d in ipairs(self:_propFolder():GetChildren()) do
		if d:GetAttribute("BSOwner") == plr.UserId then d:Destroy() end
	end
	self.seatedAt[plr.UserId] = nil
	self.devLent[plr.UserId] = nil
	self.savedColors[plr.UserId] = nil
	-- PLACEHOLDERS (2026-10-14): drop any hair parked under THE SLICKBACK
	local stash = ServerStorage:FindFirstChild(HAIR_STASH)
	local box = stash and stash:FindFirstChild(tostring(plr.UserId))
	if box then box:Destroy() end
end

function Wardrobe:start()
	if self.started then return end
	self.started = true
	self:_watchStations()
	Players.PlayerAdded:Connect(function(plr) self:_onPlayerAdded(plr) end)
	Players.PlayerRemoving:Connect(function(plr) self:_onPlayerRemoving(plr) end)
	for _, plr in ipairs(Players:GetPlayers()) do
		task.spawn(function() self:_onPlayerAdded(plr) end)
	end
end

function Wardrobe:describe(): string
	local w, p = 0, 0
	for _ in pairs(self.worn) do w += 1 end
	for _ in pairs(self.props) do p += 1 end
	return ("Wardrobe: %d worn, %d props, %d stations"):format(w, p, #self.stations)
end

return Wardrobe
