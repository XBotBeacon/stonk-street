--!strict
--[[
	DevGate — S1 (2026-10-05). WHERE developer tooling may change the world.

	Config.DEV.LIVE stays true on purpose: the owner uses the dev panel's
	MATCHMAKING self-test and the INFO readouts in real servers. But a dev
	pressing FIRE THE CHIMP, CREDIT $1M or RUN TESTS in a PUBLIC server moves
	strangers' bodies, their shared Bank and their run. So, on top of
	DevPanel's per-request authorisation (WHO may use it), this answers WHERE
	the destructive half may run:

	    Studio                                         -> yes
	    a private / reserved server (PrivateServerId ~= "")
	      whose every player is an authorised developer -> yes
	    anything else (a public server, or a stranger
	      in the private one)                          -> no, with the reason

	It is asked on EVERY request (a stranger can join a private server at any
	moment). Used by DevPanel (every action that is not read-only, previews,
	data grants, RUN TESTS) and by Dev/TestRunner's own refusal, so a test run
	can never start in a public server even if some other path reached it.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local DevGate = {}

local rankCache: { [number]: { rank: number?, at: number } } = {}
local RANK_TTL = 300

-- PRELIVE (2026-10-22): the live dev panel is OWNER-ONLY. One rule for both
-- DevPanel:_authorised and isDev: a group rank lets you in only at
-- Config.DEV.MIN_RANK or above, and that is never below 255 (the group's
-- owner, which is her), whatever the config says. Group admins (254) are out.
-- Studio is not asked (everyone is a dev there, as before).
DevGate.OWNER_RANK = 255
function DevGate.rankAllowed(rank: number?): boolean
	if typeof(rank) ~= "number" then return false end
	local DEV: any = (Config :: any).DEV or {}
	local minRank = math.max(tonumber(DEV.MIN_RANK) or DevGate.OWNER_RANK, DevGate.OWNER_RANK)
	return rank >= minRank
end

-- The same allow-list rule as DevPanel:_authorised, for callers that do not
-- have a DevPanel (TestRunner). Group rank cached per user for RANK_TTL.
function DevGate.isDev(plr: Player): boolean
	if RunService:IsStudio() then return true end
	local DEV: any = (Config :: any).DEV or {}
	if DEV.LIVE ~= true then return false end
	if typeof(DEV.USER_IDS) == "table" and table.find(DEV.USER_IDS, plr.UserId) then return true end
	local gid = tonumber(DEV.GROUP_ID)
	if not gid or gid <= 0 then return false end
	local c = rankCache[plr.UserId]
	if not c or os.clock() - c.at > RANK_TTL then
		local ok, rank = pcall(function() return plr:GetRankInGroup(gid) end)
		c = { rank = if ok and typeof(rank) == "number" then rank else nil, at = os.clock() }
		rankCache[plr.UserId] = c
	end
	return DevGate.rankAllowed(c.rank) -- PRELIVE (2026-10-22): owner-only
end

-- (allowed, why). `isDev` defaults to DevGate.isDev; DevPanel passes its own.
-- `overrides` is for the test suite: { studio = bool?, privateId = string?, players = {..}? }
function DevGate.mutationsAllowed(isDev: ((Player) -> boolean)?, overrides: any?): (boolean, string)
	local o = overrides or {}
	local studio = if o.studio ~= nil then o.studio == true else RunService:IsStudio()
	if studio then return true, "Studio" end
	local privateId = if o.privateId ~= nil then o.privateId else game.PrivateServerId
	if privateId == "" then
		return false, "this is a public server"
	end
	local check = isDev or DevGate.isDev
	for _, p in ipairs(o.players or Players:GetPlayers()) do
		local ok, yes = pcall(check, p)
		if not (ok and yes == true) then
			return false, ("%s is in this server and is not a developer"):format(tostring(p.Name))
		end
	end
	return true, "a private server with developers only"
end

DevGate.REFUSAL = "Refused: %s. This runs in Studio, or in a private server with only developers in it."

Players.PlayerRemoving:Connect(function(plr)
	rankCache[plr.UserId] = nil
end)

return DevGate
