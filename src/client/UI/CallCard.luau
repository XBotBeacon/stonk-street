--!strict
--[[
	CallCard — the desk-phone call, on screen.

	Styled after reference frame 15 (the SHADY GUY card): a dark translucent
	rounded panel, the caller's name as a bold gold letter-spaced header, the
	dialogue in white, and the options as buttons. A thin bar runs down while
	you decide; when it empties the server counts it as the last option.

	The card never says what a choice will do or how it turned out. The
	outcome arrives later as its own banner, if it arrives at all.

	    local card = CallCard.new(overlayGui, function(id, act) remote:FireServer({ id = id, act = act }) end)
	    card:show({ id, caller, lines, options = { { label, act } }, seconds })
	    card:hide()

	Text is fixed-size, not TextScaled, and the whole card scales with the
	window through one UIScale — the same approach as the menu, so nothing on
	it drops under 14px on a 1393x841 window.
]]

local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Theme = require(script.Parent:WaitForChild("Theme"))
local InputHints = require(script.Parent:WaitForChild("InputHints")) -- S4: touch / gamepad
local Screen = require(script.Parent:WaitForChild("Screen")) -- MOBILE HUD (2026-10-14): the compact rule
local HudZones = require(script.Parent:WaitForChild("HudZones")) -- MOBILE HUD (2026-10-14): the centre slot

--[[
	MOBILE HUD v2 (2026-10-14). On a phone (Screen.isCompact) the call is
	one of HudQueue's centre-slot items (HUD.client queues it): the approved
	call card (docs/mockups/mobile_hud/sheet.png 2b: 340 wide, buttons 46
	tall) in the phone-push style she picked for every pop-up (notify.png
	B): light glass, navy text, the first answer green, the rest navy, and
	the time the slot has left top-right. Gold stays off it. The desktop
	card is exactly as it was: `_style(false)` writes the builder's values.
]]
local GLASS = Color3.fromRGB(236, 240, 248)
local NAVY_INK = Color3.fromRGB(14, 22, 48)
local META_INK = Color3.fromRGB(90, 100, 128)
local BODY_INK = Color3.fromRGB(58, 68, 96)
local MOBILE_W = 340
local MOBILE_PAD = 12
local MOBILE_BTN_H = 46

local C = Theme.C
local CANVAS_H = 760 -- logical height the sizes below are drawn for

local W = 440
local PAD = 18

local CallCard = {}
CallCard.__index = CallCard

-- FAULT HUNT 2026-10-11: by code point (gsub("(.)") splits a multi-byte
-- character into broken bytes); ASCII output is unchanged
local function spaced(s: string): string
	local out = {}
	for _, code in utf8.codes(s) do table.insert(out, utf8.char(code)) end
	return table.concat(out, " ")
end

local function text(parent: Instance, size: number, face: Font, colour: Color3, str: string): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.FontFace = face
	t.TextSize = size
	t.TextColor3 = colour
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextYAlignment = Enum.TextYAlignment.Top
	t.TextWrapped = true
	t.RichText = false
	t.Text = str
	t.AutomaticSize = Enum.AutomaticSize.Y
	t.Size = UDim2.new(1, 0, 0, size)
	t.Parent = parent
	return t
end

