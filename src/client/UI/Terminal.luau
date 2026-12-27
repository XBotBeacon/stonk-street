--!strict
--[[
	Terminal — the trading screen, built to reference/frames/05_TRADING_GUI_MASTER.png.

	This module owns pixels and nothing else. It does not talk to remotes, it does
	not know what a RemoteEvent is, and it never computes money. The client script
	hands it a view of the world and it draws that view; when the player presses
	something it calls back. That split exists because the terminal is the screen
	most likely to be redesigned, and a redesign should not be able to break
	order submission.

	Layout grammar is fixed by docs/DESIGN_SYSTEM.md §4 and is not negotiable:
	state top-left, the chart is always the largest element, the asset rail and
	order entry sit right, positions run along the bottom under everything they
	describe. No drop shadows.

	Three things in here are load-bearing and were learned the hard way:

	  * Redraw is throttled to REDRAW_HZ inside render(), not by the caller.
	    Per-frame chart redraws are pure waste (§5) and the rule stops being
	    followed the moment it is somebody else's job to follow it.
	  * Every row's hit button is created LAST with a high ZIndex. Built first it
	    sits under the labels and only the top row is clickable.
	  * Controls track their own enabled flag. Theme.setEnabled greys a button out
	    but a greyed button still reports clicks, so every handler asks the flag
	    before it does anything.

	The stake stepper is clamped to the shared bank here (ISSUES.md). That is a
	UI affordance and nothing more — the server still validates every order, and
	must, because this file runs on the player's machine.

	── THE VISUAL OVERHAUL ────────────────────────────────────────────
	The verdict on the old skin was that it was grey, and it was: DIM was doing
	the work of INK everywhere and the ground was a neutral near-black. Four
	things changed, all of them structural rather than cosmetic.

	  1. WHITE IS THE DEFAULT. Grey text survives in exactly three places, all of
	     them chart furniture that must sit *behind* the data: the price axis,
	     the time axis and the RANGE caption. Everything else is white.

	  2. GOLD DRAWS THE BOXES. In frame 05 the ticker symbols, the stake amount
	     and LAST TRADE all live inside gold rectangles, and the focused asset
	     has a gold FILL behind it. Those are Theme.goldBox now, not hand-rolled
	     strokes, so they cannot drift apart.

	  3. THE TEN-ASSET RAIL SCROLLS, WITH THE FOCUSED ASSET PINNED.
	     Frame 05 shows five rows. Ten rows at a height you can actually read
	     would need about 340px of rail, which comes straight out of the chart —
	     and the chart is what the game is about (§4). So: the asset you are
	     trading is pinned at the top of the rail as a gold-filled card that can
	     never scroll away (it is the thing LONG and SHORT act on, so it must
	     always be on screen), and the full ten scroll underneath it about five
	     at a time at the same row height frame 05 uses. Nothing is cramped and
	     nothing you need is ever off-screen.

	  4. THE BOTTOM QUARTER IS LEGIBLE. Row height went 26 → 38, the caption row
	     went 13px of grey to a white monospace header at 30px, there is a real
	     OPEN / CLOSED tab bar, and when you hold nothing the table says what
	     will appear there instead of showing four empty lines of nothing.

	Everything below is laid out from a single scale factor derived from the
	shell's measured height (`_relayout`), because a fixed 38px row is generous
	at 1080p and unreadable at 768p.

	── THE CHART UPGRADE ──────────────────────────────────────────────
	Benchmarked against reference/competitors/RSE2_terminal.png. Five things
	the chart now carries that it did not, and one rule that governs all of
	them.

	THE RULE: GREY BELONGS ON THE LABEL, NEVER ON THE VALUE. RSE2 writes
	`MKT CAP` small, grey and letter-spaced, then `$244B` white and large, and
	that single habit is why its density reads instead of smearing. The verdict
	on our last pass — "ours is just more grayscale" — was earned by greying the
	numbers. So: every caption on this screen goes through `metaCell`/`ohlcCell`
	and comes out grey, letter-spaced and small; every value they carry is white
	or a direction colour. The only grey values left are the price axis and the
	time axis, which are furniture the candles must sit in front of.

	  1. A MOVING AVERAGE. `SMA 20` over the close series, drawn as a polyline
	     of rotated 2px strips, with a legend chip that carries its own period
	     control and dismiss button. The period pill IS the settings button —
	     a gear that opens nothing would be a lie. Blue, because blue is the
	     one colour on this screen that means nothing else: green, red and gold
	     are all spoken for (§2), and an indicator must not borrow a meaning.

	  2. AN OHLC STRIP above the plot, monospace, live, describing the candle
	     currently forming. `5S CHG` is labelled from Config.CANDLE_SECONDS so
	     it cannot go stale when the candle length is retuned again.

	  3. A METADATA ROW. Sector, market cap, window high/low, volume, beta and
	     tick size. Market cap is price × float and therefore moves; the high
	     and low are labelled with the window they cover (`150S H`) rather than
	     a `24H` we do not simulate.

	  4. VOLUME BARS, coloured by candle direction, replacing the old RANGE
	     strip. See `volumeOf` for exactly how honest that series is: the
	     server publishes no volume, so it is DERIVED from each candle's range
	     against the asset's own volatility. It is a display series and nothing
	     in the game reads it back.

	  5. A CANDLE COUNTDOWN under a live price badge on the axis. Nothing in
	     the view carries the candle phase, so it is recovered here by watching
	     the identity of the last history candle change — length alone would
	     stop working the moment the caller's ring buffer fills.

	PRICES RESPECT `tickSize`. `Format.price` picks its precision from a price
	band split at 1.00, which is right for DOGZ and wrong for AERO (tick 0.001,
	price ~6) — it renders 6.12 and loses the tick. `priceOf` below reads the
	asset's own tickSize instead. Format.luau is shared and not ours to edit.
]]

