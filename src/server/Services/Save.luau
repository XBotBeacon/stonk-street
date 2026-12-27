--!strict
--[[
	Save — persistent player state, and the only thing in BrokeStreet that is
	allowed to outlive a run.

	The two-currency split (DESIGN.md §3) is the reason this module is small and
	strict about what it touches:

	  BANK  is the party's, resets every run, lives in Bank.luau, and is NEVER
	        written here. Not on load, not on award, not ever. There is
	        deliberately no code path in this file that can reach it.
	  CASH  is the player's, persists forever, is earned from surviving days and
	        quota overflow scaled by difficulty.payoutMult, and buys cosmetics
	        and nothing else.

	That is not a style preference. It is DESIGN.md §10a rules 1 and 3, which
	are the load-bearing ones: the thing that moves on chance (Bank) can never
	be bought, and the thing that can be bought (cosmetics) never moves. Adding
	a `bank` field to a profile, or a Cash-into-Bank conversion, would turn a trading
	game into a policy violation. Do not add one.

	Why it is defensive to the point of paranoia: losing a player's Cash is the
	one bug they will never forgive, and DataStores fail in three ordinary ways
	— no API access in Studio, throttling, and a second server holding the same
	profile. So: session locking, retry with backoff, autosave, a BindToClose
	flush, and a pcall around every single request. When the backing store is
	genuinely unavailable the service degrades to an in-memory profile and says
	so loudly in the log, because a menu that opens and works beats a menu that
	errors on a playtest.

	WIRED BY MAIN AS:

		local Save = require(Services.Save)
		local save = Save.new({})            -- no dependencies; takes deps for symmetry

		-- in the Heartbeat loop, alongside market:step / round:tick
		save:tick(dt)

		-- when a run ends (Lane A owns Round; call this wherever COLLAPSE lands)
		save:awardRunToAll({
			daysSurvived = <number>,
			overflow     = <number>,   -- bank above quota on the last completed day, 0 if none
			difficultyId = round.difficulty.id,
			finalBank    = bank:balance(),
		})

	Save connects its own Players.PlayerAdded / PlayerRemoving and its own
	BindToClose. Main does not need to touch those. It has no remotes of its
	own: client traffic arrives through Party (which owns PartyRequest and
	PartyQuery) and is forwarded to the `profile.*` handlers at the bottom of
	this file. Save pushes state out on ProfileSync.
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Format = require(Shared.Format)
-- S2 (2026-10-05): the `retention` field's default and sanitiser (pure module)
local RetentionRules = require(Shared:WaitForChild("RetentionRules"))

-- Numbers Config does not currently carry. Every one of these is a real tuning
-- knob and should move into Config.SAVE when someone next edits that file.
-- TODO(config): Config.SAVE = { STORE_NAME, LEADERBOARD_NAME, KEY_PREFIX, ... }
local STORE_NAME        = "BrokeStreetProfiles_v1"  -- TODO(config)
local LEADERBOARD_NAME  = "BrokeStreetLifetime_v1"  -- TODO(config)
-- OCT6 RUNS WON (2026-10-07): the lifetime board with the tiebreak packed in
-- (RetentionRules.packLifetime: cash * 1000 + min(runsWon, 999)). The store
-- name IS the version marker: v1 keeps raw Cash (still written, read as the
-- fallback for players not seen since), v2 only ever holds packed values.
local LIFETIME_V2_NAME  = "BrokeStreetLifetime_v2"
-- Best-run boards, split by mode (owner's call, 2026-09-27): the quota does not
-- scale with party size, so a solo run and a four-trader run are not the same
-- contest and do not share a board. Ranked by days survived, bank breaks ties
-- — see recordScore.
local SOLO_BOARD_NAME   = "BrokeStreetBestSolo_v1"   -- TODO(config)
local GROUP_BOARD_NAME  = "BrokeStreetBestGroup_v1"  -- TODO(config)
local KEY_PREFIX        = "p_"                       -- TODO(config)
local SCHEMA_VERSION    = 1                          -- TODO(config)
--[[
	LIVE BUG 2026-10-11 (docs/LIVE_BUG_2026-10-11.md): the lock timings.
	A lock used to stay "fresh" for 300 s and was only refreshed by the
	120-140 s autosave, so a lock left behind by a server that never let go
	(a Studio playtest stopped mid-write, a crashed server, a failed release)
	blocked every live join for up to five minutes, and the join gave up at
	25 s with a kick. Now every resident profile is written (the write IS the
	lock refresh) every LOCK_HEARTBEAT seconds, so a living server's lock is
	never older than ~35 s, and a lock older than LOCK_STALE can only belong
	to a server that is gone: it is taken. 90 s = three missed heartbeats.
]]
local AUTOSAVE_INTERVAL = 30                         -- TODO(config) seconds between writes of every resident profile (= the lock heartbeat; was 120)
local LOCK_STALE        = 90                         -- TODO(config) seconds before another server may take a lock (was 300)
local LOCK_FUTURE_SKEW  = 120    -- a lock stamped further in the future than this came from a wrong clock: not honoured
local LOAD_RETRIES      = 6                          -- TODO(config) load ERRORS (not lock waits) before the session goes unsaved (was 4)
local LOAD_RECOVER_TRIES = 4     -- after a failed load: background re-reads, LOAD_RECOVER_GAP apart
local LOAD_RECOVER_GAP   = 15
local SAVE_RETRIES      = 4                          -- TODO(config)
local BACKOFF_BASE      = 0.8                        -- TODO(config) seconds; multiplied by attempt number
local HISTORY_CAP       = 20                         -- TODO(config) run summaries kept per player
local LEADERBOARD_TOP   = 10                         -- TODO(config)
local DEGRADE_AFTER     = 3                          -- TODO(config) (S1: now only reported; see _degrade)
-- S1 (2026-10-05): DataStore safety. See "S1 — DATA SAFETY" below _ok.
-- LIVE BUG 2026-10-11: a join now waits until another server's lock would be
-- STALE (and is then taken) instead of giving up at 25 s. Only a lock that
-- is still being refreshed past this -- a server that is alive and still
-- has the player -- ends in a kick. The client shows "your last session is
-- still closing" for the whole wait (BS_SaveState, client/SaveStatus).
local LOCK_WAIT_CAP     = LOCK_STALE + 15 -- seconds (was 25)
local SAVE_DEBOUNCE     = 3      -- seconds: writes asked for inside this window become one write
local BUDGET_WAIT_CAP   = 10     -- seconds to wait for DataStore request budget before trying anyway
local LEADERBOARD_CACHE = 60     -- seconds one GetSortedAsync page is reused, per board
local AUTOSAVE_JITTER   = 5      -- seconds of random spread on each autosave round (was 20, with a 120 s round)
local BACKUP_STORE_NAME = "BrokeStreetProfileBackups_v1" -- a NEW store; the profile keys are untouched
local BACKUP_KEEP       = 3      -- daily backups kept per player (newest first)
-- LIVE BUG 2026-10-11: Roblox shows any Kick as "kicked by this experience
-- or its moderators", so the sentence has to say on its own that it is a
-- save problem, not a ban, and what to do.
local LOCKED_MESSAGE    = "STONK STREET: your save is still open on another game server, so it was not loaded. "
	.. "This is not a ban and nothing is lost. Rejoin in 2 minutes."
local LOAD_FAILED_NOTICE = "Your save could not be loaded. Nothing from this session will be saved. Rejoin to try again."
-- LIVE BUG 2026-10-11: what a Studio playtest says in SETTINGS (view.saveNotice)
local STUDIO_READONLY_NOTICE = "STUDIO: your live save was READ, not locked or written. Nothing this playtest changes is saved."
-- Opt-in, Studio only: Workspace attribute that lets a playtest WRITE the
-- live profile (to deliberately fix it from Studio). Off by default; see
-- Save.new.
local STUDIO_WRITE_ATTR = "BS_StudioWritesLive"
-- The Player attribute the client reads for the "loading your save" state.
local STATE_ATTR = "BS_SaveState"

-- Cash payout. Survive days, beat quota, get paid — scaled by the difficulty's
-- payoutMult so WOLF is worth the arrest. Deliberately modest: cosmetics should
-- take several runs, or the shop is empty by day two.
--
-- These two are economy balance levers rather than implementation details, so
-- they live in Config (moved there at integration). The fallbacks exist only so
-- that an older Config cannot silently make every run pay zero — a missing
-- number here would look like "the game stopped giving me money", which is the
-- hardest kind of bug to report.
local CASH_PER_DAY       = tonumber(Config.CASH_PER_DAY) or 2_500
local CASH_OVERFLOW_RATE = tonumber(Config.CASH_OVERFLOW_RATE) or 0.04

-- OCT6 RUNS WON: a difficulty's full run length (Config.RUN.DAYS), for
-- deriving old profiles' wins from history
local function runDaysFor(diffId: string): number
	local run = (Config :: any).RUN or {}
	return tonumber((run.DAYS or {})[diffId]) or tonumber(run.DEFAULT_DAYS) or 7
end

local DEFAULT_SETTINGS = {
	music   = 0.60,  -- TODO(config)
	sfx     = 0.80,  -- TODO(config)
	uiScale = 1.00,  -- TODO(config)
	-- 1 once the first-run tutorial has been seen (finished or skipped), so
	-- it never comes back. A setting rather than a new field so it rides the
	-- existing sanitise / setSetting / view path untouched (2026-10-01).
	tutorial = 0,
	-- S4 (2026-10-05): LOW EFFECTS. 0 = AUTO (low only at Roblox graphics
	-- 1-3), 1 = always low. Client-side visual cuts only (UI/Quality).
	lowFx = 0,
	-- M1 (2026-10-05): 1 once the first-purchase card has been shown (or the
	-- player bought anything), so it never comes back. Additive; 0 default.
	offerSeen = 0,
	-- LIVE BUG 2026-10-11: 1 = the dev panel's SHOW THE TUTORIAL AGAIN asked
	-- for a replay. The tutorial is now only due for a profile with no runs
	-- (view.tutorialDue), so a veteran's replay needs its own flag. Cleared
	-- when the tutorial is seen. Additive; 0 default.
	tutorialAgain = 0,
}
local UI_SCALE_MIN = 0.75  -- TODO(config)
local UI_SCALE_MAX = 1.50  -- TODO(config)

local JOB_ID = game.JobId ~= "" and game.JobId or ("studio_%d"):format(math.random(1, 1e9))

export type Profile = {
	version: number,
	cash: number,
	cosmetics: { [string]: boolean },
	equipped: { [string]: string },
	redeemed: { [string]: boolean },
	-- Developer-product receipts already granted: PurchaseId -> os.time().
	-- Written BEFORE ProcessReceipt answers PurchaseGranted (Purchases.luau),
	-- so a re-delivered receipt is recognised and never granted twice.
	receipts: { [string]: number },
	-- L3a (2026-10-04), PASS_LOADOUT: up to three saved `equipped` maps,
	-- keyed "1".."3" (string keys: a sparse array does not survive a
	-- DataStore round trip). Only read or written while the pass is owned.
	loadouts: { [string]: { [string]: string } },
	-- L3a, PASS_FLOOR_BOSS: the nameplate the player typed, RAW. It is never
	-- shown to anybody else as stored: Services/Passes filters it through
	-- TextService every time it goes on the corner desk.
	plate: string,
	settings: { [string]: number },
	stats: { [string]: number },
	history: { any },
	-- V8 PAYDAY (2026-10-09): the last run's paycheck sheet (Services/Payday)
	-- and whether the menu has shown it; false when there is none.
	lastPay: any,
	-- S2 (2026-10-05): login streak, daily challenges, earned badges, this
	-- week's best runs. Shape and sanitising: shared/RetentionRules.luau.
	retention: any,
}

local Save = {}
Save.__index = Save

-- ─────────────────────────────────────────────────────────────────────
-- defaults & sanitising
-- A profile read back from the store is UNTRUSTED: it may be from an older
-- schema, or hand-edited, or half-written. Every field is rebuilt from a known
-- default and only overwritten when the stored value is the right shape.
-- ─────────────────────────────────────────────────────────────────────
local function defaultProfile(): Profile
	return {
		version = SCHEMA_VERSION,
		cash = 0,
		cosmetics = {},
		equipped = {},
		redeemed = {},
		receipts = {},
		loadouts = {},
		plate = "",
		settings = {
			music = DEFAULT_SETTINGS.music,
			sfx = DEFAULT_SETTINGS.sfx,
			uiScale = DEFAULT_SETTINGS.uiScale,
			tutorial = DEFAULT_SETTINGS.tutorial,
			lowFx = DEFAULT_SETTINGS.lowFx, -- S4
			offerSeen = DEFAULT_SETTINGS.offerSeen, -- M1 (2026-10-05)
			tutorialAgain = DEFAULT_SETTINGS.tutorialAgain, -- LIVE BUG 2026-10-11
		},
		stats = {
			runs = 0,
			daysSurvived = 0,
			bestDay = 0,
			bestBank = 0,
			lifetimeCash = 0,
			arrests = 0,
			liquidations = 0,
			bestSoloDays = 0,
			bestSoloBank = 0,
			bestGroupDays = 0,
			bestGroupBank = 0,
			runsWon = 0,   -- OCT6 RUNS WON: runs cashed out (survived to CASHOUT), not dev-tainted
		},
		history = {},
		retention = RetentionRules.defaultState(),  -- S2 (2026-10-05)
		lastPay = false,  -- V8 PAYDAY
	}
end

Save.defaultProfile = defaultProfile -- S1 (2026-10-05): for Dev/Tests/SaveSafety
-- LIVE BUG 2026-10-11: the timings, for Dev/Tests/SaveSafety
Save.LOCK_STALE = LOCK_STALE
Save.LOCK_WAIT_CAP = LOCK_WAIT_CAP
Save.LOCK_FUTURE_SKEW = LOCK_FUTURE_SKEW
Save.AUTOSAVE_INTERVAL = AUTOSAVE_INTERVAL
Save.LOAD_RETRIES = LOAD_RETRIES
Save.LOAD_RECOVER_TRIES = LOAD_RECOVER_TRIES
Save.LOCKED_MESSAGE = LOCKED_MESSAGE

--[[
	LIVE BUG 2026-10-11: does this lock stop server `job` taking the
	profile? One rule for _acquire and _write. A lock does NOT block when it
	is ours, absent, STALE (older than LOCK_STALE: its server is gone, since
	a living one refreshes it every AUTOSAVE_INTERVAL), stamped implausibly
	far in the FUTURE (a wrong clock would otherwise make it fresh for as
	long as the clock is wrong), or written by a STUDIO session -- a Studio
	lock (`studio = true`, or the old "studio_<n>" jobId the earlier build
	left in the owner's record today) never blocks anyone, so a playtest can
	never keep a real player out. A live server that takes one simply wins;
	the Studio session's later writes are then refused as "session moved".
]]
local function isStudioLock(lock: any): boolean
	if typeof(lock) ~= "table" then return false end
	if lock.studio == true then return true end
	return typeof(lock.jobId) == "string" and lock.jobId:sub(1, 7) == "studio_"
end

local function lockBlocks(lock: any, job: string, now: number): boolean
	if typeof(lock) ~= "table" or lock.jobId == job then return false end
	if isStudioLock(lock) then return false end
	local age = now - (tonumber(lock.at) or 0)
	if age < -LOCK_FUTURE_SKEW then return false end
	return age < LOCK_STALE
end
Save.lockBlocks = lockBlocks
Save.isStudioLock = isStudioLock

local function cosmeticById(id: string)
	for _, c in ipairs(Config.COSMETICS) do
		if c.id == id then return c end
	end
	return nil
end

-- L3a: a Robux-tier item (THE WARDROBE's suits). Never in `cosmetics`,
-- never bought here; owned only while its pass is (Save:setPassOwnership).
local function passItemById(id: any)
	local f = (Config :: any).passCosmetic
	return if f then f(id) else nil
end

-- Either tier: what an equipped / loadout entry may name.
local function wearableById(id: any)
	if typeof(id) ~= "string" then return nil end
	return cosmeticById(id) or passItemById(id)
end

local LOADOUT_SLOTS = tonumber(((Config :: any).PASSES or {}).LOADOUT_SLOTS) or 3
local PLATE_MAX = tonumber(((Config :: any).PASSES or {}).PLATE_MAX) or 20

-- A typed nameplate, made safe to STORE (not to show: that is the filter's
-- job). Printable characters only, single spaces, trimmed, capped.
local function cleanPlate(raw: any): string
	if typeof(raw) ~= "string" or #raw > 400 then return "" end
	if utf8.len(raw) == nil then return "" end
	local s = raw:gsub("%c", " ")
	s = s:gsub("%s+", " ")
	s = s:gsub("^%s+", "")
	s = s:gsub("%s+$", "")
	local n = utf8.len(s) or 0
	if n > PLATE_MAX then
		s = s:sub(1, (utf8.offset(s, PLATE_MAX + 1) :: number) - 1)
	end
	return s
end
Save.cleanPlate = cleanPlate

-- S1 (2026-10-05): a finite number or the fallback
local function finiteOr(v: any, fallback: number): number
	if typeof(v) == "number" and v == v and v < math.huge and v > -math.huge then return v end
	return fallback
end

--[[
	S1 (2026-10-05): THE MIGRATION HOOK. MIGRATIONS[v] turns a version-v
	record into a version-(v+1) one; `migrate` walks the chain up to
	SCHEMA_VERSION. Version 0 (records written before the field existed) is
	identical to 1. When the shape ever changes: bump SCHEMA_VERSION, add
	MIGRATIONS[old] here, and keep every old key readable. Never rename or
	drop a stored key — additive only (see the S1 entry in ISSUES.md).
]]
local MIGRATIONS: { [number]: (any) -> any } = {
	[0] = function(raw) return raw end,
}
local function migrate(raw: any): any
	local v = math.floor(finiteOr(raw.version, 0))
	while v < SCHEMA_VERSION do
		local step = MIGRATIONS[v]
		if step then
			local ok, out = pcall(step, raw)
			if ok and typeof(out) == "table" then raw = out end
		end
		v += 1
	end
	return raw
end

local function sanitise(raw: any): Profile
	local p = defaultProfile()
	if typeof(raw) ~= "table" then return p end

	-- S1 (2026-10-05): schema version + migration chain, and fields this
	-- build does not know (a newer build's, if this one is a rollback) are
	-- carried in __extra and written back untouched — never dropped.
	raw = migrate(raw)
	p.version = math.max(math.floor(finiteOr(raw.version, SCHEMA_VERSION)), SCHEMA_VERSION)
	local extra = {}
	for k, v in pairs(raw) do
		if typeof(k) == "string" and (p :: any)[k] == nil and k ~= "lock" and k:sub(1, 2) ~= "__" then
			extra[k] = v
		end
	end
	if next(extra) ~= nil then (p :: any).__extra = extra end

	if typeof(raw.cash) == "number" and raw.cash == raw.cash and raw.cash < math.huge then -- S1: finite only
		p.cash = math.max(math.floor(raw.cash), 0)
	end

	if typeof(raw.cosmetics) == "table" then
		for id, owned in pairs(raw.cosmetics) do
			-- S1 (2026-10-05): ids no longer in Config are KEPT in the record
			-- (they were dropped, and the next write made the loss permanent).
			-- `view` and the shop list only known ids, and equip/grant only
			-- ever name Config items, so a retired one cannot resurface.
			if owned == true and typeof(id) == "string" and #id <= 64 then
				p.cosmetics[id] = true
			end
		end
	end

	if typeof(raw.equipped) == "table" then
		for kind, id in pairs(raw.equipped) do
			if typeof(kind) == "string" and typeof(id) == "string" and p.cosmetics[id] then
				p.equipped[kind] = id
			elseif typeof(kind) == "string" then
				-- L3a: a Robux-tier item stays equipped across sessions; whether
				-- it is WORN is asked of the pass every time (equippedOf)
				local item = passItemById(id)
				if item and item.kind == kind then p.equipped[kind] = id end
			end
		end
	end

	-- L3a: saved loadouts. Each entry must name a real item of that slot;
	-- anything else is dropped, never guessed at.
	if typeof(raw.loadouts) == "table" then
		for i = 1, LOADOUT_SLOTS do
			local lo = raw.loadouts[tostring(i)]
			if typeof(lo) == "table" then
				local clean = {}
				for kind, id in pairs(lo) do
					local item = if typeof(kind) == "string" then wearableById(id) else nil
					if item and tostring(item.kind or "flair") == kind then clean[kind] = id end
				end
				p.loadouts[tostring(i)] = clean
			end
		end
	end

	p.plate = cleanPlate(raw.plate)

	-- S2 (2026-10-05): additive field; a profile without it gets the default
	p.retention = RetentionRules.sanitise(raw.retention)
	-- V8 PAYDAY: the last paycheck is display-only (the Cash was paid when it
	-- was issued); kept if it is a table, never trusted for money
	if typeof(raw.lastPay) == "table" then p.lastPay = raw.lastPay end

	--[[
		Redeemed codes. Unlike cosmetics these are NOT dropped when the id
		leaves Config: a retired code must stay redeemed, or bringing the same
		string back for a later event would pay everyone who claimed it the
		first time all over again.
	]]
	if typeof(raw.redeemed) == "table" then
		for code, used in pairs(raw.redeemed) do
			if used == true and typeof(code) == "string" and #code <= 40 then
				p.redeemed[code] = true
			end
		end
	end

	--[[
		Granted receipts. Kept newest-first up to Config.PURCHASES.RECEIPT_CAP:
		Roblox only re-delivers receipts that were never granted, so an old
		PurchaseId falling off the end can never come back to be paid twice.
	]]
	if typeof(raw.receipts) == "table" then
		local list = {}
		for pid, at in pairs(raw.receipts) do
			if typeof(pid) == "string" and #pid <= 64 and typeof(at) == "number" and at == at then
				table.insert(list, { pid = pid, at = at })
			end
		end
		table.sort(list, function(a, b) return a.at > b.at end)
		local cap = tonumber(Config.PURCHASES and Config.PURCHASES.RECEIPT_CAP) or 100
		for i = 1, math.min(#list, cap) do
			p.receipts[list[i].pid] = list[i].at
		end
	end

	if typeof(raw.settings) == "table" then
		for key, def in pairs(DEFAULT_SETTINGS) do
			local v = raw.settings[key]
			if typeof(v) == "number" and v == v then
				if key == "uiScale" then
					p.settings[key] = math.clamp(v, UI_SCALE_MIN, UI_SCALE_MAX)
				else
					p.settings[key] = math.clamp(v, 0, 1)
				end
			else
				p.settings[key] = def
			end
		end
	end

	if typeof(raw.stats) == "table" then
		for key in pairs(p.stats) do
			local v = raw.stats[key]
			if typeof(v) == "number" and v == v and v < math.huge then -- S1: finite only
				p.stats[key] = math.max(math.floor(v), 0)
			end
		end
	end

	if typeof(raw.history) == "table" then
		for _, h in ipairs(raw.history) do
			if typeof(h) == "table" then
				-- S1 (2026-10-05): a NaN / inf number in an old row becomes 0
				for k, v in pairs(h) do
					if typeof(v) == "number" and not (v == v and v < math.huge and v > -math.huge) then h[k] = 0 end
				end
				table.insert(p.history, h)
			end
			if #p.history >= HISTORY_CAP then break end
		end
	end

	-- OCT6 RUNS WON: a profile from before stats.runsWon gets it from its
	-- saved history (a lower bound: history keeps the last HISTORY_CAP runs)
	local rawWon = if typeof(raw.stats) == "table" then raw.stats.runsWon else nil
	if typeof(rawWon) ~= "number" then
		p.stats.runsWon = math.min(RetentionRules.runsWonFromHistory(p.history, runDaysFor), p.stats.runs)
	end

	return p
end

-- ─────────────────────────────────────────────────────────────────────
-- construction
-- ─────────────────────────────────────────────────────────────────────
function Save.new(deps: any?)
	local self = setmetatable({}, Save)
	self.changeListeners = {} :: { (Player) -> () }
	deps = deps or {}

	self.profiles = {} :: { [number]: Profile }   -- userId -> profile
	self.dirty = {} :: { [number]: boolean }
	self.loading = {} :: { [number]: boolean }
	self.nameCache = {} :: { [number]: string }

	self.live = false          -- is the real DataStore usable?
	self.fails = 0
	self.autosaveAccum = 0
	self.closing = false

	--[[
		S1 (2026-10-05): everything that touches the outside world can be
		injected, so Dev/Tests/SaveSafety runs the real module over fake stores
		with a fake clock and no Players wiring:
		  store, backupStore, leaderboardStore, modeBoards  fake DataStores
		  passive = true      no PlayerAdded / PlayerRemoving / BindToClose
		  profileSync         { FireClient = fn }
		  jobId, wait, clock, isStudio, budget(kind) -> number, kick(plr, msg)
	]]
	self.jobId = deps.jobId or JOB_ID
	self.waitFn = deps.wait
	self.clockFn = deps.clock
	self.isStudioFn = deps.isStudio
	self.budgetFn = deps.budget
	self.kickFn = deps.kick
	self.nameFn = deps.nameOf -- FAULT HUNT 2026-10-11: (userId) -> name, for the tests
	self.saveQueued = {} :: { [number]: boolean }
	self.loadFailed = {} :: { [number]: string }
	self.backedUp = {} :: { [number]: string }
	self.lbCache = {} :: { [string]: any }
	self.autosaveNext = AUTOSAVE_INTERVAL

	self.profileSync = deps.profileSync or Remotes.get("ProfileSync")
	-- LIVE BUG 2026-10-11: what each player's load is doing right now
	-- (mirrored to the Player attribute BS_SaveState for the client) and
	-- when this server last stamped each lock (for the heartbeat's skip rule)
	self.saveStates = {} :: { [number]: string }
	self.lockAt = {} :: { [number]: number }

	local ok, store = true, deps.store
	if store == nil then
		ok, store = pcall(function()
			return DataStoreService:GetDataStore(STORE_NAME)
		end)
	end
	if ok and store then
		self.store = store
		self.live = true
	else
		self.store = nil
		warn("[Save] DataStoreService unavailable — running on in-memory profiles. Nothing will persist.")
	end

	--[[
		LIVE BUG 2026-10-11: STUDIO IS READ-ONLY AGAINST THE LIVE STORE.
		A Studio playtest (dozens a day, by agents, on the owner's account)
		used to take the session LOCK on her real profile and write it back.
		Stopping a playtest does not reliably let the release write finish,
		so the lock stayed "fresh" (300 s) and her next real join waited 25 s
		on it and was kicked; worse, Studio force-STOLE the lock from a live
		server she was actually playing in, so that server's saves were then
		refused. Now a Studio session over the REAL store reads the profile
		with GetAsync, never takes a lock and never writes it (profiles carry
		__readOnly; _write refuses them). Everything works for the session and
		vanishes at Stop -- which also ends Studio "litter" in her profile.
		Opt-in for deliberate repairs from Studio: Workspace attribute
		BS_StudioWritesLive = true before pressing Play (Studio still never
		takes a LIVE server's lock; see lockBlocks). An injected store (the
		test suites' fakes) is never read-only unless deps.readOnly says so.
	]]
	if deps.readOnly ~= nil then
		self.readOnly = deps.readOnly == true
	elseif deps.store == nil and RunService:IsStudio() then
		local optIn = false
		pcall(function() optIn = workspace:GetAttribute(STUDIO_WRITE_ATTR) == true end)
		self.readOnly = not optIn
		if optIn then
			warn("[Save] STUDIO WRITES THE LIVE STORE (Workspace." .. STUDIO_WRITE_ATTR .. " = true). Turn it off when done.")
		end
	else
		self.readOnly = false
	end
	-- S1: the rolling daily backup (a separate store; see _backup)
	if deps.backupStore ~= nil or deps.passive then
		self.backupStore = deps.backupStore
	else
		local okK, bk = pcall(function()
			return DataStoreService:GetDataStore(BACKUP_STORE_NAME)
		end)
		self.backupStore = okK and bk or nil
	end
	if deps.passive then
		self.leaderboardStore = deps.leaderboardStore
		self.lifetimeBoard = deps.lifetimeBoard -- OCT6 RUNS WON (v2, packed)
		self.modeBoards = deps.modeBoards or {}
		return self
	end

	local okL, lb = pcall(function()
		return DataStoreService:GetOrderedDataStore(LEADERBOARD_NAME)
	end)
	self.leaderboardStore = okL and lb or nil
	-- OCT6 RUNS WON: the packed lifetime board (v2)
	local okV, lv = pcall(function()
		return DataStoreService:GetOrderedDataStore(LIFETIME_V2_NAME)
	end)
	self.lifetimeBoard = okV and lv or nil
	self.modeBoards = {}
	for mode, name in pairs({ solo = SOLO_BOARD_NAME, group = GROUP_BOARD_NAME }) do
		local okB, b = pcall(function()
			return DataStoreService:GetOrderedDataStore(name)
		end)
		self.modeBoards[mode] = okB and b or nil
	end

	-- Players wiring lives here rather than in Main: a profile must be loaded
	-- before anything can read it, and Main has no business knowing the order.
	Players.PlayerAdded:Connect(function(plr)
		self:_load(plr)
	end)
	for _, plr in ipairs(Players:GetPlayers()) do
		task.spawn(function() self:_load(plr) end)
	end

	Players.PlayerRemoving:Connect(function(plr)
		self:_release(plr)
	end)

	game:BindToClose(function()
		self.closing = true
		self:flushAll()
	end)

	print(("[Save] up — backing store %s, job %s")
		:format(if self.readOnly and self.live then "LIVE (READ-ONLY: Studio)"
			elseif self.live then "LIVE" else "IN-MEMORY", self.jobId))

	return self
end

--[[
	S1 (2026-10-05): three failures in a row (any player, even plain
	throttling) used to flip `live` off FOREVER and silently stop every save
	on the server. Now an ordinary failure is only counted and retried; the
	next request simply tries again, so the store "comes back" on its own.
	Only a refusal that cannot change while the server lives (Studio with
	API access off: 403 / StudioAccessToApisNotAllowed) goes in-memory.
]]
--[[
	LIVE BUG 2026-10-11: this matched ANY message containing "API Services"
	or "403" -- and Roblox's ordinary transient error reads "502: API
	Services rejected request ...". One such hiccup in a LIVE server flipped
	it to in-memory for good: every later join got a blank profile that
	looked loaded ($0, the first-run tutorial) and nothing anyone did was
	saved or released. Now only the real Studio refusal matches (the code
	403 at the start, or the named error), and _degrade only honours it in
	Studio: a live place always has API access.
]]
local function isConfigError(err: any): boolean
	local s = tostring(err)
	return s:find("StudioAccessToApisNotAllowed", 1, true) ~= nil
		or s:match("^%s*403%D") ~= nil
end
Save.isConfigError = isConfigError

function Save:_degrade(op: string, err: any)
	self.fails += 1
	self.lastError = tostring(err)
	warn(("[Save] %s failed (%d in a row; threshold %d is now report-only): %s")
		:format(op, self.fails, DEGRADE_AFTER, tostring(err)))
	if self.live and self:_studio() and isConfigError(err) then
		self.live = false
		warn("[Save] the DataStore refused this place outright — IN-MEMORY profiles for this server. " ..
			"In Studio this means Game Settings > Security > Enable Studio Access to API Services is off.")
	end
end

function Save:_ok()
	if self.fails > 0 then
		print(("[Save] DataStore answering again after %d failure(s)"):format(self.fails))
	end
	self.fails = 0
end

-- ─────────────────────────────────────────────────────────────────────
-- S1 — DATA SAFETY (2026-10-05). Small helpers, each with a default so a
-- Save built without Save.new (the Passes suite's bareSave) still works.
-- ─────────────────────────────────────────────────────────────────────
function Save:_job(): string
	return self.jobId or JOB_ID
end

function Save:_wait(s: number)
	(self.waitFn or task.wait)(s)
end

function Save:_now(): number
	return (self.clockFn or os.clock)()
end

function Save:_studio(): boolean
	if self.isStudioFn then return self.isStudioFn() == true end
	return RunService:IsStudio()
end

-- Requests of this kind the server may make right now (math.huge if unknown).
function Save:_budget(kind: Enum.DataStoreRequestType): number
	if self.budgetFn then return tonumber(self.budgetFn(kind)) or 0 end
	local ok, n = pcall(function()
		return DataStoreService:GetRequestBudgetForRequestType(kind)
	end)
	return if ok and typeof(n) == "number" then n else math.huge
end

-- Wait (up to BUDGET_WAIT_CAP) until one request of this kind is in budget.
-- Never refuses: past the cap the request goes anyway and Roblox queues it.
function Save:_awaitBudget(kind: Enum.DataStoreRequestType)
	local deadline = self:_now() + BUDGET_WAIT_CAP
	while self:_budget(kind) < 1 and self:_now() < deadline do
		self:_wait(0.5)
	end
end

--[[
	Ask for a write SOON instead of NOW. Every profile.* action used to fire
	its own immediate UpdateAsync (saveLoadout could be pressed every 0.2 s);
	now a burst of edits inside SAVE_DEBOUNCE becomes one write. Receipts do
	NOT come through here: `commit` still writes synchronously.
]]
function Save:_saveSoon(userId: number)
	self.dirty[userId] = true
	self.saveQueued = self.saveQueued or {}
	if self.saveQueued[userId] then return end
	self.saveQueued[userId] = true
	task.delay(SAVE_DEBOUNCE, function()
		self.saveQueued[userId] = nil
		if self.profiles[userId] and self.dirty[userId] then
			self:_write(userId, false)
		end
	end)
end

-- Let go of a lock this server holds WITHOUT writing the profile (a player
-- who left while their load was still in flight).
function Save:_releaseLock(userId: number)
	if not self.store or self.readOnly then return end -- LIVE BUG 2026-10-11: read-only never locked
	local job = self:_job()
	local ok, err = pcall(function()
		self.store:UpdateAsync(KEY_PREFIX .. tostring(userId), function(old)
			if typeof(old) ~= "table" or typeof(old.lock) ~= "table" or old.lock.jobId ~= job then
				return nil
			end
			old.lock = nil
			return old
		end)
	end)
	if not ok then warn("[Save] lock release failed: " .. tostring(err)) end
end

--[[
	LIVE BUG 2026-10-11: say where this player's load stands. Mirrored to
	the Player attribute BS_SaveState, which client/SaveStatus and
	MenuController read: the menu used to open on an EMPTY profile after 6 s
	($0, blank streak, blank TODAY'S THREE) while the server sat in a lock
	wait, with nothing on screen to say why. States:
	  loading   reading the store
	  waiting   another server still holds the lock; waiting for it to let go
	  ready     loaded, locked, saving
	  readonly  Studio: read from the live store, never written
	  memory    no store (Studio with API access off)
	  failed    could not be read: a blank, UNSAVED session (retried behind)
	A fake player (the test suites') has no SetAttribute: only the map is set.
]]
function Save:_state(plr: any, state: string)
	self.saveStates = self.saveStates or {}
	local userId = if typeof(plr) == "Instance" or typeof(plr) == "table" then plr.UserId else nil
	if userId then self.saveStates[userId] = state end
	if typeof(plr) == "Instance" then
		pcall(function() plr:SetAttribute(STATE_ATTR, state) end)
	end
end

function Save:stateOf(userId: number): string?
	return (self.saveStates or {})[userId]
end

--[[
	THE ROLLING BACKUP. Once per player per UTC day, the profile exactly as it
	was READ at join (before this session changed anything) is copied into a
	separate store, BACKUP_STORE_NAME, key "p_<userId>":
	    { v = 1, days = { ["2026-10-05"] = <stored profile>, ... } }
	keeping the newest BACKUP_KEEP days. Additive: the real profile store and
	its keys are never touched by this. Restoring is a manual owner action
	(Save:backupsOf in the command bar, then a deliberate write) — never
	automatic. Skipped when the UpdateAsync budget is low; a missed day only
	means one fewer restore point.
]]
function Save:_backup(userId: number, raw: any)
	if not self.backupStore or typeof(raw) ~= "table" then return end
	if self.readOnly then return end -- LIVE BUG 2026-10-11: a Studio session writes nothing
	local day = os.date("!%Y-%m-%d") :: string
	self.backedUp = self.backedUp or {}
	if self.backedUp[userId] == day then return end
	if self:_budget(Enum.DataStoreRequestType.UpdateAsync) < 4 then return end
	local ok, err = pcall(function()
		self.backupStore:UpdateAsync(KEY_PREFIX .. tostring(userId), function(old)
			local rec = if typeof(old) == "table" then old else {}
			local days = if typeof(rec.days) == "table" then rec.days else {}
			if days[day] ~= nil then return nil end
			days[day] = raw
			local keys = {}
			for k in pairs(days) do
				if typeof(k) == "string" then table.insert(keys, k) end
			end
			table.sort(keys, function(a, b) return a > b end)
			for i = BACKUP_KEEP + 1, #keys do days[keys[i]] = nil end
			rec.days = days
			rec.v = 1
			return rec
		end)
	end)
	if ok then
		self.backedUp[userId] = day
	else
		warn("[Save] daily backup failed (the profile itself is fine): " .. tostring(err))
	end
end

-- Owner tool (command bar): the kept backups for one user, newest first.
function Save:backupsOf(userId: number): { any }
	local out = {}
	if not self.backupStore then return out end
	local ok, rec = pcall(function()
		return self.backupStore:GetAsync(KEY_PREFIX .. tostring(userId))
	end)
	if ok and typeof(rec) == "table" and typeof(rec.days) == "table" then
		for day, profile in pairs(rec.days) do
			table.insert(out, { day = day, profile = profile })
		end
		table.sort(out, function(a, b) return a.day > b.day end)
	end
	return out
end

-- Can a receipt be made durable for this player right now? (Purchases asks
-- BEFORE granting, so a profile that can never be written is not granted.)
function Save:canCommit(plr: Player): boolean
	local p: any = self.profiles[plr.UserId]
	if not p or p.__noSave or p.__handedOff then return false end
	-- PRELIVE (2026-10-22): mid-handoff too. The release write is already
	-- in flight; a receipt granted now may or may not ride it, so it waits
	-- for the next server, which can say for certain.
	if p.__handingOff then return false end
	-- LIVE BUG 2026-10-11: a Studio read-only profile is Studio, where
	-- nothing is really charged: same answer as Studio in-memory
	if p.__readOnly then return true end
	if not self.live or not self.store then return self:_studio() end
	return true
end

--[[
	PRELIVE (2026-10-22): THE TELEPORT WINDOW. Once `handoff` has started
	(__handingOff) or finished (__handedOff), this server will never write
	the profile again, so a change made now is either lost (the teleport
	lands) or written by `reclaim` (it fails). A BUY in that window used to
	say "Purchased", take the Cash in memory, and vanish on the other side.
	Every public player-facing write below now refuses up front, BEFORE it
	changes anything, with this sentence; the profile is left exactly as it
	was. A failed handoff's `reclaim` clears the flag and they work again.

	Not refused, on purpose (unknown is not gone; never drop data):
	  * awardRun / awardRunToAll: Main pays at COLLAPSE/CASHOUT, long before
	    the return handoff. If one ever lands late, the in-memory pay is
	    still written by `reclaim` on a failed teleport; refusing would drop it.
	  * the Studio-only dev writes (devReset, devDropRuns).
]]
Save.IN_TRANSIT_MESSAGE = "The trip is under way. Try again when you land."

function Save:inTransit(plr: Player): boolean
	local p: any = self.profiles[plr.UserId]
	return p ~= nil and (p.__handedOff == true or p.__handingOff == true)
end

-- ─────────────────────────────────────────────────────────────────────
-- load / save
-- ─────────────────────────────────────────────────────────────────────
local function keyFor(userId: number): string
	return KEY_PREFIX .. tostring(userId)
end

--[[
	Take the session lock and return the profile.

	The lock is a jobId stamped into the record, refreshed by every autosave.

	S1 (2026-10-05): a FRESH lock held by another server is NEVER taken any
	more. The old rule force-stole it after ~4.8 s, which on a quick rejoin
	or a teleport meant the old server's final write (a few seconds behind)
	was refused as "session moved": a rollback. Now the join waits up to
	LOCK_WAIT_CAP for the other server to let go (its PlayerRemoving write
	releases it), and past that returns (nil, "locked") so _load can refuse
	the join with a plain sentence. A lock older than LOCK_STALE belongs to a
	dead server and is taken as before. (STUDIO kept the old force after
	LOAD_RETRIES until 2026-10-11 -- and that force is what took a live
	server's lock from under the owner. Removed; see below.)

	Returns (profile?, why?, stored?): why = "locked" | "error" | "left";
	`stored` is the record's profile exactly as read (for the daily
	backup), nil for a brand-new player.

	LIVE BUG 2026-10-11, what changed here:
	  * freshness is lockBlocks: LOCK_STALE is 90 s (a living server
	    refreshes every AUTOSAVE_INTERVAL = 30 s), a Studio lock never
	    blocks, a lock from a wrong future clock is not honoured;
	  * the wait runs to LOCK_WAIT_CAP = LOCK_STALE + 15, i.e. until a dead
	    server's lock has certainly gone stale and been taken, so a lock left
	    by a server that is gone can no longer end in a kick;
	  * `onWait` is called once when the wait starts (the client is told,
	    BS_SaveState = "waiting"), `alive` stops the wait for a player who
	    left;
	  * the old Studio FORCE (steal after LOAD_RETRIES) is gone: it took the
	    lock from the live server the owner was playing in. A Studio session
	    blocked by a live lock now READS the profile instead (__readOnly);
	  * a read-only Save (Studio over the live store) never calls UpdateAsync
	    here: see _readOnlyLoad.
]]
function Save:_acquire(userId: number, onWait: (() -> ())?, alive: (() -> boolean)?): (Profile?, string?, any)
	if not self.live or not self.store then return nil, "error", nil end
	if self.readOnly then
		local p, why = self:_readOnlyLoad(userId)
		return p, why, nil
	end
	local key = keyFor(userId)
	local job = self:_job()
	local studio = self:_studio()
	local started = self:_now()
	local attempt, errors = 0, 0
	local toldWaiting = false

	while true do
		attempt += 1
		local blocked = false
		local stored: any = nil

		self:_awaitBudget(Enum.DataStoreRequestType.UpdateAsync)
		local ok, result = pcall(function()
			return self.store:UpdateAsync(key, function(old)
				local rec = (typeof(old) == "table") and old or {}
				if lockBlocks(rec.lock, job, os.time()) then
					blocked = true
					return nil   -- abort the update; someone else owns this profile
				end
				stored = rec.profile
				-- `studio` marks a lock no live server will ever wait for
				rec.lock = { jobId = job, at = os.time(), studio = if studio then true else nil }
				rec.profile = rec.profile or defaultProfile()
				return rec
			end)
		end)

		if ok and typeof(result) == "table" then
			self:_ok()
			self.lockAt = self.lockAt or {}
			self.lockAt[userId] = self:_now()
			return sanitise(result.profile), nil, stored
		end

		if ok and blocked then
			if studio then
				-- a LIVE server holds this player: never take it from Studio
				warn(("[Save] profile %d is in use on a live server — Studio reads it READ-ONLY this session"):format(userId))
				local p, why = self:_readOnlyLoad(userId)
				return p, why, nil
			end
			if alive and not alive() then return nil, "left", nil end
			if not toldWaiting then
				toldWaiting = true
				if onWait then pcall(onWait) end
			end
			if self:_now() - started >= LOCK_WAIT_CAP then
				warn(("[Save] profile %d still locked by a LIVE server after %d s (it is still refreshing the lock) — refusing the join")
					:format(userId, LOCK_WAIT_CAP))
				return nil, "locked", nil
			end
			warn(("[Save] profile %d locked by another server; waiting for it to let go or go stale (try %d)"):format(userId, attempt))
		else
			errors += 1
			self:_degrade("load", result)
			if not self.live or errors >= LOAD_RETRIES then return nil, "error", nil end
		end

		if alive and not alive() then return nil, "left", nil end
		self:_wait(math.min(BACKOFF_BASE * attempt, 5))
	end
end

--[[
	LIVE BUG 2026-10-11: read the profile WITHOUT a lock and without
	writing anything (GetAsync). The profile comes back marked __readOnly:
	_write, commit, the boards and the backup all leave it alone. Used by a
	Studio session over the live store, and by an opt-in writing Studio
	session that finds a live server holding the player.
]]
function Save:_readOnlyLoad(userId: number): (Profile?, string?)
	if not self.store then return nil, "error" end
	local key = keyFor(userId)
	for attempt = 1, LOAD_RETRIES do
		self:_awaitBudget(Enum.DataStoreRequestType.GetAsync)
		local ok, rec = pcall(function()
			return self.store:GetAsync(key)
		end)
		if ok then
			self:_ok()
			local raw = if typeof(rec) == "table" then rec.profile else nil
			local p: any = sanitise(raw)
			p.__readOnly = true
			return p, nil
		end
		self:_degrade("read-only load", rec)
		if not self.live then return nil, "error" end
		if attempt < LOAD_RETRIES then self:_wait(math.min(BACKOFF_BASE * attempt, 5)) end
	end
	return nil, "error"
end

-- LIVE BUG 2026-10-11: the BS_SaveState a resident profile stands in
function Save:_stateFor(profile: any): string
	if profile.__readOnly then return "readonly" end
	if profile.__noSave then return "failed" end
	if not self.live or not self.store then return "memory" end
	return "ready"
end

function Save:_load(plr: Player)
	local userId = plr.UserId
	if self.profiles[userId] or self.loading[userId] then return end
	self.loading[userId] = true
	self.nameCache[userId] = plr.Name
	self:_state(plr, "loading") -- LIVE BUG 2026-10-11: the client says "loading your save"

	local profile, why, stored = self:_acquire(userId,
		function() self:_state(plr, "waiting") end,
		function() return plr.Parent ~= nil end)
	-- LIVE BUG 2026-10-11: `positive` = the profile really came from the
	-- store (locked, or read-only). Only such a profile can ever be offered
	-- the first-run tutorial (view.tutorialDue).
	local positive = profile ~= nil
	local acquired = profile ~= nil and not (profile :: any).__readOnly
	if not profile then
		profile = defaultProfile()
		local blank: any = profile
		-- LIVE BUG 2026-10-11: was `if self.live`: a LIVE server whose store
		-- had gone (see isConfigError) ran blank profiles as if they were
		-- real. Only Studio without API access runs in memory on purpose.
		if self.live or not self:_studio() then
			warn(("[Save] could not load %s (%d) — session starts on a blank profile and WILL NOT be saved")
				:format(plr.Name, userId))
			-- Refuse to write over a profile we could not read. Losing cash is
			-- unforgivable; refusing to save a session is merely annoying.
			blank.__noSave = true
			-- S1 (2026-10-05): and SAY so (view.saveNotice; Party shows it)
			self.loadFailed = self.loadFailed or {}
			self.loadFailed[userId] = why or "error"
		end
	end
	if positive then (profile :: any).__loaded = true end

	self.loading[userId] = nil
	if not plr.Parent then
		-- left during the yield. S1 (2026-10-05): if we took their lock, let
		-- go of it, or their next server waits out LOCK_STALE for nothing.
		if acquired and self.store then
			task.spawn(function() self:_releaseLock(userId) end)
		end
		return
	end
	-- S1 (2026-10-05): another server still holds a FRESH lock after
	-- LOCK_WAIT_CAP. Playing on would be a blank, unsaved session; say so.
	-- LIVE BUG 2026-10-11: only reached now when a LIVE server has kept
	-- refreshing the lock for LOCK_WAIT_CAP (it is alive and still has the
	-- player): a dead server's lock went stale and was taken in the wait.
	if why == "locked" and self.live and not self:_studio() then
		self:_state(plr, "failed")
		if self.kickFn then self.kickFn(plr, LOCKED_MESSAGE) else plr:Kick(LOCKED_MESSAGE) end
		return
	end
	self.profiles[userId] = profile
	if acquired and stored ~= nil then
		task.spawn(function() self:_backup(userId, stored) end)
	end
	self:_state(plr, self:_stateFor(profile))

	local owned = 0
	for _ in pairs(profile.cosmetics) do owned += 1 end
	self:sync(plr)
	print(("[Save] loaded %s — cash %s, %d cosmetic(s)%s")
		:format(plr.Name, Format.money(profile.cash), owned,
			if (profile :: any).__readOnly then " [READ-ONLY]" elseif (profile :: any).__noSave then " [BLANK, UNSAVED]" else ""))

	-- LIVE BUG 2026-10-11: a load that FAILED (errors, not a lock) is tried
	-- again behind the scenes, so one bad minute of DataStore does not cost
	-- the whole session.
	if (profile :: any).__noSave and why == "error" then
		task.spawn(function() self:_recover(plr) end)
	end
end

--[[
	LIVE BUG 2026-10-11: after a failed load, re-read up to
	LOAD_RECOVER_TRIES times, LOAD_RECOVER_GAP s apart, while the player is
	still here on the blank profile. On success the real profile replaces
	the blank one (anything done on the blank one was never going to be
	saved; Retention skips __noSave profiles, so its first-load pass runs on
	the real one when it arrives). Gives up quietly if the player leaves,
	is handed off (teleport), or the server is closing -- and lets go of a
	lock it took for nothing.
]]
function Save:_recover(plr: Player)
	local userId = plr.UserId
	for _ = 1, LOAD_RECOVER_TRIES do
		self:_wait(LOAD_RECOVER_GAP)
		local cur: any = self.profiles[userId]
		if not plr.Parent or not cur or not cur.__noSave or cur.__handedOff or self.closing then return end
		if self.loading[userId] then return end
		self.loading[userId] = true
		local profile, _why, stored = self:_acquire(userId, nil, function() return plr.Parent ~= nil end)
		self.loading[userId] = nil
		if profile then
			local p: any = profile
			if not plr.Parent or self.profiles[userId] ~= cur or cur.__handedOff or self.closing then
				if not p.__readOnly then task.spawn(function() self:_releaseLock(userId) end) end
				return
			end
			p.__loaded = true
			self.profiles[userId] = profile
			self.dirty[userId] = nil
			if self.loadFailed then self.loadFailed[userId] = nil end
			if stored ~= nil and not p.__readOnly then
				task.spawn(function() self:_backup(userId, stored) end)
			end
			self:_state(plr, self:_stateFor(p))
			self:sync(plr)
			print(("[Save] recovered %s's save after a failed load — cash %s"):format(plr.Name, Format.money(profile.cash)))
			return
		end
	end
	warn(("[Save] %s's save still could not be read after %d background tries; this session stays unsaved")
		:format(plr.Name, LOAD_RECOVER_TRIES))
end

function Save:_write(userId: number, release: boolean): boolean
	local profile = self.profiles[userId]
	if not profile then return false end
	if (profile :: any).__noSave then return false end
	-- handed to another server (see handoff): that server owns it now
	if (profile :: any).__handedOff then return false end
	-- LIVE BUG 2026-10-11: read, never written (Studio over the live store)
	if (profile :: any).__readOnly or self.readOnly then
		self.dirty[userId] = nil
		return false
	end
	if not self.live or not self.store then
		self.dirty[userId] = nil
		return false
	end

	local key = keyFor(userId)
	local job = self:_job() -- S1
	local studio = self:_studio() -- LIVE BUG 2026-10-11: marks the lock
	local payload = {
		version = profile.version,
		cash = profile.cash,
		cosmetics = profile.cosmetics,
		equipped = profile.equipped,
		-- Without this line every code in the game is redeemable again on the
		-- next join, which is the entire feature failing silently.
		redeemed = profile.redeemed,
		-- Without this line a re-delivered receipt pays out a second time
		-- after the next join. See Purchases.luau.
		receipts = profile.receipts,
		-- L3a: without these two lines the loadouts and the typed nameplate
		-- are gone on the next join
		loadouts = profile.loadouts,
		plate = profile.plate,
		settings = profile.settings,
		stats = profile.stats,
		history = profile.history,
		-- S2 (2026-10-05): without this line the login streak, the daily
		-- challenges (and their paid flags) and the earned badges reset on rejoin
		retention = profile.retention,
		-- V8 PAYDAY (fixed 2026-10-10): without this line a paycheck the
		-- player left before seeing is gone on the next join (Passes' "every
		-- profile field is in the payload" caught it)
		lastPay = profile.lastPay,
	}

	--[[
		TELEPORT SPEED (2026-10-14): a write that does NOT release (an
		autosave, a debounced _saveSoon, a retry after backoff) can be in
		flight when Party's handoff releases the lock. If its UpdateAsync
		landed after the release it stamped OUR lock back on a profile this
		server had already let go of, and never refreshed it again: the GAME
		server then waited until that lock went stale (LOCK_STALE, 90 s)
		before the player's save loaded. The check at the top of this
		function cannot see that; the transform can, so it looks again at
		request time and stands down (nothing is lost: the handoff's own
		release write carries every field, read live, and on a failed
		handoff `dirty` is kept and reclaim writes it).
	]]
	local function handingOff(): boolean
		local pa: any = profile
		return not release and (pa.__handedOff == true or pa.__handingOff == true)
	end

	for attempt = 1, SAVE_RETRIES do
		local lost = false
		local stoodDown = false
		if handingOff() then return false end
		self:_awaitBudget(Enum.DataStoreRequestType.UpdateAsync) -- S1
		if handingOff() then return false end
		local ok, err = pcall(function()
			self.store:UpdateAsync(key, function(old)
				if handingOff() then
					stoodDown = true
					return nil   -- TELEPORT SPEED (2026-10-14): see handingOff above
				end
				local rec = (typeof(old) == "table") and old or {}
				-- LIVE BUG 2026-10-11: the same rule as _acquire (lockBlocks):
				-- a Studio lock never stops a live server's write
				if lockBlocks(rec.lock, job, os.time()) then
					lost = true
					return nil   -- another server owns this player now; do not clobber it
				end
				-- S1 (2026-10-05): re-read every field from the LIVE profile at
				-- request time, so a retry that lands after a newer write can
				-- never put older values back; then the fields this build does
				-- not know (sanitise's __extra), untouched.
				for k in pairs(payload) do payload[k] = (profile :: any)[k] end
				local extra = (profile :: any).__extra
				if typeof(extra) == "table" then
					for k, v in pairs(extra) do
						if payload[k] == nil then payload[k] = v end
					end
				end
				rec.profile = payload
				--[[
					NOT `release and nil or {...}`: `true and nil` is nil, and
					`nil or {...}` is the table, so that line wrote a fresh lock
					on EVERY release. Every server left its lock behind and the
					next one always waited out three retries (~5 s) and then
					force-stole it — the "locked by another server; retry 1..3"
					on every single join. Found 2026-09-29 while testing the
					teleport handoff, which cannot work without a real release.
				]]
				if release then
					rec.lock = nil
				else
					rec.lock = { jobId = job, at = os.time(), studio = if studio then true else nil }
				end
				return rec
			end)
		end)

		if ok and stoodDown then
			return false -- `dirty` stays; the handoff (or reclaim) writes it
		end
		if ok and not lost then
			self:_ok()
			self.dirty[userId] = nil
			-- LIVE BUG 2026-10-11: when this server last stamped the lock
			self.lockAt = self.lockAt or {}
			self.lockAt[userId] = if release then nil else self:_now()
			return true
		end
		if lost then
			warn(("[Save] refused to write %d — session moved to another server"):format(userId))
			self.dirty[userId] = nil
			return false
		end
		self:_degrade("save", err)
		if not self.live then return false end
		if attempt < SAVE_RETRIES then self:_wait(BACKOFF_BASE * attempt) end
	end
	return false
end

--[[
	THE TELEPORT HANDOFF. Two places means a player's profile moves between
	servers on every START and every return. The session lock is designed for
	that, but only if the old server lets go FIRST: otherwise the new server
	finds a fresh lock, backs off 0.8 + 1.6 + 2.4 s and then steals it, and
	whatever the old server writes on PlayerRemoving is refused ("session
	moved to another server") — which is how a cosmetic bought in the last
	autosave window quietly disappears on the way to the floor.

	So Party calls this BEFORE TeleportAsync: one synchronous write that saves
	everything and releases the lock, after which this server never writes
	that profile again. The in-memory copy stays so the menu keeps drawing
	while the teleport is in flight. `reclaim` undoes it if the teleport fails
	and the player is still here.
]]
-- S1 (2026-10-05): the answer is now "is it SAFE to teleport this player",
-- and Party only teleports on true. Nothing to hand off (no profile and not
-- loading, a profile we never locked (__noSave), no store) is safe; a
-- profile already handed off is safe; otherwise the release write decides.
function Save:handoff(plr: Player): boolean
	local userId = plr.UserId
	local profile: any = self.profiles[userId]
	if not profile then return not self.loading[userId] end
	if profile.__handedOff then return true end
	-- LIVE BUG 2026-10-11: a read-only profile holds no lock: nothing to release
	if profile.__noSave or profile.__readOnly or self.readOnly or not self.live or not self.store then
		profile.__handedOff = true
		return true
	end
	-- TELEPORT SPEED (2026-10-14): from here on, writes that would re-stamp
	-- the lock stand down (see handingOff in _write)
	profile.__handingOff = true
	local ok = self:_write(userId, true)
	profile.__handingOff = nil
	if ok then
		profile.__handedOff = true
	end
	return ok
end

function Save:reclaim(plr: Player): boolean
	local userId = plr.UserId
	local profile: any = self.profiles[userId]
	if not profile or not profile.__handedOff then return false end
	profile.__handedOff = nil
	-- re-take the lock; refused (correctly) if the other server got there
	return self:_write(userId, false)
end

function Save:_release(plr: Player)
	local userId = plr.UserId
	if not self.profiles[userId] then return end
	self:_write(userId, true)
	self:_pushLeaderboard(userId)
	self.profiles[userId] = nil
	self.dirty[userId] = nil
end

function Save:flushAll()
	local ids = {}
	for userId in pairs(self.profiles) do table.insert(ids, userId) end
	if #ids == 0 then return end

	-- BindToClose gives roughly 30 seconds. Fire them all in parallel and wait
	-- on a counter rather than saving four profiles one after another.
	local remaining = #ids
	for _, userId in ipairs(ids) do
		task.spawn(function()
			self:_write(userId, true)
			self:_pushLeaderboard(userId)
			remaining -= 1
		end)
	end
	local deadline = os.clock() + 25
	while remaining > 0 and os.clock() < deadline do
		task.wait(0.1)
	end
	print(("[Save] flushed %d profile(s) on close"):format(#ids))
end

function Save:_dirty(userId: number)
	self.dirty[userId] = true
end

-- ─────────────────────────────────────────────────────────────────────
-- public reads
-- ─────────────────────────────────────────────────────────────────────
function Save:get(plr: Player): Profile?
	return self.profiles[plr.UserId]
end

function Save:getByUserId(userId: number): Profile?
	return self.profiles[userId]
end

-- The exact shape the client sees. Kept separate from the stored shape so an
-- internal field (like __noSave) can never leak to a client.
function Save:view(plr: Player): any
	local p = self.profiles[plr.UserId]
	if not p then
		-- LIVE BUG 2026-10-11: + where the load stands (BS_SaveState's value)
		return { loaded = false, persistent = self.live, saveState = self:stateOf(plr.UserId) }
	end
	local owned = {}
	-- S1 (2026-10-05): only ids Config still sells (unknown ones stay stored)
	for id in pairs(p.cosmetics) do
		if cosmeticById(id) then table.insert(owned, id) end
	end
	local pa: any = p
	return {
		loaded = true,
		persistent = self.live and not pa.__noSave and not pa.__readOnly,
		-- S1 (2026-10-05): a failed load is said out loud, not just greyed
		-- LIVE BUG 2026-10-11: whenever it is blank (a live server that lost
		-- its store too), and a Studio read-only session says so as well
		saveNotice = if pa.__noSave then LOAD_FAILED_NOTICE
			elseif pa.__readOnly then STUDIO_READONLY_NOTICE else nil,
		saveState = self:_stateFor(pa), -- LIVE BUG 2026-10-11: BS_SaveState's value
		--[[
			LIVE BUG 2026-10-11: THE ONLY THING THAT MAY START THE FIRST-RUN
			TUTORIAL (MenuController.maybeTutorial). It used to start on any
			view with loaded = true and settings.tutorial ~= 1 -- and a FAILED
			load is a blank default profile with loaded = true and tutorial 0,
			so a veteran whose load failed was dropped into "your first day
			at the firm". Now: the profile positively came from the store
			(__loaded, never a blank), has not seen it, and is genuinely new
			(no runs) -- or a dev asked for a replay (settings.tutorialAgain).
		]]
		tutorialDue = self:tutorialDue(plr),
		cash = p.cash,
		cosmetics = owned,
		equipped = p.equipped,
		-- L3a: the player's own loadouts and their own typed nameplate (raw
		-- is fine here: this view only ever goes to the player who typed it)
		loadouts = p.loadouts,
		plate = p.plate,
		settings = p.settings,
		stats = p.stats,
		history = p.history,
		retention = p.retention,  -- S2 (2026-10-05): the menu's TODAY card
		lastPay = p.lastPay,      -- V8 PAYDAY: the menu shows it once
	}
end

-- LIVE BUG 2026-10-11: see view.tutorialDue. False for anything that is not
-- a profile positively read from the store (a failed load's blank, an
-- in-memory Studio profile, nothing loaded yet).
function Save:tutorialDue(plr: Player): boolean
	local p: any = self.profiles[plr.UserId]
	if not p or p.__loaded ~= true or p.__noSave then return false end
	local s = if typeof(p.settings) == "table" then p.settings else {}
	if tonumber(s.tutorial) == 1 then return false end
	if tonumber(s.tutorialAgain) == 1 then return true end
	local runs = if typeof(p.stats) == "table" then tonumber(p.stats.runs) or 0 else 0
	local history = if typeof(p.history) == "table" then #p.history else 0
	return runs == 0 and history == 0
end

--[[
	Anything server-side that has to react when a profile changes.

	Registered rather than required, like every other cross-service join in
	this build: Save must not know what a Wardrobe is. Called from `sync`,
	which is already the one place every profile change funnels through on
	its way to the client, so a listener cannot miss an edit that the client
	was told about.

	Errors are swallowed per-listener. A cosmetic failing to go on must never
	stop the profile reaching the client — that would turn a wardrobe bug
	into "my cash is wrong".
]]
function Save:onChanged(fn: (Player) -> ())
	table.insert(self.changeListeners, fn)
end

function Save:sync(plr: Player)
	if not plr.Parent then return end
	self.profileSync:FireClient(plr, self:view(plr))
	for _, fn in ipairs(self.changeListeners) do
		local ok, err = pcall(fn, plr)
		if not ok then
			warn(("[Save] change listener errored: %s"):format(tostring(err)))
		end
	end
end

--[[
	Does this player own this cosmetic?

	The method `Interactables.luau:82` has been calling in a comment since the
	toys were built, and which did not exist — so the ownership hook could
	never be wired and everybody owned everything by default.

	Answers FALSE for an unloaded profile rather than true. A player whose
	profile has not arrived yet owns nothing we can prove, and handing out
	items on the optimistic read is how a datastore hiccup turns into free
	cosmetics.
]]
function Save:ownsCosmetic(plr: Player, id: any): boolean
	if typeof(id) ~= "string" then return false end
	local p = self.profiles[plr.UserId]
	if not p then return false end
	return p.cosmetics[id] == true
end

-- What the player is wearing, by slot. A COPY: the caller must not be able to
-- edit the live profile by holding the table it was handed.
function Save:equippedOf(plr: Player): { [string]: string }
	local out = {}
	local p = self.profiles[plr.UserId]
	if p then
		for kind, id in pairs(p.equipped) do
			if self:_wears(plr, p, id) then out[kind] = id end
		end
	end
	return out
end

-- ─────────────────────────────────────────────────────────────────────
-- L3a (2026-10-04): the Robux-tier hooks. Registered by Main, like every
-- other join: Save still does not know what Purchases is.
--   passOwnership(plr, id)  does a pass this player owns cover item `id`
--                           (THE WARDROBE's suits)
--   loadoutGate(plr)        does this player own PASS_LOADOUT
-- Unset, both answer no: nothing Robux-only is worn or saved by default.
-- ─────────────────────────────────────────────────────────────────────
function Save:setPassOwnership(fn: (Player, string) -> boolean)
	self.passOwnership = fn
end

function Save:setLoadoutGate(fn: (Player) -> boolean)
	self.loadoutGate = fn
end

function Save:_passOwns(plr: Player, id: string): boolean
	local fn = self.passOwnership
	if not fn then return false end
	local ok, res = pcall(fn, plr, id)
	return ok and res == true
end

-- May this player wear item `id` right now? Cash tier: it is in the
-- profile. Robux tier: its pass is owned (asked every time, never stored).
function Save:_wears(plr: Player, p: Profile, id: any): boolean
	if typeof(id) ~= "string" then return false end
	if p.cosmetics[id] then return true end
	return passItemById(id) ~= nil and self:_passOwns(plr, id)
end

function Save:_loadoutsAllowed(plr: Player): boolean
	local fn = self.loadoutGate
	if not fn then return false end
	local ok, res = pcall(fn, plr)
	return ok and res == true
end

-- ─────────────────────────────────────────────────────────────────────
-- receipts and Robux grants (2026-10-02) — called by Main's joins to
-- Purchases.luau; Save still does not know what a Purchases service is.
-- ─────────────────────────────────────────────────────────────────────
function Save:hasReceipt(plr: Player, purchaseId: any): boolean
	local p = self.profiles[plr.UserId]
	if not p or typeof(purchaseId) ~= "string" then return false end
	return p.receipts[purchaseId] ~= nil
end

-- In memory only. `commit` is what makes it durable.
function Save:recordReceipt(plr: Player, purchaseId: any): boolean
	if self:inTransit(plr) then return false end -- PRELIVE (2026-10-22): the teleport window, see inTransit
	local p = self.profiles[plr.UserId]
	if not p or typeof(purchaseId) ~= "string" or #purchaseId > 64 then return false end
	p.receipts[purchaseId] = os.time()
	-- trim the oldest past the cap
	local cap = tonumber(Config.PURCHASES and Config.PURCHASES.RECEIPT_CAP) or 100
	local n = 0
	for _ in pairs(p.receipts) do n += 1 end
	while n > cap do
		local oldest, at = nil, math.huge
		for pid, t in pairs(p.receipts) do
			if t < at and pid ~= purchaseId then oldest, at = pid, t end
		end
		if not oldest then break end
		p.receipts[oldest] = nil
		n -= 1
	end
	self:_dirty(plr.UserId)
	return true
end

--[[
	Write this profile NOW and say whether it is durable. ProcessReceipt only
	answers PurchaseGranted on a true from here.

	False when the store refused, the profile could not be read at join
	(__noSave), or it has been handed to another server. In-memory mode is
	false too in a live server — a receipt granted into memory that is
	never saved would be re-delivered and paid twice on the next join — but
	TRUE in Studio, where nothing is ever really charged and API access is
	often off.
]]
function Save:commit(plr: Player): boolean
	local userId = plr.UserId
	local p: any = self.profiles[userId]
	if not p or p.__noSave or p.__handedOff then return false end
	-- LIVE BUG 2026-10-11: read-only = Studio, where nothing is really charged
	if p.__readOnly then return true end
	if not self.live or not self.store then
		return RunService:IsStudio()
	end
	return self:_write(userId, false)
end

--[[
	Unlock Cash-tier cosmetics outright (the Robux bundle). Idempotent: an id
	already owned is skipped and nothing is written when nothing changed,
	because pass ownership is re-checked on every join and this runs each
	time. Never equips anything — what you wear stays your decision.
]]
function Save:grantCosmetics(plr: Player, ids: any, reason: string?): number
	if self:inTransit(plr) then return 0 end -- PRELIVE (2026-10-22): the teleport window, see inTransit
	local p = self.profiles[plr.UserId]
	if not p or typeof(ids) ~= "table" then return 0 end
	local added = 0
	for _, id in ipairs(ids) do
		if typeof(id) == "string" and cosmeticById(id) and not p.cosmetics[id] then
			p.cosmetics[id] = true
			added += 1
		end
	end
	if added > 0 then
		self:_dirty(plr.UserId)
		self:sync(plr)
		self:_saveSoon(plr.UserId) -- S1 (2026-10-05): coalesced, was an immediate write
		print(("[Save] %s granted %d cosmetic(s) (%s)"):format(plr.Name, added, tostring(reason or "grant")))
	end
	return added
end

-- ─────────────────────────────────────────────────────────────────────
-- public writes — Cash, cosmetics, settings, run history
-- Every one of these is the ONLY way its field changes, and none of them can
-- reach Bank. See the header.
-- ─────────────────────────────────────────────────────────────────────
function Save:addCash(plr: Player, amount: number, reason: string?): number
	local p = self.profiles[plr.UserId]
	if not p then return 0 end
	-- PRELIVE (2026-10-22): the teleport window (see inTransit): nothing paid,
	-- the balance is answered unchanged. Retention checks inTransit first, so
	-- no claim flag is ever set without its Cash.
	if self:inTransit(plr) then
		warn(("[Save] %s +%s cash (%s) refused: handed off"):format(plr.Name, tostring(amount), tostring(reason or "unspecified")))
		return p.cash
	end
	local n = math.floor(tonumber(amount) or 0)
	if n <= 0 then return p.cash end
	p.cash += n
	p.stats.lifetimeCash += n
	pcall(function() require(script.Parent.Analytics).cashSource(plr, n, p.cash, "Gameplay", reason or "Unspecified") end) -- S3
	self:_dirty(plr.UserId)
	self:sync(plr)
	print(("[Save] %s +%s cash (%s) → %s")
		:format(plr.Name, Format.money(n), reason or "unspecified", Format.money(p.cash)))
	return p.cash
end

--[[
	Cash out of a completed run.

	  cash = (CASH_PER_DAY * daysSurvived + overflow * CASH_OVERFLOW_RATE)
	         * payoutMult * (survived and Config.RUN.SURVIVED_MULT or 1)

	`overflow` is quota overflow on completed days — money the party made ABOVE
	what the quota demanded. It is read from the run summary; it is never read
	from the Bank object, and nothing here writes back to it.
]]
function Save:awardRun(plr: Player, summary: any): number
	local p = self.profiles[plr.UserId]
	if not p then return 0 end
	if typeof(summary) ~= "table" then return 0 end
	-- OCT6 RUNS WON: a dev-tainted run counts for nothing (Main already
	-- skips the payout for one; a summary that says so is refused here too)
	if summary.devTainted == true then return 0 end

	-- S1 (2026-10-05): finite only — a NaN Bank once reached history and boards
	local days = math.max(math.floor(finiteOr(tonumber(summary.daysSurvived), 0)), 0)
	local overflow = math.max(math.floor(finiteOr(tonumber(summary.overflow), 0)), 0)

	local mult = 1.0
	local diffId = tostring(summary.difficultyId or "")
	for _, d in ipairs(Config.DIFFICULTIES) do
		if d.id == diffId then mult = d.payoutMult break end
	end

	--[[
		Surviving to the last bell pays better than being carried out on the
		same day count. Without this, once the next quota is clearly out of
		reach the optimal play is to stop trying, because a collapse on day 6
		of 7 pays exactly what cashing out on day 7 would. That is the wrong
		incentive to hand a co-op game whose whole ending is "we got out".
	]]
	local survivedMult = 1.0
	if summary.survived == true then
		survivedMult = tonumber(((Config :: any).RUN or {}).SURVIVED_MULT) or 1.0
	end
	local earned = math.floor((days * CASH_PER_DAY + overflow * CASH_OVERFLOW_RATE) * mult * survivedMult)
	--[[
		V8 PAYDAY (2026-10-09): when Services/Payday priced this run for
		this player (summary.paydays[name]), its sheet IS the payout: the
		same days and over-quota lines as above plus the run's bonus lines
		and multipliers. The sheet is stored for the menu to show once.
	]]
	local sheet = typeof(summary.paydays) == "table" and summary.paydays[plr.Name] or nil
	if typeof(sheet) == "table" and typeof(sheet.total) == "number" and sheet.total == sheet.total then
		earned = math.max(math.floor(sheet.total), 0)
		sheet.cashBefore = p.cash
		sheet.cashAfter = p.cash + earned
		sheet.seen = false
		p.lastPay = sheet
	end

	p.stats.runs += 1
	p.stats.daysSurvived += days
	if days > p.stats.bestDay then p.stats.bestDay = days end
	local finalBank = math.max(math.floor(finiteOr(tonumber(summary.finalBank), 0)), 0) -- S1
	if finalBank > p.stats.bestBank then p.stats.bestBank = finalBank end
	if summary.arrested then p.stats.arrests += 1 end

	-- best run for this mode. A run is better with more days, or the same days
	-- and a bigger bank.
	local party = math.max(math.floor(finiteOr(tonumber(summary.partySize), 1)), 1) -- S1
	local mode = (party <= 1) and "solo" or "group"
	local dKey = (mode == "solo") and "bestSoloDays" or "bestGroupDays"
	local bKey = (mode == "solo") and "bestSoloBank" or "bestGroupBank"
	local improvedMode = false
	if days > p.stats[dKey] or (days == p.stats[dKey] and finalBank > p.stats[bKey]) then
		p.stats[dKey] = days
		p.stats[bKey] = finalBank
		improvedMode = days > 0
	end
	p.stats.liquidations += math.max(math.floor(finiteOr(tonumber(summary.liquidations), 0)), 0) -- S1

	-- OCT6 RUNS WON: a cashed-out run (survived to CASHOUT) is a win, counted
	-- once, here (dev-tainted runs never reach this line: see above / Main)
	local won = summary.survived == true
	if won then p.stats.runsWon = (tonumber(p.stats.runsWon) or 0) + 1 end

	table.insert(p.history, 1, {
		at = os.time(),
		days = days,
		bank = finalBank,
		difficulty = diffId,
		cash = earned,
		won = won, -- OCT6 RUNS WON
	})
	while #p.history > HISTORY_CAP do table.remove(p.history) end

	if earned > 0 then
		p.cash += earned
		p.stats.lifetimeCash += earned
	end
	pcall(function() require(script.Parent.Analytics).cashSource(plr, earned, p.cash, "Gameplay", "RunPayout", diffId) end) -- S3

	self:_dirty(plr.UserId)
	self:sync(plr)

	-- Persist immediately. This is the single number a player will notice is
	-- missing, so it does not wait for the autosave window.
	task.spawn(function()
		self:_write(plr.UserId, false)
		self:_pushLeaderboard(plr.UserId)
		if improvedMode then
			self:_pushModeBoard(plr.UserId, mode)
		end
	end)

	print(("[Save] %s finished a run: %d day(s) on %s → %s")
		:format(plr.Name, days, diffId, Format.money(earned)))
	return earned
end

--[[
	S1 (2026-10-05): pay THE RUN'S ROSTER, not the server. A fallback run in
	the MENU server used to pay every menu player who was not in it, and
	set partySize = everyone in the server (wrong board). `summary.roster`
	(Round.roster: Player.Name list) decides who is paid and the party size;
	with no roster (a Studio auto-start) it is everyone here, as before.
]]
function Save:awardRunToAll(summary: any)
	if typeof(summary) ~= "table" then return end
	local roster = if typeof(summary.roster) == "table" and #summary.roster > 0 then summary.roster else nil
	local paid: { Player } = {}
	if roster then
		for _, name in ipairs(roster) do
			local plr = if typeof(name) == "string" then Players:FindFirstChild(name) else nil
			if plr and plr:IsA("Player") then table.insert(paid, plr) end
		end
	else
		paid = Players:GetPlayers()
	end
	-- Party size decides which best-run board the run counts for.
	if summary.partySize == nil then
		summary.partySize = if roster then #roster else #Players:GetPlayers()
	end
	for _, plr in ipairs(paid) do
		self:awardRun(plr, summary)
	end
end

--[[
	Build the summary from Round's own history array, so the integrator's
	COLLAPSE hook is one line instead of a loop it has to get right.

	`history` is Round.history: { { day, bank, quota, passed, profit }, ... }.
	Overflow is taken from the LAST PASSED day only. Bank persists across days
	within a run, so summing overflow over every day would pay the same money
	out four times — that is exactly the sort of accounting mistake that turns
	a cosmetic economy into a broken one.
]]
function Save:summarise(history: any, difficultyId: string?, finalBank: number?): any
	local days = 0
	local overflow = 0
	if typeof(history) == "table" then
		for _, h in ipairs(history) do
			if typeof(h) == "table" and h.passed then
				days += 1
				overflow = math.max((tonumber(h.bank) or 0) - (tonumber(h.quota) or 0), 0)
			end
		end
	end
	return {
		daysSurvived = days,
		overflow = overflow,
		difficultyId = difficultyId,
		finalBank = finalBank,
	}
end

--[[
	Translate Round:runSummary() straight into a Cash award.

	Round owns the run and already counts days survived, liquidations and the
	day history; re-deriving any of that here would be a second opinion about
	facts Round is the authority on (C4). The only thing this adds is quota
	overflow, which the summary does not carry as its own field.

		save:awardRunToAll(save:fromRunSummary(round:runSummary()))
]]
function Save:fromRunSummary(summary: any): any
	if typeof(summary) ~= "table" then
		return { daysSurvived = 0, overflow = 0 }
	end
	local out = self:summarise(summary.history, summary.difficulty, summary.bank)
	-- Round's own count wins; summarise's is only the fallback for a caller
	-- that has a history array and nothing else.
	if tonumber(summary.daysSurvived) then
		out.daysSurvived = math.max(math.floor(tonumber(summary.daysSurvived) :: number), 0)
	end
	out.liquidations = tonumber(summary.liquidations) or 0
	out.arrested = summary.arrested
	return out
end

--[[
	Buy a cosmetic with persistent Cash.

	POLICY (DESIGN.md §10a rule 3): this is the only spend path in the module
	and its catalogue is Config.COSMETICS, which contains nothing that touches
	the market. Items are bought BY NAME — there is no random roll here and
	there must never be one (rule 4). Errors are deadpan (DESIGN_SYSTEM §8).
]]
function Save:buyCosmetic(plr: Player, id: any): (boolean, string)
	if self:inTransit(plr) then return false, Save.IN_TRANSIT_MESSAGE end -- PRELIVE (2026-10-22): the teleport window, see inTransit
	if typeof(id) ~= "string" then return false, "Invalid item" end
	local p = self.profiles[plr.UserId]
	if not p then return false, "Profile not loaded yet" end

	local item = cosmeticById(id)
	if not item then return false, "No such item" end
	if p.cosmetics[id] then return false, "Already owned" end
	if p.cash < item.cost then
		return false, ("Insufficient funds: need %s, have %s")
			:format(Format.money(item.cost), Format.money(p.cash))
	end

	p.cash -= item.cost
	p.cosmetics[id] = true
	pcall(function() require(script.Parent.Analytics).cashSink(plr, item.cost, p.cash, "Shop", id, item.kind) end) -- S3
	if item.kind then p.equipped[item.kind] = id end
	self:_dirty(plr.UserId)
	self:sync(plr)
	self:_saveSoon(plr.UserId) -- S1 (2026-10-05): coalesced, was an immediate write

	return true, ("Purchased %s for %s"):format(item.name, Format.money(item.cost))
end

function Save:equip(plr: Player, id: any): (boolean, string)
	if self:inTransit(plr) then return false, Save.IN_TRANSIT_MESSAGE end -- PRELIVE (2026-10-22): the teleport window, see inTransit
	if typeof(id) ~= "string" then return false, "Invalid item" end
	local p = self.profiles[plr.UserId]
	if not p then return false, "Profile not loaded yet" end
	local item = wearableById(id)
	if not item then return false, "No such item" end
	if not self:_wears(plr, p, id) then
		return false, if passItemById(id) then "That suit comes with The Wardrobe pass" else "Not owned"
	end
	local kind = tostring(item.kind or "flair")
	if p.equipped[kind] == id then
		p.equipped[kind] = nil
	else
		p.equipped[kind] = id
	end
	self:_dirty(plr.UserId)
	self:sync(plr)
	return true, "OK"
end

--[[
	Redeem a code for persistent Cash.

	POLICY, same as buyCosmetic: Cash only. A code can never touch the Bank,
	the quota, Heat or the market, and it never rolls for its reward — the
	amount is written next to the code in Config.CODES and is the same for
	everybody (DESIGN.md §10a rules 3 and 4).

	The reply deliberately distinguishes "no such code" from "already
	redeemed". A single "that did not work" is the most annoying possible
	answer here, because the player cannot tell whether to keep trying.
]]
function Save:redeemCode(plr: Player, raw: any): (boolean, string)
	if self:inTransit(plr) then return false, Save.IN_TRANSIT_MESSAGE end -- PRELIVE (2026-10-22): the teleport window, see inTransit
	local p = self.profiles[plr.UserId]
	if not p then return false, "Profile not loaded yet" end

	local code = Config.normaliseCode(raw)
	if #code == 0 then return false, "Enter a code" end
	if #code > 40 then return false, "That is not a code" end

	local reward = Config.CODES[code]
	if not reward then return false, "No such code" end
	if p.redeemed[code] then return false, "You have already used that one" end

	local amount = math.max(math.floor(tonumber(reward.cash) or 0), 0)
	p.redeemed[code] = true
	p.cash += amount
	p.stats.lifetimeCash = (p.stats.lifetimeCash or 0) + amount
	pcall(function() require(script.Parent.Analytics).cashSource(plr, amount, p.cash, "Gameplay", "RedeemCode", code) end) -- S3
	self:_dirty(plr.UserId)
	self:sync(plr)
	self:_saveSoon(plr.UserId) -- S1 (2026-10-05): coalesced, was an immediate write

	local note = typeof(reward.note) == "string" and reward.note or ""
	return true, ("%s. %s"):format(Format.money(amount), note)
end

--[[
	── L3a: PASS_LOADOUT ──────────────────────────────────────────────
	"Save three full loadouts and switch between them." A loadout is the
	whole `equipped` map (every slot, worn and desk and held) as it is worn
	right now. Wearing one REPLACES what you have on, slot for slot; an item
	you no longer own (a suit whose pass was refunded, a reset profile) is
	skipped and said so, never granted. Both refuse without the pass.
]]
local function slotKey(slot: any): string?
	local n = tonumber(slot)
	if not n or n ~= math.floor(n) or n < 1 or n > LOADOUT_SLOTS then return nil end
	return tostring(n)
end

function Save:saveLoadout(plr: Player, slot: any): (boolean, string)
	if self:inTransit(plr) then return false, Save.IN_TRANSIT_MESSAGE end -- PRELIVE (2026-10-22): the teleport window, see inTransit
	local p = self.profiles[plr.UserId]
	if not p then return false, "Profile not loaded yet" end
	local key = slotKey(slot)
	if not key then return false, "No such loadout" end
	if not self:_loadoutsAllowed(plr) then return false, "Loadouts come with the Three Loadout Slots pass" --[[ OCT6 F5 ]] end
	local snap = self:equippedOf(plr)
	local n = 0
	for _ in pairs(snap) do n += 1 end
	if n == 0 then return false, "You are not wearing anything to save" end
	p.loadouts[key] = snap
	self:_dirty(plr.UserId)
	self:sync(plr)
	self:_saveSoon(plr.UserId) -- S1 (2026-10-05): coalesced, was an immediate write
	return true, ("Loadout %s saved: %d item%s"):format(key, n, if n == 1 then "" else "s")
end

function Save:wearLoadout(plr: Player, slot: any): (boolean, string)
	if self:inTransit(plr) then return false, Save.IN_TRANSIT_MESSAGE end -- PRELIVE (2026-10-22): the teleport window, see inTransit
	local p = self.profiles[plr.UserId]
	if not p then return false, "Profile not loaded yet" end
	local key = slotKey(slot)
	if not key then return false, "No such loadout" end
	if not self:_loadoutsAllowed(plr) then return false, "Loadouts come with the Three Loadout Slots pass" --[[ OCT6 F5 ]] end
	local lo = p.loadouts[key]
	if typeof(lo) ~= "table" or next(lo) == nil then return false, ("Loadout %s is empty"):format(key) end
	local new, skipped = {}, 0
	for kind, id in pairs(lo) do
		if self:_wears(plr, p, id) then new[kind] = id else skipped += 1 end
	end
	p.equipped = new
	self:_dirty(plr.UserId)
	self:sync(plr)
	if skipped > 0 then
		return true, ("Loadout %s on. %d item%s no longer yours, left off"):format(key, skipped, if skipped == 1 then " is" else "s are")
	end
	return true, ("Loadout %s on"):format(key)
end

--[[
	── L3a: PASS_FLOOR_BOSS's typed nameplate ─────────────────────────
	Stores the RAW text (cleaned of control characters, capped). Moderation
	happens where it is SHOWN: Services/Passes filters it through
	TextService:FilterStringAsync + GetNonChatStringForBroadcastAsync every
	time it goes on the desk, and refuses to store text the filter will not
	pass at all. Passes owns the pass check; this is just the field.
]]
function Save:setPlate(plr: Player, text: any): (boolean, string)
	if self:inTransit(plr) then return false, Save.IN_TRANSIT_MESSAGE end -- PRELIVE (2026-10-22): the teleport window, see inTransit
	local p = self.profiles[plr.UserId]
	if not p then return false, "Profile not loaded yet" end
	p.plate = cleanPlate(text)
	self:_dirty(plr.UserId)
	self:sync(plr)
	self:_saveSoon(plr.UserId) -- S1 (2026-10-05): coalesced, was an immediate write
	return true, "OK"
end

function Save:plateOf(plr: Player): string
	local p = self.profiles[plr.UserId]
	return if p then p.plate else ""
end

--[[
	Put a profile back the way it was. STUDIO ONLY.

	This project had no way to reset a profile, which means every verification
	pass that buys something leaves permanent litter in a real account —
	cosmetics the owner did not choose, codes she can no longer redeem, and
	test cash that flattens the economy she is trying to judge. Writing this
	was the cost of cleaning up after one afternoon of probes.

	Guarded on RunService:IsStudio() and not on a flag, because a flag can be
	shipped true by accident and this wipes purchases. There is deliberately
	no remote and no client path: it is callable from the command bar and
	from ServerStorage.BS_Debug, and from nowhere else.
]]
function Save:devReset(plr: Player, cash: any): (boolean, string)
	if not game:GetService("RunService"):IsStudio() then
		return false, "devReset is Studio-only"
	end
	local p = self.profiles[plr.UserId]
	if not p then return false, "Profile not loaded" end

	local before = p.cash
	local n = 0
	for _ in pairs(p.cosmetics) do n += 1 end

	table.clear(p.cosmetics)
	table.clear(p.equipped)
	table.clear(p.redeemed)
	table.clear(p.loadouts)
	p.plate = ""
	p.cash = math.max(math.floor(tonumber(cash) or 0), 0)

	self:_dirty(plr.UserId)
	self:sync(plr)
	self:_saveSoon(plr.UserId) -- S1 (2026-10-05): coalesced, was an immediate write

	local msg = ("[Save] devReset %s — cash %s -> %s, %d cosmetic(s) and all redeemed codes cleared")
		:format(plr.Name, Format.money(before), Format.money(p.cash), n)
	print(msg)
	return true, msg
end

--[[
	Drop the N most recent runs and rebuild the stats from what is left.
	STUDIO ONLY.

	`devReset` clears cosmetics, cash and codes, which is the right scope for
	a shop test — but a verification pass that calls `awardRun` writes a fake
	run into the owner's real history, inflates her bests, and pushes both
	leaderboards. Hand-patching the numbers back is how you get a profile
	that disagrees with itself, so this RECOMPUTES from the surviving history
	instead of subtracting.

	`bestSolo*` / `bestGroup*` cannot be recomputed — history does not record
	which mode a run was — so they are only ever CLAMPED DOWN to the
	recomputed bests. A fake run can therefore never leave a high-water mark
	behind, and a real one is never lowered.

	Both boards are re-pushed because `_pushLeaderboard` and `_pushModeBoard`
	use plain SetAsync, so a corrected value overwrites the inflated one.
]]
function Save:devDropRuns(plr: Player, n: any): (boolean, string)
	if not game:GetService("RunService"):IsStudio() then
		return false, "devDropRuns is Studio-only"
	end
	local p = self.profiles[plr.UserId]
	if not p then return false, "Profile not loaded" end

	local drop = math.clamp(math.floor(tonumber(n) or 0), 0, #p.history)
	if drop == 0 then return false, "Nothing to drop" end

	-- history is newest-first, so the most recent runs are at the front
	local droppedCash = 0
	local droppedWins = 0 -- OCT6 RUNS WON
	for _ = 1, drop do
		local h = table.remove(p.history, 1)
		droppedCash += math.floor(tonumber(h and h.cash) or 0)
		if h and RetentionRules.runsWonFromHistory({ h }, runDaysFor) > 0 then droppedWins += 1 end
	end

	local runs, days, bestDay, bestBank, lifetime = 0, 0, 0, 0, 0
	for _, h in ipairs(p.history) do
		runs += 1
		local d = math.floor(tonumber(h.days) or 0)
		local b = math.floor(tonumber(h.bank) or 0)
		local c = math.floor(tonumber(h.cash) or 0)
		days += d
		lifetime += c
		if d > bestDay then bestDay = d end
		if b > bestBank then bestBank = b end
	end

	p.stats.runs = runs
	p.stats.daysSurvived = days
	p.stats.bestDay = bestDay
	p.stats.bestBank = bestBank
	p.stats.lifetimeCash = lifetime
	p.stats.runsWon = math.clamp((tonumber(p.stats.runsWon) or 0) - droppedWins, 0, runs) -- OCT6 RUNS WON
	p.stats.bestSoloDays = math.min(p.stats.bestSoloDays or 0, bestDay)
	p.stats.bestGroupDays = math.min(p.stats.bestGroupDays or 0, bestDay)
	p.stats.bestSoloBank = math.min(p.stats.bestSoloBank or 0, bestBank)
	p.stats.bestGroupBank = math.min(p.stats.bestGroupBank or 0, bestBank)
	p.cash = math.max(p.cash - droppedCash, 0)

	self:_dirty(plr.UserId)
	self:sync(plr)
	self:_pushLeaderboard(plr.UserId)
	self:_pushModeBoard(plr.UserId, "solo")
	self:_pushModeBoard(plr.UserId, "group")
	self:_saveSoon(plr.UserId) -- S1 (2026-10-05): coalesced, was an immediate write

	local msg = ("[Save] devDropRuns %s — dropped %d run(s), -%s cash; now %d run(s), bestBank %s, lifetime %s")
		:format(plr.Name, drop, Format.money(droppedCash), runs,
			Format.money(bestBank), Format.money(lifetime))
	print(msg)
	return true, msg
end

function Save:setSetting(plr: Player, key: any, value: any): (boolean, string)
	if typeof(key) ~= "string" or DEFAULT_SETTINGS[key] == nil then
		return false, "Unknown setting"
	end
	local n = tonumber(value)
	if not n or n ~= n or n == math.huge or n == -math.huge then return false, "Invalid value" end -- S1: finite only
	local p = self.profiles[plr.UserId]
	if not p then return false, "Profile not loaded yet" end
	if self:inTransit(plr) then return false, Save.IN_TRANSIT_MESSAGE end -- PRELIVE (2026-10-22): the teleport window

	if key == "uiScale" then
		n = math.clamp(n, UI_SCALE_MIN, UI_SCALE_MAX)
	else
		n = math.clamp(n, 0, 1)
	end
	p.settings[key] = n
	-- LIVE BUG 2026-10-11: seeing the tutorial ends a dev's replay request,
	-- and both tutorial flags are written soon rather than at the next
	-- round: a flag that dies with a crashed server brings the tutorial back
	if key == "tutorial" and n >= 1 then p.settings.tutorialAgain = 0 end
	self:_dirty(plr.UserId)
	self:sync(plr)
	if key == "tutorial" or key == "tutorialAgain" then self:_saveSoon(plr.UserId) end
	return true, "OK"
end

-- ─────────────────────────────────────────────────────────────────────
-- leaderboard
-- Lifetime Cash, because it is the one number that survives a run and it is
-- the number cosmetics cost. Bank never appears on a leaderboard: it belongs
-- to a party, not a person, and it does not exist once the run ends.
-- ─────────────────────────────────────────────────────────────────────
function Save:_pushLeaderboard(userId: number)
	local p = self.profiles[userId]
	if not p or not (self.leaderboardStore or self.lifetimeBoard) then return end -- OCT6 RUNS WON: either board
	if (p :: any).__noSave then return end
	if (p :: any).__readOnly or self.readOnly then return end -- LIVE BUG 2026-10-11: Studio writes no board
	-- S1 (2026-10-05): a leaderboard is never worth a profile write's budget
	if self:_budget(Enum.DataStoreRequestType.SetIncrementSortedAsync) < 2 then return end
	local ok, err = pcall(function()
		if self.leaderboardStore then
			self.leaderboardStore:SetAsync(tostring(userId), math.floor(p.stats.lifetimeCash))
		end
	end)
	if not ok then
		warn("[Save] leaderboard write failed: " .. tostring(err))
	end
	-- OCT6 RUNS WON: the packed board (cash, then runs won). v1 above stays
	-- raw so a rollback build still reads a right board.
	if self.lifetimeBoard then
		local okV, errV = pcall(function()
			self.lifetimeBoard:SetAsync(tostring(userId),
				RetentionRules.packLifetime(p.stats.lifetimeCash, p.stats.runsWon or 0))
		end)
		if not okV then
			warn("[Save] lifetime v2 board write failed: " .. tostring(errV))
		end
	end
end

-- One integer per player: days in the high digits, bank in the low ten.
-- OrderedDataStore sorts integers only, so the tie-break has to be packed in.
local BANK_SLOT = 10_000_000_000
local function recordScore(days: number, bank: number): number
	return math.floor(days) * BANK_SLOT + math.clamp(math.floor(bank), 0, BANK_SLOT - 1)
end
local function unpackScore(v: number): (number, number)
	local days = math.floor(v / BANK_SLOT)
	return days, v - days * BANK_SLOT
end

function Save:_pushModeBoard(userId: number, mode: string)
	local p = self.profiles[userId]
	local store = self.modeBoards and self.modeBoards[mode]
	if not p or not store then return end
	if (p :: any).__noSave then return end
	if (p :: any).__readOnly or self.readOnly then return end -- LIVE BUG 2026-10-11: Studio writes no board
	local days = (mode == "solo") and p.stats.bestSoloDays or p.stats.bestGroupDays
	local bank = (mode == "solo") and p.stats.bestSoloBank or p.stats.bestGroupBank
	local ok, err = pcall(function()
		store:SetAsync(tostring(userId), recordScore(days, bank))
	end)
	if not ok then
		warn("[Save] " .. mode .. " board write failed: " .. tostring(err))
	end
end

function Save:_nameFor(userId: number): string
	local cached = self.nameCache[userId]
	if cached then return cached end
	--[[
		FAULT HUNT 2026-10-11: a FAILED lookup used to be cached for the life
		of the server, so one web hiccup printed "User 123..." on that row
		of every leaderboard until the server closed. Only a real name is
		kept; a failure is retried after a minute.
	]]
	self.nameMiss = self.nameMiss or {}
	local missAt = self.nameMiss[userId]
	if missAt and self:_now() - missAt < 60 then return "User " .. tostring(userId) end
	local ok, name = pcall(self.nameFn or function(id: number)
		return Players:GetNameFromUserIdAsync(id)
	end, userId)
	if ok and typeof(name) == "string" then
		self.nameCache[userId] = name
		self.nameMiss[userId] = nil
		return name
	end
	self.nameMiss[userId] = self:_now()
	return "User " .. tostring(userId)
end

--[[
	A leaderboard page. `board` is "solo", "group" or "lifetime" (default).

	solo / group  best run: days survived, bank as the tie-break
	lifetime      lifetime Cash, all modes; runs won breaks ties and rides
	              along as `won` (OCT6 RUNS WON; nil = not seen since v2)

	Every row carries `value` (the number the list shows) and `detail` (a
	quieter second figure). The menu used to read `r.value` while this sent
	`r.cash`, so every row rendered $0 — rows now say what they mean.

	Falls back to everyone currently in this server when the OrderedDataStore
	is unavailable, so the panel always has real rows rather than a loader
	that never resolves.
]]
function Save:leaderboard(board: string?): any
	board = (board == "solo" or board == "group") and board or "lifetime"
	local store = (board == "lifetime") and self.leaderboardStore or (self.modeBoards and self.modeBoards[board])

	local function rowFor(userId: number, raw: number, packed: boolean?)
		if board == "lifetime" then
			-- OCT6 RUNS WON: `packed` = the local fallback's packed value;
			-- a v1 store value (no v2 store) is plain Cash
			if packed then
				local cash, won = RetentionRules.unpackLifetime(raw)
				return { userId = userId, name = self:_nameFor(userId), value = cash, won = won, kind = "cash" }
			end
			return { userId = userId, name = self:_nameFor(userId), value = raw, kind = "cash" }
		end
		local days, bank = unpackScore(raw)
		return { userId = userId, name = self:_nameFor(userId), value = days, detail = bank, kind = "days" }
	end

	-- S1 (2026-10-05): one GetSortedAsync per board per LEADERBOARD_CACHE s
	-- per server (it was uncached and reachable every 0.6 s per player)
	self.lbCache = self.lbCache or {}
	local hit = self.lbCache[board :: string]
	if hit and self:_now() - hit.at < LEADERBOARD_CACHE then
		return hit.result
	end

	-- OCT6 RUNS WON: lifetime = the packed v2 page merged with the raw v1
	-- page (players not seen since this build), cash first then runs won
	if board == "lifetime" and self.lifetimeBoard then
		local function page(st: any): any
			if not st then return nil end
			local okS, pages = pcall(function() return st:GetSortedAsync(false, LEADERBOARD_TOP) end)
			if not okS or not pages then
				warn("[Save] leaderboard read failed: " .. tostring(pages))
				return nil
			end
			local okP, pg = pcall(function() return pages:GetCurrentPage() end)
			return if okP and typeof(pg) == "table" then pg else nil
		end
		local packed = page(self.lifetimeBoard)
		local rawPage = page(self.leaderboardStore)
		if packed or rawPage then
			local merged = RetentionRules.mergeLifetime(packed or {}, rawPage or {}, LEADERBOARD_TOP)
			if #merged > 0 then
				local out = {}
				for rank, m in ipairs(merged) do
					table.insert(out, { rank = rank, userId = m.userId, name = self:_nameFor(m.userId),
						value = m.cash, won = m.won, kind = "cash" })
				end
				local result = { ok = true, global = true, board = board, rows = out }
				self.lbCache[board :: string] = { at = self:_now(), result = result }
				return result
			end
		end
		store = nil -- both empty / unreadable: the local fallback below
	end

	if store then
		local ok, pages = pcall(function()
			return store:GetSortedAsync(false, LEADERBOARD_TOP)
		end)
		if ok and pages then
			local okPage, page = pcall(function()
				return pages:GetCurrentPage()
			end)
			if okPage and typeof(page) == "table" and #page > 0 then
				local out = {}
				for rank, entry in ipairs(page) do
					local r = rowFor(tonumber(entry.key) or 0, math.floor(tonumber(entry.value) or 0))
					r.rank = rank
					table.insert(out, r)
				end
				local result = { ok = true, global = true, board = board, rows = out }
				self.lbCache[board :: string] = { at = self:_now(), result = result } -- S1
				return result
			end
		else
			warn("[Save] leaderboard read failed: " .. tostring(pages))
		end
	end

	-- local fallback
	local rows = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		local p = self.profiles[plr.UserId]
		if p then
			local raw
			if board == "lifetime" then
				-- OCT6 RUNS WON: packed so the sort breaks ties by runs won
				raw = RetentionRules.packLifetime(p.stats.lifetimeCash, p.stats.runsWon or 0)
			elseif board == "solo" then
				raw = recordScore(p.stats.bestSoloDays, p.stats.bestSoloBank)
			else
				raw = recordScore(p.stats.bestGroupDays, p.stats.bestGroupBank)
			end
			if raw > 0 then
				local r = rowFor(plr.UserId, raw, true) -- OCT6 RUNS WON: lifetime raw is packed here
				r.name = plr.Name
				r.sort = raw
				table.insert(rows, r)
			end
		end
	end
	table.sort(rows, function(a, b) return a.sort > b.sort end)
	for i, r in ipairs(rows) do r.rank = i; r.sort = nil end
	return { ok = true, global = false, board = board, rows = rows }
end

-- ─────────────────────────────────────────────────────────────────────
-- request handlers, called by Party (which owns the remotes)
-- Every one of them takes the Player object the remote handed us, never a
-- userId from the payload — a client cannot spend someone else's Cash here
-- because it never gets to name whose Cash it is spending.
-- ─────────────────────────────────────────────────────────────────────
function Save:handleRequest(plr: Player, action: string, req: any): any
	if action == "profile.buyCosmetic" then
		local ok, message = self:buyCosmetic(plr, req.id)
		return { ok = ok, message = message }

	elseif action == "profile.equip" then
		local ok, message = self:equip(plr, req.id)
		return { ok = ok, message = message }

	elseif action == "profile.setSetting" then
		local ok, message = self:setSetting(plr, req.key, req.value)
		return { ok = ok, message = message }

	elseif action == "profile.redeemCode" then
		local ok, message = self:redeemCode(plr, req.code)
		return { ok = ok, message = message }

	elseif action == "profile.saveLoadout" then
		local ok, message = self:saveLoadout(plr, req.slot)
		return { ok = ok, message = message }

	elseif action == "profile.wearLoadout" then
		local ok, message = self:wearLoadout(plr, req.slot)
		return { ok = ok, message = message }

	elseif action == "profile.get" then
		return { ok = true, profile = self:view(plr) }

	elseif action == "profile.leaderboard" then
		return self:leaderboard(typeof(req) == "table" and req.board or nil)
	end

	return { ok = false, message = "Unknown request" }
end

-- ─────────────────────────────────────────────────────────────────────
--[[
	S1 (2026-10-05): every round writes EVERY resident profile, dirty or not,
	because the write is also what refreshes the session lock (`lock.at`); a
	clean profile used to keep a lock that went stale after LOCK_STALE and
	could be taken by another server mid-session. Rounds are jittered so four
	servers that booted together do not write together; writes are spaced,
	and a clean profile is skipped (once) when the UpdateAsync budget is low.
]]
--[[
	LIVE BUG 2026-10-11: THE LOCK HEARTBEAT. The round is now every
	AUTOSAVE_INTERVAL = 30 s (was ~130 s), because LOCK_STALE dropped to
	90 s: a living server must never let its lock get near stale, and a dead
	one's lock must be takeable in ~90 s instead of blocking joins for five
	minutes. Cost: two UpdateAsync per player per minute, well inside the
	budget (60 + 10 per player per minute) and the 6 s per-key limit.
	  * a clean profile is still skipped when the budget is low -- but only
	    while its lock was stamped less than LOCK_STALE / 2 ago, so a skip
	    can never let a living session's lock go stale;
	  * a round still running (slow store) is not stacked on by the next;
	  * read-only / blank / handed-off profiles are not written (they hold
	    no lock), so they are not even queued.
]]
function Save:tick(dt: number)
	if self.closing then return end
	self.autosaveAccum += dt
	if self.autosaveAccum < (self.autosaveNext or AUTOSAVE_INTERVAL) then return end
	self.autosaveAccum = 0
	self.autosaveNext = AUTOSAVE_INTERVAL + math.random() * AUTOSAVE_JITTER
	if self.roundBusy then return end
	if self.readOnly then return end

	local pending = {}
	for userId, p in pairs(self.profiles) do
		local pa: any = p
		if not (pa.__readOnly or pa.__noSave or pa.__handedOff) then
			table.insert(pending, userId)
		end
	end
	if #pending == 0 then return end

	self.roundBusy = true
	task.spawn(function()
		local ok, err = pcall(function()
			for i, userId in ipairs(pending) do
				if self.profiles[userId] then
					local low = self:_budget(Enum.DataStoreRequestType.UpdateAsync) < 2
					local stampedAt = (self.lockAt or {})[userId]
					local lockYoung = stampedAt ~= nil and (self:_now() - stampedAt) < LOCK_STALE / 2
					if not (low and not self.dirty[userId] and lockYoung) then
						self:_write(userId, false)
					end
				end
				if i < #pending then self:_wait(0.5) end
			end
		end)
		self.roundBusy = false
		if not ok then warn("[Save] autosave round errored: " .. tostring(err)) end
	end)
end

function Save:describe(): string
	local n = 0
	for _ in pairs(self.profiles) do n += 1 end
	return ("Save: %s · %d profile(s) resident · job %s")
		:format(self.live and "persistent" or "IN-MEMORY (nothing is saved)", n, JOB_ID)
end

-- Studio playtests silently lose data if nobody says this out loud.
if RunService:IsStudio() then
	print("[Save] Studio: persistence needs Game Settings > Security > 'Enable Studio Access to API Services'.")
	-- LIVE BUG 2026-10-11
	print("[Save] Studio: live profiles are READ-ONLY here (no lock, no writes). Workspace attribute "
		.. STUDIO_WRITE_ATTR .. " = true before Play lets a playtest write them.")
end

return Save
