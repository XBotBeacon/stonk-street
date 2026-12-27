--!strict
--[[
	Screensaver (OFFICE GAMES, 2026-10-15) — THE CORNER on the office TVs.

	The server (Services/OfficeGames:corner) has already decided whether it
	hits, planned the path (shared/Screensaver) and sent it with the server
	time it started. Every TV draws the same path in Scale, so late joiners
	and every screen agree: a black screen, the STONK STREET wordmark
	bouncing, a new colour on each wall. On a hit: three short white
	flashes in the corner, then it holds for HOLD s and cuts back. A miss
	runs to the end and cuts back. The bell's clearFx hides it.

	Like Throwback, an overlay on the TV that already exists (the owner:
	reuse the real screens), above the podium and the throwback card.

	USED BY WallDisplays AS:
	    local ss = Screensaver.new(bgFrame)
	    ss:show(packet)   -- SetPiece { kind = "screensaver", t0, plan, ... }
	    ss:hide()
	    ss:step()         -- from the existing Heartbeat
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Path = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Screensaver"))
local Theme = require(script.Parent:WaitForChild("Theme"))

local Screensaver = {}
Screensaver.__index = Screensaver

local BLACK = Color3.fromRGB(4, 5, 8)
local WHITE = Color3.fromRGB(245, 245, 242)
local FLASHES = 3
local FLASH = 0.12
local HOLD = 1.5

function Screensaver.new(bg: Frame)
	local self = setmetatable({}, Screensaver)
	local root = Instance.new("Frame")
	root.Name = "Screensaver"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundColor3 = BLACK
	root.BorderSizePixel = 0
	root.ClipsDescendants = true
	root.Visible = false
	root.ZIndex = 40
	root.Parent = bg
	self.root = root

	local logo = Instance.new("TextLabel")
	logo.Name = "Wordmark"
	logo.BackgroundTransparency = 1
	logo.Size = UDim2.fromScale(0.26, 0.12)
	logo.TextScaled = true
	logo.TextColor3 = WHITE
	logo.Text = "STONK STREET"
	logo.ZIndex = 41
	pcall(function() logo.FontFace = Theme.FACE.TONE_X or Theme.FACE.BLACK end)
	logo.Parent = root
	self.logo = logo

	local flash = Instance.new("Frame")
	flash.Name = "Flash"
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = WHITE
	flash.BackgroundTransparency = 1
	flash.BorderSizePixel = 0
	flash.ZIndex = 42
	flash.Parent = root
	self.flash = flash

	self.plan = nil :: any
	self.t0 = 0
	self.colours = { WHITE }
	self.endsAt = 0
	return self
end

function Screensaver:show(p: any)
	if typeof(p) ~= "table" or typeof(p.plan) ~= "table" then return end
	self.plan = p.plan
	self.t0 = tonumber(p.t0) or Workspace:GetServerTimeNow()
	local cols = {}
	if typeof(p.colours) == "table" then
		for _, c in ipairs(p.colours) do
			if typeof(c) == "Color3" then table.insert(cols, c) end
		end
	end
	self.colours = if #cols > 0 then cols else { WHITE }
	self.logo.Size = UDim2.fromScale(tonumber(p.lw) or 0.26, tonumber(p.lh) or 0.12)
	self.logo.Text = if type(p.text) == "string" then p.text else "STONK STREET"
	local plan = self.plan
	local secs = tonumber(p.seconds) or tonumber(plan.seconds) or 24
	-- a hit ends after its flashes and the hold; a miss runs the whole window
	self.endsAt = if plan.hit then (tonumber(plan.hitAt) or secs) + FLASHES * FLASH * 2 + HOLD else secs
	self.root.Visible = true
	self:step()
end

function Screensaver:hide()
	self.plan = nil
	self.root.Visible = false
	self.flash.BackgroundTransparency = 1
end

function Screensaver:isOn(): boolean
	return self.root.Visible
end

function Screensaver:step()
	local plan = self.plan
	if not plan then return end
	local t = Workspace:GetServerTimeNow() - self.t0
	if t >= self.endsAt then
		self:hide()
		return
	end
	local ok, x, y, bounces = pcall(Path.at, plan, t)
	if not ok then
		self:hide()
		return
	end
	self.logo.Position = UDim2.fromScale(x, y)
	local cols = self.colours
	self.logo.TextColor3 = cols[(bounces % #cols) + 1]
	-- the hit: three short white flashes
	if plan.hit and t >= plan.hitAt then
		local k = (t - plan.hitAt) / FLASH
		local on = k < FLASHES * 2 and math.floor(k) % 2 == 0
		self.flash.BackgroundTransparency = if on then 0.15 else 1
	else
		self.flash.BackgroundTransparency = 1
	end
end

return Screensaver
