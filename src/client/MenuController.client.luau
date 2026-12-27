--!strict
--[[
	MenuController — the LocalScript that drives the menu.

	Everything that is not "draw a screen" lives here: the camera, the frozen
	character, the remotes, and the translation between a button press and a
	PartyRequest. Menu.luau is deliberately ignorant of all of it.

	THE MENU ROLE IS A DIFFERENT GAME. In PlaceRole.MENU the office is a
	backdrop: the camera is scripted, the character is anchored and invisible,
	and the player lives in a full-screen GUI. In PlaceRole.GAME this entire
	script does nothing at all — it returns at the top and never touches the
	camera, because the last thing a trading floor needs is a second script with
	an opinion about where you are standing.

	Branching is on PlaceRole, never on RunService:IsStudio(). A Studio playtest
	with Config.STUDIO_ROLE = "MENU" exercises exactly the code path that runs
	in production, which is the only way the fallback is ever actually tested.

	WHAT HAPPENS WHEN YOU PRESS START (or SOLO):

	  Server decides, client obeys. Party fires LaunchRun with a mode:

	    mode = "teleport"  the run is on another server. Hold the GUI up with a
	                       launching notice and let TeleportService take over.
	                       Nothing is restored, because this client is leaving.
	    mode = "local"     the run is starting in THIS server (Studio, or the
	                       GAME place not published yet). Drop the menu, put the
	                       camera back on the character, unanchor, give the
	                       walk speed back. The player is now standing in the
	                       office where they were pretending to stand.

	The client never decides which of those happens and never teleports itself.
	It cannot: the reserved-server access code is deliberately not sent here.
]]

