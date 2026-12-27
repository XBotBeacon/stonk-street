--!strict
--[[
	InputHints — S4 (2026-10-05, LAUNCH_AUDIT P1-8 / P2-1). One place that knows
	what the player is holding, so every label that names a key names the right
	one, and every screen that needs a touch target or a gamepad selection gets
	it the same way.

	  InputHints.mode()            "keyboard" | "gamepad" | "touch"
	  InputHints.onChanged(fn)     fn(mode) whenever that flips
	  InputHints.glyph(action)     "T" on a keyboard, "LB" on a pad, "" on touch
	  InputHints.hint(action, s)   "THE CHANT   T" / "THE CHANT   LB" / "THE CHANT"
	  InputHints.bindText(obj, action, s, keyFirst?)   keeps obj.Text right; returns
	                               a setter for when `s` changes
	  InputHints.keys(action)      { key, pad } — pass to ContextActionService
	  InputHints.hitPad(btn, fn)   an invisible >= 44 px touch target over a
	                               small button, touch only, sized in SCALE
	  InputHints.focus(root, pref?) / unfocus(root)   gamepad selection for a
	                               modal screen (GuiService.SelectedObject)
	  InputHints.safeInsets()      the device notch / home-bar insets, real px
	  InputHints.thumbZones()      where the touch thumbstick and jump button
	                               are, screen px, nil off touch
	  InputHints.styleTouchButton(actionName, title)  a CAS touch button in navy
	                               and gold instead of Roblox grey

	THE ACTION TABLE is the one map of keyboard key -> gamepad button. Gamepad
	choices, and why:
	  ButtonA  jump (Roblox's)            ButtonB  back / close (console norm)
	  ButtonX  E prompts (Roblox default) ButtonY  F prompts (Interact/Purchases)
	  ButtonL1 THUMP / THE CHANT          ButtonR1 the once-a-day stunt
	  ButtonR2 use the held tool (Roblox) DPadUp   the phone
	  DPadRight turn the newspaper page   DPadLeft/Right spin the chair (seated)
	The D-pad drives GUI selection while something is selected, so the D-pad
	binds only fire when no menu is focused — that is why every modal screen
	also closes on ButtonB.

	TEST WITHOUT A DEVICE: set the LocalPlayer attribute `BS_ForceInput` to
	"touch" / "gamepad" / "keyboard" (Studio command bar, client side) and every
	hint, pad and layout here re-runs as if that were the device.

	Never require()s anything that requires it back; Theme is the only UI dep.
]]

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Theme = require(script.Parent.Theme)
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local InputHints = {}

-- Apple HIG / Material floor for a finger, in REAL pixels.
InputHints.MIN_TOUCH = 44

-- ─────────────────────────────────────────────────────────────────────
-- the action table
-- ─────────────────────────────────────────────────────────────────────
local function keyFrom(name: any, fallback: Enum.KeyCode): Enum.KeyCode
	if typeof(name) == "EnumItem" then return name :: any end
	if typeof(name) == "string" then
		local ok, code = pcall(function() return (Enum.KeyCode :: any)[name] end)
		if ok and typeof(code) == "EnumItem" then return code :: any end
	end
	return fallback
end

local PHONE_CFG = (Config :: any).PHONE or {}
local STUNT_CFG = (Config :: any).STUNTS or {}

export type Action = { key: Enum.KeyCode?, pad: Enum.KeyCode?, keyLabel: string?, touchLabel: string? }

InputHints.ACTIONS = {
	PHONE          = { key = keyFrom(PHONE_CFG.KEY, Enum.KeyCode.P), pad = Enum.KeyCode.DPadUp },
	THUMP          = { key = Enum.KeyCode.T, pad = Enum.KeyCode.ButtonL1 },
	STUNT          = { key = keyFrom(STUNT_CFG.KEY, Enum.KeyCode.G), pad = Enum.KeyCode.ButtonR1 },
	PAPER          = { key = Enum.KeyCode.R, pad = Enum.KeyCode.DPadRight },
	CLOSE          = { key = Enum.KeyCode.Escape, pad = Enum.KeyCode.ButtonB },
	TERMINAL_CLOSE = { key = Enum.KeyCode.E, pad = Enum.KeyCode.ButtonB },
	INTERACT       = { key = Enum.KeyCode.E, pad = Enum.KeyCode.ButtonX },
	INTERACT_ALT   = { key = Enum.KeyCode.F, pad = Enum.KeyCode.ButtonY },
	CHAIR_LEFT     = { pad = Enum.KeyCode.DPadLeft },
	CHAIR_RIGHT    = { pad = Enum.KeyCode.DPadRight },
	USE_TOOL       = { pad = Enum.KeyCode.ButtonR2, keyLabel = "CLICK", touchLabel = "TAP" },
	-- OCT6 F4: the custom hotbar (client/Hotbar). 1-3 are the slots on a
	-- keyboard (tap a slot on touch); a pad cycles them with D-pad down.
	-- D-pad left opens the bag (the chair's D-pad left binds later, while
	-- seated, so it wins there). Backspace puts the held stack away.
	HOTBAR_NEXT    = { pad = Enum.KeyCode.DPadDown },
	HOTBAR_BAG     = { key = Enum.KeyCode.B, pad = Enum.KeyCode.DPadLeft },
	HOTBAR_PUTAWAY = { key = Enum.KeyCode.Backspace },
} :: { [string]: Action }

-- ─────────────────────────────────────────────────────────────────────
-- the mode
-- ─────────────────────────────────────────────────────────────────────
local player = Players.LocalPlayer
local changed = Instance.new("BindableEvent")
local current = "keyboard"

local function categorize(t: Enum.UserInputType): string?
	if t == Enum.UserInputType.Touch then return "touch" end
	local n = t.Name
	if string.sub(n, 1, 7) == "Gamepad" then return "gamepad" end
	if t == Enum.UserInputType.Keyboard or string.sub(n, 1, 5) == "Mouse" then return "keyboard" end
	return nil
end

local function compute(): string
	local forced = player and player:GetAttribute("BS_ForceInput")
	if forced == "touch" or forced == "gamepad" or forced == "keyboard" then
		return forced :: string
	end
	-- PreferredInput (2025) is the stable answer: it does not flip to
	-- "keyboard" because a phone user's mouse-emulation fired once.
	local ok, pref = pcall(function() return (UserInputService :: any).PreferredInput end)
	if ok and typeof(pref) == "EnumItem" then
		local n = (pref :: EnumItem).Name
		if n == "Touch" then return "touch" end
		if n == "Gamepad" then return "gamepad" end
		return "keyboard"
	end
	local cat = categorize(UserInputService:GetLastInputType())
	if cat then return cat end
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then return "touch" end
	if UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled then return "gamepad" end
	return "keyboard"
end

local function refresh()
	local m = compute()
	if m ~= current then
		current = m
		changed:Fire(m)
	end
end
current = compute()

do
	local ok, sig = pcall(function()
		return UserInputService:GetPropertyChangedSignal("PreferredInput" :: any)
	end)
	if ok and sig then
		sig:Connect(refresh)
	else
		UserInputService.LastInputTypeChanged:Connect(refresh)
	end
	if player then
		player:GetAttributeChangedSignal("BS_ForceInput"):Connect(refresh)
	end
end

function InputHints.mode(): string
	return current
end
function InputHints.isTouch(): boolean return current == "touch" end
function InputHints.isGamepad(): boolean return current == "gamepad" end

function InputHints.onChanged(fn: (string) -> ()): RBXScriptConnection
	return changed.Event:Connect(fn)
end

-- ─────────────────────────────────────────────────────────────────────
-- glyphs
-- ─────────────────────────────────────────────────────────────────────
local XBOX = {
	ButtonA = "A", ButtonB = "B", ButtonX = "X", ButtonY = "Y",
	ButtonL1 = "LB", ButtonR1 = "RB", ButtonL2 = "LT", ButtonR2 = "RT",
	ButtonL3 = "LS", ButtonR3 = "RS", ButtonSelect = "VIEW", ButtonStart = "MENU",
	DPadUp = "D-PAD UP", DPadDown = "D-PAD DOWN", DPadLeft = "D-PAD LEFT", DPadRight = "D-PAD RIGHT",
}
local PLAYSTATION = {
	ButtonA = "CROSS", ButtonB = "CIRCLE", ButtonX = "SQUARE", ButtonY = "TRIANGLE",
	ButtonL1 = "L1", ButtonR1 = "R1", ButtonL2 = "L2", ButtonR2 = "R2",
	ButtonL3 = "L3", ButtonR3 = "R3", ButtonSelect = "SHARE", ButtonStart = "OPTIONS",
}
local KEY_NAMES = {
	Escape = "ESC", Return = "ENTER", Space = "SPACE", Backspace = "BACKSPACE",
	LeftShift = "SHIFT", RightShift = "SHIFT", Tab = "TAB",
}

local function isPlayStation(): boolean
	-- On a PlayStation pad Roblox names ButtonA "ButtonCross".
	local ok, s = pcall(function() return UserInputService:GetStringForKeyCode(Enum.KeyCode.ButtonA) end)
	return ok and typeof(s) == "string" and string.find(string.lower(s), "cross", 1, true) ~= nil
end

function InputHints.keyName(code: Enum.KeyCode): string
	local n = code.Name
	if XBOX[n] then
		return (if isPlayStation() then (PLAYSTATION :: any)[n] else nil) or XBOX[n]
	end
	if KEY_NAMES[n] then return KEY_NAMES[n] end
	-- Letters follow the keyboard layout (an AZERTY player sees their key).
	local ok, s = pcall(function() return UserInputService:GetStringForKeyCode(code) end)
	if ok and typeof(s) == "string" and #s == 1 then return string.upper(s) end
	return string.upper(n)
end

-- The glyph for the CURRENT device: "" on touch (you tap the thing itself).
function InputHints.glyph(action: string): string
	local a = InputHints.ACTIONS[action]
	if not a then return "" end
	if current == "touch" then return a.touchLabel or "" end
	if current == "gamepad" then
		return if a.pad then InputHints.keyName(a.pad) else ""
	end
	if a.keyLabel then return a.keyLabel end
	return if a.key then InputHints.keyName(a.key) else ""
end

-- "THE CHANT   T" — or "T   THE CHANT" with keyFirst — or just "THE CHANT".
function InputHints.hint(action: string, text: string, keyFirst: boolean?): string
	local g = InputHints.glyph(action)
	if g == "" then return text end
	if text == "" then return g end
	return if keyFirst then (g .. "   " .. text) else (text .. "   " .. g)
end

-- Keeps a TextLabel/TextButton's Text in step with the device. Returns a
-- setter for when the base text itself changes.
function InputHints.bindText(obj: Instance, action: string, text: string, keyFirst: boolean?): (string) -> ()
	local base = text
	local function draw()
		(obj :: any).Text = InputHints.hint(action, base, keyFirst)
	end
	draw()
	local conn = changed.Event:Connect(draw)
	obj.Destroying:Connect(function() conn:Disconnect() end)
	return function(s: string)
		base = s
		draw()
	end
end

-- Both codes for ContextActionService:BindAction(..., table.unpack(keys)).
function InputHints.keys(action: string): { Enum.KeyCode }
	local a = InputHints.ACTIONS[action]
	local out = {}
	if a then
		if a.key then table.insert(out, a.key) end
		if a.pad then table.insert(out, a.pad) end
	end
	return out
end

-- ─────────────────────────────────────────────────────────────────────
-- touch targets
-- ─────────────────────────────────────────────────────────────────────
--[[
	A small control (a 24 px pill on a phone) keeps its look and gets an
	invisible TextButton over it that is at least MIN_TOUCH real pixels each
	way. The pad is sized in SCALE of its parent's AbsoluteSize, so UIScale
	canvases need no arithmetic. Touch only: a mouse keeps the exact edge.
	`fn` is what a tap does (the pad sits on top, so the button's own click
	does not also fire). A disabled (Active = false) button ignores the tap.
]]
function InputHints.hitPad(button: GuiObject, fn: () -> (), grow: Vector2?): TextButton
	-- `grow` is the pad's anchor on the button: (0.5, 0.5) grows every way;
	-- (0.5, 0) grows down only, for a control at the top of a clipped frame.
	local g = grow or Vector2.new(0.5, 0.5)
	local pad = Instance.new("TextButton")
	pad.Name = "S4_TouchPad"
	pad.Text = ""
	pad.BackgroundTransparency = 1
	pad.BorderSizePixel = 0
	pad.AutoButtonColor = false
	pad.Selectable = false
	pad.AnchorPoint = g
	pad.Position = UDim2.fromScale(g.X, g.Y)
	pad.Size = UDim2.fromScale(1, 1)
	pad.ZIndex = button.ZIndex + 2
	pad.Parent = button
	local function fit()
		local abs = button.AbsoluteSize
		pad.Visible = current == "touch"
		if abs.X < 1 or abs.Y < 1 then return end
		pad.Size = UDim2.fromScale(
			math.max(1, InputHints.MIN_TOUCH / abs.X),
			math.max(1, InputHints.MIN_TOUCH / abs.Y))
	end
	fit()
	local c1 = button:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	local c2 = changed.Event:Connect(fit)
	local c3 = button:GetPropertyChangedSignal("ZIndex"):Connect(function()
		pad.ZIndex = button.ZIndex + 2
	end)
	pad.Destroying:Connect(function() c1:Disconnect() c2:Disconnect() c3:Disconnect() end)
	pad.Activated:Connect(function()
		if button.Active == false or not button.Visible then return end
		fn()
	end)
	return pad
end

-- ─────────────────────────────────────────────────────────────────────
-- gamepad selection
-- ─────────────────────────────────────────────────────────────────────
-- A gold ring instead of Roblox's default selection image, so a focused
-- button looks like the rest of the kit (gold is focus, DESIGN_SYSTEM §2).
do
	local ring = Instance.new("Frame")
	ring.Name = "S4_SelectionRing"
	ring.BackgroundTransparency = 1
	ring.BorderSizePixel = 0
	ring.Size = UDim2.fromScale(1, 1)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = ring
	local stroke = Instance.new("UIStroke")
	stroke.Color = Theme.C.ACCENT
	stroke.Thickness = 3
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = ring
	task.spawn(function()
		local pg = player and player:WaitForChild("PlayerGui", 30)
		if pg then
			pcall(function() (pg :: any).SelectionImageObject = ring end)
		end
	end)
end

local function shown(obj: GuiObject, root: Instance): boolean
	local o: Instance? = obj
	while o and o ~= root do
		if o:IsA("GuiObject") and not (o :: GuiObject).Visible then return false end
		if o:IsA("ScreenGui") and not (o :: ScreenGui).Enabled then return false end
		o = o.Parent
	end
	return true
end

-- The top-left-most visible, active, selectable button under `root`.
function InputHints.firstButton(root: Instance): GuiObject?
	local best: GuiObject? = nil
	local bx, by = math.huge, math.huge
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("GuiButton") and d.Name ~= "S4_TouchPad" and d.Selectable and d.Active
			and shown(d, root) and d.AbsoluteSize.X > 0 then
			local p = d.AbsolutePosition
			-- rows first (12 px tolerance), then left to right
			if p.Y < by - 12 or (math.abs(p.Y - by) <= 12 and p.X < bx) then
				best, bx, by = d, p.X, p.Y
			end
		end
	end
	return best
end

local focusStack: { { root: Instance, pref: (() -> GuiObject?)? } } = {}

local function selectIn(entry)
	if current ~= "gamepad" then return end
	local target: GuiObject? = nil
	if entry.pref then
		local ok, r = pcall(entry.pref)
		if ok and typeof(r) == "Instance" and (r :: Instance):IsA("GuiObject") and shown(r :: GuiObject, entry.root) then
			target = r :: GuiObject
		end
	end
	target = target or InputHints.firstButton(entry.root)
	if target then
		pcall(function() GuiService.SelectedObject = target end)
	end
end

--[[
	A modal screen opened: on a pad, put the selection in it (the preferred
	control if given — a function, so it is read at the moment of focus —
	else the top-left button). If the player picks the pad up later, the top
	of the stack is focused then. unfocus() when the screen closes.
]]
function InputHints.focus(root: Instance, pref: (() -> GuiObject?)?)
	for i = #focusStack, 1, -1 do
		if focusStack[i].root == root then table.remove(focusStack, i) end
	end
	local entry = { root = root, pref = pref }
	table.insert(focusStack, entry)
	-- a frame later, so a screen that lays itself out on open has sizes
	task.defer(selectIn, entry)
end

function InputHints.unfocus(root: Instance)
	for i = #focusStack, 1, -1 do
		if focusStack[i].root == root then table.remove(focusStack, i) end
	end
	local sel = GuiService.SelectedObject
	if sel and (sel == root or sel:IsDescendantOf(root)) then
		local top = focusStack[#focusStack]
		if top and current == "gamepad" then
			selectIn(top)
		else
			GuiService.SelectedObject = nil
		end
	end
end

changed.Event:Connect(function(m)
	if m == "gamepad" then
		local top = focusStack[#focusStack]
		if top and not GuiService.SelectedObject then selectIn(top) end
	end
end)

-- ─────────────────────────────────────────────────────────────────────
-- safe area and thumb zones (screen pixels, origin at the real top-left)
-- ─────────────────────────────────────────────────────────────────────
local probeFull: Frame? = nil
local probeSafe: Frame? = nil
local safeChanged = Instance.new("BindableEvent")

local function makeProbe(name: string, insets: string): Frame?
	local pg = player and player:FindFirstChildOfClass("PlayerGui")
	if not pg then return nil end
	local g = Instance.new("ScreenGui")
	g.Name = name
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = true
	pcall(function() (g :: any).ScreenInsets = (Enum :: any).ScreenInsets[insets] end)
	g.DisplayOrder = -100
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.fromScale(1, 1)
	f.Parent = g
	g.Parent = pg
	f:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() safeChanged:Fire() end)
	f:GetPropertyChangedSignal("AbsolutePosition"):Connect(function() safeChanged:Fire() end)
	return f
end

export type Insets = { left: number, top: number, right: number, bottom: number }

-- How far the device's notch / rounded corners / home bar reach in from each
-- edge, real px. Zero on a desktop window. Read from two probe ScreenGuis
-- (ScreenInsets None vs DeviceSafeInsets), so it is Roblox's own number.
function InputHints.safeInsets(): Insets
	if not probeFull or not probeFull.Parent then
		probeFull = makeProbe("S4_ProbeFull", "None")
		probeSafe = makeProbe("S4_ProbeSafe", "DeviceSafeInsets")
	end
	local a, b = probeFull, probeSafe
	if not a or not b then return { left = 0, top = 0, right = 0, bottom = 0 } end
	local ap, as = a.AbsolutePosition, a.AbsoluteSize
	local bp, bs = b.AbsolutePosition, b.AbsoluteSize
	if as.X < 1 or bs.X < 1 then return { left = 0, top = 0, right = 0, bottom = 0 } end
	return {
		left = math.max(0, bp.X - ap.X),
		top = math.max(0, bp.Y - ap.Y),
		right = math.max(0, (ap.X + as.X) - (bp.X + bs.X)),
		bottom = math.max(0, (ap.Y + as.Y) - (bp.Y + bs.Y)),
	}
end

--[[
	REAL DEVICE (2026-10-21): the TRUE screen, read from the ScreenInsets.None
	probe. On a device with insets (Studio's iPhone emulator measured: the
	camera's ViewportSize is 750x381, the screen 874x401) the camera reports
	the SAFE AREA, not the screen a ScreenInsets.None gui covers, so every
	layout that sized itself off the camera came out short by the insets and
	centred 62 px left. `screenSize` is the whole panel; `screenOrigin` is
	where AbsolutePosition (0, 0) sits on it (the safe left, and under
	Roblox's strip), so `abs - (-origin)` is a true screen px. nil before the
	probe has a size (the caller falls back to the camera).
]]
function InputHints.screenSize(): Vector2?
	InputHints.safeInsets()
	local a = probeFull
	if not a or not a.Parent then return nil end
	local s = a.AbsoluteSize
	if s.X < 64 or s.Y < 64 then return nil end
	return s
end

function InputHints.screenOrigin(): Vector2?
	if not InputHints.screenSize() then return nil end
	local p = (probeFull :: Frame).AbsolutePosition
	return Vector2.new(-p.X, -p.Y)
end

function InputHints.onSafeChanged(fn: () -> ()): RBXScriptConnection
	InputHints.safeInsets() -- make sure the probes exist
	return safeChanged.Event:Connect(fn)
end

export type Rect = { x0: number, y0: number, x1: number, y1: number }

local function topInset(): number
	local ok, v = pcall(function() return GuiService:GetGuiInset().Y end)
	return if ok and typeof(v) == "number" then v else 0
end

local function rectOf(o: GuiObject?): Rect?
	if not o or not o.Visible or o.AbsoluteSize.X < 1 then return nil end
	local p, s = o.AbsolutePosition, o.AbsoluteSize
	local dy = topInset() -- AbsolutePosition is measured below the topbar
	local dx = 0
	-- REAL DEVICE (2026-10-21): abs (0, 0) is the safe area's left, under the
	-- strip; the None probe says exactly where on the true screen
	local o0 = InputHints.screenOrigin()
	if o0 then dx, dy = o0.X, o0.Y end
	return { x0 = p.X + dx, y0 = p.Y + dy, x1 = p.X + s.X + dx, y1 = p.Y + s.Y + dy }
end

--[[
	Where a thumb lives on touch, in screen px: `left` = the movement stick's
	zone, `right` = the jump button. Read from Roblox's own TouchGui when it
	exists; otherwise the PlayerModule's published geometry (dynamic stick =
	left 40% x bottom 2/3; jump 70 px at (W-95, H-90) on a small screen,
	120 px at (W-170, H-210) otherwise). nil when not on touch.
]]
function InputHints.thumbZones(): { left: Rect, right: Rect }?
	if current ~= "touch" then return nil end
	local cam = Workspace.CurrentCamera
	local vp = InputHints.screenSize() or (cam and cam.ViewportSize) or Vector2.new(844, 390) -- REAL DEVICE (2026-10-21)
	local small = math.min(vp.X, vp.Y) <= 500
	local left: Rect = { x0 = 0, y0 = vp.Y / 3, x1 = vp.X * 0.4, y1 = vp.Y }
	local jump = if small then 70 else 120
	local jx = if small then vp.X - 95 else vp.X - 170
	local jy = if small then vp.Y - 90 else vp.Y - 210
	local right: Rect = { x0 = jx, y0 = jy, x1 = jx + jump, y1 = jy + jump }

	local pg = player and player:FindFirstChildOfClass("PlayerGui")
	local tg = pg and pg:FindFirstChild("TouchGui")
	local tcf = tg and tg:FindFirstChild("TouchControlFrame")
	if tcf then
		local j = rectOf(tcf:FindFirstChild("JumpButton") :: GuiObject?)
		if j then right = j end
		local stick = rectOf((tcf:FindFirstChild("DynamicThumbstickFrame")
			or tcf:FindFirstChild("ThumbstickFrame")) :: GuiObject?)
		if stick then left = stick end
	end
	return { left = left, right = right }
end

-- ─────────────────────────────────────────────────────────────────────
-- ContextActionService touch buttons, in the kit's colours
-- ─────────────────────────────────────────────────────────────────────
function InputHints.styleTouchButton(actionName: string, title: string, position: UDim2?)
	pcall(function() ContextActionService:SetTitle(actionName, title) end)
	if position then
		pcall(function() ContextActionService:SetPosition(actionName, position) end)
	end
	local ok, btn = pcall(function() return ContextActionService:GetButton(actionName) end)
	if not ok or not btn then return end
	local b = btn :: ImageButton
	b.ImageTransparency = 1
	b.BackgroundTransparency = 0.05
	b.BackgroundColor3 = Theme.C.PANEL
	if not b:FindFirstChildOfClass("UICorner") then
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(1, 0)
		c.Parent = b
	end
	if not b:FindFirstChildOfClass("UIStroke") then
		local s = Instance.new("UIStroke")
		s.Color = Theme.C.GOLD_DEEP
		s.Thickness = 2
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		s.Parent = b
	end
	local t = b:FindFirstChild("ActionTitle")
	if t and t:IsA("TextLabel") then
		t.TextColor3 = Theme.C.INK
		t.FontFace = Theme.FACE.BOLD
	end
end

return InputHints
