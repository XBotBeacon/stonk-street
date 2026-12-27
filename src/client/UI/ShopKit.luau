--!strict
--[[
	ShopKit — the shop's building blocks, shared by every shop in the game.

	  MENU SHOP   `Menu:_buildShop`. Persistent CASH, cosmetics, Robux passes.
	  DESK SHOP   `UI/DeskShop`. The shared BANK, between days, on a timer.
	  and the one-card surfaces: MoneyCard (the first-purchase card),
	  MachinePanel (the vending machine), MenuRetention (JOIN THE GROUP).

	A card is a card, so everything visual lives here and every shop gets the
	same look by calling the same functions.

	── OCT6 SHOP B (2026-10-06): THE OWNER'S PICKED LOOK ──────────────
	Andrew picked the ROUND-1 "B" shop from docs/mockups (navy grid panel,
	ticker tape, LED money, tilted white-bordered sticker cards, rubber
	stamps). Her words on the flat version before it: "too plain … looks too
	much like AI … it looks bad for it being a Roblox game." What this file
	draws now:

	  * PANELS     navy #0A1226 with a faint #1E2E5C grid, a 4 px near-black
	               #05081A outline, square-ish corners (`gridPanel`, `banner`).
	  * TICKER     a gold tape across the banner's top, scrolling the real
	               catalogue in dark mono caps (`ticker`, `setTicker`).
	  * TITLE      a chunky display face, white with a thick dark stroke.
	  * WALLET     LED readouts: a black box, a grey label, the number in
	               glowing LED green (`led`). Grey the label, never the value.
	  * TABS       a dark segmented bar; the active segment is gold with dark
	               text (`tabs`; `MENU_TABS` + `applyTab` for the menu shop).
	  * FEATURED   a hero card: rising LED line chart, a red rubber STAMP,
	               a Robux button, and a shine sweep (`featured`, `shine`).
	  * STICKERS   every item card: a white border round a coloured plate
	               (colour by category / Robux), a dark outer stroke, a hard
	               drop shadow, and a slight ROTATION that alternates with the
	               card's LayoutOrder ("she specifically loves the rotation").
	               Name in chunky white, a ▲/▼ change line in LED green/red,
	               and a chunky price button with a hard shadow that squashes
	               on press — green for Cash, Robux green for R$.
	  * OWNED      a desaturated plate and a tilted OWNED stamp.
	  * MOTION     hover pops (UIScale), press squashes, the ticker scrolls,
	               the featured card shines. Click/hover sounds via Sfx.

	Every public function keeps its signature and its behaviour: `card`
	still returns (TextButton, set) and `set(value, state, locked, noteText,
	cap)` still means exactly what it meant (see the comment on it), HOW
	strips, MY WARDROBE, the four chip states, Robux vs Cash, contents tiles.

	── SCALE, NOT OFFSET ──────────────────────────────────────────────
	The owner's rule. Everything INSIDE a card, banner, chip, tab bar and
	panel is sized and positioned in Scale. The scale fractions are worked
	out from a logical design height (`fy`), so a 14 px text row gets a row
	that is 14 logical px tall at the design size and grows with the cell.
	Offset is used only for hairlines (1-4 px strokes, grid lines, the
	chart's 3 px line) and padding (the sticker's 4 px white border, inset
	so it is not clipped by a scroller). The outer HEIGHT of a row in a
	vertical list (BANNER_H, SECTION_H, CARD_H, FEATURED_H) is still a
	logical number, because the callers' UIListLayout / UIGridLayout need
	one; every caller sits on a logical 760-tall canvas under one UIScale.

	── TYPE ───────────────────────────────────────────────────────────
	Fixed `TextSize` against that 760-tall canvas, scaled by the caller's
	UIScale (841/760 = 1.107 at her 1393x841 window). TextBounds.Y equals
	TextSize and INCLUDES the UIScale, so the floor here is 14 logical px
	(15.5 px at her window). Nothing in this file is under 14.

	── ROTATION AND CLIPPING ──────────────────────────────────────────
	Roblox does not clip the descendants of a ROTATED GuiObject. The sticker
	rotates, so nothing inside a card relies on ClipsDescendants: every
	single-line label truncates, the description truncates at its box, and
	the halftone/hatch texture (which needs clipping) is not used in cards.
	The banner, section bands, panels and the featured card do not rotate
	and still clip.

	── TEXTURE ────────────────────────────────────────────────────────
	`ShopKit.TEXTURE` still switches off halftone, hatch, grid lines, the
	slow sweep and the shine in one place.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent:WaitForChild("Theme"))
local InputHints = require(script.Parent:WaitForChild("InputHints")) -- S4: touch pads

-- Optional: sounds and config. A shop must still draw if either is missing.
local okSfx, Sfx = pcall(function() return require(script.Parent:WaitForChild("Sfx", 5) :: ModuleScript) end)
local okCfg, Config = pcall(function()
	return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
end)
-- OCT6 ITEM ART: real pictures on the cards (UI/ItemArt); optional like Sfx
local okArt, ItemArt = pcall(function() return require(script.Parent:WaitForChild("ItemArt", 5) :: ModuleScript) end)

local ShopKit = {}

local C = Theme.C

-- Texture master switch. See the header.
ShopKit.TEXTURE = true

-- OCT6 SHOP B: knobs, from Config.SHOP_B (ConfigLate), with fallbacks.
local function knob(key: string, fallback: any): any
	local t = okCfg and (Config :: any).SHOP_B
	local v = t and t[key]
	if v == nil then return fallback end
	return v
end

--[[
	The Robux icon. The owner supplies the real one; until then this is ""
	and `robuxIcon` draws a white diamond out of two Frames in the same
	slot. Set Config.SHOP_B.ROBUX_ICON = "rbxassetid://…" and every price
	button, tab and wallet that shows Robux picks it up.
]]
ShopKit.ROBUX_ICON = tostring(knob("ROBUX_ICON", ""))

-- OCT6 POLISH: the owner's reused icons (Config.UI_ICONS, "OCT6 ICONS";
-- IMAGE ids). "" or missing = keep drawing the fallback.
local function uiIcon(key: string): string
	local t = okCfg and (Config :: any).UI_ICONS
	local v = t and t[key]
	return if typeof(v) == "string" then v else ""
end
ShopKit.uiIcon = uiIcon

-- an icon sticker: an ImageLabel, square, Fit; the caller places it
local function iconImage(parent: Instance, name: string, image: string): ImageLabel
	local img = Instance.new("ImageLabel")
	img.Name = name
	img.BackgroundTransparency = 1
	img.BorderSizePixel = 0
	img.Image = image
	img.ScaleType = Enum.ScaleType.Fit
	img.ZIndex = 7
	img.Parent = parent
	local a = Instance.new("UIAspectRatioConstraint")
	a.AspectRatio = 1
	a.Parent = img
	return img
end

-- ─────────────────────────────────────────────────────────────────────
-- colour
-- ─────────────────────────────────────────────────────────────────────
local function col(key: string, fallback: Color3): Color3
	local v = C and C[key]
	return typeof(v) == "Color3" and v or fallback
end

local INK       = col("INK", Color3.fromRGB(255, 255, 255))
local DIM       = col("DIM", Color3.fromRGB(176, 196, 226))
local FAINT     = Color3.fromRGB(122, 146, 182)
local PANEL     = col("PANEL", Color3.fromRGB(16, 28, 50))
local FIELD     = col("FIELD", Color3.fromRGB(24, 40, 68))
local LINE      = col("LINE", Color3.fromRGB(44, 68, 108))
local ACCENT    = col("ACCENT", Color3.fromRGB(245, 179, 1))
local GOLD_DEEP = col("GOLD_DEEP", Color3.fromRGB(168, 122, 4))
local UP        = col("UP", Color3.fromRGB(46, 204, 64))
local DOWN      = col("DOWN", Color3.fromRGB(231, 76, 60))
local _ = DIM; local _ = LINE

-- OCT6 SHOP B palette (the round-1 "B" mock)
local WHITE      = Color3.fromRGB(255, 255, 255)
local NAVY       = Color3.fromRGB(10, 18, 38)    -- #0A1226 panel
local GRID       = Color3.fromRGB(30, 46, 92)    -- #1E2E5C grid lines
local OUTLINE    = Color3.fromRGB(5, 8, 26)      -- #05081A near-black outline
local LED_BG     = Color3.fromRGB(3, 7, 18)      -- #030712 LED box
local LED_GREEN  = Color3.fromRGB(46, 242, 122)  -- #2EF27A
local LED_RED    = Color3.fromRGB(255, 84, 84)
-- OCT6 TONE (2026-10-07): "too loud". A muted metallic gold, deeper money
-- greens, a calmer stamp green; the rest of the palette unchanged.
local GOLD_HI    = Color3.fromRGB(232, 190, 92)  -- OCT6 TONE (was 255,201,60)
local GOLD_LO    = Color3.fromRGB(196, 150, 60)  -- OCT6 TONE (was 224,154,26)
local CASH_GREEN = Color3.fromRGB(38, 146, 82)    -- OCT6 TONE (was 46,180,86)
local ROBUX_GREEN = Color3.fromRGB(0, 132, 92)    -- OCT6 TONE (was 0,160,104)
local FLOOR_GREEN = Color3.fromRGB(0, 128, 84)
local SLATE      = Color3.fromRGB(52, 64, 98)
local OWNED_GREY = Color3.fromRGB(88, 100, 104)
local STAMP_RED  = Color3.fromRGB(232, 56, 56)
local STAMP_GREEN = Color3.fromRGB(96, 200, 132)   -- OCT6 TONE (was 70,230,120)
local SEG        = Color3.fromRGB(20, 30, 62)    -- an inactive tab segment
-- grey is for LABELS only (the word above a value), never the value
local LABEL      = Color3.fromRGB(150, 168, 204)

-- sticker accent colours, by category.
-- OCT6 POLISH: "too bright". These were full-saturation slabs (hot pink
-- across every STUNTS card). Now deeper jewel tones (~60-70% saturation,
-- darker), and they colour only the ART TILE and a thin band on a navy
-- plate, never the whole card.
local PLATE = {
	GREEN  = Color3.fromRGB(32, 100, 72),    -- OCT6 TONE: deeper, ~50-55% saturation
	GOLD   = Color3.fromRGB(150, 114, 50),
	PURPLE = Color3.fromRGB(82, 64, 128),
	BLUE   = Color3.fromRGB(40, 78, 136),
	PINK   = Color3.fromRGB(124, 58, 92),
}
ShopKit.PLATE = PLATE

-- OCT6 POLISH: the card body (navy, lighter top) and a soft-white sticker rim
local CARD_SEQ = ColorSequence.new(Color3.fromRGB(30, 46, 98), Color3.fromRGB(14, 24, 56))
local STICKER_WHITE = Color3.fromRGB(232, 238, 248)
-- OCT6 TONE: the sticker rim is a quiet silver-blue, not paper white
STICKER_WHITE = Color3.fromRGB(176, 188, 212)
local NAVY_SEQ = ColorSequence.new(Color3.fromRGB(20, 33, 74), Color3.fromRGB(14, 24, 56))

-- ─────────────────────────────────────────────────────────────────────
-- metrics, in logical px against a 760-tall canvas
-- ─────────────────────────────────────────────────────────────────────
ShopKit.CARD_H     = 172   -- OCT6 SHOP B: 156 -> 172 (title row, art + well, a chunky button row)
ShopKit.CARD_MIN_W = 300
ShopKit.SECTION_H  = 42
ShopKit.BANNER_H   = 132   -- OCT6 SHOP B: ticker + title + LED wallet + tab bar
-- OCT6 F5: the HOW strip along the bottom of a card (spec.how). A card with
-- one is CARD_H + HOW_H tall; the menu shop's grid uses that height.
ShopKit.HOW_H      = 26
ShopKit.FEATURED_H = 176   -- OCT6 SHOP B: the hero card

-- the sticker inside its cell: room for the rotation and the drop shadow
local STICKER_W, STICKER_H = 0.95, 0.92
local STICKER_Y = 0.49
local SHADOW_DX, SHADOW_DY = 0.004, 0.014   -- OCT6 TONE: a short soft drop (was 0.012, 0.028)
local BORDER = 3           -- the sticker border (padding, px); OCT6 TONE: 4 -> 3

local TYPE = {
	TITLE   = 20,
	DESC    = 14,
	NOTE    = 14,
	EYEBROW = 14,
	CHIPCAP = 14,
	CHIPVAL = 19,   -- V8
	SECTION = 21,   -- OCT6 POLISH: 20 -> 21
	BANNER  = 34,
	TAPE    = 15,
	TAB     = 17,   -- OCT6 POLISH: 15 -> 17, the tabs are the shop's main control
}

-- ─────────────────────────────────────────────────────────────────────
-- faces
-- ─────────────────────────────────────────────────────────────────────
local OSWALD = "rbxasset://fonts/families/Oswald.json"
local MONO   = "rbxasset://fonts/families/RobotoMono.json"

local function face(path: string, weight: Enum.FontWeight, fallback: Enum.Font): Font
	local ok, f = pcall(function() return Font.new(path, weight) end)
	if ok and f then return f end
	return Font.fromEnum(fallback)
end