local ContextActionService = game:GetService("ContextActionService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local PlaceRole = require(Shared.PlaceRole)

-- Dormant in the GAME role. This is the whole of the "in the GAME place this
-- stays out of the way" requirement.
if not PlaceRole.isMenu() then
	return
end

local Menu = require(script.Parent:WaitForChild("UI"):WaitForChild("Menu"))
local Sfx = require(script.Parent:WaitForChild("UI"):WaitForChild("Sfx"))
local Quality = require(script.Parent:WaitForChild("UI"):WaitForChild("Quality")) -- S4: LOW EFFECTS
local Tutorial = require(script.Parent:WaitForChild("UI"):WaitForChild("Tutorial"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local PartyRequest = Remotes.get("PartyRequest")
local PartyUpdate = Remotes.get("PartyUpdate")
local LaunchRun = Remotes.get("LaunchRun")
local ProfileSync = Remotes.get("ProfileSync")
local PhaseChanged = Remotes.get("PhaseChanged")
local PartyQuery = Remotes.fn("PartyQuery")
local PurchaseQuery = Remotes.fn("PurchaseQuery")
local PurchaseUpdate = Remotes.get("PurchaseUpdate")

-- Camera framing. The office is scenery here, so the shot is chosen to be
-- flattering rather than useful: high, slow, and always looking at the floor.
-- TODO(config): Config.UI.MENU_CAMERA = { RADIUS, HEIGHT, SPEED, PITCH }
local CAM_RADIUS   = 38    -- TODO(config) studs from the focus point
local CAM_HEIGHT   = 17    -- TODO(config) studs above it
local CAM_SPEED    = 0.045 -- TODO(config) radians per second — a slow drift, not a whirl
local CAM_FOV      = 55    -- TODO(config)
local WIRE_TIMEOUT = 6     -- TODO(config) seconds before we admit Party is not wired

-- ─────────────────────────────────────────────────────────────────────
-- camera
-- ─────────────────────────────────────────────────────────────────────
local camera = Workspace.CurrentCamera
while not camera do
	task.wait()
	camera = Workspace.CurrentCamera
end

local camConn: RBXScriptConnection? = nil
local savedCameraType = camera.CameraType
local savedFov = camera.FieldOfView

--[[
	Where to point. In order of preference:
	  1. a Part named "MenuCamera" — the owner drops one in Studio and gets an
	     exact, art-directed shot with no orbit at all;
	  2. the average of the spawn locations, which is where the desks are;
	  3. the origin, so a placeless test still shows something.
]]
local function findFraming(): (Vector3, CFrame?)
	local marker = Workspace:FindFirstChild("MenuCamera", true)
	if marker and marker:IsA("BasePart") then
		return marker.Position, marker.CFrame
	end

	local sum = Vector3.zero
	local n = 0
	for _, d in ipairs(Workspace:GetChildren()) do
		if d:IsA("SpawnLocation") then
			sum += d.Position
			n += 1
		elseif d:IsA("Model") then
			local sp = d:FindFirstChildWhichIsA("SpawnLocation", true)
			if sp then
				sum += sp.Position
				n += 1
			end
		end
	end
	if n > 0 then
		return sum / n + Vector3.new(0, 4, 0), nil
	end
	return Vector3.new(0, 6, 0), nil
end

local function lockCamera()
	if not camera then return end
	local focus, fixed = findFraming()

	savedCameraType = camera.CameraType
	savedFov = camera.FieldOfView
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = CAM_FOV

	if camConn then camConn:Disconnect() end

	if fixed then
		camera.CFrame = fixed
		-- A placed marker is a decision someone made. Do not animate over it.
		return
	end

	local angle = 0
	camConn = RunService.RenderStepped:Connect(function(dt)
		-- the dev panel's preview room has the camera; hand it back untouched
		if player:GetAttribute("BS_InPreview") then return end
		-- and so does the tutorial's film
		if player:GetAttribute("BS_Tutorial") then return end
		angle += dt * CAM_SPEED
		local offset = Vector3.new(math.cos(angle) * CAM_RADIUS, CAM_HEIGHT, math.sin(angle) * CAM_RADIUS)
		camera.CFrame = CFrame.lookAt(focus + offset, focus)
	end)
end

local function releaseCamera()
	if camConn then
		camConn:Disconnect()
		camConn = nil
	end
	if not camera then return end
	-- Never restore Scriptable: if something else had already taken the camera
	-- when we arrived, handing it back in that state leaves the player looking
	-- at a fixed point they cannot move, which is indistinguishable from a
	-- frozen game.
	local restore = savedCameraType
	if restore == nil or restore == Enum.CameraType.Scriptable then
		restore = Enum.CameraType.Custom
	end
	camera.CameraType = restore
	camera.FieldOfView = savedFov
	if player.Character then
		local hum = player.Character:FindFirstChildOfClass("Humanoid")
		if hum then camera.CameraSubject = hum end
	end
end

-- ─────────────────────────────────────────────────────────────────────
-- character
-- The player is standing in the office the whole time; they simply cannot see
-- themselves and cannot move. Hiding rather than removing the character means
-- the unfreeze is instant and lands them exactly where they already were.
-- ─────────────────────────────────────────────────────────────────────
local frozen = false
local hideConn: RBXScriptConnection? = nil
local hideConns: { RBXScriptConnection } = {}
local savedWalk, savedJumpPower, savedJumpHeight = 16, 50, 7.2

local function freezeCharacter(character: Model)
	local found: any = character:FindFirstChildOfClass("Humanoid")
	if not found then
		found = character:WaitForChild("Humanoid", 5)
	end
	local hum: Humanoid? = found
	if hum then
		savedWalk = hum.WalkSpeed > 0 and hum.WalkSpeed or savedWalk
		if hum.UseJumpPower then
			savedJumpPower = hum.JumpPower > 0 and hum.JumpPower or savedJumpPower
			hum.JumpPower = 0
		else
			savedJumpHeight = hum.JumpHeight > 0 and hum.JumpHeight or savedJumpHeight
			hum.JumpHeight = 0
		end
		hum.WalkSpeed = 0
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end

	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		root.Anchored = true
	end

	--[[
		LocalTransparencyModifier rather than Transparency: it is purely local
		and it does not fight replication.

		It used to be re-applied to every descendant on a second RenderStepped,
		every frame (L1a, 2026-10-04: B22). Now it is event-driven: hide
		everything once, then hide again only when something CHANGES —
		a part or decal added (DescendantAdded: an accessory or a costume
		loading late), or the camera module writing the modifier back (it
		only writes when its own value changes, which is the case the old loop
		existed for). The menu's orbit is the one RenderStepped left.

		The dev panel's preview room walks a frozen menu player around the
		gallery; they should be able to see themselves there, so while
		BS_InPreview is set the modifier is actively put BACK to 0 (the camera
		module would leave a 1 there forever: measured headLTM 1.00 with the
		camera 12 studs away), and hidden again when it clears.
	]]
	if hideConn then hideConn:Disconnect() end
	for _, c in ipairs(hideConns) do c:Disconnect() end
	table.clear(hideConns)

	local function want(): number
		return if player:GetAttribute("BS_InPreview") then 0 else 1
	end
	local function apply(d: Instance)
		if not frozen then return end
		if d:IsA("BasePart") or d:IsA("Decal") then
			local v = want()
			if d.LocalTransparencyModifier ~= v then d.LocalTransparencyModifier = v end
		end
	end
	local function watch(d: Instance)
		if d:IsA("BasePart") or d:IsA("Decal") then
			apply(d)
			table.insert(hideConns, d:GetPropertyChangedSignal("LocalTransparencyModifier"):Connect(function()
				apply(d)
			end))
		end
	end

	frozen = true
	for _, d in ipairs(character:GetDescendants()) do
		watch(d)
	end
	hideConn = character.DescendantAdded:Connect(watch)
	table.insert(hideConns, player:GetAttributeChangedSignal("BS_InPreview"):Connect(function()
		for _, d in ipairs(character:GetDescendants()) do apply(d) end
	end))
end

local function thawCharacter()
	frozen = false
	if hideConn then
		hideConn:Disconnect()
		hideConn = nil
	end
	for _, c in ipairs(hideConns) do c:Disconnect() end
	table.clear(hideConns)

	local character = player.Character
	if not character then return end

	for _, d in ipairs(character:GetDescendants()) do
		if d:IsA("BasePart") or d:IsA("Decal") then
			d.LocalTransparencyModifier = 0
		end
	end

	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		root.Anchored = false
	end

	local hum = character:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = savedWalk
		if hum.UseJumpPower then
			hum.JumpPower = savedJumpPower
		else
			hum.JumpHeight = savedJumpHeight
		end
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
	end
end

local function setCoreGui(on: boolean)
	-- pcall because these throw on some platforms and a cosmetic failure must
	-- never take the menu down with it.
	pcall(function()
		-- OCT6 F4: the Roblox backpack stays off; client/Hotbar replaces it
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, on)
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, on)
	end)
end

-- ─────────────────────────────────────────────────────────────────────
-- menu
-- ─────────────────────────────────────────────────────────────────────
local menu = Menu.new()
menu:mount(playerGui)

-- S2 (2026-10-05): the TODAY card, INVITE, the group lanyard card and the
-- weekly tabs (UI/MenuRetention). Guarded: if it fails the menu is unchanged.
do
	local ok, err = pcall(function()
		local mod = script.Parent:WaitForChild("UI"):WaitForChild("MenuRetention", 5)
		if mod then (require(mod :: ModuleScript) :: any).install(menu) end
	end)
	if not ok then warn("[MenuController] MenuRetention failed: " .. tostring(err)) end
end

local inMenu = false
local launching = false
-- The first menu waits for the profile, because a first-run player gets the
-- tutorial INSTEAD (the owner: "it is like the main screen isn't there").
-- Decided on the first loaded profile, or after MENU_WAIT if none comes.
local menuDecided = false
local MENU_WAIT = 6
local heardFromServer = false

local function modeLine(): string
	if PlaceRole.canTeleport() then
		return "MATCHMAKING: LIVE"
	elseif Config.PLACES.GAME == 0 then
		return "SINGLE-PLACE MODE · RUNS START HERE"
	end
	return "STUDIO · RUNS START HERE"
end

local function enterMenu()
	if inMenu then return end
	inMenu = true
	launching = false
	-- local only (a client attribute does not replicate): the Studio camera
	-- probe reads it to tell "the menu is up" from a beat holding the camera
	player:SetAttribute("BS_InMenu", true)

	lockCamera()
	if player.Character then
		freezeCharacter(player.Character)
	end
	setCoreGui(false)

	menu:resetSession()
	menu:setVisible(menuDecided and player:GetAttribute("BS_Tutorial") ~= true)
	-- START SCREEN (2026-10-12), the owner: "I do not want the player to be on
	-- this stupid screen [Home] ... they should start on a more exciting one
	-- like either shop or play / lobby". The menu opens on PLAY; a player
	-- who is in a lobby (back from a run: the server puts them back in it)
	-- is moved on to LOBBY by the first lobby push (Menu:setLobby jumps
	-- there on the way in). Home stays one tap away in the rail.
	if menu:inLobby() then menu:show("LOBBY") else menu:show("PLAY") end
	pcall(function() require(script.Parent.UI.Telemetry).step("menu") end) -- S3
	menu:setMode(modeLine())

	-- Ask the server where we stand. This doubles as the wiring probe below.
	PartyRequest:FireServer({ action = "hello" })
end

local function exitMenu(message: string?)
	if not inMenu then return end
	inMenu = false
	player:SetAttribute("BS_InMenu", false)

	menu:setVisible(false)
	releaseCamera()
	thawCharacter()
	setCoreGui(true)

	if message then
		print("[MenuController] " .. message)
	end
end

-- ─────────────────────────────────────────────────────────────────────
-- actions
-- ─────────────────────────────────────────────────────────────────────
local function browse()
	menu:setStatus("Looking for open lobbies...")
	local ok, result = pcall(function()
		return PartyQuery:InvokeServer({ action = "browse" })
	end)
	if not ok or typeof(result) ~= "table" then
		menu:setBrowse({})
		menu:setStatus("Could not reach the lobby list", "error")
		return
	end
	menu:setBrowse(result.rows)
	if result.registry == "in-memory" then
		menu:setStatus("The lobby list is local to this server. MemoryStore is unavailable.", "warn")
	else
		menu:setStatus(("%d public lobby(s)"):format(typeof(result.rows) == "table" and #result.rows or 0))
	end
end

--[[
	(2026-10-21) QUICK MATCH, OPTIMISTIC. The owner: QUICK MATCH is slow to
	put her into a lobby. The server's part is a few MemoryStore calls
	(Party:quickMatch, now with its leave and its registry scan in parallel
	and [Party:timing] lines); the wait she SAW was the PLAY screen sitting
	there until the lobby push came back. Now the LOBBY screen opens at once
	with her in seat 1 and the code "· · · ·" while the server finds a desk
	("Finding a desk..."). START, READY and the difficulty wait for the real
	lobby; a refusal or no answer in QM_TIMEOUT puts PLAY back.
]]
local QM_TIMEOUT = 15
local qmPending: { t0: number, cancelled: boolean }? = nil

local function qmPlaceholder()
	local me = { userId = player.UserId, name = player.Name, display = player.DisplayName, ready = true }
	return {
		kind = "lobby", you = player.UserId, youAreHost = true, pending = true,
		lobby = {
			code = "· · · ·", hostUserId = player.UserId, hostName = player.Name, hostDisplay = player.DisplayName,
			difficulty = menu:pendingDifficulty(), members = { me }, max = Config.MAX_PLAYERS, public = true,
		},
	}
end

local function qmEnd(ok: boolean, why: string?)
	local p = qmPending
	if not p then return end
	qmPending = nil
	if (Config.PARTY :: any).TIMING_LOG ~= false then
		print(("[Party:timing] client QUICK MATCH: %s after %.2fs%s"):format(
			if ok then "real lobby shown" else "gave up", os.clock() - p.t0, if why then " (" .. why .. ")" else ""))
	end
	if not ok then
		menu:setLobby(nil)
		if why then menu:setStatus(why, "error") end
	end
end

local function refreshLeaderboard()
	menu:setStatus("Reading the record books...")
	local board = menu:leaderboardBoard()
	local ok, result = pcall(function()
		return PartyQuery:InvokeServer({ action = "profile.leaderboard", board = board })
	end)
	if ok and typeof(result) == "table" then
		menu:setLeaderboard(result)
		menu:setStatus("")
	else
		menu:setLeaderboard({ rows = {} })
		menu:setStatus("Leaderboard unavailable", "warn")
	end
end

menu.onAction = function(action: string, payload: any?)
	if action == "goPlay" then
		-- LOBBY ROUTING (2026-10-11): already in a lobby, PLAY means "back to
		-- it", never the browse / create screen (the owner's spec)
		if menu:inLobby() then menu:show("LOBBY") else menu:show("PLAY") end

	elseif action == "goBrowse" then
		menu:show("BROWSE")
		browse()

	elseif action == "refreshBrowse" then
		browse()

	elseif action == "goShop" then
		menu:show("SHOP")

	elseif action == "goLeaderboard" then
		menu:show("LEADERBOARD")
		refreshLeaderboard()

	elseif action == "leaderboardTab" then
		refreshLeaderboard()

	elseif action == "goSettings" then
		menu:show("SETTINGS")

	elseif action == "setPendingDifficulty" then
		-- The picker holds it; menu:pendingDifficulty() reads it back when a
		-- lobby or a solo run is actually created. Nothing to do here.

	elseif action == "solo" then
		menu:setStatus("Opening a private floor...")
		PartyRequest:FireServer({ action = "solo", difficulty = menu:pendingDifficulty() })

	elseif action == "quickMatch" then
		if qmPending then return end
		menu:setStatus("Finding a desk...")
		PartyRequest:FireServer({ action = "quickMatch" })
		-- (2026-10-21): the LOBBY screen now, the server's lobby when it lands
		if not menu:inLobby() then
			local mine = { t0 = os.clock(), cancelled = false }
			qmPending = mine
			menu:setLobby(qmPlaceholder())
			task.delay(QM_TIMEOUT, function()
				if qmPending == mine then qmEnd(false, "No answer from the lobby service. Try again.") end
			end)
		end

	elseif action == "createPrivate" then
		PartyRequest:FireServer({ action = "create", public = false, difficulty = menu:pendingDifficulty() })

	elseif action == "createPublic" then
		PartyRequest:FireServer({ action = "create", public = true, difficulty = menu:pendingDifficulty() })

	elseif action == "joinByCode" then
		-- Through the RemoteFunction, not the event: a wrong code deserves an
		-- answer immediately rather than a second of nothing.
		menu:setStatus("Checking that code...")
		local ok, result = pcall(function()
			return PartyQuery:InvokeServer({ action = "joinByCode", code = payload })
		end)
		if ok and typeof(result) == "table" then
			menu:setStatus(tostring(result.message or ""), result.ok and "good" or "error")
		else
			menu:setStatus("Could not reach the lobby service", "error")
		end

	elseif (action == "setReady" or action == "difficulty" or action == "start") and qmPending then
		menu:setStatus("Finding a desk...") -- (2026-10-21): the real lobby is on its way

	elseif action == "setReady" then
		PartyRequest:FireServer({ action = "ready", ready = payload == true })

	elseif action == "difficulty" then
		PartyRequest:FireServer({ action = "difficulty", difficulty = payload })

	elseif action == "start" then
		menu:setStatus("Reserving a floor...")
		PartyRequest:FireServer({ action = "start" })

	elseif action == "leave" and qmPending then
		-- (2026-10-21): left the placeholder: leave the real one when it lands
		qmPending.cancelled = true
		menu:setLobby(nil)

	elseif action == "leave" then
		PartyRequest:FireServer({ action = "leave" })

	elseif action == "buyCosmetic" then
		local ok, result = pcall(function()
			return PartyQuery:InvokeServer({ action = "profile.buyCosmetic", id = payload })
		end)
		if ok and typeof(result) == "table" then
			if result.ok then
				Sfx.play("PURCHASE")
				-- OCT6 F5: the HOW TO USE card (a Cash buy also equips it)
				pcall(function()
					require(script.Parent:WaitForChild("UI"):WaitForChild("HowToCard")).get(playerGui):showFor(tostring(payload))
				end)
			end
			menu:setStatus(tostring(result.message or ""), result.ok and "good" or "warn")
		else
			menu:setStatus("Purchase could not be completed", "error")
		end

	--[[
		`Save:equip` TOGGLES: equipping the id already in that slot clears
		the slot. So this one action covers both wearing a thing and taking
		it off, and the card's EQUIP/EQUIPPED state is just a readout of
		which side of the toggle you are on.
	]]
	elseif action == "equipCosmetic" then
		local ok, result = pcall(function()
			return PartyQuery:InvokeServer({ action = "profile.equip", id = payload })
		end)
		if ok and typeof(result) == "table" then
			if result.ok then
				Sfx.play("CLICK")
			else
				menu:setStatus(tostring(result.message or ""), "warn")
			end
		else
			menu:setStatus("Could not reach the wardrobe", "error")
		end

	--[[
		L3a (2026-10-04): PASS_LOADOUT's switcher and PASS_FLOOR_BOSS's
		nameplate. Loadouts are profile fields (Save, through Party, like
		equip); the nameplate goes to Purchases' query, where Services/Passes
		filters it before it is stored.
	]]
	elseif action == "saveLoadout" or action == "wearLoadout" then
		local ok, result = pcall(function()
			return PartyQuery:InvokeServer({ action = "profile." .. action, slot = payload })
		end)
		if ok and typeof(result) == "table" then
			if result.ok then Sfx.play("CLICK") end
			menu:setStatus(tostring(result.message or ""), result.ok and "good" or "warn")
		else
			menu:setStatus("Could not reach the wardrobe", "error")
		end

	elseif action == "setPlate" then
		local ok, result = pcall(function()
			return PurchaseQuery:InvokeServer({ action = "plate.set", text = payload })
		end)
		if ok and typeof(result) == "table" then
			if result.ok then Sfx.play("PURCHASE") end
			menu:setPlateStatus(tostring(result.message or ""), result.ok == true)
		else
			menu:setPlateStatus("Could not reach the server", false)
		end

	elseif action == "redeemCode" then
		local ok, result = pcall(function()
			return PartyQuery:InvokeServer({ action = "profile.redeemCode", code = payload })
		end)
		if ok and typeof(result) == "table" then
			if result.ok then Sfx.play("PURCHASE") end
			menu:setCodeStatus(tostring(result.message or ""), result.ok == true)
		else
			menu:setCodeStatus("Could not reach the server", false)
		end

	--[[
		A Robux purchase is prompted from the CLIENT — MarketplaceService's
		prompt functions are client-side and there is no server round trip to
		make here. The server half is Services/Purchases.luau: a pass is
		confirmed through PromptGamePassPurchaseFinished and the answer comes
		back on PurchaseUpdate, which repaints the card as OWNED.

		Config.robuxOnSale is the same test the server applies: an id of 0, or
		a row whose content is not built, is never prompted. Products are not
		sold from the menu at all — they are bought at the vending machine on
		the floor (Purchases.client), because what they give lands there.
	]]
	elseif action == "promptRobux" then
		local row = Config.robuxBySku(tostring(payload))
		local id = row and tonumber(row.id) or 0
		if not row then
			menu:setStatus("Unknown item", "warn")
		elseif not Config.robuxOnSale(row) then
			menu:setStatus("Not on sale yet", "warn")
		elseif row.kind == "product" then
			menu:setStatus("Sold at the vending machine, on the floor.", "warn")
		else
			menu:setStatus("Opening the purchase prompt.")
			local okPrompt = pcall(function()
				if row.kind == "product" then
					MarketplaceService:PromptProductPurchase(player, id)
				else
					MarketplaceService:PromptGamePassPurchase(player, id)
				end
			end)
			if not okPrompt then
				menu:setStatus("The purchase prompt could not be opened", "error")
			end
		end

	elseif action == "setSetting" then
		if typeof(payload) == "table" then
			if payload.key == "sfx" then
				Sfx.setVolume(tonumber(payload.value) or 1)
			elseif payload.key == "music" then
				Sfx.setMusicVolume(tonumber(payload.value) or 1)
			elseif payload.key == "lowFx" then -- S4
				Quality.setManual((tonumber(payload.value) or 0) >= 0.5)
			end
			PartyRequest:FireServer({
				action = "profile.setSetting",
				key = payload.key,
				value = payload.value,
			})
		end
	end
end

-- ─────────────────────────────────────────────────────────────────────
-- server -> client
-- ─────────────────────────────────────────────────────────────────────
PartyUpdate.OnClientEvent:Connect(function(payload)
	if typeof(payload) ~= "table" then return end
	heardFromServer = true

	if payload.kind == "lobby" then
		-- (2026-10-21): the real lobby replaces QUICK MATCH's placeholder
		local p = qmPending
		if p and p.cancelled then
			qmEnd(true, "left before it landed")
			PartyRequest:FireServer({ action = "leave" })
			return
		end
		if p then qmEnd(true) end
		menu:setLobby(payload)
		if payload.registry == "in-memory" then
			menu:setMode(modeLine() .. " · LOBBIES ARE LOCAL")
		end

	elseif payload.kind == "none" and qmPending and not payload.reason then
		-- (2026-10-21): a quiet "no lobby" (the old one, left) while QUICK MATCH
		-- is still finding a desk: keep the placeholder up
	elseif payload.kind == "none" then
		if qmPending then qmEnd(false) end
		menu:setLobby(nil)
		if payload.reason then
			menu:setStatus(tostring(payload.reason), "warn")
		end

	elseif payload.kind == "status" then
		menu:setStatus(tostring(payload.message or ""), payload.tone)

	elseif payload.kind == "error" then
		if qmPending then qmEnd(false) end -- (2026-10-21): back to PLAY
		menu:setStatus(tostring(payload.message or "Rejected"), "error")
	end
end)

--[[
	THE FIRST-RUN TUTORIAL. On the first profile that arrives loaded, if its
	settings.tutorial is not 1, the tutorial goes up over the menu at once
	(DisplayOrder 200: over the menu, under the loading screen, so it is what
	the loading screen fades into). Finished or skipped, the flag goes to the
	server and it never comes back. Once per session whatever the flag says,
	so a re-sync mid-film cannot start a second one.
]]
local tutorialStarted = false
--[[
	LIVE BUG 2026-10-11: a veteran (Associate, Day-7 streak, $61,797) was
	dropped into "Your first day at the firm". This used to start on ANY view
	with loaded = true and settings.tutorial ~= 1 -- and a profile the server
	could NOT read is a blank default with loaded = true and tutorial = 0. Now
	only the server's own positive answer starts it: view.tutorialDue
	(Save:tutorialDue -- read from the store, not blank, never seen, no runs).
	Belt and braces on top: never on a view that carries a save notice (a
	failed load), never with runs on the books.
]]
local function isTutorialDue(view: any): boolean
	if typeof(view) ~= "table" or view.loaded ~= true or view.tutorialDue ~= true then return false end
	if typeof(view.saveNotice) == "string" and view.saveNotice ~= "" and view.persistent ~= true then
		-- a failed load says so in saveNotice; a Studio read-only one too,
		-- but that one is a positive read and may stand
		if not string.find(view.saveNotice, "STUDIO", 1, true) then return false end
	end
	local s = view.settings
	if typeof(s) == "table" and tonumber(s.tutorial) == 1 then return false end
	local again = typeof(s) == "table" and tonumber(s.tutorialAgain) == 1
	local runs = typeof(view.stats) == "table" and tonumber(view.stats.runs) or 0
	return again or runs == 0
end

local function maybeTutorial(view: any)
	if tutorialStarted or not isTutorialDue(view) then return end
	tutorialStarted = true
	task.spawn(function()
		local ok, err = pcall(Tutorial.run, playerGui)
		if not ok then warn("[MenuController] tutorial failed: " .. tostring(err)) end
		PartyRequest:FireServer({ action = "profile.setSetting", key = "tutorial", value = 1 })
	end)
end

-- While the tutorial is up (Tutorial sets this attribute, whoever started it:
-- the first run or the dev panel), the menu steps aside so the tutorial's
-- terminal sits over the office the way it does at a desk.
player:GetAttributeChangedSignal("BS_Tutorial"):Connect(function()
	if not inMenu then return end
	local on = player:GetAttribute("BS_Tutorial") == true
	if not on then
		-- the film had the camera; take the art-directed shot back
		menuDecided = true
		lockCamera()
	end
	menu:setVisible(not on)
end)

local function decideMenu(view: any)
	if menuDecided then return end
	menuDecided = true
	local wantsTutorial = isTutorialDue(view) -- LIVE BUG 2026-10-11: the same test as maybeTutorial
	if not wantsTutorial and inMenu and player:GetAttribute("BS_Tutorial") ~= true then
		menu:setVisible(true)
	end
end

--[[
	LIVE BUG 2026-10-11: MENU_WAIT used to reveal the menu whether or not a
	profile had come -- the "$0, blank streak, blank TODAY'S THREE" menu,
	while the server sat in a lock wait. Now, while Save says the load is
	still going (Player attribute BS_SaveState = "loading" / "waiting";
	client/SaveStatus draws the card that says so), the menu stays back; it
	is decided by the profile when it lands, or shortly after the state ends
	(failed: the menu opens and says so). A server that never sets the
	attribute behaves as before. SAVE_HARD_WAIT is the last resort: Save's
	own wait ends (load or kick) well before it.
]]
local SAVE_HARD_WAIT = 150
local function saveBusy(): boolean
	local st = player:GetAttribute("BS_SaveState")
	return st == "loading" or st == "waiting"
end
task.delay(MENU_WAIT, function()
	if saveBusy() then return end
	decideMenu(nil)
end)
player:GetAttributeChangedSignal("BS_SaveState"):Connect(function()
	if menuDecided or saveBusy() or player:GetAttribute("BS_SaveState") == nil then return end
	-- normally ProfileSync lands right behind this and decides; this is
	-- only the fallback, never the race winner
	task.delay(2, function() decideMenu(nil) end)
end)
task.delay(SAVE_HARD_WAIT, function() decideMenu(nil) end)

--[[
	Pass ownership. Asked once when the first loaded profile arrives (the
	server needs the profile to deliver a bundle anyway), and pushed again by
	Purchases whenever a purchase lands. Nothing is asked while no row is on
	sale, so today this is two lines that never run.
]]
local askedRobux = false
local function askRobux()
	if askedRobux or not Config.robuxLive() then return end
	askedRobux = true
	task.spawn(function()
		local ok, res = pcall(function()
			return PurchaseQuery:InvokeServer({ action = "owned" })
		end)
		if ok and typeof(res) == "table" then
			menu:setRobuxOwned(res.owned)
		end
	end)
end

PurchaseUpdate.OnClientEvent:Connect(function(p)
	if typeof(p) ~= "table" then return end
	menu:setRobuxOwned(p.owned)
	if p.kind == "granted" then
		-- 2026-10-04: the owner's purchase sound (Config.SOUND_USE.PURCHASE_OK)
		local okB, SB = pcall(function() return require(Shared:WaitForChild("SoundBank", 5) :: ModuleScript) end)
		local played = okB and SB and select(2, pcall((SB :: any).playUse, "PURCHASE_OK")) ~= nil
		if not played then Sfx.play("PURCHASE") end
		menu:setStatus(("%s. It is yours."):format(tostring(p.name or "Purchased")), "good")
	elseif p.kind == "closed" then
		menu:setStatus("")
	end
end)

ProfileSync.OnClientEvent:Connect(function(view)
	if typeof(view) == "table" and typeof(view.settings) == "table" and tonumber(view.settings.sfx) then
		Sfx.setVolume(tonumber(view.settings.sfx) :: number)
	end
	-- S4: LOW EFFECTS rides the profile like the volumes
	if typeof(view) == "table" and typeof(view.settings) == "table" and tonumber(view.settings.lowFx) then
		Quality.setManual((tonumber(view.settings.lowFx) :: number) >= 0.5)
	end
	menu:setProfile(view)
	if typeof(view) == "table" and view.loaded == true then askRobux() end
	if inMenu then maybeTutorial(view) end
	if typeof(view) == "table" and view.loaded == true then decideMenu(view) end
end)

LaunchRun.OnClientEvent:Connect(function(payload)
	if typeof(payload) ~= "table" then return end
	launching = true

	if payload.mode == "teleport" then
		-- We are leaving. Keep the GUI up so the last thing on screen is a
		-- sentence rather than a frozen office.
		menu:setStatus("Launching. Teleporting to the floor.", "good")
		menu:show("TITLE")
		return
	end

	if payload.mode == "failed" then
		-- The teleport bounced and Party gave up on it. The server is about
		-- to start the day HERE (it follows this with a "local" launch), so
		-- just say what happened; the local branch below does the rest.
		menu:setStatus(tostring(payload.message or "The lift is stuck."), "error")
		return
	end

	-- mode == "local": the run is in this server. Give the player their body
	-- back and get out of the way.
	local label = tostring(payload.difficultyLabel or payload.difficulty or "")
	exitMenu(("local launch (%s)"):format(label))
end)

--[[
	Coming back from a run. Round drops to LOBBY after COLLAPSE, which in a
	single-place build is the moment the menu should exist again — otherwise the
	player is left standing in an office with nothing to press.
]]
PhaseChanged.OnClientEvent:Connect(function(payload)
	if typeof(payload) ~= "table" then return end
	if payload.phase ~= Config.PHASE.LOBBY then return end
	if inMenu or not launching then return end
	task.wait(0.5)
	enterMenu()
	menu:setStatus("Run over. The firm is hiring again.")
end)

-- ─────────────────────────────────────────────────────────────────────
-- lifecycle
-- ─────────────────────────────────────────────────────────────────────
player.CharacterAdded:Connect(function(character)
	if inMenu then
		task.wait(0.2)
		freezeCharacter(character)
		--[[
			Re-lock the camera, not just the character.

			`enterMenu()` runs as this script loads, which is usually BEFORE the
			character exists. When one spawns, Roblox's default camera module
			attaches to the new Humanoid and sets CameraType back to Custom —
			silently undoing the Scriptable lock. The menu then showed the
			office from over the player's shoulder instead of the art-directed
			shot, with no error anywhere to say so.

			Re-locking is safe to call twice: releaseCamera() already refuses to
			restore Scriptable as a "saved" type.
		]]
		lockCamera()
	end
end)

-- Belt and braces on top of the anchor: swallow movement input while the menu
-- is up, so a held W does not feed the humanoid the moment it is unanchored.
-- pcall because a binding failure is cosmetic and must never take the menu down.
pcall(function()
	ContextActionService:BindActionAtPriority("BrokeStreetMenuSink", function()
		return inMenu and Enum.ContextActionResult.Sink or Enum.ContextActionResult.Pass
	end, false, Enum.ContextActionPriority.High.Value,
		Enum.PlayerActions.CharacterForward,
		Enum.PlayerActions.CharacterBackward,
		Enum.PlayerActions.CharacterLeft,
		Enum.PlayerActions.CharacterRight,
		Enum.PlayerActions.CharacterJump)
end)

enterMenu()

-- Back from the floor. The GAME place sends everyone here when a run ends,
-- carrying { from = "game" } — a hint for the status line, nothing more.
do
	local ok, data = pcall(function()
		return game:GetService("TeleportService"):GetLocalPlayerTeleportData()
	end)
	if ok and typeof(data) == "table" and data.from == "game" then
		menu:setStatus("Run over. The firm is hiring again.")
	end
end

--[[
	The wiring probe.

	If Main has not constructed Party, nothing answers "hello" and the menu
	would sit there looking broken in a way that reads as "no lobbies exist".
	Say the real thing instead — at 8am the difference between those two
	messages is an hour.
]]
task.delay(WIRE_TIMEOUT, function()
	if heardFromServer then return end
	menu:setStatus(
		"Party service is not responding on this server. Main must construct Party.luau — see the WIRED BY MAIN AS block.",
		"error")
	warn("[MenuController] no PartyUpdate within " .. WIRE_TIMEOUT ..
		"s — Party.luau is probably not wired in Main.server.luau.")
end)

print(("[MenuController] menu active — %s · %s"):format(PlaceRole.describe(), modeLine()))
