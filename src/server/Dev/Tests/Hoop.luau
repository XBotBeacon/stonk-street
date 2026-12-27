--!nonstrict
--[[
	Hoop — the basketball's shot and its bonus (2026-10-11).

	The owner: shoot the ball along a trajectory, and a make "just provides
	better luck". The claims:

	  HOOP v2 (2026-10-14; docs/BASKETBALL_REDESIGN_2026-10-14.md): the
	  launch formula (hoopPower / hoopDirection) went with the physics ball.
	  The shot is now pure functions in InteractDefs, claimed here:
	  green    a release in the green goes in from 8, 21 and 40 studs,
	           whatever the roll (a swish).
	  window   the green half-width never grows with distance, runs from
	           GREEN_HALF_NEAR to GREEN_HALF_FAR, and the good band is
	           GOOD_MULT of it.
	  misses   past AIRBALL_ERR (or held to the auto-release, or junk) is an
	           airball; early goes short, late goes long, on the arc too.
	  hold     the client's held is believed only within HOLD_SLACK of the
	           server's own timing of the two remotes.
	  arc      a make's ball is at the rim centre at `through`; the apex is
	           never more than APEX_MAX over the higher of hand and rim, and
	           stays CEILING_CLEAR under a ceiling; same seed, same ball.
	  target   the nearest rim in MAX_RANGE that can be seen; out of range
	           is "far", in range but blocked is "sight".
	  ring     (2026-10-15) no arc's ball goes through the real ring (the
	           live hoop's measured ring / tube / board) or into the board,
	           and a swish comes down at MIN_ENTRY or steeper.
	  e2e      (2026-10-15) the server path end to end: TAKE A BALL, equip,
	           a held PERFECT from 12 studs ("charge" then "shoot"): one
	           _score, one luck grant, and it shoots again.
	           HOOP v3 (2026-10-15): the Tool LEAVES (gone from the hand and
	           the Backpack, its slot kept: BSHotbarAway), spam mid-flight
	           neither shoots nor takes a second ball, and a FRESH ball comes
	           back into the same slot, in the hand.
	  ball     (v3) the ball is the hoop's real basketball: the Tool's Handle
	           is the BBH_Ball mesh with the BBH_BallSeams mesh welded on,
	           0.75-1 stud, and ReplicatedStorage.BS_HoopBall is the same.
	  deep     (2026-10-21) past MAX_RANGE a shot is no longer refused: up to
	           DEEP_RANGE it happens, the green and good windows shrinking
	           to GREEN_HALF_DEEP / GOOD_MULT_DEEP (still makeable), a GOOD
	           rattles in less; only past DEEP_RANGE (or with no look at
	           the rim) is it TOO FAR / blocked.
	  refuse   (v3) a refused shot (TOO FAR) keeps the ball in the hand and
	           holds no slot; a new body mid-flight gets nothing back and the
	           slot is let go.
	  tiers    the distance names: 4 LAYUP, 12 MID-RANGE, 21 THREE-POINTER,
	           30 DEEP THREE, 60 HALF-COURT (Config.INTERACT.HOOP.TIERS).
	  luck     a make from 21 studs while TRADING grants exactly
	           round(min(LUCK_BASE + LUCK_PER_STUD x (21 - LUCK_MIN_DIST),
	           LUCK_MAX)) seconds and Fortune is lucky for that long; the
	           distance is HORIZONTAL (the shooter's feet are on the floor,
	           the rim is not); the streak board still counts the make.
	  layup    a make from 5 studs grants nothing ("layup"), Fortune unmoved.
	  spam     the same shooter making the same shot again and again gets
	           LUCK_DECAY x less each time and then nothing ("cooldown"),
	           and Fortune's window never grows past the first grant.
	  bell     off the clock (after the bell) a make grants nothing
	           ("offclock").

	The makes are driven through Interactables:_score with a ball record and
	no physics: what is under test is the policy and the wiring to Fortune
	(Main's setLuckHandler). Since HOOP v2 that is also exactly what the
	server does when a scripted make drops through the rim.
	The shooter's name is made up, so the toast other clients see reads
	HOOPTESTER and no replay plays on anyone's camera.
]]

local SHOOTER = "HoopTester"

local function defs()
	return require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("InteractDefs"))
end

-- Config.INTERACT.HOOP.SHOT (HOOP v2, ConfigLate)
local function shot(t)
	local S = t.Config.INTERACT.HOOP.SHOT
	if not S then t.skip("Config.INTERACT.HOOP.SHOT missing (ConfigLate)") end
	return S
end

local function interact(t)
	return t.needService("interact")
end

local function fortuneOf(t)
	local f = t.svc.fortune
	if not f then t.skip("svc.fortune missing") end
	return f
end

local function firstHoop(t, it)
	local hoop = it.hoops and it.hoops[1]
	if not hoop or not hoop.rim then t.skip("no hoop with a BBH_Rim in this place") end
	return hoop
end

-- Put the hoop's streak and the shooter's luck log back, and Fortune's
-- window where it was, whatever the test did.
local function guard(t, it, fortune, hoop)
	local streak, best, who, lastAt = hoop.streak, hoop.best, hoop.who, hoop.lastScoreAt
	local luckUntil = fortune.luckUntil
	it.hoopLuckLog[SHOOTER] = nil
	fortune.luckUntil = 0
	t.cleanup(function()
		hoop.streak, hoop.best, hoop.who, hoop.lastScoreAt = streak, best, who, lastAt
		if hoop.board then
			hoop.board:SetAttribute("BSStreak", streak)
			hoop.board:SetAttribute("BSStreakBest", best)
			hoop.board:SetAttribute("BSStreakWho", who)
		end
		it.hoopLuckLog[SHOOTER] = nil
		fortune.luckUntil = luckUntil
	end)
end

-- A made shot from `dist` horizontal studs out in front of the hoop, the
-- feet on the floor at y = 0 (the rim is ~7+ studs up; that height must not
-- count).
local function make(it, hoop, dist)
	local rim = hoop.rim.Position
	local out = hoop.outward or Vector3.new(0, 0, -1)
	local origin = Vector3.new(rim.X, 0, rim.Z) + out * dist
	return it:_score(hoop, {
		throwerName = SHOOTER,
		origin = origin,
		launch = origin + Vector3.new(0, 4, 0),
		born = os.clock() - 0.9,
		path = nil,
	})
end

local function expected(t, dist)
	local H = t.Config.INTERACT.HOOP
	return math.floor(math.min(H.LUCK_BASE + H.LUCK_PER_STUD * (dist - H.LUCK_MIN_DIST), H.LUCK_MAX) + 0.5)
end

