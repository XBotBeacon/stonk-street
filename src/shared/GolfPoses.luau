--!strict
--[[
	GolfPoses — the putting animations' maths (MINI GOLF, 2026-10-16;
	design §4). Pure: a pose name, the seconds since it began and a little
	context in; joint angles out. client/GolfPoses.client turns the angles
	into Motor6D / AnimationConstraint Transforms (EmotePoses.rot) on
	PreSimulation, for EVERY golfer, from the server's attributes (BSGolfPose,
	BSGolfPoseAt, BSGolfChargeAt, BSGolfP). No Animation assets.

	Angles are { pitch, yaw, roll } in EmotePoses terms (the RIGHT side; the
	left mirrors yaw and roll), radians:
	    pitch + : an arm / a thigh swings FORWARD; the Neck and Waist tip
	              BACK (look up / lean back: LEAN_A's Waist +0.22 leans back,
	              HUM's Neck -0.18 is eyes down). So the address bend is a
	              NEGATIVE Waist pitch (the design's table wrote +0.38).
	    yaw   + : a forward arm swings in; the Neck turns to the LEFT
	    roll  + : the right arm swings OUT to the side (the left, mirrored)
	The putting pendulum is a ROLL: the target is to the golfer's left, so
	the back-swing (away from it) is a +roll of the right arm and a world-
	same swing of the left (a -roll in EmotePoses terms). SWING_SIGN flips
	the whole swing in one place if Studio shows it backwards.

	Every number is a starting point to calibrate by MEASURING on
	NPC_Pitchman and a catalogue body (the putter's PTR_HeadCentre within
	0.15 of the ball at ADDRESS, the feet within 0.02 of the floor), the way
	EmotePoses was. The feet are held down by the driver (a measured Root dy).

	  GolfPoses.JOINTS                    the joints the driver may move
	  GolfPoses.frame(pose, el, ctx)      -> { [joint] = {p, y, r} }, rootDy, done
	        ctx = { p = live power (CHARGE), pBack = power at the strike,
	                lookYaw, lookPitch = the ball relative to the head (WATCH) }
	  GolfPoses.swing(pose, el, ctx)      the pendulum angle alpha (- = back)
	  GolfPoses.TIMED[pose]               seconds a celebration lasts (then CARRY)
]]

local GolfPoses = {}

GolfPoses.JOINTS = {
	"RightShoulder", "LeftShoulder", "RightElbow", "LeftElbow", "Neck", "Waist",
	"Root", "RightHip", "LeftHip", "RightKnee", "LeftKnee", "RightWrist", "LeftWrist",
}

-- MINI GOLF (2026-10-17): measured on her avatar, +1 took the back-swing TOWARD the target
GolfPoses.SWING_SIGN = -1
GolfPoses.DOWNSWING = 0.16
GolfPoses.FOLLOW = 0.22
GolfPoses.FOLLOW_HOLD = 0.5
GolfPoses.BLEND_RATE = 18 -- per second, critically damped

-- celebrations and slumps: seconds, then CARRY
GolfPoses.TIMED = { MAKE = 0.9, ACE = 1.6, MISS = 1.0, LIPOUT = 1.6, SHRUG = 0.7 }

type Angles = { [string]: { number } }

local ADDRESS: Angles = {
	Waist = { -0.38, 0, 0 },
	Neck = { -0.35, 0, 0 },
	-- MINI GOLF (2026-10-17): solved by forward kinematics on the owner's avatar
	-- at this Waist bend: both grip attachments on the putter's shaft, the right hand
	-- 0.31 down the grip, the left 0.27 above it, each wrist turned so the shaft runs
	-- through the fist (alignment 0.82 / 0.85), no forearm behind the torso's front.
	-- The 0.55 / 0.32 start left the hands 1.78 apart.
	RightShoulder = { 0.36, 0.87, 0.10 },
	LeftShoulder = { 0.53, 1.13, 0.12 },
	RightElbow = { 0.05, 0, 0 },
	LeftElbow = { 0.05, 0, 0 },
	RightHip = { 0.30, 0, 0 },
	LeftHip = { 0.30, 0, 0 },
	RightKnee = { -0.45, 0, 0 },
	LeftKnee = { -0.45, 0, 0 },
	RightWrist = { 0.67, 0.02, 0.49 },
	LeftWrist = { 0.54, 0.03, 0.49 },
}
local ADDRESS_DY = -0.28

local CARRY: Angles = {
	RightShoulder = { 0.25, 0, 0.05 },
	RightElbow = { 0.35, 0, 0 },
}

GolfPoses.ADDRESS = ADDRESS
GolfPoses.CARRY = CARRY

local function copy(a: Angles): Angles
	local out: Angles = {}
	for k, v in pairs(a) do out[k] = { v[1], v[2], v[3], v[4] } end
	return out
