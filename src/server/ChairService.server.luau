--!strict
--[[
	ChairService — makes every CHR_Chair a real swivel chair you can sit in,
	spin in, and scoot around the office on.

	Design notes:
	* Chairs stay ANCHORED while empty. Four unanchored chairs in a shared
	  office would drift, get shoved through desks, and end up on their backs.
	  They only become physics objects while someone is actually in one.
	* All the mesh detail (castors, arms, spine) has CanCollide off. A single
	  invisible puck at the base does the colliding, so the chair rolls smoothly
	  instead of catching every castor on a desk leg.
	* An AlignOrientation keeps the chair's up-axis on world up while leaving
	  yaw completely free — that is what gives you a swivel rather than a
	  tipping stool.

	── THE CHAIR USED TO FALL FLAT THE MOMENT YOU SAT IN IT ────────────
	Worth writing down, because the cause was invisible in the source.

	The upright constraint was configured as PrimaryAxisOnly with
	`align.PrimaryAxis = Vector3.yAxis`, which reads like "keep my Y axis up".
	It does not mean that. **`PrimaryAxisOnly` always aligns the ATTACHMENT'S X
	AXIS**, and `PrimaryAxis` is a helper that rewrites the constraint's own
	`CFrame` so the given vector becomes the target axis. Setting it to yAxis
	silently turned `align.CFrame` into a 90-degree rotation about Z — measured
	live as `0,-1,0, 1,0,-0, 0,0,1` on a constraint nothing had ever assigned a
	CFrame to.

	So the constraint was holding the seat's RIGHT vector to world up. It was
	not failing to keep the chair upright; it was actively pinning it on its
	side. Measured: tilt it 40 degrees and it drove to upY = 0.000 and held
	there with zero angular velocity — a chair lying down on purpose.

	The fix is to point the attachment's X axis along the chair's up, and the
	target's X axis at world up, and to say so in both places rather than going
	through `PrimaryAxis`. Same tilt test after: upY = 1.000 within half a
	second, and stable. Both CFrames are spelled out below; do not reintroduce
	`PrimaryAxis` here, it is what made this unreadable.

	── AND IT COULD NEVER BE DRIVEN ────────────────────────────────────
	A VehicleSeat's `MaxSpeed`, `Torque` and `TurnSpeed` only do anything to
	WHEELS — HingeConstraint motors that the seat drives. This chair has no
	wheels, so all three were inert and there was no other movement code in the
	file at all. WASD was never going to do anything.

	Two Roblox properties in this file fail SILENTLY — `AlignOrientation`'s
	`PrimaryAxis` above and `LinearVelocity`'s `LineDirection` below. Neither
	errors and neither warns; one rewrites a CFrame you never touched, and the
	other can read back the value you assigned while the solver uses a
	different one. Both are commented at length where they are set. If a chair
	ever starts behaving as though a vector is 90 degrees out, start there.

	What a VehicleSeat still gives you for free is `Throttle` and `Steer`,
	set by the occupant's client from WASD and replicated. So the drive is a
	LinearVelocity plus an AngularVelocity whose values are written from those
	two numbers. Constraints rather than direct AssemblyLinearVelocity writes,
	deliberately: sitting hands network ownership of the assembly to that
	player's client, which would simply overwrite anything the server poked
	into a velocity, whereas constraint PROPERTIES replicate down and are
	honoured by whoever is simulating. The cost is roughly one round trip of
	input lag, which for scooting an office chair is not something you can feel.
]]

local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

