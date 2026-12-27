--!strict
--[[
	BossBar — OCT3 LANE B. THE BOSS FIGHT: a margin call, drawn as a boss.

	Slams onto ONE player's screen (the one whose position was called): the
	title MARGIN CALL in red, the deficit as the HP in white, a red bar that
	drains as it is hit and a gold "recent damage" bar that catches up behind
	it, hit numbers that float off the bar, and ADD MARGIN (gold, the one thing
	to press). No banner: this is your screen only.

	Every number is the server's (Services/Mechanics): HP is the real deficit
	— what you would have to post to get the position back to the maintenance
	line. This module owns pixels and nothing else; Mechanics.client feeds it.

	Built from the kit (Theme.panel, Theme.text, Theme.button) in SCALE, on the
	overlay ScreenGui that sits above the terminal, so it shows whether the
	terminal is open or not. Nothing under 14 px at 1393x841 (measured).
]]

local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Format = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Format"))
local Theme = require(script.Parent.Theme)
local InputHints = require(script.Parent.InputHints) -- S4: touch pads

local C = Theme.C

local BossBar = {}
BossBar.__index = BossBar

--[[
	OUT OF THE BANNER'S WAY (L1a, 2026-10-04: B2). The bar's home is 0.252
	down (under the toast strip). The house event banner (Alerts, EVENT_Y 234
	on the 900 canvas, 124+ tall) and the LIQUIDATED slam (0.38 down) both
	live in that band on the overlay UNDER this layer, so whenever one of
	them was up the bar sat on top of it. Now, while the bar is up, it is
	re-placed ten times a second: if any obstacle it is given (`avoid`) is
	visible and reaches into the bar's home band, the bar drops to GAP px
	under the lowest one; when they are gone it goes back home. Skipped while
	the terminal is open (the obstacles are under the terminal, so there is
	nothing to clear). Everything stays Scale: the target is a fraction of
	the screen height.
]]
local HOME_Y = 0.252
local GAP_PX = 6
local PLACE_HZ = 10

local function label(parent: Instance, kind: string, size: UDim2, pos: UDim2, colour: Color3, maxPx: number, align: Enum.TextXAlignment?): TextLabel
	local t = Theme.text(parent, kind, "", colour)
	t.Size = size
	t.Position = pos
	t.TextXAlignment = align or Enum.TextXAlignment.Left
	Theme.maxSize(t, maxPx, 14)
	return t
end

function BossBar.new(parent: Instance)
	local self = setmetatable({}, BossBar)
	self.token = 0
	self.hp = 0
	self.maxHp = 1
	self.onAdd = nil :: (() -> ())?
	self.pending = false

	local root = Theme.panel(parent, "MECH_BossBar")
	root.AnchorPoint = Vector2.new(0.5, 0)
	-- Integration pass: was 0.128, which put the bar over the house toast
	-- strip (Alerts: y 180..222 on the 900 canvas = 168..208 px at 1393x841).
	-- Now its top is 0.252 (212 px), under the toast with a 4 px gap.
	root.Position = UDim2.fromScale(0.5, HOME_Y)
	root.Size = UDim2.fromScale(0.44, 0.13)
	root.BackgroundColor3 = C.BG
	root.BackgroundTransparency = 0.06
	root.Visible = false
	root.ZIndex = 30
	local edge = root:FindFirstChildOfClass("UIStroke")
	if edge then
		edge.Color = C.DOWN
		edge.Thickness = 2
	end
	self.edge = edge
	self.root = root
	local scale = Instance.new("UIScale")
	scale.Parent = root
	self.scale = scale

	self.title = label(root, "big", UDim2.fromScale(0.56, 0.32), UDim2.fromScale(0.025, 0.05), C.DOWN, 32)
	self.cap = label(root, "label", UDim2.fromScale(0.38, 0.16), UDim2.fromScale(0.595, 0.04), C.DIM, 16, Enum.TextXAlignment.Right)
	self.cap.Text = Theme.tracked("DEFICIT")
	self.hpLbl = label(root, "num", UDim2.fromScale(0.38, 0.22), UDim2.fromScale(0.595, 0.18), C.INK, 26, Enum.TextXAlignment.Right)
	self.blurb = label(root, "body", UDim2.fromScale(0.95, 0.2), UDim2.fromScale(0.025, 0.41), C.INK, 18)
	self.blurb.Visible = false

	-- the bar: track, the gold catch-up, then the red HP on top
	local track = Instance.new("Frame")
	track.Name = "Track"
	track.BackgroundColor3 = C.FIELD
	track.BorderSizePixel = 0
	track.Position = UDim2.fromScale(0.025, 0.44)
	track.Size = UDim2.fromScale(0.95, 0.15)
	track.ZIndex = 31
	track.Parent = root
	Theme.corner(track, 4)
	self.track = track
	local lag = Instance.new("Frame")
	lag.Name = "Lag"
	lag.BackgroundColor3 = C.ACCENT
	lag.BorderSizePixel = 0
	lag.Size = UDim2.fromScale(1, 1)
	lag.ZIndex = 32
	lag.Parent = track
	Theme.corner(lag, 4)
	self.lag = lag
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = C.DOWN
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(1, 1)
	fill.ZIndex = 33
	fill.Parent = track
	Theme.corner(fill, 4)
	self.fill = fill

	local add = Theme.button(root, "primary", "ADD MARGIN", 8)
	add.Name = "AddMargin"
	add.Position = UDim2.fromScale(0.025, 0.67)
	add.Size = UDim2.fromScale(0.42, 0.26)
	add.ZIndex = 34
	Theme.maxSize(add, 18, 14)
	self.addBtn = add
	local function addMargin()
		if self.pending or not self.onAdd then return end
		self.pending = true
		task.delay(0.6, function() self.pending = false end)
		self.onAdd()
	end
	InputHints.hitPad(add, addMargin) -- S4
	add.MouseButton1Click:Connect(function()
		addMargin()
	end)
	self.hint = label(root, "body", UDim2.fromScale(0.5, 0.26), UDim2.fromScale(0.475, 0.67), C.INK, 17, Enum.TextXAlignment.Right)
	self.hint.Text = "Or close it. Or wait."
	for _, o in ipairs({ self.title, self.cap, self.hpLbl, self.blurb, self.hint }) do
		o.ZIndex = 34
	end
	return self
