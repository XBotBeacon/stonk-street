--!nonstrict
--[[
	Putt — the desk putt (PUTT, 2026-10-15; docs/PUTT_2026-10-15.md).

	The owner: "golf works in a similar way" to the basketball. The claims:

	  outcome  green always drops (IN) from every tee, whatever the roll;
	           well early is SHORT, well late or held to the end is LONG, a
	           NaN hold is SHORT; GOOD is IN or LIP_OUT by the roll; the green
	           window is wide from the near tee and tight from the back.
	  hold     the client's held is believed only within HOLD_SLACK.
	  roll     no path leaves the felt before `onGreen` (all four outcomes,
	           every tee, 40 seeds, the Parts green and the live one if any);
	           a make is over the cup at `through`; a miss never ends in the
	           cup; a LONG never rolls over the hole; same seed, same ball.
	  e2e      with the green lent (Wardrobe:devLend, nothing saved) and the
	           tester sat at a desk: the green is adopted (tagged PUTT); it
	           STAYS when the tester stands up; a held PERFECT scores exactly
	           once (one _score, one luck roll), the streak reads 1, and the
	           ball is back, visible, on tee 2 after the return.
	  fake     a "putt" with no "charge", a quick charge->putt claiming a
	           PERFECT hold, and a claim far from the served time never make.
	  cleanup  the green taken away mid-roll: no score, no error, the record
	           is dead and nobody is left over a ball.

	    hook:Invoke("tests", "run", "Putt")
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local function defs()
	return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("InteractDefs"))
end

local function cfg(t)
	local P = t.Config.INTERACT.PUTT
	if not P then t.skip("Config.INTERACT.PUTT missing (ConfigLate)") end
	if P.ENABLED == false then t.skip("PUTT.ENABLED is false") end
	return P
end

-- the Parts green in Wardrobe: felt 1.4 x 3.2 at y 0..0.06, cup at z -1.2,
-- the ball spot (0.22, z 1.1), ball r 0.08
local ORIG = Vector3.new(0.22, 0.06 + 0.08, 1.10)
local CUP = Vector3.new(0, 0.07, -1.20)
local FELT = { xmin = -0.7, xmax = 0.7, zmin = -1.6, zmax = 1.6 }

local function feltOpts(tee, cup)
	local f = Vector3.new(cup.X - tee.X, 0, cup.Z - tee.Z).Unit
	local edge = (Vector3.new(cup.X, 0, FELT.zmin) - Vector3.new(cup.X, 0, cup.Z)):Dot(f)
	return { ballR = 0.08, cupR = 0.17, edge = edge, halfW = 0.66, floorY = 0 }
end

-- the putt service, a station seat, and the tester sat there with the green lent
local function setup(t)
	t.needStudio("the green is lent with Wardrobe:devLend (Studio only)")
	local P = cfg(t)
	local it = t.needService("interact")
	local putt = it.putt
	if not putt then t.skip("Interactables has no putt (Services/Putt failed to load?)") end
	local wardrobe = t.needService("wardrobe")
	local plr, char, root, hum = t.needCharacter()
	local seat, station = nil, nil
	for _, st in ipairs(wardrobe.stations or {}) do
		for _, d in ipairs(st:GetDescendants()) do
			if (d:IsA("Seat") or d:IsA("VehicleSeat")) and d.Occupant == nil then seat = d break end
		end
		if seat then station = st break end
	end
	if not seat then t.skip("no free trader-station seat") end
	local home = root.CFrame
	local SeatSafe = require(game:GetService("ServerScriptService").Server.Services.SeatSafe)
	t.cleanup(function()
		pcall(function() SeatSafe.standUp(hum) end)
		task.wait(0.2)
		wardrobe:devLend(plr, nil)
		if root.Parent then root.CFrame = home end
	end)
	local ok, why = wardrobe:devLend(plr, "PUTTING_GREEN")
	t.assert(ok, "devLend refused: " .. tostring(why))
	t.sitIn(seat, hum, root, 4, "could not sit at " .. station.Name)
	local rec = t.waitFor(function()
		for _, r in ipairs(putt:list()) do
			if r.station == station.Name then return r end
		end
		return nil
	end, 4, "no putting green was adopted at " .. station.Name)
	return P, it, putt, wardrobe, plr, char, root, hum, rec, SeatSafe
end

local function standBeside(root, hum, rec)
	local pivot = rec.model:GetPivot().Position
	local side = Vector3.new(rec.cup.X - rec.orig.X, 0, rec.cup.Z - rec.orig.Z).Unit:Cross(Vector3.yAxis)
	local spot = pivot + side * 2.5
	local y = pivot.Y + hum.HipHeight + root.Size.Y / 2 + 0.2
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = CFrame.new(Vector3.new(spot.X, y, spot.Z))
end

local function forget(it, plr, putt)
	it.cooldowns[tostring(plr.UserId) .. ":" .. defs().ID.PUTT] = nil
	putt.lastPutt[plr.Name] = nil
end

return {
	suite = "Putt",
	order = 62,
	tests = {
		{
			name = "PUTT: green always drops, early is SHORT, late is LONG, GOOD is IN or LIP OUT",
			run = function(t)
				local Defs = defs()
				local P = cfg(t)
				local centre = Defs.puttGreenAt()
				for _, d in ipairs({ 0.5, P.NEAR_DIST, 1.66, P.FAR_DIST, 4 }) do
					local half = Defs.puttGreenHalf(d)
					for _, held in ipairs({ centre, centre - half * 0.95, centre + half * 0.95 }) do
						for _, roll in ipairs({ 0, 0.5, 0.999, 1, 0 / 0 }) do
							local o, g = Defs.puttOutcome(held, d, roll)
							t.eq(g, "PERFECT", ("grade, %.2f studs, held %.3f"):format(d, held))
							t.eq(o, "IN", ("outcome, %.2f studs, held %.3f, roll %s"):format(d, held, tostring(roll)))
						end
					end
					local good = Defs.puttGoodMult()
					t.eq((Defs.puttOutcome(centre - half * good - 0.02, d, 0)), "SHORT", "well early")
					t.eq((Defs.puttOutcome(centre + half * good + 0.02, d, 0)), "LONG", "well late")
					t.eq((Defs.puttOutcome(0 / 0, d, 0)), "SHORT", "a NaN hold")
					local meterTime, overhold = Defs.puttMeter()
					t.eq((Defs.puttOutcome(meterTime + overhold, d, 0)), "LONG", "held to the end")
					t.eq((Defs.puttOutcome(centre + half * 1.2, d, 0)), "IN", "GOOD, a lucky roll")
					t.eq((Defs.puttOutcome(centre + half * 1.2, d, 0.9999)), "LIP_OUT", "GOOD, an unlucky roll")
				end
				-- the window: wide near, tight far, never wider further out
				t.near(Defs.puttGreenHalf(0), P.GREEN_HALF_NEAR, 1e-9, "the near tee's window")
				t.near(Defs.puttGreenHalf(10), P.GREEN_HALF_FAR, 1e-9, "past the back of the green")
				local last = math.huge
				for d = 0, 4, 0.05 do
					local h = Defs.puttGreenHalf(d)
					t.assert(h <= last + 1e-12, ("the window grew at %.2f studs"):format(d))
					last = h
				end
				-- the hold
				local slack = P.HOLD_SLACK or t.Config.INTERACT.HOOP.SHOT.HOLD_SLACK
				t.near(Defs.puttHold(0.68, 0.70), 0.68, 1e-9, "a claim that agrees")
				t.near(Defs.puttHold(0.68, 0.2), 0.2, 1e-9, "a forged PERFECT on a short hold")
				t.near(Defs.puttHold(0.68, 0.68 + slack + 0.05), 0.68 + slack + 0.05, 1e-9, "a claim outside HOLD_SLACK")
				t.near(Defs.puttHold(0 / 0, 0.5), 0.5, 1e-9, "a NaN claim")
				t.near(Defs.puttHold("0.68", 0.5), 0.5, 1e-9, "a string claim")
				-- the tees step back
				local d1 = (Defs.puttTee(ORIG, CUP, 1) - Vector3.new(CUP.X, ORIG.Y, CUP.Z)).Magnitude
				local d3 = (Defs.puttTee(ORIG, CUP, 3) - Vector3.new(CUP.X, ORIG.Y, CUP.Z)).Magnitude
				t.assert(d1 < d3, "tee 1 is not nearer the cup than tee 3")
				t.eq(Defs.puttTeeFor(0), 1, "no streak: tee 1")
				t.eq(Defs.puttTeeFor(99), #P.TEES, "a long streak: the back tee")
			end,
		},
		{
			name = "PUTT: the roll stays on the felt; a make is over the cup, a miss never ends in it",
			run = function(t)
				local Defs = defs()
				local P = cfg(t)
				local n = 0
				for k = 1, #P.TEES do
					local tee = Defs.puttTee(ORIG, CUP, k)
					local opts = feltOpts(tee, CUP)
					for _, oc in ipairs({ "IN", "LIP_OUT", "SHORT", "LONG" }) do
						for seed = 1, 40 do
							local p = Defs.puttPath(tee, CUP, oc, seed * 7919, opts)
							local label = ("%s tee %d seed %d"):format(oc, k, seed)
							n += 1
							t.assert((p.at(0) - tee).Magnitude < 1e-6, label .. ": does not start on the tee")
							for i = 0, 200 do
								local q = p.at(p.onGreen * i / 200)
								t.assert(q.X >= FELT.xmin - 1e-6 and q.X <= FELT.xmax + 1e-6 and q.Z >= FELT.zmin - 1e-6 and q.Z <= FELT.zmax + 1e-6,
									("%s: off the felt at %s"):format(label, t.fmt(q)))
								if oc == "LONG" then
									local r = Vector3.new(q.X - CUP.X, 0, q.Z - CUP.Z).Magnitude
									t.assert(r >= opts.cupR, ("%s: rolls over the hole (%.3f from its middle)"):format(label, r))
								end
							end
							if oc == "IN" then
								t.assert(p.through ~= nil, label .. ": no through time")
								local q = p.at(p.through)
								t.assert(Vector3.new(q.X - CUP.X, 0, q.Z - CUP.Z).Magnitude < 1e-3, label .. ": not over the cup at through")
							else
								t.eq(p.through, nil, label .. ": a miss drops")
								local r = Vector3.new(p.rest.X - CUP.X, 0, p.rest.Z - CUP.Z).Magnitude
								t.assert(r >= opts.cupR, ("%s: comes to rest in the cup (%.3f)"):format(label, r))
							end
							if oc == "LONG" then
								t.assert(p.rest.Z < FELT.zmin, label .. ": a LONG did not leave the felt")
								t.assert(p.rest.Y < tee.Y, label .. ": a LONG did not drop")
							end
							t.assert(p.total < 3, ("%s: %.2f s is too long"):format(label, p.total))
						end
					end
				end
				-- the same packet draws the same ball
				local tee = Defs.puttTee(ORIG, CUP, 3)
				local a1 = Defs.puttPath(tee, CUP, "LIP_OUT", 4242, feltOpts(tee, CUP))
				local a2 = Defs.puttPath(tee, CUP, "LIP_OUT", 4242, feltOpts(tee, CUP))
				for i = 0, 20 do
					local tt = a1.total * i / 20
					t.assert((a1.at(tt) - a2.at(tt)).Magnitude < 1e-9, "two clients drew different balls")
				end
				t.log(("%d paths"):format(n))
				-- and the live green's own numbers, if one is out
				local it = t.svc and t.svc.interact
				local putt = it and it.putt
				for _, rec in ipairs(putt and putt:list() or {}) do
					local opts = { ballR = rec.ballR, cupR = rec.cupR, edge = rec.edge, halfW = rec.halfW, floorY = rec.floorY, surf = rec.surf }
					t.log(("live green %s: cup r %.3f, ball r %.3f, past the cup %.2f, half-width %.2f, felt %s"):format(
						rec.station, rec.cupR, rec.ballR, rec.edge, rec.halfW, if rec.surf then "measured" else "flat"))
					-- (2026-10-16): where the ball rests at every tee
					for k = 1, #P.TEES do
						local tee = Defs.puttTee(rec.orig, rec.cup, k)
						local sy = Defs.puttSurfY(rec.surf, rec.cup, rec.fwd or Vector3.zAxis, tee, rec.ballR)
						if sy then t.log(("  tee %d: the ball's centre at %.3f, the felt at %.3f"):format(k, sy, sy - rec.ballR)) end
					end
					for k = 1, #P.TEES do
						local tee = Defs.puttTee(rec.orig, rec.cup, k)
						for _, oc in ipairs({ "IN", "LIP_OUT", "SHORT", "LONG" }) do
							for seed = 1, 10 do
								local p = Defs.puttPath(tee, rec.cup, oc, seed, opts)
								local f = Vector3.new(rec.cup.X - tee.X, 0, rec.cup.Z - tee.Z).Unit
								local side = f:Cross(Vector3.yAxis)
								for i = 0, 100 do
									local rel = p.at(p.onGreen * i / 100) - tee
									t.assert(math.abs(rel:Dot(side)) <= rec.halfW + 1e-6, ("live %s: wide of the felt"):format(oc))
									t.assert(rel:Dot(f) <= Vector3.new(rec.cup.X - tee.X, 0, rec.cup.Z - tee.Z):Dot(f) + rec.edge + 1e-6,
										("live %s: past the end of the felt"):format(oc))
									-- (2026-10-16): on the felt, not through it (the mesh green has a ramp)
									local q = p.at(p.onGreen * i / 100)
									local sy = Defs.puttSurfY(rec.surf, rec.cup, f, q, rec.ballR)
									if sy then
										t.assert(q.Y >= sy - 0.03, ("live %s tee %d: %.3f into the felt"):format(oc, k, sy - q.Y))
									end
								end
							end
						end
					end
				end
			end,
		},
		{
			name = "PUTT: the green stays when its owner stands; a held PERFECT scores once and the ball comes back",
			timeout = 60,
			run = function(t)
				local Defs = defs()
				local P, it, putt, _wardrobe, plr, _char, root, hum, rec, SeatSafe = setup(t)
				t.eq(rec.model:GetAttribute(Defs.ATTR_KIND), Defs.ID.PUTT, "the green is not tagged PUTT")
				t.assert(rec.ball.Anchored, "the green's ball is still welded")
				local streak0 = putt.streaks[rec.owner]
				putt.streaks[rec.owner] = 0
				rec.model:SetAttribute("BSPuttStreak", 0)
				putt:_toTee(rec)
				-- count what the putt does
				local scores, lucks = 0, 0
				local realScore, realLuck = putt._score, putt._luck
				putt._score = function(self, ...)
					scores += 1
					return realScore(self, ...)
				end
				putt._luck = function(self, ...)
					lucks += 1
					return realLuck(self, ...)
				end
				t.cleanup(function()
					putt._score, putt._luck = nil, nil
					putt.streaks[rec.owner] = streak0
				end)

				-- 1. stand up: the green stays
				SeatSafe.standUp(hum)
				t.waitFor(function() return hum.SeatPart == nil end, 3, "could not stand up")
				task.wait(0.3)
				t.assert(rec.model.Parent ~= nil and not rec.dead, "the green went when its owner stood up")

				-- 2. step up to the ball and putt a PERFECT
				standBeside(root, hum, rec)
				task.wait(0.2)
				forget(it, plr, putt)
				putt:request(plr, rec.slot, "use", nil)
				t.eq(putt.addr[plr.Name], rec, "PUTT did not put the tester over the ball")
				local held = Defs.puttGreenAt()
				putt:request(plr, rec.slot, "charge", nil)
				putt.chargeAt[plr.Name] = os.clock() - held
				local t0 = os.clock()
				putt:request(plr, rec.slot, "putt", held)
				t.assert(rec.rolling ~= nil, "a held PERFECT did not roll")
				t.eq(rec.ball.Transparency, 1, "the green's ball is not hidden while its copy rolls")
				t.eq(putt.addr[plr.Name], nil, "still over the ball after the putt")
				-- spam mid-roll: no second putt
				forget(it, plr, putt)
				putt:request(plr, rec.slot, "use", nil)
				putt:request(plr, rec.slot, "charge", nil)
				putt.chargeAt[plr.Name] = os.clock() - held
				putt:request(plr, rec.slot, "putt", held)

				t.waitFor(function() return scores > 0 end, 4, "a PERFECT never scored")
				t.log(("scored %.2f s after the release"):format(os.clock() - t0))
				t.eq(rec.model:GetAttribute("BSPuttStreak"), 1, "the desk's streak")
				t.waitFor(function() return rec.rolling == nil end, 5, "the ball never came back")
				t.log(("back on the tee %.2f s after the release"):format(os.clock() - t0))
				t.eq(scores, 1, "one putt scored more than once")
				t.eq(lucks, 1, "one putt rolled for luck more than once")
				t.eq(rec.ball.Transparency, rec.ballAlpha, "the ball is not visible again")
				local tee2 = Defs.puttTee(rec.orig, rec.cup, Defs.puttTeeFor(1))
				t.assert((rec.ball.Position - tee2).Magnitude < 1e-3, "the ball is not on the next tee back")
				t.assert(P.TEES ~= nil, "no TEES")
			end,
		},
		{
			name = "PUTT: a putt with no charge, a forged hold, and a quick release never make",
			timeout = 45,
			run = function(t)
				local Defs = defs()
				local _P, it, putt, _wardrobe, plr, _char, root, hum, rec, SeatSafe = setup(t)
				SeatSafe.standUp(hum)
				t.waitFor(function() return hum.SeatPart == nil end, 3, "could not stand up")
				task.wait(0.2)
				local scores = 0
				local realScore = putt._score
				putt._score = function(self, ...)
					scores += 1
					return realScore(self, ...)
				end
				t.cleanup(function() putt._score = nil end)
				standBeside(root, hum, rec)
				task.wait(0.2)
				local held = Defs.puttGreenAt()

				-- a "putt" with no "charge": nothing
				forget(it, plr, putt)
				putt:request(plr, rec.slot, "use", nil)
				putt:request(plr, rec.slot, "putt", held)
				t.eq(rec.rolling, nil, "a putt with no charge rolled")

				-- charge and putt at once, claiming a PERFECT hold: the served time
				-- is ~0, so the claim is not believed, and that is a tap
				putt:request(plr, rec.slot, "charge", nil)
				putt:request(plr, rec.slot, "putt", held)
				t.eq(rec.rolling, nil, "an instant charge->putt claiming PERFECT rolled")

				-- a real 0.3 s hold claiming PERFECT: the server's 0.3 wins, SHORT
				putt:request(plr, rec.slot, "charge", nil)
				putt.chargeAt[plr.Name] = os.clock() - 0.3
				putt:request(plr, rec.slot, "putt", held)
				t.assert(rec.rolling ~= nil, "a real 0.3 s hold did not roll")
				t.waitFor(function() return rec.rolling == nil end, 6, "the ball never came back")
				t.eq(scores, 0, "a forged PERFECT scored")
				t.eq(rec.model:GetAttribute("BSPuttStreak"), 0, "a miss left the streak up")
			end,
		},
		{
			name = "PUTT: the green taken away mid-roll scores nothing and leaves nothing behind",
			timeout = 45,
			run = function(t)
				local Defs = defs()
				local _P, it, putt, wardrobe, plr, _char, root, hum, rec, SeatSafe = setup(t)
				SeatSafe.standUp(hum)
				t.waitFor(function() return hum.SeatPart == nil end, 3, "could not stand up")
				task.wait(0.2)
				local scores = 0
				local realScore = putt._score
				putt._score = function(self, ...)
					scores += 1
					return realScore(self, ...)
				end
				t.cleanup(function() putt._score = nil end)
				standBeside(root, hum, rec)
				task.wait(0.2)
				forget(it, plr, putt)
				putt:request(plr, rec.slot, "use", nil)
				local held = Defs.puttGreenAt()
				putt:request(plr, rec.slot, "charge", nil)
				putt.chargeAt[plr.Name] = os.clock() - held
				putt:request(plr, rec.slot, "putt", held)
				t.assert(rec.rolling ~= nil, "the PERFECT did not roll")
				-- the owner takes it off while it rolls (standing: it goes).
				-- (2026-10-16): by lending another `floor` item, not by giving the
				-- loan back: her real profile wears the green, so a plain give-back
				-- left it worn (and rightly still there)
				wardrobe:devLend(plr, "SAFE")
				t.waitFor(function() return rec.model.Parent == nil end, 2, "the green did not go when it was taken off")
				task.wait(3)
				t.eq(scores, 0, "a green that was taken away still scored")
				t.assert(rec.dead, "the green's record is not dead")
				t.eq(rec.rolling, nil, "the dead green is still rolling")
				t.eq(putt.addr[plr.Name], nil, "the tester is still over a ball")
				for _, r in ipairs(putt:list()) do
					t.assert(r ~= rec, "the dead green is still listed")
				end
				-- a request for its slot now is nothing (and no error)
				forget(it, plr, putt)
				putt:request(plr, rec.slot, "use", nil)
				putt:request(plr, rec.slot, "charge", nil)
				putt:request(plr, rec.slot, "putt", held)
				t.eq(putt.addr[plr.Name], nil, "a request for a gone green put the tester over a ball")
			end,
		},
	},
}
