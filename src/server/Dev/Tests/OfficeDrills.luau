--!nonstrict
--[[
	OfficeDrills — OCT3 LANE C2: FIRE DRILL, THE HR MEETING, THE ELEVATOR
	(Services/OfficeDrills). Measured on the real thing in the Play session.

	  config      the block exists, deadpan, and none of the three is a
	              Fortune row (so none of them telegraphs a banner)
	  rigs        FIR_Firefighter, HR_Rep, NPC_Boss built into SetPieces
	  carried     seated at a desk through the grace: picked up, across his
	              shoulders, still allowed to trade, the route never over a
	              desk top, put down at the lift on their feet, control back
	  at the lift nobody already at the lift is carried
	  hr          the glass room, the victim and HR inside it, door shut, her
	              arms moving, the sticker on the chest, "IT WENT WELL.", the
	              room gone after, the sticker gone at the bell
	  elevator    in the car off the map, the boss beside them, the camera
	              packet inside the car, "Good talk.", back at the lift doors
	  bell        a ride cut by the bell puts them back on the floor
	  schedule    nothing on a frozen test day; inside the window otherwise

	  camera      (W3) the lift taken while RUNNING, and cut by a respawn:
	              the client's camera read through the Studio probe after
	              (Custom, Humanoid subject, FOV, the player's own pitch,
	              WalkSpeed, AutoRotate, not anchored, nothing holding it)

	No banner anywhere: every test checks the banner log stayed empty.
	The elevator's camera hold is bound to RenderStepped on the client and
	cannot be measured through the MCP; the packet that drives it is.
]]

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

local function sp(t) return t.needService("setPieces") end

local function noBanner(t, s, since)
	for _, e in ipairs(s.bannerLog or {}) do
		if e.at >= since then t.fail("a banner went up: " .. tostring(e.id) .. " " .. tostring(e.text)) end
	end
end

local function toastSince(s, who, text, since)
	for _, e in ipairs(s.toastLog or {}) do
		if e.at >= since and e.to == who and e.text == text then return e end
	end
	return nil
end

local function seat(t, hum)
	local map = workspace:FindFirstChild("BrokeStreet_Map")
	local best = nil
	for _, d in ipairs(map:GetDescendants()) do
		if d:IsA("VehicleSeat") and d.Name == "CHR_VehicleSeat" and not d.Occupant
			and d:FindFirstAncestor("TraderStation_4") then
			best = d
		end
	end
	if not best then
		for _, d in ipairs(map:GetDescendants()) do
			if d:IsA("VehicleSeat") and d.Name == "CHR_VehicleSeat" and not d.Occupant then best = d break end
		end
	end
	t.assert(best, "no free trader seat")
	-- FLAKES (2026-10-22): onto the chair first (t.sitIn), never Seat:Sit from across
	-- the room. A swivel chair is unanchored the moment it is occupied (ChairService),
	-- and the seat weld pulled TraderStation_4's chair to wherever she stood (measured:
	-- from its desk at (20, -9.05) to (4, 8), 23.4 studs, in this test). It stayed
	-- there for every later suite: Spectacle's orbit went through it, and the real-
	-- bodies test sat her in a chair standing in the open.
	local root = hum.Parent and hum.Parent:FindFirstChild("HumanoidRootPart") :: BasePart?
	t.assert(root, "no root to seat")
	t.sitIn(best, hum, root :: BasePart, 4, "could not seat the player")
	return best
end

local function insideBox(p: Vector3, cf: CFrame, size: Vector3, pad: number): boolean
	local l = cf:PointToObjectSpace(Vector3.new(p.X, cf.Position.Y, p.Z))
	return math.abs(l.X) <= size.X / 2 + pad and math.abs(l.Z) <= size.Z / 2 + pad
end

