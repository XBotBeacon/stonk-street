--!strict
--[[
	RemoteGuard — S1 (2026-10-05). The one shared check every client->server
	remote goes through before its handler looks at the payload.

	A client is an attacker with a debugger: it can fire any remote, at any
	rate, with any value (wrong types, NaN, ±inf, 10 MB strings, other
	players' ids). Each handler still owns its own GAME rules (is it your
	position, is the market open, can the Bank afford it). This module owns
	the boring, shared half, so no handler has to remember it:

	  allow(plr, remote)      per-player, per-remote token bucket (LIMITS)
	  num(v, lo, hi)          a FINITE number in [lo, hi], else nil
	                          (rejects NaN — NaN fails every comparison, which
	                          is how a 0/0 margin once slipped past every
	                          `<= 0` check and wiped the shared Bank)
	  int(v, lo, hi)          num + whole
	  str(v, maxLen)          a string no longer than maxLen bytes, else nil
	  enum(v, set)            v if set[v] == true (or table.find in a list)
	  vec3(v, maxMag)         a Vector3 with finite components, |v| <= maxMag
	  tbl(v)                  v if it is a table
	  wrap(remote, fn)        allow + pcall around an OnServerEvent handler
	  wrapInvoke(remote, fn, refused)   the same for OnServerInvoke

	It never kicks. A refused request is dropped silently (an event) or answered
	with `refused` (a function); the first drop per player per remote per
	minute is logged, so a spamming client cannot flood the console.

	Pure Luau apart from the lazy Players hook, so lune can run its checks
	(tools/remoteguard_check.luau) without Roblox.
]]

local RemoteGuard = {}

export type Limit = { rate: number, burst: number }

-- tokens per second, bucket size. Generous for real play (a human cannot
-- click faster), tight for a script. Tuned per remote from what the client
-- actually sends:
RemoteGuard.LIMITS = {
	TradeRequest    = { rate = 8,  burst = 12 },  -- open/close/closeAll/bail
	ShopPurchase    = { rate = 4,  burst = 8 },
	ShopRequest     = { rate = 4,  burst = 8 },
	ChairSpin       = { rate = 40, burst = 60 },  -- mouse drag deltas, per frame-ish
	PhoneCallReply  = { rate = 3,  burst = 5 },
	InteractRequest = { rate = 15, burst = 25 },  -- Interactables also runs its own budget
	MechanicsEvent  = { rate = 15, burst = 30 },  -- the chant's beats come quickly
	StuntRequest    = { rate = 4,  burst = 6 },
	PartyRequest    = { rate = 6,  burst = 10 },  -- Party adds REQ_COOLDOWN, and ~1 s gaps on lobby state changes
	PartyQuery      = { rate = 2,  burst = 4 },
	PurchaseQuery   = { rate = 3,  burst = 6 },
	DevRequest      = { rate = 20, burst = 40 },  -- DevPanel adds its own GAP/WINDOW
} :: { [string]: Limit }
local DEFAULT_LIMIT: Limit = { rate = 5, burst = 10 }

local MAX_ABS = 1e9      -- no gameplay number is anywhere near this
local LOG_EVERY = 60     -- seconds between "dropped" lines per player per remote

-- injectable for the lune check and the Studio fuzz suite
RemoteGuard._clock = os.clock

type Bucket = { tokens: number, last: number, loggedAt: number }
local buckets: { [any]: { [string]: Bucket } } = {}
RemoteGuard.drops = {} :: { [string]: number }

local function keyOf(plr: any): any
	if typeof(plr) == "Instance" then
		return (plr :: any).UserId
	end
	if type(plr) == "table" and plr.UserId ~= nil then
		return plr.UserId
	end
	return plr
end

-- ── rate ────────────────────────────────────────────────────────────────
function RemoteGuard.allow(plr: any, remote: string): boolean
	local key = keyOf(plr)
	if key == nil then return false end
	local lim = RemoteGuard.LIMITS[remote] or DEFAULT_LIMIT
	local now = RemoteGuard._clock()
	local per = buckets[key]
	if not per then
		per = {}
		buckets[key] = per
	end
	local b = per[remote]
	if not b then
		b = { tokens = lim.burst, last = now, loggedAt = -math.huge }
		per[remote] = b
	end
	b.tokens = math.min(lim.burst, b.tokens + (now - b.last) * lim.rate)
	b.last = now
	if b.tokens >= 1 then
		b.tokens -= 1
		return true
	end
	RemoteGuard.drops[remote] = (RemoteGuard.drops[remote] or 0) + 1
	if now - b.loggedAt > LOG_EVERY then
		b.loggedAt = now
		local name = if typeof(plr) == "Instance" then (plr :: any).Name else tostring(key)
		warn(("[RemoteGuard] %s is over the %s limit (%d/s); dropping until it slows down. Logged once a minute.")
			:format(tostring(name), remote, lim.rate))
	end
	return false
