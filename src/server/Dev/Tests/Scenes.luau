--!nonstrict
--[[
	Scenes — the colour scenes, measured.

	Rewritten 2026-09-29 after the owner's review, which reworked most of them:
	the pool party floods the floor, the chimp roams and wrecks it, Gerald is
	carried out, the trousers come off visibly, and there is a chimp band plus
	three new ones. The tests for behaviour that no longer exists (six fixed
	pool spots, a 52-stud chimp corridor in two seconds, the fish being eaten)
	are gone; what replaced them measures the new behaviour the same way —
	positions, counts, distances, and what the bell leaves behind.

	Every scene is started through fortune:trigger(id) and its LAND beat
	wherever it can be, so what is under test is the whole path a rolled event
	takes: Fortune's telegraph, the announcement, Main's onEvent wiring into
	SetPieces, and the scene itself. Scene methods are called directly only
	where a test needs a short timer (the drains, the tie).

	The four new colour rows (CHIMP_BAND, BULL_SITTER, SPRINKLER, LOW_GRAVITY)
	live in Config via merge2/scenes.md; until they are merged their tests SKIP
	rather than fail.

	  pool party   water out of the bathroom doorway (back edge on the wall
	               face z = 13, at least the doorway wide), >= 4 puddles, every
	               water part flat and low and intersecting nothing, >= 3 pool
	               items each standing in a puddle; drains on its timer and at
	               the bell
	  sunglasses   lens back face 0.05–0.25 studs in front of the head
	  chimp        > 40 studs of glide, pivot on the floor, >= 2 things knocked
	               over, never inside a desk, >= 1 banana peel; the bell takes
	               the peels and puts every target back
	  tie          the tie never drifts off the chest (measured 0.00 before)
	  goldfish     bowl on DSK_Top, bigger, GERALD / EMPLOYEE OF THE MONTH on
	               it; the intern carries it (bowl bottom on his head) at least
	               6 studs and into the lift; the banner fires
	  band         >= 3 chimps on the floor at once, trumpet / snare /
	               sousaphone each on a chimp, shakos on heads, no collisions,
	               no desks; all back in the lift
	  trousers     Pants AND layered legwear gone, the owner's heart boxers on
	               (layered, via HumanoidDescription) or the part-built
	               fallback welded on; banner names the victim; everything
	               back at the bell
	  bull sitter  an intern sits ON the bull (a ray from him hits it) and
	               stays; the bell takes him
	  sprinkler    one sprinkler, over a desk top, below the ceiling; gone on
	               its timer and at the bell
	  low gravity  the packet goes out with a sane factor; the bell clears it
	  interns      >= 1 target disturbed; the bell puts every one back to
	               exactly its home (measured 0.000); day two re-arms
]]

local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Names = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Names"))

local POOL = { "UMB_Parasol", "LNG_Lounger", "FLM_Flamingo", "RNG_RingFloat", "BAL_BeachBall", "COO_Cooler" }
local BAND_PROPS = { "TPT_Trumpet", "SNR_SnareDrum", "SOU_Sousaphone" }
local WATER_TAG = "BS_Water"
local HEART_BOXERS = 86889724419514   -- the owner's "Heart boxers" (SetPieces HEART_BOXERS)
local LEG_PARTS = {
	LeftUpperLeg = true, LeftLowerLeg = true, RightUpperLeg = true, RightLowerLeg = true,
	["Left Leg"] = true, ["Right Leg"] = true,
}

local function sp(t)
	return t.needService("setPieces")
end

local function stageOne(t, name)
	return t.geo.stageNamed(name)[1]
end

local function waterParts(t)
	local out = {}
	for _, c in ipairs(t.geo.stage()) do
		if c:IsA("BasePart") and CollectionService:HasTag(c, WATER_TAG) then table.insert(out, c) end
	end
	return out
end

-- The four new rows are Config appends the lead merges; skip until they are.
local function needRow(t, id)
	for _, e in ipairs(t.Config.COLOUR_EVENTS or {}) do
		if e.id == id then return e end
	end
	t.skip("Config.COLOUR_EVENTS has no " .. id .. " row yet (merge2/scenes.md)")
end

-- How far a CFrame is from another: position studs plus rotation, as one
-- number (radians count as studs — both are ~0 when it is right).
local function cfDelta(a: CFrame, b: CFrame): number
	local dp = (a.Position - b.Position).Magnitude
	local _, angle = (a:ToObjectSpace(b)):ToAxisAngle()
	return dp + math.abs(angle)
end

local function worstDisplacement(targets)
	local worst, which = 0, nil
	for _, tg in ipairs(targets) do
		if tg.model.Parent then
			local d = cfDelta(tg.model:GetPivot(), tg.home)
			if d > worst then worst, which = d, tg end
		end
	end
	return worst, which
end

local function disturbedCount(targets, tol)
	local n = 0
	for _, tg in ipairs(targets) do
		if tg.model.Parent and cfDelta(tg.model:GetPivot(), tg.home) > (tol or 0.01) then n += 1 end
	end
	return n
end

-- Put every chaos target home, so a test measures from a clean office.
local function tidy(t, targets)
	local already = disturbedCount(targets, 0.001)
	if already > 0 then
		t.log(already .. " target(s) were already off their home BEFORE this test — put back")
	end
	for _, tg in ipairs(targets) do
		if tg.model.Parent then tg.model:PivotTo(tg.home) end
		tg.done = false
	end
end

local function desks()
	local map = workspace:FindFirstChild("BrokeStreet_Map")
	local out = {}
	for _, d in ipairs(map and map:GetDescendants() or {}) do
		if d:IsA("Model") and d.Name == "DSK_Desk" then table.insert(out, d) end
	end
	return out
end

-- Desk parts inside `model`'s bounding box, shrunk by `inset` on every face.
local function deskHits(model, inset)
	local list = desks()
	if #list == 0 then return {} end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = list
	local cf, size = model:GetBoundingBox()
	local pad = inset or 0.2
	local shrunk = Vector3.new(math.max(size.X - 2 * pad, 0.05), math.max(size.Y - 2 * pad, 0.05), math.max(size.Z - 2 * pad, 0.05))
	local out = {}
	for _, hit in ipairs(workspace:GetPartBoundsInBox(cf, shrunk, params)) do
		if not (hit.Transparency >= 1 and not hit.CanCollide) then
			table.insert(out, hit:GetFullName())
		end
	end
	return out
end

-- The intern that is NOT one of the swarm: the goldfish's, the chair's, the bull's.
local function soloIntern(s)
	for _, m in ipairs(s.actors or {}) do
		if m.Parent and m.Name == "INT_Intern" and not table.find(s.internsOut or {}, m) then
			return m
		end
	end
	return nil
end

local function bannerSince(s, id, since)
	for _, e in ipairs(s.bannerLog or {}) do
		if e.id == id and e.at >= since then return e end
	end
	return nil
end

local function texts(inst)
	local out = {}
	for _, d in ipairs(inst:GetDescendants()) do
		if d:IsA("TextLabel") and d.Text ~= "" then table.insert(out, d.Text) end
	end
	return out
end

local function colourNear(a: Color3, b: Color3): boolean
	return math.abs(a.R - b.R) < 0.01 and math.abs(a.G - b.G) < 0.01 and math.abs(a.B - b.B) < 0.01
end

-- "rbxassetid://123" and "http://www.roblox.com/asset/?id=123" are the same asset
local function assetDigits(s: string?): string?
	return if s then s:match("(%d+)%D*$") else nil
end

