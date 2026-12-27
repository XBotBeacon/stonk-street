--!nonstrict
--[[
	Spectacle — OCT3 LANE D2. Three events that happen IN the room, with no
	banner (THE BURN, the fourth, is a stunt: Services/StuntsSpectacle).

	THE MONEY PILE  (Breaking Bad's storage-unit pile)
	  Some trading days (MONEY_PILE.DAY_CHANCE, at a random point in
	  MONEY_PILE.WINDOW of the day) the lift doors open and a forklift drives
	  out carrying a shrink-wrapped pallet of cash, crosses the floor to the
	  break room (the vending-machine corner, x -50..-35, z -6..9: measured
	  empty 2026-10-03 — the office has no room called a break room, and that
	  corner is where the vending machine is), and tips it out into a heap.
	  The driver climbs off, sits on top of it and looks at it.
	  The size is the firm's REAL money: one wrapped brick per PER_BRICK of
	  (Bank balance + margin out in open positions), and if the firm is below
	  where it opened the day, that shrinks by (firm/open)^BAD_DAY_POWER. A bad
	  day is one sad brick with a man sitting on it. Gone at the bell.

	THE ASSEMBLE SHOT
	  When every player on the floor is in profit on the day (realised closes
	  + open P&L, each at least ASSEMBLE.MIN_PROFIT) for ASSEMBLE.HOLD seconds,
	  once a day: everybody — their REAL characters, out of their chairs
	  (P3, 2026-10-04: the clones left her standing at her desk while a
	  copy of her was in the shot) — stands back to back in a ring round
	  the bull, ties on, ties blowing,
	  every client's camera does a low hero orbit of them (client,
	  Spectacle.client), and the moment it lands every ticker dips
	  ASSEMBLE.DIP. Nobody says anything.

	THE GROUP PHOTO
	  At the bell everybody on the floor is walked (teleported) into two rows
	  in the lift lobby, facing an intern behind a camera on a tripod, frozen
	  (anchored) for the count, every camera cuts to the lens, flash. The
	  PHOTO is posed at the worst moment of each person's day: their worst
	  close today is under them in the caption, and at the flash their REAL
	  body strikes the pose of it (hands on head for a loss, face in hand
	  for a liquidation, arms up if nothing went wrong, arms folded if they
	  never traded). Everybody is put back exactly where they were (in their
	  chair if they were in one), every joint as it was.
	  The next morning (PREP) the photo is on the gallery wall — the lobby
	  face of the bank room's east wall (x = -25, z 14..48, measured empty) —
	  in a gold frame: a ViewportFrame of the picture (a still snapshot of
	  the posed bodies taken at the flash, built straight into storage —
	  never in the world) in a
	  SurfaceGui, names in gold, the worst trade in white. One more each day,
	  two rows of seven. They come down when the run ends (LOBBY, or a new
	  run's first PREP). Nothing is saved.

	WIRED BY MAIN AS:
	    local spectacle = Spectacle.new({ bank = bank, trade = trade, round = round, market = market,
	        doors = function(open) return arrest:borrowDoors(open) end,
	        doorsBusy = function() return <a scene has the lift> end })
	    round:addPhaseListener(function(phase, payload) spectacle:onPhase(phase, payload) end)
	    spectacle:start()
	    svc.spectacle = spectacle

	Probes (strings, never tables): pileReport, assembleReport, photoReport,
	galleryReport; Studio-only staging: devPile, devAssemble, devPhoto, devHang.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Names = require(Shared:WaitForChild("Names"))
local Format = require(Shared:WaitForChild("Format"))
-- integration pass: server poses held visible on every machine (shared/PoseTag)
local PoseTag: any = (function()
	local m = game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("PoseTag", 5)
	local ok, mod = pcall(function() return require(m :: ModuleScript) end)
	return if ok and mod then mod else { mark = function() end }
end)()
local ActorCollision = require(Shared:WaitForChild("ActorCollision"))
local ShotFraming = require(Shared:WaitForChild("ShotFraming"))
-- OCT6 F2: the money pile's load layout (pure; tools/f2_staging_check.luau)
local StagingRules = require(Shared:WaitForChild("StagingRules"))
-- Batch 12 (2026-10-04): Blender meshes over the Parts props (shared/PropMesh);
-- the Parts version stays as the fallback
local PropMesh: any = (function()
	local ok, mod = pcall(function()
		return require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("PropMesh", 5) :: ModuleScript)
	end)
	return if ok then mod else nil
end)()
-- 2026-10-04: the owner's sounds (shared/SoundBank, Config.SOUND_USE)
local SoundBank: any = (function()
	local ok, mod = pcall(function() return require(Shared:WaitForChild("SoundBank", 5) :: ModuleScript) end)
	return if ok and mod then mod else nil
end)()
local function sfx(key: string, where: any?, opts: any?): Sound?
	if not SoundBank then return nil end
	local ok, s = pcall(SoundBank.playUse, key, where, opts)
	return if ok then s else nil
end

local SP = (Config :: any).SPECTACLE or {}
local function cfg(group: string): any
	return SP[group] or {}
end

-- OCT4 P2: the EventDirector (Services/EventDirector), or nil (then every
-- start is allowed, as before). devPile / devAssemble never ask it.
local function director(): any?
	local ok, d = pcall(function()
		local m = script.Parent:FindFirstChild("EventDirector")
		return if m then (require(m) :: any).get() else nil
	end)
	return if ok then d else nil
end

local FOLDER = "BrokeStreet_Spectacle"
local GALLERY = "BrokeStreet_Gallery"
local STORE = "BS_GroupPhotoStore"
local REMOTE = "SpectacleEvent"

local NAVY = Color3.fromRGB(16, 28, 50)
local GOLD = Color3.fromRGB(245, 179, 1)
local WHITE = Color3.fromRGB(245, 245, 242)
local GREY = Color3.fromRGB(150, 160, 178)
local FORK_YELLOW = Color3.fromRGB(236, 178, 22)
local DARK = Color3.fromRGB(34, 34, 38)
local PALLET = Color3.fromRGB(150, 112, 70)

-- the office, measured 2026-10-03 (Workspace.BrokeStreet_Map)
local ROOM_MIN = Vector3.new(-55, -2, -48)
local ROOM_MAX = Vector3.new(55, 14, 48)
local LIFT_OUT = Vector3.new(0.69, 0, 45.27)  -- the fallback; measured from ELV_Elevator when present
local BULL = Vector3.new(-2.6, 0, -6.75)       -- BUL_BullStatue's centre
local PHOTO_SPOT = Vector3.new(0, 0, 33)       -- the lift lobby, x -10..10 z 14..46 empty
local GALLERY_X = -25                          -- BankRoom_E_Low's lobby face
local STAGE = Vector3.new(420, 300, 420)       -- off-map, the gallery picture's frame (a snapshot, never in the world)

local ANIM_IDLE = "rbxassetid://507766666"

local Spectacle = {}
Spectacle.__index = Spectacle

local function num(v: any, d: number): number
	local n = tonumber(v)
	if n == nil then return d end
	return n
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function brick(parent: Instance, name: string, size: Vector3, colour: Color3, cf: CFrame, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = colour
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then p.Shape = shape end
	p.CFrame = cf
	p.Parent = parent
	return p
end

local function label(parent: Instance, name: string, text: string, size: number, colour: Color3, pos: UDim2, dim: UDim2, align: Enum.TextXAlignment?): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.TextWrapped = false
	t.TextScaled = false
	t.TextSize = size
	t.TextTruncate = Enum.TextTruncate.AtEnd
	t.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
	t.TextColor3 = colour
	t.TextXAlignment = align or Enum.TextXAlignment.Center
	t.Position = pos
	t.Size = dim
	t.Text = text
	t.Parent = parent
	return t
end

local function remote(): RemoteEvent
	local folder = ReplicatedStorage:FindFirstChild("Remotes")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Remotes"
		folder.Parent = ReplicatedStorage
	end
	local r = folder:FindFirstChild(REMOTE)
	if r and r:IsA("RemoteEvent") then return r end
	local made = Instance.new("RemoteEvent")
	made.Name = REMOTE
	made.Parent = folder
	return made
end

local function folderIn(parent: Instance, name: string): Folder
	local f = parent:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = parent
	end
	return f :: Folder
end

local function liveChar(plr: Player): (Model?, BasePart?, Humanoid?)
	local c = plr.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	local root = c and c:FindFirstChild("HumanoidRootPart")
	if not c or not hum or hum.Health <= 0 or not root or not root:IsA("BasePart") then return nil, nil, nil end
	return c, root :: BasePart, hum
end

-- On the office floor, standing on their own feet (not carried, jailed,
-- ragdolled, on a balcony or in the preview room).
local function onFloor(plr: Player): boolean
	local _, root, hum = liveChar(plr)
	if not root or not hum then return false end
	local p = root.Position
	if p.X < ROOM_MIN.X or p.X > ROOM_MAX.X or p.Z < ROOM_MIN.Z or p.Z > ROOM_MAX.Z or p.Y < ROOM_MIN.Y or p.Y > ROOM_MAX.Y then
		return false
	end
	if root.Anchored or hum.PlatformStand then return false end
	local st = hum:GetState()
	if st == Enum.HumanoidStateType.Physics or st == Enum.HumanoidStateType.Ragdoll or st == Enum.HumanoidStateType.Dead then
		return false
	end
	return true
end

local function feetOf(root: BasePart, hum: Humanoid): number
	if hum.RigType == Enum.HumanoidRigType.R15 then return hum.HipHeight + root.Size.Y / 2 end
	return 3
end

-- 2026-10-05: out of a seat the one safe way (Services/SeatSafe): never the
-- weld, never a Disabled occupied seat
local SeatSafe = require(script.Parent:WaitForChild("SeatSafe"))

--[[
	THE PHOTO's picture: a still copy of a posed body for the gallery's
	ViewportFrame. Built straight into storage (never parented to the
	world, so nobody ever sees a second copy of a player): scripts, sounds
	and tools out, every part anchored where it is, nothing collides or is
	queryable, the name never shows.
]]
local function snapshot(char: Model, name: string): Model?
	local was = char.Archivable
	char.Archivable = true
	local ok, c = pcall(function() return char:Clone() end)
	char.Archivable = was
	if not ok or not c then return nil end
	local m = c :: Model
	m.Name = name
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BaseScript") or d:IsA("ModuleScript") or d:IsA("Sound") or d:IsA("Tool")
			or d:IsA("ForceField") or d:IsA("BillboardGui") then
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
		local h: any = hum
		pcall(function() h.EvaluateStateMachine = false end)
	end
	local root = m:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then m.PrimaryPart = root end
	return m
end

--[[
	BORROWING A REAL BODY (P3, 2026-10-04). The assemble shot and the photo
	use the players' own characters, the way the arrest and the lift do:
	out of the chair, root anchored where the shot wants it, posed by
	turning joints, then handed back EXACTLY: every joint written back to
	the frame it had, the root's anchoring as it was, the body at the
	CFrame it was taken from, back in the same chair if it was in one, the
	name display as it was. A body something else already holds (anchored:
	an arrest, the jail, a lift ride, a stunt; limp: a ragdoll) is not
	taken — that player is simply not in the shot. No stand-ins.
]]
local function borrow(plr: Player): any?
	local char, root, hum = liveChar(plr)
	if not char or not root or not hum then return nil end
	if root.Anchored or char:GetAttribute("BSRagdoll") or hum.PlatformStand then return nil end
	local e: any = {
		plr = plr, name = plr.Name, char = char, root = root, hum = hum,
		saved = root.CFrame, wasAnchored = root.Anchored,
		display = hum.DisplayDistanceType, joints = {},
	}
	-- out of the chair first (SeatSafe: Sit = false until the seat is empty),
	-- THEN the seat Disabled so it takes nobody until giveBack
	local seated: any = hum.SeatPart
	local rec = SeatSafe.standUp(hum, { disable = true })
	if rec and seated and (seated:IsA("Seat") or seated:IsA("VehicleSeat")) then
		e.seat = rec.seat
		e.seatWas = rec.seatWas
	end
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	return e
end

local function holdAt(e: any, cf: CFrame)
	e.root.Anchored = true
	-- (2026-10-16): never take the chair along. A client that re-sits a beat
	-- after SeatSafe.standUp (it was still finishing the sit) leaves the body
	-- welded to its seat, and a chair is unanchored while occupied
	-- (ChairService), so PivotTo dragged it to the shot and it stayed there:
	-- in the 10-16 full run TraderStation_3's chair stood on the photo spot
	-- and the real-bodies test failed from then on. With the root anchored
	-- the seat weld can go; a stale SeatPart is SeatSafe's watch's to clear.
	for _, j in ipairs(e.root:GetJoints()) do
		if j:IsA("Weld") and j.Name == "SeatWeld" then
			j:Destroy()
			e.hum.Sit = false
		end
	end
	pcall(function() e.char:PivotTo(cf) end)
end

-- Turn a borrowed body's joint by `rot`, remembering the frame it had.
local function turnHeld(e: any, names: { string }, rot: CFrame)
	for _, d in ipairs(e.char:GetDescendants()) do
		if table.find(names, d.Name) then
			if d:IsA("Motor6D") then
				if not e.joints[d] then e.joints[d] = { kind = "c0", cf = d.C0 } end
				d.C0 = d.C0 * rot
			elseif d:IsA("AnimationConstraint") and d.Attachment0 then
				local a = d.Attachment0
				if not e.joints[a] then e.joints[a] = { kind = "att", cf = a.CFrame } end
				PoseTag.mark(a, e.joints[a].cf)
				a.CFrame = a.CFrame * rot
			end
		end
	end
end

-- Hand it back exactly. Safe to call twice; a respawned or departed
-- player is left alone (their new body was never ours).
local function giveBack(e: any)
	if e.returned then return end
	e.returned = true
	for inst, j in pairs(e.joints) do
		if inst.Parent then
			if j.kind == "c0" then
				inst.C0 = j.cf
			else
				inst.CFrame = j.cf
			end
		end
	end
	table.clear(e.joints)
	if e.seat then pcall(function() e.seat.Disabled = e.seatWas == true end) end
	local plr = e.plr
	if not plr or not plr.Parent or plr.Character ~= e.char or not e.root.Parent then return end
	e.hum.DisplayDistanceType = e.display
	pcall(function() e.char:PivotTo(e.saved) end)
	e.root.AssemblyLinearVelocity = Vector3.zero
	e.root.Anchored = e.wasAnchored == true
	if e.seat and e.seat.Parent and not e.seat.Occupant and not e.seatWas and e.hum.Health > 0 then
		pcall(function() e.seat:Sit(e.hum) end)
		-- OCT6 LEAD: one Sit() the instant the body is unanchored sometimes
		-- does not take (the "bell while RUNNING" test, intermittently: not
		-- back in the chair). Try again for ~1 s until they are seated.
		local seat, hum, char = e.seat, e.hum, e.char
		task.spawn(function()
			for _ = 1, 8 do
				task.wait(0.15)
				if hum.SeatPart == seat then return end
				if not seat.Parent or seat.Occupant or hum.Health <= 0 or plr.Character ~= char then return end
				pcall(function() seat:Sit(hum) end)
			end
		end)
	end
end

-- The worst moment, as a pose, on a borrowed body (turnHeld remembers
-- every joint it turns; giveBack writes them back). R15 names, then R6.
local POSES = {
	head = function(e: any)    -- a loss: hands on head
		turnHeld(e, { "RightShoulder", "Right Shoulder" }, CFrame.Angles(math.rad(160), 0, math.rad(-30)))
		turnHeld(e, { "LeftShoulder", "Left Shoulder" }, CFrame.Angles(math.rad(160), 0, math.rad(30)))
		turnHeld(e, { "RightElbow", "LeftElbow" }, CFrame.Angles(math.rad(75), 0, 0))
	end,
	face = function(e: any)    -- liquidated: face in hand, head down
		turnHeld(e, { "RightShoulder", "Right Shoulder" }, CFrame.Angles(math.rad(115), 0, math.rad(-35)))
		turnHeld(e, { "RightElbow" }, CFrame.Angles(math.rad(95), 0, 0))
		turnHeld(e, { "Neck" }, CFrame.Angles(math.rad(-22), 0, 0))
	end,
	up = function(e: any)      -- nothing went wrong (yet): arms up
		turnHeld(e, { "RightShoulder", "Right Shoulder" }, CFrame.Angles(math.rad(170), 0, math.rad(20)))
		turnHeld(e, { "LeftShoulder", "Left Shoulder" }, CFrame.Angles(math.rad(170), 0, math.rad(-20)))
	end,
	folded = function(e: any)  -- never traded: arms folded
		turnHeld(e, { "RightShoulder", "Right Shoulder" }, CFrame.Angles(math.rad(55), 0, math.rad(-55)))
		turnHeld(e, { "LeftShoulder", "Left Shoulder" }, CFrame.Angles(math.rad(55), 0, math.rad(55)))
		turnHeld(e, { "RightElbow", "LeftElbow" }, CFrame.Angles(math.rad(85), 0, 0))
	end,
}

-- ─────────────────────────────────────────────────────────────────────
function Spectacle.new(deps: any)
	local self = setmetatable({}, Spectacle)
	deps = deps or {}
	self.bank = deps.bank
	self.trade = deps.trade
	self.round = deps.round
	self.market = deps.market
	self.doorHandler = deps.doors
	self.doorsBusy = deps.doorsBusy
	-- while the test runner is going, nothing here fires by itself (a
	-- forklift or a 2% dip in the middle of another lane's measurement)
	-- unless a Spectacle test has asked for it (self.allowDuringTests)
	self.testsRunning = deps.testsRunning
	self.allowDuringTests = false
	self.event = remote()
	self.templates = ServerStorage:FindFirstChild("SetPieces")
	self.rng = (function() local ok, r = pcall(function() return (require(script.Parent:FindFirstChild("EventDirector") :: any) :: any).seeded("Spectacle") end) return if ok and r then r else Random.new() end)() -- 2026-10-05: seeded per service, never constant
	self.phase = nil :: string?
	self.trading = false
	self.dayToken = 0
	self.tradingSince = 0
	self.pile = nil :: any
	self.pileAt = nil :: number?
	self.assembleDone = false
	self.assembleSince = nil :: number?
	self.assemble = nil :: any
	self.lastAssemble = nil :: any
	self.photo = nil :: any
	self.lastPhoto = nil :: any
	self.pending = {} :: { any }      -- photos waiting for the next morning
	self.gallery = {} :: { any }      -- photos on the wall
	self.log = {} :: { any }
	self.started = false
	self:_findLift()
	return self
end

function Spectacle:_log(id: string, extra: any?)
	local e = { at = os.clock(), id = id }
	if typeof(extra) == "table" then for k, v in pairs(extra) do e[k] = v end end
	table.insert(self.log, e)
	if #self.log > 60 then table.remove(self.log, 1) end
end

function Spectacle:_findLift()
	local map = workspace:FindFirstChild("BrokeStreet_Map")
	local furn = map and map:FindFirstChild("Furnishings")
	local elv = furn and furn:FindFirstChild("ELV_Elevator")
	local l = elv and elv:FindFirstChild("ELV_DoorL", true) :: BasePart?
	local r = elv and elv:FindFirstChild("ELV_DoorR", true) :: BasePart?
	if l and r then
		local mid = l.Position:Lerp(r.Position, 0.5)
		self.liftOut = Vector3.new(mid.X, 0, mid.Z - 2.4)
	else
		self.liftOut = LIFT_OUT
	end
end

function Spectacle:_quiet(): boolean
	if self.allowDuringTests or not self.testsRunning then return false end
	local ok, res = pcall(self.testsRunning)
	return ok and res == true
end

function Spectacle:_folder(): Folder
	return folderIn(workspace, FOLDER)
end

-- ── a rig, the way Stunts makes one (anchored root, nothing collides) ──
function Spectacle:_rig(templateName: string, name: string, at: CFrame?): any?
	local t = self.templates and self.templates:FindFirstChild(templateName)
	if not t or not t:IsA("Model") then
		warn("[Spectacle] missing rig ServerStorage.SetPieces." .. templateName)
		return nil
	end
	local m = (t :: Model):Clone()
	m.Name = name
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BaseScript") or d:IsA("ModuleScript") then d:Destroy() end
	end
	local root = (m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart) :: BasePart?
	if not root then
		m:Destroy()
		return nil
	end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.Massless = true
			d.Anchored = (d == root)
		end
	end
	ActorCollision.actor(m)
	local hum = m:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		local h: any = hum
		pcall(function() h.EvaluateStateMachine = false end)
	end
	local bbCF, bbSize = m:GetBoundingBox()
	local feet = root.Position.Y - (bbCF.Position.Y - bbSize.Y / 2)
	if at then root.CFrame = at * CFrame.new(0, feet, 0) end
	m.Parent = self:_folder()
	local rig = { model = m, root = root, hum = hum, feet = feet }
	if hum then
		local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator")
		animator.Parent = hum
		local a = Instance.new("Animation")
		a.AnimationId = m:GetAttribute("IdleAnim") or ANIM_IDLE
		local ok, track = pcall(function() return (animator :: Animator):LoadAnimation(a) end)
		if ok and track then
			track.Looped = true
			track:Play()
			rig.idle = track
		end
	end
	return rig
end

-- hips folded: sitting (the pose Stunts and SetPieces use)
local function foldHips(m: Model)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("AnimationConstraint") and (d.Name == "RightHip" or d.Name == "LeftHip") and d.Attachment0 then
			PoseTag.mark(d.Attachment0)
			d.Attachment0.CFrame = d.Attachment0.CFrame * CFrame.Angles(math.pi / 2, 0, 0)
		elseif d:IsA("Motor6D") then
			if d.Name == "Right Hip" then
				d.C0 = d.C0 * CFrame.Angles(0, 0, math.pi / 2)
			elseif d.Name == "Left Hip" then
				d.C0 = d.C0 * CFrame.Angles(0, 0, -math.pi / 2)
			elseif d.Name == "RightHip" or d.Name == "LeftHip" then
				d.C0 = d.C0 * CFrame.Angles(math.pi / 2, 0, 0)
			end
		end
	end
end

function Spectacle:_doors(open: boolean): boolean
	if not self.doorHandler then return false end
	if open and self.doorsBusy then
		local ok, busy = pcall(self.doorsBusy)
		if ok and busy then return false end
	end
	local ok, res = pcall(self.doorHandler, open)
	return ok and res == true
end

-- ═════════════════════════════════════════════════════════════════════
-- THE MONEY PILE
-- ═════════════════════════════════════════════════════════════════════
function Spectacle:firmValue(): (number, number)
	local bal = if self.bank then self.bank:balance() else 0
	local out = 0
	if self.trade and typeof(self.trade.open) == "table" then
		for _, p in pairs(self.trade.open) do out += tonumber(p.margin) or 0 end
	end
	local open = if self.round then tonumber(self.round.dayStartBank) or 0 else 0
	return bal + out, open
end

function Spectacle:pileBricks(): (number, number, number)
	local M = cfg("MONEY_PILE")
	local firm, open = self:firmValue()
	local n = firm / math.max(num(M.PER_BRICK, 2000), 1)
	if open > 0 and firm < open then
		n *= (math.max(firm, 0) / open) ^ num(M.BAD_DAY_POWER, 3)
	end
	local bricks = math.clamp(math.floor(n + 0.5), math.floor(num(M.MIN_BRICKS, 1)), math.floor(num(M.MAX_BRICKS, 140)))
	return bricks, firm, open
end

-- The heap: a stepped pyramid, smallest base that holds `n`, jittered.
local function heapSlots(n: number, rng: Random): ({ CFrame }, number, number)
	local s = 1
	while true do
		local total = 0
		for k = 1, s do total += k * k end
		if total >= n then break end
		s += 1
	end
	local slots = {}
	local W, D, H = 2.0, 1.84, 0.84
	local layer = 0
	while #slots < n do
		local side = s - layer
		if side <= 0 then break end
		for i = 0, side - 1 do
			for j = 0, side - 1 do
				if #slots >= n then break end
				local x = (i - (side - 1) / 2) * W * 0.98
				local z = (j - (side - 1) / 2) * D * 0.98
				local cf = CFrame.new(x + rng:NextNumber(-0.18, 0.18), H / 2 + layer * H, z + rng:NextNumber(-0.18, 0.18))
					* CFrame.Angles(0, rng:NextNumber(-0.25, 0.25), 0)
				table.insert(slots, cf)
			end
		end
		layer += 1
	end
	return slots, s * W, layer * H
end

-- one wrapped brick of cash (CSK_CashStack's brick, taken apart)
function Spectacle:_brickTemplate(): Model
	if self.brickTpl then return self.brickTpl end
	local m = Instance.new("Model")
	m.Name = "PIL_Brick"
	local lib = ServerStorage:FindFirstChild("PropLibrary")
	local csk = lib and lib:FindFirstChild("CSK_CashStack")
	local core = csk and csk:FindFirstChild("CSK_Brick")
	if csk and core and core:IsA("BasePart") then
		for _, n in ipairs({ "CSK_Brick", "CSK_BrickWrap", "CSK_BrickFace" }) do
			local p = csk:FindFirstChild(n)
			if p and p:IsA("BasePart") then
				local c = p:Clone()
				c.Anchored = true
				c.CanCollide = false
				c.CanQuery = false
				c.CanTouch = false
				c.CFrame = core.CFrame:Inverse() * p.CFrame
				c.Parent = m
				if n == "CSK_Brick" then m.PrimaryPart = c end
			end
		end
	else
		local b = brick(m, "CSK_Brick", Vector3.new(2, 0.75, 1.84), Color3.fromRGB(232, 226, 213), CFrame.new())
		brick(m, "CSK_BrickFace", Vector3.new(1.86, 0.03, 1.74), Color3.fromRGB(71, 115, 81), CFrame.new(0, 0.39, 0))
		m.PrimaryPart = b
	end
	self.brickTpl = m
	return m
end

-- OCT6 F2: the load on the pallet, as real cash bricks riding the carriage.
-- One per heap brick up to LOAD_PER_LAYER x LOAD_LAYERS (StagingRules), each
-- the heap's own brick scaled to sit 2 x 2 on the 3.2 pallet. Every part is
-- a carriage entry, so _placeFork lifts and tilts it with the forks. Returns
-- (count, layers, layer height); the list (bottom first) is parts.loadBricks.
function Spectacle:_loadBricks(bricks: number, parts: any, fork: Model): (number, number, number)
	local M = cfg("MONEY_PILE")
	local count, layers = StagingRules.loadLayout(bricks, num(M.LOAD_PER_LAYER, 4), num(M.LOAD_LAYERS, 5))
	local tpl = self:_brickTemplate()
	local _, bs = tpl:GetBoundingBox()
	local s = math.min(1.55 / math.max(bs.X, 0.1), 1.55 / math.max(bs.Z, 0.1), 1)
	local layerH = bs.Y * s
	local list = {}
	local CELLS = { { -0.8, -0.8 }, { 0.8, -0.8 }, { -0.8, 0.8 }, { 0.8, 0.8 } }
	for i = 1, count do
		local b = tpl:Clone()
		b.Name = "PIL_LoadBrick"
		b:PivotTo(CFrame.new())
		if s < 0.999 then pcall(function() b:ScaleTo(s) end) end
		local bcf = b:GetBoundingBox()
		local layer = math.floor((i - 1) / 4)
		local cell = CELLS[((i - 1) % 4) + 1]
		local yaw = self.rng:NextNumber(-0.06, 0.06)
		local slot = CFrame.new(cell[1], 0.76 + layer * layerH + layerH / 2, -4.25 + cell[2]) * CFrame.Angles(0, yaw, 0)
		local toCentre = CFrame.new(-bcf.Position)
		for _, p in ipairs(b:GetDescendants()) do
			if p:IsA("BasePart") then
				p.Anchored = true
				p.CanCollide = false
				p.CanQuery = false
				p.CanTouch = false
				table.insert(parts.carriage, { part = p, base = slot * toCentre * p.CFrame })
			end
		end
		b.Parent = fork
		table.insert(list, b)
	end
	parts.loadBricks = list
	return count, layers, layerH
end

-- Batch 12: the Blender forklift, in the Parts frame (FLK_Wheels' bounds
-- centre is (0, 0.7, 0.25) there). The carriage, forks and pallet move as
-- the Parts did; the load stays a Part (it is resized to the bank).
local function meshForklift(): (Model?, { [string]: any }?)
	local m = PropMesh and PropMesh.clone("FLK_Forklift", "FLK_Wheels", Vector3.new(0, 0.7, 0.25))
	if not m then return nil, nil end
	m.Name = "PIL_Forklift"
	local parts = {}
	local carriage = {}
	for _, n in ipairs({ "FLK_Carriage", "FLK_Forks", "FLK_Pallet" }) do
		local p = m:FindFirstChild(n)
		if p and p:IsA("BasePart") then table.insert(carriage, { part = p, base = p.CFrame }) end
	end
	local load = brick(m, "PIL_Load", Vector3.new(3.2, 1, 3.2), Color3.fromRGB(110, 150, 112), CFrame.new(0, 1.26, -4.25))
	load.Transparency = 1   -- OCT6 F2: an invisible carrier; the cash is PIL_LoadBrick
	table.insert(carriage, { part = load, base = load.CFrame })
	parts.carriage = carriage
	parts.load = load
	parts.pallet = m:FindFirstChild("FLK_Pallet")
	-- where the Parts seat was: the driver sits on it, the beeper plays from it
	local seat = brick(m, "FLK_SeatSpot", Vector3.new(1.3, 0.35, 1.2), DARK, CFrame.new(0, 2.78, 0.7))
	seat.Transparency = 1
	parts.seat = seat
	m.WorldPivot = CFrame.new()
	return m, parts
end

local function buildForklift(): (Model, { [string]: any })
	local mm, mp = meshForklift()
	if mm and mp then return mm, mp end
	local m = Instance.new("Model")
	m.Name = "PIL_Forklift"
	-- local frame: forward is -Z, the floor is y = 0
	brick(m, "FLK_Body", Vector3.new(3.2, 1.9, 4.2), FORK_YELLOW, CFrame.new(0, 1.65, 0.2))
	brick(m, "FLK_Counterweight", Vector3.new(3.3, 1.6, 1.0), DARK, CFrame.new(0, 1.5, 2.6))
	brick(m, "FLK_Seat", Vector3.new(1.3, 0.35, 1.2), DARK, CFrame.new(0, 2.78, 0.7))
	brick(m, "FLK_SeatBack", Vector3.new(1.3, 1.2, 0.3), DARK, CFrame.new(0, 3.4, 1.35))
	for _, x in ipairs({ -1.45, 1.45 }) do
		for _, z in ipairs({ -1.25, 1.75 }) do
			-- a Cylinder's axis is its X: the axle, across the truck
			brick(m, "FLK_Wheel", Vector3.new(0.6, 1.4, 1.4), DARK, CFrame.new(x, 0.7, z), Enum.PartType.Cylinder)
			brick(m, "FLK_Post", Vector3.new(0.16, 3.2, 0.16), DARK, CFrame.new(x * 0.95, 4.2, z * 0.8))
		end
	end
	brick(m, "FLK_Guard", Vector3.new(3.0, 0.14, 3.0), DARK, CFrame.new(0, 5.85, 0.25))
	for _, x in ipairs({ -1.0, 1.0 }) do
		brick(m, "FLK_Mast", Vector3.new(0.25, 6.4, 0.3), Color3.fromRGB(70, 70, 76), CFrame.new(x, 3.2, -2.1))
	end
	-- the carriage: forks, pallet and load, moved together
	local parts = {}
	local carriage = {}
	local function c(name: string, size: Vector3, colour: Color3, cf: CFrame): Part
		local p = brick(m, name, size, colour, cf)
		table.insert(carriage, { part = p, base = cf })
		return p
	end
	c("FLK_Carriage", Vector3.new(2.6, 1.2, 0.2), DARK, CFrame.new(0, 0.9, -2.35))
	for _, x in ipairs({ -0.7, 0.7 }) do
		c("FLK_Fork", Vector3.new(0.3, 0.12, 3.6), DARK, CFrame.new(x, 0.34, -4.2))
	end
	local pallet = c("PIL_Pallet", Vector3.new(3.4, 0.36, 3.4), PALLET, CFrame.new(0, 0.58, -4.25))
	pallet.Material = Enum.Material.Wood
	local load = c("PIL_Load", Vector3.new(3.2, 1, 3.2), Color3.fromRGB(110, 150, 112), CFrame.new(0, 1.26, -4.25))
	load.Transparency = 1   -- OCT6 F2: an invisible carrier; the cash is PIL_LoadBrick
	parts.carriage = carriage
	parts.load = load
	parts.pallet = pallet
	parts.seat = m:FindFirstChild("FLK_Seat")
	-- the pivot is the floor under the middle of the truck (no PrimaryPart),
	-- so PivotTo(a floor CFrame) stands it on the floor
	m.WorldPivot = CFrame.new()
	return m, parts
end

function Spectacle:_stopPile()
	local p = self.pile
	if not p then return end
	self.pile = nil
	p.dead = true
	if p.engine and SoundBank then SoundBank.stop(p.engine, 0) end
	if p.model and p.model.Parent then p.model:Destroy() end
	if p.doorsOpen then
		self:_doors(false)
	end
end

--[[
	Stage the pile now (Studio and the tests call this directly; the day's
	roll calls it at pileAt). Returns false if one is already out.
]]
function Spectacle:moneyPile(): boolean
	if self.pile then return false end
	local M = cfg("MONEY_PILE")
	local bricks, firm, open = self:pileBricks()
	local centreXZ = M.CENTRE or { -42, 2 }
	local centre = Vector3.new(centreXZ[1], 0, centreXZ[2])
	local slots, width, height = heapSlots(bricks, self.rng)
	local model = Instance.new("Model")
	model.Name = "PIL_MoneyPile"
	model.Parent = self:_folder()
	local fork, parts = buildForklift()
	-- the load on the pallet: the right size for what is in it
	-- OCT6 F2 (the owner: the forklift dumps "a green translucent box"): the
	-- load was PIL_Load, a Glass part at 0.15 transparency standing in for
	-- the cash. It is now only an invisible carrier; what rides on the forks
	-- is real cash bricks (CSK_CashStack's brick, the heap's own template),
	-- 2 x 2 a layer, and they come off the top one by one as the heap builds.
	local loadCount, loadLayers, layerH = self:_loadBricks(bricks, parts, fork)
	local loadH = math.max(loadLayers * layerH, 0.6)
	local load = parts.load :: BasePart
	load.Size = Vector3.new(3.2, loadH, 3.2)
	load.Transparency = 1
	for _, e in ipairs(parts.carriage) do
		if e.part == load then e.base = CFrame.new(0, 0.76 + loadH / 2, -4.25) end
	end
	local hidden = CFrame.new((self.liftOut or LIFT_OUT) + Vector3.new(0, 0, 3))   -- behind the lift doors
	local rig = self:_rig("NPC_Plumber", "PIL_Driver", hidden) or self:_rig("INT_Intern", "PIL_Driver", hidden)
	if rig then
		rig.model.Parent = model
		foldHips(rig.model)
		if rig.idle then rig.idle:Stop(0) end
	end
	local pile = {
		model = model, fork = fork, parts = parts, rig = rig, bricks = bricks, firm = firm, open = open,
		slots = slots, width = width, height = height, centre = centre, token = self.dayToken,
		state = "driving", placed = 0, startedAt = os.clock(),
		loadBricks = parts.loadBricks or {}, loadCount = loadCount,   -- OCT6 F2
	}
	self.pile = pile
	self:_log("MONEY_PILE", { bricks = bricks, firm = firm, open = open })
	task.spawn(function()
		local ok, err = pcall(self._runPile, self, pile)
		if not ok then
			warn("[Spectacle] the money pile stopped: " .. tostring(err))
			if self.pile == pile then pile.state = "failed" end
		end
	end)
	return true
end

-- Place the forklift (and its passenger) at `pos` heading `look`, forks at `lift`.
function Spectacle:_placeFork(pile: any, pos: Vector3, look: Vector3, lift: number, tilt: number)
	local cf = CFrame.lookAt(pos, pos + look)
	pile.fork:PivotTo(cf)
	pile.forkCF = cf
	for _, e in ipairs(pile.parts.carriage) do
		local pivotZ = -2.35
		local base = e.base
		-- tilt the carriage forward about the mast foot, then lift it
		local local_ = CFrame.new(0, lift, pivotZ) * CFrame.Angles(-tilt, 0, 0) * CFrame.new(0, 0, -pivotZ) * base
		e.part.CFrame = cf * local_
	end
	local rig = pile.rig
	if rig and pile.state ~= "sitting" then
		local seat = pile.parts.seat :: BasePart
		rig.root.CFrame = CFrame.lookAt(seat.Position, seat.Position + look) * CFrame.new(0, math.max(rig.feet - 2, 0.9) + 0.1, 0)
	end
end

local function pathLength(pts: { Vector3 }): number
	local d = 0
	for i = 2, #pts do d += (pts[i] - pts[i - 1]).Magnitude end
	return d
end

function Spectacle:_drive(pile: any, pts: { Vector3 }, speed: number, reverse: boolean?)
	for i = 2, #pts do
		local a, b = pts[i - 1], pts[i]
		local seg = b - a
		local len = seg.Magnitude
		if len > 0.01 then
			local look = seg.Unit * (if reverse then -1 else 1)
			local t = 0
			while t < len do
				if pile.dead then return false end
				local dt = task.wait()
				t = math.min(t + speed * dt, len)
				self:_placeFork(pile, a + seg.Unit * t, look, 0, 0)
			end
		end
	end
	return true
end

function Spectacle:_runPile(pile: any)
	local M = cfg("MONEY_PILE")
	local speed = num(M.SPEED, 9)
	local lift = self.liftOut or LIFT_OUT
	local c = pile.centre
	local stopX = c.X + pile.width / 2 + 4.9
	local pts = {
		Vector3.new(lift.X, 0, lift.Z - 1.5),
		Vector3.new(lift.X, 0, 12),
		Vector3.new(-12, 0, 11),
		Vector3.new(stopX + 6, 0, c.Z),
		Vector3.new(stopX, 0, c.Z),
	}
	pile.doorsOpen = self:_doors(true)
	self:_placeFork(pile, pts[1], Vector3.new(0, 0, -1), 0, 0)
	pile.fork.Parent = pile.model
	-- the forklift's beeper, on it, while it drives and tips (gone with the model)
	pile.engine = sfx("MONEY_PILE_FORKLIFT", pile.parts.seat or pile.fork)
	task.delay(4, function()
		if pile.doorsOpen and not pile.dead then
			pile.doorsOpen = false
			self:_doors(false)
		end
	end)
	if not self:_drive(pile, pts, speed) then return end
	-- the tip: lift the forks, tilt them forward, the bricks slide off into the heap
	pile.state = "dumping"
	local look = Vector3.new(-1, 0, 0)
	local at = pts[#pts]
	for k = 1, 30 do
		if pile.dead then return end
		task.wait(1 / 30)
		self:_placeFork(pile, at, look, 1.4 * k / 30, 0)
	end
	local loadPart = pile.parts.load :: BasePart
	local tpl = self:_brickTemplate()
	local heap = Instance.new("Model")
	heap.Name = "PIL_Heap"
	heap.Parent = pile.model
	pile.heap = heap
	local origin = CFrame.new(c)
	local n = #pile.slots
	local per = math.clamp(2.4 / math.max(n, 1), 0.012, 0.15)
	-- OCT6 F2: the bricks come off the TOP of the real load, one by one, and
	-- tumble as they go (no placeholder box; loadPart is an invisible carrier)
	local loads = pile.loadBricks or {}
	local loadTotal = #loads
	pile.loadLeft = loadTotal
	for i, slot in ipairs(pile.slots) do
		if pile.dead then return end
		local fromCF = loadPart.CFrame
		local keepN = math.ceil(loadTotal * (1 - i / n) - 1e-6)
		if #loads > 0 then
			fromCF = loads[#loads]:GetPivot()
		end
		while #loads > math.max(keepN, 0) do
			local lb = table.remove(loads)
			if lb then
				fromCF = lb:GetPivot()
				lb:Destroy()
			end
		end
		pile.loadLeft = #loads
		local b = tpl:Clone()
		b.Name = "PIL_Brick"
		local target = origin * slot
		b:PivotTo(fromCF)
		b.Parent = heap
		local sx = self.rng:NextNumber(-2.4, 2.4)
		local sz = self.rng:NextNumber(-2.4, 2.4)
		local from = fromCF
		task.spawn(function()
			local t0 = os.clock()
			local dur = 0.5
			while not pile.dead and b.Parent do
				local a = math.clamp((os.clock() - t0) / dur, 0, 1)
				local p = from.Position:Lerp(target.Position, a) + Vector3.new(0, math.sin(a * math.pi) * 1.2, 0)
				-- the tumble unwinds to exactly the slot's rotation as it lands
				b:PivotTo(CFrame.new(p) * from.Rotation:Lerp(target.Rotation, a) * CFrame.Angles((1 - a) * sx, 0, (1 - a) * sz))
				if a >= 1 then break end
				task.wait()
			end
		end)
		pile.placed = i
		local tilt = math.rad(25) * math.min(i / math.max(n * 0.3, 1), 1)
		self:_placeFork(pile, at, look, 1.4, tilt)
		task.wait(per)
	end
	-- anything left on the forks slides off with the last one
	for _, lb in ipairs(loads) do lb:Destroy() end
	table.clear(loads)
	pile.loadLeft = 0
	task.wait(0.6)
	if pile.dead then return end
	-- forks down, back off a little
	for k = 1, 20 do
		if pile.dead then return end
		task.wait(1 / 30)
		self:_placeFork(pile, at, look, 1.4 * (1 - k / 20), math.rad(25) * (1 - k / 20))
	end
	-- the engine off: he climbs down
	if pile.engine and SoundBank then SoundBank.stop(pile.engine, 0.4) end
	pile.engineOffAt = os.clock()
	-- the driver climbs off and sits on top, looking at it
	local rig = pile.rig
	if rig and rig.model.Parent then
		pile.state = "climbing"
		local from = rig.root.CFrame
		local topY = pile.height + math.max(rig.feet - 2, 0.9) + 0.05
		local face = CFrame.lookAt(Vector3.new(c.X + 0.4, topY, c.Z), Vector3.new(c.X - 3, topY, c.Z))
		local seated = face * CFrame.Angles(math.rad(-14), 0, 0)
		local t0 = os.clock()
		while not pile.dead do
			local a = math.clamp((os.clock() - t0) / 1.6, 0, 1)
			local p = from.Position:Lerp(seated.Position, a) + Vector3.new(0, math.sin(a * math.pi) * 1.5, 0)
			rig.root.CFrame = CFrame.new(p) * from.Rotation:Lerp(seated.Rotation, a)
			if a >= 1 then break end
			task.wait()
		end
		pile.state = "sitting"
		pile.sitY = rig.root.Position.Y
	else
		pile.state = "sitting"
	end
	-- the forklift backs off a few studs and stays parked
	if not self:_drive(pile, { at, at + Vector3.new(3.5, 0, 0) }, 3, true) then return end
	pile.state = "done"
end

-- ═════════════════════════════════════════════════════════════════════
-- THE ASSEMBLE SHOT
-- ═════════════════════════════════════════════════════════════════════
-- Each player's day: realised closes today plus whatever is open now.
function Spectacle:dayPnl(): { [string]: number }
	local by = {}
	if self.round then
		for _, t in ipairs(self.round.dayTrades or {}) do
			if typeof(t.who) == "string" then by[t.who] = (by[t.who] or 0) + (tonumber(t.net) or 0) end
		end
	end
	if self.trade and typeof(self.trade.open) == "table" then
		for _, p in pairs(self.trade.open) do
			local ok, u = pcall(function() return self.trade:unrealised(p) end)
			if ok and typeof(p.openedBy) == "string" then by[p.openedBy] = (by[p.openedBy] or 0) + (tonumber(u) or 0) end
		end
	end
	return by
end

function Spectacle:floorPlayers(): { Player }
	local out = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if onFloor(p) then table.insert(out, p) end
	end
	return out
end

-- Everybody on the floor in profit right now? (and how many)
function Spectacle:allInProfit(): (boolean, number)
	local A = cfg("ASSEMBLE")
	local floor = self:floorPlayers()
	if #floor < math.max(num(A.MIN_PLAYERS, 1), 1) then return false, #floor end
	local pnl = self:dayPnl()
	local need = num(A.MIN_PROFIT, 250)
	for _, p in ipairs(floor) do
		if (pnl[p.Name] or 0) < need then return false, #floor end
	end
	return true, #floor
end

function Spectacle:_tie(parent: Instance, torso: BasePart): Model?
	local lib = ServerStorage:FindFirstChild("PropLibrary")
	local t = lib and lib:FindFirstChild("TIE_Tie")
	local m: Model
	if t then
		m = t:Clone()
	else
		m = Instance.new("Model")
		local blade = brick(m, "TIE_Blade", Vector3.new(0.34, 1.38, 0.19), Color3.fromRGB(150, 20, 30), CFrame.new(0, -0.8, 0))
		m.PrimaryPart = blade
	end
	m.Name = "ASM_Tie"
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	local _, size = m:GetBoundingBox()
	-- knot at the collar, blade down the front of the shirt
	local topY = torso.Size.Y / 2 - 0.12
	local front = torso.CFrame * CFrame.new(0, topY - size.Y / 2, -torso.Size.Z / 2 - size.Z / 2 - 0.02)
	m:PivotTo(front)
	m:SetAttribute("Hinge", size.Y / 2)   -- studs from the pivot up to the knot
	m.Parent = parent
	return m
end

function Spectacle:assembleShot(force: boolean?): boolean
	if self.assemble then return false end
	local A = cfg("ASSEMBLE")
	local floor = if force then {} else self:floorPlayers()
	if force then
		for _, p in ipairs(Players:GetPlayers()) do
			if liveChar(p) then table.insert(floor, p) end
		end
	end
	if #floor == 0 then return false end
	self.assembleDone = true
	local secs = num(A.SECONDS, 6.5)
	local n = #floor
	local radius = Spectacle.assembleRadius(n)
	local model = Instance.new("Model")
	model.Name = "ASM_Assemble"
	model.Parent = self:_folder()
	local rec = { model = model, figures = {}, ties = {}, token = self.dayToken, started = os.clock(), secs = secs,
		players = n, radius = radius, centre = BULL, dipped = false, feet = {} }
	self.assemble = rec
	-- P3 (2026-10-04): the REAL bodies, borrowed and handed back exactly
	-- (borrow / giveBack); a body something else holds is left out
	local bodies = {}
	for _, plr in ipairs(floor) do
		local e = borrow(plr)
		if e then table.insert(bodies, e) end
	end
	if #bodies == 0 then
		self.assemble = nil
		self.assembleDone = false
		model:Destroy()
		return false
	end
	rec.people = bodies
	rec.players = #bodies
	n = #bodies
	radius = Spectacle.assembleRadius(n)
	rec.radius = radius
	local ring = Spectacle.assembleRing(n)
	for i, e in ipairs(bodies) do
		local out = ring[i]
		local at = BULL + out * radius
		local y = feetOf(e.root, e.hum) + 0.02
		holdAt(e, CFrame.lookAt(Vector3.new(at.X, y, at.Z), Vector3.new(at.X, y, at.Z) + out))
		table.insert(rec.figures, e.char)
		table.insert(rec.feet, Vector3.new(at.X, 0, at.Z))
	end
	-- the joints settle, then the ties go on (in the shot's own model, not
	-- in anybody's character)
	task.wait()
	task.wait()
	rec.tieOf = {}
	for _, e in ipairs(bodies) do
		local torso = (e.char:FindFirstChild("UpperTorso") or e.char:FindFirstChild("Torso")) :: BasePart?
		if torso and e.char.Parent then
			local tie = self:_tie(model, torso)
			if tie then
				table.insert(rec.ties, tie)
				rec.tieOf[tie] = e.char
			end
		end
	end
	-- the wind: streaks blowing out from the middle
	local core = brick(model, "ASM_Wind", Vector3.new(1, 1, 1), Color3.new(1, 1, 1), CFrame.new(BULL + Vector3.new(0, 3, 0)))
	core.Transparency = 1
	local att = Instance.new("Attachment")
	att.Parent = core
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "ASM_Streaks"
	pe.Color = ColorSequence.new(Color3.fromRGB(235, 240, 255))
	pe.LightEmission = 0.6
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.6), NumberSequenceKeypoint.new(1, 1) })
	pe.Size = NumberSequence.new(0.06)
	pe.Lifetime = NumberRange.new(0.6, 1)
	pe.Rate = 70
	pe.Speed = NumberRange.new(16, 24)
	pe.SpreadAngle = Vector2.new(180, 25)
	pe.Orientation = Enum.ParticleOrientation.VelocityParallel
	pe.Squash = NumberSequence.new(3)
	pe.Parent = att
	rec.ready = true
	-- `points`: everyone's feet, so the client fits its orbit to the group
	-- (ShotFraming.orbitRadius) instead of a fixed offset (W3, 2026-10-03)
	rec.packet = { kind = "assemble", centre = BULL, radius = radius, seconds = secs, points = rec.feet,
		-- OCT6 F2: the open side and the lift (client/Spectacle, StagingRules)
		sweepDeg = num(A.SWEEP_DEG, 220), maxLift = num(A.MAX_LIFT, 3.5) }
	self.event:FireAllClients(rec.packet)
	self:_log("ASSEMBLE", { players = n, figures = #rec.figures, ties = #rec.ties })
	local token = self.dayToken
	task.delay(math.max(secs - 0.35, 0), function()
		if self.assemble ~= rec or self.dayToken ~= token then return end
		self:_dip(rec)
	end)
	task.delay(secs + 0.4, function()
		if self.assemble ~= rec then return end
		self:_endAssemble()
	end)
	return true
end

-- the landing: every ticker dips
function Spectacle:_dip(rec: any)
	if rec.dipped then return end
	rec.dipped = true
	local dip = num(cfg("ASSEMBLE").DIP, 0.02)
	local sent = {}
	if self.market then
		for _, a in ipairs(Config.ASSETS) do
			local ok = pcall(function() self.market:shock(a.id, -dip) end)
			if ok then table.insert(sent, a.id) end
		end
	end
	rec.dips = sent
	self:_log("ASSEMBLE:dip", { n = #sent, dip = dip })
end

function Spectacle:_endAssemble()
	local rec = self.assemble
	if not rec then return end
	self.assemble = nil
	self.lastAssemble = rec
	rec.endedAt = os.clock()
	if rec.model.Parent then rec.model:Destroy() end
	for _, e in ipairs(rec.people or {}) do pcall(giveBack, e) end
	self.event:FireAllClients({ kind = "assemble_end" })
end

-- ═════════════════════════════════════════════════════════════════════
-- THE GROUP PHOTO
-- ═════════════════════════════════════════════════════════════════════
local function money(n: number): string
	return Format.money(math.abs(math.floor(n + 0.5)))
end

-- The worst moment of `name`'s day: the caption, and the pose.
function Spectacle:worstMoment(name: string): (string, string)
	local trades = if self.round then self.round.dayTrades or {} else {}
	local worst, any = nil, false
	for _, t in ipairs(trades) do
		if t.who == name then
			any = true
			local net = tonumber(t.net) or 0
			if net < 0 and (worst == nil or net < (tonumber(worst.net) or 0)) then worst = t end
		end
	end
	if worst then
		local lev = tonumber(worst.leverage) or 1
		local side = if (tonumber(worst.side) or 1) < 0 then "SHORT" else "LONG"
		if worst.liquidated then
			return ("LIQUIDATED · %s %dX %s"):format(tostring(worst.asset), lev, side), "face"
		end
		return ("-%s · %s %dX %s"):format(money(worst.net), tostring(worst.asset), lev, side), "head"
	end
	if any then return "NO LOSSES. YET.", "up" end
	return "DID NOT TRADE", "folded"
end

-- THE ASSEMBLE SHOT's ring: unit directions out from the bull, and its radius.
function Spectacle.assembleRadius(n: number): number
	return math.max(4.4, n * 0.95)
end
function Spectacle.assembleRing(n: number): { Vector3 }
	local out = {}
	for i = 1, n do
		local a = (i - 1) / n * math.pi * 2 + math.pi / 2
		table.insert(out, Vector3.new(math.cos(a), 0, math.sin(a)))
	end
	return out
end

-- Two rows facing the lens: the front row of up to four, the rest behind.
local function photoLayout(n: number): { Vector3 }
	local out = {}
	local front = math.min(n, 4)
	local back = n - front
	for i = 1, front do
		table.insert(out, Vector3.new((((front + 1) / 2) - i) * 2.5, 0, 0))
	end
	for i = 1, back do
		table.insert(out, Vector3.new((((back + 1) / 2) - i) * 2.5, 0.45, 1.6))
	end
	return out
end

Spectacle.photoLayout = photoLayout

-- THE GROUP PHOTO's lens, fitted to the group's bounding box (W3, 2026-10-03:
-- it was a fixed 9 studs). Fitted at 4:3 FOV 48, narrower than any landscape
-- screen, so the tripod stands where every client's camera can see everyone;
-- a wider screen just has room to spare (the client re-fits its FOV too).
-- The group faces -Z, toward the lens. Never closer than 6 studs: the
-- photographer stands behind it.
function Spectacle.photoLens(feet: { Vector3 }): (CFrame, number)
	return ShotFraming.photoCamera(feet, Vector3.new(0, 0, -1), 48, ShotFraming.SAFE_ASPECT, 0.4, 6)
end

function Spectacle:groupPhoto(force: boolean?): boolean
	if self.photo then return false end
	local G = cfg("GROUP_PHOTO")
	local list = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if onFloor(p) or (force and liveChar(p)) then table.insert(list, p) end
	end
	if #list == 0 then return false end
	if #list > 8 then
		for i = #list, 9, -1 do table.remove(list, i) end
	end
	local day = if self.round then tonumber(self.round.day) or 0 else 0
	local model = Instance.new("Model")
	model.Name = "PHO_Set"
	model.Parent = self:_folder()
	local rec = { model = model, people = {}, day = day, state = "posing", started = os.clock() }
	self.photo = rec
	local layout = photoLayout(#list)
	local spot = PHOTO_SPOT
	-- P3 (2026-10-04): the REAL bodies (borrow / giveBack); a body
	-- something else holds is not in the photo
	for i, plr in ipairs(list) do
		local entry = borrow(plr)
		if entry then
			local off = layout[i]
			local feet = feetOf(entry.root, entry.hum)
			local pos = Vector3.new(spot.X + off.X, feet + 0.05, spot.Z + off.Z)
			entry.off = off
			holdAt(entry, CFrame.lookAt(pos, pos + Vector3.new(0, 0, -1)))
			entry.posed = entry.root.CFrame
			-- the worst moment of their day, struck by their own body for
			-- the count (so the live shot shows it too)
			entry.caption, entry.pose = self:worstMoment(entry.name)
			local poser = POSES[entry.pose]
			if poser then pcall(poser, entry) end
			table.insert(rec.people, entry)
		end
	end
	if #rec.people == 0 then
		self.photo = nil
		model:Destroy()
		return false
	end
	-- the photographer: an intern behind a camera on a tripod, as far back as
	-- the group needs
	local feetAt = {}
	for _, off in ipairs(layout) do
		table.insert(feetAt, Vector3.new(spot.X + off.X, off.Y, spot.Z + off.Z))
	end
	local camCF, camDist = Spectacle.photoLens(feetAt)
	rec.camDist = camDist
	local lens = camCF.Position + Vector3.new(0, 0, -0.4)
	local tripod = Instance.new("Model")
	tripod.Name = "PHO_Tripod"
	tripod.Parent = model
	for k = 0, 2 do
		local a = k / 3 * math.pi * 2
		local foot = Vector3.new(lens.X + math.cos(a) * 0.9, 0, lens.Z + math.sin(a) * 0.9)
		local top = lens - Vector3.new(0, 0.5, 0)
		local mid = (foot + top) / 2
		brick(tripod, "PHO_Leg", Vector3.new(0.1, (top - foot).Magnitude, 0.1), DARK,
			CFrame.lookAt(mid, top) * CFrame.Angles(math.pi / 2, 0, 0))
	end
	-- Batch 14: the Blender tripod (pan head, column, telescoping legs,
	-- feet; PHO_TriHead 4.0 up in the template) stretched to this lens height
	if PropMesh and lens.Y > 1 then
		local okM, legs = pcall(PropMesh.clone, "PHO_TripodLegs", "PHO_TriHead", Vector3.zero)
		if okM and legs then
			legs.Name = "PHO_TripodMesh"
			-- pivot on the head: put it 4.0 up the template's axis, scale the
			-- height so the head sits where the Parts legs met
			legs.WorldPivot = legs.WorldPivot * CFrame.new(0, -4.0, 0)
			PropMesh.scale(legs, Vector3.new(1, (lens.Y - 0.5) / 4.0, 1))
			legs:PivotTo(CFrame.new(lens.X, 0, lens.Z))
			legs.Parent = tripod
			for _, p in ipairs(tripod:GetChildren()) do
				if p:IsA("BasePart") and p.Name == "PHO_Leg" then p.Transparency = 1 end
			end
		end
	end
	local body = brick(tripod, "PHO_Camera", Vector3.new(1.1, 0.75, 0.6), DARK, CFrame.lookAt(lens, lens + Vector3.new(0, 0, 1)))
	brick(tripod, "PHO_Lens", Vector3.new(0.5, 0.5, 0.5), Color3.fromRGB(20, 20, 24),
		CFrame.lookAt(lens, lens + Vector3.new(0, 0, 1)) * CFrame.new(0, 0, -0.5) * CFrame.Angles(0, math.pi / 2, 0),
		Enum.PartType.Cylinder)
	-- Batch 13: the Blender camcorder (lens and hood toward the group)
	if PropMesh and PropMesh.attach("PHO_Camera", body, { ref = "PHO_CamBody", at = CFrame.Angles(0, math.pi, 0), anchored = true }) then
		body.Transparency = 1
		local lensPart = tripod:FindFirstChild("PHO_Lens")
		if lensPart then lensPart.Transparency = 1 end
	end
	local flash = Instance.new("PointLight")
	flash.Name = "PHO_Flash"
	flash.Range = 30
	flash.Brightness = 0
	flash.Color = Color3.new(1, 1, 1)
	flash.Shadows = false
	flash.Parent = body
	rec.flash = flash
	rec.lens = lens
	local behind = CFrame.lookAt(Vector3.new(lens.X, 0, lens.Z - 1.3), Vector3.new(lens.X, 0, lens.Z + 5))
	local rig = self:_rig("INT_Intern_2", "PHO_Photographer", behind) or self:_rig("INT_Intern", "PHO_Photographer", behind)
	if rig then
		rig.model.Parent = model
		rec.rig = rig
	end
	local count = num(G.COUNT, 2.6)
	local hold = num(G.HOLD, 1.6)
	rec.packet = { kind = "photo", phase = "pose", cam = camCF, seconds = count + hold, points = feetAt,
		-- OCT6 F2: the client starts clear of the camcorder's lens hood
		lensClear = num(G.LENS_CLEAR, 1.3), push = num(G.PUSH, 0.6), flashFade = num(G.FLASH_FADE, 0.55) }
	rec.camCF = camCF
	self.event:FireAllClients(rec.packet)
	self:_log("PHOTO:pose", { people = #rec.people, day = day })
	task.delay(count, function()
		if self.photo ~= rec then return end
		self:_flash(rec)
	end)
	task.delay(count + hold, function()
		if self.photo ~= rec then return end
		self:_endPhoto()
	end)
	return true
end

function Spectacle:_flash(rec: any)
	rec.state = "flash"
	rec.flashSound = sfx("PHOTO_FLASH", rec.flash and rec.flash.Parent) ~= nil
	if rec.flash then
		rec.flash.Brightness = 40
		task.delay(0.15, function() if rec.flash.Parent then rec.flash.Brightness = 0 end end)
	end
	self.event:FireAllClients({ kind = "photo", phase = "flash" })
	-- the photo itself: a still snapshot of the real, posed bodies, taken
	-- straight into storage and moved to the off-map stage frame the
	-- gallery's lens is fitted to (STAGE + the same layout offsets)
	local store = folderIn(ServerStorage, STORE)
	local shot = Instance.new("Model")
	shot.Name = "PHO_Day" .. tostring(rec.day)
	local people = {}
	local shift = STAGE - Vector3.new(PHOTO_SPOT.X, 0, PHOTO_SPOT.Z)
	for _, e in ipairs(rec.people) do
		if e.char.Parent and not e.returned then
			local fig = snapshot(e.char, "PHO_" .. e.name)
			if fig then
				fig:PivotTo(fig:GetPivot() + shift)
				fig.Parent = shot
				table.insert(people, { name = e.name, display = Names.upperForUser(e.name), caption = e.caption, pose = e.pose,
					fig = fig, x = e.off.X, row = if e.off.Z > 0.5 then 2 else 1 })
			end
		end
	end
	-- left to right as the camera sees them (the lens looks +Z: screen-left is +X)
	table.sort(people, function(a, b)
		if a.row ~= b.row then return a.row < b.row end
		return a.x > b.x
	end)
	local entries = {}
	for _, p in ipairs(people) do
		table.insert(entries, { name = p.name, display = p.display, caption = p.caption, pose = p.pose, x = p.x, row = p.row })
	end
	shot.Parent = store
	local photo = { day = rec.day, model = shot, entries = entries, takenAt = os.clock() }
	table.insert(self.pending, photo)
	rec.result = photo
	self:_log("PHOTO:flash", { people = #entries, day = rec.day })
end

function Spectacle:_releasePerson(e: any)
	if e.released then return end
	e.released = true
	-- exactly where they were (P3): the joints, the anchoring, the CFrame
	-- they were taken from, the chair
	pcall(giveBack, e)
end

function Spectacle:_endPhoto()
	local rec = self.photo
	if not rec then return end
	self.photo = nil
	for _, e in ipairs(rec.people) do self:_releasePerson(e) end
	rec.state = "done"
	rec.endedAt = os.clock()
	self.lastPhoto = rec
	if rec.model.Parent then rec.model:Destroy() end
	self.event:FireAllClients({ kind = "photo", phase = "done" })
	self:_log("PHOTO:done", { people = #rec.people })
end

-- ── the gallery wall ───────────────────────────────────────────────────
local FRAME_W, FRAME_H = 4.4, 3.4
local function slotCF(i: number): CFrame
	local col = (i - 1) % 7
	local row = math.floor((i - 1) / 7)
	local z = 45 - col * 4.6
	local y = 8.2 - row * 3.8
	local pos = Vector3.new(GALLERY_X + 0.12, y, z)
	return CFrame.lookAt(pos, pos + Vector3.new(1, 0, 0))   -- Front faces the lobby (+X)
end

function Spectacle:_buildFrame(photo: any, slot: number): Model
	local m = Instance.new("Model")
	m.Name = "GAL_Photo_Day" .. tostring(photo.day)
	m:SetAttribute("Day", photo.day)
	local cf = slotCF(slot)
	local back = brick(m, "GAL_Back", Vector3.new(FRAME_W, FRAME_H, 0.12), NAVY, cf * CFrame.new(0, 0, 0.04))
	m.PrimaryPart = back
	local t = 0.16
	for _, b in ipairs({
		{ Vector3.new(FRAME_W + t, t, 0.2), Vector3.new(0, FRAME_H / 2, 0) },
		{ Vector3.new(FRAME_W + t, t, 0.2), Vector3.new(0, -FRAME_H / 2, 0) },
		{ Vector3.new(t, FRAME_H + t, 0.2), Vector3.new(FRAME_W / 2, 0, 0) },
		{ Vector3.new(t, FRAME_H + t, 0.2), Vector3.new(-FRAME_W / 2, 0, 0) },
	}) do
		local bar = brick(m, "GAL_Frame", b[1], GOLD, cf * CFrame.new(b[2]))
		bar.Material = Enum.Material.Metal
	end
	-- Batch 13: the Blender gilt frame (moulded profile, corner rosettes)
	-- over the bars, which stay (invisible) as the measured frame
	local gilt = PropMesh and PropMesh.clone("GAL_Frame", "GAL_FrameBody")
	if gilt then
		gilt.Name = "GAL_FrameMesh"
		gilt:PivotTo(cf)
		gilt.Parent = m
		for _, d in ipairs(m:GetChildren()) do
			if d:IsA("BasePart") and d.Name == "GAL_Frame" then d.Transparency = 1 end
		end
	end
	local face = brick(m, "GAL_Face", Vector3.new(FRAME_W - 0.1, FRAME_H - 0.1, 0.05), NAVY, cf * CFrame.new(0, 0, -0.04))
	local gui = Instance.new("SurfaceGui")
	gui.Name = "GAL_Gui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 100
	gui.LightInfluence = 0
	gui.MaxDistance = 80
	gui.Parent = face
	local root = Instance.new("Frame")
	root.Name = "Photo"
	root.BackgroundColor3 = NAVY
	root.BorderSizePixel = 0
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = gui
	-- the header: the day, gold on navy
	label(root, "Day", ("DAY %d"):format(photo.day), 22, GOLD, UDim2.fromScale(0.03, 0.005), UDim2.fromScale(0.5, 0.09),
		Enum.TextXAlignment.Left)
	label(root, "Firm", "THE FLOOR", 16, GREY, UDim2.fromScale(0.47, 0.012), UDim2.fromScale(0.5, 0.08),
		Enum.TextXAlignment.Right)
	-- the photo
	local vpf = Instance.new("ViewportFrame")
	vpf.Name = "Shot"
	vpf.BackgroundColor3 = Color3.fromRGB(58, 74, 102)
	vpf.BorderSizePixel = 0
	vpf.Position = UDim2.fromScale(0.03, 0.1)
	vpf.Size = UDim2.fromScale(0.94, 0.56)
	vpf.Ambient = Color3.fromRGB(170, 170, 170)
	vpf.LightColor = Color3.fromRGB(255, 250, 240)
	vpf.LightDirection = Vector3.new(-0.3, -1, 0.6)
	vpf.Parent = root
	local cam = Instance.new("Camera")
	cam.Name = "Lens"
	cam.FieldOfView = 36
	cam.Parent = vpf
	vpf.CurrentCamera = cam
	local width = #photo.entries
	local front = math.min(width, 4)
	local spanX = math.max(front, 1) * 2.5
	local aspect = ((FRAME_W - 0.1) * 0.94) / ((FRAME_H - 0.1) * 0.56)
	local vfov = math.rad(cam.FieldOfView)
	local hfov = 2 * math.atan(math.tan(vfov / 2) * aspect)
	local dist = math.max((spanX / 2 + 1.0) / math.tan(hfov / 2), 3.4 / math.tan(vfov / 2))
	local look = STAGE + Vector3.new(0, 2.7, 0.6)
	cam.CFrame = CFrame.lookAt(look + Vector3.new(0, 0.5, -dist), look)
	-- fitted to the group's bounding box like the live shot (W3, 2026-10-03)
	local feet = {}
	for _, e in ipairs(photo.entries) do
		if typeof(e.x) == "number" then
			local back = e.row == 2
			table.insert(feet, STAGE + Vector3.new(e.x, if back then 0.45 else 0, if back then 1.6 else 0))
		end
	end
	if #feet == #photo.entries and #feet > 0 then
		cam.CFrame = ShotFraming.photoCamera(feet, Vector3.new(0, 0, -1), cam.FieldOfView, aspect, 0.4, 3)
	end
	if photo.model then photo.model.Parent = vpf end
	-- the captions: name in gold, the worst trade in white
	local list = Instance.new("Frame")
	list.Name = "Captions"
	list.BackgroundTransparency = 1
	list.Position = UDim2.fromScale(0.03, 0.68)
	list.Size = UDim2.fromScale(0.94, 0.3)
	list.Parent = root
	local n = #photo.entries
	local rows = math.max(math.ceil(n / 2), 1)
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromScale(if n == 1 then 1 else 0.5, 1 / math.max(rows, 2))
	grid.CellPadding = UDim2.fromScale(0, 0)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = list
	for i, e in ipairs(photo.entries) do
		local cell = Instance.new("Frame")
		cell.Name = "Caption" .. i
		cell.LayoutOrder = i
		cell.BackgroundTransparency = 1
		cell.Parent = list
		label(cell, "Name", e.display, 16, GOLD, UDim2.fromScale(0.02, 0), UDim2.fromScale(0.34, 1), Enum.TextXAlignment.Left)
		label(cell, "Worst", e.caption, 16, WHITE, UDim2.fromScale(0.37, 0), UDim2.fromScale(0.62, 1), Enum.TextXAlignment.Left)
	end
	m.Parent = folderIn(workspace, GALLERY)
	return m
end

-- Hang everything taken since the last morning.
function Spectacle:hangPending(): number
	local G = cfg("GROUP_PHOTO")
	local max = math.floor(num(G.MAX_FRAMES, 14))
	local hung = 0
	for _, photo in ipairs(self.pending) do
		if #self.gallery >= max then
			-- the oldest comes down
			local old = table.remove(self.gallery, 1)
			if old and old.frame then old.frame:Destroy() end
			for i, g in ipairs(self.gallery) do
				g.frame:PivotTo(slotCF(i) * CFrame.new(0, 0, 0.04))
			end
		end
		local slot = #self.gallery + 1
		local ok, frame = pcall(self._buildFrame, self, photo, slot)
		if ok and frame then
			photo.frame = frame
			table.insert(self.gallery, photo)
			hung += 1
		else
			warn("[Spectacle] the photo did not hang: " .. tostring(frame))
		end
	end
	table.clear(self.pending)
	if hung > 0 then self:_log("GALLERY:hang", { hung = hung, total = #self.gallery }) end
	return hung
end

function Spectacle:clearGallery()
	for _, g in ipairs(self.gallery) do
		if g.frame then g.frame:Destroy() end
	end
	table.clear(self.gallery)
	for _, p in ipairs(self.pending) do
		if p.model then p.model:Destroy() end
	end
	table.clear(self.pending)
	local f = workspace:FindFirstChild(GALLERY)
	if f then f:ClearAllChildren() end
	local s = ServerStorage:FindFirstChild(STORE)
	if s then s:ClearAllChildren() end
end

-- ═════════════════════════════════════════════════════════════════════
-- the day
-- ═════════════════════════════════════════════════════════════════════
function Spectacle:_clearDay()
	self:_stopPile()
	if self.assemble then self:_endAssemble() end
	self.pileAt = nil
	self.pileDue = nil   -- OCT4 P2
	self.assembleSince = nil
end

function Spectacle:onPhase(phase: string, payload: any)
	local prev = self.phase
	self.phase = phase
	local P = Config.PHASE
	local trading = phase == P.TRADING
	if trading and prev ~= P.TRADING then
		self.dayToken += 1
		self.trading = true
		self.tradingSince = os.clock()
		self.assembleDone = false
		self.assembleSince = nil
		local M = cfg("MONEY_PILE")
		self.pileAt = nil
		self.pileDue = nil   -- OCT4 P2
		if self.rng:NextNumber() < num(M.DAY_CHANCE, 0.45) then
			local w = M.WINDOW or { 0.25, 0.6 }
			local len = num(Config.PHASE_DURATION and Config.PHASE_DURATION.TRADING, 300)
			self.pileAt = os.clock() + self.rng:NextNumber(num(w[1], 0.25), num(w[2], 0.6)) * len
		end
	elseif prev == P.TRADING and not trading then
		-- the bell
		self.trading = false
		self.dayToken += 1
		self:_clearDay()
		local running = self.round == nil or self.round.running == true
		-- the photo is taken on the REAL bell only (TRADING -> SETTLEMENT);
		-- the test harness's bell jumps straight to SHOP and must not move
		-- everybody into the lobby in the middle of somebody else's test
		-- OCT6 OWNER (2026-10-06): only when the run FAILS (the quota missed,
		-- the collapse follows), not at every bell. GROUP_PHOTO.ONLY_ON_FAIL
		-- = false brings back the every-bell photo.
		local failed = payload ~= nil and payload.passed == false
		local wanted = failed or cfg("GROUP_PHOTO").ONLY_ON_FAIL == false
		if running and wanted and phase == P.SETTLEMENT and not self:_quiet() then
			local token = self.dayToken
			task.delay(num(cfg("GROUP_PHOTO").DELAY, 0.8), function()
				if self.dayToken ~= token then return end
				local ok, err = pcall(self.groupPhoto, self, false)
				if not ok then warn("[Spectacle] group photo: " .. tostring(err)) end
			end)
		end
	end
	if phase == P.PREP then
		local day = payload and tonumber(payload.day) or (self.round and self.round.day) or 0
		if (payload and payload.newRun) or day == 1 then
			-- a new run: last run's wall comes down (its pending photo too)
			self:clearGallery()
		else
			self:hangPending()
		end
	elseif phase == P.LOBBY then
		if self.photo then self:_endPhoto() end
		self:clearGallery()
	end
end

function Spectacle:_step()
	if not self.trading then return end
	local now = os.clock()
	if self:_quiet() then return end
	if self.pileAt and now >= self.pileAt then
		-- OCT4 P2: the forklift asks the EventDirector first; refused, it
		-- asks again every RETRY s for at most MAX_DEFER, then stays away
		local d = director()
		local DC = (Config :: any).EVENT_DIRECTOR or {}
		self.pileDue = self.pileDue or self.pileAt
		if d and not d:request("MONEY_PILE") then
			if now - self.pileDue > num(DC.MAX_DEFER, 75) then
				self.pileAt, self.pileDue = nil, nil
			else
				self.pileAt = now + num(DC.RETRY, 2)
			end
		else
			self.pileAt, self.pileDue = nil, nil
			self:moneyPile()
		end
	end
	if self.assembleDone or self.assemble then return end
	local A = cfg("ASSEMBLE")
	if now - self.tradingSince < num(A.NOT_BEFORE, 20) then return end
	local left = if self.round then tonumber(self.round.timeLeft) or math.huge else math.huge
	if left < num(A.NOT_AFTER, 15) then return end
	if now - (self.lastCheck or 0) < 0.5 then return end
	self.lastCheck = now
	local all = self:allInProfit()
	if all then
		self.assembleSince = self.assembleSince or now
		-- OCT4 P2: the shot is an event too; refused (something else on the
		-- floor, a margin call, the quiet end), it keeps waiting for its turn
		local d = if now - self.assembleSince >= num(A.HOLD, 1.5) then director() else nil
		if d and not d:request("ASSEMBLE_SHOT") then
			return
		end
		if now - self.assembleSince >= num(A.HOLD, 1.5) then
			task.spawn(function()
				local ok, err = pcall(self.assembleShot, self, false)
				if not ok then warn("[Spectacle] assemble: " .. tostring(err)) end
			end)
		end
	else
		self.assembleSince = nil
	end
end

function Spectacle:_playerLeaving(plr: Player)
	local rec = self.photo
	if rec then
		for _, e in ipairs(rec.people) do
			if e.name == plr.Name then self:_releasePerson(e) end
		end
	end
	local a = self.assemble
	if a then
		for _, e in ipairs(a.people or {}) do
			if e.name == plr.Name then pcall(giveBack, e) end
		end
	end
end

function Spectacle:start()
	if self.started then return end
	self.started = true
	RunService.Heartbeat:Connect(function()
		local ok, err = pcall(self._step, self)
		if not ok then warn("[Spectacle] step: " .. tostring(err)) end
	end)
	Players.PlayerRemoving:Connect(function(plr) self:_playerLeaving(plr) end)
end

-- ─────────────────────────────────────────────────────────────────────
-- probes (strings) and Studio staging
-- ─────────────────────────────────────────────────────────────────────
function Spectacle:pileReport(): string
	local p = self.pile
	if not p then return "none" end
	local heapN = p.heap and #p.heap:GetChildren() or 0
	local fork = p.forkCF and p.forkCF.Position or Vector3.zero
	local sit = ""
	if p.rig and p.rig.root.Parent then
		local r = p.rig.root.Position
		sit = (" driver=%.2f,%.2f,%.2f"):format(r.X, r.Y, r.Z)
	end
	return ("state=%s bricks=%d placed=%d heap=%d firm=%d open=%d height=%.2f width=%.2f fork=%.1f,%.1f%s load=%d left=%d")
		:format(p.state, p.bricks, p.placed, heapN, math.floor(p.firm), math.floor(p.open), p.height, p.width, fork.X, fork.Z, sit,
			p.loadCount or 0, p.loadLeft or #(p.loadBricks or {}))
end

function Spectacle:assembleReport(): string
	local a = self.assemble or self.lastAssemble
	if not a then return "none" end
	return ("live=%s players=%d figures=%d ties=%d dipped=%s dips=%d done=%s")
		:format(tostring(self.assemble ~= nil), a.players, #a.figures, #a.ties, tostring(a.dipped),
			a.dips and #a.dips or 0, tostring(self.assembleDone))
end

function Spectacle:photoReport(): string
	local r = self.photo or self.lastPhoto
	if not r then return "none" end
	local out = { ("live=%s state=%s people=%d day=%d pending=%d"):format(tostring(self.photo ~= nil), r.state, #r.people, r.day, #self.pending) }
	for _, e in ipairs(r.people) do
		local d = (e.root.Position - e.saved.Position).Magnitude
		table.insert(out, ("%s anchored=%s fromSaved=%.2f released=%s"):format(e.name, tostring(e.root.Anchored), d, tostring(e.released == true)))
	end
	return table.concat(out, " | ")
end

function Spectacle:galleryReport(): string
	local out = { ("frames=%d pending=%d"):format(#self.gallery, #self.pending) }
	for i, g in ipairs(self.gallery) do
		local vpf = g.frame and g.frame:FindFirstChild("Shot", true)
		local figs = 0
		local m = vpf and vpf:FindFirstChildOfClass("Model")
		if m then figs = #m:GetChildren() end
		local caps = {}
		for _, e in ipairs(g.entries) do table.insert(caps, e.display .. ": " .. e.caption) end
		local pos = g.frame and g.frame:GetPivot().Position or Vector3.zero
		table.insert(out, ("#%d day=%d figs=%d at=%.2f,%.2f,%.2f [%s]"):format(i, g.day, figs, pos.X, pos.Y, pos.Z, table.concat(caps, "; ")))
	end
	return table.concat(out, " | ")
end

function Spectacle:devPile(): string
	if not RunService:IsStudio() then return "Studio-only" end
	if self.pile then self:_stopPile() end
	return if self:moneyPile() then self:pileReport() else "refused"
end

function Spectacle:devAssemble(): string
	if not RunService:IsStudio() then return "Studio-only" end
	if self.assemble then self:_endAssemble() end
	return if self:assembleShot(true) then self:assembleReport() else "refused: nobody"
end

function Spectacle:devPhoto(): string
	if not RunService:IsStudio() then return "Studio-only" end
	return if self:groupPhoto(true) then self:photoReport() else "refused"
end

function Spectacle:devHang(): string
	if not RunService:IsStudio() then return "Studio-only" end
	self:hangPending()
	return self:galleryReport()
end

function Spectacle:describe(): string
	return ("Spectacle: pile %s, assemble %s, photo %s, gallery %d, pending %d")
		:format(if self.pile then self.pile.state else "none", if self.assemble then "LIVE" else "off",
			if self.photo then self.photo.state else "off", #self.gallery, #self.pending)
end

return Spectacle
