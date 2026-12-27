--!strict
--[[
	Vera — OCT3 LANE B. IT'S ME, IT'S VERA: the trading assistant the firm
	installed in the corner of every terminal. An ORIGINAL character: a
	smiley yellow face, deadpan, and then not quite right.

	She lives INSIDE the real terminal (UI/Terminal's scrim), sitting on the
	shell's bottom-left corner the way a desktop assistant does, so she opens
	and closes with it and is never a second, look-alike screen. Her bubble is
	the kit's card: navy, a gold hairline, white text, gold FOLLOW.

	Moods (the server picks; Services/Mechanics):
	    ok      the face as installed
	    worse   the same face; the advice is the problem
	    wrong   the eyes go long and black, the smile goes too wide, the
	            yellow sours, she tilts, and she says her name. PG-13: it is
	            the stare and the grin, nothing else.
	A glitch is a short shudder of the whole face.

	Sized in SCALE; nothing under 14 px at 1393x841 (measured in the Client
	datamodel, see ISSUES.md).
]]

local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Theme)
local InputHints = require(script.Parent.InputHints) -- S4: touch pads

local C = Theme.C

local YELLOW = Color3.fromRGB(255, 214, 10)
local YELLOW_SOUR = Color3.fromRGB(214, 196, 52)
local FACE_INK = Color3.fromRGB(10, 18, 34)

local Vera = {}
Vera.__index = Vera

local function frame(parent: Instance, name: string, size: UDim2, pos: UDim2, colour: Color3?, z: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Size = size
	f.Position = pos
	f.BorderSizePixel = 0
	f.BackgroundColor3 = colour or C.PANEL
	f.BackgroundTransparency = if colour then 0 else 1
	f.ZIndex = z
	f.Parent = parent
	return f
end

local function round(f: Instance)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = f
end

function Vera.new(host: Instance)
	local self = setmetatable({}, Vera)
	self.token = 0
	self.tipToken = nil :: any
	self.onFollow = nil :: ((any) -> ())?
	self.onIgnore = nil :: ((any) -> ())?
	self.wrong = false
	self.installed = false

	local root = frame(host, "MECH_Vera", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), nil, 40)
	root.Visible = false
	self.root = root

	-- ── the face ─────────────────────────────────────────────────────
	local face = frame(root, "Face", UDim2.fromScale(0.1, 0.1), UDim2.fromScale(0.042, 0.925), YELLOW, 41)
	face.AnchorPoint = Vector2.new(0.5, 0.5)
	round(face)
	local asp = Instance.new("UIAspectRatioConstraint")
	asp.AspectRatio = 1
	asp.DominantAxis = Enum.DominantAxis.Height
	asp.Parent = face
	local rim = Instance.new("UIStroke")
	rim.Color = C.GOLD_DEEP
	rim.Thickness = 2
	rim.Parent = face
	self.face = face
	self.facePos = face.Position

	local eyeL = frame(face, "EyeL", UDim2.fromScale(0.11, 0.17), UDim2.fromScale(0.33, 0.38), FACE_INK, 42)
	local eyeR = frame(face, "EyeR", UDim2.fromScale(0.11, 0.17), UDim2.fromScale(0.67, 0.38), FACE_INK, 42)
	for _, e in ipairs({ eyeL, eyeR }) do
		e.AnchorPoint = Vector2.new(0.5, 0.5)
		round(e)
	end
	self.eyes = { eyeL, eyeR }

	-- the smile: the lower half of a ring, through a clipping window
	local clip = frame(face, "Smile", UDim2.fromScale(0.56, 0.24), UDim2.fromScale(0.5, 0.56), nil, 42)
	clip.AnchorPoint = Vector2.new(0.5, 0)
	clip.ClipsDescendants = true
	local ring = frame(clip, "Ring", UDim2.fromScale(1, 2), UDim2.fromScale(0, -1), nil, 42)
	round(ring)
	local ink = Instance.new("UIStroke")
	ink.Color = FACE_INK
	ink.Thickness = 3
	ink.Parent = ring
	self.smile, self.ring, self.smileInk = clip, ring, ink

	-- ── the bubble ───────────────────────────────────────────────────
	local bub = Theme.goldBox(root, false, 12)
	bub.Name = "Bubble"
	bub.AnchorPoint = Vector2.new(0, 1)
	bub.Position = UDim2.fromScale(0.09, 0.965)
	bub.Size = UDim2.fromScale(0.3, 0.14)
	bub.BackgroundColor3 = C.BG
	bub.ZIndex = 41
	bub.Visible = false
	self.bubble = bub

	local who = Theme.text(bub, "label", Theme.tracked("VERITY · ASSISTANT"), C.DIM)
	who.Position = UDim2.fromScale(0.04, 0.05)
	who.Size = UDim2.fromScale(0.6, 0.17)
	who.TextXAlignment = Enum.TextXAlignment.Left
	who.ZIndex = 42
	Theme.maxSize(who, 15, 14)
	self.who = who

	local body = Theme.text(bub, "body", "", C.INK)
	body.Position = UDim2.fromScale(0.04, 0.23)
	body.Size = UDim2.fromScale(0.92, 0.4)
	body.TextXAlignment = Enum.TextXAlignment.Left
	body.TextYAlignment = Enum.TextYAlignment.Top
	body.RichText = false
	body.ZIndex = 42
	Theme.maxSize(body, 19, 14)
	self.body = body

	local follow = Theme.button(bub, "primary", "FOLLOW", 8)
	follow.Position = UDim2.fromScale(0.04, 0.66)
	follow.Size = UDim2.fromScale(0.44, 0.27)
	follow.ZIndex = 43
	Theme.maxSize(follow, 17, 14)
	self.followBtn = follow
	local no = Theme.button(bub, "ghost", "NO THANKS", 8)
	no.Position = UDim2.fromScale(0.52, 0.66)
	no.Size = UDim2.fromScale(0.44, 0.27)
	no.ZIndex = 43
	Theme.maxSize(no, 17, 14)
	self.ignoreBtn = no

	local timer = frame(bub, "Timer", UDim2.fromScale(0.92, 0.03), UDim2.fromScale(0.04, 0.955), C.ACCENT, 43)
	self.timer = timer

	local function doFollow()
		local tk = self.tipToken
		if tk == nil or not self.onFollow then return end
		self.tipToken = nil
		self:_buttons(false)
		self.onFollow(tk)
	end
	local function doIgnore()
		local tk = self.tipToken
		if tk == nil or not self.onIgnore then return end
		self.tipToken = nil
		self:_buttons(false)
		self.onIgnore(tk)
	end
	follow.MouseButton1Click:Connect(doFollow)
	no.MouseButton1Click:Connect(doIgnore)
	-- S4: side by side, so the pads only grow up and down (Scale X stays 1
	-- unless a button is under 44 px wide)
	InputHints.hitPad(follow, doFollow)
	InputHints.hitPad(no, doIgnore)
	self:_buttons(false)
	return self
