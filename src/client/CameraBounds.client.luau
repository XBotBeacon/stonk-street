--!strict
--[[
	CameraBounds — keeps the camera inside the building.

	Andrew, with a screenshot taken from out over the water looking back
	through the south window wall at the whole office: the camera walks
	straight through the glass, and from outside the place reads as a doll's
	house with no fourth wall.

	WHY THE DEFAULT CAMERA DOES NOT ALREADY DO THIS
	It nearly does. Roblox's Popper module pulls the camera in when something
	is between you and it — but it only counts a part as an occluder if
	`Transparency < 0.25`. The window wall is `Workspace.BrokeStreet_Map.
	WindowWall.Glass`, a 110 x 8.2 slab at z = -49 with Transparency 0.90. It
	is CanCollide true and it stops the PLAYER perfectly well; the camera is
	told to ignore it because it is see-through, which is normally the
	behaviour you want from a window.

	There is no property that fixes this. Dropping the glass under 0.25 would
	make it a frosted wall, and the LocalTransparencyModifier trick runs the
	wrong way (Popper adds it to the total, so it makes a part LESS occluding,
	not more). So the pull-in is done here instead, against an explicit list of
	surfaces that bound the room, glass included.

	HOW
	After the default camera has run for the frame, cast from the point the
	camera is looking at out to where the camera wants to be. If that segment
	crosses a boundary surface, the camera is moved to just inside the hit.
	Only the POSITION is touched — the rotation the player chose is kept
	exactly, so this reads as the camera sliding along the glass rather than as
	the game grabbing the mouse.

	WHAT IT DELIBERATELY DOES NOT DO
	Nothing is clamped when the ray misses, so anywhere outside the shell — the
	jail at (220, 0), the menu camera, a spectator — behaves normally and this
	script costs one raycast a frame and nothing else. It is a pull-in, not a
	box the player is locked into.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer

-- How far inside the surface to sit. Below about 0.4 the near plane starts
-- clipping through and you see the skybox through the corner of the glass.
local MARGIN = 0.6
-- A camera closer to the subject than this is first person or nearly so, and
-- there is nothing sensible to pull in.
local MIN_DISTANCE = 0.75

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.IgnoreWater = true
params.RespectCanCollide = false

--[[
	The surfaces that bound the room, gathered once.

	An Include filter rather than an Exclude one, deliberately. Excluding the
	character and letting everything else occlude would have the camera
	snagging on desks, chairs, the bull and every prop on the floor — which is
	the default camera's job and it already does it for the parts it should.
	This list is only the shell and the glass, so the one thing this script
	adds is "you cannot leave the building".
]]
local function collectBounds(): { BasePart }
	local out: { BasePart } = {}
	local map = Workspace:FindFirstChild("BrokeStreet_Map")
	if not map then return out end
	for _, groupName in ipairs({ "Shell", "WindowWall" }) do
		local group = map:FindFirstChild(groupName)
		if group then
			for _, d in ipairs(group:GetDescendants()) do
				if d:IsA("BasePart") then
					table.insert(out, d)
				end
			end
			if group:IsA("BasePart") then
				table.insert(out, group)
			end
		end
	end
	return out
end

local bounds: { BasePart } = {}

--[[
	PERF 2026-10-11 (docs/PERF_2026-10-11.md): the last frame's answer. The
	pull-in is a pure function of (focus, wanted camera CFrame, the shell), and
	the shell never moves, so when the default camera asks for exactly what it
	asked for last frame — a player sat at a desk trading, which on a phone is
	most of a day — the raycast is skipped and last frame's result reapplied.
	Any change to either input, or to the bounds list, casts again, so the
	camera ends up exactly where it did before.
]]
local lastFocus: Vector3? = nil
local lastWanted: CFrame? = nil
local lastPulled: CFrame? = nil   -- nil = the ray missed, nothing to do

local function refreshBounds()
	bounds = collectBounds()
	params.FilterDescendantsInstances = bounds
	lastFocus, lastWanted, lastPulled = nil, nil, nil
end

task.spawn(function()
	local map = Workspace:WaitForChild("BrokeStreet_Map", 30)
	if not map then
		warn("[CameraBounds] BrokeStreet_Map never arrived — camera is unbounded")
		return
	end
	map:WaitForChild("Shell", 20)
	task.wait(0.25)
	refreshBounds()
	print(("[CameraBounds] %d boundary surfaces"):format(#bounds))

	-- the shell does not move, but it can stream in late
	local pending = false
	map.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") and not pending then
			pending = true
			task.delay(1, function()
				pending = false
				refreshBounds()
			end)
		end
	end)
end)

--[[
	Runs at Camera + 1 so the default camera has already written its CFrame for
	this frame and this is the last word on where the camera ends up. Doing it
	on Heartbeat instead would apply last frame's correction to this frame's
	camera and judder visibly whenever you turn.
]]
RunService:BindToRenderStep("BrokeStreetCameraBounds", Enum.RenderPriority.Camera.Value + 1, function()
	if #bounds == 0 then return end
	local cam = Workspace.CurrentCamera
	if not cam then return end
	-- (2026-10-22): a scripted shot that places its own lens opts out (THE
	-- SHOWROOM's close-up was dragged under the floor along a stale Focus)
	if cam:GetAttribute("BSNoBounds") == true then
		lastFocus, lastWanted, lastPulled = nil, nil, nil
		return
	end

	local focus = cam.Focus.Position
	local cf = cam.CFrame
	if focus == lastFocus and cf == lastWanted then
		if lastPulled then cam.CFrame = lastPulled end
		return
	end
	lastFocus, lastWanted, lastPulled = focus, cf, nil
	local offset = cf.Position - focus
	local dist = offset.Magnitude
	if dist < MIN_DISTANCE then return end

	local hit = Workspace:Raycast(focus, offset, params)
	if not hit then return end

	-- FAULT HUNT 2026-10-11: the margin is capped by how far the HIT is,
	-- not the whole camera distance: with a wall closer than MARGIN to the
	-- focus, the old cap stepped the lens back past the focus, into the
	-- player's own head
	local pulled = hit.Position - offset.Unit * math.min(MARGIN, hit.Distance)
	-- position only; the player keeps the angle they aimed
	lastPulled = CFrame.new(pulled) * cf.Rotation
	cam.CFrame = lastPulled
end)
