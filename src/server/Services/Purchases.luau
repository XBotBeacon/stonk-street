--!strict
--[[
	Purchases — the one place Robux turns into something.

	Owns, for the whole server:
	  * MarketplaceService.ProcessReceipt (developer products). It can only be
	    set once per game, so nothing else may ever set it.
	  * Gamepass ownership: UserOwnsGamePassAsync, cached per player per
	    session, retried, refreshed on PromptGamePassPurchaseFinished.
	  * The two remotes the shops use: PurchaseQuery (C->S: what do I own,
	    which snack did I press) and PurchaseUpdate (S->one: something you
	    bought just landed, or the prompt closed).

	── WHAT IS ON SALE ────────────────────────────────────────────────
	`Config.robuxOnSale(row)`: a non-zero id in Config.ROBUX AND
	Config.PURCHASES.DELIVERS[sku]. Every id is 0 today, so this whole
	service is inert: no receipt can match a row, no pass is ever asked
	about, and both shops render NOT YET. Pasting a real id in Config.ROBUX
	is the only change needed for a delivering row to go live.

	── THE RECEIPT, AND WHY IT IS IN THIS ORDER ───────────────────────
	Roblox re-delivers a receipt until it is answered PurchaseGranted, and
	may deliver the same one twice at once. So:

	  1. Same PurchaseId already being handled here  -> NotProcessedYet
	  2. Buyer not in this server                    -> NotProcessedYet
	     (Roblox re-delivers when they next join a server)
	  3. Profile not loaded within PROFILE_WAIT      -> NotProcessedYet
	  4. PurchaseId already in profile.receipts      -> commit, then Granted
	     (it was granted before; only the durable write is retried, the
	     grant is NOT repeated)
	  5. Unknown product / not on sale / no handler  -> NotProcessedYet
	  6. Grant. A grant that errors or says false    -> NotProcessedYet
	  7. Record the PurchaseId, write the profile synchronously. Only a
	     successful write answers PurchaseGranted. A failed write leaves the
	     id recorded in memory, so the re-delivery lands in step 4 and
	     retries the write without granting again.

	── WHAT EACH ROW GIVES (exactly what its `desc` says) ─────────────
	  BUNDLE_SIGNING_BONUS  its `contents`, unlocked in profile.cosmetics,
	                        re-checked on every join (Save:grantCosmetics
	                        is idempotent)
	  PROD_SNACK            the snack you pressed, as a Tool in your hand;
	                        click to eat (Interactables:giveSnack)
	  PROD_ROUND            a bottle of sparkling cider (not champagne,
	                        2026-10-07) to everybody on the floor,
	                        and the PA banner naming the buyer
	                        (Interactables:giveRound)
	  PASS_CHANT            the four emotes (Services/Mechanics)
	  PASS_WARDROBE, PASS_GOLD_FLEX, PASS_LOADOUT, PASS_FLOOR_BOSS
	                        built 2026-10-04 (lane L3a): Services/Passes, the
	                        Wardrobe's four Robux suits, Save's loadouts and
	                        nameplate. They ask `ownsPassCached`; nothing about
	                        them is written into the profile's cosmetics.
	  M1 (2026-10-05):
	  PROD_RAIN, PROD_BAND, PROD_BELL   Services/MoneyMoments (queued, one at a time)
	  PASS_DESK_MOVES       four emotes (Mechanics asks this pass for them)
	  BUNDLE_EXECUTIVE      `includes` five passes: owning it IS owning each
	                        of them (ownsPass / ownsPassCached / delivery)
	  `lends` on a pass     an item it lends while owned (Gold Flex: the
	                        money gun), answered by passOwnsCosmetic
	A row is only sold while Config.PURCHASES.DELIVERS says so.

	── WIRED BY MAIN AS ───────────────────────────────────────────────
	    local purchases = Purchases.new({ save = save })
	    purchases:setProductHandler("PROD_ROUND", function(plr, receipt, row) ... return true end)
	    purchases:setPassHandler(function(plr, sku, row) ... end)
	    purchases:start()     -- binds ProcessReceipt, signals and remotes

	Everything it touches comes in through `deps`, so the test suite builds
	one with a fake Save, a fake MarketplaceService and fake rows and never
	calls `start` — no real receipt handler is replaced and no DataStore is
	written by a test.
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local GRANTED = Enum.ProductPurchaseDecision.PurchaseGranted
local NOT_YET = Enum.ProductPurchaseDecision.NotProcessedYet

local P = Config.PURCHASES

local Purchases = {}
Purchases.__index = Purchases

export type Deps = {
	save: any,                 -- hasReceipt / recordReceipt / commit / get
	market: any?,              -- :UserOwnsGamePassAsync(userId, passId)
	players: any?,             -- :GetPlayerByUserId(userId)
	rows: { any }?,            -- defaults to Config.ROBUX
	onSale: ((any) -> boolean)?,
	wait: ((number) -> ())?,
	clock: (() -> number)?,
	isStudio: (() -> boolean)?,
}

function Purchases.new(deps: Deps)
	local self = setmetatable({}, Purchases)
	self.save = deps.save
	self.market = deps.market or MarketplaceService
	self.players = deps.players or Players
	self.rows = deps.rows or Config.ROBUX
	self.onSaleFn = deps.onSale or Config.robuxOnSale
	self.waitFn = deps.wait or task.wait
	self.clock = deps.clock or os.clock

	self.productHandlers = {} :: { [string]: (Player, any, any) -> any }
	self.passHandler = nil :: ((Player, string, any) -> ())?
	self.inFlight = {} :: { [string]: boolean }
	-- userId -> sku -> { owns = bool, at = clock }
	self.passCache = {} :: { [number]: { [string]: any } }
	-- userId -> snack id the player last pressed
	self.snackChoice = {} :: { [number]: string }

	self.stats = { granted = 0, duplicate = 0, deferred = 0 }
	self.started = false

	-- L3a (2026-10-04): Studio-only pass grants (userId -> sku -> true),
	-- in memory and never written anywhere; listeners run after every
	-- delivery (Services/Passes); extra PurchaseQuery actions by name.
	self.devPasses = {} :: { [number]: { [string]: boolean } }
	self.passListeners = {} :: { (Player, string, any) -> () }
	self.queryHandlers = {} :: { [string]: (Player, any) -> any }
	-- injectable for the test suite (a fake Studio)
	self.isStudio = deps.isStudio or function() return RunService:IsStudio() end
	return self
end

-- ─────────────────────────────────────────────────────────────────────
-- rows
-- ─────────────────────────────────────────────────────────────────────
function Purchases:rowBySku(sku: any): any
	for _, r in ipairs(self.rows) do
		if r.sku == sku then return r end
	end
	return nil
end

function Purchases:rowById(kind: string, id: any): any
	local n = tonumber(id) or 0
	if n <= 0 then return nil end
	for _, r in ipairs(self.rows) do
		if r.kind == kind and tonumber(r.id) == n then return r end
	end
	return nil
end

function Purchases:onSale(row: any): boolean
	return row ~= nil and self.onSaleFn(row) == true
end

function Purchases:setProductHandler(sku: string, fn: (Player, any, any) -> any)
	self.productHandlers[sku] = fn
end

function Purchases:setPassHandler(fn: (Player, string, any) -> ())
	self.passHandler = fn
end

-- L3a: more than one thing reacts to a pass landing (the wardrobe, the gun,
-- the corner desk). Run after the handler, every join and every purchase.
function Purchases:addPassListener(fn: (Player, string, any) -> ())
	table.insert(self.passListeners, fn)
end

-- L3a: an extra PurchaseQuery action (`loadout.save`, `plate.set`, ...).
function Purchases:setQueryHandler(action: string, fn: (Player, any) -> any)
	self.queryHandlers[action] = fn
end

function Purchases:_notifyListeners(plr: Player, sku: string, row: any)
	for _, fn in ipairs(self.passListeners) do
		local ok, err = pcall(fn, plr, sku, row)
		if not ok then
			warn(("[Purchases] pass listener %s -> %s errored: %s"):format(tostring(sku), plr.Name, tostring(err)))
		end
	end
end

-- A Studio grant of this pass, if there is one. Never true on a live server.
function Purchases:_devOwns(plr: Player, sku: string): boolean
	local d = self.devPasses[plr.UserId]
	return d ~= nil and d[sku] == true and self.isStudio() == true
end

-- ─────────────────────────────────────────────────────────────────────
-- the receipt
-- ─────────────────────────────────────────────────────────────────────
--[[
	FAULT HUNT 2026-10-11: `cap` overrides PROFILE_WAIT. A RECEIPT keeps the
	short wait (NotProcessedYet is safe: Roblox delivers it again). The JOIN
	delivery of owned passes waits JOIN_PROFILE_WAIT: a load can take far
	longer than 10 s now (Save waits out another server's lock for up to
	LOCK_STALE + 15 s, then retries), and giving up meant the pass's contents
	and its listeners (Services/Passes: the suits, the gold gun, the corner
	desk) were never delivered for the whole session.
]]
local JOIN_PROFILE_WAIT = 180
function Purchases:_waitForProfile(plr: Player, cap: number?): boolean
	local deadline = self.clock() + (cap or tonumber(P.PROFILE_WAIT) or 10)
	while true do
		if not plr.Parent then return false end
		if self.save:get(plr) then return true end
		if self.clock() >= deadline then return false end
		self.waitFn(0.25)
	end
end

function Purchases:processReceipt(receipt: any): Enum.ProductPurchaseDecision
	if typeof(receipt) ~= "table" then return NOT_YET end
	local pid = tostring(receipt.PurchaseId or "")
	if pid == "" then return NOT_YET end

	-- 1. the same receipt, twice at once
	if self.inFlight[pid] then
		self.stats.deferred += 1
		return NOT_YET
	end
	self.inFlight[pid] = true
	local ok, decision = pcall(function()
		return self:_process(receipt, pid)
	end)
	self.inFlight[pid] = nil
	if not ok then
		warn(("[Purchases] receipt %s errored: %s"):format(pid, tostring(decision)))
		self.stats.deferred += 1
		return NOT_YET
	end
	if decision ~= GRANTED then self.stats.deferred += 1 end
	return decision
end

function Purchases:_process(receipt: any, pid: string): Enum.ProductPurchaseDecision
	-- 2. the buyer has to be here
	local plr = self.players:GetPlayerByUserId(tonumber(receipt.PlayerId) or 0)
	if not plr then return NOT_YET end

	-- 3. and their profile has to be loaded
	if not self:_waitForProfile(plr) then return NOT_YET end

	-- 4. granted before: make it durable, never grant again
	if self.save:hasReceipt(plr, pid) then
		if self.save:commit(plr) then
			self.stats.duplicate += 1
			return GRANTED
		end
		return NOT_YET
	end

	-- 5. something we actually sell
	local row = self:rowById("product", receipt.ProductId)
	if not row or not self:onSale(row) then
		warn(("[Purchases] receipt %s for product %s matches nothing on sale — left for later")
			:format(pid, tostring(receipt.ProductId)))
		return NOT_YET
	end
	local handler = self.productHandlers[row.sku]
	if not handler then
		warn(("[Purchases] no handler for %s in this server — left for later"):format(tostring(row.sku)))
		return NOT_YET
	end

	--[[
		S1 (2026-10-05), two guards around the grant:
		  * a profile that can never be written (failed load, handed off to
		    another server) is not granted at all — the receipt waits for a
		    server that can save it;
		  * `applied` remembers every PurchaseId whose EFFECT already ran in
		    this server. If the effect ran but the record or the write then
		    failed (or the player rejoined this server before it landed),
		    the re-delivery skips straight to record + commit instead of
		    handing over a second snack / a second round.
	]]
	if self.save.canCommit and not self.save:canCommit(plr) then
		return NOT_YET
	end
	self.applied = self.applied or {}
	if not self.applied[pid] then
		-- 6. grant
		local okGrant, res = pcall(handler, plr, receipt, row)
		if not okGrant or res == false then
			warn(("[Purchases] grant of %s to %s failed: %s"):format(tostring(row.sku), plr.Name, tostring(res)))
			return NOT_YET
		end
		self.applied[pid] = true
	end

	-- 7. record, then write; only a durable write is a PurchaseGranted
	if not self.save:recordReceipt(plr, pid) then return NOT_YET end
	if not self.save:commit(plr) then return NOT_YET end

	self.stats.granted += 1
	self:_push(plr, { kind = "granted", sku = row.sku, name = row.name })
	print(("[Purchases] %s bought %s (receipt %s)"):format(plr.Name, tostring(row.sku), pid))
	pcall(function() require(script.Parent.Analytics).robux(plr, row.sku, receipt.CurrencySpent or row.price, "product") end) -- S3
	return GRANTED
end

-- ─────────────────────────────────────────────────────────────────────
-- gamepasses
-- ─────────────────────────────────────────────────────────────────────

-- (known, owns). `known` false means every attempt failed: the caller must
-- not cache that as a "no".
function Purchases:_askOwns(userId: number, passId: number): (boolean, boolean)
	local tries = tonumber(P.OWNS_RETRIES) or 3
	for attempt = 1, tries do
		local ok, res = pcall(function()
			return self.market:UserOwnsGamePassAsync(userId, passId)
		end)
		if ok then return true, res == true end
		if attempt < tries then
			self.waitFn((tonumber(P.OWNS_BACKOFF) or 0.6) * attempt)
		end
	end
	return false, false
end

function Purchases:_cacheFor(userId: number): { [string]: any }
	local c = self.passCache[userId]
	if not c then
		c = {}
		self.passCache[userId] = c
	end
	return c
end

--[[
	Does this player own this pass? YIELDS on a cache miss. A "yes" is kept
	for the session (a pass cannot be un-bought mid-session); a "no" is kept
	for OWNS_FALSE_TTL so the shop repainting cannot turn into a web call per
	frame, and is replaced the moment a purchase finishes.
]]
function Purchases:ownsPass(plr: Player, sku: string): boolean
	local row = self:rowBySku(sku)
	if not row or row.kind ~= "pass" then return false end
	if self:_devOwns(plr, sku) then return true end
	-- M1 (2026-10-05): THE EXECUTIVE PACKAGE — owning a bundle that
	-- `includes` this pass is owning this pass
	for _, b in ipairs(self:_bundlesOf(sku)) do
		if self:_ownsDirect(plr, b) then return true end
	end
	return self:_ownsDirect(plr, row)
end

-- M1 (2026-10-05): the bundle rows whose `includes` name this sku.
function Purchases:_bundlesOf(sku: string): { any }
	local out = {}
	for _, r in ipairs(self.rows) do
		if r.kind == "pass" and typeof(r.includes) == "table" and table.find(r.includes, sku) then
			table.insert(out, r)
		end
	end
	return out
end

-- M1 (2026-10-05): ownership of exactly this row (the body ownsPass had).
function Purchases:_ownsDirect(plr: Player, row: any): boolean
	local sku = row.sku
	if self:_devOwns(plr, sku) then return true end
	local passId = tonumber(row.id) or 0
	if passId <= 0 then return false end

	local cache = self:_cacheFor(plr.UserId)
	local hit = cache[sku]
	if hit then
		if hit.owns then return true end
		if self.clock() - hit.at < (tonumber(P.OWNS_FALSE_TTL) or 60) then return false end
	end

	local known, owns = self:_askOwns(plr.UserId, passId)
	if known then
		cache[sku] = { owns = owns, at = self.clock() }
	end
	return owns
end

-- Non-yielding: only what the cache already knows.
function Purchases:ownsPassCached(plr: Player, sku: string): boolean
	if self:_devOwns(plr, sku) then return true end
	local c = self.passCache[plr.UserId]
	local hit = c and c[sku]
	if hit ~= nil and hit.owns == true then return true end
	-- M1 (2026-10-05): or a bundle that includes it
	for _, b in ipairs(self:_bundlesOf(sku)) do
		if self:_devOwns(plr, b.sku) then return true end
		local bh = c and c[b.sku]
		if bh ~= nil and bh.owns == true then return true end
	end
	return false
end

-- Every pass row with a real id, asked (yields). sku -> true.
function Purchases:ownedSkus(plr: Player): { [string]: boolean }
	local out = {}
	for _, r in ipairs(self.rows) do
		if r.kind == "pass" and (tonumber(r.id) or 0) > 0 then
			if self:ownsPass(plr, r.sku) then out[r.sku] = true end
		end
	end
	return out
end

-- The cosmetics a pass puts in your profile: its `contents`.
function Purchases:passCosmetics(sku: string): { string }
	local row = self:rowBySku(sku)
	if row and typeof(row.contents) == "table" then return row.contents end
	return {}
end

--[[
	The §4 ownership check's Robux half: does a pass this player owns (as far
	as the cache knows) include this cosmetic? Non-yielding, because it is
	asked from inside Interactables when a character spawns.
]]
function Purchases:passOwnsCosmetic(plr: Player, cosmeticId: string): boolean
	-- L3a: a Robux-tier item (Config.PASS_COSMETICS) names its pass
	local passItem = (Config :: any).passCosmetic and (Config :: any).passCosmetic(cosmeticId)
	if passItem and typeof(passItem.pass) == "string" then
		return self:ownsPassCached(plr, passItem.pass)
	end
	for _, r in ipairs(self.rows) do
		if r.kind == "pass" and typeof(r.contents) == "table" and self:ownsPassCached(plr, r.sku) then
			for _, id in ipairs(r.contents) do
				if id == cosmeticId then return true end
			end
		end
		-- M1 (2026-10-05): a pass that LENDS an item (Gold Flex lends the
		-- money gun) while it is owned. Never written into the profile.
		if r.kind == "pass" and typeof(r.lends) == "table" and table.find(r.lends, cosmeticId)
			and self:ownsPassCached(plr, r.sku)
		then
			return true
		end
	end
	return false
end

-- M1 (2026-10-05): is this pass owned through an on-sale bundle that
-- includes it (so it delivers even while its own id is 0)?
function Purchases:_viaBundle(plr: Player, sku: string): boolean
	for _, b in ipairs(self:_bundlesOf(sku)) do
		if self:onSale(b) and self:ownsPassCached(plr, b.sku) then return true end
	end
	return false
end

-- Run the pass handler for every owned, delivering pass. Idempotent by
-- contract: it runs on every join and after every purchase.
function Purchases:_deliverPasses(plr: Player, only: string?)
	if not self.passHandler then return end
	-- M1 (2026-10-05): a bundle delivers the passes it includes as well
	local onlySet: { [string]: boolean }? = nil
	if only ~= nil then
		onlySet = { [only] = true }
		local ob = self:rowBySku(only)
		if ob and typeof(ob.includes) == "table" then
			for _, s in ipairs(ob.includes) do (onlySet :: any)[s] = true end
		end
	end
	for _, r in ipairs(self.rows) do
		if r.kind == "pass" and (onlySet == nil or (onlySet :: any)[r.sku] == true)
			and (self:onSale(r) or (self:_viaBundle(plr, r.sku) and Config.robuxDelivers(r.sku)))
			and self:ownsPassCached(plr, r.sku)
		then
			local ok, err = pcall(self.passHandler :: any, plr, r.sku, r)
			if not ok then
				warn(("[Purchases] pass delivery %s -> %s errored: %s"):format(tostring(r.sku), plr.Name, tostring(err)))
			end
			self:_notifyListeners(plr, r.sku, r)
		end
	end
end

function Purchases:_onPassPurchaseFinished(plr: Player, passId: number, purchased: boolean)
	local row = self:rowById("pass", passId)
	if not row then return end
	if purchased then
		self:_cacheFor(plr.UserId)[row.sku] = { owns = true, at = self.clock() }
		pcall(function() require(script.Parent.Analytics).robux(plr, row.sku, row.price, "pass") end) -- S3
		if self:_waitForProfile(plr) then
			self:_deliverPasses(plr, row.sku)
		end
		self:_push(plr, { kind = "granted", sku = row.sku, name = row.name })
	else
		self:_push(plr, { kind = "closed", sku = row.sku })
	end
end

function Purchases:_onPlayerAdded(plr: Player)
	-- nothing to ask while no pass has an id
	local any = false
	for _, r in ipairs(self.rows) do
		if r.kind == "pass" and (tonumber(r.id) or 0) > 0 then any = true break end
	end
	if not any then return end
	self:ownedSkus(plr)
	pcall(function() require(script.Parent.Analytics).passesAtJoin(plr, self:ownedSkus(plr)) end) -- S3 (second call: cache hits)
	if self:_waitForProfile(plr, JOIN_PROFILE_WAIT) then -- FAULT HUNT 2026-10-11
		self:_deliverPasses(plr, nil)
	end
	self:_push(plr, { kind = "owned" })
end

-- ─────────────────────────────────────────────────────────────────────
-- the snack choice
-- ─────────────────────────────────────────────────────────────────────
function Purchases:setSnackChoice(plr: Player, id: any): boolean
	if typeof(id) ~= "string" then return false end
	for _, s in ipairs(P.SNACKS) do
		if s.id == id then
			self.snackChoice[plr.UserId] = id
			return true
		end
	end
	return false
end

-- The snack this player last pressed, or the first button if they never did.
function Purchases:snackFor(plr: Player): any
	local want = self.snackChoice[plr.UserId]
	for _, s in ipairs(P.SNACKS) do
		if s.id == want then return s end
	end
	return P.SNACKS[1]
end

-- ─────────────────────────────────────────────────────────────────────
-- client traffic
-- ─────────────────────────────────────────────────────────────────────
function Purchases:_state(plr: Player): any
	local owned = {}
	for _, r in ipairs(self.rows) do
		if r.kind == "pass" and self:ownsPassCached(plr, r.sku) then owned[r.sku] = true end
	end
	return { owned = owned }
end

function Purchases:_push(plr: Player, payload: any)
	if not self.update or not plr.Parent then return end
	local st = self:_state(plr)
	payload.owned = st.owned
	self.update:FireClient(plr, payload)
end

function Purchases:handleQuery(plr: Player, req: any): any
	if typeof(req) ~= "table" then return { ok = false } end
	if req.action == "owned" then
		self:ownedSkus(plr)
		local st = self:_state(plr)
		return { ok = true, owned = st.owned }
	elseif req.action == "snack" then
		return { ok = self:setSnackChoice(plr, req.id) }
	end
	local extra = typeof(req.action) == "string" and self.queryHandlers[req.action] or nil
	if extra then
		return extra(plr, req)
	end
	return { ok = false }
end

function Purchases:start()
	if self.started then return end
	self.started = true

	MarketplaceService.ProcessReceipt = function(receipt)
		return self:processReceipt(receipt)
	end

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(plr, passId, purchased)
		task.spawn(function()
			self:_onPassPurchaseFinished(plr, passId, purchased == true)
		end)
	end)

	-- Products are GRANTED in ProcessReceipt and only there. This is just so
	-- the shop can stop saying "opening the prompt" when it is dismissed.
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId, productId, purchased)
		if purchased then return end
		local plr = Players:GetPlayerByUserId(userId)
		local row = self:rowById("product", productId)
		if plr and row then self:_push(plr, { kind = "closed", sku = row.sku }) end
	end)

	self.update = Remotes.get("PurchaseUpdate")
	-- S1 (2026-10-05): rate limited through the shared RemoteGuard
	local okG, Guard = pcall(function()
		return require(script.Parent:WaitForChild("RemoteGuard", 5) :: ModuleScript) :: any
	end)
	local function onQuery(plr, req)
		if okG and Guard and not Guard.allow(plr, "PurchaseQuery") then return { ok = false } end
		local ok, res = pcall(function() return self:handleQuery(plr, req) end)
		return if ok then res else { ok = false }
	end
	if okG and Guard then Guard.expose("PurchaseQuery", onQuery) end -- S1: for RemoteFuzz
	Remotes.fn("PurchaseQuery").OnServerInvoke = onQuery

	Players.PlayerAdded:Connect(function(plr)
		self:_onPlayerAdded(plr)
	end)
	for _, plr in ipairs(Players:GetPlayers()) do
		task.spawn(function() self:_onPlayerAdded(plr) end)
	end
	Players.PlayerRemoving:Connect(function(plr)
		self.passCache[plr.UserId] = nil
		self.snackChoice[plr.UserId] = nil
		self.devPasses[plr.UserId] = nil
	end)
