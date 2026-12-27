--!nonstrict
--[[
	UiCorners — CORNERS (2026-10-18). No square corner pokes out of rounded
	UI, on any screen, at any of the four sizes.

	The owner saw a dark SQUARE block at the put-away phone's top-left, outside
	its gold-stroked rounded handset (a filled child with no UICorner; a
	ClipsDescendants clip is a rectangle, never the parent's rounding). Her
	words: "make sure an issue like that is not possible for anything else".

	The measuring is Shared.CornerLint, on the CLIENT (the server cannot see
	AbsolutePosition). The suite drives the client's UI/CornerProbe through
	ReplicatedStorage.BS_UiProbe (a RemoteFunction, made here, Studio only),
	as _CameraProbe does: each state is set, then CornerLint scans every
	enabled ScreenGui. Sizes: 1393x841 desktop, 1024x768 iPad (touch),
	844x390 (touch, a 47 px notch) and 667x375 (touch).

	Intentional cases live in CornerLint.ALLOW, each with its reason.
	No answer from the client is a SKIP, never a pass.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SIZES = {
	{ w = 1393, h = 841, touch = false },
	{ w = 1024, h = 768, touch = true },
	{ w = 844, h = 390, touch = true, safeX = 47 },
	{ w = 667, h = 375, touch = true },
}

local function rf(t): RemoteFunction
	if not RunService:IsStudio() then t.skip("the corner probe is Studio-only") end
	local f = ReplicatedStorage:FindFirstChild("BS_UiProbe")
	if not f then
		f = Instance.new("RemoteFunction")
		f.Name = "BS_UiProbe"
		f.Parent = ReplicatedStorage
		task.wait(0.5) -- the client hooks it on ChildAdded
	end
	return f :: RemoteFunction
end

local function call(t, plr, cmd: string, arg: any?, wait: number?): any
	local f = rf(t)
	local done, res = false, nil
	task.spawn(function()
		local ok, r = pcall(function() return f:InvokeClient(plr, cmd, arg) end)
		res = if ok then r else { error = tostring(r) }
		done = true
	end)
	local t0 = os.clock()
	while not done and os.clock() - t0 < (wait or 15) do task.wait(0.05) end
	if not done or res == nil then t.skip("the client's corner probe did not answer " .. cmd .. " (UI/CornerProbe not loaded? resync)") end
	if typeof(res) == "table" and res.error then t.fail(cmd .. ": " .. tostring(res.error)) end
	return res
end

--[[
	For every size: set the screen, then each state's steps, scan, undo.
	`states` = { { name, steps = { {cmd, arg}... }, undo = { ... }, roots?, need? } }
	`need` = "Gui" or "Gui/FrameName" that must be drawing something in that
	state (proof it was really on screen; a blank scan is not a pass).
	Fails with each unique offender once, with where it was seen; logs the
	unique count per size.
]]
local function sweep(t, plr, states)
	local order, where = {}, {}
	t.cleanup(function() pcall(call, t, plr, "clear") end)
	-- FLAKES (2026-10-22): from a clean screen. A paycheck an earlier suite's run end
	-- sent (shown DELAY s after it lands) covers every gui, new ones included; in the
	-- full run it switched these states off ("draws nothing", "0 backdrop(s) seen").
	call(t, plr, "clear")
	for _, sz in ipairs(SIZES) do
		call(t, plr, "view", sz)
		local here = {}
		for _, st in ipairs(states) do
			for _, s in ipairs(st.steps or {}) do call(t, plr, s[1], s[2]) end
			if st.need then
				local gui, name = string.match(st.need, "^([^/]+)/?(.*)$")
				local n0 = call(t, plr, "shown", { gui = gui, name = if name ~= "" then name else nil })
				t.assert((tonumber(n0) or 0) > 0, ("%dx%d %s: %s draws nothing (the state never showed)"):format(sz.w, sz.h, st.name, st.need))
			end
			local r = call(t, plr, "scan", { roots = st.roots, max = 60 })
			for line in string.gmatch(r.text, "[^\n]+") do
				if not string.find(line, "^offenders=") then
					if not where[line] then
						where[line] = {}
						table.insert(order, line)
					end
					table.insert(where[line], ("%dx%d %s"):format(sz.w, sz.h, st.name))
					here[line] = true
				end
			end
			for _, s in ipairs(st.undo or {}) do call(t, plr, s[1], s[2]) end
		end
		local n = 0
		for _ in pairs(here) do n += 1 end
		t.log(("%dx%d: %d offenders"):format(sz.w, sz.h, n))
	end
	call(t, plr, "clear")
	if #order > 0 then
		local lines = {}
		for _, line in ipairs(order) do
			local w = where[line]
			table.insert(lines, ("%s  [%s%s]"):format(line, table.concat(w, ", ", 1, math.min(#w, 3)), if #w > 3 then (", +" .. (#w - 3)) else ""))
		end
		t.fail(("%d square corners:\n%s"):format(#order, table.concat(lines, "\n")))
	end
end

--[[
	FULL BLEED (REAL DEVICE, 2026-10-21): every backdrop covers the screen
	and, grown by Shared.FullBleed.SIM (left/right 47, bottom 21, topbar
	58), a device's insets: her phone showed the menu's grey, the
	terminal's dim and the paycheck's dark stopping short. Same sizes, same
	states machinery; `need` here is a backdrop count (proof it was there).
]]
local function sweepBleed(t, plr, states)
	local bad = {}
	t.cleanup(function() pcall(call, t, plr, "clear") end)
	-- FLAKES (2026-10-22): from a clean screen. A paycheck an earlier suite's run end
	-- sent (shown DELAY s after it lands) covers every gui, new ones included; in the
	-- full run it switched these states off ("draws nothing", "0 backdrop(s) seen").
	call(t, plr, "clear")
	for _, sz in ipairs(SIZES) do
		call(t, plr, "view", sz)
		for _, st in ipairs(states) do
			for _, s in ipairs(st.steps or {}) do call(t, plr, s[1], s[2]) end
			local r = call(t, plr, "bleed", { roots = st.roots, max = 20 })
			t.assert((tonumber(r.backdrops) or 0) >= (st.need or 1),
				("%dx%d %s: %d backdrop(s) seen, expected %d (the state never showed)"):format(sz.w, sz.h, st.name, tonumber(r.backdrops) or 0, st.need or 1))
			if (tonumber(r.count) or 0) > 0 then
				table.insert(bad, ("%dx%d %s: %s"):format(sz.w, sz.h, st.name, r.text))
			end
			for _, s in ipairs(st.undo or {}) do call(t, plr, s[1], s[2]) end
		end
		t.log(("%dx%d: %d states"):format(sz.w, sz.h, #states))
	end
	call(t, plr, "clear")
	if #bad > 0 then t.fail(("%d short backdrops: %s"):format(#bad, table.concat(bad, " | "))) end
end

local function inRun(t)
	local plr = t.needPlayer()
	t.startRun()
	local Probe = require(game:GetService("ServerScriptService").Server.Dev.Tests._CameraProbe)
	Probe.ready(t, plr)
	return plr
end

return {
	suite = "UiCorners",
	order = 96,
	tests = {
		{
			name = "the lint: a square child in a rounded stroked card is caught, a fitting UICorner is not",
			timeout = 40,
			run = function(t)
				local plr = t.needPlayer()
				call(t, plr, "clear") -- FLAKES (2026-10-22): no paycheck over the fixture (see sweep)
				-- a fixture gui, made on the server (it replicates into PlayerGui)
				local g = Instance.new("ScreenGui")
				g.Name = "BS_CornerFixture"
				g.IgnoreGuiInset = true
				g.ResetOnSpawn = false
				local card = Instance.new("Frame")
				card.Name = "Card"
				card.Position = UDim2.fromOffset(100, 100)
				card.Size = UDim2.fromOffset(200, 120)
				card.BorderSizePixel = 0
				local cc = Instance.new("UICorner")
				cc.CornerRadius = UDim.new(0, 16)
				cc.Parent = card
				local st = Instance.new("UIStroke")
				st.Thickness = 2
				st.Parent = card
				card.Parent = g
				local strip = Instance.new("Frame")
				strip.Name = "Strip"
				strip.Size = UDim2.new(1, 0, 0, 30)
				strip.BorderSizePixel = 0
				strip.Parent = card
				local inset = Instance.new("Frame")
				inset.Name = "Inset"
				inset.Position = UDim2.new(0, 2, 1, -32)
				inset.Size = UDim2.new(1, -4, 0, 30)
				inset.BorderSizePixel = 0
				local ic = Instance.new("UICorner")
				ic.CornerRadius = UDim.new(0, 4)
				ic.Parent = inset
				inset.Parent = card
				g.Parent = plr:WaitForChild("PlayerGui")
				t.cleanup(function() g:Destroy() end)
				task.wait(1)
				local function scan()
					local r = call(t, plr, "scan", { roots = { "BS_CornerFixture" }, max = 10 })
					t.log(r.text)
					return r
				end
				local r = scan()
				t.assert(string.find(r.text, "stroke TL BS_CornerFixture.Card.Strip", 1, true), "the square strip's TL corner was not caught")
				t.assert(string.find(r.text, "stroke TR BS_CornerFixture.Card.Strip", 1, true), "the square strip's TR corner was not caught")
				t.assert(string.find(r.text, "BS_CornerFixture.Card.Inset", 1, true), "the 2 px inset with a 4 px radius was not caught (R - inset = 14 fits)")
				-- the fixes: the strip gets the card's radius, the inset R - 2
				local sc = Instance.new("UICorner")
				sc.CornerRadius = UDim.new(0, 16)
				sc.Parent = strip
				ic.CornerRadius = UDim.new(0, 14)
				-- and a clipping parent does NOT round its children
				card.ClipsDescendants = true
				local img = Instance.new("Frame")
				img.Name = "Clipped"
				img.Position = UDim2.fromOffset(-10, 40)
				img.Size = UDim2.new(1, 20, 0, 90)
				img.BorderSizePixel = 0
				img.Parent = card
				task.wait(0.6)
				r = scan()
				t.assert(not string.find(r.text, "Card.Strip", 1, true), "the strip with the card's radius still flagged")
				t.assert(not string.find(r.text, "Card.Inset", 1, true), "the inset with R - inset still flagged")
				t.assert(string.find(r.text, "clip BL BS_CornerFixture.Card.Clipped", 1, true), "a child cut square by the clip was not caught")
				img:Destroy()
				task.wait(0.4)
				r = scan()
				t.eq(r.count, 0, "the fixed fixture")
			end,
		},
		{
			-- REAL DEVICE (2026-10-21)
			name = "FullBleed: the lint catches a Scale(1, 1) scrim on device insets, and passes its bleed",
			timeout = 40,
			run = function(t)
				local plr = t.needPlayer()
				call(t, plr, "clear") -- FLAKES (2026-10-22): no paycheck over the fixture (see sweep)
				local g = Instance.new("ScreenGui")
				g.Name = "BS_BleedFixture"
				g.IgnoreGuiInset = true
				g.ResetOnSpawn = false
				g.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
				local f = Instance.new("Frame")
				f.Name = "Scrim"
				f.BackgroundColor3 = Color3.new(0, 0, 0)
				f.BackgroundTransparency = 0.4
				f.BorderSizePixel = 0
				f.Size = UDim2.fromScale(1, 1)
				f:SetAttribute("BS_Backdrop", true)
				f.Parent = g
				g.Parent = plr:WaitForChild("PlayerGui")
				t.cleanup(function() g:Destroy() end)
				task.wait(1)
				local r = call(t, plr, "bleed", { roots = { "BS_BleedFixture" } })
				t.log(r.text)
				t.eq(r.backdrops, 1, "the fixture's scrim is a backdrop")
				t.assert(string.find(r.text, "BS_BleedFixture.Scrim left short", 1, true), "a Scale(1, 1) scrim was not caught short on the left under simulated insets")
				t.assert(string.find(r.text, "under simulated insets", 1, true), "no simulated-insets line")
				-- the bleed (what UI/Screen.fullBleed adds), made here
				for _, sp in ipairs({
					{ "BS_Bleed_T", UDim2.new(0, -4000, 0, -4000), UDim2.new(1, 8000, 0, 4000) },
					{ "BS_Bleed_B", UDim2.new(0, -4000, 1, 0), UDim2.new(1, 8000, 0, 4000) },
					{ "BS_Bleed_L", UDim2.new(0, -4000, 0, 0), UDim2.new(0, 4000, 1, 0) },
					{ "BS_Bleed_R", UDim2.new(1, 0, 0, 0), UDim2.new(0, 4000, 1, 0) },
				}) do
					local b = Instance.new("Frame")
					b.Name = sp[1]
					b.Position = sp[2]
					b.Size = sp[3]
					b.BackgroundColor3 = Color3.new(0, 0, 0)
					b.BackgroundTransparency = 0.4
					b.BorderSizePixel = 0
					b.Parent = f
				end
				g.ClipToDeviceSafeArea = false
				task.wait(0.6)
				r = call(t, plr, "bleed", { roots = { "BS_BleedFixture" } })
				t.log(r.text)
				t.eq(r.count, 0, "the bled scrim")
			end,
		},
		{
			name = "FullBleed: the menu and the paycheck at four sizes",
			timeout = 240,
			run = function(t)
				local plr = t.needPlayer()
				sweepBleed(t, plr, {
					{ name = "menu TITLE", steps = { { "menu", "TITLE" } }, roots = { "BrokeStreetMenu" } },
					{ name = "menu SHOP", steps = { { "menu", "SHOP" } }, roots = { "BrokeStreetMenu" } },
					{ name = "paycheck", steps = { { "payday", "LOST" } }, undo = { { "payday", false } }, roots = { "BS_Payday" } },
				})
			end,
		},
		{
			name = "FullBleed: the terminal, the desk shop, the paycheck, vending at four sizes",
			timeout = 240,
			run = function(t)
				local plr = inRun(t)
				sweepBleed(t, plr, {
					{ name = "terminal", steps = { { "fake", "termOpen" } }, undo = { { "fake", "termClose" } }, roots = { "TradingTerminal" } },
					{ name = "desk shop", steps = { { "shop", true } }, undo = { { "shop", false } }, roots = { "BrokeStreetOverlay" } },
					{ name = "paycheck over the HUD", steps = { { "payday", "WON" } }, undo = { { "payday", false } }, roots = { "BS_Payday" } },
					{ name = "vending", steps = { { "vend", true } }, undo = { { "vend", false } }, roots = { "BS_VendingProbe" } },
				})
			end,
		},
		{
			name = "the menu screens at four sizes",
			timeout = 240,
			run = function(t)
				local plr = t.needPlayer()
				local states = {}
				for _, s in ipairs({ "TITLE", "PLAY", "SOLO", "BROWSE", "LOBBY", "SHOP", "SHOP:ROBUX", "CAREER", "LEADERBOARD", "SETTINGS" }) do
					table.insert(states, { name = s, steps = { { "menu", s } }, roots = { "BrokeStreetMenu" }, need = "BrokeStreetMenu" })
				end
				-- REAL DEVICE (2026-10-21): the paycheck has its own gui now (UI/Payday's host)
				for _, s in ipairs({ "WON", "LOST" }) do
					table.insert(states, { name = "PAYDAY:" .. s, steps = { { "payday", s } }, undo = { { "payday", false } }, roots = { "BS_Payday" }, need = "BS_Payday" })
				end
				table.insert(states, { name = "(menu off)", steps = { { "menu", false } }, roots = {} })
				sweep(t, plr, states)
			end,
		},
		{
			name = "the HUD and the phone: put away, open on every app, aside",
			timeout = 240,
			run = function(t)
				local plr = inRun(t)
				local states = {
					{ name = "phone put away", steps = { { "phone", "closed" } }, need = "BrokeStreetOverlay/Phone" },
					{ name = "phone open HOME", steps = { { "phone", "open:HOME" } }, need = "BrokeStreetOverlay/Phone" },
					{ name = "phone open NEWS", steps = { { "phone", "open:NEWS" } }, need = "BrokeStreetOverlay/Phone" },
					{ name = "phone open MARKET", steps = { { "phone", "open:MARKET" } }, need = "BrokeStreetOverlay/Phone" },
					{ name = "phone open MESSAGES", steps = { { "phone", "open:MESSAGES" } }, need = "BrokeStreetOverlay/Phone" },
					{ name = "phone open CALLS", steps = { { "phone", "open:CALLS" } }, need = "BrokeStreetOverlay/Phone" },
					{ name = "phone aside", steps = { { "phone", "aside" } }, need = "BrokeStreetOverlay/Phone", undo = { { "phone", "closed" } } },
				}
				sweep(t, plr, states)
			end,
		},
		{
			name = "the pop-ups: title card, pushes, the call card, cut-ins, toasts",
			timeout = 300,
			run = function(t)
				local plr = inRun(t)
				local states = {}
				for _, f in ipairs({ "day", "event", "call", "news", "inbox", "arrest", "liq", "quota", "toast" }) do
					table.insert(states, { name = f, steps = { { "fake", f } }, need = "BrokeStreetOverlay" })
				end
				sweep(t, plr, states)
			end,
		},
		{
			name = "the desk: the terminal and the desk shop",
			timeout = 240,
			run = function(t)
				local plr = inRun(t)
				sweep(t, plr, {
					{ name = "terminal", steps = { { "fake", "termOpen" } }, undo = { { "fake", "termClose" } }, need = "TradingTerminal" },
					{ name = "desk shop", steps = { { "shop", true } }, undo = { { "shop", false } }, need = "BrokeStreetOverlay/DeskShop" },
				})
			end,
		},
		{
			name = "the hotbar, the bag, vending, the how-to card, the golf scorecard",
			timeout = 240,
			run = function(t)
				local plr = inRun(t)
				sweep(t, plr, {
					{ name = "hotbar", steps = {}, need = "BS_Hotbar" },
					{ name = "bag", steps = { { "bag", true } }, undo = { { "bag", false } }, need = "BS_Hotbar" },
					{ name = "vending", steps = { { "vend", true } }, undo = { { "vend", false } }, need = "BS_VendingProbe" },
					{ name = "how-to card", steps = { { "howto", "PROD_SNACK" } }, undo = { { "howto", false } }, need = "BS_HowToCard" },
					{
						name = "golf scorecard",
						steps = { { "force", { gui = "BS_GolfShot", name = "GolfScorecard", on = true } } },
						undo = { { "force", { gui = "BS_GolfShot", name = "GolfScorecard", on = false } } },
						need = "BS_GolfShot/GolfScorecard",
					},
				})
			end,
		},
		{
			-- (2026-10-18): the shared shot meter (UI/ShotMeter: the hoop, the
			-- desk putt, mini golf), held by each client's own probe at 0 / 2 /
			-- 50 / 100 %, its bands against both ends and inside both caps (golf
			-- has no bands: its FORCED zone runs to the right end)
			name = "the shot meters: hoop, putt, golf at 0 / 50 / 100 % with the bands at both ends",
			timeout = 420,
			run = function(t)
				local plr = inRun(t)
				local states = {}
				for _, mt in ipairs({
					{ probe = "BS_HoopProbe", gui = "BS_HoopShot", bands = { "lo", "hi", "cap" } },
					{ probe = "BS_PuttProbe", gui = "BS_PuttShot", bands = { "lo", "hi", "cap" } },
					{ probe = "BS_GolfProbe", gui = "BS_GolfShot", bands = { "none" } },
				}) do
					for _, b in ipairs(mt.bands) do
						for _, f in ipairs({ 0, 0.02, 0.5, 1 }) do
							table.insert(states, {
								name = ("%s %s %d%%"):format(mt.gui, b, f * 100),
								steps = { { "meter", { probe = mt.probe, f = f, bands = b } } },
								roots = { mt.gui },
								need = mt.gui .. "/Charge",
							})
						end
					end
					states[#states].undo = { { "meter", { probe = mt.probe, off = true } } }
				end
				sweep(t, plr, states)
			end,
		},
		{
			name = "the tutorial's cards",
			timeout = 300,
			run = function(t)
				local plr = t.needPlayer()
				-- the film waits on tweens, and a GUI tween only steps on a rendered
				-- frame: a hidden Studio window would leave it waiting forever
				local frames = call(t, plr, "rendering")
				local bad, lines = 0, {}
				t.cleanup(function()
					pcall(call, t, plr, "tutorial", "skip")
					pcall(call, t, plr, "clear")
					pcall(call, t, plr, "snap", false)
				end)
				if (tonumber(frames) or 0) < 3 then
					-- FLAKES (2026-10-22): a hidden Studio freezes EVERY tween (measured:
					-- RenderStepped 0/s, a 1 s tween still at 0 after 2 s). This used to
					-- skip; now the tutorial, its terminal and Theme run on snapped tweens
					-- (shared/TweenSnap: each goal written at once), so the film plays on
					-- Heartbeat and every card is measured at rest, as on a drawn screen.
					t.log(("Studio is not drawing (RenderStepped %s in 0.5 s): snapped tweens"):format(tostring(frames)))
					call(t, plr, "snap", true)
				end
				for _, sz in ipairs(SIZES) do
					call(t, plr, "view", sz)
					call(t, plr, "tutorial", "start")
					local n, seen, shownMax = 0, {}, 0
					for _ = 1, 12 do
						task.wait(1.5)
						local r = call(t, plr, "scan", { roots = { "BS_TutorialCoach", "BS_TutorialTerminal" }, max = 30 })
						shownMax = math.max(shownMax, r.painted or 0)
						if r.count > 0 and not seen[r.text] then
							seen[r.text] = true
							n = math.max(n, r.count)
							table.insert(lines, ("%dx%d: %s"):format(sz.w, sz.h, r.text))
						end
					end
					local ended = call(t, plr, "tutorial", "skip", 15)
					t.assert(ended == true, "the tutorial did not end on SKIP")
					t.assert(shownMax > 0, "the tutorial drew nothing")
					t.log(("%dx%d: %d offenders (painted up to %d)"):format(sz.w, sz.h, n, shownMax))
					bad += n
				end
				call(t, plr, "clear")
				if bad > 0 then t.fail(("%d square corners:\n%s"):format(bad, table.concat(lines, "\n"))) end
			end,
		},
	},
}
