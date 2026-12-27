-- lune run tools/monetization_check.luau
-- M1 (2026-10-05): Services/Purchases (THE EXECUTIVE PACKAGE's `includes`,
-- Gold Flex's `lends`, receipts for the three moments) and
-- Services/MoneyMoments (the queue) loaded under lune with a fake `game`,
-- a fake Config and fake players. No Roblox, no web, no DataStore.
-- The Studio suite Dev/Tests/Monetization covers the same ground for real.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local task = require("@lune/task")
local roblox = require("@lune/roblox")

local fails = 0
local function eq(a, b, msg)
	if a ~= b then
		fails += 1
		print(("FAIL %s: got %s, want %s"):format(msg, tostring(a), tostring(b)))
	else
		print("ok   " .. msg)
	end
end

-- ── a fake Config: the real rows' shape, the real rules ────────────────
local FIVE = { "PASS_FLOOR_BOSS", "PASS_WARDROBE", "PASS_GOLD_FLEX", "PASS_CHANT", "PASS_LOADOUT" }
local Config = {}
Config.ROBUX = {
	{ id = 101, sku = "PASS_FLOOR_BOSS", kind = "pass", price = 299, name = "Boss", desc = "x" },
	{ id = 0, sku = "PASS_WARDROBE", kind = "pass", price = 199, name = "Wardrobe", desc = "x" },
	{ id = 0, sku = "PASS_GOLD_FLEX", kind = "pass", price = 149, name = "Gold", desc = "x", lends = { "MONEY_GUN" } },
	{ id = 0, sku = "PASS_CHANT", kind = "pass", price = 149, name = "Chant", desc = "x" },
	{ id = 0, sku = "PASS_LOADOUT", kind = "pass", price = 99, name = "Loadout", desc = "x" },
	{ id = 0, sku = "PASS_DESK_MOVES", kind = "pass", price = 99, name = "Desk Moves", desc = "x" },
	{ id = 900, sku = "BUNDLE_EXECUTIVE", kind = "pass", price = 699, name = "Exec", desc = "x", includes = FIVE, showMaxOwned = 1 },
	{ id = 501, sku = "PROD_RAIN", kind = "product", price = 99, name = "Rain", desc = "x" },
	{ id = 502, sku = "PROD_BAND", kind = "product", price = 149, name = "Band", desc = "x" },
	{ id = 503, sku = "PROD_BELL", kind = "product", price = 49, name = "Bell", desc = "x" },
	{ id = 504, sku = "PROD_ROUND", kind = "product", price = 75, name = "Round", desc = "x" },
}
Config.PURCHASES = {
	DELIVERS = {
		PASS_FLOOR_BOSS = true, PASS_WARDROBE = true, PASS_GOLD_FLEX = true, PASS_CHANT = true, PASS_LOADOUT = true,
		PASS_DESK_MOVES = true, BUNDLE_EXECUTIVE = true, PROD_RAIN = true, PROD_BAND = true, PROD_BELL = true, PROD_ROUND = true,
	},
	OWNS_RETRIES = 2, OWNS_BACKOFF = 0, OWNS_FALSE_TTL = 60, PROFILE_WAIT = 1, RECEIPT_CAP = 100, SNACKS = { { id = "A1" } },
}
function Config.robuxDelivers(sku) return type(sku) == "string" and Config.PURCHASES.DELIVERS[sku] == true end
function Config.robuxOnSale(row) return type(row) == "table" and (tonumber(row.id) or 0) > 0 and Config.robuxDelivers(row.sku) end
function Config.robuxBySku(sku)
	for _, r in ipairs(Config.ROBUX) do if r.sku == sku then return r end end
	return nil
end
Config.MONEY_MOMENTS = {
	GAP = 45, BELL_GAP = 8, BELL_GUARD = 15, QUEUE_MAX = 8,
	RAIN = { SECONDS = 20 }, BAND = { SECONDS = 25 }, BELL = {},
	LINES = { RAIN = { kicker = "MAKE IT RAIN", by = "COURTESY OF {name}", text = "t" },
		BAND = { kicker = "THE BAND", by = "HIRED BY {name}", text = "t" },
		BELL = { kicker = "THE BELL", by = "RUNG BY {name}", text = "t" } },
}
Config.FIRST_OFFER = { SKU = "BUNDLE_SIGNING_BONUS", PHASE = "SHOP" }

-- ── a fake game ─────────────────────────────────────────────────────────
local MoneyRules = luau.load(fs.readFile("src/shared/MoneyRules.luau"), { debugName = "MoneyRules" })()
local function marker(name) return { Name = name, __marker = true } end
local shared = setmetatable({}, { __index = function(_, k)
	if k == "WaitForChild" then return function(_, n) return marker(n) end end
	return marker(k)
end })
local function signal() return { Connect = function() return { Disconnect = function() end } end } end
local services = {
	MarketplaceService = { PromptGamePassPurchaseFinished = signal(), PromptProductPurchaseFinished = signal() },
	Players = { GetPlayers = function() return {} end, PlayerAdded = signal(), PlayerRemoving = signal() },
	ReplicatedStorage = { WaitForChild = function(_, n) return shared end },
	RunService = { IsStudio = function() return true end },
}
local fakeGame = { GetService = function(_, n) return services[n] or {} end }
local fakeEnum = { ProductPurchaseDecision = { PurchaseGranted = "GRANTED", NotProcessedYet = "NOT_YET" } }
local function fakeRequire(m)
	if type(m) == "table" and m.__marker then
		if m.Name == "Config" then return Config end
		if m.Name == "MoneyRules" then return MoneyRules end
		if m.Name == "Remotes" then return { get = function() return { FireClient = function() end } end, fn = function() return {} end } end
		return {}
	end
	error("unexpected require " .. tostring(m))
end
local function load(path)
	local env = setmetatable({ game = fakeGame, Enum = fakeEnum, require = fakeRequire, task = task,
		Color3 = roblox.Color3, Vector3 = roblox.Vector3, CFrame = roblox.CFrame,
		script = { Parent = marker("Services") }, workspace = { SetAttribute = function() end } }, { __index = _G })
	return luau.load(fs.readFile(path), { debugName = path, environment = env })()
end
local Purchases = load("src/server/Services/Purchases.luau")
local MoneyMoments = load("src/server/Services/MoneyMoments.luau")

-- ── fakes ────────────────────────────────────────────────────────────
local function fakePlayer(id) return { UserId = id, Name = "P" .. id, DisplayName = "Pee" .. id, Parent = true } end
local function fakeSave()
	local s = { profiles = {}, receipts = {} }
	function s:get(p) return self.profiles[p.UserId] end
	function s:hasReceipt(p, pid) return (self.receipts[p.UserId] or {})[pid] ~= nil end
	function s:recordReceipt(p, pid) self.receipts[p.UserId] = self.receipts[p.UserId] or {}; self.receipts[p.UserId][pid] = true; return true end
	function s:commit() return true end
	return s
end
local function fakeMarket(owned)
	return { UserOwnsGamePassAsync = function(_, _u, passId) return owned[passId] == true end }
end
local now = 0
local function build(owned, players)
	local save = fakeSave()
	local p = Purchases.new({
		save = save, market = fakeMarket(owned or {}),
		players = { GetPlayerByUserId = function(_, id) return players[id] end },
		wait = function(s) now += (s or 0.03) end, clock = function() return now end,
		isStudio = function() return true end,
	})
	return p, save
end

-- ── THE EXECUTIVE PACKAGE ─────────────────────────────────────────────
do
	local a = fakePlayer(1)
	local p = build({ [900] = true }, { [1] = a })
	p:ownedSkus(a)
	for _, s in ipairs(FIVE) do eq(p:ownsPassCached(a, s), true, "the bundle owns " .. s .. " (cached)") end
	eq(p:ownsPass(a, "PASS_CHANT"), true, "ownsPass(PASS_CHANT) through the bundle, while the chant's own id is 0")
	eq(p:ownsPassCached(a, "PASS_DESK_MOVES"), false, "THE DESK MOVES is not in the bundle")
	eq(p:passOwnsCosmetic(a, "MONEY_GUN"), true, "Gold Flex (through the bundle) lends the money gun")
	local delivered = {}
	p:setPassHandler(function() end)
	p:addPassListener(function(_, sku) delivered[sku] = true end)
	p:_deliverPasses(a, "BUNDLE_EXECUTIVE")
	for _, s in ipairs(FIVE) do eq(delivered[s], true, "buying the bundle delivers " .. s) end
	eq(p:_state(a).owned.PASS_WARDROBE, true, "the shop is told the Wardrobe is owned")
end
do
	local b = fakePlayer(2)
	local p = build({}, { [2] = b })
	p:ownedSkus(b)
	eq(p:ownsPassCached(b, "PASS_CHANT"), false, "no bundle, no chant")
	eq(p:passOwnsCosmetic(b, "MONEY_GUN"), false, "no Gold Flex, no lent gun")
	p:devGrantPass(b, "PASS_GOLD_FLEX", true)
	eq(p:passOwnsCosmetic(b, "MONEY_GUN"), true, "a Studio Gold Flex grant lends the gun")
	p:devGrantPass(b, "BUNDLE_EXECUTIVE", true)
	eq(p:ownsPassCached(b, "PASS_FLOOR_BOSS"), true, "a Studio bundle grant owns the Floor Boss")
	p:devGrantPass(b, "BUNDLE_EXECUTIVE", false)
	eq(p:ownsPassCached(b, "PASS_FLOOR_BOSS"), false, "and taking it back un-owns it")
end

-- ── the moments: receipts, delivery, the queue ───────────────────────
do
	local a, b = fakePlayer(11), fakePlayer(12)
	local players = { [11] = a, [12] = b }
	local p, save = build({}, players)
	save.profiles[11] = { settings = {} }
	save.profiles[12] = { settings = {} }
	local t = 0
	local banners, rains, bands, bells = {}, 0, 0, 0
	local round = { timeLeft = 200, isTrading = function() return true end }
	local sp = { band = nil, chimpBand = function(self) bands += 1; self.band = { done = false } end }
	local mm = MoneyMoments.new({
		purchases = p, save = save, round = round, setPieces = sp,
		clock = function() return t end,
		banner = function(x) table.insert(banners, x) end,
		fx = function() end, sound = function() end,
		players = function() return { a, b } end,
	})
	mm._rain = function() rains += 1 end
	mm._ring = function() bells += 1 end
	mm.stand = { Parent = true }
	for sku in pairs(MoneyMoments.KIND_OF_SKU) do
		p:setProductHandler(sku, function(plr) return mm:onProduct(plr, sku) end)
	end
	local function receipt(plr, id, pid) return { PurchaseId = pid, PlayerId = plr.UserId, ProductId = id } end

	eq(p:processReceipt(receipt(a, 501, "R1")), "GRANTED", "a MAKE IT RAIN receipt is granted")
	eq(rains, 1, "the rain started at once (a clear floor)")
	eq(banners[1] and banners[1].by, "COURTESY OF PEE11", "the banner names the buyer by DisplayName")
	eq(p:processReceipt(receipt(a, 501, "R1")), "GRANTED", "the same receipt again is granted…")
	eq(rains, 1, "…and does not rain twice")
	eq(p:processReceipt(receipt(b, 501, "R2")), "GRANTED", "a second rain from another player is granted")
	eq(rains, 1, "but waits: one at a time")
	eq(#mm.queue, 1, "it is queued")
	eq(p:processReceipt(receipt(b, 503, "R3")), "GRANTED", "a bell is granted")
	eq(#mm.queue, 2, "and queued behind the rain")

	t = 20; mm:step()
	eq(rains, 1, "20 s: the first rain is over; the 45 s gap has begun")
	t = 64; mm:step()
	eq(rains, 1, "64 s: still in the gap")
	t = 65; mm:step()
	eq(rains, 2, "65 s: the second rain starts")
	t = 85; mm:step()
	t = 129; mm:step()
	eq(bells, 0, "the bell waits for the second rain's gap")
	t = 130; mm:step()
	eq(bells, 1, "130 s: the bell rings")

	-- the bell guard: nothing starts in the last 15 s (+ its length)
	t = 200; mm:step()
	round.timeLeft = 30
	eq(p:processReceipt(receipt(a, 501, "R4")), "GRANTED", "a rain 30 s before the bell is granted")
	eq(rains, 2, "but does not start 30 s before the bell")
	round.timeLeft = 300
	round.isTrading = function() return false end
	t = 205; mm:step()
	eq(rains, 3, "it starts in the next phase")

	-- the band: SetPieces is the delivery; with none, nothing is taken
	t = 400; mm:step()
	eq(p:processReceipt(receipt(a, 502, "R5")), "GRANTED", "THE BAND is granted")
	eq(bands, 1, "the chimp band was called")
	sp.band.done = true
	local p2 = build({}, players)
	local mm2 = MoneyMoments.new({ purchases = p2, save = save, round = round, setPieces = nil,
		clock = function() return t end, banner = function() end, fx = function() end, sound = function() end })
	p2:setProductHandler("PROD_BAND", function(plr) return mm2:onProduct(plr, "PROD_BAND") end)
	eq(p2:processReceipt(receipt(a, 502, "R6")), "NOT_YET", "no SetPieces: THE BAND is left for later, not taken")
end

print(("\n%d failed"):format(fails))
process.exit(if fails > 0 then 1 else 0)
