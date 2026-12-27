--!nonstrict
--[[
	Bodies — OCT3 lane A: RAGDOLL, THE CRAWL, BULLET TIME, THE SNEEZE.
	Measured on the real bodies in the Play session.

	  rows          Config.BODIES and SOUNDS.SNEEZE_ID are there; no "!"
	  plan          BULLET TIME's plan: numbers fly PAST (never within MISS),
	                start and end inside the orbit, the camera never closes
	                in under 0.75 radius, everything ends on time
	  npc ragdoll   a catalog intern (AnimationConstraint joints) goes limp,
	                falls, and every joint/part/humanoid flag is back exactly
	  player rag    out of the chair, server-owned while limp, back exactly,
	                owned by the player again, standing up
	  liquidation   the real close path: bullet time packet to the right
	                player, then limp, two interns, ropes on the ankles, the
	                body ends at the lift; LIQUIDATION FACE still on
	  crawl         the machine's expired drink -> crawling (low, slow, the
	                prompt); carried over an intern's shoulder; put down;
	                everything back at the end
	  sneeze        desk props blow (BS_Actors, never into players), are
	                frozen above the floor, and are back exactly at the bell
	The camera half of BULLET TIME is bound to the render step and cannot be
	measured here; the plan is what is measured.

	OCT6 F1 (2026-10-06): the liquidation RULES (shared/LiquidationRules,
	Config.BODIES.LIQUIDATION): the table of cases against the live Config;
	a real x100 close is the DRAG; a real x10 close is SMALL (limp on the
	spot, back up, no bullet time, no interns); a second one inside the
	cooldown is NONE; a x25 one after it is BIG (bullet time, limp, up, no
	interns); a camera beat holding the player makes it NONE.
]]

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local function bodies(t)
	local b = t.needService("bodies")
	b.testMode = true
	t.cleanup(function()
		b:clearAll()
		b.testMode = false
	end)
	return b
end

local function svcPranks(t) return t.svc.pranks end

local function pp(v) return if v then tostring(v) else "nil" end

-- every joint, socket, body part and humanoid flag, to compare after a restore
local function snapshot(char: Model)
	local s = { joints = {}, parts = {}, ours = 0, hum = {} }
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("Motor6D") then
			s.joints[d] = ("%s|%s|%s"):format(tostring(d.Enabled), tostring(d.C0), tostring(d.C1))
		elseif d:IsA("AnimationConstraint") or d:IsA("BallSocketConstraint") then
			s.joints[d] = ("%s|%s|%s"):format(tostring(d.Enabled),
				pp(d.Attachment0 and d.Attachment0.CFrame), pp(d.Attachment1 and d.Attachment1.CFrame))
		elseif d:IsA("BasePart") and d.Parent == char then
			s.parts[d] = ("%s|%s|%s"):format(tostring(d.CanCollide), pp(d.CustomPhysicalProperties), tostring(d.Anchored))
		end
		if string.sub(d.Name, 1, 3) == "BS_" and (d:IsA("Constraint") or d:IsA("Attachment") or d:IsA("NoCollisionConstraint")) then
			s.ours += 1
		end
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	for _, k in ipairs({ "RequiresNeck", "BreakJointsOnDeath", "PlatformStand", "AutoRotate", "WalkSpeed", "HipHeight", "JumpPower", "JumpHeight" }) do
		s.hum[k] = tostring((hum :: any)[k])
	end
	return s
end

local function diff(a, b): { string }
	local out = {}
	for j, v in pairs(a.joints) do
		if j.Parent and b.joints[j] ~= v then table.insert(out, ("%s %s: %s -> %s"):format(j.ClassName, j.Name, v, tostring(b.joints[j]))) end
	end
	for p, v in pairs(a.parts) do
		if p.Parent and b.parts[p] ~= v then table.insert(out, ("part %s: %s -> %s"):format(p.Name, v, tostring(b.parts[p]))) end
	end
	for k, v in pairs(a.hum) do
		if b.hum[k] ~= v then table.insert(out, ("hum.%s: %s -> %s"):format(k, v, b.hum[k])) end
	end
	if b.ours ~= a.ours then table.insert(out, ("%d BS_ instance(s) left behind"):format(b.ours - a.ours)) end
	return out
end

local function bodyJointsDisabled(char: Model): (number, number)
	local off, total = 0, 0
	for _, d in ipairs(char:GetDescendants()) do
		if (d:IsA("Motor6D") or d:IsA("AnimationConstraint")) and d.Name ~= "Root" and d.Name ~= "RootJoint" then
			local p = if d:IsA("Motor6D") then d.Part1 else (d.Attachment1 and d.Attachment1.Parent)
			if p and p.Parent == char then
				total += 1
				if not d.Enabled then off += 1 end
			end
		end
	end
	return off, total
end

local function upright(char: Model): number
	local u = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
	return if u then u.CFrame.UpVector.Y else -1
end

local function feetY(char: Model): number
	local lo = math.huge
	for _, p in ipairs(char:GetChildren()) do
		if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
			lo = math.min(lo, p.Position.Y - p.Size.Y / 2)
		end
	end
	return lo
end

