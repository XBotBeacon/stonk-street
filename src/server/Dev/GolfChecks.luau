--!nonstrict
--[[
	GolfChecks — MINI GOLF (2026-10-16). The PURE claims about
	shared/GolfCourse (design §7, tests 1-15), written once and run twice:

	  * under lune:   lune run tools/golf_sim_check.luau     (full counts)
	  * in Studio:    Dev/Tests/Golf (the same checks, smaller counts so a
	                  suite run stays inside its timeout)

	Not a suite itself (it lives beside Tests, not in it). Each check is
	{ name, run = function(G, t, scale) }, where G is GolfCourse, t has
	eq / near / assert / log (the TestRunner's, or the lune shim), and
	scale (0..1] shrinks the random sweeps.
]]

local Checks = {}

local function count(n: number, scale: number): number
	return math.max(10, math.floor(n * scale + 0.5))
end

-- a random point on hole i's felt, at least r + 0.02 from every wall and
-- off the no-rest zones (where a stroke can really start)
local function randomSpot(G, i: number, R): { number }
	local h = G.HOLES[i]
	local r = G.K(nil, "BALL_R")
	for _ = 1, 400 do
		local u = h.lane[1] + R() * (h.lane[2] - h.lane[1])
		local v = h.lane[3] + R() * (h.lane[4] - h.lane[3])
		if G.inside(i, u, v) and G.wallDist(i, u, v) >= r + 0.02 then
			local _, _, why = G.noRest(i, u, v)
			if not why then return { u, v } end
		end
	end
	return { h.tee[1], h.tee[2] }
end

local function kinds(res): { [string]: number }
	local out = {}
	for _, e in ipairs(res.ev) do out[e.kind] = (out[e.kind] or 0) + 1 end
	return out
end

local function firstEv(res, kind: string)
	for _, e in ipairs(res.ev) do
		if e.kind == kind then return e end
	end
	return nil
end

local function same(a, b): boolean
	if #a.pts ~= #b.pts or #a.ev ~= #b.ev then return false end
	for k = 1, #a.pts do
		if a.pts[k] ~= b.pts[k] then return false end
	end
	for k = 1, #a.ev do
		local x, y = a.ev[k], b.ev[k]
		if x.t ~= y.t or x.kind ~= y.kind or x.u ~= y.u or x.v ~= y.v then return false end
	end
	return a.rest[1] == b.rest[1] and a.rest[2] == b.rest[2] and a.outcome == b.outcome and a.t == b.t
end

local BASE_T = 1760000000 -- a server time like the real one (precision matters)

Checks.list = {
	{
		name = "1 determinism: the same stroke gives the same pts / ev / rest, bit for bit",
		run = function(G, t, scale)
			local R = G.rng(11)
			local n = count(500, scale)
			for k = 1, n do
				local i = 1 + math.floor(R() * 5)
				local spot = randomSpot(G, i, R)
				local yaw, p, T0, seed = R() * 2 * math.pi, R(), BASE_T + R() * 60, math.floor(R() * 1e6)
				local a = G.simulate(i, spot, yaw, G.speed(p), T0, seed)
				local b = G.simulate(i, spot, yaw, G.speed(p), T0, seed)
				t.assert(same(a, b), ("stroke %d (hole %d) differed between two runs"):format(k, i))
			end
		end,
	},
	{
		name = "2 no leaks: random strokes never leave the felt, never end in a wall, always end by MAX_T",
		run = function(G, t, scale)
			local R = G.rng(23)
			local n = count(10000, scale)
			local r = G.K(nil, "BALL_R")
			local maxT = G.K("PHYS", "MAX_T")
			local worst = 0
			for k = 1, n do
				local i = 1 + math.floor(R() * 5)
				local spot = randomSpot(G, i, R)
				local yaw, p, T0 = R() * 2 * math.pi, R(), BASE_T + R() * 60
				local res = G.simulate(i, spot, yaw, G.speed(p), T0, k)
				local lane = G.HOLES[i].lane
				for s = 1, #res.pts, 3 do
					local u, v, h = res.pts[s], res.pts[s + 1], res.pts[s + 2]
					if h > 0.3 then
						-- over the deck (the loop, the flight): inside the lane's box
						t.assert(u >= lane[1] - 0.01 and u <= lane[2] + 0.01 and v >= lane[3] - 0.01 and v <= lane[4] + 0.01,
							("hole %d stroke %d: sample (%.2f, %.2f, h %.2f) left the lane"):format(i, k, u, v, h))
					else
						t.assert(G.inside(i, u, v) or G.wallDist(i, u, v) < 0.02,
							("hole %d stroke %d: sample (%.2f, %.2f) left the felt"):format(i, k, u, v))
					end
				end
				local ru, rv = res.rest[1], res.rest[2]
				t.assert(G.inside(i, ru, rv), ("hole %d stroke %d: rest (%.2f, %.2f) off the felt"):format(i, k, ru, rv))
				t.assert(G.wallDist(i, ru, rv) >= r - 0.011,
					("hole %d stroke %d: rest (%.2f, %.2f) in a wall (%.3f)"):format(i, k, ru, rv, G.wallDist(i, ru, rv)))
				t.assert(res.t <= maxT + 0.3, ("hole %d stroke %d: ran %.2f s"):format(i, k, res.t))
				local _, _, why = G.noRest(i, ru, rv)
				t.assert(why == nil or res.outcome == "IN", ("hole %d stroke %d: rest in the %s zone"):format(i, k, tostring(why)))
				worst = math.max(worst, #res.pts / 3)
			end
			t.log(("%d strokes, the longest %d samples"):format(n, worst))
		end,
	},
	{
		name = "3 every hole can be aced; 2, 4, 5 only at some T0 phases; 1 clears the pit; 3 rides the loop",
		run = function(G, t, scale)
			local periods = { [2] = G.obst("WINDMILL", "PERIOD"), [4] = G.obst("LIFT", "PERIOD"), [5] = G.obst("CHAIR", "PERIOD") }
			for i = 1, 5 do
				local h = G.HOLES[i]
				local per = periods[i] or 6
				local found = nil
				for _, spot in ipairs(G.teeSpots(i)) do
					local base = G.yawOf(h.cup[1] - spot[1], h.cup[2] - spot[2])
					for da = 0, 14 do
						for _, sgn in ipairs({ 1, -1 }) do
							local yaw = base + math.rad(da * sgn)
							for p = 0.3, 1.0001, 0.05 do
								for ph = 0, 11 do
									local T0 = BASE_T + per * ph / 12
									local res = G.simulate(i, spot, yaw, G.speed(p), T0, 5)
									if res.outcome == "IN" then
										found = { spot = spot, yaw = yaw, p = p, T0 = T0, res = res }
										break
									end
								end
								if found then break end
							end
							if found then break end
						end
						if found then break end
					end
					if found then break end
				end
				t.assert(found ~= nil, ("hole %d: no hole in one found"):format(i))
				if not found then continue end
				local ks = kinds(found.res)
				t.log(("hole %d: an ace at %.0f%%, %.0f deg off the cup line"):format(i, found.p * 100,
					math.deg(found.yaw - G.yawOf(G.HOLES[i].cup[1] - found.spot[1], G.HOLES[i].cup[2] - found.spot[2]))))
				if i == 1 then
					t.assert(ks.ramp and ks.land and not ks.pit, "hole 1's ace did not clear the pit")
				elseif i == 3 then
					t.assert(ks.loop ~= nil, "hole 3's ace did not ride the loop")
				else
					-- the same aim and power at another phase: not always in
					local misses = 0
					for ph = 0, 23 do
						local res = G.simulate(i, found.spot, found.yaw, G.speed(found.p), BASE_T + per * ph / 24, 5)
						if res.outcome ~= "IN" then misses += 1 end
					end
					t.assert(misses > 0, ("hole %d: the ace's stroke goes in at every phase (timing does not matter)"):format(i))
				end
			end
		end,
	},
	{
		name = "4 windmill: shut 47% of a turn, a ball at the plane while shut comes back, open goes through",
		run = function(G, t)
			local per = G.obst("WINDMILL", "PERIOD")
			local shut, n = 0, 6000
			for k = 0, n - 1 do
				if G.windmillShut(BASE_T + per * k / n) then shut += 1 end
			end
			t.near(shut / n, 0.47, 0.01, "the shut fraction")
			local quarter = per / G.obst("WINDMILL", "BLADES")
			for k = 0, 3 do
				-- a blade straight down at BASE_T + k*quarter (BASE_T is a multiple of the period)
				local down = BASE_T - (BASE_T % per) + k * quarter + per
				local s = 4
				local reach = 0.3 / s
				local res = G.simulate(2, { 9.0, 9.9 }, math.pi / 2, s, down - reach, 1)
				t.assert(kinds(res).blade ~= nil, ("blade %d down: no blade event"):format(k))
				t.assert(res.rest[2] < 10.2, ("blade %d down: the ball got through (rest v %.2f)"):format(k, res.rest[2]))
				local open = G.simulate(2, { 9.0, 9.9 }, math.pi / 2, s, down + quarter / 2 - reach, 1)
				t.assert(kinds(open).blade == nil, ("blade %d clear: blocked anyway"):format(k))
				t.assert(open.rest[2] > 10.2, ("blade %d clear: did not go through (rest v %.2f)"):format(k, open.rest[2]))
			end
		end,
	},
	{
		name = "5 lift doors: the gap follows the cycle; a pass needs MIN_GAP and the offset rule",
		run = function(G, t)
			local per = G.obst("LIFT", "PERIOD")
			local shut, move, gap = G.obst("LIFT", "SHUT"), G.obst("LIFT", "MOVE"), G.obst("LIFT", "GAP")
			local T = BASE_T - (BASE_T % per) + per
			t.eq(G.doorGap(T + 0.1), 0, "shut at the start of the cycle")
			t.near(G.doorGap(T + shut + move / 2), gap / 2, 1e-6, "half open halfway through opening")
			t.eq(G.doorGap(T + shut + move + 0.5), gap, "open")
			t.near(G.doorGap(T + per - move / 2), gap / 2, 1e-6, "half shut halfway through closing")
			t.eq(G.doorPass(T + 0.1, 2.25), false, "shut: no pass")
			t.eq(G.doorPass(T + shut + move + 0.5, 2.25), true, "open, in the middle: pass")
			t.eq(G.doorPass(T + shut + move + 0.5, 2.25 + gap / 2 - 0.15), false, "open, too near a leaf: no pass")
			-- just under MIN_GAP: no pass even dead centre
			local lo = T + shut
			for k = 0, 200 do
				local tt = lo + move * k / 200
				local g = G.doorGap(tt)
				if g < G.obst("LIFT", "MIN_GAP") then
					t.eq(G.doorPass(tt, 2.25), false, ("gap %.2f under MIN_GAP passed"):format(g))
				end
			end
			-- the sim: through while open, a door hit while shut
			local s = 4
			local res = G.simulate(4, { 3.4, 2.25 }, 0, s, T + shut + move + 0.3, 1)
			t.assert(res.rest[1] > 4.2 and kinds(res).door == nil, ("open: did not pass (rest u %.2f)"):format(res.rest[1]))
			local res2 = G.simulate(4, { 3.4, 2.25 }, 0, s, T + 0.1, 1)
			t.assert(kinds(res2).door ~= nil and res2.rest[1] < 4.2, ("shut: passed (rest u %.2f)"):format(res2.rest[1]))
		end,
	},
	{
		name = "6 chair: a hit bounces off it and takes its push; nothing rests in its band",
		run = function(G, t, scale)
			local per = G.obst("CHAIR", "PERIOD")
			local T = BASE_T - (BASE_T % per) + per -- the chair at mid-rail, moving +v at full speed
			local cv, cvv = G.chairAt(T)
			t.near(cv, 2.25, 1e-6, "the chair's middle")
			t.assert(cvv > 1, "the chair moves +v at phase 0")
			-- a slow ball at the chair from the west, the chair crossing +v, then -v
			local res = G.simulate(5, { 10.7, 2.25 }, 0, 3.5, T - 0.08, 1)
			t.assert(kinds(res).chair ~= nil, "no chair contact")
			t.assert(res.rest[1] < 11.05, ("the ball did not bounce back west (rest u %.2f)"):format(res.rest[1]))
			local back = G.simulate(5, { 10.7, 2.25 }, 0, 3.5, T + per / 2 - 0.08, 1)
			t.assert(kinds(back).chair ~= nil, "no chair contact (the chair going -v)")
			t.assert(res.rest[2] > back.rest[2] + 0.1,
				("the chair's push did not carry the ball its way (+v run rests at v %.2f, -v run at %.2f)"):format(res.rest[2], back.rest[2]))
			local R = G.rng(61)
			for k = 1, count(800, scale) do
				local spot = randomSpot(G, 5, R)
				local r2 = G.simulate(5, spot, R() * 2 * math.pi, G.speed(R()), BASE_T + R() * 20, k)
				if r2.outcome ~= "IN" then
					t.assert(r2.rest[1] <= 11.05 or r2.rest[1] >= 12.95, ("rest in the chair's band at u %.2f"):format(r2.rest[1]))
				end
			end
		end,
	},
	{
		name = "7 loop: just under LOOP_V comes back, just over goes round, the exit speed is sqrt(s^2 - COST)",
		run = function(G, t)
			local LV, COST = G.K("PHYS", "LOOP_V"), G.K("PHYS", "LOOP_COST")
			local F, DT = G.K("PHYS", "FRICTION"), G.K("PHYS", "DT")
			-- a start 0.05 north of the channel mouth: the speed at the mouth is s - F * 0.05 / s, about
			local function at(sMouth: number): number
				return math.sqrt(sMouth * sMouth + 2 * F * 0.05)
			end
			local under = G.simulate(3, { 3.25, 12.95 }, -math.pi / 2, at(LV - 0.15), BASE_T, 1)
			t.assert(kinds(under).loopfail ~= nil and kinds(under).loop == nil, "just under LOOP_V did not come back")
			t.assert(under.rest[2] > 12.9, ("the failed ball did not leave north (rest v %.2f)"):format(under.rest[2]))
			local s = LV + 0.15
			local over = G.simulate(3, { 3.25, 12.95 }, -math.pi / 2, at(s), BASE_T, 1)
			t.assert(kinds(over).loop ~= nil and kinds(over).loopfail == nil, "just over LOOP_V did not go round")
			-- the exit speed: the first two samples past the loop's end
			local e = firstEv(over, "loop")
			local hz = G.K("PHYS", "SAMPLE_HZ")
			local L = G.HOLES[3].loop
			local dur = ((L.vIn - L.vOut) + 2 * math.pi * L.r) / s
			local k0 = math.floor((e.t + dur) * hz) + 2
			local i0 = k0 * 3 + 1
			if i0 + 5 <= #over.pts then
				local d = math.sqrt((over.pts[i0 + 3] - over.pts[i0]) ^ 2 + (over.pts[i0 + 4] - over.pts[i0 + 1]) ^ 2)
				local measured = d * hz
				local want = math.sqrt(s * s - COST) - F * (k0 / hz - e.t - dur)
				t.near(measured, want, 0.45, "the exit speed")
			else
				t.fail("the ball stopped before the exit could be measured")
			end
			local _ = DT
		end,
	},
	{
		name = "8 ramp / pit: short lands in the pit and stops within 0.2; a clear lands past 9.4; too slow rolls back",
		run = function(G, t)
			local tee = G.HOLES[1].tee
			local sawPit, sawClear, sawBack = false, false, false
			for p = 0.05, 1.0001, 0.01 do
				local res = G.simulate(1, tee, -math.pi / 2, G.speed(p), BASE_T, 1)
				local ks = kinds(res)
				if ks.ramp and res.outcome == "PIT" then
					local e = firstEv(res, "pit")
					local d = math.sqrt((res.rest[1] - e.u) ^ 2 + (res.rest[2] - e.v) ^ 2)
					if not ks.land then
						sawPit = true
						t.assert(d <= 0.21, ("p %.2f: landed in the pit and slid %.2f"):format(p, d))
					end
				elseif ks.land then
					sawClear = true
					t.assert(firstEv(res, "land").v < 9.4, ("p %.2f: landed at v %.2f, not past the pit"):format(p, firstEv(res, "land").v))
				elseif not ks.ramp and res.rest[2] > 12.9 then
					sawBack = true
				end
			end
			t.assert(sawPit, "no stroke landed in the pit")
			t.assert(sawClear, "no stroke cleared the pit")
			t.assert(sawBack, "no stroke rolled back down the ramp")
			-- the clear window, for her (design read: about 65-85%)
			local lo, hi = nil, nil
			for p = 0.05, 1.0001, 0.01 do
				local res = G.simulate(1, tee, -math.pi / 2, G.speed(p), BASE_T, 1)
				if kinds(res).land then
					lo = lo or p
					hi = p
				end
			end
			t.log(("hole 1 clears the pit from %.0f%% (to %.0f%%)"):format((lo or 0) * 100, (hi or 0) * 100))
		end,
	},
	{
		name = "9 cup: slow over it drops; fast and central lips out; fast on the edge horseshoes",
		run = function(G, t)
			local h = G.HOLES[5]
			local cu, cv = h.cup[1], h.cup[2]
			local VC = G.K("PHYS", "V_CAPTURE")
			local cupR = G.K(nil, "CUP_R")
			-- slow, straight over the middle
			local res = G.simulate(5, { cu - 1.2, cv }, 0, 3.6, BASE_T, 1)
			t.eq(res.outcome, "IN", "a slow ball over the cup")
			-- fast, dead centre: the first cup event is a lip, not the drop
			local fast = G.simulate(5, { cu - 0.8, cv }, 0, VC + 4, BASE_T, 1)
			local first = nil
			for _, e in ipairs(fast.ev) do
				if e.kind == "lip" or e.kind == "cup" then first = e.kind break end
			end
			t.eq(first, "lip", "a fast central ball lips out first")
			-- fast, on the edge (0.75 of the radius off the line): a horseshoe turn of 40-70 deg
			local off = cupR * 0.75
			local edge = G.simulate(5, { cu - 0.8, cv + off }, 0, VC + 4, BASE_T, 1)
			local e = firstEv(edge, "lip")
			t.assert(e ~= nil, "no horseshoe on the edge")
			if e then
				-- heading before and after, from the samples round the event
				local hz = G.K("PHYS", "SAMPLE_HZ")
				local k = math.floor(e.t * hz)
				local function at(j) return edge.pts[j * 3 + 1], edge.pts[j * 3 + 2] end
				local a1u, a1v = at(math.max(k - 2, 0))
				local a2u, a2v = at(k - 1)
				local b1u, b1v = at(k + 2)
				local b2u, b2v = at(k + 3)
				local h1 = math.atan2(a2v - a1v, a2u - a1u)
				local h2 = math.atan2(b2v - b1v, b2u - b1u)
				local turn = math.deg(math.abs((h2 - h1 + math.pi) % (2 * math.pi) - math.pi))
				t.assert(turn >= 35 and turn <= 75, ("the horseshoe turned %.1f deg"):format(turn))
			end
		end,
	},
	{
		name = "10 no-rest zones: the tunnel, the blades, the channel, the doors and the chair band move the ball",
		run = function(G, t)
			local cases = {
				{ 2, 9.0, 11.4, "tunnel" }, { 2, 7.5, 10.0, "blades" }, { 3, 3.25, 11.4, "channel" },
				{ 4, 4.0, 2.25, "doors" }, { 4, 4.5, 2.25, "doors" }, { 5, 11.8, 2.0, "chair" }, { 5, 12.3, 3.5, "chair" },
			}
			for _, c in ipairs(cases) do
				local u, v, why = G.noRest(c[1], c[2], c[3])
				t.eq(why, c[4], ("hole %d (%.2f, %.2f)"):format(c[1], c[2], c[3]))
				local u2, v2, again = G.noRest(c[1], u, v)
				t.eq(again, nil, ("hole %d: the moved spot (%.2f, %.2f) is itself a no-rest zone"):format(c[1], u2, v2))
				t.assert(G.inside(c[1], u, v), ("hole %d: moved off the felt to (%.2f, %.2f)"):format(c[1], u, v))
			end
			local u, _, why = G.noRest(4, 4.0, 2.25)
			t.assert(why == "doors" and u < 4.2, "a ball west of the door plane goes back west")
			u, _, why = G.noRest(4, 4.5, 2.25)
			t.assert(why == "doors" and u > 4.2, "a ball east of the door plane stays east")
			-- a slow roll that dies in the tunnel is put at its north mouth
			local per = G.obst("WINDMILL", "PERIOD")
			local quarter = per / G.obst("WINDMILL", "BLADES")
			local T = BASE_T - (BASE_T % per) + per + quarter / 2
			local res = G.simulate(2, { 9.0, 10.6 }, math.pi / 2, 2.2, T, 1)
			t.assert(res.rest[2] > 12.4, ("a ball that died in the tunnel rests at v %.2f"):format(res.rest[2]))
		end,
	},
	{
		name = "11 power: the ping-pong, FORCED only above 0.88, a tap is no stroke",
		run = function(G, t)
			local P = G.K("METER", "PERIOD")
			t.near(G.power(0), 0, 1e-9, "0 at 0")
			t.near(G.power(P / 2), 1, 1e-9, "1 at PERIOD/2")
			t.near(G.power(P), 0, 1e-9, "0 at PERIOD")
			t.near(G.power(P / 4), 0.5, 1e-9, "half way up")
			t.near(G.power(P * 3 / 4), 0.5, 1e-9, "half way down")
			t.near(G.power(P * 1.25), 0.5, 1e-9, "the second lap")
			t.eq(G.power(0 / 0), 0, "NaN")
			t.eq(G.power(math.huge), 0, "inf")
			t.eq(G.power(-1), 0, "negative")
			t.eq(G.pingPong(1.1, 2.2), G.power(1.1), "pingPong is power")
			local base = G.K("AIM", "ERR_BASE_DEG")
			t.near(G.aimError(0.5), base, 1e-9, "no FORCED error at 50%")
			t.near(G.aimError(G.K("METER", "FORCED_FROM")), base, 1e-9, "none at the line")
			t.near(G.aimError(1), base + G.K("AIM", "ERR_FORCED_DEG"), 1e-9, "the full FORCED error at 100%")
			t.assert(G.aimError(0.95) > base, "the error grows above the line")
			t.eq(G.isStroke(G.K("METER", "TAP_TIME") - 0.01), false, "a tap")
			t.eq(G.isStroke(G.K("METER", "TAP_TIME")), true, "TAP_TIME is a stroke")
			t.eq(G.isStroke(0 / 0), false, "a NaN hold")
		end,
	},
	{
		name = "12 hold: the client's held only within HOLD_SLACK of the server's gap",
		run = function(G, t)
			local slack = G.K("METER", "HOLD_SLACK")
			t.near(G.hold(1.0, 1.0 + slack * 0.9), 1.0, 1e-9, "inside the slack: the client's")
			t.near(G.hold(1.0, 1.0 + slack * 1.5), 1.0 + slack * 1.5, 1e-9, "outside: the server's")
			t.near(G.hold(0 / 0, 0.7), 0.7, 1e-9, "NaN: the server's")
			t.near(G.hold(math.huge, 0.7), 0.7, 1e-9, "inf: the server's")
			t.near(G.hold("0.7", 0.7), 0.7, 1e-9, "a string: the server's")
			t.near(G.hold(nil, 0.7), 0.7, 1e-9, "nil: the server's")
			t.near(G.hold(-1, 0.05), 0.05, 1e-9, "negative: the server's")
		end,
	},
	{
		name = "13 score words for every strokes / par, the cap is TAKE THE MULLIGAN",
		run = function(G, t)
			local want = {
				[2] = { "HOLE IN ONE", "PAR", "BOGEY", "DOUBLE BOGEY", "TRIPLE BOGEY" },
				[3] = { "HOLE IN ONE", "BIRDIE", "PAR", "BOGEY", "DOUBLE BOGEY", "TRIPLE BOGEY" },
			}
			for par, words in pairs(want) do
				for s, w in ipairs(words) do
					t.eq(G.scoreWord(s, par), w, ("%d on a par %d"):format(s, par))
				end
			end
			t.eq(G.scoreWord(2, 4), "EAGLE", "2 on a par 4")
			t.eq(G.scoreWord(6, 3, true), "TAKE THE MULLIGAN", "the cap")
			t.eq(G.wordGold("HOLE IN ONE"), true, "gold: hole in one")
			t.eq(G.wordGold("EAGLE"), true, "gold: eagle")
			t.eq(G.wordGold("BIRDIE"), false, "no gold: birdie")
			t.eq(G.relLabel(0), "E", "E")
			t.eq(G.relLabel(-2), "-2", "-2")
			t.eq(G.relLabel(3), "+3", "+3")
			t.eq(G.roundTitle(-2), "2 UNDER", "2 UNDER")
			t.eq(G.roundTitle(0), "EVEN PAR", "EVEN PAR")
			t.eq(G.roundTitle(3), "3 OVER", "3 OVER")
			t.eq(G.cardString({ 1, 3 }), "1,3,-,-,-", "the card string")
			local c = G.parseCard("1,3,-,-,-")
			t.eq(c[1], 1, "parse 1")
			t.eq(c[3], nil, "parse -")
			local s, p, n = G.cardTotals({ 1, 3 })
			t.eq(s, 4, "strokes")
			t.eq(p, 5, "par")
			t.eq(n, 2, "thru")
			local total = 0
			for _, h in ipairs(G.HOLES) do total += h.par end
			t.eq(total, G.PAR_TOTAL, "par 12")
		end,
	},
	{
		name = "14 preview: the first hit and one bounce stub; it agrees with the sim's first rail",
		run = function(G, t)
			local yaw = math.rad(80)
			local pre = G.preview(5, { 9.25, 2.25 }, yaw)
			t.assert(pre.hit ~= nil, "no hit")
			t.assert(pre.bounce ~= nil, "no bounce stub")
			local stub = math.sqrt((pre.bounce[1] - pre.hit[1]) ^ 2 + (pre.bounce[2] - pre.hit[2]) ^ 2)
			t.assert(stub <= G.K("AIM", "BOUNCE_STUB") + 1e-6, "the stub is longer than BOUNCE_STUB")
			local res = G.simulate(5, { 9.25, 2.25 }, yaw, 6, BASE_T, 1)
			local e = firstEv(res, "rail")
			t.assert(e ~= nil, "the sim had no rail hit")
			if e then
				t.near(e.u, pre.hit[1], 0.02, "the hit's u")
				t.near(e.v, pre.hit[2], 0.02, "the hit's v")
			end
			-- nothing past LINE_MAX
			local far = G.preview(2, { 9.0, 6.1 }, math.rad(90.0))
			local d = math.sqrt((far.to[1] - 9.0) ^ 2 + (far.to[2] - 6.1) ^ 2)
			t.assert(d <= G.K("AIM", "LINE_MAX") + 1e-6, "the line ran past LINE_MAX")
		end,
	},
	{
		name = "15 payload: pts stays under 600 samples in the worst case",
		run = function(G, t, scale)
			local R = G.rng(97)
			local worst = 0
			for k = 1, count(1500, scale) do
				local i = 1 + math.floor(R() * 5)
				local res = G.simulate(i, randomSpot(G, i, R), R() * 2 * math.pi, G.speed(1), BASE_T + R() * 30, k)
				worst = math.max(worst, #res.pts / 3)
			end
			t.assert(worst < 600, ("%d samples"):format(worst))
			local maxT = G.K("PHYS", "MAX_T")
			t.assert(maxT * G.K("PHYS", "SAMPLE_HZ") + 10 < 600, "MAX_T * SAMPLE_HZ could pass 600")
			t.log(("the longest roll at full power: %d samples"):format(worst))
		end,
	},
	-- ── GOLF v2 (2026-10-21): the spread course, the phase windows, the meter, the signs ──
	{
		name = "29 placement: every hole on the floor, off every keep-out, apart, and the frame round-trips",
		run = function(G, t, _scale)
			local F = G.FLOOR
			local rects = {}
			for i = 1, #G.HOLES do
				local x0, x1, z0, z1 = G.rectOf(i)
				rects[i] = { x0, x1, z0, z1 }
				t.assert(x0 >= F[1] and x1 <= F[2] and z0 >= F[3] and z1 <= F[4],
					("hole %d (x %.1f..%.1f, z %.1f..%.1f) is off the office floor"):format(i, x0, x1, z0, z1))
				for _, k in ipairs(G.KEEP_OUT) do
					local hit = x0 < k[3] and x1 > k[2] and z0 < k[5] and z1 > k[4]
					t.assert(not hit, ("hole %d overlaps %s"):format(i, k[1]))
				end
				-- the fire drill's gathering circle round the lift
				local E = G.EVAC
				local dx = math.max(x0 - E[1], 0, E[1] - x1)
				local dz = math.max(z0 - E[2], 0, E[2] - z1)
				t.assert(math.sqrt(dx * dx + dz * dz) > E[3], ("hole %d is inside the fire drill's %d studs"):format(i, E[3]))
				-- a multiple of 90 (the footprints are boxes, the meshes square to the walls)
				t.eq(G.rotOf(i) % 90, 0, ("hole %d's rot"):format(i))
				-- the frame: world <-> local, and the yaw
				for _, p in ipairs({ G.HOLES[i].tee, G.HOLES[i].cup, { 0.3, 0.7 } }) do
					local X, Z = G.toWorldXZ(i, p[1], p[2])
					local u, v = G.toLocalXZ(i, X, Z)
					t.near(u, p[1], 1e-9, ("hole %d u round trip"):format(i))
					t.near(v, p[2], 1e-9, ("hole %d v round trip"):format(i))
				end
				local yaw = 0.7
				local du, dv = math.cos(yaw), math.sin(yaw)
				local wx, wz = G.dirToWorld(i, du, dv)
				local wy = G.yawToWorld(i, yaw)
				t.near(math.cos(wy), wx, 1e-9, ("hole %d yaw x"):format(i))
				t.near(math.sin(wy), wz, 1e-9, ("hole %d yaw z"):format(i))
				t.near(G.yawToLocal(i, wy), yaw, 1e-9, ("hole %d yaw back"):format(i))
				-- the felt is found from the world
				local tx, tz = G.toWorldXZ(i, G.HOLES[i].tee[1], G.HOLES[i].tee[2])
				t.eq(G.feltAtXZ(tx, tz), i, ("hole %d's tee is on its own felt"):format(i))
			end
			-- apart: at least 4 studs of floor between any two footprints (she could not move round the cluster)
			for a = 1, #rects do
				for b = a + 1, #rects do
					local A, B = rects[a], rects[b]
					local gx = math.max(B[1] - A[2], A[1] - B[2], 0)
					local gz = math.max(B[3] - A[4], A[3] - B[4], 0)
					t.assert(math.max(gx, gz) >= 4, ("holes %d and %d are %.1f apart"):format(a, b, math.max(gx, gz)))
				end
			end
			-- hole 1 did not move (the rack, the board and the tester's spots are beside it)
			local x1, z1 = G.toWorldXZ(1, G.HOLES[1].tee[1], G.HOLES[1].tee[2])
			t.near(x1, -40.0, 1e-9, "tee 1 x")
			t.near(z1, -9.1, 1e-9, "tee 1 z")
		end,
	},
	{
		name = "30 the tuning is untouched: every hole's walls, tee, cup and obstacles as 10-17",
		run = function(G, t, _scale)
			local keys = { "par", "dir", "tee", "cup", "lane", "poly", "noRail", "extra", "ramp", "pit", "windmill", "loop", "lift", "chair" }
			local function ser(x: any): string
				if type(x) == "table" then
					local ks = {}
					for k in pairs(x) do table.insert(ks, k) end
					table.sort(ks, function(a, b) return tostring(a) < tostring(b) end)
					local out = {}
					for _, k in ipairs(ks) do table.insert(out, tostring(k) .. "=" .. ser(x[k])) end
					return "{" .. table.concat(out, ",") .. "}"
				end
				return tostring(x)
			end
			local parts = {}
			for i = 1, #G.HOLES do
				local h = G.HOLES[i]
				local sub = {}
				for _, k in ipairs(keys) do table.insert(sub, k .. ":" .. ser(h[k])) end
				table.insert(parts, table.concat(sub, ";"))
			end
			local all = table.concat(parts, "|")
			-- a 32-bit FNV-1a of the tuned geometry (made 2026-10-21 from the 10-17 data)
			local hsh = 2166136261
			for k = 1, #all do
				hsh = bit32.bxor(hsh, string.byte(all, k))
				local lo, hi = hsh % 65536, hsh // 65536 -- exact in doubles (no 2^53 overflow)
				hsh = (lo * 16777619 + ((hi * 16777619) % 65536) * 65536) % 4294967296
			end
			if Checks.TUNED_HASH == 0 then t.log("fingerprint " .. tostring(hsh)) end
			t.eq(hsh, Checks.TUNED_HASH, "the tuned geometry's fingerprint (a hole's physics changed?)")
			-- the obstacles' timing
			t.eq(G.obst("WINDMILL", "PERIOD"), 6, "the windmill's period")
			t.eq(G.obst("LIFT", "PERIOD"), 5, "the lift's period")
			t.eq(G.obst("CHAIR", "PERIOD"), 6.0, "the chair's period")
			t.eq(G.K("PHYS", "LOOP_V"), 8.5, "LOOP_V")
		end,
	},
	{
		name = "31 the phase windows: out between trading days and in the lobby, never while trading",
		run = function(G, t, _scale)
			local want = { LOBBY = true, PREP = true, DEBRIEF = true, SHOP = true,
				TRADING = false, SETTLEMENT = false, COLLAPSE = false, CASHOUT = false }
			for ph, on in pairs(want) do
				t.eq(G.openIn(ph), on, "open in " .. ph)
			end
			t.eq(G.openIn(nil), true, "no phase yet (a fresh server, the menu place) counts as the lobby")
		end,
	},
	{
		name = "32 the power meter: grey low, yellow, orange, bright red at max; the readout",
		run = function(G, t, _scale)
			local function rgb(p) return { G.meterColour(p) } end
			local lo, mid, hi3, top = rgb(0.05), rgb(0.45), rgb(0.72), rgb(1)
			t.assert(math.abs(lo[1] - lo[2]) < 12 and math.abs(lo[2] - lo[3]) < 20, "low is grey")
			t.assert(mid[1] > 200 and mid[2] > 180 and mid[3] < 120, "the middle is yellow")
			t.assert(hi3[1] > 220 and hi3[2] > 110 and hi3[2] < 170 and hi3[3] < 80, "three quarters is orange")
			t.assert(top[1] >= 250 and top[2] < 70 and top[3] < 70, "max is bright red")
			-- the green falls from yellow to red, the red never drops
			local lastG, lastR = 999, 0
			for p = 0.45, 1.0001, 0.01 do
				local c = rgb(p)
				t.assert(c[2] <= lastG + 1e-9, ("green rises at %.2f"):format(p))
				t.assert(c[1] >= lastR - 3, ("red drops at %.2f"):format(p))
				lastG, lastR = c[2], c[1]
			end
			t.eq(G.percent(0.64), "64%", "the readout")
			t.eq(G.percent(1), "100%", "full")
			t.eq(G.percent(0 / 0), "0%", "NaN")
		end,
	},
	{
		name = "33 the signs say what to do: every hole has a plain HOW line, a WHERE, and a NEXT sign but the last",
		run = function(G, t, _scale)
			for i, h in ipairs(G.HOLES) do
				t.assert(type(h.how) == "string" and #h.how > 0 and #h.how <= 40, ("hole %d's HOW line"):format(i))
				t.assert(not string.find(h.how, "!", 1, true), ("hole %d's HOW has an exclamation mark"):format(i))
				t.assert(not string.find(h.how, "=", 1, true), ("hole %d's HOW reads like a formula"):format(i))
				t.assert(type(h.where) == "string" and #h.where > 0, ("hole %d's WHERE"):format(i))
				if i < #G.HOLES then
					t.assert(h.nextSign ~= nil, ("hole %d has no NEXT sign"):format(i))
					local x, z = G.nextTeeXZ(i)
					t.assert(x ~= nil and z ~= nil, ("hole %d's next tee"):format(i))
				end
			end
			t.assert(string.find(G.HOLES[3].how, "LOOP THE LOOP", 1, true) ~= nil, "hole 3 says LOOP THE LOOP")
			t.assert(string.find(G.HOLES[3].how, "DON'T GO SOFT", 1, true) ~= nil, "hole 3 says DON'T GO SOFT")
		end,
	},
}

-- GOLF v2 (2026-10-21): check 30's fingerprint of the tuned geometry
Checks.TUNED_HASH = 2297562997

return Checks