-- studs/second at full throttle. Walking is 16, so a shoved chair just about
-- outruns you, which is the joke.
local MAX_SPEED = 18
-- radians/second of swivel at full steer. ~170 deg/s: fast enough to spin on
-- the spot for effect, slow enough to aim at a doorway.
local TURN_RATE = 3.0
--[[
	How fast the yaw rate chases the steer input, in 1/seconds. The first build
	slammed AngularVelocity straight to the target the frame you touched A or D
	and straight back to zero the frame you let go, which is what "turning is a
	bit funky" was: a chair that snaps to full spin and stops dead has no
	weight to it. Chasing the target over about a fifth of a second gives it
	some.
]]
local TURN_ACCEL = 9
-- Ceiling on a mouse-driven spin, in rad/s. ~460 deg/s: funny, but the seated
-- camera is still usable. ChairRide clamps on its side too; this is the
-- backstop in case anything else ever shoves a chair.
local MAX_SPIN = 8
-- Below this the steer counts as released and the chair coasts.
local STEER_DEADZONE = 0.05
--[[
	How fast a free spin bleeds off, in 1/seconds. 0.8 spins a hard shove down
	over roughly three seconds.

	This exists because the obvious version — switch the swivel constraint OFF
	on release and let friction do it — does not work on this chair. Measured:
	a 3-stud collider disc lying flat has a big enough contact patch that
	rotational friction killed a 1.46 rad/s spin in 0.25s, and killed an
	injected 5 rad/s shove before the next sample. A swivel chair that stops
	that fast is not a swivel chair, and drag-to-spin would have done nothing
	at all.

	So the constraint stays ON and is fed a decaying target instead. The
	constraint out-torques friction, so the spin-down is ours to shape rather
	than the floor's.
]]
local COAST_DECAY = 1.1
-- Enough to get ~25 mass (chair plus a seated humanoid) up to speed in about a
-- second, with margin for carpet friction.
local DRIVE_FORCE = 4000
-- Deliberately far below the upright constraint's MaxTorque. The two overlap:
-- steering asks for zero pitch and roll rate in world space while the upright
-- constraint is trying to right the chair. Keeping this the weaker of the two
-- means righting always wins an argument.
--[[
	1e5, not 1e4. At 1e4 the constraint could not out-torque the collider's
	friction: a full-steer turn took 0.36s to reach even half its target rate,
	which read as mush. Still an order of magnitude below the upright
	constraint, so righting the chair always wins the argument.
]]
local TURN_TORQUE = 1e5
local UPRIGHT_TORQUE = 1e6
local PUCK_RADIUS = 1.5
-- Seconds between standing up and the chair being frozen. Long enough for the
-- character to detach cleanly, short enough that a shove cannot carry it
-- anywhere. It was 0.8 with every constraint released, which is how it flew.
local SETTLE_DELAY = 0.35

--[[
	Where a chair is allowed to come to rest.

	Belt and braces for the dismount above. A chair that somehow ends up off
	the floor gets frozen there, and anything that falls below
	Workspace.FallenPartsDestroyHeight is DELETED — one was lost that way
	during testing. Clamping the resting spot into the floor rectangle means
	the worst case is a chair in a slightly odd place rather than a chair that
	no longer exists.

	Read off the floor part rather than typed in, so it survives the map being
	resized. No clamp at all if the floor is missing, which is the right answer
	for anywhere outside the office (the jail).
]]
local INSET = 3.5
local floorMinX, floorMaxX, floorMinZ, floorMaxZ

local function findFloor()
	local map = Workspace:FindFirstChild("BrokeStreet_Map")
	local shell = map and map:FindFirstChild("Shell")
	local floor = shell and shell:FindFirstChild("Floor")
	if floor and floor:IsA("BasePart") then
		local p, sz = floor.Position, floor.Size
		floorMinX, floorMaxX = p.X - sz.X / 2 + INSET, p.X + sz.X / 2 - INSET
		floorMinZ, floorMaxZ = p.Z - sz.Z / 2 + INSET, p.Z + sz.Z / 2 - INSET
	end
end

local function clampToFloor(x: number, z: number, y: number): Vector3
	if not floorMinX then return Vector3.new(x, y, z) end
	return Vector3.new(math.clamp(x, floorMinX, floorMaxX), y, math.clamp(z, floorMinZ, floorMaxZ))
end

local function partsOf(model: Model): { BasePart }
	local out = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then table.insert(out, d) end
	end
	return out
end

