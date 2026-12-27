-- lune run tools/retention_check.luau
-- S2 (2026-10-05): logic checks for src/shared/RetentionRules.luau with a fake
-- clock and fake config. No Roblox, no profiles, nothing written anywhere.
local R = require("../src/shared/RetentionRules")

local fails, passes = 0, 0
local function check(cond, msg)
	if cond then passes += 1 else fails += 1; print("FAIL " .. msg) end
end
local function eq(a, b, msg)
	check(a == b, ("%s: got %s, want %s"):format(msg, tostring(a), tostring(b)))
end

local DAY = 86400
local function at(y, m, d, h)
	return R._daysFrom(y, m, d) * DAY + (h or 12) * 3600
end

-- ── calendar ──
eq(R._daysFrom(1970, 1, 1), 0, "epoch")
local y, m, d = R._civil(R._daysFrom(2026, 10, 5))
eq(("%d-%d-%d"):format(y, m, d), "2026-10-5", "civil round trip")
eq(R.weekKey(at(2026, 10, 5)), "2026W41", "2026-10-05 is ISO week 41")
eq(R.weekKey(at(2026, 10, 4)), "2026W40", "the Sunday before is week 40")
eq(R.weekKey(at(2021, 1, 1)), "2020W53", "2021-01-01 belongs to 2020W53")
eq(R.weekKey(at(2024, 12, 30)), "2025W01", "2024-12-30 belongs to 2025W01")
eq(R.weekKey(at(2026, 1, 1)), "2026W01", "2026-01-01 (Thursday) is 2026W01")
eq(R.utcDay(at(2026, 10, 5, 0) ), R.utcDay(at(2026, 10, 5, 23)), "same UTC day at 00 and 23")
eq(R.secondsToReset(at(2026, 10, 5, 23)), 3600, "an hour to midnight")

-- ── config ──
local cfg = {
	DAY_SECONDS = DAY,
	STREAK_CASH = { 100, 200, 300 },
	CHALLENGES_PER_DAY = 3,
	POOL = {
		{ id = "A", event = "closeGreen", target = 2, cash = 10 },
		{ id = "B", event = "bullRub", target = 1, cash = 20 },
		{ id = "C", event = "quota", target = 1, cash = 30 },
		{ id = "D", event = "bossWon", target = 1, cash = 40 },
		{ id = "E", event = "bigClose", target = 1, cash = 50 },
	},
}

-- ── login streak ──
local s = R.defaultState()
local t0 = at(2026, 10, 5, 9)
local cash, st = R.claimLogin(s, t0, cfg)
eq(st, "first", "first login"); eq(cash, 100, "day 1 pays 100"); eq(s.login.streak, 1, "streak 1")
cash, st = R.claimLogin(s, t0 + 3600, cfg)
eq(st, "already", "same day again"); eq(cash, 0, "same day pays nothing")
cash, st = R.claimLogin(s, t0 + DAY, cfg)
eq(st, "next", "next day"); eq(cash, 200, "day 2 pays 200"); eq(s.login.streak, 2, "streak 2")
cash = R.claimLogin(s, t0 + 2 * DAY, cfg); eq(cash, 300, "day 3 pays 300")
cash = R.claimLogin(s, t0 + 3 * DAY, cfg); eq(cash, 300, "past the ladder the last value repeats")
eq(s.login.best, 4, "best streak 4")
cash, st = R.claimLogin(s, t0 + 1 * DAY, cfg)
eq(st, "backwards", "clock went back"); eq(cash, 0, "backwards pays nothing"); eq(s.login.streak, 4, "backwards resets nothing")
cash, st = R.claimLogin(s, t0 + 6 * DAY, cfg)
eq(st, "reset", "missed two days"); eq(cash, 100, "reset pays day 1"); eq(s.login.streak, 1, "streak back to 1")
eq(s.login.best, 4, "best survives a reset"); eq(s.login.total, 5, "five paid logins")
eq(R.liveStreak(s, t0 + 7 * DAY, cfg), 1, "yesterday's streak still live today")
eq(R.liveStreak(s, t0 + 8 * DAY, cfg), 0, "a missed day shows 0 before the claim")
-- just before / after UTC midnight
local s2 = R.defaultState()
R.claimLogin(s2, at(2026, 10, 5, 23) + 3599, cfg)
cash, st = R.claimLogin(s2, at(2026, 10, 6, 0), cfg)
eq(st, "next", "one second past midnight is the next day")