-- B9 (2026-10-04, L2): the helmet dome against the head's measured outline at
-- its rim, 16 directions: the dome's surface minus the outline (+ = outside)
local function helmetGaps(head: BasePart, dome: BasePart): (number, number, string)
	local HeadFit = require(game:GetService("ReplicatedStorage").Shared.HeadFit)
	local c = head.CFrame:PointToObjectSpace(dome.Position)
	local ax, az = dome.Size.X / 2, dome.Size.Z / 2
	local ring = HeadFit.ring(head, c.Y, 16, true)
	local worst, least = -math.huge, math.huge
	for _, e in ipairs(ring) do
		local d = Vector3.new(math.sin(e.a), 0, -math.cos(e.a))
		local lo, hi = 0, 10
		for _ = 1, 30 do
			local mid = (lo + hi) / 2
			local q = d * mid
			if ((q.X - c.X) / ax) ^ 2 + ((q.Z - c.Z) / az) ^ 2 <= 1 then lo = mid else hi = mid end
		end
		worst = math.max(worst, lo - e.r)
		least = math.min(least, lo - e.r)
	end
	local up = head.CFrame.UpVector:Dot(dome.CFrame.UpVector)
	return worst, least, ("rim %.2f up the head, dome %.2f x %.2f x %.2f, gap %.3f..%.3f, upright %.3f"):format(
		c.Y, dome.Size.X, dome.Size.Y, dome.Size.Z, least, worst, up)
end

