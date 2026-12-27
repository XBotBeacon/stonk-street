--!strict
--[[
	Scorecard — THE BACK NINE's co-op card (MINI GOLF, 2026-10-16; design
	§5.3, mock docs/mockups/minigolf/ui.png A and B).

	Where: the right rail, right-aligned under the heat chip (HudZones'
	`status` lane), clear of the hotbar (bottom-left), the put-away phone and
	the jump button. 214 design px wide, times HudZones' k (1 on a phone,
	1.6 at 1393x841, ONE HUD). Placed and sized in Scale of the root; only
	the text caps are px (never under 11 real px).

	What: the header THE BACK NINE / HOLE 2 · PAR 3; rows HOLE and PAR; then
	every golfer on the course (you first, at most 4 rows, the rest as
	"+2 MORE"); the TOT column relative to par (E, -1, +2). Under par is
	circled, over par boxed (real scorecard marks); a hole in one is the ONLY
	gold (a filled circle). The current hole's column is lit (white at 7%).
	Footer: STROKE 1 · QUIT · BALL CAM ON · C.

	Navy and white; labels grey, values white; gold only for an ace.

	GOLF v2 (2026-10-21): the holes are spread round the office, so a WHERE
	line under the grid names this hole's spot (HOLE 3 · BY THE PRINTER),
	and the card hides while a round is parked (the course is closed).

	  Scorecard.new(gui, root) -> card
	  card:update(data)   data = { hole, par, stroke, ballCam, more,
	                               rows = { { label, card = {n...}, me } } }
	  card:fit()          on a screen change
	  card:setShown(bool)
	  card.onQuit, card.onCam   callbacks (set by GolfShot.client)
	  card.frame          the Frame (GuiDump: "GolfScorecard")
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(script.Parent:WaitForChild("Theme"))
local HudZones = require(script.Parent:WaitForChild("HudZones"))
local InputHints = require(script.Parent:WaitForChild("InputHints"))
local GolfCourse = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GolfCourse"))

local C = Theme.C
local LABEL = Color3.fromRGB(154, 166, 196) -- grey the label, never the value
local WHITE = Color3.fromRGB(255, 255, 255)
local GOLD = Color3.fromRGB(232, 184, 74)
local GOLD_INK = Color3.fromRGB(26, 20, 4)
local MONO = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Bold)
local OSWALD = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)

local W_DESIGN = 214
local HEAD_H, ROW_H, FOOT_H, PAD = 24, 16, 18, 7
local WHERE_H = 15 -- GOLF v2 (2026-10-21)
local MAX_ROWS = 4
local NAME_W, TOT_W = 0.24, 0.13
local HOLES = #GolfCourse.HOLES

local Scorecard = {}
Scorecard.__index = Scorecard

local function label(parent: Instance, name: string, face: Font, colour: Color3, align: Enum.TextXAlignment?): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.BorderSizePixel = 0
	t.FontFace = face
	t.TextColor3 = colour
	t.TextWrapped = false
	t.TextScaled = true
	t.RichText = false
	t.Text = ""
	t.TextXAlignment = align or Enum.TextXAlignment.Center
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = 13
	c.MinTextSize = 11
	c.Parent = t
	t.Parent = parent
	return t
end

local function cap(t: TextLabel, maxPx: number)
	local c = t:FindFirstChildOfClass("UITextSizeConstraint")
	if c then
		c.MaxTextSize = math.max(math.floor(maxPx + 0.5), 11)
		c.MinTextSize = 11
	end
end

-- the column's x (scale of the grid) for hole k (1..5), or TOT (6)
local function colX(k: number): (number, number)
	local w = (1 - NAME_W - TOT_W) / HOLES
	if k > HOLES then return 1 - TOT_W, TOT_W end
	return NAME_W + (k - 1) * w, w
end