end

-- `objs` are GuiObjects the bar must never cover (the event banner, the
-- slam); `skip()` returning true means "nothing to clear right now".
function BossBar:avoid(objs: { GuiObject }, skip: (() -> boolean)?)
	self.obstacles = objs
	self.skipAvoid = skip
end

-- Where the bar's top should be, as a fraction of its layer's height.
function BossBar:_targetY(): number
	local layer = self.root.Parent
	if not (layer and (layer :: any).AbsoluteSize) then return HOME_Y end
	local h = (layer :: any).AbsoluteSize.Y
	if h <= 0 then return HOME_Y end
	if self.skipAvoid and self.skipAvoid() then return HOME_Y end
	-- AbsolutePosition is in the inset-corrected frame (a full-bleed layer's
	-- own top reads -58 in a client), so everything is taken from the
	-- layer's top, not from 0
	local top0 = (layer :: any).AbsolutePosition.Y
	local homeTop = top0 + HOME_Y * h
	local homeBottom = homeTop + self.root.AbsoluteSize.Y
	local lowest = -math.huge
	for _, o in ipairs(self.obstacles or {}) do
		if o.Parent and o.Visible then
			-- an obstacle counts only if it and every ancestor up to its
			-- ScreenGui are showing
			local shown = true
			local a = o.Parent
			while a and not a:IsA("ScreenGui") do
				if a:IsA("GuiObject") and not a.Visible then shown = false break end
				a = a.Parent
			end
			if shown and a and a:IsA("ScreenGui") and not a.Enabled then shown = false end
			if shown then
				local top = o.AbsolutePosition.Y
				local bottom = top + o.AbsoluteSize.Y
				if bottom > homeTop and top < homeBottom then
					lowest = math.max(lowest, bottom)
				end
			end
		end
	end
	if lowest == -math.huge then return HOME_Y end
	return math.max(HOME_Y, (lowest - top0 + GAP_PX) / h)
end

function BossBar:_place(instant: boolean?)
	local y = self:_targetY()
	if math.abs(y - (self._placedY or HOME_Y)) < 0.002 then return end
	self._placedY = y
	local goal = UDim2.fromScale(0.5, y)
	if instant then
		self.root.Position = goal
	else
		TweenService:Create(self.root, TweenInfo.new(0.18, Enum.EasingStyle.Quad), { Position = goal }):Play()
	end
end

-- The 10 Hz placer runs only while the bar is up.
function BossBar:_watch()
	if self._watching then return end
	self._watching = true
	task.spawn(function()
		while self.root.Visible do
			self:_place(false)
			task.wait(1 / PLACE_HZ)
		end
		self._watching = false
	end)
end

function BossBar:setAddHandler(fn: () -> ())
	self.onAdd = fn
end

function BossBar:_frac(): number
	return math.clamp(self.hp / math.max(self.maxHp, 1), 0, 1)
end

function BossBar:_draw(instant: boolean?)
	local f = self:_frac()
	self.hpLbl.Text = Format.money(math.floor(self.hp))
	if instant then
		self.fill.Size = UDim2.fromScale(f, 1)
		self.lag.Size = UDim2.fromScale(f, 1)
	else
		TweenService:Create(self.fill, TweenInfo.new(0.12, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(f, 1) }):Play()
		local tk = self.token
		task.delay(0.45, function()
			if self.token ~= tk then return end
			TweenService:Create(self.lag, TweenInfo.new(0.5, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(self:_frac(), 1) }):Play()
		end)
	end
end

function BossBar:_setAdd(amount: number?)
	local a = tonumber(amount) or 0
	if a > 0 then
		self.addBtn.Text = "ADD MARGIN  " .. Format.money(a)
		Theme.setEnabled(self.addBtn, true)
	else
		self.addBtn.Text = "ADD MARGIN"
		Theme.setEnabled(self.addBtn, false)
	end
