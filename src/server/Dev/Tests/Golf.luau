--!nonstrict
--[[
	Golf — THE BACK NINE (MINI GOLF, 2026-10-16;
	docs/MINIGOLF_DESIGN_2026-10-16.md §7, docs/MINIGOLF_CODE_2026-10-16.md).

	1-15  PURE: shared/GolfCourse's sim and rules. The checks themselves are
	      Dev/GolfChecks (lune runs the same ones at full counts:
	      tools/golf_sim_check.luau); here at SCALE of the random sweeps.
	16-28 STUDIO e2e (the tester's own body; Studio data is read-only, and
	      golf pays nothing, so nothing is saved):
	      16 TAKE A PUTTER   17 a stroke   18 holed -> next tee   19 the cap
	      20 quit / left / idle   21 a respawn mid-roll   22 PlayerRemoving
	      23 two golfers   24 refusals   25 luck   26 the board   27 the build
	      28 clearances
	29-33 PURE, GOLF v2 (2026-10-21): placement, the tuning untouched, the
	      phase windows, the meter's colours, the signs (Dev/GolfChecks)
	34-36 STUDIO e2e, GOLF v2: 34 the bell parks a round and the next window
	      puts it back   35 a roll in flight at the bell is settled   36 looks
	      (skins, the trail, the pass) and the sim never reads them
	The e2e tests open the course themselves (Golf:_setOpen) when the phase
	has it closed, and put the phase's state back after.

	    hook:Invoke("tests", "run", "Golf")
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local SCALE = 0.1 -- of lune's counts (500 / 10,000 strokes): a suite run stays quick

local function GC()
	return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GolfCourse"))
end
local function Defs()
	return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("InteractDefs"))
end
local function Checks()
	return require(ServerScriptService.Server.Dev:WaitForChild("GolfChecks"))
end

local function cfg(t)
	local G = t.Config.INTERACT.GOLF
	if not G then t.skip("Config.INTERACT.GOLF missing (ConfigLate)") end
	if G.ENABLED == false then t.skip("GOLF.ENABLED is false") end
	return G
end

-- ── e2e helpers ──
local function setup(t)
	t.needStudio("plays a round with the tester's own body (Studio only)")
	local G = cfg(t)
	local it = t.needService("interact")
	local golf = it.golf
	if not golf then t.skip("Interactables has no golf (Services/Golf failed to load?)") end
	if not golf.course then t.skip("the course did not build (see the [Golf] / [GolfCourseBuild] lines)") end
	local plr, char, root, hum = t.needCharacter()
	local home = root.CFrame
	-- GOLF v2 (2026-10-21): the course is out only between trading days; open it for the test
	local wasOpen = golf.open
	if not (golf.open and golf.course) then golf:_setOpen(true, "test") end
	if not golf.course then t.skip("the course did not build (see the [Golf] / [GolfCourseBuild] lines)") end
	local function clear()
		local rec = golf.rounds[plr.Name]
		if rec then golf:_abandon(rec, "closed") end
		golf:_takePutterBack(plr)
		it.cooldowns[tostring(plr.UserId) .. ":" .. Defs().ID.GOLF] = nil
		it.cooldowns[tostring(plr.UserId) .. ":" .. Defs().ID.GOLF_BALL] = nil
	end
	t.cleanup(function()
		clear()
		local r = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
		if r and r == root then root.CFrame = home end
		if not wasOpen then golf:_setOpen(false, "test done") end
	end)
	clear()
	return G, it, golf, plr, char, root, hum
end

local function standAt(root, hum, pos: Vector3)
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = CFrame.new(pos.X, 0.2 + hum.HipHeight + root.Size.Y / 2 + 0.1, pos.Z)
end

local function take(t, it, golf, plr, root, hum)
	local rack = golf.rack
	t.assert(rack and rack.Parent, "no rack (GLF_ProShop)")
	standAt(root, hum, rack:GetPivot().Position + Vector3.new(1.5, 0, 0))
	t.wait(0.1)
	it.cooldowns[tostring(plr.UserId) .. ":" .. Defs().ID.GOLF] = nil
	golf:request(plr, 1, "take", { kind = Defs().ID.GOLF })
	return t.waitFor(function() return golf.rounds[plr.Name] end, 3, "TAKE A PUTTER started no round")
end

local function recordFX(t, it)
	local got = {}
	local cls = getmetatable(it)
	local orig = cls and cls._fire or it._fire
	it._fire = function(self, name, payload)
		table.insert(got, { name = name, p = payload })
		return orig(self, name, payload)
	end
	t.cleanup(function() it._fire = nil end)
	return got
end

local function last(got, name)
	for k = #got, 1, -1 do
		if got[k].name == name then return got[k].p end
	end
	return nil
end

-- step up to the ball (stood 1.4 studs off it)
local function address(t, golf, plr, rec, root, hum)
	local b = rec.ball.Position
	standAt(root, hum, b + Vector3.new(0, 0, 1.4))
	t.wait(0.1)
	golf:request(plr, 2, "address", { kind = Defs().ID.GOLF_BALL })
	t.waitFor(function() return rec.addressed end, 2, "address refused")
end

-- a stroke at yaw `aim` IN THE HOLE'S FRAME with power p (the hold as the client
-- would send it). GOLF v2 (2026-10-21): the client sends a world yaw, so turn it.
local function stroke(golf, plr, rec, aim: number, p: number)
	local period = GC().K("METER", "PERIOD")
	local held = p * period / 2
	rec.lastStroke = -math.huge
	golf:request(plr, 2, "charge", {})
	rec.chargeAt = os.clock() - held
	golf:request(plr, 2, "stroke", { held = held, aim = GC().yawToWorld(rec.hole, aim), at = Workspace:GetServerTimeNow() })