function Scorecard.new(gui: Instance, root: GuiObject): any
	local self = setmetatable({}, Scorecard)
	self.gui = gui
	self.root = root
	self.rowsShown = 0
	self.onQuit = nil :: (() -> ())?
	self.onCam = nil :: (() -> ())?

	local f = Instance.new("Frame")
	f.Name = "GolfScorecard"
	f.AnchorPoint = Vector2.new(1, 0)
	f.BackgroundColor3 = C.BG
	f.BackgroundTransparency = 0.1
	f.BorderSizePixel = 0
	f.Visible = false
	f.ZIndex = 4
	f.Parent = root
	local cr = Instance.new("UICorner")
	cr.CornerRadius = UDim.new(0, 10)
	cr.Parent = f
	local st = Instance.new("UIStroke")
	st.Color = C.EDGE
	st.Thickness = 1
	st.Transparency = 0.25
	st.Parent = f
	self.frame = f
	self.corner = cr

	-- header
	local title = label(f, "Title", OSWALD, WHITE, Enum.TextXAlignment.Left)
	title.Text = Theme.tracked("THE BACK NINE")
	local holeTxt = label(f, "HolePar", OSWALD, WHITE, Enum.TextXAlignment.Right)
	holeTxt.RichText = true
	self.title, self.holeTxt = title, holeTxt

	-- the grid
	local grid = Instance.new("Frame")
	grid.Name = "Grid"
	grid.BackgroundTransparency = 1
	grid.Parent = f
	self.grid = grid
	local lit = Instance.new("Frame")
	lit.Name = "CurrentHole"
	lit.BackgroundColor3 = WHITE
	lit.BackgroundTransparency = 0.93
	lit.BorderSizePixel = 0
	lit.ZIndex = 4
	lit.Parent = grid
	self.lit = lit

	self.rows = {}
	local function row(name: string): any
		local r = Instance.new("Frame")
		r.Name = name
		r.BackgroundTransparency = 1
		r.Parent = grid
		local cells = {}
		local nm = label(r, "Name", OSWALD, LABEL, Enum.TextXAlignment.Left)
		nm.Position = UDim2.fromScale(0, 0)
		nm.Size = UDim2.fromScale(NAME_W - 0.01, 1)
		nm.ZIndex = 6
		for k = 1, HOLES + 1 do
			local x, w = colX(k)
			local holder = Instance.new("Frame")
			holder.Name = if k > HOLES then "Tot" else ("H%d"):format(k)
			holder.BackgroundTransparency = 1
			holder.Position = UDim2.fromScale(x, 0)
			holder.Size = UDim2.fromScale(w, 1)
			holder.Parent = r
			-- the mark: a circle (under par), a box (over par), a gold disc (an ace)
			local mark = Instance.new("Frame")
			mark.Name = "Mark"
			mark.AnchorPoint = Vector2.new(0.5, 0.5)
			mark.Position = UDim2.fromScale(0.5, 0.5)
			mark.SizeConstraint = Enum.SizeConstraint.RelativeYY
			mark.Size = UDim2.fromScale(0.92, 0.92)
			mark.BackgroundTransparency = 1
			mark.BackgroundColor3 = GOLD
			mark.Visible = false
			mark.ZIndex = 5
			mark.Parent = holder
			local mc = Instance.new("UICorner")
			mc.CornerRadius = UDim.new(0.5, 0)
			mc.Parent = mark
			local ms = Instance.new("UIStroke")
			ms.Color = WHITE
			ms.Thickness = 1
			ms.Transparency = 0.15
			ms.Parent = mark
			local t = label(holder, "Value", MONO, WHITE)
			t.Size = UDim2.fromScale(1, 1)
			t.ZIndex = 6
			cells[k] = { holder = holder, text = t, mark = mark, corner = mc, stroke = ms }
		end
		return { frame = r, name = nm, cells = cells }
	end
	self.holeRow = row("HoleRow")
	self.parRow = row("ParRow")
	for k = 1, MAX_ROWS do self.rows[k] = row(("Golfer%d"):format(k)) end
	self.more = label(grid, "More", OSWALD, LABEL, Enum.TextXAlignment.Left)

	-- GOLF v2 (2026-10-21): WHERE this hole is (grey label, white value)
	local where = label(f, "Where", OSWALD, WHITE, Enum.TextXAlignment.Left)
	where.RichText = true
	self.where = where
	-- footer
	local stroke = label(f, "Stroke", OSWALD, WHITE, Enum.TextXAlignment.Left)
	stroke.RichText = true
	self.stroke = stroke
	local quit = Instance.new("TextButton")
	quit.Name = "Quit"
	quit.BackgroundTransparency = 1
	quit.Text = ""
	quit.AutoButtonColor = false
	quit.Parent = f
	local qt = label(quit, "Word", OSWALD, LABEL)
	qt.Size = UDim2.fromScale(1, 1)
	qt.Text = Theme.tracked("QUIT")
	self.quit, self.quitText = quit, qt
	quit.Activated:Connect(function()
		if self.onQuit then self.onQuit() end
	end)
	-- MINI GOLF (2026-10-17): GuiAudit at 844x390 (touch): QUIT was 38x18 and BALL CAM
	-- 84x18, under the 44 px touch floor; the house pad grows them on touch only
	InputHints.hitPad(quit, function()
		if self.onQuit then self.onQuit() end
	end)
	local cam = Instance.new("TextButton")
	cam.Name = "BallCam"
	cam.BackgroundTransparency = 1
	cam.Text = ""
	cam.AutoButtonColor = false
	cam.Parent = f
	local ct = label(cam, "Word", OSWALD, WHITE, Enum.TextXAlignment.Right)
	ct.Size = UDim2.fromScale(1, 1)
	ct.RichText = true
	self.cam, self.camText = cam, ct
	cam.Activated:Connect(function()
		if self.onCam then self.onCam() end
	end)
	InputHints.hitPad(cam, function()
		if self.onCam then self.onCam() end
	end)

	self:fit()
	return self
