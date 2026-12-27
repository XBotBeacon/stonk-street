--!strict
--[[
	Payday (client) — V8 (2026-10-09): the end-of-run PAYCHECK, shown over
	the menu once per run. The owner picked the mock (docs/mockups/
	payout_v1.html): "build".

	  ┌ DAY 7 OF 7 · THE BELL RANG                     Final bank $1,079,400 ┐
	  │ CASHED OUT                                     Last quota  $867,000  │
	  │ ▬▬▬▬▬▬▬ (one pill per day: green passed, red the one that sank it)   │
	  │ ┌ THE WORK ─────────── YOU · NAME ┐  MULTIPLIERS                     │
	  │ │ [7] Days survived      +$17,500 │  [×1.25] Broker                  │
	  │ │ [✓] Beat the Margin…    +$3,000 │  [×1.6 ] Made it to the bell     │
	  │ │ [✕] Clean hands        +$2,000  │  [×1.1 ] Nobody went bust        │
	  │ │ Subtotal               $33,996  │                                  │
	  │ └─────────────────────────────────┘                                  │
	  │ [ YOUR PAY  $33,996 × 1.25 × 1.6 × 1.1                  +$74,791 ]   │
	  │ [ Cash $52,797 → $127,588 · Next rank … ▬▬▬   (Menu) (Run it back) ] │
	  └──────────────────────────────────────────────────────────────────────┘

	The sheet comes from Services/Payday: the "Payday" remote at the end of
	a run (single place / Studio), or the profile's `lastPay` after the
	teleport back to the menu place. Shown once: closing it tells the server
	(`profile.paydaySeen`). A Studio / dev-tainted run's sheet says NOT PAID.

	Lines tick in one by one (a click each), the multipliers stamp, the
	total counts up. Logical px on the menu's 760-tall canvas (its UIScale
	does the rest), like every other menu screen.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Format = require(Shared:WaitForChild("Format")) :: any
local Remotes = require(Shared:WaitForChild("Remotes")) :: any
local Rules = require(Shared:WaitForChild("RetentionRules")) :: any
local Theme = require(script.Parent:WaitForChild("Theme")) :: any
local Screen = require(script.Parent:WaitForChild("Screen")) :: any -- REAL DEVICE (2026-10-21): the host's canvas + the bleed
local InputHints = require(script.Parent:WaitForChild("InputHints")) :: any
local PromptGate = require(script.Parent:WaitForChild("PromptGate")) :: any -- PRELIVE (2026-10-22): the one prompt switch
local okSfx, Sfx = pcall(function() return require(script.Parent:WaitForChild("Sfx", 5) :: ModuleScript) end)

local Payday = {}

local V8 = Theme.V8
local WHITE = Color3.new(1, 1, 1)
local NAVY = V8.NAVY_INK
local GREEN = Color3.fromRGB(94, 242, 154)
local DEEP_GREEN = Color3.fromRGB(22, 154, 78)
local RED = Color3.fromRGB(255, 107, 107)
local SOFT, MUTE, SEL = V8.SOFT, V8.MUTE, Color3.fromRGB(159, 210, 255)
local HEAVY: Font = Theme.FACE.TONE_X
local BOLD: Font = Theme.FACE.TONE_B
local BODY: Font = Theme.FACE.TONE_M
local MONO = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Bold)
local LOGO = Font.fromEnum(Enum.Font.LuckiestGuy)