end

local function waitRest(t, rec)
	t.waitFor(function() return not rec.rolling end, 18, "the roll never ended")
end

local function ballShown(rec): boolean
	for _, v in ipairs(rec.vis or {}) do
		if v[1].Parent and v[1].Transparency < 1 then return true end
	end
	return false
end

local tests = {}

-- 1-15: the pure checks
for _, c in ipairs(Checks().list) do
	table.insert(tests, {
		name = c.name,
		timeout = 120,
		run = function(t)
			cfg(t)
			c.run(GC(), t, SCALE)
		end,
	})
end

table.insert(tests, {
	name = "16 TAKE A PUTTER: the putter in the hotbar, the ball on tee 1, BSGolfOn",
	run = function(t)
		local _, it, golf, plr, _, root, hum = setup(t)
		local rec = take(t, it, golf, plr, root, hum)
		t.assert(it:_carries(plr, "GOLF_PUTTER"), "no GOLF_PUTTER in the hotbar or the bag")
		t.eq(rec.hole, 1, "hole")
		t.eq(rec.strokes, 0, "strokes")
		t.assert(rec.ball and rec.ball.Parent, "no ball")
		local onTee = false
		for _, s in ipairs(GC().teeSpots(1)) do
			if math.abs(rec.pos[1] - s[1]) + math.abs(rec.pos[2] - s[2]) < 1e-6 then onTee = true end
		end
		t.assert(onTee, ("the ball is not on a tee-1 spot: (%.2f, %.2f)"):format(rec.pos[1], rec.pos[2]))
		t.eq(plr:GetAttribute("BSGolfOn"), true, "BSGolfOn")
		t.eq(plr:GetAttribute("BSGolfCard"), "-,-,-,-,-", "BSGolfCard")
		t.eq(rec.ball:GetAttribute("BSGolfOwner"), plr.Name, "the ball's owner")
		local w = GC().at(rec.hole, rec.pos[1], rec.pos[2], 0)
		t.near((rec.ball.Position - w).Magnitude, 0, 0.01, "the ball part at its (u, v)")
		-- taking again: the same round, the putter back if it went
		golf:_takePutterBack(plr)
		it.cooldowns[tostring(plr.UserId) .. ":" .. Defs().ID.GOLF] = nil
		golf:request(plr, 1, "take", { kind = Defs().ID.GOLF })
		t.waitFor(function() return it:_carries(plr, "GOLF_PUTTER") end, 3, "the putter did not come back")
		t.eq(golf.rounds[plr.Name], rec, "a second take started a new round")
	end,
})

