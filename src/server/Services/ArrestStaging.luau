--!strict
--[[
	ArrestStaging — the physical half of getting arrested, and of being
	watched before it happens.

	Heat decides WHO and WHEN. This decides what the room does about it, and it
	is deliberately a separate module: the logic of heat attribution has nothing
	to do with sliding a door, and mixing them would mean you cannot change the
	drama without touching the economy.

	THE ARREST, AS A CUT (2026-09-29, owner: "make sure the whole arrest
	animation sequence is cut really well"):

	    converge  the patrol already on the floor closes in on the name on the
	              file and stands round them. Nobody is touched yet.
	    ding      the lift. The ONLY ding in the game.
	    doors     open, 0.9 s after the ding (the silence is what makes the
	              floor look up)
	    walk      the arresting officer steps out and WALKS to them (a path,
	              round the desks, re-planned if they move)
	    cuff      he faces them, they are turned to face him and frozen (and
	              taken out of their chair first), a one-second pause
	    escort    he leads them back across the floor to the lift, the victim
	              a pace behind on the cuffs; into the lift, the doors shut
	    jail      the cell (Workspace.BrokeStreet_Jail.JailSpawn), as before
	    release   back to exactly where they were cuffed, control restored

	What used to happen, measured from the beat table: the officer appeared at
	2.5 s and the cuff beat at 5.0 s TELEPORTED him to the victim, because 2.5
	seconds is not long enough to walk ~50 studs from the lift to a desk. 1.2 s
	later the victim blinked into the cell. Nobody ever saw anyone walk
	anywhere, and a victim in a chair dragged the chair into the jail with them
	(the teleport moved a welded seat). Heat now waits for this module at the
	cuff and jail beats (Heat:setArrestPacer -> readyFor), with caps, so the
	walk and the escort are actually seen and a stuck room can never hold an
	arrest hostage.

	THE PATROL (the heat ladder — see Heat.luau's header for the tiers). While
	Heat is on a rung, uniformed officers (OCT6 OWNER: NpcFactory's dressed
	R15 SET_Officer in her police set, falling back to ServerStorage.COP_Officer,
	the R6 the arrest still uses; see _patrolTemplate) come out of the lift
	one at a time and walk the aisles between the desks, slowly:
	    WATCHED       1 officer on the aisles
	    INVESTIGATED  2; each stops now and then to look at the suspect's desk
	    SURROUNDED    3; the third stands by the lift doors, the others walk
	                  closer to the desks
	    DANGER        the same three
	They leave (back into the lift) when the rung drops (Heat applies the
	hysteresis), all walk out at the bell with a hard deadline, and vanish at
	once when the run ends. They never touch, block or move anybody.

	Design notes that are easy to undo by accident:

	  * The elevator is the ONLY thing that dings. DESIGN_SYSTEM §6 calls it the
	    most important sound in the game — it is the sound of someone getting
	    arrested, and it stops meaning that the moment anything else uses it.
	    PATROL ARRIVALS DO NOT DING. They borrow the doors silently, exactly as
	    the SetPieces visitors do. `dingCount` counts every ding so a test can
	    prove it.
	  * The doors have several users now (an arrest, the patrol, SetPieces'
	    visitors, the stunts' waiter), so they are HELD, not toggled: the
	    patrol takes a hold per officer in transit, a borrower's open/close is
	    one more vote, and the doors are open while anybody wants them. An
	    arrest overrides every vote while it runs and refuses loans
	    (borrowDoors returns false), as it always has. Before this a visitor's
	    close could slam the doors on an officer halfway out.
	  * The cop walks. He does not teleport to you and he is not fast. The slow
	    approach across an open floor, while your friends carry on trading, is
	    the entire joke and the entire threat. Do not "fix" this by speeding him
	    up. The snap to the victim is only a fallback after COP_WALK_TIMEOUT.
	  * Every rig here goes through shared/ActorCollision: BS_Actors never
	    collide with BS_Players (the Humanoid turns its torso's CanCollide back
	    on, so CanCollide alone never held). Before this file used it, the
	    arresting officer was a solid wall walking across the floor.
	  * The victim is carried by ANCHORING their root and placing it behind the
	    officer every Heartbeat. Every exit path un-anchors: the cell, a
	    cancelled arrest, a disconnect, a respawn, the release. A player left
	    anchored is a player stuck forever, which is the one thing this module
	    must never do.
	  * The office must survive it. Every rig this spawns is tracked and torn
	    down, and a second arrest while one is running is ignored rather than
	    stacking two officers on the floor.
	  * PG-13 (brief C8): he carries handcuffs, never a weapon. Nobody is hurt,
	    somebody is embarrassed.

	WIRED BY MAIN AS:
	    local ArrestStaging = require(Services.ArrestStaging)
	    local arrest = ArrestStaging.new()

	    -- Heat broadcasts each beat to clients; this is the server-side tap on
	    -- the same beat, so the room and the UI stay in step. Heat:onStep was
	    -- added at integration for exactly this.
	    heat:onStep(function(step, payload) arrest:handleStep(step, payload) end)

	    -- the ladder: the room polls Heat for the patrol, and Heat waits on
	    -- the room at the cuff and jail beats
	    arrest:setPatrolProvider(function() return heat:patrolState() end)
	    heat:setArrestPacer(function(step, target) return arrest:readyFor(step, target) end)

	    -- every Heartbeat:
	    arrest:tick(dt)

	    -- so a disconnect mid-arrest does not leave the doors open and an
	    -- officer standing on the floor forever:
	    Players.PlayerRemoving:Connect(function(plr) arrest:playerLeaving(plr) end)

	Requires ServerStorage.COP_Officer (built into the place, not into src/) and
	Workspace.BrokeStreet_Jail.JailSpawn. Both are present; it degrades with a
	warning rather than erroring if either is missing.

	For probes and tests: `dingCount`, `patrolArrivals`, `patrolCount()`,
	`patrolReport()`, `clearPatrol(true)`, `doorsOpen`.
]]

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local PathfindingService = game:GetService("PathfindingService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local ActorCollision = require(Shared.ActorCollision)

-- These are staging geometry, not game tuning, so they live here rather than in
-- Config. All of them were measured against the placed elevator, not guessed —
-- see the numbers below. They only need changing if the elevator moves.
--
-- DOOR_SLIDE: the frame spans x -3.956..5.344 and the left leaf's closed right
-- edge is at 3.244, so 2.100 is the exact maximum before a leaf pokes out
-- through the wall. That still clears a 4.35-stud opening, which is plenty for
-- a 2-stud-wide character — and real elevator doors do not fully vanish either.
local DOOR_SLIDE      = 2.10
local DOOR_TIME       = 1.1
local DING_TO_DOORS   = 0.9
local COP_STOP_RANGE  = 4.5    -- how close he gets before cuffing
-- Give up walking and snap to the victim. It used to be 18 and was never
-- reached (the cuff beat snapped him at +2.5 s). Now that he really walks,
-- 14 s is ~220 studs at his speed: nothing on this floor is that far, so it
-- only fires when the victim is somewhere he cannot path to.
local COP_WALK_TIMEOUT= 14
-- STEP_OUT: there is NO open volume behind the doors — ELV_Shaft is a solid
-- backdrop mesh spanning z 49.1..49.85. Spawning him "in the shaft" would bury
-- him in geometry, so he appears in FRONT of the door line instead and reads as
-- stepping out.
--
-- 2.4 rather than 1.6: at 1.6 (z=47.0) a thin probe was clear but the officer's
-- actual body depth still overlapped ELV_Frame, which spans z 48.15..49.24.
-- Measured in a live session — he was clipping into the frame.
local STEP_OUT        = 2.4
-- "Into the lift": 0.6 in front of the door line, the same spot the SetPieces
-- visitors vanish from.
local STEP_IN         = 0.6

-- ── the cut ──────────────────────────────────────────────────────────
-- CUFF_HOLD: the beat between "cuffs on" and being led away. Heat's own gap
-- between the cuff and jail beats is 1.2 s (Config.ARREST_BEATS); the pause
-- sits inside it so the jail gate is already waiting on the escort.
local CUFF_HOLD       = 1.0
-- A perp walk is slower than a walk-in. 10 studs/s: ~5 s from a desk to the
-- lift, long enough for the whole floor to watch.
local ESCORT_SPEED    = 10
local ESCORT_GAP      = 3.0    -- the victim walks this far behind him, on the cuffs
local ESCORT_GAP_DOOR = 1.4    -- closing up at the doors so they go in together
local ESCORT_TIMEOUT  = 14     -- then he is snapped to the lift and they go in anyway

-- ── the patrol ───────────────────────────────────────────────────────
local PATROL_POLL     = 0.5    -- seconds between reads of Heat's patrolState
local PATROL_SPEED    = 6      -- "slowly patrols" — a stroll, well under a player's 16
local CONVERGE_SPEED  = 14     -- closing in is not a stroll (Heat holds the ding up to 4 s for it)
local LEAVE_SPEED     = 9
local CONVERGE_RADIUS = 6      -- they stand round the victim, not on top of them
local ARRIVE_GAP      = 1.6    -- seconds between two officers stepping out
local HOLD_AFTER_OUT  = 1.6    -- doors stay open this long after an officer is out
local PAUSE_MIN, PAUSE_MAX = 1.5, 3.5    -- standing at an aisle corner
local LOOK_FIRST      = 5      -- first look at the suspect's desk, after arriving
local LOOK_EVERY      = 14     -- then this often, per officer (the second is offset)
local LOOK_HOLD       = 4      -- seconds spent looking
local AISLE_FAR       = 4.0    -- studs off a desk's edge at WATCHED / INVESTIGATED
local AISLE_NEAR      = 2.4    -- and at SURROUNDED and above: "closer to the desks"
local BELL_EXIT       = 8      -- the bell: walk out, and be gone by this, however far
local LEAVE_TIMEOUT   = 20     -- a rung dropped mid-day: same, with longer to do it
-- Where each slot steps out, across the 4.35-stud opening.
local SLOT_DX = { -1.2, 1.2, 0 }

-- The walk cycles. COP_Officer is R6 (scratchpad rig_dump: RigType=R6); these
-- are Roblox's own R6 Animate ids, usable by any experience. A rig that names
-- its own (the NpcFactory rigs set "WalkAnim"/"IdleAnim") wins.
local R6_WALK  = "rbxassetid://180426354"
local R6_IDLE  = "rbxassetid://180435571"
local R15_WALK = "rbxassetid://507777826"
local R15_IDLE = "rbxassetid://507766666"
-- the R6 Animate script plays its walk at speed / 14.5
local WALK_ANIM_SPEED = 14.5

local FLOOR_CENTRE = Vector3.new(3, 0, 0)

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function flatUnit(v: Vector3, fallback: Vector3): Vector3
	local f = flat(v)
	return if f.Magnitude > 1e-3 then f.Unit else fallback
end

local ArrestStaging = {}
ArrestStaging.__index = ArrestStaging

function ArrestStaging.new()
	local self = setmetatable({}, ArrestStaging)

	self.active = false
	self.target = nil :: Player?
	self.cop = nil :: Model?
	self.walkDeadline = 0
	self.jailReturn = {} :: { [number]: CFrame }

	self.doorL = nil :: BasePart?
	self.doorR = nil :: BasePart?
	self.doorLClosed = nil :: CFrame?
	self.doorRClosed = nil :: CFrame?
	self.doorsOpen = false

	-- door votes: a borrower's loan, and one hold per patrol officer in transit
	self._loanOpen = false
	self._holds = 0
	self._holdGen = 0

	-- the sequence
	self._seqToken = 0          -- bumped at every start and every cleanup
	self._stage = nil :: string?
	self._converge = nil :: any
	self._copArrived = false
	self._escort = nil :: any

	-- the patrol
	self._patrolProvider = nil :: (() -> any)?
	self._state = {} :: any
	self._patrol = {} :: { any }
	self._patrolToken = 0
	self._arrivals = {} :: { number }
	self._pending = {} :: { [number]: boolean }   -- slots mid-way out of the lift
	-- the patrol token the arrival loop is running for, nil when none is. A
	-- token rather than a flag: a hard clear mid-arrival must not leave a
	-- dead loop "running" and the queue stuck behind it forever.
	self._arrivalFor = nil :: number?
	self._pollAccum = 0
	self._routes = {} :: { [number]: { Vector3 } }
	self._deskCache = nil :: { any }?
	self._warnedTemplate = false
	-- OCT6 OWNER: which rig the last patrol officer was cloned from, and why
	-- (Config.OFFICERS). Read by the Heat suite.
	self.patrolRig = nil :: string?
	self.patrolRigWhy = nil :: string?
	self._warnedPatrolRig = nil :: string?

	-- counters a test can read
	self.dingCount = 0          -- every ding, ever. Only an arrest adds to it.
	self.patrolArrivals = 0     -- officers who stepped out for a patrol (never with a ding)
	self.stepLog = {} :: { any } -- the last arrest beats seen, { step, at = os.clock() }

	self:_findElevator()
	return self
end

function ArrestStaging:_findElevator()
	local map = workspace:FindFirstChild("BrokeStreet_Map")
	local furn = map and map:FindFirstChild("Furnishings")
	local elv = furn and furn:FindFirstChild("ELV_Elevator")
	if not elv then
		warn("[ArrestStaging] ELV_Elevator not found — doors will not animate")
		return
	end
	self.doorL = elv:FindFirstChild("ELV_DoorL", true) :: BasePart?
	self.doorR = elv:FindFirstChild("ELV_DoorR", true) :: BasePart?
	if self.doorL then self.doorLClosed = self.doorL.CFrame end
	if self.doorR then self.doorRClosed = self.doorR.CFrame end
	self.elevator = elv
end

--[[
	Where the cop appears. Derived from the doors rather than hardcoded, so
	moving the elevator in Studio does not silently strand him inside a wall.

	The doors face -Z into the room, so "out of the lift" is -Z from the door
	line. He is placed in front of the doors, not behind them, for the reason in
	STEP_OUT above.
]]
function ArrestStaging:_doorMid(): Vector3
	if self.doorLClosed and self.doorRClosed then
		return self.doorLClosed.Position:Lerp(self.doorRClosed.Position, 0.5)
	end
	return Vector3.new(0.694, 0, 47.67)
end

function ArrestStaging:_stepOutCFrame(): CFrame
	local mid = self:_doorMid()
	return CFrame.new(mid.X, 0, mid.Z - STEP_OUT)
end

function ArrestStaging:_liftOut(): Vector3
	return self:_stepOutCFrame().Position
end

function ArrestStaging:_liftIn(): Vector3
	local mid = self:_doorMid()
	return Vector3.new(mid.X, 0, mid.Z - STEP_IN)
end

function ArrestStaging:_setDoors(open: boolean)
	if self.doorsOpen == open then return end
	self.doorsOpen = open
	local l, r = self.doorL, self.doorR
	if not (l and r and self.doorLClosed and self.doorRClosed) then return end

	local info = TweenInfo.new(DOOR_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
	local lTo = open and (self.doorLClosed * CFrame.new(DOOR_SLIDE, 0, 0)) or self.doorLClosed
	local rTo = open and (self.doorRClosed * CFrame.new(-DOOR_SLIDE, 0, 0)) or self.doorRClosed

	-- The leaves are anchored MeshParts, so CFrame tweens them cleanly. They are
	-- also the only moving geometry in the room, which is why they read so well.
	TweenService:Create(l, info, { CFrame = lTo }):Play()
	TweenService:Create(r, info, { CFrame = rTo }):Play()
end

-- The doors outside an arrest: open while anybody wants them. An arrest drives
-- them directly and ignores the votes until it is over.
function ArrestStaging:_applyDoors()
	if self.active then return end
	self:_setDoors(self._loanOpen or self._holds > 0)
end

--[[
	Lend the lift doors to somebody else's scene.

	ArrestStaging owns them because an arrest is the only thing that may ever
	ring the bell, and the doors and the ding have to stay one gesture. But
	the doors themselves are just furniture, and a visitor who walks through a
	closed lift is worse than no visitor. So: borrow them, SILENTLY, and only
	while no arrest is running. An arrest always wins — if one starts mid-loan
	it drives the doors itself from the next step and the borrower's close is
	refused rather than fighting it.

	A close is one vote, not a command: if a patrol officer is still stepping
	out, the doors stay open until he is through.

	Returns true if the request was honoured.
]]
function ArrestStaging:borrowDoors(open: boolean): boolean
	if self:isActive() then return false end
	self._loanOpen = open
	self:_applyDoors()
	return true
end

-- A patrol officer's claim on the doors, silent. Returns a generation so a
-- claim released after a hard clear cannot close somebody else's doors.
function ArrestStaging:_hold(): number
	self._holds += 1
	self:_applyDoors()
	return self._holdGen
end

function ArrestStaging:_unhold(gen: number)
	if gen ~= self._holdGen then return end
	self._holds = math.max(self._holds - 1, 0)
	self:_applyDoors()
end

--[[
	How far the model's PIVOT sits above the soles of its feet.

	Not half the bounding box. A Model's pivot follows its PrimaryPart, which
	here is the HumanoidRootPart — level with the middle of the torso, well
	above the box centre. Using size.Y/2 left the officer floating 0.43 studs
	off the floor, which is small enough to ship and obvious enough to notice.

	Derived from the model rather than hardcoded, so rescaling the rig or
	swapping it for a different one cannot reintroduce the same bug. Cached on
	the model as an attribute, because the walk code snaps with it.
]]
function ArrestStaging:_feetOffset(model: Model): number
	local cached = model:GetAttribute("BS_FeetY")
	if type(cached) == "number" then return cached end
	local bbCF, bbSize = model:GetBoundingBox()
	local bottom = bbCF.Position.Y - bbSize.Y / 2
	local y = model:GetPivot().Position.Y - bottom
	model:SetAttribute("BS_FeetY", y)
	return y
end

--[[
	The ding.

	docs/DESIGN_SYSTEM.md §6 calls this the most important sound in the game: it
	is the sound of someone getting arrested, and it must never play for any
	other reason. It is deliberately emitted from the elevator itself rather
	than sent to clients as a 2D cue, so it comes from a direction — you hear it
	across the floor and look up at the doors, which is the entire effect.

	It is fire-and-forget and cleans itself up. A missing sound must never be
	able to stall an arrest, so everything here is guarded.

	Called from exactly one place: handleStep("ding").
]]
function ArrestStaging:_ding()
	self.dingCount += 1
	local def = Config.SOUNDS and Config.SOUNDS.ELEVATOR_DING
	if not def then return end

	local host = self.doorL or (self.elevator and self.elevator:FindFirstChildWhichIsA("BasePart", true))
	if not host then return end

	local ok = pcall(function()
		local s = Instance.new("Sound")
		s.Name = "ElevatorDing"
		s.SoundId = "rbxassetid://" .. tostring(def.id)
		s.Volume = def.volume or 1
		s.RollOffMaxDistance = Config.DING_RANGE or 140
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.Parent = host
		s:Play()
		-- Destroy on Ended rather than after a fixed delay: the asset's length
		-- is not this module's business.
		s.Ended:Once(function() s:Destroy() end)
		game:GetService("Debris"):AddItem(s, 12)   -- belt and braces if Ended never fires
	end)
	if not ok then
		warn("[ArrestStaging] ding failed to play — continuing silently")
	end
end

-- ── rigs ────────────────────────────────────────────────────────────

local function loadTrack(animator: Animator, id: string, looped: boolean): AnimationTrack?
	local a = Instance.new("Animation")
	a.AnimationId = id
	local ok, track = pcall(function() return animator:LoadAnimation(a) end)
	if not ok or not track then return nil end
	local t = track :: AnimationTrack
	t.Looped = looped
	return t
end

--[[
	Clone an officer, stood on the floor at `at` facing `facing`, walking
	through players (ActorCollision), server-simulated, with an R6 walk cycle
	driven off Humanoid.Running. Nil (and one warning) if the template is gone.
]]
--[[
	OCT6 OWNER: the PATROL's rig. The owner on the patrol: "whatever you think
	is best — the current one looks minimal". So Heat's patrol is NpcFactory's
	dressed R15 officer (ServerStorage.SetPieces.SET_Officer: her police hat,
	vest, shirt and trousers, Config.OUTFITS.POLICE), walking on Roblox's R15
	walk / idle (the ids SetPieces' R15 visitors use; the rig sets no
	WalkAnim of its own). The arrest keeps COP_Officer (R6), unchanged.

	Only a template NpcFactory actually built (attribute NpcFactory) and that
	came out wearing the hat AND the vest (copKit's CopHat / CopVest) counts.
	Anything else — the factory still building at boot, a failed build, the
	place's own older SET_Officer — falls back to COP_Officer with ONE warning
	per reason, and `patrolRigWhy` says why.
]]
function ArrestStaging:_patrolTemplate(): (Instance?, string, string)
	local O = (Config :: any).OFFICERS or {}
	local want = if typeof(O.PATROL_RIG) == "string" then O.PATROL_RIG else "SET_Officer"
	local fallback = if typeof(O.FALLBACK_RIG) == "string" then O.FALLBACK_RIG else "COP_Officer"
	local folder = ServerStorage:FindFirstChild("SetPieces")
	local tpl = folder and folder:FindFirstChild(want)
	local why: string
	if not tpl or not tpl:IsA("Model") then
		why = ("ServerStorage.SetPieces.%s missing"):format(want)
	elseif tpl:GetAttribute("NpcFactory") ~= true then
		why = want .. " is not NpcFactory's build (not built yet, or the build failed)"
	elseif tpl:GetAttribute("CopHat") ~= true or tpl:GetAttribute("CopVest") ~= true then
		why = want .. " came out without the police hat or vest"
	else
		local hum = tpl:FindFirstChildOfClass("Humanoid")
		if not hum or hum.RigType ~= Enum.HumanoidRigType.R15 then
			why = want .. " is not an R15 rig"
		else
			return tpl, want, "dressed R15"
		end
	end
	if self._warnedPatrolRig ~= why then
		self._warnedPatrolRig = why
		warn(("[ArrestStaging] patrol falls back to %s: %s"):format(fallback, why))
	end
	return ServerStorage:FindFirstChild(fallback), fallback, why
end

function ArrestStaging:_spawnOfficer(at: Vector3, facing: Vector3, patrol: boolean?): Model?
	local template = ServerStorage:FindFirstChild("COP_Officer")
	-- OCT6 OWNER: a patrol officer is the dressed R15 one when it is ready
	local rigName = "COP_Officer"
	if patrol then
		local tpl, name, why = self:_patrolTemplate()
		template, rigName = tpl, name
		self.patrolRig, self.patrolRigWhy = name, why
	end
	if not template or not template:IsA("Model") then
		if not self._warnedTemplate then
			self._warnedTemplate = true
			warn("[ArrestStaging] ServerStorage." .. rigName .. " missing — no officer will appear")
		end
		return nil
	end
	local m = template:Clone()
	-- A walking rig must not be anchored. The accessory parts (cap, badge,
	-- belt, cuffs) are WeldConstraint'd to the head and torso (rig dump), so
	-- unanchoring everything keeps them on.
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then d.Anchored = false end
	end
	-- OCT6 OWNER: which rig this is (the Heat suite reads it). A catalog R15
	-- rig is jointed with AnimationConstraints, whose limbs are only posed in
	-- the Workspace, so its bounding box out here is not where its soles
	-- will be: stand it on HipHeight + half the root, the humanoid's own rule
	-- (standHeight below), before _feetOffset would measure the box.
	m:SetAttribute("BSOfficerRig", rigName)
	do
		local h = m:FindFirstChildOfClass("Humanoid")
		local r = m:FindFirstChild("HumanoidRootPart")
		if h and r and r:IsA("BasePart") and h.RigType == Enum.HumanoidRigType.R15 and h.HipHeight > 0 then
			m:SetAttribute("BS_FeetY", h.HipHeight + r.Size.Y / 2)
		end
	end
	local y = self:_feetOffset(m)
	local look = flatUnit(facing - at, Vector3.new(0, 0, -1))
	local pos = Vector3.new(at.X, y, at.Z)
	m:PivotTo(CFrame.lookAt(pos, pos + look))
	-- Set before it enters the world, so there is never a frame where he is solid.
	ActorCollision.actor(m)

	local hum = m:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.BreakJointsOnDeath = false
		-- An officer walking the aisles brushed a trader's VehicleSeat and SAT
		-- IN IT (measured 2026-09-30: Patrol1 in TraderStation_2's chair at 11 s,
		-- Patrol2 in TraderStation_3's at 20 s). Seated, MoveTo does nothing,
		-- so he could not close in on an arrest, and somebody's chair was
		-- taken by the police. Officers do not sit.
		hum:SetStateEnabled(Enum.HumanoidStateType.Seated, false)
	end
	m.Parent = workspace

	local root = m:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		-- server-simulated, so every client sees the same walk, and no nearby
		-- player's client is ever handed an officer to push around
		pcall(function() root:SetNetworkOwner(nil) end)
	end

	if hum then
		local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator")
		animator.Parent = hum
		local r6 = hum.RigType == Enum.HumanoidRigType.R6
		local walkId = m:GetAttribute("WalkAnim")
		local idleId = m:GetAttribute("IdleAnim")
		local walk = loadTrack(animator :: Animator,
			if type(walkId) == "string" then walkId elseif r6 then R6_WALK else R15_WALK, true)
		local idle = loadTrack(animator :: Animator,
			if type(idleId) == "string" then idleId elseif r6 then R6_IDLE else R15_IDLE, true)
		if idle then idle:Play() end
		-- OCT6 OWNER: the R6 Animate pace (14.5) on R6; on the R15 patrol the
		-- pace SetPieces' R15 visitors walk at (Config.OFFICERS.R15_ANIM_SPEED)
		local animSpeed = if r6 then WALK_ANIM_SPEED
			else math.max(1, tonumber(((Config :: any).OFFICERS or {}).R15_ANIM_SPEED) or 9)
		hum.Running:Connect(function(speed)
			if not walk then return end
			if speed > 0.5 then
				if not walk.IsPlaying then walk:Play(0.15) end
				walk:AdjustSpeed(speed / animSpeed)  -- OCT6 OWNER: per rig type
			elseif walk.IsPlaying then
				walk:Stop(0.2)
			end
		end)
	end
	return m
end

-- ── walking ─────────────────────────────────────────────────────────

function ArrestStaging:_rayIgnore(): { Instance }
	local ignore: { Instance } = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then table.insert(ignore, p.Character) end
	end
	for _, rec in ipairs(self._patrol) do
		if rec.model then table.insert(ignore, rec.model) end
	end
	if self.cop then table.insert(ignore, self.cop) end
	return ignore
end

--[[
	Can an officer stand here? A ray straight down from above head height has
	to land on the FLOOR (y ~ 0: a desk top, a chair or a cabinet in the way
	lands higher), and short rays at knee and chest height in eight directions
	must not touch anything. Rays test real geometry, where a bounding-box
	query would reject every spot inside the shell's own box.
]]
function ArrestStaging:_clearSpot(pos: Vector3): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = self:_rayIgnore()
	params.RespectCanCollide = true

	-- from just above a 6.27-stud player, so a low ceiling is never the hit
	local down = workspace:Raycast(Vector3.new(pos.X, 6.5, pos.Z), Vector3.new(0, -8, 0), params)
	if not down or math.abs(down.Position.Y) > 0.6 then return false end
	for _, h in ipairs({ 1.0, 3.2 }) do
		local origin = Vector3.new(pos.X, h, pos.Z)
		for k = 0, 7 do
			local a = k * math.pi / 4
			local dir = Vector3.new(math.cos(a), 0, math.sin(a)) * 1.7
			if workspace:Raycast(origin, dir, params) then return false end
		end
	end
	return true
end

function ArrestStaging:_path(from: Vector3, to: Vector3): { Vector3 }
	local ok, result = pcall(function()
		local p = PathfindingService:CreatePath({
			AgentRadius = 1.6, AgentHeight = 6, AgentCanJump = false, WaypointSpacing = 4,
		})
		p:ComputeAsync(from, to)
		return p
	end)
	local path = if ok then result :: Path else nil
	if path and path.Status == Enum.PathStatus.Success then
		local pts = {}
		for i, w in ipairs(path:GetWaypoints()) do
			if i > 1 then table.insert(pts, w.Position) end
		end
		table.insert(pts, to)
		return pts
	end
	return { to }
end

--[[
	Walk `m` to `goal` along a computed path at `speed`.

	`keepGoing()` is checked every step; returning false stops the walk where
	he stands and returns false. A leg with no progress for two seconds is
	skipped; the whole walk past its timeout SNAPS him to the goal (unless
	opts.noSnap), same rule as every SetPieces visitor — a blocked path can
	never hang a patrol or an arrest.

	opts: { tol = studs, timeout = seconds, noSnap = bool }
]]
function ArrestStaging:_walkTo(m: Model, goal: Vector3, speed: number?, keepGoing: () -> boolean, opts: any?): boolean
	local hum = m:FindFirstChildOfClass("Humanoid")
	if not hum or not m.Parent then return false end
	if speed then hum.WalkSpeed = speed end
	local o = opts or {}
	local tol = o.tol or 1.2
	local start = m:GetPivot().Position
	local dist = flat(goal - start).Magnitude
	if dist <= tol then return true end
	local timeout = o.timeout or math.max(10, dist / math.max(hum.WalkSpeed, 1) * 1.8 + 3)
	local deadline = os.clock() + timeout

	local points = self:_path(start, goal)
	local stuckPos, stuckAt = start, os.clock()
	for i, p in ipairs(points) do
		local last = i == #points
		while true do
			if not m.Parent then return false end
			if not keepGoing() then
				hum:MoveTo(m:GetPivot().Position)
				return false
			end
			local here = m:GetPivot().Position
			if flat(goal - here).Magnitude <= tol then
				hum:MoveTo(here)
				return true
			end
			if flat(p - here).Magnitude <= (if last then tol else 2.0) then break end
			if os.clock() > deadline then
				hum:MoveTo(here)
				if o.noSnap then return false end
				local y = self:_feetOffset(m)
				local g = Vector3.new(goal.X, y, goal.Z)
				local look = flatUnit(goal - here, m:GetPivot().LookVector)
				m:PivotTo(CFrame.lookAt(g, g + look))
				return true
			end
			if (here - stuckPos).Magnitude > 0.3 then
				stuckPos, stuckAt = here, os.clock()
			elseif os.clock() - stuckAt > 2 then
				stuckAt = os.clock()
				break   -- no progress: try the next waypoint
			end
			hum:MoveTo(p)   -- MoveTo expires after 8 s; keep it alive
			task.wait(0.15)
		end
	end
	-- every waypoint tried; close the last gap directly or snap
	local here = m:GetPivot().Position
	if flat(goal - here).Magnitude <= tol + 0.8 then return true end
	if o.noSnap then return false end
	local y = self:_feetOffset(m)
	local g = Vector3.new(goal.X, y, goal.Z)
	m:PivotTo(CFrame.lookAt(g, g + flatUnit(goal - here, m:GetPivot().LookVector)))
	return true
end

-- Turn on the spot to face `target`, eased over `time`. Stops any walk first.
function ArrestStaging:_turnTo(m: Model, target: Vector3, time: number)
	local hum = m:FindFirstChildOfClass("Humanoid")
	if hum then hum:MoveTo(m:GetPivot().Position) end
	local from = m:GetPivot()
	local pos = from.Position
	local look = flatUnit(target - pos, from.LookVector)
	local goal = CFrame.lookAt(pos, pos + look)
	local steps = math.max(math.floor(time / 0.05), 1)
	for i = 1, steps do
		if not m.Parent then return end
		local a = i / steps
		m:PivotTo(from:Lerp(goal, a * a * (3 - 2 * a)))
		if steps > 1 then task.wait(0.05) end
	end
end

-- ── the floor: desks, aisles, the suspect's desk ─────────────────────

--[[
	The four trader stations, framed off their anchored DSK_Top (never the
	station pivot: TraderStation_* has no PrimaryPart and its pivot drifts with
	whatever props are parented into it — Wardrobe measured 8 studs).
]]
function ArrestStaging:_desks(): { any }
	if self._deskCache and #self._deskCache > 0 then return self._deskCache end
	local list = {}
	local map = workspace:FindFirstChild("BrokeStreet_Map")
	for _, d in ipairs(map and map:GetDescendants() or {}) do
		if d:IsA("Model") and d.Name:match("^TraderStation_") then
			local top = d:FindFirstChild("DSK_Top", true)
			if top and top:IsA("BasePart") then
				local seat = nil
				for _, s in ipairs(d:GetDescendants()) do
					if s:IsA("Seat") or s:IsA("VehicleSeat") then seat = s break end
				end
				table.insert(list, { station = d, top = top, seat = seat })
			end
		end
	end
	self._deskCache = list
	return list
end

-- Inside the bathroom (x 26..55, z 14..48): never a patrol spot.
local function inBathroom(p: Vector3): boolean
	return p.X > 25 and p.X < 56 and p.Z > 13 and p.Z < 49
end

--[[
	The aisles: a ring of points round every desk, `margin` studs off its
	edges, kept only where an officer can actually stand, ordered by angle
	round the middle of the floor so an officer walking the list goes round
	the room rather than back and forth across it. Cached per margin: the
	desks are anchored. The chairs are not, and are not re-tested — a chair
	rolled into an aisle is walked round by the path, or that leg is skipped.
]]
function ArrestStaging:_route(margin: number): { Vector3 }
	local key = math.floor(margin * 10 + 0.5)
	local cached = self._routes[key]
	if cached and #cached > 0 then return cached end

	local pts: { Vector3 } = {}
	local function addPoint(p: Vector3)
		if inBathroom(p) then return end
		for _, q in ipairs(pts) do
			if (q - p).Magnitude < 3 then return end
		end
		if self:_clearSpot(p) then table.insert(pts, p) end
	end
	for _, desk in ipairs(self:_desks()) do
		local top = desk.top :: BasePart
		local hx, hz = top.Size.X / 2 + margin, top.Size.Z / 2 + margin
		for _, c in ipairs({ { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 }, { 1, 0 }, { -1, 0 } }) do
			local w = top.CFrame:PointToWorldSpace(Vector3.new(c[1] * hx, 0, c[2] * hz))
			addPoint(Vector3.new(w.X, 0, w.Z))
		end
	end
	if #pts < 2 then
		-- no desks found (or none clear): a small loop round the floor centre
		for _, o in ipairs({ Vector3.new(10, 0, 10), Vector3.new(-10, 0, 10), Vector3.new(-10, 0, -10), Vector3.new(10, 0, -10) }) do
			addPoint(FLOOR_CENTRE + o)
		end
	end
	if #pts == 0 then pts = { FLOOR_CENTRE } end

	local c = Vector3.zero
	for _, p in ipairs(pts) do c += p end
	c /= #pts
	table.sort(pts, function(a, b)
		return math.atan2(a.Z - c.Z, a.X - c.X) < math.atan2(b.Z - c.Z, b.X - c.X)
	end)
	self._routes[key] = pts
	return pts
end

-- The desk a player is at: the chair they are in, else the nearest desk top.
function ArrestStaging:_deskOf(plr: Player): any
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local desks = self:_desks()
	if hum and hum.SeatPart then
		for _, d in ipairs(desks) do
			if d.seat == hum.SeatPart then return d end
		end
	end
	if not root then return nil end
	local best, bestD = nil, 30
	for _, d in ipairs(desks) do
		local dist = flat(d.top.Position - root.Position).Magnitude
		if dist < bestD then best, bestD = d, dist end
	end
	return best
end

--[[
	Where an officer stands to look a desk over. Across the desk from the
	chair first (facing whoever sits there), then either end, then behind the
	chair. The desk axis that points at the seat is the player's edge, the
	same rule Stunts uses. `slot` rotates the preference so two officers do
	not pick the same spot.
]]
function ArrestStaging:_lookSpot(desk: any, slot: number): Vector3?
	local top = desk.top :: BasePart
	local c = flat(top.Position)
	local right = flatUnit(top.CFrame.RightVector, Vector3.new(1, 0, 0))
	local fwd = flatUnit(top.CFrame.LookVector, Vector3.new(0, 0, -1))
	local seatPos = desk.seat and flat((desk.seat :: BasePart).Position) or (c + fwd)
	local toSeat = seatPos - c
	local axis, half, perp, halfPerp
	if math.abs(toSeat:Dot(right)) > math.abs(toSeat:Dot(fwd)) then
		axis = right * (if toSeat:Dot(right) >= 0 then 1 else -1)
		half, perp, halfPerp = top.Size.X / 2, fwd, top.Size.Z / 2
	else
		axis = fwd * (if toSeat:Dot(fwd) >= 0 then 1 else -1)
		half, perp, halfPerp = top.Size.Z / 2, right, top.Size.X / 2
	end
	local cands = {
		c - axis * (half + 3.2),
		c + perp * (halfPerp + 3.0),
		c - perp * (halfPerp + 3.0),
		c + axis * (half + 5.0),
	}
	local n = #cands
	for k = 0, n - 1 do
		local p = cands[((k + slot - 1) % n) + 1]
		if not inBathroom(p) and self:_clearSpot(p) then return p end
	end
	return nil
end

-- By the lift doors, facing the floor: SURROUNDED's third officer.
function ArrestStaging:_postSpot(): Vector3
	local mid = self:_doorMid()
	local cands = {
		Vector3.new(mid.X - 4.4, 0, mid.Z - 3.0),
		Vector3.new(mid.X + 5.0, 0, mid.Z - 3.0),
		Vector3.new(mid.X - 3.0, 0, mid.Z - 5.0),
	}
	for _, p in ipairs(cands) do
		if self:_clearSpot(p) then return p end
	end
	return cands[1]
end

-- ── the patrol ───────────────────────────────────────────────────────

--[[
	Where Heat's ladder comes from: fn() -> Heat:patrolState(). Polled, not
	pushed, so a tier that rose and fell between two frames, or a phase that
	moved while an officer was mid-walk, can never be missed.
]]
function ArrestStaging:setPatrolProvider(fn: () -> any)
	self._patrolProvider = fn
end

function ArrestStaging:patrolCount(): number
	local n = 0
	for _, rec in ipairs(self._patrol) do
		if rec.model and rec.model.Parent then n += 1 end
	end
	return n
end

-- Plain data, for tests and the dev panel: one row per officer on the floor.
function ArrestStaging:patrolReport(): { any }
	local out = {}
	for _, rec in ipairs(self._patrol) do
		local m = rec.model :: Model?
		table.insert(out, {
			name = m and m.Name or "?",
			model = m,
			slot = rec.slot,
			role = rec.role,
			leaving = rec.leaving == true,
			converging = rec.inPlace == true,
			spawnPos = rec.spawnPos,
			pos = m and m.Parent and m:GetPivot().Position or nil,
		})
	end
	return out
end

function ArrestStaging:_removeOfficer(rec: any)
	rec.alive = false
	local i = table.find(self._patrol, rec)
	if i then table.remove(self._patrol, i) end
	if rec.model then rec.model:Destroy() end
end

--[[
	Everyone off the floor. `hard`: at once, no walking (the run is over, a
	test is tearing down). Otherwise each officer walks out and is gone by
	`within` seconds however far he had to go.
]]
function ArrestStaging:clearPatrol(hard: boolean?, within: number?)
	if hard then
		self._patrolToken += 1
		table.clear(self._arrivals)
		table.clear(self._pending)
		for i = #self._patrol, 1, -1 do
			self:_removeOfficer(self._patrol[i])
		end
		self._holds = 0
		self._holdGen += 1
		self:_applyDoors()
		return
	end
	table.clear(self._arrivals)
	for _, rec in ipairs(self._patrol) do
		self:_dismiss(rec, within or BELL_EXIT)
	end
end

function ArrestStaging:_dismiss(rec: any, within: number)
	if rec.leaving then
		rec.leaveBy = math.min(rec.leaveBy, os.clock() + within)
		return
	end
	rec.leaving = true
	rec.leaveBy = os.clock() + within
end

function ArrestStaging:_slotTaken(slot: number): boolean
	for _, rec in ipairs(self._patrol) do
		if rec.slot == slot and not rec.leaving then return true end
	end
	return self._pending[slot] == true or table.find(self._arrivals, slot) ~= nil
end

function ArrestStaging:_pollPatrol()
	local fn = self._patrolProvider
	if not fn then return end
	local ok, st = pcall(fn)
	if not ok or type(st) ~= "table" then return end
	self._state = st

	-- watchdog: an officer past his deadline is removed, whatever he is doing
	for i = #self._patrol, 1, -1 do
		local rec = self._patrol[i]
		if not (rec.model and rec.model.Parent) or (rec.leaving and os.clock() > rec.leaveBy + 1) then
			self:_removeOfficer(rec)
		end
	end

	if st.terminal then
		if #self._patrol > 0 or #self._arrivals > 0 then self:clearPatrol(true) end
		return
	end
	-- The lift is busy during an arrest: nobody new comes out and nobody is
	-- sent home until it is over (the officers on the floor are watching).
	if self.active then return end

	local want = math.clamp(math.floor(tonumber(st.officers) or 0), 0, #SLOT_DX)
	local within = if st.trading then LEAVE_TIMEOUT else BELL_EXIT
	-- the highest slots go first: SURROUNDED -> INVESTIGATED sends the lift
	-- post home, not a patrolling officer
	for _, rec in ipairs(self._patrol) do
		if not rec.leaving and rec.slot > want then self:_dismiss(rec, within) end
	end
	for i = #self._arrivals, 1, -1 do
		if self._arrivals[i] > want then table.remove(self._arrivals, i) end
	end
	for slot = 1, want do
		if not self:_slotTaken(slot) then self:_queueArrival(slot) end
	end
end

function ArrestStaging:_queueArrival(slot: number)
	table.insert(self._arrivals, slot)
	table.sort(self._arrivals)
	if self._arrivalFor == self._patrolToken then return end
	local token = self._patrolToken
	self._arrivalFor = token
	task.spawn(function()
		while #self._arrivals > 0 and self._patrolToken == token do
			if self.active then
				task.wait(0.5)   -- the lift is busy
			else
				local slot = table.remove(self._arrivals, 1) :: number
				if self:_arriveOne(slot, token) then
					task.wait(ARRIVE_GAP)
				end
			end
		end
		if self._arrivalFor == token then self._arrivalFor = nil end
	end)
end

--[[
	One officer out of the lift. SILENT: a hold on the doors, the same slide
	every visitor gets, NO DING (the ding is an arrest, DESIGN_SYSTEM §6).
]]
function ArrestStaging:_arriveOne(slot: number, token: number): boolean
	if self:_slotTaken(slot) then return false end
	self._pending[slot] = true
	local wasOpen = self.doorsOpen
	local gen = self:_hold()
	if not wasOpen then task.wait(DOOR_TIME) end
	self._pending[slot] = nil
	-- still wanted? the rung may have dropped, or an arrest begun, while the
	-- doors were opening
	local want = tonumber((self._state or {}).officers) or 0
	if self._patrolToken ~= token or self.active or slot > want then
		self:_unhold(gen)
		return false
	end
	local out = self:_liftOut() + Vector3.new(SLOT_DX[slot] or 0, 0, 0)
	local m = self:_spawnOfficer(out, out + Vector3.new(0, 0, -10), true)  -- OCT6 OWNER: the dressed R15 patrol
	if not m then
		self:_unhold(gen)
		return false
	end
	m.Name = "COP_Patrol" .. slot
	self.patrolArrivals += 1
	local rec = {
		model = m, slot = slot, role = if slot >= 3 then "post" else "patrol",
		alive = true, leaving = false, leaveBy = math.huge, spawnPos = out,
		nextLook = os.clock() + LOOK_FIRST + (slot - 1) * (LOOK_EVERY / 2),
		leg = (slot - 1) * 3, inPlace = false, posted = false,
	}
	table.insert(self._patrol, rec)
	task.delay(HOLD_AFTER_OUT, function()
		self:_unhold(gen)
	end)
	task.spawn(function()
		self:_runOfficer(rec, token)
	end)
	return true
end

-- A wait that ends early when `still()` goes false.
local function waitWhile(seconds: number, still: () -> boolean): boolean
	local deadline = os.clock() + seconds
	while os.clock() < deadline do
		if not still() then return false end
		task.wait(0.2)
	end
	return still()
end

function ArrestStaging:_runOfficer(rec: any, token: number)
	local function alive(): boolean
		return rec.alive and rec.model.Parent ~= nil and self._patrolToken == token
	end
	local function onDuty(): boolean
		return alive() and not rec.leaving and self._converge == nil
	end

	while alive() and not rec.leaving do
		local conv = self._converge
		if conv then
			if rec.role == "post" then
				-- the man at the lift stays at the lift; he turns to watch
				local root = conv.target and conv.target.Character
					and conv.target.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root then self:_turnTo(rec.model, root.Position, 0.3) end
				task.wait(0.5)
			else
				self:_convergeOfficer(rec, conv, alive)
			end
		elseif rec.role == "post" then
			if not rec.posted then
				local spot = self:_postSpot()
				self:_walkTo(rec.model, spot, PATROL_SPEED, onDuty, { tol = 0.9 })
				if onDuty() then
					self:_turnTo(rec.model, spot + Vector3.new(0, 0, -10), 0.5)
					rec.posted = true
				end
			end
			task.wait(0.5)
		else
			local st = self._state or {}
			local tier = tonumber(st.tier) or 0
			local suspect = if type(st.suspect) == "string" then Players:FindFirstChild(st.suspect) :: Player? else nil
			if tier >= 2 and suspect and os.clock() >= rec.nextLook then
				-- INVESTIGATED: stop and look at the suspect's desk
				rec.nextLook = os.clock() + LOOK_EVERY
				local desk = self:_deskOf(suspect)
				local spot = desk and self:_lookSpot(desk, rec.slot)
				if spot then
					if self:_walkTo(rec.model, spot, PATROL_SPEED, onDuty, { tol = 1.0 }) and onDuty() then
						self:_turnTo(rec.model, desk.top.Position, 0.6)
						waitWhile(LOOK_HOLD, onDuty)
					end
				end
			else
				local route = self:_route(if tier >= 3 then AISLE_NEAR else AISLE_FAR)
				rec.leg = (rec.leg % #route) + 1
				local goal = route[rec.leg]
				self:_walkTo(rec.model, goal, PATROL_SPEED, onDuty)
				if onDuty() then
					waitWhile(PAUSE_MIN + math.random() * (PAUSE_MAX - PAUSE_MIN), onDuty)
				end
			end
		end
		if alive() and not rec.leaving then task.wait() end
	end

	if alive() and rec.leaving then
		self:_officerLeave(rec, alive)
	end
end

--[[
	Close in on the victim and stand round them, watching. Re-walks while the
	victim is still moving about (before the cuffs); once cuffed they only turn
	to watch — including while the victim is walked past them to the lift.
]]
function ArrestStaging:_convergeOfficer(rec: any, conv: any, alive: () -> boolean)
	rec.inPlace = false
	local function still(): boolean
		return alive() and self._converge == conv and not rec.leaving
	end
	local centre: Vector3? = nil
	while still() do
		local plr = conv.target :: Player
		local char = plr and plr.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			rec.inPlace = true
			task.wait(0.3)
		else
			local cuffed = self._stage == "cuff" or self._stage == "escort"
			if not rec.inPlace or (not cuffed and centre and flat(root.Position - centre).Magnitude > 4) then
				local c = root.Position
				centre = c
				local spot = self:_ringSpot(c, rec)
				self:_walkTo(rec.model, spot, CONVERGE_SPEED, function()
					if not still() then return false end
					local r = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
					if not r then return false end
					return (self._stage == "cuff" or self._stage == "escort")
						or flat(r.Position - c).Magnitude <= 4
				end, { tol = 1.2, timeout = 6 })
				rec.inPlace = true
			end
			if still() then
				self:_turnTo(rec.model, root.Position, 0.25)
			end
			task.wait(0.35)
		end
	end
	rec.inPlace = false
end

-- A clear spot CONVERGE_RADIUS from the victim, on the officer's own side of
-- them first and then working round, so two officers fan out.
function ArrestStaging:_ringSpot(centre: Vector3, rec: any): Vector3
	local here = rec.model:GetPivot().Position
	local dir = flatUnit(here - centre, Vector3.new(0, 0, 1))
	local base = math.atan2(dir.Z, dir.X) + (rec.slot - 1.5) * 0.45
	for _, off in ipairs({ 0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.4, -2.4, math.pi }) do
		local a = base + off
		local p = Vector3.new(centre.X + math.cos(a) * CONVERGE_RADIUS, 0, centre.Z + math.sin(a) * CONVERGE_RADIUS)
		if self:_clearSpot(p) then return p end
	end
	return Vector3.new(centre.X + dir.X * CONVERGE_RADIUS, 0, centre.Z + dir.Z * CONVERGE_RADIUS)
end

-- Back into the lift. Waits for the lift if an arrest is using it; gone by
-- rec.leaveBy whatever happens (the watchdog in _pollPatrol backs that up).
function ArrestStaging:_officerLeave(rec: any, alive: () -> boolean)
	local function inTime(): boolean
		return alive() and os.clock() < rec.leaveBy
	end
	local out = self:_liftOut() + Vector3.new(SLOT_DX[rec.slot] or 0, 0, 0)
	self:_walkTo(rec.model, out, LEAVE_SPEED, inTime, { tol = 1.2, timeout = math.max(rec.leaveBy - os.clock() - 1.5, 0.5) })
	while inTime() and self.active do
		task.wait(0.3)
	end
	if not alive() then return end
	if not inTime() then
		self:_removeOfficer(rec)
		return
	end
	local wasOpen = self.doorsOpen
	local gen = self:_hold()
	if not wasOpen then waitWhile(0.9, inTime) end
	if alive() then
		self:_walkTo(rec.model, self:_liftIn() + Vector3.new(SLOT_DX[rec.slot] or 0, 0, 0), LEAVE_SPEED * 0.6,
			inTime, { tol = 0.8, timeout = 2.5 })
	end
	task.wait(0.2)
	if rec.alive then self:_removeOfficer(rec) end
	task.delay(0.4, function()
		self:_unhold(gen)
	end)
end

-- ── the arrest ───────────────────────────────────────────────────────

function ArrestStaging:_spawnCop()
	if self.cop then return end
	local out = self:_liftOut()
	-- No rotation: a model's default LookVector is -Z, which is already "into
	-- the room" here. Rotating by pi would face him back into the lift.
	local cop = self:_spawnOfficer(out, out + Vector3.new(0, 0, -10))
	if not cop then return end
	cop.Name = "COP_Officer"
	self.cop = cop
end

function ArrestStaging:_despawnCop()
	if self.cop then
		self.cop:Destroy()
		self.cop = nil
	end
end

function ArrestStaging:_targetRoot(): BasePart?
	local plr = self.target
	local char = plr and plr.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

--[[
	Heat's pacer (Heat:setArrestPacer). A gated beat waits until this says
	the room is ready, capped by Heat. Anything this does not know is ready.
]]
function ArrestStaging:readyFor(step: string, _targetName: string?): boolean
	if step == "ding" then
		if not self._converge then return true end
		for _, rec in ipairs(self._patrol) do
			if rec.alive and not rec.leaving and rec.role ~= "post" and not rec.inPlace then
				return false
			end
		end
		return true
	elseif step == "cuff" then
		if not self.cop or not self:_targetRoot() then return true end
		return self._copArrived
	elseif step == "jail" then
		local e = self._escort
		if not e then return true end
		return e.done == true
	end
	return true
end

--[[
	One entry point. `step` is the beat name Heat is broadcasting; `data.player`
	or `data.name` identifies the victim. Unknown steps are ignored rather than
	erroring, so Heat can add beats later without breaking staging.
]]
function ArrestStaging:handleStep(step: string, data: { [string]: any }?)
	data = data or {}

	-- Heat's payload names the victim in `target` (a player NAME, not a Player).
	-- `player` and `name` are accepted too so this can be driven by hand from
	-- the command bar while testing the sequence.
	local d = data :: any
	local who: Player? = nil
	for _, key in ipairs({ "target", "player", "name" }) do
		local v = d[key]
		if typeof(v) == "Instance" and v:IsA("Player") then
			who = v
			break
		elseif typeof(v) == "string" and v ~= "" then
			who = Players:FindFirstChild(v) :: Player?
			if who then break end
		end
	end

	table.insert(self.stepLog, { step = step, at = os.clock(), target = who and who.Name or nil })
	if #self.stepLog > 24 then table.remove(self.stepLog, 1) end

	if step == "converge" then
		if self.active then return end   -- never stack two arrests
		self:_beginSequence(who)
		self._stage = "converge"
		if who then
			self._converge = { target = who }
		end

	elseif step == "ding" then
		-- a ding after our own converge carries on; any other ding while an
		-- arrest is running is a second arrest, and is ignored
		if self.active and self._stage ~= "converge" then return end
		if not self.active then self:_beginSequence(who) end
		self._stage = "ding"
		self.target = who or self.target
		self:_ding()
		-- The ding lands first and alone. The doors do not move for most of a
		-- second, and that silence is what makes everyone look up.
		local token = self._seqToken
		task.delay(DING_TO_DOORS, function()
			if self.active and self._seqToken == token then self:_setDoors(true) end
		end)

	elseif step == "doors" then
		self.target = who or self.target
		self:_setDoors(true)

	elseif step == "walk" then
		self.target = who or self.target
		self._stage = "walk"
		self:_spawnCop()
		self.walkDeadline = os.clock() + COP_WALK_TIMEOUT
		local token = self._seqToken
		task.spawn(function()
			self:_copApproach(token)
		end)

	elseif step == "cuff" then
		self.target = who or self.target
		self._stage = "cuff"
		self:_cuff()

	elseif step == "jail" then
		self.target = who or self.target
		self:_toJail()

	elseif step == "release" then
		self:_release(who or self.target)

	elseif step == "abort" then
		self:_abort()
	end
end

function ArrestStaging:_beginSequence(who: Player?)
	self._seqToken += 1
	self.active = true
	self.target = who
	self._converge = nil
	self._copArrived = false
	self._escort = nil
end

-- Stand the officer squarely in front of the victim, facing them. The fallback
-- when he could not walk there, and the old cuff placement.
function ArrestStaging:_placeCopAt(root: BasePart)
	local cop = self.cop
	if not cop then return end
	local y = self:_feetOffset(cop)
	local target = root.Position
	local away = cop:GetPivot().Position - target
	local flatAway = Vector3.new(away.X, 0, away.Z)
	-- If he somehow ended up exactly on top of them, .Unit would be NaN and
	-- PivotTo would throw, killing the whole arrest. Fall back to a fixed
	-- offset instead.
	local dir = flatAway.Magnitude > 0.05 and flatAway.Unit or Vector3.new(0, 0, 1)
	local spot = target + dir * 3.2
	cop:PivotTo(CFrame.lookAt(
		Vector3.new(spot.X, y, spot.Z),
		Vector3.new(target.X, y, target.Z)))
end

--[[
	The walk to the victim. A path, re-planned whenever they move more than
	four studs from where he was heading (they are allowed to run; he follows).
	Arrived = within COP_STOP_RANGE, which is what readyFor("cuff") waits on.
]]
function ArrestStaging:_copApproach(token: number)
	local cop = self.cop
	if not cop then
		self._copArrived = true
		return
	end
	local function valid(): boolean
		return self._seqToken == token and self.cop == cop and cop.Parent ~= nil
	end
	local deadline = os.clock() + COP_WALK_TIMEOUT
	while valid() do
		local root = self:_targetRoot()
		if not root then
			self._copArrived = true
			return
		end
		local here = cop:GetPivot().Position
		if flat(root.Position - here).Magnitude <= COP_STOP_RANGE then
			self:_turnTo(cop, root.Position, 0.3)
			self._copArrived = true
			return
		end
		if os.clock() > deadline then
			-- He has been walking too long — the victim is somewhere he cannot
			-- path to (a stall, behind a desk, in the lift). Rather than let
			-- the sequence hang, close the distance and carry on. A stuck
			-- arrest would soft-lock the run for everyone, not just the victim.
			self:_placeCopAt(root)
			self._copArrived = true
			return
		end
		local goal = root.Position
		self:_walkTo(cop, goal, nil, function()
			if not valid() then return false end
			local r = self:_targetRoot()
			if not r then return false end
			if flat(r.Position - goal).Magnitude > 4 then return false end   -- they moved: re-plan
			if flat(r.Position - cop:GetPivot().Position).Magnitude <= COP_STOP_RANGE then return false end
			return os.clock() <= deadline
		end, { tol = COP_STOP_RANGE, timeout = math.max(deadline - os.clock(), 0.2) + 0.5, noSnap = true })
		task.wait()
	end
end

-- Out of the chair first: the seat is a welded physics VehicleSeat, and
-- moving a seated root drags the chair along (into the cell, before this).
-- 2026-10-05: through SeatSafe (Sit = false until the seat is empty). The
-- old weld:Destroy() could leave hum.SeatPart stuck on the chair for good.
local SeatSafe = require(script.Parent:WaitForChild("SeatSafe"))
local function unseat(hum: Humanoid)
	SeatSafe.standUp(hum)
end

-- Where the root sits above the floor when standing: R15 is HipHeight plus
-- half the root; R6 has HipHeight 0 and stands on 2-stud legs.
local function standHeight(char: Model, hum: Humanoid, root: BasePart): number
	if hum.RigType == Enum.HumanoidRigType.R6 then
		local leg = char:FindFirstChild("Left Leg") :: BasePart?
		return (if leg then leg.Size.Y else 2) + root.Size.Y / 2
	end
	return hum.HipHeight + root.Size.Y / 2
end

function ArrestStaging:_cuff()
	local root = self:_targetRoot()
	local cop = self.cop
	if cop and root then
		local dist = flat(root.Position - cop:GetPivot().Position).Magnitude
		if dist > COP_STOP_RANGE + 1 then
			self:_placeCopAt(root)
		else
			self:_turnTo(cop, root.Position, 0.05)
		end
	end
	local plr = self.target
	local char = plr and plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = 0
		hum.JumpPower = 0
		unseat(hum)
	end
	if not (plr and char and hum and root) then return end

	-- The victim turns to face him: the one frame the whole floor should see.
	local standY = root.Position.Y
	pcall(function()
		standY = standHeight(char, hum, root)
		local p = Vector3.new(root.Position.X, standY, root.Position.Z)
		local face = if cop then cop:GetPivot().Position else p + root.CFrame.LookVector
		root.CFrame = CFrame.lookAt(p, Vector3.new(face.X, standY, face.Z))
	end)

	-- Remember where they were standing so release puts them back at their
	-- desk rather than at the world spawn. Taken here, at the desk, because by
	-- the jail beat they are at the lift. Coming back to your own chair
	-- mid-day is much funnier than respawning.
	self.jailReturn[plr.UserId] = root.CFrame

	if cop then
		local e = { token = self._seqToken, plr = plr, done = false, inJail = false, gap = ESCORT_GAP }
		self._escort = e
		task.delay(CUFF_HOLD, function()
			self:_runEscort(e)
		end)
	end
end

function ArrestStaging:_carryStop(e: any)
	if not e then return end
	if e.conn then
		e.conn:Disconnect()
		e.conn = nil
	end
	if e.track then
		pcall(function() e.track:Stop(0.2) end)
		e.track = nil
	end
	local root = e.root :: BasePart?
	if root and e.carrying then
		pcall(function() root.Anchored = e.prevAnchored == true end)
	end
	e.carrying = false
end

--[[
	The perp walk. The victim's root is anchored and placed ESCORT_GAP behind
	the officer every Heartbeat, facing him — a leash, which follows his path
	round the desks closely enough at three studs. He walks to the lift, the
	gap closes up at the doors, and they go in together: the officer is gone,
	the victim is in the cell, the doors shut on an empty lift. Then the jail
	gate opens and Heat's jail beat lands on a player already in the cell.
]]
function ArrestStaging:_runEscort(e: any)
	local function valid(): boolean
		return self._seqToken == e.token and self._escort == e
	end
	if not valid() then return end
	local cop = self.cop
	local plr = e.plr :: Player
	local char = plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (cop and cop.Parent and char and root and hum) then
		e.done = true
		return
	end
	self._stage = "escort"

	e.root = root
	e.prevAnchored = root.Anchored
	e.standY = standHeight(char, hum, root)
	e.carrying = true
	root.Anchored = true
	pcall(function()
		local animator = hum:FindFirstChildOfClass("Animator")
		if animator then
			local id = if hum.RigType == Enum.HumanoidRigType.R6 then R6_WALK else R15_WALK
			local track = loadTrack(animator, id, true)
			if track then
				track.Priority = Enum.AnimationPriority.Action
				track:Play(0.2)
				track:AdjustSpeed(ESCORT_SPEED / 16)
				e.track = track
			end
		end
	end)

	e.conn = RunService.Heartbeat:Connect(function()
		if not root.Parent or not cop.Parent then return end
		local c = cop:GetPivot().Position
		local here = root.Position
		local y = e.standY
		local d = Vector3.new(c.X - here.X, 0, c.Z - here.Z)
		local p = Vector3.new(here.X, y, here.Z)
		if d.Magnitude > e.gap then
			p = Vector3.new(c.X, y, c.Z) - d.Unit * e.gap
		end
		local face = Vector3.new(c.X, y, c.Z)
		if (face - p).Magnitude > 0.05 then
			root.CFrame = CFrame.lookAt(p, face)
		end
	end)

	local function keep(): boolean
		return valid() and root.Parent ~= nil and cop.Parent ~= nil
	end
	self:_walkTo(cop, self:_liftOut(), ESCORT_SPEED, keep, { tol = 1.0, timeout = ESCORT_TIMEOUT })
	e.gap = ESCORT_GAP_DOOR
	if keep() then
		self:_walkTo(cop, self:_liftIn(), ESCORT_SPEED * 0.6, keep, { tol = 0.7, timeout = 3 })
	end
	if not valid() then
		-- cancelled: whoever cancelled it restores the player
		self:_carryStop(e)
		return
	end
	task.wait(0.25)
	if not valid() then
		self:_carryStop(e)
		return
	end

	-- In they go.
	self:_carryStop(e)
	self:_despawnCop()
	self:_putInCell(plr)
	e.inJail = true
	self:_setDoors(false)
	task.wait(DOOR_TIME)
	e.done = true
end

-- The cell. Movable inside it; the cell itself is what holds them.
function ArrestStaging:_putInCell(plr: Player): boolean
	local char = plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then return false end
	root.Anchored = false
	local jail = workspace:FindFirstChild("BrokeStreet_Jail")
	local spawnPart = jail and jail:FindFirstChild("JailSpawn") :: BasePart?
	if spawnPart then
		root.CFrame = spawnPart.CFrame * CFrame.new(0, 3, 0)
	else
		warn("[ArrestStaging] BrokeStreet_Jail.JailSpawn missing — cannot jail")
	end
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = 16
		hum.JumpPower = 0
	end
	return true
end

function ArrestStaging:_toJail()
	local e = self._escort
	local plr = self.target
	if e then self:_carryStop(e) end
	if e and e.inJail then
		-- the escort already put them in the cell; the sequence is over
		self:_cleanup()
		return
	end

	local char = plr and plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (plr and root) then
		self:_cleanup()
		return
	end
	-- No escort (no officer, no pacer, or it ran out of time): the old cut,
	-- straight to the cell from wherever they are.
	if not self.jailReturn[plr.UserId] then
		self.jailReturn[plr.UserId] = root.CFrame
	end
	self:_putInCell(plr)
	self:_cleanup()
end

-- Put a player back in charge of themselves. `teleport`: back to where they
-- were cuffed (or the spawn if that is unknown).
function ArrestStaging:_restore(plr: Player, teleport: boolean)
	local char = plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then root.Anchored = false end
	if teleport and root then
		local back = self.jailReturn[plr.UserId]
		if back then
			root.CFrame = back
		else
			local sp = workspace:FindFirstChild("SpawnLocation") :: BasePart?
			if sp then root.CFrame = sp.CFrame * CFrame.new(0, 3, 0) end
		end
	end
	self.jailReturn[plr.UserId] = nil
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = 16
		hum.JumpPower = 50
	end
end

function ArrestStaging:_release(plr: Player?)
	if plr then
		if self.active and self.target == plr then
			-- released mid-sequence (the dev panel, a bail race): end it first
			self:_cleanup()
		end
		self:_restore(plr, true)
	end
	if not self.active then self:_applyDoors() end
end

--[[
	The run ended mid-arrest (Heat's "abort" step). Nobody is left frozen,
	anchored or in a cell the sentence of which no longer exists: a victim who
	was already cuffed goes back to where they were cuffed, one who was not is
	simply given control back where they stand.
]]
function ArrestStaging:_abort()
	local plr = self.target
	local e = self._escort
	if e then self:_carryStop(e) end
	self:_cleanup()
	if plr then
		self:_restore(plr, self.jailReturn[plr.UserId] ~= nil)
	end
end

function ArrestStaging:_cleanup()
	self._seqToken += 1
	if self._escort then self:_carryStop(self._escort) end
	self:_despawnCop()
	self.active = false
	self.target = nil
	self.walkDeadline = 0
	self._stage = nil
	self._converge = nil
	self._copArrived = false
	self._escort = nil
	-- an arrest overrode every loan; the loans do not come back afterwards
	-- (the doors closed on them, as they always have)
	self._loanOpen = false
	self:_applyDoors()
end

function ArrestStaging:tick(dt: number)
	self._pollAccum += dt
	if self._pollAccum >= PATROL_POLL then
		self._pollAccum = 0
		self:_pollPatrol()
	end
end

--[[
	Called by Main when a player leaves, so an arrest in progress against someone
	who has disconnected does not leave the doors open and an officer standing in
	the middle of the floor forever.
]]
function ArrestStaging:playerLeaving(plr: Player)
	self.jailReturn[plr.UserId] = nil
	if self.target == plr then
		self:_cleanup()
	end
end

function ArrestStaging:isActive(): boolean
	return self.active
end

return ArrestStaging