local function boundsOf(model: Model): (Vector3, Vector3)
	local lo = Vector3.new(1e9, 1e9, 1e9)
	local hi = Vector3.new(-1e9, -1e9, -1e9)
	for _, p in ipairs(partsOf(model)) do
		local c, s = p.CFrame, p.Size
		for _, a in ipairs({ -0.5, 0.5 }) do
			for _, b in ipairs({ -0.5, 0.5 }) do
				for _, e in ipairs({ -0.5, 0.5 }) do
					local w = (c * CFrame.new(s.X * a, s.Y * b, s.Z * e)).Position
					lo = lo:Min(w); hi = hi:Max(w)
				end
			end
		end
	end
	return lo, hi
end

--[[
	Which way the chair faces, taken from the geometry rather than from a
	mesh's rotation.

	The seat used to be built as `CFrame.new(position)` with no rotation at
	all, so it always faced world -Z however the chair was turned. Measured on
	the live floor: two of the four chairs had a seat 180 degrees out from
	their own backrest, meaning you sat in them facing backwards.

	Reading a yaw off CHR_Seat's own CFrame would work only if the mesh had no
	baked rotation, and these meshes do — that is the same trap the SurfaceGui
	face search exists for. The backrest is behind you in every chair ever
	made, so forward is simply the direction from the backrest to the seat,
	flattened. Geometry cannot have a baked rotation.
]]
local function facingOf(chair: Model, seatMesh: BasePart): Vector3
	local back = chair:FindFirstChild("CHR_Back") :: BasePart?
		or chair:FindFirstChild("CHR_BackShell") :: BasePart?
	if not back then
		return Vector3.new(0, 0, -1)
	end
	local v = seatMesh.Position - back.Position
	local flat = Vector3.new(v.X, 0, v.Z)
	if flat.Magnitude < 1e-3 then
		return Vector3.new(0, 0, -1)
	end
	return flat.Unit
end

type Rig = {
	chair: Model,
	seat: VehicleSeat,
	lin: LinearVelocity,
	ang: AngularVelocity,
	yaw: number,   -- the ramped yaw rate, chasing the steer input
}

local driving: { [VehicleSeat]: Rig } = {}

