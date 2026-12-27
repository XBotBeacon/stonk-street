--!strict
--[[
	TutorialCoach — the first-run tutorial's arithmetic, with no Instances in
	it (2026-10-11), so Dev/Tests/Tutorial can check it without a screen and
	lune can run it.

	Why it exists: a friend of the owner's could not get past step 5 on his
	phone ("the button on his phone for day five doesn't work"). Two causes,
	both fixed in UI/Tutorial and pinned here:
	  * the coach card was placed by three hard-coded rules and could land
	    ON the thing it pointed at, and a card's buttons swallow the tap;
	    `place` now tries every side and never overlaps the target when any
	    side has room
	  * the step only ended through the row's CLOSE; `positionGone` is the
	    one test for "the trade is over", however it got closed

	Everything is in real px of the coach's ScreenGui (it IgnoreGuiInset);
	UI/Tutorial turns the answers into Scale.
]]

local Coach = {}

Coach.TOTAL = 7
-- A thumb: Screen.MIN_TOUCH / InputHints.MIN_TOUCH, the same 44.
Coach.MIN_TOUCH = 44

-- Text floors (the owner's rule): 11 px on a phone, 13 on a desktop.
Coach.MIN_TEXT_COMPACT = 11
Coach.MIN_TEXT = 13

-- The subtle counter on the card: "1 / 7".
function Coach.counter(n: number?): string
	if not n then return "" end
	return ("%d / %d"):format(n, Coach.TOTAL)
end

-- What Telemetry.tutorialStep parses (it reads "(%d+) / %d+"); the old
-- caption, kept so the funnel's history lines up across the restyle.
function Coach.telemetryText(n: number): string
	return ("YOUR FIRST DAY  ·  %d / %d"):format(n, Coach.TOTAL)
end

--[[
	The card's size for a screen, real px. A phone (compact: under 600 tall)
	gets a card big enough to read at 11 px and with buttons a thumb tall;
	a desktop gets a calm one. The button row is BUTTON_ROW of the height,
	so the height is never under MIN_TOUCH / BUTTON_ROW.
]]
Coach.BUTTON_ROW = { compact = 0.27, desktop = 0.22 }
function Coach.cardSize(sw: number, sh: number, compact: boolean): (number, number)
	if compact then
		-- 0.40 of the width: on a 667-844 phone that is the room LEFT of the
		-- positions row's CLOSE (the chart column's right edge), so step 5's
		-- card fits beside the button instead of on it
		local w = math.clamp(math.floor(sw * 0.40), 260, 360)
		local h = math.max(168, math.ceil(Coach.MIN_TOUCH / Coach.BUTTON_ROW.compact))
		w = math.min(w, sw - 16)
		h = math.min(h, sh - 16)
		return w, h
	end
	local w = math.clamp(math.floor(sw * 0.3), 380, 470)
	local h = math.max(math.floor(w * 0.5), math.ceil(Coach.MIN_TOUCH / Coach.BUTTON_ROW.desktop))
	w = math.min(w, sw - 24)
	h = math.min(h, sh - 24)
	return w, h
end

export type Rect = { x: number, y: number, w: number, h: number }

local function overlapArea(a: Rect, b: Rect): number
	local ox = math.min(a.x + a.w, b.x + b.w) - math.max(a.x, b.x)
	local oy = math.min(a.y + a.h, b.y + b.h) - math.max(a.y, b.y)
	if ox <= 0 or oy <= 0 then return 0 end
	return ox * oy
end
Coach.overlapArea = overlapArea

--[[
	Where the card goes: beside `target`, never on it.

	`screen` and `card` are { w, h }; `target` is the (ringed) rect, or nil
	for a centred card. Tries the sides in the order that reads best for
	where the target is (the header gets the card under it, the right-hand
	column gets it on its left, the rest get it above), clamps each onto the
	screen, and takes the first one that does not touch the target. If no
	side has room (a tiny window) it takes the one that covers the least.
	Returns the card's top-left, real px.
]]
function Coach.place(screen: { w: number, h: number }, target: Rect?, card: { w: number, h: number },
	gap: number?, margin: number?): (number, number)
	local sw, sh, cw, ch = screen.w, screen.h, card.w, card.h
	local g = gap or 12
	local m = margin or 8
	local function clampX(x: number): number return math.clamp(x, m, math.max(m, sw - m - cw)) end
	local function clampY(y: number): number return math.clamp(y, m, math.max(m, sh - m - ch)) end
	if not target then
		return clampX((sw - cw) / 2), clampY(sh * 0.42 - ch / 2)
	end
	local t = target
	local cx, cy = t.x + t.w / 2, t.y + t.h / 2
	local sides: { [string]: () -> (number, number) } = {
		below = function() return clampX(cx - cw / 2), t.y + t.h + g end,
		above = function() return clampX(cx - cw / 2), t.y - g - ch end,
		left = function() return t.x - g - cw, clampY(cy - ch / 2) end,
		right = function() return t.x + t.w + g, clampY(cy - ch / 2) end,
	}
	local order
	if cy < sh * 0.3 then
		order = { "below", "left", "right", "above" }
	elseif cx > sw * 0.62 then
		order = { "left", "above", "below", "right" }
	else
		order = { "above", "below", "left", "right" }
	end
	-- then the four corners, for a target too central for any side
	sides.topLeft = function() return m, m end
	sides.topRight = function() return sw - m - cw, m end
	sides.bottomLeft = function() return m, sh - m - ch end
	sides.bottomRight = function() return sw - m - cw, sh - m - ch end
	for _, k in ipairs({ "topLeft", "topRight", "bottomLeft", "bottomRight" }) do
		table.insert(order, k)
	end
	local bestX, bestY, bestA = clampX((sw - cw) / 2), clampY((sh - ch) / 2), math.huge
	for _, k in ipairs(order) do
		local x, y = sides[k]()
		local onScreen = x >= m - 0.5 and y >= m - 0.5 and x + cw <= sw - m + 0.5 and y + ch <= sh - m + 0.5
		-- pushed back on screen, it may now sit on the target: that is what
		-- the overlap test below catches
		x, y = clampX(x), clampY(y)
		local a = overlapArea({ x = x, y = y, w = cw, h = ch }, t)
		if a <= 0 and onScreen then
			return x, y
		end
		if a < bestA then
			bestX, bestY, bestA = x, y, a
		end
	end
	return bestX, bestY
end

--[[
	Step 5's copy: what to press, in the player's own verb, and that the
	card's own button does it too (the owner, 2026-10-11: "It's not very
	specific on what happens / how to close").
]]
function Coach.closeCopy(touch: boolean): (string, string, string)
	local verb = if touch then "Tap" else "Click"
	return "NOW TAKE IT",
		("%s the red CLOSE on your trade to bank it, or %s CLOSE IT here. Before it turns. It always turns.")
			:format(verb, string.lower(verb)),
		"CLOSE IT"
end

--[[
	Is the lesson's trade over? Whatever ended it: the row's CLOSE, the
	card's CLOSE IT, CLOSE ALL, a liquidation or the bell all leave either
	the `closed` flag set or no position open. Step 5 waits on this, never
	on one button.
]]
function Coach.positionGone(closed: boolean, positions: { any }?): boolean
	if closed then return true end
	return positions == nil or positions[1] == nil
end

return Coach
