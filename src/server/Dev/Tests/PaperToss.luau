--!nonstrict
--[[
	PaperToss — PAPER TOSS (2026-10-22; docs/PAPER_TOSS_2026-10-22.md).

	  pure     every check in Dev/PaperTossChecks (lune runs the same ones:
	           tools/papertoss_check.luau): the fan, the green, the roll, the
	           hold, the target, the flight, the luck, the placement.
	  config   Config.PAPER_TOSS agrees with PaperToss.DEFAULT (what lune checks
	           is what the game runs); the TOSS kind, prompt, FX; the cosmetics.
	  window   the bins come out with OPEN IT NOW and go at the close: no set,
	           no memo, no streak left; IntermissionActivities says TOSS is
	           closed while TRADING.
	  live     nothing of the map stands on any footprint (GetPartBoundsInBox).
	  e2e      a held PERFECT from in front of THE MEMO DESK: the memo leaves
	           the hand and the hotbar, exactly one landing, NOTHING BUT BIN,
	           the streak reads 1, a fresh memo comes back into the same slot.
	  fake     a toss with no charge, a forged PERFECT claim on a short hold,
	           and a second toss while the memo flies never score.
	  bell     a memo in the air at the close lands at once (one landing), no
	           memo comes back, the streak and the seat guard clear.
	  luck     banked between days (4, then 2, then nothing), paid at the bell.
	  looks    the kit has one ball per look; the review's ink is red.

	    hook:Invoke("tests", "run", "PaperToss")
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local function shared(name)
	return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild(name))
end

local function checks()
	return require(ServerScriptService.Server.Dev:WaitForChild("PaperTossChecks"))
end

local function service(t)
	local toss = t.svc and t.svc.paperToss
	if not toss then
		local it = t.needService("interact")
		toss = it.toss
	end
	if not toss then t.skip("svc.paperToss is not wired (Services/PaperToss failed to load?)") end
	if t.Config.PAPER_TOSS and t.Config.PAPER_TOSS.ENABLED == false then t.skip("PAPER_TOSS.ENABLED is false") end
	return toss
end

-- the bins out for this test; put back to what the phase says after
local function openFor(t, toss)
	local ok, why = toss:devOpen(true)
	if not ok then t.skip("cannot open the bins: " .. tostring(why)) end
	t.cleanup(function()
		toss.forced = nil
		pcall(function() toss:_setOpen(toss:_openIn(toss:_phase()), "test done") end)
	end)
	t.assert(toss.set and toss.set.Parent == Workspace, "no BS_PaperToss in the Workspace after OPEN IT NOW")
end

-- the tester in front of THE MEMO DESK, a memo in the hand, a calm fan
local function ready(t, toss)
	local plr, char, root, hum = t.needCharacter()
	local home = root.CFrame
	t.cleanup(function()
		pcall(function() toss:_takeMemoBack(plr) end)
		if root.Parent then root.CFrame = home end
	end)
	local spot, look = toss:standSpot()
	root.CFrame = CFrame.lookAt(spot + Vector3.new(0, 3.2, 0), Vector3.new(look.X, spot.Y + 3.2, look.Z))
	root.AssemblyLinearVelocity = Vector3.zero
	t.wait(0.4)
	local rec = toss:_rec(plr)
	rec.wind = { level = 0, yaw = 0 }
	rec.away, rec.flying, rec.chargeAt, rec.lastToss = nil, nil, nil, -math.huge
	rec.streak = 0
	toss.it.cooldowns[tostring(plr.UserId) .. ":" .. shared("InteractDefs").ID.TOSS] = nil
	toss:request(plr, 1, "use", {})
	local tool = t.waitFor(function() return toss.it:_holding(plr, "TOSS_MEMO") end, 3, "TAKE A MEMO gave no memo in the hand")
	return plr, char, root, hum, rec, tool
end

-- the server's own pick from where the tester stands, and the hold that hits the green's middle
local function aimFor(toss, root, hum, rec)
	local P = shared("PaperToss")
	local feet = root.Position - Vector3.new(0, root.Size.Y / 2 + hum.HipHeight, 0)
	local rims = {}
	for i, b in ipairs(toss.bins) do rims[i] = { b.rim.Position.X, b.rim.Position.Y, b.rim.Position.Z } end
	local i, dist = P.pick({ feet.X, feet.Y, feet.Z }, rims, nil, 2, nil)
	local r = rims[i]
	local yaw = P.yawOf(r[1] - feet.X, r[3] - feet.Z)
	local along = P.windParts(rec.wind, yaw)
	return i, dist, P.greenAt(along)
end

-- count the landings (and keep their outcomes)
local function spyLanded(t, toss)
	local log = {}
	local orig = toss._landed
	toss._landed = function(self, rec, bin, dist, outcome, cross)
		table.insert(log, { outcome = outcome, bin = bin.i, dist = dist, at = os.clock() })
		return orig(self, rec, bin, dist, outcome, cross)
	end
	t.cleanup(function() toss._landed = nil end) -- the class method again
	return log
end

local tests = {}

-- the pure checks, one test each
for _, c in ipairs(checks().list) do
	table.insert(tests, {
		name = "PAPER TOSS (pure): " .. c.name,
		run = function(t)
			local P = shared("PaperToss")
			local okG, G = pcall(shared, "GolfCourse")
			c.run(t, P, if okG then G else nil)
		end,
	})
end

table.insert(tests, {
	name = "PAPER TOSS: the config is the pure defaults; the kind, the prompt, the FX and the looks are wired",
	run = function(t)
		local P = shared("PaperToss")
		local Defs = shared("InteractDefs")
		local C = t.Config.PAPER_TOSS
		t.assert(type(C) == "table", "Config.PAPER_TOSS missing (ConfigLate2)")
		for k, v in pairs(P.DEFAULT) do
			if type(v) == "number" then
				t.near(C[k], v, 1e-9, "PAPER_TOSS." .. k)
			elseif type(v) == "table" and k ~= "OPEN_PHASES" then
				for k2, v2 in pairs(v) do
					if type(v2) == "number" then t.near((C[k] or {})[k2], v2, 1e-9, ("PAPER_TOSS.%s.%s"):format(k, k2)) end
				end
			end
		end
		t.eq(Defs.ID.TOSS, "TOSS", "the kind")
		t.assert(Defs.isKind("TOSS"), "TOSS is not a known kind")
		t.eq(Defs.PROMPTS[Defs.ID.TOSS].action, "TAKE A MEMO", "the prompt")
		for _, f in ipairs({ "TOSS_THROW", "TOSS_NOPE", "TOSS_SCORE" }) do t.eq(Defs.FX[f], f, "FX." .. f) end
		local n = 0
		for _, it in ipairs(t.Config.COSMETICS) do
			if it.kind == "tossball" then
				n += 1
				t.assert((C.SKINS or {})[it.id] ~= nil, it.id .. " has no SKINS row")
			end
		end
		t.eq(n, 2, "two tossball looks")
		local slot = false
		for _, s in ipairs(t.Config.COSMETIC_SLOTS) do
			if s.kind == "tossball" then slot = true end
		end
		t.assert(slot, "no tossball slot")
	end,
})

table.insert(tests, {
	name = "PAPER TOSS: the bins come out between days and nothing is left after the close",
	run = function(t)
		local toss = service(t)
		local Acts = shared("IntermissionActivities")
		t.assert(Acts.get("TOSS") ~= nil, "TOSS is not registered with IntermissionActivities")
		t.eq(Acts.isOpen("TOSS", t.Config.PHASE.TRADING), false, "open while TRADING")
		t.eq(Acts.isOpen("TOSS", t.Config.PHASE.SHOP), true, "closed in SHOP")
		openFor(t, toss)
		local set = toss.set
		t.eq(#toss.bins, #shared("PaperToss").BINS, "bins built")
		for _, b in ipairs(toss.bins) do
			t.assert(b.rim and b.rim.Parent, "bin " .. b.i .. " has no rim marker")
		end
		t.assert(toss.stack and toss.stack:GetAttribute("BSKind") == "TOSS", "the stack is not tagged TOSS")
		t.assert(set:FindFirstChild("PTS_Fan") and set.PTS_Fan:GetAttribute("BSTossFan"), "no fan")
		t.assert(toss.note and toss.note.best.Text ~= "", "the sticky note is blank")
		-- a memo in the hand, then the close
		local plr = ready(t, toss)
		toss:_setOpen(false, "test")
		t.assert(toss.set == nil and Workspace:FindFirstChild("BS_PaperToss") == nil, "the set is still out")
		t.assert(not toss.it:_carries(plr, "TOSS_MEMO"), "the memo was not taken back")
		t.eq(plr:GetAttribute("BSTossStreak"), nil, "the streak is still shown")
		toss:request(plr, 1, "use", {})
		t.wait(0.2)
		t.assert(not toss.it:_carries(plr, "TOSS_MEMO"), "TAKE A MEMO worked while closed")
	end,
})

table.insert(tests, {
	name = "PAPER TOSS (live): nothing of the map stands on any footprint",
	run = function(t)
		t.needStudio("reads the live map")
		local toss = service(t)
		openFor(t, toss)
		local P = shared("PaperToss")
		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		local ex = { toss.set }
		for _, p in ipairs(game:GetService("Players"):GetPlayers()) do
			if p.Character then table.insert(ex, p.Character) end
		end
		for _, n in ipairs({ "BS_Golf", "BS_TossFX", "BrokeStreet_LocalFX" }) do
			local f = Workspace:FindFirstChild(n)
			if f then table.insert(ex, f) end
		end
		params.FilterDescendantsInstances = ex
		local hits = {}
		for _, f in ipairs(P.footprints()) do
			local cx, cz = (f[2] + f[3]) / 2, (f[4] + f[5]) / 2
			local size = Vector3.new(f[3] - f[2], 5.7, f[5] - f[4])
			for _, p in ipairs(Workspace:GetPartBoundsInBox(CFrame.new(cx, 3.15, cz), size, params)) do
				if p.Transparency < 1 and not p:IsDescendantOf(Workspace.Terrain) then
					table.insert(hits, ("%s: %s"):format(f[1], p:GetFullName()))
				end
			end
		end
		t.assert(#hits == 0, "the map stands on the bins: " .. table.concat(hits, "; ", 1, math.min(#hits, 8)))
	end,
})

table.insert(tests, {
	name = "PAPER TOSS (e2e): a held PERFECT leaves the hand, lands once in the bin, and a fresh memo comes back",
	timeout = 30,
	run = function(t)
		t.needStudio("moves the tester")
		local toss = service(t)
		openFor(t, toss)
		local log = spyLanded(t, toss)
		local plr, char, root, hum, rec, tool = ready(t, toss)
		local slot = tool:GetAttribute("BSSlot")
		local i, dist, held = aimFor(toss, root, hum, rec)
		t.log(("target bin %d at %.1f studs, hold %.3f"):format(i, dist, held))
		toss:request(plr, 1, "charge", {})
		t.wait(held)
		toss:request(plr, 1, "toss", { held = held, bin = i })
		t.wait(0.15)
		t.assert(not toss.it:_holding(plr, "TOSS_MEMO"), "the memo is still in the hand")
		t.assert(rec.away ~= nil, "no memo in the air")
		t.assert(plr:GetAttribute("BSHotbarAway") ~= nil, "the hotbar did not keep the slot")
		-- spam while it flies: nothing
		toss:request(plr, 1, "charge", {})
		toss:request(plr, 1, "toss", { held = held, bin = i })
		toss:request(plr, 1, "use", {})
		t.waitFor(function() return #log >= 1 end, 4, "it never landed")
		t.eq(#log, 1, "landings")
		t.eq(log[1].outcome, "SWISH", "a PERFECT is NOTHING BUT BIN")
		t.eq(plr:GetAttribute("BSTossStreak"), 1, "the streak")
		local back = t.waitFor(function() return toss.it:_holding(plr, "TOSS_MEMO") end, 5, "no fresh memo came back")
		t.eq(back:GetAttribute("BSSlot"), slot, "the fresh memo is in the same slot")
		t.wait(0.5)
		t.eq(#log, 1, "a second landing")
		t.assert(char:GetAttribute("BSSeatGuard") == true, "the seat guard is not on with a memo in the hand")
	end,
})

table.insert(tests, {
	name = "PAPER TOSS (e2e): no charge, a forged PERFECT on a short hold and a toss mid-flight never score",
	timeout = 30,
	run = function(t)
		t.needStudio("moves the tester")
		local toss = service(t)
		openFor(t, toss)
		local log = spyLanded(t, toss)
		local plr, _, root, hum, rec = ready(t, toss)
		local i, _, held = aimFor(toss, root, hum, rec)
		-- 1. a toss with no charge
		toss:request(plr, 1, "toss", { held = held, bin = i })
		t.wait(0.2)
		t.assert(rec.away == nil, "a toss with no charge left the hand")
		-- 2. a forged PERFECT claim on a 0.15 s hold: the server's own time wins (a tap or a miss)
		toss:request(plr, 1, "charge", {})
		t.wait(0.15)
		toss:request(plr, 1, "toss", { held = held, bin = i })
		t.wait(2.5)
		for _, l in ipairs(log) do
			t.assert(l.outcome ~= "SWISH", "a forged PERFECT went in")
		end
	end,
})

table.insert(tests, {
	name = "PAPER TOSS (e2e): the close mid-flight lands it once, gives nothing back, clears the streak",
	timeout = 30,
	run = function(t)
		t.needStudio("moves the tester")
		local toss = service(t)
		openFor(t, toss)
		local log = spyLanded(t, toss)
		local plr, char, root, hum, rec = ready(t, toss)
		local i, _, held = aimFor(toss, root, hum, rec)
		toss:request(plr, 1, "charge", {})
		t.wait(held)
		toss:request(plr, 1, "toss", { held = held, bin = i })
		t.wait(0.1)
		t.assert(rec.away ~= nil, "nothing in the air")
		toss:_setOpen(false, "test bell")
		t.eq(#log, 1, "the memo in the air did not land at the close")
		t.wait(3)
		t.eq(#log, 1, "it landed twice")
		t.assert(not toss.it:_carries(plr, "TOSS_MEMO"), "a memo came back after the close")
		t.eq(plr:GetAttribute("BSTossStreak"), nil, "the streak survived the close")
		t.eq(char:GetAttribute("BSSeatGuard"), nil, "the seat guard survived the close")
		t.eq(plr:GetAttribute("BSHotbarAway"), nil, "the hotbar still keeps a slot")
	end,
})

table.insert(tests, {
	name = "PAPER TOSS: luck is banked between days (decaying) and paid at the bell",
	run = function(t)
		local toss = service(t)
		local plr = t.needPlayer()
		local paid = {}
		local realIt = toss.it
		local proxy = setmetatable({
			_luckHandler = function(s) table.insert(paid, s) return s end,
			_tradingLive = function() return false end,
		}, { __index = realIt })
		local log0, bank0 = toss.luckLog[plr.Name], toss.bankedLuck
		toss.it = proxy
		toss._runLive = function() return true end
		toss.luckLog[plr.Name] = nil
		toss.bankedLuck = {}
		t.cleanup(function()
			toss.it = realIt
			toss._runLive = nil
			toss.luckLog[plr.Name] = log0
			toss.bankedLuck = bank0
		end)
		local a, why = toss:_luck(plr.Name, 4)
		t.eq(a, 4, "the first")
		t.eq(why, "bell", "banked")
		local b = toss:_luck(plr.Name, 4)
		t.eq(b, 2, "the second, halved")
		local c, why3 = toss:_luck(plr.Name, 4)
		t.eq(c, 0, "the third is under MIN_GRANT")
		t.eq(why3, "cooldown", "why")
		t.eq(#paid, 0, "paid before the bell")
		toss:_payBanked()
		t.eq(#paid, 1, "paid at the bell")
		t.eq(paid[1], 6, "the banked total")
		-- no run (the lobby): nothing
		toss._runLive = function() return false end
		local d, why4 = toss:_luck(plr.Name, 4)
		t.eq(d, 0, "luck with no run")
		t.eq(why4, "offclock", "why")
	end,
})

-- PAPER TOSS (2026-10-23): the bell lands the memo in the air FIRST, then pays
-- the bank, so a swish that lands at the bell is paid at that bell (it waited
-- a whole day when onPhase paid before closing).
table.insert(tests, {
	name = "PAPER TOSS: a swish that lands at the bell is paid at that same bell",
	run = function(t)
		local toss = service(t)
		local plr = t.needPlayer()
		openFor(t, toss)
		local paid = {}
		local realIt = toss.it
		toss.it = setmetatable({
			_luckHandler = function(s) table.insert(paid, s) return s end,
		}, { __index = realIt })
		local bank0 = toss.bankedLuck
		toss.bankedLuck = {}
		local rec = toss:_rec(plr)
		t.cleanup(function()
			toss.it = realIt
			toss.bankedLuck = bank0
			rec.flying = nil
		end)
		local landed = 0
		rec.flying = {
			settle = function()
				landed += 1
				toss.bankedLuck[plr.Name] = (toss.bankedLuck[plr.Name] or 0) + 4
			end,
		}
		toss:onPhase(t.Config.PHASE.TRADING, nil, false)
		t.eq(landed, 1, "the memo in the air did not land at the bell")
		t.eq(#paid, 1, "the luck it banked was not paid at this bell")
		t.eq(paid[1], 4, "the amount")
		t.eq(next(toss.bankedLuck), nil, "luck left in the bank after the bell")
	end,
})

table.insert(tests, {
	name = "PAPER TOSS: the kit has a ball per look; the performance review is red-inked, the gold memo gold",
	run = function(t)
		local toss = service(t)
		local kit = ReplicatedStorage:FindFirstChild("BS_TossKit")
		t.assert(kit and kit:FindFirstChild("Ball"), "no BS_TossKit.Ball")
		for id in pairs(t.Config.PAPER_TOSS.SKINS or {}) do
			t.assert(kit:FindFirstChild("Ball_" .. id), "no kit ball for " .. id)
		end
		local review = toss:_ballHost("TOSS_BALL_REVIEW")
		local red = 0
		for _, d in ipairs(review:GetDescendants()) do
			if d:IsA("BasePart") and string.find(d.Name, "Ink", 1, true) and d.Color.R > 0.6 and d.Color.G < 0.3 then red += 1 end
		end
		review:Destroy()
		t.assert(red >= 2, "the review has no red ink")
		local gold = toss:_ballHost("TOSS_BALL_GOLD")
		t.eq(gold.Material, Enum.Material.Metal, "the gold memo is not metal")
		gold:Destroy()
	end,
})

return {
	suite = "PaperToss",
	order = 64,
	tests = tests,
}