--[[
	── L1b, 2026-10-04: ANY WINDOW, ANY INTERFACE SCALE, A PHONE ─────────
	The terminal is now authored on a LOGICAL CANVAS (UI/TerminalLayout), the
	way the Menu is: a frame sized viewport / scale under a UIScale, so every
	pixel constant in this file is a logical pixel and the whole screen grows
	and shrinks as one. The old one-factor `_relayout` (s = shell height / 800,
	with text boxes floored at their design size) is gone; s is 1 now and
	`px()` survives only so the arithmetic below still reads the same.
	The player's INTERFACE SCALE setting multiplies the fit (setUserScale).

	Three layouts (TerminalLayout.canvas decides): WIDE is frame 05. COMPACT
	(a short canvas: a phone in landscape, or a big interface scale) drops the
	metadata row and puts POSITIONS behind a CHART | POSITIONS toggle on the
	chart's own header, because the docked band would eat the chart whole.
	NARROW (a thin or portrait canvas) stacks the chart over rail + order.

	Also in this pass: the ORDER PREVIEW (size, est. fill, fee and the
	LIQUIDATION PRICE, from shared/OrderMath — Trade.luau's own formulas, tested
	against a real Trade instance), sparklines in the asset rail, OPEN and
	SPREAD in the metadata row, a VOL legend chip beside SMA, each ticker in
	its Config `uiColor`, and the coffee runner's GETTING COFFEE lock.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
-- FLAKES (2026-10-22): snapped by the Studio probe while Studio is hidden (shared/TweenSnap)
local TweenSnap = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TweenSnap"))
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local GuiService = game:GetService("GuiService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local OrderMath = require(Shared:WaitForChild("OrderMath"))
local ShadyTape = require(Shared:WaitForChild("ShadyTape"))
local Theme = require(script.Parent.Theme)
local MarketStore = require(script.Parent.MarketStore)
local TerminalLayout = require(script.Parent:WaitForChild("TerminalLayout"))
local InputHints = require(script.Parent:WaitForChild("InputHints")) -- S4: touch / gamepad / notch
local Screen = require(script.Parent:WaitForChild("Screen")) -- PHONE: the shared compact rule + probe emulation
local HudZones = require(script.Parent:WaitForChild("HudZones")) -- MOBILE HUD (2026-10-14): Roblox's buttons
local HudQueue = require(script.Parent:WaitForChild("HudQueue")) -- ONE HUD (2026-10-15): the HUD steps aside while open
local TextService = game:GetService("TextService") -- 2026-10-11: _fitLiqLine measures the liquidation line

-- The order preview's liquidation caption, full and on a narrow panel
-- (2026-10-11; the owner found "LIQ. LONG" weird, and it wrapped on a phone)
local LIQ_CAP_FULL, LIQ_CAP_SHORT = "LIQUIDATES AT", "LIQ."

local Terminal = {}
Terminal.__index = Terminal

local G = Theme.GUTTER
local C = Theme.C

-- DESIGN_SYSTEM §5: 8–12 Hz. Below 6 feels laggy, above 12 is wasted work.
local REDRAW_HZ = 12

local CANDLES = Config.CHART_VISIBLE_CANDLES
local MAX_POS = Config.MAX_OPEN_POSITIONS
local N_ASSETS = #Config.ASSETS

-- Chart furniture, in pixels at scale 1. Config has no opinion on these because
-- nothing else in the game draws a chart.
-- TODO(config): CHART_AXIS_W — width of the price axis gutter
local AXIS_W = 76
-- TODO(config): CHART_TIME_H — height of the time axis strip
local TIME_H = 22
-- TODO(config): CHART_VOL_H — height of the per-candle volume strip
local VOL_H = 30
-- TODO(config): CHART_HEAD_H — height of the chart's own header row
local HEAD_H = 56
-- TODO(config): CHART_META_H — height of the sector / cap / high / low row
local META_H = 42
-- TODO(config): CHART_OHLC_H — height of the O H L C V readout strip
local OHLC_H = 24
-- TODO(config): CHART_PAD — fraction of the visible range added above & below
local CHART_PAD = 0.08

-- The moving average. RSE2 runs a 20 and lets you change it, so the period is
-- a ladder rather than a constant and the legend chip cycles it.
-- TODO(config): CHART_SMA_PERIODS
local SMA_PERIODS = { 10, 20, 50 }
local SMA_DEFAULT = 2 -- index into the ladder → 20
-- TODO(config): CHART_SMA_THICKNESS
local SMA_THICK = 2

-- The chart's own surface, a step darker than C.BG so it reads as a recessed
-- screen inside a navy panel (RSE2 does the same).
-- TODO(config): CHART_WELL
local CHART_WELL = Color3.fromRGB(6, 11, 22)

--[[
	The indicator blue.

	DESIGN_SYSTEM §2 fixes three meanings — green up, red down, gold money or
	focus — and an overlay that is none of those three must not borrow one of
	their colours. Blue is the only hue on this screen that is still mute, and
	RSE2 uses it for exactly this. Bright enough to clear the navy ground and
	the LINE gridlines, dimmer than INK so it reads as sitting behind the price.
]]
-- TODO(config): UI.INFO — an informational blue, for overlays that mean nothing
local INFO = Color3.fromRGB(96, 150, 232)

-- Volume scale. See `volumeOf`: the series is derived, and this is the only
-- number in it that was chosen by eye — it puts a typical candle in the high
-- hundreds, which is the order of magnitude a player expects to read.
-- TODO(config): CHART_VOLUME_UNIT
local VOL_UNIT = 420

-- Vertical geometry, in pixels at scale 1. `_relayout` multiplies all of these.
-- TODO(config): TERMINAL_HEADER_H
local TOP_H = 64
-- TODO(config): POSITIONS_* — the bottom band, sized so a glance works
local POS_WARN = 26
local POS_TAB  = 32
local POS_CAP  = 30
local POS_ROW  = 34
local POS_PAD  = 12
local POS_H = POS_PAD * 2 + POS_WARN + 6 + POS_TAB + 8 + POS_CAP + 4 + (MAX_POS * POS_ROW)

-- Asset rail geometry, in pixels at scale 1.
-- TODO(config): RAIL_* — the pinned focus card and the scrolling row height
local RAIL_FOCUS = 46
local RAIL_CAP   = 16
local RAIL_ROW   = 38
local RAIL_ROW_PHONE = 46 -- PHONE (2026-10-11): 37 real px, a hitPad makes 44
-- ONE HUD (2026-10-14): now TerminalLayout.PHONE_RAIL.row (44: 35 real px,
-- the hitPad still makes 44), so 2.5+ rows show; RAIL_ROW_PHONE is unused

-- (L1b) The reference height and the squeeze/stretch limits that used to live
-- here are the canvas's now: TerminalLayout.CANVAS_H / SCALE_MIN / SCALE_MAX.

-- Rail sparklines (L1b): how many closes each row draws, and how often the
-- lines are rebuilt. 24 closes of 3 s is the last 72 s — the same "last
-- minute" the phone's MARKET list draws.
-- TODO(config): RAIL_SPARK_POINTS / RAIL_SPARK_HZ
local SPARK_POINTS = 24
local SPARK_HZ = 2

-- How close to liquidation counts as "warn the player". A position is
-- liquidated at LIQUIDATION_THRESHOLD of its margin; this is the fraction of
-- that journey at which the warning starts shouting.
-- TODO(config): LIQ_WARN_FRACTION
local LIQ_WARN_FRACTION = 0.62

-- Trade splash timing, DESIGN_SYSTEM §5: 1.1s hold, 0.5s fade.
-- The halftone burst behind a PROFITABLE close. Andrew's upload (2026-09-27),
-- the same texture her previous game used behind its big reveals. Shown on
-- wins only: a loss does not get a celebration.
-- PRELIVE (2026-10-22): the id is Config.WIN_HALFTONE_IMAGE (ConfigLate2).
-- The old upload (104439319075808) belongs to her personal account, so it
-- drew blank in the group's places. "" = no halftone at all: the splash
-- shows its numbers alone and nothing looks missing.
local WIN_HALFTONE = typeof(Config.WIN_HALFTONE_IMAGE) == "string" and Config.WIN_HALFTONE_IMAGE or ""
local HAS_HALFTONE = WIN_HALFTONE ~= ""
local WIN_HALFTONE_T = 0.30 -- resting transparency while the splash holds
local WIN_HALFTONE_SPIN = 6 -- seconds per full turn while the splash is up
local SPLASH_HOLD = 1.1
local SPLASH_FADE = 0.5

-- How many finished trades the CLOSED tab remembers. Purely a display log.
-- TODO(config): CLOSED_LOG_LEN
local CLOSED_LOG_LEN = 12

-- Monospace column templates for the positions table. One format string per tab,
-- used by BOTH the caption row and the rows themselves, so the columns cannot
-- drift. This is why the caption row is monospace and not Oswald: a proportional
-- header over monospace data does not line up, and alignment beats type purity
-- in a table you are meant to read at a glance.
local POS_FMT  = "%-7s %-6s %-11s %-6s %-10s"
local DONE_FMT = "%-12s %-14s %-10s"
-- PHONE (2026-10-11): the same columns, cut to what a phone row can hold
local POS_FMT_PHONE  = "%-5s %-5s %s"
local DONE_FMT_PHONE = "%-9s %s"

-- ───────────────────────────────────────────────────────────────────
-- small builders
-- ───────────────────────────────────────────────────────────────────
local function lbl(parent: Instance, kind: string, size: UDim2, pos: UDim2, colour: Color3?, align: Enum.TextXAlignment?): TextLabel
	local t = Theme.text(parent, kind, "", colour)
	t.Size = size
	t.Position = pos
	t.TextXAlignment = align or Enum.TextXAlignment.Left
	return t
end

--[[
	Cap how large a scaled label may grow.

	Two jobs, both necessary. It stops TextScaled blowing a two-word caption up
	to 80px in a tall box, and — the important one — it is what keeps a short
	label on ONE line. `TextScaled` requires `TextWrapped`, and turning wrapping
	back off silently turns scaling off with it (see the trap note in Theme),
	so "DAY 1" is held on one line by holding its size down rather than by
	fighting the property. The engine only wraps text that is wider than its box.
]]
local function cap(t: TextLabel, maxPx: number): TextLabel
	Theme.maxSize(t, maxPx, 4)
	return t
end

local function box(parent: Instance, size: UDim2, pos: UDim2, colour: Color3, radius: number?): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3 = colour
	f.BorderSizePixel = 0
	f.Size = size
	f.Position = pos
	f.Parent = parent
	Theme.corner(f, radius or Theme.RADIUS)
	return f
end

-- A darker inset, for anything that reads as a field rather than a surface.
local function inset(parent: Instance, size: UDim2, pos: UDim2): Frame
	return box(parent, size, pos, C.BG, 8)
end

--[[
	Ticker ink. Config.ASSETS carries a colour per asset, but those colours were
	picked for props in the WORLD, not for type on a dark screen — OIL's is
	(70,70,76), which measured as effectively invisible inside a navy ticker box.
	So the asset colour is used as a TINT and lifted until it clears a luminance
	floor. Nothing is recoloured arbitrarily: the hue survives, the asset stays
	identifiable, and the label stays readable. Config is not ours to edit.
]]
-- The lift itself lives in MarketStore, with the rest of the per-asset truth,
-- and is computed once at load rather than in each of the files that letters a
-- ticker. `ink[i]` is Config.ASSETS[i].color, raised.
local INK = MarketStore.ink

-- ───────────────────────────────────────────────────────────────────
-- numbers: precision, units, and the derived volume series
-- ───────────────────────────────────────────────────────────────────
--[[
	How many decimals an asset's price is quoted to.

	Straight out of its `tickSize`: 0.01 → 2, 0.001 → 3, 0.0001 → 4. This is the
	only correct source. `Format.price` splits on the price BAND instead (four
	decimals under 1.00, two over), which gets DOGZ right by luck and AERO wrong
	by construction — AERO ticks in thousandths at about $6, so the band rule
	rounds its tick away entirely. Format.luau is shared and not ours to edit,
	so the fix lives here.
]]
local function decimalsFor(a: any): number
	local tick = tonumber(a and a.tickSize) or 0
	if tick <= 0 then
		return 2
	end
	-- 0.0001 → 4. The epsilon keeps log10 float noise from rounding 2 up to 3.
	return math.clamp(math.ceil(-math.log(tick, 10) - 1e-9), 0, 6)
end

local DEC_FMT = { [0] = "%.0f", "%.1f", "%.2f", "%.3f", "%.4f", "%.5f", "%.6f" }

local function priceOf(a: any, p: number?): string
	if not p then return "—" end
	return (DEC_FMT[decimalsFor(a)] or "%.2f"):format(p)
end

-- What a fill costs before slippage, in basis points: the spread half of
-- Trade.luau's friction (OrderMath.friction at zero size). L1b.
local function spreadText(a: any): string
	return ("%.1f BP"):format(OrderMath.friction(Config, a, 0) * 10_000)
end

-- A plain count with a unit suffix — volume and share counts, never money.
local function units(n: number): string
	local a = math.abs(n)
	if a >= 1e9 then return ("%.2fB"):format(n / 1e9) end
	if a >= 1e6 then return ("%.2fM"):format(n / 1e6) end
	if a >= 10_000 then return ("%.0fK"):format(n / 1e3) end
	if a >= 1_000 then return ("%.1fK"):format(n / 1e3) end
	return ("%d"):format(n + 0.5)
end

--[[
	LETTER-SPACED CAPTIONS.

	RSE2's captions are tracked out — `S E C T O R` — which is what stops a
	small grey word from reading as a smudge next to a large white number.
	Roblox has no letter-spacing property, so the spacing is in the string.
	Only ever applied to a static caption; never to a value, because it would
	double the width of a number that has to stay in its column.
]]
local function spaced(s: string): string
	-- 2026-10-11: by code point, not gsub("(.)"), which splits a multi-byte
	-- character ("·", "×") into broken UTF-8. Same look: one space between.
	local out = {}
	for _, code in utf8.codes(s) do
		table.insert(out, utf8.char(code))
	end
	return table.concat(out, " ")
end

--[[
	THE VOLUME SERIES IS DERIVED. Read this before trusting a number off it.

	The server sends prices and nothing else; the client builds candles from
	that stream (TradingTerminal.client.luau), so there is no traded quantity
	anywhere in the game to draw. The previous pass drew a high-low RANGE strip
	and labelled it RANGE, which was honest but is not what a trader reads.

	So volume here is a function of what we do have: a candle's range measured
	against how much that asset was ever going to move in one candle
	(volatility × the global scale × √steps), times a deterministic wobble
	hashed off the close so it correlates with range without being a redrawn
	copy of it. It is stable for a finished candle, it is comparable between
	assets, and nothing in the game reads it back — it is pixels.

	The honest fix is a real volume series on the server; noted in NIGHT_LOG.
]]
local VOL_STEPS = math.sqrt(math.max((Config.MARKET_TICK_RATE or 6) * (Config.CANDLE_SECONDS or 5), 1))

local function volumeOf(a: any, c: any): number
	local mid = (c.h + c.l) * 0.5
	if mid <= 0 then return 0 end
	local rng = (c.h - c.l) / mid
	--[[
		VOL_GAIN is in here because the market was retuned to a quarter of its
		old amplitude on 2026-09-27 and this estimate is the only thing in the
		client that carries a volatility constant. Without it every candle's
		range shrank 4x against an unchanged expectation and the volume bars
		rendered a quarter height for the rest of time.

		Config.VOLATILITY_SCALE is kept in the expression only because it is
		part of the number this was originally calibrated against; it is dead
		everywhere else in the game. See the note at the end of Config.
	]]
	local volGain = tonumber((Config.MARKET or {}).VOL_GAIN) or 1
	local expect = (tonumber(a and a.volatility) or 0.003) * (Config.VOLATILITY_SCALE or 1) * VOL_STEPS * volGain
	local hash = (math.floor(math.abs(c.c) * 1e4) * 2654435761) % 997 / 997
	return math.max(1, math.floor(VOL_UNIT * (rng / math.max(expect, 1e-9)) * (0.72 + hash * 0.66)))
end

-- ───────────────────────────────────────────────────────────────────
-- asset metadata the simulation does not carry
-- ───────────────────────────────────────────────────────────────────
--[[
	RSE2's header row runs SECTOR · MKT CAP · 24H H · 24H L · VOL · EPS · P/E ·
	52D. We have volatility, beta, a tickSize and a blurb, which is enough for
	a sector and a float; EPS and a P/E would be pure fabrication on assets that
	have no earnings modelled at all, so they are not shown. Market cap IS
	shown because it is price × float and therefore moves with the market, which
	is the point of putting it on a live terminal.
]]
-- TODO(config): ASSETS[].sector
local SECTOR = {
	BTC = "CRYPTO", GOLD = "METALS", OIL = "ENERGY", BNN = "CONSUMER",
	STONK = "INDUSTRIAL", AERO = "TECHNOLOGY", DOGZ = "CRYPTO",
	MOON = "MATERIALS", VOLT = "AUTOMOTIVE", BRIK = "REAL ESTATE",
}

-- TODO(config): ASSETS[].float — shares/coins outstanding, for market cap
local FLOAT = {
	BTC = 2.40e8, GOLD = 5.60e8, OIL = 3.10e8, BNN = 9.00e7,
	STONK = 1.20e8, AERO = 4.00e7, DOGZ = 8.80e9,
	MOON = 2.60e8, VOLT = 6.20e8, BRIK = 4.40e7,
}

-- Positions arrive carrying a ticker string, and an entry price has to be
-- printed at that asset's precision like every other price on the screen.
local ASSET_BY_ID: { [string]: any } = {}
for _, a in ipairs(Config.ASSETS) do
	ASSET_BY_ID[a.id] = a
end

-- How many seconds of the day the chart window covers. Both the time axis and
-- the high/low captions are labelled from this, so retuning either constant
-- relabels the screen instead of quietly lying on it.
local WINDOW_SECONDS = CANDLES * Config.CANDLE_SECONDS

-- "5M HIGH" for the whole-day window, "150S HIGH" for a short one.
local function windowCap(word: string): string
	if WINDOW_SECONDS >= 120 and WINDOW_SECONDS % 60 == 0 then
		return ("%dM %s"):format(WINDOW_SECONDS // 60, word)
	end
	return ("%dS %s"):format(WINDOW_SECONDS, word)
end

-- ───────────────────────────────────────────────────────────────────
-- construction
-- ───────────────────────────────────────────────────────────────────
--[[
	The live terminal, for probes and for anything that needs to drive it
	without holding a reference. Mirrors Phone.get(); a module-level `current`
	is the only way a Studio probe can reach an instance that otherwise lives
	inside TradingTerminal.client's closure.
]]
local current: any = nil

--[[
	PHONE (2026-10-11): the thumbstick and the jump button sat over the order
	column (jump is bottom-right, where SHORT is). The terminal is modal, you
	trade seated, so they go while it is open and come back as they were.
	MOBILE HUD (2026-10-14): moved here from TradingTerminal.client's setOpen
	so EVERY way the desk terminal opens hides them (a probe or a dev button
	calling setVisible directly used to leave them on), with one owner of
	GuiService.TouchControlsEnabled. Desktop has no touch controls to hide.
]]
local touchControlsWere: boolean? = nil
local function setTouchControls(open: boolean)
	pcall(function()
		if open then
			if touchControlsWere == nil then
				touchControlsWere = GuiService.TouchControlsEnabled
			end
			GuiService.TouchControlsEnabled = false
		elseif touchControlsWere ~= nil then
			GuiService.TouchControlsEnabled = touchControlsWere
			touchControlsWere = nil
		end
	end)
end
function Terminal.get(): any
	return current
end

-- `opts.demo`: a second, private terminal (the first-run tutorial drives one
-- with a fake feed). It is not registered as Terminal.get(), so probes still
-- reach the real desk terminal.
function Terminal.new(parent: Instance, opts: any?)
	local self = setmetatable({}, Terminal)
	local demo = typeof(opts) == "table" and opts.demo == true

	self.cb = {} :: { [string]: any }
	self.gui = parent
	self.selected = 1
	self.stakeIdx = 1
	self.levIdx = 1
	self.lastTrade = 0
	self.visible = false
	self.enabled = {} :: { [Instance]: boolean }
	self.tab = "open"
	self.closedLog = {} :: { any }
	self._accum = 0
	self._lastDraw = 0
	self._errUntil = 0
	self._splashToken = 0
	self._warnPulse = 0
	self._scale = 1

	-- indicator state: which SMA period, and whether the line is drawn at all
	self.smaIdx = SMA_DEFAULT
	self.smaOn = true
	-- candle phase, recovered from the data rather than told to us — see
	-- _candlePhase. One clock for the whole board, because the caller rolls
	-- every asset's candle in the same frame.
	self._candleAt = os.clock()
	self._candleRef = {} :: { [number]: any }

	-- scrim ---------------------------------------------------------
	-- The overlay is always semi-transparent: you must still see the floor
	-- through it (DESIGN_SYSTEM §1).
	local scrim = Theme.scrim(parent, 0.34)
	scrim.Visible = false
	self.scrim = scrim
	--[[
		REAL DEVICE (2026-10-21), her ask: tapping OUTSIDE the panel (on the
		dim) closes it, like CLOSE, on touch and on desktop. One clear button
		under the canvas, as big as the bleed (Screen.fullBleed), so the notch
		strips close it too; the shell sinks its own taps (Active, below), so
		only the dim does this. Not on the tutorial's demo terminal.
	]]
	if not demo then
		local out = Instance.new("TextButton")
		out.Name = "TapOutside"
		out.Text = ""
		out.AutoButtonColor = false
		out.BackgroundTransparency = 1
		out.BorderSizePixel = 0
		out.Selectable = false
		out.Position = UDim2.fromOffset(-4000, -4000)
		out.Size = UDim2.new(1, 8000, 1, 8000)
		out.ZIndex = -50
		out.Parent = scrim
		out.Activated:Connect(function()
			if not self.visible then return end
			local fn = self.cb.onDismiss
			if fn then fn() end
		end)
		self.tapOutside = out
	end

	-- THE LOGICAL CANVAS (L1b). Sized in _applyCanvas to viewport / scale,
	-- with this UIScale putting it back on the screen edges. Everything below
	-- it is in logical pixels.
	local canvas = Theme.group(scrim, "Canvas")
	local canvasScale = Instance.new("UIScale")
	canvasScale.Scale = 1
	canvasScale.Parent = canvas
	self.canvas = canvas
	self.canvasScale = canvasScale
	self.userScale = 1
	self.mode = "wide"
	self.posView = false -- compact/narrow: the POSITIONS toggle is on
	self.awayUntil = 0

	-- Placed by _applyCanvas (margins, clear of Roblox's topbar).
	local shell = box(canvas, UDim2.fromScale(0.92, 0.92), UDim2.fromScale(0.04, 0.04), C.BG, 14)
	shell.ZIndex = 2
	shell.Active = true -- REAL DEVICE (2026-10-21): a tap on the panel is not a tap outside it
	Theme.stroke(shell, C.EDGE, 1.5)
	Theme.padding(shell, G)
	self.shell = shell

	self:_buildHeader(shell)

	local body = Theme.group(shell, "Body")
	body.Position = UDim2.fromOffset(0, TOP_H + G)
	self.body = body

	self:_buildChart(body)
	self:_buildRight(body)
	self:_buildPositions(shell)
	self:_buildPosToggle(shell)
	self:_buildAway(shell)
	self:_buildSplash()

	-- The canvas follows the window. One place decides every logical height,
	-- and the canvas scale turns them into real pixels.
	self._conns = {} :: { RBXScriptConnection }
	local camConn: RBXScriptConnection? = nil
	local function watchCamera()
		if camConn then camConn:Disconnect() end
		local cam = Workspace.CurrentCamera
		if cam then
			camConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
				self:_applyCanvas()
			end)
			table.insert(self._conns, camConn :: RBXScriptConnection)
		end
	end
	watchCamera()
	table.insert(self._conns, Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		watchCamera()
		self:_applyCanvas()
	end))
	self:_applyCanvas()
	-- S4: a notch appearing (rotation) re-fits like a window resize; PHONE:
	-- so does a probe's BS_EmulateViewport (Screen) and the input flipping
	for _, cn in ipairs(Screen.onChanged(parent, function()
		self:_applyCanvas()
	end)) do
		table.insert(self._conns, cn)
	end

	self:_buildShadySkin()
	self:_buildBugs()
	if not demo then current = self end
	-- own Heartbeat: `render` is throttled to REDRAW_HZ and an insect updated
	-- eight times a second reads as a stuttering rectangle
	self._bugConn = RunService.Heartbeat:Connect(function(dt)
		self:_stepBugs(dt)
	end)

	return self
end

-- ═══════════════════════════════════════════════════════════════════
-- THE UNLISTED SKIN
--
-- Selecting a shady ticker repaints the WHOLE terminal, not just its row.
-- The owner's note, 2026-09-27: "make the UI have a different background
-- color overall only in the suspicious ones."
--
-- Collected by walking the shell ONCE after everything is built and taking
-- every frame already painted C.BG or C.PANEL — the background family. That
-- is deliberately not a list of named panels: this file builds dozens of
-- insets and badges out of the same two colours, a hand-written list would
-- miss half of them, and it would rot the moment somebody adds a panel.
-- ═══════════════════════════════════════════════════════════════════

local SHADY_BG    = Color3.fromRGB(10, 14, 10)   -- what C.BG becomes
local SHADY_PANEL = Color3.fromRGB(19, 26, 17)   -- what C.PANEL becomes
local SHADY_TINT  = Color3.fromRGB(150, 196, 120)

function Terminal:_buildShadySkin()
	self.skin = {}
	local function near(a: Color3, b: Color3): boolean
		return math.abs(a.R - b.R) < 0.004 and math.abs(a.G - b.G) < 0.004
			and math.abs(a.B - b.B) < 0.004
	end
	for _, d in ipairs(self.shell:GetDescendants()) do
		if d:IsA("Frame") and d.BackgroundTransparency < 0.5 then
			if near(d.BackgroundColor3, C.BG) then
				table.insert(self.skin, { f = d, base = C.BG, shady = SHADY_BG })
			elseif near(d.BackgroundColor3, C.PANEL) then
				table.insert(self.skin, { f = d, base = C.PANEL, shady = SHADY_PANEL })
			elseif near(d.BackgroundColor3, CHART_WELL) then
				-- the chart well is its own colour, a step darker than C.BG.
				-- Without this the terminal goes green around a navy chart,
				-- which reads as a rendering bug rather than as a mood.
				table.insert(self.skin, { f = d, base = CHART_WELL, shady = Color3.fromRGB(6, 10, 6) })
			end
		end
	end
	-- the shell itself is the biggest surface and is not a descendant of itself
	table.insert(self.skin, { f = self.shell, base = C.BG, shady = SHADY_BG })
	self._skinOn = false
end

--[[
	Apply or lift the skin. Cheap on the frames that have not changed: the
	whole thing is skipped unless the mode actually flipped, so this costs one
	boolean compare on every render but a repaint only on the click that
	selected a shady ticker.
]]
function Terminal:_setShadySkin(on: boolean)
	if on == self._skinOn then return end
	self._skinOn = on
	for _, e in ipairs(self.skin or {}) do
		if e.f.Parent then
			e.f.BackgroundColor3 = on and e.shady or e.base
		end
	end
	-- the pinned focus card is gold, and gold is the house colour
	if self.focusCard then
		self.focusCard.BackgroundColor3 = on and SHADY_TINT or C.ACCENT
	end
end

-- ═══════════════════════════════════════════════════════════════════
-- THE BUGS
--
-- While an unlisted ticker is open there are insects on the screen. Not a
-- swarm and never explained; they wander, they do not react to the cursor,
-- and they are gone the moment you select something honest again.
--
-- Pooled and capped like every other particle system in this project: the
-- frames are built once and parked, so opening and closing the unlisted
-- section a hundred times allocates nothing.
-- ═══════════════════════════════════════════════════════════════════

local BUG_COUNT = 9

function Terminal:_buildBugs()
	self.bugs = {}
	for i = 1, BUG_COUNT do
		-- a holder so the whole insect rotates to face where it is going
		local holder = Instance.new("Frame")
		holder.Name = "Bug"
		holder.BackgroundTransparency = 1
		holder.Size = UDim2.fromOffset(9, 6)
		holder.AnchorPoint = Vector2.new(0.5, 0.5)
		holder.ZIndex = 60
		holder.Visible = false
		holder.Parent = self.shell

		local body = Instance.new("Frame")
		body.Size = UDim2.fromOffset(6, 5)
		body.Position = UDim2.fromOffset(0, 0)
		body.BackgroundColor3 = Color3.fromRGB(22, 20, 16)
		body.BorderSizePixel = 0
		body.ZIndex = 61
		body.Parent = holder
		Theme.corner(body, 3)

		local head = Instance.new("Frame")
		head.Size = UDim2.fromOffset(3, 3)
		head.Position = UDim2.fromOffset(6, 1)
		head.BackgroundColor3 = Color3.fromRGB(14, 13, 10)
		head.BorderSizePixel = 0
		head.ZIndex = 61
		head.Parent = holder
		Theme.corner(head, 2)

		self.bugs[i] = {
			f = holder,
			x = math.random() * 1200, y = math.random() * 700,
			dir = math.random() * 6.283,
			speed = 26 + math.random() * 34,
			turn = 0,
			pause = 0,
		}
	end
end

--[[
	Step the bugs. dt-driven and run from its own Heartbeat rather than from
	`render`, which is throttled to REDRAW_HZ — an insect updated eight times a
	second reads as a stuttering rectangle rather than as something alive.
]]
function Terminal:_stepBugs(dt: number)
	local on = self.visible and self._skinOn
	-- logical, because the bugs are positioned in the canvas's own pixels
	local size = self.shell.AbsoluteSize / math.max(self.canvasScale.Scale, 0.01)
	for _, b in ipairs(self.bugs or {}) do
		if not on then
			if b.f.Visible then b.f.Visible = false end
			continue
		end
		if not b.f.Visible then
			-- re-enter from an edge rather than appearing mid-screen
			b.x, b.y = math.random() * size.X, math.random() * size.Y
			b.f.Visible = true
		end

		-- insects do not travel in straight lines and they stop for no reason
		b.pause -= dt
		if b.pause <= 0 then
			if math.random() < 0.012 then
				b.pause = 0.25 + math.random() * 0.9
			end
			b.turn += (math.random() - 0.5) * 9 * dt
			b.turn *= 0.90
			b.dir += b.turn
			b.x += math.cos(b.dir) * b.speed * dt
			b.y += math.sin(b.dir) * b.speed * dt
		end

		-- wrap, with a margin so they slide off rather than popping
		if b.x < -12 then b.x = size.X + 10 elseif b.x > size.X + 12 then b.x = -10 end
		if b.y < -12 then b.y = size.Y + 10 elseif b.y > size.Y + 12 then b.y = -10 end

		b.f.Position = UDim2.fromOffset(b.x, b.y)
		b.f.Rotation = math.deg(b.dir)
	end
end

-- ───────────────────────────────────────────────────────────────────
-- header — state lives top-left (§4)
-- ───────────────────────────────────────────────────────────────────
function Terminal:_buildHeader(shell: Instance)
	local hdr = box(shell, UDim2.new(1, 0, 0, TOP_H), UDim2.fromOffset(0, 0), C.PANEL)
	Theme.padding(hdr, 9)
	self.hdr = hdr

	-- DAY N in a gold box. It is the single most important piece of state on
	-- the screen and frame 05 puts its headers in gold, so it gets one.
	-- "DAY 1" is kept to one line by the size cap below, not by TextWrapped —
	-- turning wrapping off would turn scaling off with it.
	local dayBox = Theme.goldBox(hdr, false, 8)
	dayBox.Size = UDim2.new(0, 98, 1, 0)
	dayBox.Position = UDim2.fromOffset(0, 0)
	self.dayBox = dayBox
	self.hdrDay = cap(lbl(dayBox, "label", UDim2.fromScale(0.86, 0.58), UDim2.fromScale(0.07, 0.21), C.INK, Enum.TextXAlignment.Center), 26)

	-- Clock, monospace, in its own gold box: it changes every second and it is
	-- the reason you are hurrying.
	local clkBox = Theme.goldBox(hdr, false, 8)
	clkBox.Size = UDim2.new(0, 116, 1, 0)
	clkBox.Position = UDim2.fromOffset(106, 0)
	self.clkBox = clkBox
	self.hdrClock = cap(lbl(clkBox, "num", UDim2.fromScale(0.86, 0.56), UDim2.fromScale(0.07, 0.22), C.INK, Enum.TextXAlignment.Center), 26)

	self.hdrPhase = cap(lbl(hdr, "label", UDim2.new(0, 160, 0, 22), UDim2.fromOffset(232, 8), C.INK), 19)
	self.hdrPhaseSub = cap(lbl(hdr, "num", UDim2.new(0, 160, 0, 17), UDim2.fromOffset(232, 32), C.DIM), 14)
	self.hdrPhaseSub.Text = "SESSION"

	-- The message line. Deadpan, white when it is information and red when it
	-- is a refusal (§8).
	self.hdrMsg = cap(lbl(hdr, "label", UDim2.new(0.30, 0, 0, 24), UDim2.fromScale(0.36, 0.28), C.INK, Enum.TextXAlignment.Center), 20)

	local closeBtn = Theme.pill(hdr, "ghost", "E   CLOSE")
	closeBtn.Size = UDim2.fromOffset(104, 32)
	closeBtn.Position = UDim2.new(1, -104, 0.5, -16)
	closeBtn.TextColor3 = C.INK
	self.closeBtn = closeBtn
	closeBtn.MouseButton1Click:Connect(function()
		local fn = self.cb.onDismiss
		if fn then fn() end
	end)
	-- S4: "E   CLOSE" / "B   CLOSE" / "CLOSE", and 44 real px for a finger
	-- (32 logical is 24 px on a phone)
	InputHints.bindText(closeBtn, "TERMINAL_CLOSE", "CLOSE", true)
	InputHints.hitPad(closeBtn, function()
		local fn = self.cb.onDismiss
		if fn then fn() end
	end)

	self.hdrBankCap = cap(lbl(hdr, "label", UDim2.new(0, 196, 0, 17), UDim2.new(1, -318, 0, 5), C.INK, Enum.TextXAlignment.Right), 15)
	self.hdrBankCap.Text = "SHARED BANK"
	self.hdrBank = cap(lbl(hdr, "num", UDim2.new(0, 196, 0, 28), UDim2.new(1, -318, 0, 22), C.INK, Enum.TextXAlignment.Right), 28)

	self.hdrQuotaCap = cap(lbl(hdr, "label", UDim2.new(0, 150, 0, 17), UDim2.new(1, -478, 0, 5), C.INK, Enum.TextXAlignment.Right), 15)
	self.hdrQuotaCap.Text = "QUOTA"
	self.hdrQuota = cap(lbl(hdr, "num", UDim2.new(0, 150, 0, 28), UDim2.new(1, -478, 0, 22), C.DIM, Enum.TextXAlignment.Right), 24)
end

-- ───────────────────────────────────────────────────────────────────
-- chart furniture builders
-- ───────────────────────────────────────────────────────────────────
--[[
	A CAPTION / VALUE PAIR. This is the whole density trick, and the one rule
	that matters on this screen: the caption is small, grey and tracked out; the
	value is white, monospace and as large as its box allows. Never the other
	way round. Returns the value label — the caption never changes again.

	Positions are in SCALE inside the row, so a row only has to be resized once
	in `_relayout` and every cell in it follows.
]]
--[[
	`split` is the caption's share of the cell. A split of 0 means STACKED:
	caption on top, value underneath, both the full cell width. The metadata
	row uses that because side by side a tracked `M K T   C A P` had 40% of a
	seventh of the chart to live in, and TextScaled took it down to 7px —
	measured in the 2026-09-27 legibility pass.
]]
local function pairCell(parent: Instance, x: number, w: number, capText: string, split: number, capPx: number, valPx: number): TextLabel
	local cell = Theme.group(parent, "Cell")
	cell.Size = UDim2.fromScale(w, 1)
	cell.Position = UDim2.fromScale(x, 0)

	local stacked = split <= 0
	local ct = if stacked
		then lbl(cell, "label", UDim2.new(1, -6, 0.42, 0), UDim2.fromScale(0, 0.04), C.DIM)
		else lbl(cell, "label", UDim2.new(split, -3, 1, 0), UDim2.fromScale(0, 0), C.DIM)
	ct.Text = if stacked then capText else spaced(capText)
	cap(ct, capPx)

	local v = if stacked
		then lbl(cell, "num", UDim2.new(1, -6, 0.52, 0), UDim2.fromScale(0, 0.46), C.INK)
		else lbl(cell, "num", UDim2.new(1 - split, -4, 1, 0), UDim2.fromScale(split, 0), C.INK)
	cap(v, valPx)
	return v
end

-- The hairline between two cells. RSE2 separates its metadata with one; it is
-- what stops seven label/value pairs reading as one long sentence.
local function cellRule(parent: Instance, x: number)
	local r = Instance.new("Frame")
	r.Size = UDim2.new(0, 1, 0.56, 0)
	r.Position = UDim2.new(x, 0, 0.22, 0)
	r.BackgroundColor3 = C.LINE
	r.BorderSizePixel = 0
	r.Parent = parent
	return r
end

--[[
	Lay a row of cells out from a spec list and return the value labels, keyed
	by the spec's key. Widths are weights, not fractions — the list is
	normalised here so a cell can be added without re-deriving six numbers.
]]
local function buildRow(parent: Instance, specs: { any }, capPx: number, valPx: number, rules: boolean): { [string]: TextLabel }
	local total = 0
	for _, s in ipairs(specs) do
		total += s.w
	end

	local out: { [string]: TextLabel } = {}
	local x = 0
	for i, s in ipairs(specs) do
		local w = s.w / total
		if rules and i > 1 then
			cellRule(parent, x)
		end
		out[s.key] = pairCell(parent, x, w, s.cap, s.split, capPx, valPx)
		x += w
	end
	return out
end

-- ───────────────────────────────────────────────────────────────────
-- chart — always the largest element (§4)
-- ───────────────────────────────────────────────────────────────────
function Terminal:_buildChart(body: Instance)
	local chart = box(body, UDim2.new(0.66, -G / 2, 1, 0), UDim2.fromOffset(0, 0), C.PANEL)
	Theme.padding(chart, G)
	self.chart = chart

	-- The chart's own ticker badge, built from the same gold box as the rail so
	-- "what am I looking at" and "what am I trading" are visibly the same object.
	local idBox = Theme.goldBox(chart, true, 8)
	idBox.Size = UDim2.fromOffset(86, 32)
	idBox.Position = UDim2.fromOffset(0, 0)
	self.cIdBox = idBox
	self.cId = cap(lbl(idBox, "label", UDim2.fromScale(0.88, 0.62), UDim2.fromScale(0.06, 0.19), C.GOLD_INK, Enum.TextXAlignment.Center), 24)

	self.cName = cap(lbl(chart, "label", UDim2.fromOffset(300, 18), UDim2.fromOffset(96, 8), C.INK), 16)
	self.cPrice = cap(lbl(chart, "num", UDim2.new(0, 230, 0, 32), UDim2.new(1, -230, 0, 0), C.INK, Enum.TextXAlignment.Right), 34)
	self.cChg = cap(lbl(chart, "num", UDim2.new(0, 230, 0, 18), UDim2.new(1, -230, 0, 34), C.FLAT, Enum.TextXAlignment.Right), 19)

	-- ── metadata row (RSE2: SECTOR · MKT CAP · 24H H · 24H L · VOL …) ──
	-- Grey tracked captions, white values. The high and low are labelled with
	-- the window they actually cover, not a day we do not simulate.
	local meta = box(chart, UDim2.new(1, 0, 0, META_H), UDim2.fromOffset(0, HEAD_H), C.BG, 6)
	self.metaRow = meta
	local mp = Instance.new("UIPadding")
	mp.PaddingLeft = UDim.new(0, 10)
	mp.PaddingRight = UDim.new(0, 10)
	mp.Parent = meta

	--[[
		L1b (RSE2 gap 3, "metadata row is thin"): two more TRUE cells.
		OPEN is the price at the bell — the number every % on this screen is
		measured from, which nothing showed. SPREAD is what a fill costs you
		before slippage, in basis points, from the same friction formula
		Trade.luau charges (OrderMath.friction at zero size). EPS and P/E
		stay out: nothing here has earnings.
	]]
	self.meta = buildRow(meta, {
		{ key = "sector", cap = "SECTOR",  w = 1.35, split = 0 },
		{ key = "open",   cap = "OPEN",    w = 1.05, split = 0 },
		{ key = "mcap",   cap = "MKT CAP", w = 1.10, split = 0 },
		{ key = "hi",     cap = windowCap("HIGH"), w = 1.10, split = 0 },
		{ key = "lo",     cap = windowCap("LOW"), w = 1.10, split = 0 },
		{ key = "vol",    cap = "VOL",     w = 0.85, split = 0 },
		{ key = "beta",   cap = "BETA",    w = 0.80, split = 0 },
		{ key = "spread", cap = "SPREAD",  w = 0.90, split = 0 },
		{ key = "tick",   cap = "TICK",    w = 0.90, split = 0 },
	}, 14, 18, true)

	-- ── OHLC readout, monospace and live (RSE2 puts it over the plot) ──
	local ohlc = box(chart, UDim2.new(1, 0, 0, OHLC_H), UDim2.fromOffset(0, HEAD_H + META_H + 3), C.PANEL, 6)
	ohlc.BackgroundTransparency = 1
	self.ohlcRow = ohlc
	local op = Instance.new("UIPadding")
	op.PaddingLeft = UDim.new(0, 10)
	op.PaddingRight = UDim.new(0, 10)
	op.Parent = ohlc

	-- The change cell is labelled from Config.CANDLE_SECONDS, so retuning the
	-- candle relabels the strip instead of leaving "5S" lying on a 3s candle.
	self.ohlc = buildRow(ohlc, {
		{ key = "o",   cap = "O", w = 1.00, split = 0.16 },
		{ key = "h",   cap = "H", w = 1.00, split = 0.16 },
		{ key = "l",   cap = "L", w = 1.00, split = 0.16 },
		{ key = "c",   cap = "C", w = 1.00, split = 0.16 },
		{ key = "v",   cap = "V", w = 0.80, split = 0.20 },
		{ key = "chg", cap = ("%dS CHG"):format(Config.CANDLE_SECONDS), w = 2.30, split = 0.34 },
	}, 16, 18, false)

	--[[
		THE WELL. RSE2 draws its candles on a surface a step darker than the
		panels around it, and the owner asked for the same (playtest
		2026-09-27): every panel keeps the game's navy, the chart gets its own.
		It sits behind the plot, the volume strip, the time axis and the price
		gutter, so the whole chart reads as one recessed screen. Created before
		the plot so sibling order keeps it underneath.
	]]
	local well = Instance.new("Frame")
	well.Name = "Well"
	well.BackgroundColor3 = CHART_WELL
	well.BorderSizePixel = 0
	well.ZIndex = 0
	well.Parent = chart
	Theme.corner(well, 8)
	Theme.stroke(well, C.LINE)
	self.well = well

	local plot = Theme.group(chart, "Plot")
	plot.Position = UDim2.fromOffset(0, HEAD_H)
	self.plot = plot

	-- gridlines + price axis. Axis labels live inside the plot so they follow
	-- its geometry exactly instead of being positioned twice. These, the time
	-- axis and the RANGE caption are the only surviving uses of DIM: they are
	-- furniture and must read as *behind* the candles.
	self.axisLbl = {}
	self.gridLines = {}
	for i = 0, 4 do
		local g = Instance.new("Frame")
		g.Size = UDim2.new(1, 0, 0, 1)
		g.Position = UDim2.fromScale(0, i / 4)
		g.BackgroundColor3 = C.LINE
		g.BorderSizePixel = 0
		g.ZIndex = 1
		g.Parent = plot
		self.gridLines[i] = g

		local t = cap(lbl(plot, "num", UDim2.new(0, AXIS_W - 8, 0, 16), UDim2.new(1, 8, i / 4, -8), C.DIM), 15)
		self.axisLbl[i] = t
	end

	-- candles
	self.bodies, self.wicks = {}, {}
	for i = 1, CANDLES + 1 do
		local w = Instance.new("Frame")
		w.BorderSizePixel = 0
		w.BackgroundColor3 = C.UP
		w.ZIndex = 2
		w.Visible = false
		w.Parent = plot
		self.wicks[i] = w

		local b = Instance.new("Frame")
		b.BorderSizePixel = 0
		b.BackgroundColor3 = C.UP
		b.ZIndex = 3
		b.Visible = false
		b.Parent = plot
		self.bodies[i] = b
	end

	--[[
		THE MOVING AVERAGE.

		A polyline with no line primitive: each segment is a 2px Frame rotated
		to the angle between two points. That needs PIXELS, not scale — a
		rotation is applied about the frame's own centre and a scale-sized
		frame would shear as the plot resized — so `_renderSMA` reads
		plot.AbsoluteSize and converts. The pool is sized to the window, built
		once, and only ever has Position/Size/Rotation written.

		ZIndex 4: above the candle bodies (3), below the empty-state (5) and
		the splash (20). The average belongs in front of the candles or it is
		invisible against them, which is why RSE2 draws it on top too.
	]]
	self.smaSegs = {}
	for i = 1, CANDLES do
		local s = Instance.new("Frame")
		s.AnchorPoint = Vector2.new(0.5, 0.5)
		s.BorderSizePixel = 0
		s.BackgroundColor3 = INFO
		s.ZIndex = 4
		s.Visible = false
		s.Parent = plot
		self.smaSegs[i] = s
	end
	self._smaShown = 0

	-- ── the live price: a band across the plot and a badge on the axis ──
	local liveLine = Instance.new("Frame")
	liveLine.Size = UDim2.new(1, 0, 0, 1)
	liveLine.BackgroundColor3 = C.FLAT
	liveLine.BackgroundTransparency = 0.45
	liveLine.BorderSizePixel = 0
	liveLine.ZIndex = 4
	liveLine.Visible = false
	liveLine.Parent = plot
	self.liveLine = liveLine

	local badge = box(plot, UDim2.new(0, AXIS_W - 6, 0, 22), UDim2.new(1, 6, 0, 0), C.FLAT, 5)
	badge.AnchorPoint = Vector2.new(0, 0.5)
	badge.ZIndex = 6
	badge.Visible = false
	self.priceBadge = badge
	self.priceBadgeTxt = cap(lbl(badge, "num", UDim2.fromScale(0.9, 0.74), UDim2.fromScale(0.05, 0.13), C.BG, Enum.TextXAlignment.Center), 15)
	self.priceBadgeTxt.ZIndex = 7

	--[[
		THE CANDLE COUNTDOWN. RSE2 shows a small `3s` under the live price and
		it is the cheapest urgency on the screen — you can see the bar about to
		close without reading a word.

		Nothing in the view carries the candle phase, so it is recovered in
		`_candlePhase` by watching the identity of the last history candle. It
		is deliberately NOT derived from `#list`: the caller caps its history
		ring, so after the buffer fills the length stops changing and a
		length-based clock would freeze at whatever it last read.
	]]
	local cd = box(plot, UDim2.new(0, AXIS_W - 18, 0, 20), UDim2.new(1, 6, 0, 0), C.PANEL, 4)
	cd.AnchorPoint = Vector2.new(0, 0)
	cd.ZIndex = 6
	cd.Visible = false
	Theme.stroke(cd, C.EDGE)
	self.cdBadge = cd
	self.cdTxt = cap(lbl(cd, "num", UDim2.fromScale(0.88, 0.8), UDim2.fromScale(0.06, 0.1), C.INK, Enum.TextXAlignment.Center), 15)
	self.cdTxt.ZIndex = 7

	-- ── the indicator legend chip (RSE2: `SMA 20 ▲ 162.10` ⚙ ✕) ────────
	-- The period pill IS the settings control: it cycles the ladder. A gear
	-- that opened nothing would be decoration pretending to be a feature, and
	-- the dismiss button really does take the line off the chart.
	local chip = box(plot, UDim2.fromOffset(250, 28), UDim2.fromOffset(6, 6), C.PANEL, 6)
	chip.ZIndex = 6
	Theme.stroke(chip, C.EDGE)
	self.smaChip = chip

	local dot = box(chip, UDim2.fromScale(0.035, 0.34), UDim2.fromScale(0.028, 0.33), INFO, 99)
	dot.ZIndex = 7
	self.smaDot = dot

	local nameLbl = cap(lbl(chip, "label", UDim2.fromScale(0.13, 0.74), UDim2.fromScale(0.085, 0.13), C.DIM), 16)
	nameLbl.Text = "SMA"
	nameLbl.ZIndex = 7

	local per = Theme.pill(chip, "ghost", "20")
	per.Size = UDim2.fromScale(0.15, 0.72)
	per.Position = UDim2.fromScale(0.225, 0.14)
	per.TextColor3 = C.INK
	per.ZIndex = 7
	cap(per :: any, 16)
	self.smaPeriodBtn = per
	per.MouseButton1Click:Connect(function()
		self.smaIdx = (self.smaIdx % #SMA_PERIODS) + 1
		self.smaOn = true
		self._lastDraw = 0
	end)

	self.smaArrow = cap(lbl(chip, "label", UDim2.fromScale(0.07, 0.62), UDim2.fromScale(0.40, 0.19), C.FLAT, Enum.TextXAlignment.Center), 15)
	self.smaArrow.ZIndex = 7

	self.smaVal = cap(lbl(chip, "num", UDim2.fromScale(0.35, 0.74), UDim2.fromScale(0.48, 0.13), C.INK, Enum.TextXAlignment.Right), 18)
	self.smaVal.ZIndex = 7

	local off = Theme.pill(chip, "ghost", "×")
	off.Size = UDim2.fromScale(0.10, 0.72)
	off.Position = UDim2.fromScale(0.875, 0.14)
	off.TextColor3 = C.DIM
	off.ZIndex = 7
	cap(off :: any, 18)
	self.smaOffBtn = off
	off.MouseButton1Click:Connect(function()
		self.smaOn = not self.smaOn
		self._lastDraw = 0
	end)

	--[[
		THE VOL CHIP (L1b, RSE2 gap 4: "indicator legend chips with their own
		settings and close buttons"). The volume strip is an indicator too, so
		it gets the same chip as the average: its name, the forming candle's
		volume, and a dismiss that really takes the strip away — the plot
		grows into the space. Its dot is the candle's direction, because that
		is what the strip's bars are coloured by.
	]]
	self.volOn = true
	local vchip = box(plot, UDim2.fromOffset(176, 28), UDim2.fromOffset(262, 6), C.PANEL, 6)
	vchip.ZIndex = 6
	Theme.stroke(vchip, C.EDGE)
	self.volChip = vchip
	local vdot = box(vchip, UDim2.fromScale(0.05, 0.34), UDim2.fromScale(0.04, 0.33), C.FLAT, 99)
	vdot.ZIndex = 7
	self.volDot = vdot
	local vname = cap(lbl(vchip, "label", UDim2.fromScale(0.22, 0.74), UDim2.fromScale(0.12, 0.13), C.DIM), 16)
	vname.Text = "VOL"
	vname.ZIndex = 7
	self.volChipVal = cap(lbl(vchip, "num", UDim2.fromScale(0.44, 0.74), UDim2.fromScale(0.36, 0.13), C.INK, Enum.TextXAlignment.Right), 18)
	self.volChipVal.ZIndex = 7
	local voff = Theme.pill(vchip, "ghost", "×")
	voff.Size = UDim2.fromScale(0.15, 0.72)
	voff.Position = UDim2.fromScale(0.83, 0.14)
	voff.TextColor3 = C.DIM
	voff.ZIndex = 7
	cap(voff :: any, 18)
	self.volOffBtn = voff
	voff.MouseButton1Click:Connect(function()
		self.volOn = not self.volOn
		self:_relayout()
		self._lastDraw = 0
	end)

	--[[
		VOLUME. Bars coloured by candle direction, which is the only way the
		strip earns its height: a green wall under a green candle says the move
		was bought, a red one under a green candle says it was not.

		The series is derived — see `volumeOf`. The caption carries the window
		maximum so the bar heights mean something absolute rather than just
		relative to each other.
	]]
	local volHolder = Theme.group(chart, "Volume")
	self.volHolder = volHolder

	local vl = cap(lbl(volHolder, "label", UDim2.fromOffset(44, 16), UDim2.fromOffset(0, 0), C.DIM), 15)
	vl.Text = spaced("VOL")
	vl.ZIndex = 4
	self.volCap = vl
	local vmaxCap = cap(lbl(volHolder, "label", UDim2.fromOffset(44, 16), UDim2.fromOffset(50, 0), C.DIM), 15)
	vmaxCap.Text = spaced("MAX")
	vmaxCap.ZIndex = 4
	self.volMaxCap = vmaxCap
	self.volMax = cap(lbl(volHolder, "num", UDim2.fromOffset(90, 16), UDim2.fromOffset(100, 0), C.INK), 15)
	self.volMax.ZIndex = 4

	self.volBars = {}
	for i = 1, CANDLES + 1 do
		local r = Instance.new("Frame")
		r.BorderSizePixel = 0
		r.BackgroundColor3 = C.LINE
		r.AnchorPoint = Vector2.new(0, 1)
		r.ZIndex = 2
		r.Visible = false
		r.Parent = volHolder
		self.volBars[i] = r
	end

	--[[
		TIME AXIS. The window is CANDLES × CANDLE_SECONDS wide — 150s of a 300s
		day at the current tuning — so the labels are how far BACK each quarter
		is, and the right-hand end is the live edge. Labelling them as elapsed
		time from zero was ambiguous the moment the window stopped starting at
		the bell.
	]]
	self.timeLbl = {}
	local timeHolder = Theme.group(chart, "TimeAxis")
	self.timeHolder = timeHolder
	for i = 1, 4 do
		local t = cap(lbl(timeHolder, "num", UDim2.fromOffset(58, 15), UDim2.new(i / 4, -58, 0, 2), C.DIM, Enum.TextXAlignment.Right), 14)
		if i == 4 then
			-- the live edge. Gold, because this is where your money is (§2).
			t.Text = "NOW"
			t.TextColor3 = C.ACCENT
		else
			local secs = math.floor(WINDOW_SECONDS * (1 - i / 4) + 0.5)
			t.Text = ("-%d:%02d"):format(math.floor(secs / 60), secs % 60)
		end
		self.timeLbl[i] = t
	end

	-- shown when there is no market yet: the menu can hold a player in a
	-- pre-run state for minutes and an empty chart must not look broken
	self.chartEmpty = cap(lbl(plot, "label", UDim2.fromScale(1, 0.12), UDim2.fromScale(0, 0.44), C.INK, Enum.TextXAlignment.Center), 30)
	self.chartEmpty.Text = "AWAITING MARKET DATA"
	self.chartEmpty.ZIndex = 5
end

-- ───────────────────────────────────────────────────────────────────
-- right column — asset rail, order entry, session (frame 05)
-- ───────────────────────────────────────────────────────────────────
function Terminal:_buildRight(body: Instance)
	local col = Theme.group(body, "Right")
	col.Size = UDim2.new(0.34, -G / 2, 1, 0)
	col.Position = UDim2.new(0.66, G / 2, 0, 0)
	self.rightCol = col

	self:_buildRail(col)
	self:_buildOrder(col)
	self:_buildSession(col)
end

-- ── asset rail: focused asset pinned, the other nine scroll ────────
function Terminal:_buildRail(col: Instance)
	local rail = box(col, UDim2.new(1, 0, 0.40, -6), UDim2.fromOffset(0, 0), C.PANEL)
	Theme.padding(rail, 8)
	self.rail = rail

	-- The pinned card. Gold FILL, because this is the asset LONG and SHORT are
	-- pointed at and frame 05 fills the focused row with gold.
	local focusCard = Theme.goldBox(rail, true, 9)
	focusCard.Size = UDim2.new(1, 0, 0, RAIL_FOCUS)
	focusCard.Position = UDim2.fromOffset(0, 0)
	self.focusCard = focusCard

	self.focusId = cap(lbl(focusCard, "label", UDim2.new(0.30, 0, 0.62, 0), UDim2.new(0, 10, 0.19, 0), C.GOLD_INK), 30)

	-- Price and change sit on a navy inset INSIDE the gold card: green and red
	-- are unreadable directly on gold, and those two colours are information.
	local fInset = box(focusCard, UDim2.new(0.66, -8, 1, -12), UDim2.new(0.34, 0, 0, 6), C.BG, 6)
	self.focusPrice = cap(lbl(fInset, "num", UDim2.new(0.56, 0, 0.72, 0), UDim2.new(0, 8, 0.14, 0), C.INK), 26)
	self.focusChg = cap(lbl(fInset, "num", UDim2.new(0.40, 0, 0.64, 0), UDim2.new(0.58, 0, 0.18, 0), C.FLAT, Enum.TextXAlignment.Right), 22)

	local capTxt = cap(lbl(rail, "label", UDim2.new(0.5, 0, 0, RAIL_CAP), UDim2.fromOffset(2, RAIL_FOCUS + 5), C.ACCENT), 14)
	capTxt.Text = "MARKETS"
	self.railCap = capTxt
	local capCount = cap(lbl(rail, "num", UDim2.new(0.5, -2, 0, RAIL_CAP), UDim2.new(0.5, 0, 0, RAIL_FOCUS + 5), C.DIM, Enum.TextXAlignment.Right), 14)
	do
		local listed = 0
		for _, a in ipairs(Config.ASSETS) do if not a.shady then listed += 1 end end
		capCount.Text = ("%d LISTED"):format(listed)
	end
	self.railCapCount = capCount

	-- The scroller. Ten rows will not fit at a readable height, and stealing the
	-- height from the chart is not allowed (§4), so they scroll.
	local sc = Instance.new("ScrollingFrame")
	sc.Name = "Assets"
	sc.BackgroundTransparency = 1
	sc.BorderSizePixel = 0
	sc.ScrollBarThickness = 4
	sc.ScrollBarImageColor3 = C.EDGE
	sc.ScrollBarImageTransparency = 0.25
	sc.ScrollingDirection = Enum.ScrollingDirection.Y
	sc.Active = true
	sc.ClipsDescendants = true
	sc.Parent = rail
	self.railScroll = sc

	--[[
		THE UNLISTED SECTION.

		The shady tickers sit below the honest ten behind a divider, on a
		near-black card with a sickly green instead of the rail's navy and
		gold. Nothing about them says "danger" in words — the game never
		explains it — they simply do not match, and not matching is the tell.

		`shadyOffset` is extra vertical space for the divider, so the honest
		rows keep the exact spacing they had.
	]]
	local SHADY_BG   = Color3.fromRGB(14, 17, 13)
	local SHADY_INK  = Color3.fromRGB(150, 196, 120)
	local SHADY_EDGE = Color3.fromRGB(58, 78, 48)

	self.rows = {}
	local shadyOffset, dividerDone = 0, false
	for i, a in ipairs(Config.ASSETS) do
		local shady = tonumber(a.shady)
		if shady and not dividerDone then
			dividerDone = true
			shadyOffset = 26
			local d = lbl(sc, "label", UDim2.new(1, -6, 0, 22),
				UDim2.fromOffset(4, (i - 1) * RAIL_ROW + 3), SHADY_INK)
			d.Text = ((Config :: any).SHADY or {}).SECTION_LABEL or "UNLISTED"
			cap(d, 17)   -- measured 12px at 18/14; the floor is 14
			local hair = Instance.new("Frame")
			hair.Size = UDim2.new(1, -6, 0, 1)
			hair.Position = UDim2.fromOffset(4, (i - 1) * RAIL_ROW + 23)
			hair.BackgroundColor3 = SHADY_EDGE
			hair.BorderSizePixel = 0
			hair.Parent = sc
			-- kept so the layout pass can reposition them; it runs on every
			-- resize and rebuilds every row position from scratch
			self.shadyDivider = d
			self.shadyHair = hair
			self.shadyFirst = i
		end

		local r = box(sc, UDim2.new(1, -6, 0, RAIL_ROW - 4),
			UDim2.fromOffset(0, (i - 1) * RAIL_ROW + shadyOffset),
			shady and SHADY_BG or C.FIELD, 8)
		if shady then Theme.stroke(r, SHADY_EDGE, 1) end

		-- The gold ticker box. Frame 05 puts every symbol in one; it is the
		-- rail's whole visual signature.
		--[[
			76 wide, not 64. Measured 2026-09-27: every ticker in the rail
			rendered at 12px against the owner's hard floor of 14, because
			TextScaled fits the WIDTH too and a five-letter symbol like STONK
			in a 64px box is width-limited long before it is height-limited.
			The price column moves right by the same amount.
		]]
		local tick = Theme.goldBox(r, false, 6)
		tick.Size = UDim2.new(0, 76, 1, -8)
		tick.Position = UDim2.fromOffset(5, 4)
		tick.BackgroundColor3 = C.BG
		if shady then tick.BackgroundColor3 = Color3.fromRGB(8, 10, 8) end
		local id = cap(lbl(tick, "label", UDim2.fromScale(0.94, 0.86), UDim2.fromScale(0.03, 0.07),
			shady and SHADY_INK or INK[i], Enum.TextXAlignment.Center), 20)
		id.Text = a.id

		local px = cap(lbl(r, "num", UDim2.new(0.27, 0, 0.68, 0), UDim2.new(0, 88, 0.16, 0), C.INK), 19)
		local ch = cap(lbl(r, "num", UDim2.new(0.24, 0, 0.62, 0), UDim2.new(0.75, -8, 0.19, 0), C.FLAT, Enum.TextXAlignment.Right), 18)

		--[[
			THE SPARKLINE (L1b, RSE2 gap 2). The last SPARK_POINTS closes,
			coloured by which way they went, ending on a dot at the live price.
			A pool of rotated 2px strips, like the SMA — positioned in the
			holder's LOGICAL pixels, which _drawSpark reads back from
			AbsoluteSize / canvas scale. A shady row draws ShadyTape.lie of its
			minute, exactly as the phone's MARKET list does (D2): the line lies
			a little, the price and % beside it do not.
		]]
		local sp = Theme.group(r, "Spark")
		sp.Size = UDim2.fromScale(0.19, 0.56)
		sp.Position = UDim2.fromScale(0.535, 0.22)
		local segs = {}
		for k = 1, SPARK_POINTS - 1 do
			local s = Instance.new("Frame")
			s.AnchorPoint = Vector2.new(0.5, 0.5)
			s.BorderSizePixel = 0
			s.BackgroundColor3 = C.FLAT
			s.Visible = false
			s.ZIndex = 2
			s.Parent = sp
			segs[k] = s
		end
		local sdot = Instance.new("Frame")
		sdot.AnchorPoint = Vector2.new(0.5, 0.5)
		sdot.Size = UDim2.fromOffset(5, 5)
		sdot.BorderSizePixel = 0
		sdot.Visible = false
		sdot.ZIndex = 3
		sdot.Parent = sp
		Theme.corner(sdot, 3)

		-- hit target LAST and on top, or the labels swallow the row
		local hit = Instance.new("TextButton")
		hit.Size = UDim2.fromScale(1, 1)
		hit.BackgroundTransparency = 1
		hit.Text = ""
		hit.ZIndex = 8
		hit.Parent = r
		hit.MouseButton1Click:Connect(function()
			self.selected = i
			self._lastDraw = 0
		end)
		-- PHONE: a thumb-sized pad on touch (rows are 37 real px there)
		InputHints.hitPad(hit, function()
			self.selected = i
			self._lastDraw = 0
		end)

		if shady then px.TextColor3 = SHADY_INK end
		self.rows[i] = { frame = r, tick = tick, id = id, price = px, chg = ch,
			shady = shady, offset = shadyOffset, spark = sp, segs = segs, dot = sdot }
	end
	self.shadyBG, self.shadyInk, self.shadyEdge = SHADY_BG, SHADY_INK, SHADY_EDGE

	-- the divider stole 26px, so the scroller has to know
	sc.CanvasSize = UDim2.fromOffset(0, #Config.ASSETS * RAIL_ROW + shadyOffset + 4)
end

-- ── order entry: actions bottom-right, under the mouse (§4) ────────
function Terminal:_buildOrder(col: Instance)
	local order = box(col, UDim2.new(1, 0, 0.48, -10), UDim2.new(0, 0, 0.37, 4), C.PANEL)
	Theme.padding(order, 8)
	self.order = order

	-- Every control below is placed by _layoutOrder, in SCALE inside the
	-- panel, from one table per layout — so the order funnel (size →
	-- leverage → preview → commit) keeps its proportions at any size.
	self.stakeCap = cap(lbl(order, "label", UDim2.new(0.26, 0, 0.08, 0), UDim2.fromScale(0, 0), C.ACCENT), 19)
	self.stakeCap.Text = "STAKE"
	self.maxLbl = cap(lbl(order, "num", UDim2.new(0.72, 0, 0.08, 0), UDim2.fromScale(0.28, 0), C.INK, Enum.TextXAlignment.Right), 16)

	self.stakeMinus = Theme.pill(order, "ghost", "−")
	self.stakeMinus.TextColor3 = C.INK

	-- The stake sits in a gold box, exactly as frame 05 has it.
	local sBox = Theme.goldBox(order, false, 8)
	sBox.BackgroundColor3 = C.BG
	self.stakeBox = sBox
	self.stakeLbl = cap(lbl(sBox, "num", UDim2.fromScale(0.9, 0.70), UDim2.fromScale(0.05, 0.15), C.ACCENT, Enum.TextXAlignment.Center), 30)

	self.stakePlus = Theme.pill(order, "ghost", "+")
	self.stakePlus.TextColor3 = C.INK

	self.stakeMinus.MouseButton1Click:Connect(function()
		if not self.enabled[self.stakeMinus] then return end
		self.stakeIdx = math.max(1, self.stakeIdx - 1)
		self._lastDraw = 0
	end)
	self.stakePlus.MouseButton1Click:Connect(function()
		if not self.enabled[self.stakePlus] then return end
		self.stakeIdx = math.min(#Config.STAKE_STEPS, self.stakeIdx + 1)
		self._lastDraw = 0
	end)

	-- The ladder itself, so an unaffordable step is visibly unaffordable rather
	-- than something you discover when the server says no. LOAD-BEARING: this
	-- was a real bug fix and the clamp in _renderOrder goes with it.
	self.stakePips = {}
	for i, v in ipairs(Config.STAKE_STEPS) do
		local p = Theme.pill(order, "ghost", (Format.moneyShort(v):gsub("%$", "")))
		cap(p :: any, 15)
		p.TextColor3 = C.INK
		p.MouseButton1Click:Connect(function()
			if not self.enabled[p] then return end
			self.stakeIdx = i
			self._lastDraw = 0
		end)
		self.stakePips[i] = p
	end

	self.levCap = cap(lbl(order, "label", UDim2.new(0.40, 0, 0.08, 0), UDim2.fromScale(0, 0.33), C.ACCENT), 19)
	self.levCap.Text = "LEVERAGE"

	self.levChips = {}
	self.levPads = {}
	for i, l in ipairs(Config.LEVERAGE_LADDER) do
		local b = Theme.pill(order, "ghost", Format.leverage(l))
		cap(b :: any, 19)
		local function pick()
			-- a chip the desk will not write at this stake is inert, the
			-- same as a greyed-out leverage button on a real exchange
			if l > self:_tierMax() then return end
			self.levIdx = i
			self._lastDraw = 0
		end
		b.MouseButton1Click:Connect(pick)
		-- PHONE: on a 667-wide phone a chip is 41 real px wide; the pad makes
		-- it 44 (phone only, _layoutOrder parents it: the chips are a thumb
		-- tall there, so the pad only reaches ~1 px into its neighbours)
		local pad = InputHints.hitPad(b, pick)
		pad.Parent = nil
		self.levPads[i] = pad
		self.levChips[i] = b
	end

	--[[
		THE ORDER PREVIEW (L1b, OPEN_ITEMS D7 — RSE2's best idea, and the
		biggest single gap it exposed). Between the size controls and the
		commit, exactly where the funnel wants it: what this order IS before
		you press it. Size, the fill you will get, the fee, and — above all,
		so it gets the full-width row and the biggest number — the price at
		which the desk takes it off you.

		Every number comes from shared/OrderMath, which is Trade.luau's own
		arithmetic (friction, fill, fee, the liquidation check) written as
		pure functions; the Terminal suite opens real positions on a real
		Trade instance and checks the server liquidates where this says.
		Grey captions, white values (RSE2's rule); the liquidation distance is
		red because it is the way you lose.
	]]
	local pv = box(order, UDim2.fromScale(1, 0.29), UDim2.fromScale(0, 0.525), C.BG, 8)
	Theme.stroke(pv, C.LINE)
	self.preview = pv
	local pvp = Instance.new("UIPadding")
	pvp.PaddingLeft = UDim.new(0.035, 0)
	pvp.PaddingRight = UDim.new(0.035, 0)
	pvp.PaddingTop = UDim.new(0.06, 0)
	pvp.PaddingBottom = UDim.new(0.06, 0)
	pvp.Parent = pv

	local top = Theme.group(pv, "Line1")
	top.Size = UDim2.fromScale(1, 0.50)
	self.pvTop = top
	self.pv = buildRow(top, {
		{ key = "size", cap = "SIZE",      w = 1.00, split = 0 },
		{ key = "fill", cap = "EST. FILL", w = 1.05, split = 0 },
		{ key = "fee",  cap = "FEE",       w = 0.80, split = 0 },
	}, 14, 17, true)

	local liq = Theme.group(pv, "Liq")
	liq.Size = UDim2.fromScale(1, 0.44)
	liq.Position = UDim2.fromScale(0, 0.56)
	self.pvLiqRow = liq
	--[[
		2026-10-11, the owner: the line read "LIQ.LONG 891.08 -8.91%", and on
		a phone the letter-spaced caption wrapped mid-word ("LIQ. LON / G":
		every letter was a break opportunity, and a scaled label in a tall
		box wraps whenever two lines grow it). Now one line that cannot wrap:
		LIQUIDATES AT (grey) · the price (white) · the distance "-8.9%"
		(red; its sign says which side). Fixed sizes, never scaled or
		wrapped; _fitLiqLine measures and falls back to "LIQ." + price on a
		narrow panel. Same three labels, so pvLiq.Text is still the price.
	]]
	local lcap = lbl(liq, "label", UDim2.fromScale(0.4, 1), UDim2.fromScale(0, 0), C.DIM)
	lcap.Text = LIQ_CAP_FULL
	self.pvLiqCap = lcap
	self.pvLiq = lbl(liq, "num", UDim2.fromScale(0.36, 1), UDim2.fromScale(0.4, 0), C.INK, Enum.TextXAlignment.Right)
	self.pvLiqMove = lbl(liq, "num", UDim2.fromScale(0.22, 1), UDim2.fromScale(0.78, 0), C.DOWN, Enum.TextXAlignment.Right)
	for _, t in ipairs({ lcap, self.pvLiq, self.pvLiqMove }) do
		-- off in THIS order (Theme's trap note): scaled first, then wrapped
		t.TextScaled = false
		t.TextWrapped = false
		t.TextTruncate = Enum.TextTruncate.None
		t.TextYAlignment = Enum.TextYAlignment.Center
		t.TextSize = 14
	end
	self._liqFitKey = ""

	-- LONG green, SHORT red, leverage badge between them exactly as frame 05.
	-- Neither is destructive — they are directions — so sitting side by side is
	-- correct; the destructive control (CLOSE ALL) lives in another panel.
	self.longBtn = Theme.button(order, "up", "LONG", 12)
	cap(self.longBtn :: any, 30)

	local badge = Theme.goldBox(order, false, 8)
	badge.BackgroundColor3 = C.BG
	self.levBadgeBox = badge
	self.levBadge = cap(lbl(badge, "num", UDim2.fromScale(0.9, 0.58), UDim2.fromScale(0.05, 0.21), C.ACCENT, Enum.TextXAlignment.Center), 24)

	self.shortBtn = Theme.button(order, "down", "SHORT", 12)
	cap(self.shortBtn :: any, 30)

	-- The preview follows the button under the mouse: hover SHORT and it
	-- shows the short's liquidation, not the long's. Defaults to LONG.
	self.pvSide = 1
	self.longBtn.MouseEnter:Connect(function() self.pvSide = 1 self._lastDraw = 0 end)
	self.shortBtn.MouseEnter:Connect(function() self.pvSide = -1 self._lastDraw = 0 end)

	self.longBtn.MouseButton1Click:Connect(function()
		self:_submit(1)
	end)
	self.shortBtn.MouseButton1Click:Connect(function()
		self:_submit(-1)
	end)

	self:_layoutOrder(false)
end

--[[
	Place the order funnel in SCALE inside its panel. `tight` (compact and
	narrow layouts) drops the stake pips — the − / + stepper still walks the
	same ladder — so the preview keeps a readable height.
]]
function Terminal:_layoutOrder(tight: boolean, touch: number?)
	-- y and h of each band, as fractions of the panel's inner height
	local L: any = if tight
		then { cap = { 0, 0.10 }, step = { 0.11, 0.19 }, pips = nil, lev = { 0.32, 0.10 }, chips = { 0.43, 0.15 }, pv = { 0.60, 0.19 }, go = { 0.81, 0.19 } }
		else { cap = { 0, 0.075 }, step = { 0.08, 0.135 }, pips = { 0.225, 0.08 }, lev = { 0.315, 0.075 }, chips = { 0.395, 0.095 }, pv = { 0.505, 0.30 }, go = { 0.82, 0.18 } }
	if touch then
		-- PHONE: the panel is exactly TerminalLayout.phoneOrderH tall, so the
		-- bands are thumb rows measured in logical px and turned into Scale:
		-- the why-line, stake, leverage, the liquidation line, LONG / SHORT.
		-- The STAKE and LEVERAGE captions go (the controls name themselves).
		local o = TerminalLayout.PHONE_ORDER
		local inner = TerminalLayout.phoneOrderH(touch) - 2 * o.pad
		local y = 0
		local function band(h: number): { number }
			local r = { y / inner, h / inner }
			y += h + o.gap
			return r
		end
		L = { cap = band(o.cap), step = band(touch), pips = nil, lev = nil, chips = band(touch), pv = band(o.pv), go = band(touch) }
	end
	local phone = touch ~= nil

	self.stakeCap.Visible = not phone
	self.stakeCap.Position = UDim2.fromScale(0, L.cap[1])
	self.stakeCap.Size = UDim2.fromScale(0.26, L.cap[2])
	self.maxLbl.Position = UDim2.fromScale(if phone then 0 else 0.28, L.cap[1])
	self.maxLbl.Size = UDim2.fromScale(if phone then 1 else 0.72, L.cap[2])

	-- PHONE: − and + a thumb wide at the narrowest phone
	local stepW = if phone then 0.2 else 0.15
	self.stakeMinus.Position = UDim2.fromScale(0, L.step[1])
	self.stakeMinus.Size = UDim2.fromScale(stepW, L.step[2])
	self.stakeBox.Position = UDim2.fromScale(stepW + 0.02, L.step[1])
	self.stakeBox.Size = UDim2.fromScale(1 - 2 * (stepW + 0.02), L.step[2])
	self.stakePlus.Position = UDim2.fromScale(1 - stepW, L.step[1])
	self.stakePlus.Size = UDim2.fromScale(stepW, L.step[2])

	local steps = #self.stakePips
	for i, p in ipairs(self.stakePips) do
		p.Visible = L.pips ~= nil
		if L.pips then
			local w = 1 / steps
			p.Size = UDim2.fromScale(w - 0.012, L.pips[2])
			p.Position = UDim2.fromScale((i - 1) * w, L.pips[1])
		end
	end

	self.levCap.Visible = L.lev ~= nil
	if L.lev then
		self.levCap.Position = UDim2.fromScale(0, L.lev[1])
		self.levCap.Size = UDim2.fromScale(0.40, L.lev[2])
	end
	local n = #self.levChips
	local chipGap = if phone then 0.006 else 0.012
	for i, b in ipairs(self.levChips) do
		local w = 1 / n
		b.Size = UDim2.fromScale(w - chipGap, L.chips[2])
		b.Position = UDim2.fromScale((i - 1) * w, L.chips[1])
		local pad = self.levPads and self.levPads[i]
		if pad then pad.Parent = if phone then b else nil end
	end

	self.preview.Position = UDim2.fromScale(0, L.pv[1])
	self.preview.Size = UDim2.fromScale(1, L.pv[2])
	-- tight: the liquidation line alone (it is the one that matters); size,
	-- fill and fee need a second line the panel does not have
	self.pvTop.Visible = not tight
	self.pvLiqRow.Position = UDim2.fromScale(0, tight and 0 or 0.56)
	self.pvLiqRow.Size = UDim2.fromScale(1, tight and 1 or 0.44)

	self.longBtn.Position = UDim2.fromScale(0, L.go[1])
	self.longBtn.Size = UDim2.fromScale(0.37, L.go[2])
	self.levBadgeBox.Position = UDim2.fromScale(0.39, L.go[1])
	self.levBadgeBox.Size = UDim2.fromScale(0.22, L.go[2])
	self.shortBtn.Position = UDim2.fromScale(0.63, L.go[1])
	self.shortBtn.Size = UDim2.fromScale(0.37, L.go[2])
end

-- ── session panel: gold header, gold LAST TRADE box (frame 05) ─────
-- (L1b) one row shorter than it was, to give the order preview its room:
-- NY SESSION and OPEN PROFIT share the top line, LAST TRADE keeps its box.
function Terminal:_buildSession(col: Instance)
	local sess = box(col, UDim2.new(1, 0, 0.15, 0), UDim2.new(0, 0, 0.85, 0), C.PANEL)
	Theme.padding(sess, 8)
	self.sess = sess

	self.sessTitle = cap(lbl(sess, "label", UDim2.new(0.42, 0, 0.40, 0), UDim2.fromScale(0, 0.02), C.ACCENT), 20)
	self.sessTitle.Text = "NY SESSION"

	self.sessOpenCap = cap(lbl(sess, "label", UDim2.new(0.28, 0, 0.34, 0), UDim2.fromScale(0.40, 0.05), C.INK, Enum.TextXAlignment.Right), 16)
	self.sessOpenCap.Text = "OPEN PROFIT"
	self.sessOpen = cap(lbl(sess, "num", UDim2.new(0.31, 0, 0.42, 0), UDim2.fromScale(0.69, 0), C.FLAT, Enum.TextXAlignment.Right), 24)

	local lastBox = Theme.goldBox(sess, false, 8)
	lastBox.Size = UDim2.new(1, 0, 0.50, 0)
	lastBox.Position = UDim2.fromScale(0, 0.50)
	lastBox.BackgroundColor3 = C.BG
	self.lastBox = lastBox
	cap(lbl(lastBox, "label", UDim2.new(0.46, 0, 0.62, 0), UDim2.new(0, 9, 0.19, 0), C.INK), 18).Text = "LAST TRADE"
	self.sessLast = cap(lbl(lastBox, "num", UDim2.new(0.46, -9, 0.66, 0), UDim2.new(0.52, 0, 0.17, 0), C.FLAT, Enum.TextXAlignment.Right), 24)
end

-- ───────────────────────────────────────────────────────────────────
-- positions — the bottom band. This is the part that read as noise.
-- ───────────────────────────────────────────────────────────────────
function Terminal:_buildPositions(shell: Instance)
	local p = box(shell, UDim2.new(1, 0, 0, POS_H), UDim2.new(0, 0, 1, -POS_H), C.PANEL)
	Theme.padding(p, POS_PAD)
	self.pos = p

	-- Liquidation warning. This is the most important state in the game, so it
	-- gets the full width of the panel, a red fill and a pulse — not a tooltip.
	-- Its space is RESERVED whether or not it is showing, so the table does not
	-- jump under your cursor the moment a position goes bad.
	local warn = box(p, UDim2.new(1, 0, 0, POS_WARN), UDim2.fromOffset(0, 0), C.DOWN, 8)
	warn.Visible = false
	self.warnBar = warn
	self.warnTxt = cap(lbl(warn, "label", UDim2.new(1, -18, 1, -6), UDim2.fromOffset(9, 3), Color3.new(1, 1, 1), Enum.TextXAlignment.Center), 20)

	-- ── tab bar (frame 05: OPEN 0 | CLOSED 1 … Close All) ──────────
	local tabs = Theme.group(p, "Tabs")
	self.tabBar = tabs

	self.openTab = Theme.button(tabs, "ghost", "OPEN 0", 9)
	self.openTab.Position = UDim2.fromOffset(0, 0)
	cap(self.openTab :: any, 20)
	self.closedTab = Theme.button(tabs, "ghost", "CLOSED 0", 9)
	cap(self.closedTab :: any, 20)

	self.openTab.MouseButton1Click:Connect(function()
		self.tab = "open"
		self._lastDraw = 0
	end)
	self.closedTab.MouseButton1Click:Connect(function()
		self.tab = "closed"
		self._lastDraw = 0
	end)

	local closeAll = Theme.pill(tabs, "ghost", "CLOSE ALL")
	closeAll.TextColor3 = C.DOWN
	self.closeAllBtn = closeAll
	-- PHONE: a thumb-tall pill scaled CLOSE ALL to 44 px, the loudest word
	-- on the screen; _relayout caps it at the tabs' 20 there (no cap, i.e.
	-- the authored look, everywhere else)
	self.closeAllCap = Theme.maxSize(closeAll, 1000, 1)
	local ca = closeAll:FindFirstChildWhichIsA("UIStroke")
	if ca then ca.Color = C.DOWN end
	closeAll.MouseButton1Click:Connect(function()
		if self.enabled[closeAll] == false then return end
		local fn = self.cb.onCloseAll
		if fn then fn() end
	end)

	-- ── caption row ────────────────────────────────────────────────
	-- White, monospace, and the same format string the rows use, so the columns
	-- line up to the character. It was 13px of grey; it is now a header.
	local capBar = box(p, UDim2.new(1, 0, 0, POS_CAP), UDim2.fromOffset(0, 0), C.FIELD, 8)
	self.capBar = capBar
	self.capRow = cap(lbl(capBar, "num", UDim2.new(0.66, 0, 1, -8), UDim2.fromOffset(12, 4), C.INK), 17)
	self.capRight = cap(lbl(capBar, "num", UDim2.new(0, 120, 1, -8), UDim2.new(0.68, 0, 0, 4), C.INK, Enum.TextXAlignment.Right), 17)

	-- ── the empty state, with copy that says what will appear here ─
	local empty = Theme.group(p, "Empty")
	self.emptyBox = empty
	self.emptyTitle = cap(lbl(empty, "label", UDim2.new(1, 0, 0, 26), UDim2.fromOffset(0, 8), C.INK, Enum.TextXAlignment.Center), 24)
	self.emptyBody = cap(lbl(empty, "body", UDim2.new(0.86, 0, 0, 44), UDim2.fromScale(0.07, 0), C.DIM, Enum.TextXAlignment.Center), 22)

	self.posRows = {}
	for i = 1, MAX_POS do
		local r = box(p, UDim2.new(1, 0, 0, POS_ROW - 5), UDim2.fromOffset(0, 0), C.FIELD, 8)
		r.Visible = false

		local txt = cap(lbl(r, "num", UDim2.new(0.60, 0, 1, -10), UDim2.fromOffset(12, 5), C.INK), 18)
		local pnl = cap(lbl(r, "num", UDim2.fromOffset(120, POS_ROW - 15), UDim2.new(0.68, 0, 0, 6), C.FLAT, Enum.TextXAlignment.Right), 20)

		-- how far this position is from being taken off you
		local riskTrack = box(r, UDim2.fromOffset(84, 6), UDim2.new(0.82, 0, 0.5, -3), C.LINE, 3)
		local riskFill = box(riskTrack, UDim2.fromScale(0, 1), UDim2.fromScale(0, 0), C.FLAT, 3)

		local cl = Theme.pill(r, "down", "CLOSE")
		cl.Size = UDim2.fromOffset(84, POS_ROW - 15)
		cl.Position = UDim2.new(1, -90, 0, 5)
		cap(cl :: any, 16)
		cl.MouseButton1Click:Connect(function()
			if self.enabled[cl] == false then return end
			local row = self.posRows[i]
			local fn = self.cb.onClose
			if row and row.id and fn then fn(row.id) end
		end)
		-- PHONE: a thumb-sized pad on touch (a row can be 43 real px there).
		-- Phone only (_relayout parents it): on a tablet's 34-logical rows a
		-- 44 px pad would reach into the next row's CLOSE.
		local clPad = InputHints.hitPad(cl, function()
			if self.enabled[cl] == false then return end
			local row = self.posRows[i]
			local fn = self.cb.onClose
			if row and row.id and fn then fn(row.id) end
		end)

		self.posRows[i] = {
			frame = r, text = txt, pnl = pnl,
			track = riskTrack, risk = riskFill, button = cl, pad = clPad,
			id = nil :: number?,
		}
		clPad.Parent = nil
	end
end

-- ───────────────────────────────────────────────────────────────────
-- the CHART | POSITIONS toggle (compact and narrow layouts only)
-- ───────────────────────────────────────────────────────────────────
--[[
	On a short or thin canvas the positions band cannot sit under the chart
	without leaving the chart a strip, so it becomes a view: two tabs on the
	chart's own header row (where the asset's long name sits in WIDE), and
	POSITIONS lays the real positions panel over the plot. Same rows, same
	CLOSE buttons, same liquidation bar — nothing is a copy.

	The POSITIONS tab carries the count and the open profit, and goes red
	while a position is near liquidation, so the warning still reaches you
	while you are looking at the chart.
]]
function Terminal:_buildPosToggle(shell: Instance)
	local bar = Theme.group(shell, "PosToggle")
	bar.ZIndex = 12
	bar.Visible = false
	self.posToggle = bar

	local chartTab = Theme.button(bar, "ghost", "CHART", 9)
	chartTab.Size = UDim2.fromScale(0.34, 1)
	chartTab.ZIndex = 12
	cap(chartTab :: any, 18)
	self.chartTab = chartTab

	local posTab = Theme.button(bar, "ghost", "POSITIONS 0", 9)
	posTab.Size = UDim2.fromScale(0.64, 1)
	posTab.Position = UDim2.fromScale(0.36, 0)
	posTab.ZIndex = 12
	cap(posTab :: any, 18)
	self.posTab = posTab

	chartTab.MouseButton1Click:Connect(function()
		self.posView = false
		self:_relayout()
		self._lastDraw = 0
	end)
	posTab.MouseButton1Click:Connect(function()
		self.posView = true
		self:_relayout()
		self._lastDraw = 0
	end)
end

-- ───────────────────────────────────────────────────────────────────
-- GETTING COFFEE (L1b, OPEN_ITEMS B17)
-- ───────────────────────────────────────────────────────────────────
--[[
	The coffee run's volunteer cannot trade for Config.COFFEE.AWAY seconds.
	Trade.luau refuses the orders; this is the screen saying so before you
	try. The server sends `awayUntil` (workspace server time) and `awayMsg`
	in every state push; while it is in the future the chart and the order
	column go under a navy cover with GETTING COFFEE and the count, LONG and
	SHORT and every CLOSE are disabled — and the positions band stays
	visible and live, because a position can still be liquidated while you
	are queueing for lattes. That is the joke the coffee run is built on.
]]
function Terminal:_buildAway(shell: Instance)
	local function cover(parent: Instance): Frame
		local f = Instance.new("Frame")
		f.Name = "AwayCover"
		f.BackgroundColor3 = C.BG
		f.BackgroundTransparency = 0.18
		f.BorderSizePixel = 0
		f.Size = UDim2.fromScale(1, 1)
		f.ZIndex = 30
		f.Active = true
		f.Visible = false
		f.Parent = parent
		Theme.corner(f, Theme.RADIUS)
		return f
	end
	local onChart = cover(self.chart)
	local onRight = cover(self.rightCol)
	self.awayCovers = { onChart, onRight }

	-- the card sits on the chart, where you were looking
	local card = Theme.goldBox(onChart, false, 12)
	card.Name = "AwayCard"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.48)
	card.Size = UDim2.fromScale(0.62, 0.30)
	card.BackgroundColor3 = C.PANEL
	card.ZIndex = 31
	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = 3.2
	ar.Parent = card
	self.awayTitle = cap(lbl(card, "big", UDim2.fromScale(0.9, 0.44), UDim2.fromScale(0.05, 0.10), C.ACCENT, Enum.TextXAlignment.Center), 44)
	self.awayTitle.Text = "GETTING COFFEE"
	self.awayTitle.ZIndex = 32
	self.awayLeft = cap(lbl(card, "num", UDim2.fromScale(0.9, 0.26), UDim2.fromScale(0.05, 0.60), C.INK, Enum.TextXAlignment.Center), 26)
	self.awayLeft.ZIndex = 32

	-- the order column's own line, under the cover, so the column still
	-- says why without the card
	self.awaySide = cap(lbl(onRight, "label", UDim2.fromScale(0.9, 0.08), UDim2.fromScale(0.05, 0.46), C.INK, Enum.TextXAlignment.Center), 22)
	self.awaySide.ZIndex = 31
end

-- Seconds left on the coffee run, from the state push (0 when here).
function Terminal:_awaySecondsLeft(st: any): number
	local untilAt = tonumber(st and st.awayUntil) or 0
	if untilAt <= 0 then return 0 end
	local ok, now = pcall(function() return Workspace:GetServerTimeNow() end)
	if not ok then return 0 end
	return math.max(untilAt - now, 0)
end

-- ───────────────────────────────────────────────────────────────────
-- the canvas — fit to the window, then lay out
-- ───────────────────────────────────────────────────────────────────
--[[
	The player's INTERFACE SCALE (Settings), 0.75–1.5. Multiplies the
	automatic fit, exactly as the Menu does with the same setting.
]]
function Terminal:setUserScale(v: number?)
	local n = math.clamp(tonumber(v) or 1, TerminalLayout.USER_MIN, TerminalLayout.USER_MAX)
	if n == self.userScale then return end
	self.userScale = n
	self:_applyCanvas()
end

--[[
	For probes: lay the terminal out as if the window were `vp` (a Vector2 of
	real pixels) with this topbar inset, or nil to go back to the real window.
	The canvas really is that size, so every AbsoluteSize, TextBounds and
	TextFits read afterwards is the real thing at that window size — it just
	sits in the corner of a bigger screen.
]]
function Terminal:debugViewport(vp: Vector2?, insetY: number?)
	self._debugVp = vp
	self._debugInset = insetY
	self:_applyCanvas()
end

function Terminal:_applyCanvas()
	local vp: Vector2
	if self._debugVp then
		vp = self._debugVp
	else
		-- PHONE: the camera, or a probe's BS_EmulateViewport (UI/Screen)
		vp = Screen.viewport(self.gui)
	end
	local inset = self._debugInset
	if inset == nil then
		local ok, top = pcall(function() return GuiService:GetGuiInset().Y end)
		inset = (ok and typeof(top) == "number") and top or 36
		-- REAL DEVICE (2026-10-21): from the TRUE top (the device's own top inset + the strip)
		if Screen.topInset() > 0 then inset = Screen.topInset() end
	end

	-- PHONE: the notch, the home bar and the right edge of Roblox's buttons,
	-- for TerminalLayout's phone path (a desktop window never reads them)
	local opts = nil
	if not self._debugVp then
		opts = {
			safeX = Screen.safeX(self.gui),
			safeBottom = Screen.safeBottom(),
			barL = Screen.topbarLeft(),
		}
		-- MOBILE HUD v2 (2026-10-14): on a phone the panel starts under
		-- Roblox's buttons (their bottom + TERMINAL_GAP), not beside them:
		-- her screenshot had the menu / chat / mic drawn over the header
		if Screen.isCompact(self.gui) then
			local gap = tonumber(HudZones.cfg().TERMINAL_GAP) or 4
			opts.topBelow = HudZones.robloxButtons(self.gui).h + gap
		end
	end
	local c = TerminalLayout.canvas(vp.X, vp.Y, self.userScale, inset, opts)
	-- S4: keep the shell out of a phone's notch / rounded corners / home bar
	-- (DeviceSafeInsets, real px -> logical). Zero on a desktop window, and
	-- skipped for debugViewport so the L1b measurements stay comparable.
	-- (The phone path already placed the shell inside them.)
	if not self._debugVp and not c.phone then
		local ins = InputHints.safeInsets()
		local l, r = ins.left / c.scale, ins.right / c.scale
		local b = ins.bottom / c.scale
		if l > c.shellX then
			c.shellW -= (l - c.shellX)
			c.shellX = l
		end
		local over = (c.shellX + c.shellW) - (c.w - r)
		if over > 0 then c.shellW -= over end
		local overB = (c.shellY + c.shellH) - (c.h - b)
		if overB > 0 then c.shellH -= overB end
		c.shellX, c.shellW, c.shellH = math.floor(c.shellX), math.floor(c.shellW), math.floor(c.shellH)
	end
	self.canvasInfo = c
	self.canvasScale.Scale = c.scale
	self.canvas.Size = UDim2.fromOffset(c.w, c.h)
	--[[
		MOBILE HUD (2026-10-14): the canvas could slide sideways on a phone.
		It was pinned top-left on a gui still on its device insets, so on an
		iPhone it started 47 px in and the notch went in twice (the shell
		adds safeX itself). On a phone the gui now works in screen px
		(Screen.screenSpace, as the HUD overlay does) and the canvas is
		pinned by its centre, on the emulated screen under a probe (Alerts
		_fitCanvas does the same). Desktop keeps the top-left pin.
	]]
	local sg = if self.gui:IsA("ScreenGui") then self.gui else self.gui:FindFirstAncestorOfClass("ScreenGui")
	if sg and not self._debugVp then
		Screen.screenSpace(sg :: ScreenGui)
	end
	if c.phone and not self._debugVp then
		local e = Screen.emulated(self.gui)
		self.canvas.AnchorPoint = Vector2.new(0.5, 0.5)
		self.canvas.Position = if e then UDim2.fromOffset(e.X / 2 - Screen.guiOrigin(self.gui).X, e.Y / 2 - Screen.guiOrigin(self.gui).Y) else UDim2.fromScale(0.5, 0.5) -- REAL DEVICE (2026-10-21): from the TRUE corner
	else
		self.canvas.AnchorPoint = Vector2.zero
		self.canvas.Position = UDim2.fromScale(0, 0)
		-- REAL DEVICE (2026-10-21): the canvas's (0, 0) is the TRUE screen's
		-- corner, as its numbers are (the shell keeps itself inside the safe
		-- area above). On a gui a device insets (an iPad's top, Studio's
		-- emulator) it sat the insets right and down and ran off the far
		-- edge. A desktop window has no insets: nothing moves there.
		if not self._debugVp and sg then
			local go = Screen.guiOrigin(sg)
			self.canvas.Position = UDim2.fromOffset(-go.X, -go.Y)
		end
	end
	self._shellPos = UDim2.fromOffset(c.shellX, c.shellY)
	self.shell.Position = self._shellPos
	self.shell.Size = UDim2.fromOffset(c.shellW, c.shellH)
	if c.mode ~= self.mode then
		self.mode = c.mode
		self.posView = false
	end
	self:_relayout()
end

--[[
	PHONE: where the message line lives. In the header there is no room for
	it beside the clock and the money on a phone, so it becomes a pill over
	the chart's OHLC strip, shown only while there is something to say (the
	refusals: NEED $X · HAVE $Y, MARKET CLOSED). Off a phone it goes back to
	the header exactly as it was.
]]
function Terminal:_placeMessage(phone: boolean)
	if phone and not self.msgPill then
		local pill = box(self.chart, UDim2.new(1, 0, 0, 28), UDim2.fromOffset(0, HEAD_H + 1), C.BG, 8)
		pill.Name = "MessagePill"
		pill.BackgroundTransparency = 0.08
		pill.ZIndex = 15
		pill.Visible = false
		Theme.stroke(pill, C.EDGE)
		self.msgPill = pill
	end
	if phone then
		self.hdrMsg.Parent = self.msgPill
		self.hdrMsg.Position = UDim2.fromScale(0.03, 0.12)
		self.hdrMsg.Size = UDim2.fromScale(0.94, 0.76)
		self.hdrMsg.Visible = true
	elseif self.hdrMsg.Parent ~= self.hdr then
		self.hdrMsg.Parent = self.hdr
	end
	self:_syncMessagePill()
end

-- ONE HUD (2026-10-14): the phone list's fade, while there is more below
function Terminal:_syncRailFade()
	local f = self.railFade
	if not f then return end
	local sc = self.railScroll
	local more = sc.CanvasPosition.Y + sc.AbsoluteWindowSize.Y < sc.AbsoluteCanvasSize.Y - 2
	f.Visible = self._railFadeOn == true and more
end

function Terminal:_syncMessagePill()
	if self.msgPill then
		self.msgPill.Visible = self._phone == true and self.hdrMsg.Text ~= ""
	end
end

--[[
	PHONE: the header, inside Roblox's top strip. `hw` is its inner width and
	`ih` its inner height (logical). Right to left: CLOSE (a thumb wide, the
	strip's height), the BANK, then QUOTA if it fits; left to right: the
	clock, then DAY if it fits. The phase line has no room and goes.
]]
function Terminal:_layoutPhoneHeader(hw: number, ih: number)
	-- ONE HUD (2026-10-14): the header spans the chart column only now, so
	-- CLOSE is 80 (64 real, still over a thumb) and the gaps 8 (were 92, 10)
	local closeW, bankW, quotaW, clkW, dayW, gap = 80, 132, 116, 92, 72, 8
	self.hdrPhase.Visible = false
	self.hdrPhaseSub.Visible = false
	self.closeBtn.Size = UDim2.new(0, closeW, 1, 0)
	self.closeBtn.Position = UDim2.fromOffset(hw - closeW, 0)

	local capH = math.floor(ih * 0.38)
	local valH = ih - capH - 1
	local bankX = hw - closeW - 14 - bankW
	self.hdrBankCap.Position = UDim2.fromOffset(bankX, 0)
	self.hdrBankCap.Size = UDim2.fromOffset(bankW, capH)
	self.hdrBank.Position = UDim2.fromOffset(bankX, capH + 1)
	self.hdrBank.Size = UDim2.fromOffset(bankW, valH)

	-- what is left of the bank, and who gets it: the clock always, then
	-- QUOTA (the target the day is played against), then DAY
	local room = bankX - gap
	local showQuota = room >= clkW + gap + quotaW
	local showDay = room >= clkW + gap + (if showQuota then quotaW + gap else 0) + dayW + 8
	local x = 0
	self.dayBox.Visible = showDay
	if showDay then
		self.dayBox.Position = UDim2.fromOffset(0, 0)
		self.dayBox.Size = UDim2.new(0, dayW, 1, 0)
		x = dayW + 8
	end
	self.clkBox.Position = UDim2.fromOffset(x, 0)
	self.clkBox.Size = UDim2.new(0, clkW, 1, 0)
	self.hdrQuotaCap.Visible = showQuota
	self.hdrQuota.Visible = showQuota
	local quotaX = bankX - gap - quotaW
	self.hdrQuotaCap.Position = UDim2.fromOffset(quotaX, 0)
	self.hdrQuotaCap.Size = UDim2.fromOffset(quotaW, capH)
	self.hdrQuota.Position = UDim2.fromOffset(quotaX, capH + 1)
	self.hdrQuota.Size = UDim2.fromOffset(quotaW, valH)
end

-- ───────────────────────────────────────────────────────────────────
-- relayout — every logical height, per layout mode
-- ───────────────────────────────────────────────────────────────────
function Terminal:_relayout()
	local c = self.canvasInfo
	if not c then return end
	local mode = self.mode
	local wide, narrow = (mode == "wide"), (mode == "narrow")
	local docked = wide

	-- Logical pixels now (the canvas scales). Kept as functions so the
	-- arithmetic below reads the way it always has.
	self._scale = 1
	local function px(n: number): number
		return math.floor(n + 0.5)
	end
	local pxT = px

	local IW = c.shellW - 2 * G
	local IH = c.shellH - 2 * G
	-- PHONE (2026-10-11): TerminalLayout's landscape-phone path; see there.
	-- Everything it changes is set back below when it is off, so a desktop
	-- window lays out exactly as before.
	local phone = c.phone == true
	local touch = c.touch or 55
	self._phone = phone
	local topH = if phone then (c.hdrH or 56) else px(TOP_H)

	-- positions band ------------------------------------------------
	local warnH, tabH, capH, padH = POS_WARN, POS_TAB, POS_CAP, POS_PAD
	local rowH = POS_ROW
	local posFixed = padH * 2 + warnH + 6 + tabH + 8 + capH + 4
	if phone then
		warnH, tabH, capH, padH = 22, touch, 0, 4
		posFixed = TerminalLayout.PHONE_POS_FIXED + touch
	end
	local posH = posFixed + MAX_POS * rowH

	-- header ---------------------------------------------------------
	local hdrLeft = if phone then (c.hdrLeft or 0) else 0
	-- ONE HUD (2026-10-14): on a phone the MARKETS list runs up beside the
	-- header, so the header spans the chart column only
	local railUp = TerminalLayout.railUp(c)
	local hdrW = if railUp then TerminalLayout.phoneSplit(IW, G, touch) else IW
	self.hdr.Position = UDim2.fromOffset(hdrLeft, 0)
	self.hdr.Size = if railUp then UDim2.fromOffset(hdrW, topH) else UDim2.new(1, -hdrLeft, 0, topH)
	self.dayBox.Visible = true
	self:_placeMessage(phone)
	if phone then
		self:_layoutPhoneHeader(hdrW - hdrLeft - 18, topH - 18)
	else
		local dayW = narrow and 84 or 98
		local clkW = narrow and 104 or 116
		self.dayBox.Position = UDim2.fromOffset(0, 0)
		self.dayBox.Size = UDim2.new(0, dayW, 1, 0)
		self.clkBox.Size = UDim2.new(0, clkW, 1, 0)
		self.clkBox.Position = UDim2.fromOffset(dayW + 8, 0)
		local hx = dayW + 8 + clkW + 10
		self.hdrPhase.Visible = not narrow
		self.hdrPhaseSub.Visible = not narrow
		self.hdrPhase.Position = UDim2.fromOffset(hx, 6)
		self.hdrPhase.Size = UDim2.new(0, 170, 0, 23)
		self.hdrPhaseSub.Position = UDim2.fromOffset(hx, 29)
		self.hdrPhaseSub.Size = UDim2.new(0, 170, 0, 17)
		local hw = IW - 18 -- the header's own padding is 9 a side
		local closeW = narrow and 84 or 104
		self.closeBtn.Size = UDim2.fromOffset(closeW, 32)
		self.closeBtn.Position = UDim2.new(1, -closeW, 0.5, -16)
		local bankW = narrow and 150 or 196
		local bankX = hw - closeW - 18 - bankW
		self.hdrBankCap.Position = UDim2.fromOffset(bankX, 1)
		self.hdrBankCap.Size = UDim2.fromOffset(bankW, 17)
		self.hdrBank.Position = UDim2.fromOffset(bankX, 19)
		self.hdrBank.Size = UDim2.fromOffset(bankW, 27)
		local quotaW = 150
		local quotaX = bankX - 10 - quotaW
		self.hdrQuotaCap.Visible = not narrow
		self.hdrQuota.Visible = not narrow
		self.hdrQuotaCap.Position = UDim2.fromOffset(quotaX, 1)
		self.hdrQuotaCap.Size = UDim2.fromOffset(quotaW, 17)
		self.hdrQuota.Position = UDim2.fromOffset(quotaX, 19)
		self.hdrQuota.Size = UDim2.fromOffset(quotaW, 27)
		-- the message line gets whatever is between the phase and the money,
		-- so a long refusal cannot run under QUOTA (it could, at 1366)
		local msgX = narrow and hx or (hx + 180)
		local msgR = narrow and (bankX - 10) or (quotaX - 10)
		self.hdrMsg.Position = UDim2.fromOffset(msgX, 11)
		self.hdrMsg.Size = UDim2.fromOffset(math.max(msgR - msgX, 0), 24)
		self.hdrMsg.Visible = msgR - msgX >= 80
	end

	-- body -----------------------------------------------------------
	local bodyY = topH + G
	local bodyH = IH - bodyY - (docked and (posH + G) or 0)
	self.body.Position = UDim2.fromOffset(0, bodyY)
	self.body.Size = UDim2.new(1, 0, 0, bodyH)

	local chartW, chartH, chartX, chartY
	if phone then
		local cwPx = TerminalLayout.phoneSplit(IW, G, touch)
		local cw = (cwPx + G / 2) / math.max(IW, 1)
		chartW, chartH = cwPx, bodyH
		chartX, chartY = 0, 0
		self.chart.Size = UDim2.new(cw, -G / 2, 1, 0)
		self.chart.Position = UDim2.fromOffset(0, 0)
		-- ONE HUD (2026-10-14): up beside the header (railUp)
		local up = if railUp then topH + G else 0
		self.rightCol.Size = UDim2.new(1 - cw, -G / 2, 1, up)
		self.rightCol.Position = UDim2.new(cw, G / 2, 0, -up)
	elseif narrow then
		local split = 0.52
		chartW, chartH = IW, math.floor(bodyH * split - G / 2)
		chartX, chartY = 0, 0
		self.chart.Size = UDim2.new(1, 0, split, -G / 2)
		self.chart.Position = UDim2.fromOffset(0, 0)
		self.rightCol.Size = UDim2.new(1, 0, 1 - split, -G / 2)
		self.rightCol.Position = UDim2.new(0, 0, split, G / 2)
	else
		local cw = wide and 0.66 or 0.62
		chartW, chartH = math.floor(IW * cw - G / 2), bodyH
		chartX, chartY = 0, 0
		self.chart.Size = UDim2.new(cw, -G / 2, 1, 0)
		self.chart.Position = UDim2.fromOffset(0, 0)
		self.rightCol.Size = UDim2.new(1 - cw, -G / 2, 1, docked and (posH + G) or 0)
		self.rightCol.Position = UDim2.new(cw, G / 2, 0, 0)
	end
	self._chartRect = { x = chartX, y = bodyY + chartY, w = chartW, h = chartH }

	-- right column ---------------------------------------------------
	self.sess.Visible = wide
	if phone then
		-- the order funnel gets the height it needs at thumb size; the rail
		-- takes what is left and scrolls (TerminalLayout.phoneOrderH)
		-- ONE HUD (2026-10-14): PHONE_RAIL.sep between them, not G
		local orderH = TerminalLayout.phoneOrderH(touch)
		self.rail.Size = UDim2.new(1, 0, 1, -(orderH + TerminalLayout.PHONE_RAIL.sep))
		self.rail.Position = UDim2.fromOffset(0, 0)
		self.order.Size = UDim2.new(1, 0, 0, orderH)
		self.order.Position = UDim2.new(0, 0, 1, -orderH)
	elseif wide then
		self.rail.Size = UDim2.new(1, 0, 0.37, -6)
		self.rail.Position = UDim2.fromOffset(0, 0)
		self.order.Size = UDim2.new(1, 0, 0.48, -10)
		self.order.Position = UDim2.new(0, 0, 0.37, 4)
		self.sess.Size = UDim2.new(1, 0, 0.15, 0)
		self.sess.Position = UDim2.fromScale(0, 0.85)
	elseif narrow then
		self.rail.Size = UDim2.new(0.44, -G / 2, 1, 0)
		self.rail.Position = UDim2.fromOffset(0, 0)
		self.order.Size = UDim2.new(0.56, -G / 2, 1, 0)
		self.order.Position = UDim2.new(0.44, G / 2, 0, 0)
	else
		self.rail.Size = UDim2.new(1, 0, 0.36, -6)
		self.rail.Position = UDim2.fromOffset(0, 0)
		self.order.Size = UDim2.new(1, 0, 0.64, -4)
		self.order.Position = UDim2.new(0, 0, 0.36, 4)
	end
	-- ONE HUD (2026-10-14): the ticket's own padding is PHONE_ORDER.pad on a
	-- phone (5, was 8 like everywhere), so its thumb rows stay a full TOUCH
	local orderPad = self.order:FindFirstChildOfClass("UIPadding")
	if orderPad then
		local u = UDim.new(0, if phone then TerminalLayout.PHONE_ORDER.pad else 8)
		orderPad.PaddingTop, orderPad.PaddingBottom, orderPad.PaddingLeft, orderPad.PaddingRight = u, u, u, u
	end
	self:_layoutOrder(not wide, if phone then touch else nil)

	-- chart ----------------------------------------------------------
	local headH, axisW = HEAD_H, AXIS_W
	local showMeta = wide or (narrow and chartH >= 380)
	local timeH = TIME_H
	local volH = self.volOn and VOL_H or 0
	local metaH = showMeta and META_H or 0
	-- PHONE: on a narrow chart (a 667-wide phone) the O H L C V strip has 7 px
	-- captions; it goes and the candles get the height
	-- MOBILE HUD v2 verify (2026-10-14): and under 380 REAL px wide, where its
	-- numbers drop under the 11 px floor (667x375 with no notch: 342 px drew
	-- 8.8 px; 844x390 draws 383-400 px at 11)
	local hideOhlc = phone and (chartW < 420 or chartW * (tonumber(c.scale) or 1) < 380)
	-- (8, not 0: the top price-axis label hangs 8 above the plot and would
	-- touch the change line)
	local ohlcH = if hideOhlc then 8 else OHLC_H
	-- the long name gives its place to the toggle when there is one
	self.cName.Visible = docked
	self.cName.Position = UDim2.fromOffset(96, 8)
	self.cName.Size = UDim2.fromOffset(math.clamp(chartW - 2 * G - 96 - 250, 60, 320), 20)
	-- PHONE: id box, a thumb-tall CHART | POSITIONS toggle, then the price in
	-- whatever is left (the axis badge carries the live price too)
	local headIn = chartW - 2 * G
	-- REAL DEVICE (2026-10-21), her phone (17.png): the BTC chip was 64x36
	-- beside two thumb-tall tabs. On a phone it is a thumb tall too, as wide
	-- as CHART, and in the MARKETS list's style (_styleIdBox)
	local idW = if phone then 80 else 86
	local priceW = if phone then math.clamp(math.floor(headIn * 0.30), 84, 200) else 240
	self._phoneHead = if phone then { idW = idW, priceW = priceW, tw = headIn - idW - priceW - 12 } else nil
	self.cIdBox.Size = UDim2.fromOffset(idW, if phone then touch else 28)
	self.cIdBox.Position = UDim2.fromOffset(0, 0)
	self._idPhone = phone
	self:_styleIdBox()
	self.cPrice.Size = UDim2.new(0, priceW, 0, 32)
	self.cPrice.Position = UDim2.new(1, -priceW, 0, 0)
	self.cChg.Size = UDim2.new(0, priceW, 0, 20)
	self.cChg.Position = UDim2.new(1, -priceW, 0, 34)
	-- the legend chips' period and dismiss buttons are 15 px on a phone,
	-- too small for a thumb and right where the plot is panned; the line
	-- and its period still draw, so the chips go
	self.smaChip.Visible = not phone
	self.volChip.Visible = not phone

	self.metaRow.Visible = showMeta
	self.metaRow.Size = UDim2.new(1, 0, 0, META_H)
	self.metaRow.Position = UDim2.fromOffset(0, headH)
	self.ohlcRow.Size = UDim2.new(1, 0, 0, ohlcH)
	self.ohlcRow.Position = UDim2.fromOffset(0, headH + (showMeta and (metaH + 3) or 0))

	local plotTop = headH + (showMeta and (metaH + 3) or 0) + ohlcH + (if hideOhlc then 0 else 3)
	self.well.Position = UDim2.fromOffset(-6, plotTop - 6)
	self.well.Size = UDim2.new(1, 12, 1, -(plotTop - 6) + 6)
	self.plot.Size = UDim2.new(1, -axisW, 1, -(plotTop + timeH + volH + 6))
	self.plot.Position = UDim2.fromOffset(0, plotTop)
	self._plotH = chartH - 2 * G - (plotTop + timeH + volH + 6)
	for i = 0, 4 do
		self.axisLbl[i].Size = UDim2.new(0, axisW - 8, 0, 20)
		self.axisLbl[i].Position = UDim2.new(1, 8, i / 4, -8)
	end

	self.priceBadge.Size = UDim2.new(0, axisW - 6, 0, 22)
	self.priceBadge.Position = UDim2.new(1, 6, 0, 0)
	self.cdBadge.Size = UDim2.new(0, axisW - 18, 0, 20)
	-- the legend chips sit side by side when the plot is wide enough, else
	-- stacked; never over the price axis
	local plotW = chartW - 2 * G - axisW
	self.smaChip.Size = UDim2.fromOffset(math.min(250, plotW - 12), 28)
	self.smaChip.Position = UDim2.fromOffset(6, 6)
	if plotW >= 250 + 176 + 24 then
		self.volChip.Position = UDim2.fromOffset(262, 6)
	else
		self.volChip.Position = UDim2.fromOffset(6, 40)
	end
	self.volChip.Size = UDim2.fromOffset(176, 28)

	self.volHolder.Visible = self.volOn
	self.volHolder.Size = UDim2.new(1, -axisW, 0, VOL_H)
	self.volHolder.Position = UDim2.new(0, 0, 1, -(timeH + VOL_H))
	self.volCap.Size = UDim2.fromOffset(48, 20)
	self.volMaxCap.Position = UDim2.fromOffset(50, 0)
	self.volMaxCap.Size = UDim2.fromOffset(48, 20)
	self.volMax.Position = UDim2.fromOffset(100, 0)
	self.volMax.Size = UDim2.fromOffset(90, 20)
	self.timeHolder.Size = UDim2.new(1, -axisW, 0, timeH)
	self.timeHolder.Position = UDim2.new(0, 0, 1, -timeH)

	-- rail -----------------------------------------------------------
	-- The pinned focus card is the frame-05 signature; on a short or thin
	-- canvas the chart's own header already names the asset, so the rows get
	-- its height instead.
	local focusH = wide and RAIL_FOCUS or 0
	self.focusCard.Visible = wide
	-- PHONE: rows a little taller (a hitPad takes them to a thumb), so two
	-- and a bit show above the order funnel and the rest scroll
	-- ONE HUD (2026-10-14): a slimmer frame on a phone (TerminalLayout.
	-- PHONE_RAIL), a wider scrollbar and a fade over the cut-off row, so the
	-- list reads as "scroll for more"
	local PR = TerminalLayout.PHONE_RAIL
	local capTxtH, railRow = 20, if phone then PR.row else RAIL_ROW
	if phone then capTxtH = PR.cap end
	local railPad = self.rail:FindFirstChildOfClass("UIPadding")
	if railPad then
		local u = UDim.new(0, if phone then PR.pad else 8)
		railPad.PaddingTop, railPad.PaddingBottom, railPad.PaddingLeft, railPad.PaddingRight = u, u, u, u
	end
	self.focusCard.Size = UDim2.new(1, 0, 0, RAIL_FOCUS)
	local capY = wide and (focusH + 5) or 0
	self.railCap.Position = UDim2.fromOffset(2, capY)
	self.railCap.Size = UDim2.new(0.5, 0, 0, capTxtH)
	self.railCapCount.Position = UDim2.new(0.5, 0, 0, capY)
	self.railCapCount.Size = UDim2.new(0.5, -2, 0, capTxtH)
	local scTop = capY + capTxtH + (if phone then PR.gap else 4)
	self.railScroll.Position = UDim2.fromOffset(0, scTop)
	self.railScroll.Size = UDim2.new(1, 0, 1, -scTop)
	self.railScroll.ScrollBarThickness = if phone then 6 else 4
	self.railScroll.ScrollBarImageTransparency = if phone then 0 else 0.25
	if phone and not self.railFade then
		local f = Instance.new("Frame")
		f.Name = "ScrollFade"
		f.BackgroundColor3 = C.PANEL
		f.BorderSizePixel = 0
		f.AnchorPoint = Vector2.new(0, 1)
		f.ZIndex = 9
		f.Active = false
		local g = Instance.new("UIGradient")
		g.Rotation = 90
		g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.15) })
		g.Parent = f
		f.Parent = self.rail
		self.railFade = f
		-- gone once the list is scrolled to its end
		for _, prop in ipairs({ "CanvasPosition", "AbsoluteWindowSize", "AbsoluteCanvasSize" }) do
			self.railScroll:GetPropertyChangedSignal(prop):Connect(function()
				self:_syncRailFade()
			end)
		end
	end
	if self.railFade then
		-- the bottom 40% of a row, left of the scrollbar
		self._railFadeOn = phone
		self.railFade.Position = UDim2.fromScale(0, 1)
		self.railFade.Size = UDim2.new(1, -10, 0, math.floor(railRow * 0.4))
		self:_syncRailFade()
	end
	-- The UNLISTED divider takes a row's worth of space out of the scroller.
	local gap = 26
	self.railScroll.CanvasSize = UDim2.fromOffset(0, N_ASSETS * railRow + (self.shadyFirst and gap or 0) + 4)
	if self.shadyDivider and self.shadyFirst then
		local top = (self.shadyFirst - 1) * railRow
		self.shadyDivider.Position = UDim2.fromOffset(4, top + 3)
		self.shadyDivider.Size = UDim2.new(1, -6, 0, 22)
		self.shadyHair.Position = UDim2.fromOffset(4, top + 23)
	end
	for i, r in ipairs(self.rows) do
		r.frame.Size = UDim2.new(1, -6, 0, railRow - 4)
		r.frame.Position = UDim2.fromOffset(0, (i - 1) * railRow + (r.shady and gap or 0))
		r.tick.Size = UDim2.new(0, 76, 1, -8)
		r.tick.Position = UDim2.fromOffset(5, 4)
		r.price.Position = UDim2.new(0, 88, 0.16, 0)
	end
	self._sparkDirty = true

	-- positions ------------------------------------------------------
	-- WIDE: docked under the chart, the right column running the full height
	-- beside it. COMPACT / NARROW: laid over the chart below its header row,
	-- shown when the POSITIONS tab is on.
	local overlayY, overlayH = 0, 0
	if docked then
		self.pos.Size = UDim2.new(0.66, -G / 2, 0, posH)
		self.pos.Position = UDim2.new(0, 0, 1, -posH)
		self.pos.Visible = true
		self.posToggle.Visible = false
		self.chart.Visible = true
		self.posView = false
	else
		-- PHONE: the chart's head is a thumb tall, so the panel starts lower
		local headUsed = if phone then 56 else 46
		overlayY = bodyY + chartY + G + headUsed
		overlayH = chartH - G - headUsed
		-- rows give up height before the panel overflows the chart
		if phone then
			-- MOBILE HUD (2026-10-14): under Roblox's buttons the chart is
			-- shorter; rows give height down to PHONE_ROW_FLOOR before the
			-- panel overflows (TerminalLayout.phoneRowMin)
			local fit = math.floor((overlayH - posFixed) / MAX_POS)
			rowH = math.clamp(fit, TerminalLayout.phoneRowMin(fit), touch)
		else
			rowH = math.clamp(math.floor((overlayH - posFixed) / MAX_POS), 24, POS_ROW)
		end
		posH = posFixed + MAX_POS * rowH
		self.pos.Size = UDim2.fromOffset(chartW, math.min(posH, overlayH))
		self.pos.Position = UDim2.fromOffset(chartX, overlayY)
		self.pos.Visible = self.posView
		self.posToggle.Visible = true
		if phone and self._phoneHead then
			local ph = self._phoneHead
			self.posToggle.Position = UDim2.fromOffset(chartX + G + ph.idW + 6, bodyY + chartY + G)
			self.posToggle.Size = UDim2.fromOffset(math.max(ph.tw, 120), touch)
			self.chartTab.Size = UDim2.fromScale(0.40, 1)
			self.posTab.Size = UDim2.fromScale(0.58, 1)
			self.posTab.Position = UDim2.fromScale(0.42, 0)
		else
			self.chartTab.Size = UDim2.fromScale(0.34, 1)
			self.posTab.Size = UDim2.fromScale(0.64, 1)
			self.posTab.Position = UDim2.fromScale(0.36, 0)
			local tx = chartX + G + 96
			local tw = math.clamp(chartW - 2 * G - 96 - 248, 160, 300)
			self.posToggle.Position = UDim2.fromOffset(tx, bodyY + chartY + G)
			self.posToggle.Size = UDim2.fromOffset(tw, 30)
		end
		-- the plot and its furniture stay put under the panel; only the
		-- candles are hidden, so the header (price, change) keeps reading
		self.plot.Visible = not self.posView
		self.volHolder.Visible = self.volOn and not self.posView
		self.timeHolder.Visible = not self.posView
		self.ohlcRow.Visible = not self.posView and not hideOhlc
		self.metaRow.Visible = showMeta and not self.posView
	end
	if docked then
		self.plot.Visible = true
		self.timeHolder.Visible = true
		self.ohlcRow.Visible = true
	end
	self._posRect = { y = docked and (bodyY + bodyH + G) or overlayY, h = posH }
	self.warnBar.Size = UDim2.new(1, 0, 0, warnH)
	local posPad = self.pos:FindFirstChildOfClass("UIPadding")
	if posPad then
		local pp = UDim.new(0, padH)
		posPad.PaddingTop, posPad.PaddingBottom, posPad.PaddingLeft, posPad.PaddingRight = pp, pp, pp, pp
	end

	-- PHONE: thumb-tall tabs, no caption row (the rows say what they are),
	-- CLOSE the full height of a row; everything Scale of the panel's width
	local tabY = warnH + (if phone then 4 else 6)
	self.tabBar.Position = UDim2.fromOffset(0, tabY)
	self.tabBar.Size = UDim2.new(1, 0, 0, tabH)
	self.closeAllCap.MaxTextSize = if phone then 20 else 1000
	if phone then
		self.openTab.Size = UDim2.new(0.3, 0, 1, 0)
		self.closedTab.Size = UDim2.new(0.32, 0, 1, 0)
		self.closedTab.Position = UDim2.fromScale(0.315, 0)
		self.closeAllBtn.Size = UDim2.new(0.33, 0, 1, 0)
		self.closeAllBtn.Position = UDim2.fromScale(0.67, 0)
	else
		self.openTab.Size = UDim2.fromOffset(128, tabH)
		self.closedTab.Size = UDim2.fromOffset(140, tabH)
		self.closedTab.Position = UDim2.fromOffset(136, 0)
		self.closeAllBtn.Size = UDim2.fromOffset(124, tabH - 4)
		self.closeAllBtn.Position = UDim2.new(1, -124, 0, 2)
	end

	local capRowY = tabY + tabH + (if phone then 4 else 8)
	self.capBar.Visible = not phone
	self.capBar.Position = UDim2.fromOffset(0, capRowY)
	self.capBar.Size = UDim2.new(1, 0, 0, capH)
	self.capRow.Size = UDim2.new(0.66, 0, 1, -8)
	self.capRow.Position = UDim2.fromOffset(12, 4)
	self.capRight.Size = UDim2.new(0, 120, 1, -8)
	self.capRight.Position = UDim2.new(0.68, 0, 0, 4)

	local rowsY = capRowY + capH + (if phone then 0 else 4)
	for i, r in ipairs(self.posRows) do
		r.frame.Position = UDim2.fromOffset(0, rowsY + (i - 1) * rowH)
		r.pad.Parent = if phone then r.button else nil
		if phone then
			r.frame.Size = UDim2.new(1, 0, 0, rowH - 4)
			r.text.Size = UDim2.new(0.44, -8, 0.6, 0)
			r.text.Position = UDim2.new(0, 8, 0.2, 0)
			r.pnl.Size = UDim2.new(0.24, 0, 0.6, 0)
			r.pnl.Position = UDim2.fromScale(0.44, 0.2)
			r.track.Visible = false
			r.button.Size = UDim2.fromScale(0.3, 1)
			r.button.Position = UDim2.fromScale(0.7, 0)
		else
			r.frame.Size = UDim2.new(1, 0, 0, rowH - 5)
			r.text.Size = UDim2.new(0.60, 0, 1, -10)
			r.text.Position = UDim2.fromOffset(12, 5)
			r.pnl.Size = UDim2.new(0, 120, 1, -10)
			r.pnl.Position = UDim2.new(0.68, 0, 0, 5)
			r.track.Size = UDim2.fromOffset(84, 6)
			r.track.Position = UDim2.new(0.82, 0, 0.5, -3)
			r.button.Size = UDim2.new(0, 84, 1, -10)
			r.button.Position = UDim2.new(1, -90, 0, 5)
		end
	end

	self.emptyBox.Position = UDim2.fromOffset(0, rowsY)
	self.emptyBox.Size = UDim2.new(1, 0, 0, MAX_POS * rowH)
	self.emptyTitle.Size = UDim2.new(1, 0, 0, 26)
	self.emptyTitle.Position = UDim2.fromOffset(0, 10)
	self.emptyBody.Size = UDim2.new(0.80, 0, 0, MAX_POS * rowH - 44)
	self.emptyBody.Position = UDim2.new(0.10, 0, 0, 40)
end

-- ───────────────────────────────────────────────────────────────────
-- trade splash (frame 05: sunburst + TRADE CLOSED + amount + percent)
-- ───────────────────────────────────────────────────────────────────
function Terminal:_buildSplash()
	local s = Theme.group(self.chart, "Splash")
	s.Size = UDim2.fromScale(1, 0.56)
	s.Position = UDim2.fromScale(0, 0.20)
	s.Visible = false
	s.ZIndex = 20
	self.splash = s

	-- The owner, 2026-10-01: a win showed two bursts (this image AND a
	-- sunburst of 14 rotated gold strips); "only use the one with the image
	-- ID and make it spin". So the strips are gone, and the image turns slowly
	-- behind the numbers for as long as the splash is up (see splashResult).
	local ht = Instance.new("ImageLabel")
	ht.Name = "Halftone"
	ht.BackgroundTransparency = 1
	ht.Image = WIN_HALFTONE
	ht.Visible = HAS_HALFTONE -- PRELIVE (2026-10-22): no id, no burst
	ht.ImageColor3 = C.UP
	ht.ImageTransparency = 1
	ht.ScaleType = Enum.ScaleType.Fit
	ht.AnchorPoint = Vector2.new(0.5, 0.5)
	ht.Position = UDim2.fromScale(0.5, 0.5)
	ht.Size = UDim2.fromScale(0.9, 1.5)
	ht.ZIndex = 21
	-- square, so it keeps its size as it turns
	local htAspect = Instance.new("UIAspectRatioConstraint")
	htAspect.AspectRatio = 1
	htAspect.Parent = ht
	ht.Parent = s
	self.halftone = ht
	local htScale = Instance.new("UIScale")
	htScale.Parent = ht
	self.halftoneScale = htScale

	self.splashTitle = lbl(s, "big", UDim2.fromScale(1, 0.26), UDim2.fromScale(0, 0), C.ACCENT, Enum.TextXAlignment.Center)
	self.splashAmt = lbl(s, "num", UDim2.fromScale(1, 0.44), UDim2.fromScale(0, 0.27), C.UP, Enum.TextXAlignment.Center)
	self.splashPct = lbl(s, "num", UDim2.fromScale(1, 0.20), UDim2.fromScale(0, 0.74), C.UP, Enum.TextXAlignment.Center)
	for _, o in ipairs({ self.splashTitle, self.splashAmt, self.splashPct }) do
		o.ZIndex = 22
	end
end

--[[
	Show a finished trade and log it for the CLOSED tab.

	`info` is optional and is only ever read for display — if a caller one day
	has the asset and side to hand it can pass `{ asset = "BTC", side = 1 }` and
	the log will show them. Nothing is invented when it is absent.
]]
function Terminal:splashResult(net: number, pct: number, liquidated: boolean?, info: any?)
	net = tonumber(net) or 0
	pct = tonumber(pct) or 0
	local good = net >= 0

	table.insert(self.closedLog, 1, {
		net = net,
		pct = pct,
		liquidated = liquidated and true or false,
		at = os.clock(),
		asset = (type(info) == "table" and info.asset) and tostring(info.asset) or nil,
	})
	while #self.closedLog > CLOSED_LOG_LEN do
		table.remove(self.closedLog)
	end

	self.splashTitle.Text = liquidated and "LIQUIDATED" or "TRADE CLOSED"
	self.splashTitle.TextColor3 = liquidated and C.DOWN or C.ACCENT
	self.splashAmt.Text = (net >= 0 and "+" or "-") .. Format.moneyShort(math.abs(net))
	self.splashAmt.TextColor3 = good and C.UP or C.DOWN
	self.splashPct.Text = Format.pct(pct / 100, 0)
	self.splashPct.TextColor3 = good and C.UP or C.DOWN

	self._splashToken += 1
	local mine = self._splashToken

	self.splash.Visible = true
	for _, o in ipairs({ self.splashTitle, self.splashAmt, self.splashPct }) do
		o.TextTransparency = 0
	end
	-- the money burst: pops in past full size and settles, and turns slowly
	-- while it is up; wins only
	local won = good and not liquidated and net > 0 and HAS_HALFTONE -- PRELIVE (2026-10-22)
	self.halftone.ImageTransparency = won and WIN_HALFTONE_T or 1
	if self._htSpin then self._htSpin:Cancel() end
	if won then
		self.halftoneScale.Scale = 0.6
		TweenSnap.create(self.halftoneScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		self.halftone.Rotation = 0
		self._htSpin = TweenSnap.create(self.halftone,
			TweenInfo.new(WIN_HALFTONE_SPIN, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), { Rotation = 360 })
		self._htSpin:Play()
	end

	task.delay(SPLASH_HOLD, function()
		if self._splashToken ~= mine then return end
		local info2 = TweenInfo.new(SPLASH_FADE, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		for _, o in ipairs({ self.splashTitle, self.splashAmt, self.splashPct }) do
			TweenSnap.create(o, info2, { TextTransparency = 1 }):Play()
		end
		TweenSnap.create(self.halftone, info2, { ImageTransparency = 1 }):Play()
		task.delay(SPLASH_FADE + 0.05, function()
			if self._splashToken == mine then
				self.splash.Visible = false
				if self._htSpin then self._htSpin:Cancel() end
			end
		end)
	end)
end

-- ───────────────────────────────────────────────────────────────────
-- public surface
-- ───────────────────────────────────────────────────────────────────
-- Only the demo terminal is ever torn down; the desk one lives for the session.
function Terminal:destroy()
	if self._bugConn then self._bugConn:Disconnect() end
	for _, c in ipairs(self._conns or {}) do c:Disconnect() end
	if current == self then current = nil end
	self.scrim:Destroy()
end

function Terminal:setCallbacks(cb: { [string]: any })
	for k, v in pairs(cb) do
		self.cb[k] = v
	end
end

function Terminal:isVisible(): boolean
	return self.visible
end

function Terminal:setVisible(v: boolean)
	if self.visible == v then return end
	self.visible = v
	self.scrim.Visible = v
	-- MOBILE HUD (2026-10-14): jump and the thumbstick go while the desk
	-- terminal is open, however it was opened (not the tutorial's demo)
	if current == self then setTouchControls(v) end
	if v then
		-- everything eases on screens (§5)
		-- the canvas may have changed while we were shut (a resized window,
		-- a new interface scale), so fit it first, then ease in from 2% lower
		self:_applyCanvas()
		local home = self._shellPos or self.shell.Position
		self.shell.Position = home + UDim2.fromOffset(0, math.floor((self.canvasInfo and self.canvasInfo.h or 768) * 0.02))
		TweenSnap.create(self.shell, Theme.TWEEN.BASE, { Position = home }):Play()
		self._lastDraw = 0 -- force an immediate redraw on open
		self._sparkAt = 0
		-- S4: a pad lands on LONG; the D-pad walks the rest
		InputHints.focus(self.shell, function() return self.longBtn end)
	else
		InputHints.unfocus(self.shell)
		if self.cutin then self.cutin.Visible = false end
	end
	-- ONE HUD (2026-10-15): the HUD steps aside while the desk terminal is
	-- open and the pop-up slot pauses (HudQueue.setTerminalOpen); the
	-- tutorial's demo terminal never tells it
	if current == self then HudQueue.setTerminalOpen(v) end
end

--[[
	ONE HUD (2026-10-15): a cut-in (arrest, liquidation) while the terminal
	is open, as a slim line across the header (the mock's note), instead of
	the full cut-in drawn on the overlay under the terminal. HudQueue drives
	it: `cutinLine` returns a token, `clearCutinLine(token)` takes the line
	down only if it is still that one. Its size is in Scale of the header
	(Config.MOBILE_HUD.CUTIN_LINE.H); CLOSE stays uncovered.
]]
function Terminal:cutinLine(text: string, tone: string?): number
	local L = (HudZones.cfg().CUTIN_LINE or {}) :: any
	local line = self.cutin
	if not line then
		local f = Instance.new("Frame")
		f.Name = "CutinLine"
		f.BorderSizePixel = 0
		f.AnchorPoint = Vector2.new(0, 0.5)
		f.ZIndex = 60
		f.Parent = self.hdr
		Theme.corner(f, 6)
		local t = Instance.new("TextLabel")
		t.Name = "Text"
		t.BackgroundTransparency = 1
		t.FontFace = Theme.FACE.BOLD
		t.TextColor3 = C.INK
		t.TextScaled = true
		t.TextXAlignment = Enum.TextXAlignment.Center
		t.TextTruncate = Enum.TextTruncate.AtEnd
		t.AnchorPoint = Vector2.new(0.5, 0.5)
		t.Position = UDim2.fromScale(0.5, 0.5)
		t.Size = UDim2.fromScale(0.96, 0.8)
		t.ZIndex = 61
		t.Parent = f
		local capC = Instance.new("UITextSizeConstraint")
		capC.MinTextSize = 11
		capC.MaxTextSize = tonumber(L.MAX_PX) or 22
		capC.Parent = t
		self.cutin, self.cutinText = f, t
		line = f
	end
	local f = line :: Frame
	-- the header minus CLOSE (its width is offset on both paths) and a gap
	local cb = self.closeBtn.Size
	f.Position = UDim2.fromScale(0, 0.5)
	f.Size = UDim2.new(1 - cb.X.Scale, -(cb.X.Offset + 8), tonumber(L.H) or 0.62, 0)
	local bad = tone ~= "ink"
	f.BackgroundColor3 = if bad then C.DOWN else C.PANEL
	f.BackgroundTransparency = 0
	self.cutinText.Text = text
	f.Visible = true
	-- a flash in, so it reads as news, not as part of the header
	TweenSnap.create(f, Theme.TWEEN.SLOW, { BackgroundTransparency = 0.06 }):Play()
	self._cutinTok = (self._cutinTok or 0) + 1
	return self._cutinTok
end

function Terminal:clearCutinLine(token: number?)
	if token ~= nil and token ~= self._cutinTok then return end
	if self.cutin then self.cutin.Visible = false end
end

-- Deadpan, and it stays up long enough to be read (§8).
function Terminal:setMessage(msg: string, bad: boolean?)
	self.hdrMsg.Text = msg or ""
	self.hdrMsg.TextColor3 = bad and C.DOWN or C.INK
	self._errUntil = os.clock() + 2.6
	self:_syncMessagePill()
end

function Terminal:_submit(side: number)
	local btn = (side == 1) and self.longBtn or self.shortBtn
	if not self.enabled[btn] then return end
	local fn = self.cb.onOrder
	if not fn then return end
	local asset = Config.ASSETS[self.selected]
	if not asset then return end
	fn(asset.id, side, Config.STAKE_STEPS[self.stakeIdx] or 0, Config.LEVERAGE_LADDER[self.levIdx] or 1)
end

function Terminal:_setEnabled(btn: TextButton, on: boolean)
	if self.enabled[btn] == on then return end
	self.enabled[btn] = on
	Theme.setEnabled(btn, on)
end

-- highest stake step the shared bank can actually cover; 0 means none
-- The biggest stake step you can place: paid for by the Bank AND inside the
-- position limit (stake x leverage <= MAX_NOTIONAL_MULT x Bank) at the
-- leverage currently selected. The server enforces the same rule.
--[[
	The leverage ceiling for the stake currently dialled in.

	MARGIN TIERS: the desk gives you size or leverage, never both, because a
	bigger position is harder to unwind. Asked here so the chips can go dim
	BEFORE you commit — the server enforces the same rule through the same
	Config function, but a limit you only meet as a rejection is a limit you
	learn by losing.
]]
function Terminal:_tierMax(): number
	local stake = Config.STAKE_STEPS[self.stakeIdx or 1] or 0
	return (Config :: any).maxLeverageForStake(stake)
end

function Terminal:_affordableIdx(bank: number): number
	local lev = Config.LEVERAGE_LADDER[self.levIdx or 1] or 1
	local cap = bank * ((Config :: any).MAX_NOTIONAL_MULT or math.huge)
	local best = 0
	for i, v in ipairs(Config.STAKE_STEPS) do
		if v <= bank and v * lev <= cap then best = i end
	end
	return best
end

-- ───────────────────────────────────────────────────────────────────
-- render. Safe to call every frame: it throttles itself.
-- ───────────────────────────────────────────────────────────────────
function Terminal:render(view: any)
	if not self.visible then return end
	local now = os.clock()
	if now - self._lastDraw < (1 / REDRAW_HZ) then return end
	self._lastDraw = now

	view = view or {}
	local st = view.state or {}
	local prices = view.prices or {}

	-- the whole terminal repaints when an unlisted ticker is the one selected
	local selAsset = Config.ASSETS[self.selected]
	self:_setShadySkin(selAsset ~= nil and selAsset.shady ~= nil)
	local opens = view.opens or {}
	local candles = view.candles or {}
	local working = view.working or {}

	local bank = tonumber(st.bank) or 0
	local quota = tonumber(st.quota) or 0
	local phase = tostring(st.phase or Config.PHASE.LOBBY)
	local positions = st.positions or {}

	-- the coffee run (B17): seconds left, from the server's awayUntil
	self._awayLeft = self:_awaySecondsLeft(st)

	self:_renderHeader(st, bank, quota, phase)
	self:_renderRail(prices, opens)
	self:_renderSparks(prices, candles, working)
	self:_renderOrder(st, bank, phase, positions)
	self:_renderPreview(st, prices)
	self:_renderSession(st, view)
	self:_renderPositions(positions)
	self:_renderPosToggle(st, positions)
	self:_renderAway(st)
	self:_renderChart(prices, opens, candles, working)
end

function Terminal:_renderAway(st: any)
	local left = self._awayLeft or 0
	local on = left > 0
	for _, f in ipairs(self.awayCovers or {}) do
		f.Visible = on
	end
	if on then
		local msg = string.upper(tostring(st.awayMsg or ""))
		local coffee = msg == "" or msg:find("COFFEE", 1, true) ~= nil
		self.awayTitle.Text = coffee and "GETTING COFFEE" or "AWAY FROM THE DESK"
		local secs = math.ceil(left)
		self.awayLeft.Text = ("BACK IN %d:%02d"):format(secs // 60, secs % 60)
		self.awaySide.Text = self.awayLeft.Text
	end
end

--[[
	REAL DEVICE (2026-10-21): on a phone the chart's ticker chip is drawn the
	way the MARKETS list draws the focused row's (her 17.png: a gold-FILLED
	BTC beside the list's dark one with a gold edge read as two different
	things): dark fill, a 2 px gold edge, the asset's own colour on the
	letters, the tabs' corner. Off a phone, the gold fill as before.
]]
function Terminal:_styleIdBox()
	local box, id = self.cIdBox, self.cId
	if not box or not id then return end
	local edge = box:FindFirstChild("Edge") :: UIStroke?
	local cr = box:FindFirstChildOfClass("UICorner")
	if self._idPhone then
		self._idAsset = self.selected
		box.BackgroundColor3 = C.BG
		if edge then
			edge.Color = C.ACCENT
			edge.Thickness = 2
		end
		if cr then cr.CornerRadius = UDim.new(0, 10) end
		id.TextColor3 = INK[self.selected] or C.INK
		id.Size = UDim2.fromScale(0.86, 0.5)
		id.Position = UDim2.fromScale(0.07, 0.25)
		local tc = id:FindFirstChildOfClass("UITextSizeConstraint")
		if tc then tc.MaxTextSize = 18 end -- the tabs' cap
	else
		self._idAsset = nil
		Theme.setGoldFill(box, true)
		if cr then cr.CornerRadius = UDim.new(0, 8) end
		id.TextColor3 = C.GOLD_INK
		id.Size = UDim2.fromScale(0.88, 0.62)
		id.Position = UDim2.fromScale(0.06, 0.19)
		local tc = id:FindFirstChildOfClass("UITextSizeConstraint")
		if tc then tc.MaxTextSize = 24 end
	end
end

-- The CHART | POSITIONS tabs (compact / narrow only)
function Terminal:_renderPosToggle(st: any, positions: { any })
	if not (self.posToggle and self.posToggle.Visible) then return end
	local n = #positions
	local pnl = tonumber(st.openProfit) or 0
	local label = ("POSITIONS %d"):format(n)
	-- PHONE: a narrow toggle says POS and the count, or the words come out
	-- under 11 px
	local tight = self._phone and self._phoneHead ~= nil and self._phoneHead.tw < 200
	-- REAL DEVICE (2026-10-21): her ask, POSITIONS, never POS; POSITION
	-- when the tab is tight (its text still floors at 11 px)
	if tight then
		label = ("POSITION %d"):format(n)
	elseif n > 0 then
		label ..= "  " .. Format.pnl(pnl)
	end
	self.posTab.Text = label
	local danger = self.warnBar.Visible and not self.posView
	for _, t in ipairs({ { self.chartTab, not self.posView }, { self.posTab, self.posView } }) do
		local btn, on = t[1] :: TextButton, t[2]
		btn.BackgroundColor3 = on and C.ACCENT or C.FIELD
		btn.TextColor3 = on and C.GOLD_INK or C.INK
		local edge = btn:FindFirstChildWhichIsA("UIStroke")
		if edge then edge.Color = on and C.ACCENT or C.EDGE end
	end
	-- a position near liquidation turns the tab red while you are on the chart
	if danger then
		self.posTab.BackgroundColor3 = C.DOWN
		self.posTab.TextColor3 = Color3.new(1, 1, 1)
	end
end

--[[
	THE ORDER PREVIEW. For the asset in focus, at the stake and leverage
	dialled in, on the side under the mouse (LONG until you hover SHORT).
	OrderMath is Trade.luau's arithmetic; the only thing the client cannot
	know is a live fortune modifier (FEE HOLIDAY), so the fee is the
	standard one.
]]
function Terminal:_renderPreview(st: any, prices: { number })
	local a = Config.ASSETS[self.selected]
	local mid = prices[self.selected]
	local margin = Config.STAKE_STEPS[self.stakeIdx] or 0
	local lev = Config.LEVERAGE_LADDER[self.levIdx] or 1
	local side = self.pvSide or 1
	if not a or not mid or mid <= 0 or margin <= 0 then
		for _, k in ipairs({ "size", "fill", "fee" }) do self.pv[k].Text = "—" end
		self.pvLiq.Text = "—"
		self.pvLiqMove.Text = ""
		self:_fitLiqLine()
		return
	end
	local p = OrderMath.preview(Config, a, mid, side, margin, lev)
	self._preview = p
	self.pv.size.Text = Format.moneyShort(p.notional)
	self.pv.fill.Text = priceOf(a, p.fill)
	self.pv.fee.Text = (p.fee < 100) and ("$%.2f"):format(p.fee) or Format.money(math.floor(p.fee + 0.5))
	self.pvLiq.Text = priceOf(a, p.liq)
	-- how far the market has to go to take it: the danger, so red. One
	-- decimal (2026-10-11): "-8.9%" reads at a glance, "-8.91%" did not, and
	-- the sign carries the side the old "LIQ. LONG / SHORT" caption named
	-- (down for a LONG, up for a SHORT)
	self.pvLiqMove.Text = Format.pct(p.liqMove, 1)
	self.pvLiqMove.TextColor3 = C.DOWN
	self:_fitLiqLine()
end

--[[
	THE LIQUIDATION LINE, fitted (2026-10-11). Caption, price and distance
	on one line at fixed sizes, measured in logical px (the canvas UIScale
	turns them into real ones): the full caption LIQUIDATES AT if all three
	fit, "LIQ." if not, and the sizes step down to the floor (13 real px on
	a desktop, 11 on a phone) before anything overlaps. Positions are Scale
	of the row. Re-measured only when the row, the scale or the text widths
	change.
]]
function Terminal:_fitLiqLine()
	local row = self.pvLiqRow
	if not row then return end
	local W, H = row.AbsoluteSize.X, row.AbsoluteSize.Y
	if W < 2 or H < 2 then return end
	local s = (self.canvasInfo and tonumber(self.canvasInfo.scale)) or 1
	if s <= 0 then s = 1 end
	local priceT, moveT = self.pvLiq.Text, self.pvLiqMove.Text
	local key = ("%d|%d|%.3f|%s|%d|%d"):format(math.floor(W), math.floor(H), s, tostring(self._phone), #priceT, #moveT)
	if key == self._liqFitKey then return end
	self._liqFitKey = key

	local Wl, Hl = W / s, H / s
	local floorL = math.ceil((if self._phone then 11 else 13) / s)
	local gap = 6
	local function width(str: string, size: number, font: Enum.Font): number
		if str == "" then return 0 end
		local ok, v = pcall(function()
			return TextService:GetTextSize(str, size, font, Vector2.new(10000, 10000)).X
		end)
		-- Oswald Bold / RobotoMono Medium run a touch wider than the legacy
		-- enums measured here: 10% of slack
		return (if ok then v else #str * size * 0.6) * 1.1
	end
	local capTs = math.max(math.min(math.floor(Hl * 0.55), 15), floorL)
	local priceTs = math.max(math.min(math.floor(Hl * 0.72), 22), floorL)
	local moveTs = math.max(math.min(math.floor(Hl * 0.55), 16), floorL)
	local chosen: { any }? = nil
	for _, capText in ipairs({ LIQ_CAP_FULL, LIQ_CAP_SHORT }) do
		-- step the sizes down towards the floor before giving the caption up
		for k = 0, 6 do
			local f = 1 - k * 0.08
			local cT = math.max(math.floor(capTs * f), floorL)
			local pT = math.max(math.floor(priceTs * f), floorL)
			local mT = math.max(math.floor(moveTs * f), floorL)
			local cw = width(capText, cT, Enum.Font.Oswald)
			local pw = width(priceT, pT, Enum.Font.RobotoMono)
			local mw = width(moveT, mT, Enum.Font.RobotoMono)
			if cw + pw + mw + gap * 2 <= Wl then
				chosen = { capText, cT, pT, mT, cw, mw }
				break
			end
			if cT == floorL and pT == floorL and mT == floorL then break end
		end
		if chosen then break end
	end
	if not chosen then
		-- nothing fits even at the floor: the short caption at the floor, and
		-- the price keeps whatever is left
		chosen = { LIQ_CAP_SHORT, floorL, floorL, floorL,
			width(LIQ_CAP_SHORT, floorL, Enum.Font.Oswald), width(moveT, floorL, Enum.Font.RobotoMono) }
	end
	local c = chosen :: { any }
	local capW, moveW = c[5] / Wl, c[6] / Wl
	local g = gap / Wl
	self.pvLiqCap.Text = c[1]
	self.pvLiqCap.TextSize = c[2]
	self.pvLiq.TextSize = c[3]
	self.pvLiqMove.TextSize = c[4]
	self.pvLiqCap.Position = UDim2.fromScale(0, 0)
	self.pvLiqCap.Size = UDim2.fromScale(math.min(capW, 1), 1)
	self.pvLiqMove.Position = UDim2.fromScale(1 - moveW, 0)
	self.pvLiqMove.Size = UDim2.fromScale(moveW, 1)
	local px = math.min(capW + g, 1)
	self.pvLiq.Position = UDim2.fromScale(px, 0)
	self.pvLiq.Size = UDim2.fromScale(math.max(1 - px - moveW - (if moveW > 0 then g else 0), 0), 1)
end

function Terminal:_renderHeader(st: any, bank: number, quota: number, phase: string)
	self.hdrBank.Text = Format.money(bank)
	self.hdrBank.TextColor3 = (quota > 0 and bank >= quota) and C.UP or C.INK

	local day = tonumber(st.day) or 0
	local left = tonumber(st.timeLeft) or 0

	-- Each of these is size-capped, which is what keeps "DAY 1" on one line.
	self.hdrDay.Text = day > 0 and Format.day(day) or "LOBBY"
	self.hdrClock.Text = Format.clock(left)
	self.hdrPhase.Text = string.upper(phase)
	self.hdrPhase.TextColor3 = (phase == Config.PHASE.TRADING) and C.INK or C.ACCENT

	-- The market-wide trend phase, RSE2's EXPANSION line. Green up, red down,
	-- dim for a range. It names the tide, never an asset.
	local mp = tostring(st.marketPhase or "")
	if mp == "" then
		self.hdrPhaseSub.Text = "SESSION"
		self.hdrPhaseSub.TextColor3 = C.DIM
	else
		self.hdrPhaseSub.Text = mp
		self.hdrPhaseSub.TextColor3 = (mp == "EXPANSION" and C.UP) or (mp == "SELL-OFF" and C.DOWN) or C.DIM
	end

	if quota > 0 then
		self.hdrQuota.Text = Format.money(quota)
		self.hdrQuota.TextColor3 = (bank >= quota) and C.UP or C.INK
	else
		self.hdrQuota.Text = "—"
		self.hdrQuota.TextColor3 = C.DIM
	end

	if os.clock() > self._errUntil and self.hdrMsg.Text ~= "" then
		self.hdrMsg.Text = ""
		self:_syncMessagePill()
	end
end

function Terminal:_renderRail(prices: { number }, opens: { number })
	for i, r in ipairs(self.rows) do
		local p, o = prices[i], opens[i]
		if p and o and o > 0 then
			local frac = (p - o) / o
			r.price.Text = priceOf(Config.ASSETS[i], p)
			r.chg.Text = Format.pct(frac)
			r.chg.TextColor3 = Theme.dirColor(Format.direction(frac, 1e-5))
		else
			r.price.Text = "—"
			r.chg.Text = "—"
			r.chg.TextColor3 = C.FLAT
		end

		-- The focused row in the list gets a gold wash and a live gold edge, so
		-- you can see where in ten you are. The pinned card above carries the
		-- full gold fill.
		local focused = (i == self.selected)
		if r.shady then
			-- selected shady rows lift toward the green rather than to gold:
			-- gold is the house colour and these are not the house
			r.frame.BackgroundColor3 = focused and Color3.fromRGB(26, 34, 22) or self.shadyBG
		else
			r.frame.BackgroundColor3 = focused and C.GOLD_WASH or C.FIELD
		end
		local edge = r.tick:FindFirstChild("Edge")
		if edge and edge:IsA("UIStroke") then
			if r.shady then
				edge.Color = focused and self.shadyInk or self.shadyEdge
			else
				edge.Color = focused and C.ACCENT or C.GOLD_DEEP
			end
			edge.Thickness = focused and 2 or 1.6
		end
	end

	-- pinned focus card
	local a = Config.ASSETS[self.selected]
	if a then
		self.focusId.Text = a.id
		local p, o = prices[self.selected], opens[self.selected]
		if p and o and o > 0 then
			local frac = (p - o) / o
			self.focusPrice.Text = priceOf(a, p)
			self.focusChg.Text = Format.pct(frac)
			self.focusChg.TextColor3 = Theme.dirColor(Format.direction(frac, 1e-5))
		else
			self.focusPrice.Text = "—"
			self.focusChg.Text = "—"
			self.focusChg.TextColor3 = C.FLAT
		end
	end
end

--[[
	The rail's sparklines, rebuilt SPARK_HZ times a second (they are 23
	segments a row and nobody reads a minute-long line at 12 Hz). The series
	is the last SPARK_POINTS closes plus the forming candle; a shady row's is
	ShadyTape.lie of it, as on the phone. The line is coloured by its own
	first-to-last direction, so it agrees with itself, not with the % beside
	it (that is since the bell).
]]
function Terminal:_renderSparks(prices: { number }, candles: { any }, working: { any })
	local now = os.clock()
	if not self._sparkDirty and now - (self._sparkAt or 0) < 1 / SPARK_HZ then return end
	self._sparkAt = now
	self._sparkDirty = false
	local inv = 1 / math.max(self.canvasScale.Scale, 0.01)
	for i, r in ipairs(self.rows) do
		local list = candles[i]
		local ser = {}
		if type(list) == "table" then
			for k = math.max(1, #list - SPARK_POINTS + 2), #list do
				local c = list[k]
				if type(c) == "table" and tonumber(c.c) then
					table.insert(ser, c.c)
				end
			end
		end
		local w = working[i]
		local live = prices[i] or (type(w) == "table" and tonumber(w.c)) or nil
		if live then table.insert(ser, live) end
		while #ser > SPARK_POINTS do table.remove(ser, 1) end
		if r.shady and #ser >= 2 then
			ser = ShadyTape.lie(ser, r.shady)
		end
		self:_drawSpark(r, ser, r.spark.AbsoluteSize * inv)
	end
end

function Terminal:_drawSpark(r: any, s: { number }, size: Vector2)
	local n = #s
	local W, H = size.X, size.Y
	if n < 2 or W < 4 or H < 4 then
		for _, f in ipairs(r.segs) do f.Visible = false end
		r.dot.Visible = false
		return
	end
	local lo, hi = math.huge, -math.huge
	for _, v in ipairs(s) do
		if v < lo then lo = v end
		if v > hi then hi = v end
	end
	-- a flat minute draws flat and centred, not as noise blown up to full height
	local span = math.max(hi - lo, math.abs(hi) * 0.002, 1e-9)
	local mid = (hi + lo) / 2
	lo = mid - span / 2
	local col = Theme.dirColor(Format.direction(s[n] - s[1], math.abs(s[1]) * 1e-5))
	local function pt(k: number): (number, number)
		return (k - 1) / (n - 1) * (W - 3) + 1, H - 1.5 - (s[k] - lo) / span * (H - 3)
	end
	for k, f in ipairs(r.segs) do
		if k < n then
			local x1, y1 = pt(k)
			local x2, y2 = pt(k + 1)
			local dx, dy = x2 - x1, y2 - y1
			f.Position = UDim2.fromOffset((x1 + x2) * 0.5, (y1 + y2) * 0.5)
			f.Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy) + 1, 2)
			f.Rotation = math.deg(math.atan2(dy, dx))
			f.BackgroundColor3 = col
			f.Visible = true
		else
			f.Visible = false
		end
	end
	local x, y = pt(n)
	r.dot.Position = UDim2.fromOffset(x, y)
	r.dot.BackgroundColor3 = col
	r.dot.Visible = true
end

function Terminal:_renderOrder(st: any, bank: number, phase: string, positions: { any })
	-- THE FIX (ISSUES.md): the ladder is clamped to the shared bank, and steps
	-- that cannot be paid for are visibly dead rather than silently rejected by
	-- the server three seconds later. Do not remove.
	local aff = self:_affordableIdx(bank)
	if aff > 0 and self.stakeIdx > aff then
		self.stakeIdx = aff
	end
	if self.stakeIdx < 1 then
		self.stakeIdx = 1
	end

	local stake = Config.STAKE_STEPS[self.stakeIdx] or 0
	local affordable = (aff > 0) and (stake <= bank)

	self.stakeLbl.Text = Format.money(stake)
	self.stakeLbl.TextColor3 = affordable and C.ACCENT or C.DOWN

	for i, pip in ipairs(self.stakePips) do
		local ok = (i <= aff)
		self:_setEnabled(pip, ok)
		local on = (i == self.stakeIdx)
		pip.TextColor3 = on and C.GOLD_INK or C.INK
		pip.BackgroundColor3 = on and C.ACCENT or C.FIELD
		local edge = pip:FindFirstChildWhichIsA("UIStroke")
		if edge then edge.Color = on and C.ACCENT or C.EDGE end
	end

	self:_setEnabled(self.stakeMinus, self.stakeIdx > 1)
	self:_setEnabled(self.stakePlus, self.stakeIdx < math.min(#Config.STAKE_STEPS, aff))

	--[[
		Leverage chips above the margin tier for this stake go dim and stop
		responding. Raising the stake past a tier boundary walks the selection
		down with it rather than leaving it parked on a chip that would now be
		refused — the player changed one control and the other followed, which
		is what every exchange does and is far kinder than an error on submit.
	]]
	local tierMax = self:_tierMax()
	if (Config.LEVERAGE_LADDER[self.levIdx or 1] or 1) > tierMax then
		for i = #Config.LEVERAGE_LADDER, 1, -1 do
			if Config.LEVERAGE_LADDER[i] <= tierMax then self.levIdx = i break end
		end
	end
	for i, b in ipairs(self.levChips) do
		local allowed = (Config.LEVERAGE_LADDER[i] or 1) <= tierMax
		local on = (i == self.levIdx)
		if not allowed then
			b.BackgroundColor3 = C.FIELD
			b.TextColor3 = C.DIM
			b.BackgroundTransparency = 0.45
		else
			b.BackgroundTransparency = 0
			b.BackgroundColor3 = on and C.ACCENT or C.FIELD
			b.TextColor3 = on and C.GOLD_INK or C.INK
		end
		local edge = b:FindFirstChildWhichIsA("UIStroke")
		if edge then edge.Color = (not allowed) and C.EDGE or (on and C.ACCENT or C.EDGE) end
	end
	self.levBadge.Text = Format.leverage(Config.LEVERAGE_LADDER[self.levIdx] or 1)

	-- Why you cannot trade, stated plainly (§8).
	local slots = MAX_POS - #positions
	local can, why = true, ("MAX %s AT x%d"):format(Format.money(Config.STAKE_STEPS[math.max(aff, 1)] or 0), Config.LEVERAGE_LADDER[self.levIdx or 1] or 1)
	if (self._awayLeft or 0) > 0 then
		local secs = math.ceil(self._awayLeft)
		can, why = false, ("GETTING COFFEE · %d:%02d"):format(secs // 60, secs % 60)
	elseif st.jailed then
		can, why = false, "IN HOLDING — NO ORDERS"
	elseif phase ~= Config.PHASE.TRADING then
		can, why = false, "MARKET CLOSED"
	elseif st.tradingLocked then
		can, why = false, "EXCHANGE OUTAGE"
	elseif aff < 1 then
		can = false
		local lev = Config.LEVERAGE_LADDER[self.levIdx or 1] or 1
		if (Config.STAKE_STEPS[1] or 0) <= bank then
			why = ("POSITION LIMIT — LOWER THAN x%d"):format(lev)
		else
			why = ("NEED %s · HAVE %s"):format(Format.money(Config.STAKE_STEPS[1] or 0), Format.money(bank))
		end
	elseif slots <= 0 then
		can, why = false, ("MAX %d OPEN POSITIONS"):format(MAX_POS)
	elseif not affordable then
		can = false
		why = ("NEED %s · HAVE %s"):format(Format.money(stake), Format.money(bank))
	end

	--[[
		Explain the dim chips, but only when there is nothing WRONG. A margin
		tier is not a refusal — the order is placeable, the size has just put
		a ceiling on the leverage — so this may never override a real reason
		the button is off. It sat inside the refusal chain for one revision and
		swallowed "NEED $x · HAVE $y", which left LONG and SHORT lit on a stake
		the Bank could not cover.
	]]
	if can and tierMax < (Config.LEVERAGE_LADDER[#Config.LEVERAGE_LADDER] or 1) then
		why = ("MAX x%d AT %s"):format(tierMax, Format.money(stake))
	end

	self.maxLbl.Text = why
	self.maxLbl.TextColor3 = can and C.INK or C.DOWN
	self:_setEnabled(self.longBtn, can)
	self:_setEnabled(self.shortBtn, can)
end

function Terminal:_renderSession(st: any, view: any)
	local openProfit = tonumber(st.openProfit) or 0
	self.sessOpen.Text = Format.pnl(openProfit)
	self.sessOpen.TextColor3 = Theme.dirColor(Format.direction(openProfit, 0.5))

	local last = tonumber(view.lastTrade) or 0
	self.sessLast.Text = Format.pnl(last)
	self.sessLast.TextColor3 = Theme.dirColor(Format.direction(last, 0.5))
end

-- ───────────────────────────────────────────────────────────────────
-- positions render
-- ───────────────────────────────────────────────────────────────────
local OPEN_EMPTY = "Pick an asset, set a stake, choose leverage, then LONG or SHORT. "
	.. "Every filled order lands here with its margin, leverage, entry price and live profit, "
	.. "plus a bar showing how close it is to liquidation and a button to close it."

local CLOSED_EMPTY = "Finished trades are logged here — what each one paid, or what it cost, "
	.. "and the return on the margin you put up."

function Terminal:_renderPositions(positions: { any })
	local nOpen, nClosed = #positions, #self.closedLog
	self.openTab.Text = ("OPEN %d"):format(nOpen)
	self.closedTab.Text = ("CLOSED %d"):format(nClosed)

	-- Tabs: the selected one is a gold fill, the other an outline. Same language
	-- as the asset rail, so a tab reads as "focus" without being explained.
	for _, t in ipairs({ { self.openTab, "open" }, { self.closedTab, "closed" } }) do
		local btn, key = t[1] :: TextButton, t[2]
		local on = (self.tab == key)
		btn.BackgroundColor3 = on and C.ACCENT or C.FIELD
		btn.TextColor3 = on and C.GOLD_INK or C.INK
		local edge = btn:FindFirstChildWhichIsA("UIStroke")
		if edge then edge.Color = on and C.ACCENT or C.EDGE end
	end

	self.closeAllBtn.Visible = (self.tab == "open")
	-- the coffee runner cannot close from the coffee shop either (Main's
	-- orderBlocked refuses it); liquidations still happen
	local here = (self._awayLeft or 0) <= 0
	self:_setEnabled(self.closeAllBtn, nOpen > 0 and here)
	for _, r in ipairs(self.posRows) do
		self:_setEnabled(r.button, here)
	end

	if self.tab == "open" then
		self.capRow.Text = POS_FMT:format("ASSET", "SIDE", "MARGIN", "LEV", "ENTRY")
		self.capRight.Text = "PROFIT"
		self:_renderOpenRows(positions)
		self.emptyBox.Visible = (nOpen == 0)
		self.emptyTitle.Text = "NO OPEN POSITIONS"
		self.emptyBody.Text = OPEN_EMPTY
	else
		self.capRow.Text = DONE_FMT:format("RESULT", "NET", "RETURN")
		self.capRight.Text = "AGO"
		self:_renderClosedRows()
		self.emptyBox.Visible = (nClosed == 0)
		self.emptyTitle.Text = "NOTHING CLOSED YET"
		self.emptyBody.Text = CLOSED_EMPTY
	end
end

function Terminal:_renderOpenRows(positions: { any })
	local worstRatio, worstText = 0, nil :: string?

	for i, r in ipairs(self.posRows) do
		local p = positions[i]
		if type(p) == "table" then
			local margin = tonumber(p.margin) or 0
			local pnl = tonumber(p.pnl) or 0
			local lev = tonumber(p.leverage) or 1
			local entry = tonumber(p.entry) or 0
			local side = tonumber(p.side) or 1

			r.frame.Visible = true
			r.id = tonumber(p.id)
			-- PHONE: the risk bar gives its width to a thumb-sized CLOSE, and
			-- the row says asset / side / leverage only (the margin and the
			-- entry need a width a phone does not have)
			r.track.Visible = not self._phone
			r.button.Visible = true
			if self._phone then
				r.text.Text = POS_FMT_PHONE:format(
					tostring(p.asset or "?"),
					side == 1 and "LONG" or "SHORT",
					Format.leverage(lev))
			else
				r.text.Text = POS_FMT:format(
					tostring(p.asset or "?"),
					side == 1 and "LONG" or "SHORT",
					Format.money(margin),
					Format.leverage(lev),
					-- an entry is a price, and is quoted at its own asset's tick
						priceOf(ASSET_BY_ID[tostring(p.asset)], entry)
				)
			end
			r.text.TextColor3 = C.INK
			r.pnl.Text = Format.pnl(pnl)
			r.pnl.TextColor3 = Theme.dirColor(Format.direction(pnl, 0.5))

			-- distance travelled towards liquidation, 0..1
			local doom = 0
			if margin > 0 and pnl < 0 then
				doom = math.clamp((-pnl / margin) / Config.LIQUIDATION_THRESHOLD, 0, 1)
			end
			r.risk.Size = UDim2.fromScale(doom, 1)
			r.risk.BackgroundColor3 = (doom >= LIQ_WARN_FRACTION) and C.DOWN
				or (doom >= 0.35 and C.WARN or C.FLAT)

			if doom > worstRatio then
				worstRatio = doom
				worstText = ("LIQUIDATION RISK — %s %s  %d%% OF MARGIN GONE"):format(
					tostring(p.asset or "?"), Format.leverage(lev),
					math.floor((-pnl / math.max(margin, 1)) * 100 + 0.5))
			end
		else
			r.frame.Visible = false
			r.id = nil
		end
	end

	-- the loudest thing on the screen, because it is the most important state
	-- in the game (DESIGN_SYSTEM §1 / the brief)
	if worstRatio >= LIQ_WARN_FRACTION and worstText then
		self.warnBar.Visible = true
		self.warnTxt.Text = worstText
		self._warnPulse += 1
		local t = (self._warnPulse % 2 == 0) and 0.30 or 0
		TweenSnap.create(self.warnBar, Theme.TWEEN.FAST, { BackgroundTransparency = t }):Play()
	else
		self.warnBar.Visible = false
		self.warnBar.BackgroundTransparency = 0
	end
end

function Terminal:_renderClosedRows()
	local now = os.clock()
	for i, r in ipairs(self.posRows) do
		local e = self.closedLog[i]
		if type(e) == "table" then
			r.frame.Visible = true
			r.id = nil
			-- Nothing to close and nothing to be liquidated: these are history.
			r.track.Visible = false
			r.button.Visible = false

			local result = e.liquidated and "LIQUIDATED" or "CLOSED"
			if e.asset then
				result = ("%s %s"):format(tostring(e.asset), e.liquidated and "LIQ" or "OUT")
			end
			r.text.Text = if self._phone
				then DONE_FMT_PHONE:format(result, Format.pnl(e.net))
				else DONE_FMT:format(result, Format.pnl(e.net), Format.pct(e.pct / 100, 0))
			r.text.TextColor3 = e.liquidated and C.DOWN or C.INK
			r.pnl.Text = Format.clock(math.max(0, math.floor(now - (e.at or now))))
			-- how long ago is a VALUE, and values are white. Its caption —
			-- "AGO", in the header row — is the grey half of the pair.
			r.pnl.TextColor3 = C.INK
		else
			r.frame.Visible = false
			r.id = nil
		end
	end
	self.warnBar.Visible = false
end

--[[
	WHERE WE ARE IN THE CURRENT CANDLE, 0..CANDLE_SECONDS remaining.

	The view carries prices, candles and a working candle, but no phase — the
	clock that rolls a candle lives in the client script, not in here. Rather
	than reach for it, this watches the DATA: when the tail of an asset's
	history stops being the table it was last draw, a candle has just closed,
	and the countdown restarts. Identity, not `#list`, because the caller keeps
	its history in a fixed-size ring — once that fills, the length never
	changes again and a length-based clock would stop dead.

	Every asset rolls in the same frame, so one clock serves the board, and
	refreshing every asset's reference each draw means switching assets does
	not read a stale tail and restart the count by mistake.
]]
function Terminal:_candlePhase(candles: { any }): number
	local rolled = false
	for i = 1, N_ASSETS do
		local lst = candles[i]
		local tail = (type(lst) == "table") and lst[#lst] or nil
		if self._candleRef[i] ~= tail then
			if self._candleRef[i] ~= nil then
				rolled = true
			end
			self._candleRef[i] = tail
		end
	end
	if rolled then
		self._candleAt = os.clock()
	end
	return math.clamp(Config.CANDLE_SECONDS - (os.clock() - self._candleAt), 0, Config.CANDLE_SECONDS)
end

--[[
	Draw the average as a polyline.

	There is no line primitive, so each segment is a thin Frame rotated to the
	angle between two points. Rotation happens about a frame's own centre in
	PIXELS, so the scale-space points have to be multiplied up by the plot's
	measured size — a scale-sized frame would shear as the panel resized.
	Segments are pooled and only ever have Position/Size/Rotation written.
]]
function Terminal:_renderSMA(xs: { number }, ys: { number }, n: number)
	-- logical pixels: the segments are offset-sized inside the scaled canvas
	local size = self.plot.AbsoluteSize / math.max(self.canvasScale.Scale, 0.01)
	local W, H = size.X, size.Y
	local drawn = 0

	if n >= 2 and W > 0 and H > 0 then
		for k = 2, n do
			local x1, y1 = xs[k - 1] * W, ys[k - 1] * H
			local x2, y2 = xs[k] * W, ys[k] * H
			local dx, dy = x2 - x1, y2 - y1
			local len = math.sqrt(dx * dx + dy * dy)
			local seg = self.smaSegs[drawn + 1]
			if seg and len > 0.5 then
				drawn += 1
				seg.Position = UDim2.fromOffset((x1 + x2) * 0.5, (y1 + y2) * 0.5)
				seg.Size = UDim2.fromOffset(math.ceil(len) + 1, SMA_THICK)
				seg.Rotation = math.deg(math.atan2(dy, dx))
				seg.Visible = true
			end
		end
	end

	-- only re-hide what was actually showing (same rule as the candle pool)
	for k = drawn + 1, self._smaShown do
		self.smaSegs[k].Visible = false
	end
	self._smaShown = drawn
end

-- Everything on the chart that has no data yet, put back to a dash. An empty
-- chart must look unstarted, never broken.
function Terminal:_chartBlank(a: any)
	self.chartEmpty.Visible = true
	for i = 1, #self.bodies do
		self.bodies[i].Visible = false
		self.wicks[i].Visible = false
		self.volBars[i].Visible = false
	end
	self:_renderSMA({}, {}, 0)
	self.priceBadge.Visible = false
	self.cdBadge.Visible = false
	self.liveLine.Visible = false
	self.volMax.Text = "—"
	self.smaVal.Text = "—"
	self.smaArrow.Text = ""

	for _, key in ipairs({ "o", "h", "l", "c", "v", "chg" }) do
		local t = self.ohlc[key]
		t.Text = "—"
		t.TextColor3 = C.INK
	end
	for _, key in ipairs({ "hi", "lo", "vol" }) do
		self.meta[key].Text = "—"
	end
	self.meta.mcap.Text = "—"
	self.meta.open.Text = "—"
	self.meta.spread.Text = spreadText(a)
	self.volChipVal.Text = "—"
	self.meta.sector.Text = SECTOR[a.id] or "LISTED"
	self.meta.beta.Text = ("%.2f"):format(tonumber(a.beta) or 0)
	self.meta.tick.Text = priceOf(a, tonumber(a.tickSize) or 0.01)
end

function Terminal:_renderChart(prices: { number }, opens: { number }, candles: { any }, working: { any })
	local a = Config.ASSETS[self.selected]
	if not a then return end

	local price = prices[self.selected]
	local open = opens[self.selected]

	self.cId.Text = a.id
	if self._idPhone and self._idAsset ~= self.selected then self:_styleIdBox() end
	self.cName.Text = string.upper(tostring(a.name))
	-- Every price on this screen is quoted at the asset's own tick: DOGZ to
	-- four places, BRIK to two, and AERO to the three its tick actually has.
	self.cPrice.Text = priceOf(a, price)

	if price and open and open > 0 then
		local frac = (price - open) / open
		self.cChg.Text = Format.pct(frac)
		self.cChg.TextColor3 = Theme.dirColor(Format.direction(frac, 1e-5))
	else
		self.cChg.Text = "—"
		self.cChg.TextColor3 = C.FLAT
	end

	local list = candles[self.selected]
	local left = self:_candlePhase(candles)

	-- ── the visible window ─────────────────────────────────────────
	-- Exactly CHART_VISIBLE_CANDLES slots, and the live candle always owns the
	-- last of them: it is the only one that is moving, so it is never the one
	-- that falls off the end. `src` remembers where each drawn candle came from
	-- in the close series, which is what lets the average reach back BEFORE the
	-- window for its first points.
	local w = working[self.selected]
	local hasW = (type(w) == "table" and w.o) and true or false
	local nList = (type(list) == "table") and #list or 0
	local room = CANDLES - (hasW and 1 or 0)

	local shown, src = {}, {}
	local n = 0
	for k = math.max(1, nList - room + 1), nList do
		local c = list[k]
		if type(c) == "table" and c.o and c.h and c.l and c.c then
			n += 1
			shown[n] = c
			src[n] = k
		end
	end
	if hasW then
		n += 1
		shown[n] = w
		src[n] = nList + 1
	end

	if n < 2 then
		self:_chartBlank(a)
		return
	end
	self.chartEmpty.Visible = false

	-- ── scale, volume, and the window's own high and low ───────────
	local hi, lo = -math.huge, math.huge
	local maxVol, sumVol = 1, 0
	local vols = {}
	-- (2026-10-04) a shady ticker's missing bar (`gap`) keeps its slot and its
	-- numbers but is not drawn, and does not stretch the scale it is not on
	local gaps = 0
	for k = 1, n do
		local c = shown[k]
		if c.gap == true and k < n then
			gaps += 1
			vols[k] = 0
		else
			if c.h > hi then hi = c.h end
			if c.l < lo then lo = c.l end
			local v = volumeOf(a, c)
			vols[k] = v
			sumVol += v
			if v > maxVol then maxVol = v end
		end
	end
	self._gapsShown = gaps
	local rawHi, rawLo = hi, lo

	local span = math.max(hi - lo, 1e-4)
	hi += span * CHART_PAD
	lo -= span * CHART_PAD
	span = hi - lo

	for i = 0, 4 do
		self.axisLbl[i].Text = priceOf(a, hi - span * (i / 4))
	end

	-- ── candles and volume ─────────────────────────────────────────
	-- A slot is a fixed 1/CHART_VISIBLE_CANDLES of the plot, not 1/#shown, so a
	-- candle is the same width at second 20 as at second 200 and the time axis
	-- under it stays true. Before the window has filled, the candles are pushed
	-- to the RIGHT — the live edge is always the right edge, which is what the
	-- NOW label on the axis says it is.
	local slot = 1 / CANDLES
	local bw = slot * 0.62
	local pad0 = CANDLES - n
	for k = 1, #self.bodies do
		local c = shown[k]
		local bodyF, wickF, volF = self.bodies[k], self.wicks[k], self.volBars[k]
		if not c or (c.gap == true and k < n) then
			-- an empty slot: no bar, no wick, no volume. The NEXT bar is still
			-- in its own slot (x comes from k), so nothing after it shifts.
			bodyF.Visible = false
			wickF.Visible = false
			volF.Visible = false
		else
			local col = Theme.dirColor(Format.direction(c.c - c.o, 1e-9))
			local x = (pad0 + k - 1) * slot
			local yTop = (hi - math.max(c.o, c.c)) / span
			local yBot = (hi - math.min(c.o, c.c)) / span

			bodyF.BackgroundColor3 = col
			bodyF.Position = UDim2.fromScale(x + (slot - bw) / 2, yTop)
			bodyF.Size = UDim2.new(bw, 0, math.max(yBot - yTop, 0.004), 0)
			bodyF.Visible = true

			wickF.BackgroundColor3 = col
			wickF.Position = UDim2.new(x + slot / 2, -1, (hi - c.h) / span, 0)
			wickF.Size = UDim2.new(0, 2, (c.h - c.l) / span, 0)
			wickF.Visible = true

			-- volume takes the candle's own direction colour, so the strip
			-- reads as "who was doing the buying" rather than as decoration
			volF.BackgroundColor3 = col
			volF.Position = UDim2.new(x + (slot - bw) / 2, 0, 1, 0)
			volF.Size = UDim2.new(bw, 0, math.clamp((vols[k] or 0) / maxVol, 0.02, 1) * 0.74, 0)
			volF.Visible = true
		end
	end
	self.volMax.Text = units(maxVol)

	-- ── the moving average ─────────────────────────────────────────
	local period = SMA_PERIODS[self.smaIdx] or 20
	local xs, ys = {}, {}
	local pts = 0
	local smaNow: number? = nil

	if self.smaOn then
		local function closeAt(j: number): number?
			if j <= nList then
				local c = list[j]
				return (type(c) == "table") and tonumber(c.c) or nil
			elseif hasW then
				return tonumber(w.c)
			end
			return nil
		end

		for k = 1, n do
			local j = src[k]
			if j >= period then
				local sum, ok = 0, true
				for m = j - period + 1, j do
					local cl = closeAt(m)
					if not cl then
						ok = false
						break
					end
					sum += cl
				end
				if ok then
					local avg = sum / period
					pts += 1
					xs[pts] = (pad0 + k - 1) * slot + slot / 2
					ys[pts] = (hi - avg) / span
					smaNow = avg
				end
			end
		end
	end

	self:_renderSMA(xs, ys, pts)

	-- the legend chip. Off is a state, not an absence: the chip stays so the
	-- line can be put back, and says plainly that it is off.
	self.smaPeriodBtn.Text = tostring(period)
	self.smaDot.BackgroundColor3 = self.smaOn and INFO or C.FLAT
	self.smaOffBtn.Text = self.smaOn and "×" or "+"
	if not self.smaOn then
		self.smaVal.Text = "OFF"
		self.smaVal.TextColor3 = C.DIM
		self.smaArrow.Text = ""
	elseif smaNow then
		self.smaVal.Text = priceOf(a, smaNow)
		self.smaVal.TextColor3 = C.INK
		-- price above its average or below it: the one thing the line is for
		local dir = Format.direction((price or smaNow) - smaNow, 1e-9)
		self.smaArrow.Text = (dir == "up") and "▲" or (dir == "down") and "▼" or "—"
		self.smaArrow.TextColor3 = Theme.dirColor(dir)
	else
		-- fewer candles than the period: say so rather than draw a short line
		self.smaVal.Text = ("%d/%d"):format(math.max(nList + (hasW and 1 or 0), 0), period)
		self.smaVal.TextColor3 = C.DIM
		self.smaArrow.Text = ""
	end

	-- ── live price band, axis badge, candle countdown ──────────────
	local last = shown[n]
	local livePx = price or last.c
	local liveDir = Format.direction(livePx - last.o, 1e-9)
	local liveCol = Theme.dirColor(liveDir)
	local y = math.clamp((hi - livePx) / span, 0, 1)

	self.liveLine.Position = UDim2.new(0, 0, y, 0)
	self.liveLine.BackgroundColor3 = liveCol
	self.liveLine.Visible = true

	self.priceBadge.Position = UDim2.new(1, 6, y, 0)
	self.priceBadge.BackgroundColor3 = liveCol
	self.priceBadge.Visible = true
	self.priceBadgeTxt.Text = priceOf(a, livePx)
	-- white on red, near-black on green or grey: the fill is the signal and the
	-- text has to survive it
	self.priceBadgeTxt.TextColor3 = (liveDir == "down") and Color3.new(1, 1, 1) or C.BG

	self.cdBadge.Position = UDim2.new(1, 6, y, 13)
	self.cdBadge.Visible = true
	self.cdTxt.Text = ("%ds"):format(math.max(math.ceil(left), 0))

	-- ── OHLC strip: the candle currently forming ───────────────────
	local dirLast = Format.direction(last.c - last.o, 1e-9)
	self.ohlc.o.Text = priceOf(a, last.o)
	self.ohlc.h.Text = priceOf(a, last.h)
	self.ohlc.l.Text = priceOf(a, last.l)
	self.ohlc.c.Text = priceOf(a, last.c)
	self.ohlc.c.TextColor3 = Theme.dirColor(dirLast)
	self.ohlc.v.Text = units(vols[n] or 0)

	local d = last.c - last.o
	local dPct = (last.o > 0) and (d / last.o) or 0
	self.ohlc.chg.Text = ("%s%s (%s)"):format(d >= 0 and "+" or "-", priceOf(a, math.abs(d)), Format.pct(dPct))
	self.ohlc.chg.TextColor3 = Theme.dirColor(dirLast)

	-- ── metadata row ───────────────────────────────────────────────
	self.meta.sector.Text = SECTOR[a.id] or "LISTED"
	local float = FLOAT[a.id]
	self.meta.mcap.Text = (float and livePx) and Format.moneyShort(livePx * float) or "—"
	self.meta.hi.Text = priceOf(a, rawHi)
	self.meta.lo.Text = priceOf(a, rawLo)
	self.meta.vol.Text = units(sumVol)
	self.meta.open.Text = priceOf(a, open)
	self.meta.spread.Text = spreadText(a)
	-- the VOL chip: the forming candle's volume, its direction on the dot
	self.volChipVal.Text = self.volOn and units(vols[n] or 0) or "OFF"
	self.volChipVal.TextColor3 = self.volOn and C.INK or C.DIM
	self.volDot.BackgroundColor3 = self.volOn and Theme.dirColor(dirLast) or C.FLAT
	self.volOffBtn.Text = self.volOn and "×" or "+"
	self.meta.beta.Text = ("%.2f"):format(tonumber(a.beta) or 0)
	self.meta.tick.Text = priceOf(a, tonumber(a.tickSize) or 0.01)
end

return Terminal
