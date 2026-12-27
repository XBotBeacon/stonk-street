--!strict
--[[
	WallDisplays — the room's shared screens: the scrolling ticker, the quota
	board, and the news TV.

	Perf notes, same discipline as TerminalUI:
	  * The ticker is ONE Frame whose Position is animated. The labels inside it
	    are built once and never touched except when prices change. Scrolling a
	    single frame is one property write per render step.
	  * The content strip is duplicated end to end so the wrap is seamless
	    without ever re-laying-out anything.
	  * Text only refreshes at TEXT_HZ, not per frame.
	  * SurfaceGui.MaxDistance culls the whole thing for free when you walk away.

	That last line was the lie. MaxDistance culls the RENDER; it does not stop
	this script writing to boards nobody can see, and this file turned out to be
	the single biggest source of UI work in the game.

	Measured in Studio on the live floor, counting GuiObject property changes
	per second across every world surface:

	    WallDisplays / 5 tickers    3593 /sec     84% of all UI writes
	    TerminalUI  / 4 monitors     466 /sec
	    WallDisplays / news TV       180 /sec
	    HUD overlay                   20 /sec
	    WallDisplays / quota board     0 /sec

	Three things were wrong, and the quota board's zero is the clue to all of
	them — it scored zero because its strings genuinely never change, and the
	engine drops an assignment whose value is identical. Everything the ticker
	wrote DID change, because it recomputed every price string from scratch
	every time.

	  1. No visibility test of any kind. All five boards were scrolled every
	     frame and re-lettered four times a second whether they were behind you,
	     behind a wall, or ninety studs down the corridor.
	  2. One `string.format` per cell per tick — 100 of them per text tick for
	     five boards showing the same five assets. The prices are shared; the
	     strings should be built once and handed out.
	  3. `.Text` on a TextScaled label is not one property write. TextScaled
	     re-solves the glyph layout and fans the change out into TextBounds,
	     TextSize and friends — which is why 400 text writes a second measured
	     as 3593 property changes a second.

	So the rule for this file is now: compute the strings ONCE per tick, and
	only hand them to a board that is inside MaxDistance, facing the camera, and
	in front of the camera plane. A board that comes back into view refreshes on
	the very next frame rather than waiting for the next tick, so nothing is
	ever caught stale.

	NOTE: none of this changes how the boards LOOK. Geometry, fonts, colours,
	PixelsPerStud and MaxDistance are all untouched — the ticker's appearance is
	a separate job that is parked.

	── WHERE THE DATA COMES FROM ──────────────────────────────────────
	UI/MarketStore. The bootstrap-from-the-tick-stream rule this file invented —
	because the ticker and quota board came up blank when the MarketInit
	one-shot beat the script to the connection — is now the store's rule, for
	every surface. The intake that used to live here moved there wholesale.

	One behaviour DID change, and it is a fix. This file never rebased `opens`,
	so the wall ticker's % was the move since whenever this client first heard a
	price. The overlay terminal rebased its own at the opening bell, so the two
	surfaces showed different percentages for the same asset at the same moment.
	The store rebases once, at the bell, and both now read the day's move — the
	number reference frame 05 shows.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local UIFolder = script.Parent:WaitForChild("UI")
local Broadcast = require(UIFolder:WaitForChild("Broadcast"))
-- WHAT I LOOKED LIKE WHEN (EVENTS BATCH 2026-10-02): a headshot on the TV
local Throwback = require(UIFolder:WaitForChild("Throwback"))
-- OFFICE GAMES (2026-10-15): THE CORNER's bouncing wordmark, an overlay like Throwback
local Screensaver = require(UIFolder:WaitForChild("Screensaver"))
local MarketStore = require(UIFolder:WaitForChild("MarketStore"))

local SetPiece = Remotes.get("SetPiece")

local TEXT_HZ = 4
--[[
	Face widths per second. Tied to CELL_FRAC: an asset is now twice as wide, so
	at the old 0.055 a full pass of the list would have taken 207s against a
	300s trading day — you would see each asset barely once. Raised so a pass
	takes ~127s, near the ~102s it took before, while still being slower in
	characters-per-second than the old value, because the point of the change
	was to make the thing readable.
]]
local SCROLL_SPEED = 0.09
local MAX_DISTANCE = 90
-- How far past edge-on a face has to turn before it counts as visible. A
-- SurfaceGui draws on one face only, so anything at or behind edge-on is
-- showing nothing at all.
-- TODO(config): WALLDISPLAYS_FACE_EPSILON
local FACE_EPSILON = 0.05
-- Extra slack, in studs, on the behind-the-camera test. These boards are wide
-- (the ticker face is 19.4 studs), so the part's centre can sit behind the
-- camera plane while half the board is still on screen; the board's own radius
-- is added to this.
-- TODO(config): WALLDISPLAYS_BEHIND_TOLERANCE
local BEHIND_TOLERANCE = 4

local UP    = Color3.fromRGB(46, 204, 64)
local DOWN  = Color3.fromRGB(231, 76, 60)
local FLAT  = Color3.fromRGB(150, 165, 185)
local INK   = Color3.fromRGB(232, 240, 250)
local DIM   = Color3.fromRGB(128, 146, 172)
local PANEL = Color3.fromRGB(10, 13, 20)

-- The store's own tables, hoisted. Stable objects for the session, so this
-- costs one index per read in rebuildStrings, exactly as the local copies did.
local prices = MarketStore.prices
local opens = MarketStore.opens

local FACES = {
	Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Top,
	Enum.NormalId.Bottom, Enum.NormalId.Left, Enum.NormalId.Right,
}
-- Area of each face, from the part's own Size.
local function faceArea(size: Vector3, f: Enum.NormalId): number
	if f == Enum.NormalId.Front or f == Enum.NormalId.Back then return size.X * size.Y end
	if f == Enum.NormalId.Top or f == Enum.NormalId.Bottom then return size.X * size.Z end
	return size.Z * size.Y
end

--[[
	Picking the face a SurfaceGui should live on is not just "which way is out".
	The imported MeshParts carry a baked rotation, so a screen's big flat face is
	often Top or Right in part-local terms. Choosing purely by direction put the
	quota board's GUI on a 0.1-stud edge and it rendered black.

	So: among faces that point outward at all, take the one with the LARGEST AREA.
	That is always the flat front of a screen.
]]
local function outwardFace(part: BasePart): Enum.NormalId
	local model = part:FindFirstAncestorOfClass("Model")
	local centre = model and model:GetPivot().Position or part.Position
	local away = part.Position - centre
	away = Vector3.new(away.X, 0, away.Z)
	if away.Magnitude < 0.05 then
		away = part.CFrame:VectorToWorldSpace(Vector3.new(0, 0, -1))
		away = Vector3.new(away.X, 0, away.Z)
		if away.Magnitude < 0.05 then away = Vector3.new(0, 0, -1) end
	end
	away = away.Unit

	local best, bestScore = Enum.NormalId.Front, -math.huge
	for _, f in ipairs(FACES) do
		local n = part.CFrame:VectorToWorldSpace(Vector3.FromNormalId(f))
		if math.abs(n.Y) < 0.8 then                  -- must be a wall-facing side
			local d = n:Dot(away)
			if d > 0.25 then                          -- points outward at all
				local score = faceArea(part.Size, f) * (0.5 + d)
				if score > bestScore then bestScore, best = score, f end
			end
		end
	end
	return best
end

local function makeGui(part: BasePart, pps: number): SurfaceGui
	local old = part:FindFirstChild("WallGui")
	if old then old:Destroy() end
	local g = Instance.new("SurfaceGui")
	g.Name = "WallGui"
	g.Face = outwardFace(part)
	--[[
		SIZINGMODE IS THE WHOLE BALLGAME. A SurfaceGui defaults to
		`FixedSize` with an 800x600 CanvasSize, and in that mode
		`PixelsPerStud` IS IGNORED ENTIRELY. Every world screen in this game
		was built without setting it, so every one of them was stretching an
		800x600 canvas onto a face of a completely different shape:

		    TKR_Face      19.40 x 2.02 studs   ->  7.22x vertical squash
		    BUL_Plaque     1.90 x 0.38         ->  3.75x
		    QTA_Screen    11.66 x 3.34         ->  2.62x
		    CSH_Display    0.85 x 0.31         ->  2.08x
		    BBH_StreakFace 5.60 x 2.60         ->  1.62x
		    TV_Screen      9.56 x 5.28         ->  1.36x
		    CRT_Screen     2.16 x 1.46         ->  1.11x

		On the ticker that meant one canvas pixel was 0.024 studs wide and
		0.0034 studs tall, so every glyph was squashed 7.2x. The type was not
		small, it was FLAT — which is why making the boxes taller and the cells
		wider moved it so little. Andrew's word for it was "smushed", and
		that was the literally correct description.

		With PixelsPerStud the canvas is part.Size * PixelsPerStud, pixels are
		square, and the PPS values this file has always set finally mean
		something.
	]]
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = pps
	g.MaxDistance = MAX_DISTANCE
	g.LightInfluence = 0
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.ResetOnSpawn = false
	g.Parent = part
	return g
end

--[[
	Everything drawn on a wall carries the three numbers needed to decide
	whether it is worth writing to: the face normal in world space, the board's
	radius, and when it last took a text refresh.

	The furnishings never move, so the normal and the radius are computed once
	at build time and the per-frame test is three dot products.
]]
type Board = {
	part: BasePart,
	normal: Vector3,
	radius: number,
	textTick: number,
}

local function board(part: BasePart, gui: SurfaceGui): Board
	return {
		part = part,
		normal = part.CFrame:VectorToWorldSpace(Vector3.FromNormalId(gui.Face)),
		radius = part.Size.Magnitude * 0.5,
		textTick = -1,
	}
end

-- Could a player actually see anything on this board right now?
local function isVisible(b: Board, camPos: Vector3, camLook: Vector3): boolean
	local to = b.part.Position - camPos
	local d = to.Magnitude
	if d > MAX_DISTANCE or d < 1e-3 then return false end
	-- face pointing away from the camera => a SurfaceGui showing its back
	if b.normal:Dot(to / d) >= -FACE_EPSILON then return false end
	-- entirely behind the camera plane
	if camLook:Dot(to) <= -(b.radius + BEHIND_TOLERANCE) then return false end
	return true
end

--[[
	── FATTEN ─────────────────────────────────────────────────────────
	A UIStroke in the glyph's own colour, at a FIXED small thickness.

	This used to solve a thickness per label as 8% of that label's glyph
	height, with a clamp, a worst-case sizer string per field, and a deferred
	pass that waited for fonts to load before re-solving. All of that is gone,
	and the reason it is gone is worth recording.

	The proportional rule was written while every world SurfaceGui was
	distorted (SizingMode was FixedSize — see makeGui). The ticker's type was
	being squashed 7.2x, so it genuinely was hairline, and a stroke scaled to
	the glyph was a reasonable-looking way to rescue it. Once the distortion
	was fixed the glyphs went from 6 screen pixels of ink to 36, and the same
	rule produced a 6px stroke on a 96px glyph — drawn OUTWARD on every side,
	which expanded each character into its neighbours and turned the board into
	a solid green bar. Andrew's description was "one color, too bold,
	minimal separation between characters, looks like a blob", and all three of
	those were this stroke.

	A CONSTANT thickness is self-regulating, which is what the proportional
	rule was trying and failing to be:

	    em  20 canvas px (quota header)   1.0px stroke = 5.0%   a real lift
	    em  96 canvas px (ticker)         1.0px stroke = 1.0%   invisible

	Small text gets helped, large text is left alone, and nothing has to know
	how big the glyph will turn out to be. That deletes the box arithmetic, the
	TextScaled solver, the per-field sizer strings and the font-load race in one
	go — a stroke that does not depend on the glyph size cannot be measured
	wrong.

	At the ticker's PPS 50 this is 0.54 screen px at 30 studs: it firms up the
	antialiasing and adds no weight. On the quota board at PPS 42 it is 0.64
	screen px against 8-16px type, which is where a stroke still earns its keep.
]]
-- TODO(config): WALLDISPLAYS_STROKE_PX
local STROKE_PX = 1.0

local function fatten(t: TextLabel)
	local s = Instance.new("UIStroke")
	s.Color = t.TextColor3
	s.Thickness = STROKE_PX
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.Parent = t
	t:GetPropertyChangedSignal("TextColor3"):Connect(function() s.Color = t.TextColor3 end)
	return t
end

local function label(parent: Instance, size: UDim2, pos: UDim2, font: Enum.Font, colour: Color3): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size, t.Position = size, pos
	t.Font, t.TextColor3 = font, colour
	t.TextScaled = true
	t.Text = ""
	t.Parent = parent
	return t
end

-- ══════════════════════════════════════════════════════════════════
-- TICKER
-- ══════════════════════════════════════════════════════════════════
type Cell = { root: Frame, name: TextLabel, price: TextLabel, chg: TextLabel, index: number, slot: number, tick: number }
type Ticker = { board: Board, strip: Frame, cells: { Cell }, segment: number }
local tickers: { Ticker } = {}

--[[
	Ticker geometry.

	CELL_FRAC is how much of ONE segment's width a single asset occupies, and it
	is the ONLY thing that controls how tall the type can be. That is worth
	spelling out, because it is not obvious and it was got wrong twice.

	TextScaled fits text to whichever of the box's width and height runs out
	first. These cells are enormously wider than they are tall, so the string
	always hit the WIDTH wall long before it used the band's height, and the
	leftover height showed up as a thin line of type floating in a fat black
	bar. Making the label boxes taller does nothing on its own: the text was
	never height-limited. The only way to get taller glyphs is to give the
	string more WIDTH, which means a wider cell, which means fewer assets
	visible at once. There is no third option; it is arithmetic.

	Measured on the real 1358 x 141 surface. Worst-case width at TextSize 100 is
	307 for the widest ticker (STONK), 336 for a 7-character price and 395 for
	"\u{25BC} 99.99%" — 1038 together. Full-height type is ~135px, so a cell has
	to be 1038/100 * 135 * 1.1 = 1547px. It was 760.

	    CELL_FRAC   cell px   glyph   ink as % of band   assets per segment
	        0.56       760    71-101        35-50%              1.79
	        1.14      1547      135           67%               0.88

	So the type roughly doubles and the wall shows about half as many assets at
	a time. Five segments still means five assets on the wall at once, and the
	scroll brings the rest round. If that trade is ever unwanted, the dials are:
	0.85 of band height -> CELL_FRAC 1.01 (0.99 per segment), or drop the % and
	keep only the arrow -> CELL_FRAC 0.76 (1.31 per segment).

	One COPY is the whole asset list. The strip holds two copies back to back so
	the wrap is seamless. Each segment is one face wide and sits next to the last,
	so segment k simply reads the strip one face further along — that is what
	makes five separate boards read as a single continuous ticker.
]]
local CELL_FRAC = 1.14
local N = #Config.ASSETS
local COPY = N * CELL_FRAC          -- one full pass, in face widths
local STRIP = COPY * 2              -- two copies

-- brighter than the UI greens: these are meant to read as LEDs
--[[
	The symbol's colour, and why it is not the asset's colour any more.

	It was `Config.ASSETS[i].color`, and those are WORLD-PROP colours. STONK's
	is rgb(46,204,64) — literally green — and BNN, DOGZ and BTC read as red or
	orange. So on a board where green means up and red means down, the symbol
	was shouting the same two words as the arrow next to it, and a STONK cell
	rendered as green-white-green. DESIGN_SYSTEM is explicit: "Never use green
	or red decoratively — on a trading floor those two colours are
	information."

	Amber is DESIGN_SYSTEM's screen accent (245,179,1), it is what real trading
	boards letter their symbols in, and it collides with nothing. Three
	meanings, three colours: amber names it, white prices it, green/red says
	which way it went.

	(L1b, 2026-10-04) Each symbol is now lettered in its asset's
	`Config.ASSETS[].uiColor` (via Config.assetInk), chosen for type: never
	green or red, all distinct, readable on navy. LED_SYMBOL is the fallback
	Config.assetInk returns for an asset without one.
]]
local LED_SYMBOL = Color3.fromRGB(245, 179, 1)

local LED_UP   = Color3.fromRGB(60, 240, 90)
local LED_DOWN = Color3.fromRGB(255, 72, 64)
local LED_INK  = Color3.fromRGB(246, 250, 255)

--[[
	PPS 50, not 70, and the reason is a hard engine ceiling: TEXTSCALED NEVER
	GOES ABOVE TEXTSIZE 100. Verified directly — a label in a 1200x500 box
	renders "BTC" at exactly 100, and a UITextSizeConstraint with MaxTextSize
	200 or 400 does not raise it.

	So a canvas taller than about 143px can never have text that fills it, no
	matter how big the boxes are. This band is 2.016 studs: at PPS 70 the
	canvas is 141px tall and the 100 cap leaves the type at 71% of the band
	before cap-height is even accounted for. At PPS 50 the canvas is 101px
	tall, the cap and the band coincide, and the glyph fills it.

	50 px/stud is still 1.9x oversampled against the ~27 screen px/stud a
	player gets at 30 studs, so nothing softens.
]]
local function buildTicker(part: BasePart): Ticker
	local gui = makeGui(part, 50)
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(6, 7, 10)
	bg.BorderSizePixel = 0
	bg.ClipsDescendants = true
	bg.Parent = gui

	local strip = Instance.new("Frame")
	strip.BackgroundTransparency = 1
	strip.Size = UDim2.fromScale(STRIP, 1)
	strip.Parent = bg

	local cellScale = CELL_FRAC / STRIP
	local cells = {}
	for copy = 0, 1 do
		for i = 1, N do
			local a = Config.ASSETS[i]
			local root = Instance.new("Frame")
			root.BackgroundTransparency = 1
			root.Size = UDim2.fromScale(cellScale, 1)
			root.Position = UDim2.fromScale((copy * N + (i - 1)) * cellScale, 0)
			root.Parent = strip

			--[[
				Heights are 0.96 so the glyph is limited by the band and not by
				the box, and the widths are in proportion to each field's own
				worst-case string (307 / 336 / 395 at TextSize 100) rather than
				the old flat 24 / 32 / 34. Sizing them proportionally is what
				makes all three land on the same glyph size: before this, a
				short ticker like BTC rendered at 101px next to a long one like
				STONK at 59px in an identical box.
			]]
			--[[
				All three fields are Code, the monospace face, and that is the
				fix for "minimal separation between characters". Measured at
				TextSize 100: Code's space is 48px against Gotham's 23, and
				every character has the same advance, so nothing crowds its
				neighbour. It is also lighter than GothamBlack, which answers
				"too bold", and NARROWER — "STONK" is 240 wide against 307 —
				so the type renders bigger in the same cell rather than smaller.

				Widths are in proportion to each field's worst case in Code
				(240 / 336 / 408) so all three still land on the same glyph.
			]]
			local nm = label(root, UDim2.fromScale(0.222, 0.96), UDim2.fromScale(0.015, 0.02), Enum.Font.Code, Config.assetInk(a))
			nm.TextXAlignment = Enum.TextXAlignment.Left
			nm.Text = a.id
			fatten(nm)

			local pr = label(root, UDim2.fromScale(0.310, 0.96), UDim2.fromScale(0.262, 0.02), Enum.Font.Code, LED_INK)
			pr.TextXAlignment = Enum.TextXAlignment.Left
			fatten(pr)

			local ch = label(root, UDim2.fromScale(0.377, 0.96), UDim2.fromScale(0.597, 0.02), Enum.Font.Code, FLAT)
			ch.TextXAlignment = Enum.TextXAlignment.Left
			fatten(ch)

			-- slot: where this cell sits on the strip, in cells (PERF 2026-10-11)
			table.insert(cells, { root = root, name = nm, price = pr, chg = ch, index = i,
				slot = copy * N + (i - 1), tick = -1 })
		end
	end

	local seg = part:FindFirstAncestorOfClass("Model")
	local idx = seg and seg:GetAttribute("TickerIndex") or 0
	return { board = board(part, gui), strip = strip, cells = cells, segment = tonumber(idx) or 0 }
end

-- ══════════════════════════════════════════════════════════════════
-- QUOTA BOARD
-- ══════════════════════════════════════════════════════════════════
type Quota = { board: Board, day: TextLabel, target: TextLabel, bank: TextLabel, bar: Frame, status: TextLabel }
local quotas: { Quota } = {}

--[[
	-- OCT6 F3b: the quota board, redesigned (the owner: "looks bad"). The
	old board was four colours of mixed-weight type on near-black — an
	orange-gold QUOTA, a green BANK, a red SHORT BY, the market regime
	squeezed onto the DAY row ("DAY 1 QUOTA SELL OFF").

	Now it is the game's own palette, navy + gold + white, in one clear
	order, read top to bottom from across the floor:

	    DAY 3 OF 7                              $32,500 TO GO     header
	    ─────────────────────────── gold rule ──────────────────────
	    QUOTA                         BANK                         gold labels
	    $120,000                      $87,500                      white values
	    [██████████████████████████░░░░░░░░░░]                     the bar

	Labels gold, values white (grey never), green only for "met". The
	regime is gone from here — it is the terminal's word, and it was the
	thing crowding the DAY row. The screen is 11.66 x 3.34 studs at PPS 42
	(490 x 140 canvas); at 30 studs a stud is ~20 screen px, so the values
	(0.33 of the height = 1.1 studs) read ~22 px, the header ~15 px, the
	labels ~12 px.

	And it is LIVE now: day / quota / bank used to be three locals set once
	at load ("state the round system will own later") and never written, so
	the board said DAY 1 and the starting bank all run. It now listens to
	PhaseChanged and the per-player state push, like the HUD does.
]]
local Q_NAVY = Color3.fromRGB(14, 24, 44)
local Q_TRACK = Color3.fromRGB(30, 44, 72)
local Q_GOLD = Color3.fromRGB(245, 179, 1)
local Q_WHITE = Color3.fromRGB(246, 249, 255)

local function buildQuota(part: BasePart): Quota
	local gui = makeGui(part, 42)
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Q_NAVY
	bg.BorderSizePixel = 0
	bg.Parent = gui
	-- a thin gold keyline round the screen, inside the bezel
	local edge = Instance.new("UIStroke")
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Color = Q_GOLD
	edge.Thickness = 3
	edge.Parent = bg

	-- header: the day (white, heaviest) and what is left to do (right)
	local day = label(bg, UDim2.fromScale(0.46, 0.22), UDim2.fromScale(0.03, 0.05), Enum.Font.GothamBlack, Q_WHITE)
	day.TextXAlignment = Enum.TextXAlignment.Left
	fatten(day)
	local status = label(bg, UDim2.fromScale(0.46, 0.22), UDim2.fromScale(0.51, 0.05), Enum.Font.GothamBlack, Q_WHITE)
	status.TextXAlignment = Enum.TextXAlignment.Right
	fatten(status)

	local rule = Instance.new("Frame")
	rule.Size = UDim2.fromScale(0.94, 0.018)
	rule.Position = UDim2.fromScale(0.03, 0.3)
	rule.BackgroundColor3 = Q_GOLD
	rule.BorderSizePixel = 0
	rule.Parent = bg

	-- two columns: a gold label over a big white value
	local function column(x: number, caption: string): TextLabel
		-- OCT6 LEAD: 0.15 tall read 10 px from 30 studs (measured); 0.2 reads ~13
		local cap = label(bg, UDim2.fromScale(0.44, 0.19), UDim2.fromScale(x, 0.325), Enum.Font.GothamBold, Q_GOLD)
		cap.TextXAlignment = Enum.TextXAlignment.Left
		cap.Text = caption
		fatten(cap)
		local v = label(bg, UDim2.fromScale(0.44, 0.33), UDim2.fromScale(x, 0.52), Enum.Font.GothamBlack, Q_WHITE)
		v.TextXAlignment = Enum.TextXAlignment.Left
		fatten(v)
		return v
	end
	local target = column(0.03, "QUOTA")
	local bank = column(0.52, "BANK")

	local track = Instance.new("Frame")
	track.Size = UDim2.fromScale(0.94, 0.07)
	track.Position = UDim2.fromScale(0.03, 0.87)
	track.BackgroundColor3 = Q_TRACK
	track.BorderSizePixel = 0
	track.Parent = bg
	local tc = Instance.new("UICorner")
	tc.CornerRadius = UDim.new(0.5, 0)
	tc.Parent = track

	local bar = Instance.new("Frame")
	bar.Size = UDim2.fromScale(0, 1)
	bar.BackgroundColor3 = Q_GOLD
	bar.BorderSizePixel = 0
	bar.Parent = track
	local bc = Instance.new("UICorner")
	bc.CornerRadius = UDim.new(0.5, 0)
	bc.Parent = bar

	return { board = board(part, gui), day = day, target = target, bank = bank, bar = bar, status = status }
end

-- ══════════════════════════════════════════════════════════════════
-- NEWS TV  (frame 08: LIVE badge + headline crawl)
-- ══════════════════════════════════════════════════════════════════
type TV = { board: Board, headline: TextLabel, crawl: Frame, crawlText: TextLabel, cast: any }
local tvs: { TV } = {}

local function buildTV(part: BasePart): TV
	local gui = makeGui(part, 44)
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(24, 34, 52)
	bg.BorderSizePixel = 0
	bg.ClipsDescendants = true
	bg.Parent = gui

	local studio = Instance.new("Frame")
	studio.Size = UDim2.fromScale(1, 0.76)
	studio.BackgroundColor3 = Color3.fromRGB(38, 52, 76)
	studio.BorderSizePixel = 0
	studio.Parent = bg

	local net = label(studio, UDim2.fromScale(0.3, 0.16), UDim2.fromScale(0.03, 0.05), Enum.Font.GothamBlack, Color3.fromRGB(210, 224, 244))
	net.TextXAlignment = Enum.TextXAlignment.Left
	net.Text = "BNN"
	fatten(net)

	local headline = label(studio, UDim2.fromScale(0.94, 0.30), UDim2.fromScale(0.03, 0.48), Enum.Font.GothamBold, Color3.fromRGB(236, 244, 255))
	headline.TextXAlignment = Enum.TextXAlignment.Left
	headline.TextWrapped = true
	fatten(headline)

	local lower = Instance.new("Frame")
	lower.Size = UDim2.fromScale(1, 0.24)
	lower.Position = UDim2.fromScale(0, 0.76)
	lower.BackgroundColor3 = Color3.fromRGB(12, 14, 20)
	lower.BorderSizePixel = 0
	lower.ClipsDescendants = true
	lower.Parent = bg

	local live = Instance.new("Frame")
	live.Size = UDim2.fromScale(0.14, 0.62)
	live.Position = UDim2.fromScale(0.02, 0.19)
	live.BackgroundColor3 = Color3.fromRGB(205, 40, 40)
	live.BorderSizePixel = 0
	live.Parent = lower
	local liveT = label(live, UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), Enum.Font.GothamBlack, Color3.new(1, 1, 1))
	liveT.Text = "LIVE"
	fatten(liveT)

	-- OCT3 PLAYTEST W5: the crawl is one TV wide and its text is as long as
	-- its copy (CRAWL_CHAR per character), so a real 80-character headline
	-- keeps the same letter height as a short one instead of being
	-- TextScaled into a fixed box. The LIVE badge sits above it.
	live.ZIndex = 3
	liveT.ZIndex = 3
	local crawl = Instance.new("Frame")
	crawl.BackgroundTransparency = 1
	crawl.Size = UDim2.fromScale(1, 1)
	crawl.Position = UDim2.fromScale(1, 0)
	crawl.ZIndex = 2
	crawl.Parent = lower

	local crawlText = label(crawl, UDim2.fromScale(1, 0.6), UDim2.fromScale(0, 0.2), Enum.Font.GothamBold, Color3.fromRGB(240, 244, 250))
	crawlText.TextXAlignment = Enum.TextXAlignment.Left
	crawlText.ZIndex = 2
	fatten(crawlText)

	-- The cut-away overlay. Built with the TV rather than on demand, because
	-- a ViewportFrame that clones a set the first time it is needed drops
	-- frames at exactly the moment everyone is looking at it.
	local cast = Broadcast.new(bg)

	--[[
		The cut-away is part of this surface, so it gets the same treatment as
		the rest of it — a broadcast lower third rendered hairline while the
		ticker beside it is stroked would read as two different screens.

		Swept rather than listed, because Broadcast owns its own layout and
		builds a different set of labels depending on whether the set model
		replicated. Anything it adds later is picked up for free.
	]]
	for _, d in ipairs(bg:GetDescendants()) do
		if d:IsA("TextLabel") and not d:FindFirstChildWhichIsA("UIStroke") then
			fatten(d)
		end
	end

	return { board = board(part, gui), headline = headline, crawl = crawl,
		crawlText = crawlText, cast = cast, throwback = Throwback.new(bg), screensaver = Screensaver.new(bg) }
end

-- ══════════════════════════════════════════════════════════════════
local function collect()
	tickers, quotas, tvs = {}, {}, {}
	for _, d in ipairs(Workspace:GetDescendants()) do
		if d:IsA("BasePart") then
			if d.Name == "TKR_Face" then
				table.insert(tickers, buildTicker(d))
			elseif d.Name == "QTA_Screen" then
				table.insert(quotas, buildQuota(d))
			elseif d.Name == "TV_Screen" then
				table.insert(tvs, buildTV(d))
			end
		end
	end
	return #tickers, #quotas, #tvs
end

--[[
	The TV cuts to a podium when the loudest source on the feed says something
	big, and cuts back on its own after `hold`. The server also sends an
	explicit broadcastEnd on the closing bell, so a broadcast cannot be left
	standing on the wall through the shop phase.

	Fired to everyone at once, deliberately: the whole point is that the room
	all looks up at the same moment.
]]
SetPiece.OnClientEvent:Connect(function(p)
	if type(p) ~= "table" then return end
	for _, tv in ipairs(tvs) do
		if p.kind == "broadcast" then
			tv.cast:show(p)
		elseif p.kind == "broadcastEnd" then
			tv.cast:hide()
		elseif p.kind == "throwback" then
			tv.throwback:show(p)
		elseif p.kind == "screensaver" then
			tv.screensaver:show(p)
		elseif p.kind == "screensaverEnd" then
			tv.screensaver:hide()
		elseif p.kind == "clearFx" then
			-- the bell
			tv.throwback:hide()
			tv.screensaver:hide()
		end
	end
end)

task.spawn(function()
	local map = Workspace:WaitForChild("BrokeStreet_Map", 30)
	if not map then return end
	map:WaitForChild("Furnishings", 30)
	task.wait(0.4)
	local t, q, v = collect()
	print(("[WallDisplays] %d ticker(s), %d quota board(s), %d TV(s)"):format(t, q, v))
end)

-- ── state the round system will own later ──────────────────────────
local day, quota, bank = 1, Config.getQuota(1, 1.0), Config.STARTING_BANK
-- OCT6 F3b: the board follows the real round (it never did — see buildQuota)
local dayCap = 0
local function takeRound(st: any)
	if type(st) ~= "table" then return end
	if tonumber(st.day) then day = tonumber(st.day) :: number end
	if tonumber(st.quota) and (tonumber(st.quota) :: number) > 0 then quota = tonumber(st.quota) :: number end
	if tonumber(st.bank) then bank = tonumber(st.bank) :: number end
	if tonumber(st.dayCap) then dayCap = tonumber(st.dayCap) :: number end
end
Remotes.get("PhaseChanged").OnClientEvent:Connect(takeRound)
Remotes.get("TradeResult").OnClientEvent:Connect(function(msg)
	if type(msg) == "table" and msg.kind == "state" then takeRound(msg.state) end
end)
local headlines = {
	"TRAMP: YOU'LL BE TIRED OF WINNING",
	"FED HOLDS RATES, TRADERS UNIMPRESSED",
	"BANANACORP CEO SELLS ENTIRE STAKE",
	"OIL SURGES ON SUPPLY FEARS",
	"ANALYSTS: 'NOBODY KNOWS ANYTHING'",
}
local headlineIdx = 1
task.spawn(function()
	while true do
		task.wait(11)
		headlineIdx = headlineIdx % #headlines + 1
	end
end)

--[[
	OCT3 PLAYTEST W5: the TV reads the REAL wire. The five lines above were a
	placeholder that never got replaced, so the studio card cycled the same
	five jokes all run while the feed, the phone and the LIVE card said
	something else. Now the newest post is the studio headline and the two
	before it run in the crawl; the placeholder only shows until the first
	post of the session arrives. Text only — nothing about signal is sent.
]]
local NewsPost = Remotes.get("NewsPost")
local wire: { string } = {}
local function tvLine(p: any): string?
	if type(p) ~= "table" or type(p.text) ~= "string" or p.text == "" then return nil end
	local src = p.source
	if src == "LCT" or src == "DESK" then return string.upper(p.text) end
	local who = type(p.display) == "string" and p.display or tostring(src or "")
	return string.upper(who) .. ": " .. string.upper(p.text)
end
NewsPost.OnClientEvent:Connect(function(p)
	local line = tvLine(p)
	if not line then return end
	table.insert(wire, 1, line)
	while #wire > 3 do table.remove(wire) end
	headlines = wire
	headlineIdx = 1
end)

local textAccum, scroll = 0, 0
local TEXT_DT = 1 / TEXT_HZ

--[[
	Shared render state, rebuilt once per text tick and then handed to whichever
	boards are visible. Five boards all show the same five assets, so building
	the strings per board was doing the same `string.format` ten times over.

	`textTick` is the generation counter. A board writes itself when its own
	`textTick` is behind the global one, which means a board that comes back
	into view catches up on the very next frame instead of waiting up to 250ms.
]]
local textTick = 0
local cellPrice: { string } = {}
local cellChange: { string } = {}
local cellColour: { Color3 } = {}
local qDay, qTarget, qBank, qStatus = "", "", "", ""
local qBankCol, qStatusCol, qBarCol = INK, INK, UP
local qBarFrac = 0
local tvHeadline, tvCrawl = "", ""

-- The reverse/gsub comma trick is not free; it used to run twice per quota
-- board per tick. Run it once per tick instead.
local function commas(n: number): string
	local s = ("%d"):format(n):reverse():gsub("(%d%d%d)", "%1,")
	return (s:reverse():gsub("^,", ""))
end

local function rebuildStrings()
	textTick += 1

	for i = 1, #Config.ASSETS do
		local p, o = prices[i], opens[i]
		if p and o then
			local pct = (p - o) / math.max(o, 1e-6) * 100
			cellPrice[i] = string.format("%.2f", p)
			cellChange[i] = string.format("%s%.2f%%", pct >= 0 and "▲ " or "▼ ", math.abs(pct))
			cellColour[i] = pct >= 0.005 and LED_UP or (pct <= -0.005 and LED_DOWN or FLAT)
		end
	end

	-- OCT6 F3b: the redesigned quota board (navy + gold + white)
	local d = math.max(day, 1)
	qDay = if dayCap > 0 then ("DAY %d OF %d"):format(d, dayCap) else ("DAY %d"):format(d)
	local function money(n: number): string
		if math.abs(n) >= 1e6 then return ("$%.2fM"):format(n / 1e6) end
		return "$" .. commas(math.floor(n))
	end
	qTarget = money(quota)
	qBank = money(bank)
	local met = bank >= quota
	qBankCol = if met then UP else Color3.fromRGB(246, 249, 255)
	qBarFrac = math.clamp(bank / math.max(quota, 1), 0, 1)
	qBarCol = if met then UP else Color3.fromRGB(245, 179, 1)
	qStatus = if met then "QUOTA MET" else (money(math.max(quota - bank, 0)) .. " TO GO")
	qStatusCol = if met then UP else Color3.fromRGB(246, 249, 255)

	if headlines == wire then
		-- live: newest on the card, the older ones in the crawl
		tvHeadline = wire[1] or ""
		local rest = {}
		for i = 2, #wire do table.insert(rest, wire[i]) end
		if #rest == 0 then rest = { wire[1] or "" } end
		tvCrawl = table.concat(rest, "     •     ") .. "     •     "
	else
		tvHeadline = headlines[headlineIdx]
		tvCrawl = headlines[headlineIdx % #headlines + 1] .. "     •     "
			.. headlines[(headlineIdx + 1) % #headlines + 1] .. "     •     "
	end
end

--[[
	PERF 2026-10-11 (docs/PERF_2026-10-11.md). This was the single most
	expensive thing any client script did: 60% of all client script time in a
	trading-day profile, nearly all of it inside the TextLabel.Text setter.
	Every label here is TextScaled with a UIStroke, so each write re-fits the
	glyph size and re-renders the SurfaceGui, and the old loop wrote all
	2 x N cells of every visible board, four times a second, although a board
	only ever SHOWS one or two of them (bg clips the strip to one face width).

	Now a cell is painted only when it overlaps the board's window (plus a
	sliver, PAINT_EDGE), at most once per text tick, and nothing is written
	that would not change. The strip's Position is written in this same
	Heartbeat, so a cell scrolling in is painted on the very frame it first
	reaches the edge — before that frame renders — and what is on the wall is
	exactly what the old loop showed. `offset` is the strip's scroll for this
	board, in face widths.
]]
local PAINT_EDGE = 0.05   -- face widths of slack either side of the window
local function setText(l: TextLabel, s: string)
	if l.Text ~= s then l.Text = s end
end
local function setInk(l: TextLabel, c: Color3)
	if l.TextColor3 ~= c then l.TextColor3 = c end
end

local function paintTicker(tk: Ticker, offset: number)
	local lo, hi = offset - PAINT_EDGE, offset + 1 + PAINT_EDGE
	for _, cell in ipairs(tk.cells) do
		local i = cell.index
		if cell.tick ~= textTick and cellPrice[i] then
			local left = cell.slot * CELL_FRAC
			if left + CELL_FRAC > lo and left < hi then
				cell.tick = textTick
				setText(cell.price, cellPrice[i])
				setText(cell.chg, cellChange[i])
				setInk(cell.chg, cellColour[i])
			end
		end
	end
end

local function paintQuota(q: Quota)
	-- PERF 2026-10-11: write only what changed (see paintTicker)
	setText(q.day, qDay)
	setText(q.target, qTarget)
	setText(q.bank, qBank)
	setInk(q.bank, qBankCol)
	q.bar.Size = UDim2.fromScale(qBarFrac, 1)
	q.bar.BackgroundColor3 = qBarCol
	setText(q.status, qStatus)
	setInk(q.status, qStatusCol)
end

-- OCT3 PLAYTEST W5: crawl width per character, in TV widths, and its speed.
local CRAWL_CHAR = 0.03
local CRAWL_SPEED = 0.15   -- TV widths per second
local crawlT = 0

local function paintTV(tv: TV)
	setText(tv.headline, tvHeadline)
	if tv.crawlText.Text ~= tvCrawl then
		tv.crawlText.Text = tvCrawl
		tv.crawlText.Size = UDim2.fromScale(math.max(#tvCrawl * CRAWL_CHAR, 0.2), 0.6)
	end
end

RunService.Heartbeat:Connect(function(dt)
	local cam = Workspace.CurrentCamera
	if not cam then return end
	-- read once per frame; every `ready` test below is this same value
	local ready = MarketStore.isReady()
	local camCF = cam.CFrame
	local camPos, camLook = camCF.Position, camCF.LookVector

	-- The clock runs whether or not anyone is watching, so the strip is always
	-- in the right place the instant a board comes back into view. What we skip
	-- is the WRITE, which is the part that costs anything.
	scroll = (scroll + SCROLL_SPEED * dt) % COPY
	crawlT = (crawlT + dt) % 3600

	if ready then
		textAccum += dt
		if textAccum >= TEXT_DT then
			textAccum = 0
			rebuildStrings()
		end
	end

	for _, tk in ipairs(tickers) do
		if isVisible(tk.board, camPos, camLook) then
			-- Offsetting by the segment index makes the five boards read as one ticker.
			local offset = (scroll + tk.segment) % COPY
			tk.strip.Position = UDim2.fromScale(-offset, 0)
			-- per cell now, not per board: cells scroll into the window
			-- between text ticks and must be painted as they arrive
			if ready then paintTicker(tk, offset) end
		end
	end

	for _, tv in ipairs(tvs) do
		local seen = isVisible(tv.board, camPos, camLook)
		-- stepped whether or not it is visible, so the hold expires on time;
		-- the bob inside is the part that checks `seen`
		tv.cast:step(dt, seen)
		tv.throwback:step()
		tv.screensaver:step()
		if seen and not tv.cast:isOn() then
			-- in at the right edge, out past the left, then round again
			local span = 1 + tv.crawlText.Size.X.Scale
			tv.crawl.Position = UDim2.fromScale(1 - (crawlT * CRAWL_SPEED) % span, 0)
			if ready and tv.board.textTick ~= textTick then
				tv.board.textTick = textTick
				paintTV(tv)
			end
		end
	end

	if not ready then return end
	for _, q in ipairs(quotas) do
		if q.board.textTick ~= textTick and isVisible(q.board, camPos, camLook) then
			q.board.textTick = textTick
			paintQuota(q)
		end
	end
end)
