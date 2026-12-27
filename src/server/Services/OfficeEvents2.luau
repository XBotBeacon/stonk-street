--!nonstrict
--[[
	OfficeEvents2 (EVENTS R2, 2026-10-17). Three director-rolled events from
	docs/EVENTS_ROUND2_2026-10-17.md, built in the MemeTrades / OfficeGames
	mould: the Fortune rows are `quiet`, Fortune telegraphs them and rolls
	them through the EventDirector, and this service draws the named beats,
	because only it knows the numbers.

	  THE PRINTER GOES BRRR  (blessing, tier 0) The printer at the back
	                 prints money for SECONDS. GRAB IT (E) at the printer:
	                 each grab books GRAB of today's quota, up to MAX_TOTAL for
	                 the firm. When it stops: INFLATION. Every ticker goes up
	                 BASE + PER_GRAB per grab (capped at MAX; GOLD x GOLD_MULT),
	                 through the market's own shock. Longs like it. Shorts were
	                 warned. The money printer meme as a trade-off.
	  THE TRUST FALL (curse pool, tier 0: two-sided) HR's team building. One
	                 trader is stood still, turned round, and an X of tape goes
	                 on the floor behind them. COUNTDOWN s later they fall
	                 backwards. Anyone stood on the tape catches them: the firm
	                 gets LUCK s of the bull's luck. Nobody: a real ragdoll, and
	                 the firm pays FEE of the quota for a team-building weekend.
	                 Solo: an intern comes up in the lift to catch you. He
	                 catches at INTERN_CHANCE (+INTERN_LUCK while lucky), or
	                 steps aside to take a call.
	  THE MAIN CHARACTER (curse pool, tier 1: two-sided) The Wolf's
	                 fourth-wall narration. One trader gets a spotlight and a
	                 deadpan narrator in a bubble over their head for SECONDS.
	                 Every trade they close in the episode counts MULT times
	                 (the extra booked to the Bank, capped at CAP of quota each
	                 way). Liquidations do not count. While the firm is lucky,
	                 a loss has plot armour and counts once.

	Announcements: MarketEvent packets in Fortune's shape. Money and market
	beats are pushes (THE FIRM / THE MARKET, HudQueue's phone push); the jokes
	are THE FLOOR (MESSAGES with the badge); the actor's own line is a toast.
	No new remote, no new UI, no upload. The grab prompt uses OfficeGames'
	tag (BS_OfficePrompt, BSOn) so OfficeGames.client gates it like its own.

	── WIRED BY MAIN AS (one guarded pcall after OFFICE GAMES) ─────────
	    local oe = OfficeEvents2.new({ trade, bank, round, fortune, setPieces, bodies })
	    oe:setShockHandler(function(id, f) market:shock(id, f) end)
	    round:addPhaseListener(function(p, pl) oe:onPhase(p, pl) end)
	    fortune:onEvent(function(pl) oe:onFortune(pl) end)
	    trade:onClosed(function(c) oe:onTradeClosed(c) end)
	    oe:registerDevActions(devPanel); oe:start()

	Records the tests read: lastPrinter, lastFall, lastMain, sent, paid,
	shocks.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Names = require(Shared.Names)
local Remotes = require(Shared.Remotes)
local Format = require(Shared.Format)

local function optional(parent: Instance, name: string): any
	local ok, mod = pcall(function()
		return require(parent:WaitForChild(name, 5) :: ModuleScript)
	end)
	return if ok then mod else nil
end
local Textures: any = optional(Shared, "Textures")
local SpeechBubble: any = optional(Shared, "SpeechBubble")
local SeatSafe: any = optional(script.Parent, "SeatSafe")
local PoseTag: any = optional(Shared, "PoseTag")

local OfficeEvents2 = {}
OfficeEvents2.__index = OfficeEvents2

OfficeEvents2.PROMPT_TAG = "BS_OfficePrompt" -- OfficeGames.client's gate
local FOLDER = "BrokeStreet_OfficeEvents2"

local function OE(): any
	return (Config :: any).OFFICE_EVENTS_2 or {}
end
local function PR(): any return OE().PRINTER or {} end
local function TF(): any return OE().TRUST_FALL or {} end
local function MC(): any return OE().MAIN or {} end

local function num(v: any, d: number): number
	local n = tonumber(v)
	if n == nil then return d end
	return n
end
local function range(v: any, lo: number, hi: number): (number, number)
	if typeof(v) == "table" then return num(v[1], lo), num(v[2], hi) end
	return lo, hi
end
local function pct(f: number): string
	local p = math.abs(f) * 100
	if p < 9.95 and math.abs(p - math.floor(p + 0.5)) > 0.05 then return ("%.1f%%"):format(p) end
	return ("%d%%"):format(math.floor(p + 0.5))
end
local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end
local function upper(name: string): string
	return Names.upperForUser(name)
end
local function display(name: string): string
	return Names.forUser(name)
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

-- A move of exactly `move` on whichever ticker it is: Market:shock multiplies
-- by newsSensitivity, so it is divided back out (TEXT FROM A's W2 rule).
local function sensitivityOf(assetId: string): number
	for _, a in ipairs(Config.ASSETS) do
		if a.id == assetId then return math.max(tonumber((a :: any).newsSensitivity) or 1, 0.05) end
	end
	return 1
end

function OfficeEvents2.new(deps: any)
	local self = setmetatable({}, OfficeEvents2)
	self.trade = deps.trade
	self.bank = deps.bank
	self.round = deps.round
	self.fortune = deps.fortune
	self.setPieces = deps.setPieces
	self.bodies = deps.bodies
	self.rng = (function()
		local ok, r = pcall(function()
			return (require(script.Parent:FindFirstChild("EventDirector") :: any) :: any).seeded("OfficeEvents2")
		end)
		return if ok and r then r else Random.new()
	end)()
	self.market = Remotes.get("MarketEvent")
	self.trading = false
	self.dayToken = 0
	self.sent = {}     -- every packet (tests)
	self.paid = {}     -- every Bank credit / debit this service made (signed)
	self.shocks = {}   -- every market move this service asked for
	-- THE PRINTER GOES BRRR
	self.printerRec = nil
	self.lastPrinter = nil
	-- THE TRUST FALL
	self.fallRec = nil
	self.lastFall = nil
	self.fallForce = nil  -- dev / tests: { force = "catch" | "drop", noIntern, intern }
	-- THE MAIN CHARACTER
	self.mainRec = nil
	self.lastMain = nil
	self.mainSecondsNext = nil -- dev: a short episode
	return self
end

function OfficeEvents2:setShockHandler(fn: (string, number) -> ())
	self.shockHandler = fn
end

-- ═════════════════════════════════════════════════════════════════════
-- the wire
-- ═════════════════════════════════════════════════════════════════════
local function log(list: { any }, rec: any)
	table.insert(list, rec)
	if #list > 80 then table.remove(list, 1) end
end

-- One announcement, Fortune's shape. THE FLOOR shows only `text` in the
-- phone's MESSAGES, so its blurb is folded into the text (OfficeGames' rule).
function OfficeEvents2:_say(id: string, source: string, label: string, text: string, blurb: string?, tint: string?, who: string?, tier: number?)
	local shown = text
	if source == "THE FLOOR" and blurb and blurb ~= "" then shown = text .. ". " .. blurb end
	local payload = {
		phase = "land", id = "R2_" .. id, source = source, label = label,
		text = shown, blurb = blurb or "", tint = tint or "warn",
		tier = tier or 0, hold = 4.5, who = who,
	}
	log(self.sent, { at = os.clock(), id = payload.id, source = source, text = shown, blurb = payload.blurb })
	self.market:FireAllClients(payload)
end

function OfficeEvents2:_toast(plr: Player?, text: string)
	if not plr or not plr.Parent then return end
	log(self.sent, { at = os.clock(), id = "R2_TOAST", source = "toast", text = text, blurb = "", to = plr.Name })
	self.market:FireClient(plr, { phase = "toast", id = "R2_TOAST", text = text, hold = 3.6 })
end

-- A silent slot until she picks a clip (OFFICE_EVENTS_2.SOUNDS, id 0 = quiet).
function OfficeEvents2:_sound(key: string, at: Instance?)
	local s = (OE().SOUNDS or {})[key]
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

function OfficeEvents2:_shock(assetId: string, fraction: number, why: string)
	log(self.shocks, { asset = assetId, fraction = fraction, why = why, at = os.clock() })
	if self.shockHandler then
		local ok, err = pcall(self.shockHandler, assetId, fraction)
		if not ok then warn("[OfficeEvents2] shock: " .. tostring(err)) end
	end
end

function OfficeEvents2:_quota(): number
	return math.max(tonumber(self.round and self.round.quota) or 0, 20_000)
end

-- seconds left in today's trading day (huge on a test's frozen day)
function OfficeEvents2:_left(): number
	return num(self.round and self.round.timeLeft, math.huge)
end

function OfficeEvents2:_lucky(): boolean
	local f = self.fortune
	return f ~= nil and f.isLucky ~= nil and f:isLucky() == true
end

function OfficeEvents2:_folder(): Folder
	local f = workspace:FindFirstChild(FOLDER)
	if not f then
		f = Instance.new("Folder")
		f.Name = FOLDER
		f.Parent = workspace
	end
	return f :: Folder
end

-- the players on the floor with a live body
function OfficeEvents2:_traders(): { Player }
	local out = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if rootOf(p) then table.insert(out, p) end
	end
	return out
end

-- Money out that may take whatever is left (never overdraws).
function OfficeEvents2:_take(amount: number, reason: string, who: string?): number
	local take = math.min(math.floor(amount), math.floor(self.bank:balance()))
	if take <= 0 then return 0 end
	local ok = self.bank:debit(take, reason, who)
	return if ok then take else 0
end

local PAD_KEYS = {
	[Enum.KeyCode.F] = Enum.KeyCode.ButtonY,
	[Enum.KeyCode.R] = Enum.KeyCode.ButtonB,
}

function OfficeEvents2:_prompt(parent: Instance, name: string, action: string, object: string, hold: number,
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
	p:SetAttribute("BSOn", true)
	p.Enabled = true
	p.Parent = parent
	CollectionService:AddTag(p, OfficeEvents2.PROMPT_TAG)
	return p
end

-- ═════════════════════════════════════════════════════════════════════
-- the day
-- ═════════════════════════════════════════════════════════════════════
function OfficeEvents2:start()
	local f = self.fortune
	if f and f.setApplicable then
		f:setApplicable("MONEY_PRINTER", function() return self:printerApplicable() end)
		f:setApplicable("TRUST_FALL", function() return self:fallApplicable() end)
		f:setApplicable("MAIN_CHARACTER", function() return self:mainApplicable() end)
	end
	local function lost(name: string, why: string)
		local fr = self.fallRec
		if fr and not fr.over and fr.faller == name then self:_fallEnd(fr, why) end
		local mr = self.mainRec
		if mr and not mr.over and mr.who == name then self:_mainEnd(mr, why) end
	end
	Players.PlayerRemoving:Connect(function(plr) lost(plr.Name, "left") end)
	local function watch(plr: Player)
		plr.CharacterRemoving:Connect(function() lost(plr.Name, "respawned") end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, p in ipairs(Players:GetPlayers()) do watch(p) end
end

function OfficeEvents2:onPhase(phase: string, _payload: any)
	local trading = phase == Config.PHASE.TRADING
	if trading ~= self.trading then self.dayToken += 1 end
	if self.trading and not trading then
		self:_clearAll("bell")
	end
	self.trading = trading
end

function OfficeEvents2:onFortune(payload: any)
	if typeof(payload) ~= "table" or payload.phase ~= "land" then return end
	local id = payload.id
	if id == "FORTUNE_MONEY_PRINTER" then
		task.spawn(function() self:printer() end)
	elseif id == "FORTUNE_TRUST_FALL" then
		task.spawn(function() self:trustFall() end)
	elseif id == "FORTUNE_MAIN_CHARACTER" then
		task.spawn(function() self:mainCharacter() end)
	end
end

function OfficeEvents2:onTradeClosed(closed: any)
	if typeof(closed) ~= "table" or not closed.position then return end
	self:_mainClosed(closed)
end

-- The bell: the printer stops without inflation, the faller is let go
-- upright with no luck and no fee, the episode ends without a summary.
function OfficeEvents2:_clearAll(why: string)
	if self.printerRec and not self.printerRec.over then self:_printerStop(self.printerRec, why) end
	if self.fallRec and not self.fallRec.over then self:_fallEnd(self.fallRec, why) end
	if self.mainRec and not self.mainRec.over then self:_mainEnd(self.mainRec, why) end
end

-- ═════════════════════════════════════════════════════════════════════
-- THE PRINTER GOES BRRR
-- ═════════════════════════════════════════════════════════════════════
function OfficeEvents2:_printerModel(): Model?
	local map = workspace:FindFirstChild("BrokeStreet_Map")
	if not map then return nil end
	local name = tostring(PR().MODEL or "PRN_Printer")
	local furn = map:FindFirstChild("Furnishings")
	local p = (furn and furn:FindFirstChild(name, true)) or map:FindFirstChild(name, true)
	return if p and p:IsA("Model") then p else nil
end

function OfficeEvents2:printerApplicable(): boolean
	if self.printerRec and not self.printerRec.over then return false end
	return self:_printerModel() ~= nil and self:_left() >= num(PR().SECONDS, 12) + num(PR().MIN_LEFT, 8)
end

-- the move every ticker makes when the printer stops (pure; tests)
function OfficeEvents2.inflationFor(grabs: number, cfg: any?): number
	local I = (cfg or PR()).INFLATION or {}
	local m = num(I.BASE, 0.015) + num(I.PER_GRAB, 0.0015) * math.max(grabs, 0)
	return math.clamp(m, 0, num(I.MAX, 0.05))
end

function OfficeEvents2:grabAmount(): number
	return math.max(math.floor(self:_quota() * num(PR().GRAB, 0.004) / 100) * 100, 100)
end

function OfficeEvents2:printerCap(): number
	return math.floor(self:_quota() * num(PR().MAX_TOTAL, 0.08) / 100) * 100
end

local function noteEmitter(parent: Instance): ParticleEmitter
	local N = PR().NOTES or {}
	local e = Instance.new("ParticleEmitter")
	e.Name = "BS_PrinterNotes"
	e.Texture = (Textures and Textures.Note) or "rbxasset://textures/particles/sparkles_main.dds"
	e.EmissionDirection = Enum.NormalId.Top
	local s = num(N.SIZE, 0.7)
	e.Size = NumberSequence.new(s)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.85, 0), NumberSequenceKeypoint.new(1, 1) })
	e.LightInfluence = 1
	local l0, l1 = range(N.LIFETIME, 1.6, 2.4)
	e.Lifetime = NumberRange.new(l0, l1)
	local v0, v1 = range(N.SPEED, 7, 12)
	e.Speed = NumberRange.new(v0, v1)
	local sp = num(N.SPREAD, 35)
	e.SpreadAngle = Vector2.new(sp, sp)
	e.Acceleration = Vector3.new(0, -workspace.Gravity * num(N.FALL, 0.12), 0)
	e.Drag = num(N.DRAG, 1.2)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-180, 180)
	e.Rate = num(N.RATE, 26)
	e.Enabled = true
	e.Parent = parent
	return e
