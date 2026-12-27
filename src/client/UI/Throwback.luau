--!strict
--[[
	Throwback — the office TV cuts to WHAT I LOOKED LIKE WHEN (EVENTS BATCH,
	2026-10-02; the month's "What I Looked Like When" format).

	The server (SetPiecesMemes:throwback) picks a player, usually whoever had
	the worst single close today, and sends their UserId, display name and a
	caption built from that close ("I went 25x long on BTC and lost $4,200.").
	Every TV in the room cuts, together, to:

	  * a white photo card on the left with the player's avatar headshot in it
	    (a rbxthumb:// URL, no web call from here)
	  * WHAT I LOOKED LIKE WHEN, gold, over the caption, white
	  * the display name under the photo, like a tag

	Like Broadcast, it is an overlay on the TV that already exists (the owner:
	reuse the real screens), above the podium cut-away, and it cuts back on
	its own after `hold`. The bell's clearFx hides it.

	USED BY WallDisplays AS:
	    local tb = Throwback.new(bgFrame)
	    tb:show({ userId = ..., display = ..., caption = ..., hold = 11 })
	    tb:hide()
	    tb:step()            -- from the existing Heartbeat; times it out
]]

local TweenService = game:GetService("TweenService")

local Throwback = {}
Throwback.__index = Throwback

local NAVY_DEEP = Color3.fromRGB(10, 18, 36)
local NAVY_BAR = Color3.fromRGB(16, 28, 50)
local GOLD = Color3.fromRGB(245, 179, 1)
local WHITE = Color3.fromRGB(245, 245, 242)
local PAPER = Color3.fromRGB(250, 248, 240)
local INK = Color3.fromRGB(22, 24, 30)

local CUT = 0.18

-- TextWrapped first, then TextScaled (the pair is coupled; HANDOFF §2).
local function text(parent: Instance, pos: UDim2, size: UDim2, font: Enum.Font, colour: Color3, wrap: boolean): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Position, t.Size = pos, size
	t.Font, t.TextColor3 = font, colour
	t.TextWrapped = wrap
	t.TextScaled = true
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextYAlignment = Enum.TextYAlignment.Center
	t.Text = ""
	t.ZIndex = 32
	t.Parent = parent
	-- the room's TVs stroke their text so it reads from a desk
	local s = Instance.new("UIStroke")
	s.Color = Color3.new(0, 0, 0)
	s.Transparency = 0.55
	s.Thickness = 1
	s.Parent = t
	return t
end

function Throwback.new(bg: Frame)
	local self = setmetatable({}, Throwback)
	local root = Instance.new("Frame")
	root.Name = "Throwback"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundColor3 = NAVY_DEEP
	root.BorderSizePixel = 0
	root.ClipsDescendants = true
	root.Visible = false
	root.ZIndex = 30
	root.Parent = bg
	self.root = root

	-- the photo card, tilted a little, like it was pinned up
	local card = Instance.new("Frame")
	card.Name = "Photo"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.21, 0.47)
	card.Size = UDim2.fromScale(0.30, 0.74)
	card.Rotation = -4
	card.BackgroundColor3 = PAPER
	card.BorderSizePixel = 0
	card.ZIndex = 31
	card.Parent = root
	local img = Instance.new("ImageLabel")
	img.Name = "Headshot"
	img.Position = UDim2.fromScale(0.07, 0.06)
	img.Size = UDim2.fromScale(0.86, 0.66)
	img.BackgroundColor3 = Color3.fromRGB(196, 206, 222)
	img.BorderSizePixel = 0
	img.ScaleType = Enum.ScaleType.Crop
	img.ZIndex = 32
	img.Parent = card
	self.img = img
	local tag = text(card, UDim2.fromScale(0.07, 0.76), UDim2.fromScale(0.86, 0.17), Enum.Font.GothamBlack, INK, false)
	tag.TextXAlignment = Enum.TextXAlignment.Center
	local tagStroke = tag:FindFirstChildOfClass("UIStroke")
	if tagStroke then tagStroke:Destroy() end
	self.tag = tag

	-- the words, on the right
	local head = text(root, UDim2.fromScale(0.41, 0.10), UDim2.fromScale(0.55, 0.20), Enum.Font.GothamBlack, GOLD, false)
	head.Text = "WHAT I LOOKED LIKE WHEN"
	self.head = head
	local rule = Instance.new("Frame")
	rule.BorderSizePixel = 0
	rule.BackgroundColor3 = GOLD
	rule.Position = UDim2.fromScale(0.41, 0.33)
	rule.Size = UDim2.fromScale(0.52, 0.012)
	rule.ZIndex = 31
	rule.Parent = root
	local cap = text(root, UDim2.fromScale(0.41, 0.38), UDim2.fromScale(0.55, 0.40), Enum.Font.GothamBold, WHITE, true)
	cap.TextYAlignment = Enum.TextYAlignment.Top
	self.caption = cap

	local lower = Instance.new("Frame")
	lower.BorderSizePixel = 0
	lower.BackgroundColor3 = NAVY_BAR
	-- 0.14 tall and a short line (2026-10-03): the old 0.10 bar with FROM THE
	-- FIRM'S LEDGER, TODAY measured 13 px on the 232 px canvas, about 9 px on
	-- screen from the nearest desk (28 studs, FOV 55, 841 tall).
	lower.Position = UDim2.fromScale(0.41, 0.83)
	lower.Size = UDim2.fromScale(0.55, 0.14)
	lower.ZIndex = 31
	lower.Parent = root
	local foot = text(lower, UDim2.fromScale(0.04, 0.1), UDim2.fromScale(0.92, 0.8), Enum.Font.GothamBold, WHITE, false)
	foot.Text = "TODAY'S LEDGER"
	self.foot = foot

	-- GRR MONDAYS (P1, 2026-10-04: WHITE-OUT, not cyan ink): the same card,
	-- the headshot clean, with a light white-out splat overlay: a few small
	-- splats and flecks at the edges of the photo, clipped to it, never over
	-- the face. (Was: a cyan wash and four huge cyan blobs over the face.)
	img.ClipsDescendants = true
	local toner = Instance.new("Frame")
	toner.Name = "Toner"
	toner.Size = UDim2.fromScale(1, 1)
	toner.BackgroundTransparency = 1
	toner.BorderSizePixel = 0
	toner.ZIndex = 33
	toner.Visible = false
	toner.Parent = img
	local SPLATS = {
		{ -0.05, -0.04, 0.2 }, { 0.87, 0.04, 0.12 }, { 0.88, 0.74, 0.17 },
		{ -0.04, 0.82, 0.13 }, { 0.42, 0.95, 0.1 },
		{ 0.2, 0.08, 0.035 }, { 0.8, 0.24, 0.035 }, { 0.07, 0.5, 0.035 },
		{ 0.9, 0.55, 0.035 }, { 0.68, 0.9, 0.035 }, { 0.26, 0.88, 0.035 },
	}
	for i, sp in ipairs(SPLATS) do
		local blot = Instance.new("Frame")
		blot.Name = if sp[3] > 0.05 then "Splat" .. i else "Fleck" .. i
		blot.Position = UDim2.fromScale(sp[1], sp[2])
		blot.Size = UDim2.fromScale(sp[3], sp[3])
		blot.BackgroundColor3 = Color3.fromRGB(252, 251, 246)
		blot.BackgroundTransparency = 0
		blot.BorderSizePixel = 0
		blot.ZIndex = 34
		blot.Parent = toner
		local ar = Instance.new("UIAspectRatioConstraint")
		ar.AspectRatio = 1
		ar.Parent = blot
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = blot
		local st = Instance.new("UIStroke")
		st.Color = Color3.fromRGB(214, 212, 204)
		st.Thickness = 1
		st.Parent = blot
	end
	self.toner = toner
	self.endsAt = 0
	return self
end

function Throwback:show(p: any)
	if typeof(p) ~= "table" then return end
	local uid = math.floor(tonumber(p.userId) or 0)
	self.img.Image = if uid > 0 then ("rbxthumb://type=AvatarHeadShot&id=%d&w=420&h=420"):format(uid) else ""
	self.tag.Text = "@" .. tostring(p.display or "")
	self.caption.Text = if type(p.caption) == "string" then p.caption else ""
	-- OCT3 LANE C1: a packet may name its own heading / footer and ask for
	-- the white-out splats (GRR MONDAYS); without them it is the throwback card
	self.head.Text = if type(p.head) == "string" then p.head else "WHAT I LOOKED LIKE WHEN"
	self.foot.Text = if type(p.foot) == "string" then p.foot else "TODAY'S LEDGER"
	self.toner.Visible = p.toner == true
	self.img.ImageColor3 = Color3.new(1, 1, 1)   -- the face is never tinted (P1)
	self.endsAt = os.clock() + math.clamp(tonumber(p.hold) or 11, 2, 30)
	if not self.root.Visible then
		self.root.Visible = true
		self.root.BackgroundTransparency = 1
		TweenService:Create(self.root, TweenInfo.new(CUT), { BackgroundTransparency = 0 }):Play()
	end
end

function Throwback:hide()
	self.endsAt = 0
	self.root.Visible = false
end

function Throwback:isOn(): boolean
	return self.root.Visible
end

function Throwback:step()
	if self.endsAt > 0 and os.clock() >= self.endsAt then
		self:hide()
	end
end

return Throwback
