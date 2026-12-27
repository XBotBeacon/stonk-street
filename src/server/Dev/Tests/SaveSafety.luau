--!nonstrict
--[[
	SaveSafety — S1 (2026-10-05). The real Save module over FAKE stores.

	Every test builds its own Save with Save.new({ passive = true, ... }):
	no PlayerAdded / PlayerRemoving / BindToClose, a fake DataStore, a fake
	backup store, a fake clock (waiting is free), a stub ProfileSync and an
	injected kick. No real DataStore is read or written, and the real
	player's real profile is never touched (the roster test uses the real
	Player only so Players:FindFirstChild can see it; the profile it pays is
	this suite's own, in its own Save).

	Covers the DataStore audit's items 1-7 and the receipt guard:
	  1 a fresh lock is never stolen (live); waited out, then the join is
	    refused with a sentence; Studio keeps the old force; a stale lock
	    is taken; a lock is let go if the player left mid-load; autosave
	    refreshes the lock of a CLEAN profile
	  2 Save:handoff answers "safe to teleport" (Party only teleports on true)
	  3 failures never switch saving off for good (only a config error does)
	  4 awardRunToAll pays the roster, sizes the party by the roster
	  5 a failed load is said out loud (view.saveNotice) and never written
	  6 unknown cosmetic ids and unknown fields survive a load + write
	  7 the leaderboard page is cached
	  + NaN / inf never reach a stored number; the daily backup keeps 3
	  + OCT6 RUNS WON (2026-10-07): a won run counts once, a lost or
	    dev-tainted one never; the lifetime board packs cash*1000+won (v2)
	    and reads old raw v1 values right; old profiles derive runsWon

	WRITTEN 2026-10-05, NOT YET RUN IN STUDIO (the owner was playtesting).

	LIVE BUG 2026-10-11 (docs/LIVE_BUG_2026-10-11.md): 1b and 3 changed
	(Studio no longer steals a live lock; a 502 never turns a live server
	in-memory), and LIVE 1-9 added: the 90 s staleness and the wait that
	outlasts it, Studio / future-clock locks never block, Studio over the
	live store writes nothing, a failed load never offers the tutorial, the
	background recovery, release on leave / teleport / close, the heartbeat,
	and the kick's wording. Written without Studio; not yet run.
]]

local ServerScriptService = game:GetService("ServerScriptService")

local NAN = 0 / 0
local OTHER_JOB = "OTHER_SERVER_JOB"

local function SaveModule()
	return require(ServerScriptService.Server.Services.Save)
end

local function fakeStore()
	local st = { data = {}, writes = 0, calls = 0, failNext = 0, failWith = "502: throttled (fake)", onCall = nil }
	function st:UpdateAsync(key, fn)
		self.calls += 1
		if self.onCall then self.onCall(self.calls, key) end
		if self.failNext > 0 then
			self.failNext -= 1
			error(self.failWith)
		end
		local old = self.data[key]
		local new = fn(if old then table.clone(old) else nil)
		if new == nil then return nil end
		self.data[key] = new
		self.writes += 1
		return new
	end
	function st:GetAsync(key)
		self.reads = (self.reads or 0) + 1 -- LIVE BUG 2026-10-11: read-only loads are counted
		if self.failReads and self.failReads > 0 then
			self.failReads -= 1
			error(self.failWith)
		end
		return self.data[key]
	end
	return st
end

local function fakeBoard(rows)
	local b = { reads = 0 }
	function b:GetSortedAsync(_asc, _n)
		self.reads += 1
		return { GetCurrentPage = function() return rows end }
	end
	function b:SetAsync() end
	return b
end

local function fakePlayer(userId)
	return { UserId = userId, Name = "SaveFake" .. userId, DisplayName = "SaveFake", Parent = true }
end

-- One passive Save over fakes. opts: studio, budget, readOnly (LIVE BUG 2026-10-11)
local function build(t, opts)
	opts = opts or {}
	local world = { now = 0, kicks = {}, synced = 0 }
	-- LIVE BUG 2026-10-11: opts.store / opts.jobId let two Saves (a Studio
	-- one and a live one) share one fake store
	local store, backup = opts.store or fakeStore(), fakeStore()
	local s = SaveModule().new({
		passive = true,
		store = store,
		backupStore = backup,
		modeBoards = opts.modeBoards,
		leaderboardStore = opts.leaderboardStore,
		lifetimeBoard = opts.lifetimeBoard, -- OCT6 RUNS WON
		profileSync = { FireClient = function() world.synced += 1 end },
		jobId = opts.jobId or "THIS_SERVER_JOB",
		wait = function(sec) world.now += (sec or 0.03) end,
		clock = function() return world.now end,
		isStudio = function() return opts.studio == true end,
		budget = opts.budget or function() return 100 end,
		kick = function(plr, msg) table.insert(world.kicks, { plr = plr, msg = msg }) end,
		readOnly = opts.readOnly, -- LIVE BUG 2026-10-11: nil = a writing Save (the fake store is never "live")
	})
	return s, store, backup, world
end

local function key(plr) return "p_" .. plr.UserId end

