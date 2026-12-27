--!strict
--[[
	ShotFraming — "is everybody in the picture", as plain numbers (W3, the
	2026-10-03 playtest). Pure: no services, both sides require it (except
	clearOrbit at the end, which casts against the map: B7, 2026-10-04).

	The owner: the GROUP PHOTO and THE ASSEMBLE SHOT must keep everyone in
	frame however many people there are. Both used fixed offsets (the photo a
	lens 9 studs out, the orbit `radius + 7.5`), which fit four people and
	cropped eight. Now the shot is fitted to the group's BOUNDING BOX: every
	stand-in is a box (BODY) on its feet, and a camera "fits" when all eight
	corners of every box project inside the frustum with a margin.

	    ShotFraming.corners(feet, body?) -> { Vector3 }   8 per person
	    ShotFraming.inFrame(cf, fovV, aspect, pts, margin?) -> (boolean, number)
	        the number is how full the frame is: the largest |x|/(z tanH) or
	        |y|/(z tanV) over the points (<= margin fits; a point behind the
	        lens is math.huge)
	    ShotFraming.fitFov(cf, aspect, pts, minFov, maxFov, margin?) -> number
	        the narrowest vertical FOV (>= minFov) that fits, capped at maxFov
	    ShotFraming.photoCamera(feet, facing, fovV, aspect, lift?, minDist?) -> (CFrame, number)
	        a lens on the side the group faces, backed off until everyone fits;
	        returns the CFrame and its distance from the group's centre
	    ShotFraming.orbitRadius(centre, feet, fovV, aspect, camHeight, lookHeight) -> number
	        the smallest orbit radius round `centre` from which everyone fits
	        at every angle of the orbit (checked every 15 degrees)

	The camera moves themselves are bound to the render step on the client;
	the suites (Dev/Tests/Spectacle) check this maths with 1, 4 and 8 people.
]]

local ShotFraming = {}