end

function Vera:setHandlers(onFollow: (any) -> (), onIgnore: (any) -> ())
	self.onFollow = onFollow
	self.onIgnore = onIgnore
end

function Vera:_buttons(on: boolean)
	self.followBtn.Visible = on
	self.ignoreBtn.Visible = on
	self.timer.Visible = on
	-- a line of chat needs no room for buttons
	self.bubble.Size = if on then UDim2.fromScale(0.3, 0.14) else UDim2.fromScale(0.3, 0.09)
	self.body.Size = if on then UDim2.fromScale(0.92, 0.4) else UDim2.fromScale(0.92, 0.62)
	self.who.Size = if on then UDim2.fromScale(0.6, 0.17) else UDim2.fromScale(0.6, 0.26)
	self.body.Position = if on then UDim2.fromScale(0.04, 0.23) else UDim2.fromScale(0.04, 0.33)
end

-- The face, as installed (false) or wrong (true).
function Vera:setWrong(on: boolean)
	self.wrong = on
	local ti = TweenInfo.new(if on then 0.08 else 0.3, Enum.EasingStyle.Quad)
	TweenService:Create(self.face, ti, { BackgroundColor3 = if on then YELLOW_SOUR else YELLOW,
		Rotation = if on then -9 else 0 }):Play()
	for _, e in ipairs(self.eyes) do
		TweenService:Create(e, ti, { Size = if on then UDim2.fromScale(0.07, 0.3) else UDim2.fromScale(0.11, 0.17) }):Play()
	end
	-- the grin goes wider than the face should allow
	TweenService:Create(self.smile, ti, { Size = if on then UDim2.fromScale(0.84, 0.3) else UDim2.fromScale(0.56, 0.24),
		Position = if on then UDim2.fromScale(0.5, 0.52) else UDim2.fromScale(0.5, 0.56) }):Play()
	self.smileInk.Thickness = if on then 4 else 3
end

function Vera:glitch()
	local base = self.facePos
	task.spawn(function()
		for i = 1, 8 do
			if not self.face.Parent then return end
			self.face.Position = base + UDim2.fromScale((math.random() - 0.5) * 0.008, (math.random() - 0.5) * 0.008)
			self.face.Rotation = (if self.wrong then -9 else 0) + (math.random() - 0.5) * 10
			task.wait(0.05)
		end
		self.face.Position = base
		self.face.Rotation = if self.wrong then -9 else 0
	end)
end

function Vera:_show(text: string)
	self.installed = true
	self.root.Visible = true
	self.body.Text = text
	self.bubble.Visible = true
	self.token += 1
	return self.token
end

-- A line, no buttons. Gone after `hold` seconds unless something replaces it.
function Vera:say(text: string, mood: string?, glitch: boolean?, hold: number?)
	if mood == "wrong" and not self.wrong then self:setWrong(true) end
	if self.tipToken ~= nil then
		-- a tip is up: a passing line must not eat its buttons
		return
	end
	self:_buttons(false)
	local tk = self:_show(text)
	if glitch then self:glitch() end
	task.delay(hold or 4.5, function()
		if self.token == tk then self.bubble.Visible = false end
	end)
end

-- A tip: the line, FOLLOW / NO THANKS, and the time it has left.
function Vera:tip(p: any)
	if p.mood == "wrong" and not self.wrong then self:setWrong(true) end
	self.tipToken = p.token
	self:_buttons(true)
	self.followBtn.Text = tostring(p.follow or "FOLLOW")
	self.ignoreBtn.Text = tostring(p.ignore or "NO THANKS")
	local tk = self:_show(tostring(p.text or ""))
	local secs = math.max(tonumber(p.seconds) or 15, 1)
	self.timer.Size = UDim2.fromScale(0.92, 0.03)
	TweenService:Create(self.timer, TweenInfo.new(secs, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(0, 0.03) }):Play()
	task.delay(secs, function()
		if self.token == tk and self.tipToken == p.token then
			self.tipToken = nil
			self:_buttons(false)
			self.bubble.Visible = false
		end
	end)
end

-- The bell: tips gone, the face put back for tomorrow.
function Vera:clear()
	self.tipToken = nil
	self.token += 1
	self:_buttons(false)
	self.bubble.Visible = false
	self:setWrong(false)
end

return Vera
