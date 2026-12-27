-- lune run tools/moneyrules_check.luau
-- M1 (2026-10-05): the pure rules behind the things people buy
-- (src/shared/MoneyRules.luau), checked without Roblox. The Studio suite
-- Dev/Tests/Monetization runs the same module against the real services.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local src = fs.readFile("src/shared/MoneyRules.luau")
local MoneyRules = luau.load(src, { debugName = "MoneyRules" })()

local fails = 0
local function eq(a, b, msg)
	if a ~= b then
		fails += 1
		print(("FAIL %s: got %s, want %s"):format(msg, tostring(a), tostring(b)))
	else
		print("ok   " .. msg)
	end
end

local FIVE = { "PASS_FLOOR_BOSS", "PASS_WARDROBE", "PASS_GOLD_FLEX", "PASS_CHANT", "PASS_LOADOUT" }
local rows = {
	{ sku = "PASS_FLOOR_BOSS", kind = "pass" }, { sku = "PASS_WARDROBE", kind = "pass" },
	{ sku = "PASS_GOLD_FLEX", kind = "pass" }, { sku = "PASS_CHANT", kind = "pass" },
	{ sku = "PASS_LOADOUT", kind = "pass" },
	{ sku = "BUNDLE_SIGNING_BONUS", kind = "pass", contents = { "SUIT_NAVY" } },
	{ sku = "PASS_DESK_MOVES", kind = "pass" },
	{ sku = "BUNDLE_EXECUTIVE", kind = "pass", includes = FIVE, showMaxOwned = 1 },
	{ sku = "PROD_SNACK", kind = "product" }, { sku = "PROD_RAIN", kind = "product" },
}
local exec = rows[8]

-- the shown-only-to rule
eq(MoneyRules.bundleShown(exec, {}, rows), true, "bundle shown to a player owning nothing")
eq(MoneyRules.bundleShown(exec, { PASS_CHANT = true }, rows), true, "bundle shown to a player owning one pass")
eq(MoneyRules.bundleShown(exec, { PASS_CHANT = true, PASS_LOADOUT = true }, rows), false, "bundle hidden from a player owning two")
eq(MoneyRules.bundleShown(exec, { BUNDLE_SIGNING_BONUS = true, PASS_CHANT = true }, rows), true,
	"the Signing Bonus (a bundle) does not count as a pass")
eq(MoneyRules.bundleShown(exec, { PASS_DESK_MOVES = true, PASS_CHANT = true }, rows), false,
	"THE DESK MOVES counts (it is a single pass)")
local all = { BUNDLE_EXECUTIVE = true }
for _, s in ipairs(FIVE) do all[s] = true end
eq(MoneyRules.bundleShown(exec, all, rows), true, "an owner of the bundle still sees it (OWNED)")
eq(MoneyRules.bundleShown(rows[1], { PASS_CHANT = true, PASS_LOADOUT = true }, rows), true, "a row without the rule is always shown")
eq(MoneyRules.ownedPassCount({ PASS_CHANT = true, BUNDLE_EXECUTIVE = true, PROD_SNACK = true }, rows), 1,
	"ownedPassCount counts single passes only")
