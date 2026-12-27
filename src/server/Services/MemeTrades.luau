--!nonstrict
--[[
	MemeTrades (2026-10-15). Two memes turned into trading mechanics, both
	Fortune rows (Config.FORTUNE_EVENTS, appended in ConfigLate) whose body
	lives here. The rows are `quiet`: Fortune telegraphs them, rolls them
	through the EventDirector (tier, variety, the floor) and hands the land
	to its listeners; this service draws the named announcements, because
	only it knows the numbers. docs/EVENTS_2026-10-15.md.

	  DIAMOND HANDS  (blessing pool, tier 0; only rolls while somebody holds
	                 a position) The group chat has decided: nobody sells for
	                 SECONDS. Liquidations do not count, the market did that.
	                 Nobody closes anything: the firm books BONUS of today's
	                 quota, once, and every holder's hands turn to diamond
	                 (glass, a glint) till the bell. Somebody closes: no bonus,
	                 the floor is told who, and the seller's hands turn to
	                 paper (matte white, a sheet of A4 stuck to each) till the
	                 bell. Solo: the same, alone.
	  BUY THE DIP    (curse pool, tier 1: two-sided) One ticker drops DIP. For
	                 WINDOW s, everyone who goes LONG on it is a buyer; each
	                 buyer makes the bounce likelier (BASE + PER_BUYER each,
	                 + LUCK while the bull / a made shot is lucky, capped at
	                 MAX). Then it bounces BOUNCE, or keeps dipping SLIDE.
	                 The first buyer gets the dip delivered: an intern comes
	                 up in the lift with a silver cloche, sets it on their
	                 desk and lifts it. It is a bag of crisps. It stays there
	                 till the bell. Nobody buys: the intern ate it.

	Announcements: MarketEvent packets in Fortune's shape. Market and money
	beats are pushes (source THE FIRM / THE MARKET: Alerts' phone push through
	HudQueue); the jokes are THE FLOOR (Alerts posts those into the phone's
	MESSAGES with the badge, no pop-up). No new UI, no new remote.

	── WIRED BY MAIN AS ───────────────────────────────────────────────
	    local mt = MemeTrades.new({ trade, bank, round, fortune, setPieces })
	    mt:setShockHandler(function(id, f) market:shock(id, f) end)
	    round:addPhaseListener(function(p, pl) mt:onPhase(p, pl) end)
	    fortune:onEvent(function(pl) mt:onFortune(pl) end)
	    trade:onClosed(function(c) mt:onTradeClosed(c) end)
	    mt:registerDevActions(devPanel); mt:start()
	All inside one guarded pcall in Main: if this fails, the rows still
	telegraph and land as plain (quiet) Fortune beats and nothing else moves.

	Records the tests read: diamondRec / lastDiamond, dipRec / lastDip,
	hands (name -> worn record), sent (every packet), shocks, paid.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Names = require(Shared.Names)
local Remotes = require(Shared.Remotes)
local Format = require(Shared.Format)

local PropMesh: any = (function()
	local ok, mod = pcall(function() return require(Shared:WaitForChild("PropMesh", 5) :: ModuleScript) end)
	return if ok then mod else nil
end)()

local MemeTrades = {}
MemeTrades.__index = MemeTrades

local function MT(): any
	return (Config :: any).MEME_TRADES or {}
end
local function DH(): any
	return MT().DIAMOND_HANDS or {}
end
local function BD(): any
	return MT().BUY_THE_DIP or {}
end
local function num(v: any, d: number): number
	local n = tonumber(v)
	if n == nil then return d end
	return n
end
local function pct(f: number): string
	return ("%d%%"):format(math.floor(math.abs(f) * 100 + 0.5))
end

function MemeTrades.new(deps: any)
	local self = setmetatable({}, MemeTrades)
	self.trade = deps.trade
	self.bank = deps.bank
	self.round = deps.round
	self.fortune = deps.fortune
	self.setPieces = deps.setPieces
	self.rng = (function()
		local ok, r = pcall(function()
			return (require(script.Parent:FindFirstChild("EventDirector") :: any) :: any).seeded("MemeTrades")
		end)
		return if ok and r then r else Random.new()
	end)()
	self.market = Remotes.get("MarketEvent")
	self.trading = false
	self.dayToken = 0
	self.diamondRec = nil
	self.lastDiamond = nil
	self.dipRec = nil
	self.lastDip = nil
	self.hands = {}      -- Player.Name -> { kind, char, saved = {...}, made = {...} }
	self.sent = {}       -- every packet this service sent (tests)
	self.shocks = {}     -- every market move this service asked for
	self.paid = {}       -- every Bank credit this service made
	return self
end

function MemeTrades:setShockHandler(fn: (string, number) -> ())
	self.shockHandler = fn
end

-- ═════════════════════════════════════════════════════════════════════
-- the wire
-- ═════════════════════════════════════════════════════════════════════
local function log(list: { any }, rec: any)
	table.insert(list, rec)
	if #list > 60 then table.remove(list, 1) end
end

-- One announcement, Fortune's shape. `source` picks the phone app: THE FIRM
-- and THE MARKET are pushes, THE FLOOR goes into MESSAGES with the badge.
function MemeTrades:_say(id: string, source: string, label: string, text: string, blurb: string?, tint: string?, who: string?, tier: number?)
	local payload = {
		phase = "land", id = "MEME_" .. id, source = source, label = label,
		text = text, blurb = blurb or "", tint = tint or "warn",
		tier = tier or 0, hold = 4.5, who = who,
	}
	log(self.sent, { at = os.clock(), id = payload.id, source = source, text = text, blurb = payload.blurb })
	self.market:FireAllClients(payload)
end

function MemeTrades:_shock(assetId: string, fraction: number, why: string)
	log(self.shocks, { asset = assetId, fraction = fraction, why = why, at = os.clock() })
	if self.shockHandler then
		local ok, err = pcall(self.shockHandler, assetId, fraction)
		if not ok then warn("[MemeTrades] shock: " .. tostring(err)) end
	end
end

-- A move of exactly `move` on whichever ticker it is: Market:shock multiplies
-- by newsSensitivity, so it is divided back out (TEXT FROM A's W2 rule).
local function sensitivityOf(assetId: string): number
	for _, a in ipairs(Config.ASSETS) do
		if a.id == assetId then return math.max(tonumber((a :: any).newsSensitivity) or 1, 0.05) end
	end
	return 1
end

function MemeTrades:_quota(): number
	return math.max(tonumber(self.round and self.round.quota) or 0, 20_000)
end

-- seconds left in today's trading day (huge on a test's frozen day)
function MemeTrades:_left(): number
	return num(self.round and self.round.timeLeft, math.huge)
end

-- the bell is ringing: a close now is the day's settlement, not a sale
function MemeTrades:_closing(): boolean
	if not self.trading then return true end
	local r = self.round
	if r and r.phase ~= nil and r.phase ~= Config.PHASE.TRADING then return true end
	if self:_left() <= 0.5 then return true end
	local mk = r and r.market
	return mk ~= nil and mk.frozen == true
end

-- ═════════════════════════════════════════════════════════════════════
-- the day
-- ═════════════════════════════════════════════════════════════════════
function MemeTrades:start()
	-- DIAMOND HANDS only rolls when somebody has something to hold, and when
	-- the window fits before the bell (Fortune asks; trigger(id) does not)
	local f = self.fortune
	if f and f.setApplicable then
		f:setApplicable("DIAMOND_HANDS", function()
			return next(self.trade.open) ~= nil and self:_left() >= num(DH().SECONDS, 30) + num(DH().MIN_LEFT, 8)
		end)
		f:setApplicable("BUY_THE_DIP", function()
			return self:_left() >= num(BD().WINDOW, 15) + num(BD().RESOLVE, 5) + num(BD().MIN_LEFT, 6)
		end)
	end
	Players.PlayerRemoving:Connect(function(plr) self.hands[plr.Name] = nil end)
end

function MemeTrades:onPhase(phase: string, _payload: any)
	local trading = phase == Config.PHASE.TRADING
	if trading ~= self.trading then self.dayToken += 1 end
	if self.trading and not trading then
		self:_clearAll("bell")
	end
	self.trading = trading
end

-- Everything off: the hands back, the windows closed. The props on the desk
-- are SetPieces dressing, so its own bell takes them.
function MemeTrades:_clearAll(_why: string)
	if self.diamondRec then self.diamondRec.over = true end
	if self.dipRec then self.dipRec.over = true end
	self.diamondRec = nil
	self.dipRec = nil
	for name in pairs(self.hands) do self:_restoreHands(name) end
end

function MemeTrades:onFortune(payload: any)
	if typeof(payload) ~= "table" or payload.phase ~= "land" then return end
	if payload.id == "FORTUNE_DIAMOND_HANDS" then
		task.spawn(function() self:diamondHands() end)
	elseif payload.id == "FORTUNE_BUY_THE_DIP" then
		task.spawn(function() self:buyTheDip() end)
	end
end

function MemeTrades:onTradeClosed(closed: any)
	local p = closed and closed.position
	if not p then return end
	self:_diamondClosed(closed, p)
	self:_dipClosed(closed, p)
end

-- ═════════════════════════════════════════════════════════════════════
-- HANDS. Paper or diamond, on the character's own hand parts (R15 hands,
-- R6 arms), every value saved and written back at the bell, but only where
-- it is still ours (GRR MONDAYS' white-out may have been there first).
-- ═════════════════════════════════════════════════════════════════════
local HAND_PARTS = { "LeftHand", "RightHand" }
local ARM_PARTS = { "Left Arm", "Right Arm" }

local function handsOf(char: Model?): { BasePart }
	local out = {}
	if not char then return out end
	for _, n in ipairs(HAND_PARTS) do
		local p = char:FindFirstChild(n)
		if p and p:IsA("BasePart") then table.insert(out, p) end
	end
	if #out == 0 then
		for _, n in ipairs(ARM_PARTS) do
			local p = char:FindFirstChild(n)
			if p and p:IsA("BasePart") then table.insert(out, p) end
		end
	end
	return out
end

local function material(name: any, fallback: Enum.Material): Enum.Material
	local ok, m = pcall(function() return (Enum.Material :: any)[tostring(name)] end)
	return if ok and m then m else fallback
end

-- `kind` "paper" | "diamond". Returns true if any hand changed.
function MemeTrades:_wearHands(name: string, kind: string): boolean
	local plr = Players:FindFirstChild(name)
	local char = plr and (plr :: Player).Character
	local parts = handsOf(char)
	if #parts == 0 then return false end
	if self.hands[name] then self:_restoreHands(name) end
	local C = if kind == "diamond" then DH().DIAMOND or {} else DH().PAPER or {}
	local colour = C.COLOUR or (if kind == "diamond" then Color3.fromRGB(190, 236, 255) else Color3.fromRGB(246, 244, 236))
	local mat = material(C.MATERIAL, if kind == "diamond" then Enum.Material.Glass else Enum.Material.SmoothPlastic)
	local rec = { kind = kind, char = char, saved = {}, made = {}, at = os.clock(), token = self.dayToken }
	for _, p in ipairs(parts) do
		local want = {
			Color = colour, Material = mat,
			Transparency = num(C.TRANSPARENCY, 0), Reflectance = num(C.REFLECTANCE, 0),
		}
		local was = { part = p, want = want,
			Color = p.Color, Material = p.Material, Transparency = p.Transparency, Reflectance = p.Reflectance }
		for k, v in pairs(want) do (p :: any)[k] = v end
		table.insert(rec.saved, was)
		if kind == "diamond" and C.SPARKLES ~= false then
			local s = Instance.new("Sparkles")
			s.Name = "BS_DiamondGlint"
			s.SparkleColor = colour
			s.Parent = p
			table.insert(rec.made, s)
		elseif kind == "paper" and PropMesh and C.SHEET then
			-- a sheet of A4 stuck to each hand (SNZ_PaperSheet, the sneeze's
			-- papers); hands stay matte white if the mesh is not in the place
			pcall(function()
				local tpl = PropMesh.template(C.SHEET)
				if not tpl then return end
				local _, size = PropMesh.localBounds(tpl)
				local big = math.max(size.X, size.Y, size.Z, 1e-3)
				local target = math.max(p.Size.X, p.Size.Y, p.Size.Z) * num(C.SHEET_SCALE, 1.5)
				local m = PropMesh.attach(C.SHEET, p, { scale = target / big,
					at = CFrame.Angles(math.rad(num(C.SHEET_TILT, 20)), 0, 0) })
				if m then
					m.Name = "BS_PaperHand"
					table.insert(rec.made, m)
				end
			end)
		end
	end
	self.hands[name] = rec
	return true
end

local function same(a: any, b: any): boolean
	if typeof(a) == "number" and typeof(b) == "number" then return math.abs(a - b) < 1e-3 end
	if typeof(a) == "Color3" and typeof(b) == "Color3" then
		return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B) < 3e-3
	end
	return a == b
end

function MemeTrades:_restoreHands(name: string)
	local rec = self.hands[name]
	self.hands[name] = nil
	if not rec then return end
	for _, inst in ipairs(rec.made) do
		if inst.Parent then inst:Destroy() end
	end
	for _, was in ipairs(rec.saved) do
		local p = was.part
		if p and p.Parent then
			for k, v in pairs(was.want) do
				-- only where it is still ours (properties are float32: compare loosely)
				if same((p :: any)[k], v) then (p :: any)[k] = was[k] end
			end
		end
	end
end

function MemeTrades:handsOf(name: string): string?
	local rec = self.hands[name]
	return rec and rec.kind or nil
end

-- ═════════════════════════════════════════════════════════════════════
-- DIAMOND HANDS
-- ═════════════════════════════════════════════════════════════════════
function MemeTrades:diamondBonus(): number
	return math.floor(self:_quota() * num(DH().BONUS, 0.05) / 100) * 100
end

function MemeTrades:diamondHands(): any?
	if not self.trading then return nil end
	if self.diamondRec and not self.diamondRec.over then return nil end
	local D = DH()
	local secs = num(D.SECONDS, 30)
	-- never into the bell (the settlement's closes are not sales)
	secs = math.min(secs, self:_left() - num(D.MIN_LEFT, 8))
	local holders = {}
	local count = 0
	for _, p in pairs(self.trade.open) do
		if not holders[p.openedBy] then
			holders[p.openedBy] = true
			count += 1
		end
	end
	local rec = {
		token = self.dayToken, at = os.clock(), seconds = secs, holders = holders, holderCount = count,
		sellers = {}, sellerOrder = {}, bonus = self:diamondBonus(), paid = 0, over = false, result = nil,
	}
	self.lastDiamond = rec
	if count == 0 or secs < num(D.MIN_SECONDS, 8) then
		rec.over = true
		rec.result = if count == 0 then "nobody holding" else "too late in the day"
		self:_say("DIAMOND_HANDS_OFF", "THE FLOOR", "DIAMOND HANDS",
			if count == 0 then "THE GROUP CHAT SAID NOBODY SELLS. NOBODY WAS HOLDING ANYTHING."
				else "THE GROUP CHAT SAID NOBODY SELLS. THE BELL GOT THERE FIRST.")
		return rec
	end
	self.diamondRec = rec
	local s = math.floor(secs + 0.5)
	self:_say("DIAMOND_HANDS", "THE FIRM", "DIAMOND HANDS",
		("NOBODY SELLS FOR %d SECONDS"):format(s),
		("Hold everything and the firm books %s. Liquidations do not count."):format(Format.money(rec.bonus)),
		"warn")
	self:_say("DIAMOND_HANDS_CHAT", "THE FLOOR", "THE GROUP CHAT",
		"THE GROUP CHAT HAS BEEN RENAMED DIAMOND HANDS. NOBODY SELLS.")
	task.delay(secs, function()
		if self.diamondRec ~= rec or rec.over or rec.token ~= self.dayToken or not self.trading then return end
		self:_diamondResolve(rec)
	end)
	return rec
end

function MemeTrades:_diamondClosed(closed: any, p: any)
	local rec = self.diamondRec
	if not rec or rec.over or rec.token ~= self.dayToken then return end
	if closed.liquidated then return end        -- the market sold it, not them
	if self:_closing() then return end          -- the bell's settlement
	local who = p.openedBy
	if typeof(who) ~= "string" or rec.sellers[who] then return end
	rec.sellers[who] = true
	table.insert(rec.sellerOrder, who)
	self:_wearHands(who, "paper")
	if #rec.sellerOrder == 1 then
		rec.broken = true
		self:_say("DIAMOND_HANDS_SOLD", "THE FIRM", "PAPER HANDS",
			("%s SOLD"):format(Names.upperForUser(who)),
			"No bonus. Their hands have been replaced with paper.", "down", who)
	else
		self:_say("DIAMOND_HANDS_ALSO", "THE FLOOR", "PAPER HANDS",
			("%s ALSO SOLD. MORE PAPER HAS BEEN ORDERED."):format(Names.upperForUser(who)), nil, "down", who)
	end
end

function MemeTrades:_diamondResolve(rec: any)
	rec.over = true
	if self.diamondRec == rec then self.diamondRec = nil end
	if rec.broken then
		rec.result = "sold"
		self:_say("DIAMOND_HANDS_ARCHIVED", "THE FLOOR", "THE GROUP CHAT",
			("THE GROUP CHAT HAS BEEN ARCHIVED. %d SOLD."):format(#rec.sellerOrder))
		return
	end
	rec.result = "held"
	if rec.bonus > 0 and rec.paid == 0 then
		self.bank:credit(rec.bonus, "meme DIAMOND_HANDS", nil)
		rec.paid = rec.bonus
		log(self.paid, { id = "DIAMOND_HANDS", amount = rec.bonus, at = os.clock() })
	end
	local worn = 0
	for who in pairs(rec.holders) do
		if self:_wearHands(who, "diamond") then worn += 1 end
	end
	rec.worn = worn
	self:_say("DIAMOND_HANDS_PAID", "THE FIRM", "DIAMOND HANDS",
		("NOBODY SOLD. +%s"):format(Format.money(rec.bonus)),
		"Your hands have been upgraded. The group chat is proud of you.", "up")
end

-- ═════════════════════════════════════════════════════════════════════
-- BUY THE DIP
-- ═════════════════════════════════════════════════════════════════════
function MemeTrades:dipChance(buyers: number): number
	local B = BD()
	local c = num(B.BASE_CHANCE, 0.45) + num(B.PER_BUYER, 0.15) * math.max(buyers, 0)
	local f = self.fortune
	if f and f.isLucky and f:isLucky() then c += num(B.LUCK, 0.15) end
	return math.clamp(c, 0, num(B.MAX_CHANCE, 0.85))
end

function MemeTrades:buyTheDip(assetId: string?): any?
	if not self.trading then return nil end
	if self.dipRec and not self.dipRec.over then return nil end
	local B = BD()
	local asset = assetId
	if not asset then
		local list = Config.ASSETS
		asset = list[self.rng:NextInteger(1, #list)].id
	end
	local dip = num(B.DIP, 0.06)
	local window = num(B.WINDOW, 15)
	local rec = {
		token = self.dayToken, at = os.clock(), asset = asset, dip = dip, window = window,
		buyers = {}, buyerOrder = {}, over = false, resolved = false, bounced = nil, chance = nil,
		delivery = nil,
	}
	self.dipRec = rec
	self.lastDip = rec
	self:_shock(asset, -dip / sensitivityOf(asset), "BUY_THE_DIP dip")
	self:_say("BUY_THE_DIP", "THE MARKET", "THE DIP",
		("%s IS DOWN %s. BUY THE DIP"):format(asset, pct(dip)),
		("Go long %s in the next %d s. Every buyer makes a bounce likelier."):format(asset, math.floor(window + 0.5)),
		"down", nil, 1)
	self:_say("BUY_THE_DIP_INTERN", "THE FLOOR", "THE DIP",
		"AN INTERN HAS GONE TO BUY THE DIP. HE SEEMED CONFIDENT.")
	-- the buyers: every new LONG on the ticker inside the window
	task.spawn(function()
		while self.dipRec == rec and not rec.over and os.clock() - rec.at < window do
			for _, p in pairs(self.trade.open) do
				self:_noteBuyer(rec, p)
			end
			task.wait(0.25)
		end
		if self.dipRec ~= rec or rec.over or rec.token ~= self.dayToken then return end
		rec.windowShut = true
		task.wait(num(B.RESOLVE, 5))
		if self.dipRec ~= rec or rec.over or rec.token ~= self.dayToken or not self.trading then return end
		self:_dipResolve(rec)
	end)
	return rec
end

function MemeTrades:_noteBuyer(rec: any, p: any)
	if rec.windowShut or rec.over then return end
	if p.assetId ~= rec.asset or p.side ~= 1 then return end
	if (tonumber(p.openedAt) or 0) < rec.at then return end
	local who = p.openedBy
	if typeof(who) ~= "string" or rec.buyers[who] then return end
	rec.buyers[who] = true
	table.insert(rec.buyerOrder, who)
	if #rec.buyerOrder == 1 then
		task.spawn(function() self:_deliverDip(rec, who) end)
	end
end

-- a long opened and closed between two polls still counts
function MemeTrades:_dipClosed(_closed: any, p: any)
	local rec = self.dipRec
	if rec and not rec.over and rec.token == self.dayToken then self:_noteBuyer(rec, p) end
end

function MemeTrades:_dipResolve(rec: any)
	if rec.resolved then return end
	rec.resolved = true
	rec.over = true
	if self.dipRec == rec then self.dipRec = nil end
	local B = BD()
	local n = #rec.buyerOrder
	rec.chance = self:dipChance(n)
	rec.bounced = self.rng:NextNumber() < rec.chance
	local asset = rec.asset
	if rec.bounced then
		local up = num(B.BOUNCE, 0.06)
		self:_shock(asset, up / sensitivityOf(asset), "BUY_THE_DIP bounce")
		self:_say("BUY_THE_DIP_BOUNCE", "THE MARKET", "THE DIP",
			("THE DIP WAS BOUGHT. %s UP %s"):format(asset, pct(up)),
			if n == 0 then "Nobody bought it. It bounced anyway."
				else ("%d %s. The floor will mention this for a while."):format(n, if n == 1 then "buyer" else "buyers"),
			"up", nil, 1)
	else
		local down = num(B.SLIDE, 0.04)
		self:_shock(asset, -down / sensitivityOf(asset), "BUY_THE_DIP slide")
		self:_say("BUY_THE_DIP_SLIDE", "THE MARKET", "THE DIP",
			("THE DIP KEPT DIPPING. %s DOWN %s"):format(asset, pct(down)),
			"It was not the dip. It was the slope.", "down", nil, 1)
	end
	if n == 0 then
		self:_say("BUY_THE_DIP_EATEN", "THE FLOOR", "THE DIP",
			"NOBODY BOUGHT THE DIP. THE INTERN HAS EATEN IT.")
	end
end

--[[
	The delivery. The first buyer's nearest desk; an intern out of the lift
	with LUN_Cloche (THE LUNCH's silver cloche) over his head; at the desk
	the bag (SNK_ChipsBag) goes down, the cloche over it, and the lid comes
	up. The napkin and cutlery stay with the crisps, a place setting, till
	the bell (SetPieces dressing). Every step checks SetPieces' dressToken,
	so the bell takes all of it.
]]
function MemeTrades:_deliverDip(rec: any, who: string)
	local sp = self.setPieces
	if not sp or not sp._visitor or not sp._desks then return end
	local B = BD()
	local d = { who = who, stage = "start", token = sp.dressToken }
	rec.delivery = d
	local ok, err = pcall(function()
		local token = sp.dressToken
		local alive = function() return sp.dressToken == token and self.trading end
		-- the desk nearest the buyer
		local plr = Players:FindFirstChild(who)
		local char = plr and (plr :: Player).Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local near = if root then (root :: BasePart).Position else Vector3.new(3, 0, 0)
		local best, bestD = nil, math.huge
		for _, dk in ipairs(sp:_desks()) do
			local dd = (Vector3.new(dk.top.Position.X, 0, dk.top.Position.Z) - Vector3.new(near.X, 0, near.Z)).Magnitude
			if dd < bestD then best, bestD = dk, dd end
		end
		if not best then d.stage = "no desk" return end
		d.desk = best.model
		local m = sp:_visitor("INT_Intern", alive, num(B.WALK_SPEED, 12))
		if not m then d.stage = "no intern" return end
		d.intern = m
		local aliveM = function() return alive() and m.Parent ~= nil end
		local group = {}
		local head = m:FindFirstChild("Head") :: BasePart?
		local at = if head then head.CFrame * CFrame.new(0, 1, 0) else m:GetPivot()
		local cloche = sp:_dress(B.CLOCHE or "LUN_Cloche", CFrame.new(at.Position), group)
		local bag = sp:_dress(B.BAG or "SNK_ChipsBag", CFrame.new(at.Position + Vector3.new(0, -50, 0)), group)
		if not bag then d.stage = "no bag" end
		-- the bag at a desk size; the cloche big enough to cover it
		if bag and PropMesh then
			local _, bs = PropMesh.localBounds(bag)
			PropMesh.scale(bag, num(B.BAG_HEIGHT, 0.9) / math.max(bs.Y, 1e-3))
		end
		if cloche and bag then
			local _, cs = cloche:GetBoundingBox()
			local _, bs = bag:GetBoundingBox()
			local need = math.max(bs.X, bs.Z) * 1.3 / math.max(math.min(cs.X, cs.Z) * 0.7, 1e-3)
			local needH = bs.Y * 1.15 / math.max(cs.Y, 1e-3)
			local s = math.max(need, needH, 1)
			if s > 1.01 and PropMesh then PropMesh.scale(cloche, s) end
			d.fit = { bag = bs, cloche = cs, scale = s }
		end
		local carried = cloche or bag
		if carried and sp._carry then sp:_carry(m, carried) end
		d.stage = "walking"
		local top = best.top :: BasePart
		local nav = sp:_nav(1.6)
		local path, stand = sp:_standOff(nav, sp.liftOut, top.Position, { 1.6, 2.2, 2.9, 3.6, 4.4, 5.4 }, 8)
		if not path or not stand then path = { sp.liftOut, top.Position + Vector3.new(0, 0, 3) } end
		if not sp:_walkPath(m, path, aliveM) then return end
		sp:_face(m, top.Position, 0.4)
		if not aliveM() then return end
		-- down it goes: the bag on a clear patch of the desk, facing the buyer
		local function putDown(model: Model)
			for _, p in ipairs(model:GetDescendants()) do
				if p:IsA("WeldConstraint") or p:IsA("Weld") then p:Destroy() end
			end
			for _, p in ipairs(model:GetDescendants()) do
				if p:IsA("BasePart") then p.Anchored = true end
			end
		end
		if carried then putDown(carried) end
		local surface = top.Position.Y + top.Size.Y / 2
		-- 2026-10-15 (Studio verify): the clear patch is found for the cloche,
		-- the bigger footprint (its napkin and cutlery stay till the bell), and
		-- the crisps go under its dome. Found for the bag, the place setting
		-- went under the cash counter on the desk that has one.
		local spot, clear = nil, false
		if cloche then spot, clear = sp:_deskSpot(top, cloche, near) end
		if cloche and spot and clear then
			local function sit(model: Model, x: number, z: number)
				local bcf, bsize = model:GetBoundingBox()
				model:PivotTo(model:GetPivot() + Vector3.new(x - bcf.Position.X, surface - (bcf.Position.Y - bsize.Y / 2), z - bcf.Position.Z))
			end
			cloche:PivotTo(spot)
			local ccf = cloche:GetBoundingBox()
			sit(cloche, ccf.Position.X, ccf.Position.Z)
			local sum, n = Vector3.zero, 0
			for _, p in ipairs(cloche:GetDescendants()) do
				if p:IsA("BasePart") and p.Name:find("Dome") then
					sum += p.Position
					n += 1
				end
			end
			local dome = if n > 0 then sum / n else cloche:GetBoundingBox().Position
			if bag then
				bag:PivotTo(CFrame.new(bag:GetPivot().Position) * spot.Rotation)
				sit(bag, dome.X, dome.Z)
			end
			d.spot = "cloche"
		else
			if bag then
				local cf = sp:_deskSpot(top, bag, near)
				bag:PivotTo(cf)
				local bcf, bsize = bag:GetBoundingBox()
				bag:PivotTo(bag:GetPivot() + Vector3.new(0, surface - (bcf.Position.Y - bsize.Y / 2), 0))
			end
			d.spot = "bag"
		end
		if cloche and d.spot == "bag" then
			local centre = if bag then bag:GetBoundingBox().Position else top.Position
			local ccf, csize = cloche:GetBoundingBox()
			local dy = surface - (ccf.Position.Y - csize.Y / 2)
			cloche:PivotTo(cloche:GetPivot() + Vector3.new(centre.X - ccf.Position.X, dy, centre.Z - ccf.Position.Z))
		end
		d.bag = bag
		d.cloche = cloche
		d.stage = "covered"
		task.wait(num(B.LIFT_DELAY, 1.2))
		if not aliveM() then return end
		-- the lid comes up (the dome and its handle; Parts fallback: all of it)
		if cloche then
			local lid = {}
			for _, p in ipairs(cloche:GetDescendants()) do
				if p:IsA("BasePart") and (p.Name:find("Dome") or p.Name:find("Handle")) then table.insert(lid, p) end
			end
			if #lid == 0 then
				for _, p in ipairs(cloche:GetDescendants()) do
					if p:IsA("BasePart") then table.insert(lid, p) end
				end
			end
			for _, p in ipairs(lid) do
				TweenService:Create(p, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
					{ CFrame = p.CFrame + Vector3.new(0, num(B.LIFT, 1.6), 0) }):Play()
			end
			task.wait(num(B.LID_HOLD, 1.4))
			for _, p in ipairs(lid) do p:Destroy() end
			-- 2026-10-15 (Studio verify): a busy desk has no clear patch the
			-- size of the cloche, and the napkin / cutlery went into the
			-- calculator, the mouse pad or the cash counter. What would stay
			-- inside something goes with the lid.
			local op = OverlapParams.new()
			op.FilterType = Enum.RaycastFilterType.Exclude
			op.FilterDescendantsInstances = if bag then { cloche, bag, top, m } else { cloche, top, m }
			for _, p in ipairs(cloche:GetDescendants()) do
				if p:IsA("BasePart") then
					for _, h in ipairs(workspace:GetPartsInPart(p, op)) do
						if h.Transparency < 0.95 then
							p:Destroy()
							break
						end
					end
				end
			end
		end
		d.stage = "revealed"
		d.revealedAt = os.clock()
		self:_say("BUY_THE_DIP_DELIVERED", "THE FLOOR", "THE DIP",
			("THE DIP HAS BEEN DELIVERED TO %s. IT IS CRISPS."):format(Names.upperForUser(who)), nil, "warn", who)
		sp:_visitorLeave(m, aliveM)
		d.stage = "done"
	end)
	if not ok then
		d.stage = "error"
		warn("[MemeTrades] the dip delivery: " .. tostring(err))
	end
end

-- ═════════════════════════════════════════════════════════════════════
-- the dev panel (Fortune's own rows already list both under EVENTS ·
-- FORTUNE; these two set the stage first)
-- ═════════════════════════════════════════════════════════════════════
function MemeTrades:registerDevActions(dp: any)
	if not dp or not dp._add then return end
	local function add(def)
		def.service = "memeTrades"
		dp:_add(def)
	end
	add({ id = "meme.diamondHands", group = "EVENTS", label = "DIAMOND HANDS", sub = "opens you a small long if you hold nothing, then the row",
		mutates = true, studioOnly = true, needsTrading = true,
		run = function(ctx, plr, _a)
			local svc = ctx.svc
			if svc.trade:countFor(plr.Name) == 0 then
				local pos, why = svc.trade:openPosition(plr.Name, Config.ASSETS[1].id, 1, 1000, 5)
				if not pos then return false, "could not open a position: " .. tostring(why) end
			end
			svc.fortune:trigger("DIAMOND_HANDS")
			return true, "DIAMOND HANDS telegraphed. Do not sell."
		end })
	add({ id = "meme.buyTheDip", group = "EVENTS", label = "BUY THE DIP", sub = "the dip, then go long on it",
		mutates = true, studioOnly = true, needsTrading = true,
		run = function(ctx, _plr, _a)
			ctx.svc.fortune:trigger("BUY_THE_DIP")
			return true, "BUY THE DIP telegraphed. Watch the board."
		end })
end

return MemeTrades
