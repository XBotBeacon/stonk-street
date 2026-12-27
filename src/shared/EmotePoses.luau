--!nonstrict
--[[
	EmotePoses — OCT3 LANE B. The poses behind THE CHEST THUMP and the four
	PASS_CHANT emotes, and the driver that holds a rig in them. Shared,
	because a player's own client drives that player's body and the server
	drives the mentor's.

	── WHY TRANSFORM, WRITTEN EVERY STEP ─────────────────────────────
	No animation asset is uploaded for any of this. The first version bent
	the joint's REST frame (Motor6D.C0 / AnimationConstraint.Attachment0) and
	let the idle play on top. That holds on a Motor6D body, and is UNDONE on
	the new-joint catalog bodies (an AnimationConstraint per joint — the
	owner's own avatar, measured 2026-10-03): the Animator computes Transform
	against the rig's original frames, so a turned Attachment0 is turned
	straight back. The fist moved 0.2 studs instead of 2.

	So the driver writes `Transform` itself, on RunService.PreSimulation —
	after the Animator has written its own for the frame and before physics
	places the parts — for exactly the joints the emote uses, for as long as
	it runs. Nothing else is touched, so there is nothing to put back: when
	the driver stops, the Animator's next frame is the rest pose again.

	Who drives what: the physics owner. A player's body is owned by their
	client, so the server sends that client the emote and it drives its own
	character (the parts it places replicate to everybody). An NPC is the
	server's, so the server drives it.

	── ANGLES ─────────────────────────────────────────────────────────
	In R15 terms, for the RIGHT side, applied in the joint's frame:
	    pitch  about X — the arm swings FORWARD (a hanging arm points at -Z)
	    yaw    about Y, after the pitch — a forward arm swings INWARD
	    roll   about Z, first — the arm swings OUT to the side
	The left side mirrors yaw and roll. On R6 only the shoulder pitch is used
	(about Z, mirrored). Elbows bend by pitch; Neck / Waist nod and turn.
	Calibrated on NPC_Pitchman (a catalog AnimationConstraint body) by
	measuring the hand in the torso's frame, 2026-10-03.
]]

local RunService = game:GetService("RunService")

local P = {}

local R6 = {
	RightShoulder = "Right Shoulder",
	LeftShoulder = "Left Shoulder",
	Neck = "Neck",
}
local JOINTS = { "RightShoulder", "LeftShoulder", "RightElbow", "LeftElbow", "Neck", "Waist" }
-- MINI GOLF (2026-10-16): the putting poses (shared/GolfPoses) also bend the
-- legs, the root and the wrists. Additive: an emote only ever drives the
-- joints its own poses name, so these extra names change nothing for them.
for _, n in ipairs({ "Root", "RightHip", "LeftHip", "RightKnee", "LeftKnee", "RightWrist", "LeftWrist" }) do
	table.insert(JOINTS, n)
end

-- Every joint the driver may move, by R15 name: { inst, r6 }.
function P.joints(model: Model): { [string]: any }
	local out = {}
	local isR6 = model:FindFirstChild("Torso") ~= nil and model:FindFirstChild("UpperTorso") == nil
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("Motor6D") or d:IsA("AnimationConstraint") then
			for _, n in ipairs(JOINTS) do
				if isR6 then
					if d:IsA("Motor6D") and R6[n] == d.Name then out[n] = { inst = d, r6 = true } end
				elseif d.Name == n then
					out[n] = { inst = d, r6 = false }
				end
			end
		end
	end
	return out
end

function P.rot(name: string, r6: boolean, r: any): CFrame
	local pitch, yaw, roll = r[1] or 0, r[2] or 0, r[3] or 0
	local left = string.sub(name, 1, 4) == "Left"
	if r6 then
		if name == "Neck" then return CFrame.Angles(pitch, 0, 0) end
		if string.find(name, "Shoulder") then return CFrame.Angles(0, 0, if left then -pitch else pitch) end
		return CFrame.identity
	end
	if left then yaw, roll = -yaw, -roll end
	return CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0) * CFrame.Angles(0, 0, roll)
end

