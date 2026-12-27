--!strict
--[[
	VendingPanel — THE VENDING MACHINE's menu (2026-10-11).

	The owner: "vending machines doesn't have a menu to buy things yet".
	There were two prompts on the machine (BUY A SNACK on E, which threw a
	random coloured block out of the flap, and PAY WITH ROBUX on F, which
	only existed while a product was on sale, so never). Now there is one
	prompt, BROWSE, and it opens this: what is in the machine, with
	pictures.

	  ┌ NOTHING IN HERE TOUCHES THE MARKET ─────────────────────────────┐
	  │ THE VENDING MACHINE                                              │
	  │ FREE · IT DROPS OUT OF THE FLAP                                  │
	  │ [ can  FREE ] [ crisps  FREE ] [ bar  FREE ]                     │
	  │ ROBUX · YOU KEEP IT IN YOUR HAND                                 │
	  │ [ art | A SNACK FROM THE MACHINE  [A1][A2][A3][B1][B2][B3] | R$ ]│
	  │ status line                                                      │
	  │                         [ ESC  CLOSE ]                           │
	  └──────────────────────────────────────────────────────────────────┘

	The free row is Config.VENDING_FREE (each drops its own Blender model);
	the Robux row is PROD_SNACK with its six labelled keys
	(Config.PURCHASES.SNACKS): press a key, then the price. NOT YET while
	the product is not on sale (STUDIO: FREE in Studio, the dev grant).

	V8 look (Theme.slab / paintSlab / textDrop / V8 palette); no gold (the
	picked key is the V8 "active" key). Everything in Scale, every label
	TextScaled under a UITextSizeConstraint (13 px floor); the panel keeps
	its shape with a UIAspectRatioConstraint. Pictures: ItemArt (the shop's
	card art, Config.ITEM_ART_MODEL VEND_* / PROD_SNACK), ShopKit's drawn
	stand-in until the model lands.

	Pixels only. Purchases.client owns the prompt, the remotes and the
	MarketplaceService call:

	    local panel = VendingPanel.new(playerGui)
	    panel.onFree = function(id) end      -- a free snack was pressed
	    panel.onPick = function(snackId) end -- a Robux snack key was pressed
	    panel.onBuy = function(sku) end      -- the price was pressed
	    panel.onClosed = function() end
	    panel:setOpen(true) / panel:isOpen() / panel:say(text, tone) / panel:paint()
]]

local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local RobuxPrice = require(Shared:WaitForChild("RobuxPrice")) :: any
local Theme = require(script.Parent:WaitForChild("Theme")) :: any
local ShopKit = require(script.Parent:WaitForChild("ShopKit")) :: any
local ItemArt = require(script.Parent:WaitForChild("ItemArt")) :: any
local InputHints = require(script.Parent:WaitForChild("InputHints")) :: any
local Screen = require(script.Parent:WaitForChild("Screen")) :: any -- PHONE: compact rule + probe emulation
local PromptGate = require(script.Parent:WaitForChild("PromptGate")) :: any -- PRELIVE (2026-10-22)

local V8 = Theme.V8
local WHITE = Color3.new(1, 1, 1)
local SOFT, MUTE = V8.SOFT, V8.MUTE
local GOOD = Color3.fromRGB(94, 242, 154)
local WARN = Color3.fromRGB(255, 170, 110)
local HEAVY: Font = Theme.FACE.TONE_X
local BOLD: Font = Theme.FACE.TONE_B
local BODY: Font = Theme.FACE.TONE_M
local IS_STUDIO = RunService:IsStudio()
local CLOSE_ACTION = "BS_VendingClose"
local MIN_PX = 13

local VendingPanel = {}
VendingPanel.__index = VendingPanel

-- CORNERS (2026-10-18): the live panel, for the corner probe (UI/CornerProbe)
local current: any = nil
function VendingPanel.get(): any
	return current
end
-- (2026-10-21) the corner probe builds its own panel; it puts the live one back here
function VendingPanel._setCurrent(p: any)
	current = p
end

local function frame(parent: Instance, name: string): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.BackgroundTransparency = 1
	f.Parent = parent
	return f
