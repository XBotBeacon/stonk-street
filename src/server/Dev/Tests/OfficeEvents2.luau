--!nonstrict
--[[
	OfficeEvents2 (EVENTS R2, 2026-10-17) — THE PRINTER GOES BRRR, THE TRUST
	FALL and THE MAIN CHARACTER, measured on the real thing: the Bank before
	and after, the shocks the market was actually sent, the luck Fortune
	actually holds, the anchored root, the light on the real head.

	  rows            the three rows in Fortune's pools, quiet, tiered,
	                  weighted, held by the director long enough, deadpan;
	                  every narrator line uses only the four placeholders
	  inflation       the pure maths: base, each grab, capped
	  printer         grabs book exactly GRAB each; when it stops every ticker
	                  gets one shock of the inflation (gold x GOLD_MULT); the
	                  printer is back exactly where it was (needs PRN_Printer)
	  printer cap     the firm-wide cap: a partial last grab, then it stops
	  printer bell    the bell mid-print: no inflation, the prompt is gone
	  fall caught     anchored and turned, tape down; caught: luck, no fee,
	                  let go upright (needs a character)
	  fall dropped    nobody: the fee once, a ragdoll, let go (character)
	  fall catchers   standing on the tape counts; the faller never does
	  fall bell       the bell mid-countdown: let go, tape up, no luck, no fee
	  main doubling   a close counts twice (extra to / from the Bank), a
	                  liquidation does not, somebody else's does not, a lucky
	                  loss has plot armour, the cap holds
	  main light      the spotlight and the narrator's bubble on the real
	                  head, the intro and the outro lines, gone after
	  main bell       the bell mid-episode: over, nothing doubled after
]]

local Players = game:GetService("Players")

local function oe(t) return t.needService("officeEvents2") end

local function override(t, tbl, key, value)
	local was = tbl[key]
	tbl[key] = value
	t.cleanup(function() tbl[key] = was end)
end

local function recordShocks(t, m)
	local got = {}
	local orig = m.shockHandler
	m.shockHandler = function(assetId, fraction)
		table.insert(got, { asset = assetId, fraction = fraction })
	end
	t.cleanup(function() m.shockHandler = orig end)
	return got
end

local function rowOf(C, id)
	for _, e in ipairs(C.FORTUNE_EVENTS) do
		if e.id == id then return e end
	end
	return nil
end

local function hasBang(v, seen)
	seen = seen or {}
	if typeof(v) == "string" then return string.find(v, "!", 1, true) ~= nil end
	if typeof(v) ~= "table" or seen[v] then return false end
	seen[v] = true
	for _, x in pairs(v) do
		if hasBang(x, seen) then return true end
	end
	return false
end

local function sens(C, assetId)
	for _, a in ipairs(C.ASSETS) do
		if a.id == assetId then return math.max(tonumber(a.newsSensitivity) or 1, 0.05) end
	end
	return 1
end

local function fresh(t, m)
	t.startRun()
	m:_clearAll("test")
	local f = t.svc.fortune
	if f then
		local was, luck = f.bullRubbed, f.luckUntil
		f.bullRubbed = false
		f.luckUntil = 0
		t.cleanup(function() f.bullRubbed = was f.luckUntil = luck end)
	end
	t.cleanup(function() m:_clearAll("test") end)
end

-- the trader: the real player if there is one, else the run's first name
local function trader(t): string
	local p = t.player()
	if p then return p.Name end
	return (t.svc.round.roster or {})[1] or "Tester"
end

local function sentSince(m, id, mark)
	local out = {}
	for _, e in ipairs(m.sent) do
		if e.at >= mark and e.id == "R2_" .. id then table.insert(out, e) end
	end
	return out
end

local function paidSince(m, id, mark)
	local n, sum = 0, 0
	for _, e in ipairs(m.paid) do
		if e.at >= mark and e.id == id then n += 1 sum += e.amount end
	end
	return n, sum
end

local function noBangSent(t, m)
	for _, e in ipairs(m.sent) do
		t.assert(not hasBang(e.text) and not hasBang(e.blurb), "a ! in " .. e.id)
	end
end

local function needPrinter(t, m)
	local model = m:_printerModel()
	if not model then t.skip("no PRN_Printer in Workspace.BrokeStreet_Map") end
	return model
end

-- a fake close, as Trade reports it (a real one would need a position open
-- across a price move; the listener only reads these fields)
local function fakeClose(who, net, liquidated)
	return { position = { id = -1, openedBy = who, assetId = "BNN", side = 1, margin = 1000, leverage = 5, openedAt = os.clock() },
		net = net, liquidated = liquidated == true, exit = 1, gross = net, fees = 0, pctOnMargin = 0 }
