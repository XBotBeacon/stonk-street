--!nonstrict
--[[
	══ OCT6 F1 — WHEN A LIQUIDATION GETS WHICH BEAT (the rules) ═════════
	The owner (2026-10-06): "LIQUIDATE ME and BULLET TIME look good. But we
	need a more concise system on when they pop up and when you actually get
	dragged to the elevator." Before, EVERY liquidation was the whole beat.
	Now each real liquidation (Trade -> onTradeClosed) is exactly one of
	these, decided by shared/LiquidationRules with Config.BODIES.LIQUIDATION:

	  NONE   no body beat at all when, for that player,
	           - their last beat started under COOLDOWN (60) s ago, or
	           - a camera beat / staging holds them: THE ELEVATOR, THE GROUP
	             PHOTO, THE ASSEMBLE SHOT, an arrest (Main's camera provider),
	             an anchored body (any staged hold), THE CRAWL, or a beat of
	             theirs still running.
	  SMALL  everything else that is not BIG: limp on the spot for
	         SMALL_SECONDS (2.5), the oof, back up. No bullet time, no interns.
	  BIG    lost >= BIG_MIN_LOSS ($500) AND (>= BIG_SHARE (8%) of the Bank
	         it came out of OR opened at >= BIG_LEVERAGE (x25)): the record
	         scratch, BULLET TIME, limp BIG_SECONDS (4) on the spot, back up.
	  DRAG   a BIG one that is ALSO >= DRAG_SHARE (20%) of the Bank or
	         >= DRAG_LEVERAGE (x100), their WORST liquidation of the day so
	         far, and their first drag today (DRAG_PER_DAY 1): the whole beat
	         - bullet time, the ragdoll, two interns, the lift.
	Every beat (small, big, drag) starts the 60 s cooldown and is a bad
	moment for the EventDirector (`liquidating`). The rest of the game hears
	every liquidation as before (LIQUIDATION FACE, the boss fight, the
	director's LIQUIDATION_COOLDOWN). `liquidate(plr, closed)` called
	directly (the dev panel's LIQUIDATE ME, the Sounds suite) is still the
	whole beat; pass opts.tier for another. `liqLog` holds every decision.

	Bodies — the slapstick body lane (OCT3, lane A). "Roblox players love
	ragdolls." Four events, all NATURAL (no top banner): a body, a prop, a
	sound, a camera move.

	══ THE API OTHER LANES CALL ════════════════════════════════════════
	This module is its own singleton: requiring it from ANY server module
	gives the one live instance, no wiring needed for the ragdoll itself.

	    local Bodies = require(ServerScriptService.Server.Services.Bodies)
	    Bodies:ragdoll(target, seconds?, opts?) -> boolean
	        target   a Player, a username, or a rig Model (NPC rigs work too:
	                 NpcFactory's catalog R15 rigs with AnimationConstraint +
	                 BallSocket joints, Motor6D R15 and R6 player bodies)
	        seconds  how long limp (default 5, capped at BODIES.RAGDOLL.MAX_SECONDS)
	        opts     { push = Vector3? }  an extra shove (studs/s) as it goes limp
	        Limp at once, out of any seat, then restored exactly (joints,
	        collisions, physical properties, humanoid flags, network owner)
	        and stood back up. Calling it again on a limp body extends it.
	    Bodies:unragdoll(target) -> boolean       stand them up now
	    Bodies:isRagdolled(target) -> boolean
	    Bodies:ragdollHold(target) -> (() -> ())? keep a limp body limp until
	                 the returned release() is called (still capped by MAX)
	Everything a ragdoll does is undone at the bell, on respawn and on leave
	whoever started it.

	══ THE FOUR ═════════════════════════════════════════════════════════
	RAGDOLL      A liquidation (Trade -> Main -> onTradeClosed): after BULLET
	             TIME the trader goes limp and slides out of the chair onto
	             the floor. Two interns come out of the lift, take an ankle
	             each and drag them to the lift. They can still trade from
	             the floor (the terminal does not care where you are).
	BULLET TIME  On the same liquidation, before the ragdoll: the liquidated
	             player's camera orbits them slowly while their red loss
	             numbers fly past like bullets; everybody else sees the
	             numbers. They do not dodge. Client half: client/Bodies.client;
	             the plan (timings, paths) is shared/BulletTime, so it is
	             tested here even though the render-step camera is not.
	THE CRAWL    One free vend in VEND_CHANCE is an expired energy drink (best
	             before 2019). Drink it and your legs lock for SECONDS: you
	             can only crawl, low and slow, to your terminal. Teammates
	             get a PICK UP prompt on you and carry you over the shoulder.
	THE SNEEZE   Once on some days somebody sneezes — an NPC, or a player's
	             body jerks forward — and the loose desk props near them blow
	             everywhere with real physics, plus a handful of papers.
	             Sound from Config.SOUNDS.SNEEZE_ID (0 = silent). Props never
	             collide with players (BS_Actors), are frozen where they land
	             after SETTLE, and are put back exactly at the bell.
	             Playtest 2026-10-03: and the nearest desk FLIPS — up, over,
	             upside down on its own footprint; monitor, keyboard, phone,
	             bin tumble off its ends onto the floor. Anchored and tweened
	             (never physics), BS_Actors while flipped, restored exactly at
	             the bell. See Bodies:_flipDesk.

	══ WIRED BY MAIN AS ═════════════════════════════════════════════════
	    local bodies = Bodies.new()
	    bodies:setStage(setPieces)                  -- the interns, the lift, the nav
	    bodies:setDayLossesProvider(fn(username) -> { number })
	    bodies:setQuietProvider(fn() -> boolean)    -- true while the test runner runs
	    interactables:setSnackHooks(vend, eat)      -- the expired energy drink
	    trade:onClosed(function(c) bodies:onTradeClosed(c) end)
	    round:addPhaseListener(function(p) bodies:onPhase(p) end)
	Studio/dev: bodies:devFire(id, username?) -> string, bodies:clearAll()
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config) :: any
local Remotes = require(Shared.Remotes) :: any
local Names = require(Shared.Names) :: any
local ActorCollision = require(Shared.ActorCollision) :: any
local BulletTime = require(Shared.BulletTime) :: any
-- OCT6 F1: which beat a liquidation gets (pure; tools/liquidation_check)
local LiquidationRules: any = (function()
	local ok, mod = pcall(function() return require(Shared:WaitForChild("LiquidationRules", 5) :: ModuleScript) end)
	return if ok then mod else nil
end)()
local Defs = require(Shared.InteractDefs) :: any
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
-- integration pass: server poses held visible on every machine (shared/PoseTag)
local PoseTag: any = (function()
	local ok, mod = pcall(function() return require(Shared:WaitForChild("PoseTag", 5) :: ModuleScript) end)
	return if ok and mod then mod else { mark = function() end }
end)()

local B = Config.BODIES or {}
local RAG = B.RAGDOLL or {}
local DRAG = B.DRAG or {}
local BT = B.BULLET_TIME or {}
local CRAWL = B.CRAWL or {}
local SNZ = B.SNEEZE or {}
local LIQ = B.LIQUIDATION or {}

local FOLDER = "BrokeStreet_Bodies"
local PAPER = Color3.fromRGB(245, 245, 242)
local CAN_GREEN = Color3.fromRGB(122, 196, 46)

local function num(v: any, default: number): number
	local n = tonumber(v)
	return if n then n else default
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- ═════════════════════════════════════════════════════════════════════
-- bodies: finding the character, its joints, its floor
-- ═════════════════════════════════════════════════════════════════════
local function charOf(target: any): (Model?, Player?)
	if typeof(target) == "string" then
		local p = Players:FindFirstChild(target)
		if p and p:IsA("Player") then return p.Character, p end
		return nil, nil
	end
	if typeof(target) ~= "Instance" then return nil, nil end
	if target:IsA("Player") then return target.Character, target end
	if target:IsA("Model") then return target, Players:GetPlayerFromCharacter(target) end
	return nil, nil
end

local function aliveHum(char: Model?): Humanoid?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return nil end
	return hum
end

local function partOf(a: Attachment?): BasePart?
	local p = a and a.Parent
	return if p and p:IsA("BasePart") then p else nil
end

-- The two parts a body joint joins (Motor6D or the new AnimationConstraint).
local function jointParts(j: Instance): (BasePart?, BasePart?)
	if j:IsA("Motor6D") then return j.Part0, j.Part1 end
	if j:IsA("AnimationConstraint") then return partOf(j.Attachment0), partOf(j.Attachment1) end
	return nil, nil
end

local function isRootPart(p: BasePart?): boolean
	return p ~= nil and p.Name == "HumanoidRootPart"
end

-- A joint between two body parts of THIS character (not a tool grip, not an
-- accessory weld). The root joint is kept: the root part rides along with
-- the lower torso, and the body collapses around it.
local function bodyJoint(char: Model, j: Instance): boolean
	if not (j:IsA("Motor6D") or j:IsA("AnimationConstraint")) then return false end
	local p0, p1 = jointParts(j)
	if not p0 or not p1 then return false end
	if p0.Parent ~= char or p1.Parent ~= char then return false end
	if isRootPart(p0) or isRootPart(p1) then return false end
	return true
end

-- How far each joint may bend, by name (degrees: cone, twist).
local function limitsFor(name: string): (number, number)
	if name:find("Neck") then return 40, 35 end
	if name:find("Shoulder") then return 85, 60 end
	if name:find("Elbow") or name:find("Knee") then return 70, 10 end
	if name:find("Hip") then return 70, 35 end
	if name:find("Waist") then return 30, 20 end
	if name:find("Wrist") or name:find("Ankle") then return 35, 15 end
	return 60, 30
end

local function floorBelow(char: Model, from: Vector3): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ex = { char }
	local f = workspace:FindFirstChild(FOLDER)
	if f then table.insert(ex, f) end
	params.FilterDescendantsInstances = ex
	params.RespectCanCollide = true
	local hit = workspace:Raycast(from + Vector3.new(0, 1.5, 0), Vector3.new(0, -14, 0), params)
	return hit and hit.Position.Y or nil
end

-- the root joint's frame: (holder, key) so holder[key] is a CFrame
local function rootFrame(char: Model): (Instance?, string?)
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("Motor6D") and (d.Name == "Root" or d.Name == "RootJoint") then return d, "C0" end
	end
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("AnimationConstraint") and (d.Name == "Root" or d.Name == "RootJoint") and d.Attachment0 then
			return d.Attachment0, "CFrame"
		end
	end
	return nil, nil
end

-- the root frame pitched by `angle` about the root part's X, round its own
-- point (negative = forward; -90 degrees is lying face down, head first)
local function pitched(orig: CFrame, angle: number): CFrame
	return CFrame.new(orig.Position) * CFrame.Angles(angle, 0, 0) * orig.Rotation
end

-- ═════════════════════════════════════════════════════════════════════
-- the service
-- ═════════════════════════════════════════════════════════════════════
local Bodies = {}
Bodies.__index = Bodies

local the: any = nil

function Bodies.new()
	if the then return the end
	local self = setmetatable({}, Bodies)
	the = self
	self.rng = (function() local ok, r = pcall(function() return (require(script.Parent:FindFirstChild("EventDirector") :: any) :: any).seeded("Bodies") end) return if ok and r then r else Random.new() end)() -- 2026-10-05: seeded per service, never constant
	self.trading = false
	self.dayToken = 0
	self.rag = {} :: { [Model]: any }        -- limp bodies, by character
	self.crawls = {} :: { [string]: any }    -- crawlers, by username
	self.liquidating = {} :: { [string]: boolean }
	-- OCT6 F1: the liquidation rules' memory, by username
	self.liqDay = {} :: { [string]: any }        -- { day, worst, dragged }
	self.liqLastBeat = {} :: { [string]: number } -- os.clock() of their last beat
	self.liqLog = {} :: { any }
	self.bankProvider = nil :: any
	self.cameraBusyProvider = nil :: any
	self.sneezeRec = nil :: any              -- the props out of place right now
	self.stage = nil :: any
	self.dayLosses = nil :: any
	self.quietProvider = nil :: any
	self.testMode = false                    -- the Bodies suite turns the quiet off for itself
	-- what the tests read back
	self.ragLog = {} :: { any }
	self.bulletLog = {} :: { any }
	self.dragLog = {} :: { any }
	self.crawlLog = {} :: { any }
	self.sneezeLog = {} :: { any }

	local folder = ReplicatedStorage:FindFirstChild("Remotes")
	local ev = folder and folder:FindFirstChild("BodiesEvent")
	if folder and not ev then
		ev = Instance.new("RemoteEvent")
		ev.Name = "BodiesEvent"
		ev.Parent = folder
	end
	self.remote = ev
	self.market = Remotes.get("MarketEvent")
	ActorCollision.setup()

	Players.PlayerRemoving:Connect(function(plr) self:_playerLeaving(plr) end)
	local function watch(plr: Player)
		plr.CharacterRemoving:Connect(function(char) self:_characterGone(plr, char) end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, p in ipairs(Players:GetPlayers()) do watch(p) end
	return self
end

-- `Bodies:x()` called on the module itself means the singleton
local function me(self: any): any
	if self == Bodies or self == nil then return Bodies.new() end
	return self
end
Bodies.get = function() return Bodies.new() end

function Bodies:setStage(sp: any) self = me(self); self.stage = sp end
function Bodies:setDayLossesProvider(fn: any) self = me(self); self.dayLosses = fn end
function Bodies:setQuietProvider(fn: any) self = me(self); self.quietProvider = fn end
-- OCT6 F1: the Bank (for the share rules) and "is a camera beat holding them"
function Bodies:setBankProvider(fn: any) self = me(self); self.bankProvider = fn end
function Bodies:setCameraBusyProvider(fn: any) self = me(self); self.cameraBusyProvider = fn end

function Bodies:_quiet(): boolean
	if self.testMode then return false end
	local q = self.quietProvider
	if not q then return false end
	local ok, res = pcall(q)
	return ok and res == true
end

-- OCT4 P2: the EventDirector (Services/EventDirector), or nil (then every
-- roll is allowed, as before). devFire and `force` never ask it.
local function director(): any?
	local ok, d = pcall(function()
		local m = script.Parent:FindFirstChild("EventDirector")
		return if m then (require(m) :: any).get() else nil
	end)
	return if ok then d else nil
end

local function logTo(list: { any }, entry: any)
	entry.at = os.clock()
	table.insert(list, entry)
	if #list > 40 then table.remove(list, 1) end
end

function Bodies:_folder(): Folder
	local f = workspace:FindFirstChild(FOLDER)
	if not f then
		f = Instance.new("Folder")
		f.Name = FOLDER
		f.Parent = workspace
	end
	return f :: Folder
end

function Bodies:_toast(plr: Player, text: string)
	self.market:FireClient(plr, { phase = "toast", id = "BODIES_TOAST", text = text, hold = 3.6 })
end

-- ═════════════════════════════════════════════════════════════════════
-- RAGDOLL
-- ═════════════════════════════════════════════════════════════════════
-- 2026-10-05: out of a seat the one safe way (Services/SeatSafe). Destroying
-- the SeatWeld here could leave hum.SeatPart stuck on the chair for good.
local SeatSafe = require(script.Parent:WaitForChild("SeatSafe"))
local function unseat(hum: Humanoid)
	SeatSafe.standUp(hum)
end

function Bodies:ragdoll(target: any, seconds: number?, opts: any?): boolean
	self = me(self)
	local char, plr = charOf(target)
	local hum = aliveHum(char)
	if not char or not hum then return false end
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then return false end
	local secs = math.clamp(num(seconds, 5), 0.3, num(RAG.MAX_SECONDS, 40))
	local now = os.clock()

	local rec = self.rag[char]
	if rec then
		rec.untilAt = math.max(rec.untilAt, now + secs)
		return true
	end

	-- a crawler / a carried body goes limp from where it is
	if plr and self.crawls[plr.Name] then
		self:_putDown(self.crawls[plr.Name])
	end
	-- somebody being carried BY this body is dropped
	for _, c in pairs(self.crawls) do
		if c.carry and c.carry.by == char then self:_putDown(c) end
	end

	local wasSeated = hum.SeatPart ~= nil
	local seatCF = if hum.SeatPart then hum.SeatPart.CFrame else nil
	-- A player's own client re-sits a body lying on a seat the instant the
	-- weld goes (measured: SeatWeld back, Seated, 2026-10-03), so the seat is
	-- Disabled (takes nobody) until restore. 2026-10-05: only AFTER it is
	-- empty (SeatSafe) — Disabling an occupied seat, or destroying its weld,
	-- could leave hum.SeatPart stuck on it until a respawn.
	local seat: any = nil
	local seatWas = nil
	if wasSeated then
		local sr = SeatSafe.standUp(hum, { disable = true })
		if sr and sr.seatWas ~= nil then
			seat, seatWas = sr.seat, sr.seatWas
		end
		-- the stand-up yields (a frame, usually): somebody may have got here first
		if self.rag[char] then
			SeatSafe.restore(sr)
			self.rag[char].untilAt = math.max(self.rag[char].untilAt, os.clock() + secs)
			return true
		end
		if not aliveHum(char) then
			SeatSafe.restore(sr)
			return false
		end
	end
	local seatedWas = hum:GetStateEnabled(Enum.HumanoidStateType.Seated)
	pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Seated, false) end)
	if hum.Sit then hum.Sit = false end

	rec = {
		model = char, plr = plr, hum = hum, root = root,
		untilAt = now + secs, holds = 0, token = 0,
		joints = {} :: { any },       -- { inst, enabled }
		sockets = {} :: { any },      -- the rig's own BallSockets: { inst, enabled }
		parts = {} :: { any },        -- { part, canCollide, cpp }
		added = {} :: { Instance },
		humWas = {
			RequiresNeck = hum.RequiresNeck,
			BreakJointsOnDeath = hum.BreakJointsOnDeath,
			PlatformStand = hum.PlatformStand,
			AutoRotate = hum.AutoRotate,
		},
		seat = seat, seatWas = seatWas,
		seatedWas = seatedWas,
		rootAnchored = root.Anchored,
		rootCollide = root.CanCollide,
		started = now,
	}
	self.rag[char] = rec
	rec.token = (self.ragTokens or 0) + 1
	self.ragTokens = rec.token

	hum.RequiresNeck = false
	hum.BreakJointsOnDeath = false
	hum.AutoRotate = false

	-- the rig's own BallSockets (catalog rigs carry one per joint), by the
	-- pair of attachments they join
	local own: { [Attachment]: { BallSocketConstraint } } = {}
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BallSocketConstraint") and d.Attachment0 then
			own[d.Attachment0] = own[d.Attachment0] or {}
			table.insert(own[d.Attachment0], d)
		end
	end

	for _, j in ipairs(char:GetDescendants()) do
		if bodyJoint(char, j) then
			local p0, p1 = jointParts(j)
			table.insert(rec.joints, { inst = j, enabled = (j :: any).Enabled })
			local a0, a1
			if j:IsA("Motor6D") then
				a0 = Instance.new("Attachment")
				a0.Name = "BS_RagA0"
				a0.CFrame = j.C0
				a0.Parent = p0
				a1 = Instance.new("Attachment")
				a1.Name = "BS_RagA1"
				a1.CFrame = j.C1
				a1.Parent = p1
				table.insert(rec.added, a0)
				table.insert(rec.added, a1)
			else
				a0, a1 = (j :: any).Attachment0, (j :: any).Attachment1
			end
			-- reuse the rig's own socket if it has one on this pair
			local reuse = nil
			for _, s in ipairs(own[a0] or {}) do
				if s.Attachment1 == a1 then reuse = s break end
			end
			if not reuse then
				for _, s in ipairs(own[a1] or {}) do
					if s.Attachment1 == a0 then reuse = s break end
				end
			end
			if reuse then
				table.insert(rec.sockets, { inst = reuse, enabled = reuse.Enabled })
				reuse.Enabled = true
			else
				local cone, twist = limitsFor(j.Name)
				local s = Instance.new("BallSocketConstraint")
				s.Name = "BS_RagSocket"
				s.Attachment0 = a0
				s.Attachment1 = a1
				s.LimitsEnabled = true
				s.UpperAngle = cone
				s.TwistLimitsEnabled = true
				s.TwistLowerAngle = -twist
				s.TwistUpperAngle = twist
				s.Parent = p1
				table.insert(rec.added, s)
			end
			local nc = Instance.new("NoCollisionConstraint")
			nc.Name = "BS_RagNoCollide"
			nc.Part0 = p0
			nc.Part1 = p1
			nc.Parent = p1
			table.insert(rec.added, nc)
			local jj: any = j
			jj.Enabled = false
		end
	end

	-- limbs collide with the floor (so nothing sinks), slide, and are light
	-- enough for two interns
	local cpp = PhysicalProperties.new(num(RAG.DENSITY, 0.3), num(RAG.FRICTION, 0.06), 0, 100, 1)
	for _, p in ipairs(char:GetChildren()) do
		if p:IsA("BasePart") and p ~= root then
			table.insert(rec.parts, { part = p, canCollide = p.CanCollide, cpp = p.CustomPhysicalProperties, anchored = p.Anchored })
			p.CanCollide = true
			p.CustomPhysicalProperties = cpp
			p.Anchored = false
		end
	end
	root.CanCollide = false
	root.Anchored = false

	-- the server simulates the body (so the drag and the rope agree on
	-- every screen), and the humanoid stops standing it up
	for _, p in ipairs(char:GetChildren()) do
		if p:IsA("BasePart") then
			pcall(function() p:SetNetworkOwner(nil) end)
		end
	end
	hum.PlatformStand = true
	pcall(function() hum:ChangeState(Enum.HumanoidStateType.Physics) end)
	char:SetAttribute("BSRagdoll", true)

	-- out of the chair: forward and down, the top half going back
	local fwd = flat(root.CFrame.LookVector)
	if fwd.Magnitude < 0.1 then fwd = Vector3.new(0, 0, -1) end
	fwd = fwd.Unit
	local push = (opts and typeof(opts.push) == "Vector3") and opts.push
		or (fwd * num(RAG.SLIDE_PUSH, 11) * (if wasSeated then 1 else 0.35) + Vector3.new(0, -2, 0))
	root.AssemblyLinearVelocity = push
	local upper = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
	local head = char:FindFirstChild("Head")
	if upper and upper:IsA("BasePart") then
		upper.AssemblyLinearVelocity = push * 0.6 - fwd * 4 + Vector3.new(0, 2, 0)
	end
	if head and head:IsA("BasePart") then
		head.AssemblyLinearVelocity = -fwd * 6 + Vector3.new(0, 3, 0)
	end

	logTo(self.ragLog, { who = if plr then plr.Name else char.Name, seconds = secs, seated = wasSeated,
		joints = #rec.joints, sockets = #rec.sockets, made = #rec.added, seat = seatCF })

	-- the watch: stand them up when the time is up and nobody holds them
	task.spawn(function()
		local claimAt = 0
		while self.rag[char] == rec do
			-- Ownership is per assembly, and the limbs only become their own
			-- assemblies a step after the joints let go; a new assembly of a
			-- player's character goes straight back to that player (measured:
			-- the feet owned by the client, the ropes slack). So it is claimed
			-- again until it sticks, and checked while limp.
			if rec.plr and os.clock() >= claimAt then
				claimAt = os.clock() + 0.25
				for _, p in ipairs(char:GetChildren()) do
					if p:IsA("BasePart") and not p.Anchored then
						pcall(function()
							if p:GetNetworkOwner() ~= nil and p.AssemblyRootPart == p then p:SetNetworkOwner(nil) end
						end)
					end
				end
			end
			local hardEnd = rec.started + num(RAG.MAX_SECONDS, 40)
			if os.clock() >= hardEnd or (os.clock() >= rec.untilAt and rec.holds <= 0) then
				self:unragdoll(char)
				break
			end
			task.wait(0.1)
		end
	end)
	return true
end

function Bodies:ragdollHold(target: any): (() -> ())?
	self = me(self)
	local char = charOf(target)
	local rec = char and self.rag[char]
	if not rec then return nil end
	rec.holds += 1
	local done = false
	return function()
		if done then return end
		done = true
		rec.holds -= 1
	end
end

function Bodies:isRagdolled(target: any): boolean
	self = me(self)
	local char = charOf(target)
	return char ~= nil and self.rag[char] ~= nil
end

function Bodies:unragdoll(target: any): boolean
	self = me(self)
	local char = charOf(target)
	local rec = char and self.rag[char]
	if not rec then return false end
	self.rag[char] = nil

	for _, inst in ipairs(rec.added) do
		pcall(function() inst:Destroy() end)
	end
	for _, j in ipairs(rec.joints) do
		if j.inst.Parent then (j.inst :: any).Enabled = j.enabled end
	end
	for _, s in ipairs(rec.sockets) do
		if s.inst.Parent then s.inst.Enabled = s.enabled end
	end
	for _, p in ipairs(rec.parts) do
		if p.part.Parent then
			p.part.CanCollide = p.canCollide
			p.part.CustomPhysicalProperties = p.cpp
			p.part.Anchored = p.anchored
		end
	end
	local hum, root = rec.hum, rec.root
	if root.Parent then
		root.CanCollide = rec.rootCollide
	end
	if hum.Parent then
		for k, v in pairs(rec.humWas) do
			pcall(function() (hum :: any)[k] = v end)
		end
		pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Seated, rec.seatedWas ~= false) end)
	end
	if rec.seat and rec.seatWas ~= nil and rec.seat.Parent then
		rec.seat.Disabled = rec.seatWas
	end
	if char.Parent and root.Parent then
		-- back on its feet where it lies, facing the way it was sliding
		local pos = root.Position
		local look = flat(root.CFrame.LookVector)
		if look.Magnitude < 0.1 then look = flat(root.CFrame.UpVector) end
		if look.Magnitude < 0.1 then look = Vector3.new(0, 0, -1) end
		local floor = floorBelow(char, pos) or (pos.Y - 1)
		local up = if hum.RigType == Enum.HumanoidRigType.R15 then hum.HipHeight + root.Size.Y / 2 else 3
		local at = Vector3.new(pos.X, floor + up + 0.05, pos.Z)
		char:PivotTo(CFrame.lookAt(at, at + look.Unit))
		for _, p in ipairs(char:GetChildren()) do
			if p:IsA("BasePart") then
				p.AssemblyLinearVelocity = Vector3.zero
				p.AssemblyAngularVelocity = Vector3.zero
			end
		end
		pcall(function() hum:ChangeState(Enum.HumanoidStateType.GettingUp) end)
		if rec.rootAnchored then root.Anchored = true end
		if rec.plr and rec.plr.Parent == Players and not root.Anchored then
			pcall(function() root:SetNetworkOwner(rec.plr) end)
		end
		char:SetAttribute("BSRagdoll", false)
	end
	return true
end

-- ═════════════════════════════════════════════════════════════════════
-- BULLET TIME, then RAGDOLL, then the drag (a liquidation)
-- ═════════════════════════════════════════════════════════════════════
function Bodies:bulletTime(plr: Player, closed: any?): any
	self = me(self)
	local net = closed and tonumber(closed.net) or nil
	local pct = closed and tonumber(closed.pctOnMargin) or nil
	local day = {}
	if self.dayLosses then
		local ok, res = pcall(self.dayLosses, plr.Name)
		if ok and typeof(res) == "table" then day = res end
	end
	local packet = {
		kind = "bulletTime",
		who = plr.Name,
		seconds = num(BT.SECONDS, 3.4),
		orbitDeg = num(BT.ORBIT_DEG, 210),
		radius = num(BT.RADIUS, 8.5),
		height = num(BT.HEIGHT, 1.6),
		numbers = num(BT.NUMBERS, 9),
		miss = num(BT.MISS, 1.6),
		seed = self.rng:NextInteger(1, 2 ^ 30),
		texts = BulletTime.texts(net, pct, day),
	}
	if self.remote then self.remote:FireAllClients(packet) end
	local char = plr.Character
	packet.sound = sfx("BULLET_TIME", char and char:FindFirstChild("Head")) ~= nil
	logTo(self.bulletLog, { who = plr.Name, packet = packet })
	return packet
end

function Bodies:onTradeClosed(closed: any)
	self = me(self)
	if typeof(closed) ~= "table" or not closed.liquidated then return end
	if RAG.ON_LIQUIDATION == false or not self.trading or self:_quiet() then return end
	local pos = closed.position
	local who = pos and pos.openedBy
	local plr = typeof(who) == "string" and Players:FindFirstChild(who) or nil
	if not plr or not plr:IsA("Player") then return end
	self:liquidate(plr, closed, { rules = true })   -- OCT6 F1: by the rules
end

-- OCT6 F1: what holds this player right now (a camera beat, a staged hold)
function Bodies:_heldBy(plr: Player): string?
	if self.liquidating[plr.Name] then return "their own beat" end
	local char = plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root and root.Anchored then return "a staged hold" end
	if self.crawls[plr.Name] then return "the crawl" end
	local fn = self.cameraBusyProvider
	if fn then
		local ok, why = pcall(fn, plr)
		if ok and why ~= nil and why ~= false then return tostring(why) end
	end
	return nil
end

-- OCT6 F1: the rules (shared/LiquidationRules). Returns tier, why, the input.
function Bodies:liquidationTier(plr: Player, closed: any?, force: string?): (string, string, any)
	self = me(self)
	local pos = closed and closed.position
	local net = closed and tonumber(closed.net) or 0
	local bankAfter = nil
	if self.bankProvider then
		local ok, b = pcall(self.bankProvider)
		if ok and tonumber(b) then bankAfter = tonumber(b) end
	end
	local mem = self.liqDay[plr.Name]
	if not mem or mem.day ~= self.dayToken then
		mem = { day = self.dayToken, worst = 0, dragged = 0 }
		self.liqDay[plr.Name] = mem
	end
	local input = {
		loss = math.max(-net, 0),
		bankAfter = bankAfter,
		leverage = pos and tonumber(pos.leverage) or nil,
		now = os.clock(),
		lastBeatAt = self.liqLastBeat[plr.Name],
		worstToday = mem.worst,
		draggedToday = mem.dragged,
		busy = self:_heldBy(plr),
		force = force,
	}
	if not LiquidationRules then
		return (if force then force else "drag"), "no LiquidationRules module", input
	end
	local tier, why = LiquidationRules.decide(input, LIQ)
	return tier, why, input
end

--[[
	A liquidation's beat; yields in a thread of its own. opts:
	  rules = true   decide the tier by the rules (a real liquidation)
	  tier  = "small" | "big" | "drag"   use this one (default "drag": the
	                 whole beat, as the dev panel and the old callers expect)
	Returns true when a beat started.
]]
function Bodies:liquidate(plr: Player, closed: any?, opts: any?): boolean
	self = me(self)
	local o = opts or {}
	if self.liquidating[plr.Name] then
		logTo(self.liqLog, { who = plr.Name, tier = "none", why = "their own beat is running" })
		return false
	end
	if not aliveHum(plr.Character) then return false end
	local force = if o.rules then nil else (o.tier or "drag")
	local tier, why, input = self:liquidationTier(plr, closed, force)
	local mem = self.liqDay[plr.Name]
	if mem and input.loss > mem.worst then mem.worst = input.loss end
	logTo(self.liqLog, { who = plr.Name, tier = tier, why = why, loss = input.loss,
		leverage = input.leverage, bankAfter = input.bankAfter })
	if tier == "none" then return false end
	if tier == "drag" and mem then mem.dragged += 1 end
	self.liqLastBeat[plr.Name] = os.clock()
	self.liquidating[plr.Name] = true
	local token = self.dayToken
	if tier == "small" then
		-- OCT6 OWNER (2026-10-06): seated at the desk, a SMALL one stays in
		-- the chair — a slump over the desk (EmotePoses LIQ_SLUMP), the oof,
		-- back up. LIQ.SMALL_SEATED = "ragdoll" brings the old slide back.
		local hum = aliveHum(plr.Character)
		if hum and hum.SeatPart and tostring(LIQ.SMALL_SEATED or "slump") == "slump" then
			local okE, E = pcall(function() return require(script.Parent:WaitForChild("MechanicsEmotes", 2) :: ModuleScript) end)
			if okE and E and E.notifyAll and E.EMOTES and E.EMOTES.LIQ_SLUMP then
				local secs = num(LIQ.SMALL_SECONDS, 2.5) + 1
				local okP, h = pcall(E.play, plr.Character, "LIQ_SLUMP", secs)
				if okP and h then
					sfx("LIQUIDATED_DROP", plr.Character and plr.Character:FindFirstChild("Head"))
					logTo(self.liqLog, { who = plr.Name, tier = "small", why = "seated: slump in the chair" })
					self.liqSlumps = (self.liqSlumps or 0) + 1
					task.delay(secs, function()
						if self.liquidating[plr.Name] then self.liquidating[plr.Name] = nil end
					end)
					return true
				end
			end
		end
		-- limp on the spot, the oof, back up
		task.spawn(function()
			local ok, err = pcall(function()
				if self:ragdoll(plr, num(LIQ.SMALL_SECONDS, 2.5)) then
					sfx("LIQUIDATED_DROP", plr.Character and plr.Character:FindFirstChild("Head"))
					local char = plr.Character
					local give = os.clock() + num(LIQ.SMALL_SECONDS, 2.5) + 3
					while char and self.rag[char] and os.clock() < give and self.dayToken == token do task.wait(0.1) end
				end
			end)
			if not ok then warn("[Bodies] small liquidation failed: " .. tostring(err)) end
			self.liquidating[plr.Name] = nil
		end)
		return true
	end
	task.spawn(function()
		local ok, err = pcall(function()
			-- the record scratch: everything stops, then BULLET TIME
			local head = plr.Character and plr.Character:FindFirstChild("Head")
			if sfx("LIQUIDATION", head) then
				task.wait(num((Config.SOUND_USE or {}).SCRATCH_LEAD, 0.45))
				if self.dayToken ~= token or plr.Parent ~= Players then return end
			end
			local packet = self:bulletTime(plr, closed)
			task.wait(packet.seconds)
			if self.dayToken ~= token or not self.trading or plr.Parent ~= Players then return end
			if tier == "big" then
				-- OCT6 F1: BIG without the drag: limp on the spot, then up
				if not self:ragdoll(plr, num(LIQ.BIG_SECONDS, 4)) then return end
				sfx("LIQUIDATED_DROP", plr.Character and plr.Character:FindFirstChild("Head"))
				local char = plr.Character
				local give = os.clock() + num(LIQ.BIG_SECONDS, 4) + 3
				while char and self.rag[char] and os.clock() < give and self.dayToken == token do task.wait(0.1) end
				self:_injure(plr, tier, token)   -- OCT6 OWNER: the arm cast, once they are up
				return
			end
			if not self:ragdoll(plr, num(RAG.MAX_SECONDS, 40)) then return end
			sfx("LIQUIDATED_DROP", plr.Character and plr.Character:FindFirstChild("Head"))
			local release = self:ragdollHold(plr)
			self:_dragToLift(plr)
			local rec = plr.Character and self.rag[plr.Character]
			if rec then rec.untilAt = os.clock() + num(RAG.GET_UP, 1) end
			if release then release() end
			self:_injure(plr, tier, token)   -- OCT6 OWNER: the arm cast, once they are up
		end)
		if not ok then warn("[Bodies] liquidation beat failed: " .. tostring(err)) end
		self.liquidating[plr.Name] = nil
	end)
	return true
end

--[[
	OCT6 OWNER (the five new items): "people can get fake injured too".
	After a BIG or DRAG liquidation (Config.OUTFITS.INJURY.ON), once they are
	back up, the arm cast (NpcFactory kind ARM_CAST, a layered shirt) till
	the bell. Through Pranks.live's stack, so it is restored exactly and
	comes off with everything else at the bell / run end; a respawn or a
	leave drops it with the body. No banner. An R6 body cannot wear layered
	clothing: skipped quietly. `injuryLog` keeps every outcome (tests).
]]
function Bodies:_injure(plr: Player, tier: string, token: number)
	self.injuryLog = self.injuryLog or {}
	local inj = (Config.OUTFITS or {}).INJURY
	if type(inj) ~= "table" or not inj.ENABLED or not (inj.ON or {})[tier] then return end
	task.spawn(function()
		local entry = { who = plr.Name, tier = tier, on = false, why = "" }
		local ok, err = pcall(function()
			local char = plr.Character
			local give = os.clock() + num(inj.UP_WAIT, 10)
			while char and self.rag[char] and os.clock() < give and self.dayToken == token do task.wait(0.1) end
			if self.dayToken ~= token or not self.trading then entry.why = "the bell" return end
			if plr.Parent ~= Players or plr.Character ~= char then entry.why = "left or respawned" return end
			if char and self.rag[char] then entry.why = "still down" return end
			local hum = aliveHum(char)
			if not hum then entry.why = "dead" return end
			if hum.RigType ~= Enum.HumanoidRigType.R15 then entry.why = "R6" return end
			local m = script.Parent:FindFirstChild("Pranks")
			local P = m and (require(m :: ModuleScript) :: any).live
			if not P then entry.why = "no Pranks" return end
			entry.on = P:wear(plr, "ARM_CAST", "INJURY") == true
			entry.why = if entry.on then "on" else "did not go on"
			-- the bell came while it went on: straight off again
			if entry.on and (self.dayToken ~= token or not self.trading) then
				P:take(plr.Name, "INJURY")
				entry.on = false
				entry.why = "the bell (taken off)"
			end
		end)
		if not ok then
			entry.why = "error: " .. tostring(err)
			warn("[Bodies] the arm cast: " .. tostring(err))
		end
		logTo(self.injuryLog, entry)
	end)
end

local function limb(char: Model, r15: string, r6: string): BasePart?
	local p = char:FindFirstChild(r15) or char:FindFirstChild(r6)
	return if p and p:IsA("BasePart") then p else nil
end

-- Two interns out of the lift, an ankle each, back to the lift. Yields.
function Bodies:_dragToLift(plr: Player): boolean
	local sp = self.stage
	local char = plr.Character
	local rec = char and self.rag[char]
	if not sp or not rec or not sp._visitor or not sp.liftOut then return false end
	local token = self.dayToken
	local function alive(): boolean
		return self.dayToken == token and self.trading and self.rag[char] == rec and char.Parent ~= nil
	end
	local log = { who = plr.Name, interns = 0, reached = false, atLift = nil :: number?, ropes = 0 }
	logTo(self.dragLog, log)
	-- FINAL RUNS (2026-10-23): why a drag ended, for the test's failure line.
	-- Bodies/liquidation failed once alone (10-23: "ended 70.95 studs from the
	-- lift" after only 24.6 s, so the haul never ran) and has passed every
	-- other time; this names the cause next time. Diagnostics only.
	local function whyNot(): string
		if self.dayToken ~= token then return "the day changed" end
		if not self.trading then return "not trading" end
		if self.rag[char] ~= rec then return "the ragdoll ended" end
		if char.Parent == nil then return "the body is gone" end
		return "alive"
	end

	local interns = {}
	for _ = 1, 2 do
		local m = sp:_visitor("INT_Intern", alive, 14)
		if m then table.insert(interns, m) end
		if not alive() then break end
	end
	log.interns = #interns
	if #interns == 0 or not alive() then
		for _, m in ipairs(interns) do if m.Parent then sp:_despawn(m) end end
		return false
	end
	rec.interns = interns

	local feet = { limb(char, "RightFoot", "Right Leg"), limb(char, "LeftFoot", "Left Leg") }
	local torso = limb(char, "UpperTorso", "Torso") or rec.root
	local okNav, nav = pcall(function() return sp:_nav(1.6) end)
	if not okNav then nav = nil end
	local function route(from: Vector3, to: Vector3, ignore: Instance?): { Vector3 }
		if nav then
			local ok, path = pcall(function() return sp:_plan(nav, from, to, ignore) end)
			if ok and path then return path end
		end
		return { from, to }
	end

	-- to the feet, both at once
	local arrived = 0
	for i, m in ipairs(interns) do
		task.spawn(function()
			local foot = feet[i] or feet[1] or rec.root
			local away = flat(foot.Position - torso.Position)
			away = if away.Magnitude > 0.1 then away.Unit else Vector3.new(0, 0, 1)
			local spot = flat(foot.Position + away * 1.4)
			local from = flat(m:GetPivot().Position)
			pcall(function() sp:_walkPath(m, route(from, spot, char), alive) end)
			arrived += 1
		end)
	end
	local give = os.clock() + 18
	while arrived < #interns and alive() and os.clock() < give do task.wait(0.1) end
	if not alive() then return false end
	log.reached = true
	log.arrived = arrived -- FINAL RUNS (2026-10-23): fewer than log.interns = the 18 s give ran out

	-- an ankle each
	for i, m in ipairs(interns) do
		local hand = limb(m, if i == 1 then "RightHand" else "LeftHand", if i == 1 then "Right Arm" else "Left Arm")
		local foot = feet[i] or feet[1]
		if hand and foot then
			local a0 = Instance.new("Attachment")
			a0.Name = "BS_DragHand"
			a0.Parent = hand
			local a1 = Instance.new("Attachment")
			a1.Name = "BS_DragAnkle"
			a1.Parent = foot
			local rope = Instance.new("RopeConstraint")
			rope.Name = "BS_DragRope"
			rope.Attachment0 = a0
			rope.Attachment1 = a1
			rope.Length = num(DRAG.ROPE, 1.2)
			rope.Visible = false
			rope.Parent = foot
			table.insert(rec.added, a1)
			table.insert(rec.added, rope)
			table.insert(rec.added, a0)
			log.ropes += 1
		end
		local h = m:FindFirstChildOfClass("Humanoid")
		if h then h.WalkSpeed = num(DRAG.WALK_SPEED, 6) end
	end
	task.wait(0.4)

	-- to the lift. A humanoid's walk cannot pull a body round a desk (measured
	-- 2026-10-03: both interns stood still for 14 s with the ropes taut), so
	-- the interns are hauled like the chimp: root anchored, moved every frame
	-- along the planned path, the walk animation playing. An anchored hand
	-- on a rope pulls whatever is on the other end.
	local liftOut: Vector3 = sp.liftOut
	local okWide, wide = pcall(function() return sp:_nav(2.6) end)
	local pathNav = if okWide then wide else nav
	local path = { flat(interns[1]:GetPivot().Position), flat(liftOut) }
	if pathNav then
		local okP, pp = pcall(function() return sp:_plan(pathNav, path[1], path[2], nil) end)
		if okP and pp then path = pp end
	end
	local movers = {}
	for k, m in ipairs(interns) do
		local r = m:FindFirstChild("HumanoidRootPart") :: BasePart?
		local h = m:FindFirstChildOfClass("Humanoid")
		if r and h then
			r.Anchored = true
			local animator = h:FindFirstChildOfClass("Animator")
			local track = nil
			if animator then
				local a = Instance.new("Animation")
				a.AnimationId = m:GetAttribute("WalkAnim") or "rbxassetid://507777826"
				local okT, tr = pcall(function() return animator:LoadAnimation(a) end)
				if okT and tr then
					track = tr
					tr.Looped = true
					tr:Play(0.2)
					tr:AdjustSpeed(num(DRAG.WALK_SPEED, 6) / 12)
				end
			end
			table.insert(movers, { m = m, root = r, y = r.Position.Y, side = if k == 1 then 0 else 1.4, track = track })
		end
	end
	local speed = num(DRAG.WALK_SPEED, 6)
	local stop = os.clock() + num(DRAG.TIMEOUT, 26)
	local yaw = nil
	for k = 1, #path - 1 do
		local a, bb = flat(path[k]), flat(path[k + 1])
		local seg = bb - a
		local len = seg.Magnitude
		if len > 0.05 then
			local dir = seg / len
			local sideV = dir:Cross(Vector3.yAxis)
			local s0 = 0
			while s0 < len and alive() and os.clock() < stop do
				local dt = task.wait()
				s0 = math.min(s0 + speed * dt, len)
				local want = math.atan2(-dir.X, -dir.Z)
				yaw = if yaw then yaw + math.clamp((((want - yaw) + math.pi) % (2 * math.pi)) - math.pi, -6 * dt, 6 * dt) else want
				for _, mv in ipairs(movers) do
					if mv.m.Parent then
						local p = a + dir * s0 + sideV * mv.side - dir * (mv.side * 0.6)
						mv.m:PivotTo(CFrame.new(p.X, mv.y, p.Z) * CFrame.Angles(0, yaw, 0))
					end
				end
			end
		end
		if not alive() or os.clock() >= stop then break end
	end
	log.path = #path
	log.ended = if not alive() then "stopped: " .. whyNot() elseif os.clock() >= stop then "timeout" else "path done"
	task.wait(0.6)   -- the body catches up
	for _, mv in ipairs(movers) do
		if mv.track then mv.track:Stop(0.2) end
		if mv.root.Parent then mv.root.Anchored = false end
	end
	if char.Parent and rec.root.Parent then
		log.atLift = flat(rec.root.Position - liftOut).Magnitude
	end

	-- let go, into the lift, gone
	for _, inst in ipairs(rec.added) do
		if inst.Name == "BS_DragRope" or inst.Name == "BS_DragAnkle" or inst.Name == "BS_DragHand" then
			pcall(function() inst:Destroy() end)
		end
	end
	for _, m in ipairs(interns) do
		task.spawn(function()
			local okLeave = pcall(function() sp:_visitorLeave(m, function() return self.dayToken == token and self.trading end) end)
			if not okLeave and m.Parent then m:Destroy() end
		end)
	end
	rec.interns = nil
	return log.atLift ~= nil
end

-- ═════════════════════════════════════════════════════════════════════
-- THE CRAWL
-- ═════════════════════════════════════════════════════════════════════

-- Interactables' vend hook: sometimes the snack is the expired energy drink
function Bodies:onVend(_plr: Player, snack: BasePart, force: boolean?)
	self = me(self)
	if not force and (self:_quiet() or self.rng:NextNumber() >= num(CRAWL.VEND_CHANCE, 0.15)) then return end
	-- OCT4 P2: the expired can only turns up at a good moment (ambient: no
	-- budget). Refused, it is a normal snack.
	if not force then
		local d = director()
		if d and not d:request("CRAWL", nil, { ambient = true }) then return end
	end
	snack.Name = "SNK_EnergyDrink"
	snack.Size = Vector3.new(0.5, 0.95, 0.5)
	snack.Color = CAN_GREEN
	snack.Material = Enum.Material.SmoothPlastic
	snack:SetAttribute("BSExpired", true)
	-- Batch 12: the Blender can (lime, black bands, lid and ring pull),
	-- welded over the snack, which keeps its physics and the label
	if PropMesh and PropMesh.attach("SNK_Can", snack, { ref = "SNK_CanBody" }) then
		snack.Transparency = 1
	end
	snack:SetAttribute("BSPromptAction", "DRINK IT")
	snack:SetAttribute("BSPromptObject", ("ENERGY DRINK · BEST BEFORE %d"):format(num(CRAWL.YEAR, 2019)))
	-- the label, round the can, at a fixed pixel density (scales with the world)
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local g = Instance.new("SurfaceGui")
		g.Name = "BS_CanLabel"
		g.Face = face
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 120
		g.LightInfluence = 0
		g.Parent = snack
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Size = UDim2.fromScale(1, 1)
		l.TextWrapped = true
		l.TextScaled = true
		l.Font = Enum.Font.GothamBlack
		l.TextColor3 = Color3.fromRGB(20, 20, 22)
		l.Text = ("ENERGY\nBB %d"):format(num(CRAWL.YEAR, 2019))
		l.Parent = g
	end
end

-- Interactables' eat hook
function Bodies:onEat(plr: Player, attrs: any)
	self = me(self)
	if typeof(attrs) ~= "table" or attrs.BSExpired ~= true then return end
	-- OCT4 P2: they chose to drink it; recorded so the next random event
	-- spaces after the crawl rather than landing on it
	local d = director()
	if d then d:note("CRAWL") end
	self:crawl(plr)
end

function Bodies:isCrawling(target: any): boolean
	self = me(self)
	local _, plr = charOf(target)
	return plr ~= nil and self.crawls[plr.Name] ~= nil
end

function Bodies:crawl(target: any, seconds: number?): boolean
	self = me(self)
	local char, plr = charOf(target)
	local hum = aliveHum(char)
	if not char or not plr or not hum then return false end
	if self.crawls[plr.Name] then return true end
	if self.rag[char] then return false end
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local holder, key = rootFrame(char)
	if not root or not holder or not key then return false end
	unseat(hum)
	-- the stand-up yields (a frame, usually): look again
	if self.crawls[plr.Name] then return true end
	if self.rag[char] or not aliveHum(char) then return false end

	local orig: CFrame = (holder :: any)[key]
	local rec = {
		plr = plr, char = char, hum = hum, root = root,
		holder = holder, key = key, orig = orig,
		was = {
			WalkSpeed = hum.WalkSpeed, JumpPower = hum.JumpPower, JumpHeight = hum.JumpHeight,
			HipHeight = hum.HipHeight,
		},
		set = {},
		untilAt = os.clock() + num(seconds, num(CRAWL.SECONDS, 30)),
		carry = nil :: any,
		token = self.dayToken,
	}
	self.crawls[plr.Name] = rec

	-- face down, head first, low
	local pose = pitched(orig, -math.pi / 2)
	local h: any = holder
	if key == "CFrame" then PoseTag.mark(holder, orig) end
	h[key] = pose
	rec.set.pose = pose
	if hum.RigType == Enum.HumanoidRigType.R15 then
		local hip = math.max(0.55 - orig.Position.Y - root.Size.Y / 2, 0)
		hum.HipHeight = hip
		rec.set.HipHeight = hip
	end
	hum.WalkSpeed = num(CRAWL.WALK_SPEED, 4)
	hum.JumpPower = 0
	hum.JumpHeight = 0
	rec.set.WalkSpeed = hum.WalkSpeed
	char:SetAttribute("BSCrawling", true)
	sfx("BODY_DROP", root)

	-- teammates can pick you up
	local torso = limb(char, "UpperTorso", "Torso") or root
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "BS_CarryPrompt"
	prompt.ActionText = "PICK UP"
	prompt.ObjectText = Names.upperForUser(plr.Name)
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = torso
	rec.prompt = prompt
	prompt.Triggered:Connect(function(by: Player)
		if by == plr then return end
		local c = self.crawls[plr.Name]
		if c ~= rec then return end
		if rec.carry then
			if rec.carry.byPlr == by then self:_putDown(rec) end
		else
			self:carry(by, plr)
		end
	end)

	logTo(self.crawlLog, { who = plr.Name, seconds = rec.untilAt - os.clock() })
	self:_toast(plr, ("IT WAS FROM %d."):format(num(CRAWL.YEAR, 2019)))

	task.spawn(function()
		while self.crawls[plr.Name] == rec do
			local c = rec.carry
			if c and os.clock() >= c.untilAt then self:_putDown(rec) end
			if os.clock() >= rec.untilAt then
				self:endCrawl(plr)
				break
			end
			task.wait(0.2)
		end
	end)
	return true
end

function Bodies:endCrawl(target: any): boolean
	self = me(self)
	local char, plr = charOf(target)
	local name = if plr then plr.Name elseif typeof(target) == "string" then target else nil
	local rec = name and self.crawls[name]
	if not rec then return false end
	if rec.carry then self:_putDown(rec) end
	self.crawls[name] = nil
	if rec.prompt then rec.prompt:Destroy() end
	local hum = rec.hum
	-- put back only what is still ours: a costume that re-applied the body
	-- since has its own (correct) values
	if rec.holder.Parent and (rec.holder :: any)[rec.key] == rec.set.pose then
		(rec.holder :: any)[rec.key] = rec.orig
	end
	if hum.Parent then
		if rec.set.HipHeight == nil or math.abs(hum.HipHeight - rec.set.HipHeight) < 1e-3 then hum.HipHeight = rec.was.HipHeight end
		if math.abs(hum.WalkSpeed - rec.set.WalkSpeed) < 1e-3 then hum.WalkSpeed = rec.was.WalkSpeed end
		if hum.JumpPower == 0 then hum.JumpPower = rec.was.JumpPower end
		if hum.JumpHeight == 0 then hum.JumpHeight = rec.was.JumpHeight end
	end
	if rec.char.Parent then
		rec.char:SetAttribute("BSCrawling", nil)
		-- up off the floor to standing height so the legs do not start in it
		local root = rec.root
		if root.Parent and not root.Anchored then
			local floor = floorBelow(rec.char, root.Position)
			if floor and hum.RigType == Enum.HumanoidRigType.R15 then
				local y = floor + hum.HipHeight + root.Size.Y / 2 + 0.05
				if root.Position.Y < y then
					root.CFrame = root.CFrame + Vector3.new(0, y - root.Position.Y, 0)
				end
			end
		end
	end
	return true
end

-- A teammate (a Player, or any rig Model for the tests) carries a crawler
-- over the shoulder.
function Bodies:carry(by: any, crawler: any): boolean
	self = me(self)
	local byChar, byPlr = charOf(by)
	local _, plr = charOf(crawler)
	local rec = plr and self.crawls[plr.Name]
	if not rec or rec.carry or not byChar or not aliveHum(byChar) then return false end
	if byChar == rec.char or self.rag[byChar] or self.rag[rec.char] then return false end
	-- nobody carries two, and a crawler cannot carry
	if byPlr and self.crawls[byPlr.Name] then return false end
	for _, c in pairs(self.crawls) do
		if c.carry and c.carry.by == byChar then return false end
	end
	local byRoot = byChar:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not byRoot then return false end

	local saved = {}
	for _, d in ipairs(rec.char:GetDescendants()) do
		if d:IsA("BasePart") then
			table.insert(saved, { part = d, massless = d.Massless, canCollide = d.CanCollide })
			d.Massless = true
			d.CanCollide = false
		end
	end
	local hum = rec.hum
	local wasPS = hum.PlatformStand
	hum.PlatformStand = true
	-- across the shoulders: the crawl pose is face down with the body along
	-- the root's -Z, centred on the root joint (orig.Y below the root), so
	-- the root goes that far above the shoulder line, turned sideways
	local shoulder = 2.15
	local w = Instance.new("Weld")
	w.Name = "BS_CarryWeld"
	w.Part0 = byRoot
	w.Part1 = rec.root
	w.C0 = CFrame.new(0, shoulder - rec.orig.Position.Y, 0.15) * CFrame.Angles(0, math.pi / 2, 0)
	w.C1 = CFrame.new()
	w.Parent = rec.root
	rec.carry = {
		by = byChar, byPlr = byPlr, weld = w, saved = saved, wasPS = wasPS,
		untilAt = os.clock() + num(CRAWL.CARRY_SECONDS, 15),
	}
	rec.char:SetAttribute("BSCarried", true)
	if rec.prompt then rec.prompt.ActionText = "PUT DOWN" end
	logTo(self.crawlLog, { who = plr.Name, carriedBy = if byPlr then byPlr.Name else byChar.Name })
	return true
end

function Bodies:putDown(crawler: any): boolean
	self = me(self)
	local _, plr = charOf(crawler)
	local rec = plr and self.crawls[plr.Name]
	if not rec or not rec.carry then return false end
	self:_putDown(rec)
	return true
end

function Bodies:_putDown(rec: any)
	local c = rec.carry
	if not c then return end
	rec.carry = nil
	if c.weld then c.weld:Destroy() end
	for _, s in ipairs(c.saved) do
		if s.part.Parent then
			s.part.Massless = s.massless
			s.part.CanCollide = s.canCollide
		end
	end
	if rec.hum.Parent then rec.hum.PlatformStand = c.wasPS end
	if rec.prompt then rec.prompt.ActionText = "PICK UP" end
	local root = rec.root
	if rec.char.Parent and root.Parent then
		rec.char:SetAttribute("BSCarried", false)
		-- beside the carrier, on the floor, crawling
		local byRoot = c.by and c.by:FindFirstChild("HumanoidRootPart")
		local base = if byRoot then byRoot.CFrame else root.CFrame
		local spot = base.Position + base.RightVector * 2.6
		local floor = floorBelow(rec.char, spot) or (spot.Y - 3)
		local h = if rec.hum.RigType == Enum.HumanoidRigType.R15 then rec.hum.HipHeight + root.Size.Y / 2 else 3
		local look = flat(base.LookVector)
		if look.Magnitude < 0.1 then look = Vector3.new(0, 0, -1) end
		local at = Vector3.new(spot.X, floor + h + 0.05, spot.Z)
		root.CFrame = CFrame.lookAt(at, at + look.Unit)
		root.AssemblyLinearVelocity = Vector3.zero
		sfx("BODY_DROP", root)
		if rec.plr.Parent == Players then
			pcall(function() root:SetNetworkOwner(rec.plr) end)
		end
	end
end

-- ═════════════════════════════════════════════════════════════════════
-- THE SNEEZE
-- ═════════════════════════════════════════════════════════════════════
local BLOCK_NAMES = { "^DSK_", "^CHR_", "^PHN_", "^CRT_", "Monitor", "Screen", "Nameplate", "^ELV_", "^VM_" }

local function blockedName(n: string): boolean
	for _, pat in ipairs(BLOCK_NAMES) do
		if n:find(pat) then return true end
	end
	return false
end

-- the unit itself (its descendants are checked in throwable). Not its
-- ancestors: a whole trader station is tagged as a desk, and that must not
-- protect the calculator on it.
local function tagged(inst: Instance, _stop: Instance): boolean
	return inst:GetAttribute(Defs.ATTR_KIND) ~= nil or CollectionService:HasTag(inst, Defs.TAG)
end

local function unitParts(unit: Instance): { BasePart }
	local out = {}
	if unit:IsA("BasePart") then table.insert(out, unit) end
	for _, d in ipairs(unit:GetDescendants()) do
		if d:IsA("BasePart") then table.insert(out, d) end
	end
	return out
end

local function extents(unit: Instance): Vector3
	if unit:IsA("BasePart") then return unit.Size end
	local _, size = (unit :: Model):GetBoundingBox()
	return size
end

-- A unit is safe to throw: no prompt, no screen, nothing tagged inside,
-- nothing in it welded to anything outside it, all of it anchored now.
local function throwable(unit: Instance, furn: Instance): boolean
	if blockedName(unit.Name) or tagged(unit, furn) then return false end
	for _, d in ipairs(unit:GetDescendants()) do
		if d:IsA("ProximityPrompt") or d:IsA("ClickDetector") or d:IsA("SurfaceGui") or d:IsA("BillboardGui")
			or d:GetAttribute(Defs.ATTR_KIND) ~= nil or CollectionService:HasTag(d, Defs.TAG) then
			return false
		end
	end
	local parts = unitParts(unit)
	if #parts == 0 then return false end
	local set = {}
	for _, p in ipairs(parts) do set[p] = true end
	for _, p in ipairs(parts) do
		if not p.Anchored then return false end
		for _, j in ipairs(p:GetJoints()) do
			local a, b
			if j:IsA("JointInstance") or j:IsA("WeldConstraint") then
				a, b = (j :: any).Part0, (j :: any).Part1
			elseif j:IsA("Constraint") then
				a, b = partOf((j :: any).Attachment0), partOf((j :: any).Attachment1)
			end
			if (a and not set[a]) or (b and not set[b]) then return false end
		end
	end
	return true
end

function Bodies:_desksNear(at: Vector3, radius: number): { any }
	local map = workspace:FindFirstChild("BrokeStreet_Map")
	local furn = map and map:FindFirstChild("Furnishings")
	local out = {}
	if not furn then return out end
	for _, d in ipairs(furn:GetDescendants()) do
		if d:IsA("BasePart") and d.Name == "DSK_Top" then
			local dist = flat(d.Position - at).Magnitude
			if dist <= radius then
				local desk = d:FindFirstAncestor("DSK_Desk") or d.Parent
				table.insert(out, { top = d, desk = desk, dist = dist })
			end
		end
	end
	table.sort(out, function(a, b) return a.dist < b.dist end)
	return out
end

-- The loose props on these desk tops, as throwable units, nearest first.
-- A trader station is one model under Furnishings (TraderStation_N) holding
-- the desk and each prop as its own model (CLC_Calculator, FAN_DeskFan,
-- MSE_Mouse...). A unit is one of those children whose centre is over the
-- desk top and above its surface. A prop too big to throw (the keyboard)
-- stays whole and stays put; nothing is ever thrown in pieces.
function Bodies:_deskProps(desks: { any }, near: Vector3): { Instance }
	local map = workspace:FindFirstChild("BrokeStreet_Map")
	local furn = map and map:FindFirstChild("Furnishings")
	if not furn then return {} end
	local maxSize = num(SNZ.MAX_SIZE, 3)
	local seen, units = {}, {}
	for _, dk in ipairs(desks) do
		local top: BasePart = dk.top
		local station: Instance = top
		while station.Parent and station.Parent ~= furn and station.Parent ~= workspace do
			station = station.Parent
		end
		local surface = top.Size.Y / 2
		for _, child in ipairs(station:GetChildren()) do
			if not seen[child] and child ~= dk.desk and (child:IsA("Model") or child:IsA("BasePart"))
				and not child:IsAncestorOf(top) then
				seen[child] = true
				local s = extents(child)
				local centre = if child:IsA("BasePart") then child.Position else (child :: Model):GetBoundingBox().Position
				local lp = top.CFrame:PointToObjectSpace(centre)
				if math.max(s.X, s.Y, s.Z) <= maxSize
					and math.abs(lp.X) <= top.Size.X / 2 and math.abs(lp.Z) <= top.Size.Z / 2
					and lp.Y > surface and lp.Y < surface + maxSize
					and throwable(child, furn) then
					table.insert(units, { unit = child, dist = (centre - near).Magnitude })
				end
			end
		end
	end
	table.sort(units, function(a, b) return a.dist < b.dist end)
	local out = {}
	for i = 1, math.min(#units, math.floor(num(SNZ.MAX_PROPS, 12))) do
		table.insert(out, units[i].unit)
	end
	return out
end

-- Who sneezes: a target, or an NPC near a desk (NPC_SHARE), or a player
-- (one at a desk if anybody is).
function Bodies:_sneezer(target: any): Model?
	if target then
		local c = charOf(target)
		return c
	end
	local npcs, atDesk, anyone = {}, {}, {}
	if self.rng:NextNumber() < num(SNZ.NPC_SHARE, 0.4) then
		for _, d in ipairs(workspace:GetChildren()) do
			if d:IsA("Model") and aliveHum(d) and not Players:GetPlayerFromCharacter(d) and d:FindFirstChild("Head") then
				local root = d:FindFirstChild("HumanoidRootPart")
				if root and #self:_desksNear(root.Position, 8) > 0 then table.insert(npcs, d) end
			end
		end
		if #npcs > 0 then return npcs[self.rng:NextInteger(1, #npcs)] end
	end
	for _, p in ipairs(Players:GetPlayers()) do
		local c = p.Character
		local root = c and c:FindFirstChild("HumanoidRootPart")
		if root and aliveHum(c) and not self.rag[c] and not self.crawls[p.Name] then
			table.insert(anyone, c)
			if #self:_desksNear(root.Position, 8) > 0 then table.insert(atDesk, c) end
		end
	end
	local pool = if #atDesk > 0 then atDesk else anyone
	if #pool == 0 then return nil end
	return pool[self.rng:NextInteger(1, #pool)]
end

local function sneezeId(): number
	local s = Config.SOUNDS and Config.SOUNDS.SNEEZE_ID
	if typeof(s) == "table" then s = s.id end
	return math.floor(tonumber(s) or 0)
end

-- Somebody sneezes. Yields ~1.5 s (the wind-up). Returns the log entry.
function Bodies:sneeze(target: any?): any
	self = me(self)
	local char = self:_sneezer(target)
	local head = char and char:FindFirstChild("Head") :: BasePart?
	if not char or not head or not aliveHum(char) then return nil end
	local plr = Players:GetPlayerFromCharacter(char)
	local entry = { who = if plr then plr.Name else char.Name, npc = plr == nil, props = 0, papers = 0, sound = false }
	logTo(self.sneezeLog, entry)

	-- the wind-up and the jerk (not on a limp body or a crawler)
	local holder, key = rootFrame(char)
	local posable = holder ~= nil and not self.rag[char] and not (plr and self.crawls[plr.Name])
	local orig: CFrame? = if posable then (holder :: any)[key :: string] else nil
	local function lean(deg: number)
		if posable and orig and holder.Parent then
			if key == "CFrame" then PoseTag.mark(holder, orig) end
			(holder :: any)[key :: string] = pitched(orig, math.rad(deg))
		end
	end
	-- (2026-10-04) the sound starts with the wind-up and the blast lands on
	-- its ACHOO: BODIES.SNEEZE.PEAK seconds in. No sound: the old 1 s wind-up.
	local snd = if sneezeId() > 0 then sfx("SNEEZE", head, { name = "BS_Sneeze" }) else nil
	entry.sound = snd ~= nil
	entry.soundAt = os.clock()
	local wind = if snd then math.max(num(SNZ.PEAK, 0.85), 0) else 1.0
	lean(9)
	task.wait(wind * 0.55)
	lean(14)
	task.wait(wind * 0.45)
	lean(-34)
	entry.blowAt = os.clock()
	self:_blow(char, head, entry)

	task.delay(0.35, function()
		lean(-8)
		task.wait(0.25)
		if posable and orig and holder.Parent then (holder :: any)[key :: string] = orig end
	end)
	return entry
end

function Bodies:_blow(char: Model, head: BasePart, entry: any)
	local rec = self.sneezeRec
	if not rec then
		rec = { parts = {}, welds = {}, papers = {}, mains = {}, floor = nil }
		self.sneezeRec = rec
	end
	local face = flat(head.CFrame.LookVector)
	face = if face.Magnitude > 0.1 then face.Unit else Vector3.new(0, 0, -1)
	local desks = self:_desksNear(head.Position, num(SNZ.RADIUS, 10))
	local units = self:_deskProps(desks, head.Position)
	local push = num(SNZ.PUSH, 24)
	local floorY = nil
	if desks[1] and desks[1].desk and desks[1].desk:IsA("Model") then
		local cf, size = desks[1].desk:GetBoundingBox()
		floorY = cf.Position.Y - size.Y / 2
	end
	floorY = floorY or floorBelow(char, head.Position) or (head.Position.Y - 5)
	rec.floor = math.min(rec.floor or math.huge, floorY)

	local function fling(main: BasePart)
		local away = flat(main.Position - head.Position)
		away = if away.Magnitude > 0.1 then away.Unit else face
		local dir = (face * 0.65 + away * 0.35)
		dir = if dir.Magnitude > 0.05 then dir.Unit else face
		local v = dir * push * self.rng:NextNumber(0.55, 1) + Vector3.new(0, self.rng:NextNumber(4, 10), 0)
		if v.Magnitude > push then v = v.Unit * push end
		main.AssemblyLinearVelocity = v
		main.AssemblyAngularVelocity = Vector3.new(self.rng:NextNumber(-7, 7), self.rng:NextNumber(-7, 7), self.rng:NextNumber(-7, 7))
	end

	rec.moved = rec.moved or {}
	for _, unit in ipairs(units) do
		local parts = unitParts(unit)
		-- already thrown today: its home is the one recorded the first time
		local again = false
		for _, p in ipairs(parts) do
			if rec.moved[p] then again = true break end
		end
		if again then continue end
		for _, p in ipairs(parts) do rec.moved[p] = true end
		local main = parts[1]
		for _, p in ipairs(parts) do
			if p.Size.Magnitude > main.Size.Magnitude then main = p end
		end
		for _, p in ipairs(parts) do
			table.insert(rec.parts, {
				part = p, cf = p.CFrame, anchored = p.Anchored, canCollide = p.CanCollide,
				group = p.CollisionGroup, canTouch = p.CanTouch,
			})
		end
		for _, p in ipairs(parts) do
			if p ~= main then
				local w = Instance.new("Weld")
				w.Name = "BS_SneezeWeld"
				w.Part0 = main
				w.Part1 = p
				w.C0 = main.CFrame:Inverse() * p.CFrame
				w.Parent = main
				table.insert(rec.welds, w)
			end
		end
		for _, p in ipairs(parts) do
			p.CollisionGroup = ActorCollision.ACTORS   -- never blocks a player
			p.CanCollide = true
			p.Anchored = false
		end
		pcall(function() main:SetNetworkOwner(nil) end)
		fling(main)
		table.insert(rec.mains, main)
		entry.props += 1
	end

	-- the papers: always some, off the nearest desk (or out of the air)
	local folder = self:_folder()
	local n = math.floor(num(SNZ.PAPERS, 8))
	local at = head.Position + face * 1.2
	if desks[1] then
		local top: BasePart = desks[1].top
		at = Vector3.new(top.Position.X, top.Position.Y + top.Size.Y / 2 + 0.15, top.Position.Z)
	end
	for _ = 1, n do
		local p = Instance.new("Part")
		p.Name = "SNZ_Paper"
		p.Size = Vector3.new(0.85, 0.03, 1.1)
		p.Color = PAPER
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CastShadow = false
		p.CollisionGroup = ActorCollision.ACTORS
		p.CustomPhysicalProperties = PhysicalProperties.new(0.2, 0.6, 0, 1, 1)
		p.CFrame = CFrame.new(at + Vector3.new(self.rng:NextNumber(-0.6, 0.6), self.rng:NextNumber(0, 0.3), self.rng:NextNumber(-0.6, 0.6)))
			* CFrame.Angles(0, self.rng:NextNumber(0, math.pi * 2), 0)
		p.Parent = folder
		-- Batch 14: the Blender sheet (curled, printed lines, a dog-ear)
		if PropMesh then pcall(PropMesh.attach, "SNZ_PaperSheet", p, { ref = "SNZ_PaperPage", hide = true }) end
		pcall(function() p:SetNetworkOwner(nil) end)
		fling(p)
		table.insert(rec.papers, p)
		table.insert(rec.mains, p)
		entry.papers += 1
	end

	-- playtest W1: and the desk itself goes over
	local okFlip, errFlip = pcall(function() self:_flipDesk(desks[1], char, rec, entry) end)
	if not okFlip then warn("[Bodies] desk flip: " .. tostring(errFlip)) end

	-- the safety net while they fly, then frozen where they landed
	local token = self.dayToken
	local mains = table.clone(rec.mains)
	task.spawn(function()
		local stop = os.clock() + num(SNZ.SETTLE, 4)
		while os.clock() < stop and self.sneezeRec == rec and self.dayToken == token do
			for _, m in ipairs(mains) do
				if m.Parent and not m.Anchored and m.Position.Y < (rec.floor or -math.huge) - 1 then
					-- went through something: back on the floor where it was over
					m.AssemblyLinearVelocity = Vector3.zero
					m.CFrame = CFrame.new(m.Position.X, (rec.floor or 0) + 0.3, m.Position.Z)
					entry.caught = (entry.caught or 0) + 1
				end
			end
			task.wait(0.1)
		end
		if self.sneezeRec ~= rec then return end
		for _, m in ipairs(mains) do
			if m.Parent and not m.Anchored then
				if m.Position.Y < (rec.floor or -math.huge) - 0.5 then
					m.CFrame = CFrame.new(m.Position.X, (rec.floor or 0) + 0.3, m.Position.Z)
				end
				m.AssemblyLinearVelocity = Vector3.zero
				m.AssemblyAngularVelocity = Vector3.zero
				m.Anchored = true
			end
		end
		-- the rest of each prop, welded to its main part, is frozen with it
		for _, sp in ipairs(rec.parts) do
			if sp.part.Parent then sp.part.Anchored = true end
		end
		entry.settled = true
	end)
end

-- ─────────────────────────────────────────────────────────────────────
-- THE SNEEZE flips the desk (playtest 2026-10-03, W1). The nearest trader
-- station's desk does a table flip: up, over, and down upside down on its
-- own footprint (the stations are back to back and the chair is in front,
-- so over-the-edge would land on a neighbour or a person). Everything else
-- on it that did not blow (monitor, keyboard, phone, the bin under it)
-- tumbles off the ends onto the floor. All of it ANCHORED and tweened on the
-- server, in BS_Actors for the duration: it never collides with a player,
-- so it can neither trap nor fling one. Undone exactly at the bell.
-- The chair is ChairService's and is never touched. A station the
-- player-made desk flip (Interactables) has loose is left alone, and one we
-- flipped carries BS_SneezeFlipped so that flip leaves it alone too.
-- ─────────────────────────────────────────────────────────────────────
local FLIP_ATTR = "BS_SneezeFlipped"
Bodies.FLIP_ATTR = FLIP_ATTR

local function stationOf(top: BasePart): Instance?
	local map = workspace:FindFirstChild("BrokeStreet_Map")
	local furn = map and map:FindFirstChild("Furnishings")
	local s: Instance = top
	while s.Parent and s.Parent ~= furn and s.Parent ~= workspace do s = s.Parent end
	return if furn and s.Parent == furn then s else nil
end

-- every corner of every part, in frame F: the min and max along each axis
local function boundsIn(parts: { BasePart }, F: CFrame, cfs: { [BasePart]: CFrame }?): (Vector3, Vector3)
	local lo = Vector3.new(math.huge, math.huge, math.huge)
	local hi = -lo
	for _, p in ipairs(parts) do
		local cf = if cfs then cfs[p] else p.CFrame
		local h = p.Size / 2
		for _, sx in ipairs({ -1, 1 }) do
			for _, sy in ipairs({ -1, 1 }) do
				for _, sz in ipairs({ -1, 1 }) do
					local w = F:PointToObjectSpace((cf :: CFrame) * Vector3.new(h.X * sx, h.Y * sy, h.Z * sz))
					lo = lo:Min(w)
					hi = hi:Max(w)
				end
			end
		end
	end
	return lo, hi
end

-- the lowest world Y of these parts if each sat at cfs[p]
local function lowestY(parts: { BasePart }, cfs: { [BasePart]: CFrame }): number
	local lo = boundsIn(parts, CFrame.identity, cfs)
	return lo.Y
end
Bodies._boundsIn = boundsIn

function Bodies:_flipDesk(dk: any, sneezer: Model, rec: any, entry: any)
	if SNZ.FLIP == false or not dk or not dk.top then return end
	local top: BasePart = dk.top
	local station = stationOf(top)
	local desk = top:FindFirstAncestor("DSK_Desk") or top.Parent
	if not station or not desk or station:GetAttribute(FLIP_ATTR) then return end
	-- the desk's own parts, all anchored now (else the player flip has it)
	local deskParts = unitParts(desk)
	for _, p in ipairs(deskParts) do
		if not p.Anchored then return end
	end
	local floorY = rec.floor or 0

	-- the station's other units: not the chair, not a seat, not the desk,
	-- not what the blow already threw, all anchored
	local units = {}
	for _, child in ipairs(station:GetChildren()) do
		if child == desk or not (child:IsA("Model") or child:IsA("BasePart")) then continue end
		if child.Name:match("^CHR_") or child:IsA("Seat") or child:IsA("VehicleSeat")
			or child:FindFirstChildWhichIsA("VehicleSeat", true) or child:FindFirstChildWhichIsA("Seat", true) then
			continue
		end
		local parts = unitParts(child)
		local ok = #parts > 0
		for _, p in ipairs(parts) do
			if not p.Anchored or (rec.moved and rec.moved[p]) then ok = false break end
		end
		if ok then table.insert(units, { unit = child, parts = parts }) end
	end

	-- the desk frame: its centre, yaw only, from the top's look
	local look = flat(top.CFrame.LookVector)
	look = if look.Magnitude > 0.1 then look.Unit else Vector3.new(0, 0, -1)
	local F0 = CFrame.lookAt(top.Position, top.Position + look)
	local dlo, dhi = boundsIn(deskParts, F0)
	local F = F0 * CFrame.new((dlo + dhi) / 2)
	local half = (dhi - dlo) / 2

	local flip = { station = station, parts = {}, units = {}, desk = desk }
	rec.flips = rec.flips or {}
	table.insert(rec.flips, flip)
	station:SetAttribute(FLIP_ATTR, true)
	local function keep(p: BasePart)
		table.insert(flip.parts, { part = p, cf = p.CFrame, group = p.CollisionGroup, canCollide = p.CanCollide,
			anchored = p.Anchored, canTouch = p.CanTouch })
		p.CollisionGroup = ActorCollision.ACTORS  -- never blocks or shoves a player
	end
	for _, p in ipairs(deskParts) do keep(p) end
	for _, u in ipairs(units) do
		for _, p in ipairs(u.parts) do keep(p) end
	end

	-- the desk: over its long axis (F.RightVector), the top going away from
	-- the sneezer's side, landing upside down where it stood, a little skewed
	local away = flat(F.Position - sneezer:GetPivot().Position)
	local spin = if away:Dot(F.LookVector) >= 0 then 1 else -1
	local skew = math.rad(self.rng:NextNumber(-4, 4))
	local deskStart: { [BasePart]: CFrame } = {}
	for _, p in ipairs(deskParts) do deskStart[p] = p.CFrame end
	local axis = F.RightVector
	local function deskAt(angle: number, lift: number, yaw: number): { [BasePart]: CFrame }
		local R = CFrame.new(F.Position + Vector3.new(0, lift, 0)) * CFrame.Angles(0, yaw, 0)
			* CFrame.fromAxisAngle(axis, angle * spin) * CFrame.new(-F.Position)
		local out = {}
		for p, cf in pairs(deskStart) do out[p] = R * cf end
		return out
	end
	local deskLift = floorY - lowestY(deskParts, deskAt(math.pi, 0, skew))
	flip.deskLift = deskLift

	-- each unit: off the nearer end of the desk, onto the floor, on its side
	local plans = {}
	for _, u in ipairs(units) do
		local start: { [BasePart]: CFrame } = {}
		for _, p in ipairs(u.parts) do start[p] = p.CFrame end
		local c = if u.unit:IsA("BasePart") then (u.unit :: BasePart).Position else (u.unit :: Model):GetBoundingBox().Position
		local lp = F:PointToObjectSpace(c)
		local side = if lp.X >= 0 then 1 else -1
		local ulo, uhi = boundsIn(u.parts, CFrame.new(c))
		local uhalf = (uhi - ulo) / 2
		local reach = half.X + math.max(uhalf.X, uhalf.Y, uhalf.Z) + self.rng:NextNumber(0.4, 2.6)
		--[[
			B11 (2026-10-04, L2): a unit already standing on the floor beside
			the desk (TRC_Bin) could be "thrown" to a spot within a stud of
			where it stood when the random reach fell short of it (the flaky
			"TRC_Bin moved < 1 stud"). Whatever it is, it goes at least
			1.2 studs (plus its own half-width) further out than it was.
		]]
		reach = math.max(reach, math.abs(lp.X) + math.max(uhalf.X, uhalf.Z) + 1.2)
		local depth = math.clamp(lp.Z + self.rng:NextNumber(-1, 1), -half.Z, half.Z)
		local dest = F:PointToWorldSpace(Vector3.new(side * reach, 0, depth))
		local tiltAxis = if self.rng:NextNumber() < 0.5 then F.RightVector else F.LookVector
		local tilt = CFrame.fromAxisAngle(tiltAxis, (if self.rng:NextNumber() < 0.5 then 1 else -1) * math.pi / 2)
			* CFrame.Angles(0, self.rng:NextNumber(0, math.pi * 2), 0)
		local function at(tt: number, lift: number): { [BasePart]: CFrame }
			local pos = c:Lerp(Vector3.new(dest.X, c.Y, dest.Z), tt) + Vector3.new(0, lift, 0)
			local M = CFrame.new(pos) * CFrame.identity:Lerp(tilt, tt) * CFrame.new(-c)
			local out = {}
			for p, cf in pairs(start) do out[p] = M * cf end
			return out
		end
		local drop = floorY - lowestY(u.parts, at(1, 0))
		table.insert(plans, { at = at, drop = drop, delay = self.rng:NextNumber(0.05, 0.3) })
		table.insert(flip.units, u.unit.Name)
	end
	entry.flipped = station.Name
	entry.flipUnits = #units

	-- the animation: server-side, anchored, BulkMoveTo each frame
	local token = self.dayToken
	local T = num(SNZ.FLIP_SECONDS, 0.9)
	local LIFT = num(SNZ.FLIP_LIFT, 3)
	local function alive() return self.sneezeRec == rec and self.dayToken == token end
	local function apply(map: { [BasePart]: CFrame })
		local ps, cs = {}, {}
		for p, cf in pairs(map) do
			if p.Parent then
				table.insert(ps, p)
				table.insert(cs, cf)
			end
		end
		workspace:BulkMoveTo(ps, cs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	task.spawn(function()
		local t0 = os.clock()
		local landed = false
		while alive() do
			local el = os.clock() - t0
			local a = math.clamp(el / T, 0, 1)
			if a >= 1 and not landed then
				landed = true
				entry.landSound = sfx("DESK_FLIP_LAND", top) ~= nil
				entry.landAt = os.clock()
			end
			local e = 1 - (1 - a) ^ 2
			-- up, over, and a short bounce as it lands
			local lift = math.sin(a * math.pi) * LIFT + deskLift * a
			if a >= 1 then
				local b = math.clamp((el - T) / 0.25, 0, 1)
				lift = deskLift + math.sin(b * math.pi) * 0.35
			end
			apply(deskAt(math.pi * e, lift, skew * e))
			for _, pl in ipairs(plans) do
				local ua = math.clamp((el - pl.delay) / (T * 0.85), 0, 1)
				local ue = ua * ua * (3 - 2 * ua)
				apply(pl.at(ue, math.sin(ua * math.pi) * 1.6 + pl.drop * ue))
			end
			if el >= T + 0.3 then break end
			task.wait()
		end
		if not alive() then return end
		apply(deskAt(math.pi, deskLift, skew))
		for _, pl in ipairs(plans) do apply(pl.at(1, pl.drop)) end
		entry.flipDone = true
		-- OCT6 F6: sometimes the hazmat crew comes up for the desk (OfficeOutfits)
		local stage = self.stage
		if stage and stage.hazmatAfterSneeze then
			pcall(function() entry.hazmat = stage:hazmatAfterSneeze(top.Position) end)
		end
	end)
end

-- Everything the sneeze moved goes back exactly where it was.
function Bodies:tidySneeze(): number
	self = me(self)
	local rec = self.sneezeRec
	if not rec then return 0 end
	self.sneezeRec = nil
	for _, w in ipairs(rec.welds) do pcall(function() w:Destroy() end) end
	local n = 0
	for _, s in ipairs(rec.parts) do
		local p = s.part
		if p.Parent then
			p.Anchored = true
			p.AssemblyLinearVelocity = Vector3.zero
			p.AssemblyAngularVelocity = Vector3.zero
			p.CFrame = s.cf
			p.CollisionGroup = s.group
			p.CanCollide = s.canCollide
			p.CanTouch = s.canTouch
			p.Anchored = s.anchored
			n += 1
		end
	end
	for _, p in ipairs(rec.papers) do pcall(function() p:Destroy() end) end
	-- the flipped desk and what fell off it (W1)
	for _, f in ipairs(rec.flips or {}) do
		for _, st in ipairs(f.parts) do
			local p = st.part
			if p.Parent then
				p.Anchored = true
				p.CFrame = st.cf
				p.CollisionGroup = st.group
				p.CanCollide = st.canCollide
				p.CanTouch = st.canTouch
				p.Anchored = st.anchored
				n += 1
			end
		end
		if f.station.Parent then f.station:SetAttribute(FLIP_ATTR, nil) end
	end
	return n
end

function Bodies:_scheduleSneeze()
	if self.rng:NextNumber() >= num(SNZ.DAY_CHANCE, 0.6) then return end
	local w = SNZ.WINDOW or { 0.2, 0.8 }
	local dayLen = num(Config.PHASE_DURATION and Config.PHASE_DURATION.TRADING, 300)
	local delay = dayLen * self.rng:NextNumber(num(w[1], 0.2), num(w[2], 0.8))
	local token = self.dayToken
	self.sneezeAt = os.clock() + delay
	task.delay(delay, function()
		if self.dayToken ~= token or not self.trading or self:_quiet() then return end
		local function run()
			local ok, err = pcall(function() self:sneeze() end)
			if not ok then warn("[Bodies] sneeze failed: " .. tostring(err)) end
		end
		-- OCT4 P2: ask the EventDirector; refused, wait the turn (MAX_DEFER)
		local d = director()
		if not d then run() return end
		d:defer("SNEEZE", nil, nil, function()
			return self.dayToken == token and self.trading and not self:_quiet()
		end, run)
	end)
end

-- ═════════════════════════════════════════════════════════════════════
-- the bell, respawns, leaving
-- ═════════════════════════════════════════════════════════════════════
function Bodies:clearAll(): number
	self = me(self)
	local n = 0
	for char in pairs(self.rag) do
		if self:unragdoll(char) then n += 1 end
	end
	for name in pairs(self.crawls) do
		if self:endCrawl(name) then n += 1 end
	end
	n += self:tidySneeze()
	local f = workspace:FindFirstChild(FOLDER)
	if f then f:ClearAllChildren() end
	return n
end

function Bodies:onPhase(phase: string, _payload: any?)
	self = me(self)
	local trading = phase == Config.PHASE.TRADING
	if trading ~= self.trading then self.dayToken += 1 end
	if self.trading and not trading then
		self:clearAll()
	end
	local was = self.trading
	self.trading = trading
	if trading and not was then
		table.clear(self.liqLastBeat)   -- OCT6 F1: the cooldown is within a day
		self:_scheduleSneeze()
	end
end

function Bodies:_characterGone(plr: Player, char: Model)
	local rec = self.rag[char]
	if rec then
		self.rag[char] = nil
		for _, inst in ipairs(rec.added) do pcall(function() inst:Destroy() end) end
	end
	local c = self.crawls[plr.Name]
	if c and c.char == char then
		if c.carry and c.carry.weld then c.carry.weld:Destroy() end
		if c.prompt then c.prompt:Destroy() end
		self.crawls[plr.Name] = nil
	end
	-- whoever this body was carrying is put down
	for _, cr in pairs(self.crawls) do
		if cr.carry and cr.carry.by == char then self:_putDown(cr) end
	end
	self.liquidating[plr.Name] = nil
end

function Bodies:_playerLeaving(plr: Player)
	if plr.Character then self:_characterGone(plr, plr.Character) end
	self.crawls[plr.Name] = nil
	self.liquidating[plr.Name] = nil
end

-- ═════════════════════════════════════════════════════════════════════
-- dev panel / tests
-- ═════════════════════════════════════════════════════════════════════
Bodies.IDS = { "RAGDOLL", "LIQUIDATION", "BULLET_TIME", "CRAWL", "SNEEZE", "SNEEZE_NPC", "TIDY",
	"LIQUIDATION_SMALL", "LIQUIDATION_BIG", "LIQUIDATION_RULES" }   -- OCT6 F1: the last three

function Bodies:describe(): string
	self = me(self)
	local r, c = 0, 0
	for _ in pairs(self.rag) do r += 1 end
	for _ in pairs(self.crawls) do c += 1 end
	return ("Bodies: %d limp, %d crawling, sneeze props out: %d, trading %s, sneeze due in %s"):format(
		r, c, if self.sneezeRec then #self.sneezeRec.parts + #self.sneezeRec.papers else 0,
		tostring(self.trading),
		if self.sneezeAt and self.sneezeAt > os.clock() then ("%ds"):format(math.floor(self.sneezeAt - os.clock())) else "never")
end

function Bodies:devFire(id: string, username: string?): string
	self = me(self)
	local plr = username and Players:FindFirstChild(username)
	if id == "RAGDOLL" then
		return if plr and self:ragdoll(plr, 6) then "fired: limp for 6 s" else "refused (no live character?)"
	elseif id == "LIQUIDATION" then
		if not plr then return "refused: no player" end
		if not self.trading then return "refused: only during TRADING (the bell ends the beat)" end
		local ok = self:liquidate(plr, { net = -4200, pctOnMargin = -100, liquidated = true }, { tier = "drag" })
		return if ok then "fired: bullet time, ragdoll, the interns" else "refused (already going?)"
	elseif id == "LIQUIDATION_SMALL" or id == "LIQUIDATION_BIG" then
		-- OCT6 F1: the two lesser beats, forced (the rules are not asked)
		if not plr then return "refused: no player" end
		if not self.trading then return "refused: only during TRADING (the bell ends the beat)" end
		local small = id == "LIQUIDATION_SMALL"
		local ok = self:liquidate(plr, { net = if small then -300 else -4200, pctOnMargin = -100, liquidated = true },
			{ tier = if small then "small" else "big" })
		return if ok then (if small then "fired: limp on the spot, back up" else "fired: bullet time, limp, back up (no drag)")
			else "refused (already going?)"
	elseif id == "LIQUIDATION_RULES" then
		local last = self.liqLog[#self.liqLog]
		return ("fired: cooldown %ds · BIG >= $%d and (%d%% of the Bank or x%d) · DRAG also %d%% or x%d, worst of the day, %d a day · last: %s"):format(
			num(LIQ.COOLDOWN, 60), num(LIQ.BIG_MIN_LOSS, 500), math.floor(num(LIQ.BIG_SHARE, 0.08) * 100), num(LIQ.BIG_LEVERAGE, 25),
			math.floor(num(LIQ.DRAG_SHARE, 0.2) * 100), num(LIQ.DRAG_LEVERAGE, 100), num(LIQ.DRAG_PER_DAY, 1),
			if last then ("%s %s (%s)"):format(last.who, string.upper(last.tier), last.why) else "none yet")
	elseif id == "BULLET_TIME" then
		if not plr then return "refused: no player" end
		self:bulletTime(plr, { net = -4200, pctOnMargin = -100 })
		return "fired: bullet time only"
	elseif id == "CRAWL" then
		return if plr and self:crawl(plr) then "fired: crawling" else "refused"
	elseif id == "SNEEZE" or id == "SNEEZE_NPC" then
		local target = if id == "SNEEZE" then plr else nil
		if id == "SNEEZE_NPC" then
			local save = SNZ.NPC_SHARE
			SNZ.NPC_SHARE = 1
			task.spawn(function()
				local e = self:sneeze()
				SNZ.NPC_SHARE = save
				if not e then warn("[Bodies] nobody to sneeze") end
			end)
			return "fired: an NPC sneezes if one is near a desk, else a player"
		end
		task.spawn(function() self:sneeze(target) end)
		return "fired: you sneeze"
	elseif id == "TIDY" then
		return ("fired: tidied %d"):format(self:clearAll())
	end
	return "unknown id " .. tostring(id)
end

return Bodies