return {
	suite = "Hoop",
	order = 61,
	tests = {
		{
			name = "HOOP v2: a green release goes in from 8, 21 and 40 studs, whatever the roll",
			run = function(t)
				local Defs = defs()
				for _, dist in ipairs({ 8, 21, 40 }) do
					local centre = Defs.hoopGreenAt()
					local half = Defs.hoopGreenHalf(dist)
					for _, held in ipairs({ centre, centre - half * 0.95, centre + half * 0.95 }) do
						for _, roll in ipairs({ 0, 0.5, 0.999, 1, 0 / 0 }) do
							local outcome, _, grade = Defs.hoopOutcome(held, dist, roll)
							t.eq(grade, "PERFECT", ("grade, %d studs, held %.3f"):format(dist, held))
							t.eq(outcome, "SWISH", ("outcome, %d studs, held %.3f, roll %s"):format(dist, held, tostring(roll)))
						end
					end
				end
			end,
		},
		{
			name = "HOOP v2: the green window never widens with distance",
			run = function(t)
				local Defs = defs()
				local S = shot(t)
				t.near(Defs.hoopGreenHalf(0), S.GREEN_HALF_NEAR, 1e-9, "a layup's window")
				t.near(Defs.hoopGreenHalf(S.NEAR_DIST), S.GREEN_HALF_NEAR, 1e-9, "the window at NEAR_DIST")
				t.near(Defs.hoopGreenHalf(S.FAR_DIST), S.GREEN_HALF_FAR, 1e-9, "the window at FAR_DIST")
				t.near(Defs.hoopGreenHalf(S.MAX_RANGE), S.GREEN_HALF_FAR, 1e-9, "the window from half-court to MAX_RANGE")
				-- (2026-10-21) past MAX_RANGE it keeps shrinking, to GREEN_HALF_DEEP
				t.near(Defs.hoopGreenHalf(500), math.min(S.GREEN_HALF_DEEP or 0.008, S.GREEN_HALF_FAR), 1e-9,
					"the window far past DEEP_RANGE")
				local last = math.huge
				for d = 0, 160, 0.5 do
					local h = Defs.hoopGreenHalf(d)
					t.assert(h <= last + 1e-12, ("the window grew from %.4f to %.4f at %.1f studs"):format(last, h, d))
					last = h
				end
				t.log(("green at 21 studs: +/-%d ms"):format(math.floor(Defs.hoopGreenHalf(21) * 1000 + 0.5)))
				-- just outside the green is GOOD, just outside GOOD_MULT is not
				local half = Defs.hoopGreenHalf(21)
				local centre = Defs.hoopGreenAt()
				local _, _, g1 = Defs.hoopOutcome(centre + half * 1.1, 21, 0.5)
				t.eq(g1, "GOOD", "just past the green")
				local _, _, g2 = Defs.hoopOutcome(centre + half * S.GOOD_MULT * 1.05, 21, 0.5)
				t.eq(g2, "LATE", "just past the good band")
				local _, _, g3 = Defs.hoopOutcome(centre - half * S.GOOD_MULT * 1.05, 21, 0.5)
				t.eq(g3, "EARLY", "just short of the good band")
			end,
		},
		{
			name = "HOOP v2: way off is an airball; early goes short, late goes long",
			run = function(t)
				local Defs = defs()
				local S = shot(t)
				local centre = Defs.hoopGreenAt()
				local early = centre - S.AIRBALL_ERR - 0.01
				local late = centre + S.AIRBALL_ERR + 0.01
				for _, roll in ipairs({ 0, 0.5, 1 }) do
					local o1, s1, g1 = Defs.hoopOutcome(early, 21, roll)
					t.eq(o1, "AIRBALL", "too early")
					t.eq(s1, "short", "too early goes")
					t.eq(g1, "EARLY", "too early reads")
					local o2, s2 = Defs.hoopOutcome(late, 21, roll)
					t.eq(o2, "AIRBALL", "too late")
					t.eq(s2, "long", "too late goes")
					local o3, s3, g3 = Defs.hoopOutcome(S.METER_TIME + S.OVERHOLD, 21, roll)
					t.eq(o3, "AIRBALL", "held to the auto-release")
					t.eq(s3, "long", "overheld goes")
					t.eq(g3, "LATE", "overheld reads")
					local o4 = Defs.hoopOutcome(0 / 0, 21, roll)
					t.eq(o4, "AIRBALL", "a NaN hold")
				end
				-- a rim-out (outside good, a missed roll) keeps its side too
				local half = Defs.hoopGreenHalf(21)
				local o5, s5 = Defs.hoopOutcome(centre - half * S.GOOD_MULT - 0.02, 21, 0.99)
				t.eq(o5, "RIM_OUT", "a bad early release, missed roll")
				t.eq(s5, "short", "its side")
				local o6, s6 = Defs.hoopOutcome(centre + half * S.GOOD_MULT + 0.02, 21, 0.99)
				t.eq(o6, "RIM_OUT", "a bad late release, missed roll")
				t.eq(s6, "long", "its side")
				-- and on the arc: an early miss first touches something nearer the
				-- shooter than the rim is, a late one further away
				local from, rim = Vector3.new(0, 6, 21), Vector3.new(0, 10, 0)
				local opts = { floorY = 0, outward = Vector3.new(0, 0, 1) }
				for _, case in ipairs({ { "RIM_OUT", "short" }, { "RIM_OUT", "long" }, { "AIRBALL", "short" }, { "AIRBALL", "long" } }) do
					local arc = Defs.hoopArc(from, rim, case[1], case[2], 7, opts)
					local first = arc.events[1]
					local d = Vector3.new(first.at.X - from.X, 0, first.at.Z - from.Z).Magnitude
					if case[2] == "short" then
						t.assert(d < 21, ("%s short first touches %.2f studs out (the rim is 21)"):format(case[1], d))
					else
						t.assert(d > 21, ("%s long first touches %.2f studs out (the rim is 21)"):format(case[1], d))
					end
					t.eq(arc.through, nil, case[1] .. " never drops through the rim")
				end
			end,
		},
		{
			name = "HOOP v2: the client's hold is believed only within HOLD_SLACK of the server's",
			run = function(t)
				local Defs = defs()
				local S = shot(t)
				t.near(Defs.hoopHold(0.68, 0.70), 0.68, 1e-9, "a claim that agrees")
				t.near(Defs.hoopHold(0.68, 0.68 + S.HOLD_SLACK + 0.05), 0.68 + S.HOLD_SLACK + 0.05, 1e-9,
					"a claim too far from the served time loses to it")
				t.near(Defs.hoopHold(0.68, 0.2), 0.2, 1e-9, "a forged PERFECT on a short hold")
				t.near(Defs.hoopHold(0 / 0, 0.5), 0.5, 1e-9, "a NaN claim")
				t.near(Defs.hoopHold("0.68", 0.5), 0.5, 1e-9, "a string claim")
				t.near(Defs.hoopHold(math.huge, 0.5), 0.5, 1e-9, "an infinite claim")
				t.near(Defs.hoopHold(nil, 30), S.METER_TIME + S.OVERHOLD, 1e-9, "a charge left running is clamped to the auto-release")
				t.near(Defs.hoopHold(-1, -0.9), 0, 1e-9, "never negative")
			end,
		},
		{
			name = "HOOP v2: the arc drops a make through the rim centre and keeps under APEX_MAX",
			run = function(t)
				local Defs = defs()
				local S = shot(t)
				local rim = Vector3.new(10, 9.5, -4)
				local cases = { { "SWISH", "long" }, { "RIM_IN", "short" }, { "RIM_IN", "long" }, { "RIM_OUT", "short" }, { "AIRBALL", "long" }, { "AIRBALL", "short" } }
				for _, dist in ipairs({ 3, 8, 21, 40, 48 }) do
					local from = rim + Vector3.new(dist * 0.6, -3.5, dist * 0.8)
					for _, case in ipairs(cases) do
						local arc = Defs.hoopArc(from, rim, case[1], case[2], 99, { floorY = 0 })
						local label = ("%s %s from %d studs"):format(case[1], case[2], dist)
						t.assert((arc.at(0) - from).Magnitude < 1e-3, label .. ": does not start at the hand")
						if case[1] == "SWISH" or case[1] == "RIM_IN" then
							t.assert(arc.through ~= nil, label .. ": no through time")
							t.assert((arc.at(arc.through) - rim).Magnitude < 1e-3,
								("%s: at %s at through, not the rim centre"):format(label, t.fmt(arc.at(arc.through))))
						end
						local top = -math.huge
						for i = 0, 200 do
							top = math.max(top, arc.at(arc.flight * i / 200).Y)
						end
						t.assert(top - math.max(from.Y, rim.Y) <= S.APEX_MAX + 1e-3,
							("%s: apex %.2f over the hand/rim, APEX_MAX %.2f"):format(label, top - math.max(from.Y, rim.Y), S.APEX_MAX))
						t.assert(arc.total >= arc.flight and arc.total < 6, ("%s: total %.2f s"):format(label, arc.total))
						t.near(arc.at(arc.total).Y, Defs.SIZE.BALL / 2, 1e-3, label .. ": comes to rest on the floor")
					end
				end
				-- a low ceiling wins over APEX_BASE
				local from = rim + Vector3.new(0, -3.5, 20)
				local low = Defs.hoopArc(from, rim, "SWISH", "long", 1, { floorY = 0, ceilingY = rim.Y + 3 })
				local top = -math.huge
				for i = 0, 200 do top = math.max(top, low.at(low.flight * i / 200).Y) end
				t.assert(top <= rim.Y + 3 - S.CEILING_CLEAR + 0.5 + 1e-3, ("apex %.2f under a ceiling at %.2f"):format(top, rim.Y + 3))
				-- the same packet draws the same ball
				local a1 = Defs.hoopArc(from, rim, "RIM_OUT", "short", 4242, { floorY = 0 })
				local a2 = Defs.hoopArc(from, rim, "RIM_OUT", "short", 4242, { floorY = 0 })
				for i = 0, 20 do
					local tt = a1.total * i / 20
					t.assert((a1.at(tt) - a2.at(tt)).Magnitude < 1e-6, "two clients drew different balls at t = " .. tt)
				end
			end,
		},
		{
			name = "HOOP v2: the target is the nearest rim in range that can be seen",
			run = function(t)
				local Defs = defs()
				local S = shot(t)
				local feet = Vector3.new(0, 0, 0)
				local near = Vector3.new(0, 9, 10)
				local farther = Vector3.new(0, 9, -20)
				local i, d, why = Defs.hoopPick(feet, { farther, near }, nil)
				t.eq(i, 2, "the nearer rim")
				t.near(d, 10, 1e-6, "horizontal distance (the rim's height must not count)")
				t.eq(why, nil, "why-not")
				i = Defs.hoopPick(feet, { farther, near }, function(k) return k ~= 2 end)
				t.eq(i, 1, "the nearer rim is blocked: the next one in range")
				i, _, why = Defs.hoopPick(feet, { farther, near }, function() return false end)
				t.eq(i, nil, "both blocked")
				t.eq(why, "sight", "why-not, blocked")
				-- (2026-10-21): past MAX_RANGE is a DEEP shot, not refused
				i, d, why = Defs.hoopPick(Vector3.new(0, 0, S.MAX_RANGE + 11), { near }, nil)
				t.eq(i, 1, "past MAX_RANGE, inside DEEP_RANGE: a deep shot")
				t.eq(why, nil, "why-not, deep")
				t.near(d, S.MAX_RANGE + 1, 1e-6, "the distance it reports")
				local hard = Defs.hoopHardRange()
				i, d, why = Defs.hoopPick(Vector3.new(0, 0, hard + 11), { near }, nil)
				t.eq(i, nil, "past DEEP_RANGE")
				t.eq(why, "far", "why-not, past the hard cap")
				t.near(d, hard + 1, 1e-6, "the distance it reports past the cap")
				i, _, why = Defs.hoopPick(Vector3.new(0, 0, S.MAX_RANGE + 11), { near }, function() return false end)
				t.eq(why, "sight", "a deep shot still needs a clear look at the rim")
				i, _, why = Defs.hoopPick(Vector3.new(0 / 0, 0, 0), { near }, nil)
				t.eq(i, nil, "a NaN position")
				t.eq(why, "far", "why-not, NaN")
				-- and the server's own look: the hoop in this place is visible
				-- from 6 studs straight out in front of it
				local it = t.svc and t.svc.interact
				local hoop = it and it.hoops and it.hoops[1]
				if hoop and hoop.rim and it._hoopSight then
					local out = hoop.outward or Vector3.new(0, 0, -1)
					local chest = hoop.rim.Position + out * 6 - Vector3.new(0, 1, 0)
					t.assert(it:_hoopSight(chest, hoop), "the server cannot see the rim from 6 studs out in front")
				else
					t.log("no live hoop: the server's raycast was not exercised")
				end
			end,
		},
		{
			-- HOOP v2 (2026-10-15): measured in Play, a 35-stud swish came in at
			-- 21° and went through the front of the ring (0.34 from the tube's
			-- centre line; the ball + the tube is 0.51), a rim shot sat inside
			-- the metal and a backboard miss sat in the board.
			name = "HOOP v2: no arc goes through the real ring or into the board",
			run = function(t)
				local Defs = defs()
				local it = t.svc and t.svc.interact
				local hoop = it and it.hoops and it.hoops[1]
				local rim, out, shape
				if hoop and hoop.rim and hoop.shape then
					rim, out, shape = hoop.rim.Position, hoop.outward, hoop.shape
					t.log(("the live hoop: ring %.3f, tube %.3f, board %s"):format(shape.ring, shape.tube, tostring(shape.board)))
					t.near(shape.ring, 0.81, 0.15, "the measured ring's centre-line radius")
					t.assert(shape.board ~= nil and shape.board > shape.ring, "no board face found behind the ring")
				else
					rim, out, shape = Vector3.new(0, 7.1, 0), Vector3.new(-1, 0, 0), { ring = 0.81, tube = 0.09, board = 0.98 }
					t.log("no live hoop: the BBH_* numbers")
				end
				local ballR = Defs.SIZE.BALL / 2
				local need = ballR + shape.tube - 0.01
				local worst, worstAt = math.huge, ""
				for _, dist in ipairs({ 4, 8, 20, 35, 45 }) do
					for _, ang in ipairs({ 0, 40, -60 }) do
						local dir = CFrame.Angles(0, math.rad(ang), 0):VectorToWorldSpace(out)
						local from = Vector3.new(rim.X, rim.Y - 7.1, rim.Z) + dir * dist + Vector3.new(0, 6.04, 0)
						for _, case in ipairs({ { "SWISH", "long" }, { "RIM_IN", "short" }, { "RIM_IN", "long" }, { "RIM_OUT", "short" }, { "RIM_OUT", "long" }, { "AIRBALL", "long" } }) do
							for seed = 1, 6 do
								local arc = Defs.hoopArc(from, rim, case[1], case[2], seed * 7919, {
									floorY = rim.Y - 7.1, ceilingY = rim.Y + 4.3, outward = out,
									ring = shape.ring, tube = shape.tube, board = shape.board,
								})
								for i = 0, 600 do
									local p = arc.at(arc.total * i / 600)
									local d = Vector3.new(p.X - rim.X, 0, p.Z - rim.Z).Magnitude
									local tube = math.sqrt((d - shape.ring) ^ 2 + (p.Y - rim.Y) ^ 2)
									if tube < worst then
										worst = tube
										worstAt = ("%s %s from %d studs at %d°, seed %d"):format(case[1], case[2], dist, ang, seed)
									end
									local behind = (p - rim):Dot(-out)
									if math.abs(p.Y - rim.Y) < 2.5 and behind > (shape.board or 0.98) - ballR + 0.01 then
										t.fail(("%s %s from %d studs at %d°: the ball is %.2f into the board"):format(
											case[1], case[2], dist, ang, behind - ((shape.board or 0.98) - ballR)))
									end
								end
								if case[1] == "SWISH" then
									local a, b = arc.at((arc.through :: number) - 0.01), arc.at(arc.through :: number)
									local h = Vector3.new(b.X - a.X, 0, b.Z - a.Z).Magnitude
									local deg = math.deg(math.atan2(a.Y - b.Y, h))
									t.assert(deg >= (shot(t).MIN_ENTRY or 45) - 2, ("a swish from %d studs comes in at %.1f°"):format(dist, deg))
								end
							end
						end
					end
				end
				t.log(("closest the ball's centre comes to the tube's: %.3f (%s); ball + tube %.3f"):format(worst, worstAt, ballR + shape.tube))
				t.assert(worst >= need, ("the ball goes through the ring: %.3f < %.3f (%s)"):format(worst, need, worstAt))
			end,
		},
		{
			-- HOOP v2 (2026-10-15): the real server path, end to end. A ball is
			-- taken at the hoop ("take"), equipped, and shot from 12 studs with a
			-- held PERFECT (the "charge" remote's time faked GREEN_AT ago, the
			-- client's claim agreeing). It must score exactly once, buy luck
			-- exactly once, hide the Tool's ball while it flies and give it back.
			name = "HOOP v2: end to end, a held PERFECT from 12 studs scores once and the ball comes back",
			timeout = 60,
			run = function(t)
				local Defs = defs()
				local S = shot(t)
				local it = interact(t)
				t.startRun()
				local fortune = fortuneOf(t)
				local hoop = firstHoop(t, it)
				local plr, char, root, hum = t.needCharacter()
				t.waitFor(function() return it:_tradingLive() end, 5, "Interactables never saw TRADING")

				local home = root.CFrame
				local luckUntil = fortune.luckUntil
				local streak, best, who, lastAt = hoop.streak, hoop.best, hoop.who, hoop.lastScoreAt
				local logBefore = it.hoopLuckLog[plr.Name]
				it.hoopLuckLog[plr.Name] = nil
				fortune.luckUntil = 0
				local function dropBalls()
					for _, c in ipairs({ char, plr:FindFirstChildOfClass("Backpack") }) do
						if c then
							for _, x in ipairs(c:GetChildren()) do
								if x:IsA("Tool") and x.Name == "BBH_Basketball" then x:Destroy() end
							end
						end
					end
				end
				-- count what the shot really does: _score and the luck it bought
				local scores, lucks = 0, {}
				local realScore, realLuck = it._score, it._hoopLuck
				it._score = function(self, h, ball)
					scores += 1
					return realScore(self, h, ball)
				end
				it._hoopLuck = function(self, name, dist)
					local s, why, left = realLuck(self, name, dist)
					table.insert(lucks, { s = s, why = why })
					return s, why, left
				end
				t.cleanup(function()
					it._score, it._hoopLuck = nil, nil -- back to the class methods
					dropBalls()
					it.hoopLuckLog[plr.Name] = logBefore
					fortune.luckUntil = luckUntil
					hoop.streak, hoop.best, hoop.who, hoop.lastScoreAt = streak, best, who, lastAt
					if hoop.board then
						hoop.board:SetAttribute("BSStreak", streak)
						hoop.board:SetAttribute("BSStreakBest", best)
						hoop.board:SetAttribute("BSStreakWho", who)
					end
					if root.Parent then root.CFrame = home end
				end)

				local rim = hoop.rim.Position
				local out = hoop.outward or Vector3.new(0, 0, -1)
				local function standAt(dist: number)
					local spot = Vector3.new(rim.X, rim.Y, rim.Z) + out * dist
					local ground = workspace:Raycast(spot, Vector3.new(0, -30, 0), it:_hoopRayParams(hoop))
					local y = (if ground then ground.Position.Y else 0) + hum.HipHeight + root.Size.Y / 2
					root.AssemblyLinearVelocity = Vector3.zero
					root.CFrame = CFrame.lookAt(Vector3.new(spot.X, y, spot.Z), Vector3.new(rim.X, y, rim.Z))
				end

				-- 1. take a ball at the hoop, the prompt's own server path
				dropBalls()
				standAt(4)
				task.wait(0.2)
				it.cooldowns[tostring(plr.UserId) .. ":" .. Defs.ID.HOOP] = nil
				it:_hoop(plr, hoop.slot, "take", nil)
				local tool = t.waitFor(function()
					local bp = plr:FindFirstChildOfClass("Backpack")
					return (bp and bp:FindFirstChild("BBH_Basketball")) or char:FindFirstChild("BBH_Basketball")
				end, 3, "TAKE A BALL gave no ball")
				if tool.Parent ~= char then hum:EquipTool(tool) end
				t.waitFor(function() return tool.Parent == char end, 3, "the ball never got into the hand")
				local handle = tool:FindFirstChild("Handle")
				t.assert(handle and handle:IsA("BasePart"), "the ball has no Handle")
				local slot = tool:GetAttribute("BSSlot")
				t.assert(typeof(slot) == "number", "the ball has no hotbar slot")
				local function ballsCarried(): number
					local n = 0
					for _, c in ipairs({ char, plr:FindFirstChildOfClass("Backpack") }) do
						if c then
							for _, x in ipairs(c:GetChildren()) do
								if x:IsA("Tool") and x.Name == "BBH_Basketball" then n += 1 end
							end
						end
					end
					return n
				end

				-- 2. a held PERFECT from 12 studs
				standAt(12)
				task.wait(0.3)
				it.hoopShotAt[plr.Name] = nil
				local held = Defs.hoopGreenAt()
				it:_hoop(plr, hoop.slot, "charge", nil)
				it.hoopChargeAt[plr.Name] = os.clock() - held -- the press, GREEN_AT ago
				local t0 = os.clock()
				it:_hoop(plr, hoop.slot, "shoot", held)
				-- HOOP v3 (2026-10-15): the ball LEFT: no Tool in the hand or the
				-- Backpack, the slot kept for it
				task.wait() -- (the destroy's deferred handlers)
				t.eq(tool.Parent, nil, "the shot ball's Tool is still somewhere")
				t.eq(ballsCarried(), 0, "a ball is still in the hand or the Backpack mid-flight")
				t.eq(plr:GetAttribute("BSHotbarAway"), slot, "the ball's hotbar slot is not kept (BSHotbarAway)")
				local inv = it.inventory
				if inv then
					local snap = inv.snapshot(plr)
					t.eq(snap.slots[slot], nil, "the hotbar still lists the ball in its slot")
					t.eq(snap.held.BBH_Basketball, slot, "Inventory does not hold the slot")
				end
				t.eq(scores, 0, "it scored before the ball got there")
				-- spam mid-flight: no second shot, no second ball from the hoop
				local away = it.hoopAway[plr.Name]
				t.assert(away ~= nil, "no away record for the flying ball")
				it.hoopShotAt[plr.Name] = nil
				it:_hoop(plr, hoop.slot, "charge", nil)
				it:_hoop(plr, hoop.slot, "shoot", held)
				it.cooldowns[tostring(plr.UserId) .. ":" .. Defs.ID.HOOP] = nil
				standAt(4)
				it:_hoop(plr, hoop.slot, "take", nil)
				task.wait(0.1)
				t.eq(ballsCarried(), 0, "spam mid-flight produced a ball")
				t.eq(it.hoopAway[plr.Name], away, "spam mid-flight started a second shot")
				standAt(12)

				-- 3. it drops through: one make, one luck
				t.waitFor(function() return scores > 0 end, 4, "a PERFECT from 12 studs never scored")
				local flew = os.clock() - t0
				t.log(("scored %.2f s after the release; luck %s"):format(flew, tostring(lucks[1] and lucks[1].s)))
				t.assert(flew >= S.WINDUP, ("scored %.2f s after the release, before the WINDUP"):format(flew))
				t.eq(#lucks, 1, "luck rolls for one make")
				t.eq(lucks[1].why, nil, "why-not")
				t.eq(lucks[1].s, expected(t, 12), "seconds of luck from 12 studs")
				t.assert(fortune:isLucky(), "Fortune is not lucky after the make")

				-- 4. a FRESH ball comes back, into the same slot, in the hand
				local back = t.waitFor(function()
					local b = char:FindFirstChild("BBH_Basketball")
					return if b and b:IsA("Tool") then b else nil
				end, 6, "the ball never came back to the hand")
				t.log(("back in the hand %.2f s after the release, slot %s"):format(os.clock() - t0, tostring(back:GetAttribute("BSSlot"))))
				t.assert(back ~= tool, "the old Tool came back instead of a fresh one")
				t.eq(back:GetAttribute("BSSlot"), slot, "the ball came back to another slot")
				t.eq(plr:GetAttribute("BSHotbarAway"), nil, "the slot is still marked away")
				t.eq(ballsCarried(), 1, "balls carried after the return")
				task.wait(0.5)
				t.eq(scores, 1, "one shot scored more than once")
				t.eq(#lucks, 1, "one shot bought luck more than once")
				-- and the fresh ball shoots again (no stuck state)
				it.hoopShotAt[plr.Name] = nil
				it:_hoop(plr, hoop.slot, "charge", nil)
				it.hoopChargeAt[plr.Name] = os.clock() - held
				it:_hoop(plr, hoop.slot, "shoot", held)
				task.wait()
				t.eq(back.Parent, nil, "a second shot with the returned ball did not leave")
				local again = t.waitFor(function()
					local b = char:FindFirstChild("BBH_Basketball")
					return if b and b:IsA("Tool") then b else nil
				end, 8, "the second ball never came back")
				t.eq(again:GetAttribute("BSSlot"), slot, "the second ball came back to another slot")
			end,
		},
		{
			-- HOOP v3 (2026-10-15): "the ball is not a basketball, it is an orange"
			name = "HOOP v3: the ball in the hand and in the air is the hoop's real basketball mesh",
			timeout = 30,
			run = function(t)
				local Defs = defs()
				local it = interact(t)
				local hoop = firstHoop(t, it)
				local body = hoop.ballTemplate
				local seams = hoop.seamsTemplate
				if not (body and body:IsA("MeshPart")) then t.skip("this hoop has no BBH_Ball mesh (the Parts placeholder)") end
				t.assert(seams and seams:IsA("MeshPart"), "the hoop's BBH_BallSeams mesh was not found")
				local tool = it:_hoopBallTool(hoop)
				t.cleanup(function() tool:Destroy() end)
				local handle = tool:FindFirstChild("Handle")
				t.assert(handle and handle:IsA("MeshPart"), "the Handle is not a MeshPart")
				t.eq(handle.MeshId, body.MeshId, "the Handle's mesh")
				local sm = tool:FindFirstChild("Seams")
				t.assert(sm and sm:IsA("MeshPart"), "the Tool has no Seams mesh")
				t.eq(sm.MeshId, seams.MeshId, "the seams' mesh")
				local w = sm:FindFirstChildOfClass("WeldConstraint")
				t.assert(w and w.Part0 == handle and w.Part1 == sm, "the seams are not welded to the Handle")
				t.assert(not sm.Anchored and sm.Massless and not sm.CanCollide, "the seams would drag or collide")
				t.near((sm.Position - handle.Position).Magnitude, 0, 0.02, "the seams are off the ball's centre")
				local d = handle.Size.X
				t.log(("the ball: %.2f studs (the rim's ring %.2f across); seams %.2f"):format(d, (hoop.shape.ring or 0.81) * 2, sm.Size.X))
				t.assert(d >= 0.75 and d <= 1.0, ("the ball is %.2f studs, not 0.75-1"):format(d))
				local rs = game:GetService("ReplicatedStorage"):FindFirstChild("BS_HoopBall")
				t.assert(rs and rs:FindFirstChild("Ball") and rs.Ball:IsA("MeshPart"), "ReplicatedStorage.BS_HoopBall.Ball missing")
				t.eq(rs.Ball.MeshId, body.MeshId, "the shared flight ball's mesh")
				local rsSeams = rs.Ball:FindFirstChild("Seams")
				t.assert(rsSeams and rsSeams:IsA("MeshPart") and rsSeams.MeshId == seams.MeshId, "the shared flight ball has no seams")
				t.near(Defs.SIZE.BALL, d, 0.01, "the arc's ball size (InteractDefs.SIZE.BALL) and the mesh disagree")
			end,
		},
		{
			name = "HOOP v3: a refused shot keeps the ball; a new body mid-flight gets nothing back",
			timeout = 40,
			run = function(t)
				local Defs = defs()
				local S = shot(t)
				local it = interact(t)
				t.startRun()
				local hoop = firstHoop(t, it)
				local plr, char, root, hum = t.needCharacter()
				local home = root.CFrame
				local range = S.MAX_RANGE
				local deepRange = S.DEEP_RANGE -- (2026-10-21): the hard cap is DEEP_RANGE now
				local function dropBalls()
					for _, c in ipairs({ char, plr:FindFirstChildOfClass("Backpack") }) do
						if c then
							for _, x in ipairs(c:GetChildren()) do
								if x:IsA("Tool") and x.Name == "BBH_Basketball" then x:Destroy() end
							end
						end
					end
				end
				t.cleanup(function()
					S.MAX_RANGE = range
					S.DEEP_RANGE = deepRange
					dropBalls()
					it.hoopAway[plr.Name] = nil
					if it.inventory then it.inventory.unhold(plr, "BBH_Basketball") end
					if root.Parent then root.CFrame = home end
				end)
				local rim = hoop.rim.Position
				local out = hoop.outward or Vector3.new(0, 0, -1)
				local function standAt(dist: number)
					local spot = Vector3.new(rim.X, rim.Y, rim.Z) + out * dist
					local ground = workspace:Raycast(spot, Vector3.new(0, -30, 0), it:_hoopRayParams(hoop))
					local y = (if ground then ground.Position.Y else 0) + hum.HipHeight + root.Size.Y / 2
					root.AssemblyLinearVelocity = Vector3.zero
					root.CFrame = CFrame.lookAt(Vector3.new(spot.X, y, spot.Z), Vector3.new(rim.X, y, rim.Z))
				end
				dropBalls()
				standAt(4)
				task.wait(0.2)
				it.cooldowns[tostring(plr.UserId) .. ":" .. Defs.ID.HOOP] = nil
				it:_hoop(plr, hoop.slot, "take", nil)
				local tool = t.waitFor(function()
					local bp = plr:FindFirstChildOfClass("Backpack")
					return (bp and bp:FindFirstChild("BBH_Basketball")) or char:FindFirstChild("BBH_Basketball")
				end, 3, "TAKE A BALL gave no ball")
				if tool.Parent ~= char then hum:EquipTool(tool) end
				t.waitFor(function() return tool.Parent == char end, 3, "the ball never got into the hand")
				local slot = tool:GetAttribute("BSSlot")

				-- TOO FAR (the range made tiny for the test): the ball stays
				standAt(12)
				task.wait(0.2)
				S.MAX_RANGE = 5
				S.DEEP_RANGE = 5
				local held = Defs.hoopGreenAt()
				it.hoopShotAt[plr.Name] = nil
				it:_hoop(plr, hoop.slot, "charge", nil)
				it.hoopChargeAt[plr.Name] = os.clock() - held
				it:_hoop(plr, hoop.slot, "shoot", held)
				task.wait(0.2)
				t.eq(tool.Parent, char, "a refused shot took the ball")
				t.eq(plr:GetAttribute("BSHotbarAway"), nil, "a refused shot kept a slot")
				t.eq(it.hoopAway[plr.Name], nil, "a refused shot left an away record")
				S.MAX_RANGE = range
				S.DEEP_RANGE = deepRange

				-- a real shot, then the shooter "respawns" (the away record's body
				-- is not the body there now): nothing comes back, the slot is freed
				it.hoopShotAt[plr.Name] = nil
				it:_hoop(plr, hoop.slot, "charge", nil)
				it.hoopChargeAt[plr.Name] = os.clock() - held
				it:_hoop(plr, hoop.slot, "shoot", held)
				task.wait()
				t.eq(tool.Parent, nil, "the shot did not take the ball")
				local away = it.hoopAway[plr.Name]
				t.assert(away, "no away record")
				t.eq(plr:GetAttribute("BSHotbarAway"), slot, "slot kept")
				away.char = Instance.new("Model") -- as if this were a new body
				t.waitFor(function() return it.hoopAway[plr.Name] == nil end, 8, "the return never ran")
				task.wait(0.2)
				t.eq(char:FindFirstChild("BBH_Basketball"), nil, "a ball came back to a different body")
				local bp = plr:FindFirstChildOfClass("Backpack")
				t.eq(bp and bp:FindFirstChild("BBH_Basketball"), nil, "a ball came back into the Backpack")
				t.eq(plr:GetAttribute("BSHotbarAway"), nil, "the kept slot was never let go")
			end,
		},
		{
			name = "DEEP (2026-10-21): past MAX_RANGE the windows shrink to super duper small, and a green still swishes",
			run = function(t)
				local Defs = defs()
				local S = shot(t)
				local maxR, hard = S.MAX_RANGE, Defs.hoopHardRange()
				t.assert(hard > maxR, ("DEEP_RANGE (%s) is not past MAX_RANGE (%s)"):format(tostring(S.DEEP_RANGE), tostring(maxR)))
				t.eq(Defs.hoopDeepK(maxR), 0, "deepK at MAX_RANGE")
				t.eq(Defs.hoopDeepK(maxR - 10), 0, "deepK inside MAX_RANGE")
				t.near(Defs.hoopDeepK(hard), 1, 1e-9, "deepK at DEEP_RANGE")
				t.near(Defs.hoopDeepK(hard + 50), 1, 1e-9, "deepK past DEEP_RANGE")
				t.near(Defs.hoopGoodMult(20), S.GOOD_MULT, 1e-9, "GOOD_MULT unchanged inside MAX_RANGE")
				local deepHalf = Defs.hoopGreenHalf(hard)
				t.near(deepHalf, math.min(S.GREEN_HALF_DEEP, S.GREEN_HALF_FAR), 1e-9, "the green at DEEP_RANGE")
				t.near(Defs.hoopGoodMult(hard), math.min(S.GOOD_MULT_DEEP, S.GOOD_MULT), 1e-9, "the good band at DEEP_RANGE")
				t.assert(deepHalf < Defs.hoopGreenHalf(maxR), "the green did not shrink past MAX_RANGE")
				t.assert(deepHalf * 2 >= 1 / 90, ("the deep green (%.1f ms) is under one frame at 90 fps: not makeable"):format(deepHalf * 2000))
				t.log(("green: %d ms at MAX_RANGE, %d ms at DEEP_RANGE (%d studs)"):format(
					math.floor(Defs.hoopGreenHalf(maxR) * 2000 + 0.5), math.floor(deepHalf * 2000 + 0.5), hard))
				-- the green and the good band never widen, all the way out
				local lastH, lastG = math.huge, math.huge
				for d = maxR, hard + 10, 0.5 do
					local h = Defs.hoopGreenHalf(d)
					local g = h * Defs.hoopGoodMult(d)
					t.assert(h <= lastH + 1e-12 and g <= lastG + 1e-12, ("a window grew at %.1f studs"):format(d))
					lastH, lastG = h, g
				end
				-- still possible: a release inside the deep green swishes, whatever the roll
				local centre = Defs.hoopGreenAt()
				local mid = (maxR + hard) / 2
				for _, dist in ipairs({ mid, hard }) do
					local half = Defs.hoopGreenHalf(dist)
					for _, held in ipairs({ centre, centre + half * 0.9, centre - half * 0.9 }) do
						local outcome, _, grade = Defs.hoopOutcome(held, dist, 0.999)
						t.eq(grade, "PERFECT", ("grade at %.0f studs, held %+.4f"):format(dist, held - centre))
						t.eq(outcome, "SWISH", ("outcome at %.0f studs"):format(dist))
					end
					-- what was green at MAX_RANGE is only GOOD (or worse) out here
					local wasGreen = centre + Defs.hoopGreenHalf(maxR) * 0.95
					local _, _, g = Defs.hoopOutcome(wasGreen, dist, 0.5)
					t.assert(g ~= "PERFECT", ("a MAX_RANGE green is still PERFECT at %.0f studs"):format(dist))
				end
				-- a GOOD release rattles in less out deep (roll just under the chance at MAX_RANGE)
				local goodHeld = centre + Defs.hoopGreenHalf(maxR) * 1.2
				local rollMax = (S.GOOD_MAKE_FAR or 0.2) - 0.01
				local o1 = Defs.hoopOutcome(goodHeld, maxR, rollMax)
				t.eq(o1, "RIM_IN", "a GOOD at MAX_RANGE with that roll")
				local hHalf = Defs.hoopGreenHalf(hard)
				local o2, _, g2 = Defs.hoopOutcome(centre + hHalf * 1.2, hard, rollMax)
				t.eq(g2, "GOOD", "a GOOD at DEEP_RANGE")
				t.eq(o2, "RIM_OUT", "the same roll misses a deep GOOD")
			end,
		},
		{
			name = "DEEP (2026-10-21): the server takes a shot past MAX_RANGE (no TOO FAR) and the ball comes back",
			timeout = 40,
			run = function(t)
				local Defs = defs()
				local S = shot(t)
				local it = interact(t)
				t.startRun()
				local hoop = firstHoop(t, it)
				local plr, char, root, hum = t.needCharacter()
				local home = root.CFrame
				local range, deepRange, retMax = S.MAX_RANGE, S.DEEP_RANGE, S.RETURN_MAX_DIST
				local function dropBalls()
					for _, c in ipairs({ char, plr:FindFirstChildOfClass("Backpack") }) do
						if c then
							for _, x in ipairs(c:GetChildren()) do
								if x:IsA("Tool") and x.Name == "BBH_Basketball" then x:Destroy() end
							end
						end
					end
				end
				t.cleanup(function()
					S.MAX_RANGE, S.DEEP_RANGE, S.RETURN_MAX_DIST = range, deepRange, retMax
					dropBalls()
					it.hoopAway[plr.Name] = nil
					if it.inventory then it.inventory.unhold(plr, "BBH_Basketball") end
					if root.Parent then root.CFrame = home end
				end)
				local rim = hoop.rim.Position
				local out = hoop.outward or Vector3.new(0, 0, -1)
				local function standAt(dist: number)
					local spot = Vector3.new(rim.X, rim.Y, rim.Z) + out * dist
					local ground = workspace:Raycast(spot, Vector3.new(0, -30, 0), it:_hoopRayParams(hoop))
					local y = (if ground then ground.Position.Y else 0) + hum.HipHeight + root.Size.Y / 2
					root.AssemblyLinearVelocity = Vector3.zero
					root.CFrame = CFrame.lookAt(Vector3.new(spot.X, y, spot.Z), Vector3.new(rim.X, y, rim.Z))
				end
				dropBalls()
				standAt(4)
				task.wait(0.2)
				it.cooldowns[tostring(plr.UserId) .. ":" .. Defs.ID.HOOP] = nil
				it:_hoop(plr, hoop.slot, "take", nil)
				local tool = t.waitFor(function()
					local bp = plr:FindFirstChildOfClass("Backpack")
					return (bp and bp:FindFirstChild("BBH_Basketball")) or char:FindFirstChild("BBH_Basketball")
				end, 3, "TAKE A BALL gave no ball")
				if tool.Parent ~= char then hum:EquipTool(tool) end
				t.waitFor(function() return tool.Parent == char end, 3, "the ball never got into the hand")
				-- the room is small, so the ranges are made small: 12 studs is DEEP
				-- (past MAX_RANGE 6), and the return reach (RETURN_MAX_DIST 5) is
				-- shorter than the shot, as a real deep shot's is
				standAt(12)
				task.wait(0.2)
				S.MAX_RANGE, S.DEEP_RANGE, S.RETURN_MAX_DIST = 6, 30, 5
				t.assert(Defs.hoopDeepK(12) > 0, "12 studs is not deep with the test ranges")
				local held = Defs.hoopGreenAt()
				it.hoopShotAt[plr.Name] = nil
				it:_hoop(plr, hoop.slot, "charge", nil)
				it.hoopChargeAt[plr.Name] = os.clock() - held
				it:_hoop(plr, hoop.slot, "shoot", held)
				task.wait()
				local away = it.hoopAway[plr.Name]
				t.assert(away, "the deep shot was refused (no away record): TOO FAR is back")
				t.eq(tool.Parent, nil, "the ball left the hand")
				t.assert((tonumber(away.dist) or 0) > 6, "the away record carries the shot's distance: " .. tostring(away.dist))
				t.waitFor(function() return it.hoopAway[plr.Name] == nil end, 8, "the return never ran")
				t.waitFor(function()
					local bp = plr:FindFirstChildOfClass("Backpack")
					return char:FindFirstChild("BBH_Basketball") or (bp and bp:FindFirstChild("BBH_Basketball"))
				end, 3, "the deep shot's ball never came back (RETURN_MAX_DIST beat the shot's own distance)")
			end,
		},
		{
			name = "the distance names: layup, mid-range, three, deep, half-court",
			run = function(t)
				local Defs = defs()
				local want = { [4] = "LAYUP", [12] = "MID-RANGE", [21] = "THREE-POINTER", [30] = "DEEP THREE", [60] = "HALF-COURT" }
				for dist, label in pairs(want) do
					local _, row = Defs.hoopTier(dist)
					t.eq(row.label, label, ("tier at %d studs"):format(dist))
				end
				local i = Defs.hoopTier(1e6)
				t.eq(i, #t.Config.INTERACT.HOOP.TIERS, "anything further is the last tier")
			end,
		},
		{
			name = "a make from 21 studs while trading opens the luck window it should",
			timeout = 40,
			run = function(t)
				local it = interact(t)
				t.startRun()
				local fortune = fortuneOf(t)
				local hoop = firstHoop(t, it)
				t.assert(it._luckHandler ~= nil, "Main never wired setLuckHandler — a make cannot reach Fortune")
				t.waitFor(function() return it:_tradingLive() end, 5, "Interactables never saw TRADING")
				guard(t, it, fortune, hoop)
				local streakBefore = hoop.streak

				local dist, luck, noLuck = make(it, hoop, 21)
				t.near(dist, 21, 0.05, "measured distance (horizontal: the rim's height must not count)")
				local want = expected(t, 21)
				t.log(("21 studs -> %ss of luck (expected %s), luck left %.2f"):format(tostring(luck), want, fortune:luckLeft()))
				t.eq(noLuck, nil, "why-not")
				t.eq(luck, want, "seconds granted")
				t.assert(fortune:isLucky(), "Fortune is not lucky after the make")
				t.assert(fortune:luckLeft() <= want + 0.01 and fortune:luckLeft() >= want - 1,
					("luck left %.2f, wanted ~%d"):format(fortune:luckLeft(), want))
				t.eq(hoop.streak, streakBefore + 1, "the streak board still counts the make")
				t.eq(hoop.who, SHOOTER, "streak owner")
				if hoop.board then
					t.eq(hoop.board:GetAttribute("BSStreak"), hoop.streak, "board BSStreak")
				end
			end,
		},
		{
			name = "a layup scores but grants no luck",
			timeout = 40,
			run = function(t)
				local it = interact(t)
				t.startRun()
				local fortune = fortuneOf(t)
				local hoop = firstHoop(t, it)
				t.waitFor(function() return it:_tradingLive() end, 5, "Interactables never saw TRADING")
				guard(t, it, fortune, hoop)
				local streakBefore = hoop.streak

				local dist, luck, noLuck = make(it, hoop, 5)
				t.near(dist, 5, 0.05, "measured distance")
				t.eq(luck, 0, "seconds granted for a layup")
				t.eq(noLuck, "layup", "why-not")
				t.eq(fortune:luckLeft(), 0, "Fortune's luck left after a layup")
				t.eq(hoop.streak, streakBefore + 1, "a layup still counts on the streak board")
			end,
		},
		{
			name = "the same shot spammed decays to nothing and never stretches the window",
			timeout = 40,
			run = function(t)
				local it = interact(t)
				t.startRun()
				local fortune = fortuneOf(t)
				local hoop = firstHoop(t, it)
				t.waitFor(function() return it:_tradingLive() end, 5, "Interactables never saw TRADING")
				guard(t, it, fortune, hoop)
				local H = t.Config.INTERACT.HOOP

				local first = nil
				local gotCooldown = false
				for n = 0, 12 do
					local _, luck, noLuck = make(it, hoop, 21)
					local raw = math.min(H.LUCK_BASE + H.LUCK_PER_STUD * (21 - H.LUCK_MIN_DIST), H.LUCK_MAX) * H.LUCK_DECAY ^ n
					local want = math.floor(raw + 0.5)
					t.log(("make %d: %ss (%s)"):format(n + 1, tostring(luck), tostring(noLuck)))
					if want < H.LUCK_MIN_GRANT then
						t.eq(luck, 0, ("make %d should be refused"):format(n + 1))
						t.eq(noLuck, "cooldown", "why-not once decayed")
						gotCooldown = true
						break
					end
					t.eq(luck, want, ("make %d seconds"):format(n + 1))
					if n > 0 then t.assert(luck < first, ("make %d (%ds) did not decay below the first (%ds)"):format(n + 1, luck, first)) end
					first = first or luck
					t.assert(fortune:luckLeft() <= first + 0.01,
						("luck left %.2f grew past the first grant %d"):format(fortune:luckLeft(), first))
				end
				t.assert(gotCooldown, "thirteen identical makes never hit the cooldown")
				-- one more after the cooldown is still nothing (refusals do not dig deeper, and do not reset)
				local _, again, why = make(it, hoop, 21)
				t.eq(again, 0, "a make after the cooldown")
				t.eq(why, "cooldown", "why-not after the cooldown")
			end,
		},
		{
			name = "after the bell a make grants nothing",
			timeout = 40,
			run = function(t)
				local it = interact(t)
				t.startRun()
				local fortune = fortuneOf(t)
				local hoop = firstHoop(t, it)
				guard(t, it, fortune, hoop)
				t.bell()
				t.waitFor(function() return not it:_tradingLive() end, 5, "Interactables still thinks it is TRADING after the bell")
				local _, luck, noLuck = make(it, hoop, 30)
				t.eq(luck, 0, "seconds granted after the bell")
				t.eq(noLuck, "offclock", "why-not after the bell")
				t.eq(fortune:luckLeft(), 0, "Fortune's luck left after the bell")
			end,
		},
	},
}