end

-- stand the faller in clear floor and wait until the hold is let go
local function released(t, rec, secs)
	t.waitFor(function() return rec.over end, secs or 8, "the trust fall never ended (" .. tostring(rec.result) .. ")")
end

return {
	suite = "OfficeEvents2",
	order = 64,
	tests = {
		{
			name = "rows: three rows in Fortune's pools, quiet, tiered, held by the director, deadpan",
			run = function(t)
				local C = t.Config
				local m = oe(t)
				local pr, tf, mc = rowOf(C, "MONEY_PRINTER"), rowOf(C, "TRUST_FALL"), rowOf(C, "MAIN_CHARACTER")
				t.assert(pr and tf and mc, "a row is missing from FORTUNE_EVENTS")
				t.eq(pr.good, true, "the printer is a blessing")
				t.eq(tf.good, false, "the trust fall is two-sided: the curse pool")
				t.eq(mc.good, false, "the main character is two-sided: the curse pool")
				for _, r in ipairs({ pr, tf, mc }) do
					t.eq(r.quiet, true, r.id .. " quiet")
					t.assert(tonumber(r.weight), r.id .. " weight")
					t.assert(typeof(r.telegraph) == "string" and typeof(r.headline) == "string", r.id .. " copy")
				end
				t.eq(C.EVENT_TIERS.MONEY_PRINTER, 0, "MONEY_PRINTER tier")
				t.eq(C.EVENT_TIERS.TRUST_FALL, 0, "TRUST_FALL tier")
				t.eq(C.EVENT_TIERS.MAIN_CHARACTER, 1, "MAIN_CHARACTER tier")
				local O = C.OFFICE_EVENTS_2
				local S = C.EVENT_DIRECTOR.SECONDS
				t.assert(S.MONEY_PRINTER >= O.PRINTER.SECONDS, "the director holds the floor for less than the printing")
				t.assert(S.TRUST_FALL >= O.TRUST_FALL.COUNTDOWN + 2, "the director holds the floor for less than the countdown")
				t.assert(S.MAIN_CHARACTER >= O.MAIN.SECONDS, "the director holds the floor for less than the episode")
				t.assert(not hasBang(pr) and not hasBang(tf) and not hasBang(mc) and not hasBang(O), "a ! in the copy")
				-- the narrator's placeholders are only {N} {A} {L} {M}
				local bad = {}
				for key, list in pairs(O.MAIN.LINES) do
					t.assert(#list > 0, "no lines for " .. key)
					for _, line in ipairs(list) do
						for k in line:gmatch("{(.-)}") do
							if k ~= "N" and k ~= "A" and k ~= "L" and k ~= "M" then table.insert(bad, key .. ": {" .. k .. "}") end
						end
					end
				end
				t.assert(#bad == 0, "unknown placeholders: " .. table.concat(bad, ", "))
				-- the service said when each one can roll
				local hooks = t.svc.fortune.applicableHooks or {}
				t.assert(hooks.MONEY_PRINTER and hooks.TRUST_FALL and hooks.MAIN_CHARACTER, "an applicable hook is missing")
				t.log(("printer applicable: %s"):format(tostring(m:printerApplicable())))
			end,
		},
		{
			name = "inflation: base, each grab, capped",
			run = function(t)
				local I = { INFLATION = { BASE = 0.015, PER_GRAB = 0.0015, MAX = 0.05 } }
				local f = t.needService("officeEvents2").inflationFor
				t.near(f(0, I), 0.015, 1e-9, "no grabs")
				t.near(f(10, I), 0.030, 1e-9, "ten grabs")
				t.near(f(100, I), 0.05, 1e-9, "capped")
				t.near(f(-3, I), 0.015, 1e-9, "never below the base")
			end,
		},
		{
			name = "printer: each grab books GRAB, then one inflation shock per ticker, the printer put back",
			timeout = 30,
			run = function(t)
				local m = oe(t)
				local C = t.Config
				local P = C.OFFICE_EVENTS_2.PRINTER
				local model = needPrinter(t, m)
				fresh(t, m)
				local shocks = recordShocks(t, m)
				override(t, P, "SECONDS", 2)
				local pivot0 = model:GetPivot()
				local bank = t.svc.bank
				local b0 = bank:balance()
				local mark = os.clock()
				local land = t.fortuneLand("MONEY_PRINTER")
				t.eq(land.quiet, true, "the land is quiet")
				local rec = t.waitFor(function() return m.lastPrinter and m.lastPrinter.at >= mark and m.lastPrinter end, 3, "no printing")
				t.assert(rec.prompt and rec.prompt.Parent, "no GRAB IT prompt")
				t.eq(rec.prompt:GetAttribute("BSOn"), true, "the prompt is not on")
				t.assert(rec.emitter and rec.emitter.Enabled, "no notes")
				t.eq(#sentSince(m, "PRINTER", mark), 1, "the push")
				local who = trader(t)
				local g = m:grabAmount()
				t.eq(m:grab(nil, { name = who, skipReach = true }), g, "grab 1")
				t.eq(m:grab(nil, { name = who, skipReach = true }), 0, "the cooldown let a second grab through")
				t.eq(m:grab(nil, { name = who, skipReach = true, skipCooldown = true }), g, "grab 2")
				t.eq(m:grab(nil, { name = "SomebodyElse", skipReach = true }), g, "grab 3")
				t.eq(bank:balance() - b0, 3 * g, "the Bank")
				t.waitFor(function() return rec.result ~= nil end, 5, "it never stopped")
				t.eq(rec.result, "time", "the result")
				t.eq(rec.top, who, "the biggest grabber")
				t.eq(#shocks, #C.ASSETS, "one shock per ticker")
				local move = m.inflationFor(3)
				for _, s in ipairs(shocks) do
					local want = move * (if s.asset == "GOLD" then P.INFLATION.GOLD_MULT else 1) / sens(C, s.asset)
					t.near(s.fraction, want, 1e-9, "the inflation on " .. s.asset)
				end
				t.eq(#sentSince(m, "PRINTER_INFLATION", mark), 1, "the MARKETS push")
				t.eq(#sentSince(m, "PRINTER_TOP", mark), 1, "the floor's line")
				t.assert(not rec.prompt.Parent, "the prompt stayed")
				t.wait(0.3)
				t.assert((model:GetPivot().Position - pivot0.Position).Magnitude < 1e-3, "the printer was not put back")
				noBangSent(t, m)
				t.bell()
				t.wait(0.5)
				t.eq(#shocks, #C.ASSETS, "a move after the bell")
			end,
		},
		{
			name = "printer cap: a partial last grab, then it stops, then nothing",
			timeout = 20,
			run = function(t)
				local m = oe(t)
				local P = t.Config.OFFICE_EVENTS_2.PRINTER
				needPrinter(t, m)
				fresh(t, m)
				recordShocks(t, m)
				override(t, P, "SECONDS", 30)
				override(t, P, "GRAB", P.MAX_TOTAL * 0.6)
				local rec = m:printer()
				t.assert(rec and rec.result == nil, "no printing")
				local cap = m:printerCap()
				local g = m:grabAmount()
				t.eq(m:grab(nil, { name = "A", skipReach = true }), g, "the first grab")
				t.eq(m:grab(nil, { name = "B", skipReach = true }), cap - g, "the partial grab")
				t.eq(rec.paid, cap, "paid the cap")
				t.eq(rec.result, "empty", "it did not stop")
				t.eq(m:grab(nil, { name = "C", skipReach = true }), 0, "a grab after the cap")
			end,
		},
		{
			name = "printer bell: no inflation, the prompt is gone",
			timeout = 15,
			run = function(t)
				local m = oe(t)
				local P = t.Config.OFFICE_EVENTS_2.PRINTER
				needPrinter(t, m)
				fresh(t, m)
				local shocks = recordShocks(t, m)
				override(t, P, "SECONDS", 3)
				local rec = m:printer()
				t.assert(rec and rec.prompt, "no printing")
				m:grab(nil, { name = "A", skipReach = true })
				t.bell()
				t.waitFor(function() return rec.result ~= nil end, 3, "the bell did not stop it")
				t.eq(rec.result, "bell", "the result")
				t.assert(not rec.prompt.Parent, "the prompt stayed after the bell")
				t.wait(4)
				t.eq(#shocks, 0, "inflation after the bell")
				t.assert(not (rec.host and rec.host.Parent), "the rig stayed")
			end,
		},
		{
			name = "fall caught: held and turned, tape down; caught: luck, no fee, let go upright",
			timeout = 20,
			run = function(t)
				local m = oe(t)
				local plr, char, root, hum = t.needCharacter()
				fresh(t, m)
				local walk = hum.WalkSpeed
				local f = t.svc.fortune
				local bank = t.svc.bank
				local b0 = bank:balance()
				local rec = m:trustFall(plr.Name, { force = "catch", noIntern = true, countdown = 1.5 })
				t.assert(rec and rec.result == nil, "no trust fall: " .. tostring(rec and rec.result))
				t.eq(root.Anchored, true, "the faller is not held")
				t.eq(char:GetAttribute("BSTrustFall"), true, "the attribute")
				t.assert(rec.tape and rec.tape.Parent, "no tape")
				local tapeCf = rec.tape:GetBoundingBox()
				t.log(("tape %.2f studs behind, %d blocked parts on the best side"):format(
					(Vector3.new(tapeCf.Position.X, 0, tapeCf.Position.Z) - Vector3.new(root.Position.X, 0, root.Position.Z)).Magnitude, rec.blocked))
				t.assert(math.abs(tapeCf.Position.Y - rec.spot.Y) < 0.1, "the tape is not on the floor")
				t.eq(#sentSince(m, "TRUST_FALL", rec.at), 1, "the push")
				released(t, rec, 8)
				t.eq(rec.result, "caught", "the result")
				t.assert(f:luckLeft() >= t.Config.OFFICE_EVENTS_2.TRUST_FALL.LUCK - 3, "no luck: " .. tostring(f:luckLeft()))
				t.eq(bank:balance(), b0, "the Bank moved")
				t.eq(root.Anchored, false, "still anchored")
				t.eq(hum.WalkSpeed, walk, "the walk speed")
				t.eq(char:GetAttribute("BSTrustFall"), nil, "the attribute stayed")
				t.assert(root.CFrame.UpVector.Y > 0.99, "not let go upright")
				t.eq(#sentSince(m, "TRUST_FALL_CAUGHT", rec.at), 1, "the CAUGHT push")
				noBangSent(t, m)
			end,
		},
		{
			name = "fall dropped: nobody; the fee once, a ragdoll, let go",
			timeout = 20,
			run = function(t)
				local m = oe(t)
				local plr, _char, root = t.needCharacter()
				fresh(t, m)
				local bodies = t.svc.bodies
				if bodies then t.cleanup(function() pcall(function() bodies:unragdoll(plr) end) end) end
				local bank = t.svc.bank
				local b0 = bank:balance()
				local mark = os.clock()
				local rec = m:trustFall(plr.Name, { force = "drop", noIntern = true, countdown = 1.0 })
				t.assert(rec and rec.result == nil, "no trust fall")
				released(t, rec, 6)
				t.eq(rec.result, "dropped", "the result")
				t.assert(rec.feeQuoted > 0, "no fee quoted")
				t.eq(rec.fee, math.min(rec.feeQuoted, b0), "the fee")
				t.eq(b0 - bank:balance(), rec.fee, "the Bank")
				local n = paidSince(m, "TRUST_FALL", mark)
				t.eq(n, 1, "fees booked")
				t.eq(root.Anchored, false, "still anchored")
				if bodies then
					t.eq(rec.ragdolled, true, "no ragdoll")
				else
					t.log("no Bodies: the ragdoll was not checked")
				end
				t.eq(#sentSince(m, "TRUST_FALL_DROPPED", mark), 1, "the DROPPED push")
			end,
		},
		{
			name = "fall catchers: standing on the tape counts, the faller never does",
			run = function(t)
				local m = oe(t)
				local plr, _char, root = t.needCharacter()
				local spot = root.Position - Vector3.new(0, 3, 0)
				t.eq(#m:catchersFor({ faller = "Nobody", spot = spot }), 1, "on the tape did not count")
				t.eq(#m:catchersFor({ faller = plr.Name, spot = spot }), 0, "the faller caught themselves")
				t.eq(#m:catchersFor({ faller = "Nobody", spot = spot + Vector3.new(10, 0, 0) }), 0, "10 studs away counted")
			end,
		},
		{
			name = "fall bell: mid-countdown, let go, tape up, no luck, no fee",
			timeout = 15,
			run = function(t)
				local m = oe(t)
				local plr, _char, root = t.needCharacter()
				fresh(t, m)
				local bank = t.svc.bank
				local b0 = bank:balance()
				local rec = m:trustFall(plr.Name, { force = "drop", noIntern = true, countdown = 3 })
				t.assert(rec and rec.result == nil, "no trust fall")
				t.bell()
				t.waitFor(function() return rec.over end, 3, "not over at the bell")
				t.eq(rec.result, "bell", "the result")
				t.eq(root.Anchored, false, "still held after the bell")
				t.assert(not (rec.tape and rec.tape.Parent), "the tape stayed")
				t.wait(4)
				t.eq(bank:balance(), b0, "a fee after the bell")
				t.eq(t.svc.fortune:luckLeft(), 0, "luck after the bell")
			end,
		},
		{
			name = "main doubling: twice win or lose; not a liquidation, not somebody else; plot armour; the cap",
			timeout = 20,
			run = function(t)
				local m = oe(t)
				local C = t.Config
				local M = C.OFFICE_EVENTS_2.MAIN
				fresh(t, m)
				override(t, M, "MULT", 2)
				local who = trader(t)
				local rec = m:mainCharacter(who, { seconds = 20, allowNoBody = true })
				t.assert(rec and not rec.over, "no episode: " .. tostring(rec and rec.result))
				local bank = t.svc.bank
				local b0 = bank:balance()
				m:onTradeClosed(fakeClose(who, 1000))
				t.eq(bank:balance() - b0, 1000, "a win counted once more")
				m:onTradeClosed(fakeClose(who, -400))
				t.eq(bank:balance() - b0, 600, "a loss counted once more")
				m:onTradeClosed(fakeClose(who, -1000, true))
				t.eq(bank:balance() - b0, 600, "a liquidation was doubled")
				t.eq(rec.liquidations, 1, "the liquidation")
				m:onTradeClosed(fakeClose("SomebodyElse", 5000))
				t.eq(bank:balance() - b0, 600, "somebody else's close was doubled")
				-- plot armour: a lucky loss counts once
				t.svc.fortune.bullRubbed = true
				m:onTradeClosed(fakeClose(who, -700))
				t.eq(bank:balance() - b0, 600, "plot armour did not hold")
				t.eq(rec.armour, 1, "the armour")
				t.svc.fortune.bullRubbed = false
				-- the cap
				local left = rec.cap - rec.won
				m:onTradeClosed(fakeClose(who, left + 50_000))
				t.eq(rec.won, rec.cap, "the cap")
				t.eq(bank:balance() - b0, 600 + left, "past the cap")
				t.eq(rec.closes, 3, "closes counted")
				t.assert(#sentSince(m, "MAIN_WIN", rec.at) >= 2 and #sentSince(m, "MAIN_LOSS", rec.at) == 1, "the pushes")
				noBangSent(t, m)
			end,
		},
		{
			name = "main light: the spotlight and the narrator's bubble on the head, intro and outro, gone after",
			timeout = 20,
			run = function(t)
				local m = oe(t)
				local plr, char = t.needCharacter()
				fresh(t, m)
				local rec = m:mainCharacter(plr.Name, { seconds = 3, minSeconds = 1 })
				t.assert(rec and not rec.over, "no episode: " .. tostring(rec and rec.result))
				local light = char:FindFirstChild("BS_MainCharacterLight")
				t.assert(light and light:FindFirstChildOfClass("SpotLight"), "no spotlight")
				local head = char:FindFirstChild("Head")
				t.assert(light.Position.Y > head.Position.Y + 3, "the light is not above the head")
				t.assert(head:FindFirstChild("BS_Narration"), "no narrator bubble")
				t.eq(rec.lines[1] and rec.lines[1].key, "INTRO", "the intro line")
				t.log("intro: " .. tostring(rec.lines[1] and rec.lines[1].text))
				t.waitFor(function() return rec.over end, 6, "the episode never ended")
				t.eq(rec.result, "time", "the result")
				t.assert(not light.Parent, "the light stayed")
				t.eq(rec.lines[#rec.lines].key, "OUTRO", "the outro line")
				t.eq(#sentSince(m, "MAIN_FILLER", rec.at), 1, "the filler episode line")
				t.waitFor(function() return head:FindFirstChild("BS_Narration") == nil end, 5, "the bubble stayed")
				for _, l in ipairs(rec.lines) do t.assert(not hasBang(l.text), "a ! in " .. l.text) end
			end,
		},
		{
			name = "main bell: over at the bell, nothing doubled after",
			timeout = 15,
			run = function(t)
				local m = oe(t)
				fresh(t, m)
				local who = trader(t)
				local rec = m:mainCharacter(who, { seconds = 20, allowNoBody = true })
				t.assert(rec and not rec.over, "no episode")
				t.bell()
				t.waitFor(function() return rec.over end, 3, "not over at the bell")
				t.eq(rec.result, "bell", "the result")
				local bank = t.svc.bank
				local b0 = bank:balance()
				m:onTradeClosed(fakeClose(who, 1000))
				t.eq(bank:balance(), b0, "doubled after the bell")
				local plr = Players:FindFirstChild(who)
				if plr and plr.Character then
					t.assert(not plr.Character:FindFirstChild("BS_MainCharacterLight"), "the light stayed")
				end
			end,
		},
	},
}
