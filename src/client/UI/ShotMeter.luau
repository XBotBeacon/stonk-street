--!strict
--[[
	ShotMeter — PUTT (2026-10-15). The hoop's timing meter, lifted out of
	HoopShot.client so the desk putt uses the SAME meter (the owner: "golf
	works in a similar way"). The code is the HOOP v2 meter moved here
	verbatim (mock: docs/mockups/hoop_v2/meter.html); HoopShot.client keeps
	its own timing rules and calls these.

	  ShotMeter.new(root)                the meter (a navy track, the white
	        good band, the green band, a faint fill, the cursor tick), the
	        release flash over it and the hint under it. Returns a Meter:
	        { frame, good, green, fill, cursor, flash, hint, flashToken }.
	  ShotMeter.setCursor(m, f)          the fill and the cursor at fraction f
	  ShotMeter.setBands(m, glo, ghi, wlo, whi)   green [glo, ghi] and good
	        [wlo, whi], as fractions of the meter
	  ShotMeter.showFlash(m, text, colour, hold?) / ShotMeter.hideFlash(m)
	  ShotMeter.actionKey(root, word)    the round touch key (SHOOT, PUTT)
	  ShotMeter.fit(gui, m, key?)        the key beside the jump button and the
	        meter / flash / hint boxes for this screen (HoopShot's fitShootKey)
	  ShotMeter.scaledText / outline / corner   the small builders both use
	  GOLF v2 (2026-10-21), POWER mode only: a "64%" readout over the cursor,
	  ShotMeter.setRamp(m, fn) colours the fill by power, ShotMeter.setGhost(m, f)
	  the LAST tick; FORCED's hatching sits over the fill.

	Everything is placed and sized in Scale; text boxes carry a size
	constraint so nothing reads under 13 px at 1393x841 or on a phone.
]]

local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent:WaitForChild("Theme"))
local Screen = require(script.Parent:WaitForChild("Screen"))
local InputHints = require(script.Parent:WaitForChild("InputHints"))

local C = Theme.C

local ShotMeter = {}

-- the meter's colours. Navy and white; green is the target.
ShotMeter.GREEN = Color3.fromRGB(34, 184, 98)
ShotMeter.GREEN_HI = Color3.fromRGB(94, 242, 154)

export type Meter = {
	frame: Frame,
	good: Frame,
	green: Frame,
	fill: Frame,
	cursor: Frame,
	flash: TextLabel,
	hint: TextLabel,
	flashToken: number,
	spans: { [Frame]: { lo: number, hi: number, pill: boolean } },
}

--[[
	CORNERS (2026-10-18): the track is a pill and a clip is a RECTANGLE, so a
	band's square end inside a cap poked past the track's outline (CornerLint:
	`Charge.Good` 3.5 px out of r 8.4). Each band now paints through a
	Theme.cornerFill child; `shape` rounds only an end that reaches into a cap,
	by r - (its distance from the track's end): 0 at the cap's inner edge (no
	jump), the track's own r at the very end, always inside the arc. Every
	other end stays square: the paint runs past it and the band's clip cuts
	it there. `pill` (the charge fill): both ends round at r, as before; while
	it is shorter than r it draws nothing (the sliver would be cut square in
	the cap). The band frames keep their Position / Size in meter fractions.
]]
local function shape(meter: Frame, f: Frame, lo: number, hi: number, pill: boolean)
	f.Position = UDim2.fromScale(lo, 0)
	f.Size = UDim2.fromScale(math.max(hi - lo, 0), 1)
	local paint = f:FindFirstChild("CornerFill") :: Frame?
	local rc = paint and paint:FindFirstChildOfClass("UICorner")
	if not paint or not rc then return end
	local W, H = meter.AbsoluteSize.X, meter.AbsoluteSize.Y
	local x0, x1 = lo * W, hi * W
	local w = x1 - x0
	local r = math.min(W, H) / 2
	if W < 1 or H < 1 or w < 0.5 or (pill and w < r) then
		paint.Visible = false
		return
	end
	paint.Visible = true
	local rl, rr
	if pill then
		rl, rr = r, if w >= 2 * r then r else 0
	else
		rl = math.clamp(r - x0, 0, r)
		rr = math.clamp(r - (W - x1), 0, r)
	end
	local rad = math.max(rl, rr)
	local padL = if rl > 0 or rad == 0 then 0 else math.max(rad, 2 * rad - w)
	local padR = if rr > 0 or rad == 0 then 0 else math.max(rad, 2 * rad - w)
	local fw = w + padL + padR
	paint.Position = UDim2.fromScale(-padL / w, 0)
	paint.Size = UDim2.fromScale(fw / w, 1)
	rc.CornerRadius = UDim.new(if rad > 0 then rad / math.min(fw, H) else 0, 0)
end

local function place(m: Meter, f: Frame, lo: number, hi: number, pill: boolean?)
	m.spans[f] = { lo = lo, hi = hi, pill = pill == true }
	shape(m.frame, f, lo, hi, pill == true)
end

function ShotMeter.scaledText(parent: Instance, name: string, pos: UDim2, size: UDim2, face: Font,
	colour: Color3, maxPx: number, minPx: number): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = pos
	t.Size = size
	t.FontFace = face
	t.TextColor3 = colour
	t.TextScaled = true
	t.TextWrapped = false
	t.RichText = false
	t.Text = ""
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = maxPx
	c.MinTextSize = minPx
	c.Parent = t
	t.Parent = parent
	return t
end

function ShotMeter.outline(label: TextLabel, thickness: number, alpha: number)
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.Color = Color3.fromRGB(6, 10, 20)
	s.Thickness = thickness
	s.Transparency = alpha
	s.Parent = label
end

function ShotMeter.corner(parent: Instance, r: number)
	local cr = Instance.new("UICorner")
	cr.CornerRadius = UDim.new(r, 0)
	cr.Parent = parent
end

local scaledText, outline, corner = ShotMeter.scaledText, ShotMeter.outline, ShotMeter.corner

-- ── the meter (HOOP v2; mocked in docs/mockups/hoop_v2/meter.html) ──
-- a navy track; the white good band, the green band, a faint fill up to
-- the cursor, and the cursor tick standing proud of the track
function ShotMeter.new(root: Instance): Meter
	local meter = Instance.new("Frame")
	meter.Name = "Charge"
	meter.AnchorPoint = Vector2.new(0.5, 0.5)
	meter.Position = UDim2.fromScale(0.5, 0.6)
	meter.Size = UDim2.fromScale(0.22, 0.02)
	meter.BackgroundColor3 = C.BG
	meter.BackgroundTransparency = 0.15
	meter.BorderSizePixel = 0
	meter.Visible = false
	meter.Parent = root
	corner(meter, 0.5)
	do
		local st = Instance.new("UIStroke")
		st.Color = C.EDGE
		st.Thickness = 1
		st.Transparency = 0.15
		st.Parent = meter
	end
	local function bandFrame(name: string, colour: Color3, alpha: number, z: number): Frame
		local f = Instance.new("Frame")
		f.Name = name
		f.BackgroundColor3 = colour
		f.BackgroundTransparency = alpha
		f.BorderSizePixel = 0
		f.Size = UDim2.fromScale(0, 1)
		f.ZIndex = z
		f.Parent = meter
		-- (2026-10-18): painted by a rounded child, shaped by `shape` (above)
		f.ClipsDescendants = true
		Theme.cornerFill(f, 0)
		return f
	end
	local goodBand = bandFrame("Good", Color3.fromRGB(255, 255, 255), 0.74, 2)
	local greenBand = bandFrame("Green", ShotMeter.GREEN, 0, 3)
	local fill = bandFrame("Fill", Color3.fromRGB(255, 255, 255), 0.84, 4)
	local cursor = Instance.new("Frame")
	cursor.Name = "Cursor"
	cursor.AnchorPoint = Vector2.new(0.5, 0.5)
	cursor.Position = UDim2.fromScale(0.01, 0.5)
	cursor.Size = UDim2.fromScale(0.012, 2.2)
	cursor.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	cursor.BorderSizePixel = 0
	cursor.ZIndex = 6
	cursor.Parent = meter
	corner(cursor, 0.3)
	do
		local st = Instance.new("UIStroke")
		st.Color = Color3.fromRGB(6, 10, 20)
		st.Thickness = 1.5
		st.Parent = cursor
	end

	-- the release flash over the meter: PERFECT / GOOD / EARLY / LATE / AIRBALL
	local flash = scaledText(root, "Flash", UDim2.fromScale(0.5, 0.553), UDim2.fromScale(0.3, 0.045),
		Theme.FACE.BLACK, C.INK, 30, 13)
	outline(flash, 1.5, 0.1)
	flash.Visible = false

	local hint = scaledText(root, "Hint", UDim2.fromScale(0.5, 0.635), UDim2.fromScale(0.4, 0.03),
		Theme.FACE.MED, C.DIM, 16, 13)
	outline(hint, 1, 0.5)
	hint.Visible = false

	local m: Meter = {
		frame = meter,
		good = goodBand,
		green = greenBand,
		fill = fill,
		cursor = cursor,
		flash = flash,
		hint = hint,
		flashToken = 0,
		spans = {},
	}
	-- (2026-10-18): the rounding is in real px, so re-shape on a resize
	meter:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		for f, s in pairs(m.spans) do shape(meter, f, s.lo, s.hi, s.pill) end
	end)
	return m
end

local applyPower: (Meter, number) -> () -- GOLF v2 (2026-10-21): set in the POWER block below

local function applyCursor(m: Meter, f: number)
	place(m, m.fill, 0, math.clamp(f, 0, 1), true)
	m.cursor.Position = UDim2.fromScale(math.clamp(f, 0.01, 0.99), 0.5)
	-- GOLF v2 (2026-10-21): POWER mode only (the hoop and the putt never set it)
	local extra = (m :: any).power
	if extra and extra.forced.Visible then applyPower(m, f) end
end

local function applyBands(m: Meter, glo: number, ghi: number, wlo: number, whi: number)
	place(m, m.good, wlo, whi)
	place(m, m.green, glo, ghi)
end

function ShotMeter.setCursor(m: Meter, f: number)
	local mm = m :: any
	mm.lastCursor = f
	if mm.posed then return end -- (2026-10-18): a Studio pose holds the meter
	-- PERF (2026-10-18): the golf, putt and hoop frames set the cursor every frame,
	-- mostly to the same 0 while the meter is hidden; a resize re-shapes on its own
	if mm.applied == f then return end
	mm.applied = f
	applyCursor(m, f)
end

-- green [glo, ghi] and the white good band [wlo, whi], as meter fractions
function ShotMeter.setBands(m: Meter, glo: number, ghi: number, wlo: number, whi: number)
	local mm = m :: any
	mm.lastBands = { glo, ghi, wlo, whi }
	if mm.posed then return end
	applyBands(m, glo, ghi, wlo, whi)
end

--[[
	(2026-10-18): Studio only, for UiCorners through BS_HoopProbe /
	BS_PuttProbe / BS_GolfProbe "pose". Holds the meter at cursor `f` and,
	with `bands`, the bands against the ends: "lo" (both touch the left end),
	"hi" (both touch the right end), "cap" (an end inside each cap). The
	client's own setCursor / setBands calls are kept while posed and put back
	by ShotMeter.pose(m, nil). Returns the frames that must stay visible.
]]
local BAND_POSES: { [string]: { number } } = {
	lo = { 0, 0.07, 0, 0.25 }, -- glo, ghi, wlo, whi
	hi = { 0.93, 1, 0.75, 1 },
	cap = { 0.012, 0.08, 0.6, 0.992 },
}

function ShotMeter.pose(m: Meter, spec: any?): { GuiObject }
	local mm = m :: any
	mm.applied = nil -- PERF (2026-10-18): a pose moves the cursor; the next setCursor writes
	if spec == nil then
		mm.posed = nil
		applyCursor(m, tonumber(mm.lastCursor) or 0)
		local b = mm.lastBands
		if b then applyBands(m, b[1], b[2], b[3], b[4]) end
		return {}
	end
	mm.posed = spec
	applyCursor(m, tonumber(spec.f) or 0)
	local b = BAND_POSES[tostring(spec.bands)]
	if b then applyBands(m, b[1], b[2], b[3], b[4]) end
	local keep: { GuiObject } = { m.frame }
	local power = mm.power
	if not (power and power.forced.Visible) then
		table.insert(keep, m.good)
		table.insert(keep, m.green)
	end
	return keep
end

function ShotMeter.showFlash(m: Meter, text: string, colour: Color3, hold: number?)
	m.flashToken += 1
	local mine = m.flashToken
	local flash = m.flash
	flash.Text = Theme.tracked(text)
	flash.TextColor3 = colour
	flash.TextTransparency = 0
	flash.Visible = true
	task.delay(hold or 0.9, function()
		if m.flashToken ~= mine then return end
		TweenService:Create(flash, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
		task.delay(0.32, function()
			if m.flashToken == mine then flash.Visible = false end
		end)
	end)
end

function ShotMeter.hideFlash(m: Meter)
	m.flashToken += 1
	m.flash.Visible = false
end

--[[
	PHONE (2026-10-11): THE SHOOT KEY (moved here by PUTT, 2026-10-15). On
	touch the charge was unreachable: Tool.Activated is a tap, and a thumb
	held on the world turns the camera. So a round key bottom right, a fifth
	of the screen tall (78 px on a 390-tall phone), beside the jump button
	with a thumb's width between them: hold it to charge, let go to throw.
	Scale-sized and Scale-placed (ShotMeter.fit). Returns (key, its word).
]]
function ShotMeter.actionKey(root: Instance, word: string): (TextButton, TextLabel)
	local btn = Instance.new("TextButton")
	btn.Name = "ShootKey"
	btn.AnchorPoint = Vector2.new(0.5, 0.5)
	btn.SizeConstraint = Enum.SizeConstraint.RelativeYY
	btn.Size = UDim2.fromScale(0.2, 0.2)
	btn.Position = UDim2.fromScale(0.8, 0.85) -- placed by ShotMeter.fit
	btn.BackgroundColor3 = C.PANEL
	btn.BackgroundTransparency = 0.12
	btn.AutoButtonColor = false
	btn.BorderSizePixel = 0
	btn.Text = ""
	btn.Visible = false
	btn.ZIndex = 5
	btn.Parent = root
	do
		local cr = Instance.new("UICorner")
		cr.CornerRadius = UDim.new(0.5, 0)
		cr.Parent = btn
		local st = Instance.new("UIStroke")
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		st.Color = C.EDGE
		st.Thickness = 2
		st.Parent = btn
	end
	local w = scaledText(btn, "Word", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.8, 0.3),
		Theme.FACE.BOLD, C.INK, 18, 12)
	w.Text = word
	w.ZIndex = 6
	w.TextScaled = true -- after TextWrapped (Theme's trap note), or it sits at its floor
	return btn, w
end

-- The key sits LEFT of the jump button, level with it, a thumb's width
-- (24 px) clear: where a phone game's action key lives, under the right
-- thumb, and below the event banner and clear of the hotbar. The jump
-- rect is Roblox's own (InputHints.thumbZones) when the TouchGui exists,
-- else the PlayerModule's published geometry for this screen size. The
-- meter and the hint get boxes their 13 px floor fits in on a short screen.
function ShotMeter.fit(gui: ScreenGui, m: Meter, key: GuiObject?)
	local vp = Screen.viewport(gui)
	local W, Hh = math.max(vp.X, 1), math.max(vp.Y, 1)
	local small = math.min(W, Hh) <= 500
	local js = if small then 70 else 120
	local jx = if small then W - 95 else W - 170
	local jy = if small then Hh - 90 else Hh - 210
	local zones = if Screen.emulated(gui) then nil else InputHints.thumbZones()
	if zones then
		local r = zones.right
		jx, jy, js = r.x0, r.y0, math.max(r.y1 - r.y0, 1)
	end
	local keyW = 0.2 * Hh
	if key then
		key.AnchorPoint = Vector2.new(0.5, 0.5)
		key.Position = UDim2.fromScale((jx - 24 - keyW / 2) / W, (jy + js / 2) / Hh)
	end
	if Screen.isCompact(gui) then
		-- HOTBAR LEFT (2026-10-12): the strip left of the jump button is the
		-- phone's now (it stands up out of the bottom edge there), so on a
		-- phone the key keeps its x and rises clear of it: its bottom 14 px
		-- above the jump button's top. Straight above the jump button is
		-- THE CHANT pill's (ChantPad, touch).
		if key then key.Position = UDim2.fromScale((jx - 24 - keyW / 2) / W, (jy - 14 - keyW / 2) / Hh) end
		-- HOOP v2: a taller meter (14 px on a 390 phone) so the bands read
		m.frame.Size = UDim2.fromScale(0.36, 0.036)
		m.flash.Size = UDim2.fromScale(0.5, 0.075)
		m.flash.Position = UDim2.fromScale(0.5, 0.515)
		m.hint.Size = UDim2.fromScale(0.6, 0.05)
		m.hint.Position = UDim2.fromScale(0.5, 0.665)
	else
		m.frame.Size = UDim2.fromScale(0.22, 0.02)
		m.flash.Size = UDim2.fromScale(0.3, 0.045)
		m.flash.Position = UDim2.fromScale(0.5, 0.553)
		m.hint.Size = UDim2.fromScale(0.4, 0.03)
		m.hint.Position = UDim2.fromScale(0.5, 0.635)
	end
end

--[[
	MINI GOLF (2026-10-16): THE POWER MODE, additive. The hoop and the desk
	putt never call these, so their meter is exactly as it was. A golf
	meter (GolfShot.client) calls setMode(m, "power") once:
	  * no green and no good band (on a course the timing that matters is
	    the obstacles');
	  * the last stretch of the bar, from setForced's `from` (FORCED_FROM
	    0.88), is a hatched grey FORCED zone: past it the aim error grows;
	  * small POWER / FORCED labels over the bar's two ends.
	The fill follows the cursor as before (setCursor). The cursor itself
	runs 0 -> 1 -> 0: ShotMeter.pingPong, the same function the server
	uses (GolfCourse.pingPong).
]]
function ShotMeter.pingPong(t: number, period: number): number
	if typeof(t) ~= "number" or t ~= t or t <= 0 or t == math.huge then return 0 end
	local per = if typeof(period) == "number" and period > 0 then period else 2.2
	local x = (t / per * 2) % 2
	return 1 - math.abs(x - 1)
end

function ShotMeter.setMode(m: Meter, mode: string)
	local power = mode == "power"
	m.good.Visible = not power
	m.green.Visible = not power
	local extra = (m :: any).power
	if power and not extra then
		local frame = m.frame
		local forced = Instance.new("Frame")
		forced.Name = "Forced"
		forced.BackgroundColor3 = Color3.fromRGB(120, 128, 150)
		forced.BackgroundTransparency = 0.35
		forced.BorderSizePixel = 0
		forced.Position = UDim2.fromScale(0.88, 0)
		forced.Size = UDim2.fromScale(0.12, 1)
		forced.ZIndex = 3
		forced.ClipsDescendants = true
		forced.Parent = frame
		-- (2026-10-18): it runs into the right cap: painted like the bands
		-- (`shape`), and the slashes in their own clip that stops where the
		-- cap starts (a rotated slash cut square there drew past the arc)
		Theme.cornerFill(forced, 0)
		local hatching = Instance.new("Frame")
		hatching.Name = "Hatching"
		hatching.BackgroundTransparency = 1
		hatching.BorderSizePixel = 0
		hatching.Size = UDim2.fromScale(1, 1)
		hatching.ClipsDescendants = true
		hatching.ZIndex = 3
		hatching.Parent = forced
		-- the hatching: thin dark slashes across the zone
		for k = 0, 5 do
			local h = Instance.new("Frame")
			h.Name = "Hatch"
			h.AnchorPoint = Vector2.new(0.5, 0.5)
			h.Position = UDim2.fromScale(0.1 + k * 0.18, 0.5)
			h.Size = UDim2.fromScale(0.06, 2.4)
			h:SetAttribute("BS_HatchX", 0.1 + k * 0.18)
			h.Rotation = 35
			h.BackgroundColor3 = Color3.fromRGB(28, 34, 56)
			h.BackgroundTransparency = 0.25
			h.BorderSizePixel = 0
			h.ZIndex = 3
			h.Parent = hatching
		end
		local function tag(name: string, x: number, align: Enum.TextXAlignment): TextLabel
			local t = scaledText(frame, name, UDim2.fromScale(x, -1.35), UDim2.fromScale(0.3, 1.5),
				Theme.FACE.BOLD, C.DIM, 13, 11)
			t.TextXAlignment = align
			t.Text = Theme.tracked(if name == "PowerTag" then "POWER" else "FORCED")
			outline(t, 1, 0.5)
			return t
		end
		local left = tag("PowerTag", 0.15, Enum.TextXAlignment.Left)
		local right = tag("ForcedTag", 0.85, Enum.TextXAlignment.Right)
		-- GOLF v2 (2026-10-21): her note, "the power meter wasn't clear". A "64%"
		-- readout rides over the cursor (white, outlined: a value, never grey), the
		-- fill takes the power's colour (setRamp: grey -> yellow -> orange -> red)
		-- and the FORCED zone sits OVER the fill so its hatching always reads.
		-- The readout paints nothing (no background), so no corner can leak.
		local readout = scaledText(frame, "Readout", UDim2.fromScale(0, -0.7), UDim2.fromScale(0.22, 1.7),
			Theme.FACE.BLACK, Color3.fromRGB(255, 255, 255), 22, 13)
		readout.AnchorPoint = Vector2.new(0.5, 1)
		readout.ZIndex = 7
		outline(readout, 1.5, 0.05)
		readout.Visible = false
		forced.ZIndex = 5
		hatching.ZIndex = 5
		for _, h in ipairs(hatching:GetChildren()) do
			if h:IsA("GuiObject") then h.ZIndex = 5 end
		end
		forced.BackgroundTransparency = 0.5
		-- the LAST tick (THE CORNER OFFICE COURSE PASS): where the previous stroke
		-- was let go; it stands proud of the track like the cursor (decoration)
		local ghost = Instance.new("Frame")
		ghost.Name = "LastTick"
		ghost.AnchorPoint = Vector2.new(0.5, 0.5)
		ghost.Position = UDim2.fromScale(0.5, 0.5)
		ghost.Size = UDim2.fromScale(0.006, 1.8)
		ghost.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		ghost.BackgroundTransparency = 0.45
		ghost.BorderSizePixel = 0
		ghost.ZIndex = 6
		ghost.Visible = false
		ghost.Parent = frame
		extra = { forced = forced, hatching = hatching, left = left, right = right, readout = readout, ghost = ghost }
		;(m :: any).power = extra
		ShotMeter.setForced(m, 0.88)
		frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			ShotMeter.setForced(m, extra.from or 0.88)
		end)
	end
	if extra then
		extra.forced.Visible = power
		extra.left.Visible = power
		extra.right.Visible = power
		extra.readout.Visible = power
		if not power then
			extra.ghost.Visible = false
			-- the hoop / putt fill as it always was
			m.fill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
			m.fill.BackgroundTransparency = 0.84
		end
	end
	;(m :: any).applied = nil -- the next setCursor repaints in this mode
end

-- GOLF v2 (2026-10-21): the fill's colour by power, fn(p) -> r, g, b (GolfShot
-- passes GolfCourse.meterColour); nil = grey as before
function ShotMeter.setRamp(m: Meter, fn: ((number) -> (number, number, number))?)
	local extra = (m :: any).power
	if not extra then return end
	extra.ramp = fn
	;(m :: any).applied = nil
