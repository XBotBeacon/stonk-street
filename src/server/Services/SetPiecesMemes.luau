--!nonstrict
--[[
	SetPiecesMemes — EVENTS BATCH (2026-10-02). Six more scenes for SetPieces,
	from this month's memes (docs/MEMES_2026_09.md). Not a service: an
	extension of SetPieces' own class, installed by the last lines of
	SetPieces.luau, which hands over the helpers it keeps local (part, flat,
	the colours...). Everything here uses SetPieces' own machinery: _visitor
	and _visitorLeave for the lift, _nav / _plan / _standOff for the floor,
	_banner for the named banner, _track / _undressAfter / dressToken for the
	bell. So the bell takes all of it, exactly as it takes the chimp.

	  CUFFS          (prank, quiet row) an officer comes up, walks to somebody,
	                 cuffs them in cuffs four sizes too big, and the cuffs slide
	                 straight off onto the floor. They stay there till the bell.
	                 (The month's SpongeBob-handcuffs revival.)
	  RACCOON        (prank, quiet row) a short, round raccoon on long thin legs
	                 waddles out of the lift to somebody's desk at 3 studs a
	                 second, climbs up and sits on it. SHOO makes him leave, at
	                 exactly the same speed; pressing it again tells you so.
	                 (Jimothy, without the name.)
	  THINGS_TO_SAY  (scene) a mentor nobody booked (NPC_Pitchman) sets up a
	                 flipchart: THINGS TO SAY TO YOUR RISK MANAGER, a new page
	                 every PAGE s, four interns facing it. (The "Things to Say"
	                 hustle-list format.)
	  SPOOKY_SEASON  (scene) Halloween a month early: a pumpkin on every desk,
	                 an orange wash, and a ghost — an intern under a sheet —
	                 who walks up behind each person in turn and stands there.
	  THROWBACK      (scene, quiet row) the office TV cuts to a player's
	                 headshot under WHAT I LOOKED LIKE WHEN, captioned with
	                 their worst trade today. (The "What I Looked Like When"
	                 format; the TV half is client/UI/Throwback.)

	Records the tests read: cuffRec, raccoonRec, mentorRec, spookyRec,
	throwbackRec. Each carries the dressToken it was born under; a record
	from before the bell is dead.

	Parts props here (the raccoon, the cuffs, the pumpkins, the flipchart, the
	sheet) are Blender TODOs in ISSUES.md: the owner prefers Blender hero props.
]]

local Players = game:GetService("Players")

-- Batch 12 (2026-10-04): the Blender meshes (shared/PropMesh). Guarded: if
-- the module or the PropLibrary entry is missing, every builder here falls
-- back to its Parts version.
local PropMesh: any = (function()
	local ok, mod = pcall(function()
		return require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("PropMesh", 5) :: ModuleScript)
	end)
	return if ok then mod else nil
end)()

-- (2026-10-21): an NPC going to a moving player follows her LIVE position
local Chase: any = require(script.Parent:WaitForChild("Chase"))
local Config: any = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))

