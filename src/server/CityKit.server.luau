--!strict
--[[
	CityKit (2026-10-21) — hands the street kit to the clients.

	The view out of the windows (client/CityView.client.luau, plan in
	shared/CityPlan.luau) is built on each client, so it never replicates and
	costs the server nothing. Its Blender models (world21.py, asset
	109012018410377) live in ServerStorage.PropLibrary like every other prop,
	which a client cannot see. So at boot this copies the CTY_ templates into
	ReplicatedStorage.BS_CityKit (the BS_ItemArt / BS_HoopBall precedent).

	Twelve small models, ~52 MeshParts, copied once. With no PropLibrary (a
	place that was never imported) the folder still appears, empty, with
	BSMissing set, so the clients build the Parts fallback at once instead of
	waiting.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local PREFIX = "CTY_"

local folder = ReplicatedStorage:FindFirstChild("BS_CityKit")
if folder then folder:Destroy() end
local kit = Instance.new("Folder")
kit.Name = "BS_CityKit"

local n = 0
local lib = ServerStorage:FindFirstChild("PropLibrary")
if lib then
	for _, m in ipairs(lib:GetChildren()) do
		if m:IsA("Model") and string.sub(m.Name, 1, #PREFIX) == PREFIX then
			local copy = m:Clone()
			for _, d in ipairs(copy:GetDescendants()) do
				if d:IsA("BasePart") then
					d.Anchored = true
					d.CanCollide = false
					d.CanQuery = false
					d.CanTouch = false
					d.CastShadow = false
				end
			end
			copy.Parent = kit
			n += 1
		end
	end
end
kit:SetAttribute("BSCount", n)
kit:SetAttribute("BSMissing", n == 0)
kit.Parent = ReplicatedStorage
print(("[CityKit] %d street templates published%s"):format(n, if n == 0 then " (none imported: the clients build Parts)" else ""))
