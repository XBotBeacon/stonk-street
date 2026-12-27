--!nonstrict
--[[
	OfficeGames (2026-10-15). Four office bits from the shortlist in
	docs/ACTIVITIES_PITCH_2026-10-15.md §5, built in the MemeTrades mould:
	Fortune rows are `quiet`, this service draws the named beats, and every
	line goes out as a MarketEvent packet (THE FIRM: a phone push; THE FLOOR:
	the phone's MESSAGES with a badge; a toast: the actor's own one-liner).
	docs/OFFICE_GAMES_2026-10-15.md. THE CARPET was cut (JumpHeight is 0: a
	desk cannot be climbed).

	  THE JELLY      (activity + the colour row PRANK_JELLY) TAKE A JELLY at
	                 the vending machine (F, once a day), PUT THE PHONE IN IT
	                 at any desk phone. A jellied phone rings more often
	                 (DeskCalls' slotWeight), the jelly wobbles on every ring
	                 (OfficeGames.client), and answering it is DIG IT OUT, a
	                 1.8 s hold, before the call card. Solo: an intern comes up
	                 in the lift and does it to you.
	  THE SHAKE      (activity) STUCK_CHANCE of free vends stick behind the
	                 glass. SHAKE IT rocks the machine: it may drop, and from
	                 the TIP_AFTER-th shake it may tip onto the shaker (a real
	                 ragdoll). LIFT IT: one player for LIFT_SOLO s, or two each
	                 holding LIFT_PAIR s inside PAIR_WINDOW. The bull's luck
	                 helps (oddsFor).
	  THE CORNER     (blessing, tier 0) the TVs go to a bouncing STONK STREET
	                 wordmark (shared/Screensaver plans it, UI/Screensaver
	                 draws it). The server decides in advance: a hit is LUCK s
	                 of the bull's luck; a miss misses by a hair, twice.
	  THE BRIEFCASE  (curse, tier 1; never on a WIRE day, and the reverse) a
	                 case on a trader's desk; the lift comes for it at a time
	                 nobody is told. Holding it is Heat in your name. Held at
	                 the doors: the firm is paid. Left about: the SEC finds it,
	                 with the last holder's fingerprints on it.

	No new remotes: MarketEvent for the beats and toasts, SetPiece
	{ kind = "screensaver" } for the TVs. The prompts are built here, on the
	server (the pitchman's precedent), and OfficeGames.client shows each one
	only to the right players (attributes BSOn / BSOnlyFor / BSNotFor /
	BSNeedAttr). Interactables gets two hooks (setVendHooks, adoptSnack);
	the desk phone's answer handler is wrapped, not edited.

	── WIRED BY MAIN AS (one guarded pcall after MEME TRADES) ──────────
	    local og = OfficeGames.new({ trade, bank, round, fortune, heat,
	        setPieces, interactables, calls, bodies, arrest })
	    round:addPhaseListener(function(p, pl) og:onPhase(p, pl) end)
	    fortune:onEvent(function(pl) og:onFortune(pl) end)
	    og:registerDevActions(devPanel); og:start()

	Records the tests read: lastJelly, jellied, held, lastShake, vms,
	lastCorner, lastCase, sent, paid.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Names = require(Shared.Names)
local Remotes = require(Shared.Remotes)
local Format = require(Shared.Format)
local Defs = require(Shared.InteractDefs)
local Screensaver = require(Shared:WaitForChild("Screensaver"))
-- (2026-10-21): an NPC going to a moving player follows her LIVE position
local Chase = require(script.Parent:WaitForChild("Chase")) :: any

local PropMesh: any = (function()
	local ok, mod = pcall(function() return require(Shared:WaitForChild("PropMesh", 5) :: ModuleScript) end)
	return if ok then mod else nil
end)()

local ActorCollision: any = (function()
	local ok, mod = pcall(function() return require(Shared:WaitForChild("ActorCollision", 5) :: ModuleScript) end)
	return if ok then mod else nil
end)()

local OfficeGames = {}
OfficeGames.__index = OfficeGames

OfficeGames.PROMPT_TAG = "BS_OfficePrompt"
local FOLDER = "BrokeStreet_OfficeGames"

local function OG(): any
	return (Config :: any).OFFICE_GAMES or {}
end
local function JL(): any return OG().JELLY or {} end
local function SH(): any return OG().SHAKE or {} end
local function CO(): any return OG().CORNER or {} end
local function BR(): any return OG().BRIEFCASE or {} end

local function num(v: any, d: number): number
	local n = tonumber(v)
	if n == nil then return d end
	return n
end
local function range(v: any, lo: number, hi: number): (number, number)
	if typeof(v) == "table" then return num(v[1], lo), num(v[2], hi) end
	return lo, hi
end
local function upper(name: string): string
	return Names.upperForUser(name)
end
local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function rootOf(plr: Player?): BasePart?
	local char = plr and plr.Character
	if not char then return nil end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return nil end
	local r = char:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end
local function humOf(plr: Player?): Humanoid?
	local char = plr and plr.Character
	return char and char:FindFirstChildOfClass("Humanoid") or nil
end
local function handOf(char: Model?): BasePart?
	if not char then return nil end
	local h = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
	return if h and h:IsA("BasePart") then h else nil
end

function OfficeGames.new(deps: any)
	local self = setmetatable({}, OfficeGames)
	self.trade = deps.trade
	self.bank = deps.bank
	self.round = deps.round
	self.fortune = deps.fortune
	self.heat = deps.heat
	self.setPieces = deps.setPieces
	self.interact = deps.interactables
	self.calls = deps.calls
	self.bodies = deps.bodies
	self.arrest = deps.arrest
	self.rng = (function()
		local ok, r = pcall(function()
			return (require(script.Parent:FindFirstChild("EventDirector") :: any) :: any).seeded("OfficeGames")
		end)
		return if ok and r then r else Random.new()
	end)()
	self.market = Remotes.get("MarketEvent")
	self.setPiece = Remotes.get("SetPiece")
	self.trading = false
	self.dayToken = 0
	self.dayStartAt = 0
	self.sent = {}
	self.paid = {}
	-- THE JELLY
	self.held = {}         -- Player.Name -> { part, at, token }
	self.jellyTaken = {}   -- Player.Name -> count today
	self.jellied = {}      -- phone slot -> rec
	self.phonePrompts = {} -- phone slot -> { set = prompt, dig = prompt }
	self.cubes = {}
	self.lastJelly = nil
	self.lastPrank = nil
	-- THE SHAKE
	self.vms = {}          -- vendor slot -> state
	self.stickNext = {}    -- Player.Name -> true (dev)
	self.lastShake = nil
	-- THE CORNER
	self.cornerRec = nil
	self.lastCorner = nil
	self.cornerForce = nil
	-- THE BRIEFCASE
	self.caseRec = nil
	self.lastCase = nil
	self.caseFastNext = nil
	self.wireToday = false
	self.caseToday = false
	return self
end

-- ═════════════════════════════════════════════════════════════════════
-- the wire
-- ═════════════════════════════════════════════════════════════════════
local function log(list: { any }, rec: any)
	table.insert(list, rec)
	if #list > 80 then table.remove(list, 1) end
end

-- One announcement, Fortune's shape. THE FLOOR shows only `text` in the
-- phone's MESSAGES, so its blurb is folded into the text.
function OfficeGames:_say(id: string, source: string, label: string, text: string, blurb: string?, tint: string?, who: string?)
	local shown = text
	if source == "THE FLOOR" and blurb and blurb ~= "" then shown = text .. ". " .. blurb end
	local payload = {
		phase = "land", id = "OFFICE_" .. id, source = source, label = label,
		text = shown, blurb = blurb or "", tint = tint or "warn",
		tier = 0, hold = 4.5, who = who,
	}
	log(self.sent, { at = os.clock(), id = payload.id, source = source, text = shown, blurb = payload.blurb })
	self.market:FireAllClients(payload)
end

function OfficeGames:_toast(plr: Player?, text: string)
	if not plr or not plr.Parent then return end
	log(self.sent, { at = os.clock(), id = "OFFICE_TOAST", source = "toast", text = text, blurb = "", to = plr.Name })
	self.market:FireClient(plr, { phase = "toast", id = "OFFICE_TOAST", text = text, hold = 3.6 })
end

-- A silent slot until she picks a clip (OFFICE_GAMES.SOUNDS, id 0 = quiet).
function OfficeGames:_sound(key: string, at: Instance?)
	local s = (OG().SOUNDS or {})[key]
	local id = s and tonumber(s.id) or 0
	if id <= 0 or not at then return end
	local snd = Instance.new("Sound")
	snd.SoundId = "rbxassetid://" .. tostring(id)
	snd.Volume = num(s.volume, 0.8)
	snd.RollOffMaxDistance = num(s.range, 60)
	if typeof(s.trim) == "table" and tonumber(s.trim[1]) and tonumber(s.trim[2]) then
		snd.PlaybackRegionsEnabled = true
		snd.PlaybackRegion = NumberRange.new(s.trim[1], s.trim[2])
	end
	snd.Parent = at
	snd:Play()
	task.delay(8, function() if snd.Parent then snd:Destroy() end end)
end

function OfficeGames:_quota(): number
	return math.max(tonumber(self.round and self.round.quota) or 0, 20_000)
end

function OfficeGames:_left(): number
	return num(self.round and self.round.timeLeft, math.huge)
end

function OfficeGames:_folder(): Folder
	local f = workspace:FindFirstChild(FOLDER)
	if not f then
		f = Instance.new("Folder")
		f.Name = FOLDER
		f.Parent = workspace
	end
	return f :: Folder
end

local function director(): any?
	local ok, d = pcall(function()
		local m = script.Parent:FindFirstChild("EventDirector")
		return if m then (require(m) :: any).get() else nil
	end)
	return if ok then d else nil
end

local function firedToday(id: string): boolean
	local d = director()
	return d ~= nil and typeof(d.firedToday) == "table" and d.firedToday[id] == true
end

-- the players on the floor who can be the subject of something
function OfficeGames:_traders(): { Player }
	local out = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if rootOf(p) then table.insert(out, p) end
	end
	return out
end

-- ── prompts (server-built; OfficeGames.client gates who sees them) ──
local PAD_KEYS = {
	[Enum.KeyCode.F] = Enum.KeyCode.ButtonY,
	[Enum.KeyCode.R] = Enum.KeyCode.ButtonB,
}

function OfficeGames:_prompt(parent: Instance, name: string, action: string, object: string, hold: number,
	key: Enum.KeyCode?, dist: number?): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.Name = name
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = hold
	p.KeyboardKeyCode = key or Enum.KeyCode.E
	if key and PAD_KEYS[key] then p.GamepadKeyCode = PAD_KEYS[key] end
	p.MaxActivationDistance = dist or 9
	p.RequiresLineOfSight = false
	p:SetAttribute("BSOn", false)
	p.Enabled = false
	p.Parent = parent
	CollectionService:AddTag(p, OfficeGames.PROMPT_TAG)
	return p
end

local function promptOn(p: ProximityPrompt?, on: boolean)
	if not p or not p.Parent then return end
	p:SetAttribute("BSOn", on)
	p.Enabled = on
end

local function near(plr: Player, at: Vector3, dist: number): boolean
	local r = rootOf(plr)
	return r ~= nil and (r.Position - at).Magnitude <= dist
end

-- ═════════════════════════════════════════════════════════════════════
-- the day
-- ═════════════════════════════════════════════════════════════════════
function OfficeGames:start()
	local f = self.fortune
	if f and f.setApplicable then
		f:setApplicable("THE_CORNER", function() return self:cornerApplicable() end)
		f:setApplicable("THE_BRIEFCASE", function() return self:caseApplicable() end)
		-- the mirror guard: THE WIRE never on a briefcase day
		local prev = f.applicableHooks and f.applicableHooks.WIRE
		f:setApplicable("WIRE", function(e)
			if self.caseToday or firedToday("THE_BRIEFCASE") then return false end
			if prev then
				local ok, res = pcall(prev, e)
				if ok and res == false then return false end
			end
			return true
		end)
	end
	-- the desk phone: a jellied one rings more often, is dug out, not answered
	local it = self.interact
	if it then
		self:wrapAnswer()
		self:_setupPhones()
		self:_setupVending()
		if it.setVendHooks then
			it:setVendHooks(function(plr, slot)
				return self:vendAllowed(plr, slot)
			end, function(plr, snack, v, slot)
				return self:_maybeStick(plr, snack, v, slot)
			end)
		end
	end
	local calls = self.calls
	if calls and calls.setSlotWeight then
		calls:setSlotWeight(function(slot)
			if self.jellied[slot] then return num(JL().RING_BIAS, 4) end
			return 1
		end)
		calls:onRingEvent(function(kind, slot, plr)
			self:_onRing(kind, slot, plr)
		end)
	end
	Players.PlayerRemoving:Connect(function(plr)
		self:_dropJelly(plr.Name, nil)
		self:_caseLost(plr.Name)
		self.stickNext[plr.Name] = nil
	end)
	local function watch(plr: Player)
		plr.CharacterRemoving:Connect(function()
			self:_dropJelly(plr.Name, nil)
			self:_caseLost(plr.Name)
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, p in ipairs(Players:GetPlayers()) do watch(p) end
end

function OfficeGames:onPhase(phase: string, _payload: any)
	local trading = phase == Config.PHASE.TRADING
	if trading ~= self.trading then self.dayToken += 1 end
	if phase == Config.PHASE.PREP or (trading and not self.trading) then
		table.clear(self.jellyTaken)
		self.wireToday = false
		self.caseToday = false
		self.dayStartAt = os.clock()
	end
	if self.trading and not trading then
		self:_clearAll("bell")
	end
	self.trading = trading
end

function OfficeGames:onFortune(payload: any)
	if typeof(payload) ~= "table" or payload.phase ~= "land" then return end
	local id = payload.id
	if id == "FORTUNE_WIRE" then
		self.wireToday = true
	elseif id == "FORTUNE_THE_CORNER" then
		task.spawn(function() self:corner() end)
	elseif id == "FORTUNE_THE_BRIEFCASE" then
		task.spawn(function() self:briefcase() end)
	elseif id == "FORTUNE_PRANK_JELLY" then
		task.spawn(function() self:prankJelly() end)
	end
end

-- The bell: every jelly, cube, held jelly and attribute; the machine back
-- exactly where it was; the case gone; no pay, no luck after it.
function OfficeGames:_clearAll(_why: string)
	for name in pairs(self.held) do self:_dropJelly(name, nil) end
	for slot in pairs(self.jellied) do self:_unjelly(slot) end
	for _, c in ipairs(self.cubes) do
		if c.Parent then c:Destroy() end
	end
	table.clear(self.cubes)
	for _, st in pairs(self.vms) do self:_restoreVM(st) end
	if self.cornerRec then
		self.cornerRec.over = true
		self.cornerRec = nil
		self.setPiece:FireAllClients({ kind = "screensaverEnd" })
	end
	if self.caseRec then self:_caseEnd(self.caseRec, "bell") end
end

-- ═════════════════════════════════════════════════════════════════════
-- THE JELLY
-- ═════════════════════════════════════════════════════════════════════
local function jellyColour(): Color3
	local c = JL().COLOUR
	return if typeof(c) == "Color3" then c else Color3.fromRGB(130, 205, 70)
end

local function phoneBody(ph: any): BasePart?
	local b = ph.model:FindFirstChild("PHN_Body", true)
	if b and b:IsA("BasePart") then return b end
	return ph.handset
end

-- OFFICE GAMES (2026-10-15): the phone's box without its cords (PHN_Cord,
-- PHN_LineCord sprawl across the desk), in the phone's own orientation.
-- Returns (cf, size) like GetBoundingBox.
local function phoneCore(model: Model): (CFrame, Vector3)
	local pv = model:GetPivot()
	local lo, hi = nil, nil
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and not string.find(d.Name, "Cord", 1, true) then
			local s = d.Size / 2
			for _, sx in ipairs({ -1, 1 }) do
				for _, sy in ipairs({ -1, 1 }) do
					for _, sz in ipairs({ -1, 1 }) do
						local p = pv:PointToObjectSpace(d.CFrame * Vector3.new(sx * s.X, sy * s.Y, sz * s.Z))
						lo = if lo then lo:Min(p) else p
						hi = if hi then hi:Max(p) else p
					end
				end
			end
		end
	end
	if not lo or not hi then return model:GetBoundingBox() end
	return pv * CFrame.new((lo + hi) / 2), hi - lo
end

function OfficeGames:_phone(slot: number): any?
	local it = self.interact
	return it and it.phones and it.phones[slot] or nil
end

-- the desk record (Interactables.desks) a phone stands on
function OfficeGames:_deskOf(ph: any): any?
	local it = self.interact
	for _, d in ipairs(it and it.desks or {}) do
		if ph.model:IsDescendantOf(d.station) then return d end
	end
	return nil
end

local function seatedIn(station: Instance?): Player?
	if not station then return nil end
	for _, s in ipairs(station:GetDescendants()) do
		if s:IsA("Seat") or s:IsA("VehicleSeat") then
			local occ = (s :: any).Occupant
			local plr = occ and Players:GetPlayerFromCharacter(occ.Parent)
			if plr then return plr end
		end
	end
	return nil
end

-- [B]: whoever is seated at that desk, else the nearest player within 8 studs
function OfficeGames:_victimOf(ph: any): Player?
	local d = self:_deskOf(ph)
	local sat = seatedIn(d and d.station)
	if sat then return sat end
	local at = ph.model:GetPivot().Position
	local best, bestD = nil, num(JL().VICTIM_RADIUS, 8)
	for _, p in ipairs(Players:GetPlayers()) do
		local r = rootOf(p)
		if r then
			local dd = flat(r.Position - at).Magnitude
			if dd <= bestD then best, bestD = p, dd end
		end
	end
	return best
end

function OfficeGames:_setupPhones()
	local it = self.interact
	for slot, ph in ipairs(it.phones or {}) do
		local body = phoneBody(ph)
		if body then
			local J = JL()
			local set = self:_prompt(body, "BS_JellySet", "PUT THE PHONE IN IT", "DESK PHONE",
				num(J.SET_HOLD, 0.8), Enum.KeyCode.F, 8)
			set:SetAttribute("BSNeedAttr", "BSHoldingJelly")
			set.Triggered:Connect(function(plr) self:setJelly(plr, slot) end)
			local dig = self:_prompt(body, "BS_JellyDig", "DIG IT OUT", "INCOMING CALL",
				num(J.DIG_HOLD, 1.8), Enum.KeyCode.E, 9)
			dig.Triggered:Connect(function(plr) self:digOut(plr, slot) end)
			self.phonePrompts[slot] = { set = set, dig = dig }
			ph.model:GetAttributeChangedSignal("BSRinging"):Connect(function()
				self:_syncDig(slot)
			end)
		end
	end
end

-- PUT THE PHONE IN IT shows (to holders) on every phone that can take one
function OfficeGames:_syncSetPrompts()
	local anyHeld = next(self.held) ~= nil
	local count = 0
	for _ in pairs(self.jellied) do count += 1 end
	local room = count < num(JL().MAX_JELLIED, 2)
	for slot, pp in pairs(self.phonePrompts) do
		promptOn(pp.set, anyHeld and room and self.jellied[slot] == nil)
	end
end

function OfficeGames:_syncDig(slot: number)
	local pp = self.phonePrompts[slot]
	local ph = self:_phone(slot)
	if not pp or not ph then return end
	promptOn(pp.dig, self.jellied[slot] ~= nil and ph.model:GetAttribute("BSRinging") == true)
end

-- the wrapped answer path: a jellied phone is dug out, never answered
function OfficeGames:wrapAnswer()
	local it = self.interact
	if not it or not it.setAnswerHandler or self.answerPrev then return end
	local prev = it._answerHandler
	if not prev then return end
	self.answerPrev = prev
	it:setAnswerHandler(function(plr: Player, slot: number)
		if self.jellied[slot] then return true end   -- swallowed: no answer, no slam
		return prev(plr, slot)
	end)
end

function OfficeGames:isJellied(slot: number): boolean
	return self.jellied[slot] ~= nil
end

local function makeJellyPart(name: string, size: Vector3): Part
	local J = JL()
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Material = Enum.Material.Glass
	p.Color = jellyColour()
	p.Transparency = num(J.TRANSPARENCY, 0.35)
	p.Reflectance = num(J.REFLECTANCE, 0.05)
	p.CastShadow = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	return p
end

-- TAKE A JELLY. `opts.skipReach` / `opts.force` (dev, tests).
function OfficeGames:takeJelly(plr: Player, opts: any?): (boolean, string)
	local o = opts or {}
	local J = JL()
	if not o.force and not self.trading then return false, "not trading" end
	if self.held[plr.Name] then return false, "already holding one" end
	if not o.force and (self.jellyTaken[plr.Name] or 0) >= num(J.PER_DAY, 1) then return false, "one a day" end
	if not o.skipReach then
		local at = nil
		for _, st in pairs(self.vms) do
			if near(plr, st.model:GetPivot().Position, 12) then at = st break end
		end
		if not at then return false, "too far" end
		if at.down then return false, "the machine is down" end
	end
	local char = plr.Character
	local hand = handOf(char)
	if not hand then return false, "no hand" end
	local sz = J.HELD_SIZE
	local size = if typeof(sz) == "Vector3" then sz else Vector3.new(1.1, 0.8, 1.1)
	local part = makeJellyPart("JLY_Held", size)
	part.Anchored = false
	part.Massless = true
	part.CFrame = hand.CFrame * CFrame.new(0, -(hand.Size.Y / 2 + size.Y / 2 - 0.1), -0.2)
	local w = Instance.new("Weld")
	w.Name = "BS_JellyWeld"
	w.Part0 = hand
	w.Part1 = part
	w.C0 = hand.CFrame:ToObjectSpace(part.CFrame)
	w.Parent = part
	part.Parent = char
	self.jellyTaken[plr.Name] = (self.jellyTaken[plr.Name] or 0) + 1
	local rec = { part = part, at = os.clock(), token = self.dayToken, by = plr.Name }
	self.held[plr.Name] = rec
	plr:SetAttribute("BSHoldingJelly", true)
	self:_syncSetPrompts()
	self:_toast(plr, "A JELLY. Lime.")
	self:_sound("JELLY_TAKE", part)
	task.delay(num(J.HELD_SECONDS, 60), function()
		if self.held[plr.Name] == rec then
			self:_dropJelly(plr.Name, "YOU PUT THE JELLY DOWN SOMEWHERE.")
		end
	end)
	return true, "taken"
end

function OfficeGames:_dropJelly(name: string, toast: string?)
	local rec = self.held[name]
	if not rec then return end
	self.held[name] = nil
	if rec.part and rec.part.Parent then rec.part:Destroy() end
	local plr = Players:FindFirstChild(name) :: Player?
	if plr then
		plr:SetAttribute("BSHoldingJelly", nil)
		if toast then self:_toast(plr, toast) end
	end
	self:_syncSetPrompts()
end

-- PUT THE PHONE IN IT. `plr` nil: the intern did it (opts.victim names [B]).
function OfficeGames:setJelly(plr: Player?, slot: number, opts: any?): (any?, string)
	local o = opts or {}
	local J = JL()
	local ph = self:_phone(slot)
	if not ph then return nil, "no such phone" end
	if self.jellied[slot] then return nil, "already in jelly" end
	local count = 0
	for _ in pairs(self.jellied) do count += 1 end
	if count >= num(J.MAX_JELLIED, 2) then return nil, "enough jelly" end
	if plr and not o.force then
		if not self.held[plr.Name] then return nil, "no jelly" end
		if not near(plr, ph.model:GetPivot().Position, 12) then return nil, "too far" end
	end
	if plr then self:_dropJelly(plr.Name, nil) end
	-- the phone's box, padded; bottom flush with the phone's base
	-- OFFICE GAMES (2026-10-15): the box leaves the cords out. With them it
	-- was a 3.5 x 1.0 x 3.2 slab that ran 0.45 into the keyboard; without,
	-- and PAD (0.3, 0.8, 0.3), it is a 2.2 x 1.4 x 2.3 block clear of it.
	local cf, size = phoneCore(ph.model)
	local pad = if typeof(J.PAD) == "Vector3" then J.PAD else Vector3.new(0.3, 0.8, 0.3)
	local box = size + pad
	local base = cf * CFrame.new(0, -size.Y / 2, 0)
	-- OFFICE GAMES (2026-10-15): the map's phones stand 0.07-0.08 above the
	-- desk; the block goes down to the desk top, so no gap shows under it
	local gap = base.Position.Y - self:_deskTopY(ph)
	if gap > 0 and gap < 0.25 then
		box += Vector3.new(0, gap, 0)
		base -= Vector3.new(0, gap, 0)
	end
	local jelly = makeJellyPart("JLY_Jelly", box)
	jelly.Anchored = true
	jelly.CFrame = base * CFrame.new(0, box.Y / 2, 0)
	local link = Instance.new("ObjectValue")
	link.Name = "BS_JellyPhone"
	link.Value = ph.model
	link.Parent = jelly
	jelly:SetAttribute("BSRingSlot", slot)
	jelly.Parent = self:_folder()
	ph.model:SetAttribute("BSJellied", true)
	local victim = if o.victim then Players:FindFirstChild(o.victim) :: Player? else self:_victimOf(ph)
	local desk = self:_deskOf(ph)
	local rec = {
		slot = slot, model = ph.model, part = jelly, by = plr and plr.Name or "intern",
		victim = victim and victim.Name or nil, desk = desk and desk.slot or slot,
		at = os.clock(), token = self.dayToken, rings = 0, dug = nil, missed = 0,
		box = { cf = jelly.CFrame, size = box }, phoneBox = { cf = cf, size = size },
	}
	self.jellied[slot] = rec
	self.lastJelly = rec
	self:_syncSetPrompts()
	self:_syncDig(slot)
	self:_sound("JELLY_SET", jelly)
	-- the line
	local A = plr and plr.Name
	local B = rec.victim
	if not A then
		if B then
			self:_say("JELLY_INTERN", "THE FLOOR", "THE JELLY", ("%s'S PHONE IS IN JELLY"):format(upper(B)),
				"The intern has gone back down.", nil, B)
		else
			self:_say("JELLY_DESK", "THE FLOOR", "THE JELLY", ("THE PHONE ON DESK %d IS IN JELLY"):format(rec.desk),
				"It is lime. Nobody knows why.")
		end
	elseif B == A then
		self:_say("JELLY_OWN", "THE FLOOR", "THE JELLY", ("%s HAS PUT THEIR OWN PHONE IN JELLY"):format(upper(A)),
			"Nobody asked them to.", nil, A)
	elseif B then
		self:_say("JELLY_SET", "THE FLOOR", "THE JELLY", ("%s HAS PUT %s'S PHONE IN JELLY"):format(upper(A), upper(B)),
			"HR has been told. HR is fine with it.", nil, A)
	else
		self:_say("JELLY_DESK", "THE FLOOR", "THE JELLY", ("THE PHONE ON DESK %d IS IN JELLY"):format(rec.desk),
			"It is lime. Nobody knows why.", nil, A)
	end
	return rec, "set"
end

function OfficeGames:_unjelly(slot: number)
	local rec = self.jellied[slot]
	self.jellied[slot] = nil
	if rec then
		if rec.part and rec.part.Parent then rec.part:Destroy() end
		if rec.model and rec.model.Parent then rec.model:SetAttribute("BSJellied", nil) end
	end
	self:_syncSetPrompts()
	self:_syncDig(slot)
end

-- the top of the desk a phone stands on (for the cubes), else its base
function OfficeGames:_deskTopY(ph: any): number
	local d = self:_deskOf(ph)
	local top = d and (d.root or (d.desk and d.desk:FindFirstChild("DSK_Top", true)))
	if top and top:IsA("BasePart") then
		return top.Position.Y + top.Size.Y / 2
	end
	local cf, size = ph.model:GetBoundingBox()
	return cf.Position.Y - size.Y / 2
end

-- DIG IT OUT: the jelly comes off in lumps, then the normal answer path
function OfficeGames:digOut(plr: Player, slot: number, opts: any?): boolean
	local o = opts or {}
	local rec = self.jellied[slot]
	local ph = self:_phone(slot)
	if not rec or not ph then return false end
	if ph.model:GetAttribute("BSRinging") ~= true then return false end
	if not o.skipReach and not near(plr, ph.model:GetPivot().Position, 14) then return false end
	local at = rec.part.Position
	self:_unjelly(slot)
	rec.dug = plr.Name
	rec.dugAt = os.clock()
	-- the lumps stay on the desk till the bell
	local y = self:_deskTopY(ph)
	local n = math.floor(num(JL().CUBES, 6))
	local cube = num(JL().CUBE, 0.3)
	rec.cubes = {}
	-- OFFICE GAMES (2026-10-15): the old 0.7-1.3 ring sat inside the phone
	-- (all 6 cubes, measured). Now a ring just outside the phone's box, and
	-- each spot must be on the desk top and touch nothing but it (keyboard,
	-- monitor, mouse, fan); up to 14 tries each, a cube with no room is skipped.
	local d = self:_deskOf(ph)
	local top = d and (d.root or (d.desk and d.desk:FindFirstChild("DSK_Top", true)))
	local _, core = phoneCore(ph.model)
	local r0 = math.max(core.X, core.Z) / 2 + cube
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ex = { self:_folder() }
	if top then table.insert(ex, top) end
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then table.insert(ex, p.Character) end
	end
	params.FilterDescendantsInstances = ex
	local function fits(pos: Vector3): boolean
		if top and top:IsA("BasePart") then
			local l = top.CFrame:PointToObjectSpace(pos)
			local h = top.Size / 2
			if math.abs(l.X) > h.X - cube or math.abs(l.Z) > h.Z - cube then return false end
		end
		local box = Vector3.new(cube, cube, cube) * 1.4
		return #workspace:GetPartBoundsInBox(CFrame.new(pos + Vector3.new(0, 0.02, 0)), box, params) == 0
	end
	for i = 1, n do
		local spot = nil
		for try = 0, 13 do
			local a = (i / n) * math.pi * 2 + try * 0.9 + self.rng:NextNumber() * 0.5
			local r = r0 + self.rng:NextNumber() * 0.6
			local pos = Vector3.new(at.X + math.cos(a) * r, y + cube / 2, at.Z + math.sin(a) * r)
			if fits(pos) then spot = pos break end
		end
		if spot then
			local c = makeJellyPart("JLY_Cube", Vector3.new(cube, cube, cube))
			c.Anchored = true
			c.CFrame = CFrame.new(spot) * CFrame.Angles(0, self.rng:NextNumber() * math.pi, 0)
			c.Parent = self:_folder()
			table.insert(self.cubes, c)
			table.insert(rec.cubes, c)
		end
	end
	self:_sound("JELLY_DIG", ph.handset)
	local took = false
	if self.answerPrev then
		local ok, res = pcall(self.answerPrev, plr, slot)
		took = ok and res == true
	end
	rec.answered = took
	self:_say("JELLY_DUG", "THE FLOOR", "THE JELLY", ("%s HAS DUG OUT THE PHONE"):format(upper(plr.Name)),
		"It is still a bit lime.", nil, plr.Name)
	return took
end

function OfficeGames:_onRing(kind: string, slot: number, _plr: Player?)
	local rec = self.jellied[slot]
	self:_syncDig(slot)
	if not rec then return end
	if kind == "ring" then
		rec.rings += 1
		self:_say("JELLY_RING", "THE FLOOR", "THE JELLY", "THE PHONE IN THE JELLY IS RINGING",
			"It has been ringing for a while.")
	elseif kind == "missed" then
		rec.missed += 1
		self:_say("JELLY_MISSED", "THE FLOOR", "THE JELLY", "THE PHONE IN THE JELLY RANG OUT",
			"They will call back. They will not.")
	end
end

-- the slot of the desk phone a player sits at, or the nearest one
function OfficeGames:_phoneFor(plr: Player): number?
	local it = self.interact
	if not it then return nil end
	for _, d in ipairs(it.desks or {}) do
		if seatedIn(d.station) == plr then
			for slot, ph in ipairs(it.phones or {}) do
				if ph.model:IsDescendantOf(d.station) then return slot end
			end
		end
	end
	local r = rootOf(plr)
	local best, bestD = nil, math.huge
	for slot, ph in ipairs(it.phones or {}) do
		local d = if r then flat(ph.model:GetPivot().Position - r.Position).Magnitude else slot
		if d < bestD then best, bestD = slot, d end
	end
	return best
end

--[[
	PRANK_JELLY (the colour row): an intern comes up in the lift carrying a
	jelly, walks to a trader's desk and sets the phone; DeskCalls is asked
	to ring that phone FORCE_RING s later. Without SetPieces, or if the
	intern does not make it, the jelly is set anyway.
]]
function OfficeGames:prankJelly(target: string?): any?
	if not self.trading then return nil end
	local plr: Player? = if target then Players:FindFirstChild(target) :: Player? else nil
	if not plr then
		local list = self:_traders()
		if #list == 0 then return nil end
		plr = list[self.rng:NextInteger(1, #list)]
	end
	local victim = plr :: Player
	local slot = self:_phoneFor(victim)
	local rec = { victim = victim.Name, slot = slot, stage = "start", at = os.clock(), token = self.dayToken }
	self.lastPrank = rec
	if not slot then rec.stage = "no phone" return rec end
	local ph = self:_phone(slot)
	local sp = self.setPieces
	local ok, err = pcall(function()
		if not (sp and sp._visitor and sp._walkPath) then return end
		local token = sp.dressToken
		local alive = function() return sp.dressToken == token and self.trading and rec.token == self.dayToken end
		local m = sp:_visitor("INT_Intern", alive, num(JL().WALK_SPEED, 12))
		if not m then return end
		rec.intern = m
		local aliveM = function() return alive() and m.Parent ~= nil end
		local hand = handOf(m)
		if hand then
			local J = JL()
			local size = if typeof(J.HELD_SIZE) == "Vector3" then J.HELD_SIZE else Vector3.new(1.1, 0.8, 1.1)
			local bowl = makeJellyPart("JLY_Held", size)
			bowl.Massless = true
			bowl.CFrame = hand.CFrame * CFrame.new(0, -(hand.Size.Y / 2 + size.Y / 2 - 0.1), -0.2)
			local w = Instance.new("Weld")
			w.Part0, w.Part1 = hand, bowl
			w.C0 = hand.CFrame:ToObjectSpace(bowl.CFrame)
			w.Parent = bowl
			bowl.Parent = m
		end
		rec.stage = "walking"
		local at = ph.model:GetPivot().Position
		local nav = sp:_nav(1.6)
		local path = sp._standOff and sp:_standOff(nav, sp.liftOut, at, { 1.6, 2.2, 2.9, 3.6, 4.4 }, 8)
		if not path then path = { sp.liftOut, at + Vector3.new(0, 0, 3) } end
		if not sp:_walkPath(m, path, aliveM) then return end
		sp:_face(m, at, 0.4)
		if not aliveM() then return end
		rec.stage = "arrived"
		local held = m:FindFirstChild("JLY_Held")
		if held then held:Destroy() end
		task.spawn(function() sp:_visitorLeave(m, aliveM) end)
	end)
	if not ok then warn("[OfficeGames] the jelly intern: " .. tostring(err)) end
	if not self.trading or rec.token ~= self.dayToken then rec.stage = "bell" return rec end
	if not self.jellied[slot] then
		local set = self:setJelly(nil, slot, { victim = victim.Name })
		rec.set = set ~= nil
	end
	rec.stage = "set"
	local lo, hi = range(JL().FORCE_RING, 15, 25)
	rec.ringIn = lo + (hi - lo) * self.rng:NextNumber()
	if self.calls and self.calls.ringSoon then self.calls:ringSoon(slot, rec.ringIn) end
	return rec
end

-- ═════════════════════════════════════════════════════════════════════
-- THE SHAKE
-- ═════════════════════════════════════════════════════════════════════
-- the drop and tip odds, lucky or not (pure)
function OfficeGames.oddsFor(lucky: boolean, cfg: any?): (number, number)
	local S = cfg or SH()
	if lucky then return num(S.DROP_LUCKY, 0.35), num(S.TIP_LUCKY, 0.04) end
	return num(S.DROP_CHANCE, 0.22), num(S.TIP_CHANCE, 0.10)
end

function OfficeGames:_lucky(): boolean
	local f = self.fortune
	return f ~= nil and f.isLucky ~= nil and f:isLucky() == true
end

function OfficeGames:_setupVending()
	local it = self.interact
	for slot, v in ipairs(it.vendors or {}) do
		local model = v.model
		local home = model:GetPivot()
		local bcf, bsize = model:GetBoundingBox()
		local out = flat(v.outward)
		out = if out.Magnitude > 0.05 then out.Unit else Vector3.xAxis
		-- OFFICE GAMES (2026-10-15): v.outward points from the centre to the flap,
		-- and the map's flap is off to one side, so it was 31 degrees off the
		-- front: the machine fell diagonally and lay askew (top 5.35 up, not
		-- 3.6). Snapped to the box's horizontal axis nearest it: the real front.
		local best, bestDot = out, -math.huge
		for _, ax in ipairs({ bcf.RightVector, -bcf.RightVector, bcf.LookVector, -bcf.LookVector }) do
			local a = flat(ax)
			if a.Magnitude > 0.05 and a.Unit:Dot(out) > bestDot then best, bestDot = a.Unit, a.Unit:Dot(out) end
		end
		out = best
		-- OFFICE GAMES (2026-10-15): the map's VM_Panel carries a dead "Use"
		-- prompt (E, no script) that took the E key from BROWSE and LIFT IT.
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("ProximityPrompt") and d.Name == "ProximityPrompt" and not CollectionService:HasTag(d, OfficeGames.PROMPT_TAG) then
				d:Destroy()
			end
		end
		-- the front-bottom edge: the line it rocks and falls about
		local rel = bcf:VectorToObjectSpace(out)
		local half = bsize / 2
		local frontDepth = math.abs(rel.X) * half.X + math.abs(rel.Y) * half.Y + math.abs(rel.Z) * half.Z
		local edge = Vector3.new(bcf.Position.X, bcf.Position.Y - half.Y, bcf.Position.Z) + out * frontDepth
		local anchor = v.flap
		local keypad = model:FindFirstChild("VM_Keypad", true)
		if keypad and keypad:IsA("BasePart") then anchor = keypad end
		local st = {
			slot = slot, model = model, v = v, home = home, out = out, edge = edge,
			axis = Vector3.yAxis:Cross(out).Unit, box = { cf = bcf, size = bsize },
			stuck = nil, down = nil, angle = 0, token = 0, groups = nil, holds = {}, lifts = {},
		}
		local S = SH()
		st.jellyPrompt = self:_prompt(anchor, "BS_JellyTake", "TAKE A JELLY", "VENDING MACHINE",
			num(JL().TAKE_HOLD, 0.4), Enum.KeyCode.F, 9)
		st.jellyPrompt.Triggered:Connect(function(plr)
			local ok, why = self:takeJelly(plr)
			if not ok and why == "one a day" then self:_toast(plr, "ONE JELLY A DAY.") end
		end)
		st.shakePrompt = self:_prompt(anchor, "BS_Shake", "SHAKE IT", "VENDING MACHINE", 0, Enum.KeyCode.R, 9)
		st.shakePrompt.Triggered:Connect(function(plr) self:shake(plr, slot) end)
		-- (2026-10-21): BROWSE (Purchases.client) shares VM_Keypad; on touch
		-- OnePerButton showed only TAKE A JELLY. AlwaysShow, stacked by
		-- PromptStyle (BSStackOrder: BROWSE 1, the jelly 2, the shake 3).
		for i, p in ipairs({ st.jellyPrompt, st.shakePrompt }) do
			p.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
			p:SetAttribute("BSStackOrder", i + 1)
		end
		st.liftPrompt = self:_prompt(anchor, "BS_LiftVM", "LIFT IT", "VENDING MACHINE",
			num(S.LIFT_SOLO, 4), Enum.KeyCode.E, 11)
		st.liftPrompt.Triggered:Connect(function(plr) self:liftBy({ plr.Name }, slot) end)
		st.liftPrompt.PromptButtonHoldBegan:Connect(function(plr) self:_liftHold(st, plr, true) end)
		st.liftPrompt.PromptButtonHoldEnded:Connect(function(plr) self:_liftHold(st, plr, false) end)
		self.vms[slot] = st
		self:_syncVM(st)
	end
end

function OfficeGames:_syncVM(st: any)
	promptOn(st.jellyPrompt, not st.down)
	promptOn(st.shakePrompt, st.stuck ~= nil and not st.down)
	promptOn(st.liftPrompt, st.down ~= nil)
	st.model:SetAttribute("BSStuck", if st.stuck then true else nil)
	st.model:SetAttribute("BSVendDown", if st.down then true else nil)
end

function OfficeGames:vendAllowed(_plr: Player, slot: number): boolean
	local st = self.vms[slot]
	return not (st and st.down)
end

-- the machine's pivot rotated `deg` about its front-bottom edge (+ = forward)
function OfficeGames:_pivotAt(st: any, deg: number): CFrame
	local e = st.edge
	return CFrame.new(e) * CFrame.fromAxisAngle(st.axis, math.rad(deg)) * CFrame.new(-e) * st.home
end

function OfficeGames:_setAngle(st: any, deg: number)
	st.angle = deg
	local cf = self:_pivotAt(st, deg)
	st.model:PivotTo(cf)
	local s = st.stuck
	if s and s.part and s.part.Parent and s.rel then
		s.part.CFrame = cf * s.rel
	end
end

-- tween the angle through `legs` ({ deg, seconds, style, dir }); cancelled by st.token
function OfficeGames:_swing(st: any, legs: { any }): boolean
	st.token += 1
	local token = st.token
	for _, leg in ipairs(legs) do
		local from, to, secs = st.angle, leg[1], math.max(leg[2], 0.01)
		local style = leg[3] or Enum.EasingStyle.Sine
		local dir = leg[4] or Enum.EasingDirection.InOut
		local t0 = os.clock()
		while true do
			if st.token ~= token then return false end
			local a = math.clamp((os.clock() - t0) / secs, 0, 1)
			local k = TweenService:GetValue(a, style, dir)
			self:_setAngle(st, from + (to - from) * k)
			if a >= 1 then break end
			task.wait()
		end
	end
	return st.token == token
end

-- the vend hook: does this free vend stick?
function OfficeGames:_maybeStick(plr: Player, snack: BasePart, v: any, slot: number): boolean
	local st = self.vms[slot]
	if not st or st.stuck or st.down then return false end
	local forced = self.stickNext[plr.Name] == true
	if not forced and self.rng:NextNumber() >= num(SH().STUCK_CHANCE, 0.15) then return false end
	self.stickNext[plr.Name] = nil
	local S = SH()
	snack.Anchored = true
	snack.CanCollide = false
	snack.AssemblyLinearVelocity = Vector3.zero
	-- just behind the glass, at the coil above the flap
	local at = v.flap.Position + Vector3.yAxis * num(S.STUCK_RISE, 1.6) - st.out * num(S.STUCK_INSET, 0.35)
	-- OFFICE GAMES (2026-10-15): tipped forward, hanging off its coil, so it
	-- reads as stuck and not as one more of the machine's own display rows
	snack.CFrame = CFrame.lookAt(at, at + st.out) * CFrame.Angles(math.rad(-22), 0, math.rad(8))
	local rec = { part = snack, by = plr.Name, at = os.clock(), shakes = 0, token = self.dayToken,
		rel = st.model:GetPivot():ToObjectSpace(snack.CFrame) }
	st.stuck = rec
	self.lastShake = { slot = slot, stuck = rec, at = os.clock(), events = {} }
	self:_syncVM(st)
	self:_toast(plr, "IT IS STUCK.")
	task.delay(num(S.STUCK_TIMEOUT, 90), function()
		if st.stuck ~= rec then return end
		if st.down then return end
		st.stuck = nil
		if rec.part and rec.part.Parent then rec.part:Destroy() end
		self:_syncVM(st)
		self:_toast(Players:FindFirstChild(rec.by) :: Player?, "IT LIVES THERE NOW.")
	end)
	return true
end

-- the stuck snack falls out of the flap into the normal EAT IT path
function OfficeGames:_drop(st: any): boolean
	local rec = st.stuck
	if not rec then return false end
	st.stuck = nil
	self:_syncVM(st)
	local p = rec.part
	if not p or not p.Parent then return false end
	p.Anchored = false
	p.CanCollide = true
	p.CFrame = CFrame.new(st.v.flap.Position + st.out * 0.6 + Vector3.new(0, -0.2, 0))
	p.AssemblyLinearVelocity = st.out * 6 + Vector3.new(0, 2, 0)
	pcall(function() p:SetNetworkOwner(nil) end)
	if self.interact and self.interact.adoptSnack then self.interact:adoptSnack(p) end
	rec.dropped = os.clock()
	if self.lastShake and self.lastShake.stuck == rec then self.lastShake.dropped = true end
	return true
end

-- SHAKE IT. Returns "rock" | "drop" | "tip" | nil.
function OfficeGames:shake(plr: Player, slot: number, opts: any?): string?
	local o = opts or {}
	local st = self.vms[slot]
	if not st or not st.stuck or st.down or st.rocking then return nil end
	local S = SH()
	if not o.skipReach and not near(plr, st.model:GetPivot().Position, 11) then return nil end
	local now = os.clock()
	local last = st.lastShake and st.lastShake[plr.Name]
	if not o.force and last and now - last < num(S.SHAKE_COOLDOWN, 0.45) then return nil end
	st.lastShake = st.lastShake or {}
	st.lastShake[plr.Name] = now
	local rec = st.stuck
	rec.shakes += 1
	local drop, tip = OfficeGames.oddsFor(self:_lucky())
	local ev = { n = rec.shakes, who = plr.Name, drop = drop, tip = tip }
	if self.lastShake then table.insert(self.lastShake.events, ev) end
	self:_sound("SHAKE", st.v.flap)
	-- the tip is rolled before the drop
	if rec.shakes >= num(S.TIP_AFTER, 3) and self.rng:NextNumber() < tip then
		ev.out = "tip"
		task.spawn(function() self:tip(slot, plr) end)
		return "tip"
	end
	local dropped = self.rng:NextNumber() < drop
	ev.out = if dropped then "drop" else "rock"
	st.rocking = true
	task.spawn(function()
		local r = num(S.ROCK_DEG, 3)
		local t = num(S.ROCK_TIME, 0.08)
		self:_swing(st, { { r, t }, { -r, t * 2 }, { 0, t } })
		st.rocking = false
		if dropped and st.stuck == rec and not st.down then self:_drop(st) end
	end)
	if dropped then rec.willDrop = true end
	return ev.out
end

-- The tip: the machine falls forward about its front-bottom edge; whoever
-- is in front of it goes down with it.
function OfficeGames:tip(slot: number, shaker: Player?): boolean
	local st = self.vms[slot]
	if not st or st.down then return false end
	local S = SH()
	st.down = { at = os.clock(), by = shaker and shaker.Name or nil, token = self.dayToken }
	st.rocking = false
	st.holds, st.lifts = {}, {}
	-- nobody is trapped under it
	if not st.groups then
		st.groups = {}
		for _, p in ipairs(st.model:GetDescendants()) do
			if p:IsA("BasePart") then
				st.groups[p] = p.CollisionGroup
				p.CollisionGroup = if ActorCollision then ActorCollision.ACTORS else p.CollisionGroup
			end
		end
	end
	self:_syncVM(st)
	-- under it? in front of the front edge, within 6 studs
	local under = false
	local r = shaker and rootOf(shaker)
	if r then
		local d = flat(r.Position - st.edge)
		under = d.Magnitude <= num(S.UNDER_RADIUS, 6) and d:Dot(st.out) > -1
	end
	st.down.under = under
	if self.lastShake then self.lastShake.tipped = true self.lastShake.under = under end
	task.spawn(function()
		local fell = self:_swing(st, { { num(S.TIP_DEG, 82), num(S.TIP_TIME, 0.45), Enum.EasingStyle.Quad, Enum.EasingDirection.In } })
		if not fell then return end
		self:_sound("TIP", st.v.flap)
	end)
	if under and shaker then
		task.delay(num(S.TIP_TIME, 0.45) * 0.7, function()
			if not st.down then return end
			local b = self.bodies
			if b and b.ragdoll then
				pcall(function() b:ragdoll(shaker, num(S.RAGDOLL_SECONDS, 3.5), { push = st.out * 6 }) end)
			end
		end)
		self:_say("SHAKE_TIP", "THE FLOOR", "THE VENDING MACHINE",
			("THE VENDING MACHINE HAS FALLEN ON %s"):format(upper(shaker.Name)), "The snack is fine.", nil, shaker.Name)
	else
		self:_say("SHAKE_TIP_EMPTY", "THE FLOOR", "THE VENDING MACHINE", "THE VENDING MACHINE HAS FALLEN OVER",
			"Nobody was under it. This time.")
	end
	-- nobody lifts it: it stands itself up (the fallback)
	local down = st.down
	task.delay(num(S.DOWN_MAX, 45), function()
		if st.down == down then self:liftBy({}, slot, { silent = true }) end
	end)
	return true
end

-- LIFT IT, two at once: each completes a LIFT_PAIR hold inside PAIR_WINDOW
function OfficeGames:_liftHold(st: any, plr: Player, began: boolean)
	if not st.down then return end
	if not began then
		st.holds[plr.Name] = nil
		return
	end
	local mark = {}
	st.holds[plr.Name] = mark
	local S = SH()
	task.delay(num(S.LIFT_PAIR, 1.0), function()
		if st.holds[plr.Name] ~= mark or not st.down then return end
		self:liftHeld(plr.Name, st.slot)
	end)
end

-- A completed LIFT_PAIR hold by `name`. Two different names inside
-- PAIR_WINDOW stand it up. Returns true if it went up.
function OfficeGames:liftHeld(name: string, slot: number): boolean
	local st = self.vms[slot]
	if not st or not st.down then return false end
	local now = os.clock()
	st.lifts[name] = now
	local w = num(SH().PAIR_WINDOW, 1.5)
	for other, at in pairs(st.lifts) do
		if other ~= name and now - at <= w then
			return self:liftBy({ other, name }, slot)
		end
	end
	return false
end

-- Stand it back up (names: who lifted; {} = it stood itself up).
function OfficeGames:liftBy(names: { string }, slot: number, opts: any?): boolean
	local o = opts or {}
	local st = self.vms[slot or 1]
	if not st or not st.down or st.lifting then return false end
	local S = SH()
	st.lifting = true
	local ok = self:_swing(st, { { 0, num(S.LIFT_TIME, 0.6), Enum.EasingStyle.Quad, Enum.EasingDirection.Out } })
	st.lifting = false
	if not ok and st.angle ~= 0 then return false end
	st.model:PivotTo(st.home)
	st.angle = 0
	if st.stuck and st.stuck.part and st.stuck.part.Parent and st.stuck.rel then
		st.stuck.part.CFrame = st.home * st.stuck.rel
	end
	self:_restoreGroups(st)
	st.down = nil
	st.holds, st.lifts = {}, {}
	-- still in there?
	local still = false
	if st.stuck then
		still = self.rng:NextNumber() < num(S.STILL_STUCK, 0.5)
		if not still then self:_drop(st) end
	end
	self:_syncVM(st)
	if self.lastShake then self.lastShake.lifted = { names = names, still = still, at = os.clock() } end
	if o.silent or #names == 0 then return true end
	if #names >= 2 then
		local blurb = if still then "The snack is still in there."
			elseif self.lastShake and self.lastShake.dropped then "The snack fell out."
			else "Nobody knows where the snack went."
		self:_say("SHAKE_LIFT_PAIR", "THE FLOOR", "THE VENDING MACHINE",
			("%s AND %s HAVE STOOD THE VENDING MACHINE UP"):format(upper(names[1]), upper(names[2])), blurb, nil, names[1])
	else
		self:_say("SHAKE_LIFT_SOLO", "THE FLOOR", "THE VENDING MACHINE",
			("%s HAS STOOD THE VENDING MACHINE UP ALONE"):format(upper(names[1])), "It took a while.", nil, names[1])
	end
	return true
end

function OfficeGames:_restoreGroups(st: any)
	if not st.groups then return end
	for p, g in pairs(st.groups) do
		if p.Parent then p.CollisionGroup = g end
	end
	st.groups = nil
end

-- the bell: the exact saved pivot, the prompts, no stuck snack
function OfficeGames:_restoreVM(st: any)
	st.token += 1
	st.rocking = false
	st.lifting = false
	st.model:PivotTo(st.home)
	st.angle = 0
	self:_restoreGroups(st)
	st.down = nil
	st.holds, st.lifts = {}, {}
	local s = st.stuck
	st.stuck = nil
	if s and s.part and s.part.Parent then s.part:Destroy() end
	self:_syncVM(st)
end

-- ═════════════════════════════════════════════════════════════════════
-- THE CORNER
-- ═════════════════════════════════════════════════════════════════════
function OfficeGames:_tvBusy(): boolean
	local sp = self.setPieces
	if not sp then return false end
	local now = os.clock()
	local SPC = (Config :: any).SET_PIECES or {}
	local tb = sp.throwbackRec
	if tb and tb.at and now - tb.at < num((SPC.THROWBACK or {}).HOLD, 11) then return true end
	if sp.lastBroadcast and now - sp.lastBroadcast < num((SPC.BROADCAST or {}).HOLD, 9) then return true end
	if sp.lastBulletin and now - sp.lastBulletin < num(((Config :: any).NEWS_BULLETIN or {}).HOLD, 8) then return true end
	return false
end

function OfficeGames:cornerApplicable(): boolean
	if firedToday("THROWBACK") then return false end
	local sp = self.setPieces
	if sp and sp.lastBroadcast and sp.lastBroadcast > self.dayStartAt and self.dayStartAt > 0 then return false end
	return self:_left() >= num(CO().SECONDS, 24) + num(CO().MIN_LEFT, 6)
end

function OfficeGames:corner(force: boolean?): any?
	if not self.trading then return nil end
	if self.cornerRec and not self.cornerRec.over then return nil end
	local C = CO()
	local token = self.dayToken
	local rec = { token = token, at = os.clock(), over = false, result = nil }
	self.cornerRec = rec
	-- the TV is busy with something else: the land waits for it
	local waited = os.clock()
	while self:_tvBusy() and os.clock() - waited < num(C.TV_WAIT, 12) do
		task.wait(0.25)
		if rec.over or self.dayToken ~= token or not self.trading then return rec end
	end
	local f = force
	if f == nil then f = self.cornerForce end
	self.cornerForce = nil
	local hit = if f ~= nil then f else self.rng:NextNumber() < num(C.CHANCE, 0.35)
	local seed = self.rng:NextInteger(1, 2 ^ 30)
	local plan = Screensaver.plan(seed, hit, C)
	rec.hit = hit
	rec.seed = seed
	rec.plan = plan
	rec.t0 = workspace:GetServerTimeNow()
	self.lastCorner = rec
	local colours = {}
	for _, c in ipairs(C.COLOURS or {}) do
		if typeof(c) == "Color3" then table.insert(colours, c) end
	end
	self.setPiece:FireAllClients({
		kind = "screensaver", t0 = rec.t0, plan = plan, seconds = plan.seconds,
		lw = num(C.LW, 0.26), lh = num(C.LH, 0.12), colours = colours,
		text = C.TEXT or "STONK STREET",
	})
	self:_say("CORNER_LAND", "THE FIRM", "THE CORNER", "IT IS GOING TO HIT THE CORNER",
		"Everybody is watching the TV.", "up")
	task.delay(plan.resolveAt + 0.3, function()
		if rec.over or self.cornerRec ~= rec or rec.token ~= self.dayToken or not self.trading then return end
		self:_cornerResolve(rec)
	end)
	return rec
end

function OfficeGames:_cornerResolve(rec: any)
	rec.over = true
	if self.cornerRec == rec then self.cornerRec = nil end
	local C = CO()
	if rec.hit then
		rec.result = "hit"
		local secs = num(C.LUCK, 45)
		if self.fortune and self.fortune.addLuck then self.fortune:addLuck(secs) end
		rec.luck = secs
		self:_say("CORNER_HIT", "THE FIRM", "THE CORNER", "IT HIT THE CORNER",
			("Everybody is lucky for %d seconds."):format(math.floor(secs + 0.5)), "up")
	else
		rec.result = "miss"
		self:_say("CORNER_MISS", "THE FLOOR", "THE CORNER", "IT DID NOT HIT THE CORNER",
			"It was very close. Nobody is talking about it.")
	end
end

-- ═════════════════════════════════════════════════════════════════════
-- THE BRIEFCASE
-- ═════════════════════════════════════════════════════════════════════
function OfficeGames:_caseTemplate(): string?
	local B = BR()
	if not PropMesh then return nil end
	for _, n in ipairs({ B.MODEL or "BRF_Briefcase", B.FALLBACK or "BAG_MeshBag" }) do
		if PropMesh.has(n) then return n end
	end
	return nil
end

function OfficeGames:caseApplicable(): boolean
	if self.wireToday or firedToday("WIRE") then return false end
	if self:_left() < num(BR().MIN_LEFT, 35) then return false end
	if #self:_traders() == 0 then return false end
	return self:_caseTemplate() ~= nil
end

local function axisOrder(size: Vector3): (number, number, number)
	local s = { size.X, size.Y, size.Z }
	local idx = { 1, 2, 3 }
	table.sort(idx, function(a, b) return s[a] < s[b] end)
	return idx[1], idx[2], idx[3] -- thin, mid, long
end

-- a rotation taking the host's local axes to world axes: images[i] = where local axis i goes
local function rotFrom(images: { Vector3 }): CFrame
	local x, y = images[1], images[2]
	return CFrame.fromMatrix(Vector3.zero, x, y, x:Cross(y))
end

--[[
	The case: an invisible host box the size of the mesh (the prompt, the
	weld, the physics), the mesh welded on as a skin. `flat` lies on the
	thinnest side; `held` stands on its edge, handle up (the mesh's own up
	is a guess: check in Studio).
]]
function OfficeGames:_buildCase(): (Model?, BasePart?, CFrame?, CFrame?)
	local name = self:_caseTemplate()
	if not name then return nil, nil, nil, nil end
	local B = BR()
	local mesh = PropMesh.clone(name)
	if not mesh then return nil, nil, nil, nil end
	local c, size = PropMesh.localBounds(mesh)
	local s = num(B.LENGTH, 1.7) / math.max(size.X, size.Y, size.Z, 1e-3)
	PropMesh.scale(mesh, s)
	c, size = c * s, size * s
	local host = Instance.new("Part")
	host.Name = "BRF_Host"
	host.Size = size
	host.Transparency = 1
	host.CanCollide = false
	host.CanTouch = false
	host.CanQuery = true
	host.Anchored = true
	host.CFrame = mesh:GetPivot() * CFrame.new(c)
	PropMesh.weld(mesh, host)
	local model = Instance.new("Model")
	model.Name = "BRF_Case"
	host.Parent = model
	model:SetAttribute("BSMesh", name)
	-- OFFICE GAMES (2026-10-15): measured in Studio. BRF_Briefcase is an OPEN
	-- case of cash, authored upright (shell down, lid standing at the back,
	-- handle on the front; its box is nearly a cube, 1.70 x 1.63 x 1.70), and
	-- BAG_MeshBag is authored standing too. The "thinnest side down" guess
	-- happened to keep it upright on the desk, and the "on its edge" carry
	-- turned it on its side, handle at the bottom, 0.18 into the floor. Both
	-- keep the authored orientation now; the carry is in front of the body
	-- (_caseWeld), so the cash shows.
	local flatRot, heldRot = CFrame.identity, CFrame.identity
	host.CFrame = CFrame.new(host.Position) * flatRot
	model.WorldPivot = CFrame.new(host.Position)
	return model, host, flatRot, heldRot
end

function OfficeGames:_deskFor(plr: Player): any?
	local sp = self.setPieces
	if not sp or not sp._desks then return nil end
	local desks = sp:_desks()
	for _, d in ipairs(desks) do
		local station = d.model.Parent
		if station and seatedIn(station) == plr then return d end
	end
	local r = rootOf(plr)
	local best, bestD = nil, math.huge
	for _, d in ipairs(desks) do
		local dd = if r then flat(d.top.Position - r.Position).Magnitude else 0
		if dd < bestD then best, bestD = d, dd end
	end
	return best
end

-- OFFICE GAMES (2026-10-15): the case standing on the floor at `at` (its
-- bottom on whatever is under it), its handle towards `faceTo`. True when
-- it touches nothing there but the floor.
function OfficeGames:_caseOnFloor(rec: any, at: Vector3, faceTo: Vector3?): boolean
	-- MINI GOLF (2026-10-17): never on THE BACK NINE (design risk 5). The felt is the one
	-- thing on the course that collides, so the floor ray would stop on it. Measured: the
	-- trader chairs sit at x -26, their spots reach -29.6, the course box ends at -38: a guard.
	local okG, G = pcall(function() return require(Shared:WaitForChild("GolfCourse")) end)
	if okG and G and G.onCourse then
		-- GOLF v2 (2026-10-21): five holes round the office now, each its own box
		if G.onCourse(at, 0.5) then return false end
	elseif okG and G and G.box then
		local c, half = G.box()
		if math.abs(at.X - c.X) <= half.X + 0.5 and math.abs(at.Z - c.Z) <= half.Z + 0.5 then return false end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ex = { rec.model }
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then table.insert(ex, p.Character) end
	end
	params.FilterDescendantsInstances = ex
	local hit = workspace:Raycast(at + Vector3.new(0, 3, 0), Vector3.new(0, -12, 0), params)
	local y = if hit then hit.Position.Y else at.Y - 2.8
	local look = if faceTo then flat(faceTo - at) else Vector3.zero
	local yaw = if look.Magnitude > 0.05 then CFrame.lookAt(Vector3.zero, look.Unit) else CFrame.identity
	local host = rec.host
	host.CFrame = CFrame.new(at.X, 0, at.Z) * yaw * rec.flatRot
	local _, size = rec.model:GetBoundingBox()
	local bottom = host.Position.Y - size.Y / 2
	host.CFrame = host.CFrame + Vector3.new(0, y - bottom, 0)
	if hit then table.insert(ex, hit.Instance) end
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	op.FilterDescendantsInstances = ex
	for _, q in ipairs(workspace:GetPartBoundsInBox(host.CFrame + Vector3.new(0, 0.08, 0), host.Size - Vector3.new(0.12, 0.12, 0.12), op)) do
		if q.CanCollide or q.Transparency < 1 then return false end
	end
	return true
end

function OfficeGames:_caseAlive(rec: any): boolean
	return self.caseRec == rec and not rec.over and rec.token == self.dayToken and self.trading
end

function OfficeGames:briefcase(target: string?): any?
	if not self.trading then return nil end
	if self.caseRec and not self.caseRec.over then return nil end
	local B = BR()
	local plr: Player? = if target then Players:FindFirstChild(target) :: Player? else nil
	if not plr then
		local list = self:_traders()
		if #list == 0 then return nil end
		plr = list[self.rng:NextInteger(1, #list)]
	end
	local owner = plr :: Player
	local model, host, flatRot, heldRot = self:_buildCase()
	if not model then
		self.lastCase = { result = "no prop", at = os.clock() }
		return self.lastCase
	end
	local lo, hi = range(B.LIFT_AT, 16, 28)
	local liftAt = self.caseFastNext or (lo + (hi - lo) * self.rng:NextNumber())
	self.caseFastNext = nil
	local rec = {
		token = self.dayToken, at = os.clock(), liftAt = liftAt, over = false, result = nil,
		model = model, host = host, flatRot = flatRot, heldRot = heldRot, owner = owner.Name,
		holder = nil, lastHolder = nil, touched = false, heat = {}, lastLine = -math.huge,
		paid = 0, charged = 0, desk = nil, prompts = {},
	}
	self.caseRec = rec
	self.lastCase = rec
	self.caseToday = true
	-- on the owner's desk, flat, on a clear patch (not in the monitor)
	local d = self:_deskFor(owner)
	model.Parent = self:_folder()
	if d and self.setPieces and self.setPieces._deskSpot then
		rec.desk = d.model
		local r = rootOf(owner)
		local faceTo = r and r.Position or nil
		local cf, clear = self.setPieces:_deskSpot(d.top, model, faceTo)
		model:PivotTo(cf)
		rec.clear = clear
		-- OFFICE GAMES (2026-10-15): the open case is a 1.7-stud cube and the
		-- trader desks are full (monitor, keyboard, mouse, calculator, phone,
		-- fan): only 1 of the 6 had room, and with none _deskSpot fell back
		-- to the middle, inside the monitor. No room: on the floor beside
		-- the owner's chair instead, handle towards them.
		if not clear and r then
			rec.desk = nil
			local rc = r.CFrame
			for _, off in ipairs({ rc.RightVector * 2.6, -rc.RightVector * 2.6, -rc.LookVector * 2.6,
				rc.RightVector * 3.6, -rc.RightVector * 3.6, -rc.LookVector * 3.6 }) do
				if self:_caseOnFloor(rec, r.Position + off, r.Position) then break end
			end
		end
	else
		local r = rootOf(owner)
		local at = if r then r.Position - Vector3.new(0, 2.5, 0) else Vector3.new(0, 0.2, 0)
		model:PivotTo(CFrame.new(at))
	end
	rec.restCF = host.CFrame
	-- the prompts
	rec.prompts.pick = self:_prompt(host, "BS_CasePick", "PICK IT UP", "BRIEFCASE", num(B.PICK_HOLD, 0.3), Enum.KeyCode.E, 8)
	rec.prompts.pick.Triggered:Connect(function(p) self:casePick(p) end)
	rec.prompts.put = self:_prompt(host, "BS_CasePut", "PUT IT DOWN", "BRIEFCASE", num(B.PUT_HOLD, 0.2), Enum.KeyCode.E, 8)
	rec.prompts.put.Triggered:Connect(function(p) self:casePut(p) end)
	rec.prompts.take = self:_prompt(host, "BS_CaseTake", "TAKE IT", "BRIEFCASE", num(B.TAKE_HOLD, 0.6), Enum.KeyCode.E,
		num(B.TAKE_RADIUS, 6))
	rec.prompts.take.Triggered:Connect(function(p) self:caseTake(p) end)
	self:_caseSync(rec)
	self:_say("CASE_LAND", "THE FIRM", "THE BRIEFCASE", "THE LIFT IS COMING FOR THE BRIEFCASE",
		"Somebody has to be holding it at the doors. Holding it gets noticed.", "warn")
	-- the clock nobody is told about, and the Heat while it is held
	task.spawn(function()
		local step = 0.5
		while self:_caseAlive(rec) do
			task.wait(step)
			if not self:_caseAlive(rec) then return end
			if self:_arresting() then
				self:_caseEnd(rec, "arrest")
				return
			end
			if rec.holder then
				if not self:_canHold(rec.holder) then
					self:_caseDrop(rec, nil)
				else
					local amt = num(B.HEAT_PER_SEC, 0.7) * step
					rec.heat[rec.holder] = (rec.heat[rec.holder] or 0) + amt
					if self.heat and self.heat.accrue then self.heat:accrue(amt, "BRIEFCASE", rec.holder) end
				end
			end
			if os.clock() - rec.at >= rec.liftAt then
				self:_caseLift(rec)
				return
			end
		end
	end)
	return rec
end

function OfficeGames:_arresting(): boolean
	local a = self.arrest
	if a and a.active == true then return true end
	local h = self.heat
	return h ~= nil and h._arresting == true
end

-- dead, seated, ragdolled, crawling, staged (anchored) or gone: dropped
function OfficeGames:_canHold(name: string): boolean
	local plr = Players:FindFirstChild(name) :: Player?
	local r = rootOf(plr)
	local hum = humOf(plr)
	if not r or not hum then return false end
	if hum.SeatPart ~= nil or r.Anchored then return false end
	local b = self.bodies
	if b then
		local ok, rag = pcall(function() return b:isRagdolled(plr) end)
		if ok and rag then return false end
		local ok2, crawl = pcall(function() return b.isCrawling and b:isCrawling(plr) end)
		if ok2 and crawl then return false end
	end
	return true
end

function OfficeGames:_caseSync(rec: any)
	local p = rec.prompts
	local loose = rec.holder == nil and not rec.locked
	promptOn(p.pick, loose)
	promptOn(p.put, rec.holder ~= nil and not rec.locked)
	promptOn(p.take, rec.holder ~= nil and not rec.locked)
	if p.put then p.put:SetAttribute("BSOnlyFor", rec.holder) end
	if p.take then p.take:SetAttribute("BSNotFor", rec.holder) end
	rec.model:SetAttribute("BSHolder", rec.holder)
end

function OfficeGames:_caseLine(rec: any, id: string, text: string, blurb: string, who: string?)
	local now = os.clock()
	if now - rec.lastLine < num(BR().LINE_GAP, 3) then return end
	rec.lastLine = now
	self:_say(id, "THE FLOOR", "THE BRIEFCASE", text, blurb, nil, who)
end

function OfficeGames:_caseWeld(rec: any, plr: Player): boolean
	local char = plr.Character
	local hand = handOf(char)
	local hum = humOf(plr)
	local root = rootOf(plr)
	if not hand or not hum or not root then return false end
	local host = rec.host
	for _, w in ipairs(host:GetChildren()) do
		if w.Name == "BS_CaseWeld" then w:Destroy() end
	end
	host.Anchored = false
	host.Massless = true
	for _, d in ipairs(host:GetDescendants()) do
		if d:IsA("BasePart") then d.Massless = true end
	end
	-- OFFICE GAMES (2026-10-15): carried open in front of the body at the
	-- belt, handle towards the holder, lid away, so everyone sees the cash
	-- (it hung under the hand on its side, into the floor). Welded to the
	-- root, not the hand: the walk's arm swing threw it about.
	host.CFrame = root.CFrame * CFrame.new(0, -0.55, -(host.Size.Z / 2 + 0.95)) * CFrame.Angles(0, math.pi, 0) * rec.heldRot
	local w = Instance.new("Weld")
	w.Name = "BS_CaseWeld"
	w.Part0 = root
	w.Part1 = host
	w.C0 = root.CFrame:ToObjectSpace(host.CFrame)
	w.Parent = host
	-- the walk
	local mult = num(BR().WALK_MULT, 0.8)
	rec.speed = { name = plr.Name, hum = hum, was = hum.WalkSpeed, set = hum.WalkSpeed * mult }
	hum.WalkSpeed = rec.speed.set
	return true
end

function OfficeGames:_caseUnweld(rec: any)
	local host = rec.host
	if host and host.Parent then
		for _, w in ipairs(host:GetChildren()) do
			if w.Name == "BS_CaseWeld" then w:Destroy() end
		end
	end
	local s = rec.speed
	rec.speed = nil
	if s and s.hum and s.hum.Parent and math.abs(s.hum.WalkSpeed - s.set) < 1e-3 then
		s.hum.WalkSpeed = s.was
	end
end

-- PICK IT UP (off a desk or the floor)
function OfficeGames:casePick(plr: Player, opts: any?): boolean
	local o = opts or {}
	local rec = self.caseRec
	if not rec or not self:_caseAlive(rec) or rec.holder or rec.locked then return false end
	if not o.skipReach and not near(plr, rec.host.Position, 10) then return false end
	if not self:_canHold(plr.Name) then return false end
	if not self:_caseWeld(rec, plr) then return false end
	rec.holder = plr.Name
	rec.lastHolder = plr.Name
	local first = not rec.touched
	rec.touched = true
	self:_caseSync(rec)
	if first then
		rec.lastLine = os.clock()
		self:_say("CASE_PICK", "THE FLOOR", "THE BRIEFCASE", ("%s HAS PICKED UP THE BRIEFCASE"):format(upper(plr.Name)),
			"They are holding it like a sandwich.", nil, plr.Name)
	end
	return true
end

-- put down where they stand (also the automatic drop: `line` nil = silent)
function OfficeGames:_caseDrop(rec: any, line: boolean?)
	local name = rec.holder
	if not name then return end
	local plr = Players:FindFirstChild(name) :: Player?
	local r = rootOf(plr)
	local host = rec.host
	local at = if r then r.Position + r.CFrame.LookVector * 1.2 else host.Position
	self:_caseUnweld(rec)
	rec.holder = nil
	if host and host.Parent then
		host.Anchored = true
		host.AssemblyLinearVelocity = Vector3.zero
		-- the floor under it
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		local ex = { rec.model }
		for _, p in ipairs(Players:GetPlayers()) do
			if p.Character then table.insert(ex, p.Character) end
		end
		params.FilterDescendantsInstances = ex
		local hit = workspace:Raycast(at + Vector3.new(0, 3, 0), Vector3.new(0, -12, 0), params)
		local y = if hit then hit.Position.Y else at.Y - 2.8
		local look = if r then flat(r.CFrame.LookVector) else Vector3.zero
		local yaw = if look.Magnitude > 0.05 then CFrame.lookAt(Vector3.zero, look.Unit) else CFrame.identity
		local cf = CFrame.new(at.X, 0, at.Z) * yaw * rec.flatRot
		host.CFrame = cf
		-- bottom on the floor
		local _, size = rec.model:GetBoundingBox()
		host.CFrame = host.CFrame + Vector3.new(0, y + size.Y / 2 - host.Position.Y, 0)
	end
	self:_caseSync(rec)
	if line then
		self:_caseLine(rec, "CASE_PUT", ("%s HAS PUT THE BRIEFCASE DOWN"):format(upper(name)),
			"Very carefully. Nobody is looking at it.", name)
	end
end

function OfficeGames:casePut(plr: Player): boolean
	local rec = self.caseRec
	if not rec or not self:_caseAlive(rec) or rec.holder ~= plr.Name or rec.locked then return false end
	self:_caseDrop(rec, true)
	return true
end

-- TAKE IT off whoever has it
function OfficeGames:caseTake(plr: Player, opts: any?): boolean
	local o = opts or {}
	local rec = self.caseRec
	if not rec or not self:_caseAlive(rec) or rec.locked then return false end
	local from = rec.holder
	if not from or from == plr.Name then return false end
	local fromPlr = Players:FindFirstChild(from) :: Player?
	local fr = rootOf(fromPlr)
	if not o.skipReach and (not fr or not near(plr, fr.Position, num(BR().TAKE_RADIUS, 6) + 2)) then return false end
	if not self:_canHold(plr.Name) then return false end
	self:_caseUnweld(rec)
	rec.holder = nil
	if not self:_caseWeld(rec, plr) then
		self:_caseSync(rec)
		return false
	end
	rec.holder = plr.Name
	rec.lastHolder = plr.Name
	self:_caseSync(rec)
	self:_caseLine(rec, "CASE_TAKEN", ("%s HAS TAKEN THE BRIEFCASE FROM %s"):format(upper(plr.Name), upper(from)),
		("%s did not argue."):format(Names.forUser(from)), plr.Name)
	return true
end

-- a holder who left or respawned: the case drops where they were
function OfficeGames:_caseLost(name: string)
	local rec = self.caseRec
	if rec and not rec.over and rec.holder == name then
		self:_caseDrop(rec, nil)
	end
end

function OfficeGames:_liftPoint(): Vector3
	local sp = self.setPieces
	if sp and sp.liftOut then return sp.liftOut end
	return Vector3.new(0.69, 0, 45.27)
end

-- the doors open (silently: the ding means an arrest)
function OfficeGames:_caseLift(rec: any)
	if not self:_caseAlive(rec) then return end
	local B = BR()
	if self:_arresting() then
		self:_caseEnd(rec, "arrest")
		return
	end
	local holder = rec.holder
	local plr = holder and Players:FindFirstChild(holder) :: Player?
	local r = rootOf(plr)
	local lift = self:_liftPoint()
	local through = r ~= nil and flat(r.Position - lift).Magnitude <= num(B.LIFT_RADIUS, 12)
	rec.locked = true
	self:_caseSync(rec)
	if through and holder then
		rec.result = "through"
		local amt = math.floor(self:_quota() * num(B.PAY, 0.06) / 100) * 100
		if amt > 0 and rec.paid == 0 then
			self.bank:credit(amt, "office BRIEFCASE", holder)
			rec.paid = amt
			log(self.paid, { id = "BRIEFCASE", amount = amt, who = holder, at = os.clock() })
		end
		self:_say("CASE_THROUGH", "THE FIRM", "THE BRIEFCASE",
			("THE BRIEFCASE HAS GONE TO SWITZERLAND. +%s"):format(Format.money(amt)),
			("%s was holding it. The SEC has made a note."):format(Names.forUser(holder)), "up", holder)
		task.spawn(function() self:_caseCollect(rec, B.COURIER_RIG or "NPC_Courier") end)
	else
		rec.result = "found"
		if rec.holder then self:_caseDrop(rec, nil) end
		rec.locked = true
		self:_caseSync(rec)
		local last = rec.lastHolder
		if last then
			local amt = num(B.SEC_HEAT, 18)
			rec.charged = amt
			if self.heat and self.heat.accrue then self.heat:accrue(amt, "BRIEFCASE", last) end
			self:_say("CASE_FOUND", "THE FIRM", "THE BRIEFCASE", "THE SEC HAS FOUND A BRIEFCASE",
				("It has %s's fingerprints on it."):format(Names.forUser(last)), "down", last)
		else
			local amt = num(B.UNTOUCHED_HEAT, 10)
			rec.charged = amt
			if self.heat and self.heat.accrue then self.heat:accrue(amt, "BRIEFCASE", nil) end
			self:_say("CASE_FOUND_EMPTY", "THE FIRM", "THE BRIEFCASE", "THE SEC HAS FOUND A BRIEFCASE",
				"It has the firm's name on it.", "down")
		end
		task.spawn(function() self:_caseCollect(rec, B.SEC_RIG or "SEC_Agent") end)
	end
end

-- somebody out of the lift collects it and goes back down
function OfficeGames:_caseCollect(rec: any, rig: string)
	local sp = self.setPieces
	local ok, err = pcall(function()
		if not (sp and sp._visitor and sp._walkPath) then return end
		local token = sp.dressToken
		local alive = function() return sp.dressToken == token and not rec.over end
		local m = sp:_visitor(rig, alive, num(BR().WALK_SPEED, 11))
		if not m then return end
		rec.collector = m
		local aliveM = function() return alive() and m.Parent ~= nil end
		-- (2026-10-21): the case is CARRIED (rec.holder) or on the floor
		-- (rec.host). It was one path to where it was when he came out of the
		-- lift; a holder walking off left him at an empty spot. Chase follows
		-- the case's live position (the holder's body, else the case).
		local function caseAt(): Vector3?
			if rec.holder then
				local r = rootOf(Players:FindFirstChild(rec.holder) :: Player?)
				if r then return r.Position end
			end
			return if rec.host and rec.host.Parent then rec.host.Position else nil
		end
		rec.chase = {}
		local reached = Chase.run(sp, m, {
			target = caseAt,
			alive = aliveM,
			reach = 2.0,
			radii = { 1.4, 2.0, 2.8, 3.6 },
			move = function(path, legAlive) return sp:_walkPath(m, path, legAlive) end,
			deadline = 25,
			stats = rec.chase,
		})
		if not aliveM() then return end
		if not reached then
			-- could not get to it: he goes back down and the case stays where it is
			task.spawn(function() sp:_visitorLeave(m, aliveM) end)
			return
		end
		sp:_face(m, rec.host.Position, 0.3)
		if not aliveM() then return end
		-- into his hand
		-- OFFICE GAMES (2026-10-15): carried the way a holder carries it (see
		-- _caseWeld), off the rig's root
		local hand = m:FindFirstChild("HumanoidRootPart") :: BasePart?
		self:_caseUnweld(rec)
		rec.holder = nil
		local host = rec.host
		if hand and host and host.Parent then
			host.Anchored = false
			host.CFrame = hand.CFrame * CFrame.new(0, -0.55, -(host.Size.Z / 2 + 0.95)) * CFrame.Angles(0, math.pi, 0) * rec.heldRot
			local w = Instance.new("Weld")
			w.Name = "BS_CaseWeld"
			w.Part0, w.Part1 = hand, host
			w.C0 = hand.CFrame:ToObjectSpace(host.CFrame)
			w.Parent = host
		end
		rec.collected = true
		sp:_visitorLeave(m, aliveM)
	end)
	if not ok then warn("[OfficeGames] the briefcase collection: " .. tostring(err)) end
	-- cut short (the bell, a test): nobody is left standing on the floor
	local m = rec.collector
	if m and m.Parent and rec.over and sp and sp._despawn then pcall(function() sp:_despawn(m) end) end
	self:_caseEnd(rec, rec.result or "done")
end

-- gone: the case, the welds, the walk speed. An arrest or the bell pays
-- and charges nothing; Heat already accrued stays, as all Heat does.
function OfficeGames:_caseEnd(rec: any, why: string)
	if rec.over then return end
	rec.over = true
	rec.ended = why
	if why == "arrest" or why == "bell" then
		rec.result = rec.result or why
	end
	self:_caseUnweld(rec)
	rec.holder = nil
	if rec.model and rec.model.Parent then rec.model:Destroy() end
	if self.caseRec == rec then self.caseRec = nil end
end

-- ═════════════════════════════════════════════════════════════════════
-- the dev panel (Fortune's own rows already list THE CORNER, THE
-- BRIEFCASE and THE JELLY under EVENTS; these set the stage first)
-- ═════════════════════════════════════════════════════════════════════
function OfficeGames:registerDevActions(dp: any)
	if not dp or not dp._add then return end
	local function add(def)
		def.service = "officeGames"
		def.group = def.group or "EVENTS"
		def.mutates = true
		def.studioOnly = true
		dp:_add(def)
	end
	add({ id = "office.jellyMe", label = "GIVE ME A JELLY", sub = "a lime jelly in your hand (the daily limit ignored)",
		needsTrading = true,
		run = function(ctx, plr, _a)
			local ok, why = ctx.svc.officeGames:takeJelly(plr, { skipReach = true, force = true })
			return ok, if ok then "A jelly. Walk to a desk phone and hold F." else why
		end })
	add({ id = "office.jellyNearest", label = "JELLY THE NEAREST PHONE", sub = "the desk phone nearest you goes into jelly",
		needsTrading = true,
		run = function(ctx, plr, _a)
			local og = ctx.svc.officeGames
			local slot = og:_phoneFor(plr)
			if not slot then return false, "no desk phone" end
			local rec, why = og:setJelly(plr, slot, { force = true })
			return rec ~= nil, if rec then ("Desk %d is in jelly."):format(rec.desk) else why
		end })
	add({ id = "office.ringJelly", label = "RING A JELLIED PHONE", sub = "the phone in the jelly rings now (jellies yours first)",
		needsTrading = true,
		run = function(ctx, plr, _a)
			local og = ctx.svc.officeGames
			local slot = next(og.jellied)
			if not slot then
				slot = og:_phoneFor(plr)
				if not slot then return false, "no desk phone" end
				og:setJelly(plr, slot, { force = true })
			end
			local calls = ctx.svc.calls
			if calls.ringing then calls:_stopRinging() end
			local ok = calls:ringNow(slot)
			return ok, if ok then "Ringing. Hold E for 1.8 s to dig it out." else "it would not ring"
		end })
	add({ id = "office.stickNext", label = "MY NEXT VEND STICKS", sub = "the next free snack you take stays in the machine",
		run = function(ctx, plr, _a)
			ctx.svc.officeGames.stickNext[plr.Name] = true
			return true, "Your next free snack sticks. Then SHAKE IT (R)."
		end })
	add({ id = "office.tipNow", label = "TIP THE MACHINE ON ME", sub = "stands you in front of it and it falls",
		run = function(ctx, plr, _a)
			local og = ctx.svc.officeGames
			local st = og.vms[1]
			if not st then return false, "no vending machine" end
			if st.down then return false, "it is already down" end
			local r = rootOf(plr)
			if r then
				local at = st.edge + st.out * 2.5 + Vector3.new(0, 3, 0)
				r.CFrame = CFrame.lookAt(at, Vector3.new(st.edge.X, at.Y, st.edge.Z))
			end
			task.wait(0.2)
			og:tip(1, plr)
			return true, "Timber."
		end })
	add({ id = "office.standUp", label = "STAND THE MACHINE UP", sub = "lifts it back (solo)",
		run = function(ctx, plr, _a)
			local ok = ctx.svc.officeGames:liftBy({ plr.Name }, 1)
			return ok, if ok then "It is up." else "it was not down"
		end })
	add({ id = "office.cornerHit", label = "THE CORNER (HIT)", sub = "the screensaver, and it hits the corner",
		needsTrading = true,
		run = function(ctx, _plr, _a)
			ctx.svc.officeGames.cornerForce = true
			ctx.svc.fortune:trigger("THE_CORNER")
			return true, "THE CORNER telegraphed. It will hit. Look at the TV."
		end })
	add({ id = "office.cornerMiss", label = "THE CORNER (MISS)", sub = "the screensaver, and it misses by a hair, twice",
		needsTrading = true,
		run = function(ctx, _plr, _a)
			ctx.svc.officeGames.cornerForce = false
			ctx.svc.fortune:trigger("THE_CORNER")
			return true, "THE CORNER telegraphed. It will miss. Look at the TV."
		end })
	add({ id = "office.briefcaseFast", label = "THE BRIEFCASE (FAST LIFT)", sub = "the row, with the lift in 8 s",
		needsTrading = true,
		run = function(ctx, _plr, _a)
			local og = ctx.svc.officeGames
			og.caseFastNext = num(BR().FAST_LIFT, 8)
			ctx.svc.fortune:trigger("THE_BRIEFCASE")
			return true, "THE BRIEFCASE telegraphed. The lift comes 8 s after it lands."
		end })
	add({ id = "office.briefcaseToMe", label = "THE BRIEFCASE, IN MY HAND", sub = "a case on your desk, then in your hand",
		needsTrading = true,
		run = function(ctx, plr, _a)
			local og = ctx.svc.officeGames
			if not og.caseRec then
				local rec = og:briefcase(plr.Name)
				if not rec or rec.result == "no prop" then return false, "no briefcase prop in PropLibrary" end
			end
			local ok = og:casePick(plr, { skipReach = true })
			return ok, if ok then "It is yours. Walk it to the lift." else "could not pick it up"
		end })
end

return OfficeGames
