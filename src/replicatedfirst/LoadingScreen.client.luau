--!strict
--[[
	LoadingScreen — the first thing anyone sees, and the first thing that can
	ruin the night.

	It lives in ReplicatedFirst because it has to be on screen before the rest of
	the client exists. By the time StarterPlayerScripts runs the player has
	already spent a second staring at a grey void with a spinning Roblox logo,
	and that second is the one where they decide what kind of game this is.

	Two rules this file exists to enforce:

	  * It does not lie. The bar is driven by the per-item callback of
	    ContentProvider:PreloadAsync, so it measures real work finishing. A tween
	    that fills to 100% over a fixed two seconds is theatre, and it is
	    visibly theatre the moment the client is actually slow. If there is
	    nothing to preload it says READY rather than inventing a delay.
	  * It does not hang. A loading screen that never ends is the worst possible
	    bug here, so every wait has a deadline, and an absolute watchdog sits on
	    top of all of them. If preloading stalls we proceed regardless: assets
	    streaming in late is survivable, a client stuck behind a black rectangle
	    is not.

	It cannot require Theme — that lives in StarterPlayerScripts and has not been
	cloned into PlayerScripts yet — so the palette and the faces below are a
	deliberate COPY of `src/client/UI/Theme.luau`. If Theme's navy or its font
	families change, change them here too. There is no way to share them.

	── WHAT CHANGED IN THE VISUAL OVERHAUL ────────────────────────────
	Four things, in order of how much they mattered:

	  1. THE LOGICAL CANVAS. Every number in the old version was a raw pixel
	     offset — a 620x84 wordmark, a 190px mark, a 560px bar. Roblox GUI is
	     measured in real pixels, so on a large monitor the whole composition
	     shrank into a small island in the middle of a black field. That is the
	     single reason this screen read as unfinished. Now `applyCanvas` sizes
	     the root to `viewport / scale` and hands that root a `UIScale`, so
	     everything below is authored against a canvas that is always about
	     900 logical pixels tall whatever the display is.

	  2. NO TEXTSCALED. Type size is a decision, not a side effect of the box a
	     label happens to sit in. Everything here sets an explicit `TextSize`
	     from the `TYPE` table, so the hierarchy is the same on every machine.

	  3. THE TICKER MOVED TO THE BOTTOM. It used to be pinned at y=0, directly
	     underneath Roblox's own topbar and chat buttons, so it was permanently
	     half-covered. Nothing we draw in the top forty pixels is ours.

	  4. FONTS. Luckiest Guy for the wordmark and nothing else, Oswald for
	     labels, RobotoMono for every number. See `face()` for why each one is
	     resolved defensively.
]]

local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local bootClock = os.clock() -- TELEPORT SPEED (2026-10-14): see the "done in" print
-- The default splash goes immediately, before anything else can yield.
pcall(function()
	ReplicatedFirst:RemoveDefaultLoadingScreen()
end)

-- ── deadlines ──────────────────────────────────────────────────────
-- Config has no numbers for these because nothing else in the game needs a
-- timeout; they exist purely so this screen cannot deadlock.
-- TODO(config): CONFIG_WAIT — seconds to wait for ReplicatedStorage.Shared
local CONFIG_WAIT = 8
-- TODO(config): LOADED_TIMEOUT — seconds to wait for game:IsLoaded()
local LOADED_TIMEOUT = 20
-- TODO(config): PRELOAD_TIMEOUT — seconds PreloadAsync gets before we move on
local PRELOAD_TIMEOUT = 15
-- TODO(config): HARD_TIMEOUT — absolute watchdog; the screen cannot outlive it
local HARD_TIMEOUT = 30
-- TODO(config): MAX_PRELOAD — cap on instances handed to PreloadAsync
local MAX_PRELOAD = 512
-- TODO(config): SCAN_BUDGET — descendants examined before we stop looking
local SCAN_BUDGET = 25000

-- ── the logical canvas ─────────────────────────────────────────────
-- Authoring height. Every offset below is in logical pixels against a canvas
-- this tall; the scale factor makes that true on any display.
local CANVAS_H = 900
-- Below this logical width the two-column layout does not fit and we stack.
local NARROW_AT = 1100
-- Clamped so a tiny window does not blow the type up, and a 4K display does
-- not render a 28px caption as though it were a headline.
local SCALE_MIN, SCALE_MAX = 0.75, 2.00

