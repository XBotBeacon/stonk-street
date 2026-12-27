--!strict
--[[
	ChairRide — grab the chair with the mouse and spin it.

	A/D on the VehicleSeat gives you a powered turn (ChairService owns that).
	This is the other half of a swivel chair: while you are sitting in one,
	HOLD LEFT MOUSE AND DRAG SIDEWAYS and the chair spins with your hand, then
	coasts down on its own friction when you let go.

	WHY THIS SENDS A REMOTE INSTEAD OF JUST SHOVING THE PHYSICS
	Sitting hands network ownership of the chair to this client, so the obvious
	build is to write the assembly's angular velocity here and let it replicate
	— no remote, no round trip. That was the first version and it does not
	work. ChairService keeps a swivel constraint live on the chair to shape its
	coast (the collider's friction is far too strong to coast on its own), and
	that constraint corrects any velocity written here back to the commanded
	rate inside a frame. Measured: an injected 5 rad/s shove was gone before
	the next sample, and small drags never registered at all.

	Trying to make the server NOTICE the shove instead — adopt any spin faster
	than the one it is commanding — was worse. During the coast the physical
	rate always lags above the commanded one, so that rule re-adopted the old
	value every frame and stalled the decay at 0.06/s against the 0.8/s it was
	asked for.

	So the drag is sent as a message and the server adds it to the rate it is
	already commanding. One small remote at 30 Hz while the button is down,
	and nothing at all the rest of the time.

	WHY LEFT MOUSE IS SUNK
	Roblox's default camera rotates on BOTH mouse buttons in third person, so a
	plain listener would spin the chair and swing the camera at the same time.
	The binding below is a ContextActionService action at a priority above the
	camera's that returns Sink, so while you are seated in a chair the left
	button belongs to the chair and the right button still belongs to the
	camera. Standing up unbinds it, so nothing is swallowed anywhere else in
	the game.
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
local ChairSpin = Remotes.get("ChairSpin")
-- S4: a pad (D-pad left / right) and a phone (two on-screen buttons) spin it too
local InputHints = require(script.Parent:WaitForChild("UI"):WaitForChild("InputHints"))

local player = Players.LocalPlayer

local ACTION = "BrokeStreetChairSpin"
-- Above Enum.ContextActionPriority.High so it beats the camera's own binding.
local ACTION_PRIORITY = 3000

-- radians/second of spin added per pixel of horizontal drag. Tuned so a brisk
-- flick across a third of the screen gets you most of the way to the cap.
local DRAG_GAIN = 0.010
-- Drag is accumulated between sends rather than fired per frame, so a 240 Hz
-- mouse does not put 240 remotes a second on the wire.
local SEND_HZ = 30

local seat: VehicleSeat? = nil
-- S4: -1 / 0 / 1 while a spin button (D-pad or touch) is held, and the drag
-- equivalent it is worth per second (~600 px of mouse drag a second).
local holdDir = 0
local HOLD_RATE = 6.0
local ACTION_L, ACTION_R = "BS_S4_ChairLeft", "BS_S4_ChairRight"
local function holdAction(dir: number)
	return function(_, state: Enum.UserInputState)
		if not seat then return Enum.ContextActionResult.Pass end
		if state == Enum.UserInputState.Begin then
			holdDir = dir
		elseif holdDir == dir then
			holdDir = 0
		end
		return Enum.ContextActionResult.Sink
	end
end
local dragging = false
local lastX = 0


local function onAction(_, state: Enum.UserInputState)
	if not seat then return Enum.ContextActionResult.Pass end
	if state == Enum.UserInputState.Begin then
		dragging = true
		lastX = UserInputService:GetMouseLocation().X
	elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
		dragging = false
	end
	return Enum.ContextActionResult.Sink
end

--[[
	Read the mouse from GetMouseLocation rather than from the input object's
	Delta. Delta is only meaningful while the pointer is locked, and it is not
	locked here — the player still has a free cursor for the terminal prompts.
	Differencing the absolute position works in both states.

	Drag right spins the chair right, which is a NEGATIVE yaw about +Y.
]]
local pending = 0
local sendAccum = 0
local SEND_DT = 1 / SEND_HZ

RunService.Heartbeat:Connect(function(dt)
	if not seat then return end

	if dragging then
		local x = UserInputService:GetMouseLocation().X
		pending -= (x - lastX) * DRAG_GAIN
		lastX = x
	end
	-- S4: held buttons spin at a steady rate (same sign rule: right = negative)
	if holdDir ~= 0 then
		pending -= holdDir * HOLD_RATE * dt
	end

	sendAccum += dt
	if sendAccum < SEND_DT then return end
	sendAccum = 0
	if pending ~= 0 then
		ChairSpin:FireServer(pending)
		pending = 0
	end
end)

local function bind()
	ContextActionService:BindActionAtPriority(
		ACTION, onAction, false, ACTION_PRIORITY, Enum.UserInputType.MouseButton1
	)
	-- S4: hold to spin. createTouchButton gives a phone two buttons by the jump
	-- button; the D-pad is free while seated (no GUI is selected).
	ContextActionService:BindAction(ACTION_L, holdAction(-1), true, Enum.KeyCode.DPadLeft)
	ContextActionService:BindAction(ACTION_R, holdAction(1), true, Enum.KeyCode.DPadRight)
	InputHints.styleTouchButton(ACTION_L, "SPIN L")
	InputHints.styleTouchButton(ACTION_R, "SPIN R")
end

local function unbind()
	ContextActionService:UnbindAction(ACTION)
	ContextActionService:UnbindAction(ACTION_L) -- S4
	ContextActionService:UnbindAction(ACTION_R)
	holdDir = 0
	dragging = false
end

-- Only chairs. Sitting at a desk or anywhere else must not swallow the mouse.
local function chairSeatOf(hum: Humanoid): VehicleSeat?
	local part = hum.SeatPart
	if part and part:IsA("VehicleSeat") and part.Name == "CHR_VehicleSeat" then
		return part
	end
	return nil
end

local function watch(character: Model)
	local hum = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not hum then return end
	local function refresh()
		local s = chairSeatOf(hum)
		if s and not seat then
			seat = s
			bind()
		elseif not s and seat then
			seat = nil
			unbind()
		elseif s then
			seat = s
		end
	end
	hum:GetPropertyChangedSignal("SeatPart"):Connect(refresh)
	refresh()
end

if player.Character then
	watch(player.Character)
end
player.CharacterAdded:Connect(function(c)
	seat = nil
	unbind()
	watch(c)
end)

print("[ChairRide] drag-to-spin ready — hold left mouse and drag while seated")
