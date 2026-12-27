--!strict
--[[
	MenuRetention — S2 (2026-10-05). The menu's half of the reasons to come
	back, drawn INTO the real menu with the menu's own kit (Menu.kit: the same
	lbl / btn / card the rest of the front end is made of) and the shop's own
	ShopKit cards. No new screen, no look-alike:

	  TITLE        a TODAY card beside the four rules: the career rank and
	               what the next one needs, the login streak, today's three
	               challenges (progress, reward, PAID), when they reset.
	  LOBBY        INVITE on the lobby-code panel: SocialService's own invite
	               prompt, carrying "party:CODE" as LaunchData. A friend who
	               joins from it is put in this lobby (Services/Retention).
	  SHOP         JOIN THE GROUP: the lanyard as a normal shop card. Not a
	               member: the chip reads JOIN / FREE and the group's join
	               prompt opens, then the server re-checks. A member: EQUIP.
	  LEADERBOARD  two more tabs, WEEK · SOLO and WEEK · GROUP (this ISO
	               week, UTC), on the same tab row; the row is laid out in
	               Scale now (two rows when narrow).

	Installed once by MenuController (`MenuRetention.install(menu)`), inside a
	pcall: if anything here fails the menu is exactly what it was.
	All Cash shown is persistent CASH. Text: white values, grey labels only.
]]

local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config) :: any
local Format = require(Shared.Format)
local Remotes = require(Shared.Remotes)
local Rules = require(Shared:WaitForChild("RetentionRules")) :: any

local ShopKit = require(script.Parent:WaitForChild("ShopKit")) :: any
local Theme = require(script.Parent:WaitForChild("Theme")) :: any -- OCT6 POLISH: the slab style
local Sfx = require(script.Parent:WaitForChild("Sfx")) :: any

local MenuRetention = {}

local player = Players.LocalPlayer

local function now(): number
	local ok, t = pcall(function() return Workspace:GetServerTimeNow() end)
	return if ok and typeof(t) == "number" then t else os.time()
end

local function hm(seconds: number): string
	local h = math.floor(seconds / 3600)
	local m = math.floor((seconds % 3600) / 60)
	return ("%dH %02dM"):format(h, m)
end

-- ─────────────────────────────────────────────────────────────────────
-- TODAY (the title screen)
--
-- OCT6 POLISH (2026-10-07). The owner: "the bottom half of the title
-- screen looks super ugly" (a flat outline box, tiny letter-spaced grey
-- labels, values floating with big gaps, "11 days and $81K to\ngo.").
-- Three chunky cards in the menu's one style (Theme.slab):
--
--   CAREER   a mini staff badge: the rank in a gold pill, NEXT: rank, a
--            progress bar, what is left. The whole card opens CAREER.
--   STREAK   a flame, DAY n, today's and tomorrow's login Cash.
--   THREE    TODAY'S THREE as three challenge stickers: the task, a
--            progress bar with n / target, the reward (+$ or PAID).
--
-- Built into `menu.titleToday` (Menu's title screen lays the row out);
-- everything inside is Scale against the card. Grey only on the small
-- labels; every value is white (or gold / green on its pill).
-- ─────────────────────────────────────────────────────────────────────
local OUT = Color3.fromRGB(5, 8, 26)
local WHITE = Color3.new(1, 1, 1)
local GREY = Color3.fromRGB(150, 168, 204)      -- small labels only
local GOLD = Color3.fromRGB(245, 197, 66)
local CASHG = Color3.fromRGB(46, 180, 86)
local STICKER_WHITE = Color3.fromRGB(232, 238, 248)
local JEWELS = { Color3.fromRGB(40, 92, 170), Color3.fromRGB(98, 66, 158), Color3.fromRGB(36, 120, 80) }
local CHUNK = Font.fromEnum(Enum.Font.FredokaOne)
local BODYB = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)
-- OCT6 TONE (2026-10-07): "too fun, not formal enough, too loud". Builder
-- Sans Bold for headings / values, Medium for the body lines; RobotoMono for
-- the counts. No white sticker rims, no tilt, no candy-green buttons on the
-- title screen: the rows are level, the reward is green text on a dark chip.
CHUNK = (Theme.FACE :: any).TONE_B or Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
BODYB = (Theme.FACE :: any).TONE_M or Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium)
local MONO = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Medium)
local HAIR = Color3.fromRGB(44, 62, 108)        -- the hairline on a navy surface
local MONEY = Color3.fromRGB(110, 206, 140)     -- a reward as text, not a button
GOLD = Color3.fromRGB(226, 186, 96)             -- a muted metallic gold

local function tlabel(parent: Instance, name: string, size: number, str: string, colour: Color3?, face: Font?, strokePx: number?): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.BorderSizePixel = 0
	t.FontFace = face or CHUNK
	t.TextSize = size
	t.TextColor3 = colour or WHITE
	t.Text = str
	t.RichText = true
	t.TextWrapped = false
	t.TextTruncate = Enum.TextTruncate.AtEnd
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextYAlignment = Enum.TextYAlignment.Center
	t.Parent = parent
	if strokePx and strokePx > 0 then Theme.inkStroke(t, strokePx) end
	return t
end