-- Ticker motion. DESIGN_SYSTEM §5 fixes this at 0.055 strip-widths per second;
-- the strip was two viewports wide, so on the reference 1600-wide canvas that
-- works out at 0.055 * 2 * 1600 ≈ 176 logical pixels per second. Expressing it
-- in pixels rather than strip-widths means the speed no longer changes when the
-- window does, which was never the intent.
local TICKER_PX_PER_SEC = 176
local TICKER_H = 46
local TICKER_CELL_W = 250

-- ── brand ──────────────────────────────────────────────────────────
-- Set this to a Roblox image asset id ("rbxassetid://...") when the real bull
-- mark exists. The typographic monogram below hides itself the moment it is
-- filled in; nothing else needs to change.
-- TODO(brand): drop the generated bull-skull asset id in here.
local LOGO_IMAGE = ""

-- ReplicatedFirst runs early enough that LocalPlayer can still be nil. Indexing
-- it here would throw before a single pixel existed, and because the default
-- splash has already been removed the player would be left looking at a black
-- rectangle for the rest of the session. This is the single most dangerous line
-- in the file.
local player = Players.LocalPlayer
if not player then
	Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
	player = Players.LocalPlayer
end
if not player then
	-- Nothing sane left to do. Let the engine put its own splash back rather
	-- than leaving the screen empty.
	return
end
local playerGui = player:WaitForChild("PlayerGui")

-- PHONE LANDSCAPE (2026-10-11): the owner, on portrait: "so abysmal ... it
-- needs to be landscape". The place's StarterGui.ScreenOrientation should be
-- LandscapeSensor (set in Edit); this is the same lock at runtime, as early as
-- the client exists, so a place file that was saved without it still turns.
-- Desktop ignores the property.
pcall(function()
	(playerGui :: PlayerGui).ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
end)

-- ── the screen goes up before anything is resolved ─────────────────
-- Resolving Config can yield. Nothing may yield before there are pixels on the
-- screen, or removing the default splash has made things worse, not better.
local gui = Instance.new("ScreenGui")
gui.Name = "BrokeStreetLoading"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 10000
gui.Parent = playerGui

