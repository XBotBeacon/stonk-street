--!strict
--[[
	BulletTime — the plan for BULLET TIME (OCT3 lane A), as plain numbers.

	On a liquidation the camera of the liquidated player does a slow orbit
	round their body while their red loss numbers fly past like bullets.
	They do not dodge. Then RAGDOLL takes over (Services/Bodies).

	The camera itself is a client effect bound to the render step
	(client/Bodies.client.luau), and nothing bound to the render step can be
	measured through the Studio MCP. So everything that CAN be decided ahead
	of time is decided here, in a pure module both sides require:

	    BulletTime.plan(opts) -> Plan
	        opts = { seconds, orbitDeg, radius, height, numbers, miss,
	                 texts = { string }, seed = number?, startYaw = number? }
	    BulletTime.cameraAt(plan, t, rootPos) -> CFrame   where the camera is at t
	    BulletTime.numberAt(plan, i, t)       -> Vector3? offset of number i at t
	                                             (nil before it starts / after it ends)
	    BulletTime.closest(plan, i)           -> number   the nearest that number
	                                             ever comes to the body (studs)
	    BulletTime.texts(net, pct, dayLosses) -> { string }

	The server suite (Dev/Tests/Bodies) checks: every number starts and ends
	inside the orbit, every one passes at least `miss` studs from the body
	(they fly PAST), the camera never comes closer than 0.75 * radius, and the
	whole thing ends at `seconds`.
]]

local BulletTime = {}

export type Num = {
	text: string,
	t0: number,          -- seconds after the start
	t1: number,
	from: Vector3,       -- offsets from the body's root
	to: Vector3,
	pass: number,        -- perpendicular distance from the root (the miss)
}

export type Plan = {
	seconds: number,
	orbit: number,       -- radians
	radius: number,
	height: number,
	startYaw: number,
	numbers: { Num },
}

local function money(n: number): string
	local s = tostring(math.floor(math.abs(n) + 0.5))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	out = out:gsub("^,", "")
	return "-$" .. out
end

-- The words that fly: the liquidation itself first, then the % it lost, then
-- whatever else today cost them. Never a positive number.
function BulletTime.texts(net: number?, pct: number?, dayLosses: { number }?): { string }
	local out = {}
	local n = tonumber(net) or 0
	if n < 0 then table.insert(out, money(n)) end
	local p = tonumber(pct)
	if p and p < 0 then
		table.insert(out, ("-%d%%"):format(math.floor(math.abs(p) * (if math.abs(p) <= 1.5 then 100 else 1) + 0.5)))
	end
	for _, v in ipairs(dayLosses or {}) do
		if typeof(v) == "number" and v < 0 then table.insert(out, money(v)) end
		if #out >= 12 then break end
	end
	if #out == 0 then table.insert(out, "LIQUIDATED") end
	return out
end

local function smooth(a: number): number
	a = math.clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

function BulletTime.plan(opts: any): Plan
	local seconds = math.max(tonumber(opts.seconds) or 3.4, 0.5)
	local radius = math.max(tonumber(opts.radius) or 8.5, 3)
	local miss = math.max(tonumber(opts.miss) or 1.6, 0.5)
	local count = math.clamp(math.floor(tonumber(opts.numbers) or 9), 1, 24)
	local texts = opts.texts or { "LIQUIDATED" }
	if #texts == 0 then texts = { "LIQUIDATED" } end
	local rng = Random.new(tonumber(opts.seed) or 1)
	local plan: Plan = {
		seconds = seconds,
		orbit = math.rad(tonumber(opts.orbitDeg) or 210),
		radius = radius,
		height = tonumber(opts.height) or 1.6,
		startYaw = tonumber(opts.startYaw) or rng:NextNumber(0, math.pi * 2),
		numbers = {},
	}
	-- Each number crosses the body on a straight line, passing `pass` studs
	-- from it. The line is 1.5 radii long, so it starts and ends inside the
	-- orbit (in shot), and takes ~40% of the effect to cross: slow, which is
	-- the point.
	local len = radius * 1.5
	local flight = seconds * 0.42
	for i = 1, count do
		local yaw = rng:NextNumber(0, math.pi * 2)
		local pitch = rng:NextNumber(-0.25, 0.25)
		local u = Vector3.new(math.cos(yaw) * math.cos(pitch), math.sin(pitch), math.sin(yaw) * math.cos(pitch)).Unit
		-- any vector not parallel to u, made perpendicular to it
		local side = u:Cross(Vector3.yAxis)
		if side.Magnitude < 0.1 then side = u:Cross(Vector3.xAxis) end
		side = side.Unit
		local spin = rng:NextNumber(0, math.pi * 2)
		local perp = (side * math.cos(spin) + u:Cross(side).Unit * math.sin(spin)).Unit
		local pass = miss + rng:NextNumber(0, 1.4)
		local centre = perp * pass
		local t0 = (seconds - flight) * ((i - 1) / math.max(count - 1, 1))
		table.insert(plan.numbers, {
			text = texts[((i - 1) % #texts) + 1],
			t0 = t0,
			t1 = t0 + flight,
			from = centre - u * (len / 2),
			to = centre + u * (len / 2),
			pass = pass,
		})
	end
	return plan
end

function BulletTime.cameraAt(plan: Plan, t: number, rootPos: Vector3): CFrame
	local a = smooth(t / plan.seconds)
	local yaw = plan.startYaw + plan.orbit * a
	-- a slow push in as it goes round: 100% -> 80% of the radius
	local r = plan.radius * (1 - 0.2 * a)
	local eye = rootPos + Vector3.new(math.cos(yaw) * r, plan.height, math.sin(yaw) * r)
	return CFrame.lookAt(eye, rootPos + Vector3.new(0, 0.6, 0))
end

function BulletTime.numberAt(plan: Plan, i: number, t: number): Vector3?
	local n = plan.numbers[i]
	if not n or t < n.t0 or t > n.t1 then return nil end
	local a = (t - n.t0) / (n.t1 - n.t0)
	return n.from:Lerp(n.to, a)
end

-- The nearest number i ever gets to the root, sampled along its flight.
function BulletTime.closest(plan: Plan, i: number): number
	local n = plan.numbers[i]
	if not n then return math.huge end
	local best = math.huge
	for k = 0, 200 do
		local p = n.from:Lerp(n.to, k / 200)
		best = math.min(best, p.Magnitude)
	end
	return best
end

return BulletTime
