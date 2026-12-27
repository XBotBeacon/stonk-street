--!strict
--[[
	Bank — the shared pool.

	This is the single most important object in BrokeStreet. Four players trade
	against ONE balance, so every mutation must funnel through here. Four
	concurrent writers touching a raw number would corrupt it silently and the
	bug would look like "the market is wrong".

	Rules this module enforces:
	  * One writer. Nothing outside this module assigns to the balance.
	  * Every change is attributed and logged, so the end-of-run summary can say
	    who cost the firm what. That breakdown is where the co-op comedy lands.
	  * A change is rejected rather than clamped when it would overdraw, so
	    callers must handle failure instead of silently getting less than asked.

	COMPLIANCE (see DESIGN.md 10a): the Bank can never be credited from a Robux
	purchase and can never be converted out. `credit` is only ever called by
	trading and round payouts. There is deliberately no deposit-from-product path.
]]

local Bank = {}
Bank.__index = Bank

export type Entry = {
	amount: number,
	reason: string,
	who: string?,
	at: number,
	balanceAfter: number,
}

function Bank.new(starting: number)
	local self = setmetatable({}, Bank)
	self._balance = starting
	self._starting = starting
	self._log = {} :: { Entry }
	self._byPlayer = {} :: { [string]: number }
	self._listeners = {} :: { (number, Entry) -> () }
	return self
end

function Bank:balance(): number
	return self._balance
end

function Bank:onChanged(fn: (number, Entry) -> ())
	table.insert(self._listeners, fn)
end

function Bank:_fire(entry: Entry)
	for _, fn in ipairs(self._listeners) do
		task.spawn(fn, self._balance, entry)
	end
end

function Bank:_record(amount: number, reason: string, who: string?)
	local entry: Entry = {
		amount = amount,
		reason = reason,
		who = who,
		at = os.clock(),
		balanceAfter = self._balance,
	}
	table.insert(self._log, entry)
	if #self._log > 400 then table.remove(self._log, 1) end
	if who then
		self._byPlayer[who] = (self._byPlayer[who] or 0) + amount
	end
	self:_fire(entry)
	return entry
end

-- money in. Trading profits and round payouts only.
-- S1 (2026-10-05): NaN fails every comparison, so `amount <= 0` let a 0/0
-- through and the balance became NaN (the whole run collapsed). Non-finite
-- or non-number amounts are refused outright, on all three writers.
local function badAmount(amount: any): boolean
	return typeof(amount) ~= "number" or amount ~= amount or amount == math.huge or amount == -math.huge
end

function Bank:credit(amount: number, reason: string, who: string?): number
	if badAmount(amount) then
		warn(("[Bank] refused credit of %s (%s)"):format(tostring(amount), tostring(reason)))
		return self._balance
	end
	if amount <= 0 then return self._balance end
	self._balance += amount
	self:_record(amount, reason, who)
	return self._balance
end

-- money out. Returns false if it would overdraw; caller must handle that.
function Bank:debit(amount: number, reason: string, who: string?): (boolean, string?)
	if badAmount(amount) then
		warn(("[Bank] refused debit of %s (%s)"):format(tostring(amount), tostring(reason)))
		return false, "bad amount"
	end
	if amount <= 0 then return true end
	if amount > self._balance then
		return false, ("insufficient funds: need %d, have %d"):format(amount, self._balance)
	end
	self._balance -= amount
	self:_record(-amount, reason, who)
	return true
end

-- for penalties that are allowed to take whatever is left
function Bank:seize(fraction: number, reason: string, who: string?): number
	if badAmount(fraction) then return 0 end -- S1 (2026-10-05)
	local taken = math.floor(self._balance * math.clamp(fraction, 0, 1))
	if taken <= 0 then return 0 end
	self._balance -= taken
	self:_record(-taken, reason, who)
	return taken
end

function Bank:reset(to: number?)
	self._balance = to or self._starting
	self._log = {}
	self._byPlayer = {}
	self:_record(0, "reset")
end

-- "who cost the firm what" — the end-of-run breakdown
function Bank:contributions(): { { who: string, net: number } }
	local out = {}
	for who, net in pairs(self._byPlayer) do
		table.insert(out, { who = who, net = net })
	end
	table.sort(out, function(a, b) return a.net > b.net end)
	return out
end

function Bank:history(n: number?): { Entry }
	local count = math.min(n or 20, #self._log)
	local out = {}
	for i = #self._log - count + 1, #self._log do
		table.insert(out, self._log[i])
	end
	return out
end

return Bank
