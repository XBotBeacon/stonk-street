--!strict
--[[
	Menu — the front-end, and the first thing anybody ever sees of BrokeStreet.

	This is the view layer only. It knows how to draw seven screens and it knows
	how to shout when a button is pressed; it does not know what a lobby is,
	cannot talk to a remote, and holds no state that is not already on screen.
	MenuController owns all of that. The split exists because the menu is the
	most-edited surface in the game and the thing most likely to be rebuilt —
	keeping the wiring out of it means a redesign never touches matchmaking.

	Rules this file obeys, from docs/DESIGN_SYSTEM.md:
	  §2  green is up, red is down, gold is money or focus — never decoration.
	  §3  EVERY changing number is monospace, and every money value goes
	      through Format.money. Cash, costs, member counts, timers.
	  §8  deadpan. The situation is absurd; the UI takes it entirely seriously.
	      No winking, no exclamation marks, and — per DESIGN.md §10a — none of
	      the six forbidden words appears anywhere in this file.

	── WHAT CHANGED IN THE VISUAL OVERHAUL ────────────────────────────

	  1. THE CARD IS GONE. The menu used to be a 940x580 opaque slab floating in
	     the middle of the screen, which covered the art-directed office shot it
	     was supposed to be sitting in front of, and left a hard edge with dead
	     space all round it on anything wider than 1280. The layout is now full
	     bleed: a top bar, a persistent nav rail down the left, and a content
	     column, over a scrim you can still see the floor through.

	  2. THE LOGICAL CANVAS. Same fix as LoadingScreen. Everything below is
	     authored against a canvas about 900 logical pixels tall; `applyCanvas`
	     sizes the root to `viewport / scale` and lets a UIScale reconcile the
	     two. Before this, a 14px caption was 14 real pixels on a 4K monitor.

	  3. NO TEXTSCALED IN THIS FILE. `lbl()` sets an explicit TextSize from the
	     `TYPE` table below and never touches TextScaled. This is the single
	     biggest visual change and it is worth being precise about why:

	         TextScaled sizes type from the BOX, not from importance.

	     The shop's description box was 26px tall and its name box was 18, so
	     "Cosmetic. Does nothing." rendered half again as large as the name of
	     the item you were buying. In Settings the data-store warning was the
	     largest text on screen. Meanwhile every short label went through
	     Theme.text's `TextWrapped = false`, which — see Theme's own note —
	     silently turns TextScaled back off, so buttons and nav items rendered
	     at the raw default size. Large paragraphs, tiny headings: the hierarchy
	     was exactly inverted. Fixed sizes make it a decision again.

	  4. GOLD IS STRUCTURE. In frame 05 gold draws the boxes and fills exactly
	     one of them — the thing in focus. Here that means gold hairlines on
	     panels, a gold bar on the active nav item, a gold fill on the single
	     primary action, and nothing else. Green stays reserved for up/profit,
	     which is why the shop's BUY buttons are no longer green: a store
	     button is not a profitable trade.

	  5. THE SLIDERS COMMIT ON RELEASE. See `slider()`.

	── WHY THIS FILE HAS ITS OWN lbl() AND btn() ──────────────────────
	It still takes its COLOURS and its FACES from Theme, so the menu cannot
	drift onto a different navy or a different Oswald from the terminal. What
	it does not use is `Theme.text` and `Theme.button`, because both set
	`TextScaled` and the whole point of the change above is that they should
	not. Theme cannot simply be changed underneath them: the trading terminal
	and the HUD are built from the same two functions, and the owner asked for
	the in-game terminal to be left alone until this front end is settled.

	So `lbl`, `btn`, `card`, `corner`, `stroke`, `padding` and `group` below
	are a deliberate local layer, not an oversight. When the terminal comes
	over to fixed type, they should move into Theme and this file should go
	back to calling it. Until then, nothing here writes to Theme.

	USED BY: src/client/MenuController.client.luau

		local menu = Menu.new()
		menu.onAction = function(action, payload) ... end
		menu:mount(playerGui)
		menu:show("TITLE")
]]

local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)

local Theme = require(script.Parent:WaitForChild("Theme"))
local InputHints = require(script.Parent:WaitForChild("InputHints")) -- S4: touch / gamepad / notch
local Screen = require(script.Parent:WaitForChild("Screen")) -- PHONE: the one compact rule
local PromptGate = require(script.Parent:WaitForChild("PromptGate")) -- PRELIVE (2026-10-22): the one prompt switch
local ContextActionService = game:GetService("ContextActionService") -- S4
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local ShopKit = require(script.Parent:WaitForChild("ShopKit"))
local MoneyRules = require(Shared:WaitForChild("MoneyRules")) -- M1 (2026-10-05): shop order, the bundle rule
local RobuxPrice = require(Shared:WaitForChild("RobuxPrice")) -- M1 (2026-10-05): live (regional) prices
-- OCT6 F5: what each thing does and where you use it (Config.HOW_TO_USE)
local HowToUse: any = (function()
	local ok, m = pcall(function() return require(Shared:WaitForChild("HowToUse", 5) :: ModuleScript) end)
	return if ok then m else nil
end)()
local HTU: any = (Config :: any).HOW_TO_USE or {}
local function howOfSku(sku: string): any?
	local h = HowToUse and HowToUse.forSku(sku) or nil
	return if h and h.text ~= "" then { cap = h.cap, text = h.text } else nil
end
local function howOfItem(id: string): any?
	local h = HowToUse and HowToUse.forItem(id) or nil
	return if h and h.text ~= "" then { cap = h.cap, text = h.text } else nil
end

-- ─────────────────────────────────────────────────────────────────────
-- canvas and layout constants
--
-- All in LOGICAL pixels against a canvas CANVAS_H tall. See applyCanvas.
-- TODO(config): Config.UI.MENU = { RAIL_W, TOPBAR_H, ... } once these settle.
-- ─────────────────────────────────────────────────────────────────────
-- 900 put the smallest caption at 10 real pixels in a 1393x841 window, which
-- the owner could not read (playtest 2026-09-27: the bad-lobby-code message was
-- illegible). 760 grows boxes and type together by ~18%, so nothing clips.
local CANVAS_H = 760
local SCALE_MIN, SCALE_MAX = 0.75, 2.00
-- Below this logical width the nav rail cannot sit beside the content, so it
-- flips to a horizontal row above it.
local NARROW_AT = 1000
-- IPAD (2026-10-11): the narrowest WIDE canvas the HOME page fits; see _applyCanvas
local WIDE_MIN_W = 1200
-- PHONE (2026-10-11): a landscape phone is 375-430 real px tall. At the 0.75
-- floor the 760 canvas put MICRO at 9 px and BODY at 10.5 px (unreadable on a
-- phone), and an 844x390 phone came out 1125 logical wide, so it got the WIDE
-- layout in a 520-tall canvas: the rail ran off the bottom and under PLAY.
-- Below this REAL height the menu is "compact": a higher scale floor (MICRO
-- 12 narrow -> 11 px), the narrow layout whatever the width, and a short top
-- bar. Every desktop window (>= 600 tall) never enters this path, so the
-- approved 1393x841 layout is untouched.
local SHORT_AT_PX = Screen.SHORT_AT_PX -- 600; the in-game HUD shares it (UI/Screen)
local PHONE_SCALE_MIN = 0.92
--[[
	PHONE EDGES (2026-10-12). The owner, of her iPhone in landscape: the menu
	was "so condensed in the middle and clunky": a big empty band left of
	the rail, the content stopping well short of the right edge. The cause
	was mostly the notch counted twice (see Screen.screenSpace: the gui was
	already DeviceSafeInsets, then this file added safeX on top, on BOTH
	sides). Now the gui is ScreenInsets.None on a phone and each side takes
	its own safe inset plus a hair (PHONE_EDGE; PHONE_EDGE_BARE where the
	side has no inset). The canvas also sits a size up (PHONE_FIT_MIN, 1.0:
	the 844x390 canvas IS the screen) so type and keys use the height, and
	the rail keys / PLAY key are a size bigger.
]]
local PHONE_FIT_MIN = 1.0
-- ...but never so big that the rail + the PLAY page's two columns stop
-- fitting between the insets (logical px): a wide notch scales back down
-- toward PHONE_SCALE_MIN instead of crushing the columns
local PHONE_MIN_USABLE = 716
local PHONE_EDGE = 4       -- logical px past a safe inset (a notch side)
local PHONE_EDGE_BARE = 10 -- logical px from a bare screen edge
local TOPBAR_COMPACT_H = 58
-- PHONE LANDSCAPE (2026-10-11): the desktop rail, a size down (see _relayout)
local PHONE_RAIL_MIN_W = 640 -- logical; narrower compact canvases keep the nav row
local PHONE_RAIL_W = 184 -- PHONE EDGES (2026-10-12): was 176
local PHONE_MARGIN = 12
local PHONE_PLAY_H = 62  -- PHONE EDGES (2026-10-12): was 56, "make the PLAY key bigger"
local PHONE_RAIL_GAP = 12 -- rail to content (was 16)

-- The client roots the menu switches off while it is up. See
-- _setWorldUIVisible for why these two and not the terminal.
local WORLD_GUIS = { BrokeStreetHUD = true, BrokeStreetOverlay = true }

local TOPBAR_H = 88
local RAIL_W = 216
local RAIL_GAP = 44
local FOOTER_H = 40
local MARGIN_WIDE = 56
local MARGIN_NARROW = 22

local ROW_H = 46
local UI_SCALE_MIN = 0.75 -- must match Save.luau
local UI_SCALE_MAX = 1.50 -- must match Save.luau

--[[
	The two dials for how the menu sits over the world. Both are meant to be
	tuned by eye — change them here, nowhere else.

	`SCRIM_ALPHA` is BackgroundTransparency, so SMALLER IS DARKER: 0 is a solid
	navy wall, 1 is nothing at all. The first pass ran at 0.12 and still read
	as washed out, which is why the blur exists now; 0.08 is a touch darker
	again. If it still looks too light at this value, the scrim is not
	compositing the way it should be and the answer is to measure it in Studio
	rather than keep lowering the number.

	`BLUR_SIZE` is a Lighting BlurEffect, so it softens the 3D office and
	nothing else — the UI stays sharp. This is the part that actually makes
	the room read as being *behind* something.
]]
local SCRIM_ALPHA = 0.08
local BLUR_SIZE = 18

local G = Theme.GUTTER

-- ─────────────────────────────────────────────────────────────────────
-- type
-- ─────────────────────────────────────────────────────────────────────
--[[
	Faces.

	Theme owns these and this file prefers Theme's copy, so the menu and the
	terminal cannot drift onto different Oswalds. The local fallback exists
	because Theme is being reworked in parallel and a missing key here would
	mean invisible text rather than a thrown error: `Font.new` on a family that
	does not resolve fails silently at RENDER time, not at construction.
]]
local OSWALD_PATH = "rbxasset://fonts/families/Oswald.json"
local MONO_PATH = "rbxasset://fonts/families/RobotoMono.json"
local LUCKY_PATH = "rbxasset://fonts/families/LuckiestGuy.json"

local function buildFace(path: string, weight: Enum.FontWeight, fallback: Enum.Font): Font
	local ok, f = pcall(Font.new, path, weight)
	if ok and f then return f end
	local ok2, f2 = pcall(Font.fromEnum, fallback)
	if ok2 and f2 then return f2 end
	return Font.fromEnum(Enum.Font.SourceSansBold)
end

local function themeFace(key: string, path: string, weight: Enum.FontWeight, fallback: Enum.Font): Font
	local t = (Theme :: any).FACE
	if typeof(t) == "table" and typeof(t[key]) == "Font" then
		return t[key]
	end
	return buildFace(path, weight, fallback)
end

local FACE = {
	-- Luckiest Guy. The display face, and in this whole file it is used on
	-- exactly two strings: the wordmark and the lobby code. It is the loudest
	-- thing in the kit and it stops being loud the moment it is used a third
	-- time. Theme has no key for it yet, so it is always built locally.
	DISPLAY = buildFace(LUCKY_PATH, Enum.FontWeight.Regular, Enum.Font.LuckiestGuy),
	BOLD = themeFace("BOLD", OSWALD_PATH, Enum.FontWeight.Bold, Enum.Font.Oswald),
	MED = themeFace("MED", OSWALD_PATH, Enum.FontWeight.Medium, Enum.Font.Oswald),
	NUM = themeFace("NUM", MONO_PATH, Enum.FontWeight.Medium, Enum.Font.RobotoMono),
	NUMB = themeFace("NUMB", MONO_PATH, Enum.FontWeight.Bold, Enum.Font.RobotoMono),
	BODY = Font.fromEnum(Enum.Font.Gotham),
	-- OCT6 POLISH: the chunky face for headings, buttons, rail items, tabs
	-- and prices (the shop's stickers already use it). White with a dark
	-- stroke over colour.
	CHUNK = Font.fromEnum(Enum.Font.FredokaOne),
}
-- OCT6 TONE (2026-10-07): "too fun, not formal enough, too loud". The
-- bubbly FredokaOne and Luckiest Guy leave the menu: headings / buttons /
-- rail / prices are Builder Sans Bold, the wordmark Builder Sans ExtraBold,
-- body copy Builder Sans Medium, the lobby code the clean mono (a code a
-- player reads aloud must not be misread). Keys unchanged, so every caller
-- picks the new face up.
FACE.CHUNK = themeFace("TONE_B", "rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold, Enum.Font.GothamBold)
FACE.DISPLAY = themeFace("TONE_X", "rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold, Enum.Font.GothamBlack)
FACE.BODY = themeFace("TONE_M", "rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium, Enum.Font.GothamMedium)
FACE.MED = FACE.BODY

--[[
	The type scale, in logical pixels.

	Each role names a JOB, not a size, so a screen never picks a number. Two
	columns because a narrow viewport is not a wide one scaled by a constant —
	headings have to give up more than body copy or the line count explodes.
]]
local TYPE = {
	WORDMARK = { wide = 26, narrow = 21 }, -- display face (OCT6 POLISH: sized in _relayout now)
	H1 = { wide = 28, narrow = 22 }, -- screen title (OCT6 POLISH: 25 -> 28, chunky)
	H2 = { wide = 18, narrow = 16 }, -- section header (OCT6 POLISH: chunky, untracked)
	NAV = { wide = 19, narrow = 15 }, -- OCT6 POLISH: 17 -> 19
	BTN = { wide = 19, narrow = 16 }, -- V8: 17 -> 19, the owner wants button words bigger
	BODY = { wide = 15, narrow = 14 },
	SMALL = { wide = 14, narrow = 13 },
	MICRO = { wide = 13, narrow = 12 }, -- eyebrows and captions; 11 was unreadable
	NUM = { wide = 16, narrow = 15 },
	NUM_BIG = { wide = 21, narrow = 18 },
	CODE = { wide = 44, narrow = 34 }, -- the lobby code
}

-- Which face and default colour each role gets. Kept beside TYPE so adding a
-- role is one edit in one place.
-- OCT6 POLISH: headings, nav, buttons and small labels move to the chunky
-- face (FredokaOne). Oswald's thin condensed caps were the "AI minimal" tell.
local ROLE_FACE: { [string]: Font } = {
	WORDMARK = FACE.DISPLAY,
	H1 = FACE.CHUNK,
	H2 = FACE.CHUNK,
	NAV = FACE.CHUNK,
	BTN = FACE.CHUNK,
	BODY = FACE.BODY,
	SMALL = FACE.BODY,
	MICRO = FACE.CHUNK,
	NUM = FACE.NUM,
	NUM_BIG = FACE.NUMB,
	CODE = FACE.NUMB,   -- OCT6 TONE: the mono, not the display face
}

-- Roles that wrap. Everything else is a single line by construction; a caption
-- that needs two lines is a BODY, not a squeezed label.
local ROLE_WRAPS: { [string]: boolean } = {
	BODY = true,
	SMALL = true,
}

-- ─────────────────────────────────────────────────────────────────────
-- colour
--
-- Read from Theme so the menu cannot drift from the terminal. Theme's navy
-- overhaul added FIELD/EDGE/GOLD_*; the fallbacks keep this file working if it
-- is ever loaded against an older Theme.
-- ─────────────────────────────────────────────────────────────────────
local C = Theme.C
local function col(key: string, fallback: Color3): Color3
	local v = (C :: any)[key]
	return (typeof(v) == "Color3") and v or fallback
end

local INK = col("INK", Color3.fromRGB(255, 255, 255))
local DIM = col("DIM", Color3.fromRGB(176, 196, 226))
local FAINT = Color3.fromRGB(122, 146, 182)
local BG = col("BG", Color3.fromRGB(10, 18, 34))
local PANEL = col("PANEL", Color3.fromRGB(16, 28, 50))
local FIELD = col("FIELD", Color3.fromRGB(24, 40, 68))
local LINE = col("LINE", Color3.fromRGB(44, 68, 108))
local EDGE = col("EDGE", Color3.fromRGB(64, 98, 148))
local ACCENT = col("ACCENT", Color3.fromRGB(245, 179, 1))
local GOLD_DEEP = col("GOLD_DEEP", Color3.fromRGB(168, 122, 4))
local GOLD_INK = col("GOLD_INK", Color3.fromRGB(14, 12, 4))
local UP = col("UP", Color3.fromRGB(46, 204, 64))
local DOWN = col("DOWN", Color3.fromRGB(231, 76, 60))
local WARN = col("WARN", Color3.fromRGB(230, 113, 35))
-- V8 MENU (2026-10-09): gold is rare now (the logo's STREET, the tagline in
-- styles A / B). A picked chip, a ringed choice, a slider, a scrollbar: SEL,
-- a light glass blue. V8 holds the rest of the approved palette.
local V8: any = (Theme :: any).V8
local SEL = Color3.fromRGB(159, 210, 255)
local SOFT = V8.SOFT
local MUTE = V8.MUTE

local Menu = {}
Menu.__index = Menu

-- ─────────────────────────────────────────────────────────────────────
-- primitives
-- ─────────────────────────────────────────────────────────────────────

--[[
	Letter-spaced caps.

	Roblox has no letter-spacing property and Oswald caps set solid read as a
	block rather than as signage — the tracked gold headers in the reference
	frames are the look this is after. A thin space (U+2009) between glyphs is
	the only way to get it; source spaces widen to an en space so word gaps
	still win. Never track a string that will be measured or truncated.
]]
--[[
	OCT6 POLISH (2026-10-07): letter-spacing is OFF. The handoff named the
	thin tracked-out caps as the thing that read "AI minimal", and the menu
	is one chunky style now. `track` keeps its name and signature (Menu.kit
	exports it, every caller still calls it) and returns the string as is.
]]
local function track(str: string): string
	return str
end

-- V8 MENU: letter-spacing for small caps, one thin space (or `gap`) after
-- every CHARACTER. utf8-aware: a byte-wise gsub split "·" in two and the
-- label rendered garbage (found by tools/guidump.luau).
local function spaced(str: string, gap: string?): string
	local out = {}
	for _, code in utf8.codes(str) do
		table.insert(out, utf8.char(code))
		table.insert(out, gap or "\u{2009}")
	end
	return table.concat(out)
end

local function corner(inst: Instance, r: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 8)
	c.Parent = inst
	return c
end

local function stroke(inst: Instance, colour: Color3, thickness: number?, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = colour
	s.Thickness = thickness or 1
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

local function group(parent: Instance, name: string?): Frame
	local f = Instance.new("Frame")
	f.Name = name or "Group"
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Size = UDim2.fromScale(1, 1)
	f.Parent = parent
	return f
end

--[[
	A card: the standard surface. Unlike the old Theme.panel it carries a GOLD
	hairline rather than a grey one, at a transparency that reads as a drawn
	edge rather than as a highlight. This is the change that stops the screens
	reading as greyscale.
]]
-- OCT6 POLISH: the one panel language. Navy, a lighter top (a vertical
-- gradient over the fill), a 3 px near-black outline, rounder corners.
-- (The hard drop shadow is the slab's, Theme.slab; a card keeps its own
-- children and padding, so it gets the outline and the gradient only.)
local SLAB_OUTLINE = Color3.fromRGB(5, 8, 26)
local NAVY_FILL = Color3.fromRGB(22, 36, 80)
local BEVEL_SEQ = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 156, 172))
-- OCT6 TONE: less bevel (a whisper of a gradient), a hairline in a lighter
-- navy instead of a 3 px black outline, a smaller corner.
BEVEL_SEQ = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(214, 218, 228))
local TONE_EDGE = Color3.fromRGB(44, 62, 108)
local TONE_STROKE = 1.5
local TONE_R = 8

local function card(parent: Instance, name: string?): Frame
	-- V8 MENU: the dark glass panel of the title screen (Theme.slab "panel")
	local f = Instance.new("Frame")
	f.Name = name or "Card"
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	f.BackgroundTransparency = 0.12
	f.BorderSizePixel = 0
	f.Size = UDim2.fromScale(1, 1)
	corner(f, 16)
	stroke(f, Color3.new(1, 1, 1), 1, 0.93)
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = V8.seq("panel")
	g.Parent = f
	f.Parent = parent
	return f
end

local function padding(inst: Instance, px: number?)
	local p = Instance.new("UIPadding")
	local n = UDim.new(0, px or G)
	p.PaddingTop, p.PaddingBottom, p.PaddingLeft, p.PaddingRight = n, n, n, n
	p.Parent = inst
	return p
end

local function stack(parent: Instance, pad: number?): UIListLayout
	local l = Instance.new("UIListLayout")
	l.FillDirection = Enum.FillDirection.Vertical
	l.Padding = UDim.new(0, pad or 8)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = parent
	return l
end

local function scroller(parent: Instance): ScrollingFrame
	local s = Instance.new("ScrollingFrame")
	s.Name = "Scroll"
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.Size = UDim2.fromScale(1, 1)
	s.CanvasSize = UDim2.new()
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.ScrollBarThickness = 3
	s.ScrollBarImageColor3 = SEL
	s.ScrollBarImageTransparency = 0.5
	s.Parent = parent
	return s
end

--[[
	Every label in the file carries its role so `Menu:_restyle` can resize it
	when the viewport flips between wide and narrow.

	`CURRENT_KEY` is which column of TYPE is live right now. It has to be a
	module-level value rather than something `_restyle` walks once, because
	half the labels in this file do not exist when the layout runs: the lobby
	member rows, the browse rows and the leaderboard rows are all built later,
	from server data, and on a narrow screen they would otherwise be created at
	the wide size and stay there until the player resized the window.
]]
local LABEL_ROLE: { [Instance]: string } = {}
local CURRENT_KEY: string = "wide"

local function roleSize(role: string): number
	local spec = TYPE[role] or TYPE.BODY
	return spec[CURRENT_KEY] or spec.wide
end

--[[
	A label with an explicit size, chosen by role.

	`TextScaled` is never set. That is the whole point — see the header. The
	box a label sits in is a container, not a type specification.
]]
local function lbl(parent: Instance, role: string, str: string, colour: Color3?): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = role
	t.BackgroundTransparency = 1
	t.BorderSizePixel = 0
	t.FontFace = ROLE_FACE[role] or FACE.BODY
	t.TextColor3 = colour or INK
	t.TextSize = roleSize(role)
	t.Text = str
	t.TextWrapped = ROLE_WRAPS[role] == true
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextYAlignment = ROLE_WRAPS[role] and Enum.TextYAlignment.Top or Enum.TextYAlignment.Center
	t.RichText = true
	t.Size = UDim2.new(1, 0, 0, math.floor(roleSize(role) * 1.5))
	LABEL_ROLE[t] = role
	t.Parent = parent
	return t
end

local function rightAlign(t: TextLabel): TextLabel
	t.TextXAlignment = Enum.TextXAlignment.Right
	return t
end

--[[
	A button.

	`variant`:
	  "primary"  gold fill — the one thing on the screen you are meant to press
	  "gold"     gold hairline — a real action that is not THE action
	  "ghost"    quiet outline — secondary
	  "danger"   red — leaving, destructive; never placed next to a confirm

	There is deliberately no green variant. Green means up or profit
	(DESIGN_SYSTEM §2); spending it on JOIN and BUY is what made the shop look
	like a generic asset-store page.
]]
local function btn(parent: Instance, variant: string, str: string, radius: number?): TextButton
	local b = Instance.new("TextButton")
	b.Name = "Button"
	b.AutoButtonColor = false
	b.BorderSizePixel = 0
	b.FontFace = (Theme.FACE :: any).TONE_X or FACE.CHUNK   -- V8: heavy, like the PLAY key
	b.Text = str
	b.TextSize = roleSize("BTN")
	b.TextWrapped = false
	b.Size = UDim2.new(1, 0, 0, 44)

	-- OCT6 POLISH: every variant is a chunky button now: a 3 px dark
	-- outline and a vertical bevel (a gradient over the fill). Gold fill =
	-- the one action; navy otherwise (gold text for "gold"); deep red for
	-- leaving. The outline is still named "Edge" (the pickers retint it).
	-- V8 MENU: every variant is a gloss key (white fill under a 3-stop
	-- gradient): primary the green PLAY gloss, gold / ghost the navy key
	-- (white words), danger a deep red. The edge is still named "Edge" (the
	-- pickers retint it), invisible until a picker rings the chosen one.
	local seqKind: any = "navy"
	local ink = INK
	if variant == "primary" then
		seqKind = "green"
	elseif variant == "ghost" then
		seqKind = "panel"
	elseif variant == "danger" then
		seqKind = Color3.fromRGB(150, 48, 60)
	end
	local fill = Color3.new(1, 1, 1)

	b.BackgroundColor3 = fill
	b.BackgroundTransparency = 0
	b.TextColor3 = ink
	corner(b, 12)
	do
		local s = stroke(b, SEL, 1.5, 1)
		s.Name = "Edge"
		local g = Instance.new("UIGradient")
		g.Name = "Gloss"
		g.Rotation = 90
		g.Color = V8.seq(seqKind)
		g.Parent = b
	end

	-- Hover and press are handled here so every button in the menu reacts the
	-- same way. The base colour is captured now; anything that later writes
	-- BackgroundColor3 directly will be undone the first time the pointer
	-- crosses the button, which is why selection states below use the stroke.
	local base = fill
	local hover = base
	local press = base:Lerp(Color3.new(0, 0, 0), 0.20)
	local baseT = if variant == "ghost" then 0.15 else 0
	b.BackgroundTransparency = baseT
	-- `setEnabled` needs to restore the variant's own resting transparency,
	-- not a constant. Writing a constant meant a re-enabled ghost button sat
	-- at the wrong weight until the pointer next crossed it and the leave
	-- tween put it back.
	b:SetAttribute("BaseT", baseT)
	b.MouseEnter:Connect(function()
		TweenService:Create(b, Theme.TWEEN.FAST, {
			BackgroundColor3 = hover,
			BackgroundTransparency = math.max(0, baseT - 0.15),
		}):Play()
	end)
	b.MouseLeave:Connect(function()
		TweenService:Create(b, Theme.TWEEN.FAST, {
			BackgroundColor3 = base,
			BackgroundTransparency = baseT,
		}):Play()
	end)
	b.MouseButton1Down:Connect(function()
		TweenService:Create(b, Theme.TWEEN.FAST, { BackgroundColor3 = press }):Play()
	end)
	b.MouseButton1Up:Connect(function()
		TweenService:Create(b, Theme.TWEEN.FAST, { BackgroundColor3 = hover }):Play()
	end)

	LABEL_ROLE[b] = "BTN"
	--[[
		V8 MENU: a UIGradient tints EVERYTHING its parent draws, the text
		included, so on the dark gloss the button's own words came out
		near-black (the owner, 10-09: "the text on top of it is black").
		A child label is not touched by the parent's gradient: `Caption`
		copies the button's text props and sits exactly over its words,
		hiding the tinted copy underneath. Callers keep writing b.Text /
		b.TextColor3 / b.TextTransparency as before.
	]]
	do
		local cap = Instance.new("TextLabel")
		cap.Name = "Caption"
		cap.BackgroundTransparency = 1
		cap.Size = UDim2.fromScale(1, 1)
		cap.ZIndex = b.ZIndex
		cap.Parent = b
		local function sync()
			cap.Text = b.Text
			cap.TextColor3 = b.TextColor3
			cap.TextTransparency = b.TextTransparency
			cap.TextSize = b.TextSize
			cap.FontFace = b.FontFace
			cap.TextXAlignment = b.TextXAlignment
			cap.TextYAlignment = b.TextYAlignment
			cap.TextWrapped = b.TextWrapped
			cap.TextTruncate = b.TextTruncate
			cap.RichText = b.RichText
			cap.TextScaled = b.TextScaled
			cap.Visible = b.Visible
		end
		sync()
		for _, prop in ipairs({ "Text", "TextColor3", "TextTransparency", "TextSize", "FontFace", "TextXAlignment",
			"TextYAlignment", "TextWrapped", "TextTruncate", "RichText", "TextScaled", "ZIndex" }) do
			b:GetPropertyChangedSignal(prop):Connect(function()
				cap.ZIndex = b.ZIndex
				sync()
			end)
		end
	end
	Sfx.attach(b, (string.upper(str) == "BACK" or string.upper(str) == "LEAVE") and "BACK" or "CLICK")
	b.Parent = parent
	return b
end

-- Grey a control out without destroying it. Also fades its edge, which
-- Theme.setEnabled does not know about because Theme's buttons had none.
local function setEnabled(button: GuiButton, enabled: boolean)
	local baseT = button:GetAttribute("BaseT")
	if typeof(baseT) ~= "number" then baseT = 0.25 end
	button.Active = enabled
	button.AutoButtonColor = false
	button.BackgroundTransparency = enabled and baseT or 0.72
	if button:IsA("TextButton") then
		button.TextTransparency = enabled and 0 or 0.55
	end
	local s = button:FindFirstChild("Edge")
	if s and s:IsA("UIStroke") and s.Transparency < 1 then
		s.Transparency = enabled and 0 or 0.7
	end
end

--[[
	S2 (2026-10-05): the menu's own primitives, for UI/MenuRetention (the
	TODAY card, INVITE, the group lanyard card, the weekly tabs). The same
	functions, not copies: the new pieces are drawn by the real menu kit.
]]
Menu.kit = {
	lbl = lbl, btn = btn, card = card, group = group, padding = padding, stack = stack,
	track = track, rightAlign = rightAlign, setEnabled = setEnabled, corner = corner,
	stroke = stroke, scroller = scroller, FACE = FACE,
	roleSize = function(role: string): number return roleSize(role) end, -- PHONE LANDSCAPE (2026-10-11)
	C = { INK = INK, DIM = DIM, FAINT = FAINT, BG = BG, PANEL = PANEL, FIELD = FIELD, LINE = LINE,
		EDGE = EDGE, ACCENT = ACCENT, GOLD_DEEP = GOLD_DEEP, GOLD_INK = GOLD_INK, UP = UP, DOWN = DOWN, WARN = WARN },
}

-- ─────────────────────────────────────────────────────────────────────
-- slider
-- ─────────────────────────────────────────────────────────────────────
--[[
	A slider built out of the parts above.

	It drags on the X axis only, and it reads the raw `input.Position.X` rather
	than a mouse location, because the topbar GUI inset offsets Y and not X.
	That one detail is why this works identically with IgnoreGuiInset on or off,
	which is a bug that has eaten an evening before.

	── WHY IT COMMITS ON RELEASE ──────────────────────────────────────
	It used to call `onChange` on every single mouse-move of a drag, and
	MenuController turns each of those into a RemoteEvent to the server, which
	writes the profile. Dragging the interface-scale slider across its range
	fired dozens of round trips and, because the same handler also wrote
	UIScale.Scale, forced a full relayout of every screen in the menu on every
	frame of the drag. That is the lag: not rendering, but a remote and a
	re-layout per mouse-move.

	So there are two callbacks now. `onPreview` runs live and must be cheap and
	purely local. `onCommit` runs once, when the drag ends or a click lands,
	and is the only one allowed to touch the network.
]]
local function slider(
	parent: Instance,
	labelText: string,
	min: number,
	max: number,
	step: number,
	fmt: (number) -> string,
	onPreview: ((number) -> ())?,
	onCommit: (number) -> ()
)
	local row = group(parent, labelText)
	row.Size = UDim2.new(1, 0, 0, ROW_H)

	local lab = lbl(row, "MICRO", track(labelText), DIM)
	lab.Size = UDim2.new(0, 170, 0, 16)
	lab.Position = UDim2.new(0, 0, 0.5, -8)

	local readout = rightAlign(lbl(row, "NUM", "", INK))
	readout.Size = UDim2.new(0, 68, 0, 18)
	readout.Position = UDim2.new(1, -68, 0.5, -9)

	local trackBtn = Instance.new("TextButton")
	trackBtn.Name = "Track"
	trackBtn.Text = ""
	trackBtn.AutoButtonColor = false
	trackBtn.BackgroundColor3 = FIELD
	trackBtn.BorderSizePixel = 0
	trackBtn.Size = UDim2.new(1, -260, 0, 8)
	trackBtn.Position = UDim2.new(0, 182, 0.5, -4)
	corner(trackBtn, 4)
	stroke(trackBtn, EDGE, 1, 0.4)
	trackBtn.Parent = row

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = SEL
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	corner(fill, 4)
	fill.Parent = trackBtn

	-- A visible handle. Without one the control reads as a progress bar, which
	-- is what it looked like in the screenshots.
	local knob = Instance.new("Frame")
	knob.Name = "Knob"
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.BackgroundColor3 = Color3.new(1, 1, 1)
	knob.BorderSizePixel = 0
	knob.Size = UDim2.fromOffset(14, 14)
	knob.Position = UDim2.fromScale(0, 0.5)
	knob.ZIndex = 2
	corner(knob, 7)
	knob.Parent = trackBtn

	local value = min
	local dragging = false
	local moveConn: RBXScriptConnection? = nil
	local endConn: RBXScriptConnection? = nil

	local function render()
		local a = (max > min) and ((value - min) / (max - min)) or 0
		a = math.clamp(a, 0, 1)
		fill.Size = UDim2.fromScale(a, 1)
		knob.Position = UDim2.fromScale(a, 0.5)
		readout.Text = fmt(value)
	end

	-- `notify` distinguishes a programmatic set (loading the profile) from a
	-- user drag. A programmatic set must never echo back to the server.
	local function apply(v: number, notify: boolean): boolean
		v = math.clamp(v, min, max)
		if step > 0 then
			v = math.floor((v - min) / step + 0.5) * step + min
			v = math.clamp(v, min, max)
		end
		local changed = math.abs(v - value) >= 1e-6
		if not changed and notify then return false end
		value = v
		render()
		if notify and onPreview then onPreview(value) end
		return changed
	end

	local function fromX(x: number)
		local w = trackBtn.AbsoluteSize.X
		if w <= 0 then return end
		local a = math.clamp((x - trackBtn.AbsolutePosition.X) / w, 0, 1)
		apply(min + a * (max - min), true)
	end

	local function stopDrag()
		if not dragging then return end
		dragging = false
		if moveConn then moveConn:Disconnect() moveConn = nil end
		if endConn then endConn:Disconnect() endConn = nil end
		-- The one network write for the whole gesture.
		onCommit(value)
	end

	-- S4: the track is 8 logical px tall (6 real on a phone). An invisible
	-- 44-logical band over it takes the press too, so a finger can find it.
	local hitBand = Instance.new("TextButton")
	hitBand.Name = "S4_Hit"
	hitBand.Text = ""
	hitBand.BackgroundTransparency = 1
	hitBand.BorderSizePixel = 0
	hitBand.AutoButtonColor = false
	hitBand.Selectable = false
	hitBand.AnchorPoint = Vector2.new(0.5, 0.5)
	hitBand.Position = UDim2.fromScale(0.5, 0.5)
	hitBand.Size = UDim2.new(1, 16, 0, 44)
	hitBand.ZIndex = 3
	hitBand.Parent = trackBtn

	local function begin(input: InputObject)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		if dragging then return end
		dragging = true
		fromX(input.Position.X)

		-- Connected for the life of the drag only. The old version left three
		-- permanent InputChanged handlers running for the whole session.
		moveConn = UserInputService.InputChanged:Connect(function(move)
			if not dragging then return end
			if not trackBtn.Parent then stopDrag() return end
			if move.UserInputType == Enum.UserInputType.MouseMovement
				or move.UserInputType == Enum.UserInputType.Touch then
				fromX(move.Position.X)
			end
		end)
		endConn = UserInputService.InputEnded:Connect(function(done)
			if done.UserInputType == Enum.UserInputType.MouseButton1
				or done.UserInputType == Enum.UserInputType.Touch then
				stopDrag()
			end
		end)
	end
	trackBtn.InputBegan:Connect(begin)
	hitBand.InputBegan:Connect(begin) -- S4

	render()
	return {
		set = function(v: number)
			apply(v, false)
		end,
		get = function(): number
			return value
		end,
		--[[
			Narrow screens cannot afford a 170px label, a 68px readout and a
			track between them: at a 376-wide content column the track comes
			out about 84 pixels long, which is not a control. On narrow the
			label moves above the track and the row gets taller.
		]]
		layout = function(narrow: boolean)
			if narrow then
				row.Size = UDim2.new(1, 0, 0, 56)
				lab.Size = UDim2.new(1, -70, 0, 14)
				lab.Position = UDim2.fromOffset(0, 6)
				readout.Size = UDim2.fromOffset(66, 16) -- PHONE LANDSCAPE (2026-10-11): 14 clipped the 15 NUM a pixel
				readout.Position = UDim2.new(1, -66, 0, 5)
				trackBtn.Size = UDim2.new(1, 0, 0, 8)
				trackBtn.Position = UDim2.fromOffset(0, 32)
			else
				row.Size = UDim2.new(1, 0, 0, ROW_H)
				lab.Size = UDim2.new(0, 170, 0, 16)
				lab.Position = UDim2.new(0, 0, 0.5, -8)
				readout.Size = UDim2.fromOffset(68, 18)
				readout.Position = UDim2.new(1, -68, 0.5, -9)
				trackBtn.Size = UDim2.new(1, -260, 0, 8)
				trackBtn.Position = UDim2.new(0, 182, 0.5, -4)
			end
		end,
	}
end

-- ─────────────────────────────────────────────────────────────────────
-- difficulty picker
-- ─────────────────────────────────────────────────────────────────────
--[[
	Used in two places (pre-launch on PLAY, and in the LOBBY). Each option
	carries its blurb from Config, because the blurbs are the only thing that
	tells a new player what WOLF actually costs them.

	Selection is drawn with the stroke and the ink, NEVER with the fill: `btn`
	owns BackgroundColor3 and tweens it back to the variant's base on
	mouse-leave, so anything written there is undone the first time the pointer
	crosses the button. Gold stroke plus gold text is also the correct reading
	of DESIGN_SYSTEM §2 — gold is focus.
]]
local function difficultyPicker(parent: Instance, onPick: (string) -> ())
	local wrap = group(parent, "Difficulty")
	wrap.Size = UDim2.new(1, 0, 0, 92)

	local rowFrame = group(wrap, "Row")
	rowFrame.Size = UDim2.new(1, 0, 0, 40)
	local row = Instance.new("UIListLayout")
	row.FillDirection = Enum.FillDirection.Horizontal
	row.Padding = UDim.new(0, 8)
	row.SortOrder = Enum.SortOrder.LayoutOrder
	row.VerticalAlignment = Enum.VerticalAlignment.Center
	row.Parent = rowFrame
	-- PHONE LANDSCAPE (2026-10-11): the 2 x 2 alternative (setGrid)
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0.5, -4, 0, 40)
	grid.CellPadding = UDim2.fromOffset(8, 8)
	grid.SortOrder = Enum.SortOrder.LayoutOrder

	local blurb = lbl(wrap, "BODY", "", DIM)
	blurb.Size = UDim2.new(1, 0, 0, 40)
	blurb.Position = UDim2.fromOffset(0, 50)

	local buttons: { [string]: TextButton } = {}
	local strokes: { [string]: UIStroke } = {}
	local selected = Config.DIFFICULTIES[2].id
	local interactive = true

	local function paint()
		for _, d in ipairs(Config.DIFFICULTIES) do
			local b = buttons[d.id]
			local st = strokes[d.id]
			local on = (d.id == selected)
			if b then
				b.TextColor3 = INK   -- V8: the ring says which, not the colour of the words
				b.TextTransparency = interactive and 0 or 0.35
			end
			if st then
				-- OCT6 POLISH: the selected one is ringed in gold; the rest keep the dark outline
				st.Color = SEL   -- V8: a light-blue ring on the chosen one, none on the rest
				st.Thickness = 2
				st.Transparency = if not on then 1 elseif interactive then 0 else 0.45
			end
			if on then blurb.Text = d.blurb end
		end
	end

	for i, d in ipairs(Config.DIFFICULTIES) do
		local b = btn(rowFrame, "ghost", d.label)
		b.Size = UDim2.new(0.25, -6, 1, 0)
		b.LayoutOrder = i
		b.Name = d.id
		buttons[d.id] = b
		local st = b:FindFirstChild("Edge")
		if st and st:IsA("UIStroke") then strokes[d.id] = st end
		local function pick()
			if not interactive then return end
			selected = d.id
			paint()
			onPick(d.id)
		end
		b.MouseButton1Click:Connect(pick)
		InputHints.hitPad(b, pick) -- PHONE LANDSCAPE (2026-10-11): 40 logical is ~37 px on a phone
	end
	paint()

	return {
		set = function(id: string)
			for _, d in ipairs(Config.DIFFICULTIES) do
				if d.id == id then selected = id break end
			end
			paint()
		end,
		get = function(): string
			return selected
		end,
		setInteractive = function(on: boolean)
			interactive = on
			paint()
		end,
		-- PHONE LANDSCAPE (2026-10-11): in a phone column four keys across
		-- were 54 px and INTERN touched its edges; 2 x 2 instead. The picker
		-- grows from 92 to 136 tall; `height()` says which.
		setGrid = function(on: boolean)
			row.Parent = if on then nil else rowFrame
			grid.Parent = if on then rowFrame else nil
			rowFrame.Size = UDim2.new(1, 0, 0, if on then 88 else 40)
			blurb.Position = UDim2.fromOffset(0, if on then 96 else 50)
			wrap.Size = UDim2.new(1, 0, 0, if on then 136 else 92)
		end,
		height = function(): number
			return wrap.Size.Y.Offset
		end,
	}
