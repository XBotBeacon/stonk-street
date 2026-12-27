--!strict
--[[
	Interactables — the toys.

	Nothing in this file may change a price, the Bank, or the outcome of a
	trade. That is not a style preference, it is the Roblox policy line
	(DESIGN.md §10a rule 3): the thing that goes up and down on chance can
	never be bought, and the thing that can be bought never goes up or down.
	The money gun is the best gamepass in the concept precisely BECAUSE it
	does absolutely nothing. The single exception is the shredder's small Heat
	relief, and even that leaves through a handler somebody else installs —
	this service never reaches into the Heat service itself.

	TWO MORE EXCEPTIONS, and they are EVENTS, not toys (2026-09-29, section
	10 at the bottom): SELL ME THIS PEN and THE COFFEE RUN. Fortune rolls
	both as `kind = "cosmetic"` and hands them here, because what they pay
	depends on WHO pressed the prompt and only this file knows that. They
	stay on the right side of the policy line for the reason the line exists:
	neither prompt can be bought. Each one is on the floor only while Fortune
	has rolled the event — chance, which is the side that is allowed to move
	money — and it is gone the moment somebody takes it or the bell goes.
	Their Bank credit, their Heat and their trading lockout all leave through
	handlers Main installs (setPayoutHandler / setSpiteHandler /
	setAwayHandler), exactly like the shredder: this file still never
	requires Bank, Heat or Trade.

	Why these exist at all: BrokeStreet is four people sharing one bank
	account in one room. The trading is the argument; the toys are what the
	argument is made of. A liquidation is only funny if there is a desk to
	flip afterwards, and reading a real headline while sitting on a toilet is
	only funny because the headline is real. So every one of these is
	PHYSICAL — bills that fly and settle, digits that actually climb, a ball
	that actually goes through a hoop — and none of them is a popup.

	Three rules the whole file obeys:

	  * SERVER AUTHORITY. The client sends intent and nothing else. It never
	    asserts where it is standing, never spawns a part on its own account,
	    and never tells us what a number should be. Proximity, cooldown,
	    ownership and phase are all checked here against instances the server
	    can see.

	  * FIND OR BUILD. Half this geometry does not exist yet and a later pass
	    will drop in real models. So every interactable goes through ONE
	    resolver: look in Workspace by the established prefix, then in
	    ServerStorage.PropLibrary, and only then assemble a clearly-placeholder
	    version out of Parts. When the real model lands, it is found first and
	    nothing else in this file changes.

	  * EVERYTHING SPAWNED IS POOLED AND CAPPED. Four players holding the
	    money gun trigger for five minutes must produce exactly the same part
	    count as one player holding it for one second. Caps live in
	    InteractDefs.CAPS and are enforced by RECYCLING the oldest, never by
	    refusing to play the effect — a toy that stops working under load is
	    worse than one that quietly reuses its own confetti.

	───────────────────────────────────────────────────────────────────────
	WIRED BY MAIN AS:

	    local Interactables = require(Services.Interactables)

	    -- Every dep is OPTIONAL and every one is read-only. The service
	    -- degrades to "still fun, just not connected" if one is missing, so
	    -- construct it wherever is convenient after Round exists.
	    local interact = Interactables.new({
	        heat  = heat,     -- optional: only consulted if no heat handler is set
	        round = round,    -- optional: read-only, phase gating only
	    })

	    -- Lane A owns News.luau. The newspaper is a REAL information channel
	    -- and this is what makes it one. fn(count) -> array of headlines,
	    -- newest first; plain strings or {text=}/{headline=}/{body=} tables
	    -- both work. Until this is set the paper prints a static
	    -- "no wire feed" edition and says so.
	    interact:setHeadlineProvider(function(count)
	        return news:recentHeadlines(count)
	    end)

	    -- Lane A owns Heat.luau. The shredder's HEAT_RELIEF is the ONLY
	    -- mechanical effect anything in this file has, and it leaves through
	    -- this handler rather than by this service touching Heat.
	    --   fn(amount: number, whoName: string)
	    -- As wired on the night: Heat's real method is reduce(amount, reason, who).
	    interact:setHeatHandler(function(amount, whoName)
	        heat:reduce(amount, "SHREDDER", whoName)
	    end)

	    -- Lane B owns Save.luau. fn(player, cosmeticId) -> boolean.
	    -- DELIBERATELY LEFT UNWIRED on the first run, so the default
	    -- "everyone owns everything" applies and the money gun, cigar and
	    -- champagne are in everybody's backpack. When real gamepasses and
	    -- persistent Cash exist, wire this and the three tools become
	    -- purchases. Nothing else has to change: the grant already asks.
	    -- interact:setOwnershipCheck(function(player, cosmeticId)
	    --     return save:ownsCosmetic(player, cosmeticId)
	    -- end)

	    -- Optional. Called by whoever broadcasts phase; purely so the toys can
	    -- get out of the way of the run summary.
	    interact:onPhase(phase, payload)

	    -- In the existing RunService.Heartbeat loop, after round:tick(dt):
	    interact:tick(dt)

	    -- SELL ME THIS PEN and THE COFFEE RUN (section 10). Fortune's `land`
	    -- announcement is what sends the pitchman up in the lift and puts the
	    -- tray on the floor; the three handlers are the only way either event
	    -- touches a number.
	    fortune:onEvent(function(payload)
	        interact:onFortune(payload)
	    end)
	    --   fn(amount, reason, whoName) — a Bank CREDIT, always attributed
	    --   to the player it is for, so the run summary can say who earned it
	    interact:setPayoutHandler(function(amount, reason, whoName)
	        bank:credit(amount, reason, whoName)
	    end)
	    --   fn(sourceKey) — a Config.HEAT_SOURCES key, floor-wide
	    interact:setSpiteHandler(function(sourceKey)
	        heat:add(sourceKey, nil)
	    end)
	    --   fn(whoName, seconds, message) — the coffee run's trading lockout.
	    --   seconds <= 0 releases. Trade is what enforces it.
	    interact:setAwayHandler(function(whoName, seconds, message)
	        trade:sendAway(whoName, seconds, message)
	    end)
	    -- The pitchman comes up in the lift. The doors are ArrestStaging's;
	    -- he borrows them SILENTLY, exactly like SetPieces and Stunts (NO
	    -- DING — the ding means an arrest), and an arrest always wins because
	    -- borrowDoors refuses during one. The busy provider keeps him off the
	    -- doors while a SetPieces visitor or the Stunts waiter holds them;
	    -- he still comes out, he just does not touch the doors. Both optional.
	    interact:setDoorHandler(function(open) return arrest:borrowDoors(open) end)
	    interact:setDoorsBusyProvider(function()
	        return (setPieces and setPieces.scene ~= nil) or (stunts and stunts.doorsHeld == true)
	    end)

	No remote wiring is needed: this service claims InteractRequest and
	InteractEffect itself (Remotes.luau already declares both). Section 10
	also FIRES on MarketEvent — the banner remote every event uses — and
	never listens to it.

	Aliases kept deliberately: setHeatReliefHandler == setHeatHandler, and
	both accept (amount, whoName) or (player, amount) — the argument order is
	sniffed — so this service cannot be the reason integration stalls.
	───────────────────────────────────────────────────────────────────────
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")   -- debugTake is Studio-only
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Defs = require(Shared.InteractDefs)
local SpeechBubble = require(Shared:WaitForChild("SpeechBubble")) -- 2026-10-11: the pitchman's line
-- THE RESKIN (2026-10-11): the cigar is chocolate, the bottles are cider
-- (docs/RESKIN_2026-10-11.md). Guarded: a missing module is the old look,
-- never a boot error.
local SafeProps: any = (function()
	local ok, mod = pcall(function() return require(Shared:WaitForChild("SafeProps", 5) :: ModuleScript) end)
	return if ok then mod else nil
end)()
-- 2026-10-04: the owner's ring (Config.SOUND_BANK["ringing-phone"]: its trim
-- and volume, and the SFX group every player's setting controls)
local SoundBank: any = (function()
	local ok, mod = pcall(function() return require(Shared:WaitForChild("SoundBank", 5) :: ModuleScript) end)
	return if ok and mod then mod else nil
end)()
-- integration pass: server poses held visible on every machine (shared/PoseTag)
local PoseTag: any = (function()
	local m = game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("PoseTag", 5)
	local ok, mod = pcall(function() return require(m :: ModuleScript) end)
	return if ok and mod then mod else { mark = function() end }
end)()
-- The pitchman walks through players and stands on the floor (section 10).
local ActorCollision = require(Shared.ActorCollision)
-- The cheque prints a name and a number on itself; both want the same
-- formatting every other surface in the game uses.
local Names = require(Shared.Names)
local Format = require(Shared.Format)
-- 2026-10-11: the vending machine's free snacks are Blender models
-- (PropMesh skins over the physics part); nil = the coloured block
local PropMesh: any = (function()
	local ok, mod = pcall(function() return require(Shared:WaitForChild("PropMesh", 5) :: ModuleScript) end)
	return if ok then mod else nil
end)()
-- OCT6 F4: every Tool a player gets goes through Services/Inventory (the
-- 3-slot hotbar, stacking, HOTBAR FULL). Guarded: without it, the old
-- straight-into-the-Backpack path still works.
local Inventory: any = (function()
	local m = script.Parent:FindFirstChild("Inventory")
	if not m then return nil end
	local ok, mod = pcall(function() return require(m :: ModuleScript) end)
	if not ok then warn("[Interactables] Inventory failed to load: " .. tostring(mod)) end
	return if ok then mod else nil
end)()

local ID = Defs.ID
local FX = Defs.FX
local TUNE = Config.INTERACT

-- TODO(config): Config.INTERACT.CASH_COUNTER has no bundle-size range, so one
-- is chosen here. 240..900 notes at NOTE_VALUE 100 is $24k..$90k a feed, which
-- runs 5.3s to 20s at NOTES_PER_SECOND 45 — long enough to watch, short enough
-- that somebody else gets a turn.
local BUNDLE_MIN_NOTES = 240
local BUNDLE_MAX_NOTES = 900

-- TODO(config): no number for how many pages the newspaper has.
local PAPER_PAGES = 3
-- TODO(config): how often an open newspaper re-pulls the live wire.
local PAPER_REFRESH = 6.0

-- TODO(config): lifetimes for the throwaway props nothing else owns.
local SNACK_LIFETIME = 30
local CORK_LIFETIME = 4
local DOC_LIFETIME = 4

-- ── section 10: the two events that pay out ─────────────────────────────
-- Declared up here, not beside section 10, because _onRequest (above it)
-- has to see them: a top-level local is only an upvalue for functions
-- written AFTER it.
--
-- The kind strings cross the remote. They are the Fortune row ids on
-- purpose, so a request, a tag and a log line all say the same word.
-- They are NOT in InteractDefs.ID, because isKind is built from that table
-- at load and these props only exist while an event is live; _onRequest
-- admits them through EVENT_KIND instead.
--
-- Only the coffee tray crosses the remote now. The pen is in the
-- pitchman's hand and his prompt is built on the SERVER (see _pitchPrompt),
-- so its Triggered arrives here with the player already attached and no
-- request is ever routed for it.
local EVENT = { PEN = "PEN_PITCH", COFFEE = "COFFEE_RUN" }
local EVENT_KIND: { [string]: boolean } = { [EVENT.COFFEE] = true }

--[[
	Prompt copy and reach for the event props. The InteractDefs rule still
	holds — the distance a prompt draws and the distance the server
	validates must be ONE number. The tray gets these written onto it as
	attributes and the client builds its prompt from them
	(Interact.client.luau reads the same five attribute names). The
	pitchman's prompt is built on the server from the same row, so there is
	no second copy anywhere to drift.

	The pen has no hold: it is a race, and a hold turns a race into a test
	of who read the prompt first. The coffee has a short one, because
	volunteering should be something you meant.

	The pen is on E again. It used to be on F because it sat on a desk
	beside three E prompts (flip, phone, "Your PC") and ProximityPrompts are
	OnePerButton. The pitchman stands in open floor instead, on a spot
	chosen by MEASURING the distance to every other E prompt in the room
	(_pitchSpot), so the prompt nearest you when you walk up to him is his.
	His reach is generous (10) because he is a person, not a pen.
]]
local EVENT_PROMPTS = {
	[EVENT.PEN]    = { action = "SELL HIM THE PEN",   object = "THE PITCHMAN", dist = 10, hold = 0,   key = "E" },
	[EVENT.COFFEE] = { action = "SOMEBODY HAS TO GO", object = "THE COFFEE",   dist = 9,  hold = 0.6, key = "E" },
}
local ATTR_PROMPT_ACTION = "BSPromptAction"
local ATTR_PROMPT_OBJECT = "BSPromptObject"
local ATTR_PROMPT_DIST   = "BSPromptDist"
local ATTR_PROMPT_HOLD   = "BSPromptHold"
local ATTR_PROMPT_KEY    = "BSPromptKey"   -- an Enum.KeyCode NAME, e.g. "F"

-- Tuning. Config.PEN is appended by the lead (merge/pen_coffee.md); the
-- fallbacks are the same numbers so an unmerged Config still plays.
-- Config.COFFEE was already in Config (AWAY, BONUS, SPITE).
local PEN_TUNE = (Config :: any).PEN or {}
local COFFEE_TUNE = (Config :: any).COFFEE or {}

local Interactables = {}
Interactables.__index = Interactables

-- ═══════════════════════════════════════════════════════════════════════
-- SMALL PART HELPERS
-- Placeholders are built from these so they all come out consistent: no
-- collisions unless asked for, no shadows on litter, office palette only.
-- ═══════════════════════════════════════════════════════════════════════

local function newPart(name: string, size: Vector3, colour: Color3, parent: Instance?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = colour
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function partsOf(root: Instance): { BasePart }
	local out = {}
	if root:IsA("BasePart") then
		table.insert(out, root)
	end
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") then
			table.insert(out, d)
		end
	end
	return out
end

-- Largest part of a model, by volume. Used as the weld root for a flip and as
-- the sensible thing to hang a prompt on when nothing better is named.
local function biggestPart(root: Instance): BasePart?
	local best, bestVol = nil, -1
	for _, p in ipairs(partsOf(root)) do
		local v = p.Size.X * p.Size.Y * p.Size.Z
		if v > bestVol then best, bestVol = p, v end
	end
	return best
end

local function centreOf(root: Instance): Vector3
	if root:IsA("Model") then
		local ok, cf = pcall(function() return root:GetBoundingBox() end)
		if ok and cf then return cf.Position end
		return root:GetPivot().Position
	elseif root:IsA("BasePart") then
		return root.Position
	end
	return Vector3.zero
end

local function weldTo(root: BasePart, other: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Name = "BS_FlipWeld"
	w.Part0 = root
	w.Part1 = other
	w.Parent = root
end

local function rootPartOf(player: Player): BasePart?
	local char = player.Character
	if not char then return nil end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return nil end
	return char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- ═══════════════════════════════════════════════════════════════════════
-- CONSTRUCTION
-- ═══════════════════════════════════════════════════════════════════════

function Interactables.new(deps: { [string]: any }?)
	local self = setmetatable({}, Interactables)
	local d: { [string]: any } = deps or {}

	self.round = d.round                      -- optional, read-only
	self.heatService = d.heat                 -- optional, only a fallback (see _relieveHeat)
	self.headlineProvider = nil :: ((number) -> any)?
	self.heatRelief = nil :: ((any, any) -> ())?
	self.ownershipCheck = nil :: ((Player, string) -> boolean)?
	-- Robux gifts (Purchases, 2026-10-02): userId -> cosmeticId -> true. A
	-- bottle from A ROUND FOR THE FLOOR (CIDER since 2026-10-07) is yours for
	-- the session even when ownership is enforced.
	self.gifts = {} :: { [number]: { [string]: boolean } }
	self.statsProvider = nil :: ((Player) -> any)?
	self.heatWarned = false
	self.phase = nil :: string?

	self.effect = Remotes.get("InteractEffect")
	self.request = Remotes.get("InteractRequest")

	-- Everything transient this service spawns lives here so the map folder
	-- stays exactly as the geometry pass left it.
	local fxFolder = Workspace:FindFirstChild("BrokeStreet_Interact")
	if not fxFolder then
		fxFolder = Instance.new("Folder")
		fxFolder.Name = "BrokeStreet_Interact"
		fxFolder.Parent = Workspace
	end
	self.fx = fxFolder :: Folder

	-- Placeholders go into the map itself, beside the real props, so the
	-- geometry pass finds them where it expects them.
	local map = Workspace:FindFirstChild("BrokeStreet_Map")
	self.placeholderParent = (map and map:FindFirstChild("Furnishings")) or map or Workspace

	self.report = {} :: { { kind: string, name: string, source: string } }
	self.budgets = {} :: { [number]: { tokens: number, last: number } }
	self.cooldowns = {} :: { [string]: number }

	-- per-feature state
	self.counters = {} :: { any }
	self.seats = {} :: { any }
	self.papers = {} :: { [number]: any }
	self.hoops = {} :: { any }
	self.balls = {} :: { any }   -- HOOP v2 (2026-10-14): always empty now (no physics balls); kept for stats()
	-- the shot (2026-10-11): Player.Name -> os.clock() of the last shot, and
	-- Player.Name -> { os.clock() of each LUCKY make inside LUCK_WINDOW }
	self.hoopShotAt = {} :: { [string]: number }
	-- HOOP v2 (2026-10-14): when each player's "charge" arrived (the server's
	-- clock for the hold), when each last got the slow replay, and the roll
	self.hoopChargeAt = {} :: { [string]: number }
	self.hoopReplayAt = {} :: { [string]: number }
	self.hoopRng = Random.new()
	self.hoopLuckLog = {} :: { [string]: { number } }
	-- HOOP v3 (2026-10-15): the ball LEAVES on a shot. Player.Name -> the
	-- ball that is away (its hotbar slot, the body that threw it, a token so
	-- an old return never lands on a newer shot)
	self.hoopAway = {} :: { [string]: any }
	self.hoopAwayToken = 0
	self._luckHandler = nil :: ((number) -> number?)?
	self.shredders = {} :: { any }
	self.desks = {} :: { any }
	self.vendors = {} :: { any }
	self.snacks = {} :: { any }
	self.corks = {} :: { any }
	self.documents = {} :: { any }
	self.phones = {} :: { any }
	self.bulls = {} :: { any }
	self.firing = {} :: { [number]: any }

	-- section 10: at most one of each event live at a time, and the one
	-- player who is currently out on the coffee run.
	--   pen       the SALE: non-nil only while the pen can still be sold
	--   pitchman  the VISITOR: from the lift until he is back in it, which
	--             outlasts the sale by his walk out
	self.pen = nil :: any
	self.pitchman = nil :: any
	self.pitchToken = 0                              -- bumped to cancel his threads
	self.pitchDoors = false                          -- he is holding the lift doors
	self.doorHandler = nil :: ((boolean) -> boolean)?
	self.doorsBusyProvider = nil :: (() -> boolean)?
	self.coffee = nil :: any
	self.coffeeRunner = nil :: any
	self.eventNoted = {} :: { [string]: boolean }   -- resolver report, once per prop
	self.eventLog = {} :: { [string]: any }         -- last outcome, for eventState()
	self.payoutHandler = nil :: ((number, string, string) -> ())?
	self.spiteHandler = nil :: ((string) -> ())?
	self.awayHandler = nil :: ((string, number, string) -> ())?
	self.alert = Remotes.get("MarketEvent")         -- the banner every event uses
	self.liftMid = nil :: Vector3?

	-- money gun ledger: a ring the same size as the client's bill pool, so
	-- "how many bills exist" has exactly one answer on both sides
	self.billRing = table.create(Defs.CAPS.BILLS, 0)
	self.billHead = 0
	self.billPeak = 0
	self.billSampleAt = 0

	self.toolTemplates = {} :: { [string]: Tool }

	self:_resolveWorld()
	self:_buildTools()

	-- PUTT (2026-10-15): the putting green at its owner's desk (Services/Putt).
	-- Guarded: if it fails, every toy above still works.
	self.putt = nil :: any
	do
		local okP, PuttMod = pcall(function()
			return require(script.Parent:WaitForChild("Putt", 5) :: ModuleScript) :: any
		end)
		if okP and PuttMod then
			local okN, made = pcall(PuttMod.new, self)
			if okN then self.putt = made else warn("[Interactables] Putt failed to start: " .. tostring(made)) end
		end
	end

	-- MINI GOLF (2026-10-16): THE BACK NINE (Services/Golf; it builds the
	-- course at boot through Services/GolfCourseBuild). Guarded like PUTT.
	self.golf = nil :: any
	do
		local okG, GolfMod = pcall(function()
			return require(script.Parent:WaitForChild("Golf", 5) :: ModuleScript) :: any
		end)
		if okG and GolfMod then
			local okN, made = pcall(GolfMod.new, self)
			if okN then self.golf = made else warn("[Interactables] Golf failed to start: " .. tostring(made)) end
		elseif not okG then
			warn("[Interactables] Golf failed to load: " .. tostring(GolfMod))
		end
	end

	-- S1 (2026-10-05): the shared RemoteGuard rate limit in front of this
	-- service's own _spend budget
	local okG, Guard = pcall(function()
		return require(script.Parent:WaitForChild("RemoteGuard", 5) :: ModuleScript) :: any
	end)
	local function onRequest(plr, req)
		if okG and Guard and not Guard.allow(plr, "InteractRequest") then return end
		local ok, err = pcall(function()
			self:_onRequest(plr, req)
		end)
		if not ok then
			warn("[Interactables] request failed: " .. tostring(err))
		end
	end
	if okG and Guard then Guard.expose("InteractRequest", onRequest) end -- S1: for RemoteFuzz
	self.request.OnServerEvent:Connect(onRequest)

	Players.PlayerAdded:Connect(function(plr) self:_onPlayerAdded(plr) end)
	Players.PlayerRemoving:Connect(function(plr) self:_onPlayerRemoving(plr) end)
	for _, plr in ipairs(Players:GetPlayers()) do
		task.spawn(function() self:_onPlayerAdded(plr) end)
	end

	self:_printReport()
	return self
end

-- ── injection points (see WIRED BY MAIN AS) ────────────────────────────

function Interactables:setHeadlineProvider(fn: (number) -> any)
	self.headlineProvider = fn
	-- anybody already sitting gets the live wire on their next refresh
	print("[Interactables] headline provider wired — the newspaper is live")
end

--[[
	The shredder's Heat relief is the one mechanical effect in this file, and
	it leaves through here. Two names and two argument orders are accepted on
	purpose: Lane A's Heat service and this lane were written in parallel and
	a mismatched signature is a silly way to lose a feature overnight.
	  setHeatHandler(fn)        -- preferred, fn(amount, whoName)
	  setHeatReliefHandler(fn)  -- alias, fn(player, amount) also accepted
]]
function Interactables:setHeatHandler(fn: (any, any) -> ())
	self.heatRelief = fn
end

function Interactables:setHeatReliefHandler(fn: (any, any) -> ())
	self.heatRelief = fn
end

function Interactables:setOwnershipCheck(fn: (Player, string) -> boolean)
	self.ownershipCheck = fn
end

--[[
	Optional. `fn(player) -> { bestBank = n, ... }`.

	Only the oversized cheque uses this, and only to print a number on
	itself. Registered rather than required, like every other join: this
	service must not know that a Save exists, and if nobody wires it the
	cheque prints $0 instead of breaking.
]]
function Interactables:setStatsProvider(fn: (Player) -> any)
	self.statsProvider = fn
end

--[[
	Section 10's three ways out. Each is one-way and optional: with none of
	them wired the pen and the coffee still appear, still race, still say
	who won — they just move nothing, and say so once in the log.
	  setPayoutHandler(fn(amount, reason, whoName))   Bank credit
	  setSpiteHandler(fn(sourceKey))                  Heat, by HEAT_SOURCES key
	  setAwayHandler(fn(whoName, seconds, message))   trading lockout
]]
function Interactables:setPayoutHandler(fn: (number, string, string) -> ())
	self.payoutHandler = fn
end

function Interactables:setSpiteHandler(fn: (string) -> ())
	self.spiteHandler = fn
end

function Interactables:setAwayHandler(fn: (string, number, string) -> ())
	self.awayHandler = fn
end

--[[
	The pitchman's lift doors. Same contract SetPieces and Stunts take:
	fn(open) -> boolean, Main hands in ArrestStaging:borrowDoors, which is
	SILENT (no ding — the ding means an arrest) and refuses while an arrest
	is running. The busy provider says whether somebody else (a SetPieces
	visitor, the Stunts waiter) is using them right now. Both optional:
	without them he steps out of closed doors, which is odd but harmless.
]]
function Interactables:setDoorHandler(fn: (boolean) -> boolean)
	self.doorHandler = fn
end

function Interactables:setDoorsBusyProvider(fn: () -> boolean)
	self.doorsBusyProvider = fn
end

-- True while the pitchman holds the lift doors, for anyone else's busy check.
function Interactables:liftBusy(): boolean
	return self.pitchDoors == true
end

--[[
	Optional. Whoever owns phase broadcasting may call this. The toys use it
	to get out of the way of the run summary; the two events in section 10
	use it to leave at the bell — the only place in this file where a phase
	decides anything about money, and all it decides is "not any more".
]]
function Interactables:onPhase(phase: string, _payload: any?)
	self.phase = phase
	-- HOOP v3 (2026-10-15): the streak board's BEST is today's
	if phase == Config.PHASE.PREP then
		for _, hoop in ipairs(self.hoops) do
			hoop.best, hoop.bestWho = 0, ""
			if hoop.board then
				hoop.board:SetAttribute("BSStreakBest", 0)
				hoop.board:SetAttribute("BSStreakBestWho", "")
			end
		end
	end
	-- The closing bell, and every other way out of TRADING. The pitchman,
	-- the tray and the coffee lockout never survive into the shop, and a
	-- second day re-arms from nothing because onFortune builds everything
	-- fresh.
	if phase ~= Config.PHASE.TRADING then
		self:_eventTeardown()
	end
	-- PUTT (2026-10-15): a new day, every desk's putting streak starts again
	if self.putt then self.putt:onPhase(phase) end
	-- MINI GOLF (2026-10-16): PREP resets today's board; COLLAPSE closes the course
	if self.golf then self.golf:onPhase(phase) end
	-- Both terminal phases, not just the losing one: a desk flipped on the
	-- last day would otherwise still be on its side in the lobby.
	if phase == Config.PHASE.COLLAPSE or phase == Config.PHASE.CASHOUT then
		for userId in pairs(self.papers) do
			self:_closePaper(userId)
		end
		for _, d in ipairs(self.desks) do
			if d.flipped then self:_restoreDesk(d) end
		end
		self.firing = {}
	end
end

-- ═══════════════════════════════════════════════════════════════════════
-- FIND OR BUILD — the ONE resolver.
--
-- Order is always: the real thing already placed in the world, then the
-- imported template in ServerStorage.PropLibrary, then a placeholder made of
-- Parts. The later geometry pass only has to place a correctly-named model
-- and this function stops building the placeholder. Nothing else changes.
--
-- spec = {
--   kind    : InteractDefs.ID.*       which interactable this is
--   name    : "CSH_CashCounter"       the name this file thinks in
--   aliases : { string }?             other names the SAME thing may be under
--   all     : boolean?                resolve every match, not just the first
--   pivot   : CFrame?                 where a placeholder (or a clone) goes
--   parent  : Instance?               where a placeholder goes
--   build   : (Model) -> ()           assemble the placeholder's parts
--   fresh   : boolean?                skip step 1 — a per-event prop (the
--                                     pen, the tray) is never "already
--                                     placed"; each land wants its own copy
--   quiet   : boolean?                do not add a line to the report; an
--                                     event prop is resolved many times a
--                                     session and only the first says where
--                                     it came from
-- }
--
-- ALIASES exist because the art does not arrive named after the code. The
-- owner uploaded a humidor as `CGR_CigarBox` and five bottles as
-- `DRK_Bottle_1..5`; this file had been hunting for `CGR_Cigar` and
-- `CHM_Champagne` and building Parts when it found neither. Renaming her
-- models would work exactly once — the next import would arrive named
-- whatever the next import is named. So the mapping lives HERE, next to the
-- lookup, and an alias is tried in order after the canonical name. First hit
-- wins, so a hand-placed `CHM_Champagne` still beats the library.
-- returns { { model = Instance, placeholder = boolean }, ... }
-- ═══════════════════════════════════════════════════════════════════════

-- Every ServerStorage folder that may hold imported art, in the order they
-- are searched. Props_Drinks is the owner's own upload folder and is kept
-- separate from PropLibrary on purpose: she adds to it directly from Studio
-- and nothing in here may reorganise it.
local PROP_LIBRARIES = { "PropLibrary", "Props_Drinks" }

function Interactables:_findOrBuild(spec: { [string]: any }): { { model: Instance, placeholder: boolean } }
	local out = {}

	-- the canonical name first, then any alias, so a hand-placed instance
	-- under the name this file thinks in always wins
	local wanted: { string } = { spec.name }
	for _, a in ipairs(spec.aliases or {}) do table.insert(wanted, a) end

	-- 1. already in the world (never, for a per-event prop: see `fresh`)
	local searchRoot = Workspace:FindFirstChild("BrokeStreet_Map") or Workspace
	local found: { Instance } = {}
	local foundAs = spec.name
	for _, want in ipairs(spec.fresh and {} or wanted) do
		for _, d in ipairs(searchRoot:GetDescendants()) do
			if d.Name == want and (d:IsA("Model") or d:IsA("BasePart")) then
				table.insert(found, d)
				if not spec.all then break end
			end
		end
		if #found > 0 then foundAs = want break end
	end
	if #found > 0 then
		for _, inst in ipairs(found) do
			table.insert(out, { model = inst, placeholder = false })
		end
		self:_noteSpec(spec, ("found in world as %s (%d)"):format(foundAs, #found))
		return out
	end

	-- 2. the imported template libraries
	local tmpl, tmplFrom = nil, ""
	for _, libName in ipairs(PROP_LIBRARIES) do
		local lib = ServerStorage:FindFirstChild(libName)
		if lib then
			for _, want in ipairs(wanted) do
				local c = lib:FindFirstChild(want)
				if c then
					tmpl, tmplFrom = c, libName .. "." .. want
					break
				end
			end
		end
		if tmpl then break end
	end
	if tmpl and spec.pivot then
		local clone = tmpl:Clone()
		-- ASSETS.md: leave PrimaryPart nil and set WorldPivot to the bottom
		-- centre by hand. WorldPivot is slaved to PrimaryPart when one is set,
		-- and the imported MeshParts carry a baked -90 X rotation, so PivotTo
		-- would snap the whole model to that rotation and lay it on its back.
		if clone:IsA("Model") then
			clone.PrimaryPart = nil
			clone.Parent = spec.parent or self.placeholderParent
			local cf, size = clone:GetBoundingBox()
			clone.WorldPivot = CFrame.new(cf.X, cf.Y - size.Y / 2, cf.Z)
		else
			clone.Parent = spec.parent or self.placeholderParent
		end
		clone:PivotTo(spec.pivot)
		clone.Name = spec.name   -- the rest of this file thinks in canonical names
		self:_noteSpec(spec, "cloned from ServerStorage." .. tmplFrom)
		table.insert(out, { model = clone, placeholder = false })
		return out
	end

	-- 3. placeholder. Clearly a stand-in, correctly named and correctly
	-- scaled, so the feature works tonight and the swap is trivial later.
	if not spec.build then
		self:_noteSpec(spec, "MISSING — no prop and no placeholder builder")
		return out
	end
	local model = Instance.new("Model")
	model.Name = spec.name
	model:SetAttribute("BSPlaceholderProp", true)
	model.Parent = spec.parent or self.placeholderParent
	spec.build(model)
	-- The placeholder's parts are authored around the origin, so pin the pivot
	-- there rather than letting it default to the bounding-box centre.
	model.WorldPivot = CFrame.new()
	if spec.pivot then
		model:PivotTo(spec.pivot)
	end
	self:_noteSpec(spec, "PLACEHOLDER built from Parts")
	table.insert(out, { model = model, placeholder = true })
	return out
end

function Interactables:_note(kind: string, name: string, source: string)
	table.insert(self.report, { kind = kind, name = name, source = source })
end

-- The resolver's own note. Also leaves the answer on the spec, so a caller
-- that asked quietly can still say in its own log line where a prop came from.
function Interactables:_noteSpec(spec: { [string]: any }, source: string)
	spec.resolvedFrom = source
	if not spec.quiet then
		self:_note(spec.kind, spec.name, source)
	end
end

function Interactables:_printReport()
	print("[Interactables] ── prop resolution ──────────────────────────")
	local placeholders = 0
	for _, r in ipairs(self.report) do
		if r.source:find("PLACEHOLDER") then placeholders += 1 end
		print(("[Interactables]   %-13s %-20s %s"):format(r.kind, r.name, r.source))
	end
	print(("[Interactables] %d entries, %d fell back to placeholders")
		:format(#self.report, placeholders))
end

-- Mark an instance as an interactable. The client never looks props up by
-- name — it only ever reacts to this tag, which is what makes find-or-build
-- invisible to it.
function Interactables:_tag(inst: Instance, kind: string, slot: number, promptPart: BasePart?, placeholder: boolean)
	inst:SetAttribute(Defs.ATTR_KIND, kind)
	inst:SetAttribute(Defs.ATTR_SLOT, slot)
	inst:SetAttribute(Defs.ATTR_PLACEHOLDER, placeholder)
	if promptPart then
		inst:SetAttribute(Defs.ATTR_PROMPT_PART, promptPart.Name)
	end
	CollectionService:AddTag(inst, Defs.TAG)
end

-- ═══════════════════════════════════════════════════════════════════════
-- WORLD RESOLUTION
-- ═══════════════════════════════════════════════════════════════════════

function Interactables:_resolveWorld()
	self:_setupCashCounters()
	self:_setupBathroom()
	self:_setupHoop()
	self:_setupShredders()
	self:_setupDesks()
	self:_setupVending()
	self:_setupPhones()
	self:_setupBull()
	self:_findLift()
end

-- ── 2. CASH COUNTING MACHINE ───────────────────────────────────────────
-- "Make the money in the money machine actually count." It does. The digits
-- climb at NOTES_PER_SECOND, the hopper stack visibly drains into the output
-- tray, and the number on the display is the true running total of every
-- note it has counted this session. A machine that fakes the number is only
-- funny once.
function Interactables:_setupCashCounters()
	local results = self:_findOrBuild({
		kind = ID.CASH_COUNTER,
		name = "CSH_CashCounter",
		all = true,
		-- the bank / cash-out room is the north-west room, x -55..-26, z 14..48
		pivot = CFrame.new(-40, 3.3, 34.3),
		build = function(model)
			local body = newPart("CSH_Body", Vector3.new(3.15, 1.53, 2.45), Defs.COLOR.beige, model)
			body.CFrame = CFrame.new(0, 0.77, 0)
			local hopper = newPart("CSH_Hopper", Vector3.new(2.23, 0.63, 0.93), Defs.COLOR.beige_dark, model)
			hopper.CFrame = CFrame.new(0.2, 1.6, 0.87)
			local bills = newPart("CSH_Bills", Vector3.new(1.79, 0.67, 0.98), Defs.COLOR.money_green, model)
			bills.CFrame = CFrame.new(0.2, 1.7, 0.93)
			local tray = newPart("CSH_Tray", Vector3.new(1.76, 0.05, 1.30), Defs.COLOR.metal, model)
			tray.CFrame = CFrame.new(0.6, 0.6, -0.55)
			local outBills = newPart("CSH_OutBills", Vector3.new(1.70, 0.35, 0.98), Defs.COLOR.money_green, model)
			outBills.CFrame = CFrame.new(0.6, 0.78, -0.55)
			-- the flat readout face. Its own Part, per ASSETS.md rule 7.
			local disp = newPart("CSH_Display", Vector3.new(0.85, 0.31, 0.05), Defs.COLOR.darker, model)
			disp.CFrame = CFrame.new(-0.94, 1.39, -0.51) * CFrame.Angles(0, math.rad(180), 0)
		end,
	})

	for i, r in ipairs(results) do
		local model = r.model
		local body = (model:FindFirstChild("CSH_Body", true) :: BasePart?) or biggestPart(model)
		if not body then continue end
		local counter = {
			slot = i,
			model = model,
			body = body,
			hopper = model:FindFirstChild("CSH_Hopper") :: BasePart?,
			total = 0,
			counting = false,
			notes = 0,
			counted = 0,
			by = nil :: Player?,
		}
		-- attributes rather than a sync remote: they replicate on their own
		-- and a late joiner reads the right number without anybody asking.
		model:SetAttribute("BSCountTotal", 0)
		model:SetAttribute("BSCounting", false)
		self:_tag(model, ID.CASH_COUNTER, i, counter.hopper or body, r.placeholder)
		table.insert(self.counters, counter)
	end
end

-- ── 3. NEWSPAPER ON THE TOILET ─────────────────────────────────────────
-- Sit down, raise the paper, read the LIVE wire. This is the only reason the
-- gag works: it is a genuine information channel, so somebody really will
-- trade off the loo, and everybody will hear about it afterwards.
function Interactables:_setupBathroom()
	-- The toilets are child Models named "Toilet" inside BTH_BathroomSet, so
	-- the resolver hunts the SEAT PART, which carries the BTH_ prefix, and
	-- works back up to its model.
	local results = self:_findOrBuild({
		kind = ID.NEWSPAPER,
		name = "BTH_ToiletSeat",
		all = true,
		-- the bathroom is the north-east room, x 26..55, z 14..48
		pivot = CFrame.new(31.5, 1.1, 44.7),
		build = function(model)
			local bowl = newPart("BTH_ToiletBowl", Vector3.new(1.38, 0.70, 2.19), Defs.COLOR.white, model)
			bowl.CFrame = CFrame.new(0, 0.35, 0)
			bowl.CanCollide = true
			local seat = newPart("BTH_ToiletSeat", Vector3.new(1.43, 0.11, 2.19), Defs.COLOR.white, model)
			seat.CFrame = CFrame.new(0, 0.75, 0)
			local cistern = newPart("BTH_ToiletCistern", Vector3.new(1.70, 1.44, 0.60), Defs.COLOR.white, model)
			cistern.CFrame = CFrame.new(0, 1.35, 1.36)
			cistern.CanCollide = true
		end,
	})

	for i, r in ipairs(results) do
		local seatMesh = r.model
		if not seatMesh:IsA("BasePart") then
			seatMesh = seatMesh:FindFirstChild("BTH_ToiletSeat", true) :: any
		end
		if not seatMesh or not seatMesh:IsA("BasePart") then continue end
		local toilet = seatMesh.Parent
		if not toilet then continue end

		-- Which way does it face? The cistern is the back, always. That is
		-- more reliable than guessing from the room, and it survives the
		-- geometry pass moving a stall.
		local cistern = toilet:FindFirstChild("BTH_ToiletCistern") :: BasePart?
		local facing = Vector3.new(0, 0, -1)
		if cistern then
			local v = seatMesh.Position - cistern.Position
			v = Vector3.new(v.X, 0, v.Z)
			if v.Magnitude > 0.05 then facing = v.Unit end
		end

		local existing = toilet:FindFirstChild("BTH_ToiletSit")
		if existing then existing:Destroy() end

		local seat = Instance.new("Seat")
		seat.Name = "BTH_ToiletSit"
		seat.Size = Vector3.new(1.40, 0.30, 1.80)
		seat.Transparency = 1
		seat.CanCollide = false
		seat.CanQuery = false
		seat.Anchored = true
		local top = seatMesh.Position.Y + seatMesh.Size.Y / 2
		local p = Vector3.new(seatMesh.Position.X, top + 0.16, seatMesh.Position.Z)
		seat.CFrame = CFrame.lookAt(p, p + facing)
		seat.Parent = toilet

		local rec = { slot = i, seat = seat, toilet = toilet }
		table.insert(self.seats, rec)
		self:_tag(toilet, ID.NEWSPAPER, i, seat, r.placeholder)

		seat:GetPropertyChangedSignal("Occupant"):Connect(function()
			self:_onToiletOccupant(rec)
		end)
	end
end

-- ── 4. BASKETBALL HOOP ─────────────────────────────────────────────────
--[[
	Before anything else: OPEN THE HOOP.

	`BBH_Rim` and `BBH_Net` are MeshParts imported with CollisionFidelity
	Default, which builds a convex hull. A torus hulls to a solid disc and a
	net hulls to a solid cone, so out of the box the hoop is CAPPED — a ball
	thrown perfectly through the middle bounces off an invisible lid and the
	feature can never work. This was caught by throwing one straight up from
	directly under the rim and watching it land 30 studs away.

	Raising the mesh's CollisionFidelity would fix it, but PreciseConvexDecomposition
	on a torus is an expensive collider for something a ball touches constantly.
	Instead the rim's own collision is turned off and replaced by a ring of
	eight small invisible blocks around the circumference: the ball still
	rattles off the ring like a real one, and the middle is genuinely open.
	Eight is enough because the gap between their centres (0.65 studs) is
	smaller than the ball (0.84), so nothing can squeeze through sideways.

	The decorative BBH_Ball hangs 3.3 studs out in front of the rim, directly
	in the shooting line, so it stops colliding too — it is a prompt anchor
	and a piece of dressing, not an obstacle.
]]
local RIM_COLLIDERS = 8

function Interactables:_openHoop(model: Instance, rim: BasePart)
	local net = model:FindFirstChild("BBH_Net", true)
	if net and net:IsA("BasePart") then net.CanCollide = false end
	for _, name in ipairs({ "BBH_Ball", "BBH_BallSeams", "BBH_RimLugs" }) do
		local p = model:FindFirstChild(name, true)
		if p and p:IsA("BasePart") then p.CanCollide = false end
	end
	rim.CanCollide = false

	if rim:FindFirstChild("BBH_RimCollider_1") then return end

	-- Which way is the ring's axle? Not assumed — the imported meshes carry
	-- baked rotations (ISSUES.md), so it is read off the part: the THINNEST
	-- local axis is the one through the hoop, and the other two span the ring.
	local s = rim.Size
	local axis, uA, uB, thickness
	if s.Y <= s.X and s.Y <= s.Z then
		axis, uA, uB, thickness = "Y", Vector3.xAxis, Vector3.zAxis, s.Y
	elseif s.X <= s.Y and s.X <= s.Z then
		axis, uA, uB, thickness = "X", Vector3.yAxis, Vector3.zAxis, s.X
	else
		axis, uA, uB, thickness = "Z", Vector3.xAxis, Vector3.yAxis, s.Z
	end
	local spanA = (axis == "X") and s.Y or s.X
	local spanB = (axis == "Z") and s.Y or s.Z
	local radius = math.max(spanA, spanB) / 2 - 0.045

	for i = 1, RIM_COLLIDERS do
		local a = (i - 1) / RIM_COLLIDERS * math.pi * 2
		local offset = uA * (math.cos(a) * radius) + uB * (math.sin(a) * radius)
		local c = Instance.new("Part")
		c.Name = "BBH_RimCollider_" .. i
		c.Size = Vector3.new(0.15, 0.15, 0.15) + (Vector3.one - uA - uB) * (thickness - 0.15)
		c.Transparency = 1
		c.Anchored = true
		c.CanCollide = true
		c.CanQuery = false
		c.CanTouch = false
		c.CastShadow = false
		c.CustomPhysicalProperties = PhysicalProperties.new(1, 0.3, 0.45, 1, 1)
		c.CFrame = rim.CFrame * CFrame.new(offset)
		c.Parent = rim
	end
end

function Interactables:_setupHoop()
	-- HOOP v2 (2026-10-14): no physics ball any more, so no BSServerGravity
	-- attribute either (the dotted arc that read it is gone).
	local results = self:_findOrBuild({
		kind = ID.HOOP,
		name = "BBH_BasketballHoop",
		all = true,
		pivot = CFrame.new(54.3, 5.6, -36.0),
		build = function(model)
			local board = newPart("BBH_Board", Vector3.new(0.18, 2.95, 5.00), Defs.COLOR.white, model)
			board.CFrame = CFrame.new(0.68, 2.5, 0)
			board.CanCollide = true
			local rim = newPart("BBH_Rim", Vector3.new(1.80, 0.18, 1.80), Defs.COLOR.orange, model)
			rim.CFrame = CFrame.new(-0.48, 1.5, 0)
			local ball = newPart("BBH_Ball", Vector3.new(Defs.SIZE.BALL, Defs.SIZE.BALL, Defs.SIZE.BALL), Defs.COLOR.orange, model)
			ball.Shape = Enum.PartType.Ball
			ball.CFrame = CFrame.new(0.3, 0.95, 2.7)
		end,
	})

	for i, r in ipairs(results) do
		local model = r.model
		local rim = model:FindFirstChild("BBH_Rim", true) :: BasePart?
		local board = model:FindFirstChild("BBH_Board", true) :: BasePart?
		local ballMesh = model:FindFirstChild("BBH_Ball", true) :: BasePart?
		if not rim then
			warn("[Interactables] hoop " .. i .. " has no BBH_Rim — scoring disabled")
			continue
		end
		self:_openHoop(model, rim)

		-- The board is behind the rim, so "out from the wall" is rim -> away
		-- from board. Used to place the streak board and to aim the ball.
		local outward = Vector3.new(0, 0, -1)
		if board then
			local v = rim.Position - board.Position
			v = Vector3.new(v.X, 0, v.Z)
			if v.Magnitude > 0.05 then outward = v.Unit end
		end

		-- The streak board is a batch-11 mesh (BBH_StreakBoard) when the
		-- PropLibrary has it, else the Parts placeholder. Mount it on the same wall plane as the backboard, one board-width
		-- along the wall, a little above the rim: readable from the shooting
		-- spot without standing in front of the hoop.
		local mount = board or rim
		local along = outward:Cross(Vector3.yAxis).Unit
		local basePos = Vector3.new(mount.Position.X, rim.Position.Y + 2.2, mount.Position.Z)
			+ outward * 0.2
			+ along * 6.5
		local boardPivot = CFrame.lookAt(basePos, basePos + outward)
		-- The batch-11 mesh is pivoted at its bottom (the importer's rule) and
		-- its screen centre is 1.65 above that; the Parts board was pivoted at
		-- its centre. Drop the pivot so the screen lands where the board did.
		-- (a direct lookup: findImported is declared further down this file)
		local meshBoard = false
		for _, libName in ipairs(PROP_LIBRARIES) do
			local lib = ServerStorage:FindFirstChild(libName)
			if lib and lib:FindFirstChild("BBH_StreakBoard") then meshBoard = true end
		end
		if meshBoard then boardPivot = boardPivot * CFrame.new(0, -1.65, 0) end
		local boardRes = self:_findOrBuild({
			kind = ID.HOOP,
			name = "BBH_StreakBoard",
			pivot = boardPivot,
			build = function(model2)
				local back = newPart("BBH_StreakBack", Defs.SIZE.STREAK_BOARD, Defs.COLOR.darker, model2)
				back.CFrame = CFrame.new(0, 0, 0)
				local face = newPart("BBH_StreakFace",
					Vector3.new(Defs.SIZE.STREAK_BOARD.X - 0.4, Defs.SIZE.STREAK_BOARD.Y - 0.4, 0.06),
					Defs.COLOR.darker, model2)
				face.CFrame = CFrame.new(0, 0, -Defs.SIZE.STREAK_BOARD.Z / 2 - 0.03)
			end,
		})

		-- the mesh board's screen gets an invisible face for the client's
		-- SurfaceGui (Interact.client buildStreakBoard looks for this name),
		-- just in front of the screen and facing out into the room
		local bm = boardRes[1] and boardRes[1].model
		if bm and not boardRes[1].placeholder and not bm:FindFirstChild("BBH_StreakFace", true) then
			local screen = bm:FindFirstChild("BBH_StreakScreen", true) :: BasePart?
			if screen then
				local f = Instance.new("Part")
				f.Name = "BBH_StreakFace"
				-- its extent along the wall and up it, in WORLD terms: an imported
				-- MeshPart's own axes are whatever the importer baked in
				local along = outward:Cross(Vector3.yAxis).Unit
				local function extent(dir: Vector3): number
					local d = screen.CFrame:VectorToObjectSpace(dir)
					return math.abs(d.X) * screen.Size.X + math.abs(d.Y) * screen.Size.Y + math.abs(d.Z) * screen.Size.Z
				end
				f.Size = Vector3.new(extent(along), extent(Vector3.yAxis), 0.02)
				f.CFrame = CFrame.lookAt(screen.Position, screen.Position + outward) * CFrame.new(0, 0, -0.03)
				f.Anchored = true
				f.CanCollide = false
				f.CanQuery = false
				f.CanTouch = false
				f.Transparency = 1
				f.Parent = bm
			end
		end

		-- HOOP v2 (2026-10-15): the ring and the board as they really are, for
		-- the scripted arc (Defs.hoopArc opts ring / tube / board): the ring's
		-- centre-line radius and tube from the rim's own size (its thinnest
		-- axis is the axle, as _openHoop reads it), and how far behind the rim's
		-- centre the nearest board face is. Measured on BBH_*: 0.81 / 0.09 / 0.98.
		local rs = rim.Size
		local thin = math.min(rs.X, rs.Y, rs.Z)
		local wide = math.max(rs.X, rs.Y, rs.Z)
		local shape = { ring = wide / 2 - thin / 2, tube = thin / 2, board = nil :: number? }
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") and (d.Name == "BBH_Board" or d.Name == "BBH_BoardTrim" or d.Name == "BBH_InnerSquare") then
				local back = -outward
				local c = (d.Position - rim.Position):Dot(back)
				local lv = d.CFrame:VectorToObjectSpace(back)
				local e = (math.abs(lv.X) * d.Size.X + math.abs(lv.Y) * d.Size.Y + math.abs(lv.Z) * d.Size.Z) / 2
				local face = c - e
				if face > shape.ring and (shape.board == nil or face < shape.board) then shape.board = face end
			end
		end

		local seams = model:FindFirstChild("BBH_BallSeams", true)
		local hoop = {
			slot = i,
			model = model,
			rim = rim,
			outward = outward,
			shape = shape,
			streak = 0,
			best = 0,
			who = "",
			bestWho = "",                 -- HOOP v3 (2026-10-15): who set today's best
			lastScoreAt = 0,
			board = boardRes[1] and boardRes[1].model or nil,
			ballTemplate = ballMesh,
			-- HOOP v3 (2026-10-15): the ball's black seams are their own mesh;
			-- without them the ball in the hand was a plain orange sphere
			seamsTemplate = if seams and seams:IsA("BasePart") then seams else nil,
		}
		if i == 1 then self:_publishHoopBall(hoop) end
		if hoop.board then
			hoop.board:SetAttribute("BSStreak", 0)
			hoop.board:SetAttribute("BSStreakBest", 0)
			hoop.board:SetAttribute("BSStreakWho", "")
			hoop.board:SetAttribute("BSStreakBestWho", "") -- HOOP v3 (2026-10-15): the board's live lines
			hoop.board:SetAttribute("BSLastShot", "")
			hoop.board:SetAttribute("BSLastWho", "")
			self:_tag(hoop.board, ID.HOOP_BOARD, i, nil, boardRes[1].placeholder)
		end

		-- "TAKE A BALL" hangs on the ball already resting by the hoop.
		self:_tag(model, ID.HOOP, i, ballMesh or rim, r.placeholder)
		table.insert(self.hoops, hoop)
	end
end

-- ── 5. PAPER SHREDDER ──────────────────────────────────────────────────
function Interactables:_setupShredders()
	local results = self:_findOrBuild({
		kind = ID.SHREDDER,
		name = "SHR_Shredder",
		all = true,
		pivot = CFrame.new(-33.5, 0, -17.0),
		build = function(model)
			local bin = newPart("SHR_Bin", Vector3.new(2.31, 2.27, 1.63), Defs.COLOR.dark, model)
			bin.CFrame = CFrame.new(0, 1.15, 0)
			bin.CanCollide = true
			local head = newPart("SHR_Head", Vector3.new(2.44, 0.50, 1.78), Defs.COLOR.darker, model)
			head.CFrame = CFrame.new(0, 2.55, 0)
			local throat = newPart("SHR_Throat", Vector3.new(1.71, 0.26, 0.19), Defs.COLOR.darker, model)
			throat.CFrame = CFrame.new(0, 2.8, 0)
		end,
	})

	for i, r in ipairs(results) do
		local model = r.model
		local throat = model:FindFirstChild("SHR_Throat", true) :: BasePart?
		local head = model:FindFirstChild("SHR_Head", true) :: BasePart?
		local anchor = throat or head or biggestPart(model)
		if not anchor then continue end
		table.insert(self.shredders, {
			slot = i, model = model, throat = throat or anchor, busyUntil = 0,
		})
		self:_tag(model, ID.SHREDDER, i, anchor, r.placeholder)
	end
end

-- ── 6. DESK FLIP ───────────────────────────────────────────────────────
-- The rage action. Everything on the pod goes up, and then — this is the
-- part that matters — the whole pod puts itself back. Four players must not
-- be able to permanently wreck the floor they still have to trade on, so
-- every part's CFrame, Anchored, CanCollide and Massless is snapshotted
-- BEFORE the flip and restored exactly on the timer.
function Interactables:_setupDesks()
	local map = Workspace:FindFirstChild("BrokeStreet_Map")
	local furn = map and map:FindFirstChild("Furnishings")
	if not furn then
		self:_note(ID.DESK_FLIP, "TraderStation_*", "MISSING — no Furnishings folder")
		return
	end

	local stations = {}
	for _, c in ipairs(furn:GetChildren()) do
		if c:IsA("Model") and c.Name:match("^TraderStation_") then
			table.insert(stations, c)
		end
	end
	table.sort(stations, function(a, b) return a.Name < b.Name end)

	if #stations == 0 then
		self:_note(ID.DESK_FLIP, "TraderStation_*", "MISSING — no trader pods placed")
		return
	end
	self:_note(ID.DESK_FLIP, "TraderStation_*", ("found in world (%d)"):format(#stations))

	for i, station in ipairs(stations) do
		local desk = station:FindFirstChild("DSK_Desk")
		if not desk then continue end
		local top = desk:FindFirstChild("DSK_Top", true) :: BasePart? or biggestPart(desk)
		if not top then continue end

		-- The chair is ChairService's: it owns a VehicleSeat, an
		-- AlignOrientation and its own anchoring rules, and welding it into a
		-- flying desk assembly would fight all three. Leave it alone.
		local flipParts: { BasePart } = {}
		for _, p in ipairs(partsOf(station)) do
			local inChair = p:FindFirstAncestor("CHR_Chair") ~= nil
			local isSeat = p:IsA("Seat") or p:IsA("VehicleSeat")
			if not inChair and not isSeat then
				table.insert(flipParts, p)
			end
		end

		local rec = {
			slot = i,
			station = station,
			desk = desk,
			root = top,
			parts = flipParts,
			flipped = false,
			resetAt = 0,
			snapshot = nil :: any,
			phoneBusy = false,
		}
		table.insert(self.desks, rec)
		self:_tag(station, ID.DESK_FLIP, i, top, false)
	end
end

-- ── 7. VENDING MACHINE ─────────────────────────────────────────────────
-- Cosmetic snacks. No market effect whatsoever — DESIGN §10a rule 3 and the
-- answer to Q-E: a consumable that touched trading would break the policy
-- structure, so the machine sells nothing but something to hold.
function Interactables:_setupVending()
	local results = self:_findOrBuild({
		kind = ID.VENDING,
		name = "VM_VendingMachine",
		all = true,
		pivot = CFrame.new(-53.2, 0, -2.0),
		build = function(model)
			local cab = newPart("VM_Cabinet", Vector3.new(2.34, 7.14, 4.09), Defs.COLOR.red, model)
			cab.CFrame = CFrame.new(0, 3.57, 0)
			cab.CanCollide = true
			local glass = newPart("VM_Glass", Vector3.new(0.06, 4.86, 1.73), Defs.COLOR.teal, model)
			glass.CFrame = CFrame.new(1.1, 4.0, 0)
			glass.Transparency = 0.55
			local flap = newPart("VM_Flap", Vector3.new(0.17, 0.54, 1.70), Defs.COLOR.darker, model)
			flap.CFrame = CFrame.new(1.1, 1.3, 0)
			local keypad = newPart("VM_Keypad", Vector3.new(0.06, 1.14, 0.84), Defs.COLOR.darker, model)
			keypad.CFrame = CFrame.new(1.1, 5.1, -1.0)
		end,
	})

	for i, r in ipairs(results) do
		local model = r.model
		local flap = model:FindFirstChild("VM_Flap", true) :: BasePart?
		local keypad = model:FindFirstChild("VM_Keypad", true) :: BasePart?
		local anchor = keypad or flap or biggestPart(model)
		if not anchor then continue end
		-- Which way is the front? The delivery flap is always on it.
		local out = Vector3.new(1, 0, 0)
		if flap then
			local v = flap.Position - centreOf(model)
			v = Vector3.new(v.X, 0, v.Z)
			if v.Magnitude > 0.05 then out = v.Unit end
		end
		table.insert(self.vendors, { slot = i, model = model, flap = flap or anchor, outward = out })
		self:_tag(model, ID.VENDING, i, anchor, r.placeholder)
	end
end

-- ── 9a. PHONE SLAM ─────────────────────────────────────────────────────
-- A desk phone you can slam down. Costs nothing, does nothing, and is the
-- single cheapest piece of theatre on the floor.
function Interactables:_setupPhones()
	local results = self:_findOrBuild({
		kind = ID.PHONE_SLAM,
		name = "PHN_DeskPhone",
		all = true,
		build = nil,   -- a phone with no desk under it is not worth faking
	})
	for i, r in ipairs(results) do
		local model = r.model
		local handset = model:FindFirstChild("PHN_Handset", true) :: BasePart?
		local body = model:FindFirstChild("PHN_Body", true) :: BasePart? or biggestPart(model)
		if not handset or not body then continue end
		table.insert(self.phones, {
			slot = i, model = model, handset = handset, home = handset.CFrame, busy = false,
		})
		self:_tag(model, ID.PHONE_SLAM, i, body, r.placeholder)
	end
end

-- ── 9b. RUB THE BULL ───────────────────────────────────────────────────
-- It does nothing. The plaque keeps an honest count of how many times it has
-- done nothing, which is the joke.
function Interactables:_setupBull()
	local results = self:_findOrBuild({
		kind = ID.BULL_RUB,
		name = "BUL_BullStatue",
		all = true,
		build = nil,
	})
	for i, r in ipairs(results) do
		local model = r.model
		local head = model:FindFirstChild("BUL_Head", true) :: BasePart?
		local plaque = model:FindFirstChild("BUL_Plaque", true) :: BasePart?
		local anchor = head or biggestPart(model)
		if not anchor then continue end
		model:SetAttribute("BSRubs", 0)
		table.insert(self.bulls, { slot = i, model = model, head = anchor, plaque = plaque })
		self:_tag(model, ID.BULL_RUB, i, anchor, r.placeholder)
	end
end

-- ═══════════════════════════════════════════════════════════════════════
-- TOOLS — money gun, cigar, champagne
-- All three are cosmetics from Config.COSMETICS. None of them has been
-- modelled yet (ASSETS.md defers the money gun explicitly), so all three are
-- placeholders built here to the scales in InteractDefs.SIZE.
-- ═══════════════════════════════════════════════════════════════════════

local function makeTool(name: string, title: string): Tool
	local tool = Instance.new("Tool")
	tool.Name = name
	tool.ToolTip = title
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool:SetAttribute("BSLabel", title) -- OCT6 F4: the hotbar slot's name
	return tool
end

--[[
	OCT6 F4: THE way to hand a player a Tool. Through Services/Inventory
	(the 3-slot cap, stacking, HOTBAR FULL); if Inventory did not load, the
	pre-F4 behaviour (Backpack, optionally in the hand). Returns (ok, why);
	a refused tool is destroyed. See Inventory.give for `opts`.
]]
function Interactables:_giveTool(plr: Player, tool: Tool, opts: any?): (boolean, string)
	if Inventory then
		local ok, a, b = pcall(Inventory.give, plr, tool, opts)
		if ok then return a, b end
		warn("[Interactables] Inventory.give errored: " .. tostring(a))
	end
	local backpack = plr:FindFirstChildOfClass("Backpack")
	if not backpack then
		tool:Destroy()
		return false, "nobody"
	end
	tool.Parent = backpack
	if opts and opts.equip then
		local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
		if hum then pcall(function() hum:EquipTool(tool) end) end
	end
	return true, "given"
end

-- OCT6 F4: the Inventory module (nil if it did not load), for extensions
-- (Stations) and tests: interact.inventory
Interactables.inventory = Inventory

-- OCT6 F4: does the player carry this tool anywhere (hotbar or the bag)?
function Interactables:_carries(plr: Player, toolName: string): boolean
	if Inventory then
		local ok, where = pcall(Inventory.has, plr, toolName)
		if ok and where ~= nil then return true end
	end
	local backpack = plr:FindFirstChildOfClass("Backpack")
	return (backpack ~= nil and backpack:FindFirstChild(toolName) ~= nil)
		or (plr.Character ~= nil and plr.Character:FindFirstChild(toolName) ~= nil)
end

local function toolPart(tool: Tool, name: string, size: Vector3, colour: Color3, cf: CFrame, isHandle: boolean): Part
	local p = Instance.new("Part")
	p.Name = isHandle and "Handle" or name
	p.Size = size
	p.Color = colour
	p.Material = Enum.Material.SmoothPlastic
	p.CanCollide = false
	p.CanQuery = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = tool
	p.CFrame = cf
	return p
end

--[[
	Tool parts other than the Handle are not welded by the engine, and a
	WeldConstraint records its offset when it becomes active — which for a
	Tool sitting in ServerStorage is the wrong moment. An explicit Weld with
	C0 computed now is deterministic: Part0.CFrame * C0 == Part1.CFrame.
]]
local function rigid(handle: BasePart, p: BasePart)
	local w = Instance.new("Weld")
	w.Name = "BS_ToolWeld"
	w.Part0 = handle
	w.Part1 = p
	w.C0 = handle.CFrame:Inverse() * p.CFrame
	w.C1 = CFrame.new()
	w.Parent = handle
end

--[[
	Build a Tool around an imported model.

	The awkward part is the Handle. A Tool grip is expressed relative to the
	Handle, and an imported mesh has whatever origin the artist gave it, so
	welding the mesh straight in means re-deriving the grip every time the art
	changes. Instead the Handle is an INVISIBLE proxy at the bounding-box
	centre with the model's long axis up, and the mesh parts hang off it. The
	grip maths is then identical to the Parts placeholder this replaces, which
	is why the champagne bottle did not need a new Grip value when it stopped
	being a green box.

	`targetHeight` is in studs and is honoured through Model:ScaleTo, so a
	bottle the artist happened to model at 2.65 studs and one modelled at 1.17
	both come out the same size in a hand.

	Returns the Handle, or nil if the source has no parts.
]]
local function bodyFromModel(tool: Tool, source: Instance, handleName: string, targetHeight: number): BasePart?
	local m = source:Clone()
	if m:IsA("Model") then
		-- ASSETS.md: never set PrimaryPart on an imported model, the baked
		-- rotation on the MeshParts makes PivotTo lay the whole thing down.
		m.PrimaryPart = nil
		local _, size = m:GetBoundingBox()
		if size.Y > 1e-3 and targetHeight > 0 then
			m:ScaleTo(targetHeight / size.Y)
		end
	end

	local bbCF, bbSize
	if m:IsA("Model") then
		bbCF, bbSize = m:GetBoundingBox()
	else
		local bp = m :: BasePart
		bbCF, bbSize = bp.CFrame, bp.Size
	end

	-- the proxy Handle: centred on the model, no shape of its own
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.2, 0.2, 0.2)
	handle.Transparency = 1
	handle.CanCollide = false
	handle.CanQuery = false
	handle.CanTouch = false
	handle.Massless = true
	handle.CFrame = bbCF
	handle.Parent = tool

	local n = 0
	local parts: { BasePart } = {}
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then table.insert(parts, d) end
	end
	if m:IsA("BasePart") then table.insert(parts, m :: BasePart) end
	for _, d in ipairs(parts) do
		d.Anchored = false
		d.CanCollide = false
		d.CanQuery = false
		d.CanTouch = false
		d.Massless = true
		local w = Instance.new("Weld")
		w.Name = "BS_ToolWeld"
		w.Part0 = handle
		w.Part1 = d
		w.C0 = handle.CFrame:Inverse() * d.CFrame
		w.C1 = CFrame.new()
		w.Parent = handle
		d.Parent = tool
		n += 1
	end
	m:Destroy()
	if n == 0 then
		handle:Destroy()
		return nil
	end
	handle:SetAttribute("BSMeshParts", n)
	handle:SetAttribute("BSBodyHeight", bbSize and bbSize.Y or targetHeight)
	return handle
end

-- Find an imported model by any of these names, in any prop library.
local function findImported(names: { string }): (Instance?, string)
	for _, libName in ipairs(PROP_LIBRARIES) do
		local lib = ServerStorage:FindFirstChild(libName)
		if lib then
			for _, n in ipairs(names) do
				local c = lib:FindFirstChild(n)
				if c then return c, libName .. "." .. n end
			end
		end
	end
	return nil, ""
end

function Interactables:_buildTools()
	local store = ServerStorage:FindFirstChild("BrokeStreet_Tools")
	if store then store:Destroy() end
	store = Instance.new("Folder")
	store.Name = "BrokeStreet_Tools"
	store.Parent = ServerStorage

	-- ── 1. FLEX MONEY GUN ──
	--[[
		A mesh since Batch 8 (assets/blender/props/batch8.py, MGN_MoneyGun
		in PropLibrary): a gold cash cannon with a hopper of notes on top and
		a wide flared bell. It goes through the SAME path as the champagne —
		findImported + bodyFromModel, an invisible proxy Handle at the
		bounding-box centre — so the grip maths stays about the hand, not the
		art.

		Two points are read off the mesh BY NAME rather than hand-written,
		so a re-export or a rescale cannot move them:
		  MGN_Grip    the grip's own centre is where the hand goes, with the
		              same (0, -0.1, 0.1) nudge the Parts version used
		  MGN_Muzzle  a 0.034-stud marker cube behind the bore plate, on the
		              bell's axis; the "Muzzle" Attachment goes on its centre
		              (a MeshPart's Position is the centre of its bounds)
		The model points -Z (Blender -Y arrives as Roblox -Z), which is the
		direction the placeholder's barrel pointed, so the Grip needs no
		rotation. GUN_H is the modelled height (grip butt to note tops, 1.92) and,
		through Model:ScaleTo, the in-hand size: 2.10 long, 1.26 across the
		bell. The Parts version was 1.7 long.

		The SPRAY is unchanged: _stepMoneyGuns still takes its origin and aim
		from the character (hrp * (0.9, 1.35, -1.35)), not from this
		attachment, so the 24-bill / 11-stud fan is exactly what it was.

		If the library has no MGN_MoneyGun, the Parts placeholder below is
		built instead — verbatim from before.
		-- PLACEHOLDERS (2026-10-15): a MGN_MoneyGun without MGN_Grip /
		-- MGN_Muzzle keeps the mesh; the missing point is read off the
		-- mesh's bounds at the placeholder's proportions (grip 26% up and
		-- 22% in from the back, muzzle 58% up on the -Z face).
	]]
	do
		local tool = makeTool("MGN_MoneyGun", "FLEX Money Gun")
		local GUN_H = 1.92

		local src, from = findImported({ "MGN_MoneyGun" })
		local handle = src and bodyFromModel(tool, src, "MGN_Body", GUN_H) or nil
		local gripPart: BasePart? = nil
		local mark: BasePart? = nil
		if handle then
			gripPart = tool:FindFirstChild("MGN_Grip") :: BasePart?
			mark = tool:FindFirstChild("MGN_Muzzle") :: BasePart?
		end

		if handle then
			-- the mesh's bounds in the Handle's frame (each part's box, through its rotation)
			local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
			for _, p in ipairs(tool:GetChildren()) do
				if p:IsA("BasePart") and p ~= handle then
					local rel = handle.CFrame:ToObjectSpace(p.CFrame)
					local h = p.Size / 2
					local r, u, l = rel.RightVector, rel.UpVector, rel.LookVector
					local ext = Vector3.new(
						math.abs(r.X) * h.X + math.abs(u.X) * h.Y + math.abs(l.X) * h.Z,
						math.abs(r.Y) * h.X + math.abs(u.Y) * h.Y + math.abs(l.Y) * h.Z,
						math.abs(r.Z) * h.X + math.abs(u.Z) * h.Y + math.abs(l.Z) * h.Z)
					lo = lo:Min(rel.Position - ext)
					hi = hi:Max(rel.Position + ext)
				end
			end
			local sz = hi - lo
			local cx = (lo.X + hi.X) / 2
			local muzzleAt = if mark then handle.CFrame:PointToObjectSpace(mark.Position)
				else Vector3.new(cx, lo.Y + sz.Y * 0.58, lo.Z)
			local g = if gripPart then handle.CFrame:PointToObjectSpace(gripPart.Position)
				else Vector3.new(cx, lo.Y + sz.Y * 0.26, hi.Z - sz.Z * 0.22)
			local muzzle = Instance.new("Attachment")
			muzzle.Name = "Muzzle"
			muzzle.CFrame = CFrame.new(muzzleAt)
			muzzle.Parent = handle
			if mark then mark.Transparency = 1 end
			tool.Grip = CFrame.new(g + Vector3.new(0, -0.1, 0.1))
			self:_note(ID.MONEY_GUN, "MGN_MoneyGun", ("mesh from ServerStorage.%s (%d parts)%s")
				:format(from, handle:GetAttribute("BSMeshParts") or 0,
					if gripPart and mark then "" else ", grip/muzzle from the bounds (MGN_Grip / MGN_Muzzle missing)"))
		else
			for _, c in ipairs(tool:GetChildren()) do
				c:Destroy()
			end
			-- 1.7 studs end to end = 26% of a 6.60 player. A big obvious toy.
			local h = toolPart(tool, "MGN_Grip", Defs.SIZE.GUN_GRIP, Defs.COLOR.darker, CFrame.new(), true)
			local body = toolPart(tool, "MGN_Body", Defs.SIZE.GUN_BODY, Defs.COLOR.gold,
				CFrame.new(0, 0.55, -0.42), false)
			local hopper = toolPart(tool, "MGN_Hopper", Defs.SIZE.GUN_HOPPER, Defs.COLOR.money_green,
				CFrame.new(0, 0.92, -0.10), false)
			local muzzle = Instance.new("Attachment")
			muzzle.Name = "Muzzle"
			muzzle.CFrame = CFrame.new(0, 0, -Defs.SIZE.GUN_BODY.Z / 2)
			muzzle.Parent = body
			rigid(h, body)
			rigid(h, hopper)
			tool.Grip = CFrame.new(0, -0.1, 0.1)
			self:_note(ID.MONEY_GUN, "MGN_MoneyGun", src
				and "PLACEHOLDER built from Parts (MGN_MoneyGun has no parts)"
				or "PLACEHOLDER built from Parts (no MGN_MoneyGun in any prop library)")
		end

		tool:SetAttribute("BSCosmetic", "MONEY_GUN")
		tool.Parent = store
		self.toolTemplates.MONEY_GUN = tool
	end

	-- ── 8a. CIGAR ──
	--[[
		A mesh since batch 11 (assets/blender/props/batch11.py): tobacco body
		with a rounded head, a gold band with a red stripe, a glowing ember
		ring, a cap of ash. Laid out along X like the Parts version, so the
		Grip is unchanged; scaled by its diameter (bodyFromModel scales by
		height, and a cigar lying along X is as tall as it is thick). The
		client hangs the puff off CGR_Ember.Tip and brightens CGR_Ember and its
		CGR_Glow, so both are made here exactly as the Parts version made them.
	]]
	local cigarDone = false
	do
		local src = findImported({ "CGR_Cigar" })
		-- THE RESKIN (2026-10-11): a gold-foil CHOCOLATE cigar. The mesh is
		-- unchanged (a chocolate cigar is a real sweet, the shape is right);
		-- SafeProps turns the tobacco brown to chocolate, the lit ember to a
		-- twist of gold foil and the ash to the bitten end. No Neon, no
		-- CGR_Glow: nothing about it is lit, because it is chocolate.
		local tool = makeTool("CGR_Cigar", "Chocolate Cigar")
		local handle = src and bodyFromModel(tool, src, "CGR_Body", Defs.SIZE.CIGAR.X) or nil
		local ember = handle and tool:FindFirstChild("CGR_Ember") :: BasePart?
		if handle and ember then
			if SafeProps then SafeProps.apply(tool) end
			-- the tip: the far end of the ash, along the handle's -X
			local minX = 0
			for _, d in ipairs(tool:GetChildren()) do
				if d:IsA("BasePart") and d ~= handle then
					local h = d.Size / 2
					for _, sx in ipairs({ -1, 1 }) do
						for _, sy in ipairs({ -1, 1 }) do
							for _, sz in ipairs({ -1, 1 }) do
								local w = d.CFrame:PointToWorldSpace(Vector3.new(sx * h.X, sy * h.Y, sz * h.Z))
								minX = math.min(minX, handle.CFrame:PointToObjectSpace(w).X)
							end
						end
					end
				end
			end
			local tip = Instance.new("Attachment")
			tip.Name = "Tip"
			tip.Parent = ember
			tip.WorldCFrame = CFrame.new(handle.CFrame:PointToWorldSpace(Vector3.new(minX - 0.01, 0, 0)))
			tool.Grip = CFrame.new(0.18, 0, 0) * CFrame.Angles(0, math.rad(90), 0)
			tool:SetAttribute("BSCosmetic", "CIGAR")
			tool.Parent = store
			self.toolTemplates.CIGAR = tool
			self:_note(ID.CIGAR, "CGR_Cigar", ("mesh from PropLibrary (%d parts)"):format(handle:GetAttribute("BSMeshParts") or 0))
			cigarDone = true
		else
			tool:Destroy()
		end
	end
	if not cigarDone then
		local tool = makeTool("CGR_Cigar", "Chocolate Cigar")
		-- A cylinder Part's round axis is its X axis, so the body is laid out
		-- along X and the Grip turns it into the hand.
		local handle = toolPart(tool, "CGR_Body",
			Vector3.new(Defs.SIZE.CIGAR.Z, Defs.SIZE.CIGAR.X, Defs.SIZE.CIGAR.Y),
			Color3.fromRGB(96, 62, 38), CFrame.new(), true)
		handle.Shape = Enum.PartType.Cylinder
		-- A band, because a cigar without one is a brown stick.
		local band = toolPart(tool, "CGR_Band", Vector3.new(0.10, 0.135, 0.135), Defs.COLOR.gold,
			CFrame.new(Defs.SIZE.CIGAR.Z * 0.26, 0, 0), false)
		band.Shape = Enum.PartType.Cylinder
		-- The ember is the whole reason this reads as LIT rather than held:
		-- Neon, so it carries its own brightness, plus a small warm PointLight
		-- so it actually throws colour onto the hand and the face in the dark
		-- half of the floor. The client brightens both while it is being drawn
		-- on and returns them afterwards.
		local ember = toolPart(tool, "CGR_Ember", Vector3.new(0.055, 0.125, 0.125),
			Color3.fromRGB(122, 44, 16), CFrame.new(-Defs.SIZE.CIGAR.Z / 2, 0, 0), false)
		ember.Shape = Enum.PartType.Cylinder
		ember.Material = Enum.Material.Neon
		local ash = toolPart(tool, "CGR_Ash", Vector3.new(0.07, 0.118, 0.118),
			Color3.fromRGB(196, 192, 186), CFrame.new(-Defs.SIZE.CIGAR.Z / 2 + 0.06, 0, 0), false)
		ash.Shape = Enum.PartType.Cylinder
		-- THE RESKIN (2026-10-11): chocolate, a foil band, a foil twist where
		-- the ember was, a bitten end where the ash was. No glow.
		if SafeProps then SafeProps.apply(tool) end
		local tip = Instance.new("Attachment")
		tip.Name = "Tip"
		tip.CFrame = CFrame.new(-0.05, 0, 0)
		tip.Parent = ember
		rigid(handle, band)
		rigid(handle, ember)
		rigid(handle, ash)
		tool.Grip = CFrame.new(0.18, 0, 0) * CFrame.Angles(0, math.rad(90), 0)
		tool:SetAttribute("BSCosmetic", "CIGAR")
		tool.Parent = store
		self.toolTemplates.CIGAR = tool
		self:_note(ID.CIGAR, "CGR_Cigar", "built from Parts — chocolate, foil twist (no cigar mesh uploaded)")
	end

	-- A cider bottle's label: a short band round the middle of the body.
	-- Shared by 8b and 8c since THE RESKIN (2026-10-11); it was 8c's alone.
	local function ciderLabel(tool: Tool, handle: BasePart, body: BasePart, colour: Color3, name: string)
		-- the body's extent along the handle's axes (an imported mesh can
		-- carry a baked rotation, so its Size.Y is not always its height)
		local local_ = handle.CFrame:ToObjectSpace(body.CFrame)
		local s = body.Size
		local rv, uv, lv = local_.RightVector, local_.UpVector, local_.LookVector
		local ex = math.abs(rv.X) * s.X + math.abs(uv.X) * s.Y + math.abs(lv.X) * s.Z
		local ey = math.abs(rv.Y) * s.X + math.abs(uv.Y) * s.Y + math.abs(lv.Y) * s.Z
		local ez = math.abs(rv.Z) * s.X + math.abs(uv.Z) * s.Y + math.abs(lv.Z) * s.Z
		local w = math.max(ex, ez)
		local bodyH = math.min(ey, tonumber(handle:GetAttribute("BSBodyHeight")) or ey)
		local band = toolPart(tool, name, Vector3.new(bodyH * 0.26, w * 1.04, w * 1.04), colour,
			handle.CFrame * CFrame.new(0, local_.Position.Y - bodyH * 0.08, 0) * CFrame.Angles(0, 0, math.rad(90)), false)
		band.Shape = Enum.PartType.Cylinder
		rigid(handle, band)
	end

	-- ── 8b. CHAMPAGNE (sold as CELEBRATION CIDER since 2026-10-11) ──
	-- The owner uploaded five bottles. DRK_Bottle_3 is the one with a neck
	-- long enough to read as a celebration bottle rather than a soda, and it
	-- is the only one whose proportions survive being scaled to a hand.
	do
		-- THE RESKIN (2026-10-11): "Celebration Cider" on the label; CHAMPAGNE
		-- is the save key and stays. Recoloured below, once the body exists.
		local tool = makeTool("CHM_Champagne", "Celebration Cider")
		local BODY_H = Defs.SIZE.BOTTLE_BODY.Y + Defs.SIZE.BOTTLE_NECK.Y   -- 1.34

		local src, from = findImported({ "CHM_Champagne", "DRK_Bottle_3", "DRK_Bottle_2",
			"DRK_Bottle_1", "DRK_Bottle_4", "DRK_Bottle_5" })
		local handle = src and bodyFromModel(tool, src, "CHM_Body", BODY_H) or nil

		if handle then
			-- An invisible neck proxy at the top of the bottle. The client and
			-- the cork spawner both look up CHM_Neck by name, so keeping the
			-- name means the mesh swap changed nothing downstream of here.
			local neck = toolPart(tool, "CHM_Neck", Vector3.new(0.12, 0.12, 0.12),
				Color3.new(1, 1, 1), handle.CFrame * CFrame.new(0, BODY_H / 2 - 0.06, 0), false)
			neck.Transparency = 1
			local spout = Instance.new("Attachment")
			spout.Name = "Spout"
			spout.CFrame = CFrame.new(0, 0.06, 0)
			spout.Parent = neck
			rigid(handle, neck)
			self:_note(ID.CHAMPAGNE, "CHM_Champagne", ("mesh from ServerStorage.%s (%d parts)")
				:format(from, handle:GetAttribute("BSMeshParts") or 0))
		else
			local h = toolPart(tool, "CHM_Body", Defs.SIZE.BOTTLE_BODY, Color3.fromRGB(28, 54, 36),
				CFrame.new(), true)
			local neck = toolPart(tool, "CHM_Neck", Defs.SIZE.BOTTLE_NECK, Color3.fromRGB(28, 54, 36),
				CFrame.new(0, Defs.SIZE.BOTTLE_BODY.Y / 2 + Defs.SIZE.BOTTLE_NECK.Y / 2, 0), false)
			local foil = toolPart(tool, "CHM_Foil", Vector3.new(0.19, 0.16, 0.19), Defs.COLOR.gold,
				CFrame.new(0, Defs.SIZE.BOTTLE_BODY.Y / 2 + Defs.SIZE.BOTTLE_NECK.Y - 0.05, 0), false)
			local spout = Instance.new("Attachment")
			spout.Name = "Spout"
			spout.CFrame = CFrame.new(0, Defs.SIZE.BOTTLE_NECK.Y / 2, 0)
			spout.Parent = neck
			rigid(h, neck)
			rigid(h, foil)
			self:_note(ID.CHAMPAGNE, "CHM_Champagne", "PLACEHOLDER built from Parts (no bottle in any prop library)")
		end

		-- Unchanged from the Parts version on purpose: the proxy Handle puts
		-- the bottle in the same place in the hand either way.
		tool.Grip = CFrame.new(0, -0.15, 0) * CFrame.Angles(math.rad(-35), 0, 0)
		-- THE RESKIN (2026-10-11): amber cider glass, gold cap, a RED-apple
		-- label (the gift cider below keeps the green one, so the two read
		-- apart in a hand). The cork still pops: cider has one too.
		if SafeProps then
			local body = SafeProps.cider(tool)
			local handle = tool:FindFirstChild("Handle") :: BasePart?
			if body and handle then ciderLabel(tool, handle, body, SafeProps.APPLE_RED, "CHM_Label") end
		end
		tool:SetAttribute("BSCosmetic", "CHAMPAGNE")
		tool.Parent = store
		self.toolTemplates.CHAMPAGNE = tool
	end

	-- ── 8c. SPARKLING CIDER (OCT6 CIDER, the owner 2026-10-07) ──
	-- A ROUND FOR THE FLOOR is sold for Robux, and alcohol sold for Robux
	-- pushes the age rating, so the round pours cider. The same bottle as
	-- the champagne, recoloured: amber glass, gold cap, a green apple label
	-- band. CHM_Neck / Spout keep their names, so the cork and the spray
	-- (Interactables:_champagne, the client's FX.CHAMPAGNE) work unchanged.
	-- Gift-only: CIDER is never sold, `_owns` says yes only through
	-- self.gifts (giveRound).
	do
		local src = self.toolTemplates.CHAMPAGNE
		if src then
			local tool = src:Clone()
			tool.Name = "CDR_Cider"
			tool.ToolTip = "Sparkling Cider"
			tool:SetAttribute("BSLabel", "Sparkling Cider")
			tool:SetAttribute("BSCosmetic", "CIDER")
			local handle = tool:FindFirstChild("Handle") :: BasePart?
			-- THE RESKIN (2026-10-11): the template is already cider (red-apple
			-- label). Its label and that label's weld go; the gift gets green.
			local red = tool:FindFirstChild("CHM_Label")
			if red then
				if handle then
					for _, w in ipairs(handle:GetChildren()) do
						if w:IsA("Weld") and w.Part1 == red then w:Destroy() end
					end
				end
				red:Destroy()
			end
			local body: BasePart? = nil
			if SafeProps then
				body = SafeProps.cider(tool)
			else
				-- no SafeProps: the 2026-10-07 recolour, inline
				for _, d in ipairs(tool:GetDescendants()) do
					if d:IsA("SurfaceAppearance") or d:IsA("Decal") or d:IsA("SurfaceGui") then d:Destroy() end
				end
				local vol = -1
				for _, d in ipairs(tool:GetDescendants()) do
					if d:IsA("BasePart") and d.Transparency < 1 then
						if d:IsA("MeshPart") then pcall(function() (d :: any).TextureID = "" end) end
						local v = d.Size.X * d.Size.Y * d.Size.Z
						if v > vol then body, vol = d, v end
					end
				end
				for _, d in ipairs(tool:GetDescendants()) do
					if d:IsA("BasePart") and d.Transparency < 1 then
						d.Color = if d == body then Color3.fromRGB(214, 150, 48) else Defs.COLOR.gold
					end
				end
				if body then body.Material = Enum.Material.Glass end
			end
			-- the label: a short green band round the middle of the body
			if body and handle then
				ciderLabel(tool, handle, body, Color3.fromRGB(118, 176, 58), "CDR_Label")
			end
			tool.Parent = store
			self.toolTemplates.CIDER = tool
			self:_note("CIDER", "CDR_Cider", "the champagne bottle, recoloured (amber, green label)")
		end
	end

	--[[
		── 9. THE OVERSIZED CHEQUE ────────────────────────────────────
		`Config.COSMETICS.BIG_CHEQUE`, added 2026-09-27. It was `kind =
		"tool"` with no tool: it bought, it equipped, and it granted nothing.

		"Four feet wide, made out to you for your best day's take. It
		updates." A player is about 5.8 feet at 5.2 studs, so a foot is
		~0.9 studs and four feet is 3.6 — which is absurd in a hand, which
		is the joke.

		The Handle is an INVISIBLE grip below the board rather than the
		board itself, for the same reason `bodyFromModel` uses a proxy: the
		grip maths stays about the hand and not about the art, so resizing
		the cheque later does not move it in the hand.

		It genuinely updates. `_giveTools` fills the name and the number
		per player when it clones this, so the copy on the card is true
		rather than aspirational.
	]]
	do
		local W, H, T = 3.60, 1.50, 0.06
		local tool = makeTool("CHQ_Cheque", "The Oversized Cheque")

		local handle = toolPart(tool, "CHQ_Grip", Vector3.new(0.34, 0.30, 0.22),
			Defs.COLOR.darker, CFrame.new(), true)
		handle.Transparency = 1

		local board = toolPart(tool, "CHQ_Board", Vector3.new(W, H, T), Defs.COLOR.cream,
			handle.CFrame * CFrame.new(0, H / 2 + 0.16, 0), false)
		board.Material = Enum.Material.SmoothPlastic
		rigid(handle, board)

		-- a printed border, so it reads as a document and not as a plank
		local edge = toolPart(tool, "CHQ_Border", Vector3.new(W - 0.12, H - 0.12, T + 0.01),
			Defs.COLOR.navy, board.CFrame, false)
		edge.Transparency = 0.86
		rigid(handle, edge)

		--[[
			SizingMode MUST be set. A SurfaceGui left on its default ignores
			PixelsPerStud entirely, which is the bug that made every world
			screen in this game render distorted — see the "Every world
			screen was distorted" entry in ISSUES.md. 96 px/stud over 3.6
			studs is a 346x144 canvas, which is plenty for six short lines.
		]]
		for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
			local gui = Instance.new("SurfaceGui")
			gui.Name = "Face_" .. face.Name
			gui.Face = face
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud = 96
			gui.Parent = board

			local function line(name: string, text: string, pos: UDim2, size: UDim2,
				px: number, colour: Color3, align: Enum.TextXAlignment)
				local t = Instance.new("TextLabel")
				t.Name = name
				t.BackgroundTransparency = 1
				t.Position = pos
				t.Size = size
				t.Text = text
				t.TextColor3 = colour
				t.TextSize = px
				t.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
				t.TextXAlignment = align
				-- TextWrapped BEFORE TextScaled or the engine silently clears
				-- TextScaled and this place's default TextSize is 8.
				t.TextWrapped = false
				t.TextScaled = false
				t.Parent = gui
				return t
			end

			local ink = Color3.fromRGB(26, 38, 62)
			line("Bank", "STONK STREET RESERVE", UDim2.fromScale(0.04, 0.06), UDim2.fromScale(0.55, 0.16),
				15, ink, Enum.TextXAlignment.Left)
			line("Order", "PAY TO THE ORDER OF", UDim2.fromScale(0.04, 0.30), UDim2.fromScale(0.45, 0.14),
				13, Color3.fromRGB(96, 112, 140), Enum.TextXAlignment.Left)
			line("PayTo", "—", UDim2.fromScale(0.04, 0.43), UDim2.fromScale(0.52, 0.24),
				26, ink, Enum.TextXAlignment.Left)
			-- the amount box, because a number on a cheque sits in one
			local box = Instance.new("Frame")
			box.Name = "AmountBox"
			box.BackgroundColor3 = Color3.fromRGB(236, 232, 218)
			box.BorderSizePixel = 0
			box.Position = UDim2.fromScale(0.58, 0.32)
			box.Size = UDim2.fromScale(0.38, 0.34)
			box.Parent = gui
			local bs = Instance.new("UIStroke")
			bs.Color = ink
			bs.Thickness = 2
			bs.Parent = box
			local amt = Instance.new("TextLabel")
			amt.Name = "Amount"
			amt.BackgroundTransparency = 1
			amt.Size = UDim2.fromScale(1, 1)
			amt.Text = "$0"
			amt.TextColor3 = ink
			amt.TextSize = 30
			amt.FontFace = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Bold)
			amt.TextWrapped = false
			amt.TextScaled = false
			amt.Parent = box

			line("Small", "BACKED BY ABSOLUTELY NOTHING", UDim2.fromScale(0.04, 0.80), UDim2.fromScale(0.60, 0.14),
				13, Color3.fromRGB(96, 112, 140), Enum.TextXAlignment.Left)
			line("Sig", "~~~~~~~~", UDim2.fromScale(0.58, 0.72), UDim2.fromScale(0.38, 0.20),
				22, ink, Enum.TextXAlignment.Center)
		end

		--[[
			The mesh (batch 11): a white foam board with rounded corners, a navy
			header, a gold rule round the edge, navy rules, a raised gold frame
			round the amount and a gold rosette. The text stays a SurfaceGui,
			because it is per player (see _giveTools), so the Parts board stays
			too: invisible, and 0.104 thick so its faces sit just in front of
			every raised detail on the mesh (which stays inside +/-0.046).
		]]
		local chq = findImported({ "CHQ_Cheque" })
		local meshed = false
		if chq and chq:IsA("Model") then
			local m = chq:Clone()
			m.PrimaryPart = nil
			local _, size = m:GetBoundingBox()
			if size.X > 1e-3 then m:ScaleTo(m:GetScale() * W / size.X) end
			local cf = m:GetBoundingBox()
			m:PivotTo(board.CFrame * cf:ToObjectSpace(m:GetPivot()))
			for _, d in ipairs(m:GetDescendants()) do
				if d:IsA("BasePart") then
					d.Anchored = false
					d.CanCollide = false
					d.CanQuery = false
					d.CanTouch = false
					d.Massless = true
					rigid(handle, d)
					d.Parent = tool
				end
			end
			m:Destroy()
			board.Size = Vector3.new(W, H, 0.104)
			board.Transparency = 1
			edge:Destroy()
			-- the bank name now sits on the navy header
			for _, g in ipairs(board:GetChildren()) do
				local bankLine = g:FindFirstChild("Bank")
				if bankLine and bankLine:IsA("TextLabel") then
					bankLine.TextColor3 = Color3.new(1, 1, 1)
				end
			end
			meshed = true
		end

		-- Held low and tipped back, the way somebody holds a prop cheque for
		-- a photograph. Anything more upright hides the player's own head.
		tool.Grip = CFrame.new(0, -0.18, 0.10) * CFrame.Angles(math.rad(-14), 0, 0)
		tool:SetAttribute("BSCosmetic", "BIG_CHEQUE")
		tool.Parent = store
		self.toolTemplates.BIG_CHEQUE = tool
		self:_note("BIG_CHEQUE", "CHQ_Cheque", if meshed then "mesh from PropLibrary, text on the Parts board"
			else "PLACEHOLDER built from Parts (no CHQ_Cheque in any prop library)")
	end

	--[[
		── 10. THE BRICK PHONE ────────────────────────────────────────
		The other `kind = "tool"` cosmetic that had no tool.

		"An eighties handset with an aerial. One bar, anywhere in the
		building." 1.15 studs of handset, which is about 22% of a player —
		roughly a real 1984 car phone against a real person, and it looks
		ridiculous for exactly that reason.
	]]
	-- A mesh since batch 11: a charcoal brick, earpiece grille, a green LCD,
	-- fifteen keys plus SEND and END, a mouthpiece and the aerial. Modelled at
	-- true size, so it is not rescaled; the Grip is the Parts one, measured
	-- from the brick (BRK_Shell) rather than from the bounding box, which the
	-- aerial pulls upwards.
	-- PLACEHOLDERS (2026-10-15): BRK_BrickPhone IS in PropLibrary (checked
	-- 10-14) and is always tried first. Without BRK_Shell the grip is taken
	-- 27% up the bounds (where the Parts brick's centre sits under its aerial).
	local phoneDone = false
	do
		local src = findImported({ "BRK_BrickPhone" })
		local tool = makeTool("BRK_BrickPhone", "The Brick Phone")
		local h0 = 0
		if src and src:IsA("Model") then
			local _, sz = src:GetBoundingBox()
			h0 = sz.Y
		elseif src and src:IsA("BasePart") then
			h0 = (src :: BasePart).Size.Y
		end
		local handle = if src and h0 > 0 then bodyFromModel(tool, src, "BRK_Body", h0) else nil
		local shell = handle and tool:FindFirstChild("BRK_Shell") :: BasePart?
		if handle then
			local g: Vector3
			if shell then
				g = handle.CFrame:PointToObjectSpace(shell.Position)
			else
				local bh = tonumber(handle:GetAttribute("BSBodyHeight")) or h0
				g = Vector3.new(0, -bh / 2 + bh * 0.27, 0)
			end
			tool.Grip = CFrame.new(g + Vector3.new(0, -0.10, 0)) * CFrame.Angles(math.rad(-8), 0, math.rad(4))
			tool:SetAttribute("BSCosmetic", "BRICK_PHONE")
			tool.Parent = store
			self.toolTemplates.BRICK_PHONE = tool
			self:_note("BRICK_PHONE", "BRK_BrickPhone", ("mesh from PropLibrary (%d parts)%s"):format(
				handle:GetAttribute("BSMeshParts") or 0, if shell then "" else ", grip from the bounds (no BRK_Shell)"))
			phoneDone = true
		else
			tool:Destroy()
		end
	end
	if not phoneDone then
		local tool = makeTool("BRK_BrickPhone", "The Brick Phone")

		local body = toolPart(tool, "BRK_Body", Vector3.new(0.34, 1.15, 0.26),
			Color3.fromRGB(28, 30, 36), CFrame.new(), true)

		-- the earpiece ridge at the top, so it has an obvious "up"
		local ear = toolPart(tool, "BRK_Ear", Vector3.new(0.34, 0.22, 0.30),
			Color3.fromRGB(20, 22, 26), CFrame.new(0, 0.48, -0.02), false)
		rigid(body, ear)

		local keys = toolPart(tool, "BRK_Keys", Vector3.new(0.26, 0.42, 0.04),
			Color3.fromRGB(58, 62, 70), CFrame.new(0, -0.18, -0.15), false)
		rigid(body, keys)

		-- one bar, anywhere in the building
		local screen = toolPart(tool, "BRK_Screen", Vector3.new(0.24, 0.14, 0.04),
			Color3.fromRGB(104, 148, 96), CFrame.new(0, 0.18, -0.15), false)
		screen.Material = Enum.Material.Neon
		rigid(body, screen)

		local aerial = toolPart(tool, "BRK_Aerial", Vector3.new(0.05, 0.90, 0.05),
			Defs.COLOR.metal, CFrame.new(0.11, 1.02, 0), false)
		aerial.Material = Enum.Material.Metal
		rigid(body, aerial)

		local tip = toolPart(tool, "BRK_Tip", Vector3.new(0.08, 0.08, 0.08),
			Color3.fromRGB(20, 22, 26), CFrame.new(0.11, 1.48, 0), false)
		rigid(body, tip)

		-- Held like a handset, not like a gun: tipped so the earpiece is up.
		tool.Grip = CFrame.new(0, -0.10, 0) * CFrame.Angles(math.rad(-8), 0, math.rad(4))
		tool:SetAttribute("BSCosmetic", "BRICK_PHONE")
		tool.Parent = store
		self.toolTemplates.BRICK_PHONE = tool
		self:_note("BRICK_PHONE", "BRK_BrickPhone", "PLACEHOLDER built from Parts (no BRK_BrickPhone in any prop library)")
	end
end

function Interactables:_owns(plr: Player, cosmeticId: string): boolean
	local gift = self.gifts[plr.UserId]
	if gift and gift[cosmeticId] then return true end
	-- OCT6 CIDER (2026-10-07): the round's cider is never sold; only a
	-- gift (A ROUND FOR THE FLOOR) makes it yours, enforced or not
	if cosmeticId == "CIDER" then return false end
	if self.ownershipCheck then
		local ok, res = pcall(self.ownershipCheck, plr, cosmeticId)
		if ok then return res == true end
		-- S1 (2026-10-05): fail CLOSED for anything that costs Cash or Robux
		if self:_isPaid(cosmeticId) then
			warn("[Interactables] ownership check errored; refusing a paid item")
			return false
		end
		warn("[Interactables] ownership check errored; granting a free toy by default")
		return true
	end
	-- No check wired. While ownership is NOT enforced (the owner's switch,
	-- Config.ENFORCE_COSMETIC_OWNERSHIP / cosmeticOwnershipEnforced()), Main
	-- deliberately wires none and every toy is everyone's — that is the
	-- intended state, not a failure (2026-10-05: S1's fail-closed refused the
	-- money gun, cigar, champagne and cheque to everybody). Only when
	-- enforcement is ON and the check is still missing do paid items refuse.
	local enforced = false
	local fn = (Config :: any).cosmeticOwnershipEnforced
	if typeof(fn) == "function" then
		local ok, res = pcall(fn)
		enforced = ok and res == true
	else
		enforced = (Config :: any).ENFORCE_COSMETIC_OWNERSHIP == true
	end
	if not enforced then return true end
	return not self:_isPaid(cosmeticId)
end

-- S1 (2026-10-05): is this id something a player pays for (a Cash cosmetic
-- with a cost, or a Robux-tier pass item)?
function Interactables:_isPaid(cosmeticId: string): boolean
	for _, c in ipairs(Config.COSMETICS or {}) do
		if c.id == cosmeticId then return (tonumber(c.cost) or 0) > 0 end
	end
	local f = (Config :: any).passCosmetic
	if f then
		local ok, item = pcall(f, cosmeticId)
		if ok and item then return true end
	end
	return false
end

--[[
	Fill in anything on a tool that is about the PLAYER rather than the item.

	Right now that is the cheque, which the shop sells as "made out to you
	for your best day's take. It updates." — so it has to actually say their
	name and their own number, or the copy is a lie. Done on the clone at
	grant time rather than on the template, which is shared.

	`bestBank` and not `bestDay`: bestDay counts days survived, bestBank is
	the money. Both are in `profile.stats` and the names invite exactly that
	mistake.
]]
function Interactables:_personalise(plr: Player, tool: Tool)
	if tool:GetAttribute("BSCosmetic") ~= "BIG_CHEQUE" then return end

	local best = 0
	if self.statsProvider then
		local ok, stats = pcall(self.statsProvider, plr)
		if ok and typeof(stats) == "table" then
			best = tonumber(stats.bestBank) or 0
		end
	end

	local who = Names.upperForUser(plr.Name)
	local amount = Format.money(best)
	for _, d in ipairs(tool:GetDescendants()) do
		if d:IsA("TextLabel") then
			if d.Name == "PayTo" then
				d.Text = who
			elseif d.Name == "Amount" then
				d.Text = amount
			end
		end
	end
end

function Interactables:_giveTools(plr: Player)
	local backpack = plr:FindFirstChildOfClass("Backpack")
	if not backpack then return end
	-- OCT6 F4: a fixed order (Config.HOTBAR.KIT_ORDER, then anything else
	-- alphabetically), at most SPAWN_FILL of them in the hotbar so a slot is
	-- free for what you pick up; the rest go quietly in the bag.
	local HB = (Config :: any).HOTBAR or {}
	local order: { string } = {}
	local seen: { [string]: boolean } = {}
	for _, id in ipairs(HB.KIT_ORDER or {}) do
		if self.toolTemplates[id] and not seen[id] then
			table.insert(order, id)
			seen[id] = true
		end
	end
	local rest: { string } = {}
	for id in pairs(self.toolTemplates) do
		if not seen[id] then table.insert(rest, id) end
	end
	table.sort(rest)
	for _, id in ipairs(rest) do table.insert(order, id) end
	local fill = tonumber(HB.SPAWN_FILL) or 2
	local placed = 0
	if Inventory then
		local okS, snap = pcall(Inventory.snapshot, plr)
		if okS and snap then placed = tonumber(snap.distinct) or 0 end
	end
	for _, cosmeticId in ipairs(order) do
		local template = self.toolTemplates[cosmeticId]
		if self:_owns(plr, cosmeticId) and not self:_carries(plr, template.Name) then
			local clone = template:Clone()
			self:_personalise(plr, clone)
			if Inventory and placed >= fill then
				-- straight in the bag, no toast: nobody asked for it
				local okB = pcall(Inventory.giveToBag, plr, clone)
				if not okB and clone.Parent == nil then clone:Destroy() end
			else
				local ok = self:_giveTool(plr, clone, { quiet = true, overflow = "bag" })
				if ok then placed += 1 end
			end
		end
	end
end

-- 2026-10-06 (the owner: the hotbar starts EMPTY, you hold what you own):
-- a tool bought or granted mid-session arrives now, not on the next spawn.
-- Into the hotbar when there is room, else the bag. false = not given.
function Interactables:giveOwnedTool(plr: Player, cosmeticId: string): boolean
	local template = self.toolTemplates[cosmeticId]
	if not template or not plr.Character then return false end
	if not self:_owns(plr, cosmeticId) or self:_carries(plr, template.Name) then return false end
	local clone = template:Clone()
	self:_personalise(plr, clone)
	return self:_giveTool(plr, clone, { overflow = "bag" }) == true
end

function Interactables:_onPlayerAdded(plr: Player)
	self.budgets[plr.UserId] = { tokens = Defs.REQUEST_BUDGET, last = os.clock() }
	local function onChar(_char: Model)
		task.wait(0.4)
		self:_giveTools(plr)
	end
	plr.CharacterAdded:Connect(onChar)
	if plr.Character then task.spawn(onChar, plr.Character) end
end

function Interactables:_onPlayerRemoving(plr: Player)
	self.budgets[plr.UserId] = nil
	self.gifts[plr.UserId] = nil
	self.firing[plr.UserId] = nil
	-- the hoop's shot floor goes; its LUCK log stays (keyed on the name), so
	-- rejoining is not a way to reset the decay (2026-10-11)
	self.hoopShotAt[plr.Name] = nil
	self.hoopChargeAt[plr.Name] = nil
	self.hoopAway[plr.Name] = nil -- HOOP v3 (2026-10-15): a ball in the air does not come back to nobody
	if self.putt then self.putt:onPlayerRemoving(plr) end -- PUTT (2026-10-15)
	if self.golf then self.golf:onPlayerRemoving(plr) end -- MINI GOLF (2026-10-16)
	local paper = self.papers[plr.UserId]
	if paper then
		if paper.model then paper.model:Destroy() end
		self.papers[plr.UserId] = nil
	end
	for k in pairs(self.cooldowns) do
		if k:sub(1, #tostring(plr.UserId) + 1) == tostring(plr.UserId) .. ":" then
			self.cooldowns[k] = nil
		end
	end
end

-- ═══════════════════════════════════════════════════════════════════════
-- VALIDATION
-- Four gates, in the order that costs least to check.
-- ═══════════════════════════════════════════════════════════════════════

function Interactables:_spend(plr: Player): boolean
	local b = self.budgets[plr.UserId]
	if not b then
		b = { tokens = Defs.REQUEST_BUDGET, last = os.clock() }
		self.budgets[plr.UserId] = b
	end
	local now = os.clock()
	b.tokens = math.min(Defs.REQUEST_BUDGET, b.tokens + (now - b.last) * Defs.REQUEST_REFILL)
	b.last = now
	if b.tokens < 1 then return false end
	b.tokens -= 1
	return true
end

function Interactables:_cooled(plr: Player, kind: string): boolean
	local cd = Defs.COOLDOWN[kind]
	if not cd then return true end
	local key = tostring(plr.UserId) .. ":" .. kind
	local now = os.clock()
	local until_ = self.cooldowns[key]
	if until_ and now < until_ then return false end
	self.cooldowns[key] = now + cd
	return true
end

-- `dist` is for the section 10 event props, whose prompt spec lives in
-- EVENT_PROMPTS rather than InteractDefs.PROMPTS. Same slack either way.
function Interactables:_near(plr: Player, target: Instance?, kind: string, dist: number?): boolean
	if not target then return false end
	local hrp = rootPartOf(plr)
	if not hrp then return false end
	local spec = Defs.PROMPTS[kind]
	local reach = (dist or (spec and spec.dist) or 10) + Defs.REACH_SLACK
	local p = centreOf(target)
	return (hrp.Position - p).Magnitude <= reach
end

-- The toys stay open in every phase — messing about during SHOP and DEBRIEF
-- is most of the point. Only COLLAPSE closes them, because the run summary
-- should not be competing with a confetti cannon.
function Interactables:_phaseAllows(): boolean
	local phase = self.phase
	if not phase and self.round then
		local ok, p = pcall(function() return self.round.phase end)
		if ok then phase = p end
	end
	if not phase then return true end
	return phase ~= Config.PHASE.COLLAPSE
end

function Interactables:_holding(plr: Player, toolName: string): Tool?
	local char = plr.Character
	if not char then return nil end
	local t = char:FindFirstChild(toolName)
	if t and t:IsA("Tool") then return t end
	return nil
end

-- ═══════════════════════════════════════════════════════════════════════
-- REQUEST ROUTING
-- ═══════════════════════════════════════════════════════════════════════

function Interactables:_onRequest(plr: Player, req: any)
	if typeof(req) ~= "table" then return end
	local kind = req.kind
	-- the coffee tray is admitted by its own set (see EVENT_KIND); the pen
	-- never arrives here — the pitchman's prompt is server-side
	local isEvent = typeof(kind) == "string" and EVENT_KIND[kind] == true
	if not isEvent and not Defs.isKind(kind) then return end
	if not self:_spend(plr) then return end
	if not self:_phaseAllows() then return end

	-- S1 (2026-10-05): a whole slot number in range and a short act string;
	-- NaN / huge / fractional slots and megabyte acts are dropped here
	local slot = tonumber(req.slot) or 1
	if slot ~= slot or slot ~= math.floor(slot) or slot < 1 or slot > 256 then return end
	local act = typeof(req.act) == "string" and req.act or "use"
	if #act > 16 then return end

	if isEvent then
		self:_takeCoffee(plr, false)
		return
	end

	if kind == ID.MONEY_GUN then
		self:_moneyGun(plr, act)
	elseif kind == ID.CASH_COUNTER then
		self:_feedCounter(plr, slot)
	elseif kind == ID.NEWSPAPER then
		self:_newspaper(plr, slot, act)
	elseif kind == ID.HOOP then
		self:_hoop(plr, slot, act, req.held) -- HOOP v2 (2026-10-14): charge / shoot (held) / cancel / take
	elseif kind == ID.SHREDDER then
		self:_shred(plr, slot)
	elseif kind == ID.DESK_FLIP then
		self:_flipDesk(plr, slot)
	elseif kind == ID.VENDING then
		self:_vend(plr, slot, act)   -- act = which free snack (Config.VENDING_FREE id)
	elseif kind == ID.SNACK then
		self:_eatSnack(plr, slot)
	elseif kind == ID.CIGAR then
		self:_cigar(plr)
	elseif kind == ID.CHAMPAGNE then
		self:_champagne(plr)
	elseif kind == ID.PHONE_SLAM then
		self:_slamPhone(plr, slot)
	elseif kind == ID.BULL_RUB then
		self:_rubBull(plr, slot)
	elseif kind == ID.PUTT then
		if self.putt then self.putt:request(plr, slot, act, req.held) end -- PUTT (2026-10-15): use / charge / putt (held) / cancel / leave
	elseif kind == ID.GOLF or kind == ID.GOLF_BALL then
		-- MINI GOLF (2026-10-16): the WHOLE request (a stroke carries held, aim and at)
		if self.golf then self.golf:request(plr, slot, act, req) end
	elseif kind == ID.TOSS then
		-- PAPER TOSS (2026-10-22): the WHOLE request (a toss carries held, bin and aim); Main sets self.toss
		if self.toss then self.toss:request(plr, slot, act, req) end
	end
end

function Interactables:_fire(name: string, payload: any)
	payload.fx = name
	self.effect:FireAllClients(payload)
end

-- ═══════════════════════════════════════════════════════════════════════
-- 1. FLEX MONEY GUN
--
-- It does absolutely nothing. It costs no Bank, grants no advantage, moves
-- no price. That is the joke and it is also the compliance boundary — the
-- moment a cosmetic touches the market, DESIGN §10a rule 3 breaks and the
-- whole two-currency defence goes with it.
--
-- The bills themselves are rendered by each client out of a pool of exactly
-- MAX_BILLS anchored, collision-free parts. The server never spawns one: it
-- authorises a burst and the clients draw it. That is what makes the cap
-- absolute — four players on the trigger produce the same 220 parts as one.
-- The ring below mirrors that pool so the server knows, and can say in the
-- log, exactly how many bills are alive.
-- ═══════════════════════════════════════════════════════════════════════

function Interactables:_moneyGun(plr: Player, act: string)
	if act == "up" then
		self.firing[plr.UserId] = nil
		return
	end
	if act ~= "down" then return end
	local tool = self:_holding(plr, "MGN_MoneyGun")
	if not tool then return end
	if not self:_owns(plr, "MONEY_GUN") then return end
	self.firing[plr.UserId] = { player = plr, nextShot = 0 }
end

function Interactables:_billsAuthorised(n: number)
	local now = os.clock()
	for _ = 1, n do
		self.billHead = (self.billHead % Defs.CAPS.BILLS) + 1
		self.billRing[self.billHead] = now
	end
end

function Interactables:_liveBills(): number
	local now = os.clock()
	local cutoff = now - TUNE.MONEY_GUN.BILL_LIFETIME
	local live = 0
	for _, t in ipairs(self.billRing) do
		if t > cutoff then live += 1 end
	end
	return live
end

function Interactables:_stepMoneyGuns(dt: number)
	local now = os.clock()
	for userId, state in pairs(self.firing) do
		local plr = state.player :: Player
		if plr.Parent ~= Players then
			self.firing[userId] = nil
			continue
		end
		local tool = self:_holding(plr, "MGN_MoneyGun")
		local hrp = rootPartOf(plr)
		if not tool or not hrp then
			self.firing[userId] = nil
			continue
		end
		if now < state.nextShot then continue end
		state.nextShot = now + TUNE.MONEY_GUN.FIRE_RATE

		-- Muzzle and aim come from the CHARACTER, not from anything the
		-- client said. There is no client aim vector to forge.
		local muzzle = hrp.CFrame * CFrame.new(0.9, 1.35, -1.35)
		local dir = (hrp.CFrame.LookVector + Vector3.yAxis * 0.55).Unit

		local n = TUNE.MONEY_GUN.BILLS_PER_SHOT
		self:_billsAuthorised(n)
		self:_fire(FX.MONEY_SHOT, {
			p = muzzle.Position,
			d = dir,
			n = n,
			s = math.random(1, 1e6),
			who = plr.Name,
		})
	end

	-- sample the ring once a second; it is for the log, not for gameplay
	self.billSampleAt += dt
	if self.billSampleAt >= 1 then
		self.billSampleAt = 0
		local live = self:_liveBills()
		if live > self.billPeak then self.billPeak = live end
	end
end

-- ═══════════════════════════════════════════════════════════════════════
-- 2. CASH COUNTING MACHINE
-- ═══════════════════════════════════════════════════════════════════════

function Interactables:_feedCounter(plr: Player, slot: number)
	local c = self.counters[slot]
	if not c then return end
	if not self:_near(plr, c.model, ID.CASH_COUNTER) then return end
	if c.counting then
		self.effect:FireClient(plr, { fx = FX.DENIED, reason = "COUNTER BUSY" })
		return
	end
	if not self:_cooled(plr, ID.CASH_COUNTER) then return end

	local T = TUNE.CASH_COUNTER
	local maxNotes = math.floor(T.MAX_PER_FEED / T.NOTE_VALUE)
	local notes = math.clamp(math.random(BUNDLE_MIN_NOTES, BUNDLE_MAX_NOTES), 1, maxNotes)

	c.counting = true
	c.notes = notes
	c.counted = 0
	c.by = plr

	c.model:SetAttribute("BSCounting", true)
	local duration = notes / T.NOTES_PER_SECOND
	self:_fire(FX.COUNT_BEGIN, {
		slot = slot,
		notes = notes,
		noteValue = T.NOTE_VALUE,
		duration = duration,
		startTotal = c.total,
		who = plr.Name,
	})
end

function Interactables:_stepCounters(dt: number)
	local T = TUNE.CASH_COUNTER
	for _, c in ipairs(self.counters) do
		if not c.counting then continue end
		c.counted += T.NOTES_PER_SECOND * dt
		if c.counted >= c.notes then
			-- The total is the honest arithmetic. Every note that went in is
			-- in this number, and the client SNAPS to it rather than being
			-- allowed to finish on whatever its own animation reached.
			local added = c.notes * T.NOTE_VALUE
			c.total += added
			c.counting = false
			c.counted = 0
			c.model:SetAttribute("BSCounting", false)
			c.model:SetAttribute("BSCountTotal", c.total)
			self:_fire(FX.COUNT_DONE, {
				slot = c.slot,
				total = c.total,
				added = added,
				notes = c.notes,
				who = c.by and c.by.Name or "",
			})
			c.by = nil
		end
	end
end

-- ═══════════════════════════════════════════════════════════════════════
-- 3. NEWSPAPER ON THE TOILET
-- ═══════════════════════════════════════════════════════════════════════

-- Normalises whatever the news service hands back. Lane A has not written it
-- yet, so this accepts plain strings, {text=}, {headline=} or {body=} and
-- gives up gracefully rather than erroring in front of a seated player.
function Interactables:_headlines(count: number): { string }
	local out: { string } = {}
	if self.headlineProvider then
		local ok, res = pcall(self.headlineProvider, count)
		if ok and typeof(res) == "table" then
			for _, entry in ipairs(res) do
				local s
				if typeof(entry) == "string" then
					s = entry
				elseif typeof(entry) == "table" then
					s = entry.text or entry.headline or entry.body or entry.title
				end
				if typeof(s) == "string" and #s > 0 then
					table.insert(out, (s :: string):upper())
				end
				if #out >= count then break end
			end
		end
	end
	if #out == 0 then
		for _, s in ipairs(Defs.PAPER_FALLBACK) do
			table.insert(out, s)
			if #out >= count then break end
		end
	end
	return out
end

function Interactables:_onToiletOccupant(rec: any)
	local hum = rec.seat.Occupant
	if hum then
		local char = hum.Parent
		local plr = char and Players:GetPlayerFromCharacter(char)
		if plr then
			self:_openPaper(plr, rec)
		end
	else
		-- whoever was on it has stood up; close any paper pointing at this seat
		for userId, paper in pairs(self.papers) do
			if paper.seat == rec.seat then
				self:_closePaper(userId)
			end
		end
	end
end

function Interactables:_openPaper(plr: Player, rec: any)
	self:_closePaper(plr.UserId)
	local char = plr.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then return end

	local wanted = TUNE.NEWSPAPER.HEADLINES_SHOWN * PAPER_PAGES
	local heads = self:_headlines(wanted)

	-- The paper is a real object in the room: everyone in the bathroom sees
	-- it go up. Only the reader's own client draws the text on it.
	local model = Instance.new("Model")
	model.Name = "NWS_Newspaper"
	model.Parent = self.fx

	local page = newPart("NWS_Page", Defs.SIZE.PAPER_PAGE, Defs.COLOR.cream, model)
	page.Massless = true
	page.Anchored = false
	local spine = newPart("NWS_Spine", Vector3.new(0.06, Defs.SIZE.PAPER_PAGE.Y, 0.10), Defs.COLOR.beige_dark, model)
	spine.Massless = true
	spine.Anchored = false

	page.CFrame = hrp.CFrame * CFrame.new(0, 0.55, -1.25) * CFrame.Angles(math.rad(-14), 0, 0)
	spine.CFrame = page.CFrame * CFrame.new(0, 0, 0.04)

	local w1 = Instance.new("WeldConstraint")
	w1.Part0 = hrp
	w1.Part1 = page
	w1.Parent = page
	local w2 = Instance.new("WeldConstraint")
	w2.Part0 = page
	w2.Part1 = spine
	w2.Parent = spine
	-- Blender batch 19 (2026-10-17): the broadsheet over the two slabs. NWS_Page keeps the
	-- reader's SurfaceGui (the client finds it by name); it draws on an invisible part.
	if PropMesh then
		local okN, nm = pcall(PropMesh.attach, "NWP_Newspaper", page, { ref = "NWP_Sheet", at = CFrame.new(0, 0, -0.0376) })
		if okN and nm then
			page.Transparency = 1
			spine.Transparency = 1
		end
	end

	self.papers[plr.UserId] = {
		player = plr, seat = rec.seat, model = model, page = page,
		pageIndex = 1, headlines = heads, refreshAt = os.clock() + PAPER_REFRESH,
	}

	self:_fire(FX.PAPER_OPEN, {
		userId = plr.UserId,
		who = plr.Name,
		page = 1,
		pages = PAPER_PAGES,
		headlines = heads,
		shown = TUNE.NEWSPAPER.HEADLINES_SHOWN,
		turn = TUNE.NEWSPAPER.PAGE_TURN_TIME,
		live = self.headlineProvider ~= nil,
	})
end

function Interactables:_closePaper(userId: number)
	local paper = self.papers[userId]
	if not paper then return end
	self.papers[userId] = nil
	if paper.model then paper.model:Destroy() end
	self:_fire(FX.PAPER_CLOSE, { userId = userId })
end

function Interactables:_newspaper(plr: Player, slot: number, act: string)
	if act == "page" then
		local paper = self.papers[plr.UserId]
		if not paper then return end
		paper.pageIndex = (paper.pageIndex % PAPER_PAGES) + 1
		self:_fire(FX.PAPER_PAGE, {
			userId = plr.UserId, page = paper.pageIndex, turn = TUNE.NEWSPAPER.PAGE_TURN_TIME,
		})
		return
	end

	-- act == "sit". Only the server may seat a humanoid, so the client asks.
	local rec = self.seats[slot]
	if not rec then return end
	if not self:_near(plr, rec.seat, ID.NEWSPAPER) then return end
	if not self:_cooled(plr, ID.NEWSPAPER) then return end
	if rec.seat.Occupant then return end
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		rec.seat:Sit(hum)
	end
end

function Interactables:_stepPapers(_dt: number)
	local now = os.clock()
	for userId, paper in pairs(self.papers) do
		if paper.player.Parent ~= Players then
			self:_closePaper(userId)
			continue
		end
		if now >= paper.refreshAt then
			paper.refreshAt = now + PAPER_REFRESH
			local wanted = TUNE.NEWSPAPER.HEADLINES_SHOWN * PAPER_PAGES
			local fresh = self:_headlines(wanted)
			local changed = #fresh ~= #paper.headlines
			if not changed then
				for i, h in ipairs(fresh) do
					if paper.headlines[i] ~= h then
						changed = true
						break
					end
				end
			end
			if changed then
				paper.headlines = fresh
				self:_fire(FX.PAPER_NEWS, {
					userId = userId, headlines = fresh,
					shown = TUNE.NEWSPAPER.HEADLINES_SHOWN,
				})
			end
		end
	end
end

-- ═══════════════════════════════════════════════════════════════════════
-- 4. BASKETBALL HOOP
-- ═══════════════════════════════════════════════════════════════════════

function Interactables:_ballTemplate(hoop: any): BasePart
	if hoop.ballTemplate and hoop.ballTemplate.Parent then
		local c = hoop.ballTemplate:Clone()
		c.Name = "BBH_LiveBall"
		c.Anchored = false
		c.CanCollide = true
		c.CanQuery = true
		c.CanTouch = true
		c.Massless = false
		for _, ch in ipairs(c:GetChildren()) do
			if ch:IsA("ProximityPrompt") or ch:IsA("SurfaceGui") then ch:Destroy() end
		end
		c.CustomPhysicalProperties = PhysicalProperties.new(0.6, 0.35, 0.72, 1, 1)
		return c
	end
	local p = Instance.new("Part")
	p.Name = "BBH_LiveBall"
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.new(Defs.SIZE.BALL, Defs.SIZE.BALL, Defs.SIZE.BALL)
	p.Color = Defs.COLOR.orange
	p.Material = Enum.Material.SmoothPlastic
	p.CustomPhysicalProperties = PhysicalProperties.new(0.6, 0.35, 0.72, 1, 1)
	return p
end

--[[
	HOOP v3 (2026-10-15). The owner: "the ball is not a basketball, it is an
	orange". The hoop's own ball is TWO meshes: BBH_Ball (the orange body)
	and BBH_BallSeams (the black lines, 0.88 round, over the 0.84 body). The
	Tool only ever got the body. `_hoopSeams` puts a copy of the seams on a
	ball part, welded, centred as on the hoop. Nil (the plain ball) when the
	hoop has no seams mesh (the Parts placeholder hoop).
]]
function Interactables:_hoopSeams(hoop: any, ball: BasePart, anchored: boolean?): BasePart?
	local tpl = hoop and hoop.seamsTemplate
	if not (tpl and tpl.Parent) then return nil end
	local body = hoop.ballTemplate
	local seams = tpl:Clone() :: BasePart
	seams.Name = "Seams"
	for _, ch in ipairs(seams:GetChildren()) do ch:Destroy() end
	seams.Anchored = anchored == true
	seams.CanCollide = false
	seams.CanQuery = false
	seams.CanTouch = false
	seams.Massless = true
	seams.CastShadow = false
	local rel = if body and body.Parent then body.CFrame:ToObjectSpace(tpl.CFrame) else CFrame.new()
	seams.CFrame = ball.CFrame * rel
	local w = Instance.new("WeldConstraint")
	w.Part0 = ball
	w.Part1 = seams
	w.Parent = seams
	return seams
end

-- HOOP v3 (2026-10-15): the one ball Tool (TAKE A BALL and the pass back):
-- the hoop's own ball mesh as the Handle, with its seams welded on
function Interactables:_hoopBallTool(hoop: any): Tool
	local tool = makeTool("BBH_Basketball", "Basketball")
	local handle = self:_ballTemplate(hoop)
	handle.Name = "Handle"
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool
	local seams = self:_hoopSeams(hoop, handle)
	if seams then seams.Parent = tool end
	tool:SetAttribute("BSHoop", hoop.slot)
	return tool
end

--[[
	HOOP v3 (2026-10-15): ReplicatedStorage.BS_HoopBall, the ball every
	client flies (the flight, the ball over the head, the slow replay's
	ghost, a watcher's copy). A model: "Ball" (the body, anchored, the
	root) with "Seams" welded inside it. HoopShot.client clones it and moves
	the Ball; the seams ride the weld.
]]
function Interactables:_publishHoopBall(hoop: any)
	local old = ReplicatedStorage:FindFirstChild("BS_HoopBall")
	if old then old:Destroy() end
	local body = hoop.ballTemplate
	if not (body and body:IsA("BasePart")) then return end
	local m = Instance.new("Model")
	m.Name = "BS_HoopBall"
	local ball = body:Clone() :: BasePart
	ball.Name = "Ball"
	for _, ch in ipairs(ball:GetChildren()) do ch:Destroy() end
	ball.Anchored = true
	ball.CanCollide = false
	ball.CanQuery = false
	ball.CanTouch = false
	ball.CFrame = CFrame.new()
	ball.Parent = m
	m.PrimaryPart = ball
	local seams = self:_hoopSeams(hoop, ball)
	if seams then seams.Parent = ball end
	m.Parent = ReplicatedStorage
end

--[[
	HOOP v2 (2026-10-14; docs/BASKETBALL_REDESIGN_2026-10-14.md). The owner:
	the old shot "doesn't even work as intended... look at how Basketball
	Zero does it... copy it". So a shot is no longer a physics ball:

	  "charge"  the press. The server notes WHEN it arrived, nothing else.
	  "shoot"   the release, with the client's `held` seconds. The server
	            times the gap between the two remotes itself and only takes
	            the client's number if it is within HOLD_SLACK of that (the
	            latency allowance); otherwise its own wins. A "shoot" with no
	            "charge" before it is no shot.
	  aim       none. The shot goes to the nearest rim inside MAX_RANGE that
	            the shooter's chest can see (Defs.hoopPick + a raycast).
	  roll      Defs.hoopOutcome(held, dist, a server Random draw).
	  flight    FX.HOOP_SHOT to everyone; every client flies the same
	            scripted arc (Defs.hoopArc, same seed, same room numbers).
	  make      _score when the arc drops through the rim (WINDUP +
	            arc.through): the streak board, the stamp and the luck
	            (_hoopLuck -> Fortune:addLuck), exactly as before.
	  return    HOOP v3 (2026-10-15): the Tool LEAVES on the shot (off the
	            body and out of the hotbar, its slot kept by Inventory.hold)
	            and a fresh ball is given back into that slot after the pass
	            back. Walked off further than RETURN_MAX_DIST, a new body,
	            or gone: nothing comes back.

	The 2026-10-11 physics path (_spawnBall, _pickUpBall, the ball step in
	_stepHoops, the 4-ball cap, HOOP_BALL's PICK UP) is removed, not parked.
]]
local ATTR_FLYING = "BSHoopFlying"

local function shotTune(): any
	return (TUNE.HOOP :: any).SHOT or {}
end

-- what a sight / ceiling / floor ray ignores: every character, the toys'
-- own FX folders, and the hoop itself (the rim, its colliders, the net)
function Interactables:_hoopRayParams(hoop: any): RaycastParams
	local ex: { Instance } = { self.fx }
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then table.insert(ex, p.Character) end
	end
	if hoop and hoop.model then table.insert(ex, hoop.model) end
	local lfx = Workspace:FindFirstChild("BrokeStreet_LocalFX")
	if lfx then table.insert(ex, lfx) end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ex
	params.RespectCanCollide = true -- the net, the rim mesh and the dressing are non-colliding on purpose
	params.IgnoreWater = true
	return params
end

function Interactables:_hoopSight(chest: Vector3, hoop: any): boolean
	if not (hoop and hoop.rim and hoop.rim.Parent) then return false end
	local rim = hoop.rim.Position
	return Workspace:Raycast(chest, rim - chest, self:_hoopRayParams(hoop)) == nil
end

-- The room around a shot: the ceiling over its middle (the apex stays
-- under it) and the floor under the rim (where a miss bounces).
function Interactables:_hoopRoom(hoop: any, from: Vector3, rim: Vector3, feetY: number): (number?, number)
	local S = shotTune()
	local params = self:_hoopRayParams(hoop)
	-- HOOP v2 (2026-10-15): the lowest ceiling over the shot's line, not just
	-- over its middle: the top of a long shot now sits nearer the rim
	-- (Defs.hoopArc MIN_ENTRY), under whatever light panel hangs there
	local ceil: number? = nil
	for _, k in ipairs({ 0.3, 0.5, 0.7, 0.85 }) do
		local p = from:Lerp(rim, k)
		local up0 = Vector3.new(p.X, math.max(from.Y, rim.Y) + 0.3, p.Z)
		local up = Workspace:Raycast(up0, Vector3.new(0, (S.APEX_MAX or 9) + (S.CEILING_CLEAR or 1.2) + 2, 0), params)
		if up and (ceil == nil or up.Position.Y < ceil) then ceil = up.Position.Y end
	end
	local down = Workspace:Raycast(rim, Vector3.new(0, -40, 0), params)
	return ceil, (if down then down.Position.Y else feetY)
end

-- HOOP v3 (2026-10-15): setBallShown (the Tool hidden while its ball flew)
-- is gone: the Tool itself leaves now (_hoopLetGo / _hoopGiveBack).

function Interactables:_hoop(plr: Player, slot: number, act: string, held: any)
	if act == "charge" then
		local tool = self:_holding(plr, "BBH_Basketball")
		if not tool or tool:GetAttribute(ATTR_FLYING) then return end
		self.hoopChargeAt[plr.Name] = os.clock()
		return
	elseif act == "cancel" then
		self.hoopChargeAt[plr.Name] = nil
		return
	elseif act == "shoot" then
		self:_hoopShoot(plr, held)
		return
	end

	-- act == "take"
	local hoop = self.hoops[slot]
	if not hoop then return end
	if not self:_near(plr, hoop.model, ID.HOOP) then return end
	if not self:_cooled(plr, ID.HOOP) then return end
	local backpack = plr:FindFirstChildOfClass("Backpack")
	if not backpack then return end
	if self:_holding(plr, "BBH_Basketball") or self:_carries(plr, "BBH_Basketball") then return end -- OCT6 F4: the bag too
	-- HOOP v3 (2026-10-15): your ball is in the air; it is coming back
	if self.hoopAway[plr.Name] then return end

	local tool = self:_hoopBallTool(hoop)
	-- OCT6 F4: one ball, a slot like anything else (HOTBAR FULL refuses it).
	-- (2026-10-21): never refused: TAKE A BALL puts it in the hand, and with
	-- three things carried the held one goes in THE BAG (Inventory's swap).
	self:_giveTool(plr, tool, { unique = true, equip = true })
end

function Interactables:_hoopShoot(plr: Player, held: any)
	local S = shotTune()
	local now = os.clock()
	local t0 = self.hoopChargeAt[plr.Name]
	self.hoopChargeAt[plr.Name] = nil
	if not t0 then return end
	local tool = self:_holding(plr, "BBH_Basketball")
	if not tool or tool:GetAttribute(ATTR_FLYING) then return end
	local hrp = rootPartOf(plr)
	if not hrp then return end
	if now - (self.hoopShotAt[plr.Name] or -math.huge) < (TUNE.HOOP.SHOT_COOLDOWN or 0.35) then return end

	-- THE HOLD. The server's own clock between the press and the release
	-- packets is the truth; the client's `held` (its own clock, free of
	-- network jitter) is taken only when it agrees to within HOLD_SLACK.
	local served = now - t0
	local claimed = tonumber(held)
	local h = Defs.hoopHold(claimed, served)
	if h < (S.TAP_TIME or 0.12) then return end -- a tap is no shot

	-- THE TARGET. Feet on the floor (the make's distance is measured from
	-- here, horizontally, as it always was), chest for the look at the rim.
	local hum = hrp.Parent and hrp.Parent:FindFirstChildOfClass("Humanoid")
	local drop = hrp.Size.Y / 2 + (if hum then hum.HipHeight else 2)
	local feet = hrp.Position - Vector3.new(0, drop, 0)
	-- the client hops on release, so the body may already be in the air:
	-- the feet go back down on the floor under them (the tape is drawn there)
	local ground = Workspace:Raycast(hrp.Position, Vector3.new(0, -(drop + 6), 0), self:_hoopRayParams(nil))
	if ground then feet = Vector3.new(feet.X, ground.Position.Y, feet.Z) end
	local chest = feet + Vector3.new(0, drop + 1.5, 0)
	local rims: { Vector3 } = {}
	for i, hp in ipairs(self.hoops) do
		rims[i] = if hp.rim and hp.rim.Parent then hp.rim.Position else Vector3.new(0 / 0, 0, 0)
	end
	local idx, dist, why = Defs.hoopPick(feet, rims, function(i: number): boolean
		return self:_hoopSight(chest, self.hoops[i])
	end)
	if not idx then
		self.effect:FireClient(plr, { fx = FX.HOOP_NOPE, why = why, dist = if dist < math.huge then dist else nil })
		return
	end
	self.hoopShotAt[plr.Name] = now
	local hoop = self.hoops[idx]
	dist = math.floor(dist * 10 + 0.5) / 10

	local outcome, side, grade = Defs.hoopOutcome(h, dist, self.hoopRng:NextNumber())
	local seed = self.hoopRng:NextInteger(1, 1073741823)
	local rimPos = hoop.rim.Position
	local look = Vector3.new(rimPos.X - hrp.Position.X, 0, rimPos.Z - hrp.Position.Z)
	local facing = if look.Magnitude > 0.05 then look.Unit else hrp.CFrame.LookVector
	-- over the head at the top of the hop: where every client's ball starts
	local from = feet + Vector3.new(0, drop + 2.6, 0) + facing * 0.5
	local ceilingY, floorY = self:_hoopRoom(hoop, from, rimPos, feet.Y)
	local shape = hoop.shape or {}
	local arc = Defs.hoopArc(from, rimPos, outcome, side, seed, {
		ceilingY = ceilingY, floorY = floorY, outward = hoop.outward,
		ring = shape.ring, tube = shape.tube, board = shape.board, -- HOOP v2 (2026-10-15): the real ring and board
	})
	local windup = S.WINDUP or 0.18

	-- HOOP v3 (2026-10-15), the owner: "the ball should not stay in
	-- inventory when shot, it has to leave the person". The Tool goes, off
	-- the body AND out of the hotbar; its slot is kept free for the pass
	-- back (Inventory.hold), which gives a fresh ball into the same slot.
	local away = self:_hoopLetGo(plr, tool, hoop)
	away.dist = dist -- (2026-10-21): a deep shot's ball still comes back (see _hoopGiveBack)
	local net = hoop.model and hoop.model:FindFirstChild("BBH_Net", true)
	self:_fire(FX.HOOP_SHOT, {
		who = plr.Name,               -- Player.Name: identity; clients render DisplayName
		slot = hoop.slot,
		from = from,
		rim = rimPos,
		outcome = outcome,
		side = side,
		grade = grade,
		seed = seed,
		ceilingY = ceilingY,
		floorY = floorY,
		outward = hoop.outward,
		ring = shape.ring,            -- HOOP v2 (2026-10-15): the measured ring / board, so every client
		tube = shape.tube,            -- draws the arc the server timed
		board = shape.board,
		windup = windup,
		dist = dist,
		held = h,
		net = if net and net:IsA("BasePart") then net else nil,
	})
	-- verify by measuring (the redesign's step 6): one line per shot in Studio
	if RunService:IsStudio() then
		print(("[Hoop] %s held %.3f (client %s, server %.3f) err %+.3f half %.3f dist %.1f -> %s %s %s"):format(
			plr.Name, h, tostring(claimed), served, h - Defs.hoopGreenAt(), Defs.hoopGreenHalf(dist), dist, grade, outcome, side))
	end

	if arc.through then
		local born = now + windup
		task.delay(windup + (arc.through :: number), function()
			if not (hoop.rim and hoop.rim.Parent) then return end
			-- the slow replay: only the long ones, and not every time
			local replay = false
			if dist >= (S.REPLAY_MIN_DIST or 28) and os.clock() - (self.hoopReplayAt[plr.Name] or -math.huge) >= (S.REPLAY_COOLDOWN or 20) then
				replay = true
				self.hoopReplayAt[plr.Name] = os.clock()
			end
			self:_score(hoop, {
				throwerName = plr.Name,
				origin = feet,
				launch = from,
				born = born,
				seed = seed,
				replay = replay,
				outcome = outcome, -- HOOP v3 (2026-10-15): for the callout and the board
				grade = grade,
			})
		end)
	else
		-- HOOP v3 (2026-10-15): a miss ends your own run of makes, and the
		-- board's LAST line says so, when the ball gets there
		task.delay(windup + arc.flight, function()
			if plr.Parent then plr:SetAttribute("BSHoopStreak", 0) end
			self:_hoopLastShot(hoop, plr.Name, dist, outcome)
		end)
	end

	-- THE RETURN: the pass back lands, and a fresh ball is in the hand
	task.delay(windup + arc.total + (S.RETURN_TIME or 0.6), function()
		self:_hoopGiveBack(plr, away, arc.rest)
	end)
end

-- HOOP v3 (2026-10-15): the Tool leaves the shooter for the flight. The
-- slot it was in stays free for it (Inventory.hold sets the player's
-- BSHotbarAway; the client's hotbar keeps that slot empty). Returns the
-- record the return reads.
function Interactables:_hoopLetGo(plr: Player, tool: Tool, hoop: any): any
	self.hoopAwayToken += 1
	local away = {
		token = self.hoopAwayToken,
		slot = tonumber(tool:GetAttribute("BSSlot")),
		char = plr.Character,
		hoop = hoop,
	}
	self.hoopAway[plr.Name] = away
	local gone = false
	if Inventory and away.slot then
		local ok = pcall(function()
			Inventory.hold(plr, "BBH_Basketball", away.slot)
			for _, t in ipairs(Inventory.detach(plr, "BBH_Basketball")) do t:Destroy() end
		end)
		gone = ok and tool.Parent == nil
	end
	if not gone then tool:Destroy() end
	return away
end

-- HOOP v3 (2026-10-15): the pass back. A fresh ball into the kept slot, in
-- the hand if the hand is empty (a player who picked something else up
-- mid-flight keeps holding it). Nothing comes back to a new body (a death
-- or a reset mid-flight), to a player who left, or to one who walked
-- further than RETURN_MAX_DIST from where the ball stopped.
function Interactables:_hoopGiveBack(plr: Player, away: any, rest: Vector3?)
	if self.hoopAway[plr.Name] ~= away then return end -- a newer shot, or gone
	self.hoopAway[plr.Name] = nil
	local S = shotTune()
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = rootPartOf(plr)
	local ok = plr.Parent ~= nil and char ~= nil and char == away.char and hum ~= nil and hum.Health > 0 and root ~= nil
	if ok and rest and root then
		-- (2026-10-21): a DEEP shot rests further than RETURN_MAX_DIST from a
		-- shooter who never moved, so the reach is at least the shot's own
		-- distance plus a margin
		local reach = math.max(S.RETURN_MAX_DIST or 60, (tonumber(away.dist) or 0) + 15)
		ok = Vector3.new(root.Position.X - rest.X, 0, root.Position.Z - rest.Z).Magnitude <= reach
	end
	if not ok then
		if Inventory and plr.Parent then pcall(Inventory.unhold, plr, "BBH_Basketball") end
		return
	end
	local handFree = (char :: Model):FindFirstChildOfClass("Tool") == nil
	local tool = self:_hoopBallTool(away.hoop)
	self:_giveTool(plr, tool, { unique = true, quiet = true, equip = handFree })
	if Inventory then pcall(Inventory.unhold, plr, "BBH_Basketball") end
end

-- HOOP v3 (2026-10-15): the streak board's LAST line ("37 STUDS · SWISH")
local SHOT_WORD = { SWISH = "SWISH", RIM_IN = "ROLLED IN", RIM_OUT = "RIM OUT", AIRBALL = "AIRBALL" }
function Interactables:_hoopLastShot(hoop: any, who: string, dist: number, outcome: string?)
	local b = hoop and hoop.board
	if not b then return end
	b:SetAttribute("BSLastShot", ("%d STUDS · %s"):format(math.floor(dist + 0.5), SHOT_WORD[outcome or ""] or "SWISH"))
	b:SetAttribute("BSLastWho", who)
	b:SetAttribute("BSLastMade", outcome == "SWISH" or outcome == "RIM_IN")
end

function Interactables:_stepHoops(_dt: number)
	local now = os.clock()
	for _, hoop in ipairs(self.hoops) do
		if hoop.streak > 0 and now - hoop.lastScoreAt > TUNE.HOOP.STREAK_RESET then
			hoop.streak = 0
			if hoop.board then hoop.board:SetAttribute("BSStreak", 0) end
			self:_fire(FX.HOOP_STREAK, { slot = hoop.slot, streak = 0, best = hoop.best, who = hoop.who })
		end
	end
end

-- Trading is live: the only time luck means anything (Fortune's two-sided
-- events only roll while trading, and the bell clears the window).
function Interactables:_tradingLive(): boolean
	local phase = self.phase
	if not phase and self.round then
		local ok, p = pcall(function() return self.round.phase end)
		if ok then phase = p end
	end
	return phase == Config.PHASE.TRADING
end

--[[
	The bonus for a make from `dist` studs by `who` (a Player.Name), 2026-10-11.
	Returns (seconds granted, why-not or nil, luck left after). Policy plus
	the one handler call, so the tests can drive it without a ball:

	  * under LUCK_MIN_DIST (a layup)           -> 0, "layup"
	  * not TRADING                              -> 0, "offclock"
	  * no handler wired (Fortune missing)       -> 0, "unwired"
	  * LUCK_BASE + LUCK_PER_STUD per stud past LUCK_MIN_DIST, capped at
	    LUCK_MAX, times LUCK_DECAY for every lucky make this player had in
	    the last LUCK_WINDOW; under LUCK_MIN_GRANT after that -> 0, "cooldown"

	Only a GRANTED make goes in the log, so a refused one does not dig the
	hole deeper. Fortune's window does not stack (it keeps the longer of the
	two), so this decay is about not REFRESHING it forever from one corner.
]]
function Interactables:_hoopLuck(who: string, dist: number): (number, string?, number?)
	local H = TUNE.HOOP :: any
	local minDist = H.LUCK_MIN_DIST or 8
	if dist ~= dist or dist < minDist then return 0, "layup", nil end
	if not self:_tradingLive() then return 0, "offclock", nil end
	local handler = self._luckHandler
	if not handler then return 0, "unwired", nil end

	local now = os.clock()
	local log = self.hoopLuckLog[who] or {}
	for k = #log, 1, -1 do
		if now - log[k] > (H.LUCK_WINDOW or 90) then table.remove(log, k) end
	end
	self.hoopLuckLog[who] = log

	local seconds = math.min((H.LUCK_BASE or 20) + (H.LUCK_PER_STUD or 2.5) * (dist - minDist), H.LUCK_MAX or 120)
	seconds *= (H.LUCK_DECAY or 0.5) ^ #log
	seconds = math.floor(seconds + 0.5)
	if seconds < (H.LUCK_MIN_GRANT or 5) then return 0, "cooldown", nil end

	local ok, left = pcall(handler, seconds)
	if not ok then
		warn("[Interactables] luck handler: " .. tostring(left))
		return 0, "unwired", nil
	end
	table.insert(log, now)
	return seconds, nil, tonumber(left)
end

-- Main hands in Fortune:addLuck through this (fn(seconds) -> luck left),
-- exactly like the bull: Interactables never requires a sibling service.
function Interactables:setLuckHandler(fn: (number) -> number?)
	self._luckHandler = fn
end

function Interactables:_score(hoop: any, ball: any): (number, number, string?)
	-- A streak belongs to whoever is keeping it going. Somebody else scoring
	-- takes the streak over rather than resetting it, because arguing about
	-- who owns the run is more fun than protecting it.
	hoop.who = ball.throwerName
	hoop.streak += 1
	hoop.lastScoreAt = os.clock()
	if hoop.streak > hoop.best then
		hoop.best = hoop.streak
		hoop.bestWho = ball.throwerName -- HOOP v3 (2026-10-15): the board names today's best
	end

	if hoop.board then
		hoop.board:SetAttribute("BSStreak", hoop.streak)
		hoop.board:SetAttribute("BSStreakBest", hoop.best)
		hoop.board:SetAttribute("BSStreakWho", hoop.who)
		hoop.board:SetAttribute("BSStreakBestWho", hoop.bestWho or "")
	end
	-- HOOP v3 (2026-10-15): your own run of makes (a miss resets it), for
	-- the board's YOU line; each client reads its own player's attribute
	local shooter = Players:FindFirstChild(ball.throwerName)
	if shooter and shooter:IsA("Player") then
		shooter:SetAttribute("BSHoopStreak", (tonumber(shooter:GetAttribute("BSHoopStreak")) or 0) + 1)
	end

	-- 2026-10-11: HOW it went in. Horizontal studs from the shooter's feet at
	-- release to the rim, the tier that names it, and the luck it bought.
	local rimPos = hoop.rim.Position
	local origin: Vector3 = ball.origin or ball.launch or rimPos
	local dist = Vector3.new(rimPos.X - origin.X, 0, rimPos.Z - origin.Z).Magnitude
	dist = math.floor(dist * 10 + 0.5) / 10
	local tierIndex, tier = Defs.hoopTier(dist)
	local luck, noLuck, luckLeft = self:_hoopLuck(ball.throwerName, dist)
	self:_hoopLastShot(hoop, ball.throwerName, dist, ball.outcome or "SWISH")

	local net = hoop.model and hoop.model:FindFirstChild("BBH_Net", true)
	self:_fire(FX.HOOP_SCORE, {
		slot = hoop.slot,
		streak = hoop.streak,
		best = hoop.best,
		who = hoop.who,               -- Player.Name: identity; clients render DisplayName
		at = rimPos,
		origin = origin,
		dist = dist,
		tier = tierIndex,
		label = tier.label,
		luck = luck,
		noLuck = noLuck,
		luckLeft = luckLeft,
		-- HOOP v2 (2026-10-14): no sampled path; the client replays the
		-- scripted arc it already flew (HOOP_SHOT with this seed)
		seed = ball.seed,
		replay = ball.replay == true,
		flight = os.clock() - (ball.born or os.clock()),
		outward = hoop.outward,
		outcome = ball.outcome,       -- HOOP v3 (2026-10-15): SWISH / RIM_IN, and the release grade,
		grade = ball.grade,           -- for the shooter's callout and the net's VFX
		net = if net and net:IsA("BasePart") then net else nil,
	})
	return dist, luck, noLuck
end

-- ═══════════════════════════════════════════════════════════════════════
-- 5. PAPER SHREDDER
-- Destroying evidence genuinely helps, a little. HEAT_RELIEF leaves through
-- the handler Main installs; this service does not know the Heat service
-- exists and must not learn.
-- ═══════════════════════════════════════════════════════════════════════

function Interactables:_shred(plr: Player, slot: number)
	local s = self.shredders[slot]
	if not s then return end
	if not self:_near(plr, s.model, ID.SHREDDER) then return end
	local now = os.clock()
	if now < s.busyUntil then return end
	if not self:_cooled(plr, ID.SHREDDER) then return end
	s.busyUntil = now + TUNE.SHREDDER.SHRED_TIME

	-- a real sheet, visibly fed in, so the shred has something to be about
	if #self.documents < Defs.CAPS.DOCUMENTS then
		local doc = newPart("SHR_Document", Defs.SIZE.DOCUMENT, Defs.COLOR.white, self.fx)
		local throat = s.throat
		doc.CFrame = throat.CFrame * CFrame.Angles(math.rad(90), 0, 0) + Vector3.new(0, 0.85, 0)
		table.insert(self.documents, { part = doc, at = throat.CFrame, born = now })
		local goal = CFrame.new(throat.Position) * (doc.CFrame - doc.Position)
		-- PLACEHOLDERS (2026-10-15): the sneeze's Blender sheet (SNZ_PaperSheet,
		-- as Bodies uses it) skins the block; Rx(90) lays its long Z along the
		-- block's Y. A weld cannot shrink with the block, so the skin fades
		-- out as it goes in. The white block stays as the fallback.
		local skin = if PropMesh
			then select(2, pcall(PropMesh.attach, "SNZ_PaperSheet", doc,
				{ ref = "SNZ_PaperPage", at = CFrame.Angles(math.rad(90), 0, 0), hide = true }))
			else nil
		if typeof(skin) == "Instance" then
			for _, p in ipairs(PropMesh.parts(skin)) do
				TweenService:Create(p, TweenInfo.new(TUNE.SHREDDER.SHRED_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
					{ Transparency = 1 }):Play()
			end
		end
		TweenService:Create(doc, TweenInfo.new(TUNE.SHREDDER.SHRED_TIME, Enum.EasingStyle.Linear), {
			CFrame = goal,
			Size = Vector3.new(Defs.SIZE.DOCUMENT.X, 0.05, Defs.SIZE.DOCUMENT.Z),
		}):Play()
		Debris:AddItem(doc, DOC_LIFETIME)
	end

	self:_fire(FX.SHRED, {
		slot = slot,
		at = s.throat.Position,
		confetti = TUNE.SHREDDER.CONFETTI,
		duration = TUNE.SHREDDER.SHRED_TIME,
		who = plr.Name,
	})

	self:_relieveHeat(plr, TUNE.SHREDDER.HEAT_RELIEF)
end

--[[
	The ONLY mechanical effect in this file, and it deliberately leaves the
	building. This service does not own Heat and must not learn how it works,
	so the amount goes out through a handler somebody else installed.

	Two calling conventions are tried because Lane A and Lane D were written
	at the same time: (amount, whoName) first, then (player, amount). If both
	throw, or nothing is wired, shredding stays purely cosmetic and says so
	once — which is a fine outcome, just a less useful one.
]]
function Interactables:_relieveHeat(plr: Player, amount: number)
	local fn = self.heatRelief
	if fn then
		local ok = pcall(fn, amount, plr.Name)
		if ok then return end
		ok = pcall(fn, plr, amount)
		if ok then return end
		warn("[Interactables] heat handler rejected both (amount, name) and (player, amount)")
		return
	end

	-- Last resort: Main handed us the Heat service itself. Reaching into
	-- another lane's service is not this file's business, so it is attempted
	-- by convention only, logged loudly, and never assumed to have worked.
	local heat = self.heatService
	if heat then
		for _, method in ipairs({ "relieve", "relieveHeat", "reduce", "cool" }) do
			local f = (heat :: any)[method]
			if typeof(f) == "function" then
				local ok = pcall(f, heat, amount, plr.Name)
				if ok then
					if not self.heatWarned then
						self.heatWarned = true
						warn(("[Interactables] no heat handler wired; falling back to heat:%s(). " ..
							"Prefer interact:setHeatHandler(fn) in Main."):format(method))
					end
					return
				end
			end
		end
	end

	if not self.heatWarned then
		self.heatWarned = true
		warn("[Interactables] shredder has no heat handler wired — " ..
			"setHeatHandler() is unset, so shredding is cosmetic only")
	end
end

-- ═══════════════════════════════════════════════════════════════════════
-- 6. DESK FLIP
-- ═══════════════════════════════════════════════════════════════════════

function Interactables:_flipDesk(plr: Player, slot: number)
	local d = self.desks[slot]
	if not d then return end
	if d.flipped or d.phoneBusy then return end
	-- playtest W1: THE SNEEZE has this desk upside down until the bell (Bodies)
	if d.station:GetAttribute("BS_SneezeFlipped") then return end
	if not self:_near(plr, d.root, ID.DESK_FLIP) then return end
	if not self:_cooled(plr, ID.DESK_FLIP) then return end
	local hrp = rootPartOf(plr)
	if not hrp then return end

	-- Snapshot FIRST. The office has to stay usable, so the restore state is
	-- captured before a single part moves and is never derived afterwards.
	local snap = {}
	for _, p in ipairs(d.parts) do
		if p.Parent then
			table.insert(snap, {
				part = p, cf = p.CFrame, anchored = p.Anchored,
				canCollide = p.CanCollide, massless = p.Massless,
				canQuery = p.CanQuery, canTouch = p.CanTouch,
			})
		end
	end
	d.snapshot = snap
	d.flipped = true
	d.resetAt = os.clock() + TUNE.DESK_FLIP.RESET_AFTER

	local root = d.root
	for _, entry in ipairs(snap) do
		local p = entry.part
		if p ~= root then
			p.Massless = true
			weldTo(root, p)
		end
	end
	for _, entry in ipairs(snap) do
		entry.part.Anchored = false
	end
	root.Massless = false
	-- Keep simulation on the server. Left to itself the engine hands an
	-- unanchored assembly to the nearest player's client, and then the flip
	-- looks different to everybody watching it.
	pcall(function() root:SetNetworkOwner(nil) end)

	local away = d.root.Position - hrp.Position
	away = Vector3.new(away.X, 0, away.Z)
	if away.Magnitude < 0.05 then away = hrp.CFrame.LookVector end
	away = away.Unit

	-- Mostly up, a little away. A flat shove sends a desk across the room and
	-- into somebody's ankles; a launch drops it back roughly where it was.
	local dir = (Vector3.yAxis * 0.92 + away * 0.39).Unit
	local mass = root.AssemblyMass
	root:ApplyImpulse(dir * TUNE.DESK_FLIP.IMPULSE * mass)
	root:ApplyAngularImpulse(Vector3.new(
		away.Z * 14 * mass, math.random(-4, 4) * mass, -away.X * 14 * mass))

	self:_fire(FX.DESK_FLIP, { slot = slot, at = root.Position, who = plr.Name })
end

function Interactables:_restoreDesk(d: any)
	if not d.flipped then return end
	d.flipped = false
	local root = d.root
	for _, w in ipairs(root:GetChildren()) do
		if w:IsA("WeldConstraint") and w.Name == "BS_FlipWeld" then w:Destroy() end
	end
	for _, entry in ipairs(d.snapshot or {}) do
		local p = entry.part
		if p and p.Parent then
			p.Anchored = true
			p.AssemblyLinearVelocity = Vector3.zero
			p.AssemblyAngularVelocity = Vector3.zero
			p.CFrame = entry.cf
			p.CanCollide = entry.canCollide
			p.Massless = entry.massless
			p.CanQuery = entry.canQuery
			p.CanTouch = entry.canTouch
		end
	end
	d.snapshot = nil
	self:_fire(FX.DESK_RESET, { slot = d.slot, at = root.Position })
end

function Interactables:_stepDesks(_dt: number)
	local now = os.clock()
	for _, d in ipairs(self.desks) do
		if not d.flipped then continue end
		-- normal case: the timer
		if now >= d.resetAt then
			self:_restoreDesk(d)
			continue
		end
		-- failsafe: anything that found its way out of the world comes back
		-- immediately rather than waiting to be deleted at the fall height
		if d.root.Position.Y < -40 then
			self:_restoreDesk(d)
		end
	end
end

-- ═══════════════════════════════════════════════════════════════════════
-- 7. VENDING MACHINE  (cosmetic only — DESIGN §10a rule 3)
-- ═══════════════════════════════════════════════════════════════════════

local SNACK_COLOURS = { "red", "gold", "cream", "teal", "orange" }

-- 2026-10-11: the machine's free row (Config.VENDING_FREE). An unknown or
-- missing choice ("use", an old client, a test calling _vend(plr, 1)) is
-- the first row, the can: what the machine always gave.
local function freeSnackRow(choice: any): any?
	local list = (Config :: any).VENDING_FREE
	if typeof(list) ~= "table" then return nil end
	for _, r in ipairs(list) do
		if r.id == choice then return r end
	end
	return list[1]
end

function Interactables:_vend(plr: Player, slot: number, choice: string?)
	local v = self.vendors[slot]
	if not v then return end
	if not self:_near(plr, v.model, ID.VENDING) then return end
	-- OFFICE GAMES (2026-10-15): THE SHAKE. A machine lying on its front vends nothing.
	if self.vendGate and not self.vendGate(plr, slot) then return end
	if not self:_cooled(plr, ID.VENDING) then return end

	while #self.snacks >= Defs.CAPS.SNACKS do
		local oldest = table.remove(self.snacks, 1)
		if oldest and oldest.part then oldest.part:Destroy() end
	end

	local row = freeSnackRow(choice)
	local colourKey = if row and Defs.COLOR[tostring(row.colour)] then tostring(row.colour)
		else SNACK_COLOURS[math.random(1, #SNACK_COLOURS)]
	local size = if row and typeof(row.size) == "Vector3" then row.size else Defs.SIZE.SNACK
	local snack = newPart("SNK_Snack", size, Defs.COLOR[colourKey], self.fx)
	if row then snack:SetAttribute("BSVendId", tostring(row.id)) end
	snack.Anchored = false
	snack.CanCollide = true
	snack.CanQuery = true
	snack.CanTouch = true
	snack.CFrame = CFrame.new(v.flap.Position + v.outward * 0.6 + Vector3.new(0, -0.2, 0))
	snack.AssemblyLinearVelocity = v.outward * 6 + Vector3.new(0, 2, 0)
	snack:SetNetworkOwner(nil)
	-- OCT3 lane A: THE CRAWL's expired energy drink is decided here (Bodies).
	-- 2026-10-11: only out of the CAN slot (it is a can), and before the
	-- skin, because the drink brings its own can.
	local isCan = not row or row.id == "CAN"
	if self.snackVendHook and isCan then
		local okHook, err = pcall(self.snackVendHook, plr, snack)
		if not okHook then warn("[Interactables] vend hook: " .. tostring(err)) end
	end
	if row and typeof(row.model) == "string" and PropMesh and not snack:GetAttribute("BSExpired") then
		local okSkin, skin = pcall(PropMesh.attach, row.model, snack, nil)
		if okSkin and skin then snack.Transparency = 1 end
	end
	-- OFFICE GAMES (2026-10-15): THE SHAKE. A stuck snack stays in the machine;
	-- OfficeGames owns it until it drops (then adoptSnack).
	if self.vendStuckHook then
		local okStuck, stuck = pcall(self.vendStuckHook, plr, snack, v, slot)
		if okStuck and stuck == true then return end
	end

	table.insert(self.snacks, { part = snack, born = os.clock() })
	for i, s in ipairs(self.snacks) do
		self:_tag(s.part, ID.SNACK, i, s.part, false)
	end

	self:_fire(FX.VEND, { slot = slot, at = v.flap.Position, who = plr.Name })
end

function Interactables:_eatSnack(plr: Player, slot: number)
	local rec = self.snacks[slot]
	if not rec or not rec.part or not rec.part.Parent then return end
	if not self:_near(plr, rec.part, ID.SNACK) then return end
	if not self:_cooled(plr, ID.SNACK) then return end
	local at = rec.part.Position
	local attrs = rec.part:GetAttributes()
	rec.part:Destroy()
	table.remove(self.snacks, slot)
	for i, s in ipairs(self.snacks) do
		self:_tag(s.part, ID.SNACK, i, s.part, false)
	end
	self:_fire(FX.SNACK_EAT, { at = at, who = plr.Name })
	-- OCT3 lane A: what was in it (THE CRAWL)
	if self.snackEatHook then
		task.spawn(self.snackEatHook, plr, attrs)
	end
end

-- OCT3 lane A: Bodies decorates a free vend (the expired energy drink) and
-- hears what was eaten. Either may be nil.
function Interactables:setSnackHooks(vend: ((Player, BasePart) -> ())?, eat: ((Player, any) -> ())?)
	self.snackVendHook = vend
	self.snackEatHook = eat
end

-- OFFICE GAMES (2026-10-15): THE SHAKE. `gate(plr, slot)` false refuses a
-- free vend; `stuck(plr, snack, vendor, slot)` true keeps the snack out of
-- the EAT IT list. Either may be nil.
function Interactables:setVendHooks(gate: ((Player, number) -> boolean)?, stuck: ((Player, BasePart, any, number) -> boolean)?)
	self.vendGate = gate
	self.vendStuckHook = stuck
end

-- A snack that finally fell out joins the EAT IT list like any vend.
function Interactables:adoptSnack(part: BasePart)
	while #self.snacks >= Defs.CAPS.SNACKS do
		local oldest = table.remove(self.snacks, 1)
		if oldest and oldest.part then oldest.part:Destroy() end
	end
	table.insert(self.snacks, { part = part, born = os.clock() })
	for i, s in ipairs(self.snacks) do
		self:_tag(s.part, ID.SNACK, i, s.part, false)
	end
end

function Interactables:_stepSnacks(_dt: number)
	local now = os.clock()
	local dirty = false
	for i = #self.snacks, 1, -1 do
		local s = self.snacks[i]
		if not s.part or not s.part.Parent or now - s.born > SNACK_LIFETIME then
			if s.part then s.part:Destroy() end
			table.remove(self.snacks, i)
			dirty = true
		end
	end
	if dirty then
		for i, s in ipairs(self.snacks) do
			self:_tag(s.part, ID.SNACK, i, s.part, false)
		end
	end
	for i = #self.corks, 1, -1 do
		local c = self.corks[i]
		if not c.part or not c.part.Parent or now - c.born > CORK_LIFETIME then
			if c.part then c.part:Destroy() end
			table.remove(self.corks, i)
		end
	end
	for i = #self.documents, 1, -1 do
		local d = self.documents[i]
		if not d.part or not d.part.Parent or now - d.born > DOC_LIFETIME then
			table.remove(self.documents, i)
		end
	end
end

-- ═══════════════════════════════════════════════════════════════════════
-- 8. CIGAR + CHAMPAGNE — pure flex, particle-driven
-- ═══════════════════════════════════════════════════════════════════════

function Interactables:_cigar(plr: Player)
	if not self:_holding(plr, "CGR_Cigar") then return end
	if not self:_owns(plr, "CIGAR") then return end
	if not self:_cooled(plr, ID.CIGAR) then return end
	self:_fire(FX.CIGAR_PUFF, {
		userId = plr.UserId, who = plr.Name, duration = TUNE.CIGAR.PUFF_TIME,
	})
end

function Interactables:_champagne(plr: Player)
	local tool = self:_holding(plr, "CHM_Champagne")
	local cosmeticId = "CHAMPAGNE"
	-- OCT6 CIDER (2026-10-07): the round's cider pops the same way
	if not tool then
		tool = self:_holding(plr, "CDR_Cider")
		cosmeticId = "CIDER"
	end
	if not tool then return end
	if not self:_owns(plr, cosmeticId) then return end
	if not self:_cooled(plr, ID.CHAMPAGNE) then return end

	-- the cork is the only physical part of this; everything else is emitters
	local neck = tool:FindFirstChild("CHM_Neck") :: BasePart?
	if neck and #self.corks < Defs.CAPS.CORKS then
		local cork = newPart("CHM_Cork", Defs.SIZE.CORK, Defs.COLOR.beige_dark, self.fx)
		cork.Shape = Enum.PartType.Cylinder
		cork.Anchored = false
		cork.CanCollide = true
		cork.CFrame = neck.CFrame * CFrame.new(0, 0.35, 0)
		-- Blender batch 19 (2026-10-17): the popped cap over the physics cylinder (a soda cap: no cork-and-cage)
		if PropMesh then
			pcall(PropMesh.attach, "SDC_Cap", cork, { ref = "SDC_Cap", hide = true })
		end
		cork.AssemblyLinearVelocity = neck.CFrame.UpVector * 34 + Vector3.new(math.random(-3, 3), 0, math.random(-3, 3))
		cork:SetNetworkOwner(nil)
		table.insert(self.corks, { part = cork, born = os.clock() })
	end

	self:_fire(FX.CHAMPAGNE, {
		userId = plr.UserId, who = plr.Name,
		duration = TUNE.CHAMPAGNE.SPRAY_TIME,
		particles = TUNE.CHAMPAGNE.PARTICLES,
		tool = tool.Name,                      -- OCT6 CIDER: which bottle the client sprays from
		cider = cosmeticId == "CIDER" or nil,
	})
end

-- ═══════════════════════════════════════════════════════════════════════
-- ROBUX DELIVERIES (Services/Purchases.luau calls these through Main)
-- Both are cosmetic and nothing else: no Bank, no Heat, no market.
-- ═══════════════════════════════════════════════════════════════════════

--[[
	A ROUND FOR THE FLOOR. Everybody in the server gets a bottle of
	SPARKLING CIDER in the hotbar (unless they already have one), and keeps
	it for the session — it is a gift, so `_owns` says yes to CIDER for them
	from now on. (OCT6 CIDER, the owner 2026-10-07: cider, not champagne;
	alcohol sold for Robux pushes the age rating. Champagne stays a Cash
	item.) Returns how many bottles were handed out.
]]
function Interactables:giveRound(_buyer: Player): number
	local template = self.toolTemplates.CIDER
	if not template then return 0 end
	local given = 0
	for _, plr in ipairs(Players:GetPlayers()) do
		local g = self.gifts[plr.UserId] or {}
		self.gifts[plr.UserId] = g
		g.CIDER = true
		local backpack = plr:FindFirstChildOfClass("Backpack")
		if backpack then
			-- OCT6 F4: through the hotbar; a paid gift never vanishes, so a
			-- full hotbar puts it in the bag (with the toast)
			if not self:_carries(plr, template.Name) then
				self:_giveTool(plr, template:Clone(), { overflow = "bag" })
			end
			given += 1
		end
	end
	return given
end

--[[
	M1 (2026-10-05): LEND a tool for as long as a pass says so (GOLD FLEX
	lends the money gun, so the pass always delivers what it says). The
	gift flag makes `_owns` (and the money gun's own fire check) say yes;
	the tool goes in the backpack if it is not there. `on == false` takes
	the flag back and the tool with it, unless the player owns it some other
	way (bought with Cash, or ownership not enforced). Nothing is saved.
]]
function Interactables:lend(plr: Player, cosmeticId: string, on: boolean?): boolean
	local template = self.toolTemplates[cosmeticId]
	if on == false then
		local g = self.gifts[plr.UserId]
		if g then g[cosmeticId] = nil end
		if template and not self:_owns(plr, cosmeticId) then
			-- OCT6 F4: the bag and the stack too
			if Inventory then pcall(Inventory.remove, plr, template.Name) end
			local places: { Instance } = {}
			local bp = plr:FindFirstChildOfClass("Backpack")
			if bp then table.insert(places, bp) end
			if plr.Character then table.insert(places, plr.Character) end
			for _, where in ipairs(places) do
				local t = where:FindFirstChild(template.Name)
				if t then t:Destroy() end
			end
		end
		return true
	end
	if not template then return false end
	local g = self.gifts[plr.UserId] or {}
	self.gifts[plr.UserId] = g
	g[cosmeticId] = true
	local backpack = plr:FindFirstChildOfClass("Backpack")
	if not backpack then return false end
	-- OCT6 F4: through the hotbar; a full one puts the gun in the bag
	if not self:_carries(plr, template.Name) then
		local clone = template:Clone()
		self:_personalise(plr, clone)
		self:_giveTool(plr, clone, { overflow = "bag" })
	end
	return true
end

--[[
	THE SNACK. The one you pressed, as a Tool in your hand, named on the
	tooltip. Click to eat: it plays the same SNACK_EAT the free machine snack
	plays, and is gone. `spec` is a row of Config.PURCHASES.SNACKS.
]]
-- PLACEHOLDERS (2026-10-15): which free-snack mesh a bought snack wears.
-- A row's own `model` wins; else a bag (crisps, pretzels, peanuts) or a
-- bar-sized pack (chocolate, mints, gum). Unknown ids fall back by name.
local BOUGHT_SNACK_MODEL = {
	A1 = "SNK_ChipsBag", A2 = "SNK_ChipsBag", A3 = "SNK_Bar",
	B1 = "SNK_ChipsBag", B2 = "SNK_Bar", B3 = "SNK_Bar",
}
local function boughtSnackModel(spec: any): string?
	if typeof(spec.model) == "string" then return spec.model end
	local m = BOUGHT_SNACK_MODEL[tostring(spec.id)]
	if m then return m end
	local n = string.lower(tostring(spec.name or ""))
	if n:find("bar", 1, true) or n:find("mint", 1, true) or n:find("gum", 1, true) then return "SNK_Bar" end
	if n:find("can", 1, true) or n:find("drink", 1, true) or n:find("soda", 1, true) then return "SNK_Can" end
	return "SNK_ChipsBag"
end

function Interactables:giveSnack(plr: Player, spec: any): boolean
	if typeof(spec) ~= "table" then return false end
	local backpack = plr:FindFirstChildOfClass("Backpack")
	if not backpack then return false end
	local name = tostring(spec.name or "Snack")
	local tool = makeTool("SNK_" .. tostring(spec.id or "Snack"), ("%s  %s"):format(tostring(spec.id or ""), name))
	tool:SetAttribute("BSSnack", tostring(spec.id or ""))
	tool:SetAttribute("BSLabel", name) -- OCT6 F4: two of the same snack stack (key = the tool name)
	local colour = Defs.COLOR[tostring(spec.colour)] or Defs.COLOR.gold
	local handle = toolPart(tool, "Handle", Defs.SIZE.SNACK, colour, CFrame.new(), true)
	handle.Anchored = false
	-- PLACEHOLDERS (2026-10-15): the free snacks' meshes (SNK_*) skin the
	-- Handle, picked by the snack's kind; the coloured block is the fallback.
	local model = boughtSnackModel(spec)
	if model and PropMesh then
		local okSkin, skin = pcall(PropMesh.attach, model, handle, nil)
		if okSkin and skin then handle.Transparency = 1 end
	end
	tool.Grip = CFrame.new(0, -0.15, 0)
	local eaten = false
	tool.Activated:Connect(function()
		if eaten then return end
		eaten = true
		local at = handle.Position
		self:_fire(FX.SNACK_EAT, { at = at, who = plr.Name })
		tool:Destroy()
	end)
	-- straight into the hand, which is what "you can hold it" means.
	-- OCT6 F4: it was PAID for, so a full hotbar puts it in the bag (toast);
	-- a second of the same snack stacks on the first.
	local ok = self:_giveTool(plr, tool, { equip = true, overflow = "bag", unique = false })
	return ok
end

-- ═══════════════════════════════════════════════════════════════════════
-- 9. PHONE SLAM + BULL RUB
-- ═══════════════════════════════════════════════════════════════════════

-- ── desk calls (DeskCalls.luau owns the calls; this owns the phones) ─────
function Interactables:phoneCount(): number
	return #self.phones
end

-- A ringing phone carries an attribute every client renders: the prompt
-- flips to ANSWER and the handset rattles. The ring itself is a looped
-- Sound on the phone so it is positional and everyone hears which desk.
function Interactables:setPhoneRinging(slot: number, on: boolean)
	local ph = self.phones[slot]
	if not ph then return end
	ph.model:SetAttribute("BSRinging", on)
	local ring = ph.handset:FindFirstChild("BS_Ring")
	local calls = Config.DESK_CALLS or {}
	local id = calls.RING_SOUND or 0
	if on and id and id > 0 then
		if not ring then
			ring = Instance.new("Sound")
			ring.Name = "BS_Ring"
			ring.SoundId = "rbxassetid://" .. tostring(id)
			ring.Volume = 0.8
			ring.RollOffMaxDistance = 80
			-- the bank's entry for this id: trim, volume, the SFX group
			if SoundBank then
				pcall(function()
					local name = SoundBank.use("DESK_RING")
					local d = name and SoundBank.def(name)
					if d and tonumber(d.id) == id then
						ring.Volume = tonumber(d.volume) or 0.8
						-- (2026-10-05) still positional (which desk is ringing is
						-- the point) but never faint: full volume out to `near`
						ring.RollOffMode = Enum.RollOffMode.InverseTapered
						ring.RollOffMaxDistance = tonumber(d.range) or 80
						ring.RollOffMinDistance = math.clamp(tonumber(d.near)
							or tonumber(((Config :: any).SOUND_PLAY or {}).NEAR) or 30, 1, ring.RollOffMaxDistance)
						local a, b = SoundBank.trimOf(d)
						if a and b then
							ring.PlaybackRegionsEnabled = true
							ring.PlaybackRegion = NumberRange.new(a, b)
						end
					end
					local g = SoundBank.group()
					if g then ring.SoundGroup = g end
				end)
			end
			ring.Parent = ph.handset
		end
		-- (2026-10-04) The cadence of a real desk phone: the sound plays
		-- RINGS_PER_CYCLE times back to back, then RING_PAUSE of silence,
		-- repeated until answered or missed. The owner's ring id is a
		-- single ring, so a plain loop rang once per breath.
		ring.Looped = false
		local token = {}
		ph.ringToken = token
		local model, sound = ph.model, ring
		task.spawn(function()
			local times = math.max(1, calls.RINGS_PER_CYCLE or 2)
			local pause = calls.RING_PAUSE or 1.6
			while ph.ringToken == token and model:GetAttribute("BSRinging") == true do
				for _ = 1, times do
					if ph.ringToken ~= token then return end
					if sound.PlaybackRegionsEnabled then sound.TimePosition = sound.PlaybackRegion.Min end
					sound:Play()
					-- TimeLength is 0 until the asset loads; never spin on it
					local len = if sound.TimeLength > 0 then sound.TimeLength else 1
					if sound.PlaybackRegionsEnabled then
						len = sound.PlaybackRegion.Max - sound.PlaybackRegion.Min
					end
					task.wait(len + 0.12)
				end
				task.wait(pause)
			end
		end)
	else
		ph.ringToken = nil
		if ring then ring:Stop() end
	end
end

function Interactables:setAnswerHandler(fn: (Player, number) -> boolean)
	self._answerHandler = fn
end

function Interactables:_slamPhone(plr: Player, slot: number)
	local ph = self.phones[slot]
	if not ph then return end
	-- a ringing phone is answered, not slammed
	if ph.model:GetAttribute("BSRinging") and self._answerHandler then
		if not self:_near(plr, ph.model, ID.PHONE_SLAM) then return end
		local ok, took = pcall(self._answerHandler, plr, slot)
		if ok and took then return end
	end
	if ph.busy then return end
	if not self:_near(plr, ph.model, ID.PHONE_SLAM) then return end
	if not self:_cooled(plr, ID.PHONE_SLAM) then return end

	-- A flip snapshots every part on the pod, including this handset. If the
	-- two ran at once the restore would put the handset back mid-slam and it
	-- would hang in the air forever, so they lock each other out.
	for _, d in ipairs(self.desks) do
		if ph.model:IsDescendantOf(d.station) then
			if d.flipped then return end
			d.phoneBusy = true
			ph.desk = d
			break
		end
	end

	ph.busy = true
	local home = ph.home
	local lifted = home * CFrame.new(0, 0.55, 0) * CFrame.Angles(math.rad(14), 0, 0)
	local up = TweenService:Create(ph.handset, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = lifted })
	up:Play()
	up.Completed:Connect(function()
		local down = TweenService:Create(ph.handset, TweenInfo.new(0.09, Enum.EasingStyle.Quint, Enum.EasingDirection.In), { CFrame = home })
		down:Play()
		down.Completed:Connect(function()
			ph.handset.CFrame = home
			ph.busy = false
			if ph.desk then
				ph.desk.phoneBusy = false
				ph.desk = nil
			end
			self:_fire(FX.PHONE_SLAM, { slot = slot, at = ph.handset.Position, who = plr.Name })
		end)
	end)
end

function Interactables:_rubBull(plr: Player, slot: number)
	local b = self.bulls[slot]
	if not b then return end
	if not self:_near(plr, b.head, ID.BULL_RUB) then return end
	if not self:_cooled(plr, ID.BULL_RUB) then return end
	local n = (b.model:GetAttribute("BSRubs") or 0) + 1
	b.model:SetAttribute("BSRubs", n)
	-- Only the first rub of the day does anything (Fortune decides); every rub
	-- still plays, because rubbing a brass bull should always feel like it.
	local counted = false
	if self._bullHandler then
		local ok, res = pcall(self._bullHandler, plr)
		counted = ok and res == true
	end
	self:_fire(FX.BULL_RUB, { slot = slot, at = b.head.Position, count = n, who = plr.Name, counted = counted })
end

-- Main hands in Fortune:rubBull through this, so Interactables never requires
-- a sibling service.
function Interactables:setBullHandler(fn: (Player) -> boolean)
	self._bullHandler = fn
end

-- ═══════════════════════════════════════════════════════════════════════
-- 10. THE TWO EVENTS THAT PAY OUT — SELL ME THIS PEN, THE COFFEE RUN
--
-- Both rows are in Config.FORTUNE_EVENTS as `kind = "cosmetic"`: Fortune
-- rolls them, telegraphs them and prints the first banner, and then hands
-- the `land` payload here through onFortune, because what happens next
-- depends on WHO pressed the prompt and nothing in Fortune can see a
-- prompt. This is the design filter at its plainest — the event happens TO
-- the players and they have to react to each other. Nobody watches it.
--
--   THE PEN      a man in a loud suit comes up in the lift, walks to the
--                middle of the floor holding a pen up, and says SELL ME THIS
--                PEN. The prompt is on HIM. First player to use it sells it:
--                the firm is credited PEN.CREDIT of today's quota,
--                attributed to them, he says SOLD. and goes back down, and
--                everybody else is told they were too slow. Nobody inside
--                the row's duration: he says so, and leaves.
--
--                It used to be a pen on every desk with a prompt on it. The
--                owner's note on that version: she did not know what the pen
--                was. A pen on a desk is a prop; a man holding one out and
--                asking is the scene everybody already knows, and it needs
--                no explaining. The desk pens are gone entirely.
--
--   THE COFFEE   one tray by the lift. Whoever takes it cannot trade for
--                COFFEE.AWAY seconds and gets nothing. The firm gets
--                COFFEE.BONUS of quota ONCE, split across the ledger of the
--                people who stayed (see _takeCoffee for why once). Nobody
--                goes inside the row's duration and the floor takes
--                COFFEE_SPITE Heat.
--
-- Every banner goes out on MarketEvent, the remote every other event uses,
-- in the same { phase, id, label, text, blurb, tint } shape Fortune sends,
-- so Alerts draws them without knowing this file exists. The personal ones
-- ("you were too slow") are the same payload fired to one client.
--
-- NO ELEVATOR DING. The pitchman borrows the lift doors through the
-- handler Main installs — ArrestStaging:borrowDoors, the same SILENT call
-- SetPieces and Stunts use, which refuses while an arrest is running. The
-- ding is never played from here, and the doors are never touched while a
-- SetPieces visitor or the Stunts waiter has them (setDoorsBusyProvider):
-- he still comes out, he just leaves the doors alone.
-- NOBODY IS MOVED. The coffee runner stays exactly where they are; the
-- only thing taken off them is the order ticket. The pitchman walks
-- THROUGH players (ActorCollision) and never takes a camera or a control.
-- ═══════════════════════════════════════════════════════════════════════

-- The floor under Fortune's own quota read, so day one of an easy run
-- still pays a number worth a banner. Same 20,000 as Fortune:_quota.
local QUOTA_FLOOR = 20_000

--[[
	The pitchman's staging, measured against the placed floor and copied
	from SetPieces (services never require each other). STEP_OUT is the
	2.4 studs in front of the door line ArrestStaging found keeps a body
	clear of ELV_Frame; FLOOR_CENTRE (3, 0) has a clear line from the lift
	and to all four stations, which is why every visitor already walks it.

	He stands somewhere on PITCH_RING around FLOOR_CENTRE: the first spot,
	nearest the middle, where a body-sized box is empty AND no other E
	prompt is within his own reach (see _pitchSpot). Failing that, the
	clear spot furthest from every other E prompt.
]]
local STEP_OUT = 2.4
local LIFT_IN = 0.6
local FLOOR_CENTRE = Vector3.new(3, 0, 0)
local PITCH_RING = { 0, 1.5, 3, 4.5, 6 }
local PITCH_BODY = Vector3.new(2.6, 4.6, 1.8)   -- a standing adult, arm out

-- NPC_Pitchman is the cast rebuild's (NpcFactory); until it exists he is
-- an SEC_Agent in a suit nobody from the SEC would wear.
local PITCH_RIGS = { "NPC_Pitchman", "SEC_Agent" }
local PITCH_SPEED = tonumber(PEN_TUNE.WALK_SPEED) or 10
local PITCH_LINE_EVERY = tonumber(PEN_TUNE.LINE_EVERY) or 4
local PITCH_DOOR_TIME = 1.1    -- ArrestStaging's DOOR_TIME: step out as they finish
local PITCH_SOLD_HOLD = 2      -- "SOLD." stays up this long before he turns to go
local PITCH_NOBODY_HOLD = 2.5
local PITCH_ARM_RAISE = math.rad(80)   -- the arm held out in front, pen up

-- Deadpan, escalating by not escalating. The first line is the event's own
-- title; everything after it is a man who has decided to wait you out.
local PITCH_LINES = { "SELL ME THIS PEN.", "Anyone.", "It is a very good pen.", "It writes.", "I will wait." }
local PITCH_SOLD = "SOLD."
local PITCH_NOBODY = "NOBODY. INCREDIBLE."

-- Roblox's default R15 animations; a rig names its own with WalkAnim /
-- IdleAnim attributes (NpcFactory's R6 rigs do), same as SetPieces:_spawn.
local ANIM_WALK = "rbxassetid://507777826"
local ANIM_IDLE = "rbxassetid://507766666"

-- The loud suit. Mustard with a bronze windowpane check and an orange tie:
-- from the room palette (DESIGN_SYSTEM §2), and as far from the SEC's dark
-- two-piece as the palette goes.
local SUIT = {
	suit   = Color3.fromRGB(214, 160, 44),
	check  = Color3.fromRGB(118, 82, 43),
	tie    = Color3.fromRGB(230, 113, 35),
	collar = Color3.fromRGB(245, 245, 242),
	shoes  = Color3.fromRGB(32, 35, 42),
}
-- What makes SEC_Agent the SEC (rig_dump: SEC_Tie, SEC_Strap L/R,
-- SEC_Badge, SEC_Clipboard/Paper/Clip). The shirt front stays: a loud
-- jacket over a white shirt is the look.
local SEC_PROPS = { "clip", "lanyard", "badge", "board", "paper", "strap", "tie" }
local RIG_BODY = {
	HumanoidRootPart = true, Head = true, UpperTorso = true, LowerTorso = true,
	LeftUpperArm = true, LeftLowerArm = true, LeftHand = true,
	RightUpperArm = true, RightLowerArm = true, RightHand = true,
	LeftUpperLeg = true, LeftLowerLeg = true, LeftFoot = true,
	RightUpperLeg = true, RightLowerLeg = true, RightFoot = true,
	Torso = true, ["Left Arm"] = true, ["Right Arm"] = true,
	["Left Leg"] = true, ["Right Leg"] = true,
}
local SUIT_ROLE: { [string]: string } = {
	UpperTorso = "suit", LowerTorso = "suit", Torso = "suit",
	LeftUpperArm = "suit", LeftLowerArm = "suit", RightUpperArm = "suit", RightLowerArm = "suit",
	["Left Arm"] = "suit", ["Right Arm"] = "suit",
	LeftUpperLeg = "suit", LeftLowerLeg = "suit", RightUpperLeg = "suit", RightLowerLeg = "suit",
	["Left Leg"] = "suit", ["Right Leg"] = "suit",
	LeftFoot = "shoes", RightFoot = "shoes",
	LeftHand = "skin", RightHand = "skin",
}

-- The tray: 2.2 x 1.55 on the ground, cups 0.9 tall (event_kit.py).
local TRAY_BOX = Vector3.new(2.4, 1.1, 1.8)
--[[
	Where the tray may go, relative to the middle of the lift doors, door
	line along X and the floor towards -Z (the same frame SetPieces:_findLift
	uses). 3.4 either side keeps it out of the lane a visitor walks from the
	doors to FLOOR_CENTRE; 3.6 back keeps it clear of STEP_OUT and of the
	RECEPTION patch's nearer edge. First clear one wins.
]]
local TRAY_OFFSETS = {
	Vector3.new(3.4, 0, -3.6), Vector3.new(-3.4, 0, -3.6),
	Vector3.new(3.4, 0, -5.4), Vector3.new(-3.4, 0, -5.4),
}
local TRAY_FALLBACK = Vector3.new(0.69, 0, 47.67)   -- the measured door line

local function eventRow(id: string): any
	for _, e in ipairs(Config.FORTUNE_EVENTS) do
		if e.id == id then return e end
	end
	return nil
end

local function toHundred(n: number): number
	return math.floor(n / 100) * 100
end

-- Anchored, walk-through, invisible to queries: an event prop is set
-- dressing with a prompt on it, never an obstacle and never a raycast hit.
local function settle(root: Instance)
	for _, p in ipairs(partsOf(root)) do
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
	end
end

local function buildPen(model: Model)
	-- Navy barrel, gold furniture — the prop's own brief. Lies along X with
	-- its base on y = 0, like the imported one.
	local barrel = newPart("PEN_Barrel", Vector3.new(1.05, 0.156, 0.156), Defs.COLOR.navy, model)
	barrel.Shape = Enum.PartType.Cylinder
	barrel.CFrame = CFrame.new(0, 0.078, 0)
	local clip = newPart("PEN_Clip", Vector3.new(0.36, 0.03, 0.04), Defs.COLOR.gold, model)
	clip.CFrame = CFrame.new(0.22, 0.165, 0)
	local cap = newPart("PEN_Cap", Vector3.new(0.10, 0.17, 0.17), Defs.COLOR.gold, model)
	cap.Shape = Enum.PartType.Cylinder
	cap.CFrame = CFrame.new(0.48, 0.085, 0)
end

local function buildTray(model: Model)
	local tray = newPart("TRY_Tray", Vector3.new(2.20, 0.09, 1.55), Defs.COLOR.beige_dark, model)
	tray.CFrame = CFrame.new(0, 0.045, 0)
	for i, at in ipairs({ Vector2.new(-0.55, -0.38), Vector2.new(0.55, -0.38),
		Vector2.new(-0.55, 0.38), Vector2.new(0.55, 0.38) }) do
		local cup = newPart("TRY_Cup" .. i, Vector3.new(0.86, 0.58, 0.58), Defs.COLOR.white, model)
		cup.Shape = Enum.PartType.Cylinder
		cup.CFrame = CFrame.new(at.X, 0.52, at.Y) * CFrame.Angles(0, 0, math.rad(90))
		local lid = newPart("TRY_Lid" .. i, Vector3.new(0.10, 0.66, 0.66), Defs.COLOR.darker, model)
		lid.Shape = Enum.PartType.Cylinder
		lid.CFrame = CFrame.new(at.X, 0.99, at.Y) * CFrame.Angles(0, 0, math.rad(90))
	end
end

-- ── the pitchman's small helpers (copied from Stunts, not shared) ───────

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Turn toward `dir` (flat), eased by `rate` per second.
local function ease(from: Vector3, dir: Vector3, rate: number, dt: number): Vector3
	local d = flat(dir)
	if d.Magnitude < 0.01 then return from end
	local blended = from:Lerp(d.Unit, math.clamp(rate * dt, 0, 1))
	if blended.Magnitude < 0.01 then return d.Unit end
	return blended.Unit
end

-- How far the root sits above the soles, measured off the model (not half
-- the bounding box, which floats a rig whose pivot is its root part).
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

-- A flat panel welded onto a body part: the check, the tie, the collar.
local function suitPanel(m: Model, host: BasePart, name: string, size: Vector3, offset: CFrame, colour: Color3)
	local p = newPart(name, size, colour, m)
	p.Anchored = false
	p.Massless = true
	p.CastShadow = false
	p.CFrame = host.CFrame * offset
	-- A Weld with an explicit C0, NOT a WeldConstraint: a WeldConstraint
	-- records its offset when it activates, and the rig is placed (root only)
	-- before it is parented, so the panels were left 45 studs behind at the
	-- template's position and fell (measured 2026-09-29, the PenCoffee suite).
	local w = Instance.new("Weld")
	w.Part0 = host
	w.Part1 = p
	w.C0 = offset
	w.Parent = p
end

--[[
	An SEC_Agent clone, re-dressed so nobody on the floor mistakes him for
	the SEC — which would read as a raid, the opposite of the joke. The SEC
	props go, the clothing textures go (they would paint over the colours),
	and the body is coloured part by part rather than through BodyColors,
	which the Humanoid re-applies and which would glove his hands in mustard.
	Then a windowpane check front and back, a stripe down each leg, a white
	collar and an orange tie. Best effort against a rig built in Studio.
	NPC_Pitchman, when the cast rebuild installs it, comes dressed and skips
	all of this.
]]
local function dressPitchman(m: Model)
	for _, d in ipairs(m:GetDescendants()) do
		if d.Parent and not RIG_BODY[d.Name]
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
	for _, d in ipairs(m:GetChildren()) do
		if d:IsA("Shirt") or d:IsA("Pants") or d:IsA("ShirtGraphic") or d:IsA("BodyColors") then
			d:Destroy()
		end
	end
	local head = m:FindFirstChild("Head")
	local skin = if head and head:IsA("BasePart") then head.Color else Color3.fromRGB(226, 190, 158)
	for name, role in pairs(SUIT_ROLE) do
		local p = m:FindFirstChild(name)
		if p and p:IsA("BasePart") then
			p.Color = if role == "skin" then skin else (SUIT :: any)[role]
			p.Material = Enum.Material.SmoothPlastic
			if p:IsA("MeshPart") then
				-- a baked texture (or a SurfaceAppearance) would paint over the colour
				local mp: any = p
				pcall(function() mp.TextureID = "" end)
				for _, c in ipairs(p:GetChildren()) do
					if c:IsA("SurfaceAppearance") then c:Destroy() end
				end
			end
		end
	end

	local torso = m:FindFirstChild("UpperTorso") or m:FindFirstChild("Torso")
	if torso and torso:IsA("BasePart") then
		local s = torso.Size
		for _, side in ipairs({ -1, 1 }) do   -- -Z is the front
			local z = side * (s.Z / 2 + 0.02)
			for _, fx in ipairs({ -0.27, 0.27 }) do
				suitPanel(m, torso, "PEN_SuitCheck", Vector3.new(0.08, s.Y * 0.96, 0.04),
					CFrame.new(fx * s.X, 0, z), SUIT.check)
			end
			suitPanel(m, torso, "PEN_SuitCheck", Vector3.new(s.X * 0.98, 0.08, 0.04),
				CFrame.new(0, s.Y * 0.12, z), SUIT.check)
		end
		suitPanel(m, torso, "PEN_SuitCollar", Vector3.new(s.X * 0.34, s.Y * 0.12, 0.045),
			CFrame.new(0, s.Y * 0.44, -(s.Z / 2 + 0.03)), SUIT.collar)
		suitPanel(m, torso, "PEN_SuitTie", Vector3.new(s.X * 0.14, s.Y * 0.62, 0.05),
			CFrame.new(0, s.Y * 0.08, -(s.Z / 2 + 0.04)), SUIT.tie)
	end
	for _, n in ipairs({ "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "Left Leg", "Right Leg" }) do
		local p = m:FindFirstChild(n)
		if p and p:IsA("BasePart") then
			suitPanel(m, p, "PEN_SuitCheck", Vector3.new(0.08, p.Size.Y * 0.96, 0.04),
				CFrame.new(0, 0, -(p.Size.Z / 2 + 0.02)), SUIT.check)
		end
	end
end

--[[
	The right arm, held out in front. R15 lifts RightShoulder about its X;
	R6 lifts "Right Shoulder" about its Z (the joint frame is yawed 90°,
	which is why the old Animate script raised a tool arm with
	SetDesiredAngle on that axis). Both end with the hand's -Y pointing
	forward and its -Z pointing UP, which is what the pen's grip is written
	against. C0, not Transform: the Animator owns Transform every frame and
	would put the arm back down; C0 is the rest pose it animates on top of.
	Returns the hand (R15 RightHand, or the whole R6 Right Arm).
]]
local function raiseArm(m: Model): BasePart?
	local hand = m:FindFirstChild("RightHand") or m:FindFirstChild("Right Arm")
	if not hand or not hand:IsA("BasePart") then return nil end
	local r15 = hand.Name == "RightHand"
	local host = if r15 then m:FindFirstChild("RightUpperArm") else m:FindFirstChild("Torso")
	local joint = host and host:FindFirstChild(if r15 then "RightShoulder" else "Right Shoulder")
	if joint and joint:IsA("Motor6D") then
		joint.C0 = joint.C0 * (if r15 then CFrame.Angles(PITCH_ARM_RAISE, 0, 0)
			else CFrame.Angles(0, 0, PITCH_ARM_RAISE))
	elseif joint and joint:IsA("AnimationConstraint") then
		--[[
			The catalog rigs NpcFactory builds (CreateHumanoidModelFromDescription)
			use the new avatar joints: an AnimationConstraint + BallSocket per
			joint, no Motor6D (measured 2026-09-29). The rest pose lives in the
			constraint's Attachment0 on the parent part, so the raise goes there,
			exactly as it went into C0 above.
		]]
		local a0 = (joint :: any).Attachment0 :: Attachment?
		if a0 then
			PoseTag.mark(a0)
			a0.CFrame = a0.CFrame * CFrame.Angles(PITCH_ARM_RAISE, 0, 0)
		end
	end
	return hand
end

--[[
	The speech bubble: Shared/SpeechBubble (2026-10-11). The owner hated
	the old one (a navy box, gold outline, a rotated gold square for a
	tail, 22 px caps in pixels that ignored distance): "really, really
	ugly". Same names for the tests and the dev tools: the BillboardGui is
	PEN_Bubble and its text is the TextLabel "Line".
]]
local function buildBubble(host: BasePart, above: number): any
	return SpeechBubble.build(host, "", { above = above, name = "PEN_Bubble" })
end

-- Characters and this service's own litter, excluded from every placement
-- query: a player leaning on the desk is not furniture.
function Interactables:_placementParams(extra: { Instance }?): OverlapParams
	local skip: { Instance } = { self.fx }
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then table.insert(skip, p.Character) end
	end
	for _, e in ipairs(extra or {}) do table.insert(skip, e) end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = skip
	return params
end

-- The lift, read once at start while the doors are closed — same parts and
-- same moment SetPieces:_findLift reads. Read-only: the doors are not ours.
function Interactables:_findLift()
	local map = Workspace:FindFirstChild("BrokeStreet_Map")
	local furn = map and map:FindFirstChild("Furnishings")
	local elv = furn and furn:FindFirstChild("ELV_Elevator")
	local l = elv and elv:FindFirstChild("ELV_DoorL", true)
	local r = elv and elv:FindFirstChild("ELV_DoorR", true)
	if l and r and l:IsA("BasePart") and r:IsA("BasePart") then
		self.liftMid = l.Position:Lerp(r.Position, 0.5)
		self:_note(EVENT.COFFEE, "ELV_Elevator", "found in world (tray goes beside the doors)")
	else
		self:_note(EVENT.COFFEE, "ELV_Elevator", "MISSING — tray uses the measured door line")
	end
end

-- ── the pitchman: where he stands, and the body he stands in ─────────────

-- The office floor height, once, cast at the open middle of the room from
-- under the ceiling. He walks on ONE height for the whole visit: a
-- per-waypoint ray can land on a chair base or the spawn pad and float
-- him, and the room is one level (SetPieces stands everybody at y = 0).
function Interactables:_pitchFloorY(): number
	if self.pitchFloor then return self.pitchFloor end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = self:_placementParams().FilterDescendantsInstances
	params.RespectCanCollide = true
	local hit = Workspace:Raycast(Vector3.new(FLOOR_CENTRE.X, 6, FLOOR_CENTRE.Z), Vector3.new(0, -40, 0), params)
	local y = hit and hit.Position.Y or 0
	if math.abs(y) > 3 then y = 0 end
	self.pitchFloor = y
	return y
end

--[[
	Where every OTHER prompt on E is, measured now, not remembered: the
	toys tagged for Interact.client (their anchor exactly as the client
	picks it), the coffee tray if it is out, and any ProximityPrompt the
	server can see in the map ("Your PC" and friends). Prompts inside a
	player's character (an equipped tool) are not furniture and are left
	out. ProximityPrompts are OnePerButton, so this is the list his E
	prompt competes with.
]]
function Interactables:_ePromptAnchors(): { Vector3 }
	local chars: { Instance } = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then table.insert(chars, p.Character) end
	end
	local function onPlayer(inst: Instance): boolean
		for _, c in ipairs(chars) do
			if inst:IsDescendantOf(c) then return true end
		end
		return false
	end
	local out: { Vector3 } = {}
	for _, inst in ipairs(CollectionService:GetTagged(Defs.TAG)) do
		if inst:IsDescendantOf(Workspace) and not onPlayer(inst) then
			local kind = inst:GetAttribute(Defs.ATTR_KIND)
			local spec = if typeof(kind) == "string" then Defs.PROMPTS[kind] else nil
			local onE
			if spec then
				onE = spec.key == nil or spec.key == Enum.KeyCode.E
			else
				local k = inst:GetAttribute(ATTR_PROMPT_KEY)
				onE = k == nil or k == "E"
			end
			if onE then
				local anchor: BasePart? = nil
				local named = inst:GetAttribute(Defs.ATTR_PROMPT_PART)
				if typeof(named) == "string" then
					local f = if inst:IsA("BasePart") and inst.Name == named then inst
						else inst:FindFirstChild(named, true)
					if f and f:IsA("BasePart") then anchor = f end
				end
				anchor = anchor or biggestPart(inst)
				if anchor then table.insert(out, anchor.Position) end
			end
		end
	end
	for _, d in ipairs(Workspace:GetDescendants()) do
		if d:IsA("ProximityPrompt") and d.KeyboardKeyCode == Enum.KeyCode.E and not onPlayer(d) then
			local host = d.Parent
			if host and host:IsA("BasePart") then
				table.insert(out, host.Position)
			elseif host and host:IsA("Attachment") then
				table.insert(out, host.WorldPosition)
			end
		end
	end
	return out
end

--[[
	Where he stands. Rings around FLOOR_CENTRE, nearest first; a spot
	qualifies if a body-sized box on it is empty (a desk, the bull or the
	spawn pad rejects it — measured, not guessed around) AND the nearest
	other E prompt is at least his own reach away, so walking up to him
	puts HIS prompt on screen, not the bull's. Invisible non-colliding
	volumes (zones, lighting boxes) do not count as furniture. If no spot
	clears both, the empty spot with the most room; if none is empty, the
	middle. Returns the spot, the measured clearance, and whether it met
	the reach rule, for the log line and the test.
]]
function Interactables:_pitchSpot(floorY: number): (Vector3, number, boolean)
	local anchors = self:_ePromptAnchors()
	local reach = EVENT_PROMPTS[EVENT.PEN].dist
	local params = self:_placementParams()
	local function clearance(p: Vector3): number
		local best = math.huge
		for _, a in ipairs(anchors) do
			local d = flat(a - p).Magnitude
			if d < best then best = d end
		end
		return best
	end
	local function empty(p: Vector3): boolean
		local probe = CFrame.new(p + Vector3.new(0, 0.3 + PITCH_BODY.Y / 2, 0))
		for _, hit in ipairs(Workspace:GetPartBoundsInBox(probe, PITCH_BODY, params)) do
			if hit.CanCollide or hit.Transparency < 1 then return false end
		end
		return true
	end
	local bestAt: Vector3? = nil
	local bestClear = -1
	for _, r in ipairs(PITCH_RING) do
		local steps = if r == 0 then 1 else 12
		for i = 0, steps - 1 do
			local a = (i / steps) * math.pi * 2
			local at = Vector3.new(FLOOR_CENTRE.X + math.cos(a) * r, floorY, FLOOR_CENTRE.Z + math.sin(a) * r)
			if empty(at) then
				local c = clearance(at)
				if c >= reach then return at, c, true end
				if c > bestClear then bestAt, bestClear = at, c end
			end
		end
	end
	if bestAt then return bestAt, bestClear, false end
	local mid = Vector3.new(FLOOR_CENTRE.X, floorY, FLOOR_CENTRE.Z)
	return mid, clearance(mid), false
end

-- What he faces once he is standing: the middle of the four desks, read
-- from DSK_Top. If he is standing IN the middle of them, away from the lift.
function Interactables:_deskFocus(spot: Vector3): Vector3
	local sum, n = Vector3.zero, 0
	for _, d in ipairs(self.desks) do
		if d.root and d.root.Parent then
			sum += d.root.Position
			n += 1
		end
	end
	if n > 0 then
		local c = sum / n
		local at = Vector3.new(c.X, spot.Y, c.Z)
		if flat(at - spot).Magnitude >= 2 then return at end
	end
	local mid = self.liftMid or TRAY_FALLBACK
	local away = flat(spot - mid)
	if away.Magnitude < 0.01 then away = Vector3.new(0, 0, -1) end
	return spot + away.Unit * 10
end

--[[
	The rig. Cloned from ServerStorage.SetPieces (NPC_Pitchman if the cast
	rebuild has installed it, else a re-dressed SEC_Agent), scripts
	stripped, parked in Workspace.BrokeStreet_Interact. The root is
	ANCHORED and moved by CFrame (a glide, like the Stunts waiter): a
	Humanoid walk can get stuck on a chair and there is nothing about this
	that needs physics. Every part is CanCollide/CanQuery/CanTouch off and
	the whole model goes into ActorCollision's BS_Actors group, because the
	Humanoid switches its torso collision back on and CanCollide alone never
	stopped a rig blocking a player.
]]
function Interactables:_pitchRig(at: Vector3, facing: Vector3): any?
	local folder = ServerStorage:FindFirstChild("SetPieces")
	local template: Model? = nil
	local from = ""
	for _, name in ipairs(PITCH_RIGS) do
		local c = folder and folder:FindFirstChild(name)
		if c and c:IsA("Model") then
			template, from = c, name
			break
		end
	end
	if not template then
		warn("[Interactables] SELL ME THIS PEN: no ServerStorage.SetPieces.NPC_Pitchman or SEC_Agent to clone")
		return nil
	end
	local m = template:Clone()
	m.Name = "PEN_Pitchman"
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BaseScript") or d:IsA("ModuleScript") then d:Destroy() end
	end
	local root = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
	if not root or not root:IsA("BasePart") then
		m:Destroy()
		warn("[Interactables] SELL ME THIS PEN: " .. from .. " has no root part")
		return nil
	end
	if from ~= PITCH_RIGS[1] then dressPitchman(m) end
	-- Exactly one pen, and it is the event's: anything the template brought
	-- under that name goes, so a test (and a player) finds one.
	for _, d in ipairs(m:GetDescendants()) do
		if d.Name == "PEN_Pen" then d:Destroy() end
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
		-- held as a local: a statement opening with `(` is the Luau trap
		local h: any = hum
		pcall(function() h.EvaluateStateMachine = false end)
	end

	local feet = rootAboveFeet(m, root)
	local look = flat(facing - at)
	if look.Magnitude < 0.01 then look = Vector3.new(0, 0, -1) end
	local v = {
		model = m, root = root, hum = hum, feet = feet, from = from,
		pos = at, look = look.Unit, walk = nil :: AnimationTrack?, idle = nil :: AnimationTrack?,
		walking = false, leg = 1, token = 0, talking = false, leaving = false, standing = false,
		hand = nil :: BasePart?, pen = nil :: Instance?, prompt = nil :: ProximityPrompt?,
		label = nil :: TextLabel?, says = "",
	}
	self:_pitchPlace(v)
	m:SetAttribute("BSPitchman", true)
	m.Parent = self.fx

	--[[
		Re-measure the feet once the joints have solved in the world. The
		bounding box taken before parenting is the template's STORED pose, and
		for the SEC_Agent rig that stands 0.33 short: measured 2026-09-29, both
		feet 0.33 under the floor with every animation stopped. One frame, then
		lift him by exactly what the soles say.
	]]
	RunService.Heartbeat:Wait()
	local lowest = math.huge
	for _, n in ipairs({ "LeftFoot", "RightFoot", "Left Leg", "Right Leg" }) do
		local f = m:FindFirstChild(n, true)
		if f and f:IsA("BasePart") then
			for _, sx in ipairs({ -1, 1 }) do
				for _, sy in ipairs({ -1, 1 }) do
					for _, sz in ipairs({ -1, 1 }) do
						local c = f.CFrame * Vector3.new(sx * f.Size.X / 2, sy * f.Size.Y / 2, sz * f.Size.Z / 2)
						lowest = math.min(lowest, c.Y)
					end
				end
			end
		end
	end
	if lowest < math.huge then
		v.feet += v.pos.Y - lowest
		self:_pitchPlace(v)
	end

	if hum then
		local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator")
		animator.Parent = hum
		local walkId = m:GetAttribute("WalkAnim")
		local idleId = m:GetAttribute("IdleAnim")
		v.walk = loadTrack(animator :: Animator, if typeof(walkId) == "string" then walkId else ANIM_WALK)
		v.idle = loadTrack(animator :: Animator, if typeof(idleId) == "string" then idleId else ANIM_IDLE)
		if v.idle then v.idle:Play() end
	end
	return v
end

--[[
	The pen, in his right hand, held up. Resolved through the ONE resolver
	like every event prop (PEN_Pen from the prop library, or the navy-and-
	gold placeholder), then welded: every pen part to its biggest with
	WeldConstraints while it is still anchored and whole, and that part to
	the hand with a Weld whose C0 is written in HAND space. Hand space, not
	world space, so the grip is the same whether or not the raised arm has
	been solved yet this frame. The pen lies along its own X; the grip
	turns that onto the hand's -Z, which is UP once the arm is raised, and
	sets it a little above the fist so most of it shows.
]]
function Interactables:_pitchPen(v: any): Instance?
	local hand: BasePart? = v.hand
	if not hand then return nil end
	local m = self:_eventProp(EVENT.PEN, "PEN_Pen", hand.CFrame, buildPen)
	if not m then return nil end
	local root = biggestPart(m)
	if not root then
		m:Destroy()
		return nil
	end
	local s = hand.Size
	local along = if hand.Name == "RightHand" then -s.Y * 0.2 else -s.Y / 2 + 0.3
	local grip = CFrame.fromMatrix(Vector3.new(0, along, -(s.Z / 2 + 0.2)),
		Vector3.new(0, 0, -1), Vector3.new(0, 1, 0))
	m:PivotTo(hand.CFrame * grip)
	local parts = partsOf(m)
	for _, p in ipairs(parts) do
		if p ~= root then
			local wc = Instance.new("WeldConstraint")
			wc.Part0 = root
			wc.Part1 = p
			wc.Parent = p
		end
	end
	local offset = m:GetPivot():ToObjectSpace(root.CFrame)
	local w = Instance.new("Weld")
	w.Name = "PEN_Grip"
	w.Part0 = hand
	w.Part1 = root
	w.C0 = grip * offset
	w.C1 = CFrame.identity
	w.Parent = hand
	for _, p in ipairs(parts) do
		p.Anchored = false
		p.Massless = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
	end
	-- From here the pen moves by its weld, not by PivotTo, so its pivot has
	-- to ride along with a part or GetPivot/GetBoundingBox would report the
	-- spot it was welded at rather than where the hand has taken it.
	if m:IsA("Model") then m.PrimaryPart = root end
	m.Parent = v.model
	return m
end

--[[
	His prompt, built on the SERVER and parented to his root, so it walks
	with him and its Triggered arrives with the player attached. Copy,
	reach and key come from EVENT_PROMPTS — the same row _near validates
	against. Exactly one: it is only ever made here, once per visit, and
	destroyed the moment the pen is sold or the row runs out.
]]
function Interactables:_pitchPrompt(v: any): ProximityPrompt
	local spec = EVENT_PROMPTS[EVENT.PEN]
	local p = Instance.new("ProximityPrompt")
	p.Name = "PEN_Prompt"
	p.ActionText = spec.action
	p.ObjectText = spec.object
	p.MaxActivationDistance = spec.dist
	p.HoldDuration = spec.hold
	p.RequiresLineOfSight = false
	local ok, key = pcall(function() return (Enum.KeyCode :: any)[spec.key] end)
	p.KeyboardKeyCode = if ok and typeof(key) == "EnumItem" then key else Enum.KeyCode.E
	-- S4: off E on the keyboard -> off X on a pad (OnePerButton; see client InputPolish)
	if p.KeyboardKeyCode ~= Enum.KeyCode.E then p.GamepadKeyCode = Enum.KeyCode.ButtonY end
	p.Parent = v.root
	p.Triggered:Connect(function(plr: Player)
		local fine, err = pcall(function()
			if self:_spend(plr) then self:_usePen(plr, false) end
		end)
		if not fine then warn("[Interactables] pen prompt failed: " .. tostring(err)) end
	end)
	return p
end

function Interactables:_say(v: any, text: string)
	v.says = text
	if v.bubble then SpeechBubble.say(v.bubble, text) end
end

-- The escalation: one line every PITCH_LINE_EVERY seconds until the last,
-- which he then holds. Stops the moment the pen sells or the row ends.
function Interactables:_pitchTalk(v: any, token: number)
	task.spawn(function()
		local i = 1
		while i < #PITCH_LINES do
			task.wait(PITCH_LINE_EVERY)
			if self.pitchToken ~= token or not v.talking or not v.model.Parent then return end
			i += 1
			self:_say(v, PITCH_LINES[i])
		end
	end)
end

function Interactables:_pitchDoorsFree(): boolean
	if not self.doorHandler then return false end
	if self.doorsBusyProvider then
		local ok, busy = pcall(self.doorsBusyProvider :: any)
		if ok and busy then return false end
	end
	return true
end

-- Silent, always: the handler is ArrestStaging:borrowDoors. true = it moved.
function Interactables:_pitchDoorsSet(open: boolean): boolean
	if not self.doorHandler then return false end
	local ok, res = pcall(self.doorHandler :: any, open)
	return ok and res == true
end

function Interactables:_pitchPlace(v: any)
	local p = v.pos + Vector3.new(0, v.feet, 0)
	v.root.CFrame = CFrame.lookAt(p, p + v.look)
end

function Interactables:_pitchGait(v: any, speed: number)
	local walk = v.walk
	if not walk then return end
	if speed > 0.6 then
		if not v.walking then
			walk:Play(0.15)
			v.walking = true
		end
		walk:AdjustSpeed(math.clamp(speed / 14, 0.4, 1.8))
	elseif v.walking then
		walk:Stop(0.25)
		v.walking = false
	end
end

--[[
	One leg of a walk. Cancelled by the bell / a fresh pitch (pitchToken)
	or by a newer leg on the same visitor (v.leg — leaving mid-arrival
	takes over from the walk in). A leg that runs long is snapped to its
	end, never left: nothing about him may hang a day.
]]
function Interactables:_pitchGlide(v: any, to: Vector3, token: number, leg: number): boolean
	local deadline = os.clock() + flat(to - v.pos).Magnitude / math.max(PITCH_SPEED, 1) * 2 + 3
	while v.model.Parent and self.pitchToken == token and v.leg == leg do
		local dt = task.wait()
		local delta = flat(to - v.pos)
		local dist = delta.Magnitude
		if dist < 0.1 or os.clock() > deadline then
			v.pos = Vector3.new(to.X, v.pos.Y, to.Z)
			self:_pitchGait(v, 0)
			self:_pitchPlace(v)
			return true
		end
		local step = math.min(dist, PITCH_SPEED * dt)
		v.pos += delta.Unit * step
		v.look = ease(v.look, delta, 8, dt)
		self:_pitchGait(v, step / math.max(dt, 1e-3))
		self:_pitchPlace(v)
	end
	return false
end

function Interactables:_pitchTurn(v: any, toward: Vector3, seconds: number, token: number, leg: number)
	local t0 = os.clock()
	while v.model.Parent and self.pitchToken == token and v.leg == leg and os.clock() - t0 < seconds do
		local dt = task.wait()
		v.look = ease(v.look, toward - v.pos, 7, dt)
		self:_pitchPlace(v)
	end
end

--[[
	The visit, from the land beat to standing still. Doors first if they
	are free (silent), then he steps out at STEP_OUT already holding the
	pen and already talking — the prompt is live from the first frame, so a
	player who meets him at the lift can sell it there. Then the lane every
	visitor walks to FLOOR_CENTRE, then his spot, then he turns to the desks.
]]
function Interactables:_pitchArrive(ev: any, token: number)
	local floorY = self:_pitchFloorY()
	local mid = self.liftMid or TRAY_FALLBACK
	local out = Vector3.new(mid.X, floorY, mid.Z - STEP_OUT)
	local inside = Vector3.new(mid.X, floorY, mid.Z - LIFT_IN)
	local centre = Vector3.new(FLOOR_CENTRE.X, floorY, FLOOR_CENTRE.Z)
	local spot, clear, clean = self:_pitchSpot(floorY)
	local face = self:_deskFocus(spot)

	local opened = false
	if self:_pitchDoorsFree() then
		opened = self:_pitchDoorsSet(true)
		if opened then self.pitchDoors = true end
		task.wait(PITCH_DOOR_TIME)
	end
	if self.pitchToken ~= token then return end

	local v = self:_pitchRig(out, centre)
	if not v then
		if opened and self.pitchDoors then
			self:_pitchDoorsSet(false)
			self.pitchDoors = false
		end
		if self.pen == ev then self.pen = nil end
		return
	end
	v.token = token
	v.out, v.inside, v.spot, v.face, v.clearance = out, inside, spot, face, clear
	v.talking = true
	self.pitchman = v
	ev.visitor = v

	v.hand = raiseArm(v.model)
	v.pen = self:_pitchPen(v)
	local head = v.model:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		v.bubble = buildBubble(head, head.Size.Y / 2 + 0.9)
	else
		v.bubble = buildBubble(v.root, 3.4)
	end
	v.label = v.bubble.label
	self:_say(v, PITCH_LINES[1])
	if self.pen == ev then
		v.prompt = self:_pitchPrompt(v)
	end
	self:_pitchTalk(v, token)
	print(("[Interactables] SELL ME THIS PEN — %s out of the lift%s, pen %s, standing at (%.1f, %.1f) %.1f from the middle, nearest other E prompt %.1f%s"):format(
		v.from, opened and "" or " (doors not borrowed)",
		if v.pen then "in hand" else "MISSING", spot.X, spot.Z, flat(spot - centre).Magnitude,
		clear, clean and "" or " (UNDER his reach)"))

	if opened then
		task.delay(1.6, function()
			-- close behind him, unless he is already on his way back in
			if self.pitchToken == token and self.pitchDoors and not v.leaving then
				self:_pitchDoorsSet(false)
				self.pitchDoors = false
			end
		end)
	end

	local leg = v.leg
	if not self:_pitchGlide(v, centre, token, leg) then return end
	if not self:_pitchGlide(v, spot, token, leg) then return end
	self:_pitchTurn(v, face, 0.6, token, leg)
	if v.leg == leg then v.standing = true end
end

--[[
	Sold, or nobody: he says his last line, holds it, and goes back the way
	he came — the middle, the lift, doors (silent, if free), in, gone,
	doors shut behind him. Takes over from any walk still in progress.
]]
function Interactables:_pitchExit(v: any, line: string, hold: number)
	v.talking = false
	v.leaving = true
	v.standing = false
	v.leg += 1
	local leg = v.leg
	local token = v.token
	self:_say(v, line)
	task.spawn(function()
		task.wait(hold)
		if self.pitchToken ~= token or not v.model.Parent then return end
		local centre = Vector3.new(FLOOR_CENTRE.X, v.pos.Y, FLOOR_CENTRE.Z)
		for _, wp in ipairs({ centre, v.out }) do
			if not self:_pitchGlide(v, wp, token, leg) then return end
		end
		local opened = false
		if self.pitchDoors then
			opened = true   -- still open from the way in
		elseif self:_pitchDoorsFree() then
			opened = self:_pitchDoorsSet(true)
			if opened then self.pitchDoors = true end
			task.wait(0.9)
		end
		if self.pitchToken ~= token then return end
		-- his line fades as he steps back into the lift (it used to vanish
		-- with him)
		if v.bubble then SpeechBubble.hide(v.bubble) end
		self:_pitchGlide(v, v.inside, token, leg)
		if self.pitchToken ~= token then return end
		if v.model.Parent then v.model:Destroy() end
		if self.pitchman == v then self.pitchman = nil end
		if opened then
			task.wait(0.3)
			if self.pitchToken == token and self.pitchDoors then
				self:_pitchDoorsSet(false)
				self.pitchDoors = false
			end
		end
	end)
end

-- Gone, now: the bell, or a fresh pitch replacing this one. Cancels every
-- thread of his (pitchToken), removes him and anything of his left in the
-- Interact folder, and shuts the doors if he was holding them. Silent.
function Interactables:_dismissPitchman()
	self.pitchToken += 1
	local v = self.pitchman
	self.pitchman = nil
	if v and v.model.Parent then v.model:Destroy() end
	for _, c in ipairs(self.fx:GetChildren()) do
		if c:GetAttribute("BSPitchman") == true then c:Destroy() end
	end
	if self.pitchDoors then
		self.pitchDoors = false
		self:_pitchDoorsSet(false)
	end
end

-- Beside the lift, on whatever the floor is. The floor height is raycast
-- rather than assumed, from door-centre height so it cannot hit the ceiling.
function Interactables:_traySpot(): (CFrame, boolean)
	local mid = self.liftMid or (TRAY_FALLBACK + Vector3.new(0, 4, 0))
	local params = self:_placementParams()
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude
	ray.FilterDescendantsInstances = params.FilterDescendantsInstances
	local first: CFrame? = nil
	for _, off in ipairs(TRAY_OFFSETS) do
		local at = Vector3.new(mid.X + off.X, mid.Y, mid.Z + off.Z)
		local hit = Workspace:Raycast(at, Vector3.new(0, -30, 0), ray)
		local floorY = hit and hit.Position.Y or 0
		local cf = CFrame.new(at.X, floorY, at.Z) * CFrame.Angles(0, math.rad(8), 0)
		first = first or cf
		local probe = cf * CFrame.new(0, 0.05 + TRAY_BOX.Y / 2, 0)
		if #Workspace:GetPartBoundsInBox(probe, TRAY_BOX, params) == 0 then
			return cf, true
		end
	end
	return first :: CFrame, false
end

-- Tag an event prop and write its prompt onto it. Attributes BEFORE the tag:
-- the tag is what makes a client build the prompt, and it reads these then.
function Interactables:_tagEvent(inst: Instance, kind: string, slot: number, promptPart: BasePart?, placeholder: boolean)
	local spec = EVENT_PROMPTS[kind]
	inst:SetAttribute(ATTR_PROMPT_ACTION, spec.action)
	inst:SetAttribute(ATTR_PROMPT_OBJECT, spec.object)
	inst:SetAttribute(ATTR_PROMPT_DIST, spec.dist)
	inst:SetAttribute(ATTR_PROMPT_HOLD, spec.hold)
	inst:SetAttribute(ATTR_PROMPT_KEY, spec.key)
	self:_tag(inst, kind, slot, promptPart, placeholder)
end

-- Resolve one event prop through the ONE resolver, fresh every time.
function Interactables:_eventProp(kind: string, name: string, pivot: CFrame, build: (Model) -> ()): (Instance?, boolean, string)
	local spec = {
		kind = kind, name = name, fresh = true, quiet = self.eventNoted[name] == true,
		pivot = pivot, parent = self.fx, build = build,
	}
	local res = self:_findOrBuild(spec)
	self.eventNoted[name] = true
	local r = res[1]
	if not r then return nil, false, tostring(spec.resolvedFrom) end
	settle(r.model)
	return r.model, r.placeholder, tostring(spec.resolvedFrom)
end

function Interactables:_isTrading(): boolean
	local phase = self.phase
	if self.round then
		local ok, p = pcall(function() return self.round.phase end)
		if ok and p then phase = p end
	end
	return phase == Config.PHASE.TRADING
end

function Interactables:_quota(): number
	local q = 0
	if self.round then
		local ok, v = pcall(function() return self.round.quota end)
		if ok then q = tonumber(v) or 0 end
	end
	return math.max(q, QUOTA_FLOOR)
end

-- One banner, in Fortune's shape. `to` nil = everybody.
function Interactables:_banner(to: Player?, payload: { [string]: any })
	if payload.source == nil then payload.source = "THE FIRM" end
	if to then
		self.alert:FireClient(to, payload)
	else
		self.alert:FireAllClients(payload)
	end
end

-- Credit the Bank through Main's handler. Returns what was actually paid, so
-- a banner never claims money that did not move.
function Interactables:_pay(amount: number, reason: string, whoName: string): number
	if amount <= 0 then return 0 end
	if not self.payoutHandler then
		if not self.payoutWarned then
			self.payoutWarned = true
			warn("[Interactables] setPayoutHandler() is unset — the pen and the coffee run pay nothing")
		end
		return 0
	end
	local ok, err = pcall(self.payoutHandler, amount, reason, whoName)
	if not ok then
		warn("[Interactables] payout handler errored: " .. tostring(err))
		return 0
	end
	return amount
end

function Interactables:_sendAway(whoName: string, seconds: number, message: string)
	if not self.awayHandler then
		if not self.awayWarned then
			self.awayWarned = true
			warn("[Interactables] setAwayHandler() is unset — the coffee runner can still trade")
		end
		return
	end
	local ok, err = pcall(self.awayHandler, whoName, seconds, message)
	if not ok then warn("[Interactables] away handler errored: " .. tostring(err)) end
end

--[[
	Fortune's announcements, as Main forwards them (the same payload the
	clients get). Only `land` matters: the telegraph is Fortune's warning,
	and the props arrive on the landing, the same beat SetPieces uses for
	the colour slate — you read SELL ME THIS PEN and THEN there is a pen.
]]
function Interactables:onFortune(payload: any)
	if typeof(payload) ~= "table" or payload.phase ~= "land" then return end
	if not self:_isTrading() then return end
	if payload.id == "FORTUNE_" .. EVENT.PEN then
		self:_startPen()
	elseif payload.id == "FORTUNE_" .. EVENT.COFFEE then
		self:_startCoffee()
	end
end

-- ── the pen ──────────────────────────────────────────────────────────────

--[[
	The land beat. The SALE (self.pen) opens now and runs for the row's
	duration from this moment — the telegraph already told the floor he
	was coming, and he is sellable from the frame he steps out. The VISIT
	(self.pitchman) runs on its own thread and outlasts the sale by his
	walk back to the lift.
]]
function Interactables:_startPen()
	-- a second pitch replaces the first, never stacks two men with two pens
	self:_endPen(nil)
	self:_dismissPitchman()
	local row = eventRow(EVENT.PEN)
	local seconds = (row and tonumber(row.duration)) or 20

	local token = self.pitchToken
	local ev = { deadline = os.clock() + seconds, seconds = seconds, token = token, visitor = nil :: any }
	self.pen = ev
	task.spawn(function()
		local ok, err = pcall(function()
			self:_pitchArrive(ev, token)
		end)
		if not ok then
			warn("[Interactables] SELL ME THIS PEN: the pitchman failed to arrive: " .. tostring(err))
			if self.pitchToken == token then
				if self.pen == ev then self.pen = nil end
				self:_dismissPitchman()
			end
		end
	end)
	print(("[Interactables] SELL ME THIS PEN — the pitchman is coming up, %ds to sell"):format(seconds))
end

function Interactables:_usePen(plr: Player, skipReach: boolean)
	local ev = self.pen
	-- Nothing live: a stale prompt, or the second of two presses in the same
	-- frame. The second presser has already been told, by the banner the
	-- first one's sale sent to everybody else.
	if not ev then return end
	if not self:_isTrading() then return end
	local v = ev.visitor
	if not v or not v.model.Parent then return end
	if not skipReach and not self:_near(plr, v.model, EVENT.PEN, EVENT_PROMPTS[EVENT.PEN].dist) then
		return
	end

	-- Sold. Clear the state FIRST, so nothing below can be reached twice.
	self.pen = nil
	if v.prompt then
		v.prompt:Destroy()
		v.prompt = nil
	end
	local amount = toHundred(self:_quota() * (tonumber(PEN_TUNE.CREDIT) or 0.06))
	-- attributed to the seller: the ledger says who closed it
	local paid = self:_pay(amount, "fortune PEN_PITCH sold", plr.Name)
	local money = paid > 0 and ("  +" .. Format.money(paid)) or ""
	local who = Names.upperForUser(plr.Name)
	self.eventLog.pen = { soldBy = plr.Name, paid = paid, at = os.clock() }

	for _, p in ipairs(Players:GetPlayers()) do
		if p == plr then
			self:_banner(p, {
				phase = "land", id = "FORTUNE_" .. EVENT.PEN, label = "SELL ME THIS PEN",
				text = "YOU SOLD THE PEN",
				blurb = "Commission booked to the firm." .. money,
				tint = "up", good = true, tier = 0,
			})
		else
			self:_banner(p, {
				phase = "land", id = "FORTUNE_" .. EVENT.PEN, label = "SELL ME THIS PEN",
				text = who .. " SOLD THE PEN",
				blurb = "You were too slow." .. money,
				tint = "up", good = true, tier = 0,
			})
		end
	end
	self:_pitchExit(v, PITCH_SOLD, PITCH_SOLD_HOLD)
	print(("[Interactables] SELL ME THIS PEN — sold by %s, +$%d"):format(plr.Name, paid))
end

-- `why` = "timeout" says so on the floor and walks him out; nil ends the
-- sale silently (the bell, or a fresh pitch — both dismiss him outright).
function Interactables:_endPen(why: string?)
	local ev = self.pen
	if not ev then return end
	self.pen = nil
	local v = ev.visitor
	if v and v.prompt then
		v.prompt:Destroy()
		v.prompt = nil
	end
	if why == "timeout" then
		self.eventLog.pen = { soldBy = nil, paid = 0, at = os.clock() }
		self:_banner(nil, {
			phase = "end", id = "FORTUNE_" .. EVENT.PEN, label = "SELL ME THIS PEN",
			text = "NOBODY SOLD THE PEN",
		})
		if v and v.model.Parent then
			self:_pitchExit(v, PITCH_NOBODY, PITCH_NOBODY_HOLD)
		else
			-- never made it out of the lift: nothing to walk back
			self:_dismissPitchman()
		end
	end
end

-- ── the coffee ───────────────────────────────────────────────────────────

function Interactables:_startCoffee()
	self:_endCoffee(nil)
	local row = eventRow(EVENT.COFFEE)
	local seconds = (row and tonumber(row.duration)) or 30

	local spot, ok = self:_traySpot()
	local m, ph, from = self:_eventProp(EVENT.COFFEE, "TRY_CoffeeTray", spot, buildTray)
	if not m then
		warn("[Interactables] THE COFFEE RUN landed and no tray could be resolved")
		return
	end
	local cups = m:FindFirstChild("TRY_Cups", true)
	self:_tagEvent(m, EVENT.COFFEE, 1, (cups and cups:IsA("BasePart")) and cups or nil, ph)
	self.coffee = { model = m, deadline = os.clock() + seconds }
	print(("[Interactables] THE COFFEE RUN — tray at (%.1f, %.1f, %.1f)%s, %ds, %s%s")
		:format(spot.X, spot.Y, spot.Z, ok and "" or " NOT CLEAR", seconds, from,
			ph and " [placeholder]" or ""))
end

--[[
	Somebody went.

	THE BONUS IS PAID ONCE. The Bank is one shared pool, so "everyone else
	gets 5%" paid per head would be the same pool credited three times in a
	party of four and not at all in a party of two's other half — a payout
	that scales with party size, which is exactly what the owner ruled out
	for quota (Solo and Group are separate boards instead). So the firm gets
	COFFEE.BONUS of quota one time, and the LEDGER is split: each person who
	stayed is credited an equal slice, attributed to them, and the slices sum
	to the bonus to the dollar. The run summary then says, truthfully, who
	was paid for sitting still, and the volunteer's line is untouched —
	whoever goes gets nothing, which is the deal the blurb states.

	Solo, there is nobody else, so nothing is paid. The only honest reading
	of "everyone else" with one person on the floor.
]]
function Interactables:_takeCoffee(plr: Player, skipReach: boolean)
	local ev = self.coffee
	if not ev or not ev.model.Parent then return end
	if not self:_isTrading() then return end
	if not skipReach and not self:_near(plr, ev.model, EVENT.COFFEE, EVENT_PROMPTS[EVENT.COFFEE].dist) then
		return
	end

	-- Taken. State first, so a second volunteer in the same frame finds nothing.
	self.coffee = nil
	ev.model:Destroy()

	local away = tonumber(COFFEE_TUNE.AWAY) or 15
	self:_sendAway(plr.Name, away, "YOU ARE GETTING THE COFFEE")
	self.coffeeRunner = { who = plr.Name, player = plr, backAt = os.clock() + away }

	local stayed: { string } = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= plr then table.insert(stayed, p.Name) end
	end
	local total = toHundred(self:_quota() * (tonumber(COFFEE_TUNE.BONUS) or 0.05))
	local paid = 0
	local slices = {}
	if #stayed > 0 and total > 0 then
		local slice = math.floor(total / #stayed)
		local spare = total - slice * #stayed   -- the odd dollars go to the first
		for i, name in ipairs(stayed) do
			local amt = slice + (i == 1 and spare or 0)
			local got = self:_pay(amt, "fortune COFFEE_RUN stayed", name)
			paid += got
			slices[name] = got
		end
	end
	self.eventLog.coffee = { runner = plr.Name, paid = paid, slices = slices, spite = false, at = os.clock() }

	local who = Names.upperForUser(plr.Name)
	for _, p in ipairs(Players:GetPlayers()) do
		if p == plr then
			self:_banner(p, {
				phase = "land", id = "FORTUNE_" .. EVENT.COFFEE, label = "THE COFFEE RUN",
				text = "YOU ARE GETTING THE COFFEE",
				blurb = ("No trading for %ds. You get nothing."):format(away),
				-- good = false: the HUD plays the curse sting. It is one.
				tint = "warn", good = false, tier = 1,
			})
		else
			self:_banner(p, {
				phase = "land", id = "FORTUNE_" .. EVENT.COFFEE, label = "THE COFFEE RUN",
				text = who .. " IS GETTING THE COFFEE",
				blurb = paid > 0 and ("The firm is up %s for it."):format(Format.money(paid))
					or "Nobody thanked them.",
				tint = "up", good = true, tier = 1,
			})
		end
	end
	print(("[Interactables] THE COFFEE RUN — %s went, away %ds, +$%d across %d who stayed")
		:format(plr.Name, away, paid, #stayed))
end

function Interactables:_endCoffee(why: string?)
	local ev = self.coffee
	if not ev then return end
	self.coffee = nil
	if ev.model.Parent then ev.model:Destroy() end
	if why == "timeout" then
		-- Nobody went. The floor takes the Heat, unattributed: it was all of you.
		local key = tostring(COFFEE_TUNE.SPITE or "COFFEE_SPITE")
		local heated = false
		if self.spiteHandler then
			local ok, err = pcall(self.spiteHandler, key)
			heated = ok
			if not ok then warn("[Interactables] spite handler errored: " .. tostring(err)) end
		else
			warn("[Interactables] setSpiteHandler() is unset — nobody went for the coffee and nothing happened")
		end
		self.eventLog.coffee = { runner = nil, paid = 0, spite = heated, at = os.clock() }
		self:_banner(nil, {
			phase = "land", id = "FORTUNE_COFFEE_SPITE", label = "THE COFFEE RUN",
			text = "NOBODY WENT FOR THE COFFEE",
			blurb = heated and "It has been noticed upstairs. Heat is up." or "It has been noticed upstairs.",
			tint = "down", good = false, tier = 1,
		})
		print("[Interactables] THE COFFEE RUN — nobody went, " .. (heated and key or "no heat handler"))
	end
end

-- The runner is back. Trade's lock runs out on its own clock; this is only
-- the one line telling them so.
function Interactables:_coffeeBack()
	local r = self.coffeeRunner
	self.coffeeRunner = nil
	if r and r.player and r.player.Parent then
		self:_banner(r.player, {
			phase = "end", id = "FORTUNE_" .. EVENT.COFFEE, label = "THE COFFEE RUN",
			text = "BACK FROM THE COFFEE RUN. NOBODY SAVED YOU ONE",
		})
	end
end

function Interactables:_stepEvents(_dt: number)
	local now = os.clock()
	if self.pen and now >= self.pen.deadline then
		self:_endPen("timeout")
	end
	if self.coffee and now >= self.coffee.deadline then
		self:_endCoffee("timeout")
	end
	if self.coffeeRunner and now >= self.coffeeRunner.backAt then
		self:_coffeeBack()
	end
end

-- The bell, or any other way out of TRADING. Silent: the phase card is
-- already saying the day is over, and a "NOBODY SOLD THE PEN" on top of the
-- settlement would be the pen's joke told at the wrong time. The pitchman
-- does not walk out through the shop: he is simply gone, doors shut.
function Interactables:_eventTeardown()
	self:_endPen(nil)
	self:_dismissPitchman()
	self:_endCoffee(nil)
	local r = self.coffeeRunner
	self.coffeeRunner = nil
	if r then
		self:_sendAway(r.who, 0, "")
	end
end

--[[
	For a probe (BS_Debug polls this — a BindableFunction deep-copies, so a
	method, never a field). Plain values only.

	`pens` is how many pens can be sold right now: 1 while the pitchman is
	out holding one and the sale is open, else 0 (the dev panel prints it).
	The pitchman* fields describe the VISIT, which outlasts the sale.
]]
function Interactables:eventState(): { [string]: any }
	local now = os.clock()
	local v = self.pitchman
	local here = v ~= nil and v.model.Parent ~= nil
	local pens = if self.pen and here and v.pen and v.pen.Parent then 1 else 0
	local runner = self.coffeeRunner
	return {
		penLive = self.pen ~= nil,
		pens = pens,
		penLeft = self.pen and math.max(self.pen.deadline - now, 0) or 0,
		pitchman = here,
		pitchmanAt = if here then v.pos else nil,
		pitchmanSpot = if here then v.spot else nil,
		pitchmanSays = if here then v.says else nil,
		pitchmanStanding = here and v.standing == true,
		pitchmanLeaving = here and v.leaving == true,
		pitchmanClearance = if here then v.clearance else nil,
		liftHeld = self.pitchDoors == true,
		coffeeLive = self.coffee ~= nil,
		coffeeLeft = self.coffee and math.max(self.coffee.deadline - now, 0) or 0,
		trayAt = self.coffee and self.coffee.model:GetPivot().Position or nil,
		runner = runner and runner.who or nil,
		runnerBackIn = runner and math.max(runner.backAt - now, 0) or 0,
		lastPen = self.eventLog.pen,
		lastCoffee = self.eventLog.coffee,
	}
end

--[[
	STUDIO ONLY. Take an event prop as a named player without walking to it,
	so a probe can drive both outcomes. Everything after the reach check is
	the real path. `kind` is "PEN_PITCH" or "COFFEE_RUN"; `name` defaults to
	the first player in the server. `_slot` is accepted and ignored: there is
	one pitchman now, not a pen per desk (the dev panel still passes a DESK).
]]
function Interactables:debugTake(kind: string, name: string?, _slot: number?): string
	if not RunService:IsStudio() then return "studio only" end
	local plr = (name and Players:FindFirstChild(name)) or Players:GetPlayers()[1]
	if not plr or not plr:IsA("Player") then return "no player" end
	if kind == EVENT.PEN then
		self:_usePen(plr, true)
	elseif kind == EVENT.COFFEE then
		self:_takeCoffee(plr, true)
	else
		return "unknown kind " .. tostring(kind)
	end
	return "ok " .. plr.Name
end

-- ═══════════════════════════════════════════════════════════════════════
-- TICK
-- Everything time-based is driven from Main's existing Heartbeat rather than
-- from a pile of task.spawn loops, so the whole system has one cadence and
-- one place to look when it misbehaves.
-- ═══════════════════════════════════════════════════════════════════════

function Interactables:tick(dt: number)
	self:_stepMoneyGuns(dt)
	self:_stepCounters(dt)
	self:_stepPapers(dt)
	self:_stepHoops(dt)
	self:_stepDesks(dt)
	self:_stepSnacks(dt)
	self:_stepEvents(dt)
end

-- Diagnostics for the night log / a live console poke.
function Interactables:stats(): { [string]: any }
	return {
		billsLive = self:_liveBills(),
		billsPeak = self.billPeak,
		balls = #self.balls,
		snacks = #self.snacks,
		corks = #self.corks,
		papersOpen = (function()
			local n = 0
			for _ in pairs(self.papers) do n += 1 end
			return n
		end)(),
		counters = #self.counters,
		desks = #self.desks,
	}
end

-- OCT3 LANE L3b: the humidor and the ice bucket as "take one" stations
-- (Services/Stations). Guarded: if it fails, every toy above still works.
do
	local ext = script.Parent:FindFirstChild("Stations")
	if ext then
		local ok, err = pcall(function()
			(require(ext) :: any)(Interactables)
		end)
		if not ok then warn("[Interactables] Stations failed to install: " .. tostring(err)) end
	end
end

return Interactables