return {
	suite = "OfficeDrills",
	order = 82,
	tests = {
		{
			name = "the block is there, deadpan, and none of the three telegraphs a banner",
			run = function(t)
				local C = t.Config
				local O = C.OFFICE_DRILLS
				t.assert(type(O) == "table", "Config.OFFICE_DRILLS missing")
				for _, k in ipairs({ "FIRE_DRILL", "HR_MEETING", "ELEVATOR", "SCHEDULE" }) do
					t.assert(type(O[k]) == "table", k .. " missing")
				end
				for _, s in ipairs({ O.HR_MEETING.STICKER, O.HR_MEETING.TOAST, O.ELEVATOR.LINE }) do
					t.assert(type(s) == "string" and not s:find("!"), "copy: " .. tostring(s))
				end
				t.eq(O.HR_MEETING.TOAST, "IT WENT WELL.", "the HR toast")
				t.eq(O.ELEVATOR.LINE, "Good talk.", "the line")
				for _, list in ipairs({ C.COLOUR_EVENTS, C.FORTUNE_EVENTS }) do
					for _, e in ipairs(list) do
						t.assert(e.id ~= "FIRE_DRILL" and e.id ~= "HR_MEETING" and e.id ~= "ELEVATOR",
							e.id .. " is a Fortune row: its telegraph would be a banner")
					end
				end
				local s = sp(t)
				t.assert(s.fireDrill and s.hrMeeting and s.elevator, "OfficeDrills is not installed")
			end,
		},
		{
			-- B9 (2026-10-04, L2): both firefighter helmets (C2's FIR_Helmet and
			-- THE BURN's fallback FF_Helmet) are fitted with HeadFit, not sized
			-- from head.Size: within 0.05 of the head all round its rim, never
			-- inside it
			name = "the firefighter helmets sit on the head: within 0.05 of the measured outline, both kits",
			timeout = 40,
			run = function(t)
				local s = sp(t)
				local folder = ServerStorage:FindFirstChild("SetPieces")
				t.assert(folder, "no ServerStorage.SetPieces")
				local tpl = t.waitFor(function() return folder:FindFirstChild(s:_drillTemplate("FIR_Firefighter")) end, 30, "no firefighter template")
				local Stunts = require(game:GetService("ServerScriptService").Server.Services.Stunts)
				local out = {}
				for _, kit in ipairs({ "FIR", "FF" }) do
					local m = tpl:Clone()
					for _, d in ipairs(m:GetDescendants()) do
						if d:IsA("BasePart") then d.Anchored = true end
					end
					m:PivotTo(CFrame.new(40, 900, 0) * CFrame.Angles(0, math.rad(23), 0))
					m.Parent = workspace
					t.cleanup(function() m:Destroy() end)
					local head = m:FindFirstChild("Head")
					t.assert(head, "no head")
					if kit == "FIR" then
						s:_dressFirefighter(m)
					else
						t.assert(Stunts._ffDressFallback, "THE BURN's fallback kit is not exposed")
						Stunts._ffDressFallback(m)
					end
					local dome = m:FindFirstChild(kit .. "_Helmet", true)
					t.assert(dome and dome:IsA("BasePart"), kit .. ": no helmet")
					t.eq(m:GetAttribute("HelmetFit"), true, kit .. ": the helmet was not fitted (box fallback)")
					local w = dome:FindFirstChildOfClass("Weld")
					t.assert(w and w.Part0 == head, kit .. ": the helmet is not welded to the head")
					local worst, least, line = helmetGaps(head, dome)
					table.insert(out, kit .. ": " .. line)
					t.assert(least >= -0.005, ("%s: the head pokes %.3f through the helmet"):format(kit, -least))
					t.assert(worst <= 0.05, ("%s: the helmet stands %.3f off the head"):format(kit, worst))
					t.assert(m:FindFirstChild(kit .. "_Brim", true), kit .. ": no brim")
					-- the Blender helmet, when the PropLibrary has it, is the
					-- skin over the fitted carrier: its dome the carrier's size
					local PropMesh = require(game:GetService("ReplicatedStorage").Shared.PropMesh)
					if PropMesh.has("FIR_HelmetMesh") then
						local mesh = m:FindFirstChild(kit .. "_HelmetMesh", true)
						t.assert(mesh, kit .. ": the PropLibrary has FIR_HelmetMesh and it is not on")
						local md = mesh:FindFirstChild("FIR_HelmetDome", true)
						local hc = head.CFrame
						local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
						local rel = hc:ToObjectSpace(md.CFrame)
						local hs = md.Size / 2
						local r, u, l = rel.RightVector, rel.UpVector, rel.LookVector
						local ext = Vector3.new(math.abs(r.X) * hs.X + math.abs(u.X) * hs.Y + math.abs(l.X) * hs.Z,
							math.abs(r.Y) * hs.X + math.abs(u.Y) * hs.Y + math.abs(l.Y) * hs.Z,
							math.abs(r.Z) * hs.X + math.abs(u.Z) * hs.Y + math.abs(l.Z) * hs.Z)
						lo, hi = rel.Position - ext, rel.Position + ext
						local c = hc:PointToObjectSpace(dome.Position)
						table.insert(out, ("%s mesh dome x %.2f..%.2f z %.2f..%.2f bottom %.2f (carrier %.2f x %.2f, rim %.2f)"):format(
							kit, lo.X, hi.X, lo.Z, hi.Z, lo.Y, dome.Size.X, dome.Size.Z, c.Y))
						t.near(hi.X - lo.X, dome.Size.X, 0.06, kit .. ": mesh dome width")
						t.near(hi.Z - lo.Z, dome.Size.Z, 0.06, kit .. ": mesh dome depth")
						t.near(lo.Y, c.Y, 0.06, kit .. ": mesh dome rim height")
						t.eq(dome.Transparency, 1, kit .. ": the carrier still shows under the mesh")
						local w2 = md:FindFirstChildOfClass("Weld")
						t.assert(w2 and w2.Part0 == head, kit .. ": the mesh is not welded to the head")
					end
				end
				t.log(table.concat(out, " | "))
			end,
		},
		{
			name = "the firefighter, HR and the boss are built into SetPieces",
			timeout = 40,
			run = function(t)
				local folder = ServerStorage:FindFirstChild("SetPieces")
				t.assert(folder, "no ServerStorage.SetPieces")
				for _, n in ipairs({ "FIR_Firefighter", "HR_Rep", "NPC_Boss" }) do
					local m = t.waitFor(function() return folder:FindFirstChild(n) end, 30, n .. " never built")
					t.assert(m:FindFirstChildOfClass("Humanoid"), n .. " has no Humanoid")
					t.eq(m:GetAttribute("NpcRole"), n, n .. " role")
					local acc = 0
					for _, c in ipairs(m:GetChildren()) do if c:IsA("Accessory") then acc += 1 end end
					t.log(("%s: %d accessories, head %s"):format(n, acc, tostring(m:FindFirstChild("Head") and m.Head.ClassName)))
				end
			end,
		},
		{
			name = "fire drill: seated through the grace, carried to the lift, trading all the way",
			slow = true,
			timeout = 120,
			run = function(t)
				local s = sp(t)
				local plr, char, root, hum = t.needCharacter()
				t.startRun()
				local walk0 = hum.WalkSpeed
				local seatPart = seat(t, hum)
				t.log("seated in " .. seatPart:GetFullName())
				local mark = os.clock()
				t.assert(s:fireDrill({ grace = 2, seconds = 40 }), "the drill refused")
				local rec = s.drillRec
				local fx = nil
				for _, e in ipairs(s.fxLog) do if e.kind == "fireDrill" and e.at >= mark then fx = e end end
				t.assert(fx and #fx.p.strobes >= 4, "no strobe packet")
				t.waitFor(function() return table.find(rec.stayers, plr.Name) end, 6, "not counted as staying")
				local entry = t.waitFor(function()
					for _, e in ipairs(rec.carryLog) do if e.who == plr.Name and e.picked then return e end end
					return nil
				end, 45, "never picked up")
				t.wait(1.2)
				local h = s.drillHolds[plr]
				t.assert(h and h.mode == "carried", "not held as carried")
				t.assert(root.Anchored, "root not held")
				t.assert(hum.SeatPart == nil, "still in the chair")
				local ff = rec.firefighters[1]
				t.assert(ff and ff:FindFirstChild("FIR_Helmet"), "no helmet on the firefighter")
				do
					local worst, least, line = helmetGaps(ff:FindFirstChild("Head"), ff:FindFirstChild("FIR_Helmet"))
					t.log("the carrying firefighter's helmet: " .. line)
					t.assert(worst <= 0.05 and least >= -0.005, "the helmet does not sit on his head")
				end
				local fr = ff:FindFirstChild("HumanoidRootPart")
				local lift = root.Position.Y - fr.Position.Y
				local across = math.abs(root.CFrame.UpVector:Dot(fr.CFrame.RightVector))
				local faceDown = root.CFrame.LookVector.Y
				t.log(("carried: %.2f above him, across %.2f, look.Y %.2f, %.2f studs off his axis"):format(
					lift, across, faceDown, t.geo.flat(root.Position, fr.Position)))
				t.near(lift, t.Config.OFFICE_DRILLS.FIRE_DRILL.CARRY_LIFT, 0.3, "on his shoulders")
				t.assert(across > 0.9, "not lying across his shoulders")
				t.assert(faceDown < -0.9, "not face down")
				t.assert(t.geo.flat(root.Position, fr.Position) < 0.6, "not on him")
				-- limp over his shoulder (integration pass): Bodies' ragdoll, root
				-- still held, the limbs hanging below the root
				local Bodies = require(game:GetService("ServerScriptService").Server.Services.Bodies)
				t.assert(entry.limp == true and Bodies:isRagdolled(plr), "carried rigid, not limp")
				local hand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
				if hand then
					t.log(("limp: hand %.2f below the root"):format(root.Position.Y - hand.Position.Y))
					t.assert(hand.Position.Y < root.Position.Y - 0.5, "the arm is not hanging")
				end
				-- still trading: nothing sends them away, and an order opens
				t.eq(t.svc.trade:awayMessage(plr.Name), nil, "sent away while carried")
				local asset = nil
				for _, a in ipairs(t.Config.ASSETS) do if not a.shady then asset = a.id break end end
				local pos, err = t.svc.trade:openPosition(plr.Name, asset, 1, 1000, 10)
				t.assert(pos, "an order was refused mid-carry: " .. tostring(err))
				t.svc.trade:closePosition(pos.id)
				t.eq(entry.typing, true, "the carry's own check")
				t.waitFor(function() return entry.dropped end, 45, "never put down")
				t.wait(0.3)
				local d = t.geo.flat(root.Position, s.liftOut)
				t.log(("put down %.2f studs from the lift doors; lift range %.2f..%.2f; %d trail points"):format(
					d, entry.minLift, entry.maxLift, #entry.trail))
				t.assert(d <= t.Config.OFFICE_DRILLS.FIRE_DRILL.EVAC_RADIUS, "not at the lift")
				t.assert(entry.maxLift - entry.minLift < 0.6, "the body bounced on his shoulders")
				t.assert(not root.Anchored, "still anchored")
				t.assert(not Bodies:isRagdolled(plr), "still limp after the drop")
				t.assert(char:GetAttribute("BSRagdoll") ~= true, "the ragdoll flag is still on")
				t.eq(hum.WalkSpeed, walk0, "WalkSpeed back")
				t.assert(hum.JumpPower > 0 or hum.JumpHeight > 0, "jump not back")
				t.assert(s.drillHolds[plr] == nil, "hold not released")
				-- the floor under them, not the firefighter (a rig in workspace the
				-- default ray does not skip); and not inside him
				local ffNow = rec.firefighters[1]
				if ffNow and ffNow.Parent then
					t.log(("put down %.2f studs from him"):format(t.geo.flat(root.Position, ffNow:GetPivot().Position)))
					t.assert(t.geo.flat(root.Position, ffNow:GetPivot().Position) > 1.2, "put down inside the firefighter")
				end
				t.near(root.Position.Y - (t.geo.floorAt(root.Position, rec.firefighters) or 0), h.standY, 0.6, "standing on the floor")
				-- the route never crossed a desk top
				local boxes = s:_deskBoxes()
				for _, p in ipairs(entry.trail) do
					for _, b in ipairs(boxes) do
						t.assert(not insideBox(p, b.cf, b.size, 0.1),
							("the firefighter crossed %s at %s"):format(b.name, t.fmt(p)))
					end
				end
				t.assert(toastSince(s, plr.Name, "YOU HAVE BEEN EVACUATED.", mark), "no toast")
				t.waitFor(function() return rec.ended end, 40, "the drill never ended")
				noBanner(t, s, mark)
			end,
		},
		{
			name = "fire drill: nobody already at the lift is carried",
			slow = true,
			timeout = 40,
			run = function(t)
				local s = sp(t)
				local plr, char, root = t.needCharacter()
				t.startRun()
				char:PivotTo(CFrame.new(s.liftOut + Vector3.new(0, 3.2, -3)))
				t.wait(0.5)
				local mark = os.clock()
				t.assert(s:fireDrill({ grace = 1, seconds = 6 }), "the drill refused")
				local rec = s.drillRec
				t.wait(3)
				t.eq(#rec.stayers, 0, "somebody at the lift was counted as staying")
				t.waitFor(function() return rec.ended end, 15, "the drill never ended")
				noBanner(t, s, mark)
			end,
		},
		{
			name = "HR: the glass room, the gesturing, the sticker, IT WENT WELL.",
			slow = true,
			timeout = 150,
			run = function(t)
				local s = sp(t)
				local plr, char, root, hum = t.needCharacter()
				t.startRun()
				local walk0 = hum.WalkSpeed
				local mark = os.clock()
				t.eq(s:hrMeeting(plr, { seconds = 7 }), plr, "the meeting refused")
				local rec = s.hrRec
				local glass = 0
				for _, w in ipairs(rec.roles.walls) do
					t.eq(w.Material, Enum.Material.Glass, w.Name .. " material")
					t.assert(w.Transparency >= 0.4 and w.Transparency <= 0.8, w.Name .. " is not see-through")
					t.assert(w.CanCollide, w.Name .. " is not a wall")
					glass += 1
				end
				t.eq(glass, 6, "glass panels (five walls and the door)")
				t.waitFor(function() return rec.doorShut end, 80, "never shut the door")
				local S = t.Config.OFFICE_DRILLS.HR_MEETING.ROOM
				local lv = rec.frame:PointToObjectSpace(root.Position)
				local lr = rec.frame:PointToObjectSpace(rec.rep:GetPivot().Position)
				t.log(("in the room: victim %s, HR %s (room %d)"):format(t.fmt(lv), t.fmt(lr), S))
				t.assert(math.abs(lv.X) < S / 2 - 0.5 and math.abs(lv.Z) < S / 2 - 0.5, "the victim is not in the room")
				t.assert(math.abs(lr.X) < S / 2 - 0.5 and math.abs(lr.Z) < S / 2 - 0.5, "HR is not in the room")
				t.near((rec.roles.door.Position - rec.roles.doorShut.Position).Magnitude, 0, 0.1, "the door is shut")
				t.assert(root.Anchored, "the victim is free to wander out")
				local moves0 = rec.armMoves
				t.wait(2)
				t.assert(rec.armMoves > moves0 + 10, "her arms are not moving")
				local st = t.waitFor(function() return rec.sticker end, 12, "no sticker")
				local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
				t.assert(st.Parent == char and st:FindFirstChildOfClass("Weld"), "the sticker is not on them")
				t.assert((st.Position - torso.Position).Magnitude < 1.4, "the sticker is not on the chest")
				-- W4 (2026-10-03 playtest): flat on the measured chest, not floating
				do
					local lp = torso.CFrame:PointToObjectSpace(st.Position)
					local params = RaycastParams.new()
					params.FilterType = Enum.RaycastFilterType.Include
					params.FilterDescendantsInstances = { torso }
					local was = torso.CanQuery
					torso.CanQuery = true
					local hit = workspace:Raycast(torso.CFrame * Vector3.new(lp.X, lp.Y, -torso.Size.Z - 2),
						torso.CFrame.LookVector * -(torso.Size.Z * 2 + 4), params)
					torso.CanQuery = was
					t.assert(hit, "no chest behind the sticker")
					local surf = torso.CFrame:PointToObjectSpace(hit.Position).Z
					local back = lp.Z + st.Size.X / 2
					t.log(("sticker back face %.3f vs chest %.3f"):format(back, surf))
					t.assert(math.abs(back - surf) < 0.03, ("the sticker floats %.3f off the chest"):format(surf - back))
				end
				t.waitFor(function() return rec.released end, 20, "never let out")
				t.assert(toastSince(s, plr.Name, "IT WENT WELL.", mark), "no IT WENT WELL.")
				t.assert(not root.Anchored, "still held")
				t.eq(hum.WalkSpeed, walk0, "WalkSpeed back")
				t.log(("gestures %d, arm frames %d"):format(rec.gestures, rec.armMoves))
				t.waitFor(function() return rec.done end, 45, "HR never left")
				t.assert(rec.room.Parent == nil, "the room is still standing")
				t.assert(st.Parent ~= nil, "the sticker came off before the bell")
				noBanner(t, s, mark)
				t.bell()
				t.assert(st.Parent == nil, "the sticker survived the bell")
			end,
		},
		{
			name = "elevator: the car, the boss, the silence, Good talk., back out of the lift",
			slow = true,
			timeout = 120,
			run = function(t)
				local s = sp(t)
				local plr, char, root, hum = t.needCharacter()
				t.startRun()
				local walk0 = hum.WalkSpeed
				local mark = os.clock()
				t.eq(s:elevator(plr, { seconds = 5 }), plr, "the ride refused")
				local rec = s.elvRec
				t.waitFor(function() return rec.phase == "ride" end, 80, "never rode (" .. tostring(rec.phase) .. ")")
				t.wait(0.4)
				local lv = rec.carCF:PointToObjectSpace(root.Position)
				local lb = rec.carCF:PointToObjectSpace(rec.boss:GetPivot().Position)
				t.log(("in the car: rider %s, boss %s"):format(t.fmt(lv), t.fmt(lb)))
				t.assert(math.abs(lv.X) < 3 and math.abs(lv.Z) < 2.5 and lv.Y > 0 and lv.Y < 8, "the rider is not in the car")
				t.assert(math.abs(lb.X) < 3 and math.abs(lb.Z) < 2.5, "the boss is not in the car")
				t.assert(t.geo.flat(root.Position, Vector3.zero) > 150, "the car is on the map")
				local pk = nil
				for _, e in ipairs(s.elvPackets) do if e.at >= mark and e.p.phase == "ride" then pk = e.p end end
				t.assert(pk and pk.camFrom and pk.camAt, "no camera packet")
				local lc = rec.carCF:PointToObjectSpace(pk.camFrom)
				t.assert(math.abs(lc.X) < 3 and math.abs(lc.Z) < 2.5 and lc.Y < 8.2, "the camera is outside the car")
				t.waitFor(function() return rec.said end, 15, "nobody said Good talk.")
				t.assert(toastSince(s, plr.Name, "Good talk.", mark), "no Good talk. toast")
				t.assert(#rec.floors >= 1, "the floors did not go up")
				t.waitFor(function() return rec.phase == "back" end, 10, "never came back")
				t.wait(0.3)
				t.log(("back %.2f studs from the doors"):format(t.geo.flat(root.Position, s.liftOut)))
				t.assert(t.geo.flat(root.Position, s.liftOut) < 3, "not back at the lift")
				t.assert(not root.Anchored, "still held")
				t.eq(hum.WalkSpeed, walk0, "WalkSpeed back")
				t.waitFor(function() return rec.done end, 5, "never finished")
				t.assert(rec.car.Parent == nil, "the car is still there")
				noBanner(t, s, mark)
			end,
		},
		{
			-- OCT6 F2 (the owner: "the boss takes far too long"). Near the lift
			-- and from the far side of the floor: he appears beside you, and the
			-- doors (the fade to black) come <= TARGET (4) s after he appears.
			name = "elevator (OCT6 F2): the boss appears beside you; the doors close within 4 s, near or far",
			slow = true,
			timeout = 120,
			run = function(t)
				local s = sp(t)
				local plr, char, root = t.needCharacter()
				t.startRun()
				local E = t.Config.OFFICE_DRILLS.ELEVATOR
				local nav = s:_nav(1.6)
				local spots = { { "where you are", nil } }
				local far = s:_randomNode(nav, s.liftOut, 55)
				if far then table.insert(spots, { "the far side", far }) end
				for _, sc in ipairs(spots) do
					local label, at = sc[1], sc[2]
					if at then
						-- the floor is y 0 everywhere: keep the body's own height
						char:PivotTo(CFrame.new(at.X, char:GetPivot().Position.Y + 0.2, at.Z))
						t.wait(0.5)
					end
					local from = root.Position
					t.eq(s:elevator(plr, { seconds = 2 }), plr, "the ride refused (" .. label .. ")")
					local rec = s.elvRec
					t.waitFor(function() return rec.appearedAt ~= nil or rec.done end, 5, "the boss never appeared")
					t.assert(rec.boss and rec.boss.Parent, "no boss")
					local d = t.geo.flat(rec.bossSpot, from)
					t.log(("%s: %.1f studs from the lift; boss appeared %.2f studs from you"):format(label, t.geo.flat(from, s.liftOut), d))
					t.assert(d <= 4.6 or t.geo.flat(rec.bossSpot, s.liftOut) < 1, ("the boss did not appear beside you: %.2f"):format(d))
					t.waitFor(function() return rec.blackAt ~= nil or rec.done end, 10, "the doors never closed")
					local took = (rec.blackAt or math.huge) - rec.appearedAt
					t.log(("  walk %.1f studs at %.1f studs/s%s; doors closed %.2f s after he appeared"):format(
						rec.walkLen or -1, rec.walkSpeed or -1, if rec.walkCut then " (cut)" else "", took))
					t.assert(took <= E.TARGET, ("the doors closed %.2f s after he appeared (target %d)"):format(took, E.TARGET))
					t.assert((rec.walkSpeed or 0) >= E.WALK_SPEED - 0.01, "he walked slower than WALK_SPEED")
					t.waitFor(function() return rec.done end, 20, "the ride never finished")
					t.wait(0.5)
				end
			end,
		},
		{
			name = "the bell mid-ride puts them back on the floor",
			slow = true,
			timeout = 100,
			run = function(t)
				local s = sp(t)
				local plr, char, root, hum = t.needCharacter()
				t.startRun()
				local walk0 = hum.WalkSpeed
				t.eq(s:elevator(plr, { seconds = 40 }), plr, "the ride refused")
				local rec = s.elvRec
				t.waitFor(function() return rec.phase == "ride" end, 80, "never rode")
				t.bell()
				t.wait(0.4)
				t.assert(not root.Anchored, "still anchored after the bell")
				t.eq(hum.WalkSpeed, walk0, "WalkSpeed back")
				t.assert(t.geo.flat(root.Position, s.liftOut) < 3, "not put back at the lift")
				t.assert(rec.car.Parent == nil, "the car survived the bell")
				t.assert(next(s.drillHolds) == nil, "a hold survived the bell")
			end,
		},
		{
			-- W3 (playtest 2026-10-03): the camera stayed jammed after the lift
			-- when she was running. Measured on the CLIENT through the probe.
			name = "elevator while running: the camera comes back as it was (type, subject, FOV, angle, speed)",
			slow = true,
			timeout = 120,
			run = function(t)
				local Probe = require(game:GetService("ServerScriptService").Server.Dev.Tests._CameraProbe)
				local s = sp(t)
				local plr, char, root, hum = t.needCharacter()
				t.startRun()
				Probe.ready(t, plr)
				Probe.aim(t, plr, Vector3.new(0.45, -0.3, -0.84))
				Probe.move(t, plr, 120)
				t.cleanup(function() pcall(Probe.stop, t, plr) end)
				t.wait(0.6)
				local before = Probe.state(t, plr)
				t.log("before: " .. Probe.fmt(before))
				t.assert(before.moving, "the character is not running")
				t.eq(s:elevator(plr, { seconds = 4 }), plr, "the ride refused")
				local rec = s.elvRec
				t.waitFor(function() return rec.phase == "ride" end, 80, "never rode (" .. tostring(rec.phase) .. ")")
				t.wait(0.8)
				local mid = Probe.state(t, plr)
				t.log("ride: " .. Probe.fmt(mid))
				t.eq(mid.camType, "Scriptable", "the lift shot did not take the camera")
				t.eq(#mid.owners, 1, "the lift shot is not holding the camera")
				-- 2026-10-04: and the BODY is standing still, not frozen mid-stride
				Probe.still(t, mid, "the lift ride")
				t.waitFor(function() return rec.done end, 30, "never finished")
				t.wait(0.5)
				Probe.check(t, Probe.state(t, plr), before, "after the lift")
				-- and it stays given back while they keep running
				t.wait(1.5)
				local later = Probe.state(t, plr)
				t.assert(later.moving, "they stopped running")
				Probe.check(t, later, before, "1.5 s later")
				Probe.free(t, later, "1.5 s after the lift")
			end,
		},
		{
			name = "elevator cut by a respawn mid-ride: the new body gets a normal camera",
			slow = true,
			timeout = 120,
			run = function(t)
				local Probe = require(game:GetService("ServerScriptService").Server.Dev.Tests._CameraProbe)
				local s = sp(t)
				local plr = t.needCharacter()
				t.startRun()
				Probe.ready(t, plr)
				Probe.aim(t, plr, Vector3.new(-0.3, -0.35, -0.88))
				Probe.move(t, plr, 120)
				t.cleanup(function() pcall(Probe.stop, t, plr) end)
				t.wait(0.6)
				local before = Probe.state(t, plr)
				t.eq(s:elevator(plr, { seconds = 30 }), plr, "the ride refused")
				local rec = s.elvRec
				t.waitFor(function() return rec.phase == "ride" end, 80, "never rode")
				t.wait(0.8)
				local mid = Probe.state(t, plr)
				t.eq(mid.camType, "Scriptable", "the lift shot did not take the camera")
				t.eq(#mid.owners, 1, "the lift shot is not holding the camera")
				plr:LoadCharacter()
				t.waitFor(function()
					local c = plr.Character
					local h = c and c:FindFirstChildOfClass("Humanoid")
					return h and h.Health > 0 and c:FindFirstChild("HumanoidRootPart")
				end, 10, "no new body")
				t.wait(1.2)
				local after = Probe.state(t, plr)
				t.log("after the respawn (raw): " .. Probe.fmt(after))
				t.eq(#after.owners, 0, "the lift shot still holds the camera after the respawn")
				t.assert(after.releases > mid.releases, "the respawn did not give the camera back")
				if after.camType == "Scriptable" and after.anchored and after.walkSpeed == 0 then
					-- the harness, not the lift: the test runner's LOBBY drops
					-- bring the client's menu back (frozen body, menu camera);
					-- launch past it and read again (a respawn mid-ride after a
					-- real launch was measured by hand: Custom, 16, unanchored)
					t.log("the menu came back on the respawn (harness LOBBY); launching past it")
					after = Probe.ready(t, plr)
				end
				Probe.check(t, after, before, "after the respawn")
				t.bell()
			end,
		},
		{
			name = "the schedule: nothing on a frozen test day, inside the window otherwise",
			run = function(t)
				local s = sp(t)
				local Sch = t.Config.OFFICE_DRILLS.SCHEDULE
				t.eq(#s:_drillSchedule({ timeLeft = 36000 }), 0, "a frozen day got drills")
				local was, wasMax = Sch.CHANCE, Sch.MAX_PER_DAY
				Sch.CHANCE = { FIRE_DRILL = 1, HR_MEETING = 1, ELEVATOR = 1 }
				Sch.MAX_PER_DAY = 3
				t.cleanup(function() Sch.CHANCE, Sch.MAX_PER_DAY = was, wasMax end)
				-- the delayed fires die on the dressToken bump of the teardown
				local list = s:_drillSchedule({ timeLeft = 300 })
				t.assert(#list >= 1, "nothing scheduled at chance 1")
				for _, e in ipairs(list) do
					t.assert(e.at >= Sch.EARLIEST and e.at <= 300 - Sch.LATEST_LEFT, ("%s at %.1f"):format(e.id, e.at))
					for _, o in ipairs(list) do
						if o ~= e then t.assert(math.abs(o.at - e.at) >= Sch.MIN_GAP, "two drills too close") end
					end
				end
				s.dressToken += 1
			end,
		},
	},
}