-- ── the poses ───────────────────────────────────────────────────────
local POSES = {
	REST = {},
	-- fist ON the chest (0.10 studs from the chest point on NPC_Pitchman)
	THUMP_IN = {
		RightShoulder = { 0.3, 1.5, 0 },
		RightElbow = { 1.7, 0, 0 },
		Neck = { 0.12, 0, 0 },
	},
	-- fist pulled back off the chest, ~0.6 studs out in front of it
	THUMP_OUT = {
		RightShoulder = { 0.8, 1.0, 0 },
		RightElbow = { 1.0, 0, 0 },
		Neck = { 0.05, 0, 0 },
	},
	-- both hands flat on the chest, eyes down, a slow sway
	HUM_A = {
		RightShoulder = { 0.0, 1.4, 0 },
		RightElbow = { 1.75, 0, 0 },
		LeftShoulder = { 0.0, 1.4, 0 },
		LeftElbow = { 1.75, 0, 0 },
		Neck = { -0.18, 0.08, 0 },
		Waist = { 0, 0.08, 0 },
	},
	HUM_B = {
		RightShoulder = { 0.0, 1.4, 0 },
		RightElbow = { 1.75, 0, 0 },
		LeftShoulder = { 0.0, 1.4, 0 },
		LeftElbow = { 1.75, 0, 0 },
		Neck = { -0.1, -0.08, 0 },
		Waist = { 0, -0.08, 0 },
	},
	-- forearms out over the desk, one hand up, one hand down
	DRUM_R = {
		RightShoulder = { 0.6, 0.6, 0 },
		RightElbow = { 1.0, 0, 0 },
		LeftShoulder = { 0.8, 0.6, 0 },
		LeftElbow = { 0.3, 0, 0 },
		Neck = { -0.12, 0, 0 },
	},
	DRUM_L = {
		RightShoulder = { 0.8, 0.6, 0 },
		RightElbow = { 0.3, 0, 0 },
		LeftShoulder = { 0.6, 0.6, 0 },
		LeftElbow = { 1.0, 0, 0 },
		Neck = { -0.12, 0, 0 },
	},
	-- the right hand high on an invisible bell rope, then hauled down
	BELL_UP = {
		RightShoulder = { 2.85, 0.1, 0 },
		RightElbow = { 0.25, 0, 0 },
		Neck = { 0.25, 0, 0 },
	},
	BELL_DOWN = {
		RightShoulder = { 1.25, 0.25, 0 },
		RightElbow = { 1.1, 0, 0 },
		Waist = { 0.12, 0, 0 },
		Neck = { 0.1, 0, 0 },
	},
}
P.POSES = POSES

-- `beat` marks the step that lands a sound; `sound` / `loopSound` name the
-- Config.MECHANICS.CHANT field holding its id.
P.EMOTES = {
	CHEST_THUMP = {
		label = "THE CHEST THUMP",
		steps = { { "THUMP_OUT", 0.28 }, { "THUMP_IN", 0.32, beat = true } },
		sound = "THUMP_ID", loopSound = "HUM_ID",
	},
	HUM = {
		label = "THE HUM",
		steps = { { "HUM_A", 0.9 }, { "HUM_B", 0.9 } },
		loopSound = "HUM_ID",
	},
	DESK_DRUM = {
		label = "THE DESK DRUM",
		steps = { { "DRUM_R", 0.18, beat = true }, { "DRUM_L", 0.18, beat = true } },
		sound = "DRUM_ID",
	},
	THE_BELL = {
		label = "THE BELL",
		steps = { { "BELL_UP", 0.45 }, { "BELL_DOWN", 0.35, beat = true }, { "REST", 0.4 } },
		sound = "BELL_ID",
	},
}
P.ORDER = { "CHEST_THUMP", "HUM", "DESK_DRUM", "THE_BELL" }