end

-- ─────────────────────────────────────────────────────────────────────
-- construction
-- ─────────────────────────────────────────────────────────────────────

-- The nav rail. `screen` is what pressing it navigates to, for the active
-- highlight; `action` is what it fires. SOLO has no screen — it starts a run.
--[[
	`action` is fired at MenuController. `screen` navigates locally instead,
	without going through the controller at all.

	SOLO used to fire "solo" the instant it was clicked, from anywhere in the
	menu, which launched a run at whatever difficulty the PLAY picker happened
	to be holding — on a fresh session, the default, chosen by nobody. It now
	opens a screen and the run starts from a button there.
]]
-- V8 MENU: the approved layout. HOME first (the title screen), sentence
-- case, and PLAY is no longer a row: it is the big green key at the foot
-- of the rail (Menu:_buildPlayKey), still firing "goPlay".
local NAV = {
	{ id = "HOME", label = "Home", screen = "TITLE" },
	{ id = "SOLO", label = "Solo", screen = "SOLO" },
	{ id = "SHOP", label = "Shop", action = "goShop" },
	{ id = "CAREER", label = "Career", screen = "CAREER" }, -- OCT6 CAREER (UI/MenuCareer)
	{ id = "LEADERBOARD", label = "Leaderboard", action = "goLeaderboard" },
	{ id = "SETTINGS", label = "Settings", action = "goSettings" },
}

-- Which nav item lights up for which screen. BROWSE and LOBBY are children of
-- PLAY, so PLAY stays lit while you are in them.
local NAV_FOR_SCREEN: { [string]: string } = {
	TITLE = "HOME",
	PLAY = "PLAY",
	BROWSE = "PLAY",
	LOBBY = "PLAY",
	SOLO = "SOLO",
	SHOP = "SHOP",
	CAREER = "CAREER", -- OCT6 CAREER
	LEADERBOARD = "LEADERBOARD",
	SETTINGS = "SETTINGS",
}

-- V8 MENU: sentence case, as in the mock ("Shop", not "THE SHOP")
local TITLES = {
	TITLE = { "", "" },
	PLAY = { "Find a firm", "Up to four traders. One bank account between you." },
	BROWSE = { "Public lobbies", "Anyone can join these." },
	LOBBY = { "Lobby", "" },
	SOLO = { "Solo run", "One trader, one bank account, nobody else to blame." },
	SHOP = { "Shop", "Cosmetics. None of it touches the market, the quota, Heat or the Bank." }, -- V8
	LEADERBOARD = { "Leaderboard", "" },
	CAREER = { "Career", "Ranks are earned on the floor. Each one comes with something." }, -- OCT6 CAREER
	SETTINGS = { "Settings", "" },
}

local BACK_TO = {
	PLAY = "TITLE",
	BROWSE = "PLAY",
	SOLO = "TITLE",
	SHOP = "TITLE",
	CAREER = "TITLE", -- OCT6 CAREER
	LEADERBOARD = "TITLE",
	SETTINGS = "TITLE",
}

--[[
	The live menu, for probes and for anything that needs to drive it without
	holding a reference. Mirrors `Phone.get()` and `Terminal.get()` — a
	module-level `current` is the only way a Studio probe can reach an
	instance that otherwise lives inside MenuController's closure.

	Added while verifying the rebuilt shop: the paint pass is gated on
	`self.screen == "SHOP"`, so forcing a screen's `Visible` from a probe shows
	the page but never repaints it, and the OWNED state read as broken when it
	was not. `show("SHOP")` through this accessor exercises the real path.
]]
local current: any = nil
function Menu.get(): any
	return current
end

function Menu.new()
	local self = setmetatable({}, Menu)
	current = self

	self.onAction = nil :: ((string, any?) -> ())?
	self.screen = "TITLE"
	self.lobby = nil :: any
	self.profile = nil :: any
	self.you = 0
	self.destroyed = false
	self.narrow = false
	-- true until the menu first hides the world; see _setWorldUIVisible.
	self.worldUIOn = true
	self.worldUIConn = nil :: RBXScriptConnection?
	-- Screens register a function here to re-lay-out when the canvas flips
	-- between wide and narrow. Keeping each screen's responsive rule next to
	-- its construction beats one god-function that knows about all seven.
	self._responsive = {} :: { (boolean, number, number) -> () }

	self.gui = Theme.screenGui("BrokeStreetMenu", 90)
	self.gui.Enabled = false

	-- `backdrop` is the full screen. `root` is the logical canvas: sized to
	-- viewport/scale, with a UIScale to reconcile the two. See applyCanvas.
	local backdrop = group(self.gui, "Backdrop")
	self.backdrop = backdrop

	--[[
		The scrim.

		Still semi-transparent, because the office behind the menu is an
		art-directed camera shot and DESIGN_SYSTEM §1 says the overlay lets you
		see the floor. But the first pass at 0.12 read as *"something's
		glitching"* rather than as a menu, and the reason turned out to be
		mostly that the whole in-game HUD was still live underneath it — see
		`_setWorldUIVisible`. With the HUD gone and the blur on, this can sit
		darker without hiding the room.
	]]
	local scrim = Instance.new("Frame")
	scrim.Name = "Scrim"
	scrim.BackgroundColor3 = BG
	scrim.BackgroundTransparency = SCRIM_ALPHA
	scrim.BorderSizePixel = 0
	scrim.Size = UDim2.fromScale(1, 1)
	scrim.ZIndex = 0
	scrim.Parent = backdrop
	do
		-- V8 MENU: the mock's background is the blurred office showing
		-- through: lighter at the top, darker under the cards.
		scrim.BackgroundTransparency = 0
		local g = Instance.new("UIGradient")
		g.Name = "V8Fade"
		g.Rotation = 90
		g.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.42), NumberSequenceKeypoint.new(0.6, 0.26), NumberSequenceKeypoint.new(1, 0.14),
		})
		g.Parent = scrim
	end
	-- REAL DEVICE (2026-10-21): paint past every edge of every screen (Screen.fullBleed)
	Screen.fullBleed(scrim)
	self.scrim = scrim

	local root = group(backdrop, "Canvas")
	self.root = root

	self.canvasScale = Instance.new("UIScale")
	self.canvasScale.Scale = 1
	self.canvasScale.Parent = root

	-- The player's own interface-scale preference. It is now a MULTIPLIER on
	-- top of the automatic resolution fit, rather than — as `self.scale` was
	-- — the only thing standing between this UI and a 4K monitor. Nothing
	-- outside this file ever touched it, so the rename is safe.
	self.userScale = 1

	self:_buildTopBar()
	self:_buildRail()
	self:_buildContent()
	self:_buildFooter()

	-- The one difficulty the player has chosen, wherever they chose it. PLAY
	-- and SOLO each have a picker and they are two views of this, not two
	-- separate settings — picking SHARK on one and starting from the other
	-- must not quietly launch a Broker run.
	self.pendingDiff = Config.DIFFICULTIES[2].id

	self.screens = {}
	self.screens.TITLE = self:_buildTitle()
	self.screens.PLAY = self:_buildPlay()
	self.screens.SOLO = self:_buildSolo()
	self.screens.BROWSE = self:_buildBrowse()
	self.screens.LOBBY = self:_buildLobby()
	self.screens.SHOP = self:_buildShop()
	self.screens.LEADERBOARD = self:_buildLeaderboard()
	self.screens.SETTINGS = self:_buildSettings()

	-- OCT6 CAREER: the CAREER screen (UI/MenuCareer) registers itself in
	-- self.screens. Guarded: if it fails, the rail item simply does nothing.
	do
		local ok, err = pcall(function()
			local mod = script.Parent:FindFirstChild("MenuCareer")
			if mod then (require(mod :: ModuleScript) :: any).install(self) end
		end)
		if not ok then warn("[Menu] MenuCareer failed: " .. tostring(err)) end
	end
	-- V8 PAYDAY: the end-of-run paycheck, shown over the menu once per run
	do
		local ok, err = pcall(function()
			local mod = script.Parent:FindFirstChild("Payday")
			if mod then (require(mod :: ModuleScript) :: any).install(self) end
		end)
		if not ok then warn("[Menu] Payday failed: " .. tostring(err)) end
	end

	self:_watchViewport()
	self:show("TITLE")
	return self
end

function Menu:_fire(action: string, payload: any?)
	if self.onAction then
		task.spawn(self.onAction, action, payload)
	end
end

-- ─────────────────────────────────────────────────────────────────────
-- chrome
-- ─────────────────────────────────────────────────────────────────────
--[[
	OCT6 POLISH (2026-10-07): THE SHELL, rebuilt in the one style.

	The owner's screenshots: the new chunky sticker cards sat inside the OLD
	shell (a thin letter-spaced rail with no panel, a small Oswald header,
	an outline BACK, a hairline CASH box) and "everything just doesn't fit
	in". Now the logo is a big chunky wordmark with a stroke and a hard
	shadow, CASH is a slab pill with a bill icon, the rail is a column of
	slab buttons with an icon each (the active one gold-filled), and the
	section header is a slab panel with the BACK slab inside it. Every
	slab is Theme.slab: navy gradient, 3 px dark outline, 1 px lighter top,
	hard 4 px shadow.

	LOGO SIZE: on the title screen the wordmark is LOGO_TITLE_PX (62,
	2.4x the old 26) with a 20 px tagline; on every other screen LOGO_PX
	(40) and a 15 px tagline, so the cards and lists keep their room. The
	top bar is TOPBAR_TITLE_H tall on TITLE and TOPBAR_H elsewhere.
]]
local POLISH: any = (Config :: any).MENU_POLISH or {}
local LOGO_TITLE_PX = tonumber(POLISH.LOGO_TITLE_PX) or 62
local LOGO_PX = tonumber(POLISH.LOGO_PX) or 40
local TOPBAR_TITLE_H = 128

-- the rail's icon glyphs (Config.MENU_POLISH.RAIL_ICONS[id] = "rbxassetid://..." replaces one)
local RAIL_GLYPH: { [string]: string } = {
	PLAY = "▶", SOLO = "1", SHOP = "$", CAREER = "★", LEADERBOARD = "#", SETTINGS = "≡",
}

local CHUNK_INK = Color3.fromRGB(5, 8, 26)

-- a chunky label: FredokaOne, white, dark stroke
local function chunk(parent: Instance, size: number, str: string, colour: Color3?, strokePx: number?): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = "Chunk"
	t.BackgroundTransparency = 1
	t.BorderSizePixel = 0
	t.FontFace = FACE.CHUNK
	t.TextSize = size
	t.TextColor3 = colour or INK
	t.Text = str
	t.TextWrapped = false
	t.RichText = true
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextYAlignment = Enum.TextYAlignment.Center
	t.Parent = parent
	-- OCT6 TONE: white on navy needs no outline; a stroke only where a
	-- caller asks, and Theme.inkStroke caps it at 1.5 px
	if (strokePx or 0) > 0 then Theme.inkStroke(t, strokePx) end
	return t
end

function Menu:_topH(): number
	if self.compact then return TOPBAR_COMPACT_H end -- PHONE (2026-10-11): every row counts at 390 tall
	return if self.screen == "TITLE" and not self.narrow then TOPBAR_TITLE_H else TOPBAR_H
end