end

-- GOLF v2 (2026-10-21): the LAST tick at fraction f (nil hides it)
function ShotMeter.setGhost(m: Meter, f: number?)
	local extra = (m :: any).power
	if not extra then return end
	if typeof(f) ~= "number" or f ~= f then
		extra.ghost.Visible = false
		return
	end
	extra.ghost.Position = UDim2.fromScale(math.clamp(f, 0.01, 0.99), 0.5)
	extra.ghost.Visible = extra.forced.Visible
end

-- GOLF v2 (2026-10-21): POWER mode's per-cursor paint: the readout, the fill's colour, the tags
applyPower = function(m: Meter, f: number)
	local extra = (m :: any).power
	local p = math.clamp(f, 0, 1)
	extra.readout.Text = ("%d%%"):format(math.floor(p * 100 + 0.5))
	extra.readout.Position = UDim2.fromScale(math.clamp(p, 0.06, 0.94), -0.7) -- clear of the cursor's top (-0.6)
	if extra.ramp then
		local ok, r, g, b = pcall(extra.ramp, p)
		if ok and typeof(r) == "number" then
			m.fill.BackgroundColor3 = Color3.fromRGB(r, g, b)
			m.fill.BackgroundTransparency = 0.06
		end
	end
	-- the readout says POWER now; FORCED stays until the cursor comes near it
	extra.left.Visible = false
	extra.right.Visible = p < 0.62
end

-- the FORCED zone from `from` (a meter fraction) to the end
function ShotMeter.setForced(m: Meter, from: number)
	local extra = (m :: any).power
	if not extra then return end
	local f = math.clamp(from, 0, 1)
	extra.from = f
	-- (2026-10-18): the zone's paint rounds at the track's end (`shape`); the
	-- slashes' clip ends where the cap starts, each slash kept where it was
	place(m, extra.forced, f, 1)
	local W, H = m.frame.AbsoluteSize.X, m.frame.AbsoluteSize.Y
	local w = (1 - f) * W
	local s = if w > 0.5 then math.clamp((w - math.min(W, H) / 2) / w, 0, 1) else 1
	extra.hatching.Size = UDim2.fromScale(s, 1)
	for _, h in ipairs(extra.hatching:GetChildren()) do
		local x = h:GetAttribute("BS_HatchX")
		if h:IsA("Frame") and type(x) == "number" and s > 0 then
			h.Position = UDim2.fromScale(x / s, 0.5)
			h.Size = UDim2.fromScale(0.06 / s, 2.4)
		end
	end
end

return ShotMeter
