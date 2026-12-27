--!nonstrict
--[[
	Preview — the dev panel's PREVIEW ROOM (Server.Dev.PreviewRoom).

	The room exists so the owner can see every asset at once, so the thing
	worth measuring is that it really is every asset: the count placed
	against the count in ServerStorage, by name. Then that every label says
	something, that none of it lands inside the office, that the clones are
	inert (a live clone of a prop is a second prop), and that teardown leaves
	nothing behind.

	Each test builds the room itself (build() reuses the folder and does not
	yield, so a developer standing on it never loses the floor) and, if there
	was no room before the test, tears it down again afterwards. The teardown
	test is skipped while a player is standing on the platform.
]]

local ServerStorage = game:GetService("ServerStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")

-- The runner loads this from a clone parented to Server.Dev, then destroys
-- the clone; capture the folder now.
local DEV = script.Parent

local cached = nil

local function devFolder()
	if DEV and DEV.Parent then return DEV end
	local server = ServerScriptService:FindFirstChild("Server")
	return server and server:FindFirstChild("Dev")
end

-- A fresh copy of the module, so an edited PreviewRoom is what is tested.
local function room(t)
	if cached then return cached end
	local dev = devFolder()
	local m = dev and dev:FindFirstChild("PreviewRoom")
	t.assert(m and m:IsA("ModuleScript"), "Server.Dev.PreviewRoom is missing")
	local c = m:Clone()
	c.Name = "_loading_PreviewRoom"
	c.Parent = dev
	local ok, mod = pcall(require, c)
	c:Destroy()
	t.assert(ok and type(mod) == "table", "PreviewRoom failed to load: " .. tostring(mod))
	cached = mod
	return mod
end

-- Build, and put things back the way they were afterwards.
local function built(t)
	local PR = room(t)
	local had = PR.get() ~= nil
	local folder = PR.build()
	if not had then
		t.cleanup(function()
			PR.teardown()
		end)
	end
	t.assert(folder and folder.Parent == Workspace, "build() did not return a folder in Workspace")
	return PR, folder, had
end

local function isAsset(x)
	return x:IsA("Model") or x:IsA("BasePart") or x:IsA("Tool") or x:IsA("Accessory")
end

-- What SHOULD be on the platform, counted straight from ServerStorage.
local function expected()
	local names, props, rigs = {}, 0, 0
	local lib = ServerStorage:FindFirstChild("PropLibrary")
	local function walk(c)
		for _, x in ipairs(c:GetChildren()) do
			if isAsset(x) then
				props += 1
				table.insert(names, x.Name)
			elseif x:IsA("Folder") then
				walk(x)
			end
		end
	end
	if lib then walk(lib) end
	local sp = ServerStorage:FindFirstChild("SetPieces")
	if sp then
		for _, x in ipairs(sp:GetChildren()) do
			if x:IsA("Model") then
				rigs += 1
				table.insert(names, x.Name)
			end
		end
	end
	local cop = ServerStorage:FindFirstChild("COP_Officer")
	if cop and cop:IsA("Model") then
		rigs += 1
		table.insert(names, cop.Name)
	end
	return props, rigs, names
end

local function placedItems(folder)
	local items = {}
	local holder = folder:FindFirstChild("Items")
	if holder then
		for _, m in ipairs(holder:GetChildren()) do
			if m:GetAttribute("PreviewItem") == true then table.insert(items, m) end
		end
	end
	return items
end

local function playerOnPlatform(folder)
	local origin, size = folder:GetAttribute("Origin"), folder:GetAttribute("Size")
	if typeof(origin) ~= "Vector3" or typeof(size) ~= "Vector3" then return nil end
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		if char then
			local p = char:GetPivot().Position - origin
			if math.abs(p.X) <= size.X / 2 + 2 and math.abs(p.Z) <= size.Z / 2 + 2 and p.Y > -5 and p.Y < 40 then
				return plr
			end
		end
	end
	return nil
end