end

-- a TextScaled label that can neither overflow nor shrink under the floor
local function text(parent: Instance, name: string, str: string, colour: Color3, face: Font, maxPx: number,
	align: Enum.TextXAlignment?): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.BorderSizePixel = 0
	t.FontFace = face
	t.TextColor3 = colour
	t.Text = str
	t.TextScaled = true
	t.TextWrapped = true
	t.TextXAlignment = align or Enum.TextXAlignment.Left
	t.TextYAlignment = Enum.TextYAlignment.Center
	t.ZIndex = 4
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = maxPx
	c.MinTextSize = MIN_PX
	c.Parent = t
	t.Parent = parent
	return t
end

-- a slab button: the cell (a TextButton, the thing that is pressed and
-- selected on a pad) and its face, which carries the text
local function slabButton(parent: Instance, name: string, fill: string): (TextButton, Frame)
	local b = Instance.new("TextButton")
	b.Name = name
	b.AutoButtonColor = false
	b.Text = ""
	b.BorderSizePixel = 0
	b.ZIndex = 3
	b.Parent = parent
	local face = Theme.slab(b, fill, 12)
	Theme.slabPress(b, face)
	return b, face
end

local function setSlabText(face: Instance, colour: Color3)
	for _, d in ipairs(face:GetDescendants()) do
		if d:IsA("TextLabel") and not string.find(d.Name, "Drop") then d.TextColor3 = colour end
	end
end

-- the picture: ItemArt when it has one, ShopKit's drawn stand-in until then
local function picture(parent: Instance, artId: string)
	local holder = frame(parent, "Art")
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromScale(1, 1)
	holder.ZIndex = 4
	local stand = ShopKit.placeholderArt(holder, artId, "tool")
	stand.ZIndex = 4
	pcall(ItemArt.attach, holder, artId, function(_pic)
		stand.Visible = false
	end)
	return holder
end

