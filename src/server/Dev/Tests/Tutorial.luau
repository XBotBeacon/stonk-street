--!nonstrict
--[[
	Tutorial — 2026-10-11: the first-run tutorial's coach card, the parts
	that can be measured without a screen (UI/TutorialCoach, pure).

	The owner's friend could not finish step 5 on his phone ("the button on
	his phone for day five doesn't work"). These pin the fix:
	  placement   the card never sits on the control it points at (its keys
	              would take the tap), on the owner's window and on phones
	  thumbs      on a phone the card's keys are at least 44 px tall and its
	              text floor is 11 px (13 on a desktop)
	  step 5      ends however the trade ended (the row's CLOSE, the card's
	              CLOSE IT, a liquidation, the bell), and says what to press
	              in the player's own verb
	  counter     "1 / 7" on the card, and the funnel still reads the step

	The client half (the positions VIEW opening on a phone, the real
	AbsoluteSizes) needs a playtest; see the report in ISSUES / HANDOFF.
]]

local StarterPlayer = game:GetService("StarterPlayer")

local function coach()
	return require(StarterPlayer.StarterPlayerScripts.Client.UI.TutorialCoach)
end

-- the targets the tutorial rings, as they land on each screen (real px,
-- the coach gui's own origin; measured from the terminal's layout and
-- rounded outwards, ring padding included)
local CASES = {
	-- { label, screen w, screen h, target }
	{ "desktop: header BANK", 1393, 841, { x = 1080, y = 30, w = 160, h = 56 } },
	{ "desktop: leverage chip", 1393, 841, { x = 1030, y = 420, w = 70, h = 44 } },
	{ "desktop: LONG", 1393, 841, { x = 990, y = 640, w = 140, h = 64 } },
	{ "desktop: position row", 1393, 841, { x = 40, y = 640, w = 880, h = 44 } },
	{ "desktop: row CLOSE", 1393, 841, { x = 818, y = 640, w = 96, h = 40 } },
	{ "desktop: LIQ. row", 1393, 841, { x = 980, y = 560, w = 360, h = 40 } },
	{ "phone 844: row CLOSE", 844, 390, { x = 370, y = 170, w = 150, h = 50 } },
	{ "phone 844: LONG", 844, 390, { x = 560, y = 300, w = 120, h = 56 } },
	{ "phone 844: LIQ. row", 844, 390, { x = 560, y = 240, w = 260, h = 40 } },
	{ "phone 667: row CLOSE", 667, 375, { x = 293, y = 165, w = 120, h = 50 } },
	{ "phone 667: LONG", 667, 375, { x = 440, y = 290, w = 100, h = 56 } },
	{ "phone 926: row CLOSE", 926, 428, { x = 410, y = 180, w = 160, h = 50 } },
}

return {
	suite = "Tutorial",
	order = 99,
	tests = {
		{
			name = "the coach card never covers the control it points at, and stays on screen",
			run = function(t)
				local Coach = coach()
				for _, c in ipairs(CASES) do
					local tag, sw, sh, tg = c[1], c[2], c[3], c[4]
					local compact = sh < 600
					local cw, ch = Coach.cardSize(sw, sh, compact)
					local x, y = Coach.place({ w = sw, h = sh }, tg, { w = cw, h = ch })
					t.log(("%s: card %dx%d at %d,%d"):format(tag, cw, ch, x, y))
					t.eq(Coach.overlapArea({ x = x, y = y, w = cw, h = ch }, tg), 0, tag .. " card overlaps its target")
					t.assert(x >= 0 and y >= 0 and x + cw <= sw and y + ch <= sh, tag .. " card off screen")
				end
				-- no target: centred-ish, on screen
				local x, y = Coach.place({ w = 1393, h = 841 }, nil, { w = 417, h = 208 })
				t.assert(x > 400 and x < 600 and y > 100 and y + 208 < 841, "untargeted card is not centred")
			end,
		},
		{
			name = "on a phone the card's keys are a thumb tall and its text has a floor",
			run = function(t)
				local Coach = coach()
				for _, v in ipairs({ { 844, 390, true }, { 667, 375, true }, { 926, 428, true }, { 1393, 841, false }, { 1366, 768, false } }) do
					local cw, ch = Coach.cardSize(v[1], v[2], v[3])
					local row = if v[3] then Coach.BUTTON_ROW.compact else Coach.BUTTON_ROW.desktop
					local tag = ("%dx%d"):format(v[1], v[2])
					t.assert(ch * row >= Coach.MIN_TOUCH - 1e-6, ("%s: keys %.1f px tall"):format(tag, ch * row))
					t.assert(cw >= 250, ("%s: card only %d wide"):format(tag, cw))
					t.assert(cw <= v[1] and ch <= v[2], tag .. " card bigger than the screen")
				end
				t.eq(Coach.MIN_TEXT_COMPACT, 11, "phone text floor")
				t.eq(Coach.MIN_TEXT, 13, "desktop text floor")
			end,
		},
		{
			name = "step 5 ends however the trade is closed, and says what to press",
			run = function(t)
				local Coach = coach()
				local open = { { id = 1, asset = "BTC", side = 1 } }
				t.eq(Coach.positionGone(false, open), false, "an open trade is not over")
				t.eq(Coach.positionGone(true, open), true, "the row's CLOSE / CLOSE IT set the flag")
				t.eq(Coach.positionGone(false, {}), true, "liquidated or closed at the bell: no position left")
				t.eq(Coach.positionGone(false, nil), true, "no positions table at all")
				local h, bTouch, act = Coach.closeCopy(true)
				t.eq(h, "NOW TAKE IT", "title")
				t.eq(act, "CLOSE IT", "the card's own close key")
				t.assert(bTouch:find("Tap the red CLOSE", 1, true) ~= nil, "touch copy: " .. bTouch)
				t.assert(bTouch:find("CLOSE IT", 1, true) ~= nil, "touch copy names the card's key")
				local _, bMouse = Coach.closeCopy(false)
				t.assert(bMouse:find("Click the red CLOSE", 1, true) ~= nil, "desktop copy: " .. bMouse)
			end,
		},
		{
			name = "the card's counter reads 1 / 7 and the funnel still gets the step",
			run = function(t)
				local Coach = coach()
				t.eq(Coach.counter(1), "1 / 7", "counter")
				t.eq(Coach.counter(nil), "", "no counter on the joke beats")
				for n = 1, Coach.TOTAL do
					-- Telemetry.tutorialStep's own pattern
					local k = Coach.telemetryText(n):match("(%d+)%s*/%s*%d+")
					t.eq(tonumber(k), n, "telemetry step " .. n)
				end
			end,
		},
	},
}
