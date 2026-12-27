--!nonstrict
--[[
	PaperTossChecks — PAPER TOSS (2026-10-22): the pure checks of
	shared/PaperToss, run by lune (tools/papertoss_check.luau) and by the
	Studio suite (Dev/Tests/PaperToss.luau) alike. Each takes (t, P, G):
	t the runner's asserts (assert / eq / near / log), P the PaperToss module,
	G GolfCourse (for the placement check; nil skips it).
]]

local Checks = {}

local function v(x, y, z)
	return { x, y, z }
end

local function flat(a, b)
	local dx, dz = a[1] - b[1], a[3] - b[3]
	return math.sqrt(dx * dx + dz * dz)
end

Checks.list = {
	{
		name = "the fan: FAN 0..3 from the rolls; along is behind you, cross is to your right",
		run = function(t, P)
			local seen = {}
			for k = 0, 99 do
				local w = P.windOf(k / 100, 0.5)
				t.assert(w.level >= 0 and w.level <= P.KK("WIND", "LEVELS"), "level out of range: " .. tostring(w.level))
				seen[w.level] = true
			end
			for lv = 0, P.KK("WIND", "LEVELS") do t.assert(seen[lv], "no roll gives FAN " .. lv) end
			-- throwing toward +z (yaw 0); a fan blowing toward +z is behind you
			local a, c = P.windParts({ level = 2, yaw = 0 }, 0)
			t.near(a, 2, 1e-9, "a tailwind's along")
			t.near(c, 0, 1e-9, "a tailwind's cross")
			a, c = P.windParts({ level = 2, yaw = math.pi }, 0)
			t.near(a, -2, 1e-9, "a headwind's along")
			-- facing +z, your right is -x: a fan blowing toward -x blows to your right
			a, c = P.windParts({ level = 3, yaw = -math.pi / 2 }, 0)
			t.near(c, 3, 1e-9, "a fan blowing to your right")
			t.near(a, 0, 1e-9, "a pure crosswind has no along")
			t.eq(P.windText(0), "OFF", "FAN OFF")
			t.eq(P.windText(2), "2", "FAN 2")
		end,
	},
	{
		name = "the green: a headwind moves it later, a tailwind earlier, a crosswind narrows it",
		run = function(t, P)
			local calm = P.calmAt()
			t.near(P.greenAt(0), calm, 1e-9, "no wind, the calm green")
			t.assert(P.greenAt(-2) > calm, "a headwind does not move the green later")
			t.assert(P.greenAt(2) < calm, "a tailwind does not move the green earlier")
			local mt = P.meter()
			for _, a in ipairs({ -10, -3, 0, 3, 10 }) do
				local g = P.greenAt(a)
				t.assert(g >= 0.3 * mt - 1e-9 and g <= 0.88 * mt + 1e-9, ("the green leaves the meter at along %d: %.3f"):format(a, g))
			end
			local last = math.huge
			for d = 0, 45, 0.5 do
				local h = P.greenHalf(d, 0)
				t.assert(h <= last + 1e-12, ("the window grew at %.1f studs"):format(d))
				last = h
			end
			t.assert(P.greenHalf(15, 2) < P.greenHalf(15, 0), "a crosswind does not narrow the green")
			t.assert(P.greenHalf(15, -2) == P.greenHalf(15, 2), "left and right narrow it differently")
			t.assert(P.greenHalf(40, 3) >= P.K("HALF_MIN") - 1e-12, "the green went under HALF_MIN")
		end,
	},
	{
		name = "the roll: the green is always NOTHING BUT BIN, whatever the fan and the dice",
		run = function(t, P)
			local n = 0
			for _, d in ipairs({ 3, 6, 12, 18, 25, 36, 40 }) do
				for _, w in ipairs({ { 0, 0 }, { 3, 0 }, { -3, 0 }, { 0, 3 }, { 0, -3 }, { 2.1, -2.1 } }) do
					local along, cross = w[1], w[2]
					local centre, half = P.greenAt(along), P.greenHalf(d, cross)
					for _, held in ipairs({ centre, centre - half * 0.95, centre + half * 0.95 }) do
						for _, r in ipairs({ 0, 0.5, 0.9999, 0 / 0 }) do
							local o, _, g = P.outcome(held, d, along, cross, r, r)
							t.eq(g, "PERFECT", ("grade at %d studs, wind %s/%s"):format(d, along, cross))
							t.eq(o, "SWISH", ("outcome at %d studs, wind %s/%s, roll %s"):format(d, along, cross, tostring(r)))
							n += 1
						end
					end
				end
			end
			t.log(("%d green releases, all in"):format(n))
		end,
	},
	{
		name = "the roll: GOOD rattles in or out; well early is SHORT, well late LONG; held to the end is LONG",
		run = function(t, P)
			local d = 15
			local centre, half = P.greenAt(0), P.greenHalf(d, 0)
			local good = centre + half * 1.4
			t.eq((P.outcome(good, d, 0, 0, 0, 0.99)), "RIM_IN", "GOOD, a lucky roll")
			t.eq((P.outcome(good, d, 0, 0, 0.9999, 0.99)), "RIM_OUT", "GOOD, an unlucky roll")
			local o, s = P.outcome(good, d, 0, 0, 0.9999, 0.99)
			t.eq(s, "back", "a late GOOD hits the back of the rim")
			local early = centre - P.K("AIR_ERR") - 0.02
			local late = centre + P.K("AIR_ERR") + 0.02
			t.eq((P.outcome(early, d, 0, 0, 0.5, 0.5)), "SHORT", "well early, no wind")
			t.eq((P.outcome(late, d, 0, 0, 0.5, 0.5)), "LONG", "well late, no wind")
			local mt, over = P.meter()
			t.eq((P.outcome(mt + over, d, 0, 0, 0.5, 0.5)), "LONG", "held to the end")
			t.eq((P.outcome(0 / 0, d, 0, 0, 0.5, 0.5)), "SHORT", "a NaN hold")
			t.eq((P.outcome("x", d, 0, 0, 0.5, 0.5)), "SHORT", "a string hold")
			-- near the band but outside it: the rim (a rare rattle in)
			local nearMiss = centre + half * P.goodMult() + 0.01
			if nearMiss - centre <= P.K("AIR_ERR") then
				t.eq((P.outcome(nearMiss, d, 0, 0, 0.5, 0.99)), "RIM_OUT", "just outside GOOD, a rim")
				t.eq((P.outcome(nearMiss, d, 0, 0, 0.0, 0.99)), "RIM_IN", "just outside GOOD, the lucky rattle")
			end
			o = P.outcome(centre, d, 0, 0, 0.5, 0.5)
			t.eq(o, "SWISH", "the calm green")
		end,
	},
	{
		name = "the roll: only a crosswind blows a memo away, only on a bad release, downwind",
		run = function(t, P)
			local d = 15
			local early = P.greenAt(0) - 0.3
			for _, r2 in ipairs({ 0, 0.3, 0.6, 0.99 }) do
				t.assert((P.outcome(early, d, 3, 0, 0.5, r2)) ~= "BLOWN", "a tailwind blew it away")
				t.assert((P.outcome(early, d, -3, 0, 0.5, r2)) ~= "BLOWN", "a headwind blew it away")
				t.assert((P.outcome(early, d, 0, 1.0, 0.5, r2)) ~= "BLOWN", "a crosswind under BLOWN_MIN blew it away")
			end
			local o, side = P.outcome(early, d, 0, 3, 0.5, 0)
			t.eq(o, "BLOWN", "FAN 3 across, a bad release, a low roll")
			t.eq(side, "right", "it lands downwind (right)")
			o, side = P.outcome(early, d, 0, -3, 0.5, 0)
			t.eq(side, "left", "it lands downwind (left)")
			t.assert((P.outcome(early, d, 0, 3, 0.5, 0.99)) ~= "BLOWN", "a high roll still blown away")
			-- a GOOD or PERFECT release is never blown away
			local centre, half = P.greenAt(0), P.greenHalf(d, 3)
			for _, held in ipairs({ centre, centre + half * 1.5 }) do
				t.assert((P.outcome(held, d, 0, 3, 0.5, 0)) ~= "BLOWN", "a good release blown away")
			end
		end,
	},
	{
		name = "the hold: the client's clock only within HOLD_SLACK",
		run = function(t, P)
			local slack = P.K("HOLD_SLACK")
			t.near(P.hold(0.63, 0.66), 0.63, 1e-9, "a claim that agrees")
			t.near(P.hold(0.63, 0.2), 0.2, 1e-9, "a forged PERFECT on a short hold")
			t.near(P.hold(0.63, 0.63 + slack + 0.05), 0.63 + slack + 0.05, 1e-9, "a claim outside the slack")
			t.near(P.hold(0 / 0, 0.5), 0.5, 1e-9, "a NaN claim")
			t.near(P.hold("0.63", 0.5), 0.5, 1e-9, "a string claim")
			t.near(P.hold(math.huge, 0.5), 0.5, 1e-9, "an infinite claim")
		end,
	},
	{
		name = "the target: in range, seen, the one you look at, else the nearest",
		run = function(t, P)
			local bins = { v(10, 1.7, 0), v(0, 1.7, 20), v(-60, 1.7, 0) }
			local i, d, why = P.pick(v(0, 0, 0), bins)
			t.eq(i, 1, "the nearest")
			t.near(d, 10, 1e-9, "its distance")
			i = P.pick(v(0, 0, 0), bins, nil, nil, 0) -- looking down +z
			t.eq(i, 2, "the one you look at")
			i = P.pick(v(0, 0, 0), bins, nil, 2)
			t.eq(i, 2, "the client's pick, in range")
			i = P.pick(v(0, 0, 0), bins, nil, 3)
			t.eq(i, 1, "the client's pick out of range falls back")
			i, d, why = P.pick(v(0, 0, 0), bins, function(k) return k ~= 1 end)
			t.eq(i, 2, "a bin you cannot see is skipped")
			i, d, why = P.pick(v(0, 0, 0), bins, function() return false end)
			t.eq(i, nil, "nothing seen")
			t.eq(why, "sight", "why: sight")
			i, d, why = P.pick(v(200, 0, 0), bins)
			t.eq(why, "far", "why: far")
			i, d, why = P.pick(v(10, 0, 0.5), { bins[1] })
			t.eq(why, "near", "why: standing on it")
			i = P.pick(v(10, 0, 0.5), bins)
			t.eq(i, 2, "standing on one, the other is the target")
		end,
	},
	{
		name = "the flight: makes end in the bin, misses on the floor outside it; under the ceiling; the same seed, the same path",
		run = function(t, P)
			local rimR, depth, ballR = P.BIN_R, P.BIN_DEPTH, P.K("BALL_R")
			local n = 0
			for _, rimY in ipairs({ 1.7, 5.9 }) do
				for _, d in ipairs({ 4, 10, 18, 30, 40 }) do
					for _, cross in ipairs({ 0, 2.5, -2.5 }) do
						local from = v(0, 4.6, 0)
						local rim = v(d * 0.6, rimY, d * 0.8)
						local stand = if rimY > 3 then 1.1 else 0
						for _, oc in ipairs({ { "SWISH", "" }, { "RIM_IN", "front" }, { "RIM_IN", "back" }, { "RIM_OUT", "front" },
							{ "RIM_OUT", "back" }, { "SHORT", "short" }, { "LONG", "long" }, { "BLOWN", "left" }, { "BLOWN", "right" } }) do
							for seed = 1, 6 do
								local opts = { ceilingY = 12, floorY = 0, cross = cross, stand = stand }
								local a = P.arc(from, rim, oc[1], oc[2], seed * 7919, opts)
								local label = ("%s/%s %d studs, rim %.1f, cross %.1f, seed %d"):format(oc[1], oc[2], d, rimY, cross, seed)
								local p0 = a.at(0)
								t.assert(flat(p0, from) < 1e-6 and math.abs(p0[2] - from[2]) < 1e-6, label .. ": does not start in the hand")
								t.assert(a.apex <= 12 - P.K("CEILING_CLEAR") + 1e-6, label .. ": apex over the ceiling")
								-- sampled at 60 Hz: under the ceiling, never through the floor, no jumps
								local last = p0
								for k = 1, math.ceil(a.total * 60) do
									local q = a.at(k / 60)
									t.assert(q[2] <= 12 - P.K("CEILING_CLEAR") + 0.2, label .. ": through the ceiling")
									t.assert(q[2] >= -1e-6, label .. ": through the floor")
									local step = math.sqrt((q[1] - last[1]) ^ 2 + (q[2] - last[2]) ^ 2 + (q[3] - last[3]) ^ 2)
									t.assert(step < 1.6, ("%s: a %.2f stud jump at %.2f s"):format(label, step, k / 60))
									last = q
								end
								local r = a.rest
								if oc[1] == "SWISH" or oc[1] == "RIM_IN" then
									t.assert(a.inBin, label .. ": a make is not in the bin")
									t.assert(flat(r, rim) <= rimR - ballR + 1e-6, label .. ": a make rests outside the rim")
									t.assert(r[2] < rimY, label .. ": a make rests above the rim")
									t.assert(a.through ~= nil, label .. ": no through time")
									-- it comes down into the bin from above the rim
									local pre = a.at(a.flight - 0.05)
									t.assert(pre[2] > rimY - 0.05, label .. ": comes in under the rim")
									if oc[1] == "SWISH" then
										t.assert(flat(a.at(a.flight), rim) <= rimR - ballR, label .. ": a swish is not over the middle")
									end
								else
									t.assert(not a.inBin, label .. ": a miss in the bin")
									t.assert(flat(r, rim) >= rimR + ballR - 1e-6, ("%s: a miss rests %.2f from the rim's middle"):format(label, flat(r, rim)))
									t.assert(r[2] < 0.5, label .. ": a miss rests off the floor")
									if stand > 0 then
										-- not inside the cabinet under a raised bin (the cabinet is +-stand round the rim)
										local inside = math.abs(r[1] - rim[1]) < stand and math.abs(r[3] - rim[3]) < stand
										t.assert(not inside, label .. ": rests inside the cabinet")
									end
								end
								local b = P.arc(from, rim, oc[1], oc[2], seed * 7919, opts)
								for k = 0, 10 do
									local x, y = a.at(k * a.total / 10), b.at(k * a.total / 10)
									t.assert(x[1] == y[1] and x[2] == y[2] and x[3] == y[3], label .. ": the same seed flew differently")
								end
								n += 1
							end
						end
					end
				end
			end
			t.log(("%d flights sampled at 60 Hz"):format(n))
		end,
	},
	{
		name = "the flight: the crosswind bows it upwind (you aimed off it); a BLOWN memo lands downwind",
		run = function(t, P)
			local from, rim = v(0, 4.6, 0), v(0, 1.7, 20)
			-- throwing toward +z, your right is -x; cross + = the fan blows to your right
			local a = P.arc(from, rim, "SWISH", "", 11, { cross = 3, ceilingY = 12 })
			local mid = a.at(a.flight / 2)
			t.assert(mid[1] > 0.2, ("a wind to your right does not bow it left (mid x %.2f)"):format(mid[1]))
			local b = P.arc(from, rim, "BLOWN", "right", 11, { cross = 3, ceilingY = 12 })
			t.assert(b.rest[1] < -2, ("a memo blown right lands at x %.2f"):format(b.rest[1]))
			local c = P.arc(from, rim, "BLOWN", "left", 11, { cross = -3, ceilingY = 12 })
			t.assert(c.rest[1] > 2, ("a memo blown left lands at x %.2f"):format(c.rest[1]))
		end,
	},
	{
		name = "luck: tiny; a swish asks for the bin's, a rattle half, every 5th in a row a little more",
		run = function(t, P)
			t.eq(P.luckBase(4, "SWISH", 1), 4, "a swish at the cabinet")
			t.eq(P.luckBase(4, "RIM_IN", 1), 2, "a rattle at the cabinet")
			t.eq(P.luckBase(0, "SWISH", 1), 0, "the printer bin pays nothing")
			t.eq(P.luckBase(4, "RIM_OUT", 5), 0, "a miss pays nothing")
			local at = P.KK("LUCK", "STREAK_AT")
			t.eq(P.luckBase(0, "SWISH", at), P.KK("LUCK", "STREAK"), "the streak's bonus")
			t.eq(P.luckBase(0, "SWISH", at + 1), 0, "not every make after it")
			for _, b in ipairs(P.BINS) do
				t.assert((b.luck or 0) <= 6, b.id .. " asks for more than a nudge")
			end
		end,
	},
	{
		name = "the placement: on the floor, clear of every keep-out and every golf hole",
		run = function(t, P, G)
			if not G then
				t.log("no GolfCourse: skipped")
				return
			end
			local holes = {}
			for i = 1, #G.HOLES do
				local x0, x1, z0, z1 = G.rectOf(i)
				table.insert(holes, { "golf hole " .. i, x0, x1, z0, z1 })
			end
			local probs = P.placementProblems(G.KEEP_OUT, holes, G.FLOOR)
			t.assert(#probs == 0, table.concat(probs, "; "))
			-- and outside the fire drill's gathering round the lift
			local E = G.EVAC
			for _, f in ipairs(P.footprints()) do
				local cx, cz = (f[2] + f[3]) / 2, (f[4] + f[5]) / 2
				t.assert(math.sqrt((cx - E[1]) ^ 2 + (cz - E[2]) ^ 2) > E[3] + 2, f[1] .. " is in the fire drill's ring")
			end
			-- every bin is in range of THE MEMO DESK, at different distances
			local D = P.DESK
			local ds = {}
			for _, b in ipairs(P.BINS) do
				local d = math.sqrt((b.x - D.x) ^ 2 + (b.z - D.z) ^ 2)
				t.assert(d <= P.K("MAX_RANGE") - 1, ("%s is %.1f studs from the desk (range %d)"):format(b.id, d, P.K("MAX_RANGE")))
				table.insert(ds, ("%s %.1f"):format(b.id, d))
			end
			t.log("from the desk: " .. table.concat(ds, ", "))
		end,
	},
}

return Checks
