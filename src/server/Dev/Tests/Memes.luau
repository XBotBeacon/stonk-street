--!nonstrict
--[[
	Memes — EVENTS BATCH (2026-10-02): eleven events from this month's memes
	(docs/MEMES_2026_09.md). Each is measured on the real thing in the Play
	session: the costume on the real character, the cuffs on the real hands,
	the raccoon's real speed, the shocks the market was actually sent.

	  rows        every row classified, cosmetic where cosmetic, no "!"
	  long        taller and thinner while worn; back at the bell
	  cuffs       both wrists, then flat on the floor; gone at the bell
	  raccoon     on the desk; SHOO does not hurry him (both legs, same pace)
	  mentor      the flipchart turns its pages; the page text fits; (W3) the
	              mentor stands beside the easel, no part inside it, facing
	              his interns
	  spooky      pumpkins on desks, the ghost stands behind you, all gone
	  throwback   the caption is the worst close today; the TV packet goes out
	  polyester   the shocks: +9%, then back to -3.6%
	  costume     BNN only: +10%, keeps +7%; the copy says bananas
	  text from A a ticker and a direction; the move follows A's luck; the
	              bull makes A right 75% of the time
	  the edit    you stand still, the panels cut, the lasers, legs back
	  glow up     shades on your face, the fan intern in front, gone after
]]

local Players = game:GetService("Players")
local TextService = game:GetService("TextService")

local function sp(t) return t.needService("setPieces") end

local function bannerSince(log, id, since)
	for _, e in ipairs(log or {}) do
		if e.id == id and e.at >= since then return e end
	end
	return nil
end

local function fits(label: TextLabel, pxW: number, pxH: number): (boolean, string)
	local b = TextService:GetTextSize(label.Text, label.TextSize, label.Font, Vector2.new(pxW, 10000))
	return b.Y <= pxH + 0.5 and b.X <= pxW + 0.5, ("%dx%d in %dx%d"):format(b.X, b.Y, pxW, pxH)
end

-- Wrap a shock handler so a test can read every impulse it was sent.
local function recordShocks(t, obj, field)
	local got = {}
	local orig = obj[field]
	obj[field] = function(assetId, fraction)
		got[assetId] = (got[assetId] or 0) + fraction
		got._peak = got._peak or {}
		got._peak[assetId] = math.max(got._peak[assetId] or -math.huge, got[assetId])
		if orig then orig(assetId, fraction) end
	end
	t.cleanup(function() obj[field] = orig end)
	return got
end

local function bodyHeight(char)
	local Services = game:GetService("ServerScriptService").Server.Services
	return require(Services.NpcFactory).bodyHeight(char)
end

