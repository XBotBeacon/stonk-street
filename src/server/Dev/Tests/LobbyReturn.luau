--!nonstrict
--[[
	LobbyReturn — LOBBY SURVIVES A RUN (2026-10-12, Party.luau "THE WAY
	BACK", docs/HANDOFF_2026-10-10.md). The owner: "Lobby should save from
	game when the rounds end ... with the same people in the same lobby."

	Everything runs over fakes: a Registry instance in pure in-memory mode
	(the real methods, no MemoryStore), a fake Party built on the real
	metatable, and fake players (tables with UserId/Name/DisplayName and a
	GetJoinData). No teleport, no MemoryStore call, no real lobby, no real
	profile. Studio cannot teleport, so the round trip itself needs a live
	two-place test (see the handoff doc); this proves the rules at each end.

	WRITTEN WITHOUT STUDIO (another agent had it); not yet run.
]]

local ServerScriptService = game:GetService("ServerScriptService")
local RunService = game:GetService("RunService")

local Party = require(ServerScriptService.Server.Services.Party)

local HOST, A, B, STRANGER = 991001, 991002, 991003, 991099
local CODE = "QWERTY" -- every letter is in Config.PARTY.CODE_ALPHABET

local function fakePlayer(userId, joinData)
	return {
		UserId = userId, Name = "Ret" .. userId, DisplayName = "Ret " .. userId, Parent = true,
		GetJoinData = function() return joinData or {} end,
	}
end

local function diff(t, i)
	local d = t.Config.DIFFICULTIES[i] or t.Config.DIFFICULTIES[1]
	return d.id
end

-- A Registry in pure in-memory mode: the real methods, no MemoryStore.
local function memRegistry(t)
	local party = t.needService("party")
	local mt = getmetatable(party.registry)
	if not mt or typeof(mt.update) ~= "function" then t.skip("Party's Registry metatable is not reachable") end
	return setmetatable({ live = false, map = nil, mem = {}, announced = false }, mt)
end

-- A Party on the real metatable with only what the way back touches.
local function fakeParty(t, returnStore)
	local pushes = {}
	local p = setmetatable({
		registry = memRegistry(t),
		byPlayer = {}, launched = {}, lastBeat = {},
		returnCodes = {}, returnSeen = {}, returnStore = returnStore,
	}, Party)
	p._pushLobby = function(_self, record) table.insert(pushes, record) end
	p._pushNone = function() end
	return p, pushes
end

local function lobbyOf(p, code)
	local slot = p.registry.mem[code]
	return slot and slot.value
end

local function desc(t, overrides)
	local d = {
		v = 1, id = "ret-test-" .. tostring(math.random(1, 1e9)), code = CODE,
		hostUserId = HOST, members = { HOST, A, B },
		difficulty = diff(t, 3), public = true, at = os.time(),
	}
	for k, v in pairs(overrides or {}) do d[k] = v end
	return d
end

local function roster3()
	return {
		{ userId = HOST, name = "Ret" .. HOST, display = "Ret" },
		{ userId = A, name = "Ret" .. A, display = "Ret" },
		{ userId = B, name = "Ret" .. B, display = "Ret" },
	}
end

-- A return-map fake: answers (or fails) like a MemoryStore SortedMap.
local function fakeReturnMap(data, fail)
	local m = { data = data or {} }
	function m:GetAsync(k)
		if fail then error("502: MemoryStore throttled (fake)") end
		return self.data[k]
	end
	function m:UpdateAsync(k, fn)
		if fail then error("502: MemoryStore throttled (fake)") end
		local v = fn(self.data[k])
		if v ~= nil then self.data[k] = v end
		return v
	end
	return m
end

return {
	suite = "LobbyReturn",
	order = 92,
	tests = {
		{
			name = "the return descriptor at run end: same members in lobby order, host, difficulty, visibility, code",
			run = function(t)
				local present = { [HOST] = true, [A] = true, [B] = true }
				local d = Party.buildReturn({ code = CODE, hostUserId = HOST, public = true },
					roster3(), present, diff(t, 3), "rid-1", 1000)
				t.assert(d ~= nil, "no descriptor for a three-player lobby run")
				t.eq(d.id, "rid-1", "id")
				t.eq(d.code, CODE, "code")
				t.eq(d.hostUserId, HOST, "host")
				t.eq(#d.members, 3, "members")
				t.eq(d.members[1], HOST, "order 1")
				t.eq(d.members[2], A, "order 2")
				t.eq(d.members[3], B, "order 3")
				t.eq(d.difficulty, diff(t, 3), "difficulty")
				t.eq(d.public, true, "public")
				t.eq(d.at, 1000, "at")

				local priv = Party.buildReturn({ code = CODE, hostUserId = HOST, public = false },
					roster3(), present, "not-a-difficulty", "rid-2", 1000)
				t.eq(priv.public, false, "a private lobby stays private")
				t.eq(priv.difficulty, t.Config.DIFFICULTIES[2].id, "an unknown difficulty falls back to the default")
			end,
		},
		{
			name = "a member who left mid-run is not in the descriptor; host falls to the next member when the host left",
			run = function(t)
				local d = Party.buildReturn({ code = CODE, hostUserId = HOST, public = true },
					roster3(), { [HOST] = true, [B] = true }, diff(t, 1), "rid-3", 1000)
				t.eq(#d.members, 2, "members")
				t.assert(not table.find(d.members, A), "A left mid-run but is in the descriptor")
				t.eq(d.hostUserId, HOST, "host stays host")

				local d2 = Party.buildReturn({ code = CODE, hostUserId = HOST, public = true },
					roster3(), { [A] = true, [B] = true }, diff(t, 1), "rid-4", 1000)
				t.eq(d2.hostUserId, A, "host left mid-run: the next member in lobby order hosts")
				t.assert(not table.find(d2.members, HOST), "the host who left is in the descriptor")

				local one = Party.buildReturn({ code = CODE, hostUserId = HOST, public = true },
					roster3(), { [B] = true }, diff(t, 1), "rid-5", 1000)
				t.eq(#one.members, 1, "a lobby run with one survivor still goes home as a lobby (1/4)")
				t.eq(one.hostUserId, B, "the survivor hosts")

				t.eq(Party.buildReturn({ code = CODE, hostUserId = HOST, public = true },
					roster3(), {}, diff(t, 1), "rid-6", 1000), nil, "nobody left: no descriptor")
			end,
		},
		{
			name = "solo runs do not create a lobby (no descriptor, and a return without one leaves the player alone)",
			run = function(t)
				local solo = { { userId = HOST, name = "Ret" .. HOST, display = "Ret" } }
				t.eq(Party.buildReturn(nil, solo, { [HOST] = true }, diff(t, 1), "rid-7", 1000), nil,
					"a SOLO run (no lobby in its ticket) built a descriptor")

				local p = fakeParty(t, fakeReturnMap({}))
				local plr = fakePlayer(HOST, { TeleportData = { from = "game", reason = "run over" } })
				p:_returnArrival(plr)
				t.eq(p.byPlayer[HOST], nil, "a solo return put the player in a lobby")
				t.eq(next(p.registry.mem), nil, "a solo return wrote a lobby")
			end,
		},
		{
			name = "arrival with a valid descriptor rebuilds the lobby: same members, host, difficulty, visibility, code; ready cleared",
			run = function(t)
				local p, pushes = fakeParty(t, nil)
				local d = desc(t)
				-- out of order on purpose: B lands first, then the host, then A
				t.assert(p:rejoinReturn(fakePlayer(B), d, true), "B refused")
				t.assert(p:rejoinReturn(fakePlayer(HOST), d, true), "host refused")
				t.assert(p:rejoinReturn(fakePlayer(A), d, true), "A refused")
				local rec = lobbyOf(p, CODE)
				t.assert(rec ~= nil, "no lobby under the old code")
				t.eq(rec.code, CODE, "code")
				t.eq(#rec.members, 3, "members")
				t.eq(rec.members[1].userId, HOST, "order 1")
				t.eq(rec.members[2].userId, A, "order 2")
				t.eq(rec.members[3].userId, B, "order 3")
				t.eq(rec.hostUserId, HOST, "the old host is host again")
				t.eq(rec.difficulty, d.difficulty, "difficulty")
				t.eq(rec.public, true, "public")
				t.eq(rec.launchCode, nil, "launchCode")
				for _, m in ipairs(rec.members) do
					t.eq(m.ready, m.userId == HOST, "ready flag of " .. m.userId .. " (only the host is ready)")
				end
				t.eq(p.byPlayer[HOST], CODE, "host byPlayer")
				t.eq(p.byPlayer[A], CODE, "A byPlayer")
				t.eq(p.byPlayer[B], CODE, "B byPlayer")
				t.assert(#pushes >= 3, "the menu was not pushed the lobby (setLobby path)")
				-- a second PlayerAdded is harmless
				local ok, why = p:rejoinReturn(fakePlayer(A), d, true)
				t.eq(ok, false, "a second rejoin")
				t.eq(why, "already in a lobby", "why")
				t.eq(#lobbyOf(p, CODE).members, 3, "members after a second rejoin")

				local p2 = fakeParty(t, nil)
				p2:rejoinReturn(fakePlayer(HOST), desc(t, { public = false, difficulty = diff(t, 1) }), true)
				local r2 = lobbyOf(p2, CODE)
				t.eq(r2.public, false, "a private lobby comes home private")
				t.eq(r2.difficulty, diff(t, 1), "difficulty")
			end,
		},
		{
			name = "host fallback on the MENU side: interim host while the host is in the lift, host restored on landing, next member if they never come",
			run = function(t)
				local p = fakeParty(t, nil)
				local d = desc(t)
				p:rejoinReturn(fakePlayer(B), d, true)
				t.eq(lobbyOf(p, CODE).hostUserId, B, "first to land hosts for now")
				p:rejoinReturn(fakePlayer(A), d, true)
				t.eq(lobbyOf(p, CODE).hostUserId, A, "while seats are held, the earliest member in lobby order hosts")
				p:rejoinReturn(fakePlayer(HOST), d, true)
				local rec = lobbyOf(p, CODE)
				t.eq(rec.hostUserId, HOST, "the old host landed: host again")
				for _, m in ipairs(rec.members) do
					t.eq(m.ready, m.userId == HOST, "ready of " .. m.userId .. " after the handover")
				end

				-- a descriptor whose host left mid-run already names the next member
				local p2 = fakeParty(t, nil)
				local d2 = desc(t, { hostUserId = A, members = { A, B } })
				p2:rejoinReturn(fakePlayer(B), d2, true)
				p2:rejoinReturn(fakePlayer(A), d2, true)
				t.eq(lobbyOf(p2, CODE).hostUserId, A, "host")
				local ok = p2:rejoinReturn(fakePlayer(HOST), d2, true)
				t.eq(ok, false, "the host who left mid-run got back in")
			end,
		},
		{
			name = "forged descriptors are rejected: a member not in the run, a bad code, a host outside the party, too many, stale",
			run = function(t)
				local p = fakeParty(t, nil)
				local function refused(d, plr, wantWhy, label)
					local ok, why = p:rejoinReturn(plr, d, true)
					t.eq(ok, false, label)
					t.eq(why, wantWhy, label .. " (why)")
				end
				refused(desc(t), fakePlayer(STRANGER), "not in that run", "a player not in the run")
				refused(desc(t, { code = "abc" }), fakePlayer(HOST), "bad code", "a short code")
				refused(desc(t, { code = "IIIIII" }), fakePlayer(HOST), "bad code", "letters outside the alphabet")
				refused(desc(t, { code = 123456 }), fakePlayer(HOST), "bad code", "a number for a code")
				refused(desc(t, { hostUserId = STRANGER }), fakePlayer(HOST), "host not in the party", "a host outside the party")
				refused(desc(t, { members = { HOST, A, B, 991004, 991005 } }), fakePlayer(HOST), "too many members", "five members")
				refused(desc(t, { members = { HOST, "x" } }), fakePlayer(HOST), "bad member", "a string member")
				refused(desc(t, { at = os.time() - 3600 }), fakePlayer(HOST), "stale", "an hour old")
				refused(desc(t, { id = string.rep("x", 200) }), fakePlayer(HOST), "bad return id", "a huge id")
				t.eq(next(p.registry.mem), nil, "a refused descriptor wrote a lobby")
				t.eq(p.byPlayer[HOST], nil, "a refused descriptor seated the host")

				-- a descriptor naming a stranger's live lobby code does not hijack it
				local stranger = {
					code = CODE, hostUserId = STRANGER, hostName = "Stranger", difficulty = diff(t, 1),
					members = { { userId = STRANGER, name = "Stranger", ready = true } }, max = 4, public = true,
					createdAt = os.time(),
				}
				p.registry.mem[CODE] = { value = stranger, expires = os.time() + 60 }
				local ok = p:rejoinReturn(fakePlayer(HOST), desc(t), true)
				t.assert(ok, "the party could not re-form under a fresh code")
				t.eq(#lobbyOf(p, CODE).members, 1, "the stranger's lobby was joined")
				t.eq(lobbyOf(p, CODE).hostUserId, STRANGER, "the stranger's lobby changed host")
				local mine = p.byPlayer[HOST]
				t.assert(mine and mine ~= CODE, "the party should be under a fresh code, got " .. tostring(mine))
				t.eq(lobbyOf(p, mine).hostUserId, HOST, "the fresh lobby's host")
			end,
		},
		{
			name = "a return id no GAME server wrote is refused; a MemoryStore that does not answer falls back to the checked teleport data",
			timeout = 20,
			run = function(t)
				local d = desc(t)
				-- MemoryStore answers: no such return. The forged TeleportData is ignored.
				local p = fakeParty(t, fakeReturnMap({}))
				p:_returnArrival(fakePlayer(HOST, { TeleportData = { from = "game", ret = d } }))
				t.eq(p.byPlayer[HOST], nil, "a return id nobody wrote put the player in a lobby")

				-- MemoryStore answers with the real one: the real one wins over an edited copy
				local real = desc(t, { id = d.id, public = false, difficulty = diff(t, 1) })
				local edited = desc(t, { id = d.id, public = true, difficulty = diff(t, 3) })
				local p2 = fakeParty(t, fakeReturnMap({ [d.id] = real }))
				p2:_returnArrival(fakePlayer(HOST, { TeleportData = { from = "game", ret = edited } }))
				t.eq(p2.byPlayer[HOST], CODE, "seated from the stored descriptor")
				t.eq(lobbyOf(p2, CODE).public, false, "visibility came from the client's copy")
				t.eq(lobbyOf(p2, CODE).difficulty, diff(t, 1), "difficulty came from the client's copy")
				p2:_returnArrival(fakePlayer(STRANGER, { TeleportData = { from = "game", ret = desc(t, { id = d.id, members = { HOST, STRANGER } }) } }))
				t.eq(p2.byPlayer[STRANGER], nil, "a stranger editing themselves into the copy got in")

				-- MemoryStore does not answer: the hint is used, still checked per player
				local p3 = fakeParty(t, fakeReturnMap({}, true))
				p3:_returnArrival(fakePlayer(A, { TeleportData = { from = "game", ret = d } }))
				t.eq(p3.byPlayer[A], CODE, "unknown: the checked hint re-forms the lobby")
				p3:_returnArrival(fakePlayer(STRANGER, { TeleportData = { from = "game", ret = d } }))
				t.eq(p3.byPlayer[STRANGER], nil, "unknown: a player not in the hint got in")
			end,
		},
		{
			name = "a re-formed lobby holds its crew's seats against strangers for RETURN_GRACE",
			run = function(t)
				local p = fakeParty(t, nil)
				p.lastState, p.joinBudget = {}, {}
				local d = desc(t)
				p:rejoinReturn(fakePlayer(HOST), d, true)
				-- 1 seated + 2 held = 3; a 4-seat lobby has one free seat
				local ok1 = p:joinByCode(fakePlayer(STRANGER), CODE, true)
				t.eq(ok1, true, "one free seat beside the held ones")
				local ok2 = p:joinByCode(fakePlayer(991098), CODE, true)
				t.eq(ok2, false, "a stranger took a held seat")
				t.assert(p:rejoinReturn(fakePlayer(A), d, true), "A could not take their held seat")
				t.assert(p:rejoinReturn(fakePlayer(B), d, true), "B could not take their held seat")
				t.eq(#lobbyOf(p, CODE).members, 4, "members")

				-- after the hold, an empty seat is anyone's
				local p2 = fakeParty(t, nil)
				p2:rejoinReturn(fakePlayer(HOST), d, true)
				lobbyOf(p2, CODE).returnUntil = os.time() - 1
				t.eq(Party.returnReserved(lobbyOf(p2, CODE), os.time()), 0, "seats still held after RETURN_GRACE")
			end,
		},
		{
			name = "Studio stays in memory: no live return map, no live lobby registry",
			run = function(t)
				t.needStudio("the Studio gate")
				if workspace:GetAttribute("BS_StudioWritesLive") == true then
					t.skip("the owner opted in to Studio writes (Workspace.BS_StudioWritesLive)")
				end
				t.assert(RunService:IsStudio(), "needStudio let a live server through")
				t.eq(Party.Returns.map(), nil, "Returns.map() in Studio")
				local party = t.needService("party")
				t.eq(party.returnStore, nil, "the running Party's return map in Studio")
				t.eq(party.registry.map, nil, "the running Party's lobby registry map in Studio")
				t.eq(Party.Returns.write(nil, "x", {}), false, "a write with no map")
				-- and the way back still works, in memory, in Studio
				local p = fakeParty(t, Party.Returns.map())
				t.assert(p:rejoinReturn(fakePlayer(HOST), desc(t), true), "in-memory rebuild")
				t.eq(p.registry:mode(), "in-memory", "mode")
			end,
		},
	},
}