return {
	suite = "SaveSafety",
	order = 98,
	tests = {
		{
			name = "1a. a FRESH lock from another server is never stolen live: waited out, then the join is refused in words",
			run = function(t)
				local s, store, _b, world = build(t, { studio = false })
				local plr = fakePlayer(9300001)
				store.data[key(plr)] = { lock = { jobId = OTHER_JOB, at = os.time() }, profile = { cash = 777 } }
				s:_load(plr)
				t.eq(#world.kicks, 1, "kicked once")
				t.assert(world.kicks[1] and tostring(world.kicks[1].msg):find("Rejoin", 1, true), "kick message: " .. t.fmt(world.kicks[1]))
				t.eq(s.profiles[plr.UserId], nil, "a profile was set up anyway")
				t.eq(store.data[key(plr)].lock.jobId, OTHER_JOB, "the lock was taken from the other server")
				t.eq(store.data[key(plr)].profile.cash, 777, "the stored profile was changed")
				t.assert(world.now >= 25, "did not wait out LOCK_WAIT_CAP (waited " .. t.fmt(world.now) .. " s)")
				t.assert(store.calls >= 5, "only " .. store.calls .. " tries while waiting")
			end,
		},
		{
			-- LIVE BUG 2026-10-11: was "Studio keeps the old force after
			-- LOAD_RETRIES" -- that force took the lock from the live server
			-- the owner was playing in. Studio now READS such a profile.
			name = "1b. Studio NEVER takes a live server's fresh lock (reads the profile read-only); a STALE lock is taken at once",
			run = function(t)
				local s, store = build(t, { studio = true })
				local plr = fakePlayer(9300002)
				local at = os.time()
				store.data[key(plr)] = { lock = { jobId = OTHER_JOB, at = at }, profile = { cash = 5 } }
				s:_load(plr)
				t.assert(s.profiles[plr.UserId], "Studio did not load")
				t.eq(s.profiles[plr.UserId].cash, 5, "cash")
				t.eq(s.profiles[plr.UserId].__readOnly, true, "the profile should be read-only")
				t.eq(store.data[key(plr)].lock.jobId, OTHER_JOB, "Studio took the live server's lock")
				t.eq(store.data[key(plr)].lock.at, at, "the live lock was rewritten")
				local w = store.writes
				s.profiles[plr.UserId].cash = 999
				t.eq(s:_write(plr.UserId, false), false, "a read-only profile was written")
				t.eq(store.writes, w, "store writes after a read-only _write")
				t.eq(store.data[key(plr)].profile.cash, 5, "the live profile changed")

				local s2, store2 = build(t, { studio = false })
				local p2 = fakePlayer(9300003)
				store2.data[key(p2)] = { lock = { jobId = OTHER_JOB, at = os.time() - 10_000 }, profile = { cash = 9 } }
				s2:_load(p2)
				t.eq(store2.calls, 1, "a stale lock should be taken on the first try")
				t.eq(s2.profiles[p2.UserId].cash, 9, "cash after taking a stale lock")
			end,
		},
		{
			name = "1c. the other server lets go while we wait: the join succeeds, nothing is lost",
			run = function(t)
				local s, store, _b, world = build(t, { studio = false })
				local plr = fakePlayer(9300004)
				store.data[key(plr)] = { lock = { jobId = OTHER_JOB, at = os.time() }, profile = { cash = 1234 } }
				store.onCall = function(n, k)
					if n == 3 then store.data[k].lock = nil; store.data[k].profile.cash = 1300 end -- its final write
				end
				s:_load(plr)
				t.eq(#world.kicks, 0, "kicked")
				t.eq(s.profiles[plr.UserId].cash, 1300, "the old server's final write was lost")
				t.eq(store.data[key(plr)].lock.jobId, "THIS_SERVER_JOB", "lock")
			end,
		},
		{
			name = "1d. a player who leaves while their load is in flight does not leave the lock behind",
			run = function(t)
				local s, store = build(t, { studio = false })
				local plr = fakePlayer(9300005)
				store.data[key(plr)] = { profile = { cash = 50 } }
				store.onCall = function(n) if n == 1 then plr.Parent = nil end end
				s:_load(plr)
				t.eq(s.profiles[plr.UserId], nil, "profile kept for a player who left")
				t.eq(store.data[key(plr)].lock, nil, "the lock was left behind")
				t.eq(store.data[key(plr)].profile.cash, 50, "profile changed")
			end,
		},
		{
			name = "1e. autosave writes CLEAN profiles too, so the lock never goes stale mid-session",
			run = function(t)
				local s, store = build(t, { studio = false })
				local plr = fakePlayer(9300006)
				s:_load(plr)
				store.data[key(plr)].lock.at = os.time() - 250
				t.eq(next(s.dirty), nil, "the profile is dirty; this test needs a clean one")
				s:tick(10_000)
				t.assert(os.time() - store.data[key(plr)].lock.at < 5, "lock not refreshed by the autosave")
				t.eq(store.data[key(plr)].lock.jobId, "THIS_SERVER_JOB", "lock owner")
			end,
		},
		{
			name = "2. handoff answers SAFE TO TELEPORT: no profile, a never-locked profile, already handed: yes; a failed write: no",
			run = function(t)
				local s, store = build(t, { studio = false })
				local nobody = fakePlayer(9300007)
				t.eq(s:handoff(nobody), true, "no profile (nothing to hand off)")
				local plr = fakePlayer(9300008)
				s:_load(plr)
				store.failNext = 99
				t.eq(s:handoff(plr), false, "a failed release write must say no")
				t.eq(s.profiles[plr.UserId].__handedOff, nil, "marked handed off after a failed write")
				store.failNext = 0
				t.eq(s:handoff(plr), true, "release write ok")
				t.eq(store.data[key(plr)].lock, nil, "release did not clear the lock")
				local w = store.writes
				t.eq(s:handoff(plr), true, "second handoff")
				t.eq(store.writes, w, "a second handoff wrote again")
				t.eq(s:_write(plr.UserId, false), false, "a handed-off profile was written")
			end,
		},
		{
			-- TELEPORT SPEED (2026-10-14): an autosave whose UpdateAsync lands
			-- AFTER the handoff's release used to stamp this server's lock
			-- back on, and the GAME server waited ~90 s for it to go stale.
			name = "2b. a write already in flight when the handoff releases does NOT put the lock back",
			run = function(t)
				local s, store = build(t, { studio = false })
				local plr = fakePlayer(9300030)
				s:_load(plr)
				s.profiles[plr.UserId].cash = 4321
				s.dirty[plr.UserId] = true
				local inflight = store.calls + 1
				local handed = nil
				-- the handoff runs between the autosave's request and its transform
				store.onCall = function(n)
					if n == inflight then
						store.onCall = nil
						handed = s:handoff(plr)
					end
				end
				local wrote = s:_write(plr.UserId, false)
				t.eq(handed, true, "the handoff")
				t.eq(wrote, false, "the in-flight autosave reported a write")
				t.eq(store.data[key(plr)].lock, nil, "the in-flight autosave put the lock back after the release")
				t.eq(store.data[key(plr)].profile.cash, 4321, "the release write carried the latest cash")
				-- and a failed handoff leaves later writes working (reclaim path)
				local plr2 = fakePlayer(9300031)
				s:_load(plr2)
				store.failNext = 99
				t.eq(s:handoff(plr2), false, "failed handoff")
				store.failNext = 0
				t.eq(s.profiles[plr2.UserId].__handingOff, nil, "handing-off flag left set after a failed handoff")
				t.eq(s:_write(plr2.UserId, false), true, "a normal write after a failed handoff")
			end,
		},
		{
			-- PRELIVE (2026-10-22): a BUY in the teleport window said
			-- "Purchased", took the Cash in memory and was never saved
			name = "PRELIVE 1. a buy during the handoff is refused and changes nothing; reclaim after a failed teleport allows it again",
			run = function(t)
				local Save = SaveModule()
				local item
				for _, c in ipairs(t.Config.COSMETICS) do
					if (tonumber(c.cost) or 0) > 0 then item = c break end
				end
				t.assert(item ~= nil, "no Cash cosmetic to buy")
				local s, store = build(t, { studio = false })

				-- handed off (the teleport is in flight)
				local plr = fakePlayer(9300040)
				s:_load(plr)
				local p = s.profiles[plr.UserId]
				p.cash = item.cost * 3
				p.plate = "BEFORE"
				t.eq(s:handoff(plr), true, "handoff")
				t.eq(s:inTransit(plr), true, "inTransit after the handoff")
				local cash, eq, set = p.cash, table.clone(p.equipped), table.clone(p.settings)
				local ok, msg = s:buyCosmetic(plr, item.id)
				t.eq(ok, false, "a buy in the teleport window was accepted")
				t.eq(msg, Save.IN_TRANSIT_MESSAGE, "the refusal sentence")
				t.eq(p.cash, cash, "Cash taken for a refused buy")
				t.eq(p.cosmetics[item.id], nil, "a refused buy was granted")
				t.eq(s:addCash(plr, 500, "test"), cash, "addCash answers the balance unchanged")
				t.eq(p.cash, cash, "addCash paid in the window")
				t.eq((s:equip(plr, item.id)), false, "equip in the window")
				t.eq((s:setPlate(plr, "AFTER")), false, "setPlate in the window")
				t.eq(p.plate, "BEFORE", "the plate changed")
				t.eq((s:setSetting(plr, "music", 0.25)), false, "setSetting in the window")
				t.eq((s:saveLoadout(plr, 1)), false, "saveLoadout in the window")
				t.eq((s:wearLoadout(plr, 1)), false, "wearLoadout in the window")
				t.eq((s:redeemCode(plr, "ANYTHING")), false, "redeemCode in the window")
				t.eq(s:grantCosmetics(plr, { item.id }, "test"), 0, "grantCosmetics in the window")
				t.eq(s:recordReceipt(plr, "PRELIVE_RECEIPT"), false, "recordReceipt in the window")
				t.eq(s:canCommit(plr), false, "canCommit in the window")
				t.eq(t.fmt(p.equipped), t.fmt(eq), "equipped changed")
				t.eq(t.fmt(p.settings), t.fmt(set), "settings changed")
				t.eq(s.dirty[plr.UserId], nil, "a refused write dirtied the profile")

				-- mid-handoff: the release write is in flight
				local plr2 = fakePlayer(9300041)
				s:_load(plr2)
				local p2 = s.profiles[plr2.UserId]
				p2.cash = item.cost * 3
				local mid, midCommit = nil, nil
				store.onCall = function()
					store.onCall = nil
					mid = table.pack(s:buyCosmetic(plr2, item.id))
					midCommit = s:canCommit(plr2)
				end
				t.eq(s:handoff(plr2), true, "handoff 2")
				t.eq(mid and mid[1], false, "a buy while the release write is in flight was accepted")
				t.eq(midCommit, false, "canCommit while the release write is in flight")
				t.eq(p2.cash, item.cost * 3, "Cash taken mid-handoff")
				t.eq(store.data[key(plr2)].profile.cosmetics[item.id], nil, "the refused buy reached the record")

				-- a failed teleport: reclaim, then the buy works and is saved
				t.eq(s:reclaim(plr), true, "reclaim")
				t.eq(s:inTransit(plr), false, "still in transit after reclaim")
				local ok2 = s:buyCosmetic(plr, item.id)
				t.eq(ok2, true, "a buy after reclaim was refused")
				t.eq(p.cash, cash - item.cost, "Cash after the buy")
				t.eq(s:_write(plr.UserId, false), true, "write after reclaim")
				t.eq(store.data[key(plr)].profile.cosmetics[item.id], true, "the buy after reclaim was not saved")

				-- a handoff whose write failed never blocked anything
				local plr3 = fakePlayer(9300042)
				s:_load(plr3)
				s.profiles[plr3.UserId].cash = item.cost
				store.failNext = 99
				t.eq(s:handoff(plr3), false, "failed handoff")
				store.failNext = 0
				t.eq(s:inTransit(plr3), false, "in transit after a failed handoff")
				t.eq((s:buyCosmetic(plr3, item.id)), true, "a buy after a failed handoff")
			end,
		},
		{
			name = "3. failures never switch saving off for the server; only an API-access refusal does",
			run = function(t)
				local s, store = build(t, { studio = false })
				local plr = fakePlayer(9300009)
				s:_load(plr)
				s.profiles[plr.UserId].cash = 42
				store.failNext = 3
				t.eq(s:_write(plr.UserId, false), true, "3 failures then a success inside SAVE_RETRIES")
				store.failNext = 10
				t.eq(s:_write(plr.UserId, false), false, "every retry failed")
				t.eq(s.live, true, "a run of ordinary failures turned saving off")
				store.failNext = 0
				s.profiles[plr.UserId].cash = 43
				t.eq(s:_write(plr.UserId, false), true, "the store came back and saving did not")
				t.eq(store.data[key(plr)].profile.cash, 43, "stored cash")

				-- LIVE BUG 2026-10-11: the API-access refusal only means
				-- anything in Studio; a live place always has access
				local s2, store2 = build(t, { studio = true })
				local p2 = fakePlayer(9300010)
				store2.failNext = 1
				store2.failWith = "403: StudioAccessToApisNotAllowed (fake)"
				s2:_load(p2)
				t.eq(s2.live, false, "an API-access refusal in Studio should go in-memory")

				-- LIVE BUG 2026-10-11: Roblox's ordinary transient error. It
				-- used to match "API Services" and turn a LIVE server in-memory
				-- for good (blank $0 profiles + the tutorial for every later join)
				local s3, store3 = build(t, { studio = false })
				local p3 = fakePlayer(9300030)
				store3.data[key(p3)] = { profile = { cash = 4321, settings = { tutorial = 1 }, stats = { runs = 12 } } }
				store3.failNext = 2
				store3.failWith = "502: API Services rejected request with error. HTTP 500 (Internal Server Error) (fake)"
				s3:_load(p3)
				t.eq(s3.live, true, "a transient 502 switched a live server to in-memory")
				t.eq(s3.profiles[p3.UserId].cash, 4321, "the retry after the 502s did not load the real profile")
				local s4 = build(t, { studio = false })
				s4:_degrade("load", "403: StudioAccessToApisNotAllowed (fake, live)")
				t.eq(s4.live, true, "a live server went in-memory on a config-looking error")
				t.eq(SaveModule().isConfigError("502: API Services rejected request"), false, "isConfigError matched a 502")
			end,
		},
		{
			name = "4. awardRunToAll pays the run's roster, not the server, and sizes the party by it",
			run = function(t)
				local real = t.needPlayer()
				local s = build(t, { studio = false })
				-- this suite's OWN profile for the real UserId, in this Save only
				-- (its writes go to the fake store)
				s.profiles[real.UserId] = SaveModule().defaultProfile()
				local p = s.profiles[real.UserId]
				s:awardRunToAll({ daysSurvived = 2, difficultyId = "Intern", finalBank = 1000, roster = { "NOBODY_HERE_S1" } })
				t.eq(p.stats.runs, 0, "a player outside the roster was paid")
				s:awardRunToAll({ daysSurvived = 2, difficultyId = "Intern", finalBank = 1000, roster = { real.Name, "GHOST_S1" } })
				t.eq(p.stats.runs, 1, "the roster player was not paid")
				t.eq(p.stats.bestGroupDays, 2, "a 2-name roster should count on the GROUP board")
				t.eq(p.stats.bestSoloDays, 0, "solo board touched")
			end,
		},
		{
			name = "5. a failed load is a blank, unsaved profile that SAYS so; nothing is ever written over the real one",
			run = function(t)
				local s, store = build(t, { studio = false })
				local plr = fakePlayer(9300011)
				store.data[key(plr)] = { profile = { cash = 999 } }
				store.failNext = 99
				s:_load(plr)
				local p = s.profiles[plr.UserId]
				t.assert(p, "no profile at all")
				t.eq(p.__noSave, true, "__noSave")
				local v = s:view(plr)
				t.eq(v.persistent, false, "view.persistent")
				t.assert(typeof(v.saveNotice) == "string" and #v.saveNotice > 10, "no saveNotice: " .. t.fmt(v.saveNotice))
				store.failNext = 0
				p.cash = 1
				t.eq(s:_write(plr.UserId, false), false, "a blank profile was written")
				t.eq(s:commit(plr), false, "commit on a blank profile")
				t.eq(s:canCommit(plr), false, "canCommit on a blank profile")
				t.eq(s:handoff(plr), true, "handoff of a never-locked profile is safe")
				t.eq(store.data[key(plr)].profile.cash, 999, "the real profile was overwritten")
			end,
		},
		{
			name = "6. unknown cosmetic ids and unknown fields survive a load and a write; the view lists known ids only",
			run = function(t)
				local s, store = build(t, { studio = false })
				local plr = fakePlayer(9300012)
				local known = t.Config.COSMETICS[1].id
				store.data[key(plr)] = { profile = {
					version = 7, cash = 10,
					cosmetics = { [known] = true, RETIRED_HAT_S1 = true },
					futureField = { a = 1 },
				} }
				s:_load(plr)
				t.eq(s:_write(plr.UserId, false), true, "write")
				local rec = store.data[key(plr)].profile
				t.eq(rec.cosmetics.RETIRED_HAT_S1, true, "a retired cosmetic was deleted from the record")
				t.eq(rec.cosmetics[known], true, "a known cosmetic was lost")
				t.eq(typeof(rec.futureField) == "table" and rec.futureField.a, 1, "an unknown field was dropped")
				t.eq(rec.version, 7, "a newer schema version was stamped down")
				local listed = {}
				for _, id in ipairs(s:view(plr).cosmetics) do listed[id] = true end
				t.eq(listed.RETIRED_HAT_S1, nil, "the view lists a retired id")
				t.eq(listed[known], true, "the view lost a known id")
			end,
		},
		{
			name = "7. the leaderboard page is read once per minute per board, not per request",
			run = function(t)
				local board = fakeBoard({ { key = "1", value = 3 * 10_000_000_000 + 5 } })
				local s, _st, _b, world = build(t, { studio = false, modeBoards = { solo = board } })
				s:leaderboard("solo")
				s:leaderboard("solo")
				s:leaderboard("solo")
				t.eq(board.reads, 1, "GetSortedAsync calls inside the cache window")
				world.now += 61
				s:leaderboard("solo")
				t.eq(board.reads, 2, "GetSortedAsync calls after the window")
			end,
		},
		{
			name = "NaN and inf never reach a stored number (run award, stored record)",
			run = function(t)
				local s, store = build(t, { studio = false })
				local plr = fakePlayer(9300013)
				store.data[key(plr)] = { profile = { cash = NAN, stats = { runs = math.huge, bestBank = NAN },
					history = { { bank = NAN, days = math.huge, cash = 5 } } } }
				s:_load(plr)
				local p = s.profiles[plr.UserId]
				t.eq(p.cash, 0, "NaN cash")
				t.eq(p.stats.runs, 0, "inf runs")
				t.eq(p.history[1].bank, 0, "NaN history bank")
				t.eq(p.history[1].days, 0, "inf history days")
				s:awardRun(plr, { daysSurvived = NAN, overflow = math.huge, finalBank = NAN, difficultyId = "Intern",
					partySize = NAN, liquidations = NAN })
				t.eq(p.history[1].bank, 0, "award history bank")
				for k, v in pairs(p.stats) do
					t.assert(v == v and v < math.huge, "stat " .. k .. " = " .. tostring(v))
				end
				t.assert(p.cash == p.cash and p.cash < math.huge, "cash " .. tostring(p.cash))
			end,
		},
		-- ── OCT6 RUNS WON ──
		{
			name = "OCT6 RUNS WON: a cashed-out run counts once; a lost run and a dev-tainted one do not",
			run = function(t)
				local s = build(t, { studio = false })
				local plr = fakePlayer(9300021)
				s:_load(plr)
				local p = s.profiles[plr.UserId]
				t.eq(p.stats.runsWon, 0, "a new profile starts at 0")
				s:awardRun(plr, { daysSurvived = 5, difficultyId = "Intern", finalBank = 100, survived = true, partySize = 1 })
				t.eq(p.stats.runsWon, 1, "a won run")
				t.eq(p.history[1].won, true, "the history row says won")
				s:awardRun(plr, { daysSurvived = 2, difficultyId = "Intern", finalBank = 100, survived = false, partySize = 1 })
				t.eq(p.stats.runsWon, 1, "a collapsed run counted as won")
				t.eq(p.history[1].won, false, "the lost row says lost")
				local runs, cash = p.stats.runs, p.cash
				local paid = s:awardRun(plr, { daysSurvived = 5, difficultyId = "Intern", finalBank = 100, survived = true,
					partySize = 1, devTainted = true })
				t.eq(p.stats.runsWon, 1, "a dev-tainted win counted")
				t.eq(p.stats.runs, runs, "a dev-tainted run counted as a run")
				t.eq(p.cash, cash, "a dev-tainted run paid")
				t.eq(paid, 0, "a dev-tainted run returned a payout")
			end,
		},
		{
			name = "OCT6 RUNS WON: the lifetime board is pushed packed (v2) and raw (v1)",
			run = function(t)
				local Rules = require(game:GetService("ReplicatedStorage").Shared.RetentionRules)
				local v1, v2 = {}, {}
				local function cap(into)
					return { SetAsync = function(_self, k, v) into[k] = v end,
						GetSortedAsync = function() return { GetCurrentPage = function() return {} end } end }
				end
				local s = build(t, { studio = false, leaderboardStore = cap(v1), lifetimeBoard = cap(v2) })
				local plr = fakePlayer(9300022)
				s:_load(plr)
				local p = s.profiles[plr.UserId]
				p.stats.lifetimeCash = 123_456
				p.stats.runsWon = 9
				s:_pushLeaderboard(plr.UserId)
				local k = tostring(plr.UserId)
				t.eq(v1[k], 123_456, "v1 keeps raw lifetime Cash")
				t.eq(v2[k], 123_456 * 1000 + 9, "v2 = cash * 1000 + runsWon")
				local c, w = Rules.unpackLifetime(v2[k])
				t.eq(c, 123_456, "decode cash"); t.eq(w, 9, "decode won")
			end,
		},
		{
			name = "OCT6 RUNS WON: the lifetime page breaks cash ties by runs won and reads old un-encoded v1 values right",
			run = function(t)
				local Rules = require(game:GetService("ReplicatedStorage").Shared.RetentionRules)
				local v2 = fakeBoard({
					{ key = "11", value = Rules.packLifetime(50_000, 2) },
					{ key = "12", value = Rules.packLifetime(50_000, 6) },
				})
				local v1 = fakeBoard({
					{ key = "13", value = 75_000 },   -- old raw entry, never pushed to v2
					{ key = "12", value = 40_000 },   -- the same player's stale v1 row
				})
				local s = build(t, { studio = false, leaderboardStore = v1, lifetimeBoard = v2 })
				s.nameCache = s.nameCache or {}
				for _, id in ipairs({ 11, 12, 13 }) do s.nameCache[id] = "N" .. id end
				local res = s:leaderboard("lifetime")
				local rows = res.rows
				t.eq(#rows, 3, "rows: " .. t.fmt(rows))
				t.eq(rows[1].userId, 13, "the old $75K v1 value ranks first")
				t.eq(rows[1].value, 75_000, "the old v1 value reads as plain Cash")
				t.eq(rows[1].won, nil, "old v1 row: runs won unknown")
				t.eq(rows[2].userId, 12, "tie at $50K: 6 wins beats 2")
				t.eq(rows[2].value, 50_000, "decoded cash"); t.eq(rows[2].won, 6, "decoded won")
				t.eq(rows[3].userId, 11, "tie at $50K: 2 wins second")
				t.eq(rows[3].won, 2, "decoded won (2)")
				t.eq(rows[2].kind, "cash", "kind")
			end,
		},
		{
			name = "OCT6 RUNS WON: an old profile without runsWon derives it from history; a stored count is kept",
			run = function(t)
				local s, store = build(t, { studio = false })
				local plr = fakePlayer(9300023)
				store.data[key(plr)] = { profile = { stats = { runs = 4 }, history = {
					{ days = 7, difficulty = "Broker", cash = 1 },   -- a full Broker run: won
					{ days = 3, difficulty = "Broker", cash = 1 },   -- lost
					{ days = 5, difficulty = "Intern", cash = 1 },   -- a full Intern run: won
				} } }
				s:_load(plr)
				t.eq(s.profiles[plr.UserId].stats.runsWon, 2, "derived from history")
				local plr2 = fakePlayer(9300024)
				store.data[key(plr2)] = { profile = { stats = { runs = 4, runsWon = 0 }, history = {
					{ days = 7, difficulty = "Broker", cash = 1 },
				} } }
				s:_load(plr2)
				t.eq(s.profiles[plr2.UserId].stats.runsWon, 0, "a stored runsWon was re-derived")
			end,
		},
		{
			name = "the daily backup: one copy of the profile as READ, per UTC day, newest 3 kept",
			run = function(t)
				local s, store, backup = build(t, { studio = false })
				local plr = fakePlayer(9300014)
				store.data[key(plr)] = { profile = { cash = 321 } }
				backup.data[key(plr)] = { v = 1, days = { ["2026-01-01"] = {}, ["2026-01-02"] = {}, ["2026-01-03"] = {}, ["2026-01-04"] = {} } }
				s:_load(plr)
				local today = os.date("!%Y-%m-%d")
				local days = backup.data[key(plr)].days
				t.assert(days[today], "today's backup missing")
				t.eq(days[today].cash, 321, "backup is not the profile as read")
				local n = 0
				for _ in pairs(days) do n += 1 end
				t.eq(n, 3, "backups kept")
				t.eq(days["2026-01-01"], nil, "the oldest survived")
				local w = backup.writes
				s:_backup(plr.UserId, { cash = 1 })
				t.eq(backup.writes, w, "a second backup on the same day")
				t.eq(#s:backupsOf(plr.UserId), 3, "backupsOf")
			end,
		},
		{
			name = "profile edits inside SAVE_DEBOUNCE become one write",
			timeout = 15,
			run = function(t)
				local s, store = build(t, { studio = false })
				local plr = fakePlayer(9300015)
				s:_load(plr)
				local w = store.writes
				for i = 1, 6 do
					s.profiles[plr.UserId].plate = "P" .. i
					s:_saveSoon(plr.UserId)
				end
				t.eq(store.writes, w, "written before the window closed")
				t.wait(3.6)
				t.eq(store.writes, w + 1, "writes for six edits")
				t.eq(store.data[key(plr)].profile.plate, "P6", "the last edit")
			end,
		},
		{
			name = "Party: a failed save handoff means NO teleport for that player",
			timeout = 15,
			run = function(t)
				local Party = require(ServerScriptService.Server.Services.Party)
				local plr = fakePlayer(9300016)
				local handoffs, failed = 0, {}
				local self = setmetatable({
					save = { handoff = function() handoffs += 1; return false end },
					pending = {},
					_handoffFailed = function(_self, p, label) table.insert(failed, { p = p, label = label }) end,
				}, { __index = Party })
				local ok = Party._send(self, { plr }, 1, nil, { from = "test" }, "TEST")
				t.eq(ok, false, "_send reported a teleport")
				t.eq(handoffs, 3, "handoff attempts")
				t.eq(#failed, 1, "_handoffFailed calls")
				t.eq(failed[1] and failed[1].p, plr, "the stuck player")
			end,
		},
		{
			-- TELEPORT SPEED (2026-10-14): a party's handoffs run side by side
			name = "Party: a party's save handoffs run in parallel, and each still decides alone",
			timeout = 20,
			run = function(t)
				local Party = require(ServerScriptService.Server.Services.Party)
				local a, b = fakePlayer(9300032), fakePlayer(9300033)
				local calls, failed = { [a] = 0, [b] = 0 }, {}
				local self = setmetatable({
					-- every attempt takes 0.4 s and fails: one player alone is
					-- 3 x 0.4 + 0.5 + 1.0 = 2.7 s; two in series would be 5.4 s
					save = { handoff = function(_s, p) calls[p] += 1; task.wait(0.4); return false end },
					pending = {},
					_handoffFailed = function(_self, p) table.insert(failed, p) end,
				}, { __index = Party })
				local t0 = os.clock()
				local ok = Party._send(self, { a, b }, 1, nil, { from = "test" }, "TEST")
				local took = os.clock() - t0
				t.eq(ok, false, "_send reported a teleport")
				t.eq(calls[a], 3, "attempts for a")
				t.eq(calls[b], 3, "attempts for b")
				t.eq(#failed, 2, "_handoffFailed calls")
				t.assert(took < 4.2, ("handoffs ran one after another (%.1f s)"):format(took))
			end,
		},
		-- ── LIVE BUG 2026-10-11 (docs/LIVE_BUG_2026-10-11.md) ──
		{
			name = "LIVE 1. a lock older than LOCK_STALE is taken at once; a younger one is waited on (the client told) and taken when it goes stale",
			run = function(t)
				local Save = SaveModule()
				t.assert(Save.LOCK_STALE <= 120, "LOCK_STALE is " .. tostring(Save.LOCK_STALE) .. " s: a dead server blocks joins too long")
				t.assert(Save.LOCK_WAIT_CAP > Save.LOCK_STALE, "a join gives up before a dead server's lock can go stale")
				local s, store, _b, world = build(t, { studio = false })
				local plr = fakePlayer(9300040)
				store.data[key(plr)] = { lock = { jobId = OTHER_JOB, at = os.time() - (Save.LOCK_STALE + 5) }, profile = { cash = 40 } }
				s:_load(plr)
				t.eq(store.calls, 1, "a stale lock should be taken on the first try")
				t.eq(#world.kicks, 0, "kicked")
				t.eq(s.profiles[plr.UserId].cash, 40, "cash")
				t.eq(store.data[key(plr)].lock.jobId, "THIS_SERVER_JOB", "lock")
				t.eq(s:stateOf(plr.UserId), "ready", "BS_SaveState after a load")

				local s2, store2, _b2, world2 = build(t, { studio = false })
				local p2 = fakePlayer(9300041)
				store2.data[key(p2)] = { lock = { jobId = OTHER_JOB, at = os.time() - (Save.LOCK_STALE - 30) }, profile = { cash = 41 } }
				local states = {}
				store2.onCall = function(n, k)
					table.insert(states, s2:stateOf(p2.UserId))
					-- the dead server's lock ages past LOCK_STALE while we wait
					if n == 4 then store2.data[k].lock.at = os.time() - (Save.LOCK_STALE + 1) end
				end
				s2:_load(p2)
				t.eq(#world2.kicks, 0, "kicked while a dead server's lock was ageing out")
				t.eq(s2.profiles[p2.UserId] and s2.profiles[p2.UserId].cash, 41, "cash")
				t.eq(store2.calls, 4, "UpdateAsync calls")
				t.eq(states[1], "loading", "state before the first read: " .. t.fmt(states))
				t.eq(states[2], "waiting", "the client was not told about the wait: " .. t.fmt(states))
				t.eq(store2.data[key(p2)].lock.jobId, "THIS_SERVER_JOB", "lock")
				t.eq(s2:stateOf(p2.UserId), "ready", "state after the wait")
			end,
		},
		{
			name = "LIVE 2. a Studio lock (old studio_<n> jobId, or studio = true) and a lock from a wrong future clock never block a live join",
			run = function(t)
				local Save = SaveModule()
				local locks = {
					{ jobId = "studio_123456789", at = os.time() },          -- what the old build left today
					{ jobId = "SOME_STUDIO_JOB", at = os.time(), studio = true },
					{ jobId = OTHER_JOB, at = os.time() + Save.LOCK_FUTURE_SKEW + 600 },
				}
				for i, lock in ipairs(locks) do
					local s, store, _b, world = build(t, { studio = false })
					local plr = fakePlayer(9300050 + i)
					store.data[key(plr)] = { lock = lock, profile = { cash = 50 + i } }
					s:_load(plr)
					t.eq(store.calls, 1, ("lock %d: taken on the first try"):format(i))
					t.eq(#world.kicks, 0, ("lock %d: kicked"):format(i))
					t.eq(s.profiles[plr.UserId].cash, 50 + i, ("lock %d: cash"):format(i))
					t.eq(store.data[key(plr)].lock.jobId, "THIS_SERVER_JOB", ("lock %d: owner"):format(i))
					t.eq(store.data[key(plr)].lock.studio, nil, ("lock %d: a live server's lock is marked studio"):format(i))
				end
				-- a lock a few seconds in the future (ordinary server clock drift) still holds
				t.eq(Save.lockBlocks({ jobId = OTHER_JOB, at = os.time() + 5 }, "ME", os.time()), true, "a slightly-future live lock")
				t.eq(Save.lockBlocks({ jobId = "ME", at = os.time() }, "ME", os.time()), false, "our own lock")
			end,
		},
		{
			name = "LIVE 3. Studio over the live store is READ-ONLY: join, play, award, autosave, teleport, leave, close -- zero writes, lock untouched",
			run = function(t)
				local s, store, backup = build(t, { studio = true, readOnly = true })
				local plr = fakePlayer(9300060)
				local lock = { jobId = OTHER_JOB, at = os.time() - 5 }
				store.data[key(plr)] = { lock = lock, profile = { cash = 61797, settings = { tutorial = 1 }, stats = { runs = 40 } } }
				local rec = store.data[key(plr)]
				s:_load(plr)
				local p = s.profiles[plr.UserId]
				t.assert(p, "no profile")
				t.eq(p.cash, 61797, "the live profile was not read")
				t.eq(p.__readOnly, true, "__readOnly")
				t.eq(s:stateOf(plr.UserId), "readonly", "BS_SaveState")
				t.assert((store.reads or 0) >= 1, "read with GetAsync")
				local v = s:view(plr)
				t.eq(v.persistent, false, "view.persistent")
				t.assert(typeof(v.saveNotice) == "string" and v.saveNotice:find("STUDIO", 1, true), "saveNotice: " .. t.fmt(v.saveNotice))
				t.eq(v.tutorialDue, false, "a veteran was offered the tutorial in Studio")

				s:setSetting(plr, "music", 0.3)
				s:awardRun(plr, { daysSurvived = 3, difficultyId = "Intern", finalBank = 10, partySize = 1 })
				s:tick(10_000)
				t.eq(s:commit(plr), true, "commit (Studio: nothing is really charged)")
				t.eq(s:canCommit(plr), true, "canCommit")
				s:flushAll()
				t.eq(s:handoff(plr), true, "handoff")
				s:_release(plr)
				t.eq(store.calls, 0, "UpdateAsync calls on the live store")
				t.eq(store.writes, 0, "writes to the live store")
				t.eq(backup.writes, 0, "writes to the backup store")
				t.eq(store.data[key(plr)], rec, "the record was replaced")
				t.eq(rec.lock, lock, "the lock was touched")
				t.eq(rec.profile.cash, 61797, "the live cash changed")
			end,
		},
		{
			name = "LIVE 4. Save.new over the REAL store in Studio is read-only by default; an injected store never is",
			run = function(t)
				t.needStudio("Save.new's Studio default")
				if workspace:GetAttribute("BS_StudioWritesLive") == true then
					t.skip("the owner opted in to Studio writes (Workspace.BS_StudioWritesLive)")
				end
				-- passive: no PlayerAdded wiring; GetDataStore makes no request
				local s = SaveModule().new({ passive = true, profileSync = { FireClient = function() end } })
				t.eq(s.readOnly, true, "a Studio Save over the real store can write it")
				local s2 = build(t, { studio = true })
				t.eq(s2.readOnly, false, "an injected (fake) store was made read-only")
			end,
		},
		{
			name = "LIVE 5. a failed load NEVER offers the tutorial; only a positively read, genuinely new profile does",
			run = function(t)
				local s, store = build(t, { studio = false })
				local plr = fakePlayer(9300070)
				store.data[key(plr)] = { profile = { cash = 61797, settings = { tutorial = 1 }, stats = { runs = 40 } } }
				store.failNext = 999
				s:_load(plr)
				local v = s:view(plr)
				t.eq(v.loaded, true, "precondition: a failed load still opens a (blank) menu")
				t.eq(v.settings.tutorial, 0, "precondition: the blank has tutorial = 0")
				t.eq(v.tutorialDue, false, "a FAILED load offered the first-run tutorial")
				t.eq(s:stateOf(plr.UserId), "failed", "BS_SaveState")

				-- a live server whose store is gone: blank, unsaved, no tutorial
				local s2 = build(t, { studio = false })
				s2.live = false
				local p2 = fakePlayer(9300071)
				s2:_load(p2)
				t.eq(s2.profiles[p2.UserId].__noSave, true, "a live server without a store ran a blank profile as real")
				t.eq(s2:view(p2).tutorialDue, false, "in-memory live: tutorial offered")

				local s3, store3 = build(t, { studio = false })
				local p3 = fakePlayer(9300072)
				store3.data[key(p3)] = { profile = { cash = 10, stats = { runs = 3 } } } -- no tutorial flag at all
				s3:_load(p3)
				t.eq(s3:view(p3).tutorialDue, false, "a player with runs but no flag was offered the tutorial")
				local p4 = fakePlayer(9300073)
				s3:_load(p4) -- nothing stored: brand new
				t.eq(s3:view(p4).tutorialDue, true, "a brand-new player was NOT offered the tutorial")
				s3:setSetting(p4, "tutorial", 1)
				t.eq(s3:view(p4).tutorialDue, false, "offered again after seeing it")
				s3:setSetting(p3, "tutorialAgain", 1)
				t.eq(s3:view(p3).tutorialDue, true, "the dev panel's replay flag")
				s3:setSetting(p3, "tutorial", 1)
				t.eq(s3.profiles[p3.UserId].settings.tutorialAgain, 0, "seeing it did not clear the replay flag")
				t.assert(s3:view(fakePlayer(9300074)).tutorialDue ~= true, "a player with no profile yet was offered it")
			end,
		},
		{
			name = "LIVE 6. a failed load is retried behind the scenes: the real profile replaces the blank one",
			run = function(t)
				local s, store = build(t, { studio = false })
				local plr = fakePlayer(9300080)
				store.data[key(plr)] = { profile = { cash = 777, settings = { tutorial = 1 }, stats = { runs = 5 } } }
				store.failNext = SaveModule().LOAD_RETRIES -- exactly the first load's tries
				s:_load(plr)
				local p = s.profiles[plr.UserId]
				t.eq(p.__noSave, nil, "still the blank profile")
				t.eq(p.cash, 777, "cash after the recovery")
				t.eq(s:stateOf(plr.UserId), "ready", "BS_SaveState after the recovery")
				t.eq(store.data[key(plr)].lock.jobId, "THIS_SERVER_JOB", "lock")
				t.eq(s:view(plr).saveNotice, nil, "the failed-load notice stayed up")
				t.eq(s:view(plr).tutorialDue, false, "tutorial offered after the recovery")
			end,
		},
		{
			name = "LIVE 7. release on leave, teleport and close clears the lock; the heartbeat keeps a living lock young",
			run = function(t)
				local Save = SaveModule()
				t.assert(Save.AUTOSAVE_INTERVAL * 2 < Save.LOCK_STALE, "two heartbeats must fit inside LOCK_STALE")
				local s, store = build(t, { studio = false })
				local a, b, c = fakePlayer(9300090), fakePlayer(9300091), fakePlayer(9300092)
				s:_load(a); s:_load(b); s:_load(c)
				for _, p in ipairs({ a, b, c }) do
					t.eq(store.data[key(p)].lock.jobId, "THIS_SERVER_JOB", "locked at join")
				end
				s:_release(a) -- PlayerRemoving
				t.eq(store.data[key(a)].lock, nil, "PlayerRemoving left the lock")
				t.eq(s.profiles[a.UserId], nil, "profile kept after leaving")
				t.eq(s:handoff(b), true, "teleport handoff")
				t.eq(store.data[key(b)].lock, nil, "the teleport handoff left the lock")
				s:flushAll() -- BindToClose
				t.eq(store.data[key(c)].lock, nil, "BindToClose left the lock")

				local s2, store2 = build(t, { studio = false })
				local d = fakePlayer(9300093)
				s2:_load(d)
				store2.data[key(d)].lock.at = os.time() - 60
				s2:tick(Save.AUTOSAVE_INTERVAL + 6) -- one round (jitter is under 6 s)
				t.assert(os.time() - store2.data[key(d)].lock.at < 5, "the heartbeat did not refresh the lock")
			end,
		},
		{
			name = "LIVE 8. an opt-in Studio WRITER marks its lock; a live server takes it, and Studio's later write is refused",
			run = function(t)
				local sStudio, store = build(t, { studio = true })
				local plr = fakePlayer(9300100)
				sStudio:_load(plr)
				t.eq(store.data[key(plr)].lock.studio, true, "a Studio lock is not marked")
				local live, _st, _b, world = build(t, { studio = false, store = store, jobId = "LIVE_JOB" })
				live:_load(plr)
				t.eq(#world.kicks, 0, "the live join was refused because of a Studio lock")
				t.eq(store.data[key(plr)].lock.jobId, "LIVE_JOB", "the live server did not take the Studio lock")
				sStudio.profiles[plr.UserId].cash = 123456
				t.eq(sStudio:_write(plr.UserId, false), false, "Studio wrote over the live session")
				t.eq(store.data[key(plr)].lock.jobId, "LIVE_JOB", "lock owner after Studio's write")
				t.assert(store.data[key(plr)].profile.cash ~= 123456, "Studio's cash reached the live record")
			end,
		},
		{
			name = "LIVE 9. the lock-refused kick says it is a save problem, not a ban",
			run = function(t)
				local msg = SaveModule().LOCKED_MESSAGE
				t.assert(msg:find("STONK STREET", 1, true), "the kick does not say which game: " .. msg)
				t.assert(msg:lower():find("not a ban", 1, true), "the kick does not say it is not a ban: " .. msg)
				t.assert(msg:find("Rejoin", 1, true), "the kick does not say what to do: " .. msg)
			end,
		},
	},
}
