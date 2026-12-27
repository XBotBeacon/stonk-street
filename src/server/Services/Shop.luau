--!strict
--[[
	Shop — where the shared Bank turns into Heat, and into arguments.

	WIRED BY MAIN AS:
	    local Shop = require(Services.Shop)
	    local shop = Shop.new(bank, heat)

	    -- Insider Tip reads the post News has already decided on:
	    shop:setPeekProvider(function() return news:peekNext() end)

	    -- Pump kit / spoofing bot / boiler room ride the Events pipeline so the
	    -- whole party sees the candle move and can ask who paid for it:
	    shop:setManipulator(function(assetId, fraction, duration, recover, label)
	        return events:manipulate(assetId, fraction, duration, recover, label)
	    end)

	    round:addPhaseListener(function(phase, payload) shop:onPhase(phase, payload) end)

	    -- remotes (Shop validates everything itself; pass the Player, not a name):
	    Remotes.fn("ShopPurchase").OnServerInvoke = function(plr, req)
	        return shop:handlePurchase(plr, req)
	    end
	    Remotes.get("ShopRequest").OnServerEvent:Connect(function(plr, req)
	        shop:handleRequest(plr, req)
	    end)

	    -- and after Shop exists, close the loop the other way:
	    heat:setInventoryProvider(function(itemId) return shop:has(itemId) end)

	    Shop needs no tick.

	WHY THIS MODULE EXISTS

	The shop is the second half of the quota. Bank pays for items and Bank is
	what the quota measures, so every purchase is a straight subtraction from
	tomorrow's score — an Insider Tip on day 6 is either the only way you hit the
	number or the exact reason you missed it. That tension only works if the
	money is genuinely the same money, so there is no separate shop currency
	anywhere in here.

	Three things this file is strict about:

	  * PURCHASES ARE PARTY-VISIBLE. Every buy fires ShopUpdate to everyone, with
	    a name attached (DESIGN.md Q-B). Not telling the room would make Heat feel
	    like weather; telling the room makes it a conversation, and the
	    conversation is the product.

	  * INVENTORY IS SHARED, LIKE THE BANK. One party, one set of items. A
	    consumable bought by one player can be spent by another, which is both
	    simpler and funnier.

	  * POLICY IS NOT NEGOTIABLE (DESIGN.md 10a). Bank is never purchasable and
	    never cashable out; there is no code path here that credits Bank. Nothing
	    sold here is randomised — every item is bought by name at a fixed price.
	    Cosmetics are NOT sold here at all: they cost persistent Cash and belong
	    to Save (Lane B). Config.COSMETICS is deliberately never read by this
	    file.

	Copy is deadpan (docs/DESIGN_SYSTEM.md 8). The refusal reads
	"Insufficient funds: need 45,000, have 12,400", not an apology.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

-- TODO(config): Config.SHOP_EFFECTS — the shape of each manipulation item's
-- market move. These are the numbers that decide whether a 45k pump kit is
-- worth 22 Heat, so they want to live next to the prices they are judged
-- against.
--   magnitude: total fraction moved · duration: seconds to move it
--   recover:   fraction of the move retraced afterwards (>1 means it ends
--              lower than it started, which is the "dump" half)
local EFFECTS = {
	PUMP_KIT    = { magnitude = 0.090, duration = 10, recover = 1.60, label = "PUMP DETECTED" },
	SPOOF_BOT   = { magnitude = 0.030, duration = 30, recover = 0.00, label = "ORDER BOOK PRESSURE" },
	BOILER_ROOM = { magnitude = 0.060, duration = 20, recover = 0.55, label = "RETAIL INFLOW" },
}

local Shop = {}
Shop.__index = Shop

function Shop.new(bank, heat)
	local self = setmetatable({}, Shop)
	self.bank = bank
	self.heat = heat
	self.updateEvent = Remotes.get("ShopUpdate")

	self.phase = Config.PHASE.LOBBY
	self.inventory = {} :: { [string]: any }

	self._peek = nil :: (() -> any)?
	self._manipulate = nil :: ((string, number, number, number?, string?) -> (boolean, string?))?

	return self
end

function Shop:setPeekProvider(fn: () -> any)
	self._peek = fn
end

function Shop:setManipulator(fn: (string, number, number, number?, string?) -> (boolean, string?))
	self._manipulate = fn
end

-- ── catalogue ──────────────────────────────────────────────────────

function Shop:_item(itemId: string): any?
	for _, item in ipairs(Config.SHOP_ITEMS) do
		if item.id == itemId then return item end
	end
	return nil
end

local function assetExists(assetId: string): boolean
	for _, a in ipairs(Config.ASSETS) do
		if a.id == assetId then return true end
	end
	return false
end

-- ── inventory ──────────────────────────────────────────────────────

function Shop:has(itemId: string): boolean
	local owned = self.inventory[itemId]
	if not owned then return false end
	if owned.consumable then return owned.uses > 0 end
	return true
end

function Shop:usesLeft(itemId: string): number
	local owned = self.inventory[itemId]
	if not owned then return 0 end
	if not owned.consumable then return math.huge end
	return owned.uses
end

-- Spends one use. Returns false if there was nothing to spend, so callers must
-- handle it rather than silently getting a free effect.
function Shop:consume(itemId: string): boolean
	local owned = self.inventory[itemId]
	if not owned then return false end
	if not owned.consumable then return true end
	if owned.uses <= 0 then return false end
	owned.uses -= 1
	if owned.uses <= 0 then
		self.inventory[itemId] = nil
	end
	return true
end

function Shop:inventorySnapshot(): { any }
	local out = {}
	for id, owned in pairs(self.inventory) do
		table.insert(out, {
			id = id,
			name = owned.name,
			cat = owned.cat,
			consumable = owned.consumable,
			uses = if owned.consumable then owned.uses else -1,
		})
	end
	table.sort(out, function(a, b) return a.id < b.id end)
	return out
end

function Shop:_broadcast(extra: { [string]: any }?)
	local payload: { [string]: any } = {
		inventory = self:inventorySnapshot(),
		bank = self.bank:balance(),
		phase = self.phase,
	}
	if extra then for k, v in pairs(extra) do payload[k] = v end end
	self.updateEvent:FireAllClients(payload)
end

function Shop:resetRun()
	table.clear(self.inventory)
	self:_broadcast({ kind = "reset" })
end

-- ── buying ─────────────────────────────────────────────────────────

function Shop:canShop(): boolean
	return self.phase == Config.PHASE.SHOP
end

function Shop:purchase(who: string, itemId: string): (boolean, string, any?)
	local item = self:_item(itemId)
	if not item then
		return false, ("Unknown item: %s"):format(tostring(itemId))
	end

	if not self:canShop() then
		return false, "The shop is shut. It opens after the closing bell."
	end

	--[[
		(OCT6 DESK SHOP, 2026-10-07: COFFEE and SECOND_MONITOR are live now,
		Services/DeskPerks; the other four were cut from SHOP_ITEMS. The guard
		stays for any row switched off later.)
		Six of the twelve rows in Config.SHOP_ITEMS are consumed by nothing —
		see Config.SHOP_ITEM_LIVE for the list and how it was verified. This
		spends the SHARED bank, the same pool the quota is measured against,
		so selling a 22,000 no-op out of it takes the party's money for
		nothing.

		The desk shop locks those cards, but a client-side lock is not a
		safety property, so the refusal lives here too.
	]]
	if not Config.shopItemLive(itemId) then
		return false, ("%s is not stocked yet."):format(item.name)
	end

	local owned = self.inventory[itemId]
	if owned and not item.consumable then
		return false, ("Already owned: %s"):format(item.name)
	end

	-- Bank is the only writer of Bank (C3), and it refuses rather than clamps,
	-- so an overdraw is a message, not a smaller purchase.
	local ok, err = self.bank:debit(item.cost, ("shop %s"):format(item.id), who)
	if not ok then
		return false, err or "Insufficient funds."
	end

	if item.consumable then
		if owned then
			owned.uses += (item.uses or 1)
		else
			self.inventory[itemId] = {
				name = item.name, cat = item.cat,
				consumable = true, uses = item.uses or 1,
			}
		end
	else
		self.inventory[itemId] = {
			name = item.name, cat = item.cat,
			consumable = false, uses = -1,
		}
	end

	-- Relief BEFORE the crime, deliberately. The Regulator Bribe both cuts Heat
	-- by 35 and adds 18 of its own, and an item you buy to avoid arrest must not
	-- be the thing that triggers one on the way in — at 90 Heat, adding first
	-- would cuff you and then hand the relief to an empty meter. Net effect is
	-- identical everywhere else.
	if item.heatRelief and self.heat then
		self.heat:reduce(item.heatRelief, item.id, who)
	end

	-- Shady items cost Heat as well as money, charged to the buyer by name.
	-- This is the only place Heat is ever generated by the shop, and it is
	-- always a named choice (DESIGN.md 8).
	if item.heat and self.heat then
		self.heat:add(item.heat, who)
	end

	-- "who bought the pump kit?!" — free drama, and it makes Heat a group
	-- conversation instead of a number that moves on its own.
	self:_broadcast({
		kind = "purchase",
		who = who,
		itemId = item.id,
		itemName = item.name,
		cat = item.cat,
		cost = item.cost,
		heat = item.heat,
	})

	pcall(function() require(script.Parent.Analytics).firmSpend(who, item.id, item.cost, self.bank:balance(), item.cat) end) -- S3
	return true, ("%s bought %s for $%d."):format(who, item.name, item.cost), {
		itemId = item.id,
		cost = item.cost,
		bank = self.bank:balance(),
	}
end

-- ── using ──────────────────────────────────────────────────────────

function Shop:_useManipulation(who: string, item: any, params: any): (boolean, string, any?)
	local spec = EFFECTS[item.id]
	if not spec then return false, ("%s has no effect wired."):format(item.name) end
	if not self._manipulate then
		return false, "Market desk is not answering."
	end

	local assetId = tostring(params and params.asset or "")
	if not assetExists(assetId) then
		return false, ("Unknown asset: %s"):format(assetId)
	end

	local magnitude = spec.magnitude
	if item.id == "SPOOF_BOT" then
		-- the spoof needs a direction; anything other than a valid side is
		-- rejected rather than guessed at
		local side = tonumber(params and params.side)
		if side ~= 1 and side ~= -1 then
			return false, "Pick a direction for the order pressure."
		end
		magnitude = magnitude * side
	end

	local okEffect, effectErr = self._manipulate(assetId, magnitude, spec.duration, spec.recover, spec.label)
	if not okEffect then
		return false, tostring(effectErr or "The desk is closed.")
	end

	if not self:consume(item.id) then
		return false, ("No %s left."):format(item.name)
	end

	self:_broadcast({
		kind = "used",
		who = who,
		itemId = item.id,
		itemName = item.name,
		asset = assetId,
	})
	return true, ("%s used %s on %s."):format(who, item.name, assetId), { asset = assetId }
end

function Shop:_useInsiderTip(who: string, item: any): (boolean, string, any?)
	if not self._peek then
		return false, "Nothing on the wire."
	end
	local ok, tip = pcall(self._peek)
	if not ok or not tip then
		return false, "Nothing on the wire yet. The next post is not written."
	end

	if not self:consume(item.id) then
		return false, ("No %s left."):format(item.name)
	end

	-- The party is told a tip was used, but NOT what it said. The buyer paid
	-- for the information; everyone paid for the Heat.
	self:_broadcast({
		kind = "used",
		who = who,
		itemId = item.id,
		itemName = item.name,
	})
	return true, "Tip received.", { tip = tip }
end

function Shop:use(who: string, itemId: string, params: any): (boolean, string, any?)
	local item = self:_item(itemId)
	if not item then
		return false, ("Unknown item: %s"):format(tostring(itemId))
	end
	if not item.consumable then
		return false, ("%s is always on. There is nothing to use."):format(item.name)
	end
	if not self:has(itemId) then
		return false, ("Not owned: %s"):format(item.name)
	end
	if self.phase ~= Config.PHASE.TRADING then
		return false, "The market is closed. Nothing to use it on."
	end

	if itemId == "INSIDER_TIP" then
		return self:_useInsiderTip(who, item)
	elseif EFFECTS[itemId] then
		return self:_useManipulation(who, item, params)
	end

	-- passive consumables (coffee and friends) are spent for the day and read
	-- by whoever cares about them
	if not self:consume(itemId) then
		return false, ("No %s left."):format(item.name)
	end
	self:_broadcast({ kind = "used", who = who, itemId = item.id, itemName = item.name })
	return true, ("%s used %s."):format(who, item.name), nil
end

-- ── remotes ────────────────────────────────────────────────────────
-- Nothing from a client is trusted: type, range and membership are all checked
-- here, and the player's name comes from the Player instance the engine hands
-- us, never from the payload.

local function validPlayer(plr: any): Player?
	if typeof(plr) ~= "Instance" then return nil end
	if not plr:IsA("Player") then return nil end
	return plr
end

function Shop:handlePurchase(plr: any, req: any): any
	local player = validPlayer(plr)
	if not player then return { ok = false, message = "Rejected." } end
	if typeof(req) ~= "table" then return { ok = false, message = "Rejected." } end

	local action = tostring(req.action or "buy")
	local itemId = tostring(req.item or "")
	if #itemId == 0 or #itemId > 40 then
		return { ok = false, message = "Rejected." }
	end

	if action == "buy" then
		local ok, message, data = self:purchase(player.Name, itemId)
		return { ok = ok, message = message, data = data }
	elseif action == "use" then
		local params = if typeof(req.params) == "table" then req.params else nil
		local ok, message, data = self:use(player.Name, itemId, params)
		return { ok = ok, message = message, data = data }
	end

	return { ok = false, message = "Rejected." }
end

-- Fire-and-forget path, for clients that do not need an answer in hand. The
-- result still reaches the whole party through ShopUpdate.
function Shop:handleRequest(plr: any, req: any)
	local player = validPlayer(plr)
	if not player then return end
	local result = self:handlePurchase(player, req)
	if not result.ok then
		self.updateEvent:FireClient(player, {
			kind = "error",
			message = result.message,
			bank = self.bank:balance(),
			phase = self.phase,
		})
	end
end

-- ── lifecycle ──────────────────────────────────────────────────────

function Shop:onPhase(phase: string, payload)
	self.phase = phase

	-- OCT6 DESK SHOP: COFFEE and SECOND_MONITOR (Services/DeskPerks). Before
	-- the new-run reset below, and guarded: a perk that fails never stops the
	-- shop opening.
	if (self :: any)._perksOnPhase then
		local ok, err = pcall((self :: any)._perksOnPhase, self, phase, payload)
		if not ok then warn("[Shop] desk perks: " .. tostring(err)) end
	end

	if payload and payload.newRun then
		self:resetRun()
		return
	end

	-- the room needs to know the shop is open, and what it still owns
	if phase == Config.PHASE.SHOP then
		self:_broadcast({ kind = "open", items = Config.SHOP_ITEMS })
	elseif phase == Config.PHASE.PREP then
		self:_broadcast({ kind = "closed" })
	end
end

-- OCT6 DESK SHOP: the two finished clean items (COFFEE, SECOND_MONITOR)
-- install themselves here. Guarded: without them the shop still sells.
do
	local mod = script.Parent:FindFirstChild("DeskPerks")
	if mod then
		local ok, err = pcall(function() (require(mod :: any) :: any)(Shop) end)
		if not ok then warn("[Shop] DeskPerks did not install: " .. tostring(err)) end
	end
end

return Shop
