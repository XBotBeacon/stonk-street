--!strict
--[[
	Alerts — the moments.

	Everything in here is a thing that happens TO the room rather than something
	the player did. That distinction is the whole reason it is one module: these
	all arrive from the server at the same instant for every client, and the
	co-op payoff is four people reacting to the same rectangle at the same time.
	If one client drew it half a second late the joke would not land.

	Shapes:

	  * A random event TELEGRAPHS before it lands. The warning builds — a bar
	    runs down and the pulse speeds up — and then the headline slams. The gap
	    between the two is the "oh no", and it is the best three seconds in the
	    game, so the telegraph is not a subtitle, it is a countdown.
	  * Phase cards appear and disappear instantly. The clock is information, not
	    decoration (DESIGN_SYSTEM §5); a phase that fades in reads as a cutscene.
	  * The arrest is a sequence, not an event. Each step lands as it arrives
	    from the server so the room watches it happen: ding, doors, walk, cuff,
	    jail, release. Nothing here predicts the next step — if the server stops
	    sending, the strip just stops, which is correct.

	Every payload is read defensively. Other lanes are writing the servers that
	send these and the shapes will drift; a missing field must make the alert
	less specific, never make the client throw.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Names = require(Shared.Names)
local Theme = require(script.Parent.Theme)
local Screen = require(script.Parent:WaitForChild("Screen")) -- PHONE: compact rule + probe emulation
local HudZones = require(script.Parent:WaitForChild("HudZones")) -- MOBILE HUD (2026-10-14): the zone rects
local HudQueue = require(script.Parent:WaitForChild("HudQueue")) -- MOBILE HUD (2026-10-14): one pop-up at a time

local Alerts = {}
Alerts.__index = Alerts

local C = Theme.C

-- TODO(config): TOAST_HOLD — seconds a plain toast stays up
local TOAST_HOLD = 3.2
-- TODO(config): NEWS_TOAST_HOLD — seconds a headline toast stays up
local NEWS_TOAST_HOLD = 6.0
-- TODO(config): NEWS_TOAST_MAX — how many stack before the oldest is dropped
local NEWS_TOAST_MAX = 3
-- TODO(config): SLAM_HOLD — seconds a liquidation / arrest slam holds
local SLAM_HOLD = 1.6
-- TODO(config): ARREST_STRIP_HOLD — seconds an arrest step stays up with no
-- following step (the sequence normally replaces it long before this)
local ARREST_STRIP_HOLD = 12

local TELEGRAPH_TIME = Config.EVENT_TELEGRAPH_TIME
local BANNER_HOLD = Config.EVENT_BANNER_HOLD

-- The logical canvas every offset in this file is authored against. Must match
-- Menu.luau and LoadingScreen, or a toast and the menu behind it disagree
-- about how big a pixel is.
local CANVAS_H = 900
local CANVAS_SCALE_MIN, CANVAS_SCALE_MAX = 0.75, 2.00

--[[
	The display face, for the one line on a phase card that is the moment —
	DAY 3, QUOTA MET, THE FIRM COLLAPSED.

	It WAS LuckiestGuy, a rounded cartoon face, and that is the "kind of
	weird" font Andrew named in the notifications on 2026-09-29: every
	other surface in the game is Oswald over RobotoMono, and the one card
	that ends every run was in a comic face. It is now Theme's display
	role (Oswald Bold) at a large fixed size — the same voice as the
	terminal, just louder.
]]
local DISPLAY_FACE: Font = Theme.FACE.BLACK

-- Letter-spaced caps; Theme owns the device now so the PA banner can use it.
local track = Theme.tracked

--[[
	THE NOTIFICATION PASS, 2026-09-29.

	The owner: "the notification kind of sucks ... in the notifications the
	font is kind of weird." Two causes, both measurable:
	  * every banner label was `Theme.text`, i.e. TextScaled into a fixed box
	    14-38 tall, so each line rendered at whatever size its box allowed —
	    the kicker, the blurb, the news source and the arrest step all came
	    out under the 14px floor at 1393x841, and no two lines matched;
	  * the phase card's title was a cartoon face (see DISPLAY_FACE).

	Now every notification label is `Theme.fixed`: a set TextSize in a real
	face (Oswald for kickers and headlines, RobotoMono for numbers, Gotham
	only for the one-sentence blurb), with the BOX sized to the copy by
	`Theme.measure` rather than the copy squeezed to the box. The smallest
	size anywhere in this file is 16 logical = 14.95px at 841 tall.

	Layers are unchanged on purpose: the overlay stays at DisplayOrder 8,
	under the trading terminal (20). The owner said it is fine that the
	terminal covers them.
]]
local MIN_TEXT = 16

--[[
	THE FBI BOAT. The collapse card with a ViewportFrame in it, and in the
	viewport BOT_FBIBoat, which Round publishes to ReplicatedStorage.
	SetPieceModels at startup (PropLibrary is ServerStorage, which the client
	cannot see). It is a patrol boat arriving, bow first, lights going: not
	your boat, the one coming for you (HANDOFF_EVENTS_2 §4).

	The shot is framed off the hull rather than off numbers typed in here, so
	the prop can be rebuilt or re-imported at a different size or facing and
	the camera still finds it:
	  * the long horizontal axis of BOT_Hull is the boat's length
	  * the bow is whichever end BOT_Motors is NOT at
	  * the waterline is WATERLINE_ABOVE_KEEL over the hull's bottom, from
	    fbi_boat.py, where the keel sits below the origin on purpose
]]
local SCENE_Y, SCENE_H = 118, 212       -- between the title and the value box
local SCENE_SHIFT = SCENE_H + 8         -- how far everything under it moves down
local CARD_W, CARD_H = 660, 292
local WATERLINE_ABOVE_KEEL = 1.6
local BOAT_FOV = 40
local BOAT_APPROACH = 9                 -- studs it travels in before it stops
local BOAT_APPROACH_TIME = 4.5
local BOAT_FLASH = 0.22                 -- seconds per light-bar half-cycle
local NIGHT = Color3.fromRGB(8, 14, 28)
local WATER = Color3.fromRGB(18, 40, 70)
local WAKE = Color3.fromRGB(196, 212, 236)
local LIGHT_RED_ON, LIGHT_RED_OFF = Color3.fromRGB(255, 46, 46), Color3.fromRGB(70, 16, 20)
local LIGHT_BLUE_ON, LIGHT_BLUE_OFF = Color3.fromRGB(60, 120, 255), Color3.fromRGB(16, 24, 70)

-- A part's (or an oriented box's) world-axis-aligned centre and half size.
local function worldBox(cf: CFrame, size: Vector3): (Vector3, Vector3)
	local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
	local s = size / 2
	return cf.Position, Vector3.new(
		math.abs(r.X) * s.X + math.abs(u.X) * s.Y + math.abs(l.X) * s.Z,
		math.abs(r.Y) * s.X + math.abs(u.Y) * s.Y + math.abs(l.Y) * s.Z,
		math.abs(r.Z) * s.X + math.abs(u.Z) * s.Y + math.abs(l.Z) * s.Z)
end

local function findPart(model: Instance, name: string): BasePart?
	local p = model:FindFirstChild(name, true)
	if p and p:IsA("BasePart") then return p end
	return nil
end

--[[
	OCT3 LANE L3b (OPEN_ITEMS D6): the two FBI agents on the deck. The
	server (Services/SetPiecesParty) publishes BOT_FBIAgents to
	SetPieceModels: two NpcFactory rigs, already posed and anchored (one
	points at the lens, one has his arms folded), feet on y = 0, facing -Z.
	They stand just forward of the console, facing the bow, so they face
	the three-quarter lens. DECK_ABOVE_HULL is the deck surface over the
	hull's centre 1 stud bow-ward of it, measured by raycast on BOT_FBIBoat
	(2026-10-04: 0.99; it rises 0.18 per stud toward the bow).
]]
local DECK_ABOVE_HULL = 0.99
local AGENTS_FORWARD = 1.0
local function attachAgents(boat: Model, hullCentreY: number, bow: Vector3): Model?
	local folder = ReplicatedStorage:FindFirstChild("SetPieceModels")
	local tpl = folder and folder:FindFirstChild("BOT_FBIAgents")
	if not (tpl and tpl:IsA("Model")) then return nil end
	local m = tpl:Clone()
	m.Name = "FBIAgents"
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then d.Anchored = true end
	end
	local scale = tonumber(((Config :: any).FBI_AGENTS or {}).SCALE) or 1
	if scale ~= 1 then pcall(function() m:ScaleTo(scale) end) end
	local at = bow * AGENTS_FORWARD + Vector3.new(0, hullCentreY + DECK_ABOVE_HULL, 0)
	m:PivotTo(CFrame.lookAt(at, at + bow))
	m.Parent = boat
	return m
end

-- ───────────────────────────────────────────────────────────────────
-- payload readers. These exist so that a server change cannot crash a client.
-- ───────────────────────────────────────────────────────────────────
local function str(v: any, fallback: string): string
	if type(v) == "string" and v ~= "" then return v end
	return fallback
end

--[[
	ATTRIBUTION. Three systems can put a banner here — Events (the market),
	Fortune (the firm) and the bull — and until 2026-09-27 they all rendered
	identically, so "an event fired and I do not know what caused it" was a
	fair description of the game rather than a misreading of it.

	The kicker now carries WHO, the sub line carries HOW BAD. Both come off the
	packet (`source`, `tier`), both are signed server-side, and both degrade to
	the old behaviour if a packet arrives without them.
]]
local SEVERITY = { [1] = "MINOR", [2] = "SERIOUS", [3] = "MAJOR" }

local function kickerText(source: string?, label: string): string
	if type(source) == "string" and source ~= "" then
		return source .. "   ·   " .. label
	end
	return label
end

local function eventDef(id: any): any
	if type(id) ~= "string" then return nil end
	for _, e in ipairs(Config.EVENTS) do
		if e.id == id then return e end
	end
	return nil
end

local function tintColour(tint: any): Color3
	if tint == "up" then return C.UP end
	if tint == "down" then return C.DOWN end
	if tint == "warn" then return C.WARN end
	if typeof(tint) == "Color3" then return tint end
	return C.WARN
end

local function sourceDef(id: any): any
	if type(id) ~= "string" then return nil end
	for _, s in ipairs(Config.NEWS_SOURCES) do
		if s.id == id or s.handle == id then return s end
	end
	return nil
end

-- ───────────────────────────────────────────────────────────────────
function Alerts.new(parent: Instance)
	local self = setmetatable({}, Alerts)

	self._toastToken = 0
	self._slamToken = 0
	self._eventToken = 0
	self._arrestToken = 0
	self._sceneToken = 0
	self._newsToasts = {} :: { Frame }
	self.boatScene = nil :: any   -- built the first time the boat comes

	--[[
		The logical canvas, same device as Menu and LoadingScreen.

		Every offset in this file — a 760x92 banner, a 660x230 card — was a raw
		pixel count, and Roblox GUI is measured in real pixels, so on a large
		display every alert in the game shrank into a postage stamp in the
		middle of the screen. `root` is sized to `viewport / scale` and carries
		a UIScale, so all of those numbers become logical pixels against a
		canvas about 900 tall whatever the monitor is.

		Children that position with scale still land where they did; children
		with offsets now scale. Nothing below this had to change.
	]]
	local root = Theme.group(parent, "Alerts")
	root.Size = UDim2.fromScale(1, 1)
	self.root = root
	self.gui = parent

	local canvasScale = Instance.new("UIScale")
	canvasScale.Scale = 1
	canvasScale.Parent = root
	self.canvasScale = canvasScale

	self:_buildEventBanner()
	self:_buildCard()
	self:_buildSlam()
	self:_buildToast()
	self:_buildArrest()
	-- MOBILE HUD (2026-10-14): the phone's title card and phone push, on a
	-- layer of their own in screen px; the queue reads the compact rule here
	HudQueue.setGui(parent)
	self:_buildMobile()

	self:_fitCanvas()
	local function watch(cam: Camera?)
		if cam then
			cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
				self:_fitCanvas()
			end)
		end
	end
	watch(Workspace.CurrentCamera)
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		watch(Workspace.CurrentCamera)
		self:_fitCanvas()
	end)
	-- PHONE: a probe's BS_EmulateViewport, the notch, the input mode
	Screen.onChanged(parent, function() self:_fitCanvas() end)

	return self
end

