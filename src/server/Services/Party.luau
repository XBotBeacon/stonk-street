--!strict
--[[
	Party — matchmaking, and the thing that actually starts a run.

	The mental model that makes the rest of this file make sense:

		A LOBBY IS A RECORD, NOT A SERVER.

	Four friends pressing "join" are not joining a place. They are joining a row
	in a MemoryStore SortedMap that any MENU server can read. The party forms in
	the MENU place, agrees a difficulty, readies up — and only at START does a
	real server get reserved and everyone teleported into it together. Until
	that moment nothing has been allocated and nobody has moved.

	This buys three things that a "lobby = server" design cannot:
	  * friends in different MENU servers can still party;
	  * a lobby that loses its host is repairable, because the host is one field
	    in a row rather than the owner of the room;
	  * quick match can look at every public lobby in the universe instead of
	    only the ones that happen to share a server with you.

	The record is the whole protocol:

		{ code, hostUserId, hostName, difficulty,
		  members = { { userId, name, ready }, ... },
		  max, public, launchCode, createdAt }

	Plus two fields this implementation adds and the client may read:
	  launchMode  "teleport" | "local"   which of the two launch paths fired
	  launchedAt  os.time() of the START press

	WHY POLLING, NOT MESSAGINGSERVICE. Every member's own server re-reads the
	record every Config.PARTY.POLL_INTERVAL and reacts to what it finds. That is
	one moving part. MessagingService would be one more service to be down, one
	more subscription to drop, and a whole class of "the host pressed start and
	nothing happened" bugs. The record is the single source of truth and reading
	it is idempotent, so a missed poll costs a second rather than a run.

	THE THREE MODES. Read PlaceRole.luau — it decides which one is live, and
	this file branches on PlaceRole and never on RunService:IsStudio(), so the
	fallback is exercised by the identical code path in Studio and in
	production:

	  1. TELEPORT      PlaceRole.canTeleport() — the GAME place is published and
	                   we are not in Studio. START reserves a server, writes the
	                   access code into the record, and every member's server
	                   teleports its own players into it. The record stays up
	                   Config.PARTY.LAUNCH_GRACE so nobody is left behind
	                   (since 2026-10-14 the host no longer waits it out:
	                   see _actOnLaunch, TELEPORT SPEED).
	  2. STUDIO        RunService:IsStudio() — teleports do not exist. START
	                   falls through to the local path below.
	  3. UNPUBLISHED   Config.PLACES.GAME == 0 — the second place does not exist
	                   yet. START falls through to the local path below.

	  In both fallback cases START MUST NOT FAIL. It fires LaunchRun with
	  { mode = "local" } to every member in this server, and calls the
	  onLocalLaunch hook so Main can start the round right here. The menu
	  closes, the camera unlocks, the character unfreezes, the run begins. When
	  Andrew fills in the real placeId, the same button starts teleporting
	  and not one line of this file changes.

	THE WAY BACK (2026-10-12). A lobby survives its run. The launch ticket now
	carries { code, hostUserId, public }; when the run ends the GAME server
	writes a return descriptor (members still here, host or next member,
	difficulty, visibility, code) to RETURN_MAP and sends everyone home in one
	TeleportAsync; each MENU server re-seats its arrivals in that lobby
	(_returnArrival / rejoinReturn). SOLO runs go home to the plain menu. See
	the "THE WAY BACK" block below and docs/HANDOFF_2026-10-10.md.

	MEMORYSTORE IS OPTIONAL. It throws in Studio without API access, and it can
	throttle or fail in production. Every call is wrapped and the registry
	degrades to an in-memory table that behaves identically, minus the
	cross-server part. A menu that errors on open is worse than a menu with an
	empty lobby browser, and a Studio playtest must still reach a run.

	WIRED BY MAIN AS:

		local Save  = require(Services.Save)
		local Party = require(Services.Party)

		local save  = Save.new({})
		local party = Party.new({ round = round, save = save })

		-- Both launch paths hand over (names, difficultyId, roster). `names` is
		-- already the flat array of name strings Round:startRun wants, so the
		-- first two arguments forward untouched. `roster` (with userIds) is
		-- there if anything ever needs it.
		local function beginRun(names, difficultyId)
			if not round.running then
				round:startRun(names, difficultyId)
			end
		end
		party:onLocalLaunch(beginRun)   -- Studio / GAME unpublished: the run starts here
		party:onArrival(beginRun)       -- GAME place: a party teleported in

		-- in the Heartbeat loop, alongside market:step / round:tick
		party:tick(dt)
		save:tick(dt)

		-- pay out persistent Cash and free the server for the next run
		round:addPhaseListener(function(phase)
			if phase == Config.PHASE.COLLAPSE then
				save:awardRunToAll(save:fromRunSummary(round:runSummary()))
				party:runEnded()
			end
		end)

		-- ALSO REQUIRED: Main currently auto-starts a run two seconds after
		-- boot ("the floor is never dead while the lobby is unbuilt"). In the
		-- MENU role that races the menu and starts a run underneath it. Guard it:
		--     if PlaceRole.isGame() then task.delay(2, ...) end

	Party owns the PartyRequest / PartyUpdate / LaunchRun remotes and the
	PartyQuery function, and connects its own Players.PlayerRemoving and
	BindToClose. It also forwards any `profile.*` action to Save, because
	RemoteFunctions accept exactly one OnServerInvoke and Lane A's Shop owns
	ShopPurchase — two services cannot share a remote, so the menu's traffic all
	arrives on Party's.
]]

local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Names = require(Shared.Names)
local Remotes = require(Shared.Remotes)
local PlaceRole = require(Shared.PlaceRole)

local P = Config.PARTY

-- Numbers Config does not currently carry.
-- TODO(config): Config.PARTY.CODE_TRIES / REQ_COOLDOWN / QUERY_COOLDOWN
local CODE_TRIES     = 8    -- TODO(config) collision retries when minting a code
local REQ_COOLDOWN   = 0.20 -- TODO(config) seconds between PartyRequest calls per player
local QUERY_COOLDOWN = 0.60 -- TODO(config) seconds between PartyQuery calls per player
local LOCAL_CODE     = "LOCAL" -- sentinel written into launchCode in fallback mode
-- S1 (2026-10-05)
local STATE_COOLDOWN = 1.0  -- seconds between lobby STATE changes per player (create/join/ready/...)
local JOIN_BURST     = 5    -- join-by-code attempts in hand, shared by PartyRequest and PartyQuery
local JOIN_REFILL    = 1 / 6 -- attempts restored per second (one every 6 s)
local REGISTRY_RETRY = 30   -- seconds on in-memory lobbies before MemoryStore is tried again
local HANDOFF_TRIES  = 3    -- save handoff attempts before a teleport is called off

-- TELEPORT SPEED (2026-10-14): one line per stage of START -> floor, for the
-- live two-account test (docs/TELEPORT_SPEED_2026-10-14.md). `unix` is wall
-- clock in ms, comparable between the MENU and GAME servers (to clock skew);
-- `+s` is os.clock() since this server's last START press (MENU) or since
-- this script loaded (GAME, i.e. about when the reserved server booted).
-- Off with Config.PARTY.TIMING_LOG = false.
local timingZero = os.clock()
local function stamp(label: string, what: string)
	if P.TIMING_LOG == false then return end
	print(("[Party:timing] unix=%d +%.2fs %s: %s")
		:format(DateTime.now().UnixTimestampMillis, os.clock() - timingZero, label, what))
end
local function stampStart(label: string)
	timingZero = os.clock()
	stamp(label, "START pressed")
end
local RemoteGuard = require(script.Parent:WaitForChild("RemoteGuard") :: ModuleScript) :: any

-- ─────────────────────────────────────────────────────────────────────
-- Registry — the SortedMap, or a table that pretends to be one.
--
-- The two implementations expose exactly the same five operations with exactly
-- the same semantics, including "update returns false if the transform aborted
-- by returning nil". Everything above this line is written once and does not
-- know or care which one it is talking to.
-- ─────────────────────────────────────────────────────────────────────
local Registry = {}
Registry.__index = Registry

--[[
	FAULT HUNT 2026-10-11 (the Save read-only rule, applied to lobbies): a
	Studio playtest with API access used to register its lobbies in the LIVE
	registry that every real MENU server browses. Real players saw the
	tester's lobby in BROWSE and QUICK MATCH dropped them into it (a host
	in Studio can never teleport them), Studio's QUICK MATCH could join a
	real player's lobby, and a lobby left behind by Stop stayed listed until
	RECORD_TTL. Studio now keeps its lobbies in memory, like Save keeps its
	profiles read-only, unless the owner opts in with the same Workspace
	attribute (BS_StudioWritesLive = true before Play).
]]
local STUDIO_WRITE_ATTR = "BS_StudioWritesLive"
local function studioKeepsLobbiesLocal(): boolean
	if not RunService:IsStudio() then return false end
	local optIn = false
	pcall(function() optIn = workspace:GetAttribute(STUDIO_WRITE_ATTR) == true end)
	return not optIn
end

function Registry.new()
	local self = setmetatable({}, Registry)
	self.live = false
	self.map = nil :: any
	self.mem = {} :: { [string]: { value: any, expires: number } }
	self.announced = false

	if studioKeepsLobbiesLocal() then
		self.studioLocal = true
		print("[Party] lobby registry IN-MEMORY: a Studio playtest never lists lobbies to live servers (Workspace."
			.. STUDIO_WRITE_ATTR .. " = true before Play opts in)")
		return self
	end

	local ok, map = pcall(function()
		return MemoryStoreService:GetSortedMap(P.REGISTRY_NAME)
	end)
	if ok and map then
		-- GetSortedMap succeeds even where MemoryStore is unusable; only a real
		-- request tells the truth. Probe with the cheapest read there is.
		local probeOk, probeErr = pcall(function()
			map:GetRangeAsync(Enum.SortDirection.Ascending, 1)
		end)
		if probeOk then
			self.live = true
			self.map = map
			print("[Party] lobby registry LIVE (MemoryStore '" .. P.REGISTRY_NAME .. "')")
		else
			warn("[Party] MemoryStore unusable (" .. tostring(probeErr) ..
				") — lobby registry is IN-MEMORY. Lobbies will not cross servers. " ..
				"In Studio this is Game Settings > Security > Enable Studio Access to API Services.")
			-- S1 (2026-10-05): keep the map and try it again later (live
			-- servers only; Studio without API access would just spam)
			if not RunService:IsStudio() then
				self.map = map
				self.retryAt = os.clock() + REGISTRY_RETRY
			end
		end
	else
		warn("[Party] MemoryStoreService unavailable — lobby registry is IN-MEMORY.")
	end

	return self
end

--[[
	S1 (2026-10-05): one failure used to flip this server to in-memory lobbies
	FOREVER. Now it falls back for REGISTRY_RETRY seconds, then `_up` tries
	MemoryStore again; a failure there starts another wait.
]]
function Registry:_fail(op: string, err: any)
	if self.live then
		self.live = false
		self.retryAt = os.clock() + REGISTRY_RETRY
		warn(("[Party] registry %s failed (%s) — IN-MEMORY lobbies for the next %d s, then MemoryStore is tried again.")
			:format(op, tostring(err), REGISTRY_RETRY))
	end
end

function Registry:_up(): boolean
	if self.live then return true end
	if self.map and self.retryAt and os.clock() >= self.retryAt then
		self.live = true
		self.retryAt = nil
		print("[Party] registry: trying MemoryStore again")
		return true
	end
	return false
end

function Registry:_sweep()
	local now = os.time()
	for key, slot in pairs(self.mem) do
		if slot.expires <= now then self.mem[key] = nil end
	end
end