local function lastRun(s)
	return (s.chimpRuns or {})[#(s.chimpRuns or {})]
end

return {
	suite = "Scenes",
	order = 30,
	tests = {
		{
			name = "the pool party floods the floor from the bathroom doorway",
			slow = true,
			timeout = 60,
			run = function(t)
				local s = sp(t)
				t.startRun()
				t.fortuneLand("POOL_PARTY")
				local flood = t.waitFor(function() return s.flood end, 2, "poolParty() staged nothing")
				t.waitFor(function() return flood.done end, 20, "the flood never finished spreading")

				-- out of the doorway: back edge on the wall face, at least the doorway wide
				local sheet = stageOne(t, "WTR_Flood")
				t.assert(sheet, "no water came out of the bathroom doorway")
				local back = sheet.Position.Z + sheet.Size.Z / 2
				local x0, x1 = sheet.Position.X - sheet.Size.X / 2, sheet.Position.X + sheet.Size.X / 2
				t.log(("sheet %.1f x %.1f, x %.2f..%.2f, back edge z %.3f"):format(sheet.Size.X, sheet.Size.Z, x0, x1, back))
				t.near(back, 13, 0.1, "the flood's back edge vs the bathroom wall face")
				t.assert(x0 <= 38.5 and x1 >= 43.5, ("the flood (x %.2f..%.2f) is narrower than the doorway (38..44)"):format(x0, x1))
				t.assert(sheet.Size.Z >= 1.5, ("the flood never spread: %.2f studs deep"):format(sheet.Size.Z))

				-- every water part flat, low, see-through, walk-through, and clear of furniture
				local water = waterParts(t)
				t.assert(#water >= 5, "only " .. #water .. " water parts on the floor")
				local hits = {}
				for _, p in ipairs(water) do
					local bottom, top = t.geo.minY(p), t.geo.maxY(p)
					t.assert(bottom >= 0.02 and bottom <= 0.1, ("%s bottom at %.3f (want 0.05 above the floor)"):format(p.Name, bottom))
					t.assert(top - bottom <= 0.5, ("%s is %.2f studs thick"):format(p.Name, top - bottom))
					t.assert(p.Anchored and not p.CanCollide and p.Transparency >= 0.2, p.Name .. " is loose, solid or opaque")
					for _, h in ipairs(t.geo.overlaps(p, nil, 0.02)) do
						table.insert(hits, p.Name .. " x " .. h)
					end
				end
				t.assert(#hits == 0, "water intersects furniture: " .. table.concat(hits, "; "))

				-- 4-6 puddles, and a pool item standing IN one of them
				local puddles = t.geo.stageNamed("WTR_Puddle")
				t.assert(#puddles >= 4 and #puddles <= 6, #puddles .. " puddles (want 4-6)")
				local items, lines, propHits = 0, {}, {}
				for _, name in ipairs(POOL) do
					for _, m in ipairs(t.geo.stageNamed(name)) do
						items += 1
						local pos = m:GetPivot().Position
						local bottom = t.geo.minY(m)
						local inOne = false
						for _, q in ipairs(puddles) do
							if t.geo.flat(pos, q.Position) <= q.Size.Y / 2 + 0.1 then inOne = true end
						end
						table.insert(lines, ("%s %.3f %s"):format(name, bottom, if inOne then "in" else "OUT"))
						t.assert(math.abs(bottom) <= 0.05, ("%s is not on the floor: bottom %.3f"):format(name, bottom))
						t.assert(inOne, name .. " is not standing in a puddle")
						for _, h in ipairs(t.geo.overlaps(m, nil, 0.06)) do table.insert(propHits, name .. " x " .. h) end
						for _, p in ipairs(t.geo.parts(m)) do
							t.assert(p.Anchored and not p.CanCollide, name .. "." .. p.Name .. " is loose or solid")
						end
					end
				end
				t.log(("%d water parts, %d puddles, %d drips; items: %s"):format(#water, #puddles,
					#t.geo.stageNamed("WTR_Drip"), table.concat(lines, ", ")))
				t.assert(items >= 3, "only " .. items .. " pool items found a puddle to stand in")
				t.assert(#propHits == 0, "pool items intersect furniture: " .. table.concat(propHits, "; "))
				t.assert(stageOne(t, "SUN_Sunglasses"), "the pool party did not put the sunglasses on the bull")

				t.bell()
				t.waitFor(function()
					if #waterParts(t) > 0 then return false end
					for _, name in ipairs(POOL) do
						if stageOne(t, name) then return false end
					end
					return stageOne(t, "SUN_Sunglasses") == nil
				end, 2, "the bell did not drain the pool party")
				t.eq(#s.dressing, 0, "dressing after the bell")
			end,
		},
		{
			name = "the pool party drains on its timer",
			run = function(t)
				local s = sp(t)
				t.startRun()
				local t0 = os.clock()
				s:poolParty(2.5)
				t.waitFor(function() return #waterParts(t) > 0 end, 1, "poolParty(2.5) put no water down")
				t.waitFor(function()
					if #waterParts(t) > 0 then return false end
					for _, name in ipairs(POOL) do
						if stageOne(t, name) then return false end
					end
					return true
				end, 6, "poolParty(2.5) was still up after 6s")
				local took = os.clock() - t0
				t.log(("drained after %.2fs"):format(took))
				t.assert(took >= 2.4, ("drained early, after %.2fs"):format(took))
				t.wait(1.5)   -- nothing may appear after the drain (the spread runs on its own thread)
				t.eq(#waterParts(t), 0, "water parts that appeared after the drain")
			end,
		},
		{
			name = "the bull's sunglasses sit just proud of the face",
			run = function(t)
				sp(t)
				local map = workspace:FindFirstChild("BrokeStreet_Map")
				local bull = map and map:FindFirstChild("BUL_BullStatue", true)
				local face = bull and bull:FindFirstChild("BUL_Face", true)
				t.assert(face and face:IsA("BasePart"), "BUL_Face not found")
				t.startRun()
				t.fortuneLand("BULL_DRESSED")
				local glasses = t.waitFor(function() return stageOne(t, "SUN_Sunglasses") end, 2, "no sunglasses")
				local lens = glasses:FindFirstChild("SUN_Lenses", true)
				t.assert(lens and lens:IsA("BasePart"), "SUN_Lenses part missing")

				-- Everything in the face's own space: the bull faces -Z there.
				local fcf = face.CFrame
				local back = -math.huge
				for _, c in ipairs(t.geo.corners(lens.CFrame, lens.Size)) do
					back = math.max(back, fcf:PointToObjectSpace(c).Z)
				end
				local lc = fcf:PointToObjectSpace(lens.Position)

				-- The head's front at the lens height: a ray from well in front
				-- of the face, back along +Z, at each lens centre. Only a VISIBLE
				-- part of the bull counts; an invisible prompt anchor or hitbox
				-- round the statue is stepped through.
				local headFront = math.huge
				for _, x in ipairs({ -0.44, 0.44 }) do
					local origin = fcf * Vector3.new(x, lc.Y, -4)
					local dir = fcf:VectorToWorldSpace(Vector3.new(0, 0, 8))
					local skip = t.geo.defaultExclude()
					for _ = 1, 8 do
						local params = RaycastParams.new()
						params.FilterType = Enum.RaycastFilterType.Exclude
						params.FilterDescendantsInstances = skip
						local hit = workspace:Raycast(origin, dir, params)
						if not hit then break end
						if hit.Instance:IsDescendantOf(bull) and hit.Instance.Transparency < 1 then
							headFront = math.min(headFront, fcf:PointToObjectSpace(hit.Position).Z)
							break
						end
						table.insert(skip, hit.Instance)
					end
				end
				t.assert(headFront < math.huge, "no ray hit the bull's head at the lens height")
				local gap = headFront - back
				t.log(("lens back z=%.3f, head front z=%.3f, gap %.3f (lens centre y=%.3f)"):format(back, headFront, gap, lc.Y))
				t.assert(gap >= 0.05 and gap <= 0.25,
					("lenses are %.3f studs in front of the head (want 0.05–0.25): back face %.3f, head %.3f"):format(gap, back, headFront))

				-- and the lens itself touches nothing of the bull. GetPartsInPart,
				-- which uses real geometry — NOT GetPartBoundsInBox, which tests
				-- bounding boxes: BUL_Face's box runs out to z = -0.35 (the snout)
				-- while the mesh at eye height is back at -0.08, so a box query
				-- reports an overlap that is not there. Measured 2026-09-29.
				local op = OverlapParams.new()
				op.FilterType = Enum.RaycastFilterType.Include
				op.FilterDescendantsInstances = { bull }
				local inside = workspace:GetPartsInPart(lens, op)
				local names = {}
				for _, p in ipairs(inside) do table.insert(names, p.Name) end
				t.assert(#inside == 0, "the lenses intersect the bull: " .. table.concat(names, ", "))
			end,
		},
		{
			name = "the chimp roams the floor, knocks things over and drops banana peels",
			slow = true,
			timeout = 80,
			run = function(t)
				local s = sp(t)
				t.startRun()
				local targets = s:_chaosTargets()
				t.assert(#targets > 0, "SetPieces found no chaos targets")
				tidy(t, targets)

				local travel, last, worstY, samples = 0, nil, 0, 0
				local inDesk, lastCheck = {}, 0
				t.connect(RunService.Heartbeat, function()
					local m = stageOne(t, "CHM_Chimp")
					if not m then return end
					local p = m:GetPivot().Position
					if last then travel += t.geo.flat(p, last) end
					last = p
					worstY = math.max(worstY, math.abs(p.Y))
					if os.clock() - lastCheck >= 0.2 then
						lastCheck = os.clock()
						samples += 1
						for _, h in ipairs(deskHits(m, 0.2)) do inDesk[h] = (inDesk[h] or 0) + 1 end
					end
				end)
				local before = lastRun(s)
				t.fortuneLand("CHIMP")
				local run = t.waitFor(function()
					local r = lastRun(s)
					return if r ~= before then r else nil
				end, 2, "chimp() recorded no run")
				t.waitFor(function() return stageOne(t, "CHM_Chimp") ~= nil end, 3, "the chimp never appeared")
				t.waitFor(function() return stageOne(t, "CHM_Chimp") == nil end, 70, "the chimp never left")

				local knocked = disturbedCount(targets)
				local peels = t.geo.stageNamed("BAN_Peel")
				local deskList = {}
				for name, n in pairs(inDesk) do table.insert(deskList, name .. " x" .. n) end
				t.log(("glided %.1f studs, %d knocks (%d targets off home), %d peels, worst |y| %.3f, %d desk samples"):format(
					travel, run.knocks, knocked, #peels, worstY, samples))
				t.assert(run.done, "the chimp left some way other than back into the lift")
				t.assert(travel > 40, ("the chimp only glided %.1f studs (want > 40)"):format(travel))
				t.assert(worstY <= 0.01, ("the chimp's pivot left the floor by %.3f"):format(worstY))
				t.assert(knocked >= 2 and run.knocks >= 2, ("the chimp knocked over %d (counted %d); want >= 2"):format(knocked, run.knocks))
				t.assert(#deskList == 0, "the chimp glided through a desk: " .. table.concat(deskList, "; "))
				t.assert(#peels >= 1, "the chimp dropped no banana peels")
				local peelHits = {}
				for _, peel in ipairs(peels) do
					t.assert(t.geo.minY(peel) >= -0.01 and t.geo.minY(peel) <= 0.1, "a peel is not lying on the floor")
					for _, h in ipairs(t.geo.overlaps(peel, nil, 0.02)) do table.insert(peelHits, h) end
				end
				t.assert(#peelHits == 0, "a peel intersects furniture: " .. table.concat(peelHits, "; "))

				t.wait(0.4)
				t.bell()
				t.wait(0.4)
				t.eq(#t.geo.stageNamed("BAN_Peel"), 0, "banana peels after the bell")
				local worst, which = worstDisplacement(targets)
				t.assert(worst <= 0.001, ("%s is %.4f off its home after the bell"):format(which and which.model.Name or "?", worst))
			end,
		},
		{
			-- direct call with a short roam: this test is about the tie, not the roam
			name = "the chimp comes back wearing a tie that stays on",
			slow = true,
			timeout = 60,
			run = function(t)
				local s = sp(t)
				t.startRun()
				local drift, samples, travel, last = 0, 0, 0, nil
				local tieAt: Vector3? = nil
				t.connect(RunService.Heartbeat, function()
					local m, tie = stageOne(t, "CHM_Chimp"), stageOne(t, "TIE_Tie")
					if m and tie then
						local rel = m:GetPivot():PointToObjectSpace(tie:GetPivot().Position)
						local run = lastRun(s)
						tieAt = tieAt or (run and run.tieOffset and run.tieOffset.Position)
						drift = math.max(drift, (rel - (tieAt or rel)).Magnitude)
						samples += 1
						local p = m:GetPivot().Position
						if last then travel += t.geo.flat(p, last) end
						last = p
					end
				end)
				s:chimp(true, 8)
				t.waitFor(function() return samples > 0 end, 2, "the chimp and tie never appeared together")
				-- W4 (2026-10-03 playtest, image 1): the tie ran up over its face
				-- (a red stripe down its head). It lies on the chest now, under
				-- the chin, on a little navy suit.
				do
					local m, tie = stageOne(t, "CHM_Chimp"), stageOne(t, "TIE_Tie")
					local run = lastRun(s)
					t.assert(run and run.tieOffset, "the chimp's tie was not placed on the measured chest")
					local pv = m:GetPivot()
					local jacket = m:FindFirstChild("CHM_SuitJacket", true)
					local sleeves = m:FindFirstChild("CHM_SuitSleeves", true)
					local shirt = m:FindFirstChild("CHM_SuitShirt", true)
					t.assert(jacket and sleeves and shirt, "the chimp is not in its little suit")
					t.assert(jacket.Color.B > jacket.Color.R and jacket.Color.R < 0.2, "the jacket is not navy")
					-- P3 (2026-10-04, "the one going on his back is weird"): the
					-- back reads as a clean jacket. A ray grid from behind, from
					-- the sides and from above-behind over the jacket's height:
					-- no ray may hit fur (the back tufts, or the arm mesh
					-- showing past the sleeve) between the shoulders and the
					-- hips.
					do
						local pvc = m:GetPivot()
						local saved = {}
						local list = {}
						for _, d in ipairs(m:GetDescendants()) do
							if d:IsA("BasePart") then
								saved[d] = d.CanQuery
								d.CanQuery = d.Transparency < 1
								table.insert(list, d)
							end
						end
						local rp = RaycastParams.new()
						rp.FilterType = Enum.RaycastFilterType.Include
						rp.FilterDescendantsInstances = { m }
						local fur, hits = 0, 0
						local furNames = { CHM_Tufts = true, CHM_Arms = true, CHM_Torso = true }
						for _, v in ipairs({ Vector3.new(0, 0, 8), Vector3.new(-8, 0, 0), Vector3.new(8, 0, 0), Vector3.new(0, 4, 7) }) do
							local dir = -v.Unit
							local right = dir:Cross(Vector3.yAxis)
							right = if right.Magnitude > 0.1 then right.Unit else Vector3.xAxis
							for i = -15, 15 do
								for j = 14, 30 do
									local o = pvc * CFrame.new(v + right * (i * 0.1) + Vector3.new(0, j * 0.1, 0))
									local r = workspace:Raycast(o.Position, pvc:VectorToWorldSpace(dir * 20), rp)
									if r then
										hits += 1
										if furNames[r.Instance.Name] then fur += 1 end
									end
								end
							end
						end
						for p, q in pairs(saved) do p.CanQuery = q end
						t.log(("back of the jacket: %d rays hit him, %d hit fur"):format(hits, fur))
						t.assert(hits > 200, "the ray grid missed him")
						t.eq(fur, 0, "fur shows through the jacket's back")
					end
					local face = m:FindFirstChild("CHM_Face", true)
					local torso = m:FindFirstChild("CHM_Torso", true)
					local function boxY(p: BasePart): (number, number)
						local lo, hi = math.huge, -math.huge
						for _, dx in ipairs({ -0.5, 0.5 }) do
							for _, dy in ipairs({ -0.5, 0.5 }) do
								for _, dz in ipairs({ -0.5, 0.5 }) do
									local c = pv:PointToObjectSpace((p.CFrame * CFrame.new(p.Size * Vector3.new(dx, dy, dz))).Position)
									lo, hi = math.min(lo, c.Y), math.max(hi, c.Y)
								end
							end
						end
						return lo, hi
					end
					local tLo, tHi = math.huge, -math.huge
					for _, d in ipairs(tie:GetDescendants()) do
						if d:IsA("BasePart") then
							local lo, hi = boxY(d)
							tLo, tHi = math.min(tLo, lo), math.max(tHi, hi)
						end
					end
					local fLo = boxY(face)
					local sLo, sHi = boxY(torso)
					t.log(("tie %.2f..%.2f, chin %.2f, torso %.2f..%.2f"):format(tLo, tHi, fLo, sLo, sHi))
					t.assert(tHi <= fLo + 0.08, ("the tie runs up over the face (top %.2f, chin %.2f)"):format(tHi, fLo))
					t.assert(tLo >= sLo - 0.05, "the tie hangs below the chimp's body")
					t.assert(tHi - tLo <= (sHi - sLo) * 0.75, "the tie is longer than the chest")
					-- in front of the jacket, not inside it: a ray from in front hits the tie first
					local params = RaycastParams.new()
					params.FilterType = Enum.RaycastFilterType.Include
					local blade = tie:FindFirstChild("TIE_Blade", true)
					local was = { blade.CanQuery, jacket.CanQuery }
					blade.CanQuery, jacket.CanQuery = true, true
					params.FilterDescendantsInstances = { blade, jacket }
					local hit = workspace:Raycast(blade.Position + pv.LookVector * 6, -pv.LookVector * 12, params)
					blade.CanQuery, jacket.CanQuery = was[1], was[2]
					t.assert(hit and hit.Instance == blade, "the tie is inside the jacket")
				end
				t.waitFor(function() return stageOne(t, "CHM_Chimp") == nil end, 50, "the chimp never left")
				t.waitFor(function() return stageOne(t, "TIE_Tie") == nil end, 1, "the tie outlived the chimp")
				t.log(("%d samples, %.1f studs, worst tie drift %.4f"):format(samples, travel, drift))
				t.assert(samples >= 30, "too few samples to judge: " .. samples)
				t.assert(travel > 20, ("it only glided %.1f studs"):format(travel))
				t.assert(drift < 0.05, ("the tie drifted %.4f studs off the chest"):format(drift))
			end,
		},
		{
			name = "Gerald is introduced, picked up, and carried out through the lift",
			slow = true,
			timeout = 90,
			run = function(t)
				local s = sp(t)
				t.startRun()
				local samples, worstDy, worstFlat, carried, lastP = 0, 0, 0, 0, nil
				t.connect(RunService.Heartbeat, function()
					local g = s.gerald
					if not (g and g.carried and g.bowl and g.bowl.Parent and g.intern and g.intern.Parent) then return end
					local head = g.intern:FindFirstChild("Head")
					if not head then return end
					-- From the PARTS, not Model:GetBoundingBox(): for a model with
					-- no PrimaryPart whose parts move by physics (welded to his
					-- head), GetBoundingBox and GetPivot stay where he picked it
					-- up. Measured 2026-09-29: bbox frozen at (44, 3.2, -11.4)
					-- while FSH_Bowl walked 30 studs with the head.
					local minY, sx, sz, n = math.huge, 0, 0, 0
					for _, p in ipairs(g.bowl:GetDescendants()) do
						if p:IsA("BasePart") then
							minY = math.min(minY, p.Position.Y - p.Size.Y / 2)
							sx += p.Position.X
							sz += p.Position.Z
							n += 1
						end
					end
					if n == 0 then return end
					local bottom = Vector3.new(sx / n, minY, sz / n)
					local headTop = (head.CFrame * CFrame.new(0, head.Size.Y / 2, 0)).Position
					worstDy = math.max(worstDy, math.abs(bottom.Y - headTop.Y))
					worstFlat = math.max(worstFlat, t.geo.flat(bottom, headTop))
					local p = g.intern:GetPivot().Position
					if lastP then carried += t.geo.flat(p, lastP) end
					lastP = p
					samples += 1
				end)
				local mark = os.clock()
				t.fortuneLand("GOLDFISH")
				local g = t.waitFor(function() return s.gerald end, 2, "goldfish() staged nothing")
				local bowl = g.bowl

				-- on the desk, bigger than before, and labelled
				local surface = t.geo.maxY(g.top)
				-- (2026-10-17) the lowest of the Parts: the batch 19 plate skin's tilted boxes
				-- dip 0.086 under the desk top (its real underside is on it; checked by rays below)
				local bottom = math.huge
				for _, p in ipairs(t.geo.parts(bowl)) do
					local owner = p:FindFirstAncestorWhichIsA("Model")
					if not (owner and owner ~= bowl and owner:GetAttribute("BSMesh") ~= nil) then bottom = math.min(bottom, t.geo.minY(p)) end
				end
				local lp = g.top.CFrame:PointToObjectSpace(bowl:GetPivot().Position)
				local _, size = bowl:GetBoundingBox()
				t.log(("bowl bottom %.3f vs DSK_Top %.3f, %.2f across, on %s"):format(bottom, surface,
					math.max(size.X, size.Z), g.desk:GetFullName()))
				t.near(bottom, surface, 0.03, "bowl bottom vs the DSK_Top surface")
				t.assert(math.abs(lp.X) <= g.top.Size.X / 2 and math.abs(lp.Z) <= g.top.Size.Z / 2,
					"the bowl is not over its desk top: local " .. t.fmt(lp))
				-- >= 1.4: SetPieces shrinks Gerald (1.8 -> 1.5 -> 1.3 -> 1.1) until a desk has room
				t.assert(math.max(size.X, size.Z) >= 1.4, ("the bowl is only %.2f across (was 1.28; want bigger)"):format(math.max(size.X, size.Z)))
				local words = table.concat(texts(bowl), " / ")
				t.assert(words:find("GERALD") and words:find("EMPLOYEE OF THE MONTH"), "the nameplate reads: " .. words)
				-- W4 (2026-10-03 playtest): no zoom-scaling label over Gerald; the
				-- nameplate is the only label, world-scaled and small
				t.assert(bowl:FindFirstChildWhichIsA("BillboardGui", true) == nil, "a billboard is back over Gerald")
				local plate = bowl:FindFirstChild("FSH_Nameplate", true)
				t.assert(plate and plate.Size.X <= 2.25 and plate.Size.Y <= 0.75,
					"Gerald's nameplate is too big: " .. (plate and t.fmt(plate.Size) or "missing"))
				-- (2026-10-17) the batch 19 plate skin (GNP_Nameplate) is tilted 14 deg with the
				-- plate, so its oriented boxes dip into DSK_Top; the Parts are checked by box,
				-- the skin's real underside by rays (measured -0.02: hull noise)
				local hits = t.geo.overlaps(bowl, nil, 0.03, true)
				t.assert(#hits == 0, "Gerald's bowl intersects the desk dressing: " .. table.concat(hits, "; "))
				local skin = plate and plate:FindFirstChild("GNP_Nameplate")
				if skin then
					local sp = t.geo.parts(skin)
					for _, p in ipairs(sp) do p.CanQuery = true end
					task.wait()
					local rp = RaycastParams.new()
					rp.FilterType = Enum.RaycastFilterType.Include
					rp.FilterDescendantsInstances = sp
					local lowest = math.huge
					local scf, ssize = skin:GetBoundingBox()
					for i = -4, 4 do
						for k = -4, 4 do
							local at = scf.Position + Vector3.new(i / 9 * ssize.X, 0, k / 9 * ssize.Z)
							local h = workspace:Raycast(Vector3.new(at.X, surface - 0.3, at.Z), Vector3.new(0, 1.2, 0), rp)
							if h then lowest = math.min(lowest, h.Position.Y - surface) end
						end
					end
					for _, p in ipairs(sp) do p.CanQuery = false end
					t.log(("the plate skin's underside vs the desk top: %.3f"):format(lowest))
					t.assert(lowest >= -0.05, ("the plate skin is %.3f inside the desk"):format(-lowest))
				end

				-- the intern comes, picks him up, carries him off
				t.waitFor(function() return g.carried end, 45, "nobody picked Gerald up")
				t.waitFor(function() return g.gone or bowl.Parent == nil end, 45, "Gerald never left")
				t.log(("%d carried samples: bowl bottom vs head top worst dy %.3f, flat %.3f; carried %.1f studs; last at %s"):format(
					samples, worstDy, worstFlat, carried, t.fmt(lastP)))
				t.assert(g.gone, "the bowl went some way other than into the lift")
				t.assert(samples >= 20, "too few carried samples: " .. samples)
				-- 0.5: the bowl rides the walk bob and the arms-up pose (measured 0.41)
				t.assert(worstDy <= 0.5 and worstFlat <= 0.6,
					("the bowl was not on his head: worst dy %.3f, flat %.3f"):format(worstDy, worstFlat))
				t.assert(carried >= 6, ("he carried Gerald only %.1f studs"):format(carried))
				t.assert(lastP and t.geo.flat(lastP, s.liftOut) <= 4.5,
					"he did not take Gerald to the lift: last seen " .. t.fmt(lastP))
				local ban = bannerSince(s, "SETPIECE_GOLDFISH_LET_GO", mark)
				t.assert(ban and ban.text == "GERALD HAS BEEN LET GO.", "no GERALD HAS BEEN LET GO. banner")
				t.eq(stageOne(t, "FSH_Goldfish"), nil, "the bowl after he left")
				t.eq(soloIntern(s), nil, "the intern after he left")
				t.bell()
			end,
		},
		{
			name = "the chair thief really sits in a seat",
			run = function(t)
				local s = sp(t)
				t.startRun()
				local t0
				t.fortuneLand("CHAIR_THIEF")
				t0 = os.clock()
				local seat = t.waitFor(function()
					local map = workspace:FindFirstChild("BrokeStreet_Map")
					for _, d in ipairs(map:GetDescendants()) do
						if d:IsA("VehicleSeat") and d.Name == "CHR_VehicleSeat" and d.Occupant
							and d.Occupant.Parent and d.Occupant.Parent.Name == "INT_Intern" then
							return d
						end
					end
					return nil
				end, 12, "no CHR_VehicleSeat was ever occupied by an INT_Intern")
				t.log(("seated after %.2fs in %s"):format(os.clock() - t0, seat:GetFullName()))
				t.wait(1)
				t.assert(seat.Occupant and seat.Occupant.Parent and seat.Occupant.Parent.Name == "INT_Intern",
					"the intern did not hold the chair for a second")
				t.bell()
				t.waitFor(function() return seat.Occupant == nil end, 2, "the seat is still occupied after the bell")
				t.eq(soloIntern(s), nil, "an intern survived the bell")
			end,
		},
		{
			name = "the wet floor puts the mop and the sign down",
			run = function(t)
				local s = sp(t)
				t.startRun()
				t.fortuneLand("WET_FLOOR")
				local mop = t.waitFor(function() return stageOne(t, "MOP_Mop") end, 1, "no MOP_Mop")
				local sign = t.waitFor(function() return stageOne(t, "WET_Sign") end, 1, "no WET_Sign")
				local mp, spos = mop:GetPivot().Position, sign:GetPivot().Position
				t.log("mop " .. t.fmt(mp) .. ", sign " .. t.fmt(spos))
				t.near((mp - Vector3.new(0, 0, 22)).Magnitude, 0, 0.01, "mop position")
				t.near((spos - Vector3.new(4.5, 0, 20)).Magnitude, 0, 0.01, "sign position")
				t.near(t.geo.minY(mop), 0, 0.05, "mop bottom")
				t.near(t.geo.minY(sign), 0, 0.05, "sign bottom")
				local hits = {}
				for _, m in ipairs({ mop, sign }) do
					for _, h in ipairs(t.geo.overlaps(m, nil, 0.06)) do table.insert(hits, m.Name .. " x " .. h) end
				end
				t.assert(#hits == 0, "the wet floor props intersect furniture: " .. table.concat(hits, "; "))
				t.bell()
				t.waitFor(function() return stageOne(t, "MOP_Mop") == nil and stageOne(t, "WET_Sign") == nil end, 2,
					"the mop outlived the bell")
				t.eq(#s.dressing, 0, "dressing after the bell")
			end,
		},
		{
			name = "trousers: legwear off, boxers on, a banner, and all of it back at the bell",
			slow = true,
			run = function(t)
				local s = sp(t)
				local plr, mine, _, hum0 = t.needCharacter()

				-- A layered-clothing pants accessory of our own, hung on OUTSIDE the
				-- description the way Wardrobe does it, so the by-hand removal is
				-- provable on any avatar (most test avatars wear none).
				local acc = Instance.new("Accessory")
				acc.Name = "BS_TestLayeredPants"
				pcall(function() acc.AccessoryType = Enum.AccessoryType.Pants end)
				local handle = Instance.new("Part")
				handle.Name = "Handle"
				handle.Size = Vector3.new(0.4, 0.4, 0.4)
				handle.Transparency = 1
				handle.CanCollide = false
				handle.CanQuery = false
				handle.CanTouch = false
				handle.Massless = true
				handle.Parent = acc
				local att = Instance.new("Attachment")
				att.Name = "WaistCenterAttachment"
				att.Parent = handle
				t.cleanup(function() acc:Destroy() end)
				hum0:AddAccessory(acc)
				t.assert(acc.Parent == mine, "could not put the test accessory on")

				-- everybody's legs and trousers before, so the victim can be checked
				local before = {}
				for _, p in ipairs(t.players()) do
					local char = p.Character
					if char then
						local legs = {}
						for _, d in ipairs(char:GetDescendants()) do
							if d:IsA("BasePart") and LEG_PARTS[d.Name] then legs[d] = d.Color end
						end
						local pants = char:FindFirstChildOfClass("Pants")
						before[p.Name] = { char = char, legs = legs, template = if pants then pants.PantsTemplate else nil }
					end
				end
				t.startRun()
				local mark = os.clock()
				local prevState = s.trouserState
				t.fortuneLand("TROUSERS")
				t.waitFor(function() return s.restoreTrousers ~= nil end, 2, "trousers() did not arm its restore")
				local st = t.waitFor(function()
					local x = s.trouserState
					return if x and x ~= prevState and x.applied then x else nil
				end, 12, "trousers() never finished (ApplyDescription hung?)")
				local rec = before[st.victim]
				t.assert(rec, "the victim " .. tostring(st.victim) .. " was not in the server before")
				local char = st.char
				local head = char:FindFirstChild("Head")
				local skin = head and head.Color
				t.log(("victim %s, mode %s, had Pants=%s"):format(st.victim, tostring(st.mode), tostring(rec.template ~= nil)))

				t.eq(char:FindFirstChildOfClass("Pants"), nil, "Pants on the victim after TROUSERS")
				for _, a in ipairs(char:GetChildren()) do
					if a:IsA("Accessory") and a ~= st.boxers then
						local ok, ty = pcall(function() return a.AccessoryType end)
						t.assert(not (ok and (ty == Enum.AccessoryType.Pants or ty == Enum.AccessoryType.Shorts
							or ty == Enum.AccessoryType.DressSkirt)), "layered legwear still on: " .. a.Name)
					end
				end
				if st.victim == plr.Name then
					t.eq(acc.Parent, nil, "the layered pants accessory after TROUSERS")
				else
					t.log("the victim is not the tester: the test accessory was not theirs")
				end
				if skin then
					for part in pairs(rec.legs) do
						t.assert(colourNear(part.Color, skin), part.Name .. " should be the player's own skin, is " .. tostring(part.Color))
					end
				end

				if st.mode == "description" then
					-- the owner's heart boxers, as a real layered accessory
					t.assert(st.boxers and st.boxers.Parent == char, "the heart boxers accessory is not on the character")
					local found = false
					local okD, desc = pcall(function() return st.hum:GetAppliedDescription() end)
					if okD and desc then
						for _, a in ipairs(desc:GetAccessories(true)) do
							if a.AssetId == HEART_BOXERS then found = true end
						end
					end
					t.assert(found, "the applied description has no heart boxers (" .. HEART_BOXERS .. ")")
				else
					-- the fallback: real parts, welded to the body, massless, inert
					t.eq(st.mode, "parts", "trousers mode")
					local boxers = char:FindFirstChild("BXR_Boxers")
					t.assert(boxers, "no BXR_Boxers on the victim")
					local parts, bad = 0, {}
					for _, p in ipairs(boxers:GetDescendants()) do
						if p:IsA("BasePart") then
							parts += 1
							local weld = p:FindFirstChildOfClass("Weld") or p:FindFirstChildOfClass("WeldConstraint")
							local base = weld and weld.Part0
							if p.Anchored or p.CanCollide or not p.Massless or not base or not base:IsDescendantOf(char) then
								table.insert(bad, p.Name)
							elseif (p.Position - base.Position).Magnitude > 2 then
								table.insert(bad, p.Name .. " (off the body)")
							end
						end
					end
					t.log(("%d boxer parts"):format(parts))
					t.assert(parts >= 6, "only " .. parts .. " boxer parts")
					t.assert(#bad == 0, "boxer parts not welded on properly: " .. table.concat(bad, ", "))
				end

				-- and a banner naming them, after the land banner has been read
				local want = ("%s HAS COME TO WORK WITHOUT TROUSERS"):format(Names.upperForUser(st.victim))
				local ban = t.waitFor(function() return bannerSince(s, "SETPIECE_TROUSERS_NAMED", mark) end, 14,
					"no banner named the victim")
				t.eq(ban.text, want, "the trousers banner")
				t.log(("named after %.2fs"):format(ban.at - mark))

				t.bell()
				t.waitFor(function() return st.restored end, 10, "the bell did not finish putting them back")
				for part, colour in pairs(rec.legs) do
					t.assert(colourNear(part.Color, colour), part.Name .. " colour after the bell: " .. tostring(part.Color))
				end
				if st.mode == "description" then
					t.assert(not st.boxers or st.boxers.Parent == nil, "the heart boxers are still on after the bell")
				else
					t.eq(char:FindFirstChild("BXR_Boxers"), nil, "boxers after the bell")
				end
				if rec.template then
					local pants = char:FindFirstChildOfClass("Pants")
					t.assert(pants, "the bell did not give the trousers back")
					t.eq(assetDigits(pants.PantsTemplate), assetDigits(rec.template), "PantsTemplate after the bell")
				end
				if st.victim == plr.Name then
					t.eq(acc.Parent, char, "the layered pants accessory after the bell")
				end
				t.eq(s.restoreTrousers, nil, "restore still armed after the bell")
			end,
		},
		{
			name = "the chimp band marches three chimps with instruments through the office",
			slow = true,
			timeout = 80,
			run = function(t)
				needRow(t, "CHIMP_BAND")
				local s = sp(t)
				t.startRun()
				local peak, minGap, lastCheck = 0, math.huge, 0
				local minAt = "-"
				local inDesk = {}
				t.connect(RunService.Heartbeat, function()
					local onFloor = {}
					for _, m in ipairs(t.geo.stageNamed("CHM_Chimp")) do
						-- on the floor = in front of the lift door line
						if m:GetPivot().Position.Z < s.liftOut.Z + 0.5 then table.insert(onFloor, m) end
					end
					peak = math.max(peak, #onFloor)
					-- each chimp and the one behind it in the line (a looping route
					-- may cross itself, so non-neighbours can pass close by design)
					local mem = s.band and s.band.members or {}
					for i = 1, #mem - 1 do
						local a, b = mem[i].model, mem[i + 1].model
						if a.Parent and b.Parent and table.find(onFloor, a) and table.find(onFloor, b) then
							local g = t.geo.flat(a:GetPivot().Position, b:GetPivot().Position)
							if g < minGap then
								minGap = g
								-- 2026-10-05: where, for a miss
								minAt = ("#%d s=%.1f at %s / #%d s=%.1f at %s"):format(i, mem[i].s or -1,
									tostring(a:GetPivot().Position), i + 1, mem[i + 1].s or -1, tostring(b:GetPivot().Position))
							end
						end
					end
					if os.clock() - lastCheck >= 0.3 then
						lastCheck = os.clock()
						for _, m in ipairs(onFloor) do
							for _, h in ipairs(deskHits(m, 0.2)) do inDesk[h] = true end
						end
					end
				end)
				t.fortuneLand("CHIMP_BAND")
				local band = t.waitFor(function() return s.band end, 2, "chimpBand() staged nothing")
				t.waitFor(function() return #band.members >= 3 end, 8, "the band has fewer than three members")
				t.waitFor(function() return peak >= 3 end, 25, "never three chimps on the floor at once")

				-- the kit: each instrument on a chimp, a shako on every head
				local chimps = t.geo.stageNamed("CHM_Chimp")
				for _, name in ipairs(BAND_PROPS) do
					local prop = stageOne(t, name)
					t.assert(prop, "no " .. name .. " in the band")
					local near = math.huge
					for _, c in ipairs(chimps) do
						near = math.min(near, t.geo.flat(prop:GetPivot().Position, c:GetPivot().Position))
					end
					t.assert(near <= 3.5, ("%s is %.2f studs from the nearest chimp"):format(name, near))
				end
				local shakos = t.geo.stageNamed("SHK_Shako")
				t.assert(#shakos >= 3, "only " .. #shakos .. " shakos")
				for _, h in ipairs(shakos) do
					t.assert(t.geo.minY(h) >= 3.0, ("a shako is at y %.2f, not on a head"):format(t.geo.minY(h)))
				end

				t.waitFor(function() return band.done end, 50, "the band never went back into the lift")
				local deskList = {}
				for name in pairs(inDesk) do table.insert(deskList, name) end
				t.log(("peak %d on the floor, closest two %.2f studs, route %d points, fold score %s"):format(peak, minGap, #(band.route or {}), tostring(s.bandRouteScore)))
				t.log("closest: " .. minAt)
				t.assert(minGap >= 2.5, ("two chimps in the line came within %.2f studs of each other"):format(minGap))
				t.assert(#deskList == 0, "the band marched through a desk: " .. table.concat(deskList, "; "))
				t.eq(#t.geo.stageNamed("CHM_Chimp"), 0, "chimps left on the floor")
				for _, name in ipairs(BAND_PROPS) do
					t.eq(stageOne(t, name), nil, name .. " left on the floor")
				end
				t.bell()
			end,
		},
		{
			name = "an intern sits on the bull and stays until the bell",
			slow = true,
			run = function(t)
				needRow(t, "BULL_SITTER")
				local s = sp(t)
				local map = workspace:FindFirstChild("BrokeStreet_Map")
				local bull = map and map:FindFirstChild("BUL_BullStatue", true)
				t.assert(bull, "BUL_BullStatue not found")
				t.startRun()
				t.fortuneLand("BULL_SITTER")
				local rec = t.waitFor(function() return s.sitter end, 2, "bullSitter() staged nothing")
				t.waitFor(function() return rec.sat end, 40, "the intern never got onto the bull")
				local m = rec.model
				local root = m:FindFirstChild("HumanoidRootPart")
				t.assert(root and root.Anchored, "he is not sitting still")
				t.log(("root %s, seat %s"):format(t.fmt(root.Position), t.fmt(rec.seat)))
				t.assert(t.geo.flat(root.Position, rec.seat) <= 1.0, "he is not over his seat")
				t.assert(root.Position.Y > rec.seat.Y, "he is below the bull's back")
				-- he is ON the statue: a ray down from him hits the bull first
				local params = RaycastParams.new()
				params.FilterType = Enum.RaycastFilterType.Exclude
				params.FilterDescendantsInstances = t.geo.defaultExclude({ m })
				local hit = workspace:Raycast(root.Position, Vector3.new(0, -8, 0), params)
				t.assert(hit and hit.Instance:IsDescendantOf(bull),
					"under him is " .. (if hit then hit.Instance:GetFullName() else "nothing"))
				t.assert(root.Position.Y - hit.Position.Y <= 2.5, ("he floats %.2f above the bull"):format(root.Position.Y - hit.Position.Y))
				t.wait(3)
				t.assert(m.Parent and root.Anchored, "he got down before the bell")
				t.bell()
				t.waitFor(function() return m.Parent == nil end, 2, "he outlived the bell")
			end,
		},
		{
			name = "the sprinkler comes on over one desk and goes off again",
			run = function(t)
				needRow(t, "SPRINKLER")
				local s = sp(t)
				t.startRun()
				t.fortuneLand("SPRINKLER")
				local at = t.waitFor(function() return s.sprinklerAt end, 2, "sprinkler() staged nothing")
				local head, top = at.head, at.top
				t.assert(at.emitter and at.emitter.Enabled, "the sprinkler is not spraying")
				local lp = top.CFrame:PointToObjectSpace(head.Position)
				t.log(("head %s over %s (local %s)"):format(t.fmt(head.Position), top:GetFullName(), t.fmt(lp)))
				t.assert(math.abs(lp.X) <= top.Size.X / 2 and math.abs(lp.Z) <= top.Size.Z / 2, "the sprinkler is not over a desk top")
				t.assert(head.Position.Y >= t.geo.maxY(top) + 2, "the sprinkler is not up at the ceiling")
				t.eq(#t.geo.stageNamed("SPR_Head"), 1, "sprinklers on")
				t.bell()
				t.waitFor(function() return head.Parent == nil end, 2, "the sprinkler outlived the bell")

				-- and on its own timer
				t.nextDay()
				local t0 = os.clock()
				s:sprinkler(1.5)
				local h2 = t.waitFor(function() return stageOne(t, "SPR_Head") end, 1, "sprinkler(1.5) put nothing up")
				t.waitFor(function() return h2.Parent == nil end, 4, "sprinkler(1.5) was still on after 4s")
				t.assert(os.clock() - t0 >= 1.4, "the sprinkler went off early")
			end,
		},
		{
			name = "low gravity goes out to the clients and the bell clears it",
			run = function(t)
				needRow(t, "LOW_GRAVITY")
				local s = sp(t)
				t.startRun()
				local mark = os.clock()
				t.fortuneLand("LOW_GRAVITY")
				local e = t.waitFor(function()
					for _, f in ipairs(s.fxLog) do
						if f.kind == "lowGravity" and f.at >= mark then return f end
					end
					return nil
				end, 2, "no lowGravity packet went out")
				t.log(("seconds %s, factor %s"):format(tostring(e.p.seconds), tostring(e.p.factor)))
				t.assert(e.p.seconds >= 5 and e.p.seconds <= 30, "a strange duration: " .. tostring(e.p.seconds))
				t.assert(e.p.factor >= 0.1 and e.p.factor <= 0.9, "a strange factor: " .. tostring(e.p.factor))
				local bellAt = os.clock()
				t.bell()
				t.waitFor(function()
					for _, f in ipairs(s.fxLog) do
						if f.kind == "clearFx" and f.at >= bellAt then return true end
					end
					return false
				end, 1, "the bell sent no clearFx")
			end,
		},
		{
			name = "the intern swarm knocks things over and the bell restores every one",
			slow = true,
			timeout = 120,
			run = function(t)
				local s = sp(t)
				t.startRun()
				local targets = s:_chaosTargets()
				t.assert(#targets > 0, "SetPieces found no chaos targets")
				-- Something already off its home is the signature of a bell that
				-- landed mid-knock earlier (see the next test). Say so, put it
				-- back, and measure this swarm from a clean office.
				tidy(t, targets)

				local function oneDay(label)
					t.fortuneLand("INTERN_SWARM")
					local want = math.min((t.Config.SET_PIECES.INTERNS or {}).COUNT or 6, 8)
					t.waitFor(function() return #s.internsOut >= 1 end, 2, label .. ": no interns came out")
					t.eq(#s.internsOut, want, label .. ": interns out")
					local peak = 0
					t.waitFor(function()
						peak = math.max(peak, disturbedCount(targets))
						return #s.internsOut == 0
					end, 30, label .. ": the swarm never left")
					peak = math.max(peak, disturbedCount(targets))
					t.log(("%s: %d of %d disturbed"):format(label, peak, #targets))
					t.assert(peak >= 1, label .. ": the interns disturbed nothing")
					t.wait(0.4)   -- let any knock still easing finish before the bell
					t.bell()
					t.wait(0.4)
					local worst, which = worstDisplacement(targets)
					t.log(("%s after the bell: worst displacement %.4f%s"):format(label, worst,
						if which then (" (" .. which.model:GetFullName() .. ")") else ""))
					t.assert(worst <= 0.001, ("%s: %s is %.4f off its home after the bell"):format(label,
						if which then which.model.Name else "?", worst))
					t.eq(#s.internsOut, 0, label .. ": interns after the bell")
				end

				oneDay("day 1")
				t.nextDay()
				oneDay("day 2")
			end,
		},
		{
			name = "a bell mid-knock still puts the prop back",
			slow = true,
			run = function(t)
				local s = sp(t)
				t.startRun()
				local targets = s:_chaosTargets()
				t.assert(#targets > 0, "SetPieces found no chaos targets")
				-- whatever this test leaves knocked over, put it back for the next one
				t.cleanup(function()
					task.wait(0.3)
					for _, tg in ipairs(targets) do
						if tg.model.Parent then tg.model:PivotTo(tg.home) end
						tg.done = false
					end
				end)
				local moving = nil
				t.connect(RunService.Heartbeat, function()
					if moving then return end
					for _, tg in ipairs(targets) do
						if tg.model.Parent and cfDelta(tg.model:GetPivot(), tg.home) > 0.001 then
							moving = tg
							return
						end
					end
				end)
				t.fortuneLand("INTERN_SWARM")
				t.waitFor(function() return moving ~= nil end, 20, "the interns knocked nothing over in 20s")
				-- a frame into a nine-frame ease: the bell lands mid-knock
				t.bell()
				t.wait(0.5)
				local d = cfDelta(moving.model:GetPivot(), moving.home)
				t.log(("%s is %.4f off home 0.5s after a bell mid-knock"):format(moving.model:GetFullName(), d))
				t.assert(d <= 0.001, ("%s ended %.3f off its home: the knock's ease kept running after the bell put it back (SetPieces:_chaosDo has no token check)")
					:format(moving.model.Name, d))
			end,
		},
		{
			-- "The short people never collide with players." CanCollide cannot
			-- promise that (the Humanoid re-enables its torso), so this checks
			-- the thing that can: no intern part may be collidable with the
			-- BS_Players group, and the player really is in it.
			name = "no intern can collide with a player",
			run = function(t)
				local s = sp(t)
				local plr = t.player()
				t.startRun()
				s:interns(4, 6)
				t.wait(1.5)
				local PS = game:GetService("PhysicsService")
				if plr and plr.Character then
					local root = plr.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
					t.assert(root and root.CollisionGroup == "BS_Players",
						"the player's root is in group " .. tostring(root and root.CollisionGroup))
				end
				local seen, bad = 0, {}
				for _, m in ipairs(workspace:GetChildren()) do
					if m.Name == "INT_Intern" then
						for _, d in ipairs(m:GetDescendants()) do
							if d:IsA("BasePart") then
								seen += 1
								if d.CanCollide and PS:CollisionGroupsAreCollidable(d.CollisionGroup, "BS_Players") then
									table.insert(bad, d.Name .. "@" .. d.CollisionGroup)
								end
							end
						end
					end
				end
				t.assert(seen > 0, "no intern parts found")
				t.log(("%d intern parts checked"):format(seen))
				t.assert(#bad == 0, "intern parts that can hit a player: " .. table.concat(bad, ", "))
				t.bell()
			end,
		},
		-- ── the cast nobody sent (2026-09-30, late) ─────────────────────
		{
			name = "the plumber comes up, looks at the shut bathroom, and goes back down",
			slow = true,
			timeout = 90,
			run = function(t)
				local s = sp(t)
				local PL = t.Config.SET_PIECES.PLUMBER
				t.assert(PL, "Config.SET_PIECES.PLUMBER is missing")
				local delay, look = PL.DELAY, PL.LOOK
				PL.DELAY, PL.LOOK = 0.5, 2
				local ok, err = pcall(function()
					t.startRun()
					local mark = os.clock()
					s:setBathroomShut(true)
					local rec = t.waitFor(function() return s.plumberRec end, 2, "shutting the bathroom sent nobody")
					t.waitFor(function() return rec.model ~= nil end, 10, "the plumber never came out of the lift")
					t.eq(rec.model.Name, "NPC_Plumber", "who came up")
					t.waitFor(function() return rec.looked end, 40, "the plumber never got to the bathroom")
					local want = Vector3.new(41, 0, 13 - 3.2)
					t.log(("he stands at %s"):format(t.fmt(rec.at)))
					t.assert(t.geo.flat(rec.at, want) <= 3.5, "he is not in front of the bathroom door")
					t.assert(rec.at.Z < 13 - 1, "he is in the bathroom, which is shut")
					t.waitFor(function() return rec.gone end, 40, "the plumber never left")
					t.assert(rec.model.Parent == nil, "he is still on the floor")
					local b = bannerSince(s, "SETPIECE_PLUMBER", mark)
					t.assert(b and b.text == "THE PLUMBER HAS LOOKED AT IT", "no plumber banner")
				end)
				PL.DELAY, PL.LOOK = delay, look
				s:setBathroomShut(false)
				t.bell()
				if not ok then error(err, 0) end
			end,
		},
		{
			name = "the wire: the courier crosses, and is caught only when the SEC agent is on the floor",
			slow = true,
			timeout = 150,
			run = function(t)
				local s = sp(t)
				t.startRun()
				-- 1. nobody watching: she crosses the floor and leaves
				local land = t.fortuneLand("WIRE")
				local rec = t.waitFor(function() return s.courierRec end, 2, "THE WIRE sent no courier")
				t.eq(rec.caught, false, "caught with no agent on the floor")
				t.assert(land and land.text ~= "THE COURIER WAS STOPPED AT THE LIFT", "Fortune says the courier was caught")
				local m = t.waitFor(function() return rec.model end, 10, "the courier never came out of the lift")
				t.eq(m.Name, "NPC_Courier", "who came up")
				t.assert(m:FindFirstChild("WIR_CashTape", true) or m:GetAttribute("NpcKit") == "WIR_CashTape",
					"the courier is not carrying the cash")
				local far = 0
				t.waitFor(function()
					if m.Parent then far = math.max(far, t.geo.flat(m:GetPivot().Position, s.liftOut)) end
					return rec.gone
				end, 60, "the courier never left")
				t.log(("furthest from the lift: %.1f studs"):format(far))
				t.assert(rec.crossed, "the courier did not finish the crossing")
				t.assert(far >= 15, ("the courier only got %.1f studs from the lift"):format(far))
				t.bell()
				t.nextDay()

				-- 2. the agent is on the floor: hands up, back to the lift
				s:_secLobby()
				t.waitFor(function()
					for _, a in ipairs(s.actors) do
						if a.Name == "SEC_Agent" and a.Parent then return true end
					end
					return false
				end, 6, "the SEC agent never came out")
				t.eq(s.scene, "SEC", "scene")
				local land2 = t.fortuneLand("WIRE")
				local rec2 = s.courierRec
				t.assert(rec2 ~= rec, "the second wire reused yesterday's courier")
				t.eq(rec2.caught, true, "not caught with the agent on the floor")
				t.eq(land2 and land2.text, "THE COURIER WAS STOPPED AT THE LIFT", "Fortune's headline")
				t.waitFor(function() return rec2.handsUp end, 30, "the courier's hands never went up")
				t.waitFor(function() return rec2.gone end, 60, "the caught courier never left")
				t.bell()
			end,
		},
		{
			name = "the pool party's guests come out of the lift and go home when it drains",
			slow = true,
			timeout = 90,
			run = function(t)
				local s = sp(t)
				t.startRun()
				s:poolParty(18)
				local flood = t.waitFor(function() return s.flood end, 2, "poolParty() staged nothing")
				local guests = t.waitFor(function()
					return flood.guests and #flood.guests >= 3 and flood.guests or nil
				end, 8, "fewer than three guests")
				t.waitFor(function()
					local n = 0
					for _, g in ipairs(guests) do if g.at then n += 1 end end
					return n >= 2
				end, 20, "the guests never got to the water")
				local lines = {}
				for i, g in ipairs(guests) do
					local m = g.model
					t.assert(m and m.Name:sub(1, 13) == "NPC_Sunbather", "guest " .. i .. " is " .. tostring(m and m.Name))
					table.insert(lines, ("%s %s%s"):format(m.Name, if g.at then t.fmt(g.at) else "walking",
						if g.sat then " (on the lounger)" else ""))
				end
				t.log(table.concat(lines, "; "))
				local lounger = stageOne(t, "LNG_Lounger")
				if lounger and guests[1].at then
					t.assert(guests[1].sat, "there is a lounger and nobody is on it")
					local root = guests[1].model:FindFirstChild("HumanoidRootPart")
					local lp = lounger:GetPivot().Position
					t.log(("on the lounger: root %s, lounger %s"):format(t.fmt(root.Position), t.fmt(lp)))
					t.assert(t.geo.flat(root.Position, lp) <= 3.2, "she is not over the lounger")
					t.assert(root.Position.Y > 1.3 and root.Position.Y < 4, ("her root is at y %.2f"):format(root.Position.Y))
				end
				t.waitFor(function()
					for _, g in ipairs(guests) do if not g.done then return false end end
					return true
				end, 40, "the guests outstayed the water")
				for _, c in ipairs(workspace:GetChildren()) do
					t.assert(c.Name:sub(1, 13) ~= "NPC_Sunbather", "a sunbather is still on the floor")
				end
				t.bell()
			end,
		},
		{
			name = "one intern in the swarm brings a pizza, on his head",
			slow = true,
			run = function(t)
				local s = sp(t)
				t.startRun()
				s:interns(3, 8)
				local box = t.waitFor(function()
					for _, m in ipairs(s.internsOut) do
						local b = m:FindFirstChild("INT_Pizza")
						if b then return b end
					end
					return nil
				end, 4, "nobody brought a pizza")
				t.wait(1)
				local head = box.Parent:FindFirstChild("Head")
				local top = head.Position.Y + head.Size.Y / 2
				local gap = t.geo.minY(box) - top
				t.log(("pizza bottom - head top = %.3f"):format(gap))
				t.assert(math.abs(gap) <= 0.35, ("the pizza is %.2f off his head"):format(gap))
				local n = 0
				for _, m in ipairs(s.internsOut) do if m:FindFirstChild("INT_Pizza") then n += 1 end end
				t.eq(n, 1, "interns with a pizza")
				t.bell()
				t.waitFor(function() return box.Parent == nil end, 2, "the pizza outlived the bell")
			end,
		},
	},
}
