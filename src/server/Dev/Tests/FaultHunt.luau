--!nonstrict
--[[
	FaultHunt — FAULT HUNT 2026-10-11 (docs/FAULT_HUNT_2026-10-11.md).
	After the live save/lock bug, the same fault patterns were hunted across
	the rest of the code. One test per fix that has a seam. Everything runs
	over fakes: no DataStore, MemoryStore or BadgeService call is made, no
	real lobby is touched and no real profile is read. The last test gives
	the real character the spawn kit twice (owned tools only; nothing new).

	WRITTEN WITHOUT STUDIO (another agent had it); not yet run.
]]

local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Services = ServerScriptService.Server.Services
local Rules = require(ReplicatedStorage.Shared:WaitForChild("RetentionRules"))

-- A MemoryStore SortedMap fake that can be told to fail.
local function fakeMap(fail)
	local m = { data = {}, fail = fail, calls = 0 }
	function m:GetAsync(k)
		self.calls += 1
		if self.fail then error("502: MemoryStore throttled (fake)") end
		return self.data[k]
	end
	function m:SetAsync(k, v)
		self.calls += 1
		if self.fail then error("502: MemoryStore throttled (fake)") end
		self.data[k] = v
	end
	function m:RemoveAsync(k) self.data[k] = nil end
	function m:UpdateAsync(k, fn)
		if self.fail then error("502: MemoryStore throttled (fake)") end
		local v = fn(self.data[k])
		if v ~= nil then self.data[k] = v end
		return v
	end
	function m:GetRangeAsync() return {} end
	return m
end

-- A Registry instance (the real methods) over a fake map, no constructor.
local function fakeRegistry(t, map, live)
	local party = t.needService("party")
	local mt = getmetatable(party.registry)
	if not mt or typeof(mt.get) ~= "function" then t.skip("Party's Registry metatable is not reachable") end
	return setmetatable({ live = live, map = map, mem = {}, announced = false }, mt)
end

