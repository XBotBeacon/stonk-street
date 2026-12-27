--!strict
--[[
	Retention — S2 (2026-10-05). The reasons to come back tomorrow
	(LAUNCH_AUDIT P1-3, P1-4, P1-5, P1-10, P1-12):

	  BADGES            Config.BADGES. Earned keys are stored in the profile
	                    (`retention.badges`) whatever the id is; a badge is
	                    AWARDED (BadgeService, pcall'd, UserHasBadgeAsync
	                    first, cached per session) only once its id is not 0.
	                    So the day the owner pastes an id in, everyone who
	                    earned it gets it on their next join.
	  THE LOGIN STREAK  paid on the first loaded profile of each UTC day, and
	                    at UTC midnight for anyone still online. Server clock
	                    only (RetentionRules.claimLogin: backwards = nothing).
	  THE CHALLENGES    three a day from Config.RETENTION.POOL, counted from
	                    events that already happen (trade closes, the margin
	                    call boss, the bull, the quota). Paid in Cash the
	                    moment one completes. A DEV-TAINTED run counts for
	                    nothing (Round.devTainted), so a probe never pays.
	  THE CAREER        rank from lifetime stats; the client draws it from the
	                    profile. Here: the `BSRank` player attribute, which
	                    Wardrobe engraves under the name on a worn nameplate.
	  THE GROUP REWARD  members of Config.GROUP_REWARD.GROUP_ID may wear the
	                    lanyard (Save's pass-ownership hook, wrapped).
	  THE WEEKLY BOARDS Solo / Group best run this ISO week, an
	                    OrderedDataStore per week (WEEK_BOARD_PREFIX..mode_week).
	  INVITES           a friend who joins through PromptGameInvite carries
	                    "party:CODE" in LaunchData and is put in that lobby.

	It owns no remote. Menu traffic arrives on Party's PartyRequest /
	PartyQuery as `profile.*` actions (Party throttles those, S1's RemoteGuard
	rate-limits the remotes); `handle` answers the two that are new here:
	  profile.leaderboard  with board = "weekSolo" | "weekGroup"
	  profile.groupCheck   re-read group membership now (after joining)

	Everything Roblox-side is injectable for Dev/Tests/Retention.luau:
	deps.badges (AwardBadge/UserHasBadgeAsync), deps.groups (fn userId ->
	bool), deps.now (fn -> os.time), deps.boardFor (fn name -> store). Tests
	use fake players and fake profiles and never touch a real one.
]]

local BadgeService = game:GetService("BadgeService")
local DataStoreService = game:GetService("DataStoreService")
local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config) :: any
local Rules = require(Shared:WaitForChild("RetentionRules")) :: any
local Format = require(Shared.Format) :: any   -- OCT6 CAREER

local Retention = {}
Retention.__index = Retention

local TICK_EVERY = 30   -- seconds between UTC-midnight checks for online players

local function R(): any return Config.RETENTION or {} end

-- ─────────────────────────────────────────────────────────────────────
function Retention.new(deps: any?)
	local self = setmetatable({}, Retention)
	local d = deps or {}
	self.save = d.save
	self.party = d.party
	self.round = d.round
	self.now = d.now or os.time
	self.badgeApi = d.badges or BadgeService
	self.groupFn = d.groups
	self.boardFor = d.boardFor
	self.isMenu = d.isMenu   -- fn -> bool; invites are only acted on in the MENU role
	self.players = d.players or function(): { Player } return Players:GetPlayers() end
	self.findPlayer = d.findPlayer or function(name: string): Player?
		return Players:FindFirstChild(name) :: Player?
	end

	self.seen = {} :: { [number]: boolean }            -- first loaded profile handled
	self.awarded = {} :: { [number]: { [string]: boolean } }
	self.awarding = {} :: { [number]: { [string]: boolean } }
	self.member = {} :: { [number]: boolean }          -- group membership, this session
	self.lastGroupCheck = {} :: { [number]: number }
	self.busy = {} :: { [number]: boolean }            -- re-entrancy (addCash -> sync -> onChanged)
	self.boards = {} :: { [string]: any }
	self.accum = 0
	self.lastDay = Rules.utcDay(self.now(), R().DAY_SECONDS)
	self.log = {} :: { string }
	return self