local function box(parent: Instance, name: string, colour: Color3?, alpha: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.BackgroundColor3 = colour or WHITE
	f.BackgroundTransparency = if colour then (alpha or 0) else 1
	f.Parent = parent
	return f
end

local function round(g: Instance, px: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, if px > 8 and px < 100 then 8 else px)   -- OCT6 TONE: 8 px corners
	c.Parent = g
end

local function outline(g: Instance, px: number)
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Color = OUT
	s.Thickness = math.min(px, 1.5)   -- OCT6 TONE: hairlines
	s.Parent = g
	return s
end

local function vgrad(g: Instance, seq: ColorSequence)
	local u = Instance.new("UIGradient")
	u.Rotation = 90
	u.Color = seq
	u.Parent = g
	return u
end

local function hexOf(c: Color3): string return "#" .. c:ToHex() end

-- a grey label then a white value, one line (grey the label, never the value)
local function pair(labelText: string, value: string): string
	local safe = value:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
	return ('<font color="%s">%s</font>  %s'):format(hexOf(GREY), labelText, safe)
end

-- a progress bar: dark track, a fill (gradient), 0..1 via setBar
local function progressBar(parent: Instance, fillA: Color3, fillB: Color3): (Frame, Frame)
	local track = box(parent, "Bar", OUT, 0.45)
	round(track, 3)   -- OCT6 TONE: a slim, square-ish meter, no outline
	local fill = box(track, "Fill", WHITE, 0)
	fill.Size = UDim2.fromScale(0, 1)
	round(fill, 3)
	vgrad(fill, ColorSequence.new(fillA, fillB))
	return track, fill
end

local function setBar(fill: Frame, frac: number)
	local f = math.clamp(frac, 0, 1)
	fill.Size = UDim2.fromScale(f, 1)
	fill.Visible = f > 0.001
end

local function place(g: GuiObject, x: number, y: number, w: number, h: number, ax: number?, ay: number?)
	g.AnchorPoint = Vector2.new(ax or 0, ay or 0)
	g.Position = UDim2.fromScale(x, y)
	g.Size = UDim2.fromScale(w, h)
end

-- ─────────────────────────────────────────────────────────────────────
-- V8 MENU (2026-10-09): the TODAY row as the approved mock draws it.
--
--   [ CAREER            ] [ LOGIN STREAK     ] [ TODAY'S THREE      23h 25m ]
--   [ (o) Associate     ] [ Day 3            ] [ Survive a margin call  +$3K ]
--   [ ▬▬▬▬▬▬░░░░░░░     ] [ Today $2,000 ·…  ] [ ▬▬▬▬░░░░░░             +$2K ]
--   [ Vice President in…] [ Tomorrow $2,500  ] [ ...                         ]
--
-- Three dark-glass panels (Theme.slab "panel"). Small heavy caps for the
-- labels, values white, the rank pill in the V8 "active" look, bars blue
-- (styles A / B) or green (C), the rewards as green gloss keys. Gold
-- nowhere. Same `ui` table as before, so paintToday's callers are unchanged.
-- ─────────────────────────────────────────────────────────────────────
local V8: any = (Theme :: any).V8
local HEAVY: Font = (Theme.FACE :: any).TONE_X or CHUNK

local function caps(s: string): string
	local out = {}
	for _, code in utf8.codes(string.upper(s)) do
		table.insert(out, utf8.char(code))
		table.insert(out, "\u{2009}")
	end
	return table.concat(out)
end

-- a progress bar: a recessed track, a fill (gradient), 0..1 via setBar
local function v8Bar(parent: Instance, seq: ColorSequence): (Frame, Frame)
	local track = box(parent, "Bar", Color3.new(0, 0, 0), 0.62)
	round(track, 999)
	local fill = box(track, "Fill", WHITE, 0)
	fill.Size = UDim2.fromScale(0, 1)
	round(fill, 999)
	vgrad(fill, seq)
	local hi = box(fill, "Hi", WHITE, 0.45)
	hi.Position = UDim2.new(0, 3, 0, 1)
	hi.Size = UDim2.new(1, -6, 0, 1)
	return track, fill
end

local function buildToday(menu: any, K: any): any
	local row = menu.titleToday
	if not row then
		local screen = menu.screens and menu.screens.TITLE
		if not screen then return nil end
		row = K.group(screen, "TodayRow")
		row.Position = UDim2.new(0, 0, 0, 284)
		row.Size = UDim2.new(1, 0, 1, -284)
	end

	local ui: any = { rows = {} }

	--[[
		HOME POLISH (2026-10-11). The owner: "not fleshed out ... gaps". The
		CAREER and LOGIN STREAK panels stopped halfway down and left a bare
		lower half; the three challenges had empty bars and no numbers. Each
		panel now uses its height: CAREER shows the next rank, the bar with
		its percentage, and the two numbers the rank needs; LOGIN STREAK a
		7-day strip (past days lit, today the white key); every challenge bar
		carries its own n / target. Panels are near-opaque glass (0.03, was
		0.12: the see-through read as chalk) and the small caps are a step
		lighter for the same reason.
	]]
	local CAPC = Color3.fromRGB(146, 160, 196)   -- small caps; MUTE was too faint on glass
	local DEEP = 0.03

	-- ── CAREER: the whole panel is a button to the CAREER page ──
	local careerBtn = Instance.new("TextButton")
	careerBtn.Name = "Career"
	careerBtn.AutoButtonColor = false
	careerBtn.BorderSizePixel = 0
	careerBtn.Parent = row
	local cFace = Theme.slab(careerBtn, "panel", 16)
	cFace.BackgroundTransparency = DEEP
	Theme.slabPress(careerBtn, cFace)
	pcall(function() Sfx.attach(careerBtn) end)
	careerBtn.MouseButton1Click:Connect(function()
		if menu.screens and menu.screens.CAREER then menu:show("CAREER") end
	end)
	ui.career = { btn = careerBtn }

	local cCap = tlabel(cFace, "Cap", 14, caps("Career"), CAPC, HEAVY)
	cCap.Position = UDim2.new(0, 18, 0, 16)
	cCap.Size = UDim2.new(1, -60, 0, 18)
	local chev = tlabel(cFace, "Open", 22, "›", V8.SOFT, CHUNK)
	chev.TextXAlignment = Enum.TextXAlignment.Right
	chev.AnchorPoint = Vector2.new(1, 0)
	chev.Position = UDim2.new(1, -16, 0, 10)
	chev.Size = UDim2.new(0, 20, 0, 28)

	-- the rank: a pill in the V8 active look, a small silver medal in it
	local pillBox = box(cFace, "RankPill")
	pillBox.Position = UDim2.new(0, 18, 0, 44)
	pillBox.Size = UDim2.new(0, 140, 0, 36)   -- the width follows the rank (paintToday)
	ui.career.pill = pillBox
	local pFace = Theme.slab(pillBox, if V8.STYLE == "C" then "panel" else "active", 999)
	if V8.STYLE == "C" then pFace.BackgroundTransparency = 0.6 end
	pFace.Size = UDim2.new(1, 0, 1, -2)
	-- RANK PILL (2026-10-11): the white disc here was a stand-in for a rank
	-- medal that has no art yet; the owner: "it's just a circle". The pill is
	-- the word alone until Config.MENU_V8.RANK_MEDALS[rankId] names an image.
	local medal = Instance.new("ImageLabel")
	medal.Name = "Medal"
	medal.BackgroundTransparency = 1
	medal.ScaleType = Enum.ScaleType.Fit
	medal.AnchorPoint = Vector2.new(0, 0.5)
	medal.Position = UDim2.new(0, 6, 0.5, 0)
	medal.Size = UDim2.fromOffset(24, 24)
	medal.Visible = false
	medal.Parent = pFace
	ui.career.medal = medal
	local rank = tlabel(pFace, "Rank", 17, "", if V8.STYLE == "C" then WHITE else V8.activeInk(), HEAVY)
	rank.TextXAlignment = Enum.TextXAlignment.Center
	rank.Position = UDim2.new(0, 14, 0, 0)
	rank.Size = UDim2.new(1, -28, 1, 0)
	ui.career.rank = rank

	-- NEXT  Analyst ............ 38%
	local nextL = tlabel(cFace, "Next", 16, "", WHITE, HEAVY)
	-- the Next row and its bar ride the middle; the stats sit on the floor
	nextL.Position = UDim2.new(0, 18, 0.5, -18)
	nextL.Size = UDim2.new(1, -86, 0, 20)
	ui.career.next = nextL
	local pct = tlabel(cFace, "Pct", 15, "", V8.SOFT, MONO)
	pct.TextXAlignment = Enum.TextXAlignment.Right
	pct.AnchorPoint = Vector2.new(1, 0)
	pct.Position = UDim2.new(1, -18, 0.5, -18)
	pct.Size = UDim2.new(0, 64, 0, 20)
	ui.career.pct = pct
	local track, fill = v8Bar(cFace, V8.barSeq())
	track.Position = UDim2.new(0, 18, 0.5, 10)
	track.Size = UDim2.new(1, -36, 0, 10)
	ui.career.fill = fill
	-- kept for anything that reads it (the sentence is the two stats now)
	local need = tlabel(cFace, "Need", 15, "", V8.SOFT, BODYB)
	need.Visible = false
	ui.career.need = need

	-- the two numbers the next rank asks for, pinned to the bottom
	local function stat(name: string, x: number, w: number): TextLabel
		local holder = box(cFace, name)
		holder.AnchorPoint = Vector2.new(0, 1)
		holder.Position = UDim2.new(x, if x == 0 then 18 else 0, 1, -16)
		holder.Size = UDim2.new(w, if x == 0 then -18 else -18, 0, 44)
		local l = tlabel(holder, "Label", 13, caps(name), CAPC, HEAVY)
		l.Size = UDim2.new(1, 0, 0, 16)
		local v = tlabel(holder, "Value", 17, "", WHITE, HEAVY)
		v.Position = UDim2.new(0, 0, 0, 18)
		v.Size = UDim2.new(1, 0, 0, 26)
		return v
	end
	ui.career.days = stat("Days", 0, 0.4)
	ui.career.cash = stat("Earned", 0.4, 0.6)

	-- ── LOGIN STREAK ──
	local streakF = box(row, "Streak")
	local sFace = Theme.slab(streakF, "panel", 16)
	sFace.BackgroundTransparency = DEEP
	local sCap = tlabel(sFace, "Cap", 14, caps("Login streak"), CAPC, HEAVY)
	sCap.Position = UDim2.new(0, 18, 0, 16)
	sCap.Size = UDim2.new(1, -36, 0, 18)
	local day = tlabel(sFace, "Day", 34, "", WHITE, HEAVY)
	day.Position = UDim2.new(0, 18, 0, 40)
	day.Size = UDim2.new(1, -36, 0, 40)

	-- the week: seven pips, Scale across the panel
	local strip = box(sFace, "Week")
	strip.AnchorPoint = Vector2.new(0, 0.5)
	strip.Position = UDim2.new(0, 18, 0.5, 8)
	strip.Size = UDim2.new(1, -36, 0, 34)
	local pips = {}
	for d = 1, 7 do
		local pip = box(strip, "D" .. d)
		pip.Position = UDim2.new((d - 1) / 7, 2, 0, 0)
		pip.Size = UDim2.new(1 / 7, -4, 1, 0)
		local pf = Theme.slab(pip, "navy", 8)
		local pl = tlabel(pf, "N", 14, tostring(d), V8.SOFT, HEAVY)
		pl.TextXAlignment = Enum.TextXAlignment.Center
		pl.Size = UDim2.fromScale(1, 1)
		pips[d] = { face = pf, label = pl }
	end

	local todayL = tlabel(sFace, "Today", 15, "", WHITE, BODYB)
	todayL.AnchorPoint = Vector2.new(0, 1)
	todayL.Position = UDim2.new(0, 18, 1, -40)
	todayL.Size = UDim2.new(1, -36, 0, 20)
	local tomorrowL = tlabel(sFace, "Tomorrow", 15, "", WHITE, BODYB)
	tomorrowL.AnchorPoint = Vector2.new(0, 1)
	tomorrowL.Position = UDim2.new(0, 18, 1, -16)
	tomorrowL.Size = UDim2.new(1, -36, 0, 20)
	ui.streak = { frame = streakF, day = day, today = todayL, tomorrow = tomorrowL, pips = pips }

	-- ── TODAY'S THREE ──
	local threeF = box(row, "Three")
	local tFace = Theme.slab(threeF, "panel", 16)
	tFace.BackgroundTransparency = DEEP
	local tHead = tlabel(tFace, "Title", 14, caps("Today's three"), CAPC, HEAVY)
	tHead.Position = UDim2.new(0, 18, 0, 16)
	tHead.Size = UDim2.new(0.6, -18, 0, 18)
	ui.reset = tlabel(tFace, "Reset", 14, "", V8.SOFT, BODYB)
	ui.reset.TextXAlignment = Enum.TextXAlignment.Right
	ui.reset.AnchorPoint = Vector2.new(1, 0)
	ui.reset.Position = UDim2.new(1, -18, 0, 16)
	ui.reset.Size = UDim2.new(0.4, -18, 0, 18)

	local list = box(tFace, "Stickers")
	list.Position = UDim2.new(0, 18, 0, 42)
	list.Size = UDim2.new(1, -36, 1, -50)
	local _ = STICKER_WHITE; local _ = JEWELS; local _ = MONEY; local _ = HAIR
	local GREEN_BAR = ColorSequence.new(Color3.fromRGB(124, 245, 174), Color3.fromRGB(34, 184, 98))
	for i = 1, 3 do
		local cell = box(list, "Challenge" .. i)
		if i > 1 then
			local rule = box(cell, "Rule", WHITE, 0.92)
			rule.Size = UDim2.new(1, 0, 0, 1)
		end
		local plate = box(cell, "Plate")
		plate.Size = UDim2.fromScale(1, 1)

		-- the task and its bar stop 16 px short of the reward key
		local text = tlabel(plate, "Task", 15, "", WHITE, HEAVY)
		text.Position = UDim2.new(0, 0, 0.14, 0)
		text.Size = UDim2.new(1, -112, 0.4, 0)
		local barT, barF = v8Bar(plate, GREEN_BAR)
		barT.AnchorPoint = Vector2.new(0, 0.5)
		barT.Position = UDim2.new(0, 0, 0.7, 0)
		barT.Size = UDim2.new(1, -170, 0, 8)
		local count = tlabel(plate, "Count", 14, "", V8.SOFT, MONO)
		count.TextXAlignment = Enum.TextXAlignment.Right
		count.AnchorPoint = Vector2.new(1, 0.5)
		count.Position = UDim2.new(1, -112, 0.7, 0)
		count.Size = UDim2.new(0, 50, 0, 18)

		-- the reward: a green gloss key with the amount in the bold mono
		local reward = box(plate, "Reward")
		reward.AnchorPoint = Vector2.new(1, 0.5)
		reward.Position = UDim2.new(1, 0, 0.5, 0)
		reward.Size = UDim2.fromOffset(96, 36)
		local rFace = Theme.slab(reward, "green", 10)
		local rl = tlabel(rFace, "Text", 15, "", WHITE, MONO)
		rl.FontFace = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Bold)
		rl.TextXAlignment = Enum.TextXAlignment.Center
		rl.Size = UDim2.fromScale(1, 1)
		local rg = rFace:FindFirstChild("SlabFill")
		ui.rows[i] = { frame = cell, text = text, fill = barF, bar = barT, count = count,
			reward = reward, rewardFace = rFace, rewardGrad = rg, rewardText = rl }
	end

	--[[
		LOADING STATE (2026-10-11). The owner saw the TODAY row with no profile
		yet: a blank rank pill (just the circle), LOGIN STREAK empty, TODAY'S
		THREE as three blank green keys, painted as if they were data. Until a
		LOADED profile arrives each card keeps its small caps and shows a calm
		skeleton instead: a line of copy and three quiet bars with a slow light
		passing over them. paintToday switches it off the moment data lands.
	]]
	local TweenService = game:GetService("TweenService")
	local loadBits: { GuiObject } = {}
	local hideWhileLoading: { GuiObject } = {
		pillBox, nextL, pct, track, ui.career.days.Parent :: GuiObject, ui.career.cash.Parent :: GuiObject, chev,
		day, strip, todayL, tomorrowL,
		ui.reset, list,
	}
	local shimmer: { Tween } = {}
	local function skeleton(face: Instance, top: number, rows: { number })
		local holder = box(face, "Loading")
		holder.Position = UDim2.new(0, 18, 0, top)
		holder.Size = UDim2.new(1, -36, 1, -top - 16)
		holder.ZIndex = 4
		local cap = tlabel(holder, "Caption", 15, "Loading your save…", V8.SOFT, BODYB)
		cap.Size = UDim2.new(1, 0, 0, 20)
		cap.ZIndex = 4
		for i, frac in ipairs(rows) do
			local bar = box(holder, "Bone" .. i, WHITE, 0.9)
			bar.Position = UDim2.new(0, 0, 0, 32 + (i - 1) * 22)
			bar.Size = UDim2.new(frac, 0, 0, 12)
			bar.ZIndex = 4
			round(bar, 999)
			local g = Instance.new("UIGradient")
			g.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.5, 0),
				NumberSequenceKeypoint.new(1, 0.6),
			})
			g.Offset = Vector2.new(-1, 0)
			g.Parent = bar
			table.insert(shimmer, TweenService:Create(g,
				TweenInfo.new(1.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, false, 0.5),
				{ Offset = Vector2.new(1, 0) }))
		end
		table.insert(loadBits, holder)
	end
	skeleton(cFace, 44, { 0.55, 0.85, 0.7 })
	skeleton(sFace, 44, { 0.4, 0.9, 0.6 })
	skeleton(tFace, 44, { 0.9, 0.75, 0.85 })
	ui.loading = nil :: boolean?
	ui.setLoading = function(on: boolean)
		if ui.loading == on then return end
		ui.loading = on
		for _, b in ipairs(loadBits) do b.Visible = on end
		for _, g in ipairs(hideWhileLoading) do g.Visible = not on end
		for _, t in ipairs(shimmer) do
			if on then t:Play() else t:Cancel() end
		end
	end
	ui.setLoading(true)

	-- wide: three across (1 : 1 : 1.6, the mock). narrow: one column.
	table.insert(menu._responsive, function(narrow: boolean, contentW: number?)
		-- HOME POLISH (2026-10-11): the Menu's 16 px gutter, as Scale of the row
		local gap = 16 / math.max((tonumber(contentW) or 980) - 8, 200)
		if narrow then
			place(careerBtn, 0, 0, 1, 0.3)
			place(streakF, 0, 0.32, 1, 0.3)
			place(threeF, 0, 0.64, 1, 0.36)
		else
			local u = (1 - 2 * gap) / 3.6
			place(careerBtn, 0, 0, u, 1)
			place(streakF, u + gap, 0, u, 1)
			place(threeF, 2 * (u + gap), 0, 1.6 * u, 1)
		end
		for i, r in ipairs(ui.rows) do
			place(r.frame, 0, (i - 1) / 3, 1, 1 / 3)
		end
	end)
	return ui
