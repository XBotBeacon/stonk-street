--!strict
--[[
	Phone — the handheld, GTA-style.

	The top strip of the handset peeks up from the bottom-right corner at all
	times. Press P, or click the strip, and the whole phone slides up; P again,
	the notch, or HOME on the home screen puts it away. The strip is the
	affordance and the notification light at once: unread counts and the
	latest line land on it, so "there is news" never needs a popup.

	Apps:
	  NEWS      the feed (reference/frames/07_PHONE_FEED_GUI.png). One of the
	            two information channels in the game, and the only place the
	            gap between a headline and the price move is visible.
	  MARKET    the ten assets with a last-minute sparkline, fed from MarketStore
	  MESSAGES  a thread list the server can push to later (`:message`)
	  CALLS     recent desk-phone calls (`:logCall`)

	    local phone = Phone.new(overlayGui)
	    phone:post(newsPayload)                       -- unchanged API
	    phone:logCall({ caller = "Vinnie", text = "...", status = "missed" })
	    phone:message({ from = "Desk", text = "..." })
	    phone:marketChanged("tick")                   -- from a MarketStore sub
	    phone:setOpen(true, "MARKET")

	THE RULE THAT MATTERS MOST IN THIS FILE: the client is never told whether a
	post is signal or noise, and this module must never try to work it out or
	hint at it. No styling, no ordering, no badge, no icon may correlate with
	whether a post moves the market. If a future server payload arrives carrying
	a `signal` field, it is ignored here deliberately — working out which posts
	are real is the entire game (DESIGN.md §5). The engagement counts are seeded
	from a per-post random that has never seen the post's content, for exactly
	that reason. The same goes for the home screen's LATEST card: it shows the
	newest post, whatever it is.

	Every control is a TextButton with no text of its own, so Sfx.autoAttach
	gives it hover and click without this file knowing Sfx exists.

	Layout notes: the handset is a fixed-pixel object with fixed TextSize, not
	TextScaled — nothing on it is under 14px at a 1393x841 window. Below that
	height one UIScale shrinks the whole handset to fit. Glyphs are drawn from
	frames: there are no image assets in this project.
]]

local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local ShadyTape = require(Shared.ShadyTape)
local Names = require(Shared.Names)
local Theme = require(script.Parent.Theme)
local MarketStore = require(script.Parent.MarketStore)
local InputHints = require(script.Parent.InputHints) -- S4: touch / gamepad
local Screen = require(script.Parent.Screen) -- PHONE EDGES (2026-10-12): compact rule, probe emulation
local HudZones = require(script.Parent.HudZones) -- MOBILE HUD (2026-10-14): the put-away peek

local Phone = {}
Phone.__index = Phone

local C = Theme.C
local P = (Config :: any).PHONE or {}

local TOGGLE_KEY: Enum.KeyCode = P.KEY or Enum.KeyCode.P
local PW, PH = P.W or 320, P.H or 600
local PEEK = P.PEEK or 74
local MARGIN = P.MARGIN or 20
local MAX_POSTS = P.MAX_POSTS or 30
local MAX_MESSAGES = P.MAX_MESSAGES or 30
local MAX_CALLS = P.MAX_CALLS or 20
local NEW_TAG_TIME = P.NEW_TAG_TIME or 8
local SPARK_POINTS = P.SPARK_POINTS or 30
local SPARK_SAMPLE = P.SPARK_SAMPLE or 2

