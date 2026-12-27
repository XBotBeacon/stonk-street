--!nonstrict
--[[
	MechanicsEmotes — OCT3 LANE B. The server half of THE CHEST THUMP and the
	four PASS_CHANT emotes, and the EZ crown. A helper module, not a service:
	Services/Mechanics requires it and owns every record.

	The poses and the driver are shared (ReplicatedStorage.Shared.EmotePoses,
	which explains why they write Transform). Here: telling every client to
	drive (E.notifyAll), the server's own copy for an NPC, the sounds
	(server-side, so the whole floor hears them), and the crown.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Poses = require(Shared:WaitForChild("EmotePoses"))

local E = {}
E.POSES = Poses.POSES
E.EMOTES = Poses.EMOTES
E.ORDER = Poses.ORDER
E.ALL = Poses.ALL   -- M1 (2026-10-05): the chant's four, then THE DESK MOVES
E.joints = Poses.joints
-- set by Mechanics: fn(packet) tells every client to drive a rig
E.notifyAll = nil :: ((any) -> ())?
-- B20 (2026-10-04, L2): the drives running now (serial -> { id, seconds,
-- model, t0 }), so a player who joins mid-emote is told too (E.liveFor)
E.live = {} :: { [number]: any }

-- ── sound ───────────────────────────────────────────────────────────
--[[
	The ids are the owner's to supply (no catalog or copyrighted audio). An id
	of 0 plays nothing, except the thump, which falls back to a slowed-down
	Config.SOUNDS.DESK_FLIP (her own upload, a wall impact): low and short
	enough to read as a fist on a chest.
]]
local function soundFor(field: string?): (number, number, number)
	local CH = (Config :: any).MECHANICS and (Config :: any).MECHANICS.CHANT or {}
	local id = tonumber(field and CH[field]) or 0
	-- SOUNDS (2026-10-18): a per-sound trim, CHANT.VOLUMES[field] (default 0.6)
	if id > 0 then return id, tonumber(CH.VOLUMES and CH.VOLUMES[field]) or 0.6, 1 end
	if field == "THUMP_ID" or field == "DRUM_ID" then
		local s = Config.SOUNDS and Config.SOUNDS.DESK_FLIP
		if s and s.id then
			return s.id, if field == "DRUM_ID" then 0.18 else 0.3, if field == "DRUM_ID" then 0.9 else 0.55
		end
	end
	return 0, 0, 1
end

function E.makeSound(host: Instance, field: string?, looped: boolean): Sound?
	local id, vol, speed = soundFor(field)
	if id <= 0 then return nil end
	local s = Instance.new("Sound")
	s.Name = "MECH_" .. tostring(field)
	s.SoundId = "rbxassetid://" .. tostring(id)
	s.Volume = vol
	s.PlaybackSpeed = speed
	s.Looped = looped
	s.RollOffMaxDistance = 70
	s.RollOffMinDistance = 8
	s.Parent = host
	return s
end

--[[
	Play an emote on `model` for `seconds`. Returns a handle:
	    handle.stop()   end it now (idempotent); the Animator has the rig back
	                    on its next frame
	    handle.alive    false once stopped
	    handle.beats    how many beat steps have landed
	`onBeat(i)` is called on every beat step (server clock).

	A Transform written on one machine is seen on that machine only (the
	engine replicates animation TRACKS, not joint transforms — measured
	2026-10-03: the owner's client had the fist on the chest while the
	server still saw the arm at rest). So EVERY client drives the rig
	locally, told through E.notifyAll; the server drives it too when it is an
	NPC (its own copy, which is what the tests read), and keeps the clock and
	the sounds either way.
]]
-- OCT6 OWNER: opts.noLoop = no loop sound (the floor chant already plays
-- the owner's thump-hum recording once through the SoundBank)
function E.play(model: Model, id: string, seconds: number, onBeat: ((number) -> ())?, opts: any?): any
	local def = E.EMOTES[id]
	if not def then return nil end
	local owner = Players:GetPlayerFromCharacter(model)
	local host = model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso") or model.PrimaryPart
	local one = host and def.sound and E.makeSound(host, def.sound, false) or nil
	local loop = host and def.loopSound and not (opts and opts.noLoop) and E.makeSound(host, def.loopSound, true) or nil
	if loop then loop:Play() end
	E.serial = (E.serial or 0) + 1
	local serial = E.serial
	local h = Poses.drive(model, id, seconds, {
		write = owner == nil,
		onBeat = function(n)
			if one then one.TimePosition = 0 one:Play() end
			if onBeat then onBeat(n) end
		end,
		onStop = function()
			E.live[serial] = nil
			if one then one:Destroy() end
			if loop then loop:Destroy() end
			if E.notifyAll then E.notifyAll({ kind = "emote_drive", stop = true, serial = serial, model = model }) end
		end,
	})
	if not h then return nil end
	h.serial = serial
	h.owner = owner
	E.live[serial] = { id = id, seconds = seconds, model = model, t0 = os.clock(), handle = h }
	if E.notifyAll then
		E.notifyAll({ kind = "emote_drive", id = id, seconds = seconds, serial = serial, model = model })
	end
	return h
end

--[[
	B20: the drive packets for everything emoting right now, with the time
	that is LEFT (a joiner's client starts the pose there; the beat phase may
	be a fraction off, which nobody can see). Mechanics sends them on
	PlayerAdded.
]]
function E.liveFor(): { any }
	local out = {}
	for serial, d in pairs(E.live) do
		local left = d.seconds - (os.clock() - d.t0)
		if d.model.Parent and d.handle.alive ~= false and left > 0.3 then
			table.insert(out, { kind = "emote_drive", id = d.id, seconds = left, serial = serial, model = d.model, rejoin = true })
		else
			E.live[serial] = nil
		end
	end
	return out
end

-- ── THE EZ CROWN ────────────────────────────────────────────────────
--[[
	A gold crown with EZ on the front, welded to the head. Parts for now — a
	Blender TODO in ISSUES.md. Weld with C0 (not WeldConstraint: those record
	their offset late). Massless and non-colliding so it never changes how
	the character moves; CanQuery off so it never blocks a click.
]]
local GOLD = Color3.fromRGB(245, 179, 1)
local NAVY = Color3.fromRGB(10, 18, 34)

-- Batch 12 (2026-10-04): the Blender crown (shared/PropMesh), guarded
local PropMesh: any = (function()
	local ok, mod = pcall(function() return require(Shared:WaitForChild("PropMesh", 5) :: ModuleScript) end)
	return if ok then mod else nil
end)()

-- 2026-10-15 (Studio verify): above meshCrown, which calls it for the EZ plate;
-- below it, `bit` was a nil global there and the mesh crown always fell back to Parts
local function bit(model: Model, name: string, size: Vector3, colour: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = colour
	p.Material = Enum.Material.SmoothPlastic
	p.Reflectance = 0.15
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Massless = true
	p.CastShadow = false
	p.Anchored = false
	p.Parent = model
	return p
end

--[[
	The Blender crown (EZC_Crown: a gold band, six points with pearls,
	rubies, a shield plate on the front), fitted to the head that is there:
	the band's inner wall is scaled to the ellipse through the head's
	measured outline (HeadFit.ring) at the band's height, the band to the
	measured band height. The EZ stays a SurfaceGui, on an invisible Plate
	just proud of the mesh's shield. nil if there is no mesh (the Parts
	crown below is the fallback) or no HeadFit.
]]
local function meshCrown(head: BasePart, HeadFit: any): Model?
	if not (PropMesh and HeadFit and PropMesh.has("EZC_Crown")) then return nil end
	local L = HeadFit.landmarks(head)
	local bandH = math.clamp((L.topY - L.eyeY) * 0.45, 0.16, 0.42)
	local seat = L.topY - bandH * 0.8
	local ring = HeadFit.ring(head, seat + bandH * 0.3, 24)
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, e in ipairs(ring) do
		local px, pz = math.sin(e.a) * e.r, -math.cos(e.a) * e.r
		x0, x1, z0, z1 = math.min(x0, px), math.max(x1, px), math.min(z0, pz), math.max(z1, pz)
	end
	local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
	local rx, rz = (x1 - x0) / 2 + 0.005, (z1 - z0) / 2 + 0.005
	-- 2026-10-15 (Studio verify): an outline an ellipse cannot follow (a wide
	-- dynamic head measured 0.45 front/back, 0.71 at the sides: the band stood
	-- 0.15 off it) gets the Parts crown, whose segments follow the outline
	for _, e in ipairs(ring) do
		local px, pz = math.sin(e.a) * e.r - cx, -math.cos(e.a) * e.r - cz
		local q = math.sqrt((px / rx) ^ 2 + (pz / rz) ^ 2)
		if q > 1e-3 and math.abs((1 / q - 1) * math.sqrt(px * px + pz * pz)) > 0.11 then return nil end
	end
	-- the template: inner radius 1.0, band 0.6 tall, EZC_Band centred 0.3 up
	local m = PropMesh.clone("EZC_Crown", "EZC_Band", Vector3.new(0, 0.3, 0))
	if not m then return nil end
	m.Name = "MECH_EZCrown"
	PropMesh.scale(m, Vector3.new(rx, bandH / 0.6, rz))
	m:PivotTo(head.CFrame * CFrame.new(cx, seat, cz))
	for _, p in ipairs(PropMesh.parts(m)) do
		p.Reflectance = 0.15
		p.CastShadow = false
		local off = head.CFrame:ToObjectSpace(p.CFrame)
		p.Anchored = false
		p.Massless = true
		local w = Instance.new("Weld")
		w.Part0 = head
		w.Part1 = p
		w.C0 = off
		w.Parent = p
	end
	local shield = m:FindFirstChild("EZC_Plate", true) :: BasePart?
	if shield then
		local plate = bit(m, "Plate", Vector3.new(shield.Size.X * 0.86, shield.Size.Y * 0.84, 0.02), GOLD)
		plate.Transparency = 1
		local off = head.CFrame:ToObjectSpace(shield.CFrame * CFrame.new(0, 0, -(shield.Size.Z / 2 + 0.012)))
		plate.CFrame = head.CFrame * off
		local w = Instance.new("Weld")
		w.Part0 = head
		w.Part1 = plate
		w.C0 = off
		w.Parent = plate
		local g = Instance.new("SurfaceGui")
		g.Name = "EZ"
		g.Face = Enum.NormalId.Front
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 120
		g.LightInfluence = 0
		g.Parent = plate
		local t = Instance.new("TextLabel")
		t.Name = "Text"
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 1)
		t.Text = "EZ"
		t.Font = Enum.Font.GothamBlack
		t.TextColor3 = NAVY
		t.TextWrapped = true
		t.TextScaled = true
		t.Parent = g
	end
	-- what the fit was, for the tests (head space)
	m:SetAttribute("BSMesh", "EZC_Crown")
	m:SetAttribute("FitCentre", Vector3.new(cx, seat + bandH * 0.3, cz))
	m:SetAttribute("FitRadii", Vector3.new(rx, bandH, rz))
	m:SetAttribute("FitBottom", seat)
	m.Parent = head.Parent
	return m
end

function E.buildCrown(head: BasePart): Model
	do
		local okH, HeadFit = pcall(function()
			return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HeadFit", 2))
		end)
		local okM, mesh = pcall(meshCrown, head, okH and HeadFit or nil)
		if okM and mesh then return mesh end
		if not okM then warn("[MechanicsEmotes] the mesh crown did not fit: " .. tostring(mesh)) end
	end
	local m = Instance.new("Model")
	m.Name = "MECH_EZCrown"
	local w = math.max(head.Size.X, head.Size.Z, 0.8)
	local r = w * 0.5 + 0.04
	local bandH = math.max(head.Size.Y * 0.22, 0.22)
	local seat = head.Size.Y * 0.38
	local n = 12
	--[[
		W4 (2026-10-03 playtest): fitted to the head that is there, not its
		Size box. On the owner's big furry cat the old ring (Size-wide, on
		the box's top) was 1.83 across, floating round a head much narrower
		up there. Now it sinks onto the crown of the head (Shared/HeadFit's
		measured top) and each segment sits on the measured outline.
	]]
	local radii = table.create(n, r)
	do
		local ok, HeadFit = pcall(function()
			return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HeadFit", 2))
		end)
		if ok and HeadFit then
			local fitted, err = pcall(function()
				local L = HeadFit.landmarks(head)
				bandH = math.clamp((L.topY - L.eyeY) * 0.45, 0.16, 0.42)
				seat = L.topY - bandH * 0.8
				local ring = HeadFit.ring(head, seat + bandH * 0.3, n)
				for i = 1, n do radii[i] = ring[i].r + 0.045 end
			end)
			if not fitted then warn("[MechanicsEmotes] the crown did not fit: " .. tostring(err)) end
		end
	end
	local parts = {}
	for i = 0, n - 1 do
		local a = i / n * 2 * math.pi
		local ri = radii[i + 1]
		local segW = 2 * math.pi * ri / n + 0.03
		local seg = bit(m, "Band", Vector3.new(segW, bandH, 0.08), GOLD)
		-- radii[k] is measured toward (sin a, -cos a); this ring turns the other way round
		local off = CFrame.new(0, seat + bandH / 2, 0) * CFrame.Angles(0, -a, 0) * CFrame.new(0, 0, -ri)
		table.insert(parts, { seg, off })
		if i % 2 == 0 then
			local spike = bit(m, "Point", Vector3.new(0.1, bandH * 1.1, 0.1), GOLD)
			local soff = CFrame.new(0, seat + bandH + bandH * 0.5, 0) * CFrame.Angles(0, -a, 0)
				* CFrame.new(0, 0, -ri) * CFrame.Angles(0, 0, math.rad(45))
			table.insert(parts, { spike, soff })
		end
	end
	r = radii[1]
	w = math.min(w, (radii[4] + radii[10]))
	-- the plate on the front with EZ on it
	local plate = bit(m, "Plate", Vector3.new(w * 0.62, bandH * 1.5, 0.06), GOLD)
	local poff = CFrame.new(0, seat + bandH * 0.75, -r - 0.05)
	table.insert(parts, { plate, poff })
	local g = Instance.new("SurfaceGui")
	g.Name = "EZ"
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 120
	g.LightInfluence = 0
	g.Parent = plate
	local t = Instance.new("TextLabel")
	t.Name = "Text"
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Text = "EZ"
	t.Font = Enum.Font.GothamBlack
	t.TextColor3 = NAVY
	t.TextWrapped = true
	t.TextScaled = true
	t.Parent = g
	for _, pr in ipairs(parts) do
		local p, off = pr[1], pr[2]
		p.CFrame = head.CFrame * off
		local wd = Instance.new("Weld")
		wd.Part0 = head
		wd.Part1 = p
		wd.C0 = off
		wd.Parent = p
	end
	m.Parent = head.Parent
	return m
end

return E
