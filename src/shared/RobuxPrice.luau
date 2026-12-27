--!strict
--[[
	RobuxPrice — M1 (2026-10-05), quick win Q1. The price a Robux row SHOWS,
	read from MarketplaceService instead of Config.ROBUX[].price, so the
	owner can switch on regional pricing (passes since April 2025, developer
	products since 1 October 2025) and every card still shows the price the
	prompt will ask for. Roblox's Dynamic Price Check flags hard-coded prices.

	    local RobuxPrice = require(Shared.RobuxPrice)
	    RobuxPrice.get(row)          -- number, never yields: the cached live
	                                 -- price, else Config's price (and a
	                                 -- background fetch is started once)
	    RobuxPrice.text(row)         -- tostring(get(row))
	    RobuxPrice.fetch(row)        -- yields; refreshes the cache
	    RobuxPrice.onChanged(fn)     -- fn(sku, price) when a fetch lands

	Read on the CLIENT for display (GetProductInfo answers with the price for
	the asking player's region there). An id of 0 never asks the web: it is
	Config's price, which is what the owner pastes on the dashboard.
	Cached per id for TTL seconds; a failed fetch keeps the old answer and
	is retried no sooner than RETRY seconds later.
]]

local MarketplaceService = game:GetService("MarketplaceService")

local RobuxPrice = {}

local TTL = 600
local RETRY = 60

type Entry = { price: number?, at: number, pending: boolean, failedAt: number? }
local cache: { [string]: Entry } = {}
local listeners: { (string, number) -> () } = {}

-- injectable for the test suite: fn(id, infoType) -> info table
RobuxPrice._ask = nil :: ((number, Enum.InfoType) -> any)?
RobuxPrice._clock = os.clock

local function keyOf(row: any): string?
	local id = tonumber(row and row.id) or 0
	if id <= 0 then return nil end
	return tostring(row.kind) .. ":" .. tostring(id)
end

local function infoType(row: any): Enum.InfoType
	return if row.kind == "pass" then Enum.InfoType.GamePass else Enum.InfoType.Product
end

local function ask(id: number, it: Enum.InfoType): any
	if RobuxPrice._ask then return (RobuxPrice._ask :: any)(id, it) end
	-- GetProductInfoAsync where the engine has it, else the older name
	local ok, res = pcall(function()
		return (MarketplaceService :: any):GetProductInfoAsync(id, it)
	end)
	if ok then return res end
	return MarketplaceService:GetProductInfo(id, it)
end

-- Yields. The live price, or nil if the web would not say.
function RobuxPrice.fetch(row: any): number?
	local key = keyOf(row)
	if not key then return nil end
	local e = cache[key] or { price = nil, at = 0, pending = false }
	cache[key] = e
	e.pending = true
	local ok, info = pcall(ask, tonumber(row.id) :: number, infoType(row))
	e.pending = false
	local p = ok and typeof(info) == "table" and tonumber(info.PriceInRobux) or nil
	if p and p >= 0 then
		local changed = e.price ~= p
		e.price = p
		e.at = RobuxPrice._clock()
		e.failedAt = nil
		if changed then
			for _, fn in ipairs(listeners) do pcall(fn, tostring(row.sku), p) end
		end
		return p
	end
	e.failedAt = RobuxPrice._clock()
	return e.price
end

-- Never yields.
function RobuxPrice.get(row: any): number
	local fallback = tonumber(row and row.price) or 0
	local key = keyOf(row)
	if not key then return fallback end
	local e = cache[key]
	local now = RobuxPrice._clock()
	local stale = e == nil or e.price == nil or now - e.at > TTL
	local mayRetry = e == nil or e.failedAt == nil or now - (e.failedAt :: number) > RETRY
	if stale and mayRetry and not (e and e.pending) then
		if not e then
			e = { price = nil, at = 0, pending = false }
			cache[key] = e
		end
		(e :: Entry).pending = true
		task.spawn(function() RobuxPrice.fetch(row) end)
	end
	return if e and e.price then e.price else fallback
end

function RobuxPrice.text(row: any): string
	return tostring(RobuxPrice.get(row))
end

function RobuxPrice.onChanged(fn: (string, number) -> ())
	table.insert(listeners, fn)
end

-- tests: forget everything
function RobuxPrice._reset()
	table.clear(cache)
end

return RobuxPrice
