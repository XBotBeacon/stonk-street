--!nonstrict
--[[
	Stunts — the four once-a-day cosmetics (Services/Stunts.luau).

	Written against code, never run, when their entry was filed. Everything
	here goes through Stunts:devFire / devTip, which are Studio-only and
	exist precisely so a probe never has to buy or equip anything — i.e.
	never writes the DataStore. Every test therefore needs Studio and a live
	character (the stunts are fired FROM a player: confetti over their head,
	three men on their trail, lunch at their desk).

	The claims:
	  confetti   a host just over the head, four emitters on for BURST then
	             off, the host gone after BURST + LIFETIME + 1
	  ledger     once per TRADING phase per player; the bell re-arms it
	  entourage  exactly ENTOURAGE.COUNT rigs, NOTHING on them collidable,
	             touchable or queryable, anchored roots, no SEC props left
	  PA         six lines; 7, 0, 2.5 and junk refused server-side
	  lobster    the plate lands exactly on its spot on the desk; the tip
	             debits exactly tipAmount(), once, attributed to the tipper
	  the bell   empties Workspace.BrokeStreet_Stunts and refuses new stunts
	             until the next TRADING
	  LARP (2026-09-30)
	  screenshot the improved number is >= FLOOR x MULT_MIN, rounded; the
	             real one is the ledger's
	  jet set    clear of the furniture, on the floor, a photographer with a
	             camera; the likes climb to ~LIKES_PEAK then lose DROP
	  rental     narrower than the lift doors; parks clear; collected
	  boxes      COUNT bags on the floor, apart, each with LOOK INSIDE; the
	             line goes to the one who looked
	  course     PROP — NOT LEGAL TENDER on the card; ROWS x PER_ROW students
	  followers  COUNT identical interns; a rise in the Bank is a round of
	             applause, a fall is not
	  party      the booth clear; the ball comes down and stays over head
	             height; DJ + crowd arrive; sparklers lit; everyone leaves
	  wearables  the watch at the right wrist, the ice on the front of the chest
	  light show (2026-10-04, HANDOFF §2 item 6)
	  entourage  four escort lasers in their own model, riding with the
	             player, sweeping, gone after SHOW.SECONDS; the bell takes it
	  followers  four feed lasers lit on arrival, dark after SHOW.SECONDS,
	             lit again for a round of applause, dark after it; the bell
]]

local FOLDER = "BrokeStreet_Stunts"

local function setup(t)
	t.needStudio("Stunts:devFire")
	local st = t.needService("stunts")
	local plr, char, root = t.needCharacter()
	return st, plr, char, root
end

local function folder()
	return workspace:FindFirstChild(FOLDER)
end