end

local function paintToday(ui: any, view: any, K: any)
	if not ui then return end
	-- LOADING STATE (2026-10-11): no loaded profile, no numbers; the skeleton
	if typeof(view) ~= "table" or view.loaded ~= true then
		ui.setLoading(true)
		return
	end
	ui.setLoading(false)
	local _ = K
	local t = now()
	local R = Config.RETENTION or {}
	local st = typeof(view.retention) == "table" and view.retention or Rules.defaultState()
	local stats = typeof(view.stats) == "table" and view.stats or {}

	-- career: the rank, then one line: the next rank and what is left
	local _, rank, nextRank = Rules.rankFor(Config.CAREER_RANKS, view.stats)
	ui.career.rank.Text = tostring(rank and rank.name or "Intern")
	do
		-- the pill hugs the word (logical px; GothamBlack is a touch wider)
		local ok, sz = pcall(function()
			return game:GetService("TextService"):GetTextSize(ui.career.rank.Text, 17, Enum.Font.GothamBlack, Vector2.new(1000, 40))
		end)
		-- RANK PILL (2026-10-11): 14 px each side; +30 more only with a medal
		local medals: any = ((Config :: any).MENU_V8 or {}).RANK_MEDALS
		local img = typeof(medals) == "table" and rank and medals[rank.id or rank.name] or nil
		local hasMedal = typeof(img) == "string" and img ~= ""
		ui.career.medal.Visible = hasMedal
		if hasMedal then ui.career.medal.Image = img end
		ui.career.rank.Position = UDim2.new(0, if hasMedal then 36 else 14, 0, 0)
		ui.career.rank.Size = UDim2.new(1, if hasMedal then -50 else -28, 1, 0)
		local w = (if ok and typeof(sz) == "Vector2" then sz.X else #ui.career.rank.Text * 10) + 30 + (if hasMedal then 22 else 0)
		ui.career.pill.Size = UDim2.new(0, math.ceil(w), 0, 36)
	end
	if nextRank then
		local days = tonumber(stats.daysSurvived) or 0
		local cash = tonumber(stats.lifetimeCash) or 0
		local nd, nc = tonumber(nextRank.days) or 0, tonumber(nextRank.cash) or 0
		local needDays = math.max(nd - days, 0)
		local needCash = math.max(nc - cash, 0)
		-- HOME POLISH (2026-10-11): grey the label, never the value
		ui.career.next.Text = pair("Next", tostring(nextRank.name))
		ui.career.days.Text = if nd > 0 then ("%d / %d"):format(math.min(days, nd), nd) else tostring(days)
		ui.career.cash.Text = if nc > 0
			then ("%s / %s"):format(Format.moneyShort(math.min(cash, nc)), Format.moneyShort(nc))
			else Format.moneyShort(cash)
		local bits = {}
		if needDays > 0 then table.insert(bits, ("%d day%s"):format(needDays, needDays == 1 and "" or "s")) end
		if needCash > 0 then table.insert(bits, Format.moneyShort(needCash)) end
		ui.career.need.Text = if #bits > 0
			then ("%s in %s"):format(tostring(nextRank.name), table.concat(bits, " and "))
			else ("%s on your next run"):format(tostring(nextRank.name))
		local fd = if nd > 0 then days / nd else 1
		local fc = if nc > 0 then cash / nc else 1
		local frac = math.clamp(math.min(fd, fc), 0, 1)
		setBar(ui.career.fill, frac)
		ui.career.pct.Text = ("%d%%"):format(math.floor(frac * 100))
	else
		ui.career.next.Text = "Top of the ladder"
		ui.career.need.Text = "Top of the ladder. There is only the yacht."
		ui.career.days.Text = tostring(tonumber(stats.daysSurvived) or 0)
		ui.career.cash.Text = Format.moneyShort(tonumber(stats.lifetimeCash) or 0)
		ui.career.pct.Text = "100%"
		setBar(ui.career.fill, 1)
	end

	-- streak
	local streak = Rules.liveStreak(st, t, R)
	ui.streak.day.Text = ("Day %d"):format(streak)
	local today = Rules.utcDay(t, R.DAY_SECONDS)
	local L = st.login or {}
	local paidToday = L.last == today
	if paidToday then
		ui.streak.today.Text = pair("Today", Format.money(Rules.streakCash(R, streak)) .. " · paid")
		ui.streak.tomorrow.Text = pair("Tomorrow", Format.money(Rules.streakCash(R, streak + 1)))
	else
		ui.streak.today.Text = pair("Today", Format.money(Rules.streakCash(R, streak + 1)) .. " · due")
		ui.streak.tomorrow.Text = pair("Tomorrow", Format.money(Rules.streakCash(R, streak + 2)))
	end
	-- HOME POLISH (2026-10-11): the week strip. Today is the white key
	-- (V8 "active"), days already logged are lit blue, the rest wait in navy.
	-- The strip is the streak's own week: days 8-14 show 8..14, and so on.
	do
		local todayN = if paidToday then math.max(streak, 1) else streak + 1
		local first = math.floor((todayN - 1) / 7) * 7 + 1
		for d, pip in ipairs(ui.streak.pips or {}) do
			local n = first + d - 1
			pip.label.Text = tostring(n)
			if n == todayN then
				Theme.paintSlab(pip.face, "active")
				pip.label.TextColor3 = V8.activeInk()
			elseif n < todayN then
				Theme.paintSlab(pip.face, Color3.fromRGB(61, 142, 232))
				pip.label.TextColor3 = WHITE
			else
				Theme.paintSlab(pip.face, "navy")
				pip.label.TextColor3 = V8.SOFT
			end
		end
	end

	-- the three
	ui.reset.Text = string.lower(hm(Rules.secondsToReset(t, R.DAY_SECONDS)))
	local D = st.daily or {}
	local ids = typeof(D.ids) == "table" and D.ids or {}
	local isToday = D.day == today
	for i, r in ipairs(ui.rows) do
		local c = isToday and Rules.challengeById(R, ids[i]) or nil
		r.frame.Visible = c ~= nil
		if c then
			local p = typeof(D.prog) == "table" and tonumber(D.prog[c.id]) or 0
			local paid = typeof(D.paid) == "table" and D.paid[c.id] == true
			local target = math.max(tonumber(c.target) or 1, 1)
			local shown = math.min(p or 0, target)
			-- HOME POLISH (2026-10-11): the count sits at the end of its bar
			-- (it used to ride on the task line, and only when target > 1)
			r.text.Text = tostring(c.text or c.id)
			r.count.Text = if paid then "done" else ("%d / %d"):format(shown, target)
			r.count.Visible = true
			setBar(r.fill, if paid then 1 else shown / target)
			r.bar.Visible = true
			r.reward.Visible = true
			if paid then
				r.rewardText.Text = "Paid"
				r.rewardText.FontFace = HEAVY
				Theme.paintSlab(r.rewardFace, "owned")
			else
				r.rewardText.Text = "+" .. Format.money(tonumber(c.cash) or 0)
				r.rewardText.FontFace = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Bold)
				Theme.paintSlab(r.rewardFace, "green")
			end
			local _ = CASHG; local _ = GOLD
		end
	end
	if not isToday then
		local r = ui.rows[1]
		r.frame.Visible = true
		r.text.Text = "Today's three arrive with your profile."
		r.count.Text = ""
		r.count.Visible = false
		r.bar.Visible = false
		r.reward.Visible = false
	end
