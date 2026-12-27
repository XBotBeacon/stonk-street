--!strict
--[[
	Screen — one answer, for every in-game HUD module, to "how big is the
	screen, is it a phone, and where can I not draw" (PHONE pass, 2026-10-11).

	THE COMPACT RULE is the menu's (UI/Menu.luau SHORT_AT_PX): a screen under
	600 REAL px tall is compact. Every landscape phone is (375-430 tall);
	every desktop window the owner plays in is not (1393x841), so a module
	that only changes its layout behind `Screen.isCompact` cannot move a
	pixel on desktop.

	EMULATION, for probes (Studio has no phone): set a Vector2 attribute
	`BS_EmulateViewport` on a module's ScreenGui, or on PlayerGui to lay out
	every module at once (the gui's own wins). `BS_EmulateSafeX` (real px,
	e.g. 47 for an iPhone notch in landscape) works the same way. A module
	that sizes things in Scale of its ScreenGui calls `Screen.fitRoot` on one
	full-screen root frame: under emulation that root is the emulated screen,
	pinned top-left, so its children lay out exactly as on the phone. Touch is
	emulated separately, by LocalPlayer attribute BS_ForceInput = "touch"
	(InputHints).

	Pure reads, no state: safe to require from anywhere on the client.
]]

local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local Workspace = game:GetService("Workspace")

local InputHints = require(script.Parent:WaitForChild("InputHints"))

local Screen = {}

-- Must match Menu.luau SHORT_AT_PX.
Screen.SHORT_AT_PX = 600
-- The smallest a thumb target may be, real px (InputHints.MIN_TOUCH).
Screen.MIN_TOUCH = InputHints.MIN_TOUCH

local ATTR_VP = "BS_EmulateViewport"
local ATTR_SAFE = "BS_EmulateSafeX"

local function playerGui(): Instance?
	local p = Players.LocalPlayer
	return p and p:FindFirstChildOfClass("PlayerGui")
end

local function screenGuiOf(gui: Instance?): Instance?
	local g = gui
	while g and not g:IsA("ScreenGui") do
		g = g.Parent
	end
	return g
end

local function attr(gui: Instance?, name: string): any
	local g = screenGuiOf(gui)
	local v = g and g:GetAttribute(name)
	if v == nil then
		local pg = playerGui()
		v = pg and pg:GetAttribute(name)
	end
	return v
end

-- The emulated viewport for this gui, or nil when nothing is emulated.
function Screen.emulated(gui: Instance?): Vector2?
	local v = attr(gui, ATTR_VP)
	if typeof(v) == "Vector2" and v.X >= 64 and v.Y >= 64 then
		return v
	end
	return nil
end

--[[
	The screen in REAL px (the emulated one if a probe set it).
	REAL DEVICE (2026-10-21), THE HALF-SCREEN BUG: this read the camera's
	ViewportSize, and on a device with insets that is the SAFE AREA, not the
	screen (Studio's iPhone emulator: 750x381 vs a 874x401 panel, 62 px each
	side, 20 top). Every compact layout here is in TRUE screen px on guis
	switched to ScreenInsets.None (screenSpace), so a canvas sized off the
	camera fell 124 px short of the right edge and everything "centred" at
	vp.X / 2 sat 62 px left of the real centre (her DAY card, the strip, the
	terminal's and the paycheck's backdrops). Now the None probe's size
	(InputHints.screenSize), which is the camera's on a desktop window.
]]
function Screen.viewport(gui: Instance?): Vector2
	local e = Screen.emulated(gui)
	if e then return e end
	local full = InputHints.screenSize()
	if full then return full end
	local cam = Workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	if vp.X < 64 or vp.Y < 64 then
		vp = Vector2.new(1280, 720)
	end
	return vp
end

-- REAL DEVICE (2026-10-21): where AbsolutePosition (0, 0) sits on the true
-- screen (the safe area's left, under Roblox's strip): (62, 78) on Studio's
-- iPhone emulator, (0, 58) on a desktop window. Add it to an abs px to get a
-- true screen px.
function Screen.origin(): Vector2
	local o = InputHints.screenOrigin()
	if o then return o end
	local ok, v = pcall(function() return GuiService:GetGuiInset() end)
	return if ok and typeof(v) == "Vector2" then v else Vector2.zero