--[[
	FAULT HUNT 2026-10-11: the second value is true when the answer is
	UNKNOWN -- MemoryStore failed just now, or is in its REGISTRY_RETRY
	window -- and the lobby is not one of this server's in-memory ones. A
	nil from a failed read used to look exactly like "the lobby is gone",
	so one MemoryStore hiccup made _poll drop every player in this server
	out of their (perfectly alive) lobby with "That lobby closed", and the
	host pressing START got "That lobby no longer exists". Callers that
	would throw a player out of a lobby check it; the rest ignore it.
]]
function Registry:get(key: string): (any, boolean)
	local unknown = false
	if self:_up() then
		local ok, value = pcall(function()
			return self.map:GetAsync(key)
		end)
		-- S1: a lobby made while MemoryStore was down lives in `mem`
		if ok and value ~= nil then return value, false end
		if not ok then
			self:_fail("get", value)
			unknown = true
		end
	elseif self.map ~= nil then
		unknown = true -- the retry window: MemoryStore is not being asked
	end
	self:_sweep()
	local slot = self.mem[key]
	if slot then return slot.value, false end
	return nil, unknown
end

function Registry:set(key: string, value: any): boolean
	if self:_up() then
		local ok, err = pcall(function()
			self.map:SetAsync(key, value, P.RECORD_TTL)
		end)
		if ok then
			-- FAULT HUNT 2026-10-11: the live record is the truth again. A copy
			-- left in `mem` by a heartbeat during a MemoryStore blip used to
			-- pin the lobby in memory for good (update prefers mem), so other
			-- servers' members saw it expire and were dropped.
			self.mem[key] = nil
			return true
		end
		self:_fail("set", err)
	end
	self.mem[key] = { value = value, expires = os.time() + P.RECORD_TTL }
	return true
end

function Registry:remove(key: string)
	if self:_up() then
		local ok, err = pcall(function()
			self.map:RemoveAsync(key)
		end)
		if not ok then self:_fail("remove", err) end
	end
	self.mem[key] = nil
end

--[[
	Read-modify-write. `transform(old)` returns the new value, or nil to abort.
	Returns (committed, newValue). Aborting is how every guard in this file is
	expressed — "lobby is full", "you are not the host", "it already launched"
	— because the check and the write have to be the same operation or two
	players pressing join at once both fit into the last slot.
]]
function Registry:update(key: string, transform: (any) -> any): (boolean, any)
	if self:_up() and self.mem[key] == nil then -- S1: a mem-only lobby stays in mem
		local committed = false
		local ok, result = pcall(function()
			return self.map:UpdateAsync(key, function(old)
				local new = transform(old)
				if new == nil then return nil end
				committed = true
				return new
			end, P.RECORD_TTL)
		end)
		if ok then
			return committed, result
		end
		self:_fail("update", result)
	end

	self:_sweep()
	local slot = self.mem[key]
	local new = transform(slot and slot.value or nil)
	if new == nil then
		return false, slot and slot.value or nil
	end
	self.mem[key] = { value = new, expires = os.time() + P.RECORD_TTL }
	return true, new
end

function Registry:list(count: number): { any }
	if self:_up() then
		local ok, items = pcall(function()
			return self.map:GetRangeAsync(Enum.SortDirection.Ascending, math.clamp(count, 1, 200))
		end)
		if ok and typeof(items) == "table" then
			local out = {}
			for _, item in ipairs(items) do
				if item.value then table.insert(out, item.value) end
			end
			return out
		end
		self:_fail("list", items)
	end

	self:_sweep()
	local out = {}
	for _, slot in pairs(self.mem) do
		table.insert(out, slot.value)
		if #out >= count then break end
	end
	return out
end

function Registry:mode(): string
	return self.live and "cross-server" or "in-memory"
end

-- ─────────────────────────────────────────────────────────────────────
-- Tickets — what a reserved GAME server is FOR.
--
-- TeleportData rides through the client, so a player can edit it: it is fine
-- as a hint and wrong as the authority on which difficulty the party agreed
-- or who is in the firm. ReserveServer hands back the new server's
-- PrivateServerId as its second value, and that server can read its own
-- `game.PrivateServerId` — so the MENU writes a ticket under that key before
-- anyone moves, and the GAME server reads it on arrival. Nobody but a server
-- can write it.
--
-- No in-memory fallback, deliberately: a ticket only means anything across
-- servers. If MemoryStore is down the GAME side falls back to TeleportData,
-- and then to a default run, so a party is never stranded on a dead floor.
-- ─────────────────────────────────────────────────────────────────────
local Tickets = {}

function Tickets.map(): any?
	local ok, map = pcall(function()
		return MemoryStoreService:GetSortedMap(P.TICKET_MAP or "BrokeStreetLaunch_v1")
	end)
	return if ok then map else nil
end

function Tickets.write(map: any?, privateServerId: string, ticket: any): boolean
	if not map or privateServerId == "" then return false end
	local ok, err = pcall(function()
		map:SetAsync(privateServerId, ticket, P.TICKET_TTL or 900)
	end)
	if not ok then warn("[Party] ticket write failed: " .. tostring(err)) end
	return ok
end

-- Read with a short retry: the MENU writes a moment before the teleport, and
-- MemoryStore is fast but not instant across regions.
function Tickets.read(map: any?, privateServerId: string): any?
	if not map or privateServerId == "" then return nil end
	for attempt = 1, 4 do
		local ok, value = pcall(function()
			return map:GetAsync(privateServerId)
		end)
		if ok and typeof(value) == "table" then return value end
		-- TELEPORT SPEED (2026-10-14): no sleep after the LAST read; it only
		-- delayed the teleport-data fallback by 3 s
		if attempt < 4 then task.wait(0.75 * attempt) end
	end
	return nil
end

-- ─────────────────────────────────────────────────────────────────────
-- Returns — the lobby's ticket HOME (LOBBY SURVIVES A RUN, 2026-10-12).
--
-- The mirror image of Tickets. When a run ends, the GAME server writes the
-- party's return descriptor (who played and is still here, who hosted, the
-- difficulty, public/private, the old code) under a random return id, and
-- puts only that id (plus a copy of the descriptor, as a hint) in the
-- TeleportData. A MENU server trusts the copy it READS BACK, never the one a
-- client carried: a forged TeleportData can name a return id, but it cannot
-- write the record behind it.
--
-- Studio-gated exactly like the lobby registry (studioKeepsLobbiesLocal):
-- a Studio playtest never reads or writes a live return descriptor. It
-- cannot teleport anyway, so the map is simply nil there.
-- ─────────────────────────────────────────────────────────────────────
local Returns = {}

function Returns.map(): any?
	if studioKeepsLobbiesLocal() then return nil end
	local ok, map = pcall(function()
		return MemoryStoreService:GetSortedMap(P.RETURN_MAP or "BrokeStreetReturn_v1")
	end)
	return if ok then map else nil
end

function Returns.write(map: any?, id: string, desc: any): boolean
	if not map or id == "" then return false end
	local ok, err = pcall(function()
		map:SetAsync(id, desc, P.RETURN_TTL or 600)
	end)
	if not ok then warn("[Party] return descriptor write failed: " .. tostring(err)) end
	return ok
end

--[[
	(descriptor?, unknown). Same contract as Registry:get (FAULT HUNT
	2026-10-11): `unknown` is true when MemoryStore did not ANSWER, which is
	not the same as "there is no such return". A known miss is retried once
	(the GAME writes a moment before the teleport; MemoryStore is fast but not
	instant across regions), then believed.
]]
function Returns.read(map: any?, id: string): (any?, boolean)
	if not map or id == "" then return nil, true end
	local unknown = true
	for attempt = 1, 3 do
		local ok, value = pcall(function()
			return map:GetAsync(id)
		end)
		if ok and typeof(value) == "table" then return value, false end
		unknown = not ok
		if attempt < 3 then task.wait(0.6 * attempt) end
	end
	return nil, unknown
end

--[[
	When the old code is taken by a stranger's lobby, the first MENU server to
	notice mints a new one and records it HERE, first writer wins, so a member
	who landed on a different MENU server follows to the same code instead of
	founding a second lobby. Returns the code everyone should use (ours, or
	the one another server got in first with), or nil if MemoryStore failed.
]]
function Returns.claimCode(map: any?, id: string, code: string): string?
	if not map or id == "" then return nil end
	local final: string? = nil
	local ok = pcall(function()
		map:UpdateAsync(id, function(old)
			if typeof(old) ~= "table" then return nil end
			if typeof(old.lobbyCode) == "string" then
				final = old.lobbyCode
				return nil
			end
			old.lobbyCode = code
			final = code
			return old
		end, P.RETURN_TTL or 600)
	end)
	return if ok then final else nil
end

-- ─────────────────────────────────────────────────────────────────────
-- helpers
-- ─────────────────────────────────────────────────────────────────────
local rng = Random.new()

local function makeCode(): string
	local alpha = P.CODE_ALPHABET
	local n = #alpha
	local out = table.create(P.CODE_LENGTH)
	for i = 1, P.CODE_LENGTH do
		local j = rng:NextInteger(1, n)
		out[i] = alpha:sub(j, j)
	end
	return table.concat(out)
end

--[[
	Normalise and validate a code off the wire. Returns nil for anything that is
	not exactly CODE_LENGTH characters drawn from CODE_ALPHABET. The alphabet
	deliberately omits I, O, 0 and 1 (Config), so a player typing "1" off a
	friend's screen is rejected here rather than silently missing the lobby.
]]
local function validCode(s: any): string?
	if typeof(s) ~= "string" then return nil end
	if #s > 32 then return nil end                      -- do not upper() a novel
	local clean = (s:upper():gsub("[^%w]", ""))
	if #clean ~= P.CODE_LENGTH then return nil end
	for i = 1, #clean do
		if not P.CODE_ALPHABET:find(clean:sub(i, i), 1, true) then return nil end
	end
	return clean
end

local function validDifficulty(id: any): string?
	if typeof(id) ~= "string" then return nil end
	for _, d in ipairs(Config.DIFFICULTIES) do
		if d.id == id then return d.id end
	end
	return nil
end

local function defaultDifficulty(): string
	return Config.DIFFICULTIES[2].id
end

local function memberIndex(record: any, userId: number): number?
	if typeof(record) ~= "table" or typeof(record.members) ~= "table" then return nil end
	for i, m in ipairs(record.members) do
		if m.userId == userId then return i end
	end
	return nil
end

local function allReady(record: any): boolean
	for _, m in ipairs(record.members) do
		if not m.ready then return false end
	end
	return true
end

--[[
	`name` is the username and `display` is the label. Both travel, and they
	have to, because a lobby is CROSS-SERVER: the browser lists parties held on
	other servers and the roster crosses in TeleportData. Resolving a display
	name at render time only works for players in your own server, so for the
	people a party browser is most useful for it would silently fall back to
	the username. The label has to ride along in the record.
]]
local function rosterOf(record: any): { any }
	local out = {}
	for _, m in ipairs(record.members) do
		table.insert(out, { userId = m.userId, name = m.name, display = m.display })
	end
	return out
end

--[[
	Round:startRun(roster, difficultyId) wants a FLAT ARRAY OF NAME STRINGS and
	silently discards anything else in the array. Party's own roster carries
	userIds as well, because the client needs them to tell "you" from "them" in
	the member list.

	So the launch hooks hand over `names` FIRST — exactly what Round wants, so
	Main's hook can forward its first two arguments untouched — and the richer
	roster third for anything that needs userIds. Getting that order wrong is
	invisible: Round would keep an empty roster and the run summary would have
	no names in it, with nothing logged.
]]
local function namesOf(roster: any): { string }
	local out = {}
	if typeof(roster) ~= "table" then return out end
	for _, m in ipairs(roster) do
		if typeof(m) == "table" and typeof(m.name) == "string" then
			table.insert(out, m.name)
		elseif typeof(m) == "string" then
			table.insert(out, m)
		end
	end
	return out
end

-- LOBBY SURVIVES A RUN (2026-10-12): what the GAME server needs to know about
-- the lobby that launched a run, to send the same lobby home at the end.
local function lobbyMeta(record: any): any
	return { code = record.code, hostUserId = record.hostUserId, public = record.public and true or false }
end