function Menu:_buildTopBar()
	local bar = group(self.root, "TopBar")
	bar.Size = UDim2.new(1, 0, 0, TOPBAR_H)
	self.topBar = bar

	--[[
		The wordmark. Luckiest Guy, no outline (2026-10-07: "remove the black
		outline of the Stonk Street text"), a soft shadow under it, STREET in
		the gold. V8: the gold lives here and in the tagline, almost nowhere
		else.
	]]
	local LOGO_FACE = Font.fromEnum(Enum.Font.LuckiestGuy)
	local text = ("STONK <font color=\"#%s\">STREET</font>"):format(V8.GOLD:ToHex())
	local shadow = lbl(bar, "WORDMARK", "STONK STREET", Color3.new(0, 0, 0))
	shadow.Name = "WordmarkShadow"
	LABEL_ROLE[shadow] = nil   -- sized in _relayout, not by role
	shadow.FontFace = LOGO_FACE
	shadow.TextTransparency = 0.62   -- V8: a soft drop, not the old hard black copy
	self.wordmarkShadow = shadow

	local mark = lbl(bar, "WORDMARK", text, INK)
	mark.Name = "Wordmark"
	LABEL_ROLE[mark] = nil
	mark.FontFace = LOGO_FACE
	self.wordmark = mark

	-- the tagline: heavy small caps, wide letter-spacing (thin spaces; it is
	-- never measured or truncated). Gold in A / B, quiet in C.
	local tagText = spaced("BACKED BY ABSOLUTELY NOTHING", "\u{2009}\u{2009}")
	local sub = chunk(bar, 15, tagText, V8.taglineColour(), 0)
	sub.FontFace = (Theme.FACE :: any).TONE_X or FACE.CHUNK
	sub.Name = "Tagline"
	self.wordmarkSub = sub

	--[[
		Persistent Cash: a navy gloss key. A green note (the icon) and the
		number in the bold mono. The only persistent value on the menu.
	]]
	local cashWrap = Instance.new("Frame")
	cashWrap.Name = "Cash"
	cashWrap.BorderSizePixel = 0
	cashWrap.AnchorPoint = Vector2.new(1, 0.5)
	cashWrap.Size = UDim2.fromOffset(212, 52)
	cashWrap.Parent = bar
	local cashFace = Theme.slab(cashWrap, "navy", 12)
	self.cashWrap = cashWrap

	local bill = Instance.new("Frame")
	bill.Name = "Bill"
	bill.BackgroundColor3 = Color3.new(1, 1, 1)
	bill.BorderSizePixel = 0
	bill.AnchorPoint = Vector2.new(0, 0.5)
	bill.Position = UDim2.new(0, 12, 0.5, 0)
	bill.Size = UDim2.fromOffset(34, 22)
	corner(bill, 5)
	do
		local g = Instance.new("UIGradient")
		g.Rotation = 90
		g.Color = ColorSequence.new(Color3.fromRGB(124, 245, 174), Color3.fromRGB(34, 184, 98))
		g.Parent = bill
		local hi = Instance.new("Frame")
		hi.Name = "Hi"
		hi.BackgroundColor3 = Color3.new(1, 1, 1)
		hi.BackgroundTransparency = 0.4
		hi.BorderSizePixel = 0
		hi.Position = UDim2.new(0, 3, 0, 1)
		hi.Size = UDim2.new(1, -6, 0, 1)
		hi.Parent = bill
	end
	--[[
		REAL DEVICE (2026-10-21), her phone (14.png): the drawn green
		rectangle read as a placeholder. A real in-game picture for now: the
		game's own banded $100 (Shared.Textures.NoteBundle, bundle_100.png:
		the green strap still reads as cash at 20 px). One id,
		Config.MENU_CASH_ICON, for when she makes her own; "" = the drawn one.
	]]
	do
		local id = (Config :: any).MENU_CASH_ICON
		if typeof(id) == "string" and id ~= "" then
			for _, c in ipairs(bill:GetChildren()) do
				c:Destroy()
			end
			bill.BackgroundTransparency = 1
			bill.Position = UDim2.new(0, 10, 0.5, 0)
			bill.Size = UDim2.fromOffset(43, 20)
			local img = Instance.new("ImageLabel")
			img.Name = "Img"
			img.BackgroundTransparency = 1
			img.BorderSizePixel = 0
			img.Image = id
			img.ScaleType = Enum.ScaleType.Fit
			img.Size = UDim2.fromScale(1, 1)
			img.Parent = bill
			corner(img, 3)
		end
	end
	bill.Parent = cashFace

	self.cashValue = chunk(cashFace, 24, "—", INK, 0) -- LOADING STATE (2026-10-11): never "$0" before the save
	self.cashValue.FontFace = FACE.NUMB
	self.cashValue.Name = "Value"
	self.cashValue.TextXAlignment = Enum.TextXAlignment.Right
	self.cashValue.TextTruncate = Enum.TextTruncate.AtEnd
	self.cashValue.Position = UDim2.new(0, 58, 0, 0)
	self.cashValue.Size = UDim2.new(1, -74, 1, 0)
end

--[[
	V8 MENU: the rail. No box round it. Each row is an icon tile and a word;
	the row you are on is the V8 "active" key (white glass / sky blue / a
	lit navy key, Config.MENU_V8.ACTIVE). The rest are bare until hovered.
]]
local function railIcon(parent: Instance, id: string, glyph: string?): GuiObject
	local icons: any = ((Config :: any).MENU_V8 or {}).ICONS or {}
	local railIcons = typeof(POLISH.RAIL_ICONS) == "table" and POLISH.RAIL_ICONS or {}
	local img = railIcons[id] or icons[id]
	if typeof(img) == "string" and img ~= "" then
		local i = Instance.new("ImageLabel")
		i.Name = "Img"
		i.BackgroundTransparency = 1
		i.Image = img
		i.ImageColor3 = V8.ICON
		i.ScaleType = Enum.ScaleType.Fit
		i.AnchorPoint = Vector2.new(0.5, 0.5)
		i.Position = UDim2.fromScale(0.5, 0.5)
		i.Size = UDim2.fromScale(0.56, 0.56)
		i.ZIndex = 3
		i.Parent = parent
		return i
	end
	local g = chunk(parent, 17, glyph or "•", V8.ICON, 0)
	g.Name = "Glyph"
	g.RichText = false
	g.Size = UDim2.fromScale(1, 1)
	g.TextXAlignment = Enum.TextXAlignment.Center
	g.ZIndex = 3
	return g
end

local function tintIcon(glyph: GuiObject, c: Color3)
	if glyph:IsA("ImageLabel") then
		glyph.ImageColor3 = c
	elseif glyph:IsA("TextLabel") then
		glyph.TextColor3 = c
	end
end

function Menu:_buildRail()
	local rail = group(self.root, "Rail")
	self.rail = rail

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.Padding = UDim.new(0, 7)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = rail
	self.railLayout = layout

	self.navItems = {} :: { [string]: any }

	for i, item in ipairs(NAV) do
		local holder = Instance.new("TextButton")
		holder.Name = item.id
		holder.AutoButtonColor = false
		holder.Text = ""
		holder.BorderSizePixel = 0
		holder.BackgroundColor3 = Color3.new(1, 1, 1)
		holder.BackgroundTransparency = 1
		holder.Size = UDim2.new(1, 0, 0, 54)
		holder.LayoutOrder = i
		holder.Parent = rail
		corner(holder, 12)
		Sfx.attach(holder)
		-- the active key, built once and shown on the current row only
		local face = Theme.slab(holder, "active", 12)
		Theme.slabPress(holder, face)
		local lip = holder:FindFirstChild("SlabShadow")

		-- the icon tile (its own little navy key)
		local tileBox = Instance.new("Frame")
		tileBox.Name = "Icon"
		tileBox.BorderSizePixel = 0
		tileBox.AnchorPoint = Vector2.new(0, 0.5)
		tileBox.Position = UDim2.new(0, 9, 0.5, -1)
		tileBox.Size = UDim2.fromOffset(38, 38)
		tileBox.ZIndex = 2
		tileBox.Parent = holder
		local tileFace = Theme.slab(tileBox, "tile", 10)
		local glyph = railIcon(tileFace, item.id, RAIL_GLYPH[item.id])

		local text = lbl(holder, "NAV", item.label, INK)
		text.Name = "Label"
		text.FontFace = (Theme.FACE :: any).TONE_X or FACE.CHUNK
		text.TextTruncate = Enum.TextTruncate.AtEnd
		text.RichText = false
		text.ZIndex = 3

		-- the chevron on the current row
		local chev = chunk(holder, 20, "›", INK, 0)
		chev.Name = "Chevron"
		chev.RichText = false
		chev.AnchorPoint = Vector2.new(1, 0.5)
		chev.Position = UDim2.new(1, -12, 0.5, -2)
		chev.Size = UDim2.fromOffset(14, 28)
		chev.TextXAlignment = Enum.TextXAlignment.Center
		chev.TextTransparency = 0.3
		chev.ZIndex = 3

		local it = {
			button = holder,
			face = face,
			lip = lip,
			disc = tileBox,
			tileFace = tileFace,
			glyph = glyph,
			text = text,
			chev = chev,
			def = item,
			wide = item.label,
			narrow = item.label,
		}
		self.navItems[item.id] = it

		holder.MouseEnter:Connect(function()
			if self._activeNav ~= item.id then holder.BackgroundTransparency = 0.95 end
		end)
		holder.MouseLeave:Connect(function()
			self:_paintNav()
		end)
		local function go()
			if item.screen then
				self:show(item.screen)
				if item.screen == "TITLE" then self:_fire("navigated", "TITLE") end
			elseif item.action then
				self:_fire(item.action)
			end
		end
		holder.MouseButton1Click:Connect(go)
		-- PHONE LANDSCAPE (2026-10-11): the phone rail's keys are ~40 real px;
		-- the S4 pad makes each a 44 px thumb target (touch only)
		InputHints.hitPad(holder, go)
	end

	self:_buildPlayKey()
	self:_paintNav()
end

--[[
	V8 MENU: PLAY, the green key at the foot of the rail (the mock's
	"price button, grown up"): a play disc, PLAY big, the picked difficulty
	small under it, a slow light sweep. Fires "goPlay" as the rail row did.
]]
function Menu:_buildPlayKey()
	local b = Instance.new("TextButton")
	b.Name = "PlayKey"
	b.AutoButtonColor = false
	b.Text = ""
	b.BorderSizePixel = 0
	b.Size = UDim2.fromOffset(RAIL_W, 80)
	b.Parent = self.root
	Sfx.attach(b)
	local face = Theme.slab(b, "green", 16, 3)
	Theme.slabPress(b, face, 3)
	face.ClipsDescendants = true
	self.playKey = b

	local disc = Instance.new("Frame")
	disc.Name = "Disc"
	disc.BackgroundColor3 = Color3.new(1, 1, 1)
	disc.BackgroundTransparency = 0.78
	disc.BorderSizePixel = 0
	disc.AnchorPoint = Vector2.new(0, 0.5)
	disc.Position = UDim2.new(0, 16, 0.5, 0)
	disc.Size = UDim2.fromOffset(46, 46)
	corner(disc, 999)
	stroke(disc, Color3.new(1, 1, 1), 1, 0.55)
	disc.Parent = face
	local tri = railIcon(disc, "PLAY", "▶")
	tintIcon(tri, Color3.new(1, 1, 1))
	tri.Position = UDim2.fromScale(0.54, 0.5)

	local word = chunk(face, 30, "PLAY", INK, 0)
	word.Name = "Word"
	word.FontFace = (Theme.FACE :: any).TONE_X or FACE.CHUNK
	word.RichText = false
	word.Position = UDim2.new(0, 74, 0, 12)
	word.Size = UDim2.new(1, -84, 0, 34)
	word.ZIndex = 3
	Theme.textDrop(word, 2, Color3.fromRGB(0, 60, 25), 0.5)
	self.playKeyWord = word -- LOBBY ROUTING (2026-10-11): "PLAY" or "LOBBY"

	local sub = chunk(face, 14, "", INK, 0)
	sub.Name = "Sub"
	sub.FontFace = (Theme.FACE :: any).TONE_X or FACE.CHUNK
	sub.RichText = false
	sub.TextTransparency = 0.08
	sub.Position = UDim2.new(0, 75, 0, 46)
	sub.Size = UDim2.new(1, -84, 0, 18)
	sub.ZIndex = 3
	self.playKeySub = sub

	-- the light sweep, every few seconds
	local sweep = Instance.new("Frame")
	sweep.Name = "Sweep"
	sweep.BackgroundColor3 = Color3.new(1, 1, 1)
	sweep.BorderSizePixel = 0
	sweep.Rotation = 20
	sweep.Size = UDim2.new(0, 60, 1.6, 0)
	sweep.AnchorPoint = Vector2.new(0.5, 0.5)
	sweep.Position = UDim2.new(0, -60, 0.5, 0)
	sweep.ZIndex = 2
	do
		local g = Instance.new("UIGradient")
		g.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.55), NumberSequenceKeypoint.new(1, 1),
		})
		g.Parent = sweep
	end
	sweep.Parent = face
	task.spawn(function()
		while b.Parent and not self.destroyed do
			task.wait(3.6)
			if self.gui.Enabled then
				sweep.Position = UDim2.new(0, -60, 0.5, 0)
				TweenService:Create(sweep, TweenInfo.new(1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
					{ Position = UDim2.new(1, 60, 0.5, 0) }):Play()
			end
		end
	end)

	b.MouseButton1Click:Connect(function()
		-- LOBBY ROUTING (2026-10-11): in a lobby, PLAY takes you back to it
		-- (the owner: "route you back to your lobby, not to the main play
		-- menu"); out of one it opens the find-a-firm screen as before.
		if self.lobby then
			self:show("LOBBY")
		else
			self:_fire("goPlay")
		end
	end)
	self:_paintPlayKey()
end

--[[
	LOBBY ROUTING (2026-10-11). The rail key's one state machine:

	  not in a lobby, on Home / Solo / Shop / ...   PLAY · PARTY · BROKER -> PLAY
	  in a lobby,     on Home / Solo / Shop / ...   LOBBY · RETURN 2/4    -> LOBBY
	  on PLAY, BROWSE or LOBBY                      hidden (you are there; in
	                                                the lobby START RUN is the
	                                                only go button)

	Repainted from show() and setLobby(), the two things that change it.
]]
function Menu:_paintPlayKey()
	if not self.playKeySub then return end
	local L = self.lobby
	if L then
		local max = tonumber(L.max) or Config.MAX_PLAYERS
		local n = typeof(L.members) == "table" and #L.members or 1
		if self.playKeyWord then self.playKeyWord.Text = "LOBBY" end
		self.playKeySub.Text = ("RETURN · %d/%d"):format(n, max)
	else
		local id = self.pendingDiff or Config.DIFFICULTIES[2].id
		local label = id
		for _, d in ipairs(Config.DIFFICULTIES) do
			if d.id == id then label = tostring(d.label or d.id) end
		end
		if self.playKeyWord then self.playKeyWord.Text = "PLAY" end
		self.playKeySub.Text = string.upper("Party · " .. label)
	end
	if self.playKey then
		local s = self.screen
		self.playKey.Visible = not (s == "PLAY" or s == "BROWSE" or s == "LOBBY")
	end
end

-- LOBBY ROUTING (2026-10-11): for MenuController's goPlay
function Menu:inLobby(): boolean
	return self.lobby ~= nil
end

-- Repaint the rail from `self.screen`: the CURRENT section is the V8
-- active key; every other row is bare, its icon on a navy tile.
function Menu:_paintNav()
	local active = NAV_FOR_SCREEN[self.screen]
	self._activeNav = active
	local ink = V8.activeInk()
	for id, it in pairs(self.navItems) do
		local on = (id == active)
		it.face.Visible = on
		if it.lip then (it.lip :: GuiObject).Visible = on end
		it.button.BackgroundTransparency = 1
		it.text.TextColor3 = if on then ink else Color3.fromRGB(230, 236, 250)
		it.chev.Visible = on and not self.narrow
		it.chev.TextColor3 = ink
		-- the icon tile: navy at rest; on the active key it follows the style
		if on and V8.STYLE ~= "A" then
			Theme.paintSlab(it.tileFace, "navy")
			it.tileFace.BackgroundTransparency = if V8.STYLE == "B" then 0.55 else 0.8
		else
			Theme.paintSlab(it.tileFace, if on then "navy" else "tile")
			it.tileFace.BackgroundTransparency = 0
		end
		tintIcon(it.glyph, if on then (if V8.STYLE == "A" then Color3.new(1, 1, 1) else V8.activeIcon()) else V8.ICON)
	end
	-- PLAY glows a touch while you are on one of its screens
	if self.playKey then
		local pk = self.playKey:FindFirstChild("SlabFace")
		if pk then
			local e = pk:FindFirstChild("SlabEdge")
			if e and e:IsA("UIStroke") then
				e.Transparency = if active == "PLAY" then 0.2 else 1
				e.Thickness = 2
			end
		end
	end
end

function Menu:_buildContent()
	local content = group(self.root, "Content")
	self.content = content

	-- V8 MENU: the header is bare (no panel): the title big and white, one
	-- quiet line under it. BACK is a small navy key, shown only on screens
	-- whose way back is not Home (Home is in the rail).
	local head = Instance.new("Frame")
	head.Name = "Head"
	head.BackgroundTransparency = 1
	head.BorderSizePixel = 0
	head.Size = UDim2.new(1, 0, 0, 64)
	head.Parent = content
	self.head = head
	local headFace = group(head, "HeadFace")
	self.headFace = headFace

	self.headTitle = lbl(headFace, "H1", "", INK)
	self.headTitle.FontFace = (Theme.FACE :: any).TONE_X or FACE.CHUNK
	self.headTitle.RichText = false
	self.headTitle.TextTruncate = Enum.TextTruncate.AtEnd
	self.headTitle.Position = UDim2.fromOffset(0, 0)
	self.headTitle.Size = UDim2.new(1, -150, 0, 40)
	LABEL_ROLE[self.headTitle] = nil
	self.headTitle.TextSize = 36

	self.headSub = lbl(headFace, "SMALL", "", SOFT)
	self.headSub.TextTransparency = 0
	self.headSub.TextWrapped = false
	self.headSub.TextTruncate = Enum.TextTruncate.AtEnd
	self.headSub.TextYAlignment = Enum.TextYAlignment.Center
	self.headSub.Position = UDim2.fromOffset(1, 40)
	self.headSub.Size = UDim2.new(1, -150, 0, 20)
	LABEL_ROLE[self.headSub] = nil
	self.headSub.TextSize = 15

	-- BACK: a navy key (the TextButton is self.backBtn; show() toggles it)
	local back = Instance.new("TextButton")
	back.Name = "Back"
	back.AutoButtonColor = false
	back.BorderSizePixel = 0
	back.AnchorPoint = Vector2.new(1, 0.5)
	back.Position = UDim2.new(1, 0, 0.5, 0)
	back.Size = UDim2.fromOffset(112, 42)
	back.Parent = headFace
	Sfx.attach(back, "BACK")
	local backFace = Theme.slab(back, "navy", 12)
	Theme.slabPress(back, backFace)
	local bl = chunk(backFace, 16, "‹  Back", INK, 0)
	bl.Name = "Label"
	bl.FontFace = (Theme.FACE :: any).TONE_X or FACE.CHUNK
	bl.RichText = false
	bl.Size = UDim2.fromScale(1, 1)
	bl.TextXAlignment = Enum.TextXAlignment.Center
	self.backBtn = back
	self.backBtn.MouseButton1Click:Connect(function()
		self:back()
	end)

	local body = group(content, "Body")
	self.body = body
end

function Menu:_buildFooter()
	local foot = group(self.root, "Footer")
	foot.Size = UDim2.new(1, 0, 0, FOOTER_H)
	self.footer = foot

	local hair = Instance.new("Frame")
	hair.Name = "Hair"
	hair.BackgroundColor3 = LINE
	hair.BorderSizePixel = 0
	hair.Size = UDim2.new(1, 0, 0, 1)
	hair.Visible = false   -- OCT6 POLISH: no hairlines in the one style
	hair.Parent = foot

	--[[
		The status line is where "No lobby with that code" lands, and it used to
		be an 11px grey caption in the bottom-left corner that nobody could read.
		It is a banner now: body-sized white type on a panel, with a coloured bar
		saying what kind of message it is. It sits ABOVE the footer so it rises
		into the player's eyeline instead of hiding under the hairline.
	]]
	local banner = Instance.new("Frame")
	banner.Name = "StatusBanner"
	banner.BackgroundColor3 = NAVY_FILL   -- OCT6 POLISH: a slab-coloured banner
	banner.BackgroundTransparency = 0.02
	banner.BorderSizePixel = 0
	banner.AutomaticSize = Enum.AutomaticSize.X
	banner.Size = UDim2.fromOffset(0, 40)
	banner.Position = UDim2.new(0, 0, 0, -48)
	banner.Visible = false
	banner.Parent = foot
	corner(banner, TONE_R)
	self.statusEdge = stroke(banner, SLAB_OUTLINE, 3, 0) -- OCT6 POLISH
	self.statusEdge.Thickness = TONE_STROKE   -- OCT6 TONE
	do
		local g = Instance.new("UIGradient")
		g.Rotation = 90
		g.Color = BEVEL_SEQ
		g.Parent = banner
	end
	local pad = padding(banner, 0)
	pad.PaddingLeft = UDim.new(0, 20)
	pad.PaddingRight = UDim.new(0, 16)
	self.statusBanner = banner

	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.BorderSizePixel = 0
	bar.BackgroundColor3 = ACCENT
	bar.Size = UDim2.new(0, 4, 1, -12)
	bar.Position = UDim2.new(0, -12, 0, 6)
	bar.Parent = banner
	self.statusBar = bar

	self.status = lbl(banner, "BODY", "", INK)
	self.status.FontFace = FACE.MED
	self.status.TextWrapped = false
	self.status.TextYAlignment = Enum.TextYAlignment.Center
	self.status.AutomaticSize = Enum.AutomaticSize.X
	self.status.Size = UDim2.new(0, 0, 1, 0)
	LABEL_ROLE[self.status] = "BODY"

	self.statusRight = rightAlign(lbl(foot, "MICRO", "", FAINT))
	self.statusRight.Size = UDim2.fromOffset(240, 16)
	self.statusRight.Position = UDim2.new(1, -240, 0, 14)
end

local function newScreen(parent: Instance, name: string): Frame
	local f = group(parent, name)
	f.Visible = false
	return f
end

-- ─────────────────────────────────────────────────────────────────────
-- TITLE
-- ─────────────────────────────────────────────────────────────────────
function Menu:_buildTitle(): Frame
	local s = newScreen(self.body, "TITLE")

	--[[
		The title screen has no buttons of its own: the rail IS the menu. It
		holds the pitch (the only place the front end explains the game, so
		it is numbered: four rules, not four features), this week's offer,
		and the TODAY row.

		V8 MENU (2026-10-09), the approved mock:

		  [1 One bank account] [2 Five minutes a day] [3 The news ...] [4 Heat ...]
		  [ THIS WEEK  The Executive Package  ·  All five passes in one.  (R 179) ]
		  [ CAREER ]  [ LOGIN STREAK ]  [ TODAY'S THREE ...................... ]

		The bottom row is `self.titleToday`, filled by UI/MenuRetention. The
		page scrolls only when it has to (a narrow window stacks it).
	]]
	local lines = {
		{ "One bank account", "The party shares it. One of you can sink all four." },
		{ "Five minutes a day", "Quota goes up every day. It does not care how you feel." },
		{ "The news is four seconds early", "Some of it is real. Reading it is the skill." },
		{ "Heat is a choice", "Clean trading generates none. The elevator only dings for one reason." },
	}

	local scroll = scroller(s)
	scroll.Name = "TitleScroll"
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.None
	scroll.ScrollBarThickness = 4
	self.titleScroll = scroll

	local col = group(scroll, "Lines")
	col.Size = UDim2.new(1, -8, 0, 140)
	col.Position = UDim2.fromOffset(2, 2)

	local HEAVY = (Theme.FACE :: any).TONE_X or FACE.CHUNK
	--[[
		HOME POLISH (2026-10-11). The owner: "still a bit chalky ... gaps ...
		not fleshed out". The rule cards had the number on its own row and the
		copy dropped by 20 px whenever a heading wrapped, so no two cards
		shared a baseline. Now the heading sits in a fixed two-line box,
		bottom-aligned onto its description, so a wrapped heading grows
		upward into the space under the number key instead of pushing the
		copy down: every description starts on the same line. The glass is
		near-opaque here: 12 % see-through over the blurred office is what
		read as chalk.
	]]
	local ruleCards = {}
	for i, pair in ipairs(lines) do
		local holder = Instance.new("Frame")
		holder.Name = "L" .. i
		holder.BorderSizePixel = 0
		holder.Parent = col
		local face = Theme.slab(holder, "panel", 16)
		face.BackgroundTransparency = 0.03

		-- the number, in a small key: navy (A / B) or glass (C), never gold
		local tile = Instance.new("Frame")
		tile.Name = "Num"
		tile.BorderSizePixel = 0
		tile.Position = UDim2.fromOffset(16, 16)
		tile.Size = UDim2.fromOffset(34, 36)
		tile.Parent = face
		local tf = Theme.slab(tile, if V8.STYLE == "C" then "panel" else "navy", 10)
		if V8.STYLE == "C" then tf.BackgroundTransparency = 0.82 end
		local n = chunk(tf, 18, tostring(i), if V8.STYLE == "C" then INK else SEL, 0)
		n.FontFace = HEAVY
		n.RichText = false
		n.Size = UDim2.fromScale(1, 1)
		n.TextXAlignment = Enum.TextXAlignment.Center

		local h = chunk(face, 17, pair[1], INK, 0)
		h.Name = "Heading"
		h.FontFace = HEAVY
		h.RichText = false
		h.TextWrapped = true
		h.TextYAlignment = Enum.TextYAlignment.Bottom
		h.Position = UDim2.fromOffset(16, 52)
		h.Size = UDim2.new(1, -32, 0, 42)

		local d = lbl(face, "BODY", pair[2], SOFT)
		d.Name = "Desc"
		LABEL_ROLE[d] = nil
		d.TextSize = 15
		d.TextTransparency = 0
		d.TextTruncate = Enum.TextTruncate.AtEnd
		d.TextYAlignment = Enum.TextYAlignment.Top
		d.Position = UDim2.fromOffset(16, 98)
		d.Size = UDim2.new(1, -32, 1, -110)
		ruleCards[i] = { holder = holder, heading = h, desc = d, tile = tile }
	end

	-- THIS WEEK: the featured offer (Config.MENU_V8.FEATURE_SKU)
	local feature = self:_buildFeature(scroll)

	-- the TODAY row; UI/MenuRetention builds its cards in here
	local today = group(scroll, "TodayRow")
	self.titleToday = today

	table.insert(self._responsive, function(narrow: boolean, contentW: number, bodyH: number)
		-- HOME POLISH (2026-10-11): ONE gutter, 16 px, between every block
		-- on this page, across and down (it was 14 across and 18 / 20 down,
		-- with stray +4s), and the TODAY row grows to the bottom of the rail
		-- instead of stopping 40 px short of the PLAY key.
		local gap = 16
		local rulesH
		-- PHONE (2026-10-11, seen in Studio): stacked 140-tall cards showed
		-- ONE rule per phone screen, the number alone on its row and a blank
		-- band under it. Compact sets them 2 x 2 with the number beside the
		-- heading, so all four rules are on screen at once.
		for _, rc in ipairs(ruleCards) do
			if self.compact then
				rc.tile.Position = UDim2.fromOffset(14, 12)
				rc.tile.Size = UDim2.fromOffset(30, 30)
				rc.heading.TextYAlignment = Enum.TextYAlignment.Center
				rc.heading.Position = UDim2.fromOffset(54, 12)
				rc.heading.Size = UDim2.new(1, -66, 0, 30)
				rc.desc.Position = UDim2.fromOffset(14, 50)
				rc.desc.Size = UDim2.new(1, -28, 1, -58)
				-- PHONE LANDSCAPE (2026-10-11): beside the rail a card is ~290
				-- wide; THE NEWS IS FOUR SECONDS EARLY ran out of it at 17
				rc.heading.TextSize = if self.phoneRail then 15 else 17
			else
				rc.heading.TextSize = 17
				rc.tile.Position = UDim2.fromOffset(16, 16)
				rc.tile.Size = UDim2.fromOffset(34, 36)
				rc.heading.TextYAlignment = Enum.TextYAlignment.Bottom
				rc.heading.Position = UDim2.fromOffset(16, 52)
				rc.heading.Size = UDim2.new(1, -32, 0, 42)
				rc.desc.Position = UDim2.fromOffset(16, 98)
				rc.desc.Size = UDim2.new(1, -32, 1, -110)
			end
		end
		if self.compact then
			local ruleH, g2 = (if self.phoneRail then 100 else 92), 12
			for i, rc in ipairs(ruleCards) do
				local cx, cy = (i - 1) % 2, (i - 1) // 2
				rc.holder.Position = UDim2.new(cx * 0.5, cx * math.floor(g2 / 2), 0, cy * (ruleH + g2))
				rc.holder.Size = UDim2.new(0.5, -math.ceil(g2 / 2), 0, ruleH)
			end
			rulesH = 2 * ruleH + g2
		elseif narrow then
			local ruleH = 140
			for i, rc in ipairs(ruleCards) do
				rc.holder.Position = UDim2.fromOffset(0, (i - 1) * (ruleH + gap))
				rc.holder.Size = UDim2.new(1, 0, 0, ruleH)
			end
			rulesH = 4 * ruleH + 3 * gap
		else
			local ruleH = 162
			for i, rc in ipairs(ruleCards) do
				rc.holder.Position = UDim2.new((i - 1) / 4, math.floor((i - 1) * gap / 4), 0, 0)
				rc.holder.Size = UDim2.new(0.25, -math.ceil(gap * 3 / 4), 0, ruleH)
			end
			rulesH = ruleH
		end
		col.Size = UDim2.new(1, -8, 0, rulesH)
		local y = 2 + rulesH + gap
		local fH = if narrow then 104 else 88
		feature.Position = UDim2.fromOffset(2, y)
		feature.Size = UDim2.new(1, -8, 0, fH)
		if feature.Visible then y += fH + gap end
		local todayH = if narrow then 740 else math.clamp(bodyH - y - 2, 196, 260)
		today.Position = UDim2.fromOffset(2, y)
		today.Size = UDim2.new(1, -8, 0, todayH)
		scroll.CanvasSize = UDim2.fromOffset(0, y + todayH + 8)
	end)

	return s
end

--[[
	V8 MENU: THIS WEEK, the one offer on the title screen. A violet glass
	strip with the owner's sunburst, the offer's name, one line, and the
	Robux price as a navy gloss key. Pressing anywhere opens the shop on
	PASSES (the buying happens there, on its card, as before). Hidden while
	the player already owns it.
]]
function Menu:_buildFeature(parent: Instance): TextButton
	local V8CFG: any = (Config :: any).MENU_V8 or {}
	local b = Instance.new("TextButton")
	b.Name = "Feature"
	b.AutoButtonColor = false
	b.Text = ""
	b.BorderSizePixel = 0
	b.Parent = parent
	Sfx.attach(b)
	local face = Theme.slab(b, Color3.fromRGB(46, 44, 110), 16)
	face.ClipsDescendants = true
	do
		local hi = face:FindFirstChild("SlabHi")
		if hi and hi:IsA("Frame") then hi.BackgroundTransparency = 0.88 end   -- a whisper, not a line
	end
	do
		local g = face:FindFirstChild("SlabFill")
		if g and g:IsA("UIGradient") then
			g.Rotation = 20
			g.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(58, 46, 122)),
				ColorSequenceKeypoint.new(0.6, Color3.fromRGB(34, 48, 94)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(26, 37, 80)),
			})
		end
	end
	Theme.slabPress(b, face)
	-- cut to the banner, with its rounded corners (a square poked out before)
	local _burst = (Theme :: any).textureCrop(face, "SUNBURST", 700, 0.11, 0.5, 0.42, 0.8)

	local eyebrow = chunk(face, 13, spaced(tostring(V8CFG.FEATURE_EYEBROW or "THIS WEEK")), SEL, 0)
	eyebrow.Name = "Eyebrow"
	eyebrow.FontFace = (Theme.FACE :: any).TONE_X or FACE.CHUNK
	eyebrow.RichText = false
	eyebrow.Position = UDim2.fromOffset(22, 12)
	eyebrow.Size = UDim2.new(1, -200, 0, 16)
	eyebrow.ZIndex = 2

	local title = chunk(face, 28, "", INK, 0)
	title.Name = "Title"
	title.FontFace = (Theme.FACE :: any).TONE_X or FACE.CHUNK
	title.RichText = false
	title.TextTruncate = Enum.TextTruncate.AtEnd
	title.Position = UDim2.fromOffset(22, 28)
	title.Size = UDim2.new(1, -200, 0, 32)
	title.ZIndex = 2

	local line = lbl(face, "SMALL", "", SOFT)
	line.Name = "Line"
	LABEL_ROLE[line] = nil
	line.TextSize = 14
	line.TextWrapped = false
	line.TextTruncate = Enum.TextTruncate.AtEnd
	line.Position = UDim2.fromOffset(22, 60)
	line.Size = UDim2.new(1, -200, 0, 18)
	line.ZIndex = 2

	local price = Instance.new("Frame")
	price.Name = "Price"
	price.BorderSizePixel = 0
	price.AnchorPoint = Vector2.new(1, 0.5)
	price.Position = UDim2.new(1, -22, 0.5, 0)
	price.Size = UDim2.fromOffset(112, 46)
	price.ZIndex = 2
	price.Parent = face
	local pFace = Theme.slab(price, "robux", 12)
	local icon = ShopKit.robuxIcon(pFace)
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Position = UDim2.new(0, 16, 0.5, 0)
	icon.Size = UDim2.fromOffset(20, 20)
	local pv = chunk(pFace, 20, "", INK, 0)
	pv.Name = "Value"
	pv.FontFace = (Theme.FACE :: any).TONE_X or FACE.CHUNK
	pv.RichText = false
	pv.Position = UDim2.fromOffset(42, 0)
	pv.Size = UDim2.new(1, -50, 1, 0)

	-- ASSET PACK (2026-10-24): the offer's own icon (Config.ITEM_ART[sku]) at
	-- the left, the words moved over for it; no image = the old card exactly
	local pic = Instance.new("ImageLabel")
	pic.Name = "Pic"
	pic.BackgroundTransparency = 1
	pic.BorderSizePixel = 0
	pic.ScaleType = Enum.ScaleType.Fit
	pic.AnchorPoint = Vector2.new(0, 0.5)
	pic.Position = UDim2.new(0, 14, 0.5, 0)
	pic.Size = UDim2.fromScale(0, 0.74)
	pic.ZIndex = 2
	pic.Visible = false
	pic.Parent = face
	local picAR = Instance.new("UIAspectRatioConstraint")
	picAR.AspectRatio = 1
	picAR.AspectType = Enum.AspectType.ScaleWithParentSize
	picAR.DominantAxis = Enum.DominantAxis.Height
	picAR.Parent = pic

	local titleCap = Instance.new("UITextSizeConstraint")
	titleCap.MaxTextSize = 28
	titleCap.MinTextSize = 18
	titleCap.Parent = title

	self.feature = { button = b, title = title, line = line, price = pv, pic = pic, eyebrow = eyebrow, face = face }
	face:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:_layoutFeaturePic()
	end)
	b.MouseButton1Click:Connect(function()
		self:openShopTab("ROBUX")
	end)
	self:_paintFeature()
	return b