end

-- A short screen: a landscape phone. Desktop windows never are.
function Screen.isCompact(gui: Instance?): boolean
	return Screen.viewport(gui).Y < Screen.SHORT_AT_PX
end

-- Roblox's own strip across the top (hamburger, chat, mic), real px.
-- REAL DEVICE (2026-10-21): counted from the TRUE top, so a device's own top
-- inset is in it (78 on the emulator: 20 + the 58 strip); GetGuiInset is
-- only the strip. A non-ignoring gui's y 0 is exactly here.
function Screen.topInset(): number
	local o = InputHints.screenOrigin()
	if o and o.Y > 0 then return o.Y end
	local ok, v = pcall(function() return GuiService:GetGuiInset().Y end)
	if ok and typeof(v) == "number" and v > 0 then return v end
	return 0
end

--[[
	REAL DEVICE (2026-10-21): where a gui's own area starts on the TRUE
	screen, measured (its AbsolutePosition against the None probe's), so it
	is right whatever ScreenInsets / IgnoreGuiInset / device / Studio state
	(a hidden Studio's emulator put a non-ignoring gui at y 20, not under the
	strip at 78). A disabled gui's numbers can be stale: then the rule
	(the side inset unless it is ScreenInsets.None; the strip unless it
	ignores it).
]]
function Screen.guiOrigin(gui: Instance?): Vector2
	local sg = screenGuiOf(gui) :: ScreenGui?
	local full = InputHints.screenOrigin()
	if sg and sg.Enabled and full and sg.AbsoluteSize.X >= 64 then
		local p = sg.AbsolutePosition
		return Vector2.new(p.X + full.X, p.Y + full.Y)
	end
	local l = Screen.guiInsetX(gui)
	local y = if sg and not sg.IgnoreGuiInset then Screen.topInset() else 0
	return Vector2.new(l, y)
end

--[[
	REAL DEVICE (2026-10-21): GuiService.TopbarInset on the TRUE screen.
	Measured against CoreGui.TopBarApp on the emulator: its x is from the safe
	area's left (abs space: Min.X 208 = true 270, where the mic button ends),
	its y from the top of Roblox's strip (abs -GuiInset). nil when the engine
	does not say. { x0, y0, x1, y1 } in true px.
]]
function Screen.topbarRect(): any?
	local ok, ti = pcall(function() return GuiService.TopbarInset end)
	-- a hidden Studio window reports a 1 px wide strip (measured: 0, 0, 1, 58);
	-- that is "not known yet", not a strip that ends at x 1
	if not (ok and typeof(ti) == "Rect" and ti.Width >= 64) then return nil end
	local o = Screen.origin()
	local okI, gi = pcall(function() return GuiService:GetGuiInset() end)
	local strip = if okI and typeof(gi) == "Vector2" then gi.Y else 0
	local top = o.Y - strip
	return { x0 = o.X + ti.Min.X, y0 = top + ti.Min.Y, x1 = o.X + ti.Max.X, y1 = top + ti.Max.Y }
end

--[[
	The real-px x where the games' share of the top strip starts, i.e. the
	right edge of Roblox's left-hand buttons. From GuiService.TopbarInset;
	a conservative 150 if the engine does not say.
]]
function Screen.topbarLeft(): number
	local tb = Screen.topbarRect() -- REAL DEVICE (2026-10-21): true px, not abs
	if tb then return tb.x0 end
	return 150
end

-- The wider side inset (a landscape notch), real px.
function Screen.safeX(gui: Instance?): number
	local ins = InputHints.safeInsets()
	local sx = math.max(ins.left, ins.right)
	local e = attr(gui, ATTR_SAFE)
	if typeof(e) == "number" and e > sx then sx = e end
	return sx
end

-- The bottom inset (home bar), real px.
function Screen.safeBottom(): number
	return InputHints.safeInsets().bottom
end

-- Touch controls are on screen (or emulated with BS_ForceInput).
function Screen.isTouch(): boolean
	return InputHints.isTouch()
end

--[[
	THE COMPACT HUD GRID (real px, origin the screen's true top-left). On a
	phone the HUD and the alerts share one plan so they cannot land on each
	other:

	  band     Roblox's top strip, right of its buttons (TopbarInset), in to
	           the notch: the HUD's day / clock / quota bar and the Bank
	  right    a column under the band's right end, RAIL_W wide: Heat, Bail
	  left     a column under Roblox's buttons, NEWS_W wide: the news stack
	  below    the first free y under the strip

	HUDPanel and Alerts both read it, so moving one moves the other.
]]
Screen.COMPACT_RAIL_W = 170
function Screen.compactGrid(gui: Instance?): any
	local vp = Screen.viewport(gui)
	local inset = Screen.topInset()
	if inset <= 0 then inset = 36 end
	local sx = Screen.safeX(gui)
	local right = vp.X - sx - 8
	local tb = Screen.topbarRect() -- REAL DEVICE (2026-10-21): true px
	if tb and not Screen.emulated(gui) then
		right = math.min(right, tb.x1 - 8)
	end
	local left = math.max(Screen.topbarLeft(), sx) + 8
	local railW = math.min(Screen.COMPACT_RAIL_W, math.floor(vp.X * 0.24))
	return {
		vp = vp,
		inset = inset,
		safeX = sx,
		bandL = left, bandR = right, bandY = 5, bandH = inset - 10,
		below = inset + 4,
		railW = railW, railX = right - railW,
		newsX = sx + 6, newsW = math.min(300, math.floor(vp.X * 0.38)),
	}
end

--[[
	SCREEN SPACE (2026-10-12, the owner's iPhone shots: "a big empty band on
	the left"). Every compact layout in this client is worked out in TRUE
	screen px: the camera's ViewportSize, GuiService.TopbarInset, and the
	notch from InputHints.safeInsets, which it then adds itself. But a
	ScreenGui with IgnoreGuiInset = true is ScreenInsets.DeviceSafeInsets
	(measured in Studio), so on an iPhone its area ALREADY starts 47 px in
	from each side and stops 21 above the bottom: the notch went in twice
	and anything sized off the camera ran past the gui's right edge. On a
	compact screen such a gui is switched to ScreenInsets.None, so its px
	are the screen's and the one inset the layout adds is the only one.
	Desktop windows and iPads (never compact) keep DeviceSafeInsets, so they
	cannot move. Studio has no insets: None and DeviceSafeInsets are the
	same box there, which is why the renders never showed this.
]]
function Screen.screenSpace(gui: ScreenGui)
	if not gui.IgnoreGuiInset and gui.ScreenInsets ~= Enum.ScreenInsets.None then
		return -- a gui under the topbar keeps its insets; fitRoot handles x
	end
	local compact = Screen.isCompact(gui)
	pcall(function()
		gui.ScreenInsets = if compact then Enum.ScreenInsets.None else Enum.ScreenInsets.DeviceSafeInsets
		gui.ClipToDeviceSafeArea = not compact
	end)
end

--[[
	How far in from the screen's left / right edge a gui's own area starts,
	real px (2026-10-12): the device insets when the gui keeps them, 0 when
	it is ScreenInsets.None. fitRoot uses it to put a root's x = 0 on the
	screen's true left edge.
]]
function Screen.guiInsetX(gui: Instance?): (number, number)
	local sg = screenGuiOf(gui) :: ScreenGui?
	if not sg or sg.ScreenInsets == Enum.ScreenInsets.None then return 0, 0 end
	local ins = InputHints.safeInsets()
	return ins.left, ins.right
end

--[[
	Size a module's full-screen root: the whole ScreenGui normally, the
	emulated screen (pinned top-left) under a probe. For a gui that does NOT
	ignore the topbar inset, the emulated root loses the inset off its
	height, as the real one does.
	2026-10-12: on a compact screen the real root also reaches back out over
	the gui's side insets (Screen.guiInsetX), so its px line up with the
	screen-px grid above (compactGrid's bandL / railX / newsX); a desktop
	window and an iPad have no side insets, so nothing moves there.
]]
function Screen.fitRoot(gui: Instance, root: GuiObject)
	local e = Screen.emulated(gui)
	if e then
		local sg = screenGuiOf(gui) :: ScreenGui?
		local dy = if sg and not sg.IgnoreGuiInset then Screen.topInset() else 0
		root.AnchorPoint = Vector2.zero
		-- REAL DEVICE (2026-10-21): the emulated screen starts at the TRUE
		-- left, also on a gui that the device (Studio's emulator) insets
		root.Position = UDim2.fromOffset(-Screen.guiOrigin(gui).X, 0)
		root.Size = UDim2.fromOffset(e.X, math.max(e.Y - dy, 1))
	else
		local l, r = 0, 0
		if Screen.isCompact(gui) then
			l, r = Screen.guiInsetX(gui)
			local sg = screenGuiOf(gui) :: ScreenGui?
			if sg and (l > 0 or r > 0) then
				pcall(function() sg.ClipToDeviceSafeArea = false end)
			end
		end
		root.AnchorPoint = Vector2.zero
		root.Position = UDim2.fromOffset(-l, 0)
		root.Size = UDim2.new(1, l + r, 1, 0)
	end
end

--[[
	FULL BLEED (REAL DEVICE, 2026-10-21). Her phone: the menu's grey, the
	terminal's dim and the paycheck's dark stopped short of the screen's edges
	(14/17/19.png). A backdrop that is Scale(1, 1) of a gui or a canvas is only
	ever as big as the engine says that gui is, and on a device that answer
	depends on ScreenInsets, IgnoreGuiInset, fitRoot, a canvas UIScale and
	which viewport the canvas was sized from. So a backdrop does not trust any
	of them: `fullBleed(f)` gives `f` four strips OUTSIDE its rect, BLEED
	logical px deep (thousands of real px whatever the UIScale), painted
	exactly as `f` is (colour, transparency, Active; a vertical UIGradient's
	end values above and below, the gradient itself at the sides), so the
	paint runs past every edge of every screen. `f` itself is untouched (its
	children and its own fades work as before: the strips follow its
	properties). The gui stops clipping to the safe area. Tagged
	BS_Backdrop, which Shared.FullBleed checks (UiCorners suite).
]]
Screen.BLEED = 4000
function Screen.fullBleed(f: GuiObject): { Frame }
	if f:FindFirstChild("BS_Bleed_T") then
		return {}
	end
	f:SetAttribute("BS_Backdrop", true)
	local M = Screen.BLEED
	local specs = {
		{ "BS_Bleed_T", UDim2.new(0, -M, 0, -M), UDim2.new(1, 2 * M, 0, M), "top" },
		{ "BS_Bleed_B", UDim2.new(0, -M, 1, 0), UDim2.new(1, 2 * M, 0, M), "bottom" },
		{ "BS_Bleed_L", UDim2.new(0, -M, 0, 0), UDim2.new(0, M, 1, 0), "side" },
		{ "BS_Bleed_R", UDim2.new(1, 0, 0, 0), UDim2.new(0, M, 1, 0), "side" },
	}
	local strips: { Frame } = {}
	local kinds: { [Frame]: string } = {}
	for _, sp in ipairs(specs) do
		local s = Instance.new("Frame")
		s.Name = sp[1]
		s.BorderSizePixel = 0
		s.Position = sp[2]
		s.Size = sp[3]
		s.ZIndex = -100 -- under f's own children (Sibling guis); they never overlap f anyway
		s.Parent = f
		kinds[s] = sp[4]
		table.insert(strips, s)
	end
	local function grad(): UIGradient?
		for _, c in ipairs(f:GetChildren()) do
			if c:IsA("UIGradient") and c.Enabled then return c end
		end
		return nil
	end
	local function sync()
		local g = grad()
		for _, s in ipairs(strips) do
			s.BackgroundColor3 = f.BackgroundColor3
			s.Active = f.Active
			local t = f.BackgroundTransparency
			local kind = kinds[s]
			local mine = s:FindFirstChild("BS_BleedGrad")
			if g and kind == "side" then
				if not mine then
					mine = g:Clone()
					mine.Name = "BS_BleedGrad"
					mine.Parent = s
				end
				(mine :: UIGradient).Transparency = g.Transparency;
				(mine :: UIGradient).Rotation = g.Rotation;
				(mine :: UIGradient).Color = g.Color
			elseif g then
				-- above / below: the gradient's end value (a vertical gradient
				-- is what the menu uses; anything else takes its mean)
				local ks = g.Transparency.Keypoints
				local v: number
				local rot = g.Rotation % 360
				if rot == 90 or rot == 270 then
					local first = (rot == 90) == (kind == "top")
					v = if first then ks[1].Value else ks[#ks].Value
				else
					v = 0
					for _, k in ipairs(ks) do v += k.Value end
					v /= #ks
				end
				t = 1 - (1 - t) * (1 - v)
			end
			s.BackgroundTransparency = t
		end
	end
	sync()
	for _, prop in ipairs({ "BackgroundColor3", "BackgroundTransparency", "Active" }) do
		f:GetPropertyChangedSignal(prop):Connect(sync)
	end
	f.ChildAdded:Connect(function(c) if c:IsA("UIGradient") then sync() end end)
	-- a gui that clips to the safe area would cut the strips at the notch
	local function unclip()
		local sg = screenGuiOf(f) :: ScreenGui?
		if sg then pcall(function() sg.ClipToDeviceSafeArea = false end) end
	end
	unclip()
	f.AncestryChanged:Connect(unclip)
	return strips
end

--[[
	The jump button's box, real screen px, or nil off touch (2026-10-12).
	InputHints.thumbZones reads the real TouchGui; under a probe's emulated
	screen that is Studio's window, so this redraws Roblox's own rule
	(70 px at (W-95, H-90) on a small screen) on the emulated one.
]]
function Screen.jumpRect(gui: Instance?): any?
	if not InputHints.isTouch() then return nil end
	local e = Screen.emulated(gui)
	if e then
		local small = math.min(e.X, e.Y) <= 500
		local s = if small then 70 else 120
		local x = if small then e.X - 95 else e.X - 170
		local y = if small then e.Y - 90 else e.Y - 210
		return { x0 = x, y0 = y, x1 = x + s, y1 = y + s }
	end
	local z = InputHints.thumbZones()
	return z and z.right or nil
end

--[[
	Call `fn` whenever the answer above could change: the window resizes, the
	camera is replaced, a probe sets or clears an emulation attribute, the
	notch moves, or the input mode flips. Returns the connections.
]]
function Screen.onChanged(gui: Instance, fn: () -> ()): { RBXScriptConnection }
	local conns: { RBXScriptConnection } = {}
	local camConn: RBXScriptConnection? = nil
	local function watchCam()
		if camConn then camConn:Disconnect() end
		local cam = Workspace.CurrentCamera
		if cam then
			camConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(fn)
		end
	end
	watchCam()
	table.insert(conns, Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		watchCam()
		fn()
	end))
	local sg = screenGuiOf(gui)
	local pg = playerGui()
	for _, holder in ipairs({ sg, pg } :: { Instance? }) do
		if holder then
			table.insert(conns, holder:GetAttributeChangedSignal(ATTR_VP):Connect(fn))
			table.insert(conns, holder:GetAttributeChangedSignal(ATTR_SAFE):Connect(fn))
		end
	end
	table.insert(conns, InputHints.onSafeChanged(fn))
	-- REAL DEVICE (2026-10-21): Roblox's strip reports its size a moment after
	-- the HUD is built; a layout made before that kept the fallback buttons
	-- (the strip came out wide at y 4 on the emulator, under the buttons)
	pcall(function()
		table.insert(conns, GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(fn))
	end)
	table.insert(conns, InputHints.onChanged(function() fn() end))
	return conns
end

return Screen