local function setup(chair: Model)
	if chair:GetAttribute("SwivelReady") then return end

	local seatMesh = chair:FindFirstChild("CHR_Seat") :: BasePart?
	if not seatMesh then return end

	local lo, hi = boundsOf(chair)
	local centre = Vector3.new((lo.X + hi.X) / 2, lo.Y, (lo.Z + hi.Z) / 2)

	-- the only thing that collides
	local puck = Instance.new("Part")
	puck.Name = "CHR_Collider"
	puck.Shape = Enum.PartType.Cylinder
	puck.Size = Vector3.new(0.8, PUCK_RADIUS * 2, PUCK_RADIUS * 2)
	puck.CFrame = CFrame.new(centre + Vector3.new(0, 0.45, 0)) * CFrame.Angles(0, 0, math.rad(90))
	puck.Transparency = 1
	puck.CanCollide = true
	puck.CustomPhysicalProperties = PhysicalProperties.new(1.4, 0.35, 0, 1, 1)
	puck.Parent = chair

	-- the seat you actually sit on, floating just above the cushion and facing
	-- the same way the chair does
	local facing = facingOf(chair, seatMesh)
	local seatPos = seatMesh.Position + Vector3.new(0, seatMesh.Size.Y / 2 + 0.1, 0)
	-- FLAKES (2026-10-22): the seat's resting height, for the settle below
	local seatHomeY = seatPos.Y
	local seat = Instance.new("VehicleSeat")
	seat.Name = "CHR_VehicleSeat"
	seat.Size = Vector3.new(2.2, 0.4, 2.2)
	seat.CFrame = CFrame.lookAt(seatPos, seatPos + facing)
	seat.Transparency = 1
	seat.CanCollide = false
	-- These three drive wheels, and this chair has none. Left at their
	-- defaults so nobody reads them as the movement model; the constraints
	-- below are the movement model.
	seat.HeadsUpDisplay = false
	seat.Parent = chair

	-- weld the whole chair into one rigid assembly driven by the seat
	for _, p in ipairs(partsOf(chair)) do
		if p ~= seat then
			p.CanCollide = (p == puck)
			if p ~= puck then
				p.Massless = true
			end
			local w = Instance.new("WeldConstraint")
			w.Part0 = seat
			w.Part1 = p
			w.Parent = seat
		end
		p.Anchored = true
	end

	--[[
		UPRIGHT. PrimaryAxisOnly aligns the attachment's X AXIS and nothing
		else, so both frames are rotated 90 degrees about Z to put their X
		axis on "up" — the attachment's on the chair's up, the constraint's
		target on world up. Aligning one to the other holds the chair level
		and leaves yaw completely free, which is the swivel.

		Read the header before touching this. Expressing it as
		`PrimaryAxis = Vector3.yAxis` looks equivalent and is not; it was why
		the chair lay down.
	]]
	local uprightAtt = Instance.new("Attachment")
	uprightAtt.Name = "CHR_UprightAtt"
	uprightAtt.CFrame = CFrame.Angles(0, 0, math.rad(90))
	uprightAtt.Parent = seat

	local align = Instance.new("AlignOrientation")
	align.Name = "CHR_Upright"
	align.Attachment0 = uprightAtt
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.PrimaryAxisOnly = true
	align.CFrame = CFrame.Angles(0, 0, math.rad(90))
	align.Responsiveness = 35
	align.MaxTorque = UPRIGHT_TORQUE
	align.Enabled = false
	align.Parent = seat

	-- DRIVE. Its own attachment, left at identity, so -Z is the seat's forward
	-- and +Y is up; the upright attachment is rotated and no use for this.
	local driveAtt = Instance.new("Attachment")
	driveAtt.Name = "CHR_DriveAtt"
	driveAtt.Parent = seat

	--[[
		Line mode, not Vector mode. Line constrains velocity along ONE axis and
		leaves the other two alone, so the chair is driven forward and back
		while gravity and sideways slide stay ordinary physics. Vector mode
		would pin all three and the chair would hover.

		A side effect worth keeping: at zero throttle the constraint holds zero
		forward velocity, so the chair brakes instead of coasting into a wall.
	]]
	--[[
		LINEDIRECTION IS STEERED IN WORLD SPACE, AND `RelativeTo` IS NEVER
		ASSIGNED. Both of those are deliberate, and the reason is nasty.

		The obvious build is `RelativeTo = Attachment0` with a fixed
		`LineDirection` of (0, 0, -1), so "forward" is the seat's own forward
		and the engine does the rotating. That does not work on this engine
		version, in two escalating ways:

		  1. Assign `LineDirection` AFTER `RelativeTo` and it silently does
		     nothing — no error, no warning, the property keeps its (1, 0, 0)
		     default.
		  2. Assign it BEFORE `RelativeTo` and the property reads back as
		     (0, 0, -1) correctly... and the solver still drives along
		     (1, 0, 0). Measured on a seated chair on clear floor with zero
		     spin: velocity came out exactly along the seat's +X RightVector
		     while `lin.LineDirection` reported (0, 0, -1). The property lies.

		That is what "the chair drives sideways at exactly the right speed"
		was. Both orderings were tried and measured; neither is usable.

		So `RelativeTo` is left at its default of World — never assigned, so
		neither quirk can be triggered — and the Heartbeat loop writes the
		seat's current world forward into `LineDirection` every frame. One
		extra property write per occupied chair per frame, only while someone
		is actually sitting. Measured after: dot(velocity, seat forward) =
		+1.000 forward, -1.000 in reverse, 18.00 and 9.00 studs/s at full and
		half throttle.

		Line mode, not Vector mode: Line constrains velocity along ONE axis and
		leaves the other two alone, so the chair drives while gravity and
		sideways slide stay ordinary physics. Vector mode pins all three and
		the chair hovers. A useful side effect is that zero throttle holds zero
		forward velocity, so it brakes instead of coasting into a wall.
	]]
	local lin = Instance.new("LinearVelocity")
	lin.Name = "CHR_Drive"
	lin.Attachment0 = driveAtt
	lin.VelocityConstraintMode = Enum.VelocityConstraintMode.Line
	lin.LineDirection = seat.CFrame.LookVector
	lin.LineVelocity = 0
	lin.MaxForce = DRIVE_FORCE
	lin.Enabled = false
	lin.Parent = seat

	local ang = Instance.new("AngularVelocity")
	ang.Name = "CHR_Swivel"
	ang.Attachment0 = driveAtt
	ang.RelativeTo = Enum.ActuatorRelativeTo.World
	ang.AngularVelocity = Vector3.zero
	ang.MaxTorque = TURN_TORQUE
	ang.Enabled = false
	ang.Parent = seat

	local function setAnchored(state: boolean)
		for _, p in ipairs(partsOf(chair)) do
			p.Anchored = state
		end
	end

	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		if seat.Occupant then
			setAnchored(false)
			align.Enabled = true
			lin.Enabled = true
			ang.Enabled = true
			driving[seat] = { chair = chair, seat = seat, lin = lin, ang = ang, yaw = 0 }
		else
			driving[seat] = nil
			--[[
				GETTING OUT USED TO LAUNCH THE CHAIR.

				The old exit switched the brake, the swivel and the upright
				constraint all OFF and then waited 0.8 seconds before
				anchoring. Standing off a VehicleSeat gives the character a hop
				and the reaction shoves the chair, and with every constraint
				released it had 0.8s of free physics to act on: up to 18
				studs/s of leftover drive with nothing braking it, free to
				tip because the upright constraint was gone, and then frozen
				wherever it finished. Far enough and it ends up buried in a
				desk or off the floor entirely, which is the "it disappears".

				So the constraints stay ON through the dismount. They are what
				stops it: the drive constraint holding zero forward velocity IS
				the brake, the swivel holding zero pins the spin, and the
				upright keeps it on its castors while the character detaches.
			]]
			lin.LineVelocity = 0
			ang.AngularVelocity = Vector3.zero
			lin.Enabled = true
			ang.Enabled = true
			align.Enabled = true
			task.delay(SETTLE_DELAY, function()
				if seat.Occupant then return end
				-- kill anything left over before it is frozen, so the chair
				-- cannot inherit a shove from the frame it was anchored on
				seat.AssemblyLinearVelocity = Vector3.zero
				seat.AssemblyAngularVelocity = Vector3.zero
				align.Enabled = false
				lin.Enabled = false
				ang.Enabled = false
				setAnchored(true)
				--[[
					Settle the chair WHERE IT IS. The pivot's own X and Z, not
					the seat's.

					This used to read `seat.Position` and hand it to PivotTo,
					which sets the MODEL PIVOT — so every dismount teleported
					the chair by however far its pivot sits from its seat.
					Measured on the live floor: three chairs were 0.15 studs
					out and would creep a little further every time anyone got
					up, and one was 11.99 studs out and jumped across the room
					on each dismount. That was the "getting off sends it
					flying": the physics was already fully braked (0.03 studs
					of travel in the 0.4s before settling) and then this line
					threw it twelve studs sideways.

					All that is wanted here is to drop it back to floor height
					and take out any residual pitch and roll. Position and
					facing are kept exactly as the player left them.
				]]
				-- FLAKES (2026-10-22): read off the SEAT, not chair:GetPivot(). These
				-- models have no PrimaryPart, so their pivot is the WorldPivot, which
				-- physics never moves: after any ride it was the chair's spawn spot
				-- (TraderStation_4: pivot at its desk, seat 30 studs away, measured),
				-- so this settle levelled and clamped nothing. The seat is welded
				-- to every part, so moving it by its own error moves the chair.
				local s = seat.CFrame
				local _, yaw = s:ToOrientation()
				local target = CFrame.new(clampToFloor(s.Position.X, s.Position.Z, seatHomeY))
					* CFrame.Angles(0, yaw, 0)
				chair:PivotTo((target * s:Inverse()) * chair:GetPivot())
			end)
		end
	end)

	chair:SetAttribute("SwivelReady", true)
