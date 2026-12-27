--!strict
--[[
	RetentionRules — S2 (2026-10-05). The arithmetic behind the reasons to
	come back: the UTC day, the ISO week, the login streak, the three daily
	challenges, the career rank, the badges earned from stats, the weekly
	score. PURE: no services, no Instances, no Config require — every
	function takes the Config tables it needs, so lune can run it
	(tools/retention_check.luau) and the client can use it for the menu card.

	The profile field it owns is `profile.retention` (Save: additive field,
	defaulted and sanitised here):

		{
		  login  = { last = <UTC day>, streak, best, total },
		  daily  = { day = <UTC day>, ids = { id, id, id }, prog = { [id] = n }, paid = { [id] = true } },
		  counts = { [event] = n },        -- lifetime counters for the badges
		  badges = { [key] = true },       -- EARNED (whatever the badge id is)
		  week   = { key = "2026W41", solo = <packed>, group = <packed> },
		}

	CLOCK ABUSE. Only the SERVER's os.time() ever reaches these functions
	(never a client value). A day earlier than the last one recorded (a server
	with a skewed clock, or a profile carried from one) pays nothing, resets
	nothing and rerolls nothing: time going backwards is never a reward.
]]

local RetentionRules = {}

local DAY = 86_400

-- ─────────────────────────────────────────────────────────────────────
-- calendar (UTC, proleptic Gregorian; Howard Hinnant's civil algorithms)
-- ─────────────────────────────────────────────────────────────────────
function RetentionRules.utcDay(now: number, daySeconds: number?): number
	return math.floor(now / (daySeconds or DAY))
end

-- days since 1970-01-01 -> y, m, d
local function civil(z: number): (number, number, number)
	z += 719468
	local era = (if z >= 0 then z else z - 146096) // 146097
	local doe = z - era * 146097
	local yoe = (doe - doe // 1460 + doe // 36524 - doe // 146096) // 365
	local y = yoe + era * 400
	local doy = doe - (365 * yoe + yoe // 4 - yoe // 100)
	local mp = (5 * doy + 2) // 153
	local d = doy - (153 * mp + 2) // 5 + 1
	local m = if mp < 10 then mp + 3 else mp - 9
	if m <= 2 then y += 1 end
	return y, m, d
end
RetentionRules._civil = civil

-- y, m, d -> days since 1970-01-01
local function daysFrom(y: number, m: number, d: number): number
	if m <= 2 then y -= 1 end
	local era = (if y >= 0 then y else y - 399) // 400
	local yoe = y - era * 400
	local mp = if m > 2 then m - 3 else m + 9
	local doy = (153 * mp + 2) // 5 + d - 1
	local doe = yoe * 365 + yoe // 4 - yoe // 100 + doy
	return era * 146097 + doe - 719468
end
RetentionRules._daysFrom = daysFrom

-- ISO 8601 week of a UTC time: (isoYear, week). Weeks start on Monday and
-- week 1 holds the year's first Thursday.
function RetentionRules.isoWeek(now: number): (number, number)
	local d = math.floor(now / DAY)
	local wd = (d + 3) % 7            -- 0 = Monday (1970-01-01 was a Thursday)
	local thursday = d - wd + 3
	local y = civil(thursday)
	local jan1 = daysFrom(y, 1, 1)
	return y, (thursday - jan1) // 7 + 1
end

function RetentionRules.weekKey(now: number): string
	local y, w = RetentionRules.isoWeek(now)
	return ("%dW%02d"):format(y, w)
end

-- seconds until the next UTC midnight (for the card's "resets in")
function RetentionRules.secondsToReset(now: number, daySeconds: number?): number
	local ds = daySeconds or DAY
	return ds - (now % ds)
end

-- ─────────────────────────────────────────────────────────────────────
-- the profile field
-- ─────────────────────────────────────────────────────────────────────
function RetentionRules.defaultState(): any
	return {
		login = { last = 0, streak = 0, best = 0, total = 0 },
		daily = { day = 0, ids = {}, prog = {}, paid = {} },
		counts = {},
		badges = {},
		week = { key = "", solo = 0, group = 0 },
		career = {},   -- OCT6 CAREER: [rankId] = true once its reward is claimed
	}
end

local function nonNeg(v: any, cap: number?): number?
	if type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then return nil end
	local n = math.max(math.floor(v), 0)
	if cap then n = math.min(n, cap) end
	return n
end

local function key(v: any, maxLen: number): string?
	if type(v) ~= "string" or #v == 0 or #v > maxLen then return nil end
	if v:find("[^%w_]") then return nil end
	return v
end

--[[
	A stored state is UNTRUSTED (older schema, half-written, hand-edited).
	Every field is rebuilt from the default and only copied when it is the
	right shape. Unknown keys are dropped; counters are capped.
]]
function RetentionRules.sanitise(raw: any): any
	local s = RetentionRules.defaultState()
	if type(raw) ~= "table" then return s end

	if type(raw.login) == "table" then
		s.login.last = nonNeg(raw.login.last, 10_000_000) or 0
		s.login.streak = nonNeg(raw.login.streak, 100_000) or 0
		s.login.best = nonNeg(raw.login.best, 100_000) or 0
		s.login.total = nonNeg(raw.login.total, 10_000_000) or 0
	end

	if type(raw.daily) == "table" then
		s.daily.day = nonNeg(raw.daily.day, 10_000_000) or 0
		if type(raw.daily.ids) == "table" then
			for i = 1, 6 do
				local id = key(raw.daily.ids[i], 32)
				if id then table.insert(s.daily.ids, id) end
			end
		end
		if type(raw.daily.prog) == "table" then
			for _, id in ipairs(s.daily.ids) do
				local n = nonNeg(raw.daily.prog[id], 1_000)
				if n and n > 0 then s.daily.prog[id] = n end
			end
		end
		if type(raw.daily.paid) == "table" then
			for _, id in ipairs(s.daily.ids) do
				if raw.daily.paid[id] == true then s.daily.paid[id] = true end
			end
		end
	end

	if type(raw.counts) == "table" then
		local n = 0
		for k, v in pairs(raw.counts) do
			local kk = key(k, 32)
			local vv = nonNeg(v, 100_000_000)
			if kk and vv and vv > 0 then
				s.counts[kk] = vv
				n += 1
				if n >= 64 then break end
			end
		end
	end

	if type(raw.badges) == "table" then
		local n = 0
		for k, v in pairs(raw.badges) do
			local kk = key(k, 32)
			if kk and v == true then
				s.badges[kk] = true
				n += 1
				if n >= 64 then break end
			end
		end
	end

	if type(raw.week) == "table" then
		local wk = raw.week.key
		if type(wk) == "string" and #wk <= 10 and wk:match("^%d%d%d%dW%d%d$") then
			s.week.key = wk
			s.week.solo = nonNeg(raw.week.solo, 9e15) or 0
			s.week.group = nonNeg(raw.week.group, 9e15) or 0
		end
	end

	-- OCT6 CAREER: claimed rank rewards (ids only, true only)
	if type(raw.career) == "table" then
		local n = 0
		for k, v in pairs(raw.career) do
			local kk = key(k, 16)
			if kk and v == true then
				s.career[kk] = true
				n += 1
				if n >= 32 then break end
			end
		end
	end

	return s
end

-- ─────────────────────────────────────────────────────────────────────
-- the login streak
-- ─────────────────────────────────────────────────────────────────────
function RetentionRules.streakCash(cfg: any, streak: number): number
	local ladder = cfg and cfg.STREAK_CASH or {}
	if #ladder == 0 or streak <= 0 then return 0 end
	return ladder[math.min(streak, #ladder)] or 0
end

--[[
	Today's login. Returns (cash, status):
	  "first"     no login on record: streak 1
	  "next"      yesterday was the last one: streak + 1
	  "reset"     a day or more was missed: streak back to 1
	  "already"   today was already paid: nothing
	  "backwards" today is EARLIER than the last one: nothing, nothing reset
	Mutates `state.login` only when it pays.
]]
function RetentionRules.claimLogin(state: any, now: number, cfg: any): (number, string)
	local L = state.login
	local today = RetentionRules.utcDay(now, cfg and cfg.DAY_SECONDS)
	local status
	if L.last == 0 then
		status = "first"
		L.streak = 1
	elseif today == L.last then
		return 0, "already"
	elseif today < L.last then
		return 0, "backwards"
	elseif today == L.last + 1 then
		status = "next"
		L.streak += 1
	else
		status = "reset"
		L.streak = 1
	end
	L.last = today
	L.total += 1
	if L.streak > L.best then L.best = L.streak end
	return RetentionRules.streakCash(cfg, L.streak), status
end

-- The streak as the menu should show it TODAY: a streak whose last day is
-- older than yesterday is already broken, whatever the stored number says.
function RetentionRules.liveStreak(state: any, now: number, cfg: any): number
	local L = state and state.login
	if type(L) ~= "table" then return 0 end
	local today = RetentionRules.utcDay(now, cfg and cfg.DAY_SECONDS)
	if L.last == today or L.last == today - 1 then return L.streak end
	return 0
end

-- ─────────────────────────────────────────────────────────────────────
-- the daily challenges
-- ─────────────────────────────────────────────────────────────────────
function RetentionRules.challengeById(cfg: any, id: any): any
	for _, c in ipairs(cfg and cfg.POOL or {}) do
		if c.id == id then return c end
	end
	return nil
end

-- A small deterministic generator (Park–Miller), so the same player gets the
-- same three on the same UTC day on every server, and nobody can reroll by
-- rejoining. Not Random.new: lune has to run this too.
local function lcg(seed: number): () -> number
	local s = seed % 2147483647
	if s <= 0 then s += 2147483646 end
	return function(): number
		s = (s * 16807) % 2147483647
		return s
	end
end

function RetentionRules.pickDaily(cfg: any, userId: number, day: number): { string }
	local pool = {}
	for _, c in ipairs(cfg and cfg.POOL or {}) do table.insert(pool, c.id) end
	local want = math.min(tonumber(cfg and cfg.CHALLENGES_PER_DAY) or 3, #pool)
	local rnd = lcg(day * 7919 + (math.abs(math.floor(userId)) % 1_000_003) * 31 + 17)
	for _ = 1, 3 do rnd() end
	local out = {}
	for _ = 1, want do
		local j = (rnd() % #pool) + 1
		table.insert(out, table.remove(pool, j) :: string)
	end
	return out
end

-- Make sure `state.daily` is today's. True when it was rerolled.
function RetentionRules.ensureDaily(state: any, userId: number, now: number, cfg: any): boolean
	local D = state.daily
	local today = RetentionRules.utcDay(now, cfg and cfg.DAY_SECONDS)
	local valid = #D.ids > 0
	for _, id in ipairs(D.ids) do
		if not RetentionRules.challengeById(cfg, id) then valid = false end
	end
	if D.day == today and valid then return false end
	if D.day > today and valid then return false end   -- time went backwards: keep what is there
	state.daily = { day = today, ids = RetentionRules.pickDaily(cfg, userId, today), prog = {}, paid = {} }
	return true
end

--[[
	Count `amount` of `event` towards today's challenges. Returns the list of
	challenge rows that COMPLETED on this call (each exactly once: `paid` is
	set here, and the caller pays). Rolls the day over first.
]]
function RetentionRules.progress(state: any, userId: number, now: number, cfg: any, event: string, amount: number?): { any }
	RetentionRules.ensureDaily(state, userId, now, cfg)
	local D = state.daily
	local n = math.max(math.floor(tonumber(amount) or 1), 1)
	local done = {}
	for _, id in ipairs(D.ids) do
		local c = RetentionRules.challengeById(cfg, id)
		if c and c.event == event and not D.paid[id] then
			local p = math.min((D.prog[id] or 0) + n, c.target)
			D.prog[id] = p
			if p >= c.target then
				D.paid[id] = true
				table.insert(done, c)
			end
		end
	end
	return done
end

-- ─────────────────────────────────────────────────────────────────────
-- the career
-- ─────────────────────────────────────────────────────────────────────
-- (index, row, nextRow?) for lifetime stats { daysSurvived, lifetimeCash }
function RetentionRules.rankFor(ranks: any, stats: any): (number, any, any)
	local days = (type(stats) == "table" and tonumber(stats.daysSurvived)) or 0
	local cash = (type(stats) == "table" and tonumber(stats.lifetimeCash)) or 0
	local idx = 1
	for i, r in ipairs(ranks or {}) do
		if days >= (r.days or 0) and cash >= (r.cash or 0) then idx = i else break end
	end
	local list = ranks or {}
	return idx, list[idx], list[idx + 1]
end

-- OCT6 CAREER: one reward per rank (Config.CAREER_REWARDS), claimed once.
-- The state of rank `rankId` for this player:
--   "claimed"  its reward is already paid
--   "ready"    the rank is reached and the reward is waiting
--   "locked"   not at that rank yet
--   "none"     the rank exists but has no reward
--   "unknown"  no such rank
function RetentionRules.careerStatus(state: any, ranks: any, rewards: any, stats: any, rankId: any): string
	if type(rankId) ~= "string" then return "unknown" end
	local at = 0
	for i, r in ipairs(ranks or {}) do
		if r.id == rankId then at = i end
	end
	if at == 0 then return "unknown" end
	if type(rewards) ~= "table" or type(rewards[rankId]) ~= "table" then return "none" end
	local claimed = type(state) == "table" and type(state.career) == "table" and state.career[rankId] == true
	if claimed then return "claimed" end
	local idx = RetentionRules.rankFor(ranks, stats)
	return if idx >= at then "ready" else "locked"
end

-- Claim it. Marks it claimed BEFORE returning the reward, so a second call
-- (a double click, a second server) can never pay twice. Returns
-- (rewardRow?, status) with status from careerStatus, or "ok".
function RetentionRules.claimCareer(state: any, ranks: any, rewards: any, stats: any, rankId: any): (any, string)
	local st = RetentionRules.careerStatus(state, ranks, rewards, stats, rankId)
	if st ~= "ready" then return nil, st end
	if type(state.career) ~= "table" then state.career = {} end
	state.career[rankId] = true
	return rewards[rankId], "ok"
end

-- ─────────────────────────────────────────────────────────────────────
-- badges that follow from stats alone (retroactive: checked on every join)
-- ─────────────────────────────────────────────────────────────────────
function RetentionRules.statBadges(stats: any, state: any, ranks: any): { string }
	local out = { "WELCOME" }
	local days = (type(stats) == "table" and tonumber(stats.daysSurvived)) or 0
	if days >= 1 then table.insert(out, "FIRST_DAY") end
	if days >= 7 then table.insert(out, "SEVEN_QUOTAS") end
	local best = state and state.login and state.login.best or 0
	if best >= 7 then table.insert(out, "STREAK_7") end
	local idx = RetentionRules.rankFor(ranks, stats)
	local vp = 0
	for i, r in ipairs(ranks or {}) do
		if r.id == "VP" then vp = i end
	end
	if vp > 0 and idx >= vp then table.insert(out, "RANK_VP") end
	return out
end

-- ─────────────────────────────────────────────────────────────────────
-- the weekly boards (same packing as Save's best-run boards: days high,
-- bank in the low ten digits, so OrderedDataStore can sort one integer)
-- ─────────────────────────────────────────────────────────────────────
local BANK_SLOT = 10_000_000_000
function RetentionRules.packScore(days: number, bank: number): number
	return math.floor(math.max(days, 0)) * BANK_SLOT + math.clamp(math.floor(bank), 0, BANK_SLOT - 1)
end
function RetentionRules.unpackScore(v: number): (number, number)
	local days = math.floor(v / BANK_SLOT)
	return days, v - days * BANK_SLOT
end

--[[
	Record a finished run against this ISO week. Returns the packed score to
	push (or nil when it did not beat this week's best). A new week starts
	both modes from zero.
]]
function RetentionRules.weekRecord(state: any, now: number, mode: string, days: number, bank: number): number?
	local wk = RetentionRules.weekKey(now)
	if state.week.key ~= wk then
		state.week = { key = wk, solo = 0, group = 0 }
	end
	if days <= 0 then return nil end
	local m = if mode == "solo" then "solo" else "group"
	local score = RetentionRules.packScore(days, bank)
	if score > (state.week[m] or 0) then
		state.week[m] = score
		return score
	end
	return nil
end

-- What an invite's LaunchData carries, and how it is read back. Kept here
-- so the client that writes it and the server that reads it cannot drift.
local INVITE_PREFIX = "party:"
function RetentionRules.inviteData(code: string): string
	return INVITE_PREFIX .. code
end
function RetentionRules.inviteCode(data: any, length: number, alphabet: string): string?
	if type(data) ~= "string" or #data > 200 then return nil end
	if data:sub(1, #INVITE_PREFIX) ~= INVITE_PREFIX then return nil end
	local code = data:sub(#INVITE_PREFIX + 1):upper()
	if #code ~= length then return nil end
	for i = 1, #code do
		if not alphabet:find(code:sub(i, i), 1, true) then return nil end
	end
	return code
end

-- ─────────────────────────────────────────────────────────────────────
-- OCT6 RUNS WON (2026-10-07, owner's call): the lifetime Cash board ties at
-- the cap, so RUNS WON (runs cashed out = reached THE LEAVING DO / CASHOUT)
-- breaks the tie. An OrderedDataStore entry is ONE integer, so the tiebreak
-- is packed into the low three digits:
--
--     stored = min(lifetimeCash, LIFETIME_CASH_MAX) * 1000 + min(runsWon, 999)
--
-- Sorting the stored integer = cash first, then runs won. LIFETIME_CASH_MAX
-- is 9e12 ($9 trillion), so the largest stored value is 9e15 + 999, below
-- 2^53 (9.007e15: every integer exact in a Luau number) and far below the
-- DataStore's int64 limit. A run pays thousands, not trillions.
--
-- The VERSION MARKER is the store itself: packed values live ONLY in the new
-- store (Save's LIFETIME_V2_NAME, "BrokeStreetLifetime_v2"); the old store
-- ("..._v1") keeps raw lifetime Cash (still written, so a rollback build
-- reads a correct board). Magnitude cannot tell the two apart ($5M raw and
-- $5K packed are the same integer), so nothing ever guesses from size.
-- ─────────────────────────────────────────────────────────────────────
local WON_SLOT = 1000
local WON_MAX = WON_SLOT - 1
RetentionRules.LIFETIME_CASH_MAX = 9_000_000_000_000
RetentionRules.WON_MAX = WON_MAX

function RetentionRules.packLifetime(cash: number, won: number): number
	local c = math.clamp(math.floor(tonumber(cash) or 0), 0, RetentionRules.LIFETIME_CASH_MAX)
	local w = math.clamp(math.floor(tonumber(won) or 0), 0, WON_MAX)
	return c * WON_SLOT + w
end

-- (cash, runsWon) from a v2 (packed) value
function RetentionRules.unpackLifetime(v: number): (number, number)
	local n = math.max(math.floor(tonumber(v) or 0), 0)
	local cash = math.floor(n / WON_SLOT)
	return cash, n - cash * WON_SLOT
end

--[[
	The lifetime page from both stores. `packed` = v2 entries
	({ key, value } as GetCurrentPage gives them), `raw` = v1 entries (value =
	plain lifetime Cash). A player in v2 is read from v2 only; a v1-only
	player (not seen since this build) shows with won = nil (unknown, sorts
	as 0). Sorted cash desc, then runs won desc, then userId asc (stable).
	Returns { { userId, cash, won } } trimmed to `top`.
]]
function RetentionRules.mergeLifetime(packed: any, raw: any, top: number): { any }
	local byId: { [number]: any } = {}
	local out = {}
	for _, e in ipairs(type(packed) == "table" and packed or {}) do
		local uid = tonumber(e.key)
		if uid and not byId[uid] then
			local cash, won = RetentionRules.unpackLifetime(e.value)
			local r = { userId = uid, cash = cash, won = won }
			byId[uid] = r
			table.insert(out, r)
		end
	end
	for _, e in ipairs(type(raw) == "table" and raw or {}) do
		local uid = tonumber(e.key)
		if uid and not byId[uid] then
			local r = { userId = uid, cash = math.max(math.floor(tonumber(e.value) or 0), 0), won = nil }
			byId[uid] = r
			table.insert(out, r)
		end
	end
	table.sort(out, function(a, b)
		if a.cash ~= b.cash then return a.cash > b.cash end
		local aw, bw = a.won or 0, b.won or 0
		if aw ~= bw then return aw > bw end
		return a.userId < b.userId
	end)
	while #out > top do table.remove(out) end
	return out
end

--[[
	Runs won, derived from a saved history (for profiles from before
	stats.runsWon existed). A row with `won` set says so itself; an older
	row counts as won when its days reached the difficulty's full run
	(`daysFor(difficultyId)`): a cash-out survives every day, a collapse
	never does. History is capped, so this is a lower bound — never more.
]]
function RetentionRules.runsWonFromHistory(history: any, daysFor: (string) -> number): number
	local n = 0
	for _, h in ipairs(type(history) == "table" and history or {}) do
		if type(h) == "table" then
			if h.won == true then
				n += 1
			elseif h.won == nil then
				local need = tonumber(daysFor(tostring(h.difficulty or ""))) or 0
				local d = tonumber(h.days) or 0
				if need > 0 and d == d and d >= need then n += 1 end
			end
		end
	end
	return n
end

return RetentionRules
