--!strict
--[[
	TerminalLayout — where the trading terminal's canvas and bands go, as pure
	numbers. (L1b, 2026-10-04: OPEN_ITEMS D9.)

	UI/Terminal is authored in LOGICAL pixels on a canvas CANVAS_H tall, the
	same way UI/Menu is: the canvas frame is sized viewport / scale and a
	UIScale multiplies it back up, so a 14 px caption is 14 x scale real pixels
	at every window size instead of 14 on a phone and 14 on a 4K monitor.
	`scale` folds in the player's INTERFACE SCALE setting.

	Three layouts, chosen from the logical canvas, never from the device:

	  wide     the frame-05 layout. Chart left (66%), rail + order + session
	           right, positions under the chart. Needs ~700 logical px of
	           shell height.
	  compact  a short canvas (a phone in landscape, or INTERFACE SCALE above
	           ~1.1 on a laptop). Same two columns, but the metadata row is
	           dropped, the header is shorter, and POSITIONS is a toggle that
	           swaps the chart for the table — the band would otherwise eat the
	           chart whole.
	  narrow   a canvas narrower than it is wide enough for two columns
	           (portrait, a thin window). The chart takes the top, rail and
	           order sit side by side under it; positions are the toggle.

	Pure: no Instances, no services, so the Terminal suite can run it on the
	server for every viewport in its table (server/Dev/Tests/Terminal.luau).
]]

local TerminalLayout = {}

-- The logical height everything in Terminal.luau is drawn for. 768 so that a
-- 14-logical caption is >= 14 real px at 1366x768 AND at the owner's
-- 1393x841 (x1.095 there).
TerminalLayout.CANVAS_H = 768
-- How far the automatic fit may shrink or grow the canvas. 0.75 is the
-- Menu's floor: below it type stops being type.
TerminalLayout.SCALE_MIN = 0.75
TerminalLayout.SCALE_MAX = 2.0
-- Must match Save.luau / Menu.luau UI_SCALE_MIN/MAX.
TerminalLayout.USER_MIN = 0.75
TerminalLayout.USER_MAX = 1.5

-- Above CANVAS_H real pixels the canvas grows by only this share of the
-- extra height: a 1080p window gets 16.8 px captions (not 19.7) and the
-- other ~130 logical px go to the CHART, which is what a bigger screen is for.
TerminalLayout.GROW = 0.55
-- The canvas is never narrower than this many logical px (a portrait phone):
-- the header cannot fit in less. Type shrinks instead; nothing overlaps.
TerminalLayout.MIN_W = 600

-- Shell height (logical) below which the positions band no longer fits under
-- the chart and becomes a toggle.
TerminalLayout.COMPACT_BELOW = 690
-- Canvas aspect (w/h) below which the two columns stack.
TerminalLayout.NARROW_BELOW = 1.32

-- Margins round the shell, as fractions of the canvas, with the top kept clear
-- of Roblox's own topbar buttons (GuiService:GetGuiInset).
TerminalLayout.MARGIN_X = 0.035
TerminalLayout.MARGIN_Y = 0.035