-- ─────────────────────────────────────────────────────────────────────
-- THE WAY BACK — pure pieces (LOBBY SURVIVES A RUN, 2026-10-12)
--
-- The owner: "Lobby should save from game when the rounds end in the actual
-- game and should take them back to the Stonk Street place with the same
-- people in the same lobby." These three functions are the whole rule, kept
-- free of services so Dev/Tests/LobbyReturn can drive them with fakes.
--
--   buildReturn   GAME, at the end of a run: who goes back as a lobby
--   checkReturn   MENU, on arrival: is this descriptor sane, and is this
--                 player really in it
--   mergeReturn   MENU, inside Registry:update: found or join the lobby
-- ─────────────────────────────────────────────────────────────────────

--[[
	`runLobby` is { code, hostUserId, public } from the launch ticket, and nil
	for a SOLO run — a solo run goes home to the plain menu, as it always did
	(nobody asked for a lobby of one they never made). `roster` is the run's
	roster in lobby order and `present` the userIds still in this server: a
	player who left mid-run is not in it, and nobody who was not in the run
	can be (the server is reserved; this is belt and braces). The host is the
	old host if they are still here, else the next member in lobby order.
]]
local function buildReturn(runLobby: any, roster: any, present: { [number]: boolean },
	difficulty: string?, returnId: string, now: number): any?
	if typeof(runLobby) ~= "table" or typeof(roster) ~= "table" then return nil end
	local members: { number } = {}
	for _, m in ipairs(roster) do
		local uid = typeof(m) == "table" and m.userId or nil
		if typeof(uid) == "number" and present[uid] and not table.find(members, uid) then
			table.insert(members, uid)
		end
		if #members >= (Config.MAX_PLAYERS or 4) then break end
	end
	if #members == 0 then return nil end
	local host = if table.find(members, runLobby.hostUserId) then runLobby.hostUserId else members[1]
	return {
		v = 1,
		id = returnId,
		code = validCode(runLobby.code), -- nil: the MENU mints one
		hostUserId = host,
		members = members,
		difficulty = validDifficulty(difficulty) or defaultDifficulty(),
		public = runLobby.public == true,
		at = now,
		fromJob = game.JobId,
	}
end

--[[
	Shape-check a descriptor and confirm `userId` is in it. Returns (clean,
	nil) or (nil, why). A forged one dies here: an id that is not a short
	string, a code that is not a code, more members than a lobby holds, a host
	who was not in the party, a stale timestamp, or a player who was not in
	that run.
]]
local function checkReturn(desc: any, userId: number, now: number): (any?, string?)
	if typeof(desc) ~= "table" then return nil, "no descriptor" end
	if typeof(desc.id) ~= "string" or #desc.id == 0 or #desc.id > 64 then return nil, "bad return id" end
	if typeof(desc.members) ~= "table" then return nil, "no members" end
	local members: { number } = {}
	for _, uid in ipairs(desc.members) do
		if typeof(uid) ~= "number" or uid ~= math.floor(uid) then return nil, "bad member" end
		if not table.find(members, uid) then table.insert(members, uid) end
	end
	if #members == 0 then return nil, "no members" end
	if #members > (Config.MAX_PLAYERS or 4) then return nil, "too many members" end
	local code: string? = nil
	if desc.code ~= nil then
		code = validCode(desc.code)
		if not code or desc.code ~= code then return nil, "bad code" end
	end
	local lobbyCode: string? = nil
	if desc.lobbyCode ~= nil then
		lobbyCode = validCode(desc.lobbyCode)
		if not lobbyCode or desc.lobbyCode ~= lobbyCode then return nil, "bad code" end
	end
	if typeof(desc.hostUserId) ~= "number" or not table.find(members, desc.hostUserId) then
		return nil, "host not in the party"
	end
	local at = tonumber(desc.at)
	if not at or now - at > (P.RETURN_STALE or 300) or at > now + 60 then return nil, "stale" end
	if not table.find(members, userId) then return nil, "not in that run" end
	return {
		v = 1,
		id = desc.id,
		code = code,
		lobbyCode = lobbyCode,
		hostUserId = desc.hostUserId,
		members = members,
		difficulty = validDifficulty(desc.difficulty) or defaultDifficulty(),
		public = desc.public == true,
		at = at,
	}, nil
end

-- Seats a re-formed lobby is still holding for crew who have not landed yet
-- (not counting `except`, the player asking). Zero once RETURN_GRACE is up.
local function returnReserved(record: any, now: number, except: number?): number
	if typeof(record.returnMembers) ~= "table" then return 0 end
	if (tonumber(record.returnUntil) or 0) < now then return 0 end
	local n = 0
	for _, uid in ipairs(record.returnMembers) do
		if uid ~= except and not memberIndex(record, uid) then n += 1 end
	end
	return n
end

--[[
	Who hosts a re-formed lobby: the old host whenever they are in it (a slow
	teleport does not cost them the lobby); otherwise, while the seats are
	held, the earliest member in the old lobby order who has landed (so the
	"next member" rule does not depend on whose teleport was quickest);
	after that, whoever hosts now keeps it. Only the host's ready flag moves:
	the host is implicitly ready (see create), a demoted interim host is not.
]]
local function settleReturnHost(record: any, now: number)
	local want: number? = nil
	if memberIndex(record, record.returnHost) then
		want = record.returnHost
	elseif (tonumber(record.returnUntil) or 0) >= now and typeof(record.returnMembers) == "table" then
		for _, uid in ipairs(record.returnMembers) do
			if memberIndex(record, uid) then want = uid break end
		end
	end
	if not want or want == record.hostUserId then return end
	local old = memberIndex(record, record.hostUserId)
	if old then record.members[old].ready = false end
	local i = memberIndex(record, want) :: number
	local heir = record.members[i]
	heir.ready = true
	record.hostUserId = heir.userId
	record.hostName = heir.name
	record.hostDisplay = heir.display
end

--[[
	The Registry:update transform, pure. `member` is { userId, name, display }
	from the real Player. Returns (record, verdict) — record nil means abort:
	  "created"  nothing (or a long-dead launch) under this code: found it
	  "joined"   our lobby, re-formed by an earlier arrival: take a seat
	  "already"  already seated (a second PlayerAdded, a retry)
	  "full"     our lobby, but no seat (a stranger joined after the hold)
	  "started"  our lobby already went again without this player
	  "foreign"  a stranger's lobby holds this code: mint another
	Ready flags start clear for everyone but the host.
]]
local function mergeReturn(old: any, desc: any, member: any, code: string, now: number): (any?, string)
	if typeof(old) == "table" and old.returnId == desc.id and typeof(old.members) == "table" then
		if memberIndex(old, member.userId) then return old, "already" end
		if old.launchCode then return nil, "started" end
		if #old.members >= (tonumber(old.max) or Config.MAX_PLAYERS) then return nil, "full" end
		-- seat them in the old lobby order
		local order = old.returnMembers or desc.members
		local mine = table.find(order, member.userId) or math.huge
		local at = #old.members + 1
		for i, m in ipairs(old.members) do
			local theirs = table.find(order, m.userId) or math.huge
			if theirs > mine then at = i break end
		end
		table.insert(old.members, at, {
			userId = member.userId, name = member.name, display = member.display, ready = false,
		})
		settleReturnHost(old, now)
		return old, "joined"
	end
	if typeof(old) == "table" then
		-- A launched record is a lobby already on its way to a run. The one this
		-- party left behind was removed at launch (or ran out its RECORD_TTL
		-- long before a run ends), so only a fresh launch is somebody else's.
		local launchedAgo = now - (tonumber(old.launchedAt) or 0)
		if not old.launchCode or launchedAgo < 60 then return nil, "foreign" end
	end
	local record = {
		code = code,
		hostUserId = member.userId,
		hostName = member.name,
		hostDisplay = member.display,
		difficulty = desc.difficulty,
		members = { { userId = member.userId, name = member.name, display = member.display, ready = true } },
		max = Config.MAX_PLAYERS,
		public = desc.public and true or false,
		launchCode = nil,
		createdAt = now,
		-- the way back: which run this lobby came home from, and whom it waits for
		returnId = desc.id,
		returnHost = desc.hostUserId,
		returnMembers = table.clone(desc.members),
		returnUntil = now + (P.RETURN_GRACE or 30),
	}
	settleReturnHost(record, now)
	return record, "created"
end

-- ─────────────────────────────────────────────────────────────────────
local Party = {}
Party.__index = Party

-- for Dev/Tests/LobbyReturn (2026-10-12)
Party.buildReturn = buildReturn
Party.checkReturn = checkReturn
Party.mergeReturn = mergeReturn
Party.returnReserved = returnReserved
Party.Returns = Returns

function Party.new(deps: any?)
	local self = setmetatable({}, Party)
	deps = deps or {}

	self.round = deps.round
	self.save = deps.save

	self.registry = Registry.new()

	self.byPlayer = {} :: { [number]: string }      -- userId -> lobby code
	self.launched = {} :: { [string]: boolean }     -- codes this server has already acted on
	self.lastBeat = {} :: { [string]: number }      -- code -> os.clock of last TTL refresh
	self.lastReq = {} :: { [number]: number }
	self.lastQuery = {} :: { [number]: number }
	self.lastSolo = {} :: { [number]: number }

	self.pollAccum = 0
	self.polling = false
	self.onLocalLaunchFn = nil :: (({ string }, string, any) -> ())?
	self.onArrivalFn = nil :: (({ string }, string, any) -> ())?
	self.localRunning = false
	self.arrivedRun = false

	-- two-place bookkeeping (see Tickets, _teleport, _onTeleportFailed)
	self.ticketMap = Tickets.map()
	self.ticket = nil :: any              -- GAME: this reserved server's ticket, once read
	self.ticketTried = false
	self.pending = {} :: { [number]: any } -- userId -> an in-flight teleport, for retries
	self.returning = false                 -- GAME: the trip back to the menu has begun

	-- LOBBY SURVIVES A RUN (2026-10-12): see "THE WAY BACK" above
	self.returnStore = Returns.map()       -- nil in Studio (gated like the registry)
	self.runLobby = nil :: any             -- GAME: { code, hostUserId, public } of the lobby that launched this run; nil = solo
	self.runRoster = nil :: any            -- GAME: the arrived roster, in lobby order
	self.runDifficulty = nil :: string?
	self.returnDesc = nil :: any           -- GAME: built once, when the whole server goes home
	self.returnBuilt = false
	self.returnCodes = {} :: { [string]: string } -- MENU: return id -> the code this server re-formed it under
	self.returnSeen = {} :: { [string]: any }     -- MENU: return id -> { desc, trusted, at } (one read per server)

	self.reqEvent = Remotes.get("PartyRequest")
	self.updateEvent = Remotes.get("PartyUpdate")
	self.launchEvent = Remotes.get("LaunchRun")
	self.queryFn = Remotes.fn("PartyQuery")

	-- S1 (2026-10-05): exposed through RemoteGuard for Dev/Tests/RemoteFuzz
	self.reqEvent.OnServerEvent:Connect(RemoteGuard.expose("PartyRequest", function(plr, req)
		self:_onRequest(plr, req)
	end))

	self.queryFn.OnServerInvoke = RemoteGuard.expose("PartyQuery", function(plr, req)
		return self:_onQuery(plr, req)
	end)

	Players.PlayerRemoving:Connect(function(plr)
		self:_playerGone(plr)
	end)

	-- A teleport that fails AFTER TeleportAsync returned arrives here, not as
	-- an error. Without this a player whose teleport bounced sat on a menu
	-- that said "teleporting to the floor" forever.
	TeleportService.TeleportInitFailed:Connect(function(plr, result, message, placeId, options)
		self:_onTeleportFailed(plr, result, message, placeId, options)
	end)

	--[[
		THE OTHER END OF THE TELEPORT. In the GAME role this server is the
		reserved one a party just landed in. What they agreed on is in the
		ticket the MENU wrote under this server's PrivateServerId (TeleportData
		is only the fallback — it is client-carried). Read it and tell Main, once.
	]]
	if PlaceRole.isGame() then
		Players.PlayerAdded:Connect(function(plr)
			self:_arrival(plr)
		end)
		for _, plr in ipairs(Players:GetPlayers()) do
			task.spawn(function() self:_arrival(plr) end)
		end
	else
		-- LOBBY SURVIVES A RUN (2026-10-12): the MENU end of the way back. A
		-- party coming home from a run lands here and is put back in its lobby.
		Players.PlayerAdded:Connect(function(plr)
			self:_returnArrival(plr)
		end)
		for _, plr in ipairs(Players:GetPlayers()) do
			task.spawn(function() self:_returnArrival(plr) end)
		end
	end

	game:BindToClose(function()
		self:_shutdown()
	end)

	print(("[Party] up — %s · registry %s · %s")
		:format(PlaceRole.describe(), self.registry:mode(), self:launchModeName()))

	return self