end

local function add(a: Angles, joint: string, i: number, d: number)
	local v = a[joint]
	if not v then
		v = { 0, 0, 0 }
		a[joint] = v
	end
	v[i] = (v[i] or 0) + d
end

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end

-- the pendulum at the back of the swing for power p
function GolfPoses.backAlpha(p: number): number
	return -(0.12 + 0.55 * clamp01(p))
end

-- the pendulum angle alpha: - is the back-swing (away from the target)
function GolfPoses.swing(pose: string, el: number, ctx: any): number
	if pose == "CHARGE" then
		return GolfPoses.backAlpha(ctx.p or 0)
	end
	local back = GolfPoses.backAlpha(ctx.pBack or ctx.p or 0)
	if pose == "STRIKE" then
		local D, F, H = GolfPoses.DOWNSWING, GolfPoses.FOLLOW, GolfPoses.FOLLOW_HOLD
		local fwd = 0.7 * math.abs(back) + 0.1
		if el < D then
			local x = clamp01(el / D)
			return back * (1 - x * x) -- ease-in: the strike at alpha 0 = T0
		elseif el < D + F then
			local x = clamp01((el - D) / F)
			return fwd * (1 - (1 - x) * (1 - x)) -- ease-out into the follow-through
		elseif el < D + F + H then
			return fwd
		end
		return 0
	end
	return 0
end

-- the swing applied to a pose (design §4.3 CHARGE)
-- MINI GOLF (2026-10-17): the pendulum is the shoulders' rock. Waist's 4th angle is a
-- roll of the UpperTorso about the point between the shoulders (the driver turns it
-- into a Transform about that point), so both arms and the putter swing as one
-- rigid triangle and the hands stay on the grip; the Neck takes it back so the
-- eyes stay on the ball. The design's per-arm rolls turned each arm about its own
-- shoulder, which parts the hands by the angle x the shoulders' width.
GolfPoses.SWING_ARMS = 0.45
local function applySwing(a: Angles, alpha: number, p: number)
	local s = alpha * GolfPoses.SWING_SIGN
	add(a, "Waist", 4, GolfPoses.SWING_ARMS * s)
	add(a, "Neck", 3, -GolfPoses.SWING_ARMS * s)
	-- quiet wrists: the design's +0.1 * p wrist hinge pulled the head 0.2 off the line
	local _ = p
end

local function lerpAngles(a: Angles, b: Angles, t: number): Angles
	local out: Angles = {}
	for k, v in pairs(a) do
		local w = b[k] or { 0, 0, 0 }
		out[k] = { v[1] + (w[1] - v[1]) * t, v[2] + (w[2] - v[2]) * t, v[3] + (w[3] - v[3]) * t,
			(v[4] or 0) + ((w[4] or 0) - (v[4] or 0)) * t }
	end
	for k, w in pairs(b) do
		if not out[k] then out[k] = { w[1] * t, w[2] * t, w[3] * t } end
	end
	return out
end

