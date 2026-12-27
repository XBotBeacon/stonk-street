--!nonstrict
--[[
	CityPlan (2026-10-21) — the street under the office windows, as data.

	The owner, live: "I like the buildings, they look really nice, but there's
	nothing below the buildings. Make the backdrop bigger and nicer."

	The skyline (Workspace.BrokeStreet_Map.Skyline, Layer1..3, saved in the
	place) is boxes whose bottoms all stand at y -76.5, with nothing under
	them: sky below the towers. This module plans what goes there, so the view
	reads as a Manhattan street seen from a high floor, and a client script
	(client/CityView.client.luau) builds it at boot. Pure: no instances, no
	services, so the tests (Dev/Tests/CityView.luau) check the same plan the
	client builds. docs/WORLD_2026-10-21.md has the drawings.

	THE LAYOUT (z, the office's window wall is at z -49, the room is z > -49)
	    -50 .. -60   our sidewalk (trees, street lights)
	    -60 .. -90   the avenue: 4 lanes, 2 east (north half), 2 west
	    -90 .. -100  the far sidewalk (trees, lights)
	   -100 .. -150  the middle block: a plaza with a fountain in front of the
	                 windows (x -62.5..62.5), mid-rise street walls either
	                 side with storefronts, roofs, water tanks, the billboard
	   -150 .. -158  sidewalk
	   -158 .. -173  the far street: 2 lanes
	   -173 ..       the towers' plaza (the existing skyline stands on it)
	  Cross streets at x ±70 and ±280 run from the avenue to the far street.
	  Out past the skyline: flank towers, a hazy fourth layer, and a ring of
	  haze-coloured towers round the whole view at ~1550 studs whose tops
	  are above the eye line, so the ground's edge is never seen.

	Everything is anchored, no collisions, no queries, no touches, no
	shadows (the client sets that). Units: studs, Roblox frame.

	CityPlan.build(opts) -> plan
	    opts.ground    the street's y (default GROUND_Y; the client passes the
	                   skyline towers' measured bottom)
	    opts.towers    { { name, layer, cf, size, color } } — the skyline's
	                   parts, measured by the client (axis-aligned boxes)
	    opts.haze      Color3, the Atmosphere's colour (far things fade to it)
	    opts.seed      number (default SEED)
	    opts.traffic   Config.CITY_VIEW.TRAFFIC (counts and speeds)
	  plan.boxes   { { name, size, cf, color, material?, group } }
	  plan.meshes  { { mesh, at, scale?, colors?, group, size? } }
	  plan.lanes   { { z, y, dir, speed, x0, x1, vehicles = { { kind, phase, color } } } }
	  plan.billboard { cf, size }      the ticker face (front = LookVector)
	  plan.ground  { x0, x1, z0, z1, y }
	  plan.counts  { boxes, meshes, vehicles, parts (estimate) }
]]

local CityPlan = {}

CityPlan.GROUND_Y = -76.5
CityPlan.SEED = 20261021
CityPlan.WINDOW = { x0 = -55, x1 = 55, z = -49, outer = -50.15, y0 = 0, y1 = 12 }

-- bands (z) of the street, north to south
local Z = {
	WALK1 = { -48, -60 }, -- from under the window wall
	AVENUE = { -60, -90 },
	WALK2 = { -90, -100 },
	BLOCK = { -100, -150 },
	WALK3 = { -150, -158 },
	STREET = { -158, -173 },
	PLAZA = { -173, -400 },
}
CityPlan.Z = Z
CityPlan.CROSS = { -280, -70, 70, 280 } -- cross street centres, 15 wide
CityPlan.CROSS_W = 15
CityPlan.LANES = {
	AVENUE = { { z = -63.75, dir = 1 }, { z = -71.25, dir = 1 }, { z = -78.75, dir = -1 }, { z = -86.25, dir = -1 } },
	STREET = { { z = -161.75, dir = 1 }, { z = -169.25, dir = -1 } },
}
CityPlan.EXTENT = { x0 = -2000, x1 = 2000, z0 = -2100, z1 = 100 }
CityPlan.RING = { r = 1550, n = 51, depth = 80, width = 112, hmin = 100, hmax = 220 }

-- the kit's reference parts: (template, ref part, the ref's centre in the
-- authored frame), printed by assets/blender/props/world21.py
CityPlan.KIT = {
	CTY_Sedan = { ref = "CTY_SDN_Body", at = Vector3.new(0, 1.745, 0.0004) },
	CTY_Cab = { ref = "CTY_CAB_Body", at = Vector3.new(0, 1.745, 0.0004) },
	CTY_Van = { ref = "CTY_VAN_Body", at = Vector3.new(0, 2.95, 0) },
	CTY_Bus = { ref = "CTY_BUS_Body", at = Vector3.new(0, 3.2475, 0) },
	CTY_Streetlight = { ref = "CTY_LMP_Pole", at = Vector3.new(0, 8.8389, -2.1013) },
	CTY_Tree = { ref = "CTY_TRE_Pit", at = Vector3.new(0, 0.04, 0) },
	CTY_Storefront = { ref = "CTY_SHP_Stone", at = Vector3.new(0, 4.75, -0.5) },
	CTY_RoadDash = { ref = "CTY_DSH_Paint", at = Vector3.new(0, 0.02, 0) },
	CTY_Crosswalk = { ref = "CTY_ZEB_Paint", at = Vector3.new(0, 0.02, 0) },
	CTY_WaterTower = { ref = "CTY_WTR_Tank", at = Vector3.new(0, 5.35, 0) },
	CTY_Billboard = { ref = "CTY_BBD_Face", at = Vector3.new(0, 18, -0.25) },
	CTY_Fountain = { ref = "CTY_FTN_Stone", at = Vector3.new(0, 2.125, 0) },
}
-- authored sizes the code scales against
CityPlan.STOREFRONT_W = 24
CityPlan.DASH_LEN = 80
CityPlan.ZEBRA_W = 14.5
-- vehicle lengths (for spacing) and the parts' colours (the body is per car)
CityPlan.VEHICLES = {
	CTY_Sedan = { len = 9.3 },
	CTY_Cab = { len = 9.3 },
	CTY_Van = { len = 11.3 },
	CTY_Bus = { len = 22.4 },
}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local C = {
	GROUND = rgb(104, 104, 102),
	ASPHALT = rgb(56, 58, 62),
	WALK = rgb(170, 166, 158),
	CURB = rgb(140, 138, 132),
	PLAZA = rgb(186, 180, 168),
	LAWN = rgb(98, 134, 74),
	BENCH = rgb(92, 64, 44),
	YELLOW = rgb(226, 180, 40),
	ROOF = rgb(70, 72, 74),
	HVAC = rgb(150, 152, 150),
	BAND = rgb(36, 44, 58),
	CAB = rgb(244, 190, 32),
	WHITE = rgb(234, 234, 230),
}
CityPlan.COLORS = C