end

--[[
	Register the fallback launch. Main connects Round here; see the WIRED BY
	MAIN AS block. Nothing in this file assumes Round exists, so a server that
	has not wired it still runs a working menu — it just reports that the run
	could not be started rather than erroring.
]]
function Party:onLocalLaunch(fn: ({ string }, string, any) -> ())
	self.onLocalLaunchFn = fn
end

--[[
	Register the GAME-side arrival. Fires once, on the first teleported player
	to land in this server carrying party teleport data. Identical shape to
	onLocalLaunch on purpose: Main wires the same two lines to both, and the
	difference between the single-place build and the two-place build stops
	being visible above this module.
]]
function Party:onArrival(fn: ({ string }, string, any) -> ())
	self.onArrivalFn = fn
end

-- A roster that came through a client is shape-checked and capped; one from a
-- ticket was written by a server and is only shape-checked.
local function cleanRoster(raw: any): { any }?
	if typeof(raw) ~= "table" then return nil end
	local out = {}
	for _, m in ipairs(raw) do
		if typeof(m) == "table" and typeof(m.userId) == "number" and typeof(m.name) == "string"
			and #m.name <= 40
		then
			table.insert(out, {
				userId = m.userId,
				name = m.name,
				display = if typeof(m.display) == "string" and #m.display <= 40 then m.display else m.name,
			})
		end
		if #out >= (Config.MAX_PLAYERS or 4) then break end
	end
	return if #out > 0 then out else nil
end

