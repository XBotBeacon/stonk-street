--!strict
--[[
	InputPolish (client) — S4, 2026-10-05 (LAUNCH_AUDIT P1-8). Two quiet,
	world-wide jobs that no single screen owns:

	1. PROMPTS ON A PAD. A ProximityPrompt's GamepadKeyCode defaults to
	   ButtonX whatever its keyboard key is. Two prompts on one desk, one on E
	   and one on F, would then both be X, and with OnePerButton only one ever
	   shows. Every prompt moved off E is moved off X: F (or any other key)
	   -> ButtonY. Interact.client and Purchases.client already do this for
	   theirs; this catches the server-made ones and anything authored in the
	   place. Local only — the prompt's input is read on this client anyway.

	2. LOW EFFECTS (UI/Quality says when). Visual cuts, all local, all undone
	   when it goes off again:
	     ParticleEmitter   Rate x Quality.PARTICLE_RATE
	     Point/Spot/SurfaceLight   Shadows off
	     Beam "Laser<n>"   every even-numbered beam hidden (the light show
	                       keeps its shape at half the beams)
	     crowd extras      NPC models with NpcRole in Quality.CROWD_ROLES and a
	                       name ending _2, _3 … go invisible
	                       (LocalTransparencyModifier); the first of each stays
	   Never touched: anything with collision, prompts, tools, a player's own
	   character, GUIs. The server re-setting a property (a laser show turning
	   its beams on) is caught and re-cut.
]]

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local UI = script.Parent:WaitForChild("UI")
local Quality = require(UI:WaitForChild("Quality"))

-- ─────────────────────────────────────────────────────────────────────
-- 1. prompts
-- ─────────────────────────────────────────────────────────────────────
local function fixPrompt(p: ProximityPrompt)
	local function apply()
		if p.KeyboardKeyCode ~= Enum.KeyCode.E and p.GamepadKeyCode == Enum.KeyCode.ButtonX then
			p.GamepadKeyCode = Enum.KeyCode.ButtonY
		end
	end
	apply()
	p:GetPropertyChangedSignal("KeyboardKeyCode"):Connect(apply)
end

-- ─────────────────────────────────────────────────────────────────────
-- 2. low effects
-- ─────────────────────────────────────────────────────────────────────
local origRate: { [ParticleEmitter]: number } = setmetatable({}, { __mode = "k" }) :: any
local origShadow: { [Light]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local cutBeams: { [Beam]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local hiddenCrowd: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local writing = false -- our own writes must not be mistaken for the server's

local function isPlayerChar(inst: Instance): boolean
	for _, plr in ipairs(Players:GetPlayers()) do
		local ch = plr.Character
		if ch and inst:IsDescendantOf(ch) then return true end
	end
	return false
end

local function cutEmitter(e: ParticleEmitter)
	if origRate[e] == nil then
		origRate[e] = e.Rate
		e:GetPropertyChangedSignal("Rate"):Connect(function()
			if writing then return end
			origRate[e] = e.Rate
			if Quality.isLow() then
				writing = true
				e.Rate = e.Rate * Quality.PARTICLE_RATE
				writing = false
			end
		end)
	end
	writing = true
	e.Rate = (origRate[e] or e.Rate) * (if Quality.isLow() then Quality.PARTICLE_RATE else 1)
	writing = false
end

local function cutLight(l: Light)
	if origShadow[l] == nil then
		origShadow[l] = l.Shadows
		l:GetPropertyChangedSignal("Shadows"):Connect(function()
			if writing then return end
			origShadow[l] = l.Shadows
			if Quality.isLow() and l.Shadows then
				writing = true
				l.Shadows = false
				writing = false
			end
		end)
	end
	writing = true
	l.Shadows = if Quality.isLow() then false else (origShadow[l] == true)
	writing = false
end

local function laserIndex(b: Beam): number?
	local n = string.match(b.Name, "^Laser(%d+)$")
	return n and tonumber(n) or nil
end

local function cutBeam(b: Beam)
	local i = laserIndex(b)
	if not i or i % 2 ~= 0 then return end
	if cutBeams[b] == nil then
		cutBeams[b] = b.Enabled
		b:GetPropertyChangedSignal("Enabled"):Connect(function()
			if writing then return end
			cutBeams[b] = b.Enabled
			if Quality.isLow() and b.Enabled then
				writing = true
				b.Enabled = false
				writing = false
			end
		end)
	end
	writing = true
	b.Enabled = if Quality.isLow() then false else (cutBeams[b] == true)
	writing = false
end

local function isCrowdExtra(m: Model): boolean
	local role = m:GetAttribute("NpcRole")
	if typeof(role) ~= "string" or not Quality.CROWD_ROLES[role] then return false end
	local n = tonumber(string.match(m.Name, "_(%d+)$"))
	return n ~= nil and n >= 2
end

local function setCrowd(m: Model, hide: boolean)
	local v = if hide then 1 else 0
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") or d:IsA("Decal") then
			(d :: any).LocalTransparencyModifier = v
		end
	end
	if hide then hiddenCrowd[m] = true else hiddenCrowd[m] = nil end
end

local function consider(d: Instance)
	if d:IsA("ProximityPrompt") then
		fixPrompt(d)
		return
	end
	if d:IsA("ParticleEmitter") then
		if Quality.isLow() or origRate[d] ~= nil then cutEmitter(d) end
	elseif d:IsA("PointLight") or d:IsA("SpotLight") or d:IsA("SurfaceLight") then
		if isPlayerChar(d) then return end
		if Quality.isLow() or origShadow[d :: Light] ~= nil then cutLight(d :: Light) end
	elseif d:IsA("Beam") then
		if Quality.isLow() or cutBeams[d] ~= nil then cutBeam(d) end
	elseif d:IsA("Model") and d:GetAttribute("NpcFactory") == true then
		if Quality.isLow() and isCrowdExtra(d) then
			-- the rig may still be filling in; once more when it settles
			setCrowd(d, true)
			task.delay(2, function()
				if Quality.isLow() and d.Parent then setCrowd(d, true) end
			end)
		end
	end
end

local function sweep()
	for _, d in ipairs(Workspace:GetDescendants()) do
		consider(d)
	end
	if not Quality.isLow() then
		for m in pairs(hiddenCrowd) do
			if m.Parent then setCrowd(m, false) end
		end
		table.clear(hiddenCrowd)
	end
end

Workspace.DescendantAdded:Connect(function(d)
	consider(d)
	-- a crowd extra's parts arriving after the model: hide them too
	if Quality.isLow() and (d:IsA("BasePart") or d:IsA("Decal")) then
		local m = d:FindFirstAncestorOfClass("Model")
		if m and hiddenCrowd[m] then (d :: any).LocalTransparencyModifier = 1 end
	end
end)
Quality.onChanged(function()
	sweep()
end)
sweep()