end

function Menu:_paintFeature()
	local f = self.feature
	if not f then return end
	local V8CFG: any = (Config :: any).MENU_V8 or {}
	local sku = tostring(V8CFG.FEATURE_SKU or "")
	local row = Config.robuxBySku and Config.robuxBySku(sku) or nil
	local owned = self.robuxOwned and self.robuxOwned[sku] == true
	local was = f.button.Visible
	f.button.Visible = row ~= nil and not owned
	if was ~= f.button.Visible and self.canvasW then
		self:_relayout(self.canvasW, self.canvasH or 760)   -- the TODAY row moves up or down
	end
	if not row then return end
	f.title.Text = tostring(row.name or row.title or sku)
	local note = tostring(row.note or "")
	f.line.Text = if typeof(row.includes) == "table"
		then ("All %d passes in one. %s"):format(#row.includes, note)
		else (if note ~= "" then note else tostring(row.desc or ""))
	f.price.Text = RobuxPrice.text(row)
	self:_layoutFeaturePic()
end

-- ASSET PACK (2026-10-24): the offer's icon (Config.ITEM_ART[sku]) and the
-- words' left edge beside it. A card under 460 logical px wide (667x375)
-- has no room: the old words-only card. With the icon the title may shrink
-- to 18 to stay whole (844x390 measured: 28 cut it to "The Executive Packa").
function Menu:_layoutFeaturePic()
	local f = self.feature
	if not f or not f.pic then return end
	local V8CFG: any = (Config :: any).MENU_V8 or {}
	local img = ((Config :: any).ITEM_ART or {})[tostring(V8CFG.FEATURE_SKU or "")]
	local s = 1
	local cur: Instance? = f.face
	while cur do
		for _, ch in ipairs(cur:GetChildren()) do
			if ch:IsA("UIScale") then s *= ch.Scale end
		end
		cur = cur.Parent
	end
	local logicalW = f.face.AbsoluteSize.X / math.max(s, 0.05)
	local hasPic = typeof(img) == "string" and img ~= "" and logicalW >= 460
	f.pic.Visible = hasPic
	if hasPic then f.pic.Image = img end
	f.title.TextScaled = hasPic
	if not hasPic then f.title.TextSize = 28 end
	local x = if hasPic then 100 else 22
	local cut = if hasPic then -256 else -200
	for _, l in ipairs({ f.eyebrow, f.title, f.line }) do
		if l then
			l.Position = UDim2.fromOffset(x, l.Position.Y.Offset)
			l.Size = UDim2.new(1, cut, 0, l.Size.Y.Offset)
		end
	end
end

-- Open the shop on one of its tabs ("ROBUX" = PASSES, "WEAR", "DESK", ...).
function Menu:openShopTab(tab: string)
	self.shopTabB = tab
	self.shopSub = nil
	if self.shopSetTab then self.shopSetTab(tab) end
	if self._buildShopSubs then self:_buildShopSubs() end
	self.wardrobeView = false
	self:_fire("goShop")
end

-- ─────────────────────────────────────────────────────────────────────
-- PLAY
-- ─────────────────────────────────────────────────────────────────────
function Menu:_buildPlay(): Frame
	local s = newScreen(self.body, "PLAY")

	local col = group(s, "Col")
	col.Size = UDim2.new(0.42, -14, 1, 0)
	stack(col, 8)

	local function big(variant: string, text: string, action: string, order: number)
		local b = btn(col, variant, text)
		b.Size = UDim2.new(1, 0, 0, 46)
		b.LayoutOrder = order
		b.MouseButton1Click:Connect(function() self:_fire(action) end)
		return b
	end

	big("primary", "QUICK MATCH", "quickMatch", 1)
	big("gold", "CREATE PRIVATE LOBBY", "createPrivate", 2)
	big("gold", "CREATE PUBLIC LOBBY", "createPublic", 3)
	big("ghost", "BROWSE PUBLIC LOBBIES", "goBrowse", 4)

	-- join by code
	local joinBox = card(col, "JoinByCode")
	joinBox.Size = UDim2.new(1, 0, 0, 92)
	joinBox.LayoutOrder = 5
	padding(joinBox, 12)

	local jl = lbl(joinBox, "MICRO", track("JOIN BY CODE"), FAINT)
	jl.Size = UDim2.new(1, 0, 0, 13)

	local entry = Instance.new("TextBox")
	entry.Name = "Code"
	entry.BackgroundColor3 = FIELD
	entry.BorderSizePixel = 0
	entry.FontFace = FACE.NUMB
	entry.TextSize = 22
	entry.PlaceholderText = string.rep("-", Config.PARTY.CODE_LENGTH)
	entry.PlaceholderColor3 = LINE
	entry.Text = ""
	entry.TextColor3 = INK
	entry.TextWrapped = false
	entry.ClearTextOnFocus = false
	entry.Size = UDim2.new(1, -112, 0, 40)
	entry.Position = UDim2.fromOffset(0, 20)
	corner(entry, 6)
	stroke(entry, EDGE, 1, 0.3)
	entry.Parent = joinBox
	self.codeEntry = entry

	-- Uppercase as you type and reject anything outside the alphabet, which
	-- deliberately has no I, O, 0 or 1 (Config.PARTY) — so a player copying a
	-- code off a friend's screen is corrected here instead of being told
	-- "no such lobby" ten seconds later.
	entry:GetPropertyChangedSignal("Text"):Connect(function()
		local raw = entry.Text:upper()
		local clean = {}
		for i = 1, #raw do
			local ch = raw:sub(i, i)
			if Config.PARTY.CODE_ALPHABET:find(ch, 1, true) then
				table.insert(clean, ch)
			end
			if #clean >= Config.PARTY.CODE_LENGTH then break end
		end
		local out = table.concat(clean)
		if out ~= entry.Text then entry.Text = out end
	end)

	local joinBtn = btn(joinBox, "gold", "JOIN")
	joinBtn.Size = UDim2.fromOffset(104, 40)
	joinBtn.Position = UDim2.new(1, -104, 0, 20)
	local function submit()
		local code = entry.Text
		if #code ~= Config.PARTY.CODE_LENGTH then
			self:setStatus(("Codes are %d characters"):format(Config.PARTY.CODE_LENGTH), "warn")
			return
		end
		self:_fire("joinByCode", code)
	end
	joinBtn.MouseButton1Click:Connect(submit)
	entry.FocusLost:Connect(function(enter) if enter then submit() end end)

	-- difficulty chosen here applies to SOLO and to lobbies you create
	local side = group(s, "Side")
	side.Size = UDim2.new(0.58, -14, 1, 0)
	side.Position = UDim2.new(0.42, 14, 0, 0)

	local h = lbl(side, "H2", track("DIFFICULTY"), INK)
	h.Size = UDim2.new(1, 0, 0, 18)

	local note = lbl(side, "BODY",
		"Applies to lobbies you create and to solo runs. In a lobby, only the host changes it.",
		DIM)
	note.Size = UDim2.new(1, 0, 0, 36)
	note.Position = UDim2.fromOffset(0, 24)

	local holder = group(side, "Picker")
	holder.Size = UDim2.new(1, 0, 0, 92)
	holder.Position = UDim2.fromOffset(0, 66)
	self.playDifficulty = difficultyPicker(holder, function(id)
		self:_setPendingDifficulty(id, "play")
	end)

	-- Two columns at 1600 logical, stacked below 1000 where 42% of the content
	-- column is about 170 pixels and nothing fits in it.
	table.insert(self._responsive, function(narrow: boolean, bodyW: number)
		-- PHONE LANDSCAPE (2026-10-11): stacked, DIFFICULTY fell under the
		-- footer; beside the phone rail the desktop's two columns fit (the
		-- buttons and JOIN BY CODE are 308 tall), the picker 2 x 2.
		self.playDifficulty.setGrid(self.phoneRail == true)
		holder.Size = UDim2.new(1, 0, 0, self.playDifficulty.height())
		-- PHONE EDGES (2026-10-12, seen): at the bigger phone scale the blurb
		-- wraps to three lines and ran under the picker
		note.Size = UDim2.new(1, 0, 0, if self.phoneRail then 54 else 36)
		holder.Position = UDim2.fromOffset(0, if self.phoneRail then 84 else 66)
		-- MENU FIXES (2026-10-12): on a phone the code box and JOIN were 40
		-- logical, 37-40 real px at the 0.92-1.0 phone scale, under the 44 a
		-- thumb needs. 52 is >= 47 real at the floor; the gap under the label
		-- gives up 4 so the card stays 92 and the column 308.
		local joinY, joinH = 20, 40
		if self.compact then joinY, joinH = 16, 52 end
		entry.Size = UDim2.new(1, -112, 0, joinH)
		entry.Position = UDim2.fromOffset(0, joinY)
		joinBtn.Size = UDim2.fromOffset(104, joinH)
		joinBtn.Position = UDim2.new(1, -104, 0, joinY)
		if narrow and not self.phoneRail then
			col.Size = UDim2.new(1, 0, 0, 330)
			col.Position = UDim2.fromOffset(0, 0)
			side.Size = UDim2.new(1, 0, 1, -346)
			side.Position = UDim2.fromOffset(0, 346)
		else
			-- PHONE LANDSCAPE (2026-10-11): under ~560 (a 667 phone) the code
			-- box was 88 wide; the buttons' column takes half
			local cf = if self.phoneRail and bodyW < 560 then 0.48 else 0.42
			col.Size = UDim2.new(cf, -14, 1, 0)
			col.Position = UDim2.fromOffset(0, 0)
			side.Size = UDim2.new(1 - cf, -14, 1, 0)
			side.Position = UDim2.new(cf, 14, 0, 0)
		end
	end)

	return s
end

-- Keep the two pickers and the value they both stand for in step, and tell
-- the controller once. `source` says which picker to leave alone, so setting
-- one does not bounce back off the other.
function Menu:_setPendingDifficulty(id: string, source: string?)
	self.pendingDiff = id
	self:_paintPlayKey() -- V8: PLAY says which difficulty it will start
	if source ~= "play" and self.playDifficulty then self.playDifficulty.set(id) end
	if source ~= "solo" and self.soloDifficulty then self.soloDifficulty.set(id) end
	self:_fire("setPendingDifficulty", id)
end

-- ─────────────────────────────────────────────────────────────────────
-- SOLO
-- ─────────────────────────────────────────────────────────────────────
--[[
	Solo is a lobby with one seat in it.

	It gets the same setup step a party does — difficulty, and the same blurb
	explaining what it costs you — and then it skips straight to the run
	instead of waiting for anyone. The server side already does exactly this:
	`Party.luau:902` reserves a private server for a party of one and
	teleports. All that was missing was somewhere to make the choice.
]]
function Menu:_buildSolo(): Frame
	local s = newScreen(self.body, "SOLO")

	local col = group(s, "Col")
	col.Size = UDim2.new(0.52, -14, 1, 0)

	local h = lbl(col, "H2", track("DIFFICULTY"), INK)
	h.Size = UDim2.new(1, 0, 0, 18)

	local note = lbl(col, "BODY",
		"The same dial a lobby uses. It sets the quota, how hard the charts lie to you, and how fast Heat builds.",
		DIM)
	note.Size = UDim2.new(1, 0, 0, 40)
	note.Position = UDim2.fromOffset(0, 24)

	local holder = group(col, "Picker")
	holder.Size = UDim2.new(1, 0, 0, 92)
	holder.Position = UDim2.fromOffset(0, 70)
	self.soloDifficulty = difficultyPicker(holder, function(id)
		self:_setPendingDifficulty(id, "solo")
	end)

	local side = group(s, "Side")
	side.Size = UDim2.new(0.48, -14, 1, 0)
	side.Position = UDim2.new(0.52, 14, 0, 0)

	local card_ = card(side, "Terms")
	card_.Size = UDim2.new(1, 0, 0, 168)
	padding(card_, 14)

	local ch = lbl(card_, "MICRO", track("WHAT SOLO CHANGES"), FAINT)
	ch.Size = UDim2.new(1, 0, 0, 13)

	local terms = {
		{ "THE BANK IS YOURS ALONE", "Nobody else can spend it. Nobody else can save you." },
		{ "THE QUOTA DOES NOT SCALE DOWN", "It is the same number four traders would face." },
		{ "NO WAITING", "The floor is reserved the moment you press start." },
	}
	local termRows = {}
	for i, t in ipairs(terms) do
		local y = 22 + (i - 1) * 44
		local n = lbl(card_, "NUM", ("%02d"):format(i), SEL)   -- V8: light blue, not gold
		n.Size = UDim2.fromOffset(28, 16)
		n.Position = UDim2.fromOffset(0, y + 2)

		local th = lbl(card_, "MICRO", track(t[1]), INK)
		th.Size = UDim2.new(1, -34, 0, 14)
		th.Position = UDim2.fromOffset(34, y)

		local td = lbl(card_, "SMALL", t[2], DIM)
		td.Size = UDim2.new(1, -34, 0, 22)
		td.Position = UDim2.fromOffset(34, y + 16)
		termRows[i] = { n = n, th = th, td = td }
	end

	local go = btn(side, "primary", "START SOLO RUN")
	go.AnchorPoint = Vector2.new(0, 1)
	go.Size = UDim2.new(1, 0, 0, 50)
	go.Position = UDim2.new(0, 0, 1, 0)
	go.MouseButton1Click:Connect(function()
		self:_fire("solo")
	end)

	table.insert(self._responsive, function(narrow: boolean)
		-- PHONE (2026-10-11, seen): the note runs to three lines in the
		-- compact column and ran into the picker
		note.Size = UDim2.new(1, 0, 0, if self.compact then 56 else 40)
		holder.Position = UDim2.fromOffset(0, if self.compact then 84 else 70)
		-- PHONE LANDSCAPE (2026-10-11): the rail takes ~190 of the width, so
		-- the picker goes 2 x 2 in its column
		self.soloDifficulty.setGrid(self.phoneRail == true)
		holder.Size = UDim2.new(1, 0, 0, self.soloDifficulty.height())
		-- ... and a term's second line gets its own row (it wrapped into the
		-- next term's heading in the narrower card)
		local step = if self.phoneRail then 56 else 44
		for i, r in ipairs(termRows) do
			local y = 22 + (i - 1) * step
			r.n.Position = UDim2.fromOffset(0, y + 2)
			r.th.Position = UDim2.fromOffset(34, y)
			r.td.Position = UDim2.fromOffset(34, y + 16)
			r.td.Size = UDim2.new(1, -34, 0, if self.phoneRail then 36 else 22)
		end
		card_.Size = UDim2.new(1, 0, 0, if self.phoneRail then 204 else 168)
		-- PHONE (2026-10-11, seen): stacked, START SOLO RUN fell under the
		-- footer of a 390-tall phone. A phone is wide enough for the two
		-- columns side by side, and that fits its height.
		if narrow and not self.compact then
			col.Size = UDim2.new(1, 0, 0, 176)
			col.Position = UDim2.fromOffset(0, 0)
			side.Size = UDim2.new(1, 0, 1, -190)
			side.Position = UDim2.fromOffset(0, 190)
		elseif self.compact then
			-- the terms' second lines wrapped into the next term at 48 %
			col.Size = UDim2.new(0.46, -14, 1, 0)
			col.Position = UDim2.fromOffset(0, 0)
			side.Size = UDim2.new(0.54, -14, 1, 0)
			side.Position = UDim2.new(0.46, 14, 0, 0)
		else
			col.Size = UDim2.new(0.52, -14, 1, 0)
			col.Position = UDim2.fromOffset(0, 0)
			side.Size = UDim2.new(0.48, -14, 1, 0)
			side.Position = UDim2.new(0.52, 14, 0, 0)
		end
	end)

	return s
end

-- ─────────────────────────────────────────────────────────────────────
-- BROWSE
-- ─────────────────────────────────────────────────────────────────────
function Menu:_buildBrowse(): Frame
	local s = newScreen(self.body, "BROWSE")

	local head = group(s, "Head")
	head.Size = UDim2.new(1, 0, 0, 26)

	local c1 = lbl(head, "MICRO", track("HOST"), FAINT)
	c1.Size = UDim2.new(0.34, 0, 1, 0)
	local c2 = lbl(head, "MICRO", track("DIFFICULTY"), FAINT)
	c2.Size = UDim2.new(0.26, 0, 1, 0)
	c2.Position = UDim2.fromScale(0.34, 0)
	local c3 = lbl(head, "MICRO", track("SEATS"), FAINT)
	c3.Size = UDim2.new(0.14, 0, 1, 0)
	c3.Position = UDim2.fromScale(0.60, 0)

	local refresh = btn(head, "ghost", "REFRESH")
	refresh.AnchorPoint = Vector2.new(1, 0)
	refresh.Size = UDim2.fromOffset(112, 26)
	refresh.Position = UDim2.new(1, 0, 0, 0)
	refresh.MouseButton1Click:Connect(function() self:_fire("refreshBrowse") end)

	local list = group(s, "List")
	list.Size = UDim2.new(1, 0, 1, -36)
	list.Position = UDim2.fromOffset(0, 36)

	self.browseScroll = scroller(list)
	stack(self.browseScroll, 6)

	self.browseEmpty = group(list, "Empty")
	self.browseEmpty.Size = UDim2.fromScale(1, 1)
	self.browseEmpty.Visible = false

	local e1 = lbl(self.browseEmpty, "H2", track("NO PUBLIC LOBBIES ARE OPEN"), DIM)
	e1.Size = UDim2.new(1, 0, 0, 20)
	e1.Position = UDim2.new(0, 0, 0.5, -34)
	e1.TextXAlignment = Enum.TextXAlignment.Center

	local e2 = lbl(self.browseEmpty, "BODY",
		"Open one yourself and it appears here for everyone else. Or press QUICK MATCH, which does exactly that when there is nothing to join.",
		FAINT)
	e2.Size = UDim2.new(0.7, 0, 0, 44)
	e2.Position = UDim2.new(0.15, 0, 0.5, -6)
	e2.TextXAlignment = Enum.TextXAlignment.Center

	return s
end

function Menu:setBrowse(rows: any)
	for _, child in ipairs(self.browseScroll:GetChildren()) do
		if child:IsA("GuiObject") then child:Destroy() end
	end

	local n = (typeof(rows) == "table") and #rows or 0
	self.browseEmpty.Visible = (n == 0)
	self.browseScroll.Visible = (n > 0)
	if n == 0 then return end

	for i, row in ipairs(rows) do
		local f = card(self.browseScroll, "Row" .. i)
		f.Size = UDim2.new(1, -8, 0, ROW_H)
		f.LayoutOrder = i
		padding(f, 10)

		-- display name where the record carries one; older lobbies and any
		-- record written before `display` existed fall back to the username
		local host = lbl(f, "H2", tostring(row.hostDisplay or row.hostName or "?"), INK)
		host.Size = UDim2.new(0.34, 0, 1, 0)

		local text = tostring(row.difficulty or "")
		for _, d in ipairs(Config.DIFFICULTIES) do
			if d.id == row.difficulty then text = d.label break end
		end
		local diff = lbl(f, "MICRO", track(text), DIM)
		diff.Size = UDim2.new(0.26, 0, 1, 0)
		diff.Position = UDim2.fromScale(0.34, 0)

		-- seats is a changing number, so it is monospace like everything else
		local seats = lbl(f, "NUM",
			("%d/%d"):format(tonumber(row.count) or 0, tonumber(row.max) or Config.MAX_PLAYERS),
			ACCENT)
		seats.Size = UDim2.new(0.14, 0, 1, 0)
		seats.Position = UDim2.fromScale(0.60, 0)

		local join = btn(f, "gold", "JOIN")
		join.AnchorPoint = Vector2.new(1, 0.5)
		join.Size = UDim2.fromOffset(96, 30)
		join.Position = UDim2.new(1, 0, 0.5, 0)
		local code = tostring(row.code)
		join.MouseButton1Click:Connect(function()
			self:_fire("joinByCode", code)
		end)
	end
end

