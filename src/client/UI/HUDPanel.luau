--!strict
--[[
	HUDPanel — the always-on overlay. Day, quota, the shared Bank, the clock,
	the trading beat and Heat.

	Everything on here answers a question you should never have to open a menu to
	ask, because a day is five minutes long and the worst thing you can do to a
	player in a five-minute day is make them go and look something up.

	LAYOUT — two clusters, not one.

	  LEFT RAIL   the shared Bank, then Heat
	  TOP CENTRE  day, beat, clock, phase, quota

	The Bank used to sit in the middle of the top bar and it read as an
	afterthought wedged between the clock and the quota. It is now a card of its
	own on a left rail, for three reasons:

	  * DESIGN_SYSTEM §4 — state lives top-left, actions bottom-right. The Bank
	    is the purest piece of state in the game.
	  * The trading terminal's order-entry column (LONG / SHORT / stake / lev)
	    occupies the right third of the screen whenever the terminal is open. A
	    right rail would stack the most important number in the game on top of
	    the two buttons you press most. Left is the only side that is free.
	  * Off-centre is the point. The owner's note was that dead top-middle is
	    where a number goes when nobody has decided where it belongs.

	Heat rides along underneath it because Heat is state too, and a single left
	column reads as one thing where three scattered panels read as clutter.

	The day/round treatment is deliberately untouched — same font, same size,
	same offsets inside the bar. Only the rows that sat *below* the Bank moved
	up to close the hole it left.

	The Bank is still the largest element on the overlay on purpose. It is the
	entire game (DESIGN.md §1): four people trading against one balance. The
	caption says SHARED, and when the number moves for a reason that was not
	you, a chip says so with the name attached — and the card's edge takes the
	direction colour for a moment, because "who just lost fifty grand" is the
	single most-asked question in a co-op with one wallet and you should not
	have to be reading the rail to catch it.

	Attribution is best-effort and says so. If the server sends an explicit
	`bankMove`, we use it. If it does not, we fall back to "was there a local
	trade in the last moment or not", which is right nearly always and never
	claims more certainty than it has: it prints YOU or TEAM, not a guess at a
	name.

	Heat is shown as a threat rather than a statistic. It is the only meter in
	the game that can end your run without the market being involved, so as it
	climbs it takes colour, then a pulse, then the whole panel.

	Since 2026-09-29 it is also a LADDER (Heat.luau's header): the card names
	the rung the firm is on (WATCHED, INVESTIGATED, SURROUNDED, DANGER), says
	in one deadpan line what that means on the floor right now, and names the
	suspect — the same officers are walking about the room, so the card is the
	caption to something you can see. The rung comes from the server's
	snapshot (`tier`, `tierLabel`, `tierNote`, `suspect`), which applies the
	hysteresis; the card never recomputes it unless an older server sends none.
	The value is white and only the captions are dim (DESIGN_SYSTEM: grey the
	label, never the value). Every line on it is sized to stay at 14 px or
	more on a 264-px-wide card: the notes are 22-24 capitals.

	BAIL rides the rail under Heat, and only exists while somebody is in the
	cell. Heat:bail worked and Main accepted { action = "bail" } for weeks
	while nothing in src/client mentioned it: a teammate sat out 45 seconds
	and nobody could pay. It lives here rather than on the terminal because it
	is Bank money and a Heat consequence, both of which are this rail, and
	because the terminal is closed for exactly the people most likely to want
	it (the ones walking over to the cell). The card says who, how long, what
	it costs and out of which money; the jailed player sees the same card with
	the button replaced, since the server refuses self-bail anyway. The panel
	owns no network: HUD.client supplies the handler and routes the refusal
	back through `bailError`.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Names = require(Shared.Names)
local Theme = require(script.Parent.Theme)
local InputHints = require(script.Parent.InputHints) -- S4: touch pads
local Screen = require(script.Parent:WaitForChild("Screen")) -- PHONE: compact rule + probe emulation
local HudZones = require(script.Parent:WaitForChild("HudZones")) -- MOBILE HUD (2026-10-14): the strip and the chip

local HUDPanel = {}
HUDPanel.__index = HUDPanel

local C = Theme.C

-- DESIGN_SYSTEM §5 — screens redraw at 8–12 Hz, never per frame.
local REDRAW_HZ = 10

-- Panel geometry. Config has no opinion on pixels.
-- TODO(config): HUD_WIDTH — the top-centre day/clock bar
local W = 560
-- TODO(config): HUD_BAR_H — height of that bar. Shorter than it was: the Bank
-- used to eat 45px of it.
local BAR_H = 96
-- TODO(config): HUD_RAIL_W / HUD_RAIL_X — the left state rail
local RAIL_W = 280
local RAIL_X = 14
local RAIL_Y = 10
-- TODO(config): HUD_BANK_H — height of the Bank card on the rail
local BANK_H = 124
-- TODO(config): HUD_HEAT_H — height of the heat card under it. 92 since the
-- ladder: rung + value, the meter, the consequence line, the suspect. The bail
-- card below is positioned from this, so it moves down with it.
local HEAT_H = 92
-- Vertical gap between rail cards and between bar and screen edge.
local GAP = 6
-- TODO(config): HUD_ATTRIBUTION_WINDOW — seconds a local trade "explains" a
-- bank move before we assume a teammate caused it
local ATTRIBUTION_WINDOW = 1.6
-- TODO(config): HUD_DELTA_HOLD — seconds the bank-change chip stays up
local DELTA_HOLD = 2.6
-- Heat bands. They used to be fractions of HEAT_MAX chosen here (0.35 / 0.75);
-- they are the ladder's rungs now (Heat.luau), sent in the snapshot.
-- Only for a server that sends no `tier` in its snapshot (every current one
-- does). Same rungs as Heat.luau's defaults, no hysteresis.
local FALLBACK_TIERS = {
	{ at = 25, label = "WATCHED",      note = "AN OFFICER ON THE FLOOR" },
	{ at = 50, label = "INVESTIGATED", note = "THEY ARE WATCHING A DESK" },
	{ at = 75, label = "SURROUNDED",   note = "SOMEBODY IS ON THE LIFT" },
	{ at = 90, label = "DANGER",       note = "IT COULD BE ANY SECOND" },
}
-- TODO(config): HUD_BAIL_H — the bail card, and the extra it grows by when it
-- has a refusal to show (two wrapped lines at 16)
local BAIL_H = 120
local BAIL_STATUS_H = 38
-- seconds a click waits for an answer before the button comes back, and how
-- long a refusal stays on the card
local BAIL_PENDING_FOR = 3
local BAIL_ERROR_HOLD = 4.5

local function parseHeat(payload: any): (number, number, string?)
	-- Other lanes own the server that sends this, so accept every shape it
	-- could reasonably arrive in rather than erroring on the client.
	if type(payload) == "number" then
		return payload, Config.HEAT_MAX, nil
	end
	if type(payload) ~= "table" then
		return 0, Config.HEAT_MAX, nil
	end

	local heat = tonumber(payload.heat) or tonumber(payload.value)
		or tonumber(payload.total) or tonumber(payload[1]) or 0
	local max = tonumber(payload.max) or tonumber(payload.heatMax) or Config.HEAT_MAX

	local top: any = payload.top or payload.leader or payload.worst
	if type(top) == "table" then
		top = top.who or top.name
	end
	-- The live server sends contributions as a map, { [playerName] = number }.
	-- An array of { who, heat } records is also accepted: both shapes existed
	-- while this remote was being settled and neither is worth crashing over.
	if type(top) ~= "string" and type(payload.contributions) == "table" then
		local bestWho: any, bestVal = nil, -math.huge
		for k, c in pairs(payload.contributions) do
			local who, val
			if type(c) == "table" then
				who = c.who or c.name
				val = tonumber(c.heat) or tonumber(c.value) or tonumber(c.net) or 0
			else
				who = (type(k) == "string") and k or nil
				val = tonumber(c) or 0
			end
			if type(who) == "string" and val > bestVal then
				bestWho, bestVal = who, val
			end
		end
		if bestWho and bestVal > 0 then
			top = bestWho
		end
	end

	return heat, math.max(max, 1), (type(top) == "string") and top or nil
end

-- ───────────────────────────────────────────────────────────────────
function HUDPanel.new(parent: Instance)
	local self = setmetatable({}, HUDPanel)

	self.state = {
		phase = Config.PHASE.LOBBY,
		day = 0,
		timeLeft = 0,
		quota = 0,
		bank = 0,
		beat = nil :: string?,
	}
	self.phaseTotal = 1
	self.heat = 0
	self.heatMax = Config.HEAT_MAX
	self.heatTop = nil :: string?
	-- the ladder, as the server last sent it (nil tier = an older server)
	self.heatTier = nil :: number?
	self.heatTierLabel = nil :: string?
	self.heatTierNote = nil :: string?
	self._seenBank = false
	self._localActionAt = -math.huge
	self._lastDraw = 0
	self._deltaToken = 0
	self._pulse = 0
	-- bail: who is in the cell (username + seconds left, sorted the way
	-- Heat:bail picks its default), what it costs, and the click's lifecycle
	self.custody = {} :: { { name: string, left: number } }
	self._bailPrice = nil :: number?
	self._bailHandler = nil :: ((string) -> ())?
	self._bailPendingUntil = 0
	self._bailErrorUntil = 0
	self._bailEnabled = false
	self._aside = false -- ONE HUD (2026-10-15): stepped aside for the desk terminal
	self._wantVisible = true

	-- The root spans the whole (inset-corrected) screen so the rail and the bar
	-- can be anchored to different edges instead of living in one box.
	local root = Theme.group(parent, "HUDPanel")
	root.Size = UDim2.fromScale(1, 1)
	root.Position = UDim2.fromScale(0, 0)
	self.root = root
	self.gui = parent
	Screen.fitRoot(parent, root) -- PHONE: the emulated screen under a probe

	-- ── top-centre bar: day, beat, clock, phase, quota ─────────────
	local bar = Theme.panel(root, "Bar")
	bar.Size = UDim2.fromOffset(W, BAR_H)
	bar.Position = UDim2.new(0.5, -W / 2, 0, RAIL_Y)
	-- always semi-transparent: the room has to stay visible (DESIGN_SYSTEM §1)
	bar.BackgroundTransparency = 0.18
	Theme.padding(bar, 10)
	self.bar = bar

	local function t(kind: string, size: UDim2, pos: UDim2, colour: Color3?, align: Enum.TextXAlignment?): TextLabel
		local x = Theme.text(bar, kind, "", colour)
		x.Size = size
		x.Position = pos
		x.TextXAlignment = align or Enum.TextXAlignment.Left
		return x
	end

	-- Every caption on this overlay used to be 11-13px tall, and the owner's
	-- 2026-09-27 playtest could not read QUOTA, HEAT or SHARED BANK at all.
	-- Nothing here is under 16px now; the bar and cards grew to make room.
	self.dayLbl = t("big", UDim2.fromOffset(140, 26), UDim2.fromOffset(0, 0), C.INK)
	self.beatLbl = t("label", UDim2.fromOffset(240, 17), UDim2.fromOffset(0, 29), C.DIM)
	self.clockLbl = t("num", UDim2.fromOffset(140, 28), UDim2.new(1, -140, 0, 0), C.INK, Enum.TextXAlignment.Right)
	self.phaseLbl = t("label", UDim2.fromOffset(200, 17), UDim2.new(1, -200, 0, 30), C.DIM, Enum.TextXAlignment.Right)

	-- Quota is the target the whole day is played against, so it reads in ink
	-- rather than the dim caption colour.
	self.quotaLbl = t("num", UDim2.fromOffset(280, 18), UDim2.fromOffset(0, 54), C.INK)
	self.shortLbl = t("num", UDim2.fromOffset(250, 18), UDim2.new(1, -250, 0, 54), C.DIM, Enum.TextXAlignment.Right)

	-- phase progress. The clock is information, so this is a plain fill with no
	-- transition of its own (§5).
	local track = Instance.new("Frame")
	track.Size = UDim2.new(1, 0, 0, 3)
	track.Position = UDim2.new(0, 0, 1, -3)
	track.BackgroundColor3 = C.LINE
	track.BorderSizePixel = 0
	track.Parent = bar
	Theme.corner(track, 2)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = C.DIM
	fill.BorderSizePixel = 0
	fill.Parent = track
	Theme.corner(fill, 2)
	self.phaseFill = fill

	-- ── left rail: the shared Bank ─────────────────────────────────
	-- The single most important number in the game gets a card of its own, and
	-- it is the largest type on the overlay (DESIGN.md §1).
	local bankCard = Theme.panel(root, "Bank")
	bankCard.Size = UDim2.fromOffset(RAIL_W, BANK_H)
	bankCard.Position = UDim2.fromOffset(RAIL_X, RAIL_Y)
	bankCard.BackgroundTransparency = 0.18
	Theme.padding(bankCard, 10)
	self.bankCard = bankCard
	-- kept so a teammate's move can colour the card edge; see _showDelta
	self.bankStroke = bankCard:FindFirstChildOfClass("UIStroke")

	-- Gold is always money (DESIGN_SYSTEM §2), and a caption is exactly the
	-- "small highlight" size the palette note says to spend it on.
	self.bankCap = Theme.text(bankCard, "label", "SHARED BANK", C.ACCENT)
	self.bankCap.Size = UDim2.fromOffset(200, 16)
	self.bankCap.Position = UDim2.fromOffset(0, 0)
	self.bankCap.TextXAlignment = Enum.TextXAlignment.Left

	-- monospace, because it changes constantly (§3)
	self.bankLbl = Theme.text(bankCard, "num", "", C.INK)
	self.bankLbl.Size = UDim2.new(1, 0, 0, 42)
	self.bankLbl.Position = UDim2.fromOffset(0, 20)
	self.bankLbl.TextXAlignment = Enum.TextXAlignment.Left

	-- who moved it, when it was not you
	local chip = Theme.panel(bankCard, "Delta")
	chip.Size = UDim2.new(1, 0, 0, 30)
	chip.Position = UDim2.fromOffset(0, 68)
	chip.BackgroundTransparency = 0.25
	chip.Visible = false
	self.deltaChip = chip
	self.deltaTxt = Theme.text(chip, "num", "", C.FLAT)
	self.deltaTxt.Size = UDim2.new(1, -12, 1, -8)
	self.deltaTxt.Position = UDim2.fromOffset(6, 4)
	self.deltaTxt.TextXAlignment = Enum.TextXAlignment.Center

	-- ── left rail: heat, directly under the Bank ───────────────────
	-- Restacked for a narrow column: label and value share the top line, the
	-- meter and its note get a line each.
	local heat = Theme.panel(root, "Heat")
	heat.Size = UDim2.fromOffset(RAIL_W, HEAT_H)
	heat.Position = UDim2.fromOffset(RAIL_X, RAIL_Y + BANK_H + GAP)
	heat.BackgroundTransparency = 0.18
	Theme.padding(heat, 8)
	self.heatPanel = heat
	self.heatStroke = heat:FindFirstChildOfClass("UIStroke")

	-- Row 1: HEAT (caption, dim) · the rung (tier colour) · the value (white).
	-- 44 + 4 + 122 + 94 = 264, the card's inner width.
	local hl = Theme.text(heat, "label", "HEAT", C.DIM)
	hl.Size = UDim2.fromOffset(44, 17)
	hl.Position = UDim2.fromOffset(0, 0)
	hl.TextXAlignment = Enum.TextXAlignment.Left

	-- "INVESTIGATED" is the longest rung: 12 capitals, ~114 px at 14.
	self.heatTierLbl = Theme.text(heat, "label", "", C.WARN)
	self.heatTierLbl.Name = "HeatTier"
	self.heatTierLbl.Size = UDim2.fromOffset(122, 17)
	self.heatTierLbl.Position = UDim2.fromOffset(48, 0)
	self.heatTierLbl.TextXAlignment = Enum.TextXAlignment.Left
	Theme.maxSize(self.heatTierLbl, 17, 14)

	self.heatVal = Theme.text(heat, "num", "0", C.INK)
	self.heatVal.Size = UDim2.fromOffset(94, 17)
	self.heatVal.Position = UDim2.new(1, -94, 0, 0)
	self.heatVal.TextXAlignment = Enum.TextXAlignment.Right

	local ht = Instance.new("Frame")
	ht.Size = UDim2.new(1, 0, 0, 8)
	ht.Position = UDim2.fromOffset(0, 23)
	ht.BackgroundColor3 = C.LINE
	ht.BorderSizePixel = 0
	ht.Parent = heat
	Theme.corner(ht, 4)
	local hf = Instance.new("Frame")
	hf.Size = UDim2.fromScale(0, 1)
	hf.BackgroundColor3 = C.FLAT
	hf.BorderSizePixel = 0
	hf.Parent = ht
	Theme.corner(hf, 4)
	self.heatFill = hf

	-- Row 3: what the rung means on the floor. A value, so white.
	self.heatNote = Theme.text(heat, "label", "CLEAN", C.INK)
	self.heatNote.Name = "HeatNote"
	self.heatNote.Size = UDim2.new(1, 0, 0, 17)
	self.heatNote.Position = UDim2.fromOffset(0, 37)
	self.heatNote.TextXAlignment = Enum.TextXAlignment.Left
	Theme.maxSize(self.heatNote, 17, 14)

	-- Row 4: SUSPECT (caption) and the name on the file (value). 72 + 4 + 188:
	-- a 20-character display name is ~185 px at 14.
	self.heatSuspectCap = Theme.text(heat, "label", "SUSPECT", C.DIM)
	self.heatSuspectCap.Size = UDim2.fromOffset(72, 17)
	self.heatSuspectCap.Position = UDim2.fromOffset(0, 57)
	self.heatSuspectCap.TextXAlignment = Enum.TextXAlignment.Left
	Theme.maxSize(self.heatSuspectCap, 17, 14)
	self.heatSuspectCap.Visible = false

	self.heatSuspect = Theme.text(heat, "label", "", C.INK)
	self.heatSuspect.Name = "HeatSuspect"
	self.heatSuspect.Size = UDim2.fromOffset(188, 17)
	self.heatSuspect.Position = UDim2.new(1, -188, 0, 57)
	self.heatSuspect.TextXAlignment = Enum.TextXAlignment.Right
	Theme.maxSize(self.heatSuspect, 17, 14)
	self.heatSuspect.Visible = false

	-- ── left rail: bail, under Heat, only while somebody is inside ──
	-- Red edge and caption because red is arrest (DESIGN_SYSTEM §2); gold on
	-- the price caption because it is money; every value white.
	local bail = Theme.panel(root, "Bail")
	bail.Size = UDim2.fromOffset(RAIL_W, BAIL_H)
	bail.Position = UDim2.fromOffset(RAIL_X, RAIL_Y + BANK_H + GAP + HEAT_H + GAP)
	bail.BackgroundTransparency = 0.18
	bail.Visible = false
	Theme.padding(bail, 8)
	self.bailCard = bail
	local bailStroke = bail:FindFirstChildOfClass("UIStroke")
	if bailStroke then
		bailStroke.Color = C.DOWN
		bailStroke.Thickness = 1.5
	end

	local bc = Theme.text(bail, "label", "IN CUSTODY", C.DOWN)
	bc.Size = UDim2.fromOffset(150, 17)
	bc.Position = UDim2.fromOffset(0, 0)
	bc.TextXAlignment = Enum.TextXAlignment.Left

	self.bailTime = Theme.text(bail, "num", "", C.INK)
	self.bailTime.Size = UDim2.fromOffset(110, 17)
	self.bailTime.Position = UDim2.new(1, -110, 0, 0)
	self.bailTime.TextXAlignment = Enum.TextXAlignment.Right

	self.bailName = Theme.text(bail, "label", "", C.INK)
	self.bailName.Size = UDim2.new(1, 0, 0, 26)
	self.bailName.Position = UDim2.fromOffset(0, 21)
	self.bailName.TextXAlignment = Enum.TextXAlignment.Left

	-- The currency is named on the caption, the number stays white: the same
	-- split as the shop's price chips. There are three currencies in this
	-- game and bail comes out of the one the quota is measured against.
	local pc = Theme.text(bail, "label", "BAIL · SHARED BANK", C.ACCENT)
	pc.Size = UDim2.fromOffset(170, 17)
	pc.Position = UDim2.fromOffset(0, 51)
	pc.TextXAlignment = Enum.TextXAlignment.Left

	self.bailPriceLbl = Theme.text(bail, "num", "—", C.INK)
	self.bailPriceLbl.Size = UDim2.fromOffset(110, 17)
	self.bailPriceLbl.Position = UDim2.new(1, -110, 0, 51)
	self.bailPriceLbl.TextXAlignment = Enum.TextXAlignment.Right

	-- Gold, because it is the one thing on this card you are meant to press.
	local btn = Theme.button(bail, "primary", "POST BAIL", 8)
	btn.Name = "PostBail"
	btn.Size = UDim2.new(1, 0, 0, 30)
	btn.Position = UDim2.fromOffset(0, 74)
	Theme.maxSize(btn, 18, 14)
	-- starts disabled so the first render's state and `_bailEnabled` agree
	Theme.setEnabled(btn, false)
	self.bailBtn = btn
	btn.MouseButton1Click:Connect(function()
		self:_postBail()
	end)
	InputHints.hitPad(btn, function() self:_postBail() end) -- S4: 30 px -> 44 on touch

	-- What the person in the cell sees instead of the button. The server
	-- refuses self-bail; the card does not offer it.
	self.bailSelf = Theme.text(bail, "label", "A teammate has to post it.", C.INK)
	self.bailSelf.Size = UDim2.new(1, 0, 0, 17)
	self.bailSelf.Position = UDim2.fromOffset(0, 80)
	self.bailSelf.TextXAlignment = Enum.TextXAlignment.Left
	self.bailSelf.Visible = false

	-- A refusal (insufficient funds, somebody else already paid). Wraps to
	-- two lines rather than shrinking: TextScaled turns wrapping on, and the
	-- 14 floor holds the size.
	self.bailStatus = Theme.text(bail, "label", "", C.DOWN)
	self.bailStatus.Size = UDim2.new(1, 0, 0, BAIL_STATUS_H - 4)
	self.bailStatus.Position = UDim2.fromOffset(0, 108)
	self.bailStatus.TextXAlignment = Enum.TextXAlignment.Left
	self.bailStatus.TextYAlignment = Enum.TextYAlignment.Top
	Theme.maxSize(self.bailStatus, 16, 14)
	self.bailStatus.Visible = false

	-- The bar wants to be dead centre, but the rail now owns the left edge, so
	-- on a narrow window it has to give way. _layout does that; AbsoluteSize
	-- only fires when the window actually changes, so this costs nothing.
	local barScale = Instance.new("UIScale")
	barScale.Parent = bar
	self.barScale = barScale
	local bailScale = Instance.new("UIScale")
	bailScale.Parent = bail
	self.bailScale = bailScale
	self.heatHL = hl

	-- PHONE: the authored (desktop) geometry of everything the compact
	-- layout moves, so leaving compact puts every pixel back
	self:_captureHome()
	self:_layout()
	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:_layout()
	end)
	Screen.onChanged(parent, function()
		Screen.fitRoot(parent, root)
		self:_layout()
	end)

	return self
end

--[[
	Place the top-centre bar so that it is centred on screen where there is room
	and never underneath — or off the far side of — anything.

	The rail wins every tie. On an 800-wide window the rail plus a full-width
	bar is 814 pixels, so the bar shrinks to fit; the Bank does not, because the
	Bank is the number the game is about (DESIGN.md §1).
]]
function HUDPanel:_layout()
	local avail = self.root.AbsoluteSize.X
	if avail <= 0 then return end
	-- ONE HUD (2026-10-14): the phone strip on every screen (HudZones.oneHud)
	if self.gui and HudZones.oneHud(self.gui) then
		self:_layoutCompact()
		return
	end
	if self._compact then
		self._compact = false
		self:_restoreHome()
	end

	local leftEdge = RAIL_X + RAIL_W + GAP * 2
	local room = math.max(avail - leftEdge - GAP, 160)
	local scale = math.min(1, room / W)
	self.barScale.Scale = scale

	local scaledW = W * scale
	self.bar.Position = UDim2.fromOffset(math.max((avail - scaledW) / 2, leftEdge), RAIL_Y)
end

--[[
	PHONE (2026-10-11), then MOBILE HUD v2 (2026-10-14). On a landscape
	phone (UI/Screen's compact rule: a screen under 600 real px tall) the
	desktop HUD took a third of the screen. The 10-11 pass moved the bar and
	the Bank into Roblox's strip, packed left from the buttons' edge, and the
	owner found it "kind of off-centered", with the Bank and Heat as two
	more panels. v2, the approved mock (docs/mockups/mobile_hud/sheet.png):

	  * ONE slim strip (HudZones.strip: 360 x 36, centred on the safe area,
	    clear of Roblox's buttons): DAY n/7 · clock · QUOTA $40K / $90K over
	    a small bar · BANK $50,000. The Bank is the only gold number on it.
	    On a narrow phone (667x375) it is 188 wide: DAY, clock, the Bank,
	    and the quota as the bar along its bottom.
	  * Heat is a chip top-right (HudZones.status, 96 x 28): HEAT and the
	    value; its edge still pulses in the rung's colour.
	  * Bail rides under the chip; the "who moved the Bank" chip under the
	    strip's Bank.
	Every line is 11-15 real px (TextScaled under a cap, floor 11). Native
	pixels, no UIScale shrink. Leaving compact restores the captured desktop
	geometry exactly (_captureHome / _restoreHome).
]]
local HOME_PROPS = { "Position", "Size", "Visible", "AnchorPoint", "BackgroundTransparency", "ZIndex" }
local MOBILE_CAP = "MobileHudCap" -- MOBILE HUD (2026-10-14): a cap compact adds and leaving takes away

function HUDPanel:_homeList(): { Instance }
	return {
		self.bar, self.dayLbl, self.beatLbl, self.clockLbl, self.phaseLbl, self.quotaLbl, self.shortLbl,
		self.bankCard, self.bankCap, self.bankLbl, self.deltaChip,
		self.heatPanel, self.heatHL, self.heatTierLbl, self.heatVal, self.heatFill.Parent, self.heatNote,
		self.heatSuspectCap, self.heatSuspect, self.bailCard,
		-- MOBILE HUD (2026-10-14): the phase / quota track moves into the strip
		self.phaseFill.Parent,
	}
end

function HUDPanel:_captureHome()
	self._home = {}
	for _, inst in ipairs(self:_homeList()) do
		local rec: any = {}
		for _, p in ipairs(HOME_PROPS) do rec[p] = (inst :: any)[p] end
		local pad = inst:FindFirstChildOfClass("UIPadding")
		if pad then rec.pad = { pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight } end
		local tc = inst:FindFirstChildOfClass("UITextSizeConstraint")
		if tc then
			rec.min = tc.MinTextSize
			rec.max = tc.MaxTextSize
		end
		if inst:IsA("TextLabel") then
			rec.text = inst.Text
			rec.xAlign = inst.TextXAlignment
			rec.colour = inst.TextColor3
		end
		local stroke = inst:FindFirstChildOfClass("UIStroke")
		if stroke then rec.stroke = stroke.Enabled end
		local corner = inst:FindFirstChildOfClass("UICorner")
		if corner then rec.corner = corner.CornerRadius end
		self._home[inst] = rec
	end
end

-- MOBILE HUD (2026-10-14): the pieces compact hides that the renderer never
-- shows or hides itself, so leaving compact shows them again
function HUDPanel:_compactHides(): { [Instance]: boolean }
	return {
		[self.beatLbl] = true, [self.phaseLbl] = true, [self.shortLbl] = true,
		[self.heatTierLbl] = true, [self.heatFill.Parent :: Instance] = true, [self.heatNote] = true,
		[self.heatHL] = true, [self.bankCap] = true, [self.quotaLbl] = true,
	}
end

function HUDPanel:_restoreHome()
	local hides = self:_compactHides()
	for inst, rec in pairs(self._home or {}) do
		for _, p in ipairs(HOME_PROPS) do
			-- Visible is the renderer's for most of these: only the pieces
			-- compact hides outright get theirs back
			if p ~= "Visible" or hides[inst] then
				(inst :: any)[p] = rec[p]
			end
		end
		local pad = inst:FindFirstChildOfClass("UIPadding")
		if pad and rec.pad then
			pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight = rec.pad[1], rec.pad[2], rec.pad[3], rec.pad[4]
		end
		local tc = inst:FindFirstChildOfClass("UITextSizeConstraint")
		if tc and tc.Name == MOBILE_CAP then
			tc:Destroy()
		elseif tc and rec.min then
			tc.MinTextSize = rec.min
			tc.MaxTextSize = rec.max
		end
		if rec.xAlign then (inst :: any).TextXAlignment = rec.xAlign end
		-- the caption's words and colour, and the heat caption's: tick and
		-- _renderHeat never write these, so they are put back here
		if (inst == self.bankCap or inst == self.heatHL) and rec.text then
			(inst :: any).Text = rec.text;
			(inst :: any).TextColor3 = rec.colour
		end
		local stroke = inst:FindFirstChildOfClass("UIStroke")
		if stroke and rec.stroke ~= nil then stroke.Enabled = rec.stroke end
		local corner = inst:FindFirstChildOfClass("UICorner")
		if corner and rec.corner then corner.CornerRadius = rec.corner end
	end
	for _, sep in ipairs(self._seps or {}) do sep.Visible = false end
	if self._quotaCap then self._quotaCap.Visible = false end
	self.bailScale.Scale = 1
	self._deltaY = nil
	self._deltaX = nil
end

local function setPad(inst: Instance, px: number)
	local pad = inst:FindFirstChildOfClass("UIPadding")
	if pad then
		local u = UDim.new(0, px)
		pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight = u, u, u, u
	end
end

-- A cap (and the 11 px floor) on a scaled label: an existing constraint is
-- retuned, a missing one is added under MOBILE_CAP and removed on restore.
-- ONE HUD (2026-10-14): `k` is the design's scale (HudZones.scale): the cap
-- and the floor grow with it (11 -> 18 px at 1393x841).
local function cap(inst: Instance, maxPx: number, k: number?)
	local f = k or 1
	local tc = inst:FindFirstChildOfClass("UITextSizeConstraint")
	if not tc then
		local n = Instance.new("UITextSizeConstraint")
		n.Name = MOBILE_CAP
		n.Parent = inst
		tc = n
	end
	local c = tc :: UITextSizeConstraint
	local mx = math.floor(maxPx * f + 0.5)
	c.MaxTextSize = mx
	c.MinTextSize = math.min(math.floor(11 * f + 0.5), mx)
end

local function place(inst: GuiObject, x: number, y: number, w: number, h: number)
	inst.AnchorPoint = Vector2.zero
	inst.Position = UDim2.fromOffset(x, y)
	inst.Size = UDim2.fromOffset(w, h)
end

function HUDPanel:_layoutCompact()
	self._compact = true
	local z = HudZones.get(self.gui)
	-- ONE HUD (2026-10-14): the phone's numbers times k (1 on a phone, 1.6 at
	-- 1393x841). Everything below is in design px; `P` places in real px.
	local k = z.k or 1
	local function P(inst: GuiObject, x: number, y: number, w: number, h: number)
		place(inst, math.floor(x * k + 0.5), math.floor(y * k + 0.5), math.floor(w * k + 0.5), math.floor(h * k + 0.5))
	end
	-- root coordinates start under Roblox's strip (IgnoreGuiInset is off)
	local inset = Screen.topInset()
	if inset <= 0 then inset = 36 end
	-- REAL DEVICE (2026-10-21): measured, not assumed (Screen.guiOrigin): the
	-- gui's real top on the true screen, whatever the device's top inset
	local gy = Screen.guiOrigin(self.gui).Y
	if gy > 0 then inset = gy end
	local s = z.strip
	local narrow = z.narrow
	local sy = s.y - inset
	local H = s.h / k -- design px
	local SW = s.w / k

	-- separators and the QUOTA caption: compact-only pieces, built once
	if not self._seps then
		self._seps = {}
		for i = 1, 3 do
			local f = Instance.new("Frame")
			f.Name = "MobileSep" .. i
			f.BackgroundColor3 = C.LINE
			f.BorderSizePixel = 0
			f.Size = UDim2.fromOffset(1, 20)
			f.Visible = false
			f.Parent = self.bar
			table.insert(self._seps, f)
		end
		local q = Theme.text(self.bar, "label", "QUOTA", C.DIM)
		q.Name = "MobileQuotaCap"
		q.TextXAlignment = Enum.TextXAlignment.Left
		q.Visible = false
		Theme.maxSize(q, 11, 11)
		self._quotaCap = q
	end
	cap(self._quotaCap, 11, k)

	-- the strip
	local bar = self.bar
	self.barScale.Scale = 1
	place(bar, s.x, sy, s.w, s.h)
	setPad(bar, 0)
	bar.BackgroundTransparency = 0.12
	for inst in pairs(self:_compactHides()) do
		(inst :: GuiObject).Visible = false
	end

	local cy = math.floor((H - 18) / 2)
	local track = self.phaseFill.Parent :: Frame
	local bank = self.bankCard
	local bankX, bankW
	if not narrow then
		-- 10 | DAY 54 | sep | clock 42 | sep | QUOTA 100 | sep | BANK 120 | 10
		P(self.dayLbl, 10, cy, 54, 18)
		P(self.clockLbl, 72, cy, 42, 18)
		local qx, qw = 122, 100
		self._quotaCap.Visible = true
		P(self._quotaCap, qx, 7, 36, 13)
		self.quotaLbl.Visible = true
		P(self.quotaLbl, qx + 34, 7, qw - 34, 13)
		self.quotaLbl.TextXAlignment = Enum.TextXAlignment.Right
		track.Visible = true
		P(track, qx, 23, qw, 4)
		for i, x in ipairs({ 68, 118, 226 }) do
			local sep = self._seps[i]
			P(sep, x, math.floor((H - 20) / 2), 1 / k, 20)
			sep.Visible = true
		end
		bankX, bankW = 230, SW - 10 - 230
	else
		-- 188: DAY · clock · the Bank, the quota as the bar underneath
		P(self.dayLbl, 12, cy - 2, 52, 18)
		P(self.clockLbl, 66, cy - 2, 42, 18)
		track.Visible = true
		P(track, 10, H - 6, SW - 20, 3)
		self._quotaCap.Visible = false
		for _, sep in ipairs(self._seps) do sep.Visible = false end
		bankX, bankW = 112, SW - 12 - 112
	end
	cap(self.dayLbl, 15, k)
	cap(self.clockLbl, 15, k)
	cap(self.quotaLbl, 11, k)
	self.dayLbl.TextXAlignment = Enum.TextXAlignment.Left
	self.clockLbl.TextXAlignment = Enum.TextXAlignment.Center

	-- the Bank: a transparent card over the strip's last block, so its
	-- number, its colour and its delta chip keep working as they are
	place(bank, s.x + math.floor(bankX * k + 0.5), sy, math.floor(bankW * k + 0.5), s.h)
	setPad(bank, 0)
	bank.BackgroundTransparency = 1
	bank.ZIndex = bar.ZIndex + 1
	local bs = bank:FindFirstChildOfClass("UIStroke")
	if bs then bs.Enabled = false end
	if not narrow then
		self.bankCap.Visible = true
		self.bankCap.Text = "BANK"
		self.bankCap.TextColor3 = C.DIM
		P(self.bankCap, 0, math.floor((H - 13) / 2) + 1, 30, 13)
		cap(self.bankCap, 11, k)
		P(self.bankLbl, 32, cy, bankW - 32, 18)
	else
		P(self.bankLbl, 0, cy - 2, bankW, 18)
	end
	self.bankLbl.TextXAlignment = Enum.TextXAlignment.Right
	cap(self.bankLbl, 15, k)

	-- the heat chip, top-right: HEAT and the value
	local st = z.status
	local sth, stw = st.h / k, st.w / k
	local heat = self.heatPanel
	setPad(heat, 0)
	place(heat, st.x, st.y - inset, st.w, st.h)
	local hc = heat:FindFirstChildOfClass("UICorner")
	if hc then hc.CornerRadius = UDim.new(0, math.floor(st.h / 2)) end
	self.heatHL.Visible = true
	P(self.heatHL, 9, math.floor((sth - 13) / 2), 34, 13)
	self.heatHL.TextColor3 = C.DIM
	cap(self.heatHL, 11, k)
	P(self.heatVal, 40, math.floor((sth - 16) / 2), stw - 49, 16)
	cap(self.heatVal, 13, k)
	self.heatSuspectCap.Visible = false
	self.heatSuspect.Visible = false

	-- Bail under the chip, right-aligned (its authored card at 220/280:
	-- 14 px lines -> 11); the delta chip under the strip's Bank
	local bailW = 220 * k
	self.bailScale.Scale = bailW / RAIL_W
	self.bailCard.Position = UDim2.fromOffset(st.x + st.w - bailW, st.y + st.h + math.floor(4 * k) - inset)
	local chipW = 140
	self.deltaChip.Size = UDim2.fromOffset(math.floor(chipW * k + 0.5), math.floor(24 * k + 0.5))
	self._deltaX = math.floor((bankW - chipW) * k + 0.5)
	self._deltaY = math.floor((H + 4) * k + 0.5)
	self._heatH = st.h
end

-- Merge whatever arrived. Fields we do not know about are kept: other lanes
-- write the servers, and a field appearing is not a reason to drop the packet.
function HUDPanel:setState(patch: any)
	if type(patch) ~= "table" then return end

	local prevBank = self.state.bank
	for k, v in pairs(patch) do
		self.state[k] = v
	end

	if patch.phase then
		self.phaseTotal = Config.PHASE_DURATION[patch.phase] or math.max(tonumber(patch.timeLeft) or 1, 1)
	end

	-- Only chip a move that a player actually made.
	--   * the first balance we ever see is the run being set up, not a trade
	--   * PREP / SETTLEMENT / DEBRIEF / COLLAPSE move the Bank by machinery —
	--     force-closes at the bell and the opening float — and attributing
	--     those to "TEAM" is a lie dressed up as information
	-- Trading and the shop are the two phases where a change had an author.
	local bank = tonumber(self.state.bank)
	local phase = tostring(self.state.phase or "")
	local attributable = (phase == Config.PHASE.TRADING) or (phase == Config.PHASE.SHOP)
	if bank and not self._seenBank then
		self._seenBank = true
	elseif bank and prevBank and attributable and math.abs(bank - prevBank) >= 1 then
		self:_showDelta(bank - prevBank, patch.bankMove)
	end
end

-- Called when THIS client did something that moves the bank, so the next
-- change can be attributed to the player rather than the room.
function HUDPanel:noteLocalAction()
	self._localActionAt = os.clock()
end

function HUDPanel:setHeat(payload: any)
	local heat, max, top = parseHeat(payload)
	self.heat = math.clamp(heat, 0, max)
	self.heatMax = max
	self.heatTop = top

	-- The ladder. Only a payload that carries `tier` replaces it, the same
	-- rule as `custody` below. `suspect` beats the contributions guess: it is
	-- the server's own answer to "whose name is on it".
	if type(payload) == "table" and tonumber(payload.tier) then
		self.heatTier = tonumber(payload.tier)
		self.heatTierLabel = if type(payload.tierLabel) == "string" then payload.tierLabel else nil
		self.heatTierNote = if type(payload.tierNote) == "string" then payload.tierNote else nil
		if type(payload.suspect) == "string" then self.heatTop = payload.suspect end
	end

	-- The cell travels in the same snapshot. Only a payload that carries
	-- `custody` replaces it, so an older shape cannot empty the card.
	if type(payload) == "table" then
		if type(payload.custody) == "table" then
			local list = {}
			for _, row in ipairs(payload.custody) do
				if type(row) == "table" and type(row.name) == "string" then
					table.insert(list, { name = row.name, left = tonumber(row.secondsLeft) or 0 })
				end
			end
			self.custody = list
		end
		local price = tonumber(payload.bailPrice)
		if price then self._bailPrice = price end
	end
end

-- ── bail ───────────────────────────────────────────────────────────
-- `fn(targetUsername)` sends the request. HUD.client owns the remote.
function HUDPanel:setBailHandler(fn: (string) -> ())
	self._bailHandler = fn
end

-- True between a click and its answer, so HUD.client can tell a bail refusal
-- from any other TradeResult error when the server does not tag it.
function HUDPanel:bailPending(): boolean
	return os.clock() < self._bailPendingUntil
end

function HUDPanel:bailError(message: string)
	self._bailPendingUntil = 0
	local m = tostring(message)
	self.bailStatus.Text = string.upper(string.sub(m, 1, 1)) .. string.sub(m, 2)
	self._bailErrorUntil = os.clock() + BAIL_ERROR_HOLD
	self:_renderBail()
end

function HUDPanel:_postBail()
	local first = self.custody[1]
	if not first or not self._bailHandler then return end
	if not self._bailEnabled or self:bailPending() then return end
	self._bailPendingUntil = os.clock() + BAIL_PENDING_FOR
	self._bailErrorUntil = 0
	self._bailHandler(first.name)
	self:_renderBail()
end

--[[
	What the bail card says, as data (L1a, 2026-10-04: B18). The HUD card
	and the desk shop's POST BAIL row both draw THIS, so the two can never
	disagree about who is inside, what it costs, or whether the button is
	live. nil = nobody is in custody.
]]
function HUDPanel:bailView(): any
	local list = self.custody
	if #list == 0 then return nil end

	-- Keyed on the username, drawn as the display name (shared/Names).
	local first = list[1]
	local name = Names.upperForUser(first.name)
	if #list > 1 then
		name = ("%s  +%d MORE"):format(name, #list - 1)
	end
	local price = self._bailPrice

	local me = Players.LocalPlayer and Players.LocalPlayer.Name
	local inside = false
	for _, row in ipairs(list) do
		if row.name == me then inside = true end
	end

	local enabled, caption
	if inside then
		enabled, caption = false, "POST BAIL"
	elseif self:bailPending() then
		enabled, caption = false, "POSTING…"
	elseif price and (tonumber(self.state.bank) or 0) < price then
		-- Presentation only; Bank:debit is the authority and refuses on its own.
		enabled, caption = false, "THE FIRM CANNOT COVER IT"
	else
		enabled, caption = true, "POST BAIL"
	end

	local showStatus = os.clock() < self._bailErrorUntil
	return {
		name = name,
		time = Format.clock(first.left) .. " LEFT",
		price = if price then Format.money(price) else "—",
		inside = inside,
		enabled = enabled,
		caption = caption,
		status = if showStatus then self.bailStatus.Text else nil,
	}
end

-- The click, from either surface (the card's button, the desk shop's row).
function HUDPanel:postBail()
	self:_postBail()
end

function HUDPanel:_renderBail()
	local v = self:bailView()
	if not v then
		self.bailCard.Visible = false
		self._bailPendingUntil = 0
		self._bailErrorUntil = 0
		return
	end
	self.bailCard.Visible = true

	self.bailName.Text = v.name
	self.bailTime.Text = v.time
	self.bailPriceLbl.Text = v.price

	self.bailBtn.Visible = not v.inside
	self.bailSelf.Visible = v.inside

	self.bailBtn.Text = v.caption
	if v.enabled ~= self._bailEnabled then
		self._bailEnabled = v.enabled
		Theme.setEnabled(self.bailBtn, v.enabled)
	end

	local showStatus = v.status ~= nil
	self.bailStatus.Visible = showStatus
	self.bailCard.Size = UDim2.fromOffset(RAIL_W, showStatus and (BAIL_H + BAIL_STATUS_H) or BAIL_H)
end

function HUDPanel:_showDelta(delta: number, move: any)
	local who: string? = nil
	if type(move) == "table" and type(move.who) == "string" then
		who = move.who
	end

	local mine = (os.clock() - self._localActionAt) <= ATTRIBUTION_WINDOW
	local tag: string
	if who then
		tag = Names.upperForUser(who)
	elseif mine then
		tag = "YOU"
	else
		tag = "TEAM"
	end

	self._deltaToken += 1
	local token = self._deltaToken

	local dir = Format.direction(delta, 0.5)
	local colour = Theme.dirColor(dir)
	self.deltaTxt.Text = ("%s  %s"):format(Format.pnl(delta), tag)
	self.deltaTxt.TextColor3 = colour
	self.deltaTxt.TextTransparency = 0
	self.deltaChip.Visible = true
	self.deltaChip.BackgroundTransparency = 0.25
	-- slides up into place from just below, inside the Bank card
	-- (PHONE: under the Heat card, see _layoutCompact)
	local dy = self._deltaY or 60
	local dx = self._deltaX or 0 -- MOBILE HUD (2026-10-14): right-aligned under the strip's Bank
	self.deltaChip.Position = UDim2.fromOffset(dx, dy + 5)
	TweenService:Create(self.deltaChip, Theme.TWEEN.BASE, {
		Position = UDim2.fromOffset(dx, dy),
	}):Play()

	-- The card edge takes the direction colour for the same beat. The Bank is
	-- shared, so a move you did not make has to be catchable out of the corner
	-- of your eye, not only by reading the chip.
	local stroke = self.bankStroke
	if stroke and not self._compact then -- MOBILE HUD (2026-10-14): no box round the strip's Bank
		stroke.Color = colour
		stroke.Thickness = 2
		stroke.Transparency = 0
	end

	task.delay(DELTA_HOLD, function()
		if self._deltaToken ~= token then return end
		TweenService:Create(self.deltaChip, Theme.TWEEN.SLOW, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(self.deltaTxt, Theme.TWEEN.SLOW, { TextTransparency = 1 }):Play()
		if stroke then
			TweenService:Create(stroke, Theme.TWEEN.SLOW, { Color = C.LINE, Thickness = 1 }):Play()
		end
		task.delay(0.55, function()
			if self._deltaToken ~= token then return end
			self.deltaChip.Visible = false
			self.deltaTxt.TextTransparency = 0
		end)
	end)
end

--[[
	PERF (2026-10-18): the redraw stages its writes and flushes only the ones
	that change anything. Measured in Play: the HUD's TextLabel.Text setter was
	5.7 ms/s of client Lua at 10 Hz, almost all of it rewriting the same
	strings (a Text write costs a re-layout even when the value is the same).
	Staged, not compared at once, because the SHOP branch overrides the day
	and beat lines in the same redraw: a label is written once, with its last
	value.
]]
local pending: { [Instance]: { [string]: any } } = {}
local function put(inst: Instance, prop: string, value: any)
	local p = pending[inst]
	if not p then
		p = {}
		pending[inst] = p
	end
	p[prop] = value
end
local function flush()
	for inst, props in pairs(pending) do
		local i: any = inst
		for prop, value in pairs(props) do
			if i[prop] ~= value then i[prop] = value end
		end
	end
	table.clear(pending)
end
-- the same, for the heat chip's straight-line writes
local function setIf(inst: any, prop: string, value: any)
	if inst[prop] ~= value then inst[prop] = value end
end

-- ───────────────────────────────────────────────────────────────────
-- tick — runs the clock down locally between packets, then redraws
-- ───────────────────────────────────────────────────────────────────
function HUDPanel:tick(dt: number)
	local st = self.state
	if st.phase ~= Config.PHASE.LOBBY then
		st.timeLeft = math.max((tonumber(st.timeLeft) or 0) - dt, 0)
	end
	-- the sentence runs down between packets the same way the clock does
	for _, row in ipairs(self.custody) do
		row.left = math.max(row.left - dt, 0)
	end

	local now = os.clock()
	if now - self._lastDraw < (1 / REDRAW_HZ) then return end
	self._lastDraw = now

	local bank = tonumber(st.bank) or 0
	local quota = tonumber(st.quota) or 0
	local day = tonumber(st.day) or 0
	local left = tonumber(st.timeLeft) or 0
	local phase = tostring(st.phase or Config.PHASE.LOBBY)

	--[[
		DAY 3 / 7, not DAY 3.

		A run has a finish line now, and the single most useful thing the HUD
		can tell you in the back half is how close it is: whether to push for
		one more leveraged swing or sit on what you have is the entire decision
		of the last two days, and you cannot make it without the denominator.
		The last day says FINAL DAY outright, in the accent colour.
	]]
	local cap = tonumber(st.dayCap) or 0
	if day <= 0 then
		put(self.dayLbl, "Text", "LOBBY")
		put(self.dayLbl, "TextColor3", C.INK)
	elseif cap > 0 and day >= cap then
		put(self.dayLbl, "Text", "FINAL DAY")
		put(self.dayLbl, "TextColor3", C.ACCENT)
	elseif cap > 0 then
		-- MOBILE HUD (2026-10-14): "DAY 1/7" in the phone strip
		put(self.dayLbl, "Text", (if self._compact then "DAY %d/%d" else "DAY %d / %d"):format(day, cap))
		put(self.dayLbl, "TextColor3", C.INK)
	else
		put(self.dayLbl, "Text", Format.day(day))
		put(self.dayLbl, "TextColor3", C.INK)
	end
	-- The beat only means something inside the trading phase. Round keeps its
	-- last beat set after the bell, so without this the HUD sits in the shop
	-- still insisting it is the final seconds.
	put(self.beatLbl, "Text", (phase == Config.PHASE.TRADING) and tostring(st.beat or "") or "")
	put(self.phaseLbl, "Text", phase)
	put(self.clockLbl, "Text", Format.clock(left))
	put(self.clockLbl, "TextColor3", (phase == Config.PHASE.TRADING and left <= 30) and C.DOWN or C.INK)

	put(self.bankLbl, "Text", Format.money(bank))
	-- green only when it means something: the quota is covered
	-- MOBILE HUD (2026-10-14): on the phone strip the Bank is its one gold number
	put(self.bankLbl, "TextColor3", (quota > 0 and bank >= quota) and C.UP or (if self._compact then C.ACCENT else C.INK))

	put(self.quotaLbl, "Text", quota > 0 and ("QUOTA " .. Format.money(quota)) or "QUOTA —")
	if self._compact then
		-- MOBILE HUD (2026-10-14): "$40K / $90K" beside the strip's QUOTA caption
		put(self.quotaLbl, "Text", if quota > 0 then ("%s / %s"):format(Format.moneyShort(bank), Format.moneyShort(quota)) else "—")
	end
	if quota > 0 and bank < quota then
		put(self.shortLbl, "Text", "SHORT " .. Format.money(quota - bank))
		put(self.shortLbl, "TextColor3", C.DOWN)
	elseif quota > 0 then
		put(self.shortLbl, "Text", "QUOTA MET")
		put(self.shortLbl, "TextColor3", C.UP)
	else
		put(self.shortLbl, "Text", "")
	end

	--[[
		The bar under QUOTA (L1a, 2026-10-04; the owner's ask of 2026-09-27).
		During TRADING it is the quota, not the clock: bank / quota, gold
		while short, green once met (the clock already has its own number top
		right). Every other phase keeps the phase fill; SHOP's is gold below.
	]]
	local frac = math.clamp(1 - (left / math.max(self.phaseTotal, 1)), 0, 1)
	local colour = C.DIM
	if phase == Config.PHASE.TRADING then
		local met = quota > 0 and bank >= quota
		frac = if quota > 0 then math.clamp(bank / quota, 0, 1) else 0
		colour = if met then C.UP elseif self._compact then C.INK else C.ACCENT
	end
	put(self.phaseFill, "Size", UDim2.fromScale(frac, 1))
	put(self.phaseFill, "BackgroundColor3", colour)

	-- Between days the bar is a shop sign, not a scoreboard. It used to keep
	-- saying DAY 1 / QUOTA $80,000 / QUOTA MET through the whole shop break,
	-- which read as if the day were still running (playtest 2026-09-27).
	if phase == Config.PHASE.SHOP then
		put(self.dayLbl, "Text", "SHOP")
		put(self.dayLbl, "TextColor3", C.INK)
		put(self.beatLbl, "Text", if day > 0 and cap > 0
			then ("DAY %d OF %d CLOSED · %d LEFT"):format(day, cap, cap - day)
			elseif day > 0 then Format.day(day) .. " CLOSED"
			else "")
		put(self.phaseLbl, "Text", "NEXT DAY IN")
		put(self.quotaLbl, "Text", "")
		put(self.shortLbl, "Text", "")
		-- MOBILE HUD (2026-10-14): gold stays the Bank's on the phone strip
		put(self.phaseFill, "BackgroundColor3", if self._compact then C.DIM else C.ACCENT)
	end

	flush()
	self:_renderHeat()
	self:_renderBail()
end

function HUDPanel:_renderHeat()
	local max = math.max(self.heatMax, 1)
	local f = math.clamp(self.heat / max, 0, 1)

	setIf(self.heatFill, "Size", UDim2.fromScale(f, 1))
	-- MOBILE HUD (2026-10-14): "0/100" in the phone's heat chip
	setIf(self.heatVal, "Text", (if self._compact then "%d/%d" else "%d / %d"):format(math.floor(self.heat + 0.5), math.floor(max)))

	-- The rung: the server's, or (older server) read off the value.
	local tier = self.heatTier
	local label, note = self.heatTierLabel, self.heatTierNote
	if tier == nil then
		tier = 0
		for i, row in ipairs(FALLBACK_TIERS) do
			if self.heat >= row.at then tier, label, note = i, row.label, row.note end
		end
	end
	local t = tier :: number

	-- Warm on the first two rungs, red (arrest, DESIGN_SYSTEM §2) from
	-- SURROUNDED on.
	local colour
	if t >= 3 then
		colour = C.DOWN
	elseif t >= 1 then
		colour = C.WARN
	else
		colour = C.FLAT
	end
	if t <= 0 then
		label = ""
		note = if self.heat > 0 then "NOTICED" else "CLEAN"
	end

	setIf(self.heatFill, "BackgroundColor3", colour)
	setIf(self.heatTierLbl, "Text", string.upper(label or ""))
	setIf(self.heatTierLbl, "TextColor3", colour)
	setIf(self.heatNote, "Text", string.upper(note or ""))
	setIf(self.heatNote, "TextColor3", if t >= 4 then C.DOWN else C.INK)

	-- Keyed on the username, drawn as the display name (shared/Names).
	local top = self.heatTop
	local showSuspect = top ~= nil and self.heat > 0
	-- MOBILE HUD (2026-10-14): the phone's heat chip has no suspect row
	-- (the chip's edge carries the rung); desktop as before
	setIf(self.heatSuspectCap, "Visible", showSuspect and not self._compact)
	setIf(self.heatSuspect, "Visible", showSuspect and not self._compact)
	if self._compact then
		setIf(self.heatVal, "TextColor3", if t >= 1 then colour else C.INK)
	elseif self.heatVal.TextColor3 ~= C.INK then
		setIf(self.heatVal, "TextColor3", C.INK)
	end
	if showSuspect and top then
		setIf(self.heatSuspect, "Text", Names.upperForUser(top))
	end

	-- The pulse starts on the first rung and speeds up as the meter fills. It
	-- is the only thing on the HUD that moves on its own, which is the point:
	-- it should be hard to ignore.
	if self.heatStroke then
		if t >= 1 then
			self._pulse += (1 / REDRAW_HZ) * (1.5 + f * 5)
			local wave = (math.sin(self._pulse * math.pi * 2) + 1) / 2
			setIf(self.heatStroke, "Color", colour)
			setIf(self.heatStroke, "Thickness", 1 + wave * (if t >= 3 then 2.5 else 1.0))
			setIf(self.heatStroke, "Transparency", 0.15 + (1 - wave) * 0.45)
		else
			setIf(self.heatStroke, "Color", C.LINE)
			setIf(self.heatStroke, "Thickness", 1)
			setIf(self.heatStroke, "Transparency", 0)
		end
	end
end

function HUDPanel:setVisible(v: boolean)
	self._wantVisible = v
	self.root.Visible = v and not self._aside -- ONE HUD (2026-10-15)
end

-- ONE HUD (2026-10-15): the strip, the heat chip and bail step aside while
-- the desk terminal is open (HudQueue.onAside), and come back on close
function HUDPanel:setAside(on: boolean)
	self._aside = on
	self.root.Visible = self._wantVisible ~= false and not on
end

return HUDPanel
