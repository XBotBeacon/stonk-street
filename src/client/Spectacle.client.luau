--!strict
--[[
	Spectacle (client) — OCT3 LANE D2. The two camera moves the server cannot
	make (Services/Spectacle sends them on ReplicatedStorage.Remotes.SpectacleEvent):

	  assemble      a low hero orbit round the stand-ins at `centre`
	                (`radius`), `seconds` long; their ties (models named
	                ASM_Tie, anchored) flap in the wind while it runs.
	  photo pose    the camera cuts to the photographer's lens (`cam`) and
	                holds; `flash` whites the screen out for a moment;
	                `done` gives the camera back.

	Nothing here is text. A camera that is already Scriptable when a shot
	starts belongs to something else (the menu, the tutorial film, another
	lane's shot) and is left alone. Every shot borrows and gives back the
	camera through Shared.CameraBeat (type, subject, FOV and the player's own
	angle), early if the character respawns. Both shots are FITTED to the
	group with Shared.ShotFraming (W3, 2026-10-03): the orbit radius and the
	photo's FOV grow with the number of people.

	Camera moves bound to RenderStepped cannot be measured through the Studio
	MCP (RenderStepped does not fire when Studio is driven by it); the server
	side of both events is what the tests measure.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CameraBeat = require(Shared:WaitForChild("CameraBeat"))
local ShotFraming = require(Shared:WaitForChild("ShotFraming"))
-- OCT6 F2: the photo's lens clearance, the assemble shot's open side
local StagingRules = require(Shared:WaitForChild("StagingRules"))
local flashFade: number = 0.55
local showSetProps: () -> () = function() end   -- set below (the photo's hidden camcorder)

local player = Players.LocalPlayer
local BIND = "BrokeStreetSpectacleCam"

local remotes = ReplicatedStorage:WaitForChild("Remotes", 60)
local event = remotes and remotes:WaitForChild("SpectacleEvent", 60) :: RemoteEvent?
if not event then
	warn("[Spectacle] no SpectacleEvent; the assemble shot and the group photo have no camera")
	return
end

local shotId = 0

-- Every shot borrows the camera through Shared.CameraBeat, which gives back
-- the type, the subject, the FOV and the player's own angle (W3, 2026-10-03:
-- handing back only the type left the photographer's eye-level lens on the
-- player for the rest of the day — image 3).
local function release()
	pcall(showSetProps)   -- OCT6 F2
	CameraBeat.release("spectacle")
end

-- Take the camera, or say no if something else already has it.
local function take(seconds: number): Camera?
	local cam = CameraBeat.take("spectacle", seconds + 6, function()
		pcall(function() RunService:UnbindFromRenderStep(BIND) end)
	end)
	if not cam then return nil end
	pcall(function() RunService:UnbindFromRenderStep(BIND) end)
	shotId += 1
	return cam
end

local function aspect(cam: Camera): number
	local v = cam.ViewportSize
	return if v.Y > 1 then v.X / v.Y else ShotFraming.REF_ASPECT
end

local function feetList(raw: any): { Vector3 }
	local out = {}
	if typeof(raw) == "table" then
		for _, v in ipairs(raw) do
			if typeof(v) == "Vector3" then table.insert(out, v) end
		end
	end
	return out
end

-- ── the assemble shot ────────────────────────────────────────────────
local function ties(): { { model: Model, base: CFrame, hinge: number, phase: number } }
	local out = {}
	local folder = Workspace:FindFirstChild("BrokeStreet_Spectacle")
	if not folder then return out end
	for _, d in ipairs(folder:GetDescendants()) do
		if d:IsA("Model") and d.Name == "ASM_Tie" then
			table.insert(out, { model = d, base = d:GetPivot(), hinge = tonumber(d:GetAttribute("Hinge")) or 0.8,
				phase = math.random() * math.pi * 2 })
		end
	end
	return out
end

local function assemble(msg: any)
	local centre = msg.centre
	if typeof(centre) ~= "Vector3" then return end
	local seconds = tonumber(msg.seconds) or 6.5
	local cam = take(seconds)
	if not cam then return end
	local mine = shotId
	-- the orbit is FITTED to the group (W3): the smallest radius from which
	-- every stand-in is in frame at every angle, at both ends of the rise
	local feet = feetList(msg.points)
	local fit = (tonumber(msg.radius) or 5) + 7.5
	if #feet > 0 then
		local asp = aspect(cam)
		fit = math.max(ShotFraming.orbitRadius(centre, feet, 62, asp, 1.4, 3.4),
			ShotFraming.orbitRadius(centre, feet, 62, asp, 3.0, 3.4))
	end
	local radius = fit + 2.5
	local t0 = os.clock()
	local swept = math.rad(tonumber(msg.sweepDeg) or 220)
	local list = ties()
	local lastScan = t0
	-- B7 (2026-10-04): pulled in when a wall or a desk is between the group
	-- and the lens; in at once, back out gently (no pop)
	local clipParams = ShotFraming.orbitParams()
	local curDist: number? = nil
	local lastT = 0
	-- OCT6 F2: the cast starts at the ring the people stand on (outside the
	-- bull, which is the centre: casting from inside it put the lens IN it),
	-- the sweep starts on the open side, and a pulled-in lens rises
	local ringR = math.max(tonumber(msg.radius) or 4.4, 1)
	local maxLift = tonumber(msg.maxLift) or 3.5
	local STEPS = 24
	local clear = ShotFraming.clearanceAround(centre, 3.4, 2.2, radius, ringR, STEPS, clipParams, 0.45)
	local best = StagingRules.bestSweepStart(clear, math.ceil((tonumber(msg.sweepDeg) or 220) / (360 / STEPS) - 1e-9)) -- FAULT HUNT 2026-10-11: from the raw degrees (rad->deg round-tripped 105/210/255 one step up), as the dev test computes it
	local start = (best - 1) / STEPS * math.pi * 2
	local rise = 0
	cam.FieldOfView = 62
	RunService:BindToRenderStep(BIND, Enum.RenderPriority.Camera.Value + 5, function()
		if shotId ~= mine then return end
		local t = os.clock() - t0
		if t >= seconds then
			release()
			return
		end
		-- the ties arrive a frame or two after the event; look again briefly
		if #list == 0 and os.clock() - lastScan > 0.2 then
			lastScan = os.clock()
			list = ties()
		end
		local k = t / seconds
		local eased = k * k * (3 - 2 * k)
		local a = start + swept * eased
		-- low and looking up; it rises a little and pushes in as it goes round
		local r = radius - 2.5 * eased
		local h = 1.4 + 1.6 * eased + rise
		local pos = centre + Vector3.new(math.cos(a) * r, h, math.sin(a) * r)
		local look = centre + Vector3.new(0, 3.4, 0)
		local full = (pos - look).Magnitude
		local _, want = ShotFraming.clearOrbitFrom(look, pos, clipParams, ringR, 0.45)
		local dt = math.max(t - lastT, 0)
		lastT = t
		if curDist == nil or want < curDist then
			curDist = want
		else
			curDist = curDist + (want - curDist) * math.min(dt * 4, 1)
		end
		-- pulled in: rise over the furniture (eased both ways)
		local wantLift = StagingRules.orbitLift(full, curDist :: number, maxLift)
		rise += (wantLift - rise) * math.min(dt * 3, 1)
		pos = look + (pos - look).Unit * (curDist :: number)
		cam.CFrame = CFrame.lookAt(pos, look)
		cam.Focus = CFrame.new(look)
		-- the wind: each tie lifts off the shirt about its knot and flutters
		local now = os.clock()
		for _, tie in ipairs(list) do
			if tie.model.Parent then
				local lift = math.rad(35) + math.sin(now * 9 + tie.phase) * math.rad(18)
				local yaw = math.sin(now * 6.3 + tie.phase * 1.7) * math.rad(14)
				local hinge = tie.base * CFrame.new(0, tie.hinge, 0)
				tie.model:PivotTo(hinge * CFrame.Angles(lift, 0, yaw) * CFrame.new(0, -tie.hinge, 0))
			end
		end
	end)
end

-- ── the group photo ──────────────────────────────────────────────────
local flashGui: ScreenGui? = nil
local function flash()
	local pg = player:FindFirstChildOfClass("PlayerGui")
	if not pg then return end
	if not flashGui or not flashGui.Parent then
		local g = Instance.new("ScreenGui")
		g.Name = "BS_PhotoFlash"
		g.IgnoreGuiInset = true
		g.ResetOnSpawn = false
		g.DisplayOrder = 50
		g.Parent = pg
		local f = Instance.new("Frame")
		f.Name = "White"
		f.BackgroundColor3 = Color3.new(1, 1, 1)
		f.BackgroundTransparency = 1
		f.BorderSizePixel = 0
		f.Size = UDim2.fromScale(1, 1)
		f.Parent = g
		-- REAL DEVICE (2026-10-21): the flash covers the notch too
		pcall(function()
			require(script.Parent:WaitForChild("UI"):WaitForChild("Screen")).fullBleed(f)
		end)
		flashGui = g
	end
	local f = (flashGui :: ScreenGui):FindFirstChild("White") :: Frame
	-- OCT6 F2: a clean white camera flash — full white at once, a beat, out
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	f.BackgroundTransparency = 0
	local fadeT = tonumber(flashFade) or 0.55
	task.delay(0.06, function()
		if f.Parent then
			TweenService:Create(f, TweenInfo.new(fadeT, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
		end
	end)
end

-- OCT6 F2 (the owner: "a navy circle whooshes in and out before the
-- flash"). The cause: the shot started 0.4 in front of the camcorder's pivot,
-- INSIDE its lens hood (the hood reaches 0.88 in front), and pushed 0.8 out of
-- it — the dark barrel ring filled the screen and slid away. Now the camera
-- starts LENS_CLEAR in front of the pivot (past the hood) and the camcorder +
-- tripod are hidden on this screen for the shot (LocalTransparencyModifier).
local hiddenProps: { BasePart } = {}
local function hideSetProps()
	local folder = Workspace:FindFirstChild("BrokeStreet_Spectacle")
	local set = folder and folder:FindFirstChild("PHO_Set", true)
	local tripod = set and set:FindFirstChild("PHO_Tripod")
	if not tripod then return end
	for _, d in ipairs(tripod:GetDescendants()) do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = 1
			table.insert(hiddenProps, d)
		end
	end
end
showSetProps = function()
	for _, p in ipairs(hiddenProps) do
		if p.Parent then p.LocalTransparencyModifier = 0 end
	end
	table.clear(hiddenProps)
end

local function photoPose(msg: any)
	local cf = msg.cam
	if typeof(cf) ~= "CFrame" then return end
	local seconds = tonumber(msg.seconds) or 4.2
	local cam = take(seconds + 1.5)
	if not cam then return end
	local mine = shotId
	local t0 = os.clock()
	if typeof(msg.flashFade) == "number" then flashFade = msg.flashFade end
	-- `cam` is 0.4 in front of the camcorder's pivot; the shot runs from
	-- LENS_CLEAR to LENS_CLEAR + PUSH in front of the pivot (StagingRules)
	local startD, endD = StagingRules.photoStart(tonumber(msg.lensClear) or 1.3, tonumber(msg.push) or 0.6)
	local fromCam, toCam = startD - 0.4, endD - 0.4
	-- the server put the lens where everyone fits at 4:3; widen for this
	-- screen if it needs it, measured at the END of the push (the tightest)
	local feet = feetList(msg.points)
	local fov = 48
	if #feet > 0 then
		fov = ShotFraming.fitFov(cf * CFrame.new(0, 0, -toCam), aspect(cam), ShotFraming.corners(feet), 48, 80)
	end
	cam.FieldOfView = fov
	-- the first frame is already the clear one (no frame at the old spot)
	cam.CFrame = cf * CFrame.new(0, 0, -fromCam)
	hideSetProps()
	task.delay(0.3, function()
		-- the set can arrive a frame after the packet
		if shotId == mine and #hiddenProps == 0 then hideSetProps() end
	end)
	RunService:BindToRenderStep(BIND, Enum.RenderPriority.Camera.Value + 5, function()
		if shotId ~= mine then return end
		-- a slow push in, the way a held shot breathes
		local t = os.clock() - t0
		if t > seconds + 1.5 then
			release()
			return
		end
		local push = fromCam + math.min(t / math.max(seconds, 0.1), 1) * (toCam - fromCam)
		cam.CFrame = cf * CFrame.new(0, 0, -push)
		cam.Focus = cf * CFrame.new(0, 0, -8)
	end)
end

event.OnClientEvent:Connect(function(msg: any)
	if typeof(msg) ~= "table" then return end
	if msg.kind == "assemble" then
		assemble(msg)
	elseif msg.kind == "assemble_end" then
		release()
	elseif msg.kind == "photo" then
		if msg.phase == "pose" then
			photoPose(msg)
		elseif msg.phase == "flash" then
			flash()
		elseif msg.phase == "done" then
			release()
		end
	end
end)

-- a respawn mid-shot: CameraBeat gives the camera to the new body