return {
	suite = "FaultHunt",
	order = 99,
	tests = {
		{
			name = "Studio keeps lobbies in memory: a playtest never lists a lobby to live servers",
			run = function(t)
				t.needStudio("the Studio registry rule")
				if workspace:GetAttribute("BS_StudioWritesLive") == true then
					t.skip("the owner opted in to Studio writes (Workspace.BS_StudioWritesLive)")
				end
				local party = t.needService("party")
				local mt = getmetatable(party.registry)
				local reg = mt.new()
				t.eq(reg.live, false, "a fresh Studio registry is live")
				t.eq(reg.map, nil, "a fresh Studio registry holds the MemoryStore map")
				t.eq(reg:mode(), "in-memory", "mode")
				t.eq(party.registry.map, nil, "the running server's registry holds the MemoryStore map")
			end,
		},
		{
			name = "Registry:get says UNKNOWN on a MemoryStore failure and in the retry window; mem lobbies and pure in-memory mode are known",
			run = function(t)
				local reg = fakeRegistry(t, fakeMap(true), true)
				local v, unknown = reg:get("ABCDE")
				t.eq(v, nil, "value on a failed read")
				t.eq(unknown, true, "a failed read is not 'gone'")
				t.eq(reg.live, false, "the failure starts the retry window")
				local v2, unknown2 = reg:get("ABCDE")
				t.eq(v2, nil, "value in the window")
				t.eq(unknown2, true, "in the window, a lobby not in mem is unknown")
				reg.mem.MEMLB = { value = { code = "MEMLB" }, expires = os.time() + 60 }
				local v3, unknown3 = reg:get("MEMLB")
				t.assert(typeof(v3) == "table" and v3.code == "MEMLB", "a mem lobby is still found")
				t.eq(unknown3, false, "a mem lobby is known")

				local pure = fakeRegistry(t, nil, false)
				local v4, unknown4 = pure:get("ABCDE")
				t.eq(v4, nil, "pure in-memory miss")
				t.eq(unknown4, false, "pure in-memory mode knows a miss is a miss")

				local okMap = fakeMap(false)
				local live = fakeRegistry(t, okMap, true)
				okMap.data.LIVE1 = { code = "LIVE1" }
				local v5, unknown5 = live:get("LIVE1")
				t.assert(typeof(v5) == "table" and unknown5 == false, "a live hit")
				local v6, unknown6 = live:get("NOPE1")
				t.assert(v6 == nil and unknown6 == false, "a live miss is known")
			end,
		},
		{
			name = "Registry:set that reaches MemoryStore clears the blip-time mem copy (the lobby is not pinned in memory)",
			run = function(t)
				local map = fakeMap(false)
				local reg = fakeRegistry(t, map, true)
				reg.mem.HEART = { value = { code = "HEART", n = 1 }, expires = os.time() + 60 }
				t.assert(reg:set("HEART", { code = "HEART", n = 2 }), "set refused")
				t.eq(reg.mem.HEART, nil, "the mem copy survived a live write")
				t.eq(map.data.HEART.n, 2, "the live record")
			end,
		},
		{
			name = "Party poll: a MemoryStore hiccup does NOT drop players out of their lobby",
			run = function(t)
				local party = t.needService("party")
				local reg = fakeRegistry(t, fakeMap(true), true)
				local uid = 990001
				local fake = setmetatable({
					byPlayer = { [uid] = "QWERT" }, registry = reg, lastBeat = {}, launched = {},
				}, getmetatable(party))
				fake:_poll()
				t.eq(fake.byPlayer[uid], "QWERT", "first poll (failed read)")
				fake:_poll()
				t.eq(fake.byPlayer[uid], "QWERT", "second poll (retry window)")
			end,
		},
		{
			name = "Party arrival waits for Main's onArrival handler instead of burning the run",
			run = function(t)
				local party = t.needService("party")
				local diff = t.Config.DIFFICULTIES[1].id
				local fake = setmetatable({
					arrivedRun = false, returning = false, ticketTried = true, ticketReading = false,
					ticket = { difficulty = diff, roster = { { userId = 990002, name = "Arriver", display = "Arriver" } } },
					onArrivalFn = nil,
				}, getmetatable(party))
				local got = nil
				task.delay(0.6, function()
					fake.onArrivalFn = function(names, d) got = { names = names, d = d } end
				end)
				fake:_arrival({ UserId = 990002, Name = "Arriver", DisplayName = "Arriver", Parent = true })
				t.assert(got ~= nil, "the handler registered late was never called")
				t.eq(got.d, diff, "difficulty")
				t.eq(got.names[1], "Arriver", "roster")
				t.eq(fake.arrivedRun, true, "arrivedRun")
			end,
		},
		{
			name = "Retention: a Studio read-only profile earns the badge key but awards no REAL badge",
			run = function(t)
				local Retention = require(Services.Retention)
				local row = t.Config.badgeByKey and t.Config.badgeByKey("BULL_RUB")
				if not row then t.skip("no BULL_RUB badge row") end
				local was = row.id
				row.id = 987654321
				t.cleanup(function() row.id = was end)
				local function make(readOnly)
					local awarded = {}
					local badges = {
						UserHasBadgeAsync = function() return false end,
						AwardBadge = function(_, uid, id) table.insert(awarded, { uid, id }); return true end,
					}
					local profiles = {}
					local save = { profiles = profiles }
					function save:get(plr) return self.profiles[plr.UserId] end
					function save:_dirty() end
					function save:sync() end
					local plr = { UserId = 990003, Name = "Badger", DisplayName = "Badger", Parent = true }
					profiles[plr.UserId] = { cash = 0, cosmetics = {}, stats = { runs = 3, lifetimeCash = 0, daysSurvived = 0 },
						equipped = {}, retention = Rules.defaultState(), __readOnly = readOnly or nil }
					local r = Retention.new({ save = save, badges = badges, players = function() return { plr } end,
						findPlayer = function() return plr end })
					r:earn(plr, "BULL_RUB")
					return awarded, profiles[plr.UserId]
				end
				local liveAwarded = make(false)
				t.waitFor(function() return #liveAwarded > 0 end, 2, "a live profile's badge was not awarded")
				local roAwarded, roProfile = make(true)
				t.wait(0.3)
				t.eq(#roAwarded, 0, "a read-only (Studio) profile awarded a real badge")
				t.eq(roProfile.retention.badges.BULL_RUB, true, "the key is still earned in the session")
			end,
		},
		{
			name = "Purchases: owned passes are delivered on join even when the save takes longer than PROFILE_WAIT; a receipt still waits only PROFILE_WAIT",
			run = function(t)
				local Purchases = require(Services.Purchases)
				local world = { now = 0 }
				local plr = { UserId = 990004, Name = "Slow", DisplayName = "Slow", Parent = true }
				local save = {}
				function save:get(p) return if world.now >= 45 and p.UserId == plr.UserId then {} else nil end
				local market = { owned = { [2220001] = true } }
				function market:UserOwnsGamePassAsync(_uid, passId) return self.owned[passId] == true end
				local p = Purchases.new({
					save = save, market = market,
					players = { GetPlayerByUserId = function(_, id) return if id == plr.UserId then plr else nil end },
					rows = { { id = 2220001, sku = "BUNDLE_SIGNING_BONUS", kind = "pass", price = 149, name = "Bundle", desc = "x",
						contents = { "SHADES" } } },
					onSale = function(r) return (tonumber(r.id) or 0) > 0 end,
					wait = function(s) world.now += (s or 0.03) end,
					clock = function() return world.now end,
				})
				local delivered = {}
				p:setPassHandler(function(_who, sku) table.insert(delivered, sku) end)
				-- the receipt path keeps the short wait
				t.eq(p:_waitForProfile(plr), false, "a receipt found a profile that is not there")
				t.assert(world.now < 20, "the receipt wait grew: " .. t.fmt(world.now))
				world.now = 0
				p:_onPlayerAdded(plr)
				t.eq(#delivered, 1, "the owned pass was not delivered after a 45 s load")
				t.eq(delivered[1], "BUNDLE_SIGNING_BONUS", "sku")
			end,
		},
		{
			name = "Analytics: a failed load's blank profile is UNKNOWN (not new); a real one is new or veteran",
			run = function(t)
				local A = require(Services.Analytics)
				local f = A.Impl.newnessOf
				t.eq(f(nil), nil, "no profile")
				t.eq(f({ __noSave = true, stats = { runs = 0 } }), nil, "a failed load's blank")
				t.eq(f({ stats = { runs = 0 } }), true, "a new player")
				t.eq(f({ stats = { runs = 4 } }), false, "a veteran")
			end,
		},
		{
			name = "Save: a failed name lookup is not cached for the server's life (retried after a minute)",
			run = function(t)
				local Save = require(Services.Save)
				local world = { now = 0, calls = 0, fail = true }
				local s = Save.new({
					passive = true,
					store = { UpdateAsync = function() end, GetAsync = function() end },
					backupStore = false,
					profileSync = { FireClient = function() end },
					jobId = "FAULT_HUNT",
					wait = function(sec) world.now += (sec or 0.03) end,
					clock = function() return world.now end,
					isStudio = function() return false end,
					budget = function() return 100 end,
					kick = function() end,
					nameOf = function(id)
						world.calls += 1
						if world.fail then error("HTTP 503 (fake)") end
						return "RealName" .. tostring(id)
					end,
				})
				t.eq(s:_nameFor(990005), "User 990005", "fallback while failing")
				t.eq(s:_nameFor(990005), "User 990005", "fallback inside the minute")
				t.eq(world.calls, 1, "retried inside the minute")
				world.fail = false
				world.now += 61
				t.eq(s:_nameFor(990005), "RealName990005", "never retried after the failure")
				t.eq(s:_nameFor(990005), "RealName990005", "cached")
				t.eq(world.calls, 2, "a real name is cached")
			end,
		},
		{
			name = "Interactables: the spawn kit run twice gives no duplicate (Main re-runs it on the first profile sync)",
			run = function(t)
				local plr = t.needCharacter()
				local inter = t.needService("interact")
				if typeof(inter._giveTools) ~= "function" then t.skip("Interactables:_giveTools is missing") end
				inter:_giveTools(plr)
				inter:_giveTools(plr)
				local seen, dup = {}, nil
				local function scan(container)
					if not container then return end
					for _, c in ipairs(container:GetChildren()) do
						if c:IsA("Tool") then
							if seen[c.Name] then dup = c.Name end
							seen[c.Name] = true
						end
					end
				end
				scan(plr:FindFirstChildOfClass("Backpack"))
				scan(plr.Character)
				t.eq(dup, nil, "a tool was given twice")
			end,
		},
	},
}
