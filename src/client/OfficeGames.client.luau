--!strict
--[[
	OfficeGames (client, 2026-10-15) — the client half of THE JELLY, THE
	SHAKE and THE BRIEFCASE (Services/OfficeGames; THE CORNER is drawn by
	WallDisplays + UI/Screensaver). docs/OFFICE_GAMES_2026-10-15.md.

	  PROMPTS   the server builds them (tag BS_OfficePrompt) and says who may
	            see each one: BSOn (on at all), BSOnlyFor (only that
	            Player.Name: PUT IT DOWN), BSNotFor (everyone but: TAKE IT),
	            BSNeedAttr (a LocalPlayer attribute that must be true:
	            BSHoldingJelly for PUT THE PHONE IN IT). The server checks
	            every trigger again; this is only who SEES the prompt.
	  THE JELLY a jellied phone's own prompt (Interact.client's BS_Prompt,
	            SLAM / ANSWER) is hidden, so DIG IT OUT is the only way in.
	            While the phone rings the jelly wobbles on every ring:
	            Size x (1.06, 0.92, 1.06) out, back with a Back ease, bottom
	            kept on the desk. Local only; no server tween.
	  THE SHAKE a machine lying on its front (BSVendDown) has no BROWSE.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Defs = require(Shared:WaitForChild("InteractDefs"))
local PlaceRole = require(Shared:WaitForChild("PlaceRole"))

-- OFFICE GAMES (2026-10-15): Studio is the MENU place that runs the day
-- locally, so `isGame()` alone switched all of this off in every playtest
-- (no wobble, the phone's ANSWER over DIG IT OUT, every hot-potato prompt to
-- everyone). Only a menu that really teleports away never hosts a day.
PlaceRole.waitForFloor() -- PRELIVE (2026-10-22): the shared gate; also wakes for a live MENU's local run

local player = Players.LocalPlayer
local TAG = "BS_OfficePrompt"
local FOLDER = "BrokeStreet_OfficeGames"

local function OG(): any
	return (Config :: any).OFFICE_GAMES or {}
end

-- ── who sees which prompt ─────────────────────────────────────────────
local function wanted(p: ProximityPrompt): boolean
	if p:GetAttribute("BSOn") ~= true then return false end
	local only = p:GetAttribute("BSOnlyFor")
	if typeof(only) == "string" and only ~= "" and only ~= player.Name then return false end
	local notFor = p:GetAttribute("BSNotFor")
	if typeof(notFor) == "string" and notFor == player.Name then return false end
	local need = p:GetAttribute("BSNeedAttr")
	if typeof(need) == "string" and need ~= "" and player:GetAttribute(need) ~= true then return false end
	return true
end

local gated: { [ProximityPrompt]: boolean } = {}

local function apply(p: ProximityPrompt)
	if not p.Parent then return end
	local w = wanted(p)
	if p.Enabled ~= w then p.Enabled = w end
end

local function watchPrompt(inst: Instance)
	if not inst:IsA("ProximityPrompt") or gated[inst] then return end
	local p = inst :: ProximityPrompt
	gated[p] = true
	p.AttributeChanged:Connect(function() apply(p) end)
	-- the server writes Enabled with BSOn; the gate is re-applied on top
	p:GetPropertyChangedSignal("Enabled"):Connect(function() apply(p) end)
	p.AncestryChanged:Connect(function()
		if not p:IsDescendantOf(game) then gated[p] = nil end
	end)
	apply(p)
end

for _, p in ipairs(CollectionService:GetTagged(TAG)) do watchPrompt(p) end
CollectionService:GetInstanceAddedSignal(TAG):Connect(watchPrompt)

player.AttributeChanged:Connect(function()
	for p in pairs(gated) do apply(p) end
end)

-- ── THE JELLY ─────────────────────────────────────────────────────────
type Jelly = { part: BasePart, phone: Instance?, size: Vector3, cf: CFrame, wobbling: boolean }
local jellies: { [BasePart]: Jelly } = {}

local function phonePrompt(phone: Instance?): ProximityPrompt?
	if not phone then return nil end
	local p = phone:FindFirstChild("BS_Prompt", true)
	return if p and p:IsA("ProximityPrompt") then p else nil
end

local function wobbleOnce(j: Jelly)
	local W = OG().JELLY and OG().JELLY.WOBBLE or {}
	local sx = tonumber(W[1]) or 1.06
	local sy = tonumber(W[2]) or 0.92
	local tOut = tonumber(W[3]) or 0.09
	local tBack = tonumber(W[4]) or 0.14
	local part = j.part
	if not part.Parent then return end
	local big = Vector3.new(j.size.X * sx, j.size.Y * sy, j.size.Z * sx)
	-- the bottom stays on the desk
	local lower = j.cf * CFrame.new(0, (big.Y - j.size.Y) / 2, 0)
	local out = TweenService:Create(part, TweenInfo.new(tOut, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = big, CFrame = lower })
	out:Play()
	out.Completed:Wait()
	if not part.Parent then return end
	TweenService:Create(part, TweenInfo.new(tBack, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Size = j.size, CFrame = j.cf }):Play()
end

-- ring-ring, pause: the same cadence Interactables plays the ring at
local function wobble(j: Jelly)
	if j.wobbling then return end
	j.wobbling = true
	task.spawn(function()
		local calls = (Config :: any).DESK_CALLS or {}
		local times = math.max(1, tonumber(calls.RINGS_PER_CYCLE) or 2)
		local pause = tonumber(calls.RING_PAUSE) or 1.6
		while j.part.Parent and j.phone and j.phone:GetAttribute("BSRinging") == true do
			for _ = 1, times do
				if not (j.part.Parent and j.phone:GetAttribute("BSRinging") == true) then break end
				wobbleOnce(j)
				task.wait(0.9)
			end
			task.wait(pause)
		end
		j.wobbling = false
	end)
end

local function addJelly(inst: Instance)
	if not inst:IsA("BasePart") or inst.Name ~= "JLY_Jelly" or jellies[inst] then return end
	local link = inst:WaitForChild("BS_JellyPhone", 5)
	local phone = if link and link:IsA("ObjectValue") then link.Value else nil
	local j: Jelly = { part = inst, phone = phone, size = inst.Size, cf = inst.CFrame, wobbling = false }
	jellies[inst] = j
	if phone then
		phone:GetAttributeChangedSignal("BSRinging"):Connect(function()
			if phone:GetAttribute("BSRinging") == true and jellies[inst] then wobble(j) end
		end)
		if phone:GetAttribute("BSRinging") == true then wobble(j) end
	end
	inst.AncestryChanged:Connect(function()
		if inst:IsDescendantOf(Workspace) then return end
		jellies[inst] = nil
		local p = phonePrompt(phone)
		if p and phone and phone:GetAttribute("BSJellied") ~= true then p.Enabled = true end
	end)
end

task.spawn(function()
	local folder = Workspace:WaitForChild(FOLDER, math.huge)
	if not folder then return end
	for _, c in ipairs(folder:GetChildren()) do task.spawn(addJelly, c) end
	folder.ChildAdded:Connect(function(c) task.spawn(addJelly, c) end)
end)

-- ── the steady checks: the phone's own prompt, the machine's BROWSE ──
local vendDown: { [Instance]: boolean } = {}

local function vendPrompt(inst: Instance): ProximityPrompt?
	local p = inst:FindFirstChild("BS_VendPrompt", true)
	return if p and p:IsA("ProximityPrompt") then p else nil
end

local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 0.25 then return end
	acc = 0
	-- a jellied phone: only DIG IT OUT
	for _, j in pairs(jellies) do
		local p = phonePrompt(j.phone)
		if p and p.Enabled then p.Enabled = false end
	end
	-- a machine on its front: no BROWSE (and BROWSE back when it is stood up)
	for _, inst in ipairs(CollectionService:GetTagged(Defs.TAG)) do
		if inst:GetAttribute(Defs.ATTR_KIND) == Defs.ID.VENDING then
			local down = inst:GetAttribute("BSVendDown") == true
			local p = vendPrompt(inst)
			if p then
				if down and p.Enabled then p.Enabled = false end
				if not down and vendDown[inst] then p.Enabled = true end
			end
			vendDown[inst] = down
		end
	end
end)