function CallCard.new(parent: Instance, onPick: (number, string) -> ())
	local self = setmetatable({}, CallCard)
	self.onPick = onPick
	self.current = nil :: number?

	local holder = Instance.new("Frame")
	holder.Name = "CallCard"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 1)
	holder.Position = UDim2.new(0.5, 0, 1, -110)
	holder.Size = UDim2.fromOffset(W, 10)
	holder.AutomaticSize = Enum.AutomaticSize.Y
	holder.Visible = false
	holder.ZIndex = 30
	holder.Parent = parent
	self.holder = holder

	local scale = Instance.new("UIScale")
	scale.Parent = holder
	local function fit()
		-- MOBILE HUD (2026-10-14): native px on a phone (the card is sized for it)
		-- ONE HUD (2026-10-14): times the design's scale on a bigger screen
		if self._compact then
			scale.Scale = HudZones.scale(holder.Parent)
			return
		end
		local cam = Workspace.CurrentCamera
		local h = cam and cam.ViewportSize.Y or CANVAS_H
		scale.Scale = math.clamp(h / CANVAS_H, 0.8, 1.8)
	end
	self._fit = fit
	fit()
	if Workspace.CurrentCamera then
		Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.BackgroundColor3 = C.BG
	panel.BackgroundTransparency = 0.08
	panel.Size = UDim2.new(1, 0, 0, 10)
	panel.AutomaticSize = Enum.AutomaticSize.Y
	panel.ZIndex = 30
	panel.Parent = holder
	self.panel = panel
	self.panelCorner = Theme.corner(panel, 12)
	local edge = Theme.stroke(panel, C.ACCENT)
	edge.Thickness = 1.5
	self.edge = edge
	local pad = Instance.new("UIPadding")
	self.pad = pad
	pad.PaddingTop = UDim.new(0, PAD)
	pad.PaddingBottom = UDim.new(0, PAD)
	pad.PaddingLeft = UDim.new(0, PAD)
	pad.PaddingRight = UDim.new(0, PAD)
	pad.Parent = panel
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 10)
	list.Parent = panel
	self.list = list

	self.eyebrow = text(panel, 14, Theme.FACE.MED or Theme.FACE.BODY, C.DIM, spaced("INCOMING CALL"))
	self.eyebrow.LayoutOrder = 1
	-- MOBILE HUD (2026-10-14): the slot's time left, top-right (phone only)
	local left = Instance.new("TextLabel")
	left.Name = "Left"
	left.BackgroundTransparency = 1
	left.FontFace = Theme.FACE.NUMB
	left.TextSize = 12
	left.TextColor3 = NAVY_INK
	left.TextXAlignment = Enum.TextXAlignment.Right
	left.AnchorPoint = Vector2.new(1, 0)
	left.Position = UDim2.fromScale(1, 0)
	left.Size = UDim2.new(0, 60, 1, 0)
	left.Text = ""
	left.Visible = false
	left.Parent = self.eyebrow
	self.left = left
	self.caller = text(panel, 24, Theme.FACE.BOLD, C.ACCENT, "")
	self.caller.LayoutOrder = 2

	local body = Instance.new("Frame")
	body.BackgroundTransparency = 1
	body.Size = UDim2.new(1, 0, 0, 10)
	body.AutomaticSize = Enum.AutomaticSize.Y
	body.LayoutOrder = 3
	body.Parent = panel
	local bl = Instance.new("UIListLayout")
	bl.SortOrder = Enum.SortOrder.LayoutOrder
	bl.Padding = UDim.new(0, 6)
	bl.Parent = body
	self.body = body

	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 44)
	row.LayoutOrder = 4
	row.Parent = panel
	local rl = Instance.new("UIListLayout")
	rl.FillDirection = Enum.FillDirection.Horizontal
	rl.SortOrder = Enum.SortOrder.LayoutOrder
	rl.Padding = UDim.new(0, 8)
	rl.Parent = row
	self.row = row

	local track = Instance.new("Frame")
	track.BackgroundColor3 = C.LINE
	track.BorderSizePixel = 0
	track.Size = UDim2.new(1, 0, 0, 4)
	track.LayoutOrder = 5
	track.Parent = panel
	Theme.corner(track, 2)
	self.track = track
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = C.ACCENT
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(1, 1)
	fill.Parent = track
	Theme.corner(fill, 2)
	self.timer = fill

	return self
end

--[[
	MOBILE HUD (2026-10-14): the card's look for a phone (`mobile`) or the
	desktop. The desktop branch writes exactly what the builder above wrote.
]]
function CallCard:_style(mobile: boolean)
	self._compact = mobile
	local holder, panel = self.holder, self.panel
	if mobile then
		holder.AnchorPoint = Vector2.new(0.5, 0)
		holder.Size = UDim2.fromOffset(MOBILE_W, 10)
		panel.BackgroundColor3 = GLASS
		panel.BackgroundTransparency = 0.06
		self.panelCorner.CornerRadius = UDim.new(0, 16)
		self.edge.Color = NAVY_INK
		self.edge.Thickness = 1
		self.edge.Transparency = 0.82
		local u = UDim.new(0, MOBILE_PAD)
		self.pad.PaddingTop, self.pad.PaddingBottom, self.pad.PaddingLeft, self.pad.PaddingRight = u, u, u, u
		self.list.Padding = UDim.new(0, 6)
		self.eyebrow.Text = "INCOMING CALL · DESK PHONE"
		self.eyebrow.TextSize = 12
		self.eyebrow.TextColor3 = META_INK
		self.eyebrow.Size = UDim2.new(1, 0, 0, 12)
		self.caller.TextSize = 19
		self.caller.TextColor3 = NAVY_INK
		self.caller.Size = UDim2.new(1, 0, 0, 19)
		self.row.Size = UDim2.new(1, 0, 0, MOBILE_BTN_H)
		self.track.BackgroundColor3 = Color3.fromRGB(200, 206, 222)
		self.timer.BackgroundColor3 = NAVY_INK
	else
		holder.AnchorPoint = Vector2.new(0.5, 1)
		holder.Size = UDim2.fromOffset(W, 10)
		panel.BackgroundColor3 = C.BG
		panel.BackgroundTransparency = 0.08
		self.panelCorner.CornerRadius = UDim.new(0, 12)
		self.edge.Color = C.ACCENT
		self.edge.Thickness = 1.5
		self.edge.Transparency = 0
		local u = UDim.new(0, PAD)
		self.pad.PaddingTop, self.pad.PaddingBottom, self.pad.PaddingLeft, self.pad.PaddingRight = u, u, u, u
		self.list.Padding = UDim.new(0, 10)
		self.eyebrow.Text = spaced("INCOMING CALL")
		self.eyebrow.TextSize = 14
		self.eyebrow.TextColor3 = C.DIM
		self.eyebrow.Size = UDim2.new(1, 0, 0, 14)
		self.caller.TextSize = 24
		self.caller.TextColor3 = C.ACCENT
		self.caller.Size = UDim2.new(1, 0, 0, 24)
		self.row.Size = UDim2.new(1, 0, 0, 44)
		self.track.BackgroundColor3 = C.LINE
		self.timer.BackgroundColor3 = C.ACCENT
	end
	self.left.Visible = mobile
	self._fit()