end

-- the card's height in design px for n golfer rows (+ the MORE line)
local function designH(n: number, more: boolean): number
	return PAD + HEAD_H + ROW_H * (2 + n + (if more then 1 else 0)) + 4 + WHERE_H + FOOT_H + PAD
end

function Scorecard:fit()
	local z = HudZones.get(self.gui)
	local k = z.k or 1
	local vp = z.vp
	local Wv, Hv = math.max(vp.X, 1), math.max(vp.Y, 1)
	local root = self.root
	local rw = math.max(root.AbsoluteSize.X, Wv)
	local ox = (rw - Wv) / 2
	local n = math.max(self.rowsShown, 1)
	local more = self.moreShown == true
	local wpx = W_DESIGN * k
	local hpx = designH(n, more) * k
	local s = z.status
	local right = s.x + s.w
	local top = s.y + s.h + 6 * k
	self.frame.Position = UDim2.fromScale((right + ox) / rw, top / Hv)
	self.frame.Size = UDim2.fromScale(wpx / rw, hpx / Hv)
	self.corner.CornerRadius = UDim.new(0, math.floor(10 * k + 0.5))
	-- inside, in Scale of the card
	local H = designH(n, more)
	local function y(px: number): number return px / H end
	local padX = 10 / W_DESIGN
	self.title.Position = UDim2.fromScale(padX, y(PAD))
	self.title.Size = UDim2.fromScale(0.5, y(HEAD_H - 6))
	self.holeTxt.Position = UDim2.fromScale(0.45, y(PAD + 2))
	self.holeTxt.Size = UDim2.fromScale(0.55 - padX, y(HEAD_H - 10))
	local gTop = PAD + HEAD_H
	local gH = ROW_H * (2 + n + (if more then 1 else 0))
	self.grid.Position = UDim2.fromScale(padX, y(gTop))
	self.grid.Size = UDim2.fromScale(1 - padX * 2, y(gH))
	local rows = 2 + n + (if more then 1 else 0)
	local function placeRow(r: any, idx: number)
		r.frame.Position = UDim2.fromScale(0, (idx - 1) / rows)
		r.frame.Size = UDim2.fromScale(1, 1 / rows)
	end
	placeRow(self.holeRow, 1)
	placeRow(self.parRow, 2)
	for i = 1, MAX_ROWS do
		local r = self.rows[i]
		r.frame.Visible = i <= self.rowsShown
		if i <= n then placeRow(r, 2 + i) end
	end
	self.more.Visible = more
	self.more.Position = UDim2.fromScale(0, (2 + n) / rows)
	self.more.Size = UDim2.fromScale(0.6, 1 / rows)
	local wTop = gTop + gH + 4
	self.where.Position = UDim2.fromScale(padX, y(wTop))
	self.where.Size = UDim2.fromScale(1 - padX * 2, y(WHERE_H - 2))
	local fTop = wTop + WHERE_H
	self.stroke.Position = UDim2.fromScale(padX, y(fTop))
	self.stroke.Size = UDim2.fromScale(0.34, y(FOOT_H))
	self.quit.Position = UDim2.fromScale(0.38, y(fTop))
	self.quit.Size = UDim2.fromScale(0.18, y(FOOT_H))
	self.cam.Position = UDim2.fromScale(0.56, y(fTop))
	self.cam.Size = UDim2.fromScale(0.44 - padX, y(FOOT_H))
	-- text caps: 13 design px, never under 11 real
	local maxPx = 13 * k
	for _, t in ipairs(self.frame:GetDescendants()) do
		if t:IsA("TextLabel") then cap(t, if t.Name == "Title" then 14 * k else maxPx) end
	end
end

function Scorecard:setShown(on: boolean)
	self.frame.Visible = on
end

local function rich(labelText: string, value: string): string
	return ('<font color="#9AA6C4">%s</font> %s'):format(Theme.tracked(labelText), value)
end

