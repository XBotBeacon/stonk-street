--!nonstrict
--[[
	RemoteFuzz — S1 (2026-10-05). Junk at every client->server remote.

	A server cannot fire OnServerEvent at itself, so every handler is
	registered in Services/RemoteGuard.handlers by name, EXACTLY as it is
	connected, and this suite calls those with the real player and junk:
	wrong types, NaN, ±inf, huge numbers, 100 KB strings, Instances, other
	players' position ids, unknown enums, and spam.

	Every case asserts:
	  * nothing escaped as an error (the handlers pcall; the suite listens
	    to LogService for "handler errored" / "request failed" lines);
	  * nothing changed: Bank balance (and it is still FINITE), Heat, the
	    open positions, the player's Cash / cosmetics / receipts, the phase,
	    the player's lobby;
	  * spam is cut to the remote's burst.

	It never sends a VALID action (no closeAll, no create, no real dev
	action id): only payloads that must be refused. It runs inside a
	dev-tainted run (t.startRun), so nothing it could touch pays out.

	WRITTEN 2026-10-05, NOT YET RUN IN STUDIO (the owner was playtesting).
]]

local LogService = game:GetService("LogService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local NAN = 0 / 0
local HUGE = math.huge
local LONG = string.rep("x", 100_000)

-- junk scalars, in the shapes a forged client could send
local function scalars()
	return { NAN, HUGE, -HUGE, -1, 0, 1e308, -1e308, 2 ^ 53, 0.5, "", LONG, "1e999", "nan", true, false,
		{}, { 1, 2, 3 }, Workspace, Vector3.new(NAN, NAN, NAN), Vector3.new(HUGE, 0, 0) }
end

local function guard()
	return require(ServerScriptService.Server.Services.RemoteGuard)
end

local function finite(n)
	return typeof(n) == "number" and n == n and n < HUGE and n > -HUGE
end

-- everything a junk request must not move
local function snapshot(t, plr)
	local svc = t.svc
	local s = {}
	if svc.bank then s.bank = svc.bank:balance() end
	if svc.heat then s.heat = svc.heat.value end
	if svc.trade then
		local n = 0
		for _ in pairs(svc.trade.open) do n += 1 end
		s.open = n
	end
	if svc.round then s.phase = svc.round.phase end
	if svc.party then s.lobby = svc.party.byPlayer[plr.UserId] end
	local p = svc.save and svc.save:get(plr)
	if p then
		s.cash = p.cash
		local c, r = 0, 0
		for _ in pairs(p.cosmetics) do c += 1 end
		for _ in pairs(p.receipts or {}) do r += 1 end
		s.cosmetics, s.receipts = c, r
		s.plate = p.plate
	end
	return s
end

local function same(t, before, after, label)
	for k, v in pairs(before) do
		t.eq(after[k], v, label .. ": " .. k .. " changed")
	end
	if after.bank ~= nil then
		t.assert(finite(after.bank), label .. ": Bank is not finite: " .. tostring(after.bank))
	end
end

-- watch the log for anything that escaped a handler
local function errorWatch(t)
	local seen = {}
	t.connect(LogService.MessageOut, function(msg, kind)
		if kind == Enum.MessageType.MessageError
			or (kind == Enum.MessageType.MessageWarning and (msg:find("handler errored", 1, true)
				or msg:find("request failed", 1, true)))
		then
			table.insert(seen, msg)
		end
	end)
	return function(label)
		t.wait(0.1) -- MessageOut is deferred
		t.eq(#seen, 0, label .. " raised: " .. tostring(seen[1]))
		table.clear(seen)
	end
end

-- call the REAL handler `name` once per payload, buckets reset each call so
-- the payload is actually looked at (not just rate-dropped)
local function fire(t, name, plr, payloads, check, label)
	local G = guard()
	local h = G.handlers[name]
	if not h then t.fail(name .. " has no handler in RemoteGuard.handlers (not exposed, or its service failed to load)") end
	for i, payload in ipairs(payloads) do
		G.forget(plr)
		local before = snapshot(t, plr)
		local ok, err = pcall(h, plr, payload)
		t.assert(ok, ("%s payload %d threw: %s"):format(name, i, tostring(err)))
		same(t, before, snapshot(t, plr), ("%s payload %d"):format(name, i))
	end
	check(label or name)
end

-- tables with every junk scalar in `field` (and the other fields fixed)
local function each(base, field)
	local out = {}
	for _, v in ipairs(scalars()) do
		local p = table.clone(base)
		p[field] = v
		table.insert(out, p)
	end
	return out
end

local function concat(...)
	local out = {}
	for _, list in ipairs({ ... }) do
		for _, v in ipairs(list) do table.insert(out, v) end
	end
	return out
end

return {
	suite = "RemoteFuzz",
	order = 97,
	tests = {
		{
			name = "every client->server remote has a handler registered in RemoteGuard",
			run = function(t)
				local G = guard()
				for _, name in ipairs({ "TradeRequest", "ShopPurchase", "ShopRequest", "ChairSpin", "PhoneCallReply",
					"InteractRequest", "MechanicsEvent", "StuntRequest", "PartyRequest", "PartyQuery",
					"PurchaseQuery", "DevRequest" })
				do
					t.assert(typeof(G.handlers[name]) == "function", name .. " is not exposed")
					t.assert(G.LIMITS[name] ~= nil, name .. " has no rate limit row")
				end
			end,
		},
		{
			name = "TradeRequest: NaN / inf / wrong-type margin, leverage, asset, side never open, never move the Bank",
			timeout = 60,
			run = function(t)
				local plr = t.needPlayer()
				t.startRun()
				local check = errorWatch(t)
				local asset = t.Config.ASSETS[1].id
				local good = { action = "open", asset = asset, side = 1, margin = 1_000, leverage = 2 }
				local payloads = concat(
					each(good, "margin"), each(good, "leverage"), each(good, "asset"), each(good, "side"),
					{ { action = "open", asset = asset, side = 1, margin = NAN, leverage = NAN },
					  { action = "open", asset = asset, side = 1, margin = 0 / 0, leverage = 2 },
					  { action = "open", asset = asset, side = NAN, margin = 1_000, leverage = 2 } },
					each({ action = "close" }, "id"),
					each({ action = "bail" }, "target"),
					each({}, "action"),
					scalars())
				-- `good` with junk in one field is junk, but a few junk values
				-- are legal numbers (0.5 margin floors to 0, 1e308 is refused by
				-- the Bank); none may open a position or move money.
				fire(t, "TradeRequest", plr, payloads, check)
			end,
		},
		{
			name = "TradeRequest: another player's position id is refused and stays open",
			timeout = 60,
			run = function(t)
				local plr = t.needPlayer()
				t.startRun()
				local check = errorWatch(t)
				local trade = t.needService("trade")
				local pos, err = trade:openPosition("FUZZ_OTHER", t.Config.ASSETS[1].id, 1, 1_000, 5)
				t.assert(pos, "could not open the other player's position: " .. tostring(err))
				t.cleanup(function()
					if trade.open[pos.id] then trade:closePosition(pos.id) end
				end)
				fire(t, "TradeRequest", plr, {
					{ action = "close", id = pos.id },
					{ action = "close", id = tostring(pos.id) },
					{ action = "close", id = pos.id + 0.5 },
				}, check)
				t.assert(trade.open[pos.id] ~= nil, "the other player's position was closed")
			end,
		},
		{
			name = "TradeRequest spam: one burst gets through, the rest are dropped",
			run = function(t)
				local plr = t.needPlayer()
				local G = guard()
				G.forget(plr)
				local admitted = 0
				for _ = 1, 200 do
					if G.allow(plr, "TradeRequest") then admitted += 1 end
				end
				t.assert(admitted <= G.LIMITS.TradeRequest.burst + 1,
					("200 requests in one frame admitted %d (burst %d)"):format(admitted, G.LIMITS.TradeRequest.burst))
				G.forget(plr)
			end,
		},
		{
			name = "the shop remotes: junk items, junk params, junk actions",
			timeout = 60,
			run = function(t)
				local plr = t.needPlayer()
				t.startRun()
				local check = errorWatch(t)
				local payloads = concat(
					each({ action = "buy" }, "item"),
					each({ action = "use", item = "SPOOF_BOT", params = { asset = NAN, side = NAN } }, "item"),
					each({ action = "use", item = "SPOOF_BOT" }, "params"),
					each({ item = "NOPE" }, "action"),
					scalars())
				fire(t, "ShopPurchase", plr, payloads, check, "ShopPurchase")
				fire(t, "ShopRequest", plr, payloads, check, "ShopRequest")
			end,
		},
		{
			name = "ChairSpin, PhoneCallReply, StuntRequest: junk is dropped",
			timeout = 60,
			run = function(t)
				local plr = t.needPlayer()
				t.startRun()
				local check = errorWatch(t)
				fire(t, "ChairSpin", plr, scalars(), check)
				fire(t, "PhoneCallReply", plr, concat(
					each({ act = "FOLLOW" }, "id"), each({ id = 1 }, "act"), scalars()), check)
				fire(t, "StuntRequest", plr, concat(
					each({ action = "fire" }, "line"), each({}, "action"), scalars()), check)
			end,
		},
		{
			name = "InteractRequest and MechanicsEvent: junk kinds, slots, acts, aims, tokens, beats, emote ids",
			timeout = 60,
			run = function(t)
				local plr = t.needPlayer()
				t.startRun()
				local check = errorWatch(t)
				fire(t, "InteractRequest", plr, concat(
					each({}, "kind"),
					each({ kind = "HOOP", act = "shoot" }, "slot"),
					each({ kind = "HOOP", slot = 1 }, "act"),
					each({ kind = "HOOP", slot = 1, act = "shoot" }, "held"), -- HOOP v2 (2026-10-14): the timed release
					each({ kind = "HOOP", slot = 1, act = "charge" }, "held"),
					each({ kind = "PUTT", act = "use" }, "slot"),          -- PUTT (2026-10-15): the desk putt
					each({ kind = "PUTT", slot = 1 }, "act"),
					each({ kind = "PUTT", slot = 1, act = "putt" }, "held"),
					each({ kind = "PUTT", slot = 1, act = "charge" }, "held"),
					-- MINI GOLF (2026-10-16): THE BACK NINE (NaN / inf aims, a string held, a huge `at`)
					each({ kind = "GOLF", slot = 1 }, "act"),
					each({ kind = "GOLF_BALL", slot = 2 }, "act"),
					each({ kind = "GOLF_BALL", slot = 2, act = "stroke", held = 0.5, at = 0 }, "aim"),
					each({ kind = "GOLF_BALL", slot = 2, act = "stroke", aim = 0, at = 0 }, "held"),
					each({ kind = "GOLF_BALL", slot = 2, act = "stroke", aim = 0, held = 0.5 }, "at"),
					{ { kind = "GOLF_BALL", slot = 2, act = "stroke", aim = 0 / 0, held = "0.5", at = 1e300 },
					  { kind = "GOLF_BALL", slot = 2, act = "stroke", aim = math.huge, held = -1, at = -math.huge },
					  { kind = "GOLF", slot = 1, act = "quit" } },
					-- PAPER TOSS (2026-10-22): junk holds, bins and aims on a toss
					each({ kind = "TOSS", slot = 1 }, "act"),
					each({ kind = "TOSS", slot = 1, act = "toss", bin = 1, aim = 0 }, "held"),
					each({ kind = "TOSS", slot = 1, act = "toss", held = 0.6, aim = 0 }, "bin"),
					each({ kind = "TOSS", slot = 1, act = "toss", held = 0.6, bin = 1 }, "aim"),
					{ { kind = "TOSS", slot = 1, act = "charge" }, { kind = "TOSS", slot = 1, act = "toss", held = 0 / 0, bin = math.huge, aim = -math.huge } },
					scalars()), check)
				fire(t, "MechanicsEvent", plr, concat(
					each({}, "kind"),
					each({ kind = "gg_say" }, "token"),
					each({ kind = "vera_follow" }, "token"),
					each({ kind = "chant_hit" }, "beat"),
					each({ kind = "emote" }, "id"),
					scalars()), check)
			end,
		},
		{
			name = "PartyRequest / PartyQuery / PurchaseQuery: junk actions and profile edits never touch the profile",
			timeout = 90,
			run = function(t)
				local plr = t.needPlayer()
				local check = errorWatch(t)
				local party = t.needService("party")
				-- the join budget is per player and shared; give this test a clean one
				if party.joinBudget then party.joinBudget[plr.UserId] = nil end
				if party.lastState then party.lastState[plr.UserId] = nil end
				party.lastReq[plr.UserId] = nil
				local profileJunk = concat(
					each({ action = "profile.buyCosmetic" }, "id"),
					each({ action = "profile.equip" }, "id"),
					-- only values that must be refused: a legal number here would
					-- change the tester's REAL saved volume
					{ { action = "profile.setSetting", key = "music", value = NAN },
					  { action = "profile.setSetting", key = "music", value = HUGE },
					  { action = "profile.setSetting", key = "music", value = "loud" },
					  { action = "profile.setSetting", key = "music", value = {} } },
					each({ action = "profile.setSetting", value = 0.5 }, "key"),
					each({ action = "profile.redeemCode" }, "code"),
					each({ action = "profile.saveLoadout" }, "slot"),
					each({ action = "profile.wearLoadout" }, "slot"),
					each({}, "action"),
					scalars())
				-- PartyRequest drops anything inside REQ_COOLDOWN, so wait it out
				-- per payload: the point is that each one is LOOKED AT
				local G = guard()
				for i, payload in ipairs(profileJunk) do
					party.lastReq[plr.UserId] = nil
					G.forget(plr)
					local before = snapshot(t, plr)
					local ok, err = pcall(G.handlers.PartyRequest, plr, payload)
					t.assert(ok, ("PartyRequest payload %d threw: %s"):format(i, tostring(err)))
					-- setSetting with a legal clamp (0.5 into "music") is not junk;
					-- everything else here must be refused
					same(t, before, snapshot(t, plr), ("PartyRequest payload %d"):format(i))
				end
				check("PartyRequest")
				for i, payload in ipairs(concat(
					each({ action = "joinByCode" }, "code"),
					each({ action = "profile.leaderboard" }, "board"),
					each({}, "action"),
					scalars()))
				do
					party.lastQuery[plr.UserId] = nil
					if party.joinBudget then party.joinBudget[plr.UserId] = nil end
					G.forget(plr)
					local before = snapshot(t, plr)
					local ok, res = pcall(G.handlers.PartyQuery, plr, payload)
					t.assert(ok, ("PartyQuery payload %d threw: %s"):format(i, tostring(res)))
					t.assert(res == nil or typeof(res) == "table", "PartyQuery answered a " .. typeof(res))
					same(t, before, snapshot(t, plr), ("PartyQuery payload %d"):format(i))
				end
				check("PartyQuery")
				fire(t, "PurchaseQuery", plr, concat(
					each({}, "action"),
					each({ action = "snack" }, "id"),
					each({ action = "loadout.save" }, "slot"),
					scalars()), check)
			end,
		},
		{
			name = "the join-by-code budget is shared and cuts brute force to a handful",
			run = function(t)
				local plr = t.needPlayer()
				local party = t.needService("party")
				if party.joinBudget then party.joinBudget[plr.UserId] = nil end
				local n = 0
				for _ = 1, 50 do
					if party:_joinAllowed(plr) then n += 1 end
				end
				t.assert(n <= 6, "50 instant join attempts allowed " .. n)
				if party.joinBudget then party.joinBudget[plr.UserId] = nil end
			end,
		},
		{
			name = "DevRequest: junk ops, junk ids, megabyte filters are refused (Studio: you are authorised)",
			timeout = 60,
			run = function(t)
				local plr = t.needPlayer()
				t.startRun()
				local check = errorWatch(t)
				local G = guard()
				for i, payload in ipairs(concat(
					each({}, "op"),
					each({ op = "run" }, "id"),
					each({ op = "run", id = "no.such.action" }, "args"),
					each({ op = "runTests" }, "filter"),
					scalars()))
				do
					-- "runTests" with "" or a short junk string would START a run
					-- inside this one: the runner refuses ("already running")
					G.forget(plr)
					local before = snapshot(t, plr)
					local ok, res = pcall(G.handlers.DevRequest, plr, payload)
					t.assert(ok, ("DevRequest payload %d threw: %s"):format(i, tostring(res)))
					t.assert(res == nil or (typeof(res) == "table" and res.ok ~= true)
						or (typeof(res) == "table" and payload.op == "list"),
						("DevRequest payload %d was accepted: %s"):format(i, t.fmt(res)))
					same(t, before, snapshot(t, plr), ("DevRequest payload %d"):format(i))
				end
				check("DevRequest")
			end,
		},
		{
			name = "the Bank refuses NaN and inf outright (credit, debit, seize)",
			run = function(t)
				t.startRun()
				local bank = t.needService("bank")
				local before = bank:balance()
				for _, v in ipairs({ NAN, HUGE, -HUGE }) do
					bank:credit(v, "fuzz")
					local ok = bank:debit(v, "fuzz")
					t.eq(ok, false, "debit(" .. tostring(v) .. ") accepted")
					bank:seize(v, "fuzz")
				end
				t.eq(bank:balance(), before, "balance moved")
				t.assert(finite(bank:balance()), "balance not finite")
				local pos = t.needService("trade"):openPosition("FUZZ_NAN", t.Config.ASSETS[1].id, 1, NAN, 2)
				t.eq(pos, nil, "Trade:openPosition accepted a NaN margin")
				t.eq(bank:balance(), before, "balance moved after a NaN open")
			end,
		},
	},
}