end

-- `deadline` (MOBILE HUD, 2026-10-14): the os.clock() the queue takes the
-- card down at, for the time-left label on a phone. nil on desktop.
function CallCard:show(p: any, deadline: number?)
	if type(p) ~= "table" or type(p.options) ~= "table" then return end
	-- ONE HUD (2026-10-14): the push-style card on every screen (HudZones.oneHud)
	local mobile = HudZones.oneHud(self.holder.Parent)
	if mobile ~= self._compact then self:_style(mobile) end
	self._fit()
	self.current = tonumber(p.id)
	self.caller.Text = if mobile
		then string.upper(tostring(p.caller or "UNKNOWN NUMBER"))
		else spaced(string.upper(tostring(p.caller or "UNKNOWN NUMBER")))

	for _, c in ipairs(self.body:GetChildren()) do
		if c:IsA("TextLabel") then c:Destroy() end
	end
	for i, line in ipairs(p.lines or {}) do
		local t = text(self.body, if mobile then 13 else 18, Theme.FACE.BODY, if mobile then BODY_INK else C.INK, "“" .. tostring(line) .. "”")
		t.LayoutOrder = i
	end

	for _, c in ipairs(self.row:GetChildren()) do
		if c:IsA("GuiButton") then c:Destroy() end
	end
	local n = #p.options
	for i, o in ipairs(p.options) do
		-- the first option is the bold one; the last is always the walk-away
		local variant = (i == 1) and "primary" or ((i == n) and "ghost" or "gold")
		-- MOBILE HUD (2026-10-14): green then navy on a phone; gold stays rare
		if mobile then variant = if i == 1 then "up" else "ghost" end
		local b = Theme.button(self.row, variant, tostring(o.label), if mobile then 10 else 8)
		b.TextScaled = false
		b.TextSize = if mobile then 15 else 16
		b.Size = UDim2.new(1 / n, -8 * (n - 1) / n, 1, 0)
		b.LayoutOrder = i
		local function pick()
			local id = self.current
			if not id then return end
			self:hide()
			self.onPick(id, tostring(o.act))
		end
		b.MouseButton1Click:Connect(pick)
		InputHints.hitPad(b, pick) -- S4: 44 logical is ~35 px on a phone
	end

	local secs = tonumber(p.seconds) or 20
	self.timer.Size = UDim2.fromScale(1, 1)
	TweenService:Create(self.timer, TweenInfo.new(secs, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(0, 1) }):Play()

	self.holder.Visible = true
	if mobile then
		-- MOBILE HUD (2026-10-14): the top of the centre slot, centred on
		-- the safe area (screen px: the overlay is on ScreenInsets.None)
		local z = HudZones.get(self.holder.Parent)
		local home = UDim2.fromOffset(math.floor(z.cx), z.centre.y)
		self.holder.Position = home + UDim2.fromOffset(0, 8)
		TweenService:Create(self.holder, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Position = home }):Play()
		self._leftToken = (self._leftToken or 0) + 1
		local mine = self._leftToken
		task.spawn(function()
			while self._leftToken == mine and self.holder.Visible do
				local left = if deadline then math.max(math.ceil(deadline - os.clock()), 0) else 0
				self.left.Text = if deadline then ("0:%02d"):format(math.min(left, 59)) else ""
				task.wait(0.2)
			end
		end)
	else
		self.holder.Position = UDim2.new(0.5, 0, 1, -80)
		TweenService:Create(self.holder, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Position = UDim2.new(0.5, 0, 1, -110) }):Play()
	end
	-- S4: on a pad the selection jumps to the first answer; A picks it
	InputHints.focus(self.row)
end

function CallCard:hide()
	self.current = nil
	self.holder.Visible = false
	InputHints.unfocus(self.row) -- S4
end

return CallCard