function VendingPanel.new(parent: Instance)
	local self = setmetatable({}, VendingPanel)
	self.open = false
	self.onFree = nil :: ((string) -> ())?
	self.onPick = nil :: ((string) -> ())?
	self.onBuy = nil :: ((string) -> ())?
	self.onClosed = nil :: (() -> ())?
	self.keys = {} :: { [string]: { b: TextButton, face: Frame } }
	self.chosen = nil :: string?
	self.snackRow = Config.robuxBySku("PROD_SNACK")

	local gui = Theme.screenGui("BS_Vending", 35)
	gui.Enabled = false
	gui.Parent = parent
	self.gui = gui

	-- PHONE (2026-10-11): the scrim is the full-screen root, so a probe's
	-- BS_EmulateViewport (UI/Screen) lays the panel out as on a phone
	local scrim = Instance.new("Frame")
	scrim.Name = "Scrim"
	scrim.BorderSizePixel = 0
	scrim.BackgroundColor3 = Color3.fromRGB(5, 8, 15)
	scrim.BackgroundTransparency = 0.55
	scrim.Size = UDim2.fromScale(1, 1)
	scrim.Parent = gui
	-- REAL DEVICE (2026-10-21), the new UI language: the menu's own navy
	-- fade over the room (lighter at the top), not a flat near-black
	scrim.BackgroundColor3 = Color3.fromRGB(10, 18, 34)
	scrim.BackgroundTransparency = 0
	do
		local g = Instance.new("UIGradient")
		g.Name = "Fade"
		g.Rotation = 90
		g.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(0.6, 0.32), NumberSequenceKeypoint.new(1, 0.2),
		})
		g.Parent = scrim
	end
	self.scrim = scrim
	Screen.fitRoot(gui, scrim)
	Screen.fullBleed(scrim) -- REAL DEVICE (2026-10-21): past every screen edge
	Screen.onChanged(gui, function() self:_fit() end)

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.52)
	panel.Size = UDim2.fromScale(0.62, 0.78)   -- the aspect constraint picks the binding side
	panel.Active = true
	panel.Parent = scrim
	self.panel = panel
	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = 0.98
	ar.Parent = panel
	local face = Theme.slab(panel, "panel", 16, 3)

	local body = frame(face, "Body")
	body.Position = UDim2.fromScale(0.05, 0.04)
	body.Size = UDim2.fromScale(0.9, 0.92)

	-- ── the head ──
	local kicker = text(body, "Kicker", Theme.tracked("NOTHING IN HERE TOUCHES THE MARKET"),
		MUTE, HEAVY, 14)
	kicker.Size = UDim2.fromScale(1, 0.04)
	local title = text(body, "Title", "THE VENDING MACHINE", WHITE, HEAVY, 40)
	title.Position = UDim2.fromScale(0, 0.045)
	title.Size = UDim2.fromScale(1, 0.085)
	-- (REAL DEVICE 2026-10-21: no drop shadow; the menu's headings are flat white)

	-- ── FREE ──
	local freeCap = text(body, "FreeCap", Theme.tracked("FREE · IT DROPS OUT OF THE FLAP"), SOFT, HEAVY, 15)
	freeCap.Position = UDim2.fromScale(0, 0.155)
	freeCap.Size = UDim2.fromScale(1, 0.04)
	local freeRow = frame(body, "Free")
	freeRow.Position = UDim2.fromScale(0, 0.205)
	freeRow.Size = UDim2.fromScale(1, 0.36)
	local fl = Instance.new("UIListLayout")
	fl.FillDirection = Enum.FillDirection.Horizontal
	fl.HorizontalAlignment = Enum.HorizontalAlignment.Center
	fl.Padding = UDim.new(0.035, 0)
	fl.SortOrder = Enum.SortOrder.LayoutOrder
	fl.Parent = freeRow
	self.firstFree = nil :: TextButton?
	for i, r in ipairs(Config.VENDING_FREE or {}) do
		local id = tostring(r.id)
		local b, f = slabButton(freeRow, "Free_" .. id, "tile")
		b.LayoutOrder = i
		b.Size = UDim2.fromScale(0.31, 1)
		if i == 1 then self.firstFree = b end
		local artBox = frame(f, "ArtBox")
		artBox.AnchorPoint = Vector2.new(0.5, 0)
		artBox.Position = UDim2.fromScale(0.5, 0.05)
		artBox.Size = UDim2.fromScale(0.86, 0.55)
		local sq = Instance.new("UIAspectRatioConstraint")
		sq.AspectRatio = 1
		sq.Parent = artBox
		picture(artBox, tostring(r.art or id))
		-- the price, as a small green key on the picture's corner
		local tag = frame(f, "Free")
		tag.AnchorPoint = Vector2.new(1, 0)
		tag.Position = UDim2.fromScale(0.95, 0.04)
		tag.Size = UDim2.fromScale(0.42, 0.13)
		tag.ZIndex = 5
		-- REAL DEVICE (2026-10-21): a quiet navy chip with green words, not
		-- a loud green key (the price key is the only filled thing in a tile)
		local tf = Theme.slab(tag, "navy", 8, 0)
		local tt = text(tf, "Text", "FREE", GOOD, HEAVY, 15, Enum.TextXAlignment.Center)
		tt.Size = UDim2.fromScale(1, 1)
		tt.ZIndex = 6
		local name = text(f, "Name", string.upper(tostring(r.name or id)), WHITE, HEAVY, 18, Enum.TextXAlignment.Center)
		name.Position = UDim2.fromScale(0.05, 0.63)
		name.Size = UDim2.fromScale(0.9, 0.16)		local line = text(f, "Line", tostring(r.line or ""), SOFT, BODY, 15, Enum.TextXAlignment.Center)
		line.Position = UDim2.fromScale(0.05, 0.8)
		line.Size = UDim2.fromScale(0.9, 0.14)
		b.MouseButton1Click:Connect(function()
			if self.onFree then self.onFree(id) end
		end)
	end

	-- ── ROBUX ──
	local paidCap = text(body, "PaidCap", Theme.tracked("ROBUX · YOU KEEP IT IN YOUR HAND"), SOFT, HEAVY, 15)
	paidCap.Position = UDim2.fromScale(0, 0.59)
	paidCap.Size = UDim2.fromScale(1, 0.04)
	local paid = frame(body, "Paid")
	paid.Position = UDim2.fromScale(0, 0.64)
	paid.Size = UDim2.fromScale(1, 0.25)
	local pf = Theme.slab(paid, "tile", 14)
	local pArt = frame(pf, "ArtBox")
	pArt.AnchorPoint = Vector2.new(0, 0.5)
	pArt.Position = UDim2.fromScale(0.025, 0.5)
	pArt.Size = UDim2.fromScale(0.2, 0.84)
	local psq = Instance.new("UIAspectRatioConstraint")
	psq.AspectRatio = 1
	psq.Parent = pArt
	picture(pArt, "PROD_SNACK")
	local pName = text(pf, "Name", string.upper(tostring(self.snackRow and self.snackRow.name or "A Snack From The Machine")),
		WHITE, HEAVY, 18)
	pName.Position = UDim2.fromScale(0.25, 0.08)
	pName.Size = UDim2.fromScale(0.47, 0.22)
	-- the six labelled keys (a keypad: the names would not fit six across)
	local pad = frame(pf, "Keys")
	pad.Position = UDim2.fromScale(0.25, 0.36)
	pad.Size = UDim2.fromScale(0.47, 0.32)
	local gl = Instance.new("UIGridLayout")
	gl.CellSize = UDim2.fromScale(0.15, 1)
	gl.CellPadding = UDim2.fromScale(0.02, 0)
	gl.SortOrder = Enum.SortOrder.LayoutOrder
	gl.Parent = pad
	for i, s in ipairs((Config.PURCHASES or {}).SNACKS or {}) do
		local id = tostring(s.id)
		local b, f = slabButton(pad, "Key_" .. id, "navy")
		b.LayoutOrder = i
		local kt = text(f, "Text", id, WHITE, HEAVY, 17, Enum.TextXAlignment.Center)
		kt.Size = UDim2.fromScale(1, 1)
		self.keys[id] = { b = b, face = f }
		b.MouseButton1Click:Connect(function()
			self:choose(id)
			if self.onPick then self.onPick(id) end
		end)
		-- PHONE: 37-46 px keys; the pad makes them a thumb on touch
		InputHints.hitPad(b, function()
			self:choose(id)
			if self.onPick then self.onPick(id) end
		end)
	end
	local picked = text(pf, "Picked", "", SOFT, BOLD, 15)
	picked.Position = UDim2.fromScale(0.25, 0.72)
	picked.Size = UDim2.fromScale(0.47, 0.2)
	self.picked = picked

	local buy, bf = slabButton(pf, "Buy", "robux")
	buy.AnchorPoint = Vector2.new(1, 0.5)
	buy.Position = UDim2.fromScale(0.97, 0.5)
	buy.Size = UDim2.fromScale(0.22, 0.56)
	local bt = text(bf, "Text", "", WHITE, HEAVY, 20, Enum.TextXAlignment.Center)
	bt.Size = UDim2.fromScale(0.9, 1)
	bt.Position = UDim2.fromScale(0.05, 0)
	self.buy, self.buyFace, self.buyText = buy, bf, bt
	buy.MouseButton1Click:Connect(function()
		if self.onBuy then self.onBuy("PROD_SNACK") end
	end)

	-- ── status, and the way out ──
	local status = text(body, "Status", "", WHITE, BOLD, 16, Enum.TextXAlignment.Center)
	status.Position = UDim2.fromScale(0, 0.9)
	status.Size = UDim2.fromScale(1, 0.04)
	self.status = status

	local close, cf = slabButton(body, "Close", "navy")
	close.AnchorPoint = Vector2.new(0.5, 0)
	close.Position = UDim2.fromScale(0.5, 0.945)
	close.Size = UDim2.fromScale(0.34, 0.06)
	local ct = text(cf, "Text", "", WHITE, HEAVY, 17, Enum.TextXAlignment.Center)
	ct.Size = UDim2.fromScale(1, 1)
	InputHints.bindText(ct, "CLOSE", Theme.tracked("CLOSE"), true)   -- ESC / B / nothing on touch
	close.MouseButton1Click:Connect(function() self:setOpen(false) end)
	InputHints.hitPad(close, function() self:setOpen(false) end)

	--[[
		PHONE (2026-10-11). The panel is a near-square that takes 78% of the
		screen's height: on a 390-tall phone that is 300 px for the whole
		machine, so every label sat on its 13 px floor in a box half that
		tall (the title ran into the kicker, the captions wrapped), the six
		snack keys were 22 px and CLOSE 17. Compact (UI/Screen's rule) uses
		the landscape screen instead: a wide panel, the free row on the left,
		the Robux snack as a column on the right with its keys in a 3 x 2 pad
		and the price key under them, CLOSE a thumb tall. `geo` holds both
		layouts; the desktop one is read back from what was just built, so it
		cannot drift from the authored numbers above.
	]]
	local compactGeo: { [GuiObject]: { UDim2 } } = {
		[panel] = { UDim2.fromScale(0.5, 0.56), UDim2.fromScale(0.86, 0.8) },
		[body] = { UDim2.fromScale(0.035, 0.05), UDim2.fromScale(0.93, 0.9) },
		[kicker] = { UDim2.fromScale(0, 0), UDim2.fromScale(0.6, 0.07) },
		[title] = { UDim2.fromScale(0, 0.07), UDim2.fromScale(0.6, 0.13) },
		[freeCap] = { UDim2.fromScale(0, 0.24), UDim2.fromScale(0.5, 0.06) },
		[freeRow] = { UDim2.fromScale(0, 0.31), UDim2.fromScale(0.5, 0.49) },
		[paidCap] = { UDim2.fromScale(0.53, 0.24), UDim2.fromScale(0.47, 0.06) },
		[paid] = { UDim2.fromScale(0.53, 0.31), UDim2.fromScale(0.47, 0.49) },
		[pad] = { UDim2.fromScale(0.06, 0.22), UDim2.fromScale(0.88, 0.34) },
		[picked] = { UDim2.fromScale(0.06, 0.04), UDim2.fromScale(0.88, 0.15) },
		[buy] = { UDim2.fromScale(0.5, 0.97), UDim2.fromScale(0.88, 0.34) },
		[status] = { UDim2.fromScale(0, 0.81), UDim2.fromScale(1, 0.06) },
		[close] = { UDim2.fromScale(0.5, 0.88), UDim2.fromScale(0.3, 0.12) },
	}
	self.geo = {}
	for inst, g in pairs(compactGeo) do
		self.geo[inst] = { desk = { inst.Position, inst.Size, inst.AnchorPoint }, compact = g }
	end
	-- the keys stay one row of six, a thumb tall; the art and the generic name
	-- go on a phone and the picked snack's line takes the name's place
	self.keyGrid = { gl = gl, desk = { gl.CellSize, gl.CellPadding }, compact = { UDim2.fromScale(0.155, 1), UDim2.fromScale(0.014, 0) } }
	self.pName = pName
	self.arC = ar
	self.pArt = pArt
	self.buyAnchor = buy.AnchorPoint
	self:_fit()

	local first = (((Config.PURCHASES or {}).SNACKS or {})[1] or {}).id
	if first then self:choose(tostring(first)) end
	RobuxPrice.onChanged(function(sku)
		if sku == "PROD_SNACK" and self.open then self:paint() end
	end)
	current = self
	return self
end

-- the picked key turns into the V8 "active" key; the rest stay navy
function VendingPanel:choose(id: string)
	self.chosen = id
	for kid, k in pairs(self.keys) do
		local on = kid == id
		Theme.slabActive(k.face, on)
		setSlabText(k.face, if on then V8.activeInk() else WHITE)
	end
	local name = ""
	for _, s in ipairs((Config.PURCHASES or {}).SNACKS or {}) do
		if tostring(s.id) == id then name = string.upper(tostring(s.name)) end
	end
	self.picked.Text = ("%s · %s"):format(id, name)
end

-- the price key: live price while on sale, STUDIO: FREE in Studio, else NOT YET
function VendingPanel:paint()
	local row = self.snackRow
	local live = row ~= nil and Config.robuxOnSale(row)
	if live then
		self.buyText.Text = "R$ " .. RobuxPrice.text(row)
		Theme.paintSlab(self.buyFace, "robux")
	elseif IS_STUDIO then
		self.buyText.Text = "STUDIO: FREE"
		Theme.paintSlab(self.buyFace, "robux")
	else
		self.buyText.Text = "NOT YET"
		Theme.paintSlab(self.buyFace, "owned")
	end
end

function VendingPanel:say(str: string, tone: string?)
	self.status.Text = str
	self.status.TextColor3 = if tone == "good" then GOOD elseif tone == "warn" then WARN else WHITE
end

-- The root follows the (emulated) screen; the panel takes its compact or
-- desktop layout (see `geo` in VendingPanel.new).
function VendingPanel:_fit()
	Screen.fitRoot(self.gui, self.scrim)
	if not self.geo then return end
	local compact = Screen.isCompact(self.gui)
	for inst, g in pairs(self.geo) do
		if compact then
			inst.Position, inst.Size = g.compact[1], g.compact[2]
			-- the price key sits on its centre-bottom in the column
			if inst == self.buy then inst.AnchorPoint = Vector2.new(0.5, 1) end
			if inst == self.panel then inst.AnchorPoint = Vector2.new(0.5, 0.5) end
		else
			inst.Position, inst.Size, inst.AnchorPoint = g.desk[1], g.desk[2], g.desk[3]
		end
	end
	local kg = self.keyGrid
	kg.gl.CellSize = if compact then kg.compact[1] else kg.desk[1]
	kg.gl.CellPadding = if compact then kg.compact[2] else kg.desk[2]
	-- a wide panel on a phone: the aspect lock would fold it back square
	local vp = Screen.viewport(self.gui)
	self.arC.AspectRatio = if compact then (vp.X * 0.86) / math.max(vp.Y * 0.8, 1) else 0.98
	self.pArt.Visible = not compact
	self.pName.Visible = not compact
	-- the phone floor is 11 px (13 at desktop): "A CHOCOLATE BAR" is two
	-- lines in a 100-px tile and 2 x 13 did not fit its box
	for _, d in ipairs(self.panel:GetDescendants()) do
		if d:IsA("UITextSizeConstraint") and (d.MinTextSize == MIN_PX or d.MinTextSize == 11) then
			d.MinTextSize = if compact then 11 else MIN_PX
		end
	end
end

function VendingPanel:isOpen(): boolean
	return self.open
end

function VendingPanel:setOpen(on: boolean)
	if self.open == on then return end
	self.open = on
	self.gui.Enabled = on
	--[[
		REAL DEVICE (2026-10-21), gameplay's flag: pad B closed the panel AND
		fired SHAKE IT (a ProximityPrompt on B: a CAS sink does not reach
		prompts), and E, which also closes it, is BROWSE's own key. While the
		panel is open no prompt listens; they come back a beat after it
		closes, once the closing press is over.
	]]
	-- PRELIVE (2026-10-22): through PromptGate, the one ref-counted switch
	if on then
		PromptGate.hold("vending")
	else
		PromptGate.release("vending", 0.3)
	end
	if on then
		self:_fit()
		self:paint()
		self:say("")
		-- Escape, Backspace, E (the prompt's own key) and B on a pad close
		-- it; High priority so Backspace does not also put the held item away
		ContextActionService:BindActionAtPriority(CLOSE_ACTION, function(_, st)
			if st ~= Enum.UserInputState.Begin then return Enum.ContextActionResult.Pass end
			self:setOpen(false)
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value,
			Enum.KeyCode.Escape, Enum.KeyCode.Backspace, Enum.KeyCode.E, Enum.KeyCode.ButtonB)
		InputHints.focus(self.gui, function() return self.firstFree end)
	else
		ContextActionService:UnbindAction(CLOSE_ACTION)
		InputHints.unfocus(self.gui)
		if self.onClosed then task.spawn(self.onClosed) end
	end
end

return VendingPanel