-- See the note in `Alerts.new`. A scale-sized root plus a UIScale does not
-- work — the scale would multiply the screen rather than the contents — so
-- the root is sized in offsets and scaled back up by the same factor.
--[[
	THE BANNER'S GEOMETRY LIVES HERE AND NOWHERE ELSE.

	History that still matters: the size used to be written out twice (the
	builder and the slam animation) and the two drifted, so the blurb
	rendered below the gold border and over the world — the notification
	Andrew screenshotted twice. There is now no second copy to drift: the
	HEIGHT is not a constant at all, it is measured from the copy each time
	(`_layoutEvent`), and the width and paddings are these numbers.

	Reading order, top to bottom (frame 05's terminal grammar):
	    [SOURCE] chip · kicker label (grey-blue, tracked) ..... [TIER] chip
	    HEADLINE — Oswald Bold 34, white, the thing to read
	    blurb — one Gotham sentence, white (grey the label, never the value)
	    ───────── countdown hairline ─────────
	with a 4px accent bar down the left edge carrying the MEANING colour
	(warn while it telegraphs, then up / down / gold), and a gold hairline
	round the panel for structure.

	EVENT_Y moved 200 -> 234 so the banner no longer sits on top of the
	toast (y 180..222), which it used to overlap by 22px whenever a beat
	toast and an event coincided.
]]
local EVENT_W = 760
local EVENT_Y = 234
local EV_PAD_L, EV_PAD_R, EV_PAD_T, EV_PAD_B = 34, 22, 16, 14
local EV_INNER = EVENT_W - EV_PAD_L - EV_PAD_R   -- 704: headline and blurb width
local EV_KICK_H = 24          -- the kicker row, chips included
local EV_KICK = 16            -- kicker and chip text (the floor)
local EV_HEAD, EV_HEAD_LONG = 34, 30   -- headline; the second is for copy that will not fit on one line
local EV_BLURB = 17
local EV_TRACK_H = 3
local EV_SLIDE = 14           -- logical px it travels on the way in and out

-- toasts sit directly under the HUD's top bar, above the event banner
local TOAST_Y, TOAST_H = 180, 42
local TOAST_MAX_W = 660
-- REAL DEVICE (2026-10-21): the new-look toast (the push's light glass and navy ink)
local TOAST_GLASS = Color3.fromRGB(236, 240, 248)
local TOAST_INK = Color3.fromRGB(14, 22, 48)

-- news rows, bottom-left: LIVE + source on one line, the headline on up to two
local NEWS_W, NEWS_H, NEWS_GAP = 460, 88, 6

--[[
	SCALE, NOT OFFSET (L1a, 2026-10-04: B4; the owner's rule). The LIVE news
	card, the arrest strip and the centre slam are sized and placed in Scale.
	Their boxes are fractions of the canvas HEIGHT (SizeConstraint
	RelativeYY), so each keeps its authored proportions on any aspect ratio
	and lands at the same logical size as before on the ~900-tall canvas;
	everything inside them is Scale of its own box. The numbers below are the
	authored logical pixels, kept only to derive those fractions.

	Still offset on the canvas, on purpose: the event banner and the toast
	(their boxes are MEASURED from the copy every time, by Theme.measure and
	AutomaticSize, so their geometry is a text measurement rather than a
	layout choice) and the phase card (the FBI boat scene shifts its rows
	down by a fixed amount). Written down in ISSUES.md rather than risked.
]]
local CANVAS_REF = CANVAS_H   -- the logical height the fractions are taken against
local function ys(px: number): number return px / CANVAS_REF end
local NEWS_STACK_H = NEWS_TOAST_MAX * (NEWS_H + NEWS_GAP)
local NEWS_ROW_YS = NEWS_H / NEWS_STACK_H              -- one row, of the stack
local NEWS_STEP_YS = (NEWS_H + NEWS_GAP) / NEWS_STACK_H -- one row + gap
local SLAM_Y = 0.38   -- the slam's centre, down the canvas
local function nx(px: number): number return px / NEWS_W end  -- of the row's width
local function ny(px: number): number return px / NEWS_H end  -- of the row's height

function Alerts:_fitCanvas()
	local vp = Screen.viewport(self.gui) -- the camera, or a probe's emulation
	local scale = math.clamp(vp.Y / CANVAS_H, CANVAS_SCALE_MIN, CANVAS_SCALE_MAX)
	self.canvasScale.Scale = scale
	local cw, ch = math.floor(vp.X / scale), math.floor(vp.Y / scale)
	self.root.Size = UDim2.fromOffset(cw, ch)
	-- OFF-CENTRE (2026-10-14): the owner's phone showed the DAY card well
	-- left of the middle. The canvas was pinned top-left, so any gap
	-- between the canvas width and the area the gui really covers (a
	-- stale viewport, a gui still on its device insets) slid every centred
	-- card sideways. Pinned by its centre to the screen's centre, a
	-- mismatch can only grow or shrink it evenly. A probe's emulated
	-- screen sits at the top-left of Studio's window, so centre on that.
	local e = Screen.emulated(self.gui)
	self.root.AnchorPoint = Vector2.new(0.5, 0.5)
	self.root.Position = if e then UDim2.fromOffset(e.X / 2 - Screen.guiOrigin(self.gui).X, e.Y / 2 - Screen.guiOrigin(self.gui).Y) else UDim2.fromScale(0.5, 0.5) -- REAL DEVICE (2026-10-21): from the TRUE corner
	self:_placeForScreen(scale, cw, ch)
end

--[[
	PHONE (2026-10-11). On a landscape phone (UI/Screen's compact rule) the
	canvas is ~520 logical tall, not ~900, and three things broke:

	  * the news card, the arrest strip and the slam are sized as fractions
	    of a 900-tall canvas (B4), so they shrank to 58% while their fixed
	    16-17 px type did not: LIVE overflowed its badge, headlines ran out
	    of their rows. Compact takes the fractions against the canvas it
	    actually has, so every box keeps its authored logical size;
	  * the news stack sat bottom-left, under the thumbstick. Compact puts
	    ONE row (the newest) top-left under Roblox's buttons, in the left
	    column of Screen.compactGrid (the phone's NEWS app keeps the feed);
	  * the toast and the event banner were centred where the HUD's compact
	    Heat column now is. The toast takes the gap between the news column
	    and Heat; the banner goes under the news row, scaled down only if a
	    small phone is narrower than it.
	A desktop window (>= 600 real px tall) takes the first branch, which is
	the authored geometry, number for number.
]]
local NEWS_MAX_COMPACT = 1

function Alerts:_placeForScreen(s: number, cw: number, ch: number)
	-- ONE HUD (2026-10-14): the phone layout on every screen while
	-- MOBILE_HUD.DESKTOP is on (HudZones.oneHud); its px times z.k
	local compact = HudZones.oneHud(self.gui)
	self._compact = compact
	local refH = if compact then ch else CANVAS_REF
	local function rs(px: number): number return px / refH end

	-- the Scale (RelativeYY) boxes, against the canvas they live on
	self.slam.Size = UDim2.fromScale(rs(820), rs(150))
	self.arrestPanel.Size = UDim2.fromScale(rs(720), rs(72))
	self.arrestPanel.Position = UDim2.fromScale(0.5, if compact then 0.6 else 0.74)
	local stack = self.newsStack
	stack.Size = UDim2.fromScale(rs(NEWS_W), rs(NEWS_STACK_H))

	local bannerScale = self.eventBanner:FindFirstChildOfClass("UIScale")
	-- REAL DEVICE (2026-10-21): the new-look toast on ONE HUD, the old one off it
	self:_useToast(compact)
	if not compact then
		self._newsMax = NEWS_TOAST_MAX
		stack.Position = UDim2.fromScale(16 / 1490, 1 - ys(16))
		self._toastHome = UDim2.new(0.5, 0, 0, TOAST_Y)
		self.toastFrame.AnchorPoint = Vector2.new(0.5, 0)
		self._toastCap.MaxSize = Vector2.new(TOAST_MAX_W, TOAST_H)
		self._eventY = EVENT_Y
		if bannerScale then bannerScale.Scale = 1 end
		-- MOBILE HUD (2026-10-14): what the phone layout moves, at the
		-- values the builders set (so this is a no-op on a desktop that was
		-- never compact)
		stack.Visible = true
		self._slamPos = UDim2.fromScale(0.5, SLAM_Y)
		self.slamTitle.TextSize = 76
		self.slamSub.TextSize = 28
		self.arrestTxt.TextSize = 22
		self.toastFrame.Size = UDim2.fromOffset(0, TOAST_H)
		self.toastTxt.Size = UDim2.fromOffset(0, TOAST_H)
		self.toastTxt.TextSize = 20
		self.toastBar.Position = UDim2.fromOffset(12, 10)
		self.toastBar.Size = UDim2.fromOffset(4, TOAST_H - 20)
		if self.mob then self.mob.Visible = false end
	else
		--[[
			MOBILE HUD v2 (2026-10-14), the approved mock (docs/mockups/
			mobile_hud/sheet.png). The 10-11 compact layout (one news row
			under Roblox's buttons, the toast between columns, the banner
			under the news) is gone. On HudZones now:
			  * no news rows: the feed is the phone's NEWS app (HUD.client
			    posts every headline there, with the badge);
			  * the toast is the one-line TOAST LANE under the strip;
			  * the cut-ins (arrest strip, slam) sit in the CENTRE SLOT;
			  * the DAY title card and the phone push live on `self.mob`
			    (screen px), fed one at a time by HudQueue.
		]]
		local z = HudZones.get(self.gui)
		local k = z.k or 1 -- ONE HUD (2026-10-14): the design's scale
		self._newsMax = NEWS_MAX_COMPACT
		stack.Visible = false
		-- screen px -> the canvas's logical px (the canvas is pinned by its
		-- centre to the screen's centre, see _fitCanvas)
		local W, H = z.vp.X, z.vp.Y
		local ox, oy = W / 2 - cw * s / 2, H / 2 - ch * s / 2
		local function lx(px: number): number return (px - ox) / s end
		local function ly(py: number): number return (py - oy) / s end
		-- the toast lane: one line, 24 real tall, 13 px
		local t = z.toast
		local th = math.floor(t.h / s + 0.5)
		local pad = math.floor(th * 0.22)
		self.toastFrame.AnchorPoint = Vector2.new(0.5, 0)
		self._toastHome = UDim2.fromOffset(math.floor(lx(t.x + t.w / 2)), math.floor(ly(t.y)))
		self.toastFrame.Size = UDim2.fromOffset(0, th)
		self.toastTxt.Size = UDim2.fromOffset(0, th)
		self.toastTxt.TextSize = math.floor(13 * k / s + 0.5)
		self.toastBar.Position = UDim2.fromOffset(12, pad)
		self.toastBar.Size = UDim2.fromOffset(4, th - 2 * pad)
		self._toastCap.MaxSize = Vector2.new(math.max(t.w / s - 46, 120), th)
		if self._toastGlass and self.toastFrame == self._toastGlass.f then
			-- REAL DEVICE (2026-10-21): the glass toast's tone dot, centred on the line
			local d = math.max(6, math.floor(th * 0.3))
			self.toastBar.Position = UDim2.fromOffset(12, math.floor((th - d) / 2))
			self.toastBar.Size = UDim2.fromOffset(d, d)
			self.toastTxt.Position = UDim2.fromOffset(12 + d + 8, 0)
		end
		-- the cut-ins: the arrest strip on the centre slot's top line
		-- (300 wide, so the bail card under the heat chip stays clear),
		-- the slam (360 x 100) under it
		local c = z.centre
		local aw = math.min(300 * k, c.w)
		self.arrestPanel.Size = UDim2.fromScale(rs(aw / s), rs(54 * k / s))
		self.arrestPanel.Position = UDim2.fromScale(lx(z.cx) / cw, ly(c.y) / ch)
		self.arrestTxt.TextSize = math.floor(13 * k / s + 0.5)
		local sw = math.min(360 * k, c.w)
		self.slam.Size = UDim2.fromScale(rs(sw / s), rs(100 * k / s))
		self._slamPos = UDim2.fromScale(lx(z.cx) / cw, ly(c.y + 110 * k) / ch)
		self.slamTitle.TextSize = math.floor(40 * k / s + 0.5)
		self.slamSub.TextSize = math.floor(16 * k / s + 0.5)
		if self.slam.Visible then self.slam.Position = self._slamPos end
		-- the desktop banner is not used here (the phone push is); kept
		-- inside the notches in case one is still up from a resize
		self._eventY = math.floor(ly(c.y))
		local avail = (W - 2 * z.safe.x - 16) / s
		if not bannerScale then
			bannerScale = Instance.new("UIScale")
			bannerScale.Parent = self.eventBanner
		end
		bannerScale.Scale = math.min(1, avail / EVENT_W)
		self:_placeMobile(z)
	end
	-- trim the stack to what this screen shows
	while #self._newsToasts > self._newsMax do
		local old = table.remove(self._newsToasts, 1)
		if old then old:Destroy() end
	end
	-- a zero-length tween, so it also cancels a slide-in still running
	-- toward the old screen's spot (a phone rotating mid-banner)
	local snap = TweenInfo.new(0)
	if self.toastFrame.Visible then
		TweenService:Create(self.toastFrame, snap, { Position = self._toastHome }):Play()
	end
	if self.eventBanner.Visible and not self._eventHiding then
		TweenService:Create(self.eventBanner, snap, { Position = UDim2.new(0.5, 0, 0, self._eventY) }):Play()
	end
end

-- ── event banner ───────────────────────────────────────────────────
function Alerts:_buildEventBanner()
	--[[
		Built at its resting look, then faded out, so `Theme.fade` knows what
		"shown" means for every piece. Nothing changes a TRANSPARENCY at
		runtime except the telegraph's pulse, which the landing's fade (or
		the hide) resolves — the tier chip's styles differ by colour, not by
		going see-through, because a transparency changed after the fade
		recorded it would be undone by the next fade-in.

		Every label is a fixed size. The box is measured to the copy in
		`_layoutEvent`; the labels are never scaled to the box.
	]]
	local b = Instance.new("Frame")
	b.Name = "EventBanner"
	b.AnchorPoint = Vector2.new(0.5, 0)
	b.BackgroundColor3 = C.PANEL
	b.BackgroundTransparency = 0.04
	b.BorderSizePixel = 0
	b.Size = UDim2.fromOffset(EVENT_W, 120)
	b.Position = UDim2.new(0.5, 0, 0, EVENT_Y)
	b.Visible = false
	b.ZIndex = 40
	b.Parent = self.root
	Theme.corner(b, 10)
	local edge = Theme.stroke(b, C.GOLD_DEEP, 1.2)
	edge.Name = "Edge"
	self.eventBanner = b
	self.eventStroke = edge
	self._eventHiding = false

	-- the meaning colour, down the left edge, inset so it clears the corner
	local bar = Instance.new("Frame")
	bar.Name = "Accent"
	bar.BackgroundColor3 = C.WARN
	bar.BorderSizePixel = 0
	bar.Position = UDim2.fromOffset(16, EV_PAD_T)
	bar.Size = UDim2.new(0, 4, 1, -(EV_PAD_T + EV_PAD_B))
	bar.ZIndex = 41
	bar.Parent = b
	Theme.corner(bar, 2)
	self.eventBar = bar

	-- WHO: THE MARKET / THE FIRM / THE BULL, in a gold chip
	local chip = Instance.new("Frame")
	chip.Name = "SourceChip"
	chip.BackgroundColor3 = C.GOLD_WASH
	chip.BorderSizePixel = 0
	chip.Position = UDim2.fromOffset(EV_PAD_L, EV_PAD_T)
	chip.Size = UDim2.fromOffset(110, EV_KICK_H)
	chip.ZIndex = 41
	chip.Parent = b
	Theme.corner(chip, 5)
	Theme.stroke(chip, C.GOLD_DEEP, 1)
	local chipTxt = Theme.fixed(chip, "MED", EV_KICK, C.ACCENT, "")
	chipTxt.Name = "Source"
	chipTxt.Size = UDim2.fromScale(1, 1)
	chipTxt.TextXAlignment = Enum.TextXAlignment.Center
	chipTxt.ZIndex = 42
	self.eventChip = chip
	self.eventChipTxt = chipTxt

	-- WHAT: the event's own name (or INCOMING), the label — so it is the
	-- one grey-blue line on the banner
	local kicker = Theme.fixed(b, "MED", EV_KICK, C.DIM, "")
	kicker.Name = "Kicker"
	kicker.Position = UDim2.fromOffset(EV_PAD_L + 122, EV_PAD_T)
	kicker.Size = UDim2.fromOffset(EV_INNER - 122, EV_KICK_H)
	kicker.TextTruncate = Enum.TextTruncate.AtEnd
	kicker.ZIndex = 41
	self.eventKicker = kicker

	-- HOW BAD, right-aligned in its own chip so it never competes for width
	local tier = Instance.new("Frame")
	tier.Name = "TierChip"
	tier.AnchorPoint = Vector2.new(1, 0)
	tier.BackgroundColor3 = C.PANEL
	tier.BorderSizePixel = 0
	tier.Position = UDim2.new(1, -EV_PAD_R, 0, EV_PAD_T)
	tier.Size = UDim2.fromOffset(84, EV_KICK_H)
	tier.Visible = false
	tier.ZIndex = 41
	tier.Parent = b
	Theme.corner(tier, 5)
	local tierEdge = Theme.stroke(tier, C.EDGE, 1)
	tierEdge.Name = "Edge"
	local sev = Theme.fixed(tier, "BOLD", EV_KICK, C.INK, "")
	sev.Name = "Tier"
	sev.Size = UDim2.fromScale(1, 1)
	sev.TextXAlignment = Enum.TextXAlignment.Center
	sev.ZIndex = 42
	self.eventTier = tier
	self.eventTierEdge = tierEdge
	self.eventSeverity = sev

	-- THE HEADLINE. Wraps only if it has to; `_layoutEvent` measures it.
	local head = Theme.fixed(b, "BOLD", EV_HEAD, C.INK, "")
	head.Name = "Headline"
	head.TextWrapped = true
	head.TextYAlignment = Enum.TextYAlignment.Top
	head.Position = UDim2.fromOffset(EV_PAD_L, EV_PAD_T + EV_KICK_H + 8)
	head.Size = UDim2.fromOffset(EV_INNER, 40)
	head.ZIndex = 41
	self.eventHead = head

	-- The blurb: the one sentence, so the one Gotham line.
	local sub = Theme.fixed(b, "BODY", EV_BLURB, C.INK, "")
	sub.Name = "Blurb"
	sub.TextWrapped = true
	sub.TextYAlignment = Enum.TextYAlignment.Top
	sub.Position = UDim2.fromOffset(EV_PAD_L, 90)
	sub.Size = UDim2.fromOffset(EV_INNER, 22)
	sub.ZIndex = 41
	self.eventSub = sub

	-- the countdown, a hairline along the bottom that runs out
	local trk = Instance.new("Frame")
	trk.Name = "Countdown"
	trk.AnchorPoint = Vector2.new(0, 1)
	trk.Position = UDim2.new(0, EV_PAD_L, 1, -EV_PAD_B)
	trk.Size = UDim2.fromOffset(EV_INNER, EV_TRACK_H)
	trk.BackgroundColor3 = C.LINE
	trk.BorderSizePixel = 0
	trk.ZIndex = 41
	trk.Parent = b
	Theme.corner(trk, 2)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = C.WARN
	fill.BorderSizePixel = 0
	fill.ZIndex = 42
	fill.Parent = trk
	Theme.corner(fill, 2)
	self.eventFill = fill

	Theme.fadePrime(b)
	Theme.fadeSet(b, false)
end

--[[
	Lay the banner out for one set of copy and return its height. YIELDS
	(Theme.measure), so both callers run it in a spawned thread and check
	their token afterwards.

	`tierText` nil hides the tier chip; `tierStyle` is "major" (filled red),
	"serious" (warn outline) or anything else (plain outline).
]]
function Alerts:_layoutEvent(source: string?, kicker: string, kickerColour: Color3,
	tierText: string?, tierStyle: string, headline: string, blurb: string): number

	-- source chip
	local x = EV_PAD_L
	if type(source) == "string" and source ~= "" then
		local s = track(string.upper(source))
		self.eventChipTxt.Text = s
		local w = math.ceil(Theme.measure(s, Theme.FACE.MED, EV_KICK).X) + 20
		self.eventChip.Size = UDim2.fromOffset(w, EV_KICK_H)
		self.eventChip.Visible = true
		x = EV_PAD_L + w + 12
	else
		self.eventChip.Visible = false
	end

	-- tier chip
	local tw = 0
	if tierText and tierText ~= "" then
		local s = track(tierText)
		self.eventSeverity.Text = s
		tw = math.ceil(Theme.measure(s, Theme.FACE.BOLD, EV_KICK).X) + 20
		self.eventTier.Size = UDim2.fromOffset(tw, EV_KICK_H)
		if tierStyle == "major" then
			self.eventTier.BackgroundColor3 = C.DOWN
			self.eventTierEdge.Color = C.DOWN
			self.eventSeverity.TextColor3 = C.INK
		elseif tierStyle == "serious" then
			self.eventTier.BackgroundColor3 = C.PANEL
			self.eventTierEdge.Color = C.WARN
			self.eventSeverity.TextColor3 = C.WARN
		else
			self.eventTier.BackgroundColor3 = C.PANEL
			self.eventTierEdge.Color = C.EDGE
			self.eventSeverity.TextColor3 = C.INK
		end
		self.eventTier.Visible = true
	else
		self.eventSeverity.Text = ""
		self.eventTier.Visible = false
	end

	-- kicker label, in whatever is left of the row
	self.eventKicker.Text = track(string.upper(kicker))
	self.eventKicker.TextColor3 = kickerColour
	self.eventKicker.Position = UDim2.fromOffset(x, EV_PAD_T)
	self.eventKicker.Size = UDim2.fromOffset(
		math.max(EVENT_W - EV_PAD_R - x - (if tw > 0 then tw + 12 else 0), 40), EV_KICK_H)

	-- headline: 34 on one line if it fits, else 30 and wrapped
	local headY = EV_PAD_T + EV_KICK_H + 8
	local one = Theme.measure(headline, Theme.FACE.BOLD, EV_HEAD)
	local size, h = EV_HEAD, one.Y
	if one.X > EV_INNER then
		local wrapped = Theme.measure(headline, Theme.FACE.BOLD, EV_HEAD_LONG, EV_INNER)
		size, h = EV_HEAD_LONG, wrapped.Y
	end
	h = math.ceil(h) + 2
	self.eventHead.Text = headline
	self.eventHead.TextSize = size
	self.eventHead.Position = UDim2.fromOffset(EV_PAD_L, headY)
	self.eventHead.Size = UDim2.fromOffset(EV_INNER, h)

	-- blurb
	local bottom = headY + h
	if blurb ~= "" then
		local m = Theme.measure(blurb, Theme.FACE.BODY, EV_BLURB, EV_INNER)
		local bh = math.ceil(m.Y) + 2
		self.eventSub.Text = blurb
		self.eventSub.Position = UDim2.fromOffset(EV_PAD_L, bottom + 4)
		self.eventSub.Size = UDim2.fromOffset(EV_INNER, bh)
		self.eventSub.Visible = true
		bottom += 4 + bh
	else
		self.eventSub.Text = ""
		self.eventSub.Visible = false
	end

	return bottom + 12 + EV_TRACK_H + EV_PAD_B
end

-- Bring the banner up at height `h`. Slides and fades in from above if it
-- was down; if it was already up (telegraph -> land) it grows to the new
-- height and flashes its tint once, which is the "slam" of the landing.
function Alerts:_showEvent(h: number, tint: Color3)
	local b = self.eventBanner
	local home = UDim2.new(0.5, 0, 0, self._eventY or EVENT_Y)
	if b.Visible and not self._eventHiding then
		TweenService:Create(b, Theme.TWEEN.BASE, {
			Size = UDim2.fromOffset(EVENT_W, h),
			Position = home,
		}):Play()
		b.BackgroundColor3 = C.PANEL:Lerp(tint, 0.30)
		TweenService:Create(b, Theme.TWEEN.SLOW, { BackgroundColor3 = C.PANEL }):Play()
		Theme.fade(b, true, Theme.TWEEN.FAST)
	else
		b.Size = UDim2.fromOffset(EVENT_W, h)
		b.Position = home - UDim2.fromOffset(0, EV_SLIDE)
		b.BackgroundColor3 = C.PANEL
		Theme.fadeSet(b, false)
		b.Visible = true
		TweenService:Create(b, Theme.TWEEN.BASE, { Position = home }):Play()
		Theme.fade(b, true, Theme.TWEEN.BASE)
	end
	self._eventHiding = false
end

-- Slide and fade it away. `mine` guards against a banner that has since
-- been replaced; nil hides whatever is up.
function Alerts:_hideEvent(mine: number?)
	if mine and self._eventToken ~= mine then return end
	local b = self.eventBanner
	if not b.Visible then return end
	local tok = self._eventToken
	self._eventHiding = true
	TweenService:Create(b, Theme.TWEEN.BASE, {
		Position = UDim2.new(0.5, 0, 0, (self._eventY or EVENT_Y) - EV_SLIDE),
	}):Play()
	Theme.fade(b, false, Theme.TWEEN.BASE)
	task.delay(Theme.TWEEN.BASE.Time + 0.05, function()
		if self._eventToken == tok and self._eventHiding then
			b.Visible = false
			self._eventHiding = false
		end
	end)
end

-- ── phase / settlement card ────────────────────────────────────────
--[[
	The phase card — DAY 1, QUOTA MET, THE FIRM COLLAPSED.

	Andrew on the first version: *"I like the information on it. I just
	don't like how it's presented."* The content was right and the
	presentation was six centred lines of TextScaled at six arbitrary y
	offsets, which gave the eye no order to read them in. Specifically:

	  * `DAY 1` and the quota competed, because a 48px box and a 44px box are
	    the same size to a reader.
	  * `QUOTA  $40,000` was one string with two literal spaces in it, which
	    in a monospace font is the odd gap she spotted. The label and the
	    number are now two elements, so the space between them is a layout
	    decision rather than a typo.
	  * The instruction line — the only line telling you to DO something —
	    was the smallest, greyest thing on the card.

	Now: a tracked gold kicker, the moment in the display face, the number in
	its own gold box (the frame 05 device: gold draws the thing in focus), the
	supporting figures as caption/value pairs, and the instruction in white.
]]
function Alerts:_buildCard()
	local card = Theme.panel(self.root, "Card")
	card.Size = UDim2.fromOffset(CARD_W, CARD_H)
	card.Position = UDim2.new(0.5, -CARD_W / 2, 0.5, -CARD_H / 2)
	card.BackgroundTransparency = 0.06
	card.Visible = false
	card.ZIndex = 35
	self.card = card
	self.cardStroke = card:FindFirstChildOfClass("UIStroke")
	if self.cardStroke then
		self.cardStroke.Thickness = 2
	end

	local function mk(face: Font, size: number, y: number, h: number, colour: Color3): TextLabel
		local x = Instance.new("TextLabel")
		x.BackgroundTransparency = 1
		x.BorderSizePixel = 0
		x.FontFace = face
		x.TextSize = size
		x.Text = ""
		x.TextColor3 = colour
		x.TextWrapped = false
		x.TextXAlignment = Enum.TextXAlignment.Center
		x.RichText = true
		x.Size = UDim2.new(1, -40, 0, h)
		x.Position = UDim2.fromOffset(20, y)
		x.ZIndex = 36
		x.Parent = card
		return x
	end

	--[[
		16 (was 13, then 15). Letter-spacing these (the `track` helper puts a
		space between every glyph) drops the rendered cap height below the
		nominal size, and at 13 both measured 11-12px on screen against the
		owner's hard floor of 14. 15 is 14.0px at 841 tall — on the line, not
		over it — so the notification pass took every card line to 16.
	]]
	self.cardKicker = mk(Theme.FACE.MED, MIN_TEXT, 20, 19, C.ACCENT)

	-- A gold hairline under the kicker. Cheap, and it separates "where you
	-- are" from "what just happened" without spending vertical space.
	local rule = Instance.new("Frame")
	rule.Name = "Rule"
	rule.BackgroundColor3 = C.ACCENT
	rule.BackgroundTransparency = 0.55
	rule.BorderSizePixel = 0
	rule.AnchorPoint = Vector2.new(0.5, 0)
	rule.Size = UDim2.fromOffset(64, 2)
	rule.Position = UDim2.new(0.5, 0, 0, 44)
	rule.ZIndex = 36
	rule.Parent = card

	self.cardTitle = mk(DISPLAY_FACE, 46, 58, 54, C.INK)

	-- The value box. Gold outline, caption left, number right — the same
	-- shape as the CASH chip in the menu and the focused row in frame 05.
	local box = Instance.new("Frame")
	box.Name = "ValueBox"
	box.AnchorPoint = Vector2.new(0.5, 0)
	box.BackgroundColor3 = C.BG
	box.BackgroundTransparency = 0.35
	box.BorderSizePixel = 0
	box.Size = UDim2.fromOffset(420, 52)
	box.Position = UDim2.new(0.5, 0, 0, 122)
	box.ZIndex = 36
	Theme.corner(box, 8)
	local bs = Theme.stroke(box, C.ACCENT, 1.5)
	bs.Name = "Edge"
	box.Parent = card
	self.cardValueBox = box
	self.cardValueEdge = bs

	self.cardValueCap = Instance.new("TextLabel")
	self.cardValueCap.BackgroundTransparency = 1
	self.cardValueCap.BorderSizePixel = 0
	self.cardValueCap.FontFace = Theme.FACE.MED
	self.cardValueCap.TextSize = MIN_TEXT   -- see the cardKicker note above
	self.cardValueCap.TextColor3 = C.ACCENT
	self.cardValueCap.TextXAlignment = Enum.TextXAlignment.Left
	self.cardValueCap.TextWrapped = false
	self.cardValueCap.Size = UDim2.new(0, 144, 1, 0)   -- clears the value at x=166
	self.cardValueCap.Position = UDim2.fromOffset(18, 0)
	self.cardValueCap.ZIndex = 37
	self.cardValueCap.Parent = box

	self.cardBig = Instance.new("TextLabel")
	self.cardBig.BackgroundTransparency = 1
	self.cardBig.BorderSizePixel = 0
	self.cardBig.FontFace = Theme.FACE.NUMB
	self.cardBig.TextSize = 28
	self.cardBig.TextColor3 = C.INK
	self.cardBig.TextXAlignment = Enum.TextXAlignment.Right
	self.cardBig.TextWrapped = false
	self.cardBig.RichText = true
	self.cardBig.Size = UDim2.new(1, -184, 1, 0)
	self.cardBig.Position = UDim2.fromOffset(166, 0)
	self.cardBig.ZIndex = 37
	self.cardBig.Parent = box

	-- Supporting figures, then the instruction. `cardSub` is mono because it
	-- usually carries a number, and it is WHITE: "total profit +$4,210" is a
	-- value, and grey is for labels. The other two are sentences; only the
	-- footnote, which is quieter by design, is DIM. 14 was under the floor.
	self.cardSub = mk(Theme.FACE.NUM, MIN_TEXT, 188, 20, C.INK)
	self.cardSub2 = mk(Theme.FACE.BODY, MIN_TEXT, 216, 20, C.INK)
	self.cardSub3 = mk(Theme.FACE.BODY, MIN_TEXT, 242, 20, C.DIM)

	-- Everything under the title, at its resting position. A card with a
	-- scene in it moves these down by SCENE_SHIFT and back; nothing else
	-- about the layout changes, so the ending still reads as the same card.
	self._cardBelow = {}
	for _, o in ipairs({ box, self.cardSub, self.cardSub2, self.cardSub3 } :: { GuiObject }) do
		table.insert(self._cardBelow, { obj = o, home = o.Position })
	end
end

--[[
	Build the boat scene the first time it is needed. Returns nil if the model
	has not replicated, in which case the card renders without it — the copy
	still says what happened; it is just a worse card.
]]
function Alerts:_boatScene(): any
	if self.boatScene then return self.boatScene end
	local folder = ReplicatedStorage:FindFirstChild("SetPieceModels")
	local tpl = folder and folder:FindFirstChild("BOT_FBIBoat")
	if not (tpl and tpl:IsA("Model")) then
		warn("[Alerts] SetPieceModels.BOT_FBIBoat not replicated — the boat card has no boat")
		return nil
	end

	local vp = Instance.new("ViewportFrame")
	vp.Name = "BoatScene"
	vp.AnchorPoint = Vector2.new(0.5, 0)
	vp.Size = UDim2.fromOffset(CARD_W - 40, SCENE_H)
	vp.Position = UDim2.new(0.5, 0, 0, SCENE_Y)
	vp.BackgroundColor3 = NIGHT
	vp.BorderSizePixel = 0
	vp.Ambient = Color3.fromRGB(112, 122, 152)
	vp.LightColor = Color3.fromRGB(214, 222, 255)
	vp.LightDirection = Vector3.new(-0.35, -1, 0.45)
	vp.Visible = false
	vp.ZIndex = 36
	Theme.corner(vp, 8)
	local edge = Theme.stroke(vp, C.DOWN, 1.5)
	edge.Name = "Edge"
	vp.Parent = self.card

	local boat = tpl:Clone()
	for _, d in ipairs(boat:GetDescendants()) do
		if d:IsA("BasePart") then d.Anchored = true end
	end

	-- measure off the hull, then put the hull's centre on the origin with
	-- the waterline at y = 0, so every number below is relative to the boat
	local hull = findPart(boat, "BOT_Hull")
	local centre, half
	if hull then
		centre, half = worldBox(hull.CFrame, hull.Size)
	else
		local bcf, bsize = boat:GetBoundingBox()
		centre, half = worldBox(bcf, bsize)
	end
	local long = if half.X >= half.Z then Vector3.xAxis else Vector3.zAxis
	local motors = findPart(boat, "BOT_Motors")
	local bow = long
	if motors and (motors.Position - centre):Dot(long) > 0 then bow = -long end
	local waterY = centre.Y - half.Y + WATERLINE_ABOVE_KEEL
	boat:PivotTo(boat:GetPivot() - Vector3.new(centre.X, waterY, centre.Z))
	boat.Parent = vp
	-- OCT3 LANE L3b: the agents go on BEFORE the framing below, so the shot
	-- is measured with them standing on the deck
	local hullCentreY = centre.Y - waterY
	local agents = attachAgents(boat, hullCentreY, bow)

	local mcf, msize = boat:GetBoundingBox()
	local mc, mh = worldBox(mcf, msize)
	local height = math.max(mc.Y + mh.Y, 1)
	local length = math.max(if long == Vector3.xAxis then half.X * 2 else half.Z * 2, 1)
	local side = bow:Cross(Vector3.yAxis)

	local water = Instance.new("Part")
	water.Name = "Water"
	water.Anchored = true
	water.Size = Vector3.new(800, 1, 800)
	water.CFrame = CFrame.new(0, -0.5, 0)
	water.Color = WATER
	water.Material = Enum.Material.SmoothPlastic
	water.Reflectance = 0.06
	water.Parent = vp

	-- the wake: the one thing that says it is moving once it has stopped
	local wake = Instance.new("Part")
	wake.Name = "Wake"
	wake.Anchored = true
	wake.Size = Vector3.new(2.6, 0.05, length * 1.6)
	wake.Color = WAKE
	wake.Material = Enum.Material.SmoothPlastic
	wake.Transparency = 0.55
	wake.Parent = vp
	-- lying along the boat, trailing off the stern
	local wakeHome = CFrame.lookAt(Vector3.zero, bow) + (-bow * length * 1.25) + Vector3.new(0, 0.03, 0)

	-- Framed so the mast clears the top with room to spare and the bow is
	-- nearest the lens. Front three-quarters, a little above the water.
	local cam = Instance.new("Camera")
	cam.FieldOfView = BOAT_FOV
	local target = Vector3.new(0, height * 0.38, 0)
	local dist = math.max(height / (0.62 * 2 * math.tan(math.rad(BOAT_FOV / 2))), length * 0.95)
	local dir = (bow * 0.78 + side * 0.62).Unit
	local el = math.rad(10)
	cam.CFrame = CFrame.lookAt(target + dir * dist * math.cos(el) + Vector3.yAxis * dist * math.sin(el), target)
	cam.Parent = vp
	vp.CurrentCamera = cam

	-- Who it is, because a ViewportFrame will not draw a SurfaceGui and the
	-- transom is the only place the boat could have said so itself.
	local tag = Instance.new("Frame")
	tag.Name = "Tag"
	tag.BackgroundColor3 = C.BG
	tag.BackgroundTransparency = 0.15
	tag.BorderSizePixel = 0
	tag.Size = UDim2.fromOffset(196, 28)
	tag.Position = UDim2.new(0, 10, 1, -38)
	tag.ZIndex = 37
	Theme.corner(tag, 6)
	tag.Parent = vp
	local tagTxt = Instance.new("TextLabel")
	tagTxt.BackgroundTransparency = 1
	tagTxt.BorderSizePixel = 0
	tagTxt.FontFace = Theme.FACE.MED
	tagTxt.TextSize = 16
	tagTxt.TextWrapped = false
	tagTxt.TextColor3 = C.INK
	tagTxt.Text = "FBI  ·  MARINE UNIT"
	tagTxt.TextXAlignment = Enum.TextXAlignment.Center
	tagTxt.Size = UDim2.fromScale(1, 1)
	tagTxt.ZIndex = 38
	tagTxt.Parent = tag

	local s = {
		vp = vp, edge = edge, boat = boat, home = boat:GetPivot(),
		wake = wake, wakeHome = wakeHome, bow = bow, side = side,
		red = findPart(boat, "BOT_LightRed"), blue = findPart(boat, "BOT_LightBlue"),
		agents = agents, hullCentreY = hullCentreY,
	}
	for _, p in ipairs({ s.red, s.blue }) do
		if p then p.Material = Enum.Material.Neon end
	end
	self.boatScene = s
	return s
end

-- Put a scene into the card, or take it out. `nil` is the ordinary card.
function Alerts:_setCardScene(scene: string?)
	self._sceneToken += 1
	local mine = self._sceneToken

	local s = if scene == "FBI_BOAT" then self:_boatScene() else nil
	local shift = if s then SCENE_SHIFT else 0
	local h = CARD_H + shift
	self.card.Size = UDim2.fromOffset(CARD_W, h)
	self.card.Position = UDim2.new(0.5, -CARD_W / 2, 0.5, -h / 2)
	for _, row in ipairs(self._cardBelow) do
		row.obj.Position = row.home + UDim2.fromOffset(0, shift)
	end
	if self.boatScene then
		self.boatScene.vp.Visible = (s ~= nil)
	end
	if not s then return end
	-- the agents, if they replicated after the scene was first built
	if not (s.agents and s.agents.Parent) then
		s.boat:PivotTo(s.home)
		s.agents = attachAgents(s.boat, s.hullCentreY, s.bow)
	end

	-- It comes in, stops, and sits there with the lights going. The loop ends
	-- the moment any other card replaces this one or the card is hidden.
	task.spawn(function()
		local t0 = os.clock()
		while self._sceneToken == mine and self.card.Visible do
			local t = os.clock() - t0
			local k = math.clamp(t / BOAT_APPROACH_TIME, 0, 1)
			local travel = s.bow * (-BOAT_APPROACH * (1 - k) ^ 3)
			local bob = math.sin(t * 1.7) * 0.10
			local rot = CFrame.fromAxisAngle(s.side, math.sin(t * 1.3) * 0.018)
				* CFrame.fromAxisAngle(s.bow, math.sin(t * 1.05 + 0.6) * 0.025)
			s.boat:PivotTo(CFrame.new(travel + Vector3.new(0, bob, 0)) * rot * s.home)
			s.wake.CFrame = s.wakeHome + travel

			local redOn = (math.floor(t / BOAT_FLASH) % 2) == 0
			if s.red then s.red.Color = if redOn then LIGHT_RED_ON else LIGHT_RED_OFF end
			if s.blue then s.blue.Color = if redOn then LIGHT_BLUE_OFF else LIGHT_BLUE_ON end
			task.wait(1 / 30)
		end
	end)
end

-- ── centre slam (liquidation, arrest) ──────────────────────────────
-- Fixed sizes, not TextScaled: the word is the moment, and it should be the
-- same size every time it lands.
function Alerts:_buildSlam()
	-- Scale (B4): 820 x 150 logical as fractions of the canvas height,
	-- centred on SLAM_Y down; the two lines are Scale of the box.
	local s = Theme.group(self.root, "Slam")
	s.SizeConstraint = Enum.SizeConstraint.RelativeYY
	s.Size = UDim2.fromScale(ys(820), ys(150))
	s.AnchorPoint = Vector2.new(0.5, 0.5)
	s.Position = UDim2.fromScale(0.5, SLAM_Y)
	s.Visible = false
	s.ZIndex = 45
	self.slam = s

	self.slamTitle = Theme.fixed(s, "BLACK", 76, C.DOWN, "")
	self.slamTitle.Name = "Big"
	self.slamTitle.Size = UDim2.fromScale(1, 84 / 150)
	self.slamTitle.Position = UDim2.fromScale(0, 0)
	self.slamTitle.TextXAlignment = Enum.TextXAlignment.Center
	self.slamTitle.ZIndex = 46

	self.slamSub = Theme.fixed(s, "NUMB", 28, C.INK, "")
	self.slamSub.Name = "Num"
	self.slamSub.Size = UDim2.fromScale(1, 40 / 150)
	self.slamSub.Position = UDim2.fromScale(0, 90 / 150)
	self.slamSub.TextXAlignment = Enum.TextXAlignment.Center
	self.slamSub.ZIndex = 46
end

-- ── toasts ─────────────────────────────────────────────────────────
--[[
	The toast is a one-line strip under the HUD's top bar: navy, gold
	hairline, a short accent bar in the colour the caller passed, and the
	message in Oswald Medium at a fixed 20. It is exactly as wide as its
	message (AutomaticSize), capped at TOAST_MAX_W, past which it truncates
	rather than shrinking — the old toast was one TextScaled line 480 wide,
	and a long bail line scaled itself under the floor (HUD.client's note
	about keeping that line short is why it is short; it no longer has to
	be).
]]
function Alerts:_buildToast()
	local t = Instance.new("Frame")
	t.Name = "Toast"
	t.AnchorPoint = Vector2.new(0.5, 0)
	t.BackgroundColor3 = C.PANEL
	t.BackgroundTransparency = 0.04
	t.BorderSizePixel = 0
	t.AutomaticSize = Enum.AutomaticSize.X
	t.Size = UDim2.fromOffset(0, TOAST_H)
	t.Position = UDim2.new(0.5, 0, 0, TOAST_Y)
	t.Visible = false
	t.ZIndex = 38
	t.Parent = self.root
	Theme.corner(t, 8)
	self.toastStroke = Theme.stroke(t, C.GOLD_DEEP, 1.2)
	self.toastFrame = t

	local pad = Instance.new("UIPadding")
	pad.PaddingRight = UDim.new(0, 18)
	pad.Parent = t

	local bar = Instance.new("Frame")
	bar.Name = "Accent"
	bar.BackgroundColor3 = C.ACCENT
	bar.BorderSizePixel = 0
	bar.Position = UDim2.fromOffset(12, 10)
	bar.Size = UDim2.fromOffset(4, TOAST_H - 20)
	bar.ZIndex = 39
	bar.Parent = t
	Theme.corner(bar, 2)
	self.toastBar = bar

	local txt = Theme.fixed(t, "MED", 20, C.INK, "")
	txt.Name = "Message"
	txt.AutomaticSize = Enum.AutomaticSize.X
	txt.Size = UDim2.fromOffset(0, TOAST_H)
	txt.Position = UDim2.fromOffset(28, 0)
	txt.TextTruncate = Enum.TextTruncate.AtEnd
	txt.ZIndex = 39
	local cap = Instance.new("UISizeConstraint")
	cap.MaxSize = Vector2.new(TOAST_MAX_W, TOAST_H)
	cap.Parent = txt
	self.toastTxt = txt
	self._toastCap = cap -- PHONE: narrower between the news and Heat columns

	Theme.fadePrime(t)
	Theme.fadeSet(t, false)
	self._toastOld = { f = t, txt = txt, bar = bar, cap = cap }

	--[[
		REAL DEVICE (2026-10-21), her phone (20.png): the old navy pill with
		a gold edge and a coloured bar ("OPENING BELL · THE MARKET IS LIVE")
		did not fit the new notifications. The ONE HUD toast lane gets the
		push's look: light glass, a navy line, a small tone dot (green up,
		red down, navy otherwise: gold stays rare). _placeForScreen picks
		which of the two is live (the old one only with MOBILE_HUD.DESKTOP
		off on a desktop window).
	]]
	do
		local g = Instance.new("Frame")
		g.Name = "ToastGlass"
		g.AnchorPoint = Vector2.new(0.5, 0)
		g.BackgroundColor3 = TOAST_GLASS
		g.BackgroundTransparency = 0.06
		g.BorderSizePixel = 0
		g.AutomaticSize = Enum.AutomaticSize.X
		g.Size = UDim2.fromOffset(0, TOAST_H)
		g.Position = UDim2.new(0.5, 0, 0, TOAST_Y)
		g.Visible = false
		g.ZIndex = 38
		g.Parent = self.root
		local gc = Instance.new("UICorner")
		gc.CornerRadius = UDim.new(0.5, 0)
		gc.Parent = g
		local gs = Instance.new("UIStroke")
		gs.Color = TOAST_INK
		gs.Transparency = 0.82
		gs.Thickness = 1
		gs.Parent = g
		local gp = Instance.new("UIPadding")
		gp.PaddingRight = UDim.new(0, 14)
		gp.Parent = g
		local dot = Instance.new("Frame")
		dot.Name = "Accent"
		dot.BackgroundColor3 = TOAST_INK
		dot.BorderSizePixel = 0
		dot.Position = UDim2.fromOffset(12, 10)
		dot.Size = UDim2.fromOffset(8, 8)
		dot.ZIndex = 39
		dot.Parent = g
		local dc = Instance.new("UICorner")
		dc.CornerRadius = UDim.new(0.5, 0)
		dc.Parent = dot
		local gt = Theme.fixed(g, "BOLD", 13, TOAST_INK, "")
		gt.Name = "Message"
		gt.AutomaticSize = Enum.AutomaticSize.X
		gt.Size = UDim2.fromOffset(0, TOAST_H)
		gt.Position = UDim2.fromOffset(26, 0)
		gt.TextTruncate = Enum.TextTruncate.AtEnd
		gt.ZIndex = 39
		local gcap = Instance.new("UISizeConstraint")
		gcap.MaxSize = Vector2.new(TOAST_MAX_W, TOAST_H)
		gcap.Parent = gt
		Theme.fadePrime(g)
		Theme.fadeSet(g, false)
		self._toastGlass = { f = g, txt = gt, bar = dot, cap = gcap }
	end

	-- news stack, bottom-left, out of the way of everything else. Scale (B4):
	-- 460 x 282 logical as fractions of the canvas height; 16 in from the
	-- bottom, and 16 of a 1490-wide canvas (1393x841) in from the left.
	local stack = Theme.group(self.root, "NewsStack")
	stack.SizeConstraint = Enum.SizeConstraint.RelativeYY
	stack.Size = UDim2.fromScale(ys(NEWS_W), ys(NEWS_STACK_H))
	stack.AnchorPoint = Vector2.new(0, 1)
	stack.Position = UDim2.fromScale(16 / 1490, 1 - ys(16))
	self.newsStack = stack
end

-- ── arrest strip ───────────────────────────────────────────────────
function Alerts:_buildArrest()
	-- Scale (B4): 720 x 72 logical as fractions of the canvas height, its
	-- top 0.74 down; the 12 of padding and both lines are Scale of the strip.
	local a = Theme.panel(self.root, "Arrest")
	a.SizeConstraint = Enum.SizeConstraint.RelativeYY
	a.Size = UDim2.fromScale(ys(720), ys(72))
	a.AnchorPoint = Vector2.new(0.5, 0)
	a.Position = UDim2.fromScale(0.5, 0.74)
	a.BackgroundTransparency = 0.08
	a.Visible = false
	a.ZIndex = 42
	local apad = Instance.new("UIPadding")
	apad.PaddingLeft = UDim.new(12 / 720, 0)
	apad.PaddingRight = UDim.new(12 / 720, 0)
	apad.PaddingTop = UDim.new(12 / 72, 0)
	apad.PaddingBottom = UDim.new(12 / 72, 0)
	apad.Parent = a
	self.arrestPanel = a
	self.arrestStroke = a:FindFirstChildOfClass("UIStroke")

	-- was a TextScaled label in a 14px box: 13px on her screen
	self.arrestStep = Theme.fixed(a, "MED", MIN_TEXT, C.DOWN, "")
	self.arrestStep.Name = "Step"
	self.arrestStep.Size = UDim2.fromScale(1, 20 / 48)
	self.arrestStep.Position = UDim2.fromScale(0, 0)
	self.arrestStep.ZIndex = 43

	self.arrestTxt = Theme.fixed(a, "MED", 22, C.INK, "")
	self.arrestTxt.Name = "Line"
	self.arrestTxt.Size = UDim2.fromScale(1, 26 / 48)
	self.arrestTxt.Position = UDim2.fromScale(0, 22 / 48)
	self.arrestTxt.TextTruncate = Enum.TextTruncate.AtEnd
	self.arrestTxt.ZIndex = 43
end

-- ───────────────────────────────────────────────────────────────────
-- toasts
-- ───────────────────────────────────────────────────────────────────
-- REAL DEVICE (2026-10-21): which toast is live (see _buildToast)
function Alerts:_useToast(glass: boolean)
	local want = if glass then self._toastGlass else self._toastOld
	if not want or self.toastFrame == want.f then return end
	self.toastFrame.Visible = false
	self._toastToken += 1
	self.toastFrame, self.toastTxt, self.toastBar, self._toastCap = want.f, want.txt, want.bar, want.cap
end

function Alerts:toast(message: string, colour: Color3?, seconds: number?)
	self._toastToken += 1
	local mine = self._toastToken
	local col = colour or C.INK

	-- DIM is a LABEL colour and a toast is all value, so a caller asking for
	-- DIM gets white text with the quiet colour kept for nothing; a meaning
	-- colour (up / down / gold / warn) tints both the words and the bar.
	local ink = if col == C.DIM then C.INK else col
	local accent = if col == C.DIM or col == C.INK then C.GOLD_DEEP else col

	self.toastTxt.Text = message
	self.toastTxt.TextColor3 = ink
	self.toastBar.BackgroundColor3 = accent
	if self._toastGlass and self.toastFrame == self._toastGlass.f then
		-- REAL DEVICE (2026-10-21): the new look: navy words, the tone in the dot
		self.toastTxt.TextColor3 = TOAST_INK
		self.toastBar.BackgroundColor3 = if col == C.UP then C.UP elseif col == C.DOWN then C.DOWN else TOAST_INK
	end

	local f = self.toastFrame
	local home = self._toastHome or UDim2.new(0.5, 0, 0, TOAST_Y)
	if not f.Visible then
		Theme.fadeSet(f, false)
		f.Position = home - UDim2.fromOffset(0, 8)
		f.Visible = true
	end
	TweenService:Create(f, Theme.TWEEN.FAST, { Position = home }):Play()
	Theme.fade(f, true, Theme.TWEEN.FAST)

	task.delay(seconds or TOAST_HOLD, function()
		if self._toastToken ~= mine then return end
		Theme.fade(f, false, Theme.TWEEN.BASE)
		task.delay(Theme.TWEEN.BASE.Time + 0.05, function()
			if self._toastToken == mine then
				f.Visible = false
			end
		end)
	end)
end

function Alerts:quotaWarning(message: string)
	-- MOBILE HUD (2026-10-14): one line in the toast lane, 3 s, on a phone
	self:toast(str(message, "BEHIND QUOTA"), C.DOWN, if self._compact then HudQueue.seconds("QUOTA", 3) else 4.0)
end

-- ───────────────────────────────────────────────────────────────────
-- news — a headline toast, styled after the TV lower third in frame 08
--
-- It never says whether a post matters. The server does not tell us, and if it
-- did we would not draw it: working out which posts are real is the entire
-- skill of the game (DESIGN.md §5).
--
-- Fixed sizes: LIVE and the source at 16, the headline in Oswald Medium 17
-- on up to two lines, truncated past that. The source and the headline used
-- to be TextScaled into 14px and 18px boxes, which put the source name at
-- 13px on the owner's screen and every headline at a different size.
-- ───────────────────────────────────────────────────────────────────
function Alerts:news(payload: any)
	if type(payload) ~= "table" then return end
	-- MOBILE HUD (2026-10-14): no news rows on a phone. HUD.client has
	-- already posted it to the phone's NEWS app, which badges the strip.
	if self._compact then return end

	local srcId = payload.src or payload.source or payload.sourceId
	local def = sourceDef(srcId)
	local display = str(payload.display or (def and def.display), str(srcId, "NEWSWIRE"))
	local text = str(payload.text or payload.headline or payload.body, "")
	if text == "" then return end

	local tint = (def and def.tint) or C.INK
	if typeof(payload.tint) == "Color3" then
		tint = payload.tint
	end

	-- every number here is Scale of the stack (the row) or of the row (its
	-- pieces): see the B4 note by NEWS_W
	local restY = 1 - NEWS_ROW_YS
	local row = Theme.panel(self.newsStack, "News")
	row.Size = UDim2.fromScale(1, NEWS_ROW_YS)
	row.Position = UDim2.fromScale(nx(-16), restY)
	row.BackgroundTransparency = 0.06
	row.ZIndex = 30

	-- LIVE badge, frame 08
	local badge = Instance.new("Frame")
	badge.Name = "Live"
	badge.Size = UDim2.fromScale(nx(52), ny(22))
	badge.Position = UDim2.fromScale(nx(12), ny(10))
	badge.BackgroundColor3 = C.DOWN
	badge.BorderSizePixel = 0
	badge.ZIndex = 31
	badge.Parent = row
	Theme.corner(badge, 4)
	local bt = Theme.fixed(badge, "BOLD", MIN_TEXT, Color3.new(1, 1, 1), track("LIVE"))
	bt.Size = UDim2.fromScale(1, 1)
	bt.TextXAlignment = Enum.TextXAlignment.Center
	bt.ZIndex = 32

	local who = Theme.fixed(row, "MED", MIN_TEXT, tint, track(string.upper(display)))
	who.Name = "Source"
	who.Size = UDim2.fromScale(nx(NEWS_W - 88), ny(22))
	who.Position = UDim2.fromScale(nx(76), ny(10))
	who.TextTruncate = Enum.TextTruncate.AtEnd
	who.ZIndex = 31

	local body = Theme.fixed(row, "MED", 17, C.INK, text)
	body.Name = "Headline"
	body.TextWrapped = true
	body.TextYAlignment = Enum.TextYAlignment.Top
	body.TextTruncate = Enum.TextTruncate.AtEnd
	body.Size = UDim2.fromScale(nx(NEWS_W - 24), ny(NEWS_H - 46))
	body.Position = UDim2.fromScale(nx(12), ny(38))
	body.ZIndex = 31

	Theme.fadePrime(row)
	Theme.fadeSet(row, false)
	Theme.fade(row, true, Theme.TWEEN.BASE)

	table.insert(self._newsToasts, row)
	while #self._newsToasts > (self._newsMax or NEWS_TOAST_MAX) do
		local old = table.remove(self._newsToasts, 1)
		if old then old:Destroy() end
	end

	-- restack, newest at the bottom
	for i, r in ipairs(self._newsToasts) do
		local y = restY - (#self._newsToasts - i) * NEWS_STEP_YS
		TweenService:Create(r, Theme.TWEEN.BASE, { Position = UDim2.fromScale(0, y) }):Play()
	end

	task.delay(NEWS_TOAST_HOLD, function()
		local idx = table.find(self._newsToasts, row)
		if idx then table.remove(self._newsToasts, idx) end
		if row.Parent then
			Theme.fade(row, false, Theme.TWEEN.SLOW)
			task.delay(0.55, function()
				if row.Parent then row:Destroy() end
			end)
		end
	end)
end

-- ───────────────────────────────────────────────────────────────────
-- random events
-- ───────────────────────────────────────────────────────────────────

function Alerts:marketEvent(payload: any)
	if type(payload) ~= "table" then return end

	-- The live server sends { phase, id, label, text, tint, ... } — the copy is
	-- in `text` for all three phases. The older field names are still accepted
	-- because two lanes wrote against this remote before it was pinned down.
	local def = eventDef(payload.id or payload.event)
	local stage = string.lower(str(payload.phase or payload.stage or payload.step, ""))
	if stage == "" then
		-- No stage field: infer from what is present rather than dropping it.
		stage = payload.headline and "land" or "telegraph"
	end

	local label = str(payload.label or (def and def.label), "MARKET EVENT")
	local tint = tintColour(payload.tint or (def and def.tint))

	-- MOBILE HUD (2026-10-14): on a phone, a phone push through the queue
	if self._compact then
		self:_mobileEvent(stage, payload, def, label)
		return
	end

	if stage == "telegraph" or stage == "warn" or stage == "incoming" then
		local text = str(payload.text or payload.telegraph or (def and def.telegraph),
			"SOMETHING IS ABOUT TO HAPPEN")
		local secs = tonumber(payload.inSeconds) or tonumber(payload.duration) or TELEGRAPH_TIME
		self:_eventTelegraph(label, text, secs, payload.source)

	elseif stage == "land" or stage == "hit" or stage == "fire" or stage == "start" then
		local head = str(payload.text or payload.headline or (def and def.headline), label)
		local blurb = str(payload.blurb or (def and def.blurb), "")
		self:_eventLand(label, head, blurb, tint, tonumber(payload.hold) or BANNER_HOLD,
			payload.source, tonumber(payload.tier))

	elseif stage == "toast" then
		-- one line to one player (Pranks: YOU LOOK HOW THAT FELT.), no banner
		self:toast(str(payload.text, ""), C.ACCENT, tonumber(payload.hold) or 3.6)

	elseif stage == "end" or stage == "over" or stage == "clear" then
		-- the server writes its own "over" copy per event kind; use it
		self._eventToken += 1
		self:_hideEvent()
		self:toast(str(payload.text, kickerText(payload.source, label) .. " · OVER"), C.DIM, 2.0)
	end
end


--[[
	THE TELEGRAPH. Same information as before, re-ordered for reading:
	the source chip, "INCOMING · <event name>" as the kicker in warn, the
	telegraph copy as the white headline, and no blurb (the event name that
	used to be the blurb is in the kicker now).

	The warning still BUILDS: the countdown hairline runs out and the pulse
	on the hairline border and the accent bar speeds up as it does. The pulse
	waits for the fade-in to finish so the two do not fight over the same
	transparency, and whatever state it leaves is put back to rest by the
	landing's fade.
]]
function Alerts:_eventTelegraph(label: string, text: string, seconds: number, source: string?)
	self._eventToken += 1
	local mine = self._eventToken

	task.spawn(function()
		local h = self:_layoutEvent(source, "INCOMING   ·   " .. label, C.WARN, nil, "", text, "")
		if self._eventToken ~= mine then return end

		self.eventBar.BackgroundColor3 = C.WARN
		self.eventFill.BackgroundColor3 = C.WARN
		self.eventFill.Size = UDim2.fromScale(1, 1)
		self.eventStroke.Color = C.WARN
		self.eventStroke.Thickness = 1.5
		self:_showEvent(h, C.WARN)

		local started = os.clock()
		local dur = math.max(seconds, 0.2)
		local settle = Theme.TWEEN.BASE.Time
		while self._eventToken == mine do
			local el = os.clock() - started
			local t = el / dur
			if t >= 1 then break end
			self.eventFill.Size = UDim2.fromScale(1 - t, 1)
			if el > settle then
				local rate = 2 + t * 8
				local wave = (math.sin(el * rate * math.pi * 2) + 1) / 2
				self.eventStroke.Transparency = (1 - wave) * 0.55
				self.eventStroke.Thickness = 1.2 + wave * 1.8
				self.eventBar.BackgroundTransparency = (1 - wave) * 0.45
			end
			task.wait(1 / 20)
		end
		if self._eventToken == mine then
			self.eventFill.Size = UDim2.fromScale(0, 1)
			self.eventStroke.Transparency = 0
			self.eventBar.BackgroundTransparency = 0
			-- If "land" never arrives, do not leave a warning on screen forever.
			task.delay(BANNER_HOLD, function()
				self:_hideEvent(mine)
			end)
		end
	end)
end

--[[
	THE LANDING. Kicker = source chip + the event's name in grey-blue (the
	label) + the tier chip right-aligned; the headline white; the blurb one
	white sentence. The meaning colour (`tint`) is the accent bar and the
	countdown, and flashes the panel once as it lands. The border stays the
	gold hairline — structure — except on a MAJOR, which is red.

	Severity only for the things that can hurt: tier 0 is a blessing or a
	gift, and stamping MINOR on a bonus wire would read as a warning.
]]
function Alerts:_eventLand(label: string, headline: string, blurb: string, tint: Color3, hold: number,
	source: string?, tier: number?)
	self._eventToken += 1
	local mine = self._eventToken

	local t = tonumber(tier) or 0
	local sev = SEVERITY[t]
	local style = if t >= 3 then "major" elseif t == 2 then "serious" else "minor"

	task.spawn(function()
		local h = self:_layoutEvent(source, label, C.DIM, sev, style, headline, blurb)
		if self._eventToken ~= mine then return end

		self.eventBar.BackgroundColor3 = tint
		self.eventFill.BackgroundColor3 = tint
		self.eventFill.Size = UDim2.fromScale(1, 1)
		self.eventStroke.Color = if t >= 3 then C.DOWN else C.GOLD_DEEP
		self.eventStroke.Thickness = if t >= 3 then 2 else 1.2
		self:_showEvent(h, tint)

		local started = os.clock()
		local dur = math.max(hold, 0.5)
		while self._eventToken == mine do
			local k = (os.clock() - started) / dur
			if k >= 1 then break end
			self.eventFill.Size = UDim2.fromScale(1 - k, 1)
			task.wait(1 / 20)
		end
		self:_hideEvent(mine)
	end)
end

-- ───────────────────────────────────────────────────────────────────
-- liquidation
-- ───────────────────────────────────────────────────────────────────

function Alerts:liquidation(info: any)
	local asset = "POSITION"
	local net = 0
	local lev = 0
	if type(info) == "table" then
		asset = str(info.asset, "POSITION")
		net = tonumber(info.net) or 0
		lev = tonumber(info.leverage) or 0
	end

	-- MOBILE HUD (2026-10-14): a cut-in on a phone: it takes the centre slot
	-- and pushes whatever was there back into the queue
	if self._compact then
		HudQueue.push({
			key = "liquidation", pri = HudQueue.PRI.CUTIN, hold = SLAM_HOLD + 0.6,
			-- ONE HUD (2026-10-15): with the terminal open, this line across its header
			line = if lev > 0
				then ("LIQUIDATED · %s %s  %s"):format(asset, Format.leverage(lev), Format.pnl(net))
				else ("LIQUIDATED · %s  %s"):format(asset, Format.pnl(net)),
			show = function() self:_slamLiquidation(asset, net, lev) end,
			hide = function()
				self._slamToken += 1
				self.slam.Visible = false
			end,
		})
		return
	end
	self:_slamLiquidation(asset, net, lev)
end

function Alerts:_slamLiquidation(asset: string, net: number, lev: number)
	self._slamToken += 1
	local mine = self._slamToken

	self.slamTitle.Text = "LIQUIDATED"
	self.slamTitle.TextColor3 = C.DOWN
	self.slamSub.Text = lev > 0
		and ("%s %s   %s"):format(asset, Format.leverage(lev), Format.pnl(net))
		or ("%s   %s"):format(asset, Format.pnl(net))
	self.slamSub.TextColor3 = C.DOWN

	self.slam.Visible = true
	for _, o in ipairs({ self.slamTitle, self.slamSub }) do
		o.TextTransparency = 0
	end
	-- MOBILE HUD (2026-10-14): the slam's home is the centre slot on a phone
	local home = self._slamPos or UDim2.fromScale(0.5, SLAM_Y)
	self.slam.Position = home + UDim2.fromScale(0, ys(9))
	TweenService:Create(self.slam, Theme.TWEEN.BASE, {
		Position = home,
	}):Play()

	task.delay(SLAM_HOLD, function()
		if self._slamToken ~= mine then return end
		for _, o in ipairs({ self.slamTitle, self.slamSub }) do
			TweenService:Create(o, Theme.TWEEN.SLOW, { TextTransparency = 1 }):Play()
		end
		task.delay(0.55, function()
			if self._slamToken == mine then
				self.slam.Visible = false
			end
		end)
	end)
end

-- ───────────────────────────────────────────────────────────────────
-- phase cards. Instant on, instant off (§5).
-- ───────────────────────────────────────────────────────────────────
function Alerts:hideCard()
	self._sceneToken += 1   -- stops a boat that is still coming in
	self.card.Visible = false
end

--[[
	Show the phase card.

	Takes a table rather than eight positional arguments. The old signature
	was `(kicker, title, big, bigColour, sub, sub2, sub3, accent)` and every
	call site was a wall of strings and empty strings where you had to count
	commas to know which line you were editing — which is how
	`"QUOTA  " .. money` ended up carrying its own layout inside a string.

	Fields, all optional except `title`:
	  kicker   tracked caps above the rule — where you are
	  title    the moment, in the display face
	  caption  the label inside the gold value box
	  value    the number inside it
	  colour   what colour that number is (up/down/gold)
	  sub      supporting figures, monospace
	  note     the line telling the player what to do — white, not grey
	  footnote anything quieter still
	  accent   the card's border colour
	  scene    a picture between the title and the value box ("FBI_BOAT"),
	           or nil for the ordinary card. Every other card passes nil,
	           which is what takes the last one's scene back out.
]]
function Alerts:showCard(o: {
	kicker: string?, title: string?, caption: string?, value: string?,
	colour: Color3?, sub: string?, note: string?, footnote: string?, accent: Color3?,
	scene: string?,
})
	local accent = o.accent or C.ACCENT

	self.cardKicker.Text = track(o.kicker or "")
	self.cardTitle.Text = o.title or ""

	local value = o.value or ""
	local hasValue = (value ~= "")
	self.cardValueBox.Visible = hasValue
	if hasValue then
		self.cardValueCap.Text = track(o.caption or "")
		self.cardBig.Text = value
		self.cardBig.TextColor3 = o.colour or C.INK
		self.cardValueEdge.Color = accent
		-- With no caption the number owns the whole box rather than sitting
		-- oddly right-of-centre in it.
		self.cardBig.TextXAlignment = (o.caption and o.caption ~= "")
			and Enum.TextXAlignment.Right
			or Enum.TextXAlignment.Center
		self.cardBig.Position = UDim2.fromOffset((o.caption and o.caption ~= "") and 166 or 18, 0)
		self.cardBig.Size = UDim2.new(1, (o.caption and o.caption ~= "") and -184 or -36, 1, 0)
	end

	self.cardSub.Text = o.sub or ""
	self.cardSub2.Text = o.note or ""
	self.cardSub3.Text = o.footnote or ""

	if self.cardStroke then
		self.cardStroke.Color = accent
	end
	self.card.Visible = true
	-- after Visible, not before: the scene's loop runs while the card is up,
	-- and task.spawn starts it immediately
	self:_setCardScene(o.scene)
end

-- One entry point for PhaseChanged so the client script does not have to know
-- what any of these phases mean.
function Alerts:phase(p: any, prevPhase: string?)
	if type(p) ~= "table" then return end
	local P = Config.PHASE
	local phase = tostring(p.phase or "")
	local day = tonumber(p.day) or 0
	local bank = tonumber(p.bank) or 0
	local quota = tonumber(p.quota) or 0

	if type(p.warning) == "string" then
		self:quotaWarning(p.warning)
	end
	if p.beatChanged and type(p.beat) == "string" then
		local urgent = (p.beat == Config.TRADING_BEATS.CLOSING.label)
			or (p.beat == Config.TRADING_BEATS.FINAL.label)
		self:toast(p.beat, urgent and C.ACCENT or C.DIM, 2.4)
	end

	-- MOBILE HUD (2026-10-14): on a phone the day start is the title card
	-- and the day's other cards are pushes from THE FIRM, one at a time.
	-- The run's end (COLLAPSE / CASHOUT) keeps its card: nothing else is
	-- left to play.
	if self._compact and (phase == P.PREP or phase == P.SETTLEMENT or phase == P.DEBRIEF or phase == P.SHOP) then
		self:hideCard()
		self:_mobilePhase(p, phase, day, bank, quota)
		return
	end
	-- REAL DEVICE (2026-10-21), her phone (20.png): the opening bell was the
	-- old green pill. On ONE HUD it is a push from THE FIRM, in the queue
	-- like the day's other cards.
	if self._compact and phase == P.TRADING then
		self:hideCard()
		if prevPhase ~= P.TRADING then self:_mobileOpen(p.finalDay == true, quota) end
		return
	end

	if phase == P.PREP then
		self:showCard({
			kicker = "THE FIRM",
			title = Format.day(day),
			caption = "QUOTA",
			value = Format.money(quota),
			colour = C.ACCENT,
			sub = "SHARED BANK   " .. Format.money(bank),
			note = "Get to a desk. The bell rings shortly.",
		})

	elseif phase == P.SETTLEMENT then
		local passed = p.passed and true or false
		local forced = tonumber(p.forcedClosed) or 0
		self:showCard({
			kicker = ("%s · SETTLEMENT"):format(Format.day(day)),
			title = passed and "QUOTA MET" or "QUOTA MISSED",
			caption = passed and "OVER BY" or "SHORT BY",
			value = passed
				and ("+" .. Format.money(tonumber(p.surplus) or 0))
				or ("-" .. Format.money(tonumber(p.shortfall) or 0)),
			colour = passed and C.UP or C.DOWN,
			sub = ("%d position%s force-closed at the bell"):format(forced, forced == 1 and "" or "s"),
			note = passed and "The firm survives another day."
				or "The firm cannot cover its obligations.",
			accent = passed and C.UP or C.DOWN,
		})

	elseif phase == P.DEBRIEF then
		local best, worst = p.best, p.worst
		local line = "No trades closed today."
		if type(best) == "table" then
			line = ("Best: %s  %s  %s"):format(
				best.who and Names.forUser(tostring(best.who)) or "?",
				tostring(best.asset or "?"),
				Format.pnl(tonumber(best.net) or 0))
		end
		local line2 = ""
		if type(worst) == "table" and (tonumber(worst.net) or 0) < 0 then
			line2 = ("Worst: %s  %s  %s%s"):format(
				worst.who and Names.forUser(tostring(worst.who)) or "?",
				tostring(worst.asset or "?"),
				Format.pnl(tonumber(worst.net) or 0),
				worst.liquidated and "   (liquidated)" or "")
		end
		local profit = tonumber(p.dayProfit) or 0
		self:showCard({
			kicker = "DEBRIEF",
			title = Format.day(day) .. " PROFIT",
			caption = "NET",
			value = Format.pnl(profit),
			colour = Theme.dirColor(Format.direction(profit, 0.5)),
			sub = line,
			note = line2,
		})

	elseif phase == P.SHOP then
		self:showCard({
			kicker = "BETWEEN DAYS",
			title = "THE SHOP IS OPEN",
			caption = "SHARED BANK",
			value = Format.money(bank),
			colour = C.ACCENT,
			note = "Shop money and quota money are the same money.",
			footnote = "Spend it anyway.",
		})
		task.delay(4.5, function()
			if self.card.Visible and self.cardTitle.Text == "THE SHOP IS OPEN" then
				self:hideCard()
			end
		end)

	--[[
		COLLAPSE has two renderings and CASHOUT has two, chosen by `ending`,
		which Round decides once (Round:_ending) and sends on the packet. This
		file never compares Heat to a threshold itself: a client that did
		would be a second opinion about which ending happened. A packet with
		no `ending` gets the plain card, which is the older server's card.
	]]
	elseif phase == P.COLLAPSE then
		local days = tonumber(p.daysSurvived) or 0
		local total = tonumber(p.totalProfit) or 0
		local survivedDays = ("%d DAY%s"):format(days, days == 1 and "" or "S")
		if p.ending == "FBI_BOAT" then
			-- The same card with the boat in it. The situation is the joke;
			-- the copy only has to report it.
			local heatAtEnd = tonumber(p.heatAtEnd)
			self:showCard({
				kicker = "THE FIRM COLLAPSED",
				title = "THE FBI HAS A BOAT",
				caption = "SURVIVED",
				value = survivedDays,
				colour = C.DOWN,
				sub = (if heatAtEnd then ("Heat %d / %d   ·   "):format(heatAtEnd, Config.HEAT_MAX) else "")
					.. "total profit " .. Format.pnl(total),
				note = "The office is on the twelfth floor. They brought the boat anyway.",
				footnote = "Everyone is asked to remain at their desks.",
				accent = C.DOWN,
				scene = "FBI_BOAT",
			})
		else
			self:showCard({
				kicker = "STONK STREET",
				title = "THE FIRM COLLAPSED",
				caption = "SURVIVED",
				value = survivedDays,
				colour = C.DOWN,
				sub = "Total profit   " .. Format.pnl(total),
				accent = C.DOWN,
			})
		end

	--[[
		The other ending. Deliberately the same card SHAPE as the collapse:
		same kicker, same caption slot, same one-line sub. The difference is
		the colour and the verb, because a win that arrives in a completely
		different layout reads as a different game rather than as the good
		outcome of this one.
	]]
	elseif phase == P.CASHOUT then
		local days = tonumber(p.daysSurvived) or 0
		local total = tonumber(p.totalProfit) or 0
		local bank = tonumber(p.bank) or 0
		local sub = ("Survived all %d day%s   ·   total profit %s")
			:format(days, days == 1 and "" or "s", Format.pnl(total))
		if p.ending == "LEAVING_DO" then
			--[[
				THE LEAVING DO (HANDOFF_EVENTS §8b.12), the card half. The
				scene half — the party on the floor, the interns, the bull in
				its sunglasses — belongs to SetPieces and is not built; this
				copy says nothing that only the scene could make true.
			]]
			self:showCard({
				kicker = "YOU GOT OUT",
				title = "THE LEAVING DO",
				caption = "CASHED OUT",
				value = Format.money(bank),
				colour = C.UP,
				sub = sub,
				note = "There is a cake. The card is signed by eight interns nobody has met.",
				footnote = "The firm is wound up. Nobody is going to prison.",
				accent = C.ACCENT,
			})
		else
			self:showCard({
				kicker = "STONK STREET",
				title = "YOU GOT OUT",
				caption = "CASHED OUT",
				value = Format.money(bank),
				colour = C.UP,
				sub = sub,
				note = "The firm is wound up. Nobody is going to prison.",
				accent = C.ACCENT,
			})
		end

	elseif phase == P.TRADING then
		self:hideCard()
		if prevPhase ~= P.TRADING then
			local final = p.finalDay == true
			self:toast(
				final and "FINAL DAY. MAKE THE NUMBER AND GET OUT." or "OPENING BELL · THE MARKET IS LIVE",
				final and C.ACCENT or C.UP, final and 3.2 or 2.4)
		end

	elseif phase == P.LOBBY then
		self:hideCard()
	end
end

-- ───────────────────────────────────────────────────────────────────
-- the arrest sequence
-- ───────────────────────────────────────────────────────────────────
local ARREST_STEPS: { [string]: { kicker: string, line: string, slam: boolean } } = {
	ding = { kicker = "FLOOR 12", line = "The elevator just dinged. Nobody called it.", slam = false },
	doors = { kicker = "FLOOR 12", line = "The doors are opening.", slam = false },
	walk = { kicker = "ON THE FLOOR", line = "Someone is walking towards a desk.", slam = false },
	cuff = { kicker = "ARREST", line = "Cuffs on.", slam = true },
	jail = { kicker = "HOLDING", line = "Benched. The rest of the firm keeps trading.", slam = false },
	release = { kicker = "RELEASED", line = "Back on the floor.", slam = false },
}

function Alerts:arrest(payload: any)
	local step = ""
	local who: string? = nil
	local seconds: number? = nil
	local seized: number? = nil

	if type(payload) == "table" then
		-- Live shape: { step, target (a player NAME), index, total, value, max,
		-- jailSeconds }. `who`/`player` are older spellings of `target`.
		step = string.lower(str(payload.step or payload.stage or payload.phase, ""))
		if type(payload.who) == "string" then who = payload.who end
		if type(payload.player) == "string" then who = payload.player end
		if type(payload.target) == "string" then who = payload.target end
		seconds = tonumber(payload.jailSeconds or payload.seconds or payload.duration)
		seized = tonumber(payload.seized or payload.penalty)
	elseif type(payload) == "string" then
		step = string.lower(payload)
	end

	local def = ARREST_STEPS[step]
	if not def then return end

	self._arrestToken += 1
	local mine = self._arrestToken
	-- `who` arrives as a username off the arrest payload; the banner shows the
	-- display name. See shared/Names.
	local name: string? = who and Names.upperForUser(who) or nil

	local line = def.line
	if step == "walk" and name then
		line = ("They are walking towards %s."):format(name)
	elseif step == "cuff" and name then
		line = ("%s is under arrest."):format(name)
	elseif step == "jail" then
		local parts = { name and (name .. " is in holding.") or "In holding." }
		if seconds then table.insert(parts, Format.clock(seconds) .. " benched.") end
		if seized then table.insert(parts, Format.money(seized) .. " seized.") end
		line = table.concat(parts, "  ")
	elseif step == "release" and name then
		line = ("%s is back on the floor."):format(name)
	end

	-- MOBILE HUD (2026-10-14): a cut-in on a phone. Each step replaces the
	-- last in place; the strip owns the centre slot until the sequence ends.
	if self._compact then
		HudQueue.push({
			key = "arrest", pri = HudQueue.PRI.CUTIN,
			hold = if step == "release" then 4 else ARREST_STRIP_HOLD,
			-- ONE HUD (2026-10-15): with the terminal open, this line across its header
			line = def.kicker .. " · " .. line,
			lineTone = if step == "release" then "ink" else "bad",
			show = function() self:_arrestRender(step, def, line, name, mine) end,
			hide = function()
				if self._arrestToken == mine then self.arrestPanel.Visible = false end
			end,
		})
		return
	end
	self:_arrestRender(step, def, line, name, mine)
end

function Alerts:_arrestRender(step: string, def: any, line: string, name: string?, mine: number)
	self.arrestStep.Text = track(def.kicker)
	self.arrestTxt.Text = line
	self.arrestTxt.TextColor3 = (step == "release") and C.INK or C.DOWN
	if self.arrestStroke then
		self.arrestStroke.Color = C.DOWN
		self.arrestStroke.Thickness = (step == "cuff") and 3 or 2
	end
	self.arrestPanel.Visible = true

	-- the ding is the most important sound in the game; with no audio yet it at
	-- least gets a flash of its own
	if step == "ding" then
		self.arrestPanel.BackgroundTransparency = 0
		TweenService:Create(self.arrestPanel, Theme.TWEEN.SLOW, { BackgroundTransparency = 0.08 }):Play()
	end

	if def.slam then
		self._slamToken += 1
		local slamMine = self._slamToken
		self.slamTitle.Text = "ARRESTED"
		self.slamTitle.TextColor3 = C.DOWN
		self.slamSub.Text = name or ""
		self.slamSub.TextColor3 = C.DOWN
		-- MOBILE HUD (2026-10-14): under the arrest strip, in the centre slot
		if self._compact and self._slamPos then self.slam.Position = self._slamPos end
		self.slam.Visible = true
		for _, o in ipairs({ self.slamTitle, self.slamSub }) do
			o.TextTransparency = 0
		end
		task.delay(SLAM_HOLD + 0.6, function()
			if self._slamToken ~= slamMine then return end
			for _, o in ipairs({ self.slamTitle, self.slamSub }) do
				TweenService:Create(o, Theme.TWEEN.SLOW, { TextTransparency = 1 }):Play()
			end
			task.delay(0.55, function()
				if self._slamToken == slamMine then
					self.slam.Visible = false
				end
			end)
		end)
	end

	-- The sequence normally replaces this strip step by step. This only fires
	-- if the server stops sending, so a half-finished arrest cannot leave a
	-- permanent bar on the screen.
	local hold = (step == "release") and 4 or ARREST_STRIP_HOLD
	task.delay(hold, function()
		if self._arrestToken == mine then
			self.arrestPanel.Visible = false
		end
	end)
end

-- ───────────────────────────────────────────────────────────────────
-- MOBILE HUD v2 (2026-10-14): the phone's pop-ups
-- ───────────────────────────────────────────────────────────────────
--[[
	The owner's picks (docs/mockups/mobile_hud/notify.png):
	  * the DAY start is option A's TITLE CARD: no box, "THE OPENING BELL",
	    a big Luckiest Guy "DAY 2", a thin gold rule, then QUOTA · BELL IN.
	    Centred in the centre slot, about 3 s, then it fades;
	  * every other pop-up is option B's PHONE PUSH: a light glass card, an
	    app tile (MARKETS red M, THE FIRM gold F), the app and the time left
	    in small caps, a bold Oswald title and one navy body line.
	Rejected, so not built: the breaking tape, the C slabs, the old pill.
	Both live on `self.mob`, a layer in screen px (Screen.fitRoot), placed
	from HudZones.centre, and only ever shown by a HudQueue item.
]]
local GOTHAM_SSM = "rbxasset://fonts/families/GothamSSm.json"
local PUSH_META_FACE = Font.new(GOTHAM_SSM, Enum.FontWeight.Bold)
local PUSH_BODY_FACE = Font.new(GOTHAM_SSM, Enum.FontWeight.Medium)
local LUCKY_FACE = Font.fromEnum(Enum.Font.LuckiestGuy) -- the game's display face (the menu's wordmark)
local GLASS = Color3.fromRGB(236, 240, 248)
local NAVY_INK = Color3.fromRGB(14, 22, 48)
local META_INK = Color3.fromRGB(90, 100, 128)
local BODY_INK = Color3.fromRGB(58, 68, 96)
local TITLE_KICK = Color3.fromRGB(200, 208, 228)

local APPS: { [string]: any } = {
	["THE MARKET"] = { name = "MARKETS", letter = "M", tile = Color3.fromRGB(217, 72, 72), ink = Color3.new(1, 1, 1) },
	["THE FIRM"] = { name = "THE FIRM", letter = "F", tile = Color3.fromRGB(232, 184, 74), ink = Color3.fromRGB(26, 20, 5) },
	["THE BULL"] = { name = "THE BULL", letter = "B", tile = Color3.fromRGB(46, 160, 90), ink = Color3.new(1, 1, 1) },
}
local function appFor(source: any): any
	if type(source) == "string" and APPS[source] then return APPS[source] end
	if type(source) == "string" and source ~= "" then
		local up = string.upper(source)
		local base = (up:gsub("^THE%s+", ""))
		return { name = up, letter = string.sub(base, 1, 1), tile = C.EDGE, ink = Color3.new(1, 1, 1) }
	end
	return APPS["THE MARKET"]
end

local function fixedLabel(parent: Instance, face: Font, size: number, colour: Color3, txt: string?): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.BorderSizePixel = 0
	t.FontFace = face
	t.TextSize = size
	t.TextColor3 = colour
	t.Text = txt or ""
	t.RichText = false
	t.TextWrapped = false
	t.TextTruncate = Enum.TextTruncate.AtEnd
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextYAlignment = Enum.TextYAlignment.Center
	t.Parent = parent
	return t
end

function Alerts:_buildMobile()
	local layer = Theme.group(self.gui, "MobileHud")
	layer.ZIndex = 44
	layer.Visible = false
	self.mob = layer

	-- ── A: the DAY title card (no box) ─────────────────────────────
	local title = Theme.group(layer, "DayTitle")
	title.AnchorPoint = Vector2.new(0.5, 0)
	title.Size = UDim2.fromOffset(400, 100)
	title.Visible = false
	title.ZIndex = 45
	self.titleCard = title
	--[[
		REAL DEVICE (2026-10-21), her phone (15.png): the kicker sat on the
		office's wall ticker and read as noise. Still no box (her pick): a
		soft navy glow behind the words, so the card reads over whatever the
		camera is looking at. Four nested-size navy stadiums
		(siblings, so no corner sits inside another), each 0.86 see-through
		and fading out at its ends: about 0.5 dark at the centre, nothing at
		the rim. No texture, nothing uploaded.
	]]
	for i, f in ipairs({ 1.0, 0.84, 0.68, 0.52 }) do
		local h = Instance.new("Frame")
		h.Name = "Halo" .. i
		h.BackgroundColor3 = C.BG
		h.BackgroundTransparency = 0.86
		h.BorderSizePixel = 0
		h.AnchorPoint = Vector2.new(0.5, 0.5)
		h.Position = UDim2.fromScale(0.5, 0.48)
		h.Size = UDim2.new(0.75 * f, 30 * f, f, 34 * f)
		h.ZIndex = 45
		h.Parent = title
		local hc = Instance.new("UICorner")
		hc.CornerRadius = UDim.new(0.5, 0)
		hc.Parent = h
		local hg = Instance.new("UIGradient")
		hg.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0), NumberSequenceKeypoint.new(0.75, 0), NumberSequenceKeypoint.new(1, 1),
		})
		hg.Parent = h
	end

	local kick = fixedLabel(title, Theme.FACE.BOLD, 12, TITLE_KICK, track("THE OPENING BELL"))
	kick.Name = "Kicker"
	kick.TextXAlignment = Enum.TextXAlignment.Center
	kick.Size = UDim2.new(1, 0, 0, 16)
	-- a soft navy edge for the world behind it (a UIStroke, so Theme.fade
	-- takes it out with the text)
	local function shade(l: TextLabel)
		local st = Instance.new("UIStroke")
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		st.Color = C.BG
		st.Thickness = 1
		st.Transparency = 0.55
		st.Parent = l
	end
	shade(kick)
	kick.ZIndex = 46

	-- the number, with a hard navy drop under it (the mock's text-shadow)
	local drop = fixedLabel(title, LUCKY_FACE, 44, C.BG, "")
	drop.Name = "DayDrop"
	drop.TextXAlignment = Enum.TextXAlignment.Center
	drop.TextTransparency = 0.25
	drop.Size = UDim2.new(1, 0, 0, 46)
	drop.Position = UDim2.fromOffset(0, 21)
	drop.ZIndex = 46
	local big = fixedLabel(title, LUCKY_FACE, 44, C.INK, "")
	big.Name = "Day"
	big.TextXAlignment = Enum.TextXAlignment.Center
	big.Size = UDim2.new(1, 0, 0, 46)
	big.Position = UDim2.fromOffset(0, 18)
	big.ZIndex = 47
	self.titleDay, self.titleDrop = big, drop

	local rule = Instance.new("Frame")
	rule.Name = "Rule"
	rule.AnchorPoint = Vector2.new(0.5, 0)
	rule.BackgroundColor3 = C.ACCENT
	rule.BorderSizePixel = 0
	rule.Position = UDim2.new(0.5, 0, 0, 70)
	rule.Size = UDim2.fromOffset(120, 2)
	rule.ZIndex = 46
	rule.Parent = title
	Theme.corner(rule, 1)

	local row = Theme.group(title, "Line")
	row.Position = UDim2.fromOffset(0, 78)
	row.Size = UDim2.new(1, 0, 0, 20)
	local rl = Instance.new("UIListLayout")
	rl.FillDirection = Enum.FillDirection.Horizontal
	rl.HorizontalAlignment = Enum.HorizontalAlignment.Center
	rl.VerticalAlignment = Enum.VerticalAlignment.Center
	rl.SortOrder = Enum.SortOrder.LayoutOrder
	rl.Parent = row
	local function part(face: Font, size: number, colour: Color3, order: number): TextLabel
		local t = fixedLabel(row, face, size, colour, "")
		t.TextTruncate = Enum.TextTruncate.None
		t.AutomaticSize = Enum.AutomaticSize.X
		t.Size = UDim2.fromOffset(0, 20)
		t.LayoutOrder = order
		shade(t)
		t.ZIndex = 46
		return t
	end
	part(Theme.FACE.BOLD, 15, C.INK, 1).Text = "QUOTA "
	self.titleQuota = part(Theme.FACE.NUMB, 15, C.ACCENT, 2)
	part(Theme.FACE.BOLD, 15, C.DIM, 3).Text = "  ·  "
	self.titleBell = part(Theme.FACE.NUMB, 13, TITLE_KICK, 4)
	Theme.fadePrime(title)

	-- ── B: the phone push (light glass) ────────────────────────────
	local push = Instance.new("Frame")
	push.Name = "PhonePush"
	push.AnchorPoint = Vector2.new(0.5, 0)
	push.BackgroundColor3 = GLASS
	push.BackgroundTransparency = 0.06
	push.BorderSizePixel = 0
	push.Size = UDim2.fromOffset(380, 70)
	push.Visible = false
	push.ZIndex = 45
	push.Parent = layer
	Theme.corner(push, 16)
	local edge = Instance.new("UIStroke")
	edge.Color = NAVY_INK
	edge.Transparency = 0.82
	edge.Thickness = 1
	edge.Parent = push
	self.push = push

	local tile = Instance.new("Frame")
	tile.Name = "Tile"
	tile.BorderSizePixel = 0
	tile.Position = UDim2.fromOffset(12, 10)
	tile.Size = UDim2.fromOffset(34, 34)
	tile.ZIndex = 46
	tile.Parent = push
	Theme.corner(tile, 9)
	local letter = fixedLabel(tile, LUCKY_FACE, 22, C.INK, "M")
	letter.Name = "Letter"
	letter.TextXAlignment = Enum.TextXAlignment.Center
	letter.Position = UDim2.fromOffset(0, 2)
	letter.Size = UDim2.fromScale(1, 1)
	letter.ZIndex = 47
	self.pushTile, self.pushLetter = tile, letter

	local app = fixedLabel(push, PUSH_META_FACE, 11, META_INK, "")
	app.Name = "App"
	app.Position = UDim2.fromOffset(56, 9)
	app.Size = UDim2.new(1, -(56 + 12 + 76), 0, 14)
	app.ZIndex = 46
	local when = fixedLabel(push, PUSH_META_FACE, 11, META_INK, "")
	when.Name = "When"
	when.AnchorPoint = Vector2.new(1, 0)
	when.TextXAlignment = Enum.TextXAlignment.Right
	when.Position = UDim2.new(1, -12, 0, 9)
	when.Size = UDim2.fromOffset(76, 14)
	when.ZIndex = 46
	local head = fixedLabel(push, Theme.FACE.BOLD, 16, NAVY_INK, "")
	head.Name = "Title"
	head.Position = UDim2.fromOffset(56, 24)
	head.Size = UDim2.new(1, -(56 + 12), 0, 20)
	head.ZIndex = 46
	local body = fixedLabel(push, PUSH_BODY_FACE, 12, BODY_INK, "")
	body.Name = "Body"
	body.Position = UDim2.fromOffset(56, 45)
	body.Size = UDim2.new(1, -(56 + 12), 0, 16)
	body.ZIndex = 46
	self.pushApp, self.pushWhen, self.pushHead, self.pushBody = app, when, head, body
	Theme.fadePrime(push)
end

-- Both pop-ups sit at the top of the centre slot, centred on the safe area.
function Alerts:_placeMobile(z: any)
	local mob = self.mob
	if not mob then return end
	Screen.fitRoot(self.gui, mob)
	mob.Visible = true
	local c = z.centre
	local cfg = HudZones.cfg()
	-- ONE HUD (2026-10-14): both cards are drawn in phone px and grown by
	-- the design's scale (a UIScale on each; it grows them from their top
	-- centre anchor, so they stay centred)
	local k = z.k or 1
	local pw = math.min((tonumber((cfg.PUSH or {}).W) or 380) * k, c.w)
	for _, card in ipairs({ self.titleCard, self.push } :: { GuiObject }) do
		local us = card:FindFirstChild("OneHudScale") :: UIScale?
		if not us then
			local u = Instance.new("UIScale")
			u.Name = "OneHudScale"
			u.Parent = card
			us = u
		end
		(us :: UIScale).Scale = k
	end
	-- REAL DEVICE (2026-10-21): the 100-tall card in the MIDDLE of the
	-- 160-tall centre slot, not at its top: off the wall ticker under the strip
	self.titleCard.Position = UDim2.fromOffset(math.floor(z.cx), c.y + math.max(0, math.floor((c.h - 100 * k) / 2)))
	self.titleCard.Size = UDim2.fromOffset(math.floor(c.w / k), 100)
	self.push.Position = UDim2.fromOffset(math.floor(z.cx), c.y)
	self.push.Size = UDim2.fromOffset(math.floor(pw / k), 70)
