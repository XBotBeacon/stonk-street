--!strict
--[[
	OfficeDrills (client) — OCT3 LANE C2. The halves of the office drills
	that only a screen can do. Server: Services/OfficeDrills (an extension of
	SetPieces); packets arrive on the SetPiece remote, which SetPieceFX also
	reads and ignores these kinds of.

	  fireDrill     the alarm strobes: a red ColorCorrection pulse in Lighting
	                and six local beacons near the ceiling (neon + PointLight)
	                flashing red / white, for `seconds`
	  fireDrillEnd  they stop
	  elevator      (to the rider only) fadeIn -> ride (the camera holds on
	                the two of you in the car: Scriptable, from camFrom to
	                camAt, a very slow push) -> out -> end (camera back)
	  clearFx       the bell: everything above ends now

	Everything is created here and destroyed here; the only shared thing
	touched is the camera, borrowed and given back through Shared.CameraBeat
	(type, subject, FOV and the player's own angle — W3, 2026-10-03). Every
	effect also ends on its own timer, so a lost packet cannot leave a screen
	strobing or the camera held.

	The camera hold is bound to RenderStepped, which never fires while
	Studio is driven through the MCP: its framing has NOT been measured.
]]

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local CameraBeat = require(Shared.CameraBeat)

local player = Players.LocalPlayer
local SetPiece = Remotes.get("SetPiece")

-- ── the strobes ────────────────────────────────────────────────────
local drillToken = 0
local drillParts: { Instance } = {}
local cc: ColorCorrectionEffect? = nil

local function stopDrill()
	drillToken += 1
	for _, p in ipairs(drillParts) do
		if p.Parent then p:Destroy() end
	end
	table.clear(drillParts)
	if cc then
		cc:Destroy()
		cc = nil
	end
end

local function startDrill(seconds: number, strobes: { Vector3 })
	stopDrill()
	local mine = drillToken
	local fx = Instance.new("ColorCorrectionEffect")
	fx.Name = "BS_FireDrill"
	fx.TintColor = Color3.new(1, 1, 1)
	fx.Parent = Lighting
	cc = fx
	local folder = Instance.new("Folder")
	folder.Name = "BS_FireDrillStrobes"
	folder.Parent = workspace
	table.insert(drillParts, folder)
	local lamps = {}
	for _, at in ipairs(strobes) do
		local p = Instance.new("Part")
		p.Name = "FDR_Strobe"
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Size = Vector3.new(0.9, 0.35, 0.9)
		p.Material = Enum.Material.Neon
		p.Color = Color3.fromRGB(230, 40, 40)
		p.CFrame = CFrame.new(at)
		local l = Instance.new("PointLight")
		l.Range = 36
		l.Brightness = 3
		l.Color = Color3.fromRGB(255, 60, 50)
		l.Parent = p
		p.Parent = folder
		table.insert(lamps, { p = p, l = l })
	end
	task.spawn(function()
		local t0 = os.clock()
		local n = 0
		while drillToken == mine and os.clock() - t0 < seconds do
			n += 1
			-- red, dark, white flash, dark: the alarm's rhythm
			local phase = n % 4
			local on = phase == 1 or phase == 3
			local white = phase == 3
			for _, e in ipairs(lamps) do
				e.l.Enabled = on
				e.p.Color = if white then Color3.fromRGB(255, 250, 245) elseif on then Color3.fromRGB(255, 40, 40)
					else Color3.fromRGB(90, 20, 20)
				e.l.Color = if white then Color3.fromRGB(255, 245, 240) else Color3.fromRGB(255, 60, 50)
			end
			if fx.Parent then
				fx.TintColor = if on and not white then Color3.fromRGB(255, 200, 196) else Color3.new(1, 1, 1)
				fx.Brightness = if white then 0.12 elseif on then 0.02 else -0.04
			end
			task.wait(0.22)
		end
		if drillToken == mine then stopDrill() end
	end)
end

-- ── the lift ───────────────────────────────────────────────────────
local fadeGui: ScreenGui? = nil
local fadeFrame: Frame? = nil
local ride: any = nil

local function fader(): Frame
	if fadeFrame and fadeFrame.Parent then return fadeFrame end
	local g = Instance.new("ScreenGui")
	g.Name = "BS_DrillFade"
	g.IgnoreGuiInset = true
	g.ResetOnSpawn = false
	g.DisplayOrder = 900
	g.Parent = player:WaitForChild("PlayerGui")
	local f = Instance.new("Frame")
	f.BackgroundColor3 = Color3.new(0, 0, 0)
	f.BorderSizePixel = 0
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundTransparency = 1
	f.Parent = g
	-- REAL DEVICE (2026-10-21): the fade to black covers the notch too
	pcall(function()
		require(script.Parent:WaitForChild("UI"):WaitForChild("Screen")).fullBleed(f)
	end)
	fadeGui = g
	fadeFrame = f
	return f
end

local function fade(to: number, t: number)
	local f = fader()
	TweenService:Create(f, TweenInfo.new(t, Enum.EasingStyle.Quad), { BackgroundTransparency = to }):Play()
end

local function endRide()
	local r = ride
	ride = nil
	if r then
		-- W3 (playtest): CameraBeat gives back the type, subject, FOV AND the
		-- player's own angle; handing back only the type left the lift's steep
		-- look-down on the player for the rest of the day (image 2)
		-- (behind: they come out of the doors facing the floor; the camera
		-- sits behind them, not against the lift)
		CameraBeat.release("elevator", true)
	end
	fade(1, 0.5)
	task.delay(0.6, function()
		if not ride and fadeGui then
			fadeGui:Destroy()
			fadeGui = nil
			fadeFrame = nil
		end
	end)
end

local function startRide(p: any)
	if typeof(p.camFrom) ~= "Vector3" or typeof(p.camAt) ~= "Vector3" then return end
	if ride then endRide() end
	local seconds = tonumber(p.seconds) or 10
	local r = { t0 = os.clock(), seconds = seconds }
	local cam = CameraBeat.take("elevator", seconds + 8, function()
		pcall(function() RunService:UnbindFromRenderStep("BS_ElevatorCam") end)
		if ride == r then
			-- the watchdog or a respawn: a lost "end" never leaves it black
			ride = nil
			fade(1, 0.5)
		end
	end)
	if not cam then
		-- something else (the menu, the tutorial) has the camera: no hold, but
		-- never leave the screen black
		fade(1, 0.5)
		return
	end
	ride = r
	cam.FieldOfView = 62
	local from: Vector3, at: Vector3 = p.camFrom, p.camAt
	-- a very slow push toward the two of them: 0.5 studs over the ride
	local push = (at - from).Unit * 0.5
	-- after CameraBounds (Camera + 1), which reads Focus: keep Focus in the car
	RunService:BindToRenderStep("BS_ElevatorCam", Enum.RenderPriority.Camera.Value + 5, function()
		if ride ~= r then return end
		local a = math.clamp((os.clock() - r.t0) / r.seconds, 0, 1)
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = CFrame.lookAt(from + push * a, at)
		cam.Focus = CFrame.new(at)
	end)
	fade(1, 0.5)
end

SetPiece.OnClientEvent:Connect(function(p)
	if typeof(p) ~= "table" then return end
	if p.kind == "fireDrill" then
		local strobes = {}
		if typeof(p.strobes) == "table" then
			for _, v in ipairs(p.strobes) do
				if typeof(v) == "Vector3" then table.insert(strobes, v) end
			end
		end
		startDrill(math.clamp(tonumber(p.seconds) or 40, 1, 120), strobes)
	elseif p.kind == "fireDrillEnd" then
		stopDrill()
	elseif p.kind == "elevator" then
		if p.phase == "fadeIn" then
			fade(0, 0.45)
			task.delay(4, function()
				-- never left black: no ride arrived
				if not ride and fadeFrame and fadeFrame.BackgroundTransparency < 1 then fade(1, 0.4) end
			end)
		elseif p.phase == "ride" then
			startRide(p)
		elseif p.phase == "out" then
			fade(0, 0.4)
		elseif p.phase == "end" then
			endRide()
		end
	elseif p.kind == "clearFx" then
		stopDrill()
		if ride or fadeGui then endRide() end
	end
end)

player.CharacterAdded:Connect(function()
	-- CameraBeat hands the camera to the new body; this clears the fade
	if ride or fadeGui then endRide() end
end)
