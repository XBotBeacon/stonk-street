--!strict
--[[
	Tutorial — the first minute, once, on the REAL trading screen.

	The owner's brief, 2026-10-01: it pops up immediately, it is quick, it has
	a super simple guided trade and a skip, it explains the core mechanics, it
	ends on a funny moment that fades to black into the real menu, and it
	never appears again.

	Her note on the first cut (a look-alike terminal drawn from scratch): "it
	looks super AI … just reuse the screen we have for trading". So this is
	UI/Terminal itself — a second, private instance (`Terminal.new(gui,
	{ demo = true })`) fed a fake market by this file, with a coach card and a
	gold ring laid over it that point at the real controls. You press the real
	LONG, the real row appears, you press the real close, and the real TRADE
	CLOSED splash goes up. Nothing touches the server: the trade, the bank and
	the prices are all local and all fake.

	  1. THE BANK      the header's BANK: one bank for the whole desk
	  2. THE QUOTA     the header's QUOTA: the number by the bell
	  3. LEVERAGE      the x10 chip: a 1% move is 10% of the stake
	  4. LONG          the only thing that does anything; SHORT is explained
	  5. THE ROW       the open position, live, while it climbs
	  6. CLOSE         the row's close button; the real splash
	  6b. LIQUIDATION  (S5, 2026-10-05, LAUNCH_AUDIT P1-11) the same chart at
	                   x50: the ring on the REAL order preview's LIQ. price
	                   (shared/OrderMath), the lesson opens it, the chart goes
	                   the other way, the desk takes it at exactly that price
	                   for the whole stake, the real LIQUIDATED splash
	  7. HEAT          the shady stuff pays and makes noise; the lift goes ding
	  8. the joke      the firm's cut, a fee for the fee, WELCOME TO THE FIRM.,
	                   black, the menu

	While it runs, LocalPlayer attribute BS_Tutorial is true; MenuController
	hides the menu on it, so the terminal sits over the office the way it does
	at a desk. The dev panel's PLAY THE TUTORIAL runs this same function.

	Scale, not offset (the owner's rule): the coach card, the ring and the
	black are all placed in Scale, the ring from the target's absolute box
	divided by the screen's. Offsets only for strokes and corner radii.

	2026-10-11: the coach card is the menu's v8 look (a navy glass slab,
	SKIP TUTORIAL a quiet key, the step's key white or green, "1 / 7"), its
	size and side come from UI/TutorialCoach (pure, Dev/Tests/Tutorial), and
	step 5 (NOW TAKE IT) can no longer strand a phone player: the lesson
	opens the phone's POSITIONS view itself, the card never covers the CLOSE
	it rings, the card has its own CLOSE IT, and the step ends however the
	trade ended.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
-- FLAKES (2026-10-22): snapped by the Studio probe while Studio is hidden (shared/TweenSnap)
local TweenSnap = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TweenSnap"))

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Format = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Format"))
local OrderMath = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("OrderMath"))   -- S5
local Theme = require(script.Parent:WaitForChild("Theme"))
local Terminal = require(script.Parent:WaitForChild("Terminal"))
local Film = require(script.Parent:WaitForChild("TutorialFilm"))
-- 2026-10-11: the card's placement / copy / step-5 test, pure (Dev/Tests/Tutorial)
local Coach = require(script.Parent:WaitForChild("TutorialCoach"))
local Screen = require(script.Parent:WaitForChild("Screen"))

local C = Theme.C
local V8 = Theme.V8
local WHITE = Color3.new(1, 1, 1)
-- the menu's v8 faces (Payday / ShopKit use the same three)
local HEAVY: Font = Theme.FACE.TONE_X
local BOLD: Font = Theme.FACE.TONE_B
local BODY: Font = Theme.FACE.TONE_M

local DISPLAY = (function(): Font
	local ok, f = pcall(Font.new, "rbxasset://fonts/families/LuckiestGuy.json", Enum.FontWeight.Regular)
	return if ok and f then f else Font.fromEnum(Enum.Font.LuckiestGuy)
end)()

-- the one fake trade
local STAKE = 10_000
local LEVERAGE = 10
local TICK = 0.1            -- seconds between fake price updates
local ROLL = 0.6            -- seconds per fake candle (the real ones are 3 s; nobody waits 3 s here)
local HISTORY = 80          -- candles on the chart when it opens
local FEE = 4               -- the fee for the fee
-- S5: the liquidation beat. x50 at $10,000 is $500K notional, inside the
-- first margin tier (x100 to $500K), so the real chip is live for it.
local LIQ_LEVERAGE = 50
local LIQ_DRIFT = -0.0005   -- per TICK: about -0.5%/s, so the ~1.9% to the line takes ~4 s
local LIQ_TIMEOUT = 10      -- seconds; if the fake price never gets there, it is taken anyway
-- 2026-10-11: step 5 never waits forever. CLOSE IT on the card is the
-- way out for a thumb that cannot hit the row; this is the floor under it
local CLOSE_TIMEOUT = 30

local Tutorial = {}

local function indexOf(list: { any }, v: any): number
	for i, x in ipairs(list) do
		if x == v then return i end
	end
	return 1
end

-- S5: "TAP" on a phone, "PRESS" everywhere else (LAUNCH_AUDIT P1-11)
local function onTouch(): boolean
	-- 2026-10-11 (night verify): honour a probe's BS_ForceInput like every
	-- other HUD module (InputHints); a forced-touch phone render said "Click"
	local forced = Players.LocalPlayer and Players.LocalPlayer:GetAttribute("BS_ForceInput")
	if forced == "touch" then return true end
	if forced == "keyboard" or forced == "gamepad" then return false end
	local UIS = game:GetService("UserInputService")
	local ok, pref = pcall(function() return (UIS :: any).PreferredInput end)
	if ok and pref ~= nil then
		local okT, touch = pcall(function() return (Enum :: any).PreferredInput.Touch end)
		if okT then return pref == touch end
	end
	return UIS.TouchEnabled and not UIS.KeyboardEnabled
end

local function cap(t: TextLabel | TextButton, maxPx: number)
	local k = Instance.new("UITextSizeConstraint")
	k.MaxTextSize = maxPx
	k.MinTextSize = 14
	k.Parent = t
end

local function label(parent: Instance, name: string, face: Font, colour: Color3, maxPx: number,
	pos: UDim2, size: UDim2, align: Enum.TextXAlignment?): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.Position = pos
	t.Size = size
	t.FontFace = face
	t.TextColor3 = colour
	t.Text = ""
	t.TextXAlignment = align or Enum.TextXAlignment.Left
	t.TextYAlignment = Enum.TextYAlignment.Center
	t.TextWrapped = true   -- BEFORE TextScaled, always
	t.TextScaled = true
	cap(t, maxPx)
	t.Parent = parent
	return t
end

--[[
	Runs the tutorial and returns when it is over (finished or skipped), with
	the black faded back off and everything it made destroyed. Yields.
	Returns true if they pressed SKIP.
]]
function Tutorial.run(playerGui: PlayerGui): boolean
	local player = Players.LocalPlayer
	local alive = true
	local skipped = false
	local conns: { RBXScriptConnection } = {}
	player:SetAttribute("BS_Tutorial", true)
	pcall(function() require(script.Parent.Telemetry).step("tutorial_start") end) -- S3

	-- ── the real terminal, on its own gui ──
	local gui = Theme.screenGui("BS_TutorialTerminal", 200)
	gui.Enabled = false   -- the film dives into it; until then it is not there
	gui.Parent = playerGui
	-- the room behind it, nearly gone (the owner, 2026-10-01: "a really
	-- faded background and we do not see any other UI"). The terminal's own
	-- scrim is a light 0.34 so a desk player still sees the floor; here the
	-- floor is the last thing that matters. First child, so it sits under it.
	local backdrop = Instance.new("Frame")
	backdrop.Name = "Backdrop"
	backdrop.BackgroundColor3 = C.BG
	backdrop.BackgroundTransparency = 0.12
	backdrop.BorderSizePixel = 0
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.ZIndex = 0
	backdrop.Parent = gui
	Screen.fullBleed(backdrop) -- REAL DEVICE (2026-10-21): past every screen edge
	local term = Terminal.new(gui, { demo = true })

	-- the coach goes over it, in a gui of its own, so nothing in the terminal
	-- (whose hit buttons run at a high ZIndex) can ever sit on top of it
	local coachGui = Theme.screenGui("BS_TutorialCoach", 201)
	coachGui.Parent = playerGui

	-- ── nothing else on screen ──
	-- Every other ScreenGui goes off for the length of it (the HUD, the
	-- ticker, the dev button, the menu, the stunt banners) and is put back as
	-- it was. Re-checked every frame, because their owners switch them on
	-- and off on their own clocks. The loading screen (DisplayOrder 10000) is
	-- left alone: on a first run it is what fades INTO this. Roblox's own
	-- chat / player list / backpack go too, and come back as they were.
	local OURS = { BS_TutorialTerminal = true, BS_TutorialCoach = true }
	local hidden: { ScreenGui } = {}
	local function hideOthers()
		for _, g in ipairs(playerGui:GetChildren()) do
			if g:IsA("ScreenGui") and g.Enabled and not OURS[g.Name] and g.DisplayOrder < 1000 then
				g.Enabled = false
				if not table.find(hidden, g) then table.insert(hidden, g) end
			end
		end
	end
	hideOthers()
	local StarterGui = game:GetService("StarterGui")
	local coreWas: { [Enum.CoreGuiType]: boolean } = {}
	for _, ty in ipairs(Enum.CoreGuiType:GetEnumItems()) do
		if ty ~= Enum.CoreGuiType.All then
			local ok, on = pcall(function() return StarterGui:GetCoreGuiEnabled(ty) end)
			if ok then coreWas[ty] = on end
		end
	end
	pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false) end)
	table.insert(conns, RunService.Heartbeat:Connect(hideOthers))

	-- ── the fake world, in exactly the shapes MarketStore hands the desk ──
	local N = #Config.ASSETS
	local BTC = 1
	for i, a in ipairs(Config.ASSETS) do
		if a.id == "BTC" then BTC = i end
	end
	local rng = Random.new(20261001)
	local prices, opens, candles, working = {}, {}, {}, {}
	local drift = {} :: { number }   -- per TICK, as a fraction
	local calm = {} :: { number }    -- noise multiplier: the traded asset is steadied so the lesson cannot lose
	for i, a in ipairs(Config.ASSETS) do
		local vol = math.clamp((tonumber(a.volatility) or 0.002) * 0.9, 0.0006, 0.004)
		local p = tonumber(a.startPrice) or 100
		local list = {}
		for _ = 1, HISTORY do
			local o = p
			local c = o * (1 + rng:NextNumber(-vol, vol) * 1.4)
			local h = math.max(o, c) * (1 + rng:NextNumber(0, vol * 0.6))
			local l = math.min(o, c) * (1 - rng:NextNumber(0, vol * 0.6))
			table.insert(list, { o = o, h = h, l = l, c = c })
			p = c
		end
		candles[i] = list
		opens[i] = list[1].o
		prices[i] = p
		working[i] = { o = p, h = p, l = p, c = p }
		drift[i] = 0
		calm[i] = 1
	end
	local state = {
		phase = Config.PHASE.TRADING,
		day = 1,
		timeLeft = 292,   -- a 300 s day, just started
		quota = Config.getQuota(1, 1),
		bank = Config.STARTING_BANK,
		openProfit = 0,
		positions = {} :: { any },
		tradingLocked = false,
		lastAsset = "BTC",   -- ours, not the terminal's: which asset the lesson sold
	}
	local view = { state = state, prices = prices, opens = opens, candles = candles, working = working, lastTrade = 0 }

	-- the controls start where the lesson wants them: BTC, $10,000, x10
	term.selected = BTC
	term.stakeIdx = indexOf(Config.STAKE_STEPS, STAKE)
	term.levIdx = indexOf(Config.LEVERAGE_LADDER, LEVERAGE)

	local slotOf: { [string]: number } = {}
	for i, a in ipairs(Config.ASSETS) do slotOf[a.id] = i end
	local function pnlOf(p: any): number
		local now = prices[slotOf[p.asset] or BTC]
		return math.floor(p.margin * p.leverage * (now / p.entry - 1) * p.side + 0.5)
	end

	-- the market runs on its own clock; the captions do not wait on it
	local acc, rollAcc = 0, 0
	table.insert(conns, RunService.Heartbeat:Connect(function(dt)
		state.timeLeft = math.max(state.timeLeft - dt, 0)
		acc += dt
		rollAcc += dt
		if acc >= TICK then
			acc = 0
			for i, a in ipairs(Config.ASSETS) do
				local vol = math.clamp((tonumber(a.volatility) or 0.002) * 0.35, 0.0002, 0.0016)
				local v = prices[i] * (1 + drift[i] + rng:NextNumber(-vol, vol) * calm[i])
				prices[i] = v
				local w = working[i]
				w.c = v
				if v > w.h then w.h = v end
				if v < w.l then w.l = v end
			end
			local open = 0
			for _, p in ipairs(state.positions) do
				p.pnl = pnlOf(p)
				open += p.pnl
			end
			state.openProfit = open
		end
		if rollAcc >= ROLL then
			rollAcc = 0
			for i = 1, N do
				local list = candles[i]
				table.insert(list, working[i])
				if #list > (tonumber(Config.CHART_VISIBLE_CANDLES) or 100) then table.remove(list, 1) end
				local p = prices[i]
				working[i] = { o = p, h = p, l = p, c = p }
			end
		end
		term:render(view)
	end))

	--[[
		2026-10-11: THE PHONE BUG. On a compact or narrow terminal (every
		landscape phone) the positions panel is a VIEW behind the POSITIONS
		tab, off by default. Step 5 ringed the row's CLOSE while the panel
		was hidden, so the ring sat over the chart and the tap went nowhere
		(the owner's friend: "the button on his phone for day five doesn't
		work"). The lesson now opens the panel itself while it points into
		it, and shuts it again for the splash, which is drawn on the chart.
		WIDE docks the panel under the chart; nothing to do there.
	]]
	local function showPositions(on: boolean)
		if term.mode == "wide" or term.posView == on then return end
		term.posView = on
		local ok, err = pcall(function() term:_relayout() end)
		if not ok then warn("[Tutorial] positions view: " .. tostring(err)) end
		term._lastDraw = 0
	end

	-- ── the real buttons, reporting to the lesson ──
	local wantOrder, wantClose = false, false
	local doomed = false   -- S5: the x50 is open and cannot be saved
	local ordered, closed = false, false
	local function closePosition()
		local p = state.positions[1]
		if not p then return end
		showPositions(false)   -- the TRADE CLOSED splash is on the chart
		local net = pnlOf(p)
		state.lastAsset = p.asset
		state.positions = {}
		state.openProfit = 0
		state.bank += net
		view.lastTrade = net
		-- the lesson moves on whatever the splash does: an error inside it
		-- once left the trade closed and the tutorial waiting on NOW TAKE IT
		closed = true
		local ok, err = pcall(function() term:splashResult(net, net / p.margin * 100, false, { asset = p.asset }) end)
		if not ok then warn("[Tutorial] splash: " .. tostring(err)) end
	end
	term:setCallbacks({
		onOrder = function(assetId: string, side: number, margin: number, leverage: number)
			if not wantOrder then
				term:setMessage("ONE THING AT A TIME", true)
				return
			end
			if side ~= 1 then
				term:setMessage("IT IS GOING UP. LONG.", true)
				return
			end
			local i = slotOf[assetId] or BTC
			table.insert(state.positions, {
				id = 1, asset = assetId, side = 1, margin = margin, leverage = leverage,
				entry = prices[i], pnl = 0,
			})
			-- whatever they picked, it goes their way: +0.35%/s, so +12% of the
			-- stake at x10 in about three and a half seconds, and steady
			drift[i] = 0.00035
			calm[i] = 0.25
			term:setMessage(("OPEN %s LONG x%d"):format(assetId, leverage), false)
			ordered = true
		end,
		onClose = function(_id: number)
			if wantClose then closePosition() end
			if doomed then term:setMessage("TOO LATE. THAT IS THE LESSON.", true) end   -- S5
		end,
		onCloseAll = function()
			if wantClose then closePosition() end
			if doomed then term:setMessage("TOO LATE. THAT IS THE LESSON.", true) end   -- S5
		end,
		onDismiss = function() end,
	})

	--[[
		── the coach: a card, a ring, two keys ──

		2026-10-11, the owner: "All the tutorial buttons look kind of weird.
		Maybe make them look better." They were a black box with a gold
		outline, Oswald caps and two small outlined pills (on a phone, SKIP
		and NEXT crammed together over the terminal header). Now it is the
		menu's v8 look (Theme V8; Payday's foot is the model): a navy glass
		slab, a quiet "YOUR FIRST DAY" kicker with a subtle "1 / 7", a white
		heavy title, readable body copy, and a key row: SKIP TUTORIAL a quiet
		navy key on the left, the step's key on the right (NEXT a white
		active key, an action like CLOSE IT or OPEN x50 a green one). No
		gold on the card; the ring keeps the one gold accent.

		Sized and placed in Scale every frame from TutorialCoach (real px in,
		fractions out): on a phone the card is big enough to read at 11 px
		and the keys are a thumb (44) tall, and the card never sits on the
		thing it points at, because a card's keys would swallow that tap.
	]]
	local card = Instance.new("Frame")
	card.Name = "Coach"
	card.BackgroundTransparency = 1
	card.BorderSizePixel = 0
	card.Size = UDim2.fromScale(0.3, 0.25)
	card.Position = UDim2.fromScale(0.35, 0.3)
	card.Parent = coachGui
	local cardFace = Theme.slab(card, "panel", 16, 3)
	-- a touch more solid than the menu's glass: it floats over a busy chart
	cardFace.BackgroundTransparency = 0.04

	-- a scaled label in a v8 face; min / max are set by layoutCard
	local function text(parent: Instance, name: string, face: Font, colour: Color3, align: Enum.TextXAlignment?): TextLabel
		local t = Instance.new("TextLabel")
		t.Name = name
		t.BackgroundTransparency = 1
		t.BorderSizePixel = 0
		t.FontFace = face
		t.TextColor3 = colour
		t.Text = ""
		t.RichText = false
		t.TextXAlignment = align or Enum.TextXAlignment.Left
		t.TextYAlignment = Enum.TextYAlignment.Center
		t.TextWrapped = true   -- BEFORE TextScaled, always (Theme's trap note)
		t.TextScaled = true
		local k = Instance.new("UITextSizeConstraint")
		k.Parent = t
		t.Parent = parent
		return t
	end
	-- a label's drop shadow is a clone with its own constraint: keep it in step
	local twins: { [TextLabel]: TextLabel } = {}
	local function sizeText(t: TextLabel, minPx: number, maxPx: number)
		for _, x in ipairs({ t, twins[t] }) do
			local k = x:FindFirstChildOfClass("UITextSizeConstraint")
			if k then
				k.MaxTextSize = math.max(maxPx, minPx)
				k.MinTextSize = minPx
			end
		end
	end

	local kicker = text(cardFace, "Kicker", BOLD, V8.MUTE)
	local step = text(cardFace, "Step", BOLD, V8.MUTE, Enum.TextXAlignment.Right)
	local head = text(cardFace, "Head", HEAVY, WHITE)
	head.TextYAlignment = Enum.TextYAlignment.Bottom
	head.ZIndex = 3
	local headDrop = Theme.textDrop(head, 2, Color3.new(0, 0, 0), 0.72)
	headDrop.ZIndex = 2
	twins[head] = headDrop
	local body = text(cardFace, "Body", BODY, V8.SOFT)
	body.TextYAlignment = Enum.TextYAlignment.Top

	-- a v8 key: a slab with its label inside the face (no gradient on the label)
	local function inkFor(fill: string): Color3
		if fill == "active" then return V8.activeInk() end
		if fill == "navy" then return V8.SOFT end
		return WHITE
	end
	local function key(name: string, fill: string, str: string): (TextButton, Frame, TextLabel)
		local b = Instance.new("TextButton")
		b.Name = name
		b.Text = ""
		b.AutoButtonColor = false
		b.BorderSizePixel = 0
		b.BackgroundTransparency = 1
		b.Parent = cardFace
		local f = Theme.slab(b, fill, 12)
		Theme.slabPress(b, f)
		local l = text(f, "Label", BOLD, inkFor(fill), Enum.TextXAlignment.Center)
		l.Position = UDim2.fromScale(0.06, 0.18)
		l.Size = UDim2.fromScale(0.88, 0.64)
		l.Text = str
		pcall(function() (require(script.Parent:WaitForChild("Sfx")) :: any).attach(b) end)
		return b, f, l
	end

	local nextBtn, nextFace, nextLbl = key("Next", "active", "NEXT")
	local skip, _, skipLbl = key("Skip", "navy", "SKIP TUTORIAL")
	-- the step's key: NEXT on a white key, an action on a green one
	local function setPrimary(str: string, fill: string?)
		local f = fill or "active"
		Theme.paintSlab(nextFace, f)
		nextLbl.TextColor3 = inkFor(f)
		nextLbl.Text = str
	end

	-- inner layout, Scale of the card; the key row is TutorialCoach.BUTTON_ROW
	-- of the height, which cardSize keeps at least a thumb tall
	local cardCompact: boolean? = nil
	local finaleMode = false
	local function layoutCard(compact: boolean)
		cardCompact = compact
		local lo = if compact then Coach.MIN_TEXT_COMPACT else Coach.MIN_TEXT
		local row = if compact then Coach.BUTTON_ROW.compact else Coach.BUTTON_ROW.desktop
		local px = 0.05
		local keyY = 0.955 - row
		kicker.Position = UDim2.fromScale(px, 0.06)
		kicker.Size = UDim2.fromScale(0.62, if compact then 0.11 else 0.09)
		step.AnchorPoint = Vector2.new(1, 0)
		step.Position = UDim2.fromScale(1 - px, 0.06)
		step.Size = UDim2.fromScale(0.26, kicker.Size.Y.Scale)
		sizeText(kicker, lo, if compact then 12 else 14)
		sizeText(step, lo, if compact then 12 else 14)
		if finaleMode then
			head.Position = UDim2.fromScale(px, 0.12)
			head.Size = UDim2.fromScale(1 - 2 * px, 0.62)
			head.TextXAlignment = Enum.TextXAlignment.Center
			head.TextYAlignment = Enum.TextYAlignment.Center
			sizeText(head, lo, if compact then 34 else 52)
		else
			head.Position = UDim2.fromScale(px, if compact then 0.17 else 0.16)
			head.Size = UDim2.fromScale(1 - 2 * px, 0.16)
			head.TextXAlignment = Enum.TextXAlignment.Left
			head.TextYAlignment = Enum.TextYAlignment.Bottom
			sizeText(head, lo, if compact then 20 else 26)
		end
		body.Position = UDim2.fromScale(px, 0.36)
		body.Size = UDim2.fromScale(1 - 2 * px, keyY - 0.36 - 0.03)
		sizeText(body, lo, if compact then 14 else 18)
		skip.Position = UDim2.fromScale(px, keyY)
		skip.Size = UDim2.fromScale(0.36, row)
		nextBtn.AnchorPoint = Vector2.new(1, 0)
		nextBtn.Position = UDim2.fromScale(1 - px, keyY)
		nextBtn.Size = UDim2.fromScale(0.42, row)
		sizeText(skipLbl, lo, if compact then 14 else 16)
		sizeText(nextLbl, lo, if compact then 16 else 18)
	end
	layoutCard(Screen.isCompact(coachGui))

	local ring = Instance.new("Frame")
	ring.Name = "Ring"
	ring.BackgroundTransparency = 1
	ring.Visible = false
	ring.Parent = coachGui
	local rc = Instance.new("UICorner")
	rc.CornerRadius = UDim.new(0, 10)
	rc.Parent = ring
	local rs = Instance.new("UIStroke")
	rs.Color = C.ACCENT
	rs.Thickness = 3
	rs.Parent = ring

	local black = Instance.new("Frame")
	black.Name = "Black"
	black.BackgroundColor3 = Color3.new(0, 0, 0)
	black.BackgroundTransparency = 0   -- it opens on black and fades up on the film
	black.BorderSizePixel = 0
	black.Size = UDim2.fromScale(1, 1)
	black.ZIndex = 50
	black.Parent = coachGui
	Screen.fullBleed(black) -- REAL DEVICE (2026-10-21): the opening black, edge to edge

	-- 2026-10-11: nothing laid over the terminal may sink a tap meant for the
	-- control it points at (the step-5 CLOSE on a phone). A Frame only sinks
	-- input when Active; these are full-screen or ring the target, so say so
	-- out loud rather than trust the default. (The card's keys are buttons and
	-- do sink: that is why the card is placed off the target.)
	for _, f in ipairs({ ring, black, card, cardFace, backdrop } :: { GuiObject }) do
		f.Active = false
	end

	-- the film's furniture: letterbox bars, the time-of-day line, a SKIP of
	-- its own (the card is not up during the film), and the navy flash that
	-- is the dive into the screen and back out of it
	local bars = {}
	for _, y in ipairs({ 0, 1 }) do
		local b = Instance.new("Frame")
		b.Name = "Letterbox"
		b.AnchorPoint = Vector2.new(0, y)
		b.Position = UDim2.fromScale(0, y)
		b.Size = UDim2.fromScale(1, 0.09)
		b.BackgroundColor3 = Color3.new(0, 0, 0)
		b.BorderSizePixel = 0
		b.ZIndex = 40
		b.Visible = false
		b.Parent = coachGui
		table.insert(bars, b)
	end
	local capTime = label(coachGui, "CaptionTime", Theme.FACE.NUMB, C.ACCENT, 34,
		UDim2.fromScale(0.05, 0.72), UDim2.fromScale(0.4, 0.06))
	local capSub = label(coachGui, "CaptionSub", Theme.FACE.MED, C.INK, 24,
		UDim2.fromScale(0.05, 0.78), UDim2.fromScale(0.5, 0.05))
	for _, l in ipairs({ capTime, capSub }) do l.ZIndex = 41; l.TextTransparency = 1 end
	-- 2026-10-11: the film's SKIP is the card's quiet navy key too, a thumb
	-- tall on a phone (sized with the card in the Heartbeat below)
	local filmSkip = Instance.new("TextButton")
	filmSkip.Name = "FilmSkip"
	filmSkip.Text = ""
	filmSkip.AutoButtonColor = false
	filmSkip.BorderSizePixel = 0
	filmSkip.BackgroundTransparency = 1
	filmSkip.AnchorPoint = Vector2.new(1, 1)
	filmSkip.Position = UDim2.fromScale(0.97, 0.985)
	filmSkip.Size = UDim2.fromScale(0.09, 0.06)
	filmSkip.ZIndex = 42
	filmSkip.Visible = false
	filmSkip.Parent = coachGui
	local filmSkipFace = Theme.slab(filmSkip, "navy", 12)
	Theme.slabPress(filmSkip, filmSkipFace)
	local filmSkipLbl = text(filmSkipFace, "Label", BOLD, V8.SOFT, Enum.TextXAlignment.Center)
	filmSkipLbl.Position = UDim2.fromScale(0.08, 0.2)
	filmSkipLbl.Size = UDim2.fromScale(0.84, 0.6)
	filmSkipLbl.Text = "SKIP"
	for _, d in ipairs(filmSkip:GetDescendants()) do
		if d:IsA("GuiObject") then d.ZIndex = 42 end
	end
	filmSkipLbl.ZIndex = 43
	pcall(function() (require(script.Parent:WaitForChild("Sfx")) :: any).attach(filmSkip) end)
	local flash = Instance.new("Frame")
	flash.Name = "Flash"
	flash.BackgroundColor3 = C.BG
	flash.BackgroundTransparency = 1
	flash.BorderSizePixel = 0
	flash.Size = UDim2.fromScale(1, 1)
	flash.ZIndex = 45
	flash.Parent = coachGui
	flash.Active = false   -- full-screen, always there: never sinks a tap (2026-10-11)
	local function filmMode(on: boolean)
		for _, b in ipairs(bars) do b.Visible = on end
		filmSkip.Visible = on
		if on then card.Visible = false end   -- shown by say(), never empty
		if on then ring.Visible = false end
	end
	local function tweenWait(inst: Instance, t: number, props: { [string]: any })
		local tw = TweenSnap.create(inst, TweenInfo.new(t, Enum.EasingStyle.Sine), props)
		tw:Play()
		tw.Completed:Wait()
	end

	--[[
		Is `g` actually on screen? A hidden ancestor (the phone's positions
		VIEW, a header QUOTA a small phone has no room for) leaves the
		AbsoluteSize as it was, so the old size test drew the ring round a
		button nobody could see or press. 2026-10-11.
	]]
	local function shown(g: GuiObject): boolean
		local x: Instance? = g
		while x do
			if x:IsA("GuiObject") then
				if not x.Visible then return false end
			elseif x:IsA("LayerCollector") then
				return (x :: any).Enabled ~= false
			end
			x = x.Parent
		end
		return false
	end

	-- the ring follows its target every frame (the terminal relayouts on resize)
	-- and the card sits beside it, never on it (TutorialCoach.place)
	local target: GuiObject? = nil
	local pin: { anchor: Vector2, pos: UDim2 }? = nil
	local t0 = os.clock()
	table.insert(conns, RunService.Heartbeat:Connect(function()
		local screen = coachGui.AbsoluteSize
		if screen.X < 1 or screen.Y < 1 then return end
		local compact = Screen.isCompact(coachGui)
		if compact ~= cardCompact then layoutCard(compact) end
		local cw, ch = Coach.cardSize(screen.X, screen.Y, compact)
		card.Size = UDim2.fromScale(cw / screen.X, ch / screen.Y)
		-- the film's SKIP: a thumb tall on a phone, a calm key on a desktop
		local skH = math.max(screen.Y * 0.055, if compact then Coach.MIN_TOUCH else 40)
		filmSkip.Size = UDim2.fromScale(math.max(0.08, (skH * 2.2) / screen.X), skH / screen.Y)
		sizeText(filmSkipLbl, if compact then Coach.MIN_TEXT_COMPACT else Coach.MIN_TEXT, if compact then 15 else 18)
		if pin then
			ring.Visible = false
			card.AnchorPoint = pin.anchor
			card.Position = pin.pos
			return
		end
		card.AnchorPoint = Vector2.zero
		local tg = target
		if not (tg and tg.Parent and tg.AbsoluteSize.X > 0 and shown(tg)) then
			ring.Visible = false
			local x, y = Coach.place({ w = screen.X, h = screen.Y }, nil, { w = cw, h = ch })
			card.Position = UDim2.fromScale(x / screen.X, y / screen.Y)
			return
		end
		local pad = 6
		-- AbsolutePosition is in inset space, and these guis IgnoreGuiInset, so
		-- measure from the gui's own origin (its AbsolutePosition is -inset)
		local p0 = tg.AbsolutePosition - coachGui.AbsolutePosition - Vector2.new(pad, pad)
		local sz = tg.AbsoluteSize + Vector2.new(pad * 2, pad * 2)
		ring.Visible = true
		ring.Position = UDim2.fromScale(p0.X / screen.X, p0.Y / screen.Y)
		ring.Size = UDim2.fromScale(sz.X / screen.X, sz.Y / screen.Y)
		rs.Thickness = 2.5 + 1.5 * (0.5 + 0.5 * math.sin((os.clock() - t0) * 6))
		-- beside it, never on it: the card's keys would take the tap meant
		-- for the ringed control (the step-5 CLOSE on a phone)
		local x, y = Coach.place({ w = screen.X, h = screen.Y },
			{ x = p0.X, y = p0.Y, w = sz.X, h = sz.Y }, { w = cw, h = ch })
		card.Position = UDim2.fromScale(x / screen.X, y / screen.Y)
	end))

	-- `n` is the step (1..7), or nil for the beats that are not one
	local function say(n: number?, h: string, b: string, on: GuiObject?)
		card.Visible = true
		kicker.Text = if n then Theme.tracked("YOUR FIRST DAY") else ""
		step.Text = Coach.counter(n)
		if n then
			pcall(function() require(script.Parent.Telemetry).tutorialStep(Coach.telemetryText(n)) end) -- S3
		end
		head.Text = h
		body.Text = b
		target = on
		for _, l in ipairs({ head, body }) do
			l.TextTransparency = 1
			TweenSnap.create(l, Theme.TWEEN.BASE, { TextTransparency = 0 }):Play()
		end
		headDrop.TextTransparency = 1
		TweenSnap.create(headDrop, Theme.TWEEN.BASE, { TextTransparency = 0.72 }):Play()
	end
	local function until_(cond: () -> boolean, timeout: number?): boolean
		local give = os.clock() + (timeout or math.huge)
		while alive and not cond() and os.clock() < give do task.wait() end
		return alive
	end
	local function hold(seconds: number): boolean
		local t = os.clock() + seconds
		return until_(function() return os.clock() >= t end)
	end
	-- `fill`: "active" (a white NEXT key) unless the key DOES something
	-- ("green": OPEN x50)
	local function proceed(label_: string?, fill: string?): boolean
		setPrimary(label_ or "NEXT", fill)
		nextBtn.Visible = true
		local pressed = false
		local c = nextBtn.Activated:Connect(function() pressed = true end)
		until_(function() return pressed end)
		c:Disconnect()
		nextBtn.Visible = false
		return alive
	end
	local function countBank(to: number, seconds: number)
		local from = state.bank
		local s = os.clock()
		while alive do
			local a = math.min((os.clock() - s) / seconds, 1)
			state.bank = math.floor(from + (to - from) * (1 - (1 - a) * (1 - a)) + 0.5)
			if a >= 1 then break end
			task.wait()
		end
	end

	for _, b in ipairs({ skip, filmSkip }) do
		table.insert(conns, b.Activated:Connect(function()
			if not alive then return end
			skipped = true
			alive = false
		end))
	end
	-- CORNERS (2026-10-18): Studio only, the corner probe (UI/CornerProbe)
	-- presses SKIP through an attribute (the simulated mouse never lands)
	if game:GetService("RunService"):IsStudio() then
		table.insert(conns, player:GetAttributeChangedSignal("BS_ProbeSkipTutorial"):Connect(function()
			if alive and player:GetAttribute("BS_ProbeSkipTutorial") == true then
				skipped = true
				alive = false
			end
		end))
	end

	-- ═════════════════════════════════════════════════════════════════
	local function lesson()
		nextBtn.Visible = false
		card.Visible = false   -- not an empty card while the first line waits
		if not hold(0.5) then return end

		say(1, "THIS IS THE FIRM'S MONEY",
			"One bank for the whole desk. Everyone trades it. Everyone loses it.", term.hdrBank)
		if not proceed() then return end

		say(2, "THIS IS THE QUOTA",
			"Have that much in the bank by the closing bell or the firm closes. It goes up every day.",
			term.hdrQuota)
		if not proceed() then return end

		local chip = term.levChips and term.levChips[term.levIdx]
		say(3, "x10 LEVERAGE",
			"A 1% move is 10% of your stake. It works the other way as well.", chip)
		if not proceed() then return end

		say(4, (if onTouch() then "TAP" else "PRESS") .. " LONG",   -- S5: tap on a phone
			"LONG if you think it goes up. SHORT if you think it goes down. It is going up.", term.longBtn)
		wantOrder = true
		if not until_(function() return ordered end) then return end
		wantOrder = false

		-- on a phone the row lives behind the POSITIONS tab: open it for them
		showPositions(true)
		local row = term.posRows and term.posRows[1]
		say(5, "THERE IT GOES",
			"Every open trade lives down here, with its profit, live.", row and row.frame)
		if not until_(function()
			local p = state.positions[1]
			return p ~= nil and p.pnl >= STAKE * 0.12
		end, 9) then return end

		--[[
			NOW TAKE IT, 2026-10-11. The owner's friend could not finish this
			on his phone: the row he was told to press was hidden behind the
			POSITIONS tab (fixed above), the copy did not say what to press,
			and the step only ended through that one button. Now: the copy
			names the button in the player's verb (Tap / Click); the card has
			its own green CLOSE IT, which goes down the SAME client path as
			the row's CLOSE (Terminal wires that to cb.onClose); the step
			ends on Coach.positionGone, whatever closed it; and after
			CLOSE_TIMEOUT the desk closes it for them. Never stuck.
		]]
		for i = 1, N do drift[i] = 0 end   -- it stops climbing while they find the button: the number is the lesson
		showPositions(true)
		local h5, b5, act5 = Coach.closeCopy(onTouch())
		say(5, h5, b5, row and row.button)
		wantClose = true
		setPrimary(act5, "green")
		nextBtn.Visible = true
		local closeIt = nextBtn.Activated:Connect(function()
			local p = state.positions[1]
			local fn = term.cb and term.cb.onClose
			if p and fn then fn(p.id) else closePosition() end
		end)
		local giveUp = os.clock() + CLOSE_TIMEOUT
		local over = until_(function()
			if os.clock() >= giveUp and state.positions[1] ~= nil then
				closePosition()
				term:setMessage("THE DESK CLOSED IT FOR YOU", false)
			end
			return Coach.positionGone(closed, state.positions)
		end)
		closeIt:Disconnect()
		nextBtn.Visible = false
		if not over then return end
		wantClose = false
		showPositions(false)
		local made = view.lastTrade
		-- and it turns, a second after you sold
		for i = 1, N do drift[i] = 0; calm[i] = 1 end
		local sold = slotOf[state.lastAsset] or BTC
		drift[sold] = -0.0009
		target = nil
		if not hold(1.8) then return end

		drift[sold] = 0

		-- ── S5: LEVERAGE AND LIQUIDATION (LAUNCH_AUDIT P1-11) ──
		-- The thing that ends runs, on the same chart. The controls go to x50
		-- on the asset they just sold; the ring sits on the REAL order
		-- preview's liquidation row (OrderMath = Trade.luau's arithmetic), so
		-- the number they read is the number the desk would use.
		term.selected = sold
		term.stakeIdx = indexOf(Config.STAKE_STEPS, STAKE)
		term.levIdx = indexOf(Config.LEVERAGE_LADDER, LIQ_LEVERAGE)
		term.pvSide = 1   -- the preview follows the mouse; this is a LONG
		term._lastDraw = 0
		say(6, "THE LIQUIDATION PRICE",
			("Same trade at x%d. If the price touches this number, the desk closes it and keeps the whole stake.")
				:format(LIQ_LEVERAGE),
			term.pvLiqRow)
		if not proceed(("OPEN x%d"):format(LIQ_LEVERAGE), "green") then return end

		-- open it at the preview's own fill, and keep the preview's own text for
		-- the line: once it is open the preview moves on with the price (it is
		-- for the NEXT order), so the copy carries the number instead
		term.pvSide = 1
		term._lastDraw = 0
		term:render(view)
		local mid0 = prices[sold]
		local pv = OrderMath.preview(Config, Config.ASSETS[sold], mid0, 1, STAKE, LIQ_LEVERAGE)
		local liqText = term.pvLiq and term.pvLiq.Text or ""
		if liqText == "" or liqText == "—" then liqText = Format.pct(pv.liqMove) .. " away" end
		table.insert(state.positions, {
			id = 2, asset = state.lastAsset, side = 1, margin = STAKE, leverage = LIQ_LEVERAGE,
			entry = pv.fill, pnl = 0,
		})
		term:setMessage(("OPEN %s LONG x%d"):format(state.lastAsset, LIQ_LEVERAGE), false)
		doomed = true
		calm[sold] = 0.25
		drift[sold] = LIQ_DRIFT
		showPositions(true)   -- a phone: the row, sliding red (closed again for the splash)
		say(6, ("x%d"):format(LIQ_LEVERAGE),
			("Liquidation at %s. It is %s away. That is not far."):format(liqText, Format.pct(pv.liqMove, 1)),
			row and row.frame)
		until_(function() return prices[sold] <= pv.liq end, LIQ_TIMEOUT)
		if not alive then return end

		-- the desk takes it, for the whole stake, the way Trade:closePosition
		-- settles a liquidation (net is at most -margin)
		doomed = false
		drift[sold] = 0
		calm[sold] = 1
		state.positions = {}
		state.openProfit = 0
		state.bank -= STAKE
		showPositions(false)   -- the LIQUIDATED splash is on the chart
		local ok, err = pcall(function()
			term:splashResult(-STAKE, -100, true, { asset = state.lastAsset })
		end)
		if not ok then warn("[Tutorial] liq splash: " .. tostring(err)) end
		term.levIdx = indexOf(Config.LEVERAGE_LADDER, LEVERAGE)
		say(6, "LIQUIDATED",
			("That was x%d. The firm has noted it."):format(LIQ_LEVERAGE), term.hdrBank)
		if not proceed() then return end

		say(7, "HEAT",
			"The shady tickers and the shady shop pay better. They also make noise. Make enough and the lift goes ding.",
			nil)
		if not proceed("GOT IT") then return end

		-- ── the joke ──
		say(nil, "YOUR FIRST TRADE", ("%s. A natural."):format(Format.pnl(made)), term.hdrBank)
		if not hold(1.6) then return end
		term:setMessage(("THE FIRM'S CUT  %s"):format(Format.money(-made)), true)
		say(nil, "THE FIRM'S CUT", ("%s, for the desk."):format(Format.money(made)), term.hdrBank)
		countBank(state.bank - made, 1.1)
		if not hold(0.9) then return end
		term:setMessage(("A FEE FOR THE FEE  %s"):format(Format.money(-FEE)), true)
		say(nil, "A FEE FOR THE FEE", Format.money(-FEE) .. ".", term.hdrBank)
		state.bank -= FEE
		hold(1.4)
	end

	local function finale()
		target = nil
		pin = { anchor = Vector2.new(0.5, 0.5), pos = UDim2.fromScale(0.5, 0.5) }
		card.Visible = true
		nextBtn.Visible = false
		skip.Visible = false
		-- 2026-10-11: the logo's face, white, the title filling the card (the
		-- v8 card has no gold; the logo's STREET is where the gold lives)
		head.FontFace = DISPLAY
		head.TextColor3 = WHITE
		finaleMode = true
		layoutCard(Screen.isCompact(coachGui))
		say(nil, "WELCOME TO THE FIRM.", "", nil)
		hold(1.9)
	end

	local cine = Film.new()
	local aliveFn = function() return alive end

	--[[
		INTO THE SCREEN. A navy panel the shape of the desk monitor's glass,
		laid exactly over it on screen, grows to exactly where the terminal's
		shell sits (0.04 / 0.92 of the screen), and the terminal is switched on
		underneath it the moment it gets there — so the monitor's screen
		becomes the terminal, with no cut and no wait. Out is the same, played
		backwards. Everything is Scale (the glass's corners through
		WorldToViewportPoint, divided by the screen).
	]]
	local SHELL_POS, SHELL_SIZE = UDim2.fromScale(0.04, 0.04), UDim2.fromScale(0.92, 0.92)
	local portal = Instance.new("Frame")
	portal.Name = "Portal"
	portal.BackgroundColor3 = C.BG
	portal.BorderSizePixel = 0
	portal.Visible = false
	portal.ZIndex = 30
	portal.Parent = coachGui
	local pc = Instance.new("UICorner")
	pc.CornerRadius = UDim.new(0, 14)
	pc.Parent = portal
	local ps = Instance.new("UIStroke")
	ps.Color = C.EDGE
	ps.Thickness = 1.5
	ps.Parent = portal
	local function glassRect(screenPart: BasePart): (UDim2, UDim2)
		local cam = workspace.CurrentCamera
		local view = coachGui.AbsoluteSize
		local h = screenPart.Size / 2
		local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
		for _, sx in ipairs({ -1, 1 }) do
			for _, sy in ipairs({ -1, 1 }) do
				local w = screenPart.CFrame:PointToWorldSpace(Vector3.new(sx * h.X, sy * h.Y, 0))
				local v = cam:WorldToViewportPoint(w)
				x0, y0 = math.min(x0, v.X), math.min(y0, v.Y)
				x1, y1 = math.max(x1, v.X), math.max(y1, v.Y)
			end
		end
		if view.X < 1 or x0 == math.huge then
			return UDim2.fromScale(0.42, 0.42), UDim2.fromScale(0.16, 0.16)
		end
		return UDim2.fromScale(x0 / view.X, y0 / view.Y), UDim2.fromScale((x1 - x0) / view.X, (y1 - y0) / view.Y)
	end
	local GROW = TweenInfo.new(0.42, Enum.EasingStyle.Quart, Enum.EasingDirection.InOut)
	local function dive(screenPart: BasePart)
		local pos, size = glassRect(screenPart)
		portal.Position, portal.Size = pos, size
		portal.BackgroundTransparency = 0.15
		portal.Visible = true
		TweenSnap.create(capTime, TweenInfo.new(0.2), { TextTransparency = 1 }):Play()
		TweenSnap.create(capSub, TweenInfo.new(0.2), { TextTransparency = 1 }):Play()
		for _, b in ipairs(bars) do
			TweenSnap.create(b, GROW, { Size = UDim2.fromScale(1, 0) }):Play()
		end
		backdrop.BackgroundTransparency = 1
		TweenSnap.create(backdrop, GROW, { BackgroundTransparency = 0.12 }):Play()
		gui.Enabled = true
		local grow = TweenSnap.create(portal, GROW, { Position = SHELL_POS, Size = SHELL_SIZE, BackgroundTransparency = 0 })
		grow:Play()
		grow.Completed:Wait()
		filmMode(false)
		term:setVisible(true)
		tweenWait(portal, 0.16, { BackgroundTransparency = 1 })
		portal.Visible = false
		for _, b in ipairs(bars) do b.Size = UDim2.fromScale(1, 0.09) end
	end
	local function out()
		target = nil
		if cine.ok then cine:holdNear() end
		portal.Position, portal.Size = SHELL_POS, SHELL_SIZE
		portal.BackgroundTransparency = 1
		portal.Visible = true
		tweenWait(portal, 0.14, { BackgroundTransparency = 0 })
		term:setVisible(false)
		card.Visible = false
		ring.Visible = false
		TweenSnap.create(backdrop, GROW, { BackgroundTransparency = 1 }):Play()
		local pos, size = UDim2.fromScale(0.42, 0.42), UDim2.fromScale(0.16, 0.16)
		if cine.ok then pos, size = glassRect(cine.screen) end
		local shrink = TweenSnap.create(portal, GROW, { Position = pos, Size = size, BackgroundTransparency = 0.15 })
		shrink:Play()
		shrink.Completed:Wait()
		gui.Enabled = false
		filmMode(true)
		tweenWait(portal, 0.18, { BackgroundTransparency = 1 })
		portal.Visible = false
		if cine.ok then cine:pullOut() end
	end

	local function show()
		if cine.ok then
			cine:start()
			filmMode(true)
			local ok = cine:intro(aliveFn, function(t: string, sub: string)
				capTime.Text, capSub.Text = t, sub
				task.spawn(function()
					tweenWait(black, 1.0, { BackgroundTransparency = 1 })
					tweenWait(capTime, 0.4, { TextTransparency = 0 })
					tweenWait(capSub, 0.4, { TextTransparency = 0 })
					task.wait(2.6)
					TweenSnap.create(capTime, TweenInfo.new(0.6), { TextTransparency = 1 }):Play()
					TweenSnap.create(capSub, TweenInfo.new(0.6), { TextTransparency = 1 }):Play()
				end)
			end, dive)
			if not ok then return end
		else
			-- no desk, no avatar: straight in, as before
			gui.Enabled = true
			term:setVisible(true)
			filmMode(false)
			tweenWait(black, 0.6, { BackgroundTransparency = 1 })
		end
		lesson()
		if not alive then return end
		if cine.ok then
			out()
			if not hold(1.0) then return end
			pin = { anchor = Vector2.new(0.5, 0), pos = UDim2.fromScale(0.5, 0.11) }
			local ok = cine:event(aliveFn, function(h: string, b: string)
				card.Visible = true
				kicker.Text = Theme.tracked("MEANWHILE")   -- the kicker's place, not the counter's
				step.Text = ""
				nextBtn.Visible = false
				skip.Visible = false
				head.Text, body.Text = h, b
			end)
			if not ok then return end
		end
		finale()
	end

	local ok, err = pcall(show)
	if not ok then warn("[Tutorial] " .. tostring(err)) end

	-- ── to black, and out of the way ──
	alive = false
	target = nil
	local fade = TweenSnap.create(black, TweenInfo.new(if skipped then 0.35 else 0.9, Enum.EasingStyle.Sine),
		{ BackgroundTransparency = 0 })
	fade:Play()
	fade.Completed:Wait()
	for _, c in ipairs(conns) do c:Disconnect() end
	pcall(function() cine:destroy() end)
	pcall(function() term:destroy() end)
	gui:Destroy()
	card:Destroy()
	ring:Destroy()
	-- everything that was on comes back on, under the black
	for _, g in ipairs(hidden) do
		if g.Parent then g.Enabled = true end
	end
	for ty, on in pairs(coreWas) do
		pcall(function() StarterGui:SetCoreGuiEnabled(ty, on) end)
	end
	player:SetAttribute("BS_Tutorial", nil)   -- the menu comes back under the black
	task.wait(if skipped then 0.1 else 0.5)
	local out = TweenSnap.create(black, TweenInfo.new(0.7, Enum.EasingStyle.Sine), { BackgroundTransparency = 1 })
	out:Play()
	out.Completed:Wait()
	coachGui:Destroy()
	pcall(function() require(script.Parent.Telemetry).tutorialEnd(skipped) end) -- S3
	return skipped
end

return Tutorial
