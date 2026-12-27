--!nonstrict
--[[
	StuntsFlex — OCT3 LANE D1: THE SNAP, THE MONEY BELT, THE PUMP, measured
	on the real character in the Play session.

	  rows    three stunt rows, priced like the others, deadpan, tuned
	  snap    up on the platform, rain, lasers, interns with phones, four
	          outfits in order, gold at the end; down, your legs back; the
	          bell puts the original outfit back
	  belt    a mummified intern, every stack says PROP, he waddles (slow,
	          rolling), the stacks land on your desk, the banner
	  pump    a ticker named after you rallies, your arms get thicker and stay
	          attached, it dumps, the arms are exactly the size they were
]]

local Players = game:GetService("Players")

local function flexRow(C, id)
	for _, c in ipairs(C.COSMETICS) do
		if c.id == id then return c end
	end
	return nil
end

-- the joint between two parts still meets (Motor6D or AnimationConstraint)
local function jointGap(char: Model, name: string): number?
	for _, d in ipairs(char:GetDescendants()) do
		if d.Name == name then
			if d:IsA("Motor6D") and d.Part0 and d.Part1 then
				return ((d.Part0.CFrame * d.C0).Position - (d.Part1.CFrame * d.C1).Position).Magnitude
			elseif d:IsA("AnimationConstraint") and d.Attachment0 and d.Attachment1 then
				return (d.Attachment0.WorldPosition - d.Attachment1.WorldPosition).Magnitude
			end
		end
	end
	return nil
end

local function shirtOf(hum: Humanoid): number
	local ok, d = pcall(function() return hum:GetAppliedDescription() end)
	return if ok and d then d.Shirt else -1
end

