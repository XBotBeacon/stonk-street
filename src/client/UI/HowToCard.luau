--!strict
--[[
	HowToCard — OCT6 F5 (2026-10-06). The HOW TO USE card.

	Her playtest: she bought things and could not tell where they went. After
	a pass lands (a purchase, a join that already owns it is NOT one — only a
	"granted" push, which is also what a Studio dev grant sends) or a Cash
	item is bought in the menu shop, one small card says where it is:

	    HOW TO USE                                   (gold kicker)
	    THE FLOOR BOSS                               (white title)
	    1  Walk to the corner desk by the window…    (white steps)
	    2  Sit. Everything at it turns gold…
	    [ MY WARDROBE ]  [ CLOSE ]

	The copy is Config.HOW_TO_USE, through shared/HowToUse. The button only
	appears when the caller can open that place (the menu is up); on the
	floor the steps say where to go instead. No timer unless asked for (the
	corner desk's RESERVED note closes itself). Esc / B close it.

	The same MoneyCard pattern: navy panel, gold edge, white text, a
	760-tall logical canvas under one UIScale, the shell sized in Scale and
	growing to fit its lines. DisplayOrder 95: over the menu (90).

	One per client (a module singleton): MenuController and
	client/HowToUse.client both call HowToCard.get(playerGui).
]]

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(script.Parent:WaitForChild("Theme"))
local ShopKit = require(script.Parent:WaitForChild("ShopKit"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local HowToUse: any = (function()
	local ok, m = pcall(function() return require(Shared:WaitForChild("HowToUse", 5) :: ModuleScript) end)
	return if ok then m else nil
end)()
local HTU: any = (Config :: any).HOW_TO_USE or {}

local C = Theme.C
local CANVAS_H = 760
local SCALE_MIN, SCALE_MAX = 0.75, 1.60

local HowToCard = {}
HowToCard.__index = HowToCard

local function frame(parent: Instance, name: string, colour: Color3?, transparency: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.BackgroundColor3 = colour or C.PANEL
	f.BackgroundTransparency = transparency or 0
	f.Parent = parent
	return f
end

local function line(parent: Instance, role: string, size: number, colour: Color3, text: string, order: number): TextLabel
	local t = Theme.fixed(parent, role, size, colour, text)
	t.Size = UDim2.new(1, 0, 0, 0)
	t.AutomaticSize = Enum.AutomaticSize.Y
	t.TextWrapped = true
	t.TextYAlignment = Enum.TextYAlignment.Top
	t.LayoutOrder = order
	return t
end

function HowToCard.new(parent: Instance)
	local self = setmetatable({}, HowToCard)
	self.token = 0
	self.onAction = nil :: ((string, string?) -> ())?
	self.canAct = nil :: ((string) -> boolean)?
	self.key = nil :: string?

	local gui = Theme.screenGui("BS_HowToCard", 95)
	gui.Parent = parent
	self.gui = gui

	local root = frame(gui, "Root", nil, 1)
	root.Size = UDim2.fromScale(1, 1)
	root.Active = false
	local scale = Instance.new("UIScale")
	scale.Parent = root
	self.scale = scale
	local canvas = frame(root, "Canvas", nil, 1)
	canvas.AnchorPoint = Vector2.new(0.5, 0.5)
	canvas.Position = UDim2.fromScale(0.5, 0.5)
	self.canvas = canvas

	local shell = frame(canvas, "Shell", C.BG, 0.04)
	shell.AnchorPoint = Vector2.new(0.5, 1)
	shell.Position = UDim2.fromScale(0.5, 0.94)
	shell.Size = UDim2.fromScale(0.36, 0)
	shell.AutomaticSize = Enum.AutomaticSize.Y
	shell.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = shell
	local edge = Instance.new("UIStroke")
	edge.Color = C.GOLD_DEEP
	edge.Thickness = 1.6
	edge.Parent = shell
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 14)
	pad.PaddingBottom = UDim.new(0, 14)
	pad.PaddingLeft = UDim.new(0, 18)
	pad.PaddingRight = UDim.new(0, 18)
	pad.Parent = shell
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Vertical
	list.Padding = UDim.new(0, 6)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = shell
	self.shell = shell

	local kicker = line(shell, "BOLD", 16, C.ACCENT, "", 1)
	kicker.Name = "Kicker"
	self.kicker = kicker
	local title = line(shell, "BOLD", 22, C.INK, "", 2)
	title.Name = "Title"
	self.title = title

	local steps = frame(shell, "Steps", nil, 1)
	steps.Size = UDim2.new(1, 0, 0, 0)
	steps.AutomaticSize = Enum.AutomaticSize.Y
	steps.LayoutOrder = 3
	local sl = Instance.new("UIListLayout")
	sl.FillDirection = Enum.FillDirection.Vertical
	sl.Padding = UDim.new(0, 4)
	sl.SortOrder = Enum.SortOrder.LayoutOrder
	sl.Parent = steps
	self.steps = steps

	local row = frame(shell, "Buttons", nil, 1)
	row.Size = UDim2.new(1, 0, 0, 38)
	row.LayoutOrder = 4
	local rl = Instance.new("UIListLayout")
	rl.FillDirection = Enum.FillDirection.Horizontal
	rl.HorizontalAlignment = Enum.HorizontalAlignment.Right
	rl.Padding = UDim.new(0, 10)
	rl.SortOrder = Enum.SortOrder.LayoutOrder
	rl.Parent = row

	local go = Theme.button(row, "primary", "")
	go.Name = "Go"
	go.TextScaled = false
	go.TextSize = 15
	go.Size = UDim2.new(0.42, 0, 1, 0)
	go.LayoutOrder = 1
	go.Visible = false
	go.MouseButton1Click:Connect(function()
		local act, key = self.action, self.key
		self:hide()
		if act and self.onAction then self.onAction(act, key) end
	end)
	self.go = go

	local close = Theme.button(row, "ghost", ShopKit.track("CLOSE"))
	close.Name = "Close"
	close.TextScaled = false
	close.TextSize = 15
	close.TextColor3 = C.INK
	close.Size = UDim2.new(0.26, 0, 1, 0)
	close.LayoutOrder = 2
	close.MouseButton1Click:Connect(function() self:hide() end)
	self.close = close

	self:_applyCanvas()
	local cam = workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(function() self:_applyCanvas() end)
	end
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or not shell.Visible then return end
		if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB then self:hide() end
	end)
	return self
end

function HowToCard:_applyCanvas()
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	local h = math.max(vp.Y, 1)
	local s = math.clamp(h / CANVAS_H, SCALE_MIN, SCALE_MAX)
	self.scale.Scale = s
	self.canvas.Size = UDim2.fromOffset(math.floor(vp.X / s), math.floor(h / s))
	-- a narrow (phone) screen gets a wider card
	self.shell.Size = if vp.X / math.max(vp.Y, 1) < 1.2 then UDim2.fromScale(0.92, 0) else UDim2.fromScale(0.36, 0)
end

--[[
	spec: kicker, title, steps { string }, key (the sku / id, for the action),
	action ("WARDROBE"…) + actionText (the button's word; no button without
	both, or without an onAction handler), seconds (auto-close; nil = never)
]]
function HowToCard:show(spec: any)
	if typeof(spec) ~= "table" or typeof(spec.steps) ~= "table" then return end
	self.token += 1
	local mine = self.token
	for _, c in ipairs(self.steps:GetChildren()) do
		if c:IsA("TextLabel") then c:Destroy() end
	end
	self.kicker.Text = Theme.tracked(string.upper(tostring(spec.kicker or "HOW TO USE")))
	self.title.Text = string.upper(tostring(spec.title or ""))
	self.title.Visible = self.title.Text ~= ""
	for i, s in ipairs(spec.steps) do
		local prefix = if #spec.steps > 1 then (tostring(i) .. "   ") else ""
		local t = line(self.steps, "MED", 16, C.INK, prefix .. tostring(s), i)
		t.Name = "Step" .. i
	end
	self.key = if typeof(spec.key) == "string" then spec.key else nil
	self.action = if typeof(spec.action) == "string" and typeof(spec.actionText) == "string" and self.onAction then spec.action else nil
	self.go.Visible = self.action ~= nil
	if self.action then self.go.Text = ShopKit.track(tostring(spec.actionText)) end
	self.shell.Visible = true
	if tonumber(spec.seconds) then
		task.delay(tonumber(spec.seconds) :: number, function()
			if self.token == mine then self:hide() end
		end)
	end
end

--[[
	The card for a sku or a cosmetic id, from Config.HOW_TO_USE. Returns
	false when there is nothing to say (no steps: the floor products). The
	button appears only if `canAct(action)` says that place can be opened
	from here (client/HowToUse.client sets it: the menu is up).
]]
function HowToCard:showFor(key: string): boolean
	local c = HowToUse and HowToUse.card(key) or nil
	if not c then return false end
	local word: string? = nil
	if c.action == "WARDROBE" then word = tostring(HTU.WARDROBE_BUTTON or "MY WARDROBE") end
	if word and self.canAct and not self.canAct(c.action) then word = nil end
	self:show({
		kicker = c.kicker, title = c.title, steps = c.steps, key = key,
		action = c.action, actionText = word,
	})
	return true
end

function HowToCard:hide()
	self.token += 1
	self.shell.Visible = false
	self.key = nil
	self.action = nil
end

function HowToCard:isShowing(): boolean
	return self.shell.Visible
end

-- one per client
local single: any = nil
function HowToCard.get(parent: Instance?): any
	if single and single.gui and single.gui.Parent then return single end
	local p = parent or Players.LocalPlayer:WaitForChild("PlayerGui")
	single = HowToCard.new(p)
	return single
end

return HowToCard
