--!nonstrict
--[[
	OfficeDrills — OCT3 LANE C2 (2026-10-03). Three office situations, none
	of them announced. Not a service: an extension of SetPieces' own class,
	installed by a guarded block at the end of SetPieces.luau (after
	SetPiecesMemes), handed the same local helpers. It uses SetPieces' own
	machinery — _visitor / _visitorLeave for the lift, _nav / _plan /
	_standOff for the floor (the clear-floor grid, so nobody walks through a
	desk), _track / dressToken for the bell — so the bell takes all of it.

	  FIRE DRILL     the alarm strobes (client lighting, OfficeDrills.client).
	                 Everybody is meant to go to the lift. GRACE seconds later,
	                 anybody still at a terminal (seated, or within DESK_RADIUS
	                 of a "Your PC" monitor) is picked up by a firefighter and
	                 carried to the lift across his shoulders. The terminal is
	                 a ScreenGui: it stays open, and they can keep trading the
	                 whole way (nothing sends them "away"). No banner, no text
	                 except a toast to whoever was carried.
	  THE HR MEETING one player is walked into a glass room built on the floor
	                 for the occasion. Everyone can see in. HR gestures broadly
	                 for SECONDS and puts a sticker on them. The door slides
	                 open, and the whole floor gets a small "IT WENT WELL."
	                 toast. No banner. (Audio parked: the glass is soundproof
	                 in spirit; nothing plays.)
	  THE ELEVATOR   the boss comes out of the lift, stands next to one player,
	                 and walks them back to it. They vanish at the door line
	                 (the lift is a solid block: nobody stands inside it) into a
	                 lift car built far off the map. SECONDS of nothing, the
	                 camera holding on the two of them (client), the floor
	                 numbers going up. Then a toast: "Good talk." They come back
	                 out of the lift doors alone. No banner.

	HOW A PLAYER IS MOVED. The proven ArrestStaging escort pattern: the root
	is anchored and placed every Heartbeat (a leash behind the NPC, the
	firefighter's shoulders, the spot in the car), WalkSpeed / Jump at 0, a
	walk track on their own Animator while they are led. Every hold is in
	self.drillHolds and is released — anchoring, speeds, PlatformStand, put
	back on the floor — at the bell (_clearStage), on respawn, on leaving,
	and by a watchdog if a scene ever dies holding somebody.

	THE SCHEDULE. Not Fortune rows: a Fortune colour row always telegraphs,
	and the telegraph IS a banner. So each trading day rolls its own
	(Config.OFFICE_DRILLS.SCHEDULE) when the day opens, at most MAX_PER_DAY,
	and never on a test's frozen 36000 s day.

	THE NPCs. Three new templates in ServerStorage.SetPieces, built from
	Config.NPC_LOOK catalog ids at install (NpcFactory's approach, its own
	build here because its cast table is local): FIR_Firefighter (no
	firefighter catalog ids exist: a plain body painted turnout-khaki, the
	helmet and reflective bands are Parts — a TODO), HR_Rep (the slim Woman
	body and head, grey coat and trousers, glasses), NPC_Boss (the black
	pinstripe suit). If a build fails the scene borrows NPC_Plumber /
	SEC_Agent / NPC_Bodyguard instead and still runs.

	Records the tests read: drillRec, hrRec, elvRec, drillSchedule.
	Parts props (the glass room, the helmet, the lift car, the sticker) are
	Blender TODOs in ISSUES.md.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any
-- OCT6 F2: THE ELEVATOR's pace (pure; tools/f2_staging_check.luau)
local StagingRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("StagingRules")) :: any
-- (2026-10-21): an NPC going to a moving player follows her LIVE position
local Chase = require(script.Parent:WaitForChild("Chase")) :: any
-- Batch 13 (2026-10-04): Blender meshes over the Parts props (shared/PropMesh);
-- the Parts version stays as the fallback
local PropMesh: any = (function()
	local ok, mod = pcall(function()
		return require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("PropMesh", 5) :: ModuleScript)
	end)
	return if ok then mod else nil
end)()
-- integration pass: server poses held visible on every machine (shared/PoseTag)
local PoseTag: any = (function()
	local m = game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("PoseTag", 5)
	local ok, mod = pcall(function() return require(m :: ModuleScript) end)
	return if ok and mod then mod else { mark = function() end }
end)()

-- 2026-10-04: the owner's sounds (shared/SoundBank, Config.SOUND_USE)
local SoundBank: any = (function()
	local ok, mod = pcall(function()
		return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SoundBank", 5) :: ModuleScript)
	end)
	return if ok and mod then mod else nil
end)()
local function sfx(key: string, where: any?, opts: any?): Sound?
	if not SoundBank then return nil end
	local ok, s = pcall(SoundBank.playUse, key, where, opts)
	return if ok then s else nil
end
local function unsfx(s: Sound?, fade: number?)
	if s and SoundBank then pcall(SoundBank.stop, s, fade) end
end
-- the alarm's speaker: the ceiling over the middle of the floor
local ALARM_HEIGHT = 11

local R6_WALK = "rbxassetid://180426354"
local R15_WALK = "rbxassetid://507777826"

return function(SetPieces: any, H: any)
	local part, flat, yawAlong, num = H.part, H.flat, H.yawAlong, H.num
	local FLOOR_CENTRE: Vector3 = H.FLOOR_CENTRE
	local NAVY, GOLD, WHITE, INK, METAL = H.NAVY, H.GOLD, H.WHITE, H.INK, H.METAL

	local function OD(): any return Config.OFFICE_DRILLS or {} end
	local function sec(name: string): any return OD()[name] or {} end

	-- ═══════════════════════════════════════════════════════════════════
	-- players
	-- ═══════════════════════════════════════════════════════════════════
	local function rootOf(plr: Player): BasePart?
		local c = plr.Character
		local hum = c and c:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then return nil end
		return c:FindFirstChild("HumanoidRootPart") :: BasePart?
	end

	-- 2026-10-05: through SeatSafe (Sit = false until the seat is empty);
	-- the old weld:Destroy() could leave hum.SeatPart stuck on the chair
	local SeatSafe = require(script.Parent:WaitForChild("SeatSafe"))
	local function unseat(hum: Humanoid)
		SeatSafe.standUp(hum)
	end

	-- root height above the floor when standing (ArrestStaging's measure)
	local function standHeight(char: Model, hum: Humanoid, root: BasePart): number
		if hum.RigType == Enum.HumanoidRigType.R6 then
			local leg = char:FindFirstChild("Left Leg") :: BasePart?
			return (if leg then leg.Size.Y else 2) + root.Size.Y / 2
		end
		return hum.HipHeight + root.Size.Y / 2
	end

	local function loadTrack(animator: Animator, id: string, looped: boolean): AnimationTrack?
		local a = Instance.new("Animation")
		a.AnimationId = id
		local ok, track = pcall(function() return animator:LoadAnimation(a) end)
		if not ok then return nil end
		track.Looped = looped
		return track
	end

	-- Free to be the subject of one of these: alive, not held by us, not
	-- held by anybody else (an arrest anchors its victim).
	function SetPieces:_drillFree(plr: Player): boolean
		local root = rootOf(plr)
		if not root or root.Anchored then return false end
		if self.drillHolds and self.drillHolds[plr] then return false end
		return true
	end

	function SetPieces:_drillPick(target: Player?): Player?
		if target then return if self:_drillFree(target) then target else nil end
		local pool = {}
		for _, p in ipairs(Players:GetPlayers()) do
			if self:_drillFree(p) then table.insert(pool, p) end
		end
		if #pool == 0 then return nil end
		return pool[self.rng:NextInteger(1, #pool)]
	end

	--[[
		A HOLD. The player's root is anchored and `h.target()` (a CFrame, or
		nil to leave it) is written every Heartbeat. `h.walking(true)` plays
		a walk on their own Animator (it replicates, as the arrest's does).
	]]
	function SetPieces:_hold(plr: Player, mode: string, maxSeconds: number?): any?
		local char = plr.Character
		local root = rootOf(plr)
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not (char and root and hum) then return nil end
		-- out of the chair FIRST: the stand-up yields (a frame, usually), and
		-- everything below must read the body as it is after it
		unseat(hum)
		if hum.Health <= 0 or not root.Parent then return nil end
		self.drillHolds = self.drillHolds or {}
		local old = self.drillHolds[plr]
		if old then self:_release(old) end
		local h = {
			plr = plr, char = char, root = root, hum = hum, mode = mode,
			prevAnchored = root.Anchored, prevWalk = hum.WalkSpeed, prevJP = hum.JumpPower,
			prevJH = hum.JumpHeight, prevPS = hum.PlatformStand,
			standY = standHeight(char, hum, root), target = nil, track = nil, released = false,
			at = os.clock(),
		}
		hum.WalkSpeed = 0
		hum.JumpPower = 0
		hum.JumpHeight = 0
		root.Anchored = true
		char:SetAttribute("BSDrillHeld", mode)
		h.conn = RunService.Heartbeat:Connect(function()
			if h.released or not root.Parent then return end
			if h.target then
				local ok, cf = pcall(h.target)
				if ok and typeof(cf) == "CFrame" then root.CFrame = cf end
			end
		end)
		h.walking = function(on: boolean)
			if on and not h.track then
				pcall(function()
					local animator = hum:FindFirstChildOfClass("Animator")
					if not animator then return end
					local id = if hum.RigType == Enum.HumanoidRigType.R6 then R6_WALK else R15_WALK
					local track = loadTrack(animator, id, true)
					if track then
						track.Priority = Enum.AnimationPriority.Action
						track:Play(0.2)
						track:AdjustSpeed(h.animSpeed or 0.6)   -- OCT6 F2: the lift walk is quicker
						h.track = track
					end
				end)
			elseif not on and h.track then
				pcall(function() h.track:Stop(0.2) end)
				h.track = nil
			end
		end
		self.drillHolds[plr] = h
		-- the watchdog: no scene keeps anybody longer than this
		task.delay(maxSeconds or 90, function()
			if not h.released then
				warn("[OfficeDrills] watchdog released " .. plr.Name .. " (" .. mode .. ")")
				self:_release(h, nil)
			end
		end)
		return h
	end

	-- Let go. `placeAt` stands them there first (a floor CFrame: feet at its Y).
	function SetPieces:_release(h: any, placeAt: CFrame?)
		if not h or h.released then return end
		h.released = true
		if h.conn then h.conn:Disconnect() h.conn = nil end
		if h.track then pcall(function() h.track:Stop(0.2) end) h.track = nil end
		if self.drillHolds and self.drillHolds[h.plr] == h then self.drillHolds[h.plr] = nil end
		local root, hum, char = h.root, h.hum, h.char
		if not (root and root.Parent and hum and hum.Parent) then return end
		pcall(function()
			if placeAt then
				root.CFrame = placeAt * CFrame.new(0, h.standY, 0)
			end
			root.Anchored = h.prevAnchored == true
			hum.WalkSpeed = h.prevWalk
			hum.JumpPower = h.prevJP
			hum.JumpHeight = h.prevJH
			hum.PlatformStand = h.prevPS == true
			char:SetAttribute("BSDrillHeld", nil)
		end)
		-- a limp carry stands up LAST (integration pass: Bodies' ragdoll was
		-- started before the hold, so the hold's saved values are the limp
		-- ones and the ragdoll's are the real ones; undone in that order, the
		-- root ends unanchored and owned by the player again)
		if h.unlimp then
			local f = h.unlimp
			h.unlimp = nil
			pcall(f)
		end
	end

	function SetPieces:_releaseAll(toFloor: boolean)
		for _, h in pairs(self.drillHolds or {}) do
			local placeAt = nil
			if toFloor and h.mode == "elevator" then
				placeAt = CFrame.lookAt(self.liftOut, Vector3.new(FLOOR_CENTRE.X, 0, FLOOR_CENTRE.Z))
			elseif toFloor and h.root and h.root.Parent then
				-- carried / in the meeting: straight down onto the floor where they are
				local p = h.root.Position
				local look = flat(h.root.CFrame.LookVector)
				if look.Magnitude < 0.1 then look = Vector3.new(0, 0, -1) end
				placeAt = CFrame.lookAt(Vector3.new(p.X, 0, p.Z), Vector3.new(p.X, 0, p.Z) + look.Unit)
			end
			self:_release(h, placeAt)
		end
		self.drillHolds = {}
	end

	-- The leash: `h` follows `leader` `gap` studs behind, facing him.
	local function leash(h: any, leader: Model, gap: number)
		local last = h.root.Position
		h.target = function()
			if not leader.Parent then return nil end
			local c = leader:GetPivot().Position
			local y = h.standY
			local d = Vector3.new(c.X - last.X, 0, c.Z - last.Z)
			local p = Vector3.new(last.X, y, last.Z)
			local moving = d.Magnitude > gap + 0.05
			if moving then
				p = Vector3.new(c.X, y, c.Z) - d.Unit * gap
			end
			h.walking(moving)
			last = p
			local face = Vector3.new(c.X, y, c.Z)
			if (face - p).Magnitude < 0.05 then return nil end
			return CFrame.lookAt(p, face)
		end
	end

	-- SetPiecesMemes defines this; ours if it did not install
	if not SetPieces._toastTo then
		function SetPieces:_toastTo(plr: Player, text: string)
			self.market:FireClient(plr, { phase = "toast", id = "SETPIECE_TOAST", text = text, hold = 3.6 })
			self.toastLog = self.toastLog or {}
			table.insert(self.toastLog, { at = os.clock(), to = plr.Name, text = text })
			if #self.toastLog > 40 then table.remove(self.toastLog, 1) end
		end
	end

	local function toastAll(self, text: string)
		for _, p in ipairs(Players:GetPlayers()) do self:_toastTo(p, text) end
	end

	-- ═══════════════════════════════════════════════════════════════════
	-- THE THREE NPCs (built at install, published to ServerStorage.SetPieces)
	-- ═══════════════════════════════════════════════════════════════════
	local TURNOUT = Color3.fromRGB(176, 146, 86)     -- turnout-coat khaki
	local GLOVE = Color3.fromRGB(40, 36, 32)
	local BOOT = Color3.fromRGB(28, 26, 26)
	local BLACK = Color3.fromRGB(24, 24, 28)
	local SHOE = Color3.fromRGB(32, 35, 42)
	local HELMET = Color3.fromRGB(240, 186, 34)
	local REFLECT = Color3.fromRGB(226, 232, 150)

	local SPECS = {
		-- OCT6 F6: the owner's turnout suit (Config.OUTFITS.FIRE_SUIT, a layered
		-- full suit with its own reflective bands; no helmet in it, so the
		-- HeadFit helmet stays and the Parts bands are left off when it is on)
		FIR_Firefighter = { head = "serious", wear = { "fire_suit" }, hair = nil, fallback = "NPC_Plumber",
			paint = { torso = TURNOUT, arms = TURNOUT, hands = GLOVE, hips = TURNOUT, legs = TURNOUT, feet = BOOT } },
		HR_Rep = { head = "woman", body = "WOMAN_BODY", wear = { "gray_coat", "gray_pants", "nerd_glasses" },
			hair = "brunette", fallback = "SEC_Agent", paint = { feet = SHOE } },
		NPC_Boss = { head = "serious", wear = { "pinstripe_bodysuit" }, hair = "short_slickback", fallback = "NPC_Bodyguard",
			paint = { torso = BLACK, arms = BLACK, hips = BLACK, legs = BLACK, feet = SHOE } },
	}
	SetPieces.DRILL_SPECS = SPECS

	local PART_ROLE = {
		Head = "head", UpperTorso = "torso", LowerTorso = "hips",
		LeftUpperArm = "arms", LeftLowerArm = "arms", RightUpperArm = "arms", RightLowerArm = "arms",
		LeftHand = "hands", RightHand = "hands",
		LeftUpperLeg = "legs", LeftLowerLeg = "legs", RightUpperLeg = "legs", RightLowerLeg = "legs",
		LeftFoot = "feet", RightFoot = "feet",
		Torso = "torso", ["Left Arm"] = "arms", ["Right Arm"] = "arms", ["Left Leg"] = "legs", ["Right Leg"] = "legs",
	}
	local LAYERED = { Pants = true, Shorts = true, DressSkirt = true, TShirt = true, Shirt = true, Sweater = true, Jacket = true,
		LeftShoe = true, RightShoe = true }
	local ORDER = { Pants = 5, Shorts = 6, DressSkirt = 7, TShirt = 8, Shirt = 9, Sweater = 10, Jacket = 11 }

	local function lookItem(key: string): any
		local L = Config.NPC_LOOK or {}
		local it = L.ITEMS and L.ITEMS[key]
		if type(it) ~= "table" or not it.id then return nil end
		local ok, accType = pcall(function() return (Enum.AccessoryType :: any)[it.type] end)
		if not ok or not accType then return nil end
		local e: any = { AssetId = it.id, AccessoryType = accType, IsLayered = LAYERED[it.type] == true }
		if e.IsLayered then e.Order = ORDER[it.type] or 10 end
		return e
	end

	local function paintRig(m: Model, spec: any, skin: Color3)
		for _, d in ipairs(m:GetChildren()) do
			if d:IsA("BodyColors") then d:Destroy() end
		end
		local paint = spec.paint or {}
		for name, role in pairs(PART_ROLE) do
			local p = m:FindFirstChild(name)
			if p and p:IsA("BasePart") then
				local c = paint[role]
				if role == "head" or (role == "hands" and not c) then c = skin end
				p.Color = c or skin
			end
		end
	end

	local function buildRig(name: string): Model?
		local spec = SPECS[name]
		local L = Config.NPC_LOOK or {}
		local skins = L.SKIN or { Color3.fromRGB(226, 178, 138) }
		local skin = skins[math.random(1, #skins)]
		local desc = Instance.new("HumanoidDescription")
		local list = {}
		for _, key in ipairs(spec.wear or {}) do
			local e = lookItem(key)
			if e then table.insert(list, e) end
		end
		if spec.hair then
			local e = lookItem(spec.hair)
			if e then table.insert(list, e) end
		end
		pcall(function() desc:SetAccessories(list, true) end)
		local head = L.HEADS and L.HEADS[spec.head]
		if head then desc.Head = head desc.Face = 0 end
		if spec.body and type(L[spec.body]) == "table" then
			local d: any = desc
			for k, id in pairs(L[spec.body]) do if k ~= "Head" then d[k] = id end end
		end
		desc.HeadColor = skin
		desc.TorsoColor = skin
		desc.LeftArmColor, desc.RightArmColor = skin, skin
		desc.LeftLegColor, desc.RightLegColor = skin, skin
		local ok, m = pcall(function()
			return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
		end)
		desc:Destroy()
		if not ok or typeof(m) ~= "Instance" then
			warn("[OfficeDrills] " .. name .. " did not build: " .. tostring(m))
			return nil
		end
		m.Name = name
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("LuaSourceContainer") then d:Destroy() end
		end
		paintRig(m, spec, skin)
		local hum = m:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		end
		local root = m:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			root.Transparency = 1
			m.PrimaryPart = root
		end
		for _, acc in ipairs(m:GetChildren()) do
			if acc:IsA("Accessory") then
				for _, p in ipairs(acc:GetDescendants()) do
					if p:IsA("BasePart") then
						p.CanCollide = false
						p.CanTouch = false
						p.CanQuery = false
						p.Massless = true
					end
				end
			end
		end
		m:SetAttribute("NpcFactory", true)
		m:SetAttribute("NpcRole", name)
		m:SetAttribute("NpcSkin", skin)
		return m
	end

	function SetPieces:_buildDrillRigs()
		local folder = ServerStorage:FindFirstChild("SetPieces")
		if not folder then return end
		for name in pairs(SPECS) do
			local m = buildRig(name)
			if m then
				local old = folder:FindFirstChild(name)
				if old then old:Destroy() end
				m.Parent = folder
			end
		end
		self.drillRigsBuilt = true
	end

	-- The template to clone: ours, or the borrowed one if ours did not build.
	function SetPieces:_drillTemplate(name: string): string
		if self.folder and self.folder:FindFirstChild(name) then return name end
		return SPECS[name] and SPECS[name].fallback or name
	end

	-- Kit parts on a spawned rig: an explicit Weld with C0 (never a
	-- WeldConstraint — they record their offset late).
	local function kitPart(m: Model, host: BasePart, props: any, offset: CFrame): Part
		local p = part(props)
		p.Anchored = false
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Massless = true
		p.CFrame = host.CFrame * offset
		local w = Instance.new("Weld")
		w.Part0 = host
		w.Part1 = p
		w.C0 = offset
		w.Parent = p
		p.Parent = m
		return p
	end

	-- The firefighter: helmet and reflective bands (Parts — Blender TODO).
	-- On the borrowed plumber, the overalls come off and the paint goes on.
	function SetPieces:_dressFirefighter(m: Model)
		if m:GetAttribute("NpcRole") ~= "FIR_Firefighter" then
			for _, d in ipairs(m:GetChildren()) do
				if d:IsA("Shirt") or d:IsA("Pants") then d:Destroy() end
			end
			paintRig(m, SPECS.FIR_Firefighter, (m:FindFirstChild("Head") :: any) and m.Head.Color or WHITE)
		end
		for _, acc in ipairs(m:GetChildren()) do
			if acc:IsA("Accessory") and acc.AccessoryType == Enum.AccessoryType.Hair then acc:Destroy() end
		end
		local head = m:FindFirstChild("Head") :: BasePart?
		if head then
			--[[
				B9 (2026-10-04, L2): fitted with Shared.HeadFit (the measured
				outline and crown, like the EZ crown), not sized from head.Size.
				The old box-sized dome is the fallback if the fit fails.
			]]
			local fitted = pcall(function()
				local HeadFit = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HeadFit", 2) :: ModuleScript) :: any
				local hl = HeadFit.helmet(head, m, { name = "FIR_Helmet", brimName = "FIR_Brim", colour = HELMET })
				m:SetAttribute("HelmetFit", true)
				-- the Blender helmet (FIR_HelmetMesh) carries its own shield
				if hl.mesh then return end
				-- the shield on the front of the dome, leaning back with it
				local at = hl.surface(0.42, 0)
				local below = hl.surface(0.3, 0)
				local shield = kitPart(m, head, { Name = "FIR_Shield", Size = Vector3.new(0.42, 0.5, 0.06), Color = NAVY },
					CFrame.lookAt(at, at + (at - below).Unit:Cross(Vector3.xAxis)) * CFrame.new(0, 0, -0.02))
				shield:SetAttribute("OnHelmet", true)
			end)
			if not fitted then
				local hy = head.Size.Y
				local dome = kitPart(m, head, { Name = "FIR_Helmet", Size = Vector3.new(head.Size.X * 1.25, hy * 0.75, head.Size.Z * 1.3),
					Color = HELMET, Material = Enum.Material.SmoothPlastic }, CFrame.new(0, hy * 0.38, 0.04))
				local mesh = Instance.new("SpecialMesh")
				mesh.MeshType = Enum.MeshType.Sphere
				mesh.Parent = dome
				kitPart(m, head, { Name = "FIR_Brim", Shape = Enum.PartType.Cylinder,
					Size = Vector3.new(0.1, head.Size.X * 1.65, head.Size.X * 1.65), Color = HELMET },
					CFrame.new(0, hy * 0.16, 0.18) * CFrame.Angles(0, 0, math.pi / 2))
				kitPart(m, head, { Name = "FIR_Shield", Size = Vector3.new(0.42, 0.5, 0.06), Color = NAVY },
					CFrame.new(0, hy * 0.5, -head.Size.Z * 0.62) * CFrame.Angles(math.rad(-12), 0, 0))
			end
		end
		-- OCT6 F6: the catalog suit has its own bands; Parts bands only without it
		local suited = false
		for _, acc in ipairs(m:GetChildren()) do
			if acc:IsA("Accessory") and (acc.AccessoryType == Enum.AccessoryType.Jacket or string.find(string.lower(acc.Name), "suit")) then suited = true end
		end
		m:SetAttribute("FireSuit", suited)
		for _, pair in ipairs(if suited then {} else { { "UpperTorso", -0.25 }, { "UpperTorso", 0.35 }, { "LeftLowerArm", 0 }, { "RightLowerArm", 0 },
			{ "LeftLowerLeg", 0.1 }, { "RightLowerLeg", 0.1 }, { "Torso", -0.4 } }) do
			local host = m:FindFirstChild(pair[1]) :: BasePart?
			if host then
				kitPart(m, host, { Name = "FIR_Band", Size = Vector3.new(host.Size.X + 0.06, 0.16, host.Size.Z + 0.06),
					Color = REFLECT, Material = Enum.Material.SmoothPlastic }, CFrame.new(0, pair[2], 0))
			end
		end
		m:SetAttribute("Firefighter", true)
	end

	-- Shoulder joints, both kinds (Motor6D and the catalog rigs'
	-- AnimationConstraint), with their resting frames.
	local function arms(m: Model): { any }
		local out = {}
		for _, d in ipairs(m:GetDescendants()) do
			local n = d.Name
			if n == "RightShoulder" or n == "LeftShoulder" or n == "Right Shoulder" or n == "Left Shoulder" then
				local side = if string.find(n, "Right") then 1 else -1
				if d:IsA("Motor6D") then
					table.insert(out, { kind = "m", j = d, base = d.C0, side = side, r6 = string.find(n, " ") ~= nil })
				elseif d:IsA("AnimationConstraint") and d.Attachment0 then
					table.insert(out, { kind = "a", j = d.Attachment0, base = d.Attachment0.CFrame, side = side })
				end
			end
		end
		return out
	end

	local function poseArms(js: { any }, fwd: number, out: number, which: number?)
		for _, a in ipairs(js) do
			if which == nil or which == a.side then
				local rot = if a.r6 then CFrame.Angles(0, 0, a.side * (fwd + out)) else CFrame.Angles(fwd, 0, a.side * out)
				if a.kind == "m" then a.j.C0 = a.base * rot else PoseTag.mark(a.j, a.base) a.j.CFrame = a.base * rot end
			end
		end
	end

	local function restArms(js: { any })
		for _, a in ipairs(js) do
			if a.j.Parent then
				if a.kind == "m" then a.j.C0 = a.base else a.j.CFrame = a.base end
			end
		end
	end

	-- the "Your PC" monitors (the terminals), as floor points
	function SetPieces:_terminals(): { Vector3 }
		local out = {}
		local map = workspace:FindFirstChild("BrokeStreet_Map")
		if not map then return out end
		for _, d in ipairs(map:GetDescendants()) do
			if d:IsA("ProximityPrompt") and d.ObjectText == "Your PC" then
				local p = d.Parent
				local pos = if p and p:IsA("BasePart") then p.Position
					elseif p and p:IsA("Attachment") then p.WorldPosition else nil
				if pos then table.insert(out, Vector3.new(pos.X, 0, pos.Z)) end
			end
		end
		return out
	end

	-- the trader desk tops, for the tests' clipping checks
	function SetPieces:_deskBoxes(): { any }
		local out = {}
		for _, d in ipairs(self:_desks()) do
			table.insert(out, { cf = d.top.CFrame, size = d.top.Size, name = d.model:GetFullName() })
		end
		return out
	end

	-- ═══════════════════════════════════════════════════════════════════
	-- FIRE DRILL
	-- ═══════════════════════════════════════════════════════════════════
	local STROBES = {
		Vector3.new(-30, 11.2, -20), Vector3.new(30, 11.2, -20), Vector3.new(0, 11.2, -6),
		Vector3.new(-30, 11.2, 8), Vector3.new(30, 11.2, 8), Vector3.new(0, 11.2, 30),
	}

	-- Who is still at a terminal: seated, or within DESK_RADIUS of a monitor,
	-- and not already at the lift.
	function SetPieces:_stayers(): { Player }
		local F = sec("FIRE_DRILL")
		local terms = self:_terminals()
		local out = {}
		for _, p in ipairs(Players:GetPlayers()) do
			local root = rootOf(p)
			local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			if root and hum and self:_drillFree(p) then
				local atLift = flat(root.Position - self.liftOut).Magnitude <= num(F.EVAC_RADIUS, 12)
				local atDesk = hum.SeatPart ~= nil
				for _, tp in ipairs(terms) do
					if flat(root.Position - tp).Magnitude <= num(F.DESK_RADIUS, 7) then atDesk = true break end
				end
				if atDesk and not atLift then table.insert(out, p) end
			end
		end
		return out
	end

	-- Across his shoulders, face down, head to his right.
	local function carryFrame(ff: Model, lift: number): CFrame?
		local r = ff:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not r then return nil end
		local cf = r.CFrame
		local pos = cf.Position + Vector3.new(0, lift, 0)
		return CFrame.fromMatrix(pos, -cf.LookVector, cf.RightVector, cf.UpVector)
	end

	-- A spot to put somebody down, in front of the lift, i-th of n.
	function SetPieces:_dropSpot(i: number): Vector3
		local offs = { -3, 3, -6, 6, 0 }
		local dx = offs[(i - 1) % #offs + 1]
		return Vector3.new(self.liftOut.X + dx, 0, self.liftOut.Z - 4.5)
	end

	function SetPieces:_carryOut(rec: any, plr: Player, i: number)
		local F = sec("FIRE_DRILL")
		local token = rec.token
		local alive = function() return self.dressToken == token and self.drillRec == rec end
		local m = self:_visitor(self:_drillTemplate("FIR_Firefighter"), alive, num(F.WALK_SPEED, 14))
		if not m then return end
		self:_dressFirefighter(m)
		table.insert(rec.firefighters, m)
		local aliveM = function() return alive() and m.Parent ~= nil end
		local entry = { who = plr.Name, picked = false, dropped = false, maxLift = 0, minLift = math.huge,
			trail = {}, typing = nil, dropAt = nil }
		table.insert(rec.carryLog, entry)
		-- the trail the tests check against the desks
		task.spawn(function()
			while aliveM() and not entry.dropped do
				table.insert(entry.trail, m:GetPivot().Position)
				task.wait(0.2)
			end
		end)
		-- to them, re-planning while they move. (2026-10-21): two legs of a
		-- path to where she WAS still ran to that spot; Chase looks at her
		-- live position while he walks and re-plans when she drifts.
		local reach = 2.6
		rec.chase = {}
		Chase.run(self, m, {
			target = function()
				local r = rootOf(plr)
				return if r then r.Position else nil
			end,
			alive = aliveM,
			reach = reach,
			radii = { reach, reach + 1, reach + 2.2, reach + 3.4 },
			move = function(path, legAlive) return self:_walkPath(m, path, legAlive) end,
			deadline = 25,
			stats = rec.chase,
		})
		if not aliveM() then return end
		local root = rootOf(plr)
		if not root or flat(root.Position - m:GetPivot().Position).Magnitude > reach + 4 or not self:_drillFree(plr) then
			self:_visitorLeave(m, aliveM)
			return
		end
		-- up he goes
		self:_face(m, root.Position, 0.25)
		-- Limp over his shoulder (integration pass, 2026-10-03): lane A's
		-- ragdoll, started BEFORE the hold so each saves the right values.
		-- Its root joint is kept, so the root and the lower torso stay one
		-- rigid piece that the hold places every Heartbeat (anchored); the
		-- waist, hips, shoulders and neck hang off it. Undone after the hold
		-- lets go (h.unlimp at the end of _release), so the drop, the bell,
		-- the watchdog and a leave all restore it; Bodies also undoes it at
		-- the bell and on respawn.
		local unlimp: (() -> ())? = nil
		if F.LIMP ~= false then
			local okB, Bodies = pcall(function() return require(script.Parent:FindFirstChild("Bodies") :: ModuleScript) end)
			if okB and Bodies and Bodies.ragdoll then
				local okR, limp = pcall(function()
					return Bodies:ragdoll(plr, num((Config.BODIES and Config.BODIES.RAGDOLL or {}).MAX_SECONDS, 40), { push = Vector3.zero })
				end)
				if okR and limp then
					local release = Bodies:ragdollHold(plr)
					entry.limp = true
					unlimp = function()
						if release then release() end
						if Bodies:isRagdolled(plr) then Bodies:unragdoll(plr) end
					end
				end
			end
		end
		local h = self:_hold(plr, "carried", 60)
		if not h then
			if unlimp then unlimp() end
			self:_visitorLeave(m, aliveM)
			return
		end
		h.unlimp = unlimp
		if unlimp then h.root.AssemblyLinearVelocity = Vector3.zero end
		entry.picked = true
		rec.carried[plr.Name] = true
		local js = arms(m)
		poseArms(js, math.rad(150), math.rad(20))   -- hands up on the body
		local lift = num(F.CARRY_LIFT, 1.9)
		local from = h.root.CFrame
		local t0 = os.clock()
		h.target = function()
			local goal = carryFrame(m, lift)
			if not goal then return nil end
			local a = math.clamp((os.clock() - t0) / 0.5, 0, 1)
			return from:Lerp(goal, a * a * (3 - 2 * a))
		end
		local ffRoot = m:FindFirstChild("HumanoidRootPart") :: BasePart?
		local sampler = RunService.Heartbeat:Connect(function()
			if ffRoot and h.root.Parent and os.clock() - t0 > 0.6 then
				local d = h.root.Position.Y - ffRoot.Position.Y
				entry.maxLift = math.max(entry.maxLift, d)
				entry.minLift = math.min(entry.minLift, d)
			end
		end)
		-- the trading desk is still theirs: nothing sends them away
		local trade = self.drillTrade
		if trade and trade.awayMessage then
			local ok, msg = pcall(trade.awayMessage, trade, plr.Name)
			entry.typing = ok and msg == nil
		end
		task.wait(0.6)
		local hum = m:FindFirstChildOfClass("Humanoid")
		if hum then hum.WalkSpeed = num(F.CARRY_SPEED, 10) end
		-- to the lift, on a WIDE path: there is a person across his shoulders
		local drop = self:_dropSpot(i)
		local here = m:GetPivot().Position
		local path = self:_plan(self:_nav(3.0), here, drop) or self:_plan(self:_nav(1.6), here, drop) or { here, drop }
		local ok = self:_walkPath(m, path, aliveM)
		sampler:Disconnect()
		restArms(js)
		if not ok then return end   -- the bell: _clearStage's _releaseAll put them down
		-- down, on their feet, facing the room — set down IN FRONT of him,
		-- on the room side (verify pass, 2026-10-03): he walks onto the drop
		-- spot, and standing them on that same spot put them inside his body
		-- (his hanging hands at hip height under their feet). A clear spot
		-- ~1.8 studs room-ward of him, or the drop spot if that is blocked.
		local ffAt = m:GetPivot().Position
		local toRoom = flat(Vector3.new(FLOOR_CENTRE.X, 0, FLOOR_CENTRE.Z) - Vector3.new(ffAt.X, 0, ffAt.Z))
		local downAt = Vector3.new(drop.X, 0, drop.Z)
		if toRoom.Magnitude > 0.1 then
			local cand = Vector3.new(ffAt.X, 0, ffAt.Z) + toRoom.Unit * 1.8
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = { m, plr.Character :: Instance }
			local from = Vector3.new(ffAt.X, 2, ffAt.Z)
			if not workspace:Raycast(from, Vector3.new(cand.X, 2, cand.Z) - from, params) then
				downAt = cand
			end
		end
		local dropCF = CFrame.lookAt(downAt, Vector3.new(FLOOR_CENTRE.X, 0, FLOOR_CENTRE.Z))
		self:_release(h, dropCF)
		entry.dropSound = sfx("BODY_DROP", plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")) ~= nil
		entry.dropped = true
		entry.dropAt = downAt
		self:_toastTo(plr, "YOU HAVE BEEN EVACUATED.")
		task.wait(0.8)
		if aliveM() then self:_visitorLeave(m, aliveM) end
	end

	function SetPieces:fireDrill(opts: any?): boolean
		local F = sec("FIRE_DRILL")
		opts = opts or {}
		local cur = self.drillRec
		if cur and not cur.ended and cur.token == self.dressToken then return false end
		local token = self.dressToken
		local secs = opts.seconds or num(F.SECONDS, 50)
		local grace = opts.grace or num(F.GRACE, 12)
		local rec = { token = token, at = os.clock(), seconds = secs, grace = grace, stayers = {}, carried = {},
			carryLog = {}, firefighters = {}, ended = false }
		self.drillRec = rec
		self:_fx({ kind = "fireDrill", seconds = secs, strobes = STROBES })
		-- the alarm: looped (with its gap) from the ceiling until the drill
		-- ends; a hard ceiling on it in case nothing ends it
		rec.alarm = sfx("FIRE_DRILL", FLOOR_CENTRE + Vector3.new(0, ALARM_HEIGHT, 0), { duration = secs + 45 })
		task.spawn(function()
			local alive = function() return self.dressToken == token and self.drillRec == rec end
			task.wait(grace)
			if not alive() then return end
			local stay = self:_stayers()
			local cap = math.floor(num(F.MAX_FIREFIGHTERS, 4))
			local running = 0
			for i, plr in ipairs(stay) do
				if i > cap then break end
				table.insert(rec.stayers, plr.Name)
				running += 1
				task.spawn(function()
					task.wait((i - 1) * 0.6)
					local ok, err = pcall(self._carryOut, self, rec, plr, i)
					if not ok then warn("[OfficeDrills] carry: " .. tostring(err)) end
					running -= 1
				end)
			end
			local t0 = rec.at
			while alive() and (running > 0 or os.clock() - t0 < secs) do
				task.wait(0.3)
				if running == 0 and os.clock() - t0 >= grace + 2 and #rec.stayers > 0 then break end
				if os.clock() - t0 > secs + 40 then break end
			end
			unsfx(rec.alarm, 0.3)
			if not alive() then return end
			self:_fx({ kind = "fireDrillEnd" })
			rec.ended = true
		end)
		return true
	end

	-- ═══════════════════════════════════════════════════════════════════
	-- THE HR MEETING
	-- ═══════════════════════════════════════════════════════════════════
	local GLASS = Color3.fromRGB(196, 222, 234)

	-- The room: square, S wide, door gap DOOR wide on its -Z side.
	-- Returns the model and its parts by role.
	local function buildRoom(frame: CFrame, S: number, DOOR: number): (Model, any)
		local m = Instance.new("Model")
		m.Name = "HR_GlassRoom"
		local Hh = 8.4
		local T = 0.25
		local roles = { walls = {} }
		local function glass(name, size, at)
			local p = part({ Name = name, Size = size, CFrame = frame * at, Color = GLASS,
				Material = Enum.Material.Glass, Transparency = 0.6, Reflectance = 0.05 })
			p.CanCollide = true
			p.CanQuery = true
			p.CastShadow = false
			p.Parent = m
			table.insert(roles.walls, p)
			return p
		end
		glass("HR_WallBack", Vector3.new(S, Hh, T), CFrame.new(0, Hh / 2, S / 2))
		glass("HR_WallLeft", Vector3.new(T, Hh, S), CFrame.new(-S / 2, Hh / 2, 0))
		glass("HR_WallRight", Vector3.new(T, Hh, S), CFrame.new(S / 2, Hh / 2, 0))
		local w = (S - DOOR) / 2
		glass("HR_WallFrontL", Vector3.new(w, Hh, T), CFrame.new(-(DOOR / 2 + w / 2), Hh / 2, -S / 2))
		glass("HR_WallFrontR", Vector3.new(w, Hh, T), CFrame.new(DOOR / 2 + w / 2, Hh / 2, -S / 2))
		-- the sliding door, a hair outside the front wall
		local door = glass("HR_Door", Vector3.new(DOOR, Hh - 0.7, 0.18), CFrame.new(DOOR, (Hh - 0.7) / 2, -S / 2 - 0.25))
		roles.door = door
		roles.doorOpen = frame * CFrame.new(DOOR, (Hh - 0.7) / 2, -S / 2 - 0.25)
		roles.doorShut = frame * CFrame.new(0, (Hh - 0.7) / 2, -S / 2 - 0.25)
		-- navy posts and a rail round the top
		for _, c in ipairs({ { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }) do
			local post = part({ Name = "HR_Post", Size = Vector3.new(0.4, Hh, 0.4), Color = NAVY,
				CFrame = frame * CFrame.new(c[1] * S / 2, Hh / 2, c[2] * S / 2) })
			post.Parent = m
		end
		for _, r in ipairs({ { Vector3.new(S, 0.3, 0.32), CFrame.new(0, Hh, S / 2) }, { Vector3.new(S, 0.3, 0.32), CFrame.new(0, Hh, -S / 2) },
			{ Vector3.new(0.32, 0.3, S), CFrame.new(-S / 2, Hh, 0) }, { Vector3.new(0.32, 0.3, S), CFrame.new(S / 2, Hh, 0) } }) do
			part({ Name = "HR_Rail", Size = r[1], Color = NAVY, CFrame = frame * r[2] }).Parent = m
		end
		-- the header over the door, with the sign on its outside face
		local header = part({ Name = "HR_Header", Size = Vector3.new(DOOR + 0.4, 0.7, 0.34), Color = NAVY,
			CFrame = frame * CFrame.new(0, Hh - 0.35, -S / 2) })
		header.Parent = m
		local g = Instance.new("SurfaceGui")
		g.Face = Enum.NormalId.Front
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 50
		g.LightInfluence = 0
		g.Parent = header
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 1)
		t.TextWrapped = true
		t.TextScaled = false
		t.Font = Enum.Font.GothamBold
		t.TextSize = 22
		t.TextColor3 = WHITE
		t.Text = "HUMAN RESOURCES"
		t.Parent = g
		roles.sign = t
		-- a table, two sides, and a box of tissues
		local top = part({ Name = "HR_Table", Size = Vector3.new(3.4, 0.18, 1.7), Color = Color3.fromRGB(236, 236, 232),
			CFrame = frame * CFrame.new(0, 2.6, 0.9) })
		top.Parent = m
		for _, lx in ipairs({ -1.5, 1.5 }) do
			part({ Name = "HR_TableLeg", Size = Vector3.new(0.12, 2.5, 0.12), Color = METAL,
				CFrame = frame * CFrame.new(lx, 1.25, 0.9) }).Parent = m
		end
		part({ Name = "HR_Tissues", Size = Vector3.new(0.6, 0.32, 0.4), Color = Color3.fromRGB(150, 196, 220),
			CFrame = frame * CFrame.new(1.1, 2.85, 1.1) }).Parent = m
		part({ Name = "HR_Tissue", Size = Vector3.new(0.22, 0.3, 0.04), Color = WHITE,
			CFrame = frame * CFrame.new(1.1, 3.15, 1.1) }).Parent = m
		-- Batch 14: the Blender frame (posts, sills, top rail, mullions, door
		-- jambs and header, a frosted band that hides nothing), the table and
		-- the tissues, built for S = 10. The glass, the door and the header's
		-- sign stay Parts; the Parts frame and furniture go invisible.
		if PropMesh then
			local okM, mesh = pcall(PropMesh.clone, "HRM_Room")
			if okM and mesh then
				mesh.Name = "HR_RoomMesh"
				if math.abs(S - 10) > 0.05 then PropMesh.scale(mesh, Vector3.new(S / 10, 1, S / 10)) end
				mesh:PivotTo(frame)
				mesh.Parent = m
				local hide = { HR_Post = true, HR_Rail = true, HR_Header = true, HR_Table = true, HR_TableLeg = true,
					HR_Tissues = true, HR_Tissue = true }
				for _, p in ipairs(m:GetChildren()) do
					if p:IsA("BasePart") and hide[p.Name] then p.Transparency = 1 end
				end
			end
		end
		m.WorldPivot = frame
		return m, roles
	end

	local function slide(p: BasePart, to: CFrame, t: number)
		local tw = TweenService:Create(p, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = to })
		tw:Play()
	end

	-- The sticker, on their chest.
	local function sticker(plr: Player, text: string): Part?
		local char = plr.Character
		local torso = char and (char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")) :: BasePart?
		if not torso then return nil end
		-- W4 (2026-10-03 playtest): on the measured chest, not the Size box —
		-- on the owner's avatar the box front is 0.15 proud of the torso, so
		-- the sticker floated. A ray from in front finds the surface.
		local sx, sy = -torso.Size.X * 0.22, torso.Size.Y * 0.18
		local sz = -torso.Size.Z / 2 - 0.03
		do
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Include
			params.FilterDescendantsInstances = { torso }
			local was = torso.CanQuery
			torso.CanQuery = true
			local hit = workspace:Raycast(torso.CFrame * Vector3.new(sx, sy, -torso.Size.Z - 2),
				torso.CFrame.LookVector * -(torso.Size.Z * 2 + 4), params)
			torso.CanQuery = was
			if hit then sz = torso.CFrame:PointToObjectSpace(hit.Position).Z - 0.025 end
		end
		local offset = CFrame.new(sx, sy, sz) * CFrame.Angles(0, math.pi / 2, 0)
		local p = part({ Name = "HR_Sticker", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.04, 0.62, 0.62),
			Color = GOLD, Material = Enum.Material.SmoothPlastic })
		-- Batch 13: the Blender rosette (scalloped, a bronze ring) welded over
		-- the disc, which keeps the words
		if PropMesh and PropMesh.attach("HRS_Sticker", p, { at = CFrame.Angles(0, -math.pi / 2, 0) }) then
			p.Transparency = 1
		end
		p.Anchored = false
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Massless = true
		p.CFrame = torso.CFrame * offset
		local w = Instance.new("Weld")
		w.Part0 = torso
		w.Part1 = p
		w.C0 = offset
		w.Parent = p
		local g = Instance.new("SurfaceGui")
		g.Face = Enum.NormalId.Right
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 160
		g.LightInfluence = 0
		g.Parent = p
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(0.8, 0.8)
		t.Position = UDim2.fromScale(0.1, 0.1)
		t.TextWrapped = true
		t.TextScaled = false
		t.Font = Enum.Font.GothamBlack
		t.TextSize = 22
		t.TextColor3 = NAVY
		t.Text = text
		t.Parent = g
		p.Parent = char
		return p
	end

	-- The room's frame: a clear patch near NEAR, its door (-Z) facing the floor.
	function SetPieces:_hrFrame(S: number): CFrame?
		local Hm = sec("HR_MEETING")
		local near = typeof(Hm.NEAR) == "Vector3" and Hm.NEAR or Vector3.new(-15, 0, 24)
		local cf = self:_patch(Vector3.new(S + 1, 0, S + 3), near)
		if not cf then return nil end
		local pos = cf.Position
		local want = flat(FLOOR_CENTRE - pos)
		local best, bestDot = 0, -2
		for _, yaw in ipairs({ 0, math.pi / 2, math.pi, -math.pi / 2 }) do
			local look = (CFrame.Angles(0, yaw, 0)).LookVector
			local d = look:Dot(want.Unit)
			if d > bestDot then best, bestDot = yaw, d end
		end
		return CFrame.new(pos.X, 0, pos.Z) * CFrame.Angles(0, best, 0)
	end

	function SetPieces:hrMeeting(target: Player?, opts: any?): Player?
		local Hm = sec("HR_MEETING")
		opts = opts or {}
		local cur = self.hrRec
		if cur and not cur.done and cur.token == self.dressToken then return nil end
		local plr = self:_drillPick(target)
		if not plr then return nil end
		local S = num(Hm.ROOM, 10)
		local DOOR = 3.2
		local frame = self:_hrFrame(S)
		if not frame then
			warn("[OfficeDrills] HR MEETING: no room on the floor")
			return nil
		end
		local token = self.dressToken
		local secs = opts.seconds or num(Hm.SECONDS, 20)
		local rec = { victim = plr.Name, token = token, frame = frame, room = nil, rep = nil, inRoom = false,
			doorShut = false, gestures = 0, armMoves = 0, sticker = nil, done = false, released = false, secs = secs }
		self.hrRec = rec
		local room, roles = buildRoom(frame, S, DOOR)
		room.Parent = self:_stageFolder()
		self:_track(room)
		rec.room = room
		rec.roles = roles
		task.spawn(function()
			local alive = function() return self.dressToken == token and self.hrRec == rec end
			local m = self:_visitor(self:_drillTemplate("HR_Rep"), alive, num(Hm.WALK_SPEED, 9))
			if not m then rec.done = true return end
			rec.rep = m
			local aliveM = function() return alive() and m.Parent ~= nil end
			-- to them. (2026-10-21): was one path to where she stood when the
			-- rep came out of the lift; Chase follows her live position.
			rec.chase = {}
			Chase.run(self, m, {
				target = function()
					local r = rootOf(plr)
					return if r then r.Position else nil
				end,
				alive = aliveM,
				reach = 2.6,
				radii = { 2.6, 3.4, 4.4 },
				move = function(path, legAlive) return self:_walkPath(m, path, legAlive) end,
				deadline = 25,
				stats = rec.chase,
			})
			if not aliveM() then return end
			local root = rootOf(plr)
			if not root or not self:_drillFree(plr) then
				self:_visitorLeave(m, aliveM)
				if alive() then
					if room.Parent then room:Destroy() end
					self:_untrack(room)
				end
				rec.done = true
				return
			end
			self:_face(m, root.Position, 0.3)
			task.wait(0.8)
			-- they follow her in
			local h = self:_hold(plr, "hr", secs + 60)
			if not h then rec.done = true return end
			rec.hold = h
			leash(h, m, 2.4)
			local outside = (frame * CFrame.new(0, 0, -S / 2 - 2.2)).Position
			local inside = (frame * CFrame.new(0, 0, -1.4)).Position
			local repSpot = (frame * CFrame.new(0, 0, 2.6)).Position
			local nav = self:_nav(1.6)
			local here = m:GetPivot().Position
			local path = self:_plan(nav, here, outside) or { here, outside }
			if not self:_walkPath(m, path, aliveM) then return end
			-- through the door and round the table
			self:_walkTo(m, (frame * CFrame.new(0, 0, -S / 2 + 0.9)).Position, aliveM, 4, 0.8)
			self:_walkTo(m, (frame * CFrame.new(S / 2 - 1.4, 0, -1.0)).Position, aliveM, 4, 0.8)
			self:_walkTo(m, (frame * CFrame.new(S / 2 - 1.4, 0, 2.6)).Position, aliveM, 4, 0.8)
			self:_walkTo(m, repSpot, aliveM, 4, 0.7)
			if not aliveM() then return end
			-- they stand across the table from her
			local stand = CFrame.lookAt(Vector3.new(inside.X, h.standY, inside.Z), Vector3.new(repSpot.X, h.standY, repSpot.Z))
			local from = h.root.CFrame
			local t0 = os.clock()
			h.walking(true)
			h.target = function()
				local a = math.clamp((os.clock() - t0) / 0.9, 0, 1)
				if a >= 1 then h.walking(false) end
				return from:Lerp(stand, a)
			end
			self:_face(m, inside, 0.3)
			task.wait(0.9)
			h.walking(false)
			h.target = function() return stand end
			rec.inRoom = true
			slide(roles.door, roles.doorShut, 0.8)
			task.wait(0.8)
			rec.doorShut = true
			-- the meeting: she talks with her whole body, nobody hears a word
			local mr = m:FindFirstChild("HumanoidRootPart") :: BasePart?
			if mr then mr.Anchored = true end
			local js = arms(m)
			local base = m:GetPivot()
			local stuckOn = false
			local g0 = os.clock()
			local lastBig = 0
			while aliveM() and os.clock() - g0 < secs do
				local t = os.clock() - g0
				local fwd = 0.7 + 0.55 * math.sin(t * 3.3)
				local out = 0.45 + 0.4 * math.sin(t * 2.1 + 1.3)
				poseArms(js, fwd, out, 1)
				poseArms(js, 0.5 + 0.5 * math.sin(t * 2.7 + 2.2), 0.35 + 0.35 * math.sin(t * 1.7), -1)
				rec.armMoves += 1
				m:PivotTo(base * CFrame.Angles(0, math.sin(t * 1.1) * 0.22, 0))
				if math.floor(t / 1.6) ~= lastBig then
					lastBig = math.floor(t / 1.6)
					rec.gestures += 1
				end
				-- the sticker, near the end
				if not stuckOn and t >= secs - math.min(4, secs * 0.3) then
					stuckOn = true
					rec.stickerSound = sfx("HR_STICKER", m, { owner = plr }) ~= nil  -- private: the glass room
					rec.sticker = sticker(plr, tostring(Hm.STICKER or "I WAS HEARD"))
					if rec.sticker then self:_track(rec.sticker) end
				end
				task.wait(0.08)
			end
			restArms(js)
			if not aliveM() then return end
			if not stuckOn then
				rec.stickerSound = sfx("HR_STICKER", m, { owner = plr }) ~= nil  -- private: the glass room
				rec.sticker = sticker(plr, tostring(Hm.STICKER or "I WAS HEARD"))
				if rec.sticker then self:_track(rec.sticker) end
			end
			m:PivotTo(base)
			if mr then mr.Anchored = false end
			slide(roles.door, roles.doorOpen, 0.8)
			task.wait(0.8)
			rec.doorShut = false
			-- out they go, on their own
			self:_release(h, CFrame.lookAt(Vector3.new(outside.X, 0, outside.Z),
				Vector3.new(outside.X, 0, outside.Z) + flat(outside - frame.Position).Unit))
			rec.released = true
			toastAll(self, tostring(Hm.TOAST or "IT WENT WELL."))
			task.wait(1.2)
			if not aliveM() then return end
			self:_walkTo(m, (frame * CFrame.new(0, 0, -S / 2 + 0.9)).Position, aliveM, 4, 0.8)
			self:_walkTo(m, (frame * CFrame.new(0, 0, -S / 2 - 1.6)).Position, aliveM, 4, 0.8)
			self:_visitorLeave(m, aliveM)
			if not alive() then return end
			if room.Parent then room:Destroy() end
			self:_untrack(room)
			rec.done = true
		end)
		return plr
	end

	-- ═══════════════════════════════════════════════════════════════════
	-- THE ELEVATOR
	-- ═══════════════════════════════════════════════════════════════════
	local STEEL = Color3.fromRGB(150, 156, 164)
	local STEEL_DARK = Color3.fromRGB(96, 100, 108)

	-- The car: W wide, D deep, Hc tall, doors on -Z. Floor at frame's Y.
	local function buildCar(frame: CFrame): (Model, any)
		local m = Instance.new("Model")
		m.Name = "ELV_Car"
		local W, D, Hc = 6, 5, 8.2
		local ui = {}
		local function slab(name, size, at, colour, mat)
			local p = part({ Name = name, Size = size, CFrame = frame * at, Color = colour or STEEL,
				Material = mat or Enum.Material.DiamondPlate })
			p.CanCollide = true
			p.Parent = m
			return p
		end
		slab("ELV_CarFloor", Vector3.new(W + 0.6, 0.4, D + 0.6), CFrame.new(0, -0.2, 0), STEEL_DARK, Enum.Material.DiamondPlate)
		slab("ELV_CarCeiling", Vector3.new(W + 0.6, 0.3, D + 0.6), CFrame.new(0, Hc + 0.15, 0), STEEL, Enum.Material.Metal)
		slab("ELV_CarBack", Vector3.new(W + 0.6, Hc, 0.3), CFrame.new(0, Hc / 2, D / 2 + 0.15), STEEL, Enum.Material.Metal)
		slab("ELV_CarLeft", Vector3.new(0.3, Hc, D), CFrame.new(-W / 2 - 0.15, Hc / 2, 0), STEEL, Enum.Material.Metal)
		slab("ELV_CarRight", Vector3.new(0.3, Hc, D), CFrame.new(W / 2 + 0.15, Hc / 2, 0), STEEL, Enum.Material.Metal)
		-- the doors, shut, with the seam
		slab("ELV_CarDoorL", Vector3.new(W / 2, Hc, 0.3), CFrame.new(-W / 4, Hc / 2, -D / 2 - 0.15), STEEL, Enum.Material.Metal)
		slab("ELV_CarDoorR", Vector3.new(W / 2, Hc, 0.3), CFrame.new(W / 4, Hc / 2, -D / 2 - 0.15), STEEL, Enum.Material.Metal)
		slab("ELV_CarSeam", Vector3.new(0.06, Hc, 0.32), CFrame.new(0, Hc / 2, -D / 2 - 0.15), STEEL_DARK, Enum.Material.Metal)
		-- the handrail on the back wall
		slab("ELV_CarRail", Vector3.new(W - 0.4, 0.14, 0.14), CFrame.new(0, 3.1, D / 2 - 0.25), GOLD, Enum.Material.Metal)
		-- the light
		local lamp = slab("ELV_CarLamp", Vector3.new(W - 1.6, 0.06, D - 1.6), CFrame.new(0, Hc - 0.03, 0), WHITE, Enum.Material.Neon)
		lamp.CanCollide = false
		local light = Instance.new("PointLight")
		light.Range = 14
		light.Brightness = 1.6
		light.Color = Color3.fromRGB(255, 246, 228)
		light.Parent = lamp
		-- the floor indicator over the doors, facing in
		local panel = slab("ELV_CarIndicator", Vector3.new(1.4, 0.6, 0.06), CFrame.new(0, Hc - 0.9, -D / 2 + 0.03), NAVY, Enum.Material.SmoothPlastic)
		panel.CanCollide = false
		local g = Instance.new("SurfaceGui")
		g.Face = Enum.NormalId.Back
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 60
		g.LightInfluence = 0
		g.Parent = panel
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 1)
		t.TextWrapped = true
		t.TextScaled = false
		t.Font = Enum.Font.Code
		t.TextSize = 28
		t.TextColor3 = GOLD
		t.Text = "3"
		t.Parent = g
		ui.floor = t
		-- Batch 14: the Blender car interior (panelled steel, gold trim, floor
		-- inlay, light well, doors + seam, handrail, button panel; LFT_Floor
		-- on the Parts floor). The slabs keep their collisions, invisible; the
		-- lamp and the indicator stay.
		if PropMesh then
			local okM, mesh = pcall(PropMesh.clone, "LFT_Car", "LFT_Floor", Vector3.new(0, -0.2, 0))
			if okM and mesh then
				mesh.Name = "ELV_CarMesh"
				mesh:PivotTo(frame)
				mesh.Parent = m
				for _, p in ipairs(m:GetChildren()) do
					if p:IsA("BasePart") and p ~= lamp and p ~= panel then p.Transparency = 1 end
				end
				PropMesh.material(mesh, Enum.Material.Metal, { "Floor", "Glow" })
			end
		end
		m.WorldPivot = frame
		return m, ui
	end
	SetPieces.buildLiftCar = buildCar

	-- inside the car: where the rider and the boss stand (floor CFrames)
	local RIDER = CFrame.new(1.25, 0, 0.9)
	local BOSS = CFrame.new(-1.25, 0, 0.9)
	-- the client's camera, in car space (sent to it; the hold is the client's)
	local CAM_FROM = Vector3.new(0.4, 6.3, -2.0)
	local CAM_AT = Vector3.new(0, 3.6, 0.9)

	-- OCT6 F2: where the boss appears — a clear floor spot 2.2..4 studs from
	-- the player, the lift side first, from which the planner can reach the
	-- lift. Returns (spot, path to the lift or nil). Never in a desk: a spot
	-- is only used if _spotClear says so; the last resort is the lift doors.
	function SetPieces:_bossSpot(nav: any, target: Vector3, liftAt: Vector3): (Vector3, { Vector3 }?)
		local tries = 0
		for _, r in ipairs({ 2.2, 3, 4 }) do
			local n = math.max(8, math.floor(2 * math.pi * r / 1.2))
			local ring = {}
			for i = 0, n - 1 do
				local a = i * 2 * math.pi / n
				local c = Vector3.new(target.X + math.cos(a) * r, 0, target.Z + math.sin(a) * r)
				table.insert(ring, { c = c, d = (c - flat(liftAt)).Magnitude })
			end
			table.sort(ring, function(x, y) return x.d < y.d end)
			for _, e in ipairs(ring) do
				if self:_spotClear(e.c, nav.width, nav.params, nav.rparams) then
					tries += 1
					local path = self:_plan(nav, e.c, liftAt)
					if path then return e.c, path end
					if tries >= 8 then break end
				end
			end
		end
		return flat(self.liftOut), nil
	end

	function SetPieces:elevator(target: Player?, opts: any?): Player?
		local E = sec("ELEVATOR")
		opts = opts or {}
		local cur = self.elvRec
		if cur and not cur.done and cur.token == self.dressToken then return nil end
		local plr = self:_drillPick(target)
		if not plr then return nil end
		local token = self.dressToken
		local secs = opts.seconds or num(E.SECONDS, 10)
		local carAt = typeof(E.CAR_AT) == "Vector3" and E.CAR_AT or Vector3.new(-220, 0, 0)
		local carCF = CFrame.new(carAt)
		local rec = { victim = plr.Name, token = token, phase = "summon", boss = nil, car = nil, carCF = carCF,
			done = false, rideAt = nil, rideEnd = nil, returnedAt = nil, floors = {}, secs = secs }
		self.elvRec = rec
		self.elvPackets = self.elvPackets or {}
		local function tell(p: any)
			self.remote:FireClient(plr, p)
			table.insert(self.elvPackets, { at = os.clock(), to = plr.Name, p = p })
			if #self.elvPackets > 20 then table.remove(self.elvPackets, 1) end
		end
		task.spawn(function()
			local alive = function() return self.dressToken == token and self.elvRec == rec end
			--[[
				OCT6 F2 (the owner: "the boss takes far too long to reach the
				player and to walk them to the lift"). It was: out of the lift
				(1.1 s), a walk across the floor at 8 studs/s, 1.4 s of standing,
				a walk back at 8, 0.3 + 0.6 s at the doors — 10-20 s. Now he
				APPEARS beside you on the lift side (no walk in), stands
				APPEAR_PAUSE, walks you at WALK_SPEED..MAX_WALK_SPEED to fit
				WALK_BUDGET (StagingRules.elevatorPace; a longer walk is cut by
				the fade), then DOOR_BEAT: the doors / the fade. The ride is as
				it was. rec.appearedAt / rec.doorsAt / rec.blackAt for the test.
			]]
			local root0 = rootOf(plr)
			if not root0 then rec.done = true return end
			local liftAt = self.liftOut + Vector3.new(-1.1, 0, 0)
			local nav = self:_nav(1.6, self:_roamWith(root0.Position))
			local spot, path = self:_bossSpot(nav, flat(root0.Position), liftAt)
			local m = self:_spawn(self:_drillTemplate("NPC_Boss"), spot, flat(root0.Position))
			if not m then rec.done = true return end
			for _, d in ipairs(m:GetDescendants()) do
				if d:IsA("BasePart") then d.CanCollide = false end
			end
			rec.boss = m
			rec.appearedAt = os.clock()
			rec.bossSpot = spot
			local aliveM = function() return alive() and m.Parent ~= nil end
			local root = rootOf(plr)
			if not root or not self:_drillFree(plr) then
				if m.Parent then self:_despawn(m) end
				rec.done = true
				return
			end
			-- he stands next to them. Says nothing. Turns for the lift.
			self:_face(m, root.Position, 0.2)
			task.wait(math.max(num(E.APPEAR_PAUSE, 0.5) - 0.2, 0))
			if not aliveM() then return end
			local h = self:_hold(plr, "elevator", secs + 60)
			if not h then
				if m.Parent then self:_despawn(m) end
				rec.done = true
				return
			end
			rec.hold = h
			rec.phase = "walk"
			local here = m:GetPivot().Position
			path = path or self:_plan(nav, here, liftAt) or { here, liftAt }
			path[1] = flat(here)
			local len = 0
			for i = 2, #path do len += (path[i] - path[i - 1]).Magnitude end
			local speed, walkSecs, cut = StagingRules.elevatorPace(len, E)
			rec.walkLen, rec.walkSpeed, rec.walkCut = len, speed, cut
			local bh = m:FindFirstChildOfClass("Humanoid")
			if bh then bh.WalkSpeed = speed end
			h.animSpeed = math.clamp(speed / 16, 0.6, 1.5)
			leash(h, m, 2.2)
			local deadline = os.clock() + walkSecs
			self:_walkPath(m, path, function() return aliveM() and os.clock() < deadline end)
			if not aliveM() then return end
			rec.walkedFor = os.clock() - rec.appearedAt
			-- the doors; they go in together, at the door line (a cut walk: the
			-- fade covers the rest of the way)
			self:_liftPulse(2.2)
			tell({ kind = "elevator", phase = "fadeIn" })
			rec.doorsAt = os.clock()
			local function atDoors()
				h.target = function()
					return CFrame.lookAt(Vector3.new(self.liftOut.X + 1.1, h.standY, self.liftOut.Z),
						Vector3.new(self.liftOut.X + 1.1, h.standY, self.liftIn.Z))
				end
			end
			if bh then bh:MoveTo(m:GetPivot().Position) end
			if not cut then
				atDoors()
				h.walking(false)
				self:_face(m, self.liftIn, 0.15)
			end
			local beat = num(E.DOOR_BEAT, 0.45)
			local left = beat - (os.clock() - rec.doorsAt)
			if left > 0 then task.wait(left) end
			rec.blackAt = os.clock()
			if not aliveM() then return end
			if cut then
				-- a cut walk: only now, under the black, both of them are at the doors
				h.walking(false)
				atDoors()
				local y = m:GetPivot().Position.Y
				m:PivotTo(CFrame.lookAt(Vector3.new(liftAt.X, y, liftAt.Z), Vector3.new(liftAt.X, y, self.liftIn.Z)))
			end
			-- into the car (built now, far off the map)
			local car, ui = buildCar(carCF)
			car.Parent = self:_stageFolder()
			self:_track(car)
			rec.car = car
			local mr = m:FindFirstChild("HumanoidRootPart") :: BasePart?
			local hum = m:FindFirstChildOfClass("Humanoid")
			if hum then hum:MoveTo(m:GetPivot().Position) end
			if mr then mr.Anchored = true end
			local bossY = m:GetPivot().Position.Y
			local bossCF = carCF * BOSS
			m:PivotTo(CFrame.lookAt(Vector3.new(bossCF.X, bossY, bossCF.Z), Vector3.new(bossCF.X, bossY, bossCF.Z - 1)))
			local rider = carCF * RIDER
			local standCF = CFrame.lookAt(Vector3.new(rider.X, rider.Y + h.standY, rider.Z),
				Vector3.new(rider.X, rider.Y + h.standY, rider.Z - 1))
			h.target = function() return standCF end
			rec.phase = "ride"
			rec.rideAt = os.clock()
			tell({ kind = "elevator", phase = "ride", car = carCF,
				camFrom = carCF * CAM_FROM, camAt = carCF * CAM_AT, seconds = secs })
			-- the lift music (Config.SOUND_USE.ELEVATOR_RIDE; silent while unset)
			rec.music = sfx("ELEVATOR_RIDE", car:FindFirstChildWhichIsA("BasePart", true), { duration = secs })
			-- nothing. The floors go up.
			local floor = 3
			local nextFloor = os.clock() + 2.4
			local turned = false
			while aliveM() and os.clock() - rec.rideAt < secs do
				if os.clock() >= nextFloor then
					nextFloor += 2.4
					floor += 1
					ui.floor.Text = tostring(floor)
					table.insert(rec.floors, floor)
				end
				-- near the end he turns his head to them. That is the talk.
				if not turned and os.clock() - rec.rideAt >= secs - 1.6 then
					turned = true
					local here2 = m:GetPivot()
					m:PivotTo(here2 * CFrame.Angles(0, -math.rad(28), 0))
				end
				task.wait(0.1)
			end
			unsfx(rec.music, 0.8)
			if not aliveM() then return end
			rec.rideEnd = os.clock()
			self:_toastTo(plr, tostring(E.LINE or "Good talk."))
			rec.said = true
			task.wait(1.6)
			if not alive() then return end
			tell({ kind = "elevator", phase = "out" })
			task.wait(0.45)
			if not alive() then return end
			-- back out of the lift doors, alone
			self:_liftPulse(2.2)
			local out = CFrame.lookAt(self.liftOut, Vector3.new(FLOOR_CENTRE.X, 0, FLOOR_CENTRE.Z))
			self:_release(h, out)
			rec.returnedAt = os.clock()
			rec.phase = "back"
			tell({ kind = "elevator", phase = "end" })
			if m.Parent then self:_despawn(m) end
			task.wait(0.5)
			if car.Parent then car:Destroy() end
			self:_untrack(car)
			rec.done = true
		end)
		return plr
	end

	-- ═══════════════════════════════════════════════════════════════════
	-- the bell, respawns, leaving
	-- ═══════════════════════════════════════════════════════════════════
	local baseClear = SetPieces._clearStage
	function SetPieces:_clearStage()
		-- put everybody down BEFORE the rigs they hang off are destroyed
		pcall(self._releaseAll, self, true)
		baseClear(self)
		for _, r in ipairs({ self.drillRec, self.hrRec, self.elvRec }) do
			if r then r.ended = true r.done = true end
		end
		if self.drillRec then unsfx(self.drillRec.alarm, 0.2) end
		if self.elvRec then unsfx(self.elvRec.music, 0.2) end
	end

	Players.PlayerRemoving:Connect(function(plr)
		for _, sp in ipairs(SetPieces._drillInstances or {}) do
			local h = sp.drillHolds and sp.drillHolds[plr]
			if h then sp:_release(h, nil) end
		end
	end)

	-- a respawn: the old body's hold is dead; let it go
	local function watchChar(plr: Player)
		plr.CharacterAdded:Connect(function()
			for _, sp in ipairs(SetPieces._drillInstances or {}) do
				local h = sp.drillHolds and sp.drillHolds[plr]
				if h then
					h.released = true
					if h.conn then h.conn:Disconnect() end
					sp.drillHolds[plr] = nil
				end
			end
		end)
	end
	Players.PlayerAdded:Connect(watchChar)
	for _, p in ipairs(Players:GetPlayers()) do watchChar(p) end

	-- ═══════════════════════════════════════════════════════════════════
	-- the schedule (no Fortune row: its telegraph is a banner)
	-- ═══════════════════════════════════════════════════════════════════
	local RUN = {
		FIRE_DRILL = function(sp) return sp:fireDrill() end,
		HR_MEETING = function(sp) return sp:hrMeeting() ~= nil end,
		ELEVATOR = function(sp) return sp:elevator() ~= nil end,
	}
	SetPieces.DRILL_RUN = RUN

	function SetPieces:_drillSchedule(payload: any): { any }
		local Sch = sec("SCHEDULE")
		local dayLen = tonumber((Config.PHASE_DURATION or {}).TRADING) or 300
		local left = tonumber(typeof(payload) == "table" and payload.timeLeft) or dayLen
		self.drillSchedule = {}
		-- a test's frozen day is 36000 s: nothing random may walk into it
		if left > dayLen * 2 then return self.drillSchedule end
		local ids = { "FIRE_DRILL", "HR_MEETING", "ELEVATOR" }
		for i = #ids, 2, -1 do
			local j = self.rng:NextInteger(1, i)
			ids[i], ids[j] = ids[j], ids[i]
		end
		local chance = Sch.CHANCE or {}
		local lo = num(Sch.EARLIEST, 30)
		local hi = left - num(Sch.LATEST_LEFT, 50)
		if hi <= lo then return self.drillSchedule end
		local token = self.dressToken
		for _, id in ipairs(ids) do
			if #self.drillSchedule >= math.floor(num(Sch.MAX_PER_DAY, 1)) then break end
			if self.rng:NextNumber() < num(chance[id], 0) then
				local at = self.rng:NextNumber(lo, hi)
				local clash = false
				for _, s in ipairs(self.drillSchedule) do
					if math.abs(s.at - at) < num(Sch.MIN_GAP, 45) then clash = true end
				end
				if not clash then
					local entry = { id = id, at = at, fired = false }
					table.insert(self.drillSchedule, entry)
					task.delay(at, function()
						if self.dressToken ~= token or not self.trading then return end
						local function quiet(): boolean
							if not self.drillQuiet then return false end
							local qok, q = pcall(self.drillQuiet)
							return qok and q == true
						end
						if quiet() then return end
						local function run()
							local ok, res = pcall(RUN[id], self)
							entry.fired = ok and res == true
							if not ok then warn("[OfficeDrills] " .. id .. ": " .. tostring(res)) end
						end
						--[[
							OCT4 P2: ask the EventDirector (Services/EventDirector)
							and wait the turn if refused, for at most its
							MAX_DEFER (entry.deferred / entry.dropped say so).
							No director module: on time, as before.
						]]
						local okD, d = pcall(function()
							local m = script.Parent:FindFirstChild("EventDirector")
							return if m then (require(m) :: any).get() else nil
						end)
						if not okD or not d then run() return end
						if not d:defer(id, nil, { onDrop = function(why) entry.dropped = why end }, function()
							return self.dressToken == token and self.trading and not quiet()
						end, run) then
							entry.deferred = true
						end
					end)
				end
			end
		end
		return self.drillSchedule
	end

	local baseOnPhase = SetPieces.onPhase
	function SetPieces:onPhase(phase: string, payload: any)
		local was = self.trading
		baseOnPhase(self, phase, payload)
		if self.trading and not was then
			local ok, err = pcall(self._drillSchedule, self, payload)
			if not ok then warn("[OfficeDrills] schedule: " .. tostring(err)) end
		end
		-- the instance list for the player hooks above
		SetPieces._drillInstances = SetPieces._drillInstances or {}
		if not table.find(SetPieces._drillInstances, self) then table.insert(SetPieces._drillInstances, self) end
	end

	-- Optional: Trade, so the carry can record that nothing sent them away.
	function SetPieces:setDrillTrade(trade: any)
		self.drillTrade = trade
	end

	-- Optional: true while the day must stay quiet (the test runner).
	function SetPieces:setDrillQuietProvider(fn: () -> boolean)
		self.drillQuiet = fn
	end

	-- the instance registers itself on construction too, and builds the rigs
	local baseNew = SetPieces.new
	SetPieces.new = function(...)
		local self = baseNew(...)
		self.drillHolds = {}
		SetPieces._drillInstances = SetPieces._drillInstances or {}
		table.insert(SetPieces._drillInstances, self)
		task.spawn(function()
			local ok, err = pcall(self._buildDrillRigs, self)
			if not ok then warn("[OfficeDrills] rigs: " .. tostring(err)) end
		end)
		return self
	end
end
