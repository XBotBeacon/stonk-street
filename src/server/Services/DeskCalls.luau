--!strict
--[[
	DeskCalls — the desk phone rings, a shady guy talks, you decide.

	Owner's design (2026-09-27): the caller is always some flavour of shady
	guy, and whether the call turns out GOOD or BAD for the firm is random —
	rolled HERE, after the player has chosen, at Config.DESK_CALLS.GOOD_CHANCE.
	The scripts (src/shared/PhoneCalls.luau, ~200 of them) are written so the
	dialogue never gives the outcome away.

	FLOW
	  1. During TRADING, every GAP_MIN..GAP_MAX seconds a random idle desk
	     phone starts ringing (Interactables:setPhoneRinging -> an attribute
	     every client renders as a ring and an ANSWER prompt).
	  2. The first player to press the prompt answers (Interactables routes a
	     ringing phone here instead of slamming it). They get a card via the
	     PhoneCall remote. Unanswered for RING_TIME = missed, nothing happens.
	  3. They pick an option (PhoneCallReply) or the card times out, which
	     counts as the last option (always the do-nothing one in the scripts).
	  4. The outcome is rolled and applied through Bank / Heat / Market /
	     Fortune — never through a copy of their state.

	OUTCOMES BY KIND (good = the roll went the firm's way)
	  TIP       the named asset really moves {DIR} (good) or the other way
	            (bad), TIP_DELAY seconds later, whatever the player chose.
	            Following a tip is insider trading: FOLLOW adds a little Heat.
	  PITCH     INVEST pays the stake now; good returns PITCH_RETURN x after
	            PITCH_DELAY, bad returns nothing.
	  FAVOR     PAY costs now; good cashes in as a random BLESSING later, bad
	            is money gone. REFUSE: small chance he remembers (a curse).
	  WARNING   the warning is real (good) or not. ACT costs lawyer fees and,
	            if real, cools Heat; IGNORE a real one and the SEC turns up.
	  WILDCARD  ACCEPT fires a random fortune event right now (50/50).

	WIRED BY MAIN AS:
	    local calls = DeskCalls.new({ bank, round, heat, fortune, interactables,
	        shock = function(assetId, fraction) market:shock(assetId, fraction) end })
	    calls:onPhase(phase) ; calls:tick(dt)
	    interactables:setAnswerHandler(function(plr, slot) return calls:answer(plr, slot) end)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Names = require(Shared.Names)
local Remotes = require(Shared.Remotes)
local PhoneCalls = require(Shared.PhoneCalls)
local Format = require(Shared.Format)

local C = Config.DESK_CALLS

local DeskCalls = {}
DeskCalls.__index = DeskCalls

function DeskCalls.new(deps)
	local self = setmetatable({}, DeskCalls)
	self.bank = deps.bank
	self.round = deps.round
	self.heat = deps.heat
	self.fortune = deps.fortune
	self.props = deps.interactables
	self.shock = deps.shock
	self.rng = (function() local ok, r = pcall(function() return (require(script.Parent:FindFirstChild("EventDirector") :: any) :: any).seeded("DeskCalls") end) return if ok and r then r else Random.new() end)() -- 2026-10-05: seeded per service, never constant
	self.callRemote = Remotes.get("PhoneCall")
	self.replyRemote = Remotes.get("PhoneCallReply")
	self.eventRemote = Remotes.get("MarketEvent")

	self.trading = false
	self.nextRing = math.huge
	self.ringing = nil :: { slot: number, left: number }?
	self.open = {} :: { [number]: any } -- userId -> live card
	self.later = {} :: { { at: number, fn: () -> () } }
	self.clock = 0
	self.nextId = 1
	-- OFFICE GAMES (2026-10-15): THE JELLY. A phone may weigh more in the
	-- ring pick (slotWeight), be rung on demand (ringSoon / ringNow), and the
	-- floor hears every ring, answer and miss (onRingEvent). `missed` is for
	-- the tests.
	self.slotWeight = nil :: ((number) -> number)?
	self.forceSlot = nil :: number?
	self.ringListeners = {} :: { (string, number, Player?) -> () }
	self.missed = {} :: { { slot: number, at: number } }

	-- S1 (2026-10-05): rate limited; id must be a whole number, act a short string
	local Guard = require(script.Parent:WaitForChild("RemoteGuard") :: ModuleScript) :: any
	self.replyRemote.OnServerEvent:Connect(Guard.wrap("PhoneCallReply", function(plr, payload)
		if typeof(payload) ~= "table" then return end
		local id = Guard.int(tonumber(payload.id), 1, 1e9)
		local act = Guard.str(payload.act, 24)
		if not id or not act then return end
		self:_reply(plr, id, act)
	end))
	Players.PlayerRemoving:Connect(function(plr)
		self.open[plr.UserId] = nil
	end)
	return self
end

-- ── helpers ─────────────────────────────────────────────────────────────
-- `frac` is a plain fraction of today's quota (0.04 = 4%), rounded to $100.

function DeskCalls:_quota(): number
	return math.max(tonumber(self.round and self.round.quota) or 0, 20_000)
end

function DeskCalls:_money(frac: number): number
	return math.max(math.floor(self:_quota() * frac / 100) * 100, 100)
end

function DeskCalls:_after(seconds: number, fn: () -> ())
	table.insert(self.later, { at = self.clock + seconds, fn = fn })
end

function DeskCalls:_announce(good: boolean, label: string, text: string, blurb: string)
	self.eventRemote:FireAllClients({
		phase = "land", id = "CALL_RESULT", label = label, text = text, blurb = blurb,
		tint = good and "up" or "down", good = good, hold = 3.5,
	})
end

local function fill(line: string, vars: { [string]: string }): string
	return (string.gsub(line, "{(%u+_?%u*)}", function(key)
		return vars[key] or ("{" .. key .. "}")
	end))
end

-- ── phase + tick ────────────────────────────────────────────────────────

function DeskCalls:onPhase(phase: string, _payload)
	local was = self.trading
	self.trading = (phase == Config.PHASE.TRADING)
	if self.trading and not was then
		-- OCT6 F1: the first ring of a day anywhere in FIRST_MIN..FIRST_MAX
		-- (it was always 25-35 s in: a fixed "start of the day" beat)
		local lo = tonumber(C.FIRST_MIN) or C.FIRST_AFTER
		local hi = math.max(tonumber(C.FIRST_MAX) or (C.FIRST_AFTER + 10), lo)
		self.nextRing = self.clock + lo + self.rng:NextNumber() * (hi - lo)
	elseif was and not self.trading then
		self.nextRing = math.huge
		self:_stopRinging()
		-- the bell hangs up every open card; nothing resolves in the shop
		for userId in pairs(self.open) do
			local plr = Players:GetPlayerByUserId(userId)
			if plr then self.callRemote:FireClient(plr, { close = true }) end
		end
		table.clear(self.open)
	end
end

function DeskCalls:tick(dt: number)
	self.clock += dt

	for k = #self.later, 1, -1 do
		local job = self.later[k]
		if self.clock >= job.at then
			table.remove(self.later, k)
			local ok, err = pcall(job.fn)
			if not ok then warn("[DeskCalls] delayed outcome failed: " .. tostring(err)) end
		end
	end

	-- cards nobody answered in time resolve as the do-nothing option
	for userId, card in pairs(self.open) do
		if self.clock >= card.expires then
			self.open[userId] = nil
			local plr = Players:GetPlayerByUserId(userId)
			if plr then
				self.callRemote:FireClient(plr, { close = true })
				self:_resolve(plr, card, card.call.options[#card.call.options].act)
			end
		end
	end

	if self.ringing then
		self.ringing.left -= dt
		if self.ringing.left <= 0 then
			local slot = self.ringing.slot
			self:_stopRinging() -- missed call
			table.insert(self.missed, { slot = slot, at = os.clock() })
			if #self.missed > 40 then table.remove(self.missed, 1) end
			self:_ringEvent("missed", slot, nil)
		end
	elseif self.trading and self.clock >= self.nextRing then
		-- OCT4 P2: the phone rings at a good moment (an AMBIENT ask of the
		-- EventDirector: no budget). Refused, it tries again in 3 s.
		local ok, d = pcall(function()
			local m = script.Parent:FindFirstChild("EventDirector")
			return if m then (require(m) :: any).get() else nil
		end)
		if ok and d and not d:request("DESK_CALL", 0, { ambient = true }) then
			self.nextRing = self.clock + 3
		else
			self:_ring()
		end
	end
end

function DeskCalls:_ring()
	self.nextRing = self.clock + C.GAP_MIN + self.rng:NextNumber() * (C.GAP_MAX - C.GAP_MIN)
	local n = (self.props and self.props.phoneCount) and self.props:phoneCount() or 0
	if n <= 0 then return end
	local slot = self.rng:NextInteger(1, n)
	-- OFFICE GAMES (2026-10-15): a phone asked for by name (ringSoon), else a
	-- weighted pick when somebody weighs the phones (a jellied one: RING_BIAS)
	local forced = self.forceSlot
	self.forceSlot = nil
	if forced and forced >= 1 and forced <= n then
		slot = forced
	elseif self.slotWeight then
		local weights, total = {}, 0
		for i = 1, n do
			local ok, w = pcall(self.slotWeight, i)
			local wt = if ok and tonumber(w) then math.max(tonumber(w) :: number, 0) else 1
			weights[i] = wt
			total += wt
		end
		if total > 0 then
			local r = self.rng:NextNumber() * total
			for i = 1, n do
				r -= weights[i]
				if r <= 0 then slot = i break end
			end
		end
	end
	self.ringing = { slot = slot, left = C.RING_TIME }
	self.props:setPhoneRinging(slot, true)
	self:_ringEvent("ring", slot, nil)
end

-- OFFICE GAMES (2026-10-15): the hooks THE JELLY needs. All optional.
function DeskCalls:setSlotWeight(fn: ((number) -> number)?)
	self.slotWeight = fn
end

-- fn(kind, slot, player?) with kind "ring" | "answered" | "missed"
function DeskCalls:onRingEvent(fn: (string, number, Player?) -> ())
	table.insert(self.ringListeners, fn)
end

function DeskCalls:_ringEvent(kind: string, slot: number, plr: Player?)
	for _, fn in ipairs(self.ringListeners) do
		local ok, err = pcall(fn, kind, slot, plr)
		if not ok then warn("[DeskCalls] ring listener: " .. tostring(err)) end
	end
end

-- This phone rings next, `seconds` from now (the jelly prank's intern).
function DeskCalls:ringSoon(slot: number, seconds: number)
	self.forceSlot = slot
	self.nextRing = self.clock + math.max(tonumber(seconds) or 0, 0)
end

-- This phone rings now, unless one is already ringing (the dev panel, tests).
function DeskCalls:ringNow(slot: number): boolean
	if self.ringing or not self.props then return false end
	self.forceSlot = slot
	self:_ring()
	return self.ringing ~= nil and self.ringing.slot == slot
end

function DeskCalls:_stopRinging()
	if self.ringing and self.props then
		self.props:setPhoneRinging(self.ringing.slot, false)
	end
	self.ringing = nil
end

-- ── answering ───────────────────────────────────────────────────────────

-- Called by Interactables when a player uses a RINGING phone. Returns true if
-- the press was consumed as an answer (so the phone is not slammed).
function DeskCalls:answer(plr: Player, slot: number): boolean
	if not self.ringing or self.ringing.slot ~= slot then return false end
	if self.open[plr.UserId] then return true end
	self:_stopRinging()
	self:_ringEvent("answered", slot, plr) -- OFFICE GAMES (2026-10-15)

	local call = PhoneCalls.CALLS[self.rng:NextInteger(1, #PhoneCalls.CALLS)]
	local asset = Config.ASSETS[self.rng:NextInteger(1, #Config.ASSETS)]
	local dir = (self.rng:NextNumber() < 0.5) and 1 or -1
	local amount = 0
	if call.kind == "PITCH" then
		amount = self:_money(C.PITCH_STAKE)
	elseif call.kind == "FAVOR" then
		amount = self:_money(C.FAVOR_COST)
	elseif call.kind == "WARNING" then
		amount = self:_money(C.WARNING_COST)
	end
	local vars = {
		ASSET = asset.id, ASSET_NAME = asset.name, DIR = dir > 0 and "UP" or "DOWN",
		-- the caller says your name out loud, so it is the display one
		AMOUNT = Format.money(amount), PLAYER = Names.of(plr),
	}
	local lines = {}
	for _, l in ipairs(call.lines) do table.insert(lines, fill(l, vars)) end
	local caller = call.caller or PhoneCalls.CALLERS[self.rng:NextInteger(1, #PhoneCalls.CALLERS)]

	local id = self.nextId
	self.nextId += 1
	local card = {
		id = id, call = call, asset = asset, dir = dir, amount = amount,
		expires = self.clock + C.CARD_TIME,
	}
	self.open[plr.UserId] = card

	local opts = {}
	for _, o in ipairs(call.options) do table.insert(opts, { label = o.label, act = o.act }) end
	self.callRemote:FireClient(plr, {
		id = id, caller = caller, lines = lines, options = opts, seconds = C.CARD_TIME,
		kind = call.kind,
	})
	return true
end

function DeskCalls:_reply(plr: Player, id: number?, act: string)
	local card = self.open[plr.UserId]
	if not card or card.id ~= id then return end
	local valid = false
	for _, o in ipairs(card.call.options) do
		if o.act == act then valid = true break end
	end
	if not valid then return end
	self.open[plr.UserId] = nil
	self:_resolve(plr, card, act)
end

-- ── outcomes ────────────────────────────────────────────────────────────

function DeskCalls:_resolve(plr: Player, card, act: string)
	local good = self.rng:NextNumber() < C.GOOD_CHANCE
	local kind = card.call.kind
	local who = plr.Name
	local W = string.upper(who)

	if kind == "TIP" then
		if act == "FOLLOW" and Config.HEAT_SOURCES.SUSPICIOUS_WIN then
			self.heat:add("SUSPICIOUS_WIN", who)
		end
		local assetId = card.asset.id
		local move = C.TIP_MOVE * (good and card.dir or -card.dir)
		self:_after(C.TIP_DELAY, function()
			if self.trading and self.shock then self.shock(assetId, move) end
		end)

	elseif kind == "PITCH" then
		if act == "INVEST" then
			local stake = math.min(card.amount, self.bank:balance())
			if stake <= 0 then return end
			self.bank:debit(stake, "phone pitch", who)
			self:_after(C.PITCH_DELAY, function()
				if good then
					local back = math.floor(stake * C.PITCH_RETURN)
					self.bank:credit(back, "phone pitch paid", who)
					self:_announce(true, "THE PITCH PAID OFF", ("%s'S PHONE DEAL RETURNED %s"):format(W, Format.money(back)),
						"The guy on the phone was, somehow, for real.")
				else
					self:_announce(false, "THE PITCH WENT QUIET", ("%s'S %s IS GONE"):format(W, Format.money(stake)),
						"The number is disconnected. The office is a laundromat.")
				end
			end)
		end

	elseif kind == "FAVOR" then
		if act == "PAY" then
			local cost = math.min(card.amount, self.bank:balance())
			if cost > 0 then self.bank:debit(cost, "phone favour", who) end
			self:_after(C.FAVOR_DELAY, function()
				if good and self.fortune then
					self.fortune:triggerSide(true)
				else
					self:_announce(false, "FAVOUR NOT RETURNED", ("%s PAID %s FOR NOTHING"):format(W, Format.money(cost)),
						"He never called back. He was never going to call back.")
				end
			end)
		elseif not good and self.rng:NextNumber() < 0.25 and self.fortune then
			self:_after(C.FAVOR_DELAY, function() self.fortune:triggerSide(false) end)
		end

	elseif kind == "WARNING" then
		if act == "ACT" then
			local cost = math.min(card.amount, self.bank:balance())
			if cost > 0 then self.bank:debit(cost, "lawyer fees", who) end
			if good then
				self.heat:reduce(12, "tipped off", who)
				self:_announce(true, "YOU WERE READY", "THE WARNING WAS REAL — HEAT -12",
					("%s lawyered up in time."):format(who))
			end
		elseif good then
			self.heat:add("SEC_AUDIT", who)
			self:_announce(false, "SHOULD HAVE LISTENED", "THE WARNING WAS REAL",
				("%s ignored it. The SEC did not."):format(who))
		end

	elseif kind == "WILDCARD" then
		if act == "ACCEPT" and self.fortune then
			self.fortune:triggerSide(good)
		end
	end
end

return DeskCalls
