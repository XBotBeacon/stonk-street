--!strict
--[[
	PlaceRole — which half of the game is this server?

	BrokeStreet is designed as two places sharing one codebase:

	  MENU  the office is a locked backdrop, the player lives in a full-screen
	        GUI: matchmaking, private codes, lobby browser, shop, leaderboards.
	  GAME  you walk around the floor and actually play.

	Only one place is published so far, so this module also defines the
	single-place fallback. Read `Config.PLACES` for the whole story.

	Resolution order, and why:
	  1. Studio  — TeleportService does not work there at all. Config.STUDIO_ROLE
	               "MENU" / "GAME" forces a role; "AUTO" (the default since both
	               places were published, 2026-09-29) trusts the PlaceId when it
	               is one of ours and otherwise falls back to MENU, because an
	               unpublished copy reports 0.
	  2. Exact match against Config.PLACES.
	  3. Anything else (a fork, a copied place) defaults to GAME. A server that
	     cannot identify itself should still be playable, not a dead menu that
	     teleports nowhere.
]]

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local PlaceRole = {}

PlaceRole.MENU = "MENU"
PlaceRole.GAME = "GAME"

local resolved: string
local reason: string

if RunService:IsStudio() and Config.STUDIO_ROLE ~= "AUTO" then
	resolved = (Config.STUDIO_ROLE == PlaceRole.MENU) and PlaceRole.MENU or PlaceRole.GAME
	reason = "Studio override (Config.STUDIO_ROLE)"
elseif RunService:IsStudio() then
	--[[
		AUTO. Both places are published now, and a place opened from Roblox
		in Studio reports its real PlaceId — so trust it when it is one of
		ours. Anything else (a local .rbxl, an unpublished copy reports 0)
		is the menu, which is what every Studio session was before AUTO.
	]]
	if Config.PLACES.GAME ~= 0 and game.PlaceId == Config.PLACES.GAME then
		resolved = PlaceRole.GAME
		reason = "Studio, PlaceId is Config.PLACES.GAME"
	else
		resolved = PlaceRole.MENU
		reason = if game.PlaceId == Config.PLACES.MENU
			then "Studio, PlaceId is Config.PLACES.MENU"
			else ("Studio, unrecognised PlaceId %d — MENU"):format(game.PlaceId)
	end
elseif Config.PLACES.GAME ~= 0 and game.PlaceId == Config.PLACES.GAME then
	resolved = PlaceRole.GAME
	reason = "PlaceId matches Config.PLACES.GAME"
elseif game.PlaceId == Config.PLACES.MENU then
	resolved = PlaceRole.MENU
	reason = "PlaceId matches Config.PLACES.MENU"
else
	resolved = PlaceRole.GAME
	reason = ("unrecognised PlaceId %d — defaulting to GAME"):format(game.PlaceId)
end

--[[
	True when the second place does not exist yet. In this state the menu is
	still fully usable, but pressing START does not teleport: Party starts the
	run in the current server, unfreezes the character and drops the menu.

	Everything downstream should branch on THIS, never on RunService:IsStudio(),
	so that the fallback is exercised by the same code path in Studio and live.
]]
function PlaceRole.isSinglePlace(): boolean
	return Config.PLACES.GAME == 0
end

function PlaceRole.get(): string
	return resolved
end

function PlaceRole.isMenu(): boolean
	return resolved == PlaceRole.MENU
end

function PlaceRole.isGame(): boolean
	return resolved == PlaceRole.GAME
end

--[[
	Can this server actually send players somewhere else? False in Studio (no
	teleports) and false while GAME is unpublished. Party checks this before
	reserving anything.
]]
function PlaceRole.canTeleport(): boolean
	return not RunService:IsStudio() and Config.PLACES.GAME ~= 0
end

--[[
	(2026-10-21): does this server host the office floor's day? True on GAME,
	and on a MENU that cannot teleport (Studio, single-place), which runs the
	day locally. Only a menu that really teleports away never hosts one.
	Client scripts for the floor gate on THIS, not on isGame(): an isGame()
	gate made the vending machine's BROWSE (Purchases.client) never exist in
	a Studio playtest, so its clash with TAKE A JELLY was never seen.
]]
function PlaceRole.hostsFloor(): boolean
	-- PRELIVE (2026-10-22): or a live MENU that fell back to a local run
	if workspace:GetAttribute(PlaceRole.FLOOR_ATTR) == true then return true end
	-- (tests only: _baseOverride stands in for the boot rule, so the wake
	-- path of a live MENU can be exercised in Studio; nil everywhere else)
	if PlaceRole._baseOverride ~= nil then return PlaceRole._baseOverride == true end
	return not (PlaceRole.isMenu() and PlaceRole.canTeleport())
end

--[[
	PRELIVE (2026-10-22): THE FALLBACK FLOOR. hostsFloor() used to be decided
	at boot, so a live MENU server that fell back to a LOCAL run (Party:
	_localLaunch, after a ReserveServer or teleport failure) ran the day
	without vending BROWSE, the office games' client, THE SHOWROOM or the
	money moments. Party now calls setFloorLive() as a local run starts; the
	Workspace attribute replicates, hostsFloor() honours it, and every floor
	script waits for it instead of returning at boot:

	  PlaceRole.waitForFloor()   a client script's gate: returns at once where
	                             the floor runs, else yields until it does (in
	                             a menu that never runs a day, forever: the
	                             script simply never starts, as before)
	  PlaceRole.whenFloor(fn)    a server block's gate: fn() now, or once when
	                             the flag goes up. Never blocks the caller.

	The flag is never cleared: once this server has hosted a day, the floor
	features stay up (they are inert in the menu).
]]
PlaceRole.FLOOR_ATTR = "BS_FloorLive"
PlaceRole._baseOverride = nil :: boolean?

function PlaceRole.setFloorLive()
	if RunService:IsServer() then
		workspace:SetAttribute(PlaceRole.FLOOR_ATTR, true)
	end
end

function PlaceRole.waitForFloor()
	while not PlaceRole.hostsFloor() do
		workspace:GetAttributeChangedSignal(PlaceRole.FLOOR_ATTR):Wait()
	end
end

function PlaceRole.whenFloor(fn: () -> ())
	if PlaceRole.hostsFloor() then
		fn()
		return
	end
	local conn: RBXScriptConnection? = nil
	conn = workspace:GetAttributeChangedSignal(PlaceRole.FLOOR_ATTR):Connect(function()
		if not PlaceRole.hostsFloor() then return end
		if conn then conn:Disconnect() end
		conn = nil
		fn()
	end)
end

function PlaceRole.describe(): string
	return ("role=%s (%s) · singlePlace=%s · canTeleport=%s")
		:format(resolved, reason, tostring(PlaceRole.isSinglePlace()), tostring(PlaceRole.canTeleport()))
end

return PlaceRole
