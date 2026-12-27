--!nonstrict
--[[
	Analytics (S3, 2026-10-05) — Services/Analytics.luau over a FAKE
	AnalyticsService: a table that records every call. Each test builds a
	private instance (Analytics.new) with a fake clock and fake players, so
	nothing here touches the live singleton, the real service or a profile.
	The last test only reads the live install (Studio mode, INFO rows).
]]

local ServerScriptService = game:GetService("ServerScriptService")

local function A()
	return require(ServerScriptService.Server.Services.Analytics)
end

local function fakeService(throws: boolean?)
	local svc = { calls = {} }
	local function rec(name)
		return function(self, ...)
			if throws then error("fake AnalyticsService is down") end
			table.insert(self.calls, { method = name, args = table.pack(...) })
		end
	end
	for _, m in ipairs({ "LogOnboardingFunnelStepEvent", "LogFunnelStepEvent", "LogEconomyEvent",
		"LogProgressionEvent", "LogCustomEvent" }) do
		svc[m] = rec(m)
	end
	return svc
end

local function fakePlayer(id: number, name: string)
	return { UserId = id, Name = name, DisplayName = name, Parent = true }
end

local function fakePlayers(list)
	local P = { list = list }
	function P:GetPlayers() return self.list end
	function P:FindFirstChild(n)
		for _, p in ipairs(self.list) do if p.Name == n then return p end end
		return nil
	end
	return P
end

-- opts: { players, studio, throws, isNew, config }
local function make(t, opts)
	local o = opts or {}
	local svc = fakeService(o.throws)
	local now = { t = 1000 }
	local list = o.players or { fakePlayer(1, "Alice") }
	local cfg = { STUDIO_LOG = false, TUTORIAL_STEPS = 7 }
	for k, v in pairs(o.config or {}) do cfg[k] = v end
	local inst = A().new({
		service = svc,
		studio = o.studio == true,
		clock = function() return now.t end,
		players = fakePlayers(list),
		isNew = o.isNew,
		config = cfg,
		print = function() end,
	})
	return inst, svc, now, list
end

local function callsOf(svc, method)
	local out = {}
	for _, c in ipairs(svc.calls) do if c.method == method then table.insert(out, c) end end
	return out
end

local function fakeRound(t, roster)
	return { day = 0, roster = roster or { "Alice" }, difficulty = { id = "NORMAL" }, devTainted = false }
end

