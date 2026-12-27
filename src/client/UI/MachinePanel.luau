--!strict
--[[
	MachinePanel — the vending machine's Robux side, on the floor.

	Built from the shop's own parts (ShopKit: section header, cards, chips),
	the same way DeskShop is, so it reads as the shop rather than as a new
	screen. Two cards — A SNACK FROM THE MACHINE and A ROUND FOR THE FLOOR,
	straight from Config.ROBUX — and above the snack, the six labelled
	buttons its description promises. You press one, then the card; you get
	the one you pressed.

	The panel owns pixels and nothing else. Purchases.client owns the
	prompt on the machine, the remotes and MarketplaceService:

	    local panel = MachinePanel.new(playerGui)
	    panel.onSnack = function(id) ... end     -- a snack button was pressed
	    panel.onBuy = function(sku) ... end      -- a card was pressed
	    panel:setOpen(true)
	    panel:say("text", tone)

	Layout is in Scale on a 760-tall logical canvas (the DeskShop pattern:
	one UIScale, fixed TextSize, nothing under 14 px at 1393x841). The cards'
	insides are ShopKit's and stay as ShopKit draws them.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Theme = require(script.Parent:WaitForChild("Theme"))
local ShopKit = require(script.Parent:WaitForChild("ShopKit"))
local RobuxPrice = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RobuxPrice")) -- M1 (2026-10-05)
local InputHints = require(script.Parent:WaitForChild("InputHints")) -- S4: touch / gamepad
local ContextActionService = game:GetService("ContextActionService") -- S4

local C = Theme.C
local INK = C.INK
local PANEL = C.PANEL
local BG = C.BG
local ACCENT = C.ACCENT or Color3.fromRGB(245, 179, 1)
local GOLD_DEEP = C.GOLD_DEEP
local GOLD_INK = C.GOLD_INK
local UP = C.UP or Color3.fromRGB(46, 204, 64)
local WARN = C.WARN or Color3.fromRGB(230, 113, 35)

local CANVAS_H = 760
local SCALE_MIN, SCALE_MAX = 0.75, 1.60

local FACE_BOLD = Theme.FACE.BOLD
local FACE_MED = Theme.FACE.MED

local MachinePanel = {}
MachinePanel.__index = MachinePanel

local current: any = nil
function MachinePanel.get(): any
	return current
end

local function frame(parent: Instance, name: string, colour: Color3?, transparency: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.BackgroundColor3 = colour or PANEL
	f.BackgroundTransparency = transparency or 0
	f.Parent = parent
	return f
end

local function label(parent: Instance, size: number, text: string, colour: Color3, face: Font): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.BorderSizePixel = 0
	t.FontFace = face
	t.TextWrapped = false
	t.TextSize = size
	t.TextColor3 = colour
	t.Text = text
	t.TextXAlignment = Enum.TextXAlignment.Center
	t.Parent = parent
	return t
end

local function corner(inst: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = inst
end

local function button(parent: Instance, text: string, variant: string): TextButton
	local b = Theme.button(parent, variant, text)
	-- fixed size on the logical canvas, not TextScaled (see ShopKit's floor note)
	b.TextScaled = false
	b.TextSize = 16
	b.FontFace = FACE_BOLD
	return b
end

function MachinePanel.new(parent: Instance)
	local self = setmetatable({}, MachinePanel)
	current = self
	self.onSnack = nil :: ((string) -> ())?
	self.onBuy = nil :: ((string) -> ())?
	self.open = false
	self.snackButtons = {} :: { [string]: TextButton }
	self.cards = {} :: { [string]: any }
	self.chosen = nil :: string?

	local gui = Theme.screenGui("BS_Machine", 35)
	gui.Enabled = false
	gui.Parent = parent
	self.gui = gui

	local root = frame(gui, "Root", BG, 0.35)
	root.Size = UDim2.fromScale(1, 1)
	self.root = root
	local scale = Instance.new("UIScale")
	scale.Parent = root
	self.scale = scale

	local canvas = frame(root, "Canvas", nil, 1)
	canvas.AnchorPoint = Vector2.new(0.5, 0.5)
	canvas.Position = UDim2.fromScale(0.5, 0.5)
	self.canvas = canvas

	local shell = frame(canvas, "Shell", PANEL, 0.04)
	shell.AnchorPoint = Vector2.new(0.5, 0.5)
	shell.Position = UDim2.fromScale(0.5, 0.5)
	shell.Size = UDim2.fromScale(0.56, 0.74)
	corner(shell, 12)
	local edge = Instance.new("UIStroke")
	edge.Color = GOLD_DEEP
	edge.Thickness = 1.4
	edge.Transparency = 0.35
	edge.Parent = shell
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.035, 0)
	pad.PaddingBottom = UDim.new(0.035, 0)
	pad.PaddingLeft = UDim.new(0.03, 0)
	pad.PaddingRight = UDim.new(0.03, 0)
	pad.Parent = shell
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Vertical
	list.Padding = UDim.new(0.022, 0)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = shell

	-- ── header: the shop's own banded header ──
	local headWrap = frame(shell, "HeadWrap", nil, 1)
	headWrap.Size = UDim2.fromScale(1, 0.085)
	headWrap.LayoutOrder = 1
	local head = ShopKit.sectionHeader(headWrap, "THE VENDING MACHINE", "Robux. Nothing here touches the market.")
	head.Size = UDim2.fromScale(1, 1)

	-- ── the six buttons ──
	local pick = label(shell, 15, ShopKit.track("PRESS A BUTTON, THEN BUY THE SNACK"), C.DIM, FACE_MED)
	pick.Size = UDim2.fromScale(1, 0.045)
	pick.LayoutOrder = 2

	local grid = frame(shell, "Buttons", nil, 1)
	grid.Size = UDim2.fromScale(1, 0.2)
	grid.LayoutOrder = 3
	local gl = Instance.new("UIGridLayout")
	gl.CellSize = UDim2.fromScale(0.32, 0.44)
	gl.CellPadding = UDim2.fromScale(0.02, 0.1)
	gl.SortOrder = Enum.SortOrder.LayoutOrder
	gl.HorizontalAlignment = Enum.HorizontalAlignment.Center
	gl.Parent = grid
	for i, s in ipairs(Config.PURCHASES.SNACKS) do
		local id = tostring(s.id)
		-- Plain buttons, not Theme.button: its hover tween writes the fill
		-- back on MouseLeave, which would wipe the gold off the pressed one.
		local b = Instance.new("TextButton")
		b.Name = "Snack_" .. id
		b.AutoButtonColor = false
		b.BorderSizePixel = 0
		b.FontFace = FACE_BOLD
		b.TextWrapped = false
		b.TextScaled = false
		b.TextSize = 16
		b.Text = ("%s   %s"):format(id, string.upper(tostring(s.name)))
		corner(b, 10)
		local st = Instance.new("UIStroke")
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		st.Color = GOLD_DEEP
		st.Thickness = 1.4
		st.Parent = b
		b.Parent = grid
		b.LayoutOrder = i
		b.MouseButton1Click:Connect(function()
			self:choose(id)
			if self.onSnack then self.onSnack(id) end
		end)
		self.snackButtons[id] = b
	end

	-- ── the cards ──
	-- M1 (2026-10-05): every product sold on the floor (not the bell's,
	-- which is sold at the bell). Two fit across; more scroll sideways
	-- (Scale: the canvas is n/2 panels wide, each card 0.49 of a panel).
	local sold = {}
	for _, r in ipairs(Config.ROBUX) do
		if r.kind == "product" and r.at ~= "bell" then table.insert(sold, r) end
	end
	local pages = math.max(#sold / 2, 1)
	local row = Instance.new("ScrollingFrame")
	row.Name = "Cards"
	row.BackgroundTransparency = 1
	row.BorderSizePixel = 0
	row.ScrollingDirection = Enum.ScrollingDirection.X
	row.CanvasSize = UDim2.fromScale(pages, 1)
	row.ScrollBarThickness = if pages > 1 then 6 else 0
	row.ScrollBarImageColor3 = GOLD_DEEP
	row.VerticalScrollBarInset = Enum.ScrollBarInset.None
	row.HorizontalScrollBarInset = Enum.ScrollBarInset.ScrollBar
	row.Parent = shell
	row.Size = UDim2.fromScale(1, 0.37)
	row.LayoutOrder = 4
	local rl = Instance.new("UIListLayout")
	rl.FillDirection = Enum.FillDirection.Horizontal
	rl.Padding = UDim.new(0.02 / pages, 0)
	rl.SortOrder = Enum.SortOrder.LayoutOrder
	rl.Parent = row
	local order = 0
	for _, r in ipairs(sold) do
		if r.kind == "product" then
			order += 1
			local sku = tostring(r.sku)
			local card, set = ShopKit.card(row, {
				id = sku,
				title = tostring(r.name or sku),
				desc = tostring(r.desc or ""),
				note = typeof(r.note) == "string" and r.note or nil,
				eyebrow = "REPEATABLE",
				currency = "R$",
				value = tostring(r.price or "?"),
				state = if Config.robuxOnSale(r) then "BUY" else "SOON",
				onClick = function()
					if self.onBuy then self.onBuy(sku) end
				end,
			})
			card.Size = UDim2.fromScale(0.49 / pages, 1)   -- M1: a half panel at any width
			card.LayoutOrder = order
			self.cards[sku] = { set = set, row = r }
		end
	end

	-- ── status, and the way out ──
	local status = label(shell, 15, "", INK, FACE_MED)
	status.Size = UDim2.fromScale(1, 0.05)
	status.LayoutOrder = 5
	self.status = status

	local close = button(shell, ShopKit.track("CLOSE"), "primary")
	close.Name = "Close"
	close.AnchorPoint = Vector2.new(0.5, 0)
	close.Size = UDim2.fromScale(0.26, 0.085)
	close.LayoutOrder = 6
	close.TextColor3 = GOLD_INK
	close.MouseButton1Click:Connect(function()
		self:setOpen(false)
	end)
	InputHints.hitPad(close, function() self:setOpen(false) end) -- S4: >= 44 px on a phone
	InputHints.bindText(close, "CLOSE", ShopKit.track("CLOSE"), true) -- S4: ESC / B / none
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center

	self:_applyCanvas()
	local cam = workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			self:_applyCanvas()
		end)
	end
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or not self.open then return end
		if input.KeyCode == Enum.KeyCode.Escape then self:setOpen(false) end
	end)

	self:choose(tostring(Config.PURCHASES.SNACKS[1].id))
	return self
end

function MachinePanel:_applyCanvas()
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	local h = math.max(vp.Y, 1)
	local s = math.clamp(h / CANVAS_H, SCALE_MIN, SCALE_MAX)
	self.scale.Scale = s
	self.canvas.Size = UDim2.fromOffset(math.floor(vp.X / s), math.floor(h / s))
end

-- Gold fill on the pressed button, gold edge on the rest. White text on
-- navy, gold ink on gold: never a grey value.
function MachinePanel:choose(id: string)
	self.chosen = id
	for sid, b in pairs(self.snackButtons) do
		local on = sid == id
		b.BackgroundColor3 = if on then ACCENT else PANEL
		b.TextColor3 = if on then GOLD_INK else INK
	end
end

function MachinePanel:paint()
	-- M1 (2026-10-05): the live (regional) price, and a floor-wide moment
	-- shows NOT YET while the floor's queue is full (the server says how full)
	local full = (tonumber(workspace:GetAttribute("BSMomentQueue")) or 0)
		>= (tonumber(((Config :: any).MONEY_MOMENTS or {}).QUEUE_MAX) or 8)
	for _, c in pairs(self.cards) do
		local moment = c.row.sku == "PROD_RAIN" or c.row.sku == "PROD_BAND"
		local state = if Config.robuxOnSale(c.row) and not (moment and full) then "BUY" else "SOON"
		c.set(RobuxPrice.text(c.row), state, false)
	end
end

function MachinePanel:say(text: string, tone: string?)
	self.status.Text = text
	self.status.TextColor3 = if tone == "good" then UP elseif tone == "warn" then WARN else INK
end

function MachinePanel:setOpen(on: boolean)
	self.open = on
	self.gui.Enabled = on
	-- S4: B closes on a pad; selection starts on the snack buttons
	if on then
		ContextActionService:BindActionAtPriority("BS_S4_MachineBack", function(_, st)
			if st ~= Enum.UserInputState.Begin then return Enum.ContextActionResult.Pass end
			self:setOpen(false)
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.ButtonB)
		InputHints.focus(self.gui)
	else
		ContextActionService:UnbindAction("BS_S4_MachineBack")
		InputHints.unfocus(self.gui)
	end
	if on then
		self:paint()
		self:say("")
	end
end

function MachinePanel:isOpen(): boolean
	return self.open
end

return MachinePanel