function Party:_arrival(plr: Player)
	stamp("ARRIVAL", plr.Name .. " is in the GAME server")
	if self.arrivedRun or self.returning then return end

	-- A GAME server nobody reserved: a public server of the floor place, which
	-- only a stray link can produce. There is no party here and there never
	-- will be — runs begin in the menu — so send them there.
	if not RunService:IsStudio() and game.PrivateServerId == "" then
		print(("[Party] %s landed in an unreserved GAME server — sending them to the menu"):format(plr.Name))
		task.delay(1, function()
			if plr.Parent then self:returnToMenu({ plr }, "stray") end
		end)
		return
	end

	-- 1. The ticket. One read per server, shared by everyone who arrives.
	if not self.ticketTried then
		self.ticketTried = true
		self.ticketReading = true
		self.ticket = Tickets.read(self.ticketMap, game.PrivateServerId)
		self.ticketReading = false
		stamp("ARRIVAL", "ticket read " .. (if typeof(self.ticket) == "table" then "ok" else "MISSED"))
		local atMs = typeof(self.ticket) == "table" and tonumber(self.ticket.atMs) or nil
		if atMs then
			stamp("ARRIVAL", ("first landing %.1f s after the MENU reserved the server (wall clocks)")
				:format((DateTime.now().UnixTimestampMillis - atMs) / 1000))
		end
	end
	while self.ticketReading do task.wait(0.2) end
	if self.arrivedRun then return end

	local data: any = self.ticket
	local source = "ticket"
	if typeof(data) ~= "table" then
		-- 2. TeleportData: client-carried, so a hint and never the authority.
		local ok, joinData = pcall(function()
			return plr:GetJoinData()
		end)
		local td = ok and typeof(joinData) == "table" and joinData.TeleportData or nil
		if typeof(td) == "table" then
			data = td
			source = "teleport data"
		end
	end

	local difficulty = typeof(data) == "table" and validDifficulty(data.difficulty) or nil
	if not difficulty then
		-- 3. Nothing at all. In Studio, Main's auto-start covers this. Live, the
		-- party is in a reserved server it asked for; give the rest of them
		-- ARRIVAL_WAIT to land, then run the day for whoever is here rather
		-- than leave them on a dead floor.
		if not RunService:IsStudio() then self:_arrivalFallback() end
		return
	end

	self.arrivedRun = true
	local roster = cleanRoster(data.roster)
		or { { userId = plr.UserId, name = plr.Name, display = Names.of(plr) } }
	-- S1 (2026-10-05): TeleportData is client-carried. Never show its
	-- `display` (unfiltered text); names come from the real Player when
	-- they are here, else the username it claims.
	if source ~= "ticket" then
		for _, m in ipairs(roster) do
			local p = Players:GetPlayerByUserId(m.userId)
			if p then m.name = p.Name end
			m.display = if p then Names.of(p) else m.name
		end
	end
	print(("[Party] party arrived from the menu (%s) — %s, %d expected"):format(source, difficulty, #roster))

	-- LOBBY SURVIVES A RUN (2026-10-12): remember which lobby launched this
	-- run, so the end of it can send the same lobby home. No `lobby` (a SOLO
	-- ticket, or an old MENU build) means a solo-style return to the menu.
	-- From TeleportData it is only a hint: the code is re-validated, the
	-- members are always who is really here, and the MENU checks it again.
	self.runRoster = roster
	self.runDifficulty = difficulty
	local lob = typeof(data) == "table" and data.lobby or nil
	if typeof(lob) == "table" and typeof(lob.hostUserId) == "number" then
		self.runLobby = { code = validCode(lob.code), hostUserId = lob.hostUserId, public = lob.public == true }
	end

	-- FAULT HUNT 2026-10-11: PlayerAdded is connected in Party.new, but Main
	-- registers onArrival hundreds of lines (and several service builds)
	-- later. A player who lands in that window used to burn `arrivedRun`
	-- on the "NO onArrival HANDLER" branch, and the party's run never
	-- started: a dead floor. Wait for Main instead.
	self:_awaitArrivalHandler()
	stamp("ARRIVAL", "starting the run (" .. source .. ")")
	if self.onArrivalFn then
		local okRun, err = pcall(self.onArrivalFn, namesOf(roster), difficulty, roster)
		if not okRun then
			self.arrivedRun = false
			warn("[Party] onArrival handler errored: " .. tostring(err))
		end
	else
		warn("[Party] a party arrived but NO onArrival HANDLER is registered — the run will not start. " ..
			"See the WIRED BY MAIN AS block in Party.luau.")
	end
end

-- FAULT HUNT 2026-10-11: yields until Main has called onArrival (or
-- ARRIVAL_HANDLER_WAIT seconds pass, after which the old warning stands).
local ARRIVAL_HANDLER_WAIT = 60
function Party:_awaitArrivalHandler()
	local waited = 0
	while not self.onArrivalFn and waited < ARRIVAL_HANDLER_WAIT do
		task.wait(0.25)
		waited += 0.25
	end
end

function Party:_arrivalFallback()
	if self.fallbackArmed then return end
	self.fallbackArmed = true
	task.delay(P.ARRIVAL_WAIT or 25, function()
		if self.arrivedRun or self.returning then return end
		local here = Players:GetPlayers()
		if #here == 0 then return end
		self.arrivedRun = true
		local roster = {}
		for _, p in ipairs(here) do
			table.insert(roster, { userId = p.UserId, name = p.Name, display = Names.of(p) })
		end
		local difficulty = defaultDifficulty()
		warn(("[Party] no ticket and no teleport data after %ds — running a %s day for the %d here")
			:format(P.ARRIVAL_WAIT or 25, difficulty, #roster))
		-- LOBBY SURVIVES A RUN (2026-10-12): nothing says which lobby this was,
		-- but two or more people in a reserved server came as one. They go home
		-- as a PRIVATE lobby under a fresh code (the safe guess); one goes home
		-- as solo.
		self.runRoster = roster
		self.runDifficulty = difficulty
		if #roster >= 2 then
			self.runLobby = { code = nil, hostUserId = roster[1].userId, public = false }
		end
		self:_awaitArrivalHandler() -- FAULT HUNT 2026-10-11 (see _arrival)
		if self.onArrivalFn then
			local ok, err = pcall(self.onArrivalFn, namesOf(roster), difficulty, roster)
			if not ok then
				self.arrivedRun = false
				warn("[Party] onArrival handler errored: " .. tostring(err))
			end
		end
	end)
end

--[[
	BACK TO THE MENU. The GAME place's half of the round trip: when a run is
	over, everyone in this reserved server goes back to the MENU place, which
	is where the shop, the leaderboards and the next lobby live.

	Studio cannot teleport, so there it only says so; the single-place menu
	path is what a Studio playtest exercises. Profiles are handed off first
	(Save:handoff) for the same reason as the outbound trip.
]]
function Party:returnToMenu(players: { Player }?, reason: string?)
	if not PlaceRole.isGame() then return end
	local list = players or Players:GetPlayers()
	if #list == 0 then return end
	if players == nil then self.returning = true end

	-- LOBBY SURVIVES A RUN (2026-10-12): the whole server going home (the end
	-- of a run, or a soft shutdown) takes its lobby with it. Built once, so a
	-- member sent later by _handoffFailed's retry carries the SAME return id
	-- and still lands in the same lobby.
	local data: any = { from = "game", reason = reason }
	local fresh = false
	if players == nil and not self.returnBuilt then
		self.returnBuilt = true
		fresh = self:_buildReturnDesc() ~= nil
	end
	local desc = self.returnDesc
	if desc then
		local hint = true
		for _, plr in ipairs(list) do
			if not table.find(desc.members, plr.UserId) then hint = false break end
		end
		-- TeleportData carries a copy as a hint; the MENU reads the real one back
		if hint then data.ret = desc end
	end

	for _, plr in ipairs(list) do
		-- `lobby` only changes the travel card's line (Travel.client)
		self.launchEvent:FireClient(plr, { mode = "return", reason = reason, lobby = data.ret ~= nil })
	end
	-- after the card is up: this write yields, and the card is what says "wait"
	if fresh and PlaceRole.canTeleport() then
		local wrote = Returns.write(self.returnStore, desc.id, desc)
		print(("[Party] return descriptor %s %s"):format(desc.id, if wrote then "written" else "NOT written (teleport data only)"))
	end

	if not PlaceRole.canTeleport() then
		print(("[Party] would send %d player(s) back to the menu (%s)%s — Studio cannot teleport")
			:format(#list, tostring(reason),
				if data.ret then (" as lobby %s"):format(tostring(desc.code or "(new code)")) else ""))
		return
	end
	-- One TeleportAsync for the whole list (_send): see "THE WAY BACK" in
	-- docs/HANDOFF_2026-10-10.md for why it is a public MENU server and not a
	-- reserved one.
	self:_send(list, Config.PLACES.MENU, nil, data, "RETURN")
end

--[[
	LOBBY SURVIVES A RUN (2026-10-12). The return descriptor for everyone still
	in this server who played the run. returnToMenu writes it to MemoryStore
	BEFORE anyone moves (the MENU trusts that copy, not TeleportData). Never
	written from Studio: Returns.map() is nil there (studioKeepsLobbiesLocal),
	and Studio cannot teleport anyway. A failed write is not fatal: the MENU
	then falls back to the TeleportData hint, limited to the players who land
	with it.
]]
function Party:_buildReturnDesc(): any?
	local present: { [number]: boolean } = {}
	for _, p in ipairs(Players:GetPlayers()) do present[p.UserId] = true end
	local id = game:GetService("HttpService"):GenerateGUID(false)
	local desc = buildReturn(self.runLobby, self.runRoster, present, self.runDifficulty, id, os.time())
	self.returnDesc = desc
	if not desc then
		print("[Party] going home as solo (no lobby launched this run)")
		return nil
	end
	print(("[Party] lobby %s goes home with %d member(s), host %d")
		:format(tostring(desc.code or "(new code)"), #desc.members, desc.hostUserId))
	return desc
end

--[[
	LOBBY SURVIVES A RUN (2026-10-12) — the MENU end. A player arriving from
	the GAME place with a return id in their TeleportData is put back in the
	lobby their run came from.

	TRUST. The descriptor is read back from MemoryStore under the return id
	(one read per id per server, shared by everyone who lands here). Only a
	GAME server can write it, so a client that edits its TeleportData can
	point at a return id but not invent the party behind it; checkReturn
	then requires the player to be in it.
	  * MemoryStore ANSWERED "no such return": refused (forged, or expired).
	  * MemoryStore did NOT answer (FAULT HUNT 2026-10-11's rule: unknown is
	    not "gone"): the TeleportData copy is used as a hint, checked the same
	    way. Each player can only seat themselves, and only players who land
	    with the same unguessable return id end up together, so the worst a
	    forged copy does is choose the difficulty of its own lobby.
]]
function Party:_returnArrival(plr: Player)
	local ok, joinData = pcall(function()
		return plr:GetJoinData()
	end)
	local td = ok and typeof(joinData) == "table" and joinData.TeleportData or nil
	if typeof(td) ~= "table" or td.from ~= "game" or typeof(td.ret) ~= "table" then return end
	local id = td.ret.id
	if typeof(id) ~= "string" or #id == 0 or #id > 64 then return end

	local seen = self.returnSeen[id]
	if not seen then
		-- sweep old entries (a long-lived MENU server sees many runs come home)
		local now = os.time()
		for k, v in pairs(self.returnSeen) do
			if now - v.at > (P.RETURN_TTL or 600) then self.returnSeen[k] = nil end
		end
		local stored, unknown = Returns.read(self.returnStore, id)
		if typeof(stored) == "table" then
			seen = { desc = stored, trusted = true, at = now }
		elseif unknown then
			seen = { desc = td.ret, trusted = false, at = now }
			warn(("[Party] return %s: MemoryStore did not answer — using the teleport data, checked"):format(id))
		else
			seen = { desc = nil, trusted = false, at = now }
		end
		-- a concurrent arrival may have filled it while we read: keep the first
		seen = self.returnSeen[id] or seen
		self.returnSeen[id] = seen
	end
	if not seen.desc then
		print(("[Party] %s came home with return %s, which no GAME server wrote — plain menu"):format(plr.Name, id))
		return
	end
	if not plr.Parent then return end
	local joined, why = self:rejoinReturn(plr, seen.desc, seen.trusted)
	if not joined then
		print(("[Party] %s not put back in a lobby: %s"):format(plr.Name, tostring(why)))
	end
end

--[[
	Seat `plr` in the lobby `desc` describes, founding it if they are the first
	of the party to land (on any MENU server: the registry is cross-server, so
	a member whose teleport went to a different server still lands in it).
	Returns (ok, why). Never touches a player already in a lobby.
]]
function Party:rejoinReturn(plr: Player, desc: any, trusted: boolean?): (boolean, string)
	local now = os.time()
	local clean, bad = checkReturn(desc, plr.UserId, now)
	if not clean then return false, bad or "rejected" end
	if self.byPlayer[plr.UserId] then return false, "already in a lobby" end

	local member = { userId = plr.UserId, name = plr.Name, display = Names.of(plr) }
	local code: string? = self.returnCodes[clean.id] or clean.lobbyCode or clean.code
	for _ = 1, CODE_TRIES do
		if not code then
			local fresh = makeCode()
			-- trusted: agree the new code with the other MENU servers (first wins)
			if trusted then fresh = Returns.claimCode(self.returnStore, clean.id, fresh) or fresh end
			code = fresh
		end
		local tryCode = code :: string
		local verdict = "?"
		local committed, record = self.registry:update(tryCode, function(old)
			local new, v = mergeReturn(old, clean, member, tryCode, os.time())
			verdict = v
			return new
		end)
		if verdict == "foreign" then
			code = nil -- a stranger has this code; mint another
			continue
		end
		if not committed or typeof(record) ~= "table" then
			return false, verdict
		end
		self.returnCodes[clean.id] = tryCode
		self.byPlayer[plr.UserId] = tryCode
		self.launched[tryCode] = nil
		if record.hostUserId == plr.UserId then self.lastBeat[tryCode] = os.clock() end
		self:_pushLobby(record)
		print(("[Party] %s is back in %s lobby %s (%s, %d/%d, %s)"):format(plr.Name,
			record.public and "PUBLIC" or "PRIVATE", tryCode, verdict, #record.members,
			tonumber(record.max) or 0, if trusted then "descriptor" else "teleport data"))
		return true, verdict
	end
	return false, "no free code"
end

--[[
	The one place a teleport is issued. Hands every profile off, records the
	attempt so TeleportInitFailed can retry it, then teleports. Returns false
	if TeleportAsync threw outright (the async failures arrive later).
]]
function Party:_send(players: { Player }, placeId: number, accessCode: string?, data: any, label: string): boolean
	local options = Instance.new("TeleportOptions")
	if accessCode then
		options.ReservedServerAccessCode = accessCode
	end
	options:SetTeleportData(data)

	--[[
		S1 (2026-10-05): ONLY a player whose profile was handed off goes. The
		handoff used to be fire-and-forget, so a failed save still teleported
		and the old server's last write was then refused as "session moved":
		a rollback. A player whose handoff fails HANDOFF_TRIES times stays
		here (_handoffFailed).
	]]
	local save: any = self.save
	local going: { Player } = {}
	local stuck: { Player } = {}
	-- TELEPORT SPEED (2026-10-14): the handoffs used to run one player after
	-- another, so a party of four waited out four DataStore round trips (and
	-- each one's retries) before anyone moved. Each player's handoff is its
	-- own key and its own write, so they now run side by side and the trip
	-- waits for the slowest one. The rule is unchanged: only a player whose
	-- handoff said true goes; the others stay (_handoffFailed).
	local handedBy: { [Player]: boolean } = {}
	local function handOne(plr: Player)
		local handed = true
		if save and save.handoff then
			handed = false
			for attempt = 1, HANDOFF_TRIES do
				local okH, res = pcall(save.handoff, save, plr)
				if okH and res == true then handed = true break end
				if not plr.Parent then break end
				if attempt < HANDOFF_TRIES then task.wait(0.5 * attempt) end
			end
		end
		handedBy[plr] = handed
	end
	if #players <= 1 then
		for _, plr in ipairs(players) do handOne(plr) end
	else
		-- wait on a counter, like Save:flushAll. No deadline on purpose: every
		-- handoff ends on its own (HANDOFF_TRIES, Save's SAVE_RETRIES and
		-- BUDGET_WAIT_CAP), and going without an answer would teleport a
		-- player whose profile might not be released.
		local remaining = #players
		for _, plr in ipairs(players) do
			task.spawn(function()
				local okH, errH = pcall(handOne, plr)
				if not okH then
					warn("[Party] handoff errored: " .. tostring(errH))
					handedBy[plr] = false
				end
				remaining -= 1
			end)
		end
		while remaining > 0 do
			task.wait(0.05)
		end
	end
	stamp(label, ("handoffs done (%d player(s))"):format(#players))
	for _, plr in ipairs(players) do
		local handed = handedBy[plr] == true
		local prior = self.pending[plr.UserId]
		self.pending[plr.UserId] = {
			placeId = placeId, options = options, label = label, data = data,
			tries = (prior and prior.label == label) and prior.tries or 1,
		}
		if handed then
			table.insert(going, plr)
		elseif plr.Parent then
			table.insert(stuck, plr)
		end
	end
	for _, plr in ipairs(stuck) do
		warn(("[Party] %s: save handoff for %s failed %d times — not teleporting them"):format(label, plr.Name, HANDOFF_TRIES))
		self:_handoffFailed(plr, label)
	end
	if #going == 0 then return false end
	players = going

	local ok, err = pcall(function()
		TeleportService:TeleportAsync(placeId, players, options)
	end)
	if ok then
		print(("[Party] %s teleporting %d player(s) to place %d"):format(label, #players, placeId))
		stamp(label, "TeleportAsync returned (Roblox's part starts here)")
		return true
	end
	warn(("[Party] %s TeleportAsync threw (%s)"):format(label, tostring(err)))
	for _, plr in ipairs(players) do
		self:_teleportGaveUp(plr, tostring(err))
	end
	return false
end

--[[
	S1 (2026-10-05): the profile could not be saved and released, so this
	player must not leave yet. MENU: the day runs here (_teleportGaveUp's
	local path) on the profile this server still owns and saves. GAME (the
	trip home): the return is tried again in 10 s, up to three times, then
	_teleportGaveUp (the honest kick; PlayerRemoving's final write runs).
]]
function Party:_handoffFailed(plr: Player, label: string)
	if PlaceRole.isGame() then
		self.handoffRetries = self.handoffRetries or {}
		local n = (self.handoffRetries[plr.UserId] or 0) + 1
		self.handoffRetries[plr.UserId] = n
		if n <= 3 then
			self.pending[plr.UserId] = nil
			task.delay(10, function()
				if plr.Parent then self:returnToMenu({ plr }, "retry") end
			end)
			return
		end
	end
	self:_teleportGaveUp(plr, "save handoff failed (" .. tostring(label) .. ")")
end

function Party:_onTeleportFailed(plr: Player, result: Enum.TeleportResult, message: string, placeId: number, options: any)
	local p = self.pending[plr.UserId]
	if not p then return end
	warn(("[Party] teleport for %s failed (%s: %s), attempt %d/%d")
		:format(plr.Name, tostring(result), tostring(message), p.tries, P.TELEPORT_TRIES or 3))

	-- Flooded / Failure are transient; retry the SAME options, so a party
	-- member still lands in the same reserved server as everyone else.
	local transient = result == Enum.TeleportResult.Flooded or result == Enum.TeleportResult.Failure
		or result == Enum.TeleportResult.Unknown
	if transient and p.tries < (P.TELEPORT_TRIES or 3) then
		p.tries += 1
		task.delay(1.5 * p.tries, function()
			if not plr.Parent or self.pending[plr.UserId] ~= p then return end
			local ok, err = pcall(function()
				TeleportService:TeleportAsync(p.placeId, { plr }, p.options)
			end)
			if not ok then self:_teleportGaveUp(plr, tostring(err)) end
		end)
		return
	end
	self:_teleportGaveUp(plr, tostring(message))
end

--[[
	The teleport is not going to happen. The player is still in this server,
	so take their profile back and give them something that works:
	  MENU  run the day right here — START never dead-ends (see header).
	  GAME  the trip home failed; say so and let them leave. Kicking with a
	        sentence is the only honest option: the run is over and this
	        reserved server has nothing else to offer.
]]
function Party:_teleportGaveUp(plr: Player, why: string)
	local p = self.pending[plr.UserId]
	self.pending[plr.UserId] = nil
	local save: any = self.save
	if save and save.reclaim then
		save:reclaim(plr)
	end
	if PlaceRole.isGame() then
		plr:Kick("The lift back to the lobby is stuck. Rejoin STONK STREET to get back to the menu.")
		return
	end
	local data = p and p.data or {}
	local difficulty = validDifficulty(data.difficulty) or defaultDifficulty()
	local roster = cleanRoster(data.roster)
		or { { userId = plr.UserId, name = plr.Name, display = Names.of(plr) } }
	warn(("[Party] giving up on %s's teleport (%s) — running the day here"):format(plr.Name, why))
	self.launchEvent:FireClient(plr, { mode = "failed", message = "The lift is stuck. Running the day here instead." })
	self:_localLaunch({ plr }, difficulty, roster, "FAILED TELEPORT")
end

--[[
	Reserve the GAME server and write its ticket. Returns the access code, or
	nil if the reserve failed (the caller falls back to a local run).
]]
function Party:_reserve(difficulty: string, roster: any, label: string, lobby: any?): string?
	local ok, accessCode, privateServerId = pcall(function()
		return TeleportService:ReserveServer(Config.PLACES.GAME)
	end)
	if not ok or typeof(accessCode) ~= "string" or #accessCode == 0 then
		warn("[Party] ReserveServer failed (" .. tostring(accessCode) .. ")")
		return nil
	end
	stamp(label, "ReserveServer answered")
	local wrote = Tickets.write(self.ticketMap, tostring(privateServerId or ""), {
		difficulty = difficulty,
		roster = roster,
		label = label,
		-- LOBBY SURVIVES A RUN (2026-10-12): { code, hostUserId, public } of
		-- the launching lobby, so the GAME server can send that lobby home at
		-- the end. nil for SOLO.
		lobby = lobby,
		at = os.time(),
		atMs = DateTime.now().UnixTimestampMillis, -- TELEPORT SPEED (2026-10-14): the GAME logs START -> landed
		fromJob = game.JobId,
	})
	stamp(label, "ticket write answered")
	print(("[Party] %s reserved a GAME server — ticket %s"):format(label, wrote and "written" or "NOT written (teleport data only)"))
	return accessCode
end

--[[
	THE SELF-TEST (dev panel). Everything a real START does short of moving
	anyone: reserve a GAME server, write its ticket, read the ticket back the
	way the GAME server would, and clean up. Proves in a LIVE menu server that
	matchmaking will work, without a second account. Studio cannot reserve, so
	there it only reports why. Returns (passed, report).
]]
function Party:selfTest(): (boolean, string)
	local lines = {
		"role " .. PlaceRole.describe(),
		("places MENU %d / GAME %d · registry %s"):format(Config.PLACES.MENU, Config.PLACES.GAME, self.registry:mode()),
	}
	if not PlaceRole.canTeleport() then
		table.insert(lines, if RunService:IsStudio()
			then "STUDIO: Roblox never lets Studio reserve or teleport. Publish both places and run this from a live menu server."
			else "Config.PLACES.GAME is 0 — nothing to teleport to.")
		return false, table.concat(lines, "\n")
	end
	local t0 = os.clock()
	local ok, accessCode, privateServerId = pcall(function()
		return TeleportService:ReserveServer(Config.PLACES.GAME)
	end)
	if not ok or typeof(accessCode) ~= "string" then
		table.insert(lines, "FAIL ReserveServer: " .. tostring(accessCode))
		return false, table.concat(lines, "\n")
	end
	table.insert(lines, ("ok   reserved a GAME server in %.2fs (PrivateServerId %s)"):format(os.clock() - t0, tostring(privateServerId)))
	local stamp = tostring(os.time())
	if not Tickets.write(self.ticketMap, tostring(privateServerId), { selfTest = true, stamp = stamp }) then
		table.insert(lines, "FAIL ticket write (MemoryStore) — a real START would fall back to teleport data")
		return false, table.concat(lines, "\n")
	end
	local back = Tickets.read(self.ticketMap, tostring(privateServerId))
	if typeof(back) ~= "table" or back.stamp ~= stamp then
		table.insert(lines, "FAIL ticket read-back did not match")
		return false, table.concat(lines, "\n")
	end
	table.insert(lines, "ok   ticket written and read back")
	pcall(function() self.ticketMap:RemoveAsync(tostring(privateServerId)) end)
	table.insert(lines, "PASS — START and SOLO will reserve and teleport. (Unused reserved servers simply never start.)")
	return true, table.concat(lines, "\n")
end

function Party:launchModeName(): string
	if PlaceRole.canTeleport() then
		return ("launch=TELEPORT to place %d"):format(Config.PLACES.GAME)
	elseif Config.PLACES.GAME == 0 then
		return "launch=LOCAL (Config.PLACES.GAME is 0 — second place not published)"
	end
	return "launch=LOCAL (Studio cannot teleport)"
end

-- ─────────────────────────────────────────────────────────────────────
-- talking to clients
-- ─────────────────────────────────────────────────────────────────────
function Party:_push(plr: Player, payload: any)
	if not plr.Parent then return end
	self.updateEvent:FireClient(plr, payload)
end

function Party:_status(plr: Player, message: string, tone: string?)
	self:_push(plr, { kind = "status", message = message, tone = tone or "info" })
end

function Party:_error(plr: Player, message: string)
	self:_push(plr, { kind = "error", message = message })
end

-- The lobby, as the owning player is allowed to see it. Every field here is
-- already public to the members; nothing is stripped, but it is built
-- explicitly so a future internal field cannot leak by accident.
function Party:_lobbyView(record: any, plr: Player): any
	local members = {}
	for _, m in ipairs(record.members) do
		table.insert(members, {
			userId = m.userId,
			name = m.name,
			-- older records in the MemoryStore predate `display`; the client
			-- falls back to `name`, so nil here is fine and self-healing
			display = m.display,
			ready = m.ready and true or false,
		})
	end
	return {
		kind = "lobby",
		you = plr.UserId,
		youAreHost = record.hostUserId == plr.UserId,
		lobby = {
			code = record.code,
			hostUserId = record.hostUserId,
			hostName = record.hostName,
			hostDisplay = record.hostDisplay,
			difficulty = record.difficulty,
			members = members,
			max = record.max,
			public = record.public and true or false,
			launchCode = record.launchCode and true or nil,  -- the access code itself never leaves the server
			launchMode = record.launchMode,
			createdAt = record.createdAt,
		},
		registry = self.registry:mode(),
		launchMode = PlaceRole.canTeleport() and "teleport" or "local",
	}
end

function Party:_pushLobby(record: any)
	for _, plr in ipairs(Players:GetPlayers()) do
		if self.byPlayer[plr.UserId] == record.code then
			self:_push(plr, self:_lobbyView(record, plr))
		end
	end
end

function Party:_pushNone(plr: Player, reason: string?)
	self:_push(plr, {
		kind = "none",
		reason = reason,
		registry = self.registry:mode(),
		launchMode = PlaceRole.canTeleport() and "teleport" or "local",
	})
end

-- ─────────────────────────────────────────────────────────────────────
-- operations
-- Each one is a single Registry:update whose transform holds every guard, so
-- the check and the write cannot be separated by another server's write.
-- ─────────────────────────────────────────────────────────────────────

function Party:create(plr: Player, public: boolean, difficultyId: any): boolean
	self:leave(plr, true)

	local difficulty = validDifficulty(difficultyId) or defaultDifficulty()

	for _ = 1, CODE_TRIES do
		local code = makeCode()
		local record = {
			code = code,
			hostUserId = plr.UserId,
			hostName = plr.Name,
			hostDisplay = Names.of(plr),
			difficulty = difficulty,
			-- the host is implicitly ready: a host who has to tick their own box
			-- before the button they are about to press lights up is a bug report
			members = { { userId = plr.UserId, name = plr.Name, display = Names.of(plr), ready = true } },
			max = Config.MAX_PLAYERS,
			public = public and true or false,
			launchCode = nil,
			createdAt = os.time(),
		}

		local collided = false
		local committed = self.registry:update(code, function(old)
			if old ~= nil then
				collided = true
				return nil
			end
			return record
		end)

		if committed then
			self.byPlayer[plr.UserId] = code
			self.lastBeat[code] = os.clock()
			self.launched[code] = nil
			self:_pushLobby(record)
			print(("[Party] %s created %s lobby %s"):format(plr.Name, public and "PUBLIC" or "PRIVATE", code))
			return true
		end
		if not collided then
			-- the registry rejected the write for a reason that is not a
			-- collision; another attempt will not help
			break
		end
	end

	self:_error(plr, "Could not create a lobby. Try again.")
	return false
end

-- `quiet` suppresses the "no such lobby" push, which quick match needs: racing
-- for the last slot in a full lobby is normal there, not an error worth showing.
function Party:joinByCode(plr: Player, rawCode: any, quiet: boolean?): (boolean, string)
	local code = validCode(rawCode)
	if not code then
		return false, ("Codes are %d characters, letters and numbers"):format(P.CODE_LENGTH)
	end

	local current = self.byPlayer[plr.UserId]
	if current == code then
		return true, "Already in that lobby"
	end
	self:leave(plr, true)

	local refusal = "No lobby with that code"
	local committed, record = self.registry:update(code, function(old)
		if typeof(old) ~= "table" or typeof(old.members) ~= "table" then
			refusal = "No lobby with that code"
			return nil
		end
		if old.launchCode then
			refusal = "That lobby has already started"
			return nil
		end
		if memberIndex(old, plr.UserId) then
			return old   -- reconnecting into a lobby we are somehow still in
		end
		if #old.members >= (tonumber(old.max) or Config.MAX_PLAYERS) then
			refusal = ("That lobby is full (%d/%d)"):format(#old.members, old.max)
			return nil
		end
		-- LOBBY SURVIVES A RUN (2026-10-12): a lobby just home from a run holds
		-- seats for its crew still in the lift, for RETURN_GRACE seconds
		local held = returnReserved(old, os.time(), plr.UserId)
		if held > 0 and #old.members + held >= (tonumber(old.max) or Config.MAX_PLAYERS) then
			refusal = "That lobby is holding seats for its crew. Try again in a moment."
			return nil
		end
		table.insert(old.members, { userId = plr.UserId, name = plr.Name, display = Names.of(plr), ready = false })
		return old
	end)

	if not committed or typeof(record) ~= "table" then
		if not quiet then self:_pushNone(plr, refusal) end
		return false, refusal
	end

	self.byPlayer[plr.UserId] = code
	self.launched[code] = nil
	self:_pushLobby(record)
	print(("[Party] %s joined %s (%d/%d)"):format(plr.Name, code, #record.members, record.max))
	return true, "Joined " .. code
end

--[[
	Quick match: the FULLEST public lobby that still has room.

	Filling the fullest lobby first is not an optimisation, it is the whole
	point — picking the emptiest spreads four players over four lobbies and
	nobody ever reaches a party of four. Filling from the top means the next
	person to press this button completes somebody's squad.
]]
--[[
	(2026-10-21) QUICK MATCH SPEED. The owner: slow to put her in a lobby.
	Ours was serial: the leave (an UpdateAsync, only if she was in one),
	THEN the registry scan (GetRangeAsync), then one UpdateAsync per lobby
	tried, then the create. The leave and the scan now run side by side
	(the scan never sees the lobby she is leaving: it is excluded by code),
	and at most QUICK_TRIES lobbies are tried before she gets her own. Data
	safety is unchanged: every join is still the guarded Registry:update, a
	scan that failed falls back exactly as before (FAULT HUNT: unknown is not
	gone), and the client shows the LOBBY screen at once (MenuController).
	`[Party:timing] ... QUICK MATCH <name>` lines time each stage from the
	request (TIMING_LOG).
]]
local function qmStamp(name: string, t0: number, what: string)
	if P.TIMING_LOG == false then return end
	print(("[Party:timing] unix=%d +%.2fs QUICK MATCH %s: %s")
		:format(DateTime.now().UnixTimestampMillis, os.clock() - t0, name, what))
end
Party._qmStamp = qmStamp

function Party:quickMatch(plr: Player)
	local t0 = os.clock()
	qmStamp(plr.Name, t0, "request in")
	local leaving = self.byPlayer[plr.UserId]
	local listed: { any }? = nil
	task.spawn(function()
		local ok, res = pcall(function() return self.registry:list(tonumber(P.QUICK_SCAN) or P.BROWSE_LIMIT * 2) end)
		listed = if ok and typeof(res) == "table" then res else {}
	end)
	if leaving then
		self:leave(plr, true)
		qmStamp(plr.Name, t0, "left " .. tostring(leaving))
	end
	while listed == nil do task.wait() end
	local all = listed :: { any }
	qmStamp(plr.Name, t0, ("registry scan answered (%d record(s))"):format(#all))

	local candidates = {}
	for _, record in ipairs(all) do
		if typeof(record) == "table"
			and record.code ~= leaving
			and record.public
			and not record.launchCode
			and typeof(record.members) == "table"
			and #record.members > 0
			and #record.members < (tonumber(record.max) or Config.MAX_PLAYERS)
		then
			table.insert(candidates, record)
		end
	end

	table.sort(candidates, function(a, b)
		if #a.members ~= #b.members then return #a.members > #b.members end
		return (a.createdAt or 0) < (b.createdAt or 0)
	end)

	local tries = math.max(1, math.floor(tonumber(P.QUICK_TRIES) or 3))
	for i, record in ipairs(candidates) do
		if i > tries then break end
		local ok = self:joinByCode(plr, record.code, true)
		qmStamp(plr.Name, t0, ("join %s: %s"):format(tostring(record.code), if ok then "in" else "refused"))
		if ok then
			self:_status(plr, "Matched into " .. record.code)
			return
		end
		-- someone beat us to the last slot; try the next one down
	end

	self:_status(plr, "No open lobbies — opened a new one")
	local made = self:create(plr, true, nil)
	qmStamp(plr.Name, t0, if made then "created a new public lobby (pushed)" else "create failed")
end

function Party:setReady(plr: Player, ready: any)
	local code = self.byPlayer[plr.UserId]
	if not code then return end
	local want = ready and true or false

	local committed, record = self.registry:update(code, function(old)
		if typeof(old) ~= "table" then return nil end
		local i = memberIndex(old, plr.UserId)
		if not i then return nil end
		if old.launchCode then return nil end
		-- the host is always ready; see create()
		old.members[i].ready = (old.hostUserId == plr.UserId) and true or want
		return old
	end)

	if committed and typeof(record) == "table" then
		self:_pushLobby(record)
	end
end

function Party:setDifficulty(plr: Player, difficultyId: any)
	local code = self.byPlayer[plr.UserId]
	if not code then return end
	local difficulty = validDifficulty(difficultyId)
	if not difficulty then
		self:_error(plr, "Unknown difficulty")
		return
	end

	local refused = false
	local committed, record = self.registry:update(code, function(old)
		if typeof(old) ~= "table" then return nil end
		-- HOST ONLY. A client cannot set the difficulty of a lobby it does not
		-- host, and cannot set it at all once the run is launching.
		if old.hostUserId ~= plr.UserId then
			refused = true
			return nil
		end
		if old.launchCode then
			refused = true
			return nil
		end
		old.difficulty = difficulty
		return old
	end)

	if refused then
		self:_error(plr, "Only the host sets the difficulty")
		return
	end
	if committed and typeof(record) == "table" then
		self:_pushLobby(record)
	end
end

function Party:leave(plr: Player, quiet: boolean?)
	local code = self.byPlayer[plr.UserId]
	if not code then
		if not quiet then self:_pushNone(plr) end
		return
	end
	self.byPlayer[plr.UserId] = nil

	local emptied = false
	local committed, record = self.registry:update(code, function(old)
		if typeof(old) ~= "table" or typeof(old.members) ~= "table" then return nil end
		local i = memberIndex(old, plr.UserId)
		if not i then return nil end
		table.remove(old.members, i)

		if #old.members == 0 then
			emptied = true
			return old
		end
		-- HOST LEFT: promote the next member rather than dissolving a lobby
		-- three people are sitting in. They keep the code, so anyone mid-type
		-- still gets in.
		if old.hostUserId == plr.UserId then
			local heir = old.members[1]
			old.hostUserId = heir.userId
			old.hostName = heir.name
			old.hostDisplay = heir.display
			heir.ready = true
		end
		return old
	end)

	if emptied then
		self.registry:remove(code)
		self.lastBeat[code] = nil
		self.launched[code] = nil
	elseif committed and typeof(record) == "table" then
		self:_pushLobby(record)
	end

	if not quiet then
		self:_pushNone(plr)
	end
end

--[[
	START — host only, everyone ready, one of the three modes.

	The reserve happens BEFORE the record is touched, because ReserveServer
	yields and a transform must not. If the reserve fails we do not fail the
	press: we fall through to the local path, which is the same path Studio and
	the unpublished-GAME build take. START never dead-ends.
]]
function Party:start(plr: Player)
	local code = self.byPlayer[plr.UserId]
	if not code then
		self:_error(plr, "You are not in a lobby")
		return
	end

	local record, unknown = self.registry:get(code)
	if unknown then
		-- FAULT HUNT 2026-10-11: a MemoryStore hiccup, not a closed lobby
		self:_error(plr, "The lobby list is not answering. Press START again in a moment.")
		return
	end
	if typeof(record) ~= "table" then
		self.byPlayer[plr.UserId] = nil
		self:_pushNone(plr, "That lobby no longer exists")
		return
	end
	if record.hostUserId ~= plr.UserId then
		self:_error(plr, "Only the host can start the run")
		return
	end
	if record.launchCode then
		self:_status(plr, "Already launching")
		return
	end
	if not allReady(record) then
		self:_error(plr, "Not everyone is ready")
		return
	end
	stampStart("PARTY " .. code)

	local accessCode: string? = nil
	local mode = "local"

	if PlaceRole.canTeleport() then
		local reserved = self:_reserve(validDifficulty(record.difficulty) or defaultDifficulty(),
			rosterOf(record), "PARTY " .. code, lobbyMeta(record))
		if reserved then
			accessCode = reserved
			mode = "teleport"
		else
			warn("[Party] starting the run in this server instead so START still works.")
		end
	end

	local refused = false
	local committed, updated = self.registry:update(code, function(old)
		if typeof(old) ~= "table" then return nil end
		if old.hostUserId ~= plr.UserId then refused = true return nil end
		if old.launchCode then refused = true return nil end
		if not allReady(old) then refused = true return nil end
		old.launchCode = accessCode or LOCAL_CODE
		old.launchMode = mode
		old.launchedAt = os.time()
		return old
	end)

	if not committed or typeof(updated) ~= "table" then
		self:_error(plr, refused and "Lobby changed — try again" or "Could not start the run")
		return
	end

	print(("[Party] %s started %s — mode=%s, %d member(s)")
		:format(plr.Name, code, mode, #updated.members))
	stamp("PARTY " .. code, "launch written to the lobby record")

	-- Act on it here immediately rather than waiting a poll: the host should
	-- never watch their own button do nothing for a second.
	self:_actOnLaunch(code, updated)
end

--[[
	Solo. Skips the registry entirely — there is nothing to advertise, nothing
	to match and nobody to wait for. Reserving a private server for one player
	is still correct when teleports work: a solo run should not drop you into a
	stranger's office.
]]
function Party:solo(plr: Player, difficultyId: any)
	self:leave(plr, true)
	local difficulty = validDifficulty(difficultyId) or defaultDifficulty()
	local roster = { { userId = plr.UserId, name = plr.Name, display = Names.of(plr) } }

	if PlaceRole.canTeleport() then
		stampStart("SOLO")
		local accessCode = self:_reserve(difficulty, roster, "SOLO")
		if accessCode then
			self.launchEvent:FireClient(plr, {
				mode = "teleport",
				solo = true,
				difficulty = difficulty,
				roster = roster,
			})
			self:_teleport({ plr }, accessCode, difficulty, roster, "SOLO")
			return
		end
		warn("[Party] solo ReserveServer failed — starting locally instead.")
	end

	self:_localLaunch({ plr }, difficulty, roster, "SOLO")
end

-- ─────────────────────────────────────────────────────────────────────
-- launching
-- ─────────────────────────────────────────────────────────────────────
function Party:_teleport(players: { Player }, accessCode: string, difficulty: string, roster: any, label: string, lobby: any?)
	-- TeleportToPrivateServer's mechanism, through the supported modern entry
	-- point: a reserved server's access code on TeleportAsync. The data is a
	-- hint only; the ticket written by _reserve is what the GAME server trusts.
	-- A throw here is handled inside _send (_teleportGaveUp runs the day
	-- locally), so nobody is stranded in a dead menu.
	for _, plr in ipairs(players) do
		self.byPlayer[plr.UserId] = nil
	end
	self:_send(players, Config.PLACES.GAME, accessCode, {
		difficulty = difficulty,
		roster = roster,
		lobby = lobby, -- 2026-10-12: a hint; the ticket's copy is the one trusted
		from = "menu",
	}, label)
end

function Party:_localLaunch(players: { Player }, difficulty: string, roster: any, label: string)
	-- PRELIVE (2026-10-22): this server hosts a day now, whatever it booted
	-- as: the floor's services and client scripts wake on this flag
	-- (PlaceRole.hostsFloor / waitForFloor / whenFloor). Before FireClient,
	-- so the floor scripts are up by the time the menu closes.
	PlaceRole.setFloorLive()
	local label2 = ""
	for _, d in ipairs(Config.DIFFICULTIES) do
		if d.id == difficulty then label2 = d.label break end
	end

	for _, plr in ipairs(players) do
		self.byPlayer[plr.UserId] = nil
		self.launchEvent:FireClient(plr, {
			mode = "local",
			difficulty = difficulty,
			difficultyLabel = label2,
			roster = roster,
			solo = (#roster == 1) or nil,
		})
	end

	print(("[Party] %s starting LOCAL run — %s, %d player(s) in this server")
		:format(label, difficulty, #players))

	if self.onLocalLaunchFn then
		if self.localRunning then
			print("[Party] a local run is already in progress; joined it instead of restarting")
			return
		end
		self.localRunning = true
		local ok, err = pcall(self.onLocalLaunchFn, namesOf(roster), difficulty, roster)
		if not ok then
			self.localRunning = false
			warn("[Party] onLocalLaunch handler errored: " .. tostring(err))
			for _, plr in ipairs(players) do
				self:_error(plr, "The run could not be started on this server")
			end
		end
	else
		warn("[Party] NO onLocalLaunch HANDLER — the menu closed but nothing started the round. " ..
			"Main must call party:onLocalLaunch(...); see the WIRED BY MAIN AS block in Party.luau.")
		for _, plr in ipairs(players) do
			self:_error(plr, "Run service is not wired on this server")
		end
	end
end

--[[
	A launched record has been seen by this server. Move whichever members are
	here, and nobody else's.

	Every MENU server holding a member runs this independently off its own poll,
	which is what makes the design work without any cross-server messaging: the
	record says "go", and each server takes its own players.
]]
function Party:_actOnLaunch(code: string, record: any)
	if self.launched[code] then return end
	self.launched[code] = true

	local here: { Player } = {}
	local host: Player? = nil
	for _, plr in ipairs(Players:GetPlayers()) do
		if memberIndex(record, plr.UserId) and self.byPlayer[plr.UserId] == code then
			if plr.UserId == record.hostUserId then
				host = plr
			else
				table.insert(here, plr)
			end
		end
	end

	local difficulty = validDifficulty(record.difficulty) or defaultDifficulty()
	local roster = rosterOf(record)

	if record.launchMode == "teleport" and typeof(record.launchCode) == "string"
		and record.launchCode ~= LOCAL_CODE and PlaceRole.canTeleport()
	then
		--[[
			TELEPORT SPEED (2026-10-14): the host used to be held back
			LAUNCH_GRACE (6 s) and sent on their own, "so the record cannot
			expire out from under" members whose poll had not seen the launch
			yet. But the host's leaving never touches the record: _teleport
			clears byPlayer first, so PlayerRemoving does not call leave(), and
			the record is only ever removed by the delayed remove below (or its
			TTL: the launch write in start() set RECORD_TTL, 120 s). So the host now
			rides in the SAME handoff batch and TeleportAsync as the members
			here, and only the remove waits out LAUNCH_GRACE, which keeps the
			window for members on other MENU servers exactly as it was. If this
			server empties and closes first, the launched record simply lives
			to its TTL: launched records are already hidden from BROWSE, QUICK
			MATCH and join-by-code, and a late member can still catch it.
		]]
		local going: { Player } = {}
		for _, plr in ipairs(here) do table.insert(going, plr) end
		if host then table.insert(going, host) end
		for _, plr in ipairs(going) do
			self.launchEvent:FireClient(plr, {
				mode = "teleport", difficulty = difficulty, roster = roster,
			})
		end
		stamp("PARTY " .. code, ("acting on launch: %d member(s) here%s"):format(#going, if host then ", host included" else ""))
		if #going > 0 then
			self:_teleport(going, record.launchCode, difficulty, roster, "PARTY " .. code, lobbyMeta(record))
		end

		if host then
			task.delay(P.LAUNCH_GRACE, function()
				self.registry:remove(code)
				self.lastBeat[code] = nil
			end)
		end
		return
	end

	-- FALLBACK: run it right here. Members sitting in a different MENU server
	-- start their own local run there, which is the honest limit of the
	-- single-place build and is documented in docs/NIGHT_LOG.md.
	local everyone: { Player } = {}
	for _, plr in ipairs(here) do table.insert(everyone, plr) end
	if host then table.insert(everyone, host) end
	if #everyone == 0 then return end

	self:_localLaunch(everyone, difficulty, roster, "PARTY " .. code)

	if host then
		self.registry:remove(code)
		self.lastBeat[code] = nil
	end
end

-- ─────────────────────────────────────────────────────────────────────
-- the poll — the only clock in the system
-- ─────────────────────────────────────────────────────────────────────
function Party:tick(dt: number)
	self.pollAccum += dt
	if self.pollAccum < P.POLL_INTERVAL then return end
	self.pollAccum = 0
	if self.polling then return end   -- a slow registry must not stack up work

	self.polling = true
	task.spawn(function()
		local ok, err = pcall(function()
			self:_poll()
		end)
		if not ok then warn("[Party] poll errored: " .. tostring(err)) end
		self.polling = false
	end)
end

function Party:_poll()
	local codes: { [string]: boolean } = {}
	for _, code in pairs(self.byPlayer) do codes[code] = true end

	for code in pairs(codes) do
		local record, unknown = self.registry:get(code)

		if unknown then
			-- FAULT HUNT 2026-10-11: MemoryStore did not answer. Not knowing
			-- is not "closed": keep everyone where they are and ask next poll.
			continue
		elseif typeof(record) ~= "table" or typeof(record.members) ~= "table" then
			-- The lobby outlived its server, or the host's heartbeat stopped and
			-- the TTL ran out. Drop everyone here out of it cleanly rather than
			-- leaving them staring at a lobby that no longer exists.
			for _, plr in ipairs(Players:GetPlayers()) do
				if self.byPlayer[plr.UserId] == code then
					self.byPlayer[plr.UserId] = nil
					self:_pushNone(plr, "That lobby closed")
				end
			end
			self.lastBeat[code] = nil
			self.launched[code] = nil
		else
			local hostIsHere = false
			for _, plr in ipairs(Players:GetPlayers()) do
				if self.byPlayer[plr.UserId] == code then
					if memberIndex(record, plr.UserId) then
						self:_push(plr, self:_lobbyView(record, plr))
						if plr.UserId == record.hostUserId then hostIsHere = true end
					else
						-- removed by another server (host closed it, or we were
						-- dropped during a promotion race)
						self.byPlayer[plr.UserId] = nil
						self:_pushNone(plr, "You are no longer in that lobby")
					end
				end
			end

			-- HEARTBEAT. Only the host's server refreshes the TTL, so a lobby
			-- whose host has gone genuinely expires instead of being kept alive
			-- forever by a member who wandered off.
			if hostIsHere then
				local last = self.lastBeat[code] or 0
				if os.clock() - last >= P.HEARTBEAT then
					self.lastBeat[code] = os.clock()
					self.registry:set(code, record)
				end
			end

			if record.launchCode and not self.launched[code] then
				self:_actOnLaunch(code, record)
			end
		end
	end
end

-- ─────────────────────────────────────────────────────────────────────
-- remote plumbing
-- ─────────────────────────────────────────────────────────────────────
function Party:_throttled(plr: Player, bucket: { [number]: number }, gap: number): boolean
	local now = os.clock()
	local last = bucket[plr.UserId] or 0
	if now - last < gap then return true end
	bucket[plr.UserId] = now
	return false
end

-- S1 (2026-10-05): one budget for join-by-code, whichever remote it came on,
-- so a client cannot brute-force lobby codes at 6-7 tries a second.
function Party:_joinAllowed(plr: Player): boolean
	self.joinBudget = self.joinBudget or {}
	local now = os.clock()
	local b = self.joinBudget[plr.UserId]
	if not b then
		b = { tokens = JOIN_BURST, last = now }
		self.joinBudget[plr.UserId] = b
	end
	b.tokens = math.min(JOIN_BURST, b.tokens + (now - b.last) * JOIN_REFILL)
	b.last = now
	if b.tokens < 1 then return false end
	b.tokens -= 1
	return true
end

-- S1 (2026-10-05): lobby state changes (each one is a MemoryStore write)
local STATE_ACTIONS = {
	create = true, quickMatch = true, joinByCode = true, leave = true,
	ready = true, difficulty = true, start = true,
}

function Party:_onRequest(plr: Player, req: any)
	if typeof(req) ~= "table" then return end
	if not RemoteGuard.allow(plr, "PartyRequest") then return end -- S1
	local action = req.action
	if typeof(action) ~= "string" or #action > 40 then return end
	if self:_throttled(plr, self.lastReq, REQ_COOLDOWN) then return end
	if STATE_ACTIONS[action] then
		self.lastState = self.lastState or {}
		if self:_throttled(plr, self.lastState, STATE_COOLDOWN) then
			self:_error(plr, "One moment.")
			return
		end
		if action == "joinByCode" and not self:_joinAllowed(plr) then
			self:_error(plr, "Too many codes tried. Wait a few seconds.")
			return
		end
	end

	-- Profile traffic is forwarded to Save. It is here because a RemoteFunction
	-- takes one OnServerInvoke and Lane A's Shop owns ShopPurchase.
	if action:sub(1, 8) == "profile." then
		if not self.save then
			self:_error(plr, "Profile service is not wired on this server")
			return
		end
		local result = self.save:handleRequest(plr, action, req)
		if typeof(result) == "table" and result.ok == false and result.message then
			self:_error(plr, tostring(result.message))
		end
		return
	end

	if action == "hello" then
		-- The menu pings once on open. Answering it proves Party is wired at
		-- all, which is the difference between "no lobbies" and "no server".
		local code = self.byPlayer[plr.UserId]
		local record, unknown = nil, false
		if code then record, unknown = self.registry:get(code) end
		if typeof(record) == "table" then
			self:_push(plr, self:_lobbyView(record, plr))
		elseif unknown then
			-- FAULT HUNT 2026-10-11: MemoryStore did not answer; the next
			-- poll pushes the lobby (or drops them if it really is gone)
		else
			self.byPlayer[plr.UserId] = nil
			self:_pushNone(plr)
		end
		if self.save then self.save:sync(plr) end
		-- S1 (2026-10-05): a profile that failed to load is said out loud on
		-- the menu (an error line), not only in the settings footnote
		if self.save and self.save.view then
			local okV, v = pcall(self.save.view, self.save, plr)
			-- LIVE BUG 2026-10-11: a Studio read-only session's notice stays in
			-- the settings footnote; the error line is for a real failed load
			if okV and typeof(v) == "table" and typeof(v.saveNotice) == "string" and v.saveState ~= "readonly" then
				self:_error(plr, v.saveNotice)
			end
		end

	elseif action == "create" then
		self:create(plr, req.public and true or false, req.difficulty)

	elseif action == "quickMatch" then
		self:quickMatch(plr)

	elseif action == "joinByCode" then
		local ok, message = self:joinByCode(plr, req.code)
		if not ok then self:_error(plr, message) end

	elseif action == "leave" then
		self:leave(plr)

	elseif action == "ready" then
		self:setReady(plr, req.ready)

	elseif action == "difficulty" then
		self:setDifficulty(plr, req.difficulty)

	elseif action == "start" then
		self:start(plr)

	elseif action == "solo" then
		-- a double-click on SOLO must not reserve two servers
		if self:_throttled(plr, self.lastSolo, 3) then return end
		self:solo(plr, req.difficulty)
	end
end

function Party:_onQuery(plr: Player, req: any): any
	if typeof(req) ~= "table" then return { ok = false, message = "Bad request" } end
	local action = req.action
	if typeof(action) ~= "string" or #action > 40 then
		return { ok = false, message = "Bad request" }
	end
	if self:_throttled(plr, self.lastQuery, QUERY_COOLDOWN) then
		return { ok = false, message = "Slow down" }
	end
	if not RemoteGuard.allow(plr, "PartyQuery") then -- S1 (2026-10-05)
		return { ok = false, message = "Slow down" }
	end
	if action == "joinByCode" and not self:_joinAllowed(plr) then -- S1
		return { ok = false, message = "Too many codes tried. Wait a few seconds." }
	end

	if action:sub(1, 8) == "profile." then
		if not self.save then return { ok = false, message = "Profile service is not wired" } end
		return self.save:handleRequest(plr, action, req)
	end

	if action == "browse" then
		local rows = {}
		for _, record in ipairs(self.registry:list(P.BROWSE_LIMIT * 2)) do
			if typeof(record) == "table"
				and record.public
				and not record.launchCode
				and typeof(record.members) == "table"
				and #record.members > 0
			then
				-- Only what the browser needs. Private lobbies are never listed
				-- and nothing here reveals a code that was not already public.
				table.insert(rows, {
					code = record.code,
					hostName = record.hostName,
					hostDisplay = record.hostDisplay,
					difficulty = record.difficulty,
					count = #record.members,
					max = tonumber(record.max) or Config.MAX_PLAYERS,
					createdAt = record.createdAt,
				})
			end
			if #rows >= P.BROWSE_LIMIT then break end
		end
		table.sort(rows, function(a, b)
			if a.count ~= b.count then return a.count > b.count end
			return (a.createdAt or 0) < (b.createdAt or 0)
		end)
		return { ok = true, rows = rows, registry = self.registry:mode() }

	elseif action == "joinByCode" then
		local ok, message = self:joinByCode(plr, req.code)
		return { ok = ok, message = message }
	end

	return { ok = false, message = "Unknown request" }
end

-- ─────────────────────────────────────────────────────────────────────
-- lifecycle
-- ─────────────────────────────────────────────────────────────────────
function Party:_playerGone(plr: Player)
	self.lastReq[plr.UserId] = nil
	self.lastQuery[plr.UserId] = nil
	-- Was `self.soloLaunched`, which is never created — a leftover from the
	-- rename to `lastSolo`. It threw on every PlayerRemoving, which meant the
	-- rest of this function never ran and a leaving player was never removed
	-- from their lobby.
	self.lastSolo[plr.UserId] = nil
	self.pending[plr.UserId] = nil
	-- S1 (2026-10-05)
	if self.lastState then self.lastState[plr.UserId] = nil end
	if self.joinBudget then self.joinBudget[plr.UserId] = nil end
	if self.handoffRetries then self.handoffRetries[plr.UserId] = nil end
	if self.byPlayer[plr.UserId] then
		self:leave(plr, true)
	end
end

function Party:_shutdown()
	-- Records hosted here would otherwise sit in the registry advertising a
	-- lobby nobody is in until the TTL catches up.
	local hosted: { [string]: boolean } = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		local code = self.byPlayer[plr.UserId]
		if code then
			local record = self.registry:get(code)
			if typeof(record) == "table" and record.hostUserId == plr.UserId and not record.launchCode then
				hosted[code] = true
			end
		end
	end
	for code in pairs(hosted) do
		self.registry:remove(code)
	end

	--[[
		S1 (2026-10-05): SOFT SHUTDOWN. A GAME server closing mid-run (an
		update, a Roblox restart) used to drop everybody with no word. Now it
		sends them back to the MENU like the end of a run (the client gets
		LaunchRun { mode = "return", reason = "shutdown" }), handing every
		profile off first. BindToClose allows about 30 s in total and Save's
		own flush runs alongside this, so the wait stops at 20 s regardless.
	]]
	if PlaceRole.isGame() and not RunService:IsStudio() and not self.returning and #Players:GetPlayers() > 0 then
		local okR, errR = pcall(function() self:returnToMenu(nil, "shutdown") end)
		if not okR then warn("[Party] soft shutdown failed: " .. tostring(errR)) end
		local deadline = os.clock() + 20
		while #Players:GetPlayers() > 0 and os.clock() < deadline do
			task.wait(0.5)
		end
	end
end

--[[
	Called by the integrator when a run ends, so the next START is allowed to
	begin one. Without it a single-place server can only ever host one run.
	Hook it wherever COLLAPSE lands:
		party:runEnded()
]]
function Party:runEnded()
	self.localRunning = false
end

function Party:describe(): string
	local n = 0
	for _ in pairs(self.byPlayer) do n += 1 end
	return ("Party: %s · registry %s · %s · %d player(s) in lobbies")
		:format(PlaceRole.describe(), self.registry:mode(), self:launchModeName(), n)
end

return Party