local OPEN_TWEEN = TweenInfo.new(P.OPEN_TIME or 0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local CLOSE_TWEEN = TweenInfo.new(P.CLOSE_TIME or 0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

local ACTION = "BrokeStreetPhoneToggle"

-- geometry of the handset, in its own pixels
local BEZEL = 8
local GLASS_R = 26 -- CORNERS (2026-10-18): the glass's corner (the handset's 34 - BEZEL)
local SW, SH = PW - BEZEL * 2, PH - BEZEL * 2 -- the glass
local STATUS_H = 30
local HOMEBAR_H = 26
local HEADER_H = 44
local PAD = 14

-- THE PHONE'S BODY FACE (L1a, 2026-10-04: B5). Theme.FACE.BODY is GothamSSm
-- Regular, and at 15 px its space is narrower than its letter gaps, so a
-- sentence reads as one word (the "whoisthis" bug Faceplate fixed in P1).
-- Medium at 16 has a real space, as Faceplate measured. The two lines that
-- were set to legacy GothamBold over BODY (the peek strip and LATEST) keep
-- their weight on the same family and size.
local GOTHAM_SSM = "rbxasset://fonts/families/GothamSSm.json"
local BODY_FACE = Font.new(GOTHAM_SSM, Enum.FontWeight.Medium)
local BODY_BOLD = Font.new(GOTHAM_SSM, Enum.FontWeight.Bold)
local BODY_PX = 16

-- The case is darker than the glass, so the glass reads as lit.
local SHELL = Color3.fromRGB(5, 9, 18)

-- Verified-tick blue, from frame 07. A source-identity colour, not a meaning
-- colour, so it never collides with up/down/gold.
local TICK_BLUE = Color3.fromRGB(88, 160, 232)

local APPS = { "NEWS", "MARKET", "MESSAGES", "CALLS" }

--[[
	PHONE EDGES (2026-10-12). The owner, of her iPhone: the handset is "too
	large on mobile and too far in the middle". Put away on a short screen
	(UI/Screen's compact rule) it was a 192-wide strip at the bottom edge,
	pushed left of the jump button and then left again by the notch counted
	twice, so it sat between the hotbar and the jump button. Now, put away
	on a phone, it is a small card tucked against the right edge just ABOVE
	the jump button: only the status bar and the peek line, the rest of the
	handset clipped off. Opened it is the whole handset as before.
	COMPACT_PEEK_SCALE keeps the peek's 14-16 px type at 11+ real px.

	GTA PULL-UP (2026-10-12), the owner: it "should still have the gta style
	screen with pullout". So put away on a phone it is the handset again,
	rising from the bottom edge (the rest of it below the screen), in the gap
	between the hotbar and the jump button: as wide as that gap allows, the
	sides clipped off. Tap it or drag it up and the whole screen pulls out.
]]
--[[
	MOBILE HUD v2 (2026-10-14), the approved mock (docs/mockups/mobile_hud/
	sheet.png): put away on a phone the handset is at 55% (176 wide, was 80%
	and 256), and its peek drops the status bar: a grab handle and ONE row
	drawn at 12-13 real px (the clock and PHONE, or the white unread badge
	and the newest line). The tap area runs to the screen's bottom edge and
	is never under 44 px (HudZones.phonePeek). Opened, nothing changed.
]]
local COMPACT_PEEK_SCALE = tonumber(((Config :: any).MOBILE_HUD or {}).PHONE_PEEK_SCALE) or 0.55
local COMPACT_MIN_W = 120  -- handset px: the narrowest put-away handset (96 real)
local COMPACT_EDGE = 6     -- real px of air beside the hotbar
local PULL_OPEN = 24       -- real px of upward drag that pulls the phone out

-- ───────────────────────────────────────────────────────────────────
-- helpers
-- ───────────────────────────────────────────────────────────────────

-- Engagement counts. Fake, cosmetic, and deliberately uncorrelated with
-- anything (see the header).
local function count(n: number): string
	return (Format.moneyShort(n):gsub("%$", ""))
end

local function sourceDef(id: any): any
	if type(id) ~= "string" then return nil end
	for _, s in ipairs(Config.NEWS_SOURCES) do
		if s.id == id or s.handle == id then return s end
	end
	return nil
end

local function clockText(when: number?): string
	return (os.date("%I:%M", when or os.time()):gsub("^0", ""))
end

--[[
	MARKET TIME.

	`mins` is minutes since midnight, so 570 is 9:30. Rendered 12-hour with no
	leading zero, matching the real-clock version this replaced, so nothing
	downstream had to change shape.
]]
local CLK = (Config.PHONE :: any).CLOCK or {}
local WEEKDAYS = (Config.PHONE :: any).WEEKDAYS or { "MONDAY" }

local function marketText(mins: number): string
	mins = math.clamp(math.floor(mins), 0, 24 * 60 - 1)
	local h, m = math.floor(mins / 60), mins % 60
	local suffix = h >= 12 and "PM" or "AM"
	h = h % 12
	if h == 0 then h = 12 end
	return ("%d:%02d %s"):format(h, m, suffix)
end

--[[
	Where in the market day are we?

	`left` is the seconds remaining in the phase and `total` its full length,
	so progress runs 0 -> 1 across the phase and the clock is interpolated
	across that phase's window. A phase this has no window for parks the clock
	rather than throwing: an unknown phase must make the phone less specific,
	never make it wrong in a loud way.
]]
local function marketMinutes(phase: string?, left: number, total: number): number
	local win = phase and CLK[phase]
	if not win then return CLK.LOBBY and CLK.LOBBY[1] or 570 end
	local progress = if total > 0 then math.clamp(1 - left / total, 0, 1) else 0
	return win[1] + (win[2] - win[1]) * progress
end

local function box(parent: Instance, name: string, colour: Color3?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.BackgroundColor3 = colour or C.PANEL
	f.BackgroundTransparency = colour and 0 or 1
	f.Parent = parent
	return f
end

-- A fixed-size single-line label. Truncates rather than wraps or shrinks.
local function label(parent: Instance, face: Font, size: number, colour: Color3, str: string): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.BorderSizePixel = 0
	t.FontFace = face
	t.TextScaled = false
	t.TextWrapped = false
	t.TextSize = size
	t.TextColor3 = colour
	t.Text = str
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextYAlignment = Enum.TextYAlignment.Center
	t.TextTruncate = Enum.TextTruncate.AtEnd
	t.Size = UDim2.new(1, 0, 0, size + 6)
	t.Parent = parent
	return t
end

-- A paragraph: full width, grows downward.
local function para(parent: Instance, face: Font, size: number, colour: Color3, str: string): TextLabel
	local t = label(parent, face, size, colour, str)
	t.TextTruncate = Enum.TextTruncate.None
	t.TextWrapped = true
	t.TextYAlignment = Enum.TextYAlignment.Top
	t.Size = UDim2.new(1, 0, 0, 0)
	t.AutomaticSize = Enum.AutomaticSize.Y
	return t
end

-- An inline label as wide as its text (the name / handle row in a post).
local function inline(parent: Instance, face: Font, size: number, colour: Color3, str: string): TextLabel
	local t = label(parent, face, size, colour, str)
	t.TextTruncate = Enum.TextTruncate.None
	t.AutomaticSize = Enum.AutomaticSize.X
	t.Size = UDim2.fromOffset(0, size + 4)
	return t
end

-- An invisible hit area. Visuals go inside it; Sfx finds it by class.
local function hit(parent: Instance, name: string): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Text = ""
	b.AutoButtonColor = false
	b.BackgroundTransparency = 1
	b.BorderSizePixel = 0
	b.Parent = parent
	return b
end

-- A straight stroke between two points: sparklines, chevrons, glyphs.
local function placeSeg(f: Frame, x1: number, y1: number, x2: number, y2: number, thick: number)
	local dx, dy = x2 - x1, y2 - y1
	local len = math.sqrt(dx * dx + dy * dy)
	f.Position = UDim2.fromOffset((x1 + x2) / 2, (y1 + y2) / 2)
	f.Size = UDim2.fromOffset(len + thick * 0.6, thick)
	f.Rotation = math.deg(math.atan2(dy, dx))
end

local function seg(parent: Instance, x1: number, y1: number, x2: number, y2: number, thick: number, colour: Color3): Frame
	local f = box(parent, "Seg", colour)
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	placeSeg(f, x1, y1, x2, y2, thick)
	return f
end

-- A glyph canvas: a transparent square centred in `parent`.
local function canvas(parent: Instance, w: number, h: number, dy: number?): Frame
	local f = box(parent, "Glyph")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.new(0.5, 0, 0.5, dy or 0)
	f.Size = UDim2.fromOffset(w, h)
	return f
end

local function chevron(parent: Instance, dir: string, colour: Color3): Frame
	local g = canvas(parent, 14, 14)
	if dir == "down" then
		seg(g, 1, 4, 7, 10, 2.5, colour)
		seg(g, 7, 10, 13, 4, 2.5, colour)
	else -- left
		seg(g, 10, 1, 4, 7, 2.5, colour)
		seg(g, 4, 7, 10, 13, 2.5, colour)
	end
	return g
end

-- The initial is the DISPLAY name's for a real player (L1a, B19: it was the
-- username's). `Names.forUser` resolves a username that is in this server and
-- returns anything else unchanged, so NPC callers ("YOUR COUSIN VINNIE"),
-- "A" and news sources keep their own first letter. utf8-safe: a display
-- name can start with a multi-byte letter, and string.sub would split it.
local function initialOf(who: string): string
	local shown = Names.forUser(who)
	if shown == "" then shown = who end
	local ok, first = pcall(function()
		for _, cp in utf8.codes(shown) do
			return utf8.char(cp)
		end
		return ""
	end)
	local ch = if ok and type(first) == "string" then first else string.sub(shown, 1, 1)
	return string.upper(ch)
end

-- A WITHHELD source (the shady tickers' "[SOURCE WITHHELD]", News
-- _clientView) or any name with no letter or digit in it has no initial to
-- show: it used to put "[" on the disc. It gets a "?" in white on a dark
-- disc with a hairline edge instead, so it reads as "nobody will say", not
-- as a broken glyph.
local function withheld(who: string): boolean
	local up = string.upper(who)
	return string.find(up, "WITHHELD", 1, true) ~= nil or string.find(who, "[%w\128-\255]") == nil
end

local function avatar(parent: Instance, size: number, tint: Color3, who: string): Frame
	local hidden = withheld(who)
	local a = box(parent, "Avatar", if hidden then SHELL else tint)
	a.Size = UDim2.fromOffset(size, size)
	Theme.corner(a, math.floor(size / 2))
	if hidden then
		local edge = Theme.stroke(a, C.EDGE, 1)
		edge.Name = "Edge"
	end
	-- a leading "@" or bracket is skipped so "@wire" reads W, not @
	local trimmed = string.gsub(who, "^[^%w\128-\255]+", "")
	local glyph = if hidden then "?" else initialOf(if trimmed ~= "" then trimmed else who)
	local initial = label(a, Theme.FACE.BOLD, math.floor(size * 0.5), if hidden then C.INK else C.BG, glyph)
	initial.Size = UDim2.fromScale(1, 1)
	initial.TextXAlignment = Enum.TextXAlignment.Center
	return a
end

-- ── app icons ──────────────────────────────────────────────────────
local function drawIcon(g: Frame, app: string)
	if app == "NEWS" then
		local paper = box(g, "Paper", C.INK)
		paper.Size = UDim2.fromOffset(46, 38)
		Theme.corner(paper, 5)
		local block = box(paper, "Photo", C.ACCENT)
		block.Size = UDim2.fromOffset(13, 11)
		block.Position = UDim2.fromOffset(6, 6)
		Theme.corner(block, 2)
		for _, r in ipairs({ { 23, 7, 17 }, { 23, 13, 17 }, { 6, 21, 34 }, { 6, 28, 26 } }) do
			local line = box(paper, "Line", C.BG)
			line.Size = UDim2.fromOffset(r[3], 3)
			line.Position = UDim2.fromOffset(r[1], r[2])
		end

	elseif app == "MARKET" then
		local pts = { { 2, 30 }, { 14, 18 }, { 24, 24 }, { 36, 10 }, { 46, 6 } }
		for i = 1, #pts - 1 do
			seg(g, pts[i][1], pts[i][2], pts[i + 1][1], pts[i + 1][2], 4, C.INK)
		end
		local dot = box(g, "Dot", C.ACCENT)
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.Size = UDim2.fromOffset(10, 10)
		dot.Position = UDim2.fromOffset(46, 6)
		Theme.corner(dot, 5)
		local base = box(g, "Base", C.INK)
		base.BackgroundTransparency = 0.6
		base.Size = UDim2.fromOffset(48, 2)
		base.Position = UDim2.fromOffset(0, 38)

	elseif app == "MESSAGES" then
		local bubble = box(g, "Bubble", C.INK)
		bubble.Size = UDim2.fromOffset(48, 32)
		bubble.Position = UDim2.fromOffset(0, 2)
		Theme.corner(bubble, 12)
		local tail = box(g, "Tail", C.INK)
		tail.AnchorPoint = Vector2.new(0.5, 0.5)
		tail.Size = UDim2.fromOffset(10, 10)
		tail.Position = UDim2.fromOffset(12, 33)
		tail.Rotation = 45
		for i = 0, 2 do
			local d = box(bubble, "Dot", C.BG)
			d.Size = UDim2.fromOffset(6, 6)
			d.Position = UDim2.fromOffset(11 + i * 10, 13)
			Theme.corner(d, 3)
		end

	else -- CALLS: a handset, drawn as a handle with two perpendicular caps
		local handle = box(g, "Handle", C.INK)
		handle.AnchorPoint = Vector2.new(0.5, 0.5)
		handle.Size = UDim2.fromOffset(12, 40)
		handle.Position = UDim2.fromOffset(24, 20)
		handle.Rotation = 45
		Theme.corner(handle, 6)
		for _, e in ipairs({ { 36, 8 }, { 12, 32 } }) do
			local cap = box(g, "Cap", C.INK)
			cap.AnchorPoint = Vector2.new(0.5, 0.5)
			cap.Size = UDim2.fromOffset(22, 12)
			cap.Position = UDim2.fromOffset(e[1], e[2])
			cap.Rotation = 45
			Theme.corner(cap, 5)
		end
	end
end

-- ───────────────────────────────────────────────────────────────────
-- construction
-- ───────────────────────────────────────────────────────────────────
local current: any = nil

function Phone.new(parent: Instance)
	local self = setmetatable({}, Phone) :: any
	current = self

	self.alive = true

	-- market clock state; see Phone:setClock / Config.PHONE.CLOCK
	self.clockPhase = Config.PHASE.LOBBY
	self.clockTotal = 0
	self.clockLeft = 0
	self.clockSyncAt = nil :: number?
	self.clockDay = 1
	self.open = false
	self.app = "HOME"
	self.unread = { NEWS = 0, MARKET = 0, MESSAGES = 0, CALLS = 0 }
	self.note = nil :: { app: string, text: string }?
	self.order = 0
	self.posts = {} :: { Frame }
	self.msgRows = {} :: { Frame }
	self.callRows = {} :: { Frame }
	self.rng = Random.new(os.clock() * 1e6)
	self.scale = 1
	self.lift = 0
	self.aside = false -- ONE HUD (2026-10-15): slid down while the desk terminal is open
	self.conns = {} :: { RBXScriptConnection }
	self.tiles = {}
	self.screens = {}

	-- Prices are the store's, not the phone's — this is a view of them. What
	-- IS the phone's is `series`: a sparkline is a downsample at SPARK_SAMPLE
	-- seconds, which is presentation, and nothing else on the client wants it.
	self.series = {} :: { { number } }
	self.lastSample = -math.huge
	self.marketRows = {}

	-- ── the handset ────────────────────────────────────────────────
	local body = box(parent, "Phone", SHELL)
	body.AnchorPoint = Vector2.new(1, 0)
	body.Size = UDim2.fromOffset(PW, PH)
	body.ZIndex = 50
	self.bodyCorner = Theme.corner(body, 34)
	self.gui = parent
	self.compact = false
	-- ONE HUD (2026-10-14): put away in the phone's peek style on every
	-- screen (HudZones.oneHud), at the phone's 55% times the design's scale
	self.oneHud = false
	self.peekScale = COMPACT_PEEK_SCALE
	Theme.stroke(body, C.GOLD_DEEP, 2)
	self.body = body

	local uiScale = Instance.new("UIScale")
	uiScale.Parent = body
	self.uiScale = uiScale

	local screen = box(body, "Screen", C.BG)
	-- PHONE EDGES (2026-10-12): follows the body (SW x SH at full size), so
	-- the put-away card on a phone is the handset's top, narrower
	screen.Size = UDim2.new(1, -BEZEL * 2, 1, -BEZEL * 2)
	screen.Position = UDim2.fromOffset(BEZEL, BEZEL)
	screen.ClipsDescendants = true
	Theme.corner(screen, GLASS_R)
	self.screen = screen

	self:_buildStatusBar(screen)

	local apps = box(screen, "Apps")
	apps.Position = UDim2.fromOffset(0, STATUS_H)
	apps.Size = UDim2.new(1, 0, 1, -(STATUS_H + HOMEBAR_H))
	apps.ClipsDescendants = true
	self.appsRoot = apps

	self:_buildHome(apps)
	self:_buildNews(apps)
	self:_buildMarket(apps)
	self:_buildMessages(apps)
	self:_buildCalls(apps)
	self:_buildHomeBar(screen)
	self:_buildPeek(screen, body)

	self:_show("HOME", true)
	self:_refreshBadges()

	-- ── fit to the window ──────────────────────────────────────────
	local function fit()
		-- PHONE EDGES (2026-10-12): the probe's emulated screen when set
		local h = Screen.viewport(parent).Y
		self.scale = math.clamp((h - 24) / (PH + MARGIN), 0.6, 1)
		self.compact = Screen.isCompact(parent)
		self.oneHud = HudZones.oneHud(parent)
		self.peekScale = COMPACT_PEEK_SCALE * HudZones.scale(parent)
		if self.tween then self.tween:Cancel() end
		self:_place(nil)
	end
	fit()
	local function watchCamera()
		local cam = Workspace.CurrentCamera
		if cam then
			table.insert(self.conns, cam:GetPropertyChangedSignal("ViewportSize"):Connect(fit))
		end
		fit()
	end
	watchCamera()
	table.insert(self.conns, Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera))

	--[[
		── the clock ───────────────────────────────────────────────────
		Ticks once a second rather than every five, because market time runs
		at roughly 78x: at a five-second cadence the minutes jumped six at a
		time and read as a broken clock. Three text writes a second is
		nothing next to what the wall boards do.

		The phase packet only arrives when the phase CHANGES, so the seconds
		remaining are run down locally off `clockSyncAt` in between, the same
		way HUDPanel does it.
	]]
	task.spawn(function()
		while self.alive do
			self:_drawClock()
			task.wait(1)
		end
	end)

	-- ── key ────────────────────────────────────────────────────────
	-- Bound through ContextActionService rather than a raw InputBegan listener:
	-- that is what stops the key firing while the player is typing in chat, and
	-- it is how every other binding in this client is done.
	ContextActionService:BindAction(ACTION, function(_, state)
		if state == Enum.UserInputState.Begin then
			self:toggle()
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, TOGGLE_KEY, InputHints.ACTIONS.PHONE.pad :: Enum.KeyCode) -- S4: + D-pad up

	-- S4: the handset steps out of the jump button's way on touch, and out of
	-- a notch; re-placed when the device or the safe area changes.
	local function replace()
		if self.tween then self.tween:Cancel() end
		self:_place(nil)
	end
	table.insert(self.conns, InputHints.onChanged(replace))
	table.insert(self.conns, InputHints.onSafeChanged(replace))
	-- PHONE EDGES (2026-10-12): a probe's emulated screen, the compact flip
	for _, cn in ipairs(Screen.onChanged(parent, fit)) do table.insert(self.conns, cn) end

	return self
end

-- The live phone, for LocalScripts that did not create it.
function Phone.get(): any
	return current
end

-- ── status bar: clock · notch · signal + battery ───────────────────
function Phone:_buildStatusBar(screen: Frame)
	local bar = box(screen, "StatusBar")
	bar.Size = UDim2.new(1, 0, 0, STATUS_H)
	bar.ZIndex = 3
	self.statusBar = bar -- MOBILE HUD (2026-10-14): hidden on the put-away phone

	local clock = label(bar, Theme.FACE.NUMB, 14, C.INK, clockText())
	clock.Size = UDim2.new(0, 70, 1, 0)
	clock.Position = UDim2.fromOffset(22, 1)
	self.statusClock = clock

	-- The notch doubles as the put-away control while the phone is up.
	local notch = hit(bar, "CloseButton")
	self.notchBtn = notch -- PHONE EDGES (2026-10-12): hidden on the put-away card
	notch.AnchorPoint = Vector2.new(0.5, 0)
	notch.Position = UDim2.new(0.5, 0, 0, 4)
	notch.Size = UDim2.fromOffset(92, 22)
	notch.BackgroundColor3 = SHELL
	notch.BackgroundTransparency = 0
	Theme.corner(notch, 11)
	local notchStroke = Theme.stroke(notch, SHELL, 1.2)
	local chev = chevron(notch, "down", C.DIM)
	notch.MouseEnter:Connect(function()
		notchStroke.Color = C.ACCENT
		for _, s in ipairs(chev:GetChildren()) do (s :: Frame).BackgroundColor3 = C.ACCENT end
	end)
	notch.MouseLeave:Connect(function()
		notchStroke.Color = SHELL
		for _, s in ipairs(chev:GetChildren()) do (s :: Frame).BackgroundColor3 = C.DIM end
	end)
	-- S4: 22 px is 13 real px on a phone; a finger gets 44, growing down
	InputHints.hitPad(notch, function() self:setOpen(false) end, Vector2.new(0.5, 0))
	notch.MouseButton1Click:Connect(function()
		self:setOpen(false)
	end)

	-- signal bars and battery, right side
	local right = box(bar, "Signal")
	self.signal = right -- GTA PULL-UP: hidden on a narrow put-away handset
	right.AnchorPoint = Vector2.new(1, 0)
	right.Position = UDim2.new(1, -20, 0, 0)
	right.Size = UDim2.fromOffset(52, STATUS_H)
	for i = 1, 4 do
		local b = box(right, "Bar", C.INK)
		local h = 3 + i * 2
		b.Size = UDim2.fromOffset(3, h)
		b.Position = UDim2.fromOffset((i - 1) * 5, 20 - h)
		Theme.corner(b, 1)
	end
	local batt = box(right, "Battery")
	batt.Size = UDim2.fromOffset(22, 11)
	batt.Position = UDim2.fromOffset(26, 9)
	Theme.corner(batt, 3)
	Theme.stroke(batt, C.INK, 1.2)
	local fill = box(batt, "Fill", C.INK)
	fill.Size = UDim2.new(0.7, -3, 1, -4)
	fill.Position = UDim2.fromOffset(2, 2)
	Theme.corner(fill, 1)
	local nub = box(right, "Nub", C.INK)
	nub.Size = UDim2.fromOffset(2, 5)
	nub.Position = UDim2.fromOffset(49, 12)
end

-- ── home bar: HOME, or put away if already home ────────────────────
function Phone:_buildHomeBar(screen: Frame)
	local zone = box(screen, "HomeBar")
	zone.AnchorPoint = Vector2.new(0, 1)
	zone.Position = UDim2.fromScale(0, 1)
	zone.Size = UDim2.new(1, 0, 0, HOMEBAR_H)
	zone.ZIndex = 3

	local btn = hit(zone, "HomeButton")
	btn.AnchorPoint = Vector2.new(0.5, 0.5)
	btn.Position = UDim2.fromScale(0.5, 0.5)
	btn.Size = UDim2.fromOffset(150, HOMEBAR_H)
	local pill = box(btn, "Pill", C.INK)
	pill.AnchorPoint = Vector2.new(0.5, 0.5)
	pill.Position = UDim2.fromScale(0.5, 0.45)
	pill.Size = UDim2.fromOffset(110, 5)
	pill.BackgroundTransparency = 0.25
	Theme.corner(pill, 3)
	btn.MouseEnter:Connect(function()
		TweenService:Create(pill, Theme.TWEEN.FAST, { BackgroundColor3 = C.ACCENT, BackgroundTransparency = 0 }):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(pill, Theme.TWEEN.FAST, { BackgroundColor3 = C.INK, BackgroundTransparency = 0.25 }):Play()
	end)
	local function homeTap()
		if self.app == "HOME" then
			self:setOpen(false)
		else
			self:_show("HOME")
		end
	end
	btn.MouseButton1Click:Connect(homeTap)
	InputHints.hitPad(btn, homeTap, Vector2.new(0.5, 1)) -- S4: grows up, off the bezel
end

-- ── the peek strip: what shows while the phone is put away ─────────
function Phone:_buildPeek(screen: Frame, body: Frame)
	local peek = box(screen, "Peek", C.BG)
	peek.Position = UDim2.fromOffset(0, STATUS_H)
	peek.Size = UDim2.new(1, 0, 0, PEEK - BEZEL - STATUS_H)
	peek.ZIndex = 5
	-- CORNERS (2026-10-18): the put-away peek sits at the glass's top (y 0)
	-- and was a square fill: the glass's clip is a rectangle, so its square
	-- top corners showed over the rounded glass and 1.5-2.4 real px past
	-- the gold-stroked handset (her screenshot, top-left). Its fill is now
	-- rounded like the glass at the top; the bottom stays square, cut by
	-- the peek's own clip.
	Theme.cornerFill(peek, GLASS_R, "top")
	self.peek = peek

	local rule = box(peek, "Rule", C.LINE)
	rule.Position = UDim2.fromOffset(PAD, 0)
	rule.Size = UDim2.new(1, -PAD * 2, 0, 1)
	self.peekRule = rule

	-- MOBILE HUD (2026-10-14): the put-away phone's grab handle (compact only)
	local grab = box(peek, "Grab", C.INK)
	grab.AnchorPoint = Vector2.new(0.5, 0)
	grab.BackgroundTransparency = 0.55
	grab.Position = UDim2.new(0.5, 0, 0, 7)
	grab.Size = UDim2.fromOffset(55, 5)
	grab.Visible = false
	Theme.corner(grab, 3)
	self.peekGrab = grab

	-- idle: the phone's name and its key
	local idle = box(peek, "Idle")
	idle.Size = UDim2.fromScale(1, 1)
	self.peekIdle = idle
	local name = label(idle, Theme.FACE.BOLD, 16, C.INK, "PHONE")
	name.Size = UDim2.new(1, -80, 1, 0)
	name.Position = UDim2.fromOffset(22, 0)
	self.peekName = name
	-- MOBILE HUD (2026-10-14): the put-away row's clock and signal (compact)
	local pclock = label(idle, Theme.FACE.NUMB, 22, C.INK, "")
	pclock.Size = UDim2.new(0, 70, 1, 0)
	pclock.Position = UDim2.fromOffset(18, 0)
	pclock.Visible = false
	self.peekClock = pclock
	local psig = box(idle, "PeekSignal")
	psig.AnchorPoint = Vector2.new(1, 0.5)
	psig.Position = UDim2.new(1, -18, 0.5, 0)
	psig.Size = UDim2.fromOffset(26, 18)
	psig.Visible = false
	for i = 1, 4 do
		local sb = box(psig, "Bar", C.INK)
		local h = 4 + i * 3
		sb.Size = UDim2.fromOffset(4, h)
		sb.Position = UDim2.fromOffset((i - 1) * 7, 18 - h)
		Theme.corner(sb, 1)
	end
	self.peekSignal = psig
	local chip = box(idle, "KeyChip")
	self.peekChip = chip
	chip.AnchorPoint = Vector2.new(1, 0.5)
	chip.Position = UDim2.new(1, -20, 0.5, 0)
	chip.Size = UDim2.fromOffset(28, 24)
	Theme.corner(chip, 6)
	Theme.stroke(chip, C.GOLD_DEEP, 1.6)
	local key = label(chip, Theme.FACE.BOLD, 15, C.INK, TOGGLE_KEY.Name)
	key.Size = UDim2.fromScale(1, 1)
	key.TextXAlignment = Enum.TextXAlignment.Center
	-- S4: the key for THIS device — P, D-PAD UP on a pad, none on touch (the
	-- strip itself is the button there)
	local function drawChip()
		local g = InputHints.glyph("PHONE")
		key.Text = g
		chip.Visible = g ~= "" and not self._peekMobile -- MOBILE HUD (2026-10-14)
		chip.Size = UDim2.fromOffset(if #g > 2 then 84 else 28, 24)
	end
	drawChip()
	self._drawChip = drawChip -- MOBILE HUD (2026-10-14): the desktop peek puts it back
	table.insert(self.conns, InputHints.onChanged(drawChip))

	-- unread: a gold count and the newest line
	local news = box(peek, "Unread")
	news.Size = UDim2.fromScale(1, 1)
	news.Visible = false
	self.peekUnread = news
	local badge = box(news, "Badge", C.ACCENT)
	badge.AnchorPoint = Vector2.new(0, 0.5)
	badge.Position = UDim2.new(0, 16, 0.5, 0)
	badge.Size = UDim2.fromOffset(32, 24)
	self.peekBadge = badge
	self.peekBadgeCorner = Theme.corner(badge, 12)
	local count = label(badge, Theme.FACE.NUMB, 14, C.GOLD_INK, "0")
	count.Size = UDim2.fromScale(1, 1)
	count.TextXAlignment = Enum.TextXAlignment.Center
	self.peekCount = count
	local line = label(news, BODY_BOLD, BODY_PX, C.INK, "")
	line.RichText = true
	line.Size = UDim2.new(1, -(56 + 16), 1, 0)
	line.Position = UDim2.fromOffset(56, 0)
	self.peekLine = line

	-- The whole visible strip is the button. It sits on the handset, above
	-- the glass, so it catches the status bar too.
	local btn = hit(body, "PeekButton")
	btn.Size = UDim2.new(1, 0, 0, PEEK)
	btn.ZIndex = 10
	self.peekButton = btn
	btn.MouseEnter:Connect(function()
		if self.open then return end
		self.lift = 10
		self:_place(Theme.TWEEN.FAST)
	end)
	btn.MouseLeave:Connect(function()
		if self.lift == 0 then return end
		self.lift = 0
		if self.open then return end
		self:_place(Theme.TWEEN.FAST)
	end)
	local function pullOut()
		local note = self.note
		if note and (self.unread[note.app] or 0) > 0 then
			self:setOpen(true, note.app)
		else
			self:setOpen(true)
		end
	end
	btn.MouseButton1Click:Connect(pullOut)

	-- GTA PULL-UP (2026-10-12): a finger can drag the handset up out of the
	-- bottom edge; it follows the finger and opens past PULL_OPEN real px.
	-- Let go short of that and it drops back (a plain tap is the click above).
	local drag: InputObject? = nil
	local startY = 0
	btn.InputBegan:Connect(function(input)
		if self.open or input.UserInputType ~= Enum.UserInputType.Touch then return end
		drag = input
		startY = input.Position.Y
	end)
	table.insert(self.conns, UserInputService.TouchMoved:Connect(function(input)
		if input ~= drag or self.open then return end
		local up = startY - input.Position.Y
		if up >= PULL_OPEN then
			drag = nil
			pullOut()
			return
		end
		local s = self.uiScale.Scale
		self.lift = math.max(0, up) / (if s > 0 then s else 1)
		if self.tween then self.tween:Cancel() end
		self:_place(nil)
	end))
	table.insert(self.conns, UserInputService.TouchEnded:Connect(function(input)
		if input ~= drag then return end
		drag = nil
		if self.open or self.lift == 0 then return end
		self.lift = 0
		self:_place(Theme.TWEEN.FAST)
	end))
end

-- ── home: clock, date, four apps, the latest post ──────────────────
function Phone:_buildHome(apps: Frame)
	local home = box(apps, "Home")
	home.Size = UDim2.fromScale(1, 1)
	self.screens.HOME = home

	local big = label(home, Theme.FACE.BOLD, 60, C.INK, clockText())
	big.Position = UDim2.fromOffset(0, 10)
	big.Size = UDim2.new(1, 0, 0, 68)
	big.TextXAlignment = Enum.TextXAlignment.Center
	self.bigClock = big

	local date = label(home, Theme.FACE.MED, 17, C.INK, "")
	date.Position = UDim2.fromOffset(0, 78)
	date.Size = UDim2.new(1, 0, 0, 22)
	date.TextXAlignment = Enum.TextXAlignment.Center
	self.dateLbl = date

	local rule = box(home, "Rule", C.ACCENT)
	rule.AnchorPoint = Vector2.new(0.5, 0)
	rule.Position = UDim2.new(0.5, 0, 0, 108)
	rule.Size = UDim2.fromOffset(36, 2)

	-- 2 x 2 grid
	local TILE, GAPX, GAPY, LBL = 88, 44, 14, 26
	local x0 = math.floor((SW - (TILE * 2 + GAPX)) / 2)
	for i, app in ipairs(APPS) do
		local col = (i - 1) % 2
		local row = math.floor((i - 1) / 2)
		local btn = hit(home, "App_" .. app)
		btn.Size = UDim2.fromOffset(TILE, TILE + LBL)
		btn.Position = UDim2.fromOffset(x0 + col * (TILE + GAPX), 124 + row * (TILE + LBL + GAPY))

		local icon = box(btn, "Icon", C.FIELD)
		icon.Size = UDim2.fromOffset(TILE, TILE)
		Theme.corner(icon, 22)
		local edge = Theme.stroke(icon, C.GOLD_DEEP, 1.6)
		drawIcon(canvas(icon, 48, 40), app)

		local name = label(btn, Theme.FACE.BOLD, 16, C.INK, app)
		name.Position = UDim2.fromOffset(-10, TILE + 4)
		name.Size = UDim2.new(1, 20, 0, 22)
		name.TextXAlignment = Enum.TextXAlignment.Center

		local badge = box(btn, "Badge", C.ACCENT)
		badge.AnchorPoint = Vector2.new(0.5, 0.5)
		badge.Position = UDim2.fromOffset(TILE - 6, 6)
		badge.Size = UDim2.fromOffset(28, 24)
		badge.Visible = false
		badge.ZIndex = 2
		Theme.corner(badge, 12)
		Theme.stroke(badge, C.BG, 2)
		local n = label(badge, Theme.FACE.NUMB, 14, C.GOLD_INK, "0")
		n.Size = UDim2.fromScale(1, 1)
		n.TextXAlignment = Enum.TextXAlignment.Center

		btn.MouseEnter:Connect(function()
			TweenService:Create(edge, Theme.TWEEN.FAST, { Color = C.ACCENT, Thickness = 2.4 }):Play()
			TweenService:Create(icon, Theme.TWEEN.FAST, { BackgroundColor3 = C.GOLD_WASH }):Play()
		end)
		btn.MouseLeave:Connect(function()
			TweenService:Create(edge, Theme.TWEEN.FAST, { Color = C.GOLD_DEEP, Thickness = 1.6 }):Play()
			TweenService:Create(icon, Theme.TWEEN.FAST, { BackgroundColor3 = C.FIELD }):Play()
		end)
		btn.MouseButton1Click:Connect(function()
			self:_show(app)
		end)

		self.tiles[app] = { badge = badge, count = n }
	end

	-- LATEST: the newest post, whatever it is (see the header)
	local latest = hit(home, "LatestButton")
	latest.Position = UDim2.fromOffset(PAD, 392)
	-- 120, not 104 (OCT3 PLAYTEST W5): the Floor Desk's bulletins run to ~80
	-- capitals, three lines at 15 px; the home screen has 32 px spare below
	latest.Size = UDim2.new(1, -PAD * 2, 0, 120)
	latest.BackgroundColor3 = C.PANEL
	latest.BackgroundTransparency = 0
	Theme.corner(latest, 14)
	local latestEdge = Theme.stroke(latest, C.LINE, 1.2)
	Theme.padding(latest, 12)
	latest.MouseEnter:Connect(function() latestEdge.Color = C.GOLD_DEEP end)
	latest.MouseLeave:Connect(function() latestEdge.Color = C.LINE end)
	latest.MouseButton1Click:Connect(function()
		self:_show("NEWS")
	end)

	local cap = label(latest, Theme.FACE.BOLD, 14, C.DIM, "LATEST ON THE WIRE")
	cap.Size = UDim2.new(1, 0, 0, 18)
	local who = label(latest, Theme.FACE.BOLD, 16, C.ACCENT, "")
	who.Position = UDim2.fromOffset(0, 20)
	who.Size = UDim2.new(1, 0, 0, 20)
	self.latestWho = who
	local txt = label(latest, BODY_BOLD, BODY_PX, C.INK, "The wire is quiet.")
	txt.TextWrapped = true
	txt.TextYAlignment = Enum.TextYAlignment.Top
	txt.Position = UDim2.fromOffset(0, 42)
	txt.Size = UDim2.new(1, 0, 0, 54)
	txt.TextTruncate = Enum.TextTruncate.AtEnd
	self.latestText = txt
end

-- ── the frame every app shares: back · TITLE · caption ─────────────
function Phone:_appFrame(app: string, caption: string?): (Frame, Frame)
	local root = box(self.appsRoot, "App_" .. app, C.BG)
	root.Size = UDim2.fromScale(1, 1)
	root.Visible = false
	self.screens[app] = root

	local header = box(root, "Header")
	header.Size = UDim2.new(1, 0, 0, HEADER_H)

	local back = hit(header, "BackButton")
	back.Position = UDim2.fromOffset(6, 2)
	back.Size = UDim2.fromOffset(40, 40)
	local chev = chevron(back, "left", C.INK)
	back.MouseEnter:Connect(function()
		for _, s in ipairs(chev:GetChildren()) do (s :: Frame).BackgroundColor3 = C.ACCENT end
	end)
	back.MouseLeave:Connect(function()
		for _, s in ipairs(chev:GetChildren()) do (s :: Frame).BackgroundColor3 = C.INK end
	end)
	back.MouseButton1Click:Connect(function()
		self:_show("HOME")
	end)
	InputHints.hitPad(back, function() self:_show("HOME") end, Vector2.new(0, 0)) -- S4

	local title = label(header, Theme.FACE.BOLD, 20, C.INK, app)
	title.Size = UDim2.new(1, -120, 1, 0)
	title.Position = UDim2.fromOffset(60, 0)
	title.TextXAlignment = Enum.TextXAlignment.Center

	if caption then
		local cap = label(header, Theme.FACE.BOLD, 14, C.DIM, caption)
		cap.AnchorPoint = Vector2.new(1, 0)
		cap.Position = UDim2.new(1, -PAD, 0, 0)
		cap.Size = UDim2.new(0, 60, 1, 0)
		cap.TextXAlignment = Enum.TextXAlignment.Right
	end

	local rule = box(header, "Rule", C.LINE)
	rule.Position = UDim2.new(0, PAD, 1, -1)
	rule.Size = UDim2.new(1, -PAD * 2, 0, 1)

	local content = box(root, "Content")
	content.Position = UDim2.fromOffset(0, HEADER_H)
	content.Size = UDim2.new(1, 0, 1, -HEADER_H)
	return root, content
end

local function scroller(parent: Instance): ScrollingFrame
	local s = Instance.new("ScrollingFrame")
	s.Name = "List"
	s.Size = UDim2.fromScale(1, 1)
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.CanvasSize = UDim2.new()
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.ScrollingDirection = Enum.ScrollingDirection.Y
	s.ScrollBarThickness = 3
	s.ScrollBarImageColor3 = C.EDGE
	s.Parent = parent
	local l = Instance.new("UIListLayout")
	l.FillDirection = Enum.FillDirection.Vertical
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = s
	return s
end

local function emptyState(parent: Instance, str: string): TextLabel
	local e = para(parent, BODY_FACE, BODY_PX, C.INK, str)
	e.Name = "Empty"
	e.LayoutOrder = 1_000_000
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, PAD + 2)
	pad.PaddingRight = UDim.new(0, PAD + 2)
	pad.PaddingTop = UDim.new(0, 16)
	pad.Parent = e
	return e
end

function Phone:_buildNews(apps: Frame)
	local _, content = self:_appFrame("NEWS")
	self.feed = scroller(content)
	self.empty = emptyState(self.feed, "No posts yet. The wire is quiet.")
end

function Phone:_buildMessages(apps: Frame)
	local _, content = self:_appFrame("MESSAGES")
	self.msgList = scroller(content)
	self.msgEmpty = emptyState(self.msgList, "No messages yet.")
end

function Phone:_buildCalls(apps: Frame)
	local _, content = self:_appFrame("CALLS")
	self.callList = scroller(content)
	self.callEmpty = emptyState(self.callList, "No calls yet. Your desk phone rings during trading.")
end

-- ── MARKET: ten rows, a sparkline each ─────────────────────────────
local SPARK_W, SPARK_H = 96, 26
local ROW_H = 44

function Phone:_buildMarket(apps: Frame)
	local _, content = self:_appFrame("MARKET", "1 MIN")
	local list = scroller(content)
	self.marketList = list

	for i, a in ipairs(Config.ASSETS) do
		local row = box(list, "Row_" .. tostring(a.id))
		row.Size = UDim2.new(1, 0, 0, ROW_H)
		row.LayoutOrder = i

		local chip = box(row, "Chip", a.color)
		chip.Position = UDim2.fromOffset(PAD, 9)
		chip.Size = UDim2.fromOffset(4, ROW_H - 18)
		Theme.corner(chip, 2)

		local id = label(row, Theme.FACE.BOLD, 17, C.INK, tostring(a.id))
		id.Position = UDim2.fromOffset(PAD + 12, 0)
		id.Size = UDim2.new(0, 66, 1, 0)

		local spark = box(row, "Spark")
		spark.Position = UDim2.fromOffset(PAD + 80, math.floor((ROW_H - SPARK_H) / 2))
		spark.Size = UDim2.fromOffset(SPARK_W, SPARK_H)
		local segs = {}
		for k = 1, SPARK_POINTS - 1 do
			local s = box(spark, "S", C.FLAT)
			s.AnchorPoint = Vector2.new(0.5, 0.5)
			s.Visible = false
			segs[k] = s
		end
		local dot = box(spark, "Dot", C.FLAT)
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.Size = UDim2.fromOffset(6, 6)
		dot.Visible = false
		Theme.corner(dot, 3)

		local price = label(row, Theme.FACE.NUMB, 15, C.INK, "—")
		price.AnchorPoint = Vector2.new(1, 0)
		price.Position = UDim2.new(1, -PAD, 0, 3)
		price.Size = UDim2.fromOffset(92, 20)
		price.TextXAlignment = Enum.TextXAlignment.Right

		local chg = label(row, Theme.FACE.NUM, 14, C.FLAT, "")
		chg.AnchorPoint = Vector2.new(1, 0)
		chg.Position = UDim2.new(1, -PAD, 0, 22)
		chg.Size = UDim2.fromOffset(92, 18)
		chg.TextXAlignment = Enum.TextXAlignment.Right

		if i < #Config.ASSETS then
			local sep = box(row, "Sep", C.LINE)
			sep.BackgroundTransparency = 0.4
			sep.Position = UDim2.new(0, PAD, 1, -1)
			sep.Size = UDim2.new(1, -PAD * 2, 0, 1)
		end

		-- (2026-10-04) `shade`: an unlisted ticker's line lies a little (_refreshMarket)
		self.marketRows[i] = { price = price, chg = chg, segs = segs, dot = dot, shade = ShadyTape.shadeOf(i) }
	end
end

-- ───────────────────────────────────────────────────────────────────
-- open / close / navigate
-- ───────────────────────────────────────────────────────────────────
-- S4: extra right / bottom room, real px: the device's safe-area insets, and
-- on touch the jump button (the peek strip sat right on top of it).
function Phone:_avoid(): (number, number)
	local ins = InputHints.safeInsets()
	local r, b = ins.right, ins.bottom
	-- PHONE EDGES (2026-10-12): the (emulated) screen's jump button
	local jump = Screen.jumpRect(self.gui)
	if jump then
		local vpX = Screen.viewport(self.gui).X
		r = math.max(r, vpX - jump.x0 + 8 - MARGIN)
	end
	return math.floor(r), math.floor(b)
end

-- A point `right` px in from the screen's right edge and `up` px up from its
-- bottom: Scale on a real screen, offsets on a probe's emulated one.
function Phone:_at(right: number, up: number): UDim2
	local e = Screen.emulated(self.gui)
	if e then
		return UDim2.fromOffset(e.X - right, e.Y - up)
	end
	return UDim2.new(1, -right, 1, -up)
end

-- PHONE EDGES (2026-10-12): put away on a phone, the small card
function Phone:_tucked(): boolean
	return (self.compact == true or self.oneHud == true) and not self.open -- ONE HUD (2026-10-14)
end

-- GTA PULL-UP (2026-10-12): the hotbar's right edge, real screen px. Read
-- off the bar itself (both guis are screen px on a phone, and a probe's
-- emulated roots are pinned top-left); the bar's own rule when it is not
-- there yet (243 px wide, docked 8 px in from the notch on every landscape
-- phone since HOTBAR LEFT, her pick "A" on 10-12, so the handset gets its
-- full width).
function Phone:_hotbarRight(): number
	local vp = Screen.viewport(self.gui)
	local pg = self.gui and self.gui:FindFirstAncestorOfClass("PlayerGui")
	local hb = pg and pg:FindFirstChild("BS_Hotbar")
	local root = hb and hb:FindFirstChild("Root")
	local bar = root and root:FindFirstChild("Bar")
	if bar and bar:IsA("GuiObject") and (hb :: ScreenGui).Enabled and bar.AbsoluteSize.X > 0 then
		if not self.watchingBar then
			self.watchingBar = true
			local function moved()
				if self.alive and not self.open then self:_place(nil) end
			end
			table.insert(self.conns, bar:GetPropertyChangedSignal("AbsoluteSize"):Connect(moved))
			table.insert(self.conns, bar:GetPropertyChangedSignal("AbsolutePosition"):Connect(moved))
		end
		return bar.AbsolutePosition.X + bar.AbsoluteSize.X
	end
	if self.compact then return Screen.safeX(self.gui) + 8 + 243 end
	-- ONE HUD (2026-10-14): the desktop bar docked left (234 of 841 wide)
	local mh = (Config :: any).MOBILE_HUD or {}
	if self.oneHud and mh.DESKTOP_HOTBAR_LEFT == true then
		return Screen.safeX(self.gui) + 8 * HudZones.scale(self.gui) + 234 * vp.Y / 841
	end
	return math.floor(vp.X / 2 + 122)
end

-- GTA PULL-UP: the put-away handset's width on a phone, handset px: the
-- gap between the hotbar and the jump button (right edge at MARGIN + r),
-- never wider than the handset, never under COMPACT_MIN_W.
function Phone:_tuckedWidth(): number
	local vp = Screen.viewport(self.gui)
	local r = self:_avoid()
	local gap = (vp.X - (MARGIN + r)) - self:_hotbarRight() - COMPACT_EDGE
	return math.clamp(math.floor(gap / self.peekScale), COMPACT_MIN_W, PW)
end

function Phone:_target(): UDim2
	local s = if self:_tucked() then self.peekScale else self.scale
	local r, b = self:_avoid() -- S4
	if self.open then
		-- GTA PULL-UP: on a phone it stands on the bottom edge; with the
		-- MARGIN under it the top ran off a 390 px screen
		local under = if self.compact then 0 else MARGIN
		return self:_at(MARGIN + r, math.floor((PH + under) * s) + b)
	end
	-- ONE HUD (2026-10-15): stepped aside for the desk terminal, the whole
	-- handset is under the bottom edge; a buzz (lift, OfficeComedy's TEXT
	-- FROM A) still brings the peek up over the terminal
	if self.aside and (self.lift or 0) <= 0 then
		-- (2026-10-16): 6 px further down: with its top on the edge, the
		-- handset's gold border stroke (drawn outside the box) still showed
		-- as a 2 px line along the bottom of the screen
		return self:_at(MARGIN + r, -6)
	end
	-- put away: the handset's top PEEK px stand up out of the bottom edge
	-- (on a phone too: GTA PULL-UP), the rest of it below the screen
	if self:_tucked() then
		-- MOBILE HUD (2026-10-14): the 55% peek, a thumb tall at least
		return self:_at(MARGIN + r, math.floor((self:_peekHandset() + self.lift) * s) + b)
	end
	return self:_at(MARGIN + r, math.floor((PEEK + self.lift) * s) + b)
end

--[[
	MOBILE HUD (2026-10-14): the put-away peek on a phone, or the desktop /
	open look (the values the builders above set). Handset px; at 0.55 a
	22-24 px label is 12-13 real px.
]]
function Phone:_peekStyle(mobile: boolean)
	if self._peekMobile == mobile and not mobile then return end
	self._peekMobile = mobile
	local peekH = if mobile then self:_peekHandset() else PEEK
	if self.statusBar then self.statusBar.Visible = not mobile end
	self.peek.Position = UDim2.fromOffset(0, if mobile then 0 else STATUS_H)
	self.peek.Size = UDim2.new(1, 0, 0, if mobile then peekH - BEZEL else PEEK - BEZEL - STATUS_H)
	self.peekRule.Visible = not mobile
	self.peekGrab.Visible = mobile
	-- the row sits under the grab handle: 16 hp down, the rest of the peek
	local rowY = if mobile then 16 else 0
	for _, f in ipairs({ self.peekIdle, self.peekUnread } :: { Frame }) do
		f.Position = UDim2.fromOffset(0, rowY)
		f.Size = UDim2.new(1, 0, 1, -rowY)
	end
	-- idle: the clock and PHONE (compact), PHONE and the key (desktop)
	self.peekClock.Visible = mobile
	self.peekSignal.Visible = mobile
	self.peekName.TextSize = if mobile then 24 else 16
	self.peekName.FontFace = if mobile then Theme.FACE.MED else Theme.FACE.BOLD
	self.peekName.Position = UDim2.fromOffset(if mobile then 92 else 22, 0)
	self.peekName.Size = UDim2.new(1, if mobile then -140 else -80, 1, 0)
	if self.peekChip and mobile then
		self.peekChip.Visible = false
	elseif self._drawChip then
		self._drawChip()
	end
	-- unread: a white badge (gold stays rare on a phone) and the newest line
	self.peekBadge.BackgroundColor3 = if mobile then C.INK else C.ACCENT
	self.peekBadge.Size = UDim2.fromOffset(if mobile then 36 else 32, if mobile then 33 else 24)
	self.peekBadgeCorner.CornerRadius = UDim.new(0, if mobile then 16 else 12)
	self.peekCount.TextSize = if mobile then 22 else 14
	self.peekCount.TextColor3 = if mobile then C.BG else C.GOLD_INK
	self.peekLine.FontFace = if mobile then Theme.FACE.MED else BODY_BOLD
	self.peekLine.TextSize = if mobile then 24 else BODY_PX
	self.peekLine.Position = UDim2.fromOffset(if mobile then 64 else 56, 0)
	self.peekLine.Size = UDim2.new(1, if mobile then -(64 + 16) else -(56 + 16), 1, 0)
	-- the tap area: the whole visible handset, down to the screen's edge
	local _, b = self:_avoid()
	self.peekButton.Size = UDim2.new(1, 0, 0, if mobile then peekH + math.ceil(b / self.peekScale) + 4 else PEEK)
	self:_refreshBadges()
end

-- MOBILE HUD (2026-10-14): the put-away peek in handset px (HudZones'
-- real-px peek, 41, or a thumb counted to the screen's edge)
function Phone:_peekHandset(): number
	return math.ceil(HudZones.phonePeek(self.gui) / self.peekScale)
end

-- Size, scale and place the handset for its state; tweened when `ti` is set.
function Phone:_place(ti: TweenInfo?)
	local tucked = self:_tucked()
	self:_peekStyle(tucked)
	local w = if tucked then self:_tuckedWidth() else PW
	local size = UDim2.fromOffset(w, PH)
	local scale = if tucked then self.peekScale else self.scale
	local pos = self:_target()
	-- GTA PULL-UP: a narrow put-away handset clips its sides; the status
	-- bar keeps the clock, and the signal / notch only when there is room
	self.body.ClipsDescendants = tucked
	if self.notchBtn then self.notchBtn.Visible = not tucked or w >= 260 end
	if self.signal then self.signal.Visible = not tucked or w >= 190 end
	if ti then
		self.tween = TweenService:Create(self.body, ti, { Position = pos, Size = size })
		self.tween:Play()
		TweenService:Create(self.uiScale, ti, { Scale = scale }):Play()
	else
		self.body.Position = pos
		self.body.Size = size
		self.uiScale.Scale = scale
	end
end

--[[
	ONE HUD (2026-10-15): the HUD steps aside while the desk terminal is open
	(HudQueue.onAside): the put-away phone slides down off the screen, an
	open one is put away first. It slides back up on close.
]]
function Phone:setAside(on: boolean)
	if self.aside == on then return end
	self.aside = on
	if on and self.open then
		self:setOpen(false)
	end
	if self.tween then self.tween:Cancel() end
	self:_place(CLOSE_TWEEN)
end

function Phone:isOpen(): boolean
	return self.open
end

function Phone:toggle()
	self:setOpen(not self.open)
end

-- `app` is optional: open straight into it. Otherwise the phone comes back
-- on whatever screen it was put away on.
function Phone:setOpen(v: boolean, app: string?)
	if app and (self.screens :: any)[app] then
		self:_show(app, true)
	end
	if self.open == v then return end
	self.open = v
	self.lift = 0

	if self.tween then self.tween:Cancel() end
	self:_place(v and OPEN_TWEEN or CLOSE_TWEEN) -- PHONE EDGES (2026-10-12): size and scale too, on a phone

	self.peek.Visible = not v
	self.peekButton.Visible = not v
	-- S4: a pad selects inside the open phone and B puts it away
	if v then
		InputHints.focus(self.body)
		ContextActionService:BindActionAtPriority("BS_S4_PhoneBack", function(_, st)
			if st ~= Enum.UserInputState.Begin then return Enum.ContextActionResult.Pass end
			self:setOpen(false)
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.ButtonB)
	else
		InputHints.unfocus(self.body)
		ContextActionService:UnbindAction("BS_S4_PhoneBack")
	end
	if v then
		self:_clearUnread(self.app)
		if self.app == "MARKET" then self:_refreshMarket(true) end
	end
	self:_refreshBadges()
end

function Phone:openApp(app: string)
	self:setOpen(true, app)
end

function Phone:_show(app: string, instant: boolean?)
	local target = (self.screens :: any)[app]
	if not target then return end
	for id, scr in pairs(self.screens :: any) do
		(scr :: Frame).Visible = (id == app)
	end
	self.app = app
	if not instant then
		target.Position = UDim2.fromOffset(app == "HOME" and -18 or 18, 0)
		TweenService:Create(target, Theme.TWEEN.FAST, { Position = UDim2.fromOffset(0, 0) }):Play()
	end
	if self.open then
		self:_clearUnread(app)
		self:_refreshBadges()
	end
	if app == "MARKET" then self:_refreshMarket(true) end
end

function Phone:_clearUnread(app: string)
	if self.unread[app] then
		self.unread[app] = 0
	end
end

-- Count something new for `app` unless the player is looking at it.
function Phone:_bump(app: string, who: string, text: string)
	if self.open and self.app == app then return end
	self.unread[app] = (self.unread[app] or 0) + 1
	self.note = { app = app, text = text, who = who }
	self:_refreshBadges()
end

-- The real count, capped at 99. Not "9+": the owner read that as an age
-- rating (2026-10-03).
local function badgeText(n: number): string
	return tostring(math.min(n, 99))
end

function Phone:_refreshBadges()
	local total = 0
	for _, app in ipairs(APPS) do
		local n = self.unread[app] or 0
		total += n
		local t = self.tiles[app]
		if t then
			t.badge.Visible = n > 0
			t.count.Text = badgeText(n)
		end
	end
	local note = self.note
	local showNote = total > 0 and note ~= nil
	self.peekIdle.Visible = not showNote
	self.peekUnread.Visible = showNote
	if showNote and note then
		self.peekCount.Text = badgeText(total)
		local who = (note :: any).who
		local lead = (type(who) == "string" and who ~= "") and who or note.app
		-- MOBILE HUD (2026-10-14): on the put-away phone the lead is the
		-- caption colour, not gold (gold stays rare on a phone)
		local leadColour = if self._peekMobile then C.DIM else C.ACCENT
		self.peekLine.Text = ('<font color="#%s">%s</font>  %s'):format(
			leadColour:ToHex(), string.upper(lead), (note.text:gsub("[<>&]", "")))
	end
end

-- ───────────────────────────────────────────────────────────────────
-- NEWS: a post
-- ───────────────────────────────────────────────────────────────────
function Phone:post(payload: any)
	if type(payload) ~= "table" then return end

	-- Accept every spelling this remote has worn. `signal` is NOT read, on
	-- purpose: see the header.
	local srcId = payload.src or payload.source or payload.sourceId
	local def = sourceDef(srcId)
	local text = payload.text or payload.headline or payload.body
	if type(text) ~= "string" or text == "" then return end

	local display = payload.display or (def and def.display) or (type(srcId) == "string" and srcId) or "Newswire"
	local handle = payload.handle or (def and def.handle) or ""
	local tint = (def and def.tint) or C.INK
	if typeof(payload.tint) == "Color3" then
		tint = payload.tint
	end
	local verified = payload.verified
	if verified == nil and def then
		verified = def.verified
	end

	self.empty.Visible = false
	self.order -= 1

	local post = box(self.feed, "Post")
	post.Size = UDim2.new(1, 0, 0, 0)
	post.AutomaticSize = Enum.AutomaticSize.Y
	post.LayoutOrder = self.order

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, PAD)
	pad.PaddingRight = UDim.new(0, PAD)
	pad.PaddingTop = UDim.new(0, 12)
	pad.PaddingBottom = UDim.new(0, 12)
	pad.Parent = post

	local col = Instance.new("UIListLayout")
	col.FillDirection = Enum.FillDirection.Vertical
	col.SortOrder = Enum.SortOrder.LayoutOrder
	col.Padding = UDim.new(0, 6)
	col.Parent = post

	-- ── header row ─────────────────────────────────────────────────
	local head = box(post, "Head")
	head.Size = UDim2.new(1, 0, 0, 38)
	head.LayoutOrder = 1

	local av = avatar(head, 34, tint, tostring(display))
	av.Position = UDim2.fromOffset(0, 2)

	-- Name row: clipped, and stopped short of the NEW! tag, so a long handle
	-- runs out of room instead of running over it.
	local nameRow = box(head, "NameRow")
	nameRow.Size = UDim2.new(1, -(44 + 46), 0, 22)
	nameRow.Position = UDim2.fromOffset(44, 0)
	nameRow.ClipsDescendants = true

	local rowLayout = Instance.new("UIListLayout")
	rowLayout.FillDirection = Enum.FillDirection.Horizontal
	rowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	rowLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rowLayout.Padding = UDim.new(0, 5)
	rowLayout.Parent = nameRow

	local nameLbl = inline(nameRow, Theme.FACE.BOLD, 16, C.INK, tostring(display))
	nameLbl.LayoutOrder = 1

	if verified then
		-- drawn, not a glyph: no image assets exist and not every font has a tick
		local tick = box(nameRow, "Verified", TICK_BLUE)
		tick.Size = UDim2.fromOffset(15, 15)
		tick.LayoutOrder = 2
		Theme.corner(tick, 8)
		seg(tick, 4, 8, 6.5, 10.5, 2, Color3.new(1, 1, 1))
		seg(tick, 6.5, 10.5, 11, 5, 2, Color3.new(1, 1, 1))
	end

	-- the handle sits under the name: at 14px it no longer fits beside it
	if handle ~= "" then
		local h = label(head, Theme.FACE.BODY, 14, C.DIM, tostring(handle))
		h.Position = UDim2.fromOffset(44, 20)
		h.Size = UDim2.new(1, -44, 0, 18)
	end

	-- NEW! tag, top-right, for a few seconds (frame 07)
	local tag = label(head, Theme.FACE.BOLD, 14, C.ACCENT, "NEW!")
	tag.AnchorPoint = Vector2.new(1, 0)
	tag.Position = UDim2.new(1, 0, 0, 0)
	tag.Size = UDim2.fromOffset(42, 20)
	tag.TextXAlignment = Enum.TextXAlignment.Right
	task.delay(NEW_TAG_TIME, function()
		if tag.Parent then tag:Destroy() end
	end)

	-- ── body ───────────────────────────────────────────────────────
	local bodyLbl = para(post, BODY_BOLD, BODY_PX, C.INK, text)
	bodyLbl.LayoutOrder = 2

	-- ── timestamp ──────────────────────────────────────────────────
	-- the server stamps the post; fall back to now if it did not
	local when = tonumber(payload.timestamp) or os.time()
	local stamp = label(post, Theme.FACE.NUM, 14, C.DIM, (os.date("%I:%M %p  %b %d", when):gsub("^0", "")))
	stamp.Size = UDim2.new(1, 0, 0, 18)
	stamp.LayoutOrder = 3

	-- ── engagement ─────────────────────────────────────────────────
	local eng = box(post, "Engagement")
	eng.Size = UDim2.new(1, 0, 0, 20)
	eng.LayoutOrder = 4

	self:_engagement(eng, 0.00, "comment", self.rng:NextInteger(400, 9_000))
	self:_engagement(eng, 0.34, "like", self.rng:NextInteger(2_000, 48_000))
	self:_engagement(eng, 0.68, "share", self.rng:NextInteger(200, 8_000))

	-- ── separator ──────────────────────────────────────────────────
	local sep = box(post, "Sep", C.LINE)
	sep.Size = UDim2.new(1, 0, 0, 1)
	sep.LayoutOrder = 5

	-- ── bookkeeping ────────────────────────────────────────────────
	table.insert(self.posts, post)
	while #self.posts > MAX_POSTS do
		local old = table.remove(self.posts, 1)
		if old then old:Destroy() end
	end

	self.latestWho.Text = string.upper(tostring(display))
	self.latestText.Text = text

	if self.open and self.app == "NEWS" then
		-- Only snap to the newest if they were already reading the top. Yanking
		-- the list out from under someone mid-scroll is how you make an
		-- information channel unusable.
		if self.feed.CanvasPosition.Y <= 48 then
			self.feed.CanvasPosition = Vector2.new(0, 0)
		end
	end
	self:_bump("NEWS", tostring(display), text)
end

-- Icons drawn from frames: there are no image assets in this project.
function Phone:_engagement(parent: Instance, x: number, kind: string, n: number)
	local holder = box(parent, "Eng")
	holder.Size = UDim2.new(0.32, 0, 1, 0)
	holder.Position = UDim2.fromScale(x, 0)

	if kind == "comment" then
		local bubble = box(holder, "Bubble")
		bubble.Size = UDim2.fromOffset(14, 11)
		bubble.Position = UDim2.fromOffset(0, 3)
		Theme.corner(bubble, 4)
		Theme.stroke(bubble, C.DIM, 1.5)
		local tail = box(holder, "Tail", C.DIM)
		tail.Size = UDim2.fromOffset(4, 4)
		tail.Position = UDim2.fromOffset(2, 12)
		tail.Rotation = 45

	elseif kind == "like" then
		for i = 0, 1 do
			local lobe = box(holder, "Lobe", C.DIM)
			lobe.Size = UDim2.fromOffset(8, 8)
			lobe.Position = UDim2.fromOffset(i * 5, 4)
			Theme.corner(lobe, 4)
		end
		local point = box(holder, "Point", C.DIM)
		point.Size = UDim2.fromOffset(9, 9)
		point.Position = UDim2.fromOffset(2, 7)
		point.Rotation = 45

	else
		seg(holder, 0, 12, 13, 6, 3, C.DIM)
		seg(holder, 2, 13, 7, 16, 3, C.DIM)
	end

	local lbl = label(holder, Theme.FACE.NUM, 14, C.INK, count(n))
	lbl.Size = UDim2.new(1, -22, 1, 0)
	lbl.Position = UDim2.fromOffset(22, 0)
end

-- ───────────────────────────────────────────────────────────────────
-- MESSAGES and CALLS: one row shape
-- ───────────────────────────────────────────────────────────────────
function Phone:_listRow(list: ScrollingFrame, rows: { Frame }, max: number, who: string, text: string,
	right: string, rightColour: Color3, tint: Color3): Frame
	self.order -= 1
	local row = box(list, "Row")
	row.Size = UDim2.new(1, 0, 0, 0)
	row.AutomaticSize = Enum.AutomaticSize.Y
	row.LayoutOrder = self.order

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, PAD)
	pad.PaddingRight = UDim.new(0, PAD)
	pad.PaddingTop = UDim.new(0, 10)
	pad.PaddingBottom = UDim.new(0, 12)
	pad.Parent = row

	local av = avatar(row, 36, tint, who)
	av.Position = UDim2.fromOffset(0, 2)

	-- a real player's row reads their display name, like the initial
	local name = label(row, Theme.FACE.BOLD, 16, C.INK, Names.forUser(who))
	name.Position = UDim2.fromOffset(46, 0)
	name.Size = UDim2.new(1, -(46 + 84), 0, 22)

	local side = label(row, Theme.FACE.NUM, 14, rightColour, right)
	side.AnchorPoint = Vector2.new(1, 0)
	side.Position = UDim2.new(1, 0, 0, 0)
	side.Size = UDim2.fromOffset(80, 22)
	side.TextXAlignment = Enum.TextXAlignment.Right

	local holder = box(row, "Text")
	holder.Position = UDim2.fromOffset(46, 24)
	holder.Size = UDim2.new(1, -46, 0, 0)
	holder.AutomaticSize = Enum.AutomaticSize.Y
	local body = para(holder, BODY_FACE, BODY_PX, C.INK, text)
	body.Name = "Body"

	local sep = box(row, "Sep", C.LINE)
	sep.BackgroundTransparency = 0.4
	sep.AnchorPoint = Vector2.new(0, 1)
	sep.Position = UDim2.new(0, 0, 1, 12)
	sep.Size = UDim2.new(1, 0, 0, 1)

	table.insert(rows, row)
	while #rows > max do
		local old = table.remove(rows, 1)
		if old then old:Destroy() end
	end
	if list.CanvasPosition.Y <= 48 then
		list.CanvasPosition = Vector2.new(0, 0)
	end
	return row
end

-- { from, text, timestamp?, tint? } — nothing on the server sends these yet.
function Phone:message(p: any)
	if type(p) ~= "table" then return end
	local text = p.text or p.body
	if type(text) ~= "string" or text == "" then return end
	local from = tostring(p.from or p.sender or "Unknown")
	local tint = typeof(p.tint) == "Color3" and p.tint or C.EDGE
	self.msgEmpty.Visible = false
	self:_listRow(self.msgList, self.msgRows, MAX_MESSAGES, from, text,
		clockText(tonumber(p.timestamp)), C.DIM, tint)
	self:_bump("MESSAGES", from, text)
end

--[[
	The run clock. Fed from HUD on every PhaseChanged and on the state push a
	joiner gets, so a player who arrives mid-day sees the right time of day
	rather than 9:30 until the next phase boundary.

	Reads defensively: a packet missing `timeLeft` leaves the last known value
	running rather than snapping the clock to zero.
]]
function Phone:setClock(p: any)
	if type(p) ~= "table" then return end
	if type(p.phase) == "string" then
		self.clockPhase = p.phase
		self.clockTotal = tonumber(Config.PHASE_DURATION[p.phase]) or self.clockTotal or 1
	end
	local left = tonumber(p.timeLeft)
	if left then
		self.clockLeft = left
		self.clockSyncAt = os.clock()
	end
	local day = tonumber(p.day)
	if day then self.clockDay = day end
	self:_drawClock()
end

function Phone:_drawClock()
	local total = tonumber(self.clockTotal) or 0
	local left = tonumber(self.clockLeft) or 0
	if self.clockSyncAt then
		left = math.max(left - (os.clock() - self.clockSyncAt), 0)
	end
	local mins = marketMinutes(self.clockPhase, left, total)
	local txt = marketText(mins)
	if self.statusClock.Text ~= txt then
		self.statusClock.Text = txt
		self.bigClock.Text = txt
		-- MOBILE HUD (2026-10-14): the put-away row's clock, "9:33"
		if self.peekClock then self.peekClock.Text = (txt:gsub("%s*[AP]M$", "")) end
	end

	-- Day 1 is a Monday and a trading week is five days, so day 6 comes back
	-- round to Monday. The day number is what the player actually thinks in,
	-- so it leads; the weekday is flavour behind it.
	local day = math.max(tonumber(self.clockDay) or 1, 1)
	local wd = WEEKDAYS[((day - 1) % #WEEKDAYS) + 1]
	local line = ("%s  ·  DAY %d"):format(wd, day)
	if self.dateLbl.Text ~= line then self.dateLbl.Text = line end
end

-- { caller, text, status?, timestamp? } — status "missed" is flagged; any
-- other value (or none) just shows the time.
function Phone:logCall(p: any)
	if type(p) ~= "table" then return end
	local caller = tostring(p.caller or p.from or "Unknown caller")
	local text = p.text
	if type(text) ~= "string" then
		text = (type(p.lines) == "table" and type(p.lines[1]) == "string") and p.lines[1] or ""
	end
	local missed = type(p.status) == "string" and string.lower(p.status) == "missed"
	self.callEmpty.Visible = false
	self:_listRow(self.callList, self.callRows, MAX_CALLS, caller, text,
		missed and "MISSED" or clockText(tonumber(p.timestamp)),
		missed and (C.WARN or C.ACCENT) or C.DIM, C.GOLD_DEEP)
	self:_bump("CALLS", caller, text ~= "" and text or "Incoming call")
end

-- ───────────────────────────────────────────────────────────────────
-- MARKET: data in
-- ───────────────────────────────────────────────────────────────────
function Phone:_marketVisible(): boolean
	return self.open and self.app == "MARKET"
end

--[[
	One entry point, called by HUD from a MarketStore subscription. `kind` is
	the store's event name; the only two that matter here are "init" (history
	landed, so the sparkline can start with a past instead of a flat line) and
	"tick" (a new sample).

	The phone does not keep prices of its own any more — MarketStore.prices is
	the one copy — and it never has to worry about catching the MarketInit
	one-shot, which it used to miss most sessions.
]]
function Phone:marketChanged(kind: string)
	if kind == "init" then
		self:_seedSeries()
	elseif kind ~= "tick" then
		return
	end

	local now = os.clock()
	local sample = now - self.lastSample >= SPARK_SAMPLE
	if sample then
		self.lastSample = now
		for i = 1, #Config.ASSETS do
			local v = MarketStore.prices[i]
			if v then
				local ser = self.series[i]
				if not ser then
					ser = {}
					self.series[i] = ser
				end
				table.insert(ser, v)
				while #ser > SPARK_POINTS do table.remove(ser, 1) end
			end
		end
	end

	-- only draw what someone can see
	if self:_marketVisible() then self:_refreshMarket(sample or kind == "init") end
end

-- Backfill the sparkline from candle history the first time it arrives, so a
-- player who opens MARKET in the first minute sees a line rather than a dot.
-- Only ever fills an EMPTY series: live samples are the real thing and a
-- re-fired init must not overwrite them.
function Phone:_seedSeries()
	for i = 1, #Config.ASSETS do
		local existing = self.series[i]
		if not existing or #existing == 0 then
			local hist = MarketStore.candles[i]
			if hist and #hist > 0 then
				local ser = {}
				for k = math.max(1, #hist - SPARK_POINTS + 1), #hist do
					local c = hist[k]
					if type(c) == "table" and tonumber(c.c) then
						table.insert(ser, c.c)
					end
				end
				self.series[i] = ser
			end
		end
	end
end

function Phone:_refreshMarket(redraw: boolean?)
	for i, row in ipairs(self.marketRows) do
		local px = MarketStore.prices[i]
		local s = self.series[i] or {}
		if px then
			row.price.Text = Format.price(px)
			local first = s[1]
			if first and first > 0 then
				local frac = (px - first) / first
				local dir = Format.direction(frac, 1e-5)
				row.chg.Text = Format.pct(frac)
				row.chg.TextColor3 = Theme.dirColor(dir)
			end
		end
		if redraw then
			-- a shady ticker's sparkline is ShadyTape.lie of the real minute:
			-- smoother, its dips part-filled, tilted up, ending on the real
			-- price. The price and % beside it stay true. Never enough to be sure.
			self:_drawSpark(row, if row.shade then ShadyTape.lie(s, row.shade) else s)
		end
	end
end

function Phone:_drawSpark(row: any, s: { number })
	local n = #s
	if n < 2 then
		for _, f in ipairs(row.segs) do f.Visible = false end
		row.dot.Visible = false
		return
	end
	local lo, hi = math.huge, -math.huge
	for _, v in ipairs(s) do
		if v < lo then lo = v end
		if v > hi then hi = v end
	end
	-- a flat minute draws flat and centred, not as noise blown up to full height
	local span = math.max(hi - lo, hi * 0.002)
	local mid = (hi + lo) / 2
	lo = mid - span / 2
	local colour = Theme.dirColor(Format.direction(s[n] - s[1], s[1] * 1e-5))
	local function pt(k: number): (number, number)
		local x = (k - 1) / (n - 1) * SPARK_W
		local y = SPARK_H - 2 - (s[k] - lo) / span * (SPARK_H - 4)
		return x, y
	end
	for k, f in ipairs(row.segs) do
		if k < n then
			local x1, y1 = pt(k)
			local x2, y2 = pt(k + 1)
			placeSeg(f, x1, y1, x2, y2, 2)
			f.BackgroundColor3 = colour
			f.Visible = true
		else
			f.Visible = false
		end
	end
	local x, y = pt(n)
	row.dot.Position = UDim2.fromOffset(x, y)
	row.dot.BackgroundColor3 = colour
	row.dot.Visible = true
end

-- ───────────────────────────────────────────────────────────────────
function Phone:destroy()
	self.alive = false
	ContextActionService:UnbindAction(ACTION)
	for _, c in ipairs(self.conns) do c:Disconnect() end
	if self.body then self.body:Destroy() end
	if current == self then current = nil end
end

return Phone
