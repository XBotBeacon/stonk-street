--!nonstrict
--[[
	Retention — S2 (2026-10-05). Services/Retention and shared/RetentionRules,
	OFFLINE: every test builds its own Retention with a FAKE save (an
	in-memory profile table), FAKE players (plain tables), a FAKE clock, a
	FAKE BadgeService, a FAKE group check and FAKE OrderedDataStores. Nothing
	here reads or writes a real profile, a real badge or a real board, and
	`start()` is never called (it would hook the real Save and Players).

	The read-only checks at the end look at the live services (the Save
	default has the field, the Wardrobe built the lanyard, Main installed
	Retention) and write nothing.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rules = require(Shared:WaitForChild("RetentionRules"))

local DAY = 86400

local function retentionModule(t)
	local server = ServerScriptService:FindFirstChild("Server")
	local services = server and server:FindFirstChild("Services")
	local m = services and services:FindFirstChild("Retention")
	if not m then t.skip("Services/Retention is not in this build") end
	return require(m)
end

-- A fake player: the parts of Player that Retention touches.
local function fakePlayer(name, userId, launchData)
	local attrs = {}
	local p = { Name = name, UserId = userId, DisplayName = name, Parent = workspace }
	function p:GetAttribute(k) return attrs[k] end
	function p:SetAttribute(k, v) attrs[k] = v end
	function p:GetJoinData() return { LaunchData = launchData } end
	return p
end

-- A fake Save: one profile per fake player, and a log of what was called.
local function fakeSave()
	local s = { profiles = {}, cashLog = {}, syncs = 0, dirtyN = 0, listeners = {} }
	function s:get(plr) return self.profiles[plr.UserId] end
	function s:_dirty(_uid) self.dirtyN += 1 end
	function s:sync(plr)
		self.syncs += 1
		for _, fn in ipairs(self.listeners) do fn(plr) end
	end
	function s:onChanged(fn) table.insert(self.listeners, fn) end
	function s:addCash(plr, n, why)
		local p = self.profiles[plr.UserId]
		p.cash += n
		p.stats.lifetimeCash += n
		table.insert(self.cashLog, { n = n, why = why })
		self:sync(plr)
		return p.cash
	end
	function s:setPassOwnership(fn) self.passOwnership = fn end
	function s:awardRun(_plr, _summary) return 123 end
	function s:handleRequest(_plr, action, _req) return { ok = true, from = "save", action = action } end
	function s:_nameFor(uid) return "User" .. tostring(uid) end
	-- OCT6 CAREER: the claim grants items through this
	function s:grantCosmetics(plr, ids, _why)
		local p = self.profiles[plr.UserId]
		local n = 0
		for _, id in ipairs(ids) do
			if not p.cosmetics[id] then p.cosmetics[id] = true; n += 1 end
		end
		if n > 0 then self:sync(plr) end
		return n
	end
	function s:add(plr)
		self.profiles[plr.UserId] = {
			cash = 0,
			cosmetics = {},
			stats = { daysSurvived = 0, lifetimeCash = 0, runs = 0 },
			equipped = {},
			retention = Rules.defaultState(),
		}
		return self.profiles[plr.UserId]
	end
	return s
end

-- A fake BadgeService that records awards.
local function fakeBadges(has)
	local b = { awarded = {}, asked = 0 }
	function b:UserHasBadgeAsync(_uid, id) self.asked += 1; return has and has[id] == true end
	function b:AwardBadge(uid, id) table.insert(self.awarded, { uid = uid, id = id }); return true end
	return b
end

-- A fake OrderedDataStore.
local function fakeStore()
	local st = { data = {} }
	function st:UpdateAsync(key, fn)
		local v = fn(self.data[key])
		if v ~= nil then self.data[key] = v end
		return v
	end
	function st:GetSortedAsync(_asc, n)
		local rows = {}
		for k, v in pairs(self.data) do table.insert(rows, { key = k, value = v }) end
		table.sort(rows, function(a, b) return a.value > b.value end)
		while #rows > n do table.remove(rows) end
		return { GetCurrentPage = function() return rows end }
	end
	return st
end

-- Retention wired to fakes. `clock` is a table { t = <os.time> }.
local function build(t, opts)
	local Retention = retentionModule(t)
	opts = opts or {}
	local save = opts.save or fakeSave()
	local clock = opts.clock or { t = Rules._daysFrom(2026, 10, 5) * DAY + 9 * 3600 }
	local players = opts.players or {}
	local stores = {}
	local round = opts.round or { devTainted = false }
	local r = Retention.new({
		save = save,
		round = round,
		party = opts.party,
		now = function() return clock.t end,
		badges = opts.badges or fakeBadges(),
		groups = opts.groups or function() return false end,
		boardFor = function(name)
			stores[name] = stores[name] or fakeStore()
			return stores[name]
		end,
		players = function() return players end,
		findPlayer = function(name)
			for _, p in ipairs(players) do if p.Name == name then return p end end
			return nil
		end,
		isMenu = function() return true end,
	})
	-- what start() would do, minus the real Players / Save hooks
	save:onChanged(function(plr) r:onChanged(plr) end)
	return r, save, clock, stores, round
end

-- Temporarily give a badge a real-looking id (restored after the test).
local function withBadgeId(t, key, id)
	local row = t.Config.badgeByKey(key)
	if not row then t.fail("no badge " .. key) end
	local was = row.id
	row.id = id
	t.cleanup(function() row.id = was end)
end

return {
	suite = "Retention",
	order = 95,
	tests = {
		{
			name = "Config: badges, ranks, the pool and the group reward are well formed",
			run = function(t)
				local C = t.Config
				t.assert(typeof(C.BADGES) == "table" and #C.BADGES >= 12, "at least 12 badges")
				local keys = {}
				for _, b in ipairs(C.BADGES) do
					t.assert(typeof(b.key) == "string" and not keys[b.key], "unique key " .. tostring(b.key))
					keys[b.key] = true
					t.eq(b.id, 0, b.key .. " id stays 0 until the owner creates it")
					t.assert(not string.find(b.name .. b.desc, "!"), b.key .. " has no exclamation mark")
				end
				t.eq(C.CAREER_RANKS[1].id, "INTERN", "first rank")
				t.eq(C.CAREER_RANKS[#C.CAREER_RANKS].id, "PARTNER", "last rank")
				t.assert(#C.RETENTION.POOL >= C.RETENTION.CHALLENGES_PER_DAY, "pool big enough")
				t.assert(typeof(C.GROUP_REWARD.GROUP_ID) == "number", "the group id is a number")
				t.eq(C.passCosmetic("GROUP_LANYARD"), C.GROUP_REWARD.ITEM, "the lanyard is found through passCosmetic")
				t.eq(#C.PASS_COSMETICS, 4, "the lanyard is NOT in the Robux list")
				t.assert(C.passCosmetic("SUIT_VELVET") ~= nil, "the Robux suits still resolve")
			end,
		},
		{
			name = "Rules: ISO weeks, the UTC day and the streak on a fake clock",
			run = function(t)
				local function at(y, m, d, h) return Rules._daysFrom(y, m, d) * DAY + (h or 12) * 3600 end
				t.eq(Rules.weekKey(at(2026, 10, 5)), "2026W41", "Monday 5 Oct 2026")
				t.eq(Rules.weekKey(at(2021, 1, 1)), "2020W53", "1 Jan 2021")
				local s = Rules.defaultState()
				local cfg = t.Config.RETENTION
				local c1 = Rules.claimLogin(s, at(2026, 10, 5, 23), cfg)
				local c2, st2 = Rules.claimLogin(s, at(2026, 10, 6, 0), cfg)
				t.eq(c1, cfg.STREAK_CASH[1], "day 1"); t.eq(st2, "next", "midnight is a new day")
				t.eq(c2, cfg.STREAK_CASH[2], "day 2")
				local c3, st3 = Rules.claimLogin(s, at(2026, 10, 3), cfg)
				t.eq(st3, "backwards", "an earlier clock"); t.eq(c3, 0, "pays nothing")
				t.eq(s.login.streak, 2, "and resets nothing")
			end,
		},
		{
			name = "first load pays the streak once, earns WELCOME and draws today's three",
			run = function(t)
				local plr = fakePlayer("RetA", -9101)
				local r, save = build(t, { players = { plr } })
				local p = save:add(plr)
				r:onChanged(plr)
				t.eq(#save.cashLog, 1, "one payment")
				t.eq(save.cashLog[1].n, t.Config.RETENTION.STREAK_CASH[1], "day-1 cash")
				t.eq(p.retention.login.streak, 1, "streak 1")
				t.eq(p.retention.badges.WELCOME, true, "WELCOME earned")
				t.eq(#p.retention.daily.ids, t.Config.RETENTION.CHALLENGES_PER_DAY, "three challenges")
				t.eq(plr:GetAttribute("BSRank"), "Intern", "rank attribute")
				r:onChanged(plr)
				save:sync(plr)
				t.eq(#save.cashLog, 1, "re-syncs pay nothing more")
			end,
		},
		{
			name = "UTC midnight while online: the next day is paid by tick, the three reroll",
			run = function(t)
				local plr = fakePlayer("RetB", -9102)
				local r, save, clock = build(t, { players = { plr } })
				local p = save:add(plr)
				r:onChanged(plr)
				local day1 = p.retention.daily.day
				clock.t += DAY
				r:tick(31)
				t.eq(#save.cashLog, 2, "second payment")
				t.eq(save.cashLog[2].n, t.Config.RETENTION.STREAK_CASH[2], "day-2 cash")
				t.eq(p.retention.daily.day, day1 + 1, "the three are today's")
				r:tick(31)
				t.eq(#save.cashLog, 2, "a second tick the same day pays nothing")
				clock.t += 3 * DAY
				r:tick(31)
				t.eq(p.retention.login.streak, 1, "missed days reset the streak")
			end,
		},
		{
			name = "a challenge completes once, pays once; a dev-tainted run counts for nothing",
			run = function(t)
				local plr = fakePlayer("RetC", -9103)
				local r, save, _, _, round = build(t, { players = { plr } })
				local p = save:add(plr)
				r:onChanged(plr)
				-- force a known three
				p.retention.daily.ids = { "BULL_1", "GREEN_5", "MARGIN_1" }
				p.retention.daily.prog, p.retention.daily.paid = {}, {}
				local before = #save.cashLog
				round.devTainted = true
				r:record(plr, "bullRub")
				t.eq(p.retention.daily.prog.BULL_1, nil, "tainted: no progress")
				round.devTainted = false
				local done = r:record(plr, "bullRub")
				t.eq(#done, 1, "BULL_1 done")
				t.eq(#save.cashLog, before + 1, "paid")
				t.eq(save.cashLog[#save.cashLog].n, 1500, "the bull pays 1,500")
				r:record(plr, "bullRub")
				t.eq(#save.cashLog, before + 1, "never twice")
				for _ = 1, 4 do r:record(plr, "closeGreen") end
				t.eq(p.retention.daily.paid.GREEN_5, nil, "4 of 5")
				r:record(plr, "closeGreen")
				t.eq(p.retention.daily.paid.GREEN_5, true, "5 of 5")
				t.eq(p.retention.counts.bullRub, 2, "lifetime counter (untainted only)")
			end,
		},
		{
			name = "trade closes: green, short, x100, liquidation are counted for the right player",
			run = function(t)
				local a = fakePlayer("RetD", -9104)
				local b = fakePlayer("RetE", -9105)
				local r, save = build(t, { players = { a, b } })
				local pa, pb = save:add(a), save:add(b)
				r:onChanged(a); r:onChanged(b)
				r:onTradeClosed({ position = { openedBy = "RetD", side = -1, leverage = 100 }, net = 500, pctOnMargin = 80, liquidated = false })
				t.eq(pa.retention.counts.closeGreen, 1, "green")
				t.eq(pa.retention.counts.closeShortGreen, 1, "short")
				t.eq(pa.retention.counts.bigClose, 1, "+80% is big")
				t.eq(pa.retention.counts.highLeverGreen, 1, "x100 is high")
				t.eq(pa.retention.badges.HUNDRED_X, true, "HUNDRED_X")
				t.eq(pb.retention.counts.closeGreen, nil, "nothing for the other player")
				r:onTradeClosed({ position = { openedBy = "RetE", side = 1, leverage = 10 }, net = -50, liquidated = true })
				t.eq(pb.retention.badges.LIQUIDATED, true, "LIQUIDATED")
				r:onTradeClosed({ position = { openedBy = "Nobody", side = 1, leverage = 10 }, net = 5 })
				r:onArrestStep("jail", { target = "RetE" })
				t.eq(pb.retention.badges.ARRESTED, true, "ARRESTED")
				r:onArrestStep("cuff", { target = "RetD" })
				t.eq(pa.retention.badges.ARRESTED, nil, "only the jail beat counts")
			end,
		},
		{
			name = "phases: quota for everyone present, the cash-out is THE LEAVING DO",
			run = function(t)
				local a = fakePlayer("RetF", -9106)
				local r, save = build(t, { players = { a } })
				local pa = save:add(a)
				r:onChanged(a)
				local P = t.Config.PHASE
				r:onPhase(P.SETTLEMENT, { passed = false })
				t.eq(pa.retention.counts.quota, nil, "a failed day is not a quota")
				r:onPhase(P.SETTLEMENT, { passed = true })
				t.eq(pa.retention.counts.quota, 1, "a passed day is")
				r:onPhase(P.CASHOUT, {})
				t.eq(pa.retention.badges.LEAVING_DO, true, "LEAVING_DO")
			end,
		},
		{
			name = "badges: id 0 is recorded, never awarded; a real id is awarded once, retroactively",
			run = function(t)
				local plr = fakePlayer("RetG", -9107)
				local badges = fakeBadges({ [777002] = true })
				local r, save = build(t, { players = { plr }, badges = badges })
				local p = save:add(plr)
				r:onChanged(plr)
				r:earn(plr, "GG_EZ")
				t.wait(0.2)
				t.eq(#badges.awarded, 0, "id 0: nothing awarded")
				t.eq(p.retention.badges.GG_EZ, true, "but it is recorded")
				withBadgeId(t, "GG_EZ", 777001)
				withBadgeId(t, "WELCOME", 777002)
				-- a fresh session (as on the next join) awards what was earned
				local r2 = build(t, { save = save, players = { plr }, badges = badges })
				r2:onChanged(plr)
				t.waitFor(function() return #badges.awarded >= 1 end, 3, "award")
				t.wait(0.2)
				t.eq(#badges.awarded, 1, "GG_EZ awarded; WELCOME already owned (UserHasBadgeAsync)")
				t.eq(badges.awarded[1].id, 777001, "the GG_EZ id")
				r2:earn(plr, "GG_EZ")
				t.wait(0.2)
				t.eq(#badges.awarded, 1, "never twice in a session")
				r2:earn(plr, "NOT_A_BADGE")
				t.eq(p.retention.badges.NOT_A_BADGE, nil, "unknown keys are refused")
			end,
		},
		{
			name = "mechanics and the bull: wrapped methods return what they returned, and count",
			run = function(t)
				local plr = fakePlayer("RetH", -9108)
				local r, save = build(t, { players = { plr } })
				local p = save:add(plr)
				r:onChanged(plr)
				local mech = { fights = { RetH = {} } }
				function mech:ggSay(_plr, _tok) return true, "said" end
				function mech:_bossEnd(who, _result) self.fights[who] = nil; return "ended" end
				function mech:_veraSay(_plr, _text, _mood, _extra) return "said" end
				r:hookMechanics(mech)
				local ok, msg = mech:ggSay(plr, 1)
				t.eq(ok, true, "ggSay ok passes through"); t.eq(msg, "said", "and its message")
				t.eq(p.retention.badges.GG_EZ, true, "GG_EZ")
				t.eq(mech:_bossEnd("RetH", "won"), "ended", "_bossEnd return passes through")
				t.eq(p.retention.badges.BOSS_DEFEATED, true, "BOSS_DEFEATED")
				mech:_veraSay(plr, "Okay.", "ok", nil)
				t.eq(p.retention.badges.MET_VERA, nil, "an ordinary line is not meeting her")
				mech:_veraSay(plr, "It's me.", "wrong", { glitch = true })
				t.eq(p.retention.badges.MET_VERA, true, "MET_VERA")
				local inter = {}
				function inter:setBullHandler(fn) self._bullHandler = fn end
				inter:setBullHandler(function() return true end)
				r:hookBull(inter)
				t.eq(inter._bullHandler(plr), true, "the bull's answer passes through")
				t.eq(p.retention.badges.BULL_RUB, true, "BULL_RUB")
			end,
		},
		{
			name = "group: the lanyard is answered by membership; everything else goes to the old hook",
			run = function(t)
				local member = fakePlayer("RetI", -9109)
				local other = fakePlayer("RetJ", -9110)
				local r, save = build(t, {
					players = { member, other },
					groups = function(uid) return uid == -9109 end,
				})
				save:add(member); save:add(other)
				save:setPassOwnership(function(_plr, id) return id == "SUIT_VELVET" end)
				r:hookSave()
				r:_checkGroup(member, true)
				r:_checkGroup(other, true)
				t.eq(save.passOwnership(member, "GROUP_LANYARD"), true, "member wears it")
				t.eq(save.passOwnership(other, "GROUP_LANYARD"), false, "non-member does not")
				t.eq(save.passOwnership(other, "SUIT_VELVET"), true, "the Robux hook still answers its suits")
				t.eq(member:GetAttribute("BSGroupMember"), true, "attribute for the shop card")
				local res = save:handleRequest(other, "profile.groupCheck", {})
				t.eq(res.member, false, "groupCheck through the wrapped handler")
				t.eq(save:handleRequest(other, "profile.equip", {}).from, "save", "other actions reach Save")
			end,
		},
		{
			name = "weekly boards: a finished run is pushed to this ISO week's store, and read back",
			run = function(t)
				local plr = fakePlayer("RetK", -9111)
				local r, save, clock, stores = build(t, { players = { plr } })
				local p = save:add(plr)
				r:onChanged(plr)
				r:hookSave()
				t.eq(save:awardRun(plr, { daysSurvived = 4, finalBank = 900000, partySize = 1 }), 123, "awardRun's own return")
				t.wait(0.2)
				local wk = Rules.weekKey(clock.t)
				local name = t.Config.RETENTION.WEEK_BOARD_PREFIX .. "solo_" .. wk
				t.assert(stores[name] ~= nil, "store " .. name)
				t.eq(stores[name].data["-9111"], Rules.packScore(4, 900000), "packed score")
				save:awardRun(plr, { daysSurvived = 2, finalBank = 1, partySize = 1 })
				t.wait(0.2)
				t.eq(stores[name].data["-9111"], Rules.packScore(4, 900000), "a worse run does not replace it")
				local res = save:handleRequest(plr, "profile.leaderboard", { board = "weekSolo" })
				t.eq(res.board, "weekSolo", "board"); t.eq(#res.rows, 1, "one row")
				t.eq(res.rows[1].value, 4, "days"); t.eq(res.rows[1].detail, 900000, "bank")
				t.eq(save:handleRequest(plr, "profile.leaderboard", { board = "solo" }).from, "save", "all-time boards stay Save's")
				t.eq(p.retention.week.key, wk, "the profile remembers the week")
			end,
		},
		{
			name = "invites: LaunchData party:CODE joins that lobby; junk is ignored",
			run = function(t)
				local joined = {}
				local party = { joinByCode = function(_self, plr, code, quiet)
					table.insert(joined, { plr = plr.Name, code = code, quiet = quiet })
					return true, "Joined " .. code
				end }
				local good = fakePlayer("RetL", -9112, "party:abc234")
				local bad = fakePlayer("RetM", -9113, "party:ABC10O")
				local none = fakePlayer("RetN", -9114, nil)
				local r = build(t, { party = party, players = { good, bad, none } })
				t.eq(r:inviteCodeOf(good), "ABC234", "parsed")
				t.eq(r:inviteCodeOf(bad), nil, "bad alphabet")
				t.eq(r:inviteCodeOf(none), nil, "no launch data")
				r:_onJoin(good); r:_onJoin(bad); r:_onJoin(none)
				t.waitFor(function() return #joined >= 1 end, 3, "join")
				t.wait(0.3)
				t.eq(#joined, 1, "only the good one")
				t.eq(joined[1].code, "ABC234", "the code"); t.eq(joined[1].quiet, true, "quietly")
			end,
		},
		{
			-- OCT6 CAREER
			name = "career rewards: every rank's reward exists; a claim pays once, owned items pay Cash",
			run = function(t)
				local C = t.Config
				t.assert(typeof(C.CAREER_REWARDS) == "table", "Config.CAREER_REWARDS")
				local function cosmetic(id)
					for _, c in ipairs(C.COSMETICS) do if c.id == id then return c end end
					return nil
				end
				for _, r in ipairs(C.CAREER_RANKS) do
					local rw = C.CAREER_REWARDS[r.id]
					t.assert(typeof(rw) == "table", r.id .. " has a reward")
					t.assert(rw.item ~= nil or (tonumber(rw.cash) or 0) > 0, r.id .. " pays something")
					if rw.item then t.assert(cosmetic(rw.item) ~= nil, r.id .. " item " .. tostring(rw.item) .. " is a Cash cosmetic") end
					t.assert(C.passCosmetic(rw.item or "") == nil, r.id .. " is never a Robux item")
				end
				local plr = fakePlayer("RetO", -9115)
				local r, save = build(t, { players = { plr } })
				local p = save:add(plr)
				r:onChanged(plr)
				r:hookSave()
				local before = #save.cashLog
				-- a rookie: INTERN is ready, ANALYST is locked
				local res = save:handleRequest(plr, "profile.careerClaim", { rank = "ANALYST" })
				t.eq(res.ok, false, "locked rank refused"); t.eq(res.status, "locked", "status locked")
				t.eq(p.retention.career.ANALYST, nil, "nothing marked")
				res = save:handleRequest(plr, "profile.careerClaim", { rank = "INTERN" })
				t.eq(res.ok, true, "intern claim: " .. tostring(res.message))
				local internItem = C.CAREER_REWARDS.INTERN.item
				t.eq(p.cosmetics[internItem], true, "the intern item is granted")
				t.eq(p.equipped[cosmetic(internItem).kind], nil, "and not equipped")
				t.eq(p.retention.career.INTERN, true, "saved as claimed")
				res = save:handleRequest(plr, "profile.careerClaim", { rank = "INTERN" })
				t.eq(res.ok, false, "a second claim is refused"); t.eq(res.status, "claimed", "status claimed")
				t.eq(#save.cashLog, before, "no Cash for the intern item")
				-- promote to Analyst, already owning its item: paid its price in Cash
				p.stats.daysSurvived = C.CAREER_RANKS[2].days
				p.stats.lifetimeCash = C.CAREER_RANKS[2].cash
				local anItem = C.CAREER_REWARDS.ANALYST.item
				if anItem then
					p.cosmetics[anItem] = true
					res = save:handleRequest(plr, "profile.careerClaim", { rank = "ANALYST" })
					t.eq(res.ok, true, "analyst claim")
					t.eq(save.cashLog[#save.cashLog].n, cosmetic(anItem).cost + (tonumber(C.CAREER_REWARDS.ANALYST.cash) or 0), "owned item pays its price")
				end
				-- junk
				t.eq(save:handleRequest(plr, "profile.careerClaim", { rank = 7 }).ok, false, "non-string rank")
				t.eq(save:handleRequest(plr, "profile.careerClaim", { rank = string.rep("A", 40) }).ok, false, "long rank")
				t.eq(save:handleRequest(plr, "profile.careerClaim", nil).ok, false, "no request table")
				t.eq(save:handleRequest(plr, "profile.careerClaim", { rank = "CEO" }).ok, false, "unknown rank")
				-- survives the profile sanitiser
				local again = Rules.sanitise(p.retention)
				t.eq(again.career.INTERN, true, "claims survive a save and load")
			end,
		},
		{
			name = "live build (read-only): Save's default carries retention, the lanyard template exists",
			run = function(t)
				local ret = t.svc.retention
				if not ret then t.skip("Retention is not installed in this server (see the Main warning)") end
				t.log(ret:describe())
				local w = t.svc.wardrobe
				if w and w.worn then
					local acc = w.worn.GROUP_LANYARD
					t.assert(acc ~= nil, "Wardrobe built GROUP_LANYARD")
					local card = acc:FindFirstChild("Card")
					t.assert(card and card:FindFirstChild("Engraving"), "the card has its engraving")
				end
				local plr = t.player()
				if plr then
					local p = t.svc.save:get(plr)
					if p then
						t.assert(typeof(p.retention) == "table", "the loaded profile has retention")
						t.assert(typeof(p.retention.login) == "table", "with a login block")
					end
				end
			end,
		},
	},
}