return {
	suite = "Preview",
	order = 90,
	tests = {
		{
			name = "build places every PropLibrary prop and every rig",
			run = function(t)
				local _, folder = built(t)
				local props, rigs, names = expected()
				t.assert(props > 0, "ServerStorage.PropLibrary is missing or empty — nothing to preview")
				local items = placedItems(folder)
				local have = {}
				for _, m in ipairs(items) do have[tostring(m:GetAttribute("PreviewName"))] = true end
				local missing = {}
				for _, n in ipairs(names) do
					if not have[n] then table.insert(missing, n) end
				end
				t.log(("%d prop(s) + %d rig(s) = %d expected, %d placed in %s row(s); skipped: %s"):format(
					props, rigs, props + rigs, #items, tostring(folder:GetAttribute("Rows")),
					tostring(folder:GetAttribute("Skipped"))))
				t.assert(#missing == 0, "not on the platform: " .. table.concat(missing, ", "))
				t.assert(#items >= props + rigs, ("placed %d, expected at least %d"):format(#items, props + rigs))
				t.eq(folder:GetAttribute("Items"), #items, "Items attribute")
			end,
		},
		{
			name = "the spawn is on the floor, in front of the first row, facing it",
			run = function(t)
				local PR, folder = built(t)
				local spawnPos, lookAt = PR.spawn(folder)
				t.assert(spawnPos and lookAt, "no SpawnPos / LookAt attributes")
				local params = RaycastParams.new()
				params.FilterType = Enum.RaycastFilterType.Include
				params.FilterDescendantsInstances = { folder:FindFirstChild("Stage") }
				local hit = Workspace:Raycast(spawnPos + Vector3.new(0, 5, 0), Vector3.new(0, -12, 0), params)
				t.assert(hit and hit.Instance.Name == "PV_Floor", "no floor under the spawn point " .. tostring(spawnPos))
				t.near(hit.Position.Y, spawnPos.Y, 0.05, "floor top vs spawn height")
				t.assert(lookAt.Z < spawnPos.Z, ("the spawn looks away from the rows (spawn z %.1f, first row z %.1f)"):format(
					spawnPos.Z, lookAt.Z))
				local wall = folder.Stage:FindFirstChild("PV_Wall")
				t.assert(wall and wall.CanCollide, "no solid edge wall — a dev can walk off a 400-stud drop")
			end,
		},
		{
			name = "every label has text, TextSize >= 16, a MaxDistance",
			run = function(t)
				local _, folder = built(t)
				local labels, bad = 0, {}
				for _, bb in ipairs(folder:GetDescendants()) do
					if bb:IsA("BillboardGui") then
						labels += 1
						local texts = 0
						for _, tl in ipairs(bb:GetDescendants()) do
							if tl:IsA("TextLabel") then
								texts += 1
								local where = bb.Parent and bb.Parent:GetAttribute("PreviewName") or (bb.Parent and bb.Parent.Name) or "?"
								if tl.Text:gsub("%s", "") == "" then table.insert(bad, where .. ": empty " .. tl.Name) end
								if tl.TextSize < 16 then table.insert(bad, ("%s: %s TextSize %d"):format(where, tl.Name, tl.TextSize)) end
								if tl.TextScaled then table.insert(bad, where .. ": TextScaled") end
							end
						end
						if texts == 0 then table.insert(bad, bb:GetFullName() .. ": no text") end
						if bb.MaxDistance <= 0 or bb.MaxDistance > 100 then
							table.insert(bad, ("%s: MaxDistance %s"):format(bb:GetFullName(), tostring(bb.MaxDistance)))
						end
					end
				end
				local items = #placedItems(folder)
				t.log(("%d label(s) for %d item(s)"):format(labels, items))
				t.assert(#bad == 0, table.concat(bad, "; "))
				t.assert(labels >= items, ("%d labels for %d items"):format(labels, items))
			end,
		},
		{
			name = "nothing is inside the office bounds",
			run = function(t)
				local PR, folder = built(t)
				-- the map is a Folder in the place; officeBounds measures its parts
				local oc, oe = PR.officeBounds()
				if not (oc and oe) then t.skip("no Workspace.BrokeStreet_Map to measure against") end
				local offenders, lowest = {}, math.huge
				for _, p in ipairs(folder:GetDescendants()) do
					if p:IsA("BasePart") then
						local e = PR.worldExtents(p.CFrame, p.Size)
						lowest = math.min(lowest, p.Position.Y - e.Y / 2)
						if PR.boxesOverlap(p.Position, e, oc, oe) then
							table.insert(offenders, p:GetFullName())
							if #offenders >= 10 then break end
						end
					end
				end
				t.log(("office top y %.1f, lowest preview part y %.1f, gap %.1f"):format(
					oc.Y + oe.Y / 2, lowest, lowest - (oc.Y + oe.Y / 2)))
				t.assert(#offenders == 0, "inside the office box: " .. table.concat(offenders, ", "))
			end,
		},
		{
			name = "clones are inert: anchored, non-colliding, non-querying, no scripts, rigs stand still",
			run = function(t)
				local _, folder = built(t)
				local bad, rigRoots = {}, {}
				for _, m in ipairs(placedItems(folder)) do
					local name = tostring(m:GetAttribute("PreviewName"))
					local isRig = m:FindFirstChildWhichIsA("Humanoid", true) ~= nil
					for _, d in ipairs(m:GetDescendants()) do
						if d:IsA("BasePart") then
							if not d.Anchored then table.insert(bad, name .. "/" .. d.Name .. " unanchored") end
							-- a Humanoid turns its torso collision back on by itself
							-- (HANDOFF §2); on a rig the rule is the actor group
							local collideOk = not d.CanCollide or (isRig and d.CollisionGroup == "BS_Actors")
							if not collideOk then table.insert(bad, name .. "/" .. d.Name .. " CanCollide") end
							if d.CanQuery then table.insert(bad, name .. "/" .. d.Name .. " CanQuery") end
							if d.CanTouch then table.insert(bad, name .. "/" .. d.Name .. " CanTouch") end
						elseif d:IsA("BaseScript") then
							table.insert(bad, name .. "/" .. d.Name .. " is a live script")
						elseif d:IsA("ProximityPrompt") and d.Enabled then
							table.insert(bad, name .. "/" .. d.Name .. " prompt enabled")
						end
						if #CollectionService:GetTags(d) > 0 then
							table.insert(bad, name .. "/" .. d.Name .. " still tagged " .. table.concat(CollectionService:GetTags(d), ","))
						end
						if #bad >= 12 then break end
					end
					local root = m:FindFirstChild("HumanoidRootPart", true)
					if root and root:IsA("BasePart") then
						table.insert(rigRoots, { name = name, part = root, at = root.Position })
					end
				end
				t.assert(#bad == 0, table.concat(bad, "; "))
				t.assert(#rigRoots > 0, "no rig with a HumanoidRootPart on the platform")
				t.wait(1)
				local moved = {}
				for _, r in ipairs(rigRoots) do
					local d = (r.part.Position - r.at).Magnitude
					if d > 0.01 then table.insert(moved, ("%s moved %.3f"):format(r.name, d)) end
				end
				t.log(("%d rig(s) held still for 1s"):format(#rigRoots))
				t.assert(#moved == 0, table.concat(moved, "; "))
			end,
		},
		{
			name = "teardown empties the folder",
			run = function(t)
				local PR, folder, had = built(t)
				local standing = playerOnPlatform(folder)
				if standing then
					t.skip(standing.Name .. " is standing in the preview room; not pulling the floor out")
				end
				if had then
					-- it was open before the test; put it back afterwards
					t.cleanup(function()
						PR.build()
					end)
				end
				t.assert(PR.teardown() == true, "teardown() said there was nothing to remove")
				local left = Workspace:FindFirstChild(PR.FOLDER)
				t.assert(left == nil or #left:GetChildren() == 0,
					("Workspace.%s still has %d child(ren)"):format(PR.FOLDER, if left then #left:GetChildren() else 0))
				t.assert(PR.get() == nil, "get() still finds a room")
				t.eq(PR.teardown(), false, "a second teardown")
			end,
		},
	},
}
