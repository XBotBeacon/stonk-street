--!nonstrict
--[[
	CityView (2026-10-21) — the street under the windows. The client builds
	it (client/CityView.client.luau) from shared/CityPlan.luau; these tests
	check the same plan, made from the real skyline the server sees.
	docs/WORLD_2026-10-21.md.

	  ground      the plan stands on the skyline's own tower bottoms; every
	              near-layer tower gets its podium
	  budget      parts / tris / vehicles under the phone budget
	  clear       nothing in the office, the jail, or above the street that
	              should not be (only towers, the ring and the billboard rise)
	  covered     from every window, at 3 eye heights, every ray below the
	              horizon meets the ground inside its extent or a far tower
	  traffic     cars in a lane never overlap; parked cars on the street
	  billboard   on a roof across the avenue, facing the windows, below eye
	  kit         ReplicatedStorage.BS_CityKit is published, with every
	              template's reference part when the import is in
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local CityPlan = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CityPlan"))

local function skyline()
	local out, bottom = {}, nil
	local map = workspace:FindFirstChild("BrokeStreet_Map")
	local sky = map and map:FindFirstChild("Skyline")
	if not sky then return out, nil end
	for _, layer in ipairs(sky:GetChildren()) do
		local li = tonumber(string.match(layer.Name, "^Layer(%d+)$"))
		if li then
			for _, p in ipairs(layer:GetChildren()) do
				if p:IsA("BasePart") then
					table.insert(out, { name = p.Name, layer = li, cf = p.CFrame, size = p.Size, color = p.Color })
					if p.Name == "Tower" then
						local b = p.Position.Y - p.Size.Y / 2
						bottom = if bottom then math.min(bottom, b) else b
					end
				end
			end
		end
	end
	return out, bottom
end

local function plan(t)
	local towers, bottom = skyline()
	if #towers == 0 then t.skip("no BrokeStreet_Map.Skyline in this place") end
	local CV = t.Config.CITY_VIEW or {}
	return CityPlan.build({ towers = towers, ground = bottom or CityPlan.GROUND_Y, traffic = CV.TRAFFIC }), towers, bottom
end

return {
	suite = "CityView",
	order = 95,
	tests = {
		{
			name = "ground: the street stands where the towers do; every near tower has its podium",
			run = function(t)
				local p, towers, bottom = plan(t)
				t.assert(bottom, "no Tower parts in the skyline")
				t.near(p.ground.y, bottom, 1e-6, "the plan's street")
				t.assert(bottom < -20 and bottom > -200, "the towers' bottoms are not below the office: " .. tostring(bottom))
				local podiums = 0
				for _, b in ipairs(p.boxes) do
					if b.name == "CTY_Podium" then podiums += 1 end
				end
				local wanted = 0
				for _, tw in ipairs(towers) do
					if tw.name == "Tower" and (tw.layer == 1 or tw.layer == 2) then wanted += 1 end
				end
				t.eq(podiums, wanted, "podiums")
			end,
		},
		{
			name = "budget: parts, tris and vehicles under the phone budget",
			run = function(t)
				local p = plan(t)
				local c = p.counts
				t.log(("parts ~%d (boxes %d, meshes %d), vehicles %d + %d parked, tris ~%d"):format(c.parts, c.boxes, c.meshes,
					c.vehicles, c.parked, c.tris))
				t.assert(c.parts <= 1300, "too many parts: " .. c.parts)
				t.assert(c.tris <= 160000, "too many triangles: " .. c.tris)
				t.assert(c.vehicles >= 12 and c.vehicles <= 40, "vehicles: " .. c.vehicles)
			end,
		},
		{
			name = "clear: nothing in the office or the jail; only towers, the ring and the billboard rise",
			run = function(t)
				local p = plan(t)
				local G = p.ground.y
				local RISE = { towers = true, flank = true, layer4 = true, ring = true, blocks = true, roofs = true, billboard = true }
				local function check(name: string, group: string, pos: Vector3, size: Vector3?)
					local s = size or Vector3.zero
					local inOffice = pos.X > -58 and pos.X < 58 and pos.Z > -50.2 + s.Z / 2 and pos.Z < 51 and pos.Y + s.Y / 2 > -3
					t.assert(not inOffice, name .. " is inside the office at " .. tostring(pos))
					local inJail = pos.X > 195 and pos.X < 245 and pos.Z > -20 and pos.Z < 20 and pos.Y + s.Y / 2 > -5
					t.assert(not inJail, name .. " is inside the jail at " .. tostring(pos))
					if not RISE[group] then
						t.assert(pos.Y + s.Y / 2 < G + 25, name .. " (" .. group .. ") rises above the street")
					end
				end
				for _, b in ipairs(p.boxes) do
					if b.group ~= "ground" then check(b.name, b.group, b.cf.Position, b.size) end
				end
				for _, m in ipairs(p.meshes) do
					check(m.mesh, m.group, m.at.Position, nil)
				end
				-- the street's own tallest things stay well under the windows
				for _, m in ipairs(p.meshes) do
					if m.group == "lights" or m.group == "trees" then
						t.assert(m.at.Position.Y + 18 < -20, m.mesh .. " reaches up to the windows")
					end
				end
			end,
		},
		{
			name = "covered: from every window, every ray below the horizon meets the ground or a far tower",
			slow = true,
			run = function(t)
				local p = plan(t)
				local G, ext = p.ground.y, p.ground
				local ring = {}
				for _, b in ipairs(p.boxes) do
					if b.group == "ring" then table.insert(ring, b) end
				end
				t.assert(#ring >= 40, "the ring is missing")
				local bad, n = 0, 0
				local first = nil
				for _, ex in ipairs({ -54, 0, 54 }) do
					for _, ey in ipairs({ 1, 5, 11 }) do
						local eye = Vector3.new(ex, ey, CityPlan.WINDOW.z - 0.5)
						for az = -88, 88, 4 do
							for el = -80, -0.5, 1.5 do
								n += 1
								local a, e = math.rad(az), math.rad(el)
								local dir = Vector3.new(math.sin(a) * math.cos(e), math.sin(e), -math.cos(a) * math.cos(e))
								local hit = nil
								for _, b in ipairs(ring) do
									local d = CityPlan.rayBox(eye, dir, b.cf, b.size)
									if d and (not hit or d < hit) then hit = d end
								end
								local gp = CityPlan.groundHit(eye, dir, G)
								local ok
								if gp and (not hit or (gp - eye).Magnitude < hit) then
									ok = gp.X >= ext.x0 and gp.X <= ext.x1 and gp.Z >= ext.z0 and gp.Z <= ext.z1
								else
									ok = hit ~= nil
								end
								if not ok then
									bad += 1
									first = first or ("eye %s az %d el %.1f"):format(tostring(eye), az, el)
								end
							end
						end
						task.wait()
					end
				end
				t.log(("%d rays, %d uncovered"):format(n, bad))
				t.eq(bad, 0, "uncovered rays (first: " .. tostring(first) .. ")")
			end,
		},
		{
			name = "traffic: cars in a lane never overlap; parked cars on their street",
			run = function(t)
				local p = plan(t)
				for _, L in ipairs(p.lanes) do
					local len = L.x1 - L.x0
					local ph = {}
					for _, v in ipairs(L.vehicles) do table.insert(ph, v.phase % 1) end
					table.sort(ph)
					for i = 1, #ph do
						local gap = ((ph[(i % #ph) + 1] - ph[i]) % 1) * len
						if #ph == 1 then gap = len end
						t.assert(gap > 24 + 10, ("lane z %.2f: two cars %.1f apart"):format(L.z, gap))
					end
					t.assert(L.z < -59 and L.z > -175, "a lane off the streets at z " .. L.z)
				end
				for _, pk in ipairs(p.parked) do
					local pos = pk.at.Position
					t.assert(pos.Z < -100 and pos.Z > -150, "a parked car off its cross street")
				end
			end,
		},
		{
			name = "billboard: on a roof across the avenue, facing the windows, below eye level",
			run = function(t)
				local p = plan(t)
				local b = p.billboard
				t.assert(b, "no billboard")
				t.assert(b.cf.LookVector.Z > 0.99, "it does not face the windows")
				local pos = b.cf.Position
				t.assert(pos.Z < -100 and pos.Z > -150, "not on the block across the avenue: " .. tostring(pos))
				t.assert(pos.Y + b.size.Y / 2 < 0, "its top is above the office floor")
				t.assert(math.abs(pos.X) < 200, "too far to the side to read: x " .. pos.X)
			end,
		},
		{
			name = "kit: BS_CityKit is published, every template with its reference part",
			run = function(t)
				local kit = ReplicatedStorage:FindFirstChild("BS_CityKit")
				t.assert(kit, "ReplicatedStorage.BS_CityKit missing (CityKit.server did not run)")
				local lib = ServerStorage:FindFirstChild("PropLibrary")
				if not (lib and lib:FindFirstChild("CTY_Sedan")) then
					t.skip("the world batch (109012018410377) is not imported yet: the clients build Parts")
				end
				for name, spec in pairs(CityPlan.KIT) do
					local m = kit:FindFirstChild(name)
					t.assert(m, name .. " is not in the kit")
					local ref = m:FindFirstChild(spec.ref, true)
					t.assert(ref and ref:IsA("BasePart"), name .. " has no " .. spec.ref)
					for _, d in ipairs(m:GetDescendants()) do
						if d:IsA("BasePart") then
							t.eq(d.CanCollide, false, name .. "." .. d.Name .. " CanCollide")
							t.eq(d.CanQuery, false, name .. "." .. d.Name .. " CanQuery")
						end
					end
				end
			end,
		},
	},
}