-- ── daily challenges ──
local a = R.pickDaily(cfg, 123, 20000)
local b = R.pickDaily(cfg, 123, 20000)
eq(#a, 3, "three a day")
eq(table.concat(a, ","), table.concat(b, ","), "same player same day: same three")
local seen = {}
for _, id in ipairs(a) do check(not seen[id], "no duplicate " .. id); seen[id] = true end
local differs = false
for dd = 20001, 20010 do
	if table.concat(R.pickDaily(cfg, 123, dd), ",") ~= table.concat(a, ",") then differs = true end
end
check(differs, "the three change across days")

local s3 = R.defaultState()
s3.daily = { day = R.utcDay(t0), ids = { "A", "B", "C" }, prog = {}, paid = {} }
local done = R.progress(s3, 1, t0, cfg, "closeGreen")
eq(#done, 0, "1 of 2 is not done")
done = R.progress(s3, 1, t0, cfg, "closeGreen")
eq(#done, 1, "2 of 2 completes"); eq(done[1].id, "A", "it is A")
done = R.progress(s3, 1, t0, cfg, "closeGreen")
eq(#done, 0, "a completed challenge never pays twice")
eq(s3.daily.prog.A, 2, "progress capped at the target")
done = R.progress(s3, 1, t0, cfg, "bossWon")
eq(#done, 0, "an event that is not today's counts for nothing")
done = R.progress(s3, 1, t0 + DAY, cfg, "bullRub")
eq(s3.daily.day, R.utcDay(t0 + DAY), "progress rolls the day over")
eq(s3.daily.paid.A, nil, "yesterday's paid flags are gone")
-- backwards does not reroll
local s4 = R.defaultState()
R.ensureDaily(s4, 5, t0 + DAY, cfg)
local ids = table.concat(s4.daily.ids, ",")
check(not R.ensureDaily(s4, 5, t0, cfg), "an earlier clock does not reroll")
eq(table.concat(s4.daily.ids, ","), ids, "the three are kept")

-- ── sanitise ──
local clean = R.sanitise({
	login = { last = 0 / 0, streak = -5, best = 3.7, total = math.huge },
	daily = { day = 20000, ids = { "A", "bad id!", 7, "B" }, prog = { A = 1e12, B = -1, Z = 3 }, paid = { A = true, Z = true } },
	counts = { closeGreen = 4, ["x y"] = 2, neg = -3 },
	badges = { WELCOME = true, NOPE = "yes" },
	week = { key = "2026W41", solo = 5, group = "x" },
	extra = "dropped",
})
eq(clean.login.last, 0, "NaN last -> 0"); eq(clean.login.streak, 0, "negative streak -> 0")
eq(clean.login.best, 3, "floored"); eq(clean.login.total, 0, "inf -> 0")
eq(#clean.daily.ids, 2, "bad ids dropped"); eq(clean.daily.prog.A, 1000, "progress capped")
eq(clean.daily.prog.B, nil, "negative progress dropped"); eq(clean.daily.paid.Z, nil, "paid only for today's ids")
eq(clean.counts.closeGreen, 4, "counts kept"); eq(clean.counts["x y"], nil, "bad count key dropped")
eq(clean.badges.WELCOME, true, "badge kept"); eq(clean.badges.NOPE, nil, "non-true badge dropped")
eq(clean.week.solo, 5, "week kept"); eq(clean.week.group, 0, "bad week value -> 0")
eq(clean.extra, nil, "unknown key dropped")
local blank = R.sanitise(nil)
eq(blank.login.streak, 0, "nil -> default")

-- ── rank ──
local ranks = {
	{ id = "INTERN", days = 0, cash = 0 }, { id = "ANALYST", days = 3, cash = 10000 },
	{ id = "VP", days = 25, cash = 150000 }, { id = "PARTNER", days = 200, cash = 2500000 },
}
local i, row, nx = R.rankFor(ranks, { daysSurvived = 0, lifetimeCash = 0 })
eq(row.id, "INTERN", "new player is an intern"); eq(nx.id, "ANALYST", "next is analyst")
i, row = R.rankFor(ranks, { daysSurvived = 30, lifetimeCash = 20000 })
eq(row.id, "ANALYST", "both requirements: days alone is not VP")
i, row, nx = R.rankFor(ranks, { daysSurvived = 999, lifetimeCash = 9e9 })
eq(row.id, "PARTNER", "partner"); eq(nx, nil, "nothing after partner")
local sb = R.statBadges({ daysSurvived = 30, lifetimeCash = 200000 }, { login = { best = 7 } }, ranks)
eq(table.concat(sb, ","), "WELCOME,FIRST_DAY,SEVEN_QUOTAS,STREAK_7,RANK_VP", "stat badges")

-- ── OCT6 CAREER: rank rewards, claimed once ──
local rewards = { INTERN = { item = "FERN" }, ANALYST = { cash = 100 }, PARTNER = { cash = 9 } }
local sc = R.defaultState()
local rookie = { daysSurvived = 0, lifetimeCash = 0 }
local analyst = { daysSurvived = 3, lifetimeCash = 10000 }
eq(R.careerStatus(sc, ranks, rewards, rookie, "INTERN"), "ready", "intern reward is ready on day one")
eq(R.careerStatus(sc, ranks, rewards, rookie, "ANALYST"), "locked", "analyst is locked for a rookie")
eq(R.careerStatus(sc, ranks, rewards, rookie, "VP"), "none", "a rank with no reward")
eq(R.careerStatus(sc, ranks, rewards, rookie, "CEO"), "unknown", "no such rank")
eq(R.careerStatus(sc, ranks, rewards, rookie, 5), "unknown", "a non-string rank")
local rw, cst = R.claimCareer(sc, ranks, rewards, rookie, "ANALYST")
eq(cst, "locked", "cannot claim a locked rank"); eq(rw, nil, "nothing paid")
eq(sc.career.ANALYST, nil, "and nothing marked")
rw, cst = R.claimCareer(sc, ranks, rewards, analyst, "ANALYST")
eq(cst, "ok", "claim at rank"); eq(rw and rw.cash, 100, "the reward row")
rw, cst = R.claimCareer(sc, ranks, rewards, analyst, "ANALYST")
eq(cst, "claimed", "a second claim is refused"); eq(rw, nil, "and pays nothing")
rw, cst = R.claimCareer(sc, ranks, rewards, analyst, "INTERN")
eq(cst, "ok", "an earlier rank is still claimable afterwards")
local sc2 = R.sanitise({ career = { ANALYST = true, INTERN = "yes", ["bad id"] = true } })
eq(sc2.career.ANALYST, true, "claimed rank survives sanitise")
eq(sc2.career.INTERN, nil, "non-true dropped"); eq(sc2.career["bad id"], nil, "bad key dropped")
eq(next(R.sanitise(nil).career), nil, "fresh profile has no claims")

-- ── weekly ──
local s5 = R.defaultState()
local w1 = at(2026, 10, 5)
check(R.weekRecord(s5, w1, "solo", 3, 500) ~= nil, "first solo run of the week records")
eq(R.weekRecord(s5, w1, "solo", 2, 9e6), nil, "fewer days does not beat it")
check(R.weekRecord(s5, w1, "solo", 3, 600) ~= nil, "same days, more bank beats it")
eq(R.weekRecord(s5, w1, "solo", 0, 1e6), nil, "a zero-day run never records")
local dd, bk = R.unpackScore(s5.week.solo)
eq(dd, 3, "unpack days"); eq(bk, 600, "unpack bank")
check(R.weekRecord(s5, w1 + 7 * DAY, "solo", 1, 1) ~= nil, "a new week starts from zero")
eq(s5.week.key, "2026W42", "week key moved")

-- ── invites ──
local A = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
eq(R.inviteCode(R.inviteData("ABC234"), 6, A), "ABC234", "invite round trip")
eq(R.inviteCode("party:abc234", 6, A), "ABC234", "lower case accepted")
eq(R.inviteCode("party:ABC10O", 6, A), nil, "bad alphabet rejected")
eq(R.inviteCode("party:ABC2345", 6, A), nil, "wrong length rejected")
eq(R.inviteCode("lobby:ABC234", 6, A), nil, "wrong prefix rejected")
eq(R.inviteCode(42, 6, A), nil, "non-string rejected")
eq(R.inviteCode(string.rep("x", 300), 6, A), nil, "long string rejected")

-- ── OCT6 RUNS WON: the lifetime board's packed tiebreak ──
local pc, pw = R.unpackLifetime(R.packLifetime(1_234_567, 42))
eq(pc, 1_234_567, "lifetime pack round trip: cash"); eq(pw, 42, "lifetime pack round trip: won")
pc, pw = R.unpackLifetime(R.packLifetime(0, 0))
eq(pc, 0, "zero cash"); eq(pw, 0, "zero won")
pc, pw = R.unpackLifetime(R.packLifetime(500, 5000))
eq(pc, 500, "won past the cap leaves cash alone"); eq(pw, R.WON_MAX, "won clamps to 999")
check(R.packLifetime(1000, 3) > R.packLifetime(1000, 2), "same cash: more runs won ranks higher")
check(R.packLifetime(1001, 0) > R.packLifetime(1000, 999), "more cash beats any number of wins")
local top = R.packLifetime(R.LIFETIME_CASH_MAX * 10, 999)
check(top < 2 ^ 53, "the largest packed value stays below 2^53")
pc, pw = R.unpackLifetime(top)
eq(pc, R.LIFETIME_CASH_MAX, "cash clamps to LIFETIME_CASH_MAX"); eq(pw, 999, "won at the cap")
pc, pw = R.unpackLifetime(R.packLifetime(R.LIFETIME_CASH_MAX, 998))
eq(pc, R.LIFETIME_CASH_MAX, "exact at the cap: cash"); eq(pw, 998, "exact at the cap: won")
local m = R.mergeLifetime(
	{ { key = "1", value = R.packLifetime(5000, 1) }, { key = "2", value = R.packLifetime(5000, 7) } },
	{ { key = "3", value = 5_000_000 }, { key = "2", value = 4000 }, { key = "4", value = 5000 } },
	10)
eq(#m, 4, "merged: one row per player")
eq(m[1].userId, 3, "an old un-encoded v1 value reads as plain Cash ($5M ranks first)")
eq(m[1].cash, 5_000_000, "old v1 value: cash"); eq(m[1].won, nil, "old v1 value: won unknown")
eq(m[2].userId, 2, "tie at $5K: 7 wins first"); eq(m[2].cash, 5000, "v2 row wins over the same player's v1 row")
eq(m[3].userId, 1, "tie at $5K: 1 win second")
eq(m[4].userId, 4, "tie at $5K: unknown wins (v1) sorts as 0, last")
eq(#R.mergeLifetime(m, {}, 2), 0, "rows without key/value are ignored")
eq(#R.mergeLifetime({ { key = "9", value = 1 } , { key = "8", value = 2 }, { key = "7", value = 3 } }, {}, 2), 2, "trimmed to top")
local daysFor = function(id) return if id == "Intern" then 5 else 7 end
eq(R.runsWonFromHistory({
	{ days = 5, difficulty = "Intern" },           -- full Intern run: won
	{ days = 6, difficulty = "Broker" },           -- collapsed day 7: lost
	{ days = 7, difficulty = "Broker" },           -- won
	{ days = 9, difficulty = "Broker", won = false }, -- says lost: lost
	{ days = 1, difficulty = "Broker", won = true },  -- says won: won
}, daysFor), 3, "runs won derived from an old history")
eq(R.runsWonFromHistory(nil, daysFor), 0, "no history: 0")

print(("retention_check: %d passed, %d failed"):format(passes, fails))
if fails > 0 then error("retention_check failed") end