end

-- ─────────────────────────────────────────────────────────────────────
-- INVITE (the lobby screen)
-- ─────────────────────────────────────────────────────────────────────
local function buildInvite(menu: any, K: any): any
	local codeBox = menu.lobbyCode
	local panel = codeBox and codeBox.Parent
	if not panel then return nil end
	local b = K.btn(panel, "gold", "INVITE")
	b.Name = "Invite"
	b.AnchorPoint = Vector2.new(1, 0)
	b.Position = UDim2.new(1, 0, 0.2, 0)
	b.Size = UDim2.fromScale(0.34, 0.38)
	local busy = false
	local function invite()
		if busy then return end
		local lobby = menu.lobby
		local code = typeof(lobby) == "table" and tostring(lobby.code or "") or ""
		if #code ~= Config.PARTY.CODE_LENGTH then
			menu:setStatus("Make a lobby first. The invite carries its code.", "warn")
			return
		end
		busy = true
		task.spawn(function()
			local okCan, can = pcall(function() return SocialService:CanSendGameInviteAsync(player) end)
			if not okCan or can ~= true then
				menu:setStatus("Invites are not available on this account. Read them the code instead.", "warn")
				busy = false
				return
			end
			local opts = Instance.new("ExperienceInviteOptions")
			opts.PromptMessage = "Bring someone to the floor. They land in this lobby."
			opts.LaunchData = Rules.inviteData(code)
			local ok, err = pcall(function() SocialService:PromptGameInvite(player, opts) end)
			if not ok then
				menu:setStatus("The invite would not open. Read them the code: " .. code, "warn")
				warn("[MenuRetention] PromptGameInvite: " .. tostring(err))
			end
			busy = false
		end)
	end
	b.MouseButton1Click:Connect(invite)
	-- PHONE LANDSCAPE (2026-10-11): ~28 real px tall in the phone code panel
	local okIH, IH = pcall(function() return require(script.Parent:WaitForChild("InputHints")) end)
	if okIH and IH and IH.hitPad then IH.hitPad(b, invite) end
	return b