table.insert(tests, {
	name = "17 address -> stroke: GOLF_STROKE to all, the ball hidden then shown at rest, the stroke counts",
	timeout = 40,
	run = function(t)
		local _, it, golf, plr, _, root, hum = setup(t)
		local rec = take(t, it, golf, plr, root, hum)
		local got = recordFX(t, it)
		golf:devPlace(plr.Name, 4, 1.5, 2.25, 0)
		address(t, golf, plr, rec, root, hum)
		t.eq(plr.Character:GetAttribute("BSGolfPose"), "ADDRESS", "the pose at address")
		t.assert(it:_holding(plr, "GOLF_PUTTER"), "the putter is not in the hand at address")
		stroke(golf, plr, rec, 0, 0.3)
		local p = last(got, Defs().FX.GOLF_STROKE)
		t.assert(p ~= nil, "no GOLF_STROKE fired")
		t.eq(rec.strokes, 1, "strokes")
		t.assert(rec.rolling, "not rolling")
		t.assert(not ballShown(rec), "the real ball is still shown during the roll")
		t.eq(p.who, plr.Name, "who (Player.Name)")
		t.eq(p.label, plr.DisplayName, "label (DisplayName)")
		t.assert(#p.pts >= 6 and #p.pts % 3 == 0, "pts")
		t.eq(plr.Character:GetAttribute("BSGolfPose"), "STRIKE", "the pose at the strike")
		waitRest(t, rec)
		if p.outcome ~= "IN" then
			t.assert(ballShown(rec), "the ball did not come back")
			t.near(rec.pos[1], p.rest[1], 1e-6, "rest u")
			t.near(rec.pos[2], p.rest[2], 1e-6, "rest v")
			local w = GC().at(rec.hole, p.rest[1], p.rest[2], p.pts[#p.pts])
			t.near((rec.ball.Position - w).Magnitude, 0, 0.02, "the ball part at rest")
		end
		t.eq(plr:GetAttribute("BSGolfStroke"), 1, "BSGolfStroke")
	end,
})

table.insert(tests, {
	name = "18 holed: the callout payload, the card cell, the ball on the next tee after NEXT_TEE_DELAY",
	timeout = 40,
	run = function(t)
		local G, it, golf, plr, _, root, hum = setup(t)
		local rec = take(t, it, golf, plr, root, hum)
		local got = recordFX(t, it)
		golf:devPlace(plr.Name, 4, 5.3, 2.7, 1)
		address(t, golf, plr, rec, root, hum)
		stroke(golf, plr, rec, 0, 0.2)
		waitRest(t, rec)
		local h = last(got, Defs().FX.GOLF_HOLED)
		t.assert(h ~= nil, "no GOLF_HOLED (the short putt missed?)")
		if not h then return end
		t.eq(h.hole, 4, "hole")
		t.eq(h.strokes, 2, "strokes")
		t.eq(h.word, "PAR", "the word (2 on a par 2)")
		t.eq(h.gold, false, "no gold for a par")
		t.eq(GC().parseCard(plr:GetAttribute("BSGolfCard"))[4], 2, "the card's cell")
		t.wait((G.ROUND and G.ROUND.NEXT_TEE_DELAY or 2) + 0.6)
		t.eq(rec.hole, 5, "the next hole")
		t.eq(rec.strokes, 0, "strokes reset")
		t.assert(ballShown(rec), "the ball is not shown on the next tee")
		local onTee = false
		for _, s in ipairs(GC().teeSpots(5)) do
			if math.abs(rec.pos[1] - s[1]) + math.abs(rec.pos[2] - s[2]) < 1e-6 then onTee = true end
		end
		t.assert(onTee, "not on a tee-5 spot")
	end,
})

table.insert(tests, {
	name = "19 the cap: par + 3 without holing -> TAKE THE MULLIGAN, scored par + 3",
	timeout = 40,
	run = function(t)
		local G, it, golf, plr, _, root, hum = setup(t)
		local rec = take(t, it, golf, plr, root, hum)
		local got = recordFX(t, it)
		local par = GC().HOLES[4].par
		local cap = par + (G.ROUND and G.ROUND.CAP_OVER_PAR or 3)
		golf:devPlace(plr.Name, 4, 2.0, 2.25, cap - 1)
		address(t, golf, plr, rec, root, hum)
		stroke(golf, plr, rec, math.pi, 0.15) -- away from the cup
		waitRest(t, rec)
		local h = last(got, Defs().FX.GOLF_HOLED)
		t.assert(h ~= nil, "no GOLF_HOLED at the cap")
		if not h then return end
		t.eq(h.capped, true, "capped")
		t.eq(h.word, "TAKE THE MULLIGAN", "the word")
		t.eq(h.strokes, cap, "scored par + 3")
		t.eq(GC().parseCard(plr:GetAttribute("BSGolfCard"))[4], cap, "the card's cell")
		t.wait((G.ROUND and G.ROUND.NEXT_TEE_DELAY or 2) + 0.6)
		t.eq(rec.hole, 5, "on to the next tee")
	end,
})

table.insert(tests, {
	name = "20 QUIT / leaving / idle: the ball and putter go, nothing is posted",
	timeout = 40,
	run = function(t)
		local G, it, golf, plr, _, root, hum = setup(t)
		local R = G.ROUND or {}
		local board = golf.board
		local lastBefore = board and board:GetAttribute("BSGolfLast")
		for _, how in ipairs({ "quit", "left", "idle" }) do
			local rec = take(t, it, golf, plr, root, hum)
			local ball = rec.ball
			if how == "quit" then
				golf:request(plr, 2, "quit", {})
			elseif how == "left" then
				local c = GC().box(rec.hole) -- GOLF v2: from the hole your ball is on
				standAt(root, hum, c + Vector3.new((R.LEAVE_DIST or 30) + 20, 0, 0))
				rec.outSince = os.clock() - (R.LEAVE_GRACE or 15) - 1
				golf:_watch()
			else
				rec.lastActive = os.clock() - (R.IDLE_ABANDON or 180) - 1
				golf:_watch()
			end
			t.eq(golf.rounds[plr.Name], nil, how .. ": the round is still there")
			t.assert(ball.Parent == nil, how .. ": the ball is still there")
			t.wait(0.2)
			t.assert(not it:_carries(plr, "GOLF_PUTTER"), how .. ": the putter is still carried")
			t.eq(plr:GetAttribute("BSGolfOn"), nil, how .. ": BSGolfOn")
			if board then t.eq(board:GetAttribute("BSGolfLast"), lastBefore, how .. ": the board's LAST ROUND moved") end
		end
	end,
})

table.insert(tests, {
	name = "21 a respawn mid-roll keeps the round (the stroke counts, the putter comes back)",
	timeout = 60,
	run = function(t)
		local _, it, golf, plr, _, root, hum = setup(t)
		local rec = take(t, it, golf, plr, root, hum)
		golf:devPlace(plr.Name, 4, 1.5, 2.25, 0)
		address(t, golf, plr, rec, root, hum)
		stroke(golf, plr, rec, 0, 0.5)
		t.assert(rec.rolling, "not rolling")
		plr:LoadCharacter()
		t.waitFor(function() return plr.Character and plr.Character:FindFirstChild("HumanoidRootPart") end, 8, "no new body")
		waitRest(t, rec)
		t.eq(golf.rounds[plr.Name], rec, "the round was lost")
		t.eq(rec.strokes, 1, "the stroke did not count")
		t.waitFor(function() return it:_carries(plr, "GOLF_PUTTER") end, 5, "the putter did not come back")
	end,
})

table.insert(tests, {
	name = "22 PlayerRemoving cleans up the round and the ball",
	run = function(t)
		local _, it, golf, plr, _, root, hum = setup(t)
		local rec = take(t, it, golf, plr, root, hum)
		local ball = rec.ball
		golf:onPlayerRemoving(plr)
		t.eq(golf.rounds[plr.Name], nil, "the round")
		t.assert(ball.Parent == nil, "the ball")
	end,
})

table.insert(tests, {
	name = "23 two golfers keep separate state",
	timeout = 40,
	run = function(t)
		local _, it, golf, plr, _, root, hum = setup(t)
		local others = {}
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= plr and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then table.insert(others, p) end
		end
		if #others == 0 then t.skip("needs a second client (Studio: Test > Clients and Servers, 2 players)") end
		local b = others[1]
		local bRoot = b.Character.HumanoidRootPart
		local bHum = b.Character:FindFirstChildOfClass("Humanoid")
		local bHome = bRoot.CFrame
		t.cleanup(function()
			local r = golf.rounds[b.Name]
			if r then golf:_abandon(r, "closed") end
			golf:_takePutterBack(b)
			if bRoot.Parent then bRoot.CFrame = bHome end
		end)
		local recA = take(t, it, golf, plr, root, hum)
		local recB = take(t, it, golf, b, bRoot, bHum)
		t.assert(recA ~= recB, "one record for two golfers")
		t.assert(recA.ball ~= recB.ball, "one ball for two golfers")
		t.assert(recA.order ~= recB.order, "the same tint")
		golf:devPlace(plr.Name, 4, 1.5, 2.25, 0)
		address(t, golf, plr, recA, root, hum)
		stroke(golf, plr, recA, 0, 0.3)
		waitRest(t, recA)
		t.eq(recA.strokes, 1, "A's stroke")
		t.eq(recB.strokes, 0, "B's strokes moved")
		t.eq(recB.hole, 1, "B's hole moved")
	end,
})

table.insert(tests, {
	name = "24 refused: a stroke during a roll, a stroke from 6 studs, no round of your own",
	timeout = 40,
	run = function(t)
		local _, it, golf, plr, _, root, hum = setup(t)
		local rec = take(t, it, golf, plr, root, hum)
		golf:devPlace(plr.Name, 4, 1.5, 2.25, 0)
		address(t, golf, plr, rec, root, hum)
		stroke(golf, plr, rec, 0, 0.5)
		t.assert(rec.rolling, "not rolling")
		rec.addressed = true
		stroke(golf, plr, rec, 0, 0.5)
		t.eq(rec.strokes, 1, "a stroke during the roll counted")
		rec.addressed = false
		waitRest(t, rec)
		-- (2026-10-18): the half-power stroke sometimes holes out (an ace
		-- on hole 4 moves the round on, so the next address found no ball).
		-- Put the ball back on hole 4 with that one stroke counted, whatever
		-- the roll did.
		golf:devPlace(plr.Name, 4, 1.5, 2.25, 1)
		address(t, golf, plr, rec, root, hum)
		local b = rec.ball.Position
		standAt(root, hum, b + Vector3.new(0, 0, 6))
		t.wait(0.1)
		stroke(golf, plr, rec, 0, 0.5)
		t.eq(rec.strokes, 1, "a stroke from 6 studs counted")
		-- no round: address does not make one, and nothing rolls
		golf:request(plr, 2, "quit", {})
		golf:request(plr, 2, "address", { kind = Defs().ID.GOLF_BALL })
		t.eq(golf.rounds[plr.Name], nil, "an address without a round made one")
	end,
})

table.insert(tests, {
	name = "25 luck: decays, ENABLED; between days it is banked and paid at the bell; no run, none",
	timeout = 40,
	run = function(t)
		local G, it, golf, plr, _, root, hum = setup(t)
		local grants = {}
		local origH, origPhase = it._luckHandler, it.phase
		local origEnabled = G.LUCK.ENABLED
		local origRun = golf._runLive
		t.cleanup(function()
			it._luckHandler = origH
			it.phase = origPhase
			G.LUCK.ENABLED = origEnabled
			golf._runLive = origRun
			golf.luckLog[plr.Name] = nil
			golf.bankedLuck[plr.Name] = nil
		end)
		it._luckHandler = function(s) table.insert(grants, s) return 99 end
		it.phase = t.Config.PHASE.TRADING
		G.LUCK.ENABLED = true
		golf.luckLog[plr.Name] = nil
		t.eq((golf:_luck(plr.Name, 15)), 15, "the first")
		t.eq((golf:_luck(plr.Name, 15)), 8, "halved")
		t.eq((golf:_luck(plr.Name, 15)), 4, "halved again")
		local s, why = golf:_luck(plr.Name, 15)
		t.eq(s, 0, "under MIN_GRANT")
		t.eq(why, "cooldown", "why")
		-- GOLF v2 (2026-10-21): between trading days, with a run going: banked for the bell
		golf.luckLog[plr.Name] = nil
		golf.bankedLuck[plr.Name] = nil
		table.clear(grants)
		it.phase = t.Config.PHASE.SHOP
		golf._runLive = function() return true end
		s, why = golf:_luck(plr.Name, 15)
		t.eq(s, 15, "banked seconds")
		t.eq(why, "bell", "why: paid at the bell")
		t.eq(#grants, 0, "nothing paid before the bell")
		t.eq(golf.bankedLuck[plr.Name], 15, "the bank")
		golf:_payBanked()
		t.eq(#grants, 1, "paid at the bell")
		t.eq(grants[1], 15, "the bell's grant")
		t.eq(golf.bankedLuck[plr.Name], nil, "the bank is empty")
		-- no run (the lobby, the menu place): nothing
		golf._runLive = function() return false end
		golf.luckLog[plr.Name] = nil
		s, why = golf:_luck(plr.Name, 15)
		t.eq(why, "offclock", "no run, no bell")
		it.phase = t.Config.PHASE.TRADING
		G.LUCK.ENABLED = false
		s, why = golf:_luck(plr.Name, 15)
		t.eq(why, "off", "ENABLED false")
		G.LUCK.ENABLED = true
		-- a real hole in one between days: 15 at the bell, the card says so
		golf._runLive = function() return true end
		it.phase = t.Config.PHASE.SHOP
		golf.luckLog[plr.Name] = nil
		table.clear(grants)
		local rec = take(t, it, golf, plr, root, hum)
		local got = recordFX(t, it)
		golf:devPlace(plr.Name, 4, 5.3, 2.7, 0)
		address(t, golf, plr, rec, root, hum)
		stroke(golf, plr, rec, 0, 0.2)
		waitRest(t, rec)
		local h = last(got, Defs().FX.GOLF_HOLED)
		t.assert(h and h.word == "HOLE IN ONE", "no hole in one")
		if h then
			t.eq(h.luck, 15, "the hole in one's luck")
			t.eq(h.noLuck, "bell", "at the bell")
			t.eq(h.gold, true, "a hole in one is gold")
		end
		t.eq(#grants, 0, "not paid before the bell")
	end,
})

table.insert(tests, {
	name = "26 the board: a round updates BEST / LAST; a new run's PREP resets it, a later day's does not",
	timeout = 30,
	run = function(t)
		local _, it, golf, plr, _, root, hum = setup(t)
		local board = golf.board
		if not board then t.skip("no GLF_Board") end
		local saved = table.clone(golf.today)
		t.cleanup(function()
			golf.today = saved
			golf:_syncBoard()
		end)
		golf.today = { best = 0, bestBy = "", bestLabel = "", bestRel = 0, aces = 0, aceLast = "", last = 0, lastLabel = "", lastRel = 0 }
		local rec = take(t, it, golf, plr, root, hum)
		rec.card = { 2, 3, 2, 2, 2 }
		rec.hole = 5
		golf:_finish(rec)
		t.eq(board:GetAttribute("BSGolfBest"), 11, "BEST ROUND TODAY")
		t.eq(board:GetAttribute("BSGolfBestBy"), plr.Name, "by (Player.Name)")
		t.eq(board:GetAttribute("BSGolfBestLabel"), plr.DisplayName, "the label travels in the record")
		t.eq(board:GetAttribute("BSGolfBestRel"), -1, "relative to par")
		t.eq(board:GetAttribute("BSGolfLast"), 11, "LAST ROUND")
		-- GOLF v2 (2026-10-21): rounds span the intermissions now; only a NEW RUN resets
		-- (onPhase keeps the course's open state: PREP opens it, the test opened it already)
		golf:onPhase(t.Config.PHASE.PREP, { newRun = false })
		t.eq(board:GetAttribute("BSGolfBest"), 11, "a later day's PREP keeps BEST")
		golf:onPhase(t.Config.PHASE.PREP, { newRun = true })
		t.eq(board:GetAttribute("BSGolfBest"), 0, "a new run's PREP resets BEST")
		t.eq(board:GetAttribute("BSGolfAces"), 0, "a new run's PREP resets the aces")
	end,
})

table.insert(tests, {
	name = "27 the build: rails on the walls, felt top 0.2, the lowest blade tip 0.3, the door gap, the chair",
	run = function(t)
		cfg(t)
		local it = t.needService("interact")
		local golf = it.golf
		if not golf then t.skip("no golf") end
		-- GOLF v2 (2026-10-21): open it for the measurement if the phase has it closed
		local wasOpen = golf.open
		if not golf.course then golf:_setOpen(true, "test") end
		t.cleanup(function() if not wasOpen then golf:_setOpen(false, "test done") end end)
		if not golf.course then t.skip("no course") end
		local G = GC()
		local course = golf.course
		for i = 1, #G.HOLES do
			local holeM = course:FindFirstChild(("GLF_Hole%d"):format(i))
			t.assert(holeM, "no GLF_Hole" .. i)
			if not holeM then continue end
			-- the felt's top
			for _, d in ipairs(holeM:GetChildren()) do
				if d:IsA("BasePart") and (d.Name == "GLF_Felt" or d.Name == "GLF_FeltApproach") then
					t.near(d.Position.Y + d.Size.Y / 2, 0.2, 0.005, ("hole %d %s top"):format(i, d.Name))
					t.eq(d.CanCollide, true, "the felt collides")
				end
			end
			-- every railed wall has a rail whose inner face is on the wall line
			local rails = {}
			local railM = holeM:FindFirstChild("GLF_Rails")
			for _, d in ipairs(railM and railM:GetChildren() or {}) do
				if d:IsA("BasePart") and d.Name == "GLF_Rail" then
					table.insert(rails, { cf = d.CFrame, size = d.Size })
				elseif d:IsA("Model") then
					local cf, size = d:GetBoundingBox()
					table.insert(rails, { cf = cf, size = size, mesh = true })
				end
			end
			for _, w in ipairs(G.walls(i)) do
				if not w.rail or w.ground then continue end
				local mid = G.at(i, (w.a[1] + w.b[1]) / 2, (w.a[2] + w.b[2]) / 2, nil, 0.3)
				local inner = mid -- the wall line
				local ok, best = false, math.huge
				for _, r in ipairs(rails) do
					local lp = r.cf:PointToObjectSpace(inner)
					if math.abs(lp.X) <= r.size.X / 2 + 0.01 and math.abs(lp.Y) <= r.size.Y / 2 + 0.35 then
						-- the near face along the rail's thinnest horizontal axis
						local off = if r.mesh then math.min(math.abs(math.abs(lp.Z) - r.size.Z / 2), math.abs(math.abs(lp.X) - r.size.X / 2))
							else math.abs(math.abs(lp.Z) - r.size.Z / 2)
						best = math.min(best, off)
						if off <= 0.02 then ok = true end
					end
				end
				t.assert(ok, ("hole %d: the wall (%.2f, %.2f)-(%.2f, %.2f) has no rail face within 0.02 (best %.3f)")
					:format(i, w.a[1], w.a[2], w.b[1], w.b[2], best))
			end
		end
		-- the windmill's lowest blade tip (Parts hub at rest; a mesh hub: its bounds)
		-- MINI GOLF (2026-10-17): the mesh hub is a Model of three parts turned by BSGolfPhase
		-- (-pi/4: its blades are an X at rest); measure it as the client draws it at blade-down
		local hub = course:FindFirstChild("GLF_WM_HubSpin", true) or course:FindFirstChild("GLF_WM_Hub", true)
		t.assert(hub ~= nil, "no GLF_WM_Hub")
		if hub then
			local axle = hub:GetAttribute("BSGolfAxle")
			local turn = CFrame.new()
			if typeof(axle) == "CFrame" then
				turn = axle * CFrame.Angles(0, 0, tonumber(hub:GetAttribute("BSGolfPhase")) or 0) * axle:Inverse()
			end
			local lo = math.huge
			local parts = if hub:IsA("BasePart") then { hub } else hub:GetDescendants()
			if hub:IsA("Model") and hub:FindFirstChildWhichIsA("MeshPart") then
				-- a mesh's box corners overshoot once it is turned: cast rays up at a
				-- blade-down copy instead (the measured tip, models doc: y 0.29)
				-- (the hub itself, turned and queryable for the measurement, then put back: a
				-- fresh clone's rays read 0.40, its collision geometry not built yet)
				local home = hub:GetPivot()
				local was = {}
				hub:PivotTo(turn * home)
				for _, p in ipairs(hub:GetDescendants()) do
					if p:IsA("BasePart") then
						was[p] = p.CanQuery
						p.CanQuery = true
					end
				end
				local rp = RaycastParams.new()
				rp.FilterType = Enum.RaycastFilterType.Include
				rp.FilterDescendantsInstances = { hub }
				local ax = hub:GetPivot().Position
				for x = -1.5, 1.5, 0.02 do
					for dz = -0.15, 0.15, 0.03 do
						local r = Workspace:Raycast(Vector3.new(ax.X + x, -0.5, ax.Z + dz), Vector3.new(0, 4, 0), rp)
						if r then lo = math.min(lo, r.Position.Y) end
					end
				end
				for p, q in pairs(was) do p.CanQuery = q end
				hub:PivotTo(home)
				parts = {}
			end
			for _, p in ipairs(parts) do
				if p:IsA("BasePart") and p.Name ~= "GLF_WM_HubCap" then
					local h = p.Size / 2
					for _, sx in ipairs({ -1, 1 }) do
						for _, sy in ipairs({ -1, 1 }) do
							for _, sz in ipairs({ -1, 1 }) do
								lo = math.min(lo, (turn * p.CFrame * CFrame.new(sx * h.X, sy * h.Y, sz * h.Z)).Y)
							end
						end
					end
				end
			end
			t.near(lo, 0.3, 0.03, "the lowest blade tip at rest")
		end
		-- the lift doors: the opening the leaves close is GAP wide
		local lift = G.HOLES[4].lift
		t.near(lift.gapV[2] - lift.gapV[1], G.obst("LIFT", "GAP"), 1e-6, "the jambs' opening is GAP")
		local dl = course:FindFirstChild("GLF_LF_DoorL", true)
		local dr = course:FindFirstChild("GLF_LF_DoorR", true)
		t.assert(dl and dr, "no door leaves")
		if dl and dr and dl:IsA("BasePart") and dr:IsA("BasePart") then
			local home = dl:GetAttribute("BSGolfHome")
			t.assert(typeof(home) == "CFrame", "the door has no BSGolfHome")
			-- GOLF v2 (2026-10-21): along the hole's v, wherever it points
			t.near(math.abs((dr.Position - dl.Position):Dot(G.vec(4, 0, 0, 1))), (lift.gapV[2] - lift.gapV[1]) / 2, 0.05, "the leaves meet in the middle") -- MINI GOLF (2026-10-17): the mesh leaves are 0.72 wide
		end
		-- the chair's base
		local base = course:FindFirstChild("GLF_ChairBase", true)
		if base and base:IsA("BasePart") then
			t.near(base.Size.Y / 2, G.obst("CHAIR", "R"), 0.01, "the chair base's radius")
		else
			t.log("the chair is the office's own mesh: measure its five-star base in phase C")
		end
		-- the rack is tagged
		t.eq(golf.rack:GetAttribute("BSKind"), Defs().ID.GOLF, "the rack's kind")
		t.log(tostring(course:GetAttribute("BSGolfMeshes")) .. " mesh piece(s), " .. tostring(course:GetAttribute("BSGolfParts")) .. " Parts piece(s)")
	end,
})

table.insert(tests, {
	name = "28 clearances: every hole off the vending fall, the arrest aisle, the staged spots, and nothing of the map on the felt",
	run = function(t)
		cfg(t)
		local G = GC()
		-- GOLF v2 (2026-10-21): five boxes round the office, one per hole
		local function inside(p: Vector3, pad: number?): boolean
			return G.onCourse(p, pad or 0) ~= nil
		end
		local map = Workspace:FindFirstChild("BrokeStreet_Map")
		-- the vending machine falls forward (+X) over its own z span: no hole within 3.8 of it
		local vm = map and map:FindFirstChild("VM_VendingMachine", true)
		if vm and vm:IsA("Model") then
			local cf, size = vm:GetBoundingBox()
			local fall = { cf.Position.X - size.X / 2, cf.Position.X + size.X / 2 + 7.6, cf.Position.Z - size.Z / 2, cf.Position.Z + size.Z / 2 }
			for i = 1, #G.HOLES do
				local x0, x1, z0, z1 = G.rectOf(i)
				local gx = math.max(fall[1] - x1, x0 - fall[2], 0)
				local gz = math.max(fall[3] - z1, z0 - fall[4], 0)
				t.assert(math.max(gx, gz) >= 3.8, ("hole %d is %.2f from the vending machine's fall"):format(i, math.max(gx, gz)))
			end
		else
			t.log("no VM_VendingMachine found")
		end
		-- nothing of the map stands on any hole's footprint (y 0.3..6), measured live
		if map then
			local op = OverlapParams.new()
			op.FilterType = Enum.RaycastFilterType.Exclude
			local ex = {}
			local golf = t.svc.interact and t.svc.interact.golf
			if golf and golf.course then table.insert(ex, golf.course) end
			for _, p in ipairs(Players:GetPlayers()) do
				if p.Character then table.insert(ex, p.Character) end
			end
			op.FilterDescendantsInstances = ex
			for i = 1, #G.HOLES do
				local c, half = G.box(i)
				local parts = Workspace:GetPartBoundsInBox(CFrame.new(c.X, 3.15, c.Z), Vector3.new(half.X * 2, 5.7, half.Z * 2), op)
				local names = {}
				for _, p in ipairs(parts) do
					if p:IsDescendantOf(map) and p.Transparency < 0.95 and (p.CanCollide or p.Size.Y > 0.5) then
						table.insert(names, p:GetFullName())
					end
				end
				t.assert(#names == 0, ("hole %d's footprint holds: %s"):format(i, table.concat(names, ", "):sub(1, 300)))
			end
		end
		-- the arrest patrol's aisle route
		local arrest = t.svc.arrest
		if arrest and arrest._route then
			for _, margin in ipairs({ 4.0, 2.0 }) do
				local ok, pts = pcall(function() return arrest:_route(margin) end)
				if ok and type(pts) == "table" then
					for _, p in ipairs(pts) do
						t.assert(not inside(p), ("an arrest route point (%.1f, %.1f) is on the course"):format(p.X, p.Z))
					end
				end
			end
		else
			t.log("svc.arrest has no _route: not checked")
		end
		-- the staged spots in Config
		for _, p in ipairs({ Vector3.new(-15, 0, 24), Vector3.new(0, 0, 33), Vector3.new(0, 0, 22) }) do
			t.assert(not inside(p, 2), ("a staged spot (%.0f, %.0f) is on the course"):format(p.X, p.Z))
		end
		-- THE BRIEFCASE: its floor spot is never the felt (the felt collides; a case on it would not be "on the floor")
		local og = t.svc.officeGames
		if og and og._caseOnFloor then
			t.log("THE BRIEFCASE: check its floor spots against the course box in phase C (OfficeGames:_caseOnFloor)")
		end
		for i = 1, #G.HOLES do
			local x0, x1, z0, z1 = G.rectOf(i)
			t.log(("hole %d box: x %.1f..%.1f, z %.1f..%.1f"):format(i, x0, x1, z0, z1))
		end
	end,
})

-- ── GOLF v2 (2026-10-21) ──
table.insert(tests, {
	name = "34 the bell parks a round (ball saved, putter back, card hidden, course gone); the next window puts it back",
	timeout = 40,
	run = function(t)
		local _, it, golf, plr, _, root, hum = setup(t)
		local rec = take(t, it, golf, plr, root, hum)
		local got = recordFX(t, it)
		golf:devPlace(plr.Name, 3, 3.25, 15.2, 1)
		local pos = { rec.pos[1], rec.pos[2] }
		local card = plr:GetAttribute("BSGolfCard")
		golf:_setOpen(false, "test: the bell")
		t.eq(golf.course, nil, "the course is still there")
		t.assert(GC().onCourse and true, "GolfCourse.onCourse")
		local stray = Workspace:FindFirstChild("BrokeStreet_Map") and Workspace.BrokeStreet_Map:FindFirstChild("GLF_Course", true)
		t.eq(stray, nil, "a GLF_Course is left in the map")
		t.eq(golf.rounds[plr.Name], rec, "the round was dropped")
		t.eq(rec.parked, true, "parked")
		t.assert(rec.ball == nil, "the ball part is still there")
		local balls = Workspace:FindFirstChild("BS_Golf") and Workspace.BS_Golf:FindFirstChild("Balls")
		t.eq(balls and balls:FindFirstChild("Ball_" .. plr.Name), nil, "a ball part is left in BS_Golf")
		t.wait(0.2)
		t.assert(not it:_carries(plr, "GOLF_PUTTER"), "the putter was not taken back")
		t.eq(plr:GetAttribute("BSGolfOn"), nil, "the card still shows (BSGolfOn)")
		t.eq(plr:GetAttribute("BSGolfParked"), true, "BSGolfParked")
		t.eq(plr:GetAttribute("BSGolfCard"), card, "the card was lost")
		local q = last(got, Defs().FX.GOLF_QUIT)
		t.assert(q and q.why == "parked", "no parked notice (THE FIRM's push)")
		-- a request while closed is refused politely; QUIT still works later
		golf:request(plr, 1, "take", { kind = Defs().ID.GOLF })
		t.eq(rec.strokes, 1, "a take while closed changed the round")
		-- the next window
		golf:_setOpen(true, "test: the next window")
		t.assert(golf.course ~= nil, "the course did not come back")
		t.eq(rec.parked, nil, "still parked")
		t.assert(rec.ball and rec.ball.Parent, "no ball after the window opened")
		t.eq(rec.hole, 3, "the hole")
		t.near(rec.pos[1], pos[1], 1e-9, "the ball's u")
		t.near(rec.pos[2], pos[2], 1e-9, "the ball's v")
		t.near((rec.ball.Position - GC().at(3, pos[1], pos[2], 0)).Magnitude, 0, 0.02, "the ball where it was left")
		t.eq(plr:GetAttribute("BSGolfOn"), true, "BSGolfOn")
		t.eq(plr:GetAttribute("BSGolfParked"), nil, "BSGolfParked")
		-- the leave check measures from hole 3, not the old cluster
		t.near(golf._outside(GC().at(3, 3.25, 11.0, 0), 3), 0, 1e-9, "on hole 3 is not 'left'")
		t.assert(golf._outside(GC().at(1, 14, 10, 0), 3) > 30, "hole 1 is far from hole 3")
		-- and the round goes on
		address(t, golf, plr, rec, root, hum)
		t.eq(rec.addressed, true, "address after the window")
	end,
})

table.insert(tests, {
	name = "35 a roll in flight at the bell is settled at once (the stroke counts, the ball rests where the sim said)",
	timeout = 40,
	run = function(t)
		local _, it, golf, plr, _, root, hum = setup(t)
		local rec = take(t, it, golf, plr, root, hum)
		golf:devPlace(plr.Name, 4, 1.5, 2.25, 0)
		address(t, golf, plr, rec, root, hum)
		stroke(golf, plr, rec, math.pi / 2, 0.35) -- across the lane: it rests on hole 4
		t.assert(rec.rolling, "not rolling")
		local res = rec.res
		t.assert(res ~= nil, "no rec.res")
		golf:_setOpen(false, "test: the bell mid-roll")
		t.eq(rec.rolling, nil, "still rolling")
		t.eq(rec.strokes, 1, "the stroke did not count")
		if res and res.outcome ~= "IN" then
			t.near(rec.pos[1], res.rest[1], 1e-9, "rest u")
			t.near(rec.pos[2], res.rest[2], 1e-9, "rest v")
		end
		golf:_setOpen(true, "test: reopen")
		t.assert(rec.ball and rec.ball.Parent, "no ball after reopening")
	end,
})

table.insert(tests, {
	name = "36 looks: a Cash putter, ball and trail and the pass's flag / LAST tick; the sim never reads them",
	timeout = 30,
	run = function(t)
		local _, it, golf, plr, _, root, hum = setup(t)
		local saved = golf.looks
		t.cleanup(function() golf.looks = saved end)
		golf:setLooks({
			equipped = function() return { putter = "GOLF_PUTTER_GOLD", golfball = "GOLF_BALL_PINSTRIPE", golftrail = "GOLF_TRAIL_CHALK" } end,
			ownsPass = function(_, sku) return sku == "PASS_COURSE" end,
		})
		local rec = take(t, it, golf, plr, root, hum)
		t.eq(rec.ball:GetAttribute("BSGolfSkin"), "GOLF_BALL_PINSTRIPE", "the ball's skin")
		t.eq(rec.ball:GetAttribute("BSGolfTrail"), "GOLF_TRAIL_CHALK", "the trail (Cash wins over the pass's)")
		t.eq(rec.ball:GetAttribute("BSGolfGoldFlag"), true, "the pass's gold flag")
		t.assert(rec.ball:FindFirstChild("GLF_BallRing1") ~= nil, "the pinstripe's rings")
		t.eq(plr:GetAttribute("BSGolfPro"), true, "BSGolfPro (the LAST tick)")
		local tool = (plr.Character and plr.Character:FindFirstChild("GOLF_PUTTER")) or plr.Backpack:FindFirstChild("GOLF_PUTTER")
		t.assert(tool ~= nil, "no putter")
		if tool then t.eq(tool:GetAttribute("BSGolfSkin"), "GOLF_PUTTER_GOLD", "the putter's skin") end
		-- no pass, no Cash look: the house putter and the pass's trail are gone
		golf:setLooks({ equipped = function() return {} end, ownsPass = function() return false end })
		golf:refreshLooks(plr)
		t.eq(rec.ball:GetAttribute("BSGolfSkin"), nil, "the skin after the look went")
		t.eq(rec.ball:GetAttribute("BSGolfTrail"), nil, "the trail after the look went")
		t.eq(plr:GetAttribute("BSGolfPro"), nil, "BSGolfPro after the pass went")
		-- the sim: the same stroke from the same seed gives the same roll whoever strikes it
		local G = GC()
		local a = G.simulate(4, { 1.5, 2.25 }, 0, G.speed(0.4), 1760000000, 77)
		local b = G.simulate(4, { 1.5, 2.25 }, 0, G.speed(0.4), 1760000000, 77)
		t.eq(a.rest[1], b.rest[1], "rest u")
		t.eq(a.outcome, b.outcome, "outcome")
	end,
})

return {
	suite = "Golf",
	order = 63,
	tests = tests,
}
