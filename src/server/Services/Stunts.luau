--!strict
--[[
	Stunts — the `stunt` slot, delivered.

	Four cosmetics were sold, equipped, showed EQUIPPED in the shop, and did
	nothing at all: CONFETTI_CANNON, ENTOURAGE, LOBSTER_LUNCH, PA_ANNOUNCEMENT.
	Their `desc` rows in Config are the spec, and this module reads them
	literally.

	── THE RULES OF A STUNT ───────────────────────────────────────────
	  * ONCE PER DAY PER PLAYER, whenever the player chooses, during TRADING.
	    Owned forever, never consumed (Config's STUNTS block explains why).
	  * The SERVER decides everything. The client only asks. A request is
	    refused unless: the phase is TRADING, the player's equipped `stunt`
	    (from Save, which already filters to owned items) is one of the four,
	    they have not fired one today, and — for the PA — the line index is
	    one of the six. The PA text is looked up here from the index; a client
	    can never put its own words on the floor.
	  * "Today" is one TRADING phase. Each day passes through TRADING exactly
	    once, so the ledger is cleared on the way IN to TRADING. That is also
	    what makes a Studio probe honest: onPhase(SHOP) then onPhase(TRADING)
	    is a new day and re-arms, exactly like the real loop.
	  * THE BELL TEARS EVERYTHING DOWN. Leaving TRADING destroys every rig,
	    plate and emitter in `Workspace.BrokeStreet_Stunts` and bumps
	    `dayToken`, so a waiter still walking, or a confetti cleanup still
	    counting down, cannot reach into the next day. Same device as
	    SetPieces' dressToken / chimpToken.
	  * NO ELEVATOR DING. Ever. The waiter borrows the lift doors through the
	    same silent `arrest:borrowDoors` SetPieces uses, only while SetPieces
	    has no scene running (so two visitors never fight over one pair of
	    doors), and an arrest always wins because borrowDoors refuses during
	    one. There is no sound in this file except the confetti cannon's cork.

	── WHY THIS IS NOT IN SETPIECES ───────────────────────────────────
	SetPieces is the events lane's and it answers Fortune: things that happen
	TO the firm. A stunt is the opposite — a player did it, on purpose, at the
	wrong moment — and it has a per-player ledger SetPieces has no reason to
	know about. The handful of helpers this needs (feet offset, the lift spot,
	loading the default walk) are copied, not shared, per the rule that
	services never require each other.

	── THE FOUR ───────────────────────────────────────────────────────
	CONFETTI_CANNON  "Usually the wrong moment." A cork, and four colours of
	                 confetti fired up out of the space above your head, which
	                 then comes down on you. Server-authored emitters toggled
	                 for a short burst (property changes replicate reliably;
	                 whether `:Emit()` does from the server is not something
	                 this game should depend on), destroyed after the longest
	                 particle has landed.

	ENTOURAGE        "Three men in suits follow you for the rest of the day."
	                 Three SEC_Agent clones, lanyard and clipboard stripped,
	                 sunglasses added, so nobody mistakes them for the SEC
	                 visit that actually costs money. They walk in SINGLE FILE
	                 ALONG THE PATH YOU WALKED — a breadcrumb trail, not a
	                 straight line at you — which is both funnier (a conga
	                 line of bodyguards) and the cheap answer to furniture:
	                 your own path already goes round the desks. Moved as
	                 rigid bodies exactly like the chimp: HumanoidRootPart
	                 anchored, its CFrame written every Heartbeat, the rest of
	                 the body hanging off it on its Motor6Ds so the default
	                 walk still plays. No Humanoid ever walks, so there is no
	                 walk fight, nothing to push, and nothing that can take a
	                 player's control. Every part is CanCollide/CanTouch/
	                 CanQuery false: they cannot shove you, trip a Touched, or
	                 pull the camera in.

	                 Dying, leaving, sitting and being carried off to the cell
	                 are all handled by the trail. Sitting and jumping record
	                 nothing, so they stand in the aisle behind your chair.
	                 A jump of more than TELEPORT studs (respawn, the cell)
	                 resets the trail and they are simply there again. They
	                 will not explain themselves.

	LOBSTER_LUNCH    "A waiter finds your desk mid-session and serves you
	                 lunch. He waits for a tip." Out of the lift, across the
	                 floor to YOUR desk (the chair you are sitting in — the
	                 same binding Wardrobe uses, because nothing in this game
	                 assigns a desk — or the nearest station if you are
	                 standing), sets a lobster down, then stands directly
	                 behind your chair holding out an empty dish.

	                 THE TIP. There is a prompt on the dish, TIP THE WAITER,
	                 and ANYBODY can press it. It costs the shared Bank a
	                 small fixed share of today's quota and is attributed to
	                 whoever pressed it, so the debrief says who paid for
	                 whose lunch. Nobody presses it and he stands there until
	                 the bell. That is the honest version of "waits for a
	                 tip": he genuinely waits, and the only way to make him
	                 go is to pay. See the compliance note below.

	PA_ANNOUNCEMENT  "There are six lines and you wrote none of them." The
	                 client shows the six; the player picks one by index; the
	                 floor gets a banner reading ON BEHALF OF <DISPLAY NAME>.
	                 Keyed on Player.Name, rendered through Names.upperForUser
	                 at the moment the record is built, and the label travels
	                 IN the record (the Names convention). No chime: a PA
	                 bing-bong is exactly the kind of sound that gets
	                 mistaken for the ding.

	── COMPLIANCE NOTE ON THE TIP (DESIGN.md §10a) ────────────────────
	The catalogue comment in Config says stunt-slot items touch nothing,
	including the Bank. The tip is the one deliberate exception and it was
	checked against the invariants rather than waved through:
	  rule 1  Bank is never purchasable — the tip only ever DEBITS.
	  rule 3  cosmetics never touch the market — no price, no position.
	  rule 5  no purchased advantage — it is a cost, voluntary, fixed, and
	          pressed by a person, not rolled.
	It is a pure, optional, fixed-price way to lose money, like the desk
	shop. If the lead wants the strict reading, set Config.STUNTS.LOBSTER
	TIP_FRACTION and TIP_MIN to 0: the prompt is never created and he stands
	there until the bell.

	── THE LARP SEVEN (2026-09-30) ────────────────────────────────────
	SCREENSHOT, JET_SET, RENTAL, BOXES, COURSE, FOLLOWERS, PARTY: fake
	flexes, played straight. Same gate, same ledger, same bell. See the
	THE LARP STUNTS section below for what each one builds.

	WIRED BY MAIN AS:
	    local stunts = Stunts.new()
	    stunts:setDayResultsProvider(function() -> { [username]: net } end)   -- SCREENSHOT
	    stunts:setBalanceProvider(function() return bank:balance() end)       -- FOLLOWERS
	    stunts:setEquippedProvider(function(plr) return save:equippedOf(plr) end)
	    stunts:setBankHandler(function(amount, reason, who) return bank:debit(amount, reason, who) end)
	    stunts:setQuotaProvider(function() return round.quota end)
	    stunts:setDoorHandler(function(open) return arrest:borrowDoors(open) end)
	    stunts:setSceneBusyProvider(function() return sp.scene ~= nil end)
	    save:onChanged(function(plr) stunts:refresh(plr) end)
	    stunts:start()
	    stunts:onPhase(phase, payload)   -- from the phase hook
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Defs = require(Shared:WaitForChild("InteractDefs"))
local Names = require(Shared:WaitForChild("Names"))
local Format = require(Shared:WaitForChild("Format"))
local ActorCollision = require(Shared:WaitForChild("ActorCollision"))
-- THE RESKIN (2026-10-11, docs/RESKIN_2026-10-11.md): THE PARTY's sparkler
-- bottle is cider, not a black liquor bottle. Guarded: missing = old look.
local SafeProps: any = (function()
	local ok, mod = pcall(function() return require(Shared:WaitForChild("SafeProps", 5) :: ModuleScript) end)
	return if ok then mod else nil
end)()
--[[
	Blender batch 16 (2026-10-05): the jet cabin, the shopping bags, the
	lunch's cloche, the car cover and its bow, the course's ring light and
	the photographer's camera are meshes when ServerStorage.PropLibrary has
	them. Every Parts builder below still runs: its parts are the fallback
	and, where they carry a prompt / a light / a SurfaceGui / a name a test
	reads, the invisible host (BSMeshHost).
]]
local PropMesh: any = (function()
	local ok, mod = pcall(function() return require(Shared:WaitForChild("PropMesh", 5) :: ModuleScript) end)
	return if ok then mod else nil
end)()

-- hide the Parts a mesh now covers (they keep their prompts, lights, guis)
local function meshHost(p: Instance)
	if p:IsA("BasePart") then
		p.Transparency = 1
		p:SetAttribute("BSMeshHost", true)
	end
end

-- materials on a mesh copy, by part-name substring (first match wins)
local function meshMaterials(m: Instance, rules: { any })
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and d.Material ~= Enum.Material.Neon and d.Material ~= Enum.Material.Glass then
			for _, r in ipairs(rules) do
				if string.find(d.Name, r[1], 1, true) then
					d.Material = r[2]
					if r[3] then d.Reflectance = r[3] end
					break
				end
			end
		end
	end
end
-- integration pass: server poses held visible on every machine (shared/PoseTag)
local PoseTag: any = (function()
	local m = game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("PoseTag", 5)
	local ok, mod = pcall(function() return require(m :: ModuleScript) end)
	return if ok and mod then mod else { mark = function() end }
end)()

local CLR = Defs.COLOR

-- Tuning comes from Config.STUNTS (appended by the lead). Every read has a
-- default so a missing block costs nothing but the ability to tune.
local ST = (Config :: any).STUNTS or {}
local CONF = ST.CONFETTI or {}
local ENT = ST.ENTOURAGE or {}
local LUN = ST.LOBSTER or {}
local PA = ST.PA or {}

local STUNT_IDS = {
	CONFETTI_CANNON = true,
	ENTOURAGE = true,
	LOBSTER_LUNCH = true,
	PA_ANNOUNCEMENT = true,
	-- THE LARP STUNTS (2026-09-30), see the FLEX section
	SCREENSHOT = true,
	JET_SET = true,
	RENTAL = true,
	BOXES = true,
	COURSE = true,
	FOLLOWERS = true,
	PARTY = true,
	-- EVENTS BATCH (2026-10-02), Services/StuntsMemes
	THE_EDIT = true,
	GLOW_UP = true,
}
local FLEX = ST.FLEX or {}

-- Only used if Config.STUNTS.PA.LINES is missing. The Config copy wins.
local FALLBACK_LINES = {
	"I would like everyone to know that I am having an excellent day.",
	"I am not leaving. I am not leaving until I have made it all back.",
	"Whoever has been using my mug: I know, and I have told HR.",
	"The four o'clock meeting has been moved to never. I will not be taking questions.",
	"Would the owner of the silver sedan in the car park please return to it. It is rolling.",
	"Please stop asking about the bank balance. The bank balance is fine.",
}

local function paLines(): { string }
	local l = PA.LINES
	if typeof(l) == "table" and #l > 0 then return l end
	return FALLBACK_LINES
end

-- Default R15 animations; the same two SetPieces uses.
local ANIM_WALK = "rbxassetid://507777826"
local ANIM_IDLE = "rbxassetid://507766666"

local FOLDER_NAME = "BrokeStreet_Stunts"
local REQUEST_REMOTE = "StuntRequest"
local EVENT_REMOTE = "StuntEvent"

-- The lift, measured by SetPieces; copied rather than shared. Only the
-- fallback matters if ELV_Elevator is missing.
local STEP_OUT = 2.4
local FLOOR_CENTRE = Vector3.new(3, 0, 0)

local BODY = {
	HumanoidRootPart = true, Head = true, UpperTorso = true, LowerTorso = true,
	LeftUpperArm = true, LeftLowerArm = true, LeftHand = true,
	RightUpperArm = true, RightLowerArm = true, RightHand = true,
	LeftUpperLeg = true, LeftLowerLeg = true, LeftFoot = true,
	RightUpperLeg = true, RightLowerLeg = true, RightFoot = true,
	Torso = true, ["Left Arm"] = true, ["Right Arm"] = true,
	["Left Leg"] = true, ["Right Leg"] = true,
}
-- What makes SEC_Agent read as the SEC. Stripped from anything that is not
-- the SEC, so three suits following a player are not a false alarm.
local SEC_PROPS = { "clip", "lanyard", "badge", "board" }

local Stunts = {}
Stunts.__index = Stunts

-- ─────────────────────────────────────────────────────────────────────
-- small helpers
-- ─────────────────────────────────────────────────────────────────────
local function num(v: any, default: number): number
	local n = tonumber(v)
	if n == nil then return default end
	return n
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function cosmeticName(id: string?): string
	if not id then return "" end
	for _, c in ipairs(Config.COSMETICS) do
		if c.id == id then return string.upper(tostring(c.name or id)) end
	end
	return id
end

local function remote(name: string): RemoteEvent
	--[[
		Never `Remotes.get` here. On the server that is a WaitForChild, and a
		name that has not been merged into Remotes.luau yet would yield
		forever INSIDE Main's construction pcall and stop the whole server
		coming up. Find it, or make it and say so.
	]]
	local folder = ReplicatedStorage:FindFirstChild("Remotes")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Remotes"
		folder.Parent = ReplicatedStorage
	end
	local r = (folder :: Instance):FindFirstChild(name)
	if r and r:IsA("RemoteEvent") then return r end
	warn(("[Stunts] Remotes.%s was not created by Remotes.luau; creating it here"):format(name))
	local made = Instance.new("RemoteEvent")
	made.Name = name
	made.Parent = folder
	return made
end

-- Pivot height above the soles, from the model itself (ArrestStaging's
-- lesson: half the bounding box floats a rig whose pivot is the root).
local function rootAboveFeet(model: Model, root: BasePart): number
	local bbCF, bbSize = model:GetBoundingBox()
	return root.Position.Y - (bbCF.Position.Y - bbSize.Y / 2)
end

local function loadTrack(anim: Animator, id: string): AnimationTrack?
	local a = Instance.new("Animation")
	a.AnimationId = id
	local ok, track = pcall(function() return anim:LoadAnimation(a) end)
	if not ok or not track then return nil end
	local t = track :: AnimationTrack
	t.Looped = true
	return t
end

local function newPart(parent: Instance, name: string, size: Vector3, colour: Color3, cf: CFrame, shape: Enum.PartType?): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = colour
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then p.Shape = shape end
	p.CFrame = cf
	p.Parent = parent
	return p
end

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = a
end

--[[
	Close a prop off the way Wardrobe does: an invisible Root at the model's
	own origin (base at y = 0), everything welded to it, the root anchored.
	One PivotTo then puts the base on a surface, upright, with no per-prop
	offsets — and no rotated cylinder as PrimaryPart to throw the roll away.
]]
local function finishProp(model: Model): Model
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
		if d:IsA("BasePart") and d ~= root then weld(root, d) end
	end
	model.PrimaryPart = root
	root.Anchored = true
	return model
end

local DISC = CFrame.Angles(0, 0, math.rad(90))   -- a cylinder's round axis is X

--[[
	THE LUNCH, as a silver cloche on a plate. The first version modelled a
	lobster from boxes and cylinders, and a lobster built from boxes does not
	read as a lobster (the owner's review, 2026-09-29: it read as something
	else entirely, which is not PG-13). A domed lid is unmistakably an
	expensive lunch from across the floor, and the banner names the dish.
	The dome is a sphere mesh centred on the plate, so its lower half sits
	inside the plate and the desk top: 0.6 tall, 0.3 of it showing.
]]
local function buildLunch(): Model
	local m = Instance.new("Model")
	m.Name = "STN_Lunch"
	newPart(m, "Rim", Vector3.new(0.04, 1.36, 1.36), CLR.gold, CFrame.new(0, 0.02, 0) * DISC, Enum.PartType.Cylinder)
	newPart(m, "Plate", Vector3.new(0.05, 1.28, 1.28), CLR.white, CFrame.new(0, 0.05, 0) * DISC, Enum.PartType.Cylinder)
	local dome = newPart(m, "Cloche", Vector3.new(1.0, 0.6, 1.0), CLR.metal, CFrame.new(0, 0.075, 0))
	dome.Material = Enum.Material.Metal
	dome.Reflectance = 0.4
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = dome
	local knob = newPart(m, "Knob", Vector3.new(0.14, 0.14, 0.14), CLR.metal, CFrame.new(0, 0.42, 0), Enum.PartType.Ball)
	knob.Material = Enum.Material.Metal
	knob.Reflectance = 0.4
	-- a folded napkin beside it, so it is a place setting and not a bell
	local napkin = newPart(m, "Napkin", Vector3.new(0.36, 0.05, 0.22), CLR.white, CFrame.new(0.52, 0.08, 0.5) * CFrame.Angles(0, math.rad(20), 0))
	-- the Blender cloche, handle, napkin and cutlery; Rim and Plate stay Parts
	local mesh = PropMesh and PropMesh.clone("LUN_Cloche", "LUN_Dome", Vector3.new(0, 0.225, 0))
	if mesh then
		for _, p in ipairs(PropMesh.parts(mesh)) do
			p.Anchored = false
			p.Massless = true
			p.CastShadow = false
		end
		meshMaterials(mesh, { { "LUN_Dome", Enum.Material.Metal, 0.4 }, { "LUN_Handle", Enum.Material.Metal, 0.4 },
			{ "LUN_Cutlery", Enum.Material.Metal, 0.3 }, { "LUN_Napkin", Enum.Material.Fabric } })
		mesh.Parent = m
		meshHost(dome)
		meshHost(knob)
		meshHost(napkin)
	end
	return finishProp(m)
end

-- The dish he holds out. Empty.
local function buildDish(): Model
	local m = Instance.new("Model")
	m.Name = "STN_TipDish"
	local d = newPart(m, "Dish", Vector3.new(0.05, 0.72, 0.72), CLR.metal, CFrame.new(0, 0.025, 0) * DISC, Enum.PartType.Cylinder)
	d.Material = Enum.Material.Metal
	d.Reflectance = 0.35
	return finishProp(m)
end

-- ─────────────────────────────────────────────────────────────────────
function Stunts.new()
	local self = setmetatable({}, Stunts)

	self.request = remote(REQUEST_REMOTE)
	self.event = remote(EVENT_REMOTE)
	self.rng = Random.new()
	self.templates = ServerStorage:FindFirstChild("SetPieces")
	if not self.templates then
		warn("[Stunts] ServerStorage.SetPieces missing — no entourage and no waiter")
	end

	self.equippedProvider = nil :: ((Player) -> any)?
	self.bankHandler = nil :: ((number, string, string?) -> (boolean, string?))?
	self.quotaProvider = nil :: (() -> number)?
	self.doorHandler = nil :: ((boolean) -> boolean)?
	self.sceneBusy = nil :: (() -> boolean)?

	self.trading = false
	self.dayToken = 0
	self.ledger = {} :: { [string]: string }        -- Player.Name -> stunt fired today
	self.lastAsk = {} :: { [string]: number }       -- Player.Name -> os.clock, debounce
	self.crews = {} :: { [string]: any }            -- Player.Name -> entourage
	self.lunches = {} :: { [string]: any }          -- Player.Name -> waiter scene
	self.doorsHeld = false
	self.started = false

	-- THE LARP STUNTS
	self.banner = remote("MarketEvent")         -- the floor's notification banner (Alerts)
	self.flex = {} :: { [string]: any }          -- Player.Name -> the set / car / bags / course
	self.followers = {} :: { [string]: any }     -- Player.Name -> six interns
	self.party = nil :: any                      -- one party on the floor at a time
	self.flexLog = {} :: { any }                 -- what the tests read back
	self.dayResultsProvider = nil :: (() -> { [string]: number })?
	self.balanceProvider = nil :: (() -> number)?
	self.lastBalance = nil :: number?

	self:_findLift()
	return self
end

-- THE SCREENSHOT's small print: today's real P&L per player.
function Stunts:setDayResultsProvider(fn: () -> { [string]: number }) self.dayResultsProvider = fn end
-- THE FOLLOWERS applaud when this goes up.
function Stunts:setBalanceProvider(fn: () -> number) self.balanceProvider = fn end

function Stunts:setEquippedProvider(fn: (Player) -> any) self.equippedProvider = fn end
function Stunts:setBankHandler(fn: (number, string, string?) -> (boolean, string?)) self.bankHandler = fn end
function Stunts:setQuotaProvider(fn: () -> number) self.quotaProvider = fn end
function Stunts:setDoorHandler(fn: (boolean) -> boolean) self.doorHandler = fn end
function Stunts:setSceneBusyProvider(fn: () -> boolean) self.sceneBusy = fn end

function Stunts:_findLift()
	local map = workspace:FindFirstChild("BrokeStreet_Map")
	local furn = map and map:FindFirstChild("Furnishings")
	local elv = furn and furn:FindFirstChild("ELV_Elevator")
	local l = elv and elv:FindFirstChild("ELV_DoorL", true) :: BasePart?
	local r = elv and elv:FindFirstChild("ELV_DoorR", true) :: BasePart?
	if l and r then
		local mid = l.Position:Lerp(r.Position, 0.5)
		self.liftOut = Vector3.new(mid.X, 0, mid.Z - STEP_OUT)
		self.liftIn = Vector3.new(mid.X, 0, mid.Z - 0.6)
	else
		self.liftOut = Vector3.new(0.69, 0, 45.27)
		self.liftIn = Vector3.new(0.69, 0, 47.0)
	end
end

function Stunts:_folder(): Folder
	local f = workspace:FindFirstChild(FOLDER_NAME)
	if not f then
		f = Instance.new("Folder")
		f.Name = FOLDER_NAME
		f.Parent = workspace
	end
	return f :: Folder
end

function Stunts:_equippedStunt(plr: Player): string?
	if not self.equippedProvider then return nil end
	local ok, res = pcall(self.equippedProvider :: any, plr)
	if not ok or typeof(res) ~= "table" then return nil end
	local id = res.stunt
	if typeof(id) == "string" and STUNT_IDS[id] then return id end
	return nil
end

-- ─────────────────────────────────────────────────────────────────────
-- the client's view of it
-- ─────────────────────────────────────────────────────────────────────
function Stunts:_stateFor(plr: Player): any
	local id = self:_equippedStunt(plr)
	return {
		kind = "state",
		stunt = id,
		name = cosmeticName(id),
		trading = self.trading,
		armed = id ~= nil and self.trading and self.ledger[plr.Name] == nil,
		used = self.ledger[plr.Name],
		lines = if id == "PA_ANNOUNCEMENT" then paLines() else nil,
	}
end

-- Tell one player where they stand. Main calls this on every profile sync,
-- so equipping a stunt in the shop lights the chip with no extra remote.
function Stunts:refresh(plr: Player)
	if not plr or not plr.Parent then return end
	self.event:FireClient(plr, self:_stateFor(plr))
end

function Stunts:_refreshAll()
	for _, p in ipairs(Players:GetPlayers()) do self:refresh(p) end
end

function Stunts:_refuse(plr: Player, reason: string)
	self.event:FireClient(plr, { kind = "refused", reason = reason })
end

-- ─────────────────────────────────────────────────────────────────────
-- the request
-- ─────────────────────────────────────────────────────────────────────
function Stunts:_onRequest(plr: Player, req: any)
	if typeof(req) ~= "table" then return end
	if req.action == "hello" then
		self:refresh(plr)
		return
	end
	if req.action ~= "fire" then return end

	-- a held key or a double tap is one request, not two
	local now = os.clock()
	if now - (self.lastAsk[plr.Name] or -math.huge) < 0.5 then return end
	self.lastAsk[plr.Name] = now

	local id = self:_equippedStunt(plr)
	if not id then
		self:_refuse(plr, "NO STUNT EQUIPPED")
		return
	end
	local ok, why = self:_perform(plr, id, req.line, true)
	if not ok then self:_refuse(plr, why or "NOT NOW") end
	self:refresh(plr)
end

--[[
	The one gate. The caller has already decided WHICH stunt (the equipped
	one, or devFire's argument). `checkLedger` is false only on devFire's
	staging path; the phase check is never skipped, because a stunt outside
	TRADING would outlive the bell that is meant to clear it. A success is
	always written to the ledger, whichever path it came through.
]]
function Stunts:_perform(plr: Player, id: string, line: any, checkLedger: boolean): (boolean, string?)
	if not self.trading then return false, "THE MARKET IS CLOSED" end
	if not STUNT_IDS[id] then return false, "NO SUCH STUNT" end
	if checkLedger and self.ledger[plr.Name] ~= nil then
		return false, "ALREADY DONE TODAY"
	end

	local ok, why
	if id == "CONFETTI_CANNON" then
		ok, why = self:_confetti(plr)
	elseif id == "ENTOURAGE" then
		ok, why = self:_entourage(plr)
	elseif id == "LOBSTER_LUNCH" then
		ok, why = self:_lunch(plr)
	elseif id == "PA_ANNOUNCEMENT" then
		ok, why = self:_announce(plr, line)
	elseif id == "SCREENSHOT" then
		ok, why = self:_screenshot(plr)
	elseif id == "JET_SET" then
		ok, why = self:_jetSet(plr)
	elseif id == "RENTAL" then
		ok, why = self:_rental(plr)
	elseif id == "BOXES" then
		ok, why = self:_boxes(plr)
	elseif id == "COURSE" then
		ok, why = self:_course(plr)
	elseif id == "FOLLOWERS" then
		ok, why = self:_followersStunt(plr)
	elseif id == "PARTY" then
		ok, why = self:_party(plr)
	elseif id == "THE_EDIT" and self._theEdit then
		ok, why = self:_theEdit(plr)
	elseif id == "GLOW_UP" and self._glowUp then
		ok, why = self:_glowUp(plr)
	end
	if ok then
		self.ledger[plr.Name] = id
		print(("[Stunts] %s fired %s"):format(plr.Name, id))
		pcall(function() require(script.Parent.Analytics).stuntUsed(plr, id) end) -- S3
		-- OCT4 P2: a player bought this; it is never refused, but the
		-- EventDirector records it so the next random event spaces after it
		pcall(function()
			local m = script.Parent:FindFirstChild("EventDirector")
			if m then (require(m) :: any).get():note("STUNT_" .. id, 24) end
		end)
	end
	return ok == true, why
end

local function rootOf(plr: Player): (BasePart?, Humanoid?)
	local char = plr.Character
	if not char then return nil, nil end
	local root = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not hum or hum.Health <= 0 then return nil, nil end
	return root, hum
end

-- ═════════════════════════════════════════════════════════════════════
-- CONFETTI_CANNON
-- ═════════════════════════════════════════════════════════════════════
local CONFETTI_COLOURS = { CLR.gold, CLR.white, CLR.red, CLR.teal }

function Stunts:_confetti(plr: Player): (boolean, string?)
	local root = rootOf(plr)
	if not root then return false, "YOU ARE NOT ON THE FLOOR" end

	local burst = num(CONF.BURST, 0.35)
	local rate = num(CONF.RATE, 260)
	local lifeMax = num(CONF.LIFETIME, 4.4)
	local height = num(CONF.HEIGHT, 2.6)   -- above the root: just over the head

	local host = Instance.new("Part")
	host.Name = "STN_Confetti_" .. plr.Name
	host.Size = Vector3.new(0.2, 0.2, 0.2)
	host.Transparency = 1
	host.Anchored = true
	host.CanCollide = false
	host.CanQuery = false
	host.CanTouch = false
	host.CFrame = CFrame.new(root.Position + Vector3.new(0, height, 0))
	host:SetAttribute("BSOwner", plr.Name)

	local emitters = {}
	for i, colour in ipairs(CONFETTI_COLOURS) do
		local e = Instance.new("ParticleEmitter")
		e.Name = "Confetti" .. i
		e.Color = ColorSequence.new(colour)
		if typeof(CONF.TEXTURE) == "string" and CONF.TEXTURE ~= "" then
			e.Texture = CONF.TEXTURE
		end
		e.EmissionDirection = Enum.NormalId.Top
		e.Speed = NumberRange.new(num(CONF.SPEED_MIN, 18), num(CONF.SPEED_MAX, 28))
		e.SpreadAngle = Vector2.new(38, 38)
		e.Acceleration = Vector3.new(0, -26, 0)
		e.Drag = 2.2
		e.Lifetime = NumberRange.new(lifeMax * 0.72, lifeMax)
		e.Size = NumberSequence.new(0.28)
		e.Squash = NumberSequence.new(0.55)          -- a strip of paper, not a dot
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-320, 320)
		e.LightEmission = 0.1
		e.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.8, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
		e.Rate = rate / #CONFETTI_COLOURS
		e.Enabled = false
		e.Parent = host
		table.insert(emitters, e)
	end

	-- The cork: the verified library pop the champagne already uses.
	local cork = Instance.new("Sound")
	cork.Name = "Cork"
	cork.SoundId = Defs.SOUNDS.CORK
	cork.Volume = 0.9
	cork.PlaybackSpeed = 0.82
	cork.RollOffMaxDistance = 90
	cork.Parent = host

	host.Parent = self:_folder()
	pcall(function() cork:Play() end)
	for _, e in ipairs(emitters) do e.Enabled = true end

	local token = self.dayToken
	task.delay(burst, function()
		for _, e in ipairs(emitters) do
			if e.Parent then e.Enabled = false end
		end
	end)
	-- Gone once the last strip has landed. The bell also takes it, earlier.
	task.delay(burst + lifeMax + 1, function()
		if self.dayToken == token and host.Parent then host:Destroy() end
	end)
	return true
end

-- ═════════════════════════════════════════════════════════════════════
-- rigs, shared by the entourage and the waiter
-- ═════════════════════════════════════════════════════════════════════
--[[
	Clone a SetPieces rig as a RIGID BODY.

	  * every script inside is destroyed (the Animate LocalScript would
	    otherwise fight the server's own tracks)
	  * every part is non-colliding, non-touching and non-queryable
	  * HumanoidRootPart alone is anchored; everything else hangs off it on
	    its Motor6Ds, so writing root.CFrame moves the man and the Animator
	    still animates the limbs
	  * the Humanoid's state machine is switched off and its name and health
	    are hidden — "SEC_Agent" floating over a bodyguard's head would be
	    the one thing he explained about himself
]]
function Stunts:_rig(templateName: string, name: string, at: Vector3, facing: Vector3): any?
	local template = self.templates and self.templates:FindFirstChild(templateName)
	if not template or not template:IsA("Model") then
		warn("[Stunts] missing rig ServerStorage.SetPieces." .. templateName)
		return nil
	end
	local m = (template :: Model):Clone()
	m.Name = name

	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BaseScript") or d:IsA("ModuleScript") then
			d:Destroy()
		end
	end
	local root = m:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then root = m.PrimaryPart end
	if not root then
		m:Destroy()
		warn("[Stunts] " .. templateName .. " has no root part")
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
	-- CanCollide alone does not hold: the Humanoid turns its torso's
	-- collision back on. The collision group does (see ActorCollision).
	ActorCollision.actor(m)
	local hum = m:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		-- held as a local: a statement opening with `(` is the Luau trap
		local h: any = hum
		pcall(function() h.EvaluateStateMachine = false end)
	end

	local feet = rootAboveFeet(m, root :: BasePart)
	local look = flat(facing - at)
	if look.Magnitude < 0.01 then look = Vector3.new(0, 0, -1) end
	local rig = {
		model = m, root = root, hum = hum, feet = feet,
		pos = at, look = look.Unit, walk = nil :: AnimationTrack?, idle = nil :: AnimationTrack?,
		walking = false,
	}
	self:_place(rig)
	m.Parent = self:_folder()

	if hum then
		local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator")
		animator.Parent = hum
		-- A rig can name its own animations (NpcFactory's R6 rigs do: the
		-- default ids here are R15 and do nothing on an R6 body).
		rig.walk = loadTrack(animator :: Animator, m:GetAttribute("WalkAnim") or ANIM_WALK)
		rig.idle = loadTrack(animator :: Animator, m:GetAttribute("IdleAnim") or ANIM_IDLE)
		if rig.idle then rig.idle:Play() end
	end
	return rig
end

function Stunts:_place(rig: any)
	local p = rig.pos + Vector3.new(0, rig.feet, 0)
	-- PERF (2026-10-18): a party's crowd and a parked crew stand still most frames;
	-- writing the same frame still moves the whole assembly and replicates it
	-- (measured: this setter was 9.3 ms/s of server Lua at a PARTY + ENTOURAGE)
	local cf = CFrame.lookAt(p, p + rig.look)
	if rig.root.CFrame == cf then return end
	rig.root.CFrame = cf
end

function Stunts:_gait(rig: any, speed: number)
	local walk = rig.walk
	if not walk then return end
	if speed > 0.6 then
		if not rig.walking then
			walk:Play(0.15)
			rig.walking = true
		end
		walk:AdjustSpeed(math.clamp(speed / 14, 0.4, 1.8))
	elseif rig.walking then
		walk:Stop(0.25)
		rig.walking = false
	end
end

-- Turn toward `dir` (flat), eased by `rate` per second.
local function ease(from: Vector3, dir: Vector3, rate: number, dt: number): Vector3
	local d = flat(dir)
	if d.Magnitude < 0.01 then return from end
	local blended = from:Lerp(d.Unit, math.clamp(rate * dt, 0, 1))
	if blended.Magnitude < 0.01 then return d.Unit end
	return blended.Unit
end

-- The characters of everyone, plus our own folder: what a ground ray ignores.
function Stunts:_rayIgnore(): { Instance }
	local out: { Instance } = { self:_folder() }
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then table.insert(out, p.Character) end
	end
	return out
end

function Stunts:_groundY(at: Vector3, from: number?): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = self:_rayIgnore()
	params.RespectCanCollide = true
	local origin = Vector3.new(at.X, from or (at.Y + 4), at.Z)
	local hit = workspace:Raycast(origin, Vector3.new(0, -40, 0), params)
	return hit and hit.Position.Y or nil
end

--[[
	The office floor, once. The waiter walks on ONE height for his whole trip:
	a per-waypoint ray can land on a chair base or the spawn pad and float
	him, and the room is a single level (SetPieces stands everybody at y=0
	for the same reason). Cast from 6 studs, under the ceiling, at the open
	middle of the room.
]]
function Stunts:_floorY(): number
	if self.floorHeight then return self.floorHeight end
	local y = self:_groundY(FLOOR_CENTRE, 6)
	if not y or math.abs(y) > 3 then y = 0 end
	self.floorHeight = y
	return y :: number
end

-- Remove the things that make SEC_Agent the SEC.
local function stripSec(m: Model)
	for _, d in ipairs(m:GetDescendants()) do
		if d.Parent and not BODY[d.Name]
			and (d:IsA("Accessory") or d:IsA("Tool") or d:IsA("Model") or d:IsA("BasePart")) then
			local n = string.lower(d.Name)
			for _, pat in ipairs(SEC_PROPS) do
				if string.find(n, pat, 1, true) then
					d:Destroy()
					break
				end
			end
		end
	end
end

-- PLACEHOLDERS (2026-10-14): the entourage wears the fitted wayfarer
-- (shared/HeadFit: SWF_Wayfarer when PropLibrary has it, else its Parts
-- pair), the same pair THE GLOW UP puts on. Lenses are named STN_Shades,
-- which is what the tests look for. Guarded: no HeadFit, the dark bar.
local HeadFit: any = (function()
	local ok, mod = pcall(function() return require(Shared:WaitForChild("HeadFit", 5) :: ModuleScript) end)
	return if ok then mod else nil
end)()

-- Dark glasses on a Head, welded. Offsets are fractions of the head so a
-- rescaled rig keeps them on the face.
local function addShades(m: Model)
	local head = m:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then return end
	if HeadFit then
		local ok, res = pcall(HeadFit.shades, head, m, "STN_Shades", "STN_ShadesFrame")
		if ok and res and res.lenses and res.lenses[1] then return end
		warn("[Stunts] entourage shades did not fit: " .. tostring(res))
		-- a half-built pair comes off before the bar goes on
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") and string.sub(d.Name, 1, 10) == "STN_Shades" then d:Destroy() end
		end
	end
	local s = head.Size
	local cf = head.CFrame * CFrame.new(0, s.Y * 0.1, -(s.Z / 2 + 0.03))
	local bar = newPart(m, "STN_Shades", Vector3.new(s.X * 0.84, s.Y * 0.18, 0.06),
		Color3.fromRGB(20, 22, 28), cf)
	bar.Material = Enum.Material.Glass
	bar.Reflectance = 0.35
	weld(head, bar)
end

-- ═════════════════════════════════════════════════════════════════════
-- ENTOURAGE
-- ═════════════════════════════════════════════════════════════════════
local E_COUNT = math.clamp(math.floor(num(ENT.COUNT, 3)), 1, 5)
local E_FIRST = num(ENT.FIRST, 4.5)        -- studs of path between you and the first
local E_SPACING = num(ENT.SPACING, 3.2)    -- studs of path between each of them
local E_SPEED = num(ENT.MAX_SPEED, 22)     -- faster than a player, so they never lose you
local E_SNAP = num(ENT.SNAP, 24)           -- further than this from their spot: just be there
local E_GAP = num(ENT.MIN_GAP, 2.6)        -- never step closer to you than this
local E_STEP = 0.6                         -- record a breadcrumb every this many studs
local E_TELEPORT = 14                      -- a jump this big is a respawn or the cell
local E_KEEP = E_FIRST + E_SPACING * E_COUNT + 6

--[[
	Start a straight trail behind the player, in the first direction with
	clear floor — behind, then the diagonals, then the sides, then in front —
	so the three men do not begin the day standing inside a desk.
]]
function Stunts:_freshTrail(root: BasePart): { Vector3 }
	local look = flat(root.CFrame.LookVector)
	if look.Magnitude < 0.01 then look = Vector3.new(0, 0, -1) end
	look = look.Unit
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = self:_rayIgnore()
	params.RespectCanCollide = true

	-- Most clearance wins; ties go to "behind", which is listed first. Cast
	-- at knee height, under the desk tops, so a desk counts as in the way
	-- only where its legs or modesty panel actually are.
	local chosen = -look
	local bestClear = -1
	local origin = root.Position - Vector3.new(0, 1.6, 0)
	for _, deg in ipairs({ 180, 135, -135, 90, -90, 45, -45, 0 }) do
		local dir = CFrame.Angles(0, math.rad(deg), 0):VectorToWorldSpace(look)
		local hit = workspace:Raycast(origin, dir * E_KEEP, params)
		local clear = hit and (hit.Position - origin).Magnitude or E_KEEP
		if clear > bestClear + 0.5 then
			bestClear = clear
			chosen = dir
		end
	end

	local y = self:_groundY(root.Position, root.Position.Y) or 0
	local base = Vector3.new(root.Position.X, y, root.Position.Z)
	local trail = {}
	-- oldest first; the head (newest) is the player's spot
	for k = math.ceil(E_KEEP), 0, -1 do
		table.insert(trail, base + chosen * k)
	end
	return trail
end

-- The point `d` studs of path back from `head`, walking the trail newest to oldest.
local function alongTrail(trail: { Vector3 }, head: Vector3, d: number): Vector3
	local prev = head
	local left = d
	for i = #trail, 1, -1 do
		local p = trail[i]
		local seg = flat(p - prev).Magnitude
		if seg >= left and seg > 0 then
			return prev:Lerp(p, left / seg)
		end
		left -= seg
		prev = p
	end
	return trail[1] or head
end

local function pruneTrail(trail: { Vector3 })
	local total = 0
	for i = #trail, 2, -1 do
		total += flat(trail[i] - trail[i - 1]).Magnitude
		if total > E_KEEP then
			-- keep trail[i - 1], the point that carries the path past E_KEEP
			for _ = 1, i - 2 do table.remove(trail, 1) end
			return
		end
	end
end

function Stunts:_entourage(plr: Player): (boolean, string?)
	local root = rootOf(plr)
	if not root then return false, "YOU ARE NOT ON THE FLOOR" end
	if self.crews[plr.Name] then return false, "THEY ARE ALREADY HERE" end

	local trail = self:_freshTrail(root)
	local head = trail[#trail]
	local crew = { owner = plr.Name, userId = plr.UserId, trail = trail, rigs = {} }
	for i = 1, E_COUNT do
		local at = alongTrail(trail, head, E_FIRST + (i - 1) * E_SPACING)
		local guard = self.templates ~= nil and self.templates:FindFirstChild("NPC_Bodyguard") ~= nil
		local rig = self:_rig(if guard then "NPC_Bodyguard" else "SEC_Agent",
			("STN_Entourage_%s_%d"):format(plr.Name, i), at, head)
		if rig then
			if not guard then
				stripSec(rig.model)
				addShades(rig.model)
			end
			rig.model:SetAttribute("BSOwner", plr.Name)
			table.insert(crew.rigs, rig)
		end
	end
	if #crew.rigs == 0 then return false, "NOBODY CAME" end
	self.crews[plr.Name] = crew
	self:_entourageShow(plr, crew, root)
	return true
end

--[[
	(2026-10-04) THE ENTOURAGE'S LIGHT SHOW — the arrival, not a party. Four
	cool-white lasers from a point above and behind you fan forward over the
	floor you are walking into, and they come WITH you (follow = your root)
	for SHOW.SECONDS; one ice-blue spot rides over your head. A short cool
	wash on every screen (StuntEvent party, tint "escort", pulse: the client
	puts back whatever wash was on before). Then it is three men in suits
	again for the rest of the day. The show lives in its own model in the
	stunt folder, so the bell, your leaving and its own clock all take it.
]]
function Stunts:_entourageShow(plr: Player, crew: any, root: BasePart)
	local S = (ENT.SHOW or {}) :: any
	local secs = num(S.SECONDS, 10)
	if secs <= 0 then return end
	local holder = Instance.new("Model")
	holder.Name = "STN_EntourageShow_" .. plr.Name
	holder:SetAttribute("BSOwner", plr.Name)
	holder.Parent = self:_folder()
	local flatLook = flat(root.CFrame.LookVector)
	if flatLook.Magnitude < 0.01 then flatLook = Vector3.new(0, 0, -1) end
	local base = CFrame.lookAt(root.Position, root.Position + flatLook.Unit)
	crew.show = self:_lightShow(holder, "escort", base * CFrame.new(0, 6.5, 5),
		{ beams = math.floor(num(S.BEAMS, 4)), range = num(S.RANGE, 16), sweep = math.rad(32),
			tilt = math.rad(-24), speed = 0.8, spots = 1, target = root.Position, spotHeight = 8,
			follow = root, seconds = secs })
	crew.showHolder = holder
	self.event:FireAllClients({ kind = "party", on = true, seconds = secs, tint = "escort", pulse = true })
	self:_log("ENTOURAGE_SHOW", plr.Name, { beams = #crew.show.beams, seconds = secs })
	task.delay(secs + 0.5, function()
		if holder.Parent then holder:Destroy() end
	end)
end

function Stunts:_stepCrew(crew: any, dt: number)
	local plr = Players:FindFirstChild(crew.owner)
	if not plr or not plr:IsA("Player") then return end
	local root, hum = rootOf(plr)
	local trail = crew.trail

	local head = trail[#trail]
	local you = head
	if root and hum then
		local here = root.Position
		local last = trail[#trail]
		local moved = flat(here - last).Magnitude
		local seated = hum.Sit or hum.SeatPart ~= nil
		you = Vector3.new(here.X, last.Y, here.Z)
		if moved > E_TELEPORT and not seated then
			-- respawned, or carried to the cell: start again from here
			crew.trail = self:_freshTrail(root)
			trail = crew.trail
			head = trail[#trail]
		elseif not seated then
			if moved > E_STEP then
				--[[
					Airborne is judged from our own ray, not FloorMaterial:
					the server's copy of a client-owned Humanoid is not a
					number worth betting three bodyguards on. Standing height
					is HipHeight plus half the root; more than a stud over
					that and you are mid-jump, which records nothing.
				]]
				local y = self:_groundY(here, here.Y)
				local stand = hum.HipHeight + root.Size.Y / 2
				if y and here.Y - y <= stand + 1.0 then
					table.insert(trail, Vector3.new(here.X, y, here.Z))
					pruneTrail(trail)
				end
			end
			-- the live head, so they move with you rather than in 0.6-stud hops
			head = Vector3.new(here.X, trail[#trail].Y, here.Z)
		end
	end

	for i, rig in ipairs(crew.rigs) do
		if not rig.model.Parent then continue end
		local target = alongTrail(trail, head, E_FIRST + (i - 1) * E_SPACING)
		local delta = flat(target - rig.pos)
		local dist = delta.Magnitude
		local step = 0

		if dist > E_SNAP then
			rig.pos = target
		elseif flat(target - you).Magnitude < E_GAP and flat(rig.pos - you).Magnitude >= E_GAP then
			-- you doubled back into the line: hold, do not walk through you
			step = 0
		elseif dist > 0.05 then
			step = math.min(dist, E_SPEED * dt)
			local nextPos = rig.pos + delta.Unit * step
			rig.pos = Vector3.new(nextPos.X, target.Y, nextPos.Z)
		end

		if step > 0.01 then
			rig.look = ease(rig.look, delta, 10, dt)
		else
			rig.look = ease(rig.look, you - rig.pos, 4, dt)
		end
		self:_gait(rig, step / math.max(dt, 1e-3))
		self:_place(rig)
	end
end

-- ═════════════════════════════════════════════════════════════════════
-- LOBSTER_LUNCH
-- ═════════════════════════════════════════════════════════════════════
local L_SPEED = num(LUN.WALK_SPEED, 8)
local L_BEHIND = num(LUN.STAND_BEHIND, 2.8)   -- studs behind the chair
local L_SIDE = num(LUN.STAND_SIDE, 1.2)       -- and this far to one side
local CARRY = CFrame.new(0, 0.55, -1.15)      -- in front of the chest, off the root

function Stunts:_stations(): { Model }
	if self.stationList and #self.stationList > 0 then return self.stationList end
	local list = {}
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("Model") and d.Name:match("^TraderStation_") then table.insert(list, d) end
	end
	table.sort(list, function(a, b) return a.Name < b.Name end)
	self.stationList = list
	return list
end

local function seatOf(station: Model): BasePart?
	for _, d in ipairs(station:GetDescendants()) do
		if d:IsA("Seat") or d:IsA("VehicleSeat") then return d :: any end
	end
	return nil
end

local function topOf(station: Model): BasePart?
	local t = station:FindFirstChild("DSK_Top", true)
	return (t and t:IsA("BasePart")) and t or nil
end

--[[
	Whose desk. The chair the player is in, if any (Wardrobe's binding), else
	the station nearest to them. Returns the station, its desk top and the
	seat position the geometry is framed against.
]]
function Stunts:_deskFor(plr: Player, root: BasePart): (Model?, BasePart?, Vector3?)
	local char = plr.Character
	local best, bestD = nil, math.huge
	for _, st in ipairs(self:_stations()) do
		local seat = seatOf(st)
		local top = topOf(st)
		if seat and top then
			local occ = (seat :: any).Occupant
			if occ and occ.Parent == char then
				return st, top, seat.Position
			end
			local d = flat(top.Position - root.Position).Magnitude
			if d < bestD then best, bestD = st, d end
		end
	end
	if best then
		local seat = seatOf(best)
		return best, topOf(best), seat and seat.Position or nil
	end
	return nil, nil, nil
end

--[[
	Where the plate goes, framed off the anchored DSK_Top (never the station
	pivot — Wardrobe measured that one drifting 8 studs). The player's edge of
	the desk is whichever horizontal axis points at the seat; the plate sits
	0.85 in from that edge and 2 studs to the side, on the opposite side from
	Wardrobe's desk-slot prop at local +X, so a Fern and a lobster do not
	share a patch.
]]
local function plateSpot(top: BasePart, seatPos: Vector3): CFrame
	local rel = top.CFrame:PointToObjectSpace(seatPos)
	local half = top.Size / 2
	local x, z, yaw
	if math.abs(rel.Z) >= math.abs(rel.X) then
		local s = if rel.Z >= 0 then 1 else -1
		x = -math.min(2.0, math.max(half.X - 0.8, 0))
		z = s * math.max(half.Z - 0.85, 0)
		yaw = if s > 0 then math.rad(90) else math.rad(-90)
	else
		local s = if rel.X >= 0 then 1 else -1
		x = s * math.max(half.X - 0.85, 0)
		z = -math.min(2.0, math.max(half.Z - 0.8, 0))
		yaw = if s > 0 then 0 else math.pi
	end
	return top.CFrame * CFrame.new(x, half.Y, z) * CFrame.Angles(0, yaw, 0)
end

--[[
	The plate's spot, MEASURED rather than assumed. plateSpot is the preferred
	patch, but the test suite found it landing on the keyboard feet and the
	desk phone's cord (2026-09-29): the player's edge of every desk is full.
	So search the whole desktop, nearest the preferred patch first, and take
	the first footprint a box query finds empty. Bounding boxes err on the side of
	clear, which is the right way round for putting a lobster down.

	Wardrobe's desk cosmetics are CanQuery = false and invisible to this; the
	preference for the side opposite its slot (in plateSpot) still keeps
	them apart. If nothing is clear, the preferred patch is used anyway.
]]
function Stunts:_clearPlateSpot(top: BasePart, seatPos: Vector3, size: Vector3): CFrame
	local base = plateSpot(top, seatPos)
	local half = top.Size / 2
	local exclude: { Instance } = { top, self:_folder() }
	local stage = workspace:FindFirstChild("BrokeStreet_Stage")
	if stage then table.insert(exclude, stage) end
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then table.insert(exclude, p.Character) end
	end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude

	--[[
		The whole desktop on a 0.25-stud grid, nearest the preferred patch
		first. A line along the player's edge was not enough: measured on
		TraderStation_4, phone + keyboard + mouse pad fill the entire front row
		(x -4.4 .. 4.75), and the clear patches are further in, either side of
		the monitor. Nearest-first keeps the plate as close to the player as
		the desk allows.
	]]
	local baseLocal = top.CFrame:ToObjectSpace(base)
	local reach = math.max(size.X, size.Z) / 2 + 0.05
	local limX, limZ = half.X - reach, half.Z - reach
	local p0 = baseLocal.Position
	local candidates = {}
	local STEP = 0.25
	for ix = -math.floor(limX / STEP), math.floor(limX / STEP) do
		for iz = -math.floor(limZ / STEP), math.floor(limZ / STEP) do
			local lx, lz = ix * STEP, iz * STEP
			local dx, dz = lx - p0.X, lz - p0.Z
			table.insert(candidates, { x = lx, z = lz, d = dx * dx + dz * dz })
		end
	end
	table.sort(candidates, function(a, b) return a.d < b.d end)
	for _, c in ipairs(candidates) do
		local cf = top.CFrame * CFrame.new(c.x, half.Y, c.z) * baseLocal.Rotation
		local probe = cf * CFrame.new(0, size.Y / 2 + 0.03, 0)
		if #workspace:GetPartBoundsInBox(probe, size, params) == 0 then
			return cf
		end
	end
	warn("[Stunts] no clear patch on " .. top:GetFullName() .. " for the lunch — using the preferred spot")
	return base
end

function Stunts:_tipAmount(): number
	local frac = num(LUN.TIP_FRACTION, 0.004)
	local floor = num(LUN.TIP_MIN, 250)
	local round = math.max(num(LUN.TIP_ROUND, 50), 1)
	local quota = 0
	if self.quotaProvider then
		local ok, q = pcall(self.quotaProvider :: any)
		if ok then quota = tonumber(q) or 0 end
	end
	local amt = math.floor(quota * frac / round + 0.5) * round
	return math.max(amt, floor)
end

-- Walk a rig to `to` (floor level), carrying `carry` if given. Returns false
-- if the day ended under him. A stuck glide cannot hang: it has a deadline.
function Stunts:_glide(rig: any, to: Vector3, speed: number, token: number, carry: Model?): boolean
	local deadline = os.clock() + flat(to - rig.pos).Magnitude / math.max(speed, 1) * 2 + 3
	while rig.model.Parent and self.dayToken == token do
		local dt = task.wait()
		local delta = flat(to - rig.pos)
		local dist = delta.Magnitude
		if dist < 0.1 or os.clock() > deadline then
			rig.pos = to
			self:_gait(rig, 0)
			self:_place(rig)
			if carry and carry.Parent then carry:PivotTo(rig.root.CFrame * CARRY) end
			return true
		end
		local step = math.min(dist, speed * dt)
		local a = step / dist
		rig.pos = rig.pos:Lerp(to, a)
		rig.look = ease(rig.look, delta, 8, dt)
		self:_gait(rig, step / math.max(dt, 1e-3))
		self:_place(rig)
		if carry and carry.Parent then carry:PivotTo(rig.root.CFrame * CARRY) end
	end
	return false
end

function Stunts:_turn(rig: any, toward: Vector3, seconds: number, token: number)
	local t0 = os.clock()
	while rig.model.Parent and self.dayToken == token and os.clock() - t0 < seconds do
		local dt = task.wait()
		rig.look = ease(rig.look, toward - rig.pos, 7, dt)
		self:_place(rig)
	end
end

function Stunts:_doorsFree(): boolean
	if not self.doorHandler then return false end
	if self.sceneBusy then
		local ok, busy = pcall(self.sceneBusy :: any)
		if ok and busy then return false end
	end
	return true
end

function Stunts:_doors(open: boolean): boolean
	if not self.doorHandler then return false end
	local ok, res = pcall(self.doorHandler :: any, open)
	return ok and res == true
end

-- Dress an SEC_Agent clone as a waiter: shirt sleeves (white gloves come with
-- them, which is correct for a waiter), a black waistcoat over the torso, a
-- bow tie, black trousers if he has no Pants. Best effort against a rig built
-- in Studio: whatever the suit is made of, the waistcoat goes over it.
local function dressWaiter(m: Model)
	stripSec(m)
	for _, d in ipairs(m:GetChildren()) do
		if d:IsA("Shirt") or d:IsA("ShirtGraphic") then d:Destroy() end
	end
	local hasPants = m:FindFirstChildOfClass("Pants") ~= nil
	local bc = m:FindFirstChildOfClass("BodyColors")
	if bc then
		bc.TorsoColor3 = CLR.white
		bc.LeftArmColor3 = CLR.white
		bc.RightArmColor3 = CLR.white
		if not hasPants then
			bc.LeftLegColor3 = CLR.darker
			bc.RightLegColor3 = CLR.darker
		end
	end
	for _, n in ipairs({ "UpperTorso", "LeftUpperArm", "LeftLowerArm", "RightUpperArm", "RightLowerArm", "Torso", "Left Arm", "Right Arm" }) do
		local p = m:FindFirstChild(n)
		if p and p:IsA("BasePart") then p.Color = CLR.white end
	end
	if not hasPants then
		for _, n in ipairs({ "LowerTorso", "LeftUpperLeg", "LeftLowerLeg", "RightUpperLeg", "RightLowerLeg", "Left Leg", "Right Leg" }) do
			local p = m:FindFirstChild(n)
			if p and p:IsA("BasePart") then p.Color = CLR.darker end
		end
	end
	local torso = m:FindFirstChild("UpperTorso") or m:FindFirstChild("Torso")
	if torso and torso:IsA("BasePart") then
		local s = torso.Size
		local vest = newPart(m, "STN_Waistcoat", Vector3.new(s.X * 1.04, s.Y * 0.84, s.Z * 1.1),
			CLR.darker, torso.CFrame * CFrame.new(0, -s.Y * 0.08, 0))
		vest.Material = Enum.Material.Fabric
		weld(torso, vest)
		local bow = newPart(m, "STN_BowTie", Vector3.new(0.38, 0.14, 0.08), CLR.darker,
			torso.CFrame * CFrame.new(0, s.Y * 0.42, -(s.Z * 0.55 + 0.04)))
		weld(torso, bow)
		-- Blender batch 19 (2026-10-17): the waistcoat mesh, scaled to this torso (authored on
		-- the 2 x 1.6 x 1 block torso, where WST_Vest's centre is (0, -0.053, -0.0195))
		if PropMesh then
			local sv = Vector3.new(s.X / 2, s.Y / 1.6, s.Z / 1)
			local ok, wm = pcall(PropMesh.attach, "WST_Waistcoat", torso,
				{ ref = "WST_Vest", scale = sv, at = CFrame.new(Vector3.new(0, -0.053, -0.0195) * sv) })
			if ok and wm then
				vest.Transparency = 1
				bow.Transparency = 1
				meshMaterials(wm, { { "WST_Vest", Enum.Material.Fabric }, { "WST_BowTie", Enum.Material.Fabric },
					{ "WST_Back", Enum.Material.SmoothPlastic, 0.05 }, { "WST_Buttons", Enum.Material.Metal, 0.3 } })
			end
		end
	end
end

function Stunts:_lunch(plr: Player): (boolean, string?)
	local root = rootOf(plr)
	if not root then return false, "YOU ARE NOT ON THE FLOOR" end
	if self.lunches[plr.Name] then return false, "LUNCH IS ALREADY COMING" end
	local station, top, seatPos = self:_deskFor(plr, root)
	if not station or not top or not seatPos then return false, "NO DESK TO SERVE" end
	if not self.templates or not (self.templates:FindFirstChild("NPC_Waiter") or self.templates:FindFirstChild("SEC_Agent")) then
		return false, "THE KITCHEN IS CLOSED"
	end

	local token = self.dayToken
	local scene = { owner = plr.Name, state = "arriving", station = station.Name }
	self.lunches[plr.Name] = scene

	-- the standing spot: behind the chair, a little to one side, facing it
	local toward = flat(seatPos - top.Position)
	if toward.Magnitude < 0.1 then toward = Vector3.new(0, 0, 1) end
	toward = toward.Unit
	local side = toward:Cross(Vector3.yAxis)
	local standXZ = flat(seatPos) + toward * L_BEHIND + side * L_SIDE
	local floorY = self:_floorY()
	local stand = Vector3.new(standXZ.X, floorY, standXZ.Z)
	-- a waypoint in the aisle, so he comes round the chair rather than
	-- through the desk
	local aisle = stand + toward * 3
	scene.stand = stand
	scene.aisle = aisle
	do
		-- the lunch's own footprint, from a throwaway build of it
		local probe = buildLunch()
		local size = probe:GetExtentsSize()
		probe:Destroy()
		scene.plateAt = self:_clearPlateSpot(top, seatPos, size)
	end

	task.spawn(function()
		local usedDoors = false
		if self:_doorsFree() then
			usedDoors = self:_doors(true)
			if usedDoors then self.doorsHeld = true end
			task.wait(1.1)   -- ArrestStaging's DOOR_TIME: step out as they finish
		end
		if self.dayToken ~= token then return end

		local from = Vector3.new(self.liftOut.X, floorY, self.liftOut.Z)
		local waiter = self.templates:FindFirstChild("NPC_Waiter") ~= nil
		local rig = self:_rig(if waiter then "NPC_Waiter" else "SEC_Agent", "STN_Waiter_" .. plr.Name, from, FLOOR_CENTRE)
		if not rig then
			if usedDoors then self:_doors(false) self.doorsHeld = false end
			self.lunches[plr.Name] = nil
			return
		end
		if not waiter then dressWaiter(rig.model) end
		rig.model:SetAttribute("BSOwner", plr.Name)
		scene.rig = rig

		local lunch = buildLunch()
		lunch.Name = "STN_Lunch_" .. plr.Name
		lunch:SetAttribute("BSOwner", plr.Name)
		lunch:PivotTo(rig.root.CFrame * CARRY)
		lunch.Parent = self:_folder()
		scene.lunch = lunch

		if usedDoors then
			task.delay(1.6, function()
				if self.dayToken == token and self.doorsHeld then
					self:_doors(false)
					self.doorsHeld = false
				end
			end)
		end

		-- across the floor to the desk
		for _, wp in ipairs({ Vector3.new(FLOOR_CENTRE.X, floorY, FLOOR_CENTRE.Z), aisle, stand }) do
			if not self:_glide(rig, wp, L_SPEED, token, lunch) then return end
		end

		-- set it down
		self:_turn(rig, scene.plateAt.Position, 0.5, token)
		if self.dayToken ~= token or not lunch.Parent then return end
		local fromCF = lunch:GetPivot()
		for i = 1, 10 do
			if self.dayToken ~= token or not lunch.Parent then return end
			lunch:PivotTo(fromCF:Lerp(scene.plateAt, i / 10))
			task.wait(0.04)
		end
		scene.state = "waiting"

		-- and wait, facing the chair, holding out an empty dish
		self:_turn(rig, flat(seatPos), 0.6, token)
		if self.dayToken ~= token then return end
		local dish = buildDish()
		dish.Name = "STN_TipDish_" .. plr.Name
		dish:PivotTo(rig.root.CFrame * CARRY)
		dish.Parent = rig.model
		scene.dish = dish

		local amount = self:_tipAmount()
		if amount > 0 then
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "STN_TipPrompt"
			prompt.ActionText = "TIP THE WAITER"
			prompt.ObjectText = Format.money(amount) .. " FROM THE BANK"
			prompt.HoldDuration = 0.6
			prompt.MaxActivationDistance = 10
			prompt.RequiresLineOfSight = false
			prompt.Parent = dish.PrimaryPart
			scene.prompt = prompt
			prompt.Triggered:Connect(function(who: Player)
				self:_tip(who, plr.Name, token)
			end)
		end
	end)
	return true
end

--[[
	Somebody paid. Validated on the server like everything else: still the
	same day, still trading, he is still waiting, and the Bank covers it.
	Recomputed at press time, not read off the prompt, so the amount charged
	is the amount the rule says — the prompt text is only a label.
]]
function Stunts:_tip(who: Player, owner: string, token: number): (boolean, string?)
	local scene = self.lunches[owner]
	if not scene or scene.state ~= "waiting" then return false, "HE IS NOT WAITING" end
	if self.dayToken ~= token or not self.trading then return false, "THE MARKET IS CLOSED" end
	local amount = self:_tipAmount()
	if not self.bankHandler then return false, "NO BANK" end
	local ok, res = pcall(self.bankHandler :: any, amount, "Lunch gratuity", who.Name)
	if not ok or res ~= true then
		if scene.prompt then scene.prompt.ObjectText = "THE BANK CANNOT COVER IT" end
		return false, "THE BANK CANNOT COVER IT"
	end
	scene.state = "tipped"
	scene.tippedBy = who.Name
	if scene.prompt then
		scene.prompt:Destroy()
		scene.prompt = nil
	end

	-- the whole floor finds out who paid, and for whose lunch
	local payer = Names.upperForUser(who.Name)
	local text
	if who.Name == owner then
		text = ("%s TIPPED THE WAITER %s."):format(payer, Format.money(amount))
	else
		text = ("%s TIPPED %s'S WAITER %s."):format(payer, Names.upperForUser(owner), Format.money(amount))
	end
	self.event:FireAllClients({
		kind = "banner", kicker = "LUNCH", by = "", text = text,
		who = who.Name, display = payer, hold = 5,
	})

	local rig = scene.rig
	task.spawn(function()
		if not rig then return end
		-- a nod, then he takes the dish and goes
		local base = rig.root.CFrame
		for i = 1, 6 do
			if self.dayToken ~= token then return end
			local a = math.sin(i / 6 * math.pi) * math.rad(14)
			rig.root.CFrame = base * CFrame.Angles(-a, 0, 0)
			task.wait(0.05)
		end
		self:_place(rig)
		if scene.dish then scene.dish:Destroy() scene.dish = nil end
		scene.state = "leaving"
		local floorY = self:_floorY()
		for _, wp in ipairs({ scene.aisle,
			Vector3.new(FLOOR_CENTRE.X, floorY, FLOOR_CENTRE.Z),
			Vector3.new(self.liftOut.X, floorY, self.liftOut.Z) }) do
			if not self:_glide(rig, wp, L_SPEED, token, nil) then return end
		end
		local opened = false
		if self:_doorsFree() then
			opened = self:_doors(true)
			if opened then self.doorsHeld = true end
			task.wait(0.9)
		end
		if self.dayToken ~= token then return end
		self:_glide(rig, Vector3.new(self.liftIn.X, floorY, self.liftIn.Z), L_SPEED, token, nil)
		if rig.model.Parent then rig.model:Destroy() end
		scene.rig = nil
		scene.state = "gone"
		if opened then
			task.wait(0.3)
			if self.dayToken == token and self.doorsHeld then
				self:_doors(false)
				self.doorsHeld = false
			end
		end
		-- the lobster stays on the desk until the bell
	end)
	return true
end

-- ═════════════════════════════════════════════════════════════════════
-- PA_ANNOUNCEMENT
-- ═════════════════════════════════════════════════════════════════════
function Stunts:_announce(plr: Player, line: any): (boolean, string?)
	local lines = paLines()
	local i = tonumber(line)
	if not i or i ~= math.floor(i) or i < 1 or i > #lines then
		return false, "PICK A LINE"
	end
	local display = Names.upperForUser(plr.Name)
	self.event:FireAllClients({
		kind = "banner",
		kicker = "THE OFFICE PA",
		by = "ON BEHALF OF " .. display,
		text = lines[i],
		line = i,
		who = plr.Name,          -- identity
		display = display,       -- the label, travelling in the record
		hold = num(PA.HOLD, 7),
	})
	return true
end

-- ═════════════════════════════════════════════════════════════════════
-- THE LARP STUNTS
--[[
	The owner, 2026-09-30: "We do need more LARP events — on the more serious
	side — look into what people do online." What people fake online, in
	2026: supercars rented by the hour, private-jet photo sets, empty luxury
	bags, prop money for "course" shoots, edited P&L screenshots, bought
	followers. Each one here is played completely straight. The firm is
	broke, and every one of them lets the whole floor see that.

	  SCREENSHOT  a phone screenshot of your day on everybody's screen: an
	              improved number, huge, and the real one from the ledger in
	              the small print (StuntEvent kind = "screenshot"; drawn by
	              Stunts.client)
	  JET_SET     a private-jet cabin built from parts beside your desk —
	              cream walls, oval windows, two seats, a flute — a
	              photographer intern with a flashing camera, and a like
	              counter that climbs to LIKES_PEAK and then loses DROP of
	              them. The back of the wall is plywood and says SET 4B.
	  RENTAL      CAR_RentedSaloon (at SCALE, to fit the lift doors) glides
	              out of the lift to a clear stretch of floor on the lift's
	              axis, with a man from the rental company. SECONDS later it
	              is collected: back into the lift, him with it.
	  BOXES       COUNT shopping bags from a shop with no name, around you.
	              LOOK INSIDE on each; whoever looks gets one line, to them.
	  COURSE      a ring light, a low table with the CSK_CashStack on it and a
	              tent card (PROP — NOT LEGAL TENDER), and two rows of interns
	              sitting on stools facing it, for SECONDS.
	  FOLLOWERS   COUNT identical interns (the one template, no variants) in
	              two rows behind you for the rest of the day, applauding for
	              CLAP_SECONDS every time the Bank goes up.
	  PARTY       the lights go warm and down on every client, DSC_DiscoBall
	              comes down from the ceiling and turns, DJ_Booth with a DJ,
	              hype men with BUY BUY BUY signs bobbing, the sparkler crew
	              (NPC_BottleGirl rigs; THE RESKIN 2026-10-11: the bottle
	              is cider) with BTL_Sparkler and a sparkler emitter behind your
	              chair. PG-13. SECONDS, then everyone goes back down in the
	              lift. One party on the floor at a time.

	Everything is in Workspace.BrokeStreet_Stunts, so the bell takes it. Every
	prop is anchored and inert; every rig goes through _rig (rigid, inert, in
	the actor collision group). Where something needs floor, _clearSpot
	measures it (GetPartBoundsInBox against the real room), the way SetPieces
	measures the floor for the chimp.
]]
-- ═════════════════════════════════════════════════════════════════════
-- The open floor (SetPieces' ROAM box) and the lift's approach, kept free.
local FLOOR_MIN = Vector3.new(-30, 0, -26)
local FLOOR_MAX = Vector3.new(26, 0, 38)

local function flexNum(group: string, key: string, default: number): number
	local g = FLEX[group]
	return num(g and g[key], default)
end

function Stunts:_log(id: string, who: string, extra: any?)
	local e = { at = os.clock(), id = id, who = who }
	if typeof(extra) == "table" then
		for k, v in pairs(extra) do e[k] = v end
	end
	table.insert(self.flexLog, e)
	if #self.flexLog > 60 then table.remove(self.flexLog, 1) end
end

-- The floor notification, like every Fortune event (Alerts' banner).
function Stunts:_floorBanner(id: string, label: string, text: string, blurb: string, who: string)
	self.banner:FireAllClients({
		phase = "land", id = "STUNT_" .. id, label = label, text = text, blurb = blurb,
		tint = "warn", source = "THE FLOOR", tier = 0, hold = 5, who = who,
	})
	self:_log("banner:" .. id, who, { text = text, blurb = blurb })
end

-- One line to one player (Alerts' toast strip).
function Stunts:_toast(plr: Player, text: string)
	self.banner:FireClient(plr, { phase = "toast", id = "STUNT_TOAST", text = text, hold = 3.6 })
	self:_log("toast", plr.Name, { text = text })
end

-- What a placement query must not count as an obstacle.
function Stunts:_spotIgnore(): { Instance }
	local out = self:_rayIgnore()
	for _, n in ipairs({ "BrokeStreet_Pranks" }) do
		local f = workspace:FindFirstChild(n)
		if f then table.insert(out, f) end
	end
	return out
end

-- Is a `size` box standing on the floor at `cf` clear of the room?
function Stunts:_boxFree(cf: CFrame, size: Vector3, params: OverlapParams): boolean
	-- lifted 0.35 off the floor so the floor and a rug are not walls
	local h = math.max(size.Y - 0.35, 0.2)
	local box = cf * CFrame.new(0, 0.35 + h / 2, 0)
	for _, hit in ipairs(workspace:GetPartBoundsInBox(box, Vector3.new(size.X, h, size.Z), params)) do
		if not hit:IsA("Terrain") and not (hit.Transparency >= 1 and not hit.CanCollide) then
			return false
		end
	end
	return true
end

--[[
	A clear patch of floor for a `size` footprint (X wide, Z deep, Y tall),
	nearest `near` first, on the open floor and off the lift's approach.
	Rings of candidates 1.5 studs apart out to `reach`, at each of `yaws`
	(radians; the footprint turns with it). Returns the CFrame of its
	floor-level centre, facing -Z of that frame, or nil.
]]
function Stunts:_clearSpot(size: Vector3, near: Vector3, reach: number?, yaws: { number }?): CFrame?
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = self:_spotIgnore()
	local y = self:_floorY()
	local maxR = reach or 24
	local liftX = self.liftOut.X
	for r = 0, maxR, 1.5 do
		local n = if r == 0 then 1 else math.max(8, math.floor(2 * math.pi * r / 1.5))
		for i = 0, n - 1 do
			local a = i * 2 * math.pi / n
			local c = Vector3.new(near.X + math.cos(a) * r, y, near.Z + math.sin(a) * r)
			for _, yaw in ipairs(yaws or { 0, math.pi / 2 }) do
				local cf = CFrame.new(c) * CFrame.Angles(0, yaw, 0)
				-- the footprint's world extents, to keep it on the floor
				local ex = math.abs(math.cos(yaw)) * size.X + math.abs(math.sin(yaw)) * size.Z
				local ez = math.abs(math.sin(yaw)) * size.X + math.abs(math.cos(yaw)) * size.Z
				local inside = c.X - ex / 2 >= FLOOR_MIN.X and c.X + ex / 2 <= FLOOR_MAX.X
					and c.Z - ez / 2 >= FLOOR_MIN.Z and c.Z + ez / 2 <= FLOOR_MAX.Z
				-- nothing parks in front of the lift doors
				local inLiftLane = math.abs(c.X - liftX) < ex / 2 + 3 and c.Z + ez / 2 > 34
				if inside and not inLiftLane and self:_boxFree(cf, size, params) then
					return cf
				end
			end
		end
	end
	return nil
end

-- A PropLibrary clone, inert and anchored, optionally scaled.
function Stunts:_libProp(name: string, scale: number?): Model?
	local lib = ServerStorage:FindFirstChild("PropLibrary")
	local t = lib and lib:FindFirstChild(name)
	if not t then
		warn("[Stunts] PropLibrary." .. name .. " missing")
		return nil
	end
	local c = t:Clone()
	local m: Model
	if c:IsA("Model") then
		m = c
	else
		m = Instance.new("Model")
		c.Parent = m
	end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		elseif d:IsA("BaseScript") or d:IsA("ProximityPrompt") or d:IsA("ClickDetector") then
			d:Destroy()
		end
	end
	if scale and math.abs(scale - 1) > 1e-3 then
		pcall(function() m:ScaleTo(scale) end)
	end
	-- THE RESKIN: any library prop with a SafeProps part name (BTL_Glass...)
	if SafeProps then pcall(SafeProps.apply, m) end
	return m
end

--[[
	Stand a model on `cf`: its bounding box's bottom centre on cf's position,
	its pivot frame turned to cf's rotation. The box GetBoundingBox reports is
	in the pivot's frame, so "bottom" is the pivot's -Y — every PropLibrary
	prop is authored upright.
]]
local function standOn(m: Model, cf: CFrame)
	local pv = m:GetPivot()
	local bcf, bsize = m:GetBoundingBox()
	local bottom = pv:ToObjectSpace(bcf) * Vector3.new(0, -bsize.Y / 2, 0)   -- in pivot space
	local rot = cf.Rotation
	m:PivotTo(CFrame.new(cf.Position - rot:VectorToWorldSpace(bottom)) * rot)
end

-- A plain inert anchored part in a model (the flex builders' brick).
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

-- Fixed-size words on a part face (never TextScaled; HANDOFF §2).
local function faceText(p: BasePart, face: Enum.NormalId, str: string, size: number, colour: Color3, bg: Color3?)
	local g = Instance.new("SurfaceGui")
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 50
	g.LightInfluence = 0
	g.Parent = p
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = if bg then 0 else 1
	if bg then t.BackgroundColor3 = bg end
	t.BorderSizePixel = 0
	t.TextWrapped = true
	t.TextScaled = false
	t.TextSize = size
	t.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
	t.TextColor3 = colour
	t.Size = UDim2.fromScale(1, 1)
	t.Text = str
	t.Parent = g
	return t
end

-- A floating card (navy, gold edge, white words) over a part.
local function card(adornee: BasePart, name: string, str: string, height: number, w: number?): TextLabel
	local bb = Instance.new("BillboardGui")
	bb.Name = name
	bb.Adornee = adornee
	bb.Size = UDim2.fromOffset(w or 240, 52)
	bb.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	bb.MaxDistance = 90
	bb.LightInfluence = 0
	bb.Parent = adornee
	local f = Instance.new("Frame")
	f.BackgroundColor3 = Color3.fromRGB(16, 28, 50)
	f.BackgroundTransparency = 0.05
	f.BorderSizePixel = 0
	f.Size = UDim2.fromScale(1, 1)
	f.Parent = bb
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 8)
	c.Parent = f
	local s = Instance.new("UIStroke")
	s.Color = Color3.fromRGB(168, 122, 4)
	s.Thickness = 1.5
	s.Parent = f
	local t = Instance.new("TextLabel")
	t.Name = "Text"
	t.BackgroundTransparency = 1
	t.TextWrapped = false
	t.TextScaled = false
	t.TextSize = 22
	t.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
	t.TextColor3 = Color3.new(1, 1, 1)
	t.Size = UDim2.fromScale(1, 1)
	t.Text = str
	t.Parent = f
	return t
end

-- Where the player is, and which way their desk is (or their facing).
function Stunts:_anchorFor(plr: Player): (Vector3?, Vector3?)
	local root = rootOf(plr)
	if not root then return nil, nil end
	local _, top, seatPos = self:_deskFor(plr, root)
	if top and seatPos then
		local away = flat(seatPos - top.Position)
		if away.Magnitude > 0.1 then return flat(seatPos), away.Unit end
	end
	local look = flat(root.CFrame.LookVector)
	return flat(root.Position), if look.Magnitude > 0.1 then -look.Unit else Vector3.new(0, 0, 1)
end

-- Arm poses for rigid rigs: R15 catalog rigs joint their arms with
-- AnimationConstraints (posed through Attachment0), R6 ones with Motor6Ds.
local function armJoints(m: Model): { any }
	local out = {}
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("AnimationConstraint") and (d.Name == "RightShoulder" or d.Name == "LeftShoulder") and d.Attachment0 then
			table.insert(out, { kind = "att", obj = d.Attachment0, base = d.Attachment0.CFrame, right = d.Name == "RightShoulder" })
		elseif d:IsA("Motor6D") and (d.Name == "RightShoulder" or d.Name == "LeftShoulder"
			or d.Name == "Right Shoulder" or d.Name == "Left Shoulder") then
			table.insert(out, { kind = "motor", obj = d, base = d.C0, right = string.find(d.Name, "Right") ~= nil })
		end
	end
	return out
end

-- Arms forward by `pitch` radians, hands `inward` radians toward each other.
local function poseArms(joints: { any }, pitch: number, inward: number)
	for _, j in ipairs(joints) do
		local turn = CFrame.Angles(pitch, 0, if j.right then inward else -inward)
		if j.kind == "att" then
			PoseTag.mark(j.obj, j.base)
			j.obj.CFrame = j.base * turn
		else
			j.obj.C0 = j.base * turn
		end
	end
end

-- Hips folded: a rig sitting (the same pose SetPieces gives the bull sitter).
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

-- Stop a rigid rig's walk/idle so a pose holds.
local function still(rig: any)
	if rig.walk then rig.walk:Stop(0) end
	if rig.idle then rig.idle:Stop(0) end
	rig.walking = false
end

-- Weld `p` (already placed) to `host` with an explicit C0, so it rides along
-- however the host moves (a WeldConstraint would record its offset late).
local function weldAt(host: BasePart, p: BasePart)
	p.Anchored = false
	p.Massless = true
	local w = Instance.new("Weld")
	w.Part0 = host
	w.Part1 = p
	w.C0 = host.CFrame:ToObjectSpace(p.CFrame)
	w.Parent = p
end

-- ── THE LIGHT SHOW (lasers, for the elite stunts) ─────────────────────
--[[
	The owner, 2026-09-30, on the party: "I liked how you change the colors,
	you made stuff shake, you had like cool like laser effects… maybe add some
	more, but make that happen for some other ones, like some high, like elite
	ones." So the party, the jet set and the rental each get a light show:

	  * LASERS: Beams from one invisible, anchored emitter part. Each beam's far
	    end is an Attachment on the same part, moved every Heartbeat along a
	    sweeping path (yaw and pitch on sines, a different phase per beam), so
	    the fan crosses and uncrosses over the floor. LightEmission 1, thin,
	    saturated colours. No physics, nothing collidable, nothing queryable.
	  * SPOTS: SpotLights in invisible parts aimed at the stunt, slowly cycling
	    through the same colours.
	  * the client-side colour wash (StuntEvent kind = "party", `tint`).

	Every show lives inside its stunt's model, so the bell (which empties the
	stunt folder) and the stunt's own ending take it down with everything else.
]]
local SHOW_COLOURS = {
	party = { Color3.fromRGB(60, 255, 120), Color3.fromRGB(255, 50, 80), Color3.fromRGB(70, 140, 255), Color3.fromRGB(255, 60, 220) },
	gold = { Color3.fromRGB(255, 210, 90), Color3.fromRGB(255, 255, 240), Color3.fromRGB(255, 170, 40) },
	neon = { Color3.fromRGB(170, 80, 255), Color3.fromRGB(60, 200, 255), Color3.fromRGB(255, 60, 200) },
	-- (2026-10-04) the entourage: a motorcade's cool white and ice blue
	escort = { Color3.fromRGB(235, 242, 255), Color3.fromRGB(120, 180, 255), Color3.fromRGB(190, 215, 255) },
	-- (2026-10-04) the followers: notification red, link blue, screen white
	feed = { Color3.fromRGB(255, 70, 100), Color3.fromRGB(90, 160, 255), Color3.fromRGB(255, 255, 255) },
}

--[[
	Build a show on `parent` (a Model): `beams` lasers from `origin` (a CFrame
	whose -Z is "forward" — they fan round it), sweeping `sweep` radians either
	side, reaching `range` studs; `spots` coloured SpotLights `spotHeight` above
	the origin aimed down at `target`. Returns the show record (stepped by
	_stepShows until its part is gone).
]]
function Stunts:_lightShow(parent: Instance, palette: string, origin: CFrame, opts: any?): any
	local o = opts or {}
	local colours = SHOW_COLOURS[palette] or SHOW_COLOURS.party
	local host = brick(parent, "SHOW_Emitter", Vector3.new(0.3, 0.3, 0.3), Color3.new(0, 0, 0), origin)
	host.Transparency = 1
	--[[
		(2026-10-04) three more opts, for the stunts that are not a set piece
		standing still:
		  follow   a BasePart the whole show rides with (the entourage's show
		           follows YOU); the emitter and spots keep their offset from it
		  seconds  the show takes itself down after this long (its parts are
		           destroyed; the stunt's own model is left alone)
		  enabled  false builds it dark; _showEnabled turns it on and off
	]]
	local show = {
		host = host, origin = origin, beams = {} :: { any }, spots = {} :: { any },
		range = o.range or 28, sweep = o.sweep or math.rad(55), tilt = o.tilt or math.rad(-28),
		speed = o.speed or 1.0, colours = colours, t0 = os.clock(), around = o.around == true,
		palette = palette, follow = o.follow, parts = { host } :: { BasePart },
		endsAt = if tonumber(o.seconds) then os.clock() + o.seconds else nil,
		enabled = o.enabled ~= false,
	}
	if o.follow then show.hostRel = (o.follow :: BasePart).CFrame:ToObjectSpace(origin) end
	local n = o.beams or 8
	for i = 1, n do
		local a0 = Instance.new("Attachment")
		a0.Name = "L0_" .. i
		a0.Parent = host
		local a1 = Instance.new("Attachment")
		a1.Name = "L1_" .. i
		a1.Parent = host
		local b = Instance.new("Beam")
		b.Name = "Laser" .. i
		b.Attachment0 = a0
		b.Attachment1 = a1
		b.Color = ColorSequence.new(colours[(i - 1) % #colours + 1])
		b.LightEmission = 1
		b.LightInfluence = 0
		b.Brightness = 6
		b.Width0 = 0.12
		b.Width1 = 0.22
		b.FaceCamera = true
		b.Segments = 1
		b.Transparency = NumberSequence.new(0.05, 0.35)
		b.Enabled = show.enabled
		b.Parent = host
		table.insert(show.beams, { a1 = a1, beam = b, phase = (i - 1) / n * math.pi * 2, base = (i - 1) / math.max(n - 1, 1) })
	end
	for k = 1, (o.spots or 0) do
		local target = o.target or origin.Position
		local a = (k - 1) / (o.spots or 1) * math.pi * 2
		local pos = target + Vector3.new(math.cos(a) * 6, o.spotHeight or 10, math.sin(a) * 6)
		local p = brick(parent, "SHOW_Spot", Vector3.new(0.3, 0.3, 0.3), Color3.new(0, 0, 0), CFrame.lookAt(pos, target))
		p.Transparency = 1
		local sl = Instance.new("SpotLight")
		sl.Face = Enum.NormalId.Front
		sl.Range = 24
		sl.Angle = 45
		sl.Brightness = 4
		sl.Color = colours[(k - 1) % #colours + 1]
		sl.Shadows = false
		sl.Enabled = show.enabled
		sl.Parent = p
		table.insert(show.parts, p)
		table.insert(show.spots, { light = sl, k = k, part = p,
			rel = if o.follow then (o.follow :: BasePart).CFrame:ToObjectSpace(p.CFrame) else nil })
	end
	self.shows = self.shows or {}
	table.insert(self.shows, show)
	return show
end

-- Lights on / off without taking the show down (the followers' lasers fire
-- with the applause and go dark between rounds).
function Stunts:_showEnabled(show: any, on: boolean)
	if not show or show.enabled == on then return end
	show.enabled = on
	for _, b in ipairs(show.beams) do
		if b.beam then b.beam.Enabled = on end
	end
	for _, sp in ipairs(show.spots) do sp.light.Enabled = on end
end

-- Take a show down now: its own parts only, never the stunt it lit.
function Stunts:_endShow(show: any)
	if not show then return end
	show.ended = true
	for _, p in ipairs(show.parts or { show.host }) do
		if p.Parent then p:Destroy() end
	end
end

-- Every Heartbeat: sweep every live show's lasers, cycle its spots.
function Stunts:_stepShows()
	local shows = self.shows
	if not shows or #shows == 0 then return end
	local now = os.clock()
	for i = #shows, 1, -1 do
		local s = shows[i]
		if s.endsAt and now >= s.endsAt and s.host.Parent then
			self:_endShow(s)
		end
		if not s.host.Parent then
			table.remove(shows, i)
		else
			-- a show that rides with someone keeps its offset from them
			local f = s.follow
			if f and f.Parent and s.hostRel then
				s.host.CFrame = f.CFrame * s.hostRel
				for _, sp in ipairs(s.spots) do
					if sp.rel and sp.part and sp.part.Parent then sp.part.CFrame = f.CFrame * sp.rel end
				end
			end
			local t = (now - s.t0) * s.speed
			for _, b in ipairs(s.beams) do
				local yaw
				if s.around then
					-- all the way round (the party): the fan turns as a whole
					yaw = b.phase + t * 0.6 + math.sin(t * 1.7 + b.phase) * 0.35
				else
					-- a fan in front, crossing and uncrossing
					yaw = (b.base * 2 - 1) * s.sweep + math.sin(t * 1.3 + b.phase) * s.sweep * 0.6
				end
				local pitch = s.tilt + math.sin(t * 2.1 + b.phase * 1.3) * math.rad(14)
				local dir = CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0)
				b.a1.Position = dir:VectorToWorldSpace(Vector3.new(0, 0, -s.range))
			end
			for _, sp in ipairs(s.spots) do
				local c = s.colours[(math.floor(t * 0.8) + sp.k - 1) % #s.colours + 1]
				sp.light.Color = c
			end
		end
	end
end

-- ── THE SCREENSHOT ────────────────────────────────────────────────────
function Stunts:_screenshot(plr: Player): (boolean, string?)
	local S = FLEX.SCREENSHOT or {}
	local real = 0
	if self.dayResultsProvider then
		local ok, res = pcall(self.dayResultsProvider :: any)
		if ok and typeof(res) == "table" then real = math.floor(tonumber(res[plr.Name]) or 0) end
	end
	local base = math.max(math.abs(real), num(S.FLOOR, 4000))
	local mult = self.rng:NextInteger(math.floor(num(S.MULT_MIN, 40)), math.floor(num(S.MULT_MAX, 140)))
	-- improved, and rounded the way an improved number is
	local fake = math.floor(base * mult / 1000 + 0.5) * 1000
	local pct = self.rng:NextInteger(800, 4800)
	local display = Names.upperForUser(plr.Name)
	self.event:FireAllClients({
		kind = "screenshot", who = plr.Name, display = display,
		fake = fake, real = real, pct = pct, hold = num(S.HOLD, 7),
	})
	self:_log("SCREENSHOT", plr.Name, { fake = fake, real = real })
	return true
end

-- ── THE JET SET ───────────────────────────────────────────────────────
local CREAM = Color3.fromRGB(238, 228, 206)
local TAN = Color3.fromRGB(176, 132, 90)
local PLY = Color3.fromRGB(196, 160, 112)
local SKY = Color3.fromRGB(150, 196, 236)

local function buildJetCabin(): Model
	local m = Instance.new("Model")
	m.Name = "STN_JetSet"
	local o = CFrame.new()
	-- the floor of the set: carpet on a raised plywood base
	brick(m, "JET_Base", Vector3.new(8, 0.3, 6), PLY, o * CFrame.new(0, 0.15, 0)).Material = Enum.Material.Wood
	brick(m, "JET_Carpet", Vector3.new(7.6, 0.06, 5.6), Color3.fromRGB(120, 108, 96), o * CFrame.new(0, 0.33, 0)).Material = Enum.Material.Fabric
	-- the cabin wall at the back (+Z), with its curve into the ceiling
	brick(m, "JET_Wall", Vector3.new(8, 4.6, 0.3), CREAM, o * CFrame.new(0, 2.6, 2.85))
	brick(m, "JET_Curve", Vector3.new(8, 0.3, 1.6), CREAM, o * CFrame.new(0, 5.15, 2.3) * CFrame.Angles(math.rad(-35), 0, 0))
	-- the back of the wall is what it is
	local back = brick(m, "JET_Plywood", Vector3.new(8, 4.6, 0.05), PLY, o * CFrame.new(0, 2.6, 3.03))
	back.Material = Enum.Material.Wood
	faceText(back, Enum.NormalId.Back, "SET 4B · RETURN TO HIRE BY 6PM", 60, Color3.fromRGB(40, 30, 20))
	-- three oval windows: a sky disc in a cream rim
	for i, x in ipairs({ -2.6, 0, 2.6 }) do
		local rim = brick(m, "JET_WindowRim" .. i, Vector3.new(0.12, 1.25, 1.25), Color3.fromRGB(210, 200, 182),
			o * CFrame.new(x, 2.9, 2.68) * CFrame.Angles(0, math.rad(90), 0), Enum.PartType.Cylinder)
		rim.Size = Vector3.new(0.12, 1.25, 1.25)
		local glass = brick(m, "JET_Window" .. i, Vector3.new(0.13, 1.0, 1.0), SKY,
			o * CFrame.new(x, 2.9, 2.67) * CFrame.Angles(0, math.rad(90), 0), Enum.PartType.Cylinder)
		glass.Material = Enum.Material.Neon
	end
	-- two cream leather seats facing each other across a table
	for side, x in ipairs({ -2.2, 2.2 }) do
		local face = if side == 1 then 1 else -1
		brick(m, "JET_SeatBase" .. side, Vector3.new(1.6, 0.6, 1.6), TAN, o * CFrame.new(x, 0.9, 0.8)).Material = Enum.Material.Leather
		brick(m, "JET_SeatBack" .. side, Vector3.new(0.4, 1.8, 1.6), TAN, o * CFrame.new(x - face * 0.8, 1.9, 0.8)).Material = Enum.Material.Leather
		for _, z in ipairs({ 0.05, 1.55 }) do
			brick(m, "JET_Arm" .. side, Vector3.new(1.4, 0.3, 0.2), TAN, o * CFrame.new(x, 1.35, z)).Material = Enum.Material.Leather
		end
	end
	local tbl = brick(m, "JET_Table", Vector3.new(1.4, 0.12, 1.0), Color3.fromRGB(92, 60, 36), o * CFrame.new(0, 1.55, 0.8))
	tbl.Material = Enum.Material.Wood
	brick(m, "JET_TableLeg", Vector3.new(0.2, 1.2, 0.2), Color3.fromRGB(180, 180, 186), o * CFrame.new(0, 0.95, 0.8))
	local stem = brick(m, "JET_FluteStem", Vector3.new(0.05, 0.35, 0.05), Color3.fromRGB(230, 236, 240), o * CFrame.new(0.3, 1.78, 0.7))
	stem.Material = Enum.Material.Glass
	local bowl = brick(m, "JET_Flute", Vector3.new(0.14, 0.4, 0.14), Color3.fromRGB(245, 214, 120), o * CFrame.new(0.3, 2.13, 0.7))
	bowl.Material = Enum.Material.Glass
	bowl.Transparency = 0.25
	-- a softbox on a stand, in shot, because nobody cropped it
	brick(m, "JET_LightPole", Vector3.new(0.12, 4.2, 0.12), Color3.fromRGB(30, 30, 34), o * CFrame.new(3.6, 2.4, -2.4))
	local box = brick(m, "JET_Softbox", Vector3.new(1.4, 1.4, 0.3), Color3.fromRGB(250, 250, 250), o * CFrame.new(3.6, 4.6, -2.4) * CFrame.Angles(0, math.rad(-30), 0))
	box.Material = Enum.Material.Neon
	-- the Blender cabin over the Parts set; the plywood back keeps its
	-- stencilled SurfaceGui and stays a visible Part
	local mesh = PropMesh and PropMesh.clone("JET_MeshCabin", "JET_M_Base", Vector3.new(0, 0.15, 0))
	if mesh then
		mesh:PivotTo(o)
		meshMaterials(mesh, { { "JET_M_Seats", Enum.Material.Leather }, { "JET_M_Carpet", Enum.Material.Fabric },
			{ "JET_M_Veneer", Enum.Material.Wood }, { "JET_M_TableLeg", Enum.Material.Metal, 0.3 },
			{ "JET_M_Table", Enum.Material.Wood }, { "JET_M_Base", Enum.Material.Wood }, { "JET_M_Edge", Enum.Material.Wood } })
		for _, d in ipairs(m:GetChildren()) do
			if d:IsA("BasePart") and d.Name ~= "JET_Plywood" then meshHost(d) end
		end
		mesh.Parent = m
	end
	m.WorldPivot = o
	return m
end

--[[
	THE POST: a phone the size of a door, standing beside the set, showing the
	post the set exists for. The owner, 2026-09-30: the floating like counter
	"looks ugly, and as you zoom in and out it changes size". A BillboardGui
	sized in pixels stays the same size on SCREEN, so in the world it grows as
	you walk away. This is a SurfaceGui on a real part (PixelsPerStud), so it is
	a thing in the room and scales like one. Navy screen, gold label, white
	values (grey the label, never the value). Returns the model and the labels.
]]
local POST_W, POST_H = 3.6, 6.4
local function buildPost(display: string): (Model, TextLabel, TextLabel, TextLabel)
	local m = Instance.new("Model")
	m.Name = "JET_Post"
	local o = CFrame.new()
	brick(m, "JET_PostFoot", Vector3.new(2.2, 0.25, 1.4), Color3.fromRGB(24, 24, 28), o * CFrame.new(0, 0.125, 0))
	brick(m, "JET_PostLeg", Vector3.new(0.3, 0.9, 0.3), Color3.fromRGB(24, 24, 28), o * CFrame.new(0, 0.7, 0))
	local bodyCF = o * CFrame.new(0, 1.1 + POST_H / 2, 0)
	local body = brick(m, "JET_PostBody", Vector3.new(POST_W, POST_H, 0.32), Color3.fromRGB(14, 14, 18), bodyCF)
	body.Material = Enum.Material.SmoothPlastic
	local screen = brick(m, "JET_PostScreen", Vector3.new(POST_W - 0.3, POST_H - 0.5, 0.04), Color3.fromRGB(10, 18, 34),
		bodyCF * CFrame.new(0, 0, -0.17))
	local g = Instance.new("SurfaceGui")
	g.Name = "Post"
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 80
	g.LightInfluence = 0
	g.Parent = screen
	local W = (POST_W - 0.3) * 80
	local function line(name: string, y: number, h: number, size: number, face: Font, colour: Color3, str: string): TextLabel
		local t = Instance.new("TextLabel")
		t.Name = name
		t.BackgroundTransparency = 1
		t.TextWrapped = true
		t.TextScaled = false
		t.TextSize = size
		t.FontFace = face
		t.TextColor3 = colour
		t.Position = UDim2.fromOffset(16, y)
		t.Size = UDim2.fromOffset(W - 32, h)
		t.Text = str
		t.Parent = g
		return t
	end
	local OSWALD = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
	local MONO = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Bold)
	line("Handle", 22, 44, 34, OSWALD, Color3.new(1, 1, 1), "@" .. display)
	line("Where", 66, 30, 22, OSWALD, Color3.fromRGB(245, 179, 1), "PRIVATE JET · JUST NOW")
	-- the "photo": a sky band with three window shapes
	local photo = Instance.new("Frame")
	photo.BackgroundColor3 = Color3.fromRGB(150, 196, 236)
	photo.BorderSizePixel = 0
	photo.Position = UDim2.fromOffset(16, 108)
	photo.Size = UDim2.fromOffset(W - 32, 150)
	photo.Parent = g
	local pc = Instance.new("UICorner")
	pc.CornerRadius = UDim.new(0, 12)
	pc.Parent = photo
	for i = 0, 2 do
		local win = Instance.new("Frame")
		win.BackgroundColor3 = Color3.fromRGB(238, 228, 206)
		win.BorderSizePixel = 0
		win.Position = UDim2.new(0.12 + i * 0.28, 0, 0.18, 0)
		win.Size = UDim2.new(0.2, 0, 0.64, 0)
		win.Parent = photo
		local wc = Instance.new("UICorner")
		wc.CornerRadius = UDim.new(0.5, 0)
		wc.Parent = win
	end
	local count = line("Count", 284, 70, 58, MONO, Color3.new(1, 1, 1), "0")
	local unit = line("Unit", 354, 34, 26, OSWALD, Color3.fromRGB(245, 179, 1), "LIKES")
	local note = line("Note", 396, 70, 22, OSWALD, Color3.new(1, 1, 1), "")
	-- Blender batch 19 (2026-10-17): the phone and its stand over the Parts;
	-- JET_PostScreen keeps the SurfaceGui (the mesh glass is 0.01 behind it)
	local postM = PropMesh and PropMesh.clone("JET_MeshPost", "JET_P_Body", Vector3.new(0, 4.3, 0))
	if postM then
		postM:PivotTo(o)
		meshMaterials(postM, { { "JET_P_Body", Enum.Material.SmoothPlastic, 0.05 }, { "JET_P_Camera", Enum.Material.SmoothPlastic, 0.2 },
			{ "JET_P_Keys", Enum.Material.Metal }, { "JET_P_Stand", Enum.Material.Metal } })
		postM.Parent = m
		for _, d in ipairs(m:GetChildren()) do
			if d:IsA("BasePart") and string.sub(d.Name, 1, 8) == "JET_Post" then meshHost(d) end
		end
	end
	m.WorldPivot = o
	return m, count, unit, note
end

local JET_SCALES = { 1.45, 1.25, 1.0 }

function Stunts:_jetSet(plr: Player): (boolean, string?)
	if self.flex[plr.Name] then return false, "SOMETHING OF YOURS IS ALREADY OUT" end
	local at = self:_anchorFor(plr)
	if not at then return false, "YOU ARE NOT ON THE FLOOR" end
	-- NOT beside the desk (the owner: "go somewhere else"): the most open
	-- floor there is, measured, at the biggest scale that fits
	local spot, scale = nil, 1
	for _, s in ipairs(JET_SCALES) do
		-- the set, plus the phone standing to its right
		-- (the set, the phone to its right, the photographer in front)
		spot = self:_clearSpot(Vector3.new(8.4 * s + POST_W + 1.5, 7.6, 6 * s + 4.5), FLOOR_CENTRE, 26,
			{ 0, math.pi / 2, math.pi, -math.pi / 2 })
		if spot then
			scale = s
			break
		end
	end
	if not spot then return false, "THERE IS NO ROOM FOR A JET" end
	local J = FLEX.JET_SET or {}
	local token = self.dayToken
	-- the set at the back left of the footprint, the phone to its right, the
	-- photographer in the strip in front
	local setCF = spot * CFrame.new(-(POST_W + 1.5) / 2, 0, 2.25)
	local set = buildJetCabin()
	set.Name = "STN_JetSet_" .. plr.Name
	set:SetAttribute("BSOwner", plr.Name)
	set:PivotTo(CFrame.new())
	if scale ~= 1 then set:ScaleTo(scale) end
	set:PivotTo(setCF)
	local post, count, unit, note = buildPost(Names.upperForUser(plr.Name))
	post:PivotTo(setCF * CFrame.new(4.2 * scale + 0.75 + POST_W / 2, 0, -1.2 * scale)
		* CFrame.Angles(0, math.rad(-12), 0))
	post.Parent = set
	set.Parent = self:_folder()
	local scene = { kind = "JET_SET", owner = plr.Name, model = set, likes = 0, peak = 0, dropped = false,
		scale = scale, count = count }
	self.flex[plr.Name] = scene

	-- the photographer, in front of the set, facing in, with a camera
	local front = (setCF * CFrame.new(0, 0, -(3 * scale + 2.0))).Position
	local rig = self:_rig("INT_Intern", "STN_Photographer_" .. plr.Name, Vector3.new(front.X, self:_floorY(), front.Z), setCF.Position)
	if rig then
		rig.model:SetAttribute("BSOwner", plr.Name)
		scene.rig = rig
		local hand = rig.model:FindFirstChild("RightHand") or rig.model:FindFirstChild("Right Arm")
		if hand and hand:IsA("BasePart") then
			local cam = brick(rig.model, "STN_Camera", Vector3.new(0.5, 0.36, 0.3), Color3.fromRGB(24, 24, 28),
				hand.CFrame * CFrame.new(0, -0.1, -0.3))
			weldAt(hand, cam)
			-- the Blender DSLR, welded over the brick (which keeps the flash)
			if PropMesh and PropMesh.attach("DSL_Camera", cam, { hide = true }) then
				cam:SetAttribute("BSMeshHost", true)
			end
			local flash = Instance.new("PointLight")
			flash.Name = "Flash"
			flash.Brightness = 0
			flash.Range = 18
			flash.Parent = cam
			scene.flash = flash
		end
		poseArms(armJoints(rig.model), math.rad(80), math.rad(18))
	end

	-- the elite treatment: gold lasers and spots, and a warm wash on every screen
	scene.show = self:_lightShow(set, "gold", setCF * CFrame.new(0, 5.6 * scale, -3.4 * scale),
		{ beams = 6, range = 22, sweep = math.rad(40), tilt = math.rad(-20), spots = 3,
			target = setCF.Position, spotHeight = 9 })
	self.event:FireAllClients({ kind = "party", on = true, seconds = num(J.SECONDS, 40), tint = "gold" })

	self:_floorBanner("JET_SET", "THE JET SET",
		("%s IS ON A PRIVATE JET"):format(Names.upperForUser(plr.Name)),
		"It is in the middle of the office. It is plywood.", plr.Name)
	self:_log("JET_SET", plr.Name, { scale = scale })

	task.spawn(function()
		local peak = math.floor(num(J.LIKES_PEAK, 48000) * self.rng:NextNumber(0.85, 1.15))
		local climb = num(J.CLIMB, 9)
		local t0 = os.clock()
		while self.dayToken == token and set.Parent and os.clock() - t0 < climb do
			local f = (os.clock() - t0) / climb
			scene.likes = math.floor(peak * (1 - (1 - f) ^ 2))
			count.Text = Format.comma(scene.likes)
			if scene.flash and self.rng:NextNumber() < 0.08 then
				scene.flash.Brightness = 8
				task.delay(0.08, function() if scene.flash then scene.flash.Brightness = 0 end end)
			end
			task.wait(0.1)
		end
		if self.dayToken ~= token or not set.Parent then return end
		scene.likes = peak
		scene.peak = peak
		count.Text = Format.comma(peak)
		task.wait(2)
		if self.dayToken ~= token or not set.Parent then return end
		-- then the platform finds out
		scene.likes = math.floor(peak * (1 - num(J.DROP, 0.9)))
		scene.dropped = true
		count.Text = Format.comma(scene.likes)
		count.TextColor3 = Color3.fromRGB(235, 90, 80)
		note.Text = "SOME ACCOUNTS WERE REMOVED"
		self:_log("JET_SET_DROP", plr.Name, { peak = peak, after = scene.likes })
		task.wait(math.max(num(J.SECONDS, 40) - climb - 2, 3))
		if self.dayToken ~= token then return end
		self.event:FireAllClients({ kind = "party", on = false })
		if set.Parent then set:Destroy() end
		if scene.rig and scene.rig.model.Parent then scene.rig.model:Destroy() end
		if self.flex[plr.Name] == scene then self.flex[plr.Name] = nil end
	end)
	return true
end

-- ── THE RENTAL ────────────────────────────────────────────────────────
--[[
	Redone 2026-09-30 after the owner's notes: the boxy saloon "is kind of
	ugly"; she wanted the luxury SUV that bounces to music (the "dancing" GLE).
	SUV_Rental (Blender, batch 9) is a full-size, unbranded GLE-style SUV, and
	at full size it cannot come through 4.95-stud lift doors without looking
	like a toy. So it is not driven out of the lift any more. It is REVEALED:

	  1. the doors open and the man from the rental company comes out
	  2. on a measured clear stretch of floor, a covered car under a car cover
	     with a gold bow; lasers and coloured spots on it, a neon wash on
	     every screen; "[NAME]'S CAR HAS ARRIVED"
	  3. the cover flies off, and the car DANCES: three hops up, then it nods
	     front-back, the way the real one does it on air suspension. The
	     wheels stay on the floor; only the body moves. It dances again every
	     DANCE_EVERY seconds while it is here.
	  4. SECONDS later the cover comes back down, the car fades away under it,
	     "[NAME]'S CAR HAS BEEN COLLECTED / It was due back at five."

	The scale is the biggest of RENTAL_SCALES that has room. CAR_RentedSaloon
	is the fallback if the SUV is not in the PropLibrary.
]]
local RENTAL_SCALES = { 1.0, 0.85, 0.72 }
local WHEEL_PART = { SUV_Tyres = true, SUV_Rims = true, SUV_Hubs = true,
	CAR_Tyres = true, CAR_Rims = true, CAR_Hubs = true }

-- One round of the dance. `base` is part -> its parked CFrame.
local function dance(base: { [BasePart]: CFrame }, centre: CFrame, alive: () -> boolean)
	local function pose(dy: number, pitch: number, roll: number)
		local m = centre * CFrame.new(0, dy, 0) * CFrame.Angles(pitch, 0, roll) * centre:Inverse()
		for p, cf in pairs(base) do
			if p.Parent then p.CFrame = m * cf end
		end
	end
	local t0 = os.clock()
	local DUR = 5.2
	while alive() do
		local t = os.clock() - t0
		if t >= DUR then break end
		local dy, pitch, roll = 0, 0, 0
		if t < 2.4 then
			-- up, up, up: three hops
			local beat = (t % 0.8) / 0.8
			dy = math.sin(beat * math.pi) * 1.1
		elseif t < 4.4 then
			-- dun dun dun dun: nose and tail, side to side
			local u = (t - 2.4) * 2 * math.pi
			pitch = math.sin(u * 1.0) * math.rad(5)
			roll = math.sin(u * 0.5) * math.rad(3)
			dy = math.abs(math.sin(u)) * 0.35
		else
			-- settle
			local f = (t - 4.4) / 0.8
			dy = math.sin(f * math.pi) * 0.25 * (1 - f)
		end
		pose(dy, pitch, roll)
		task.wait()
	end
	pose(0, 0, 0)
end

function Stunts:_rental(plr: Player): (boolean, string?)
	if self.flex[plr.Name] then return false, "SOMETHING OF YOURS IS ALREADY OUT" end
	for _, s in pairs(self.flex) do
		if s.kind == "RENTAL" then return false, "THERE IS ALREADY A RENTAL ON THE FLOOR" end
	end
	local R = FLEX.RENTAL or {}
	local lib = ServerStorage:FindFirstChild("PropLibrary")
	local carName = if lib and lib:FindFirstChild("SUV_Rental") then "SUV_Rental" else "CAR_RentedSaloon"
	local at = self:_anchorFor(plr)
	if not at then return false, "YOU ARE NOT ON THE FLOOR" end

	local car: Model? = nil
	local spot: CFrame? = nil
	local size = Vector3.zero
	for _, s in ipairs(RENTAL_SCALES) do
		local c = self:_libProp(carName, s)
		if not c then return false, "THE RENTAL PLACE IS CLOSED" end
		c:PivotTo(CFrame.new())
		local _, sz = c:GetBoundingBox()
		-- nose along -Z (Blender -Y); the footprint plus room to walk round it
		local where = self:_clearSpot(Vector3.new(sz.X + 1.6, sz.Y, sz.Z + 1.6), FLOOR_CENTRE, 26,
			{ 0, math.pi / 2, math.pi, -math.pi / 2 })
		if where then
			car, spot, size = c, where, sz
			break
		end
		c:Destroy()
	end
	if not car or not spot then return false, "THERE IS NOWHERE TO PARK" end

	local token = self.dayToken
	car.Name = "STN_Rental_" .. plr.Name
	car:SetAttribute("BSOwner", plr.Name)
	standOn(car, spot)
	-- every body part's parked CFrame (the wheels are left out: they stay planted)
	local base: { [BasePart]: CFrame } = {}
	for _, d in ipairs(car:GetDescendants()) do
		if d:IsA("BasePart") and not WHEEL_PART[d.Name] then base[d] = d.CFrame end
	end
	-- underglow, because of course
	local glowHost = brick(car, "STN_Underglow", Vector3.new(0.2, 0.2, 0.2), Color3.new(0, 0, 0), spot * CFrame.new(0, 0.5, 0))
	glowHost.Transparency = 1
	for _, z in ipairs({ -size.Z / 3, size.Z / 3 }) do
		local a = Instance.new("Attachment")
		a.Position = Vector3.new(0, 0, z)
		a.Parent = glowHost
		local l = Instance.new("PointLight")
		l.Color = Color3.fromRGB(170, 80, 255)
		l.Range = 10
		l.Brightness = 3
		l.Parent = a
	end

	-- the cover, with a gold bow on top
	local cover = Instance.new("Model")
	cover.Name = "STN_CarCover"
	local sheet = brick(cover, "COV_Sheet", Vector3.new(size.X + 0.4, size.Y + 0.25, size.Z + 0.4),
		Color3.fromRGB(196, 198, 204), spot * CFrame.new(0, (size.Y + 0.25) / 2, 0))
	sheet.Material = Enum.Material.Fabric
	local top = spot * CFrame.new(0, size.Y + 0.25, 0)
	brick(cover, "COV_Ribbon", Vector3.new(size.X + 0.45, 0.06, 0.6), Color3.fromRGB(212, 175, 55), top)
	brick(cover, "COV_Ribbon2", Vector3.new(0.6, 0.06, size.Z + 0.45), Color3.fromRGB(212, 175, 55), top)
	for sx = -1, 1, 2 do
		brick(cover, "COV_Bow", Vector3.new(1.4, 0.9, 0.3), Color3.fromRGB(212, 175, 55),
			top * CFrame.new(sx * 0.6, 0.45, 0) * CFrame.Angles(0, 0, math.rad(-sx * 30)))
	end
	-- the Blender sheet (fitted to the car) and bow over the Parts ones
	if PropMesh then
		local sheetM = PropMesh.clone("COV_MeshSheet")
		if sheetM then
			PropMesh.fit(sheetM, Vector3.new(size.X + 0.4, size.Y + 0.25, size.Z + 0.4))
			sheetM:PivotTo(spot)
			PropMesh.material(sheetM, Enum.Material.Fabric)
			sheetM.Parent = cover
			meshHost(sheet)
		end
		local bowM = PropMesh.clone("COV_MeshBow")
		if bowM then
			PropMesh.scale(bowM, 1.4)
			bowM:PivotTo(top * CFrame.new(0, -0.03, 0))
			PropMesh.material(bowM, Enum.Material.Foil)
			bowM.Parent = cover
			for _, d in ipairs(cover:GetChildren()) do
				if d.Name == "COV_Bow" then meshHost(d) end
			end
		end
		-- Blender batch 19 (2026-10-17): the ribbons over the cover and down its sides. The
		-- unit cover is 1.0208 wide (its hem flare), so this matches PropMesh.fit's factor.
		local ribX = PropMesh.clone("COV_MeshRibbon")
		local ribZ = PropMesh.clone("COV_MeshRibbon")
		if ribX and ribZ then
			local h = size.Y + 0.25
			-- (2026-10-17, measured in Play): the sheet's top is flat (0.996 unit) but the
			-- ribbon sags to 0.988 mid-span, so at the doc's `h` it sank 0.08 into the sheet
			-- on top; and its sides stand 0.006 unit off the sheet, 0.11+ studs along an
			-- 18-stud car. So: the middle 0.012 over the sheet's top, the sides ~0.03 off.
			local sy = (h + 0.012) / 0.988
			local function along(sheetScale: number): number
				return (sheetScale * 0.5 + 0.03) / 0.506
			end
			PropMesh.scale(ribX, Vector3.new(along((size.X + 0.4) / 1.0208), sy, 1))
			ribX:PivotTo(spot)
			-- the second runs along Z, 0.4% higher so the two never z-fight where they cross
			PropMesh.scale(ribZ, Vector3.new(along((size.Z + 0.4) / 1.0208), sy * 1.004, 1))
			ribZ:PivotTo(spot * CFrame.Angles(0, math.pi / 2, 0))
			for _, r in ipairs({ ribX, ribZ }) do
				PropMesh.material(r, Enum.Material.Foil)
				r.Parent = cover
			end
			for _, d in ipairs(cover:GetChildren()) do
				if d.Name == "COV_Ribbon" or d.Name == "COV_Ribbon2" then meshHost(d) end
			end
		end
	end
	cover.Parent = car
	car.Parent = self:_folder()

	local scene = { kind = "RENTAL", owner = plr.Name, model = car, state = "covered", spot = spot,
		car = carName, dances = 0, size = size }
	self.flex[plr.Name] = scene
	local alive = function(): boolean return self.dayToken == token and car.Parent ~= nil end

	-- lasers on it, from both front corners, and spots from above
	scene.show = self:_lightShow(car, "neon", spot * CFrame.new(0, size.Y + 2.5, -size.Z / 2 - 3) * CFrame.Angles(0, math.pi, 0),
		{ beams = 8, range = size.Z + 6, sweep = math.rad(35), tilt = math.rad(-22), spots = 3,
			target = spot.Position, spotHeight = 10 })
	self.event:FireAllClients({ kind = "party", on = true, seconds = num(R.SECONDS, 45) + 8, tint = "neon" })
	self:_floorBanner("RENTAL", "THE RENTAL",
		("%s'S CAR HAS ARRIVED"):format(Names.upperForUser(plr.Name)),
		"The car has to be back by five.", plr.Name)
	self:_log("RENTAL", plr.Name, { car = carName })

	task.spawn(function()
		-- the man from the rental company, out of the lift (no ding), to the car
		local opened = false
		if self:_doorsFree() then
			opened = self:_doors(true)
			if opened then self.doorsHeld = true end
		end
		local tpl = if self.templates and self.templates:FindFirstChild("NPC_Pitchman") then "NPC_Pitchman" else "SEC_Agent"
		local floorY = self:_floorY()
		local rig = self:_rig(tpl, "STN_RentalAgent_" .. plr.Name, Vector3.new(self.liftOut.X, floorY, self.liftOut.Z), FLOOR_CENTRE)
		if rig then
			if tpl == "SEC_Agent" then stripSec(rig.model) end
			rig.model:SetAttribute("BSOwner", plr.Name)
			scene.rig = rig
		end
		task.wait(1.2)
		if opened and self.doorsHeld then
			self:_doors(false)
			self.doorsHeld = false
		end
		if not alive() then return end

		-- the reveal: the cover goes up and away
		task.wait(1.0)
		if not alive() then return end
		local c0 = cover:GetPivot()
		local t0 = os.clock()
		while alive() and os.clock() - t0 < 1.4 do
			local f = (os.clock() - t0) / 1.4
			cover:PivotTo(c0 * CFrame.new(0, f * f * 14, 0) * CFrame.Angles(f * 0.6, f * 1.2, 0))
			for _, p in ipairs(cover:GetDescendants()) do
				if p:IsA("BasePart") and not p:GetAttribute("BSMeshHost") then p.Transparency = f end
			end
			task.wait()
		end
		if not alive() then return end
		cover.Parent = nil
		scene.state = "parked"

		-- he walks round to the driver's side and waits
		if rig then
			local side = (spot * CFrame.new(-(size.X / 2 + 1.6), 0, -size.Z * 0.15)).Position
			self:_glide(rig, Vector3.new(side.X, floorY, side.Z), 10, token, nil)
			self:_turn(rig, at, 0.6, token)
		end

		-- it dances, and again every so often while it is here
		local untilT = os.clock() + num(R.SECONDS, 45)
		while alive() and os.clock() < untilT do
			scene.state = "dancing"
			dance(base, spot, alive)
			scene.dances += 1
			scene.state = "parked"
			local nextAt = os.clock() + num(R.DANCE_EVERY, 12)
			while alive() and os.clock() < math.min(nextAt, untilT) do task.wait(0.25) end
		end
		if not alive() then return end

		-- collected: the cover comes back down, and it is gone under it
		scene.state = "collected"
		self:_floorBanner("RENTAL_BACK", "THE RENTAL",
			("%s'S CAR HAS BEEN COLLECTED"):format(Names.upperForUser(plr.Name)), "It was due back at five.", plr.Name)
		cover.Parent = car
		t0 = os.clock()
		while alive() and os.clock() - t0 < 1.0 do
			local f = 1 - (os.clock() - t0) / 1.0
			cover:PivotTo(c0 * CFrame.new(0, f * f * 14, 0))
			for _, p in ipairs(cover:GetDescendants()) do
				if p:IsA("BasePart") and not p:GetAttribute("BSMeshHost") then p.Transparency = f end
			end
			task.wait()
		end
		if not alive() then return end
		cover:PivotTo(c0)
		task.wait(0.6)
		t0 = os.clock()
		local parts = {}
		for _, p in ipairs(car:GetDescendants()) do
			if p:IsA("BasePart") and p.Transparency < 1 then table.insert(parts, { p = p, t = p.Transparency }) end
		end
		while alive() and os.clock() - t0 < 1.2 do
			local f = (os.clock() - t0) / 1.2
			for _, e in ipairs(parts) do e.p.Transparency = e.t + (1 - e.t) * f end
			task.wait()
		end
		self.event:FireAllClients({ kind = "party", on = false })
		if car.Parent then car:Destroy() end
		if scene.rig and scene.rig.model.Parent then scene.rig.model:Destroy() end
		scene.state = "gone"
		if self.flex[plr.Name] == scene then self.flex[plr.Name] = nil end
	end)
	return true
end

-- ── THE BOXES ─────────────────────────────────────────────────────────
local BAG_COLOURS = {
	Color3.fromRGB(232, 118, 40), Color3.fromRGB(245, 245, 242), Color3.fromRGB(26, 26, 30),
	Color3.fromRGB(170, 206, 226), Color3.fromRGB(232, 222, 200), Color3.fromRGB(228, 170, 186),
}
local LOOK_INSIDE = {
	"It is empty.",
	"Tissue paper. No receipt.",
	"It is a smaller bag.",
	"There is a note. It says RETURN BY FRIDAY.",
	"Empty. The bag was the purchase.",
	"It is full of other bags.",
}

local function buildBag(colour: Color3, i: number): Model
	local m = Instance.new("Model")
	m.Name = "STN_Bag"
	local body = brick(m, "BAG_Body", Vector3.new(1.3, 1.5, 0.6), colour, CFrame.new(0, 0.75, 0))
	body.Material = Enum.Material.SmoothPlastic
	-- tissue paper out of the top
	brick(m, "BAG_Tissue", Vector3.new(0.9, 0.35, 0.3), Color3.fromRGB(250, 248, 240),
		CFrame.new(0, 1.6, 0) * CFrame.Angles(0, 0, math.rad(12 * ((i % 3) - 1)))).Material = Enum.Material.Fabric
	-- rope handles: three short segments each
	for _, x in ipairs({ -0.3, 0.3 }) do
		local ink = if colour.R + colour.G + colour.B < 0.5 then Color3.fromRGB(200, 170, 90) else Color3.fromRGB(30, 30, 34)
		brick(m, "BAG_Handle", Vector3.new(0.06, 0.4, 0.06), ink, CFrame.new(x - 0.12, 1.68, 0) * CFrame.Angles(0, 0, math.rad(-25)))
		brick(m, "BAG_Handle", Vector3.new(0.06, 0.4, 0.06), ink, CFrame.new(x + 0.12, 1.68, 0) * CFrame.Angles(0, 0, math.rad(25)))
		brick(m, "BAG_Handle", Vector3.new(0.22, 0.06, 0.06), ink, CFrame.new(x, 1.86, 0))
	end
	-- a gold band where a name would be, and is not
	local band = brick(m, "BAG_Band", Vector3.new(1.32, 0.12, 0.62), Color3.fromRGB(200, 160, 50), CFrame.new(0, 1.15, 0))
	band.Material = Enum.Material.Foil
	-- the Blender bag over the Parts one, in this bag's colour; BAG_Body
	-- stays (invisible) for the LOOK INSIDE prompt
	local mesh = PropMesh and PropMesh.clone("BAG_MeshBag", "BAG_M_Body", Vector3.new(0, 0.75, 0))
	if mesh then
		local ink = if colour.R + colour.G + colour.B < 0.5 then Color3.fromRGB(200, 170, 90) else Color3.fromRGB(30, 30, 34)
		for _, p in ipairs(PropMesh.parts(mesh)) do
			if p.Name == "BAG_M_Body" then
				p.Color = colour
			elseif p.Name == "BAG_M_Fold" then
				p.Color = colour:Lerp(Color3.new(0, 0, 0), 0.12)
			elseif p.Name == "BAG_M_Handles" then
				p.Color = ink
			elseif p.Name == "BAG_M_Band" then
				p.Material = Enum.Material.Foil
			elseif p.Name == "BAG_M_Tissue" then
				p.Material = Enum.Material.Fabric
			end
		end
		-- the tissue sits a little differently in every other bag
		mesh:PivotTo(CFrame.Angles(0, (i % 2) * math.pi, 0))
		mesh.Parent = m
		for _, d in ipairs(m:GetChildren()) do
			if d:IsA("BasePart") then meshHost(d) end
		end
	end
	m.WorldPivot = CFrame.new()
	return m
end

function Stunts:_boxes(plr: Player): (boolean, string?)
	if self.flex[plr.Name] then return false, "SOMETHING OF YOURS IS ALREADY OUT" end
	local at, away = self:_anchorFor(plr)
	if not at or not away then return false, "YOU ARE NOT ON THE FLOOR" end
	local count = math.floor(flexNum("BOXES", "COUNT", 6))
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = self:_spotIgnore()
	local y = self:_floorY()
	local placed: { Model } = {}
	local scene = { kind = "BOXES", owner = plr.Name, bags = placed, looks = {} :: { any } }
	-- an arc behind the chair first, then further out
	for _, r in ipairs({ 2.4, 3.2, 4.0, 4.8, 5.6 }) do
		local n = math.max(10, math.floor(2 * math.pi * r / 1.6))
		local start = math.atan2(away.Z, away.X)
		for k = 0, n - 1 do
			if #placed >= count then break end
			-- outward from the facing direction, alternating sides
			local step = math.ceil(k / 2) * (if k % 2 == 0 then 1 else -1)
			local a = start + step * 2 * math.pi / n
			local c = Vector3.new(at.X + math.cos(a) * r, y, at.Z + math.sin(a) * r)
			local cf = CFrame.lookAt(c, Vector3.new(at.X, y, at.Z))
			local okSpot = c.X > FLOOR_MIN.X and c.X < FLOOR_MAX.X and c.Z > FLOOR_MIN.Z and c.Z < FLOOR_MAX.Z
			-- bags are not queryable, so the others are kept apart by distance
			for _, other in ipairs(placed) do
				if flat(other:GetPivot().Position - c).Magnitude < 1.5 then okSpot = false break end
			end
			if okSpot and self:_boxFree(cf, Vector3.new(1.6, 2.0, 1.0), params) then
				local i = #placed + 1
				local bag = buildBag(BAG_COLOURS[(i - 1) % #BAG_COLOURS + 1], i)
				bag.Name = ("STN_Bag_%s_%d"):format(plr.Name, i)
				bag:SetAttribute("BSOwner", plr.Name)
				bag:PivotTo(cf * CFrame.Angles(0, self.rng:NextNumber(-0.4, 0.4), 0))
				bag.Parent = self:_folder()
				local prompt = Instance.new("ProximityPrompt")
				prompt.Name = "STN_LookInside"
				prompt.ActionText = "LOOK INSIDE"
				prompt.ObjectText = "A SHOPPING BAG"
				prompt.HoldDuration = 0.3
				prompt.MaxActivationDistance = 8
				prompt.RequiresLineOfSight = false
				prompt.Parent = bag:FindFirstChild("BAG_Body")
				local which = i
				prompt.Triggered:Connect(function(who: Player)
					self:_lookInside(who, scene, which)
				end)
				table.insert(placed, bag)
			end
		end
		if #placed >= count then break end
	end
	if #placed == 0 then return false, "THERE IS NO ROOM FOR THE BAGS" end
	self.flex[plr.Name] = scene
	self:_floorBanner("BOXES", "THE BOXES",
		("%s HAS BEEN SHOPPING"):format(Names.upperForUser(plr.Name)),
		("%d bags. Nobody is to look inside."):format(#placed), plr.Name)
	self:_log("BOXES", plr.Name, { bags = #placed })
	return true
end

function Stunts:_lookInside(who: Player, scene: any, i: number): string
	local line = LOOK_INSIDE[(i - 1) % #LOOK_INSIDE + 1]
	table.insert(scene.looks, { who = who.Name, bag = i, line = line })
	self:_toast(who, line)
	return line
end

-- ── THE COURSE ────────────────────────────────────────────────────────
local function buildCourse(self: any): Model
	local m = Instance.new("Model")
	m.Name = "STN_Course"
	local o = CFrame.new()
	-- the table at the front, with the money on it
	local top = brick(m, "CRS_Table", Vector3.new(3.4, 0.16, 1.6), Color3.fromRGB(40, 40, 46), o * CFrame.new(0, 2.4, 0))
	for _, x in ipairs({ -1.5, 1.5 }) do
		brick(m, "CRS_TableLeg", Vector3.new(0.14, 2.3, 1.3), Color3.fromRGB(30, 30, 34), o * CFrame.new(x, 1.15, 0))
	end
	local cash = self:_libProp("CSK_CashStack", 0.42)
	if cash then
		cash.Name = "CRS_Cash"
		standOn(cash, top.CFrame * CFrame.new(0, 0.08, 0))
		cash.Parent = m
	else
		brick(m, "CRS_Cash", Vector3.new(2.4, 0.4, 1.0), Color3.fromRGB(110, 150, 90), top.CFrame * CFrame.new(0, 0.28, 0))
	end
	-- the tent card, readable from both sides
	local tent = brick(m, "CRS_TentCard", Vector3.new(1.8, 0.6, 0.04), Color3.fromRGB(250, 250, 246),
		top.CFrame * CFrame.new(0, 0.42, -0.6) * CFrame.Angles(math.rad(-12), 0, 0))
	faceText(tent, Enum.NormalId.Front, "PROP — NOT LEGAL TENDER", 34, Color3.fromRGB(20, 20, 24))
	faceText(tent, Enum.NormalId.Back, "PROP — NOT LEGAL TENDER", 34, Color3.fromRGB(20, 20, 24))
	-- the ring light on its stand, beside the table, facing the rows (-Z)
	brick(m, "CRS_LightPole", Vector3.new(0.12, 4.6, 0.12), Color3.fromRGB(30, 30, 34), o * CFrame.new(2.6, 2.3, 0.4))
	local centre = o * CFrame.new(2.6, 5.0, 0.4)
	for k = 0, 15 do
		local a = k / 16 * 2 * math.pi
		local seg = brick(m, "CRS_Ring", Vector3.new(0.18, 0.5, 0.12), Color3.fromRGB(255, 252, 240),
			centre * CFrame.new(math.cos(a) * 0.95, math.sin(a) * 0.95, 0) * CFrame.Angles(0, 0, a))
		seg.Material = Enum.Material.Neon
	end
	local glow = Instance.new("SurfaceLight")
	glow.Face = Enum.NormalId.Front
	glow.Range = 16
	glow.Brightness = 1.2
	glow.Angle = 70
	glow.Parent = brick(m, "CRS_RingHub", Vector3.new(0.3, 0.3, 0.1), Color3.fromRGB(30, 30, 34), centre)
	-- the title board on the other side
	brick(m, "CRS_BoardLeg", Vector3.new(0.12, 2.6, 0.12), Color3.fromRGB(30, 30, 34), o * CFrame.new(-2.7, 1.3, 0.4))
	local board = brick(m, "CRS_Board", Vector3.new(2.2, 1.4, 0.08), Color3.fromRGB(16, 28, 50), o * CFrame.new(-2.7, 3.3, 0.4))
	faceText(board, Enum.NormalId.Front, "THE COURSE\nMODULE ONE: MINDSET", 22, Color3.fromRGB(245, 179, 1))
	-- the Blender ring light on its stand over the sixteen neon segments
	-- (kept, invisible: CRS_RingHub keeps the SurfaceLight)
	local ringM = PropMesh and PropMesh.clone("CRS_MeshRingLight", "CRS_M_Glow", Vector3.new(2.6, 5.0, 0.4))
	if ringM then
		ringM:PivotTo(o)
		ringM.Parent = m
		for _, d in ipairs(m:GetChildren()) do
			if d:IsA("BasePart") and (d.Name == "CRS_Ring" or d.Name == "CRS_RingHub" or d.Name == "CRS_LightPole") then
				meshHost(d)
			end
		end
	end
	-- Blender batch 19 (2026-10-17): the skirted table and the easel board over the Parts
	local tableM = PropMesh and PropMesh.clone("CRS_MeshTable", "CRS_T_Top", Vector3.new(0, 2.4, 0))
	if tableM then
		tableM:PivotTo(o)
		meshMaterials(tableM, { { "CRS_T_Legs", Enum.Material.Metal }, { "CRS_T_", Enum.Material.Fabric } })
		tableM.Parent = m
		for _, d in ipairs(m:GetChildren()) do
			if d:IsA("BasePart") and (d.Name == "CRS_Table" or d.Name == "CRS_TableLeg") then meshHost(d) end
		end
	end
	local boardM = PropMesh and PropMesh.clone("CRS_MeshBoard", "CRS_B_Face", Vector3.new(-2.7, 3.3, 0.405))
	if boardM then
		boardM:PivotTo(o)
		meshMaterials(boardM, { { "CRS_B_Easel", Enum.Material.Wood }, { "CRS_B_Frame", Enum.Material.Metal, 0.2 } })
		boardM.Parent = m
		for _, d in ipairs(m:GetChildren()) do
			-- CRS_Board keeps its faceText SurfaceGui
			if d:IsA("BasePart") and (d.Name == "CRS_Board" or d.Name == "CRS_BoardLeg") then meshHost(d) end
		end
	end
	m.WorldPivot = o
	return m
end

function Stunts:_course(plr: Player): (boolean, string?)
	if self.flex[plr.Name] then return false, "SOMETHING OF YOURS IS ALREADY OUT" end
	local at, away = self:_anchorFor(plr)
	if not at or not away then return false, "YOU ARE NOT ON THE FLOOR" end
	local K = FLEX.COURSE or {}
	local rows = math.floor(num(K.ROWS, 2))
	local per = math.floor(num(K.PER_ROW, 3))
	-- the table at z = 0, the rows at -Z in front of it, 2.2 studs apart
	local depth = 1.6 + 2.4 + rows * 2.2
	local spot = self:_clearSpot(Vector3.new(7.2, 5.8, depth + 0.6), at + away * 7, 22,
		{ 0, math.pi / 2, math.pi, -math.pi / 2 })
	if not spot then return false, "THERE IS NO ROOM FOR A COURSE" end
	-- shift so the footprint's centre is the spot: the table end at +Z
	local frame = spot * CFrame.new(0, 0, depth / 2 - 1)
	local token = self.dayToken
	local course = buildCourse(self)
	course.Name = "STN_Course_" .. plr.Name
	course:SetAttribute("BSOwner", plr.Name)
	course:PivotTo(frame)
	course.Parent = self:_folder()
	local scene = { kind = "COURSE", owner = plr.Name, model = course, students = {} :: { any } }
	self.flex[plr.Name] = scene

	local y = self:_floorY()
	for r = 1, rows do
		for k = 1, per do
			local x = (k - (per + 1) / 2) * 1.8
			local z = -(2.6 + (r - 1) * 2.2)
			local stoolCF = frame * CFrame.new(x, 0, z)
			local stool = brick(course, "CRS_Stool", Vector3.new(0.9, 0.9, 0.9), Color3.fromRGB(60, 60, 66),
				stoolCF * CFrame.new(0, 0.45, 0), Enum.PartType.Cylinder)
			stool.CFrame = stoolCF * CFrame.new(0, 0.45, 0) * CFrame.Angles(0, 0, math.rad(90))
			-- Blender batch 19 (2026-10-17): the stool mesh (its cushion top is 0.90, the seat height)
			local stoolM = PropMesh and PropMesh.clone("CRS_MeshStool", "CRS_S_Seat", Vector3.new(0, 0.84, 0))
			if stoolM then
				stoolM:PivotTo(stoolCF)
				meshMaterials(stoolM, { { "CRS_S_Seat", Enum.Material.Fabric }, { "CRS_S_Legs", Enum.Material.Metal, 0.3 },
					{ "CRS_S_Pan", Enum.Material.Metal } })
				stoolM.Parent = course
				meshHost(stool)
			end
			local p = stoolCF.Position
			local rig = self:_rig("INT_Intern", ("STN_Student_%s_%d"):format(plr.Name, #scene.students + 1),
				Vector3.new(p.X, y, p.Z), (frame * CFrame.new(x, 0, 0)).Position)
			if rig then
				rig.model:SetAttribute("BSOwner", plr.Name)
				still(rig)
				foldHips(rig.model)
				-- sitting: the seat of the trousers on the stool top
				local lower = rig.model:FindFirstChild("LowerTorso") or rig.model:FindFirstChild("Torso")
				local seatDrop = 0
				if lower and lower:IsA("BasePart") then
					seatDrop = (lower.Position.Y - lower.Size.Y / 2) - (y + 0.9)
				end
				-- (2026-10-17): +0.21, not +0.1. The folded thighs hang 0.20 under the
				-- LowerTorso, so at +0.1 they sat 0.10 inside the batch 19 cushion (measured)
				rig.pos = Vector3.new(p.X, y - math.max(seatDrop, 0) + 0.21, p.Z)
				self:_place(rig)
				table.insert(scene.students, rig)
			end
		end
	end

	self:_floorBanner("COURSE", "THE COURSE",
		("%s IS NOW TEACHING A COURSE"):format(Names.upperForUser(plr.Name)),
		"Module one is mindset. The money is a prop.", plr.Name)
	self:_log("COURSE", plr.Name, { students = #scene.students })
	task.delay(num(K.SECONDS, 45), function()
		if self.dayToken ~= token then return end
		if course.Parent then course:Destroy() end
		for _, rig in ipairs(scene.students) do
			if rig.model.Parent then rig.model:Destroy() end
		end
		if self.flex[plr.Name] == scene then self.flex[plr.Name] = nil end
	end)
	return true
end

-- ── THE FOLLOWERS ─────────────────────────────────────────────────────
function Stunts:_followersStunt(plr: Player): (boolean, string?)
	if self.followers[plr.Name] then return false, "THEY ARE ALREADY HERE" end
	local at, away = self:_anchorFor(plr)
	if not at or not away then return false, "YOU ARE NOT ON THE FLOOR" end
	local count = math.floor(flexNum("FOLLOWERS", "COUNT", 6))
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = self:_spotIgnore()
	local y = self:_floorY()
	local side = away:Cross(Vector3.yAxis)
	local crew = { owner = plr.Name, rigs = {} :: { any }, claps = 0, clapUntil = 0 }
	-- two rows of three behind you, then further out until there are six
	local spots = {}
	for row = 0, 5 do
		for k = -2, 2 do
			table.insert(spots, at + away * (3 + row * 1.6) + side * (k * 1.4))
		end
	end
	for _, c in ipairs(spots) do
		if #crew.rigs >= count then break end
		local p = Vector3.new(c.X, y, c.Z)
		if p.X > FLOOR_MIN.X and p.X < FLOOR_MAX.X and p.Z > FLOOR_MIN.Z and p.Z < FLOOR_MAX.Z
			and self:_boxFree(CFrame.new(p), Vector3.new(1.2, 2.4, 1.2), params) then
			-- the one template, every time: they are identical on purpose
			local rig = self:_rig("INT_Intern", ("STN_Follower_%s_%d"):format(plr.Name, #crew.rigs + 1), p, at)
			if rig then
				rig.model:SetAttribute("BSOwner", plr.Name)
				rig.arms = armJoints(rig.model)
				rig.home = rig.pos
				table.insert(crew.rigs, rig)
			end
		end
	end
	if #crew.rigs == 0 then return false, "THERE IS NO ROOM FOR THEM" end
	self.followers[plr.Name] = crew
	--[[
		(2026-10-04) THE FOLLOWERS' LIGHT SHOW. Four lasers in the feed's
		colours from behind the back row, fanned over the six of them toward
		you: on for SHOW.SECONDS when they arrive (the LARP song's length,
		with a short wash on every screen), then dark — and back on for every
		round of applause (_stepFollowers). Bought engagement, lit like it.
	]]
	do
		local S = ((FLEX.FOLLOWERS or {}).SHOW or {}) :: any
		local secs = num(S.SECONDS, 12)
		local far = 0
		for _, r in ipairs(crew.rigs) do far = math.max(far, flat(r.pos - at):Dot(away)) end
		local from = Vector3.new(at.X, y, at.Z) + away * (far + 1.5) + Vector3.new(0, 6, 0)
		local holder = Instance.new("Model")
		holder.Name = "STN_FollowersShow_" .. plr.Name
		holder:SetAttribute("BSOwner", plr.Name)
		holder.Parent = self:_folder()
		crew.show = self:_lightShow(holder, "feed", CFrame.lookAt(from, Vector3.new(at.X, y + 6, at.Z)),
			{ beams = math.floor(num(S.BEAMS, 4)), range = num(S.RANGE, 14), sweep = math.rad(30),
				tilt = math.rad(-22), speed = 1.1, spots = 1, target = Vector3.new(at.X, y, at.Z), spotHeight = 9 })
		crew.showUntil = os.clock() + secs
		if secs > 0 then
			self.event:FireAllClients({ kind = "party", on = true, seconds = secs, tint = "feed", pulse = true })
		end
	end
	if self.balanceProvider and self.lastBalance == nil then
		local ok, b = pcall(self.balanceProvider :: any)
		if ok then self.lastBalance = tonumber(b) end
	end
	self:_floorBanner("FOLLOWERS", "THE FOLLOWERS",
		("%s HAS %d NEW FOLLOWERS"):format(Names.upperForUser(plr.Name), #crew.rigs),
		"They are identical. They clap when the bank goes up.", plr.Name)
	self:_log("FOLLOWERS", plr.Name, { count = #crew.rigs })
	return true
end

-- Every Heartbeat while trading: a rise in the Bank starts a round of
-- applause from every crew; the applause itself is arms and a little hop.
function Stunts:_stepFollowers(dt: number)
	if next(self.followers) == nil then return end
	if self.balanceProvider then
		local ok, b = pcall(self.balanceProvider :: any)
		local bal = ok and tonumber(b) or nil
		if bal then
			local last = self.lastBalance
			if last and bal - last >= flexNum("FOLLOWERS", "MIN_RISE", 1) then
				for _, crew in pairs(self.followers) do
					crew.claps += 1
					crew.clapUntil = os.clock() + flexNum("FOLLOWERS", "CLAP_SECONDS", 1.6)
				end
			end
			self.lastBalance = bal
		end
	end
	local now = os.clock()
	for _, crew in pairs(self.followers) do
		local clapping = now < crew.clapUntil
		-- the lasers: on for the arrival and for every round of applause
		if crew.show then
			self:_showEnabled(crew.show, clapping or now < (crew.showUntil or 0))
		end
		for i, rig in ipairs(crew.rigs) do
			if rig.model.Parent then
				if clapping then
					local beat = math.sin(now * 22 + i)
					poseArms(rig.arms, math.rad(75), math.rad(28 + 16 * beat))
					rig.pos = rig.home + Vector3.new(0, math.max(math.sin(now * 11 + i * 0.7), 0) * 0.15, 0)
					rig.wasClapping = true
				elseif rig.wasClapping then
					poseArms(rig.arms, 0, 0)
					rig.pos = rig.home
					rig.wasClapping = false
				end
				self:_place(rig)
			end
		end
	end
end

-- ── THE PARTY ─────────────────────────────────────────────────────────
function Stunts:_party(plr: Player): (boolean, string?)
	if self.party then return false, "THERE IS ALREADY A PARTY" end
	local P = FLEX.PARTY or {}
	local at, away = self:_anchorFor(plr)
	if not at or not away then return false, "YOU ARE NOT ON THE FLOOR" end
	local booth = self:_libProp("DJ_Booth")
	if not booth then return false, "THE DJ CANCELLED" end
	local _, bsize = booth:GetBoundingBox()
	local spot = self:_clearSpot(Vector3.new(bsize.X + 2, 4, bsize.Z + 3.5), FLOOR_CENTRE, 26,
		{ 0, math.pi / 2, math.pi, -math.pi / 2 })
	if not spot then
		booth:Destroy()
		return false, "THERE IS NO ROOM FOR A PARTY"
	end
	local token = self.dayToken
	local secs = num(P.SECONDS, 40)
	local party = { owner = plr.Name, token = token, rigs = {} :: { any }, booth = booth, until_ = os.clock() + secs }
	self.party = party
	booth.Name = "STN_DJBooth"
	booth:SetAttribute("BSOwner", plr.Name)
	-- the booth's long side faces the room (its own -Z), 1.75 studs forward of
	-- the footprint centre so the DJ has room behind it
	standOn(booth, spot * CFrame.new(0, 0, -1.2))
	booth.Parent = self:_folder()

	-- the lights, on every screen
	self.event:FireAllClients({ kind = "party", on = true, seconds = secs, tint = "party" })
	-- and the lasers: ten beams from the top of the booth, turning all the
	-- way round the room, plus four colour spots on the dance floor
	do
		local _, bs2 = booth:GetBoundingBox()
		party.show = self:_lightShow(booth, "party", booth:GetPivot() * CFrame.new(0, bs2.Y + 0.4, 0),
			{ beams = 10, around = true, range = 30, tilt = math.rad(-16), spots = 4,
				target = (spot * CFrame.new(0, 0, -6)).Position, spotHeight = 10, speed = 1.2 })
	end

	-- the disco ball, lowered from the ceiling over the front of the booth
	local ball = self:_libProp("DSC_DiscoBall")
	if ball then
		ball.Name = "STN_DiscoBall"
		local dcf, dsize = ball:GetBoundingBox()
		-- its pivot is not its middle (measured: the bottom came out 3.9 under
		-- the pivot), so it is moved by its bounding box's centre
		party.ballOffset = ball:GetPivot():PointToObjectSpace(dcf.Position)
		local over = (spot * CFrame.new(0, 0, -4)).Position
		party.ball = ball
		party.ballX, party.ballZ = over.X, over.Z
		-- out of the ceiling (y 12) until its top is just under it: the
		-- bottom stops at 7.8, over the head of a 6.3-stud player
		party.ballTop = 12 + dsize.Y / 2
		party.ballLow = 12 - dsize.Y / 2 - 0.2
		party.ballBottom = party.ballLow - dsize.Y / 2
		ball:PivotTo(CFrame.new(over.X, party.ballTop, over.Z) * CFrame.new(-party.ballOffset))
		ball.Parent = self:_folder()
		for _, colour in ipairs({ Color3.fromRGB(255, 120, 200), Color3.fromRGB(120, 200, 255), Color3.fromRGB(255, 210, 90) }) do
			local light = Instance.new("PointLight")
			light.Color = colour
			light.Range = 18
			light.Brightness = 1.4
			local host = ball:FindFirstChildWhichIsA("BasePart", true)
			if host then light.Parent = host end
		end
		party.ballT0 = os.clock()
	end

	local floorY = self:_floorY()
	local from = Vector3.new(self.liftOut.X, floorY, self.liftOut.Z)
	local behindBooth = (spot * CFrame.new(0, 0, 0.6)).Position
	local roles = {}
	-- The DJ and the hype men are drawn at random from all five hype men, so
	-- every chain the owner picked turns up (it used to be 5 on the decks and
	-- 1 and 2 beside them, every time: chains 3 and 4 never appeared).
	local hype = { "NPC_HypeMan", "NPC_HypeMan_2", "NPC_HypeMan_3", "NPC_HypeMan_4", "NPC_HypeMan_5" }
	for i = #hype, 2, -1 do
		local j = self.rng:NextInteger(1, i)
		hype[i], hype[j] = hype[j], hype[i]
	end
	table.insert(roles, { tpl = hype[1], fallback = "NPC_Bodyguard", to = behindBooth, face = at, role = "dj" })
	for k = 1, math.floor(num(P.HYPE_MEN, 2)) do
		local x = if k % 2 == 1 then -(bsize.X / 2 + 1.2) else (bsize.X / 2 + 1.2)
		table.insert(roles, { tpl = hype[k + 1] or "NPC_HypeMan", fallback = "NPC_HypeMan",
			to = (spot * CFrame.new(x, 0, -1.6)).Position, face = at, role = "hype" })
	end
	local side = away:Cross(Vector3.yAxis)
	for k = 1, math.floor(num(P.BOTTLE_GIRLS, 2)) do
		local x = if k % 2 == 1 then -1.4 else 1.4
		table.insert(roles, { tpl = if k == 1 then "NPC_BottleGirl" else "NPC_BottleGirl_" .. k, fallback = "NPC_BottleGirl",
			to = at + away * 2.6 + side * x, face = at, role = "bottle" })
	end

	self:_floorBanner("PARTY", "THE PARTY",
		("%s IS THROWING A PARTY"):format(Names.upperForUser(plr.Name)),
		"It is a weekday afternoon. Trading continues.", plr.Name)
	self:_log("PARTY", plr.Name)

	task.spawn(function()
		local opened = false
		if self:_doorsFree() then
			opened = self:_doors(true)
			if opened then self.doorsHeld = true end
			task.wait(1.1)
		end
		for i, r in ipairs(roles) do
			if self.party ~= party or self.dayToken ~= token then return end
			local tpl = if self.templates and self.templates:FindFirstChild(r.tpl) then r.tpl else r.fallback
			local rig = self:_rig(tpl, ("STN_Party_%s_%d"):format(r.role, i), from, FLOOR_CENTRE)
			if rig then
				rig.model:SetAttribute("BSOwner", plr.Name)
				rig.role = r.role
				rig.target = Vector3.new(r.to.X, floorY, r.to.Z)
				rig.face = r.face
				if r.role == "bottle" then
					local bottle = self:_libProp("BTL_Sparkler", 0.8)
					local hand = rig.model:FindFirstChild("RightHand") or rig.model:FindFirstChild("Right Arm")
					if bottle and hand and hand:IsA("BasePart") then
						bottle.Name = "STN_Sparkler"
						-- Held UP once her arm is raised: the bottle's top points
						-- along the hand's -Y (toward the fingers), so with the arm
						-- overhead the neck and the sparkler point at the ceiling.
						standOn(bottle, hand.CFrame * CFrame.Angles(math.pi, 0, 0) * CFrame.new(0, 0.15, 0))
						local bcf, s = bottle:GetBoundingBox()
						local top = (bcf * CFrame.new(0, s.Y / 2, 0)).Position
						bottle.Parent = rig.model
						local host = bottle:FindFirstChildWhichIsA("BasePart", true) :: BasePart?
						for _, d in ipairs(bottle:GetDescendants()) do
							if d:IsA("BasePart") then weldAt(hand, d) end
						end
						if host then
							local tip = Instance.new("Attachment")
							tip.Name = "SparkTip"
							tip.Position = host.CFrame:PointToObjectSpace(top)
							tip.Parent = host
							local sparks = Instance.new("ParticleEmitter")
							sparks.Name = "Sparkler"
							sparks.Color = ColorSequence.new(Color3.fromRGB(255, 220, 120), Color3.fromRGB(255, 255, 255))
							sparks.LightEmission = 1
							sparks.Size = NumberSequence.new(0.12, 0)
							sparks.Lifetime = NumberRange.new(0.25, 0.5)
							sparks.Rate = 90
							sparks.Speed = NumberRange.new(4, 8)
							sparks.SpreadAngle = Vector2.new(70, 70)
							sparks.Acceleration = Vector3.new(0, -14, 0)
							-- lit when she gets there and holds it up
							sparks.Enabled = false
							sparks.Parent = tip
							rig.sparks = sparks
							party.sparklers = (party.sparklers or 0) + 1
						end
						rig.arms = armJoints(rig.model)
					elseif bottle then
						bottle:Destroy()
					end
				end
				table.insert(party.rigs, rig)
				local me = rig
				task.spawn(function()
					if not self:_glide(me, Vector3.new(FLOOR_CENTRE.X, floorY, FLOOR_CENTRE.Z), 12, token, nil) then return end
					if not self:_glide(me, me.target, 12, token, nil) then return end
					self:_turn(me, me.face, 0.5, token)
					me.arrived = true
					me.home = me.pos
					if me.arms then poseArms(me.arms, math.rad(150), 0) end
					if me.sparks then me.sparks.Enabled = true end
				end)
			end
			task.wait(0.6)
		end
		if opened then
			task.wait(1.5)
			if self.doorsHeld then
				self:_doors(false)
				self.doorsHeld = false
			end
		end
		-- and when it is over, everybody back down in the lift
		task.wait(math.max(party.until_ - os.clock(), 0))
		if self.party ~= party or self.dayToken ~= token then return end
		party.ending = true
		self.event:FireAllClients({ kind = "party", on = false })
		for _, rig in ipairs(party.rigs) do
			local me = rig
			task.spawn(function()
				me.arrived = false
				if not self:_glide(me, Vector3.new(FLOOR_CENTRE.X, floorY, FLOOR_CENTRE.Z), 12, token, nil) then return end
				if not self:_glide(me, from, 12, token, nil) then return end
				if me.model.Parent then me.model:Destroy() end
			end)
		end
		task.wait(4)
		if self.party ~= party then return end
		if booth.Parent then booth:Destroy() end
		if party.ball and party.ball.Parent then party.ball:Destroy() end
		self.party = nil
	end)
	return true
end

-- The ball comes down and turns; the DJ nods; the signs go up and down.
function Stunts:_stepParty(dt: number)
	local party = self.party
	if not party or party.ending then return end
	local now = os.clock()
	if party.ball and party.ball.Parent then
		local f = math.clamp((now - (party.ballT0 or now)) / 2.5, 0, 1)
		local y = party.ballTop + (party.ballLow - party.ballTop) * (f * f * (3 - 2 * f))
		party.ballY = y
		party.ball:PivotTo(CFrame.new(party.ballX, y, party.ballZ) * CFrame.Angles(0, now * 0.9, 0)
			* CFrame.new(-(party.ballOffset or Vector3.zero)))
	end
	for i, rig in ipairs(party.rigs) do
		if rig.arrived and rig.model.Parent and rig.home then
			local bob = 0
			if rig.role == "dj" then
				bob = math.abs(math.sin(now * 4.2)) * 0.12
			elseif rig.role == "hype" then
				bob = math.abs(math.sin(now * 5 + i)) * 0.45
			elseif rig.role == "bottle" then
				bob = math.abs(math.sin(now * 3 + i)) * 0.08
			end
			rig.pos = rig.home + Vector3.new(0, bob, 0)
			self:_place(rig)
		end
	end
end

-- ─────────────────────────────────────────────────────────────────────
-- the bell
-- ─────────────────────────────────────────────────────────────────────
function Stunts:_clearAll()
	-- the edit gives you your legs back; the glow up takes its shades off
	if self._clearMemes then pcall(self._clearMemes, self) end
	self.dayToken += 1
	for _, crew in pairs(self.crews) do
		for _, rig in ipairs(crew.rigs) do
			if rig.model.Parent then rig.model:Destroy() end
		end
	end
	table.clear(self.crews)
	table.clear(self.lunches)
	-- the LARP stunts: everything they built is in the folder below
	table.clear(self.flex)
	table.clear(self.followers)
	if self.party then
		self.party = nil
		self.event:FireAllClients({ kind = "party", on = false })
	end
	self.lastBalance = nil
	local f = workspace:FindFirstChild(FOLDER_NAME)
	if f then f:ClearAllChildren() end
	if self.doorsHeld then
		self:_doors(false)
		self.doorsHeld = false
	end
	self.event:FireAllClients({ kind = "clear" })
end

function Stunts:onPhase(phase: string, _payload: any)
	local trading = phase == Config.PHASE.TRADING
	if trading and not self.trading then
		-- a new day: everybody gets their stunt back
		table.clear(self.ledger)
	end
	if self.trading and not trading then
		self:_clearAll()
	end
	self.trading = trading
	self:_refreshAll()
end

function Stunts:_playerLeaving(plr: Player)
	local crew = self.crews[plr.Name]
	if crew then
		for _, rig in ipairs(crew.rigs) do
			if rig.model.Parent then rig.model:Destroy() end
		end
		self.crews[plr.Name] = nil
	end
	local scene = self.lunches[plr.Name]
	if scene then
		if scene.rig and scene.rig.model.Parent then scene.rig.model:Destroy() end
		if scene.lunch and scene.lunch.Parent then scene.lunch:Destroy() end
		self.lunches[plr.Name] = nil
	end
	-- their set, car, bags, course and followers go with them (all carry
	-- BSOwner, swept below); a party they threw goes on without them
	self.flex[plr.Name] = nil
	self.followers[plr.Name] = nil
	local f = workspace:FindFirstChild(FOLDER_NAME)
	if f then
		for _, d in ipairs(f:GetChildren()) do
			if d:GetAttribute("BSOwner") == plr.Name then d:Destroy() end
		end
	end
	if self._memesLeaving then pcall(self._memesLeaving, self, plr) end
	self.lastAsk[plr.Name] = nil
	-- the ledger is NOT cleared: leaving and rejoining is not a second stunt
end

function Stunts:start()
	if self.started then return end
	self.started = true
	-- S1 (2026-10-05): the shared RemoteGuard (rate limit + pcall). The PA
	-- line is validated by _announce; anything but hello/fire is ignored.
	local okG, Guard = pcall(function()
		return require(script.Parent:WaitForChild("RemoteGuard", 5) :: ModuleScript) :: any
	end)
	local function onRequest(plr, req)
		if okG and Guard then
			if not Guard.allow(plr, "StuntRequest") then return end
			if typeof(req) ~= "table" or (req.line ~= nil and Guard.int(req.line, 1, 64) == nil) then return end
		end
		local ok, err = pcall(self._onRequest, self, plr, req)
		if not ok then warn("[Stunts] request failed: " .. tostring(err)) end
	end
	if okG and Guard then Guard.expose("StuntRequest", onRequest) end -- S1: for RemoteFuzz
	self.request.OnServerEvent:Connect(onRequest)
	Players.PlayerRemoving:Connect(function(plr) self:_playerLeaving(plr) end)
	RunService.Heartbeat:Connect(function(dt)
		if not self.trading then return end
		for name, crew in pairs(self.crews) do
			local ok, err = pcall(self._stepCrew, self, crew, dt)
			if not ok then
				warn(("[Stunts] entourage for %s stopped: %s"):format(name, tostring(err)))
				self.crews[name] = nil
			end
		end
		local okF, errF = pcall(self._stepFollowers, self, dt)
		if not okF then
			warn("[Stunts] followers stopped: " .. tostring(errF))
			table.clear(self.followers)
		end
		local okP, errP = pcall(self._stepParty, self, dt)
		if not okP then warn("[Stunts] party step: " .. tostring(errP)) end
		if self._stepMemes then
			local okM, errM = pcall(self._stepMemes, self, dt)
			if not okM then warn("[Stunts] edit / glow up step: " .. tostring(errM)) end
		end
		local okS, errS = pcall(self._stepShows, self)
		if not okS then warn("[Stunts] light show step: " .. tostring(errS)) end
	end)
end

-- ─────────────────────────────────────────────────────────────────────
-- Studio probes (ServerStorage.BS_Debug, key "stunts"). Everything returns
-- a string or a number: BindableFunction deep-copies tables, so a table
-- handed back is a frozen snapshot.
-- ─────────────────────────────────────────────────────────────────────
local function findPlayer(name: string?): Player?
	if typeof(name) == "string" and name ~= "" then
		local p = Players:FindFirstChild(name)
		if p and p:IsA("Player") then return p end
	end
	return Players:GetPlayers()[1]
end

--[[
	Fire a stunt without it being equipped. STUDIO ONLY — guarded on
	IsStudio, not a flag, same as Save:devReset. Using this means a probe
	never has to buy or equip anything, so it never writes to the real
	DataStore.

	The ledger is skipped unless `honourLedger` is true, so the four can be
	staged back to back. A success is still WRITTEN to the ledger, so the
	once-a-day rule is testable with no DataStore write at all:
	    devFire(nil, "CONFETTI_CANNON", nil, true)   -> fired
	    devFire(nil, "CONFETTI_CANNON", nil, true)   -> refused: ALREADY DONE TODAY
]]
function Stunts:devFire(name: string?, id: string, line: any, honourLedger: boolean?): string
	if not RunService:IsStudio() then return "devFire is Studio-only" end
	local plr = findPlayer(name)
	if not plr then return "no player" end
	local ok, why = self:_perform(plr, id, line, honourLedger == true)
	self:refresh(plr)
	return ok and ("fired " .. id .. " for " .. plr.Name) or ("refused: " .. tostring(why))
end

-- Press TIP THE WAITER as `tipper` on `owner`'s lunch.
function Stunts:devTip(tipper: string?, owner: string?): string
	if not RunService:IsStudio() then return "devTip is Studio-only" end
	local who = findPlayer(tipper)
	local o = findPlayer(owner)
	if not who or not o then return "no player" end
	local ok, why = self:_tip(who, o.Name, self.dayToken)
	return ok and "tipped" or ("refused: " .. tostring(why))
end

-- The real client path, from the server side: equipped + ledger + phase.
function Stunts:devRequest(name: string?, line: any): string
	local plr = findPlayer(name)
	if not plr then return "no player" end
	local id = self:_equippedStunt(plr)
	if not id then return "refused: NO STUNT EQUIPPED" end
	local ok, why = self:_perform(plr, id, line, true)
	self:refresh(plr)
	return ok and ("fired " .. id) or ("refused: " .. tostring(why))
end

function Stunts:stageCount(): number
	local f = workspace:FindFirstChild(FOLDER_NAME)
	return f and #f:GetChildren() or 0
end

function Stunts:stageReport(): string
	local f = workspace:FindFirstChild(FOLDER_NAME)
	if not f then return "no folder" end
	local out = {}
	for _, d in ipairs(f:GetChildren()) do
		table.insert(out, d.Name .. "(" .. d.ClassName .. ")")
	end
	return ("%d: %s"):format(#out, table.concat(out, ", "))
end

function Stunts:usedToday(name: string?): string
	local plr = findPlayer(name)
	if not plr then return "no player" end
	return tostring(self.ledger[plr.Name])
end

function Stunts:tipAmount(): number
	return self:_tipAmount()
end

--[[
	Where the entourage is. For each man: flat distance to the player, flat
	distance to his spot on the trail, whether any of his parts can collide,
	and whether the Humanoid is walking him (it must not be). Sample it
	twice a second while the player walks.
]]
function Stunts:entourageReport(name: string?): string
	local plr = findPlayer(name)
	if not plr then return "no player" end
	local crew = self.crews[plr.Name]
	if not crew then return "no entourage" end
	local root = rootOf(plr)
	local out = { ("trail %d pts"):format(#crew.trail) }
	for i, rig in ipairs(crew.rigs) do
		local collide = 0
		for _, d in ipairs(rig.model:GetDescendants()) do
			if d:IsA("BasePart") and (d.CanCollide or d.CanTouch) then collide += 1 end
		end
		local toYou = root and flat(rig.root.Position - root.Position).Magnitude or -1
		local target = alongTrail(crew.trail, crew.trail[#crew.trail], E_FIRST + (i - 1) * E_SPACING)
		table.insert(out, ("#%d you=%.2f spot=%.2f y=%.2f collidable=%d walking=%s anchoredRoot=%s")
			:format(i, toYou, flat(rig.pos - target).Magnitude, rig.root.Position.Y, collide,
				tostring(rig.walking), tostring(rig.root.Anchored)))
	end
	return table.concat(out, " | ")
end

function Stunts:waiterReport(name: string?): string
	local plr = findPlayer(name)
	if not plr then return "no player" end
	local scene = self.lunches[plr.Name]
	if not scene then return "no lunch" end
	local parts = { "state=" .. tostring(scene.state), "station=" .. tostring(scene.station) }
	if scene.rig and scene.stand then
		table.insert(parts, ("toStand=%.2f"):format(flat(scene.rig.root.Position - scene.stand).Magnitude))
	end
	if scene.lunch and scene.plateAt then
		table.insert(parts, ("plateOff=%.3f"):format((scene.lunch:GetPivot().Position - scene.plateAt.Position).Magnitude))
	end
	table.insert(parts, "prompt=" .. tostring(scene.prompt ~= nil))
	table.insert(parts, "tip=" .. Format.money(self:_tipAmount()))
	if scene.tippedBy then table.insert(parts, "tippedBy=" .. scene.tippedBy) end
	return table.concat(parts, " ")
end

function Stunts:describe(): string
	local crews, lunches, flex, followers = 0, 0, 0, 0
	for _ in pairs(self.crews) do crews += 1 end
	for _ in pairs(self.lunches) do lunches += 1 end
	for _ in pairs(self.flex) do flex += 1 end
	for _ in pairs(self.followers) do followers += 1 end
	return ("Stunts: %d crews, %d lunches, %d flex, %d follower crews, party %s, %d on stage, trading=%s")
		:format(crews, lunches, flex, followers, if self.party then "ON" else "off", self:stageCount(), tostring(self.trading))
end

--[[
	EVENTS BATCH (2026-10-02): THE EDIT and THE GLOW UP live in
	Services/StuntsMemes, an extension of this class, handed the helpers this
	file keeps local. Guarded: if it fails, the other stunts still work and
	those two refuse as NO SUCH STUNT would.
]]
do
	local ext = script.Parent:FindFirstChild("StuntsMemes")
	if ext then
		local ok, err = pcall(function()
			local install = require(ext) :: any
			install(Stunts, {
				brick = brick, faceText = faceText, weldAt = weldAt, armJoints = armJoints, poseArms = poseArms,
				num = num, flat = flat, Names = Names, Format = Format, Config = Config, FLEX = FLEX,
			})
		end)
		if not ok then warn("[Stunts] StuntsMemes failed to install: " .. tostring(err)) end
	end
end

-- OCT3 LANE D2: THE BURN lives in Services/StuntsSpectacle (wraps _perform,
-- _clearAll, _playerLeaving and start; adds THE_BURN to STUNT_IDS). Guarded.
do
	local ext = script.Parent:FindFirstChild("StuntsSpectacle")
	if ext then
		local ok, err = pcall(function()
			local install = require(ext) :: any
			install(Stunts, {
				brick = brick, faceText = faceText, weldAt = weldAt, armJoints = armJoints, poseArms = poseArms,
				num = num, flat = flat, Names = Names, Format = Format, Config = Config, FLEX = FLEX,
				STUNT_IDS = STUNT_IDS,
			})
		end)
		if not ok then warn("[Stunts] StuntsSpectacle failed to install: " .. tostring(err)) end
	end
end

-- OCT3 LANE D1: THE SNAP, THE MONEY BELT, THE PUMP live in Services/StuntsFlex
-- (wraps _perform, _clearMemes, _stepMemes, _memesLeaving; adds its ids to
-- STUNT_IDS and its palettes to SHOW_COLOURS). Guarded.
do
	local ext = script.Parent:FindFirstChild("StuntsFlex")
	if ext then
		local ok, err = pcall(function()
			local install = require(ext) :: any
			install(Stunts, {
				brick = brick, faceText = faceText, weldAt = weldAt, armJoints = armJoints, poseArms = poseArms,
				still = still, num = num, flat = flat, Names = Names, Format = Format, Config = Config, FLEX = FLEX,
				STUNT_IDS = STUNT_IDS, SHOW_COLOURS = SHOW_COLOURS, FLOOR_CENTRE = FLOOR_CENTRE,
			})
		end)
		if not ok then warn("[Stunts] StuntsFlex failed to install: " .. tostring(err)) end
	end
end

-- 2026-10-04: the stunts' music (the LARP song, THE GLOW UP's walk-up and
-- aura) lives in Services/StuntsSounds; it wraps _perform LAST. Guarded.
do
	local ext = script.Parent:FindFirstChild("StuntsSounds")
	if ext then
		local ok, err = pcall(function()
			local install = require(ext) :: any
			install(Stunts, { Config = Config })
		end)
		if not ok then warn("[Stunts] StuntsSounds failed to install: " .. tostring(err)) end
	end
end

return Stunts