--[[
	The target angles for `pose`, `el` seconds after it began. Returns
	(angles, root dy, done): `done` is true once a timed pose has run out
	(the driver falls back to CARRY).
]]
function GolfPoses.frame(pose: string?, el: number, ctx: any?): (Angles, number, boolean)
	local c = ctx or {}
	el = math.max(el or 0, 0)
	if pose == nil or pose == "" then
		return {}, 0, true
	end
	if pose == "CARRY" then
		return copy(CARRY), 0, false
	end
	if pose == "ADDRESS" then
		return copy(ADDRESS), ADDRESS_DY, false
	end
	if pose == "CHARGE" then
		local a = copy(ADDRESS)
		local p = clamp01(c.p or 0)
		applySwing(a, GolfPoses.swing("CHARGE", el, c), p)
		return a, ADDRESS_DY, false
	end
	if pose == "STRIKE" then
		local D, F, H = GolfPoses.DOWNSWING, GolfPoses.FOLLOW, GolfPoses.FOLLOW_HOLD
		local p = clamp01(c.pBack or 0)
		if el < D + F + H then
			local a = copy(ADDRESS)
			applySwing(a, GolfPoses.swing("STRIKE", el, c), p * (1 - clamp01(el / D)))
			-- the head turns down the line during the hold
			if el > D + F then
				local x = clamp01((el - D - F) / H)
				add(a, "Neck", 2, 1.1 * x)
			end
			return a, ADDRESS_DY, false
		end
		return GolfPoses.frame("WATCH", el - (D + F + H), c)
	end
	if pose == "WATCH" then
		-- stands up a little, the putter down to the carry, the head on the ball
		local a = copy(ADDRESS)
		a.Waist = { -0.20, 0, 0 }
		a.RightShoulder = { CARRY.RightShoulder[1], 0.1, 0 }
		a.LeftShoulder = { 0.2, 0.1, 0 }
		a.RightElbow = { CARRY.RightElbow[1], 0, 0 }
		a.RightHip = { 0.12, 0, 0 }
		a.LeftHip = { 0.12, 0, 0 }
		a.RightKnee = { -0.18, 0, 0 }
		a.LeftKnee = { -0.18, 0, 0 }
		local yaw = math.clamp(c.lookYaw or 1.1, -1.3, 1.3)
		local pitch = math.clamp(c.lookPitch or -0.35, -0.5, 0.5)
		a.Neck = { pitch, yaw, 0 }
		return a, -0.12, false
	end
	if pose == "MAKE" then
		local T = GolfPoses.TIMED.MAKE
		local a = copy(CARRY)
		-- MINI GOLF (2026-10-17): measured on her avatar, {2.4, 0.2, 0} put the fist 1.2
		-- BEHIND the body at shoulder height; this one pumps in front, at the shoulder
		a.RightShoulder = { 1.24, 0.52, -0.2 }
		-- two pumps 0.18 s apart: the elbow 2.0 (in) -> 1.2 (up)
		local pump = if el < 0.36 then math.abs(math.sin(math.pi * el / 0.18)) else 0
		a.RightElbow = { 1.2 + 0.8 * pump, 0, 0 }
		a.Waist = { 0.1, 0, 0 }
		a.Neck = { 0.15, 0, 0 }
		return a, 0, el >= T
	end
	if pose == "ACE" then
		local T = GolfPoses.TIMED.ACE
		-- MINI GOLF (2026-10-17): {2.9, 0, 0.25} measured: hands wide and 0.84 behind the
		-- head. Straight up beside the head instead (her short arms top out at y 2.65)
		local a: Angles = {
			RightShoulder = { 2.57, 0.18, -0.18 },
			LeftShoulder = { 2.57, 0.18, -0.18 },
			RightElbow = { 0.15, 0, 0 },
			LeftElbow = { 0.15, 0, 0 },
			Neck = { 0.2, 0, 0 },
			Waist = { 0.08, 0, 0 },
		}
		if el > 1.2 then
			-- then MAKE's second pump
			local x = el - 1.2
			a.LeftShoulder = { 0.2, 0, 0.05 }
			a.LeftElbow = { 0.2, 0, 0 }
			a.RightShoulder = { 1.24, 0.52, -0.2 }
			a.RightElbow = { 1.2 + 0.8 * math.abs(math.sin(math.pi * math.min(x, 0.18) / 0.18)), 0, 0 }
		end
		return a, 0, el >= T
	end
	if pose == "MISS" then
		local T = GolfPoses.TIMED.MISS
		local a: Angles = {
			Neck = { -0.5, 0, 0 },
			Waist = { -0.22, 0, 0 },
			RightShoulder = { 0.25, 0, -0.15 },
			LeftShoulder = { 0.1, 0, -0.15 },
			RightElbow = { 0.3, 0, 0 },
			-- two taps of the putter head on the felt
			RightWrist = { 0.3 * math.abs(math.sin(math.pi * math.min(el, 0.5) / 0.25)), 0, 0 },
		}
		return a, 0, el >= T
	end
	if pose == "LIPOUT" then
		local T = GolfPoses.TIMED.LIPOUT
		-- MINI GOLF (2026-10-17): {2.6, 0.9, 0} / 2.3 measured: hands 1.9 out from the head.
		-- Solved: the hands at the sides of the head (0.9 out, 0.45 down from its top)
		local head: Angles = {
			RightShoulder = { 2.14, -0.02, -0.28 },
			LeftShoulder = { 2.14, -0.02, -0.28 },
			RightElbow = { 1.19, 0, 0 },
			LeftElbow = { 1.19, 0, 0 },
			Neck = { 0.1, 0, 0 },
		}
		if el < 0.8 then return head, 0, false end
		local slump = GolfPoses.frame("MISS", el - 0.8, c)
		return lerpAngles(head, slump, clamp01((el - 0.8) / 0.25)), 0, el >= T
	end
	if pose == "SHRUG" then
		local T = GolfPoses.TIMED.SHRUG
		local a: Angles = {
			RightShoulder = { 0.6, 0, 0.6 },
			LeftShoulder = { 0.6, 0, 0.6 },
			RightElbow = { 1.4, 0, 0 },
			LeftElbow = { 1.4, 0, 0 },
			Neck = { 0.05, 0, 0 },
		}
		return a, 0, el >= T
	end
	return {}, 0, true
end

-- the poses the server may set (GolfShot / tests check against this)
GolfPoses.NAMES = { "CARRY", "ADDRESS", "CHARGE", "STRIKE", "WATCH", "MAKE", "ACE", "MISS", "LIPOUT", "SHRUG" }

return GolfPoses
