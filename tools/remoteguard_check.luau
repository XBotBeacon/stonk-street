-- S1 (2026-10-05). lune run tools/remoteguard_check.luau
-- Logic check for src/server/Services/RemoteGuard.luau without Roblox.
local process = require("@lune/process")
local G = require("../src/server/Services/RemoteGuard")

local fails = 0
local function eq(a, b, msg)
	if a ~= b and not (a ~= a and b ~= b) then
		fails += 1
		print(("FAIL %s: got %s, want %s"):format(msg, tostring(a), tostring(b)))
	end
end

-- numbers
local nan = 0 / 0
eq(G.num(nan), nil, "num NaN")
eq(G.num(math.huge), nil, "num +inf")
eq(G.num(-math.huge), nil, "num -inf")
eq(G.num("5"), nil, "num string")
eq(G.num(5, 1, 10), 5, "num in range")
eq(G.num(0, 1, 10), nil, "num below")
eq(G.num(11, 1, 10), nil, "num above")
eq(G.num(1e12), nil, "num past MAX_ABS")
eq(G.int(2.5, 0, 10), nil, "int fraction")
eq(G.int(3, 0, 10), 3, "int ok")
eq(G.int(nan, 0, 10), nil, "int NaN")
eq(G.finite(1), true, "finite 1")
eq(G.finite(nan), false, "finite NaN")

-- strings / enums / tables
eq(G.str("abc", 3), "abc", "str at cap")
eq(G.str("abcd", 3), nil, "str over cap")
eq(G.str(5, 3), nil, "str number")
eq(G.str(string.rep("x", 100000), 40), nil, "str 100k")
eq(G.enum("open", { open = true }), "open", "enum set")
eq(G.enum("open", { "open", "close" }), "open", "enum list")
eq(G.enum("drop", { "open", "close" }), nil, "enum not in list")
eq(G.enum(1, { "open" }), nil, "enum wrong type")
eq(G.tbl({}) ~= nil, true, "tbl table")
eq(G.tbl("x"), nil, "tbl string")

-- the bucket: burst, then refill at `rate`
local now = 0
G._clock = function() return now end
G._reset()
local plr = { UserId = 42 }
local ok = 0
for _ = 1, 100 do if G.allow(plr, "TradeRequest") then ok += 1 end end
eq(ok, G.LIMITS.TradeRequest.burst, "burst admitted")
now += 1
ok = 0
for _ = 1, 100 do if G.allow(plr, "TradeRequest") then ok += 1 end end
eq(ok, G.LIMITS.TradeRequest.rate, "one second refills `rate` tokens")
-- separate remotes and players have separate buckets
eq(G.allow(plr, "ShopRequest"), true, "other remote unaffected")
eq(G.allow({ UserId = 43 }, "TradeRequest"), true, "other player unaffected")
eq((G.drops.TradeRequest or 0) > 0, true, "drops counted")
G.forget(plr)
eq(G.allow(plr, "TradeRequest"), true, "forget resets the bucket")

-- wrap: rate limited, never throws
G._reset()
local calls = 0
local h = G.wrap("PhoneCallReply", function(_p, x)
	calls += 1
	if x == "boom" then error("boom") end
end)
h(plr, "boom") -- must not throw
for _ = 1, 50 do h(plr, 1) end
eq(calls, G.LIMITS.PhoneCallReply.burst, "wrap admits only the burst")
local inv = G.wrapInvoke("PurchaseQuery", function() error("secret internals") end)
local res = inv(plr)
eq(type(res), "table", "wrapInvoke answers a table on error")
eq(string.find(tostring(res.message), "secret", 1, true), nil, "error text never reaches the client")

if fails > 0 then
	print(("remoteguard_check: %d FAILED"):format(fails))
	process.exit(1)
end
print("remoteguard_check: all passed")
