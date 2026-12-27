--!nonstrict
--[[
	Mechanics — OCT3 LANE B (2026-10-03). Four things players press buttons
	for, in the spirit of TEXT FROM A: a two-sided gamble, and the bull (once
	rubbed today) nudges the odds your way, because bull = luck.

	  GG FRICKING EZ   close a big win and a SAY IT button appears on your
	                   terminal. Press it and the floor is told
	                   "[NAME] SAID GG FRICKING EZ / Somebody told them not to
	                   say that." Your next position is jinxed for JINX_SECONDS:
	                   at DROP_CHANCE it drops hard (a real market shock against
	                   your side); if it survives, a gold EZ crown sits on your
	                   head for the rest of the day. (A banner event: the joke
	                   IS the announcement.)
	  BOSS FIGHT       when your losses on a position reach CALL_AT of its
	                   collateral, a boss bar slams onto YOUR screen:
	                   MARGIN CALL, HP = the real deficit (what you would have
	                   to post to get back to the maintenance line, MAINT).
	                   The market moving back, closing the position, or
	                   ADD MARGIN (real money from the Bank, into the position,
	                   which really pushes its liquidation further away) all
	                   hit it, with hit numbers. HP 0: "MARGIN CALL HAS BEEN
	                   DEFEATED / It will be back." Liquidation: it wins. No
	                   banner — your screen only.
	  IT'S ME, VERA    a smiley yellow assistant in the corner of every
	                   terminal (an original character). Three tips a day,
	                   each a real position you can FOLLOW: helpful (x5), then
	                   worse (x100), then her face goes wrong and she says her
	                   name. A followed tip is a coin with VERA's luck on it,
	                   played out through a real market shock. No banner.
	  THE CHEST THUMP  the body of the existing HOT_HAND fortune row ("THE
	                   FLOOR IS CHANTING" / "SOMEONE STARTED THE CHEST THUMP"):
	                   the mentor comes up and starts the thump; every player
	                   gets a beat prompt; if FLOOR_SHARE of the floor keeps the
	                   beat, NO_MISS_SECONDS in which a losing close of a
	                   position you already held books at break-even. No
	                   banner of its own: HOT_HAND already has one.
	  PASS_CHANT       the chest thump, the hum, the desk drum and the bell as
	                   emotes (Services/MechanicsEmotes), gated on owning the
	                   pass (or a Studio-only dev grant).

	── WIRED BY MAIN AS ───────────────────────────────────────────────
	    local mech = Mechanics.new({ trade, bank, round, fortune, purchases, setPieces })
	    mech:setShockHandler(function(id, f) market:shock(id, f) end)
	    mech:setOrderGate(function(plr) return orderBlocked(plr) end)
	    mech:setStatePusher(function(plr) pushState(plr) end)
	    round:addPhaseListener(function(p, pl) mech:onPhase(p, pl) end)
	    fortune:onEvent(function(pl) mech:onFortune(pl) end)
	    trade:onClosed(function(c) mech:onTradeClosed(c) end)
	    mech:registerDevActions(devPanel)
	    mech:start()
	All of it inside one guarded pcall: if this module fails, the floor keeps
	its market and every other lane's events.

	── THE NETWORK ────────────────────────────────────────────────────
	One RemoteEvent, ReplicatedStorage.Remotes.MechanicsEvent, created here
	(Remotes.luau is shared and its list is not ours to grow). The client
	only ever ASKS; every answer is decided and validated here.

	── TRADE ──────────────────────────────────────────────────────────
	Two small labelled additions in Trade.luau (OCT3 LANE B): a position's
	`topUp` (margin added on a margin call: counted as collateral for
	liquidation and returned on close) and `mods.noMiss` (the chant's window).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Names = require(Shared.Names)
local Remotes = require(Shared.Remotes)

local E = require(script.Parent:WaitForChild("MechanicsEmotes"))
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

local Mechanics = {}
Mechanics.__index = Mechanics

local function M(): any
	return (Config :: any).MECHANICS or {}
end
local function num(v: any, d: number): number
	local n = tonumber(v)
	if n == nil then return d end
	return n
end
local function now(): number
	return Workspace:GetServerTimeNow()
end
local function sideWord(side: number): string
	return if side == 1 then "LONG" else "SHORT"
end

-- the floor centre SetPieces works from (SetPieces.luau FLOOR_CENTRE)
local FLOOR_CENTRE = Vector3.new(3, 0, 0)

function Mechanics.new(deps: any)
	local self = setmetatable({}, Mechanics)
	self.trade = deps.trade
	self.bank = deps.bank
	self.round = deps.round
	self.fortune = deps.fortune
	self.purchases = deps.purchases
	self.setPieces = deps.setPieces
	self.rng = (function() local ok, r = pcall(function() return (require(script.Parent:FindFirstChild("EventDirector") :: any) :: any).seeded("Mechanics") end) return if ok and r then r else Random.new() end)() -- 2026-10-05: seeded per service, never constant

	local folder = ReplicatedStorage:WaitForChild("Remotes")
	local ev = folder:FindFirstChild("MechanicsEvent")
	if not ev then
		ev = Instance.new("RemoteEvent")
		ev.Name = "MechanicsEvent"
		ev.Parent = folder
	end
	self.remote = ev
	self.market = Remotes.get("MarketEvent")
	self.tradeResult = Remotes.get("TradeResult")

	self.trading = false
	self.dayToken = 0
	self.dayStart = os.clock()
	self.serial = 0

	self.offers = {}      -- name -> { token, net, expires }
	self.ggSaid = {}      -- name -> dayToken it was said on
	self.jinx = {}        -- name -> jinx record
	self.crowns = {}      -- name -> { model, day }
	self.fights = {}      -- name -> fight record
	self.lastFight = {}   -- name -> the last fight's record (tests)
	self.vera = {}        -- name -> vera record
	self.chant = nil      -- the chant in progress
	self.lastChant = nil
	self.emoting = {}     -- name -> emote handle
	self.devChant = {}    -- name -> true: Studio-only grant of the pass
	self.lastAsk = {}     -- name -> clock, the request rate limit

	self.sent = {}        -- every packet (tests read it)
	self.bannerLog = {}
	self.toastLog = {}
	self.shocks = {}      -- every market move this module asked for
	-- every client drives every emoting rig (a Transform does not replicate)
	E.notifyAll = function(packet: any)
		self:_sendAll(packet)
	end
	return self
end

function Mechanics:setShockHandler(fn: (string, number) -> ())
	self.shockHandler = fn
end
function Mechanics:setOrderGate(fn: (Player) -> string?)
	self.orderGate = fn
end
function Mechanics:setStatePusher(fn: (Player?) -> ())
	self.statePusher = fn
end

-- ═════════════════════════════════════════════════════════════════════
-- the wire
-- ═════════════════════════════════════════════════════════════════════
function Mechanics:_log(list: { any }, rec: any)
	table.insert(list, rec)
	if #list > 60 then table.remove(list, 1) end
end

function Mechanics:_send(plr: Player, packet: any)
	packet.at = now()
	self:_log(self.sent, { to = plr.Name, packet = packet, clock = os.clock() })
	if plr.Parent then self.remote:FireClient(plr, packet) end
end

-- B20: every emote drive running now, to one (joining) player
function Mechanics:_sendLiveEmotes(plr: Player): number
	local ok, list = pcall(E.liveFor)
	if not ok or typeof(list) ~= "table" then return 0 end
	for _, packet in ipairs(list) do self:_send(plr, packet) end
	return #list
end

function Mechanics:_sendAll(packet: any)
	for _, p in ipairs(Players:GetPlayers()) do
		self:_send(p, table.clone(packet))
	end
end

-- The house banner (Alerts): "HEADLINE IN CAPS" / "Dry one-line sub."
function Mechanics:_banner(id: string, label: string, text: string, blurb: string, who: string?, tint: string?)
	local payload = {
		phase = "land", id = "MECH_" .. id, label = label, text = text, blurb = blurb,
		tint = tint or "warn", source = "THE FLOOR", tier = 0, hold = 4.5, who = who,
	}
	for _, p in ipairs(Players:GetPlayers()) do
		self.market:FireClient(p, payload)
	end
	self:_log(self.bannerLog, { at = os.clock(), id = payload.id, text = text, blurb = blurb, who = who })
end

function Mechanics:_toast(plr: Player, text: string)
	if plr.Parent then
		self.market:FireClient(plr, { phase = "toast", id = "MECH_TOAST", text = text, hold = 3.6 })
	end
	self:_log(self.toastLog, { at = os.clock(), to = plr.Name, text = text })
end

function Mechanics:_toastAll(text: string)
	for _, p in ipairs(Players:GetPlayers()) do self:_toast(p, text) end
end

function Mechanics:_shock(assetId: string, fraction: number, why: string)
	self:_log(self.shocks, { asset = assetId, fraction = fraction, why = why, at = os.clock() })
	if self.shockHandler then
		local ok, err = pcall(self.shockHandler, assetId, fraction)
		if not ok then warn("[Mechanics] shock: " .. tostring(err)) end
	end
end

function Mechanics:_push(plr: Player?)
	if self.statePusher then pcall(self.statePusher, plr) end
end

-- the bull's luck, or a lucky window (a made basketball shot, Fortune:addLuck)
function Mechanics:_bull(): boolean
	local f = self.fortune
	if f ~= nil and f.isLucky ~= nil then return f:isLucky() == true end
	return f ~= nil and f.bullRubbedToday ~= nil and f:bullRubbedToday() == true
end

function Mechanics:_quota(): number
	return math.max(num(self.round and self.round.quota, 0), 20_000)
end

-- trading, and not inside the bell's forced closes (Round closes everything
-- with timeLeft at 0, BEFORE it announces SETTLEMENT)
function Mechanics:_live(): boolean
	return self.trading and num(self.round and self.round.timeLeft, 1) > 0
end

function Mechanics:_positionsOf(name: string): { any }
	local out = {}
	for _, p in pairs(self.trade.open) do
		if p.openedBy == name then table.insert(out, p) end
	end
	table.sort(out, function(a, b) return a.id < b.id end)
	return out
end

-- ═════════════════════════════════════════════════════════════════════
-- phase, fortune, closes
-- ═════════════════════════════════════════════════════════════════════
function Mechanics:onPhase(phase: string, _payload: any)
	local trading = phase == Config.PHASE.TRADING
	if trading ~= self.trading then
		self.dayToken += 1
	end
	if trading and not self.trading then
		self.dayStart = os.clock()
	end
	if self.trading and not trading then
		self:_clearAll("bell")
	end
	if phase == Config.PHASE.LOBBY or phase == Config.PHASE.COLLAPSE or phase == Config.PHASE.CASHOUT then
		self:_clearAll("run end")
		table.clear(self.vera)
	end
	if phase == Config.PHASE.PREP then
		table.clear(self.vera)
	end
	self.trading = trading
end

function Mechanics:onFortune(payload: any)
	if typeof(payload) ~= "table" then return end
	-- THE CHEST THUMP is the body of HOT_HAND ("THE FLOOR IS CHANTING")
	if payload.id == "FORTUNE_HOT_HAND" and payload.phase == "telegraph" then
		task.spawn(function() self:startChant() end)
	end
end

function Mechanics:onTradeClosed(closed: any)
	local p = closed and closed.position
	if not p then return end
	local who = p.openedBy
	self:_bossOnClosed(who, closed)
	if not self:_live() or closed.liquidated then return end
	self:_ggMaybeOffer(who, closed)
end

-- ═════════════════════════════════════════════════════════════════════
-- GG FRICKING EZ
-- ═════════════════════════════════════════════════════════════════════
function Mechanics:bigWin(): number
	local G = M().GG or {}
	return math.max(num(G.BIG_WIN_MIN, 4000), self:_quota() * num(G.BIG_WIN_QUOTA, 0.08))
end

function Mechanics:_ggMaybeOffer(who: string, closed: any)
	local G = M().GG or {}
	if num(closed.net, 0) < self:bigWin() then return end
	if self.ggSaid[who] == self.dayToken then return end -- once a day
	if self.jinx[who] and self.jinx[who].day == self.dayToken then return end
	local plr = Players:FindFirstChild(who)
	if not plr then return end
	self.serial += 1
	local secs = num(G.OFFER_SECONDS, 9)
	self.offers[who] = { token = self.serial, net = closed.net, expires = os.clock() + secs, day = self.dayToken }
	self:_send(plr, { kind = "gg_offer", token = self.serial, seconds = secs, net = math.floor(closed.net) })
end

function Mechanics:ggSay(plr: Player, token: any): (boolean, string)
	local G = M().GG or {}
	local who = plr.Name
	local o = self.offers[who]
	if not o or o.token ~= token then return false, "no offer" end
	self.offers[who] = nil
	if os.clock() > o.expires + 0.5 or o.day ~= self.dayToken or not self:_live() then
		return false, "too late"
	end
	self.ggSaid[who] = self.dayToken
	local name = Names.upperForUser(who)
	self:_banner("GG", "THE FLOOR", (G.HEADLINE or "%s SAID GG FRICKING EZ"):format(name),
		G.BLURB or "Somebody told them not to say that.", who, "warn")
	-- everyone hears it said (global: everyone gets the banner)
	self.ggSound = sfx("GG_EZ", nil, { exclusive = "GG_EZ" })
	local j = { day = self.dayToken, since = os.clock(), pos = nil, resolved = nil }
	self.jinx[who] = j
	-- already holding something: the newest one is the next position
	local mine = self:_positionsOf(who)
	if #mine > 0 then self:_jinxAttach(who, j, mine[#mine]) end
	return true, "said"
end

function Mechanics:_jinxAttach(who: string, j: any, p: any)
	local G = M().GG or {}
	j.pos = p
	j.asset = p.assetId
	j.side = p.side
	j.startAt = os.clock()
	j.chance = if self:_bull() then num(G.BULL_DROP_CHANCE, 0.5) else num(G.DROP_CHANCE, 0.7)
	if j.force ~= nil then
		j.drop = j.force
	else
		j.drop = self.rng:NextNumber() < j.chance
	end
	j.hitAt = j.startAt + self.rng:NextNumber(num(G.HIT_FROM, 4), num(G.HIT_TO, 14))
	j.endAt = j.startAt + num(G.JINX_SECONDS, 20)
end

function Mechanics:_tickJinx()
	local G = M().GG or {}
	for who, j in pairs(self.jinx) do
		if j.day ~= self.dayToken then
			self.jinx[who] = nil
		elseif j.resolved == nil then
			if not j.pos then
				for _, p in ipairs(self:_positionsOf(who)) do
					if p.openedAt >= j.since - 0.01 then
						self:_jinxAttach(who, j, p)
						break
					end
				end
			end
			if j.pos then
				local t = os.clock()
				if j.drop and t >= j.hitAt then
					j.resolved = "dropped"
					self:_shock(j.asset, -j.side * num(G.DROP_MOVE, 0.035), "gg jinx " .. who)
					local plr = Players:FindFirstChild(who)
					if plr then self:_toast(plr, "THE EZ HAS BEEN NOTED.") end
				elseif not j.drop and t >= j.endAt then
					j.resolved = "held"
					self:crown(who)
					local plr = Players:FindFirstChild(who)
					if plr then self:_toast(plr, "IT HELD. THE CROWN IS YOURS UNTIL THE BELL.") end
				end
			end
		end
	end
end

-- The gold EZ crown, for the rest of the day.
function Mechanics:crown(who: string): Model?
	local plr = Players:FindFirstChild(who)
	local char = plr and plr.Character
	local head = char and char:FindFirstChild("Head")
	self.crowns[who] = self.crowns[who] or { day = self.dayToken }
	self.crowns[who].day = self.dayToken
	if not head or not head:IsA("BasePart") then return nil end
	local old = self.crowns[who].model
	if old then old:Destroy() end
	local m = E.buildCrown(head)
	self.crowns[who].model = m
	return m
end

function Mechanics:_uncrown(who: string)
	local c = self.crowns[who]
	if c and c.model then c.model:Destroy() end
	self.crowns[who] = nil
end

-- ═════════════════════════════════════════════════════════════════════
-- BOSS FIGHT
-- ═════════════════════════════════════════════════════════════════════
--[[
	Real numbers only. For a position:
	    collateral c = margin + topUp
	    loss       L = -unrealised (marked at the exit price, as Trade does)
	It is CALLED when L >= CALL_AT * c, and its deficit — the HP — is what
	you would have to post to bring it back to the maintenance line:
	    hp = max(L / MAINT - c, 0)
	Posting X reduces hp by exactly X (that is why it is the honest number).
	Liquidation is at Config.LIQUIDATION_THRESHOLD of c (0.9 > CALL_AT).
]]
function Mechanics:deficitOf(p: any): (number, number, number)
	local B = M().BOSS or {}
	local c = p.margin + num(p.topUp, 0)
	local loss = -self.trade:unrealised(p)
	local hp = math.max(loss / num(B.MAINT, 0.5) - c, 0)
	return hp, loss, c
end

function Mechanics:_tickBoss()
	local B = M().BOSS or {}
	local callAt = num(B.CALL_AT, 0.6)
	local byWho = {}
	for _, p in pairs(self.trade.open) do
		byWho[p.openedBy] = byWho[p.openedBy] or {}
		table.insert(byWho[p.openedBy], p)
	end
	for who, list in pairs(byWho) do
		local f = self.fights[who]
		for _, p in ipairs(list) do
			if not (f and f.ids[p.id]) then
				local _, loss, c = self:deficitOf(p)
				if loss >= callAt * c then
					if not f then
						f = { ids = {}, hp = 0, maxHp = 0, startHp = 0, hits = {}, state = "on", day = self.dayToken, parts = {} }
						self.fights[who] = f
						self.lastFight[who] = f
						f.new = true
					end
					f.ids[p.id] = true
				end
			end
		end
	end
	for who, f in pairs(self.fights) do
		local hp, parts = 0, {}
		for id in pairs(f.ids) do
			local p = self.trade.open[id]
			if p then
				local h = self:deficitOf(p)
				parts[id] = h
				hp += h
			end
		end
		f.parts = parts
		local plr = Players:FindFirstChild(who)
		if next(parts) == nil then
			-- every called position went without a close we saw: nothing left to fight
			self:_bossEnd(who, "clear")
		elseif f.new then
			f.new = nil
			f.hp, f.maxHp, f.startHp = hp, hp, hp
			if plr then
				self:_send(plr, { kind = "boss", state = "start", hp = math.floor(hp), maxHp = math.floor(hp),
					add = self:addAmount(who) })
			end
		else
			local prev = f.hp
			f.hp = hp
			if hp > f.maxHp then f.maxHp = hp end
			if hp <= 0.5 and next(parts) ~= nil then
				self:_bossEnd(who, "won", math.floor(prev))
			elseif math.abs(hp - prev) >= 1 and plr then
				local hit = if hp < prev then math.floor(prev - hp) else nil
				-- price jitter is not a hit: only a real move back floats a number
				if hit and hit < math.max(25, f.maxHp * 0.03) then hit = nil end
				if hit then table.insert(f.hits, { amount = hit, why = "MARKET" }) end
				self:_send(plr, { kind = "boss", state = "update", hp = math.floor(hp), maxHp = math.floor(f.maxHp),
					hit = hit, why = if hit then "MARKET" else nil, add = self:addAmount(who) })
			end
		end
	end
end

-- What one press of ADD MARGIN posts: a third of the fight's biggest HP,
-- rounded up to $100, never more than the HP left or the Bank.
function Mechanics:addAmount(who: string): number
	local B = M().BOSS or {}
	local f = self.fights[who]
	if not f then return 0 end
	local step = num(B.ROUND_TO, 100)
	local want = math.ceil(f.maxHp * num(B.ADD_SHARE, 0.34) / step) * step
	local left = math.ceil(f.hp / step) * step
	return math.max(math.min(want, left, math.floor(self.bank:balance())), 0)
end

function Mechanics:addMargin(plr: Player): (boolean, string)
	local who = plr.Name
	local f = self.fights[who]
	if not f or f.state ~= "on" then return false, "no margin call" end
	if not self:_live() then return false, "the market is closed" end
	if self.orderGate then
		local blocked = self.orderGate(plr)
		if blocked then
			self:_send(plr, { kind = "boss", state = "refused", text = blocked })
			return false, blocked
		end
	end
	-- the position with the most HP takes it
	local best, bestHp = nil, -1
	for id in pairs(f.ids) do
		local p = self.trade.open[id]
		if p then
			local h = self:deficitOf(p)
			if h > bestHp then best, bestHp = p, h end
		end
	end
	if not best then return false, "nothing open" end
	local amount = self:addAmount(who)
	if amount <= 0 then
		self:_send(plr, { kind = "boss", state = "refused", text = "THE BANK IS EMPTY" })
		return false, "the bank is empty"
	end
	local ok, err = self.bank:debit(amount, ("margin call top-up %s"):format(best.assetId), who)
	if not ok then
		self:_send(plr, { kind = "boss", state = "refused", text = "THE BANK SAID NO" })
		return false, tostring(err)
	end
	best.topUp = num(best.topUp, 0) + amount
	local prev = f.hp
	local hp = 0
	for id in pairs(f.ids) do
		local p = self.trade.open[id]
		if p then hp += (self:deficitOf(p)) end
	end
	f.hp = hp
	local hit = math.floor(math.max(prev - hp, 0))
	table.insert(f.hits, { amount = hit, why = "MARGIN", posted = amount })
	self:_push(plr)
	if hp <= 0.5 then
		self:_bossEnd(who, "won", hit, "MARGIN")
	else
		self:_send(plr, { kind = "boss", state = "update", hp = math.floor(hp), maxHp = math.floor(f.maxHp),
			hit = hit, why = "MARGIN", add = self:addAmount(who) })
	end
	return true, ("posted $%d"):format(amount)
end

function Mechanics:_bossOnClosed(who: string, closed: any)
	local f = self.fights[who]
	local id = closed.position.id
	if not f or not f.ids[id] then return end
	if not self:_live() then return end
	if closed.liquidated then
		self:_bossEnd(who, "lost", 0)
		return
	end
	local part = f.parts[id] or 0
	f.ids[id] = nil
	f.parts[id] = nil
	table.insert(f.hits, { amount = math.floor(part), why = "CLOSED" })
	f.hp = math.max(f.hp - part, 0)
	local plr = Players:FindFirstChild(who)
	if next(f.ids) == nil or f.hp <= 0.5 then
		self:_bossEnd(who, "won", math.floor(part), "CLOSED")
	elseif plr then
		self:_send(plr, { kind = "boss", state = "update", hp = math.floor(f.hp), maxHp = math.floor(f.maxHp),
			hit = math.floor(part), why = "CLOSED", add = self:addAmount(who) })
	end
end

function Mechanics:_bossEnd(who: string, result: string, lastHit: number?, why: string?)
	local f = self.fights[who]
	if not f then return end
	f.state = result
	self.fights[who] = nil
	local B = M().BOSS or {}
	local plr = Players:FindFirstChild(who)
	if not plr then return end
	if result == "won" then
		self:_send(plr, { kind = "boss", state = "won", hp = 0, maxHp = math.floor(f.maxHp),
			hit = lastHit, why = why or "MARKET",
			text = B.WON_TEXT or "MARGIN CALL HAS BEEN DEFEATED", blurb = B.WON_BLURB or "It will be back." })
	elseif result == "lost" then
		self:_send(plr, { kind = "boss", state = "lost", hp = math.floor(f.hp), maxHp = math.floor(f.maxHp),
			text = B.LOST_TEXT or "THE MARGIN CALL TOOK THE POSITION", blurb = B.LOST_BLURB or "It does not get tired." })
	else
		self:_send(plr, { kind = "boss", state = "clear" })
	end
end

-- ═════════════════════════════════════════════════════════════════════
-- IT'S ME, IT'S VERA
-- ═════════════════════════════════════════════════════════════════════
--[[
	OCT6 F1 (the owner's 2026-10-06 playtest: "VERITY always pops up at the
	start of the round"). She greeted every player 15 s into EVERY day and
	came out of the lift at once. Now the EventDirector rolls her once per
	run (RUN_BEATS: VERA_CHANCE, a day in VERA_DAYS, a time in VERA_AT, never
	the first minute). Before that day she does not exist; on it she comes in
	at that time (an ambient ask: not in a bad moment) and says HELLO; her
	first tip waits ARRIVE_LEAD after. On later days there is no greeting of
	its own: she says MORNING with the day's first tip, and no tip comes
	before MIN_TIP_AT. No director (Main's block failed): the old way, but
	never inside the first MIN_TIP_AT seconds.
]]
function Mechanics:_veraRun(): any?
	local ok, plan = pcall(function()
		local m = script.Parent:FindFirstChild("EventDirector")
		local d = if m then (require(m) :: any).get() else nil
		return if d and d.runPlan then d:runPlan() else nil
	end)
	return if ok and type(plan) == "table" then plan else nil
end

function Mechanics:_veraOf(who: string): any
	local v = self.vera[who]
	if not v or v.day ~= self.dayToken then
		local V = M().VERA or {}
		local at = {}
		for i, base in ipairs(V.TIPS_AT or { 60, 140, 215 }) do
			at[i] = base + self.rng:NextNumber(-num(V.JITTER, 8), num(V.JITTER, 8))
		end
		local runDay = num(self.round and self.round.day, 1)
		v = { day = self.dayToken, at = at, nextTip = 1, greeted = false, chatted = false,
			tip = nil, wrong = false, runDay = runDay, said = {} }
		-- OCT6 F1: is she here this run, and does she arrive today?
		local minAt = num(V.MIN_TIP_AT, 0)
		local plan = self:_veraRun()
		if plan == nil then
			v.legacy = true
		elseif plan.vera == nil or runDay < num(plan.vera.day, 1) then
			v.absent = true
		elseif runDay == num(plan.vera.day, 1) then
			v.arriveAt = math.max(num(plan.vera.at, 60), minAt)
			minAt = math.max(minAt, v.arriveAt + num(V.ARRIVE_LEAD, 25))
		end
		local shift = math.max(minAt - (at[1] or minAt), 0)
		for i = 1, #at do at[i] += shift end
		self.vera[who] = v
	end
	return v
end

function Mechanics:_veraSay(plr: Player, text: string, mood: string?, extra: any?)
	local v = self:_veraOf(plr.Name)
	local pk = { kind = "vera", state = "say", text = text, mood = mood or (if v.wrong then "wrong" else "ok") }
	if extra then for k, x in pairs(extra) do pk[k] = x end end
	table.insert(v.said, text)
	self:_send(plr, pk)
end

function Mechanics:_tickVera()
	local V = M().VERA or {}
	local el = os.clock() - self.dayStart
	for _, plr in ipairs(Players:GetPlayers()) do
		local v = self:_veraOf(plr.Name)
		-- the expired tip
		if v.tip and os.clock() > v.tip.expires then
			v.tip = nil
			self:_veraSay(plr, if v.wrong then (V.IGNORED_WRONG or "I'll ask again.") else (V.IGNORED or "Okay."))
		end
		-- OCT6 F1: not installed (yet) this run: nothing from her today
		if v.absent and not v.greeted then continue end
		if not v.greeted then
			if v.arriveAt then
				-- the day she arrives: once, for the whole floor, at a good moment
				if el >= v.arriveAt then
					if self.veraArrived ~= self.dayToken and self:_veraArrives() then
						self.veraArrived = self.dayToken
					end
					if self.veraArrived == self.dayToken then
						v.greeted = true
						self:_veraSay(plr, V.HELLO or "Hi. The firm has installed me. I'm Verity.", "ok")
					end
				end
			elseif v.legacy and el >= math.max(num(V.GREET_AT, 15), num(V.MIN_TIP_AT, 0)) then
				v.greeted = true
				local first = num(self.round and self.round.day, 1) <= 1
				self:_veraSay(plr, if first then (V.HELLO or "Hi. The firm has installed me. I'm Verity.")
					else (V.MORNING or "Good morning. I'm still Verity."), "ok")
			end
		end
		-- the arrival day: nothing of hers before she has come in
		if v.arriveAt and not v.greeted then continue end
		-- the helpful one, between tips, only when it is true
		if not v.chatted and v.nextTip == 2 and not v.tip and el >= num(V.CHATTER_AT, 95) then
			for _, p in ipairs(self:_positionsOf(plr.Name)) do
				if self.trade:unrealised(p) > 0 then
					v.chatted = true
					self:_veraSay(plr, (V.TAKE_PROFIT or "Consider taking profit on %s."):format(p.assetId), "ok")
					break
				end
			end
		end
		local due = v.at[v.nextTip]
		if due and not v.tip and el >= due and self:_veraMayTip() then
			-- OCT6 F1: a later day has no greeting of its own; she says
			-- good morning with the first tip
			if not v.greeted then
				v.greeted = true
				self:_veraSay(plr, V.MORNING or "Good morning. I'm still Verity.", "ok")
			end
			self:veraTip(plr, v.nextTip)
		end
	end
end

--[[
	OCT4 P2: a scheduled tip asks the EventDirector (Services/EventDirector)
	as an AMBIENT start: not in the quiet first/last seconds, not during a
	margin call or a liquidation or another scene, and not right on top of
	an event landing. No budget is spent. Refused, the tip is simply late
	(this tick runs every 0.5 s). The dev panel's veraTip never asks.
]]
-- OCT6 F1: her arrival, an AMBIENT ask (quiet windows, bad moments, not
-- right on top of something landing). VERA_ARRIVES never rests (Config).
function Mechanics:_veraArrives(): boolean
	local ok, d = pcall(function()
		local m = script.Parent:FindFirstChild("EventDirector")
		return if m then (require(m) :: any).get() else nil
	end)
	if not ok or not d then return true end
	return (d:request("VERA_ARRIVES", 0, { ambient = true }))
end

function Mechanics:_veraMayTip(): boolean
	local ok, d = pcall(function()
		local m = script.Parent:FindFirstChild("EventDirector")
		return if m then (require(m) :: any).get() else nil
	end)
	if not ok or not d then return true end
	return (d:request("VERA_TIP", 0, { ambient = true }))
end

--[[
	A tip. Stage 1 helpful, 2 worse, 3 wrong. Rolled at FOLLOW, not here, so
	the bull rubbed in the meantime still counts.
]]
function Mechanics:veraTip(plr: Player, stage: number?): any
	local V = M().VERA or {}
	local v = self:_veraOf(plr.Name)
	local s = math.clamp(math.floor(stage or v.nextTip or 1), 1, 3)
	local S = (V.STAGES or {})[s] or {}
	v.nextTip = math.max(v.nextTip, s + 1)
	local assets = Config.ASSETS
	local a = assets[self.rng:NextInteger(1, #assets)]
	local side = if self.rng:NextNumber() < 0.5 then 1 else -1
	self.serial += 1
	local lev = num(S.LEVERAGE, if s == 1 then 5 else 100)
	local tip = { token = self.serial, stage = s, asset = a.id, side = side, leverage = lev,
		expires = os.clock() + num(V.TIP_SECONDS, 15), followed = false }
	v.tip = tip
	local text = (S.TEXT or "Consider %s %s. x%d."):format(string.lower(sideWord(side)), a.id, lev)
	if s >= 3 then
		v.wrong = true
		-- she says her name first, then the tip
		self:_veraSay(plr, V.NAME_1 or "It's me.", "wrong", { glitch = true })
		task.delay(1.4, function()
			if v.tip == tip and plr.Parent then
				self:_veraSay(plr, V.NAME_2 or "It's Verity.", "wrong", { glitch = true })
			end
		end)
		task.delay(2.8, function()
			if v.tip == tip and plr.Parent then
				self:_send(plr, { kind = "vera", state = "tip", text = text, mood = "wrong", token = tip.token,
					seconds = math.max(tip.expires - os.clock(), 1), asset = a.id, side = side, leverage = lev,
					follow = V.FOLLOW or "FOLLOW", ignore = V.IGNORE or "NO THANKS" })
			end
		end)
	else
		self:_send(plr, { kind = "vera", state = "tip", text = text, mood = if s == 2 then "worse" else "ok",
			token = tip.token, seconds = num(V.TIP_SECONDS, 15), asset = a.id, side = side, leverage = lev,
			follow = V.FOLLOW or "FOLLOW", ignore = V.IGNORE or "NO THANKS" })
	end
	return tip
end

-- The stake and leverage a tip actually opens at: STAKE_FRAC of the Bank
-- on the stake ladder, and the tip's leverage cut to what the margin tiers
-- allow at that stake (the same rule Trade enforces).
function Mechanics:tipOrder(tip: any): (number, number)
	local V = M().VERA or {}
	local bank = self.bank:balance()
	local want = bank * num(V.STAKE_FRAC, 0.05)
	local stake = Config.STAKE_STEPS[1]
	for _, s in ipairs(Config.STAKE_STEPS) do
		if s <= want then stake = s end
	end
	local tierMax = Config.maxLeverageForStake(stake)
	local lev = Config.LEVERAGE_LADDER[1]
	for _, l in ipairs(Config.LEVERAGE_LADDER) do
		if l <= tip.leverage and l <= tierMax then lev = l end
	end
	return stake, lev
end

function Mechanics:veraAnswer(plr: Player, token: any, follow: boolean, force: boolean?): (boolean, string)
	local V = M().VERA or {}
	local v = self:_veraOf(plr.Name)
	local tip = v.tip
	if not tip or tip.token ~= token then return false, "no tip" end
	v.tip = nil
	if os.clock() > tip.expires + 0.5 then return false, "too late" end
	if not follow then
		self:_veraSay(plr, if v.wrong then (V.IGNORED_WRONG or "I'll ask again.") else (V.IGNORED or "Okay."))
		return true, "ignored"
	end
	if not self:_live() then return false, "the market is closed" end
	if self.orderGate then
		local blocked = self.orderGate(plr)
		if blocked then
			self:_veraSay(plr, V.BLOCKED or "The desk will not take it right now.")
			return false, blocked
		end
	end
	local stake, lev = self:tipOrder(tip)
	local pos, err = self.trade:openPosition(plr.Name, tip.asset, tip.side, stake, lev)
	if not pos then
		self:_veraSay(plr, V.REFUSED or "They said no. Not my fault.")
		return false, tostring(err)
	end
	self.tradeResult:FireClient(plr, { kind = "opened", id = pos.id, asset = pos.assetId, side = pos.side,
		margin = pos.margin, leverage = pos.leverage, entry = pos.entry })
	self:_push(nil)
	-- the coin, with VERA's luck on it
	local S = (V.STAGES or {})[tip.stage] or {}
	local p = num(S.RIGHT, 0.5) + (if self:_bull() then num(V.BULL_BONUS, 0.15) else 0)
	tip.chance = p
	if force ~= nil then tip.right = force else tip.right = self.rng:NextNumber() < p end
	tip.followed = true
	tip.position = pos.id
	tip.stake, tip.lev = stake, lev
	v.lastFollowed = tip
	self:_veraSay(plr, if v.wrong then (V.FOLLOWED_WRONG or "Good.") else (V.FOLLOWED or "Okay. Watch."))
	local day = self.dayToken
	task.delay(num(V.DELAY, 6), function()
		if self.dayToken ~= day or not self.trading then return end
		local dir = if tip.right then tip.side else -tip.side
		self:_shock(tip.asset, dir * num(S.MOVE, 0.03), "vera " .. plr.Name)
		tip.landed = true
		tip.moved = dir
		if plr.Parent then
			local lines = if tip.right then (S.RIGHT_LINE or "See.") else (S.WRONG_LINE or "Hm.")
			self:_veraSay(plr, lines)
		end
	end)
	return true, ("followed %s %s x%d $%d"):format(tip.asset, sideWord(tip.side), lev, stake)
end

-- ═════════════════════════════════════════════════════════════════════
-- THE CHEST THUMP
-- ═════════════════════════════════════════════════════════════════════
function Mechanics:startChant(noMentor: boolean?): boolean
	local CH = M().CHANT or {}
	if self.chant and self.chant.state ~= "done" then return false end
	if not self.trading then return false end
	self.serial += 1
	local c = { id = self.serial, day = self.dayToken, state = "mentor", hits = {}, mentor = nil,
		thumpers = {}, startedAt = os.clock() }
	self.chant = c
	self.lastChant = c
	local alive = function() return self.chant == c and self.dayToken == c.day end
	if not noMentor then self:_chantMentor(c, alive) end
	if not alive() then return false end
	-- the beat
	local period = num(CH.PERIOD, 0.62)
	local beats = math.floor(num(CH.BEATS, 8))
	c.period, c.beats = period, beats
	c.t0 = now() + num(CH.LEAD, 2.2)
	c.state = "beats"
	if c.mentor and c.mentor.Parent then
		c.mentorEmote = E.play(c.mentor, "CHEST_THUMP", num(CH.MENTOR_SECONDS, 14), nil, { noLoop = true })
	end
	-- the thump-hum clip, once, from the mentor (or the middle of the floor),
	-- cut to the mentor's thump; the per-beat thud is the emote's own
	c.clip = sfx("CHEST_THUMP", if c.mentor and c.mentor.Parent then c.mentor else FLOOR_CENTRE,
		{ duration = num(CH.MENTOR_SECONDS, 14), exclusive = "CHEST_THUMP" })
	self:_sendAll({ kind = "chant", state = "start", t0 = c.t0, period = period, beats = beats,
		window = num(CH.WINDOW, 0.22), id = c.id, key = "T" })
	local endAt = c.t0 + (beats - 1) * period + num(CH.WINDOW, 0.22) + num(CH.LATENCY, 0.3) + 0.15
	while alive() and now() < endAt do task.wait(0.1) end
	if not alive() then return false end
	self:_chantJudge(c)
	-- the mentor finishes his bar and goes back down
	task.delay(4, function()
		if c.mentorEmote then c.mentorEmote.stop() end
		if c.clip and SoundBank then pcall(SoundBank.stop, c.clip, 0.8) end
		local sp = self.setPieces
		if c.mentor and c.mentor.Parent and sp and sp._visitorLeave then
			pcall(function()
				sp:_visitorLeave(c.mentor, function() return c.mentor.Parent ~= nil and self.dayToken == c.day end)
			end)
		elseif c.mentor and c.mentor.Parent and c.ownMentor then
			c.mentor:Destroy()
		end
	end)
	return true
end

-- The mentor (NPC_Pitchman, the same man as THINGS TO SAY) comes up in the
-- lift to a clear patch of floor. Gives up waiting after MENTOR_WAIT and the
-- beat starts anyway: the floor does not need him to keep time.
function Mechanics:_chantMentor(c: any, alive: () -> boolean)
	local CH = M().CHANT or {}
	local sp = self.setPieces
	if not sp or not sp._visitor then return end
	local done = false
	task.spawn(function()
		local ok, err = pcall(function()
			local token = sp.dressToken
			local spAlive = function() return alive() and sp.dressToken == token end
			local frame = sp._patch and sp:_patch(Vector3.new(4, 0, 4), FLOOR_CENTRE)
			local m = sp:_visitor("NPC_Pitchman", spAlive, 12)
			if not m then return end
			c.mentor = m
			local spot = if frame then frame.Position else FLOOR_CENTRE
			local nav = sp:_nav(1.6)
			local path = sp:_plan(nav, sp.liftOut, spot) or { sp.liftOut, spot }
			sp:_walkPath(m, path, function() return spAlive() and m.Parent ~= nil end)
			if m.Parent then
				local look = if frame then (frame * CFrame.new(0, 0, -4)).Position else FLOOR_CENTRE + Vector3.new(0, 0, -4)
				sp:_face(m, look, 0.4)
			end
		end)
		if not ok then warn("[Mechanics] the mentor: " .. tostring(err)) end
		done = true
	end)
	local deadline = os.clock() + num(CH.MENTOR_WAIT, 12)
	while not done and alive() and os.clock() < deadline do task.wait(0.2) end
end

function Mechanics:chantHit(plr: Player, beat: any, at: number?): boolean
	local CH = M().CHANT or {}
	local c = self.chant
	if not c or c.state ~= "beats" then return false end
	local k = tonumber(beat)
	if not k or k ~= math.floor(k) or k < 1 or k > c.beats then return false end
	local hits = c.hits[plr.Name] or {}
	c.hits[plr.Name] = hits
	if hits[k] then return false end
	-- server time on arrival; the press happened up to LATENCY earlier
	local t = at or now()
	local target = c.t0 + (k - 1) * c.period
	local win = num(CH.WINDOW, 0.22)
	if t < target - win or t > target + win + num(CH.LATENCY, 0.3) then return false end
	hits[k] = true
	-- your character thumps along, for everyone to see
	if not c.thumpers[plr.Name] and not self.emoting[plr.Name] then
		local char = plr.Character
		if char then
			local left = (c.t0 + c.beats * c.period) - now() + 0.4
			c.thumpers[plr.Name] = true
			self.emoting[plr.Name] = E.play(char, "CHEST_THUMP", math.max(left, 1), nil, { noLoop = true })
		end
	end
	return true
end

function Mechanics:_chantJudge(c: any)
	local CH = M().CHANT or {}
	local keep = num(CH.KEEP, 5)
	local total, kept = 0, 0
	local per = {}
	for _, p in ipairs(Players:GetPlayers()) do
		total += 1
		local n = 0
		for _ in pairs(c.hits[p.Name] or {}) do n += 1 end
		per[p.Name] = n
		if n >= keep then kept += 1 end
	end
	c.total, c.kept, c.per = total, kept, per
	c.won = total > 0 and kept / total >= num(CH.FLOOR_SHARE, 0.6)
	c.state = "done"
	if c.won then
		local secs = num(CH.NO_MISS_SECONDS, 10)
		self.trade.mods.noMiss = { untilAt = os.clock() + secs, from = os.clock() }
		c.noMiss = self.trade.mods.noMiss
		self:_toastAll((CH.WON or "THE FLOOR KEPT THE BEAT. NOBODY CAN MISS FOR %d SECONDS."):format(secs))
	else
		self:_toastAll(CH.LOST or "THE FLOOR LOST THE BEAT.")
	end
	for _, p in ipairs(Players:GetPlayers()) do
		self:_send(p, { kind = "chant", state = "result", won = c.won, kept = kept, total = total, id = c.id,
			mine = per[p.Name] or 0, need = keep,
			seconds = if c.won then num(CH.NO_MISS_SECONDS, 10) else 0 })
	end
end

-- ═════════════════════════════════════════════════════════════════════
-- PASS_CHANT: the emotes
-- ═════════════════════════════════════════════════════════════════════
function Mechanics:ownsChant(plr: Player): boolean
	if self.devChant[plr.Name] and RunService:IsStudio() then return true end
	local pu = self.purchases
	if not pu then return false end
	local ok, owns = pcall(function() return pu:ownsPass(plr, "PASS_CHANT") end)
	return ok and owns == true
end

function Mechanics:emote(plr: Player, id: any): (boolean, string)
	local CH = M().CHANT or {}
	if typeof(id) ~= "string" or not E.EMOTES[id] then return false, "no such emote" end
	-- M1 (2026-10-05): each emote asks ITS pass (THE DESK MOVES' four ask
	-- PASS_DESK_MOVES; the chant's four ask PASS_CHANT, as before)
	if not self:ownsEmote(plr, id) then
		self:_sendEmotes(plr)
		return false, "the pass is not owned"
	end
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return false, "no character" end
	local cur = self.emoting[plr.Name]
	if cur and cur.alive then cur.stop() end
	local h = E.play(char, id, num(CH.EMOTE_SECONDS, 5))
	self.emoting[plr.Name] = h
	-- THE CHEST THUMP emote: the thump-hum clip under it, cut to its length
	if h and id == "CHEST_THUMP" then
		h.clip = sfx("CHEST_THUMP", char, { duration = num(CH.EMOTE_SECONDS, 5) })
		local stop = h.stop
		h.stop = function(...)
			if h.clip and SoundBank then pcall(SoundBank.stop, h.clip, 0.3) end
			return stop(...)
		end
	end
	return h ~= nil, if h then "playing " .. id else "could not play"
end

function Mechanics:_emoteList(plr: Player?): { any }
	local out = {}
	if plr == nil then
		for _, id in ipairs(E.ORDER) do
			table.insert(out, { id = id, label = E.EMOTES[id].label })
		end
		return out
	end
	-- M1 (2026-10-05): every emote this player owns, chant first
	local order = (E.ALL or E.ORDER) :: { string }
	for _, id in ipairs(order) do
		local def = E.EMOTES[id]
		if def and self:ownsEmote(plr, id) then
			table.insert(out, { id = id, label = def.label })
		end
	end
	return out
end

-- M1 (2026-10-05): the pass behind an emote (PASS_CHANT unless it says).
function Mechanics:ownsEmote(plr: Player, id: string): boolean
	local def = E.EMOTES[id]
	local pass = if def and typeof(def.pass) == "string" then def.pass else "PASS_CHANT"
	if pass == "PASS_CHANT" then return self:ownsChant(plr) end
	local pu = self.purchases
	if not pu then return false end
	local ok, owns = pcall(function() return pu:ownsPass(plr, pass) end)
	return ok and owns == true
end

-- M1 (2026-10-05): tell this player which emotes the pad should show.
function Mechanics:_sendEmotes(plr: Player)
	local list = self:_emoteList(plr)
	self:_send(plr, { kind = "emotes", owned = #list > 0, list = list })
end

-- Studio only: own the pass without buying it (the dev panel's grant)
function Mechanics:devGrantChant(plr: Player, on: boolean?): (boolean, string)
	if not RunService:IsStudio() then return false, "Studio only" end
	self.devChant[plr.Name] = if on == false then nil else true
	self:_sendEmotes(plr)
	return true, if self.devChant[plr.Name] then "THE CHANT is yours (Studio grant)" else "grant removed"
end

-- ═════════════════════════════════════════════════════════════════════
-- requests
-- ═════════════════════════════════════════════════════════════════════
function Mechanics:handle(plr: Player, req: any): (boolean, string)
	if typeof(req) ~= "table" or typeof(req.kind) ~= "string" then return false, "bad request" end
	local t = os.clock()
	local last = self.lastAsk[plr.Name] or 0
	-- beats come quickly; everything else is a button
	if req.kind ~= "chant_hit" and t - last < 0.25 then return false, "slow down" end
	self.lastAsk[plr.Name] = t
	local k = req.kind
	if k == "hello" then
		self:_sendEmotes(plr)   -- M1 (2026-10-05): per-pass list
		local f = self.fights[plr.Name]
		if f then
			self:_send(plr, { kind = "boss", state = "start", hp = math.floor(f.hp), maxHp = math.floor(f.maxHp),
				add = self:addAmount(plr.Name) })
		end
		return true, "hello"
	elseif k == "gg_say" then
		return self:ggSay(plr, req.token)
	elseif k == "boss_add" then
		return self:addMargin(plr)
	elseif k == "vera_follow" then
		return self:veraAnswer(plr, req.token, true)
	elseif k == "vera_ignore" then
		return self:veraAnswer(plr, req.token, false)
	elseif k == "chant_hit" then
		return self:chantHit(plr, req.beat), "beat"
	elseif k == "emote" then
		return self:emote(plr, req.id)
	end
	return false, "unknown"
end

-- ═════════════════════════════════════════════════════════════════════
-- clean-up: the bell, the run, a respawn, a leave
-- ═════════════════════════════════════════════════════════════════════
function Mechanics:_clearAll(why: string)
	-- playtest W1: the little VERA on the floor goes at the bell
	if self.veraBall then pcall(function() self.veraBall:remove(why) end) end
	for who in pairs(self.offers) do
		local plr = Players:FindFirstChild(who)
		if plr then self:_send(plr, { kind = "gg_gone" }) end
	end
	table.clear(self.offers)
	table.clear(self.jinx)
	for who in pairs(self.crowns) do self:_uncrown(who) end
	for who in pairs(self.fights) do self:_bossEnd(who, "clear") end
	table.clear(self.fights)
	local c = self.chant
	if c then
		c.state = "done"
		if c.mentorEmote then c.mentorEmote.stop() end
		if c.clip and SoundBank then pcall(SoundBank.stop, c.clip, 0.8) end
		if c.mentor and c.mentor.Parent and c.ownMentor then c.mentor:Destroy() end
		self.chant = nil
	end
	if self.trade and self.trade.mods then self.trade.mods.noMiss = nil end
	for who, h in pairs(self.emoting) do
		if h and h.stop then h.stop() end
		self.emoting[who] = nil
	end
	self:_sendAll({ kind = "clear", why = why })
end

function Mechanics:_playerLeaving(plr: Player)
	local who = plr.Name
	self.offers[who] = nil
	self.jinx[who] = nil
	self:_uncrown(who)
	self.fights[who] = nil
	self.vera[who] = nil
	local h = self.emoting[who]
	if h and h.stop then h.stop() end
	self.emoting[who] = nil
	self.devChant[who] = nil
	self.lastAsk[who] = nil
end

function Mechanics:_characterAdded(plr: Player, char: Model)
	local who = plr.Name
	local h = self.emoting[who]
	if h and h.stop then h.stop() end
	self.emoting[who] = nil
	-- the crown is for the day: a respawn gets it back, on the new head
	local c = self.crowns[who]
	if c and c.day == self.dayToken and self.trading then
		task.spawn(function()
			char:WaitForChild("Head", 5)
			if self.crowns[who] == c then self:crown(who) end
		end)
	elseif c then
		self:_uncrown(who)
	end
end

function Mechanics:tick(_dt: number)
	if not self.trading then return end
	local t = os.clock()
	if t - (self._lastBoss or 0) >= num((M().BOSS or {}).TICK, 0.25) then
		self._lastBoss = t
		self:_tickBoss()
	end
	if t - (self._lastSlow or 0) >= 0.5 then
		self._lastSlow = t
		self:_tickJinx()
		self:_tickVera()
		for who, o in pairs(self.offers) do
			if t > o.expires + 0.5 then self.offers[who] = nil end
		end
	end
end

function Mechanics:start()
	if self.started then return end
	self.started = true
	-- S1 (2026-10-05): the shared RemoteGuard rate limit (chant beats included)
	local okG, Guard = pcall(function()
		return require(script.Parent:WaitForChild("RemoteGuard", 5) :: ModuleScript) :: any
	end)
	local function onRequest(plr, req)
		if okG and Guard and not Guard.allow(plr, "MechanicsEvent") then return end
		local ok, err = pcall(function() self:handle(plr, req) end)
		if not ok then warn("[Mechanics] request failed: " .. tostring(err)) end
	end
	if okG and Guard then Guard.expose("MechanicsEvent", onRequest) end -- S1: for RemoteFuzz
	self.remote.OnServerEvent:Connect(onRequest)
	RunService.Heartbeat:Connect(function(dt)
		local ok, err = pcall(function() self:tick(dt) end)
		if not ok then
			-- once a second at most: a broken tick must not flood the log
			if os.clock() - (self._lastWarn or 0) > 1 then
				self._lastWarn = os.clock()
				warn("[Mechanics] tick: " .. tostring(err))
			end
		end
	end)
	local function hook(plr: Player)
		plr.CharacterAdded:Connect(function(char) self:_characterAdded(plr, char) end)
	end
	Players.PlayerAdded:Connect(hook)
	-- B20 (2026-10-04, L2): a joiner sees the emotes already running
	Players.PlayerAdded:Connect(function(plr) self:_sendLiveEmotes(plr) end)
	for _, p in ipairs(Players:GetPlayers()) do hook(p) end
	Players.PlayerRemoving:Connect(function(plr) self:_playerLeaving(plr) end)
	-- playtest W1: VERA actually comes in (Services/MechanicsVera), guarded
	local okBall, errBall = pcall(function()
		local VB = require(script.Parent:WaitForChild("MechanicsVera", 5) :: ModuleScript) :: any
		self.veraBall = VB.new(self)
	end)
	if not okBall then warn("[Mechanics] VERA ball not installed: " .. tostring(errBall)) end
	if self.round and self.round.phase == Config.PHASE.TRADING then
		self.trading = true
		self.dayToken += 1
		self.dayStart = os.clock()
	end
end

function Mechanics:describe(): string
	local fights, crowns, emoting = 0, 0, 0
	for _ in pairs(self.fights) do fights += 1 end
	for _ in pairs(self.crowns) do crowns += 1 end
	for _, h in pairs(self.emoting) do if h and h.alive then emoting += 1 end end
	return ("Mechanics: trading %s, margin calls %d, crowns %d, chant %s, emoting %d, no-miss %s"):format(
		tostring(self.trading), fights, crowns,
		if self.chant then tostring(self.chant.state) else "none", emoting,
		tostring(self.trade.mods.noMiss ~= nil and os.clock() < self.trade.mods.noMiss.untilAt))
end

-- ═════════════════════════════════════════════════════════════════════
-- the dev panel (no new tab: actions in EVENTS, STUNTS and DATA)
-- ═════════════════════════════════════════════════════════════════════
function Mechanics:registerDevActions(dp: any)
	if not dp or not dp._add then return end
	local function add(def)
		def.service = "mechanics"
		dp:_add(def)
	end
	add({ id = "mech.gg", group = "EVENTS", label = "GG FRICKING EZ", sub = "the SAY IT offer, on you",
		mutates = true, studioOnly = true,
		run = function(ctx, plr, _a)
			local m = ctx.svc.mechanics
			if not m:_live() then return false, "Start a trading day first." end
			m.ggSaid[plr.Name] = nil
			m:_ggMaybeOffer(plr.Name, { net = m:bigWin(), position = { openedBy = plr.Name } })
			return true, ("SAY IT is on your screen (a $%d win)."):format(math.floor(m:bigWin()))
		end })
	add({ id = "mech.boss", group = "EVENTS", label = "BOSS FIGHT", sub = "a x5 position put deep in the red, on you",
		mutates = true, studioOnly = true,
		run = function(ctx, plr, _a)
			local m = ctx.svc.mechanics
			return m:devMarginCall(plr)
		end })
	add({ id = "mech.vera", group = "EVENTS", label = "VERITY: NEXT TIP", sub = "helpful, then worse, then wrong",
		mutates = true, studioOnly = true,
		run = function(ctx, plr, _a)
			local m = ctx.svc.mechanics
			local v = m:_veraOf(plr.Name)
			local tip = m:veraTip(plr, math.min(v.nextTip, 3))
			return true, ("VERITY tip %d: %s %s x%d"):format(tip.stage, tip.asset, sideWord(tip.side), tip.leverage)
		end })
	add({ id = "mech.chant", group = "EVENTS", label = "THE CHEST THUMP", sub = "HOT_HAND, with the mentor and the beat",
		mutates = true, studioOnly = true,
		run = function(ctx, _plr, _a)
			local f = ctx.svc.fortune
			if f then f:trigger("HOT_HAND") return true, "HOT_HAND telegraphed; the mentor is on his way." end
			task.spawn(function() ctx.svc.mechanics:startChant() end)
			return true, "chant started"
		end })
	add({ id = "data.devChant", group = "DATA", label = "THE CHANT PASS (FREE)", sub = "Studio grant: the four emotes",
		mutates = false, studioOnly = true,
		run = function(ctx, plr, _a)
			return ctx.svc.mechanics:devGrantChant(plr, true)
		end })
	for _, id in ipairs(E.ORDER) do
		add({ id = "mech.emote." .. id, group = "STUNTS", label = E.EMOTES[id].label, sub = "PASS_CHANT emote, on you",
			mutates = false, studioOnly = true,
			run = function(ctx, plr, _a)
				local m = ctx.svc.mechanics
				m.devChant[plr.Name] = true
				return m:emote(plr, id)
			end })
	end
end

-- Studio: open a x5 long for `plr` and move its entry so it is 70% down —
-- a real position, a real deficit, without waiting for the market.
function Mechanics:devMarginCall(plr: Player): (boolean, string)
	if not RunService:IsStudio() then return false, "Studio only" end
	if not self:_live() then return false, "Start a trading day first." end
	local a = Config.ASSETS[1]
	local pos, err = self.trade:openPosition(plr.Name, a.id, 1, 1000, 5)
	if not pos then return false, tostring(err) end
	local exit = self.trade:_exitPrice(pos)
	pos.entry = exit / (1 - 0.7 / pos.leverage)
	pos.units = (pos.margin * pos.leverage) / pos.entry
	self:_push(nil)
	return true, ("%s x5 $1,000 opened at -70%%: the margin call is on its way"):format(a.id)
end

return Mechanics