-- ─────────────────────────────────────────────────────────────────────
-- LOBBY
-- ─────────────────────────────────────────────────────────────────────
function Menu:_buildLobby(): Frame
	local s = newScreen(self.body, "LOBBY")

	-- PHONE LANDSCAPE (2026-10-11): the page sits in a scroller. On desktop
	-- the page is exactly the body (nothing scrolls, nothing moved); on a
	-- phone it keeps the two desktop columns at a height they fit in and the
	-- player scrolls, where the stacked version ran LEAVE LOBBY into READY.
	local lobbyScroll = scroller(s)
	lobbyScroll.Name = "LobbyScroll"
	lobbyScroll.AutomaticCanvasSize = Enum.AutomaticSize.None
	local page = group(lobbyScroll, "Page")

	-- left: the code, big, and the member list
	local col = group(page, "Col")
	col.Size = UDim2.new(0.42, -14, 1, 0)

	local codePanel = card(col, "Code")
	codePanel.Size = UDim2.new(1, 0, 0, 122)
	padding(codePanel, 12)

	local cl = lbl(codePanel, "MICRO", track("LOBBY CODE"), FAINT)
	cl.Size = UDim2.new(1, 0, 0, 13)

	-- A TextBox rather than a label: it is not editable, but it can be selected
	-- and copied, which is the whole reason the code exists. Luckiest Guy at
	-- display size, because this is the one string a player reads aloud to a
	-- friend and it should be impossible to misread.
	local codeBox = Instance.new("TextBox")
	codeBox.Name = "CodeValue"
	codeBox.BackgroundTransparency = 1
	codeBox.BorderSizePixel = 0
	codeBox.FontFace = FACE.NUMB   -- OCT6 TONE
	codeBox.TextSize = TYPE.CODE.wide
	codeBox.Text = "------"
	codeBox.TextColor3 = INK
	codeBox.TextWrapped = false
	codeBox.TextXAlignment = Enum.TextXAlignment.Left
	codeBox.TextEditable = false
	codeBox.ClearTextOnFocus = false
	codeBox.Size = UDim2.new(1, 0, 0, 52)
	codeBox.Position = UDim2.fromOffset(0, 20)
	codeBox.Parent = codePanel
	LABEL_ROLE[codeBox] = "CODE"
	self.lobbyCode = codeBox

	self.lobbyVis = lbl(codePanel, "SMALL", "", FAINT)
	self.lobbyVis.Size = UDim2.new(1, 0, 0, 28)
	self.lobbyVis.Position = UDim2.fromOffset(0, 74)

	local memberHead = lbl(col, "MICRO", track("TRADERS"), FAINT)
	memberHead.Size = UDim2.new(1, 0, 0, 14)
	memberHead.Position = UDim2.fromOffset(0, 134)

	local members = group(col, "Members")
	members.Size = UDim2.new(1, 0, 1, -212)
	members.Position = UDim2.fromOffset(0, 154)
	self.memberList = members
	stack(members, 6)

	self.lobbyLeave = btn(col, "danger", "LEAVE LOBBY")
	self.lobbyLeave.AnchorPoint = Vector2.new(0, 1)
	self.lobbyLeave.Size = UDim2.new(1, 0, 0, 42)
	self.lobbyLeave.Position = UDim2.new(0, 0, 1, 0)
	self.lobbyLeave.MouseButton1Click:Connect(function() self:_fire("leave") end)
	InputHints.hitPad(self.lobbyLeave, function() self:_fire("leave") end) -- PHONE LANDSCAPE (2026-10-11)

	-- right: difficulty, ready, start
	local side = group(page, "Side")
	side.Size = UDim2.new(0.58, -14, 1, 0)
	side.Position = UDim2.new(0.42, 14, 0, 0)

	local dh = lbl(side, "H2", track("DIFFICULTY"), INK)
	dh.Size = UDim2.new(1, 0, 0, 18)

	local holder = group(side, "Picker")
	holder.Size = UDim2.new(1, 0, 0, 92)
	holder.Position = UDim2.fromOffset(0, 26)
	self.lobbyDifficulty = difficultyPicker(holder, function(id)
		self:_fire("difficulty", id)
	end)

	self.lobbyHostNote = lbl(side, "BODY", "", DIM)
	self.lobbyHostNote.Size = UDim2.new(1, 0, 0, 36)
	self.lobbyHostNote.Position = UDim2.fromOffset(0, 126)

	--[[
		Actions bottom-right, per DESIGN_SYSTEM §4, with a full gutter between
		READY and START so a ready-up never lands on a launch.

		Two buttons rather than one that recolours: `btn` captures its variant's
		fill at construction and tweens back to it on mouse-leave, so a
		green/grey toggle written onto one button reverts the first time the
		pointer crosses it. Swapping visibility keeps each button's hover
		behaviour honest.
	]]
	--[[
		READY CLARITY (2026-10-11). The owner read "NOT READY" (the old toggle,
		which named the ACTION) as her status while the list said READY. Now
		each key says both: not ready, a green READY UP (the action is the only
		thing to say); ready, a navy key that states it, then how to undo it.
		Both read `youReady` from the same pushed lobby as the trader list, so
		the two cannot disagree (setLobby).
	]]
	self.readyOn = btn(side, "primary", "READY UP")
	self.readyOn.AnchorPoint = Vector2.new(0, 1)
	self.readyOn.Size = UDim2.new(1, 0, 0, 44)
	self.readyOn.Position = UDim2.new(0, 0, 1, -62)
	self.readyOn.MouseButton1Click:Connect(function()
		self:_fire("setReady", true)
	end)
	InputHints.hitPad(self.readyOn, function() self:_fire("setReady", true) end) -- PHONE LANDSCAPE (2026-10-11)

	self.readyOff = btn(side, "gold", "READY ✓  ·  TAP TO UNREADY")
	self.readyOff.AnchorPoint = Vector2.new(0, 1)
	self.readyOff.Size = UDim2.new(1, 0, 0, 44)
	self.readyOff.Position = UDim2.new(0, 0, 1, -62)
	self.readyOff.Visible = false
	self.readyOff.MouseButton1Click:Connect(function()
		self:_fire("setReady", false)
	end)
	InputHints.hitPad(self.readyOff, function() self:_fire("setReady", false) end) -- PHONE LANDSCAPE (2026-10-11)

	self.startBtn = btn(side, "primary", "START RUN")
	self.startBtn.AnchorPoint = Vector2.new(0, 1)
	self.startBtn.Size = UDim2.new(1, 0, 0, 48)
	self.startBtn.Position = UDim2.new(0, 0, 1, 0)
	self.startBtn.MouseButton1Click:Connect(function()
		if not self.startBtn.Active then return end
		self:_fire("start")
	end)

	self.lobbyGate = rightAlign(lbl(side, "MICRO", "", FAINT))
	self.lobbyGate.AnchorPoint = Vector2.new(0, 1)
	self.lobbyGate.Size = UDim2.new(1, 0, 0, 14)
	self.lobbyGate.Position = UDim2.new(0, 0, 1, -114)

	table.insert(self._responsive, function(narrow: boolean, bodyW: number, bodyH: number)
		-- PHONE LANDSCAPE (2026-10-11): see LobbyScroll. 332 is the phone
		-- columns' own height: the code panel 106, TRADERS, four 34-tall
		-- seats, LEAVE 40 on the left; the 2 x 2 picker, the host note,
		-- READY / START on the right. A 390-tall phone body is ~329, so READY
		-- and START are on screen without scrolling.
		local phone = self.compact == true
		-- PHONE EDGES (2026-10-12, seen): at the bigger phone scale the body
		-- is ~308 tall and LEAVE / START fell off the bottom; a tight page
		-- (30-tall seats, a 98 code panel) is 308 and fits
		local tight = phone and bodyH < 332
		self.lobbyRowH = if tight then 30 elseif phone then 34 else 42
		self:_paintLobbyVis()
		local pageH = if phone then math.max(bodyH, if tight then 306 else 332) else bodyH
		page.Size = UDim2.new(1, if pageH > bodyH then -8 else 0, 0, pageH)
		lobbyScroll.CanvasSize = UDim2.fromOffset(0, pageH)
		lobbyScroll.ScrollingEnabled = pageH > bodyH
		self.lobbyDifficulty.setGrid(false)
		holder.Size = UDim2.new(1, 0, 0, 92)
		self.lobbyHostNote.Position = UDim2.fromOffset(0, 126)
		codePanel.Size = UDim2.new(1, 0, 0, if tight then 98 elseif phone then 106 else 122)
		codeBox.Size = UDim2.new(1, 0, 0, if tight then 38 elseif phone then 40 else 52)
		self.lobbyVis.Position = UDim2.fromOffset(0, if tight then 60 elseif phone then 58 else 74)
		self.lobbyVis.Size = UDim2.new(1, 0, 0, if tight then 18 elseif phone then 24 else 28)
		-- the gate line sits just over START on a tight page (it ran into
		-- the two-line host note at -114)
		self.lobbyGate.Position = UDim2.new(0, 0, 1, if tight then -66 else -114)
		local headY = if tight then 104 elseif phone then 114 else 134
		memberHead.Position = UDim2.fromOffset(0, headY)
		members.Position = UDim2.fromOffset(0, headY + 20)
		self.lobbyLeave.Size = UDim2.new(1, 0, 0, if phone then 40 else 42)
		if phone then
			-- the desktop's two columns; under ~560 the code and INVITE need
			-- half the width
			local cf = if bodyW < 560 then 0.5 else 0.44
			col.Size = UDim2.new(cf, -10, 1, 0)
			col.Position = UDim2.fromOffset(0, 0)
			side.Size = UDim2.new(1 - cf, -10, 1, 0)
			side.Position = UDim2.new(cf, 10, 0, 0)
			members.Size = UDim2.new(1, 0, 1, -(headY + 20 + 48))
			self.lobbyLeave.AnchorPoint = Vector2.new(0, 1)
			self.lobbyLeave.Position = UDim2.new(0, 0, 1, 0)
			codeBox.TextSize = TYPE.CODE.narrow
			-- the picker 2 x 2 (as on SOLO), the host note under it
			self.lobbyDifficulty.setGrid(self.phoneRail == true)
			holder.Size = UDim2.new(1, 0, 0, self.lobbyDifficulty.height())
			self.lobbyHostNote.Position = UDim2.fromOffset(0, 26 + self.lobbyDifficulty.height() + 8)
		elseif narrow then
			codeBox.TextSize = roleSize("CODE")
			col.Size = UDim2.new(1, 0, 0, 340)
			col.Position = UDim2.fromOffset(0, 0)
			side.Size = UDim2.new(1, 0, 1, -356)
			side.Position = UDim2.fromOffset(0, 356)
			members.Size = UDim2.new(1, 0, 0, 148)
			self.lobbyLeave.AnchorPoint = Vector2.new(0, 0)
			self.lobbyLeave.Position = UDim2.fromOffset(0, 306)
		else
			codeBox.TextSize = roleSize("CODE")
			col.Size = UDim2.new(0.42, -14, 1, 0)
			col.Position = UDim2.fromOffset(0, 0)
			side.Size = UDim2.new(0.58, -14, 1, 0)
			side.Position = UDim2.new(0.42, 14, 0, 0)
			members.Size = UDim2.new(1, 0, 1, -212)
			self.lobbyLeave.AnchorPoint = Vector2.new(0, 1)
			self.lobbyLeave.Position = UDim2.new(0, 0, 1, 0)
		end
	end)

	return s
end

-- PHONE LANDSCAPE (2026-10-11): one line on a phone (the code panel is
-- 106); repainted by the lobby's responsive hook when the canvas changes
function Menu:_paintLobbyVis()
	local L = self.lobby
	if not L or not self.lobbyVis then return end
	self.lobbyVis.Text = (L.public and "PUBLIC: anyone can find this" or "PRIVATE: the code is the only way in")
		.. (if self.compact then "" else "  ·  select the code to copy it")
end