-- Sarpanch for the tape when this Roblox build has it, RobotoMono otherwise.
local function tapeFace(): Font
	local has = pcall(function() return (Enum.Font :: any).Sarpanch end)
	if has then
		return face("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Bold, Enum.Font.RobotoMono)
	end
	return face(MONO, Enum.FontWeight.Bold, Enum.Font.RobotoMono)
end

local FACE = {
	BOLD    = face(OSWALD, Enum.FontWeight.Bold, Enum.Font.Oswald),
	MED     = face(OSWALD, Enum.FontWeight.Medium, Enum.Font.Oswald),
	NUM     = face(MONO, Enum.FontWeight.Bold, Enum.Font.RobotoMono),
	BODY    = Font.fromEnum(Enum.Font.Gotham),
	-- OCT6 SHOP B: the chunky display face (titles, names, prices, tabs).
	-- FredokaOne is built in and already used by PromptStyle.
	DISPLAY = Font.fromEnum(Enum.Font.FredokaOne),
	TAPE    = tapeFace(),
}
-- OCT6 TONE (2026-10-07): formal type. Builder Sans Bold for titles, names,
-- prices and tabs; Builder Sans Medium for body and the small lines; the
-- mono stays for numbers and the tape. Keys unchanged (DeskShop and the
-- vending machine read ShopKit.FACE).
do
	local BUILDER = "rbxasset://fonts/families/BuilderSans.json"
	FACE.DISPLAY = face(BUILDER, Enum.FontWeight.Bold, Enum.Font.GothamBold)
	FACE.BODY = face(BUILDER, Enum.FontWeight.Medium, Enum.Font.GothamMedium)
	FACE.MED = face(BUILDER, Enum.FontWeight.Medium, Enum.Font.GothamMedium)
	FACE.TAPE = face(MONO, Enum.FontWeight.Medium, Enum.Font.RobotoMono)
	-- V8 MENU: card B's chunky names and prices
	FACE.HEAVY = face(BUILDER, Enum.FontWeight.ExtraBold, Enum.Font.GothamBlack)
end
ShopKit.FACE = FACE

-- ─────────────────────────────────────────────────────────────────────
-- primitives
-- ─────────────────────────────────────────────────────────────────────

--[[
	Letter-spacing by inserting thin spaces. Kept and exported because other
	screens use it (HowToCard, MachinePanel, DeskShop). The SHOP B look does
	not track its own caps: the handoff calls thin tracked caps the "AI
	minimal" tell, and the chunky face carries the labels instead.
]]
local function track(str: string): string
	local out = {}
	for _, code in utf8.codes(str) do
		if code == 32 then
			table.insert(out, "\u{2002}")
		else
			table.insert(out, utf8.char(code))
			table.insert(out, "\u{2009}")
		end
	end
	return table.concat(out)
end
ShopKit.track = track

local function corner(inst: Instance, r: number?)
	local c = Instance.new("UICorner")
	-- OCT6 TONE: smaller corners (8 px), except deliberate circles (>= 100)
	local px = r or 8
	if px > 8 and px < 100 then px = 8 end
	c.CornerRadius = UDim.new(0, px)
	c.Parent = inst
	return c
end

-- a corner in Scale (a fraction of the shorter side)
local function cornerS(inst: Instance, s: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(s, 0)
	c.Parent = inst
	return c
end

local function stroke(inst: Instance, colour: Color3, thickness: number?, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = colour
	-- OCT6 TONE: thin outlines. 2-3 px asks become 1.5, a 4 px panel edge 2
	local t = thickness or 1
	if t > 1.5 then t = math.clamp(t * 0.5, 1.5, 2) end
	s.Thickness = t
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

-- the dark outline round a glyph (UIStroke on a TextLabel strokes the text)
local function textStroke(lbl: TextLabel | TextButton, thickness: number, colour: Color3?, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.Color = colour or OUTLINE
	s.Thickness = math.min(thickness, 1.5)   -- OCT6 TONE: text strokes 1-1.5 px
	s.Transparency = math.max(transparency or 0, 0.25)
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.Parent = lbl
	return s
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

local function aspect(inst: Instance, ratio: number, dominant: Enum.DominantAxis?)
	local a = Instance.new("UIAspectRatioConstraint")
	a.AspectRatio = ratio
	a.DominantAxis = dominant or Enum.DominantAxis.Height
	a.Parent = inst
	return a
end

-- the vertical bevel every chunky surface gets: full colour on top, darker below
local BEVEL = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(222, 222, 222)),   -- OCT6 TONE: less bevel (was 196)
})
local GOLD_SEQ = ColorSequence.new({
	ColorSequenceKeypoint.new(0, GOLD_HI),
	ColorSequenceKeypoint.new(1, GOLD_LO),
})

local function gradient(inst: Instance, seq: ColorSequence, rotation: number?): UIGradient
	local g = Instance.new("UIGradient")
	g.Color = seq
	g.Rotation = rotation or 90
	g.Parent = inst
	return g
end

--[[
	A run of rich text in INK, for the VALUE inside a grey line.
	Grey the label, never the value — inside one line as much as across two.
	Every ShopKit label has RichText on.
]]
local INK_HEX = "#" .. INK:ToHex()
function ShopKit.ink(str: string): string
	local safe = str:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
	return ('<font color="%s">%s</font>'):format(INK_HEX, safe)
end

local function label(parent: Instance, size: number, str: string, colour: Color3?, f: Font?): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.BorderSizePixel = 0
	t.FontFace = f or FACE.BOLD
	t.TextSize = size
	t.TextColor3 = colour or INK
	t.Text = str
	-- Fixed size, never TextScaled: the canvas UIScale does the scaling.
	t.TextWrapped = false
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextYAlignment = Enum.TextYAlignment.Center
	t.RichText = true
	t.Parent = parent
	return t
end

local function hash(s: string): number
	local h = 5381
	for i = 1, #s do
		h = (h * 33 + string.byte(s, i)) % 2147483647
	end
	return h
end

local function desaturate(c: Color3, k: number): Color3
	local l = c.R * 0.299 + c.G * 0.587 + c.B * 0.114
	return c:Lerp(Color3.new(l, l, l), k)
end

local function tween(inst: Instance, t: number, props: { [string]: any })
	TweenService:Create(inst, TweenInfo.new(t, Enum.EasingStyle.Back, Enum.EasingDirection.Out), props):Play()
end

-- ─────────────────────────────────────────────────────────────────────
-- TEXTURE — halftone, hatch, grid lines
-- ─────────────────────────────────────────────────────────────────────

--[[
	A halftone dot field, denser toward one corner. `cols * rows` Frames,
	used on section bands only (they do not rotate, so they clip). No
	UICorner on the dots: rounding every dot doubled the texture layer's
	instance count when it was measured (41% of the page).
]]
function ShopKit.halftone(parent: GuiObject, opts: any?)
	if not ShopKit.TEXTURE then return end
	local o = opts or {}
	local cols: number = o.cols or 9
	local rows: number = o.rows or 2
	local dot: number = o.dot or 5
	local alpha: number = o.alpha or 0.90
	local colour: Color3 = o.color or ACCENT

	local holder = frame(parent, "Halftone", nil, 1)
	holder.Size = UDim2.fromScale(1, 1)
	holder.ZIndex = (parent.ZIndex or 1)
	holder.ClipsDescendants = true

	for r = 0, rows - 1 do
		for c = 0, cols - 1 do
			local t = ((c / math.max(cols - 1, 1)) + (r / math.max(rows - 1, 1))) * 0.5
			local d = math.max(2, math.floor(dot * (1 - t * 0.7) + 0.5))
			local p = frame(holder, "d", colour, alpha + (1 - alpha) * t * 0.8)
			p.AnchorPoint = Vector2.new(0.5, 0.5)
			p.Size = UDim2.fromOffset(d, d)   -- dots are hairline-sized marks
			p.Position = UDim2.fromScale((c + 0.5) / cols, (r + 0.5) / rows)
		end
	end
	return holder
end

--[[
	The dashed diagonals (Andrew: "the dashing lines look pretty good").
	Strokes are 1.6x the holder's width, so this NEEDS a clipping parent:
	never put it inside a rotated sticker.
]]
function ShopKit.hatch(parent: GuiObject, opts: any?)
	if not ShopKit.TEXTURE then return end
	local o = opts or {}
	local n: number = o.count or 4
	local angle: number = o.angle or -38
	local thick: number = o.thickness or 3
	local alpha: number = o.alpha or 0.88
	local colour: Color3 = o.color or ACCENT

	local holder = frame(parent, "Hatch", nil, 1)
	holder.Size = UDim2.fromScale(1, 1)
	holder.ClipsDescendants = true
	holder.ZIndex = (parent.ZIndex or 1)

	for i = 1, n do
		local s = frame(holder, "h", colour, alpha)
		s.AnchorPoint = Vector2.new(0.5, 0.5)
		s.Rotation = angle
		s.Size = UDim2.new(1.6, 0, 0, thick)
		s.Position = UDim2.fromScale(0.5, (i - 0.5) / n)
		s.ZIndex = holder.ZIndex
	end
	return holder
end

--[[
	OCT6 SHOP B: the faint grid of the "B" panel. `cols` + `rows` 1 px
	hairlines in #1E2E5C, positioned in Scale. A 12x4 grid is 14 Frames.
]]
function ShopKit.gridLines(parent: GuiObject, cols: number?, rows: number?, alpha: number?): Frame?
	if not ShopKit.TEXTURE then return nil end
	local nc, nr = cols or 12, rows or 4
	local a = alpha or 0.35
	local holder = frame(parent, "GridLines", nil, 1)
	holder.Size = UDim2.fromScale(1, 1)
	holder.ZIndex = parent.ZIndex
	for i = 1, nc - 1 do
		local v = frame(holder, "v", GRID, a)
		v.Size = UDim2.new(0, 1, 1, 0)        -- hairline
		v.Position = UDim2.fromScale(i / nc, 0)
		v.ZIndex = holder.ZIndex
	end
	for j = 1, nr - 1 do
		local h = frame(holder, "h", GRID, a)
		h.Size = UDim2.new(1, 0, 0, 1)        -- hairline
		h.Position = UDim2.fromScale(0, j / nr)
		h.ZIndex = holder.ZIndex
	end
	return holder
end

--[[
	OCT6 SHOP B: make any Frame a "B" panel — navy, grid, a 4 px near-black
	outline, square-ish corners. Used on the desk shop's shell. `cornerScale`
	defaults to 0.04 of the shorter side; a big shell wants less.
]]
function ShopKit.gridPanel(f: Frame, cornerScale: number?, cols: number?, rows: number?)
	f.BackgroundColor3 = NAVY
	f.BackgroundTransparency = 0
	cornerS(f, cornerScale or 0.04)
	stroke(f, OUTLINE, 4, 0)
	local g = ShopKit.gridLines(f, cols or 16, rows or 9, 0.4)
	if g then g.Name = "PanelGrid" end
	return f
end

--[[
	The slow gradient sweep (a 20-second navy → deep-gold drift). Unchanged;
	kept for anything that still calls it. The featured card's moving
	highlight is `shine` below.
]]
local GRADIENT_PERIOD = 20

function ShopKit.sweep(target: GuiObject)
	if not ShopKit.TEXTURE then return end
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0.00, PANEL),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(38, 32, 16)),
		ColorSequenceKeypoint.new(0.55, Color3.fromRGB(38, 32, 16)),
		ColorSequenceKeypoint.new(1.00, PANEL),
	})
	g.Offset = Vector2.new(-1, 0)
	g.Parent = target

	local info = TweenInfo.new(GRADIENT_PERIOD, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1, true)
	TweenService:Create(g, info, { Offset = Vector2.new(1, 0) }):Play()
	return g
end

--[[
	OCT6 SHOP B: a shine sweep — a soft white diagonal band that crosses the
	target every `every` seconds. The target must clip (not rotated). One
	Frame and one UIGradient; the loop ends when the target is destroyed.
]]
function ShopKit.shine(target: GuiObject, every: number?): Frame?
	if not ShopKit.TEXTURE then return nil end
	local gap = tonumber(every) or tonumber(knob("SHINE_EVERY", 4.5)) or 4.5
	local s = frame(target, "Shine", WHITE, 0)
	s.AnchorPoint = Vector2.new(0.5, 0.5)
	s.Size = UDim2.fromScale(0.1, 2.2)
	s.Rotation = 18
	s.Position = UDim2.fromScale(-0.15, 0.5)
	s.ZIndex = target.ZIndex + 4
	local g = Instance.new("UIGradient")
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0.72),
		NumberSequenceKeypoint.new(1, 1),
	})
	g.Parent = s
	task.spawn(function()
		while s.Parent do
			s.Position = UDim2.fromScale(-0.15, 0.5)
			TweenService:Create(s, TweenInfo.new(1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
				{ Position = UDim2.fromScale(1.15, 0.5) }):Play()
			task.wait(1.1 + gap)
		end
	end)
	return s
end

-- ─────────────────────────────────────────────────────────────────────
-- ROBUX ICON, STAMP, CHANGE LINE
-- ─────────────────────────────────────────────────────────────────────

--[[
	The Robux icon slot. An ImageLabel named RobuxIcon showing
	ShopKit.ROBUX_ICON; while that is "" (the owner has not supplied the
	icon yet) a white diamond with a dark centre is drawn from two Frames
	inside the same slot, so the swap later is one Config line.
	Square (aspect 1, height-dominant): the caller sets Size and Position.
]]
function ShopKit.robuxIcon(parent: Instance): ImageLabel
	local img = Instance.new("ImageLabel")
	img.Name = "RobuxIcon"
	img.BackgroundTransparency = 1
	img.BorderSizePixel = 0
	img.Image = ShopKit.ROBUX_ICON
	img.ScaleType = Enum.ScaleType.Fit
	img.Parent = parent
	aspect(img, 1)
	if ShopKit.ROBUX_ICON == "" then
		local d = frame(img, "Diamond", WHITE, 0)
		d.AnchorPoint = Vector2.new(0.5, 0.5)
		d.Position = UDim2.fromScale(0.5, 0.5)
		d.Size = UDim2.fromScale(0.66, 0.66)
		d.Rotation = 45
		cornerS(d, 0.2)
		stroke(d, OUTLINE, 1, 0.3)
		local hole = frame(d, "Hole", OUTLINE, 0.2)
		hole.AnchorPoint = Vector2.new(0.5, 0.5)
		hole.Position = UDim2.fromScale(0.5, 0.5)
		hole.Size = UDim2.fromScale(0.4, 0.4)
		cornerS(hole, 0.2)
	end
	return img
end

--[[
	A tilted rubber stamp: coloured border, coloured chunky text, a faint
	tint of the same colour behind. Sized by its height (the caller's
	Size.Y, Scale) and as wide as its word (AutomaticSize X + padding).
	Returns the frame and its label so the word can change in place.
]]
function ShopKit.stamp(parent: Instance, text: string, colour: Color3?, rotation: number?): (Frame, TextLabel)
	local c = colour or STAMP_RED
	local s = frame(parent, "Stamp", c, 0.86)
	s.AutomaticSize = Enum.AutomaticSize.X
	s.Size = UDim2.fromScale(0, 0.2)
	s.Rotation = math.clamp(rotation or -6, -6, 6)   -- OCT6 TONE: a slight lean, not a slap
	s.ZIndex = 6
	cornerS(s, 0.14)
	stroke(s, c, 3, 0.05)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 10), UDim.new(0, 10)   -- padding
	pad.Parent = s
	local l = label(s, 18, text, c, FACE.DISPLAY)
	l.Name = "Word"
	l.AutomaticSize = Enum.AutomaticSize.X
	l.Size = UDim2.fromScale(0, 1)
	l.TextXAlignment = Enum.TextXAlignment.Center
	l.ZIndex = 6
	textStroke(l, 1, OUTLINE, 0.55)
	return s, l
end