-- street-wall facades: brick, brownstone, limestone, grey, glass
local FACADES = {
	rgb(150, 84, 64), rgb(128, 72, 58), rgb(110, 82, 66), rgb(196, 186, 168),
	rgb(120, 126, 134), rgb(64, 78, 98), rgb(168, 112, 86), rgb(176, 168, 152),
}
local CAR_COLORS = {
	rgb(28, 28, 32), rgb(230, 230, 226), rgb(170, 174, 178), rgb(40, 52, 82),
	rgb(110, 30, 32), rgb(90, 94, 100), rgb(52, 72, 60),
}
local AWNINGS = { rgb(120, 34, 38), rgb(34, 70, 52), rgb(30, 44, 78), rgb(196, 186, 160), rgb(60, 60, 64) }
CityPlan.AWNINGS = AWNINGS

local function mix(a: Color3, b: Color3, t: number): Color3
	return Color3.new(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t)
end
CityPlan.mix = mix

-- ── the plan ──────────────────────────────────────────────────────────
function CityPlan.build(opts: any?): any
	local o = opts or {}
	local G = tonumber(o.ground) or CityPlan.GROUND_Y
	local haze: Color3 = o.haze or rgb(196, 212, 230)
	local rng = Random.new(tonumber(o.seed) or CityPlan.SEED)
	local T = o.traffic or {}
	local plan = { boxes = {}, meshes = {}, lanes = {}, billboard = nil, parked = {} }
	plan.ground = { x0 = CityPlan.EXTENT.x0, x1 = CityPlan.EXTENT.x1, z0 = CityPlan.EXTENT.z0, z1 = CityPlan.EXTENT.z1, y = G }

	local function box(group: string, name: string, x0: number, x1: number, y0: number, y1: number, z0: number, z1: number,
		color: Color3, material: any?)
		local lo = Vector3.new(math.min(x0, x1), math.min(y0, y1), math.min(z0, z1))
		local hi = Vector3.new(math.max(x0, x1), math.max(y0, y1), math.max(z0, z1))
		local b = { group = group, name = name, size = hi - lo, cf = CFrame.new((lo + hi) / 2), color = color, material = material }
		table.insert(plan.boxes, b)
		return b
	end
	local function rotBox(group: string, name: string, cf: CFrame, size: Vector3, color: Color3)
		local b = { group = group, name = name, size = size, cf = cf, color = color }
		table.insert(plan.boxes, b)
		return b
	end
	local function mesh(group: string, name: string, at: CFrame, scale: Vector3?, colors: any?)
		local m = { group = group, mesh = name, at = at, scale = scale, colors = colors }
		table.insert(plan.meshes, m)
		return m
	end

	local X0, X1 = CityPlan.EXTENT.x0, CityPlan.EXTENT.x1
	local HW = CityPlan.CROSS_W / 2
	local WALK_TOP = G + 0.5

	-- x spans of a full-width row, cut where the cross streets run (only
	-- between the avenue and the far street)
	local function cutSpans(): { { number } }
		local spans, x = {}, X0
		for _, c in ipairs(CityPlan.CROSS) do
			table.insert(spans, { x, c - HW })
			x = c + HW
		end
		table.insert(spans, { x, X1 })
		return spans
	end

	-- ── 1. the ground: four depth bands, each paler (toward the haze) ──
	local bands = { { 100, -420, 0.0 }, { -420, -800, 0.3 }, { -800, -1300, 0.55 }, { -1300, CityPlan.EXTENT.z0, 0.8 } }
	for i, b in ipairs(bands) do
		local col = mix(C.GROUND, haze, b[3])
		box("ground", "CTY_Ground" .. i, X0, 0, G - 2.05, G - 0.05, b[1], b[2], col)
		box("ground", "CTY_Ground" .. i, 0, X1, G - 2.05, G - 0.05, b[1], b[2], col)
	end

	-- ── 2. the streets ──────────────────────────────────────────────────
	for _, half in ipairs({ { X0, 0 }, { 0, X1 } }) do
		box("streets", "CTY_Avenue", half[1], half[2], G - 0.5, G, Z.AVENUE[1], Z.AVENUE[2], C.ASPHALT)
		box("streets", "CTY_Street", half[1], half[2], G - 0.5, G, Z.STREET[1], Z.STREET[2], C.ASPHALT)
		-- the avenue's double yellow, the street's double yellow
		for _, dz in ipairs({ -0.22, 0.22 }) do
			box("markings", "CTY_Yellow", half[1], half[2], G, G + 0.04, -75 + dz - 0.08, -75 + dz + 0.08, C.YELLOW)
			box("markings", "CTY_Yellow", half[1], half[2], G, G + 0.04, -165.5 + dz - 0.08, -165.5 + dz + 0.08, C.YELLOW)
		end
	end
	for _, c in ipairs(CityPlan.CROSS) do
		box("streets", "CTY_CrossStreet", c - HW, c + HW, G - 0.5, G, Z.AVENUE[2], Z.STREET[1], C.ASPHALT)
	end
	-- lane dashes on the avenue (white, the strips are 80 long), out to ±400
	for _, z in ipairs({ -67.5, -82.5 }) do
		for x = -360, 360, CityPlan.DASH_LEN do
			mesh("markings", "CTY_RoadDash", CFrame.new(x, G + 0.005, z))
		end
	end
	-- crosswalks: across the avenue and the far street beside each cross
	-- street; across the cross street at both its ends
	for _, c in ipairs(CityPlan.CROSS) do
		local xw = c - HW - 9
		mesh("markings", "CTY_Crosswalk", CFrame.new(xw, G + 0.005, -75), Vector3.new(1, 1, 30))
		mesh("markings", "CTY_Crosswalk", CFrame.new(xw, G + 0.005, -165.5), Vector3.new(1, 1, 15))
		for _, z in ipairs({ -95, -154 }) do
			mesh("markings", "CTY_Crosswalk", CFrame.new(c, G + 0.005, z) * CFrame.Angles(0, math.pi / 2, 0),
				Vector3.new(7.6 / CityPlan.ZEBRA_W, 1, CityPlan.CROSS_W))
		end
	end

	-- ── 3. sidewalks, the blocks, the plaza ───────────────────────────────
	-- our sidewalk runs unbroken (the cross streets stop at the avenue)
	for _, half in ipairs({ { X0, 0 }, { 0, X1 } }) do
		box("walks", "CTY_Walk", half[1], half[2], G - 0.5, WALK_TOP, Z.WALK1[1], Z.WALK1[2], C.WALK)
		box("walks", "CTY_Curb", half[1], half[2], G - 0.5, WALK_TOP + 0.02, Z.WALK1[2] + 0.5, Z.WALK1[2], C.CURB)
	end
	for _, s in ipairs(cutSpans()) do
		box("walks", "CTY_Walk", s[1], s[2], G - 0.5, WALK_TOP, Z.WALK2[1], Z.WALK2[2], C.WALK)
		box("walks", "CTY_Walk", s[1], s[2], G - 0.5, WALK_TOP, Z.WALK3[1], Z.WALK3[2], C.WALK)
		local isPark = s[1] < 0 and s[2] > 0
		box(if isPark then "park" else "walks", if isPark then "CTY_PlazaPaving" else "CTY_Block", s[1], s[2], G - 0.5,
			WALK_TOP, Z.BLOCK[1], Z.BLOCK[2], if isPark then C.PLAZA else C.WALK)
	end
	-- the towers' plaza (the skyline stands on it), out to the first ground band
	for _, half in ipairs({ { X0, 0 }, { 0, X1 } }) do
		box("walks", "CTY_TowerPlaza", half[1], half[2], G - 0.5, WALK_TOP, Z.PLAZA[1], Z.PLAZA[2], C.WALK)
	end

	-- ── 4. the plaza in front of the windows ─────────────────────────────
	for _, lx in ipairs({ { -58, -4 }, { 4, 58 } }) do
		for _, lz in ipairs({ { -104, -121 }, { -129, -146 } }) do
			box("park", "CTY_Lawn", lx[1], lx[2], WALK_TOP, WALK_TOP + 0.2, lz[1], lz[2], C.LAWN, "Grass")
		end
	end
	mesh("park", "CTY_Fountain", CFrame.new(0, WALK_TOP, -125))
	for _, b in ipairs({ { -22, -124.4 }, { 22, -124.4 }, { -22, -125.6 }, { 22, -125.6 } }) do
		local south = b[2] < -125
		box("park", "CTY_Bench", b[1] - 2.2, b[1] + 2.2, WALK_TOP, WALK_TOP + 1.1, b[2] + (if south then -0.6 else 0.6),
			b[2] + (if south then -1.8 else 1.8), C.BENCH)
	end
	for _, p in ipairs({ { -12, -110 }, { 12, -110 }, { -48, -110 }, { 48, -110 }, { -12, -140 }, { 12, -140 }, { -48, -140 }, { 48, -140 } }) do
		mesh("trees", "CTY_Tree", CFrame.new(p[1], WALK_TOP + 0.2, p[2]) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
	end

	-- ── 5. street lights and street trees ────────────────────────────────
	local function nearCross(x: number, pad: number): boolean
		for _, c in ipairs(CityPlan.CROSS) do
			if math.abs(x - c) < HW + pad then return true end
		end
		return false
	end
	-- the arm reaches over the road: toward -Z on the north side of a road,
	-- toward +Z (turned round) on its south side
	local function lightRow(z: number, overSouth: boolean, xs: { number })
		for _, x in ipairs(xs) do
			if not nearCross(x, 3) then
				local cf = CFrame.new(x, WALK_TOP, z)
				if not overSouth then cf *= CFrame.Angles(0, math.pi, 0) end
				mesh("lights", "CTY_Streetlight", cf)
			end
		end
	end
	local function range(a: number, b: number, step: number): { number }
		local out = {}
		for x = a, b, step do table.insert(out, x) end
		return out
	end
	lightRow(-58.6, true, range(-330, 330, 60))
	lightRow(-91.4, false, range(-300, 300, 60))
	lightRow(-156.6, true, range(-320, 320, 80))
	lightRow(-174.4, false, range(-280, 280, 80))
	for _, x in ipairs(range(-290, 290, 40)) do
		mesh("trees", "CTY_Tree", CFrame.new(x + 12, WALK_TOP, -53.2) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0))
	end
	for _, x in ipairs(range(-300, 300, 40)) do
		local tx = x + 18
		if math.abs(tx) > 66 and not nearCross(tx, 4) then
			mesh("trees", "CTY_Tree", CFrame.new(tx, WALK_TOP, -96.6) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0))
		end
	end

	-- ── 6. the middle block's street walls ───────────────────────────────
	local function storefronts(group: string, x0: number, x1: number, zFace: number, faceNorth: boolean)
		local w = x1 - x0
		if w < 12 then return end
		local n = math.max(1, math.floor(w / 26 + 0.5))
		local each = w / n
		for i = 0, n - 1 do
			local cx = x0 + each * (i + 0.5)
			local cf = CFrame.new(cx, WALK_TOP - 0.02, zFace)
			if faceNorth then cf *= CFrame.Angles(0, math.pi, 0) end
			mesh(group, "CTY_Storefront", cf, Vector3.new((each - 0.6) / CityPlan.STOREFRONT_W, 1, 1),
				{ CTY_SHP_Awning = AWNINGS[rng:NextInteger(1, #AWNINGS)] })
		end
	end
	local billboardAt: Vector3? = nil
	local function streetWall(a: number, b: number, near: boolean, sideSign: number)
		local x = a
		while x < b - 0.5 do
			local w = if near then rng:NextNumber(24, 44) else rng:NextNumber(40, 72)
			if b - (x + w) < 20 then w = b - x end
			local x0, x1 = x, x + w
			x = x1
			local mid = (x0 + x1) / 2
			local h = if near then rng:NextNumber(22, 48) else rng:NextNumber(46, 128)
			-- the billboard's roof: the near building over x ≈ 114 (east side)
			local isBoard = near and sideSign > 0 and billboardAt == nil and x1 > 100
			if isBoard then h = 34 end
			local col = FACADES[rng:NextInteger(1, #FACADES)]
			local z0, z1 = Z.BLOCK[1], Z.BLOCK[2]
			local top = WALK_TOP + h
			box("blocks", "CTY_Building", x0 + 0.15, x1 - 0.15, WALK_TOP - 0.3, top, z0, z1, col)
			box("blocks", "CTY_Roof", x0 + 1.0, x1 - 1.0, top - 0.3, top + 0.25, z0 - 1.0, z1 + 1.0, C.ROOF)
			if math.abs(mid) < 520 then
				storefronts("shops", x0 + 0.6, x1 - 0.6, z0, true)
			end
			if near then
				-- ribbon windows on the north face, every 7 studs over the shop
				local nb = math.min(4, math.floor((h - 12) / 7))
				for k = 1, nb do
					local y = WALK_TOP + 12 + (k - 1) * 7 + 1.6
					box("blocks", "CTY_Band", x0 + 1.2, x1 - 1.2, y - 0.8, y + 0.8, z0 + 0.12, z0 - 0.02, mix(C.BAND, col, 0.15))
				end
				-- rooftop clutter: a plant box or two, and sometimes a water tank
				for _ = 1, rng:NextInteger(1, 2) do
					local hx = rng:NextNumber(x0 + 4, x1 - 4)
					local hz = rng:NextNumber(z1 + 6, z0 - 6)
					local hs = rng:NextNumber(2.5, 5)
					box("blocks", "CTY_Hvac", hx - hs / 2, hx + hs / 2, top + 0.25, top + rng:NextNumber(1.6, 3.2), hz - hs / 2,
						hz + hs / 2, C.HVAC)
				end
				if not isBoard and rng:NextNumber() < 0.55 then
					mesh("roofs", "CTY_WaterTower",
						CFrame.new(rng:NextNumber(x0 + 5, x1 - 5), top + 0.25, rng:NextNumber(z1 + 8, z0 - 8))
							* CFrame.Angles(0, rng:NextNumber(0, 6.28), 0))
				end
			end
			if isBoard then
				billboardAt = Vector3.new(mid, top + 0.25, z0 - 7)
			end
		end
	end
	local nearA, nearB = CityPlan.CROSS[3] + HW, CityPlan.CROSS[4] - HW -- 77.5 .. 272.5
	local outA, outB = CityPlan.CROSS[4] + HW, 900
	streetWall(nearA, nearB, true, 1)
	streetWall(outA, outB, false, 1)
	-- the west side is its own street, not a mirror
	local west = {}
	do
		local saved = plan.boxes
		local savedM = plan.meshes
		plan.boxes, plan.meshes = {}, {}
		streetWall(nearA, nearB, true, -1)
		streetWall(outA, outB, false, -1)
		west = { plan.boxes, plan.meshes }
		plan.boxes, plan.meshes = saved, savedM
	end
	for _, b in ipairs(west[1]) do
		local p = b.cf.Position
		b.cf = CFrame.new(-p.X, p.Y, p.Z)
		table.insert(plan.boxes, b)
	end
	for _, m in ipairs(west[2]) do
		-- every rotation here is a yaw: mirror the look across x = 0
		local p, lk = m.at.Position, m.at.LookVector
		local np = Vector3.new(-p.X, p.Y, p.Z)
		m.at = CFrame.lookAt(np, np + Vector3.new(-lk.X, 0, lk.Z))
		table.insert(plan.meshes, m)
	end

	-- the billboard on its roof, facing the windows (+Z)
	if billboardAt then
		local at = CFrame.new(billboardAt) * CFrame.Angles(0, math.pi, 0)
		mesh("billboard", "CTY_Billboard", at)
		-- the face: 32 x 14, centre 18 up, front 0.5 toward +Z (the mesh is turned)
		plan.billboard = {
			cf = CFrame.lookAt(billboardAt + Vector3.new(0, 18, 0.56), billboardAt + Vector3.new(0, 18, 10)),
			size = Vector2.new(32, 14),
		}
	end

	-- ── 7. the existing towers: a stone podium each, shops on the near layer ─
	for _, t in ipairs(o.towers or {}) do
		if t.name == "Tower" and (t.layer == 1 or t.layer == 2) then
			local c, s = t.cf.Position, t.size
			local bottom = c.Y - s.Y / 2
			local podCol = mix(t.color or C.WALK, rgb(60, 58, 54), 0.35)
			if bottom > G + 0.5 then
				-- a tower that stops short of the street: carry it down
				box("towers", "CTY_TowerBase", c.X - s.X / 2, c.X + s.X / 2, G, bottom + 0.05, c.Z - s.Z / 2, c.Z + s.Z / 2,
					t.color or C.WALK)
			end
			local face = c.Z + s.Z / 2 + 0.4
			box("towers", "CTY_Podium", c.X - s.X / 2 - 0.4, c.X + s.X / 2 + 0.4, G, WALK_TOP + 10.2, c.Z - s.Z / 2 - 0.4,
				face, podCol)
			if t.layer == 1 and s.X >= 13 then
				storefronts("shops", c.X - s.X / 2, c.X + s.X / 2, face, true)
			end
		end
	end

	-- ── 8. more towers in depth: flanks, a hazy fourth layer, the ring ────
	local function tower(group: string, x: number, z: number, w: number, d: number, h: number, col: Color3, setback: boolean)
		box(group, "CTY_Tower", x - w / 2, x + w / 2, G, G + h, z - d / 2, z + d / 2, col)
		if setback then
			local sw, sh = w * rng:NextNumber(0.55, 0.75), rng:NextNumber(8, 20)
			box(group, "CTY_Setback", x - sw / 2, x + sw / 2, G + h, G + h + sh, z - d * 0.35, z + d * 0.35, col)
		end
	end
	local BASE, DARK = rgb(78, 96, 120), rgb(52, 66, 88)
	for _, side in ipairs({ -1, 1 }) do
		for i = 0, 9 do
			local x = side * (238 + i * 68 + rng:NextNumber(-8, 8))
			local z = rng:NextNumber(-200, -380)
			local t = 0.2 + i * 0.05
			tower("flank", x, z, rng:NextNumber(22, 44), rng:NextNumber(22, 44), rng:NextNumber(60, 150),
				mix(mix(BASE, DARK, rng:NextNumber(0, 0.6)), haze, t), rng:NextNumber() < 0.5)
		end
	end
	for i = 0, 35 do
		local x = -900 + (i + 0.5) * 50 + rng:NextNumber(-12, 12)
		local z = rng:NextNumber(-430, -900)
		local t = 0.5 + (-z - 430) / 470 * 0.25
		tower("layer4", x, z, rng:NextNumber(30, 60), rng:NextNumber(30, 60), rng:NextNumber(60, 170),
			mix(mix(BASE, DARK, rng:NextNumber(0, 0.5)), haze, t), rng:NextNumber() < 0.4)
	end
	-- the ring: centred on the window, from due east (+x) round the south to
	-- due west; each box faces the centre, the boxes overlap, every top is
	-- above the eye line, so the ground's edge is never in sight
	local R = CityPlan.RING
	for i = 0, R.n - 1 do
		local th = math.rad(180 * i / (R.n - 1))
		local p = Vector3.new(R.r * math.cos(th), 0, CityPlan.WINDOW.z - R.r * math.sin(th))
		local h = rng:NextNumber(R.hmin, R.hmax)
		local cf = CFrame.lookAt(Vector3.new(p.X, G + h / 2, p.Z), Vector3.new(0, G + h / 2, CityPlan.WINDOW.z))
		rotBox("ring", "CTY_FarTower", cf, Vector3.new(R.width, h, R.depth), mix(mix(BASE, DARK, rng:NextNumber(0, 0.4)), haze, 0.84))
	end

	-- ── 9. traffic ───────────────────────────────────────────────────────
	local function pick(): string
		local r = rng:NextNumber()
		if r < 0.45 then return "CTY_Cab" end
		if r < 0.80 then return "CTY_Sedan" end
		if r < 0.94 then return "CTY_Van" end
		return "CTY_Bus"
	end
	local function lane(z: number, dir: number, speed: number, count: number, span: number)
		local L = { z = z, y = G, dir = dir, speed = speed, x0 = -span, x1 = span, vehicles = {} }
		local hadBus = false
		for k = 0, count - 1 do
			local kind = pick()
			if kind == "CTY_Bus" and (hadBus or z < -150) then kind = "CTY_Sedan" end
			if kind == "CTY_Bus" then hadBus = true end
			local col = if kind == "CTY_Cab" then C.CAB
				elseif kind == "CTY_Van" then C.WHITE
				elseif kind == "CTY_Bus" then C.WHITE
				else CAR_COLORS[rng:NextInteger(1, #CAR_COLORS)]
			table.insert(L.vehicles, { kind = kind, phase = (k + rng:NextNumber(-0.25, 0.25)) / count, color = col })
		end
		table.insert(plan.lanes, L)
	end
	local speeds = T.SPEEDS or { 14, 11, 12, 15 }
	local farSpeeds = T.FAR_SPEEDS or { 9, 10 }
	local per = tonumber(T.PER_LANE) or 5
	local farPer = tonumber(T.FAR_PER_LANE) or 3
	local span = tonumber(T.SPAN) or 600
	for i, ln in ipairs(CityPlan.LANES.AVENUE) do
		lane(ln.z, ln.dir, speeds[i] or 12, per, span)
	end
	for i, ln in ipairs(CityPlan.LANES.STREET) do
		lane(ln.z, ln.dir, farSpeeds[i] or 9, farPer, span * 0.6)
	end
	-- a car waiting at the mouth of each cross street, behind the
	-- crosswalk, facing the avenue (northbound keeps to the -x half)
	for _, c in ipairs(CityPlan.CROSS) do
		table.insert(plan.parked, {
			kind = if rng:NextNumber() < 0.5 then "CTY_Cab" else "CTY_Sedan",
			at = CFrame.lookAt(Vector3.new(c - 3.75, G, -104), Vector3.new(c - 3.75, G, -60)),
			color = if rng:NextNumber() < 0.5 then C.CAB else CAR_COLORS[rng:NextInteger(1, #CAR_COLORS)],
		})
	end
	for _, p in ipairs(plan.parked) do
		if p.kind == "CTY_Sedan" and p.color == C.CAB then p.kind = "CTY_Cab" end
	end

	-- ── counts (for the docs and the budget test) ─────────────────────────
	local PARTS = {
		CTY_Sedan = 4, CTY_Cab = 5, CTY_Van = 4, CTY_Bus = 4, CTY_Streetlight = 3, CTY_Tree = 3, CTY_Storefront = 4,
		CTY_RoadDash = 1, CTY_Crosswalk = 1, CTY_WaterTower = 3, CTY_Billboard = 3, CTY_Fountain = 2,
	}
	local TRIS = {
		CTY_Sedan = 596, CTY_Cab = 728, CTY_Van = 612, CTY_Bus = 468, CTY_Streetlight = 702, CTY_Tree = 760,
		CTY_Storefront = 408, CTY_RoadDash = 120, CTY_Crosswalk = 84, CTY_WaterTower = 822, CTY_Billboard = 4504,
		CTY_Fountain = 614,
	}
	local parts, tris, vehicles = #plan.boxes, #plan.boxes * 12, 0
	local byMesh = {}
	for _, m in ipairs(plan.meshes) do
		parts += PARTS[m.mesh] or 1
		tris += TRIS[m.mesh] or 0
		byMesh[m.mesh] = (byMesh[m.mesh] or 0) + 1
	end
	for _, L in ipairs(plan.lanes) do
		for _, v in ipairs(L.vehicles) do
			vehicles += 1
			parts += PARTS[v.kind] or 4
			tris += TRIS[v.kind] or 600
		end
	end
	for _, p in ipairs(plan.parked) do
		parts += PARTS[p.kind] or 4
		tris += TRIS[p.kind] or 600
	end
	plan.counts = { boxes = #plan.boxes, meshes = #plan.meshes, vehicles = vehicles, parked = #plan.parked,
		parts = parts + 1, tris = tris, byMesh = byMesh }
	return plan
end

-- Where a ray from `eye` along `dir` first meets the street's ground plane
-- (nil if it never goes down). For the tests.
function CityPlan.groundHit(eye: Vector3, dir: Vector3, groundY: number): Vector3?
	if dir.Y >= -1e-6 then return nil end
	local t = (groundY - eye.Y) / dir.Y
	return eye + dir * t
end

-- A ray against an oriented box: the entry distance, or nil.
function CityPlan.rayBox(origin: Vector3, dir: Vector3, cf: CFrame, size: Vector3): number?
	local o = cf:PointToObjectSpace(origin)
	local d = cf:VectorToObjectSpace(dir)
	local h = size / 2
	local tmin, tmax = -math.huge, math.huge
	for _, ax in ipairs({ "X", "Y", "Z" }) do
		local oo, dd, hh = (o :: any)[ax], (d :: any)[ax], (h :: any)[ax]
		if math.abs(dd) < 1e-9 then
			if oo < -hh or oo > hh then return nil end
		else
			local t1, t2 = (-hh - oo) / dd, (hh - oo) / dd
			if t1 > t2 then t1, t2 = t2, t1 end
			tmin = math.max(tmin, t1)
			tmax = math.min(tmax, t2)
			if tmin > tmax then return nil end
		end
	end
	if tmax < 0 then return nil end
	return math.max(tmin, 0)
end

return CityPlan