function Menu:setLobby(view: any)
	-- The server re-pushes the lobby every POLL_INTERVAL, so this runs about
	-- once a second for as long as you are in one. Remember whether we already
	-- had a lobby: without that, a player who opens the SHOP while waiting for
	-- their friends is dragged back to the lobby screen a second later, every
	-- second, forever.
	local wasInLobby = self.lobby ~= nil
	self.lobby = view and view.lobby or nil
	if not self.lobby then
		if self.screen == "LOBBY" then self:show("PLAY") end -- START SCREEN (2026-10-12): out of a lobby, back to PLAY, not Home
		self:_paintPlayKey() -- LOBBY ROUTING (2026-10-11): back to PLAY
		return
	end
	local L = self.lobby
	self.you = tonumber(view.you) or self.you
	local isHost = view.youAreHost == true

	self.lobbyCode.Text = tostring(L.code)
	self:_paintLobbyVis()

	self.lobbyDifficulty.set(tostring(L.difficulty))
	self.lobbyDifficulty.setInteractive(isHost)
	self.lobbyHostNote.Text = isHost
		and "You are the host. You set the difficulty and you press START."
		or ("Host: " .. tostring(L.hostDisplay or L.hostName) .. ". Only the host changes the difficulty.")

	-- member rows
	for _, child in ipairs(self.memberList:GetChildren()) do
		if child:IsA("GuiObject") then child:Destroy() end
	end

	local readyCount = 0
	local youReady = false
	for i, m in ipairs(L.members) do
		if m.ready then readyCount += 1 end
		if m.userId == self.you then youReady = m.ready end

		local f = card(self.memberList, "M" .. i)
		f.Size = UDim2.new(1, -8, 0, self.lobbyRowH or 42) -- PHONE LANDSCAPE (2026-10-11): 34 on a phone
		f.LayoutOrder = i
		local pd = padding(f, 10)
		if (self.lobbyRowH or 42) < 40 then
			pd.PaddingTop = UDim.new(0, 4)
			pd.PaddingBottom = UDim.new(0, 4)
		end

		local name = lbl(f, "H2", tostring(m.display or m.name), INK)
		name.Size = UDim2.new(1, -120, 1, 0)

		if m.userId == L.hostUserId then
			local tag = rightAlign(lbl(f, "MICRO", track("HOST"), SEL))
			tag.Size = UDim2.fromOffset(52, 14)
			tag.Position = UDim2.new(1, -118, 0.5, -7)
		end

		local state = rightAlign(lbl(f, "MICRO",
			track(m.ready and "READY" or "WAITING"),
			m.ready and UP or FAINT))
		state.Size = UDim2.fromOffset(72, 14)
		state.Position = UDim2.new(1, -70, 0.5, -7)
	end

	-- empty seats, drawn so the party size is legible at a glance
	local max = tonumber(L.max) or Config.MAX_PLAYERS
	for i = #L.members + 1, max do
		local f = group(self.memberList, "E" .. i)
		f.Size = UDim2.new(1, -8, 0, self.lobbyRowH or 42)
		f.LayoutOrder = i

		-- A dashed-looking empty slot: no fill, a quiet edge, quiet type. A
		-- filled card here would read as another player.
		local box = Instance.new("Frame")
		box.Name = "Box"
		box.BackgroundTransparency = 1
		box.BorderSizePixel = 0
		box.Size = UDim2.fromScale(1, 1)
		corner(box, 10)
		stroke(box, LINE, 1, 0.45)
		box.Parent = f
		local bp = padding(box, 10)
		if (self.lobbyRowH or 42) < 40 then
			-- PHONE EDGES (2026-10-12, audited): a 30-tall seat left the
			-- caption a 9 px box under 10 px padding
			bp.PaddingTop = UDim.new(0, 4)
			bp.PaddingBottom = UDim.new(0, 4)
		end

		local t = lbl(box, "MICRO", track("EMPTY DESK"), LINE)
		t.Size = UDim2.new(1, 0, 1, 0)
	end

	-- The host is implicitly ready (Party.luau enforces the same thing), so the
	-- toggle would be a control that does nothing.
	self.readyOn.Visible = (not isHost) and (not youReady)
	self.readyOff.Visible = (not isHost) and youReady

	local everyone = (readyCount == #L.members)
	self.startBtn.Visible = isHost
	setEnabled(self.startBtn, isHost and everyone)

	if not isHost then
		-- READY CLARITY (2026-10-11): your own state in words, beside the count
		self.lobbyGate.Text = ("%s  ·  %d of %d ready"):format(
			if youReady then "You are ready" else "You are not ready yet", readyCount, #L.members)
	elseif everyone then
		self.lobbyGate.Text = ("%d ready. The opening bell is yours."):format(#L.members)
	else
		self.lobbyGate.Text = ("%d of %d ready"):format(readyCount, #L.members)
	end

	-- Jump to the lobby only on the way IN. After that the player steers.
	if not wasInLobby and self.screen ~= "LOBBY" then
		self:show("LOBBY")
	end
	if self.screen == "LOBBY" then
		self.headSub.Text = ("%d/%d · %s"):format(#L.members, max, L.public and "PUBLIC" or "PRIVATE")
	end
	self:_paintPlayKey() -- LOBBY ROUTING (2026-10-11): LOBBY · RETURN n/max
end

-- ─────────────────────────────────────────────────────────────────────
-- SHOP  (cosmetics, persistent Cash, DESIGN.md §10a rule 3)
--
-- Rebuilt 2026-09-27 onto `UI/ShopKit`, in the card format taken from
-- `reference/shop_format/`. The old screen was one flat UIGridLayout of eight
-- identical cards; the catalogue is now thirty items across eight slots plus a
-- Robux tier plus codes, and a flat grid of thirty is not a page, it is a
-- list.
--
-- STRUCTURE — banner, then one section per slot, then codes:
--
--   ┌ banner ──────────────────── THE SHOP · YOUR CASH $x ┐
--   ├ GAMEPASSES ────────────── Robux. Never the market.  ┤   (if live)
--   │  pass cards, bundle card                            │
--   ├ IN YOUR HAND ────────────────── one at a time       ┤
--   │  cards                                              │
--   ├ ... one section per slot in Config.COSMETIC_SLOTS   ┤
--   ├ CODES ──────────────────────────────────────────────┤
--   └─────────────────────────────────────────────────────┘
--
-- Sections come from `Config.COSMETIC_SLOTS`, never from a list of kinds
-- written down here: adding an item with a new slot must not require editing
-- this file, and an item whose slot is not in the table lands in OTHER rather
-- than vanishing.
-- ─────────────────────────────────────────────────────────────────────

-- One line per slot explaining what the slot costs you. This is the whole
-- legend for the page — there is no key anywhere else, because a key is what
-- you add when the labels failed.
local SLOT_SUB = {
	tool      = "One in your hand at a time",
	outfit    = "One suit at a time",
	accessory = "One at a time",
	flair     = "Over your head, with your name", -- OCT6 F5: Wardrobe floats it over the head
	desk      = "One centrepiece",
	shelf     = "One, behind you, at head height",
	floor     = "One, standing beside your desk",
	stunt     = "One a day. Pick tonight, fire tomorrow",
	OTHER     = "Unsorted",
}

-- V8 MENU: every card in the menu shop is card B (ShopKit's tall sticker)
local function menuCard(holder: Instance, spec: any): (TextButton, any)
	spec.layout = "tall"
	return ShopKit.card(holder, spec)
end

function Menu:_buildShop(): Frame
	local s = newScreen(self.body, "SHOP")

	self.shopScroll = scroller(s)
	-- L1b (B23, measured 2026-10-05): the cards' gold hairlines sat flush on the
	-- scroller's clip rect and lost 1.2 px on the top row and left column.
	-- 3 px of air on every side; the grid's `avail` below gives the 6 back.
	do
		local sp = Instance.new("UIPadding")
		sp.PaddingTop, sp.PaddingBottom = UDim.new(0, 3), UDim.new(0, 3)
		sp.PaddingLeft, sp.PaddingRight = UDim.new(0, 3), UDim.new(0, 3)
		sp.Parent = self.shopScroll
	end
	local outer = Instance.new("UIListLayout")
	outer.FillDirection = Enum.FillDirection.Vertical
	outer.Padding = UDim.new(0, 18)
	outer.SortOrder = Enum.SortOrder.LayoutOrder
	outer.Parent = self.shopScroll

	--[[
		OCT6 POLISH (2026-10-07): "the shop is one long scroll". A STICKY
		header now sits above the scroll and never moves:

		  [ ticker tape, scrolling the catalogue                         ]
		  [ ALL | PASSES | WEAR | DESK | STUNTS ]      [ MY WARDROBE ]
		  [ ALL WEAR ] [ IN YOUR HAND ] [ THE SUIT ] [ WORN ] ...          (sub-tabs)

		The sub-tab row lists the sections inside the picked tab (WEAR:
		suits / worn / wrist / neck / waist / nameplate / the group; DESK:
		on the desk / behind you / beside the desk; PASSES: the passes /
		the wardrobe / loadouts) and shows one of them at a time. ALL has
		no sub-row. The shop's own banner (the big title + LED wallet) is
		gone from the menu: the header panel says THE SHOP and the CASH
		pill in the top bar is the wallet. Fewer, bigger things.
	]]
	local header = group(s, "ShopHeader")
	header.Size = UDim2.new(1, 0, 0, 130)
	header.ZIndex = 2
	self.shopHeader = header

	local tickWrap = Instance.new("Frame")
	tickWrap.Name = "TickerWrap"
	tickWrap.BackgroundColor3 = Color3.fromRGB(8, 14, 34)   -- OCT6 TONE: a dark terminal tape (was gold)
	tickWrap.BorderSizePixel = 0
	tickWrap.ClipsDescendants = true
	tickWrap.Position = UDim2.fromOffset(3, 3)
	tickWrap.Size = UDim2.new(1, -6, 0, 28)
	corner(tickWrap, 6)
	stroke(tickWrap, TONE_EDGE, TONE_STROKE, 0)   -- OCT6 TONE: a hairline (was 3 px black)
	tickWrap.Parent = header
	tickWrap.Visible = false   -- V8: the mock has no tape; the tabs lead
	do
		local strip, setEntries = ShopKit.ticker(tickWrap)
		strip.Size = UDim2.fromScale(1, 1)
		setEntries(ShopKit.catalogueTicker())
	end

	local tabRow = group(header, "TabRow")
	tabRow.Position = UDim2.fromOffset(3, 3)
	tabRow.Size = UDim2.new(1, -6, 0, 50)
	local tabsHolder = group(tabRow, "Tabs")
	tabsHolder.Size = UDim2.new(0.66, -10, 1, 0)

	-- a horizontal scroller, so a long tab's chips never spill on a narrow screen
	local subRow = Instance.new("ScrollingFrame")
	subRow.Name = "SubRow"
	subRow.BackgroundTransparency = 1
	subRow.BorderSizePixel = 0
	subRow.ScrollingDirection = Enum.ScrollingDirection.X
	subRow.AutomaticCanvasSize = Enum.AutomaticSize.X
	subRow.CanvasSize = UDim2.new()
	subRow.ScrollBarThickness = 3
	subRow.ScrollBarImageColor3 = SEL
	subRow.Position = UDim2.fromOffset(3, 60)
	subRow.Size = UDim2.new(1, -6, 0, 34)
	subRow.Parent = header
	do
		local sp = Instance.new("UIPadding")
		sp.PaddingLeft, sp.PaddingTop = UDim.new(0, 2), UDim.new(0, 1)
		sp.Parent = subRow
		local l = Instance.new("UIListLayout")
		l.FillDirection = Enum.FillDirection.Horizontal
		l.Padding = UDim.new(0, 22)   -- V8: the sub-tabs are a row of words
		l.SortOrder = Enum.SortOrder.LayoutOrder
		l.VerticalAlignment = Enum.VerticalAlignment.Top
		l.Parent = subRow
	end
	self.shopSubRow = subRow
	self.shopSub = nil :: any
	self.shopSubChips = {} :: { any }

	self.shopCards = {} :: { [string]: any }
	self.shopGrids = {} :: { UIGridLayout }

	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end

	--[[
		A section: the banded header, then a grid that grows to fit its rows.

		AutomaticSize on the holder rather than a computed height, because the
		column count changes with the window and a height computed at build
		time is wrong the first time anybody resizes. The grid's own CellSize
		is set in the responsive pass below, which is the one place that knows
		how wide the content column actually is.
	]]
	-- OCT6 F5: every section is remembered with its kind, so MY WARDROBE
	-- can hide what you cannot equip ("robux" / "suits" / "loadouts" / "cash")
	self.shopSections = {} :: { { wrap: Frame, kind: string, order: number } }
	local function section(title: string, sub: string?, kind: string?): Frame
		local wrap = Instance.new("Frame")
		wrap.Name = "Sec_" .. title
		wrap.BackgroundTransparency = 1
		wrap.BorderSizePixel = 0
		wrap.Size = UDim2.new(1, 0, 0, 0)
		wrap.AutomaticSize = Enum.AutomaticSize.Y
		wrap.LayoutOrder = nextOrder()
		wrap.Parent = self.shopScroll

		local inner = Instance.new("UIListLayout")
		inner.FillDirection = Enum.FillDirection.Vertical
		inner.Padding = UDim.new(0, 10)
		inner.SortOrder = Enum.SortOrder.LayoutOrder
		inner.Parent = wrap

		local head = ShopKit.sectionHeader(wrap, title, sub)
		head.LayoutOrder = 1

		local holder = Instance.new("Frame")
		holder.Name = "Grid"
		holder.BackgroundTransparency = 1
		holder.BorderSizePixel = 0
		holder.Size = UDim2.new(1, 0, 0, 0)
		holder.AutomaticSize = Enum.AutomaticSize.Y
		holder.LayoutOrder = 2
		holder.Parent = wrap

		local grid = Instance.new("UIGridLayout")
		grid.CellSize = UDim2.fromOffset(ShopKit.TALL_MIN_W, ShopKit.TALL_H + ShopKit.TALL_HOW_H) -- V8: card B
		grid.CellPadding = UDim2.fromOffset(16, 14)
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.Parent = holder
		table.insert(self.shopGrids, grid)
		table.insert(self.shopSections, { wrap = wrap, kind = kind or "cash", order = wrap.LayoutOrder })

		return holder
	end

	-- OCT6 POLISH: no in-scroll banner (see the sticky header above);
	-- self.shopCashValue stays nil and the paint skips it
	self.shopCashValue = nil

	--[[
		OCT6 F5 (c): MY WARDROBE. Her question was "where do I equip the
		wardrobe stuff?" and the answer was "on each card, in ten sections".
		The button turns this same page into an equip screen: only what you
		own (Cash items, the Wardrobe suits while the pass is yours), the
		three loadouts and the nameplate; nothing for sale. Same cards, same
		EQUIP chip. Pressed again, the whole shop comes back.
	]]
	do
		-- OCT6 POLISH: MY WARDROBE is a slab button at the end of the sticky
		-- tab row (gold while the wardrobe view is on), not an outline
		-- button in the scroll
		local b = Instance.new("TextButton")
		b.Name = "MyWardrobe"
		b.AutoButtonColor = false
		b.BorderSizePixel = 0
		b.AnchorPoint = Vector2.new(1, 0)
		b.Position = UDim2.fromScale(1, 0)
		b.Size = UDim2.new(0.26, 0, 1, 0)
		b.Parent = tabRow
		Sfx.attach(b)
		local face = Theme.slab(b, "navy", 12)
		Theme.slabPress(b, face)
		local bl = chunk(face, 16, tostring(HTU.WARDROBE_BUTTON or "MY WARDROBE"), INK, 0)   -- OCT6 TONE
		bl.Name = "Label"
		bl.RichText = false
		bl.TextTruncate = Enum.TextTruncate.AtEnd
		bl.TextXAlignment = Enum.TextXAlignment.Center
		bl.Position = UDim2.fromOffset(6, 0)
		bl.Size = UDim2.new(1, -12, 1, 0)
		b.MouseButton1Click:Connect(function()
			self:openWardrobe(not self.wardrobeView)
		end)
		self.wardrobeBtn = b
		self.wardrobeBtnFace = face
		self.wardrobeBtnLabel = bl
		self.wardrobeLine = nil

		-- the empty state, shown only in MY WARDROBE with nothing owned
		local empty = lbl(self.shopScroll, "BODY", tostring(HTU.EMPTY or ""), INK)
		empty.Name = "WardrobeEmpty"
		empty.LayoutOrder = nextOrder()
		empty.Visible = false
		self.wardrobeEmpty = empty
	end
	self.wardrobeView = false

	--[[
		── THE ROBUX TIER ─────────────────────────────────────────────
		Rendered from `Config.ROBUX`, and shown even while every id is 0 —
		with the chip reading NOT YET and the card locked. Hiding the section
		until the products exist would mean nobody ever sees the page the way
		it will ship, including Andrew, and the first time it appeared it
		would be untested. A locked card is honest; a missing one is a
		surprise later.

		The rule these must never break is in the proposal §2.1: Robux does
		not buy anything Cash can buy. Nothing in Config.ROBUX shares an id
		with anything in Config.COSMETICS, and the bundle's `contents` are the
		single deliberate exception — it unlocks Cash items outright, which is
		a discount on the Cash tier rather than a lock on it.
	]]
	local live = Config.robuxLive()
	-- M1 (2026-10-05): sku -> position, the cheapest door first
	local robuxOrder = MoneyRules.shopOrder(Config.ROBUX, (Config :: any).ROBUX_SHOP_ORDER)
	if typeof(Config.ROBUX) == "table" and #Config.ROBUX > 0 then
		local holder = section("GAMEPASSES", live and "Robux" or "Robux · not on sale yet", "robux")
		for i, r in ipairs(Config.ROBUX) do
			local contents = nil
			if typeof(r.contents) == "table" then
				contents = {}
				for _, cid in ipairs(r.contents) do
					local item
					for _, c in ipairs(Config.COSMETICS) do
						if c.id == cid then item = c break end
					end
					table.insert(contents, { id = cid, label = item and item.name or cid })
				end
			end

			local sku = tostring(r.sku)
			local card, set = menuCard(holder, {
				id = sku,
				title = tostring(r.name or sku),
				desc = tostring(r.desc or ""),
				note = typeof(r.note) == "string" and r.note or nil,
				eyebrow = (r.kind == "product") and "REPEATABLE" or "ONE-TIME",
				kind = nil,
				currency = "R$",
				value = tostring(r.price or "?"),
				state = if live then nil else "SOON",  -- not `live and nil or`: that is always "SOON"
				contents = contents,
				how = howOfSku(sku), -- OCT6 F5
				onClick = function()
					self:_fire("promptRobux", sku)
				end,
			})
			-- M1 (2026-10-05), Q2: the Signing Bonus first (Config.ROBUX_SHOP_ORDER)
			card.LayoutOrder = (robuxOrder and robuxOrder[sku]) or i
			self.shopCards[sku] = { set = set, robux = true, id = sku, card = card }
		end

		-- OCT6 SHOP B: the FEATURED hero card at the top of this section (the
		-- Signing Bonus). It shares that card's paint (set is chained) and
		-- its visibility, so it can never say something the card does not.
		local fsku = tostring(((Config :: any).SHOP_B or {}).FEATURED_SKU or "BUNDLE_SIGNING_BONUS")
		local fbase = self.shopCards[fsku]
		local frow = Config.robuxBySku(fsku)
		if fbase and frow and holder.Parent then
			local fcard, fset = ShopKit.featured(holder.Parent, {
				id = fsku,
				title = tostring(frow.name or fsku),
				desc = tostring(frow.desc or ""),
				note = typeof(frow.note) == "string" and frow.note or nil,
				currency = "R$",
				value = tostring(frow.price or "?"),
				state = if live then nil else "SOON",
				onClick = function()
					self:_fire("promptRobux", fsku)
				end,
			})
			fcard.LayoutOrder = 0
			local baseSet = fbase.set
			fbase.set = function(...)
				baseSet(...)
				fset(...)
			end
			fbase.card:GetPropertyChangedSignal("Visible"):Connect(function()
				fcard.Visible = fbase.card.Visible
			end)
		end
	end

	--[[
		── L3a (2026-10-04): WHAT THREE OF THE PASSES PUT IN THIS SHOP ────
		Same sections, same cards, same chip as everything above; nothing
		new to learn. Ownership comes from setRobuxOwned (Purchases), never
		from the profile.
		  THE WARDROBE   its four suits. Not yours: the chip is the pass's
		                 (BUY · R$, or NOT YET). Yours: EQUIP / EQUIPPED,
		                 one suit at a time, like the Cash suits.
		  LOADOUTS       three cards. Empty: SAVE (everything you have on).
		                 Saved: WEAR, or EQUIPPED when it is what you have on;
		                 SAVE OVER bottom-left. The note lists what is in it.
		  THE NAMEPLATE  THE FLOOR BOSS's typed plate: the codes panel with
		                 other words on it. Only shown to an owner.
	]]
	do
		local items = (Config :: any).PASS_COSMETICS or {}
		if #items > 0 then
			local wardrobeRow = Config.robuxBySku("PASS_WARDROBE")
			local holder = section("THE WARDROBE", "Robux · " .. tostring(wardrobeRow and wardrobeRow.name or "pass"), "suits")
			for i, item in ipairs(items) do
				local id = tostring(item.id)
				local card, set = menuCard(holder, {
					id = id,
					title = tostring(item.name or id),
					desc = tostring(item.desc or ""),
					eyebrow = "THE SUIT",
					kind = "outfit",
					currency = "R$",
					value = tostring(wardrobeRow and wardrobeRow.price or "?"),
					state = "SOON",
					how = howOfItem(id), -- OCT6 F5
					onClick = function()
						if self.robuxOwned and self.robuxOwned[tostring(item.pass)] then
							self:_fire("equipCosmetic", id)
						else
							self:_fire("promptRobux", tostring(item.pass))
						end
					end,
				})
				card.LayoutOrder = i
				self.shopCards[id] = { set = set, passItem = true, sku = tostring(item.pass), id = id, card = card }
			end
		end

		local loRow = Config.robuxBySku("PASS_LOADOUT")
		if loRow then
			local n = tonumber(((Config :: any).PASSES or {}).LOADOUT_SLOTS) or 3
			-- OCT6 F5 (d): "I think it's infinite". The count is in the header,
			-- on every card's title and in its HOW strip.
			local holder = section("LOADOUTS", tostring(HTU.LOADOUT_SUB or ("Robux · " .. tostring(loRow.name))), "loadouts")
			self.loadoutCards = {}
			for i = 1, n do
				local key = tostring(i)
				local card, set = menuCard(holder, {
					id = "LOADOUT_" .. key,
					title = ("LOADOUT %s OF %d"):format(key, n), -- OCT6 F5
					desc = "Everything you have on, in every slot, under one button.",
					how = if typeof(HTU.LOADOUT_HOW) == "table" then HTU.LOADOUT_HOW else nil,
					kind = "outfit",
					currency = "R$",
					value = tostring(loRow.price or "?"),
					state = "SOON",
					onClick = function()
						if not (self.robuxOwned and self.robuxOwned.PASS_LOADOUT) then
							self:_fire("promptRobux", "PASS_LOADOUT")
						elseif self:_loadoutOf(key) then
							self:_fire("wearLoadout", i)
						else
							self:_fire("saveLoadout", i)
						end
					end,
					alt = { text = "SAVE OVER", onClick = function()
						self:_fire("saveLoadout", i)
					end },
				})
				card.LayoutOrder = i
				self.loadoutCards[key] = { set = set, card = card }
			end
		end

		local bossRow = Config.robuxBySku("PASS_FLOOR_BOSS")
		if bossRow then
			local wrap = Instance.new("Frame")
			wrap.Name = "NameplateWrap"
			wrap.BackgroundTransparency = 1
			wrap.BorderSizePixel = 0
			wrap.Size = UDim2.new(1, 0, 0, 132)
			wrap.LayoutOrder = nextOrder()
			wrap.Visible = false
			wrap.Parent = self.shopScroll
			local panel, say = ShopKit.codesPanel(wrap, function(text)
				self:_fire("setPlate", text)
			end, {
				name = "Nameplate",
				title = "THE NAMEPLATE",
				sub = "The Floor Boss: engraved on the corner desk. Filtered before anyone sees it.",
				placeholder = "TYPE YOUR NAMEPLATE",
				button = "ENGRAVE",
				status = "Empty: the desk says your name",
				maxLength = tonumber(((Config :: any).PASSES or {}).PLATE_MAX) or 20,
				allowEmpty = true,
			})
			self.plateWrap = wrap
			self.plateBox = panel:FindFirstChild("Entry") :: TextBox?
			self.plateSay = say
		end
	end

	-- ── one section per slot, in slot order ──
	local slots = Config.COSMETIC_SLOTS or {}
	local bucket: { [string]: { any } } = {}
	local known: { [string]: boolean } = {}
	for _, sl in ipairs(slots) do
		known[sl.kind] = true
		bucket[sl.kind] = {}
	end
	bucket.OTHER = {}

	for _, item in ipairs(Config.COSMETICS) do
		local k = tostring(item.kind or "OTHER")
		if not known[k] then k = "OTHER" end
		table.insert(bucket[k], item)
	end

	local ordered = table.clone(slots)
	table.sort(ordered, function(a, b) return (a.order or 99) < (b.order or 99) end)
	if #bucket.OTHER > 0 then
		table.insert(ordered, { kind = "OTHER", label = "OTHER", order = 99 })
	end

	for _, sl in ipairs(ordered) do
		local items = bucket[sl.kind]
		if items and #items > 0 then
			-- Cheapest first. A shop that opens on its most expensive item is
			-- telling the player they cannot afford to be here, and the fern
			-- at 1,000 is the single best first thing anyone buys.
			table.sort(items, function(a, b) return (a.cost or 0) < (b.cost or 0) end)

			local holder = section(tostring(sl.label or sl.kind):upper(), SLOT_SUB[sl.kind])
			for i, item in ipairs(items) do
				local id = tostring(item.id)
				local card, set = menuCard(holder, {
					id = id,
					title = tostring(item.name or id),
					desc = tostring(item.desc or "Cosmetic. Does nothing."),
					eyebrow = tostring(sl.label or ""),
					kind = sl.kind,
					currency = "CASH",
					value = Format.money(item.cost or 0),
					how = howOfItem(id), -- OCT6 F5
					--[[
						One button, two verbs. If you do not own it this
						buys it; if you do, it equips or unequips it.

						A separate EQUIP button per card was the other
						option and it is worse: thirty cards would each
						carry a control that is dead most of the time, and
						the reference's whole point is that the action slot
						holds exactly one thing.
					]]
					onClick = function()
						if self.shopOwned and self.shopOwned[id] then
							self:_fire("equipCosmetic", id)
						else
							self:_fire("buyCosmetic", id)
						end
					end,
				})
				card.LayoutOrder = i
				self.shopCards[id] = {
					set = set,
					cost = tonumber(item.cost) or 0,
					id = id,
					slotted = sl.kind ~= "OTHER",
					card = card, -- OCT6 F5: MY WARDROBE hides what you do not own
				}
			end
		end
	end

	-- OCT6 SHOP B: the segmented tab bar. A tab hides the sections outside
	-- it, applied after MY WARDROBE (_applyWardrobeView).
	-- OCT6 POLISH: in the sticky header now, and a tab builds its sub-tabs.
	-- The repaint is the full paint (it is what restores the nameplate).
	self.shopTabB = "ALL"
	local _, setTab = ShopKit.tabs(tabsHolder, ShopKit.MENU_TABS, function(id)
		self.shopTabB = id
		self.shopSub = nil
		self:_buildShopSubs()
		self:_paintShop()
		if self.shopScroll then self.shopScroll.CanvasPosition = Vector2.zero end
	end)
	self.shopSetTab = setTab -- V8: the title screen's THIS WEEK opens PASSES
	self:_buildShopSubs()

	-- ── codes ──
	local codesWrap = Instance.new("Frame")
	codesWrap.Name = "CodesWrap"
	codesWrap.BackgroundTransparency = 1
	codesWrap.BorderSizePixel = 0
	codesWrap.Size = UDim2.new(1, 0, 0, 132)
	codesWrap.LayoutOrder = nextOrder()
	codesWrap.Parent = self.shopScroll
	self.codesWrap = codesWrap -- OCT6 F5
	local _, saySomething = ShopKit.codesPanel(codesWrap, function(text)
		self:_fire("redeemCode", text)
	end)
	self.shopCodeSay = saySomething

	--[[
		Column count. Same reasoning as the old grid: it reads the width passed
		IN rather than `self.body.AbsoluteSize`, because AbsoluteSize is a
		frame behind and on a cold open the grid would size itself from a stale
		number exactly once.

		The card is taller than the old one (156 vs 132) because the format has
		a title row, an art slot and an action row that the old one did not, so
		the minimum sensible column is wider too.
	]]
	table.insert(self._responsive, function(narrow: boolean, contentW: number, _contentH: number)
		local avail = contentW - 12 -- the scrollbar, and the scroller's 3 px padding (L1b)
		if avail <= 0 then avail = narrow and 420 or 1180 end
		-- V8: card B, four across as in the mock; fewer as the room shrinks
		local pad = 16
		local minW = ShopKit.TALL_MIN_W
		local cols = math.clamp(math.floor((avail + pad) / (minW + pad)), 1, 4)
		local cell = math.floor((avail - (pad * (cols - 1))) / cols)
		-- OCT6 F5: every menu card carries a HOW strip
		local size = UDim2.fromOffset(math.max(minW, cell), ShopKit.TALL_H + ShopKit.TALL_HOW_H)
		for _, g in ipairs(self.shopGrids) do
			g.CellSize = size
		end
	end)

	return s
end

--[[
	Paint. Runs on every profile sync, so it re-states the cards through the
	`set` closure each one handed back rather than rebuilding thirty of them.

	Three states and they are not the same thing:
	  OWNED   you have it — the chip goes green and the card locks
	  SOON    it is not on sale (a Robux row with no real id yet)
	  locked  you cannot afford it — the card dims and THE PRICE STAYS WHITE,
	          because a price you cannot afford is still the number you need.
]]
function Menu:_paintShop()
	local p = self.profile
	local owned: { [string]: boolean } = {}
	local equipped: { [string]: boolean } = {}
	local cash = 0
	if typeof(p) == "table" then
		cash = tonumber(p.cash) or 0
		if typeof(p.cosmetics) == "table" then
			for _, id in ipairs(p.cosmetics) do owned[tostring(id)] = true end
		end
		-- `equipped` is keyed by SLOT, so this inverts it to a set of ids
		if typeof(p.equipped) == "table" then
			for _, id in pairs(p.equipped) do equipped[tostring(id)] = true end
		end
	end
	-- the click handler reads this to decide whether it is buying or equipping
	self.shopOwned = owned

	if self.shopCashValue then
		self.shopCashValue.Text = Format.money(cash)
	end

	for id, c in pairs(self.shopCards) do
		if c.robux then
			--[[
				Ownership of a pass is a MarketplaceService call, not a profile
				field: MenuController asks Purchases (PurchaseQuery) and hands
				the answer to setRobuxOwned. Four states:
				  SOON   not on sale (id 0, or the content is not built)
				  FLOOR  a developer product — bought at the vending machine
				  OWNED  a pass you have
				  BUY    the chip is the button
			]]
			local row = Config.robuxBySku(id)
			local state = "SOON"
			if row and Config.robuxOnSale(row) then
				if row.kind == "product" then
					state = "FLOOR"
				elseif self.robuxOwned and self.robuxOwned[id] then
					state = "OWNED"
				else
					state = "BUY"
				end
			end
			-- M1 (2026-10-05): owned through THE EXECUTIVE PACKAGE (its own id
			-- may still be 0) is still OWNED; the price is the live one
			-- (RobuxPrice: regional pricing); the bundle's card is shown only
			-- to a player who owns at most one of its passes (MoneyRules)
			if row and row.kind == "pass" and self.robuxOwned and self.robuxOwned[id] then state = "OWNED" end
			c.set(if row then RobuxPrice.text(row) else nil, state, false)
			if row and c.card and row.showMaxOwned ~= nil then
				c.card.Visible = MoneyRules.bundleShown(row, self.robuxOwned or {}, Config.ROBUX)
			end
		elseif c.passItem then
			-- L3a: a Robux suit. Yours while its pass is.
			if self.robuxOwned and self.robuxOwned[c.sku] then
				c.set(nil, equipped[id] and "EQUIPPED" or "EQUIP", false)
			else
				local row = Config.robuxBySku(c.sku)
				c.set(nil, if row and Config.robuxOnSale(row) then "BUY" else "SOON", false)
			end
		elseif owned[id] then
			-- A slot-less cosmetic has nothing to equip into, so it stays a
			-- plain OWNED. Everything in Config.COSMETICS has a kind today;
			-- this is the branch that stops a future one from locking up.
			if c.slotted then
				c.set(nil, equipped[id] and "EQUIPPED" or "EQUIP", false)
			else
				c.set(nil, "OWNED", true)
			end
		else
			c.set(nil, nil, cash < (c.cost or 0))
		end
	end
	self:_paintPasses()
	self:_applyWardrobeView() -- OCT6 F5
end

--[[
	OCT6 F5 (c): MY WARDROBE. `on` true shows only what this player can
	EQUIP; false, the whole shop. The view always opens at the top, where
	the owned suits and tools are, so nothing has to be scrolled to.
]]
function Menu:openWardrobe(on: boolean?)
	self.wardrobeView = on ~= false
	if self.screen ~= "SHOP" then
		self:show("SHOP")   -- show() paints, and the paint applies the view
	else
		self:_paintShop()
	end
	if self.shopScroll then self.shopScroll.CanvasPosition = Vector2.zero end
end

function Menu:_applyWardrobeView()
	local on = self.wardrobeView == true
	if self.wardrobeBtnLabel then
		-- OCT6 POLISH: a slab button; gold while the wardrobe view is on
		self.wardrobeBtnLabel.Text = if on then "THE WHOLE SHOP" else tostring(HTU.WARDROBE_BUTTON or "MY WARDROBE")
		-- OCT6 TONE: "on" is a gold hairline + gold words, not a gold slab
		self.wardrobeBtnLabel.TextColor3 = if on then V8.activeInk() else INK
		Theme.slabActive(self.wardrobeBtnFace, on)
	end
	if self.wardrobeLine then
		self.wardrobeLine.Text = tostring(if on then (HTU.SHOP_LINE or "") else (HTU.WARDROBE_LINE or ""))
	end
	if self.headTitle and self.screen == "SHOP" then
		self.headTitle.Text = if on then "My wardrobe" else ((TITLES.SHOP or {})[1] or "Shop")
	end

	-- cards: in the wardrobe, only what you own (a suit: while its pass is yours)
	local owned = self.shopOwned or {}
	local robux = self.robuxOwned or {}
	local anyOwned = false
	for id, c in pairs(self.shopCards or {}) do
		if c.card and not c.robux then
			local mine = if c.passItem then robux[c.sku] == true else owned[id] == true
			if mine then anyOwned = true end
			c.card.Visible = (not on) or mine
		end
	end
	-- sections: Robux hidden in the wardrobe; a section of cards is shown
	-- only if one of its cards is
	for _, sec in ipairs(self.shopSections or {}) do
		local show = true
		if on then
			if sec.kind == "robux" then
				show = false
			elseif sec.kind == "loadouts" then
				show = robux.PASS_LOADOUT == true
			elseif sec.kind == "group" then
				-- OCT6 POLISH: the group lanyard is equippable by members only
				show = Players.LocalPlayer:GetAttribute("BSGroupMember") == true
			elseif sec.kind == "suits" or sec.kind == "cash" then
				show = false
				local grid = sec.wrap:FindFirstChild("Grid")
				for _, k in ipairs(if grid then grid:GetChildren() else {}) do
					if k:IsA("GuiObject") and k.Visible then show = true break end
				end
			end
		end
		sec.wrap.Visible = show
		-- in the wardrobe the loadouts come after the things they are made of
		if sec.order then
			sec.wrap.LayoutOrder = if on and sec.kind == "loadouts" then sec.order + 1000 else sec.order
		end
	end
	if self.plateWrap then
		self.plateWrapOrder = self.plateWrapOrder or self.plateWrap.LayoutOrder
		self.plateWrap.LayoutOrder = if on then self.plateWrapOrder + 1000 else self.plateWrapOrder
	end
	if self.codesWrap then self.codesWrap.Visible = not on end
	if self.wardrobeEmpty then self.wardrobeEmpty.Visible = on and not anyOwned end
	-- OCT6 SHOP B: the shop's tab bar, on top of the wardrobe view (only hides)
	ShopKit.applyTab(self.shopSections or {}, self.shopTabB, { self.codesWrap })

	-- OCT6 POLISH: the nameplate belongs to PASSES
	local tab = self.shopTabB or "ALL"
	if self.plateWrap and tab ~= "ALL" and tab ~= "ROBUX" then self.plateWrap.Visible = false end
	-- the sub-tabs: a chip shows only while its section has something to
	-- show; a picked one shows that section alone
	for _, c in ipairs(self.shopSubChips or {}) do
		if c.sec then c.btn.Visible = c.sec.wrap.Visible end
	end
	local sub = self.shopSub
	if sub and not (sub.wrap and sub.wrap.Visible) then
		sub = nil
		self.shopSub = nil
		self:_paintSubChips()
	end
	if sub then
		for _, sec in ipairs(self.shopSections or {}) do
			if sec ~= sub and sec.wrap then sec.wrap.Visible = false end
		end
		if self.plateWrap and sub.kind ~= "robux" then self.plateWrap.Visible = false end
	end
end

--[[
	OCT6 POLISH: the sub-tab chips for the picked tab (one per section in
	it, plus ALL), rebuilt when the tab changes. A tab with one section
	(STUNTS) or ALL has no sub-row. Short words, so a whole tab's chips fit
	on one row at 1393x841; the row scrolls sideways if they do not.
]]
local SUB_SHORT: { [string]: string } = {
	tool = "In your hand", outfit = "Suits", accessory = "Worn", flair = "Nameplate",
	wrist = "Wrist", neck = "Neck", waist = "Waist",
	desk = "On the desk", shelf = "Behind you", floor = "Beside the desk", stunt = "Stunts",
	robux = "Passes", suits = "The wardrobe", loadouts = "Loadouts", group = "The group",
	OTHER = "Other",
}
local TAB_WORD: { [string]: string } = { ROBUX = "PASSES", WEAR = "WEAR", DESK = "DESK", STUNTS = "STUNTS" }

local function subLabelOf(sec: any): string
	local kind = tostring(sec.kind or "cash")
	if kind ~= "cash" then return SUB_SHORT[kind] or string.upper(kind) end
	local title = string.upper(string.sub(tostring(sec.wrap and sec.wrap.Name or ""), 5))
	for _, sl in ipairs(Config.COSMETIC_SLOTS or {}) do
		if string.upper(tostring(sl.label or sl.kind)) == title then
			return SUB_SHORT[sl.kind] or title
		end
	end
	return SUB_SHORT[title] or title
end

function Menu:_paintSubChips()
	for _, c in ipairs(self.shopSubChips or {}) do
		local on = c.sec == self.shopSub
		-- V8: the picked word is white with a light-blue underline
		c.face.Visible = on
		c.label.TextColor3 = if on then INK else MUTE
	end
end

function Menu:_layoutShopHeader()
	local header, scroll = self.shopHeader, self.shopScroll
	if not header or not scroll then return end
	local subOn = self.shopSubRow and self.shopSubRow.Visible
	local H = if subOn then 96 else 58   -- V8: tabs (50) + the word row (34)
	header.Size = UDim2.new(1, 0, 0, H)
	scroll.Position = UDim2.fromOffset(0, H + 4)
	scroll.Size = UDim2.new(1, 0, 1, -(H + 4))
end

function Menu:_buildShopSubs()
	local row = self.shopSubRow
	if not row then return end
	for _, c in ipairs(self.shopSubChips or {}) do c.btn:Destroy() end
	self.shopSubChips = {}
	local tab = self.shopTabB or "ALL"
	local secs = {}
	if tab ~= "ALL" then
		for _, sec in ipairs(self.shopSections or {}) do
			if sec.wrap and ShopKit.menuTabOf(sec) == tab then table.insert(secs, sec) end
		end
		table.sort(secs, function(a, b) return (a.order or 0) < (b.order or 0) end)
	end
	row.Visible = #secs > 1
	if #secs > 1 then
		local TextService = game:GetService("TextService")
		local function chipFor(order: number, text: string, sec: any)
			local b = Instance.new("TextButton")
			b.Name = "Sub_" .. order
			b.AutoButtonColor = false
			b.BorderSizePixel = 0
			b.LayoutOrder = order
			local ok, sz = pcall(function()
				return TextService:GetTextSize(text, 15, Theme.TONE_MEASURE_FONT or Enum.Font.GothamBold, Vector2.new(1000, 40))   -- OCT6 TONE
			end)
			local w = (if ok and typeof(sz) == "Vector2" then sz.X else #text * 10) + 4
			b.Size = UDim2.fromOffset(math.ceil(w), 30)
			b.BackgroundTransparency = 1
			b.Text = ""
			b.Parent = row
			Sfx.attach(b)
			local l = chunk(b, 15, text, MUTE, 0)
			l.Name = "Label"
			l.FontFace = FACE.CHUNK
			l.RichText = false
			l.Size = UDim2.new(1, 0, 1, -4)
			l.TextXAlignment = Enum.TextXAlignment.Left
			local under = Instance.new("Frame")
			under.Name = "Under"
			under.BackgroundColor3 = SEL
			under.BorderSizePixel = 0
			under.AnchorPoint = Vector2.new(0, 1)
			under.Position = UDim2.new(0, 0, 1, 0)
			under.Size = UDim2.new(1, 0, 0, 2)
			under.Visible = false
			corner(under, 1)
			under.Parent = b
			local entry = { btn = b, face = under, label = l, sec = sec }
			b.MouseButton1Click:Connect(function()
				self.shopSub = sec
				self:_paintSubChips()
				self:_paintShop()   -- the full paint: it restores what a sub hid
				if self.shopScroll then self.shopScroll.CanvasPosition = Vector2.zero end
			end)
			table.insert(self.shopSubChips, entry)
		end
		chipFor(0, "All", nil)
		for i, sec in ipairs(secs) do
			chipFor(i, subLabelOf(sec), sec)
		end
	end
	self:_paintSubChips()
	self:_layoutShopHeader()
end

-- L3a: the loadout cards and the nameplate panel.
function Menu:_loadoutOf(key: string): { [string]: string }?
	local p = self.profile
	local lo = typeof(p) == "table" and typeof(p.loadouts) == "table" and p.loadouts[key] or nil
	if typeof(lo) == "table" and next(lo) ~= nil then return lo end
	return nil
end

local function itemName(id: string): string
	for _, c in ipairs(Config.COSMETICS) do
		if c.id == id then return tostring(c.name or id) end
	end
	local f = (Config :: any).passCosmetic
	local pi = f and f(id)
	return pi and tostring(pi.name or id) or id
end

function Menu:_paintPasses()
	local robux = self.robuxOwned or {}
	local p = self.profile
	local equippedMap = typeof(p) == "table" and typeof(p.equipped) == "table" and p.equipped or {}

	if self.loadoutCards then
		local ownsL = robux.PASS_LOADOUT == true
		local row = Config.robuxBySku("PASS_LOADOUT")
		for key, lc in pairs(self.loadoutCards) do
			local alt = lc.card:FindFirstChild("Alt", true) -- OCT6 SHOP B: inside the sticker now
			if not ownsL then
				lc.set(tostring(row and row.price or "?"), if row and Config.robuxOnSale(row) then "BUY" else "SOON", false, "", "R$")
				if alt then alt.Visible = false end
			else
				local lo = self:_loadoutOf(key)
				if not lo then
					lc.set("SAVE", nil, false, "Nothing saved here yet", "EMPTY")
					if alt then alt.Visible = false end
				else
					local names, same, n = {}, true, 0
					for kind, id in pairs(lo) do
						n += 1
						if #names < 3 then table.insert(names, itemName(id)) end
						if equippedMap[kind] ~= id then same = false end
					end
					for kind in pairs(equippedMap) do
						if lo[kind] == nil then same = false end
					end
					local list = table.concat(names, " · ") .. (if n > 3 then (" +%d"):format(n - 3) else "")
					lc.set("WEAR", if same then "EQUIPPED" else nil, false, ShopKit.ink(list), "SAVED")
					if alt then alt.Visible = true end
				end
			end
		end
	end

	if self.plateWrap then
		local ownsB = robux.PASS_FLOOR_BOSS == true
		local was = self.plateWrap.Visible
		self.plateWrap.Visible = ownsB
		-- fill the box with what is stored, once, when it first appears
		if ownsB and not was and self.plateBox and typeof(p) == "table" and typeof(p.plate) == "string" then
			self.plateBox.Text = p.plate
		end
	end
end

-- MenuController hands back the nameplate reply (Passes:setPlate).
function Menu:setPlateStatus(text: string, good: boolean?)
	if self.plateSay then self.plateSay(text, good) end
end

-- ─────────────────────────────────────────────────────────────────────
-- LEADERBOARD
-- ─────────────────────────────────────────────────────────────────────
function Menu:_buildLeaderboard(): Frame
	local s = newScreen(self.body, "LEADERBOARD")

	local statsPanel = card(s, "Yours")
	statsPanel.Size = UDim2.new(1, 0, 0, 84)
	padding(statsPanel, 14)

	local sl = lbl(statsPanel, "MICRO", track("YOUR RECORD"), FAINT)
	sl.Size = UDim2.new(1, 0, 0, 13)

	self.statCells = {}
	local cells = {
		{ key = "runs", label = "RUNS" },
		{ key = "runsWon", label = "WON" }, -- OCT6 RUNS WON: runs cashed out
		{ key = "bestSoloDays", label = "BEST SOLO", suffix = "D" },
		{ key = "bestGroupDays", label = "BEST GROUP", suffix = "D" },
		{ key = "bestBank", label = "BEST BANK", money = true },
		{ key = "lifetimeCash", label = "LIFETIME CASH", money = true },
		{ key = "arrests", label = "ARRESTS" },
	}
	for i, c in ipairs(cells) do
		local x = (i - 1) / #cells
		local w = 1 / #cells
		local cap = lbl(statsPanel, "MICRO", track(c.label), FAINT)
		cap.Size = UDim2.new(w, -8, 0, 15)
		cap.Position = UDim2.new(x, 0, 0, 24)
		local val = lbl(statsPanel, "NUM_BIG", "0", INK)
		val.Size = UDim2.new(w, -8, 0, 24)
		val.Position = UDim2.new(x, 0, 0, 38)
		self.statCells[c.key] = { label = val, money = c.money, suffix = c.suffix, cap = cap, i = i }
	end
	-- PHONE LANDSCAPE (2026-10-11): beside the phone rail seven captions in
	-- one row ran into each other (LIFETIME CASHARRESTS); two rows, 4 + 3.
	-- The tabs and the list below follow it (MenuRetention's week tabs hook).
	self.lbStatsH = 84
	table.insert(self._responsive, function(_narrow: boolean)
		local two = self.phoneRail == true
		for _, cell in pairs(self.statCells) do
			local i = cell.i :: number
			local per = if two then 4 else #cells
			local r = if two and i > 4 then 1 else 0
			local k = if r == 1 then i - 5 else i - 1
			local cw = 1 / per
			cell.cap.Size = UDim2.new(cw, -8, 0, 15)
			cell.cap.Position = UDim2.new(k * cw, 0, 0, 24 + r * 46)
			cell.label.Size = UDim2.new(cw, -8, 0, 24)
			cell.label.Position = UDim2.new(k * cw, 0, 0, 38 + r * 46)
		end
		self.lbStatsH = if two then 130 else 84
		statsPanel.Size = UDim2.new(1, 0, 0, self.lbStatsH)
		local tabRow = s:FindFirstChild("Tabs") :: Frame?
		if tabRow then tabRow.Position = UDim2.fromOffset(0, self.lbStatsH + 14) end
	end)

	-- Solo and group are separate contests (the quota does not scale with
	-- party size), so they are separate boards. Lifetime Cash stays as the
	-- all-modes board.
	local tabs = group(s, "Tabs")
	tabs.Size = UDim2.new(1, 0, 0, 36)
	tabs.Position = UDim2.fromOffset(0, 98)
	self.lbBoard = "solo"
	self.lbTabs = {}
	local TABS = { { id = "solo", label = "SOLO" }, { id = "group", label = "GROUP" }, { id = "lifetime", label = "LIFETIME CASH" } }
	for i, t in ipairs(TABS) do
		local b = btn(tabs, "ghost", t.label)
		b.Size = UDim2.new(0, 170, 1, 0)
		b.Position = UDim2.fromOffset((i - 1) * 178, 0)
		self.lbTabs[t.id] = b
		b.MouseButton1Click:Connect(function()
			self.lbBoard = t.id
			self:_paintLbTabs()
			self:_fire("leaderboardTab", t.id)
		end)
	end
	self:_paintLbTabs()

	local head = lbl(s, "MICRO", "", FAINT)
	head.Size = UDim2.new(1, 0, 0, 15)
	head.Position = UDim2.fromOffset(0, 144)
	self.lbHead = head

	local list = group(s, "List")
	list.Size = UDim2.new(1, 0, 1, -166)
	list.Position = UDim2.fromOffset(0, 166)
	self.lbScroll = scroller(list)
	stack(self.lbScroll, 5)

	self.lbEmpty = lbl(list, "BODY",
		"No finished runs on record yet. Survive a day and you will be the first name here.",
		FAINT)
	self.lbEmpty.Size = UDim2.new(0.7, 0, 0, 40)
	self.lbEmpty.Position = UDim2.new(0.15, 0, 0, 30)
	self.lbEmpty.TextXAlignment = Enum.TextXAlignment.Center
	self.lbEmpty.Visible = false

	return s
end

function Menu:_paintLbTabs()
	for id, b in pairs(self.lbTabs) do
		local on = (id == self.lbBoard)
		local st = b:FindFirstChild("Edge")
		if st and st:IsA("UIStroke") then
			-- OCT6 POLISH: the picked tab is ringed in gold; the rest keep the dark outline
			st.Color = SEL   -- V8: the picked tab is ringed light blue
			st.Thickness = 2
			st.Transparency = if on then 0 else 1
		end
		b.TextColor3 = INK
	end
end

function Menu:leaderboardBoard(): string
	return self.lbBoard or "solo"
end

local LB_TITLE = {
	solo = "BEST SOLO RUNS · DAYS SURVIVED",
	group = "BEST GROUP RUNS · DAYS SURVIVED",
	lifetime = "LIFETIME CASH · TOP TRADERS",
	-- S2 (2026-10-05): the weekly boards (ISO week, UTC; Services/Retention)
	weekSolo = "THIS WEEK · BEST SOLO RUNS",
	weekGroup = "THIS WEEK · BEST GROUP RUNS",
}

--[[
	Leaderboard avatars (L1a, 2026-10-04: D10). Each row's headshot comes
	from Players:GetUserThumbnailAsync, spawned so a slow thumbnail never
	holds the list up, and cached by userId for the session: switching tabs
	or refreshing rebuilds the rows but asks the web only once per person.
	A row that has been rebuilt by the time the answer lands is skipped
	(its ImageLabel has no Parent any more). A failed fetch caches "" and
	the row keeps the plain disc.
]]
local thumbCache: { [number]: string } = {}
local thumbPending: { [number]: { ImageLabel } } = {}

local function setThumb(img: ImageLabel, userId: number)
	local cached = thumbCache[userId]
	if cached ~= nil then
		if cached ~= "" then img.Image = cached end
		return
	end
	local waiting = thumbPending[userId]
	if waiting then
		table.insert(waiting, img)
		return
	end
	thumbPending[userId] = { img }
	task.spawn(function()
		local ok, content = pcall(function()
			return Players:GetUserThumbnailAsync(userId,
				Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
		end)
		local url = if ok and type(content) == "string" then content else ""
		thumbCache[userId] = url
		local list = thumbPending[userId] or {}
		thumbPending[userId] = nil
		for _, i in ipairs(list) do
			if i.Parent and url ~= "" then i.Image = url end
		end
	end)
end

function Menu:setLeaderboard(result: any)
	for _, child in ipairs(self.lbScroll:GetChildren()) do
		if child:IsA("GuiObject") then child:Destroy() end
	end

	local rows = (typeof(result) == "table" and typeof(result.rows) == "table") and result.rows or {}
	local board = (typeof(result) == "table" and LB_TITLE[result.board]) and result.board or self.lbBoard or "lifetime"
	self.lbEmpty.Visible = (#rows == 0)
	self.lbHead.Text = track(LB_TITLE[board] .. ((typeof(result) == "table" and result.global) and "" or " · THIS SERVER"))

	for i, r in ipairs(rows) do
		local f = card(self.lbScroll, "R" .. i)
		f.Size = UDim2.new(1, -8, 0, 38)
		f.LayoutOrder = i
		padding(f, 10)

		local rank = lbl(f, "NUM", ("%d"):format(tonumber(r.rank) or i),
			(i == 1) and ACCENT or FAINT)
		rank.Size = UDim2.fromOffset(34, 16)
		rank.Position = UDim2.new(0, 0, 0.5, -8)

		-- the headshot: a disc as tall as the row's inner height, Scale-sized
		-- (1.5x the inner height on both axes: RelativeYY)
		local av = Instance.new("ImageLabel")
		av.Name = "Avatar"
		av.BackgroundColor3 = FIELD
		av.BorderSizePixel = 0
		av.Image = ""
		av.ScaleType = Enum.ScaleType.Crop
		av.AnchorPoint = Vector2.new(0, 0.5)
		av.Position = UDim2.new(0, 40, 0.5, 0)
		av.Size = UDim2.fromScale(1.5, 1.5)
		av.SizeConstraint = Enum.SizeConstraint.RelativeYY
		av.Parent = f
		corner(av, 999)
		local uid = tonumber(r.userId)
		if uid and uid > 0 then setThumb(av, uid) end

		local name = lbl(f, "H2", tostring(r.name or "?"), INK)
		name.Size = UDim2.new(1, -370, 1, 0)
		name.Position = UDim2.fromOffset(78, 0)

		local v = tonumber(r.value) or 0
		local text = (r.kind == "days") and (("%d DAY%s"):format(v, v == 1 and "" or "S")) or Format.moneyShort(v)
		local value = rightAlign(lbl(f, "NUM", text, ACCENT))
		value.Size = UDim2.fromOffset(150, 18)
		value.Position = UDim2.new(1, -150, 0.5, -9)
		-- the tie-break, quietly: the bank that run ended on
		if r.kind == "days" and tonumber(r.detail) then
			local d = rightAlign(lbl(f, "NUM", Format.moneyShort(tonumber(r.detail) :: number), DIM))
			d.Size = UDim2.fromOffset(110, 18)
			d.Position = UDim2.new(1, -270, 0.5, -9)
		end
		-- OCT6 RUNS WON: the lifetime board's tiebreak column. Grey label,
		-- white value; Scale-sized, parked left of the Cash figure. A row
		-- from the old board (not seen since) has no count: a dash.
		if r.kind == "cash" then
			local wn = tonumber(r.won)
			local fc = FAINT
			local hex = ("#%02X%02X%02X"):format(math.floor(fc.R * 255 + 0.5), math.floor(fc.G * 255 + 0.5), math.floor(fc.B * 255 + 0.5))
			local won = rightAlign(lbl(f, "NUM",
				('<font color="%s">WON</font>  %s'):format(hex, if wn then Format.comma(wn) else "-"), INK))
			won.Name = "Won"
			won.AnchorPoint = Vector2.new(1, 0.5)
			won.Size = UDim2.fromScale(0.1, 1)
			won.Position = UDim2.new(1, -160, 0.5, 0)
		end
	end
end

-- ─────────────────────────────────────────────────────────────────────
-- SETTINGS
-- ─────────────────────────────────────────────────────────────────────
function Menu:_buildSettings(): Frame
	local screen = newScreen(self.body, "SETTINGS")
	-- PHONE LANDSCAPE (2026-10-11): the page scrolls where it is taller than
	-- the body (a phone: the two notes fell under the footer). On desktop the
	-- page is the body and nothing moves.
	local setScroll = scroller(screen)
	setScroll.Name = "SettingsScroll"
	setScroll.AutomaticCanvasSize = Enum.AutomaticSize.None
	local s = group(setScroll, "Page")

	local panel = card(s, "Controls")
	panel.Size = UDim2.new(1, 0, 0, 240) -- S4: 190 + the LOW EFFECTS row
	padding(panel, 16)

	local col = group(panel, "Col")
	col.Size = UDim2.new(1, 0, 1, 0)
	stack(col, 4)

	local pct = function(v: number) return ("%d%%"):format(math.floor(v * 100 + 0.5)) end

	self.sliders = {}

	-- Music and effects have no local preview to give: there is no audio
	-- system reading these yet (see ISSUES.md), so the commit is the only
	-- thing that happens and it happens once, on release.
	self.sliders.music = slider(col, "MUSIC", 0, 1, 0.05, pct, nil, function(v)
		self:_fire("setSetting", { key = "music", value = v })
	end)
	self.sliders.sfx = slider(col, "SOUND EFFECTS", 0, 1, 0.05, pct, nil, function(v)
		self:_fire("setSetting", { key = "sfx", value = v })
	end)

	-- Interface scale DOES preview live, because a scale control you cannot
	-- see the effect of is useless. The preview is local only — it writes the
	-- multiplier and re-runs the canvas fit, and never touches the network.
	self.sliders.uiScale = slider(col, "INTERFACE SCALE", UI_SCALE_MIN, UI_SCALE_MAX, 0.05, pct,
		function(v)
			self.userScale = v
			self:_applyCanvas()
		end,
		function(v)
			self.userScale = v
			self:_applyCanvas()
			self:_fire("setSetting", { key = "uiScale", value = v })
		end)

	-- S4: LOW EFFECTS. The same slider, two stops: AUTO (low only when
	-- Roblox's own graphics level is set to 1-3) and ON (always low: fewer
	-- particles, no light shadows, half the laser beams, fewer crowd extras).
	-- Visual only; saved with the volumes as the profile setting `lowFx`.
	self.sliders.lowFx = slider(col, "LOW EFFECTS", 0, 1, 1,
		function(v: number) return if v >= 0.5 then "ON" else "AUTO" end, nil, function(v)
			self:_fire("setSetting", { key = "lowFx", value = v })
		end)

	self.settingsNote = lbl(s, "BODY", "", DIM)
	self.settingsNote.Size = UDim2.new(1, 0, 0, 36)
	self.settingsNote.Position = UDim2.fromOffset(0, 256) -- S4: was 206

	self.settingsAbout = lbl(s, "SMALL", "", FAINT)
	self.settingsAbout.Size = UDim2.new(1, 0, 0, 34)
	self.settingsAbout.Position = UDim2.fromOffset(0, 296) -- S4: was 246

	table.insert(self._responsive, function(narrow: boolean, _w: number, bodyH: number)
		for _, sl in pairs(self.sliders) do
			sl.layout(narrow)
		end
		local panelH = narrow and 290 or 240 -- S4: + LOW EFFECTS
		panel.Size = UDim2.new(1, 0, 0, panelH)
		-- PHONE LANDSCAPE (2026-10-11): on a phone the save note runs to
		-- three lines; it gets the room, and the page scrolls (SettingsScroll)
		local noteH = if self.compact then 56 else 36
		self.settingsNote.Size = UDim2.new(1, 0, 0, noteH)
		self.settingsNote.Position = UDim2.fromOffset(0, panelH + 16)
		self.settingsAbout.Position = UDim2.fromOffset(0, panelH + 20 + noteH)
		local pageH = math.max(bodyH, panelH + 60 + noteH)
		s.Size = UDim2.new(1, if pageH > bodyH then -8 else 0, 0, pageH)
		setScroll.CanvasSize = UDim2.fromOffset(0, pageH)
		setScroll.ScrollingEnabled = pageH > bodyH
	end)

	return screen
end

-- ─────────────────────────────────────────────────────────────────────
-- canvas
-- ─────────────────────────────────────────────────────────────────────
--[[
	Fit the logical canvas to the real viewport, then place the chrome.

	`root` is sized in OFFSETS to viewport/scale and scaled back up by the same
	factor, so it lands exactly on the screen edges while everything inside it
	is authored in logical pixels. A scale-sized root plus a UIScale does not
	work: the scale would multiply the screen, not the contents.

	The player's own INTERFACE SCALE preference multiplies the automatic fit
	rather than replacing it. Before, it was the only scaling there was, which
	is why 100% looked correct on the machine the menu was built on and tiny
	on anything larger.
]]
function Menu:_applyCanvas()
	local cam = Workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	if vp.X < 64 or vp.Y < 64 then
		vp = Vector2.new(1280, 720)
	end
	-- REAL DEVICE (2026-10-21): the camera is the SAFE AREA on a device with
	-- insets; the gui (ScreenInsets.None on a phone) is the whole screen. The
	-- canvas sized off the camera stopped short of both sides (Screen.viewport)
	vp = InputHints.screenSize() or vp
	-- V8 tooling: a probe can lay the menu out for another window size
	-- (tools/guidump.luau renders it; Studio's own game view is small)
	-- REAL DEVICE (2026-10-21): the gui's own emulation, else PlayerGui's,
	-- as every other module reads it (Screen.emulated)
	local emu: any = Screen.emulated(self.gui)
	if typeof(emu) == "Vector2" and emu.X >= 64 and emu.Y >= 64 then
		vp = emu
	end

	local user = math.clamp(tonumber(self.userScale) or 1, UI_SCALE_MIN, UI_SCALE_MAX)
	local fit = math.clamp(vp.Y / CANVAS_H, SCALE_MIN, SCALE_MAX)
	-- PHONE (2026-10-11): see SHORT_AT_PX; legibility beats fitting, the
	-- narrow screens already scroll.
	self.compact = vp.Y < SHORT_AT_PX
	-- PHONE EDGES (2026-10-12): a phone's gui is the whole screen (see the note at PHONE_FIT_MIN)
	Screen.screenSpace(self.gui)
	if self.compact then
		local insC = InputHints.safeInsets()
		local esxC = (self.gui:GetAttribute("BS_EmulateSafeX") or (self.gui.Parent and self.gui.Parent:GetAttribute("BS_EmulateSafeX")))
		local sideC = insC.left + insC.right
		if typeof(esxC) == "number" then sideC = math.max(insC.left, esxC) + math.max(insC.right, esxC) end
		local roomy = (vp.X - sideC - 2 * PHONE_EDGE_BARE) / PHONE_MIN_USABLE
		fit = math.max(fit, PHONE_SCALE_MIN, math.min(PHONE_FIT_MIN, roomy))
	elseif vp.X >= vp.Y and vp.X / fit >= NARROW_AT and vp.X / fit < WIDE_MIN_W then
		-- IPAD (2026-10-11, measured): a 4:3 landscape (iPad 1366x1024, a
		-- 1024x768 window) came out 1013 logical wide and the wide HOME
		-- truncated its rule cards, the career card and TODAY'S THREE. Fit
		-- the width instead; the canvas grows taller. 1393x841 is 1258 wide
		-- and never takes this path.
		fit = math.max(vp.X / WIDE_MIN_W, SCALE_MIN)
	end
	local scale = fit * user

	local w = math.floor(vp.X / scale)
	local h = math.floor(vp.Y / scale)
	-- PHONE LANDSCAPE (2026-10-11): the owner wants the phone "more the same
	-- as the desktop", not a squished stack: a compact canvas wide enough for
	-- a rail (every landscape phone: 844x390 is 917 logical, 667x375 is 725)
	-- keeps the desktop's left rail + PLAY key + content, see _relayout.
	self.phoneRail = self.compact == true and w >= PHONE_RAIL_MIN_W

	self.canvasScale.Scale = scale
	self.root.Size = UDim2.fromOffset(w, h)
	-- ONE HUD (2026-10-15): OFF-CENTRE class (MOBILE_HUD_BRIEF): pinned by its
	-- centre, not top-left, as Alerts _fitCanvas and the Terminal canvas are,
	-- so a canvas that does not match the gui's area (a stale viewport, a gui
	-- on device insets) grows or shrinks evenly instead of sliding. Under a
	-- probe, the emulated screen's centre. On a desktop window the canvas is
	-- floor(vp / scale) * scale wide, so this moves it under 1 px.
	local emuOn = typeof(emu) == "Vector2" and emu.X >= 64 and emu.Y >= 64
	self.root.AnchorPoint = Vector2.new(0.5, 0.5)
	local goE = if emuOn then Screen.guiOrigin(self.gui) else Vector2.zero -- REAL DEVICE (2026-10-21): the emulated screen starts at the TRUE corner
	self.root.Position = if emuOn then UDim2.fromOffset(vp.X / 2 - goE.X, vp.Y / 2 - goE.Y) else UDim2.fromScale(0.5, 0.5)
	-- Remembered so `show()` can re-run the layout without having to go back
	-- to the camera, and without reading an AbsoluteSize that is a frame old.
	self.canvasW, self.canvasH = w, h

	--[[
		How much of the top of the screen belongs to Roblox.

		`IgnoreGuiInset` is on, so our canvas starts at the true top of the
		display and the wordmark landed directly underneath Roblox's own
		hamburger, chat and microphone buttons. `GetGuiInset` reports that
		reserved strip in REAL pixels, so it has to be divided by the scale to
		become logical ones. There is no way to switch the modern topbar off,
		so the only correct answer is to stay out of it.
	]]
	local inset = 36
	local ok, top = pcall(function()
		return GuiService:GetGuiInset().Y
	end)
	if ok and typeof(top) == "number" and top > 0 then
		inset = top
	end
	-- REAL DEVICE (2026-10-21): from the TRUE top (a device's own top inset + the strip)
	if Screen.topInset() > 0 then inset = Screen.topInset() end
	self.topInset = math.floor(inset / scale)
	-- S4: the wider of the two side insets (a landscape notch), logical px
	do
		local ins = InputHints.safeInsets()
		local sx = math.max(ins.left, ins.right)
		-- PHONE probe (2026-10-11): Studio has no notch, so a probe sets
		-- BS_EmulateSafeX (real px, e.g. 47 for an iPhone in landscape) to
		-- check the layout clears one.
		local esx = (self.gui:GetAttribute("BS_EmulateSafeX") or (self.gui.Parent and self.gui.Parent:GetAttribute("BS_EmulateSafeX")))
		if typeof(esx) == "number" and esx > sx then sx = esx end
		self.safeX = math.floor(sx / scale + 0.5)
		-- PHONE EDGES (2026-10-12): each side its own inset (an emulated
		-- notch is both sides, as iOS reports it in landscape)
		local l, r = ins.left, ins.right
		if typeof(esx) == "number" then l, r = math.max(l, esx), math.max(r, esx) end
		self.safeL = math.floor(l / scale + 0.5)
		self.safeR = math.floor(r / scale + 0.5)
	end

	--[[
		PHONE (2026-10-11): on a 390-tall phone the Roblox topbar strip is 58
		real px, and to the right of Roblox's own buttons it is EMPTY. Seen in
		Studio, the compact menu left the whole strip blank and stacked the
		wordmark, then the nav row, then a header below it: the body was 140
		real px. `GuiService.TopbarInset` is the part of that strip Roblox
		gives to games, so on compact the wordmark and the cash box move up
		into it. bandL / bandR are logical px from each edge; nil = no band.
	]]
	self.bandL, self.bandR = nil, nil
	if self.compact then
		-- REAL DEVICE (2026-10-21): TopbarInset on the TRUE screen (it is abs
		-- px: from the safe area's left), against the true width
		local tb = Screen.topbarRect()
		-- under a probe's emulated phone, the phone's buttons (HudZones' rule:
		-- Config.MOBILE_HUD.ROBLOX_BUTTONS), not the Studio window's strip
		if emuOn then
			local rb = ((Config :: any).MOBILE_HUD or {}).ROBLOX_BUTTONS or {}
			tb = { x0 = tonumber(rb.W) or 230, y0 = 0, x1 = vp.X, y1 = math.max(tonumber(rb.H) or 44, 32) }
		end
		if tb and tb.y1 - tb.y0 >= 32 then
			local realW = if emuOn then vp.X else (InputHints.screenSize() or (cam and cam.ViewportSize) or vp).X
			self.bandL = math.floor(tb.x0 / scale + 0.5)
			self.bandR = math.floor(math.max(0, realW - tb.x1) / scale + 0.5)
		end
	end

	self:_relayout(w, h)
end

-- Resize every label that already exists. Only runs when the layout mode
-- actually flips, not on every frame of a window drag. Labels created AFTER
-- this point pick the right size up from CURRENT_KEY instead.
function Menu:_restyle(narrow: boolean)
	CURRENT_KEY = narrow and "narrow" or "wide"
	for inst, role in pairs(LABEL_ROLE) do
		if inst.Parent then
			(inst :: any).TextSize = roleSize(role)
		else
			LABEL_ROLE[inst] = nil
		end
	end
end

function Menu:_relayout(w: number, h: number)
	local narrow = w < NARROW_AT or self.compact == true -- PHONE (2026-10-11): short canvases stack
	local M = narrow and MARGIN_NARROW or MARGIN_WIDE
	if self.phoneRail then M = PHONE_MARGIN end -- PHONE LANDSCAPE (2026-10-11): every column counts
	M += self.safeX or 0 -- S4: clear a phone's notch (set in _applyCanvas)
	-- PHONE EDGES (2026-10-12): on a phone, left and right edges apart, each
	-- its own safe inset and a hair; M is the left one from here on
	local MR = M
	if self.compact then
		local sl, sr = self.safeL or 0, self.safeR or 0
		M = sl + (if sl > 0 then PHONE_EDGE else PHONE_EDGE_BARE)
		MR = sr + (if sr > 0 then PHONE_EDGE else PHONE_EDGE_BARE)
	end
	local flipped = (narrow ~= self.narrow) or (self._styled ~= true)
	self.narrow = narrow

	if flipped then
		self._styled = true
		self:_restyle(narrow)
	end

	-- top bar, pushed clear of Roblox's own topbar buttons.
	-- OCT6 POLISH: taller on the title screen, where the logo is the hero.
	local top = self.topInset or 36
	local TB = self:_topH()
	local onTitle = self.screen == "TITLE"
	-- PHONE (2026-10-11): `band` = the wordmark and cash ride in Roblox's
	-- topbar strip (see bandL in _applyCanvas); the nav row then starts
	-- right under the strip instead of under a second 58 bar.
	local band = self.compact == true and self.bandL ~= nil
	local barH = TB
	if band then
		local bx = math.max(M, (self.bandL :: number) + 12)
		local br = math.max(MR, (self.bandR :: number) + 8)
		barH = top
		self.topBar.Size = UDim2.new(1, -bx - br, 0, barH)
		self.topBar.Position = UDim2.fromOffset(bx, 0)
	else
		self.topBar.Size = UDim2.new(1, -M - MR, 0, TB)
		self.topBar.Position = UDim2.fromOffset(M, top)
	end
	-- the y the nav row (narrow) hangs from; the old sum when there is no band
	local rowTop = if band then top + 4 else top + TB - 4
	do
		local px = if narrow then (if onTitle then 36 else 28) else (if onTitle then LOGO_TITLE_PX else LOGO_PX)
		-- PHONE (2026-10-11): the strip is ~63 logical; the title-size mark
		-- and the tagline do not fit it, and the tagline sat on the nav row
		if self.compact then px = 32 end -- PHONE EDGES (2026-10-12): was 28
		local tag = if onTitle then (if narrow then 14 else 15) else 14   -- V8: heavy small caps
		-- IPAD PORTRAIT (2026-10-11, seen in a render): on a 528-wide canvas
		-- (820x1180) the spaced tagline ran ~50 px under the cash box. It is
		-- ~27 x its size wide; shrink it to the room left of the box. Any
		-- canvas wider than ~600 keeps 14 (desktop, phones, landscape iPads).
		if narrow and not self.compact then
			tag = math.max(10, math.min(tag, math.floor((w - 2 * M - 164 - 12) / 27)))
		end
		local markH = math.floor(px * 1.08)
		local tagH = tag + 4
		local showTag = (onTitle or not narrow) and not self.compact
		local y0 = math.floor((barH - markH - (if showTag then tagH + 2 else 0)) / 2)
		for _, m in ipairs({ self.wordmark, self.wordmarkShadow }) do
			m.TextSize = px
			m.Size = UDim2.fromOffset(math.floor(px * 12), markH)
		end
		self.wordmark.Position = UDim2.fromOffset(0, y0)
		self.wordmarkShadow.Position = UDim2.fromOffset(0, y0 + 4)   -- V8: a soft drop straight down
		self.wordmarkSub.TextSize = tag
		self.wordmarkSub.Size = UDim2.fromOffset(math.floor(tag * 34), tagH)   -- room for the letter-spacing
		self.wordmarkSub.Position = UDim2.fromOffset(3, y0 + markH + 2)
		self.wordmarkSub.Visible = showTag
	end
	self.cashWrap.Position = UDim2.new(1, 0, 0.5, 0)
	self.cashWrap.Size = UDim2.fromOffset(narrow and 164 or 206, narrow and 48 or 54)
	if self.compact then
		-- PHONE (2026-10-11): in the 58 compact bar a 48-tall slab touched the
		-- PLAY key below it (both sit at top + TB - 6); 40 leaves a gap.
		self.cashWrap.Size = UDim2.fromOffset(172, 44) -- PHONE EDGES (2026-10-12): was 156 x 40
	end
	self.cashValue.TextSize = narrow and 19 or 22

	local contentX, contentY, contentW, contentH
	-- PHONE (2026-10-11): the footer only carries the one-line status
	-- caption; 40 tall it cost a phone a fifth of its body
	local footH = if self.compact then 24 else FOOTER_H

	-- the PLAY key's insides, per layout (the phone rail shrinks them)
	local function playInsides(discPx: number, discX: number, wordPx: number, wordX: number, wordY: number, subPx: number, subY: number)
		local f = self.playKey and self.playKey:FindFirstChild("SlabFace")
		if not f then return end
		local d = f:FindFirstChild("Disc") :: Frame?
		if d then
			d.Visible = true
			d.Size = UDim2.fromOffset(discPx, discPx)
			d.Position = UDim2.new(0, discX, 0.5, 0)
		end
		local wd = f:FindFirstChild("Word") :: TextLabel?
		if wd then
			wd.TextSize = wordPx
			wd.Position = UDim2.fromOffset(wordX, wordY)
			wd.Size = UDim2.new(1, -wordX - 10, 0, wordPx + 4)
			wd.TextXAlignment = Enum.TextXAlignment.Left
		end
		if self.playKeySub then
			self.playKeySub.Visible = true
			self.playKeySub.TextSize = subPx
			self.playKeySub.Position = UDim2.fromOffset(wordX + 1, subY)
			self.playKeySub.Size = UDim2.new(1, -wordX - 9, 0, subPx + 4)
		end
	end

	if self.phoneRail then
		--[[
			PHONE LANDSCAPE (2026-10-11). The desktop's structure on a phone:
			the rail down the left (icon tile + word, a size down), PLAY at its
			foot, the content beside it, scrolling where it is taller than the
			screen. The wordmark and Cash ride in Roblox's top strip (`band`).
			Keys share whatever height is left between the strip and PLAY,
			34-44 logical (31-40 real px; S4 touch pads grow the tap target).
		]]
		local railTop = rowTop
		local playTop = h - 8 - PHONE_PLAY_H
		local gapK = 3
		local keyH = math.clamp(math.floor((playTop - 10 - railTop - (#NAV - 1) * gapK) / #NAV), 34, 48) -- PHONE EDGES (2026-10-12): 48 max
		self.railLayout.FillDirection = Enum.FillDirection.Vertical
		self.railLayout.Padding = UDim.new(0, gapK)
		self.rail.Size = UDim2.fromOffset(PHONE_RAIL_W, #NAV * (keyH + gapK))
		self.rail.Position = UDim2.fromOffset(M, railTop)
		for _, it in pairs(self.navItems) do
			it.button.Size = UDim2.new(1, 0, 0, keyH)
			it.disc.Visible = true
			it.disc.Size = UDim2.fromOffset(keyH - 12, keyH - 12)
			it.disc.Position = UDim2.new(0, 6, 0.5, -1)
			it.chev.Visible = false
			it.text.Text = it.wide
			it.text.Position = UDim2.fromOffset(keyH, -1)
			it.text.Size = UDim2.new(1, -keyH - 6, 1, 0)
			it.text.TextXAlignment = Enum.TextXAlignment.Left
		end
		if self.playKey then
			self.playKey.AnchorPoint = Vector2.new(0, 1)
			self.playKey.Position = UDim2.fromOffset(M, h - 8)
			self.playKey.Size = UDim2.fromOffset(PHONE_RAIL_W, PHONE_PLAY_H)
			-- 12 logical is 11 real px at the 0.92 phone floor, the minimum
			playInsides(40, 10, 26, 58, 7, 12, 37) -- PHONE EDGES (2026-10-12): a size up, for the 62 key
		end

		contentX = M + PHONE_RAIL_W + PHONE_RAIL_GAP
		contentY = railTop
		contentW = w - contentX - MR
		contentH = h - contentY - footH - 4
	elseif narrow then
		-- The rail becomes a horizontal row above the content. Same instances,
		-- same handlers; only the layout direction and the item size change.
		self.railLayout.FillDirection = Enum.FillDirection.Horizontal
		self.railLayout.Padding = UDim.new(0, 6)
		-- V8: the six rows and the PLAY key share one row
		self.rail.Size = UDim2.new(1, -2 * M - 118, 0, 44)
		self.rail.Position = UDim2.fromOffset(M, rowTop)
		for id, it in pairs(self.navItems) do
			it.button.Size = UDim2.new(1 / #NAV, -5, 1, 0) -- OCT6 CAREER: was 0.2 (five items)
			it.disc.Visible = false
			it.chev.Visible = false
			it.text.Text = if id == "LEADERBOARD" then "Board" else it.narrow
			it.text.Position = UDim2.fromOffset(2, 0)
			it.text.Size = UDim2.new(1, -4, 1, 0)
			it.text.TextXAlignment = Enum.TextXAlignment.Center
		end
		if self.playKey then
			self.playKey.AnchorPoint = Vector2.new(1, 0)
			self.playKey.Position = UDim2.new(1, -M, 0, rowTop - 2)
			self.playKey.Size = UDim2.fromOffset(110, 48)
			local f = self.playKey:FindFirstChild("SlabFace")
			if f then
				local d = f:FindFirstChild("Disc") :: Frame?
				if d then d.Visible = false end
				local w = f:FindFirstChild("Word") :: TextLabel?
				if w then
					w.TextSize = 22
					w.Position = UDim2.fromOffset(0, 0)
					w.Size = UDim2.fromScale(1, 1)
					w.TextXAlignment = Enum.TextXAlignment.Center
				end
				if self.playKeySub then self.playKeySub.Visible = false end
			end
		end

		contentX = M
		contentY = rowTop + 56
		contentW = w - 2 * M
		contentH = h - contentY - footH - 8
	else
		self.railLayout.FillDirection = Enum.FillDirection.Vertical
		self.railLayout.Padding = UDim.new(0, 7)
		self.rail.Size = UDim2.fromOffset(RAIL_W, #NAV * 61)
		self.rail.Position = UDim2.fromOffset(M, top + TB + 16)
		for id, it in pairs(self.navItems) do
			it.button.Size = UDim2.new(1, 0, 0, 54)
			it.disc.Visible = true
			it.disc.Size = UDim2.fromOffset(38, 38) -- PHONE LANDSCAPE (2026-10-11): the phone rail shrinks it
			it.disc.Position = UDim2.new(0, 9, 0.5, -1)
			it.chev.Visible = (id == self._activeNav)
			it.text.Text = it.wide
			it.text.Position = UDim2.fromOffset(60, -1)
			it.text.Size = UDim2.new(1, -86, 1, 0)
			it.text.TextXAlignment = Enum.TextXAlignment.Left
		end
		-- V8: PLAY at the foot of the rail column, level with the footer
		if self.playKey then
			self.playKey.AnchorPoint = Vector2.new(0, 1)
			self.playKey.Position = UDim2.fromOffset(M, h - FOOTER_H - 14)
			self.playKey.Size = UDim2.fromOffset(RAIL_W, 82)
			local f = self.playKey:FindFirstChild("SlabFace")
			if f then
				local d = f:FindFirstChild("Disc") :: Frame?
				if d then
					d.Visible = true
					-- PHONE LANDSCAPE (2026-10-11): the build-time sizes, which
					-- the phone rail's playInsides changes
					d.Size = UDim2.fromOffset(46, 46)
					d.Position = UDim2.new(0, 16, 0.5, 0)
				end
				if self.playKeySub then
					self.playKeySub.TextSize = 14
					self.playKeySub.Position = UDim2.new(0, 75, 0, 46)
					self.playKeySub.Size = UDim2.new(1, -84, 0, 18)
				end
				local w = f:FindFirstChild("Word") :: TextLabel?
				if w then
					w.TextSize = 30
					w.Position = UDim2.fromOffset(76, 12)
					w.Size = UDim2.new(1, -86, 0, 34)
					w.TextXAlignment = Enum.TextXAlignment.Left
				end
				if self.playKeySub then self.playKeySub.Visible = true end
			end
		end

		contentX = M + RAIL_W + RAIL_GAP
		contentY = top + TB + 14
		contentW = w - contentX - M
		contentH = h - contentY - FOOTER_H - 10
	end

	self.content.Position = UDim2.fromOffset(contentX, contentY)
	self.content.Size = UDim2.fromOffset(math.max(240, contentW), math.max(200, contentH))

	-- V8: a bare 62-tall header (title + one line) and a gap
	local hasHead = (self.headTitle.Visible or self.headSub.Visible)
	-- PHONE (2026-10-11, seen): on compact the lit nav key already names the
	-- screen, and the header cost SHOP its whole first row of cards. It
	-- stays only where it carries BACK.
	if self.compact and not self.backBtn.Visible then hasHead = false end
	-- PHONE (2026-10-11, seen): 50 on compact, a 24 title on a 30 line and
	-- the 14 sub under it; the body is what a phone is short of.
	local headH = hasHead and (if self.compact then 50 else 76) or 0
	self.head.Visible = hasHead
	self.head.Size = UDim2.new(1, 0, 0, if self.compact then 46 else 62)
	self.headTitle.TextSize = if self.compact then 24 elseif narrow then 28 else 36
	self.headTitle.Size = UDim2.new(1, -150, 0, if self.compact then 30 else 40)
	self.headSub.Position = UDim2.fromOffset(1, if self.compact then 29 else 40)
	self.headSub.Size = UDim2.new(1, -150, 0, if self.compact then 18 else 20)
	self.headSub.TextSize = if self.compact then 14 else 15
	self.body.Position = UDim2.fromOffset(0, headH)
	self.body.Size = UDim2.new(1, 0, 1, -headH)

	self.footer.Size = UDim2.new(1, -M - MR, 0, footH)
	self.footer.Position = UDim2.new(0, M, 1, -footH)
	self.statusRight.Position = UDim2.new(1, -240, 0, if self.compact then 4 else 14)
	-- V8: the status banner rises over the content column, never over PLAY
	self.statusBanner.Position = UDim2.fromOffset(
		if self.phoneRail then PHONE_RAIL_W + PHONE_RAIL_GAP elseif narrow then 0 else RAIL_W + RAIL_GAP, -48)

	-- Hooks get the CONTENT box, not the canvas: a screen cares how much room
	-- it has, not how big the window is.
	local bodyW = math.max(240, contentW)
	local bodyH = math.max(200, contentH) - headH
	for _, fn in ipairs(self._responsive) do
		local ok, err = pcall(fn, narrow, bodyW, bodyH)
		if not ok then
			warn("[Menu] responsive hook failed: " .. tostring(err))
		end
	end
end

function Menu:_watchViewport()
	self.gui:GetAttributeChangedSignal("BS_EmulateViewport"):Connect(function()
		if not self.destroyed then self:_applyCanvas() end
	end)
	-- REAL DEVICE (2026-10-21): the true screen (the None probe), the notch,
	-- Roblox's strip and PlayerGui's emulation can all arrive after the menu
	-- is built; any of them re-fits it
	Screen.onChanged(self.gui, function()
		if not self.destroyed then self:_applyCanvas() end
	end)
	-- (a layout made while the gui was off measured nothing: re-fit on show)
	self.gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		if not self.destroyed and self.gui.Enabled then task.defer(function() self:_applyCanvas() end) end
	end)
	-- PHONE (2026-10-11): the compact top bar lives beside Roblox's buttons
	pcall(function()
		GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(function()
			if not self.destroyed and self.compact then self:_applyCanvas() end
		end)
	end)
	-- V8 tooling: a probe opens a screen ("SHOP", "SHOP:ROBUX" for a tab)
	self.gui:GetAttributeChangedSignal("BS_ShowScreen"):Connect(function()
		local v = self.gui:GetAttribute("BS_ShowScreen")
		if self.destroyed or typeof(v) ~= "string" then return end
		local screen, tab = string.match(v, "^([^:]+):?(.*)$")
		if screen == "PAYDAY" and self.showPayday then
			local mod = script.Parent:FindFirstChild("Payday")
			if mod then self:showPayday((require(mod :: ModuleScript) :: any).sample(tab == "LOST")) end
			return
		end
		if screen == "SHOP" and tab and tab ~= "" then
			self.shopTabB = tab
			self.shopSub = nil
			if self.shopSetTab then self.shopSetTab(tab) end
			self:_buildShopSubs()
		end
		if screen then self:show(screen) end
	end)
	local function watch(cam: Camera?)
		if cam then
			cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
				if not self.destroyed then self:_applyCanvas() end
			end)
		end
	end
	watch(Workspace.CurrentCamera)
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		if self.destroyed then return end
		watch(Workspace.CurrentCamera)
		self:_applyCanvas()
	end)
	self:_applyCanvas()
end

-- ─────────────────────────────────────────────────────────────────────
-- public surface
-- ─────────────────────────────────────────────────────────────────────
function Menu:show(name: string)
	if not self.screens[name] then return end
	for id, frame in pairs(self.screens) do
		frame.Visible = (id == name)
	end
	self.screen = name

	local t = TITLES[name] or { name, "" }
	self.headTitle.Text = t[1]
	self.headSub.Text = t[2]
	-- V8: Home is in the rail, so BACK shows only where it goes somewhere else
	self.backBtn.Visible = (BACK_TO[name] ~= nil and BACK_TO[name] ~= "TITLE")

	-- The title screen is the wordmark's stage; a header here would only
	-- repeat it, and the rail already says where you are.
	self.headTitle.Visible = (name ~= "TITLE")
	self.headSub.Visible = (name ~= "TITLE")

	self:_paintNav()
	self:_paintPlayKey() -- LOBBY ROUTING (2026-10-11): hidden on PLAY / BROWSE / LOBBY
	-- The head collapses on TITLE, so the body has to be re-measured — and
	-- the shop grid has to be re-sized before it is first seen.
	self:_relayout(self.canvasW or 1600, self.canvasH or 900)

	if name == "SHOP" then self:_paintShop() end
	-- S4: a pad's selection lands on the new screen's first control
	if self.gui.Enabled then self:_focusPad() end
end

-- S4: gamepad. The menu is a focus root while it is up (GuiService
-- selection, gold ring from UI/InputHints); B goes back a screen.
function Menu:_focusPad()
	InputHints.focus(self.gui, function()
		local scr = self.screens[self.screen]
		return scr and InputHints.firstButton(scr) or nil
	end)
	ContextActionService:BindActionAtPriority("BS_S4_MenuBack", function(_, st)
		if st ~= Enum.UserInputState.Begin then return Enum.ContextActionResult.Pass end
		if BACK_TO[self.screen] then
			self:back()
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.ButtonB)
end

function Menu:_unfocusPad()
	InputHints.unfocus(self.gui)
	ContextActionService:UnbindAction("BS_S4_MenuBack")
end

function Menu:back()
	local target = BACK_TO[self.screen]
	if target then
		self:show(target)
		self:_fire("navigated", target)
	end
end

function Menu:current(): string
	return self.screen
end

-- Called whenever the menu is (re)opened — on join, and again after a run ends
-- in the single-place build. Forgetting the last lobby is what makes the next
-- server push count as arriving in one, which is what moves the player to the
-- lobby screen instead of stranding them on the title with no way to reach it.
function Menu:resetSession()
	self.lobby = nil
end

function Menu:setProfile(view: any)
	self.profile = view
	if typeof(view) ~= "table" then return end

	-- LOADING STATE (2026-10-11): an unloaded profile has no cash in it; "$0"
	-- read as a wiped save. A dash until the real number arrives.
	if view.loaded ~= true then
		self.cashValue.Text = "—"
		return
	end
	local cash = tonumber(view.cash) or 0
	self.cashValue.Text = Format.money(cash)

	if typeof(view.settings) == "table" then
		local s = view.settings
		if self.sliders then
			if tonumber(s.music) then self.sliders.music.set(tonumber(s.music) :: number) end
			if tonumber(s.sfx) then self.sliders.sfx.set(tonumber(s.sfx) :: number) end
			if tonumber(s.lowFx) and self.sliders.lowFx then self.sliders.lowFx.set(tonumber(s.lowFx) :: number) end -- S4
			if tonumber(s.uiScale) then
				local v = math.clamp(tonumber(s.uiScale) :: number, UI_SCALE_MIN, UI_SCALE_MAX)
				self.sliders.uiScale.set(v)
				self.userScale = v
				self:_applyCanvas()
			end
		end
	end

	if typeof(view.stats) == "table" and self.statCells then
		for key, cell in pairs(self.statCells) do
			local n = tonumber(view.stats[key]) or 0
			cell.label.Text = cell.money and Format.moneyShort(n) or (Format.comma(n) .. (cell.suffix or ""))
		end
	end

	if self.settingsNote then
		self.settingsNote.Text = view.persistent
			and "Settings and Cash are saved to your account."
			-- S1 (2026-10-05): the server's own sentence when the load failed
			or (if typeof(view.saveNotice) == "string" then view.saveNotice
				else "This server cannot reach the data store. Settings and Cash apply for this session only and will not be saved.")
		self.settingsNote.TextColor3 = view.persistent and DIM or WARN
	end
	if self.settingsAbout then
		self.settingsAbout.Text = ("Interface scale %d%%–%d%%. Cash buys cosmetics and nothing else; it never becomes Bank.")
			:format(math.floor(UI_SCALE_MIN * 100), math.floor(UI_SCALE_MAX * 100))
	end

	if self.screen == "SHOP" then self:_paintShop() end
end

-- Which passes this player owns, by sku (from Purchases via MenuController).
function Menu:setRobuxOwned(owned: any)
	local set = {}
	if typeof(owned) == "table" then
		for sku, v in pairs(owned) do
			if v == true then set[tostring(sku)] = true end
		end
	end
	self.robuxOwned = set
	self:_paintFeature() -- V8: THIS WEEK hides once it is yours
	if self.screen == "SHOP" then self:_paintShop() end
end

-- Read back by MenuController when a lobby or a solo run is actually created.
-- One value, whichever picker set it.
function Menu:pendingDifficulty(): string
	return self.pendingDiff or Config.DIFFICULTIES[2].id
end

-- How long a banner stays up. Errors linger longer because the player has to
-- read them and then act; "Looking for open lobbies..." does not need to.
local STATUS_HOLD = { error = 7, warn = 6, good = 4 }
local STATUS_HOLD_DEFAULT = 4

function Menu:setStatus(message: string?, tone: string?)
	-- The text stays white whatever the tone; the bar and the edge carry the
	-- colour. Red body text on navy is exactly the illegible thing this
	-- replaced.
	local colour = ACCENT
	if tone == "warn" then colour = WARN
	elseif tone == "error" then colour = DOWN
	elseif tone == "good" then colour = UP end
	local text = message or ""
	self.status.Text = text
	self.status.TextColor3 = INK
	self.statusBar.BackgroundColor3 = colour
	self.statusEdge.Color = (tone == "error" or tone == "warn") and colour or TONE_EDGE -- OCT6 TONE
	self.statusBanner.Visible = text ~= ""

	self._statusToken = (self._statusToken or 0) + 1
	local token = self._statusToken
	if text ~= "" then
		task.delay(STATUS_HOLD[tone or ""] or STATUS_HOLD_DEFAULT, function()
			if self._statusToken == token then
				self.statusBanner.Visible = false
			end
		end)
	end
end

-- The one line that tells a confused owner at 8am which of the three modes
-- this server is in.
function Menu:setMode(text: string?)
	self.statusRight.Text = text or ""
end

--[[
	The codes panel's own status line.

	Separate from `setStatus` on purpose: the global status line lives in the
	footer and a code result belongs next to the box you typed it into. A
	reply that appears somewhere other than where the question was asked is a
	reply most people never see.
]]
function Menu:setCodeStatus(text: string, good: boolean?)
	if self.shopCodeSay then
		self.shopCodeSay(text, good)
	end
end

function Menu:setBusy(busy: boolean, message: string?)
	if busy then
		self:setStatus(message or "Working...", "info")
	end
end

function Menu:mount(parent: Instance)
	self.gui.Parent = parent
	self.gui.Enabled = true
	-- The viewport is reliable by the time the GUI is mounted, which is not
	-- always true at construction.
	self:_applyCanvas()
	self:_focusPad() -- S4
	InputHints.onSafeChanged(function() self:_applyCanvas() end) -- S4: rotation / notch

	--[[
		Load-order insurance, and it is not theoretical.

		`HUD.client`, `TradingTerminal.client` and this script are separate
		LocalScripts with no PlaceRole guard between them, so all three run in
		the MENU place and the order they finish their WaitForChild chains in
		is not defined. `_setWorldUIVisible` can therefore run BEFORE the gui
		it is trying to switch off exists, and that gui then parents itself in
		at Enabled = true, on top of a menu that already thinks it hid the
		world. Sticky state plus this hook is what makes the suppression
		survive that; without it the bug is simply intermittent instead of
		constant, which is worse.
	]]
	self.worldUIConn = parent.ChildAdded:Connect(function(inst)
		if self.destroyed or self.worldUIOn then return end
		if inst:IsA("ScreenGui") and WORLD_GUIS[inst.Name] then
			inst.Enabled = false
		end
	end)
end

--[[
	Hide everything the WORLD draws while the menu is up.

	This is the fix for *"it doesn't strike me as a menu... it looks like
	something's glitching."* The menu was never the problem. `hudGui` is built
	once at DisplayOrder 5 and nothing ever disabled it, so the whole in-game
	overlay stayed live underneath a DisplayOrder 90 menu: the menu said
	`CASH $0` in the top right while the HUD said `$50,000` in the top left,
	with Heat, the lobby line, the feed and a running day clock all showing
	through. Two UIs at once, disagreeing. No amount of scrim fixes that,
	because the eye reads the contradiction, not the opacity.

	ProximityPrompts are a separate problem with the same symptom: they render
	in their own layer and ignore ScreenGui DisplayOrder completely, so
	`RUB THE BULL` drew on top of the menu. They have to be switched off, not
	covered.

	Owned here rather than in MenuController on purpose: a full-screen modal
	suppressing the surface behind it is the modal's own business, and doing
	it here keeps the change inside one file. The GUI names in `WORLD_GUIS`
	are the coupling — they are the literals in `HUD.client.luau`.

	`TradingTerminal` is deliberately NOT in the set. It is the one client
	root that starts disabled and is opened by a ProximityPrompt, so it can
	never be showing while the menu is up; putting it in the set would make
	the restore pass switch it ON when the menu closes and pop the trading
	overlay open over a player who just pressed START.

	`on` is remembered in `self.worldUIOn` because the mount-time ChildAdded
	hook needs to know the current state: a gui that arrives while the menu
	is up must come up hidden, and one that arrives after it has closed must
	be left alone.
]]
function Menu:_setWorldUIVisible(on: boolean)
	self.worldUIOn = on
	local parent = self.gui.Parent
	if parent then
		for name in pairs(WORLD_GUIS) do
			local g = parent:FindFirstChild(name)
			if g and g:IsA("ScreenGui") then
				g.Enabled = on
			end
		end
	end
	-- A service-level toggle, so it catches every prompt in the place without
	-- this file needing to know where any of them are. PRELIVE (2026-10-22):
	-- through PromptGate, the one ref-counted switch, so the menu coming down
	-- cannot switch prompts back on under an open paycheck or panel.
	if on then PromptGate.release("menu") else PromptGate.hold("menu") end
end

-- Soften the office behind the menu. A Lighting effect, so it blurs the 3D
-- view and leaves every pixel of UI sharp — which is exactly the distinction
-- that makes a translucent panel read as a menu rather than as a glitch.
function Menu:_setBlur(on: boolean)
	if on then
		if not self.blur or not self.blur.Parent then
			local b = Instance.new("BlurEffect")
			b.Name = "BrokeStreetMenuBlur"
			b.Size = 0
			b.Parent = Lighting
			self.blur = b
		end
		TweenService:Create(self.blur, Theme.TWEEN.BASE, { Size = BLUR_SIZE }):Play()
	elseif self.blur and self.blur.Parent then
		local b = self.blur
		TweenService:Create(b, Theme.TWEEN.BASE, { Size = 0 }):Play()
		-- Destroyed rather than left at zero: a stray BlurEffect in Lighting
		-- is the kind of thing that quietly costs frames on a weak device for
		-- the rest of the session.
		task.delay(0.30, function()
			if b and b.Parent and (not self.destroyed) and (not self.gui.Enabled) then
				b:Destroy()
				if self.blur == b then self.blur = nil end
			end
		end)
	end
end

function Menu:setVisible(visible: boolean)
	self.gui.Enabled = visible
	if visible then self:_focusPad() else self:_unfocusPad() end -- S4
	self:_setWorldUIVisible(not visible)
	self:_setBlur(visible)
end

function Menu:destroy()
	self.destroyed = true
	if self.worldUIConn then
		self.worldUIConn:Disconnect()
		self.worldUIConn = nil
	end
	-- Never leave the world switched off behind a menu that no longer exists.
	self:_setWorldUIVisible(true)
	if self.blur then
		self.blur:Destroy()
		self.blur = nil
	end
	self.gui:Destroy()
end

return Menu