eq(#MoneyRules.includedBy("PASS_CHANT", rows), 1, "PASS_CHANT is included by one bundle")
eq(#MoneyRules.includedBy("PASS_DESK_MOVES", rows), 0, "THE DESK MOVES is not in the Executive Package")

-- the shop order
local order = MoneyRules.shopOrder(rows, { "BUNDLE_SIGNING_BONUS", "PASS_FLOOR_BOSS", "NOT_A_ROW" })
eq(order.BUNDLE_SIGNING_BONUS, 1, "the Signing Bonus is first")
eq(order.PASS_FLOOR_BOSS, 2, "the Floor Boss second")
eq(order.PASS_WARDROBE, 3, "the rest keep Config order after them")
eq(order.NOT_A_ROW, nil, "an unknown sku in the order is skipped")
local n = 0
for _ in pairs(order) do n += 1 end
eq(n, #rows, "every row has a position")

-- the moment queue
local base = { busy = false, now = 100, readyAt = 0, trading = true, timeLeft = 200, guard = 15, need = 20 }
local function with(over)
	local s = table.clone(base)
	for k, v in pairs(over) do s[k] = v end
	return s
end
eq((MoneyRules.canStart(base)), true, "a clear floor starts at once")
eq((MoneyRules.canStart(with({ busy = true }))), false, "one at a time")
eq((MoneyRules.canStart(with({ readyAt = 130 }))), false, "the gap after the last one")
eq((MoneyRules.canStart(with({ readyAt = 100 }))), true, "the gap ends exactly at readyAt")
eq((MoneyRules.canStart(with({ timeLeft = 30 }))), false, "a 20 s rain does not start 30 s before the bell (guard 15)")
eq((MoneyRules.canStart(with({ timeLeft = 36, need = 20 }))), true, "36 s before the bell is enough for a 20 s rain")
eq((MoneyRules.canStart(with({ timeLeft = 17, need = 3 }))), false, "not even a bell in the last 15 s + its length")
eq((MoneyRules.canStart(with({ timeLeft = 19, need = 3 }))), true, "a 3 s bell fits 19 s before the bell")
eq((MoneyRules.canStart(with({ trading = false, timeLeft = 2 }))), true, "outside trading (SHOP, the leaving do) the clock does not matter")
eq(MoneyRules.gapAfter("RAIN", { GAP = 45, BELL_GAP = 8 }), 45, "45 s after a rain")
eq(MoneyRules.gapAfter("BAND", { GAP = 45, BELL_GAP = 8 }), 45, "45 s after the band")
eq(MoneyRules.gapAfter("BELL", { GAP = 45, BELL_GAP = 8 }), 8, "8 s after the bell")

-- a simulated queue: three purchases at t = 0, the rules applied each second
do
	local queue = { "RAIN", "BELL", "BAND" }
	local dur = { RAIN = 20, BELL = 3, BAND = 25 }
	local cur, readyAt, starts = nil, -math.huge, {}
	for t = 0, 300 do
		if cur and t >= cur.ends then
			readyAt = t + MoneyRules.gapAfter(cur.kind, { GAP = 45, BELL_GAP = 8 })
			cur = nil
		end
		if queue[1] and MoneyRules.canStart({ busy = cur ~= nil, now = t, readyAt = readyAt, trading = false,
			timeLeft = 999, guard = 15, need = dur[queue[1]] })
		then
			local k = table.remove(queue, 1)
			cur = { kind = k, ends = t + dur[k] }
			starts[k] = t
		end
	end
	eq(starts.RAIN, 0, "queue: the rain starts at once")
	eq(starts.BELL, 65, "queue: the bell waits for the rain (20 s) and its gap (45 s)")
	eq(starts.BAND, 76, "queue: the band waits for the bell (3 s) and its 8 s gap")
end

-- the first-purchase card
local o = { seen = 0, phase = "SHOP", wantPhase = "SHOP", ownsAny = false, onSale = true }
local function offer(over)
	local s = table.clone(o)
	for k, v in pairs(over) do s[k] = v end
	return MoneyRules.offerDue(s)
end
eq(offer({}), true, "the card is due in SHOP for a new player")
eq(offer({ seen = 1 }), false, "never again once seen")
eq(offer({ phase = "TRADING" }), false, "never mid-trading")
eq(offer({ phase = "PREP" }), false, "never in the opening (the tutorial)")
eq(offer({ ownsAny = true }), false, "never to a player who has bought something")
eq(offer({ onSale = false }), false, "never while the bundle cannot be bought")

print(("\n%d failed"):format(fails))
process.exit(if fails > 0 then 1 else 0)
