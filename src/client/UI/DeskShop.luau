--!strict
--[[
	DeskShop — the between-days shop, which did not exist.

	`Config.PHASE_DURATION.SHOP = 75`. Every day, after the debrief, the run
	enters a 75-second SHOP phase, `Alerts` throws up a card that says
	**THE SHOP IS OPEN**, and then nothing happens, because no client has ever
	drawn a shop. `Shop.luau` has worked the whole time — it owns twelve items,
	debits the Bank, charges Heat, broadcasts every purchase to the party and
	answers `ShopRequest` / `ShopPurchase` — and **nothing in `src/client/`
	referenced any of those three remotes.** Seventy-five seconds a day, of a
	fully built service, with no way in.

	So this is the other half of `Menu:_buildShop`, and it deliberately shares
	its card format through `UI/ShopKit`.

	── WHY IT IS NOT JUST THE MENU SHOP AGAIN ─────────────────────────
	Same cards, opposite room. Four differences, all of them load-bearing:

	  1. **It spends the SHARED Bank, not your Cash.** The single most
	     important fact in the room, so the Bank is the biggest number on
	     screen and it is labelled SHARED. Shop money and quota money are the
	     same money; `Alerts` already says so on the phase card and this
	     screen has to keep saying it.
	  2. **There is a clock.** 75 seconds, shown, and it goes red under 15.
	     Nobody browses here.
	  3. **Purchases are PARTY-VISIBLE.** `Shop` broadcasts who bought what to
	     everyone — that is deliberate ("who bought the pump kit?!") — so the
	     screen carries a live log of it. Four players spending one balance
	     without seeing each other do it is how a co-op game turns into an
	     argument.
	  4. **Shady items cost Heat as well as money**, and Heat gets the whole
	     party arrested. The Heat number is on the card, in the warn colour,
	     next to the price — because it IS part of the price.

	── WHAT IS LOCKED, AND WHY ────────────────────────────────────────
	(OCT6 DESK SHOP, 2026-10-07: four of those six were cut from the stock,
	COFFEE and SECOND_MONITOR are live. The lock below stays for later rows.)
	Six of the twelve items are consumed by nothing (`Config.SHOP_ITEM_LIVE`).
	They are shown and locked with the reason on the card rather than hidden,
	because the clean column existing is the design (DESIGN.md §7) and hiding
	them is how they get forgotten. `Shop:purchase` refuses them server-side
	too; a client lock is not a safety property.

	── WIRING ─────────────────────────────────────────────────────────
	`HUD.client` owns the construction and the remotes:

	    local deskShop = DeskShop.new(overlayGui)
	    deskShop:setPhase(phase, payload)            -- from PhaseChanged
	    deskShop:onShopUpdate(payload)               -- from ShopUpdate
	    deskShop:setBuyHandler(function(id) ... end) -- fires ShopPurchase

	Nothing here talks to a remote itself. Same shape as HUDPanel and Alerts:
	this module owns pixels and no network.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService") -- S4

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Format = require(ReplicatedStorage.Shared:WaitForChild("Format"))

local Theme = require(script.Parent:WaitForChild("Theme"))
local ShopKit = require(script.Parent:WaitForChild("ShopKit"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local InputHints = require(script.Parent:WaitForChild("InputHints")) -- S4: touch / gamepad
local Screen = require(script.Parent:WaitForChild("Screen")) -- MOBILE HUD (2026-10-14): the backdrop fix

local C = Theme.C

local function col(key: string, fallback: Color3): Color3
	local v = C and C[key]
	return typeof(v) == "Color3" and v or fallback
end

local INK   = col("INK", Color3.fromRGB(255, 255, 255))
local FAINT = Color3.fromRGB(122, 146, 182)
local BG    = col("BG", Color3.fromRGB(10, 18, 34))
local PANEL = col("PANEL", Color3.fromRGB(16, 28, 50))
local FIELD = col("FIELD", Color3.fromRGB(24, 40, 68))
local GOLD_DEEP = col("GOLD_DEEP", Color3.fromRGB(168, 122, 4))
local ACCENT = col("ACCENT", Color3.fromRGB(245, 179, 1))
local WARN  = col("WARN", Color3.fromRGB(230, 113, 35))
local DOWN  = col("DOWN", Color3.fromRGB(231, 76, 60))
local UP    = col("UP", Color3.fromRGB(46, 204, 64))
-- OCT6 SHOP B: the "B" LED box and near-black outline (same values as ShopKit)
local LED_BG  = Color3.fromRGB(3, 7, 18)
local OUTLINE = Color3.fromRGB(5, 8, 26)

-- Logical canvas, same as Menu and CallCard: fixed TextSize, one UIScale.
local CANVAS_H = 760
local SCALE_MIN, SCALE_MAX = 0.75, 1.60

local LOG_ROWS = 4
local URGENT_AT = 15  -- seconds left at which the clock turns

local OSWALD = "rbxasset://fonts/families/Oswald.json"
local MONO   = "rbxasset://fonts/families/RobotoMono.json"

local function buildFace(path: string, weight: Enum.FontWeight, fallback: Enum.Font): Font
	local ok, f = pcall(function() return Font.new(path, weight) end)
	if ok and f then return f end
	return Font.fromEnum(fallback)
end

local FACE = {
	BOLD = buildFace(OSWALD, Enum.FontWeight.Bold, Enum.Font.Oswald),
	MED  = buildFace(OSWALD, Enum.FontWeight.Medium, Enum.Font.Oswald),
	NUM  = buildFace(MONO, Enum.FontWeight.Bold, Enum.Font.RobotoMono),
	BODY = Font.fromEnum(Enum.Font.Gotham),
}

local DeskShop = {}
DeskShop.__index = DeskShop

-- Mirrors Phone.get() / Terminal.get() / Menu.get(): the only way a probe can
-- reach an instance that lives inside HUD.client's closure.
local current: any = nil
function DeskShop.get(): any
	return current
end

local function corner(inst: Instance, r: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 10)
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

local function frame(parent: Instance, name: string, colour: Color3?, transparency: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.BackgroundColor3 = colour or PANEL
	f.BackgroundTransparency = transparency or 0
	f.Parent = parent
	return f
end

local function label(parent: Instance, size: number, str: string, colour: Color3?, f: Font?): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.BorderSizePixel = 0
	t.FontFace = f or FACE.BOLD
	t.TextSize = size
	t.TextColor3 = colour or INK
	t.Text = str
	-- Never TextScaled. See ShopKit's floor note: TextBounds.Y == TextSize and
	-- includes the canvas UIScale, so nothing here is below 14.
	t.TextWrapped = false
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextYAlignment = Enum.TextYAlignment.Center
	t.RichText = true
	t.Parent = parent
	return t
end

-- ─────────────────────────────────────────────────────────────────────
function DeskShop.new(parent: Instance)
	local self = setmetatable({}, DeskShop)
	current = self

	self.open = false
	self.phase = nil :: string?
	self.bank = 0
	self.secondsLeft = 0
	self.inventory = {} :: { [string]: any }
	self.buyHandler = nil :: ((string) -> ())?
	self.cards = {} :: { [string]: any }
	self.log = {} :: { string }
	-- (2026-10-16): told when the panel opens or closes (HUD.client: the
	-- put-away phone steps aside while it is open, as it does for the terminal)
	self.onVisible = nil :: ((boolean) -> ())?

	local root = frame(parent, "DeskShop", BG, 0.06)
	root.Size = UDim2.fromScale(1, 1)
	root.Visible = false
	root.ZIndex = 40
	self.root = root
	Screen.fullBleed(root) -- REAL DEVICE (2026-10-21): the navy runs past every screen edge
	-- (its resting look, for the FullBleed / CornerLint checks: it fades in from 1 on open)
	root:SetAttribute("BS_FadeRest_BackgroundTransparency", 0.06)

	local scale = Instance.new("UIScale")
	scale.Parent = root
	self.scale = scale

	-- The logical canvas. Everything below is positioned in 760-tall space.
	local canvas = frame(root, "Canvas", nil, 1)
	canvas.AnchorPoint = Vector2.new(0.5, 0.5)
	canvas.Position = UDim2.fromScale(0.5, 0.5)
	self.canvas = canvas

	self:_build()
	self:_applyCanvas()

	-- The canvas has to re-fit on a window resize or the whole panel is sized
	-- for the window it was built in. Same reasoning as Menu:_applyCanvas.
	local cam = workspace.CurrentCamera
	if cam then
		self.viewConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			self:_applyCanvas()
		end)
	end
	-- MOBILE HUD (2026-10-14): a probe's emulated screen, the notch
	self.screenConns = Screen.onChanged(parent, function() self:_applyCanvas() end)

	-- Escape closes it. It does NOT skip the phase — the timer keeps running
	-- and the run does not wait for anybody, so closing is just getting the
	-- panel out of the way to look at the floor.
	self.escConn = UserInputService.InputBegan:Connect(function(input, processed)
		if processed or not self.open then return end
		if input.KeyCode == Enum.KeyCode.Escape then
			self:_setVisible(false)
		end
	end)

	return self
end

function DeskShop:_applyCanvas()
	--[[
		MOBILE HUD (2026-10-14): THE BACKDROP BUG. The UIScale sat on `root`,
		a Scale(1, 1) frame, so the root itself shrank with it: at a phone's
		0.75 its navy backdrop covered 75% of the screen from the top-left,
		and the canvas, centred in the shrunk root, slid up and left with it.
		On a phone the scale now lives on the canvas (pinned by its centre,
		the emulated screen's under a probe, as Alerts' _fitCanvas does) and
		the root is the whole screen. (Desktop kept the old arrangement
		until 2026-10-15; see below.)
	]]
	--[[
		ONE HUD (2026-10-15): desktop too. The old desktop arrangement scaled
		the Scale(1, 1) root by s, so at 1393x841 (s = 841/760 = 1.107) the
		root was 1541x931 from the top-left and the panel's centre sat at
		(770.7, 465.3), 74 px right and 45 px down of the screen's, its right
		and bottom edges past the window. Every screen now takes the phone's
		arrangement: the scale on the canvas, the root the whole screen
		(Screen.fitRoot), the canvas pinned by its centre (the emulated
		screen's under a probe). Same size, now exactly centred.
	]]
	local gui = self.root.Parent
	local v: Vector2
	if gui then
		v = Screen.viewport(gui)
	else
		local cam = workspace.CurrentCamera
		v = cam and cam.ViewportSize or Vector2.new(1280, 720)
	end
	local h = math.max(v.Y, 1)
	local s = math.clamp(h / CANVAS_H, SCALE_MIN, SCALE_MAX)
	self.scale.Parent = self.canvas
	if gui then
		Screen.fitRoot(gui, self.root)
		local e = Screen.emulated(gui)
		self.canvas.Position = if e then UDim2.fromOffset(e.X / 2, e.Y / 2) else UDim2.fromScale(0.5, 0.5)
	else
		self.canvas.Position = UDim2.fromScale(0.5, 0.5)
	end
	self.scale.Scale = s
	self.canvas.Size = UDim2.fromOffset(math.floor(v.X / s), math.floor(h / s))
end

-- ─────────────────────────────────────────────────────────────────────
function DeskShop:_build()
	local canvas = self.canvas

	local shell = frame(canvas, "Shell", PANEL, 0.04)
	shell.AnchorPoint = Vector2.new(0.5, 0.5)
	shell.Position = UDim2.fromScale(0.5, 0.5)
	shell.Size = UDim2.new(1, -120, 1, -90)
	shell.ClipsDescendants = true
	-- OCT6 SHOP B: the "B" panel: navy grid, 4 px near-black outline
	ShopKit.gridPanel(shell, 0.02)

	-- ── banner: what this is, and the one number that matters ──
	local bannerWrap = frame(shell, "BannerWrap", nil, 1)
	bannerWrap.Size = UDim2.new(1, -28, 0, ShopKit.BANNER_H)
	bannerWrap.Position = UDim2.fromOffset(14, 14)
	local banner, bankVal, bannerSub = ShopKit.banner(
		bannerWrap, "THE DESK SHOP", "SHARED BANK",
		"Shop money and quota money are the same money."
	)
	self.bankValue = bankVal
	self.bannerSub = bannerSub

	-- OCT6 SHOP B: the tape runs this shop's own stock, and the tab bar
	-- filters the three sections (ALL / SHADY / CLEAN / FOR THE FLOOR)
	do
		local entries = {}
		for _, item in ipairs(Config.SHOP_ITEMS or {}) do
			table.insert(entries, ShopKit.tickerEntry(tostring(item.name or item.id), tostring(item.id)))
		end
		ShopKit.setTicker(banner, entries)
		self.tabB = "ALL"
		ShopKit.tabs(banner, {
			{ id = "ALL", label = "ALL" },
			{ id = "SHADY", label = "SHADY" },
			{ id = "CLEAN", label = "CLEAN" },
			{ id = "FOR_THE_FLOOR", label = "FOR THE FLOOR", icon = "robux" },
		}, function(id)
			self.tabB = id
			self:_applyTabB()
		end)
	end

	-- ── the clock ──
	-- Its own box beside the banner rather than inside it: the banner is
	-- about money and this is about time, and a player glancing for one must
	-- not have to read past the other.
	-- OCT6 SHOP B: an LED readout like the wallet (black box, grey label,
	-- white digits; red and a red edge in the last URGENT_AT seconds)
	local clockBox = frame(shell, "Clock", LED_BG, 0)
	clockBox.AnchorPoint = Vector2.new(1, 0)
	clockBox.Position = UDim2.new(1, -14, 0, 18)
	clockBox.Size = UDim2.new(0, 132, 0, ShopKit.BANNER_H - 8)
	local cc = Instance.new("UICorner")
	cc.CornerRadius = UDim.new(0.08, 0)
	cc.Parent = clockBox
	self.clockStroke = stroke(clockBox, OUTLINE, 4, 0)

	local ck = label(clockBox, 14, "CLOSES IN", FAINT, FACE.MED)
	ck.Size = UDim2.fromScale(0.86, 0.2)
	ck.Position = UDim2.fromScale(0.07, 0.12)
	local cv = label(clockBox, 30, "—", INK, FACE.NUM)
	cv.RichText = false
	cv.Size = UDim2.fromScale(0.86, 0.4)
	cv.Position = UDim2.fromScale(0.07, 0.36)
	local glow = Instance.new("UIStroke")
	glow.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	glow.Color = INK
	glow.Thickness = 2
	glow.Transparency = 0.82
	glow.Parent = cv
	self.clockValue = cv

	bannerWrap.Size = UDim2.new(1, -28 - 132 - 10, 0, ShopKit.BANNER_H)

	-- ── S4: a visible way out ──
	-- It only closed on Escape, which a phone and a pad do not have. Same
	-- ghost pill as the terminal's CLOSE; "ESC   CLOSE" / "B   CLOSE" /
	-- "CLOSE" by device, and a 44 px pad on touch. Closing never skips the
	-- phase (see the Escape handler).
	local CLOSE_W = 128
	local closeBtn = Theme.pill(shell, "ghost", "CLOSE")
	closeBtn.Name = "S4_Close"
	closeBtn.AnchorPoint = Vector2.new(1, 0.5)
	closeBtn.Size = UDim2.fromOffset(CLOSE_W, 44)
	closeBtn.Position = UDim2.new(1, -14 - 132 - 10, 0, 14 + ShopKit.BANNER_H / 2)
	closeBtn.TextColor3 = INK
	closeBtn.ZIndex = 45
	Theme.maxSize(closeBtn, 18, 14)
	closeBtn.MouseButton1Click:Connect(function() self:_setVisible(false) end)
	InputHints.bindText(closeBtn, "CLOSE", "CLOSE", true)
	InputHints.hitPad(closeBtn, function() self:_setVisible(false) end)
	self.closeBtn = closeBtn
	bannerWrap.Size = UDim2.new(1, -28 - 132 - 10 - CLOSE_W - 10, 0, ShopKit.BANNER_H)

	-- ── the log: who spent the shared money on what ──
	-- OCT6 SHOP B: an LED box, like the wallet
	local logBox = frame(shell, "Log", LED_BG, 0.05)
	logBox.AnchorPoint = Vector2.new(0.5, 1)
	logBox.Size = UDim2.new(1, -28, 0, 22 + LOG_ROWS * 20)
	logBox.Position = UDim2.new(0.5, 0, 1, -14)
	corner(logBox, 8)
	stroke(logBox, OUTLINE, 3, 0)

	local lk = label(logBox, 14, "ON THE FIRM'S TAB", FAINT, FACE.MED)
	lk.Size = UDim2.new(1, -20, 0, 17)
	lk.Position = UDim2.fromOffset(10, 4)

	self.logRows = {}
	for i = 1, LOG_ROWS do
		local r = label(logBox, 14, "", FAINT, FACE.BODY)
		r.Size = UDim2.new(1, -20, 0, 19)
		r.Position = UDim2.fromOffset(10, 22 + (i - 1) * 20)
		self.logRows[i] = r
	end

	-- ── the items ──
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Items"
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.CanvasSize = UDim2.new()
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ScrollBarThickness = 3
	scroll.ScrollBarImageColor3 = GOLD_DEEP
	scroll.ScrollBarImageTransparency = 0.3
	scroll.Position = UDim2.fromOffset(14, 14 + ShopKit.BANNER_H + 14)
	scroll.Size = UDim2.new(1, -28, 1, -(14 + ShopKit.BANNER_H + 14) - (22 + LOG_ROWS * 20) - 28)
	scroll.Parent = shell
	self.scroll = scroll
	self._scrollHome = { pos = scroll.Position, size = scroll.Size }

	self:_buildBail(shell)

	local outer = Instance.new("UIListLayout")
	outer.FillDirection = Enum.FillDirection.Vertical
	outer.Padding = UDim.new(0, 16)
	outer.SortOrder = Enum.SortOrder.LayoutOrder
	outer.Parent = scroll

	self.grids = {} :: { UIGridLayout }

	--[[
		Two sections, and the order is a design statement: SHADY first.

		DESIGN.md §7 splits the shop into shady and clean, and the shady half
		is the interesting one — it is the half that trades Heat for edge and
		the reason the shop is a decision rather than a vending machine. The
		clean half is currently six locked no-ops, and leading with six locked
		cards would make the room look broken.
	]]
	local function section(title: string, sub: string?): Frame
		local wrap = frame(scroll, "Sec_" .. title, nil, 1)
		wrap.Size = UDim2.new(1, 0, 0, 0)
		wrap.AutomaticSize = Enum.AutomaticSize.Y
		wrap.LayoutOrder = (title == "SHADY") and 1 or 2

		local inner = Instance.new("UIListLayout")
		inner.FillDirection = Enum.FillDirection.Vertical
		inner.Padding = UDim.new(0, 10)
		inner.SortOrder = Enum.SortOrder.LayoutOrder
		inner.Parent = wrap

		local head = ShopKit.sectionHeader(wrap, title, sub)
		head.LayoutOrder = 1

		local holder = frame(wrap, "Grid", nil, 1)
		holder.Size = UDim2.new(1, 0, 0, 0)
		holder.AutomaticSize = Enum.AutomaticSize.Y
		holder.LayoutOrder = 2

		local grid = Instance.new("UIGridLayout")
		grid.CellSize = UDim2.fromOffset(ShopKit.CARD_MIN_W, ShopKit.CARD_H)
		grid.CellPadding = UDim2.fromOffset(12, 12)
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.Parent = holder
		table.insert(self.grids, grid)

		return holder
	end

	local shady = section("SHADY", "Costs Heat as well as money")
	local clean = section("CLEAN", "No Heat. No questions asked either")

	for i, item in ipairs(Config.SHOP_ITEMS) do
		local id = tostring(item.id)
		local isShady = tostring(item.cat) == "shady"
		local live = Config.shopItemLive(id)

		-- Heat is part of the price, so it is stated where the price is. The
		-- amount comes from Config.HEAT_SOURCES, not from the item, because
		-- Heat owns those numbers and an item row restating them would drift.
		local heatAmt = 0
		if item.heat and typeof(Config.HEAT_SOURCES) == "table" then
			heatAmt = tonumber(Config.HEAT_SOURCES[item.heat]) or 0
		end

		local note
		if not live then
			note = "Not stocked yet"
		elseif heatAmt > 0 and item.heatRelief then
			note = ("−%d Heat, then +%d"):format(item.heatRelief, heatAmt)
		elseif heatAmt > 0 then
			note = ("+%d Heat"):format(heatAmt)
		elseif item.consumable then
			note = ("One use"):format()
		else
			note = "Permanent, this run"
		end
		-- OCT6 DESK SHOP: COFFEE / SECOND_MONITOR say when and where (HOW_TO_USE.ITEM)
		do
			local how = live and typeof(Config.HOW_TO_USE) == "table" and typeof(Config.HOW_TO_USE.ITEM) == "table"
				and Config.HOW_TO_USE.ITEM[id]
			if typeof(how) == "table" and typeof(how.text) == "string" and heatAmt <= 0 then
				note = how.text
			end
		end

		local card, set = ShopKit.card(isShady and shady or clean, {
			id = id,
			title = tostring(item.name or id),
			desc = tostring(item.desc or ""),
			note = note,
			eyebrow = isShady and "SHADY" or "CLEAN",
			kind = nil,
			currency = "BANK",
			value = Format.money(item.cost or 0),
			state = if live then nil else "SOON",  -- not `live and nil or`: that is always "SOON"
			onClick = function()
				if self.buyHandler then self.buyHandler(id) end
			end,
		})
		card.LayoutOrder = i
		self.cards[id] = {
			set = set,
			cost = tonumber(item.cost) or 0,
			consumable = item.consumable == true,
			live = live,
			-- kept so _paint can put the stock in front of it and take it
			-- away again when the last use is spent
			note = note,
			-- "One use" reads wrong next to a count ("Holding 3 · One use");
			-- the heat-bearing notes do not
			plainNote = live and heatAmt <= 0,
		}
	end

	self:_layoutGrids()
end

--[[
	POST BAIL (L1a, 2026-10-04: B18). The HUD's bail card sits under this
	panel during SHOP, and "somebody is in the cell" is exactly when the
	shared Bank is being spent, so the row lives here too: a red-edged strip
	under the banner, only while somebody is in custody, pushing the items
	down by its height. It draws HUDPanel:bailView() — the same data as the
	HUD card, so the two never disagree — and a click goes back through
	HUDPanel:postBail() (setBailHandler).

	The strip is offset-placed like its siblings on this logical canvas;
	everything inside it is Scale.
]]
local BAIL_ROW_H = 58

function DeskShop:_buildBail(shell: Frame)
	local row = frame(shell, "Bail", FIELD, 0.15)
	row.Size = UDim2.new(1, -28, 0, BAIL_ROW_H)
	row.Position = UDim2.fromOffset(14, 14 + ShopKit.BANNER_H + 10)
	row.Visible = false
	row.ZIndex = 2
	corner(row, 10)
	stroke(row, DOWN, 1.5, 0)
	self.bailRow = row

	local function txt(size: number, colour: Color3, f: Font, x: number, y: number, w: number, h: number): TextLabel
		local t = label(row, size, "", colour, f)
		t.Position = UDim2.fromScale(x, y)
		t.Size = UDim2.fromScale(w, h)
		t.ZIndex = 3
		return t
	end
	-- left: who (red caption, white name), then the time left
	local cap = txt(14, DOWN, FACE.MED, 0.02, 0.08, 0.3, 0.38)
	cap.Text = ShopKit.track("IN CUSTODY")
	self.bailName = txt(18, INK, FACE.BOLD, 0.02, 0.46, 0.36, 0.46)
	self.bailTime = txt(16, INK, FACE.NUM, 0.22, 0.08, 0.16, 0.38)
	self.bailTime.TextXAlignment = Enum.TextXAlignment.Right
	-- middle: the price, the currency on the caption (gold), the value white
	local pc = txt(14, ACCENT, FACE.MED, 0.41, 0.08, 0.24, 0.38)
	pc.Text = ShopKit.track("BAIL · SHARED BANK")
	self.bailPrice = txt(18, INK, FACE.NUM, 0.41, 0.46, 0.24, 0.46)
	-- right: the one thing to press, or why you cannot
	local btn = Theme.button(row, "primary", "POST BAIL", 8)
	btn.Name = "PostBail"
	btn.AnchorPoint = Vector2.new(1, 0.5)
	btn.Position = UDim2.fromScale(0.985, 0.5)
	btn.Size = UDim2.fromScale(0.3, 0.68)
	btn.ZIndex = 3
	if btn:IsA("TextButton") then
		btn.TextScaled = false
		btn.TextSize = 16
	end
	btn.MouseButton1Click:Connect(function()
		if self._bailEnabled and self.bailHandler then self.bailHandler() end
	end)
	self.bailBtn = btn
	self._bailEnabled = true
	self.bailSelf = txt(16, INK, FACE.BODY, 0.67, 0.08, 0.315, 0.84)
	self.bailSelf.TextXAlignment = Enum.TextXAlignment.Right
	self.bailSelf.Text = "A teammate has to post it."
	self.bailSelf.Visible = false
	-- a refusal replaces the price line for as long as the HUD shows it
	self._bailView = nil
end

function DeskShop:setBailHandler(fn: () -> ())
	self.bailHandler = fn
end

-- `view` is HUDPanel:bailView() (nil = the cell is empty). Called every
-- frame by HUD.client while the shop is open; only real changes are written.
function DeskShop:setBail(view: any)
	local row = self.bailRow
	if not row then return end
	local show = typeof(view) == "table"
	if row.Visible ~= show then
		row.Visible = show
		local home = self._scrollHome
		if show then
			local push = BAIL_ROW_H + 10
			self.scroll.Position = home.pos + UDim2.fromOffset(0, push)
			self.scroll.Size = home.size - UDim2.fromOffset(0, push)
		else
			self.scroll.Position = home.pos
			self.scroll.Size = home.size
		end
	end
	if not show then return end
	local function set(lbl: TextLabel, v: string)
		if lbl.Text ~= v then lbl.Text = v end
	end
	set(self.bailName, tostring(view.name or ""))
	set(self.bailTime, tostring(view.time or ""))
	set(self.bailPrice, if view.status then tostring(view.status) else tostring(view.price or "—"))
	self.bailPrice.TextColor3 = if view.status then DOWN else INK
	self.bailPrice.FontFace = if view.status then FACE.BODY else FACE.NUM
	self.bailPrice.TextSize = if view.status then 14 else 18
	local inside = view.inside == true
	self.bailBtn.Visible = not inside
	self.bailSelf.Visible = inside
	if self.bailBtn:IsA("TextButton") then set(self.bailBtn, tostring(view.caption or "POST BAIL")) end
	local enabled = view.enabled == true
	if enabled ~= self._bailEnabled then
		self._bailEnabled = enabled
		Theme.setEnabled(self.bailBtn, enabled)
	end
end

function DeskShop:_layoutGrids()
	local w = self.scroll and self.scroll.AbsoluteSize.X or 0
	-- AbsoluteSize is a frame behind on the very first build, so fall back to
	-- the canvas width rather than sizing a grid from zero.
	if w <= 1 then
		w = math.max((self.canvas.AbsoluteSize.X - 148), 600)
	end
	local avail = w - 6
	local cols = (avail >= 1020) and 3 or ((avail >= 700) and 2 or 1)
	local pad = 12
	local cell = math.floor((avail - (pad * (cols - 1))) / cols)
	local size = UDim2.fromOffset(math.max(ShopKit.CARD_MIN_W, cell), ShopKit.CARD_H)
	for _, g in ipairs(self.grids) do
		g.CellSize = size
	end
end

-- ─────────────────────────────────────────────────────────────────────
-- state in
-- ─────────────────────────────────────────────────────────────────────
function DeskShop:setBuyHandler(fn: (string) -> ())
	self.buyHandler = fn
end

function DeskShop:_setVisible(v: boolean)
	if self.open == v then return end
	self.open = v
	self.root.Visible = v
	if self.onVisible then
		local ok, err = pcall(self.onVisible, v)
		if not ok then warn("[DeskShop] onVisible: " .. tostring(err)) end
	end
	-- S4: B closes on a pad, and the pad's selection starts on the first card
	if v then
		ContextActionService:BindActionAtPriority("BS_S4_DeskShopBack", function(_, st)
			if st ~= Enum.UserInputState.Begin then return Enum.ContextActionResult.Pass end
			self:_setVisible(false)
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.ButtonB)
		InputHints.focus(self.root, function() return InputHints.firstButton(self.scroll) end)
	else
		ContextActionService:UnbindAction("BS_S4_DeskShopBack")
		InputHints.unfocus(self.root)
	end
	if v then
		self:_layoutGrids()
		self:_paint()
		self.root.BackgroundTransparency = 1
		TweenService:Create(self.root, TweenInfo.new(0.18), { BackgroundTransparency = 0.06 }):Play()
	end
end

--[[
	Phase in. The shop opens on SHOP and closes on everything else, including
	the terminal phases — a run that has collapsed must not leave a shop
	panel over the summary.

	`payload.secondsLeft` is used when the server sends it and the phase
	duration is used when it does not, because every payload in this client is
	read defensively: a field going missing has to make the UI less specific,
	never make it wrong. A clock that silently counts the wrong phase length
	is worse than no clock.
]]
function DeskShop:setPhase(phase: string?, payload: any?)
	self.phase = phase
	local p = (typeof(payload) == "table") and payload or {}

	if typeof(p.bank) == "number" then
		self.bank = p.bank
	end

	if phase == Config.PHASE.SHOP then
		local secs = tonumber(p.secondsLeft) or tonumber(p.duration)
			or tonumber(Config.PHASE_DURATION and Config.PHASE_DURATION.SHOP) or 75
		self.secondsLeft = secs
		self.log = {}
		self:_setVisible(true)
		-- OPEN_TRADE, not "OPEN": Config.UI_SOUNDS has no OPEN key and a missing
		-- key plays nothing, which reads as "no sound was implemented".
		Sfx.play("OPEN_TRADE")
	else
		self.secondsLeft = 0
		self:_setVisible(false)
	end
	self:_paint()
end

--[[
	`ShopUpdate` from the server: inventory, bank, phase, and — when somebody
	bought something — who and what.

	The purchase line is the reason this screen exists in a co-op game. Four
	players spend ONE balance and, until now, the only way to find out that a
	teammate had spent 45,000 on a pump kit was to notice the Bank was
	smaller. That is how a shared-money game turns into an argument.
]]
function DeskShop:onShopUpdate(payload: any)
	local p = (typeof(payload) == "table") and payload or {}

	if typeof(p.bank) == "number" then self.bank = p.bank end

	-- Only a payload that CARRIES an inventory replaces it. Shop:handleRequest
	-- answers a refused request with { kind = "error", message, bank, phase }
	-- and no inventory at all, and clearing on that wiped the stock count off
	-- every card until the next purchase.
	if typeof(p.inventory) == "table" then
		table.clear(self.inventory)
		for _, row in ipairs(p.inventory) do
			if typeof(row) == "table" and typeof(row.id) == "string" then
				self.inventory[row.id] = row
			end
		end
	end

	if p.kind == "purchase" and typeof(p.who) == "string" then
		--[[
			`payload.heat` is the item's Heat SOURCE KEY (a string like
			"INSIDER_TIP"), not an amount — Shop:_broadcast forwards
			`item.heat` verbatim and that field indexes
			Config.HEAT_SOURCES. `tonumber` on it is nil, so the first
			version of this line silently dropped the Heat off every log
			entry: the purchase appeared, the cost that got the party
			arrested did not.

			Resolved through HEAT_SOURCES for the same reason the card does
			it: Heat owns those numbers and anything restating them drifts.
		]]
		local heat = tonumber(p.heat) or 0
		if heat == 0 and typeof(p.heat) == "string" and typeof(Config.HEAT_SOURCES) == "table" then
			heat = tonumber(Config.HEAT_SOURCES[p.heat]) or 0
		end
		local line = ("%s bought %s — %s"):format(
			tostring(p.who), tostring(p.itemName or p.itemId), Format.money(tonumber(p.cost) or 0))
		if heat > 0 then
			line = ("%s  (+%d Heat)"):format(line, heat)
		end
		table.insert(self.log, 1, line)
		while #self.log > LOG_ROWS do table.remove(self.log) end
		if self.open then Sfx.play("PURCHASE") end
	elseif p.kind == "reset" then
		self.log = {}
	end

	self:_paint()
end

--[[
	Tick, from whoever owns the heartbeat. Only the clock moves, and it only
	repaints on a whole-second change — this used to be the shape of a bug in
	this project's wall boards, where a per-frame repaint of a label that
	changes once a second was most of the client's script time.
]]
function DeskShop:tick(dt: number)
	if not self.open then return end
	if self.secondsLeft <= 0 then return end
	local before = math.ceil(self.secondsLeft)
	self.secondsLeft = math.max(self.secondsLeft - dt, 0)
	local after = math.ceil(self.secondsLeft)
	if after ~= before then
		self:_paintClock()
	end
end

-- ─────────────────────────────────────────────────────────────────────
function DeskShop:_paintClock()
	local s = math.max(math.ceil(self.secondsLeft), 0)
	self.clockValue.Text = ("%d:%02d"):format(math.floor(s / 60), s % 60)
	local urgent = s <= URGENT_AT and s > 0
	self.clockValue.TextColor3 = urgent and DOWN or INK
	self.clockStroke.Color = urgent and DOWN or OUTLINE -- OCT6 SHOP B: dark LED edge
	self.clockStroke.Transparency = 0
end

function DeskShop:_paint()
	self.bankValue.Text = Format.money(self.bank)
	self:_paintClock()

	for i = 1, LOG_ROWS do
		local row = self.logRows[i]
		local line = self.log[i]
		row.Text = line or ""
		-- The newest line is white; older ones fade back. The list is short
		-- enough that a timestamp would be noise.
		row.TextColor3 = (i == 1) and INK or FAINT
		row.TextTransparency = (i == 1) and 0 or math.min(0.15 * i, 0.5)
	end
	if #self.log == 0 then
		self.logRows[1].Text = "Nobody has spent anything yet."
		self.logRows[1].TextColor3 = FAINT
	end

	for id, c in pairs(self.cards) do
		if not c.live then
			c.set(nil, "SOON", true)
		else
			local owned = self.inventory[id]
			if owned and not c.consumable then
				c.set(nil, "OWNED", true)
			else
				--[[
					A consumable you already hold is STILL buyable, because
					Shop:purchase adds uses rather than refusing. So it never
					goes to OWNED — that would be a lie — and affordability is
					the only thing that locks it.

					What the firm is holding goes on the note line, in front
					of what the note already said, with the count in white:
					"Holding 3 · +14 Heat". Stock is shared like the Bank
					(Shop's header), so this is the party's drawer, not yours.
					`uses` comes off every ShopUpdate, and Shop drops the row
					when the last use is spent, which puts the plain note back.
				]]
				local note: string = c.note or ""
				local held = 0
				if c.consumable and owned then
					held = math.max(math.floor(tonumber(owned.uses) or 0), 0)
				end
				if held > 0 then
					local tail = c.plainNote and "One use each" or note
					note = ("Holding %s · %s"):format(ShopKit.ink(tostring(held)), tail)
				end
				c.set(nil, nil, self.bank < c.cost, note)
			end
		end
	end
end

function DeskShop:setVisible(v: boolean)
	self:_setVisible(v)
end

function DeskShop:isOpen(): boolean
	return self.open
end

function DeskShop:destroy()
	if self.viewConn then self.viewConn:Disconnect() end
	for _, cn in ipairs(self.screenConns or {}) do cn:Disconnect() end -- MOBILE HUD (2026-10-14)
	if self.escConn then self.escConn:Disconnect() end
	if current == self then current = nil end
	self.root:Destroy()
end

--[[
	M1 (2026-10-05): FOR THE FLOOR — the floor-wide Robux moments (A ROUND
	FOR THE FLOOR, MAKE IT RAIN, THE BAND) sold here too, in the SHOP phase,
	when everyone is together and nobody is trading (MONETIZATION_PLAN Q5).
	A third section under SHADY and CLEAN, the same cards and chips. It
	spends ROBUX, never the shared Bank: the section says so, and the cards
	go through `onBuy` (client/MoneyMoments prompts the product), never
	through the Bank's buyHandler. Its cards are kept apart from self.cards
	so _paint's Bank logic never touches them; `paintRobux` repaints them.
	Called once by client/MoneyMoments; a second call is ignored.
]]
function DeskShop:addRobuxSection(rows: { any }, priceOf: (any) -> string, onBuy: (string) -> ())
	if self.robuxCards or not self.scroll then return end
	self.robuxCards = {}
	local wrap = frame(self.scroll, "Sec_FOR_THE_FLOOR", nil, 1)
	wrap.Size = UDim2.new(1, 0, 0, 0)
	wrap.AutomaticSize = Enum.AutomaticSize.Y
	wrap.LayoutOrder = 3
	local inner = Instance.new("UIListLayout")
	inner.FillDirection = Enum.FillDirection.Vertical
	inner.Padding = UDim.new(0, 10)
	inner.SortOrder = Enum.SortOrder.LayoutOrder
	inner.Parent = wrap
	local head = ShopKit.sectionHeader(wrap, "FOR THE FLOOR", "Robux. Not the Bank. Everyone sees who paid")
	head.LayoutOrder = 1
	local holder = frame(wrap, "Grid", nil, 1)
	holder.Size = UDim2.new(1, 0, 0, 0)
	holder.AutomaticSize = Enum.AutomaticSize.Y
	holder.LayoutOrder = 2
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(ShopKit.CARD_MIN_W, ShopKit.CARD_H)
	grid.CellPadding = UDim2.fromOffset(12, 12)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = holder
	table.insert(self.grids, grid)
	for i, r in ipairs(rows) do
		local sku = tostring(r.sku)
		local card, set = ShopKit.card(holder, {
			id = sku,
			title = tostring(r.name or sku),
			desc = tostring(r.desc or ""),
			note = typeof(r.note) == "string" and r.note or nil,
			eyebrow = "REPEATABLE",
			currency = "R$",
			value = priceOf(r),
			state = if Config.robuxOnSale(r) then "BUY" else "SOON",
			onClick = function() onBuy(sku) end,
		})
		card.LayoutOrder = i
		self.robuxCards[sku] = { set = set, row = r }
	end
	self:_layoutGrids()
	self:_applyTabB() -- OCT6 SHOP B: a section added under an open tab obeys it
end

-- OCT6 SHOP B: the tab bar in the banner shows one section, or ALL of them
function DeskShop:_applyTabB()
	local tab = self.tabB or "ALL"
	for _, w in ipairs(self.scroll and self.scroll:GetChildren() or {}) do
		if w:IsA("Frame") and string.sub(w.Name, 1, 4) == "Sec_" then
			w.Visible = tab == "ALL" or w.Name == ("Sec_" .. tab)
		end
	end
	if self.scroll then self.scroll.CanvasPosition = Vector2.zero end
end

-- M1: `full` = the floor's moment queue is full (the cards say NOT YET).
function DeskShop:paintRobux(priceOf: (any) -> string, full: boolean?)
	for _, c in pairs(self.robuxCards or {}) do
		local onSale = Config.robuxOnSale(c.row)
		c.set(priceOf(c.row), if onSale and not (full and c.row.sku ~= "PROD_ROUND") then "BUY" else "SOON", false)
	end
end

return DeskShop
