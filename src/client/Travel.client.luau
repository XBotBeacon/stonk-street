--!strict
--[[
	Travel — the GAME place's side of the lift.

	MenuController owns every screen in the MENU role and is dormant here, so
	the moment the floor sends you home (Party:returnToMenu fires LaunchRun
	with mode = "return") somebody still has to put a sentence on screen.
	Otherwise the last thing a player sees of a run is a frozen office for the
	two or three seconds a teleport takes, which reads as a crash.

	The same card is handed to TeleportService:SetTeleportGui, so it carries
	on through the teleport itself instead of flashing back to the office.

	Nothing here decides anything. The server sends people home; this only
	says so.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local PlaceRole = require(Shared.PlaceRole)

if not PlaceRole.isGame() then
	return
end

local Theme = require(script.Parent:WaitForChild("UI"):WaitForChild("Theme"))
local C = Theme.C

local player = Players.LocalPlayer
local LaunchRun = Remotes.get("LaunchRun")

-- Sized in real pixels on purpose: two lines of type on a full-screen card
-- need no canvas, and 30 / 18 px clears the 14px floor at any window size.
local function buildCard(sub: string): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "BS_Travel"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 1000

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = C.BG
	bg.BorderSizePixel = 0
	bg.Parent = gui

	local rule = Instance.new("Frame")
	rule.AnchorPoint = Vector2.new(0.5, 0.5)
	rule.Position = UDim2.new(0.5, 0, 0.5, -34)
	rule.Size = UDim2.fromOffset(56, 3)
	rule.BackgroundColor3 = C.ACCENT or C.GOLD_DEEP
	rule.BorderSizePixel = 0
	rule.Parent = bg

	local head = Instance.new("TextLabel")
	head.AnchorPoint = Vector2.new(0.5, 0.5)
	head.Position = UDim2.new(0.5, 0, 0.5, 0)
	head.Size = UDim2.new(1, -32, 0, 40)
	head.BackgroundTransparency = 1
	head.TextWrapped = true
	head.TextSize = 30
	head.TextColor3 = C.INK
	head.Text = "BACK TO THE LOBBY"
	Theme.setFace(head, "BOLD")
	head.Parent = bg

	local line = Instance.new("TextLabel")
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.Position = UDim2.new(0.5, 0, 0.5, 36)
	line.Size = UDim2.new(1, -32, 0, 24)
	line.BackgroundTransparency = 1
	line.TextWrapped = true
	line.TextSize = 18
	line.TextColor3 = C.INK
	line.Text = sub
	Theme.setFace(line, "BODY")
	line.Parent = bg

	return gui
end

LaunchRun.OnClientEvent:Connect(function(payload)
	if typeof(payload) ~= "table" or payload.mode ~= "return" then return end
	-- LOBBY SURVIVES A RUN (2026-10-12): the party goes home as a lobby
	-- (Party:returnToMenu sets `lobby`), so say the crew is coming along
	local sub = if payload.reason == "stray"
		then "Runs start in the lobby. The lift is on its way."
		elseif payload.lobby == true then "The floor is closed. Your crew rides back with you."
		else "The floor is closed. The lift is on its way."
	-- FAULT HUNT 2026-10-11: a failed save handoff re-sends "return" every
	-- 10 s (Party:_handoffFailed); each used to stack one more full-screen
	-- card. Keep exactly one.
	local pg = player:WaitForChild("PlayerGui")
	local old = pg:FindFirstChild("BS_Travel")
	if old then old:Destroy() end
	local gui = buildCard(sub)
	gui.Parent = pg
	pcall(function()
		TeleportService:SetTeleportGui(buildCard(sub))
	end)
	-- Studio cannot teleport, so no lift ever comes; do not leave a tester
	-- staring at a card that will never go away.
	if game:GetService("RunService"):IsStudio() then
		task.delay(6, function()
			gui:Destroy()
		end)
	end
end)