end

function Retention:_note(s: string)
	table.insert(self.log, s)
	if #self.log > 40 then table.remove(self.log, 1) end
end

-- The live profile, or nil when there is nothing this server may write:
-- not loaded, could not be read at join (__noSave), or handed to another
-- server mid-teleport (__handedOff).
function Retention:_profile(plr: Player): any
	local s = self.save
	if not s then return nil end
	local p: any = s:get(plr)
	if not p or p.__noSave or p.__handedOff then return nil end
	-- PRELIVE (2026-10-22): and mid-handoff (Save:inTransit). A claim flag set
	-- now could ride the release write while its Cash (Save:addCash, which
	-- refuses in the window) does not: nothing is claimed until the next server.
	if p.__handingOff then return nil end
	if typeof(p.retention) ~= "table" then p.retention = Rules.defaultState() end
	return p
end

function Retention:_dirty(plr: Player)
	if self.save and self.save._dirty then self.save:_dirty(plr.UserId) end
end

function Retention:_tainted(): boolean
	return self.round ~= nil and self.round.devTainted == true
end

-- ─────────────────────────────────────────────────────────────────────
-- the profile arrives (Save:onChanged fires on every sync)
-- ─────────────────────────────────────────────────────────────────────
function Retention:onChanged(plr: Player)
	if self.busy[plr.UserId] then return end
	local p = self:_profile(plr)
	if not p then return end
	self.busy[plr.UserId] = true
	local rankChanged = false
	local ok, err = pcall(function()
		rankChanged = self:_setRank(plr, p)
		if not self.seen[plr.UserId] then
			self.seen[plr.UserId] = true
			self:_firstLoad(plr, p)
		end
	end)
	self.busy[plr.UserId] = nil
	if not ok then warn("[Retention] onChanged: " .. tostring(err)) end
	-- Wardrobe dressed this sync BEFORE the rank was set (it listens first):
	-- one more sync so the nameplate and the lanyard engrave the new rank.
	-- Re-entering here finds the rank unchanged, so this cannot loop.
	if rankChanged and plr.Parent then self.save:sync(plr) end
end

function Retention:_firstLoad(plr: Player, p: any)
	local now = self.now()
	local changed = Rules.ensureDaily(p.retention, plr.UserId, now, R())
	local paid = self:_claimLogin(plr, p, now)
	self:_checkStatBadges(plr, p)
	self:_awardPending(plr, p)
	self:_checkGroup(plr, false)
	if changed and not paid then
		self:_dirty(plr)
		self.save:sync(plr)
	end
end

-- Returns true when it paid (addCash already synced).
function Retention:_claimLogin(plr: Player, p: any, now: number): boolean
	local cash, status = Rules.claimLogin(p.retention, now, R())
	if status == "already" or status == "backwards" then return false end
	self:_dirty(plr)
	self:_note(("%s login %s, streak %d, +%d"):format(plr.Name, status, p.retention.login.streak, cash))
	self:_checkStatBadges(plr, p)
	if cash > 0 then
		self.save:addCash(plr, cash, ("login streak day %d"):format(p.retention.login.streak))
		return true
	end
	self.save:sync(plr)
	return true
end

-- UTC midnight, for anyone still here: today's login and today's three.
function Retention:tick(dt: number)
	self.accum += dt
	if self.accum < TICK_EVERY then return end
	self.accum = 0
	local now = self.now()
	local today = Rules.utcDay(now, R().DAY_SECONDS)
	if today == self.lastDay then return end
	self.lastDay = today
	for _, plr in ipairs(self.players()) do
		local p = self:_profile(plr)
		if p and not self.busy[plr.UserId] then
			self.busy[plr.UserId] = true
			pcall(function()
				Rules.ensureDaily(p.retention, plr.UserId, now, R())
				if not self:_claimLogin(plr, p, now) then
					self:_dirty(plr)
					self.save:sync(plr)
				end
			end)
			self.busy[plr.UserId] = nil
		end
	end