-- `only`, if given, is the part names that count (the lunch's dome is a
-- sphere mesh centred on the plate and deliberately sunk into it, so the
-- plate's underside is the Rim and the Plate, not the lowest part).
local function visibleMinY(model, only)
	local m = math.huge
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") and p.Transparency < 1 and (only == nil or table.find(only, p.Name)) then
			local cf, size = p.CFrame, p.Size
			local h = size / 2
			for _, sx in ipairs({ -1, 1 }) do
				for _, sy in ipairs({ -1, 1 }) do
					for _, sz in ipairs({ -1, 1 }) do
						m = math.min(m, (cf * Vector3.new(sx * h.X, sy * h.Y, sz * h.Z)).Y)
					end
				end
			end
		end
	end
	return m
end

return {
	suite = "Stunts",
	order = 70,
	tests = {
		{
			name = "confetti fires from just over the head and cleans itself up",
			run = function(t)
				local st, plr, _, root = setup(t)
				local CONF = t.Config.STUNTS.CONFETTI
				t.startRun()
				t.eq(st:devFire(plr.Name, "CONFETTI_CANNON", nil, false), "fired CONFETTI_CANNON for " .. plr.Name, "devFire")
				local host = folder() and folder():FindFirstChild("STN_Confetti_" .. plr.Name)
				t.assert(host and host:IsA("BasePart"), "no STN_Confetti_" .. plr.Name .. " in " .. FOLDER)
				local dy = host.Position.Y - root.Position.Y
				t.log(("host %.2f above the root, %.2f to the side"):format(dy, t.geo.flat(host.Position, root.Position)))
				t.near(dy, CONF.HEIGHT, 0.6, "host height above HumanoidRootPart")
				t.assert(t.geo.flat(host.Position, root.Position) < 1.5, "the host is not over the player")
				t.assert(host.Anchored and not host.CanCollide and not host.CanTouch and not host.CanQuery,
					"the host is not inert")
				local emitters = {}
				for _, d in ipairs(host:GetChildren()) do
					if d:IsA("ParticleEmitter") then table.insert(emitters, d) end
				end
				t.eq(#emitters, 4, "emitters (gold, white, red, teal)")
				for _, e in ipairs(emitters) do t.eq(e.Enabled, true, e.Name .. " enabled during the burst") end
				t.wait(CONF.BURST + 0.3)
				for _, e in ipairs(emitters) do t.eq(e.Enabled, false, e.Name .. " still on after the burst") end
				local t0 = os.clock()
				t.waitFor(function() return host.Parent == nil end, CONF.LIFETIME + 3, "the confetti host was never removed")
				t.log(("host removed %.2fs after the burst ended"):format(os.clock() - t0))
				t.eq(st:stageCount(), 0, "stunt folder after the confetti")
			end,
		},
		{
			name = "a stunt is once a day, and the bell re-arms it",
			run = function(t)
				local st, plr = setup(t)
				t.startRun()
				t.eq(st:usedToday(plr.Name), "nil", "ledger at the start of a day")
				t.eq(st:devFire(plr.Name, "PA_ANNOUNCEMENT", 1, true), "fired PA_ANNOUNCEMENT for " .. plr.Name, "first of the day")
				t.eq(st:usedToday(plr.Name), "PA_ANNOUNCEMENT", "ledger after the first")
				t.eq(st:devFire(plr.Name, "CONFETTI_CANNON", nil, true), "refused: ALREADY DONE TODAY", "a second stunt the same day")
				t.eq(st:devFire(plr.Name, "PA_ANNOUNCEMENT", 2, true), "refused: ALREADY DONE TODAY", "the same stunt again")
				t.bell()
				t.eq(st:devFire(plr.Name, "PA_ANNOUNCEMENT", 1, false), "refused: THE MARKET IS CLOSED", "a stunt in the shop")
				t.nextDay()
				t.eq(st:usedToday(plr.Name), "nil", "ledger on day 2")
				t.eq(st:devFire(plr.Name, "PA_ANNOUNCEMENT", 3, true), "fired PA_ANNOUNCEMENT for " .. plr.Name, "day 2's stunt")
			end,
		},
		{
			name = "the entourage is three rigs with nothing collidable",
			run = function(t)
				local st, plr = setup(t)
				local want = t.Config.STUNTS.ENTOURAGE.COUNT
				t.startRun()
				t.eq(st:devFire(plr.Name, "ENTOURAGE", nil, false), "fired ENTOURAGE for " .. plr.Name, "devFire")
				local crew = st.crews[plr.Name]
				t.assert(crew, "no crew recorded for " .. plr.Name)
				t.eq(#crew.rigs, want, "rigs in the crew")
				local solid, parts, secProps = {}, 0, {}
				for i, rig in ipairs(crew.rigs) do
					local m = rig.model
					t.eq(m.Parent, folder(), "rig " .. i .. " parent")
					t.eq(m.Name, ("STN_Entourage_%s_%d"):format(plr.Name, i), "rig " .. i .. " name")
					t.eq(m:GetAttribute("BSOwner"), plr.Name, "rig " .. i .. " BSOwner")
					t.assert(rig.root.Anchored, "rig " .. i .. "'s root is not anchored")
					for _, d in ipairs(m:GetDescendants()) do
						if d:IsA("BasePart") then
							parts += 1
							-- The Humanoid forces CanCollide back on for its
							-- torso, so the question is not "is CanCollide off"
							-- but "can this part hit a player": the collision
							-- group decides that (shared/ActorCollision).
							local hitsPlayers = d.CanCollide and game:GetService("PhysicsService")
								:CollisionGroupsAreCollidable(d.CollisionGroup, "BS_Players")
							if hitsPlayers or d.CanTouch or d.CanQuery then
								table.insert(solid, ("%d:%s(C=%s T=%s Q=%s)"):format(i, d.Name,
									tostring(d.CanCollide), tostring(d.CanTouch), tostring(d.CanQuery)))
							end
							if d ~= rig.root and d.Anchored then
								table.insert(solid, i .. ":" .. d.Name .. " anchored (it cannot animate)")
							end
						end
						local n = string.lower(d.Name)
						for _, pat in ipairs({ "clip", "lanyard", "badge", "board" }) do
							if (d:IsA("BasePart") or d:IsA("Accessory") or d:IsA("Model")) and string.find(n, pat, 1, true) then
								table.insert(secProps, i .. ":" .. d.Name)
							end
						end
					end
					t.assert(m:FindFirstChild("STN_Shades", true) or m:GetAttribute("NpcRole") == "bodyguard",
						"rig " .. i .. " has no sunglasses")
					local hum = m:FindFirstChildOfClass("Humanoid")
					if hum then
						t.eq(hum.DisplayDistanceType, Enum.HumanoidDisplayDistanceType.None, "rig " .. i .. " shows its name")
					end
				end
				t.log(("%d parts across %d rigs"):format(parts, #crew.rigs))
				t.assert(#solid == 0, "not inert: " .. table.concat(solid, ", "))
				t.assert(#secProps == 0, "SEC props left on the entourage: " .. table.concat(secProps, ", "))
				t.eq(st:devFire(plr.Name, "ENTOURAGE", nil, false), "refused: THEY ARE ALREADY HERE", "a second entourage")
				t.bell()
				t.eq(st.crews[plr.Name], nil, "crew after the bell")
				t.eq(st:stageCount(), 0, "stunt folder after the bell")
			end,
		},
		{
			name = "the PA reads only its own six lines",
			run = function(t)
				local st, plr = setup(t)
				local n = #t.Config.STUNTS.PA.LINES
				t.startRun()
				for _, bad in ipairs({ n + 1, 0, -1, 2.5, "seven", {} }) do
					t.eq(st:devFire(plr.Name, "PA_ANNOUNCEMENT", bad, false), "refused: PICK A LINE",
						"PA line " .. t.fmt(bad))
				end
				t.eq(st:usedToday(plr.Name), "nil", "a refused PA was written to the ledger")
				t.eq(st:devFire(plr.Name, "PA_ANNOUNCEMENT", n, false), "fired PA_ANNOUNCEMENT for " .. plr.Name, "line " .. n)
				t.eq(st:devFire(plr.Name, "PA_ANNOUNCEMENT", "1", false), "fired PA_ANNOUNCEMENT for " .. plr.Name,
					"a numeric string is a line number")
				t.eq(st:stageCount(), 0, "the PA put something on the floor")
			end,
		},
		{
			name = "the lobster lands on the desk and the tip is charged once",
			slow = true,
			run = function(t)
				local st, plr = setup(t)
				local bank = t.svc.bank
				t.startRun()
				t.eq(st:devFire(plr.Name, "LOBSTER_LUNCH", nil, false), "fired LOBSTER_LUNCH for " .. plr.Name, "devFire")
				local scene = st.lunches[plr.Name]
				t.assert(scene, "no lunch scene")
				t.waitFor(function() return scene.state == "waiting" end, 60,
					"the waiter never reached the desk (" .. st:waiterReport(plr.Name) .. ")")
				t.log(st:waiterReport(plr.Name))
				local lunch = scene.lunch
				t.assert(lunch and lunch.Parent, "no lunch on the desk")
				t.near((lunch:GetPivot().Position - scene.plateAt.Position).Magnitude, 0, 0.001, "plate on its spot")
				local furn = workspace.BrokeStreet_Map.Furnishings
				local station = furn:FindFirstChild(scene.station)
				local top = station and station:FindFirstChild("DSK_Top", true)
				t.assert(top, "no DSK_Top on " .. tostring(scene.station))
				t.assert(lunch:FindFirstChild("Rim") and lunch:FindFirstChild("Plate"), "the lunch has no Rim / Plate")
				t.near(visibleMinY(lunch, { "Rim", "Plate" }), t.geo.maxY(top), 0.03, "the plate's underside vs DSK_Top")
				local hits = t.geo.overlaps(lunch, { station:FindFirstChild("DSK_Desk") }, 0.03)
				t.assert(#hits == 0, "the lunch intersects the desk dressing: " .. table.concat(hits, "; "))
				t.waitFor(function() return scene.prompt ~= nil end, 3, "no TIP THE WAITER prompt")

				local want = st:tipAmount()
				local C = t.Config.STUNTS.LOBSTER
				local q = tonumber(t.svc.round.quota) or 0
				t.eq(want, math.max(math.floor(q * C.TIP_FRACTION / C.TIP_ROUND + 0.5) * C.TIP_ROUND, C.TIP_MIN), "tipAmount")
				local b0 = bank:balance()
				t.eq(st:devTip(plr.Name, plr.Name), "tipped", "devTip")
				t.eq(bank:balance(), b0 - want, "Bank after the tip")
				t.eq(bank:history(1)[1].who, plr.Name, "the tip is attributed to the tipper")
				t.eq(st:devTip(plr.Name, plr.Name), "refused: HE IS NOT WAITING", "a second tip")
				t.eq(bank:balance(), b0 - want, "Bank after a second tip")
				t.bell()
				t.eq(st:stageCount(), 0, "stunt folder after the bell")
				t.eq(st.lunches[plr.Name], nil, "lunch scene after the bell")
			end,
		},

		-- ═══════════════════════════════════════════════════════════════
		-- THE LARP STUNTS (2026-09-30)
		-- ═══════════════════════════════════════════════════════════════
		{
			name = "the larp stunts are sold as stunts and are once a day like the rest",
			run = function(t)
				local st, plr = setup(t)
				local ids = { "SCREENSHOT", "JET_SET", "RENTAL", "BOXES", "COURSE", "FOLLOWERS", "PARTY" }
				local byId = {}
				for _, c in ipairs(t.Config.COSMETICS) do byId[c.id] = c end
				for _, id in ipairs(ids) do
					local c = byId[id]
					t.assert(c, id .. " is not in Config.COSMETICS")
					t.eq(c.kind, "stunt", id .. " kind")
					t.assert(type(c.desc) == "string" and not c.desc:find("!"), id .. " desc")
				end
				t.eq(byId.THE_WATCH and byId.THE_WATCH.kind, "wrist", "THE_WATCH slot")
				t.eq(byId.THE_ICE and byId.THE_ICE.kind, "neck", "THE_ICE slot")
				t.startRun()
				t.eq(st:devFire(plr.Name, "SCREENSHOT", nil, true), "fired SCREENSHOT for " .. plr.Name, "first of the day")
				t.eq(st:devFire(plr.Name, "BOXES", nil, true), "refused: ALREADY DONE TODAY", "a second one the same day")
			end,
		},
		{
			name = "the screenshot posts an improved number with the real one in the small print",
			run = function(t)
				local st, plr = setup(t)
				local S = t.Config.STUNTS.FLEX.SCREENSHOT
				t.startRun()
				t.svc.round.dayTrades = { { who = plr.Name, net = -3150 } }
				t.eq(st:devFire(plr.Name, "SCREENSHOT", nil, false), "fired SCREENSHOT for " .. plr.Name, "devFire")
				local e = st.flexLog[#st.flexLog]
				t.eq(e.id, "SCREENSHOT", "logged")
				t.log(("fake %d, real %d"):format(e.fake, e.real))
				t.eq(e.real, -3150, "the real number is the ledger's")
				t.assert(e.fake >= S.FLOOR * S.MULT_MIN, ("the improved number is only %d"):format(e.fake))
				t.eq(e.fake % 1000, 0, "the improved number is rounded the way improved numbers are")
				t.eq(st:stageCount(), 0, "the screenshot put something on the floor")
			end,
		},
		{
			name = "the jet set stands clear of the furniture and its likes climb, then drop",
			slow = true,
			timeout = 50,
			run = function(t)
				local st, plr = setup(t)
				local J = t.Config.STUNTS.FLEX.JET_SET
				t.startRun()
				t.eq(st:devFire(plr.Name, "JET_SET", nil, false), "fired JET_SET for " .. plr.Name, "devFire")
				local scene = st.flex[plr.Name]
				t.assert(scene and scene.model and scene.model.Parent, "no jet set")
				local _, size = scene.model:GetBoundingBox()
				t.log(("scale %.2f, %.1f x %.1f x %.1f"):format(scene.scale, size.X, size.Y, size.Z))
				t.assert(scene.scale >= 1.25, ("the set is only at scale %.2f (the owner: make it bigger)"):format(scene.scale))
				-- the photographer stands on the floor; it is the set that must be clear
				local hits = t.geo.overlaps(scene.model, nil, 0.08)
				t.assert(#hits == 0, "the jet set intersects: " .. table.concat(hits, "; "))
				t.near(t.geo.minY(scene.model), 0, 0.05, "the set's base on the floor")
				t.assert(scene.rig and scene.rig.model:FindFirstChild("STN_Camera", true), "no photographer with a camera")
				-- the like count is ON a thing in the room, not a screen-sized
				-- billboard that grows as you walk away (the owner, 2026-09-30)
				t.eq(scene.model:FindFirstChildWhichIsA("BillboardGui", true), nil, "a BillboardGui on the set")
				local g = scene.model:FindFirstChild("Post", true)
				t.assert(g and g:IsA("SurfaceGui") and g.SizingMode == Enum.SurfaceGuiSizingMode.PixelsPerStud,
					"the post is not a PixelsPerStud SurfaceGui")
				t.assert(scene.show and #scene.show.beams > 0, "no lasers on the jet set")
				t.waitFor(function() return scene.dropped end, J.CLIMB + 6, "the likes never dropped")
				t.log(("peak %d, after %d, screen says %s"):format(scene.peak, scene.likes, scene.count.Text))
				t.assert(scene.peak >= J.LIKES_PEAK * 0.84, "the likes only reached " .. scene.peak)
				t.eq(scene.likes, math.floor(scene.peak * (1 - J.DROP)), "likes after the drop")
				t.eq(scene.count.Text, t.svc and require(game:GetService("ReplicatedStorage").Shared.Format).comma(scene.likes),
					"the phone's count")
				t.bell()
				t.eq(st:stageCount(), 0, "stunt folder after the bell")
			end,
		},
		{
			name = "the rental is revealed full size, dances with its wheels on the floor, and is collected",
			slow = true,
			timeout = 75,
			run = function(t)
				local st, plr = setup(t)
				local R = t.Config.STUNTS.FLEX.RENTAL
				local was, wasEvery = R.SECONDS, R.DANCE_EVERY
				R.SECONDS = 4
				R.DANCE_EVERY = 30
				t.cleanup(function() R.SECONDS = was; R.DANCE_EVERY = wasEvery end)
				t.startRun()
				t.eq(st:devFire(plr.Name, "RENTAL", nil, false), "fired RENTAL for " .. plr.Name, "devFire")
				local scene = st.flex[plr.Name]
				t.assert(scene and scene.model, "no rental")
				local car = scene.model
				t.log(("%s, %.1f x %.1f x %.1f"):format(scene.car, scene.size.X, scene.size.Y, scene.size.Z))
				t.assert(car:FindFirstChild("STN_CarCover"), "it did not arrive under a cover")
				t.assert(scene.show and #scene.show.beams > 0, "no lasers on the rental")
				if scene.car == "SUV_Rental" then
					t.assert(scene.size.Y >= 4.5, ("the SUV is %.2f tall: a toy"):format(scene.size.Y))
				end
				t.waitFor(function() return scene.state == "parked" or scene.state == "dancing" end, 15, "the cover never came off")
				t.eq(car:FindFirstChild("STN_CarCover"), nil, "the cover is still on")
				local hits = t.geo.overlaps(car, nil, 0.1)
				t.assert(#hits == 0, "the parked car intersects: " .. table.concat(hits, "; "))
				-- the dance: the body goes up, the wheels stay down
				local tyres = car:FindFirstChild("SUV_Tyres", true) or car:FindFirstChild("CAR_Tyres", true)
				local body = car:FindFirstChild("SUV_Body", true) or car:FindFirstChild("CAR_Body", true)
				t.assert(tyres and body, "no tyres / body to measure")
				local body0, tyre0 = body.Position.Y, tyres.Position.Y
				local rise, tyreMove = 0, 0
				t.connect(game:GetService("RunService").Heartbeat, function()
					if body.Parent then
						rise = math.max(rise, body.Position.Y - body0)
						tyreMove = math.max(tyreMove, math.abs(tyres.Position.Y - tyre0))
					end
				end)
				t.waitFor(function() return scene.dances >= 1 end, 12, "it never danced")
				t.log(("body rose %.2f, tyres moved %.3f"):format(rise, tyreMove))
				t.assert(rise >= 0.6, ("the body only rose %.2f"):format(rise))
				t.assert(tyreMove <= 0.01, ("the wheels left the floor by %.3f"):format(tyreMove))
				t.near(t.geo.minY(tyres), 0, 0.1, "the tyres on the floor")
				t.assert(scene.rig and scene.rig.model.Parent, "nobody from the rental company")
				t.waitFor(function() return scene.state == "gone" end, 30, "the car was never collected")
				t.eq(car.Parent, nil, "the car after it was collected")
				t.eq(st.flex[plr.Name], nil, "the rental record after it was collected")
			end,
		},
		{
			name = "the boxes stand on the floor and looking inside tells only the one who looked",
			run = function(t)
				local st, plr = setup(t)
				t.startRun()
				t.eq(st:devFire(plr.Name, "BOXES", nil, false), "fired BOXES for " .. plr.Name, "devFire")
				local scene = st.flex[plr.Name]
				t.assert(scene, "no boxes")
				t.log(#scene.bags .. " bags")
				t.eq(#scene.bags, t.Config.STUNTS.FLEX.BOXES.COUNT, "bags")
				for i, bag in ipairs(scene.bags) do
					t.near(t.geo.minY(bag), 0, 0.05, "bag " .. i .. " on the floor")
					local hits = t.geo.overlaps(bag, nil, 0.06)
					t.assert(#hits == 0, "bag " .. i .. " intersects: " .. table.concat(hits, "; "))
					local prompt = bag:FindFirstChild("STN_LookInside", true)
					t.assert(prompt and prompt.ActionText == "LOOK INSIDE", "bag " .. i .. " has no LOOK INSIDE")
					for j = i + 1, #scene.bags do
						t.assert(t.geo.flat(bag:GetPivot().Position, scene.bags[j]:GetPivot().Position) >= 1.4,
							("bags %d and %d are in each other"):format(i, j))
					end
				end
				local line = st:_lookInside(plr, scene, 1)
				t.eq(line, "It is empty.", "the first bag")
				local e = st.flexLog[#st.flexLog]
				t.assert(e.id == "toast" and e.who == plr.Name and e.text == line, "the toast went somewhere else")
				t.bell()
				t.eq(st:stageCount(), 0, "stunt folder after the bell")
			end,
		},
		{
			name = "the course: the money says it is a prop, and the students sit in rows",
			slow = true,
			run = function(t)
				local st, plr = setup(t)
				local K = t.Config.STUNTS.FLEX.COURSE
				t.startRun()
				t.eq(st:devFire(plr.Name, "COURSE", nil, false), "fired COURSE for " .. plr.Name, "devFire")
				local scene = st.flex[plr.Name]
				t.assert(scene and scene.model, "no course")
				local card = scene.model:FindFirstChild("CRS_TentCard", true)
				local words = {}
				for _, d in ipairs(card and card:GetDescendants() or {}) do
					if d:IsA("TextLabel") then table.insert(words, d.Text) end
				end
				t.assert(table.find(words, "PROP — NOT LEGAL TENDER"), "the tent card says: " .. table.concat(words, " / "))
				t.assert(scene.model:FindFirstChild("CRS_Ring", true), "no ring light")
				t.eq(#scene.students, K.ROWS * K.PER_ROW, "students")
				local hits = t.geo.overlaps(scene.model, nil, 0.08)
				t.assert(#hits == 0, "the course intersects: " .. table.concat(hits, "; "))
				t.bell()
				t.eq(st:stageCount(), 0, "stunt folder after the bell")
			end,
		},
		{
			name = "the followers are six identical interns who clap when the bank goes up",
			slow = true,
			run = function(t)
				local st, plr = setup(t)
				local bank = t.svc.bank
				t.startRun()
				t.eq(st:devFire(plr.Name, "FOLLOWERS", nil, false), "fired FOLLOWERS for " .. plr.Name, "devFire")
				local crew = st.followers[plr.Name]
				t.assert(crew, "no followers")
				t.eq(#crew.rigs, t.Config.STUNTS.FLEX.FOLLOWERS.COUNT, "followers")
				local head = crew.rigs[1].model:GetAttribute("NpcHead")
				for i, rig in ipairs(crew.rigs) do
					t.eq(rig.model:GetAttribute("NpcHead"), head, "follower " .. i .. "'s head (they are identical)")
				end
				t.wait(0.3)
				local before = crew.claps
				bank:credit(500, "test: a good trade", plr.Name)
				t.waitFor(function() return crew.claps > before end, 2, "nobody clapped when the bank went up")
				local after = crew.claps
				bank:debit(200, "test: a bad trade", plr.Name)
				t.wait(0.4)
				t.eq(crew.claps, after, "they clapped when the bank went DOWN")
				t.bell()
				t.eq(st.followers[plr.Name], nil, "followers after the bell")
				t.eq(st:stageCount(), 0, "stunt folder after the bell")
			end,
		},
		-- ═══════════════════════════════════════════════════════════════
		-- THE LIGHT SHOW SPREADS (2026-10-04)
		-- ═══════════════════════════════════════════════════════════════
		{
			name = "the entourage walks in under its own lasers, and they leave on time",
			slow = true,
			run = function(t)
				local st, plr, _, root = setup(t)
				local S = t.Config.STUNTS.ENTOURAGE.SHOW
				local was = S.SECONDS
				S.SECONDS = 4
				t.cleanup(function() S.SECONDS = was end)
				t.startRun()
				t.eq(st:devFire(plr.Name, "ENTOURAGE", nil, false), "fired ENTOURAGE for " .. plr.Name, "devFire")
				local crew = st.crews[plr.Name]
				t.assert(crew and crew.show, "the entourage has no light show")
				local show = crew.show
				local holder = folder():FindFirstChild("STN_EntourageShow_" .. plr.Name)
				t.assert(holder, "no STN_EntourageShow_" .. plr.Name .. " in " .. FOLDER)
				t.eq(holder:GetAttribute("BSOwner"), plr.Name, "the show's BSOwner")
				t.eq(show.host.Parent, holder, "the emitter's parent")
				t.eq(#show.beams, S.BEAMS, "lasers (in proportion: not the party's ten)")
				t.assert(#show.beams < 10, "as many lasers as the party (ten)")
				t.eq(show.palette, "escort", "palette")
				local lasers = 0
				for _, d in ipairs(show.host:GetChildren()) do
					if d:IsA("Beam") and d.Enabled and d.Attachment0 and d.Attachment1 then lasers += 1 end
				end
				t.eq(lasers, S.BEAMS, "lit Beam instances on the emitter")
				t.assert(show.host.Anchored and not show.host.CanCollide and not show.host.CanQuery and not show.host.CanTouch,
					"the emitter is not inert")
				-- it rides with the player: same offset from the root a moment later
				t.wait(0.4)
				local rel = root.CFrame:ToObjectSpace(show.host.CFrame).Position
				t.log(("emitter at %s from the root"):format(t.fmt(rel)))
				t.near(rel.Y, 6.5, 0.6, "emitter height over the root")
				t.near(rel.Z, 5, 0.6, "emitter distance behind the root")
				local a1 = show.beams[1].a1
				local p0 = a1.Position
				t.wait(0.5)
				t.assert((a1.Position - p0).Magnitude > 0.2, "the lasers are not sweeping")
				t.assert(#show.spots == 1 and show.spots[1].light.Enabled, "no spot over the player")
				-- the timing: gone at SHOW.SECONDS, the men in suits stay
				local t0 = os.clock()
				t.waitFor(function() return show.host.Parent == nil end, S.SECONDS + 2, "the lasers never left")
				local took = os.clock() - show.t0
				t.log(("show ran %.2fs (SHOW.SECONDS %d); waited %.2fs"):format(took, S.SECONDS, os.clock() - t0))
				t.near(took, S.SECONDS, 0.6, "show length")
				t.assert(show.spots[1].part.Parent == nil, "the spot outlived the show")
				t.eq(#crew.rigs, t.Config.STUNTS.ENTOURAGE.COUNT, "the entourage itself after the show")
				t.assert(crew.rigs[1].model.Parent, "the men in suits left with the lasers")
				t.bell()
				t.eq(st:stageCount(), 0, "stunt folder after the bell")
			end,
		},
		{
			name = "the followers' lasers fire on arrival and again with every round of applause",
			slow = true,
			run = function(t)
				local st, plr = setup(t)
				local bank = t.svc.bank
				local F = t.Config.STUNTS.FLEX.FOLLOWERS
				local was = F.SHOW.SECONDS
				F.SHOW.SECONDS = 2
				t.cleanup(function() F.SHOW.SECONDS = was end)
				t.startRun()
				t.eq(st:devFire(plr.Name, "FOLLOWERS", nil, false), "fired FOLLOWERS for " .. plr.Name, "devFire")
				local crew = st.followers[plr.Name]
				t.assert(crew and crew.show, "the followers have no light show")
				local show = crew.show
				t.eq(show.palette, "feed", "palette")
				t.eq(#show.beams, F.SHOW.BEAMS, "lasers")
				t.assert(folder():FindFirstChild("STN_FollowersShow_" .. plr.Name), "no STN_FollowersShow model")
				local function lit()
					local n = 0
					for _, b in ipairs(show.beams) do if b.beam.Enabled then n += 1 end end
					return n
				end
				t.wait(0.3)
				t.eq(lit(), F.SHOW.BEAMS, "lit on arrival")
				-- the emitter is over the back row, aimed back at the player
				t.log(("emitter %.1f studs over the floor"):format(show.host.Position.Y - st:_floorY()))
				t.near(show.host.Position.Y - st:_floorY(), 6, 0.3, "emitter height")
				t.waitFor(function() return lit() == 0 end, F.SHOW.SECONDS + 1.5, "the lasers stayed on after the arrival")
				t.assert(show.host.Parent, "the show was taken down instead of going dark")
				local before = crew.claps
				bank:credit(500, "test: a good trade", plr.Name)
				t.waitFor(function() return crew.claps > before end, 2, "nobody clapped when the bank went up")
				t.wait(0.1)
				t.eq(lit(), F.SHOW.BEAMS, "lit for the applause")
				t.assert(show.spots[1].light.Enabled, "the spot is dark during the applause")
				t.waitFor(function() return lit() == 0 end, F.CLAP_SECONDS + 1, "the lasers stayed on after the applause")
				t.bell()
				t.eq(st.followers[plr.Name], nil, "followers after the bell")
				t.eq(show.host.Parent, nil, "the followers' lasers after the bell")
				t.eq(st:stageCount(), 0, "stunt folder after the bell")
			end,
		},
		{
			name = "the party: the ball comes down, the DJ and the crowd arrive, and they all go home",
			slow = true,
			timeout = 70,
			run = function(t)
				local st, plr = setup(t)
				local P = t.Config.STUNTS.FLEX.PARTY
				local was = P.SECONDS
				P.SECONDS = 14
				t.cleanup(function() P.SECONDS = was end)
				t.startRun()
				t.eq(st:devFire(plr.Name, "PARTY", nil, false), "fired PARTY for " .. plr.Name, "devFire")
				local party = st.party
				t.assert(party and party.booth and party.booth.Parent, "no party")
				local hits = t.geo.overlaps(party.booth, nil, 0.08)
				t.assert(#hits == 0, "the DJ booth intersects: " .. table.concat(hits, "; "))
				t.eq(st:devFire(plr.Name, "PARTY", nil, false), "refused: THERE IS ALREADY A PARTY", "a second party")
				-- the lasers: they exist, and they MOVE
				t.assert(party.show and #party.show.beams >= 8, "fewer than eight lasers")
				local a1 = party.show.beams[1].a1
				local p0 = a1.Position
				t.wait(0.5)
				t.assert((a1.Position - p0).Magnitude > 0.5, "the lasers are not sweeping")
				t.waitFor(function() return party.ballY and party.ballY <= party.ballLow + 0.05 end, 5, "the disco ball never came down")
				local bottom = t.geo.minY(party.ball)
				t.log(("disco ball bottom at %.2f"):format(bottom))
				t.assert(bottom > 6.4, ("the ball came down to %.2f, into people's heads"):format(bottom))
				local want = 1 + P.HYPE_MEN + P.BOTTLE_GIRLS
				t.waitFor(function()
					local n = 0
					for _, r in ipairs(party.rigs) do if r.arrived then n += 1 end end
					return n >= want
				end, 25, "the DJ and the crowd never all arrived")
				t.eq(party.sparklers, P.BOTTLE_GIRLS, "sparklers")
				for _, r in ipairs(party.rigs) do
					if r.role == "bottle" then t.assert(r.sparks and r.sparks.Enabled, "a sparkler is not lit") end
				end
				t.waitFor(function() return st.party == nil end, 30, "the party never ended")
				t.eq(party.booth.Parent, nil, "the booth after the party")
			end,
		},
		{
			name = "the watch goes on the wrist and the ice round the neck",
			run = function(t)
				local _, plr, char = setup(t)
				local wr = t.needService("wardrobe")
				t.assert(wr.worn.THE_WATCH and wr.worn.THE_ICE, "no THE_WATCH / THE_ICE templates")
				t.cleanup(function() wr:apply(plr) end)
				wr:_applyWorn(plr, { wrist = "THE_WATCH", neck = "THE_ICE", accessory = "SHADES", flair = "NAMEPLATE_GOLD" })
				local watch = char:FindFirstChild("THE_WATCH")
				local ice = char:FindFirstChild("THE_ICE")
				t.assert(watch and ice, "not worn")
				t.wait(0.3)
				-- every worn item's parts ride with its handle (they were left
				-- 6-7 studs behind by WeldConstraints until 2026-09-30)
				for _, acc in ipairs(char:GetChildren()) do
					if acc:IsA("Accessory") and acc:GetAttribute("BSWardrobe") then
						local h = acc:FindFirstChild("Handle")
						local far = 0
						for _, p in ipairs(acc:GetDescendants()) do
							if p:IsA("BasePart") and p ~= h then far = math.max(far, (p.Position - h.Position).Magnitude) end
						end
						t.log(("%s: farthest part %.2f from the handle"):format(acc.Name, far))
						t.assert(far < 2.5, ("%s's parts are %.2f studs from where it is worn"):format(acc.Name, far))
					end
				end
				local hand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
				local dial = watch:FindFirstChild("WCH_TheDial", true) or watch:FindFirstChild("Case", true)
				t.assert(dial, "the watch has no dial")
				local d = (dial.Position - hand.Position).Magnitude
				t.log(("dial %.2f studs from the right hand"):format(d))
				t.assert(d < 1.6, ("the watch is %.2f studs from the wrist"):format(d))
				-- 2026-10-10: on the FOREARM at the wrist joint, dial facing out
				-- (both watches; they used to sit on the hand)
				wr:_applyWorn(plr, { wrist = "THE_WATCH", accessory = "WATCH", neck = "THE_ICE" })
				t.wait(0.3)
				ice = char:FindFirstChild("THE_ICE")   -- re-applied: the old one is gone
				for _, case in ipairs({ { "THE_WATCH", "Right", 1 }, { "WATCH", "Left", -1 } }) do
					local acc = char:FindFirstChild(case[1])
					t.assert(acc, case[1] .. " not worn")
					local arm = char:FindFirstChild(case[2] .. "LowerArm")
					if arm then
						local weld = acc.Handle:FindFirstChild("BS_WristWeld")
						t.assert(weld and weld.Part0 == arm, case[1] .. " is not welded to the forearm")
						local joint = arm:FindFirstChild(case[2] .. "WristRigAttachment")
						local dialPart
						for _, p in ipairs(acc:GetDescendants()) do
							if p:IsA("BasePart") and p.Name:find("Dial") then dialPart = p end
						end
						t.assert(dialPart, case[1] .. " has no dial")
						local lp = arm.CFrame:PointToObjectSpace(dialPart.Position)
						local jp = joint and joint.Position or Vector3.zero
						t.log(("%s %s; dial in forearm space %s"):format(case[1], tostring(acc:GetAttribute("BSWristFit")), t.fmt(lp)))
						t.assert(math.abs(lp.Y - jp.Y) < 0.6, case[1] .. " is not at the wrist joint")
						t.assert((lp.X - jp.X) * case[3] > 0.2, case[1] .. "'s dial does not face away from the body")
					end
				end
				local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
				local pendant = ice:FindFirstChild("Pendant")
				local lp = torso.CFrame:PointToObjectSpace(pendant.Position)
				t.log("pendant in torso space " .. t.fmt(lp))
				t.assert(lp.Z < 0, "the pendant is not on the front of the chest")
				t.assert(math.abs(lp.X) < 0.3, "the pendant is off to one side")
			end,
		},
	},
}
