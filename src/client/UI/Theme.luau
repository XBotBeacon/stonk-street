--!strict
--[[
	Theme — the UI kit. Every screen in the game is built from these.

	The point is not to save typing. It is that the trading terminal, the menu,
	the shop and the debrief were built by different passes and still have to
	look like one product. Colours come from Config.UI (which mirrors
	docs/DESIGN_SYSTEM.md §2) and fonts from §3.

	Two rules this module enforces for you, because they were the two things
	that kept going wrong:

	  * Every changing NUMBER is monospace (`Theme.num`). A price flicking
	    between 1015.48 and 999.02 in a proportional font shifts the whole row.
	  * `TextScaled` turns wrapping on, which is what split "DAY 1" across two
	    lines. Every helper here sets `TextWrapped = false` unless you ask for
	    a paragraph.

	── WHAT CHANGED IN THE VISUAL OVERHAUL ────────────────────────────
	Three things, and they deliberately propagate to every screen:

	  1. THE GROUND IS NAVY, NOT GREY. Config.UI's BG/PANEL/LINE are a neutral
	     near-black that read as greyscale on a monitor. Frame 05 is navy. The
	     overrides live in `Theme.C` below — Config is not ours to edit, so we
	     copy it and shadow the surface colours. Every meaning colour (up/down/
	     accent) is passed through untouched, because those are information.

	  2. WHITE IS THE DEFAULT TEXT COLOUR. `INK` is now pure white and `DIM` is
	     a light blue-white rather than a mid grey. Grey text was being used for
	     every secondary label in the game and it flattened all of it. DIM is
	     now a rare exception; if you are reaching for it more than once per
	     panel, you want INK.

	  3. REAL FONTS. `Theme.FACE` carries FontFace values — Oswald (heavy
	     condensed caps, matches frame 05's headers) and RobotoMono (every
	     changing number). Both were verified rendering in Studio via
	     TextService:GetTextBoundsAsync before being written down; Oswald's
	     Regular/Medium/SemiBold/Bold are four distinct faces and RobotoMono
	     measures as genuinely monospace. `Theme.FONT` is UNCHANGED and still
	     holds Enum.Font values, because other files assign it directly.
	     Setting `.Font` on an object clobbers `.FontFace`, so prefer
	     `Theme.setFace(obj, role)` over `obj.Font = Theme.FONT.X`.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
-- FLAKES (2026-10-22): snapped by the Studio probe while Studio is hidden (shared/TweenSnap)
local TweenSnap = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TweenSnap"))

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Sfx = require(script.Parent:WaitForChild("Sfx"))

local Theme = {}

-- ───────────────────────────────────────────────────────────────────
-- colour
-- ───────────────────────────────────────────────────────────────────
-- Start from Config.UI so nothing can go missing, then shadow the surfaces.
local C = {}
for k, v in pairs(Config.UI) do
	C[k] = v
end

-- The navy ground (frame 05). Flat, sharp, high contrast — no gradients.
C.BG    = Color3.fromRGB(10, 18, 34)   -- the terminal's own floor
C.PANEL = Color3.fromRGB(16, 28, 50)   -- a card sitting on it
C.FIELD = Color3.fromRGB(24, 40, 68)   -- an inset field or an unselected chip
C.LINE  = Color3.fromRGB(44, 68, 108)  -- divider — navy-tinted, never grey
C.EDGE  = Color3.fromRGB(64, 98, 148)  -- a hairline you are meant to notice

-- Text. White is the default. DIM still exists because some things genuinely
-- are secondary, but it is now a blue-white, not a grey.
C.INK   = Color3.fromRGB(255, 255, 255)
C.DIM   = Color3.fromRGB(176, 196, 226)

-- Gold is structural: it draws the boxes, not the ornament.
C.GOLD_DEEP = Color3.fromRGB(168, 122, 4)   -- a gold border at rest
C.GOLD_INK  = Color3.fromRGB(14, 12, 4)     -- text sitting ON a gold fill
C.GOLD_WASH = Color3.fromRGB(58, 46, 14)    -- a gold-tinted surface

-- UP / DOWN / FLAT / ACCENT / WARN / LED_* come straight from Config and are
-- deliberately untouched: green is up, red is down, gold is money or focus, and
-- none of the three is ever decorative (DESIGN_SYSTEM §2).

C.RADIUS = 10 -- keep the token and the module constant in step

Theme.C = C

Theme.GUTTER = Config.UI.GUTTER
Theme.RADIUS = 10 -- rounder than the old 8; the owner asked for rounded, so round.

-- ───────────────────────────────────────────────────────────────────
-- type
-- ───────────────────────────────────────────────────────────────────
-- Legacy enum roles. UNCHANGED — Menu, Phone and others assign these directly
-- and an enum is what the `.Font` property takes.
Theme.FONT = {
	NUM   = Enum.Font.Code,        -- anything that changes
	BOLD  = Enum.Font.GothamBold,  -- labels, buttons, headings
	BLACK = Enum.Font.GothamBlack, -- big moments only; it loses impact if overused
	BODY  = Enum.Font.Gotham,
}

-- The real faces. Verified in Studio, not guessed:
--   Oswald      four distinct weights render; heavy condensed caps, the closest
--               thing in the platform library to frame 05's headers.
--   RobotoMono  measures monospace (M×8 and i×8 have identical advance) and is
--               6% narrower than legacy Code, so a price row fits more digits.
-- Body stays on the legacy Gotham face: `rbxasset://fonts/families/Gotham.json`
-- is not a loadable family (GetTextBoundsAsync fails on it), and Oswald is far
-- too condensed for a paragraph.
local OSWALD = "rbxasset://fonts/families/Oswald.json"
local MONO   = "rbxasset://fonts/families/RobotoMono.json"

Theme.FACE = {
	NUM   = Font.new(MONO, Enum.FontWeight.Medium),
	NUMB  = Font.new(MONO, Enum.FontWeight.Bold),
	BOLD  = Font.new(OSWALD, Enum.FontWeight.Bold),
	BLACK = Font.new(OSWALD, Enum.FontWeight.Bold), -- Oswald tops out at Bold
	MED   = Font.new(OSWALD, Enum.FontWeight.Medium),
	BODY  = Font.fromEnum(Enum.Font.Gotham),
}

-- Apply a type role. Use this instead of `obj.Font = ...`: assigning `.Font`
-- silently throws the FontFace away and drops you back to the legacy face.
function Theme.setFace(obj: Instance, role: string)
	local face = Theme.FACE[string.upper(role)]
	if not face then return end
	if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then
		obj.FontFace = face
	end
end

-- Motion, from DESIGN_SYSTEM §5. Nothing eases in the world; everything eases
-- on screens.
Theme.TWEEN = {
	FAST = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	BASE = TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	SLOW = TweenInfo.new(0.50, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
}

-- Resolve "up" / "down" / "flat" to the fixed meaning-colours. Never pick a
-- green or a red by hand: on a trading floor those two are information.
function Theme.dirColor(dir: string, led: boolean?): Color3
	if led then
		if dir == "up" then return Theme.C.LED_UP end
		if dir == "down" then return Theme.C.LED_DOWN end
		return Theme.C.FLAT
	end
	if dir == "up" then return Theme.C.UP end
	if dir == "down" then return Theme.C.DOWN end
	return Theme.C.FLAT
end

local function corner(inst: Instance, radius: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or Theme.RADIUS)
	c.Parent = inst
	return c
end
Theme.corner = corner

local function stroke(inst: Instance, color: Color3?, thickness: number?)
	local s = Instance.new("UIStroke")
	s.Color = color or Theme.C.LINE
	s.Thickness = thickness or 1
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end
Theme.stroke = stroke

--[[
	CORNERS (2026-10-18): corner-safe fills inside rounded containers.
	ClipsDescendants clips to a RECTANGLE, never to a UICorner, so a filled
	child that reaches a rounded parent's corner draws a SQUARE corner
	outside the parent's outline (the put-away phone's top-left, her
	screenshot). Shared.CornerLint finds these; these two fix them.

	`innerCorner(child, outer, inset)`: the concentric radius for a child
	inset `inset` px inside a parent of radius `outer` (both in the same,
	pre-UIScale px): outer - inset, never below 0.

	`cornerFill(f, radius, edge?)`: f's fill is drawn by a rounded child,
	"CornerFill", so only the corners that sit in a rounded parent's corner
	are rounded. `radius` is px, or the rounded ancestor itself (its corner
	is then matched in real px, Scale corners and UIScale included). edge "top" rounds the top two (the fill runs `radius` past
	f's bottom and f's own clip cuts it square there), "bottom" the bottom
	two, nil all four. f keeps its colour API: later writes to its
	BackgroundColor3 / BackgroundTransparency are moved onto the fill.
]]
function Theme.innerCorner(child: Instance, outer: number, inset: number): UICorner
	return corner(child, math.max(outer - inset, 0))
end

function Theme.cornerFill(f: GuiObject, radius: number | GuiObject, edge: string?): Frame
	local fill = Instance.new("Frame")
	fill.Name = "CornerFill"
	fill.BorderSizePixel = 0
	fill.BackgroundColor3 = f.BackgroundColor3
	fill.BackgroundTransparency = f.BackgroundTransparency
	fill.ZIndex = 0 -- under f's own children (Sibling guis)
	local rc = corner(fill, 0)
	-- `radius` is px (f's own, pre-UIScale) or the rounded ancestor to match:
	-- its UICorner (Scale and Offset) read in real px, re-read on resize
	local function uiScale(x: Instance?): number
		local k = 1
		while x and not x:IsA("LayerCollector") do
			local u = x:FindFirstChildOfClass("UIScale")
			if u then k *= u.Scale end
			x = x.Parent
		end
		return k
	end
	local function place()
		local r: number
		if typeof(radius) == "number" then
			r = radius
		else
			local anc = radius :: GuiObject
			local c = anc:FindFirstChildOfClass("UICorner")
			local a = anc.AbsoluteSize
			local real = if c then c.CornerRadius.Scale * math.min(a.X, a.Y) + c.CornerRadius.Offset * uiScale(anc) else 0
			r = real / math.max(uiScale(f), 1e-3)
		end
		rc.CornerRadius = UDim.new(0, r)
		if edge == "top" then
			fill.Position = UDim2.new()
			fill.Size = UDim2.new(1, 0, 1, r)
		elseif edge == "bottom" then
			fill.Position = UDim2.fromOffset(0, -r)
			fill.Size = UDim2.new(1, 0, 1, r)
		else
			fill.Position = UDim2.new()
			fill.Size = UDim2.fromScale(1, 1)
		end
	end
	place()
	if typeof(radius) ~= "number" then
		(radius :: GuiObject):GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
		f:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	end
	if edge then f.ClipsDescendants = true end
	-- a gradient tints the fill now, not the empty frame
	for _, g in ipairs(f:GetChildren()) do
		if g:IsA("UIGradient") then g.Parent = fill end
	end
	f.BackgroundTransparency = 1
	f:GetPropertyChangedSignal("BackgroundColor3"):Connect(function()
		fill.BackgroundColor3 = f.BackgroundColor3
	end)
	f:GetPropertyChangedSignal("BackgroundTransparency"):Connect(function()
		if f.BackgroundTransparency < 1 then
			fill.BackgroundTransparency = f.BackgroundTransparency
			f.BackgroundTransparency = 1
		end
	end)
	fill.Parent = f
	return fill
end

function Theme.padding(inst: Instance, px: number?)
	local p = Instance.new("UIPadding")
	local n = UDim.new(0, px or Theme.GUTTER)
	p.PaddingTop, p.PaddingBottom, p.PaddingLeft, p.PaddingRight = n, n, n, n
	p.Parent = inst
	return p
end

-- A panel: the standard dark card everything sits on. No drop shadows (§4).
function Theme.panel(parent: Instance, name: string?): Frame
	local f = Instance.new("Frame")
	f.Name = name or "Panel"
	f.BackgroundColor3 = Theme.C.PANEL
	f.BorderSizePixel = 0
	f.Size = UDim2.fromScale(1, 1)
	corner(f)
	stroke(f)
	f.Parent = parent
	return f
end

-- A bare container with no fill — for layout only.
function Theme.group(parent: Instance, name: string?): Frame
	local f = Instance.new("Frame")
	f.Name = name or "Group"
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Size = UDim2.fromScale(1, 1)
	f.Parent = parent
	return f
end

--[[
	A GOLD BOX. This is the one genuinely new shape in the kit and it is the
	backbone of the redesign: in frame 05 the ticker symbols, the stake amount
	and LAST TRADE all sit inside a gold rectangle. Gold is structure there, not
	trim, so it gets a first-class builder instead of being hand-rolled per call.

	`filled` swaps the border for a solid gold fill — that is the FOCUSED state,
	and it is how you say "this is the one you are trading" without a word.
	Returns the frame; its UIStroke is named "Edge" so callers can retint it.
]]
function Theme.goldBox(parent: Instance, filled: boolean?, radius: number?): Frame
	local f = Instance.new("Frame")
	f.Name = "GoldBox"
	f.BorderSizePixel = 0
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = filled and Theme.C.ACCENT or Theme.C.PANEL
	corner(f, radius or 8)
	local s = stroke(f, filled and Theme.C.ACCENT or Theme.C.GOLD_DEEP, filled and 1 or 1.6)
	s.Name = "Edge"
	f.Parent = parent
	return f
end

-- Retint an existing gold box between focused (filled) and resting (outlined).
function Theme.setGoldFill(boxFrame: Frame, filled: boolean)
	boxFrame.BackgroundColor3 = filled and Theme.C.ACCENT or Theme.C.PANEL
	local s = boxFrame:FindFirstChild("Edge")
	if s and s:IsA("UIStroke") then
		s.Color = filled and Theme.C.ACCENT or Theme.C.GOLD_DEEP
		s.Thickness = filled and 1 or 1.6
	end
end

--[[
	A text label. `kind` picks the font role:
	  "num"   monospace — use for ANY value that changes
	  "label" bold condensed — headings, captions, buttons
	  "big"   the same face at display size — splash moments
	  "body"  regular — paragraphs

	Colour defaults to INK, which is now white. If you are about to pass DIM,
	stop and ask whether the thing is really secondary.

	── THE TEXTSCALED / TEXTWRAPPED TRAP ──────────────────────────────
	READ THIS BEFORE TOUCHING THE TWO LINES BELOW.

	Writing `TextWrapped = false` AFTER `TextScaled = true` does not just turn
	wrapping off — the engine silently turns TextScaled back OFF with it. This
	was measured in Studio, not guessed:

	    TextScaled=true                       -> Scaled=true  Wrapped=true
	    TextScaled=true;  TextWrapped=false   -> Scaled=FALSE Wrapped=false
	    TextWrapped=false; TextScaled=true    -> Scaled=true  Wrapped=true

	This kit used to do the middle one, which meant that EVERY short label in
	the game — which is nearly all of them — was rendering at the raw TextSize
	(8px in this place) instead of scaling to its box. That is the real reason
	the terminal's bottom band was unreadable: it was not the layout, the type
	was 8 pixels tall.

	So the order is fixed: TextWrapped first, TextScaled last. Wrapping ends up
	on, because TextScaled requires it. A short label is kept on one line by
	capping how large it may grow (`Theme.maxSize`), not by fighting the
	property — the engine only wraps when the text is wider than the box, and a
	cap keeps it narrower. DESIGN_SYSTEM §3's rule still holds; this is how you
	actually implement it.
]]
function Theme.text(parent: Instance, kind: string, str: string, color: Color3?): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.BorderSizePixel = 0
	t.Text = str
	t.TextColor3 = color or Theme.C.INK
	t.RichText = true

	if kind == "num" then
		t.FontFace = Theme.FACE.NUM
		t.Name = "Num"
	elseif kind == "big" then
		t.FontFace = Theme.FACE.BLACK
		t.Name = "Big"
	elseif kind == "body" then
		t.FontFace = Theme.FACE.BODY
		t.Name = "Body"
	else
		t.FontFace = Theme.FACE.BOLD
		t.Name = "Label"
	end

	-- Order is load-bearing — see the trap note above. TextWrapped first,
	-- TextScaled last, or the label renders at 8px for the rest of its life.
	t.TextWrapped = false
	t.TextScaled = true
	t.Parent = parent
	return t
end

-- Shorthand for the common case: a changing number.
function Theme.num(parent: Instance, str: string, color: Color3?): TextLabel
	return Theme.text(parent, "num", str, color)
end

--[[
	Cap how large a scaled label may grow, and optionally how small.

	This is the one honest way to keep a short label on a single line: the
	engine only wraps when the text is wider than its box, so holding the size
	down holds the line. It is also what stops `TextScaled` blowing a two-word
	caption up to 80px in a tall box.

	Pass `maxPx` for the ceiling. `minPx` defaults low on purpose — clipped text
	is worse than small text, and the caller's layout is what should be fixed if
	a label is routinely bottoming out.
]]
function Theme.maxSize(label: Instance, maxPx: number, minPx: number?): UITextSizeConstraint
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = math.max(maxPx, 1)
	c.MinTextSize = math.clamp(minPx or 4, 1, c.MaxTextSize)
	c.Parent = label
	return c
end

--[[
	A button. `variant`:
	  "primary"   gold — the one thing you are meant to press
	  "up"        green — LONG, confirm, buy
	  "down"      red — SHORT, close, anything destructive
	  "gold"      outlined in gold — a structural control (stake, leverage)
	  "ghost"     outlined — secondary
	Destructive actions are red and are never placed adjacent to a confirm (§4).

	`radius` is optional and defaults to a properly round corner. Pass a large
	number (or use Theme.pill) for a capsule.
]]
function Theme.button(parent: Instance, variant: string, str: string, radius: number?): TextButton
	local b = Instance.new("TextButton")
	b.Name = "Button"
	b.AutoButtonColor = false
	b.BorderSizePixel = 0
	b.FontFace = Theme.FACE.BOLD
	b.Text = str
	-- Same trap as Theme.text: wrapped first, scaled last, or the caption on
	-- every button in the game renders at the raw TextSize.
	b.TextWrapped = false
	b.TextScaled = true

	local fill, ink
	if variant == "primary" then
		fill, ink = Theme.C.ACCENT, Theme.C.GOLD_INK
	elseif variant == "up" then
		fill, ink = Theme.C.UP, Theme.C.BG
	elseif variant == "down" then
		fill, ink = Theme.C.DOWN, Color3.new(1, 1, 1)
	elseif variant == "gold" then
		fill, ink = Theme.C.PANEL, Theme.C.INK
	else
		fill, ink = Theme.C.PANEL, Theme.C.INK
	end

	b.BackgroundColor3 = fill
	b.TextColor3 = ink
	corner(b, radius or 10)
	if variant == "ghost" then
		stroke(b, Theme.C.EDGE)
	elseif variant == "gold" then
		local s = stroke(b, Theme.C.GOLD_DEEP, 1.6)
		s.Name = "Edge"
	end

	-- Hover/press are handled here so every button in the game reacts the same.
	local base = fill
	local hover = base:Lerp(Color3.new(1, 1, 1), 0.12)
	local press = base:Lerp(Color3.new(0, 0, 0), 0.18)
	b.MouseEnter:Connect(function()
		TweenSnap.create(b, Theme.TWEEN.FAST, { BackgroundColor3 = hover }):Play()
	end)
	b.MouseLeave:Connect(function()
		TweenSnap.create(b, Theme.TWEEN.FAST, { BackgroundColor3 = base }):Play()
	end)
	b.MouseButton1Down:Connect(function()
		TweenSnap.create(b, Theme.TWEEN.FAST, { BackgroundColor3 = press }):Play()
	end)
	b.MouseButton1Up:Connect(function()
		TweenSnap.create(b, Theme.TWEEN.FAST, { BackgroundColor3 = hover }):Play()
	end)

	b.Parent = parent
	-- every button in the game clicks (and hovers) the same way
	Sfx.attach(b)
	return b
end

-- A capsule button. Same thing with the corner run all the way round; use it
-- for steppers, chips and anything small enough that a soft corner reads as a
-- smudge rather than a radius.
function Theme.pill(parent: Instance, variant: string, str: string): TextButton
	return Theme.button(parent, variant, str, 999)
end

-- Grey a control out without destroying it, and report whether it is usable.
function Theme.setEnabled(button: GuiButton, enabled: boolean)
	button.Active = enabled
	button.AutoButtonColor = false
	button.BackgroundTransparency = enabled and 0 or 0.55
	if button:IsA("TextButton") then
		button.TextTransparency = enabled and 0 or 0.5
	end
	local edge = button:FindFirstChild("Edge")
	if edge and edge:IsA("UIStroke") then
		edge.Transparency = enabled and 0 or 0.6
	end
end

function Theme.list(parent: Instance, dir: Enum.FillDirection, pad: number?): UIListLayout
	local l = Instance.new("UIListLayout")
	l.FillDirection = dir
	l.Padding = UDim.new(0, pad or 6)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = parent
	return l
end

-- The dark glass the overlay floats on. Always semi-transparent: you must be
-- able to see the floor through it (DESIGN_SYSTEM §1).
function Theme.scrim(parent: Instance, transparency: number?): Frame
	local f = Instance.new("Frame")
	f.Name = "Scrim"
	f.BackgroundColor3 = Theme.C.BG
	f.BackgroundTransparency = transparency or 0.25
	f.BorderSizePixel = 0
	f.Size = UDim2.fromScale(1, 1)
	f.ZIndex = 0
	f.Parent = parent
	-- REAL DEVICE (2026-10-21): a scrim paints past every screen edge
	-- (Screen.fullBleed; required here, not at the top: Screen -> InputHints
	-- -> Theme)
	local okS, Screen = pcall(function() return require(script.Parent:WaitForChild("Screen")) :: any end)
	if okS and Screen and Screen.fullBleed then Screen.fullBleed(f) end
	return f
end

function Theme.screenGui(name: string, displayOrder: number?): ScreenGui
	local g = Instance.new("ScreenGui")
	g.Name = name
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = true
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.DisplayOrder = displayOrder or 0
	return g
end

-- ═══════════════════════════════════════════════════════════════════
-- NOTIFICATION KIT (2026-09-29). Everything below is ADDITIVE: nothing
-- above this line changed, and nothing that already requires Theme
-- behaves any differently.
--
-- Built for the notification pass (Alerts' event banner, toasts, news
-- rows, the PA banner in Stunts). The owner's note was that the
-- notifications were in a "weird" font while the terminal had the good
-- ones: the banners were Theme.text labels, i.e. TextScaled into boxes
-- 14-18 tall, which both shrank them under the 14px floor and made
-- every line a different size. These helpers are the fixed-size way:
-- a set TextSize in a real face, a measured box, and a fade that moves
-- the whole component at once.
-- ═══════════════════════════════════════════════════════════════════

local TextService = game:GetService("TextService")

--[[
	A FIXED-SIZE label. No TextScaled — the size you ask for is the size
	you get, so it cannot shrink itself under the floor and there is no
	TextWrapped/TextScaled ordering trap. `role` is a Theme.FACE key
	("BOLD", "MED", "NUM", "NUMB", "BODY"). `size` is LOGICAL: every
	canvas in this game (Alerts, Stunts, Menu) is ~900 tall with a
	UIScale, so 16 is the smallest you should pass (16 x 841/900 = 14.95px
	at the owner's 1393x841 window).

	RichText is OFF by default: these labels usually carry server copy,
	and a stray "<" in a headline should print, not vanish.
]]
function Theme.fixed(parent: Instance?, role: string, size: number, colour: Color3?, str: string?): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.BorderSizePixel = 0
	t.FontFace = Theme.FACE[string.upper(role)] or Theme.FACE.BOLD
	t.TextSize = size
	t.TextColor3 = colour or Theme.C.INK
	t.Text = str or ""
	t.RichText = false
	t.TextWrapped = false
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextYAlignment = Enum.TextYAlignment.Center
	t.Name = "Fixed"
	if parent then t.Parent = parent end
	return t
end

-- Letter-spaced caps. Roblox has no tracking property; a thin space
-- between glyphs (and an en space for a real space) is the only way to
-- get signage out of Oswald. Same device Alerts' phase card has used.
function Theme.tracked(s: string): string
	local out = {}
	for _, code in utf8.codes(s) do
		if code == 32 then
			table.insert(out, "\u{2002}")
		else
			table.insert(out, utf8.char(code))
			table.insert(out, "\u{2009}")
		end
	end
	return table.concat(out)
end

-- Make a string safe to drop inside a RichText label.
function Theme.escapeRich(s: string): string
	return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

-- `#RRGGBB` for a RichText <font color>.
function Theme.hex(c: Color3): string
	return string.format("#%02X%02X%02X",
		math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
end

--[[
	MEASURE a string in a real FontFace, in logical px. `width` wraps it
	(omit for one line). YIELDS the first time a face is used, because
	GetTextBoundsAsync waits for the font — call it from a spawned thread
	if the caller must not yield (Alerts and Stunts both do).

	Why measure at all: a notification box that is sized for its copy is
	the difference between a banner and a form. Every box in the old
	banner was a fixed height and the text was scaled to fit it, which is
	how a long blurb ended up at 7px.

	Never fails: if the engine will not measure (a family that does not
	resolve, a headless window) it returns a deliberately generous
	estimate, so the box is too big rather than too small. Cached, and
	the cache is dropped wholesale past 512 entries.
]]
local measureCache: { [string]: Vector2 } = {}
local measureCount = 0

function Theme.measure(str: string, face: Font, size: number, width: number?): Vector2
	local key = table.concat({
		str, face.Family, tostring(face.Weight), tostring(face.Style), tostring(size), tostring(width or 0),
	}, "\0")
	local hit = measureCache[key]
	if hit then return hit end

	local ok, v = pcall(function()
		local p = Instance.new("GetTextBoundsParams")
		p.Text = str
		p.Font = face
		p.Size = size
		if width and width > 0 then
			p.Width = width
		end
		return TextService:GetTextBoundsAsync(p)
	end)

	local out: Vector2
	if ok and typeof(v) == "Vector2" and v.Y > 0 then
		out = v
	else
		-- 0.6 em per glyph and 1.3 em per line is wider and taller than
		-- any face in FACE; an over-sized box is the safe failure
		local w = #str * size * 0.6
		local lines = if width and width > 0 then math.max(math.ceil(w / width), 1) else 1
		out = Vector2.new(if width and width > 0 then math.min(w, width) else w, lines * size * 1.3)
	end

	measureCount += 1
	if measureCount > 512 then
		table.clear(measureCache)
		measureCount = 0
	end
	measureCache[key] = out
	return out
end

--[[
	FADE a built component in or out as one piece, without a CanvasGroup
	(which re-renders its contents to a texture and softens small text).

	The first time an instance is seen, its CURRENT transparencies are
	recorded as its resting look; fading in tweens back to those, fading
	out tweens everything to 1. So: build the thing at its resting look,
	then fade. If you change a transparency on purpose later, call
	`Theme.fadePrime(root)` again so the new value becomes the rest.

	Colours are never touched, so a component can retint (an accent bar
	going from warn to red) while it is fading.
]]
local fadeRest: { [Instance]: { [string]: number } } = setmetatable({} :: any, { __mode = "k" })

local function fadeProps(inst: Instance): { string }?
	if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then
		return { "BackgroundTransparency", "TextTransparency" }
	elseif inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
		return { "BackgroundTransparency", "ImageTransparency" }
	elseif inst:IsA("GuiObject") then
		return { "BackgroundTransparency" }
	elseif inst:IsA("UIStroke") then
		return { "Transparency" }
	end
	return nil
end

--[[
	ONE HUD verify (2026-10-14): the table above is weak-keyed, and an
	Instance's Lua wrapper is collected once no script holds it, so a child
	the builder kept no reference to (the DAY card's kicker, its gold rule,
	"QUOTA") lost its rest after a GC. The next fade then recorded its
	faded-out 1 as the rest and it never came back. The rest now also lives
	on the instance as attributes, which survive the wrapper.
]]
local REST_ATTR = "BS_FadeRest_"

local function fadeEach(root: Instance, fn: (Instance, { string }, { [string]: number }) -> ())
	local all = root:GetDescendants()
	table.insert(all, 1, root)
	for _, inst in ipairs(all) do
		local props = fadeProps(inst)
		if props then
			local rest = fadeRest[inst]
			if not rest then
				local r = {}
				for _, p in ipairs(props) do
					local saved = inst:GetAttribute(REST_ATTR .. p)
					r[p] = if type(saved) == "number" then saved else (inst :: any)[p]
					if type(saved) ~= "number" then inst:SetAttribute(REST_ATTR .. p, r[p]) end
				end
				fadeRest[inst] = r
				rest = r
			end
			fn(inst, props, rest :: { [string]: number })
		end
	end
end

-- Record every instance's current transparencies as its resting look.
function Theme.fadePrime(root: Instance)
	local all = root:GetDescendants()
	table.insert(all, 1, root)
	for _, inst in ipairs(all) do
		local props = fadeProps(inst)
		if props then
			local r = {}
			for _, p in ipairs(props) do
				r[p] = (inst :: any)[p]
				inst:SetAttribute(REST_ATTR .. p, r[p])
			end
			fadeRest[inst] = r
		end
	end
end

-- Tween the component to its resting look (`shown`) or to invisible.
function Theme.fade(root: Instance, shown: boolean, info: TweenInfo?)
	local ti = info or Theme.TWEEN.BASE
	fadeEach(root, function(inst, props, rest)
		local goal = {}
		for _, p in ipairs(props) do
			goal[p] = if shown then rest[p] else 1
		end
		TweenSnap.create(inst, ti, goal):Play()
	end)
end

-- The same, instantly. It does not cancel a fade already running (that
-- tween keeps writing), so use it before a Visible flip, not mid-fade.
function Theme.fadeSet(root: Instance, shown: boolean)
	fadeEach(root, function(inst, props, rest)
		for _, p in ipairs(props) do
			(inst :: any)[p] = if shown then rest[p] else 1
		end
	end)
end

-- ═══════════════════════════════════════════════════════════════════
-- V8 MENU (2026-10-09): THE ONE MENU STYLE, as the owner approved it in
-- docs/mockups/menu_v8.html (layout v7 + card B, gold made rare).
--
-- This block REPLACES the OCT6 POLISH / OCT6 TONE slab layers (they were
-- stacked three deep and fought each other). Same function names and
-- signatures, so every caller picks the new look up:
--
--   Theme.slab(gui, fill)   "navy"   a glossy navy key (cash, BACK, chips)
--                           "panel"  dark glass (the title screen's cards)
--                           "green"  the PLAY / reward gloss
--                           "gold"   rare: one featured thing at most
--                           "active" the current page (V8.ACTIVE: A/B/C)
--                           a Color3 a gloss in that colour
--   Theme.slabActive(face, on)  flips a slab to "active" and back
--   Theme.V8.activeInk()        the text colour ON an active slab
--
-- A slab is built INSIDE the GuiObject you hand it: `SlabShadow` (the
-- 2-3 px lip under it) and `SlabFace` (the visible surface: a 3-stop
-- vertical gradient and a 1 px inset highlight along the top). Built
-- inside so a slab is safe in a UIListLayout / UIGridLayout.
-- ═══════════════════════════════════════════════════════════════════

local BUILDER = "rbxasset://fonts/families/BuilderSans.json"
local function toneFace(weight: Enum.FontWeight, fallback: Enum.Font): Font
	local ok, f = pcall(Font.new, BUILDER, weight)
	if ok and f then return f end
	return Font.fromEnum(fallback)
end
-- DISPLAY keeps its key (ShopKit and others read it): Builder Sans Bold.
Theme.FACE.DISPLAY = toneFace(Enum.FontWeight.Bold, Enum.Font.GothamBold)
Theme.FACE.TONE_X = toneFace(Enum.FontWeight.ExtraBold, Enum.Font.GothamBlack) -- names, titles, PLAY
Theme.FACE.TONE_H = Theme.FACE.TONE_X                                            -- V8: the chunky card names
Theme.FACE.TONE_B = Theme.FACE.DISPLAY                                          -- headings, buttons, prices
Theme.FACE.TONE_M = toneFace(Enum.FontWeight.Medium, Enum.Font.GothamMedium)    -- body, captions
Theme.FACE.TONE_R = toneFace(Enum.FontWeight.Regular, Enum.Font.Gotham)
-- A legacy enum of about the same advance, for TextService:GetTextSize
-- (Enum.Font only). GothamBold is a touch WIDER than Builder Sans Bold.
Theme.TONE_MEASURE_FONT = Enum.Font.GothamBold

local function rgb(r: number, g: number, b: number): Color3 return Color3.fromRGB(r, g, b) end
local function seq3(a: Color3, b: Color3, c: Color3): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, a),
		ColorSequenceKeypoint.new(0.52, b),
		ColorSequenceKeypoint.new(1, c),
	})
end

local V8CFG: any = (Config :: any).MENU_V8 or {}
local V8 = {
	STYLE = string.upper(tostring(V8CFG.ACTIVE or "A")),
	OUTLINE = rgb(5, 8, 26),
	LIP = rgb(10, 16, 32),            -- #0A1020, the 2 px lip under every key
	SOFT = rgb(180, 191, 216),        -- #B4BFD8, secondary copy
	MUTE = rgb(124, 136, 166),        -- #7C88A6, small caps labels
	ICON = rgb(207, 218, 245),        -- #CFDAF5, a rail icon at rest
	GOLD = rgb(242, 193, 78),         -- #F2C14E, the logo's STREET (and the tagline in A / B)
	GOLD_INK = rgb(58, 38, 0),
	NAVY_INK = rgb(22, 34, 74),       -- #16224A, text on a white key
	RADIUS = 12,
	-- fill -> { gradient, highlight transparency, lip colour }
	FILL = {
		navy = { seq3(rgb(52, 71, 122), rgb(34, 49, 94), rgb(27, 39, 80)), 0.78, rgb(10, 16, 32) },
		panel = { seq3(rgb(30, 44, 84), rgb(23, 34, 66), rgb(16, 24, 48)), 0.88, rgb(10, 16, 32) },
		tile = { seq3(rgb(46, 65, 112), rgb(36, 52, 94), rgb(30, 43, 85)), 0.8, rgb(10, 16, 32) },
		green = { seq3(rgb(94, 242, 154), rgb(34, 184, 98), rgb(22, 154, 78)), 0.4, rgb(11, 90, 44) },
		gold = { seq3(rgb(255, 227, 138), rgb(244, 184, 58), rgb(222, 154, 32)), 0.3, rgb(138, 90, 14) },
		robux = { seq3(rgb(90, 108, 158), rgb(52, 66, 110), rgb(38, 50, 90)), 0.55, rgb(20, 27, 51) },
		owned = { seq3(rgb(70, 82, 110), rgb(54, 64, 90), rgb(44, 52, 76)), 0.85, rgb(20, 27, 51) },
	} :: { [string]: { any } },
	-- the three "you are here" looks; [4] = ink on it, [5] = the left key edge (C)
	ACTIVE = {
		A = { seq3(rgb(255, 255, 255), rgb(232, 238, 249), rgb(205, 216, 236)), 0, rgb(10, 16, 32), rgb(22, 34, 74), nil },
		B = { seq3(rgb(212, 238, 255), rgb(140, 200, 255), rgb(90, 162, 238)), 0.15, rgb(28, 74, 134), rgb(11, 35, 80), nil },
		C = { seq3(rgb(69, 96, 159), rgb(44, 63, 120), rgb(36, 53, 106)), 0.7, rgb(10, 16, 32), rgb(255, 255, 255), rgb(159, 210, 255) },
	} :: { [string]: { any } },
	-- progress-bar fills: blue in A / B, green in C (never gold)
	BAR = {
		A = { rgb(154, 214, 255), rgb(61, 142, 232) },
		B = { rgb(191, 230, 255), rgb(90, 162, 238) },
		C = { rgb(124, 245, 174), rgb(34, 184, 98) },
	} :: { [string]: { Color3 } },
}
if not V8.ACTIVE[V8.STYLE] then V8.STYLE = "A" end
Theme.V8 = V8

local function activeSpec(): { any } return V8.ACTIVE[V8.STYLE] or V8.ACTIVE.A end
-- the text colour on the current-page key
function V8.activeInk(): Color3 return activeSpec()[4] end
-- the icon / glyph colour on the current-page key
function V8.activeIcon(): Color3
	return if V8.STYLE == "C" then rgb(255, 255, 255) else activeSpec()[4]
end
-- the tagline: gold in A / B, quiet in C
function V8.taglineColour(): Color3 return if V8.STYLE == "C" then V8.SOFT else V8.GOLD end
-- a progress bar's fill (top, bottom)
function V8.barSeq(): ColorSequence
	local b = V8.BAR[V8.STYLE] or V8.BAR.A
	return ColorSequence.new(b[1], b[2])
end
-- the gradient for any fill name or Color3 (cards, chips and bars use it too)
function V8.seq(fill: any): ColorSequence
	if fill == "active" then return activeSpec()[1] end
	if typeof(fill) == "Color3" then
		return seq3(fill:Lerp(Color3.new(1, 1, 1), 0.28), fill, fill:Lerp(Color3.new(0, 0, 0), 0.18))
	end
	local f = V8.FILL[tostring(fill)] or V8.FILL.navy
	return f[1]
end
local function fillSpec(fill: any): (ColorSequence, number, Color3)
	if fill == "active" then
		local a = activeSpec()
		return a[1], a[2], a[3]
	end
	if typeof(fill) == "Color3" then
		return V8.seq(fill), 0.45, fill:Lerp(Color3.new(0, 0, 0), 0.55)
	end
	local f = V8.FILL[tostring(fill)] or V8.FILL.navy
	return f[1], f[2], f[3]
end

-- legacy table, kept for anything that still reads it
Theme.POLISH = {
	NAVY_TOP = rgb(52, 71, 122), NAVY_BOT = rgb(27, 39, 80), OUTLINE = V8.OUTLINE,
	GOLD_HI = rgb(255, 227, 138), GOLD_LO = rgb(222, 154, 32), INK_ON_GOLD = V8.GOLD_INK,
	SHADOW = 2, STROKE = 0, RADIUS = V8.RADIUS, SHADOW_ALPHA = 0,
	EDGE = rgb(44, 62, 108), GOLD_EDGE = rgb(214, 172, 84),
}

function Theme.slabSeq(fill: any): ColorSequence
	return V8.seq(fill)
end

--[[
	Make `gui` a slab and return its face. `radius` defaults to 12 (the
	mock's corner); `shadow` is the lip in px (default 2, 0 for none). The
	face is (1, 0, 1, -shadow) so the slab and its lip fill exactly the box
	the caller gave.
]]
function Theme.slab(gui: GuiObject, fill: any?, radius: number?, shadow: number?): Frame
	local r = math.clamp(radius or V8.RADIUS, 6, 16)
	local sh = math.clamp(shadow or 2, 0, 3)
	local kind = fill or "navy"
	gui.BackgroundTransparency = 1
	if gui:IsA("TextButton") or gui:IsA("TextLabel") then
		(gui :: any).Text = ""
	end
	local g, hiT, lip = fillSpec(kind)

	if sh > 0 then
		local s = Instance.new("Frame")
		s.Name = "SlabShadow"
		s.BackgroundColor3 = lip
		s.BackgroundTransparency = 0
		s.BorderSizePixel = 0
		s.Position = UDim2.new(0, 0, 0, sh)
		s.Size = UDim2.new(1, 0, 1, -sh)
		s.ZIndex = gui.ZIndex
		corner(s, r)
		s.Parent = gui
	end

	local face = Instance.new("Frame")
	face.Name = "SlabFace"
	face.BackgroundColor3 = Color3.new(1, 1, 1)
	face.BorderSizePixel = 0
	face.Size = UDim2.new(1, 0, 1, -sh)
	face.ZIndex = gui.ZIndex
	face:SetAttribute("V8Kind", if typeof(kind) == "string" then kind else "custom")
	corner(face, r)
	-- kept (named) for callers that look it up; invisible in the V8 look
	local edge = stroke(face, Color3.new(1, 1, 1), 1)
	edge.Name = "SlabEdge"
	edge.Transparency = if kind == "panel" then 0.93 else 1
	local grad = Instance.new("UIGradient")
	grad.Name = "SlabFill"
	grad.Rotation = 90
	grad.Color = g
	grad.Parent = face

	-- the 1 px inset highlight, inset by the corner so it follows the curve
	local hi = Instance.new("Frame")
	hi.Name = "SlabHi"
	hi.BackgroundColor3 = Color3.new(1, 1, 1)
	hi.BackgroundTransparency = hiT
	hi.BorderSizePixel = 0
	hi.Position = UDim2.new(0, r * 0.6, 0, 1)
	hi.Size = UDim2.new(1, -r * 1.2, 0, 1)
	hi.ZIndex = gui.ZIndex
	hi.Parent = face

	-- C's light-blue key edge (only shown while active in style C)
	local key = Instance.new("Frame")
	key.Name = "SlabKey"
	key.BackgroundColor3 = activeSpec()[5] or Color3.new(1, 1, 1)
	key.BorderSizePixel = 0
	key.AnchorPoint = Vector2.new(0, 0.5)
	key.Position = UDim2.new(0, 0, 0.5, 0)
	key.Size = UDim2.new(0, 3, 1, -r)
	key.ZIndex = gui.ZIndex
	key.Visible = kind == "active" and activeSpec()[5] ~= nil
	key.Parent = face

	if kind == "panel" then
		-- glass: the panel lets the blurred office through, a little
		face.BackgroundTransparency = 0.12
	end

	face.Parent = gui
	return face
end

-- Re-fill a slab's face without rebuilding it. `fill` as for Theme.slab.
function Theme.paintSlab(face: Instance, fill: any)
	local g, hiT, lip = fillSpec(fill)
	local grad = face:FindFirstChild("SlabFill")
	if grad and grad:IsA("UIGradient") then grad.Color = g end
	local hi = face:FindFirstChild("SlabHi")
	if hi and hi:IsA("Frame") then hi.BackgroundTransparency = hiT end
	local sh = face.Parent and face.Parent:FindFirstChild("SlabShadow")
	if sh and sh:IsA("Frame") then sh.BackgroundColor3 = lip end
	local key = face:FindFirstChild("SlabKey")
	if key and key:IsA("Frame") then key.Visible = fill == "active" and activeSpec()[5] ~= nil end
	if face:IsA("Frame") then
		face.BackgroundTransparency = if fill == "panel" then 0.12 else 0
	end
end

-- The current page / picked tab: the slab turns into the V8 "active" key
-- and back into whatever it was built as. The caller sets the text with
-- Theme.V8.activeInk() while on.
function Theme.slabActive(face: Instance, on: boolean)
	local base = face:GetAttribute("V8Kind")
	Theme.paintSlab(face, if on then "active" else (if typeof(base) == "string" and base ~= "custom" then base else "navy"))
end

-- A soft shadow round the glyphs of a label (white text over colour).
function Theme.inkStroke(label: Instance, thickness: number?, colour: Color3?): UIStroke
	local s = Instance.new("UIStroke")
	s.Name = "InkStroke"
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.Color = colour or V8.OUTLINE
	s.Thickness = math.min(thickness or 1, 1.5)
	s.Transparency = 0.55
	s.Parent = label
	return s
end

--[[
	A drop shadow under a text label: a copy one or two px down in a dark
	tint (the mock's `text-shadow: 0 2px 0 rgba(0,0,0,.28)`). Returns the
	copy; it follows the label's Text, size and position.
]]
function Theme.textDrop(label: TextLabel, dy: number?, colour: Color3?, alpha: number?): TextLabel
	local d = label:Clone()
	for _, ch in ipairs(d:GetChildren()) do
		if not ch:IsA("UITextSizeConstraint") then ch:Destroy() end
	end
	d.Name = label.Name .. "Drop"
	d.TextColor3 = colour or Color3.new(0, 0, 0)
	d.TextTransparency = alpha or 0.72
	d.ZIndex = math.max(label.ZIndex - 1, 1)
	local off = dy or 2
	local function follow()
		d.Text = label.Text
		d.TextSize = label.TextSize
		d.Size = label.Size
		d.AnchorPoint = label.AnchorPoint
		d.TextXAlignment = label.TextXAlignment
		d.TextYAlignment = label.TextYAlignment
		d.Position = label.Position + UDim2.fromOffset(0, off)
		d.Visible = label.Visible
		d.FontFace = label.FontFace
	end
	follow()
	for _, p in ipairs({ "Text", "TextSize", "Size", "Position", "Visible", "AnchorPoint", "TextXAlignment", "TextYAlignment", "FontFace" }) do
		label:GetPropertyChangedSignal(p):Connect(follow)
	end
	d.Parent = label.Parent
	return d
end

--[[
	Hover pop and press squash for a slab button (calm: 1.015 / 0.985), and
	the face sinks onto its lip while pressed. `btn` is the slab's owner.
]]
function Theme.slabPress(btn: GuiButton, face: Frame?, shadow: number?)
	local pop = btn:FindFirstChild("SlabPop") :: UIScale?
	if not pop then
		local u = Instance.new("UIScale")
		u.Name = "SlabPop"
		u.Parent = btn
		pop = u
	end
	local sh = math.clamp(shadow or 2, 0, 3)
	local hovering = false
	local function to(scale: number, down: boolean)
		TweenSnap.create(pop :: UIScale, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = scale }):Play()
		if face then
			TweenSnap.create(face, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Position = UDim2.new(0, 0, 0, if down then sh else 0) }):Play()
		end
	end
	btn.MouseEnter:Connect(function() hovering = true; to(1.015, false) end)
	btn.MouseLeave:Connect(function() hovering = false; to(1, false) end)
	btn.MouseButton1Down:Connect(function() to(0.985, true) end)
	btn.MouseButton1Up:Connect(function() to(if hovering then 1.015 else 1, false) end)
end

--[[
	A textured image layer (the owner's sunburst / halftone / sparkle) for
	inside a CLIPPING surface. `key` is a Config.MENU_V8.TEX key; nothing is
	built when the id is missing. Returns the ImageLabel or nil.
]]
function Theme.texture(parent: Instance, key: string, alpha: number?): ImageLabel?
	local tex = typeof(V8CFG.TEX) == "table" and V8CFG.TEX[key]
	if typeof(tex) ~= "string" or tex == "" then return nil end
	local img = Instance.new("ImageLabel")
	img.Name = "Tex_" .. key
	img.BackgroundTransparency = 1
	img.BorderSizePixel = 0
	img.Image = tex
	img.ImageTransparency = alpha or 0.75
	img.ScaleType = Enum.ScaleType.Fit
	img.Parent = parent
	return img
end

--[[
	A texture layer CUT TO ITS PARENT: drawn `sizeW` x the parent's width,
	centred at (cx, cy) in the parent's fractions, and only the part over
	the parent shows (ImageRectOffset / ImageRectSize; a rotated frame
	does not clip). The visible piece gets the parent's rounded corner, so
	no square corner pokes out of a rounded card (the owner, 10-09: "a
	square inside a rounded rectangle"). `src` = the PNG's side in px.
]]
function Theme.textureCrop(parent: GuiObject, key: string, src: number, cx: number, cy: number, sizeW: number, alpha: number): ImageLabel?
	local img = Theme.texture(parent, key, alpha)
	if not img then return nil end
	img.ScaleType = Enum.ScaleType.Stretch
	img.Size = UDim2.fromScale(1, 1)
	img.ZIndex = parent.ZIndex
	local rc = Instance.new("UICorner")
	rc.Parent = img
	local function fit()
		local W, H = parent.AbsoluteSize.X, parent.AbsoluteSize.Y
		if W < 2 or H < 2 then return end
		local D = sizeW * W
		local k = src / D
		local left, top = cx * W - D / 2, cy * H - D / 2
		local x0 = math.clamp(-left * k, 0, src)
		local y0 = math.clamp(-top * k, 0, src)
		local x1 = math.clamp((W - left) * k, 0, src)
		local y1 = math.clamp((H - top) * k, 0, src)
		img.ImageRectOffset = Vector2.new(x0, y0)
		img.ImageRectSize = Vector2.new(math.max(x1 - x0, 1), math.max(y1 - y0, 1))
		local vx0, vy0 = (left + x0 / k) / W, (top + y0 / k) / H
		local vx1, vy1 = (left + x1 / k) / W, (top + y1 / k) / H
		img.Position = UDim2.fromScale(vx0, vy0)
		img.Size = UDim2.fromScale(math.max(vx1 - vx0, 0), math.max(vy1 - vy0, 0))
		-- the parent's corner radius, in real px, as a fraction of this piece
		local pc = parent:FindFirstChildOfClass("UICorner")
		local rpx = 0
		if pc then
			local sc = 1   -- every UIScale above the parent (a corner Offset is pre-scale)
			local cur: Instance? = parent
			while cur do
				local u = cur:FindFirstChildOfClass("UIScale")
				if u then sc *= u.Scale end
				cur = cur.Parent
			end
			rpx = pc.CornerRadius.Scale * math.min(W, H) + pc.CornerRadius.Offset * sc
		end
		local iw, ih = (vx1 - vx0) * W, (vy1 - vy0) * H
		rc.CornerRadius = UDim.new(math.clamp(rpx / math.max(math.min(iw, ih), 1), 0, 0.5), 0)
	end
	parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	task.defer(fit)
	return img
end

return Theme
