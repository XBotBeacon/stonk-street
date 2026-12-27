--!strict
--[[
	DevPanel (client) — the buttons for Services/DevPanel.luau.

	This file BUILDS NOTHING until the server says `{ kind = "hello", dev = true }`
	on DevEvent. Not a hidden panel, not an invisible chip: no instances at
	all. An ordinary player's PlayerGui is identical with or without this
	script. The server decides who is a developer, on every request, and this
	file is only ever a remote control for a server that re-checks everything
	it is sent (see the server header, "THE SECURITY MODEL"). Nothing here is a
	permission: greying a button is a courtesy, the server's refusal is the rule.

	If the hello push is missed (the script loaded after the event was
	dropped), one `op = "hello"` is asked six seconds in. An unauthorised
	player's answer is nil and the server does not log it.

	── PIECES ─────────────────────────────────────────────────────────
	  THE CHIP   a small gold DEV box, top right, under Roblox's top bar and
	             clear of the HUD's top-centre bar and its left-edge rail.
	             Click it or press Config.DEV.KEY (F2) to open the panel.
	  THE PANEL  navy, gold edges, white text. A tab rail on the left (one tab
	             per server group, plus TESTS), the actions in the middle, the
	             log on the right, newest first. Each action is one button;
	             arguments are a compact picker next to it (a dropdown for an
	             enum, a stepper with a typed box for a number). Destructive
	             ones (stop run, the endings, the profile edits) need a second
	             click within three seconds.
	  TESTS      Run all, one button per suite, the four counts, and every
	             failure expanded with its detail. Results stream in as the
	             server runs them. PASS is green and FAIL is red — elsewhere in
	             this game those two colours mean up and down and nothing else
	             (DESIGN_SYSTEM §2), and this is the one screen allowed the
	             exception, because it is a developer tool and pass/fail is its
	             information.

	── LAYERS AND INPUT ───────────────────────────────────────────────
	  DisplayOrder 200: above the HUD (5), the overlay (8), the stunt chip (9),
	  the trading terminal (20), the stunt banner (21) and the full-screen menu
	  (90), below the loading screen (10000). It has to be above the menu,
	  because in the MENU role the menu is the whole screen and the panel still
	  has to work there.
	  The toggle key is never sunk and is read with a plain InputBegan that
	  ignores anything a TextBox or the core GUI already processed. No movement
	  key, and none of E / R / P / F / G / Escape (all taken elsewhere) — a
	  configured key in that list falls back to F2 with a warning. While the
	  panel is open its CLOSE button is Modal, which frees the mouse in first
	  person and shift-lock; the character is untouched (MenuController owns
	  freezing it in the menu) except by THE PREVIEW ROOM, below.

	── SIZE ───────────────────────────────────────────────────────────
	  The same logical canvas as Stunts and Alerts: ~900 tall, scaled by
	  viewport height through one UIScale. Every TextSize is fixed and
	  logical, and the smallest is 16, which is 14.95px at 1393x841
	  (841/900 = 0.934). No TextScaled anywhere, so there is no
	  TextWrapped/TextScaled ordering trap to fall into. In the 800x600
	  headless window the canvas clamps to 0.75, so multiply a measured
	  TextBounds.Y by (841/900)/0.75 to get the owner's pixels.

	── CLICKS ─────────────────────────────────────────────────────────
	  One request in flight at a time and CLICK_GAP between clicks. That is
	  politeness; the server's own rate limit is the real one.

	── THE PREVIEW ROOM ───────────────────────────────────────────────
	  DevEvent { kind = "preview", on = true, target } arrives when the server
	  stands this dev on the preview platform; { on = false, back? } when it
	  sends them back. In the GAME role there is nothing to undo and this only
	  pivots. In the MENU role MenuController has frozen us CLIENT-side, and
	  the server cannot see or undo any of it, so on OPEN this SNAPSHOTS and
	  releases each piece, and on BACK puts back exactly what it saw:
	    * the menu's ScreenGui "BrokeStreetMenu" and its "BrokeStreetMenuBlur"
	      in Lighting — Enabled saved, set false;
	    * the movement sink "BrokeStreetMenuSink" (ContextActionService, High
	      priority — it sinks WASD/jump while the menu is up, and no binding
	      of ours can get input past a higher sink) — unbound. On BACK it is
	      bound again under the same name, sinking while the menu's ScreenGui
	      is Enabled — which is exactly when MenuController's `inMenu` is true
	      (enterMenu/exitMenu are the only places that flip it, and each calls
	      menu:setVisible to match). Those three literals are the coupling;
	      they are MenuController's and Menu.luau's names;
	    * the HumanoidRootPart's Anchored and the Humanoid's WalkSpeed,
	      JumpPower/JumpHeight — saved, then unanchored and given
	      StarterPlayer's defaults if they were zeroed;
	    * the camera. MenuController holds `Workspace.CurrentCamera`
	      Scriptable and may be orbiting it from its own RenderStepped
	      connection, which would overwrite any CFrame the default camera
	      module writes. So we do not fight it for that camera: a fresh
	      Camera (Custom, subject our Humanoid) becomes CurrentCamera, the
	      default camera module follows the swap, and the menu's orbit keeps
	      turning the old camera nobody is looking through. BACK makes the
	      old camera current again — exactly as it was, still Scriptable,
	      still orbiting — and destroys ours.
	  If the menu closes WHILE we are in the room (a local launch: LaunchRun
	  mode "local" — MenuController thaws the character and hides the menu
	  itself), the snapshot of the menu freeze is dropped rather than
	  restored: restoring it would freeze a player whose run just started. A
	  respawn (the server says `on = false` with no `back`) drops the
	  character half of the snapshot for the same reason.
	  The one thing not undone: MenuController re-hides the frozen character
	  with LocalTransparencyModifier every frame, from a connection only it
	  holds. In the MENU role you walk the room invisible to yourself.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Workspace = game:GetService("Workspace")
local ContextActionService = game:GetService("ContextActionService")
local Lighting = game:GetService("Lighting")
local StarterPlayer = game:GetService("StarterPlayer")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local UI = script.Parent:WaitForChild("UI")
local Theme = require(UI:WaitForChild("Theme"))
local Screen = require(UI:WaitForChild("Screen")) -- ONE HUD (2026-10-15): the canvas, centred and emulation-aware
local C = Theme.C
local FACE = Theme.FACE

local DevEvent = Remotes.get("DevEvent")
local DevRequest = Remotes.fn("DevRequest")
local LaunchRun = Remotes.get("LaunchRun")

-- MenuController's / Menu.luau's names (see "THE PREVIEW ROOM" above)
local MENU_GUI = "BrokeStreetMenu"
local MENU_BLUR = "BrokeStreetMenuBlur"
local MENU_SINK = "BrokeStreetMenuSink"
local PREVIEW_FOV = 70

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- ─────────────────────────────────────────────────────────────────────
-- constants (logical pixels against CANVAS_H)
-- ─────────────────────────────────────────────────────────────────────
local DISPLAY_ORDER = 200
local CANVAS_H = 900
local CANVAS_MIN, CANVAS_MAX = 0.75, 2.00

local PANEL_W, PANEL_H = 980, 640
local HEADER_H = 52
local RAIL_W = 150
local LOG_W = 300
local GAP = 10
local EDGE_PAD = 12
local CHIP_W, CHIP_EDGE = 48, 6

local T_SMALL = 16   -- the floor: 14.95px at 1393x841
local T_BODY = 17
local T_HEAD = 22

local ALT_W = 112   -- TESTER (2026-10-18): a row's second button (TAKE OFF)
local CLICK_GAP = 0.25
local REQUEST_TIMEOUT = 15
local CONFIRM_WINDOW = 3
local LOG_CAP = 200

local RESERVED_KEYS = { E = true, R = true, P = true, F = true, G = true, Escape = true,
	W = true, A = true, S = true, D = true, Space = true }

local function resolveKey(name: any): Enum.KeyCode
	if typeof(name) == "string" and not RESERVED_KEYS[name] then
		local ok, code = pcall(function() return (Enum.KeyCode :: any)[name] end)
		if ok and typeof(code) == "EnumItem" then
			return code :: any
		end
	end
	if name ~= nil and name ~= "F2" then
		warn("[DevPanel] toggle key " .. tostring(name) .. " is taken or unknown; using F2")
	end
	return Enum.KeyCode.F2
end

-- ─────────────────────────────────────────────────────────────────────
-- state
-- ─────────────────────────────────────────────────────────────────────
local built = false
local key: Enum.KeyCode = resolveKey(((Config :: any).DEV or {}).KEY)

local st = {
	hello = nil :: any,
	open = false,
	tab = "PLAYTEST",
	groups = {} :: { string },
	actions = {} :: { any },
	byId = {} :: { [string]: any }, -- TESTER (2026-10-18): for a row's second button
	argVals = {} :: { [string]: { [string]: any } },
	confirmUntil = {} :: { [string]: number },
	busy = false,
	busyToken = 0,
	lastClick = 0,
	logN = 0,
	loaded = false,
	tests = {
		available = false,
		running = false,
		message = nil :: string?,
		list = {} :: { any },
		names = {} :: { [string]: string },
		results = {} :: { any },
		passed = 0, failed = 0, skipped = 0,
		lastSummary = nil :: any,
	},
}

local ui: any = {}
local tester: any = nil -- TESTER (2026-10-18): UI/Tester, after the hello

-- ─────────────────────────────────────────────────────────────────────
-- primitives. Fixed TextSize everywhere; the canvas UIScale scales.
-- ─────────────────────────────────────────────────────────────────────
local function label(parent: Instance, face: Font, size: number, colour: Color3, str: string): TextLabel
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

-- A paragraph: wraps, grows downward, never truncates.
local function para(parent: Instance, face: Font, size: number, colour: Color3, str: string): TextLabel
	local t = label(parent, face, size, colour, str)
	t.TextTruncate = Enum.TextTruncate.None
	t.TextWrapped = true
	t.TextYAlignment = Enum.TextYAlignment.Top
	t.AutomaticSize = Enum.AutomaticSize.Y
	t.Size = UDim2.new(1, 0, 0, 0)
	return t
end

-- variant: "gold" (filled, the one to press), "line" (gold outline),
-- "field" (inset), "ghost" (hairline)
local function button(parent: Instance, variant: string, str: string, size: UDim2): TextButton
	local b = Instance.new("TextButton")
	b.AutoButtonColor = false
	b.BorderSizePixel = 0
	b.Size = size
	b.FontFace = FACE.BOLD
	b.TextSize = T_SMALL
	b.Text = str
	b.TextWrapped = false
	b.TextTruncate = Enum.TextTruncate.AtEnd
	local fill, ink = C.PANEL, C.INK
	if variant == "gold" then
		fill, ink = C.ACCENT, C.GOLD_INK
	elseif variant == "field" then
		fill = C.FIELD
	end
	b.BackgroundColor3 = fill
	b.TextColor3 = ink
	Theme.corner(b, 8)
	if variant == "line" or variant == "field" then
		local s = Theme.stroke(b, C.GOLD_DEEP, 1.2)
		s.Name = "Edge"
	elseif variant == "ghost" then
		local s = Theme.stroke(b, C.EDGE, 1)
		s.Name = "Edge"
	end
	-- The resting fill lives in an attribute, so a tab that is recoloured
	-- when selected is not put back to its old colour by the next MouseLeave.
	b:SetAttribute("Fill", fill)
	local function rest(): Color3
		local f = b:GetAttribute("Fill")
		return if typeof(f) == "Color3" then f else fill
	end
	b.MouseEnter:Connect(function()
		if b.Active then b.BackgroundColor3 = rest():Lerp(Color3.new(1, 1, 1), 0.10) end
	end)
	b.MouseLeave:Connect(function()
		b.BackgroundColor3 = rest()
	end)
	b.Parent = parent
	return b
end

local function vlist(parent: Instance, pad: number): UIListLayout
	local l = Instance.new("UIListLayout")
	l.FillDirection = Enum.FillDirection.Vertical
	l.Padding = UDim.new(0, pad)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = parent
	return l
end

local function hlist(parent: Instance, pad: number): UIListLayout
	local l = Instance.new("UIListLayout")
	l.FillDirection = Enum.FillDirection.Horizontal
	l.Padding = UDim.new(0, pad)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.VerticalAlignment = Enum.VerticalAlignment.Center
	l.Parent = parent
	return l
end

local function pad(inst: Instance, t: number, r: number, b: number, l: number)
	local p = Instance.new("UIPadding")
	p.PaddingTop = UDim.new(0, t)
	p.PaddingRight = UDim.new(0, r)
	p.PaddingBottom = UDim.new(0, b)
	p.PaddingLeft = UDim.new(0, l)
	p.Parent = inst
end

local function frame(parent: Instance, name: string, size: UDim2, colour: Color3?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.Size = size
	if colour then
		f.BackgroundColor3 = colour
	else
		f.BackgroundTransparency = 1
	end
	f.Parent = parent
	return f
end

local function scroller(parent: Instance, name: string): ScrollingFrame
	local s = Instance.new("ScrollingFrame")
	s.Name = name
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.ScrollBarThickness = 6
	s.ScrollBarImageColor3 = C.GOLD_DEEP
	s.CanvasSize = UDim2.new(0, 0, 0, 0)
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.ScrollingDirection = Enum.ScrollingDirection.Y
	s.Parent = parent
	return s
end

local function clockText(): string
	return os.date("%H:%M:%S") :: any
end

-- ─────────────────────────────────────────────────────────────────────
-- the log (right pane), newest first
-- ─────────────────────────────────────────────────────────────────────
-- tone: "ok" | "refused" | "pass" | "fail" | "info"
local function addLog(tag: string, tone: string, message: string)
	if not ui.logList then return end
	st.logN += 1
	local bar = C.EDGE
	if tone == "refused" then bar = C.WARN
	elseif tone == "pass" then bar = C.UP
	elseif tone == "fail" then bar = C.DOWN
	elseif tone == "info" then bar = C.GOLD_DEEP end

	local e = frame(ui.logList, "Entry", UDim2.new(1, -8, 0, 0), C.PANEL)
	e.AutomaticSize = Enum.AutomaticSize.Y
	e.LayoutOrder = -st.logN
	Theme.corner(e, 6)
	local stripe = frame(e, "Tone", UDim2.new(0, 3, 1, -12), bar)
	stripe.Position = UDim2.fromOffset(0, 6) -- TESTER (2026-10-18): clear of the entry's rounded corners (UiCorners: it poked 2.3 px out)
	stripe.ZIndex = 2

	local body = frame(e, "Body", UDim2.new(1, 0, 0, 0))
	body.AutomaticSize = Enum.AutomaticSize.Y
	pad(body, 5, 8, 6, 12)
	vlist(body, 2)

	local top = frame(body, "Top", UDim2.new(1, 0, 0, 20))
	top.LayoutOrder = 1
	local t = label(top, FACE.NUM, T_SMALL, C.DIM, clockText())
	t.Size = UDim2.new(0, 74, 1, 0)
	local g = label(top, FACE.MED, T_SMALL, C.ACCENT, tag)
	g.Position = UDim2.fromOffset(78, 0)
	g.Size = UDim2.new(1, -78, 1, 0)

	local m = para(body, FACE.BODY, T_SMALL, C.INK, message)
	m.LayoutOrder = 2

	-- keep the pane bounded
	local entries = {}
	for _, c in ipairs(ui.logList:GetChildren()) do
		if c:IsA("Frame") then table.insert(entries, c) end
	end
	if #entries > LOG_CAP then
		table.sort(entries, function(a, b) return a.LayoutOrder > b.LayoutOrder end)
		for i = 1, #entries - LOG_CAP do
			entries[i]:Destroy()
		end
	end
	ui.logList.CanvasPosition = Vector2.new(0, 0)
end

-- ─────────────────────────────────────────────────────────────────────
-- requests
-- ─────────────────────────────────────────────────────────────────────
-- `click` requests are throttled and one-at-a-time; loads are not.
local function request(payload: any, click: boolean): any
	if click then
		local now = os.clock()
		if st.busy then
			addLog("PANEL", "refused", "Still waiting on the last request.")
			return nil
		end
		if now - st.lastClick < CLICK_GAP then return nil end
		st.lastClick = now
		st.busy = true
		st.busyToken += 1
		local token = st.busyToken
		task.delay(REQUEST_TIMEOUT, function()
			if st.busy and st.busyToken == token then
				st.busy = false
				addLog("PANEL", "refused", "No answer from the server after 15s.")
			end
		end)
	end
	local ok, res = pcall(function()
		return DevRequest:InvokeServer(payload)
	end)
	if click then st.busy = false end
	if not ok then
		addLog("PANEL", "refused", "Request failed: " .. tostring(res))
		return nil
	end
	return res
end

-- ─────────────────────────────────────────────────────────────────────
-- the argument pickers
-- ─────────────────────────────────────────────────────────────────────
local function closePopover()
	if ui.popover then ui.popover:Destroy() ui.popover = nil end
	if ui.catcher then ui.catcher:Destroy() ui.catcher = nil end
end

-- Canvas-logical position of a GUI object inside the panel.
local function inPanel(obj: GuiObject): Vector2
	local s = (ui.scale and ui.scale.Scale) or 1
	if s <= 0 then s = 1 end
	return (obj.AbsolutePosition - ui.panel.AbsolutePosition) / s
end

local function openPopover(anchor: GuiObject, options: { string }, current: string, pick: (string) -> ())
	closePopover()
	local catcher = Instance.new("TextButton")
	catcher.Name = "PopoverCatcher"
	catcher.Text = ""
	catcher.AutoButtonColor = false
	catcher.BackgroundTransparency = 1
	catcher.Size = UDim2.fromScale(1, 1)
	catcher.ZIndex = 49
	catcher.Parent = ui.panel
	catcher.Activated:Connect(closePopover)
	ui.catcher = catcher

	local rowH, w = 30, 190
	local h = math.min(#options * (rowH + 2) + 8, 300)
	local at = inPanel(anchor)
	local panelH = ui.panel.AbsoluteSize.Y / math.max((ui.scale and ui.scale.Scale) or 1, 0.01)
	local y = at.Y + anchor.AbsoluteSize.Y / math.max((ui.scale and ui.scale.Scale) or 1, 0.01) + 4
	if y + h > panelH - 8 then y = math.max(at.Y - h - 4, 8) end

	local pop = scroller(ui.panel, "Popover")
	pop.BackgroundTransparency = 0
	pop.BackgroundColor3 = C.BG
	pop.ZIndex = 50
	pop.Size = UDim2.fromOffset(w, h)
	pop.Position = UDim2.fromOffset(at.X, y)
	Theme.corner(pop, 8)
	Theme.stroke(pop, C.GOLD_DEEP, 1.4)
	pad(pop, 4, 4, 4, 4)
	vlist(pop, 2)
	ui.popover = pop

	for i, opt in ipairs(options) do
		local b = button(pop, if opt == current then "gold" else "field", opt, UDim2.new(1, -8, 0, rowH))
		b.LayoutOrder = i
		b.FontFace = FACE.NUM
		b.ZIndex = 51
		b.Activated:Connect(function()
			closePopover()
			pick(opt)
		end)
	end
end

local function snap(a: any, v: number): number
	local step = tonumber(a.step) or 1
	local min, max = tonumber(a.min) or 0, tonumber(a.max) or 0
	v = math.clamp(v, min, max)
	v = min + math.floor((v - min) / step + 0.5) * step
	return math.clamp(v, min, max)
end

-- One picker: its arg label in DIM above, the control in white below.
local function picker(parent: Instance, actionId: string, a: any, order: number)
	local vals = st.argVals[actionId]
	local isEnum = a.kind == "enum"
	local w = if isEnum then 150 else 128
	local box = frame(parent, "Arg_" .. tostring(a.key), UDim2.fromOffset(w, 44))
	box.LayoutOrder = order
	local cap = label(box, FACE.MED, T_SMALL, C.DIM, tostring(a.label))
	cap.Size = UDim2.new(1, 0, 0, 17)

	if isEnum then
		local b = button(box, "field", tostring(vals[a.key]), UDim2.new(1, 0, 0, 26))
		b.Position = UDim2.fromOffset(0, 18)
		b.FontFace = FACE.NUM
		b.Activated:Connect(function()
			openPopover(b, a.options, vals[a.key], function(opt)
				vals[a.key] = opt
				b.Text = opt
			end)
		end)
	else
		local minus = button(box, "line", "-", UDim2.fromOffset(28, 26))
		minus.Position = UDim2.fromOffset(0, 18)
		local plus = button(box, "line", "+", UDim2.fromOffset(28, 26))
		plus.Position = UDim2.new(1, -28, 0, 18)
		local tb = Instance.new("TextBox")
		tb.Name = "Value"
		tb.BorderSizePixel = 0
		tb.BackgroundColor3 = C.FIELD
		tb.Size = UDim2.new(1, -64, 0, 26)
		tb.Position = UDim2.fromOffset(32, 18)
		tb.FontFace = FACE.NUM
		tb.TextSize = T_SMALL
		tb.TextColor3 = C.INK
		tb.TextWrapped = false
		tb.ClearTextOnFocus = false
		tb.Text = tostring(vals[a.key])
		tb.Parent = box
		Theme.corner(tb, 6)
		local function set(v: number)
			vals[a.key] = snap(a, v)
			tb.Text = tostring(vals[a.key])
		end
		local function bump(dir: number)
			local mult = if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)
				or UserInputService:IsKeyDown(Enum.KeyCode.RightShift) then 10 else 1
			set((tonumber(vals[a.key]) or 0) + dir * (tonumber(a.step) or 1) * mult)
		end
		minus.Activated:Connect(function() bump(-1) end)
		plus.Activated:Connect(function() bump(1) end)
		tb.FocusLost:Connect(function()
			local n = tonumber(tb.Text)
			if n then set(n) else tb.Text = tostring(vals[a.key]) end
		end)
	end
end

-- ─────────────────────────────────────────────────────────────────────
-- the middle pane
-- ─────────────────────────────────────────────────────────────────────
local function freshContent(): Frame
	closePopover()
	if ui.content then ui.content:Destroy() end
	local c = frame(ui.mid, "Content", UDim2.new(1, -10, 0, 0))
	c.AutomaticSize = Enum.AutomaticSize.Y
	vlist(c, 6)
	ui.content = c
	ui.mid.CanvasPosition = Vector2.new(0, 0)
	ui.testsView = nil
	return c
end

local function sectionHeader(parent: Instance, text: string, order: number)
	local h = frame(parent, "Section", UDim2.new(1, 0, 0, 28))
	h.LayoutOrder = order
	local t = label(h, FACE.MED, T_SMALL, C.DIM, string.upper(text))
	t.Size = UDim2.new(1, 0, 1, -3)
	local line = frame(h, "Rule", UDim2.new(1, 0, 0, 1), C.GOLD_DEEP)
	line.Position = UDim2.new(0, 0, 1, -1)
	line.BackgroundTransparency = 0.35
end

local function note(parent: Instance, text: string, order: number)
	local p = para(parent, FACE.BODY, T_BODY, C.INK, text)
	p.LayoutOrder = order
end

local function onAction(a: any, row: any)
	if not a.allowed then
		addLog(a.label, "refused", tostring(a.why or "Not available here."))
		return
	end
	if a.confirm then
		local until_ = st.confirmUntil[a.id]
		if not until_ or os.clock() > until_ then
			st.confirmUntil[a.id] = os.clock() + CONFIRM_WINDOW
			row.main.Text = "CLICK AGAIN TO CONFIRM"
			row.main.TextColor3 = C.WARN
			task.delay(CONFIRM_WINDOW, function()
				if row.main.Parent and st.confirmUntil[a.id] and os.clock() >= st.confirmUntil[a.id] then
					st.confirmUntil[a.id] = nil
					row.main.Text = a.label
					row.main.TextColor3 = C.INK
				end
			end)
			return
		end
		st.confirmUntil[a.id] = nil
		row.main.Text = a.label
		row.main.TextColor3 = C.INK
	end
	local res = request({ op = "run", id = a.id, args = st.argVals[a.id] }, true)
	if typeof(res) == "table" then
		addLog(a.label, if res.ok then "ok" else "refused", tostring(res.message))
	end
end

local function actionRow(parent: Instance, a: any, order: number)
	local args = if typeof(a.args) == "table" then a.args else {}
	if not st.argVals[a.id] then
		local v = {}
		for _, x in ipairs(args) do v[x.key] = x.default end
		st.argVals[a.id] = v
	end

	local hasSub = (a.sub ~= nil) or (not a.allowed)
	local h = if #args > 0 then 48 elseif hasSub then 46 else 38
	local row = frame(parent, "Row_" .. a.id, UDim2.new(1, 0, 0, h))
	row.LayoutOrder = order

	local pickersW = 0
	for _, x in ipairs(args) do
		pickersW += (if x.kind == "enum" then 150 else 128) + 8
	end
	-- TESTER (2026-10-18): a second button on the row (TRY ON's TAKE OFF)
	local altDef = if typeof(a.alt) == "string" then st.byId[a.alt] else nil
	local altW = if altDef then ALT_W + 8 else 0
	pickersW += altW

	local b = button(row, "field", "", UDim2.new(1, -pickersW, 1, 0))
	b.Name = "Action"
	if not a.mutates then
		local e = b:FindFirstChild("Edge")
		if e and e:IsA("UIStroke") then e.Color = C.EDGE end
	end
	local main = label(b, FACE.BOLD, T_BODY, C.INK, tostring(a.label))
	local sub: TextLabel? = nil
	if hasSub then
		main.Position = UDim2.fromOffset(12, 4)
		main.Size = UDim2.new(1, -20, 0, 20)
		local subText = if not a.allowed then tostring(a.why) else tostring(a.sub)
		sub = label(b, FACE.MED, T_SMALL, if a.allowed then C.DIM else C.WARN, subText)
		sub.Position = UDim2.fromOffset(12, 24)
		sub.Size = UDim2.new(1, -20, 0, 18)
		-- PLAYTEST rows (2026-10-05): the sub is what to look for, so it
		-- wraps and the row grows instead of truncating
		if a.wrap and a.allowed and #args == 0 then
			sub.TextTruncate = Enum.TextTruncate.None
			sub.TextWrapped = true
			sub.TextYAlignment = Enum.TextYAlignment.Top
			sub.AutomaticSize = Enum.AutomaticSize.Y
			b.Size = UDim2.new(1, 0, 0, h)
			b.AutomaticSize = Enum.AutomaticSize.Y
			local bp = Instance.new("UIPadding")
			bp.PaddingBottom = UDim.new(0, 6)
			bp.Parent = b
			row.AutomaticSize = Enum.AutomaticSize.Y
		end
	else
		main.Position = UDim2.fromOffset(12, 0)
		main.Size = UDim2.new(1, -20, 1, 0)
	end
	if not a.allowed then
		b.BackgroundTransparency = 0.5
		main.TextTransparency = 0.4
	end
	local handle = { main = main }
	b.Activated:Connect(function()
		onAction(a, handle)
	end)

	if altDef then
		local alt = button(row, "line", tostring(a.altLabel or altDef.label), UDim2.new(0, ALT_W, 1, 0))
		alt.Name = "Alt"
		alt.AnchorPoint = Vector2.new(1, 0)
		alt.Position = UDim2.new(1, 0, 0, 0)
		local altHandle = { main = alt }
		alt.Activated:Connect(function()
			onAction(altDef, altHandle)
		end)
	end

	if #args > 0 then
		local holder = frame(row, "Args", UDim2.new(0, pickersW - altW, 1, 0))
		holder.Position = UDim2.new(1, -pickersW, 0, 0)
		local l = hlist(holder, 8)
		l.HorizontalAlignment = Enum.HorizontalAlignment.Right
		for i, x in ipairs(args) do
			picker(holder, a.id, x, i)
		end
	end
end

local renderTab: (string) -> () = function(_: string) end

-- ── TESTS ─────────────────────────────────────────────────────────
local function testName(id: string): string
	return st.tests.names[id] or id
end

local function resultRow(parent: Instance, r: any, order: number)
	local tone = if r.skipped then "skip" elseif r.ok then "pass" else "fail"
	local row = frame(parent, "Result", UDim2.new(1, 0, 0, 0), C.PANEL)
	row.AutomaticSize = Enum.AutomaticSize.Y
	row.LayoutOrder = order
	Theme.corner(row, 6)
	local stripe = frame(row, "Tone", UDim2.new(0, 3, 1, -12),
		if tone == "pass" then C.UP elseif tone == "fail" then C.DOWN else C.EDGE)
	stripe.Position = UDim2.fromOffset(0, 6) -- TESTER (2026-10-18): clear of the row's rounded corners, as the log's
	stripe.ZIndex = 2
	local body = frame(row, "Body", UDim2.new(1, 0, 0, 0))
	body.AutomaticSize = Enum.AutomaticSize.Y
	pad(body, 4, 10, 5, 12)
	vlist(body, 2)

	local top = frame(body, "Top", UDim2.new(1, 0, 0, 20))
	top.LayoutOrder = 1
	local badge = label(top, FACE.NUMB, T_SMALL,
		if tone == "pass" then C.UP elseif tone == "fail" then C.DOWN else C.DIM,
		if tone == "pass" then "PASS" elseif tone == "fail" then "FAIL" else "SKIP")
	badge.Size = UDim2.new(0, 48, 1, 0)
	local nm = label(top, FACE.BOLD, T_SMALL, C.INK, testName(tostring(r.id)))
	nm.Position = UDim2.fromOffset(52, 0)
	nm.Size = UDim2.new(1, -52 - 70, 1, 0)
	local ms = label(top, FACE.NUM, T_SMALL, C.INK, ("%dms"):format(math.floor(tonumber(r.ms) or 0)))
	ms.Size = UDim2.new(0, 66, 1, 0)
	ms.Position = UDim2.new(1, -66, 0, 0)
	ms.TextXAlignment = Enum.TextXAlignment.Right

	-- failures (and skips with a reason) are expanded; a pass is one line
	if tone ~= "pass" and r.detail and tostring(r.detail) ~= "" then
		local d = para(body, FACE.BODY, T_SMALL, C.INK, tostring(r.detail))
		d.LayoutOrder = 2
	end
end

local function updateTestCounts()
	local v = ui.testsView
	if not v then return end
	local t = st.tests
	v.passed.Text = tostring(t.passed)
	v.failed.Text = tostring(t.failed)
	v.skipped.Text = tostring(t.skipped)
	v.total.Text = tostring(#t.list)
	if not t.available then
		v.status.Text = t.message or "No test runner in this server."
	elseif t.running then
		v.status.Text = ("Running. %d result(s) in."):format(#t.results)
	elseif t.lastSummary then
		local s = t.lastSummary
		v.status.Text = ("Last run%s: %d passed, %d failed, %d skipped in %.1fs.%s"):format(
			if s.filter then (" (" .. tostring(s.filter) .. ")") else "",
			tonumber(s.passed) or 0, tonumber(s.failed) or 0, tonumber(s.skipped) or 0,
			(tonumber(s.ms) or 0) / 1000,
			if s.error then (" Runner error: " .. tostring(s.error)) else "")
	else
		v.status.Text = ("%d test(s). Idle."):format(#t.list)
	end
end

local function runTests(filter: string?)
	local res = request({ op = "runTests", filter = filter }, true)
	if typeof(res) ~= "table" then return end
	if res.ok then
		st.tests.running = true
		st.tests.results = {}
		st.tests.passed, st.tests.failed, st.tests.skipped = 0, 0, 0
		st.tests.lastSummary = nil
		addLog("TESTS", "info", tostring(res.message))
		if st.tab == "TESTS" then renderTab("TESTS") end
	else
		addLog("TESTS", "refused", tostring(res.message))
	end
end

local function loadTests()
	local res = request({ op = "tests" }, false)
	if typeof(res) ~= "table" then return end
	local t = st.tests
	t.available = res.available == true
	t.running = res.running == true
	t.message = if res.ok then nil else tostring(res.message)
	if typeof(res.tests) == "table" then
		t.list = res.tests
		t.names = {}
		for _, x in ipairs(res.tests) do
			t.names[tostring(x.id)] = ("%s · %s"):format(tostring(x.suite), tostring(x.name))
		end
	end
end

local function renderTests(c: Frame)
	local t = st.tests
	local n = 0
	local function nextOrder(): number n += 1 return n end

	-- the four counts: label grey, number white (or green/red)
	local counts = frame(c, "Counts", UDim2.new(1, 0, 0, 50))
	counts.LayoutOrder = nextOrder()
	hlist(counts, 10)
	local view: any = {}
	for i, spec in ipairs({
		{ "passed", "PASSED", C.UP }, { "failed", "FAILED", C.DOWN },
		{ "skipped", "SKIPPED", C.INK }, { "total", "TESTS", C.INK },
	}) do
		local cell = frame(counts, "Count", UDim2.fromOffset(100, 50), C.PANEL)
		cell.LayoutOrder = i
		Theme.corner(cell, 6)
		local cap = label(cell, FACE.MED, T_SMALL, C.DIM, spec[2])
		cap.Position = UDim2.fromOffset(10, 3)
		cap.Size = UDim2.new(1, -14, 0, 18)
		local val = label(cell, FACE.NUMB, 20, spec[3], "0")
		val.Position = UDim2.fromOffset(10, 22)
		val.Size = UDim2.new(1, -14, 0, 24)
		view[spec[1]] = val
	end

	local status = para(c, FACE.BODY, T_BODY, C.INK, "")
	status.LayoutOrder = nextOrder()
	view.status = status

	local bar = frame(c, "Buttons", UDim2.new(1, 0, 0, 36))
	bar.LayoutOrder = nextOrder()
	hlist(bar, 8)
	local all = button(bar, "gold", "RUN ALL", UDim2.fromOffset(140, 34))
	all.LayoutOrder = 1
	all.Activated:Connect(function() runTests(nil) end)
	local refresh = button(bar, "line", "REFRESH LIST", UDim2.fromOffset(150, 34))
	refresh.LayoutOrder = 2
	refresh.Activated:Connect(function()
		loadTests()
		renderTab("TESTS")
	end)
	if not t.available then
		all.Active = false
		all.BackgroundTransparency = 0.5
	end

	-- one button per suite, in first-seen order
	local suites, seen = {}, {}
	for _, x in ipairs(t.list) do
		local s = tostring(x.suite)
		if not seen[s] then
			seen[s] = true
			table.insert(suites, s)
		end
	end
	if #suites > 0 then
		sectionHeader(c, "SUITES", nextOrder())
		local grid = frame(c, "Suites", UDim2.new(1, 0, 0, 0))
		grid.AutomaticSize = Enum.AutomaticSize.Y
		grid.LayoutOrder = nextOrder()
		local g = Instance.new("UIGridLayout")
		g.CellSize = UDim2.fromOffset(170, 32)
		g.CellPadding = UDim2.fromOffset(8, 8)
		g.SortOrder = Enum.SortOrder.LayoutOrder
		g.Parent = grid
		for i, s in ipairs(suites) do
			local sb = button(grid, "line", s, UDim2.fromOffset(170, 32))
			sb.LayoutOrder = i
			sb.Activated:Connect(function() runTests(s) end)
		end
	end

	sectionHeader(c, "RESULTS", nextOrder())
	local results = frame(c, "Results", UDim2.new(1, 0, 0, 0))
	results.AutomaticSize = Enum.AutomaticSize.Y
	results.LayoutOrder = nextOrder()
	vlist(results, 4)
	view.results = results
	for i, r in ipairs(t.results) do
		resultRow(results, r, i)
	end
	if #t.results == 0 then
		local empty = para(results, FACE.BODY, T_BODY, C.INK, "No results yet.")
		empty.Name = "Empty"
		empty.LayoutOrder = 0
	end

	ui.testsView = view
	updateTestCounts()
end

renderTab = function(tab: string)
	if not ui.mid then return end
	st.tab = tab
	for name, b in pairs(ui.tabs) do
		local on = name == tab
		b.BackgroundColor3 = if on then C.ACCENT else C.PANEL
		b:SetAttribute("Fill", b.BackgroundColor3)
		b.TextColor3 = if on then C.GOLD_INK else C.INK
	end
	local c = freshContent()
	if tab == "TESTS" then
		renderTests(c)
		return
	end
	if not st.loaded then
		note(c, "Loading the action list.", 1)
		return
	end
	local order = 0
	local lastSection = nil
	local any = false
	for _, a in ipairs(st.actions) do
		if a.group == tab and not a.hidden then -- TESTER (2026-10-18): hidden = only another row's second button
			any = true
			if a.section and a.section ~= lastSection then
				order += 1
				sectionHeader(c, a.section, order)
				lastSection = a.section
			end
			order += 1
			actionRow(c, a, order)
		end
	end
	if not any then
		note(c, "Nothing in this group.", 1)
	end
end

-- ─────────────────────────────────────────────────────────────────────
-- build: only ever after an authorised hello
-- ─────────────────────────────────────────────────────────────────────
local function setOpen(on: boolean)
	if not ui.panel then return end
	st.open = on
	ui.panel.Visible = on
	ui.close.Modal = on
	if not on then closePopover() end
	ui.chip.BackgroundColor3 = if on then C.GOLD_WASH else C.ACCENT
	ui.chip.TextColor3 = if on then C.ACCENT else C.GOLD_INK
end

local function rebuildTabs()
	for _, b in pairs(ui.tabs) do b:Destroy() end
	ui.tabs = {}
	local names = table.clone(st.groups)
	table.insert(names, "TESTS")
	for i, g in ipairs(names) do
		local b = button(ui.rail, "field", g, UDim2.new(1, 0, 0, 34))
		b.LayoutOrder = i
		b.TextXAlignment = Enum.TextXAlignment.Left
		local p = Instance.new("UIPadding")
		p.PaddingLeft = UDim.new(0, 12)
		p.Parent = b
		b.Activated:Connect(function()
			renderTab(g)
		end)
		ui.tabs[g] = b
	end
	if not table.find(names, st.tab) then st.tab = names[1] or "TESTS" end
end

local function loadList()
	local res = request({ op = "list" }, false)
	if typeof(res) ~= "table" or not res.ok then
		addLog("PANEL", "refused", "Could not load the action list: " ..
			tostring(typeof(res) == "table" and res.message or "no answer"))
		return
	end
	st.groups = if typeof(res.groups) == "table" then res.groups else {}
	st.actions = if typeof(res.actions) == "table" then res.actions else {}
	st.byId = {}
	for _, a in ipairs(st.actions) do
		if typeof(a) == "table" and typeof(a.id) == "string" then st.byId[a.id] = a end
	end
	st.loaded = true
	rebuildTabs()
	loadTests()
	renderTab(st.tab)
	addLog("PANEL", "info", ("%d actions loaded."):format(#st.actions))
end

local function build(hello: any)
	if built then return end
	built = true
	st.hello = hello
	key = resolveKey(hello.key)

	local gui = Instance.new("ScreenGui")
	gui.Name = "BS_DevPanel"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = DISPLAY_ORDER
	gui.Parent = playerGui
	ui.gui = gui

	-- the logical canvas
	local root = frame(gui, "Canvas", UDim2.fromScale(1, 1))
	local scale = Instance.new("UIScale")
	scale.Parent = root
	ui.root, ui.scale = root, scale

	-- THE CHIP
	local chip = Instance.new("TextButton")
	chip.Name = "DevChip"
	chip.AutoButtonColor = false
	chip.BorderSizePixel = 0
	-- 48 wide, 6 from the edge: that keeps it inside the menu's own right
	-- margin (MARGIN_WIDE 56 on a 760 canvas, ~62px at 841 tall), so in the
	-- MENU role it never sits on the cash box or the BACK button.
	chip.Size = UDim2.fromOffset(CHIP_W, 30)
	chip.AnchorPoint = Vector2.new(1, 0)
	chip.BackgroundColor3 = C.ACCENT
	chip.FontFace = FACE.BOLD
	chip.TextSize = T_BODY
	chip.TextColor3 = C.GOLD_INK
	chip.Text = "DEV"
	chip.Parent = root
	Theme.corner(chip, 8)
	Theme.stroke(chip, C.ACCENT, 1.2)
	chip.Activated:Connect(function()
		setOpen(not st.open)
	end)
	ui.chip = chip

	-- THE PANEL
	local panel = frame(root, "Panel", UDim2.fromOffset(PANEL_W, PANEL_H), C.BG)
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.BackgroundTransparency = 0.04
	panel.Visible = false
	panel.Active = true
	Theme.corner(panel, 10)
	Theme.stroke(panel, C.GOLD_DEEP, 1.6)
	ui.panel = panel

	-- header: title in gold, the where-am-I line, close
	local title = label(panel, FACE.BOLD, T_HEAD, C.ACCENT, "DEV PANEL")
	title.Position = UDim2.fromOffset(EDGE_PAD + 4, 0)
	title.Size = UDim2.new(0, 140, 0, HEADER_H)
	local where = label(panel, FACE.MED, T_SMALL, C.INK, "")
	where.Position = UDim2.fromOffset(EDGE_PAD + 150, 0)
	where.Size = UDim2.new(1, -(EDGE_PAD + 150 + 220), 0, HEADER_H)
	where.Text = ("%s · %s ROLE · %s TOGGLES%s"):format(
		if hello.studio then "STUDIO" else "LIVE SERVER",
		tostring(hello.role or "?"),
		key.Name,
		if hello.studio then "" else (" · ALLOWED BY " .. string.upper(tostring(hello.how or "?"))))
	ui.where = where

	local reload = button(panel, "line", "RELOAD", UDim2.fromOffset(90, 32))
	reload.AnchorPoint = Vector2.new(1, 0)
	reload.Position = UDim2.new(1, -(EDGE_PAD + 100), 0, (HEADER_H - 32) / 2)
	reload.Activated:Connect(function()
		loadList()
	end)
	local close = button(panel, "line", "CLOSE", UDim2.fromOffset(90, 32))
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -EDGE_PAD, 0, (HEADER_H - 32) / 2)
	close.Activated:Connect(function()
		setOpen(false)
	end)
	ui.close = close

	local rule = frame(panel, "HeaderRule", UDim2.new(1, -2 * EDGE_PAD, 0, 1), C.GOLD_DEEP)
	rule.Position = UDim2.fromOffset(EDGE_PAD, HEADER_H)
	rule.BackgroundTransparency = 0.35

	local top = HEADER_H + GAP
	local bodyH = -(top + EDGE_PAD)

	-- the tab rail
	local rail = scroller(panel, "Tabs")
	rail.Position = UDim2.fromOffset(EDGE_PAD, top)
	rail.Size = UDim2.new(0, RAIL_W, 1, bodyH)
	rail.ScrollBarThickness = 4
	-- 16 tabs since the NEW tab (2026-10-03): the rail scrolls, and its
	-- buttons shrink to clear the bar rather than sit under it
	rail.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar
	vlist(rail, 4)
	ui.rail = rail
	ui.tabs = {}

	-- the actions
	local mid = scroller(panel, "Actions")
	mid.Position = UDim2.fromOffset(EDGE_PAD + RAIL_W + GAP, top)
	mid.Size = UDim2.new(1, -(EDGE_PAD + RAIL_W + GAP + GAP + LOG_W + EDGE_PAD), 1, bodyH)
	ui.mid = mid

	-- the log
	local logBox = frame(panel, "Log", UDim2.new(0, LOG_W, 1, bodyH))
	logBox.AnchorPoint = Vector2.new(1, 0)
	logBox.Position = UDim2.new(1, -EDGE_PAD, 0, top)
	local logCap = label(logBox, FACE.MED, T_SMALL, C.DIM, "LOG · NEWEST FIRST")
	logCap.Size = UDim2.new(1, -80, 0, 28)
	local clear = button(logBox, "ghost", "CLEAR", UDim2.fromOffset(72, 26))
	clear.AnchorPoint = Vector2.new(1, 0)
	clear.Position = UDim2.new(1, 0, 0, 1)
	local logList = scroller(logBox, "Entries")
	logList.Position = UDim2.fromOffset(0, 32)
	logList.Size = UDim2.new(1, 0, 1, -32)
	vlist(logList, 6)
	ui.logList = logList
	clear.Activated:Connect(function()
		for _, ch in ipairs(logList:GetChildren()) do
			if ch:IsA("Frame") then ch:Destroy() end
		end
	end)

	-- fit the canvas to the viewport, and keep the chip under the top bar
	local function fit()
		-- ONE HUD (2026-10-15): the camera, or a probe's emulated screen
		local vp = Screen.viewport(gui)
		local s = math.clamp(vp.Y / CANVAS_H, CANVAS_MIN, CANVAS_MAX)
		scale.Scale = s
		local w, h = math.floor(vp.X / s), math.floor(vp.Y / s)
		root.Size = UDim2.fromOffset(w, h)
		-- ONE HUD (2026-10-15): OFF-CENTRE class: pinned by its centre (the
		-- emulated screen's under a probe), as Alerts _fitCanvas is
		local e = Screen.emulated(gui)
		root.AnchorPoint = Vector2.new(0.5, 0.5)
		root.Position = if e then UDim2.fromOffset(e.X / 2, e.Y / 2) else UDim2.fromScale(0.5, 0.5)
		local inset = 36
		local ok, topInset = pcall(function() return GuiService:GetGuiInset().Y end)
		if ok and typeof(topInset) == "number" and topInset > 0 then inset = topInset end
		chip.Position = UDim2.new(1, -CHIP_EDGE, 0, math.floor(inset / s) + 64)
		panel.Size = UDim2.fromOffset(math.min(PANEL_W, w - 24), math.min(PANEL_H, h - 24))
	end
	fit()
	local conn: RBXScriptConnection? = nil
	local function watch()
		if conn then conn:Disconnect() end
		local cam = Workspace.CurrentCamera
		if cam then
			conn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
		end
		fit()
	end
	watch()
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watch)
	-- ONE HUD (2026-10-15): a probe's emulation attribute re-fits too
	Screen.onChanged(gui, fit)

	renderTab(st.tab)
	addLog("PANEL", "info", ("Developer panel ready. %s or the DEV chip opens it."):format(key.Name))

	-- TESTER (2026-10-18): the LOAN chip, the golf overlay and ball cam, the
	-- live QUALITY ASSURANCE corner (UI/Tester). Guarded: never the panel's end.
	task.spawn(function()
		local mod = UI:FindFirstChild("Tester")
		if not mod then return end
		local ok, err = pcall(function()
			tester = require(mod) :: any
			tester.start({
				hello = hello, root = root, chip = chip,
				log = function(tag: string, tone: string, msg: string) addLog(tag, tone, msg) end,
				run = function(id: string): any return request({ op = "run", id = id }, true) end,
			})
		end)
		if not ok then
			tester = nil
			addLog("TESTER", "refused", "UI.Tester failed: " .. tostring(err))
		end
	end)
end

-- ─────────────────────────────────────────────────────────────────────
-- the preview room (see "THE PREVIEW ROOM" in the header)
-- ─────────────────────────────────────────────────────────────────────
local preview: any = nil   -- the snapshot, while we are in the room

local function sinkBound(): boolean
	local ok, info = pcall(function()
		return ContextActionService:GetBoundActionInfo(MENU_SINK)
	end)
	return ok and typeof(info) == "table" and next(info) ~= nil
end

-- MenuController's sink, rebuilt: sink while the menu's ScreenGui is up.
local function bindMenuSink()
	pcall(function()
		ContextActionService:BindActionAtPriority(MENU_SINK, function()
			local g: any = playerGui:FindFirstChild(MENU_GUI)
			local up = g ~= nil and g:IsA("ScreenGui") and g.Enabled == true
			return if up then Enum.ContextActionResult.Sink else Enum.ContextActionResult.Pass
		end, false, Enum.ContextActionPriority.High.Value,
			Enum.PlayerActions.CharacterForward,
			Enum.PlayerActions.CharacterBackward,
			Enum.PlayerActions.CharacterLeft,
			Enum.PlayerActions.CharacterRight,
			Enum.PlayerActions.CharacterJump)
	end)
end

local function pivotSelf(cf: any)
	local char = player.Character
	if char and typeof(cf) == "CFrame" then
		pcall(function()
			char:PivotTo(cf)
		end)
	end
end

local function enterPreview(target: any)
	if preview then
		-- already in the room (OPEN twice, or a REBUILD): just move
		pivotSelf(target)
		return
	end
	local char = player.Character
	local shot: any = { char = char, menuGone = false }

	local g: any = playerGui:FindFirstChild(MENU_GUI)
	if g and g:IsA("ScreenGui") then
		shot.gui, shot.guiEnabled = g, g.Enabled
		g.Enabled = false
	end
	local blur: any = Lighting:FindFirstChild(MENU_BLUR)
	if blur and blur:IsA("BlurEffect") then
		shot.blur, shot.blurEnabled = blur, blur.Enabled
		blur.Enabled = false
	end
	if sinkBound() then
		shot.sink = true
		pcall(function()
			ContextActionService:UnbindAction(MENU_SINK)
		end)
	end

	local root: any = char and char:FindFirstChild("HumanoidRootPart")
	local hum: any = char and char:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") then
		shot.root, shot.anchored = root, root.Anchored
		root.Anchored = false
	end
	if hum then
		shot.hum = hum
		shot.walk = hum.WalkSpeed
		shot.useJumpPower = hum.UseJumpPower
		shot.jumpPower = hum.JumpPower
		shot.jumpHeight = hum.JumpHeight
		if hum.WalkSpeed <= 0 then
			hum.WalkSpeed = if StarterPlayer.CharacterWalkSpeed > 0 then StarterPlayer.CharacterWalkSpeed else 16
		end
		if hum.UseJumpPower then
			if hum.JumpPower <= 0 then
				hum.JumpPower = if StarterPlayer.CharacterJumpPower > 0 then StarterPlayer.CharacterJumpPower else 50
			end
		elseif hum.JumpHeight <= 0 then
			hum.JumpHeight = if StarterPlayer.CharacterJumpHeight > 0 then StarterPlayer.CharacterJumpHeight else 7.2
		end
	end
	pivotSelf(target)

	--[[
		ONE camera, switched and put back — not a second Camera made current.
		Measured 2026-09-29: making a new Camera current makes Roblox drop the
		menu's camera, so BACK had nothing to return to and the menu kept
		following the player. MenuController pauses its orbit while the
		player carries BS_InPreview (set before this runs).
	]]
	local cam = Workspace.CurrentCamera
	if cam and cam.CameraType == Enum.CameraType.Scriptable then
		shot.cam = cam
		shot.camType = cam.CameraType
		shot.camCFrame = cam.CFrame
		shot.camFov = cam.FieldOfView
		shot.camSubject = cam.CameraSubject
		cam.CameraType = Enum.CameraType.Custom
		cam.FieldOfView = PREVIEW_FOV
		if hum then cam.CameraSubject = hum end
		if typeof(target) == "CFrame" then
			-- start behind and above, looking at the rows; the camera module
			-- takes over from here
			local from = (target * CFrame.new(0, 3, 10)).Position
			cam.CFrame = CFrame.lookAt(from, target.Position + Vector3.new(0, 1.5, 0))
		end
	end
	preview = shot
end

local function exitPreview(back: any)
	pivotSelf(back)
	local shot = preview
	if not shot then return end
	preview = nil

	if shot.cam and shot.cam.Parent then
		local cam = shot.cam
		cam.CameraType = shot.camType
		cam.CameraSubject = shot.camSubject
		cam.FieldOfView = shot.camFov
		cam.CFrame = shot.camCFrame
	end

	if not shot.menuGone then
		local char = player.Character
		if char ~= nil and char == shot.char then
			if shot.root and shot.root.Parent then
				shot.root.Anchored = shot.anchored
			end
			local hum = shot.hum
			if hum and hum.Parent then
				hum.WalkSpeed = shot.walk
				if shot.useJumpPower then
					hum.JumpPower = shot.jumpPower
				else
					hum.JumpHeight = shot.jumpHeight
				end
			end
		end
		if shot.gui and shot.gui.Parent then shot.gui.Enabled = shot.guiEnabled end
		if shot.blur and shot.blur.Parent then shot.blur.Enabled = shot.blurEnabled end
	end
	if shot.sink and not sinkBound() then
		bindMenuSink()
	end
end

-- A local launch while we are up there: MenuController has thawed us and
-- closed the menu itself. Do not put the freeze back on BACK.
LaunchRun.OnClientEvent:Connect(function(p: any)
	if preview and typeof(p) == "table" and p.mode == "local" then
		preview.menuGone = true
	end
end)

-- ─────────────────────────────────────────────────────────────────────
-- the server
-- ─────────────────────────────────────────────────────────────────────
local function onTest(r: any)
	if typeof(r) ~= "table" then return end
	local t = st.tests
	t.running = true
	table.insert(t.results, r)
	if r.skipped then
		t.skipped += 1
	elseif r.ok then
		t.passed += 1
	else
		t.failed += 1
		addLog("FAIL", "fail", ("%s — %s"):format(testName(tostring(r.id)), tostring(r.detail or "")))
	end
	local v = ui.testsView
	if v and v.results and v.results.Parent then
		local empty = v.results:FindFirstChild("Empty")
		if empty then empty:Destroy() end
		resultRow(v.results, r, #t.results)
	end
	updateTestCounts()
end

local function onTestsDone(s: any)
	if typeof(s) ~= "table" then return end
	local t = st.tests
	t.running = false
	t.lastSummary = s
	-- if nothing streamed (a runner that never called back), use the summary's
	if #t.results == 0 and typeof(s.results) == "table" and #s.results > 0 then
		for _, r in ipairs(s.results) do onTest(r) end
		t.running = false
	end
	t.passed = tonumber(s.passed) or t.passed
	t.failed = tonumber(s.failed) or t.failed
	t.skipped = tonumber(s.skipped) or t.skipped
	addLog("TESTS", if t.failed == 0 and not s.error then "pass" else "fail",
		("%d passed · %d failed · %d skipped in %.1fs%s"):format(
			t.passed, t.failed, t.skipped, (tonumber(s.ms) or 0) / 1000,
			if s.error then (". Runner error: " .. tostring(s.error)) else ""))
	updateTestCounts()
end

DevEvent.OnClientEvent:Connect(function(p: any)
	if typeof(p) ~= "table" then return end
	if p.kind == "hello" then
		if p.dev ~= true or built then return end
		build(p)
		task.spawn(loadList)
		return
	end
	-- before the built check: the server only ever sends this to a dev it
	-- has just moved, and a stranded freeze is worse than a missing panel
	if p.kind == "preview" then
		-- read by MenuController's per-frame hide, locally (never replicates)
		Players.LocalPlayer:SetAttribute("BS_InPreview", if p.on == true then true else nil)
		if p.on == true then
			enterPreview(p.target)
		else
			exitPreview(p.back)
		end
		return
	end
	if not built then return end
	if p.kind == "tutorial" then
		setOpen(false)
		task.spawn(function()
			local mod = UI:FindFirstChild("Tutorial")
			if not mod then
				addLog("TUTORIAL", "refused", "UI.Tutorial is not on this client")
				return
			end
			local ok, err = pcall(function()
				(require(mod) :: any).run(Players.LocalPlayer:WaitForChild("PlayerGui"))
			end)
			if not ok then addLog("TUTORIAL", "refused", tostring(err)) end
		end)
		return
	end
	if p.kind == "tester" then -- TESTER (2026-10-18)
		if tester and tester.onEvent then
			local ok, err = pcall(tester.onEvent, p)
			if not ok then addLog("TESTER", "refused", tostring(err)) end
		end
		return
	end
	if p.kind == "test" then
		onTest(p.result)
	elseif p.kind == "testsDone" then
		onTestsDone(p.summary)
	elseif p.kind == "log" then
		addLog(("%s · %s"):format(tostring(p.display or p.who or "?"), tostring(p.id)),
			if p.ok then "ok" else "refused", tostring(p.message))
	end
end)

-- The push can be missed if this script started late. Ask once. An
-- unauthorised player gets nil back and nothing is built.
task.delay(6, function()
	if built then return end
	local ok, res = pcall(function()
		return DevRequest:InvokeServer({ op = "hello" })
	end)
	if ok and typeof(res) == "table" and res.dev == true and not built then
		build(res)
		loadList()
	end
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed or not built then return end
	if input.KeyCode == key then
		setOpen(not st.open)
	end
end)