local function chairSeat(): VehicleSeat?
	local map = workspace:FindFirstChild("BrokeStreet_Map")
	if not map then return nil end
	for _, d in ipairs(map:GetDescendants()) do
		-- 2026-10-05: a Disabled seat takes nobody (Spectacle's freeSeat skips it too)
		if d:IsA("VehicleSeat") and not d.Occupant and not d.Disabled then return d end
	end
	return nil
end

return {
	suite = "Bodies",
	order = 81,
	tests = {
		{
			name = "the rows are there and deadpan",
			run = function(t)
				local C = t.Config
				t.assert(C.BODIES and C.BODIES.RAGDOLL and C.BODIES.CRAWL and C.BODIES.SNEEZE and C.BODIES.BULLET_TIME, "Config.BODIES")
				t.assert(type(C.SOUNDS.SNEEZE_ID) == "number" or type(C.SOUNDS.SNEEZE_ID) == "table", "SOUNDS.SNEEZE_ID")
				t.assert(C.BODIES.CRAWL.VEND_CHANCE > 0 and C.BODIES.CRAWL.VEND_CHANCE < 1, "VEND_CHANCE")
				t.eq(C.BODIES.CRAWL.YEAR, 2019, "the can's year")
				local BT = require(ReplicatedStorage.Shared.BulletTime)
				for _, s in ipairs(BT.texts(-4200, -100, { -300, 50, -1234567 })) do
					t.assert(not s:find("!") and (s:sub(1, 1) == "-" or s == "LIQUIDATED"), "a flying number is not a loss: " .. s)
				end
				t.eq(BT.texts(-4200, -100, {})[1], "-$4,200", "the liquidation is the first number")
				t.eq(BT.texts(-4200, -100, {})[2], "-100%", "then the percent")
			end,
		},
		{
			name = "bullet time: the numbers fly past, never into them, and it ends on time",
			run = function(t)
				local BT = require(ReplicatedStorage.Shared.BulletTime)
				local C = t.Config.BODIES.BULLET_TIME
				for seed = 1, 25 do
					local plan = BT.plan({ seconds = C.SECONDS, orbitDeg = C.ORBIT_DEG, radius = C.RADIUS, height = C.HEIGHT,
						numbers = C.NUMBERS, miss = C.MISS, seed = seed, texts = { "-$1" } })
					t.eq(#plan.numbers, C.NUMBERS, "count")
					for i, n in ipairs(plan.numbers) do
						local near = BT.closest(plan, i)
						t.assert(near >= C.MISS - 1e-3, ("seed %d number %d passes %.2f studs from the body"):format(seed, i, near))
						t.assert(n.from.Magnitude < C.RADIUS * 0.8 + 1 and n.to.Magnitude < C.RADIUS * 0.8 + 1,
							("seed %d number %d starts/ends outside the shot"):format(seed, i))
						t.assert(n.t0 >= 0 and n.t1 <= C.SECONDS + 1e-6 and n.t1 > n.t0, "number timing")
						t.assert(BT.numberAt(plan, i, n.t0 - 0.01) == nil and BT.numberAt(plan, i, n.t1 + 0.01) == nil, "a number outside its flight")
					end
					local origin = Vector3.new(10, 3, -4)
					local swept = 0
					local last = nil
					for k = 0, 60 do
						local cf = BT.cameraAt(plan, C.SECONDS * k / 60, origin)
						local r = (Vector3.new(cf.Position.X, 0, cf.Position.Z) - Vector3.new(origin.X, 0, origin.Z)).Magnitude
						t.assert(r >= C.RADIUS * 0.75 - 1e-3, ("the camera came in to %.2f"):format(r))
						local look = (origin + Vector3.new(0, 0.6, 0) - cf.Position).Unit
						t.assert(cf.LookVector:Dot(look) > 0.999, "the camera is not looking at them")
						local ang = math.atan2(cf.Position.Z - origin.Z, cf.Position.X - origin.X)
						if last then
							local d = ang - last
							if d > math.pi then d -= 2 * math.pi elseif d < -math.pi then d += 2 * math.pi end
							swept += d
						end
						last = ang
					end
					t.near(math.deg(swept), C.ORBIT_DEG, 1, "the orbit")
				end
			end,
		},
		{
			name = "ragdoll an intern (AnimationConstraint rig): limp, falls, restored exactly",
			slow = true,
			timeout = 40,
			run = function(t)
				local b = bodies(t)
				local sp = t.needService("setPieces")
				local at = sp.liftOut + Vector3.new(0, 0, -7)
				local m = sp:_spawn("INT_Intern", at, at + Vector3.new(0, 0, -5))
				t.assert(m, "no intern")
				t.cleanup(function() if m.Parent then sp:_despawn(m) end end)
				t.wait(1.2)
				local before = snapshot(m)
				local floor = feetY(m)
				local head0 = m.Head.Position.Y
				t.assert(b:ragdoll(m, 2.5), "ragdoll refused")
				local off, total = bodyJointsDisabled(m)
				t.log(("%d/%d body joints off, %d of the rig's own sockets reused, %d made"):format(off, total,
					b.ragLog[#b.ragLog].sockets, b.ragLog[#b.ragLog].made))
				t.assert(total >= 10 and off == total, "not every body joint let go")
				t.wait(1.6)
				local head1 = m.Head.Position.Y
				t.log(("head %.2f -> %.2f, floor %.2f, lowest part %.2f"):format(head0, head1, floor, feetY(m)))
				t.assert(head0 - head1 > 1.2, "it did not fall down")
				t.assert(feetY(m) > floor - 0.6, "something went through the floor")
				t.waitFor(function() return not b:isRagdolled(m) end, 4, "never stood up")
				t.wait(0.4)
				local bad = diff(before, snapshot(m))
				t.assert(#bad == 0, "not restored: " .. table.concat(bad, "; "))
				t.waitFor(function() return upright(m) > 0.7 end, 4, "not upright: " .. upright(m))
			end,
		},
		{
			name = "ragdoll the player: out of the chair, server-owned, restored exactly, standing",
			slow = true,
			timeout = 40,
			run = function(t)
				local b = bodies(t)
				local plr, char, root, hum = t.needCharacter()
				local seat = chairSeat()
				if seat then
					t.sitIn(seat, hum, root, 3, "could not sit in the chair")
				else
					t.log("no free chair: ragdolling standing up")
				end
				t.wait(0.5)
				local before = snapshot(char)
				t.assert(b:ragdoll(plr, 2.5), "ragdoll refused")
				t.waitFor(function() return hum.SeatPart == nil end, 1, "still in the chair")
				t.eq(char:GetAttribute("BSRagdoll"), true, "attribute")
				t.wait(0.6)
				for _, n in ipairs({ "RightFoot", "LeftFoot", "Head", "LowerTorso", "Right Leg", "Torso" }) do
					local part = char:FindFirstChild(n)
					if part then t.assert(part:GetNetworkOwner() == nil, "the server does not own the limp " .. n) end
				end
				local off, total = bodyJointsDisabled(char)
				t.log(("%d/%d joints off, rig %s"):format(off, total, tostring(hum.RigType)))
				t.assert(off == total and total >= 5, "not limp")
				if seat then
					t.wait(1.2)
					local d = (root.Position - seat.Position).Magnitude
					t.log(("%.2f studs from the seat after 1.2 s"):format(d))
					t.assert(d > 1.5, "did not slide out of the chair")
				end
				t.waitFor(function() return not b:isRagdolled(plr) end, 5, "never stood up")
				t.wait(0.4)
				local bad = diff(before, snapshot(char))
				t.assert(#bad == 0, "not restored: " .. table.concat(bad, "; "))
				t.eq(char:GetAttribute("BSRagdoll"), false, "attribute after")
				t.assert(root:GetNetworkOwner() == plr, "the player does not own their body again")
				t.waitFor(function() return upright(char) > 0.7 end, 4, "not standing: " .. upright(char))
			end,
		},
		{
			name = "liquidation: bullet time, then limp, then two interns drag them to the lift",
			slow = true,
			timeout = 90,
			run = function(t)
				local b = bodies(t)
				local tr = t.needService("trade")
				local sp = t.needService("setPieces")
				local plr, char, root = t.needCharacter()
				t.startRun()
				local marks = { bullet = #b.bulletLog, drag = #b.dragLog }
				-- OCT6 F1: x100 is a DRAG by the rules (its first of the day)
				local pos, err = tr:openPosition(plr.Name, "BTC", 1, 1000, 100)
				t.assert(pos, "could not open: " .. tostring(err))
				local closed = tr:closePosition(pos.id, true)
				t.assert(closed and closed.liquidated, "the close was not a liquidation")
				local dec = t.waitFor(function() return b.liqLog[#b.liqLog] end, 2, "no rules decision logged")
				t.log("rules: " .. tostring(dec.why))
				t.eq(dec.tier, "drag", "a first x100 liquidation")
				local bt = t.waitFor(function() return b.bulletLog[marks.bullet + 1] end, 2, "no bullet time")
				t.eq(bt.who, plr.Name, "bullet time is for the liquidated player")
				t.eq(bt.packet.seconds, t.Config.BODIES.BULLET_TIME.SECONDS, "seconds")
				t.assert(bt.packet.texts[1]:sub(1, 2) == "-$", "first number: " .. tostring(bt.packet.texts[1]))
				t.log("numbers: " .. table.concat(bt.packet.texts, " "))
				t.assert(not b:isRagdolled(plr), "limp before the bullet time ended")
				t.waitFor(function() return b:isRagdolled(plr) end, bt.packet.seconds + 1.5, "never went limp")
				local drag = t.waitFor(function() return b.dragLog[marks.drag + 1] end, 3, "no drag")
				t.waitFor(function() return drag.reached end, 25, "the interns never reached the feet")
				t.eq(drag.interns, 2, "interns")
				t.eq(drag.ropes, 2, "an ankle each")
				t.waitFor(function() return drag.atLift ~= nil end, t.Config.BODIES.DRAG.TIMEOUT + 4, "the drag never ended")
				t.log(("ended %.2f studs from the lift"):format(drag.atLift))
				-- FINAL RUNS (2026-10-23): the drag's own reason, so a rare failure explains itself
				t.assert(drag.atLift < 7, ("not dragged to the lift (%.1f studs; %s; path %s points; %s of %s interns arrived)")
					:format(drag.atLift, tostring(drag.ended), tostring(drag.path), tostring(drag.arrived), tostring(drag.interns)))
				t.waitFor(function() return not b:isRagdolled(plr) end, 6, "never got up")
				local pr = svcPranks(t)
				if pr then
					t.waitFor(function()
						for _, w in ipairs(pr:wearing(plr.Name)) do if w:find("@FACE") then return true end end
						return false
					end, 8, "LIQUIDATION FACE is not on")
				end
				t.assert(root.Parent == char, "the body fell apart")
				t.bell()
			end,
		},
		{
			name = "liquidation rules: the table of cases, on the live Config",
			run = function(t)
				local LR = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LiquidationRules"))
				local cfg = t.Config.BODIES.LIQUIDATION
				t.assert(cfg, "Config.BODIES.LIQUIDATION missing")
				local bank = t.Config.STARTING_BANK
				local function is(want, input, msg)
					local got, why = LR.decide(input, cfg)
					t.assert(got == want, ("%s: %s (%s), want %s"):format(msg, got, why, want))
				end
				is("small", { loss = 300, bankAfter = bank, leverage = 10, now = 0 }, "$300 at x10")
				is("small", { loss = cfg.BIG_MIN_LOSS - 1, bankAfter = bank, leverage = 100, now = 0 }, "x100 under BIG_MIN_LOSS")
				is("big", { loss = 1000, bankAfter = bank, leverage = cfg.BIG_LEVERAGE, now = 0 }, "x" .. cfg.BIG_LEVERAGE)
				is("big", { loss = math.ceil(bank * cfg.BIG_SHARE * 1.1), bankAfter = bank, leverage = 1, now = 0 }, "a share of the Bank at x1")
				is("drag", { loss = 1000, bankAfter = bank, leverage = cfg.DRAG_LEVERAGE, now = 0, worstToday = 0, draggedToday = 0 }, "x" .. cfg.DRAG_LEVERAGE .. ", first")
				is("big", { loss = 1000, bankAfter = bank, leverage = cfg.DRAG_LEVERAGE, now = 0, worstToday = 5000, draggedToday = 0 }, "not the worst today")
				is("big", { loss = 9000, bankAfter = bank, leverage = cfg.DRAG_LEVERAGE, now = 0, worstToday = 0, draggedToday = cfg.DRAG_PER_DAY }, "dragged enough today")
				is("none", { loss = 9000, bankAfter = bank, leverage = 100, now = cfg.COOLDOWN - 1, lastBeatAt = 0 }, "inside the cooldown")
				is("none", { loss = 9000, bankAfter = bank, leverage = 100, now = 0, busy = "the elevator" }, "a camera beat")
				is("drag", { loss = 1, now = 0, busy = "x", lastBeatAt = 0, force = "drag" }, "forced")
				t.assert(cfg.COOLDOWN >= 60, "the cooldown is under 60 s")
				t.assert(cfg.SMALL_SECONDS < cfg.BIG_SECONDS, "a small one lies down longer than a big one")
			end,
		},
		{
			name = "liquidation rules live: x10 is small, a second inside the cooldown is nothing, x25 later is big, a camera beat is nothing",
			slow = true,
			timeout = 90,
			run = function(t)
				local b = bodies(t)
				local tr = t.needService("trade")
				local plr, char, root = t.needCharacter()
				t.startRun()
				local cfg = t.Config.BODIES.LIQUIDATION
				local function liquidate(lev: number, margin: number): any
					local mark = #b.liqLog
					local pos, err = tr:openPosition(plr.Name, "BTC", 1, margin, lev)
					t.assert(pos, "could not open: " .. tostring(err))
					local closed = tr:closePosition(pos.id, true)
					t.assert(closed and closed.liquidated, "the close was not a liquidation")
					return t.waitFor(function() return b.liqLog[mark + 1] end, 2, "no rules decision logged")
				end
				-- 1. SMALL: x10, $1,000 (about 2% of the Bank)
				local marks = { bullet = #b.bulletLog, drag = #b.dragLog }
				local dec = liquidate(10, 1000)
				t.log("1: " .. dec.why)
				t.eq(dec.tier, "small", "x10 $1,000")
				t.waitFor(function() return b:isRagdolled(plr) end, 2, "the small one never went limp")
				t.waitFor(function() return not b:isRagdolled(plr) end, cfg.SMALL_SECONDS + 3, "never got up from a small one")
				t.eq(#b.bulletLog, marks.bullet, "a small one had bullet time")
				t.eq(#b.dragLog, marks.drag, "a small one had interns")
				t.waitFor(function() return not b.liquidating[plr.Name] end, 4, "the small beat never ended")
				t.assert(root.Parent == char, "the body fell apart")
				-- 2. NONE: another inside the cooldown, even a x100
				dec = liquidate(100, 1000)
				t.log("2: " .. dec.why)
				t.eq(dec.tier, "none", "a second liquidation inside the cooldown")
				t.wait(0.5)
				t.assert(not b:isRagdolled(plr), "limp inside the cooldown")
				-- 3. BIG: x25 once the cooldown is over (wound back, not waited out);
				-- not a drag (x25 is under DRAG_LEVERAGE, $1,000 under DRAG_SHARE)
				b.liqLastBeat[plr.Name] = os.clock() - cfg.COOLDOWN - 1
				dec = liquidate(25, 1000)
				t.log("3: " .. dec.why)
				t.eq(dec.tier, "big", "x25 $1,000 after the cooldown")
				local bt = t.waitFor(function() return b.bulletLog[marks.bullet + 1] end, 2, "a big one had no bullet time")
				t.eq(bt.who, plr.Name, "bullet time for the liquidated player")
				t.waitFor(function() return b:isRagdolled(plr) end, bt.packet.seconds + 1.5, "the big one never went limp")
				t.waitFor(function() return not b:isRagdolled(plr) end, cfg.BIG_SECONDS + 4, "never got up from a big one")
				t.eq(#b.dragLog, marks.drag, "a big one (not a drag) had interns")
				t.waitFor(function() return not b.liquidating[plr.Name] end, 4, "the big beat never ended")
				-- 4. a camera beat holds them: nothing, whatever the size
				local savedCam = b.cameraBusyProvider
				t.cleanup(function() b.cameraBusyProvider = savedCam end)
				b.cameraBusyProvider = function(p) return if p == plr then "the test's camera beat" else nil end
				b.liqLastBeat[plr.Name] = nil
				dec = liquidate(100, 1000)
				t.log("4: " .. dec.why)
				t.eq(dec.tier, "none", "a liquidation during a camera beat")
				b.cameraBusyProvider = savedCam
				-- the live wiring: Main gave it the Bank and the camera check
				t.assert(b.bankProvider ~= nil, "no Bank provider (Main's OCT6 F1 block)")
				t.assert(savedCam ~= nil, "no camera-beat provider (Main's OCT6 F1 block)")
				t.assert(tonumber(b.bankProvider()) ~= nil, "the Bank provider gives no number")
				t.bell()
			end,
		},
		{
			name = "the owner (2026-10-06): a small liquidation in the chair stays in the chair (a slump, no ragdoll)",
			slow = true,
			timeout = 40,
			run = function(t)
				local b = bodies(t)
				local tr = t.needService("trade")
				local plr, char, root, hum = t.needCharacter()
				t.startRun()
				local seat = chairSeat()
				if not seat then
					t.skip("no free chair on the map")
					return
				end
				t.sitIn(seat, hum, root, 3, "could not sit in the chair")
				t.cleanup(function()
					require(game:GetService("ServerScriptService").Server.Services.SeatSafe).standUp(hum)
				end)
				t.wait(0.5)
				b.liqLastBeat[plr.Name] = nil
				local mark, slumps = #b.liqLog, b.liqSlumps or 0
				local pos, err = tr:openPosition(plr.Name, "BTC", 1, 1000, 10)
				t.assert(pos, "could not open: " .. tostring(err))
				local closed = tr:closePosition(pos.id, true)
				t.assert(closed and closed.liquidated, "the close was not a liquidation")
				local dec = t.waitFor(function() return b.liqLog[mark + 1] end, 2, "no rules decision logged")
				t.eq(dec.tier, "small", "x10 $1,000")
				t.waitFor(function() return (b.liqSlumps or 0) > slumps end, 2, "no slump")
				for _ = 1, 10 do
					t.assert(hum.SeatPart == seat, "slid out of the chair")
					t.assert(not b:isRagdolled(plr), "ragdolled in the chair")
					t.wait(0.25)
				end
				t.waitFor(function() return not b.liquidating[plr.Name] end, t.Config.BODIES.LIQUIDATION.SMALL_SECONDS + 3,
					"the slump never ended")
				t.eq(hum.SeatPart, seat, "still seated after")
				t.bell()
			end,
		},
		{
			-- OCT6 OWNER (the five new items): "people can get fake injured too"
			name = "a BIG liquidation puts the arm cast on till the bell, restored exactly (a SMALL one does not)",
			slow = true,
			timeout = 90,
			run = function(t)
				local b = bodies(t)
				local pr = svcPranks(t)
				t.assert(pr, "no Pranks service (the cast goes on through its stack)")
				local plr, char, _root, hum = t.needCharacter()
				if hum.RigType ~= Enum.HumanoidRigType.R15 then
					t.skip("an R6 test avatar: the cast is skipped on R6 by design")
					return
				end
				local INJ = t.Config.OUTFITS.INJURY
				t.assert(INJ and INJ.ENABLED and INJ.ON.big and INJ.ON.drag and not INJ.ON.small, "Config.OUTFITS.INJURY")
				local function castOn(): boolean
					for _, e in ipairs(hum:GetAppliedDescription():GetAccessories(true)) do
						if e.AssetId == INJ.ARM_CAST then return true end
					end
					return false
				end
				local function look(): string
					local d = hum:GetAppliedDescription()
					local ids = {}
					for _, e in ipairs(d:GetAccessories(true)) do table.insert(ids, tostring(e.AssetId)) end
					table.sort(ids)
					local n = 0
					for _, c in ipairs(char:GetChildren()) do if c:IsA("Accessory") then n += 1 end end
					return ("%s|%s|%s|%s|%s|%d"):format(tostring(d.Head), tostring(d.Torso), tostring(d.Shirt),
						tostring(d.Pants), table.concat(ids, ","), n)
				end
				t.cleanup(function() pr:clearAll() end)
				t.startRun()
				local before = look()
				t.assert(not castOn(), "the test avatar already wears the cast")
				local closed = { net = -4200, pctOnMargin = -100, liquidated = true }
				-- SMALL: no cast
				b.injuryLog = b.injuryLog or {}
				local mark = #b.injuryLog
				t.assert(b:liquidate(plr, closed, { tier = "small" }), "the small beat did not start")
				t.waitFor(function() return not b.liquidating[plr.Name] end, 10, "the small beat never ended")
				t.wait(1)
				t.eq(#b.injuryLog, mark, "a small one logged an injury")
				t.assert(not castOn(), "a small liquidation put the cast on")
				-- BIG: up, then the cast
				b.liqLastBeat[plr.Name] = nil
				t.assert(b:liquidate(plr, closed, { tier = "big" }), "the big beat did not start")
				t.waitFor(function() return b:isRagdolled(plr) end, 8, "the big one never went limp")
				t.assert(not castOn(), "the cast went on while they were down")
				local e = t.waitFor(function() return b.injuryLog[mark + 1] end, 20, "no injury logged after the big one")
				t.log("injury: " .. tostring(e.why))
				t.eq(e.on, true, "the cast did not go on")
				t.assert(not b:isRagdolled(plr), "the cast went on while still down")
				t.assert(castOn(), "the arm cast is not in the applied description")
				local wearing = table.concat(pr:wearing(plr.Name), " ")
				t.assert(string.find(wearing, "ARM_CAST@INJURY", 1, true), "not on Pranks' stack: " .. wearing)
				-- stays on (a minute of trading would be the same; a few seconds is enough here)
				t.wait(3)
				t.assert(castOn(), "the cast came off before the bell")
				-- the bell takes it off and puts back exactly what was there
				t.bell()
				t.waitFor(function() return not castOn() end, 8, "the cast outlived the bell")
				pr:clearAll()   -- LIQUIDATION FACE etc. off too, for the comparison
				t.wait(0.5)
				t.eq(look(), before, "the look after the bell is not the look before")
				t.assert(plr.Character == char, "respawned during the test")
			end,
		},
		{
			name = "the crawl: the expired drink, crawling, carried, put down, legs back",
			slow = true,
			timeout = 60,
			run = function(t)
				local b = bodies(t)
				local it = t.needService("interact")
				local sp = t.needService("setPieces")
				local plr, char, root, hum = t.needCharacter()
				t.startRun()
				local v = it.vendors and it.vendors[1]
				if not v then t.skip("no vending machine") end
				-- the machine: stand in front of it, force the drink
				local stand = v.flap.Position + v.outward * 3
				root.CFrame = CFrame.lookAt(stand, stand - v.outward)
				t.wait(0.4)
				local chance = t.Config.BODIES.CRAWL.VEND_CHANCE
				t.Config.BODIES.CRAWL.VEND_CHANCE = 1
				t.cleanup(function() t.Config.BODIES.CRAWL.VEND_CHANCE = chance end)
				it.cooldowns = {}
				-- FINAL RUNS (2026-10-23): THE SHAKE sticks STUCK_CHANCE
				-- (0.15) of free vends behind the glass, and a stuck can never joins
				-- it.snacks, so this failed about one run in seven (full run #2,
				-- 10-23). The stick is not what this test is about: off for this
				-- one vend, and the CAN row asked for by name.
				local stuckHook = it.vendStuckHook
				it.vendStuckHook = nil
				local okV, errV = pcall(function() it:_vend(plr, 1, "CAN") end)
				it.vendStuckHook = stuckHook
				if not okV then error(errV, 0) end
				local slot, can = nil, nil
				for i, s in ipairs(it.snacks) do
					if s.part:GetAttribute("BSExpired") then slot, can = i, s.part end
				end
				t.assert(can, "the machine did not sell the expired drink")
				t.eq(can:GetAttribute("BSPromptObject"), "ENERGY DRINK · BEST BEFORE 2019", "the can's words")
				t.wait(1)
				root.CFrame = CFrame.new(can.Position + Vector3.new(0, 3, 0))
				it.cooldowns = {}
				local before = snapshot(char)
				it:_eatSnack(plr, slot)
				t.waitFor(function() return b:isCrawling(plr) end, 2, "drinking it did not lock the legs")
				t.eq(hum.WalkSpeed, t.Config.BODIES.CRAWL.WALK_SPEED, "crawl speed")
				t.wait(0.8)
				local lower = char:FindFirstChild("LowerTorso") or char:FindFirstChild("Torso")
				t.log(("upper torso up.Y %.2f, lower %.2f, hip %.2f, jump %s/%s"):format(upright(char), lower.CFrame.UpVector.Y,
					hum.HipHeight, hum.JumpPower, hum.JumpHeight))
				t.assert(math.abs(lower.CFrame.UpVector.Y) < 0.35, "not lying down: " .. lower.CFrame.UpVector.Y)
				t.assert(math.abs(upright(char)) < 0.5, "the chest is not down: " .. upright(char))
				local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
				t.assert(torso:FindFirstChild("BS_CarryPrompt"), "no PICK UP prompt")
				-- an intern carries them (a teammate does the same through the prompt)
				local m = sp:_spawn("INT_Intern", root.Position + Vector3.new(3, 0, 0), root.Position)
				t.cleanup(function() if m and m.Parent then sp:_despawn(m) end end)
				t.wait(0.6)
				t.assert(b:carry(m, plr), "carry refused")
				t.wait(0.6)
				local up = torso.Position.Y - m.Head.Position.Y
				local side = (Vector3.new(torso.Position.X, 0, torso.Position.Z) - Vector3.new(m.Head.Position.X, 0, m.Head.Position.Z)).Magnitude
				t.log(("carried: torso %.2f above the carrier's head, %.2f studs to the side"):format(up, side))
				t.assert(up > -1.2 and up < 2.5 and side < 3, "not over the shoulder")
				t.assert(b:putDown(plr), "put down refused")
				t.wait(0.6)
				t.assert(b:isCrawling(plr), "putting down ended the crawl")
				t.assert(math.abs(root.Position.Y - m.HumanoidRootPart.Position.Y) < 3, "put down in the air")
				t.assert(b:endCrawl(plr), "endCrawl")
				t.wait(0.3)
				local bad = diff(before, snapshot(char))
				t.assert(#bad == 0, "not restored: " .. table.concat(bad, "; "))
				t.assert(not torso:FindFirstChild("BS_CarryPrompt"), "the prompt is still there")
			end,
		},
		{
			-- P3 (2026-10-04): the chimp's banana peels work. Walk over one:
			-- feet out, a short ragdoll (Bodies), the peel flies off and is
			-- gone; the body comes back exactly; the same spot never slips
			-- you twice.
			name = "banana peel: walk over one, slip (short ragdoll), the peel flies off, back exactly, once per peel",
			slow = true,
			timeout = 40,
			run = function(t)
				local b = bodies(t)
				local s = t.needService("setPieces")
				local plr, char, root, hum = t.needCharacter()
				t.startRun()
				if hum.SeatPart then
					-- 2026-10-05: SeatSafe, never the weld (it can leave SeatPart stuck)
					require(game:GetService("ServerScriptService").Server.Services.SeatSafe).standUp(hum)
					t.wait(0.6)
				end
				-- a clear spot a few studs from them, on the floor
				local peel, at = nil, nil
				local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
				look = if look.Magnitude > 0.1 then look.Unit else Vector3.new(0, 0, -1)
				for k = 0, 7 do
					local dir = CFrame.Angles(0, k * math.pi / 4, 0):VectorToWorldSpace(look)
					local p = root.Position + dir * 5
					peel = s:_peel(Vector3.new(p.X, 0, p.Z), 0)
					if peel then at = p break end
				end
				if not peel then
					t.skip("no clear floor next to the player for a peel")
					return
				end
				t.cleanup(function() if peel.Parent then peel:Destroy() end end)
				t.wait(0.6)
				t.assert(not b:isRagdolled(plr), "slipped before stepping on it")
				local before = snapshot(char)
				local slips0 = s.peelSlips or 0
				local c = peel:GetPivot().Position
				local dir = Vector3.new(c.X - root.Position.X, 0, c.Z - root.Position.Z).Unit
				hum:MoveTo(Vector3.new(c.X, root.Position.Y, c.Z) + dir * 4)
				local walked = false
				local until_ = os.clock() + 4
				while os.clock() < until_ do
					if b:isRagdolled(plr) then walked = true break end
					task.wait()
				end
				local how = "walked"
				if not walked then
					-- the server's MoveTo did not move the client's body: put
					-- them down on it, on their feet, and let the watch see it
					how = "placed"
					root.CFrame = CFrame.lookAt(Vector3.new(c.X, root.Position.Y, c.Z), Vector3.new(c.X, root.Position.Y, c.Z) + dir)
					t.waitFor(function() return b:isRagdolled(plr) end, 2, "stepped on the peel and did not slip")
				end
				t.log(("%s onto the peel; slipped"):format(how))
				t.eq(peel:GetAttribute("Slipped"), true, "the peel is not spent")
				t.eq(s.lastPeelSlip and s.lastPeelSlip.who, plr.Name, "the slip is not theirs")
				t.eq((s.peelSlips or 0) - slips0, 1, "one slip")
				-- the peel flies off and is gone
				local rose = 0
				t.connect(game:GetService("RunService").Heartbeat, function()
					if peel.Parent then rose = math.max(rose, peel:GetPivot().Position.Y) end
				end)
				t.waitFor(function() return peel.Parent == nil end, 2, "the peel is still there")
				t.log(("the peel rose %.2f studs before it went"):format(rose))
				-- limp, short
				local off, total = bodyJointsDisabled(char)
				t.assert(b:isRagdolled(plr) and off == total and total >= 5, "not limp")
				local t0 = os.clock()
				t.waitFor(function() return not b:isRagdolled(plr) end, 5, "never got up")
				t.log(("down for about %.1f s more after the peel went"):format(os.clock() - t0))
				t.wait(0.4)
				local bad = diff(before, snapshot(char))
				t.assert(#bad == 0, "not restored: " .. table.concat(bad, "; "))
				t.eq(char:GetAttribute("BSRagdoll"), false, "attribute after")
				t.assert(root:GetNetworkOwner() == plr, "the player does not own their body again")
				t.waitFor(function() return upright(char) > 0.7 end, 4, "not standing: " .. upright(char))
				-- once per peel: the same spot again does nothing
				root.CFrame = CFrame.new(Vector3.new(c.X, root.Position.Y, c.Z))
				t.wait(0.8)
				t.assert(not b:isRagdolled(plr), "slipped twice on one peel")
				t.eq((s.peelSlips or 0) - slips0, 1, "a second slip")
				local _ = at
			end,
		},
		{
			name = "the sneeze: props blow, never into players, never through the floor, back at the bell",
			slow = true,
			timeout = 60,
			run = function(t)
				local b = bodies(t)
				local sp = t.needService("setPieces")
				local plr, char, root = t.needCharacter()
				t.startRun()
				local desks = sp:_desks()
				if #desks == 0 then t.skip("no desks") end
				local top = desks[1].top
				-- stand at the desk, facing across it
				local stand = top.Position + top.CFrame.LookVector * (top.Size.Z / 2 + 2.2)
				stand = Vector3.new(stand.X, root.Position.Y, stand.Z)
				root.CFrame = CFrame.lookAt(stand, Vector3.new(top.Position.X, stand.Y, top.Position.Z))
				t.wait(0.8)
				local e = b:sneeze(plr)
				t.assert(e, "nobody sneezed")
				t.log(("props %d, papers %d, sound %s"):format(e.props, e.papers, tostring(e.sound)))
				t.assert(e.papers > 0, "no papers")
				t.eq(e.sound, (tonumber(t.Config.SOUNDS.SNEEZE_ID) or 0) > 0, "a sound only when there is an id")
				local rec = b.sneezeRec
				t.assert(rec, "nothing moved")
				for _, s in ipairs(rec.parts) do
					t.eq(s.part.CollisionGroup, "BS_Actors", s.part.Name .. " can hit players")
				end
				local homes = {}
				for _, s in ipairs(rec.parts) do homes[s.part] = { cf = s.cf, anchored = s.anchored, group = s.group } end
				t.waitFor(function() return e.settled end, t.Config.BODIES.SNEEZE.SETTLE + 3, "never settled")
				local moved = 0
				for _, s in ipairs(rec.parts) do
					t.assert(s.part.Position.Y > rec.floor - 0.2, s.part.Name .. " is under the floor")
					t.assert(s.part.Anchored, s.part.Name .. " still loose after SETTLE")
					if (s.part.Position - s.cf.Position).Magnitude > 0.5 then moved += 1 end
				end
				for _, p in ipairs(rec.papers) do
					t.assert(p.Position.Y > rec.floor - 0.2, "a paper is under the floor")
				end
				t.log(("%d of %d prop parts moved; floor %.2f; %s caught by the net"):format(moved, #rec.parts, rec.floor, tostring(e.caught or 0)))
				if e.props > 0 then t.assert(moved > 0, "the props did not blow") end
				t.bell()
				t.wait(0.3)
				t.assert(b.sneezeRec == nil, "not tidied at the bell")
				for p, h in pairs(homes) do
					t.assert((p.Position - h.cf.Position).Magnitude < 0.01, p.Name .. " not back where it was")
					t.eq(p.Anchored, h.anchored, p.Name .. " anchored")
					t.eq(p.CollisionGroup, h.group, p.Name .. " collision group")
				end
				for _, p in ipairs(rec.papers) do t.assert(p.Parent == nil, "a paper is left on the floor") end
			end,
		},
		{
			name = "the sneeze flips the desk: upside down on the floor, the rest knocked off, nobody trapped or flung, back at the bell",
			slow = true,
			timeout = 60,
			run = function(t)
				local b = bodies(t)
				local sp = t.needService("setPieces")
				local plr, char, root = t.needCharacter()
				t.startRun()
				local desks = sp:_desks()
				if #desks == 0 then t.skip("no desks") end
				local top = desks[1].top
				local stand = top.Position + top.CFrame.LookVector * (top.Size.Z / 2 + 2.2)
				stand = Vector3.new(stand.X, root.Position.Y, stand.Z)
				root.CFrame = CFrame.lookAt(stand, Vector3.new(top.Position.X, stand.Y, top.Position.Z))
				t.wait(0.8)
				local before = root.Position
				local e = b:sneeze(plr)
				t.assert(e, "nobody sneezed")
				local rec = b.sneezeRec
				t.assert(rec and rec.flips and #rec.flips == 1, "no desk flipped")
				local f = rec.flips[1]
				t.eq(f.station:GetAttribute("BS_SneezeFlipped"), true, "the station is not marked")
				local homes = {}
				for _, s in ipairs(f.parts) do
					homes[s.part] = s
					t.eq(s.part.CollisionGroup, "BS_Actors", s.part.Name .. " can hit players")
					t.assert(s.part.Anchored, s.part.Name .. " is loose (it must be tweened, anchored)")
				end
				t.waitFor(function() return e.flipDone end, 5, "the flip never finished")
				-- the desk: upside down, its lowest point on the floor
				local deskParts = {}
				for _, s in ipairs(f.parts) do
					if s.part:IsDescendantOf(f.desk) then table.insert(deskParts, s.part) end
				end
				local dtop = f.desk:FindFirstChild("DSK_Top", true)
				t.assert(dtop.CFrame.UpVector.Y < -0.95, ("the desk top is not upside down (up.Y %.2f)"):format(dtop.CFrame.UpVector.Y))
				local lo, hi = b._boundsIn(deskParts, CFrame.identity)
				t.near(lo.Y, rec.floor, 0.12, "the desk does not sit on the floor")
				t.log(("%s flipped: desk %.2f..%.2f (floor %.2f), %d other unit(s): %s"):format(f.station.Name, lo.Y, hi.Y, rec.floor,
					#f.units, table.concat(f.units, ", ")))
				-- everything else on the floor, beside it
				local units = {}
				for _, s in ipairs(f.parts) do
					if not s.part:IsDescendantOf(f.desk) then
						local u: Instance = s.part
						while u.Parent and u.Parent ~= f.station do u = u.Parent end
						units[u] = units[u] or {}
						table.insert(units[u], s.part)
					end
				end
				for u, parts in pairs(units) do
					local ulo = b._boundsIn(parts, CFrame.identity)
					t.near(ulo.Y, rec.floor, 0.12, u.Name .. " is not on the floor")
					local moved = (parts[1].Position - homes[parts[1]].cf.Position).Magnitude
					local home = homes[parts[1]].cf.Position
					t.log(("  %s: from (%.2f, %.2f, %.2f), moved %.2f, desk centre (%.2f, %.2f)"):format(u.Name, home.X, home.Y, home.Z, moved,
						dtop.Position.X, dtop.Position.Z))
					t.assert(moved > 1, ("%s did not fall off (moved %.2f)"):format(u.Name, moved))
				end
				-- nobody trapped or flung: the sneezer stayed put and nothing of it is in a player's way
				t.assert((root.Position - before).Magnitude < 3, ("the sneezer moved %.1f studs"):format((root.Position - before).Magnitude))
				t.assert(root.AssemblyLinearVelocity.Magnitude < 20, "the sneezer is flying")
				local PS = game:GetService("PhysicsService")
				t.eq(PS:CollisionGroupsAreCollidable("BS_Actors", "BS_Players"), false, "actors collide with players")
				-- the player-made desk flip leaves it alone
				local it = t.svc.interact or t.svc.interactables
				if it and it.desks then
					for _, d in ipairs(it.desks) do
						if d.station == f.station then
							it:_flipDesk(plr, d.slot)
							t.assert(not d.flipped, "the player flip took a sneeze-flipped desk")
						end
					end
				end
				t.bell()
				t.wait(0.3)
				t.assert(b.sneezeRec == nil, "not tidied at the bell")
				t.eq(f.station:GetAttribute("BS_SneezeFlipped"), nil, "still marked after the bell")
				for p, s in pairs(homes) do
					t.assert((p.Position - s.cf.Position).Magnitude < 0.01 and p.CFrame.UpVector:Dot(s.cf.UpVector) > 0.9999,
						p.Name .. " not back exactly")
					t.eq(p.CollisionGroup, s.group, p.Name .. " collision group")
					t.eq(p.Anchored, s.anchored, p.Name .. " anchored")
					t.eq(p.CanCollide, s.canCollide, p.Name .. " CanCollide")
				end
			end,
		},
	},
}