-- `backdrop` is the full screen and never moves. `root` is the logical canvas
-- everything is authored against: it is sized to viewport/scale and carries the
-- UIScale that makes the two agree.
local backdrop = Instance.new("Frame")
backdrop.Name = "Backdrop"
backdrop.Size = UDim2.fromScale(1, 1)
backdrop.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
backdrop.BorderSizePixel = 0
backdrop.Parent = gui
-- REAL DEVICE (2026-10-21): black past every screen edge whatever the device's
-- insets (UI/Screen.fullBleed's rule; ReplicatedFirst cannot wait for it)
backdrop:SetAttribute("BS_Backdrop", true)
pcall(function() gui.ClipToDeviceSafeArea = false end)
for _, s in ipairs({
	{ "BS_Bleed_T", UDim2.new(0, -4000, 0, -4000), UDim2.new(1, 8000, 0, 4000) },
	{ "BS_Bleed_B", UDim2.new(0, -4000, 1, 0), UDim2.new(1, 8000, 0, 4000) },
	{ "BS_Bleed_L", UDim2.new(0, -4000, 0, 0), UDim2.new(0, 4000, 1, 0) },
	{ "BS_Bleed_R", UDim2.new(1, 0, 0, 0), UDim2.new(0, 4000, 1, 0) },
}) do
	local b = Instance.new("Frame")
	b.Name = s[1]
	b.Position = s[2]
	b.Size = s[3]
	b.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	b.BorderSizePixel = 0
	b.ZIndex = -100
	b.Parent = backdrop
	backdrop:GetPropertyChangedSignal("BackgroundTransparency"):Connect(function()
		b.BackgroundTransparency = backdrop.BackgroundTransparency
	end)
end

local root = Instance.new("Frame")
root.Name = "Canvas"
root.BackgroundTransparency = 1
root.BorderSizePixel = 0
root.Size = UDim2.fromScale(1, 1)
root.Parent = backdrop

local uiScale = Instance.new("UIScale")
uiScale.Scale = 1
uiScale.Parent = root

-- The dead-man's switch, armed before anything else can fail. Everything below
-- this line — resolving Config, building the mark, the preload pass — could in
-- principle throw, and if it did without this the player would be staring at a
-- black rectangle with no default splash behind it. Whatever happens, the
-- screen is gone by HARD_TIMEOUT. The orderly finish() defined later cancels
-- nothing: it simply gets there first and destroys the GUI itself.
-- One second behind the orderly watchdog, so a healthy run always gets its
-- fade and this only ever fires when something genuinely broke.
task.delay(HARD_TIMEOUT + 1 + 2, function()
	if gui and gui.Parent then
		warn("[LoadingScreen] dead-man's switch fired — tearing the screen down")
		gui:Destroy()
	end
end)

-- ── config ─────────────────────────────────────────────────────────
local Config: any = nil
do
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	if not shared then
		shared = ReplicatedStorage:WaitForChild("Shared", CONFIG_WAIT)
	end
	if shared then
		local mod = shared:FindFirstChild("Config")
		if mod and mod:IsA("ModuleScript") then
			local ok, res = pcall(require, mod)
			if ok then Config = res end
		end
	end
end

--[[
	The palette, copied from Theme.luau — see the header. Config.UI is NOT the
	source for the surfaces any more: it still holds the old neutral near-black,
	which reads as greyscale on a monitor, and the overhaul moved the whole game
	onto the navy from reference frame 05. ACCENT is read from Config where it
	exists, because gold is a meaning colour and Config owns those.
]]
local ACCENT_FALLBACK = Color3.fromRGB(245, 179, 1)
local UI = {
	BG     = Color3.fromRGB(10, 18, 34),
	PANEL  = Color3.fromRGB(16, 28, 50),
	LINE   = Color3.fromRGB(44, 68, 108),
	INK    = Color3.fromRGB(255, 255, 255),
	DIM    = Color3.fromRGB(176, 196, 226),
	FAINT  = Color3.fromRGB(116, 140, 176),
	ACCENT = (Config and Config.UI and Config.UI.ACCENT) or ACCENT_FALLBACK,
}

local LOADING = (Config and Config.LOADING) or { MIN_TIME = 2.2, TIP_INTERVAL = 3.4, FADE_TIME = 0.6 }
local TIPS: { string } = (Config and Config.LOADING_TIPS) or {}
local ASSETS: { any } = (Config and Config.ASSETS) or {}

local MIN_TIME = tonumber(LOADING.MIN_TIME) or 2.2

-- TELEPORT SPEED (2026-10-14): a player arriving by teleport (START -> the
-- floor, or the lift home) saw this splash a minute ago and has just sat
-- through Roblox's teleport screen. No minimum on top of that, and a stalled
-- preload is given up on after TELEPORT_PRELOAD_TIMEOUT instead of 15 s:
-- the assets are mostly in the client's cache already, and late streaming
-- is survivable. A fresh join is unchanged.
local TELEPORT_PRELOAD_TIMEOUT = 6
local arrivedByTeleport = false
pcall(function()
	arrivedByTeleport = game:GetService("TeleportService"):GetLocalPlayerTeleportData() ~= nil
end)
if arrivedByTeleport then
	MIN_TIME = 0
	PRELOAD_TIMEOUT = math.min(PRELOAD_TIMEOUT, TELEPORT_PRELOAD_TIMEOUT)
end
local TIP_INTERVAL = tonumber(LOADING.TIP_INTERVAL) or 3.4
local FADE_TIME = tonumber(LOADING.FADE_TIME) or 0.6

backdrop.BackgroundColor3 = UI.BG

-- ── faces ──────────────────────────────────────────────────────────
--[[
	Resolve a font family defensively.

	`Font.new` on a family path that does not exist does not throw at
	construction — it fails silently at render and the text simply disappears,
	which in ReplicatedFirst means a blank splash with no error to find it by.
	So each face is built inside a pcall and falls back to the legacy enum,
	which the engine guarantees. The families are the ones Theme.luau uses.
]]
local function face(path: string, weight: Enum.FontWeight, fallback: Enum.Font): Font
	local ok, f = pcall(Font.new, path, weight)
	if ok and f then return f end
	local ok2, f2 = pcall(Font.fromEnum, fallback)
	if ok2 and f2 then return f2 end
	return Font.fromEnum(Enum.Font.SourceSansBold)
end

local OSWALD_PATH = "rbxasset://fonts/families/Oswald.json"
local MONO_PATH = "rbxasset://fonts/families/RobotoMono.json"
local LUCKY_PATH = "rbxasset://fonts/families/LuckiestGuy.json"

local FACE = {
	-- Luckiest Guy is the display face and it appears on exactly one string in
	-- this file: the wordmark. It is the loudest thing in the kit and it stops
	-- being loud the moment it is used twice.
	DISPLAY = face(LUCKY_PATH, Enum.FontWeight.Regular, Enum.Font.LuckiestGuy),
	LABEL = face(OSWALD_PATH, Enum.FontWeight.Medium, Enum.Font.Oswald),
	NUM = face(MONO_PATH, Enum.FontWeight.Medium, Enum.Font.RobotoMono),
	BODY = Font.fromEnum(Enum.Font.Gotham),
}

-- The type scale, in logical pixels. Two columns, because the narrow layout is
-- not the wide one shrunk by a constant — the wordmark has to give up far more
-- than the caption does or it stops fitting at all.
local TYPE = {
	WORDMARK = { wide = 76, narrow = 42 },
	EYEBROW = { wide = 13, narrow = 11 },
	TAGLINE = { wide = 14, narrow = 11 },
	STATUS = { wide = 13, narrow = 11 },
	PCT = { wide = 15, narrow = 13 },
	TIP = { wide = 15, narrow = 13 },
	TICKER = { wide = 14, narrow = 12 },
	MONOGRAM = { wide = 74, narrow = 46 },
}

-- ── primitives ─────────────────────────────────────────────────────
local function corner(inst: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = inst
	return c
end

local function frame(parent: Instance, colour: Color3, name: string?): Frame
	local f = Instance.new("Frame")
	f.Name = name or "Frame"
	f.BackgroundColor3 = colour
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

--[[
	A label with an explicit size. No TextScaled anywhere in this file: the
	whole point of the logical canvas is that a 14px caption is a 14px caption,
	and letting the engine pick a size from the box height is what produced a
	front end where the disclaimer was larger than the thing it disclaimed.
]]
local function label(parent: Instance, f: Font, size: number, colour: Color3, str: string?): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.BorderSizePixel = 0
	t.FontFace = f
	t.TextColor3 = colour
	t.TextSize = size
	t.Text = str or ""
	t.TextWrapped = false
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextYAlignment = Enum.TextYAlignment.Center
	t.RichText = true
	t.Parent = parent
	return t
end

--[[
	Letter-spaced caps.

	Roblox has no letter-spacing property, and Oswald caps set solid read as a
	block rather than as signage. Inserting a thin space (U+2009) between the
	glyphs is the only way to get tracking, and tracked gold caps are what the
	small headers in the reference frames actually are. Spaces in the source
	string widen to an en space so the word gaps still win.

	Do not run this over a string that will be measured or truncated — the
	spacing characters count toward the width.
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

-- ── the mark ───────────────────────────────────────────────────────
-- A gold roundel with a monogram in it, plus an empty ImageLabel waiting for
-- the real logo. The previous version drew a bull skull out of rotated rounded
-- frames; at any real resolution it read as a white cartoon cow, and there is
-- no amount of tuning that turns frames-and-rotation into a mark.
local markHolder = Instance.new("Frame")
markHolder.Name = "Mark"
markHolder.BackgroundTransparency = 1
markHolder.AnchorPoint = Vector2.new(0.5, 0.5)
markHolder.Parent = root

local ring = frame(markHolder, UI.BG, "Ring")
ring.BackgroundTransparency = 1
ring.Size = UDim2.fromScale(1, 1)
local ringStroke = Instance.new("UIStroke")
ringStroke.Color = UI.ACCENT
ringStroke.Thickness = 2
ringStroke.Transparency = 0.45
ringStroke.Parent = ring

local monogram = label(markHolder, FACE.DISPLAY, TYPE.MONOGRAM.wide, UI.INK, "SS")
monogram.Size = UDim2.fromScale(1, 1)
monogram.TextTransparency = 0.88
monogram.TextXAlignment = Enum.TextXAlignment.Center

local logo = Instance.new("ImageLabel")
logo.Name = "LogoSlot"
logo.BackgroundTransparency = 1
logo.BorderSizePixel = 0
logo.Size = UDim2.fromScale(1, 1)
logo.ScaleType = Enum.ScaleType.Fit
logo.Image = LOGO_IMAGE
logo.Visible = (LOGO_IMAGE ~= "")
logo.Parent = markHolder

-- When a real mark exists it replaces the placeholder rather than sitting on
-- top of it.
if logo.Visible then
	ring.Visible = false
	monogram.Visible = false
end

-- ── hero ───────────────────────────────────────────────────────────
local hero = Instance.new("Frame")
hero.Name = "Hero"
hero.BackgroundTransparency = 1
hero.BorderSizePixel = 0
hero.Parent = root

local eyebrow = label(hero, FACE.NUM, TYPE.EYEBROW.wide, UI.ACCENT, track("STONK STREET SECURITIES LLC"))

-- The wordmark. Luckiest Guy, gold on the second half, and the only place in
-- the entire client allowed to use the display face at display size.
local wordmark = label(hero, FACE.DISPLAY, TYPE.WORDMARK.wide, UI.INK, "")
wordmark.Text = ("STONK<font color=\"rgb(%d,%d,%d)\">STREET</font>"):format(
	math.floor(UI.ACCENT.R * 255 + 0.5),
	math.floor(UI.ACCENT.G * 255 + 0.5),
	math.floor(UI.ACCENT.B * 255 + 0.5))

local rule = frame(hero, UI.ACCENT, "Rule")
corner(rule, 2)

local tagline = label(hero, FACE.NUM, TYPE.TAGLINE.wide, UI.DIM,
	track("ONE BANK  ·  FOUR TRADERS  ·  FIVE-MINUTE DAYS"))

-- ── footer: progress and tip ───────────────────────────────────────
local footer = Instance.new("Frame")
footer.Name = "Footer"
footer.BackgroundTransparency = 1
footer.BorderSizePixel = 0
footer.AnchorPoint = Vector2.new(0, 1)
footer.Parent = root

local statusLbl = label(footer, FACE.NUM, TYPE.STATUS.wide, UI.FAINT, track("WAITING FOR SERVER"))

local pctLbl = label(footer, FACE.NUM, TYPE.PCT.wide, UI.ACCENT, "0%")
pctLbl.TextXAlignment = Enum.TextXAlignment.Right

local barTrack = frame(footer, UI.LINE, "Track")
local fill = frame(barTrack, UI.ACCENT, "Fill")
fill.Size = UDim2.fromScale(0, 1)

local tipLbl = label(footer, FACE.BODY, TYPE.TIP.wide, UI.FAINT, "")

-- ── ticker ─────────────────────────────────────────────────────────
-- Pinned to the BOTTOM of the screen. The top forty pixels belong to Roblox's
-- own topbar and chat buttons; the old version put the ticker there and it was
-- permanently half-covered.
local tickerBand = frame(root, UI.PANEL, "Ticker")
tickerBand.AnchorPoint = Vector2.new(0, 1)
tickerBand.ClipsDescendants = true

local tickerEdge = Instance.new("Frame")
tickerEdge.Name = "Edge"
tickerEdge.BackgroundColor3 = UI.ACCENT
tickerEdge.BackgroundTransparency = 0.7
tickerEdge.BorderSizePixel = 0
tickerEdge.Size = UDim2.new(1, 0, 0, 1)
tickerEdge.ZIndex = 2
tickerEdge.Parent = tickerBand

local strip = Instance.new("Frame")
strip.Name = "Strip"
strip.BackgroundTransparency = 1
strip.Position = UDim2.fromOffset(0, 0)
strip.Size = UDim2.new(1, 0, 1, 0)
strip.Parent = tickerBand

-- One scroll block is the full set of assets, once. The strip holds however
-- many whole blocks it takes to cover the band twice, so shifting left by
-- exactly one block wraps seamlessly at any width. The old version hardcoded
-- two copies of a strip two viewports wide, which only wrapped cleanly at one
-- particular aspect ratio.
local blockWidth = 0

local function buildTicker(canvasW: number, narrow: boolean)
	for _, child in ipairs(strip:GetChildren()) do
		child:Destroy()
	end

	local n = #ASSETS
	if n == 0 then
		blockWidth = 0
		return
	end

	local cellW = narrow and math.floor(TICKER_CELL_W * 0.8) or TICKER_CELL_W
	blockWidth = n * cellW
	local blocks = math.max(2, math.ceil((canvasW * 2) / blockWidth))
	strip.Size = UDim2.fromOffset(blockWidth * blocks, TICKER_H)

	local size = narrow and TYPE.TICKER.narrow or TYPE.TICKER.wide
	for i = 1, n * blocks do
		local a = ASSETS[((i - 1) % n) + 1]
		local cell = Instance.new("Frame")
		cell.Name = "Cell"
		cell.BackgroundTransparency = 1
		cell.BorderSizePixel = 0
		cell.Size = UDim2.fromOffset(cellW, TICKER_H)
		cell.Position = UDim2.fromOffset((i - 1) * cellW, 0)
		cell.Parent = strip

		-- The symbol is gold and tracked; the price is mono and quiet. Nothing
		-- here is green or red: an opening price with no previous close has no
		-- direction, and those two colours are information (DESIGN_SYSTEM §2).
		local id = label(cell, FACE.NUM, size, UI.ACCENT, track(tostring(a.id)))
		id.Size = UDim2.fromOffset(math.floor(cellW * 0.44), TICKER_H)
		id.Position = UDim2.fromOffset(0, 0)

		local px = label(cell, FACE.NUM, size, UI.DIM, ("%.2f"):format(tonumber(a.startPrice) or 0))
		px.Size = UDim2.fromOffset(math.floor(cellW * 0.48), TICKER_H)
		px.Position = UDim2.fromOffset(math.floor(cellW * 0.44), 0)
	end
end

-- ── layout ─────────────────────────────────────────────────────────
--[[
	Place everything for a given logical canvas.

	Called once at build and again whenever the viewport changes, which covers
	a window resize, a rotation, and the one that actually bites: the camera
	reporting a placeholder viewport for the first frame or two of a session.
]]
local currentNarrow: boolean? = nil

local function relayout(canvasW: number, _canvasH: number)
	local narrow = canvasW < NARROW_AT
	local key = narrow and "narrow" or "wide"
	local M = narrow and 28 or 80

	eyebrow.TextSize = TYPE.EYEBROW[key]
	wordmark.TextSize = TYPE.WORDMARK[key]
	tagline.TextSize = TYPE.TAGLINE[key]
	statusLbl.TextSize = TYPE.STATUS[key]
	pctLbl.TextSize = TYPE.PCT[key]
	tipLbl.TextSize = TYPE.TIP[key]
	monogram.TextSize = TYPE.MONOGRAM[key]

	-- the ticker, along the bottom edge
	tickerBand.Size = UDim2.new(1, 0, 0, TICKER_H)
	tickerBand.Position = UDim2.new(0, 0, 1, 0)

	-- the footer, sitting directly above the ticker
	footer.Size = UDim2.new(1, -2 * M, 0, 84)
	footer.Position = UDim2.new(0, M, 1, -(TICKER_H + 38))

	statusLbl.Size = UDim2.new(1, -96, 0, 16)
	statusLbl.Position = UDim2.fromOffset(0, 0)
	pctLbl.Size = UDim2.fromOffset(90, 16)
	pctLbl.Position = UDim2.new(1, -90, 0, 0)

	barTrack.Size = UDim2.new(1, 0, 0, 3)
	barTrack.Position = UDim2.fromOffset(0, 26)

	tipLbl.Size = UDim2.new(1, 0, 0, 20)
	tipLbl.Position = UDim2.fromOffset(0, 48)

	-- the hero block, measured from its own type so a font-size change here
	-- does not silently overlap the rule and the tagline
	local wordmarkH = math.floor(TYPE.WORDMARK[key] * 1.24)
	local ruleY = 26 + wordmarkH + 16
	local taglineY = ruleY + 4 + 16
	local heroH = taglineY + 18

	eyebrow.Size = UDim2.new(1, 0, 0, 16)
	eyebrow.Position = UDim2.fromOffset(0, 0)
	wordmark.Size = UDim2.new(1, 0, 0, wordmarkH)
	wordmark.Position = UDim2.fromOffset(0, 26)
	rule.Size = UDim2.fromOffset(narrow and 96 or 150, 4)
	rule.Position = UDim2.new(narrow and 0.5 or 0, 0, 0, ruleY)
	rule.AnchorPoint = Vector2.new(narrow and 0.5 or 0, 0)
	tagline.Size = UDim2.new(1, 0, 0, 18)
	tagline.Position = UDim2.fromOffset(0, taglineY)

	local align = narrow and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left
	eyebrow.TextXAlignment = align
	wordmark.TextXAlignment = align
	tagline.TextXAlignment = align

	if narrow then
		-- Stacked and centred: the mark goes above the wordmark, because a
		-- left rag inside a 28px margin on a phone reads as a mistake rather
		-- than as a decision.
		local markSize = 108
		markHolder.Size = UDim2.fromOffset(markSize, markSize)
		markHolder.Position = UDim2.new(0.5, 0, 0.5, -(heroH / 2) - 34 - (markSize / 2))

		hero.Size = UDim2.new(1, -2 * M, 0, heroH)
		hero.Position = UDim2.new(0, M, 0.5, -(heroH / 2))
	else
		local markSize = 200
		markHolder.Size = UDim2.fromOffset(markSize, markSize)
		markHolder.Position = UDim2.new(1, -(M + markSize / 2), 0.5, -56)

		-- The hero stops short of the mark rather than running under it.
		hero.Size = UDim2.new(0, math.max(360, canvasW - (2 * M) - 260), 0, heroH)
		hero.Position = UDim2.new(0, M, 0.5, -(heroH / 2) - 40)
	end

	-- Rebuilding the ticker means destroying and recreating every cell, so it
	-- only happens when the layout mode actually flips, not on every resize
	-- frame of a window drag.
	if currentNarrow ~= narrow then
		currentNarrow = narrow
		buildTicker(canvasW, narrow)
	end
end

--[[
	Resize the logical canvas to the real viewport.

	`root` is sized in OFFSETS to viewport/scale and then scaled back up by the
	same factor, so it lands exactly on the screen edges while everything inside
	it is authored in logical pixels. A scale-sized root plus a UIScale does not
	work: the scale would multiply the screen, not the contents.
]]
local function applyCanvas()
	local cam = Workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	-- The camera can report a degenerate viewport for the first frame or two.
	if vp.X < 64 or vp.Y < 64 then
		vp = Vector2.new(1280, 720)
	end

	local scale = math.clamp(vp.Y / CANVAS_H, SCALE_MIN, SCALE_MAX)
	local w = math.floor(vp.X / scale)
	local h = math.floor(vp.Y / scale)

	uiScale.Scale = scale
	root.Size = UDim2.fromOffset(w, h)
	relayout(w, h)
end

applyCanvas()

do
	local function watch(cam: Camera?)
		if cam then
			cam:GetPropertyChangedSignal("ViewportSize"):Connect(applyCanvas)
		end
	end
	watch(Workspace.CurrentCamera)
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		watch(Workspace.CurrentCamera)
		applyCanvas()
	end)
end

-- ── tips ───────────────────────────────────────────────────────────
local finished = false

if #TIPS > 0 then
	task.spawn(function()
		-- shuffled so two joins in a row do not read the same
		local order = {}
		for i = 1, #TIPS do order[i] = i end
		local rng = Random.new(os.clock() * 1000)
		for i = #order, 2, -1 do
			local j = rng:NextInteger(1, i)
			order[i], order[j] = order[j], order[i]
		end

		local idx = 0
		while not finished do
			idx += 1
			local tip = TIPS[order[((idx - 1) % #order) + 1]]
			if tipLbl.Parent then
				tipLbl.Text = tip
				tipLbl.TextTransparency = 1
				TweenService:Create(tipLbl, TweenInfo.new(0.35), { TextTransparency = 0 }):Play()
			end
			local waited = 0
			while waited < TIP_INTERVAL and not finished do
				waited += task.wait(0.1)
			end
			if finished then break end
			if tipLbl.Parent then
				TweenService:Create(tipLbl, TweenInfo.new(0.25), { TextTransparency = 1 }):Play()
				task.wait(0.25)
			end
		end
	end)
end

-- ── ticker motion ──────────────────────────────────────────────────
local scrolled = 0
local tickerConn = RunService.RenderStepped:Connect(function(dt)
	if blockWidth <= 0 then return end
	scrolled = (scrolled + TICKER_PX_PER_SEC * dt) % blockWidth
	strip.Position = UDim2.fromOffset(-math.floor(scrolled), 0)
end)

-- ── the real preload ───────────────────────────────────────────────
local total, done = 0, 0
local preloadDone, preloadFailed = false, false
local phase = "wait" -- wait → scan → preload → ready

local function hasContent(d: Instance): boolean
	if d:IsA("MeshPart") then
		return d.MeshId ~= "" or d.TextureID ~= ""
	elseif d:IsA("SpecialMesh") then
		return d.MeshId ~= ""
	elseif d:IsA("Decal") then -- also covers Texture
		return d.Texture ~= ""
	elseif d:IsA("SurfaceAppearance") then
		return true
	elseif d:IsA("Sound") then
		return d.SoundId ~= ""
	elseif d:IsA("ImageLabel") then
		return d.Image ~= ""
	elseif d:IsA("ImageButton") then
		return d.Image ~= ""
	elseif d:IsA("Animation") then
		return d.AnimationId ~= ""
	elseif d:IsA("ParticleEmitter") then
		return d.Texture ~= ""
	elseif d:IsA("Beam") then
		return d.Texture ~= ""
	elseif d:IsA("Trail") then
		return d.Texture ~= ""
	elseif d:IsA("Sky") then
		return true
	end
	return false
end

local function gather(): { Instance }
	local out: { Instance } = {}
	local scanned = 0
	local roots: { Instance } = { Workspace, Lighting, ReplicatedStorage, StarterGui, SoundService }
	for _, r in ipairs(roots) do
		local ok, kids = pcall(function()
			return r:GetDescendants()
		end)
		if ok and kids then
			for _, d in ipairs(kids) do
				scanned += 1
				if scanned > SCAN_BUDGET then return out end
				local fine, wanted = pcall(hasContent, d)
				if fine and wanted then
					table.insert(out, d)
					if #out >= MAX_PRELOAD then return out end
				end
			end
		end
	end
	return out
end

task.spawn(function()
	-- Wait for the initial replication to land, or there is nothing to scan.
	local started = os.clock()
	while not game:IsLoaded() and (os.clock() - started) < LOADED_TIMEOUT do
		task.wait(0.1)
	end

	phase = "scan"
	local items = gather()
	total = #items
	if total == 0 then
		-- Nothing to preload is a legitimate answer. Say READY; do not invent
		-- work so the bar has something to do.
		preloadDone = true
		phase = "ready"
		return
	end

	phase = "preload"
	local ok = pcall(function()
		ContentProvider:PreloadAsync(items, function(_contentId: string, _status: Enum.AssetFetchStatus)
			done += 1
		end)
	end)
	if not ok then
		preloadFailed = true
	end
	preloadDone = true
	phase = "ready"
end)

-- ── finish ─────────────────────────────────────────────────────────
local function finish()
	if finished then return end
	finished = true
	if tickerConn then tickerConn:Disconnect() end

	-- Fade every visible thing, then take the screen away. Nothing eases in the
	-- world; everything eases on screens (DESIGN_SYSTEM §5).
	local info = TweenInfo.new(FADE_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local function fade(inst: Instance)
		if inst:IsA("TextLabel") or inst:IsA("TextButton") then
			TweenService:Create(inst, info, { TextTransparency = 1, BackgroundTransparency = 1 }):Play()
		elseif inst:IsA("ImageLabel") then
			TweenService:Create(inst, info, { ImageTransparency = 1, BackgroundTransparency = 1 }):Play()
		elseif inst:IsA("UIStroke") then
			TweenService:Create(inst, info, { Transparency = 1 }):Play()
		elseif inst:IsA("GuiObject") then
			TweenService:Create(inst, info, { BackgroundTransparency = 1 }):Play()
		end
	end
	for _, d in ipairs(gui:GetDescendants()) do
		pcall(fade, d)
	end
	task.delay(FADE_TIME + 0.1, function()
		if gui and gui.Parent then gui:Destroy() end
	end)
end

-- The watchdog. Whatever else happens, this screen is gone by HARD_TIMEOUT.
task.delay(HARD_TIMEOUT, function()
	if not finished then
		warn("[LoadingScreen] hard timeout — proceeding without a completed preload")
		finish()
	end
end)

-- ── drive ──────────────────────────────────────────────────────────
do
	local startedAt = os.clock()
	local preloadStartedAt: number? = nil

	while not finished do
		local elapsed = os.clock() - startedAt

		if phase == "preload" and not preloadStartedAt then
			preloadStartedAt = os.clock()
		end

		local progress = 0
		if total > 0 then
			progress = math.clamp(done / total, 0, 1)
		elseif preloadDone then
			progress = 1
		end

		fill.Size = UDim2.fromScale(progress, 1)
		pctLbl.Text = ("%d%%"):format(math.floor(progress * 100))

		if phase == "wait" then
			statusLbl.Text = track("WAITING FOR SERVER")
		elseif phase == "scan" then
			statusLbl.Text = track("SCANNING ASSETS")
		elseif phase == "preload" then
			statusLbl.Text = track(("PRELOADING %d / %d"):format(done, total))
		elseif preloadFailed then
			statusLbl.Text = track("PRELOAD INCOMPLETE")
		elseif total == 0 then
			statusLbl.Text = track("READY")
		else
			statusLbl.Text = track(("READY  %d / %d"):format(done, total))
		end

		-- Give up on a stalled preload rather than hold the player hostage.
		if preloadStartedAt and (os.clock() - preloadStartedAt) > PRELOAD_TIMEOUT and not preloadDone then
			warn("[LoadingScreen] preload timed out at " .. tostring(done) .. "/" .. tostring(total))
			break
		end

		if preloadDone and elapsed >= MIN_TIME then
			break
		end

		task.wait(0.06)
	end
end

finish()
-- TELEPORT SPEED (2026-10-14): how long this screen held the player
print(("[LoadingScreen] done in %.2f s%s (%d/%d preloaded)")
	:format(os.clock() - bootClock, if arrivedByTeleport then " after a teleport" else "", done, total))