return {
	suite = "StuntsFlex",
	order = 78,
	tests = {
		{
			name = "the three rows are stunts, priced like the others, deadpan, and tuned",
			run = function(t)
				local C = t.Config
				for _, id in ipairs({ "SNAP", "MONEY_BELT", "THE_PUMP" }) do
					local r = flexRow(C, id)
					t.assert(r, id .. " is not in COSMETICS")
					t.eq(r.kind, "stunt", id .. " kind")
					t.assert(r.cost >= 15000 and r.cost <= 60000, id .. " is priced outside the stunt range")
					t.assert(not r.desc:find("!"), id .. " desc has an exclamation mark")
					t.assert(C.STUNTS.FLEX[id], id .. " has no FLEX tuning")
				end
				t.assert(#C.STUNTS.FLEX.SNAP.SNAP_AT == 4, "the snap is three suits then a gold one")
				t.assert(C.STUNTS.FLEX.THE_PUMP.DUMP_TO < 0, "the pump must dump below where it started")
			end,
		},
		{
			name = "the snap: up in a storm, three suits then gold, interns filming; the bell undresses you",
			slow = true,
			timeout = 60,
			run = function(t)
				t.needStudio("Stunts:devFire")
				local st = t.needService("stunts")
				local plr, char, root, hum = t.needCharacter()
				local S = t.Config.STUNTS.FLEX.SNAP
				local was = { S.SECONDS, S.SNAP_AT }
				S.SECONDS = 14
				S.SNAP_AT = { 3, 5, 7, 9 }
				t.cleanup(function() S.SECONDS, S.SNAP_AT = was[1], was[2] end)
				local walk = hum.WalkSpeed
				local origShirt = shirtOf(hum)
				-- OCT6 F3a: the head, the face and the head's accessories are
				-- never part of the change ("the suits get extrapolated over my face")
				local okD, origDesc = pcall(function() return hum:GetAppliedDescription() end)
				local origHead = if okD and origDesc then origDesc.Head else -1
				local origFace = if okD and origDesc then origDesc.Face else -1
				local origAcc = 0
				for _, c in ipairs(char:GetChildren()) do if c:IsA("Accessory") then origAcc += 1 end end
				t.startRun()
				local y0 = root.Position.Y
				t.eq(st:devFire(plr.Name, "SNAP", nil, false), "fired SNAP for " .. plr.Name, "devFire")
				local rec = st.snaps[plr.Name]
				t.assert(rec, "no snap record")
				t.assert(root.Anchored, "you are not held on the platform")
				t.eq(hum.WalkSpeed, 0, "you can walk off the platform")
				t.assert(rec.rain.Enabled and rec.rain.Rate > 0, "no rain")
				t.assert(#rec.show.beams > 0, "no lasers")
				t.log(("interns %d, phones %d"):format(#rec.interns, #rec.interns))
				t.assert(#rec.interns >= 1, "nobody is filming")
				for _, i in ipairs(rec.interns) do
					t.assert(i.phone and i.phone.Parent, "an intern has no phone")
					local toPlat = (rec.centre - i.rig.root.Position) * Vector3.new(1, 0, 1)
					t.assert(i.rig.root.CFrame.LookVector:Dot(toPlat.Unit) > 0.7, "an intern is not facing the platform")
				end
				t.wait(3)
				local rose = root.Position.Y - y0
				t.log(("risen %.2f studs (rise %.2f after the ceiling, Config %s)"):format(rose, rec.rise, tostring(S.RISE)))
				t.assert(rose > rec.rise * 0.7 and rec.rise >= 2, "the platform did not lift you")
				t.waitFor(function() return rec.snapsDone >= 4 end, 14, "the four snaps did not all happen")
				-- OCT6 F3a: every suit is classic clothes only (no layered jacket
				-- to wrap over the head), the head and face as they came
				local CLOTHES = { Shirt = true, TShirt = true, Sweater = true, Jacket = true, Pants = true, Shorts = true,
					DressSkirt = true }
				local seen = {}
				t.waitFor(function()
					if rec.suit and rec.suit >= 1 and not seen[rec.suit] then
						seen[rec.suit] = true
						local okA, dd = pcall(function() return hum:GetAppliedDescription() end)
						if okA and dd then
							for _, e in ipairs(dd:GetAccessories(true)) do
								local tn = e.AccessoryType and e.AccessoryType.Name or ""
								t.assert(not (e.IsLayered and CLOTHES[tn]), ("suit %d wears layered %s"):format(rec.suit, tn))
							end
							t.eq(dd.Head, origHead, ("suit %d changed the head"):format(rec.suit))
							t.eq(dd.Face, origFace, ("suit %d changed the face"):format(rec.suit))
						end
						local head = char:FindFirstChild("Head")
						t.assert(head and head:IsA("BasePart") and head.Transparency < 1, "the head is gone")
					end
					return rec.suit == 4
				end, 8, "the gold suit never loaded")
				t.log("worn: " .. table.concat(rec.worn, ", "))
				t.eq(#rec.worn, 4, "outfits worn")
				local d = hum:GetAppliedDescription()
				t.eq(d.Shirt, 0, "the gold suit has no shirt over it")
				t.near(d.TorsoColor.R, 212 / 255, 0.02, "the torso is not gold")
				t.assert(char:FindFirstChild("SNP_GoldLapels"), "no gold lapels")
				t.assert(rec.flashes >= 4, "not enough lightning")
				t.waitFor(function() return rec.stage == "done" end, 10, "the platform never came down")
				t.assert(not root.Anchored, "you are still anchored")
				t.eq(hum.WalkSpeed, walk, "your legs did not come back")
				t.eq(rec.model.Parent, nil, "the platform is still up")
				t.assert(st.snaps[plr.Name], "the gold suit should stay on until the bell")
				t.bell()
				t.waitFor(function() return rec.undressOk ~= nil end, 10, "the outfit was never put back")
				t.wait(0.5)
				t.eq(shirtOf(hum), origShirt, "the original shirt is not back")
				t.eq(char:FindFirstChild("SNP_GoldLapels"), nil, "the lapels are still on")
				local acc = 0
				for _, c in ipairs(char:GetChildren()) do if c:IsA("Accessory") then acc += 1 end end
				t.eq(acc, origAcc, "accessory count after the restore")
			end,
		},
		{
			name = "the money belt: a mummy of PROP stacks waddles to your desk and unwraps onto it",
			slow = true,
			timeout = 90,
			run = function(t)
				t.needStudio("Stunts:devFire")
				local st = t.needService("stunts")
				local plr, _, _, _ = t.needCharacter()
				local B = t.Config.STUNTS.FLEX.MONEY_BELT
				local was = B.PEEL_EVERY
				B.PEEL_EVERY = 0.3
				t.cleanup(function() B.PEEL_EVERY = was end)
				t.startRun()
				local since = os.clock()
				t.eq(st:devFire(plr.Name, "MONEY_BELT", nil, false), "fired MONEY_BELT for " .. plr.Name, "devFire")
				local rec = st.belts[plr.Name]
				t.assert(rec, "no belt record")
				t.waitFor(function() return rec.rig ~= nil end, 6, "the intern never came out")
				-- OCT6 F3a (image 13): a woman intern on the slim body carries it
				local SP = game:GetService("ServerStorage"):FindFirstChild("SetPieces")
				if SP and SP:FindFirstChild("NPC_BeltIntern") then
					t.eq(rec.carrier, "NPC_BeltIntern", "the carrier")
					t.eq(rec.rig.model:GetAttribute("NpcHead"), "woman", "the carrier's head")
				else
					t.log("NPC_BeltIntern not built: the old intern carried it")
				end
				-- and nothing above the neck: every stack and every strap below
				-- the bottom of the head, in the body's own frame
				do
					local m = rec.rig.model
					local head = m:FindFirstChild("Head")
					local torso = m:FindFirstChild("UpperTorso") or m:FindFirstChild("Torso")
					t.assert(head and torso, "the carrier has no head / torso")
					t.wait(0.3)
					local neck = torso.CFrame:PointToObjectSpace(head.Position).Y - head.Size.Y / 2
					local top = -math.huge
					local function topOf(p: BasePart): number
						local cf = torso.CFrame:ToObjectSpace(p.CFrame)
						local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
						return cf.Position.Y + math.abs(r.Y) * p.Size.X / 2 + math.abs(u.Y) * p.Size.Y / 2 + math.abs(l.Y) * p.Size.Z / 2
					end
					for _, sp in ipairs(rec.stacks) do top = math.max(top, topOf(sp)) end
					for _, w in ipairs(rec.wraps) do top = math.max(top, topOf(w)) end
					t.log(("highest cash %.2f, the neck %.2f (torso frame)"):format(top, neck))
					t.assert(top < neck, ("cash %.2f above the neck"):format(top - neck))
				end
				t.eq(#rec.stacks, B.STACKS, "stacks on her")
				-- W4 (2026-10-03 playtest, image 5): small layered banknote stacks
				-- taped on, not shells round every limb; his outfit shows.
				local wrapped = {}
				for _, s in ipairs(rec.stacks) do
					t.assert(s.Size.X <= 0.7 and s.Size.Y <= 0.15 and s.Size.Z <= 0.3, "a stack is a slab: " .. t.fmt(s.Size))
					local w = s:FindFirstChildOfClass("Weld")
					local host = w and w.Part0
					t.assert(host, "a stack is not welded to him")
					wrapped[host.Name] = true
					-- snug: the stack's inner face on the part's surface (layer 1) or on a stack (layer 2)
					local lp = host.CFrame:PointToObjectSpace(s.Position)
					local o = host.CFrame:VectorToObjectSpace(s.CFrame.UpVector)
					local half = math.abs(o.X) * host.Size.X / 2 + math.abs(o.Y) * host.Size.Y / 2 + math.abs(o.Z) * host.Size.Z / 2
					local gap = lp:Dot(o) - s.Size.Y / 2 - half
					t.assert(gap > -0.02 and gap < s.Size.Y + 0.05, ("a stack floats %.3f off %s"):format(gap, host.Name))
				end
				t.assert(wrapped.UpperTorso or wrapped.Torso, "nothing on his chest")
				-- OCT6 OWNER (the five new items): she wears the Money Stacks
				-- Pile round her waist, so the hip stack is left off
				if rec.carrier == "NPC_BeltIntern" and t.Config.OUTFITS.BELT_LOOK and t.Config.OUTFITS.BELT_LOOK.PILE then
					local pile = false
					for _, c in ipairs(rec.rig.model:GetChildren()) do
						if c:IsA("Accessory") and c.AccessoryType == Enum.AccessoryType.Waist then pile = true end
					end
					t.log("AccessoryType Waist on her: " .. tostring(pile) .. " (else found by its Waist attachment)")
					t.eq(rec.rig.model:GetAttribute("BLT_HipStackOff"), true, "the hip stack was not left off")
					t.assert(not wrapped.LowerTorso, "a hip stack under the waist pile")
				end
				local limbs = 0
				for n in pairs(wrapped) do
					if n:find("Leg") or n:find("Arm") then limbs += 1 end
				end
				t.assert(limbs >= 3, "the stacks are not round his limbs")
				for _, w in ipairs(rec.wraps) do
					t.assert(w.Size.Y <= 0.15, "a wrap is a shell, not a strap: " .. t.fmt(w.Size))
				end
				t.assert(#rec.wraps >= 3, "no tape holding the stacks on")
				for _, s in ipairs(rec.stacks) do
					local labelled = 0
					for _, g in ipairs(s:GetChildren()) do
						if g:IsA("SurfaceGui") then
							local l = g:FindFirstChildOfClass("TextLabel")
							if l and l.Text == "PROP" and l.Size.X.Scale > 0 then labelled += 1 end
						end
					end
					t.assert(labelled >= 2, "a stack does not say PROP")
					t.assert(s:FindFirstChildOfClass("BillboardGui") == nil, "a billboard on a stack")
				end
				t.waitFor(function() return rec.state == "peeling" end, 45, "he never got to the desk")
				local speed = rec.walked / math.max(rec.walkTime, 1e-3)
				t.log(("waddle: %.2f studs/s, roll %.2f rad"):format(speed, rec.maxRoll))
				t.assert(speed <= B.WADDLE_SPEED * 1.15, "he is not waddling (too fast)")
				t.assert(rec.maxRoll > B.ROLL * 0.6, "he is not rolling side to side")
				t.waitFor(function() return rec.peeled == rec.total end, 20, "he did not unwrap it all")
				local topCF, topSize = rec.top.CFrame, rec.top.Size
				for _, p in ipairs(rec.pile) do
					local l = topCF:PointToObjectSpace(p.Position)
					t.assert(math.abs(l.X) <= topSize.X / 2 and math.abs(l.Z) <= topSize.Z / 2, "a stack missed the desk")
					t.assert(l.Y > topSize.Y / 2 - 0.05, "a stack is inside the desk")
				end
				local log = st.flexLog
				local banner = nil
				for _, e in ipairs(log) do
					if e.id == "banner:MONEY_BELT" and e.at >= since then banner = e end
				end
				t.assert(banner and banner.text == "THE DEPOSIT HAS ARRIVED", "no deposit banner")
				t.eq(banner.blurb, "Switzerland was closed.", "blurb")
				t.bell()
				t.eq(rec.model.Parent, nil, "the pile outlived the bell")
			end,
		},
		{
			name = "the pump: your ticker rallies, your arms inflate and stay on, it dumps, they come back exactly",
			slow = true,
			timeout = 70,
			run = function(t)
				t.needStudio("Stunts:devFire")
				local st = t.needService("stunts")
				local plr, char, root, hum = t.needCharacter()
				local P = t.Config.STUNTS.FLEX.THE_PUMP
				local was = { P.RALLY_MIN, P.RALLY_MAX, P.PEAK_MIN, P.PEAK_MAX }
				P.RALLY_MIN, P.RALLY_MAX, P.PEAK_MIN, P.PEAK_MAX = 8, 8, 1.0, 1.0
				t.cleanup(function() P.RALLY_MIN, P.RALLY_MAX, P.PEAK_MIN, P.PEAK_MAX = was[1], was[2], was[3], was[4] end)
				local before = {}
				for _, n in ipairs({ "LeftUpperArm", "LeftLowerArm", "RightUpperArm", "RightLowerArm", "Left Arm", "Right Arm" }) do
					local p = char:FindFirstChild(n)
					if p then before[n] = p.Size end
				end
				t.assert(next(before), "no arms to measure")
				local walk = hum.WalkSpeed
				t.startRun()
				t.eq(st:devFire(plr.Name, "THE_PUMP", nil, false), "fired THE_PUMP for " .. plr.Name, "devFire")
				local rec = st.pumps[plr.Name]
				t.assert(rec, "no pump record")
				local Names = require(game:GetService("ReplicatedStorage").Shared.Names)
				local want = (string.gsub(Names.upperForUser(plr.Name), "[^%w]", ""))
				t.assert(string.find(rec.ticker, string.sub(want, 1, 6), 1, true), "the ticker is not named after you: " .. rec.ticker)
				t.eq(rec.board.faces[1].name.Text, rec.ticker, "the board's ticker")
				-- OCT6 F3a (image 11): the board says what it is and whose it is
				for _, f in ipairs(rec.board.faces) do
					t.eq(f.kicker.Text, "PUMP AND DUMP", "the board's kicker")
					t.assert(string.find(f.owner.Text, "'S STOCK", 1, true), "the board does not say whose stock: " .. f.owner.Text)
					t.eq(f.owner:GetAttribute("PMP_Owner"), plr.Name, "the owner line's owner")
					t.eq(f.owner:GetAttribute("PMP_Yours"), "YOUR STOCK · " .. rec.ticker, "the owner's own line")
					t.eq(f.owner.TextColor3, Color3.fromRGB(245, 245, 242), "the owner line is not white")
				end
				for _, d in ipairs(rec.model:GetDescendants()) do
					if d:IsA("TextLabel") then t.assert(d.Text ~= "NOT A REAL TICKER", "the old confusing label is back") end
				end
				t.waitFor(function() return rec.state == "pumping" end, 30, "the gym bro never got you down")
				-- W4 (2026-10-03 playtest, image 6): his sweatband sat across his
				-- eyes. It goes on the forehead, round the measured head.
				do
					local HeadFit = require(game:GetService("ReplicatedStorage").Shared.HeadFit)
					local b = rec.band
					t.assert(b and b.parts and #b.parts >= 12, "the gym bro has no fitted sweatband")
					local head = b.head
					local L = HeadFit.landmarks(head)
					local lo, hi = math.huge, -math.huge
					for _, sg in ipairs(b.parts) do
						t.assert(sg.Parent and sg.Name == "PMP_Sweatband", "a band segment is missing")
						local lp = head.CFrame:PointToObjectSpace(sg.Position)
						lo = math.min(lo, lp.Y - sg.Size.Y / 2)
						hi = math.max(hi, lp.Y + sg.Size.Y / 2)
						local w = head.CFrame:VectorToObjectSpace(sg.CFrame.UpVector)
						t.assert(w.Y > 0.99, "a band segment is tilted")
					end
					local span = L.topY - L.eyeY
					t.log(("sweatband %.2f..%.2f on a head eye %.2f top %.2f (size %s)"):format(lo, hi, L.eyeY, L.topY, t.fmt(head.Size)))
					t.assert(lo > L.eyeY + span * 0.2, "the sweatband is over his eyes")
					t.assert(hi < L.topY, "the sweatband is above his head")
					-- snug: each segment's inner face on the measured outline
					local ring = HeadFit.ring(head, b.y, #b.parts)
					for i, sg in ipairs(b.parts) do
						local lp = head.CFrame:PointToObjectSpace(sg.Position)
						local r = Vector3.new(lp.X, 0, lp.Z).Magnitude - sg.Size.Z / 2
						t.assert(math.abs(r - ring[i].r) < 0.05, ("band segment %d is %.3f off the head"):format(i, r - ring[i].r))
					end
				end
				t.wait(0.5)   -- the first Heartbeat puts you in the plank
				t.assert(root.Anchored, "you are not held in the plank")
				t.log(("plank: up %s, theta %.1f deg"):format(tostring(root.CFrame.UpVector), math.deg(rec.theta or -1)))
				t.assert(math.abs(root.CFrame.UpVector.Y) < 0.6, "you are not horizontal")
				-- OCT6 F3a: a real push-up — the body goes down and up, the
				-- elbows bend, the hands stay on the floor
				do
					local floorY = st:_floorY()
					local hand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
					local lo, hi = math.huge, -math.huge
					local t1 = os.clock() + P.PUSHUP_PERIOD * 1.2
					while os.clock() < t1 do
						local cf, sz = hand.CFrame, hand.Size
						local bottom = hand.Position.Y - (math.abs(cf.RightVector.Y) * sz.X + math.abs(cf.UpVector.Y) * sz.Y
							+ math.abs(cf.LookVector.Y) * sz.Z) / 2
						lo = math.min(lo, bottom - floorY)
						hi = math.max(hi, bottom - floorY)
						t.wait(0.05)
					end
					t.log(("push-up: body %.1f..%.1f deg, elbow bend up to %.0f deg, hand %.2f..%.2f off the floor"):format(
						math.deg(rec.thLo or 0), math.deg(rec.thHi or 0), math.deg(rec.maxBend or 0), lo, hi))
					if rec.elbows and #rec.elbows > 0 then
						t.assert((rec.thHi - rec.thLo) > math.rad(P.PUSHUP_DIP) * 0.6, "the push-up is too small")
						t.assert((rec.maxBend or 0) > math.rad(25), "the elbows do not bend")
						t.assert(lo > -0.4 and hi < 0.5, "the hand leaves the floor (or goes through it)")
					end
				end
				t.waitFor(function() return rec.scale > 1.5 end, 10, "the arms never inflated")
				-- OCT6 F3a: a pump you can see on any avatar: the bicep out past
				-- the arm's front, neon veins, a throb at the top of the reps
				do
					t.assert(rec.kit and #rec.kit >= 2, "no bicep kit")
					for _, b in ipairs(rec.kit) do
						t.eq(b.ball.Transparency, 0, "a bicep is hidden")
						local lp = b.arm.part.CFrame:PointToObjectSpace(b.ball.Position)
						local out = -(lp.Z - b.ball.Size.Z / 2) - b.arm.part.Size.Z / 2
						t.assert(out > 0.1, ("a bicep is only %.2f out of the arm"):format(out))
						for _, v in ipairs(b.veins) do t.eq(v.part.Material, Enum.Material.Neon, "a vein does not glow") end
					end
					t.waitFor(function() return (rec.maxBump or 0) > 0.5 end, 4, "the arms never throb")
				end
				local arm = char:FindFirstChild("RightUpperArm") or char:FindFirstChild("Right Arm")
				t.log(("arm %s -> %s at price %.1f"):format(tostring(before[arm.Name]), tostring(arm.Size), rec.price))
				t.assert(arm.Size.X > before[arm.Name].X * 1.4, "the arm part is not thicker")
				t.near(arm.Size.Y, before[arm.Name].Y, 1e-3, "the arm got longer")
				for _, j in ipairs({ "RightShoulder", "RightElbow", "LeftShoulder", "Right Shoulder" }) do
					local gap = jointGap(char, j)
					if gap then
						t.log(("%s gap %.3f"):format(j, gap))
						t.assert(gap < 0.08, j .. " came apart")
					end
				end
				t.assert(rec.board.faces[1].price.Text ~= "100.00", "the board is not moving")
				t.waitFor(function() return rec.dumping end, 10, "it never dumped")
				t.waitFor(function() return rec.deflated end, 6, "the arms never deflated")
				for n, s in pairs(before) do
					local p = char:FindFirstChild(n)
					t.eq(p.Size, s, n .. " is not exactly its old size")
				end
				t.assert(rec.price < 100, "it did not dump below where it started")
				t.waitFor(function() return rec.state == "done" end, 8, "you were never let up")
				t.assert(not root.Anchored, "you are still anchored")
				t.eq(hum.WalkSpeed, walk, "your legs did not come back")
				t.log(("max scale %.2f, push-ups %d"):format(rec.maxScale, rec.pushups))
				t.bell()
				t.eq(rec.model.Parent, nil, "the board outlived the bell")
			end,
		},
		{
			name = "the pump at the bell mid-rally: arms back exactly, standing, unanchored",
			slow = true,
			timeout = 50,
			run = function(t)
				t.needStudio("Stunts:devFire")
				local st = t.needService("stunts")
				local plr, char, root, hum = t.needCharacter()
				local before = {}
				for _, d in ipairs(char:GetChildren()) do
					if d:IsA("BasePart") and string.find(d.Name, "Arm") then before[d.Name] = d.Size end
				end
				local walk = hum.WalkSpeed
				t.startRun()
				t.eq(st:devFire(plr.Name, "THE_PUMP", nil, false), "fired THE_PUMP for " .. plr.Name, "devFire")
				local rec = st.pumps[plr.Name]
				t.waitFor(function() return rec.state == "pumping" and rec.scale > 1.15 end, 35, "never inflated")
				t.bell()
				for n, s in pairs(before) do
					t.eq(char:FindFirstChild(n).Size, s, n .. " after the bell")
				end
				t.assert(not root.Anchored, "anchored after the bell")
				t.eq(hum.WalkSpeed, walk, "WalkSpeed after the bell")
				t.eq(hum.PlatformStand, false, "still platform-standing")
				local _ = Players
			end,
		},
	},
}