-- 1393 x 841, the owner's window
ShotFraming.REF_ASPECT = 1393 / 841
-- a conservative aspect for anything the SERVER places (4:3 is narrower than
-- every landscape screen Roblox runs on, so a client never needs to back off)
ShotFraming.SAFE_ASPECT = 4 / 3
-- one person, standing: width, height, depth (a big avatar's hat included)
ShotFraming.BODY = Vector3.new(2.4, 6.0, 1.4)
ShotFraming.MARGIN = 0.92

function ShotFraming.corners(feet: { Vector3 }, body: Vector3?): { Vector3 }
	local b = body or ShotFraming.BODY
	local hx, hz = b.X / 2, b.Z / 2
	local out = {}
	for _, f in ipairs(feet) do
		for _, y in ipairs({ 0, b.Y }) do
			for _, x in ipairs({ -hx, hx }) do
				for _, z in ipairs({ -hz, hz }) do
					table.insert(out, f + Vector3.new(x, y, z))
				end
			end
		end
	end
	return out
end

function ShotFraming.inFrame(cf: CFrame, fovV: number, aspect: number, pts: { Vector3 }, margin: number?): (boolean, number)
	local m = margin or ShotFraming.MARGIN
	local tanV = math.tan(math.rad(fovV) / 2)
	local tanH = tanV * aspect
	local worst = 0
	for _, p in ipairs(pts) do
		local l = cf:PointToObjectSpace(p)
		local z = -l.Z
		if z < 0.3 then return false, math.huge end
		worst = math.max(worst, math.abs(l.X) / (z * tanH), math.abs(l.Y) / (z * tanV))
	end
	return worst <= m, worst
end

function ShotFraming.fitFov(cf: CFrame, aspect: number, pts: { Vector3 }, minFov: number, maxFov: number, margin: number?): number
	local fov = minFov
	while fov < maxFov do
		if (ShotFraming.inFrame(cf, fov, aspect, pts, margin)) then return fov end
		fov += 1
	end
	return maxFov
end

local function bounds(pts: { Vector3 }): (Vector3, Vector3)
	local lo = Vector3.new(math.huge, math.huge, math.huge)
	local hi = -lo
	for _, p in ipairs(pts) do
		lo = lo:Min(p)
		hi = hi:Max(p)
	end
	return lo, hi
end

-- `facing`: the way the group faces (toward the lens). `lift`: how far above
-- the box's middle the lens sits (a photographer holds it at eye height).
function ShotFraming.photoCamera(feet: { Vector3 }, facing: Vector3, fovV: number, aspect: number, lift: number?,
	minDist: number?): (CFrame, number)
	local pts = ShotFraming.corners(feet)
	local lo, hi = bounds(pts)
	local mid = (lo + hi) / 2
	local dir = Vector3.new(facing.X, 0, facing.Z)
	dir = if dir.Magnitude > 1e-3 then dir.Unit else Vector3.new(0, 0, -1)
	local up = lift or 0.3
	local d = minDist or 3
	local cf = CFrame.lookAt(mid + dir * d + Vector3.new(0, up, 0), mid)
	while d < 80 do
		cf = CFrame.lookAt(mid + dir * d + Vector3.new(0, up, 0), mid)
		if (ShotFraming.inFrame(cf, fovV, aspect, pts)) then break end
		d += 0.25
	end
	return cf, d
end

function ShotFraming.orbitRadius(centre: Vector3, feet: { Vector3 }, fovV: number, aspect: number,
	camHeight: number, lookHeight: number): number
	local pts = ShotFraming.corners(feet)
	local far = 0
	for _, f in ipairs(feet) do
		far = math.max(far, Vector3.new(f.X - centre.X, 0, f.Z - centre.Z).Magnitude)
	end
	local look = centre + Vector3.new(0, lookHeight, 0)
	local r = far + 3
	while r < 90 do
		local ok = true
		for k = 0, 23 do
			local a = k / 24 * math.pi * 2
			local pos = centre + Vector3.new(math.cos(a) * r, camHeight, math.sin(a) * r)
			if not (ShotFraming.inFrame(CFrame.lookAt(pos, look), fovV, aspect, pts)) then
				ok = false
				break
			end
		end
		if ok then return r end
		r += 0.25
	end
	return r
end

--[[
	B7 (2026-10-04, L2): the ASSEMBLE orbit is up to ~15 studs out and a
	Scriptable camera is not pulled in by CameraBounds, so near a wall it
	went through the wall (or a desk). The one function here that touches
	the world: a sphere (the lens's near plane, `pad`) is cast from `look`
	(the group's centre, at chest height) towards the camera; if it hits the
	map, the camera comes in to just inside the hit (never behind it;
	`minDist` is kept for callers but no longer moves the lens: 2026-10-12).
	Returns (position, pulled-in?).

	    ShotFraming.orbitParams(map?) -> RaycastParams   the map shell and
	        furniture only (BrokeStreet_Map): never a person or a prop
	    ShotFraming.clearOrbit(look, pos, params, pad?, minDist?) -> (Vector3, boolean)
]]
function ShotFraming.orbitParams(map: Instance?): RaycastParams
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Include
	local m = map or workspace:FindFirstChild("BrokeStreet_Map")
	p.FilterDescendantsInstances = if m then { m } else {}
	p.IgnoreWater = true
	p.RespectCanCollide = true   -- walls, glass, desks; not trigger zones or decals' hosts
	return p
end

function ShotFraming.clearOrbit(look: Vector3, pos: Vector3, params: RaycastParams, pad: number?, minDist: number?): (Vector3, boolean)
	local r = pad or 0.45
	local d = pos - look
	local len = d.Magnitude
	if len < 1e-3 then return pos, false end
	local hit = workspace:Spherecast(look, r, d.Unit * (len + r), params)
	if not hit then return pos, false end
	-- just inside the hit; never behind it (never put the lens inside a wall
	-- to keep a distance)
	-- WALLS (2026-10-12, FAULT HUNT row :171): the old floor was
	-- `max(keep, min(minDist, keep), 0.3)`. The minDist term can never beat
	-- `keep` (a no-op), and the bare 0.3 pushed the lens THROUGH a wall closer
	-- than 0.4 studs. The hit wins now; `minDist` stays in the signature (the
	-- suites pass it) but a pulled-in lens is never held further out than the
	-- hit allows, so it has nothing left to do.
	local _ = minDist
	local keep = math.clamp(hit.Distance - 0.1, 0, len)
	return look + d.Unit * keep, keep < len - 1e-3
end

--[[
	OCT6 F2 (the owner: THE ASSEMBLE SHOT "puts the camera inside the bull,
	I can't see anything"). clearOrbit casts from the group's centre — which
	for the assemble is INSIDE the bull statue. A cast that starts inside a
	part never reports it, so it slid out through the bull and hit the next
	piece of it (horn, plinth, tail): the lens was pulled in to just inside
	that hit, i.e. into the bull. Now the cast starts at `startR` out from the
	centre (the ring the people stand on, outside the statue), so the bull is
	never between the start and the lens, and the lens is never nearer the
	centre than startR unless the map itself is closer.

	    ShotFraming.clearOrbitFrom(look, pos, params, startR, pad?)
	        -> (position, distance from look, pulled-in?)
	    ShotFraming.clearanceAround(centre, lookHeight, camHeight, radius, startR, steps, params, pad?)
	        -> { number }   how far out the lens can go at each of `steps`
	        angles (1 = angle 0, counter-clockwise like the orbit), for
	        StagingRules.bestSweepStart (the open side)
]]
function ShotFraming.clearOrbitFrom(look: Vector3, pos: Vector3, params: RaycastParams, startR: number,
	pad: number?): (Vector3, number, boolean)
	local r = pad or 0.45
	local d = pos - look
	local flatD = Vector3.new(d.X, 0, d.Z)
	local len = d.Magnitude
	if len < 1e-3 or flatD.Magnitude < 1e-3 then return pos, len, false end
	local dir = d.Unit
	-- the start: `startR` out along the same line (measured flat, like the ring)
	local s = math.clamp(startR * len / flatD.Magnitude, 0, len)
	local origin = look + dir * s
	local rest = len - s
	if rest < 1e-3 then return pos, len, false end
	local hit = workspace:Spherecast(origin, r, dir * (rest + r), params)
	if not hit then return pos, len, false end
	-- just inside the hit, never behind it (a lens is never put in a wall to
	-- keep a distance; the caller raises it instead: StagingRules.orbitLift)
	-- WALLS (2026-10-12, FAULT HUNT row :210): no 0.3 floor here either; it
	-- could put the lens past a hit when `s` is under 0.3 (live, s >= ringR
	-- >= 1, so it never fired; the hit wins all the same)
	local keep = math.clamp(s + math.max(hit.Distance - 0.1, 0), 0, len)
	return look + dir * keep, keep, keep < len - 1e-3
end

function ShotFraming.clearanceAround(centre: Vector3, lookHeight: number, camHeight: number, radius: number,
	startR: number, steps: number, params: RaycastParams, pad: number?): { number }
	local out = {}
	local look = centre + Vector3.new(0, lookHeight, 0)
	for k = 0, steps - 1 do
		local a = k / steps * math.pi * 2
		local pos = centre + Vector3.new(math.cos(a) * radius, camHeight, math.sin(a) * radius)
		local _, dist = ShotFraming.clearOrbitFrom(look, pos, params, startR, pad)
		table.insert(out, dist)
	end
	return out
end

return ShotFraming
