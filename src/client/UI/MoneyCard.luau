--!strict
--[[
	MoneyCard — M1 (2026-10-05). One small, dismissible card at the bottom
	of the screen, carrying ONE real shop card (ShopKit.card, the same card
	the menu shop and the vending machine draw) under a kicker and a line:

	  THE FIRST-PURCHASE CARD   once per player, after their first survived
	                            day (server-decided), THE SIGNING BONUS
	  THE LEAVING DO            A ROUND FOR THE FLOOR, at the party

	No timer, no countdown, nothing flashing: CLOSE closes it. Navy panel,
	gold edge, white text (never grey for a value). Layout in Scale on a
	760-tall logical canvas with one UIScale (the MachinePanel pattern), so
	nothing is under 14 px at 1393 x 841.

	Plus a one-line toast (the queue: "Paid. You are next.").

	    local card = MoneyCard.new(playerGui)
	    card:show({ kicker = "...", line = "...", row = Config row, price = "99", onBuy = fn(sku) })
	    card:hide()
	    card:toast("text")
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Theme = require(script.Parent:WaitForChild("Theme"))
local ShopKit = require(script.Parent:WaitForChild("ShopKit"))
local HudQueue = require(script.Parent:WaitForChild("HudQueue")) -- ONE HUD (2026-10-15): the toast lane

local C = Theme.C
local CANVAS_H = 760
local SCALE_MIN, SCALE_MAX = 0.75, 1.60

local MoneyCard = {}
MoneyCard.__index = MoneyCard

local function frame(parent: Instance, name: string, colour: Color3?, transparency: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.BackgroundColor3 = colour or C.PANEL
	f.BackgroundTransparency = transparency or 0
	f.Parent = parent
	return f
end

function MoneyCard.new(parent: Instance)
	local self = setmetatable({}, MoneyCard)
	self.sku = nil :: string?
	self.toastToken = 0

	local gui = Theme.screenGui("BS_MoneyCard", 40)
	gui.Parent = parent
	self.gui = gui

	-- the logical canvas: never blocks a click outside the card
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
	shell.Position = UDim2.fromScale(0.5, 0.965)
	shell.Size = UDim2.fromScale(0.36, 0.36)
	shell.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = shell
	local edge = Instance.new("UIStroke")
	edge.Color = C.GOLD_DEEP
	edge.Thickness = 1.6
	edge.Parent = shell
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.05, 0)
	pad.PaddingBottom = UDim.new(0.05, 0)
	pad.PaddingLeft = UDim.new(0.04, 0)
	pad.PaddingRight = UDim.new(0.04, 0)
	pad.Parent = shell
	self.shell = shell

	local kicker = Theme.fixed(shell, "BOLD", 16, C.ACCENT, "")
	kicker.Size = UDim2.fromScale(0.75, 0.1)
	kicker.Position = UDim2.fromScale(0, 0)
	self.kicker = kicker

	local line = Theme.fixed(shell, "MED", 17, C.INK, "")
	line.Size = UDim2.fromScale(1, 0.12)
	line.Position = UDim2.fromScale(0, 0.11)
	line.TextWrapped = true
	self.line = line

	local close = Theme.button(shell, "ghost", ShopKit.track("CLOSE"))
	close.Name = "Close"
	close.TextScaled = false
	close.TextSize = 15
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.fromScale(1, -0.01)
	close.Size = UDim2.fromScale(0.22, 0.11)
	close.TextColor3 = C.INK
	close.MouseButton1Click:Connect(function() self:hide() end)
	self.close = close

	local slot = frame(shell, "Slot", nil, 1)
	slot.Position = UDim2.fromScale(0, 0.27)
	slot.Size = UDim2.fromScale(1, 0.73)
	self.slot = slot

	-- the toast: one line, top centre, gone after a few seconds
	local toast = Theme.fixed(canvas, "MED", 18, C.INK, "")
	toast.AnchorPoint = Vector2.new(0.5, 0)
	toast.Position = UDim2.fromScale(0.5, 0.11)
	toast.Size = UDim2.fromScale(0.42, 0.05)
	toast.TextXAlignment = Enum.TextXAlignment.Center
	toast.BackgroundColor3 = C.BG
	toast.BackgroundTransparency = 0.1
	toast.Visible = false
	local tc = Instance.new("UICorner")
	tc.CornerRadius = UDim.new(0, 10)
	tc.Parent = toast
	local ts = Instance.new("UIStroke")
	ts.Color = C.GOLD_DEEP
	ts.Thickness = 1.2
	ts.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ts.Parent = toast
	self.toastLabel = toast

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

function MoneyCard:_applyCanvas()
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	local h = math.max(vp.Y, 1)
	local s = math.clamp(h / CANVAS_H, SCALE_MIN, SCALE_MAX)
	self.scale.Scale = s
	self.canvas.Size = UDim2.fromOffset(math.floor(vp.X / s), math.floor(h / s))
	-- a narrow (phone) screen gets a wider card
	self.shell.Size = if vp.X / math.max(vp.Y, 1) < 1.2 then UDim2.fromScale(0.92, 0.34) else UDim2.fromScale(0.36, 0.36)
end

--[[
	spec: kicker, line, row (a Config.ROBUX row), price (string), onBuy(sku),
	state ("BUY" / "SOON" / "OWNED"; default from Config.robuxOnSale)
]]
function MoneyCard:show(spec: any)
	local row = spec.row
	if typeof(row) ~= "table" then return end
	for _, c in ipairs(self.slot:GetChildren()) do c:Destroy() end
	self.kicker.Text = Theme.tracked(string.upper(tostring(spec.kicker or "")))
	self.line.Text = tostring(spec.line or "")
	local sku = tostring(row.sku)
	self.sku = sku
	local state = spec.state or (if Config.robuxOnSale(row) then "BUY" else "SOON")
	local card, set = ShopKit.card(self.slot, {
		id = sku,
		title = tostring(row.name or sku),
		desc = tostring(row.desc or ""),
		note = typeof(row.note) == "string" and row.note or nil,
		eyebrow = if row.kind == "product" then "REPEATABLE" else "ONE-TIME",
		currency = "R$",
		value = tostring(spec.price or row.price or "?"),
		state = state,
		onClick = function()
			if spec.onBuy then spec.onBuy(sku) end
		end,
	})
	card.Size = UDim2.fromScale(1, 1)
	self.set = set
	self.shell.Visible = true
end

function MoneyCard:hide()
	self.shell.Visible = false
	self.sku = nil
end

function MoneyCard:isShowing(sku: string?): boolean
	return self.shell.Visible and (sku == nil or self.sku == sku)
end

function MoneyCard:toast(text: string, seconds: number?)
	-- ONE HUD (2026-10-15): the answer to your own press (not on sale, the
	-- floor is booked, "Paid. You are next.") is one line in the HUD's toast
	-- lane under the strip, not a line of its own at the bottom where the
	-- hotbar and the phone live
	if text ~= "" and HudQueue.toast(text, seconds or 4) then
		self.toastToken += 1
		self.toastLabel.Visible = false
		return
	end
	self.toastToken += 1
	local mine = self.toastToken
	self.toastLabel.Text = text
	self.toastLabel.Visible = text ~= ""
	task.delay(seconds or 4, function()
		if self.toastToken == mine then self.toastLabel.Visible = false end
	end)
end

return MoneyCard