end

-- ─────────────────────────────────────────────────────────────────────
-- the career
-- ─────────────────────────────────────────────────────────────────────
function Retention:_setRank(plr: Player, p: any): boolean
	local _, row = Rules.rankFor(Config.CAREER_RANKS, p.stats)
	local name = row and row.name or "Intern"
	if plr:GetAttribute("BSRank") ~= name then
		plr:SetAttribute("BSRank", name)
		return true
	end
	return false
end

-- OCT6 CAREER: the rank reward (Config.CAREER_REWARDS), claimed from the
-- CAREER tab. Idempotent: RetentionRules.claimCareer marks the rank claimed
-- in the profile before anything is paid, so a double click or a replay
-- answers "already claimed". Items are granted, never equipped; an item the
-- player already owns pays its shop price in Cash instead.
local function cosmeticRow(id: any): any
	for _, c in ipairs(Config.COSMETICS or {}) do
		if c.id == id then return c end
	end
	return nil
end

function Retention:claimCareer(plr: Player, rankId: any): any
	if typeof(rankId) ~= "string" or #rankId > 16 then
		return { ok = false, message = "No such rank." }
	end
	local s = self.save
	if s and s.inTransit and s:inTransit(plr) then -- PRELIVE (2026-10-22): the teleport window
		return { ok = false, message = s.IN_TRANSIT_MESSAGE or "The trip is under way. Try again when you land." }
	end
	local p = self:_profile(plr)
	if not p then return { ok = false, message = "Your profile is not loaded yet." } end
	local reward, status = Rules.claimCareer(p.retention, Config.CAREER_RANKS, Config.CAREER_REWARDS, p.stats, rankId)
	if status ~= "ok" then
		local why = ({
			claimed = "Already claimed. It is in your name.",
			locked = "Not at that rank yet. Keep making quota.",
			none = "That rank comes with a title and nothing else.",
		})[status] or "No such rank."
		return { ok = false, message = why, status = status }
	end
	self:_dirty(plr)
	local cash = math.max(math.floor(tonumber(reward.cash) or 0), 0)
	local granted: string? = nil
	local ownedName: string? = nil
	local synced = false
	local item = reward.item and cosmeticRow(reward.item) or nil
	if item then
		local owned = typeof(p.cosmetics) == "table" and p.cosmetics[item.id] == true
		if owned then
			cash += math.max(math.floor(tonumber(item.cost) or 0), 0)
			ownedName = tostring(item.name)
		elseif typeof(self.save.grantCosmetics) == "function" then
			synced = self.save:grantCosmetics(plr, { item.id }, "career " .. rankId) > 0
			granted = tostring(item.name)
		end
	end
	if cash > 0 then
		self.save:addCash(plr, cash, "career " .. rankId)   -- syncs
		synced = true
	end
	if not synced then self.save:sync(plr) end
	if typeof(self.save._saveSoon) == "function" then
		pcall(self.save._saveSoon, self.save, plr.UserId)
	end
	local msg
	if ownedName then
		msg = ("You already own %s, so it is paid in Cash: %s."):format(ownedName, Format.money(cash))
	elseif granted and cash > 0 then
		msg = ("Promotion paperwork filed. %s is yours, plus %s in Cash."):format(granted, Format.money(cash))
	elseif granted then
		msg = ("Promotion paperwork filed. %s is yours."):format(granted)
	else
		msg = ("Promotion paperwork filed. %s in Cash."):format(Format.money(cash))
	end
	self:_note(("%s claimed %s"):format(plr.Name, rankId))
	return { ok = true, rank = rankId, message = msg }
end

