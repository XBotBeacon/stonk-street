--!nonstrict
--[[
	OfficeGames (2026-10-15) — THE JELLY, THE SHAKE, THE CORNER and THE
	BRIEFCASE, measured on the real thing: the jelly's box against the
	phone's, the machine's pivot before and after, the luck window Fortune
	actually holds, the Bank and Heat's contribution table.
	docs/OFFICE_GAMES_2026-10-15.md.

	  jelly take      one a day, welded to the right hand, put down after
	                  HELD_SECONDS (needs a character)
	  jelly set       the box encloses the phone; bottom flush; MAX_JELLIED
	  jelly ring      a jellied phone wins the pick; DIG IT OUT (1.8 s);
	                  dug out: cubes on the desk, the call card sent
	  jelly missed    unanswered: DeskCalls records the miss, the floor hears
	  prank row       PRANK_JELLY in COLOUR_EVENTS, quiet, once, tier 0
	  jelly bell      everything off at the bell
	  shake stuck     a stuck vend: anchored inside the machine, SHAKE IT on
	  shake drop      one shake at DROP_CHANCE 1: out of the flap, EAT IT
	  shake tip       the machine on its front, the shaker ragdolled, BROWSE off
	  shake lift      stood up: the pivot exactly back
	  shake luck      the lucky odds while Fortune is lucky
	  shake bell      the bell mid-fall: the exact pivot, the prompts back
	  corner plan     200 seeds: hits touch, misses miss by a hair, twice
	  corner at       deterministic, inside the box
	  corner row      the blessing row
	  corner hit      luck added, one FIRM push
	  corner miss     no luck, one FLOOR line, no FIRM push
	  corner bell     no luck after the bell
	  case row        the curse row; never with THE WIRE (both ways)
	  case prop       on the desk top, clear of the monitor
	  case hold       Heat in the holder's name; the walk slowed and restored
	  case through    held at the doors: paid exactly once
	  case found      left about: the SEC charge on the last holder / the firm
	  case arrest     an arrest mid-window: removed, nothing paid or charged
	  case bell       gone, the walk back, nothing after the bell
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Screensaver = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Screensaver"))
local Defs = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("InteractDefs"))

local function og(t) return t.needService("officeGames") end

local function override(t, tbl, key, value)
	local was = tbl[key]
	tbl[key] = value
	t.cleanup(function() tbl[key] = was end)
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

local function rowOf(list, id)
	for _, e in ipairs(list) do
		if e.id == id then return e end
	end
	return nil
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
	local calls = t.svc.calls
	if calls and calls.ringing then calls:_stopRinging() end
	t.cleanup(function()
		m:_clearAll("test")
		if calls and calls.ringing then calls:_stopRinging() end
	end)
end

local function sentSince(m, id, mark)
	local out = {}
	for _, e in ipairs(m.sent) do
		if e.at >= mark and e.id == "OFFICE_" .. id then table.insert(out, e) end
	end
	return out
end

local function noBangSince(t, m, mark)
	for _, e in ipairs(m.sent) do
		if e.at >= mark then t.assert(not hasBang(e.text) and not hasBang(e.blurb), "a ! in " .. e.id) end
	end
end

-- is the world point inside the oriented box?
local function inside(cf, size, p, slack)
	local l = cf:PointToObjectSpace(p)
	local h = size / 2 + Vector3.one * (slack or 0)
	return math.abs(l.X) <= h.X and math.abs(l.Y) <= h.Y and math.abs(l.Z) <= h.Z
end

local function needPhones(t)
	local it = t.needService("interact")
	if not it.phones or #it.phones == 0 then t.skip("no desk phones in the place") end
	return it
end

local function needVM(t, m)
	local st = m.vms[1]
	if not st then t.skip("no vending machine in the place") end
	return st
end

-- stand the character in front of the machine, facing it
local function standAtVM(st, root)
	local at = st.edge + st.out * 2.5 + Vector3.new(0, 3, 0)
	root.CFrame = CFrame.lookAt(at, Vector3.new(st.edge.X, at.Y, st.edge.Z))
	root.AssemblyLinearVelocity = Vector3.zero
end

local function vendStuck(t, m, plr, root)
	local st = needVM(t, m)
	local it = t.svc.interact
	standAtVM(st, root)
	t.wait(0.2)
	m.stickNext[plr.Name] = true
	it.cooldowns[tostring(plr.UserId) .. ":" .. Defs.ID.VENDING] = nil
	it:_vend(plr, st.slot, "CAN")
	t.assert(st.stuck, "the vend did not stick")
	return st
end

local function angleBetween(a: CFrame, b: CFrame): number
	local _, ang = (a:ToObjectSpace(b)):ToAxisAngle()
	return math.deg(math.abs(ang))
end

local function heatMult(t)
	local h = t.svc.heat
	return (h and h.difficulty and h.difficulty.heatMult) or 1
end

return {
	suite = "OfficeGames",
	order = 62,
	tests = {
		-- ══════════════════════════════════════════════ THE JELLY
		{
			name = "jelly take: one a day, welded to the right hand, put down after HELD_SECONDS",
			timeout = 20,
			run = function(t)
				local m = og(t)
				local plr, char = t.needCharacter()
				fresh(t, m)
				override(t, t.Config.OFFICE_GAMES.JELLY, "HELD_SECONDS", 2)
				local ok, why = m:takeJelly(plr, { skipReach = true })
				t.assert(ok, "take refused: " .. tostring(why))
				local rec = m.held[plr.Name]
				t.assert(rec and rec.part and rec.part.Parent, "no jelly in the hand")
				local hand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
				local weld = rec.part:FindFirstChild("BS_JellyWeld")
				t.assert(weld and weld.Part0 == hand, "not welded to the right hand")
				t.eq(rec.part.Material, Enum.Material.Glass, "the jelly's material")
				t.eq(plr:GetAttribute("BSHoldingJelly"), true, "the holder attribute")
				local ok2 = m:takeJelly(plr, { skipReach = true })
				t.eq(ok2, false, "a second jelly while holding one")
				t.waitFor(function() return m.held[plr.Name] == nil end, 4, "the jelly was never put down")
				t.assert(not rec.part.Parent, "the jelly part stayed")
				t.eq(plr:GetAttribute("BSHoldingJelly"), nil, "the holder attribute stayed")
				local ok3, why3 = m:takeJelly(plr, { skipReach = true })
				t.eq(ok3, false, "a second jelly today")
				t.log("the second take: " .. tostring(why3))
			end,
		},
		{
			name = "jelly set: the box encloses the phone, bottom flush, MAX_JELLIED",
			run = function(t)
				local m = og(t)
				local it = needPhones(t)
				fresh(t, m)
				override(t, t.Config.OFFICE_GAMES.JELLY, "MAX_JELLIED", 1)
				local rec, why = m:setJelly(nil, 1)
				t.assert(rec, "set refused: " .. tostring(why))
				local ph = it.phones[1]
				local _, psize = ph.model:GetBoundingBox()
				local jcf, jsize = rec.part.CFrame, rec.part.Size
				-- OFFICE GAMES (2026-10-15): the phone without its cords (they sprawl
				-- across the desk) is inside; the block touches no keyboard or monitor
				for _, d in ipairs(ph.model:GetDescendants()) do
					if d:IsA("BasePart") and not string.find(d.Name, "Cord", 1, true) then
						for _, c in ipairs(t.geo.corners(d.CFrame, d.Size)) do
							t.assert(inside(jcf, jsize, c, 0.01), "a corner of " .. d.Name .. " is outside the jelly")
						end
					end
				end
				local hits = t.geo.overlaps(rec.part, { ph.model })
				t.log("the jelly touches: " .. (if #hits == 0 then "nothing" else table.concat(hits, "; ")))
				for _, h in ipairs(hits) do
					t.assert(not (h:find("KBD_") or h:find("CRT_") or h:find("MON_")), "the jelly is in the " .. h)
				end
				local phoneBottom = t.geo.minY(ph.model)
				local jellyBottom = t.geo.minY(rec.part)
				t.log(("phone %.2f x %.2f x %.2f; jelly %.2f x %.2f x %.2f; bottoms %.3f / %.3f")
					:format(psize.X, psize.Y, psize.Z, jsize.X, jsize.Y, jsize.Z, phoneBottom, jellyBottom))
				-- OFFICE GAMES (2026-10-15): on the desk top (the phone stands 0.08 above it)
				t.near(jellyBottom, m:_deskTopY(ph), 0.05, "the jelly's bottom is not on the desk top")
				t.eq(ph.model:GetAttribute("BSJellied"), true, "BSJellied")
				t.assert(rec.part.Transparency > 0.2 and rec.part.Transparency < 0.5, "the phone must read through it")
				if #it.phones >= 2 then
					local second = m:setJelly(nil, 2)
					t.eq(second, nil, "MAX_JELLIED 1 let a second phone in")
				end
			end,
		},
		{
			name = "jelly ring: the jellied phone wins the pick; DIG IT OUT; cubes on the desk; the card sent",
			timeout = 20,
			run = function(t)
				local m = og(t)
				local it = needPhones(t)
				local calls = t.needService("calls")
				fresh(t, m)
				override(t, t.Config.OFFICE_GAMES.JELLY, "RING_BIAS", 1000)
				local slot = #it.phones
				local rec = m:setJelly(nil, slot)
				t.assert(rec, "could not set the jelly")
				calls:_ring()
				t.assert(calls.ringing, "nothing rang")
				t.eq(calls.ringing.slot, slot, "the jellied phone did not ring")
				local pp = m.phonePrompts[slot]
				t.assert(pp and pp.dig, "no DIG IT OUT prompt")
				t.waitFor(function() return pp.dig:GetAttribute("BSOn") == true end, 2, "DIG IT OUT never came on")
				t.eq(pp.dig.ActionText, "DIG IT OUT", "the prompt")
				t.near(pp.dig.HoldDuration, t.Config.OFFICE_GAMES.JELLY.DIG_HOLD, 1e-6, "the hold")
				-- an ANSWER through the old path is swallowed while it is in jelly
				local plr = t.player()
				if not plr then
					t.log("no player: the dig itself was not run")
					return
				end
				t.eq(it._answerHandler(plr, slot), true, "the plain answer was not swallowed")
				t.assert(calls.ringing and calls.ringing.slot == slot, "the plain answer answered it")
				local mark = os.clock()
				local took = m:digOut(plr, slot, { skipReach = true })
				t.cleanup(function() calls.open[plr.UserId] = nil end)
				t.eq(took, true, "the dig did not answer the call")
				t.assert(calls.open[plr.UserId], "no call card was opened")
				t.assert(not rec.part.Parent, "the jelly stayed")
				t.eq(it.phones[slot].model:GetAttribute("BSJellied"), nil, "BSJellied stayed")
				t.eq(#rec.cubes, t.Config.OFFICE_GAMES.JELLY.CUBES, "the cubes")
				local y = m:_deskTopY(it.phones[slot])
				for _, c in ipairs(rec.cubes) do
					t.near(c.Position.Y - c.Size.Y / 2, y, 0.05, "a cube is not on the desk top")
				end
				t.eq(#sentSince(m, "JELLY_DUG", mark), 1, "the dug-out line")
				noBangSince(t, m, 0)
			end,
		},
		{
			name = "jelly missed: unanswered, DeskCalls records the miss and the floor hears it",
			timeout = 20,
			run = function(t)
				local m = og(t)
				local it = needPhones(t)
				local calls = t.needService("calls")
				fresh(t, m)
				override(t, t.Config.DESK_CALLS, "RING_TIME", 1)
				local slot = 1
				t.assert(m:setJelly(nil, slot), "could not set the jelly")
				local mark = os.clock()
				t.assert(calls:ringNow(slot), "it would not ring")
				t.waitFor(function()
					local last = calls.missed[#calls.missed]
					return last and last.at >= mark and last.slot == slot
				end, 4, "DeskCalls never recorded the miss")
				t.eq(#sentSince(m, "JELLY_RING", mark), 1, "the ringing line")
				t.eq(#sentSince(m, "JELLY_MISSED", mark), 1, "the rang-out line")
				t.assert(m.jellied[slot], "a missed call took the jelly off")
				t.eq(it.phones[slot].model:GetAttribute("BSJellied"), true, "BSJellied after the miss")
			end,
		},
		{
			name = "prank row: PRANK_JELLY is a quiet, once-a-day, tier 0 colour row, deadpan",
			run = function(t)
				local C = t.Config
				local row = rowOf(C.COLOUR_EVENTS, "PRANK_JELLY")
				t.assert(row, "PRANK_JELLY missing from COLOUR_EVENTS")
				t.eq(row.quiet, true, "quiet")
				t.eq(row.once, true, "once")
				t.eq(row.kind, "cosmetic", "kind")
				t.eq(C.EVENT_TIERS.PRANK_JELLY, 0, "tier")
				t.assert(C.EVENT_DIRECTOR.SECONDS.PRANK_JELLY, "director seconds")
				t.assert(not hasBang(row) and not hasBang(C.OFFICE_GAMES), "a ! in the copy")
			end,
		},
		{
			name = "jelly bell: every jelly, cube, held jelly and attribute gone; prompts off",
			timeout = 15,
			run = function(t)
				local m = og(t)
				local it = needPhones(t)
				fresh(t, m)
				local rec = m:setJelly(nil, 1)
				t.assert(rec, "could not set the jelly")
				local plr = t.player()
				local held = nil
				if plr and plr.Character then
					m:takeJelly(plr, { skipReach = true, force = true })
					held = m.held[plr.Name]
				end
				t.bell()
				t.wait(0.2)
				t.eq(next(m.jellied), nil, "a phone is still in jelly")
				t.assert(not rec.part.Parent, "the jelly part stayed")
				t.eq(it.phones[1].model:GetAttribute("BSJellied"), nil, "BSJellied stayed")
				t.eq(#m.cubes, 0, "cubes stayed")
				for _, pp in pairs(m.phonePrompts) do
					t.eq(pp.set:GetAttribute("BSOn"), false, "PUT THE PHONE IN IT stayed on")
					t.eq(pp.dig:GetAttribute("BSOn"), false, "DIG IT OUT stayed on")
				end
				if held then
					t.assert(not held.part.Parent, "the held jelly stayed")
					t.eq(plr:GetAttribute("BSHoldingJelly"), nil, "the holder attribute stayed")
				end
			end,
		},
		-- ══════════════════════════════════════════════ THE SHAKE
		{
			name = "shake stuck: an anchored snack inside the machine, SHAKE IT on, not in EAT IT",
			timeout = 15,
			run = function(t)
				local m = og(t)
				local plr, _, root = t.needCharacter()
				fresh(t, m)
				local st = vendStuck(t, m, plr, root)
				local snack = st.stuck.part
				t.eq(snack.Anchored, true, "the stuck snack is loose")
				t.assert(inside(st.box.cf, st.box.size, snack.Position, 0), "the snack is outside the machine's box")
				t.eq(st.shakePrompt:GetAttribute("BSOn"), true, "SHAKE IT is off")
				t.eq(st.model:GetAttribute("BSStuck"), true, "BSStuck")
				for _, s in ipairs(t.svc.interact.snacks) do
					t.assert(s.part ~= snack, "the stuck snack is in the EAT IT list")
				end
			end,
		},
		{
			name = "shake drop: DROP_CHANCE 1, one shake, out of the flap and into EAT IT",
			timeout = 15,
			run = function(t)
				local m = og(t)
				local plr, _, root = t.needCharacter()
				fresh(t, m)
				local S = t.Config.OFFICE_GAMES.SHAKE
				override(t, S, "DROP_CHANCE", 1)
				override(t, S, "DROP_LUCKY", 1)
				override(t, S, "TIP_AFTER", 99)
				local st = vendStuck(t, m, plr, root)
				local snack = st.stuck.part
				local out = m:shake(plr, st.slot, { skipReach = true, force = true })
				t.eq(out, "drop", "the shake")
				t.waitFor(function() return snack.Anchored == false end, 2, "the snack never came out")
				t.eq(snack:GetAttribute(Defs.ATTR_KIND), Defs.ID.SNACK, "the snack is not an EAT IT snack")
				t.eq(st.stuck, nil, "still stuck")
				t.eq(st.shakePrompt:GetAttribute("BSOn"), false, "SHAKE IT stayed on")
			end,
		},
		{
			name = "shake tip: on its front, the shaker ragdolled, BROWSE off, LIFT IT on",
			timeout = 20,
			run = function(t)
				local m = og(t)
				local plr, _, root = t.needCharacter()
				fresh(t, m)
				local S = t.Config.OFFICE_GAMES.SHAKE
				override(t, S, "TIP_CHANCE", 1)
				override(t, S, "TIP_LUCKY", 1)
				override(t, S, "TIP_AFTER", 1)
				local st = vendStuck(t, m, plr, root)
				standAtVM(st, root)
				t.cleanup(function()
					m:_restoreVM(st)
					local b = t.svc.bodies
					if b then pcall(function() b:unragdoll(plr) end) end
				end)
				local out = m:shake(plr, st.slot, { skipReach = true, force = true })
				t.eq(out, "tip", "the shake")
				t.wait(S.TIP_TIME + 0.3)
				local turned = angleBetween(st.home, st.model:GetPivot())
				t.log(("turned %.1f degrees (TIP_DEG %d)"):format(turned, S.TIP_DEG))
				t.near(turned, S.TIP_DEG, 2, "the machine did not go over")
				local up = st.model:GetPivot().UpVector
				t.log(("up vector %.1f degrees above horizontal"):format(math.deg(math.asin(math.abs(up.Y)))))
				t.eq(st.model:GetAttribute("BSVendDown"), true, "BSVendDown (BROWSE off)")
				t.eq(st.jellyPrompt:GetAttribute("BSOn"), false, "TAKE A JELLY stayed on")
				t.eq(st.liftPrompt:GetAttribute("BSOn"), true, "LIFT IT is off")
				t.eq(m:vendAllowed(plr, st.slot), false, "a free vend from a machine on its front")
				t.eq(st.down.under, true, "the shaker was not under it")
				local b = t.svc.bodies
				if b then
					t.waitFor(function() return b:isRagdolled(plr) end, 2, "the shaker was not ragdolled")
				end
			end,
		},
		{
			name = "shake lift: a solo lift puts the pivot back within 0.01 studs and 0.5 degrees",
			timeout = 15,
			run = function(t)
				local m = og(t)
				fresh(t, m)
				local st = needVM(t, m)
				t.cleanup(function() m:_restoreVM(st) end)
				t.assert(m:tip(st.slot, nil), "it would not tip")
				t.wait(t.Config.OFFICE_GAMES.SHAKE.TIP_TIME + 0.2)
				t.assert(m:liftBy({ "Tester" }, st.slot), "the lift was refused")
				local now = st.model:GetPivot()
				t.near((now.Position - st.home.Position).Magnitude, 0, 0.01, "the position")
				t.near(angleBetween(st.home, now), 0, 0.5, "the rotation")
				t.eq(st.model:GetAttribute("BSVendDown"), nil, "BSVendDown stayed")
				t.eq(st.liftPrompt:GetAttribute("BSOn"), false, "LIFT IT stayed on")
			end,
		},
		{
			name = "shake luck: the drop and tip odds switch while Fortune is lucky",
			run = function(t)
				local m = og(t)
				fresh(t, m)
				local S = t.Config.OFFICE_GAMES.SHAKE
				local d0, t0 = m.oddsFor(false)
				t.near(d0, S.DROP_CHANCE, 1e-9, "drop")
				t.near(t0, S.TIP_CHANCE, 1e-9, "tip")
				t.eq(m:_lucky(), false, "lucky before the luck")
				t.svc.fortune:addLuck(30)
				t.eq(m:_lucky(), true, "not lucky after addLuck")
				local d1, t1 = m.oddsFor(m:_lucky())
				t.near(d1, S.DROP_LUCKY, 1e-9, "lucky drop")
				t.near(t1, S.TIP_LUCKY, 1e-9, "lucky tip")
				t.assert(d1 > d0 and t1 < t0, "luck must help the drop and lower the tip")
			end,
		},
		{
			name = "shake bell mid-fall: the exact pivot, the prompts back, no stuck snack",
			timeout = 15,
			run = function(t)
				local m = og(t)
				fresh(t, m)
				local st = needVM(t, m)
				local plr, _, root = t.player(), nil, nil
				local snack = nil
				if plr then
					local c, r = t.character(plr)
					if c then
						root = r
						vendStuck(t, m, plr, root)
						snack = st.stuck.part
					end
				end
				m:tip(st.slot, nil)
				t.wait(0.15)
				t.bell()
				t.wait(0.3)
				local now = st.model:GetPivot()
				t.near((now.Position - st.home.Position).Magnitude, 0, 1e-3, "the position")
				t.near(angleBetween(st.home, now), 0, 0.05, "the rotation")
				t.eq(st.down, nil, "still down")
				t.eq(st.jellyPrompt:GetAttribute("BSOn"), true, "TAKE A JELLY is off")
				t.eq(st.liftPrompt:GetAttribute("BSOn"), false, "LIFT IT stayed on")
				t.eq(st.model:GetAttribute("BSVendDown"), nil, "BSVendDown stayed")
				if snack then t.assert(not snack.Parent, "the stuck snack stayed") end
			end,
		},
		-- ══════════════════════════════════════════════ THE CORNER
		{
			name = "corner plan: 200 seeds; hits touch the corner, misses miss by a hair, twice",
			run = function(t)
				local cfg = t.Config.OFFICE_GAMES.CORNER
				local d = cfg.NEAR_MISS
				local worstHit, worstClose, twice = 0, math.huge, 0
				for seed = 1, 200 do
					local h = Screensaver.plan(seed * 7919, true, cfg)
					local x, y = Screensaver.at(h, h.hitAt)
					local dist = Screensaver.cornerDist(x, y, h.W, h.H)
					worstHit = math.max(worstHit, dist)
					t.assert(dist <= 0.002, ("seed %d: the hit missed by %.4f"):format(seed, dist))
					t.assert(h.hitAt >= cfg.HIT_AT[1] and h.hitAt <= cfg.HIT_AT[2], "hitAt outside HIT_AT")
					local mp = Screensaver.plan(seed * 7919, false, cfg)
					local close = Screensaver.closest(mp, 0, cfg.SECONDS)
					worstClose = math.min(worstClose, close)
					t.assert(close >= d / 2, ("seed %d: a miss came within %.4f"):format(seed, close))
					local ap = Screensaver.approaches(mp, 0.05)
					t.assert(ap[1] and ap[1][2] >= 0.02 and ap[1][2] <= 0.03,
						("seed %d: the first approach is %s"):format(seed, tostring(ap[1] and ap[1][2])))
					local n = 0
					for _, a in ipairs(ap) do if a[2] <= 0.035 then n += 1 end end
					if n >= 2 then twice += 1 end
				end
				t.log(("worst hit %.5f; closest miss %.4f; missed twice in %d/200"):format(worstHit, worstClose, twice))
				t.assert(twice >= 190, "the miss is not twice by a hair")
			end,
		},
		{
			name = "corner at: the same plan and t give the same place; always inside the box",
			run = function(t)
				local cfg = t.Config.OFFICE_GAMES.CORNER
				for seed = 1, 20 do
					for _, hit in ipairs({ true, false }) do
						local a = Screensaver.plan(seed, hit, cfg)
						local b = Screensaver.plan(seed, hit, cfg)
						local tt = 0
						while tt <= cfg.SECONDS do
							local x1, y1, n1 = Screensaver.at(a, tt)
							local x2, y2, n2 = Screensaver.at(b, tt)
							t.assert(x1 == x2 and y1 == y2 and n1 == n2, "not deterministic")
							t.assert(x1 >= -1e-9 and x1 <= a.W + 1e-9 and y1 >= -1e-9 and y1 <= a.H + 1e-9, "outside the box")
							tt += 0.37
						end
					end
				end
			end,
		},
		{
			name = "corner row: the blessing pool, quiet, tier 0, deadpan, the director holds the window",
			run = function(t)
				local C = t.Config
				local row = rowOf(C.FORTUNE_EVENTS, "THE_CORNER")
				t.assert(row, "THE_CORNER missing")
				t.eq(row.good, true, "a blessing")
				t.eq(row.quiet, true, "quiet")
				t.eq(C.EVENT_TIERS.THE_CORNER, 0, "tier")
				t.assert(C.EVENT_DIRECTOR.SECONDS.THE_CORNER >= C.OFFICE_GAMES.CORNER.SECONDS, "the director's seconds")
				t.assert(not hasBang(row), "a ! in the row")
				for _, c in ipairs(C.OFFICE_GAMES.CORNER.COLOURS) do
					local gold = c.R > 0.85 and c.G > 0.55 and c.G < 0.8 and c.B < 0.2
					t.assert(not gold, "a gold colour in the screensaver")
				end
			end,
		},
		{
			name = "corner hit: the bull's luck for LUCK s, one FIRM push",
			timeout = 25,
			run = function(t)
				local m = og(t)
				local C = t.Config.OFFICE_GAMES.CORNER
				fresh(t, m)
				override(t, C, "CHANCE", 1)
				override(t, C, "HIT_AT", { 2, 3 })
				override(t, C, "SECONDS", 6)
				override(t, C, "TV_WAIT", 0)
				local mark = os.clock()
				t.fortuneLand("THE_CORNER")
				local rec = t.waitFor(function() return m.lastCorner and m.lastCorner.at >= mark and m.lastCorner end, 3, "no screensaver")
				t.eq(rec.hit, true, "planned to miss at CHANCE 1")
				t.waitFor(function() return rec.result ~= nil end, 8, "never resolved")
				t.eq(rec.result, "hit", "the result")
				t.assert(t.svc.fortune:luckLeft() >= C.LUCK - 1, ("luck left %.1f"):format(t.svc.fortune:luckLeft()))
				t.eq(#sentSince(m, "CORNER_HIT", mark), 1, "the FIRM push")
				t.eq(#sentSince(m, "CORNER_MISS", mark), 0, "a miss line on a hit")
				noBangSince(t, m, mark)
			end,
		},
		{
			name = "corner miss: no luck, one FLOOR line, no FIRM push",
			timeout = 30,
			run = function(t)
				local m = og(t)
				local C = t.Config.OFFICE_GAMES.CORNER
				fresh(t, m)
				override(t, C, "CHANCE", 0)
				override(t, C, "HIT_AT", { 6, 8 })
				override(t, C, "SECONDS", 18)
				override(t, C, "TV_WAIT", 0)
				local mark = os.clock()
				t.fortuneLand("THE_CORNER")
				local rec = t.waitFor(function() return m.lastCorner and m.lastCorner.at >= mark and m.lastCorner end, 3, "no screensaver")
				t.eq(rec.hit, false, "planned to hit at CHANCE 0")
				t.waitFor(function() return rec.result ~= nil end, 22, "never resolved")
				t.eq(rec.result, "miss", "the result")
				t.eq(t.svc.fortune:luckLeft(), 0, "luck on a miss")
				local miss = sentSince(m, "CORNER_MISS", mark)
				t.eq(#miss, 1, "the FLOOR line")
				t.eq(miss[1].source, "THE FLOOR", "the miss is flavour")
				t.eq(#sentSince(m, "CORNER_HIT", mark), 0, "a FIRM push on a miss")
			end,
		},
		{
			name = "corner bell mid-bounce: no luck after the bell, clearFx sent",
			timeout = 20,
			run = function(t)
				local m = og(t)
				local C = t.Config.OFFICE_GAMES.CORNER
				fresh(t, m)
				override(t, C, "CHANCE", 1)
				override(t, C, "HIT_AT", { 3, 4 })
				override(t, C, "SECONDS", 8)
				override(t, C, "TV_WAIT", 0)
				local mark = os.clock()
				t.fortuneLand("THE_CORNER")
				local rec = t.waitFor(function() return m.lastCorner and m.lastCorner.at >= mark and m.lastCorner end, 3, "no screensaver")
				t.bell()
				t.wait(5.5)
				t.eq(rec.result, nil, "resolved after the bell")
				t.eq(t.svc.fortune:luckLeft(), 0, "luck after the bell")
				local sp = t.svc.setPieces
				if sp and sp.fxLog then
					local cleared = false
					for _, e in ipairs(sp.fxLog) do
						if e.at >= mark and e.kind == "clearFx" then cleared = true end
					end
					t.assert(cleared, "the bell sent no clearFx")
				end
			end,
		},
		-- ══════════════════════════════════════════════ THE BRIEFCASE
		{
			name = "case row: the curse pool, quiet, tier 1, deadpan; never with THE WIRE, both ways",
			run = function(t)
				local m = og(t)
				local C = t.Config
				local row = rowOf(C.FORTUNE_EVENTS, "THE_BRIEFCASE")
				local wire = rowOf(C.FORTUNE_EVENTS, "WIRE")
				t.assert(row and wire, "a row is missing")
				t.eq(row.good, false, "the curse pool")
				t.eq(row.quiet, true, "quiet")
				t.eq(C.EVENT_TIERS.THE_BRIEFCASE, 1, "tier")
				t.assert(C.EVENT_DIRECTOR.SECONDS.THE_BRIEFCASE >= C.OFFICE_GAMES.BRIEFCASE.LIFT_AT[2], "the director's seconds")
				t.assert(not hasBang(row), "a ! in the row")
				fresh(t, m)
				local f = t.svc.fortune
				m.wireToday = true
				t.eq(m:caseApplicable(), false, "the briefcase on a WIRE day")
				m.wireToday = false
				m.caseToday = true
				t.eq(f:_applicable(wire), false, "THE WIRE on a briefcase day")
				m.caseToday = false
				t.eq(f:_applicable(wire), true, "THE WIRE refused on a plain day")
			end,
		},
		{
			name = "case prop: on the desk top, flat, clear of the monitor",
			timeout = 15,
			run = function(t)
				local m = og(t)
				local plr = t.needCharacter()
				fresh(t, m)
				if not m:_caseTemplate() then t.skip("neither BRF_Briefcase nor BAG_MeshBag is in PropLibrary") end
				override(t, t.Config.OFFICE_GAMES.BRIEFCASE, "LIFT_AT", { 120, 120 })
				local rec = m:briefcase(plr.Name)
				t.assert(rec and rec.model, "no case")
				t.log("the case is " .. tostring(rec.model:GetAttribute("BSMesh")) .. "; clear spot " .. tostring(rec.clear))
				-- OFFICE GAMES (2026-10-15): a full desk puts it on the floor beside
				-- the owner; then it stands on the floor and touches nothing
				if not rec.desk then
					local cf, size = rec.model:GetBoundingBox()
					local params = RaycastParams.new()
					params.FilterType = Enum.RaycastFilterType.Exclude
					params.FilterDescendantsInstances = { rec.model, plr.Character }
					local hit = workspace:Raycast(cf.Position, Vector3.new(0, -10, 0), params)
					t.assert(hit, "nothing under the case")
					local gap = t.geo.minY(rec.model) - hit.Position.Y
					t.log(("on the floor beside the owner, %.3f above %s"):format(gap, hit.Instance.Name))
					t.assert(math.abs(gap) <= 0.1, ("it floats or sinks: %.3f"):format(gap))
					local hits = t.geo.overlaps(rec.model, { hit.Instance })
					t.log("overlaps: " .. (if #hits == 0 then "none" else table.concat(hits, "; ")))
					t.eq(#hits, 0, "the case on the floor touches something")
					t.assert(size.Y < 2.5, "it is not standing upright")
					return
				end
				local top = rec.desk and rec.desk:FindFirstChild("DSK_Top", true)
				t.assert(top, "not on a desk")
				local gap = t.geo.minY(rec.model) - (top.Position.Y + top.Size.Y / 2)
				t.log(("%.3f above the desk top"):format(gap))
				t.assert(math.abs(gap) <= 0.1, ("it floats or sinks: %.3f"):format(gap))
				local hits = t.geo.overlaps(rec.model, { top })
				t.log("overlaps: " .. (if #hits == 0 then "none" else table.concat(hits, "; ")))
				for _, h in ipairs(hits) do
					t.assert(not (h:find("CRT_") or h:find("Monitor") or h:find("MON_")), "inside the monitor: " .. h)
				end
			end,
		},
		{
			name = "case hold: Heat in the holder's name, the walk slowed, restored on put-down",
			timeout = 20,
			run = function(t)
				local m = og(t)
				local plr, _, _, hum = t.needCharacter()
				fresh(t, m)
				if not m:_caseTemplate() then t.skip("no briefcase prop") end
				local B = t.Config.OFFICE_GAMES.BRIEFCASE
				override(t, B, "LIFT_AT", { 120, 120 })
				local heat = t.svc.heat
				local rec = m:briefcase(plr.Name)
				t.assert(rec and rec.model, "no case")
				local speed0 = hum.WalkSpeed
				local c0 = heat.contrib[plr.Name] or 0
				t.assert(m:casePick(plr, { skipReach = true }), "could not pick it up")
				t.near(hum.WalkSpeed, speed0 * B.WALK_MULT, 1e-3, "the walk while holding")
				t.wait(4)
				local got = (heat.contrib[plr.Name] or 0) - c0
				local want = B.HEAT_PER_SEC * 4 * heatMult(t)
				t.log(("Heat in the holder's name: %.2f (want %.2f)"):format(got, want))
				t.near(got, want, 0.4 * heatMult(t) + 0.01, "the holder's Heat")
				t.assert(m:casePut(plr), "could not put it down")
				t.near(hum.WalkSpeed, speed0, 1e-3, "the walk after putting it down")
				t.eq(rec.holder, nil, "still held")
			end,
		},
		{
			name = "case through: held at the doors, the firm is paid exactly once",
			timeout = 25,
			run = function(t)
				local m = og(t)
				local plr, _, root = t.needCharacter()
				fresh(t, m)
				if not m:_caseTemplate() then t.skip("no briefcase prop") end
				local B = t.Config.OFFICE_GAMES.BRIEFCASE
				local bank = t.svc.bank
				m.caseFastNext = 2.5
				local rec = m:briefcase(plr.Name)
				t.assert(rec and rec.model, "no case")
				t.assert(m:casePick(plr, { skipReach = true }), "could not pick it up")
				local lift = m:_liftPoint()
				root.CFrame = CFrame.new(lift + Vector3.new(0, 3, -4))
				root.AssemblyLinearVelocity = Vector3.zero
				local b0 = bank:balance()
				local mark = os.clock()
				t.waitFor(function() return rec.result ~= nil end, 6, "the lift never came")
				t.eq(rec.result, "through", "the outcome")
				local want = math.floor(m:_quota() * B.PAY / 100) * 100
				t.eq(rec.paid, want, "paid")
				t.wait(1)
				t.eq(bank:balance() - b0, want, "the Bank moved by something else too")
				local n = 0
				for _, e in ipairs(m.paid) do if e.at >= mark then n += 1 end end
				t.eq(n, 1, "credits")
				t.eq(#sentSince(m, "CASE_THROUGH", mark), 1, "the FIRM push")
				noBangSince(t, m, 0)
			end,
		},
		{
			name = "case found: the SEC charge on the last holder; untouched, on the firm",
			timeout = 30,
			run = function(t)
				local m = og(t)
				local plr, _, root = t.needCharacter()
				fresh(t, m)
				if not m:_caseTemplate() then t.skip("no briefcase prop") end
				local B = t.Config.OFFICE_GAMES.BRIEFCASE
				local heat = t.svc.heat
				local mult = heatMult(t)
				-- FLAKES (2026-10-22): the case is put down where she STANDS, and the SEC
				-- agent walks out of the lift to it and back inside "the first case never
				-- went" (20 s). In a full run she stood wherever the last suite left her
				-- (across the office, behind desks), so the walk alone could run out the
				-- clock. Put her on open floor 17.6 studs from the lift first (outside
				-- LIFT_RADIUS + 4, so the move below is not needed).
				do
					local spot = Vector3.new(4, 0, 28)
					local rp = RaycastParams.new()
					rp.FilterType = Enum.RaycastFilterType.Exclude
					rp.FilterDescendantsInstances = { plr.Character }
					local hit = workspace:Raycast(spot + Vector3.new(0, 5, 0), Vector3.new(0, -20, 0), rp)
					local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
					if hit and hum then
						root.AssemblyLinearVelocity = Vector3.zero
						root.CFrame = CFrame.new(spot.X, hit.Position.Y + hum.HipHeight + root.Size.Y / 2 + 0.3, spot.Z)
						t.wait(0.3)
					end
				end
				-- touched, then left about
				m.caseFastNext = 2.5
				local rec = m:briefcase(plr.Name)
				t.assert(m:casePick(plr, { skipReach = true }), "could not pick it up")
				t.assert(m:casePut(plr), "could not put it down")
				-- well away from the lift
				local lift = m:_liftPoint()
				local away = root.Position
				if (away - lift).Magnitude < B.LIFT_RADIUS + 4 then root.CFrame = CFrame.new(lift + Vector3.new(0, 3, -30)) end
				local c0 = heat.contrib[plr.Name] or 0
				t.waitFor(function() return rec.result ~= nil end, 6, "the lift never came")
				t.eq(rec.result, "found", "the outcome")
				t.near((heat.contrib[plr.Name] or 0) - c0, B.SEC_HEAT * mult, 0.01, "the last holder's charge")
				t.waitFor(function() return m.caseRec == nil end, 20, "the first case never went")
				-- never touched
				m.caseFastNext = 2.5
				local before = {}
				for k, v in pairs(heat.contrib) do before[k] = v end
				local h0 = heat:get()
				local rec2 = m:briefcase(plr.Name)
				t.waitFor(function() return rec2.result ~= nil end, 6, "the second lift never came")
				t.eq(rec2.result, "found", "the second outcome")
				t.eq(rec2.lastHolder, nil, "somebody touched it")
				t.near(heat:get() - h0, B.UNTOUCHED_HEAT * mult, 0.5, "the firm's charge")
				for k, v in pairs(heat.contrib) do
					t.near(v, before[k] or 0, 0.01, "a contributor was charged for an untouched case: " .. k)
				end
			end,
		},
		{
			name = "case arrest: an arrest mid-window removes it, nothing paid, nothing charged",
			timeout = 15,
			run = function(t)
				local m = og(t)
				local plr = t.needCharacter()
				fresh(t, m)
				if not m:_caseTemplate() then t.skip("no briefcase prop") end
				override(t, t.Config.OFFICE_GAMES.BRIEFCASE, "LIFT_AT", { 120, 120 })
				local heat = t.svc.heat
				local rec = m:briefcase(plr.Name)
				t.assert(m:casePick(plr, { skipReach = true }), "could not pick it up")
				local was = heat._arresting
				heat._arresting = true
				t.cleanup(function() heat._arresting = was end)
				t.waitFor(function() return rec.over end, 2, "the case stayed through an arrest")
				heat._arresting = was
				t.eq(rec.ended, "arrest", "why it ended")
				t.eq(rec.paid, 0, "paid")
				t.eq(rec.charged, 0, "charged")
				t.assert(not rec.model.Parent, "the case stayed")
			end,
		},
		{
			name = "case bell: gone, the walk back, nothing after the bell",
			timeout = 15,
			run = function(t)
				local m = og(t)
				local plr, _, _, hum = t.needCharacter()
				fresh(t, m)
				if not m:_caseTemplate() then t.skip("no briefcase prop") end
				m.caseFastNext = 3
				local speed0 = hum.WalkSpeed
				local rec = m:briefcase(plr.Name)
				t.assert(m:casePick(plr, { skipReach = true }), "could not pick it up")
				local b0 = t.svc.bank:balance()
				t.bell()
				t.wait(4)
				t.eq(rec.over, true, "the case outlived the bell")
				t.assert(not rec.model.Parent, "the case stayed")
				t.near(hum.WalkSpeed, speed0, 1e-3, "the walk")
				t.eq(rec.paid, 0, "paid after the bell")
				t.eq(rec.charged, 0, "charged after the bell")
				t.eq(t.svc.bank:balance(), b0, "the Bank moved after the bell")
			end,
		},
	},
}
