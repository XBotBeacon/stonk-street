--!strict
--[[
	StuntsFlex (client) — OCT3 LANE D1. THE SNAP's lightning: the server sends
	StuntEvent { kind = "flexFlash", thunder = id } with every bolt; this
	flickers the room bright twice (a ColorCorrection of its own, so the
	storm wash on BS_PartyLights is untouched) and plays the thunder if the
	owner has given an id (0 plays nothing). Every value it sets is its own
	effect's, so removing it puts the room back exactly.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local Event = remotes:WaitForChild("StuntEvent") :: RemoteEvent

local token = 0

local function flash(thunder: number?, volume: number?)
	token += 1
	local mine = token
	local cc = Lighting:FindFirstChild("BS_FlexFlash") :: ColorCorrectionEffect?
	if not cc then
		local made = Instance.new("ColorCorrectionEffect")
		made.Name = "BS_FlexFlash"
		made.Brightness = 0
		made.Parent = Lighting
		cc = made
	end
	local c = cc :: ColorCorrectionEffect
	task.spawn(function()
		for _, step in ipairs({ { 0.42, 0.05 }, { 0, 0.06 }, { 0.28, 0.05 }, { 0, 0 } }) do
			if token ~= mine or not c.Parent then return end
			c.Brightness = step[1]
			if step[2] > 0 then task.wait(step[2]) end
		end
		if token == mine and c.Parent then c:Destroy() end
	end)
	if thunder and thunder > 0 then
		local s = Instance.new("Sound")
		s.SoundId = "rbxassetid://" .. math.floor(thunder)
		s.Volume = volume or 0.6 -- SOUNDS (2026-10-18): Config SNAP.THUNDER_VOLUME
		s.Parent = SoundService
		s:Play()
		s.Ended:Connect(function() s:Destroy() end)
		task.delay(12, function() if s.Parent then s:Destroy() end end)
	end
end

Event.OnClientEvent:Connect(function(p)
	if typeof(p) ~= "table" then return end
	if p.kind == "flexFlash" then
		flash(tonumber(p.thunder), tonumber(p.thunderVolume))
	elseif p.kind == "clear" then
		token += 1
		local cc = Lighting:FindFirstChild("BS_FlexFlash")
		if cc then cc:Destroy() end
	end
end)

--[[
	OCT6 F3a (the owner's playtest, image 11): THE PUMP's board says whose
	stock it is ("BEACON'S STOCK · BACKED BY BICEPS"). On the owner's own
	screen that line reads "YOUR STOCK · $BEACON" instead: the server puts
	PMP_Owner (Player.Name) and PMP_Yours (the text) on the label; this
	swaps the text locally. Nothing else changes; the bell destroys the board.
]]
local Players = game:GetService("Players")
local me = Players.LocalPlayer

local function claim(label: Instance)
	if not label:IsA("TextLabel") then return end
	if label:GetAttribute("PMP_Owner") ~= me.Name then return end
	local yours = label:GetAttribute("PMP_Yours")
	if typeof(yours) == "string" and yours ~= "" then label.Text = yours end
end

local function watchPump(m: Instance)
	if not (m:IsA("Model") and m.Name == "STN_Pump_" .. me.Name) then return end
	for _, d in ipairs(m:GetDescendants()) do
		if d.Name == "Owner" then claim(d) end
	end
	m.DescendantAdded:Connect(function(d)
		if d.Name == "Owner" then
			-- the attributes replicate with the label; one frame for safety
			task.defer(claim, d)
		end
	end)
end

task.spawn(function()
	local folder = workspace:WaitForChild("BrokeStreet_Stunts", math.huge)
	if not folder then return end
	for _, c in ipairs(folder:GetChildren()) do watchPump(c) end
	folder.ChildAdded:Connect(watchPump)
end)