end

function RemoteGuard.forget(plr: any)
	buckets[keyOf(plr)] = nil
end

-- test hook: forget every bucket
function RemoteGuard._reset()
	table.clear(buckets)
	table.clear(RemoteGuard.drops)
end

-- ── values ──────────────────────────────────────────────────────────────
function RemoteGuard.finite(v: any): boolean
	return type(v) == "number" and v == v and v < math.huge and v > -math.huge
end

-- A finite number in [lo, hi] (defaults ±MAX_ABS). Numeric strings are NOT
-- accepted: every client in this game sends numbers.
function RemoteGuard.num(v: any, lo: number?, hi: number?): number?
	if not RemoteGuard.finite(v) then return nil end
	local n = v :: number
	if n < (lo or -MAX_ABS) or n > (hi or MAX_ABS) then return nil end
	return n
end

function RemoteGuard.int(v: any, lo: number?, hi: number?): number?
	local n = RemoteGuard.num(v, lo, hi)
	if n == nil or n ~= math.floor(n) then return nil end
	return n
end

function RemoteGuard.str(v: any, maxLen: number): string?
	if type(v) ~= "string" then return nil end
	if #v > maxLen then return nil end
	return v
end

-- `set` is either { a = true, b = true } or { "a", "b" }
function RemoteGuard.enum(v: any, set: { [any]: any }): string?
	if type(v) ~= "string" or #v > 64 then return nil end
	if set[v] == true then return v end
	if table.find(set :: any, v) then return v end
	return nil
end

function RemoteGuard.tbl(v: any): { [any]: any }?
	if type(v) ~= "table" then return nil end
	return v
end

function RemoteGuard.vec3(v: any, maxMag: number): Vector3?
	if typeof(v) ~= "Vector3" then return nil end
	local x, y, z = v.X, v.Y, v.Z
	if not (RemoteGuard.finite(x) and RemoteGuard.finite(y) and RemoteGuard.finite(z)) then return nil end
	if v.Magnitude > maxMag then return nil end
	return v
end

-- ── the handler registry ────────────────────────────────────────────────
-- Every connected handler is recorded here by remote name, exactly as it is
-- connected, so Dev/Tests/RemoteFuzz can call the REAL handler with junk
-- (a server cannot fire OnServerEvent at itself). Read-only for everything
-- else.
RemoteGuard.handlers = {} :: { [string]: (any, ...any) -> any }

function RemoteGuard.expose(remote: string, fn: (any, ...any) -> any): (any, ...any) -> any
	RemoteGuard.handlers[remote] = fn
	return fn
end

-- ── wrappers ────────────────────────────────────────────────────────────
-- `fn(plr, ...)` runs only inside the rate limit and never throws out.
function RemoteGuard.wrap(remote: string, fn: (any, ...any) -> ()): (any, ...any) -> ()
	return RemoteGuard.expose(remote, function(plr: any, ...: any)
		if not RemoteGuard.allow(plr, remote) then return end
		local ok, err = pcall(fn, plr, ...)
		if not ok then
			warn(("[RemoteGuard] %s handler errored: %s"):format(remote, tostring(err)))
		end
	end)
end

-- For OnServerInvoke. A refused or erroring call answers `refused` (default
-- { ok = false, message = "Slow down." }); the error text never reaches the
-- client.
function RemoteGuard.wrapInvoke(remote: string, fn: (any, ...any) -> any, refused: any?): (any, ...any) -> any
	local answer = refused or { ok = false, message = "Slow down." }
	return RemoteGuard.expose(remote, function(plr: any, ...: any): any
		if not RemoteGuard.allow(plr, remote) then return answer end
		local ok, res = pcall(fn, plr, ...)
		if not ok then
			warn(("[RemoteGuard] %s handler errored: %s"):format(remote, tostring(res)))
			return { ok = false, message = "Something went wrong." }
		end
		return res
	end)
end

function RemoteGuard.describe(): string
	local parts = {}
	for name, n in pairs(RemoteGuard.drops) do
		table.insert(parts, ("%s %d"):format(name, n))
	end
	table.sort(parts)
	return "RemoteGuard drops: " .. (if #parts > 0 then table.concat(parts, ", ") else "none")
end

-- forget a player's buckets when they leave (Roblox only; lune has no game)
do
	local okG, g = pcall(function() return (game :: any) end)
	if okG and g ~= nil then
		pcall(function()
			g:GetService("Players").PlayerRemoving:Connect(function(plr)
				RemoteGuard.forget(plr)
			end)
		end)
	end
end

return RemoteGuard