--[[
	M1 (2026-10-05): THE DESK MOVES (PASS_DESK_MOVES). Four deadpan
	office emotes on the same driver. `pass` names the pass that plays them
	(an emote without one is PASS_CHANT's). Angles found by a forward-
	kinematics search on a standard R15 block rig (UpperTorso space, hand
	targets: the right ear (0.62, 1.3, -0.05) for the phone, behind the head
	(0.3, 1.55, 0.45) for the lean, palms 0.32 apart in front of the chest for
	the clap). Calibrate on a catalog body in Studio the way the chant's were
	(Dev/Tests/Monetization logs the hand positions).
]]
POSES.CLAP_OPEN = {
	RightShoulder = { 1.25, 0.55, 0 }, RightElbow = { 0.55, 0, 0 },
	LeftShoulder = { 1.25, 0.55, 0 }, LeftElbow = { 0.55, 0, 0 },
	Neck = { -0.04, 0, 0 },
}
POSES.CLAP_SHUT = {
	RightShoulder = { 1.25, 0.8, 0 }, RightElbow = { 0.55, 0, 0 },
	LeftShoulder = { 1.25, 0.8, 0 }, LeftElbow = { 0.55, 0, 0 },
	Neck = { -0.04, 0, 0 },
}
-- the phone held to the right ear, head tilted into it; then the free hand
-- out, palm up: "sell"
POSES.PHONE_EAR = {
	RightShoulder = { 0.4, 1.3, 1.5 }, RightElbow = { 2.5, 0, 0 },
	LeftShoulder = { 0, 0, 0 }, LeftElbow = { 0, 0, 0 },
	Neck = { 0.04, 0, -0.18 },
}
POSES.PHONE_SELL = {
	RightShoulder = { 0.4, 1.3, 1.5 }, RightElbow = { 2.5, 0, 0 },
	LeftShoulder = { 1.15, -0.25, 0.3 }, LeftElbow = { 0.6, 0, 0 },
	Neck = { 0.08, -0.1, -0.18 },
}
-- leaning back, both hands behind the head, looking at the ceiling
POSES.LEAN_A = {
	RightShoulder = { 3.0, -1.2, -0.4 }, RightElbow = { 1.6, 0, 0 },
	LeftShoulder = { 3.0, -1.2, -0.4 }, LeftElbow = { 1.6, 0, 0 },
	Waist = { 0.22, 0, 0 }, Neck = { 0.12, 0, 0 },
}
POSES.LEAN_B = {
	RightShoulder = { 3.0, -1.2, -0.4 }, RightElbow = { 1.6, 0, 0 },
	LeftShoulder = { 3.0, -1.2, -0.4 }, LeftElbow = { 1.6, 0, 0 },
	Waist = { 0.26, 0.05, 0 }, Neck = { 0.16, 0.05, 0 },
}
-- both arms out, pointing; the recoil lifts them
POSES.GUNS_AIM = {
	RightShoulder = { 1.5, 0.2, 0 }, RightElbow = { 0.15, 0, 0 },
	LeftShoulder = { 1.5, 0.2, 0 }, LeftElbow = { 0.15, 0, 0 },
	Neck = { 0, 0.12, 0 },
}
POSES.GUNS_KICK = {
	RightShoulder = { 1.85, 0.2, 0 }, RightElbow = { 0.35, 0, 0 },
	LeftShoulder = { 1.85, 0.2, 0 }, LeftElbow = { 0.35, 0, 0 },
	Neck = { 0.06, 0.12, 0 },
}

P.EMOTES.SLOW_CLAP = {
	label = "THE SLOW CLAP", pass = "PASS_DESK_MOVES",
	steps = { { "CLAP_OPEN", 0.8 }, { "CLAP_SHUT", 0.22, beat = true } },
	sound = "CLAP_ID",   -- owner to supply; 0 plays nothing
}
P.EMOTES.PHONE_SELL = {
	label = "SELL", pass = "PASS_DESK_MOVES",
	steps = { { "PHONE_EAR", 0.9 }, { "PHONE_SELL", 0.55, beat = true }, { "PHONE_EAR", 0.7 } },
}
P.EMOTES.DESK_LEAN = {
	label = "THE DESK LEAN", pass = "PASS_DESK_MOVES",
	steps = { { "LEAN_A", 1.3 }, { "LEAN_B", 1.3 } },
}
P.EMOTES.FINGER_GUNS = {
	label = "FINGER GUNS", pass = "PASS_DESK_MOVES",
	steps = { { "GUNS_AIM", 0.4 }, { "GUNS_KICK", 0.16, beat = true }, { "GUNS_AIM", 0.3 }, { "GUNS_KICK", 0.16, beat = true }, { "GUNS_AIM", 0.6 } },
}
-- OCT6 OWNER (2026-10-06): a SMALL liquidation at the desk stays in the
-- chair — the trader slumps over the desk (head down, chest forward, arms
-- flopped onto it) and sags once more, instead of sliding out of the seat.
-- Not a pass emote (not in P.ALL, never on the pad). Signs follow HUM's
-- "eyes down" (Neck pitch < 0); the waist sign is unmeasured.
POSES.SLUMP_A = {
	Neck = { -0.5, 0, 0 },
	Waist = { -0.35, 0, 0 },
	RightShoulder = { 0.55, 0.15, 0 },
	LeftShoulder = { 0.55, 0.15, 0 },
	RightElbow = { 0.5, 0, 0 },
	LeftElbow = { 0.5, 0, 0 },
}
POSES.SLUMP_B = {
	Neck = { -0.62, 0.06, 0 },
	Waist = { -0.42, 0, 0 },
	RightShoulder = { 0.5, 0.15, 0 },
	LeftShoulder = { 0.5, 0.15, 0 },
	RightElbow = { 0.4, 0, 0 },
	LeftElbow = { 0.4, 0, 0 },
}
P.EMOTES.LIQ_SLUMP = {
	label = "LIQUIDATED", internal = true,
	steps = { { "SLUMP_A", 0.35 }, { "SLUMP_B", 1.1 }, { "SLUMP_A", 0.9 }, { "SLUMP_B", 1.2 } },
}
P.DESK_MOVES = { "SLOW_CLAP", "PHONE_SELL", "DESK_LEAN", "FINGER_GUNS" }
-- every emote a pass can play, in pad order
P.ALL = { "CHEST_THUMP", "HUM", "DESK_DRUM", "THE_BELL", "SLOW_CLAP", "PHONE_SELL", "DESK_LEAN", "FINGER_GUNS" }
function P.passOf(id: string): string
	local def = P.EMOTES[id]
	return if def and typeof(def.pass) == "string" then def.pass else "PASS_CHANT"
end

local function slerpPose(a: CFrame, b: CFrame, t: number): CFrame
	return a:Lerp(b, t)
end

--[[
	Run emote `id` on `model` for `seconds`.
	    opts.write   false = keep the clock (beats, sounds) without touching
	                 a joint: the server's copy for a player's body, which
	                 that player's client drives
	    opts.onBeat  called with the beat count on every beat step
	Returns { alive, beats, steps, id, stop() }.
]]
function P.drive(model: Model, id: string, seconds: number, opts: any?): any
	local def = P.EMOTES[id]
	if not def then return nil end
	opts = opts or {}
	local write = opts.write ~= false
	local joints = if write then P.joints(model) else {}
	-- every joint any step of this emote uses is held for the whole emote
	local used = {}
	for _, st in ipairs(def.steps) do
		for name in pairs(POSES[st[1]] or {}) do used[name] = true end
	end
	local cur, from, to = {}, {}, {}
	for name in pairs(used) do
		cur[name], from[name], to[name] = CFrame.identity, CFrame.identity, CFrame.identity
	end
	local h = { alive = true, beats = 0, steps = 0, id = id, model = model }
	local segStart, segLen = os.clock(), 0.01
	local conn
	if write then
		conn = RunService.PreSimulation:Connect(function()
			if not h.alive then return end
			local a = math.clamp((os.clock() - segStart) / segLen, 0, 1)
			a = a * a * (3 - 2 * a)
			for name in pairs(used) do
				local j = joints[name]
				if j and j.inst.Parent then
					cur[name] = slerpPose(from[name], to[name], a)
					j.inst.Transform = cur[name]
				end
			end
		end)
	end
	function h.stop()
		if not h.alive then return end
		h.alive = false
		if conn then conn:Disconnect() end
		if opts.onStop then pcall(opts.onStop) end
	end
	task.spawn(function()
		local t0 = os.clock()
		local k = 0
		while h.alive and model.Parent and os.clock() - t0 < seconds do
			k = k % #def.steps + 1
			local st = def.steps[k]
			local pose = POSES[st[1]] or {}
			for name in pairs(used) do
				from[name] = cur[name]
				local r = pose[name]
				local j = joints[name]
				to[name] = if r then P.rot(name, j ~= nil and j.r6, r) else CFrame.identity
			end
			segStart, segLen = os.clock(), math.max(st[2] * 0.85, 0.01)
			task.wait(st[2])
			h.steps += 1
			if not h.alive then break end
			if st.beat then
				h.beats += 1
				if opts.onBeat then pcall(opts.onBeat, h.beats) end
			end
		end
		h.stop()
	end)
	return h
end

return P