end

-- ─────────────────────────────────────────────────────────────────────
-- JOIN THE GROUP (the shop)
-- ─────────────────────────────────────────────────────────────────────
local function buildGroup(menu: any, K: any): any
	local scroll = menu.shopScroll
	local item = Config.GROUP_REWARD and Config.GROUP_REWARD.ITEM
	if not scroll or not item then return nil end

	-- second on the page, under the banner: move everything else down one
	for _, ch in ipairs(scroll:GetChildren()) do
		if ch:IsA("GuiObject") and ch.LayoutOrder >= 2 then ch.LayoutOrder += 1 end
	end
	-- OCT6 POLISH: the wardrobe view puts each section back at its remembered
	-- order, so the remembered orders move down too (they went stale before)
	for _, sec in ipairs(typeof(menu.shopSections) == "table" and menu.shopSections or {}) do
		if sec.wrap then sec.order = sec.wrap.LayoutOrder end
	end

	local wrap = Instance.new("Frame")
	wrap.Name = "Sec_JOIN THE GROUP"
	wrap.BackgroundTransparency = 1
	wrap.BorderSizePixel = 0
	wrap.Size = UDim2.fromScale(1, 0)
	wrap.AutomaticSize = Enum.AutomaticSize.Y
	wrap.LayoutOrder = 2
	wrap.Parent = scroll
	local inner = Instance.new("UIListLayout")
	inner.FillDirection = Enum.FillDirection.Vertical
	inner.Padding = UDim.new(0, 10)
	inner.SortOrder = Enum.SortOrder.LayoutOrder
	inner.Parent = wrap
	local head = ShopKit.sectionHeader(wrap, "JOIN THE GROUP", "Free · for members of the group")
	head.LayoutOrder = 1

	local holder = Instance.new("Frame")
	holder.Name = "Grid"
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	holder.Size = UDim2.fromScale(1, 0)
	holder.AutomaticSize = Enum.AutomaticSize.Y
	holder.LayoutOrder = 2
	holder.Parent = wrap
	-- OCT6 POLISH: a real shop section now: the WEAR tab and its sub-tabs
	-- find it, and MY WARDROBE shows it to members only
	if typeof(menu.shopSections) == "table" then
		table.insert(menu.shopSections, { wrap = wrap, kind = "group", order = wrap.LayoutOrder })
	end

	local grid = Instance.new("UIGridLayout")
	-- sized by the shop's own responsive pass, with every other grid
	grid.CellSize = UDim2.fromOffset(ShopKit.TALL_MIN_W or ShopKit.CARD_MIN_W, (ShopKit.TALL_H or ShopKit.CARD_H) + (ShopKit.TALL_HOW_H or 0))
	grid.CellPadding = UDim2.fromOffset(16, 14)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = holder
	if typeof(menu.shopGrids) == "table" then table.insert(menu.shopGrids, grid) end

	local gid = tonumber(Config.GROUP_REWARD.GROUP_ID) or 0
	local id = tostring(item.id)
	local joining = false
	local _, set = ShopKit.card(holder, {
		layout = "tall", -- V8: card B, like every card in the menu shop
		id = id,
		title = tostring(item.name),
		desc = tostring(item.desc or ""),
		eyebrow = "ROUND YOUR NECK",
		kind = "neck",
		currency = "GROUP",
		value = "FREE",
		onClick = function()
			if player:GetAttribute("BSGroupMember") == true then
				menu:_fire("equipCosmetic", id)
				return
			end
			if joining or gid <= 0 then return end
			joining = true
			task.spawn(function()
				pcall(function() GroupService:PromptJoinAsync(gid) end)
				menu:setStatus("Checking the membership list...")
				local ok, res = pcall(function()
					return Remotes.fn("PartyQuery"):InvokeServer({ action = "profile.groupCheck" })
				end)
				if ok and typeof(res) == "table" then
					menu:setStatus(tostring(res.message or ""), if res.member then "good" else "warn")
				else
					menu:setStatus("Could not check the group just now", "warn")
				end
				joining = false
			end)
		end,
	})
	return { set = set, id = id }