end

--[[
	One loop for every occupied chair rather than a connection per chair, so an
	empty office costs a single table iteration over nothing.

	ThrottleFloat and SteerFloat, not Throttle and Steer: same numbers on a
	keyboard (-1, 0, 1) but analog on a gamepad, so a thumbstick gives a gentle
	nudge instead of full tilt. Free, since both properties are always set.

	SteerFloat is +1 for D. Roblox yaws counter-clockwise about +Y, so turning
	RIGHT is a negative yaw rate — hence the sign.
]]
RunService.Heartbeat:Connect(function(dt)
	for seat, rig in pairs(driving) do
		if not seat.Parent or not seat.Occupant then
			driving[seat] = nil
		else
			-- world-space, every frame: see the LinearVelocity block in setup
			rig.lin.LineDirection = seat.CFrame.LookVector
			rig.lin.LineVelocity = seat.ThrottleFloat * MAX_SPEED

			--[[
				Steering has weight, and letting go coasts.

				`SteerFloat` is +1 for D. Roblox yaws counter-clockwise about
				+Y, so a RIGHT turn is a negative yaw rate — hence the sign.

				When the steer is released the constraint is DISABLED rather
				than asked to hold zero. Holding zero is a brake, and a swivel
				chair that stops the instant you stop pushing is the thing that
				felt wrong. Disabled, it spins down on its own friction, and
				the assembly is left free for a mouse drag to shove it.
			]]
			if math.abs(seat.SteerFloat) > STEER_DEADZONE then
				local target = -seat.SteerFloat * TURN_RATE
				rig.yaw += (target - rig.yaw) * math.min(1, dt * TURN_ACCEL)
			else
				-- coast: the commanded rate bleeds off and the constraint
				-- shapes the spin-down. Mouse shoves arrive on ChairSpin and
				-- are added straight into rig.yaw; see below.
				rig.yaw -= rig.yaw * math.min(1, dt * COAST_DECAY)
				if math.abs(rig.yaw) < 0.05 then rig.yaw = 0 end
			end
			rig.ang.Enabled = true
			rig.ang.AngularVelocity = Vector3.new(0, rig.yaw, 0)
		end
	end
end)