local function frame(parent: Instance, name: string, colour: Color3?, alpha: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.BackgroundColor3 = colour or WHITE
	f.BackgroundTransparency = if colour then (alpha or 0) else 1
	f.Parent = parent
	return f
end

local function corner(g: Instance, px: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, px)
	c.Parent = g
end

local function text(parent: Instance, name: string, size: number, str: string, colour: Color3?, face: Font?): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.BorderSizePixel = 0
	t.FontFace = face or BOLD
	t.TextSize = size
	t.TextColor3 = colour or WHITE
	t.Text = str
	t.RichText = true
	t.TextWrapped = false
	t.TextTruncate = Enum.TextTruncate.AtEnd
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextYAlignment = Enum.TextYAlignment.Center
	t.Parent = parent
	return t
end

local function spaced(s: string): string
	local out = {}
	for _, c in utf8.codes(s) do
		table.insert(out, utf8.char(c))
		table.insert(out, "\u{2009}")
	end
	return table.concat(out)
end

local function money(n: number): string
	local s = Format.money(math.abs(n))
	return (if n < 0 then "−" else "+") .. s
end

local function click()
	if okSfx and Sfx and (Sfx :: any).play then pcall((Sfx :: any).play, "CLICK") end
end

local function multText(x: number): string
	local s = string.format("%.2f", x)
	s = string.gsub(s, "0+$", "")
	s = string.gsub(s, "%.$", "")
	return "×" .. s
end

-- ─────────────────────────────────────────────────────────────────────
-- the sheet
-- ─────────────────────────────────────────────────────────────────────
local function build(menu: any, sheet: any, onClose: (string) -> ()): Frame
	local root = menu.root
	local W = math.min((menu.canvasW or 1300) - 80, 1120)
	-- PHONE (2026-10-11): clear a landscape notch on both sides
	if menu.compact then W = math.min(W, (menu.canvasW or 1300) - 32 - 2 * (menu.safeX or 0)) end
	--[[
		IPAD PORTRAIT (2026-10-11, measured): an 820x1180 iPad is 528 logical
		wide, so the sheet was 448 and every line of THE WORK was cut to
		"Days…" (113 px of text per row). Below the phone's sheet width it is
		laid out at that width and shrunk to fit instead (iPad points are
		physically large: ~11-12 px type there reads like 13-14 on a phone).
		Desktop and compact sheets are never narrower than this.
	]]
	local SHEET_MIN_W = 840
	local fitK = 1
	if not menu.compact and W < SHEET_MIN_W then
		fitK = math.max(W, 1) / SHEET_MIN_W
		W = SHEET_MIN_W
	end
	local overlay = frame(root, "Payday", Color3.fromRGB(5, 8, 15), 0.25)
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.ZIndex = 60
	overlay.Active = true
	--[[
		REAL DEVICE (2026-10-21), her phone (19.png): "too dark, with the menu
		and other UI showing through", and cut short at the left. It now
		stands alone: its own gui with everything else switched off behind it
		(the host, below) over the blurred office, in the menu's own navy
		fade (lighter at the top), painted past every screen edge.
	]]
	overlay.BackgroundColor3 = Color3.fromRGB(10, 18, 34)
	overlay.BackgroundTransparency = 0
	do
		local g = Instance.new("UIGradient")
		g.Name = "Fade"
		g.Rotation = 90
		g.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.34), NumberSequenceKeypoint.new(0.6, 0.2), NumberSequenceKeypoint.new(1, 0.1),
		})
		g.Parent = overlay
	end
	Screen.fullBleed(overlay)

	local sheetF = frame(overlay, "Sheet")
	sheetF.AnchorPoint = Vector2.new(0.5, 0.5)
	sheetF.Position = UDim2.new(0.5, 0, 0.5, math.floor((menu.topInset or 0) / 2))
	sheetF.Size = UDim2.fromOffset(W, 664)
	--[[
		PHONE (2026-10-11, seen in Studio): the sheet is 664 logical tall and
		a 390-tall phone has ~360 under Roblox's strip, so the title and the
		kicker sat above the top of the screen and the buttons below the
		bottom. Shrinking it to fit put the type at 7 px. On a compact menu
		it scrolls instead, starting at its title.
	]]
	if menu.compact then
		local top = menu.topInset or 0
		local sc = Instance.new("ScrollingFrame")
		sc.Name = "Scroll"
		sc.BackgroundTransparency = 1
		sc.BorderSizePixel = 0
		sc.Position = UDim2.fromOffset(0, top)
		sc.Size = UDim2.new(1, 0, 1, -top)
		sc.CanvasSize = UDim2.fromOffset(0, 664 + 52 + 36)   -- + the second foot row
		sc.ScrollingDirection = Enum.ScrollingDirection.Y
		sc.ScrollBarThickness = 4
		sc.ScrollBarImageColor3 = Color3.fromRGB(159, 210, 255)
		sc.ScrollBarImageTransparency = 0.5
		sc.ZIndex = 61
		sc.Parent = overlay
		sheetF.Parent = sc
		sheetF.Size = UDim2.fromOffset(W, 664 + 52)
		-- (REAL DEVICE 2026-10-21: no darker override any more; nothing is
		-- behind the sheet now, see the host)
		sheetF.AnchorPoint = Vector2.new(0.5, 0)
		sheetF.Position = UDim2.new(0.5, 0, 0, 22)
	end
	sheetF.ZIndex = 61
	local pop = Instance.new("UIScale")
	pop.Scale = 0.96 * fitK
	pop.Parent = sheetF
	TweenService:Create(pop, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = fitK }):Play()

	-- ── the ending ──
	local survived = sheet.survived == true
	local day, cap = tonumber(sheet.day) or 0, math.max(tonumber(sheet.dayCap) or 0, 1)
	local kicker = if survived then ("DAY %d OF %d · THE BELL RANG"):format(day, cap)
		else ("DAY %d OF %d · QUOTA MISSED BY %s"):format(day, cap, Format.money(tonumber(sheet.shortfall) or 0))
	local k = text(sheetF, "Kicker", 15, spaced(kicker), if survived then SEL else RED, HEAVY)
	k.Size = UDim2.new(0.7, 0, 0, 18)
	local title = text(sheetF, "Title", 52, if survived
		then ('CASHED <font color="#%s">OUT</font>'):format(V8.GOLD:ToHex()) else "THE FIRM COLLAPSED", WHITE, LOGO)
	title.Position = UDim2.fromOffset(0, 20)
	title.Size = UDim2.new(0.75, 0, 0, 54)
	local meta = text(sheetF, "Meta", 15, ("Final bank <b>%s</b>\n%s %s"):format(Format.money(tonumber(sheet.finalBank) or 0),
		if survived then "Last quota" else "Quota", Format.money(tonumber(sheet.quota) or 0)), SOFT, BOLD)
	meta.TextXAlignment = Enum.TextXAlignment.Right
	meta.TextYAlignment = Enum.TextYAlignment.Bottom
	meta.AnchorPoint = Vector2.new(1, 0)
	meta.Position = UDim2.new(1, 0, 0, 22)
	meta.Size = UDim2.new(0.3, 0, 0, 48)
	if sheet.paid == false then
		-- REAL DEVICE (2026-10-21): the pill sat on the title's last word
		-- (19.png). Sized to its words (not 250), 12 px type, 8 px higher:
		-- it clears "COLLAPSED" and the Final bank line by 6+ px
		local tag = frame(sheetF, "NotPaid", Color3.fromRGB(58, 70, 104), 0)
		tag.AnchorPoint = Vector2.new(1, 0)
		tag.Position = UDim2.new(1, 0, 0, -10)
		tag.Size = UDim2.fromOffset(0, 22)
		tag.AutomaticSize = Enum.AutomaticSize.X
		corner(tag, 8)
		local tp = Instance.new("UIPadding")
		tp.PaddingLeft, tp.PaddingRight = UDim.new(0, 12), UDim.new(0, 12)
		tp.Parent = tag
		local tt = text(tag, "Text", 12, spaced("STUDIO RUN · NOT PAID"), WHITE, HEAVY)
		tt.Size = UDim2.fromScale(0, 1)
		tt.AutomaticSize = Enum.AutomaticSize.X
		tt.TextTruncate = Enum.TextTruncate.None
		tt.TextXAlignment = Enum.TextXAlignment.Center
	end

	-- the day strip
	local strip = frame(sheetF, "Days")
	strip.Position = UDim2.fromOffset(0, 84)
	strip.Size = UDim2.new(1, 0, 0, 10)
	local lay = Instance.new("UIListLayout")
	lay.FillDirection = Enum.FillDirection.Horizontal
	lay.Padding = UDim.new(0, 6)
	lay.Parent = strip
	local passed = tonumber(sheet.daysSurvived) or 0
	for i = 1, cap do
		local col, alpha = Color3.fromRGB(34, 184, 98), 0
		if i > passed then
			if not survived and i == day then col = Color3.fromRGB(205, 70, 70) else col, alpha = Color3.new(0, 0, 0), 0.6 end
		end
		local pill = frame(strip, "D" .. i, col, alpha)
		pill.Size = UDim2.new(1 / cap, -6 + 6 / cap, 1, 0)
		corner(pill, 99)
	end

	-- ── the work (left) ──
	local LEFT = math.floor(W * 0.58)
	local work = Instance.new("Frame")
	work.Name = "Work"
	work.BorderSizePixel = 0
	work.Position = UDim2.fromOffset(0, 108)
	work.Size = UDim2.fromOffset(LEFT, 392)
	work.Parent = sheetF
	local wf = Theme.slab(work, "panel", 16)
	local lbl = text(wf, "Label", 14, spaced("THE WORK"), MUTE, HEAVY)
	lbl.Position = UDim2.fromOffset(18, 10)
	lbl.Size = UDim2.new(0.5, -18, 0, 20)
	local who = text(wf, "Who", 14, spaced("YOU · " .. string.upper(tostring(menu.playerName or sheet.player or ""))), MUTE, HEAVY)
	who.AnchorPoint = Vector2.new(1, 0)
	who.Position = UDim2.new(1, -18, 0, 10)
	who.Size = UDim2.new(0.5, -18, 0, 20)
	who.TextXAlignment = Enum.TextXAlignment.Right

	local rows: { GuiObject } = {}
	local lines = typeof(sheet.lines) == "table" and sheet.lines or {}
	local rowH = math.clamp(math.floor(300 / math.max(#lines, 1)), 34, 42)
	for i, l in ipairs(lines) do
		local r = frame(wf, "Line" .. i)
		r.Position = UDim2.fromOffset(18, 36 + (i - 1) * rowH)
		r.Size = UDim2.new(1, -36, 0, rowH)
		if i > 1 then
			local rule = frame(r, "Rule", WHITE, 0.94)
			rule.Size = UDim2.new(1, 0, 0, 1)
		end
		local ok = l.ok == true
		local kind = tostring(l.kind or "bonus")
		local tile = frame(r, "Tick", WHITE, 0)
		tile.AnchorPoint = Vector2.new(0, 0.5)
		tile.Position = UDim2.new(0, 0, 0.5, 0)
		tile.Size = UDim2.fromOffset(24, 24)
		corner(tile, 7)
		local g = Instance.new("UIGradient")
		g.Rotation = 90
		g.Parent = tile
		local glyph = if kind == "base" then tostring(l.icon or "") elseif kind == "neg" then "−" elseif ok then "✓" else "✕"
		local glyphColour = WHITE
		if kind == "base" then
			g.Color = V8.seq("navy")
		elseif kind == "neg" then
			g.Color = ColorSequence.new(Color3.fromRGB(255, 139, 139), Color3.fromRGB(195, 59, 59))
			glyphColour = Color3.fromRGB(58, 11, 11)
		elseif ok then
			g.Color = ColorSequence.new(GREEN, Color3.fromRGB(34, 184, 98))
			glyphColour = Color3.fromRGB(6, 56, 28)
		else
			tile.BackgroundTransparency = 0.92
			g.Enabled = false
			glyphColour = MUTE
		end
		local gl = text(tile, "Glyph", 14, glyph, glyphColour, HEAVY)
		gl.RichText = false
		gl.Size = UDim2.fromScale(1, 1)
		gl.TextXAlignment = Enum.TextXAlignment.Center
		local live = ok or kind == "base"
		local t = text(r, "Text", 16, tostring(l.text or ""), if live then WHITE else MUTE, HEAVY)
		t.RichText = false
		t.Position = UDim2.new(0, 36, 0, 2)
		t.Size = UDim2.new(1, -150, 0.5, 0)
		local d = text(r, "Detail", 14, tostring(l.detail or ""), if live then SOFT else MUTE, BODY)
		d.RichText = false
		d.Position = UDim2.new(0, 36, 0.5, -1)
		d.Size = UDim2.new(1, -150, 0.5, 0)
		local cash = tonumber(l.cash) or 0
		local v = text(r, "Value", 16, money(cash), if kind == "neg" then RED elseif live then GREEN else MUTE, MONO)
		v.RichText = false
		v.AnchorPoint = Vector2.new(1, 0)
		v.Position = UDim2.new(1, 0, 0, 0)
		v.Size = UDim2.new(0, 110, 1, 0)
		v.TextXAlignment = Enum.TextXAlignment.Right
		if not live and kind ~= "base" then
			-- a strike through what was missed
			local s = frame(v, "Strike", MUTE, 0.2)
			s.AnchorPoint = Vector2.new(1, 0.5)
			s.Position = UDim2.new(1, 0, 0.5, 0)
			s.Size = UDim2.fromOffset(math.max(#money(cash) * 9, 30), 2)
		end
		r.Visible = false
		table.insert(rows, r)
	end
	local sub = frame(wf, "Subtotal")
	sub.AnchorPoint = Vector2.new(0, 1)
	sub.Position = UDim2.new(0, 18, 1, -10)
	sub.Size = UDim2.new(1, -36, 0, 30)
	local subRule = frame(sub, "Rule", WHITE, 0.86)
	subRule.Size = UDim2.new(1, 0, 0, 1)
	local st = text(sub, "Label", 15, "Subtotal", SOFT, HEAVY)
	st.Size = UDim2.new(0.5, 0, 1, 0)
	local sv = text(sub, "Value", 17, Format.money(tonumber(sheet.subtotal) or 0), WHITE, MONO)
	sv.AnchorPoint = Vector2.new(1, 0)
	sv.Position = UDim2.new(1, 0, 0, 0)
	sv.Size = UDim2.new(0.5, 0, 1, 0)
	sv.TextXAlignment = Enum.TextXAlignment.Right
	sub.Visible = false

	-- ── the multipliers (right) ──
	local mx = LEFT + 22 -- REAL DEVICE (2026-10-21): 16 -> 22, the two columns crowded
	local ml = text(sheetF, "MultLabel", 14, spaced("MULTIPLIERS"), MUTE, HEAVY)
	ml.Position = UDim2.fromOffset(mx, 110)
	ml.Size = UDim2.fromOffset(W - mx, 20)
	local stamps: { GuiObject } = {}
	for i, m in ipairs(typeof(sheet.mults) == "table" and sheet.mults or {}) do
		local ok = m.ok == true
		local row = frame(sheetF, "Mult" .. i, WHITE, if ok then 0.94 else 0.97)
		row.Position = UDim2.fromOffset(mx, 136 + (i - 1) * 68)
		row.Size = UDim2.fromOffset(W - mx, 60)
		corner(row, 12)
		local edge = Instance.new("UIStroke")
		edge.Color = WHITE
		edge.Transparency = 0.92
		edge.Parent = row
		local chip = Instance.new("Frame")
		chip.Name = "X"
		chip.BorderSizePixel = 0
		chip.AnchorPoint = Vector2.new(0, 0.5)
		chip.Position = UDim2.new(0, 12, 0.5, 0)
		chip.Size = UDim2.fromOffset(70, 38)
		chip.Parent = row
		local cf = Theme.slab(chip, if ok then "active" else "panel", 9)
		if not ok then cf.BackgroundTransparency = 0.8 end
		local cx = text(cf, "Text", 18, multText(tonumber(m.x) or 1), if ok then V8.activeInk() else MUTE, MONO)
		cx.RichText = false
		cx.Size = UDim2.fromScale(1, 1)
		cx.TextXAlignment = Enum.TextXAlignment.Center
		local mt = text(row, "Text", 16, tostring(m.text or ""), if ok then WHITE else MUTE, HEAVY)
		mt.RichText = false
		mt.Position = UDim2.new(0, 96, 0, 9)
		mt.Size = UDim2.new(1, -106, 0, 20)
		local md = text(row, "Detail", 14, tostring(m.detail or ""), if ok then SOFT else MUTE, BODY)
		md.RichText = false
		md.Position = UDim2.new(0, 96, 0, 30)
		md.Size = UDim2.new(1, -106, 0, 18)
		row.Visible = false
		table.insert(stamps, row)
	end

	-- ── the total: a white key ──
	local totalB = Instance.new("Frame")
	totalB.Name = "Total"
	totalB.BorderSizePixel = 0
	totalB.Position = UDim2.fromOffset(0, 514)
	totalB.Size = UDim2.new(1, 0, 0, 76)
	totalB.Parent = sheetF
	local tf = Theme.slab(totalB, "active", 16, 3)
	if V8.STYLE ~= "A" then
		local g = tf:FindFirstChild("SlabFill")
		if g and g:IsA("UIGradient") then g.Color = V8.ACTIVE.A[1] end
	end
	local yl = text(tf, "Label", 15, spaced("YOUR PAY"), NAVY, HEAVY)
	yl.Position = UDim2.fromOffset(22, 14)
	yl.Size = UDim2.new(0.5, 0, 0, 20)
	local eq = text(tf, "Equation", 14, tostring(sheet.equation or ""), Color3.fromRGB(90, 103, 136), MONO)
	eq.RichText = false
	eq.Position = UDim2.fromOffset(22, 38)
	eq.Size = UDim2.new(0.6, 0, 0, 20)
	local total = math.max(math.floor(tonumber(sheet.total) or 0), 0)
	local tv = text(tf, "Value", 40, "", NAVY, MONO)
	tv.AnchorPoint = Vector2.new(1, 0)
	tv.Position = UDim2.new(1, -22, 0, 0)
	tv.Size = UDim2.new(0.45, 0, 1, 0)
	tv.TextXAlignment = Enum.TextXAlignment.Right
	local function showTotal(n: number)
		tv.Text = ('<font color="#%s">+</font>%s'):format(DEEP_GREEN:ToHex(), Format.money(n))
	end
	showTotal(0)
	totalB.Visible = false

	-- ── the foot: wallet, rank, buttons ──
	local foot = Instance.new("Frame")
	foot.Name = "Foot"
	foot.BorderSizePixel = 0
	foot.Position = UDim2.fromOffset(0, 604)
	foot.Size = UDim2.new(1, 0, 0, 60)
	foot.Parent = sheetF
	local ff = Theme.slab(foot, "panel", 14)
	local before = tonumber(sheet.cashBefore)
	local after = tonumber(sheet.cashAfter)
	local walletText = if before and after
		then ("Cash <b>%s → %s</b>"):format(Format.money(before), Format.money(after))
		elseif sheet.paid == false then "Not paid: a Studio run"
		else ("Cash <b>+%s</b>"):format(Format.money(total))
	local wallet = text(ff, "Wallet", 16, walletText, SOFT, BOLD)
	wallet.Position = UDim2.fromOffset(20, 0)
	wallet.Size = UDim2.new(0.34, 0, 1, 0)
	-- the next rank, from the profile the menu holds
	local stats = (typeof(menu.profile) == "table" and typeof(menu.profile.stats) == "table") and menu.profile.stats or {}
	local _, _, nextRank = Rules.rankFor(Config.CAREER_RANKS, stats)
	local rk = text(ff, "Rank", 15, "", SOFT, BOLD)
	rk.Position = UDim2.new(0.36, 0, 0, 8)
	rk.Size = UDim2.new(0.3, 0, 0, 22)
	local track = frame(ff, "Track", Color3.new(0, 0, 0), 0.6)
	track.Position = UDim2.new(0.36, 0, 0, 36)
	track.Size = UDim2.new(0.3, 0, 0, 10)
	corner(track, 99)
	local fill = frame(track, "Fill", WHITE, 0)
	corner(fill, 99)
	local fg = Instance.new("UIGradient")
	fg.Rotation = 90
	fg.Color = V8.barSeq()
	fg.Parent = fill
	if nextRank then
		local days = tonumber(stats.daysSurvived) or 0
		local nd = math.max(tonumber(nextRank.days) or 1, 1)
		rk.Text = ("Next rank: %s · %d of %d days"):format(tostring(nextRank.name), math.min(days, nd), nd)
		fill.Size = UDim2.fromScale(math.clamp(days / nd, 0, 1), 1)
	else
		rk.Text = "Top of the ladder"
		fill.Size = UDim2.fromScale(1, 1)
	end

	local function button(name: string, label: string, fillKind: string, x: number, w: number, action: string)
		local b = Instance.new("TextButton")
		b.Name = name
		b.Text = ""
		b.AutoButtonColor = false
		b.BorderSizePixel = 0
		b.AnchorPoint = Vector2.new(1, 0.5)
		b.Position = UDim2.new(1, x, 0.5, 0)
		b.Size = UDim2.fromOffset(w, 44)
		b.Parent = ff
		local bf = Theme.slab(b, fillKind, 12)
		Theme.slabPress(b, bf)
		local bl = text(bf, "Label", 17, label, WHITE, HEAVY)
		bl.RichText = false
		bl.Size = UDim2.fromScale(1, 1)
		bl.TextXAlignment = Enum.TextXAlignment.Center
		if okSfx and Sfx and (Sfx :: any).attach then pcall((Sfx :: any).attach, b) end
		b.MouseButton1Click:Connect(function() onClose(action) end)
		return b
	end
	local again = button("Again", "Run it back", "green", -14, 150, "again")
	local back = button("Menu", "Menu", "navy", -176, 100, "menu")
	--[[
		PHONE (2026-10-11, measured): on a 667 phone the sheet is ~690 wide,
		the two keys take the right 290 of the foot, and "Next rank: Vice
		President · 14 of 25 days" was cut to "Vice Presiden…" under them.
		Compact gives the foot a second row: wallet and rank on the first,
		the keys on the second (the sheet scrolls anyway).
	]]
	if menu.compact then
		foot.Size = UDim2.new(1, 0, 0, 112)
		wallet.Size = UDim2.new(0.46, 0, 0, 56)
		rk.Position = UDim2.new(0.5, 0, 0, 8)
		rk.Size = UDim2.new(0.5, -20, 0, 22)
		track.Position = UDim2.new(0.5, 0, 0, 36)
		track.Size = UDim2.new(0.5, -20, 0, 10)
		again.Position = UDim2.new(1, -14, 1, -32)
		back.Position = UDim2.new(1, -176, 1, -32)
	end
	foot.Visible = false

	-- ── the reveal: lines, subtotal, stamps, total, foot ──
	task.spawn(function()
		task.wait(0.35)
		for _, r in ipairs(rows) do
			if not overlay.Parent then return end
			r.Visible = true
			click()
			task.wait(0.14)
		end
		sub.Visible = true
		task.wait(0.25)
		for _, s in ipairs(stamps) do
			if not overlay.Parent then return end
			s.Visible = true
			local u = Instance.new("UIScale")
			u.Scale = 1.15
			u.Parent = s
			TweenService:Create(u, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			click()
			task.wait(0.22)
		end
		totalB.Visible = true
		local t0, dur = os.clock(), 1.1
		while overlay.Parent and os.clock() - t0 < dur do
			local a = (os.clock() - t0) / dur
			showTotal(math.floor(total * (1 - (1 - a) ^ 3)))
			task.wait()
		end
		showTotal(total)
		if okSfx and Sfx and (Sfx :: any).play then pcall((Sfx :: any).play, "PURCHASE") end
		foot.Visible = true
	end)

	return overlay
end

-- a made-up sheet in the real shape (the mock's ending A), for probes:
-- the menu gui's BS_ShowScreen = "PAYDAY" (or "PAYDAY:LOST") opens it
function Payday.sample(lost: boolean?): any
	if lost then
		return { v = 1, at = os.time(), paid = false, survived = false, day = 4, dayCap = 10, daysSurvived = 3,
			finalBank = 141_800, quota = 180_000, shortfall = 38_200, difficulty = "SHARK", partySize = 1,
			lines = {
				{ id = "days", icon = "3", text = "Days survived", detail = "3 × $2,500. Day 4 does not count.", cash = 7_500, ok = true, kind = "base" },
				{ id = "over", icon = "%", text = "Over the quota", detail = "Nothing left over on the last day", cash = 0, ok = false, kind = "base" },
				{ id = "boss", icon = "+", text = "Beat the Margin Call", detail = "Day 2.", cash = 3_000, ok = true, kind = "bonus" },
				{ id = "hot", icon = "+", text = "Ran hot, stayed free", detail = "Beacon was arrested.", cash = 2_000, ok = false, kind = "bonus" },
				{ id = "side", icon = "+", text = "Side job: Close a x50 trade in profit", detail = "Personal. 0 of 1.", cash = 1_500, ok = false, kind = "bonus" },
				{ id = "clean", icon = "+", text = "Clean hands", detail = "Personal. Your Heat reached 88%.", cash = 2_000, ok = false, kind = "bonus" },
				{ id = "legal", icon = "−", text = "Legal fees", detail = "Arrested on day 3. The lawyer bills you, not the firm.", cash = -2_000, ok = true, kind = "neg" },
			},
			subtotal = 8_500,
			mults = {
				{ id = "difficulty", text = "SHARK", detail = "Difficulty", x = 1.75, ok = true },
				{ id = "bell", text = "Made it to the bell", detail = "The firm folded on day 4", x = 1.6, ok = false },
				{ id = "nobust", text = "Nobody went bust", detail = "Beacon was liquidated", x = 1.1, ok = false },
			},
			total = 14_875, equation = "$8,500 × 1.75" }
	end
	return { v = 1, at = os.time(), paid = true, survived = true, day = 7, dayCap = 7, daysSurvived = 7,
		finalBank = 1_079_400, quota = 867_000, shortfall = 0, difficulty = "BROKER", partySize = 4,
		cashBefore = 52_797, cashAfter = 127_588,
		lines = {
			{ id = "days", icon = "7", text = "Days survived", detail = "7 × $2,500", cash = 17_500, ok = true, kind = "base" },
			{ id = "over", icon = "%", text = "Over the quota", detail = "4% of $212,400 left over on the last day", cash = 8_496, ok = true, kind = "base" },
			{ id = "boss", icon = "+", text = "Beat the Margin Call", detail = "Day 5.", cash = 3_000, ok = true, kind = "bonus" },
			{ id = "hot", icon = "+", text = "Ran hot, stayed free", detail = "Heat reached 74%. Nobody was arrested.", cash = 2_000, ok = true, kind = "bonus" },
			{ id = "side", icon = "+", text = "Side job: Rub the bull for luck", detail = "Personal. Done.", cash = 1_500, ok = true, kind = "bonus" },
			{ id = "clean", icon = "+", text = "Clean hands", detail = "Personal. Your Heat reached 81%.", cash = 2_000, ok = false, kind = "bonus" },
			{ id = "mvp", icon = "+", text = "Best trader on the floor", detail = "Personal. Most profit closed: $402,100.", cash = 1_500, ok = true, kind = "bonus" },
		},
		subtotal = 33_996,
		mults = {
			{ id = "difficulty", text = "BROKER", detail = "Difficulty", x = 1.25, ok = true },
			{ id = "bell", text = "Made it to the bell", detail = "Survived every day of the run", x = 1.6, ok = true },
			{ id = "nobust", text = "Nobody went bust", detail = "No one was liquidated", x = 1.1, ok = true },
		},
		total = 74_791, equation = "$33,996 × 1.25 × 1.6 × 1.1" }
end

-- ─────────────────────────────────────────────────────────────────────
-- THE HOST (REAL DEVICE, 2026-10-21)
-- ─────────────────────────────────────────────────────────────────────
--[[
	Her phone: THE FIRM COLLAPSED came ~18 s after the collapse (it waited for
	the menu, which waits for the COLLAPSE card's 20 s; live it also waits for
	the teleport back), and the menu and the HUD showed through it. Now the
	sheet has its own ScreenGui, BS_Payday, over everything, laid out on the
	menu's 760-tall canvas rules (the menu's own user scale when there is a
	menu), and while it is up every other gui in PlayerGui is switched off
	(and kept off if something switches it back on), prompts are off and the
	office is blurred. Closing it puts each gui back as its owner last wanted
	it. Shown Config.PAYDAY_SCREEN.DELAY (2 s) after the server hands the sheet
	over, in the GAME place too (HUD.client), so it no longer waits for the
	menu or the teleport.
]]
local KEEP = {
	BS_Payday = true, BS_DevPanel = true, BS_SaveStatus = true, BS_SaveStatusStrip = true,
	S4_ProbeFull = true, S4_ProbeSafe = true, BS_Loading = true,
	-- PRELIVE (2026-10-22): the lift card (Travel.client, DisplayOrder 1000)
	-- was held off under a paycheck still up at "return", so BACK TO THE
	-- LOBBY never showed in that case
	BS_Travel = true,
}
-- PRELIVE (2026-10-22): the cards whose PromptGate key says whether they are
-- still open (see cover(false))
local GATED = { BS_Showroom = "showroom", BS_Vending = "vending" }

--[[
	PRELIVE (2026-10-22): A PAYCHECK CLOSED IN GAME IS NOT SHOWN AGAIN IN THE
	MENU. Closing it after the return handoff could not write `seen` (the
	GAME server no longer writes that profile), so the MENU showed the same
	sheet once more. The client now remembers the closed sheet's `at` in a
	teleport setting (TeleportService:SetTeleportSetting, client-side, kept
	across teleports in one session); the MENU skips that sheet and tells its
	own server it was seen. A show, never a pay: Cash was paid once, in GAME.
]]
local SEEN_SETTING = "BS_PaydaySeenAt"
local function closedAt(): number?
	local ok, v = pcall(function()
		return game:GetService("TeleportService"):GetTeleportSetting(SEEN_SETTING)
	end)
	return if ok then tonumber(v) else nil
end
local function rememberClosed(at: number)
	if at <= 0 then return end
	pcall(function()
		game:GetService("TeleportService"):SetTeleportSetting(SEEN_SETTING, at)
	end)
end
local function tellSeen()
	task.spawn(function()
		pcall(function()
			Remotes.fn("PartyQuery"):InvokeServer({ action = "profile.paydaySeen" })
		end)
	end)
end

local host: any = nil
local function getHost(menu: any?): any
	if host and host.gui.Parent then
		host.menu = menu or host.menu
		return host
	end
	local pg = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "BS_Payday"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 95 -- over the menu (90)
	gui.Enabled = false
	gui.Parent = pg
	local canvas = Instance.new("Frame")
	canvas.Name = "Canvas"
	canvas.BackgroundTransparency = 1
	canvas.BorderSizePixel = 0
	canvas.AnchorPoint = Vector2.new(0.5, 0.5)
	canvas.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = canvas
	local h: any = { gui = gui, root = canvas, uiScale = scale, menu = menu }
	function h.fit()
		Screen.screenSpace(gui)
		local vp = Screen.viewport(gui)
		local m = h.menu
		local user = if m then math.clamp(tonumber(m.userScale) or 1, 0.75, 1.5) else 1
		local fit = math.clamp(vp.Y / 760, 0.75, 2.0)
		local compact = vp.Y < Screen.SHORT_AT_PX
		local ins = InputHints.safeInsets()
		local esx = if Screen.emulated(gui) then tonumber(pg:GetAttribute("BS_EmulateSafeX")) else nil
		local l, r = ins.left, ins.right
		if esx then l, r = math.max(l, esx), math.max(r, esx) end
		if compact then
			-- the menu's PHONE rule (Menu._applyCanvas): never under 0.92
			local roomy = (vp.X - l - r - 20) / 716
			fit = math.max(fit, 0.92, math.min(1.0, roomy))
		elseif vp.X >= vp.Y and vp.X / fit >= 1000 and vp.X / fit < 1200 then
			fit = math.max(vp.X / 1200, 0.75)
		end
		local k = fit * user
		local w, hh = math.floor(vp.X / k), math.floor(vp.Y / k)
		scale.Scale = k
		canvas.Size = UDim2.fromOffset(w, hh)
		local e = Screen.emulated(gui)
		canvas.Position = if e then UDim2.fromOffset(e.X / 2 - Screen.guiOrigin(gui).X, e.Y / 2 - Screen.guiOrigin(gui).Y) else UDim2.fromScale(0.5, 0.5) -- REAL DEVICE (2026-10-21): from the TRUE corner
		h.canvasW, h.canvasH, h.compact = w, hh, compact
		h.safeX = math.floor(math.max(l, r) / k + 0.5)
		h.topInset = math.floor(Screen.topInset() / k)
		h.playerName = if m and m.playerName then m.playerName else game:GetService("Players").LocalPlayer.DisplayName
		h.profile = if m then m.profile else nil
	end
	h.fit()
	Screen.onChanged(gui, function()
		h.fit()
	end)

	-- everything else off while the sheet is up; each gui's owner's last
	-- wish is kept and put back on close
	local wants: { [ScreenGui]: boolean } = {}
	local conns: { RBXScriptConnection } = {}
	local blur: BlurEffect? = nil
	local function hold(g: Instance)
		if not g:IsA("ScreenGui") or KEEP[g.Name] or wants[g] ~= nil then return end
		local sg = g :: ScreenGui
		wants[sg] = sg.Enabled
		sg.Enabled = false
		table.insert(conns, sg:GetPropertyChangedSignal("Enabled"):Connect(function()
			if sg.Enabled and h.showing then
				wants[sg] = true
				task.defer(function()
					if h.showing then sg.Enabled = false end
				end)
			end
		end))
	end
	function h.cover(on: boolean)
		h.showing = on
		if on then
			for _, g in ipairs(pg:GetChildren()) do
				hold(g)
			end
			table.insert(conns, pg.ChildAdded:Connect(hold))
			PromptGate.hold("payday") -- PRELIVE (2026-10-22): ref-counted, never "put back what it was"
			if not blur or not blur.Parent then
				local b = Instance.new("BlurEffect")
				b.Name = "BS_PaydayBlur"
				b.Size = 18
				b.Parent = game:GetService("Lighting")
				blur = b
			end
			h.fit()
			gui.Enabled = true
		else
			gui.Enabled = false
			for _, c in ipairs(conns) do
				c:Disconnect()
			end
			table.clear(conns)
			local menuWanted = h.menu and h.menu.gui and wants[h.menu.gui] == true
			for g, want in pairs(wants) do
				-- PRELIVE (2026-10-22): a card its owner closed UNDER the sheet
				-- (THE SHOWROOM's walk-away, the vending panel) was switched off
				-- while already held off, so no signal said so and it came back
				-- as a dead card. Its PromptGate key is the owner's word: a key
				-- no longer held means the card is closed.
				local key = GATED[g.Name]
				if want and key and not PromptGate.isHeld(key) then want = false end
				if g.Parent then g.Enabled = want end
			end
			table.clear(wants)
			-- an owner that switched a gui OFF while it was held (it was off
			-- already, so no signal said so): the menu (it hides the HUD when
			-- it comes up at LOBBY) re-applies its own rule, and the hotbar's
			-- rule (Hotbar.client: off in the menu, the tutorial, a preview)
			if menuWanted then
				pcall(function() h.menu:setVisible(true) end)
			end
			local lp = game:GetService("Players").LocalPlayer
			local bar = pg:FindFirstChild("BS_Hotbar")
			if bar and bar:IsA("ScreenGui") and (lp:GetAttribute("BS_InMenu") == true
				or lp:GetAttribute("BS_Tutorial") == true or lp:GetAttribute("BS_InPreview") == true) then
				bar.Enabled = false
			end
			PromptGate.release("payday")
			if blur then
				blur:Destroy()
				blur = nil
			end
		end
	end
	host = h
	return h
end

local function delaySecs(): number
	local P = (Config :: any).PAYDAY_SCREEN
	return tonumber(P and P.DELAY) or 2
end

-- ─────────────────────────────────────────────────────────────────────
-- install: wait for a sheet, show it, once
-- ─────────────────────────────────────────────────────────────────────
--[[
	`menu` is the MENU place's menu (nil in the GAME place: HUD.client calls
	installStandalone). A sheet from the "Payday" remote shows DELAY seconds
	after it lands, wherever you are; one from the profile (after the
	teleport back) shows once the menu is up, as before.
]]
function Payday.install(menu: any?)
	local pending: any = nil
	local showing: Frame? = nil
	local shownAt: { [number]: boolean } = {}
	if menu then menu.playerName = game:GetService("Players").LocalPlayer.DisplayName end

	local function tryShow(now: boolean?)
		if showing and not showing.Parent then showing = nil end
		if showing or not pending then return end
		if not now and not (menu and menu.gui and menu.gui.Enabled) then return end
		local sheet = pending
		pending = nil
		shownAt[tonumber(sheet.at) or 0] = true
		local h = getHost(menu)
		h.cover(true)
		local ok, overlay = pcall(build, h, sheet, function(action: string)
			if showing then showing:Destroy() end
			showing = nil
			h.cover(false)
			if sheet.paid ~= false then
				rememberClosed(tonumber(sheet.at) or 0) -- PRELIVE (2026-10-22)
				tellSeen()
			end
			if action == "again" and menu then
				if (tonumber(sheet.partySize) or 1) <= 1 and menu.screens and menu.screens.SOLO then
					menu:show("SOLO")
				else
					menu:_fire("goPlay")
				end
			end
		end)
		if ok then
			showing = overlay
		else
			h.cover(false)
			warn("[Payday] " .. tostring(overlay))
		end
	end
	if menu then
		menu.showPayday = function(_self: any, sheet: any) -- for probes and the dev panel
			pending = sheet
			tryShow(true)
		end
	end
	Payday.showNow = function(sheet: any) -- probes (UiCorners / FullBleed)
		pending = sheet
		tryShow(true)
	end
	Payday.close = function()
		if showing then showing:Destroy() end
		showing = nil
		if host then host.cover(false) end
	end
	-- FLAKES (2026-10-22): the test harness's reset between suites (Studio probe,
	-- shared/CameraBeat "reset"). A suite that ends a run sends a sheet that shows
	-- DELAY s later and covers every gui, the next suite's new ones included (the
	-- UiCorners fixtures were switched off under it). Drops a pending sheet too, so
	-- its delayed show finds nothing. Says what it dropped.
	Payday.dismissAll = function(): { string }
		local out = {}
		if pending then table.insert(out, "a paycheck pending") end
		if showing and showing.Parent then table.insert(out, "a paycheck open") end
		pending = nil
		Payday.close()
		return out
	end

	local function offer(sheet: any, fromRemote: boolean?)
		if typeof(sheet) ~= "table" or sheet.seen == true then return end
		local at = tonumber(sheet.at) or 0
		if shownAt[at] then return end
		-- PRELIVE (2026-10-22): already closed in GAME (see closedAt): this
		-- server is told, the sheet is not shown twice
		if at > 0 and closedAt() == at and sheet.paid ~= false then
			shownAt[at] = true
			tellSeen()
			return
		end
		-- only a recent one: an old unseen sheet from weeks ago is not news
		if at > 0 and os.time() - at > 6 * 3600 then return end
		pending = sheet
		if fromRemote then
			task.delay(delaySecs(), function()
				tryShow(true)
			end)
		else
			tryShow()
		end
	end

	Remotes.get("Payday").OnClientEvent:Connect(function(sheet)
		offer(sheet, true)
	end)

	if menu then
		local origSetProfile = menu.setProfile
		menu.setProfile = function(self: any, view: any)
			origSetProfile(self, view)
			if typeof(view) == "table" then offer(view.lastPay) end
		end
		local origSetVisible = menu.setVisible
		menu.setVisible = function(self: any, visible: boolean)
			origSetVisible(self, visible)
			if visible then task.defer(tryShow) end
		end
	end
end

-- REAL DEVICE (2026-10-21): the GAME place has no menu; HUD.client calls this
-- there so the sheet shows 2 s after the run ends instead of after the
-- teleport back
function Payday.installStandalone()
	if (Payday :: any)._standalone then return end
	(Payday :: any)._standalone = true
	Payday.install(nil)
end

return Payday