end

function BossBar:start(p: any)
	self.token += 1
	self.hp = tonumber(p.hp) or 0
	self.maxHp = math.max(tonumber(p.maxHp) or self.hp, 1)
	self.title.Text = "MARGIN CALL"
	self.title.TextColor3 = C.DOWN
	self.title.Size = UDim2.fromScale(0.56, 0.32)
	self.cap.Visible, self.hpLbl.Visible = true, true
	self.blurb.Visible = false
	self.track.Visible = true
	self.addBtn.Visible, self.hint.Visible = true, true
	if self.edge then self.edge.Color = C.DOWN end
	self:_setAdd(p.add)
	self:_draw(true)
	-- the slam: in from too big, settles with a jolt
	self.root.Visible = true
	self._placedY = HOME_Y
	self.root.Position = UDim2.fromScale(0.5, HOME_Y)
	self:_place(true)
	self:_watch()
	self.scale.Scale = 1.35
	TweenService:Create(self.scale, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

function BossBar:update(p: any)
	if not self.root.Visible then
		self:start(p)
		return
	end
	self.hp = tonumber(p.hp) or self.hp
	self.maxHp = math.max(tonumber(p.maxHp) or self.maxHp, 1)
	self:_setAdd(p.add)
	self:_draw(false)
	local hit = tonumber(p.hit)
	if hit and hit >= 1 then self:hit(hit, p.why) end
end

-- A number off the bar where the red ends, floating up and away.
function BossBar:hit(amount: number, why: any)
	local f = self:_frac()
	local n = Theme.text(self.root, "num", "-" .. Format.money(math.floor(amount)), C.ACCENT)
	n.AnchorPoint = Vector2.new(0.5, 1)
	n.Size = UDim2.fromScale(0.3, 0.22)
	n.Position = UDim2.fromScale(math.clamp(0.025 + 0.95 * f, 0.16, 0.84), 0.44)
	n.ZIndex = 36
	Theme.maxSize(n, 24, 14)
	local w = Theme.text(n, "label", Theme.tracked(tostring(why or "HIT")), C.INK)
	w.AnchorPoint = Vector2.new(0.5, 1)
	w.Position = UDim2.fromScale(0.5, 0)
	w.Size = UDim2.fromScale(1, 0.7)
	w.ZIndex = 36
	Theme.maxSize(w, 15, 14)
	local info = TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(n, info, { Position = n.Position - UDim2.fromScale(0, 0.55), TextTransparency = 1 }):Play()
	TweenService:Create(w, info, { TextTransparency = 1 }):Play()
	-- the bar flinches
	self.scale.Scale = 1.04
	TweenService:Create(self.scale, TweenInfo.new(0.18, Enum.EasingStyle.Quad), { Scale = 1 }):Play()
	task.delay(1.2, function() n:Destroy() end)
end

function BossBar:refused(text: string)
	self.hint.Text = text
	local tk = self.token
	task.delay(3, function()
		if self.token == tk then self.hint.Text = "Or close it. Or wait." end
	end)
end

-- The end card: defeated (gold) or took it (red), then gone.
function BossBar:finish(p: any, won: boolean)
	self.token += 1
	local tk = self.token
	self.root.Visible = true
	self:_watch()
	if won then
		local hit = tonumber(p.hit)
		if hit and hit >= 1 then self:hit(hit, p.why) end
		self.hp = 0
		self:_draw(false)
	end
	self.title.Text = tostring(p.text or (if won then "MARGIN CALL HAS BEEN DEFEATED" else "THE MARGIN CALL TOOK THE POSITION"))
	self.title.TextColor3 = if won then C.ACCENT else C.DOWN
	self.title.Size = UDim2.fromScale(0.95, 0.32)
	self.cap.Visible, self.hpLbl.Visible = false, false
	self.blurb.Text = tostring(p.blurb or "")
	self.blurb.Visible = true
	self.blurb.Position = UDim2.fromScale(0.025, 0.67)
	self.blurb.Size = UDim2.fromScale(0.95, 0.24)
	self.track.Visible = won
	self.track.Position = UDim2.fromScale(0.025, 0.44)
	self.addBtn.Visible, self.hint.Visible = false, false
	if self.edge then self.edge.Color = if won then C.ACCENT else C.DOWN end
	self.scale.Scale = 1.12
	TweenService:Create(self.scale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(3.6, function()
		if self.token ~= tk then return end
		-- out the way it came in: shrinks, then gone (no transparency
		-- fade, which would fight the disabled look on ADD MARGIN)
		TweenService:Create(self.scale, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.01 }):Play()
		task.delay(0.3, function()
			if self.token == tk then self:clear() end
		end)
	end)
end

function BossBar:clear()
	self.token += 1
	self.root.Visible = false
	self._placedY = HOME_Y
	self.root.Position = UDim2.fromScale(0.5, HOME_Y)
	self.blurb.Position = UDim2.fromScale(0.025, 0.41)
	self.blurb.Size = UDim2.fromScale(0.95, 0.2)
end

function BossBar:isVisible(): boolean
	return self.root.Visible
end

return BossBar