--[[
	W4 (2026-10-03 playtest): the GLOW UP's shades on `head`, worn parts in
	`model` (GLW_Lens / GLW_Frame), checked against the head as measured by
	Shared/HeadFit: two lenses, level, either side of the face's middle, at
	eye height (between the face line and the top of the head), in front of
	the face (no lens inside the head: a ray from in front hits the lens
	first), dark, not wider than the head plus a little, and every frame
	part outside the head's outline at its height.
]]
local function W4_shadesFit(t: any, head: BasePart, model: Instance): string
	local HeadFit = require(game:GetService("ReplicatedStorage").Shared.HeadFit)
	local L = HeadFit.landmarks(head)
	local lenses, frames = {}, {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d.Name == "GLW_Lens" then table.insert(lenses, d) end
		if d:IsA("BasePart") and d.Name == "GLW_Frame" then table.insert(frames, d) end
	end
	t.eq(#lenses, 2, "lenses")
	t.assert(#frames >= 4, "no frame")
	local ring = HeadFit.ring(head, L.eyeY, 24)
	local width = ring[7].r + ring[19].r
	local a = head.CFrame:PointToObjectSpace(lenses[1].Position)
	local b = head.CFrame:PointToObjectSpace(lenses[2].Position)
	t.near(a.Y, b.Y, 0.01, "the lenses are not level")
	t.assert(a.X * b.X < 0, "the lenses are not either side of the face")
	for _, lp in ipairs({ a, b }) do
		t.assert(lp.Y > L.faceY - 0.05 and lp.Y < L.topY, ("a lens is not at eye height (%.2f; face %.2f top %.2f)"):format(lp.Y, L.faceY, L.topY))
		t.assert(lp.Z < L.faceZ + 0.02, ("a lens is behind the face (%.2f vs %.2f)"):format(lp.Z, L.faceZ))
	end
	for _, l in ipairs(lenses) do
		t.assert(l.Color.R < 0.15 and l.Color.G < 0.15 and l.Color.B < 0.15, "a lens is not dark")
		t.assert(l.Reflectance <= 0.2, "a lens is a mirror (it read as grey)")
		t.assert(l.Size.Y <= width * 0.45, "a lens is wider than half the face")
		-- in front of the face: nothing of the head between the camera and the lens
		local lp = head.CFrame:PointToObjectSpace(l.Position)
		local headFront = HeadFit.frontAt(head, { lp.X }, { lp.Y }, false)
		if headFront then
			t.assert(lp.Z + l.Size.X / 2 <= headFront + 0.005, ("a lens is %.3f inside the head"):format(lp.Z + l.Size.X / 2 - headFront))
		end
		-- B8 (2026-10-04): never more than MAX_PROUD in front of the eye line
		-- (a long snout pokes through instead of pushing them out, floating)
		local eyeLine = HeadFit.frontAt(head, { a.X, b.X }, { a.Y }, false) or L.faceZ
		t.assert(eyeLine - lp.Z <= HeadFit.MAX_PROUD + 0.005,
			("a lens floats %.3f in front of the eye line (max %.2f)"):format(eyeLine - lp.Z, HeadFit.MAX_PROUD))
		-- a short accessory (a nose, a ruff) is cleared, not cut through
		local accFront = HeadFit.frontAt(head, { lp.X }, { lp.Y })
		if accFront and accFront >= eyeLine - HeadFit.MAX_PROUD + 0.1 then
			t.assert(lp.Z + l.Size.X / 2 <= accFront + 0.005, ("a lens is %.3f inside the face"):format(lp.Z + l.Size.X / 2 - accFront))
		end
	end
	local span = math.abs(a.X - b.X) + lenses[1].Size.Y
	t.assert(span <= width * 1.15, ("the shades (%.2f) are wider than the head (%.2f)"):format(span, width))
	-- the frame stays outside the head's outline (B8: the head alone across
	-- the front, where a long snout may come through the bridge; the arms
	-- round the side go round hair / ruff as well)
	local bare = HeadFit.ring(head, L.eyeY, 24, false)
	for _, f in ipairs(frames) do
		local lp = head.CFrame:PointToObjectSpace(f.Position)
		local ang = math.atan2(lp.X, -lp.Z)
		local i = math.floor((ang % (2 * math.pi)) / (2 * math.pi) * 24 + 0.5) % 24 + 1
		local r = Vector3.new(lp.X, 0, lp.Z).Magnitude
		local out = if math.abs(ang) > math.rad(40) then ring[i].r else bare[i].r
		t.assert(r >= out - 0.08, ("a frame part is %.2f inside the head"):format(out - r))
	end
	return ("shades: lenses at (%.2f, %.2f, %.2f) / (%.2f, %.2f, %.2f), %.2f across on a %.2f head; eye %.2f face z %.2f"):format(
		a.X, a.Y, a.Z, b.X, b.Y, b.Z, span, width, L.eyeY, L.faceZ)
end

return {
	suite = "Memes",
	order = 77,
	tests = {
		{
			name = "the batch's rows are classified, cosmetic where cosmetic, and deadpan",
			run = function(t)
				local C = t.Config
				local colour = {}
				for _, e in ipairs(C.COLOUR_EVENTS) do colour[e.id] = e end
				for _, id in ipairs({ "PRANK_LONG_NARROW", "CUFFS", "RACCOON", "THINGS_TO_SAY", "SPOOKY_SEASON", "THROWBACK" }) do
					local e = colour[id]
					t.assert(e, id .. " is not a colour row")
					t.eq(e.kind, "cosmetic", id .. " kind")
					t.eq(e.once, true, id .. " once")
					t.eq(C.EVENT_TIERS[id], 0, id .. " tier")
					for _, k in ipairs({ "telegraph", "headline", "blurb" }) do
						t.assert(type(e[k]) == "string" and not e[k]:find("!"), id .. " " .. k)
					end
				end
				local market = {}
				for _, e in ipairs(C.EVENTS) do market[e.id] = e end
				t.assert(market.POLYESTER_RALLY and market.POLYESTER_RALLY.recover > 1, "POLYESTER_RALLY must give back more than it made")
				t.eq(market.COSTUME_SEASON and market.COSTUME_SEASON.scope, "BNN", "COSTUME_SEASON scope")
				local tip = nil
				for _, e in ipairs(C.FORTUNE_EVENTS) do if e.id == "TEXT_FROM_A" then tip = e end end
				t.assert(tip and tip.kind == "tip", "TEXT_FROM_A is not a tip row")
				t.assert(C.TEXT_FROM_A.BULL_RIGHT_CHANCE > C.TEXT_FROM_A.RIGHT_CHANCE, "the bull must make A luckier")
				local cos = {}
				for _, c in ipairs(C.COSMETICS) do cos[c.id] = c end
				for _, id in ipairs({ "THE_EDIT", "GLOW_UP" }) do
					t.eq(cos[id] and cos[id].kind, "stunt", id .. " is a stunt")
					t.assert(not cos[id].desc:find("!"), id .. " desc")
				end
			end,
		},
		{
			name = "long and narrow: taller and thinner while worn, the usual shape at the bell",
			slow = true,
			timeout = 60,
			run = function(t)
				local p = t.needService("pranks")
				local plr, char, _, hum = t.needCharacter()
				if hum.RigType ~= Enum.HumanoidRigType.R15 then t.skip("R6 has no body scales") end
				local h0 = bodyHeight(char)
				local torso = char:FindFirstChild("UpperTorso")
				local w0 = torso and torso.Size.X or 0
				-- 2026-10-05: the body's own scale values, read exactly. World-Y
				-- height alone moves with the idle animation (measured 6.20-6.28
				-- on one standing body), so "the usual shape" is proven by the
				-- scales coming back EXACTLY, and the height back within 0.15.
				local function scales(): string
					local parts = {}
					for _, n in ipairs({ "BodyHeightScale", "BodyWidthScale", "BodyDepthScale", "HeadScale" }) do
						local v = hum:FindFirstChild(n)
						table.insert(parts, ("%s=%.4f"):format(n, if v and v:IsA("NumberValue") then v.Value else -1))
					end
					return table.concat(parts, " ")
				end
				local s0 = scales()
				t.startRun()
				local mark = os.clock()
				local land = t.fortuneLand("PRANK_LONG_NARROW")
				t.eq(land.quiet, true, "the row is quiet")
				t.waitFor(function() return table.find(p:wearing(plr.Name), "STRETCHED@LONG_NARROW") ~= nil end, 10, "never went on")
				local b = t.waitFor(function() return bannerSince(p.bannerLog, "PRANK_LONG_NARROW", mark) end, 4, "no banner")
				t.log(b.text .. " / " .. b.blurb)
				t.wait(0.5)
				local h1 = bodyHeight(char)
				local w1 = torso and torso.Size.X or 0
				t.log(("height %.2f -> %.2f, torso width %.2f -> %.2f"):format(h0, h1, w0, w1))
				t.log("scales worn: " .. scales())
				t.assert(h1 > h0 * 1.4, ("not long: %.2f (from %.2f; %s)"):format(h1, h0, require(game:GetService("ServerScriptService").Server.Services.SeatSafe).describe(hum)))
				t.assert(w1 < w0 * 0.75, "not narrow: " .. w1)
				t.bell()
				t.waitFor(function() return #p:wearing(plr.Name) == 0 end, 10, "still wearing after the bell")
				t.waitFor(function() return scales() == s0 end, 5, "the body scales did not come back: " .. scales() .. " vs " .. s0)
				t.waitFor(function() return math.abs(bodyHeight(char) - h0) < 0.15 end, 5,
					("the height did not come back: %.2f vs %.2f"):format(bodyHeight(char), h0))
			end,
		},
		{
			name = "the cuffs go on both wrists and slide off onto the floor",
			slow = true,
			timeout = 90,
			run = function(t)
				local s = sp(t)
				local plr, char = t.needCharacter()
				t.startRun()
				local mark = os.clock()
				t.fortuneLand("CUFFS")
				local rec = t.waitFor(function() return s.cuffRec end, 3, "the row sent nobody")
				t.eq(rec.victim, plr.Name, "the victim")
				-- B10 (2026-10-04): on a miss, say where he went and why he stopped
				local dl = os.clock() + 45
				while not rec.on and not rec.gone and os.clock() < dl do t.wait(0.2) end
				if not rec.on then
					local root = char:FindFirstChild("HumanoidRootPart")
					local hum = char:FindFirstChildOfClass("Humanoid")
					t.log(("victim at %s, seated %s, anchored %s; officer %s; why %s"):format(
						root and tostring(root.Position) or "?", tostring(hum and hum.SeatPart ~= nil),
						tostring(root and root.Anchored), rec.model and tostring(rec.model:GetPivot().Position) or "none", tostring(rec.why)))
					for _, r in ipairs(rec.route or {}) do t.log(("  %s %s"):format(r.what, tostring(r.at))) end
					t.fail("the cuffs never went on (" .. tostring(rec.why) .. ")")
				end
				t.log(("the officer stopped %.2f studs away"):format(rec.reached or -1))
				t.assert((rec.reached or 99) <= 4.5, "he cuffed from too far away")
				local hands = { char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm"),
					char:FindFirstChild("LeftHand") or char:FindFirstChild("Left Arm") }
				for i = 1, 2 do
					local hub = rec.cuffs:FindFirstChild("CUF_Hub" .. i)
					t.assert(hub, "no hub " .. i)
					local d = (hub.Position - hands[i].Position).Magnitude
					t.assert(d < hands[i].Size.Y, ("cuff %d is %.2f from its hand"):format(i, d))
				end
				local b = t.waitFor(function() return bannerSince(s.bannerLog, "SETPIECE_CUFFS", mark) end, 10, "no banner")
				t.log(b.text .. " / " .. b.blurb)
				t.waitFor(function() return rec.off end, 12, "the cuffs never came off")
				t.wait(0.6)
				for i = 1, 2 do
					local hub = rec.cuffs:FindFirstChild("CUF_Hub" .. i)
					t.assert(hub.Anchored, "cuff " .. i .. " is not lying still")
					-- the floor under THIS cuff (2026-10-03: measuring both under
					-- hand 1 failed when cuff 2 lay on the 1-stud spawn pad)
					local floor = t.geo.floorAt(hub.Position) or 0
					t.near(hub.Position.Y, floor + 0.13, 0.15, "cuff " .. i .. " on the floor")
				end
				t.waitFor(function() return rec.gone end, 40, "the officer never left")
				t.bell()
				t.assert(rec.cuffs.Parent == nil, "the cuffs survived the bell")
			end,
		},
		{
			name = "the raccoon sits on the desk and SHOO does not hurry him",
			slow = true,
			timeout = 150,
			run = function(t)
				local s = sp(t)
				local plr = t.needCharacter()
				local R = t.Config.SET_PIECES.RACCOON
				local was = R.SPEED
				R.SPEED = 6   -- the claim is "the same pace both ways", at any pace
				t.cleanup(function() R.SPEED = was end)
				t.startRun()
				t.fortuneLand("RACCOON")
				local rec = t.waitFor(function() return s.raccoonRec end, 3, "the row sent nobody")
				t.eq(rec.victim, plr.Name, "the victim")
				t.waitFor(function() return rec.state == "sitting" end, 60, "he never sat down (" .. tostring(rec.state) .. ")")
				local m = rec.model
				t.log(("seat clear: %s, bottom %.3f, seat %.3f"):format(tostring(rec.seatClear), t.geo.minY(m), rec.sitAt.Position.Y))
				t.near(t.geo.minY(m), rec.sitAt.Position.Y, 0.12, "on the desktop")
				-- integration pass: he never sits through a monitor / keyboard
				t.eq(rec.seatClear, true, "sat on a desktop with no clear patch")
				local bcf, bsize = m:GetBoundingBox()
				local params = OverlapParams.new()
				params.FilterType = Enum.RaycastFilterType.Include
				params.FilterDescendantsInstances = { workspace:FindFirstChild("BrokeStreet_Map") }
				local floorY = t.geo.minY(m)
				local clips = {}
				for _, hit in ipairs(workspace:GetPartBoundsInBox(bcf, bsize - Vector3.new(0.05, 0.05, 0.05), params)) do
					local c, z = hit.CFrame, hit.Size
					local top = hit.Position.Y + 0.5 * (math.abs(c.RightVector.Y) * z.X + math.abs(c.UpVector.Y) * z.Y + math.abs(c.LookVector.Y) * z.Z)
					if hit.Transparency < 0.95 and top > floorY + 0.06 and not hit:IsDescendantOf(m) then
						table.insert(clips, hit:GetFullName())
					end
				end
				t.log(("desk %s, scale %.2f, %d parts inside him"):format(tostring(rec.desk and rec.desk.Name), rec.scale or 1, #clips))
				t.eq(#clips, 0, "the raccoon is inside " .. tostring(clips[1]))
				t.assert(m:FindFirstChild("RCN_Shoo", true), "no SHOO prompt")
				local mark = os.clock()
				t.assert(s:shooRaccoon(plr), "shoo")
				t.eq(rec.state, "leaving", "state after SHOO")
				t.waitFor(function() return bannerSince(s.bannerLog, "SETPIECE_RACCOON_SHOO", mark) end, 8, "no banner for the shoo")
				s:shooRaccoon(plr)
				local toast = s.toastLog and s.toastLog[#s.toastLog]
				t.eq(toast and toast.text, "HE HAS NOT SPED UP.", "the second SHOO")
				t.waitFor(function() return rec.state == "gone" end, 60, "he never left")
				t.log("speeds: " .. table.concat((function()
					local o = {}
					for _, v in ipairs(rec.speeds) do table.insert(o, ("%.2f"):format(v)) end
					return o
				end)(), ", "))
				t.assert(#rec.speeds >= 2, "fewer than two legs measured")
				for _, v in ipairs(rec.speeds) do
					t.near(v, R.SPEED, R.SPEED * 0.2, "a leg's pace")
				end
			end,
		},
		{
			name = "things to say: a flipchart that turns its pages, a mentor, interns, packed up after",
			slow = true,
			timeout = 90,
			run = function(t)
				local s = sp(t)
				t.needCharacter()
				local T = t.Config.SET_PIECES.THINGS_TO_SAY
				local wasS, wasP = T.SECONDS, T.PAGE
				T.SECONDS, T.PAGE = 16, 4
				t.cleanup(function() T.SECONDS, T.PAGE = wasS, wasP end)
				t.startRun()
				t.fortuneLand("THINGS_TO_SAY")
				local rec = t.waitFor(function() return s.mentorRec end, 3, "the row set nothing up")
				local chart = rec.chart
				t.assert(chart and chart.Parent, "no flipchart")
				t.near(t.geo.minY(chart), 0, 0.12, "the easel stands on the floor")
				local hits = t.geo.overlaps(chart, nil, 0.08)
				t.assert(#hits == 0, "the flipchart intersects: " .. table.concat(hits, "; "))
				t.waitFor(function() return rec.mentor ~= nil and #rec.interns >= T.INTERNS end, 20, "the mentor and his interns never arrived")
				-- W3 (playtest 2026-10-03): he stood half inside his easel. Beside
				-- it now, clear of it, facing his interns.
				local mentor = rec.mentor
				local spotW = rec.frame * CFrame.new(2.9, 0, 2.2)
				-- arrived AND stopped (a walk passing the spot is not standing there)
				local last, since = nil, os.clock()
				t.waitFor(function()
					if not mentor.Parent then return false end
					local p = mentor:GetPivot().Position
					if last == nil or (p - last).Magnitude > 0.05 then
						last, since = p, os.clock()
						return false
					end
					return os.clock() - since > 0.6 and t.geo.flat(p, spotW.Position) < 1.5
				end, 25, "the mentor never got to his place beside the easel")
				t.wait(1)
				local inc = OverlapParams.new()
				inc.FilterType = Enum.RaycastFilterType.Include
				inc.FilterDescendantsInstances = { chart }
				local touching = {}
				for _, p in ipairs(t.geo.parts(mentor)) do
					if p.Transparency < 1 then
						local size = Vector3.new(math.max(p.Size.X - 0.1, 0.02), math.max(p.Size.Y - 0.1, 0.02), math.max(p.Size.Z - 0.1, 0.02))
						for _, hit in ipairs(workspace:GetPartBoundsInBox(p.CFrame, size, inc)) do
							table.insert(touching, p.Name .. "/" .. hit.Name)
						end
					end
				end
				t.assert(#touching == 0, "the mentor is inside his easel: " .. table.concat(touching, "; "))
				local cfm, sizem = mentor:GetBoundingBox()
				local cfc, sizec = chart:GetBoundingBox()
				local gap = t.geo.flat(cfm.Position, cfc.Position) - (sizem.X / 2 + sizec.X / 2)
				t.log(("mentor beside the easel: %.2f studs between their boxes (flat)"):format(gap))
				-- B12: and once his interns have stopped too (he turns as they
				-- arrive; measured mid-walk the centroid is still moving)
				local lastI, sinceI = nil, os.clock()
				t.waitFor(function()
					local sum = Vector3.zero
					for _, m in ipairs(rec.interns) do sum += m:GetPivot().Position end
					if lastI == nil or (sum - lastI).Magnitude > 0.1 then
						lastI, sinceI = sum, os.clock()
						return false
					end
					return os.clock() - sinceI > 0.8
				end, 15, "the interns never stood still")
				local mid = Vector3.zero
				for _, m in ipairs(rec.interns) do mid += m:GetPivot().Position end
				mid /= math.max(#rec.interns, 1)
				-- B12: from where he stands (his pivot), not his bounding box's
				-- centre, which his gesturing arm pulls sideways
				local here = mentor:GetPivot().Position
				local to = Vector3.new(mid.X, 0, mid.Z) - Vector3.new(here.X, 0, here.Z)
				local look = mentor:GetPivot().LookVector
				local dot = Vector3.new(look.X, 0, look.Z).Unit:Dot(to.Unit)
				t.log(("mentor faces the interns: dot %.2f"):format(dot))
				-- B12 (2026-10-04): he turns to where they really stand; 0.9, not 0.7
				t.assert(dot > 0.9, "the mentor is not facing his interns")
				t.waitFor(function() return rec.pagesShown >= 3 end, 14, "the pages did not turn")
				t.log("pages: " .. table.concat(rec.heads, " | "))
				t.assert(rec.heads[1] ~= rec.heads[2], "page 2 is page 1")
				-- every page fits the pad (100 px per stud, 2.5 x 3.1 studs)
				for i = 1, #T.PAGES do
					rec.ui.head.Text = T.PAGES[i][1]
					local ok, why = fits(rec.ui.head, 250 * 0.88, 310 * 0.24)
					t.assert(ok, "header does not fit: " .. T.PAGES[i][1] .. " " .. why)
					for k = 1, 3 do
						rec.ui.lines[k].Text = ("%d.  %s"):format(k, T.PAGES[i][k + 1])
						local ok2, why2 = fits(rec.ui.lines[k], 250 * 0.88, 310 * 0.18)
						t.assert(ok2, "line does not fit: " .. rec.ui.lines[k].Text .. " " .. why2)
					end
				end
				t.waitFor(function() return rec.gone end, 45, "the mentor never packed up")
				t.eq(chart.Parent, nil, "the flipchart is still up")
			end,
		},
		{
			-- OCT6 F2: full-size pumpkins (the floor beside a full desk), an
			-- adult-height ghost, in your camera's side of you
			name = "spooky season: pumpkins you can see (desk or floor beside it), a ghost behind you, gone after",
			slow = true,
			timeout = 90,
			run = function(t)
				local s = sp(t)
				local plr = t.needCharacter()
				local S = t.Config.SET_PIECES.SPOOKY
				local wasS, wasL = S.SECONDS, S.LINGER
				S.SECONDS, S.LINGER = 20, 2
				t.cleanup(function() S.SECONDS, S.LINGER = wasS, wasL end)
				t.startRun()
				t.fortuneLand("SPOOKY_SEASON")
				local rec = t.waitFor(function() return s.spookyRec end, 3, "the row did nothing")
				local want = math.min(S.PUMPKINS, #s:_desks())
				t.log(("pumpkins %d (desk %d, floor %d) of %d wanted"):format(#rec.pumpkins, rec.onDesk or -1, rec.onFloor or -1, want))
				t.assert(#rec.pumpkins >= math.min(want, 4), ("only %d pumpkins (want %d): the desks were full and the floor fallback failed"):format(#rec.pumpkins, want))
				for _, pk in ipairs(rec.pumpkins) do
					local on = pk:GetAttribute("SpookyOn")
					if on == "floor" then
						t.assert(math.abs(t.geo.minY(pk)) < 0.3, ("a floor pumpkin is not on the floor (%.2f)"):format(t.geo.minY(pk)))
					else
						t.assert(t.geo.minY(pk) > 1.5, ("a desk pumpkin is not on a desk (%.2f)"):format(t.geo.minY(pk)))
					end
					local _, size = pk:GetBoundingBox()
					-- a desk pumpkin may be at MIN_DESK_SCALE 0.8 (0.93 wide, measured 2026-10-06)
					local minW = if on == "floor" then 0.95 else 0.9
					t.assert(math.max(size.X, size.Z) >= minW, ("a pumpkin too small to see: %.2f wide"):format(math.max(size.X, size.Z)))
					local hits = t.geo.overlaps(pk, nil, 0.06)
					t.assert(#hits == 0, "a pumpkin intersects: " .. table.concat(hits, "; "))
				end
				local fx = false
				for _, e in ipairs(s.fxLog) do if e.kind == "spooky" then fx = true end end
				t.assert(fx, "no orange wash sent")
				t.waitFor(function() return rec.ghost ~= nil end, 10, "no ghost")
				t.assert(rec.ghost:FindFirstChild("GHO_Cap"), "the ghost has no sheet")
				local _, gsize = rec.ghost:GetBoundingBox()
				t.log(("ghost %s, %.2f tall"):format(tostring(rec.ghostTemplate), gsize.Y))
				t.assert(gsize.Y >= 4.5, ("the ghost is knee-high (%.2f): nobody sees him"):format(gsize.Y))
				local head = rec.ghost:FindFirstChild("Head")
				t.assert(head and head.Transparency == 1, "the intern shows under the sheet")
				t.waitFor(function() return table.find(rec.stoodBehind, plr.Name) ~= nil end, 30, "the ghost never stood behind you")
				t.log(("stood %.2f studs behind %s"):format(rec.behindDist[1], rec.stoodBehind[1]))
				t.assert(rec.behindDist[1] <= 3.6, "he stood too far away to count")
				t.waitFor(function()
					for _, pk in ipairs(rec.pumpkins) do if pk.Parent then return false end end
					return true
				end, S.SECONDS + 4, "the pumpkins stayed up")
				t.bell()
				t.eq(rec.ghost.Parent, nil, "the ghost survived the bell")
			end,
		},
		{
			-- OCT6 F2: an error in the ghost used to leave spookyRec "running"
			-- for the rest of the day, refusing every later SPOOKY SEASON (the
			-- PLAYTEST row said "Refused" and nothing happened)
			name = "spooky season (OCT6 F2): a ghost that errors does not block the next one",
			slow = true,
			timeout = 40,
			run = function(t)
				local s = sp(t)
				t.needCharacter()
				local S = t.Config.SET_PIECES.SPOOKY
				local wasS = S.SECONDS
				S.SECONDS = 6
				t.cleanup(function() S.SECONDS = wasS end)
				t.startRun()
				local own = rawget(s, "_visitor")
				s._visitor = function() error("TEST: the ghost broke") end
				t.cleanup(function() s._visitor = own end)
				t.assert(s:spookySeason(), "the first one refused")
				local rec = s.spookyRec
				t.waitFor(function() return rec.gone end, 3, "the broken ghost left the record running")
				t.assert(rec.ghostError and rec.ghostError:find("TEST"), "the error was not recorded")
				s._visitor = own
				t.assert(s:spookySeason(), "the next SPOOKY SEASON was refused after a broken one")
				t.waitFor(function() return s.spookyRec.ghost ~= nil end, 10, "the second one has no ghost")
				t.bell()
			end,
		},
		{
			name = "what I looked like when: the worst close today goes on the TV",
			run = function(t)
				local s = sp(t)
				local plr = t.needCharacter()
				t.startRun()
				t.svc.round.dayTrades = {
					{ who = plr.Name, net = 900, asset = "GOLD", leverage = 5, side = 1 },
					{ who = plr.Name, net = -4200, asset = "BTC", leverage = 25, side = 1 },
					{ who = plr.Name, net = -300, asset = "OIL", leverage = 10, side = -1 },
				}
				local mark = os.clock()
				t.fortuneLand("THROWBACK")
				local rec = t.waitFor(function() return s.throwbackRec and s.throwbackRec.at >= mark and s.throwbackRec end, 3, "nothing on the TV")
				t.eq(rec.victim, plr.Name, "who")
				t.eq(rec.caption, "I went 25x long on BTC and lost $4,200.", "caption")
				local sent = false
				for _, e in ipairs(s.fxLog) do if e.kind == "throwback" and e.at >= mark then sent = true end end
				t.assert(sent, "no throwback packet to the TVs")
				local b = t.waitFor(function() return bannerSince(s.bannerLog, "SETPIECE_THROWBACK", mark) end, 8, "no banner")
				t.log(b.text .. " / " .. rec.caption)
				t.eq(s:_throwbackCaption(plr.Name, {}), "I said I would only watch today.", "no trades")
				t.eq(s:_throwbackCaption(plr.Name, { { who = plr.Name, net = -100, asset = "BNN", leverage = 50, side = -1, liquidated = true } }),
					"I went 50x short on BNN and they took it off me.", "liquidated")
				t.eq(s:_throwbackCaption(plr.Name, { { who = plr.Name, net = 12500, asset = "STONK" } }),
					"I made $12,500 on STONK and told everybody.", "only a win")
			end,
		},
		{
			name = "polyester rally: up nine percent, then it gives back more than it made",
			slow = true,
			timeout = 50,
			run = function(t)
				local ev = t.needService("events")
				t.startRun()
				local got = recordShocks(t, ev, "_shockHandler")
				t.assert(ev:fireNow("POLYESTER_RALLY"), "fireNow refused")
				local asset
				t.waitFor(function()
					for k in pairs(got) do if k ~= "_peak" then asset = k return true end end
					return false
				end, 10, "no shocks")
				t.waitFor(function() return table.find(ev:activeIds(), "POLYESTER_RALLY") == nil and got[asset] < 0 end, 25, "it never finished")
				t.log(("%s: peak %+.4f, end %+.4f"):format(asset, got._peak[asset], got[asset]))
				t.near(got._peak[asset], 0.09, 0.002, "the peak")
				t.near(got[asset], 0.09 - 0.09 * 1.4, 0.002, "where it ends")
				local n = 0
				for k in pairs(got) do if k ~= "_peak" then n += 1 end end
				t.eq(n, 1, "one ticker")
			end,
		},
		{
			name = "costume season: bananacorp only, up ten, keeps seven, and the copy says bananas",
			slow = true,
			timeout = 50,
			run = function(t)
				local ev = t.needService("events")
				t.startRun()
				local got = recordShocks(t, ev, "_shockHandler")
				t.assert(ev:fireNow("COSTUME_SEASON"), "fireNow refused")
				t.waitFor(function() return got.BNN ~= nil end, 10, "no BNN shock")
				t.waitFor(function() return table.find(ev:activeIds(), "COSTUME_SEASON") == nil and got._peak.BNN > 0.099 end, 35, "it never finished")
				t.near(got._peak.BNN, 0.10, 0.002, "the peak")
				t.near(got.BNN, 0.07, 0.002, "what it keeps")
				for k in pairs(got) do t.assert(k == "BNN" or k == "_peak", "it moved " .. k) end
				local def
				for _, e in ipairs(t.Config.EVENTS) do if e.id == "COSTUME_SEASON" then def = e end end
				t.eq(ev:_copy(def, "land", { "BNN" }), "EVERYBODY IS GOING AS A BANANA. BNN IS SOLD OUT", "land copy")
			end,
		},
		{
			name = "text from A: a ticker and a direction, the move follows A's luck, and the bull makes A luckier",
			slow = true,
			timeout = 60,
			run = function(t)
				local f = t.needService("fortune")
				local T = t.Config.TEXT_FROM_A
				local was = T.DELAY
				T.DELAY = 2
				t.cleanup(function() T.DELAY = was end)
				t.startRun()
				local got = recordShocks(t, f, "shockHandler")
				f.bullRubbed = false
				local land = t.fortuneLand("TEXT_FROM_A")
				t.log(land.text .. " / " .. tostring(land.blurb))
				t.assert(string.match(land.text, '^"%u+ IS GOING [UPDOWN]+%. %-A"$'), "headline: " .. land.text)
				t.eq(land.tint, "warn", "tint")
				local tip = f.lastTip
				t.eq(tip.chance, T.RIGHT_CHANCE, "A's chance, bull not rubbed")
				t.waitFor(function() return tip.landed end, 6, "the tip never played out")
				-- W2: the shock is MOVE / newsSensitivity, so the market moves MOVE
				local sens = 1
				for _, a in ipairs(t.Config.ASSETS) do if a.id == tip.asset then sens = a.newsSensitivity or 1 end end
				local want = (if tip.up == tip.right then 1 else -1) * T.MOVE / math.max(sens, 0.05)
				t.near(got[tip.asset] or 0, want, 1e-6, "the move")
				local fin = t.waitEvent("FORTUNE_TEXT_FROM_A", "end", 3)
				t.log(fin.text .. " / " .. fin.blurb)
				t.assert(fin.text:find(if tip.right then "A WAS RIGHT" else "A WAS WRONG", 1, true), "the end beat: " .. fin.text)
				-- rub the bull: A is luckier
				f.bullRubbed = true
				t.cleanup(function() f.bullRubbed = false end)
				t.fortuneLand("TEXT_FROM_A")
				t.eq(f.lastTip.chance, T.BULL_RIGHT_CHANCE, "A's chance, bull rubbed")
			end,
		},
		{
			-- playtest 2026-10-03 (W2): "might not work, I can't tell". The
			-- packets now carry the ticker for the phone's texts, and the move
			-- is measured where it lands: the named asset's queued news ramp
			-- in the real market model, nobody else's.
			name = "text from A: the phone packets name the ticker, and the move lands on that ticker in the market",
			slow = true,
			timeout = 60,
			run = function(t)
				local f = t.needService("fortune")
				local market = t.needService("market")
				local T = t.Config.TEXT_FROM_A
				local was = T.DELAY
				T.DELAY = 2
				t.cleanup(function() T.DELAY = was end)
				t.startRun()
				f.bullRubbed = false
				local land = t.fortuneLand("TEXT_FROM_A")
				local tip = f.lastTip
				t.assert(type(land.tip) == "table", "the land packet carries no tip for the phone")
				t.eq(land.tip.asset, tip.asset, "the land packet's ticker")
				t.eq(land.tip.up, tip.up, "the land packet's direction")
				t.eq(land.tip.right, nil, "the land packet must not say whether A is right")
				local idx = market:indexOf(tip.asset)
				t.assert(idx, "no such asset " .. tostring(tip.asset))
				local before = {}
				for i, s in ipairs(market.model.state) do before[i] = #s.newsRamps end
				t.waitFor(function() return tip.landed end, 6, "the tip never played out")
				-- MOVE on any ticker: Fortune divides the newsSensitivity back out
				local want = tip.moved * T.MOVE
				local ramp = nil
				for _, r in ipairs(market.model.state[idx].newsRamps) do
					if math.abs(r.rate) > 0 and math.sign(r.rate) == math.sign(want) then ramp = r end
				end
				local NEWS_RAMP = 14   -- MarketModel's T.NEWS_RAMP
				t.assert(ramp == nil or math.abs(ramp.rate * NEWS_RAMP - want) < 0.002,
					("the move is not MOVE: %.4f"):format(if ramp then ramp.rate * NEWS_RAMP else 0))
				t.assert(ramp, ("no %s news ramp on %s"):format(if want > 0 then "up" else "down", tip.asset))
				t.log(("%s: A said %s, A was %s, ramp rate %.5f/s (want total %.4f)"):format(tip.asset,
					if tip.up then "UP" else "DOWN", if tip.right then "right" else "wrong", ramp.rate, want))
				local others = 0
				for i, s in ipairs(market.model.state) do
					if i ~= idx and #s.newsRamps > before[i] then others += 1 end
				end
				t.eq(others, 0, "another asset got a news ramp at the same time")
				local fin = t.waitEvent("FORTUNE_TEXT_FROM_A", "end", 3)
				t.assert(type(fin.tip) == "table", "the end packet carries no tip for the phone")
				t.eq(fin.tip.asset, tip.asset, "the end packet's ticker")
				t.near(fin.tip.pct, want, 1e-9, "the end packet's move")
				t.eq(fin.tip.right, tip.right, "the end packet's verdict")
			end,
		},
		{
			name = "the edit: you stand still, the panels cut, lasers, and your legs come back",
			slow = true,
			timeout = 40,
			run = function(t)
				t.needStudio("Stunts:devFire")
				local st = t.needService("stunts")
				local plr, _, root, hum = t.needCharacter()
				local E = t.Config.STUNTS.FLEX.THE_EDIT
				local was = E.SECONDS
				E.SECONDS = 5
				t.cleanup(function() E.SECONDS = was end)
				local walk = hum.WalkSpeed
				t.startRun()
				t.eq(st:devFire(plr.Name, "THE_EDIT", nil, false), "fired THE_EDIT for " .. plr.Name, "devFire")
				local rec = st.edits[plr.Name]
				t.assert(rec, "no edit")
				t.eq(hum.WalkSpeed, 0, "you are not standing still")
				t.eq(#rec.panels, E.PANELS, "panels")
				for _, p in ipairs(rec.panels) do
					local toYou = (root.Position - p.part.Position) * Vector3.new(1, 0, 1)
					t.assert(p.part.CFrame.LookVector:Dot(toYou.Unit) > 0.8, "a panel does not face you")
					t.assert(toYou.Magnitude > 3, "a panel is in your face")
				end
				t.assert(rec.show and #rec.show.beams > 0, "no lasers")
				t.waitFor(function() return rec.cuts >= 8 end, 4, "the panels are not cutting")
				t.log(("cuts after a few seconds: %d"):format(rec.cuts))
				t.waitFor(function() return st.edits[plr.Name] == nil end, E.SECONDS + 3, "the edit never ended")
				t.eq(hum.WalkSpeed, walk, "your legs did not come back")
				t.eq(rec.model.Parent, nil, "the wall is still up")
				-- and the bell gives them back too
				t.eq(st:devFire(plr.Name, "THE_EDIT", nil, false), "fired THE_EDIT for " .. plr.Name, "again")
				t.bell()
				t.eq(hum.WalkSpeed, walk, "the bell did not give your legs back")
			end,
		},
		{
			-- W4 (2026-10-03 playtest): the owner's avatar is a big furry cat.
			-- Shades fitted to stand-in heads: a plain one, a big wide one, and
			-- a big one with a fur ruff (Hair accessory) and a snout.
			name = "the glow up's shades fit any head: plain, big, furry with a snout",
			run = function(t)
				local HeadFit = require(game:GetService("ReplicatedStorage").Shared.HeadFit)
				local out = {}
				for _, spec in ipairs({
					{ "plain", Vector3.new(1.2, 1.2, 1.2), false },
					{ "big", Vector3.new(2.6, 2.2, 2.3), false },
					{ "furry", Vector3.new(2.4, 2.3, 2.2), true },
					-- B8 (2026-10-04): a long snout (a Face accessory) at eye level
					{ "snout", Vector3.new(1.5, 1.5, 1.5), "snout" },
				}) do
					local rig = Instance.new("Model")
					rig.Name = "W4_Head_" .. spec[1]
					local head = Instance.new("Part")
					head.Name = "Head"
					head.Shape = if spec[1] == "plain" then Enum.PartType.Ball else Enum.PartType.Block
					head.Size = spec[2]
					head.Anchored = true
					head.CanCollide = false
					head.CanQuery = false
					head.CFrame = CFrame.new(0, 900, 0) * CFrame.Angles(0, math.rad(37), 0)
					head.Parent = rig
					local fa = Instance.new("Attachment")
					fa.Name = "FaceFrontAttachment"
					fa.Position = Vector3.new(0, 0, -head.Size.Z / 2)
					fa.Parent = head
					local function accessory(kind: Enum.AccessoryType, shape: Enum.PartType, size: Vector3, at: CFrame)
						local acc = Instance.new("Accessory")
						acc.AccessoryType = kind
						local h = Instance.new("Part")
						h.Name = "Handle"
						h.Shape = shape
						h.Size = size
						h.Anchored = true
						h.CanCollide = false
						h.CanQuery = false
						h.CFrame = head.CFrame * at
						h.Parent = acc
						acc.Parent = rig
					end
					if spec[3] == "snout" then
						accessory(Enum.AccessoryType.Face, Enum.PartType.Block, Vector3.new(0.55, 0.5, 1.6),
							CFrame.new(0, 0.05, -head.Size.Z / 2 - 0.65))
					elseif spec[3] then
						-- a fur ruff bulging past the head's sides, and a snout below the eyes
						accessory(Enum.AccessoryType.Hair, Enum.PartType.Ball, Vector3.one * (head.Size.X * 1.1), CFrame.new(0, 0.1, 0.5))
						accessory(Enum.AccessoryType.Face, Enum.PartType.Block, Vector3.new(0.9, 0.5, 0.6),
							CFrame.new(0, -0.3, -head.Size.Z / 2 - 0.2))
						-- and a hat (cat ears) that the shades must ignore
						accessory(Enum.AccessoryType.Hat, Enum.PartType.Block, Vector3.new(head.Size.X * 1.6, 0.6, 0.6),
							CFrame.new(0, head.Size.Y * 0.2, 0))
					end
					rig.Parent = workspace
					t.cleanup(function() rig:Destroy() end)
					local holder = Instance.new("Model")
					holder.Name = "W4_Shades"
					holder.Parent = rig
					local res = HeadFit.shades(head, holder, "GLW_Lens", "GLW_Frame")
					t.assert(res and #res.lenses == 2, spec[1] .. ": no shades")
					table.insert(out, ("%s %s; lens plane %.2f in front of the eye line%s"):format(spec[1], W4_shadesFit(t, head, holder),
						res.frame.eyeLine - res.frame.z, if res.frame.clamped then " (clamped)" else ""))
					if spec[3] == "snout" then t.eq(res.frame.clamped, true, "the snout did not clamp the lens plane") end
					-- OCT6 F3a (image 10, "too circular — more mog"): angular
					-- wayfarers, a thick dark frame, gold only as trim
					t.eq(res.frame.style, "wayfarer", spec[1] .. ": not the wayfarer")
					t.assert(res.frame.lensW > res.frame.lensH * 1.3, spec[1] .. ": the lenses are not wider than tall")
					t.assert(res.frame.rim >= 0.05, spec[1] .. ": the frame is thin")
					local tips, round = 0, 0
					for _, d in ipairs(holder:GetDescendants()) do
						if d:IsA("WedgePart") and d.Name == "GLW_LensTip" then tips += 1 end
						if d:IsA("Part") and (d.Name == "GLW_Lens" or d.Name == "GLW_Frame") and d.Shape ~= Enum.PartType.Block then
							round += 1
						end
						if d:IsA("BasePart") and d.Name == "GLW_Frame" then
							t.assert(d.Color.R < 0.15 and d.Color.G < 0.15 and d.Color.B < 0.15, spec[1] .. ": a frame bar is not black")
						end
					end
					t.eq(tips, 2, spec[1] .. ": the lenses are not trapezoids")
					t.eq(round, 0, spec[1] .. ": a round lens or frame piece")
					-- the welds hold them on the head
					for _, p in ipairs(res.parts) do
						local w = p:FindFirstChildOfClass("Weld")
						t.assert(w and w.Part0 == head, spec[1] .. ": a piece is not welded to the head")
					end
				end
				t.log(table.concat(out, "\n"))
			end,
		},
		{
			name = "the glow up: shades on your face, a fan intern in front of you, gone after",
			slow = true,
			timeout = 40,
			run = function(t)
				t.needStudio("Stunts:devFire")
				local st = t.needService("stunts")
				local plr, char, root = t.needCharacter()
				local G = t.Config.STUNTS.FLEX.GLOW_UP
				local was = G.SECONDS
				G.SECONDS = 6
				t.cleanup(function() G.SECONDS = was end)
				t.startRun()
				t.eq(st:devFire(plr.Name, "GLOW_UP", nil, false), "fired GLOW_UP for " .. plr.Name, "devFire")
				local rec = st.glows[plr.Name]
				t.assert(rec, "no glow up")
				local head = char:FindFirstChild("Head")
				local lensLocal = head.CFrame:PointToObjectSpace(rec.lens.Position)
				t.log(("lens at head-local (%.2f, %.2f, %.2f)"):format(lensLocal.X, lensLocal.Y, lensLocal.Z))
				-- W4 (2026-10-03 playtest, image 7): fitted from the measured head
				local fit = W4_shadesFit(t, head, rec.model)
				t.log(fit)
				t.assert(rec.rig and rec.rig.model.Parent, "no fan intern")
				t.assert(rec.fan, "the intern has no fan")
				t.wait(1)
				t.log(("fan intern %.2f studs away"):format(rec.lastDist or -1))
				t.near(rec.lastDist or 0, G.FAN_AHEAD, 0.7, "the fan intern's distance")
				local ahead = (rec.rig.root.Position - root.Position) * Vector3.new(1, 0, 1)
				t.assert(root.CFrame.LookVector:Dot(ahead.Unit) > 0.7, "the fan intern is not in front of you")
				t.assert(rec.show.host.Position.Y > root.Position.Y + 4, "the lasers are not above you")
				t.waitFor(function() return st.glows[plr.Name] == nil end, G.SECONDS + 3, "the glow up never ended")
				t.eq(rec.model.Parent, nil, "the shades are still on")
				t.eq(rec.rig.model.Parent, nil, "the fan intern is still here")
			end,
		},
	},
}