end

--[[
	STUDIO ONLY. Run a product's grant on yourself without a receipt — to see
	the round or the snack land without buying anything. No receipt is
	recorded and nothing is written.
]]
function Purchases:devGrant(plr: Player, sku: any): (boolean, string)
	if not RunService:IsStudio() then return false, "devGrant is Studio-only" end
	local row = self:rowBySku(sku)
	if not row or row.kind ~= "product" then return false, "No such product" end
	local handler = self.productHandlers[row.sku]
	if not handler then return false, "No handler in this server for " .. tostring(row.sku) end
	local ok, res = pcall(handler, plr, { PurchaseId = "dev", PlayerId = plr.UserId, ProductId = 0 }, row)
	if not ok or res == false then return false, "Grant failed: " .. tostring(res) end
	return true, ("Granted %s to yourself (no receipt, no charge)"):format(tostring(row.name))
end

--[[
	STUDIO ONLY (L3a). Own a pass without buying it, for this session: the
	same switch Mechanics' devChant is for THE CHANT, but for every pass and
	inside the ownership API, so everything that asks Purchases (the wardrobe,
	the gun, the corner desk, the loadouts, the shop's OWNED) sees it. Kept
	in memory only; nothing is written to the profile. `on == false` takes
	it back. Runs the listeners (not the bundle's handler: a dev grant must
	never unlock Cash items into a real profile) and tells the client.
]]
function Purchases:devGrantPass(plr: Player, sku: any, on: boolean?): (boolean, string)
	if not self.isStudio() then return false, "devGrantPass is Studio-only" end
	local row = self:rowBySku(sku)
	if not row or row.kind ~= "pass" then return false, "No such pass" end
	if row.contents then return false, "A bundle unlocks Cash items into the profile; it has no Studio grant" end
	local d = self.devPasses[plr.UserId] or {}
	self.devPasses[plr.UserId] = d
	d[row.sku] = if on == false then nil else true
	self:_notifyListeners(plr, row.sku, row)
	-- M1 (2026-10-05): THE EXECUTIVE PACKAGE re-states the five it includes
	if typeof(row.includes) == "table" then
		for _, s in ipairs(row.includes) do
			local inc = self:rowBySku(s)
			if inc then self:_notifyListeners(plr, inc.sku, inc) end
		end
	end
	self:_push(plr, { kind = if on == false then "owned" else "granted", sku = row.sku, name = row.name })
	return true, if on == false then (("%s taken back"):format(tostring(row.name)))
		else (("%s is yours for this session (Studio grant, nothing saved)"):format(tostring(row.name)))
end

function Purchases:describe(): string
	local live, waiting = {}, {}
	for _, r in ipairs(self.rows) do
		if self:onSale(r) then
			table.insert(live, r.sku)
		elseif Config.robuxDelivers(r.sku) then
			table.insert(waiting, r.sku)
		end
	end
	return ("Purchases: on sale [%s] · delivers but no id [%s] · receipts granted %d, duplicate %d, deferred %d"):format(
		table.concat(live, ", "), table.concat(waiting, ", "),
		self.stats.granted, self.stats.duplicate, self.stats.deferred)
end

return Purchases
