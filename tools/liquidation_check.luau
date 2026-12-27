-- lune run tools/liquidation_check.luau
-- OCT6 F1 (2026-10-06): logic checks for src/shared/LiquidationRules.luau, the
-- rules Services/Bodies uses to pick a liquidation's beat (none / small / big /
-- drag). The numbers are Config.BODIES.LIQUIDATION's (copied here; the Bodies
-- suite runs the same checks against the live Config). No Roblox.
local R = require("../src/shared/LiquidationRules")

local fails, passes = 0, 0
local function check(cond, msg)
	if cond then passes += 1 else fails += 1; print("FAIL " .. msg) end
end
local function tier(input, cfg)
	local t, why = R.decide(input, cfg)
	return t, why
end
local function is(want, input, cfg, msg)
	local t, why = tier(input, cfg)
	check(t == want, ("%s: got %s (%s), want %s"):format(msg, t, why, want))
end

local cfg = {
	COOLDOWN = 60, BIG_MIN_LOSS = 500, BIG_SHARE = 0.08, BIG_LEVERAGE = 25,
	DRAG_SHARE = 0.2, DRAG_LEVERAGE = 100, DRAG_PER_DAY = 1,
	SMALL_SECONDS = 2.5, BIG_SECONDS = 4,
}
local BANK = 50000

-- the share is of the Bank the loss came out of
check(math.abs(R.share(5000, 45000) - 0.1) < 1e-9, "share: 5000 of 50000")
check(R.share(100, nil) == 0, "share: unknown bank is 0")
check(R.share(100, -50) == 1, "share: an overdrawn bank counts as all of it")

-- small: little losses, low leverage
is("small", { loss = 300, bankAfter = BANK, leverage = 10, now = 0 }, cfg, "$300 at x10")
is("small", { loss = 1000, bankAfter = BANK, leverage = 10, now = 0 }, cfg, "$1,000 at x10 (2% of the Bank)")
is("small", { loss = 450, bankAfter = 1000, leverage = 100, now = 0 }, cfg, "x100 but under BIG_MIN_LOSS")
is("small", { loss = 0, bankAfter = BANK, leverage = 100, now = 0 }, cfg, "a refunded liquidation (PARACHUTE)")
-- big: a share of the Bank, or x25 and up
is("big", { loss = 1000, bankAfter = BANK, leverage = 25, now = 0, draggedToday = 0 }, cfg, "$1,000 at x25")
is("big", { loss = 5000, bankAfter = BANK, leverage = 5, now = 0 }, cfg, "$5,000 at x5 (9% of the Bank)")
is("big", { loss = 1000, bankAfter = nil, leverage = 50, now = 0 }, cfg, "unknown Bank, x50")
is("small", { loss = 5000, bankAfter = nil, leverage = 5, now = 0 }, cfg, "unknown Bank, x5: the share cannot fire")
-- drag: big AND (20% of the Bank or x100), the worst of the day, the first drag
is("drag", { loss = 1000, bankAfter = BANK, leverage = 100, now = 0, worstToday = 0, draggedToday = 0 }, cfg, "$1,000 at x100, first of the day")
is("drag", { loss = 12000, bankAfter = 40000, leverage = 10, now = 0, worstToday = 3000, draggedToday = 0 }, cfg, "23% of the Bank, the worst so far")
is("big", { loss = 1000, bankAfter = BANK, leverage = 100, now = 0, worstToday = 4000, draggedToday = 0 }, cfg, "x100 but not their worst today")
is("big", { loss = 9000, bankAfter = BANK, leverage = 100, now = 0, worstToday = 4000, draggedToday = 1 }, cfg, "already dragged today")
is("big", { loss = 6000, bankAfter = BANK, leverage = 50, now = 0, worstToday = 0, draggedToday = 0 }, cfg, "x50, 11%: big, not a drag")
-- cooldown: never twice inside 60 s for one player
is("none", { loss = 9000, bankAfter = BANK, leverage = 100, now = 100, lastBeatAt = 50 }, cfg, "50 s after the last beat")
is("drag", { loss = 9000, bankAfter = BANK, leverage = 100, now = 111, lastBeatAt = 50, worstToday = 0, draggedToday = 0 }, cfg, "61 s after the last beat")
is("none", { loss = 300, bankAfter = BANK, leverage = 1, now = 10, lastBeatAt = 0 }, cfg, "a small one inside the cooldown")
-- a camera beat holds them: nothing
is("none", { loss = 9000, bankAfter = BANK, leverage = 100, now = 0, busy = "the elevator" }, cfg, "during the elevator")
-- force wins over everything (the dev panel)
is("drag", { loss = 0, now = 10, lastBeatAt = 0, busy = "the group photo", force = "drag" }, cfg, "forced drag")
is("small", { loss = 99999, now = 0, force = "small" }, cfg, "forced small")
-- garbage in: no crash, a small one
is("small", { loss = 0 / 0, bankAfter = 0 / 0, leverage = "x" }, cfg, "NaNs")
is("small", {}, {}, "empty input, empty config")

-- a whole day for one player at x100, $1,000 a go, 50 s apart: the first is
-- the drag, the next one inside the cooldown is nothing, after that big ones
do
	local mem = { worst = 0, dragged = 0, last = nil }
	local seq = {}
	for k = 0, 5 do
		local now = k * 50
		local input = { loss = 1000, bankAfter = BANK - k * 1000, leverage = 100, now = now,
			lastBeatAt = mem.last, worstToday = mem.worst, draggedToday = mem.dragged }
		local t = tier(input, cfg)
		mem.worst = math.max(mem.worst, input.loss)
		if t ~= "none" then mem.last = now end
		if t == "drag" then mem.dragged += 1 end
		table.insert(seq, t)
	end
	local got = table.concat(seq, " ")
	check(got == "drag none big none big none", "a day of x100 liquidations 50 s apart: " .. got)
end

print(("%d passed, %d failed"):format(passes, fails))
if fails > 0 then error("liquidation_check failed") end
