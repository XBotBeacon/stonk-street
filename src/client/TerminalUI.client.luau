--!strict
--[[
	TerminalUI — draws the live market onto every CRT_Screen in the world.

	Performance rules this file exists to obey (see DESIGN.md):
	  1. POOL the candles. Frames are created once and only ever have Size and
	     Position written. Nothing is created or destroyed per tick.
	  2. Compute ONCE, render many. Candles are accumulated a single time from
	     the shared price stream, then every screen reads the same table.
	  3. SurfaceGui.MaxDistance does the culling for free - by far the biggest win.
	  4. PixelsPerStud matched to viewing distance, not lower "to save" — see
	     the PPS constant. Oversampling a world screen costs texture memory
	     for nothing; undersampling it looks broken.
	  5. Redraw at REDRAW_HZ, never per frame.
	  6. Flat BackgroundColor3 only. No gradients, strokes or transparency on candles.

	MaxDistance was doing the RENDER culling but not the SCRIPT culling, and
	those are different jobs. Measured in Studio on the live floor: of the four
	desk monitors, two sat inside MaxDistance with their GUI face pointing away
	from the camera (face·toCamera of -0.98 and -0.61) and were still getting a
	full 24-candle redraw eight times a second. A SurfaceGui is one-sided, so
	that work drew exactly nothing.

	So rule 7: a screen is only drawn if it could actually be seen —
	  * inside MaxDistance, and
	  * its GUI face points towards the camera, and
	  * it is not behind the camera plane,
	and screens past FAR_RANGE redraw at half cadence, because the one you are
	sitting at is the only one you can read. The near screen keeps the full
	REDRAW_HZ the design system asks for (§5).

	Rule 8: never write a property that is already correct. Hidden candle slots
	are only re-hidden if they were visible last draw, and the header strings
	are compared before assignment — every `.Text` write on a TextScaled label
	forces a text re-solve that fans out into several more property changes.

	── THESE SCREENS NOW USE THE THEME ────────────────────────────────
	They used to carry their own six-colour palette and the legacy `Font` enums,
	which was fine while the overlay terminal was near-black and Gotham. The
	overlay is navy, gold and Oswald/RobotoMono now, and four CRTs in a
	different palette read as a different game on the same floor. So the colours
	come from `Theme.C` and the faces from `Theme.FACE`, and there is no local
	palette left to drift.

	What did NOT change is the cost. Everything Theme contributes here is
	written ONCE, at build: colours, `FontFace`, and two static frames (a header
	band and a gold hairline under it) that give the screen the overlay's card
	language. The draw loop still writes nothing but Size, Position, Visible and
	a compared-first Text — and the distance/facing/cadence culling below is
	untouched. `Theme.text` and the rest of the kit are deliberately NOT used:
	they build UICorners, UIStrokes and size constraints that are invisible at
	86×58 pixels and are not worth the instances.

	This surface is 2.16 × 1.46 STUDS — 324 × 219 pixels at PPS 150. (It was
	described here as 86 × 58 for a long time, which is what PPS 40 would have
	given if PixelsPerStud had been switched on at all; it was not.) It gets
	the chart, the ticker and the price, and that is the whole budget — the OHLC strip, the metadata row and the
	indicator legend live on the overlay terminal, where they can be read.

	── WHERE THE DATA COMES FROM ──────────────────────────────────────
	UI/MarketStore. This file used to connect MarketTick and MarketInit itself
	and keep its own assets / candles / working / prices / ready / candleClock,
	which is what killed it: `ready` was set ONLY by MarketInit, and MarketInit
	is a one-shot fired from PlayerAdded that regularly lands before this script
	has connected. Lose that race and all four monitors are dead for the entire
	session. The comment above the old connection even said so, directly above
	the guard that assumed otherwise.

	Nothing in here decides when the market is readable any more. The store
	bootstraps from the continuous tick stream, owns the one candle clock the
	client has, and hands out stable tables — so the draw loop below indexes
	them exactly as it indexed its own, at the same cost, and the culling and
	write-avoidance passes documented above are untouched.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local UIFolder = script.Parent:WaitForChild("UI")
local Theme = require(UIFolder:WaitForChild("Theme"))
local MarketStore = require(UIFolder:WaitForChild("MarketStore"))

local REDRAW_HZ   = 8
local MAX_DISTANCE = 45
--[[
	150, not 40. PixelsPerStud was dead until now (SizingMode was FixedSize),
	so this screen has actually been drawing an 800x600 canvas — roughly
	370 px/stud. Switching to PixelsPerStud at 40 would have made it genuinely
	86x58 and visibly blocky at a desk, which is a nine-fold resolution drop
	dressed up as a bug fix.

	A player at a desk sits ~6 studs from the screen, where one stud is about
	135 screen pixels at a 1393x841 window. 150 px/stud is 1.1x oversampled —
	crisp — and still less than half the pixels the screen has been paying for.
]]
local PPS          = 150
--[[
	How many candles a desk monitor draws up close.

	NOT Config.CHART_VISIBLE_CANDLES. That is 100, for a 900-pixel-wide
	overlay chart; this surface is 86 pixels wide, where even 30 slots leaves a
	candle body 1.8px across with a sub-pixel gap either side — a grey smear,
	not a chart — and costs 25% more pooled frames and per-draw writes than the
	build that was profiled. Capped at 24, which is what was profiled, keeps
	the body at ~2.8px and keeps the cost exactly where the culling pass left
	it. The overlay is where you read a full chart.
]]
-- TODO(config): TERMINALUI_NEAR_CANDLES
local NEAR_CANDLES = math.min(Config.CHART_VISIBLE_CANDLES, 24)
local FAR_CANDLES  = 12
local FAR_RANGE    = 22
-- Beyond FAR_RANGE a screen redraws every Nth tick instead of every tick.
-- TODO(config): TERMINALUI_FAR_CADENCE
local FAR_CADENCE  = 2
-- How far past edge-on a face has to be before we call it visible. A screen
-- seen at a true grazing angle is a hairline and not worth a redraw.
-- TODO(config): TERMINALUI_FACE_EPSILON
local FACE_EPSILON = 0.05
-- Studs behind the camera plane still treated as "could be on screen", so a
-- screen at the edge of view does not pop a stale chart as you turn.
-- TODO(config): TERMINALUI_BEHIND_TOLERANCE
local BEHIND_TOLERANCE = 3

-- One palette for the whole game, and this is where these four screens join it.
local C = Theme.C

--[[
	The market, in one place. These are the store's own tables and they are the
	same objects for the life of the session, so hoisting them here is free and
	the draw loop pays exactly one table index per read — which is what it paid
	when the tables were local to this file.

	`ink` is the asset colour lifted to a readable luminance (Config's per-asset
	colours were chosen for props in the WORLD, and OIL's (70,70,76) is
	invisible as type on a dark screen), and `format` is the per-asset decimal
	precision from its tickSize, so DOGZ reads 0.4207 and BRIK reads 783.90.
	Both used to be computed again in this file; both are pure functions of
	Config and now live with the rest of the per-asset truth.
]]
local candles = MarketStore.candles
local working = MarketStore.working
local ASSETS = MarketStore.assets
local INK = MarketStore.ink
local PRICE_FMT = MarketStore.format

-- ── screens ────────────────────────────────────────────────────────
type Screen = {
	part: BasePart,
	gui: SurfaceGui,
	bodies: { Frame },
	wicks: { Frame },
	title: TextLabel,
	price: TextLabel,
	change: TextLabel,
	assetIndex: number,
	-- world-space normal of the face the SurfaceGui is on. The furnishings do
	-- not move, so this is computed once and reused for the facing test.
	normal: Vector3,
	-- how many candle slots were visible last draw, so we only ever re-hide
	-- the ones that actually need it
	shownCount: number,
	-- last strings written to the header, to skip no-op TextScaled re-solves
	titleText: string,
	priceText: string,
	changeText: string,
	-- tick counter, for the half-cadence far tier
	phase: number,
}
local screens: { Screen } = {}

local FACES = {
	Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Top,
	Enum.NormalId.Bottom, Enum.NormalId.Left, Enum.NormalId.Right,
}

-- The imported MeshParts carry a baked rotation, so "Front" is not reliably the
-- visible face. Pick the face pointing away from the monitor body.
local function screenFace(part: BasePart): Enum.NormalId
	local model = part:FindFirstAncestorOfClass("Model")
	local centre = model and model:GetPivot().Position or part.Position
	local away = part.Position - centre
	if away.Magnitude < 0.05 then away = Vector3.new(0, 0, -1) end
	away = Vector3.new(away.X, 0, away.Z)
	if away.Magnitude < 0.05 then return Enum.NormalId.Front end
	away = away.Unit

	local best, bestDot = Enum.NormalId.Front, -math.huge
	for _, f in ipairs(FACES) do
		local n = part.CFrame:VectorToWorldSpace(Vector3.FromNormalId(f))
		if math.abs(n.Y) < 0.75 then -- must be a roughly vertical face
			local d = n:Dot(away)
			if d > bestDot then bestDot, best = d, f end
		end
	end
	return best
end

local function newFrame(parent: Instance, color: Color3): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.Parent = parent
	return f
end

local function buildScreen(part: BasePart, assetIndex: number): Screen
	local old = part:FindFirstChild("TerminalGui")
	if old then old:Destroy() end

	local gui = Instance.new("SurfaceGui")
	gui.Name = "TerminalGui"
	gui.Face = screenFace(part)
	-- See WallDisplays.makeGui for the full account. Short version: a
	-- SurfaceGui defaults to FixedSize/800x600 and ignores PixelsPerStud
	-- entirely, so this screen has been rendering a 800x600 canvas stretched
	-- onto a 2.16 x 1.46 face (1.11x squash) and at nine times the pixel count
	-- the header below claims.
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PPS
	gui.MaxDistance = MAX_DISTANCE
	gui.LightInfluence = 0
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ResetOnSpawn = false
	gui.Parent = part

	local root = newFrame(gui, C.BG)
	root.Size = UDim2.fromScale(1, 1)

	-- The header band and the gold hairline under it are the only two frames
	-- added for looks, and they are the two that make this read as the same
	-- product as the overlay: a card on a navy ground, with gold drawing the
	-- structure (DESIGN_SYSTEM §2). Static — never touched again after build.
	local band = newFrame(root, C.PANEL)
	band.Size = UDim2.fromScale(1, 0.26)
	band.Position = UDim2.fromScale(0, 0)
	band.ZIndex = 0

	local rule = newFrame(root, C.GOLD_DEEP)
	rule.Size = UDim2.new(1, 0, 0, 1)
	rule.Position = UDim2.fromScale(0, 0.26)
	rule.ZIndex = 1

	--[[
		Three labels, built by hand rather than through Theme.text.

		TEXTWRAPPED BEFORE TEXTSCALED, always — the other order silently clears
		TextScaled and renders the label at its raw TextSize, which on this
		surface would be an unreadable smudge. Same trap, same rule as the kit.

		`FontFace` and never `.Font`: assigning `.Font` throws the FontFace
		away and drops the label back to the legacy face, which is exactly how
		these four screens would end up looking like a different game again.
	]]
	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Size = UDim2.fromScale(0.5, 0.13)
	title.Position = UDim2.fromScale(0.03, 0.02)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.FontFace = Theme.FACE.BOLD
	title.TextColor3 = C.INK
	title.Text = "—"
	title.TextWrapped = false
	title.TextScaled = true
	title.ZIndex = 2
	title.Parent = root

	local price = Instance.new("TextLabel")
	price.BackgroundTransparency = 1
	price.Size = UDim2.fromScale(0.44, 0.13)
	price.Position = UDim2.fromScale(0.53, 0.02)
	price.TextXAlignment = Enum.TextXAlignment.Right
	price.FontFace = Theme.FACE.NUM
	price.TextColor3 = C.INK
	price.Text = "—"
	price.TextWrapped = false
	price.TextScaled = true
	price.ZIndex = 2
	price.Parent = root

	local change = Instance.new("TextLabel")
	change.BackgroundTransparency = 1
	change.Size = UDim2.fromScale(0.44, 0.10)
	change.Position = UDim2.fromScale(0.53, 0.155)
	change.TextXAlignment = Enum.TextXAlignment.Right
	change.FontFace = Theme.FACE.NUM
	change.TextColor3 = C.FLAT
	change.Text = ""
	change.TextWrapped = false
	change.TextScaled = true
	change.ZIndex = 2
	change.Parent = root

	-- chart plot area
	local plot = newFrame(root, C.BG)
	plot.BackgroundTransparency = 1
	plot.Size = UDim2.fromScale(0.94, 0.68)
	plot.Position = UDim2.fromScale(0.03, 0.30)

	for i = 0, 3 do
		local g = newFrame(plot, C.LINE)
		g.Size = UDim2.new(1, 0, 0, 1)
		g.Position = UDim2.fromScale(0, i / 3)
		g.ZIndex = 1
	end

	local bodies, wicks = {}, {}
	for i = 1, NEAR_CANDLES do
		local w = newFrame(plot, C.UP)
		w.ZIndex = 2
		w.Visible = false
		wicks[i] = w
		local b = newFrame(plot, C.UP)
		b.ZIndex = 3
		b.Visible = false
		bodies[i] = b
	end

	return {
		part = part, gui = gui, bodies = bodies, wicks = wicks,
		title = title, price = price, change = change, assetIndex = assetIndex,
		normal = part.CFrame:VectorToWorldSpace(Vector3.FromNormalId(gui.Face)),
		shownCount = 0,
		titleText = "", priceText = "", changeText = "",
		phase = assetIndex, -- stagger the far tier so screens do not all redraw together
	}
end

local function collectScreens()
	screens = {}
	local n = 0
	for _, d in ipairs(Workspace:GetDescendants()) do
		if d:IsA("BasePart") and d.Name == "CRT_Screen" and not d:GetAttribute("BS_SecondMonitor") then
			n += 1
			-- give each station a different asset so the floor looks alive
			local idx = ((n - 1) % #Config.ASSETS) + 1
			table.insert(screens, buildScreen(d, idx))
		end
	end
	-- OCT6 DESK SHOP: a bought SECOND_MONITOR (Services/DeskPerks) charts the
	-- asset after the one on the desk screen nearest to it. Counted apart, so
	-- the four desk screens keep the assets they always had.
	local primaries = #screens
	for _, d in ipairs(Workspace:GetDescendants()) do
		if d:IsA("BasePart") and d.Name == "CRT_Screen" and d:GetAttribute("BS_SecondMonitor") then
			local near, nearD = nil, math.huge
			for k = 1, primaries do
				local dd = (screens[k].part.Position - d.Position).Magnitude
				if dd < nearD then near, nearD = screens[k], dd end
			end
			local idx = if near then (near.assetIndex % #Config.ASSETS) + 1 else 1
			table.insert(screens, buildScreen(d, idx))
			n += 1
		end
	end
	return n
end

-- A client script starts before Workspace has finished replicating — scanning
-- at load found zero screens. Wait for the map itself, then scan, and pick up
-- any screens that stream in afterwards.
task.spawn(function()
	local map = Workspace:WaitForChild("BrokeStreet_Map", 30)
	if not map then
		warn("[TerminalUI] BrokeStreet_Map never arrived")
		return
	end
	map:WaitForChild("Furnishings", 30)
	task.wait(0.25)
	print(("[TerminalUI] map ready, found %d screens"):format(collectScreens()))

	local pending = false
	map.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") and d.Name == "CRT_Screen" and not pending then
			pending = true
			task.delay(0.5, function()
				pending = false
				collectScreens()
			end)
		end
	end)
	-- OCT6 DESK SHOP: second monitors go at run end; stop drawing on them
	map.DescendantRemoving:Connect(function(d)
		if d:IsA("BasePart") and d.Name == "CRT_Screen" and not pending then
			pending = true
			task.delay(0.5, function()
				pending = false
				collectScreens()
			end)
		end
	end)
end)

-- ── render ─────────────────────────────────────────────────────────
--[[
	The window is addressed by index arithmetic rather than by copying the
	candles into a `shown` table. The old copy allocated a fresh table plus up
	to 25 table.inserts on every screen on every redraw — 32 throwaway tables a
	second with four screens at 8 Hz, all of it garbage for the collector.

	It also fixes a real bug in the old windowing: it took `count` history
	candles AND appended the live working candle, giving 25 entries, then only
	ever drew `#s.bodies` = 24 of them. The live candle — the only one that is
	actually moving — was the one that fell off the end and was never drawn at
	full detail, while still being counted in the hi/lo scale.
]]
local function drawScreen(s: Screen, count: number)
	local i = s.assetIndex
	local list = candles[i]
	if not list then return end

	local a = ASSETS[i]
	local w = working[i]
	local extra = w and 1 or 0
	local n = #list

	-- reserve the last slot for the live candle so it is never the one dropped
	local listCount = math.clamp(count - extra, 0, n)
	local start = n - listCount + 1
	local total = listCount + extra
	if total > #s.bodies then
		listCount -= (total - #s.bodies)
		start = n - listCount + 1
		total = listCount + extra
	end
	if total < 2 then return end

	-- (2026-10-04) a shady ticker's missing bar (`gap`) keeps its slot but is
	-- neither drawn nor counted in the scale; the live bar always draws
	local hi, lo = -math.huge, math.huge
	for k = 1, total do
		local c = (k <= listCount) and list[start + k - 1] or w
		if c and not (c.gap == true and k < total) then
			if c.h > hi then hi = c.h end
			if c.l < lo then lo = c.l end
		end
	end
	local span = math.max(hi - lo, 1e-4)
	local pad = span * 0.08
	hi += pad; lo -= pad; span = hi - lo

	local slot = 1 / total
	local bw = slot * 0.62

	for k = 1, total do
		local c = (k <= listCount) and list[start + k - 1] or w
		if c and c.gap == true and k < total then
			s.bodies[k].Visible = false
			s.wicks[k].Visible = false
		elseif c then
			local body, wick = s.bodies[k], s.wicks[k]
			local col = (c.c >= c.o) and C.UP or C.DOWN
			local x = (k - 1) * slot

			local topV  = math.max(c.o, c.c)
			local botV  = math.min(c.o, c.c)
			local yTop  = (hi - topV) / span
			local yBot  = (hi - botV) / span
			local h = math.max(yBot - yTop, 0.004)

			body.BackgroundColor3 = col
			body.Position = UDim2.fromScale(x + (slot - bw) / 2, yTop)
			body.Size = UDim2.fromScale(bw, h)
			body.Visible = true

			local wTop = (hi - c.h) / span
			local wBot = (hi - c.l) / span
			wick.BackgroundColor3 = col
			wick.Position = UDim2.fromScale(x + slot / 2 - 0.0035, wTop)
			wick.Size = UDim2.new(0, 1, wBot - wTop, 0)
			wick.Visible = true
		end
	end

	-- Only re-hide slots that were actually visible last time. Switching
	-- between the near (24) and far (12) detail tiers used to write
	-- Visible = false to twelve already-hidden frames on every single redraw.
	for k = total + 1, s.shownCount do
		s.bodies[k].Visible = false
		s.wicks[k].Visible = false
	end
	s.shownCount = total

	local first = (listCount > 0) and list[start] or w
	local last = w or list[n]
	if not first or not last then return end
	local pct = (last.c - first.o) / math.max(first.o, 1e-6) * 100

	-- Compare before writing: a `.Text` assignment on a TextScaled label
	-- re-solves the glyph layout and fans out into several property changes,
	-- and the asset id never changes at all after the first draw.
	local id = a and a.id or "—"
	if s.titleText ~= id then
		s.titleText = id
		s.title.Text = id
		-- lifted off the asset's world colour, not used raw: OIL's prop grey
		-- measured as invisible against the navy ground
		if INK[i] then s.title.TextColor3 = INK[i] end
	end

	local priceStr = string.format(PRICE_FMT[i] or "%.2f", last.c)
	if s.priceText ~= priceStr then
		s.priceText = priceStr
		s.price.Text = priceStr
	end

	local changeStr = string.format("%s%.2f%%", pct >= 0 and "+" or "", pct)
	if s.changeText ~= changeStr then
		s.changeText = changeStr
		s.change.Text = changeStr
		s.change.TextColor3 = pct >= 0 and C.UP or C.DOWN
	end
end

local accum = 0
local tickIndex = 0
local REDRAW_DT = 1 / REDRAW_HZ
RunService.Heartbeat:Connect(function(dt)
	-- The store owns the candle clock now — one clock for the whole client
	-- instead of one here and one in TradingTerminal closing the same bars at
	-- two different moments. All that is left here is the draw cadence.
	if not MarketStore.isReady() then return end

	accum += dt
	if accum < REDRAW_DT then return end
	accum = 0
	tickIndex += 1

	local cam = Workspace.CurrentCamera
	if not cam then return end
	local camCF = cam.CFrame
	local camPos = camCF.Position
	local camLook = camCF.LookVector

	for _, s in ipairs(screens) do
		if s.part.Parent then
			local toScreen = s.part.Position - camPos
			local d = toScreen.Magnitude
			if d <= MAX_DISTANCE and d > 1e-3 then
				local unit = toScreen / d
				-- A SurfaceGui draws on one face only. If that face points away
				-- from the camera there is literally nothing on screen to update,
				-- and the old code was still paying full price for two of the
				-- four desk monitors at a normal standing position.
				local facing = s.normal:Dot(unit) < -FACE_EPSILON
				-- ...and nothing behind the camera plane is on screen either.
				-- The tolerance keeps a screen at the very edge of view from
				-- popping a stale chart as you turn.
				local inFront = camLook:Dot(toScreen) > -BEHIND_TOLERANCE

				if facing and inFront then
					local near = d <= FAR_RANGE
					-- The screen you are sitting at keeps the full REDRAW_HZ the
					-- design system asks for (§5). A monitor across the room is
					-- a texture two centimetres wide; half cadence is invisible.
					if near or (tickIndex + s.phase) % FAR_CADENCE == 0 then
						drawScreen(s, near and NEAR_CANDLES or FAR_CANDLES)
					end
				end
			end
		end
	end
end)
