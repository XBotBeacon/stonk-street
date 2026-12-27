--!strict
--[[
	Bodies.client — the client half of OCT3 lane A (Services/Bodies).

	BULLET TIME   BodiesEvent { kind = "bulletTime", who, seconds, seed, texts, ... }
	              Everybody sees the red loss numbers fly past the liquidated
	              player (world-sized: BillboardGuis sized in STUDS, so they
	              scale with the world, never with the zoom). Only the
	              liquidated player's camera orbits, bound to the render step,
	              with a desaturated green-ish grade and the trading terminal
	              out of the way for those seconds; all of it is put back.
	              Every number comes from shared/BulletTime, the same plan the
	              server suite measures. The framing itself cannot be measured
	              through the MCP (render step): it wants the owner's eyes.
	              Readable afterwards from the Client datamodel:
	                LocalPlayer:GetAttribute("BSBulletTime")      -- true while running
	                LocalPlayer:GetAttribute("BSBulletTimeRuns")  -- finished count
	                Workspace.CurrentCamera.CameraType            -- Custom again
	RAGDOLL       the server owns the limp body; this mirrors the humanoid
	              state on the owner's side (Physics, no getting up) and puts
	              it back on BSRagdoll = false.
	THE CRAWL     the PICK UP prompt on your own body is hidden from you, and
	              a carried body is PlatformStand on its own client too.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BulletTime = require(Shared:WaitForChild("BulletTime")) :: any
local Remotes = require(Shared:WaitForChild("Remotes")) :: any
local CameraBeat = require(Shared:WaitForChild("CameraBeat")) :: any

local player = Players.LocalPlayer
local RED = Color3.fromRGB(205, 50, 45)
local NAVY = Color3.fromRGB(38, 50, 74)

-- ── BULLET TIME ────────────────────────────────────────────────────────
local current: any = nil

local function numberPart(parent: Instance, text: string): (Part, BillboardGui)
	local p = Instance.new("Part")
	p.Name = "BT_Number"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.CFrame = CFrame.new(0, -500, 0)
	local bb = Instance.new("BillboardGui")
	bb.Name = "BT_Text"
	-- studs, not pixels: world-sized, the same size at any zoom
	bb.Size = UDim2.fromScale(math.max(#text * 0.62, 2.4), 1.35)
	bb.LightInfluence = 0
	bb.AlwaysOnTop = false
	bb.Enabled = false
	bb.Parent = p
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.TextWrapped = true   -- before TextScaled (the coupled pair)
	l.TextScaled = true
	l.Font = Enum.Font.GothamBlack
	l.TextColor3 = RED
	l.TextStrokeColor3 = NAVY
	l.TextStrokeTransparency = 0
	l.Text = text
	l.Parent = bb
	p.Parent = parent
	return p, bb
end

local function finishBulletTime(state: any)
	if state.done then return end
	state.done = true
	if state.bound then
		pcall(function() RunService:UnbindFromRenderStep("BS_BulletTime") end)
	end
	if state.conn then state.conn:Disconnect() end
	if state.folder then state.folder:Destroy() end
	if state.mine then
		-- W3 (playtest): type, subject, FOV and the player's own angle back
		-- through CameraBeat (handing back only the type left the orbit's
		-- last angle on the player)
		if state.took then CameraBeat.release("bulletTime") end
		if state.cc then state.cc:Destroy() end
		if state.term and state.termWas ~= nil then state.term.Enabled = state.termWas end
		player:SetAttribute("BSBulletTime", false)
		player:SetAttribute("BSBulletTimeRuns", (tonumber(player:GetAttribute("BSBulletTimeRuns")) or 0) + 1)
	end
	if current == state then current = nil end
end

local function bulletTime(p: any)
	local who = typeof(p.who) == "string" and Players:FindFirstChild(p.who) or nil
	local char = who and (who :: Player).Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then return end
	if current then finishBulletTime(current) end

	local plan = BulletTime.plan(p)
	local origin = root.Position
	local folder = Instance.new("Folder")
	folder.Name = "BS_BulletTime"
	folder.Parent = workspace
	local nums = {}
	for _, n in ipairs(plan.numbers) do
		local part, bb = numberPart(folder, n.text)
		table.insert(nums, { part = part, bb = bb })
	end

	local mine = who == player
	local state: any = { folder = folder, mine = mine, done = false }
	current = state
	local cam = workspace.CurrentCamera
	if mine and cam then
		state.fov = cam.FieldOfView
		state.took = CameraBeat.take("bulletTime", (tonumber(plan.seconds) or 4) + 2, function()
			pcall(function() RunService:UnbindFromRenderStep("BS_BulletTime") end)
		end) ~= nil
		if not state.took then cam = nil end
	end
	if mine and cam then
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "BS_BulletTimeCC"
		cc.Saturation = -0.55
		cc.Contrast = 0.12
		cc.TintColor = Color3.fromRGB(214, 255, 222)
		cc.Parent = Lighting
		state.cc = cc
		local pg = player:FindFirstChildOfClass("PlayerGui")
		local term = pg and pg:FindFirstChild("TradingTerminal")
		if term and term:IsA("ScreenGui") then
			state.term = term
			state.termWas = term.Enabled
			term.Enabled = false
		end
		player:SetAttribute("BSBulletTime", true)
	end

	local t0 = os.clock()
	local function step()
		local t = os.clock() - t0
		if t >= plan.seconds or not folder.Parent then
			finishBulletTime(state)
			return
		end
		for i, rec in ipairs(nums) do
			local at = BulletTime.numberAt(plan, i, t)
			rec.bb.Enabled = at ~= nil
			if at then rec.part.CFrame = CFrame.new(origin + at) end
		end
		if mine and cam then
			cam.CameraType = Enum.CameraType.Scriptable
			cam.CFrame = BulletTime.cameraAt(plan, t, origin)
			cam.Focus = CFrame.new(origin)
			cam.FieldOfView = (state.fov or 70) - 12 * math.clamp(t / plan.seconds, 0, 1)
		end
	end
	if mine then
		-- after CameraBounds (Camera + 1), which pulls toward Focus
		RunService:BindToRenderStep("BS_BulletTime", Enum.RenderPriority.Camera.Value + 5, step)
		state.bound = true
	else
		state.conn = RunService.Heartbeat:Connect(step)
	end
	-- whatever happens to the render step, it is over a second after it should be
	task.delay(plan.seconds + 1, function() finishBulletTime(state) end)
end

task.spawn(function()
	local ev = Remotes.get("BodiesEvent")
	ev.OnClientEvent:Connect(function(p)
		if typeof(p) ~= "table" then return end
		if p.kind == "bulletTime" then
			local ok, err = pcall(bulletTime, p)
			if not ok then
				warn("[Bodies] bullet time failed: " .. tostring(err))
				if current then finishBulletTime(current) end
			end
		end
	end)
end)

-- ── RAGDOLL / THE CRAWL on your own body ──────────────────────────────
local function hookCharacter(char: Model)
	local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
	if not hum then return end
	local h = hum :: Humanoid
	local function syncRagdoll()
		if char:GetAttribute("BSRagdoll") == true then
			h:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)
			h:SetStateEnabled(Enum.HumanoidStateType.Seated, false)   -- or a seat takes the body back
			h:ChangeState(Enum.HumanoidStateType.Physics)
		else
			h:SetStateEnabled(Enum.HumanoidStateType.GettingUp, true)
			h:SetStateEnabled(Enum.HumanoidStateType.Seated, true)
			if h:GetState() == Enum.HumanoidStateType.Physics then
				h:ChangeState(Enum.HumanoidStateType.GettingUp)
			end
		end
	end
	char:GetAttributeChangedSignal("BSRagdoll"):Connect(syncRagdoll)
	if char:GetAttribute("BSRagdoll") ~= nil then syncRagdoll() end

	char:GetAttributeChangedSignal("BSCarried"):Connect(function()
		h.PlatformStand = char:GetAttribute("BSCarried") == true
	end)

	local function hidePrompt(d: Instance)
		if d:IsA("ProximityPrompt") and d.Name == "BS_CarryPrompt" then
			d.Enabled = false   -- you cannot pick yourself up
		end
	end
	for _, d in ipairs(char:GetDescendants()) do hidePrompt(d) end
	char.DescendantAdded:Connect(hidePrompt)
end

player.CharacterAdded:Connect(hookCharacter)
if player.Character then task.spawn(hookCharacter, player.Character) end
