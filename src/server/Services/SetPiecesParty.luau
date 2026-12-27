--!nonstrict
--[[
	SetPiecesParty — OCT3 LANE L3b (2026-10-04). Three things for SetPieces,
	installed by the last lines of SetPieces.luau (guarded, like
	SetPiecesMemes): if this file breaks, every other scene still runs.

	  THE LEAVING DO  (OPEN_ITEMS D5, HANDOFF_EVENTS §8b.12) — the CASHOUT
	                  ending's scene. The card already exists (Alerts, "THE
	                  LEAVING DO"); this is the party on the floor behind it:
	                  the bull in its sunglasses, a table with a cake, a
	                  disco ball, a GOOD LUCK banner, the interns dancing in
	                  a ring round the cake, Stunts' "party" lasers and the
	                  client colour wash, confetti from the ceiling every few
	                  seconds and the air horn once. No top banner: the card
	                  is the announcement, the floor is the scene. It runs on
	                  the CASHOUT phase when Round chose ending LEAVING_DO and
	                  is taken down when the phase moves on (LOBBY), at the
	                  stage clear, or after the CASHOUT length.
	                  The EventDirector is told (`note`, a forced start — an
	                  ending is not a roll); under its test bypass that is
	                  granted and unrecorded, like everything else.

	  THE FBI AGENTS  (D6, HANDOFF_EVENTS §6.12) — two NpcFactory rigs
	                  (Config.FBI_AGENTS.RIG, the black suit and shades;
	                  FALLBACK if absent), POSED by solving the rig's own
	                  joints by hand (no physics, nothing in the world): one
	                  points at the lens, one has his arms folded. Anchored
	                  snapshots in ReplicatedStorage.SetPieceModels.
	                  BOT_FBIAgents, which Alerts stands on the boat's deck in
	                  THE FBI HAS A BOAT card. Published at boot from whatever
	                  template is there, and again when NpcFactory finishes.

	  THE POOL COSTUME (D15) — POOL PARTY floods the floor; now whoever walks
	                  into the water is put in the POOL costume (sunglasses
	                  over whatever they wear) until the bell. The dressing goes
	                  through Pranks (setCostumeHandler, wired in Main), whose
	                  stack restores the exact original description at the
	                  bell, on respawn and on leave.

	Records the tests read: leavingRec, poolCostumeRec, fbiAgentsInfo.
	The cake, the table and the banner are Blender meshes (batch 16) over
	their Parts, which stay as invisible hosts and the fallback.

	WIRED BY MAIN AS:
	    setPieces:setLightShowHost(stunts)     -- Stunts:_lightShow + its wash
	    setPieces:setCostumeHandler(function(plr, kind, source) return pranks:wear(plr, kind, source) end)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config) :: any

local EmotePoses: any = (function()
	local ok, mod = pcall(function() return require(Shared:WaitForChild("EmotePoses", 5) :: ModuleScript) end)
	return if ok then mod else nil
end)()
local SoundBank: any = (function()
	local ok, mod = pcall(function() return require(Shared:WaitForChild("SoundBank", 5) :: ModuleScript) end)
	return if ok then mod else nil
end)()

-- Blender batch 16 (2026-10-05): the table, the cake and the banner are
-- meshes when ServerStorage.PropLibrary has them (shared/PropMesh); the
-- Parts stay as the invisible hosts (names the tests read, the candle's
-- PointLight, the banner's SurfaceGui words) and as the fallback.
local PropMesh: any = (function()
	local ok, mod = pcall(function() return require(Shared:WaitForChild("PropMesh", 5) :: ModuleScript) end)
	return if ok then mod else nil
end)()

local function hideHost(p: Instance)
	if p:IsA("BasePart") then
		p.Transparency = 1
		p:SetAttribute("BSMeshHost", true)
	end
end

local function director(): any
	local ok, d = pcall(function()
		local m = script.Parent:FindFirstChild("EventDirector")
		return if m then (require(m) :: any).get() else nil
	end)
	return if ok then d else nil
end

-- ═════════════════════════════════════════════════════════════════════
-- posing a rig without physics
-- ═════════════════════════════════════════════════════════════════════
--[[
	Every joint says Part0.CFrame * A * T = Part1.CFrame * B:
	  JointInstance (Motor6D, Weld, AccessoryWeld)   A = C0, B = C1, T = Transform
	  AnimationConstraint / RigidConstraint          A = Attachment0.CFrame,
	                                                 B = Attachment1.CFrame
	  WeldConstraint                                 A = the offset it has now
	Start from the root and walk the joints outward, writing each part's
	CFrame from the one already placed. `pose[jointName]` is that joint's T.
	The catalog R15 rigs joint with AnimationConstraints (the plan's Luau
	traps); the old R6 ones with Motor6Ds. Both work.
]]
local function solvePose(model: Model, rootCF: CFrame, pose: { [string]: CFrame }): number
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then return 0 end
	local rels = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("JointInstance") and d.Part0 and d.Part1 then
			table.insert(rels, { p0 = d.Part0, p1 = d.Part1, a = d.C0, b = d.C1, t = pose[d.Name] or CFrame.identity })
		elseif (d:IsA("AnimationConstraint") or d:IsA("RigidConstraint")) and d.Attachment0 and d.Attachment1 then
			local p0, p1 = d.Attachment0.Parent, d.Attachment1.Parent
			if p0 and p1 and p0:IsA("BasePart") and p1:IsA("BasePart") then
				table.insert(rels, { p0 = p0, p1 = p1, a = d.Attachment0.CFrame, b = d.Attachment1.CFrame,
					t = if d:IsA("AnimationConstraint") then (pose[d.Name] or CFrame.identity) else CFrame.identity })
			end
		elseif d:IsA("WeldConstraint") and d.Part0 and d.Part1 then
			table.insert(rels, { p0 = d.Part0, p1 = d.Part1, a = d.Part0.CFrame:ToObjectSpace(d.Part1.CFrame),
				b = CFrame.identity, t = CFrame.identity })
		end
	end
	local known: { [BasePart]: CFrame } = { [root] = rootCF }
	local placed = 1
	local progress = true
	while progress do
		progress = false
		for _, r in ipairs(rels) do
			local k0, k1 = known[r.p0], known[r.p1]
			if k0 and not k1 then
				known[r.p1] = k0 * r.a * r.t * r.b:Inverse()
				placed += 1
				progress = true
			elseif k1 and not k0 then
				known[r.p0] = k1 * r.b * r.t:Inverse() * r.a:Inverse()
				placed += 1
				progress = true
			end
		end
	end
	for p, cf in pairs(known) do
		p.CFrame = cf
	end
	return placed
end

local BODY = { "Head", "UpperTorso", "LowerTorso", "LeftUpperArm", "LeftLowerArm", "LeftHand",
	"RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
	"RightUpperLeg", "RightLowerLeg", "RightFoot", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }

local function soles(model: Model): number?
	local low: number? = nil
	for _, n in ipairs(BODY) do
		local p = model:FindFirstChild(n)
		if p and p:IsA("BasePart") then
			local cf, s = p.CFrame, p.Size / 2
			local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
			local half = math.abs(r.Y) * s.X + math.abs(u.Y) * s.Y + math.abs(l.Y) * s.Z
			local y = cf.Position.Y - half
			if not low or y < low then low = y end
		end
	end
	return low
end

-- (pitch, yaw, roll) per joint, in EmotePoses' calibrated R15 convention
local AGENT_POSES = {
	-- pointing straight at the lens: "you"
	{ RightShoulder = { 1.45, 0.2, 0 }, RightElbow = { 0.1, 0, 0 }, Neck = { -0.05, 0, 0 } },
	-- arms folded (the HUM's hands-on-chest, held)
	{ RightShoulder = { 0.0, 1.4, 0 }, RightElbow = { 1.75, 0, 0 },
		LeftShoulder = { 0.0, 1.4, 0 }, LeftElbow = { 1.75, 0, 0 }, Neck = { 0.05, 0, 0 } },
}
local AGENT_X = { -1.25, 1.25 }

local function stillCopy(tpl: Model, name: string): Model
	local m = tpl:Clone()
	m.Name = name
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BaseScript") or d:IsA("ModuleScript") or d:IsA("Sound") or d:IsA("Tool")
			or d:IsA("BillboardGui") or d:IsA("Animator") then
			d:Destroy()
		end
	end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
		end
	end
	local hum = m:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	end
	return m
end

-- Build the pair: feet on y = 0, facing -Z, the pair's pivot at the origin.
local function buildAgents(): (Model?, string)
	local folder = ServerStorage:FindFirstChild("SetPieces")
	local FA = Config.FBI_AGENTS or {}
	local tpl = folder and (folder:FindFirstChild(FA.RIG or "NPC_Bodyguard") or folder:FindFirstChild(FA.FALLBACK or "SEC_Agent"))
	if not (tpl and tpl:IsA("Model")) then return nil, "no rig template" end
	local pair = Instance.new("Model")
	pair.Name = "BOT_FBIAgents"
	pair:SetAttribute("Rig", tpl.Name)
	pair:SetAttribute("NpcFactory", tpl:GetAttribute("NpcFactory") == true)
	for i, poseDef in ipairs(AGENT_POSES) do
		local m = stillCopy(tpl :: Model, "Agent" .. i)
		local pose = {}
		for joint, r in pairs(poseDef) do
			pose[joint] = if EmotePoses then EmotePoses.rot(joint, false, r)
				else CFrame.Angles(0, r[2], 0) * CFrame.Angles(r[1], 0, 0)
		end
		local placed = solvePose(m, CFrame.new(AGENT_X[i], 10, 0), pose)
		local low = soles(m)
		if low then
			for _, d in ipairs(m:GetDescendants()) do
				if d:IsA("BasePart") then d.CFrame = d.CFrame - Vector3.new(0, low, 0) end
			end
		end
		m:SetAttribute("Placed", placed)
		local root = m:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			m.PrimaryPart = root
			root.Transparency = 1
		end
		m.Parent = pair
	end
	pair.WorldPivot = CFrame.new()
	return pair, tpl.Name
end

return function(SetPieces: any, H: any)
	local part, flat, num = H.part, H.flat, H.num
	local FLOOR_CENTRE: Vector3 = H.FLOOR_CENTRE
	local NAVY, GOLD, WHITE = H.NAVY, H.GOLD, H.WHITE
	local LD = Config.LEAVING_DO_SCENE or {}
	local PC = Config.POOL_COSTUME or {}

	local function sfx(key: string, where: any?)
		if not SoundBank then return nil end
		local ok, s = pcall(SoundBank.playUse, key, where)
		return if ok then s else nil
	end

	-- ── wiring ───────────────────────────────────────────────────────
	function SetPieces:setLightShowHost(stunts: any)
		self.lightShowHost = stunts
	end
	function SetPieces:setCostumeHandler(fn: (Player, string, string) -> boolean)
		self.costumeHandler = fn
	end

	-- ═════════════════════════════════════════════════════════════════
	-- THE FBI AGENTS
	-- ═════════════════════════════════════════════════════════════════
	function SetPieces:publishFbiAgents(): (boolean, string)
		local ok, pair, from = pcall(buildAgents)
		if not ok then
			self.fbiAgentsInfo = { ok = false, why = tostring(pair) }
			return false, tostring(pair)
		end
		if not pair then
			self.fbiAgentsInfo = { ok = false, why = from }
			return false, from
		end
		local out = ReplicatedStorage:FindFirstChild("SetPieceModels")
		if not out then
			out = Instance.new("Folder")
			out.Name = "SetPieceModels"
			out.Parent = ReplicatedStorage
		end
		local old = out:FindFirstChild("BOT_FBIAgents")
		if old then old:Destroy() end
		pair.Parent = out
		local parts = 0
		for _, d in ipairs(pair:GetDescendants()) do
			if d:IsA("BasePart") then parts += 1 end
		end
		self.fbiAgentsInfo = { ok = true, rig = from, parts = parts, at = os.clock() }
		return true, ("BOT_FBIAgents published from %s (%d parts)"):format(from, parts)
	end

	local baseNew = SetPieces.new
	function SetPieces.new(...)
		local self = baseNew(...)
		task.spawn(function()
			self:publishFbiAgents()
			-- and again once the catalog cast is in (NpcFactory publishes
			-- into ServerStorage.SetPieces in the background)
			local folder = ServerStorage:FindFirstChild("SetPieces")
			local give = os.clock() + 120
			while folder and os.clock() < give and folder:GetAttribute("NpcFactoryDone") ~= true do
				task.wait(1)
			end
			if folder and folder:GetAttribute("NpcFactoryDone") == true then
				local ok, msg = self:publishFbiAgents()
				if not ok then warn("[SetPiecesParty] FBI agents: " .. tostring(msg)) end
			end
		end)
		return self
	end

	-- ═════════════════════════════════════════════════════════════════
	-- THE LEAVING DO
	-- ═════════════════════════════════════════════════════════════════
	local TABLE_TOP = 2.7
	local CENTRES = {
		Vector3.new(0, 0, 0), Vector3.new(3, 0, 4), Vector3.new(-3, 0, 5), Vector3.new(5, 0, -4),
		Vector3.new(7, 0, 2), Vector3.new(0, 0, 8), Vector3.new(-6, 0, 8), Vector3.new(9, 0, 6),
		Vector3.new(-8, 0, 2), Vector3.new(4, 0, 12),
	}
	local CAKE_WHITE = Color3.fromRGB(248, 244, 236)
	local CANDLE = Color3.fromRGB(255, 214, 120)

	function SetPieces:_partyCentre(params: OverlapParams, rparams: RaycastParams): Vector3?
		for _, off in ipairs(CENTRES) do
			local c = FLOOR_CENTRE + off
			if self:_floorClear(c.X, c.Z, 3, 3, params, rparams) then return c end
		end
		return nil
	end

	-- The table and the cake (Parts: a Blender TODO). Returns the model.
	function SetPieces:_partyTable(centre: Vector3, group: { Instance }): Model
		local m = Instance.new("Model")
		m.Name = "LVD_Party"
		local function add(p: Part): Part
			p.Parent = m
			return p
		end
		add(part({ Name = "LVD_TableTop", Size = Vector3.new(2.6, 0.16, 2.6), Color = WHITE,
			CFrame = CFrame.new(centre.X, TABLE_TOP - 0.08, centre.Z) }))
		add(part({ Name = "LVD_Cloth", Size = Vector3.new(2.7, 0.9, 2.7), Color = NAVY, Material = Enum.Material.Fabric,
			CFrame = CFrame.new(centre.X, TABLE_TOP - 0.5, centre.Z) }))
		add(part({ Name = "LVD_Leg", Size = Vector3.new(0.3, TABLE_TOP - 0.9, 0.3), Color = Color3.fromRGB(58, 62, 70),
			CFrame = CFrame.new(centre.X, (TABLE_TOP - 0.9) / 2, centre.Z) }))
		local up = CFrame.Angles(0, 0, math.pi / 2)
		local y = TABLE_TOP
		for i, tier in ipairs({ { 1.7, 0.55 }, { 1.2, 0.45 } }) do
			local d, h = tier[1], tier[2]
			local t = add(part({ Name = "LVD_Cake" .. i, Shape = Enum.PartType.Cylinder, Size = Vector3.new(h, d, d),
				Color = CAKE_WHITE, CFrame = CFrame.new(centre.X, y + h / 2, centre.Z) * up }))
			t.Material = Enum.Material.SmoothPlastic
			add(part({ Name = "LVD_Band" .. i, Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.1, d + 0.03, d + 0.03),
				Color = GOLD, CFrame = CFrame.new(centre.X, y + 0.1, centre.Z) * up }))
			y += h
		end
		for k = 1, 3 do
			local a = (k - 1) / 3 * math.pi * 2
			local at = Vector3.new(centre.X + math.cos(a) * 0.3, y + 0.2, centre.Z + math.sin(a) * 0.3)
			add(part({ Name = "LVD_Candle", Size = Vector3.new(0.07, 0.4, 0.07), Color = WHITE, CFrame = CFrame.new(at) }))
			local flame = add(part({ Name = "LVD_Flame", Size = Vector3.new(0.09, 0.14, 0.09), Color = CANDLE,
				Material = Enum.Material.Neon, CFrame = CFrame.new(at + Vector3.new(0, 0.27, 0)) }))
			if k == 1 then
				local l = Instance.new("PointLight")
				l.Color = CANDLE
				l.Range = 6
				l.Brightness = 1.2
				l.Parent = flame
			end
		end
		-- the Blender table and cake over the Parts (kept, invisible)
		local okM, errM = pcall(function()
			if not PropMesh then return end
			local tbl = PropMesh.clone("LVD_MeshTable", "LVD_TB_Top", Vector3.new(0, TABLE_TOP - 0.04, 0))
			local cake = PropMesh.clone("LVD_MeshCake", "LVD_CK_Tier1", Vector3.new(0, TABLE_TOP + 0.275, 0))
			if tbl then
				tbl:PivotTo(CFrame.new(centre.X, 0, centre.Z))
				PropMesh.material(tbl, Enum.Material.Fabric, { "LVD_TB_Hem", "LVD_TB_Swags" })
				tbl.Parent = m
				for _, n in ipairs({ "LVD_TableTop", "LVD_Cloth", "LVD_Leg" }) do
					for _, d in ipairs(m:GetChildren()) do if d.Name == n then hideHost(d) end end
				end
			end
			if cake then
				cake:PivotTo(CFrame.new(centre.X, 0, centre.Z))
				for _, p in ipairs(PropMesh.parts(cake)) do
					if p.Name == "LVD_CK_Bands" or p.Name == "LVD_CK_Board" or p.Name == "LVD_CK_Stripes" then
						p.Material = Enum.Material.Foil
					end
				end
				cake.Parent = m
				for _, d in ipairs(m:GetChildren()) do
					local n = d.Name
					if n == "LVD_Cake1" or n == "LVD_Cake2" or n == "LVD_Band1" or n == "LVD_Band2"
						or n == "LVD_Candle" or n == "LVD_Flame" then
						hideHost(d)
					end
				end
			end
		end)
		if not okM then warn("[SetPiecesParty] party meshes: " .. tostring(errM)) end
		m.Parent = self:_stageFolder()
		self:_track(m, group)
		return m
	end

	-- GOOD LUCK IN YOUR NEW ROLE, both faces, navy and gold, near the ceiling.
	function SetPieces:_partyBanner(m: Model, centre: Vector3)
		local text = tostring(LD.BANNER or "GOOD LUCK IN YOUR NEW ROLE")
		local b = part({ Name = "LVD_Banner", Size = Vector3.new(9, 1.3, 0.08), Color = NAVY,
			CFrame = CFrame.new(centre.X, 9.2, centre.Z + 2.6) })
		b.Parent = m
		for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
			local g = Instance.new("SurfaceGui")
			g.Name = "LVD_Text"
			g.Face = face
			g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			g.PixelsPerStud = 60
			g.LightInfluence = 0
			g.Parent = b
			local t = Instance.new("TextLabel")
			t.BackgroundTransparency = 1
			t.Size = UDim2.fromScale(0.96, 0.84)
			t.Position = UDim2.fromScale(0.02, 0.08)
			t.Font = Enum.Font.GothamBlack
			t.TextColor3 = GOLD
			t.TextWrapped = true
			t.TextScaled = true
			t.Text = text
			t.Parent = g
		end
		-- the strings it hangs from
		local strings = {}
		for _, dx in ipairs({ -4.3, 4.3 }) do
			local s = part({ Name = "LVD_String", Size = Vector3.new(0.04, 2.2, 0.04), Color = WHITE,
				CFrame = CFrame.new(centre.X + dx, 9.2 + 0.65 + 1.1, centre.Z + 2.6) })
			s.Parent = m
			table.insert(strings, s)
		end
		-- the Blender banner (cloth, gold piping, bunting, cords) round the
		-- words: the part goes invisible, its SurfaceGuis still draw
		local mesh = PropMesh and PropMesh.attach("LVD_MeshBanner", b, { ref = "LVD_BN_Cloth", anchored = true })
		if mesh then
			PropMesh.material(mesh, Enum.Material.Fabric, { "LVD_BN_Piping", "LVD_BN_FlagsGold", "LVD_BN_Cords" })
			hideHost(b)
			for _, s in ipairs(strings) do hideHost(s) end
		end
	end

	function SetPieces:_partyConfetti(m: Model, centre: Vector3): { ParticleEmitter }
		local host = part({ Name = "LVD_Confetti", Size = Vector3.new(4, 0.2, 4), Transparency = 1,
			CFrame = CFrame.new(centre.X, 10.6, centre.Z) })
		host.Parent = m
		local out = {}
		for i, colour in ipairs({ GOLD, WHITE, Color3.fromRGB(205, 50, 45), Color3.fromRGB(63, 168, 184) }) do
			local e = Instance.new("ParticleEmitter")
			e.Name = "Confetti" .. i
			e.Color = ColorSequence.new(colour)
			e.EmissionDirection = Enum.NormalId.Bottom
			e.Shape = Enum.ParticleEmitterShape.Box
			e.Speed = NumberRange.new(3, 7)
			e.SpreadAngle = Vector2.new(50, 50)
			e.Acceleration = Vector3.new(0, -9, 0)
			e.Drag = 1.6
			e.Lifetime = NumberRange.new(3.2, 4.4)
			e.Size = NumberSequence.new(0.28)
			e.Squash = NumberSequence.new(0.55)
			e.Rotation = NumberRange.new(0, 360)
			e.RotSpeed = NumberRange.new(-320, 320)
			e.LightEmission = 0.1
			e.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.85, 0), NumberSequenceKeypoint.new(1, 1),
			})
			e.Rate = 60
			e.Enabled = false
			e.Parent = host
			table.insert(out, e)
		end
		return out
	end

	-- Where the dancers stand: a ring of clear floor round the table.
	function SetPieces:_partyRing(centre: Vector3, n: number, params: OverlapParams, rparams: RaycastParams): { Vector3 }
		local out = {}
		local ring = num(LD.RING, 5.5)
		for _, r in ipairs({ ring, ring + 1.5, ring - 1.2, ring + 3 }) do
			local slots = math.max(math.floor(2 * math.pi * r / 2.2), n)
			local phase = self.rng:NextNumber(0, math.pi * 2)
			for k = 0, slots - 1 do
				if #out >= n then return out end
				local a = phase + k / slots * math.pi * 2
				local p = centre + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
				local free = true
				for _, q in ipairs(out) do
					if flat(q - p).Magnitude < 2 then free = false break end
				end
				if free and self:_floorClear(p.X, p.Z, 1.4, 1.4, params, rparams) then
					table.insert(out, p)
				end
			end
		end
		return out
	end

	--[[
		The party. `seconds` defaults to the CASHOUT phase's length. Returns
		(true, why) when it is up, (false, why) when it could not be staged.
	]]
	function SetPieces:leavingDo(seconds: number?): (boolean, string)
		local live = self.leavingRec
		if live and live.alive then return false, "the leaving do is already on" end
		local secs = seconds or num(Config.PHASE_DURATION and Config.PHASE_DURATION.CASHOUT, 22)
		local group: { Instance } = {}
		local params = self:_overlapParams()
		local rparams = self:_rayParams()
		local centre = self:_partyCentre(params, rparams)
		if not centre then return false, "no clear floor for the party" end

		local d = director()
		if d then pcall(function() d:note("LEAVING_DO", secs) end) end

		local rec: any = {
			alive = true, centre = centre, group = group, interns = {} :: { Model },
			startedAt = os.clock(), endsAt = os.clock() + secs, confettiBursts = 0, hops = 0,
		}
		self.leavingRec = rec

		-- the bull, in sunglasses (a pair already on stays on)
		rec.glasses = self:_bullGlasses(group)
		-- the table, the cake, the banner, the confetti
		local m = self:_partyTable(centre, group)
		rec.model = m
		self:_partyBanner(m, centre)
		local confetti = self:_partyConfetti(m, centre)
		-- the disco ball, over the table
		local ball = self:_dress("DSC_DiscoBall", CFrame.new(centre.X, 9, centre.Z), group)
		if ball then
			local bcf, bsize = ball:GetBoundingBox()
			local want = Vector3.new(centre.X - 3, 11.6 - bsize.Y / 2, centre.Z - 2)
			-- turn it about its own middle (its pivot is not its middle: Stunts' party measured that)
			ball.PrimaryPart = nil
			ball.WorldPivot = CFrame.new(bcf.Position)
			ball:PivotTo(CFrame.new(want))
			rec.ball = ball
		end
		-- the lights: Stunts' own show, inside the party model, and the wash
		local st = self.lightShowHost
		if st and st._lightShow then
			local ok, show = pcall(function()
				return st:_lightShow(m, "party", CFrame.new(centre.X, 9.6, centre.Z),
					{ beams = num(LD.BEAMS, 10), around = true, range = 30, tilt = math.rad(-16), spots = 4,
						target = centre, spotHeight = 10, speed = 1.2, seconds = secs })
			end)
			if ok then rec.show = show else warn("[SetPiecesParty] light show: " .. tostring(show)) end
			if st.event then
				pcall(function() st.event:FireAllClients({ kind = "party", on = true, seconds = secs, tint = "party" }) end)
				rec.wash = true
			end
		end
		-- the interns, in a ring, facing the cake
		local spots = self:_partyRing(centre, math.floor(num(LD.INTERNS, 6)), params, rparams)
		for _, p in ipairs(spots) do
			local it = self:_spawn("INT_Intern", p, centre)
			if it then
				for _, dd in ipairs(it:GetDescendants()) do
					if dd:IsA("BasePart") then dd.CanCollide = false end
				end
				local hum = it:FindFirstChildOfClass("Humanoid")
				if hum then hum.WalkSpeed = 0 end
				it:SetAttribute("BSLeavingDo", true)
				table.insert(rec.interns, it)
			end
		end
		sfx("LEAVING_DO")
		self:_fx({ kind = "leavingDo", seconds = secs })

		-- the dancing (a hop each, on their own beat), the ball's turn, the confetti
		task.spawn(function()
			local nextHop = {}
			local nextConfetti = os.clock() + 0.4
			while rec.alive and self.leavingRec == rec and os.clock() < rec.endsAt do
				local now = os.clock()
				for i, it in ipairs(rec.interns) do
					local hum = it.Parent and it:FindFirstChildOfClass("Humanoid")
					if hum and now >= (nextHop[i] or 0) then
						hum.Jump = true
						rec.hops += 1
						nextHop[i] = now + self.rng:NextNumber(num(LD.HOP_MIN, 0.7), num(LD.HOP_MAX, 1.6))
					end
				end
				if rec.ball and rec.ball.Parent then
					rec.ball:PivotTo(rec.ball:GetPivot() * CFrame.Angles(0, math.rad(4), 0))
				end
				if now >= nextConfetti then
					nextConfetti = now + num(LD.CONFETTI_EVERY, 3.5)
					rec.confettiBursts += 1
					for _, e in ipairs(confetti) do if e.Parent then e.Enabled = true end end
					task.delay(0.35, function()
						for _, e in ipairs(confetti) do if e.Parent then e.Enabled = false end end
					end)
				end
				task.wait(0.1)
			end
			if self.leavingRec == rec then self:_endLeavingDo() end
		end)
		return true, ("party at (%.0f, %.0f), %d intern(s), lights %s"):format(centre.X, centre.Z, #rec.interns,
			if rec.show then "on" else "off")
	end

	-- Take it all down (the phase moved on, the stage was cleared, or time).
	function SetPieces:_endLeavingDo()
		local rec = self.leavingRec
		if not rec then return end
		self.leavingRec = nil
		rec.alive = false
		rec.endedAt = os.clock()
		for _, it in ipairs(rec.interns) do
			if it.Parent then self:_despawn(it) end
		end
		for _, inst in ipairs(rec.group) do
			if inst.Parent then inst:Destroy() end
			self:_untrack(inst)
		end
		if rec.wash then
			local st = self.lightShowHost
			if st and st.event then
				pcall(function() st.event:FireAllClients({ kind = "party", on = false }) end)
			end
		end
		local d = director()
		if d then pcall(function() d:done("LEAVING_DO") end) end
		self.lastLeavingRec = rec
	end

	local baseOnPhase = SetPieces.onPhase
	function SetPieces:onPhase(phase: string, payload: any)
		baseOnPhase(self, phase, payload)
		local P = Config.PHASE
		if phase == P.CASHOUT and typeof(payload) == "table" and payload.ending == "LEAVING_DO"
			and LD.ON ~= false then
			task.spawn(function()
				local ok, why = self:leavingDo(tonumber(payload.seconds or payload.timeLeft))
				if not ok then warn("[SetPiecesParty] no leaving do: " .. tostring(why)) end
			end)
		elseif phase ~= P.CASHOUT and self.leavingRec then
			self:_endLeavingDo()
		end
	end

	local baseClear = SetPieces._clearStage
	function SetPieces:_clearStage(...)
		baseClear(self, ...)
		if self.leavingRec then self:_endLeavingDo() end
		self.poolCostumeRec = nil
	end

	-- ═════════════════════════════════════════════════════════════════
	-- THE POOL COSTUME
	-- ═════════════════════════════════════════════════════════════════
	-- Is `pos` (a root) standing in this water part? A disc is a Cylinder
	-- lying on its side (its axis is world up); a sheet is an upright box.
	local function inWater(p: BasePart, pos: Vector3): boolean
		if not p.Parent then return false end
		local above = pos.Y - p.Position.Y
		if above < -1 or above > num(PC.ABOVE, 7) then return false end
		if p.Shape == Enum.PartType.Cylinder then
			return flat(pos - p.Position).Magnitude <= math.min(p.Size.Y, p.Size.Z) / 2
		end
		local lp = p.CFrame:PointToObjectSpace(pos)
		return math.abs(lp.X) <= p.Size.X / 2 and math.abs(lp.Z) <= p.Size.Z / 2
	end
	SetPieces._inWater = function(_self, p, pos) return inWater(p, pos) end

	function SetPieces:_poolCostumeWatch(flood: any, secs: number)
		local rec = { flood = flood, dressed = {} :: { [string]: boolean }, tried = {} :: { [string]: boolean },
			log = {} :: { string } }
		self.poolCostumeRec = rec
		local token = self.dressToken
		local drainAt = os.clock() + secs - 0.1
		task.spawn(function()
			while self.flood == flood and self.dressToken == token and os.clock() < drainAt
				and self.poolCostumeRec == rec do
				for _, plr in ipairs(Players:GetPlayers()) do
					local char = plr.Character
					local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
					if root and not rec.tried[plr.Name] then
						for _, w in ipairs(flood.parts) do
							if CollectionService:HasTag(w, "BS_Water") and inWater(w, root.Position) then
								rec.tried[plr.Name] = true
								task.spawn(function()
									local on = false
									local fn = self.costumeHandler
									if fn then
										local ok, res = pcall(fn, plr, "POOL", "POOL_PARTY")
										on = ok and res == true
									end
									rec.dressed[plr.Name] = on
									table.insert(rec.log, plr.Name .. (if on then " dressed" else " not dressed"))
								end)
								break
							end
						end
					end
				end
				task.wait(num(PC.CHECK, 0.25))
			end
		end)
	end

	local basePool = SetPieces.poolParty
	function SetPieces:poolParty(seconds: number?, ...)
		local r = table.pack(basePool(self, seconds, ...))
		local flood = self.flood
		if flood and PC.ON ~= false then
			local secs = seconds or num((Config.SET_PIECES and Config.SET_PIECES.POOL or {}).SECONDS, 30)
			self:_poolCostumeWatch(flood, secs)
		end
		return table.unpack(r, 1, r.n)
	end
end