--[[
	The ▲/▼ change line on a card and in the ticker. There is no market in
	cosmetics, so this is a straight-faced joke: a fixed figure per item id
	(a hash), the same on the card and on the tape. HOT / NEW / RARE for a
	share of items, a percentage for the rest.
]]
function ShopKit.changeFor(id: string): (string, boolean)
	local h = hash(id)
	local r = h % 7
	if r == 0 then return "▲ HOT", true end
	if r == 1 then return "▲ NEW", true end
	if r == 2 then return "▼ RARE", false end
	local pct = (((h // 11) % 58) + 3) / 10
	local up = ((h // 5) % 4) ~= 0
	return (if up then "▲ " else "▼ ") .. string.format("%.1f%%", pct), up
end

-- ─────────────────────────────────────────────────────────────────────
-- TICKER TAPE
-- ─────────────────────────────────────────────────────────────────────

--[[
	A gold strip with dark mono caps scrolling right-to-left forever. The
	tape is the entry string repeated (at least twice), and one loop moves
	it by exactly half its width, so the seam never shows. The distance is
	a Scale fraction worked out from the two AbsoluteSizes (both include the
	canvas UIScale, so the ratio does not depend on the window).

	Returns the strip and `setEntries({ "MONEY GUN ▲ 4.2%", ... })`.
]]
function ShopKit.ticker(parent: Instance): (Frame, ({ string }) -> ())
	local strip = frame(parent, "Ticker", WHITE, 0)
	strip.ClipsDescendants = true
	strip.Size = UDim2.fromScale(1, 0.2)
	-- OCT6 TONE: a dark terminal tape with muted-gold mono, not a gold slab
	gradient(strip, ColorSequence.new(Color3.fromRGB(12, 20, 44), Color3.fromRGB(6, 11, 28)), 90)
	local edge = frame(strip, "Edge", GOLD_LO, 0.55)
	edge.AnchorPoint = Vector2.new(0, 1)
	edge.Position = UDim2.fromScale(0, 1)
	edge.Size = UDim2.new(1, 0, 0, 2)   -- hairline

	local tape = label(strip, TYPE.TAPE, "", Color3.fromRGB(214, 180, 104), FACE.TAPE)   -- OCT6 TONE
	tape.Name = "Tape"
	tape.RichText = false
	tape.AutomaticSize = Enum.AutomaticSize.X
	tape.Size = UDim2.fromScale(0, 1)
	tape.Position = UDim2.fromScale(0, 0)

	local speed = tonumber(knob("TICKER_PX_S", 70)) or 70
	local tw: Tween? = nil
	local function restart()
		if tw then tw:Cancel() end
		tw = nil
		local w = strip.AbsoluteSize.X
		local half = tape.AbsoluteSize.X / 2
		if w < 2 or half < 2 then return end
		tape.Position = UDim2.fromScale(0, 0)
		local t = TweenService:Create(tape,
			TweenInfo.new(half / speed, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1),
			{ Position = UDim2.fromScale(-half / w, 0) })
		t:Play()
		tw = t
	end
	tape:GetPropertyChangedSignal("AbsoluteSize"):Connect(restart)
	strip:GetPropertyChangedSignal("AbsoluteSize"):Connect(restart)

	local function setEntries(list: { string })
		if #list == 0 then tape.Text = "" return end
		local one = "  " .. table.concat(list, "   ·   ") .. "   ·  "
		local s = one
		while (utf8.len(s) or #s) < 160 do s ..= one end
		tape.Text = s .. s
	end
	return strip, setEntries
end

-- "THE SIGNING BONUS 49 R$" / "MONEY GUN ▲ 4.2%", from the real catalogue
function ShopKit.tickerEntry(name: string, id: string, robuxPrice: any?): string
	local n = string.upper(name)
	if robuxPrice ~= nil then
		return ("%s %s R$"):format(n, tostring(robuxPrice))
	end
	local ch = ShopKit.changeFor(id)
	return ("%s %s"):format(n, ch)
end

-- the menu shop's tape: the Robux rows (with prices) woven into the Cash cosmetics
function ShopKit.catalogueTicker(): { string }
	local out = {}
	if not okCfg then return out end
	local robux = (Config :: any).ROBUX or {}
	local cos = (Config :: any).COSMETICS or {}
	local ri, ci = 1, 1
	while (ri <= #robux or ci <= #cos) and #out < 22 do
		for _ = 1, 3 do
			local c = cos[ci]
			if c then
				table.insert(out, ShopKit.tickerEntry(tostring(c.name or c.id), tostring(c.id)))
				ci += 1
			end
		end
		local r = robux[ri]
		if r then
			table.insert(out, ShopKit.tickerEntry(tostring(r.name or r.sku), tostring(r.sku), r.price or "?"))
			ri += 1
		end
	end
	return out
end

-- replace a banner's tape (the desk shop sells different things)
function ShopKit.setTicker(banner: Instance, entries: { string })
	local strip = banner:FindFirstChild("Ticker")
	local tape = strip and strip:FindFirstChild("Tape")
	if not (tape and tape:IsA("TextLabel")) then return end
	local one = "  " .. table.concat(entries, "   ·   ") .. "   ·  "
	local s = one
	while (utf8.len(s) or #s) < 160 do s ..= one end
	tape.Text = if #entries > 0 then s .. s else ""
end

-- ─────────────────────────────────────────────────────────────────────
-- LED READOUT
-- ─────────────────────────────────────────────────────────────────────

--[[
	A black LED box: the label grey and small at the top, the value big in
	glowing LED green (a second, transparent stroke in the same colour is
	the glow). Returns (box, cap, value).
]]
function ShopKit.led(parent: Instance, capLabel: string, colour: Color3?): (Frame, TextLabel, TextLabel)
	local c = colour or LED_GREEN
	local box = frame(parent, "Wallet", LED_BG, 0)
	cornerS(box, 0.14)
	stroke(box, OUTLINE, 3, 0)
	local inner = frame(box, "Glass", GRID, 0.82)
	inner.Position = UDim2.new(0, 3, 0, 3)          -- padding
	inner.Size = UDim2.new(1, -6, 0.42, -3)
	cornerS(inner, 0.2)

	local cap = label(box, 14, capLabel, LABEL, FACE.MED)
	cap.Name = "Cap"
	cap.Position = UDim2.fromScale(0.06, 0.05)
	cap.Size = UDim2.fromScale(0.88, 0.32)
	cap.TextXAlignment = Enum.TextXAlignment.Right
	cap.TextTruncate = Enum.TextTruncate.AtEnd

	local val = label(box, 26, "—", c, FACE.NUM)
	val.Name = "Value"
	val.RichText = false
	val.Position = UDim2.fromScale(0.06, 0.38)
	val.Size = UDim2.fromScale(0.88, 0.56)
	val.TextXAlignment = Enum.TextXAlignment.Right
	val.TextTruncate = Enum.TextTruncate.AtEnd
	textStroke(val, 2, c, 0.78)   -- the glow
	return box, cap, val
end

-- ─────────────────────────────────────────────────────────────────────
-- PLACEHOLDER ART
-- ─────────────────────────────────────────────────────────────────────

--[[
	Every item needs an icon and none exist yet (docs/ICON_BRIEF.md has the
	prompts). Andrew: "just put placeholders right now. But make the
	placeholders look ... thought out at least." So a glyph family per slot
	built from a few Frames, a hash of the id picking the variant.

	OCT6 SHOP B: a dark navy tile with a dark outline (it sits on a
	coloured sticker plate now), Scale-sized (the caller sets Size and
	Position; default fills the parent), no hatch (the sticker rotates, and
	the hatch needs clipping). When the real icons land, this becomes an
	ImageLabel and nothing else changes.
]]
local TINTS = {
	Color3.fromRGB(255, 201, 60),
	Color3.fromRGB(232, 170, 46),
	Color3.fromRGB(246, 220, 140),
}

local function bar(parent: Instance, tint: Color3, x: number, y: number, w: number, h: number, rot: number?, alpha: number?)
	local b = frame(parent, "g", tint, alpha or 0.08)
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = UDim2.fromScale(x, y)
	b.Size = UDim2.fromScale(w, h)
	b.Rotation = rot or 0
	cornerS(b, 0.25)
	return b
end

local function disc(parent: Instance, tint: Color3, x: number, y: number, d: number, alpha: number?)
	local b = bar(parent, tint, x, y, d, d, 0, alpha)
	cornerS(b, 0.5)
	return b
end

function ShopKit.placeholderArt(parent: Instance, id: string, kind: string?): Frame
	local box = frame(parent, "Art", NAVY, 0.08)
	box.Size = UDim2.fromScale(1, 1)
	cornerS(box, 0.12)
	stroke(box, OUTLINE, 2, 0)

	local h = hash(id)
	local tint = TINTS[(h % #TINTS) + 1]
	local flip = ((h // 7) % 2 == 0) and 1 or -1
	local jog = (((h // 13) % 5) - 2) * 0.03

	local k = tostring(kind or "")
	if k == "tool" then
		bar(box, tint, 0.50 + jog, 0.50, 0.62, 0.11, -34 * flip)
		bar(box, tint, 0.34 + jog, 0.66, 0.20, 0.22, -34 * flip, 0.0)
	elseif k == "outfit" then
		bar(box, tint, 0.38, 0.55, 0.13, 0.62, 16)
		bar(box, tint, 0.62, 0.55, 0.13, 0.62, -16)
		bar(box, tint, 0.50, 0.24, 0.30, 0.10, 0)
	elseif k == "accessory" or k == "neck" or k == "wrist" or k == "waist" then
		disc(box, tint, 0.50 + jog, 0.50, 0.52, 0.06)
		disc(box, NAVY, 0.50 + jog, 0.50, 0.30, 0.0)
	elseif k == "flair" then
		bar(box, tint, 0.50, 0.50, 0.68, 0.30, 0, 0.06)
		bar(box, NAVY, 0.44, 0.45, 0.36, 0.05, 0, 0.1)
		bar(box, NAVY, 0.40, 0.57, 0.24, 0.05, 0, 0.1)
	elseif k == "desk" then
		bar(box, tint, 0.50, 0.74, 0.72, 0.06, 0, 0.06)
		bar(box, tint, 0.50 + jog, 0.52, 0.30, 0.38, 0, 0.08)
		disc(box, tint, 0.50 + jog, 0.30, 0.18, 0.04)
	elseif k == "shelf" then
		bar(box, tint, 0.50, 0.38, 0.74, 0.05, 0, 0.06)
		bar(box, tint, 0.50, 0.70, 0.74, 0.05, 0, 0.06)
		bar(box, tint, 0.38 + jog, 0.27, 0.16, 0.18, 0, 0.08)
		bar(box, tint, 0.60 + jog, 0.29, 0.10, 0.14, 0, 0.1)
	elseif k == "floor" then
		bar(box, tint, 0.50, 0.78, 0.78, 0.05, 0, 0.06)
		bar(box, tint, 0.50 + jog, 0.64, 0.56, 0.16, 0, 0.08)
		bar(box, tint, 0.50 + jog, 0.42, 0.62, 0.04, 0, 0.1)
		bar(box, tint, 0.21 + jog, 0.55, 0.04, 0.30, 0, 0.1)
		bar(box, tint, 0.79 + jog, 0.55, 0.04, 0.30, 0, 0.1)
	elseif k == "stunt" then
		for i = 0, 4 do
			bar(box, tint, 0.50, 0.50, 0.66, 0.07, (i * 36) * flip, 0.08)
		end
		disc(box, NAVY, 0.50, 0.50, 0.26, 0.0)
	else
		-- passes, products and anything unslotted: a stacked bundle
		bar(box, tint, 0.50, 0.66, 0.62, 0.14, 0, 0.04)
		bar(box, tint, 0.50, 0.48, 0.52, 0.12, 0, 0.1)
		bar(box, tint, 0.50, 0.32, 0.42, 0.10, 0, 0.16)
	end

	-- the initials, so a stand-in still identifies itself in a grid of thirty
	local ini = label(box, 14, string.sub(id, 1, 2):upper(), tint, FACE.DISPLAY)
	ini.Name = "Initials"
	ini.TextTransparency = 0.35
	ini.AnchorPoint = Vector2.new(1, 1)
	ini.Position = UDim2.fromScale(0.94, 0.98)
	ini.Size = UDim2.fromScale(0.6, 0.26)
	ini.TextXAlignment = Enum.TextXAlignment.Right
	-- OCT6 LEAD: in a 22 px contents tile the 14 px initials spilled out of a
	-- 5 px box (measured); a stand-in that small is just its shapes
	local function fitInitials()
		-- ASSET PACK (2026-10-24): not over a real picture (a resize re-showed
		-- the initials beside the Signing Bonus icon, measured)
		ini.Visible = box.AbsoluteSize.Y >= 48 and box:GetAttribute("BSItemArt") ~= true
	end
	box:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitInitials)
	fitInitials()

	--[[
		OCT6 ITEM ART: the real picture when there is one (UI/ItemArt: the
		owner's image, the catalog thumbnail, or a ViewportFrame photo of
		the model). The stand-in's shapes go, the tile goes transparent so
		the sticker plate shows through, and BSItemArt tells `set` to fade
		the picture (BSDim) instead of the navy tile. Same Frame returned.
	]]
	if okArt and ItemArt then
		local function real(_pic: GuiObject)
			for _, ch in ipairs(box:GetChildren()) do
				if ch:IsA("GuiObject") and ch.Name ~= "ItemPic" then ch.Visible = false end
				if ch:IsA("UIStroke") then ch.Enabled = false end
			end
			box.BackgroundTransparency = 1
		end
		pcall((ItemArt :: any).attach, box, id, real)
	end

	return box
end

-- ─────────────────────────────────────────────────────────────────────
-- PRICE BUTTON (the "chip")
-- ─────────────────────────────────────────────────────────────────────

--[[
	`currency` is "BANK", "CASH" or "R$", and it is always shown: two of the
	three are both dollars, and the whole two-currency split depends on the
	player never confusing the firm's money with their own.

	OCT6 SHOP B: a chunky button with a hard drop shadow. The box ("Chip",
	transparent) holds `Drop` (the dark shadow) and `Face` (the coloured,
	bevelled button with a UIScale "Squash"). The small currency word sits
	above the value in dark ink (the label); the value is big chunky white
	with a dark stroke. Robux gets the RobuxIcon slot in front of the value.

	`state` re-states the button in place: nothing moves, you learn one place
	to look.
	  nil       priced: green for Cash/Bank, Robux green for R$
	  BUY       a Robux row really on sale: "BUY · R$"
	  FLOOR     a developer product seen from the menu: "ON THE FLOOR"
	  SOON      not on sale: slate, "NOT YET", the value grey
	  OWNED     grey-green, one word
	  EQUIP     green, one word (owned, not worn: click to wear)
	  EQUIPPED  GOLD, one word: the only gold button in the shop
]]
type ChipParts = {
	box: Frame, drop: Frame, face: Frame, grad: UIGradient, squash: UIScale,
	cap: TextLabel, val: TextLabel, icon: ImageLabel, edge: UIStroke,
	row: any?,   -- V8: where layoutRow centres the value (set by paintChip)
}

local chipParts: { [Frame]: ChipParts } = setmetatable({}, { __mode = "k" }) :: any

--[[
	V8 MENU (2026-10-09): card B's price button. A crisp 3D key: a 3-stop
	gloss (green for Cash / Bank, navy for Robux), a 1 px light line along
	the top, a darker lip under it, the value in heavy white with a soft
	drop. The small currency word shows only where two dollars could be
	confused (BANK; a caller's cap override), Robux carries its icon.

	  nil       priced           green ($) / navy gloss (R$)
	  BUY       on sale          the same, Robux icon + price
	  FLOOR     a dev product    deep green, "On the floor"
	  SOON      not on sale      slate, "Not yet"
	  OWNED     yours, nothing to do   dark glass, "Owned"
	  EQUIP     yours, not on    dark glass, "Equip"
	  EQUIPPED  it is on         the V8 active key ("Equipped")
]]
local V8: any = (Theme :: any).V8
local CHIP_FILL: { [string]: any } = {
	cash = "green", robux = "robux", floor = Color3.fromRGB(16, 120, 80), soon = "owned", owned = "owned",
	equip = "owned", equipped = "active",
}

--[[
	Centre the value (and the Robux icon in front of it) as one measured
	pair: icon side = 46% of the key's height, a 6 px gap, the number's
	real width from TextBounds. Re-run when the key or the number resizes.
]]
local function layoutRow(p: any)
	local row = p.row
	if not row or not p.val.Visible then return end
	local W, H = p.face.AbsoluteSize.X, p.face.AbsoluteSize.Y
	local y, hgt = row.y, row.h
	if W < 2 or H < 2 then return end
	local tw = p.val.TextBounds.X
	if row.icon then
		local iconPx = H * hgt * 0.5
		local gap = H * 0.14
		local total = iconPx + gap + tw
		local x0 = math.max((W - total) / 2, 2)
		p.icon.AnchorPoint = Vector2.new(0, 0.5)
		p.icon.Size = UDim2.fromScale(iconPx / W, iconPx / H)
		p.icon.Position = UDim2.fromScale(x0 / W, y + hgt / 2)
		p.val.TextXAlignment = Enum.TextXAlignment.Left
		p.val.Position = UDim2.fromScale((x0 + iconPx + gap) / W, y)
		p.val.Size = UDim2.fromScale(math.max(tw + 4, 8) / W, hgt)
	else
		p.val.TextXAlignment = Enum.TextXAlignment.Center
		p.val.Position = UDim2.fromScale(0.04, y)
		p.val.Size = UDim2.fromScale(0.92, hgt)
	end
end

local function paintChip(p: ChipParts, currency: string, state: string?, capOverride: string?)
	local isR = currency == "R$"
	local one: string? = nil
	local kind: string = if isR then "robux" else "cash"
	local capText: string? = if currency == "BANK" then "BANK" else nil
	if capOverride then capText = capOverride end
	local valColour = INK

	if state == "OWNED" then
		one, kind = "Owned", "owned"
	elseif state == "EQUIP" then
		one, kind = "Equip", "equip"
	elseif state == "EQUIPPED" then
		one, kind = "Equipped", "equipped"
	elseif state == "CLAIM" then     -- V8: CAREER rewards (UI/MenuCareer)
		one, kind = "Claim", "cash"
	elseif state == "CLAIMED" then
		one, kind = "Claimed", "owned"
	elseif state == "LOCKED" then
		one, kind = "Locked", "owned"
	elseif state == "SOON" then
		-- V8: the price, plainly, on a quiet slate key; the card itself
		-- wears a SOON tag (the owner: "I don't know what the 79 means")
		kind, valColour = "soon", Color3.fromRGB(214, 222, 240)
	elseif state == "BUY" then
		capText = capOverride
	elseif state == "FLOOR" then
		kind, capText = "floor", "ON THE FLOOR"
	end

	local fill = CHIP_FILL[kind]
	p.face.BackgroundColor3 = WHITE
	p.face.BackgroundTransparency = if kind == "owned" or kind == "equip" or kind == "soon" then 0.25 else 0
	p.grad.Color = V8.seq(fill)
	local lipC = if kind == "cash" then Color3.fromRGB(11, 90, 44)
		elseif kind == "floor" then Color3.fromRGB(6, 60, 40)
		elseif kind == "robux" then Color3.fromRGB(20, 27, 51)
		elseif kind == "equipped" then V8.ACTIVE[V8.STYLE][3]
		else Color3.fromRGB(10, 16, 32)
	p.drop.BackgroundColor3 = lipC
	p.drop.BackgroundTransparency = if kind == "owned" or kind == "equip" or kind == "soon" then 0.6 else 0
	local ink = if kind == "equipped" then V8.activeInk() else INK
	local hi = p.face:FindFirstChild("Hi")
	if hi and hi:IsA("Frame") then
		hi.BackgroundTransparency = if kind == "owned" or kind == "equip" or kind == "soon" then 0.9 else 0.45
	end
	local valDrop = p.face:FindFirstChild("ValueDrop")
	local capDrop = p.face:FindFirstChild("CapDrop")

	if one then
		p.cap.Text = one
		p.cap.TextColor3 = ink
		p.cap.TextSize = 17
		p.cap.FontFace = FACE.HEAVY
		p.cap.Position = UDim2.fromScale(0.05, 0)
		p.cap.Size = UDim2.fromScale(0.9, 1)
		p.cap.TextXAlignment = Enum.TextXAlignment.Center
		p.cap.TextTransparency = if kind == "owned" then 0.15 else 0
		p.cap.Visible = true
		p.val.Visible = false
		p.icon.Visible = false
		if capDrop and capDrop:IsA("TextLabel") then capDrop.Visible = kind ~= "equipped" end
		if valDrop and valDrop:IsA("TextLabel") then valDrop.Visible = false end
	else
		local hasCap = capText ~= nil and capText ~= ""
		p.cap.Visible = hasCap
		p.cap.Text = capText or ""
		p.cap.TextColor3 = INK
		p.cap.TextSize = TYPE.CHIPCAP
		p.cap.FontFace = FACE.HEAVY
		p.cap.TextTransparency = 0.2
		p.cap.TextXAlignment = Enum.TextXAlignment.Center
		p.cap.Position = UDim2.fromScale(0.06, 0.02)
		p.cap.Size = UDim2.fromScale(0.88, 0.4)
		if capDrop and capDrop:IsA("TextLabel") then capDrop.Visible = false end
		p.val.Visible = true
		p.val.TextColor3 = valColour
		p.val.TextXAlignment = Enum.TextXAlignment.Center
		if valDrop and valDrop:IsA("TextLabel") then valDrop.Visible = state ~= "SOON" end
		p.icon.Visible = isR
		p.row = { y = (if hasCap then 0.38 else 0.0), h = (if hasCap then 0.6 else 1.0), icon = isR }
		layoutRow(p)
	end
	p.edge.Enabled = false
end

function ShopKit.chip(parent: Instance, currency: string, value: string, state: string?): (Frame, TextLabel, TextLabel)
	local box = frame(parent, "Chip", nil, 1)
	box.AnchorPoint = Vector2.new(1, 1)
	box.Size = UDim2.fromScale(0.42, 0.25)
	box.Position = UDim2.fromScale(1, 1)
	box.ZIndex = 3

	-- the lip: the darker key showing under the face
	local drop = frame(box, "Drop", Color3.fromRGB(11, 90, 44), 0)
	drop.Position = UDim2.fromScale(0, 0.1)
	drop.Size = UDim2.fromScale(1, 0.9)
	drop.ZIndex = 3
	cornerS(drop, 0.26)

	local faceF = frame(box, "Face", WHITE, 0)
	faceF.Size = UDim2.fromScale(1, 0.9)
	faceF.ZIndex = 4
	cornerS(faceF, 0.26)
	local edge = stroke(faceF, OUTLINE, 1, 0)
	edge.Enabled = false
	local grad = gradient(faceF, V8.seq("green"), 90)
	local squash = Instance.new("UIScale")
	squash.Name = "Squash"
	squash.Parent = faceF
	-- the 1 px light line along the top
	local hi = frame(faceF, "Hi", WHITE, 0.45)
	hi.Position = UDim2.new(0.08, 0, 0, 1)
	hi.Size = UDim2.new(0.84, 0, 0, 1)
	hi.ZIndex = 5

	local cap = label(faceF, TYPE.CHIPCAP, currency, INK, FACE.HEAVY)
	cap.Name = "Cap"
	cap.ZIndex = 6
	cap.RichText = false
	cap.TextTruncate = Enum.TextTruncate.AtEnd
	local capDrop = Theme.textDrop(cap, 1, Color3.fromRGB(0, 40, 20), 0.6)
	capDrop.Name = "CapDrop"
	capDrop.ZIndex = 5

	local val = label(faceF, TYPE.CHIPVAL, value, INK, FACE.HEAVY)
	val.Name = "Value"
	val.ZIndex = 6
	val.RichText = false
	-- V8: never truncated. layoutRow sizes the box from TextBounds, and a
	-- truncated label reports the width of its "...": a narrow first box
	-- stayed narrow and the price vanished (the snack's "5").
	val.TextTruncate = Enum.TextTruncate.None
	local valDrop = Theme.textDrop(val, 1, Color3.fromRGB(0, 40, 20), 0.5)
	valDrop.Name = "ValueDrop"
	valDrop.ZIndex = 5

	local icon = ShopKit.robuxIcon(faceF)
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Position = UDim2.fromScale(0.1, 0.5)
	icon.Size = UDim2.fromScale(0.22, 0.46)
	icon.ZIndex = 6
	for _, d in ipairs(icon:GetDescendants()) do
		if d:IsA("GuiObject") then d.ZIndex = 6 end
	end

	local p: ChipParts = {
		box = box, drop = drop, face = faceF, grad = grad, squash = squash,
		cap = cap, val = val, icon = icon, edge = edge,
	}
	chipParts[box] = p
	paintChip(p, currency, state, nil)
	faceF:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() layoutRow(p) end)
	val:GetPropertyChangedSignal("TextBounds"):Connect(function() layoutRow(p) end)
	task.defer(layoutRow, p)
	return box, cap, val
end

-- press feedback for any chip built above: squash and sink onto the shadow
local function chipPress(box: Frame?, down: boolean)
	local p = box and chipParts[box]
	if not p then return end
	local info = TweenInfo.new(if down then 0.06 else 0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(p.face, info, { Position = UDim2.fromScale(0, if down then 0.1 else 0) }):Play()
	TweenService:Create(p.squash, info, { Scale = if down then 0.94 else 1 }):Play()
end

--[[
	Hover pops, press squashes. `pop` is the UIScale on the visible body
	(the sticker, not the layout cell, so the grid never reflows); `chip`
	is the price button to sink on press. A card with BSLocked does not pop.
]]
local HOVER = tonumber(knob("HOVER_SCALE", 1.035)) or 1.035
local PRESS = tonumber(knob("PRESS_SCALE", 0.96)) or 0.96

function ShopKit.pressable(btn: GuiButton, pop: UIScale?, chip: Frame?)
	local hovering = false
	btn.MouseEnter:Connect(function()
		if btn:GetAttribute("BSLocked") then return end
		hovering = true
		if pop then tween(pop, 0.16, { Scale = HOVER }) end
	end)
	btn.MouseLeave:Connect(function()
		hovering = false
		if pop then tween(pop, 0.18, { Scale = 1 }) end
		chipPress(chip, false)
	end)
	btn.MouseButton1Down:Connect(function()
		if btn:GetAttribute("BSLocked") then return end
		if pop then TweenService:Create(pop, TweenInfo.new(0.06), { Scale = PRESS }):Play() end
		chipPress(chip, true)
	end)
	btn.MouseButton1Up:Connect(function()
		if pop then tween(pop, 0.16, { Scale = if hovering then HOVER else 1 }) end
		chipPress(chip, false)
	end)
	if okSfx and Sfx and (Sfx :: any).attach then
		pcall((Sfx :: any).attach, btn)
	end
end

-- ─────────────────────────────────────────────────────────────────────
-- SECTION HEADER
-- ─────────────────────────────────────────────────────────────────────

--[[
	A full-width dark band: a gold tab on the left, the title in the chunky
	face with a dark stroke, the one line saying what the section costs on
	the right (white: it is copy, not a label), and a gold rule under it.
]]
--[[
	OCT6 POLISH: the owner called the old band (flat dark bar, halftone,
	gold underline) the "old" style next to the sticker cards. It is now
	the menu's one panel language: a navy slab (lighter top, 3 px dark
	outline, 1 px highlight, hard 4 px shadow) with a gold tab on the left.
	Same signature, same returned Frame, same SECTION_H.
]]
function ShopKit.sectionHeader(parent: Instance, title: string, sub: string?): Frame
	-- V8 MENU (2026-10-09): no band. The mock lets the cards carry the page;
	-- a section is its name in heavy white and, on the right, one quiet line.
	-- Same signature, same returned Frame, same SECTION_H.
	local band = frame(parent, "Section", nil, 1)
	band.Size = UDim2.new(1, 0, 0, ShopKit.SECTION_H)

	local face = frame(band, "Face", nil, 1)
	face.Size = UDim2.fromScale(1, 1)

	local t = label(face, TYPE.SECTION, title, INK, FACE.HEAVY)
	t.Name = "Title"
	t.RichText = false
	t.Position = UDim2.new(0, 2, 0, 0)
	t.Size = UDim2.new(1, -4, 1, 0)
	t.TextTruncate = Enum.TextTruncate.AtEnd
	t.TextSize = 20

	if sub and #sub > 0 then
		t.Size = UDim2.new(0.5, -4, 1, 0)
		local s = label(face, TYPE.NOTE + 1, sub, LABEL, FACE.BODY)
		s.Name = "Sub"
		s.TextTransparency = 0
		s.Position = UDim2.fromScale(0.5, 0)
		s.Size = UDim2.new(0.5, -4, 1, 0)
		s.TextXAlignment = Enum.TextXAlignment.Right
		s.TextTruncate = Enum.TextTruncate.AtEnd
	end

	return band
end

-- ─────────────────────────────────────────────────────────────────────
-- BANNER
-- ─────────────────────────────────────────────────────────────────────

--[[
	The shop's own header, the "B" panel in one strip:

	  ┌ gold ticker tape, scrolling the catalogue ───────────────────┐
	  │ THE SHOP                                  ┌ LED ─ YOUR CASH ┐ │
	  │ Earned by surviving days.                 │       $12,400   │ │
	  │ [ ALL ][ PASSES ][ WEAR ][ DESK ][ STUNTS ] (TabSlot)         │
	  └──────────────────────────────────────────────────────────────┘

	The balance is the biggest number on the screen on purpose: in the desk
	shop it is the firm's whole Bank, the pool the quota is measured
	against. Returns (banner, value label, sub label) as before. The tab
	bar goes into the "TabSlot" frame via ShopKit.tabs(banner, …); a banner
	with no tabs just has an empty row. The tape starts with the menu
	catalogue; ShopKit.setTicker(banner, entries) replaces it.
]]
function ShopKit.banner(parent: Instance, title: string, capLabel: string, sub: string?): (Frame, TextLabel, TextLabel)
	local H = ShopKit.BANNER_H
	local function fy(px: number): number return px / (H - 8) end

	local b = frame(parent, "Banner", NAVY, 0)
	-- inset by the 4 px outline so a scroller's clip does not eat it
	b.Position = UDim2.new(0, 4, 0, 4)
	b.Size = UDim2.new(1, -8, 1, -8)
	b.ClipsDescendants = true
	cornerS(b, 0.06)
	stroke(b, OUTLINE, 4, 0)
	ShopKit.gridLines(b, 14, 4, 0.3)

	local strip, setEntries = ShopKit.ticker(b)
	strip.Size = UDim2.fromScale(1, fy(24))
	setEntries(ShopKit.catalogueTicker())
	-- CORNERS (2026-10-18): the tape runs along the banner's rounded top
	-- edge; square, its top corners showed 2-3 px past the outline over the
	-- 4 px stroke (UiCorners). Its fill now follows the banner's corner.
	Theme.cornerFill(strip, b, "top")

	local t = label(b, TYPE.BANNER, title, INK, FACE.DISPLAY)
	t.Name = "Title"
	t.RichText = false
	t.Position = UDim2.fromScale(0.02, fy(30))
	t.Size = UDim2.fromScale(0.6, fy(40))
	t.TextTruncate = Enum.TextTruncate.AtEnd
	textStroke(t, 3)

	local subLbl = label(b, TYPE.NOTE, sub or "", INK, FACE.BODY)
	subLbl.Name = "Sub"
	subLbl.TextTransparency = 0.08
	subLbl.Position = UDim2.fromScale(0.02, fy(70))
	subLbl.Size = UDim2.fromScale(0.6, fy(18))
	subLbl.TextTruncate = Enum.TextTruncate.AtEnd

	local wallet, _cap, val = ShopKit.led(b, capLabel)
	wallet.AnchorPoint = Vector2.new(1, 0)
	wallet.Position = UDim2.fromScale(0.985, fy(30))
	wallet.Size = UDim2.fromScale(0.32, fy(58))

	local slot = frame(b, "TabSlot", nil, 1)
	slot.Position = UDim2.fromScale(0.012, fy(94))
	slot.Size = UDim2.fromScale(0.976, fy(28))

	return b, val, subLbl
end

-- ─────────────────────────────────────────────────────────────────────
-- TABS
-- ─────────────────────────────────────────────────────────────────────

--[[
	A segmented bar: dark segments, the active one gold with dark text.
	`list` = { { id, label, icon? } }; icon "robux" draws the Robux slot,
	any other non-empty string is an image id. Put it in a banner (it finds
	the banner's TabSlot) or in any frame (it fills it). The first tab is
	active. Returns (bar, setActive(id)); `onPick(id)` runs on a click.
]]
function ShopKit.tabs(parent: Instance, list: { any }, onPick: (string) -> ()): (Frame, (string) -> ())
	local slot = parent:FindFirstChild("TabSlot") or parent
	-- V8: a recessed glass tray (the mock's inset shadow is a darker fill
	-- and a faint light line along the bottom)
	local bar = frame(slot, "Tabs", Color3.fromRGB(8, 12, 26), 0.35)
	bar.Size = UDim2.fromScale(1, 1)
	cornerS(bar, 0.28)
	do
		local e = stroke(bar, WHITE, 1, 0.93)
		e.Name = "TrayEdge"
	end
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 5), UDim.new(0, 5)   -- padding
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 5), UDim.new(0, 5)
	pad.Parent = bar
	local lay = Instance.new("UIListLayout")
	lay.FillDirection = Enum.FillDirection.Horizontal
	lay.SortOrder = Enum.SortOrder.LayoutOrder
	lay.Padding = UDim.new(0.006, 0)
	lay.Parent = bar

	local n = math.max(#list, 1)
	local segs: { [string]: { b: TextButton, g: UIGradient, l: TextLabel } } = {}
	local function setActive(id: string)
		local V8: any = (Theme :: any).V8
		for k, s in pairs(segs) do
			local on = k == id
			-- V8: the picked tab is the active key (white glass / sky / a lit
			-- navy key); the rest are words on the tray
			s.b.BackgroundColor3 = WHITE
			s.b.BackgroundTransparency = if on then 0 else 1
			s.g.Color = V8.seq("active")
			s.g.Enabled = on
			s.l.TextColor3 = if on then V8.activeInk() else Color3.fromRGB(195, 205, 230)
			local st = s.l:FindFirstChildOfClass("UIStroke")
			if st then st.Enabled = false end
			local edge = s.b:FindFirstChild("ToneEdge")
			if edge and edge:IsA("UIStroke") then
				-- C's key gets its light edge; A / B a thin lip line
				edge.Color = if V8.STYLE == "C" then Color3.fromRGB(159, 210, 255) else V8.ACTIVE[V8.STYLE][3]
				edge.Transparency = if V8.STYLE == "C" then 0.3 else 0.75
				edge.Enabled = on
			end
			s.b:SetAttribute("Active", on)
		end
	end

	for i, t in ipairs(list) do
		local id = tostring(t.id)
		local b = Instance.new("TextButton")
		b.Name = "Tab_" .. id
		b.AutoButtonColor = false
		b.Text = ""
		b.BorderSizePixel = 0
		b.BackgroundColor3 = SEG
		b.LayoutOrder = i
		b.Size = UDim2.fromScale(1 / n - 0.006, 1)
		b.Parent = bar
		cornerS(b, 0.3)
		local g = gradient(b, GOLD_SEQ, 90)
		g.Enabled = false
		do   -- OCT6 TONE: the active tab's gold hairline
			local te = stroke(b, GOLD_LO, 1, 0)
			te.Name = "ToneEdge"
			te.Enabled = false
		end
		local pop = Instance.new("UIScale")
		pop.Parent = b

		local hasIcon = t.icon ~= nil and tostring(t.icon) ~= ""
		local l = label(b, 15, tostring(t.label or id), INK, FACE.HEAVY)   -- V8: heavy small caps
		l.Name = "Label"
		l.RichText = false
		l.Size = UDim2.fromScale(1, 1)
		l.TextXAlignment = Enum.TextXAlignment.Center
		l.TextTruncate = Enum.TextTruncate.AtEnd
		textStroke(l, 1.5).Enabled = false
		if hasIcon then
			local icon: ImageLabel
			if t.icon == "robux" then
				icon = ShopKit.robuxIcon(b)
			else
				icon = Instance.new("ImageLabel")
				icon.Name = "Icon"
				icon.BackgroundTransparency = 1
				icon.Image = tostring(t.icon)
				icon.ScaleType = Enum.ScaleType.Fit
				icon.Parent = b
				aspect(icon, 1)
			end
			icon.AnchorPoint = Vector2.new(0, 0.5)
			icon.Position = UDim2.fromScale(0.06, 0.5)
			icon.Size = UDim2.fromScale(0.3, 0.7)
			l.Position = UDim2.fromScale(0.16, 0)
			l.Size = UDim2.fromScale(0.82, 1)
			-- PHONE (2026-10-11, measured): on a 667-wide phone the tab is
			-- ~80 px and the Robux mark ran 5 px into "PASSES". The word is
			-- the label; the mark goes when there is no room for both.
			local function fit()
				local tx = l.AbsolutePosition.X + (l.AbsoluteSize.X - l.TextBounds.X) / 2
				icon.Visible = icon.AbsolutePosition.X + icon.AbsoluteSize.X <= tx + 1
			end
			b:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
			l:GetPropertyChangedSignal("TextBounds"):Connect(fit)
		end
		segs[id] = { b = b, g = g, l = l }
		ShopKit.pressable(b, pop, nil)
		b.MouseButton1Click:Connect(function()
			setActive(id)
			onPick(id)
		end)
	end
	if list[1] then setActive(tostring(list[1].id)) end
	return bar, setActive
end

--[[
	The menu shop's tabs, and which tab a menu section belongs to. The menu
	remembers each section as { wrap, kind } (Menu.shopSections); the Cash
	slot sections all have kind "cash", so the slot is found by its title
	(wrap.Name is "Sec_" .. the slot label) in Config.COSMETIC_SLOTS.
]]
ShopKit.MENU_TABS = {
	{ id = "ALL", label = "ALL" },
	{ id = "WEAR", label = "WEAR" },
	{ id = "DESK", label = "DESK" },
	{ id = "STUNTS", label = "STUNTS" },
	-- OCT6 POLISH: the gold star ticket when Config.UI_ICONS.TAB_PASSES is set
	-- (V8: last, as in the mock)
	{ id = "ROBUX", label = "PASSES", icon = if uiIcon("TAB_PASSES") ~= "" then uiIcon("TAB_PASSES") else "robux" },
}

function ShopKit.menuTabOf(sec: any): string
	local kind = tostring(sec.kind or "cash")
	if kind == "robux" or kind == "suits" or kind == "loadouts" or kind == "plate" then return "ROBUX" end
	if kind == "group" then return "WEAR" end   -- OCT6 POLISH: the group lanyard is worn round the neck
	local title = string.upper(string.sub(tostring(sec.wrap and sec.wrap.Name or ""), 5))
	local slots = okCfg and (Config :: any).COSMETIC_SLOTS or {}
	for _, sl in ipairs(slots) do
		if string.upper(tostring(sl.label or sl.kind)) == title then
			if sl.kind == "stunt" then return "STUNTS" end
			return if sl.worn then "WEAR" else "DESK"
		end
	end
	return "DESK"
end

--[[
	Apply a menu tab ON TOP of whatever already set the sections' Visible
	(the MY WARDROBE view): it only ever hides. ALL changes nothing.
	`extras` (the codes panel, the nameplate) belong to ALL only.
]]
function ShopKit.applyTab(sections: { any }, tab: string?, extras: { any }?)
	if tab == nil or tab == "ALL" then return end
	for _, sec in ipairs(sections) do
		if sec.wrap and ShopKit.menuTabOf(sec) ~= tab then
			sec.wrap.Visible = false
		end
	end
	for _, e in ipairs(extras or {}) do
		if typeof(e) == "Instance" and e:IsA("GuiObject") then e.Visible = false end
	end
end

-- ─────────────────────────────────────────────────────────────────────
-- THE CARD (a sticker)
-- ─────────────────────────────────────────────────────────────────────

export type CardSpec = {
	id: string,
	title: string,
	desc: string?,
	note: string?,
	eyebrow: string?,
	kind: string?,
	currency: string,
	value: string,
	state: string?,
	contents: { { id: string, label: string } }?,
	onClick: (() -> ())?,
	-- L3a (2026-10-04): a second, smaller action bottom-left, in place of
	-- the eyebrow (the loadout cards' SAVE OVER). Hidden until shown with
	-- card:FindFirstChild("Alt", true).Visible.
	alt: { text: string, onClick: () -> () }?,
	-- OCT6 F5: WHERE / HOW you use it, one line along the bottom: `cap` is
	-- the grey label, `text` the white value. The card grows by HOW_H.
	how: { cap: string, text: string }?,
	-- OCT6 SHOP B (optional): the plate colour ("GREEN", "GOLD", "PURPLE",
	-- "BLUE", "PINK") and the change line ("▲ HOT"); both default sensibly.
	plate: string?,
	change: string?,
	-- OCT6 POLISH (optional): a corner ribbon on the art ("NEW" / "HOT" /
	-- "RARE"), only where it is TRUE. Also read from
	-- Config.MENU_POLISH.RIBBONS[id]. Nothing is invented.
	ribbon: string?,
	-- V8 MENU (optional): "tall" = card B (the menu shop); nil = the wide card
	layout: string?,
}

-- the accent colour: by Robux, desk-shop half, or cosmetic slot
local function plateOf(spec: CardSpec): Color3
	if spec.plate and PLATE[spec.plate] then return PLATE[spec.plate] end
	if spec.currency == "R$" then return PLATE.GOLD end
	local eb = string.upper(tostring(spec.eyebrow or ""))
	if eb == "SHADY" then return PLATE.PURPLE end
	if eb == "CLEAN" then return PLATE.BLUE end
	local k = tostring(spec.kind or "")
	if k == "outfit" then return PLATE.PURPLE end
	-- OCT6 POLISH: worn pieces and stunts no longer share one pink
	if k == "accessory" or k == "neck" or k == "wrist" or k == "waist" then return PLATE.GOLD end
	if k == "stunt" then return PLATE.PINK end
	if k == "tool" then return PLATE.BLUE end
	if k == "flair" then return PLATE.GOLD end
	if k == "desk" or k == "shelf" or k == "floor" then return PLATE.GREEN end
	local pick = { PLATE.GREEN, PLATE.BLUE, PLATE.PURPLE }
	return pick[(hash(spec.id) % #pick) + 1]
end

--[[
	OCT6 POLISH: "a category should not be a wall of one colour". Each item
	nudges its category's hue and value a little (a hash of its id), so a row
	of stunts reads as a family of rose tones, not one slab repeated.
]]
local function jitter(c: Color3, id: string): Color3
	local h, s, v = c:ToHSV()
	local k = hash(id)
	h = (h + (((k % 5) - 2) * 0.014)) % 1
	v = math.clamp(v * (0.92 + ((k // 5) % 4) * 0.035), 0, 1)
	return Color3.fromHSV(h, s, v)
end

local function tileSeq(c: Color3): ColorSequence
	return ColorSequence.new(c:Lerp(WHITE, 0.06), c:Lerp(OUTLINE, 0.28))   -- OCT6 TONE: less bevel
end

-- OCT6 POLISH: the fake ▲ % line belongs to market-ish things only (the
-- desk shop's Bank items, or a caller that passes `change`), never cosmetics
local function marketish(spec: CardSpec): boolean
	return (spec.change ~= nil and #spec.change > 0) or spec.currency == "BANK"
end

local function ribbonOf(spec: CardSpec): string?
	if typeof(spec.ribbon) == "string" and #spec.ribbon > 0 then return spec.ribbon end
	local P = okCfg and (Config :: any).MENU_POLISH
	local r = P and typeof(P.RIBBONS) == "table" and P.RIBBONS[spec.id]
	return if typeof(r) == "string" and #r > 0 then r else nil
end

local ROT_MIN = tonumber(knob("ROTATION_MIN", 0.8)) or 0.8
local ROT_MAX = tonumber(knob("ROTATION_MAX", 1.8)) or 1.8
-- OCT6 TONE: the owner liked a SLIGHT tilt in the shop; never past 0.8 deg
ROT_MAX = math.min(ROT_MAX, 0.8)
ROT_MIN = math.min(ROT_MIN, ROT_MAX)

-- ─────────────────────────────────────────────────────────────────────
-- V8 MENU (2026-10-09): CARD B, the tall sticker the owner approved
-- ("B is nice", docs/mockups/menu_v5.html .cB, menu_v8.html)
-- ─────────────────────────────────────────────────────────────────────
--[[
	  ╭──────────────────────╮   a white rim, a slight tilt
	  │ NEW╮   ✦             │   a bright clean 3-stop plate in the
	  │    (  the item  )    │   category's colour, a soft glow behind
	  │   ░ sunburst ░       │   the item, the owner's soft sunburst and
	  │     IN YOUR HAND     │   halftone, one sparkle
	  │    FLEX Money Gun    │   the name, heavy white with a soft drop
	  │    [  $25,000  ]     │   the price key (green $ / navy R$)
	  │ [WEAR IT] Press G…   │   the HOW strip (where you use it)
	  ╰──────────────────────╯

	Same contract as ShopKit.card: returns (cell, set) and `set` means
	exactly what it means there. A caller asks for it with
	spec.layout = "tall" (the menu shop). Every number below is a design
	px against the plate's height, turned into Scale with `fy`; the
	textures are cropped with ImageRectOffset (a rotated frame does not
	clip its children, so nothing may overflow the plate).
]]
ShopKit.TALL_H = 246        -- a tall card without a HOW strip
ShopKit.TALL_HOW_H = 34     -- what a HOW strip adds
ShopKit.TALL_MIN_W = 196

local BRIGHT: { [string]: { Color3 } } = {
	GREEN  = { Color3.fromRGB(75, 224, 138), Color3.fromRGB(31, 163, 90), Color3.fromRGB(14, 106, 57) },
	GOLD   = { Color3.fromRGB(255, 215, 119), Color3.fromRGB(231, 169, 44), Color3.fromRGB(156, 100, 18) },
	PURPLE = { Color3.fromRGB(169, 139, 255), Color3.fromRGB(107, 72, 216), Color3.fromRGB(58, 35, 144) },
	BLUE   = { Color3.fromRGB(127, 190, 255), Color3.fromRGB(58, 132, 230), Color3.fromRGB(26, 76, 156) },
	PINK   = { Color3.fromRGB(255, 143, 192), Color3.fromRGB(224, 69, 138), Color3.fromRGB(154, 30, 90) },
}
ShopKit.BRIGHT = BRIGHT

-- which BRIGHT plate a card gets (the same rules as plateOf)
local function plateKey(spec: CardSpec): string
	if spec.plate and BRIGHT[spec.plate] then return spec.plate end
	if spec.currency == "R$" then return "PURPLE" end
	local eb = string.upper(tostring(spec.eyebrow or ""))
	if eb == "SHADY" then return "PURPLE" end
	if eb == "CLEAN" then return "BLUE" end
	local k = tostring(spec.kind or "")
	if k == "outfit" then return "PURPLE" end
	if k == "accessory" or k == "neck" or k == "wrist" or k == "waist" or k == "flair" then return "GOLD" end
	if k == "stunt" then return "PINK" end
	if k == "tool" then return "GREEN" end
	if k == "desk" or k == "shelf" or k == "floor" then return "BLUE" end
	local pick = { "GREEN", "BLUE", "PURPLE" }
	return pick[(hash(spec.id) % #pick) + 1]
end
ShopKit.plateKey = plateKey

local function plateSeq(cols: { Color3 }, k: number?): ColorSequence
	-- k: 0 = full colour, 1 = fully greyed (owned) ; the mock's
	-- `saturate(.5) brightness(.85)` is k = 0.5 with a 15% darken
	local function f(c: Color3): Color3
		if not k or k <= 0 then return c end
		return desaturate(c, k):Lerp(Color3.fromRGB(40, 52, 84), k * 0.25)   -- greyed toward navy, not mud
	end
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, f(cols[1])),
		ColorSequenceKeypoint.new(0.55, f(cols[2])),
		ColorSequenceKeypoint.new(1, f(cols[3])),
	})
end

--[[
	A texture layer cropped to its parent: the image is drawn `sizeW` x the
	parent's WIDTH, centred at (cx, cy) in the parent's fractions, and only
	the part over the parent shows (ImageRectOffset / ImageRectSize). `src`
	is the source image's side in px (the owner's PNGs are square).
]]
local function texCrop(parent: GuiObject, key: string, src: number, cx: number, cy: number, sizeW: number, alpha: number): ImageLabel?
	return (Theme :: any).textureCrop(parent, key, src, cx, cy, sizeW, alpha)
end
ShopKit.texCrop = texCrop

local function tallCard(parent: Instance, spec: CardSpec): (TextButton, (string?, string?, boolean?, string?, string?) -> ())
	local hasHow = spec.how ~= nil and typeof(spec.how.text) == "string" and #spec.how.text > 0
	local cardH = ShopKit.TALL_H + (if hasHow then ShopKit.TALL_HOW_H else 0)
	local SW, SH = 0.95, 0.95                 -- the sticker inside its cell (room for the tilt)
	local RIM = 3
	local plateH = cardH * SH - RIM * 2
	local function fy(px: number): number return px / plateH end
	local PIC_Y, PIC_H = 10, 104
	local EB_Y, NAME_Y, PRICE_Y, PRICE_H = 120, 138, 172, 38
	local HOW_Y = 222

	local b = Instance.new("TextButton")
	b.Name = spec.id
	b.AutoButtonColor = false
	b.Text = ""
	b.BackgroundTransparency = 1
	b.BorderSizePixel = 0
	b.Size = UDim2.new(1, 0, 0, cardH)
	b.Parent = parent

	-- the lip and a soft shadow (the mock: 0 3px 0 #0A1020, 0 14px 26px)
	local shadow = frame(b, "Shadow", Color3.fromRGB(0, 0, 0), 0.72)
	shadow.AnchorPoint = Vector2.new(0.5, 0.5)
	shadow.Size = UDim2.fromScale(SW * 0.98, SH)
	shadow.Position = UDim2.new(0.5, 0, 0.5, 8)
	cornerS(shadow, 0.08)
	local lip = frame(b, "Lip", Color3.fromRGB(10, 16, 32), 0)
	lip.AnchorPoint = Vector2.new(0.5, 0.5)
	lip.Size = UDim2.fromScale(SW, SH)
	lip.Position = UDim2.new(0.5, 0, 0.5, 3)
	cornerS(lip, 0.07)

	-- the white rim
	local sticker = frame(b, "Sticker", WHITE, 0)
	sticker.AnchorPoint = Vector2.new(0.5, 0.5)
	sticker.Size = UDim2.fromScale(SW, SH)
	sticker.Position = UDim2.fromScale(0.5, 0.5)
	cornerS(sticker, 0.07)
	gradient(sticker, ColorSequence.new(WHITE, Color3.fromRGB(207, 216, 234)), 90)
	local pop = Instance.new("UIScale")
	pop.Name = "Pop"
	pop.Parent = sticker

	local h = hash(spec.id)
	local function applyRotation()
		local sign = if (b.LayoutOrder % 2) == 1 then -1 else 1
		local mag = 0.8 + ((h // 3) % 5) / 4 * 0.7   -- 0.8 to 1.5 deg, the mock's tilt
		sticker.Rotation = sign * mag
		lip.Rotation = sign * mag
		shadow.Rotation = sign * mag
	end
	applyRotation()
	b:GetPropertyChangedSignal("LayoutOrder"):Connect(applyRotation)

	-- the bright plate
	local cols = BRIGHT[plateKey(spec)] or BRIGHT.GREEN
	local plate = frame(sticker, "Plate", WHITE, 0)
	plate.Position = UDim2.new(0, RIM, 0, RIM)
	plate.Size = UDim2.new(1, -RIM * 2, 1, -RIM * 2)
	cornerS(plate, 0.06)
	local plateGrad = gradient(plate, plateSeq(cols), 75)

	-- the owner's textures, cropped to the plate (they rotate with it)
	local burst = texCrop(plate, "SUNBURST", 700, 0.5, 0.3, 1.7, 0.72)
	local glow = texCrop(plate, "GLOW", 324, 0.5, fy(PIC_Y + PIC_H / 2), 0.86, 0.35)
	local dots = texCrop(plate, "HALFTONE", 394, 0.86, 0.9, 0.72, 0.84)
	local _ = burst; local _ = glow; local _ = dots
	local spark = (Theme :: any).texture(plate, "SPARKLE", 0.1)
	if spark then
		spark.AnchorPoint = Vector2.new(0.5, 0.5)
		spark.Position = UDim2.fromScale(0.8, fy(PIC_Y + 12))
		spark.Size = UDim2.fromScale(0.13, 0.13)
		local sa = Instance.new("UIAspectRatioConstraint")
		sa.AspectRatio = 1
		sa.Parent = spark
		spark.ZIndex = plate.ZIndex + 1
	end

	-- the item
	local picBox = frame(plate, "Pic", nil, 1)
	picBox.AnchorPoint = Vector2.new(0.5, 0)
	picBox.Position = UDim2.fromScale(0.5, fy(PIC_Y))
	picBox.Size = UDim2.fromScale(0.8, fy(PIC_H))
	picBox.ZIndex = plate.ZIndex + 2
	local art = ShopKit.placeholderArt(picBox, spec.id, spec.kind)
	art.AnchorPoint = Vector2.new(0.5, 0.5)
	art.Position = UDim2.fromScale(0.5, 0.5)
	art.Size = UDim2.fromScale(1, 1)
	aspect(art, 1)
	-- the stand-in's own frame goes: on card B the plate is the ground
	local artEdge = art:FindFirstChildOfClass("UIStroke")
	if artEdge then artEdge.Enabled = false end
	-- card B shows the item or nothing: no "FE" / "SU" initials peeking out
	local ini = art:FindFirstChild("Initials")
	if ini and ini:IsA("GuiObject") then
		ini.Visible = false
		ini:GetPropertyChangedSignal("Visible"):Connect(function()
			if ini.Visible then ini.Visible = false end
		end)
	end

	-- bundle contents: small tiles in the picture's place
	local hasContents = spec.contents ~= nil and #(spec.contents :: any) > 0
	if hasContents then
		art.Visible = false
		local list = spec.contents :: { { id: string, label: string } }
		local n = math.min(#list, 4)
		local row = frame(picBox, "Contents", nil, 1)
		row.Size = UDim2.fromScale(1, 0.86)
		row.Position = UDim2.fromScale(0, 0.07)
		local lay = Instance.new("UIListLayout")
		lay.FillDirection = Enum.FillDirection.Horizontal
		lay.HorizontalAlignment = Enum.HorizontalAlignment.Center
		lay.VerticalAlignment = Enum.VerticalAlignment.Center
		lay.Padding = UDim.new(0.03, 0)
		lay.SortOrder = Enum.SortOrder.LayoutOrder
		lay.Parent = row
		for i = 1, n do
			local c = list[i]
			local t = frame(row, "t" .. i, Color3.fromRGB(0, 0, 0), 0.82)
			t.LayoutOrder = i
			t.Size = UDim2.fromScale(1 / n - 0.03, 0.8)
			cornerS(t, 0.16)
			local g = ShopKit.placeholderArt(t, c.id, nil)
			g.AnchorPoint = Vector2.new(0.5, 0.5)
			g.Position = UDim2.fromScale(0.5, 0.5)
			g.Size = UDim2.fromScale(0.86, 0.86)
			g.BackgroundTransparency = 1
			aspect(g, 1)
		end
	end

	-- the eyebrow: where it goes, in small heavy caps
	local ebText = string.upper(tostring(if spec.eyebrow and #spec.eyebrow > 0 then spec.eyebrow else ""))
	if ebText == "" and hasHow then ebText = string.upper(tostring((spec.how :: any).cap or "")) end
	local eb = label(plate, 14, track(ebText), WHITE, FACE.HEAVY)
	eb.Name = "Eyebrow"
	eb.RichText = false
	eb.TextTransparency = 0.18
	eb.TextXAlignment = Enum.TextXAlignment.Center
	eb.TextTruncate = Enum.TextTruncate.AtEnd
	eb.Position = UDim2.fromScale(0.06, fy(EB_Y))
	eb.Size = UDim2.fromScale(0.88, fy(16))
	eb.ZIndex = plate.ZIndex + 3

	-- the name: heavy white, a soft drop
	local title = label(plate, 19, spec.title, INK, FACE.HEAVY)
	title.Name = "Title"
	title.RichText = false
	title.TextXAlignment = Enum.TextXAlignment.Center
	title.TextTruncate = Enum.TextTruncate.AtEnd
	title.Position = UDim2.fromScale(0.05, fy(NAME_Y - 1))
	title.Size = UDim2.fromScale(0.9, fy(33))   -- room for two lines when a long name has to wrap
	title.ZIndex = plate.ZIndex + 4
	-- a long name shrinks to fit (never under 15) rather than losing its end
	title.TextWrapped = true
	title.TextScaled = true   -- after TextWrapped: see Theme's TextScaled trap
	local tcap = Instance.new("UITextSizeConstraint")
	tcap.MaxTextSize = 19
	tcap.MinTextSize = 15
	tcap.Parent = title
	local titleDrop = (Theme :: any).textDrop(title, 2, Color3.new(0, 0, 0), 0.72)
	titleDrop.ZIndex = plate.ZIndex + 3

	-- the ▲/▼ line, market-ish cards only (top right, an LED pill)
	if marketish(spec) then
		local chText, chUp = ShopKit.changeFor(spec.id)
		if spec.change and #spec.change > 0 then
			chText = spec.change
			chUp = string.find(spec.change, "▼", 1, true) == nil
		end
		local tag = frame(plate, "Change", LED_BG, 0.15)
		tag.AnchorPoint = Vector2.new(1, 0)
		tag.Position = UDim2.new(1, -6, fy(8), 0)
		tag.Size = UDim2.fromScale(0.36, fy(22))
		tag.ZIndex = plate.ZIndex + 4
		cornerS(tag, 0.3)
		local tt = label(tag, 14, chText, if chUp then LED_GREEN else LED_RED, FACE.NUM)
		tt.Name = "Text"
		tt.RichText = false
		tt.Size = UDim2.fromScale(1, 1)
		tt.TextXAlignment = Enum.TextXAlignment.Center
		tt.TextTruncate = Enum.TextTruncate.AtEnd
		tt.ZIndex = plate.ZIndex + 4
	end

	-- the note: kept for `set` (stock, what is saved); shown under the price
	-- only when there is no HOW strip to take the room
	local note = label(plate, TYPE.NOTE, spec.note or "", WHITE, FACE.MED)
	note.Name = "Note"
	note.TextTransparency = 0.15
	note.TextXAlignment = Enum.TextXAlignment.Center
	note.TextTruncate = Enum.TextTruncate.AtEnd
	note.Position = UDim2.fromScale(0.05, fy(HOW_Y - 2))
	note.Size = UDim2.fromScale(0.9, fy(18))
	note.ZIndex = plate.ZIndex + 3
	note.Visible = (not hasHow) and spec.note ~= nil and #spec.note > 0

	-- the price key
	local chip = ShopKit.chip(plate, spec.currency, spec.value, spec.state)
	chip.AnchorPoint = Vector2.new(0.5, 0)
	chip.Position = UDim2.fromScale(0.5, fy(PRICE_Y))
	chip.Size = UDim2.fromScale(0.64, fy(PRICE_H))
	chip.ZIndex = plate.ZIndex + 4
	for _, d in ipairs(chip:GetDescendants()) do
		if d:IsA("GuiObject") then d.ZIndex = d.ZIndex + plate.ZIndex end
	end
	local parts = chipParts[chip]

	-- L3a: the secondary action (SAVE OVER) beside the price
	local alt: TextButton? = nil
	if spec.alt then
		chip.AnchorPoint = Vector2.new(1, 0)
		chip.Position = UDim2.fromScale(0.94, fy(PRICE_Y))
		chip.Size = UDim2.fromScale(0.5, fy(PRICE_H))
		local a = Instance.new("TextButton")
		a.Name = "Alt"
		a.AutoButtonColor = false
		a.Position = UDim2.fromScale(0.06, fy(PRICE_Y + 2))
		a.Size = UDim2.fromScale(0.36, fy(PRICE_H - 6))
		a.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
		a.BackgroundTransparency = 0.72
		a.BorderSizePixel = 0
		a.FontFace = FACE.HEAVY
		a.TextSize = 14
		a.TextColor3 = INK
		a.Text = spec.alt.text
		a.TextTruncate = Enum.TextTruncate.AtEnd
		a.Visible = false
		a.ZIndex = plate.ZIndex + 4
		cornerS(a, 0.3)
		a.Parent = plate
		local altPop = Instance.new("UIScale")
		altPop.Parent = a
		ShopKit.pressable(a, altPop, nil)
		local onAlt = spec.alt.onClick
		a.MouseButton1Click:Connect(function()
			if a.Visible then onAlt() end
		end)
		alt = a
	end

	-- OCT6 F5: the HOW strip. The verb in a white chip, the line in white.
	if hasHow then
		local how = spec.how :: { cap: string, text: string }
		local strip = frame(plate, "How", Color3.fromRGB(0, 0, 0), 0.7)
		strip.Position = UDim2.fromScale(0.05, fy(HOW_Y))
		strip.Size = UDim2.fromScale(0.9, fy(24))
		strip.ZIndex = plate.ZIndex + 3
		cornerS(strip, 0.3)
		local capF = frame(strip, "CapChip", WHITE, 0.1)
		capF.AutomaticSize = Enum.AutomaticSize.X
		capF.Size = UDim2.fromScale(0, 1)
		capF.ZIndex = plate.ZIndex + 3
		cornerS(capF, 0.3)
		local cp = Instance.new("UIPadding")
		cp.PaddingLeft, cp.PaddingRight = UDim.new(0, 7), UDim.new(0, 7)   -- padding
		cp.Parent = capF
		local cap = label(capF, 14, string.upper(how.cap or "USE"), cols[3]:Lerp(Color3.new(0, 0, 0), 0.35), FACE.HEAVY)
		cap.Name = "Cap"
		cap.RichText = false
		cap.AutomaticSize = Enum.AutomaticSize.X
		cap.Size = UDim2.fromScale(0, 1)
		cap.ZIndex = plate.ZIndex + 4
		local val = label(strip, 14, how.text, INK, FACE.MED)
		val.Name = "Text"
		val.RichText = false   -- the copy carries ">" (Shop > My Wardrobe)
		val.TextTruncate = Enum.TextTruncate.AtEnd
		val.Position = UDim2.fromScale(0.3, 0)
		val.Size = UDim2.fromScale(0.68, 1)
		val.ZIndex = plate.ZIndex + 4
		local function fitHow()
			local sw = strip.AbsoluteSize.X
			if sw < 2 then return end
			local x = (capF.AbsoluteSize.X + 6) / sw
			val.Position = UDim2.fromScale(x, 0)
			val.Size = UDim2.fromScale(math.max(0.97 - x, 0.1), 1)
		end
		capF:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitHow)
		strip:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitHow)
		task.defer(fitHow)
	end

	-- OWNED: a green stamp, white-bordered, tilted over the item
	local stampWord: TextLabel = nil :: any
	local stampF = frame(sticker, "OwnedStamp", WHITE, 0)
	stampF.AnchorPoint = Vector2.new(0.5, 0.5)
	stampF.Position = UDim2.fromScale(0.5, (RIM + PIC_Y + PIC_H * 0.55) / (cardH * SH))
	stampF.AutomaticSize = Enum.AutomaticSize.X
	stampF.Size = UDim2.fromScale(0, 0.1)
	stampF.Rotation = -12
	stampF.ZIndex = 8
	stampF.Visible = false
	cornerS(stampF, 0.3)
	gradient(stampF, ColorSequence.new(Color3.fromRGB(75, 224, 138), Color3.fromRGB(31, 163, 90)), 90)
	stroke(stampF, WHITE, 2, 0)
	do
		local sp = Instance.new("UIPadding")
		sp.PaddingLeft, sp.PaddingRight = UDim.new(0, 10), UDim.new(0, 10)   -- padding
		sp.Parent = stampF
		local sw = label(stampF, 15, track("OWNED"), WHITE, FACE.HEAVY)
		sw.Name = "Word"
		sw.RichText = false
		sw.AutomaticSize = Enum.AutomaticSize.X
		sw.Size = UDim2.fromScale(0, 1)
		sw.ZIndex = 8
		stampWord = sw
	end

	-- V8 (the owner, 10-09): a card you cannot take yet fades AS A WHOLE,
	-- not just its picture. One veil in the page's own navy over the
	-- sticker; the SOON tag sits above it.
	local veil = frame(sticker, "Veil", Color3.fromRGB(12, 20, 40), 0.42)
	veil.Size = UDim2.fromScale(1, 1)
	veil.ZIndex = 20
	veil.Visible = false
	cornerS(veil, 0.07)

	-- SOON: not on sale yet (a Robux row with no id). A quiet slate tag in
	-- the top-right corner; the price key keeps the price.
	local soonTag = frame(sticker, "SoonTag", Color3.fromRGB(58, 70, 104), 0)
	soonTag.AnchorPoint = Vector2.new(1, 0)
	soonTag.Position = UDim2.new(1, 6, 0.05, 0)
	soonTag.AutomaticSize = Enum.AutomaticSize.X
	soonTag.Size = UDim2.fromScale(0, 0.075)
	soonTag.ZIndex = 21
	soonTag.Visible = false
	cornerS(soonTag, 0.3)
	stroke(soonTag, WHITE, 1.5, 0.2)
	do
		local sp = Instance.new("UIPadding")
		sp.PaddingLeft, sp.PaddingRight = UDim.new(0, 9), UDim.new(0, 9)   -- padding
		sp.Parent = soonTag
		local sl = label(soonTag, 14, track("SOON"), WHITE, FACE.HEAVY)
		sl.Name = "Word"
		sl.RichText = false
		sl.AutomaticSize = Enum.AutomaticSize.X
		sl.Size = UDim2.fromScale(0, 1)
		sl.ZIndex = 21
	end

	-- NEW / HOT / RARE: a gold ribbon off the rim's left edge, only where true
	local rib = ribbonOf(spec)
	if rib then
		local r = frame(sticker, "Ribbon", WHITE, 0)
		r.Position = UDim2.new(0, -6, 0.05, 0)
		r.AutomaticSize = Enum.AutomaticSize.X
		r.Size = UDim2.fromScale(0, 0.075)
		r.ZIndex = 9
		cornerS(r, 0.3)
		gradient(r, ColorSequence.new(Color3.fromRGB(255, 227, 138), Color3.fromRGB(242, 180, 58)), 90)
		local rp = Instance.new("UIPadding")
		rp.PaddingLeft, rp.PaddingRight = UDim.new(0, 9), UDim.new(0, 9)   -- padding
		rp.Parent = r
		local rl = label(r, 14, track(string.upper(rib)), Color3.fromRGB(58, 38, 0), FACE.HEAVY)
		rl.Name = "Word"
		rl.RichText = false
		rl.AutomaticSize = Enum.AutomaticSize.X
		rl.Size = UDim2.fromScale(0, 1)
		rl.ZIndex = 9
	end

	if spec.onClick then
		b.MouseButton1Click:Connect(function()
			if b:GetAttribute("BSLocked") then return end
			spec.onClick()
		end)
	end
	ShopKit.pressable(b, pop, chip)

	-- the same `set` as ShopKit.card (see there)
	local function set(value: string?, state: string?, locked: boolean?, noteText: string?, cap: string?)
		if value then parts.val.Text = value end
		if noteText ~= nil then
			note.Text = noteText
			note.Visible = (not hasHow) and #noteText > 0
		end
		paintChip(parts, spec.currency, state, cap)
		b:SetAttribute("BSBuy", state == "BUY")
		local isLocked = locked == true or state == "OWNED" or state == "SOON" or state == "FLOOR"
			or state == "LOCKED" or state == "CLAIMED"
		b:SetAttribute("BSLocked", isLocked)
		local owned = state == "OWNED" or state == "EQUIP" or state == "EQUIPPED" or state == "CLAIMED"
		stampWord.Text = track(if state == "CLAIMED" then "CLAIMED" else "OWNED")
		local k = if state == "OWNED" or state == "EQUIP" or state == "CLAIMED" then 0.45 else 0
		plateGrad.Color = plateSeq(cols, k)
		stampF.Visible = owned and state ~= "EQUIPPED"
		soonTag.Visible = state == "SOON"
		-- the whole card fades together; nothing inside dims on its own
		local faded = isLocked and not owned
		veil.Visible = faded
		lip.BackgroundTransparency = if faded then 0.45 else 0
		shadow.BackgroundTransparency = if faded then 0.88 else 0.72
		title.TextTransparency = 0
		eb.TextTransparency = 0.18
		art:SetAttribute("BSDim", false)
		art.BackgroundTransparency = if art:GetAttribute("BSItemArt") then 1 else 0.7
		if isLocked then pop.Scale = 1 end
	end

	set(nil, spec.state, nil)
	return b, set
end

--[[
	One card. Returns the cell (a transparent TextButton named spec.id, the
	thing a grid lays out and a caller orders / hides) and `set`, which
	re-states it without rebuilding: the paint pass runs on every profile
	sync and rebuilding thirty cards on a sync drops frames.

	OCT6 POLISH (2026-10-07), the owner: "a lot of stuff going on". Each card
	used to carry a title, a fake ▲% pill, a small art box, a dark text well,
	a slot pill, a price button and a HOW strip. Now:

	  ┌──────────────────────────────────────────────┐  white sticker rim,
	  │▔▔▔▔▔▔▔▔▔▔ thin category band ▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔│  navy plate
	  │ ┌────────┐  NAME, chunky                     │
	  │ │  ART   │  Description, two lines, white    │
	  │ │ (big,  │  note line (stock / what is saved)│
	  │ │ jewel  │                  ┌──────────────┐ │
	  │ │ tile)  │  [eyebrow / alt] │  PRICE / BUY │ │
	  │ └────────┘                  └──────────────┘ │
	  │ [WEAR IT] EQUIP. Press G once a day  (HOW)   │
	  └──────────────────────────────────────────────┘

	The ART gets the most room (a square the height of the card body, on a
	jewel-tone tile). The slot pill is gone where there is a HOW strip (the
	section / sub-tab already says the slot, and the strip says the verb).
	The ▲% pill shows only on market-ish cards. The OWNED stamp and any
	NEW / HOT / RARE ribbon sit on the ART, never on text.

	Inside the cell: Shadow (the hard drop shadow) and Sticker (soft white,
	dark outline, rotated, UIScale "Pop"); the right-hand column's x is
	worked out from the plate's AbsoluteSize (the art is square), so the
	same card lays out at any width (menu 1-3 columns, the desk shop, the
	vending machine's half panels, the money card).

	ROTATION alternates with LayoutOrder (odd tilts left, even right), so a
	row of cards zig-zags; the size of the tilt is per item, ROTATION_MIN to
	ROTATION_MAX degrees (Config.SHOP_B).
]]
function ShopKit.card(parent: Instance, spec: CardSpec): (TextButton, (string?, string?, boolean?, string?, string?) -> ())
	if spec.layout == "tall" then return tallCard(parent, spec) end   -- V8: card B
	local hasHow = spec.how ~= nil and typeof(spec.how.text) == "string" and #spec.how.text > 0
	local lift = if hasHow then ShopKit.HOW_H else 0
	local cardH = ShopKit.CARD_H + lift
	local plateH = cardH * STICKER_H - BORDER * 2
	local function fy(px: number): number return px / plateH end
	local ART_PX = 124       -- the art tile's side at the design height
	local ART_Y = 12
	local CHIP_Y, CHIP_H = 98, 40

	local b = Instance.new("TextButton")
	b.Name = spec.id
	b.AutoButtonColor = false
	b.Text = ""
	b.BackgroundTransparency = 1
	b.BorderSizePixel = 0
	b.Size = UDim2.new(1, 0, 0, cardH)
	b.Parent = parent

	local shadow = frame(b, "Shadow", OUTLINE, 0.55)   -- OCT6 TONE: soft (was 0.15)
	shadow.AnchorPoint = Vector2.new(0.5, 0.5)
	shadow.Size = UDim2.fromScale(STICKER_W, STICKER_H)
	shadow.Position = UDim2.fromScale(0.5 + SHADOW_DX, STICKER_Y + SHADOW_DY)
	cornerS(shadow, 0.05)

	local sticker = frame(b, "Sticker", STICKER_WHITE, 0)
	sticker.AnchorPoint = Vector2.new(0.5, 0.5)
	sticker.Size = UDim2.fromScale(STICKER_W, STICKER_H)
	sticker.Position = UDim2.fromScale(0.5, STICKER_Y)
	cornerS(sticker, 0.05)
	stroke(sticker, OUTLINE, 2.5, 0)
	local pop = Instance.new("UIScale")
	pop.Name = "Pop"
	pop.Parent = sticker

	local h = hash(spec.id)
	local function applyRotation()
		local sign = if (b.LayoutOrder % 2) == 1 then -1 else 1
		local mag = ROT_MIN + (((h // 3) % 5) / 4) * (ROT_MAX - ROT_MIN)
		sticker.Rotation = sign * mag
		shadow.Rotation = sign * mag
	end
	applyRotation()
	b:GetPropertyChangedSignal("LayoutOrder"):Connect(applyRotation)

	local accent = jitter(plateOf(spec), spec.id)

	-- the navy plate inside the white rim
	local plate = frame(sticker, "Plate", WHITE, 0)
	plate.Position = UDim2.new(0, BORDER, 0, BORDER)         -- the white border (padding)
	plate.Size = UDim2.new(1, -BORDER * 2, 1, -BORDER * 2)
	cornerS(plate, 0.04)
	gradient(plate, CARD_SEQ, 90)

	-- the category band: a thin jewel ribbon along the top of the plate
	local band = frame(plate, "Band", accent, 0)
	band.Position = UDim2.new(0.035, 0, 0, 0)
	band.Size = UDim2.new(0.93, 0, 0, 3)          -- a 3 px ribbon (OCT6 TONE: was 5)
	cornerS(band, 0.5)

	-- the ART: a big square jewel tile holding the picture (or its stand-in)
	local tile = frame(plate, "ArtTile", WHITE, 0)
	tile.Position = UDim2.new(0, 10, fy(ART_Y), 0)
	tile.Size = UDim2.fromScale(0.5, fy(ART_PX))
	aspect(tile, 1)
	cornerS(tile, 0.12)
	stroke(tile, OUTLINE, 2, 0)
	local tileGrad = gradient(tile, tileSeq(accent), 90)

	local art = ShopKit.placeholderArt(tile, spec.id, spec.kind)
	art.AnchorPoint = Vector2.new(0.5, 0.5)
	art.Position = UDim2.fromScale(0.5, 0.5)
	art.Size = UDim2.fromScale(0.9, 0.9)

	-- the right-hand column (x and width set by relayout below)
	local colF = frame(plate, "Col", nil, 1)
	colF.Size = UDim2.fromScale(0.6, 1)
	colF.Position = UDim2.fromScale(0.38, 0)

	local market = marketish(spec)

	-- name, chunky white with a dark stroke: always the biggest thing on the card
	local title = label(colF, TYPE.TITLE, spec.title, INK, FACE.DISPLAY)
	title.Name = "Title"
	title.Position = UDim2.fromScale(0, fy(9))
	title.Size = UDim2.fromScale(if market then 0.66 else 1, fy(26))
	title.TextTruncate = Enum.TextTruncate.AtEnd
	textStroke(title, 2)

	-- the change line, in an LED pill: market-ish cards only
	if market then
		local chText, chUp = ShopKit.changeFor(spec.id)
		if spec.change and #spec.change > 0 then
			chText = spec.change
			chUp = string.find(spec.change, "▼", 1, true) == nil
		end
		local tag = frame(colF, "Change", LED_BG, 0.05)
		tag.AnchorPoint = Vector2.new(1, 0)
		tag.Position = UDim2.fromScale(1, fy(11))
		tag.Size = UDim2.fromScale(0.32, fy(22))
		cornerS(tag, 0.3)
		stroke(tag, OUTLINE, 1.5, 0)
		local tagText = label(tag, 14, chText, if chUp then LED_GREEN else LED_RED, FACE.NUM)
		tagText.Name = "Text"
		tagText.RichText = false
		tagText.Size = UDim2.fromScale(1, 1)
		tagText.TextXAlignment = Enum.TextXAlignment.Center
		tagText.TextTruncate = Enum.TextTruncate.AtEnd
	end

	local desc = label(colF, TYPE.DESC, spec.desc or "", INK, FACE.BODY)
	desc.Name = "Desc"
	desc.TextTransparency = 0.06
	desc.TextWrapped = true
	desc.TextYAlignment = Enum.TextYAlignment.Top
	desc.TextTruncate = Enum.TextTruncate.AtEnd
	desc.Position = UDim2.fromScale(0, fy(38))
	desc.Size = UDim2.fromScale(1, fy(36))

	-- Always built, even with no note, so `set` has somewhere to write one
	-- later. An empty note is just hidden. Grey: a label line; its numbers
	-- are wrapped in ShopKit.ink by the caller so the VALUE is white.
	local note = label(colF, TYPE.NOTE, spec.note or "", LABEL, FACE.MED)
	note.Name = "Note"
	note.TextTruncate = Enum.TextTruncate.AtEnd
	note.Position = UDim2.fromScale(0, fy(76))
	note.Size = UDim2.fromScale(1, fy(18))
	note.Visible = (spec.note ~= nil and #spec.note > 0)

	local chip, chipCap, chipVal = ShopKit.chip(colF, spec.currency, spec.value, spec.state)
	chip.AnchorPoint = Vector2.new(1, 0)
	chip.Position = UDim2.fromScale(1, fy(CHIP_Y))
	chip.Size = UDim2.fromScale(0.62, fy(CHIP_H))
	local _ = chipCap; local _ = chipVal
	local parts = chipParts[chip]

	-- L3a: the secondary action, bottom-left of the column (SAVE OVER)
	local alt: TextButton? = nil
	if spec.alt then
		local a = Instance.new("TextButton")
		a.Name = "Alt"
		a.AutoButtonColor = false
		a.Position = UDim2.fromScale(0, fy(CHIP_Y + 2))
		a.Size = UDim2.fromScale(0.34, fy(CHIP_H - 6))
		a.BackgroundColor3 = WHITE
		a.BorderSizePixel = 0
		a.FontFace = FACE.DISPLAY
		a.TextSize = 15
		a.TextColor3 = OUTLINE
		a.Text = spec.alt.text
		a.TextTruncate = Enum.TextTruncate.AtEnd
		a.Visible = false
		a.ZIndex = 3
		cornerS(a, 0.3)
		stroke(a, OUTLINE, 2, 0)
		a.Parent = colF
		local altPop = Instance.new("UIScale")
		altPop.Parent = a
		ShopKit.pressable(a, altPop, nil)
		local onAlt = spec.alt.onClick
		a.MouseButton1Click:Connect(function()
			if a.Visible then onAlt() end
		end)
		alt = a
	end

	-- Which slot / kind, in a small dark pill beside the price. Only on a
	-- card with no HOW strip (the strip says it) and only when it fits.
	local pill: Frame? = nil
	if spec.eyebrow and #spec.eyebrow > 0 and not spec.alt and not hasHow then
		local p = frame(colF, "Eyebrow", OUTLINE, 0.35)
		p.AnchorPoint = Vector2.new(0, 0.5)
		p.Position = UDim2.fromScale(0, fy(CHIP_Y + CHIP_H / 2 - 2))
		p.AutomaticSize = Enum.AutomaticSize.X
		p.Size = UDim2.fromScale(0, fy(24))
		cornerS(p, 0.3)
		local pp = Instance.new("UIPadding")
		pp.PaddingLeft, pp.PaddingRight = UDim.new(0, 8), UDim.new(0, 8)   -- padding
		pp.Parent = p
		local eb = label(p, TYPE.EYEBROW, string.upper(spec.eyebrow), INK, FACE.MED)
		eb.Name = "Text"
		eb.RichText = false
		eb.AutomaticSize = Enum.AutomaticSize.X
		eb.Size = UDim2.fromScale(0, 1)
		pill = p
	end

	-- OCT6 F5: the HOW strip. The cap (the verb) in a jewel chip, the value
	-- white, one line. This is where the old slot pill went.
	local howCap: Frame? = nil
	if hasHow then
		local how = spec.how :: { cap: string, text: string }
		local strip = frame(plate, "How", OUTLINE, 0.3)
		strip.Position = UDim2.fromScale(0.025, fy(147))
		strip.Size = UDim2.fromScale(0.95, fy(22))
		cornerS(strip, 0.3)
		local capF = frame(strip, "CapChip", accent, 0)
		capF.AutomaticSize = Enum.AutomaticSize.X
		capF.Size = UDim2.fromScale(0, 1)
		cornerS(capF, 0.3)
		local cp = Instance.new("UIPadding")
		cp.PaddingLeft, cp.PaddingRight = UDim.new(0, 8), UDim.new(0, 8)   -- padding
		cp.Parent = capF
		local cap = label(capF, TYPE.NOTE, string.upper(how.cap or "USE"), INK, FACE.DISPLAY)
		cap.Name = "Cap"
		cap.RichText = false
		cap.AutomaticSize = Enum.AutomaticSize.X
		cap.Size = UDim2.fromScale(0, 1)
		textStroke(cap, 1.2)
		howCap = capF
		local val = label(strip, TYPE.NOTE, how.text, INK, FACE.MED)
		val.Name = "Text"
		val.RichText = false   -- the copy carries ">" (Shop > My Wardrobe)
		val.TextTruncate = Enum.TextTruncate.AtEnd
		val.Position = UDim2.fromScale(0.3, 0)
		val.Size = UDim2.fromScale(0.68, 1)
		-- the value starts where the cap chip ends
		local function fitHow()
			local sw = strip.AbsoluteSize.X
			if sw < 2 then return end
			local x = (capF.AbsoluteSize.X + 8) / sw
			val.Position = UDim2.fromScale(x, 0)
			val.Size = UDim2.fromScale(math.max(0.98 - x, 0.1), 1)
		end
		capF:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitHow)
		strip:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitHow)
		task.defer(fitHow)
	end

	--[[
		Bundle contents as small sticker tiles in the column, in place of the
		description (the tiles ARE the description). The note moves down
		beside the price button.
	]]
	local hasContents = spec.contents ~= nil and #(spec.contents :: any) > 0
	if hasContents then
		desc.Visible = false
		local list = spec.contents :: { { id: string, label: string } }
		local n = #list
		local row = frame(colF, "Contents", nil, 1)
		row.Position = UDim2.fromScale(0, fy(36))
		row.Size = UDim2.fromScale(1, fy(56))
		local lay = Instance.new("UIListLayout")
		lay.FillDirection = Enum.FillDirection.Horizontal
		lay.Padding = UDim.new(0.02, 0)
		lay.SortOrder = Enum.SortOrder.LayoutOrder
		lay.Parent = row
		for i, c in ipairs(list) do
			local t = frame(row, "t" .. i, STICKER_WHITE, 0)
			t.LayoutOrder = i
			t.Size = UDim2.fromScale(1 / n - 0.02, 1)
			cornerS(t, 0.14)
			stroke(t, OUTLINE, 1.5, 0)
			local inner = frame(t, "In", NAVY, 0)
			inner.Position = UDim2.new(0, 2, 0, 2)      -- the white border (padding)
			inner.Size = UDim2.new(1, -4, 1, -4)
			cornerS(inner, 0.14)
			local g = ShopKit.placeholderArt(inner, c.id, nil)
			g.AnchorPoint = Vector2.new(0.5, 0)
			g.Position = UDim2.fromScale(0.5, 0.04)
			g.Size = UDim2.fromScale(0.9, 0.56)
			aspect(g, 1)
			local cl = label(inner, 14, c.label, INK, FACE.MED)
			cl.Name = "Label"
			cl.RichText = false
			cl.Position = UDim2.fromScale(0.04, 0.6)
			cl.Size = UDim2.fromScale(0.92, 0.38)
			cl.TextXAlignment = Enum.TextXAlignment.Center
			cl.TextTruncate = Enum.TextTruncate.AtEnd
		end
		note.TextWrapped = true
		note.TextYAlignment = Enum.TextYAlignment.Center
		note.Position = UDim2.fromScale(0, fy(CHIP_Y))
		note.Size = UDim2.fromScale(0.34, fy(CHIP_H))
	end

	-- the OWNED stamp, tilted over the ART (never over text); built hidden
	local stampF, stampWord = ShopKit.stamp(tile, "OWNED", STAMP_GREEN, -5)   -- OCT6 TONE: -11 -> -5
	stampF.AnchorPoint = Vector2.new(0.5, 0.5)
	stampF.Position = UDim2.fromScale(0.5, 0.56)
	stampF.Size = UDim2.fromScale(0, 0.24)
	stampF.BackgroundTransparency = 0.25
	stampF.BackgroundColor3 = OUTLINE
	stampF.Visible = false
	local _ = stampWord
	-- OCT6 POLISH: the green tick (Config.UI_ICONS.CHECK) on the art's corner while owned
	local tick: ImageLabel? = nil
	if uiIcon("CHECK") ~= "" then
		local t = iconImage(tile, "OwnedTick", uiIcon("CHECK"))
		t.AnchorPoint = Vector2.new(0.5, 0.5)
		t.Position = UDim2.fromScale(0.9, 0.1)
		t.Size = UDim2.fromScale(0.3, 0.3)
		t.Visible = false
		tick = t
	end

	-- a NEW / HOT / RARE ribbon on the art's corner, only where it is true
	local rib = ribbonOf(spec)
	if rib then
		local r = frame(tile, "Ribbon", WHITE, 0)
		r.AnchorPoint = Vector2.new(0, 0)
		r.Position = UDim2.fromScale(-0.08, -0.06)
		r.AutomaticSize = Enum.AutomaticSize.X
		r.Size = UDim2.fromScale(0, 0.2)
		r.Rotation = 0   -- OCT6 TONE: level (was -9)
		r.ZIndex = 6
		cornerS(r, 0.3)
		stroke(r, OUTLINE, 2, 0)
		gradient(r, GOLD_SEQ, 90)
		local rp = Instance.new("UIPadding")
		rp.PaddingLeft, rp.PaddingRight = UDim.new(0, 8), UDim.new(0, 8)   -- padding
		rp.Parent = r
		local rl = label(r, 14, string.upper(rib), OUTLINE, FACE.DISPLAY)
		rl.Name = "Word"
		rl.RichText = false
		rl.AutomaticSize = Enum.AutomaticSize.X
		rl.Size = UDim2.fromScale(0, 1)
		rl.ZIndex = 6
	end

	--[[
		The column starts where the square art ends. A ratio of the plate's
		AbsoluteSize, worked out on every resize (the art is as tall as the
		card body, so on a wide card it takes less of the width). The price
		button is at most 176 px; the eyebrow pill shows only when it fits
		beside it, and the SAVE OVER button takes the room that is left.
	]]
	local function relayout()
		local w, hh = plate.AbsoluteSize.X, plate.AbsoluteSize.Y
		if w < 2 or hh < 2 then return end
		local artPx = hh * (ART_PX / plateH)
		local x0 = (10 + artPx + 12) / w
		local colW = math.max(0.97 - x0, 0.2)
		colF.Position = UDim2.fromScale(x0, 0)
		colF.Size = UDim2.fromScale(colW, 1)
		local colPx = colW * w
		local k = hh / plateH   -- design px -> real px (includes the canvas UIScale)
		local chipPx = math.min(colPx, 176 * k)
		-- SAVE OVER needs ~100 design px beside the price; the price gives way
		if alt then chipPx = math.max(math.min(chipPx, colPx - 108 * k), colPx * 0.5) end
		chip.Size = UDim2.fromScale(chipPx / colPx, fy(CHIP_H))
		local left = colPx - chipPx - 8
		if pill then pill.Visible = left >= 92 * k end
		if alt then alt.Size = UDim2.fromScale(math.max(left, 0) / colPx, fy(CHIP_H - 6)) end
		if hasContents then
			-- the bundle's note sits beside the price only when it fits there
			note.Size = UDim2.fromScale(math.max(left, 0) / colPx, fy(CHIP_H))
			note.Visible = left >= 120 * k and note.Text ~= ""
		end
	end
	plate:GetPropertyChangedSignal("AbsoluteSize"):Connect(relayout)
	task.defer(relayout)

	if spec.onClick then
		b.MouseButton1Click:Connect(function()
			if b:GetAttribute("BSLocked") then return end
			spec.onClick()
		end)
	end
	ShopKit.pressable(b, pop, chip)

	--[[
		Re-state without rebuilding.

		`value`    replaces the price (nil leaves it)
		`state`    nil / BUY / FLOOR / SOON / OWNED / EQUIP / EQUIPPED
		           (see the chip). OWNED: you have it and nothing further to
		           do. EQUIP: you have it and it is not on — click to wear.
		           EQUIPPED: it is on — click to take it off. EQUIP and
		           EQUIPPED stay clickable; only a dead end locks.
		`locked`   dims the CARD (never the value: a price you cannot afford
		           is still the number you need) and kills the click
		`noteText` replaces the note line: nil leaves it, "" hides it (the
		           desk shop's consumable stock — wrap the number in
		           ShopKit.ink so the value is white inside the grey line)
		`cap`      (L3a) replaces the button's small word for this state (the
		           loadout cards: EMPTY / SAVED); nil keeps spec.currency

		Owned (OWNED / EQUIP / EQUIPPED) shows the tilted OWNED stamp on the
		art; OWNED and EQUIP also desaturate the art tile and band. EQUIPPED
		keeps its colour: it is the one you have on.
	]]
	local function set(value: string?, state: string?, locked: boolean?, noteText: string?, cap: string?)
		if value then parts.val.Text = value end
		if noteText ~= nil then
			note.Text = noteText
			note.Visible = #noteText > 0
		end

		paintChip(parts, spec.currency, state, cap)
		b:SetAttribute("BSBuy", state == "BUY")

		local isLocked = locked == true or state == "OWNED" or state == "SOON" or state == "FLOOR"
		b:SetAttribute("BSLocked", isLocked)

		local owned = state == "OWNED" or state == "EQUIP" or state == "EQUIPPED"
		local c = accent
		if state == "OWNED" or state == "EQUIP" then c = desaturate(c, 0.72) end
		if isLocked and not owned then c = c:Lerp(OUTLINE, 0.45) end
		tileGrad.Color = tileSeq(c)
		band.BackgroundColor3 = c
		if howCap then howCap.BackgroundColor3 = c end
		stampF.Visible = owned
		if tick then tick.Visible = owned end
		title.TextTransparency = if isLocked and not owned then 0.35 else 0
		desc.TextTransparency = if isLocked and not owned then 0.3 else 0.06
		-- OCT6 ITEM ART: a real picture fades itself; only the stand-in has a tile
		art:SetAttribute("BSDim", isLocked and not owned)
		-- OCT6 POLISH: the stand-in's navy box half-shows the jewel tile behind it
		art.BackgroundTransparency = if art:GetAttribute("BSItemArt") then 1 elseif isLocked then 0.7 else 0.5
		if isLocked then pop.Scale = 1 end
	end

	set(nil, spec.state, nil)
	return b, set
end

-- ─────────────────────────────────────────────────────────────────────
-- FEATURED (the hero card)
-- ─────────────────────────────────────────────────────────────────────

-- a rising line chart in an LED box, from Frames (fixed aspect 2.2)
local CHART_ASPECT = 2.2
local CHART_PTS = { 0.12, 0.26, 0.2, 0.42, 0.36, 0.6, 0.55, 0.86 }

local function lineChart(parent: Instance): Frame
	local box = frame(parent, "Chart", LED_BG, 0)
	cornerS(box, 0.1)
	stroke(box, OUTLINE, 2, 0)
	aspect(box, CHART_ASPECT)
	ShopKit.gridLines(box, 6, 3, 0.55)
	local n = #CHART_PTS
	local function pt(i: number): (number, number)
		local x = 0.06 + (i - 1) / (n - 1) * 0.88
		local y = 0.86 - CHART_PTS[i] * 0.66
		return x, y
	end
	for i = 1, n - 1 do
		local x1, y1 = pt(i)
		local x2, y2 = pt(i + 1)
		-- in units of the box height: x spans CHART_ASPECT
		local dx, dy = (x2 - x1) * CHART_ASPECT, (y2 - y1)
		local len = math.sqrt(dx * dx + dy * dy) / CHART_ASPECT
		local seg = frame(box, "Seg", LED_GREEN, 0)
		seg.AnchorPoint = Vector2.new(0.5, 0.5)
		seg.Position = UDim2.fromScale((x1 + x2) / 2, (y1 + y2) / 2)
		seg.Size = UDim2.new(len, 1, 0, 3)     -- a 3 px line (hairline)
		seg.Rotation = math.deg(math.atan2(dy, dx))
	end
	local lx, ly = pt(n)
	local dot = frame(box, "Dot", LED_GREEN, 0)
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.fromScale(lx, ly)
	dot.Size = UDim2.fromScale(0.07, 0.07 * CHART_ASPECT)
	cornerS(dot, 0.5)
	stroke(dot, LED_GREEN, 3, 0.7)    -- glow
	local tag = label(box, 14, "▲ 4.2%", LED_GREEN, FACE.NUM)
	tag.Name = "Tag"
	tag.RichText = false
	tag.Position = UDim2.fromScale(0.06, 0.04)
	tag.Size = UDim2.fromScale(0.6, 0.28)
	return box
end

--[[
	The hero card (the menu shop puts THE SIGNING BONUS here). Same spec and
	the same `set` as a card, so the caller can paint it with the card's
	paint. A gold-framed navy grid panel (not rotated, so it clips and can
	shine), the art, the name big, the description, a rising LED chart, a
	red tilted rubber stamp (spec.stamp, default Config.SHOP_B.FEATURED_STAMP
	"STARTER DEAL"), and the price button. Returns (TextButton, set).

	Layout is Scale; the text column starts where the square art ends, which
	is a ratio of the two AbsoluteSizes worked out on every resize, and the
	chart drops out when the card is narrow (one-column menu).
]]
function ShopKit.featured(parent: Instance, spec: any): (TextButton, (string?, string?, boolean?, string?, string?) -> ())
	-- V8 MENU (2026-10-09): the hero card in card B's finish, wide. A white
	-- rim, a bright violet plate with the owner's sunburst and a glow behind
	-- the item, the name heavy and white, the price key on the right, the
	-- deal's word on a gold ribbon. (The LED chart and the red rubber stamp
	-- were the old "B shop" look.) Same signature, same `set`.
	local b = Instance.new("TextButton")
	b.Name = "Featured_" .. tostring(spec.id)
	b.AutoButtonColor = false
	b.Text = ""
	b.BackgroundTransparency = 1
	b.BorderSizePixel = 0
	b.Size = UDim2.new(1, 0, 0, ShopKit.FEATURED_H)
	b.Parent = parent

	local shadow = frame(b, "Shadow", Color3.fromRGB(0, 0, 0), 0.72)
	shadow.AnchorPoint = Vector2.new(0.5, 0.5)
	shadow.Position = UDim2.new(0.5, 0, 0.47, 8)
	shadow.Size = UDim2.fromScale(0.97, 0.88)
	cornerS(shadow, 0.1)
	local lip = frame(b, "Lip", Color3.fromRGB(10, 16, 32), 0)
	lip.AnchorPoint = Vector2.new(0.5, 0.5)
	lip.Position = UDim2.new(0.5, 0, 0.47, 3)
	lip.Size = UDim2.fromScale(0.985, 0.88)
	cornerS(lip, 0.1)

	local faceF = frame(b, "Face", WHITE, 0)
	faceF.AnchorPoint = Vector2.new(0.5, 0.5)
	faceF.Position = UDim2.fromScale(0.5, 0.47)
	faceF.Size = UDim2.fromScale(0.985, 0.88)
	cornerS(faceF, 0.1)
	gradient(faceF, ColorSequence.new(WHITE, Color3.fromRGB(207, 216, 234)), 90)
	local pop = Instance.new("UIScale")
	pop.Name = "Pop"
	pop.Parent = faceF

	local cols = BRIGHT[tostring(spec.plate or "PURPLE")] or BRIGHT.PURPLE
	local plate = frame(faceF, "Plate", WHITE, 0)
	plate.Position = UDim2.new(0, 3, 0, 3)       -- the white rim (padding)
	plate.Size = UDim2.new(1, -6, 1, -6)
	plate.ClipsDescendants = true
	cornerS(plate, 0.09)
	local plateGrad = gradient(plate, plateSeq(cols), 20)
	texCrop(plate, "SUNBURST", 700, 0.12, 0.5, 0.5, 0.74)
	texCrop(plate, "HALFTONE", 394, 0.95, 0.85, 0.3, 0.85)

	local art = ShopKit.placeholderArt(plate, tostring(spec.id), spec.kind)
	art.Position = UDim2.fromScale(0.02, 0.12)
	art.Size = UDim2.fromScale(0.3, 0.76)
	aspect(art, 1)
	art.ZIndex = plate.ZIndex + 2
	local artEdge = art:FindFirstChildOfClass("UIStroke")
	if artEdge then artEdge.Enabled = false end
	local glow = (Theme :: any).texture(plate, "GLOW", 0.4)
	if glow then
		glow.AnchorPoint = Vector2.new(0.5, 0.5)
		glow.Size = UDim2.fromScale(0.3, 1.1)
		aspect(glow, 1)
	end
	-- OCT6 POLISH: the starter deal's gift (Config.UI_ICONS.GIFT), on the art's corner
	if uiIcon("GIFT") ~= "" then
		local over = frame(plate, "GiftSlot", nil, 1)
		over.Position = art.Position
		over.Size = art.Size
		aspect(over, 1)
		over.ZIndex = plate.ZIndex + 3
		local g = iconImage(over, "Gift", uiIcon("GIFT"))
		g.AnchorPoint = Vector2.new(0.5, 0.5)
		g.Position = UDim2.fromScale(0.86, 0.16)
		g.Size = UDim2.fromScale(0.36, 0.36)
		g.Rotation = 6
	end

	local textCol = frame(plate, "Text", nil, 1)
	textCol.Size = UDim2.fromScale(0.5, 1)
	textCol.ZIndex = plate.ZIndex + 2

	-- the deal, on a gold ribbon (spec.stamp / SHOP_B.FEATURED_STAMP / kicker)
	local stampText = tostring(spec.stamp or knob("FEATURED_STAMP", spec.kicker or "FEATURED"))
	local rib = frame(textCol, "Kicker", WHITE, 0)
	rib.Position = UDim2.fromScale(0, 0.12)
	rib.AutomaticSize = Enum.AutomaticSize.X
	rib.Size = UDim2.fromScale(0, 0.15)
	cornerS(rib, 0.3)
	gradient(rib, ColorSequence.new(Color3.fromRGB(255, 227, 138), Color3.fromRGB(242, 180, 58)), 90)
	local kp = Instance.new("UIPadding")
	kp.PaddingLeft, kp.PaddingRight = UDim.new(0, 9), UDim.new(0, 9)   -- padding
	kp.Parent = rib
	local kl = label(rib, 14, track(string.upper(stampText)), Color3.fromRGB(58, 38, 0), FACE.HEAVY)
	kl.Name = "Word"
	kl.RichText = false
	kl.AutomaticSize = Enum.AutomaticSize.X
	kl.Size = UDim2.fromScale(0, 1)

	local title = label(textCol, 30, tostring(spec.title or spec.id), INK, FACE.HEAVY)
	title.Name = "Title"
	title.RichText = false
	title.Position = UDim2.fromScale(0, 0.3)
	title.Size = UDim2.fromScale(1, 0.24)
	title.TextTruncate = Enum.TextTruncate.AtEnd
	local titleDrop = (Theme :: any).textDrop(title, 2, Color3.new(0, 0, 0), 0.7)
	local _ = titleDrop

	local desc = label(textCol, 15, tostring(spec.desc or ""), INK, FACE.MED)
	desc.Name = "Desc"
	desc.TextTransparency = 0.08
	desc.TextWrapped = true
	desc.TextYAlignment = Enum.TextYAlignment.Top
	desc.TextTruncate = Enum.TextTruncate.AtEnd
	desc.Position = UDim2.fromScale(0, 0.56)
	desc.Size = UDim2.fromScale(1, 0.24)

	local note = label(textCol, 14, tostring(spec.note or ""), INK, FACE.HEAVY)
	note.Name = "Note"
	note.TextTransparency = 0.2
	note.Position = UDim2.fromScale(0, 0.8)
	note.Size = UDim2.fromScale(1, 0.13)
	note.TextTruncate = Enum.TextTruncate.AtEnd
	note.Visible = typeof(spec.note) == "string" and #spec.note > 0

	local chip, _cap, _val = ShopKit.chip(plate, tostring(spec.currency or "R$"), tostring(spec.value or "?"), spec.state)
	chip.AnchorPoint = Vector2.new(1, 0.5)
	chip.Position = UDim2.fromScale(0.975, 0.5)
	for _, d in ipairs(chip:GetDescendants()) do
		if d:IsA("GuiObject") then d.ZIndex = d.ZIndex + plate.ZIndex end
	end
	local parts = chipParts[chip]

	-- OWNED: the green stamp over the item
	local stampF = frame(plate, "OwnedStamp", WHITE, 0)
	stampF.AnchorPoint = Vector2.new(0.5, 0.5)
	stampF.AutomaticSize = Enum.AutomaticSize.X
	stampF.Size = UDim2.fromScale(0, 0.2)
	stampF.Rotation = -10
	stampF.ZIndex = 8
	stampF.Visible = false
	cornerS(stampF, 0.3)
	gradient(stampF, ColorSequence.new(Color3.fromRGB(75, 224, 138), Color3.fromRGB(31, 163, 90)), 90)
	stroke(stampF, WHITE, 2, 0)
	do
		local sp = Instance.new("UIPadding")
		sp.PaddingLeft, sp.PaddingRight = UDim.new(0, 10), UDim.new(0, 10)   -- padding
		sp.Parent = stampF
		local sw = label(stampF, 16, track("OWNED"), WHITE, FACE.HEAVY)
		sw.RichText = false
		sw.AutomaticSize = Enum.AutomaticSize.X
		sw.Size = UDim2.fromScale(0, 1)
		sw.ZIndex = 8
	end

	-- the text column starts where the square art ends
	local function relayout()
		local w, h = plate.AbsoluteSize.X, plate.AbsoluteSize.Y
		if w < 2 or h < 2 then return end
		local artW = (h * 0.76) / w
		local x0 = 0.02 + artW + 0.03
		local chipW = math.clamp((h * 1.05) / w, 0.14, 0.4)
		chip.Size = UDim2.fromScale(chipW, 0.3)
		textCol.Position = UDim2.fromScale(x0, 0)
		textCol.Size = UDim2.fromScale(math.max(0.975 - chipW - 0.03 - x0, 0.2), 1)
		if glow then glow.Position = UDim2.fromScale(0.02 + artW / 2, 0.5) end
		stampF.Position = UDim2.fromScale(0.02 + artW / 2, 0.55)
	end
	plate:GetPropertyChangedSignal("AbsoluteSize"):Connect(relayout)
	task.defer(relayout)

	if spec.onClick then
		b.MouseButton1Click:Connect(function()
			if b:GetAttribute("BSLocked") then return end
			spec.onClick()
		end)
	end
	ShopKit.pressable(b, pop, chip)

	local function set(value: string?, state: string?, locked: boolean?, noteText: string?, cap: string?)
		if value then parts.val.Text = value end
		if noteText ~= nil then
			note.Text = noteText
			note.Visible = #noteText > 0
		end
		paintChip(parts, tostring(spec.currency or "R$"), state, cap)
		b:SetAttribute("BSBuy", state == "BUY")
		local isLocked = locked == true or state == "OWNED" or state == "SOON" or state == "FLOOR"
		b:SetAttribute("BSLocked", isLocked)
		local owned = state == "OWNED" or state == "EQUIP" or state == "EQUIPPED"
		stampF.Visible = owned
		rib.Visible = not owned
		plateGrad.Color = plateSeq(cols, if owned then 0.5 elseif isLocked then 0.3 else 0)
		title.TextTransparency = if isLocked and not owned then 0.25 else 0
		if isLocked then pop.Scale = 1 end
	end
	set(nil, spec.state, nil)
	return b, set
end

-- ─────────────────────────────────────────────────────────────────────
-- CODES
-- ─────────────────────────────────────────────────────────────────────

--[[
	The codes panel (reference 03): a labelled input, a REDEEM button, and a
	status line that says what happened — without it a code that silently
	fails is indistinguishable from one that silently worked.

	`onRedeem(text)` gets the raw box contents; validation is the server's.
	OCT6 SHOP B: a "B" panel (navy grid, dark outline), the entry an LED box,
	the button gold. Fills its wrap (the callers' wraps are 132 tall), in
	Scale against that height.
]]
function ShopKit.codesPanel(parent: Instance, onRedeem: (string) -> (), opts: any?): (Frame, (string, boolean?) -> ())
	-- L3a: the same panel serves THE FLOOR BOSS's nameplate; `opts` renames
	-- the words on it and caps the box. No opts: the codes panel, unchanged.
	local o = opts or {}
	local H = 124
	local function fy(px: number): number return px / H end

	local p = frame(parent, o.name or "Codes", NAVY, 0)
	p.Position = UDim2.new(0, 4, 0, 4)          -- inset by the outline (padding)
	p.Size = UDim2.new(1, -8, 1, -8)
	p.ClipsDescendants = true
	cornerS(p, 0.08)
	stroke(p, OUTLINE, 4, 0)
	ShopKit.gridLines(p, 14, 3, 0.35)

	local title = label(p, 20, o.title or "CODES", INK, FACE.DISPLAY)
	title.Name = "Title"
	title.RichText = false
	title.Position = UDim2.fromScale(0.015, fy(6))
	title.Size = UDim2.fromScale(0.97, fy(26))
	textStroke(title, 2)

	local sub = label(p, TYPE.NOTE, o.sub or "Enter a community or update code to claim its reward.", INK, FACE.BODY)
	sub.Name = "Sub"
	sub.TextTransparency = 0.1
	sub.Position = UDim2.fromScale(0.015, fy(33))
	sub.Size = UDim2.fromScale(0.97, fy(18))
	sub.TextTruncate = Enum.TextTruncate.AtEnd

	local box = Instance.new("TextBox")
	box.Name = "Entry"
	box.BackgroundColor3 = LED_BG
	box.BackgroundTransparency = 0
	box.BorderSizePixel = 0
	box.ClearTextOnFocus = false
	box.PlaceholderText = o.placeholder or "ENTER CODE"
	box.PlaceholderColor3 = LABEL
	box.Text = ""
	box.TextColor3 = LED_GREEN
	box.FontFace = FACE.NUM
	box.TextSize = 16
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.Position = UDim2.fromScale(0.015, fy(56))
	box.Size = UDim2.fromScale(0.82, fy(38))
	cornerS(box, 0.2)
	stroke(box, OUTLINE, 3, 0)
	local bp = Instance.new("UIPadding")
	bp.PaddingLeft = UDim.new(0, 10)   -- padding
	bp.Parent = box
	box.Parent = p

	local go = Instance.new("TextButton")
	go.Name = "Redeem"
	go.AutoButtonColor = false
	go.BackgroundColor3 = WHITE
	go.BorderSizePixel = 0
	-- MENU FIXES (2026-10-12): a UIGradient tints everything its parent
	-- draws, the button's own Text included, so REDEEM came out gold-on-gold.
	-- The words live in a child label (a child is not under the parent's
	-- gradient), as the tab bar's "Label" does; the button draws no text.
	go.Text = ""
	go.AnchorPoint = Vector2.new(1, 0)
	go.Position = UDim2.fromScale(0.985, fy(56))
	go.Size = UDim2.fromScale(0.14, fy(38))
	cornerS(go, 0.25)
	stroke(go, OUTLINE, 3, 0)
	gradient(go, GOLD_SEQ, 90)
	local goLabel = label(go, 17, o.button or "REDEEM", OUTLINE, FACE.DISPLAY)
	goLabel.Name = "Label"
	goLabel.RichText = false
	goLabel.Size = UDim2.fromScale(1, 1)
	goLabel.TextXAlignment = Enum.TextXAlignment.Center
	goLabel.TextTruncate = Enum.TextTruncate.AtEnd
	goLabel.ZIndex = go.ZIndex
	local goPop = Instance.new("UIScale")
	goPop.Parent = go
	go.Parent = p
	ShopKit.pressable(go, goPop, nil)

	local status = label(p, TYPE.NOTE, o.status or "Enter a code above", LABEL, FACE.BODY)
	status.Name = "Status"
	status.Position = UDim2.fromScale(0.015, fy(100))
	status.Size = UDim2.fromScale(0.97, fy(18))
	status.TextTruncate = Enum.TextTruncate.AtEnd

	local function say(text: string, good: boolean?)
		status.Text = text
		status.TextColor3 = (good == true) and LED_GREEN or ((good == false) and DOWN or LABEL)
	end

	if tonumber(o.maxLength) then
		local cap = tonumber(o.maxLength) :: number
		box:GetPropertyChangedSignal("Text"):Connect(function()
			local n = utf8.len(box.Text)
			if n and n > cap then
				box.Text = box.Text:sub(1, (utf8.offset(box.Text, cap + 1) :: number) - 1)
			end
		end)
	end

	local function submit()
		local t = box.Text
		if #t == 0 and not o.allowEmpty then
			say(o.status or "Enter a code above")
			return
		end
		say("Checking...")
		onRedeem(t)
	end

	go.MouseButton1Click:Connect(submit)
	InputHints.hitPad(go, submit) -- S4: 38 logical tall
	box.FocusLost:Connect(function(enter) if enter then submit() end end)

	return p, say
end

-- unused-local guards for strict mode (kept for older callers' colour names)
local _ = UP; local _ = GOLD_DEEP; local _ = FIELD; local _ = corner

return ShopKit