--[[
	PHONE (2026-10-11). A landscape screen under PHONE_BELOW real px tall
	(UI/Screen's compact rule, the menu's SHORT_AT_PX) is a phone, and the
	terminal there is played with thumbs. What changes, all of it behind
	`c.phone` so a desktop window (>= 600 tall) never takes this path:

	  * the scale floor rises 0.75 -> PHONE_SCALE, so a 14-logical caption is
	    11.2 real px, not 10.5;
	  * the shell goes edge to edge, clear of the notch (opts.safeX) and the
	    home bar (opts.safeBottom), and its HEADER moves up into Roblox's top
	    strip beside Roblox's own buttons (opts.barL = TopbarInset.Min.X), the
	    way the compact menu's top bar does: that strip is 15% of a 390-tall
	    screen and was empty;
	  * every control is at least TOUCH real px (InputHints.MIN_TOUCH) in both
	    directions, or carries a hitPad that grows it there.
	`opts` is optional; without barL the header stays under the strip.
]]
TerminalLayout.PHONE_BELOW = 600
TerminalLayout.PHONE_SCALE = 0.80
TerminalLayout.TOUCH = 44          -- real px, a thumb (InputHints.MIN_TOUCH)
TerminalLayout.PHONE_EDGE = 4      -- logical px of shell margin top / bottom
TerminalLayout.PHONE_CHART = 0.56  -- the chart's share of the body width
-- the positions panel over the chart, without its rows: pad 4, warn 22,
-- gap 4, tabs (TOUCH), gap 4, pad 4. The caption row is dropped.
TerminalLayout.PHONE_POS_FIXED = 4 + 22 + 4 + 4 + 4
TerminalLayout.PHONE_ROW_MIN = 40  -- logical; under TOUCH the CLOSE gets a hitPad
-- MOBILE HUD (2026-10-14): with the panel under Roblox's buttons (opts.
-- topBelow) the chart is ~56 logical shorter, and four rows at 40 ran 8 px
-- past it. Rows may give height down to this floor (25.6 real px; the
-- row's CLOSE keeps its hitPad) before the panel overflows the chart.
TerminalLayout.PHONE_ROW_FLOOR = 32
function TerminalLayout.phoneRowMin(fit: number): number
	return math.min(TerminalLayout.PHONE_ROW_MIN, math.max(fit, TerminalLayout.PHONE_ROW_FLOOR))
end

-- PHONE: the order column, top to bottom, logical px. Padding 8 a side, the
-- why-line (18), then three thumb rows (stake, leverage, LONG/SHORT) around
-- the liquidation line (28).
-- ONE HUD (2026-10-14): tighter (was pad 8, cap 18, gap 5, pv 28; 247
-- logical at touch 55, now 227), so the MARKETS list above it shows 2.5+ rows.
-- The three thumb rows keep their full TOUCH height.
TerminalLayout.PHONE_ORDER = { pad = 5, cap = 16, gap = 3, pv = 24 }
function TerminalLayout.phoneOrderH(touch: number): number
	local o = TerminalLayout.PHONE_ORDER
	return 2 * o.pad + o.cap + 4 * o.gap + o.pv + 3 * touch
end

--[[
	ONE HUD (2026-10-14), the owner: the phone's MARKETS list showed "half of
	one option or 1/4 of it", so nobody could tell there were more. On a phone
	the right column now runs up beside the header (the header spans the chart
	column only), the order ticket is tighter (above), and the list's own
	frame is slimmer: `pad` its padding, `cap` the MARKETS caption row, `gap`
	under it, `row` one row (35 real; a hitPad makes 44), `sep` between the
	list and the ticket. phoneRailRows says how many rows show.
]]
function TerminalLayout.railUp(c: any): boolean
	return c.phone == true and (c.hdrLeft or 0) == 0
end
TerminalLayout.PHONE_RAIL = { pad = 4, cap = 18, gap = 2, row = 44, sep = 6 }
function TerminalLayout.phoneRailRows(rightH: number, touch: number): number
	local r = TerminalLayout.PHONE_RAIL
	local railH = rightH - TerminalLayout.phoneOrderH(touch) - r.sep
	return (railH - 2 * r.pad - r.cap - r.gap) / r.row
end

--[[
	PHONE: how the body splits. The right column must hold six leverage chips
	a thumb wide; the chart keeps PHONE_CHART of the width where that leaves
	room, and never less than half.
]]
function TerminalLayout.phoneSplit(IW: number, G: number, touch: number): (number, number)
	local need = 6 * touch + 5 * 3 + 2 * TerminalLayout.PHONE_ORDER.pad
	local rightW = math.floor(math.clamp(need, IW * (1 - TerminalLayout.PHONE_CHART), IW * 0.5))
	return IW - rightW - G, rightW
end

export type Canvas = {
	scale: number,      -- real px per logical px
	w: number, h: number, -- the logical canvas
	mode: string,       -- "wide" | "compact" | "narrow"
	shellX: number, shellY: number, shellW: number, shellH: number, -- logical
	phone: boolean?,    -- a landscape phone (see PHONE above)
	touch: number?,     -- phone: TOUCH in logical px
	hdrLeft: number?,   -- phone: where the header starts inside the shell's padding (logical)
	hdrH: number?,      -- phone: the header's height (logical), inside Roblox's strip when hdrLeft > 0
}

-- topBelow (MOBILE HUD v2, 2026-10-14): real px; when set, the phone shell
-- starts below it (Roblox's buttons' bottom + a gap) instead of putting its
-- header in Roblox's strip beside them (barL). The client passes it on
-- every phone; barL alone is the 10-11 layout, kept for its test.
export type Opts = { safeX: number?, safeBottom: number?, barL: number?, topBelow: number? }

function TerminalLayout.canvas(vpX: number, vpY: number, user: number?, insetY: number?, opts: Opts?): Canvas
	if vpX < 64 or vpY < 64 then
		vpX, vpY = 1366, 768
	end
	local u = math.clamp(tonumber(user) or 1, TerminalLayout.USER_MIN, TerminalLayout.USER_MAX)
	local fit = vpY / TerminalLayout.CANVAS_H
	if fit > 1 then
		fit = 1 + (fit - 1) * TerminalLayout.GROW
	end
	fit = math.clamp(fit, TerminalLayout.SCALE_MIN, TerminalLayout.SCALE_MAX)
	local phone = vpY < TerminalLayout.PHONE_BELOW and vpX >= vpY
	if phone then
		fit = math.max(fit, TerminalLayout.PHONE_SCALE)
	end
	local scale = fit * u
	scale = math.min(scale, vpX / TerminalLayout.MIN_W)
	local w = math.floor(vpX / scale)
	local h = math.floor(vpY / scale)

	local mx = math.floor(w * TerminalLayout.MARGIN_X)
	local my = math.floor(h * TerminalLayout.MARGIN_Y)
	-- Roblox's topbar (hamburger, chat, mic) sits over the top ~58 real px;
	-- the DAY box must not sit under it
	local top = math.max(my, math.ceil((tonumber(insetY) or 0) / scale) + 6)
	local shellW = w - 2 * mx
	local shellH = h - top - my

	local mode = "wide"
	if (w / math.max(h, 1)) < TerminalLayout.NARROW_BELOW then
		mode = "narrow"
	elseif shellH < TerminalLayout.COMPACT_BELOW then
		mode = "compact"
	end

	local c: Canvas = {
		scale = scale, w = w, h = h, mode = mode,
		shellX = mx, shellY = top, shellW = shellW, shellH = shellH,
	}
	if phone and mode ~= "narrow" then
		local o: Opts = opts or {}
		local G = 12 -- Theme.GUTTER: the shell's padding
		c.mode = "compact"
		c.phone = true
		c.touch = math.ceil(TerminalLayout.TOUCH / scale)
		local sx = math.ceil((tonumber(o.safeX) or 0) / scale)
		local sb = math.ceil((tonumber(o.safeBottom) or 0) / scale)
		local edge = TerminalLayout.PHONE_EDGE
		c.shellX = math.max(edge, sx)
		c.shellW = w - 2 * c.shellX
		local insetL = math.ceil((tonumber(insetY) or 0) / scale)
		local barL = tonumber(o.barL)
		local topBelow = tonumber(o.topBelow)
		if topBelow then
			-- MOBILE HUD v2 (2026-10-14), the approved mock (sheet.png §4):
			-- the panel owns the safe frame under Roblox's buttons, the
			-- header a thumb tall at its top, inside both notch lines
			c.shellY = math.ceil(topBelow / scale)
			c.hdrLeft = 0
			c.hdrH = math.max(56, (c.touch or 55) + 1)
		elseif barL and insetL >= 40 then
			-- the header rides in Roblox's strip, right of its buttons
			c.shellY = edge
			c.hdrLeft = math.max(0, math.ceil(barL / scale) + 4 - c.shellX - G)
			c.hdrH = math.max(insetL - edge - G - 2, 40)
		else
			c.shellY = top
			c.hdrLeft = 0
			c.hdrH = 56
		end
		c.shellH = h - c.shellY - math.max(edge, sb)
	end
	return c
end

--[[
	The band arithmetic Terminal:_relayout lays out, mirrored so the suite can
	check it without a screen (and the client probe checks the real thing).
	Everything logical. `pad` is the shell's UIPadding and the gap between
	panels (Theme.GUTTER); `posFixed` is the positions band without its rows,
	`posRow` one row, `rows` how many.
]]
export type Bands = {
	headerH: number,
	bodyY: number, bodyH: number,
	posDocked: boolean,   -- false: positions is a toggle over the chart
	posH: number, rowH: number,
	chartW: number, chartH: number,
	rightW: number, rightH: number,
	plotH: number,        -- the candles' own height
	metaRow: boolean,
}

function TerminalLayout.bands(c: Canvas, pad: number, posFixed: number, posRow: number, rows: number): Bands
	local G = pad
	local IW = c.shellW - 2 * G
	local IH = c.shellH - 2 * G
	local phone = c.phone == true
	local headerH = if phone then (c.hdrH or 56) else 64
	local bodyY = headerH + G
	local docked = (c.mode == "wide")
	local narrow = (c.mode == "narrow")
	local rowH = posRow
	local posH = posFixed + rows * rowH
	local bodyH = IH - bodyY - (docked and (posH + G) or 0)

	local chartW, chartH, rightW, rightH
	if phone then
		chartW, rightW = TerminalLayout.phoneSplit(IW, G, c.touch or 55)
		-- ONE HUD (2026-10-14): the right column runs up beside the header
		-- (not on the 10-11 barL path, whose header rides in Roblox's strip)
		chartH, rightH = bodyH, bodyH + (if TerminalLayout.railUp(c) then headerH + G else 0)
	elseif narrow then
		chartW, chartH = IW, math.floor(bodyH * 0.52 - G / 2)
		rightW, rightH = IW, bodyH - chartH - G
	else
		local cw = if docked then 0.66 else 0.62
		chartW, chartH = math.floor(IW * cw - G / 2), bodyH
		rightW = IW - chartW - G
		rightH = docked and (bodyH + G + posH) or bodyH
	end
	if phone then
		-- PHONE: the panel over the chart below its head, rows a thumb tall
		-- where they fit (never under PHONE_ROW_MIN; a hitPad covers the rest)
		local t = c.touch or 55
		local fixed = TerminalLayout.PHONE_POS_FIXED + t
		local overlayH = chartH - G - 56
		local fit = math.floor((overlayH - fixed) / rows)
		rowH = math.clamp(fit, TerminalLayout.phoneRowMin(fit), t)
		posH = fixed + rows * rowH
	elseif not docked then
		local overlayH = chartH - G - 46
		rowH = math.clamp(math.floor((overlayH - posFixed) / rows), 24, posRow)
		posH = posFixed + rows * rowH
	end
	local meta = docked or (narrow and chartH >= 380)
	local plotTop = 56 + (meta and 45 or 0) + 24 + 3
	local plotH = chartH - 2 * G - (plotTop + 22 + 30 + 6)

	return {
		headerH = headerH, bodyY = bodyY, bodyH = bodyH,
		posDocked = docked, posH = posH, rowH = rowH,
		chartW = chartW, chartH = chartH, rightW = rightW, rightH = rightH,
		plotH = plotH, metaRow = meta,
	}
end

return TerminalLayout