-- one cell: the strokes on hole k against its par
local function paint(cell: any, strokes: number?, par: number)
	local mark, text = cell.mark, cell.text
	mark.Visible = false
	mark.BackgroundTransparency = 1
	cell.stroke.Color = WHITE
	text.TextColor3 = WHITE
	if not strokes then
		text.Text = "·"
		text.TextColor3 = LABEL
		return
	end
	text.Text = tostring(strokes)
	if strokes == 1 then
		-- a hole in one: the card's only gold
		mark.Visible = true
		mark.BackgroundTransparency = 0
		cell.corner.CornerRadius = UDim.new(0.5, 0)
		cell.stroke.Color = GOLD
		text.TextColor3 = GOLD_INK
	elseif strokes < par then
		mark.Visible = true
		cell.corner.CornerRadius = UDim.new(0.5, 0)
	elseif strokes > par then
		mark.Visible = true
		cell.corner.CornerRadius = UDim.new(0.08, 0)
	end
end

function Scorecard:update(d: any)
	local n = math.min(#(d.rows or {}), MAX_ROWS)
	local moreN = math.max(tonumber(d.more) or 0, 0)
	local refit = n ~= self.rowsShown or (moreN > 0) ~= (self.moreShown == true)
	self.rowsShown = n
	self.moreShown = moreN > 0
	if refit then self:fit() end
	local hole = tonumber(d.hole) or 1
	local par = GolfCourse.HOLES[hole] and GolfCourse.HOLES[hole].par or 0
	self.holeTxt.Text = rich("HOLE", tostring(hole)) .. "  ·  " .. rich("PAR", tostring(par))
	-- HOLE / PAR rows
	self.holeRow.name.Text = Theme.tracked("HOLE")
	self.parRow.name.Text = Theme.tracked("PAR")
	for k = 1, HOLES + 1 do
		local hc, pc = self.holeRow.cells[k], self.parRow.cells[k]
		hc.mark.Visible, pc.mark.Visible = false, false
		hc.text.TextColor3, pc.text.TextColor3 = LABEL, WHITE
		if k > HOLES then
			-- MINI GOLF (2026-10-17): untracked; tracked it overflowed its 25 px column at 844x390
			hc.text.Text = "TOT"
			pc.text.Text = tostring(GolfCourse.PAR_TOTAL)
		else
			hc.text.Text = tostring(k)
			pc.text.Text = tostring(GolfCourse.HOLES[k].par)
		end
	end
	-- the golfers
	for i = 1, n do
		local r = self.rows[i]
		local g = d.rows[i]
		r.name.Text = Theme.tracked(if g.me then "YOU" else string.upper(tostring(g.label or "?")):sub(1, 8))
		r.name.TextColor3 = if g.me then WHITE else LABEL
		local card = g.card or {}
		for k = 1, HOLES do
			paint(r.cells[k], card[k], GolfCourse.HOLES[k].par)
		end
		local s, p, thru = GolfCourse.cardTotals(card)
		local tot = r.cells[HOLES + 1]
		tot.mark.Visible = false
		tot.text.TextColor3 = WHITE
		tot.text.Text = if thru > 0 then GolfCourse.relLabel(s - p) else "E"
	end
	self.more.Text = Theme.tracked(("+%d MORE"):format(moreN))
	-- the current hole's column
	local x, w = colX(math.clamp(hole, 1, HOLES))
	self.lit.Position = UDim2.fromScale(x, 0)
	self.lit.Size = UDim2.fromScale(w, 1)
	-- GOLF v2 (2026-10-21): where this hole is
	local w = if typeof(d.where) == "string" and d.where ~= "" then d.where else "THE BACK NINE"
	self.where.Text = rich(("HOLE %d"):format(hole), w)
	-- footer
	self.stroke.Text = rich("STROKE", tostring(tonumber(d.stroke) or 1))
	self.camText.Text = rich("BALL CAM", if d.ballCam then "ON" else "OFF") .. ' <font color="#9AA6C4">· C</font>'
end

-- probes: what the card says
function Scorecard:state(): any
	local out = { shown = self.frame.Visible, hole = self.holeTxt.Text, where = self.where.Text, rows = {} }
	for i = 1, self.rowsShown do
		local r = self.rows[i]
		local cells = {}
		for k = 1, HOLES + 1 do
			local c = r.cells[k]
			table.insert(cells, c.text.Text .. (if c.mark.Visible then (if c.mark.BackgroundTransparency < 0.5 then "(gold)" elseif c.corner.CornerRadius.Scale > 0.3 then "(o)" else "[]") else ""))
		end
		table.insert(out.rows, { name = r.name.Text, cells = cells })
	end
	local ap = self.frame.AbsolutePosition
	local as = self.frame.AbsoluteSize
	out.rect = { ap.X, ap.Y, as.X, as.Y }
	return out
end

return Scorecard
