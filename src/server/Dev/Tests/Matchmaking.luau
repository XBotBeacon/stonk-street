--!nonstrict
--[[
	Matchmaking — Party's stable public behaviour, OFFLINE: create, join by
	code, leave, browse. Nothing here teleports or reserves a server.

	THE REGISTRY IS FORCED IN-MEMORY for the duration of each test. With
	Studio API access on, Party's registry is the real MemoryStore map that
	every live MENU server browses; a synthetic lobby written there would be
	listed to real players for up to RECORD_TTL. `registry.live = false` makes
	every operation take the in-memory path (the same code Party falls back
	to when MemoryStore is down), and a cleanup puts `live` back and removes
	anything the test wrote.

	The lead is adding launch tickets to Party.luau in parallel, so only the
	methods that existed before that work are touched, and each test skips
	cleanly if one is missing. A test also skips if the player is already in
	a lobby: pulling somebody out of their real party is not a test.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local PlaceRole = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PlaceRole"))

local function party(t, ...)
	local p = t.needService("party")
	for _, m in ipairs({ ... }) do
		if typeof(p[m]) ~= "function" then t.skip("Party:" .. m .. " is missing (mid-edit?)") end
	end
	if typeof(p.registry) ~= "table" then t.skip("Party.registry is missing") end
	return p
end

-- In-memory for this test only, and everything written is removed after.
local function isolate(t, p)
	local reg = p.registry
	local wasLive = reg.live
	reg.live = false
	local written = {}
	t.cleanup(function()
		for code in pairs(written) do reg.mem[code] = nil end
		reg.live = wasLive
	end)
	return function(code) written[code] = true end
end

local function freePlayer(t, p)
	local plr = t.needPlayer()
	if p.byPlayer[plr.UserId] then
		t.skip(plr.Name .. " is in a real lobby (" .. tostring(p.byPlayer[plr.UserId]) .. "); not pulling them out")
	end
	-- Whatever the test does, the player leaves the lobby it made, and the
	-- menu is told so (a quiet leave would leave the client showing a lobby
	-- that no longer exists).
	t.cleanup(function()
		if p.byPlayer[plr.UserId] then
			p:leave(plr)
		elseif typeof(p._pushNone) == "function" then
			pcall(p._pushNone, p, plr)
		end
	end)
	return plr
end

-- A code the registry will accept, not currently in use.
local function freshCode(t, p)
	local alpha = t.Config.PARTY.CODE_ALPHABET
	local rng = Random.new()
	for _ = 1, 50 do
		local chars = {}
		for i = 1, t.Config.PARTY.CODE_LENGTH do
			local j = rng:NextInteger(1, #alpha)
			chars[i] = string.sub(alpha, j, j)
		end
		local code = table.concat(chars)
		if p.registry:get(code) == nil then return code end
	end
	t.fail("could not find an unused lobby code")
end

local function synthetic(code, members, public)
	local list = {}
	for i = 1, members do
		table.insert(list, { userId = -4200 - i, name = "TestHost" .. i, display = "Test Host " .. i, ready = true })
	end
	return {
		code = code,
		hostUserId = list[1].userId,
		hostName = list[1].name,
		hostDisplay = list[1].display,
		difficulty = "Broker",
		members = list,
		max = 4,
		public = public,
		launchCode = nil,
		createdAt = os.time(),
	}
end

local function browse(t, p, plr)
	p.lastQuery[plr.UserId] = nil   -- the per-player throttle is not what is under test
	local res = p:_onQuery(plr, { action = "browse" })
	t.assert(typeof(res) == "table" and res.ok, "browse failed: " .. t.fmt(res))
	return res.rows
end

-- (2026-10-21) QUICK MATCH SPEED: a registry whose every call takes `lag`
-- seconds (a slow MemoryStore minute), and a Party over it with no player
-- objects (pushes go nowhere).
local function slowRegistry(lag: number, records: { [string]: any })
	local reg = { mem = records, calls = {} }
	local function note(op: string) table.insert(reg.calls, { op = op, at = os.clock() }) end
	function reg:get(k) note("get") task.wait(lag) return self.mem[k], false end
	function reg:set(k, v) note("set") task.wait(lag) self.mem[k] = v return true end
	function reg:remove(k) note("remove") task.wait(lag) self.mem[k] = nil end
	function reg:update(k, fn)
		note("update")
		task.wait(lag)
		local new = fn(self.mem[k] and table.clone(self.mem[k]) or nil)
		if new == nil then return false, self.mem[k] end
		self.mem[k] = new
		return true, new
	end
	function reg:list(_n)
		note("list")
		task.wait(lag)
		local out = {}
		for _, v in pairs(self.mem) do table.insert(out, v) end
		return out
	end
	function reg:mode() return "cross-server" end
	return reg
end

return {
	suite = "Matchmaking",
	order = 90,
	tests = {
		{
			name = "QUICK MATCH (2026-10-21): the leave and the registry scan run side by side; the old lobby is never rejoined",
			run = function(t)
				local party = t.needService("party")
				local lag = 0.3
				local uid = 990777
				local fakePlr = { UserId = uid, Name = "QMTester", DisplayName = "QM Tester", Parent = nil }
				local old = {
					code = "OLDQM", hostUserId = -1, hostName = "Other", hostDisplay = "Other", difficulty = "Broker",
					members = { { userId = -1, name = "Other", display = "Other", ready = true },
						{ userId = uid, name = "QMTester", display = "QM Tester", ready = false } },
					max = 4, public = true, createdAt = os.time(),
				}
				local reg = slowRegistry(lag, { OLDQM = old })
				local fake = setmetatable({
					byPlayer = { [uid] = "OLDQM" }, registry = reg, lastBeat = {}, launched = {},
				}, getmetatable(party))
				local t0 = os.clock()
				fake:quickMatch(fakePlr)
				local took = os.clock() - t0
				t.log(("quick match took %.2fs with %.1fs per registry call (serial would be %.1fs)"):format(took, lag, 3 * lag))
				t.assert(took < 2.6 * lag, ("quick match is still serial: %.2fs"):format(took))
				-- the scan and the leave started together
				local listAt, updAt
				for _, c in ipairs(reg.calls) do
					if c.op == "list" and not listAt then listAt = c.at end
					if c.op == "update" and not updAt then updAt = c.at end
				end
				t.assert(listAt and updAt and math.abs(listAt - updAt) < lag / 2, "the leave and the scan did not overlap")
				t.assert(fake.byPlayer[uid] ~= nil, "she ended up in no lobby")
				t.assert(fake.byPlayer[uid] ~= "OLDQM", "she was put straight back into the lobby she just left")
				for _, m in ipairs(reg.mem.OLDQM.members) do t.assert(m.userId ~= uid, "she is still a member of OLDQM") end
				for code in pairs(reg.mem) do
					if code ~= "OLDQM" then t.cleanup(function() reg.mem[code] = nil end) end
				end
			end,
		},
		{
			name = "QUICK MATCH (2026-10-21): fullest public lobby first, at most QUICK_TRIES joins, then her own",
			run = function(t)
				local party = t.needService("party")
				local uid = 990778
				local fakePlr = { UserId = uid, Name = "QMTester2", DisplayName = "QM Tester 2", Parent = nil }
				local function lobby(code, n, public)
					local ms = {}
					for i = 1, n do table.insert(ms, { userId = -100 - i, name = "M" .. i, display = "M" .. i, ready = true }) end
					return { code = code, hostUserId = ms[1].userId, hostName = "M1", hostDisplay = "M1", difficulty = "Broker",
						members = ms, max = 4, public = public, createdAt = os.time() }
				end
				-- (2026-10-22): codes are CODE_LENGTH (6) long; 5-letter codes failed validCode before any join
				local reg = slowRegistry(0, { AAAAAA = lobby("AAAAAA", 1, true), BBBBBB = lobby("BBBBBB", 3, true),
					CCCCCC = lobby("CCCCCC", 3, false), DDDDDD = lobby("DDDDDD", 4, true) })
				local fake = setmetatable({ byPlayer = {}, registry = reg, lastBeat = {}, launched = {} }, getmetatable(party))
				fake:quickMatch(fakePlr)
				t.eq(fake.byPlayer[uid], "BBBBBB", "the fullest public lobby with room")
				-- every candidate refuses: no more than QUICK_TRIES tries, then her own
				local regs = slowRegistry(0, {})
				for i = 1, 6 do
					local l = lobby("FULLA" .. (i + 1), 2, true)
					regs.mem[l.code] = l
				end
				local refusedJoins = 0
				local realUpdate = regs.update
				function regs:update(k, fn)
					if string.sub(k, 1, 4) == "FULL" then refusedJoins += 1 return false, self.mem[k] end
					return realUpdate(self, k, fn)
				end
				local fake2 = setmetatable({ byPlayer = {}, registry = regs, lastBeat = {}, launched = {} }, getmetatable(party))
				fake2:quickMatch(fakePlr)
				t.assert(refusedJoins <= (tonumber(t.Config.PARTY.QUICK_TRIES) or 3), "tried " .. refusedJoins .. " lobbies")
				t.assert(fake2.byPlayer[uid] and string.sub(fake2.byPlayer[uid], 1, 4) ~= "FULL", "she got her own lobby")
			end,
		},
		{
			name = "PlaceRole resolves the way Config and the PlaceId say",
			run = function(t)
				local C = t.Config
				local want
				if RunService:IsStudio() and C.STUDIO_ROLE ~= "AUTO" then
					want = if C.STUDIO_ROLE == "MENU" then "MENU" else "GAME"
				elseif RunService:IsStudio() then
					want = if C.PLACES.GAME ~= 0 and game.PlaceId == C.PLACES.GAME then "GAME" else "MENU"
				elseif C.PLACES.GAME ~= 0 and game.PlaceId == C.PLACES.GAME then
					want = "GAME"
				elseif game.PlaceId == C.PLACES.MENU then
					want = "MENU"
				else
					want = "GAME"
				end
				t.log(PlaceRole.describe())
				t.eq(PlaceRole.get(), want, "PlaceRole.get() for PlaceId " .. game.PlaceId)
				t.eq(PlaceRole.isMenu(), want == "MENU", "isMenu")
				t.eq(PlaceRole.isGame(), want == "GAME", "isGame")
				t.eq(PlaceRole.canTeleport(), (not RunService:IsStudio()) and C.PLACES.GAME ~= 0, "canTeleport")
				t.eq(PlaceRole.isSinglePlace(), C.PLACES.GAME == 0, "isSinglePlace")
			end,
		},
		{
			-- PRELIVE (2026-10-22): hostsFloor() was decided at boot, so a live
			-- MENU's local fallback run had no vending BROWSE, office games,
			-- SHOWROOM or money moments
			name = "PRELIVE 6. a local launch flips BS_FloorLive and wakes every floor gate (a live MENU's fallback run)",
			run = function(t)
				local p = party(t, "_localLaunch")
				local attr = PlaceRole.FLOOR_ATTR
				t.eq(attr, "BS_FloorLive", "the flag's name")
				local was = workspace:GetAttribute(attr)
				t.cleanup(function()
					PlaceRole._baseOverride = nil
					workspace:SetAttribute(attr, was)
				end)
				-- a live MENU that teleports: no floor at boot
				workspace:SetAttribute(attr, nil)
				PlaceRole._baseOverride = false
				t.eq(PlaceRole.hostsFloor(), false, "a teleporting MENU hosts no floor before a local run")
				local served, woke = 0, false
				PlaceRole.whenFloor(function() served += 1 end)
				task.spawn(function()
					PlaceRole.waitForFloor()
					woke = true
				end)
				t.wait(0.1)
				t.eq(served, 0, "whenFloor ran before the run")
				t.eq(woke, false, "waitForFloor returned before the run")
				-- the fallback: Party starts the day here (a fake Party: nobody is told)
				local started = 0
				local fake = setmetatable({ byPlayer = {}, onLocalLaunchFn = function() started += 1 end },
					getmetatable(p))
				fake:_localLaunch({}, t.Config.DIFFICULTIES[1].id, {}, "PRELIVE test")
				t.eq(started, 1, "the local run did not start")
				t.eq(workspace:GetAttribute(attr), true, "BS_FloorLive after _localLaunch")
				t.eq(PlaceRole.hostsFloor(), true, "hostsFloor after _localLaunch")
				t.waitFor(function() return woke end, 2, "a client gate (waitForFloor) never woke")
				t.eq(served, 1, "a server gate (whenFloor) ran " .. served .. " times")
				-- and once up, a later gate runs at once
				local now = false
				PlaceRole.whenFloor(function() now = true end)
				t.eq(now, true, "whenFloor on a live floor did not run at once")
				-- the services gated this way are up wherever the floor runs (Studio: always)
				PlaceRole._baseOverride = nil
				if PlaceRole.hostsFloor() and t.svc then
					t.assert(t.svc.showroom ~= nil, "THE SHOWROOM service is not up on a floor server")
					local mm = t.svc.moneyMoments
					if mm then t.assert(mm.stand ~= nil, "the bell stand is not built on a floor server") end
				end
			end,
		},
		{
			name = "launchModeName says which launch path is live",
			run = function(t)
				local p = party(t, "launchModeName")
				local s = p:launchModeName()
				t.log(s)
				t.assert(typeof(s) == "string" and string.sub(s, 1, 7) == "launch=", "launchModeName: " .. t.fmt(s))
				if RunService:IsStudio() then
					t.assert(s:find("LOCAL", 1, true), "Studio cannot teleport, but launchModeName says " .. s)
				elseif PlaceRole.canTeleport() then
					t.assert(s:find(tostring(t.Config.PLACES.GAME), 1, true), "teleport mode without the GAME id: " .. s)
				end
			end,
		},
		{
			name = "joining a synthetic lobby by code, and leaving it",
			run = function(t)
				local p = party(t, "joinByCode", "leave")
				local plr = freePlayer(t, p)
				local wrote = isolate(t, p)
				local code = freshCode(t, p)
				wrote(code)
				t.assert(p.registry:set(code, synthetic(code, 1, false)), "registry:set refused")

				-- typed the way a friend reads it off a screen: lower case, a dash
				local typed = string.lower(string.sub(code, 1, 3)) .. "-" .. string.lower(string.sub(code, 4))
				local ok, msg = p:joinByCode(plr, typed, true)
				t.assert(ok, "joinByCode(" .. typed .. ") refused: " .. t.fmt(msg))
				t.eq(p.byPlayer[plr.UserId], code, "byPlayer after joining")
				local rec = p.registry:get(code)
				t.eq(#rec.members, 2, "members after joining")
				t.eq(rec.members[2].userId, plr.UserId, "the joiner's userId")
				t.eq(rec.members[2].name, plr.Name, "the joiner's name (identity)")
				t.eq(rec.members[2].ready, false, "a joiner starts not ready")
				t.eq(rec.hostUserId, -4201, "the host did not change")

				local again, msg2 = p:joinByCode(plr, code, true)
				t.eq(again, true, "rejoining the lobby you are in")
				t.eq(msg2, "Already in that lobby", "rejoin message")
				t.eq(#p.registry:get(code).members, 2, "rejoining added a member")

				p:leave(plr, true)
				t.eq(p.byPlayer[plr.UserId], nil, "byPlayer after leaving")
				local after = p.registry:get(code)
				t.eq(#after.members, 1, "members after leaving")
				t.eq(after.members[1].userId, -4201, "the synthetic host is still there")
			end,
		},
		{
			name = "bad codes, full lobbies and launched lobbies refuse",
			run = function(t)
				local p = party(t, "joinByCode")
				local plr = freePlayer(t, p)
				local wrote = isolate(t, p)
				local L = t.Config.PARTY.CODE_LENGTH
				local ok1, m1 = p:joinByCode(plr, "ABC", true)
				t.eq(ok1, false, "a 3-character code")
				t.assert(tostring(m1):find(tostring(L), 1, true), "short-code message: " .. t.fmt(m1))
				local ok2 = p:joinByCode(plr, string.rep("1", L), true)
				t.eq(ok2, false, "a code of 1s (not in the alphabet)")

				local unused = freshCode(t, p)
				local ok3, m3 = p:joinByCode(plr, unused, true)
				t.eq(ok3, false, "a code nobody holds")
				t.eq(m3, "No lobby with that code", "missing-lobby message")

				local full = freshCode(t, p)
				wrote(full)
				p.registry:set(full, synthetic(full, 4, true))
				local ok4, m4 = p:joinByCode(plr, full, true)
				t.eq(ok4, false, "joining a full lobby")
				t.assert(tostring(m4):find("full", 1, true), "full-lobby message: " .. t.fmt(m4))
				t.eq(#p.registry:get(full).members, 4, "a refused join changed the record")

				local gone = freshCode(t, p)
				wrote(gone)
				local rec = synthetic(gone, 1, true)
				rec.launchCode = "LOCAL"
				p.registry:set(gone, rec)
				local ok5, m5 = p:joinByCode(plr, gone, true)
				t.eq(ok5, false, "joining a launched lobby")
				t.eq(m5, "That lobby has already started", "launched-lobby message")
				t.eq(p.byPlayer[plr.UserId], nil, "a refused join left the player in a lobby")
			end,
		},
		{
			name = "create makes a private lobby that browse never lists",
			run = function(t)
				local p = party(t, "create", "leave", "_onQuery")
				local plr = freePlayer(t, p)
				local wrote = isolate(t, p)
				t.eq(p:create(plr, false, "Shark"), true, "create(private, Shark)")
				local code = p.byPlayer[plr.UserId]
				t.assert(typeof(code) == "string" and #code == t.Config.PARTY.CODE_LENGTH, "byPlayer code " .. t.fmt(code))
				wrote(code)
				local rec = p.registry:get(code)
				t.eq(rec.hostUserId, plr.UserId, "host")
				t.eq(rec.difficulty, "Shark", "difficulty")
				t.eq(rec.public, false, "public")
				t.eq(#rec.members, 1, "members")
				t.eq(rec.members[1].ready, true, "the host is implicitly ready")
				for i = 1, #code do
					t.assert(t.Config.PARTY.CODE_ALPHABET:find(code:sub(i, i), 1, true), "code " .. code .. " uses a banned character")
				end
				for _, row in ipairs(browse(t, p, plr)) do
					t.assert(row.code ~= code, "browse listed a PRIVATE lobby")
				end
				-- an unknown difficulty falls back to the default, it does not throw
				t.eq(p:create(plr, true, "Nonsense"), true, "create with a junk difficulty")
				local code2 = p.byPlayer[plr.UserId]
				wrote(code2)
				t.eq(p.registry:get(code2).difficulty, t.Config.DIFFICULTIES[2].id, "junk difficulty falls back")
				t.eq(p.registry:get(code), nil, "creating a second lobby did not leave the first")
				p:leave(plr, true)
				t.eq(p.registry:get(code2), nil, "the host leaving an empty lobby removes it")
			end,
		},
		{
			name = "browse lists public lobbies with room, fullest first",
			run = function(t)
				local p = party(t, "_onQuery")
				local plr = freePlayer(t, p)
				local wrote = isolate(t, p)
				local one, three, private, launched = freshCode(t, p), nil, nil, nil
				wrote(one)
				p.registry:set(one, synthetic(one, 1, true))
				three = freshCode(t, p)
				wrote(three)
				p.registry:set(three, synthetic(three, 3, true))
				private = freshCode(t, p)
				wrote(private)
				p.registry:set(private, synthetic(private, 2, false))
				launched = freshCode(t, p)
				wrote(launched)
				local lrec = synthetic(launched, 2, true)
				lrec.launchCode = "LOCAL"
				p.registry:set(launched, lrec)

				local rows = browse(t, p, plr)
				local pos = {}
				for i, row in ipairs(rows) do pos[row.code] = i end
				t.assert(pos[one] and pos[three], "browse did not list both public lobbies: " .. t.fmt(pos))
				t.assert(pos[three] < pos[one], "the 3/4 lobby is not listed before the 1/4 one")
				t.eq(pos[private], nil, "browse listed a private lobby")
				t.eq(pos[launched], nil, "browse listed a launched lobby")
				local r3 = rows[pos[three]]
				t.eq(r3.count, 3, "row count")
				t.eq(r3.max, 4, "row max")
				t.eq(r3.hostName, "TestHost1", "row hostName")
				t.eq(r3.hostDisplay, "Test Host 1", "the label travels in the record")
				t.eq(rows[pos[three]].launchCode, nil, "a browse row leaked a launch code")
			end,
		},
	},
}