end

--[[
	The title card. `bellAt` is the os.clock() the bell rings at (the PREP
	packet's timeLeft from when it arrived), so BELL IN counts down live.
	Shown `hold` s, then fades over `fade`; the queue item is hold + fade.
]]
function Alerts:_titleShow(item: any, day: number, quota: number, bellAt: number, hold: number, fade: number)
	self._titleItem = item
	local card = self.titleCard
	local dayText = Format.day(day)
	self.titleDay.Text = dayText
	self.titleDrop.Text = dayText
	self.titleQuota.Text = Format.money(quota)
	Theme.fadeSet(card, false)
	card.Visible = true
	Theme.fade(card, true, Theme.TWEEN.FAST)
	task.spawn(function()
		local t0 = os.clock()
		local faded = false
		while self._titleItem == item and card.Visible do
			local left = math.max(bellAt - os.clock(), 0)
			self.titleBell.Text = "BELL IN " .. Format.clock(left)
			if not faded and os.clock() - t0 >= hold then
				faded = true
				Theme.fade(card, false, TweenInfo.new(fade))
			end
			task.wait(0.1)
		end
	end)
end

function Alerts:_titleHide(item: any)
	if self._titleItem ~= item then return end
	self._titleItem = nil
	self.titleCard.Visible = false
end

--[[
	The phone push. `o`: app (appFor), title, body, and `when`: a string
	("now") or a function of the queue item the card re-reads every 0.2 s
	("4 s left").
]]
function Alerts:_pushShow(item: any, o: any)
	local was = self._pushItem
	self._pushItem = item
	local a = o.app or APPS["THE MARKET"]
	self.pushTile.BackgroundColor3 = a.tile
	self.pushLetter.Text = a.letter
	self.pushLetter.TextColor3 = a.ink or C.INK
	self.pushApp.Text = string.upper(a.name)
	self.pushHead.Text = tostring(o.title or "")
	self.pushBody.Text = tostring(o.body or "")
	local when = o.when
	self.pushWhen.Text = if type(when) == "function" then when(item) else tostring(when or "now")
	local card = self.push
	if not (was and card.Visible) then
		-- in from 8 px above, unless it is replacing a push already up
		local home = card.Position
		Theme.fadeSet(card, false)
		card.Position = home - UDim2.fromOffset(0, 8)
		card.Visible = true
		TweenService:Create(card, Theme.TWEEN.FAST, { Position = home }):Play()
		Theme.fade(card, true, Theme.TWEEN.FAST)
	end
	if type(when) == "function" then
		task.spawn(function()
			while self._pushItem == item and card.Visible do
				self.pushWhen.Text = when(item)
				task.wait(0.2)
			end
		end)
	end
end

function Alerts:_pushHide(item: any)
	if self._pushItem ~= item then return end
	self._pushItem = nil
	local card = self.push
	Theme.fade(card, false, Theme.TWEEN.FAST)
	task.delay(Theme.TWEEN.FAST.Time + 0.02, function()
		if self._pushItem == nil then card.Visible = false end
	end)
	-- the slide-in tween may still be running toward its home; snap it
	if self.mob then self:_placeMobile(HudZones.get(self.gui)) end
end

-- "4 s left" / "in 5 s" off the showing queue item's end time
local function leftOf(item: any): number
	return math.max(math.ceil((item.endsAt or os.clock()) - os.clock()), 0)
end
local function leftText(item: any): string
	return ("%d s left"):format(leftOf(item))
end
local function inText(item: any): string
	return ("in %d s"):format(leftOf(item))
end

-- A push through the queue. `stale` is what it becomes in the phone.
function Alerts:_queuePush(key: string, hold: number, o: any, staleText: string?)
	return HudQueue.push({
		key = key, pri = HudQueue.PRI.EVENT, hold = hold,
		show = function(it) self:_pushShow(it, o) end,
		hide = function(it) self:_pushHide(it) end,
		stale = function()
			if staleText and staleText ~= "" then
				HudQueue.flavour({ from = (o.app or APPS["THE MARKET"]).name, text = staleText })
			end
		end,
	})
end

function Alerts:_mobileEvent(stage: string, payload: any, def: any, label: string)
	local id = tostring(payload.id or payload.event or label)
	-- a text from A is a text: OfficeComedy puts it in MESSAGES with a buzz
	if id == "FORTUNE_TEXT_FROM_A" then return end
	local source = payload.source
	local app = appFor(source)
	local key = "event:" .. id
	local landing = stage == "land" or stage == "hit" or stage == "fire" or stage == "start"

	-- the floor's jokes are flavour: into the phone, no pop-up
	if source == "THE FLOOR" then
		if landing then
			HudQueue.flavour({ from = "THE FLOOR", text = str(payload.text or payload.headline or (def and def.headline), label) })
		end
		return
	end

	if stage == "telegraph" or stage == "warn" or stage == "incoming" then
		local text = str(payload.text or payload.telegraph or (def and def.telegraph), "SOMETHING IS ABOUT TO HAPPEN")
		local secs = tonumber(payload.inSeconds) or tonumber(payload.duration) or TELEGRAPH_TIME
		self:_queuePush(key, math.max(secs, 1), { app = app, title = text, body = "Incoming: " .. label, when = inText }, nil)
	elseif landing then
		local head = str(payload.text or payload.headline or (def and def.headline), label)
		local blurb = str(payload.blurb or (def and def.blurb), "")
		self:_queuePush(key, HudQueue.seconds("EVENT", 4),
			{ app = app, title = head, body = if blurb ~= "" then blurb else label, when = leftText }, head)
	elseif stage == "toast" then
		self:toast(str(payload.text, ""), C.ACCENT, tonumber(payload.hold) or 3.6)
	elseif stage == "end" or stage == "over" or stage == "clear" then
		HudQueue.remove(key)
		self:toast(str(payload.text, kickerText(payload.source, label) .. " · OVER"), C.DIM, 2.0)
	end
end

function Alerts:_mobilePhase(p: any, phase: string, day: number, bank: number, quota: number)
	local P = Config.PHASE
	local firm = APPS["THE FIRM"]
	if phase == P.PREP then
		local hold = HudQueue.seconds("DAY", 3)
		local fade = tonumber((HudZones.cfg().TITLE or {}).FADE) or 0.45
		local bellAt = os.clock() + (tonumber(p.timeLeft) or tonumber(Config.PHASE_DURATION[P.PREP]) or 0)
		HudQueue.push({
			key = "day", pri = HudQueue.PRI.DAY, hold = hold + fade,
			show = function(it) self:_titleShow(it, day, quota, bellAt, hold, fade) end,
			hide = function(it) self:_titleHide(it) end,
			-- B's push from THE FIRM is her fallback for the day start
			stale = function()
				HudQueue.flavour({ from = "THE FIRM", text = ("%s. Quota %s."):format(Format.day(day), Format.money(quota)) })
			end,
		})
		return
	end
	local title, body
	if phase == P.SETTLEMENT then
		local passed = p.passed and true or false
		title = if passed
			then ("QUOTA MET. +%s"):format(Format.money(tonumber(p.surplus) or 0))
			else ("QUOTA MISSED. -%s"):format(Format.money(tonumber(p.shortfall) or 0))
		body = if passed then "The firm survives another day." else "The firm cannot cover its obligations."
	elseif phase == P.DEBRIEF then
		local profit = tonumber(p.dayProfit) or 0
		title = ("%s PROFIT %s"):format(Format.day(day), Format.pnl(profit))
		local best = p.best
		body = if type(best) == "table"
			then ("Best: %s  %s  %s"):format(
				best.who and Names.forUser(tostring(best.who)) or "?",
				tostring(best.asset or "?"), Format.pnl(tonumber(best.net) or 0))
			else "No trades closed today."
	else -- SHOP
		title = "THE SHOP IS OPEN"
		body = "Shop money and quota money are the same money. Bank " .. Format.money(bank) .. "."
	end
	self:_queuePush("firm", HudQueue.seconds("FIRM", 4), { app = firm, title = title, body = body, when = "now" }, title)
end

-- REAL DEVICE (2026-10-21): the opening bell as a push from THE FIRM (was the old pill toast)
function Alerts:_mobileOpen(final: boolean, quota: number)
	self:_queuePush("firm", HudQueue.seconds("FIRM", 3), {
		app = APPS["THE FIRM"],
		title = if final then "FINAL DAY" else "THE MARKET IS LIVE",
		body = if final then "Make the number and get out." else "Opening bell. Quota " .. Format.money(quota) .. ".",
		when = "now",
	}, nil)
end

function Alerts:setVisible(v: boolean)
	self.root.Visible = v
	-- MOBILE HUD (2026-10-14): the phone layer follows (it is only up on compact)
	if self.mob then self.mob.Visible = v and self._compact == true end
end

return Alerts