--[[
	The mouse shove, as an explicit message rather than something inferred.

	The first attempt had client/ChairRide write the assembly's angular
	velocity directly (it owns the assembly while seated) and had this loop
	notice any spin faster than what it was commanding. That does not work:
	while the coast is decaying, the physical rate always lags ABOVE the
	commanded rate, so the "notice a faster spin" rule re-adopted the old value
	every frame and the decay stalled — measured at 0.06/s against the 0.8/s it
	was asked for. Small drags fared worse: the constraint corrected each
	increment away before the next one arrived.

	A remote says what the client means instead of making the server guess. The
	shove is clamped here and not trusted from the wire, and it is only
	accepted from the player actually sitting in that chair.
]]
-- S1 (2026-10-05): rate limited through the shared RemoteGuard; a non-finite
-- delta is dropped (math.clamp of NaN is NaN, and NaN yaw spins forever).
local okGuard, RemoteGuard = pcall(function()
	return require(script.Parent:WaitForChild("Services"):WaitForChild("RemoteGuard", 5) :: ModuleScript) :: any
end)
local function onChairSpin(plr, delta)
	if okGuard and RemoteGuard and not RemoteGuard.allow(plr, "ChairSpin") then return end
	local d = tonumber(delta)
	if not d or d ~= d or d == math.huge or d == -math.huge then return end
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then return end
	-- Matched on seat.Occupant rather than Humanoid.SeatPart. Both work, but
	-- Occupant is the property this service already keys its rig table on, so
	-- there is one source of truth for who is in which chair.
	for s, rig in pairs(driving) do
		if s.Occupant == hum then
			rig.yaw = math.clamp(rig.yaw + math.clamp(d, -MAX_SPIN, MAX_SPIN), -MAX_SPIN, MAX_SPIN)
			return
		end
	end
end
if okGuard and RemoteGuard then RemoteGuard.expose("ChairSpin", onChairSpin) end -- S1: for RemoteFuzz
Remotes.get("ChairSpin").OnServerEvent:Connect(onChairSpin)

local function scan()
	for _, d in ipairs(Workspace:GetDescendants()) do
		if d:IsA("Model") and d.Name == "CHR_Chair" then
			setup(d)
		end
	end
end

findFloor()
scan()
Workspace.DescendantAdded:Connect(function(d)
	if d:IsA("Model") and d.Name == "CHR_Chair" then
		task.defer(setup, d)
	end
end)