return {
	suite = "Analytics",
	order = 97,
	tests = {
		{
			name = "funnel: every onboarding step once, numbered in order, names stable",
			run = function(t)
				local inst, svc, _, list = make(t)
				local plr = list[1]
				local P = t.Config.PHASE
				local round = fakeRound(t)
				inst.round = round
				inst:onboard(plr, "joined")
				inst:onClient(plr, { kind = "step", step = "menu" })
				inst:onClient(plr, { kind = "step", step = "tutorial_start" })
				for k = 1, 7 do
					inst:onClient(plr, { kind = "step", step = "tutorial", n = k })
					inst:onClient(plr, { kind = "step", step = "tutorial", n = k })   -- repeats (5/7, 6/7 show twice)
				end
				inst:onClient(plr, { kind = "step", step = "tutorial_end", skipped = false })
				round.day = 1
				inst:onPhase(P.PREP, { newRun = true })
				inst:tradeOpened("Alice", "BTC", 10, 100)
				inst:tradeOpened("Alice", "BTC", 10, 100)
				inst:tradeClosed({ position = { openedBy = "Alice", leverage = 10 }, liquidated = false })
				inst:onPhase(P.TRADING, {})
				inst:onPhase(P.SHOP, {})
				round.day = 2
				inst:onPhase(P.PREP, {})
				inst:onPhase(P.SHOP, {})

				local steps = callsOf(svc, "LogOnboardingFunnelStepEvent")
				t.eq(#steps, 15, "onboarding events (3 + 7 tutorial + 5)")
				local names = A().STEP_NAMES(7)
				for i, c in ipairs(steps) do
					t.eq(c.args[1], plr, "step " .. i .. " player")
					t.eq(c.args[2], i, "step number in order")
					t.eq(c.args[3], names[i], "step " .. i .. " name")
				end
				t.eq(steps[11].args[3], "Tutorial Finished", "after the 7 tutorial steps")
				t.eq(steps[15].args[3], "Day 1 Survived", "the last step")
				t.log("steps: " .. table.concat(names, " > "))
			end,
		},
		{
			name = "funnel: skipped tutorial says so; out-of-range tutorial steps are dropped",
			run = function(t)
				local inst, svc, _, list = make(t)
				local plr = list[1]
				inst:onClient(plr, { kind = "step", step = "tutorial", n = 0 })
				inst:onClient(plr, { kind = "step", step = "tutorial", n = 8 })
				inst:onClient(plr, { kind = "step", step = "tutorial", n = 2.5 })
				inst:onClient(plr, { kind = "step", step = "tutorial_end", skipped = true })
				local steps = callsOf(svc, "LogOnboardingFunnelStepEvent")
				t.eq(#steps, 1, "only the finish")
				t.eq(steps[1].args[2], 11, "Tutorial Finished is step 11 with 7 tutorial steps")
				local f = steps[1].args[4]
				t.assert(typeof(f) == "table", "custom fields")
				local v
				for _, x in pairs(f) do v = x end
				t.eq(v, "Skipped", "outcome field")
			end,
		},
		{
			name = "funnel: veterans send nothing; an unknown profile counts as new",
			run = function(t)
				local vet, svc = make(t, { isNew = function() return false end })
				vet:onboard({ UserId = 9, Name = "Vet" }, "joined")
				vet:onboard({ UserId = 9, Name = "Vet" }, "trade")
				t.eq(#svc.calls, 0, "a veteran's onboarding")
				local unk, svc2 = make(t, { isNew = function() return nil end })
				unk:onboard({ UserId = 10, Name = "Unk" }, "joined")
				t.eq(#svc2.calls, 1, "an unloaded profile is treated as new")
			end,
		},
		{
			name = "client channel: junk is rejected without throwing",
			run = function(t)
				local inst, svc, _, list = make(t)
				local plr = list[1]
				local junk = { nil, 5, "x", {}, { kind = "nope" }, { kind = "step" }, { kind = "step", step = "first_trade" },
					{ kind = "step", step = 12 }, { kind = "error" }, { kind = "error", message = 7 },
					{ kind = "step", step = "tutorial", n = "1" .. string.rep("9", 400) } }
				for i = 1, 11 do inst:onClient(plr, junk[i]) end
				inst:onClient(nil, { kind = "step", step = "menu" })
				inst:onClient({ Name = "noUserId" }, { kind = "step", step = "menu" })
				t.eq(#svc.calls, 0, "nothing reached the service")
				t.assert(inst.stats.clientRejected >= 10, "rejections counted: " .. inst.stats.clientRejected)
				-- a client may not claim server-side steps
				inst:onClient(plr, { kind = "step", step = "trade" })
				inst:onClient(plr, { kind = "step", step = "day1" })
				t.eq(#svc.calls, 0, "server steps cannot come from the client")
				-- the per-session step cap
				local capped = make(t, { config = { CLIENT_STEPS_SESSION = 3 } })
				for _ = 1, 10 do capped:onClient(plr, { kind = "step", step = "menu" }) end
				t.eq(capped.client[plr.UserId].steps, 3, "steps stop at the session cap")
			end,
		},
		{
			name = "budget: (120 + 20 x CCU) x share per minute; custom events get only their share",
			run = function(t)
				local players = {}
				for i = 1, 5 do table.insert(players, fakePlayer(i, "P" .. i)) end
				local inst, svc, now = make(t, { players = players,
					config = { BUDGET_SHARE = 0.5, OPTIONAL_SHARE = 0.5, CUSTOM_PER_MIN = 1000 } })
				local full = math.floor((120 + 20 * 5) * 0.5)          -- 110
				local opt = math.floor(full * 0.5)                       -- 55
				t.eq(inst:_budget(false), full, "full budget")
				t.eq(inst:_budget(true), opt, "custom share")
				for i = 1, 200 do inst:custom(players[(i % 5) + 1], "Stunt", 1, "X") end
				t.eq(#svc.calls, opt, "custom events stop at their share")
				for i = 1, 200 do inst:cashSource(players[(i % 5) + 1], 10, 10, "Gameplay", "RunPayout") end
				t.eq(#svc.calls, full, "essential events use the rest, then stop")
				t.assert(inst.stats.dropped > 0, "drops counted")
				now.t += 61
				inst:cashSource(players[1], 10, 10, "Gameplay", "RunPayout")
				t.eq(#svc.calls, full + 1, "a minute later the window has room again")
			end,
		},
		{
			name = "custom: one player, one name, CUSTOM_PER_MIN a minute; names are a fixed list",
			run = function(t)
				local inst, svc, now, list = make(t, { config = { CUSTOM_PER_MIN = 3 } })
				local plr = list[1]
				for _ = 1, 10 do inst:custom(plr, "Liquidation", 10, "x10") end
				t.eq(#svc.calls, 3, "capped per minute")
				inst:custom(plr, "Arrest", 1)
				t.eq(#svc.calls, 4, "another name has its own cap")
				t.eq(inst:custom(plr, "SomethingNew", 1), false, "an unlisted name is refused")
				now.t += 60
				inst:custom(plr, "Liquidation", 10, "x10")
				t.eq(#svc.calls, 5, "the cap rolls over")
				local c = svc.calls[1]
				t.eq(c.method, "LogCustomEvent", "method")
				t.eq(c.args[2], "Liquidation", "event name")
				t.eq(c.args[3], 10, "value")
			end,
		},
		{
			name = "errors: one bug is one signature; deduped, re-sent with its new count, kept in the ring",
			run = function(t)
				local inst, svc, now = make(t, { config = { ERROR_REPEAT_S = 600, ERROR_PER_MIN = 6 } })
				for i = 1, 100 do
					inst:reportError("server", ("Workspace.Desk%d.Script:12: attempt to index nil with 'X'"):format(i),
						"trace", "ServerScriptService.Server.Services.Foo")
				end
				local sent = callsOf(svc, "LogCustomEvent")
				t.eq(#sent, 1, "100 occurrences, one event")
				t.eq(sent[1].args[2], "ServerError", "name")
				t.eq(sent[1].args[3], 1, "value = occurrences since the last send")
				t.eq(#inst.ring, 1, "consecutive repeats collapse in the ring")
				t.eq(inst.ring[1].n, 100, "ring count")
				now.t += 601
				inst:reportError("server", "Workspace.Desk1.Script:12: attempt to index nil with 'X'", "", "ServerScriptService.Server.Services.Foo")
				sent = callsOf(svc, "LogCustomEvent")
				t.eq(#sent, 2, "re-sent after the repeat window")
				t.eq(sent[2].args[3], 100, "with the 100 new occurrences")
				-- per-minute cap across distinct errors
				for i = 1, 20 do inst:reportError("server", "distinct error " .. string.rep("z", i), "", "S") end
				sent = callsOf(svc, "LogCustomEvent")
				t.eq(#sent, 2 + 5, "ERROR_PER_MIN (6) in the minute, one already used")
				local lines = inst:errorLines(5)
				t.assert(lines:find("SERVER", 1, true) ~= nil, "errorLines reads back: " .. lines)
				t.log(lines)
			end,
		},
		{
			name = "errors: a client is capped per minute and per session; nobody to log against keeps it local",
			run = function(t)
				local inst, svc, now, list = make(t, { config = { CLIENT_ERR_PER_MIN = 2, CLIENT_ERR_SESSION = 3, ERROR_PER_MIN = 100 } })
				local plr = list[1]
				for i = 1, 5 do inst:onClient(plr, { kind = "error", message = "boom " .. string.rep("q", i), script = "Players.Alice.PlayerScripts.X" }) end
				t.eq(inst.stats.errors, 2, "two a minute")
				now.t += 61
				for i = 1, 5 do inst:onClient(plr, { kind = "error", message = "bang " .. string.rep("q", i) }) end
				t.eq(inst.stats.errors, 3, "three a session")
				local sent = callsOf(svc, "LogCustomEvent")
				t.eq(sent[1].args[2], "ClientError", "client errors are ClientError")
				local empty = make(t, { players = {} })
				empty:reportError("server", "lonely", "", "S")
				t.eq(#empty.ring, 1, "kept in the ring with no player online")
				t.eq(empty.errSigsSent, 0, "and not sent")
			end,
		},
		{
			name = "studio: nothing reaches the service; the debug log has every would-be event",
			run = function(t)
				local inst, svc, _, list = make(t, { studio = true })
				inst:onboard(list[1], "joined")
				inst:cashSink(list[1], 50, 10, "Shop", "HAT_1", "hat")
				inst:custom(list[1], "Stunt", 1, "PARTY")
				t.eq(#svc.calls, 0, "the fake service was never called")
				t.eq(#inst.debugLog, 3, "debug log")
				t.eq(inst.stats.studio, 3, "counted as Studio")
				local off = make(t, { config = { ENABLED = false } })
				off:onboard(list[1], "joined")
				t.eq(#off.debugLog + #off.sent, 0, "ENABLED = false is silent")
			end,
		},
		{
			name = "a throwing AnalyticsService never throws out of the module",
			run = function(t)
				local inst, _, _, list = make(t, { throws = true })
				local ok = pcall(function()
					inst:onboard(list[1], "joined")
					inst:cashSource(list[1], 5, 5, "Gameplay", "RunPayout")
					inst:custom(list[1], "Bail", 100)
					inst:reportError("server", "x", "", "S")
				end)
				t.assert(ok, "no error escaped")
				t.eq(inst.stats.failed, 4, "each failure counted")
				-- the module-level hooks swallow even a bad argument
				local okHook = pcall(function()
					A().cashSource(nil, "not a number", {}, nil, nil)
					A().tradeOpened(nil)
					A().eventFired(12345)
				end)
				t.assert(okHook, "hooks never throw")
			end,
		},
		{
			name = "progression: start at PREP, complete at SHOP and CASHOUT, fail at COLLAPSE; tainted runs are silent",
			run = function(t)
				local inst, svc = make(t, { players = { fakePlayer(1, "Alice"), fakePlayer(2, "Bob") }, isNew = function() return false end })
				local P = t.Config.PHASE
				local round = fakeRound(t, { "Alice", "Bob" })
				inst.round = round
				round.day = 1
				inst:onPhase(P.PREP, { newRun = true })
				inst:onPhase(P.SHOP, {})
				round.day = 2
				inst:onPhase(P.PREP, {})
				inst:onPhase(P.COLLAPSE, { ending = "FBI_BOAT", daysSurvived = 1 })
				local prog = callsOf(svc, "LogProgressionEvent")
				t.eq(#prog, 8, "4 beats x 2 players")
				t.eq(prog[1].args[2], "Run NORMAL", "path per difficulty")
				t.eq(prog[1].args[4], 1, "level = day")
				t.eq(prog[1].args[5], "Day 1", "level name")
				local fail = prog[7]
				t.eq(tostring(fail.args[3]):find("Fail", 1, true) ~= nil, true, "status Fail")
				local hasBoat = false
				for _, v in pairs(fail.args[6] or {}) do if v == "FBI_BOAT" then hasBoat = true end end
				t.assert(hasBoat, "the high-heat collapse is named in a field")
				local ended = callsOf(svc, "LogCustomEvent")
				t.eq(#ended, 2, "RunEnded per player")
				t.eq(ended[1].args[2], "RunEnded", "name")
				t.eq(ended[1].args[3], 1, "value = days survived")
				local n = #svc.calls
				round.devTainted = true
				inst:onPhase(P.PREP, { newRun = true })
				inst:onPhase(P.COLLAPSE, { ending = "COLLAPSE" })
				inst:tradeClosed({ position = { openedBy = "Alice", leverage = 50 }, liquidated = true })
				inst:eventFired("SNEEZE", 1)
				t.eq(#svc.calls, n, "a dev-tainted run sends nothing")
			end,
		},
		{
			name = "economy: Cash source and sink, FirmBank, Robux — shapes and refusals",
			run = function(t)
				local inst, svc, _, list = make(t)
				local plr = list[1]
				inst:cashSource(plr, 400, 1400, "Gameplay", "RunPayout", "NORMAL")
				inst:cashSource(plr, 0, 1400, "Gameplay", "RunPayout")      -- nothing earned: no event
				inst:cashSink(plr, 250, 1150, "Shop", "SUIT_NAVY", "outfit")
				inst:firmSpend("Alice", "PUMP_KIT", 5000, 20000, "shady")
				inst:firmSpend("Nobody", "PUMP_KIT", 5000, 20000, "shady")  -- not a player: no event
				inst:robux(plr, "PROD_SNACK", 25, "product")
				local eco = callsOf(svc, "LogEconomyEvent")
				t.eq(#eco, 4, "four events")
				t.eq(eco[1].args[3], "Cash", "currency")
				t.eq(eco[1].args[4], 400, "amount")
				t.eq(eco[1].args[5], 1400, "ending balance")
				t.eq(eco[1].args[7], "RunPayout", "sku")
				t.eq(eco[2].args[7], "SUIT_NAVY", "sink sku")
				t.eq(eco[3].args[3], "FirmBank", "the in-run bank is its own resource")
				t.eq(eco[4].args[3], "Robux", "robux")
				t.eq(eco[4].args[7], "PROD_SNACK", "robux sku")
				t.assert(tostring(eco[4].args[6]):find("IAP", 1, true) ~= nil, "transaction type IAP")
				t.assert(tostring(eco[1].args[2]):find("Source", 1, true) ~= nil, "flow Source")
				t.assert(tostring(eco[2].args[2]):find("Sink", 1, true) ~= nil, "flow Sink")
			end,
		},
		{
			name = "random events, stunts, liquidations, arrests, bail, passes at join",
			run = function(t)
				local inst, svc, _, list = make(t)
				local plr = list[1]
				inst.round = fakeRound(t)
				inst.round.day = 3
				inst:eventFired("SNEEZE", 1)
				inst:eventFired("STUNT_PARTY", 0)                 -- stunts are logged by Stunts itself
				inst:stuntUsed(plr, "PARTY")
				inst:tradeClosed({ position = { openedBy = "Alice", leverage = 50 }, liquidated = true })
				inst:arrestStep("cuff", { target = "Alice" })      -- only "jail" counts
				inst:arrestStep("jail", { target = "Alice", cause = "pump" })
				inst:arrestStep("release", { target = "Alice" })   -- no bail: not logged
				inst:arrestStep("release", { target = "Bob", bailedBy = "Alice", paid = 4000 })
				inst:passesAtJoin(plr, { PASS_WARDROBE = true, PASS_LOADOUT = true })
				local names = {}
				for _, c in ipairs(callsOf(svc, "LogCustomEvent")) do
					names[c.args[2]] = (names[c.args[2]] or 0) + 1
				end
				t.eq(names.RandomEvent, 1, "RandomEvent")
				t.eq(names.Stunt, 1, "Stunt")
				t.eq(names.Liquidation, 1, "Liquidation")
				t.eq(names.Arrest, 1, "Arrest")
				t.eq(names.Bail, 1, "Bail")
				t.eq(names.PassOwnedAtJoin, 2, "one per pass owned")
			end,
		},
		{
			name = "live: installed in this server, Studio sends nothing, INFO rows answer",
			run = function(t)
				local a = t.svc.analytics
				if not a then t.skip("Analytics is not installed in this server (Main's S3 block)") end
				t.eq(a.installed, true, "installed")
				if t.studio then t.eq(a.studio, true, "Studio mode in Studio") end
				t.eq(a.stats.sent, 0, "nothing sent from Studio")
				local dp = t.svc.devPanel
				if dp and dp.byId then
					t.assert(dp.byId["info.errors"], "INFO · ERROR LOG")
					t.assert(dp.byId["info.analytics"], "INFO · ANALYTICS")
					local ok, text = dp.byId["info.errors"].run(dp, nil, nil)
					t.eq(ok, true, "ERROR LOG runs")
					t.log(text)
				end
				t.log(a:describe())
			end,
		},
	},
}
