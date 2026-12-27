--!nonstrict
--[[
	Analytics (S3, 2026-10-05) — Roblox AnalyticsService plus error reporting.
	What each event means and where to read it: docs/ANALYTICS.md.

	THE RULE: analytics can never break gameplay. Every public entry point is
	pcall'd here, and every hook in another service is ONE line, labelled
	`-- S3`, of the form

	    pcall(function() require(script.Parent.Analytics).tradeOpened(...) end) -- S3

	so a missing or broken module costs the numbers, never the game.

	── WHAT IT SENDS ─────────────────────────────────────────────────────
	  onboarding  LogOnboardingFunnelStepEvent, new players only (profile
	              stats.runs == 0 when first asked), each step once:
	                1 Joined · 2 Menu Shown · 3 Tutorial Started ·
	                4..3+N Tutorial Step k (N = ANALYTICS.TUTORIAL_STEPS) ·
	                then Tutorial Finished (field: Done / Skipped) ·
	                First Run Started · First Trade · First Trade Closed ·
	                Day 1 Survived
	  economy     LogEconomyEvent. "Cash" (the persistent currency): sources =
	              run payout, codes, Save:addCash(reason); sinks = cosmetics
	              and stunts bought in the menu shop. "FirmBank" sinks = the
	              in-run shop. "Robux" sinks (transaction IAP) = products and
	              passes, by sku.
	  progression LogProgressionEvent, path "Run <difficulty>", level = day:
	              Start at PREP, Complete at SHOP / CASHOUT, Fail at COLLAPSE
	              (field: ending — COLLAPSE or FBI_BOAT = high-heat collapse).
	  custom      LogCustomEvent (rate-limited, OPTIONAL priority): Liquidation,
	              Arrest, Bail, RandomEvent, Stunt, PassOwnedAtJoin, RunEnded,
	              ServerError, ClientError.

	── LIMITS (create.roblox.com/docs/production/analytics, 2026-10) ──────
	  120 + 20 x CCU AnalyticsService requests per minute per server (we use
	  BUDGET_SHARE of it; custom events and errors only OPTIONAL_SHARE of
	  that); 100 custom event names; 3 custom fields, string values, 8,000
	  combined values before "Other"; 100 item SKUs and 20 transaction types
	  before "Other"; 10 economy resource types; 10 funnels, 100 steps each.
	  Events cannot be sent from Studio or the client.

	── STUDIO ────────────────────────────────────────────────────────────
	  In Studio NOTHING is sent: each would-be event goes to `debugLog` (and
	  is printed when ANALYTICS.STUDIO_LOG). The budget and the dedupe still
	  run, so a playtest exercises the same paths.

	── FOR TESTS ─────────────────────────────────────────────────────────
	  Analytics.new({ service = fake, studio = false, clock = fn,
	      players = { GetPlayers, FindFirstChild }, config = {..},
	      isNew = fn(plr) -> boolean? })  — a private instance, no singleton.
	  inst.sent (in non-Studio mode, every call that reached the service),
	  inst.debugLog, inst.stats, inst:errorLines(n), inst:describe().
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any

local DEFAULTS = {
	ENABLED = true, STUDIO_LOG = true,
	BUDGET_SHARE = 0.6, OPTIONAL_SHARE = 0.6, CUSTOM_PER_MIN = 6,
	ERROR_PER_MIN = 6, ERROR_REPEAT_S = 600, ERROR_SIGS_MAX = 60, ERROR_RING = 50,
	CLIENT_ERR_PER_MIN = 5, CLIENT_ERR_SESSION = 20, CLIENT_STEPS_SESSION = 40,
	TUTORIAL_STEPS = 7, NEW_WAIT = 20,
}

-- Enum values looked up once, safely (a renamed enum must not stop the boot)
local function enumOr(fn, fallback)
	local ok, v = pcall(fn)
	if ok and v ~= nil then return v end
	return fallback
end
local FLOW_SOURCE = enumOr(function() return Enum.AnalyticsEconomyFlowType.Source end, "Source")
local FLOW_SINK = enumOr(function() return Enum.AnalyticsEconomyFlowType.Sink end, "Sink")
local PROG = {
	Start = enumOr(function() return Enum.AnalyticsProgressionType.Start end, "Start"),
	Complete = enumOr(function() return Enum.AnalyticsProgressionType.Complete end, "Complete"),
	Fail = enumOr(function() return Enum.AnalyticsProgressionType.Fail end, "Fail"),
}
local function ttype(name: string): string
	return enumOr(function() return (Enum.AnalyticsEconomyTransactionType :: any)[name].Name end, name)
end
local CF = {
	enumOr(function() return Enum.AnalyticsCustomFieldKeys.CustomField01.Name end, "CustomField01"),
	enumOr(function() return Enum.AnalyticsCustomFieldKeys.CustomField02.Name end, "CustomField02"),
	enumOr(function() return Enum.AnalyticsCustomFieldKeys.CustomField03.Name end, "CustomField03"),
}

-- custom event names: a FIXED list (Roblox allows 100 names, ever)
local CUSTOM = {
	Liquidation = true, Arrest = true, Bail = true, RandomEvent = true, Stunt = true,
	PassOwnedAtJoin = true, RunEnded = true, ServerError = true, ClientError = true,
}

local function clip(s: any, n: number): string
	local str = tostring(s or "")
	str = str:gsub("[%c]", " ")
	if #str > n then str = str:sub(1, n) end
	return str
end

local function fields(a: any?, b: any?, c: any?): { [string]: string }?
	if a == nil and b == nil and c == nil then return nil end
	local t = {}
	if a ~= nil then t[CF[1]] = clip(a, 50) end
	if b ~= nil then t[CF[2]] = clip(b, 50) end
	if c ~= nil then t[CF[3]] = clip(c, 50) end
	return t
end

-- an error message with the variable parts taken out, so one bug is one
-- signature: player names in instance paths, numbers, addresses
local function normalise(msg: string): string
	local s = msg
	s = s:gsub("Players%.[^%.%s:]+%.", "Players.*.")
	s = s:gsub("Workspace%.[^%.%s:]+%.", "Workspace.*.")
	s = s:gsub("0x%x+", "0x#")
	s = s:gsub("%d+", "#")
	s = s:gsub("%s+", " ")
	return s
end

local Impl = {}
Impl.__index = Impl

local function onboardingSteps(n: number): ({ string }, { [string]: number })
	local names = { "Joined", "Menu Shown", "Tutorial Started" }
	for k = 1, n do table.insert(names, ("Tutorial Step %d"):format(k)) end
	for _, s in ipairs({ "Tutorial Finished", "First Run Started", "First Trade", "First Trade Closed", "Day 1 Survived" }) do
		table.insert(names, s)
	end
	local byKey = {
		joined = 1, menu = 2, tutorial_start = 3,
		tutorial_end = 4 + n, run_start = 5 + n, trade = 6 + n, trade_closed = 7 + n, day1 = 8 + n,
	}
	return names, byKey
end

function Impl.new(deps: any?)
	local d = deps or {}
	local self = setmetatable({}, Impl)
	local cfg = table.clone(DEFAULTS)
	local src = d.config or (Config.ANALYTICS or {})
	for k, v in pairs(src) do cfg[k] = v end
	self.cfg = cfg
	self.service = d.service
	if self.service == nil then
		self.service = enumOr(function() return game:GetService("AnalyticsService") end, nil)
	end
	self.players = d.players or Players
	self.clock = d.clock or os.clock
	if d.studio ~= nil then self.studio = d.studio == true else self.studio = RunService:IsStudio() end
	self.isNewFn = d.isNew
	self.print = d.print or print

	self.window = {} :: { number }   -- send times in the last minute
	self.onboarded = {} :: { [number]: { [number]: boolean } }
	self.newness = {} :: { [number]: boolean }
	self.customHits = {} :: { [string]: { number } }
	self.stepNames, self.stepKey = onboardingSteps(math.max(math.floor(tonumber(cfg.TUTORIAL_STEPS) or 7), 1))

	self.errors = {} :: { [string]: any }     -- signature -> record
	self.ring = {} :: { any }                 -- recent occurrences, newest last
	self.errSent = {} :: { number }           -- error send times (per minute)
	self.errSigsSent = 0
	self.client = {} :: { [number]: any }     -- per-player client channel state

	self.sent = {} :: { any }                 -- non-Studio: what reached the service (tests read it)
	self.debugLog = {} :: { any }             -- Studio: what would have been sent
	self.stats = { sent = 0, dropped = 0, failed = 0, studio = 0, errors = 0, clientRejected = 0 }
	self.round = nil
	self.installed = false
	return self
end

-- ─────────────────────────────────────────────────────────────────────
-- the one door to AnalyticsService: budget, Studio, pcall
-- ─────────────────────────────────────────────────────────────────────
function Impl:_ccu(): number
	local ok, list = pcall(function() return self.players:GetPlayers() end)
	return if ok and typeof(list) == "table" then #list else 0
end

function Impl:_budget(optional: boolean): number
	local limit = (120 + 20 * self:_ccu()) * (tonumber(self.cfg.BUDGET_SHARE) or 0.6)
	if optional then limit *= (tonumber(self.cfg.OPTIONAL_SHARE) or 0.6) end
	return math.max(math.floor(limit), 1)
end

local function prune(list: { number }, now: number, span: number)
	local i = 1
	while list[i] ~= nil and now - list[i] >= span do i += 1 end
	if i > 1 then
		local n = #list
		table.move(list, i, n, 1)
		for j = n - i + 2, n do list[j] = nil end
	end
end

function Impl:_send(optional: boolean, method: string, ...): boolean
	if self.cfg.ENABLED == false then return false end
	local now = self.clock()
	prune(self.window, now, 60)
	if #self.window >= self:_budget(optional) then
		self.stats.dropped += 1
		return false
	end
	table.insert(self.window, now)
	local args = table.pack(...)
	if self.studio then
		self.stats.studio += 1
		local entry = { method = method, args = args, at = now }
		table.insert(self.debugLog, entry)
		if #self.debugLog > 200 then table.remove(self.debugLog, 1) end
		if self.cfg.STUDIO_LOG then
			local bits = {}
			for i = 2, args.n do
				local v = args[i]
				table.insert(bits, if typeof(v) == "table" then "{…}" else tostring(v))
			end
			local who = args[1]
			self.print(("[Analytics:studio] %s %s %s"):format(method,
				tostring(typeof(who) == "Instance" and who.Name or (typeof(who) == "table" and who.Name) or who),
				table.concat(bits, " · ")))
		end
		return true
	end
	local svc = self.service
	if svc == nil then self.stats.failed += 1 return false end
	local ok, err = pcall(function()
		local fn = (svc :: any)[method]
		fn(svc, table.unpack(args, 1, args.n))
	end)
	if ok then
		self.stats.sent += 1
		table.insert(self.sent, { method = method, args = args, at = now })
		if #self.sent > 500 then table.remove(self.sent, 1) end
		return true
	end
	self.stats.failed += 1
	if not self._warnedAt or now - self._warnedAt > 60 then
		self._warnedAt = now
		warn("[Analytics] " .. method .. " failed: " .. tostring(err))
	end
	return false
end

-- ─────────────────────────────────────────────────────────────────────
-- players
-- ─────────────────────────────────────────────────────────────────────
local function isPlayer(p: any): boolean
	if p == nil then return false end
	if typeof(p) == "Instance" then return p:IsA("Player") end
	return typeof(p) == "table" and tonumber(p.UserId) ~= nil
end

function Impl:_byName(name: any): any?
	if typeof(name) ~= "string" then return if isPlayer(name) then name else nil end
	local ok, p = pcall(function() return self.players:FindFirstChild(name) end)
	if ok and isPlayer(p) then return p end
	return nil
end

-- the players a run event is about: the roster that is present, or everyone
function Impl:_runPlayers(): { any }
	local out = {}
	local r = self.round
	if r and typeof(r.roster) == "table" then
		for _, n in ipairs(r.roster) do
			local p = self:_byName(n)
			if p then table.insert(out, p) end
		end
	end
	if #out == 0 then
		local ok, list = pcall(function() return self.players:GetPlayers() end)
		if ok and typeof(list) == "table" then
			for _, p in ipairs(list) do if isPlayer(p) then table.insert(out, p) end end
		end
	end
	return out
end

function Impl:_anyPlayer(): any?
	return self:_runPlayers()[1]
end

function Impl:_difficulty(): string
	local r = self.round
	return tostring(r and r.difficulty and r.difficulty.id or "Unknown")
end

function Impl:_tainted(): boolean
	local r = self.round
	return r ~= nil and r.devTainted == true
end

-- ─────────────────────────────────────────────────────────────────────
-- onboarding
-- ─────────────────────────────────────────────────────────────────────
-- true = new (send onboarding), false = veteran, nil = not known yet
function Impl:_isNew(plr: any): boolean?
	local uid = tonumber(plr.UserId) or 0
	local cached = self.newness[uid]
	if cached ~= nil then return cached end
	if not self.isNewFn then return true end
	local ok, v = pcall(self.isNewFn, plr)
	if ok and v ~= nil then
		self.newness[uid] = v == true
		return v == true
	end
	return nil
end

--[[
	FAULT HUNT 2026-10-11: new / veteran / unknown (nil) from a Save profile.
	A FAILED load's blank (__noSave: runs = 0, $0) is UNKNOWN, not new. It
	used to answer "new", and _isNew caches the answer for the session, so
	a veteran whose load failed (and was then recovered behind the scenes)
	was reported through the whole onboarding funnel.
]]
function Impl.newnessOf(p: any): boolean?
	if typeof(p) ~= "table" or p.__noSave then return nil end
	local runs = typeof(p.stats) == "table" and tonumber(p.stats.runs) or 0
	return (runs or 0) <= 0
end

function Impl:onboard(plr: any, key: string, k: number?, fieldA: any?): boolean
	if not isPlayer(plr) then return false end
	local n = self.stepKey[key]
	if key == "tutorial_step" then
		local idx = math.floor(tonumber(k) or 0)
		if idx < 1 or idx > #self.stepNames - 8 then return false end
		n = 3 + idx
	end
	if not n then return false end
	if self:_isNew(plr) == false then return false end
	local uid = tonumber(plr.UserId) or 0
	local done = self.onboarded[uid]
	if not done then done = {} self.onboarded[uid] = done end
	if done[n] then return false end
	done[n] = true
	return self:_send(false, "LogOnboardingFunnelStepEvent", plr, n, self.stepNames[n], fields(fieldA))
end

-- ─────────────────────────────────────────────────────────────────────
-- economy
-- ─────────────────────────────────────────────────────────────────────
function Impl:cashSource(plr: any, amount: any, balance: any, tt: string, sku: any, fieldA: any?): boolean
	local n = math.floor(tonumber(amount) or 0)
	if n <= 0 or not isPlayer(plr) then return false end
	return self:_send(false, "LogEconomyEvent", plr, FLOW_SOURCE, "Cash", n,
		math.floor(tonumber(balance) or 0), ttype(tt or "Gameplay"), clip(sku, 50), fields(fieldA))
end

function Impl:cashSink(plr: any, amount: any, balance: any, tt: string, sku: any, fieldA: any?): boolean
	local n = math.floor(tonumber(amount) or 0)
	if n <= 0 or not isPlayer(plr) then return false end
	return self:_send(false, "LogEconomyEvent", plr, FLOW_SINK, "Cash", n,
		math.floor(tonumber(balance) or 0), ttype(tt or "Shop"), clip(sku, 50), fields(fieldA))
end

function Impl:firmSpend(who: any, sku: any, cost: any, bankAfter: any, cat: any?): boolean
	local plr = self:_byName(who)
	local n = math.floor(tonumber(cost) or 0)
	if not plr or n <= 0 then return false end
	return self:_send(false, "LogEconomyEvent", plr, FLOW_SINK, "FirmBank", n,
		math.floor(tonumber(bankAfter) or 0), ttype("Shop"), clip(sku, 50), fields(cat, self:_difficulty()))
end

function Impl:robux(plr: any, sku: any, robux: any, kind: any?): boolean
	if not isPlayer(plr) then return false end
	local n = math.max(math.floor(tonumber(robux) or 0), 0)
	return self:_send(false, "LogEconomyEvent", plr, FLOW_SINK, "Robux", n, 0,
		ttype("IAP"), clip(sku, 50), fields(kind or "product"))
end

-- ─────────────────────────────────────────────────────────────────────
-- progression (from Round's phase listener)
-- ─────────────────────────────────────────────────────────────────────
function Impl:_progress(status: any, day: number, fieldA: any?, fieldB: any?)
	local path = "Run " .. self:_difficulty()
	for _, p in ipairs(self:_runPlayers()) do
		self:_send(false, "LogProgressionEvent", p, path, status, day, ("Day %d"):format(day), fields(fieldA, fieldB))
	end
end

function Impl:onPhase(phase: string, payload: any)
	local r = self.round
	if not r or self:_tainted() then return end
	local P = Config.PHASE or {}
	local day = math.max(math.floor(tonumber(r.day) or 0), 0)
	local p = typeof(payload) == "table" and payload or {}
	local mode = if #self:_runPlayers() <= 1 then "Solo" else "Group"
	if phase == P.PREP and day >= 1 then
		if p.newRun or day == 1 then
			for _, plr in ipairs(self:_runPlayers()) do self:onboard(plr, "run_start") end
		end
		self:_progress(PROG.Start, day, mode)
	elseif phase == P.SHOP and day >= 1 then
		self:_progress(PROG.Complete, day, mode)
		if day == 1 then
			for _, plr in ipairs(self:_runPlayers()) do self:onboard(plr, "day1") end
		end
	elseif phase == P.CASHOUT or phase == P.COLLAPSE then
		local ending = tostring(p.ending or (if phase == P.CASHOUT then "CASHOUT" else "COLLAPSE"))
		local survived = math.max(math.floor(tonumber(p.daysSurvived) or 0), 0)
		if phase == P.CASHOUT then
			self:_progress(PROG.Complete, day, mode, ending)
		else
			self:_progress(PROG.Fail, day, mode, ending)
		end
		for _, plr in ipairs(self:_runPlayers()) do
			if survived >= 1 then self:onboard(plr, "day1") end
			self:custom(plr, "RunEnded", survived, ending, self:_difficulty(), mode)
		end
	end
end

-- ─────────────────────────────────────────────────────────────────────
-- custom events (optional priority, per player per name per minute)
-- ─────────────────────────────────────────────────────────────────────
function Impl:custom(plr: any, name: string, value: any?, a: any?, b: any?, c: any?): boolean
	if not CUSTOM[name] or not isPlayer(plr) then return false end
	local key = tostring(plr.UserId) .. "|" .. name
	local hits = self.customHits[key]
	if not hits then hits = {} self.customHits[key] = hits end
	local now = self.clock()
	prune(hits, now, 60)
	if #hits >= (tonumber(self.cfg.CUSTOM_PER_MIN) or 6) then
		self.stats.dropped += 1
		return false
	end
	table.insert(hits, now)
	return self:_send(true, "LogCustomEvent", plr, name, tonumber(value) or 1, fields(a, b, c))
end

local function dayBucket(day: number): string
	if day <= 1 then return "Day 1" end
	if day <= 3 then return "Day 2-3" end
	if day <= 6 then return "Day 4-6" end
	return "Day 7+"
end

function Impl:tradeOpened(who: any, _assetId: any?, _leverage: any?, _margin: any?)
	local plr = self:_byName(who)
	if plr then self:onboard(plr, "trade") end
end

function Impl:tradeClosed(closed: any)
	if typeof(closed) ~= "table" or typeof(closed.position) ~= "table" then return end
	local plr = self:_byName(closed.position.openedBy)
	if not plr then return end
	self:onboard(plr, "trade_closed")
	if closed.liquidated and not self:_tainted() then
		local lev = math.floor(tonumber(closed.position.leverage) or 0)
		self:custom(plr, "Liquidation", lev, ("x%d"):format(lev), self:_difficulty(),
			dayBucket(tonumber(self.round and self.round.day) or 0))
	end
end

function Impl:arrestStep(step: string, payload: any)
	if self:_tainted() or typeof(payload) ~= "table" then return end
	if step == "jail" then
		local plr = self:_byName(payload.target)
		if plr then
			self:custom(plr, "Arrest", 1, self:_difficulty(), dayBucket(tonumber(self.round and self.round.day) or 0),
				payload.cause and clip(payload.cause, 30) or nil)
		end
	elseif step == "release" and payload.bailedBy then
		local plr = self:_byName(payload.bailedBy)
		if plr then
			self:custom(plr, "Bail", tonumber(payload.paid) or 0, self:_difficulty(),
				dayBucket(tonumber(self.round and self.round.day) or 0))
		end
	end
end

-- EventDirector granted `kind`. Server-wide, so it is logged against one
-- player in the run (Roblox needs a player on every event).
function Impl:eventFired(kind: any, tier: any?)
	if typeof(kind) ~= "string" or kind:sub(1, 6) == "STUNT_" or self:_tainted() then return end
	local plr = self:_anyPlayer()
	if not plr then return end
	self:custom(plr, "RandomEvent", 1, kind, ("Tier %s"):format(tostring(tonumber(tier) or 0)), self:_difficulty())
end

function Impl:stuntUsed(plr: any, id: any)
	if self:_tainted() then return end
	self:custom(plr, "Stunt", 1, id, self:_difficulty())
end

function Impl:passesAtJoin(plr: any, owned: any)
	if typeof(owned) ~= "table" then return end
	local any = false
	for sku, yes in pairs(owned) do
		if yes == true then
			any = true
			self:custom(plr, "PassOwnedAtJoin", 1, sku)
		end
	end
	if not any then self:custom(plr, "PassOwnedAtJoin", 0, "None") end
end

-- ─────────────────────────────────────────────────────────────────────
-- errors (P1-2): dedupe, ring buffer, rate-limited custom event
-- ─────────────────────────────────────────────────────────────────────
function Impl:reportError(side: string, message: any, trace: any?, scriptName: any?, plr: any?)
	self.stats.errors += 1
	local now = self.clock()
	local msg = clip(message, 300)
	local scr = clip(scriptName or "?", 80):gsub("^Players%.[^%.]+%.", "Players.*.")
	local sig = side .. "|" .. scr .. "|" .. normalise(msg):sub(1, 120)
	local rec = self.errors[sig]
	if not rec then
		rec = { sig = sig, side = side, script = scr, message = msg, trace = clip(trace, 400),
			count = 0, sentCount = 0, first = now, last = now, who = {} }
		self.errors[sig] = rec
	end
	rec.count += 1
	rec.last = now
	local whoName = if isPlayer(plr) then tostring(plr.Name) else nil
	if whoName then rec.who[whoName] = true end

	local ringMax = math.max(math.floor(tonumber(self.cfg.ERROR_RING) or 50), 1)
	local top = self.ring[#self.ring]
	if top and top.sig == sig then
		top.n += 1
		top.at = now
	else
		table.insert(self.ring, { sig = sig, at = now, n = 1, who = whoName })
		while #self.ring > ringMax do table.remove(self.ring, 1) end
	end

	-- send?
	prune(self.errSent, now, 60)
	if #self.errSent >= (tonumber(self.cfg.ERROR_PER_MIN) or 6) then return end
	if rec.sentAt then
		if now - rec.sentAt < (tonumber(self.cfg.ERROR_REPEAT_S) or 600) then return end
	else
		if self.errSigsSent >= (tonumber(self.cfg.ERROR_SIGS_MAX) or 60) then return end
	end
	local target = if isPlayer(plr) then plr else self:_anyPlayer()
	if not target then return end   -- nobody to log it against; it stays in the ring
	local fresh = rec.count - rec.sentCount
	local ok = self:custom(target, if side == "client" then "ClientError" else "ServerError", fresh,
		clip(scr, 50), clip(normalise(msg), 50), self.placeTag or "?")
	if ok then
		if not rec.sentAt then self.errSigsSent += 1 end
		rec.sentAt = now
		rec.sentCount = rec.count
		table.insert(self.errSent, now)
	end
end

local CLIENT_STEPS = { menu = true, tutorial_start = true, tutorial_end = true, tutorial = true }

-- ClientTelemetry: { kind = "step", step = "menu" | "tutorial_start" |
-- "tutorial" (n = 1..N) | "tutorial_end" (skipped = bool) }
-- or { kind = "error", message, trace?, script? }. Anything else is dropped.
function Impl:onClient(plr: any, payload: any)
	if not isPlayer(plr) or typeof(payload) ~= "table" then
		self.stats.clientRejected += 1
		return
	end
	local uid = tonumber(plr.UserId) or 0
	local st = self.client[uid]
	if not st then st = { steps = 0, errors = 0, errTimes = {} } self.client[uid] = st end
	if payload.kind == "step" then
		local step = payload.step
		if typeof(step) ~= "string" or not CLIENT_STEPS[step] then self.stats.clientRejected += 1 return end
		if st.steps >= (tonumber(self.cfg.CLIENT_STEPS_SESSION) or 40) then self.stats.clientRejected += 1 return end
		st.steps += 1
		if step == "tutorial" then
			local n = tonumber(payload.n)
			if not n or n ~= math.floor(n) then self.stats.clientRejected += 1 return end
			self:onboard(plr, "tutorial_step", n)
		elseif step == "tutorial_end" then
			self:onboard(plr, "tutorial_end", nil, if payload.skipped == true then "Skipped" else "Done")
		else
			self:onboard(plr, step)
		end
	elseif payload.kind == "error" then
		if typeof(payload.message) ~= "string" then self.stats.clientRejected += 1 return end
		local now = self.clock()
		prune(st.errTimes, now, 60)
		if st.errors >= (tonumber(self.cfg.CLIENT_ERR_SESSION) or 20)
			or #st.errTimes >= (tonumber(self.cfg.CLIENT_ERR_PER_MIN) or 5) then
			self.stats.clientRejected += 1
			return
		end
		st.errors += 1
		table.insert(st.errTimes, now)
		local trace = if typeof(payload.trace) == "string" then payload.trace else nil
		local scr = if typeof(payload.script) == "string" then payload.script else "?"
		self:reportError("client", payload.message, trace, scr, plr)
	else
		self.stats.clientRejected += 1
	end
end

-- ─────────────────────────────────────────────────────────────────────
-- reading it back (dev panel INFO)
-- ─────────────────────────────────────────────────────────────────────
function Impl:errorLines(n: number?): string
	local count = math.min(n or 12, #self.ring)
	if count == 0 then return "No errors since the server started." end
	local now = self.clock()
	local lines = {}
	for i = #self.ring, #self.ring - count + 1, -1 do
		local e = self.ring[i]
		local rec = self.errors[e.sig]
		if rec then
			table.insert(lines, ("%s · %s · x%d (total %d) · %ds ago%s · %s"):format(
				string.upper(rec.side), rec.script, e.n, rec.count, math.floor(now - e.at),
				if e.who then " · " .. e.who else "", rec.message))
		end
	end
	return ("%d distinct, %d total, %d signature(s) sent\n%s"):format(
		(function() local c = 0 for _ in pairs(self.errors) do c += 1 end return c end)(),
		self.stats.errors, self.errSigsSent, table.concat(lines, "\n"))
end

function Impl:describe(): string
	local now = self.clock()
	prune(self.window, now, 60)
	return ("Analytics %s%s · last minute %d / %d (custom %d) · sent %d · Studio-logged %d · dropped %d · failed %d · client rejected %d · errors %d"):format(
		if self.cfg.ENABLED == false then "OFF" else "on",
		if self.studio then " (Studio: nothing is sent)" else "",
		#self.window, self:_budget(false), self:_budget(true),
		self.stats.sent, self.stats.studio, self.stats.dropped, self.stats.failed,
		self.stats.clientRejected, self.stats.errors)
end

-- ─────────────────────────────────────────────────────────────────────
-- install (Main, once, in a guarded pcall)
--   deps: round, trade, heat, save, devPanel, placeTag
-- ─────────────────────────────────────────────────────────────────────
function Impl:install(deps: any)
	if self.installed then return end
	self.installed = true
	local d = deps or {}
	self.round = d.round
	self.placeTag = tostring(d.placeTag or "?")
	local save = d.save
	if save and not self.isNewFn then
		self.isNewFn = function(plr)
			return Impl.newnessOf(save:get(plr))
		end
	end
	local function guard(fn)
		return function(...)
			local ok, err = pcall(fn, ...)
			if not ok and not self._listenerWarned then
				self._listenerWarned = true
				warn("[Analytics] listener: " .. tostring(err))
			end
		end
	end
	if d.round and d.round.addPhaseListener then
		d.round:addPhaseListener(guard(function(phase, payload) self:onPhase(phase, payload) end))
	end
	if d.trade and d.trade.onClosed then
		d.trade:onClosed(guard(function(closed) self:tradeClosed(closed) end))
	end
	if d.heat and d.heat.onStep then
		d.heat:onStep(guard(function(step, payload) self:arrestStep(step, payload) end))
	end

	-- Joined: once we know whether they are new (or NEW_WAIT passed)
	local function joined(plr)
		task.spawn(guard(function()
			local give = os.clock() + (tonumber(self.cfg.NEW_WAIT) or 20)
			while plr.Parent and self:_isNew(plr) == nil and os.clock() < give do task.wait(1) end
			if plr.Parent then self:onboard(plr, "joined") end
		end))
	end
	Players.PlayerAdded:Connect(joined)
	for _, plr in ipairs(Players:GetPlayers()) do joined(plr) end
	Players.PlayerRemoving:Connect(guard(function(plr)
		local uid = plr.UserId
		self.client[uid] = nil
		self.onboarded[uid] = nil
		self.newness[uid] = nil
		for key in pairs(self.customHits) do
			if key:sub(1, #tostring(uid) + 1) == tostring(uid) .. "|" then self.customHits[key] = nil end
		end
	end))

	-- server errors
	local okSC, ScriptContext = pcall(function() return game:GetService("ScriptContext") end)
	if okSC and ScriptContext then
		ScriptContext.Error:Connect(guard(function(message, trace, scr)
			local name = "?"
			pcall(function() if scr then name = scr:GetFullName() end end)
			self:reportError("server", message, trace, name, nil)
		end))
	end

	-- client errors and client-side onboarding steps
	local okR, Remotes = pcall(function()
		return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes")) :: any
	end)
	if okR and Remotes then
		local okE, ev = pcall(function()
			local folder = ReplicatedStorage:FindFirstChild("Remotes")
			return folder and folder:FindFirstChild("ClientTelemetry")
		end)
		if okE and ev and ev:IsA("RemoteEvent") then
			local handler = guard(function(plr, payload) self:onClient(plr, payload) end)
			-- S1's shared rate gate first (default bucket), when it is there
			local okG, Guard = pcall(function() return require(script.Parent:FindFirstChild("RemoteGuard") :: any) end)
			if okG and Guard and Guard.wrap then handler = Guard.wrap("ClientTelemetry", handler) end
			ev.OnServerEvent:Connect(handler)
		else
			warn("[Analytics] no ClientTelemetry remote; client errors and menu/tutorial steps are not reported")
		end
	end

	local dp = d.devPanel
	if dp and dp._add then
		dp:_add({ id = "info.errors", group = "INFO", label = "ERROR LOG",
			sub = "server and client script errors, deduplicated, newest first", mutates = false,
			run = function(_ctx, _plr, _a)
				return true, self:errorLines(12)
			end })
		dp:_add({ id = "info.analytics", group = "INFO", label = "ANALYTICS",
			sub = "what reached AnalyticsService; in Studio nothing is sent", mutates = false,
			run = function(_ctx, _plr, _a)
				local tail = {}
				local log = if self.studio then self.debugLog else self.sent
				for i = #log, math.max(#log - 5, 1), -1 do
					local e = log[i]
					local a2 = e.args[2]
					table.insert(tail, ("%s %s"):format(e.method, tostring(if typeof(a2) == "table" then "{…}" else a2)))
				end
				return true, self:describe() .. (if #tail > 0 then "\nlast: " .. table.concat(tail, " | ") else "")
			end })
	end
	print("[Analytics] " .. self:describe())
end

-- ─────────────────────────────────────────────────────────────────────
-- the module: a singleton plus one-line hooks (each pcall'd)
-- ─────────────────────────────────────────────────────────────────────
local Analytics = {}
Analytics.new = Impl.new
Analytics.Impl = Impl
Analytics.STEP_NAMES = onboardingSteps

local single = nil
function Analytics.get()
	if not single then single = Impl.new() end
	return single
end

local function hook(method: string)
	return function(...)
		local ok, s = pcall(Analytics.get)
		if ok and s then
			local okCall, err = pcall((Impl :: any)[method], s, ...)
			if not okCall and not s._hookWarned then
				s._hookWarned = true
				warn(("[Analytics] %s: %s"):format(method, tostring(err)))
			end
		end
	end
end

Analytics.install = hook("install")
Analytics.onboard = hook("onboard")
Analytics.cashSource = hook("cashSource")
Analytics.cashSink = hook("cashSink")
Analytics.firmSpend = hook("firmSpend")
Analytics.robux = hook("robux")
Analytics.tradeOpened = hook("tradeOpened")
Analytics.eventFired = hook("eventFired")
Analytics.stuntUsed = hook("stuntUsed")
Analytics.passesAtJoin = hook("passesAtJoin")
Analytics.reportError = hook("reportError")

return Analytics
