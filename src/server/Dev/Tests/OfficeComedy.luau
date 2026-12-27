--!nonstrict
--[[
	OfficeComedy — OCT3 LANE C1: GRR MONDAYS, ANOTHER MANGO, REPLY ALL.
	Measured on the real thing: the victim's real part colours, the laughers'
	real waist joints, the packets the clients were really sent.

	  config     the block is there; 15+ lines; no "!"; nothing announced
	  schedule   GRR MONDAYS is planned on day 1 and never on day 2
	  grr        the printer bursts, every part WHITE-OUT off-white and matte
	             (P1 2026-10-04), clothes off-white, the face untouched, the
	             bottle rolls away, the teddy bear
	             (W2) walks up with a phone in his paw, the FACEPLATE post, the TV
	             packet (#GRRMONDAYS, toner); at the bell every value back
	  respawn    a respawn ends the toner (the record goes)
	  costume    a costume put on and taken off over the ink keeps it white;
	             the ink off after leaves every value as it was
	  mango      the ask, 6+ laughers bent 25+ degrees for 11+ seconds, the
	             second mango; no banner
	  staging    (W3) the mango table is mid-floor, on the floor, clear; every
	             walk-in route is clear of walls, desks and the table
	  reply all  mail, recall, reply; scripted lines only; no banner
]]

local Players = game:GetService("Players")

local function sp(t) return t.needService("setPieces") end

-- (2026-10-21) CHASE: a fake set piece (straight-line paths to a ring
-- around the goal) and a fake NPC that glides along a path at `speed`,
-- stopping the moment legAlive() says so, as _glide / _walkPath do.
local function chaseRig(speed: number)
	local folder = Instance.new("Folder")
	folder.Name = "BS_TEST_Chase"
	local m = Instance.new("Model")
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Size = Vector3.new(1, 1, 1)
	p.Parent = m
	m.PrimaryPart = p
	m.Parent = folder
	local fake = { reachable = true, planned = 0 }
	-- PRELIVE (2026-10-22): counts grid builds (one per chase, plus one after each failed plan)
	function fake:_nav() self.navs = (self.navs or 0) + 1; return {} end
	function fake:_standOff(_nav, from, target, radii)
		self.planned += 1
		if not self.reachable then return nil end
		local d = target - from
		local r = radii[1] or 1
		local stand = if d.Magnitude > r then target - d.Unit * r else from
		return { from, stand }
	end
	local trail = {}
	local function move(path, legAlive)
		for i = 2, #path do
			local to = path[i]
			while true do
				local dt = task.wait()
				if not legAlive() then return false end
				local here = m:GetPivot().Position
				local d = Vector3.new(to.X - here.X, 0, to.Z - here.Z)
				if d.Magnitude < 0.05 then break end
				local step = math.min(d.Magnitude, speed * dt)
				m:PivotTo(CFrame.new(here + d.Unit * step))
				table.insert(trail, m:GetPivot().Position)
			end
		end
		return true
	end
	return fake, m, move, trail, folder
end

local function lum(c: Color3): number
	return 0.2126 * c.R + 0.7152 * c.G + 0.0722 * c.B
end

-- The coat is WHITE-OUT, correction-fluid off-white (P1, 2026-10-04; was
-- printer cyan). Same strictness: every value within 0.06 a channel of it.
local CYAN = Color3.fromRGB(246, 244, 236)   -- (name kept: the white-out colour)
local function cyanDist(c: Color3): number
	return math.max(math.abs(c.R - CYAN.R), math.abs(c.G - CYAN.G), math.abs(c.B - CYAN.B))
end
local function inked(c: Color3): boolean
	return cyanDist(c) <= 0.06
end

-- Every colour-ish value on a character, by path, so a restore is exact.
local function snapshot(char: Model): { [string]: any }
	local out = {}
	for _, d in ipairs(char:GetDescendants()) do
		local key = d:GetFullName() .. "#" .. d.ClassName
		if d:IsA("BasePart") then
			out[key .. ".Color"] = d.Color
			out[key .. ".Material"] = d.Material
			out[key .. ".Reflectance"] = d.Reflectance
			if d:IsA("MeshPart") then out[key .. ".TextureID"] = d.TextureID end
		elseif d:IsA("Decal") then
			out[key .. ".Color3"] = d.Color3
			out[key .. ".Transparency"] = d.Transparency
		elseif d:IsA("Clothing") then
			out[key .. ".Color3"] = d.Color3
			if d:IsA("Shirt") then out[key .. ".ShirtTemplate"] = d.ShirtTemplate end
			if d:IsA("Pants") then out[key .. ".PantsTemplate"] = d.PantsTemplate end
		elseif d:IsA("SpecialMesh") then
			out[key .. ".VertexColor"] = d.VertexColor
			out[key .. ".TextureId"] = d.TextureId
		elseif d:IsA("SurfaceAppearance") then
			out[key .. ".Parent"] = d.Parent
		end
	end
	return out
end

local function noBannerSince(t, s, since: number)
	for _, e in ipairs(s.bannerLog or {}) do
		if e.at >= since then t.fail("a banner went up: " .. tostring(e.id) .. " " .. tostring(e.text)) end
	end
end

return {
	suite = "OfficeComedy",
	order = 80,
	tests = {
		{
			name = "chase (2026-10-21): a target that moves is followed to where she IS, never to where she was",
			run = function(t)
				local Chase = require(game:GetService("ServerScriptService").Server.Services.Chase)
				local fake, m, move, trail, folder = chaseRig(20)
				t.cleanup(function() folder:Destroy() end)
				-- she starts 30 studs one way, then steps 30 studs the other way
				local old = Vector3.new(30, 0, 0)
				local new = Vector3.new(-30, 0, 0)
				local at = old
				task.delay(0.35, function() at = new end)
				local stats = {}
				local ok, why = Chase.run(fake, m, {
					target = function() return at end,
					alive = function() return true end,
					reach = 3, move = move, checkEvery = 0.1, drift = 2.5, deadline = 10, stats = stats,
				})
				t.eq(ok, true, "reached: " .. tostring(why))
				t.assert((m:GetPivot().Position - new).Magnitude < 7, "ended near her live position, not at "
					.. tostring(m:GetPivot().Position))
				local nearest = math.huge
				for _, p in ipairs(trail) do nearest = math.min(nearest, (p - old).Magnitude) end
				t.assert(nearest > 15, ("walked to the OLD position (came within %.1f studs of it)"):format(nearest))
				t.assert(stats.repaths >= 1, "never re-planned")
				-- PRELIVE (2026-10-22): re-planning reuses the grid
				t.eq(fake.navs, 1, "nav grid builds in one chase (re-plans: " .. stats.repaths .. ")")
				t.eq(stats.navBuilds, 1, "stats.navBuilds")
				t.log(("legs %d, repaths %d, closest to the old spot %.1f"):format(stats.legs, stats.repaths, nearest))
			end,
		},
		{
			name = "chase (2026-10-21): gives up gracefully: unreachable, gone, scene over",
			run = function(t)
				local Chase = require(game:GetService("ServerScriptService").Server.Services.Chase)
				local fake, m, move, _, folder = chaseRig(20)
				t.cleanup(function() folder:Destroy() end)
				fake.reachable = false
				local t0 = os.clock()
				local ok, why = Chase.run(fake, m, {
					target = function() return Vector3.new(20, 0, 0) end,
					alive = function() return true end,
					reach = 3, move = move, checkEvery = 0.1, maxFails = 3, deadline = 10,
				})
				t.eq(ok, false, "unreachable")
				t.eq(why, "unreachable", "why")
				t.eq(fake.planned, 3, "tried MAX_FAILS times")
				t.eq(fake.navs, 3, "a failed plan did not get a fresh grid next try (PRELIVE 2026-10-22)")
				t.assert(os.clock() - t0 < 2, "took too long to give up")
				fake.reachable = true
				local here = true
				task.delay(0.2, function() here = false end)
				ok, why = Chase.run(fake, m, {
					target = function() return if here then Vector3.new(40, 0, 0) else nil end,
					alive = function() return true end,
					reach = 3, move = move, checkEvery = 0.1, deadline = 10,
				})
				t.eq(why, "gone", "she left mid-walk")
				local on = true
				task.delay(0.2, function() on = false end)
				ok, why = Chase.run(fake, m, {
					target = function() return Vector3.new(-40, 0, 0) end,
					alive = function() return on end,
					reach = 3, move = move, checkEvery = 0.1, deadline = 10,
				})
				t.eq(why, "dead", "the scene ended")
				t.eq(Chase.drifted(Vector3.new(0, 5, 0), Vector3.new(2, 0, 0), 2.5), false, "2 studs (height ignored)")
				t.eq(Chase.drifted(Vector3.zero, Vector3.new(3, 0, 0), 2.5), true, "3 studs")
			end,
		},
		{
			name = "chase (2026-10-21): every go-to-player NPC uses it (bear, firefighter, HR, officer, collector)",
			run = function(t)
				local s = sp(t)
				-- the mixins require Chase at load; a live scene records its stats
				-- as rec.chase. Here: the module is there and the set piece has the
				-- planner it needs.
				t.assert(game:GetService("ServerScriptService").Server.Services:FindFirstChild("Chase"), "no Services.Chase")
				t.assert(typeof(s._standOff) == "function" and typeof(s._nav) == "function", "SetPieces has no _standOff/_nav")
				t.assert(typeof(t.Config.CHASE) == "table", "no Config.CHASE")
			end,
		},
		{
			name = "config: the block, the lines, deadpan, nothing announced",
			run = function(t)
				local OC = t.Config.OFFICE_COMEDY
				t.assert(OC and OC.GRR_MONDAYS and OC.MANGO and OC.REPLY_ALL, "Config.OFFICE_COMEDY missing")
				local lines = OC.REPLY_ALL.LINES
				t.assert(#lines >= 15, "only " .. #lines .. " reply-all lines")
				for i, row in ipairs(lines) do
					t.assert(type(row[1]) == "string" and type(row[2]) == "string", "line " .. i)
					t.assert(not row[1]:find("!") and not row[2]:find("!"), "an exclamation mark in line " .. i)
				end
				for _, s in ipairs(OC.MANGO.LAUGH_LINES) do t.assert(not s:find("!"), s) end
				t.assert(OC.MANGO.LAUGH >= 10, "the laugh is not too long enough")
				-- none of the three is a Fortune / colour row (those telegraph)
				for _, e in ipairs(t.Config.COLOUR_EVENTS) do
					t.assert(e.id ~= "GRR_MONDAYS" and e.id ~= "ANOTHER_MANGO" and e.id ~= "REPLY_ALL", e.id .. " is a colour row")
				end
			end,
		},
		{
			name = "schedule: GRR MONDAYS on day 1 only, and only on runs the director picked",
			run = function(t)
				local s = sp(t)
				-- OCT6 F1: GRR MONDAYS is a chance per run (EventDirector:runPlan);
				-- a run the director said no to plans none
				local dir = t.svc.director
				if dir and dir.forceRun then
					t.cleanup(function() dir.runForce = nil end)
					dir:forceRun({ grr = false })
					t.startRun()
					t.assert(s.officePlan and s.officePlan.day == 1, "no plan for day 1")
					t.eq(s.officePlan.grr, nil, "GRR MONDAYS planned on a run without it")
					t.bell()
					dir:forceRun({ grr = true })
				else
					t.log("no live director: GRR rolls its own chance")
				end
				t.startRun()
				local plan = s.officePlan
				t.assert(plan and plan.day == 1, "no plan for day 1")
				t.assert(plan.grr ~= nil, "GRR MONDAYS not planned on day 1 of a run that has it")
				local G = t.Config.OFFICE_COMEDY.GRR_MONDAYS
				t.assert(plan.grr >= G.AT_MIN and plan.grr <= G.AT_MAX, ("planned at %.0f s, outside %d-%d"):format(plan.grr, G.AT_MIN, G.AT_MAX))
				t.log(("day 1 plan: grr %.0fs mango %s reply %s"):format(plan.grr, tostring(plan.mango), tostring(plan.reply)))
				t.assert(s:_officeQuiet(), "the quiet provider does not see the test runner's quiet")
				t.bell()
				t.nextDay()
				plan = s.officePlan
				t.assert(plan and plan.day == 2, "no plan for day 2")
				t.eq(plan.grr, nil, "GRR MONDAYS planned on day 2")
			end,
		},
		{
			name = "grr mondays: printer, white-out head to toe, bottle, photo, the TV; all back at the bell",
			slow = true,
			timeout = 90,
			run = function(t)
				local s = sp(t)
				local plr, char = t.needCharacter()
				t.startRun()
				local before = snapshot(char)
				local mark = os.clock()
				t.assert(s:grrMondays(plr) == plr, "refused")
				local rec = s.grrRec
				t.assert(rec.printer, "PRN_Printer not found")
				t.waitFor(function() return rec.burst end, 3, "the printer did not burst")
				t.assert(rec.burstEmitter and rec.burstEmitter.Enabled, "the burst emitter is not on")
				t.waitFor(function() return rec.hit end, 6, "the toner never landed")
				t.wait(0.3)
				local cyan, total, worst = 0, 0, 0
				for _, d in ipairs(char:GetDescendants()) do
					if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
						total += 1
						if inked(d.Color) then cyan += 1 end
						worst = math.max(worst, cyanDist(d.Color))
					end
				end
				t.log(("%d/%d parts white-out (furthest %.3f a channel)"):format(cyan, total, worst))
				t.eq(cyan, total, "not head to toe")
				-- P1 (2026-10-04): WHITE, not cyan: off-white, near-neutral, matte
				t.assert(lum(CYAN) > 0.9, "the coat is not white")
				t.assert(math.max(CYAN.R, CYAN.G, CYAN.B) - math.min(CYAN.R, CYAN.G, CYAN.B) < 0.06, "the coat is tinted, not white")
				local shirts, faces = 0, 0
				for _, d in ipairs(char:GetDescendants()) do
					if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
						t.eq(d.Material, Enum.Material.SmoothPlastic, d.Name .. " not matte")
						t.eq(d.Reflectance, 0, d.Name .. " shiny")
					end
					if d:IsA("MeshPart") and d.Name ~= "HumanoidRootPart" then t.eq(d.TextureID, "", d.Name .. " still textured") end
					if d:IsA("Shirt") then shirts += 1 t.eq(d.ShirtTemplate, "", "the shirt is not white") end
					if d:IsA("Pants") then shirts += 1 t.eq(d.PantsTemplate, "", "the trousers are not white") end
					if d:IsA("ShirtGraphic") then t.eq(d.Graphic, "", "the t-shirt is not white") end
					if d:IsA("SpecialMesh") then t.eq(d.TextureId, "", d:GetFullName() .. " still textured") end
					if d:IsA("SurfaceAppearance") then
						-- a dynamic head's SurfaceAppearance is its face: it stays
						if d.Parent and d.Parent.Name == "Head" then faces += 1
						else t.fail(d:GetFullName() .. " still on (darkens the white)") end
					end
					if d:IsA("Decal") then
						local key = d:GetFullName() .. "#" .. d.ClassName
						if d.Parent and d.Parent.Name == "Head" and d.Name:lower() == "face" then
							faces += 1
							-- PG: nothing lingers on the face
							t.eq(d.Color3, before[key .. ".Color3"], "the face was tinted")
							t.eq(d.Transparency, before[key .. ".Transparency"], "the face was covered")
						else
							t.eq(d.Transparency, 1, d:GetFullName() .. " not covered")
						end
					end
				end
				t.log(("clothing layers whited: %d; face untouched: %d"):format(shirts, faces))
				-- the WHITE-OUT bottle drops off them and rolls away
				local bottle = rec.bottle
				t.assert(bottle and bottle.Parent and bottle.Name == "GRR_WhiteOutBottle", "no WHITE-OUT bottle")
				local bb = bottle.PrimaryPart :: BasePart
				local words = bottle:FindFirstChild("GRR_BottleWords", true)
				t.assert(words and words:IsA("SurfaceGui"), "the bottle is not labelled (SurfaceGui)")
				t.eq((words:FindFirstChildOfClass("TextLabel") :: TextLabel).Text, "WHITE-OUT", "the bottle's label")
				t.assert(not bb.Anchored, "the bottle is anchored: it cannot roll")
				local p0 = rec.bottleFrom or bb.Position
				t.wait(1.2)
				local rolled = (Vector3.new(bb.Position.X, 0, bb.Position.Z) - Vector3.new(p0.X, 0, p0.Z)).Magnitude
				t.log(("bottle rolled %.2f studs in 1.2 s, spin %.1f rad/s, now y %.2f"):format(rolled,
					bb.AssemblyAngularVelocity.Magnitude, bb.Position.Y))
				t.assert(rolled > 0.5, "the bottle did not roll away")
				t.assert(s:isTonered(plr.Name), "no toner record")
				-- playtest 2026-10-03 (W2): the photographer is a teddy bear
				t.waitFor(function() return rec.photographer ~= nil end, 20, "no photographer came")
				local bear = rec.photographer
				t.assert(rec.bear and bear.Name == "GRR_Bear", "the photographer is not the bear: " .. bear.Name)
				local _, bsize = bear:GetBoundingBox()
				t.log(("bear %.2f x %.2f x %.2f, %d parts, teddy rig %s"):format(bsize.X, bsize.Y, bsize.Z,
					#bear:GetChildren(), tostring(rec.teddy)))
				t.assert(bsize.Y > 2.6 and bsize.Y < 4, "a teddy bear is about 3 studs tall: " .. bsize.Y)
				-- OCT6 F6: the owner's catalog Teddy Bear (NpcFactory NPC_TeddyBear) when built
				local tplTeddy = game:GetService("ServerStorage"):FindFirstChild("SetPieces")
				tplTeddy = tplTeddy and tplTeddy:FindFirstChild("NPC_TeddyBear")
				if tplTeddy then
					t.assert(rec.teddy == true and bear:GetAttribute("Teddy") == true, "NPC_TeddyBear is built but the old bear came")
					for _, n in ipairs({ "Head", "UpperTorso", "RightHand" }) do
						t.assert(bear:FindFirstChild(n), "the teddy has no " .. n)
					end
					for _, d in ipairs(bear:GetDescendants()) do
						if d:IsA("BasePart") then t.assert(d.Anchored, d.Name .. " is not anchored: it would fall") end
					end
				else
					t.eq(bear:FindFirstChildOfClass("Humanoid"), nil, "the bear is a rig")
					for _, n in ipairs({ "GRR_BearHead", "GRR_BearMuzzle", "GRR_BearEar", "GRR_BearArmR", "GRR_BearBelly" }) do
						t.assert(bear:FindFirstChild(n), "the bear has no " .. n)
					end
				end
				t.waitFor(function() return rec.photographed >= 2 end, 45, "never photographed")
				t.log(("photographed from %.2f studs"):format(rec.reached or -1))
				local phone = bear:FindFirstChild("GRR_Phone") :: BasePart?
				if rec.teddy then
					-- OCT6 F6: the teddy's right hand holds it
					local hand = bear:FindFirstChild("RightHand") :: BasePart?
					t.assert(phone and hand, "no phone in the paw")
					t.assert((phone.Position - hand.Position).Magnitude < 0.9, "the phone is not in his paw")
				else
					local arm = bear:FindFirstChild("GRR_BearArmR") :: BasePart?
					t.assert(phone and arm, "no phone in the paw")
					t.assert((phone.Position - (arm.CFrame * CFrame.new(0, -0.4, 0)).Position).Magnitude < 0.5, "the phone is not in his paw")
				end
				t.assert(phone.Position.Y > 1.6, ("the phone is not held up (%.2f)"):format(phone.Position.Y))
				-- every screen: the post on FACEPLATE, then the TV
				t.waitFor(function() return rec.faceplate end, 4, "no FACEPLATE post")
				local fp = nil
				for _, e in ipairs(s.fxLog) do
					if e.kind == "faceplate" and e.at >= mark then fp = e end
				end
				t.assert(fp and fp.p.who == plr.Name and fp.p.text == "GRR MONDAYS", "no GRR MONDAYS post packet")
				t.waitFor(function() return rec.tv end, 18, "the TV never cut")
				t.assert(rec.tvAt > rec.faceplateAt + 5, "the TV cut over the post")
				local tv = nil
				for _, e in ipairs(s.fxLog) do
					if e.kind == "throwback" and e.at >= mark and e.p.head == "#GRRMONDAYS" then tv = e end
				end
				t.assert(tv and tv.p.toner == true and tv.p.who == plr.Name, "no #GRRMONDAYS toner packet")
				noBannerSince(t, s, mark)
				t.bell()
				t.waitFor(function() return bear.Parent == nil end, 3, "the bear outlived the bell")
				t.waitFor(function() return not s:isTonered(plr.Name) end, 3, "still tonered after the bell")
				local after = snapshot(char)
				local diffs = 0
				for k, v in pairs(before) do
					if after[k] ~= nil and after[k] ~= v then
						diffs += 1
						if diffs <= 3 then t.log("not restored: " .. k) end
					end
				end
				t.eq(diffs, 0, "values not restored exactly")
				t.assert(char:FindFirstChild("GRR_Dust", true) == nil, "the dust is still on")
				t.assert(bottle.Parent == nil, "the bottle outlived the bell")
				local parked = game:GetService("ServerStorage"):FindFirstChild("GRR_WhiteOutParked")
				t.eq(parked and #parked:GetChildren() or 0, 0, "something left parked")
			end,
		},
		{
			name = "grr mondays: a costume over the white-out keeps it white; all back after",
			slow = true,
			timeout = 60,
			run = function(t)
				local s = sp(t)
				local plr, char = t.needCharacter()
				local hum = char:FindFirstChildOfClass("Humanoid")
				t.startRun()
				local NpcFactory = require(game:GetService("ServerScriptService").Server.Services.NpcFactory)
				t.assert(NpcFactory.__inkWrapped, "applyCostume is not wrapped by OfficeComedy")
				local before = snapshot(char)
				t.assert(s:_tonerOn(plr), "could not ink")
				local function allCyan(label: string)
					local bad, total = 0, 0
					for _, d in ipairs(char:GetDescendants()) do
						if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
							total += 1
							if not inked(d.Color) then
								bad += 1
								if bad <= 3 then t.log(label .. ": not white " .. d.Name) end
							end
						end
					end
					t.log(("%s: %d/%d parts white"):format(label, total - bad, total))
					t.eq(bad, 0, label .. ": the costume undid the ink")
				end
				local restore = NpcFactory.applyCostume(hum, "CAT_TAIL")
				t.assert(restore, "the costume did not go on")
				t.wait(0.4)
				allCyan("costume on")
				restore()
				t.wait(0.4)
				allCyan("costume off")
				t.assert(s:_tonerOff(plr.Name, "test"), "no ink to take off")
				t.wait(0.2)
				local after = snapshot(char)
				local diffs = 0
				for k, v in pairs(before) do
					if after[k] ~= nil and after[k] ~= v then
						diffs += 1
						if diffs <= 3 then t.log("not restored: " .. k) end
					end
				end
				t.eq(diffs, 0, "values not restored exactly after costume + ink")
				t.bell()
			end,
		},
		{
			name = "grr mondays: the toner record goes on a respawn",
			slow = true,
			timeout = 40,
			run = function(t)
				local s = sp(t)
				local plr = t.needCharacter()
				t.startRun()
				local ok = s:_tonerOn(plr)
				t.assert(ok, "could not tint")
				plr:LoadCharacter()
				t.waitFor(function() return not s:isTonered(plr.Name) end, 10, "the record outlived the respawn")
				t.waitFor(function() return plr.Character and plr.Character:FindFirstChild("HumanoidRootPart") end, 10, "no new character")
				t.bell()
			end,
		},
		{
			name = "another mango: he asks, the floor laughs bent double for far too long",
			slow = true,
			timeout = 150,
			run = function(t)
				local s = sp(t)
				t.needCharacter()
				t.startRun()
				local mark = os.clock()
				t.assert(s:anotherMango(), "refused")
				local rec = s.mangoRec
				t.waitFor(function() return rec.asked end, 70, "he never asked")
				local asked = false
				for _, e in ipairs(s.sayLog or {}) do
					if e.at >= mark and e.text == t.Config.OFFICE_COMEDY.MANGO.ASK then asked = true end
				end
				t.assert(asked, "the ask never went to the clients")
				t.assert(rec.mangoOnFloor, "the mango did not leave the desk")
				t.log(("sawed %d frames"):format(rec.cut))
				t.waitFor(function() return rec.laughing end, 5, "nobody laughed")
				t.log(("%d laughing"):format(rec.laughers))
				t.assert(rec.laughers >= 6, "not the whole floor: " .. rec.laughers)
				-- holding their stomachs: both hands near the middle, in front
				t.wait(1)
				local holding, checked = 0, 0
				for _, m in ipairs(rec.crowd) do
					local ut, rh, lh = m:FindFirstChild("UpperTorso"), m:FindFirstChild("RightHand"), m:FindFirstChild("LeftHand")
					if ut and rh and lh then
						checked += 1
						local r = ut.CFrame:PointToObjectSpace(rh.Position)
						local l = ut.CFrame:PointToObjectSpace(lh.Position)
						if math.abs(r.X) < 0.6 and math.abs(l.X) < 0.6 and r.Z < 0 and l.Z < 0 then holding += 1 end
					end
				end
				t.log(("%d/%d holding their stomachs"):format(holding, checked))
				t.assert(holding >= math.ceil(checked * 0.75), "hands not on stomachs")
				t.waitFor(function() return rec.laughEnd end, 30, "they never stopped")
				local len = rec.laughEnd - rec.laughStart
				t.log(("laughed %.1fs"):format(len))
				t.assert(len >= 11, "not too long enough: " .. len)
				local bent = 0
				for _, b in ipairs(rec.maxBend) do if b >= math.rad(25) then bent += 1 end end
				t.log(("bends (deg): %s"):format(table.concat((function()
					local o = {} for _, b in ipairs(rec.maxBend) do table.insert(o, ("%.0f"):format(math.deg(b))) end return o end)(), " ")))
				t.assert(bent >= math.ceil(rec.laughers / 2), "not bent over: " .. bent)
				t.waitFor(function() return rec.second end, 30, "no second mango")
				noBannerSince(t, s, mark)
				t.bell()
				t.waitFor(function() return rec.mango2 == nil or rec.mango2.Parent == nil end, 3, "the mango outlived the bell")
				t.assert(rec.intern == nil or rec.intern.Parent == nil, "the intern outlived the bell")
			end,
		},
		{
			-- W3 (playtest 2026-10-03): the crowd walked through a wall to reach
			-- the spare desk's room. Now: a table in the middle of the open
			-- floor, and every walk-in a planned route, none through a wall,
			-- a desk or the table.
			name = "another mango: staged mid-floor; no route through a wall, a desk or the table",
			slow = true,
			timeout = 60,
			run = function(t)
				local s = sp(t)
				t.needCharacter()
				t.startRun()
				t.assert(s:anotherMango(), "refused")
				local rec = s.mangoRec
				t.waitFor(function() return rec.routes ~= nil or rec.done end, 15, "no routes planned")
				t.assert(rec.routes, "the scene gave up before planning (" .. tostring(rec.done) .. ")")
				t.assert(rec.tableAt, "not staged at the mid-floor table (fell back to a desk)")
				local centre = Vector3.new(3, 0, 0)
				local off = t.geo.flat(rec.tableAt, centre)
				t.log(("table at %s, %.1f studs from the floor's centre; %d routes"):format(tostring(rec.tableAt), off, #rec.routes))
				t.assert(off <= 20, "the table is not in the middle of the floor: " .. off)
				t.assert(rec.tableAt.X > -30 and rec.tableAt.X < 26 and rec.tableAt.Z > -26 and rec.tableAt.Z < 38,
					"the table is outside the open floor")
				local tbl = rec.desk
				t.assert(tbl and tbl.Parent, "no table model")
				t.near(t.geo.minY(tbl), 0, 0.12, "the table stands on the floor")
				local hits = t.geo.overlaps(tbl, nil, 0.08)
				t.assert(#hits == 0, "the table intersects: " .. table.concat(hits, "; "))
				t.assert(#rec.routes >= 7, "most of the crowd has no route: " .. #rec.routes)
				-- every leg of every route, swept 1 stud wide, knee to head height
				local params = OverlapParams.new()
				params.FilterType = Enum.RaycastFilterType.Exclude
				params.FilterDescendantsInstances = t.geo.defaultExclude()
				local bad = {}
				for ri, route in ipairs(rec.routes) do
					for i = 1, #route - 1 do
						local a, b = route[i], route[i + 1]
						local d = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
						local len = d.Magnitude - 0.6
						if len > 0.05 then
							local mid = Vector3.new((a.X + b.X) / 2, 0.5 + 1.7, (a.Z + b.Z) / 2)
							for _, hit in ipairs(workspace:GetPartBoundsInBox(CFrame.lookAt(mid, mid + d), Vector3.new(1, 3.4, len), params)) do
								if not (hit.Transparency >= 1 and not hit.CanCollide) then
									local owner = hit:FindFirstAncestorOfClass("Model")
									table.insert(bad, ("route %d leg %d: %s (%s)"):format(ri, i, hit.Name, owner and owner.Name or "-"))
									break
								end
							end
						end
					end
				end
				t.assert(#bad == 0, "a route goes through something: " .. table.concat(bad, "; "))
				t.bell()
				t.wait(0.3)
				t.eq(tbl.Parent, nil, "the table outlived the bell")
			end,
		},
		{
			name = "reply all: the mail, the recall, the reply; scripted lines; no banner",
			slow = true,
			timeout = 40,
			run = function(t)
				local s = sp(t)
				local plr = t.needPlayer()
				t.startRun()
				local mark = os.clock()
				t.assert(s:replyAll(plr, 1) == plr, "refused")
				local rec = s.replyRec
				local row = t.Config.OFFICE_COMEDY.REPLY_ALL.LINES[1]
				t.eq(rec.sent[1].subject, row[1], "subject")
				t.eq(rec.sent[1].body, row[2], "body")
				t.eq(rec.sent[1].who, plr.Name, "sender")
				t.waitFor(function() return rec.done end, 20, "the thread never finished")
				t.eq(#rec.sent, 3, "mail, recall, reply")
				t.eq(rec.sent[2].step, "recall", "second is the recall")
				t.log(rec.sent[1].from .. " / " .. rec.sent[1].subject .. " / " .. rec.sent[1].body)
				t.log(rec.sent[3].from .. " / " .. rec.sent[3].body)
				noBannerSince(t, s, mark)
				t.bell()
			end,
		},
	},
}