return function(SetPieces: any, H: any)
	local part, flat, yawAlong, num = H.part, H.flat, H.yawAlong, H.num
	local FLOOR_CENTRE: Vector3 = H.FLOOR_CENTRE
	local NAVY, GOLD, WHITE, INK, METAL = H.NAVY, H.GOLD, H.WHITE, H.INK, H.METAL
	local SP = H.SP or {}
	local Names = H.Names

	local function rootOf(plr: Player): BasePart?
		local c = plr.Character
		local hum = c and c:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then return nil end
		return c:FindFirstChild("HumanoidRootPart") :: BasePart?
	end

	local function anyone(target: Player?): Player?
		if target then return if rootOf(target) then target else nil end
		local pool = {}
		for _, p in ipairs(Players:GetPlayers()) do
			if rootOf(p) then table.insert(pool, p) end
		end
		if #pool == 0 then return nil end
		return pool[math.random(1, #pool)]
	end

	-- one line to one player (Alerts' toast strip)
	function SetPieces:_toastTo(plr: Player, text: string)
		self.market:FireClient(plr, { phase = "toast", id = "SETPIECE_TOAST", text = text, hold = 3.6 })
		self.toastLog = self.toastLog or {}
		table.insert(self.toastLog, { at = os.clock(), to = plr.Name, text = text })
		if #self.toastLog > 40 then table.remove(self.toastLog, 1) end
	end

	-- Words on a part's face at a fixed pixel size (PixelsPerStud, so they
	-- scale with the world, never with the zoom).
	local function faceText(p: BasePart, face: Enum.NormalId, ppsd: number): Frame
		local g = Instance.new("SurfaceGui")
		g.Face = face
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = ppsd
		g.LightInfluence = 0
		g.Parent = p
		local f = Instance.new("Frame")
		f.BackgroundTransparency = 1
		f.Size = UDim2.fromScale(1, 1)
		f.Parent = g
		return f
	end

	local function label(parent: Instance, text: string, font: Enum.Font, colour: Color3, size: number,
		pos: UDim2, dim: UDim2, xAlign: Enum.TextXAlignment?): TextLabel
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		-- wrapped first, then scaled (HANDOFF §2): fixed sizes here
		t.TextWrapped = true
		t.TextScaled = false
		t.Font = font
		t.TextSize = size
		t.TextColor3 = colour
		t.TextXAlignment = xAlign or Enum.TextXAlignment.Left
		t.Text = text
		t.Position = pos
		t.Size = dim
		t.Parent = parent
		return t
	end

	-- A clear patch of floor `size` (X wide, Z deep) nearest `near`, on the
	-- nav grid's points, facing yaw 0 or pi/2. Returns its floor-level CFrame.
	function SetPieces:_patch(size: Vector3, near: Vector3): CFrame?
		local params = self:_overlapParams()
		local rparams = self:_rayParams()
		local nav = self:_nav(1.6)
		local keys = {}
		for k in pairs(nav.ok) do
			table.insert(keys, { k = k, d = flat(nav.pos[k] - near).Magnitude })
		end
		table.sort(keys, function(a, b) return a.d < b.d end)
		for _, e in ipairs(keys) do
			local c = nav.pos[e.k]
			-- nothing parks in front of the lift
			if c.Z < 32 then
				for _, yaw in ipairs({ 0, math.pi / 2, math.pi, -math.pi / 2 }) do
					local cf = CFrame.new(c.X, 0, c.Z) * CFrame.Angles(0, yaw, 0)
					if self:_boxClear(cf * CFrame.new(0, 0.35 + 1.8, 0), Vector3.new(size.X, 3.6, size.Z), params) then
						local ok = true
						for _, o in ipairs({ Vector3.new(-size.X / 2, 0, -size.Z / 2), Vector3.new(size.X / 2, 0, size.Z / 2),
							Vector3.new(-size.X / 2, 0, size.Z / 2), Vector3.new(size.X / 2, 0, -size.Z / 2) }) do
							local w = cf * o
							if not self:_floorUnder(w.X, w.Z, rparams) then ok = false break end
						end
						if ok then return cf end
					end
				end
			end
		end
		return nil
	end

	-- ═══════════════════════════════════════════════════════════════════
	-- THE CUFFS
	-- ═══════════════════════════════════════════════════════════════════
	local CUFF_R = 0.62        -- ring radius; a wrist is ~0.25 across
	local CUFF_SEGS = 12

	-- One cuff: an invisible hub with a ring of metal segments welded to it.
	-- Batch 12: the Blender cuff (CUF_Cuff: the steel band, ratchet teeth,
	-- hinge, lock box, the chain's eye) welded to the hub, centred on its
	-- ring; the segments are the fallback.
	local function buildCuff(model: Model, name: string, at: CFrame): BasePart
		local hub = part({ Name = name, Size = Vector3.new(0.2, 0.2, 0.2), CFrame = at, Transparency = 1 })
		hub.Parent = model
		local mesh = PropMesh and PropMesh.attach("CUF_Cuff", hub, { ref = "CUF_Ring" })
		if mesh then
			mesh.Name = "CUF_Mesh"
			local att = Instance.new("Attachment")
			att.Name = "CUF_Chain"
			att.Position = Vector3.new(0, 0, -CUFF_R - 0.25)
			att.Parent = hub
			return hub
		end
		local seg = 2 * math.pi * CUFF_R / CUFF_SEGS + 0.04
		for i = 0, CUFF_SEGS - 1 do
			local a = i / CUFF_SEGS * 2 * math.pi
			local s = part({ Name = "CUF_Seg", Size = Vector3.new(seg, 0.24, 0.13),
				CFrame = at * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -CUFF_R),
				Color = METAL, Material = Enum.Material.Metal, Reflectance = 0.25 })
			s.Anchored = false
			s.Massless = true
			s.Parent = model
			local w = Instance.new("Weld")
			w.Part0 = hub
			w.Part1 = s
			w.C0 = hub.CFrame:ToObjectSpace(s.CFrame)
			w.Parent = s
		end
		-- the keyhole block, so it reads as a cuff and not a bangle
		local lock = part({ Name = "CUF_Lock", Size = Vector3.new(0.32, 0.36, 0.22),
			CFrame = at * CFrame.new(0, 0, -CUFF_R - 0.08), Color = METAL, Material = Enum.Material.Metal })
		lock.Anchored = false
		lock.Massless = true
		lock.Parent = model
		local lw = Instance.new("Weld")
		lw.Part0 = hub
		lw.Part1 = lock
		lw.C0 = hub.CFrame:ToObjectSpace(lock.CFrame)
		lw.Parent = lock
		local att = Instance.new("Attachment")
		att.Name = "CUF_Chain"
		att.Position = Vector3.new(0, 0, -CUFF_R - 0.2)
		att.Parent = hub
		return hub
	end

	-- Cuffs on both of `plr`'s wrists: hubs welded to the hands (a Weld with
	-- C0, in the hub), a visible chain between them. nil if no hands.
	function SetPieces:_cuffsOn(plr: Player): Model?
		local char = plr.Character
		if not char then return nil end
		local hands = {
			char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm"),
			char:FindFirstChild("LeftHand") or char:FindFirstChild("Left Arm"),
		}
		if not hands[1] or not hands[2] then return nil end
		local model = Instance.new("Model")
		model.Name = "CUF_Cuffs_" .. plr.Name
		model:SetAttribute("BSOwner", plr.Name)
		local hubs = {}
		for i, hand in ipairs(hands) do
			local h = hand :: BasePart
			-- round the wrist: the hand's own up axis through the ring; R6 arms
			-- are 2 long, so the ring sits near the bottom of the arm there
			local drop = if h.Size.Y > 1.4 then -h.Size.Y / 2 + 0.35 else 0.15
			local hub = buildCuff(model, "CUF_Hub" .. i, h.CFrame * CFrame.new(0, drop, 0))
			hub.Anchored = false
			hub.Massless = true
			local w = Instance.new("Weld")
			w.Name = "CUF_Wrist"
			w.Part0 = h
			w.Part1 = hub
			w.C0 = h.CFrame:ToObjectSpace(hub.CFrame)
			w.Parent = hub
			hubs[i] = hub
		end
		local rope = Instance.new("RopeConstraint")
		rope.Name = "CUF_ChainLink"
		rope.Attachment0 = hubs[1]:FindFirstChild("CUF_Chain")
		rope.Attachment1 = hubs[2]:FindFirstChild("CUF_Chain")
		rope.Length = 2.4
		rope.Visible = true
		rope.Thickness = 0.12
		rope.Color = BrickColor.new("Medium stone grey")
		rope.Parent = hubs[1]
		model.Parent = self:_stageFolder()
		self:_track(model)
		return model
	end

	-- They slide off: each hub lets go of its wrist and is eased down to the
	-- floor under it, lying flat. Anchored there till the bell.
	function SetPieces:_cuffsOff(model: Model)
		local rp = self:_rayParams()
		local hubs = {}
		for _, hub in ipairs(model:GetChildren()) do
			if hub:IsA("BasePart") and string.sub(hub.Name, 1, 7) == "CUF_Hub" then
				local w = hub:FindFirstChild("CUF_Wrist")
				local from = hub.CFrame
				if w then w:Destroy() end
				hub.Anchored = true
				hub.CFrame = from
				local hit = workspace:Raycast(from.Position + Vector3.new(0, 0.5, 0), Vector3.new(0, -12, 0), rp)
				local y = if hit then hit.Position.Y else 0
				local yaw = select(2, from:ToEulerAnglesYXZ())
				table.insert(hubs, { hub = hub, from = from,
					to = CFrame.new(from.X, y + 0.13, from.Z) * CFrame.Angles(0, yaw, 0) })
			end
		end
		local t0 = os.clock()
		while true do
			local a = math.clamp((os.clock() - t0) / 0.45, 0, 1)
			local e = a * a
			for _, h in ipairs(hubs) do
				if h.hub.Parent then h.hub.CFrame = h.from:Lerp(h.to, e) end
			end
			if a >= 1 then break end
			task.wait()
		end
	end

	function SetPieces:cuffs(target: Player?): Player?
		local C = SP.CUFFS or {}
		local cur = self.cuffRec
		if cur and not cur.gone and cur.token == self.dressToken then return nil end
		local plr = anyone(target)
		if not plr then return nil end
		local token = self.dressToken
		local rec = { victim = plr.Name, model = nil, cuffs = nil, on = false, off = false,
			reached = nil, gone = false, token = token, route = {}, why = nil }
		-- B10 (2026-10-04): his route and why he stopped, for the test's log
		local function note(what: string, at: Vector3?)
			table.insert(rec.route, { t = os.clock(), what = what, at = at })
			if #rec.route > 40 then table.remove(rec.route, 1) end
		end
		rec.note = note
		self.cuffRec = rec
		task.spawn(function()
			local alive = function() return self.dressToken == token and self.cuffRec == rec end
			local m = self:_visitor("SET_Officer", alive, num(C.WALK_SPEED, 11))
			if not m then rec.why = "no officer (visitor refused)" rec.gone = true return end
			rec.model = m
			note("out of the lift", m:GetPivot().Position)
			local aliveM = function() return alive() and m.Parent ~= nil end
			local reach = num(C.REACH, 3.2)
			-- after them: they may be walking. (2026-10-21): two legs of a path
			-- to where she WAS still ran to that spot; Chase watches her live
			-- position while he walks and re-plans when she drifts. Nowhere
			-- clear to stand near her (wedged at a desk) MAX_FAILS times in a
			-- row: he gives up (he never walks INTO her; a walk that times out
			-- would snap him there).
			rec.chase = {}
			local _, chaseWhy = Chase.run(self, m, {
				target = function()
					local r = rootOf(plr)
					return if r then r.Position else nil
				end,
				alive = aliveM,
				reach = reach,
				slack = 0.4,
				radii = { reach - 0.8, reach, reach + 1.2, reach + 2.4 },
				-- B10: the grid takes in wherever they stand (ROAM stops at x -30)
				nav = function(goal)
					return self:_nav(1.6, if self._roamWith then self:_roamWith(goal) else nil)
				end,
				-- PRELIVE (2026-10-22): Chase keeps one grid per chase; a new one
				-- only when these bounds change (she walks out of / back into ROAM)
				navKey = function(goal)
					local b = if self._roamWith then self:_roamWith(goal) else nil
					return if b then ("%.1f,%.1f,%.1f,%.1f"):format(b.min.X, b.min.Z, b.max.X, b.max.Z) else "ROAM"
				end,
				move = function(path, legAlive) return self:_walkPath(m, path, legAlive) end,
				deadline = 20,
				stats = rec.chase,
				log = note,
			})
			if chaseWhy == "unreachable" then rec.why = rec.why or "no path" end
			if chaseWhy == "timeout" then rec.why = rec.why or "deadline" end
			if not aliveM() then return end
			local root = rootOf(plr)
			if root and flat(root.Position - m:GetPivot().Position).Magnitude > reach + 3 then
				note(("too far: %.1f"):format(flat(root.Position - m:GetPivot().Position).Magnitude), m:GetPivot().Position)
				rec.why = rec.why or "too far"
				root = nil   -- could not get close enough; he goes back down
			end
			if root then
				rec.reached = flat(root.Position - m:GetPivot().Position).Magnitude
				self:_face(m, root.Position, 0.3)
				rec.cuffs = self:_cuffsOn(plr)
				rec.on = rec.cuffs ~= nil
			end
			local name = Names.upperForUser(plr.Name)
			if rec.on then
				self:_banner({ id = "CUFFS", label = "COMPLIANCE",
					text = ("COMPLIANCE HAS DETAINED %s"):format(name),
					blurb = "The cuffs are a size XXL.", who = plr.Name }, alive)
				task.wait(num(C.HOLD, 4))
				if not aliveM() then return end
				if rec.cuffs and rec.cuffs.Parent then self:_cuffsOff(rec.cuffs) end
				rec.off = true
				self:_banner({ id = "CUFFS_OFF", label = "COMPLIANCE",
					text = ("%s HAS WALKED OUT OF THE CUFFS"):format(name),
					blurb = "Compliance is ordering a smaller size.", who = plr.Name }, alive)
				-- he looks down at them, for a while
				if rec.cuffs and rec.cuffs.Parent then
					self:_face(m, rec.cuffs:GetPivot().Position, 0.4)
				end
				task.wait(2.5)
			end
			if not aliveM() then return end
			self:_visitorLeave(m, aliveM)
			rec.gone = true
		end)
		return plr
	end

	-- ═══════════════════════════════════════════════════════════════════
	-- THE RACCOON
	-- ═══════════════════════════════════════════════════════════════════
	local FUR = Color3.fromRGB(118, 114, 116)
	local FUR_LIGHT = Color3.fromRGB(196, 190, 186)
	local FUR_DARK = Color3.fromRGB(38, 36, 40)

	local function blob(model: Model, name: string, size: Vector3, colour: Color3, cf: CFrame): Part
		local p = part({ Name = name, Size = size, CFrame = cf, Color = colour, Material = Enum.Material.Fabric })
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
		p.Parent = model
		return p
	end

	-- Short and round on long thin legs, facing -Z, soles at y = 0. Parts for
	-- now (Blender TODO). About 1.6 tall and 2.1 long.
	local function buildRaccoon(): Model
		-- Batch 12: the Blender raccoon, in this builder's frame (its
		-- RCN_Head is centred where the Parts head was)
		-- OCT6 F3b: the rebuilt raccoon (batch F3b: hunched, short legs,
		-- has RCN_Muzzle) is found from its nose, centred at (0, 0.52,
		-- -1.255) with the soles on 0; the batch-12 one still from its head
		local tpl = PropMesh and PropMesh.template("RCN_Raccoon")
		local fresh = tpl and tpl:FindFirstChild("RCN_Muzzle", true) ~= nil
		local mesh = PropMesh and (if fresh
			then PropMesh.clone("RCN_Raccoon", "RCN_Nose", Vector3.new(0, 0.52, -1.255))
			else PropMesh.clone("RCN_Raccoon", "RCN_Head", Vector3.new(0, 0.55 + 0.78, -0.82)))
		if mesh then
			mesh.Name = "RCN_Raccoon"
			PropMesh.material(mesh, Enum.Material.Fabric, { "Eye", "Glint", "Nose" })
			return mesh
		end
		local m = Instance.new("Model")
		m.Name = "RCN_Raccoon"
		local o = CFrame.new()
		local legY = 0.55
		local body = blob(m, "RCN_Body", Vector3.new(1.35, 1.0, 1.55), FUR, o * CFrame.new(0, legY + 0.42, 0))
		blob(m, "RCN_Belly", Vector3.new(1.0, 0.6, 1.2), FUR_LIGHT, o * CFrame.new(0, legY + 0.2, -0.05))
		local head = blob(m, "RCN_Head", Vector3.new(0.82, 0.68, 0.72), FUR, o * CFrame.new(0, legY + 0.78, -0.82))
		blob(m, "RCN_Cheeks", Vector3.new(0.9, 0.36, 0.5), FUR_LIGHT, head.CFrame * CFrame.new(0, -0.1, -0.16))
		-- the mask and the eyes
		blob(m, "RCN_Mask", Vector3.new(0.78, 0.2, 0.3), FUR_DARK, head.CFrame * CFrame.new(0, 0.05, -0.26))
		for _, x in ipairs({ -0.17, 0.17 }) do
			blob(m, "RCN_Eye", Vector3.new(0.09, 0.09, 0.06), Color3.fromRGB(240, 240, 236), head.CFrame * CFrame.new(x, 0.07, -0.4))
		end
		blob(m, "RCN_Snout", Vector3.new(0.3, 0.24, 0.34), FUR_LIGHT, head.CFrame * CFrame.new(0, -0.12, -0.38))
		blob(m, "RCN_Nose", Vector3.new(0.12, 0.09, 0.08), FUR_DARK, head.CFrame * CFrame.new(0, -0.07, -0.56))
		for _, x in ipairs({ -0.27, 0.27 }) do
			local ear = part({ Name = "RCN_Ear", Size = Vector3.new(0.2, 0.22, 0.08), Color = FUR_DARK,
				CFrame = head.CFrame * CFrame.new(x, 0.33, 0.04) * CFrame.Angles(0, 0, if x < 0 then 0.35 else -0.35),
				Material = Enum.Material.Fabric })
			ear.Parent = m
		end
		-- long thin legs (the gait is the whole character)
		for _, lx in ipairs({ -0.38, 0.38 }) do
			for _, lz in ipairs({ -0.45, 0.45 }) do
				part({ Name = "RCN_Leg", Shape = Enum.PartType.Cylinder, Size = Vector3.new(legY + 0.25, 0.16, 0.16),
					CFrame = o * CFrame.new(lx, (legY + 0.25) / 2, lz) * CFrame.Angles(0, 0, math.pi / 2),
					Color = FUR_DARK, Material = Enum.Material.Fabric }).Parent = m
			end
		end
		-- a ringed tail, up and back
		for i = 0, 5 do
			local c = if i % 2 == 0 then FUR_DARK else FUR_LIGHT
			blob(m, "RCN_Tail", Vector3.new(0.34 - i * 0.02, 0.34 - i * 0.02, 0.3), c,
				body.CFrame * CFrame.new(0, 0.12 + i * 0.1, 0.8 + i * 0.22))
		end
		m.WorldPivot = o
		return m
	end
	SetPieces.buildRaccoon = buildRaccoon

	-- Glide the raccoon along `pts` at `speed`, waddling (a roll and a bob).
	function SetPieces:_waddle(m: Model, pts: { Vector3 }, speed: number, alive: () -> boolean, y: number?): boolean
		local rec = self.raccoonRec
		return self:_glide(m, pts, speed, alive, nil, function(cf, step)
			local t = os.clock()
			local roll = math.sin(t * 7) * 0.09
			local bob = math.abs(math.sin(t * 7)) * 0.07
			m:PivotTo(cf * CFrame.new(0, (y or 0) + bob, 0) * CFrame.Angles(0, 0, roll))
			if rec then rec.travelled = (rec.travelled or 0) + step end
		end)
	end

	-- Up (or down) in a little arc over 0.6 s.
	local function hop(m: Model, from: CFrame, to: CFrame)
		local t0 = os.clock()
		while m.Parent do
			local a = math.clamp((os.clock() - t0) / 0.6, 0, 1)
			local cf = from:Lerp(to, a) * CFrame.new(0, math.sin(a * math.pi) * 0.9, 0)
			m:PivotTo(cf)
			if a >= 1 then break end
			task.wait()
		end
	end

	-- The desk nearest `plr`, and a clear spot on its top facing them.
	function SetPieces:_deskOf(plr: Player): (any?, CFrame?)
		local root = rootOf(plr)
		local desks = self:_desks()
		if #desks == 0 then return nil, nil end
		local pick, best = desks[1], math.huge
		if root then
			for _, d in ipairs(desks) do
				local dd = flat(d.top.Position - root.Position).Magnitude
				if dd < best then pick, best = d, dd end
			end
		else
			pick = desks[math.random(1, #desks)]
		end
		return pick, nil
	end

	function SetPieces:raccoon(target: Player?): Player?
		local R = SP.RACCOON or {}
		local cur = self.raccoonRec
		if cur and cur.state ~= "gone" and cur.token == self.dressToken then return nil end
		local plr = anyone(target)
		if not plr then return nil end
		local desk = self:_deskOf(plr)
		if not desk then return nil end
		local token = self.dressToken
		local speed = num(R.SPEED, 3.0)
		local rec = { victim = plr.Name, model = nil, state = "coming", desk = desk.model, token = token,
			shooedBy = nil, speeds = {}, travelled = 0, sitAt = nil, sat = nil }
		self.raccoonRec = rec
		task.spawn(function()
			local alive = function() return self.dressToken == token and self.raccoonRec == rec end
			local m = buildRaccoon()
			m:SetAttribute("BSVictim", plr.Name)
			rec.model = m
			-- where he sits: a clear patch of desktop, facing the victim.
			-- Integration pass (lane V's pumpkin rule): a traders' desk is full
			-- (no clear patch for his 1.35 x 3.47 footprint), so try the
			-- victim's desk full size, then 0.8, then 0.65; then the nearest
			-- other desk with room (the spare desks), facing the victim; never
			-- sit him through a monitor. No clear desk anywhere: no raccoon.
			local root = rootOf(plr)
			local faceTo = if root then root.Position else FLOOR_CENTRE
			local order = { desk }
			local others = {}
			for _, d in ipairs(self:_desks()) do
				if d.model ~= desk.model then table.insert(others, d) end
			end
			table.sort(others, function(a, b)
				return flat(a.top.Position - faceTo).Magnitude < flat(b.top.Position - faceTo).Magnitude
			end)
			for _, d in ipairs(others) do table.insert(order, d) end
			local seat, clear = nil, false
			local scale = 1
			for _, d in ipairs(order) do
				for _, k in ipairs({ 1, 0.8, 0.65 }) do
					if k ~= scale then m:ScaleTo(k) scale = k end
					local cf, ok = self:_deskSpot(d.top, m, faceTo)
					if ok then
						seat, clear = cf, true
						rec.desk = d.model
						break
					end
				end
				if clear then break end
			end
			rec.scale = scale
			if not clear or not seat then
				m:Destroy()
				rec.state = "gone"
				rec.noRoom = true
				warn("[SetPiecesMemes] THE RACCOON: no clear desktop anywhere; he stayed in the lift")
				return
			end
			rec.sitAt = seat
			rec.seatClear = clear
			self:_liftPulse(2.5)
			task.wait(1.1)
			if not alive() then return end
			m:PivotTo(CFrame.lookAt(self.liftOut, self.liftOut + Vector3.new(0, 0, -1)))
			m.Parent = self:_stageFolder()
			self:_track(m)
			-- SHOO. Anybody may press it; it changes nothing about his pace.
			local body = m:FindFirstChild("RCN_Body") :: BasePart
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "RCN_Shoo"
			prompt.ActionText = "SHOO"
			prompt.ObjectText = "THE RACCOON"
			prompt.HoldDuration = 0
			prompt.MaxActivationDistance = 12
			prompt.RequiresLineOfSight = false
			prompt.Parent = body
			rec.prompt = prompt
			prompt.Triggered:Connect(function(who)
				self:_shoo(rec, who)
			end)
			self:_banner({ id = "RACCOON", label = "THE RACCOON",
				text = ("A RACCOON IS HEADING FOR %s'S DESK"):format(Names.upperForUser(plr.Name)),
				blurb = "He is not in a hurry.", who = plr.Name }, alive)

			local nav = self:_nav(1.6)
			local path, floorSpot = self:_standOff(nav, self.liftOut, flat(seat.Position), { 1.6, 2.2, 2.8, 3.6, 4.6 }, 10)
			path = path or { self.liftOut, flat(seat.Position) }
			floorSpot = floorSpot or flat(seat.Position)
			rec.floorSpot = floorSpot
			local t0 = os.clock()
			local d0 = rec.travelled
			if not self:_waddle(m, path, speed, function() return alive() and rec.state == "coming" end) then
				if alive() and rec.state == "leaving" then
					self:_raccoonHome(rec)
				end
				return
			end
			local dt = os.clock() - t0
			if dt > 0.5 then table.insert(rec.speeds, (rec.travelled - d0) / dt) end
			-- up onto the desk, facing them
			hop(m, m:GetPivot(), seat)
			if not alive() then return end
			rec.sat = os.clock()   -- he is up there, whatever happens next
			if rec.state == "coming" then
				rec.state = "sitting"
			end
			-- sat until shooed, the bell, or MAX_SECONDS
			local untilT = os.clock() + num(R.MAX_SECONDS, 75)
			while alive() and rec.state == "sitting" and os.clock() < untilT do
				-- he breathes; that is all he does
				local b = math.sin(os.clock() * 1.6) * 0.03
				m:PivotTo(seat * CFrame.new(0, b, 0))
				task.wait(0.1)
			end
			if not alive() then return end
			rec.state = "leaving"
			self:_raccoonHome(rec)
		end)
		return plr
	end

	-- Down off the desk and back to the lift, at the speed he came.
	function SetPieces:_raccoonHome(rec: any)
		local m = rec.model
		local token = rec.token
		local alive = function() return self.dressToken == token and self.raccoonRec == rec end
		if not m or not m.Parent then rec.state = "gone" return end
		local here = m:GetPivot()
		if rec.sat then
			local fs = rec.floorSpot or flat(here.Position)
			hop(m, here, CFrame.lookAt(Vector3.new(fs.X, 0, fs.Z), Vector3.new(self.liftOut.X, 0, self.liftOut.Z)))
		end
		if not alive() then return end
		local nav = self:_nav(1.6)
		local from = flat(m:GetPivot().Position)
		local path = self:_plan(nav, from, self.liftOut) or { from, self.liftOut }
		local t0 = os.clock()
		local d0 = rec.travelled
		if not self:_waddle(m, path, num((SP.RACCOON or {}).SPEED, 3.0), alive) then return end
		local dt = os.clock() - t0
		if dt > 0.5 then table.insert(rec.speeds, (rec.travelled - d0) / dt) end
		self:_liftPulse(2.0)
		task.wait(0.9)
		if not alive() then return end
		self:_waddle(m, { flat(m:GetPivot().Position), self.liftIn }, num((SP.RACCOON or {}).SPEED, 3.0), alive)
		if m.Parent then m:Destroy() end
		self:_untrack(m)
		rec.state = "gone"
	end

	function SetPieces:_shoo(rec: any, who: Player?)
		if self.raccoonRec ~= rec or rec.token ~= self.dressToken then return end
		if rec.state == "sitting" or rec.state == "coming" then
			rec.state = "leaving"
			rec.shooedBy = who and who.Name or "?"
			self:_banner({ id = "RACCOON_SHOO", label = "THE RACCOON",
				text = "THE RACCOON IS LEAVING", blurb = "At his own pace.",
				who = rec.shooedBy }, function() return self.raccoonRec == rec end)
		elseif rec.state == "leaving" and who then
			rec.shooedAgain = (rec.shooedAgain or 0) + 1
			self:_toastTo(who, "HE HAS NOT SPED UP.")
		end
	end

	-- dev / tests: press SHOO as `who`
	function SetPieces:shooRaccoon(who: Player?)
		local rec = self.raccoonRec
		if not rec then return false end
		self:_shoo(rec, who)
		return true
	end

	-- ═══════════════════════════════════════════════════════════════════
	-- THINGS TO SAY
	-- ═══════════════════════════════════════════════════════════════════
	-- The flipchart: an easel, a pad, and a SurfaceGui page (PixelsPerStud).
	local function buildChart(): (Model, any)
		local m = Instance.new("Model")
		m.Name = "TTS_Flipchart"
		local o = CFrame.new()
		local wood = Color3.fromRGB(70, 56, 44)
		-- Batch 12: the Blender easel (legs, tray and markers, clamp, backing
		-- board, the used pages over the top); the page stays this Part
		local easel = PropMesh and PropMesh.clone("TTS_Easel", "TTS_EaselBoard", Vector3.new(0, 3.426, 0))
		if easel then
			easel.Name = "TTS_EaselMesh"
			easel.Parent = m
		end
		for _, x in ipairs(if easel then {} else { -1.0, 1.0 }) do
			-- centre = half-length * cos(tilt) + half-thickness * sin(tilt), so
			-- the foot's lowest corner rests ON the floor (2.6 sank it 0.09)
			part({ Name = "TTS_Leg", Size = Vector3.new(0.12, 5.4, 0.12), Color = wood,
				CFrame = o * CFrame.new(x, 2.69, 0.1) * CFrame.Angles(math.rad(-6), 0, 0) }).Parent = m
		end
		if not easel then
			part({ Name = "TTS_BackLeg", Size = Vector3.new(0.12, 5.2, 0.12), Color = wood,
				CFrame = o * CFrame.new(0, 2.54, 0.8) * CFrame.Angles(math.rad(14), 0, 0) }).Parent = m
			part({ Name = "TTS_Tray", Size = Vector3.new(2.4, 0.1, 0.3), Color = wood,
				CFrame = o * CFrame.new(0, 1.75, -0.05) }).Parent = m
		end
		local pad = part({ Name = "TTS_Pad", Size = Vector3.new(2.5, 3.1, 0.06), Color = Color3.fromRGB(250, 250, 246),
			CFrame = o * CFrame.new(0, 3.42, -0.06) * CFrame.Angles(math.rad(-6), 0, 0) })
		pad.Parent = m
		if not easel then
			part({ Name = "TTS_Clamp", Size = Vector3.new(2.6, 0.16, 0.14), Color = INK,
				CFrame = pad.CFrame * CFrame.new(0, 1.56, 0) }).Parent = m
		end
		-- OCT6 F3b (12.png: the page's bottom half grey). The batch-12 easel's
		-- backing board, clamp and used pages were rotated -6 deg about X in
		-- Blender where the pad leans +6 (the legs used the right lean, the
		-- flat parts the mirrored one), so the dark board crossed the page
		-- 0.3 studs below its centre and covered the bottom half. Here each
		-- flat part's thin axis is turned onto the pad's normal about its own
		-- centre, and the board is seated just behind the pad. A no-op once
		-- the fixed mesh (batch 17, assets/blender/props/batch12.py) is in.
		if easel then
			local n = pad.CFrame.LookVector
			for _, nm in ipairs({ "TTS_EaselBoard", "TTS_EaselPages" }) do
				local p = easel:FindFirstChild(nm, true)
				if p and p:IsA("BasePart") then
					local sz, cf = p.Size, p.CFrame
					local thin, ax = sz.X, cf.RightVector
					if sz.Y < thin then thin, ax = sz.Y, cf.UpVector end
					if sz.Z < thin then thin, ax = sz.Z, cf.LookVector end
					if ax:Dot(n) < 0 then ax = -ax end
					if ax:Dot(n) < math.cos(math.rad(2)) then
						local fix = CFrame.fromRotationBetweenVectors(ax, n)
						p.CFrame = CFrame.new(cf.Position) * fix * cf.Rotation
					end
					if nm == "TTS_EaselBoard" then
						local back = pad.CFrame * CFrame.new(0, 0, pad.Size.Z / 2 + thin / 2 + 0.01)
						p.CFrame = p.CFrame.Rotation + back.Position
					end
				end
			end
		end
		local root = faceText(pad, Enum.NormalId.Front, 100)
		-- OCT6 F3b: the whole page reads as paper, unlit, edge to edge
		root.BackgroundTransparency = 0
		root.BackgroundColor3 = Color3.fromRGB(246, 244, 236)
		root.BorderSizePixel = 0
		local ui = {}
		ui.head = label(root, "", Enum.Font.GothamBlack, NAVY, 22, UDim2.fromScale(0.06, 0.05), UDim2.fromScale(0.88, 0.24))
		local rule = Instance.new("Frame")
		rule.BorderSizePixel = 0
		rule.BackgroundColor3 = GOLD
		rule.Position = UDim2.fromScale(0.06, 0.3)
		rule.Size = UDim2.fromScale(0.88, 0.012)
		rule.Parent = root
		ui.lines = {}
		for i = 1, 3 do
			ui.lines[i] = label(root, "", Enum.Font.GothamBold, INK, 20, UDim2.fromScale(0.06, 0.34 + (i - 1) * 0.19),
				UDim2.fromScale(0.88, 0.18))
		end
		ui.page = label(root, "", Enum.Font.GothamBold, NAVY, 16, UDim2.fromScale(0.06, 0.92), UDim2.fromScale(0.88, 0.06),
			Enum.TextXAlignment.Right)
		m.WorldPivot = o
		return m, ui
	end

	local function showPage(ui: any, pages: { any }, i: number)
		local pg = pages[(i - 1) % #pages + 1]
		ui.head.Text = pg[1]
		for k = 1, 3 do ui.lines[k].Text = if pg[k + 1] then ("%d.  %s"):format(k, pg[k + 1]) else "" end
		ui.page.Text = ("PAGE %d OF %d"):format((i - 1) % #pages + 1, #pages)
	end

	function SetPieces:thingsToSay(seconds: number?): boolean
		local T = SP.THINGS_TO_SAY or {}
		local cur = self.mentorRec
		if cur and not cur.gone and cur.token == self.dressToken then return false end
		-- 8.6 wide (was 7): room for the mentor BESIDE the easel (W3)
		local frame = self:_patch(Vector3.new(8.6, 0, 7.5), FLOOR_CENTRE)
		if not frame then
			warn("[SetPieces] THINGS TO SAY: no room on the floor")
			return false
		end
		local token = self.dressToken
		local pages = T.PAGES or { { "THINGS TO SAY", "Nothing." } }
		local rec = { token = token, frame = frame, chart = nil, mentor = nil, interns = {}, page = 1,
			pagesShown = 0, gone = false, heads = {} }
		self.mentorRec = rec
		local group = {}
		local chart, ui = buildChart()
		chart:PivotTo(frame * CFrame.new(0, 0, 2.6))
		-- W3 (playtest 2026-10-03): the easel is an OBSTACLE now. In the stage
		-- folder with CanQuery off, the route planner could not see it and the
		-- mentor walked into it and stood half inside it. Queryable and out of
		-- the stage folder, every route goes round it.
		for _, d in ipairs(chart:GetDescendants()) do
			if d:IsA("BasePart") then d.CanQuery = true end
		end
		chart.Parent = workspace
		self:_track(chart, group)
		rec.chart = chart
		rec.ui = ui
		showPage(ui, pages, 1)
		rec.pagesShown = 1
		table.insert(rec.heads, ui.head.Text)
		local secs = seconds or num(T.SECONDS, 42)
		task.spawn(function()
			local alive = function() return self.dressToken == token and self.mentorRec == rec end
			-- the mentor and his audience come up together
			local who = { "NPC_Pitchman" }
			for _ = 1, math.floor(num(T.INTERNS, 4)) do table.insert(who, "INT_Intern") end
			-- the mentor: BESIDE the easel, clear of it (the pad is 2.6 wide, so
			-- its edge is 1.3 out; a body is about 2 wide: 2.9 leaves 0.6), a
			-- little in front of the pad, turned to the interns
			local spots = { frame * CFrame.new(2.9, 0, 2.2) }
			local n = #who - 1
			for i = 1, n do
				table.insert(spots, frame * CFrame.new((i - (n + 1) / 2) * 1.6, 0, -1.4))
			end
			for i, tpl in ipairs(who) do
				task.spawn(function()
					task.wait((i - 1) * 0.5)
					local m = self:_visitor(tpl, alive, 12)
					if not m then return end
					if i == 1 then rec.mentor = m else table.insert(rec.interns, m) end
					local aliveM = function() return alive() and m.Parent ~= nil end
					local spot = spots[i].Position
					local nav = self:_nav(1.6)
					local path = self:_plan(nav, self.liftOut, spot)
					if path then
						if not self:_walkPath(m, path, aliveM) then return end
					else
						-- no clear route: he is simply there (never a straight
						-- line through the walls)
						local y = m:GetPivot().Position.Y
						m:PivotTo(CFrame.new(spot.X, y, spot.Z))
					end
					if not aliveM() then return end
					-- the mentor faces his interns; the interns face the chart
					local look = if i == 1 then (frame * CFrame.new(0, 0, -1.4)).Position else (frame * CFrame.new(0, 0, 2.6)).Position
					self:_face(m, look, 0.4)
					if i ~= 1 then return end
					-- his Humanoid must not turn him back toward his last waypoint
					local mh = m:FindFirstChildOfClass("Humanoid")
					if mh then mh.AutoRotate = false end
					--[[
						FINAL RUNS (2026-10-23): he may stop up to 1.5 studs short
						of his spot, and turned to the interns his LEFT side is
						toward the easel, so his left arm stood in the board
						(Memes "things to say", full run #4: LeftHand /
						LeftLowerArm / LeftUpperArm in TTS_EaselBoard). Whenever
						any visible part of him touches the chart, he steps
						sideways away from it (the frame's +X), a quarter stud at
						a time.
					]]
					local inChart = OverlapParams.new()
					inChart.FilterType = Enum.RaycastFilterType.Include
					inChart.FilterDescendantsInstances = { chart }
					local function clearOfChart()
						for _ = 1, 10 do
							if not aliveM() or not chart.Parent then return end
							local touching = false
							for _, p in ipairs(m:GetDescendants()) do
								if p:IsA("BasePart") and p.Transparency < 1
									and #workspace:GetPartBoundsInBox(p.CFrame, p.Size, inChart) > 0 then
									touching = true
									break
								end
							end
							if not touching then return end
							m:PivotTo(m:GetPivot() + frame.RightVector * 0.25)
						end
					end
					clearOfChart()
					--[[
						B12 (2026-10-04, L2): he faced the PLANNED middle of the
						row (0.76 against the interns where they actually
						stood). Now he keeps turning to the interns' real
						centroid while they arrive and shuffle, for the show.
					]]
					while aliveM() and not rec.packing do
						local mid, n = Vector3.zero, 0
						for _, it in ipairs(rec.interns) do
							if it.Parent then
								mid += it:GetPivot().Position
								n += 1
							end
						end
						if n > 0 then
							mid /= n
							local here = m:GetPivot()
							local to = Vector3.new(mid.X - here.X, 0, mid.Z - here.Z)
							local lv = Vector3.new(here.LookVector.X, 0, here.LookVector.Z)
							if to.Magnitude > 0.5 and lv.Magnitude > 0.1 and lv.Unit:Dot(to.Unit) < 0.995 then
								self:_face(m, mid, 0.15)
								clearOfChart() -- FINAL RUNS (2026-10-23): a turn can swing an arm in
							end
						end
						task.wait(0.15)
					end
				end)
			end
			local t0 = os.clock()
			local nextFlip = t0 + num(T.PAGE, 7)
			while alive() and os.clock() - t0 < secs do
				if os.clock() >= nextFlip then
					nextFlip += num(T.PAGE, 7)
					rec.page += 1
					showPage(ui, pages, rec.page)
					rec.pagesShown += 1
					table.insert(rec.heads, ui.head.Text)
				end
				task.wait(0.2)
			end
			if not alive() then return end
			rec.packing = true
			self:_banner({ id = "THINGS_TO_SAY_END", label = "THE MENTOR",
				text = "THE MENTOR HAS PACKED UP", blurb = "He has invoiced the firm for the interns' time." }, alive)
			local leaving = {}
			if rec.mentor then table.insert(leaving, rec.mentor) end
			for _, m in ipairs(rec.interns) do table.insert(leaving, m) end
			local done = 0
			for _, m in ipairs(leaving) do
				task.spawn(function()
					if m.Parent then self:_visitorLeave(m, function() return alive() and m.Parent ~= nil end) end
					done += 1
				end)
			end
			local dl = os.clock() + 25
			while done < #leaving and os.clock() < dl and alive() do task.wait(0.3) end
			if chart.Parent then chart:Destroy() end
			self:_untrack(chart)
			rec.gone = true
		end)
		return true
	end

	-- ═══════════════════════════════════════════════════════════════════
	-- SPOOKY SEASON
	-- ═══════════════════════════════════════════════════════════════════
	local ORANGE = Color3.fromRGB(232, 118, 26)
	local function buildPumpkin(): Model
		-- Batch 12: the Blender pumpkin (ribbed, a curly stem, a carved face
		-- that glows), and the same light inside it
		local mesh = PropMesh and PropMesh.clone("SPK_Pumpkin")
		if mesh then
			mesh.Name = "SPK_Pumpkin"
			local core = part({ Name = "SPK_Core", Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1,
				CFrame = CFrame.new(0, 0.4, 0) })
			core.Parent = mesh
			local light = Instance.new("PointLight")
			light.Color = Color3.fromRGB(255, 150, 40)
			light.Range = 7
			light.Brightness = 1.4
			light.Parent = core
			return mesh
		end
		local m = Instance.new("Model")
		m.Name = "SPK_Pumpkin"
		local o = CFrame.new()
		-- four overlapping ribs read as a pumpkin from across the floor
		for k = 0, 3 do
			local p = part({ Name = "SPK_Rib", Size = Vector3.new(0.72, 0.78, 1.12), Color = ORANGE,
				CFrame = o * CFrame.new(0, 0.39, 0) * CFrame.Angles(0, k * math.pi / 4, 0), Material = Enum.Material.SmoothPlastic })
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = p
			p.Parent = m
		end
		part({ Name = "SPK_Stem", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.24, 0.13, 0.13),
			CFrame = o * CFrame.new(0, 0.86, 0) * CFrame.Angles(0, 0, math.pi / 2),
			Color = Color3.fromRGB(86, 96, 40) }).Parent = m
		-- the carved face, lit from inside (-Z is the face)
		local glow = Color3.fromRGB(255, 200, 60)
		for _, x in ipairs({ -0.2, 0.2 }) do
			part({ Name = "SPK_Eye", Size = Vector3.new(0.17, 0.14, 0.05), Color = glow, Material = Enum.Material.Neon,
				CFrame = o * CFrame.new(x, 0.5, -0.54) }).Parent = m
		end
		part({ Name = "SPK_Mouth", Size = Vector3.new(0.44, 0.09, 0.05), Color = glow, Material = Enum.Material.Neon,
			CFrame = o * CFrame.new(0, 0.27, -0.55) }).Parent = m
		local core = part({ Name = "SPK_Core", Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1,
			CFrame = o * CFrame.new(0, 0.4, 0) })
		core.Parent = m
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 150, 40)
		light.Range = 7
		light.Brightness = 1.4
		light.Parent = core
		m.WorldPivot = o
		return m
	end
	SetPieces.buildPumpkin = buildPumpkin

	-- The ghost: an intern, invisible, under a white sheet welded to his root.
	local function sheet(m: Model)
		local root = m:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then return end
		local bcf, bsize = m:GetBoundingBox()
		local bottom = bcf.Position.Y - bsize.Y / 2
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Transparency = 1
			elseif d:IsA("Decal") then
				d.Transparency = 1
			end
		end
		local h = math.max(bsize.Y, 2.2) + 0.2
		local function weldOn(p: BasePart)
			p.Anchored = false
			p.Massless = true
			p.CanCollide = false
			local w = Instance.new("Weld")
			w.Part0 = root
			w.Part1 = p
			w.C0 = root.CFrame:ToObjectSpace(p.CFrame)
			w.Parent = p
			p.Parent = m
		end
		local rcf = CFrame.new(root.Position.X, bottom, root.Position.Z) * root.CFrame.Rotation
		local drape = part({ Name = "GHO_Drape", Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(h - 0.7, 1.9, 1.9), Color = WHITE, Material = Enum.Material.Fabric,
			CFrame = rcf * CFrame.new(0, (h - 0.7) / 2, 0) * CFrame.Angles(0, 0, math.pi / 2) })
		weldOn(drape)
		local cap = part({ Name = "GHO_Cap", Size = Vector3.new(1.9, 1.4, 1.9), Color = WHITE, Material = Enum.Material.Fabric,
			CFrame = rcf * CFrame.new(0, h - 0.7, 0) })
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = cap
		weldOn(cap)
		for _, x in ipairs({ -0.3, 0.3 }) do
			weldOn(part({ Name = "GHO_Eye", Size = Vector3.new(0.26, 0.34, 0.06), Color = INK,
				CFrame = rcf * CFrame.new(x, h - 0.55, -0.9) }))
		end
		-- Batch 14: the Blender bedsheet ghost (5 tall, folds, wavy hem, eye
		-- holes) stretched to his height and welded to his root; the Parts
		-- sheet stays, invisible (the test reads GHO_Cap)
		if PropMesh then
			local okM, mesh = pcall(PropMesh.clone, "GHO_Sheet")
			if okM and mesh then
				mesh.Name = "GHO_SheetMesh"
				PropMesh.scale(mesh, Vector3.new(0.8, h / 5, 0.8))   -- hem ~2.0 across, the Parts drape was 1.9
				mesh:PivotTo(rcf)
				PropMesh.material(mesh, Enum.Material.Fabric, { "Eyes" })
				PropMesh.weld(mesh, root)
				mesh.Parent = m
				for _, n in ipairs({ "GHO_Drape", "GHO_Cap", "GHO_Eye" }) do
					for _, p in ipairs(m:GetChildren()) do
						if p:IsA("BasePart") and p.Name == n then p.Transparency = 1 end
					end
				end
			end
		end
		m:SetAttribute("Ghost", true)
	end

	-- OCT6 F2: a full-size pumpkin on the FLOOR beside a desk whose top is
	-- full (the four traders' desks have no clear patch: measured 2026-10-03,
	-- and the 0.65 fallback made an 0.85-stud pumpkin among the monitors that
	-- nobody could see). Either end of the desk, then in front of it; clear
	-- of the map and of the other pumpkins, on real floor, facing the room.
	function SetPieces:_spookyFloorSpot(top: BasePart, pk: Model, taken: { Vector3 }): CFrame?
		local pv = pk:GetPivot()
		local bcf, bsize = pk:GetBoundingBox()
		local toBox = pv:ToObjectSpace(bcf)
		local bottomLocal = toBox.Position - Vector3.new(0, bsize.Y / 2, 0)
		local params = self:_overlapParams()
		local rparams = self:_rayParams()
		local half = top.Size / 2
		local r = math.max(bsize.X, bsize.Z) / 2 + 0.35
		local offs = {
			Vector3.new(half.X + r, 0, 0), Vector3.new(-half.X - r, 0, 0),
			Vector3.new(half.X + r, 0, half.Z * 0.6), Vector3.new(-half.X - r, 0, half.Z * 0.6),
			Vector3.new(half.X + r, 0, -half.Z * 0.6), Vector3.new(-half.X - r, 0, -half.Z * 0.6),
			Vector3.new(0, 0, -half.Z - r), Vector3.new(0, 0, half.Z + r),
		}
		for _, o in ipairs(offs) do
			local w = top.CFrame * o
			local at = Vector3.new(w.X, 0, w.Z)
			local far = true
			for _, q in ipairs(taken) do
				if (q - at).Magnitude < r * 2 then far = false break end
			end
			if far and self:_floorUnder(at.X, at.Z, rparams) then
				local yaw = 0
				local d = flat(FLOOR_CENTRE - at)
				if d.Magnitude > 0.1 then yaw = yawAlong(d.Unit) end
				local cf = CFrame.new(at) * CFrame.Angles(0, yaw, 0) * CFrame.new(-bottomLocal)
				local probe = cf * toBox * CFrame.new(0, 0.06, 0)
				if self:_boxClear(probe, Vector3.new(bsize.X + 0.1, math.max(bsize.Y - 0.1, 0.2), bsize.Z + 0.1), params) then
					return cf
				end
			end
		end
		return nil
	end

	function SetPieces:spookySeason(seconds: number?): boolean
		local S = SP.SPOOKY or {}
		local cur = self.spookyRec
		if cur and not cur.gone and cur.token == self.dressToken then return false end
		local token = self.dressToken
		local secs = seconds or num(S.SECONDS, 50)
		local rec = { token = token, pumpkins = {}, ghost = nil, stoodBehind = {}, gone = false, behindDist = {},
			onDesk = 0, onFloor = 0, startedAt = os.clock() }
		self.spookyRec = rec
		-- OCT6 F2 (the owner: SPOOKY SEASON "appears not to be working"). Two
		-- things made it look like nothing happened: the pumpkins were tiny or
		-- missing (full desks), and the ghost was a 2.35-stud intern under a
		-- 2.5-stud sheet walking from the lift at 7 studs/s, stood BEHIND you
		-- where your camera does not look. And one thing could stop it for
		-- the rest of the day: a record left "not gone" by an error. So:
		-- pumpkins go on the floor beside a full desk at FLOOR_SCALE; the ghost
		-- is an adult body (GHOST_TEMPLATES) at GHOST_SPEED, stood behind and to
		-- one side (in your camera); the client wash is deeper; any error marks
		-- the record gone, and a failsafe frees it after the scene.
		task.delay(secs + 30, function()
			if self.spookyRec == rec and not rec.gone then
				rec.gone = true
				rec.failsafe = true
			end
		end)
		local group = {}
		local okP, errP = pcall(function()
			local desks = self:_desks()
			for i = #desks, 2, -1 do
				local j = self.rng:NextInteger(1, i)
				desks[i], desks[j] = desks[j], desks[i]
			end
			-- A traders' desk is full (monitor, keyboard, phone, fan, calculator,
			-- mouse): try the desk full size, then MIN_DESK_SCALE, then the floor
			-- beside the desk at FLOOR_SCALE (OCT6 F2); never inside a monitor.
			local want = math.floor(num(S.PUMPKINS, 6))
			local minDesk = num(S.MIN_DESK_SCALE, 0.8)
			local floorScale = num(S.FLOOR_SCALE, 1.3)
			local taken: { Vector3 } = {}
			for i = 1, #desks do
				if #rec.pumpkins >= want then break end
				local pk = buildPumpkin()
				local placed = nil
				for _, k in ipairs({ 1, minDesk }) do
					if k < 1 then pk:ScaleTo(k) end
					local cf, clear = self:_deskSpot(desks[i].top, pk, FLOOR_CENTRE)
					if clear then
						pk:PivotTo(cf)
						placed = "desk"
						break
					end
				end
				if not placed then
					pk:ScaleTo(floorScale)
					local cf = self:_spookyFloorSpot(desks[i].top, pk, taken)
					if cf then
						pk:PivotTo(cf)
						placed = "floor"
						table.insert(taken, Vector3.new(cf.X, 0, cf.Z))
					end
				end
				if placed then
					pk:SetAttribute("SpookyOn", placed)
					pk.Parent = self:_stageFolder()
					self:_track(pk, group)
					table.insert(rec.pumpkins, pk)
					if placed == "desk" then rec.onDesk += 1 else rec.onFloor += 1 end
				else
					pk:Destroy()
				end
			end
		end)
		if not okP then
			warn("[SetPieces] spooky season pumpkins: " .. tostring(errP))
			rec.pumpkinError = tostring(errP)
		end
		self:_undressAfter(secs, group)
		self:_fx({ kind = "spooky", seconds = secs })
		task.spawn(function()
			local okG, errG = pcall(function()
			local alive = function() return self.dressToken == token and self.spookyRec == rec end
			local tpl = "INT_Intern"
			for _, n in ipairs(S.GHOST_TEMPLATES or {}) do
				if self.folder and self.folder:FindFirstChild(n) then tpl = n break end
			end
			rec.ghostTemplate = tpl
			local m = self:_visitor(tpl, alive, num(S.GHOST_SPEED, 12))
			if not m then rec.gone = true return end
			sheet(m)
			rec.ghost = m
			local aliveM = function() return alive() and m.Parent ~= nil end
			local t0 = os.clock()
			while aliveM() and os.clock() - t0 < secs do
				local order = Players:GetPlayers()
				for _, plr in ipairs(order) do
					if not aliveM() or os.clock() - t0 >= secs then break end
					local root = rootOf(plr)
					if root then
						-- behind them: 2.2 studs off their back, a stud to one
						-- side (OCT6 F2: inside their camera's view, not hidden
						-- straight behind their own body)
						-- (2026-10-21): one path to where she stood, walked to the
						-- end, left him behind an empty spot when she moved. Each
						-- leg now stops when she drifts CHASE.DRIFT from where it
						-- was planned, and is planned again (a few times at most).
						local CH = (Config :: any).CHASE or {}
						local drift = tonumber(CH.DRIFT) or 2.5
						for _ = 1, tonumber(CH.GHOST_REPLANS) or 4 do
							local rr = rootOf(plr)
							if not rr then break end
							local back = flat(rr.CFrame.LookVector)
							if back.Magnitude < 0.1 then back = Vector3.new(0, 0, -1) end
							local side = Vector3.new(-back.Unit.Z, 0, back.Unit.X)
							local spot = flat(rr.Position) - back.Unit * 2.2 + side * 1.0
							local nav = self:_nav(1.6, self:_roamWith(rr.Position))
							local here = m:GetPivot().Position
							local path = self:_plan(nav, here, spot)
								or self:_standOff(nav, here, flat(rr.Position), { 2.2, 3, 4 }, 6)
								or { here, spot }
							local planned = rr.Position
							local moved = false
							self:_walkPath(m, path, function()
								if not aliveM() then return false end
								local now = rootOf(plr)
								if now and Chase.drifted(planned, now.Position, drift) then
									moved = true
									return false
								end
								return true
							end)
							if not moved then break end
							rec.replans = (rec.replans or 0) + 1
						end
						if not aliveM() then return end
						local r2 = rootOf(plr)
						if r2 then
							self:_face(m, r2.Position, 0.3)
							local d = flat(r2.Position - m:GetPivot().Position).Magnitude
							table.insert(rec.stoodBehind, plr.Name)
							table.insert(rec.behindDist, d)
						end
						-- he stands there and does nothing
						local w0 = os.clock()
						while aliveM() and os.clock() - w0 < num(S.LINGER, 6) do task.wait(0.2) end
					end
				end
				task.wait(0.5)
			end
			if not aliveM() then return end
			self:_visitorLeave(m, aliveM)
			rec.gone = true
			end)
			if not okG then
				-- OCT6 F2: never leave the record "running" (it refused every
				-- later SPOOKY SEASON that day)
				warn("[SetPieces] spooky season ghost: " .. tostring(errG))
				rec.ghostError = tostring(errG)
				rec.gone = true
				if rec.ghost and rec.ghost.Parent then pcall(function() self:_despawn(rec.ghost) end) end
			end
		end)
		return true
	end

	-- ═══════════════════════════════════════════════════════════════════
	-- WHAT I LOOKED LIKE WHEN
	-- ═══════════════════════════════════════════════════════════════════
	function SetPieces:setDayTradesProvider(fn: () -> { any })
		self.dayTradesProvider = fn
	end

	local function money(n: number): string
		local s = tostring(math.floor(math.abs(n) + 0.5))
		local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
		if out:sub(1, 1) == "," then out = out:sub(2) end
		return "$" .. out
	end

	-- The caption for `name`: their worst close today, or the best one, or
	-- the fact that they have not traded.
	function SetPieces:_throwbackCaption(name: string, trades: { any }): string
		local worst, best = nil, nil
		for _, t in ipairs(trades) do
			if t.who == name then
				local net = tonumber(t.net) or 0
				if net < 0 and (worst == nil or net < worst.net) then worst = { net = net, t = t } end
				if net > 0 and (best == nil or net > best.net) then best = { net = net, t = t } end
			end
		end
		if worst then
			local t = worst.t
			local side = if (tonumber(t.side) or 1) < 0 then "short" else "long"
			if t.liquidated then
				return ("I went %dx %s on %s and they took it off me."):format(tonumber(t.leverage) or 1, side, tostring(t.asset))
			end
			return ("I went %dx %s on %s and lost %s."):format(tonumber(t.leverage) or 1, side, tostring(t.asset), money(worst.net))
		elseif best then
			return ("I made %s on %s and told everybody."):format(money(best.net), tostring(best.t.asset))
		end
		return "I said I would only watch today."
	end

	function SetPieces:throwback(target: Player?): Player?
		local T = SP.THROWBACK or {}
		local trades = {}
		if self.dayTradesProvider then
			local ok, res = pcall(self.dayTradesProvider)
			if ok and typeof(res) == "table" then trades = res end
		end
		local plr = target
		if not plr then
			-- the worst single close on the floor today, if anybody here has one
			local worstNet = 0
			for _, t in ipairs(trades) do
				local p = typeof(t.who) == "string" and Players:FindFirstChild(t.who) or nil
				if p and (tonumber(t.net) or 0) < worstNet then plr, worstNet = p :: Player, tonumber(t.net) or 0 end
			end
			plr = plr or anyone(nil)
		end
		if not plr then return nil end
		local caption = self:_throwbackCaption(plr.Name, trades)
		local display = Names.upperForUser(plr.Name)
		local hold = num(T.HOLD, 11)
		self.throwbackRec = { victim = plr.Name, caption = caption, display = display, at = os.clock(),
			token = self.dressToken, userId = plr.UserId }
		self.remote:FireAllClients({ kind = "throwback", userId = plr.UserId, display = display,
			caption = caption, hold = hold })
		table.insert(self.fxLog, { at = os.clock(), kind = "throwback", p = { who = plr.Name, caption = caption } })
		self:_banner({ id = "THROWBACK", label = "THE TV",
			text = ("%s IS ON THE TV"):format(display), blurb = "Look up.", who = plr.Name })
		return plr
	end

	-- ═══════════════════════════════════════════════════════════════════
	-- wiring: the rows, and quiet lands not holding the banner slot
	-- ═══════════════════════════════════════════════════════════════════
	local ROWS = {
		FORTUNE_CUFFS = function(sp) sp:cuffs() end,
		FORTUNE_RACCOON = function(sp) sp:raccoon() end,
		FORTUNE_THINGS_TO_SAY = function(sp) sp:thingsToSay() end,
		FORTUNE_SPOOKY_SEASON = function(sp) sp:spookySeason() end,
		FORTUNE_THROWBACK = function(sp) sp:throwback() end,
	}
	local baseOnFortune = SetPieces.onFortune
	function SetPieces:onFortune(payload: any)
		local before = self.fortuneBusyUntil
		baseOnFortune(self, payload)
		if typeof(payload) ~= "table" then return end
		-- a quiet land put nothing on screen; it must not hold the slot our
		-- own named banner is about to use
		if payload.phase == "land" and payload.quiet then
			self.fortuneBusyUntil = before
		end
		if not self.trading or payload.phase ~= "land" then return end
		local fn = ROWS[payload.id]
		if fn then
			local ok, err = pcall(fn, self)
			if not ok then warn("[SetPieces] " .. tostring(payload.id) .. ": " .. tostring(err)) end
		end
	end
end
