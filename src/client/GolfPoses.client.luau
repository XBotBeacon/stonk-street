--!nonstrict
--[[
	GolfPoses (client) — MINI GOLF (2026-10-16; design §4). Every client
	animates EVERY golfer it can see, from the server's attributes on the
	golfer's character, because a Transform written on one machine is seen
	only there (shared/EmotePoses header):

	  BSGolfPose      CARRY | ADDRESS | CHARGE | STRIKE | WATCH | MAKE | ACE |
	                  MISS | LIPOUT | SHRUG
	  BSGolfPoseAt    server time the pose began (STRIKE -> FOLLOW -> WATCH by time)
	  BSGolfChargeAt  server time of "charge": a watcher works the live power
	                  out itself (GolfCourse.power(now - chargeAt)), so the
	                  back-swing follows the meter with no per-frame traffic
	  BSGolfP         the power at the strike

	With no pose but the putter in the hand: CARRY (the right arm only, so
	the walk plays). The golfer's own client does not wait for the server:
	GolfShot.client sets BS_GolfLocalPose / BS_GolfLocalAt / BS_GolfLocalP
	(local attributes on the character) and those win while they are newer.

	The rule of the codebase: write Motor6D.Transform (or an
	AnimationConstraint's) on RunService.PreSimulation, after the Animator,
	before physics; nothing to put back when it stops. Joints are found by
	shared/EmotePoses.joints (its list now knows Root, the hips, knees and
	wrists). R6: shoulder pitch only, no crouch (EmotePoses.rot).

	THE FEET (measured, not tuned): while crouched, the driver compares the
	feet's height under the root with their height standing (captured while
	the body is unposed) and nudges the Root's dy until they are within 0.02.
	The correction is cached per rig.

	THE HOP on a hole in one: only the golfer's own client pushes its own
	root (HOP, studs/s up; JumpHeight is 0 in the office).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local EmotePoses = require(Shared:WaitForChild("EmotePoses"))
local GolfPoses = require(Shared:WaitForChild("GolfPoses"))
local GolfCourse = require(Shared:WaitForChild("GolfCourse"))

local G = (Config.INTERACT :: any).GOLF
if not G or G.ENABLED == false then return end

local player = Players.LocalPlayer
local PUTTER = "GOLF_PUTTER"
local HOP = 18
local FEET_TOL = 0.02
local HEAD_UP = 0.134 -- MINI GOLF (2026-10-17): GLF_Putter's face centre over its sole
local PC = (G.PUTTER or {}) :: any

do
	local S = G.SWING or {}
	GolfPoses.DOWNSWING = tonumber(S.DOWNSWING) or GolfPoses.DOWNSWING
	GolfPoses.FOLLOW = tonumber(S.FOLLOW) or GolfPoses.FOLLOW
end

type Rig = {
	char: Model,
	joints: { [string]: any },
	cur: { [string]: CFrame },
	restFoot: number?, -- the feet under the root, standing
	fix: number,       -- the measured Root dy correction while crouched
	arm: number,       -- MINI GOLF (2026-10-17): the measured arm lift at address (rad)
	arms: any,         -- MINI GOLF (2026-10-17): this body's solved address arms (solveArms)
	addrFrames: number,
	sternum: Vector3?, -- the point between the shoulders, in the Waist joint's frame
	lastAt: number?,
	hopAt: number?,
}
local rigs: { [Model]: Rig } = {}

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function rigOf(char: Model): Rig
	local r = rigs[char]
	-- MINI GOLF (2026-10-17): a new outfit / ApplyDescription replaces the body's joints;
	-- measured: the cached ones went dead and the golfer stopped posing. Re-find them.
	if r then
		local stale = false
		for _, j in pairs(r.joints) do
			if not j.inst:IsDescendantOf(char) then stale = true break end
		end
		if not stale then return r end
		rigs[char] = nil
	end
	r = { char = char, joints = EmotePoses.joints(char), cur = {}, restFoot = nil, fix = 0, arm = 0, arms = nil, addrFrames = 0, sternum = nil, lastAt = nil, hopAt = nil }
	rigs[char] = r
	char.AncestryChanged:Connect(function()
		if not char:IsDescendantOf(game) then rigs[char] = nil end
	end)
	return r
end

local function holdingPutter(char: Model): boolean
	local t = char:FindFirstChildOfClass("Tool")
	return t ~= nil and (t.Name == PUTTER or t:GetAttribute("BSGolfPutter") == true)
end

-- the pose to draw: the local one (own golfer) while it is newer, else the server's
local function poseOf(char: Model): (string?, number, number, number?)
	local pose = char:GetAttribute("BSGolfPose")
	local at = tonumber(char:GetAttribute("BSGolfPoseAt")) or 0
	local p = tonumber(char:GetAttribute("BSGolfP")) or 0
	local chargeAt = tonumber(char:GetAttribute("BSGolfChargeAt"))
	local lp = char:GetAttribute("BS_GolfLocalPose")
	local lat = tonumber(char:GetAttribute("BS_GolfLocalAt"))
	-- MINI GOLF (2026-10-17): measured, after a QUIT or the last hole the golfer's own
	-- STRIKE stayed set locally and the body stood in the WATCH crouch for good. With no
	-- server pose (no round) a local pose older than 2 s is over.
	if typeof(lp) == "string" and lat and pose == nil and now() - lat > 2 then lp = nil end
	if typeof(lp) == "string" and lat and lat >= at - 0.05 then
		pose, at = lp, lat
		p = tonumber(char:GetAttribute("BS_GolfLocalP")) or p
		if lp == "CHARGE" then chargeAt = lat end
	end
	if typeof(pose) ~= "string" then pose = nil end
	return pose, at, p, chargeAt
end

-- where the golfer's ball is (the rolling copy, else the real one)
local function ballOf(owner: string): Vector3?
	local fx = Workspace:FindFirstChild("BS_GolfFX")
	local copy = fx and fx:FindFirstChild("Roll_" .. owner)
	if copy and copy:IsA("BasePart") then return copy.Position end
	local f = Workspace:FindFirstChild("BS_Golf")
	local balls = f and f:FindFirstChild("Balls")
	local b = balls and balls:FindFirstChild("Ball_" .. owner)
	if b and b:IsA("BasePart") then return b.Position end
	return nil
end

local function footRel(char: Model, root: BasePart): number?
	local lf = char:FindFirstChild("LeftFoot")
	local rf = char:FindFirstChild("RightFoot")
	if not (lf and rf and lf:IsA("BasePart") and rf:IsA("BasePart")) then return nil end
	return math.min(lf.Position.Y - lf.Size.Y / 2, rf.Position.Y - rf.Size.Y / 2) - root.Position.Y
end

local CROUCHED = { ADDRESS = true, CHARGE = true, STRIKE = true, WATCH = true }

--[[
	MINI GOLF (2026-10-17): THE ARMS, SOLVED PER BODY. Measured in Studio: one set of
	angles put her hands on the grip (the owner's avatar) and a default R15's left hand 1.27
	off the shaft, its putter head 1.6 from the ball. So at the first ADDRESS of a
	body the driver solves both arms by forward kinematics (the joints' own C0/C1 or
	attachments, EmotePoses.rot, coordinate descent; a few ms, once per body):
	  the RIGHT grip attachment to the exact CFrame that puts GLF_Putter's face where
	  the stance wants it (Tool.Grip is fixed, so the hand's frame decides the club);
	  the LEFT grip attachment 0.27 up the shaft, its axis along the shaft.
	The stance (Config PUTTER.STANCE_BACK / STANCE_ALONG / FACE_GAP) says where the
	face goes; the arm lift and GolfShot's slide then mop up what is left.
]]
local SHAFT_DOWN = Vector3.new(-0.348, -0.937, 0) -- GLF_Putter's shaft, grip to head, in its frame
-- the mesh frame at address, in the root's frame: X back (-F), Y up, Z to the target (A = -X of the root)
local MESH_AT = CFrame.fromMatrix(Vector3.zero, Vector3.new(0, 0, 1), Vector3.new(0, 1, 0), Vector3.new(-1, 0, 0))

local function link(j: any): (CFrame, CFrame)
	local inst = j.inst
	if inst:IsA("Motor6D") then return inst.C0, inst.C1 end
	return inst.Attachment0.CFrame, inst.Attachment1.CFrame
end

local function armFK(rig: Rig, ut: CFrame, side: string, x: { number }, att: CFrame): CFrame?
	local S, E, W = rig.joints[side .. "Shoulder"], rig.joints[side .. "Elbow"], rig.joints[side .. "Wrist"]
	if not (S and E and W) or S.r6 then return nil end
	local c0, c1 = link(S)
	local cf = ut * c0 * EmotePoses.rot(side .. "Shoulder", false, { x[1], x[2], x[3] }) * c1:Inverse()
	c0, c1 = link(E)
	cf = cf * c0 * EmotePoses.rot(side .. "Elbow", false, { x[4], 0, 0 }) * c1:Inverse()
	c0, c1 = link(W)
	cf = cf * c0 * EmotePoses.rot(side .. "Wrist", false, { x[5], x[6], x[7] }) * c1:Inverse()
	return cf * att
end

local function descend(score: (x: { number }) -> number, x0: { number }): ({ number }, number)
	local x = table.clone(x0)
	local s = score(x)
	local step = 0.12
	for _ = 1, 300 do
		local better = false
		for k = 1, #x do
			for _, d in ipairs({ step, -step }) do
				x[k] += d
				local s2 = score(x)
				if s2 < s then
					s, better = s2, true
				else
					x[k] -= d
				end
			end
		end
		if not better then
			step *= 0.5
			if step < 1e-3 then break end
		end
	end
	return x, s
end

local function limits(x: { number }): number
	local pen = 0
	if x[4] < 0 then pen += 10 * x[4] * x[4] end
	if x[4] > 2.4 then pen += 10 * (x[4] - 2.4) ^ 2 end
	for k = 5, 7 do
		if math.abs(x[k]) > 1.2 then pen += 10 * (math.abs(x[k]) - 1.2) ^ 2 end
	end
	return pen + 0.004 * (x[5] * x[5] + x[6] * x[6] + x[7] * x[7])
end

-- the point between the shoulders in the Waist joint's (UpperTorso side) frame
local function sternumOf(rig: Rig): Vector3?
	if rig.sternum then return rig.sternum end
	local w, r, l = rig.joints.Waist, rig.joints.RightShoulder, rig.joints.LeftShoulder
	if not (w and r and l) or w.r6 then return nil end
	local _, wc1 = link(w)
	local rc0 = link(r)
	local lc0 = link(l)
	rig.sternum = wc1:PointToObjectSpace((rc0.Position + lc0.Position) / 2)
	return rig.sternum
end

-- solve both arms for this body at its address; nil when it cannot (R6, a Parts putter)
local function solveArms(rig: Rig, char: Model, root: BasePart, tool: Tool, ballY: number): any
	local ut = char:FindFirstChild("UpperTorso")
	local rh, lh = char:FindFirstChild("RightHand"), char:FindFirstChild("LeftHand")
	local rga = rh and rh:FindFirstChild("RightGripAttachment")
	local lga = lh and lh:FindFirstChild("LeftGripAttachment")
	local head = tool:FindFirstChild("PTR_HeadCentre", true)
	if not (ut and rga and lga and head and head:IsA("Attachment")) then return nil end
	if tool:GetAttribute("BSGolfPutterFrom") ~= "GLF_Putter" then return nil end
	local utCF = root.CFrame:ToObjectSpace((ut :: BasePart).CFrame) -- all in the root's frame
	local gap = (tonumber(PC.FACE_GAP) or 0.05) + GolfCourse.K(nil, "BALL_R")
	local faceAt = Vector3.new((tonumber(PC.STANCE_ALONG) or 0.15) + gap,
		ballY - GolfCourse.K(nil, "BALL_R") + HEAD_UP - root.Position.Y, -(tonumber(PC.STANCE_BACK) or 1.45))
	local handle = MESH_AT + (faceAt - MESH_AT:VectorToWorldSpace(head.Position))
	local rgWant = handle * tool.Grip
	local up = -MESH_AT:VectorToWorldSpace(SHAFT_DOWN)
	local lgWant = rgWant.Position + up * 0.27
	local A = GolfPoses.ADDRESS
	local function start(side: string): { number }
		local sh, e, w = A[side .. "Shoulder"], A[side .. "Elbow"], A[side .. "Wrist"]
		return { sh[1], sh[2], sh[3], e[1], w[1], w[2], w[3] }
	end
	local rAtt, lAtt = (rga :: Attachment).CFrame, (lga :: Attachment).CFrame
	local xr, sr = descend(function(x)
		local g = armFK(rig, utCF, "Right", x, rAtt)
		if not g then return math.huge end
		local d = (g.Position - rgWant.Position).Magnitude
		local o = (3 - g.RightVector:Dot(rgWant.RightVector) - g.UpVector:Dot(rgWant.UpVector)
			- g.LookVector:Dot(rgWant.LookVector))
		return d * d + 0.25 * o + limits(x)
	end, start("Right"))
	local xl, sl = descend(function(x)
		local g = armFK(rig, utCF, "Left", x, lAtt)
		if not g then return math.huge end
		local d = (g.Position - lgWant).Magnitude
		return d * d + 0.25 * (1 - g.UpVector:Dot(up)) + limits(x)
	end, start("Left"))
	-- the pendulum's pivot: on the vertical through the face, at the shoulders' height.
	-- Measured: about the point between the shoulders the face sat right of the arc's
	-- bottom, so it rose going back and dug 0.11 into the felt going through.
	local pivot: Vector3? = nil
	local w = rig.joints.Waist
	local st = sternumOf(rig)
	if w and st and not w.r6 then
		local _, wc1 = link(w)
		local J = utCF * wc1
		local h = J:PointToObjectSpace(faceAt)
		local u = J:VectorToObjectSpace(Vector3.yAxis)
		u = Vector3.new(u.X, u.Y, 0)
		if u.Magnitude > 0.5 then
			u = u.Unit
			pivot = h + u * (st - h):Dot(u)
		end
	end
	return { Right = xr, Left = xl, scoreR = sr, scoreL = sl, pivot = pivot }
end

local function applyArms(angles: any, arms: any)
	for _, side in ipairs({ "Right", "Left" }) do
		local x = arms[side]
		angles[side .. "Shoulder"] = { x[1], x[2], x[3] }
		angles[side .. "Elbow"] = { x[4], 0, 0 }
		angles[side .. "Wrist"] = { x[5], x[6], x[7] }
	end
end


local function drive(char: Model, dt: number)
	local root = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not (root and root:IsA("BasePart") and hum) or hum.Health <= 0 then return end
	local pose, at, pBack, chargeAt = poseOf(char)
	local el = now() - at
	if pose == nil and holdingPutter(char) then pose = "CARRY" end
	-- a timed celebration that ran out -> CARRY (or nothing)
	local ctx: any = { pBack = pBack, p = 0 }
	if pose == "CHARGE" and chargeAt then
		ctx.p = GolfCourse.power(math.max(now() - chargeAt, 0))
	end
	local owner = (Players:GetPlayerFromCharacter(char) or {} :: any).Name
	if (pose == "STRIKE" or pose == "WATCH") and owner then
		local b = ballOf(owner)
		local head = char:FindFirstChild("Head")
		if b and head and head:IsA("BasePart") then
			local rel = root.CFrame:PointToObjectSpace(b)
			local hy = head.Position.Y - root.Position.Y
			ctx.lookYaw = math.atan2(-rel.X, -rel.Z)
			ctx.lookPitch = math.atan2(rel.Y - hy, math.sqrt(rel.X * rel.X + rel.Z * rel.Z))
		end
	end
	local angles, dy, done = GolfPoses.frame(pose, el, ctx)
	if done and pose ~= nil and pose ~= "CARRY" then
		pose = if holdingPutter(char) then "CARRY" else nil
		angles, dy = GolfPoses.frame(pose, 0, ctx)
	end
	local rig = rigOf(char)
	-- MINI GOLF (2026-10-17): this body's solved arms at address (solveArms)
	local live = pose == "ADDRESS" or pose == "CHARGE"
		or (pose == "STRIKE" and el < GolfPoses.DOWNSWING + GolfPoses.FOLLOW + GolfPoses.FOLLOW_HOLD)
	if pose == "ADDRESS" then rig.addrFrames += 1 else rig.addrFrames = 0 end
	if live and rig.arms then applyArms(angles, rig.arms) end
	-- the feet: standing reference while unposed, a measured correction while crouched
	local fr = footRel(char, root)
	if pose == nil or pose == "CARRY" then
		if fr and hum.MoveDirection.Magnitude < 0.1 and hum.FloorMaterial ~= Enum.Material.Air then rig.restFoot = fr end
	elseif CROUCHED[pose] and fr and rig.restFoot then
		local err = (rig.restFoot :: number) - fr -- + = the feet sank below standing
		if math.abs(err) > FEET_TOL then
			rig.fix = math.clamp(rig.fix + err * 0.3, -0.5, 0.5)
		end
	end
	-- the hop (our own golfer only, once per ACE)
	if pose == "ACE" and char == player.Character and rig.hopAt ~= at and el < 0.3 then
		rig.hopAt = at
		local v = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(v.X * 0.3, HOP, v.Z * 0.3)
	end
	if pose == nil then
		-- nothing to draw: let the joints go (the Animator's next frame is the rest pose)
		if next(rig.cur) ~= nil then table.clear(rig.cur) end
		return
	end
	local k = 1 - math.exp(-GolfPoses.BLEND_RATE * dt)
	-- MINI GOLF (2026-10-17): the strike runs on its exact curve, k = 1. Measured: the old
	-- 60/s blend cut the pendulum's arc on a chord (a Lerp moves the pivot's translation
	-- in a straight line) and the face dug 0.06 into the felt at the ball.
	if pose == "STRIKE" then k = if live then 1 else 1 - math.exp(-60 * dt) end
	local used: { [string]: boolean } = {}
	for name, a in pairs(angles) do
		local j = rig.joints[name]
		if j and j.inst.Parent then
			local target: CFrame
			if name == "Root" then
				target = CFrame.Angles(a[1], 0, 0)
			else
				target = EmotePoses.rot(name, j.r6, a)
				-- MINI GOLF (2026-10-17): the shoulders take two turns in the TORSO's frame
				-- first: the measured arm lift (pitch) and the pendulum (a[4], a roll)
				-- the pendulum: the UpperTorso rolls about the point between the shoulders
				local st = if name == "Waist" and (a[4] or 0) ~= 0 then ((rig.arms and rig.arms.pivot) or sternumOf(rig)) else nil
				if st then
					target = target * CFrame.new(st) * CFrame.Angles(0, 0, a[4]) * CFrame.new(-st)
				end
				if not j.r6 and (name == "RightShoulder" or name == "LeftShoulder") then
					local lift = if live then rig.arm else 0
					if lift ~= 0 then target = CFrame.Angles(lift, 0, 0) * target end
				end
			end
			local cur = rig.cur[name] or CFrame.identity
			cur = cur:Lerp(target, k)
			rig.cur[name] = cur
			used[name] = true
		end
	end
	-- the root's drop (a crouch moves the LowerTorso down under the root)
	local rj = rig.joints.Root
	if rj and not rj.r6 then
		local want = if CROUCHED[pose] then dy + rig.fix else dy
		local cur = rig.cur.Root or CFrame.identity
		local rot = if angles.Root then CFrame.Angles(angles.Root[1], 0, 0) else CFrame.identity
		local target = CFrame.new(0, want, 0) * rot
		rig.cur.Root = cur:Lerp(target, k)
		used.Root = true
	end
	-- joints that this pose no longer names ease back to rest
	for name, cur in pairs(rig.cur) do
		if not used[name] then
			local back = cur:Lerp(CFrame.identity, k)
			if (back.Position.Magnitude < 1e-3) and back.LookVector:Dot(Vector3.new(0, 0, -1)) > 0.99999 then
				rig.cur[name] = nil
			else
				rig.cur[name] = back
			end
		end
	end
	for name, cf in pairs(rig.cur) do
		local j = rig.joints[name]
		if j and j.inst.Parent then
			j.inst.Transform = cf
		end
	end
	-- MINI GOLF (2026-10-17): the putter head on the felt, measured like the feet. Bodies
	-- differ in arm length and hand height, and Tool.Grip is one CFrame for all of
	-- them, so at ADDRESS (the ball at rest) both arms lift or drop until
	-- PTR_HeadCentre sits HEAD_UP over the felt under the ball. Cached per rig.
	-- (ADDRESS only, measured: during CHARGE the swing's own arc fed the fix, the arms
	-- sank 0.07 and the face dug into the felt at the ball)
	if pose == "ADDRESS" and owner then
		local tool = char:FindFirstChildOfClass("Tool")
		local att = tool and tool:FindFirstChild("PTR_HeadCentre", true)
		local b = ballOf(owner)
		if pose == "ADDRESS" and rig.arms == nil and rig.addrFrames == 20 and tool and b then
			-- the torso has settled into the crouch: solve this body's arms once
			local ok, res = pcall(solveArms, rig, char, root, tool :: Tool, b.Y)
			rig.arms = if ok and res then res else false
			rig.arm = 0
			if not ok then warn("[GolfPoses] arms: " .. tostring(res)) end
		end
		if att and att:IsA("Attachment") and b and rig.arms ~= nil then
			local want = b.Y - GolfCourse.K(nil, "BALL_R") + HEAD_UP
			local err = want - att.WorldPosition.Y
			if math.abs(err) > 0.02 then rig.arm = math.clamp(rig.arm + err * 0.25, -0.6, 0.6) end
		end
	end
end

RunService.PreSimulation:Connect(function(dt)
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		if char then
			local active = char:GetAttribute("BSGolfPose") ~= nil or char:GetAttribute("BS_GolfLocalPose") ~= nil
				or holdingPutter(char) or (rigs[char] ~= nil and next(rigs[char].cur) ~= nil)
			if active then
				local ok, err = pcall(drive, char, dt)
				if not ok then warn("[GolfPoses] " .. tostring(err)) end
			end
		end
	end
end)

-- Studio: what the driver is drawing, per golfer (BS_GolfProbe "poses" reads this)
if RunService:IsStudio() then
	local f = Instance.new("BindableFunction")
	f.Name = "BS_GolfPoses"
	f.OnInvoke = function()
		local out = {}
		for char, rig in pairs(rigs) do
			local pose, at = poseOf(char)
			local joints = {}
			for k in pairs(rig.joints) do table.insert(joints, k) end
			table.sort(joints)
			out[char.Name] = { pose = pose, el = now() - at, fix = rig.fix, restFoot = rig.restFoot,
				driving = (function() local n = 0 for _ in pairs(rig.cur) do n += 1 end return n end)(), joints = joints }
		end
		return out
	end
	f.Parent = player
end
