--!strict
--[[
	Stunts (client) — the button for your once-a-day bit, and the two things
	it can put on everybody's screen.

	The server (Services/Stunts.luau) decides everything: whether you have a
	stunt equipped, whether you have used it today, whether the market is
	open, which of the six PA lines was read. This file only ASKS, and draws
	what it is told. It keeps no ledger of its own; the chip shows what the
	last `state` packet said and nothing else, so it cannot drift from the
	truth by guessing.

	THREE PIECES

	  THE CHIP     under the Bank/Heat rail, left edge. Shown only during
	               TRADING and only if a stunt is equipped. A gold key box
	               with the key in it, the slot label in DIM ("ONCE A DAY" —
	               grey the label), and the stunt's name in white (never grey
	               the value). Used, the box goes to an outline and the label
	               says DONE FOR TODAY. Clickable, so it works on touch.

	  THE CHOOSER  for the PA only. Six lines the player did not write, one
	               button each. Picking one sends only its NUMBER — the words
	               come from the server's copy, so a client cannot put its own
	               text on the floor. Esc or the key again closes it.

	  THE BANNER   the PA as everybody sees it, and the line that says who
	               tipped the waiter. It slides down from the TOP edge, holds
	               and slides back up — the tannoy clicking on — with a
	               speaker built from frames, "OFFICE PA", the line in quotes
	               and ON BEHALF OF <NAME> (see the banner section; it was a
	               bottom-centre subtitle box until 2026-09-29). There is
	               deliberately NO SOUND. A PA chime is the kind of sound that
	               gets mistaken for the lift ding, and the ding means an
	               arrest (DESIGN_SYSTEM §6).

	LAYERS
	  The chip is at DisplayOrder 9, above the HUD and the alert overlay (5
	  and 8) and UNDER the trading terminal (20): it is a readout, and when
	  the terminal is up the terminal is the screen. The key still works from
	  the terminal. The chooser and the banner are at 21, over the terminal,
	  because a PA the person at their desk cannot see did not happen.

	SIZE
	  Same logical canvas as Alerts: ~900 tall, scaled by viewport height, so
	  a TextSize here is a logical size. Nothing in this file is below 16,
	  which is 14.95px at 1393x841 (scale 841/900 = 0.934). No TextScaled
	  anywhere — every size is fixed, so there is no TextWrapped/TextScaled
	  ordering trap to fall into and no label can shrink itself under the
	  floor. Measuring in the 800x600 headless window: that canvas clamps to
	  0.75, so multiply TextBounds.Y by (841/900)/0.75 to get her pixels.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local UI = script.Parent:WaitForChild("UI")
local Theme = require(UI:WaitForChild("Theme"))
local InputHints = require(UI:WaitForChild("InputHints")) -- S4: touch / gamepad
local HudQueue = require(UI:WaitForChild("HudQueue")) -- MOBILE HUD (2026-10-14): the PA goes to the phone on a phone
local Screen = require(UI:WaitForChild("Screen")) -- ONE HUD (2026-10-15): the canvas, centred and emulation-aware
local C = Theme.C
local FACE = Theme.FACE

local ST = (Config :: any).STUNTS or {}

local KEY: Enum.KeyCode = Enum.KeyCode.G
do
	local name = ST.KEY
	if typeof(name) == "string" then
		local ok, code = pcall(function() return (Enum.KeyCode :: any)[name] end)
		if ok and typeof(code) == "EnumItem" then KEY = code :: any end
	end
end
local KEY_LABEL = string.upper(KEY.Name)
-- S4: the chip's key box names this device's button — G, RB on a pad, TAP
-- on touch (the chip is the button there)
local PAD_KEY = Enum.KeyCode.ButtonR1
local function keyLabel(): string
	if InputHints.isTouch() then return "TAP" end
	if InputHints.isGamepad() then return InputHints.keyName(PAD_KEY) end
	return KEY_LABEL
end

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local Request = Remotes.get("StuntRequest")
local Event = Remotes.get("StuntEvent")

-- ─────────────────────────────────────────────────────────────────────
-- canvas
-- ─────────────────────────────────────────────────────────────────────
local CANVAS_H = 900
local CANVAS_MIN, CANVAS_MAX = 0.75, 2.00

local function canvas(gui: ScreenGui): Frame
	local root = Theme.group(gui, "Canvas")
	local scale = Instance.new("UIScale")
	scale.Parent = root
	local function fit()
		-- ONE HUD (2026-10-15): the camera, or a probe's emulated screen
		local vp = Screen.viewport(gui)
		local s = math.clamp(vp.Y / CANVAS_H, CANVAS_MIN, CANVAS_MAX)
		scale.Scale = s
		root.Size = UDim2.fromOffset(math.floor(vp.X / s), math.floor(vp.Y / s))
		-- ONE HUD (2026-10-15): OFF-CENTRE class (MOBILE_HUD_BRIEF): pinned by
		-- its centre, not top-left, so a canvas that does not match the gui's
		-- area grows or shrinks evenly instead of sliding (Alerts _fitCanvas).
		-- Under a probe, the emulated screen's centre.
		local e = Screen.emulated(gui)
		root.AnchorPoint = Vector2.new(0.5, 0.5)
		root.Position = if e then UDim2.fromOffset(e.X / 2, e.Y / 2) else UDim2.fromScale(0.5, 0.5)
	end
	fit()
	-- the window, the camera, a probe's emulation, the notch, the input mode
	Screen.onChanged(gui, fit)
	return root
end

local lowGui = Theme.screenGui("BS_Stunts", 9)
lowGui.Parent = playerGui
local low = canvas(lowGui)

local topGui = Theme.screenGui("BS_StuntsTop", 21)
topGui.Parent = playerGui
local top = canvas(topGui)

-- Fixed-size text. `size` is logical; 16 is the smallest used anywhere.
local function text(parent: Instance, face: Font, size: number, colour: Color3, str: string): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.BorderSizePixel = 0
	t.FontFace = face
	t.TextSize = size
	t.TextColor3 = colour
	t.Text = str
	t.TextWrapped = false
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextYAlignment = Enum.TextYAlignment.Center
	t.TextTruncate = Enum.TextTruncate.AtEnd
	t.Parent = parent
	return t
end

-- ─────────────────────────────────────────────────────────────────────
-- state, straight off the last packet
-- ─────────────────────────────────────────────────────────────────────
local state = {
	stunt = nil :: string?,
	name = "",
	trading = false,
	armed = false,
	lines = {} :: { string },
}

-- ─────────────────────────────────────────────────────────────────────
-- THE CHIP
-- ─────────────────────────────────────────────────────────────────────
-- Under the rail: HUDPanel's Bank + Heat cards end ~240 real px down at
-- 841 tall (inset included), which is ~257 logical. 290 clears it.
local CHIP_W, CHIP_H = 290, 60

local chip = Instance.new("TextButton")
chip.Name = "StuntChip"
chip.Text = ""
chip.AutoButtonColor = false
chip.BackgroundColor3 = C.PANEL
chip.BackgroundTransparency = 0.12
chip.BorderSizePixel = 0
chip.Size = UDim2.fromOffset(CHIP_W, CHIP_H)
chip.Position = UDim2.fromOffset(14, 290)
chip.Visible = false
chip.Parent = low
Theme.corner(chip, 10)
local chipEdge = Theme.stroke(chip, C.GOLD_DEEP, 1.6)

local keyBox = Instance.new("Frame")
keyBox.Name = "Key"
keyBox.BorderSizePixel = 0
keyBox.Size = UDim2.fromOffset(40, 40)
keyBox.Position = UDim2.fromOffset(10, 10)
keyBox.BackgroundColor3 = C.ACCENT
keyBox.Parent = chip
Theme.corner(keyBox, 8)
local keyEdge = Theme.stroke(keyBox, C.ACCENT, 1.2)
local keyTxt = text(keyBox, FACE.NUMB, 20, C.GOLD_INK, KEY_LABEL)
keyTxt.Size = UDim2.fromScale(1, 1)
keyTxt.TextXAlignment = Enum.TextXAlignment.Center

local chipCap = text(chip, FACE.MED, 16, C.DIM, "ONCE A DAY")
chipCap.Size = UDim2.fromOffset(CHIP_W - 70, 18)
chipCap.Position = UDim2.fromOffset(62, 9)

local chipName = text(chip, FACE.BOLD, 19, C.INK, "")
chipName.Size = UDim2.fromOffset(CHIP_W - 70, 24)
chipName.Position = UDim2.fromOffset(62, 28)

local flashToken = 0
local flashUntil = 0   -- while a refusal is showing, a state packet leaves the label alone

local function drawChip()
	chip.Visible = state.trading and state.stunt ~= nil
	chipName.Text = state.name
	if state.armed then
		keyBox.BackgroundColor3 = C.ACCENT
		keyBox.BackgroundTransparency = 0
		keyEdge.Color = C.ACCENT
		keyTxt.Text = keyLabel() -- S4
		keyTxt.TextColor3 = C.GOLD_INK
		chipEdge.Color = C.GOLD_DEEP
	else
		keyBox.BackgroundColor3 = C.PANEL
		keyBox.BackgroundTransparency = 0
		keyEdge.Color = C.LINE
		keyTxt.Text = "—"
		keyTxt.TextColor3 = C.DIM
		chipEdge.Color = C.LINE
	end
	if os.clock() >= flashUntil then
		chipCap.Text = if state.armed then "ONCE A DAY" else "DONE FOR TODAY"
		chipCap.TextColor3 = C.DIM
	end
end

-- S4: the chip sits under the HUD rail on the LEFT, which on a phone is the
-- thumbstick's zone (a thumb landing there fired the stunt). On touch it moves
-- to the same height on the right edge, clear of the jump button.
local function placeChip()
	if InputHints.isTouch() then
		chip.AnchorPoint = Vector2.new(1, 0)
		chip.Position = UDim2.new(1, -14, 0, 290)
	else
		chip.AnchorPoint = Vector2.new(0, 0)
		chip.Position = UDim2.fromOffset(14, 290)
	end
end
placeChip()
InputHints.onChanged(function()
	placeChip()
	drawChip()
end)

-- A refusal replaces the label for a moment. The reason is information, so
-- it is drawn in white, then the label goes back to being a label.
local function flash(reason: string)
	flashToken += 1
	local mine = flashToken
	flashUntil = os.clock() + 2.6
	chipCap.Text = reason
	chipCap.TextColor3 = C.INK
	task.delay(2.6, function()
		if flashToken == mine then
			flashUntil = 0
			drawChip()
		end
	end)
end

-- ─────────────────────────────────────────────────────────────────────
-- THE CHOOSER
-- ─────────────────────────────────────────────────────────────────────
-- 60 / 640 (were 52 / 580): the six lines are sentences of up to ~100
-- characters, and at 17px Gotham that is two full lines — they need the room.
local ROW_H, ROW_GAP = 60, 6
local PICK_W = 640
local HEAD_H = 80

local chooser = Theme.panel(top, "PAChooser")
chooser.AnchorPoint = Vector2.new(0.5, 0.5)
chooser.Position = UDim2.fromScale(0.5, 0.5)
chooser.BackgroundTransparency = 0.04
chooser.Visible = false
chooser.ZIndex = 5
do
	local s = chooser:FindFirstChildOfClass("UIStroke")
	if s then
		s.Color = C.GOLD_DEEP
		s.Thickness = 2
	end
end

local pickKicker = text(chooser, FACE.MED, 16, C.DIM, "THE OFFICE PA")
pickKicker.Size = UDim2.fromOffset(PICK_W - 32, 18)
pickKicker.Position = UDim2.fromOffset(16, 14)
pickKicker.ZIndex = 6

local pickTitle = text(chooser, FACE.BOLD, 22, C.INK, "PICK A LINE. IT GOES OUT UNDER YOUR NAME.")
pickTitle.Size = UDim2.fromOffset(PICK_W - 32, 28)
pickTitle.Position = UDim2.fromOffset(16, 36)
pickTitle.ZIndex = 6

local rows: { TextButton } = {}
local cancel: TextButton
local hint: TextLabel

local chooserOpen = false
local CLOSE_ACTION = "BS_StuntChooserClose"

local function closeChooser()
	if not chooserOpen then return end
	chooserOpen = false
	chooser.Visible = false
	ContextActionService:UnbindAction(CLOSE_ACTION)
	InputHints.unfocus(chooser) -- S4
end

local function pick(i: number)
	closeChooser()
	Request:FireServer({ action = "fire", line = i })
end

local function buildRows()
	for _, r in ipairs(rows) do r:Destroy() end
	table.clear(rows)
	local lines = state.lines
	for i, line in ipairs(lines) do
		local b = Instance.new("TextButton")
		b.Name = "Line" .. i
		b.Text = ""
		b.AutoButtonColor = false
		b.BackgroundColor3 = C.FIELD
		b.BorderSizePixel = 0
		b.Size = UDim2.fromOffset(PICK_W - 32, ROW_H)
		b.Position = UDim2.fromOffset(16, HEAD_H + (i - 1) * (ROW_H + ROW_GAP))
		b.ZIndex = 6
		b.Parent = chooser
		Theme.corner(b, 8)
		local edge = Theme.stroke(b, C.LINE, 1.2)

		local n = text(b, FACE.NUMB, 18, C.ACCENT, tostring(i))
		n.Size = UDim2.fromOffset(28, ROW_H)
		n.Position = UDim2.fromOffset(12, 0)
		n.TextXAlignment = Enum.TextXAlignment.Center
		n.ZIndex = 7

		local t = text(b, FACE.BODY, 17, C.INK, line)
		t.TextTruncate = Enum.TextTruncate.None
		t.TextWrapped = true
		t.Size = UDim2.fromOffset(PICK_W - 32 - 56, ROW_H - 8)
		t.Position = UDim2.fromOffset(46, 4)
		t.ZIndex = 7

		b.MouseEnter:Connect(function()
			edge.Color = C.ACCENT
			TweenService:Create(b, Theme.TWEEN.FAST, { BackgroundColor3 = C.GOLD_WASH }):Play()
		end)
		b.MouseLeave:Connect(function()
			edge.Color = C.LINE
			TweenService:Create(b, Theme.TWEEN.FAST, { BackgroundColor3 = C.FIELD }):Play()
		end)
		b.Activated:Connect(function() pick(i) end)
		table.insert(rows, b)
	end

	local footY = HEAD_H + #lines * (ROW_H + ROW_GAP) + 4
	chooser.Size = UDim2.fromOffset(PICK_W, footY + 36 + 16)
	cancel.Position = UDim2.fromOffset(PICK_W - 16 - 130, footY)
	hint.Position = UDim2.fromOffset(16, footY)
end

cancel = Instance.new("TextButton")
cancel.Name = "Cancel"
cancel.Text = "CANCEL"
cancel.FontFace = FACE.BOLD
cancel.TextSize = 18
cancel.TextColor3 = C.INK
cancel.TextWrapped = false
cancel.AutoButtonColor = false
cancel.BackgroundColor3 = C.PANEL
cancel.BorderSizePixel = 0
cancel.Size = UDim2.fromOffset(130, 36)
cancel.ZIndex = 6
-- Modal frees the mouse in first person / shift-lock while the chooser is up.
cancel.Modal = true
cancel.Parent = chooser
Theme.corner(cancel, 8)
Theme.stroke(cancel, C.EDGE, 1.2)
cancel.Activated:Connect(closeChooser)

hint = text(chooser, FACE.MED, 16, C.DIM, ("ESC OR %s TO CLOSE"):format(KEY_LABEL))
-- S4: per device; on touch CANCEL is the way out, so the line goes
local function drawHint()
	if InputHints.isTouch() then
		hint.Text = ""
	elseif InputHints.isGamepad() then
		hint.Text = ("%s OR %s TO CLOSE"):format(InputHints.keyName(Enum.KeyCode.ButtonB), InputHints.keyName(PAD_KEY))
	else
		hint.Text = ("ESC OR %s TO CLOSE"):format(KEY_LABEL)
	end
end
drawHint()
InputHints.onChanged(drawHint)
hint.Size = UDim2.fromOffset(PICK_W - 32 - 140, 36)
hint.ZIndex = 6

local function openChooser()
	if #state.lines == 0 then
		flash("NO LINES ON FILE")
		return
	end
	buildRows()
	chooserOpen = true
	chooser.Visible = true
	ContextActionService:BindActionAtPriority(CLOSE_ACTION, function(_, st)
		if st == Enum.UserInputState.Begin then
			closeChooser()
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.Escape, Enum.KeyCode.ButtonB) -- S4: + B
	InputHints.focus(chooser, function() return rows[1] end) -- S4: a pad lands on line 1
end

-- ─────────────────────────────────────────────────────────────────────
-- THE BANNER
-- ─────────────────────────────────────────────────────────────────────
--[[
	THE OFFICE PA, redone 2026-09-29 after the owner's note ("make it look
	better"). It was a 620x100 subtitle box at the bottom of the screen with
	the line in 20px Gotham; nothing about it said PUBLIC ADDRESS.

	Now it is the moment the tannoy clicks on: a wide navy banner that
	slides DOWN from the top edge, holds, and slides back up.

	    ┌──────────────────────────────────────────────────────────────┐
	    │ ┌──────┐  O F F I C E   P A                                   │
	    │ │ ▮█)))│  “Would whoever is microwaving fish please stop.     │
	    │ └──────┘   You know who you are. We all know who you are.”     │
	    │           ON BEHALF OF  JOHNNYSTOCKS                           │
	    └──────────────────────────────────────────────────────────────┘

	  * the speaker is built from frames (a body, a horn, three clipped
	    rings), so there is no image to upload through Asset Manager; the
	    rings step on and off like a level meter while the line is up
	  * "OFFICE PA" is the one grey-blue line — it is the label
	  * the line, in quotes, in Oswald Medium 28 (24 if it would take three
	    lines), white, measured so the banner is exactly as tall as its copy
	  * "ON BEHALF OF" is grey-blue; the NAME is gold, because it is the
	    value (grey the label, never the value)

	The same banner carries the lunch line ("X TIPPED THE WAITER $360."),
	which is not a PA: that one gets its own kicker, no quotes, and a gold
	"$" in the tile instead of the speaker.

	Still NO SOUND, for the reason in the header: a chime is the kind of
	sound that gets mistaken for the lift ding, and the ding is an arrest.

	It sits at the TOP over the terminal (this gui is DisplayOrder 21), which
	means it covers the HUD's clock bar for the few seconds it is up. That is
	what a PA does — it interrupts — and it is BAN_Y if it turns out to be
	the wrong call.
]]
local BAN_W = 820
local BAN_Y = 14                      -- resting top edge, logical px
local BAN_PAD = 20
local TILE = 64                       -- the speaker tile
local BAN_TEXT_X = BAN_PAD + TILE + 20
local BAN_TEXT_W = BAN_W - BAN_TEXT_X - BAN_PAD   -- 696
local KICK_SIZE = 16
local LINE_SIZE, LINE_SIZE_LONG = 28, 24
local BY_SIZE = 17
local SLIDE_IN = TweenInfo.new(0.42, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local SLIDE_OUT = TweenInfo.new(0.30, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

local banner = Instance.new("Frame")
banner.Name = "PABanner"
banner.AnchorPoint = Vector2.new(0.5, 0)
banner.BackgroundColor3 = C.PANEL
banner.BackgroundTransparency = 0.03
banner.BorderSizePixel = 0
banner.Size = UDim2.fromOffset(BAN_W, 140)
banner.Position = UDim2.new(0.5, 0, 0, -200)
banner.Visible = false
banner.ZIndex = 2
banner.Parent = top
Theme.corner(banner, 12)
local bannerEdge = Theme.stroke(banner, C.GOLD_DEEP, 1.6)
bannerEdge.Name = "Edge"

-- a gold lip along the top edge, inset clear of the corners
local lip = Instance.new("Frame")
lip.Name = "Lip"
lip.BackgroundColor3 = C.ACCENT
lip.BorderSizePixel = 0
lip.Position = UDim2.fromOffset(BAN_PAD, 0)
lip.Size = UDim2.new(1, -BAN_PAD * 2, 0, 3)
lip.ZIndex = 3
lip.Parent = banner

-- the tile the speaker sits in
local tile = Instance.new("Frame")
tile.Name = "Speaker"
tile.BackgroundColor3 = C.GOLD_WASH
tile.BorderSizePixel = 0
tile.Position = UDim2.fromOffset(BAN_PAD, BAN_PAD)
tile.Size = UDim2.fromOffset(TILE, TILE)
tile.ZIndex = 3
tile.Parent = banner
Theme.corner(tile, 10)
Theme.stroke(tile, C.GOLD_DEEP, 1.2)

local function block(name: string, x: number, y: number, w: number, h: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = C.ACCENT
	f.BorderSizePixel = 0
	f.Position = UDim2.fromOffset(x, y)
	f.Size = UDim2.fromOffset(w, h)
	f.ZIndex = 4
	f.Parent = tile
	Theme.corner(f, 2)
	return f
end

-- A body and a taller horn in front of it. A true trapezoid needs an image;
-- at 64px two blocks read as a loudspeaker, which is all an icon has to do.
local spkBody = block("Body", 13, 25, 9, 14)
local spkHorn = block("Horn", 21, 17, 8, 30)

-- Three rings centred on the horn's mouth, clipped so only their right
-- halves show: the sound coming out.
local waves = Instance.new("Frame")
waves.Name = "Waves"
waves.BackgroundTransparency = 1
waves.BorderSizePixel = 0
waves.ClipsDescendants = true
waves.Position = UDim2.fromOffset(30, 0)
waves.Size = UDim2.fromOffset(TILE - 30, TILE)
waves.ZIndex = 4
waves.Parent = tile

local rings: { UIStroke } = {}
for i, d in ipairs({ 18, 34, 50 }) do
	local r = Instance.new("Frame")
	r.Name = "Ring" .. i
	r.AnchorPoint = Vector2.new(0.5, 0.5)
	r.BackgroundTransparency = 1
	r.BorderSizePixel = 0
	r.Position = UDim2.fromOffset(-1, TILE / 2)
	r.Size = UDim2.fromOffset(d, d)
	r.ZIndex = 4
	r.Parent = waves
	local rc = Instance.new("UICorner")
	rc.CornerRadius = UDim.new(0.5, 0)
	rc.Parent = r
	table.insert(rings, Theme.stroke(r, C.ACCENT, 2.4))
end

-- the lunch banner's tile: a gold "$" instead of the speaker
local tileMoney = text(tile, FACE.NUMB, 32, C.ACCENT, "$")
tileMoney.Name = "Money"
tileMoney.Size = UDim2.fromScale(1, 1)
tileMoney.TextXAlignment = Enum.TextXAlignment.Center
tileMoney.TextTruncate = Enum.TextTruncate.None
tileMoney.ZIndex = 4
tileMoney.Visible = false

local banKicker = text(banner, FACE.MED, KICK_SIZE, C.DIM, "")
banKicker.Name = "Kicker"
banKicker.Position = UDim2.fromOffset(BAN_TEXT_X, BAN_PAD)
banKicker.Size = UDim2.fromOffset(BAN_TEXT_W, 20)
banKicker.ZIndex = 3

local banText = text(banner, FACE.MED, LINE_SIZE, C.INK, "")
banText.Name = "Line"
banText.TextTruncate = Enum.TextTruncate.None
banText.TextWrapped = true
banText.TextYAlignment = Enum.TextYAlignment.Top
banText.Position = UDim2.fromOffset(BAN_TEXT_X, BAN_PAD + 26)
banText.Size = UDim2.fromOffset(BAN_TEXT_W, LINE_SIZE * 2)
banText.ZIndex = 3

local banBy = text(banner, FACE.MED, BY_SIZE, C.DIM, "")
banBy.Name = "By"
banBy.RichText = true
banBy.Size = UDim2.fromOffset(BAN_TEXT_W, 22)
banBy.ZIndex = 3

local bannerToken = 0

local function offscreen(h: number): UDim2
	return UDim2.new(0.5, 0, 0, -(h + 24))
end

local function slideAway(mine: number)
	if bannerToken ~= mine or not banner.Visible then return end
	local h = banner.Size.Y.Offset
	TweenService:Create(banner, SLIDE_OUT, { Position = offscreen(h) }):Play()
	task.delay(SLIDE_OUT.Time + 0.05, function()
		if bannerToken == mine then banner.Visible = false end
	end)
end

local function hideBanner()
	bannerToken += 1
	slideAway(bannerToken)
end

-- The rings step on one at a time, then all off, like a level meter, for
-- as long as this banner is the current one.
local function meter(mine: number)
	task.spawn(function()
		while bannerToken == mine and banner.Visible do
			local step = math.floor(os.clock() * 3.2) % 4
			for i, s in ipairs(rings) do
				s.Transparency = if i <= step then 0 else 0.78
			end
			task.wait(1 / 15)
		end
	end)
end

local function showBanner(p: any)
	bannerToken += 1
	local mine = bannerToken
	local line = typeof(p.text) == "string" and p.text or ""
	if line == "" then return end

	local kicker = typeof(p.kicker) == "string" and p.kicker or ""
	local by = typeof(p.by) == "string" and p.by or ""
	local isPA = p.line ~= nil or kicker == "THE OFFICE PA"

	-- the display name travels in the record (`display`); `by` is the
	-- older, pre-joined spelling of the same thing
	local name: string? = if typeof(p.display) == "string" and p.display ~= "" then p.display else nil
	if not name then
		name = string.match(by, "^ON BEHALF OF%s+(.+)$")
	end

	-- MOBILE HUD (2026-10-14): a stunt banner is flavour. On a phone it is a
	-- message in the phone (OFFICE PA, or the banner's own kicker) with the
	-- badge, never a banner across the top of a 390-tall screen.
	if HudQueue.active() then
		local from = if isPA then "OFFICE PA" elseif kicker ~= "" then string.upper(kicker) else "THE FLOOR"
		local text = if isPA and name then ("%s (on behalf of %s)"):format(line, name)
			elseif by ~= "" and not isPA then ("%s %s"):format(line, by)
			else line
		HudQueue.flavour({ from = from, text = text })
		return
	end

	banKicker.Text = Theme.tracked(if isPA then "OFFICE PA" else string.upper(kicker))
	local shown = if isPA then "\u{201C}" .. line .. "\u{201D}" else line
	banText.Text = shown

	if isPA and name then
		banBy.Text = ("ON BEHALF OF  <font color=\"%s\">%s</font>"):format(
			Theme.hex(C.ACCENT), Theme.escapeRich(name))
	else
		banBy.Text = Theme.escapeRich(by)
	end

	spkBody.Visible, spkHorn.Visible, waves.Visible = isPA, isPA, isPA
	tileMoney.Visible = not isPA

	task.spawn(function()
		-- Measure the line so the banner is exactly as tall as its copy:
		-- 28 on up to two lines, else 24 wrapped. (YIELDS, hence the thread.)
		local lineH = Theme.measure("Ag", FACE.MED, LINE_SIZE).Y
		local size = LINE_SIZE
		local m = Theme.measure(shown, FACE.MED, LINE_SIZE, BAN_TEXT_W)
		if m.Y > lineH * 2 + 4 then
			size = LINE_SIZE_LONG
			m = Theme.measure(shown, FACE.MED, LINE_SIZE_LONG, BAN_TEXT_W)
		end
		if bannerToken ~= mine then return end

		local textH = math.ceil(m.Y) + 2
		banText.TextSize = size
		banText.Size = UDim2.fromOffset(BAN_TEXT_W, textH)
		local y = BAN_PAD + 26 + textH
		if banBy.Text ~= "" then
			banBy.Position = UDim2.fromOffset(BAN_TEXT_X, y + 8)
			banBy.Visible = true
			y += 8 + 22
		else
			banBy.Visible = false
		end
		local h = math.max(y + BAN_PAD, BAN_PAD * 2 + TILE)
		banner.Size = UDim2.fromOffset(BAN_W, h)

		-- down from the top edge, hold, back up
		if not banner.Visible then
			banner.Position = offscreen(h)
			banner.Visible = true
		end
		TweenService:Create(banner, SLIDE_IN, { Position = UDim2.new(0.5, 0, 0, BAN_Y) }):Play()
		if isPA then meter(mine) end

		local hold = math.clamp(tonumber(p.hold) or 7, 2, 20)
		task.delay(SLIDE_IN.Time + hold, function()
			slideAway(mine)
		end)
	end)
end

-- ─────────────────────────────────────────────────────────────────────
-- THE SCREENSHOT
-- ─────────────────────────────────────────────────────────────────────
--[[
	A phone, on everybody's screen, showing somebody's day as they would
	like it to be seen: one enormous green number, a percentage, a chart
	that only goes up, their handle. And at the bottom, in the small print
	(16, white — it is a value, so it is never grey), what the ledger says.

	    ┌────────────────────┐
	    │ 9:41          100% │
	    │ PORTFOLIO · TODAY  │
	    │ +$2,480,000        │
	    │ ▲ +4,820%          │
	    │  ▁▂▃▄▅▆▇█          │
	    │ @BEACON            │
	    │ POSTED JUST NOW    │
	    │ Actual day: -$3,150│
	    │ Source: the ledger │
	    └────────────────────┘

	It slides in from the right edge, holds `hold` seconds, slides out.
	DisplayOrder 21 (the top gui), like the PA: a flex nobody can see did
	not happen.
]]
local Format = require(Shared:WaitForChild("Format"))
local PHONE_W, PHONE_H = 300, 560
local SCREEN_PAD = 12

local phone = Instance.new("Frame")
phone.Name = "Screenshot"
phone.AnchorPoint = Vector2.new(1, 0.5)
phone.BackgroundColor3 = Color3.fromRGB(12, 12, 16)
phone.BorderSizePixel = 0
phone.Size = UDim2.fromOffset(PHONE_W, PHONE_H)
phone.Position = UDim2.new(1, PHONE_W + 40, 0.5, 0)
phone.Visible = false
phone.ZIndex = 2
phone.Parent = top
Theme.corner(phone, 34)
Theme.stroke(phone, C.EDGE, 2)

local screen = Instance.new("Frame")
screen.Name = "ScreenArea"
screen.BackgroundColor3 = C.BG
screen.BorderSizePixel = 0
screen.Position = UDim2.fromOffset(SCREEN_PAD, SCREEN_PAD)
screen.Size = UDim2.fromOffset(PHONE_W - SCREEN_PAD * 2, PHONE_H - SCREEN_PAD * 2)
screen.ZIndex = 3
screen.Parent = phone
Theme.corner(screen, 24)

local SW = PHONE_W - SCREEN_PAD * 2
local function shot(face: Font, size: number, colour: Color3, y: number, h: number, str: string?): TextLabel
	local t = text(screen, face, size, colour, str or "")
	t.Position = UDim2.fromOffset(18, y)
	t.Size = UDim2.fromOffset(SW - 36, h)
	t.ZIndex = 4
	return t
end

shot(FACE.NUMB, 16, C.INK, 12, 20, "9:41")
shot(FACE.NUMB, 16, C.INK, 12, 20, "100%").TextXAlignment = Enum.TextXAlignment.Right
shot(FACE.MED, 16, C.DIM, 46, 20, "PORTFOLIO · TODAY")
local shotBig = shot(FACE.NUMB, 34, C.UP, 70, 42, "")
local shotPct = shot(FACE.NUMB, 18, C.UP, 114, 24, "")

-- a chart that only goes up
local chart = Instance.new("Frame")
chart.Name = "Chart"
chart.BackgroundTransparency = 1
chart.Position = UDim2.fromOffset(18, 150)
chart.Size = UDim2.fromOffset(SW - 36, 170)
chart.ZIndex = 4
chart.Parent = screen
local BARS = 14
for i = 1, BARS do
	local f = (i / BARS) ^ 1.8
	local bar = Instance.new("Frame")
	bar.BorderSizePixel = 0
	bar.BackgroundColor3 = C.UP
	bar.BackgroundTransparency = 0.15
	bar.AnchorPoint = Vector2.new(0, 1)
	local w = (SW - 36) / BARS
	bar.Position = UDim2.new(0, (i - 1) * w + 1, 1, 0)
	bar.Size = UDim2.new(0, w - 3, math.max(f, 0.04), 0)
	bar.ZIndex = 5
	bar.Parent = chart
end

local shotHandle = shot(FACE.BOLD, 20, C.INK, 340, 26, "")
shot(FACE.MED, 16, C.DIM, 368, 20, "POSTED JUST NOW")

-- the small print, under a hairline
local rule = Instance.new("Frame")
rule.BorderSizePixel = 0
rule.BackgroundColor3 = C.LINE
rule.Position = UDim2.fromOffset(18, 452)
rule.Size = UDim2.fromOffset(SW - 36, 1)
rule.ZIndex = 4
rule.Parent = screen
local shotReal = shot(FACE.BODY, 16, C.INK, 462, 20, "")
shot(FACE.BODY, 16, C.INK, 484, 20, "Source: the firm's ledger.")

local shotToken = 0
local SHOT_IN = TweenInfo.new(0.45, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local SHOT_OUT = TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

local function hideScreenshot()
	shotToken += 1
	local mine = shotToken
	if not phone.Visible then return end
	TweenService:Create(phone, SHOT_OUT, { Position = UDim2.new(1, PHONE_W + 40, 0.5, 0) }):Play()
	task.delay(SHOT_OUT.Time + 0.05, function()
		if shotToken == mine then phone.Visible = false end
	end)
end

local function showScreenshot(p: any)
	local fake = tonumber(p.fake) or 0
	local real = tonumber(p.real) or 0
	--[[
		ONE HUD (2026-10-15): the flex is flavour (it changes nothing you can
		play), so on the one HUD it is a post in the phone's NEWS feed with
		the badge, where a screenshot of somebody's day belongs, not a 560-
		tall phone sliding over the floor. The small print travels with it.
		The slide-in stays for the old desktop HUD (MOBILE_HUD.DESKTOP off).
	]]
	if HudQueue.active() then
		local who = if typeof(p.display) == "string" and p.display ~= "" then p.display else "someone"
		HudQueue.flavour({
			app = "NEWS",
			payload = {
				display = who,
				handle = "@" .. who,
				text = ("+%s today. ▲ +%s%%. Actual day: %s. Source: the firm's ledger."):format(
					Format.money(fake), Format.comma(tonumber(p.pct) or 0), Format.pnl(real)),
			},
		})
		return
	end
	shotToken += 1
	local mine = shotToken
	shotBig.Text = "+" .. Format.money(fake)
	shotPct.Text = ("▲ +%s%%"):format(Format.comma(tonumber(p.pct) or 0))
	shotHandle.Text = "@" .. (if typeof(p.display) == "string" then p.display else "")
	shotReal.Text = "Actual day: " .. Format.pnl(real) .. "."
	phone.Position = UDim2.new(1, PHONE_W + 40, 0.5, 0)
	phone.Visible = true
	TweenService:Create(phone, SHOT_IN, { Position = UDim2.new(1, -40, 0.5, 0) }):Play()
	local hold = math.clamp(tonumber(p.hold) or 7, 2, 20)
	task.delay(SHOT_IN.Time + hold, function()
		if shotToken == mine then hideScreenshot() end
	end)
end

-- ─────────────────────────────────────────────────────────────────────
-- THE PARTY's lights
-- ─────────────────────────────────────────────────────────────────────
--[[
	Warm, and partly down: a colour correction in Lighting, eased in and
	out. Never black — people are still trading — and every value it sets
	is the effect's own, so taking it away puts the room back exactly.
]]
local Lighting = game:GetService("Lighting")
-- one wash per light show (Stunts' SHOW_COLOURS): the party's pink, the jet
-- set's golden hour, the rental's neon
local WASHES = {
	party = { TintColor = Color3.fromRGB(255, 196, 220), Brightness = -0.12, Contrast = 0.12, Saturation = 0.25 },
	gold = { TintColor = Color3.fromRGB(255, 226, 170), Brightness = -0.04, Contrast = 0.10, Saturation = 0.15 },
	neon = { TintColor = Color3.fromRGB(214, 190, 255), Brightness = -0.10, Contrast = 0.14, Saturation = 0.30 },
	-- OCT3 LANE D1: THE SNAP's rented storm (cold, darker, desaturated)
	storm = { TintColor = Color3.fromRGB(190, 205, 235), Brightness = -0.14, Contrast = 0.16, Saturation = -0.25 },
	-- (2026-10-04) the entourage's arrival: cool, a touch down, a little drained
	escort = { TintColor = Color3.fromRGB(222, 232, 255), Brightness = -0.06, Contrast = 0.12, Saturation = -0.10 },
	-- (2026-10-04) the followers' arrival: a phone screen's cold pink-blue
	feed = { TintColor = Color3.fromRGB(236, 214, 255), Brightness = -0.05, Contrast = 0.10, Saturation = 0.12 },
}
local PARTY_OFF = { TintColor = Color3.new(1, 1, 1), Brightness = 0, Contrast = 0, Saturation = 0 }
local partyToken = 0
-- the long wash that is on (a party, the jet set, the rental, the storm), so a
-- short PULSE (the entourage, the followers) can hand the room back to it
local mainWash: { tint: string?, untilT: number }? = nil

local function partyLights(on: boolean, seconds: number?, tint: string?, pulse: boolean?)
	local PARTY_ON = WASHES[tint or "party"] or WASHES.party
	partyToken += 1
	local mine = partyToken
	if on and pulse then
		-- (2026-10-04) a pulse: this wash for `seconds`, then whatever was on
		-- before it (if it is still meant to be on), else the room as it was
		local cc0 = Lighting:FindFirstChild("BS_PartyLights") :: ColorCorrectionEffect?
		if not cc0 then
			local made = Instance.new("ColorCorrectionEffect")
			made.Name = "BS_PartyLights"
			local any_: any = made
			for k, v in pairs(PARTY_OFF) do any_[k] = v end
			made.Parent = Lighting
			cc0 = made
		end
		TweenService:Create(cc0 :: any, TweenInfo.new(0.8), PARTY_ON):Play()
		task.delay(seconds or 8, function()
			if partyToken ~= mine then return end
			local m = mainWash
			if m and os.clock() < m.untilT then
				partyLights(true, m.untilT - os.clock(), m.tint)
			else
				partyLights(false)
			end
		end)
		return
	end
	if on then
		mainWash = { tint = tint, untilT = os.clock() + (seconds or 40) }
	else
		mainWash = nil
	end
	local cc = Lighting:FindFirstChild("BS_PartyLights") :: ColorCorrectionEffect?
	if on then
		if not cc then
			local made = Instance.new("ColorCorrectionEffect")
			made.Name = "BS_PartyLights"
			local any_: any = made
			for k, v in pairs(PARTY_OFF) do any_[k] = v end
			made.Parent = Lighting
			cc = made
		end
		TweenService:Create(cc :: any, TweenInfo.new(1.2), PARTY_ON):Play()
		-- a failsafe, in case the "off" never arrives
		task.delay((seconds or 40) + 10, function()
			if partyToken == mine then partyLights(false) end
		end)
	elseif cc then
		local fade = TweenService:Create(cc, TweenInfo.new(1.0), PARTY_OFF)
		fade:Play()
		fade.Completed:Connect(function()
			if partyToken == mine and cc then cc:Destroy() end
		end)
	end
end

-- ─────────────────────────────────────────────────────────────────────
-- input
-- ─────────────────────────────────────────────────────────────────────
local function activate()
	if not state.trading or not state.stunt then return end
	if not state.armed then
		flash("DONE FOR TODAY")
		return
	end
	if state.stunt == "PA_ANNOUNCEMENT" then
		if chooserOpen then closeChooser() else openChooser() end
	else
		Request:FireServer({ action = "fire" })
	end
end

chip.Activated:Connect(activate)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end
	if input.KeyCode ~= KEY and input.KeyCode ~= PAD_KEY then return end -- S4: + RB
	if chooserOpen then
		closeChooser()
		return
	end
	activate()
end)

-- ─────────────────────────────────────────────────────────────────────
-- the server
-- ─────────────────────────────────────────────────────────────────────
Event.OnClientEvent:Connect(function(p)
	if typeof(p) ~= "table" then return end
	local kind = p.kind
	if kind == "state" then
		state.stunt = typeof(p.stunt) == "string" and p.stunt or nil
		state.name = typeof(p.name) == "string" and p.name or ""
		state.trading = p.trading == true
		state.armed = p.armed == true
		local lines = {}
		if typeof(p.lines) == "table" then
			for _, l in ipairs(p.lines) do
				if typeof(l) == "string" then table.insert(lines, l) end
			end
		end
		state.lines = lines
		drawChip()
		if chooserOpen and (not state.armed or state.stunt ~= "PA_ANNOUNCEMENT") then
			closeChooser()
		end
	elseif kind == "refused" then
		flash(typeof(p.reason) == "string" and p.reason or "NOT NOW")
	elseif kind == "banner" then
		showBanner(p)
	elseif kind == "screenshot" then
		showScreenshot(p)
	elseif kind == "party" then
		partyLights(p.on == true, tonumber(p.seconds), if typeof(p.tint) == "string" then p.tint else nil, p.pulse == true)
	elseif kind == "clear" then
		closeChooser()
		hideBanner()
		hideScreenshot()
		partyLights(false)
	end
end)

Request:FireServer({ action = "hello" })
