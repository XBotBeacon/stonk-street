--!strict
--[[
	MoneyRules — M1 (2026-10-05). The decisions behind the things people buy,
	as pure functions: no services, no Instances, no Config require. Every
	input is passed in, so lune can run them (tools/moneyrules_check.luau)
	and the Studio suite (Dev/Tests/Monetization) runs the same code.

	  ownedPassCount(owned, rows)     how many single passes a player owns
	                                  (bundles do not count)
	  bundleShown(row, owned, rows)   THE EXECUTIVE PACKAGE: shown only to a
	                                  player who owns at most `showMaxOwned`
	                                  passes, or who owns the bundle itself
	  includedBy(sku, rows)           the bundle rows whose `includes` name sku
	  shopOrder(rows, order)          the menu's GAMEPASSES order: `order`
	                                  first, then the rest in Config order
	  canStart(s)                     may a floor-wide moment start now?
	  gapAfter(kind, cfg)             the pause a finished moment leaves
	  offerDue(s)                     is the one-time first-purchase card due?

	The moment rules (MONETIZATION_PLAN §4, "all server-wide moments"):
	one at a time, a minimum gap after the last one, nothing in the last
	BELL_GUARD seconds before a trading day's bell.
]]

local MoneyRules = {}

-- ── passes ──────────────────────────────────────────────────────────
local function isBundle(r: any): boolean
	return typeof(r) == "table" and (typeof(r.includes) == "table" or typeof(r.contents) == "table")
end
MoneyRules.isBundle = isBundle

-- Single passes owned. `owned` is sku -> true (what Purchases' _state sends).
function MoneyRules.ownedPassCount(owned: any, rows: { any }): number
	if typeof(owned) ~= "table" then return 0 end
	local n = 0
	for _, r in ipairs(rows) do
		if r.kind == "pass" and not isBundle(r) and owned[r.sku] == true then n += 1 end
	end
	return n
end

--[[
	A bundle priced for a player who owns nothing would over-charge someone
	who owns two of its five (a pass price cannot vary per player). So the
	card is shown only while it is a genuine saving: `showMaxOwned` or fewer
	of the single passes owned. An owner of the bundle always sees it (OWNED).
	A row without `showMaxOwned` is always shown.
]]
function MoneyRules.bundleShown(row: any, owned: any, rows: { any }): boolean
	if typeof(row) ~= "table" then return false end
	local cap = tonumber(row.showMaxOwned)
	if cap == nil then return true end
	if typeof(owned) == "table" and owned[row.sku] == true then return true end
	-- passes the bundle itself makes "owned" do not count (it is not owned here)
	return MoneyRules.ownedPassCount(owned, rows) <= cap
end

function MoneyRules.includedBy(sku: string, rows: { any }): { any }
	local out = {}
	for _, r in ipairs(rows) do
		if r.kind == "pass" and typeof(r.includes) == "table" and table.find(r.includes, sku) then
			table.insert(out, r)
		end
	end
	return out
end

-- sku -> position (1-based). Rows named in `order` come first, in that
-- order; every other row keeps its Config.ROBUX order after them.
function MoneyRules.shopOrder(rows: { any }, order: { string }?): { [string]: number }
	local out = {}
	local n = 0
	for _, sku in ipairs(order or {}) do
		for _, r in ipairs(rows) do
			if r.sku == sku and out[sku] == nil then
				n += 1
				out[sku] = n
			end
		end
	end
	for _, r in ipairs(rows) do
		if out[r.sku] == nil then
			n += 1
			out[r.sku] = n
		end
	end
	return out
end

-- ── floor-wide moments ──────────────────────────────────────────────
export type StartState = {
	busy: boolean,          -- a moment is running
	now: number,
	readyAt: number,        -- the previous moment's end + its gap
	trading: boolean,       -- the round is in TRADING
	timeLeft: number,       -- seconds to the bell, while trading
	guard: number,          -- BELL_GUARD
	need: number?,          -- how long this moment lasts (a short one may squeeze in)
}

-- (ok, why). `why` is the line the queue reports while it waits.
function MoneyRules.canStart(s: StartState): (boolean, string)
	if s.busy then return false, "one at a time" end
	if s.now < s.readyAt then return false, "the gap after the last one" end
	if s.trading then
		local need = math.max(tonumber(s.need) or 0, 0)
		if s.timeLeft <= s.guard + need then return false, "too close to the bell" end
	end
	return true, ""
end

function MoneyRules.gapAfter(kind: string, cfg: any): number
	cfg = cfg or {}
	if kind == "BELL" then return tonumber(cfg.BELL_GAP) or 8 end
	return tonumber(cfg.GAP) or 45
end

-- ── the first-purchase card ─────────────────────────────────────────
export type OfferState = {
	seen: number?,          -- profile.settings.offerSeen (0 / 1)
	phase: string,          -- the round's phase now
	wantPhase: string,      -- the phase it is offered in (SHOP: after a survived day)
	ownsAny: boolean,       -- owns any pass (or bought anything this session)
	onSale: boolean,        -- the offered row can be bought
}

function MoneyRules.offerDue(s: OfferState): boolean
	if (tonumber(s.seen) or 0) >= 1 then return false end
	if s.phase ~= s.wantPhase then return false end
	if s.ownsAny then return false end
	return s.onSale == true
end

return MoneyRules