end

local function paintGroup(g: any, menu: any)
	if not g then return end
	local member = player:GetAttribute("BSGroupMember") == true
	if member then
		local p = menu.profile
		local on = typeof(p) == "table" and typeof(p.equipped) == "table" and p.equipped.neck == g.id
		g.set(nil, if on then "EQUIPPED" else "EQUIP", false)
	else
		g.set("JOIN", nil, false)
	end
end

-- ─────────────────────────────────────────────────────────────────────
-- the weekly tabs (the leaderboard)
-- ─────────────────────────────────────────────────────────────────────
local function buildWeekTabs(menu: any, K: any)
	local tabsMap = menu.lbTabs
	local first = typeof(tabsMap) == "table" and tabsMap.solo
	local tabs = first and first.Parent
	if not tabs then return end
	local order = { "solo", "group", "lifetime", "weekSolo", "weekGroup" }
	local labels = { weekSolo = "WEEK · SOLO", weekGroup = "WEEK · GROUP" }
	for _, idk in ipairs({ "weekSolo", "weekGroup" }) do
		local b = K.btn(tabs, "ghost", labels[idk])
		tabsMap[idk] = b
		b.MouseButton1Click:Connect(function()
			menu.lbBoard = idk
			menu:_paintLbTabs()
			menu:_fire("leaderboardTab", idk)
		end)
	end
	menu:_paintLbTabs()

	local headLbl = menu.lbHead
	local list = menu.lbScroll and menu.lbScroll.Parent
	table.insert(menu._responsive, function(narrow: boolean)
		for _, b in pairs(tabsMap) do
			if b:IsA("TextButton") then b.TextSize = if menu.phoneRail then 14 else (K.roleSize and K.roleSize("BTN") or b.TextSize) end
		end
		if menu.phoneRail then
			-- PHONE LANDSCAPE (2026-10-11): one row of five at 14 (12.9 real
			-- px), under the two-row YOUR RECORD (Menu.lbStatsH), so the list
			-- keeps the height it had
			local top = (tonumber(menu.lbStatsH) or 84) + 14
			tabs.Size = UDim2.new(1, 0, 0, 34)
			for i, idk in ipairs(order) do
				local b = tabsMap[idk]
				if b then
					b.Size = UDim2.new(0.2, -6, 1, 0)
					b.Position = UDim2.fromScale((i - 1) * 0.2, 0)
				end
			end
			if headLbl then headLbl.Position = UDim2.fromOffset(0, top + 42) end
			if list then
				list.Position = UDim2.fromOffset(0, top + 60)
				list.Size = UDim2.new(1, 0, 1, -(top + 60))
			end
		elseif narrow then
			-- two rows: the all-time three, then this week's two
			tabs.Size = UDim2.new(1, 0, 0, 76)
			for i, idk in ipairs(order) do
				local b = tabsMap[idk]
				if b then
					local r = if i <= 3 then 0 else 1
					local n = if i <= 3 then 3 else 2
					local col = if i <= 3 then i - 1 else i - 4
					b.Size = UDim2.new(1 / n, -6, 0.5, -3)
					b.Position = UDim2.fromScale(col / n, r * 0.5)
				end
			end
			if headLbl then headLbl.Position = UDim2.fromOffset(0, 184) end
			if list then
				list.Position = UDim2.fromOffset(0, 206)
				list.Size = UDim2.new(1, 0, 1, -206)
			end
		else
			tabs.Size = UDim2.new(1, 0, 0, 36)
			for i, idk in ipairs(order) do
				local b = tabsMap[idk]
				if b then
					b.Size = UDim2.new(0.2, -8, 1, 0)
					b.Position = UDim2.fromScale((i - 1) * 0.2, 0)
				end
			end
			if headLbl then headLbl.Position = UDim2.fromOffset(0, 144) end
			if list then
				list.Position = UDim2.fromOffset(0, 166)
				list.Size = UDim2.new(1, 0, 1, -166)
			end
		end
	end)