end

function OfficeEvents2:printer(): any?
	if not self.trading then return nil end
	if self.printerRec and not self.printerRec.over then return nil end
	local P = PR()
	local rec = {
		token = self.dayToken, at = os.clock(), seconds = num(P.SECONDS, 12),
		grabs = 0, byWho = {}, order = {}, last = {}, paid = 0, cap = self:printerCap(),
		over = false, stopped = false, result = nil, inflation = nil,
	}
	self.lastPrinter = rec
	local model = self:_printerModel()
	if not model then
		rec.over = true
		rec.result = "no printer"
		return rec
	end
	self.printerRec = rec
	rec.model = model
	local cf, size = model:GetBoundingBox()
	-- the rig: an invisible anchor at the printer's centre for the prompt
	-- and the notes (the map's printer itself is only jiggled, then put back)
	local host = Instance.new("Part")
	host.Name = "BS_PrinterGrab"
	host.Anchored = true
	host.CanCollide = false
	host.CanQuery = false
	host.CanTouch = false
	host.Transparency = 1
	host.Size = Vector3.new(1, 1, 1)
	host.CFrame = CFrame.new(cf.Position)
	host.Parent = self:_folder()
	rec.host = host
	local att = Instance.new("Attachment")
	att.Name = "BS_PrinterMouth"
	att.Position = Vector3.new(0, size.Y / 2 + 0.1, 0)
	att.Parent = host
	rec.emitter = noteEmitter(att)
	rec.prompt = self:_prompt(host, "BS_PrinterGrabPrompt", "GRAB IT", "THE PRINTER",
		num(P.GRAB_HOLD, 0.15), Enum.KeyCode.E, num(P.PROMPT_DIST, 8))
	rec.prompt.Triggered:Connect(function(plr)
		self:grab(plr)
	end)
	self:_sound("PRINTER", host)
	-- the printer shakes while it prints (a jiggle round its saved pivot)
	local jig = num(P.JIGGLE, 0.04)
	if jig > 0 then
		local pivot0 = model:GetPivot()
		rec.pivot0 = pivot0
		task.spawn(function()
			while not rec.stopped and model.Parent do
				local dx = (self.rng:NextNumber() * 2 - 1) * jig
				local dz = (self.rng:NextNumber() * 2 - 1) * jig
				pcall(function() model:PivotTo(pivot0 * CFrame.new(dx, 0, dz)) end)
				task.wait(0.06)
			end
			pcall(function() model:PivotTo(pivot0) end)
		end)
	end
	self:_say("PRINTER", "THE FIRM", "THE PRINTER",
		"THE PRINTER IS PRINTING MONEY",
		("Grab it at the printer, %s a grab. Every note is inflation. Shorts, take note."):format(Format.money(self:grabAmount())),
		"up")
	self:_say("PRINTER_IT", "THE FLOOR", "THE PRINTER",
		"IT HAS BEEN CALLED ABOUT THE PRINTER", "IT says it is working as intended")
	task.delay(rec.seconds, function()
		if self.printerRec == rec and not rec.over and rec.token == self.dayToken and self.trading then
			self:_printerStop(rec, "time")
		end
	end)
	return rec
end

-- One grab: GRAB of quota into the Bank, in the grabber's name, until the
-- firm-wide cap. `opts.skipReach` / `skipCooldown` for the dev panel and
-- the tests; `opts.name` grabs for a name with no Player (a bare harness).
function OfficeEvents2:grab(plr: Player?, opts: any?): number
	local rec = self.printerRec
	if not rec or rec.stopped or rec.over or not self.trading then return 0 end
	local name = (opts and typeof(opts.name) == "string" and opts.name)
		or (plr and typeof(plr) == "Instance" and plr.Name) or nil
	if not name then return 0 end
	local now = os.clock()
	if not (opts and opts.skipCooldown) and now - (rec.last[name] or -1e9) < num(PR().GRAB_COOLDOWN, 0.5) then return 0 end
	if not (opts and opts.skipReach) then
		local r = rootOf(plr)
		if not r or not rec.host or (r.Position - rec.host.Position).Magnitude > num(PR().PROMPT_DIST, 8) + 3 then return 0 end
	end
	local amount = math.min(self:grabAmount(), rec.cap - rec.paid)
	if amount <= 0 then
		self:_printerStop(rec, "empty")
		return 0
	end
	rec.last[name] = now
	self.bank:credit(amount, "events2 MONEY_PRINTER", name)
	rec.paid += amount
	rec.grabs += 1
	if not rec.byWho[name] then
		rec.byWho[name] = 0
		table.insert(rec.order, name)
		self:_toast(plr, ("+%s. It is still warm."):format(Format.money(amount)))
	end
	rec.byWho[name] += 1
	log(self.paid, { id = "MONEY_PRINTER", amount = amount, who = name, at = now })
	if rec.paid >= rec.cap then self:_printerStop(rec, "empty") end
	return amount
end

function OfficeEvents2:_printerStop(rec: any, why: string)
	if rec.stopped then return end
	rec.stopped = true
	if rec.emitter then rec.emitter.Enabled = false end
	if rec.prompt and rec.prompt.Parent then rec.prompt:Destroy() end
	if rec.model and rec.pivot0 then pcall(function() rec.model:PivotTo(rec.pivot0) end) end
	local host = rec.host
	if host then
		-- the notes already in the air fall out first
		task.delay(3, function() if host.Parent then host:Destroy() end end)
	end
	if self.printerRec == rec then self.printerRec = nil end
	rec.over = true
	rec.result = why
	if why ~= "time" and why ~= "empty" then return end -- the bell / a test: no inflation
	local move = OfficeEvents2.inflationFor(rec.grabs)
	rec.inflation = move
	local goldMult = num((PR().INFLATION or {}).GOLD_MULT, 2)
	for _, a in ipairs(Config.ASSETS) do
		local m = move * (if a.id == "GOLD" then goldMult else 1)
		self:_shock(a.id, m / sensitivityOf(a.id), "MONEY_PRINTER inflation")
	end
	self:_say("PRINTER_INFLATION", "THE MARKET", "INFLATION",
		("INFLATION. EVERYTHING IS UP %s"):format(pct(move)),
		if rec.grabs == 0 then "Nobody took any. It was printed anyway. Gold has noticed."
			else ("%d grabs, %s printed. Gold has noticed."):format(rec.grabs, Format.money(rec.paid)),
		"up", nil, 1)
	local first = if why == "empty" then "THE PRINTER HAS RUN OUT OF PAPER" else "THE PRINTER HAS STOPPED"
	if rec.grabs == 0 then
		self:_say("PRINTER_NOBODY", "THE FLOOR", "THE PRINTER", first, "Nobody took any. It has gone in the shredder")
	else
		local top, topN = nil, 0
		for _, n in ipairs(rec.order) do
			if rec.byWho[n] > topN then top, topN = n, rec.byWho[n] end
		end
		rec.top = top
		self:_say("PRINTER_TOP", "THE FLOOR", "THE PRINTER", first,
			("%s grabbed the most. They are calling it quantitative easing"):format(display(top)), nil, top)
	end
end

-- ═════════════════════════════════════════════════════════════════════
-- THE TRUST FALL
-- ═════════════════════════════════════════════════════════════════════
local function canFall(plr: Player, bodies: any): boolean
	local r = rootOf(plr)
	if not r or r.Anchored then return false end
	local char = plr.Character :: Model
	if char:GetAttribute("BSRagdoll") or char:GetAttribute("BSDrillHeld") or char:GetAttribute("BSTrustFall") then return false end
	if bodies then
		local ok, busy = pcall(function()
			return bodies:isRagdolled(plr) or (bodies.isCrawling and bodies:isCrawling(plr))
		end)
		if ok and busy then return false end
	end
	return true
end

function OfficeEvents2:_fallCandidates(): { Player }
	local out = {}
	for _, p in ipairs(self:_traders()) do
		if canFall(p, self.bodies) then table.insert(out, p) end
	end
	return out
end

function OfficeEvents2:fallApplicable(): boolean
	if self.fallRec and not self.fallRec.over then return false end
	return #self:_fallCandidates() > 0 and self:_left() >= num(TF().COUNTDOWN, 10) + num(TF().MIN_LEFT, 20)
end

local function castParams(ignore: { Instance }): RaycastParams
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = ignore
	rp.IgnoreWater = true
	return rp
end

function OfficeEvents2:_bodiesAndOurs(): { Instance }
	local list: { Instance } = { self:_folder() }
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then table.insert(list, p.Character) end
	end
	return list
end

function OfficeEvents2:_floorY(at: Vector3): number
	local hit = workspace:Raycast(at + Vector3.new(0, 1, 0), Vector3.new(0, -30, 0), castParams(self:_bodiesAndOurs()))
	return if hit then hit.Position.Y else at.Y - 3
end

-- solid things standing where the catcher has to be (and on the way there)
function OfficeEvents2:_blockedAt(from: Vector3, spot: Vector3, floorY: number): number
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	op.FilterDescendantsInstances = self:_bodiesAndOurs()
	local n = 0
	local boxes = {
		{ at = Vector3.new(spot.X, floorY + 2.6, spot.Z), size = Vector3.new(1.6, 4.2, 1.6) },
		{ at = (Vector3.new(from.X, floorY + 2.6, from.Z) + Vector3.new(spot.X, floorY + 2.6, spot.Z)) / 2, size = Vector3.new(1.2, 3.6, 1.2) },
	}
	for _, b in ipairs(boxes) do
		for _, p in ipairs(workspace:GetPartBoundsInBox(CFrame.new(b.at), b.size, op)) do
			if p.CanCollide and p.Transparency < 0.95 then n += 1 end
		end
	end
	-- the floor under the spot must be about the faller's floor
	local fy = self:_floorY(Vector3.new(spot.X, floorY + 3, spot.Z))
	if math.abs(fy - floorY) > 0.6 then n += 10 end
	return n
end

local function tapeStrip(name: string, cf: CFrame, size: Vector3, colour: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.Color = colour
	p.Size = size
	p.CFrame = cf
	return p
end

function OfficeEvents2:trustFall(target: string?, opts: any?): any?
	if not self.trading then return nil end
	if self.fallRec and not self.fallRec.over then return nil end
	local T = TF()
	local force = opts or self.fallForce or {}
	self.fallForce = nil
	-- who falls
	local plr: Player? = nil
	if target then
		local p = Players:FindFirstChild(target)
		if p and p:IsA("Player") and canFall(p, self.bodies) then plr = p end
	else
		local list = self:_fallCandidates()
		if #list > 0 then plr = list[self.rng:NextInteger(1, #list)] end
	end
	local rec = {
		token = self.dayToken, at = os.clock(), faller = plr and plr.Name or nil,
		countdown = num(force.countdown or T.COUNTDOWN, 10), catchers = {}, over = false, result = nil,
		fee = 0, luck = 0, force = force.force, intern = nil, internCatches = nil,
	}
	self.lastFall = rec
	if not plr then
		rec.over = true
		rec.result = "nobody"
		return rec
	end
	local char = plr.Character :: Model
	local hum = humOf(plr) :: Humanoid
	-- out of the chair the safe way first (it yields a frame)
	if hum and hum.SeatPart and SeatSafe then pcall(function() SeatSafe.standUp(hum) end) end
	local root = rootOf(plr)
	if not root or not hum or not char then
		rec.over = true
		rec.result = "nobody"
		return rec
	end
	self.fallRec = rec
	-- face the way with the clearest patch of floor behind
	local pos = root.Position
	local floorY = self:_floorY(pos)
	local look0 = flat(root.CFrame.LookVector)
	if look0.Magnitude < 0.1 then look0 = Vector3.new(0, 0, -1) end
	look0 = look0.Unit
	local back = num(T.SPOT_BACK, 3)
	local bestLook, bestN = look0, math.huge
	for i = 0, 7 do
		local look = CFrame.fromAxisAngle(Vector3.yAxis, math.rad(45 * i)):VectorToWorldSpace(look0)
		local spot = flat(pos) - look * back
		local n = self:_blockedAt(pos, spot, floorY)
		if n < bestN then bestLook, bestN = look, n end
		if n == 0 then break end
	end
	rec.look = bestLook
	rec.blocked = bestN
	local spotXZ = flat(pos) - bestLook * back
	rec.spot = Vector3.new(spotXZ.X, floorY, spotXZ.Z)
	-- held: still, facing away from the tape
	rec.hold = {
		root = root, hum = hum, char = char,
		anchored = root.Anchored, walk = hum.WalkSpeed, auto = hum.AutoRotate,
	}
	hum.WalkSpeed = 0
	hum.AutoRotate = false
	root.Anchored = true
	root.CFrame = CFrame.lookAt(pos, pos + bestLook)
	rec.standCF = root.CFrame
	char:SetAttribute("BSTrustFall", true)
	-- the tape: an X on the floor (tape is flat, so Parts are honest here)
	local colour = T.TAPE_COLOUR or Color3.fromRGB(240, 238, 230)
	local tsize = T.TAPE_SIZE or Vector3.new(0.22, 0.02, 1.7)
	local base = CFrame.new(rec.spot + Vector3.new(0, tsize.Y / 2 + 0.01, 0)) * CFrame.fromAxisAngle(Vector3.yAxis, math.atan2(bestLook.X, bestLook.Z))
	local tape = Instance.new("Model")
	tape.Name = "BS_TrustFallTape"
	tapeStrip("A", base * CFrame.Angles(0, math.rad(45), 0), tsize, colour).Parent = tape
	tapeStrip("B", base * CFrame.Angles(0, math.rad(-45), 0), tsize, colour).Parent = tape
	tape.Parent = self:_folder()
	rec.tape = tape
	-- the beats
	local secs = math.floor(rec.countdown + 0.5)
	local fee = math.floor(self:_quota() * num(T.FEE, 0.03) / 100) * 100
	rec.feeQuoted = fee
	self:_say("TRUST_FALL", "THE FIRM", "THE TRUST FALL",
		("%s IS GOING TO FALL BACKWARDS IN %d SECONDS"):format(upper(plr.Name), secs),
		("Stand on the tape behind them. Caught: the firm is lucky for %d s. Dropped: a team-building weekend, %s.")
			:format(math.floor(num(T.LUCK, 40) + 0.5), Format.money(fee)),
		"warn", plr.Name)
	self:_say("TRUST_FALL_ARMS", "THE FLOOR", "THE TRUST FALL",
		("%s HAS CROSSED THEIR ARMS AND CLOSED THEIR EYES"):format(upper(plr.Name)), "HR is filming it", nil, plr.Name)
	self:_toast(plr, "YOU ARE GOING TO FALL BACKWARDS. TRUST THEM.")
	-- solo: the intern comes up to catch (or the dev panel asks for him)
	local others = 0
	for _, p in ipairs(self:_traders()) do
		if p ~= plr then others += 1 end
	end
	rec.others = others
	if (others == 0 and not force.noIntern) or force.intern then
		local chance = num(T.INTERN_CHANCE, 0.5) + (if self:_lucky() then num(T.INTERN_LUCK, 0.3) else 0)
		rec.internChance = math.clamp(chance, 0, 1)
		if force.force == "catch" then rec.internCatches = true
		elseif force.force == "drop" then rec.internCatches = false
		else rec.internCatches = self.rng:NextNumber() < rec.internChance end
		task.spawn(function() self:_fallIntern(rec) end)
	end
	task.delay(rec.countdown, function()
		if self.fallRec == rec and not rec.over and rec.token == self.dayToken and self.trading then
			self:_fallResolve(rec)
		end
	end)
	-- the watchdog: nobody is held longer than this
	task.delay(num(T.MAX_HOLD, 25), function()
		if not rec.over then self:_fallEnd(rec, "watchdog") end
	end)
	return rec
end

function OfficeEvents2:_fallIntern(rec: any)
	local sp = self.setPieces
	if not sp or not sp._visitor then return end
	local T = TF()
	local ok, err = pcall(function()
		local token = sp.dressToken
		local alive = function() return sp.dressToken == token and self.trading and not rec.over end
		local m = sp:_visitor(tostring(T.INTERN_RIG or "INT_Intern"), alive, num(T.INTERN_SPEED, 18))
		if not m then return end
		rec.intern = m
		local aliveM = function() return alive() and m.Parent ~= nil end
		local path = nil
		if sp._nav and sp._standOff then
			local nav = sp:_nav(1.6)
			path = sp:_standOff(nav, sp.liftOut, rec.spot, { 0.2, 0.6, 1.0, 1.5, 2.0 }, 8)
		end
		if not path then path = { sp.liftOut, rec.spot } end
		if not sp:_walkPath(m, path, aliveM) then return end
		local faller = rec.hold and rec.hold.root
		if faller and faller.Parent then sp:_face(m, faller.Position, 0.3) end
		rec.internArrived = os.clock()
	end)
	if not ok then warn("[OfficeEvents2] the intern: " .. tostring(err)) end
end

function OfficeEvents2:catchersFor(rec: any): { string }
	local out = {}
	if not rec.spot then return out end
	local radius = num(TF().CATCH_RADIUS, 2.6)
	for _, p in ipairs(self:_traders()) do
		if p.Name ~= rec.faller then
			local r = rootOf(p)
			if r and (flat(r.Position) - flat(rec.spot)).Magnitude <= radius and math.abs(r.Position.Y - rec.spot.Y) < 6 then
				local ragdolled = false
				if self.bodies then
					pcall(function() ragdolled = self.bodies:isRagdolled(p) end)
				end
				if not ragdolled then table.insert(out, p.Name) end
			end
		end
	end
	return out
end

-- usernames to their upper-case display names; `label` when there are none
local function joinNames(list: { string }, label: string?): string
	local up = {}
	for _, n in ipairs(list) do table.insert(up, upper(n)) end
	if #up == 0 then return label or "SOMEBODY" end
	if #up == 1 then return up[1] end
	return table.concat(up, ", ", 1, #up - 1) .. " AND " .. up[#up]
end

function OfficeEvents2:_fallResolve(rec: any)
	if rec.over or rec.resolved then return end
	rec.resolved = true
	local plr = Players:FindFirstChild(rec.faller or "")
	local root = rec.hold and rec.hold.root
	if not plr or not root or not root.Parent then
		self:_fallEnd(rec, "gone")
		return
	end
	local ragdolled = false
	if self.bodies then pcall(function() ragdolled = self.bodies:isRagdolled(plr) end) end
	if ragdolled then
		self:_fallEnd(rec, "market")
		self:_say("TRUST_FALL_MARKET", "THE FLOOR", "THE TRUST FALL",
			("%s FELL OVER BEFORE THE TRUST FALL"):format(upper(rec.faller)), "The market got there first", nil, rec.faller)
		return
	end
	local catchers = if rec.force == "drop" then {} else self:catchersFor(rec)
	local label = nil -- a catcher that is not a player
	local internNote = nil
	if #catchers == 0 and rec.force ~= "drop" then
		local m = rec.intern
		local there = m and m.Parent and rec.internArrived
			and (flat(m:GetPivot().Position) - flat(rec.spot)).Magnitude <= num(TF().CATCH_RADIUS, 2.6) + 1.2
		if rec.internCatches == true and there then
			label = "THE INTERN"
		elseif rec.internCatches ~= nil then
			internNote = if not m then "nointern" elseif not there then "late" else "aside"
			if internNote == "aside" and m and m.Parent then
				-- he steps aside, phone to his ear
				local right = rec.hold.root.CFrame.RightVector
				pcall(function() m:PivotTo(m:GetPivot() + flat(right).Unit * 2.4) end)
			end
		elseif rec.force == "catch" then
			label = "HR" -- a test / dev catch with nobody there
		end
	end
	rec.catchers = catchers
	rec.catchLabel = label
	rec.internNote = internNote
	if #catchers > 0 or label then
		self:_fallCaught(rec, plr :: Player)
	else
		self:_fallDropped(rec, plr :: Player)
	end
end

-- the held root leans back about the heels (a CFrame tween on the server,
-- the way the drills stage a body; the root is anchored)
function OfficeEvents2:_lean(rec: any, fromDeg: number, toDeg: number, secs: number)
	local h = rec.hold
	if not h or not h.root.Parent then return end
	local stand = rec.standCF :: CFrame
	local hip = num(h.hum.HipHeight, 2) + h.root.Size.Y / 2
	local heel = stand.Position - Vector3.new(0, hip, 0) + flat(-stand.LookVector) * 0.3
	-- (2026-10-17, measured): her soles reach further back than 0.3, so a deep lean put
	-- the backs of her feet 0.32 into the floor. Pivot on the real back edge of the soles,
	-- read once from the feet as they stand.
	if not rec.heel then
		local back = flat(-stand.LookVector).Unit
		local far, low = nil, nil
		for _, n in ipairs({ "LeftFoot", "RightFoot", "Left Leg", "Right Leg" }) do
			local f = h.char:FindFirstChild(n)
			if f and f:IsA("BasePart") then
				local cf, s = f.CFrame, f.Size / 2
				for _, sx in ipairs({ -1, 1 }) do
					for _, sy in ipairs({ -1, 1 }) do
						for _, sz in ipairs({ -1, 1 }) do
							local p = cf * Vector3.new(sx * s.X, sy * s.Y, sz * s.Z)
							local d = (p - stand.Position):Dot(back)
							if not far or d > far then far = d end
							if not low or p.Y < low then low = p.Y end
						end
					end
				end
			end
		end
		rec.heel = if far and low then Vector3.new(stand.Position.X, low, stand.Position.Z) + back * far else heel
	end
	heel = rec.heel
	local axis = stand.RightVector
	local steps = math.max(math.floor(secs / 0.03), 1)
	for i = 1, steps do
		if rec.over or not h.root.Parent then return end
		local a = i / steps
		local e = a * a * (3 - 2 * a)
		local deg = fromDeg + (toDeg - fromDeg) * e
		local rot = CFrame.new(heel) * CFrame.fromAxisAngle(axis, math.rad(deg)) * CFrame.new(-heel)
		h.root.CFrame = rot * stand
		task.wait(0.03)
	end
end

-- Both arms straight up (R6 / R15 Motor6Ds, and the catalog rigs'
-- AnimationConstraints), as SetPieces' armsUp does for GERALD's bowl.
local function armsUp(m: Model)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("Motor6D") then
			if d.Name == "Right Shoulder" or d.Name == "Left Shoulder" then
				d.C0 = d.C0 * CFrame.Angles(0, 0, math.pi)
			elseif d.Name == "RightShoulder" or d.Name == "LeftShoulder" then
				d.C0 = d.C0 * CFrame.Angles(math.pi, 0, 0)
			end
		elseif d:IsA("AnimationConstraint") and (d.Name == "RightShoulder" or d.Name == "LeftShoulder") and d.Attachment0 then
			if PoseTag and PoseTag.mark then pcall(PoseTag.mark, d.Attachment0) end
			d.Attachment0.CFrame = d.Attachment0.CFrame * CFrame.Angles(math.pi, 0, 0)
		end
	end
end

function OfficeEvents2:_fallCaught(rec: any, plr: Player)
	local T = TF()
	self:_sound("CATCH", rec.hold.root)
	local tilt = num(T.TILT_DEG, 32)
	-- (2026-10-17, measured): the intern is knee-high (INTERN_HEIGHT 2.35), so at 32 deg the
	-- faller hung a stud over his head and it never read as a catch. He puts his arms up and
	-- she leans back onto his hands (INTERN_TILT_DEG).
	if rec.catchLabel == "THE INTERN" and rec.intern and rec.intern.Parent then
		pcall(armsUp, rec.intern)
		tilt = num(T.INTERN_TILT_DEG, tilt)
	end
	self:_lean(rec, 0, tilt, num(T.TILT_TIME, 0.35))
	if rec.over then return end -- the bell (or a leave) came during the lean
	rec.result = "caught"
	local luck = num(T.LUCK, 40)
	if self.fortune and self.fortune.addLuck and self.trading and rec.token == self.dayToken then
		self.fortune:addLuck(luck)
		rec.luck = luck
	end
	self:_say("TRUST_FALL_CAUGHT", "THE FIRM", "THE TRUST FALL",
		("%s CAUGHT %s"):format(joinNames(rec.catchers, rec.catchLabel), upper(plr.Name)),
		("The team has been built. Everybody is lucky for %d seconds."):format(math.floor(luck + 0.5)),
		"up", plr.Name)
	task.wait(num(T.CAUGHT_HOLD, 1.2))
	self:_lean(rec, tilt, 0, 0.4)
	-- (2026-10-17) arms down again (a second half-turn) before he walks back to the lift
	if rec.catchLabel == "THE INTERN" and rec.intern and rec.intern.Parent then pcall(armsUp, rec.intern) end
	self:_fallEnd(rec, "caught")
end

function OfficeEvents2:_fallDropped(rec: any, plr: Player)
	local T = TF()
	rec.result = "dropped"
	local back = -(rec.look :: Vector3)
	local root = rec.hold.root
	self:_fallLetGo(rec, "dropped") -- let go first: the ragdoll needs a free body
	local ragged = false
	if self.bodies then
		local ok, res = pcall(function()
			return self.bodies:ragdoll(plr, num(T.RAGDOLL_SECONDS, 3), { push = back * num(T.PUSH, 7) + Vector3.new(0, -1, 0) })
		end)
		ragged = ok and res == true
	end
	if not ragged and root.Parent then
		-- no Bodies: at least the push
		root.AssemblyLinearVelocity = back * num(T.PUSH, 7)
	end
	rec.ragdolled = ragged
	self:_sound("THUD", root)
	if self.trading and rec.token == self.dayToken then
		rec.fee = self:_take(num(rec.feeQuoted, 0), "events2 TRUST_FALL", plr.Name)
		if rec.fee > 0 then log(self.paid, { id = "TRUST_FALL", amount = -rec.fee, who = plr.Name, at = os.clock() }) end
	end
	self:_say("TRUST_FALL_DROPPED", "THE FIRM", "THE TRUST FALL",
		("NOBODY CAUGHT %s"):format(upper(plr.Name)),
		("HR has booked a team-building weekend. -%s"):format(Format.money(rec.fee)),
		"down", plr.Name)
	local floor
	if rec.internNote == "aside" then
		floor = "THE INTERN STEPPED ASIDE TO TAKE A CALL"
	elseif rec.internNote == "late" then
		floor = "THE INTERN WAS STILL WALKING OVER"
	elseif rec.others and rec.others > 0 then
		floor = ("%d %s WATCHED. NOBODY MOVED"):format(rec.others, if rec.others == 1 then "PERSON" else "PEOPLE")
	else
		floor = "THE FLOOR WAS EMPTY. THEY KNEW THAT"
	end
	self:_say("TRUST_FALL_FLOOR", "THE FLOOR", "THE TRUST FALL", floor, "HR would like a word", nil, plr.Name)
	self:_fallEnd(rec, "dropped")
end

-- The end: let go (if not yet), then over. The bell, a leave, the watchdog.
function OfficeEvents2:_fallEnd(rec: any, why: string)
	self:_fallLetGo(rec, why)
	if rec.result == nil then rec.result = why end
	rec.over = true
	if self.fallRec == rec then self.fallRec = nil end
end

-- Let go (upright where they stood, unless dropped), the tape up, the
-- intern back down. Before the ragdoll: Bodies saves AutoRotate / the walk
-- as it finds them, so they must be the player's own again first.
function OfficeEvents2:_fallLetGo(rec: any, why: string)
	if rec.released then return end
	rec.released = true
	local h = rec.hold
	if h then
		if h.root.Parent and rec.standCF and why ~= "dropped" then
			pcall(function() h.root.CFrame = rec.standCF end)
		end
		if h.root.Parent then h.root.Anchored = h.anchored end
		if h.hum.Parent then
			h.hum.WalkSpeed = h.walk
			h.hum.AutoRotate = h.auto
		end
		if h.char.Parent then h.char:SetAttribute("BSTrustFall", nil) end
	end
	if rec.tape and rec.tape.Parent then
		local tape = rec.tape
		if why == "caught" or why == "dropped" then
			task.delay(2, function() if tape.Parent then tape:Destroy() end end)
		else
			tape:Destroy()
		end
	end
	local m = rec.intern
	local sp = self.setPieces
	if m and m.Parent and sp and sp._visitorLeave then
		local token = sp.dressToken
		task.spawn(function()
			task.wait(if why == "caught" or why == "dropped" then 1.5 else 0)
			pcall(function()
				sp:_visitorLeave(m, function() return sp.dressToken == token and m.Parent ~= nil end)
			end)
		end)
	end
end

-- ═════════════════════════════════════════════════════════════════════
-- THE MAIN CHARACTER
-- ═════════════════════════════════════════════════════════════════════
function OfficeEvents2:mainApplicable(): boolean
	if self.mainRec and not self.mainRec.over then return false end
	return #self:_traders() > 0 and self:_left() >= num(MC().MIN_SECONDS, 10) + num(MC().MIN_LEFT, 8)
end

function OfficeEvents2:mainCap(): number
	return math.floor(self:_quota() * num(MC().CAP, 0.08) / 100) * 100
end

local function fill(line: string, vars: { [string]: string }): string
	return (line:gsub("{(%u)}", function(k) return vars[k] or k end))
end

-- (2026-10-17) `avoid`: the line this key said last time. Measured: an idle
-- episode said the same FILLER twice in a row; the next one along instead.
function OfficeEvents2:_line(key: string, vars: { [string]: string }, avoid: string?): (string?, string?)
	local list = (MC().LINES or {})[key]
	if typeof(list) ~= "table" or #list == 0 then return nil end
	local i = self.rng:NextInteger(1, #list)
	if avoid and #list > 1 and list[i] == avoid then i = i % #list + 1 end
	return fill(list[i], vars), list[i]
end

function OfficeEvents2:_narrate(rec: any, key: string, vars: { [string]: string }?, priority: boolean?): boolean
	if rec.over then return false end
	local now = os.clock()
	local gap = if priority then num(MC().TRADE_GAP, 1.0) else num(MC().LINE_GAP, 3.0)
	if rec.lastLine and now - rec.lastLine < gap then return false end
	local v = vars or {}
	v.N = v.N or display(rec.who)
	rec.lastRaw = rec.lastRaw or {}
	local text, raw = self:_line(key, v, rec.lastRaw[key])
	if not text then return false end
	rec.lastRaw[key] = raw
	rec.lastLine = now
	table.insert(rec.lines, { key = key, text = text, at = now })
	if #rec.lines > 40 then table.remove(rec.lines, 1) end
	if rec.bubble and SpeechBubble then
		pcall(function() SpeechBubble.say(rec.bubble, text) end)
	end
	return true
end

function OfficeEvents2:_mainLight(rec: any, plr: Player)
	local char = plr.Character
	local head = char and char:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then return end
	local L = MC().LIGHT or {}
	local p = Instance.new("Part")
	p.Name = "BS_MainCharacterLight"
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.Transparency = 1
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.CFrame = head.CFrame * CFrame.new(0, num(L.UP, 6), 0)
	local s = Instance.new("SpotLight")
	s.Face = Enum.NormalId.Bottom
	s.Brightness = num(L.BRIGHTNESS, 6)
	s.Range = num(L.RANGE, 16)
	s.Angle = num(L.ANGLE, 45)
	s.Color = L.COLOUR or Color3.fromRGB(255, 244, 222)
	s.Shadows = L.SHADOWS ~= false
	s.Parent = p
	local w = Instance.new("Weld")
	w.Part0 = head
	w.Part1 = p
	w.C0 = CFrame.new(0, num(L.UP, 6), 0)
	w.Parent = p
	p.Parent = char
	rec.light = p
	if SpeechBubble then
		local ok, b = pcall(function()
			return SpeechBubble.build(head, nil, { above = num(MC().BUBBLE_ABOVE, 2.4), name = "BS_Narration", maxDistance = 60 })
		end)
		if ok then rec.bubble = b end
	end
end

-- Who gets the episode: a trader with a body; holding a position weighs more
function OfficeEvents2:_pickMain(): Player?
	local list = self:_traders()
	if #list == 0 then return nil end
	local holders = {}
	for _, p in pairs(self.trade and self.trade.open or {}) do holders[p.openedBy] = true end
	local w = num(MC().HOLDER_WEIGHT, 2)
	local total = 0
	for _, p in ipairs(list) do total += if holders[p.Name] then w else 1 end
	local x = self.rng:NextNumber() * total
	for _, p in ipairs(list) do
		x -= if holders[p.Name] then w else 1
		if x <= 0 then return p end
	end
	return list[#list]
end

function OfficeEvents2:mainCharacter(target: string?, opts: any?): any?
	if not self.trading then return nil end
	if self.mainRec and not self.mainRec.over then return nil end
	local M = MC()
	local o = opts or {}
	local who: string? = nil
	local plr: Player? = nil
	if target then
		local p = Players:FindFirstChild(target)
		if p and p:IsA("Player") then plr = p end
		if plr or o.allowNoBody then who = target end
	else
		plr = self:_pickMain()
		who = plr and plr.Name or nil
	end
	local secs = num(o.seconds or self.mainSecondsNext or M.SECONDS, 25)
	self.mainSecondsNext = nil
	secs = math.min(secs, self:_left() - num(M.MIN_LEFT, 8))
	local rec = {
		token = self.dayToken, at = os.clock(), who = who, seconds = secs, untilAt = os.clock() + secs,
		closes = 0, won = 0, lost = 0, extra = 0, liquidations = 0, armour = 0,
		lines = {}, seenOpen = {}, saidNear = {}, over = false, result = nil, cap = self:mainCap(),
	}
	self.lastMain = rec
	if not who then
		rec.over = true
		rec.result = "nobody"
		return rec
	end
	if secs < num(o.minSeconds or M.MIN_SECONDS, 10) then
		rec.over = true
		rec.result = "too late in the day"
		return rec
	end
	self.mainRec = rec
	-- positions already open are not part of the plot's openings
	for id, p in pairs(self.trade and self.trade.open or {}) do
		if p.openedBy == who then rec.seenOpen[id] = true end
	end
	if plr then self:_mainLight(rec, plr) end
	local s = math.floor(secs + 0.5)
	local mult = num(M.MULT, 2)
	self:_say("MAIN", "THE FIRM", "THE MAIN CHARACTER",
		("%s IS THE MAIN CHARACTER"):format(upper(who)),
		("For %d s every trade %s closes counts %s. Win or lose."):format(s, display(who),
			if mult == 2 then "twice" else ("x%s"):format(tostring(mult))),
		"warn", who)
	self:_say("MAIN_NARRATOR", "THE FLOOR", "THE MAIN CHARACTER",
		("A NARRATOR HAS BEEN ASSIGNED TO %s"):format(upper(who)), "Nobody else got one", nil, who)
	self:_narrate(rec, "INTRO", nil, true)
	task.spawn(function()
		while not rec.over and rec.token == self.dayToken and os.clock() < rec.untilAt do
			pcall(function() self:_mainTick(rec) end)
			task.wait(0.4)
		end
		if not rec.over and rec.token == self.dayToken and self.trading then
			self:_mainEnd(rec, "time")
		end
	end)
	return rec
end

function OfficeEvents2:_mainTick(rec: any)
	local M = MC()
	local now = os.clock()
	-- openings (priority lines)
	for id, p in pairs(self.trade and self.trade.open or {}) do
		if p.openedBy == rec.who and not rec.seenOpen[id] then
			rec.seenOpen[id] = true
			local lev = tonumber(p.leverage) or 1
			self:_narrate(rec, if lev >= num(M.BIG_LEVERAGE, 25) then "OPEN_BIG" else "OPEN",
				{ A = tostring(p.assetId), L = tostring(lev) }, true)
		end
	end
	local plr = Players:FindFirstChild(rec.who)
	local root = rootOf(plr :: Player?)
	if not root then return end
	local hum = humOf(plr :: Player?) :: Humanoid
	-- fell over (a liquidation's ragdoll, the vending machine)
	local down = false
	if self.bodies then pcall(function() down = self.bodies:isRagdolled(plr) end) end
	if down and not rec.saidDown then
		rec.saidDown = true
		self:_narrate(rec, "FELL", nil, true)
		return
	elseif not down then
		rec.saidDown = false
	end
	-- sat / stood
	local seated = hum.SeatPart ~= nil
	if rec.seated ~= nil and seated ~= rec.seated then
		rec.seated = seated
		if self:_narrate(rec, if seated then "SIT" else "STAND") then return end
	end
	rec.seated = seated
	-- walking / standing still
	local speed = flat(root.AssemblyLinearVelocity).Magnitude
	if speed > 3 then
		rec.stillSince = nil
		if not rec.moving then
			rec.moving = true
			rec.saidIdle = false
			if self:_narrate(rec, "WALK") then return end
		end
	else
		rec.moving = false
		rec.stillSince = rec.stillSince or now
		if not rec.saidIdle and now - rec.stillSince >= num(M.IDLE_AFTER, 4) then
			if self:_narrate(rec, "IDLE") then
				rec.saidIdle = true
				return
			end
		end
	end
	-- next to somebody
	local nearR = num(M.NEAR, 6)
	for _, p in ipairs(self:_traders()) do
		if p.Name ~= rec.who and not rec.saidNear[p.Name] then
			local r = rootOf(p)
			if r and (r.Position - root.Position).Magnitude <= nearR then
				if self:_narrate(rec, "NEAR", { M = display(p.Name) }) then
					rec.saidNear[p.Name] = true
					return
				end
			end
		end
	end
	-- nothing for a while
	if rec.lastLine and now - rec.lastLine >= num(M.FILLER_AFTER, 6) then
		self:_narrate(rec, "FILLER")
	end
end

-- A close by the main character inside the episode counts MULT times: the
-- extra goes to (or comes out of) the Bank, capped at CAP of quota each way.
function OfficeEvents2:_mainClosed(closed: any)
	local rec = self.mainRec
	if not rec or rec.over or rec.token ~= self.dayToken or not self.trading then return end
	local p = closed.position
	if p.openedBy ~= rec.who then return end
	if os.clock() > rec.untilAt then return end
	local M = MC()
	if closed.liquidated then
		rec.liquidations += 1
		self:_narrate(rec, "LIQUIDATED", { A = tostring(p.assetId) }, true)
		return
	end
	if closed.refunded or closed.noMiss then return end
	local net = tonumber(closed.net) or 0
	if math.abs(net) < 1 then return end
	local extra = net * (num(M.MULT, 2) - 1)
	if extra < 0 and M.PLOT_ARMOUR ~= false and self:_lucky() then
		rec.armour += 1
		self:_narrate(rec, "ARMOUR", { A = tostring(p.assetId) }, true)
		self:_say("MAIN_ARMOUR", "THE FLOOR", "THE MAIN CHARACTER",
			("%s LOST, WITH PLOT ARMOUR"):format(upper(rec.who)), "It counted once", nil, rec.who)
		return
	end
	local signed = 0
	if extra > 0 then
		local amt = math.min(math.floor(extra), rec.cap - rec.won)
		if amt > 0 then
			self.bank:credit(amt, "events2 MAIN_CHARACTER", rec.who)
			rec.won += amt
			signed = amt
		end
	else
		local want = math.min(math.floor(-extra), rec.cap - rec.lost)
		local amt = if want > 0 then self:_take(want, "events2 MAIN_CHARACTER", rec.who) else 0
		rec.lost += amt
		signed = -amt
	end
	rec.closes += 1
	rec.extra += signed
	if signed ~= 0 then
		log(self.paid, { id = "MAIN_CHARACTER", amount = signed, who = rec.who, at = os.clock() })
	end
	if net > 0 then
		self:_say("MAIN_WIN", "THE FIRM", "THE MAIN CHARACTER",
			("%s'S TRADE COUNTED TWICE. +%s"):format(upper(rec.who), Format.money(math.abs(signed))),
			if signed == 0 then "The episode's budget is spent." else "The main character wins.", "up", rec.who)
		self:_narrate(rec, "WIN", { A = tostring(p.assetId) }, true)
	else
		self:_say("MAIN_LOSS", "THE FIRM", "THE MAIN CHARACTER",
			("%s'S TRADE COUNTED TWICE. -%s"):format(upper(rec.who), Format.money(math.abs(signed))),
			"The main character does not always win.", "down", rec.who)
		self:_narrate(rec, "LOSS", { A = tostring(p.assetId) }, true)
	end
end

function OfficeEvents2:_mainEnd(rec: any, why: string)
	if rec.over then return end
	rec.over = true
	rec.result = why
	if self.mainRec == rec then self.mainRec = nil end
	if rec.light and rec.light.Parent then rec.light:Destroy() end
	local b = rec.bubble
	if b and SpeechBubble then
		if why == "time" then
			local text = self:_line("OUTRO", { N = display(rec.who) })
			if text then
				table.insert(rec.lines, { key = "OUTRO", text = text, at = os.clock() })
				pcall(function() SpeechBubble.say(b, text) end)
			end
			task.delay(2.2, function() pcall(function() SpeechBubble.hide(b, true) end) end)
		else
			pcall(function() SpeechBubble.hide(b, true) end)
		end
	end
	if why ~= "time" then return end
	if rec.closes == 0 then
		self:_say("MAIN_FILLER", "THE FLOOR", "THE MAIN CHARACTER",
			("THE EPISODE IS OVER. %s CLOSED NOTHING"):format(upper(rec.who)), "It was a filler episode", nil, rec.who)
	else
		self:_say("MAIN_OVER", "THE FLOOR", "THE MAIN CHARACTER",
			("THE EPISODE IS OVER. %s%s"):format(if rec.extra >= 0 then "+" else "-", Format.money(math.abs(rec.extra))),
			("%s has been renewed for nothing"):format(display(rec.who)), nil, rec.who)
	end
end

-- ═════════════════════════════════════════════════════════════════════
-- the dev panel (Fortune's own rows are auto-listed under EVENTS ·
-- FORTUNE; these set the stage first)
-- ═════════════════════════════════════════════════════════════════════
function OfficeEvents2:registerDevActions(dp: any)
	if not dp or not dp._add then return end
	local function add(def)
		def.service = "officeEvents2"
		def.group = def.group or "EVENTS"
		def.mutates = true
		def.studioOnly = true
		def.needsTrading = true
		dp:_add(def)
	end
	add({ id = "events2.printer", label = "THE PRINTER GOES BRRR", sub = "the row: telegraph, then the printer prints money",
		run = function(ctx, _plr, _a)
			ctx.svc.fortune:trigger("MONEY_PRINTER")
			return true, "Telegraphed. Walk to the printer and hold E."
		end })
	add({ id = "events2.printerNow", label = "THE PRINTER, NOW, GRAB ONE", sub = "prints now (no telegraph) and books one grab for you",
		run = function(ctx, plr, _a)
			local oe = ctx.svc.officeEvents2
			local rec = oe:printer()
			if not rec or rec.result == "no printer" then return false, "no PRN_Printer in the map, or it is already printing" end
			local got = oe:grab(plr, { skipReach = true })
			return true, ("Printing. You grabbed %s. Inflation in %d s."):format(Format.money(got), math.floor(rec.seconds + 0.5))
		end })
	add({ id = "events2.fallCatch", label = "TRUST FALL ON ME (THE INTERN CATCHES)", sub = "you fall in 14 s; the intern comes up and catches",
		run = function(ctx, plr, _a)
			local rec = ctx.svc.officeEvents2:trustFall(plr.Name, { force = "catch", intern = true, countdown = 14 })
			if not rec or rec.result == "nobody" then return false, "you cannot fall right now (seated in a scene, ragdolled, held?)" end
			return true, "Falling in 14 s. The intern is on the way."
		end })
	add({ id = "events2.fallDrop", label = "TRUST FALL ON ME (NOBODY)", sub = "you fall in 10 s and nobody catches you",
		run = function(ctx, plr, _a)
			local rec = ctx.svc.officeEvents2:trustFall(plr.Name, { force = "drop", noIntern = true })
			if not rec or rec.result == "nobody" then return false, "you cannot fall right now" end
			return true, "Falling in 10 s. Nobody is coming."
		end })
	add({ id = "events2.fallFriend", label = "TRUST FALL ON ME (REAL)", sub = "the real thing: a friend stands on the tape, or the intern rolls",
		run = function(ctx, plr, _a)
			local rec = ctx.svc.officeEvents2:trustFall(plr.Name)
			if not rec or rec.result == "nobody" then return false, "you cannot fall right now" end
			return true, "Falling in 10 s."
		end })
	add({ id = "events2.mainMe", label = "I AM THE MAIN CHARACTER", sub = "the spotlight, the narrator, your closes count twice (25 s)",
		run = function(ctx, plr, _a)
			local rec = ctx.svc.officeEvents2:mainCharacter(plr.Name)
			if not rec or rec.over then return false, "no episode: " .. tostring(rec and rec.result) end
			return true, "Spotlight on. Open something, close it."
		end })
	add({ id = "events2.mainShort", label = "MAIN CHARACTER (10 s)", sub = "a short episode, for a quick look at the light and the bubble",
		run = function(ctx, plr, _a)
			local rec = ctx.svc.officeEvents2:mainCharacter(plr.Name, { seconds = 10 })
			if not rec or rec.over then return false, "no episode: " .. tostring(rec and rec.result) end
			return true, "Ten seconds of fame."
		end })
end

return OfficeEvents2
