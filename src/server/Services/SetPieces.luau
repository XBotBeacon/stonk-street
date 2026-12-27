--!strict
--[[
	SetPieces — fortune events you can SEE, not just read.

	Fortune decides what happens to the firm and puts a banner up. This makes
	the room act it out:

	  FORTUNE_SEC_LOBBY   an SEC agent (grey suit, lanyard, clipboard) steps out
	                      of the lift, walks to the middle of the floor, looks
	                      the desks over for ~8s, and leaves.
	  FORTUNE_NOISE_COPS  two officers step out and stand at reception for the
	                      whole trading freeze, then leave when it lifts.
	  TRAMP BROADCAST     the biggest Tramp posts cut the office TV over to a
	                      podium address. The client draws it (Broadcast.client);
	                      this module only decides WHEN, which is the part that
	                      has to be careful — see _considerPost.
	  THE COLOUR SLATE    the cosmetic events (pool party, chimp, goldfish...),
	                      each of which is described where it is built.

	Everything here is cosmetic. Nothing touches Bank, Heat, Trade or a price;
	if this module fails to load, Main carries on without it.

	Design notes that are easy to undo by accident:

	  * NO DING. DESIGN_SYSTEM §6: the elevator ding is the sound of someone
	    getting arrested and must never play for any other reason. The doors
	    still slide for these visitors, silently, borrowed from ArrestStaging,
	    which refuses while an arrest is running — an arrest always wins.
	  * The rigs are server-authored Humanoids walked with MoveTo, so every
	    player sees the same agent in the same place. Walk/idle animations are
	    loaded on the server Animator, which replicates. Every rig goes through
	    ActorCollision: it walks through players and stands on the floor.
	  * "Reception" is a spot, not a desk: the floor has no reception furniture,
	    so it is the patch of floor just inside the lift doors. Measured, below.
	  * A scene the day ends in the middle of is torn down on the bell, not left
	    standing in the shop phase. `dressToken` and `chimpToken` are bumped by
	    the bell and nothing else; every timed step checks the one it captured.

	THE 2026-09-29 REWORK (the owner's review). Andrew played every colour
	scene and reported, among other things: the bathroom "just puts a cone and a
	sign, but the sign doesn't say anything"; the trousers "appear to not do
	anything"; "I don't know what the goldfish is, I click it but don't see what
	happens"; the chimp crossed the screen in two seconds. The common cause is
	the one her design filter already names: a scene nobody can SEE happening is
	not a scene. So every one of them now does something you cannot miss, most
	of them say so on the banner, and the path they take is MEASURED at runtime
	(see "MEASURING THE FLOOR") instead of drawn along one corridor that
	happened to be clear on the day it was surveyed.

	Rigs live in ServerStorage.SetPieces (built in the place, not in src/):
	    SEC_Agent, SET_Officer, INT_Intern, BROADCAST_Set (podium + politician)
	BROADCAST_Set is copied to ReplicatedStorage.SetPieceModels at start so the
	client can put it in a ViewportFrame.

	WIRED BY MAIN AS:
	    local setPieces = SetPieces.new()
	    fortune:onEvent(function(payload) setPieces:onFortune(payload) end)
	    news:onPost(function(record) setPieces:onNewsPost(record) end)
	    setPieces:setDoorHandler(function(open) return arrest:borrowDoors(open) end)
	    setPieces:onPhase(phase, payload)   -- from the phase hook
	    news:onSurfaceChanged(...) -> setPieces:setBathroomShut(not on)
	  optional (merge2/scenes.md):
	    setPieces:setDoorsBusyProvider(function() return stunts.doorsHeld end)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local CollectionService = game:GetService("CollectionService")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Headlines = require(Shared.Headlines)
local ActorCollision = require(Shared.ActorCollision)
local Names = require(Shared.Names)
-- THE RESKIN (2026-10-11, docs/RESKIN_2026-10-11.md): the cooler's bottles
-- are fizzy drinks. Guarded: a missing module is the old colour.
local SafeProps: any = (function()
	local ok, mod = pcall(function() return require(Shared:WaitForChild("SafeProps", 5) :: ModuleScript) end)
	return if ok then mod else nil
end)()
-- 2026-10-04: the owner's sounds (shared/SoundBank, Config.SOUND_USE)
local SoundBank: any = (function()
	local ok, mod = pcall(function() return require(Shared:WaitForChild("SoundBank", 5) :: ModuleScript) end)
	return if ok and mod then mod else nil
end)()
local function sfx(key: string, where: any?, opts: any?): (Sound?, string?)
	if not SoundBank then return nil, nil end
	local ok, s, name = pcall(SoundBank.playUse, key, where, opts)
	if ok then return s, name end
	return nil, nil
end
-- integration pass: server poses held visible on every machine (shared/PoseTag)
local PoseTag: any = (function()
	local m = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PoseTag", 5)
	local ok, mod = pcall(function() return require(m :: ModuleScript) end)
	return if ok and mod then mod else { mark = function() end }
end)()

local SP = (Config :: any).SET_PIECES or {}
local SEC = SP.SEC or {}
local COPS = SP.COPS or {}
local BC = SP.BROADCAST or {}

-- Default R15 animations. Roblox's own, usable by any experience.
local ANIM_WALK = "rbxassetid://507777826"
local ANIM_IDLE = "rbxassetid://507766666"

--[[
	Staging geometry, measured against the placed floor (not tuning, so not in
	Config). Only needs changing if the furniture moves.

	  * The lift door line is z≈47.67, doors centred on x≈0.69. The visitors
	    appear 2.4 studs in front of it — the same STEP_OUT ArrestStaging found
	    is the minimum that keeps a body clear of ELV_Frame.
	  * FLOOR_CENTRE (3, 0) sits between the spawn pad (0, 4) and the bull
	    (x -4.3..-1.2, z -10..-3.4), with a clear line to all four trader
	    stations.
	  * RECEPTION is the open patch just inside the doors. Nothing stands on
	    z 38..44 for x -8..8; the nearest furniture is the framed certificates
	    on the north wall and the trophy shelf at x=14.
]]
local STEP_OUT = 2.4
local FLOOR_CENTRE = Vector3.new(3, 0, 0)
local RECEPTION = { Vector3.new(-2.6, 0, 40.5), Vector3.new(4.0, 0, 40.5) }
local WALK_TIMEOUT = 14   -- per leg; a stuck visitor is snapped on, never left

-- Where an intern is allowed to run. Measured off the placed floor: the open
-- middle, between the trader stations and the lift, clear of the bull. Also
-- the extent of the nav grid (MEASURING THE FLOOR).
local ROAM = {
	min = Vector3.new(-30, 0, -26),
	max = Vector3.new(26, 0, 38),
}

-- How long a banner stays up on the client (Alerts' BANNER_HOLD), plus a
-- little, so ours never lands on top of one that is still being read.
local HOLD = (tonumber((Config :: any).EVENT_BANNER_HOLD) or 4) + 0.5

-- Room colours (DESIGN_SYSTEM §2 PALETTE) and the screens' gold accent.
local NAVY = Color3.fromRGB(38, 50, 74)
local GOLD = Color3.fromRGB(245, 179, 1)
local WHITE = Color3.fromRGB(245, 245, 242)
local INK = Color3.fromRGB(32, 35, 42)
local METAL = Color3.fromRGB(176, 182, 190)

local SetPieces = {}
SetPieces.__index = SetPieces

-- ── small helpers ──────────────────────────────────────────────────

local function num(v: any, default: number): number
	local n = tonumber(v)
	return if n then n else default
end

-- An anchored, inert Part: the default for everything built here. `props`
-- is applied last, so a caller can override any of it.
local function part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	local q: any = p
	for k, v in pairs(props) do
		q[k] = v
	end
	return p
end

-- The biggest fixed TextSize at which `text` fits (w x h) pixels. Measured
-- with TextService rather than left to TextScaled (HANDOFF §2: TextScaled and
-- TextWrapped are coupled and this place's default TextSize is 8).
local function fitText(text: string, font: Enum.Font, maxSize: number, w: number, h: number): number
	local size = math.floor(maxSize)
	while size > 10 do
		local ok, b = pcall(function()
			return TextService:GetTextSize(text, size, font, Vector2.new(10000, 10000))
		end)
		if not ok then
			return math.max(math.floor(math.min(maxSize, h * 0.8)), 10)
		end
		if b.X <= w and b.Y <= h then
			return size
		end
		size -= 2
	end
	return size
end

local function textLabel(parent: Instance, text: string, font: Enum.Font, colour: Color3,
	pos: UDim2, size: UDim2, textSize: number): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	-- TextWrapped first, then TextScaled: the pair is coupled (HANDOFF §2)
	l.TextWrapped = false
	l.TextScaled = false
	l.Font = font
	l.TextSize = textSize
	l.TextColor3 = colour
	l.Text = text
	l.Position = pos
	l.Size = size
	l.Parent = parent
	return l
end

-- Axis-aligned box of `p` in `frame`'s space: (min, max).
local function localBox(frame: CFrame, p: BasePart): (Vector3, Vector3)
	local h = p.Size / 2
	local x0, y0, z0 = math.huge, math.huge, math.huge
	local x1, y1, z1 = -math.huge, -math.huge, -math.huge
	for _, sx in ipairs({ -1, 1 }) do
		for _, sy in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				local c = frame:PointToObjectSpace(p.CFrame * Vector3.new(sx * h.X, sy * h.Y, sz * h.Z))
				x0, y0, z0 = math.min(x0, c.X), math.min(y0, c.Y), math.min(z0, c.Z)
				x1, y1, z1 = math.max(x1, c.X), math.max(y1, c.Y), math.max(z1, c.Z)
			end
		end
	end
	return Vector3.new(x0, y0, z0), Vector3.new(x1, y1, z1)
end

-- The same for every part of a model (or one named part, if it has one).
local function modelBox(frame: CFrame, m: Instance, partName: string?): (Vector3?, Vector3?)
	local named = partName and m:FindFirstChild(partName, true)
	local list: { BasePart } = {}
	if named and named:IsA("BasePart") then
		table.insert(list, named)
	else
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") then table.insert(list, d) end
		end
	end
	if #list == 0 then return nil, nil end
	local mn = Vector3.new(math.huge, math.huge, math.huge)
	local mx = -mn
	for _, p in ipairs(list) do
		local a, b = localBox(frame, p)
		mn = Vector3.new(math.min(mn.X, a.X), math.min(mn.Y, a.Y), math.min(mn.Z, a.Z))
		mx = Vector3.new(math.max(mx.X, b.X), math.max(mx.Y, b.Y), math.max(mx.Z, b.Z))
	end
	return mn, mx
end

-- Turn `from` toward `to` (radians) by at most `step`, the short way round.
local function approachAngle(from: number, to: number, step: number): number
	local d = (to - from + math.pi) % (2 * math.pi) - math.pi
	if math.abs(d) <= step then return to end
	return from + (if d > 0 then step else -step)
end

-- The yaw that makes -Z (a model's front) point along `dir`.
local function yawAlong(dir: Vector3): number
	return math.atan2(-dir.X, -dir.Z)
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- ── what share of Tramp's signals are "big" ─────────────────────────
--[[
	The broadcast must not become a signal detector. News strips the signal
	flag before anything reaches a client (News.luau's one security rule), and
	a TV that only ever cut to the podium for real movers would hand that flag
	straight back: see the broadcast, trade the headline, win.

	So a NOISE post is broadcast with exactly the probability that a SIGNAL
	post is. Measured once from the headline pool: of Tramp's signal posts,
	what fraction clears MIN_MOVE? Noise posts are then broadcast at that same
	rate. P(broadcast | signal) == P(broadcast | noise), so seeing the podium
	tells you nothing about whether the post will move — only that, IF it
	does, it will move a lot. Which is the joke: he is loudest when he has
	nothing to say about half the time.
]]
local function maxMove(effects: any): number
	local m = 0
	if typeof(effects) == "table" then
		for _, f in pairs(effects) do
			if typeof(f) == "number" then m = math.max(m, math.abs(f)) end
		end
	end
	return m
end

local function bigShare(src: string, minMove: number): number
	local pool = Headlines.pool("SIGNAL", src)
	if not pool or #pool == 0 then return 0 end
	local big = 0
	for _, e in ipairs(pool) do
		if maxMove((e :: any).effects) >= minMove then big += 1 end
	end
	return big / #pool
end

function SetPieces.new()
	local self = setmetatable({}, SetPieces)
	self.remote = Remotes.get("SetPiece")
	-- The banner remote. Fortune's announcements go out on it and Alerts
	-- draws them; ours go out the same way so they look exactly the same.
	self.market = Remotes.get("MarketEvent")
	self.rng = (function() local ok, r = pcall(function() return (require(script.Parent:FindFirstChild("EventDirector") :: any) :: any).seeded("SetPieces") end) return if ok and r then r else Random.new() end)() -- 2026-10-05: seeded per service, never constant
	self.folder = ServerStorage:FindFirstChild("SetPieces")
	if not self.folder then
		warn("[SetPieces] ServerStorage.SetPieces missing — no visitors, no broadcasts")
	end

	self.doorHandler = nil :: ((boolean) -> boolean)?
	self.doorsBusyProvider = nil :: (() -> boolean)?
	self.scene = nil :: string?          -- the fortune scene running, if any
	self.sceneToken = 0                  -- bumped to cancel a running scene
	self.actors = {} :: { Model }
	self.trading = false
	-- internsOut, not interns: a field of the same name as a method shadows it
	-- through the metatable, and `self:interns(...)` then tries to call an array.
	-- The same rule names every field below that sits next to a scene method:
	-- `sitter` (not bullSitter), `band` (not chimpBand), `sprinklerAt`...
	self.internsOut = {} :: { Model }
	self.dressing = {} :: { Instance }   -- everything a cosmetic scene put on the floor
	self.dressToken = 0
	self.chimpToken = 0
	self.internToken = 0
	self.liftHolds = 0
	self.liftGen = 0
	self.doorsHeld = false
	self.lastBroadcast = -math.huge
	self.broadcastShare = bigShare(BC.SOURCE or "TRAMP", BC.MIN_MOVE or 0.05)

	-- the banner queue, and what the tests read back
	self.fortuneBusyUntil = 0
	self.bannerBusyUntil = 0
	self.bannerLog = {} :: { any }
	self.fxLog = {} :: { any }

	self.bathroomShut = false
	self.bathroomProps = {} :: { Instance }
	self.chimpRuns = {} :: { any }

	self:_findLift()
	self:_publishBroadcastSet()
	return self
end

function SetPieces:setDoorHandler(fn: (boolean) -> boolean)
	self.doorHandler = fn
end

-- Somebody else's claim on the lift doors (the Stunts waiter, the pen
-- pitchman). Optional: without it, only our own visitors count.
function SetPieces:setDoorsBusyProvider(fn: () -> boolean)
	self.doorsBusyProvider = fn
end

-- For the other door borrowers: true while any of ours is using the lift.
function SetPieces:doorsBusy(): boolean
	return self.scene ~= nil or self.doorsHeld == true
end

function SetPieces:_findLift()
	local map = workspace:FindFirstChild("BrokeStreet_Map")
	local furn = map and map:FindFirstChild("Furnishings")
	local elv = furn and furn:FindFirstChild("ELV_Elevator")
	local l = elv and elv:FindFirstChild("ELV_DoorL", true) :: BasePart?
	local r = elv and elv:FindFirstChild("ELV_DoorR", true) :: BasePart?
	if l and r then
		-- read once at start, while the doors are closed
		local mid = l.Position:Lerp(r.Position, 0.5)
		self.liftOut = Vector3.new(mid.X, 0, mid.Z - STEP_OUT)
		self.liftIn = Vector3.new(mid.X, 0, mid.Z - 0.6)
	else
		warn("[SetPieces] ELV_Elevator doors not found — visitors appear at a fixed spot")
		self.liftOut = Vector3.new(0.69, 0, 45.27)
		self.liftIn = Vector3.new(0.69, 0, 47.0)
	end
end

function SetPieces:_publishBroadcastSet()
	local set = self.folder and self.folder:FindFirstChild("BROADCAST_Set")
	if not set then
		warn("[SetPieces] BROADCAST_Set missing — the TV will not cut over")
		return
	end
	local out = ReplicatedStorage:FindFirstChild("SetPieceModels")
	if not out then
		out = Instance.new("Folder")
		out.Name = "SetPieceModels"
		out.Parent = ReplicatedStorage
	end
	local old = out:FindFirstChild("BROADCAST_Set")
	if old then old:Destroy() end
	set:Clone().Parent = out
end

-- ── rigs ────────────────────────────────────────────────────────────

-- Pivot height above the soles, from the model itself (ArrestStaging found
-- that half the bounding box floats a rig whose pivot is the root part).
local function feetOffset(model: Model): number
	local bbCF, bbSize = model:GetBoundingBox()
	return model:GetPivot().Position.Y - (bbCF.Position.Y - bbSize.Y / 2)
end

local function loadTrack(anim: Animator, id: string, looped: boolean): AnimationTrack?
	local a = Instance.new("Animation")
	a.AnimationId = id
	local ok, track = pcall(function() return anim:LoadAnimation(a) end)
	if not ok then return nil end
	local t = track :: AnimationTrack
	t.Looped = looped
	return t
end

function SetPieces:_spawn(templateName: string, at: Vector3, facing: Vector3): Model?
	local template = self.folder and self.folder:FindFirstChild(templateName)
	-- NpcFactory installs INT_Intern_2 / _3 beside INT_Intern (a different
	-- face each); pick one at random so a swarm is not eight twins.
	if templateName == "INT_Intern" and self.folder then
		local k = self.rng:NextInteger(1, 3)
		local alt = if k > 1 then self.folder:FindFirstChild("INT_Intern_" .. k) else nil
		if alt then template = alt end
	end
	if not template then
		warn("[SetPieces] missing rig " .. templateName)
		return nil
	end
	local m = (template :: Model):Clone()
	-- An intern is an INT_Intern whichever face he got. The clone used to keep
	-- "INT_Intern_3", and everything that finds interns by name (the chair
	-- test, Gerald's soloIntern, the runner's between-test sweep) missed two
	-- in three of them. The face is on an attribute instead.
	m:SetAttribute("Variant", template.Name)
	m.Name = templateName
	local y = feetOffset(m)
	m:PivotTo(CFrame.lookAt(Vector3.new(at.X, y, at.Z), Vector3.new(facing.X, y, facing.Z)))
	-- Every visitor walks through players and stands on the floor. CanCollide
	-- on its own does not hold — the Humanoid re-enables its torso — so this
	-- is a collision group (ActorCollision), set before it enters the world.
	ActorCollision.actor(m)
	m.Parent = workspace

	local root = m:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		-- server-simulated, so every client sees the same walk
		pcall(function() root:SetNetworkOwner(nil) end)
	end

	local hum = m:FindFirstChildOfClass("Humanoid")
	if hum then
		-- A visitor brushing a trader's VehicleSeat sits in it and then cannot
		-- walk (ArrestStaging's officers did exactly that, 2026-09-30). Nobody
		-- sits by accident; the chair thief turns it back on for his one sit.
		hum:SetStateEnabled(Enum.HumanoidStateType.Seated, false)
		local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator")
		animator.Parent = hum
		-- A rig can name its own animations (NpcFactory's R6 rigs do: the
		-- default ids here are R15 and do nothing on an R6 body).
		local walk = loadTrack(animator, m:GetAttribute("WalkAnim") or ANIM_WALK, true)
		local idle = loadTrack(animator, m:GetAttribute("IdleAnim") or ANIM_IDLE, true)
		if idle then idle:Play() end
		hum.Running:Connect(function(speed)
			if not walk or m:GetAttribute("BSSeated") then return end
			if speed > 0.5 then
				if not walk.IsPlaying then walk:Play(0.15) end
				walk:AdjustSpeed(speed / 9)
			elseif walk.IsPlaying then
				walk:Stop(0.2)
			end
		end)
	end

	table.insert(self.actors, m)
	return m
end

function SetPieces:_despawn(m: Model)
	local i = table.find(self.actors, m)
	if i then table.remove(self.actors, i) end
	m:Destroy()
end

--[[
	Walk to `to`; returns when there or after `timeout`, snapping him the rest
	of the way so a blocked path can never hang a scene. `alive()` going false
	(the bell, a cancelled scene) stops him where he is and returns false.
]]
function SetPieces:_walkTo(m: Model, to: Vector3, alive: () -> boolean, timeout: number?, radius: number?): boolean
	local hum = m:FindFirstChildOfClass("Humanoid")
	if not hum or not m.Parent then return false end
	hum:MoveTo(to)
	local deadline = os.clock() + (timeout or WALK_TIMEOUT)
	local r = radius or 1.2
	while m.Parent and alive() do
		local here = m:GetPivot().Position
		if Vector3.new(to.X - here.X, 0, to.Z - here.Z).Magnitude < r then
			return true
		end
		if os.clock() > deadline then
			local y = feetOffset(m)
			m:PivotTo(CFrame.new(to.X, y, to.Z) * m:GetPivot().Rotation)
			return true
		end
		hum:MoveTo(to)   -- MoveTo expires after 8s; keep it alive
		task.wait(0.2)
	end
	return false
end

function SetPieces:_walk(m: Model, to: Vector3, token: number): boolean
	return self:_walkTo(m, to, function() return self.sceneToken == token end)
end

-- Along a planned path (see _plan). pts[1] is where he already is.
function SetPieces:_walkPath(m: Model, pts: { Vector3 }, alive: () -> boolean): boolean
	for i = 2, #pts do
		if not self:_walkTo(m, pts[i], alive, WALK_TIMEOUT, if i == #pts then 0.9 else 1.4) then
			return false
		end
	end
	return alive() and m.Parent ~= nil
end

-- Turn on the spot to face `target`, eased over `time`.
function SetPieces:_face(m: Model, target: Vector3, time: number)
	local hum = m:FindFirstChildOfClass("Humanoid")
	if hum then hum:MoveTo(m:GetPivot().Position) end
	local from = m:GetPivot()
	local pos = from.Position
	local goal = CFrame.lookAt(pos, Vector3.new(target.X, pos.Y, target.Z))
	local steps = math.max(math.floor(time / 0.05), 1)
	for i = 1, steps do
		if not m.Parent then return end
		local a = i / steps
		m:PivotTo(from:Lerp(goal, a * a * (3 - 2 * a)))
		task.wait(0.05)
	end
end

function SetPieces:_doors(open: boolean)
	if self.doorHandler then
		pcall(self.doorHandler, open)
	end
end

--[[
	The lift for the colour scenes (the chimp, the band, the goldfish's intern,
	the intern on the bull). They do not take the single-scene lock — chaos is
	allowed during an SEC visit — so they must never fight a visitor for the
	doors: if a visitor scene or another borrower holds them, the colour scene
	simply walks out of a closed lift. Silent, like everything else here.

	`_liftPulse(hold)` opens now and closes `hold` seconds later, unless some
	other colour scene is still inside its own pulse. The bell bumps liftGen,
	so a pulse from yesterday cannot close today's doors.
]]
function SetPieces:_liftFree(): boolean
	if self.scene ~= nil or not self.doorHandler then return false end
	local busy = self.doorsBusyProvider
	if busy then
		local ok, res = pcall(busy)
		if ok and res then return false end
	end
	return true
end

function SetPieces:_liftPulse(hold: number?)
	if (self.liftHolds or 0) == 0 and not self:_liftFree() then return end
	self.liftHolds = (self.liftHolds or 0) + 1
	self.doorsHeld = true
	self:_doors(true)
	local gen = self.liftGen
	task.delay(hold or 3, function()
		if self.liftGen ~= gen then return end
		self.liftHolds = math.max((self.liftHolds or 1) - 1, 0)
		if self.liftHolds == 0 then
			self.doorsHeld = false
			if self.scene == nil then self:_doors(false) end
		end
	end)
end

-- ── banners and screen effects ─────────────────────────────────────
--[[
	THE BANNER. The owner, on the bathroom: "shut/open have no actual
	notification". So a scene can now put up the same banner a Fortune event
	does — a MarketEvent `land` packet, the exact shape Fortune:_announce
	sends, drawn by Alerts:marketEvent — without Fortune knowing SetPieces
	exists (services never require each other; see Main).

	Alerts has ONE banner slot and a new packet replaces whatever is there. So
	a scene banner waits until the slot is free: until any Fortune banner
	(seen through onFortune, which gets every Fortune payload) and any banner
	of ours has been up for HOLD. A telegraph reserves its land as well — our
	banner landing in the gap between them would be replaced two seconds
	later and never read. `alive()` is checked on the far side of the wait, so
	a banner queued before the bell dies at the bell.

	Every banner is also logged in `bannerLog` for the tests.
]]
function SetPieces:_banner(b: any, alive: (() -> boolean)?, after: number?)
	local payload = {
		phase = "land",
		id = "SETPIECE_" .. tostring(b.id),
		label = b.label,
		text = b.text,
		blurb = b.blurb or "",
		tint = "warn",
		source = "THE FIRM",
		tier = 0,
		hold = HOLD,
		-- identity travels as the username; the text already renders the
		-- display name (shared/Names)
		who = b.who,
	}
	task.spawn(function()
		if after and after > 0 then task.wait(after) end
		local give = os.clock() + 25
		while os.clock() < give do
			local busy = math.max(self.fortuneBusyUntil or 0, self.bannerBusyUntil or 0)
			if os.clock() >= busy then break end
			task.wait(math.max(busy - os.clock(), 0) + 0.05)
		end
		if alive and not alive() then return end
		self.bannerBusyUntil = os.clock() + HOLD + 0.3
		self.market:FireAllClients(payload)
		table.insert(self.bannerLog, { at = os.clock(), id = payload.id, text = payload.text, blurb = payload.blurb })
		if #self.bannerLog > 40 then table.remove(self.bannerLog, 1) end
	end)
end

-- A packet for SetPieceFX (the effects that happen to YOUR screen).
function SetPieces:_fx(p: any)
	self.remote:FireAllClients(p)
	table.insert(self.fxLog, { at = os.clock(), kind = p.kind, p = p })
	if #self.fxLog > 40 then table.remove(self.fxLog, 1) end
end

-- ── scenes ─────────────────────────────────────────────────────────

function SetPieces:_begin(name: string): number?
	if self.scene then return nil end   -- never stack two scenes
	self.sceneToken += 1
	self.scene = name
	return self.sceneToken
end

function SetPieces:_finish(token: number)
	if self.sceneToken ~= token then return end
	self.scene = nil
end

-- Send everybody home at once: the bell rang, or a scene was cancelled.
function SetPieces:_clearStage()
	self.sceneToken += 1
	self.scene = nil
	-- Destroy the carried bowl BEFORE its intern: it is welded to his head and
	-- unanchored, and a bowl whose head has gone falls through the floor.
	local g = self.gerald
	if g and g.bowl and g.bowl.Parent then g.bowl:Destroy() end
	self.gerald = nil
	for i = #self.actors, 1, -1 do
		self.actors[i]:Destroy()
		self.actors[i] = nil
	end
	self:_clearInterns()
	self:_chaosRestore()
	self:_undress()
	self.dressToken = (self.dressToken or 0) + 1   -- cancel pending removals
	self.chimpToken = (self.chimpToken or 0) + 1
	self.sitter = nil
	self.band = nil
	self.flood = nil
	self.sprinklerAt = nil
	if self.restoreTrousers then
		pcall(self.restoreTrousers)
	end
	self.liftGen = (self.liftGen or 0) + 1
	self.liftHolds = 0
	self.doorsHeld = false
	self:_doors(false)
	-- the screen effects end with the day too (a slide, the gravity)
	self:_fx({ kind = "clearFx" })
end

-- Out of the lift: doors open, visitor appears in front of them.
function SetPieces:_arrive(rigs: { string }, token: number, spread: number): { Model }
	self:_doors(true)
	task.wait(1.1)   -- ArrestStaging's DOOR_TIME; they step out as the doors finish
	local out = {}
	if self.sceneToken ~= token then return out end
	for i, name in ipairs(rigs) do
		local dx = (i - (#rigs + 1) / 2) * spread
		local m = self:_spawn(name, self.liftOut + Vector3.new(dx, 0, 0), FLOOR_CENTRE)
		if m then table.insert(out, m) end
	end
	task.delay(1.6, function()
		-- close behind them unless they are already on their way back
		if self.sceneToken == token and self.scene ~= nil and not self.leaving then
			self:_doors(false)
		end
	end)
	return out
end

-- Back into the lift: walk to the doors, doors open, gone, doors close.
function SetPieces:_depart(actors: { Model }, token: number)
	self.leaving = true
	local done = 0
	for i, m in ipairs(actors) do
		task.spawn(function()
			local dx = (i - (#actors + 1) / 2) * 1.6
			self:_walk(m, self.liftOut + Vector3.new(dx, 0, 0), token)
			done += 1
		end)
	end
	local deadline = os.clock() + WALK_TIMEOUT + 1
	while done < #actors and os.clock() < deadline and self.sceneToken == token do
		task.wait(0.2)
	end
	if self.sceneToken ~= token then self.leaving = false return end
	self:_doors(true)
	task.wait(0.9)
	for _, m in ipairs(actors) do
		if m.Parent then
			self:_walk(m, self.liftIn, token)
		end
	end
	task.wait(0.3)
	for _, m in ipairs(actors) do
		if m.Parent then self:_despawn(m) end
	end
	self:_doors(false)
	self.leaving = false
end

-- The SEC agent. Telegraph opens the doors; by the time the banner lands he
-- is halfway across the floor, which is the right amount of dread.
function SetPieces:_secLobby()
	local token = self:_begin("SEC")
	if not token then return end
	task.spawn(function()
		local actors = self:_arrive({ "SEC_Agent" }, token, 0)
		local agent = actors[1]
		if not agent then self:_finish(token) return end
		local hum = agent:FindFirstChildOfClass("Humanoid")
		if hum then hum.WalkSpeed = SEC.WALK_SPEED or 8 end

		self:_walk(agent, FLOOR_CENTRE, token)

		-- Look the desks over, one at a time. Read from the placed stations so
		-- he looks at whatever is actually there.
		local desks = {}
		local furn = workspace:FindFirstChild("BrokeStreet_Map")
		furn = furn and furn:FindFirstChild("Furnishings")
		if furn then
			for _, d in ipairs(furn:GetChildren()) do
				if d:IsA("Model") and d.Name:find("^TraderStation") then
					table.insert(desks, d:GetPivot().Position)
				end
			end
		end
		if #desks == 0 then desks = { Vector3.new(-25, 0, -15), Vector3.new(20, 0, -15) } end

		local stand = SEC.STAND or 8
		local per = stand / #desks
		for _, pos in ipairs(desks) do
			if self.sceneToken ~= token then return end
			self:_face(agent, pos, 0.6)
			task.wait(math.max(per - 0.6, 0.4))
		end
		if self.sceneToken ~= token then return end
		self:_depart(actors, token)
		self:_finish(token)
	end)
end

-- Two officers at reception for the freeze. They arrive on the telegraph and
-- leave on Fortune's "end" beat (the freeze timer running out).
function SetPieces:_copsArrive()
	local token = self:_begin("COPS")
	if not token then return end
	self.copToken = token
	task.spawn(function()
		local actors = self:_arrive({ "SET_Officer", "SET_Officer" }, token, 2.6)
		self.cops = actors
		-- One template, two people: vary the second officer's skin.
		if actors[2] then
			local skin = Color3.fromRGB(226, 178, 138)
			for _, n in ipairs({ "Head", "LeftHand", "RightHand" }) do
				local p = actors[2]:FindFirstChild(n) :: BasePart?
				if p then p.Color = skin end
			end
		end
		for i, m in ipairs(actors) do
			local hum = m:FindFirstChildOfClass("Humanoid")
			if hum then hum.WalkSpeed = COPS.WALK_SPEED or 9 end
			task.spawn(function()
				self:_walk(m, RECEPTION[i] or RECEPTION[1], token)
				if self.sceneToken == token then
					-- stand facing the floor, arms folded in spirit
					self:_face(m, FLOOR_CENTRE, 0.5)
				end
			end)
		end
		-- a failsafe: if the "end" beat never comes, leave anyway
		task.delay((COPS.MAX_STAY or 24), function()
			if self.sceneToken == token then self:_copsLeave() end
		end)
	end)
end

function SetPieces:_copsLeave()
	local token = self.copToken
	if not token or self.sceneToken ~= token or self.scene ~= "COPS" then return end
	self.copToken = nil
	task.spawn(function()
		-- the freeze might end before they finished arriving
		while self.sceneToken == token and not self.cops do task.wait(0.1) end
		if self.sceneToken ~= token then return end
		self:_depart(self.cops or {}, token)
		self.cops = nil
		self:_finish(token)
	end)
end

-- ═══════════════════════════════════════════════════════════════════
-- MEASURING THE FLOOR
--
-- The chimp used to cross one corridor (z = 16) because a sweep had once
-- found it clear. A chimp that ROAMS needs to know where it can go from
-- wherever it is, and so do the interns that now walk somewhere on purpose
-- (to Gerald, to the bull). So the open floor is measured at the moment a
-- scene starts, with the same box queries the tests use:
--
--   * a NODE is a point on a NAV_STEP grid over ROAM with nothing in a box
--     `width` wide and NAV_HEIGHT tall starting NAV_LIFT off the floor, and
--     real floor under it (a ray down). NAV_LIFT is why a rug, a cable or the
--     floor itself is not an obstacle while a desk, a chair or a bin is.
--   * an EDGE between two nodes is a box swept along the segment between
--     them, the same width. Checked lazily and remembered per scene.
--   * _plan(a, b) is A* over that graph, then pulled tight: every waypoint
--     that can be skipped with a clear straight line is.
--
-- What does not count as an obstacle, the same list the tests exclude:
-- players, the stage folder (our own props), the stunt folder, our own rigs,
-- and invisible non-colliding volumes (prompt anchors, trigger zones).
-- Measured per scene rather than once because chairs move.
-- ═══════════════════════════════════════════════════════════════════
local NAV_STEP = 3
local NAV_LIFT = 0.35
local NAV_HEIGHT = 3.6

function SetPieces:_excludeList(): { Instance }
	local list: { Instance } = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then table.insert(list, p.Character) end
	end
	for _, name in ipairs({ "BrokeStreet_Stage", "BrokeStreet_Stunts", "BrokeStreet_Interact" }) do
		local f = workspace:FindFirstChild(name)
		if f then table.insert(list, f) end
	end
	for _, m in ipairs(self.actors) do table.insert(list, m) end
	for _, m in ipairs(self.internsOut or {}) do table.insert(list, m) end
	return list
end

function SetPieces:_overlapParams(): OverlapParams
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = self:_excludeList()
	return params
end

function SetPieces:_rayParams(): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = self:_excludeList()
	return params
end

local function blocks(hit: BasePart): boolean
	if hit:IsA("Terrain") then return false end
	if hit.Transparency >= 1 and not hit.CanCollide then return false end
	return true
end

-- Nothing that counts in this box? `ignore` is one model allowed inside it
-- (the thing being walked up to).
function SetPieces:_boxClear(cf: CFrame, size: Vector3, params: OverlapParams, ignore: Instance?): boolean
	for _, hit in ipairs(workspace:GetPartBoundsInBox(cf, size, params)) do
		if blocks(hit) and not (ignore and hit:IsDescendantOf(ignore)) then
			return false
		end
	end
	return true
end

-- Real floor under (x, z), at floor height? The floor is y = 0.
function SetPieces:_floorUnder(x: number, z: number, rparams: RaycastParams): boolean
	local hit = workspace:Raycast(Vector3.new(x, NAV_LIFT, z), Vector3.new(0, -3, 0), rparams)
	return hit ~= nil and hit.Position.Y > -0.5
end

function SetPieces:_spotClear(p: Vector3, width: number, params: OverlapParams, rparams: RaycastParams): boolean
	local cf = CFrame.new(p.X, NAV_LIFT + NAV_HEIGHT / 2, p.Z)
	if not self:_boxClear(cf, Vector3.new(width, NAV_HEIGHT, width), params) then return false end
	return self:_floorUnder(p.X, p.Z, rparams)
end

-- `bounds` (2026-10-04, L2 / B10): a wider grid than ROAM for a walk that
-- must reach a player wherever they stand (the cuffs: a player in the west
-- office, x -40, is outside ROAM and the officer never found a way to them)
function SetPieces:_nav(width: number, bounds: any?): any
	local params = self:_overlapParams()
	local rparams = self:_rayParams()
	local B = bounds or ROAM
	local nx = math.floor((B.max.X - B.min.X) / NAV_STEP) + 1
	local nz = math.floor((B.max.Z - B.min.Z) / NAV_STEP) + 1
	local nav = {
		width = width, nx = nx, nz = nz, params = params, rparams = rparams,
		pos = {} :: { [number]: Vector3 }, ok = {} :: { [number]: boolean },
		seg = {} :: { [string]: boolean }, count = 0,
	}
	for iz = 0, nz - 1 do
		for ix = 0, nx - 1 do
			local p = Vector3.new(B.min.X + ix * NAV_STEP, 0, B.min.Z + iz * NAV_STEP)
			local k = ix + iz * nx
			nav.pos[k] = p
			if self:_spotClear(p, width, params, rparams) then
				nav.ok[k] = true
				nav.count += 1
			end
		end
	end
	return nav
end

-- A box swept from a to b, `nav.width` wide. It ends exactly at both points
-- (they are checked as spots on their own), so a leg that starts at the lift
-- does not reach back into the lift frame.
function SetPieces:_segClear(nav: any, a: Vector3, b: Vector3, ignore: Instance?): boolean
	local d = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	local len = d.Magnitude
	if len < 0.05 then return true end
	local mid = Vector3.new((a.X + b.X) / 2, NAV_LIFT + NAV_HEIGHT / 2, (a.Z + b.Z) / 2)
	local cf = CFrame.lookAt(mid, mid + d)
	return self:_boxClear(cf, Vector3.new(nav.width, NAV_HEIGHT, len), nav.params, ignore)
end

function SetPieces:_edge(nav: any, a: number, b: number): boolean
	local key = if a < b then (a .. ":" .. b) else (b .. ":" .. a)
	local v = nav.seg[key]
	if v == nil then
		v = self:_segClear(nav, nav.pos[a], nav.pos[b])
		nav.seg[key] = v
	end
	return v
end

-- The clear nodes nearest `p`, nearest first.
function SetPieces:_nearest(nav: any, p: Vector3, limit: number): { number }
	local list = {}
	for k in pairs(nav.ok) do
		local q = nav.pos[k]
		local dx, dz = q.X - p.X, q.Z - p.Z
		table.insert(list, { k = k, d = dx * dx + dz * dz })
	end
	table.sort(list, function(x, y) return x.d < y.d end)
	local out = {}
	for i = 1, math.min(limit, #list) do out[i] = list[i].k end
	return out
end

-- A clear path from `from` to `to` as a list of floor points (from first),
-- or nil. `ignoreTo` may stand at the far end (the bowl's desk, say).
function SetPieces:_plan(nav: any, from: Vector3, to: Vector3, ignoreTo: Instance?): { Vector3 }?
	from, to = flat(from), flat(to)
	if self:_segClear(nav, from, to, ignoreTo) then return { from, to } end
	if nav.count == 0 then return nil end

	local s, t = nil, nil
	for _, k in ipairs(self:_nearest(nav, from, 8)) do
		if self:_segClear(nav, from, nav.pos[k]) then s = k break end
	end
	for _, k in ipairs(self:_nearest(nav, to, 8)) do
		if self:_segClear(nav, nav.pos[k], to, ignoreTo) then t = k break end
	end
	if s == nil or t == nil then return nil end

	local nx, nz = nav.nx, nav.nz
	local function h(a: number): number
		return (nav.pos[a] - nav.pos[t]).Magnitude
	end
	local open = { [s] = true }
	local openCount = 1
	local g = { [s] = 0 }
	local f = { [s] = h(s) }
	local came = {}
	local iter = 0
	while openCount > 0 and iter < 4000 do
		iter += 1
		local cur, best = nil, math.huge
		for k in pairs(open) do
			if f[k] < best then cur, best = k, f[k] end
		end
		if cur == nil or cur == t then break end
		open[cur] = nil
		openCount -= 1
		local cx, cz = cur % nx, math.floor(cur / nx)
		for dz = -1, 1 do
			for dx = -1, 1 do
				if dx ~= 0 or dz ~= 0 then
					local x, z = cx + dx, cz + dz
					if x >= 0 and x < nx and z >= 0 and z < nz then
						local k = x + z * nx
						if nav.ok[k] then
							local step = if dx ~= 0 and dz ~= 0 then NAV_STEP * 1.4142 else NAV_STEP
							local ng = g[cur] + step
							if (g[k] == nil or ng < g[k]) and self:_edge(nav, cur, k) then
								came[k] = cur
								g[k] = ng
								f[k] = ng + h(k)
								if not open[k] then
									open[k] = true
									openCount += 1
								end
							end
						end
					end
				end
			end
		end
	end
	if g[t] == nil then return nil end

	local rev = { to }
	local k = t
	while k ~= nil do
		table.insert(rev, nav.pos[k])
		k = came[k]
	end
	table.insert(rev, from)
	local pts = {}
	for i = #rev, 1, -1 do table.insert(pts, rev[i]) end

	-- pull it tight
	local out = { pts[1] }
	local i = 1
	while i < #pts do
		local j = #pts
		while j > i + 1 and not self:_segClear(nav, pts[i], pts[j], if j == #pts then ignoreTo else nil) do
			j -= 1
		end
		table.insert(out, pts[j])
		i = j
	end
	return out
end

-- Somewhere clear to stand within reach of `target`, with a path to it from
-- `from`. Rings of `radii`, nearest ring first and, round each ring, the side
-- facing `from` first. Returns (path, spot) or nil.
-- ROAM grown to take in `p` (plus `pad`), for _nav's `bounds`; nil (ROAM)
-- when `p` is inside ROAM already
function SetPieces:_roamWith(p: Vector3, pad: number?): any?
	if p.X >= ROAM.min.X and p.X <= ROAM.max.X and p.Z >= ROAM.min.Z and p.Z <= ROAM.max.Z then return nil end
	local k = pad or 8
	return {
		min = Vector3.new(math.min(ROAM.min.X, p.X - k), 0, math.min(ROAM.min.Z, p.Z - k)),
		max = Vector3.new(math.max(ROAM.max.X, p.X + k), 0, math.max(ROAM.max.Z, p.Z + k)),
	}
end

function SetPieces:_standOff(nav: any, from: Vector3, target: Vector3, radii: { number }, maxTries: number?): ({ Vector3 }?, Vector3?)
	local tries = 0
	local limit = maxTries or 6
	for _, r in ipairs(radii) do
		local n = math.max(8, math.floor(2 * math.pi * r / 1.5))
		local offset = self.rng:NextNumber(0, 2 * math.pi)
		local ring = {}
		for i = 0, n - 1 do
			local a = offset + i * 2 * math.pi / n
			local c = Vector3.new(target.X + math.cos(a) * r, 0, target.Z + math.sin(a) * r)
			table.insert(ring, { c = c, d = (c - flat(from)).Magnitude })
		end
		table.sort(ring, function(x, y) return x.d < y.d end)
		for _, e in ipairs(ring) do
			if self:_spotClear(e.c, nav.width, nav.params, nav.rparams) then
				tries += 1
				local path = self:_plan(nav, from, e.c)
				if path then return path, e.c end
				if tries >= limit then return nil, nil end
			end
		end
	end
	return nil, nil
end

-- A random clear node at least `minDist` from `from` (nil if none).
function SetPieces:_randomNode(nav: any, from: Vector3, minDist: number): Vector3?
	local keys = {}
	for k in pairs(nav.ok) do
		if flat(nav.pos[k] - from).Magnitude >= minDist then table.insert(keys, k) end
	end
	if #keys == 0 then return nil end
	return nav.pos[keys[self.rng:NextInteger(1, #keys)]]
end

-- ═══════════════════════════════════════════════════════════════════
-- THE INTERNS
--
-- Owner's note, 2026-09-27: "I told you the story of the little little
-- people walking around just like causing chaos, you didn't add that."
--
-- So: a swarm of knee-high interns, 2.35 studs against a 6.27-stud player,
-- shirt and tie and a head 35% too big, sprinting around the floor getting
-- underfoot and then leaving. They do NOTHING. No Bank, no Heat, no price —
-- they are pure noise, and being pure noise is the entire point. This is a
-- comedy about a trading floor, and a trading floor with nobody running
-- across it is an empty room with charts in it.
--
-- Deliberately not the scene from the film it is riffing on. The office
-- chaos is the funny part; the part where the joke is that small people are
-- objects to be thrown is not, and interns are a target that can take it.
--
-- They differ from the SEC agent and the officers in three ways that matter:
--   * there can be a lot of them, so they are pooled against a hard cap and
--     they never block the single-scene lock the visitors use — chaos is
--     allowed to happen DURING something else.
--   * they wander rather than walking a script, picking a new point every
--     couple of seconds, which is what reads as "causing chaos" rather than
--     "commuting".
--   * they are non-collidable with players. Four people trying to trade
--     while eight interns shove them off their chairs is not funny twice.
-- ═══════════════════════════════════════════════════════════════════

-- ── THE SHORT PEOPLE ───────────────────────────────────────────────
--[[
	Andrew, three times now, most recently 2026-09-27: *"there's no short
	people, I keep telling you… short little Roblox people walking around, and
	causing some chaos, like flipping desks and stuff. Does it do anything? It
	just makes it disruptive."*

	They were built in the interns pass and they have been in the game ever
	since. The reason the floor still read as having none is that they were
	GHOSTS THAT JOGGED: `CanCollide = false` on every part, and `_roamPoint()`
	picked a random spot in a box every 1.6 seconds. They passed through
	everything and they were not going anywhere.

	The chaos was the half that was missing. This is that half.

	WHAT THEY MAY TOUCH, AND WHY ONLY THIS LIST.
	  TRC_Bin          floor level, anchored, owned by nobody. Tipped over.
	  FAN_DeskFan      \
	  CLC_Calculator   | desk dressing, anchored, owned by nobody.
	  MSE_Mouse        | Swept onto the floor.
	  PLT_PottedPlant  / (the two in the far corners; also just dressing)

	And what they may NOT touch, each for a real reason:
	  * CHR_Chair — ChairService turns every chair into a physics VehicleSeat
	    with an AlignOrientation called CHR_Upright holding it level. Tipping
	    one would fight that constraint and either look broken or snap back
	    instantly. Chairs are somebody else's system.
	  * CRT_Monitor / CRT_Screen / KBD_Keyboard — the live terminal. Knocking a
	    player's screen over is taking their controls away, which is the one
	    thing this event must not do.
	  * PHN_DeskPhone — Interactables owns it; it is how you answer a call.
	  * PLAYERS. They stay non-colliding. The original call was right and is
	    worth restating: four people being shoved off their chairs by eight
	    interns is not funny twice.

	The mess is LEFT STANDING for the rest of the day and only tidied on the
	closing bell, in `_clearStage`. An office that is still wrong twenty seconds
	later is funnier than one that snaps back the moment they leave. The chimp
	uses exactly the same list and the same machinery.
]]
local INTERN_CAP = 8          -- hard ceiling, however many times this is asked
local INTERN_SPEED = 19       -- faster than a player: they are LATE
local WANDER_EVERY = 1.6      -- seconds before picking somewhere new to be
local REACH = 4.5             -- how close counts as arrived
local LEG_TIMEOUT = 5         -- an intern that cannot get there gives up

-- name -> what they do to it. `drop` is how far above the floor the prop's
-- pivot has to sit once it is lying down, which is roughly half its smallest
-- horizontal extent; measured per prop rather than guessed.
local CHAOS_ACTS = {
	TRC_Bin         = { act = "tip",   rest = 0.62 },
	PLT_PottedPlant = { act = "tip",   rest = 0.95 },
	FAN_DeskFan     = { act = "sweep", rest = 0.28 },
	CLC_Calculator  = { act = "sweep", rest = 0.14 },
	MSE_Mouse       = { act = "sweep", rest = 0.10 },
}

function SetPieces:_roamPoint(): Vector3
	local r = self.rng
	return Vector3.new(
		r:NextNumber(ROAM.min.X, ROAM.max.X),
		0,
		r:NextNumber(ROAM.min.Z, ROAM.max.Z))
end

--[[
	Find everything the swarm is allowed to disturb, once, and remember where
	it started so the bell can put it all back.

	Scanned lazily rather than in `new()` because the map is dressed after the
	services come up, and a list built too early is empty forever.
]]
function SetPieces:_chaosTargets()
	if self.chaos then return self.chaos end
	self.chaos = {}
	local map = workspace:FindFirstChild("BrokeStreet_Map")
	if not map then return self.chaos end
	for _, d in ipairs(map:GetDescendants()) do
		if d:IsA("Model") then
			local spec = CHAOS_ACTS[d.Name]
			if spec then
				local ok, pivot = pcall(function() return d:GetPivot() end)
				if ok then
					table.insert(self.chaos, {
						model = d, act = spec.act, rest = spec.rest,
						home = pivot, done = false,
					})
				end
			end
		end
	end
	return self.chaos
end

-- An untouched target, or nil if they have already got to all of them.
function SetPieces:_chaosPick()
	local pool = {}
	for _, t in ipairs(self:_chaosTargets()) do
		if not t.done and t.model.Parent then
			table.insert(pool, t)
		end
	end
	if #pool == 0 then return nil end
	return pool[self.rng:NextInteger(1, #pool)]
end

--[[
	Knock one thing over.

	Props are ANCHORED, so this is a CFrame move and not physics — which is
	also what makes it exactly reversible. Lerped over a few frames so it falls
	rather than teleporting.

	`tip`   rotates the prop onto its side about a point lifted to `rest`, so it
	        comes to rest ON the floor instead of half through it.
	`sweep` drops a desk prop off the edge onto the floor beside the desk.
]]
function SetPieces:_chaosDo(t)
	if t.done or not t.model.Parent then return end
	t.done = true

	local r = self.rng
	local yaw = r:NextNumber(0, math.pi * 2)
	local goal
	if t.act == "tip" then
		goal = t.home
			* CFrame.new(0, t.rest, 0)
			* CFrame.fromEulerAnglesXYZ(math.rad(r:NextNumber(78, 94)), 0, 0)
			* CFrame.Angles(0, yaw, 0)
	else
		-- off the desk: out to one side, down to the floor, landed askew
		local p = t.home.Position
		local dx = r:NextNumber(1.6, 2.6) * (if r:NextInteger(0, 1) == 0 then -1 else 1)
		local dz = r:NextNumber(-1.2, 1.2)
		goal = CFrame.new(p.X + dx, t.rest, p.Z + dz)
			* CFrame.Angles(0, yaw, 0)
			* CFrame.fromEulerAnglesXYZ(math.rad(r:NextNumber(60, 100)), 0, 0)
	end

	local from = t.model:GetPivot()
	-- The bell bumps this. An ease still running when the bell restores the
	-- prop used to finish its nine frames and leave it knocked over with
	-- `done = false`, so no later bell ever put it back. A dedicated token,
	-- not sceneToken: an SEC visit bumps that mid-day and would freeze a
	-- knock half-tipped. (Found by the test suite, 2026-09-29.)
	local token = self.chaosToken or 0
	task.spawn(function()
		local STEPS = 9
		for i = 1, STEPS do
			if not t.model.Parent or (self.chaosToken or 0) ~= token then return end
			t.model:PivotTo(from:Lerp(goal, i / STEPS))
			task.wait()
		end
	end)
	self.remote:FireAllClients({ kind = "internChaos", act = t.act })
end

-- The bell. Put the office back exactly as it was.
function SetPieces:_chaosRestore()
	self.chaosToken = (self.chaosToken or 0) + 1
	for _, t in ipairs(self.chaos or {}) do
		if t.done and t.model.Parent then
			t.model:PivotTo(t.home)
		end
		t.done = false
	end
end

--[[
	Let `n` interns loose for `seconds`.

	Safe to call at any time, including on top of a running scene, and safe to
	call again while they are already out — the second call tops the swarm up
	to the cap rather than stacking a second one.

	Each one now alternates between GOING SOMEWHERE (a target it intends to
	knock over) and wandering. A scripted path reads as commuting and a pure
	random walk reads as jogging; the mix is what reads as causing trouble.
]]
function SetPieces:interns(n: number, seconds: number)
	n = math.clamp(math.floor(tonumber(n) or 4), 1, INTERN_CAP)
	seconds = math.clamp(tonumber(seconds) or 10, 2, 40)
	self.internsOut = self.internsOut or {}

	local room = INTERN_CAP - #self.internsOut
	if room <= 0 then return end
	n = math.min(n, room)

	self.internToken = (self.internToken or 0) + 1

	local pizzaGiven = false
	for _ = 1, n do
		local at = self:_roamPoint()
		local m = self:_spawn("INT_Intern", at, at + Vector3.new(0, 0, -1))
		if m then
			table.insert(self.internsOut, m)
			local hum = m:FindFirstChildOfClass("Humanoid")
			if hum then hum.WalkSpeed = INTERN_SPEED + self.rng:NextNumber(-3, 3) end
			-- they get underfoot visually, never physically
			for _, d in ipairs(m:GetDescendants()) do
				if d:IsA("BasePart") then d.CanCollide = false end
			end
			local pizza = (SP.INTERNS or {}).PIZZA and not pizzaGiven
			pizzaGiven = pizzaGiven or pizza
			task.spawn(function()
				-- one of them has brought a pizza. Nobody ordered a pizza.
				if pizza then self:_pizzaFor(m) end
				local until_ = os.clock() + seconds
				while m.Parent and os.clock() < until_ do
					local target = if self.rng:NextNumber() < 0.72 then self:_chaosPick() else nil
					if target and hum then
						local goal = target.home.Position
						hum:MoveTo(Vector3.new(goal.X, 0, goal.Z))
						local give = os.clock() + LEG_TIMEOUT
						local root = m.PrimaryPart
							or m:FindFirstChild("HumanoidRootPart") :: BasePart?
						while m.Parent and os.clock() < give do
							if root and (Vector3.new(root.Position.X, 0, root.Position.Z)
								- Vector3.new(goal.X, 0, goal.Z)).Magnitude <= REACH then
								break
							end
							task.wait(0.15)
						end
						if not m.Parent then break end
						self:_chaosDo(target)
						task.wait(0.35)
					elseif hum then
						hum:MoveTo(self:_roamPoint())
						task.wait(WANDER_EVERY + self.rng:NextNumber(-0.4, 0.6))
					else
						break
					end
				end
				if m.Parent then self:_despawn(m) end
				local k = table.find(self.internsOut, m)
				if k then table.remove(self.internsOut, k) end
			end)
		end
	end
	self.remote:FireAllClients({ kind = "interns", n = n })
end

function SetPieces:_clearInterns()
	for i = #(self.internsOut or {}), 1, -1 do
		local m = self.internsOut[i]
		if m and m.Parent then m:Destroy() end
		table.remove(self.internsOut, i)
	end
end

-- ── DRESSING THE FLOOR ─────────────────────────────────────────────
--[[
	The cosmetic scenes: things that appear, sit there, and go away again.

	These are NOT visitors and they deliberately do not take the single-scene
	lock. The lock exists so two people do not walk out of the lift at once; a
	flamingo does not walk out of anything and there is no reason a pool party
	cannot happen during an SEC visit. Same reasoning that already puts the
	interns outside it.

	Everything placed here is:
	  * cloned from ServerStorage.PropLibrary, or built from plain Parts where
	    no prop exists (water, banana peels, hazard tape, the boxers)
	  * anchored, non-colliding and non-queryable, so nobody can shove the
	    parasol into a desk or get stuck on the lounger — the one exception is
	    the bathroom barrier, which exists to block
	  * parented to one folder, tracked in `self.dressing`, and destroyed on
	    the closing bell by _clearStage -> _undress

	A scene that takes itself down on a timer passes a GROUP to _dress, and
	_undressAfter removes that group and nothing else. (It used to remove ALL
	the dressing, so a pool party ending took the bull's all-day sunglasses and
	a passing chimp down with it.) `dressToken` guards the timed removals: a
	scene still counting down when the bell rings must not reach into the NEXT
	day and delete that day's dressing, which is exactly what a bare task.delay
	would do. Only the bell bumps it.
]]

-- The chimp's old corridor, which a sweep found clear from x -18 to +18.
-- Now only the fallback when the nav grid finds no floor at all.
local CHIMP_FROM = Vector3.new(26, 0, 16)
local CHIMP_TO = Vector3.new(-26, 0, 16)

function SetPieces:_stageFolder(): Folder
	local f = workspace:FindFirstChild("BrokeStreet_Stage")
	if not f then
		f = Instance.new("Folder")
		f.Name = "BrokeStreet_Stage"
		f.Parent = workspace
	end
	return f :: Folder
end

function SetPieces:_track(inst: Instance, group: { Instance }?)
	self.dressing = self.dressing or {}
	table.insert(self.dressing, inst)
	if group then table.insert(group, inst) end
end

function SetPieces:_untrack(inst: Instance)
	local i = table.find(self.dressing, inst)
	if i then table.remove(self.dressing, i) end
end

--[[
	Clone one prop onto the floor. Returns the model, or nil if the library
	does not have it — a missing prop warns once and the rest of the scene
	still plays, because half a pool party is better than a scene that throws.
	`offDay` keeps it out of the day's dressing (the bathroom, which follows
	the newspaper and not the bell).
]]
function SetPieces:_dress(name: string, cf: CFrame, group: { Instance }?, offDay: boolean?): Model?
	local lib = ServerStorage:FindFirstChild("PropLibrary")
	local tpl = lib and lib:FindFirstChild(name)
	if not tpl then
		warn("[SetPieces] PropLibrary." .. name .. " missing — skipped")
		return nil
	end
	local m = tpl:Clone() :: Model
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false   -- nobody gets stuck on the scenery
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	m:PivotTo(cf)
	m.Parent = self:_stageFolder()
	if not offDay then self:_track(m, group) end
	return m
end

function SetPieces:_undress()
	for i = #(self.dressing or {}), 1, -1 do
		local m = self.dressing[i]
		if m and m.Parent then m:Destroy() end
		table.remove(self.dressing, i)
	end
end

-- Take one scene's group down after `seconds`, unless the bell got there
-- first. Anything marked BSKeep (promoted to all-day since) stays.
function SetPieces:_undressAfter(seconds: number, group: { Instance })
	local token = self.dressToken
	task.delay(seconds, function()
		if self.dressToken ~= token then return end
		for _, inst in ipairs(group) do
			if not inst:GetAttribute("BSKeep") then
				if inst.Parent then inst:Destroy() end
				self:_untrack(inst)
			end
		end
	end)
end

--[[
	Where the bull's sunglasses go.

	Derived from BUL_Face — the MeshPart carrying the eyes and nostrils — and
	not from a hand-written offset, so it stays right if the statue is ever
	moved, rescaled or re-imported. The glasses were modelled against measured
	bull geometry (eyes at +/-0.50, brow 1.06 wide); this puts them on the part
	that actually holds those eyes.

	One pair at a time: a second request returns the pair already on. The
	all-day version (BULL_DRESSED) marks them BSKeep, so a pool party that
	lent them its own pair does not take them away when it drains.
]]
function SetPieces:_bullGlasses(group: { Instance }?): Model?
	local worn = self.glasses
	if worn and worn.Parent then return worn end
	local map = workspace:FindFirstChild("BrokeStreet_Map")
	local bull = map and map:FindFirstChild("BUL_BullStatue", true)
	local face = bull and bull:FindFirstChild("BUL_Face", true) :: BasePart?
	if not face then
		warn("[SetPieces] BUL_Face not found — no sunglasses for the bull")
		return nil
	end
	-- A touch proud of the face, along whatever the statue's own forward is
	-- (-Z: the body centre sits at +2.94 in face space). Measured 2026-09-29:
	-- the old -0.30 put the lenses at z = -1.03, floating 0.7 studs in front
	-- of the bull. The eyes are at x = +/-0.50, y ~0.40, and the head's front
	-- at that height is z ~ -0.08, so +0.50 lands the lens back face at -0.16
	-- (clear of the head, not touching) and the arms 0.09 past the back of it.
	local g = self:_dress("SUN_Sunglasses", face.CFrame * CFrame.new(0, 0.06, 0.50), group)
	self.glasses = g
	return g
end

-- ── THE POOL PARTY: THE FLOOR FLOODS ───────────────────────────────
--[[
	Owner, 2026-09-29: instead of one consolidated cluster, "flood the floor".

	The joke is now a sequence you can follow with your eyes, and it happens TO
	the players because the water is slippery:

	  1. water spreads out of the bathroom doorway (x 38..44 on the wall face
	     z 13, measured) — one sheet in the doorway, one growing out onto the
	     office floor over GROW seconds
	  2. drips lead from it out across the floor toward the first puddle
	  3. 4-6 puddles across the floor, each with ONE pool item standing in it
	     (the six existing PropLibrary props) and the bull in sunglasses
	  4. anyone standing in the water slides — SetPieceFX runs the wet-floor
	     inertia only while your root is over a part tagged BS_Water

	WATER. Glass, Transparency 0.4, a flat pale blue, WATER_THICK thick with
	its bottom WATER_BOTTOM above the floor so it never z-fights the floor.
	Non-colliding and non-queryable like all dressing: you walk IN it.

	EVERY SPOT IS BOX-QUERIED before anything is put there (_floorClear:
	nothing in the footprint from just above the floor to above desk height,
	and real floor under it), so a puddle never runs under a desk, the bull,
	the spawn pad or a chair. The sheet out of the doorway tries its biggest
	footprint first and shrinks until it fits. A pool item goes in its puddle
	only if its own bounding box is clear too; otherwise the puddle stays
	empty rather than the parasol standing in a desk.
]]
local WATER_TAG = "BS_Water"
local WATER_COLOUR = Color3.fromRGB(96, 170, 218)
local WATER_BOTTOM = 0.05
local WATER_THICK = 0.12
local FLOOR_QUERY = 3.4       -- how tall a footprint query reaches
local DOORWAY = { x0 = 38, x1 = 44, face = 13, x = 41 }
local BATHROOM_BOX = { x0 = 26, x1 = 55, z0 = 13, z1 = 48 }
local POOL_ITEMS = { "UMB_Parasol", "LNG_Lounger", "FLM_Flamingo", "RNG_RingFloat", "BAL_BeachBall", "COO_Cooler" }
-- Puddles are thrown across the open middle (ROAM) and the stretch of floor
-- in front of the bathroom, which is office floor too (the doorway opens
-- onto it) but east of ROAM.
local PUDDLE_ZONES = {
	{ x0 = -30, x1 = 26, z0 = -26, z1 = 38 },
	{ x0 = 28, x1 = 46, z0 = -4, z1 = 11 },
}

-- A footprint of floor with nothing standing on it: from just above the
-- floor (so the floor itself is not an obstacle) to above desk height, plus
-- real floor under the centre and the corners.
function SetPieces:_floorClear(cx: number, cz: number, sx: number, sz: number, params: OverlapParams, rparams: RaycastParams): boolean
	local cf = CFrame.new(cx, WATER_BOTTOM + 0.01 + FLOOR_QUERY / 2, cz)
	if not self:_boxClear(cf, Vector3.new(sx, FLOOR_QUERY, sz), params) then return false end
	for _, o in ipairs({ { 0, 0 }, { -0.45, -0.45 }, { 0.45, -0.45 }, { -0.45, 0.45 }, { 0.45, 0.45 } }) do
		if not self:_floorUnder(cx + o[1] * sx, cz + o[2] * sz, rparams) then return false end
	end
	return true
end

function SetPieces:_water(name: string, cf: CFrame, size: Vector3, disc: boolean, group: { Instance }): Part
	local p = part({
		Name = name, Size = size, CFrame = cf, Color = WATER_COLOUR,
		Material = Enum.Material.Glass, Transparency = 0.4, Reflectance = 0.08,
	})
	if disc then p.Shape = Enum.PartType.Cylinder end
	CollectionService:AddTag(p, WATER_TAG)
	p.Parent = self:_stageFolder()
	self:_track(p, group)
	return p
end

-- A disc of water: a Cylinder lying on its side, axis vertical.
local function discCF(x: number, z: number): CFrame
	return CFrame.new(x, WATER_BOTTOM + WATER_THICK / 2, z) * CFrame.Angles(0, 0, math.pi / 2)
end

-- Does prop `m`'s own box fit where it stands? (bottom on the floor.)
function SetPieces:_propFits(m: Model, params: OverlapParams): boolean
	local cf, size = m:GetBoundingBox()
	local bottom = cf.Position.Y - size.Y / 2
	local lift = math.max(WATER_BOTTOM + 0.01 - bottom, 0)
	local h = math.max(size.Y - lift - 0.06, 0.1)
	local probe = cf * CFrame.new(0, lift / 2 + 0.03, 0)
	return self:_boxClear(probe, Vector3.new(math.max(size.X - 0.12, 0.1), h, math.max(size.Z - 0.12, 0.1)), params)
end

function SetPieces:poolParty(seconds: number?)
	local POOL = SP.POOL or {}
	local secs = seconds or num(POOL.SECONDS, 30)
	local grow = math.min(num(POOL.GROW, 4), secs * 0.5)
	local group: { Instance } = {}
	local params = self:_overlapParams()
	local rparams = self:_rayParams()
	local flood = { parts = {} :: { Part }, puddles = {} :: { any }, props = {} :: { Model }, done = false }
	self.flood = flood

	-- 1. out of the doorway: the biggest sheet that fits, then smaller
	local sheet: { w: number, l: number }? = nil
	for _, s in ipairs({ { 9, 7 }, { 8, 6 }, { 7, 5 }, { 6, 4 }, { 6, 2.6 }, { 5.4, 1.6 } }) do
		if self:_floorClear(DOORWAY.x, DOORWAY.face - s[2] / 2 - 0.02, s[1], s[2], params, rparams) then
			sheet = { w = s[1], l = s[2] }
			break
		end
	end
	-- and a sheet in the doorway itself, back into the room it came from
	local inside: number? = nil
	for _, l in ipairs({ 5, 3.5, 2.1 }) do
		if self:_floorClear(DOORWAY.x, DOORWAY.face + l / 2 + 0.02, (DOORWAY.x1 - DOORWAY.x0) - 0.3, l, params, rparams) then
			inside = l
			break
		end
	end

	local outPart: Part? = nil
	if sheet then
		outPart = self:_water("WTR_Flood", CFrame.new(DOORWAY.x, WATER_BOTTOM + WATER_THICK / 2, DOORWAY.face - 0.25),
			Vector3.new(math.min(sheet.w, 5.4), WATER_THICK, 0.5), false, group)
		table.insert(flood.parts, outPart :: Part)
	end
	if inside then
		local p = self:_water("WTR_Doorway",
			CFrame.new(DOORWAY.x, WATER_BOTTOM + WATER_THICK / 2, DOORWAY.face + inside / 2 + 0.02),
			Vector3.new((DOORWAY.x1 - DOORWAY.x0) - 0.3, WATER_THICK, inside), false, group)
		table.insert(flood.parts, p)
	end

	-- 3. the puddles, chosen now (so the drips know where they are going)
	local want = self.rng:NextInteger(4, 6)
	local items = table.clone(POOL_ITEMS)
	for i = #items, 2, -1 do
		local j = self.rng:NextInteger(1, i)
		items[i], items[j] = items[j], items[i]
	end
	local sheetFront = if sheet then DOORWAY.face - sheet.l else DOORWAY.face
	local function farFromSheet(x: number, z: number, r: number): boolean
		if not sheet then return true end
		local hx, hl = sheet.w / 2 + r + 1, sheet.l / 2 + r + 1
		return math.abs(x - DOORWAY.x) > hx or math.abs(z - (DOORWAY.face - sheet.l / 2)) > hl
	end
	local tries = 0
	while #flood.puddles < want and tries < 120 do
		tries += 1
		local zone = PUDDLE_ZONES[self.rng:NextInteger(1, #PUDDLE_ZONES)]
		local d = self.rng:NextNumber(5, 8.5)
		local x = self.rng:NextNumber(zone.x0, zone.x1)
		local z = self.rng:NextNumber(zone.z0, zone.z1)
		local inBathroom = x > BATHROOM_BOX.x0 and x < BATHROOM_BOX.x1 and z > BATHROOM_BOX.z0 and z < BATHROOM_BOX.z1
		local ok = not inBathroom and farFromSheet(x, z, d / 2)
		if ok then
			for _, q in ipairs(flood.puddles) do
				if flat(q.at - Vector3.new(x, 0, z)).Magnitude < q.d / 2 + d / 2 + 1.5 then ok = false break end
			end
		end
		if ok and self:_floorClear(x, z, d, d, params, rparams) then
			local at = Vector3.new(x, 0, z)
			local rec = { at = at, d = d, prop = nil :: Model?, part = nil :: Part? }
			-- a pool item in it, if one fits standing there
			for idx = #items, 1, -1 do
				local name = items[idx]
				local placed = nil
				for turn = 0, 3 do
					local m = self:_dress(name, CFrame.new(at) * CFrame.Angles(0, self.rng:NextNumber(0, 2 * math.pi) + turn * math.pi / 2, 0), group)
					if not m then break end
					if self:_propFits(m, params) then
						placed = m
						break
					end
					m:Destroy()
					self:_untrack(m)
					local gi = table.find(group, m)
					if gi then table.remove(group, gi) end
				end
				if placed then
					if SafeProps then SafeProps.apply(placed) end   -- THE RESKIN: soda, not beer
					rec.prop = placed
					table.insert(flood.props, placed)
					table.remove(items, idx)
					break
				end
			end
			table.insert(flood.puddles, rec)
		end
	end

	-- the bull in sunglasses, as before
	self:_bullGlasses(group)
	self:_fx({ kind = "flood", seconds = secs })
	self:_undressAfter(secs, group)
	-- and the guests, out of the lift
	do
		local tok, drain = self.dressToken, os.clock() + secs - 0.1
		task.spawn(function() self:_poolGuests(flood, drain, tok) end)
	end

	-- the spreading, the drips and the puddles, over `grow` seconds. Nothing
	-- is added once the drain is due: a part made after the group was taken
	-- down would be left on the floor until the bell.
	local token = self.dressToken
	local drainAt = os.clock() + secs - 0.1
	task.spawn(function()
		local alive = function()
			return self.dressToken == token and self.flood == flood and os.clock() < drainAt
		end
		local t0 = os.clock()
		local startW = if outPart then outPart.Size.X else 0
		while outPart and sheet and alive() do
			local a = math.min((os.clock() - t0) / grow, 1)
			local e = 1 - (1 - a) * (1 - a)
			local w = startW + (sheet.w - startW) * e
			local l = 0.5 + (sheet.l - 0.5) * e
			outPart.Size = Vector3.new(w, WATER_THICK, l)
			outPart.CFrame = CFrame.new(DOORWAY.x, WATER_BOTTOM + WATER_THICK / 2, DOORWAY.face - l / 2 - 0.02)
			if a >= 1 then break end
			task.wait()
		end
		if not alive() then return end

		-- 2. drips from the front of the sheet toward the nearest puddle
		local from = Vector3.new(DOORWAY.x, 0, sheetFront - 0.6)
		local goal = FLOOR_CENTRE
		local best = math.huge
		for _, q in ipairs(flood.puddles) do
			local dd = flat(q.at - from).Magnitude
			if dd < best then best, goal = dd, q.at end
		end
		local dir = flat(goal - from)
		local len = dir.Magnitude
		if len > 1 then
			dir = dir / len
			local side = Vector3.new(-dir.Z, 0, dir.X)
			local s = 1.2
			local count = 0
			while s < len and count < 12 and alive() do
				local dd = self.rng:NextNumber(0.7, 1.6)
				local p = from + dir * s + side * self.rng:NextNumber(-0.7, 0.7)
				local inPuddle = false
				for _, q in ipairs(flood.puddles) do
					if flat(q.at - p).Magnitude < q.d / 2 + dd / 2 + 0.2 then inPuddle = true break end
				end
				if inPuddle then break end
				if self:_floorClear(p.X, p.Z, dd, dd, params, rparams) then
					local drip = self:_water("WTR_Drip",
						CFrame.new(p.X, WATER_BOTTOM + WATER_THICK * 0.35, p.Z) * CFrame.Angles(0, 0, math.pi / 2),
						Vector3.new(WATER_THICK * 0.7, dd, dd), true, group)
					table.insert(flood.parts, drip)
					count += 1
				end
				s += self.rng:NextNumber(1.8, 2.8)
				task.wait(0.12)
			end
		end

		-- the puddles fill, one after another
		for _, q in ipairs(flood.puddles) do
			if not alive() then return end
			local p = self:_water("WTR_Puddle", discCF(q.at.X, q.at.Z), Vector3.new(WATER_THICK, q.d * 0.3, q.d * 0.3), true, group)
			q.part = p
			table.insert(flood.parts, p)
			task.spawn(function()
				local s0 = os.clock()
				while p.Parent and alive() do
					local a = math.min((os.clock() - s0) / 1.2, 1)
					local dd = q.d * (0.3 + 0.7 * (1 - (1 - a) * (1 - a)))
					p.Size = Vector3.new(WATER_THICK, dd, dd)
					if a >= 1 then break end
					task.wait()
				end
			end)
			task.wait(0.25)
		end
		task.wait(1.3)
		if alive() then flood.done = true end
	end)
end

-- Sunglasses only, and they stay until the bell. Nothing ever refers to them.
function SetPieces:bullDressed()
	local g = self:_bullGlasses()
	if g then g:SetAttribute("BSKeep", true) end
end

-- ── THE CHIMP ──────────────────────────────────────────────────────
--[[
	It GLIDES. It is on rollerblades, so it is built as one rigid pose and
	moved as a rigid body rather than walked by a Humanoid — a walk cycle on a
	skater is wrong twice over and would fight the skates. See chimp.py.

	The owner, 2026-09-29: it crossed the screen in two seconds and was gone
	before anyone had turned round. So now it comes out of the lift and ROAMS
	the floor for ROAM_SECONDS the way the interns do: it glides to one of the
	intern's chaos targets, knocks it over with the same reversible
	_chaosDo/_chaosRestore machinery (and the same chaos token), glides to the
	next, and drops BANANA PEELS as it goes. The peels stay until the bell.
	Then it glides back into the lift.

	Its path is planned on the measured floor (_plan), CHIMP_WIDTH wide — wide
	enough for the chimp turning corners with its arms out — so it never
	glides through a desk. The glide itself is a straight-line lerp along the
	planned legs at ROAM_SPEED, with the heading eased toward each new leg
	and a little side-to-side sway: a skater, not a cursor.

	`back` is the callback (CHIMP_BACK): identical, except it is wearing a tie.
	Nobody comments on the tie.
]]
-- The chimp is 2.77 x 2.34 studs (measured, CHM_Chimp). Turning a corner it
-- eases its heading over TURN_RATE while already on the new leg, so mid-turn
-- its box is diagonal to the corridor: a corner reaches 1.81 studs from its
-- centre. At 3.0 wide (half 1.5) that poked 0.31 into TraderStation_4's desk
-- on one route (2026-09-30). 3.8 is the turning circle plus 0.09 each side;
-- measured, it costs 2 of 329 floor nodes and none of the 12 reachable targets.
local CHIMP_WIDTH = 3.8
local TURN_RATE = 5            -- radians per second a glide can turn
-- (TIE_OFFSET is gone: 2.55 up put the tie's BOTTOM at chest height, so it
-- ran up over the chimp's face — the "red stripe down its head and chest" of
-- the owner's playtest, image 1, 2026-10-03. The tie is now placed on the
-- measured chest by _chimpSuit.)

--[[
	THE LITTLE SUIT (W4, 2026-10-03 playtest: "make it read as a chimp in a
	little suit"). Every visit, the chimp wears a navy jacket: its own torso
	and arm meshes, cloned a touch bigger and dyed — so the suit has exactly
	the chimp's shape and the hands and face stay fur — and a white shirt
	front under the chin. The callback (CHIMP_BACK) adds the tie, laid on
	the jacket's measured chest: the knot just under the chin, the blade
	down the chest following its slope. Nobody comments on the tie.
	Parts / cloned meshes for now — Blender TODO (a proper suited chimp).
]]
local SUIT_NAVY = Color3.fromRGB(26, 36, 62)
local SHIRT_WHITE = Color3.fromRGB(242, 242, 238)
local SUIT_GROW = 1.05

--[[
	Batch 14 (2026-10-05): the suit as one Blender model (CSU_ChimpSuit,
	batch15.py), built from chimp.py's own torso and arms pushed out along
	their normals — jacket, sleeves, shirt V, satin lapels, cuffs, buttons.
	CSU_TorsoRef sits on the template's CHM_Torso centre; it goes on this
	chimp's CHM_Torso, scaled by the torso's size. The parts take the names
	the rest of this (and the tests) know: CHM_SuitJacket / CHM_SuitSleeves /
	CHM_SuitShirt. Returns false (the cloned meshes below are the fallback)
	if there is no mesh or no torso.
]]
local CSU_TORSO_MAG = 2.5802   -- CHM_Torso's bounds diagonal in chimp.py
local function meshChimpSuit(m: Model, out: any): boolean
	local ok, PropMesh = pcall(function()
		return require(Shared:WaitForChild("PropMesh", 2) :: ModuleScript)
	end)
	if not ok or not PropMesh or not PropMesh.has("CSU_ChimpSuit") then return false end
	local torso = m:FindFirstChild("CHM_Torso", true)
	if not (torso and torso:IsA("BasePart")) then return false end
	local suit = PropMesh.clone("CSU_ChimpSuit", "CSU_TorsoRef", Vector3.zero)
	if not suit then return false end
	local refPart = suit:FindFirstChild("CSU_TorsoRef", true)
	if refPart then refPart:Destroy() end
	local k = torso.Size.Magnitude / CSU_TORSO_MAG
	if math.abs(k - 1) > 0.01 then PropMesh.scale(suit, k) end
	suit:PivotTo(CFrame.new(torso.Position) * m:GetPivot().Rotation)
	suit.Name = "CHM_SuitMesh"
	local rename = { CSU_Jacket = "CHM_SuitJacket", CSU_Sleeves = "CHM_SuitSleeves", CSU_Shirt = "CHM_SuitShirt" }
	for _, p in ipairs(PropMesh.parts(suit)) do
		p.Anchored = torso.Anchored
		p.Material = if p.Name == "CSU_Buttons" then Enum.Material.Metal else Enum.Material.Fabric
		if p.Name == "CSU_Jacket" or p.Name == "CSU_Sleeves" then p.Color = SUIT_NAVY end
		local nm = rename[p.Name]
		if nm then
			p.Name = nm
			out[nm] = p
		end
		table.insert(out.parts, p)
	end
	if not torso.Anchored then
		PropMesh.weld(suit, torso)
	end
	suit.Parent = torso.Parent
	out.mesh = suit
	return out.CHM_SuitJacket ~= nil
end

function SetPieces:_chimpSuit(m: Model, wantTie: boolean, group: { Instance }): any
	local pv = m:GetPivot()
	local out = { parts = {} }
	local meshed = false
	do
		local okM, res = pcall(meshChimpSuit, m, out)
		meshed = okM and res == true
		if not meshed and out.mesh then
			out.mesh:Destroy()
			out = { parts = {} }
		end
	end
	for _, pair in ipairs(if meshed then {} else { { "CHM_Torso", "CHM_SuitJacket" }, { "CHM_Arms", "CHM_SuitSleeves" } }) do
		local src = m:FindFirstChild(pair[1], true)
		if src and src:IsA("MeshPart") then
			local c = src:Clone()
			c:ClearAllChildren()
			c.Name = pair[2]
			c.Size = src.Size * SUIT_GROW
			c.CFrame = src.CFrame
			c.Color = SUIT_NAVY
			c.Material = Enum.Material.Fabric
			c.Parent = src.Parent
			table.insert(out.parts, c)
			out[pair[2]] = c
		end
	end
	-- P3 (2026-10-04, "the one going on his back is weird — maybe he has a
	-- disease"): measured from behind with a ray grid, the jacket's back was
	-- mottled with fur. Two causes: (1) CHM_Tufts, the back-hair mesh, sits
	-- at z 0.40..0.83 behind a jacket that ends at 0.72, so 58 of the back
	-- rays hit brown tufts poking through the navy in patches; (2) the
	-- sleeves are the arm mesh grown 1.05x about ITS centre, which pushes
	-- each arm's inner face outward, so a brown strip of arm (46 back rays,
	-- 62 front) showed between sleeve and jacket. The tufts are hidden under
	-- the jacket while he wears it, and a second sleeve shell, narrower in X
	-- (0.985) but grown in Y/Z, covers the inner faces. Measured after: 0
	-- fur rays from the back, front, sides or above-behind.
	local tufts = m:FindFirstChild("CHM_Tufts", true)
	if tufts and tufts:IsA("BasePart") then
		tufts.Transparency = 1
		out.hiddenTufts = tufts
	end
	local arms = m:FindFirstChild("CHM_Arms", true)
	if arms and arms:IsA("MeshPart") and out.CHM_SuitSleeves and not meshed then
		local c = arms:Clone()
		c:ClearAllChildren()
		c.Name = "CHM_SuitSleevesIn"
		c.Size = arms.Size * Vector3.new(0.985, SUIT_GROW, SUIT_GROW)
		c.CFrame = arms.CFrame
		c.Color = SUIT_NAVY
		c.Material = Enum.Material.Fabric
		c.Parent = arms.Parent
		table.insert(out.parts, c)
		out.CHM_SuitSleevesIn = c
	end
	local jacket = out.CHM_SuitJacket :: BasePart?
	local face = m:FindFirstChild("CHM_Face", true) :: BasePart?
	if not jacket then return out end

	-- the chest, measured: rays from in front onto the jacket only
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { jacket }
	local was = jacket.CanQuery
	jacket.CanQuery = true
	local function chestAt(y: number): Vector3?
		local r = workspace:Raycast((pv * CFrame.new(0, y, -8)).Position, -pv.LookVector * 16, params)
		return r and pv:PointToObjectSpace(r.Position) or nil
	end
	local jMn, jMx = modelBox(pv, m, "CHM_SuitJacket")
	local chin = jMx.Y
	if face then
		local fMn = modelBox(pv, m, "CHM_Face")
		if fMn then chin = math.min(chin, fMn.Y) end
	end
	local tall = jMx.Y - jMn.Y
	local knotY = chin - 0.06
	local tieLen = math.clamp(tall * 0.5, 0.5, 1.1)
	local top, bottom = chestAt(knotY), chestAt(knotY - tieLen)
	-- walk down until the ray finds the chest (a hunched chimp's neck is deep)
	local tries = 0
	while (not top) and tries < 6 do
		knotY -= 0.08
		tries += 1
		top = chestAt(knotY)
	end
	bottom = chestAt(knotY - tieLen)
	-- the chest bulges between the two: sample it so the tie lies ON it
	local mids = {}
	for k = 1, 5 do
		local p = chestAt(knotY - tieLen * k / 6)
		if p then table.insert(mids, p) end
	end
	jacket.CanQuery = was
	if not top or not bottom then return out end
	out.chestTop, out.chestBottom = top, bottom

	local up = (top - bottom).Unit
	local right = Vector3.xAxis
	local fwd = up:Cross(right)   -- toward the chest's front (-Z-ish)
	if fwd.Z > 0 then fwd = -fwd end
	local bulge = 0
	for _, p in ipairs(mids) do
		local d = p - bottom
		bulge = math.max(bulge, (d - up * d:Dot(up)):Dot(fwd))
	end
	out.bulge = bulge

	-- the shirt: a white diamond under the chin, its lower point at the knot
	if not meshed then
		local sh = 0.34
		local shirt = part({ Name = "CHM_SuitShirt", Size = Vector3.new(sh, sh, 0.03), Color = SHIRT_WHITE })
		shirt.Material = Enum.Material.Fabric
		local shirtAt = top + up * (sh * 0.35) + fwd * 0.015
		shirt.CFrame = pv * CFrame.fromMatrix(shirtAt, right, up) * CFrame.Angles(0, 0, math.rad(45))
		shirt.Parent = m
		table.insert(out.parts, shirt)
	end

	if wantTie then
		local tie = self:_dress("TIE_Tie", pv, group)
		if tie then
			local _, tsize = tie:GetBoundingBox()
			local len = (top - bottom).Magnitude + 0.12
			tie:ScaleTo(math.clamp(len / tsize.Y, 0.3, 1.2))
			-- the template's pivot is the bottom of the blade
			local at = bottom - up * 0.06 + fwd * (0.07 + bulge)
			local rel = CFrame.fromMatrix(at, right, up)
			tie:PivotTo(pv * rel)
			out.tie, out.tieRel = tie, rel
		end
	end
	return out
end
local PEEL_YELLOW = Color3.fromRGB(236, 200, 64)
local PEEL_BROWN = Color3.fromRGB(96, 70, 40)

--[[
	Glide `m` along `pts` at `speed`. `extras` are props riding with it at a
	fixed offset ({ model, CFrame }). `onFrame(cf, moved)` after each step.
	Returns false if `alive()` went false on the way.
]]
function SetPieces:_glide(m: Model, pts: { Vector3 }, speed: number, alive: () -> boolean,
	extras: { any }?, onFrame: ((CFrame, number) -> ())?): boolean
	local look = m:GetPivot().LookVector
	local yaw = yawAlong(look)
	for i = 1, #pts - 1 do
		local a, b = flat(pts[i]), flat(pts[i + 1])
		local seg = b - a
		local len = seg.Magnitude
		if len > 0.01 then
			local dir = seg / len
			local want = yawAlong(dir)
			local s = 0
			while s < len do
				local dt = task.wait()
				if not alive() or not m.Parent then return false end
				local step = math.min(speed * dt, len - s)
				s += step
				yaw = approachAngle(yaw, want, TURN_RATE * dt)
				local p = a + dir * s
				local sway = math.sin(os.clock() * 4.2) * 0.05
				local cf = CFrame.new(p.X, 0, p.Z) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(0, 0, sway)
				m:PivotTo(cf)
				for _, e in ipairs(extras or {}) do
					if e[1].Parent then e[1]:PivotTo(cf * e[2]) end
				end
				if onFrame then onFrame(cf, step) end
			end
		end
	end
	return true
end

--[[
	A banana peel: a pale middle, a stem, and three flaps splayed out, each in
	two pieces so the end curls up. Plain Parts, anchored, inert, about 2
	studs across. It lies where the chimp was a moment ago.
]]
function SetPieces:_peel(at: Vector3, yaw: number): Model?
	local params = self:_overlapParams()
	-- the same "just above the floor" the water uses, so a rug is not a wall
	if not self:_boxClear(CFrame.new(at.X, WATER_BOTTOM + 0.01 + 0.14, at.Z), Vector3.new(1.8, 0.28, 1.8), params) then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = "BAN_Peel"
	local base = CFrame.new(at.X, 0, at.Z) * CFrame.Angles(0, yaw, 0)
	part({ Name = "BAN_Middle", Size = Vector3.new(0.42, 0.16, 0.42), CFrame = base * CFrame.new(0, 0.08, 0),
		Color = PEEL_YELLOW }).Parent = model
	part({ Name = "BAN_Stem", Size = Vector3.new(0.12, 0.12, 0.34),
		CFrame = base * CFrame.new(0, 0.2, 0.05) * CFrame.Angles(math.rad(-35), 0, 0), Color = PEEL_BROWN }).Parent = model
	for i = 0, 2 do
		local arm = base * CFrame.Angles(0, i * 2 * math.pi / 3 + self.rng:NextNumber(-0.25, 0.25), 0)
		part({ Name = "BAN_Flap", Size = Vector3.new(0.34, 0.06, 0.62), CFrame = arm * CFrame.new(0, 0.04, -0.45),
			Color = PEEL_YELLOW }).Parent = model
		local curl = arm * CFrame.new(0, 0.04, -0.76) * CFrame.Angles(math.rad(28), 0, 0)
		part({ Name = "BAN_Curl", Size = Vector3.new(0.28, 0.06, 0.42), CFrame = curl * CFrame.new(0, 0, -0.2),
			Color = PEEL_YELLOW }).Parent = model
		part({ Name = "BAN_Tip", Size = Vector3.new(0.22, 0.065, 0.1), CFrame = curl * CFrame.new(0, 0, -0.44),
			Color = PEEL_BROWN }).Parent = model
	end
	-- BLENDER 17 (2026-10-16): the cupped three-flap peel. The BAN_ Parts
	-- stay, invisible, so stageNamed("BAN_Peel") and _watchPeel (pivot-based)
	-- are unchanged; `yaw` still varies it per peel.
	local okP, PropMesh = pcall(function() return require(Shared:WaitForChild("PropMesh", 2) :: ModuleScript) end)
	local mesh = okP and PropMesh and PropMesh.clone("PEL_Peel", "PEL_Hub", Vector3.new(0, 0.085, 0))
	if mesh then
		for _, p in ipairs(model:GetChildren()) do
			if p:IsA("BasePart") then p.Transparency = 1 end
		end
		mesh:PivotTo(base)
		mesh.Parent = model
	end
	model.WorldPivot = base
	model.Parent = self:_stageFolder()
	-- in the day's dressing but in no timed group: peels stay until the bell
	self:_track(model)
	self:_watchPeel(model)
	return model
end

--[[
	THE PEEL WORKS (P3, 2026-10-04). A player who steps on one of the chimp's
	peels slips: feet out from under them, a short ragdoll through Bodies
	(Bodies restores the body exactly) with a slide the way they were going,
	and the peel flies off behind them and is gone. Once per peel.
	"Steps on" is measured, not touched: the peels are inert (CanTouch off),
	so a Heartbeat watch checks every live peel against every standing
	player's root — within PEEL_REACH studs flat, feet on the floor.
	Seated, anchored (held by a scene), already-limp and crawling players
	are left alone.
]]
local PEEL_REACH = 1.15
local PEEL_SLIP_SECONDS = 1.6

function SetPieces:_watchPeel(peel: Model)
	self.livePeels = self.livePeels or {}
	table.insert(self.livePeels, peel)
	if self.peelConn then return end
	local last = 0
	self.peelConn = game:GetService("RunService").Heartbeat:Connect(function()
		local now = os.clock()
		if now - last < 0.05 then return end
		last = now
		local list = self.livePeels
		for i = #list, 1, -1 do
			if not list[i].Parent or list[i]:GetAttribute("Slipped") then table.remove(list, i) end
		end
		if #list == 0 then
			if self.peelConn then self.peelConn:Disconnect() end
			self.peelConn = nil
			return
		end
		for _, plr in ipairs(Players:GetPlayers()) do
			local char = plr.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local root = char and char:FindFirstChild("HumanoidRootPart")
			if hum and root and root:IsA("BasePart") and hum.Health > 0 and not hum.SeatPart
				and not root.Anchored and not hum.PlatformStand and not char:GetAttribute("BSRagdoll") then
				local rp = root.Position
				-- feet on the floor: the root no higher than a standing root
				local stand = if hum.RigType == Enum.HumanoidRigType.R15 then hum.HipHeight + root.Size.Y / 2 else 3
				if rp.Y <= stand + 0.9 then
					for _, peel in ipairs(list) do
						if peel.Parent and not peel:GetAttribute("Slipped") then
							local c = peel:GetPivot().Position
							local dx, dz = rp.X - c.X, rp.Z - c.Z
							if dx * dx + dz * dz <= PEEL_REACH * PEEL_REACH then
								task.spawn(function()
									local ok, err = pcall(self.slipOnPeel, self, plr, peel)
									if not ok then warn("[SetPieces] peel slip: " .. tostring(err)) end
								end)
								break
							end
						end
					end
				end
			end
		end
	end)
end

function SetPieces:slipOnPeel(plr: Player, peel: Model): boolean
	if peel:GetAttribute("Slipped") then return false end
	peel:SetAttribute("Slipped", true)
	local char = plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not char or not root then return false end
	-- the way they were going (or facing, standing still)
	local v = root.AssemblyLinearVelocity
	local dir = Vector3.new(v.X, 0, v.Z)
	if dir.Magnitude < 2 then dir = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z) end
	if dir.Magnitude < 0.1 then dir = Vector3.new(0, 0, -1) end
	dir = dir.Unit
	local okB, Bodies = pcall(function() return require(script.Parent:FindFirstChild("Bodies") :: ModuleScript) end)
	local limp = false
	if okB and Bodies and Bodies.ragdoll then
		local ok, res = pcall(function()
			return Bodies:ragdoll(plr, PEEL_SLIP_SECONDS, { push = dir * 9 + Vector3.new(0, 4, 0) })
		end)
		limp = ok and res == true
	end
	if limp then
		-- feet out: the legs go forward and up, the top half back
		for _, n in ipairs({ "LeftFoot", "RightFoot", "LeftLowerLeg", "RightLowerLeg", "Left Leg", "Right Leg" }) do
			local p = char:FindFirstChild(n)
			if p and p:IsA("BasePart") then p.AssemblyLinearVelocity = dir * 16 + Vector3.new(0, 11, 0) end
		end
		for _, n in ipairs({ "UpperTorso", "Torso", "Head" }) do
			local p = char:FindFirstChild(n)
			if p and p:IsA("BasePart") then p.AssemblyLinearVelocity = dir * 3 + Vector3.new(0, 2, 0) end
		end
	end
	self.peelSlips = (self.peelSlips or 0) + 1
	local _, slipSound = sfx("PEEL_SLIP", char:FindFirstChild("Head"))
	self.lastPeelSlip = { who = plr.Name, limp = limp, at = os.clock(), from = peel:GetPivot().Position, sound = slipSound }
	-- the peel flies off behind them, spinning, and is gone
	local from = peel:GetPivot()
	local away = -dir * 5 + Vector3.new(0, 0, 0)
	local t0 = os.clock()
	local dur = 0.55
	while os.clock() - t0 < dur and peel.Parent do
		local k = (os.clock() - t0) / dur
		local pos = from.Position + away * k + Vector3.new(0, 3.2 * 4 * k * (1 - k), 0)
		peel:PivotTo(CFrame.new(pos) * from.Rotation * CFrame.Angles(k * 9, k * 5, 0))
		task.wait()
	end
	self:_untrack(peel)
	if peel.Parent then peel:Destroy() end
	return limp
end

function SetPieces:chimp(back: boolean?, seconds: number?)
	local CH = SP.CHIMP or {}
	local secs = seconds or num(CH.ROAM_SECONDS, 25)
	local speed = num(CH.ROAM_SPEED, 12)
	local token = self.chimpToken
	local group: { Instance } = {}

	-- inside the cab, behind the doors (the floor is -Z of the door line)
	local cab = self.liftIn + flat(self.liftIn - self.liftOut).Unit * 2.2
	local m = self:_dress("CHM_Chimp", CFrame.lookAt(cab, cab + flat(self.liftOut - self.liftIn).Unit), group)
	if not m then return nil end
	local extras = {}
	-- the little suit, every visit; the callback adds the tie (W4)
	local suit = self:_chimpSuit(m, back == true, group)
	if suit.tie then table.insert(extras, { suit.tie, suit.tieRel }) end
	-- a failsafe: whatever happens to the roam, it is gone well before long
	self:_undressAfter(secs + 40, group)

	local run = { model = m, back = back == true, travelled = 0, knocks = 0, peels = {} :: { Model }, done = false,
		suit = suit, tieOffset = suit.tieRel }
	table.insert(self.chimpRuns, run)
	if #self.chimpRuns > 6 then table.remove(self.chimpRuns, 1) end

	task.spawn(function()
		local alive = function() return self.chimpToken == token and m.Parent ~= nil end
		local peelsLeft = math.floor(num(CH.PEELS, 4))
		local nextPeel = os.clock() + 2.5
		local function drop(cf: CFrame)
			if peelsLeft <= 0 then return end
			local at = (cf * CFrame.new(0, 0, 1.6)).Position   -- just behind it
			local peel = self:_peel(at, self.rng:NextNumber(0, 2 * math.pi))
			if peel then
				peelsLeft -= 1
				table.insert(run.peels, peel)
			end
		end
		local function onFrame(cf: CFrame, moved: number)
			run.travelled += moved
			if os.clock() >= nextPeel then
				nextPeel = os.clock() + self.rng:NextNumber(4, 6.5)
				drop(cf)
			end
		end

		local nav = self:_nav(CHIMP_WIDTH)
		if nav.count == 0 then
			-- nothing measured: the old crossing, so something still happens
			warn("[SetPieces] no clear floor measured — the chimp takes the old corridor")
			m:PivotTo(CFrame.lookAt(CHIMP_FROM, CHIMP_TO))
			self:_glide(m, { CHIMP_FROM, CHIMP_TO }, speed, alive, extras, onFrame)
			run.done = true
			if m.Parent then m:Destroy() end
			for _, e in ipairs(extras) do if e[1].Parent then e[1]:Destroy() end end
			return
		end

		-- out of the lift, to drums (2026-10-04: a drumroll, or 1 in 4 the war drums)
		self:_liftPulse(2.8)
		task.delay(tonumber((Config.SOUND_USE or {}).CHIMP_AT) or 0, function()
			if alive() then
				local _, drums = sfx("CHIMP", m, { exclusive = "CHIMP" })
				run.sound = drums
			end
		end)
		task.wait(1.0)
		if not self:_glide(m, { cab, self.liftOut }, speed * 0.6, alive, extras, onFrame) then return end

		local deadline = os.clock() + secs
		-- Where it backs off to after a knock: the point it approached the
		-- target from. The stand-off spot is clear, but at CHIMP_WIDTH it is
		-- often too tight beside the desk to plan a fresh leg OUT of (measured
		-- 2026-09-30: one knock, then every plan from that spot failed for the
		-- rest of the roam). The leg it came in on was cleared at full width,
		-- so going back along it always works.
		local retreat: Vector3? = nil
		while alive() and os.clock() < deadline do
			if retreat then
				local back = retreat
				retreat = nil
				if not self:_glide(m, { m:GetPivot().Position, back }, speed, alive, extras, onFrame) then return end
			end
			local here = m:GetPivot().Position
			local went = false
			-- something to knock over, that it can actually reach
			local pool = {}
			for _, t in ipairs(self:_chaosTargets()) do
				if not t.done and t.model.Parent then table.insert(pool, t) end
			end
			for i = #pool, 2, -1 do
				local j = self.rng:NextInteger(1, i)
				pool[i], pool[j] = pool[j], pool[i]
			end
			for n = 1, math.min(#pool, 4) do
				local t = pool[n]
				local path = self:_standOff(nav, here, t.home.Position, { 2.4, 3.2, 4.2, 5.4 }, 4)
				if not path then
					task.wait()   -- a failed search is a few hundred box queries; spread them
				else
					if not self:_glide(m, path, speed, alive, extras, onFrame) then return end
					if not t.done and t.model.Parent then
						self:_chaosDo(t)
						run.knocks += 1
						drop(m:GetPivot())
					end
					retreat = path[#path - 1]
					went = true
					task.wait(0.35)
					break
				end
			end
			if not went then
				-- nothing reachable left to wreck: a lap of the floor instead
				local to = self:_randomNode(nav, here, 10)
				local path = to and self:_plan(nav, here, to)
				if path then
					if not self:_glide(m, path, speed, alive, extras, onFrame) then return end
				else
					task.wait(0.5)
				end
			end
		end
		if not alive() then return end

		-- and back into the lift
		if retreat then
			if not self:_glide(m, { m:GetPivot().Position, retreat }, speed, alive, extras, onFrame) then return end
		end
		-- a straight line home ignores the desks, so it is the very last resort
		local here = m:GetPivot().Position
		local home = self:_plan(nav, here, self.liftOut)
			or self:_plan(self:_nav(3.0), here, self.liftOut)
			or { here, self.liftOut }
		if not self:_glide(m, home, speed, alive, extras, onFrame) then return end
		self:_liftPulse(2.2)
		task.wait(0.6)
		if not self:_glide(m, { self.liftOut, cab }, speed * 0.6, alive, extras, onFrame) then return end
		run.done = true
		if m.Parent then m:Destroy() end
		self:_untrack(m)
		for _, e in ipairs(extras) do
			if e[1].Parent then e[1]:Destroy() end
			self:_untrack(e[1])
		end
	end)
	return m
end

-- ── THE CHIMP BAND ─────────────────────────────────────────────────
--[[
	The marching-band props were built and never used: the owner called a
	human marching band corny, and she was right. Chimpanzees on rollerblades
	in shakos, gliding through the office in single file with a trumpet, a
	snare, a sousaphone and cymbals, are not a band. They are a situation.

	No audio yet (audio is parked); they march in silence, which is funnier.

	THE LINE. One route, planned on the measured floor (_plan, BAND_WIDTH wide
	for the sousaphone): out of the lift, a loop through a few far-apart clear
	spots, back into the lift. Every chimp rides the SAME polyline, SPACING
	studs behind the one in front, so the line follows the leader round every
	corner. Before a chimp's turn it waits behind the lift doors (the route is
	extended straight back into the lift), so they file out one at a time
	rather than appearing stacked.

	THE INSTRUMENTS are placed off the chimp's own parts, measured at spawn
	(CHM_Head, CHM_Face, CHM_Torso), never off guessed offsets:
	  SHK_Shako       bottom of its box on top of the head
	  TPT_Trumpet     the back of its box (the mouthpiece) at the muzzle,
	                  tipped up 10 degrees
	  SNR_SnareDrum   SNR_Shell hung in front of the belly
	  SOU_Sousaphone  SOU_Coil round the torso on the left shoulder
	  CYM_Cymbals     CYM_Plates held in front of the chest
	Every prop rides with its chimp at that fixed offset, like the tie.
]]
local BAND_WIDTH = 3.2
local BAND_ROLES = {
	{ prop = "TPT_Trumpet", part = nil, at = "mouth" },
	{ prop = "SNR_SnareDrum", part = "SNR_Shell", at = "belly" },
	{ prop = "SOU_Sousaphone", part = "SOU_Coil", at = "shoulder" },
	{ prop = "CYM_Cymbals", part = "CYM_Plates", at = "chest" },
}

-- The chimp's measured landmarks, in its pivot space.
function SetPieces:_chimpPoints(m: Model): any
	local pv = m:GetPivot()
	local hMn, hMx = modelBox(pv, m, "CHM_Head")
	local fMn, fMx = modelBox(pv, m, "CHM_Face")
	local tMn, tMx = modelBox(pv, m, "CHM_Torso")
	local named = function(name: string): boolean
		return m:FindFirstChild(name, true) ~= nil
	end
	local pts = {
		headTop = Vector3.new(0, 4.0, -0.28),
		mouth = Vector3.new(0, 3.25, -0.95),
		torso = Vector3.new(0, 2.45, -0.25),
		chestZ = -0.75,
		leftX = -0.62,
	}
	if hMn and hMx and named("CHM_Head") then
		pts.headTop = Vector3.new((hMn.X + hMx.X) / 2, hMx.Y, (hMn.Z + hMx.Z) / 2)
	end
	if fMn and fMx and named("CHM_Face") then
		pts.mouth = Vector3.new((fMn.X + fMx.X) / 2, fMn.Y + (fMx.Y - fMn.Y) * 0.3, fMn.Z)
	end
	if tMn and tMx and named("CHM_Torso") then
		pts.torso = (tMn + tMx) / 2
		pts.chestZ = tMn.Z
		pts.leftX = tMn.X * 0.9
	end
	return pts
end

--[[
	Dress prop `name` on chimp `m`: the prop's reference point (`which` of the
	box of `partName`, or of the whole prop) lands on `anchor` in the chimp's
	space, prop facing the chimp's way. Returns { model, relative CFrame }.
]]
function SetPieces:_kit(m: Model, name: string, partName: string?, which: string, anchor: Vector3,
	tilt: CFrame?, group: { Instance }): any
	local prop = self:_dress(name, m:GetPivot(), group)
	if not prop then return nil end
	local pv = prop:GetPivot()
	local mn, mx = modelBox(pv, prop, partName)
	if not mn or not mx then return nil end
	local ref
	if which == "bottom" then
		ref = Vector3.new((mn.X + mx.X) / 2, mn.Y, (mn.Z + mx.Z) / 2)
	elseif which == "back" then
		ref = Vector3.new((mn.X + mx.X) / 2, (mn.Y + mx.Y) / 2, mx.Z)
	else
		ref = (mn + mx) / 2
	end
	local rel = CFrame.new(anchor) * (tilt or CFrame.identity) * CFrame.new(-ref)
	prop:PivotTo(m:GetPivot() * rel)
	return { prop, rel }
end

function SetPieces:_bandMember(i: number, role: any, at: CFrame, group: { Instance }): any
	local m = self:_dress("CHM_Chimp", at, group)
	if not m then return nil end
	local pts = self:_chimpPoints(m)
	local extras = {}
	local hat = self:_kit(m, "SHK_Shako", nil, "bottom", pts.headTop - Vector3.new(0, 0.14, 0), nil, group)
	if hat then table.insert(extras, hat) end
	local kit
	if role.at == "mouth" then
		kit = self:_kit(m, role.prop, role.part, "back", pts.mouth + Vector3.new(0, 0, 0.08),
			CFrame.Angles(math.rad(10), 0, 0), group)
	elseif role.at == "belly" then
		kit = self:_kit(m, role.prop, role.part, "centre",
			Vector3.new(0, pts.torso.Y - 0.8, pts.chestZ - 0.7), nil, group)
	elseif role.at == "shoulder" then
		kit = self:_kit(m, role.prop, role.part, "centre",
			Vector3.new(pts.leftX, pts.torso.Y + 0.15, pts.torso.Z), nil, group)
	else
		kit = self:_kit(m, role.prop, role.part, "centre",
			Vector3.new(0, pts.torso.Y - 0.1, pts.chestZ - 0.55), nil, group)
	end
	if kit then table.insert(extras, kit) end
	return { model = m, extras = extras, role = role.prop, index = i, yaw = yawAlong(at.LookVector), gone = false }
end

-- Out of the lift, a loop through far-apart clear spots, back in. `want` is
-- roughly how long it should be; the plan stops adding loops past it.
-- Points every `step` studs along a polyline (its own vertices included).
local function samples(pts: { Vector3 }, step: number): { Vector3 }
	local out = {}
	for i = 2, #pts do
		local a, b = flat(pts[i - 1]), flat(pts[i])
		local len = (b - a).Magnitude
		local n = math.max(1, math.ceil(len / step))
		for k = 0, n - 1 do table.insert(out, a:Lerp(b, k / n)) end
	end
	if #pts > 0 then table.insert(out, flat(pts[#pts])) end
	return out
end

--[[
	The band's route must not FOLD. Every chimp rides it SPACING behind the one
	in front, so wherever the line comes back near an earlier part of itself,
	two neighbours end up side by side — or walk into each other on an
	out-and-back (measured 2026-09-30: 1.54, 2.46, 0.16 and 0.03 studs with
	routes picked leg by leg at random, the home leg retracing the way out).

	So the band marches a LOOP: out of the lift, round three waypoints at 120
	degrees about the middle of the floor (each the clear nav node nearest its
	ideal point), and home. Up to eight variants (radius, rotation, direction)
	are planned; the first one in which no two points ten or more studs apart
	along the route are within `minGap` of each other wins, else the one with
	the fewest such pairs. The mouth of the lift is exempt: the line starts and
	ends there by design, and by the time the leader is back nobody is still
	on the way out.
]]
--[[
	2026-10-05 (final verify, "two chimps in the line came within 0.21
	studs"): a waypoint whose nearest clear node sits in a pocket gives a leg
	that goes in and comes back out the same way. A follower that cannot find
	a point SPACING behind its leader waits where it is, and the leader then
	walks back down the spur into it. Spurs are cut out of the route here:
	wherever the route comes back within 1.2 studs of a point it already
	passed (away from the lift mouth, where it starts and ends by design),
	everything in between goes. Hairpins too short for the fold score (a
	turn of more than 150 degrees away from the mouth) are counted as folds.
]]
local function stripSpurs(pts: { Vector3 }, mouth: Vector3, mouthR: number): { Vector3 }
	local out = table.clone(pts)
	local function away(p: Vector3): boolean return (flat(p) - mouth).Magnitude > mouthR end
	local changed = true
	local guard = 0
	while changed and guard < 50 do
		changed = false
		guard += 1
		-- keep the lift points at both ends (liftIn, liftOut … liftOut, liftIn)
		for i = 3, #out - 3 do
			if away(out[i]) then
				for j = #out - 2, i + 2, -1 do
					if away(out[j]) and (flat(out[i]) - flat(out[j])).Magnitude < 1.2 then
						for _ = i + 1, j do table.remove(out, i + 1) end
						changed = true
						break
					end
				end
				if changed then break end
			end
		end
	end
	return out
end

function SetPieces:_bandRoute(nav: any, _want: number, clear: number?): { Vector3 }
	local minGap = clear or 3.2
	local FOLD_ARC = 10
	local LIFT_MOUTH = 8
	local function score(pts: { Vector3 }): number
		local seq = samples(pts, 1)
		local mouth = flat(self.liftOut)
		local bad = 0
		-- hairpins (see stripSpurs): a vertex where the route turns back
		for k = 2, #pts - 1 do
			local a, b = flat(pts[k] - pts[k - 1]), flat(pts[k + 1] - pts[k])
			if a.Magnitude > 0.05 and b.Magnitude > 0.05 and (flat(pts[k]) - mouth).Magnitude > LIFT_MOUTH
				and a.Unit:Dot(b.Unit) < -0.866 then
				bad += 10
			end
		end
		for i = 1, #seq do
			if (seq[i] - mouth).Magnitude > LIFT_MOUTH then
				for j = 1, i - FOLD_ARC do
					if (seq[j] - mouth).Magnitude > LIFT_MOUTH and (seq[i] - seq[j]).Magnitude < minGap then
						bad += 1
					end
				end
			end
		end
		return bad
	end
	local best, bestScore = nil, math.huge
	-- 16 variants at most: a route with any fold is taken only when none of
	-- them is clean (2026-10-05: was 8)
	for attempt = 1, 16 do
		local r = 9 + (attempt % 3) * 3
		local a0 = self.rng:NextNumber(0, 2 * math.pi)
		local turn = if self.rng:NextNumber() < 0.5 then 1 else -1
		local pts = { self.liftIn, self.liftOut }
		local here = self.liftOut
		local ok = true
		for k = 0, 2 do
			local a = a0 + turn * k * 2 * math.pi / 3
			local ideal = FLOOR_CENTRE + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
			local near = self:_nearest(nav, ideal, 1)[1]
			local node = near and nav.pos[near]
			local path = node and self:_plan(nav, here, node)
			if not path then
				ok = false
				break
			end
			for i = 2, #path do table.insert(pts, path[i]) end
			here = node
		end
		if ok then
			local home = self:_plan(nav, here, self.liftOut) or { here, self.liftOut }
			for i = 2, #home do table.insert(pts, home[i]) end
			table.insert(pts, self.liftIn)
			pts = stripSpurs(pts, flat(self.liftOut), LIFT_MOUTH)
			local sc = score(pts)
			if sc < bestScore then best, bestScore = pts, sc end
			if sc == 0 then break end
		end
		task.wait()   -- a plan is a few hundred box queries; spread them
	end
	self.bandRouteScore = bestScore
	return best or { self.liftIn, self.liftOut, CHIMP_TO, self.liftOut, self.liftIn }
end

-- Position and heading at arc length `s` along `pts`, extended straight back
-- before the start and straight on past the end (both into the lift).
local function routeAt(pts: { Vector3 }, cum: { number }, s: number): (Vector3, Vector3)
	local n = #pts
	if s <= 0 then
		local dir = flat(pts[2] - pts[1]).Unit
		return pts[1] + dir * s, dir
	end
	for i = 2, n do
		if s <= cum[i] then
			local seg = flat(pts[i] - pts[i - 1])
			local len = seg.Magnitude
			local dir = if len > 1e-3 then seg / len else Vector3.new(0, 0, -1)
			return pts[i - 1] + dir * (s - cum[i - 1]), dir
		end
	end
	local dir = flat(pts[n] - pts[n - 1]).Unit
	return pts[n] + dir * (s - cum[n]), dir
end

function SetPieces:chimpBand(seconds: number?)
	if self.band and not self.band.done then return end   -- one band at a time
	local BD = SP.BAND or {}
	local secs = seconds or num(BD.SECONDS, 20)
	local spacing = num(BD.SPACING, 5)
	local count = math.clamp(math.floor(num(BD.COUNT, 4)), 3, #BAND_ROLES)
	local token = self.chimpToken
	local group: { Instance } = {}
	local band = { members = {} :: { any }, done = false, route = nil :: { Vector3 }? }
	self.band = band
	self:_undressAfter(secs + 40, group)

	task.spawn(function()
		local alive = function() return self.chimpToken == token and self.band == band end
		local nav = self:_nav(BAND_WIDTH)
		local want = num(BD.SPEED, 7) * secs - (count - 1) * spacing
		local route = if nav.count > 0 then self:_bandRoute(nav, want, 3.2) else { self.liftIn, self.liftOut, CHIMP_TO, self.liftOut, self.liftIn }
		band.route = route
		local cum = { 0 }
		for i = 2, #route do cum[i] = cum[i - 1] + flat(route[i] - route[i - 1]).Magnitude end
		local total = cum[#route]
		-- the speed that makes the whole line take about `secs`
		local speed = math.clamp((total + (count - 1) * spacing) / secs, 5, 12)
		local liftLen = cum[2]

		for i = 1, count do
			local p, dir = routeAt(route, cum, -(i - 1) * spacing)
			local mem = self:_bandMember(i, BAND_ROLES[i], CFrame.lookAt(p, p + dir), group)
			if mem then table.insert(band.members, mem) end
		end
		if #band.members == 0 then band.done = true return end

		self:_liftPulse(((count - 1) * spacing + liftLen + 3) / speed + 1)
		do
			local lead = band.members[1]
			local _, drums = sfx("CHIMP", (lead and (lead.model or lead.m)) or self.liftOut, { exclusive = "CHIMP" })
			band.sound = drums
		end
		task.wait(0.8)
		local lead = 0
		local backIn = false
		while alive() do
			local dt = task.wait()
			lead += speed * dt
			if not backIn and lead >= total - liftLen - 3 then
				backIn = true
				-- + 2 studs a member: round corners a follower runs a little behind its slot
				self:_liftPulse(((count - 1) * (spacing + 2) + liftLen + 5) / speed + 1)
			end
			local left = 0
			-- Each chimp keeps SPACING studs of straight line behind the one in
			-- front, not SPACING of route: round a corner the route is longer
			-- than the gap, and two chimps 5 studs apart along a sharp bend
			-- were measured 1.54 apart in the room. So a follower stands at the
			-- furthest point along the route that is still SPACING from its
			-- leader in a straight line (searched back from SPACING of route,
			-- which is the closest it could ever be), never faster than 1.6x
			-- the line's speed, so it closes a gap rather than jumping it.
			local front: any = nil
			for _, mem in ipairs(band.members) do
				if not mem.gone then
					local s = lead - (mem.index - 1) * spacing
					if mem.s then s = math.min(s, mem.s + speed * dt * 1.6) end
					if front then
						local fp = routeAt(route, cum, front.s)
						local c = front.s - spacing
						-- back as far as 8 spacings of route (a zigzag the planner
						-- pulled tight can fold back on itself), and if no point
						-- that far is clear of the one in front, the farthest one
						-- found (measured 2026-09-30: 2.46 studs, with the search
						-- stopping at 3 spacings)
						local floorS = front.s - spacing * 3
						local found = false
						while c > floorS do
							if flat(routeAt(route, cum, c) - fp).Magnitude >= spacing then
								found = true
								break
							end
							c -= 0.2
						end
						-- nowhere far enough back: WAIT where it is. Never a jump
						-- back along the line — a big one lands a chimp on the one
						-- behind it (measured: 0.16 studs). The route is built not
						-- to fold back on itself (_bandRoute), so waiting is enough.
						if found then s = math.min(s, c) elseif mem.s then s = math.min(s, mem.s) end
						if mem.s then s = math.max(s, mem.s) end
					end
					mem.s = s
					front = mem
					if s > total + 1.5 or not mem.model.Parent then
						mem.gone = true
						if mem.model.Parent then mem.model:Destroy() end
						self:_untrack(mem.model)
						for _, e in ipairs(mem.extras) do
							if e[1].Parent then e[1]:Destroy() end
							self:_untrack(e[1])
						end
					else
						left += 1
						local p, dir = routeAt(route, cum, s)
						mem.yaw = approachAngle(mem.yaw, yawAlong(dir), TURN_RATE * dt)
						local sway = math.sin(os.clock() * 4.2 + mem.index) * 0.05
						local cf = CFrame.new(p.X, 0, p.Z) * CFrame.Angles(0, mem.yaw, 0) * CFrame.Angles(0, 0, sway)
						mem.model:PivotTo(cf)
						for _, e in ipairs(mem.extras) do
							if e[1].Parent then e[1]:PivotTo(cf * e[2]) end
						end
					end
				end
			end
			if left == 0 then break end
		end
		band.done = true
	end)
end

-- ── THE GOLDFISH: GERALD ───────────────────────────────────────────
--[[
	The owner, 2026-09-29: "I don't know what the goldfish is… I click it but
	don't see what happens." The old beat was a 1.28-stud bowl on one desk and
	a fish that silently stopped existing. Nobody could see it from their own
	desk, and nothing said who he was.

	Now it is obvious and stupid:
	  * the bowl is the office pet, SCALE times bigger, on a clear patch of a
	    random desk (the desktop is searched for a patch nothing stands on,
	    like the lobster's plate), facing that desk's chair
	  * a desk nameplate in front of it — GERALD / EMPLOYEE OF THE MONTH (the
	    billboard over it is gone: too big on screen, W4 2026-10-03)
	  * the land banner introduces him (Config GOLDFISH headline, merge2)
	  * APPEAR_FOR seconds later an intern comes out of the lift, walks over,
	    faces the bowl, PICKS IT UP — lifted over his head and welded there,
	    arms up — and carries Gerald back to the lift. Banner: GERALD HAS BEEN
	    LET GO. Intern and bowl go into the lift and are gone.

	The bowl is welded to the intern's Head once lifted (unanchored, massless,
	non-colliding, in the actor collision group), so it rides the walk exactly
	rather than lagging a frame behind. That is also why the bowl is always
	destroyed BEFORE its intern.
]]
function SetPieces:_desks(): { any }
	local map = workspace:FindFirstChild("BrokeStreet_Map")
	local furn = map and map:FindFirstChild("Furnishings")
	local out = {}
	if not furn then return out end
	for _, d in ipairs(furn:GetDescendants()) do
		if d:IsA("Model") and d.Name == "DSK_Desk" then
			local top = d:FindFirstChild("DSK_Top", true)
			if top and top:IsA("BasePart") then
				table.insert(out, { model = d, top = top })
			end
		end
	end
	return out
end

local function surfaceOf(top: BasePart): number
	local _, mx = localBox(CFrame.new(), top)
	return mx.Y
end

-- A clear patch of desktop for `model` (bottom on the surface, -Z toward
-- `faceTo`). Nearest the desk's centre first.
function SetPieces:_deskSpot(top: BasePart, model: Model, faceTo: Vector3?): (CFrame, boolean)
	local surface = surfaceOf(top)
	local pv = model:GetPivot()
	local bcf, bsize = model:GetBoundingBox()
	local toBox = pv:ToObjectSpace(bcf)
	local bottomLocal = toBox.Position - Vector3.new(0, bsize.Y / 2, 0)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ex = self:_excludeList()
	table.insert(ex, top)
	table.insert(ex, model)
	params.FilterDescendantsInstances = ex

	local half = top.Size / 2
	local reach = math.max(bsize.X, bsize.Z) / 2 + 0.3   -- room for the nameplate
	local limX, limZ = math.max(half.X - reach, 0), math.max(half.Z - reach, 0)
	local candidates = {}
	local STEP = 0.25
	for ix = -math.floor(limX / STEP), math.floor(limX / STEP) do
		for iz = -math.floor(limZ / STEP), math.floor(limZ / STEP) do
			table.insert(candidates, { x = ix * STEP, z = iz * STEP, d = (ix * STEP) ^ 2 + (iz * STEP) ^ 2 })
		end
	end
	table.sort(candidates, function(a, b) return a.d < b.d end)
	local function place(c): CFrame
		local world = top.CFrame * Vector3.new(c.x, 0, c.z)
		local at = Vector3.new(world.X, surface, world.Z)
		local yaw = 0
		if faceTo then
			local d = flat(faceTo - at)
			if d.Magnitude > 0.1 then yaw = yawAlong(d.Unit) end
		end
		return CFrame.new(at) * CFrame.Angles(0, yaw, 0) * CFrame.new(-bottomLocal)
	end
	local grown = Vector3.new(bsize.X + 0.2, bsize.Y, bsize.Z + 0.6)
	for _, c in ipairs(candidates) do
		local cf = place(c)
		local probe = cf * toBox * CFrame.new(0, 0.03, -0.2)
		if self:_boxClear(probe, grown, params) then
			return cf, true
		end
	end
	return place({ x = 0, z = 0 }), false
end

-- GERALD / EMPLOYEE OF THE MONTH: a desk nameplate in front of the bowl
-- (world-scaled; the billboard above it was removed, W4 2026-10-03).
function SetPieces:_nameplate(bowl: Model): BasePart
	local bcf, bsize = bowl:GetBoundingBox()
	local w = math.clamp(bsize.X * 0.85, 1.3, 2.2)
	local h = w * 0.32
	local plate = part({
		Name = "FSH_Nameplate", Size = Vector3.new(w, h, 0.08), Color = NAVY,
		CFrame = bcf * CFrame.new(0, -bsize.Y / 2 + h / 2 + 0.01, -bsize.Z / 2 - 0.22) * CFrame.Angles(math.rad(14), 0, 0),
	})
	plate.Parent = bowl
	-- Blender batch 19 (2026-10-17): the walnut-and-brass desk plate, scaled to this plate
	-- (authored at w = 2); the Parts plate keeps the GERALD Gui and goes invisible
	local okP, PM = pcall(function() return require(Shared:WaitForChild("PropMesh", 2) :: ModuleScript) end)
	if okP and PM then
		local okM, pm = pcall(PM.attach, "GNP_Nameplate", plate, { ref = "GNP_Face", scale = w / 2, hide = true })
		if okM and pm then
			PM.material(pm, Enum.Material.Wood, { "GNP_Face", "GNP_Frame" })
			local fr = pm:FindFirstChild("GNP_Frame", true)
			if fr and fr:IsA("BasePart") then
				fr.Material = Enum.Material.Metal
				fr.Reflectance = 0.2
			end
		end
	end

	local PPS = 160
	local gui = Instance.new("SurfaceGui")
	gui.Name = "FSH_Plate"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PPS
	gui.LightInfluence = 0.3
	gui.Parent = plate
	local W, H = w * PPS, h * PPS
	local nameSize = fitText("GERALD", Enum.Font.GothamBlack, 60, W * 0.9, H * 0.55)
	local subSize = fitText("EMPLOYEE OF THE MONTH", Enum.Font.GothamBold, 30, W * 0.92, H * 0.32)
	textLabel(gui, "GERALD", Enum.Font.GothamBlack, GOLD, UDim2.fromScale(0, 0.04), UDim2.fromScale(1, 0.56), nameSize)
	textLabel(gui, "EMPLOYEE OF THE MONTH", Enum.Font.GothamBold, WHITE, UDim2.fromScale(0, 0.6), UDim2.fromScale(1, 0.34), subSize)

	-- No billboard any more. W4, 2026-10-03 playtest (image 8): the
	-- offset-sized GERALD / EMPLOYEE OF THE MONTH billboard was the same size
	-- on screen at any distance — huge across the room — and the owner said
	-- "or just don't give him a name". The desk nameplate above stays: it
	-- is world-scaled, 2.2 studs at most, and you read it when you walk up.
	return plate
end

-- Arms straight up (R6 or R15), for carrying something over one's head.
local function armsUp(m: Model)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("Motor6D") then
			if d.Name == "Right Shoulder" or d.Name == "Left Shoulder" then
				-- R6 shoulders swing about their own Z
				d.C0 = d.C0 * CFrame.Angles(0, 0, math.pi)
			elseif d.Name == "RightShoulder" or d.Name == "LeftShoulder" then
				d.C0 = d.C0 * CFrame.Angles(math.pi, 0, 0)
			end
		elseif d:IsA("AnimationConstraint") and (d.Name == "RightShoulder" or d.Name == "LeftShoulder") and d.Attachment0 then
			-- integration pass: the catalog rigs' shoulders (this was Motor6D
			-- only, so the bowl intern's arms never went up on a catalog body)
			PoseTag.mark(d.Attachment0)
			d.Attachment0.CFrame = d.Attachment0.CFrame * CFrame.Angles(math.pi, 0, 0)
		end
	end
end

-- Lift the bowl onto the intern's head (eased, anchored), then weld it there.
function SetPieces:_carry(m: Model, bowl: Model): boolean
	local head = m:FindFirstChild("Head") :: BasePart?
	if not head then return false end
	armsUp(m)
	local from = bowl:GetPivot()
	local bcf, bsize = bowl:GetBoundingBox()
	local pivotToBottom = from:ToObjectSpace(bcf) * CFrame.new(0, -bsize.Y / 2, 0)
	local function goal(): CFrame
		local top = head.CFrame * Vector3.new(0, head.Size.Y / 2 + 0.04, 0)
		return CFrame.new(top) * from.Rotation * CFrame.new(-pivotToBottom.Position)
	end
	local STEPS = 14
	for i = 1, STEPS do
		if not bowl.Parent or not m.Parent then return false end
		local a = i / STEPS
		bowl:PivotTo(from:Lerp(goal(), a * a * (3 - 2 * a)))
		task.wait()
	end
	bowl:PivotTo(goal())
	ActorCollision.actor(bowl)
	for _, p in ipairs(bowl:GetDescendants()) do
		if p:IsA("BasePart") then
			local w = Instance.new("WeldConstraint")
			w.Part0 = head
			w.Part1 = p
			w.Parent = p
		end
	end
	for _, p in ipairs(bowl:GetDescendants()) do
		if p:IsA("BasePart") then
			p.Massless = true
			p.CanCollide = false
			p.Anchored = false
		end
	end
	return true
end

function SetPieces:goldfish(seconds: number?)
	local G = SP.GOLDFISH or {}
	local desks = self:_desks()
	if #desks == 0 then return end
	local first = self.rng:NextInteger(1, #desks)
	local pick = desks[first]
	local top = pick.top :: BasePart
	local group: { Instance } = {}

	local bowl = self:_dress("FSH_Goldfish", CFrame.new(top.Position + Vector3.new(0, 4, 0)), group)
	if not bowl then return end
	local scale = num(G.SCALE, 1.8)
	if scale ~= 1 then
		pcall(function() bowl:ScaleTo(scale) end)
	end
	--[[
		Find Gerald a clear patch: this desk first, then the others, and if no
		desk has room at SCALE, a size down. The test suite caught him at 1.8x
		sitting inside the monitor and keyboard (2026-09-29): the desks' clear
		patches are about 1.5 studs and a 1.8x bowl is ~2.3.
	]]
	local spot: CFrame? = nil
	for _, s in ipairs({ scale, 1.5, 1.3, 1.1 }) do
		if s <= scale then
			pcall(function() bowl:ScaleTo(s) end)
			for i = 0, #desks - 1 do
				local dk = desks[((first - 1 + i) % #desks) + 1]
				local cf, found = self:_deskSpot(dk.top, bowl, nil)
				if found then
					pick, top, spot = dk, dk.top, cf
					break
				end
			end
			if spot then break end
		end
	end
	if not spot then
		warn("[SetPieces] no clear patch on any desk for Gerald — using the middle of " .. top:GetFullName())
	end
	-- the label faces the desk's own chair
	local seatPos: Vector3? = nil
	local best = math.huge
	local map = workspace:FindFirstChild("BrokeStreet_Map")
	for _, d in ipairs(map and map:GetDescendants() or {}) do
		if d:IsA("VehicleSeat") and d.Name == "CHR_VehicleSeat" then
			local dd = flat(d.Position - top.Position).Magnitude
			if dd < best then best, seatPos = dd, d.Position end
		end
	end
	if best > 12 then seatPos = nil end
	-- re-solve on the chosen desk with the seat to face (the yaw can change the footprint)
	local faced, ok = self:_deskSpot(top, bowl, seatPos)
	bowl:PivotTo(if ok then faced else (spot or faced))
	-- and land its own base on the surface, whatever its pivot is
	local surface = surfaceOf(top)
	local bcf, bsize = bowl:GetBoundingBox()
	bowl:PivotTo(bowl:GetPivot() + Vector3.new(0, surface - (bcf.Position.Y - bsize.Y / 2), 0))
	self:_nameplate(bowl)

	local secs = math.max(seconds or num(G.SECONDS, 26), 50)
	self:_undressAfter(secs, group)
	local g = { bowl = bowl, top = top, desk = pick.model, carried = false, intern = nil :: Model?,
		gone = false, carriedFrom = nil :: Vector3?, stand = nil :: Vector3? }
	self.gerald = g
	local token = self.dressToken

	task.spawn(function()
		local alive = function()
			return self.dressToken == token and self.gerald == g and bowl.Parent ~= nil
		end
		task.wait(num(G.APPEAR_FOR, 7))
		if not alive() then return end
		self:_liftPulse(2.5)
		task.wait(1.1)
		if not alive() then return end
		local m = self:_spawn("INT_Intern", self.liftOut, FLOOR_CENTRE)
		if not m then return end
		g.intern = m
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") then d.CanCollide = false end
		end
		local hum = m:FindFirstChildOfClass("Humanoid")
		if hum then hum.WalkSpeed = num(G.WALK_SPEED, 14) end
		local aliveM = function() return alive() and m.Parent ~= nil end

		local nav = self:_nav(1.6)
		local bowlPos = bowl:GetPivot().Position
		local path, stand = self:_standOff(nav, self.liftOut, bowlPos, { 1.6, 2.2, 2.9, 3.6, 4.4, 5.4 }, 8)
		if not path or not stand then
			-- nowhere measured: the long side of the desk, and snap if stuck
			local dcf, dsize = pick.model:GetBoundingBox()
			local rel = dcf:PointToObjectSpace(self.liftOut)
			local offset = if dsize.X < dsize.Z
				then Vector3.new((if rel.X >= 0 then 1 else -1) * (dsize.X / 2 + 0.8), 0, 0)
				else Vector3.new(0, 0, (if rel.Z >= 0 then 1 else -1) * (dsize.Z / 2 + 0.8))
			stand = flat((dcf * CFrame.new(offset)).Position)
			path = { self.liftOut, stand :: Vector3 }
		end
		g.stand = stand
		if not self:_walkPath(m, path :: { Vector3 }, aliveM) then return end
		self:_face(m, bowlPos, 0.4)
		task.wait(0.9)
		if not aliveM() then return end

		-- he picks Gerald up
		if not self:_carry(m, bowl) then return end
		g.carried = true
		g.carriedFrom = flat(m:GetPivot().Position)
		self:_banner({
			id = "GOLDFISH_LET_GO", label = "THE GOLDFISH",
			text = "GERALD HAS BEEN LET GO.",
			blurb = "He was not offered a reference.",
		}, alive, 0.6)
		if hum then hum.WalkSpeed = num(G.CARRY_SPEED, 9) end
		task.wait(0.5)
		local out = self:_plan(nav, m:GetPivot().Position, self.liftOut)
			or { flat(m:GetPivot().Position), self.liftOut }
		if not self:_walkPath(m, out, aliveM) then return end
		self:_liftPulse(2.5)
		task.wait(0.9)
		if not aliveM() then return end
		self:_walkTo(m, self.liftIn, aliveM, 4, 0.8)
		task.wait(0.3)
		g.gone = true
		if bowl.Parent then bowl:Destroy() end
		self:_untrack(bowl)
		if m.Parent then self:_despawn(m) end
	end)
end

--[[
	The chair thief.

	One intern sits in a player's chair and does not move. Chairs are real
	VehicleSeats (ChairService), so this is a genuine Sit rather than a pose —
	which also means the seat is properly occupied and a player cannot take it
	back until the intern gets up.
]]
function SetPieces:chairThief(seconds: number?)
	local map = workspace:FindFirstChild("BrokeStreet_Map")
	if not map then return end
	local seats = {}
	for _, d in ipairs(map:GetDescendants()) do
		if d:IsA("VehicleSeat") and d.Name == "CHR_VehicleSeat"
			and not d.Occupant then
			table.insert(seats, d)
		end
	end
	if #seats == 0 then return end
	local seat = seats[self.rng:NextInteger(1, #seats)]

	local at = seat.Position + Vector3.new(0, 0, 1.5)
	-- _spawn already lists him in self.actors (it used to be inserted twice)
	local m = self:_spawn("INT_Intern", Vector3.new(at.X, 0, at.Z),
		Vector3.new(seat.Position.X, 0, seat.Position.Z))
	if not m then return end
	local hum = m:FindFirstChildOfClass("Humanoid")
	if not hum then return end

	task.spawn(function()
		-- Not MoveToFinished: the chair itself is in the way (he bumps its
		-- back 1.7 studs short of the seat), so MoveTo only "finished" on its
		-- 8-second expiry. Measured 2026-09-30 with the R15 catalog intern:
		-- stuck at 1.76 studs for 7 s, then Sit worked first time. Within
		-- reach of the seat is close enough — Sit pulls him onto it.
		self:_walkTo(m, Vector3.new(seat.Position.X, 0, seat.Position.Z),
			function() return m.Parent ~= nil end, 3, 2.4)
		if m.Parent and not seat.Occupant then
			-- _spawn turns sitting off for every visitor; this is the one who sits
			hum:SetStateEnabled(Enum.HumanoidStateType.Seated, true)
			seat:Sit(hum)
		end
		task.wait(seconds or (SP.CHAIR and SP.CHAIR.SECONDS) or 25)
		if m.Parent then
			hum.Sit = false
			task.wait(0.4)
			self:_despawn(m)
		end
	end)
end

-- ── the ones that happen to the PLAYER, not the room ───────────────

--[[
	The wet floor and the lights are drawn by the client (SetPieceFX). All the
	server does is place the props and say go — the effect itself is per-screen
	and there is nothing for the server to simulate.

	The mop goes down where the sweep found clear floor between the lift and the
	desks, so people walk through it on the way to their station rather than
	having to go and look at it.
]]
local WET_AT = Vector3.new(0, 0, 22)

function SetPieces:wetFloor(seconds: number?)
	local secs = seconds or 20
	local group: { Instance } = {}
	self:_dress("MOP_Mop", CFrame.new(WET_AT) * CFrame.Angles(0, math.rad(35), 0), group)
	self:_dress("WET_Sign", CFrame.new(WET_AT + Vector3.new(4.5, 0, -2))
		* CFrame.Angles(0, math.rad(-20), 0), group)
	self:_fx({ kind = "wetFloor", seconds = secs })
	self:_undressAfter(secs + 6, group)
end

function SetPieces:lightsOut(seconds: number?)
	self:_fx({ kind = "lightsOut", seconds = seconds or 8 })
end

--[[
	TROUSERS.

	A character's appearance is the server's to change, so unlike the wet
	floor this is not a client effect. One random player loses their trousers
	for the rest of the day.

	The owner, 2026-09-29: it "appears to not do anything". Measured, it did
	exactly what it said — and on an avatar whose trousers are LAYERED
	clothing (an Accessory, not a Pants instance) or whose legs were already
	near their skin tone, that was nothing you could see. So now it is
	unmistakable.

	THE PREFERRED WAY (R15): the owner supplied a real catalog item, "Heart
	boxers" (HEART_BOXERS, layered Shorts, AssetTypeId 69, verified). The
	server reads the character's applied HumanoidDescription, keeps a copy,
	and applies a changed one:
	  * classic Pants = 0, and every layered Pants / Shorts / DressSkirt
	    accessory filtered out of GetAccessories(true)
	  * the heart boxers added as a layered Shorts accessory (Order 1)
	  * the leg colours set to the head colour — the player's own skin
	ApplyDescription yields and can fail, so it runs on its own thread inside a
	pcall; the bell restores with ApplyDescription(the saved copy).

	THE FALLBACK (R6, which cannot wear layered clothing, or any failure):
	strip the Pants instance, paint the legs the head's colour, and weld on a
	pair of loud candy-striped boxers built from Parts sized off the real leg
	and hip parts (Weld with an explicit C0, massless, non-colliding).

	BOTH WAYS: legwear hung on OUTSIDE the description (Wardrobe's
	AddAccessory, or anything else) is not the description's to remove, so it
	is taken off by hand first and re-parented at the bell. Then, after the
	land banner has been read, a second banner names them:
	"<NAME> HAS COME TO WORK WITHOUT TROUSERS" / "Nobody is to mention it."

	A bell that lands while the description is still being applied is safe:
	the restore marks the state cancelled, and the applying thread undoes its
	own work the moment it finishes. A player who respawns comes back dressed
	by the engine — the restore sees the old body gone and leaves the new one
	alone. Losing your trousers should not survive dying.
]]
local HEART_BOXERS = 86889724419514   -- "Heart boxers", layered Shorts (owner-supplied, verified)
local LEG_PARTS = {
	["LeftUpperLeg"] = true, ["LeftLowerLeg"] = true,
	["RightUpperLeg"] = true, ["RightLowerLeg"] = true,
	["Left Leg"] = true, ["Right Leg"] = true,
}
-- Only if the character has no head to read a skin tone from.
local SKIN_FALLBACK = Color3.fromRGB(234, 184, 146)
local BOXER_A = Color3.fromRGB(226, 62, 128)    -- loud
local BOXER_B = WHITE
local LEG_ATTACH = { "Hip", "Leg", "Knee", "Ankle", "Foot" }

local function isLegwearType(ty: any): boolean
	return ty == Enum.AccessoryType.Pants or ty == Enum.AccessoryType.Shorts
		or ty == Enum.AccessoryType.DressSkirt
end

local function isLegwear(acc: Accessory): boolean
	local ok, ty = pcall(function() return acc.AccessoryType end)
	if ok and isLegwearType(ty) then
		return true
	end
	local handle = acc:FindFirstChild("Handle")
	if handle and handle:FindFirstChildOfClass("WrapLayer") then
		for _, a in ipairs(handle:GetChildren()) do
			if a:IsA("Attachment") then
				for _, key in ipairs(LEG_ATTACH) do
					if a.Name:find(key) then return true end
				end
			end
		end
	end
	return false
end

-- Candy-striped slabs round the top `height` studs of `base`, welded to it.
local function stripes(model: Model, base: BasePart, fromTop: number, height: number, grow: number, n: number, name: string)
	local s = base.Size
	local slab = height / n
	for i = 1, n do
		local y = s.Y / 2 - fromTop - slab * (i - 0.5)
		local p = part({
			Name = name .. i,
			Size = Vector3.new(s.X + grow, slab + 0.01, s.Z + grow),
			CFrame = base.CFrame * CFrame.new(0, y, 0),
			Color = if i % 2 == 1 then BOXER_A else BOXER_B,
			Anchored = false, Massless = true,
		})
		local w = Instance.new("Weld")
		w.Part0 = base
		w.Part1 = p
		w.C0 = CFrame.new(0, y, 0)
		w.C1 = CFrame.identity
		w.Parent = p
		p.Parent = model
	end
end

function SetPieces:_boxers(char: Model): Model?
	local model = Instance.new("Model")
	model.Name = "BXR_Boxers"
	local lower = char:FindFirstChild("LowerTorso") :: BasePart?
	local torso = char:FindFirstChild("Torso") :: BasePart?
	if lower then
		-- R15: the hips, then the top 70% of each upper leg
		stripes(model, lower, 0, lower.Size.Y, 0.16, 2, "BXR_Hips")
		for _, n in ipairs({ "LeftUpperLeg", "RightUpperLeg" }) do
			local leg = char:FindFirstChild(n) :: BasePart?
			if leg then stripes(model, leg, 0, leg.Size.Y * 0.7, 0.18, 5, "BXR_" .. n) end
		end
	elseif torso then
		-- R6: the bottom fifth of the torso, then the top 45% of each leg
		stripes(model, torso, torso.Size.Y * 0.78, torso.Size.Y * 0.22, 0.14, 2, "BXR_Hips")
		for _, n in ipairs({ "Left Leg", "Right Leg" }) do
			local leg = char:FindFirstChild(n) :: BasePart?
			local tag = if n == "Left Leg" then "BXR_LeftLeg" else "BXR_RightLeg"
			if leg then stripes(model, leg, 0, leg.Size.Y * 0.45, 0.16, 5, tag) end
		end
	end
	if #model:GetChildren() == 0 then
		model:Destroy()
		return nil
	end
	model.Parent = char
	return model
end

-- The preferred way. Yields. True if the heart boxers are on.
function SetPieces:_trousersByDescription(hum: Humanoid, state: any): boolean
	if hum.RigType ~= Enum.HumanoidRigType.R15 then return false end
	local ok, applied = pcall(function() return hum:GetAppliedDescription() end)
	if not ok or not applied then return false end
	local saved = applied:Clone()
	local char = state.char :: Model
	local before: { [Instance]: boolean } = {}
	for _, c in ipairs(char:GetChildren()) do before[c] = true end

	local done, err = pcall(function()
		local desc = applied:Clone()
		local keep = {}
		for _, a in ipairs(desc:GetAccessories(true)) do
			if not isLegwearType(a.AccessoryType) then table.insert(keep, a) end
		end
		table.insert(keep, {
			AssetId = HEART_BOXERS,
			AccessoryType = Enum.AccessoryType.Shorts,
			Order = 1,
			IsLayered = true,
		})
		desc:SetAccessories(keep, true)
		desc.Pants = 0
		-- the legs are the player's own skin, read off their own head
		desc.LeftLegColor = desc.HeadColor
		desc.RightLegColor = desc.HeadColor
		hum:ApplyDescription(desc)
	end)
	if not done then
		warn("[SetPieces] trousers: ApplyDescription failed, using the parts boxers: " .. tostring(err))
		-- whatever half-applied, put it back before the fallback goes on
		pcall(function() hum:ApplyDescription(saved) end)
		return false
	end
	state.mode = "description"
	state.saved = saved
	state.hum = hum
	for _, c in ipairs(char:GetChildren()) do
		if not before[c] and c:IsA("Accessory") then
			local okT, ty = pcall(function() return c.AccessoryType end)
			if okT and ty == Enum.AccessoryType.Shorts then state.boxers = c end
		end
	end
	return true
end

-- The fallback: Pants off, legs painted, part-built boxers welded on.
function SetPieces:_trousersByParts(char: Model, state: any)
	local head = char:FindFirstChild("Head") :: BasePart?
	local bc = char:FindFirstChildOfClass("BodyColors")
	local SKIN = if head then head.Color
		elseif bc then bc.HeadColor3
		else SKIN_FALLBACK
	local pants = char:FindFirstChildOfClass("Pants")
	state.pantsId = if pants then pants.PantsTemplate else nil
	if pants then pants:Destroy() end
	state.colours = {}
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") and LEG_PARTS[d.Name] then
			state.colours[d] = d.Color
			d.Color = SKIN
		end
	end
	state.boxers = self:_boxers(char)
	state.mode = "parts"
end

-- Put one victim back. Safe to call twice. Called before the apply has
-- finished it does nothing: the applying thread sees `cancelled` and calls
-- it again the moment it is done (it is pcall-guarded, so it always is).
-- The hand-removed legwear goes back LAST, after the saved description, so
-- nothing the description does can take it off again.
function SetPieces:_undoTrousers(state: any)
	if not state.applied or state.undone then return end
	state.undone = true
	local char = state.char :: Model
	if char.Parent == nil then
		-- respawned: the engine dressed the new body; the old things go
		for _, acc in ipairs(state.removed) do acc:Destroy() end
		state.restored = true
		return
	end
	if state.mode == "description" then
		pcall(function() state.hum:ApplyDescription(state.saved) end)
	elseif state.mode == "parts" then
		if state.boxers then state.boxers:Destroy() end
		for p, colour in pairs(state.colours or {}) do
			if p.Parent then p.Color = colour end
		end
		if state.pantsId then
			local p2 = Instance.new("Pants")
			p2.PantsTemplate = state.pantsId
			p2.Parent = char
		end
	end
	if char.Parent then
		for _, acc in ipairs(state.removed) do acc.Parent = char end
	end
	state.restored = true
end

function SetPieces:trousers()
	local pool = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local st = self.trouserState
		local already = st and st.victim == p.Name and not st.undone and st.char == p.Character
		if p.Character and p.Character:FindFirstChildOfClass("Humanoid") and not already then
			table.insert(pool, p)
		end
	end
	if #pool == 0 then return end
	local who = pool[self.rng:NextInteger(1, #pool)]
	local char = who.Character :: Model
	local hum = char:FindFirstChildOfClass("Humanoid") :: Humanoid

	local state = {
		victim = who.Name, char = char, removed = {} :: { Accessory },
		applied = false, cancelled = false, undone = false, restored = false,
		mode = nil :: string?, boxers = nil :: Instance?,
	}
	self.trouserState = state
	self.trouserVictim = who.Name

	-- legwear the description does not know about: off by hand, kept
	for _, d in ipairs(char:GetChildren()) do
		if d:IsA("Accessory") and isLegwear(d) then
			table.insert(state.removed, d)
			d.Parent = nil
		end
	end

	local prev = self.restoreTrousers
	self.restoreTrousers = function()
		if prev then pcall(prev) end
		state.cancelled = true
		-- ApplyDescription yields; the bell must not wait for it
		task.spawn(function() self:_undoTrousers(state) end)
		self.restoreTrousers = nil
	end

	local token = self.dressToken
	task.spawn(function()
		if not self:_trousersByDescription(hum, state) then
			self:_trousersByParts(char, state)
		end
		state.applied = true
		if state.cancelled then
			self:_undoTrousers(state)
			return
		end
		self:_banner({
			id = "TROUSERS_NAMED", label = "TROUSERS",
			text = ("%s HAS COME TO WORK WITHOUT TROUSERS"):format(Names.upperForUser(who.Name)),
			blurb = "Nobody is to mention it.",
			who = who.Name,
		}, function() return self.dressToken == token and not state.cancelled end)
	end)
end

-- ── THE BATHROOM ───────────────────────────────────────────────────
--[[
	THE BATHROOM IS SHUT, for as long as News has the toilet newspaper off.

	Driven by News:onSurfaceChanged (wired in Main), NOT by the Fortune
	banner: News is the one authority on whether the bathroom is shut, and it
	reopens at the next PREP — so it stays shut through settlement and the
	shop, "for the rest of the day". That is also why none of this is in
	`self.dressing`: the bell's _undress would take it down at the bell.

	The owner, 2026-09-29: "just puts a cone… and a sign, but the sign doesn't
	say anything. Make it add a barrier. You can't use the bathroom. And
	shut/open have no actual notification." So, measured against the doorway
	(the gap in the bathroom's south wall, x 38..44 at z 13..15, lintel from
	y 8.2; the office is the -z side):

	  * a ROW of CON_Cone across the doorway on the office side, spaced off the
	    cone's own measured width, and yellow/black HAZARD TAPE strung through
	    their tips from jamb to jamb
	  * BTH_Barrier: an invisible, COLLIDABLE, anchored part filling the gap in
	    the wall (x 37.7..44.3, z 13..15.2, y 0.4..8.2). The ONE prop in this
	    file that is meant to block. It starts 0.4 above the floor so the flood
	    can run under it, which no player can.
	  * SGN_OutOfOrder on the wall by the door, as before, now with a printed
	    face: "OUT OF / ORDER" and a hand-written "DO NOT ASK."
	  * anyone INSIDE when it shuts is moved just outside the doorway, facing
	    the office — a teleport, the only thing done to them. Nobody is locked
	    in a bathroom, and nothing else about their controls changes.
	  * a banner on shut AND on reopen (see _banner). When the shut comes from
	    Fortune's BATHROOM landing, our banner waits for Fortune's to be read
	    (the plumber's bill is on it).
]]
local BATHROOM_SIGN = CFrame.new(36.5, 3.6, 12.965)
local TAPE_YELLOW = Color3.fromRGB(245, 205, 40)

-- The printed face of the sign: a card just proud of its -Z face.
function SetPieces:_signFace(sign: Model)
	local cf, size = sign:GetBoundingBox()
	local w, h = size.X * 0.9, size.Y * 0.86
	local card = part({
		Name = "SGN_Print", Size = Vector3.new(w, h, 0.02), Transparency = 1,
		CFrame = cf * CFrame.new(0, 0, -size.Z / 2 - 0.012),
	})
	card.Parent = sign
	local PPS = 120
	local gui = Instance.new("SurfaceGui")
	gui.Name = "SGN_Text"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PPS
	gui.LightInfluence = 0.5
	gui.Parent = card
	local W, H = w * PPS, h * PPS
	local paper = Instance.new("Frame")
	paper.Size = UDim2.fromScale(1, 1)
	paper.BackgroundColor3 = WHITE
	paper.BorderSizePixel = 0
	paper.Parent = gui
	local titleSize = math.min(
		fitText("OUT OF", Enum.Font.GothamBlack, 120, W * 0.9, H * 0.3),
		fitText("ORDER", Enum.Font.GothamBlack, 120, W * 0.9, H * 0.3))
	textLabel(paper, "OUT OF", Enum.Font.GothamBlack, NAVY, UDim2.fromScale(0, 0.05), UDim2.fromScale(1, 0.3), titleSize)
	textLabel(paper, "ORDER", Enum.Font.GothamBlack, NAVY, UDim2.fromScale(0, 0.35), UDim2.fromScale(1, 0.3), titleSize)
	local rule = Instance.new("Frame")
	rule.BackgroundColor3 = NAVY
	rule.BorderSizePixel = 0
	rule.Position = UDim2.fromScale(0.12, 0.69)
	rule.Size = UDim2.new(0.76, 0, 0, math.max(math.floor(H * 0.015), 2))
	rule.Parent = paper
	local noteSize = fitText("DO NOT ASK.", Enum.Font.PermanentMarker, 80, W * 0.8, H * 0.22)
	textLabel(paper, "DO NOT ASK.", Enum.Font.PermanentMarker, INK, UDim2.fromScale(0, 0.73), UDim2.fromScale(1, 0.22), noteSize)
end

-- Players inside the bathroom (or standing in its doorway) are moved out.
function SetPieces:_evictBathroom()
	local params = self:_overlapParams()
	local rparams = self:_rayParams()
	local spots = {}
	for _, z in ipairs({ 9.6, 8.1, 6.6 }) do
		for _, dx in ipairs({ 0, -1.8, 1.8, -3.6, 3.6 }) do
			table.insert(spots, Vector3.new(DOORWAY.x + dx, 0, z))
		end
	end
	local used = 0
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if char and root then
			local p = root.Position
			if p.X > BATHROOM_BOX.x0 and p.X < BATHROOM_BOX.x1 and p.Z > DOORWAY.face - 0.1 and p.Z < BATHROOM_BOX.z1 then
				local hum = char:FindFirstChildOfClass("Humanoid")
				if hum and hum.SeatPart then
					-- 2026-10-05: SeatSafe (Sit = false until empty), never the weld
					require(script.Parent:WaitForChild("SeatSafe")).standUp(hum)
				end
				local to = spots[1]
				for i = used + 1, #spots do
					if self:_spotClear(spots[i], 2.2, params, rparams) then
						to = spots[i]
						used = i
						break
					end
				end
				local y = char:GetPivot().Position.Y
				char:PivotTo(CFrame.lookAt(Vector3.new(to.X, y, to.Z), Vector3.new(to.X, y, to.Z - 1)))
			end
		end
	end
end

function SetPieces:setBathroomShut(shut: boolean)
	local was = self.bathroomShut == true
	for _, m in ipairs(self.bathroomProps or {}) do
		if m.Parent then m:Destroy() end
	end
	self.bathroomProps = {}
	self.bathroomShut = shut
	if not shut then
		if was then
			self:_banner({
				id = "BATHROOM_OPEN", label = "THE BATHROOM",
				text = "THE BATHROOM HAS REOPENED",
				blurb = "Nobody is to discuss what happened.",
			}, function() return self.bathroomShut == false end)
		end
		return
	end

	local props = self.bathroomProps
	local sign = self:_dress("SGN_OutOfOrder", BATHROOM_SIGN, nil, true)
	if sign then
		self:_signFace(sign)
		table.insert(props, sign)
	end

	-- the row of cones, spaced off the cone's own width
	local cones = {}
	local first = self:_dress("CON_Cone", CFrame.new(DOORWAY.x, 0, DOORWAY.face - 1), nil, true)
	local cw, cd, ch = 1.2, 1.2, 2
	if first then
		local _, size = first:GetBoundingBox()
		cw, cd, ch = size.X, size.Z, size.Y
		table.insert(cones, first)
	end
	local n = 4
	local span0, span1 = DOORWAY.x0 - 0.4 + cw / 2, DOORWAY.x1 + 0.4 - cw / 2
	local coneZ = DOORWAY.face - 0.25 - cd / 2
	for i = 1, n do
		local x = span0 + (span1 - span0) * (i - 1) / (n - 1)
		local cf = CFrame.new(x, 0, coneZ) * CFrame.Angles(0, math.rad(self.rng:NextNumber(-25, 25)), 0)
		local cone = if i == 1 then first else self:_dress("CON_Cone", cf, nil, true)
		if cone then
			cone:PivotTo(cf)
			if i > 1 then table.insert(cones, cone) end
		end
	end
	for _, c in ipairs(cones) do table.insert(props, c) end

	-- hazard tape through the cone tips, jamb to jamb
	local tape = Instance.new("Model")
	tape.Name = "BTH_Tape"
	local x0, x1 = DOORWAY.x0 - 0.3, DOORWAY.x1 + 0.3
	local seg = 0.45
	local count = math.floor((x1 - x0) / seg)
	local ty = math.max(ch * 0.82, 0.9)
	local okH, PM = pcall(function() return require(Shared:WaitForChild("PropMesh", 2) :: ModuleScript) end)
	if okH and PM and PM.has("HZT_Tape") then
		-- Blender batch 19 (2026-10-17): 0.9 tiles, stretched a little to meet the jambs
		-- (at least 8: the Bathroom test counts the tape's children)
		local n = math.max(8, math.ceil((x1 - x0) / 0.9))
		local len = (x1 - x0) / n
		for i = 0, n - 1 do
			local tile = PM.clone("HZT_Tape", "HZT_Band", Vector3.zero)
			if tile then
				PM.scale(tile, Vector3.new(len / 0.9, 1, 1))
				tile:PivotTo(CFrame.new(x0 + len * (i + 0.5), ty, coneZ))
				tile.Parent = tape
			end
		end
	else
		for i = 0, count - 1 do
			part({
				Name = "BTH_TapeStripe", Size = Vector3.new(seg, 0.16, 0.03),
				CFrame = CFrame.new(x0 + seg * (i + 0.5), ty, coneZ),
				Color = if i % 2 == 0 then TAPE_YELLOW else INK,
			}).Parent = tape
		end
	end
	tape.Parent = self:_stageFolder()
	table.insert(props, tape)

	-- the barrier: the only prop here that blocks, and it is meant to
	local barrier = part({
		Name = "BTH_Barrier",
		Size = Vector3.new((DOORWAY.x1 - DOORWAY.x0) + 0.6, 7.8, 2.2),
		CFrame = CFrame.new(DOORWAY.x, 0.4 + 3.9, DOORWAY.face + 1.1),
		Transparency = 1, CanCollide = true, CanQuery = true,
	})
	barrier.Parent = self:_stageFolder()
	table.insert(props, barrier)

	-- nobody gets locked in
	self:_evictBathroom()

	if not was then
		self:_banner({
			id = "BATHROOM_SHUT", label = "THE BATHROOM",
			text = "THE BATHROOM IS CLOSED",
			blurb = "Maintenance has been called. Maintenance is not coming.",
		}, function() return self.bathroomShut == true end)
		-- maintenance is not coming. The plumber is.
		if self.trading then self:plumber() end
	end
end

-- ── THE CAST NOBODY SENT ───────────────────────────────────────────
--[[
	NpcFactory has built these every boot since 2026-09-29 and nothing ever
	cloned them (the 2026-09-30 audit). Now each has a scene to be in:

	  PLUMBER     the bathroom shuts; PLUMBER.DELAY s later he comes up in the
	              lift, stands at the cones looking at the door for LOOK s,
	              and goes back down without touching it. "THE PLUMBER HAS
	              LOOKED AT IT / He says it is not his department."
	  COURIER     THE WIRE: the courier comes out of the lift on the
	              telegraph and crosses the floor. On the land Fortune has asked Main's
	              hook whether the SEC agent is on the floor; we ask the same
	              question at the same moment. Caught: the courier stops, faces him,
	              hands up for HANDS_UP s, and is walked back to the lift.
	              Not caught: the crossing finishes and the courier leaves.
	  SUNBATHERS  the pool party's guests (POOL.SUNBATHERS of them), in
	              ordinary clothes: one sits on
	              the lounger, the rest stand in the puddles, and they go
	              home when the water drains.
	  PIZZA       the first intern of every swarm runs about with a pizza
	              box on his head (SetPieces:interns).

	All of them are colour visitors: no scene lock (the courier has to be
	able to cross DURING the SEC visit, or could never be caught), the
	lift by _liftPulse, gone at the bell with every other actor.
]]

-- Both kinds of shoulder: the R6/R15 Motor6Ds armsUp knows, and the
-- AnimationConstraints NpcFactory's catalog rigs are jointed with (their
-- joint frame is Attachment0, in the torso; see _sitOn).
local function handsUp(m: Model)
	armsUp(m)   -- both kinds since the integration pass
end

-- Out of the lift without the scene lock. nil if the bell came first.
function SetPieces:_visitor(templateName: string, alive: () -> boolean, walkSpeed: number?): Model?
	self:_liftPulse(2.5)
	task.wait(1.1)
	if not alive() then return nil end
	local m = self:_spawn(templateName, self.liftOut, FLOOR_CENTRE)
	if not m then return nil end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then d.CanCollide = false end
	end
	local hum = m:FindFirstChildOfClass("Humanoid")
	if hum and walkSpeed then hum.WalkSpeed = walkSpeed end
	return m
end

-- Back into the lift and gone. Returns false if the bell came first.
function SetPieces:_visitorLeave(m: Model, alive: () -> boolean): boolean
	local here = m:GetPivot().Position
	local nav = self:_nav(1.6, self:_roamWith(here))   -- B10: from outside ROAM too
	local path = self:_plan(nav, here, self.liftOut) or { here, self.liftOut }
	if not self:_walkPath(m, path, alive) then return false end
	self:_liftPulse(2.0)
	task.wait(0.9)
	if not alive() then return false end
	self:_walkTo(m, self.liftIn, alive, 3)
	if m.Parent then self:_despawn(m) end
	return true
end

function SetPieces:plumber(): boolean
	local PL = SP.PLUMBER or {}
	local cur = self.plumberRec
	-- one plumber at a time; a record from before the bell does not count
	if cur and not cur.gone and cur.token == self.dressToken then return false end
	local token = self.dressToken
	local rec = { model = nil :: Model?, looked = false, at = nil :: Vector3?, gone = false, token = token }
	self.plumberRec = rec
	task.spawn(function()
		local alive = function() return self.dressToken == token and self.plumberRec == rec end
		task.wait(num(PL.DELAY, 6))
		if not (alive() and self.trading and self.bathroomShut) then rec.gone = true return end
		local m = self:_visitor("NPC_Plumber", alive, num(PL.WALK_SPEED, 7))
		if not m then rec.gone = true return end
		rec.model = m
		local aliveM = function() return alive() and m.Parent ~= nil end
		-- in front of the cones, looking at the door
		local spot = Vector3.new(DOORWAY.x, 0, DOORWAY.face - 3.2)
		local nav = self:_nav(1.6)
		local path = self:_standOff(nav, self.liftOut, spot, { 0, 1.2, 2.4 }, 8)
			or self:_plan(nav, self.liftOut, spot)
			or { self.liftOut, spot }
		if not self:_walkPath(m, path, aliveM) then return end
		self:_face(m, BATHROOM_SIGN.Position, 0.5)
		rec.at = m:GetPivot().Position
		rec.looked = true
		task.wait(num(PL.LOOK, 9))
		if not aliveM() then return end
		self:_banner({
			id = "PLUMBER", label = "THE BATHROOM",
			text = "THE PLUMBER HAS LOOKED AT IT",
			blurb = "He says it is not his department.",
		}, function() return self.dressToken == token end)   -- not aliveM: he leaves before the slot frees
		self:_visitorLeave(m, aliveM)
		rec.gone = true
	end)
	return true
end

function SetPieces:courier(): boolean
	local CO = SP.COURIER or {}
	local cur = self.courierRec
	if cur and not cur.gone and cur.token == self.dressToken then return false end
	local token = self.dressToken
	local rec = { model = nil :: Model?, caught = nil :: boolean?, far = nil :: Vector3?,
		crossed = false, handsUp = false, gone = false, token = token }
	self.courierRec = rec
	task.spawn(function()
		local alive = function() return self.dressToken == token and self.courierRec == rec end
		local m = self:_visitor("NPC_Courier", alive, num(CO.WALK_SPEED, 9))
		if not m then rec.gone = true return end
		rec.model = m
		local aliveM = function() return alive() and m.Parent ~= nil end
		local walking = function() return aliveM() and rec.caught ~= true end
		-- the long way across, as far from the lift as the floor goes
		local nav = self:_nav(1.6)
		local far = self:_randomNode(nav, self.liftOut, 24) or FLOOR_CENTRE
		rec.far = far
		local path = self:_plan(nav, self.liftOut, far) or { self.liftOut, far }
		self:_walkPath(m, path, walking)
		-- across; wait there for the outcome, if it has not come yet
		local deadline = os.clock() + 8
		while aliveM() and rec.caught == nil and os.clock() < deadline do task.wait(0.2) end
		if not aliveM() then return end
		if rec.caught then
			local hum = m:FindFirstChildOfClass("Humanoid")
			if hum then hum:MoveTo(m:GetPivot().Position) end
			local agent: Model? = nil
			for _, a in ipairs(self.actors) do
				if a.Name == "SEC_Agent" and a.Parent then agent = a break end
			end
			if agent then self:_face(m, agent:GetPivot().Position, 0.4) end
			handsUp(m)
			rec.handsUp = true
			task.wait(num(CO.HANDS_UP, 4))
			if not aliveM() then return end
		else
			rec.crossed = true
		end
		self:_visitorLeave(m, aliveM)
		rec.gone = true
	end)
	return true
end

-- The pool party's guests. `flood` is poolParty's record; they go home when
-- it drains (`drainAt`), or at the bell.
local LOUNGER_SEAT = CFrame.new(0, 1.48, 1.2)   -- the cushion top (measured 1.48), back to the backrest (+Z, rises from 1.9)

function SetPieces:_poolGuests(flood: any, drainAt: number, token: number)
	local n = math.floor(num((SP.POOL or {}).SUNBATHERS, 3))
	flood.guests = {}
	local alive = function() return self.dressToken == token and self.flood == flood and os.clock() < drainAt end
	-- wait for the puddles to be chosen and the props down
	local t0 = os.clock()
	while alive() and #flood.puddles == 0 and os.clock() - t0 < 3 do task.wait(0.1) end
	local lounger: Model? = nil
	for _, m in ipairs(flood.props) do
		if m.Name == "LNG_Lounger" and m.Parent then lounger = m break end
	end
	local spots = {}
	for _, q in ipairs(flood.puddles) do
		if q.prop == nil then table.insert(spots, q.at) end
	end
	for _, q in ipairs(flood.puddles) do
		if q.prop ~= nil and q.prop ~= lounger then
			table.insert(spots, q.at + Vector3.new(q.d * 0.3, 0, 0))
		end
	end
	for i = 1, n do
		if not alive() then return end
		local tpl = if i == 1 then "NPC_Sunbather" else ("NPC_Sunbather_" .. i)
		local guest = { model = nil :: Model?, sat = false, at = nil :: Vector3?, done = false }
		table.insert(flood.guests, guest)
		task.spawn(function()
			local m = self:_visitor(tpl, alive, 10)
			if not m then guest.done = true return end
			guest.model = m
			local aliveM = function() return alive() and m.Parent ~= nil end
			local nav = self:_nav(1.6)
			if i == 1 and lounger and lounger.Parent then
				local seatCF = lounger:GetPivot() * LOUNGER_SEAT
				local seat = seatCF.Position
				local path = self:_standOff(nav, self.liftOut, Vector3.new(seat.X, 0, seat.Z), { 1.6, 2.4, 3.2 }, 8)
					or self:_plan(nav, self.liftOut, FLOOR_CENTRE)
					or { self.liftOut, FLOOR_CENTRE }
				if self:_walkPath(m, path, aliveM) then
					self:_sitOn(m, Vector3.new(seat.X, seat.Y, seat.Z), seatCF.LookVector)
					guest.sat = true
					guest.at = seat
				end
			else
				local to = spots[((i - 2) % math.max(#spots, 1)) + 1] or FLOOR_CENTRE
				local path = self:_plan(nav, self.liftOut, to) or { self.liftOut, to }
				if self:_walkPath(m, path, aliveM) then
					self:_face(m, FLOOR_CENTRE, 0.5)
					guest.at = m:GetPivot().Position
				end
			end
			-- until the water drains
			while aliveM() do task.wait(0.25) end
			if not m.Parent or self.dressToken ~= token then guest.done = true return end
			if guest.sat then
				-- her lounger goes with the water; so does she
				self:_despawn(m)
			else
				self:_visitorLeave(m, function() return self.dressToken == token and m.Parent ~= nil end)
			end
			guest.done = true
		end)
		task.wait(0.7)
	end
end

-- One pizza box on an intern's head, held there for the whole swarm.
function SetPieces:_pizzaFor(m: Model): Model?
	local lib = ServerStorage:FindFirstChild("PropLibrary")
	local tpl = lib and lib:FindFirstChild("PIZ_PizzaBox")
	local head = m:FindFirstChild("Head") :: BasePart?
	if not (tpl and head) then return nil end
	local box = tpl:Clone() :: Model
	box:ScaleTo(box:GetScale() * 0.55)
	for _, d in ipairs(box:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	box.Name = "INT_Pizza"
	box:PivotTo(CFrame.new(head.Position + Vector3.new(0, head.Size.Y, 0)) * m:GetPivot().Rotation)
	box.Parent = m
	if not self:_carry(m, box) then
		box:Destroy()
		return nil
	end
	return box
end

-- ── MORE STUPID STUFF ──────────────────────────────────────────────
--[[
	The owner, 2026-09-29: "we also need more stupid stuff… we need more fun
	stuff." Three more, each cheap, each either happening TO the players or so
	stupid it needs no setup. All cosmetic, all gone at the bell.

	BULL_SITTER   one intern comes out of the lift, walks to the bull, climbs
	              on and sits on its back, and does not get down until the
	              bell. The bull is the thing you rub for luck. He is on it.
	SPRINKLER     the fire sprinkler comes on over ONE desk — preferably one
	              somebody is sitting at — and rains on it for SECONDS. Every
	              other desk is dry.
	LOW_GRAVITY   the building loses some of its gravity for SECONDS. Done on
	              each client (SetPieceFX): workspace.Gravity is scaled from the
	              value it found and put back from that saved value. Nobody's
	              controls change; they just come down slower.
]]

-- The bull's back: a ray down onto the visible statue just behind the
-- body centre (+2.94 in face space, measured for the sunglasses).
function SetPieces:_bullSeat(): (Vector3?, Vector3?)
	local map = workspace:FindFirstChild("BrokeStreet_Map")
	local bull = map and map:FindFirstChild("BUL_BullStatue", true)
	if not bull then return nil, nil end
	local face = bull:FindFirstChild("BUL_Face", true) :: BasePart?
	local bcf, bsize = (bull :: Model):GetBoundingBox()
	local fwd = if face then flat(face.CFrame.LookVector) else flat(bcf.LookVector)
	if fwd.Magnitude < 1e-3 then fwd = Vector3.new(0, 0, -1) end
	fwd = fwd.Unit
	local centre = if face then face.CFrame:PointToWorldSpace(Vector3.new(0, 0, 2.94)) else bcf.Position
	local at = flat(centre) - fwd * 0.4
	local topY = bcf.Position.Y + bsize.Y / 2
	local skip = self:_excludeList()
	for _ = 1, 8 do
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = skip
		local hit = workspace:Raycast(Vector3.new(at.X, topY + 2, at.Z), Vector3.new(0, -(topY + 4), 0), params)
		if not hit then break end
		if hit.Instance:IsDescendantOf(bull) and hit.Instance.Transparency < 1 then
			return hit.Position, fwd
		end
		table.insert(skip, hit.Instance)
	end
	return Vector3.new(at.X, topY, at.Z), fwd
end

-- Sit `m` on `seat` (a point on a surface) facing `fwd`: legs forward, root
-- anchored. R6 hips swing about their own Z (the stock Animate sit angles);
-- R15 hips about X.
function SetPieces:_sitOn(m: Model, seat: Vector3, fwd: Vector3)
	m:SetAttribute("BSSeated", true)
	local hum = m:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.AutoRotate = false
		local animator = hum:FindFirstChildOfClass("Animator")
		if animator then
			for _, tr in ipairs(animator:GetPlayingAnimationTracks()) do tr:Stop(0) end
		end
	end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("Motor6D") then
			if d.Name == "Right Hip" then
				d.C0 = d.C0 * CFrame.Angles(0, 0, math.pi / 2)
			elseif d.Name == "Left Hip" then
				d.C0 = d.C0 * CFrame.Angles(0, 0, -math.pi / 2)
			elseif d.Name == "RightHip" or d.Name == "LeftHip" then
				d.C0 = d.C0 * CFrame.Angles(math.pi / 2, 0, 0)
			end
		elseif d:IsA("AnimationConstraint") and (d.Name == "RightHip" or d.Name == "LeftHip") then
			-- NpcFactory's catalog rigs joint their limbs with AnimationConstraints,
			-- not Motor6Ds; the joint's frame is its Attachment0 (in LowerTorso)
			local a0 = d.Attachment0
			if a0 then
				PoseTag.mark(a0)
				a0.CFrame = a0.CFrame * CFrame.Angles(math.pi / 2, 0, 0)
			end
		end
	end
	local root = m:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then return end
	root.Anchored = true
	local p = m:GetPivot().Position
	m:PivotTo(CFrame.lookAt(p, p + fwd))
	-- the seat of the trousers on the surface: the lowest point of the
	-- torso, plus half a leg's thickness for the legs now lying forward
	local torso = (m:FindFirstChild("Torso") or m:FindFirstChild("LowerTorso")) :: BasePart?
	local leg = (m:FindFirstChild("Right Leg") or m:FindFirstChild("RightUpperLeg")) :: BasePart?
	local bottom = if torso then root.Position.Y - (torso.Position.Y - torso.Size.Y / 2) else 1
	local lift = if leg then math.min(leg.Size.X, leg.Size.Z) / 2 else 0.2
	local want = Vector3.new(seat.X, seat.Y + bottom + lift, seat.Z)
	m:PivotTo(m:GetPivot() + (want - root.Position))
end

-- `dress(model)`, if given, is called on the intern the moment he is out of
-- the lift and before he walks (Pranks' goblin uses it). It may yield.
function SetPieces:bullSitter(dress: ((Model) -> ())?): boolean
	local cur = self.sitter
	if cur and cur.model and cur.model.Parent then return false end   -- he is already up there
	local seat, fwd = self:_bullSeat()
	if not seat or not fwd then
		warn("[SetPieces] BUL_BullStatue not found — nobody to sit on")
		return false
	end
	local rec = { model = nil :: Model?, sat = false, seat = seat, fwd = fwd, dressed = false }
	self.sitter = rec
	local token = self.dressToken
	task.spawn(function()
		local alive = function() return self.dressToken == token and self.sitter == rec end
		self:_liftPulse(2.5)
		task.wait(1.1)
		if not alive() then return end
		local m = self:_spawn("INT_Intern", self.liftOut, FLOOR_CENTRE)
		if not m then return end
		rec.model = m
		if dress then
			local ok, err = pcall(dress, m)
			if not ok then warn("[SetPieces] bullSitter dress failed: " .. tostring(err)) end
			rec.dressed = ok
			if not alive() then return end
		end
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") then d.CanCollide = false end
		end
		local hum = m:FindFirstChildOfClass("Humanoid")
		if hum then hum.WalkSpeed = 12 end
		local aliveM = function() return alive() and m.Parent ~= nil end
		local nav = self:_nav(1.6)
		local path = self:_standOff(nav, self.liftOut, seat, { 1.6, 2.4, 3.2, 4.2 }, 8)
			or self:_plan(nav, self.liftOut, FLOOR_CENTRE)
			or { self.liftOut, FLOOR_CENTRE }
		if not self:_walkPath(m, path, aliveM) then return end
		self:_face(m, seat, 0.4)
		task.wait(0.4)
		if not aliveM() then return end
		-- up he goes, and there he stays until the bell
		self:_sitOn(m, seat, fwd)
		rec.sat = true
	end)
	return true
end

function SetPieces:sprinkler(seconds: number?)
	local S = SP.SPRINKLER or {}
	local secs = seconds or num(S.SECONDS, 15)
	local desks = self:_desks()
	if #desks == 0 then return end
	-- a desk somebody is sitting at, if anybody is
	local pick = desks[self.rng:NextInteger(1, #desks)]
	local map = workspace:FindFirstChild("BrokeStreet_Map")
	local occupied = {}
	for _, d in ipairs(map and map:GetDescendants() or {}) do
		if d:IsA("VehicleSeat") and d.Occupant and Players:GetPlayerFromCharacter(d.Occupant.Parent) then
			table.insert(occupied, d.Position)
		end
	end
	if #occupied > 0 then
		local seatPos = occupied[self.rng:NextInteger(1, #occupied)]
		local best = math.huge
		for _, dk in ipairs(desks) do
			local dd = flat(dk.top.Position - seatPos).Magnitude
			if dd < best then best, pick = dd, dk end
		end
	end
	local top = pick.top :: BasePart
	local surface = surfaceOf(top)
	local c = top.Position
	-- Straight up from the desk top hits the MONITOR first (measured: the
	-- sprinkler hung at screen height). Step past anything within 5 studs of
	-- the desk until the ray meets the ceiling proper.
	local rp = self:_rayParams()
	local skip = table.clone(rp.FilterDescendantsInstances)
	local hit = nil
	for _ = 1, 8 do
		hit = workspace:Raycast(Vector3.new(c.X, surface + 0.5, c.Z), Vector3.new(0, 40, 0), rp)
		if not hit or hit.Position.Y >= surface + 5 then break end
		table.insert(skip, hit.Instance)
		rp.FilterDescendantsInstances = skip
	end
	local ceiling = if hit then hit.Position.Y else surface + 8
	local height = math.max(ceiling - 0.35 - surface, 2)

	local group: { Instance } = {}
	local head = part({
		Name = "SPR_Head", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 0.55, 0.55),
		CFrame = CFrame.new(c.X, ceiling - 0.15, c.Z) * CFrame.Angles(0, 0, math.pi / 2),
		Color = METAL, Material = Enum.Material.Metal,
	})
	head.Parent = self:_stageFolder()
	-- Blender batch 19 (2026-10-17): the sprinkler over the Parts disc (SPR_Head keeps
	-- the nozzle, the spray and the test's name)
	local okS, PM = pcall(function() return require(Shared:WaitForChild("PropMesh", 2) :: ModuleScript) end)
	local sprM = okS and PM and PM.clone("SPR_MeshHead", "SPR_M_Plate", Vector3.new(0, -0.0225, 0))
	if sprM then
		sprM:PivotTo(CFrame.new(c.X, ceiling, c.Z))
		PM.material(sprM, Enum.Material.Metal)
		local bulb = sprM:FindFirstChild("SPR_M_Bulb", true)
		if bulb and bulb:IsA("BasePart") then
			bulb.Material = Enum.Material.Glass
			bulb.Transparency = 0.2
		end
		sprM.Parent = head
		head.Transparency = 1
	end
	self:_track(head, group)
	local att = Instance.new("Attachment")
	att.Name = "SPR_Nozzle"
	att.Parent = head
	att.WorldCFrame = CFrame.new(c.X, ceiling - 0.35, c.Z)   -- world-aligned: Bottom is straight down

	-- spray that just covers the desk top and stops at it
	local halfW = math.max(top.Size.X, top.Size.Z) / 2
	local spread = math.deg(math.atan(halfW / height))
	local v, gdrop = 16, 40
	local life = (-v + math.sqrt(v * v + 2 * gdrop * height)) / gdrop
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "SPR_Spray"
	pe.EmissionDirection = Enum.NormalId.Bottom
	pe.SpreadAngle = Vector2.new(spread, spread)
	pe.Speed = NumberRange.new(v * 0.85, v * 1.15)
	pe.Acceleration = Vector3.new(0, -gdrop, 0)
	pe.Lifetime = NumberRange.new(life * 0.9, life * 1.02)
	pe.Rate = 380
	pe.Size = NumberSequence.new(0.1)
	pe.Squash = NumberSequence.new(2)
	pe.Orientation = Enum.ParticleOrientation.VelocityParallel
	pe.Color = ColorSequence.new(Color3.fromRGB(200, 228, 255))
	pe.Transparency = NumberSequence.new(0.25, 0.55)
	pe.LightEmission = 0.25
	pe.Enabled = true
	pe.Parent = att

	self.sprinklerAt = { head = head, top = top, desk = pick.model, emitter = pe }
	self:_undressAfter(secs, group)
end

function SetPieces:lowGravity(seconds: number?)
	local G = SP.LOW_GRAVITY or {}
	self:_fx({ kind = "lowGravity", seconds = seconds or num(G.SECONDS, 14), factor = num(G.FACTOR, 0.3) })
end

-- ── inputs ─────────────────────────────────────────────────────────

-- Every MarketEvent payload Fortune fires.
function SetPieces:onFortune(payload: any)
	if typeof(payload) ~= "table" then return end
	-- the banner slot: what Fortune has on screen, whether or not we act on it
	if payload.phase == "land" then
		self.fortuneBusyUntil = math.max(self.fortuneBusyUntil or 0,
			os.clock() + (tonumber(payload.hold) or (HOLD - 0.5)) + 0.3)
	elseif payload.phase == "telegraph" then
		-- the land that follows it too: a banner of ours in between would be
		-- replaced two seconds later and never read
		self.fortuneBusyUntil = math.max(self.fortuneBusyUntil or 0,
			os.clock() + (tonumber(payload.inSeconds) or 3) + HOLD + 0.3)
	end
	if not self.trading then return end
	local id, phase = payload.id, payload.phase
	if id == "FORTUNE_INTERN_SWARM" and phase == "land" then
		-- on LAND, not telegraph: the banner says they are coming and THEN the
		-- door bursts open. The other two arrive on the warning because dread
		-- is the point there; here the surprise is.
		self:interns(SP.INTERNS and SP.INTERNS.COUNT or 6,
			SP.INTERNS and SP.INTERNS.SECONDS or 14)

	--[[
		The colour slate. All of these land on LAND rather than on the
		telegraph, for the same reason the interns do: the visitors arrive on
		the warning because dread is the point there, and here the surprise is.
		You read "THE FLOOR HAS BEEN REDECORATED" and THEN there is a flamingo.
	]]
	elseif id == "FORTUNE_POOL_PARTY" and phase == "land" then
		self:poolParty()
	elseif id == "FORTUNE_BULL_DRESSED" and phase == "land" then
		self:bullDressed()
	elseif id == "FORTUNE_CHIMP" and phase == "land" then
		self:chimp(false)
	elseif id == "FORTUNE_CHIMP_BACK" and phase == "land" then
		self:chimp(true)
	elseif id == "FORTUNE_CHIMP_BAND" and phase == "land" then
		self:chimpBand()
	elseif id == "FORTUNE_GOLDFISH" and phase == "land" then
		self:goldfish()
	elseif id == "FORTUNE_CHAIR_THIEF" and phase == "land" then
		self:chairThief()
	elseif id == "FORTUNE_WET_FLOOR" and phase == "land" then
		self:wetFloor()
	elseif id == "FORTUNE_LIGHTS_OUT" and phase == "land" then
		self:lightsOut()
	elseif id == "FORTUNE_TROUSERS" and phase == "land" then
		self:trousers()
	elseif id == "FORTUNE_BULL_SITTER" and phase == "land" then
		self:bullSitter()
	elseif id == "FORTUNE_SPRINKLER" and phase == "land" then
		self:sprinkler()
	elseif id == "FORTUNE_LOW_GRAVITY" and phase == "land" then
		self:lowGravity()

	elseif id == "FORTUNE_WIRE" then
		-- the courier crosses on the warning; the land decides how it ends, by the
		-- same question Main's caught hook asks Fortune at the same moment
		if phase == "telegraph" then
			self:courier()
		elseif phase == "land" then
			local rec = self.courierRec
			if not rec or rec.gone then
				self:courier()
				rec = self.courierRec
			end
			if rec and rec.caught == nil then rec.caught = self.scene == "SEC" end
		end

	elseif id == "FORTUNE_SEC_LOBBY" and phase == "telegraph" then
		self:_secLobby()
	elseif id == "FORTUNE_NOISE_COPS" then
		if phase == "telegraph" then
			self:_copsArrive()
		elseif phase == "end" then
			self:_copsLeave()
		end
	end
end

--[[
	A news post, as the SERVER record (with signal/effects). Decide whether it
	airs on the TV. Only `text`, `display`, `handle` and `source` ever leave
	here — the same fields the phone feed already shows — and the decision is
	made so that it carries no information about `signal`; see bigShare.
]]
function SetPieces:onNewsPost(record: any)
	if typeof(record) ~= "table" then return end
	-- OCT3 PLAYTEST W5: a Floor Desk bulletin always takes the podium. News
	-- books the feed around it (NEWS_BULLETIN.TV_GAP), so nothing is on air.
	-- It does not touch lastBroadcast: the Tramp cooldown is its own clock.
	if record.bulletin == true then
		self.lastBulletin = os.clock()
		local NB = (Config :: any).NEWS_BULLETIN or {}
		self.remote:FireAllClients({
			kind = "broadcast",
			display = record.display,
			handle = record.handle,
			text = record.text,
			hold = NB.HOLD or 8,
		})
		table.insert(self.fxLog, { at = os.clock(), kind = "bulletin", p = { text = record.text } })
		return
	end
	if record.source ~= (BC.SOURCE or "TRAMP") then return end
	local now = os.clock()
	if now - self.lastBroadcast < (BC.COOLDOWN or 45) then return end
	-- OCT3 PLAYTEST W5: never cut over a bulletin still on the podium
	if now - (self.lastBulletin or -math.huge) < (((Config :: any).NEWS_BULLETIN or {}).HOLD or 8) then return end

	local air
	if record.signal then
		air = maxMove(record.effects) >= (BC.MIN_MOVE or 0.05)
	else
		air = self.rng:NextNumber() < self.broadcastShare
	end
	if not air then return end

	self.lastBroadcast = now
	self.remote:FireAllClients({
		kind = "broadcast",
		display = record.display,
		handle = record.handle,
		text = record.text,
		hold = BC.HOLD or 9,
	})
end

function SetPieces:onPhase(phase: string, _payload: any)
	local trading = phase == Config.PHASE.TRADING
	if self.trading and not trading then
		-- the bell: nobody stays for the shop
		self:_clearStage()
		self.cops = nil
		self.copToken = nil
		self.leaving = false
		self.remote:FireAllClients({ kind = "broadcastEnd" })
	end
	self.trading = trading
end

function SetPieces:playerCount(): number
	return #Players:GetPlayers()
end

--[[
	EVENTS BATCH (2026-10-02): the cuffs, the raccoon, the mentor, spooky
	season and the TV throwback live in Services/SetPiecesMemes, an extension
	of this class (not a sibling service). It is handed the helpers this file
	keeps local. Guarded: if it fails, every scene above still runs.
]]
do
	local ext = script.Parent:FindFirstChild("SetPiecesMemes")
	if ext then
		local ok, err = pcall(function()
			local install = require(ext) :: any
			install(SetPieces, {
				part = part, flat = flat, yawAlong = yawAlong, num = num, SP = SP, Names = Names,
				FLOOR_CENTRE = FLOOR_CENTRE, NAVY = NAVY, GOLD = GOLD, WHITE = WHITE, INK = INK, METAL = METAL,
			})
		end)
		if not ok then warn("[SetPieces] SetPiecesMemes failed to install: " .. tostring(err)) end
	end
end

-- OCT3 LANE C1: GRR MONDAYS, ANOTHER MANGO, REPLY ALL (Services/OfficeComedy).
-- Guarded the same way: if it fails, everything above still runs.
do
	local ext = script.Parent:FindFirstChild("OfficeComedy")
	if ext then
		local ok, err = pcall(function()
			local install = require(ext) :: any
			install(SetPieces, {
				part = part, flat = flat, num = num, Names = Names, FLOOR_CENTRE = FLOOR_CENTRE,
			})
		end)
		if not ok then warn("[SetPieces] OfficeComedy failed to install: " .. tostring(err)) end
	end
end

-- OCT3 LANE C2: FIRE DRILL, THE HR MEETING, THE ELEVATOR (Services/OfficeDrills).
-- Guarded the same way: if it fails, everything above still runs.
do
	local ext = script.Parent:FindFirstChild("OfficeDrills")
	if ext then
		local ok, err = pcall(function()
			local install = require(ext) :: any
			install(SetPieces, {
				part = part, flat = flat, yawAlong = yawAlong, num = num, Names = Names,
				FLOOR_CENTRE = FLOOR_CENTRE, NAVY = NAVY, GOLD = GOLD, WHITE = WHITE, INK = INK, METAL = METAL,
			})
		end)
		if not ok then warn("[SetPieces] OfficeDrills failed to install: " .. tostring(err)) end
	end
end

-- OCT3 LANE L3b: THE LEAVING DO, the FBI agents for the boat card, the POOL
-- costume (Services/SetPiecesParty). Guarded the same way.
do
	local ext = script.Parent:FindFirstChild("SetPiecesParty")
	if ext then
		local ok, err = pcall(function()
			local install = require(ext) :: any
			install(SetPieces, {
				part = part, flat = flat, num = num, FLOOR_CENTRE = FLOOR_CENTRE,
				NAVY = NAVY, GOLD = GOLD, WHITE = WHITE,
			})
		end)
		if not ok then warn("[SetPieces] SetPiecesParty failed to install: " .. tostring(err)) end
	end
end

-- OCT6 F6: the owner's outfits — the hazmat crew, the ambient intern, the
-- HR cape (Services/OfficeOutfits). Last: it wraps grrMondays / hrMeeting /
-- onPhase from the extensions above. Guarded the same way.
do
	local ext = script.Parent:FindFirstChild("OfficeOutfits")
	if ext then
		local ok, err = pcall(function()
			local install = require(ext) :: any
			install(SetPieces, { part = part, flat = flat, num = num, FLOOR_CENTRE = FLOOR_CENTRE })
		end)
		if not ok then warn("[SetPieces] OfficeOutfits failed to install: " .. tostring(err)) end
	end
end

return SetPieces