end

-- ─────────────────────────────────────────────────────────────────────
function MenuRetention.install(menu: any)
	local Menu = getmetatable(menu)
	local K = Menu and Menu.kit
	if typeof(K) ~= "table" then
		warn("[MenuRetention] Menu.kit is missing; the TODAY card is not installed")
		return
	end

	local today = buildToday(menu, K)
	buildInvite(menu, K)
	local group = buildGroup(menu, K)
	buildWeekTabs(menu, K)

	-- paint on every profile sync, after the menu's own paint
	local origSetProfile = menu.setProfile
	menu.setProfile = function(self: any, view: any)
		origSetProfile(self, view)
		local ok, err = pcall(paintToday, today, view, K)
		if not ok then warn("[MenuRetention] paint: " .. tostring(err)) end
	end
	local origPaintShop = menu._paintShop
	menu._paintShop = function(self: any)
		origPaintShop(self)
		pcall(paintGroup, group, self)
	end
	player:GetAttributeChangedSignal("BSGroupMember"):Connect(function()
		if menu.screen == "SHOP" then pcall(paintGroup, group, menu) end
	end)
	-- the reset clock on the card, once a minute while the title is up
	task.spawn(function()
		while not menu.destroyed do
			task.wait(30)
			if menu.screen == "TITLE" and menu.profile then
				pcall(paintToday, today, menu.profile, K)
			end
		end
	end)

	-- re-run the layout so the new pieces take their wide/narrow places now
	if menu.canvasW and menu._relayout then
		menu:_relayout(menu.canvasW, menu.canvasH)
	end
	if menu.profile then pcall(paintToday, today, menu.profile, K) end
	pcall(paintGroup, group, menu)
end

return MenuRetention