-- ─────────────────────────────────────────────────────────────────────
-- badges
-- ─────────────────────────────────────────────────────────────────────
function Retention:earn(plr: Player, key: string): boolean
	local p = self:_profile(plr)
	if not p or not Config.badgeByKey(key) then return false end
	if not p.retention.badges[key] then
		p.retention.badges[key] = true
		self:_dirty(plr)
		self:_note(plr.Name .. " earned " .. key)
	end
	self:_award(plr, key)
	return true
end

function Retention:_checkStatBadges(plr: Player, p: any)
	for _, key in ipairs(Rules.statBadges(p.stats, p.retention, Config.CAREER_RANKS)) do
		if not p.retention.badges[key] then
			p.retention.badges[key] = true
			self:_dirty(plr)
		end
	end
end

-- Award every earned badge whose id now exists. Retroactive by design.
function Retention:_awardPending(plr: Player, p: any)
	for key in pairs(p.retention.badges) do
		self:_award(plr, key)
	end
end

function Retention:_award(plr: Player, key: string)
	local row = Config.badgeByKey(key)
	local id = row and tonumber(row.id) or 0
	if not id or id <= 0 then return end
	-- FAULT HUNT 2026-10-11 (Save's read-only rule): a Studio session over
	-- the live store (a __readOnly profile) awards no REAL badge. A badge
	-- is permanent on the account, and agents' playtests rub the bull, say
	-- gg and finish probe runs on the owner's account all day.
	local s = self.save
	local p: any = s and s.get and s:get(plr)
	if (p and p.__readOnly) or (s and s.readOnly == true) then return end
	local uid = plr.UserId
	self.awarded[uid] = self.awarded[uid] or {}
	self.awarding[uid] = self.awarding[uid] or {}
	if self.awarded[uid][key] or self.awarding[uid][key] then return end
	self.awarding[uid][key] = true
	task.spawn(function()
		local api = self.badgeApi
		local okHas, has = pcall(function() return api:UserHasBadgeAsync(uid, id) end)
		local done = okHas and has == true
		if not done then
			local okAward, res = pcall(function() return api:AwardBadge(uid, id) end)
			done = okAward and res ~= false
			if not okAward then
				warn(("[Retention] AwardBadge %s (%d) for %d failed: %s"):format(key, id, uid, tostring(res)))
			end
		end
		self.awarding[uid][key] = nil
		if done then self.awarded[uid][key] = true end
	end)
end

-- ─────────────────────────────────────────────────────────────────────
-- the challenges (and the badges that ride the same events)
-- ─────────────────────────────────────────────────────────────────────
--[[
	Count one event. Returns the challenges it completed. Syncs (one
	ProfileSync, one Wardrobe re-dress) only when the event is one of
	today's three: a counter nobody is looking at only needs to be saved.
	`batch` (a table) collects instead, for a caller that records several
	events off one moment and syncs once (onTradeClosed).
]]
function Retention:record(plr: Player?, event: string, amount: number?, batch: any?): { any }
	if not plr or self:_tainted() then return {} end
	local p = self:_profile(plr)
	if not p then return {} end
	local st = p.retention
	st.counts[event] = math.min((st.counts[event] or 0) + math.max(math.floor(tonumber(amount) or 1), 1), 100_000_000)
	local done = Rules.progress(st, plr.UserId, self.now(), R(), event, amount)
	self:_dirty(plr)
	local relevant = false
	for _, id in ipairs(st.daily.ids) do
		local c = Rules.challengeById(R(), id)
		if c and c.event == event then relevant = true end
	end
	local paid = 0
	for _, c in ipairs(done) do
		paid += math.max(math.floor(tonumber(c.cash) or 0), 0)
		self:_note(("%s finished %s (+%d)"):format(plr.Name, tostring(c.id), tonumber(c.cash) or 0))
	end
	if typeof(batch) == "table" then
		batch.paid = (batch.paid or 0) + paid
		batch.sync = batch.sync or relevant
		return done
	end
	self:_flush(plr, paid, relevant)
	return done
end

function Retention:_flush(plr: Player, paid: number, sync: boolean)
	if paid > 0 then
		self.save:addCash(plr, paid, "daily challenge")    -- syncs
	elseif sync then
		self.save:sync(plr)
	end
end

function Retention:onTradeClosed(closed: any)
	if typeof(closed) ~= "table" or typeof(closed.position) ~= "table" then return end
	local pos = closed.position
	local plr = self.findPlayer(tostring(pos.openedBy or ""))
	if not plr or self:_tainted() then return end
	local net = tonumber(closed.net) or 0
	local lev = tonumber(pos.leverage) or 1
	if closed.liquidated then
		self:record(plr, "liquidated")
		self:earn(plr, "LIQUIDATED")
		return
	end
	if net <= 0 then return end
	local batch = { paid = 0, sync = false }
	self:record(plr, "closeGreen", 1, batch)
	if pos.side == -1 then self:record(plr, "closeShortGreen", 1, batch) end
	if (tonumber(closed.pctOnMargin) or 0) >= (tonumber(R().BIG_CLOSE_PCT) or 50) then
		self:record(plr, "bigClose", 1, batch)
	end
	if lev >= (tonumber(R().HIGH_LEVER) or 50) then self:record(plr, "highLeverGreen", 1, batch) end
	if lev >= 100 then self:earn(plr, "HUNDRED_X") end
	self:_flush(plr, batch.paid, batch.sync)
end

function Retention:onArrestStep(step: string, payload: any)
	if step ~= "jail" or typeof(payload) ~= "table" or self:_tainted() then return end
	local plr = self.findPlayer(tostring(payload.target or ""))
	if not plr then return end
	self:record(plr, "arrested")
	self:earn(plr, "ARRESTED")
end

function Retention:onPhase(phase: string, payload: any)
	if self:_tainted() then return end
	local P = Config.PHASE
	if phase == P.SETTLEMENT and typeof(payload) == "table" and payload.passed == true then
		for _, plr in ipairs(self.players()) do
			self:record(plr, "quota")
		end
	elseif phase == P.CASHOUT then
		for _, plr in ipairs(self.players()) do
			self:record(plr, "cashOut")
			self:earn(plr, "LEAVING_DO")
		end
	end
end

--[[
	Mechanics (lane B) has no listener API, so its three moments are caught
	by wrapping the instance's own methods. Each wrapper calls the original
	first and returns exactly what it returned: the event plays the same
	whether or not this module exists.
]]
function Retention:hookMechanics(mech: any)
	if typeof(mech) ~= "table" then return end
	local selfR = self
	if typeof(mech.ggSay) == "function" then
		local orig = mech.ggSay
		mech.ggSay = function(m: any, plr: Player, ...: any)
			local ok, msg = orig(m, plr, ...)
			if ok then pcall(function()
				selfR:record(plr, "ggEz")
				selfR:earn(plr, "GG_EZ")
			end) end
			return ok, msg
		end
	end
	if typeof(mech._bossEnd) == "function" then
		local orig = mech._bossEnd
		mech._bossEnd = function(m: any, who: string, result: string, ...: any)
			local had = typeof(m.fights) == "table" and m.fights[who] ~= nil
			local r = table.pack(orig(m, who, result, ...))
			if had and result == "won" then pcall(function()
				local plr = selfR.findPlayer(who)
				if plr then
					selfR:record(plr, "bossWon")
					selfR:earn(plr, "BOSS_DEFEATED")
				end
			end) end
			return table.unpack(r, 1, r.n)
		end
	end
	if typeof(mech._veraSay) == "function" then
		local orig = mech._veraSay
		mech._veraSay = function(m: any, plr: Player, text: any, mood: any, extra: any, ...: any)
			local r = table.pack(orig(m, plr, text, mood, extra, ...))
			if typeof(extra) == "table" and extra.glitch == true then pcall(function()
				selfR:earn(plr, "MET_VERA")
			end) end
			return table.unpack(r, 1, r.n)
		end
	end
end

-- The bull: wrap the handler Main gave Interactables (Fortune:rubBull).
function Retention:hookBull(inter: any)
	if typeof(inter) ~= "table" or typeof(inter.setBullHandler) ~= "function" then return end
	local prev = inter._bullHandler
	local selfR = self
	inter:setBullHandler(function(plr: Player)
		local res = if prev then prev(plr) else false
		pcall(function()
			selfR:record(plr, "bullRub")
			selfR:earn(plr, "BULL_RUB")
		end)
		return res
	end)
end

-- ─────────────────────────────────────────────────────────────────────
-- the group reward
-- ─────────────────────────────────────────────────────────────────────
function Retention:_groupId(): number
	return tonumber(Config.GROUP_REWARD and Config.GROUP_REWARD.GROUP_ID) or 0
end

-- `fresh` asks the web (GetGroupsAsync); otherwise Player:IsInGroup, which
-- Roblox caches for the session (so it cannot see a join made just now).
function Retention:_isMember(plr: Player, fresh: boolean): boolean?
	local gid = self:_groupId()
	if gid <= 0 then return false end
	if self.groupFn then
		local ok, res = pcall(self.groupFn, plr.UserId, fresh)
		return if ok then res == true else nil
	end
	if fresh then
		local ok, groups = pcall(function() return GroupService:GetGroupsAsync(plr.UserId) end)
		if not ok or typeof(groups) ~= "table" then return nil end
		for _, g in ipairs(groups) do
			if typeof(g) == "table" and tonumber(g.Id) == gid then return true end
		end
		return false
	end
	local ok, res = pcall(function() return plr:IsInGroup(gid) end)
	return if ok then res == true else nil
end

function Retention:_checkGroup(plr: Player, fresh: boolean): boolean
	local uid = plr.UserId
	local now = os.clock()
	if fresh and now - (self.lastGroupCheck[uid] or -1e9) < (tonumber(R().GROUP_RECHECK) or 10) then
		return self.member[uid] == true
	end
	self.lastGroupCheck[uid] = now
	local function run()
		local m = self:_isMember(plr, fresh)
		if m == nil then return end    -- the web call failed: keep what we had
		local was = self.member[uid] == true
		self.member[uid] = m
		plr:SetAttribute("BSGroupMember", m)
		if was ~= m and self.save and plr.Parent then
			self.save:sync(plr)        -- Wardrobe re-dresses: the lanyard goes on or off
		end
	end
	if fresh then run() else task.spawn(run) end
	return self.member[uid] == true
end

function Retention:ownsGroupItem(plr: Player, id: any): boolean?
	local item = Config.GROUP_REWARD and Config.GROUP_REWARD.ITEM
	if not item or id ~= item.id then return nil end   -- not ours: ask the next hook
	return self.member[plr.UserId] == true
end

-- Save asks one function "may this player wear item id"; Passes set it to
-- the Robux check. Wrap it so the lanyard is answered here first.
function Retention:hookSave()
	local s = self.save
	if not s or typeof(s.setPassOwnership) ~= "function" then return end
	local prev = s.passOwnership
	local selfR = self
	s:setPassOwnership(function(plr: Player, id: string): boolean
		local mine = selfR:ownsGroupItem(plr, id)
		if mine ~= nil then return mine end
		return prev ~= nil and prev(plr, id) == true
	end)

	--[[
		The run payout. Save:awardRunToAll calls self:awardRun per player;
		this records the run against the ISO week (and pushes the weekly
		board) after Save has done everything it did before.
	]]
	if typeof(s.awardRun) == "function" and not s.__s2Wrapped then
		s.__s2Wrapped = true
		local orig = s.awardRun
		s.awardRun = function(sv: any, plr: Player, summary: any)
			local earned = orig(sv, plr, summary)
			pcall(function() selfR:onRun(plr, summary) end)
			return earned
		end
	end

	-- profile.* requests: the two new ones are answered here, the rest go on
	if typeof(s.handleRequest) == "function" and not s.__s2Handle then
		s.__s2Handle = true
		local orig = s.handleRequest
		s.handleRequest = function(sv: any, plr: Player, action: string, req: any)
			local mine = selfR:handle(plr, action, req)
			if mine ~= nil then return mine end
			return orig(sv, plr, action, req)
		end
	end
end

-- ─────────────────────────────────────────────────────────────────────
-- the weekly boards
-- ─────────────────────────────────────────────────────────────────────
function Retention:_boardName(mode: string, wk: string): string
	return tostring(R().WEEK_BOARD_PREFIX or "BrokeStreetWeek_v1_") .. mode .. "_" .. wk
end

function Retention:_board(name: string): any
	if self.boards[name] ~= nil then return self.boards[name] or nil end
	local store
	if self.boardFor then
		store = self.boardFor(name)
	else
		local ok, s = pcall(function() return DataStoreService:GetOrderedDataStore(name) end)
		store = if ok then s else nil
	end
	self.boards[name] = store or false
	return store
end

function Retention:onRun(plr: Player, summary: any)
	if typeof(summary) ~= "table" or self:_tainted() then return end
	local p = self:_profile(plr)
	if not p then return end
	local days = math.max(math.floor(tonumber(summary.daysSurvived) or 0), 0)
	local bank = math.max(math.floor(tonumber(summary.finalBank) or 0), 0)
	local party = math.max(math.floor(tonumber(summary.partySize) or 1), 1)
	local mode = if party <= 1 then "solo" else "group"
	local now = self.now()
	local score = Rules.weekRecord(p.retention, now, mode, days, bank)
	self:_checkStatBadges(plr, p)
	self:_awardPending(plr, p)
	self:_dirty(plr)
	if not score then return end
	-- LIVE BUG 2026-10-11: a Studio session reads the live profile but writes
	-- nothing (Save's __readOnly): no weekly board either
	if p.__readOnly then return end
	local store = self:_board(self:_boardName(mode, p.retention.week.key))
	if not store then return end
	local uid = plr.UserId
	task.spawn(function()
		local ok, err = pcall(function()
			-- UpdateAsync keeps the higher of the two: another server may
			-- have written a better run for this player this week
			store:UpdateAsync(tostring(uid), function(old)
				local o = tonumber(old) or 0
				return if score > o then score else nil
			end)
		end)
		if not ok then warn("[Retention] weekly board write failed: " .. tostring(err)) end
	end)
end

function Retention:weekly(board: string): any
	local mode = if board == "weekSolo" then "solo" else "group"
	local wk = Rules.weekKey(self.now())
	local store = self:_board(self:_boardName(mode, wk))
	local function nameOf(uid: number): string
		if self.save and self.save._nameFor then return self.save:_nameFor(uid) end
		return "User " .. tostring(uid)
	end
	if store then
		local ok, pages = pcall(function() return store:GetSortedAsync(false, 10) end)
		if ok and pages then
			local okP, page = pcall(function() return pages:GetCurrentPage() end)
			if okP and typeof(page) == "table" and #page > 0 then
				local rows = {}
				for i, e in ipairs(page) do
					local uid = tonumber(e.key) or 0
					local days, bank = Rules.unpackScore(math.floor(tonumber(e.value) or 0))
					table.insert(rows, { rank = i, userId = uid, name = nameOf(uid), value = days, detail = bank, kind = "days" })
				end
				return { ok = true, global = true, board = board, week = wk, rows = rows }
			end
		end
	end
	-- this server's players, from their own records for this week
	local rows = {}
	for _, plr in ipairs(self.players()) do
		local p: any = self.save and self.save:get(plr)
		local w = p and p.retention and p.retention.week
		local v = (w and w.key == wk) and (tonumber(w[mode]) or 0) or 0
		if v > 0 then
			local days, bank = Rules.unpackScore(v)
			table.insert(rows, { userId = plr.UserId, name = plr.Name, value = days, detail = bank, kind = "days", sort = v })
		end
	end
	table.sort(rows, function(a, b) return a.sort > b.sort end)
	for i, r in ipairs(rows) do r.rank = i; r.sort = nil end
	return { ok = true, global = false, board = board, week = wk, rows = rows }
end

-- ─────────────────────────────────────────────────────────────────────
-- requests (through Party; inputs validated here)
-- ─────────────────────────────────────────────────────────────────────
function Retention:handle(plr: Player, action: any, req: any): any
	if typeof(action) ~= "string" then return nil end
	if action == "profile.leaderboard" then
		local board = typeof(req) == "table" and req.board or nil
		if board == "weekSolo" or board == "weekGroup" then
			return self:weekly(board)
		end
		return nil
	elseif action == "profile.paydaySeen" then   -- V8 PAYDAY: the menu showed the paycheck
		local p = self:_profile(plr)
		if p and typeof((p :: any).lastPay) == "table" then
			(p :: any).lastPay.seen = true
			self:_dirty(plr)
		end
		return { ok = true }
	elseif action == "profile.careerClaim" then   -- OCT6 CAREER
		return self:claimCareer(plr, typeof(req) == "table" and req.rank or nil)
	elseif action == "profile.groupCheck" then
		local m = self:_checkGroup(plr, true)
		return { ok = true, member = m,
			message = if m then "Membership confirmed. The lanyard is in the shop."
				else "Not a member yet. The group page is where that happens." }
	end
	return nil
end

-- ─────────────────────────────────────────────────────────────────────
-- invites: "party:CODE" in the LaunchData puts the friend in that lobby
-- ─────────────────────────────────────────────────────────────────────
function Retention:inviteCodeOf(plr: Player): string?
	local ok, jd = pcall(function() return plr:GetJoinData() end)
	local data = ok and typeof(jd) == "table" and jd.LaunchData or nil
	local P = Config.PARTY
	return Rules.inviteCode(data, P.CODE_LENGTH, P.CODE_ALPHABET)
end

function Retention:_onJoin(plr: Player)
	if self.isMenu and not self.isMenu() then return end
	local code = self:inviteCodeOf(plr)
	if not code or not self.party or typeof(self.party.joinByCode) ~= "function" then return end
	-- the menu's own hello re-pushes whatever lobby this lands them in
	task.delay(1, function()
		if not plr.Parent then return end
		local ok, okJoin, msg = pcall(self.party.joinByCode, self.party, plr, code, true)
		self:_note(("%s invite -> %s: %s"):format(plr.Name, code, tostring(if ok then msg else okJoin)))
		if ok and not okJoin and typeof(self.party._status) == "function" then
			pcall(self.party._status, self.party, plr, "The lobby you were invited to has gone. " .. tostring(msg or ""), "warn")
		end
	end)
end

-- ─────────────────────────────────────────────────────────────────────
function Retention:start()
	if self.started then return end
	self.started = true
	if self.save and typeof(self.save.onChanged) == "function" then
		self.save:onChanged(function(plr: Player) self:onChanged(plr) end)
	end
	self:hookSave()
	Players.PlayerAdded:Connect(function(plr) self:_onJoin(plr) end)
	Players.PlayerRemoving:Connect(function(plr)
		local uid = plr.UserId
		self.seen[uid] = nil
		self.awarded[uid] = nil
		self.awarding[uid] = nil
		self.member[uid] = nil
		self.lastGroupCheck[uid] = nil
		self.busy[uid] = nil
	end)
	for _, plr in ipairs(Players:GetPlayers()) do
		task.spawn(function()
			self:_onJoin(plr)
			self:onChanged(plr)
		end)
	end
end

function Retention:report(): string
	local live = 0
	for _, b in ipairs(Config.BADGES or {}) do
		if (tonumber(b.id) or 0) > 0 then live += 1 end
	end
	return ("Retention: %d badge(s), %d with ids · week %s · day %d\n%s"):format(
		#(Config.BADGES or {}), live, Rules.weekKey(self.now()), Rules.utcDay(self.now()),
		table.concat(self.log, "\n"))
end

function Retention:describe(): string
	return (self:report():split("\n"))[1]
end

return Retention
