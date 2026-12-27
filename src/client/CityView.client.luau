--!nonstrict
--[[
	CityView (2026-10-21) — the street under the office windows.

	The owner, after playing live: "I like the buildings, they look really
	nice, but there's nothing below the buildings. Make the backdrop bigger
	and nicer." The saved skyline (BrokeStreet_Map.Skyline) is boxes whose
	bottoms float at y -76.5 over the sky. shared/CityPlan.luau plans a
	Manhattan street under them; this script builds it at boot, on this
	client only (it never replicates, the server never sees it), and runs the
	traffic. docs/WORLD_2026-10-21.md.

	  * Every part: anchored, CanCollide / CanQuery / CanTouch off, no
	    shadows. Nothing here can be walked on, hit, clicked or raycast.
	  * Meshes come from ReplicatedStorage.BS_CityKit (CityKit.server copies
	    the CTY_ templates out of PropLibrary). A template that is missing
	    gets a Parts stand-in of the same size, so the street is there before
	    the import too.
	  * Built in chunks (Config.CITY_VIEW.BUILD_CHUNK parts a frame).

	TRAFFIC (the perf rules of docs/PERF_2026-10-18.md)
	  Each vehicle is a pure function of the server clock: x = start + v t,
	  wrapped on its lane. A vehicle is one anchored root with its other parts
	  welded to it, and only the roots move, in ONE Workspace:BulkMoveTo per
	  step. Steps run at TRAFFIC.HZ; a vehicle outside the camera's view cone
	  is not moved at all, one further than TRAFFIC.FAR moves at FAR_HZ. One
	  that comes back into view is put right on that step, so nothing pops.

	THE BILLBOARD
	  STONK STREET over a ticker strip, on the roof across the avenue. The
	  ticker reads UI/MarketStore (the prices every other surface shows);
	  its text is rebuilt every BILLBOARD.TEXT_EVERY s and scrolled at 30 Hz,
	  and only while the board is in view.

	The folder Workspace.BS_CityView carries what was built (BSParts,
	BSMeshes, BSFallbacks, BSVehicles, BSTris, BSBuildMs) for the Studio
	pass. Workspace attribute BSCityViewOff = true before boot skips it all.
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local CityPlan = require(Shared:WaitForChild("CityPlan")) :: any
local PropMesh = require(Shared:WaitForChild("PropMesh")) :: any

local CV = Config.CITY_VIEW or {}
if CV.ENABLED == false or Workspace:GetAttribute("BSCityViewOff") == true then return end
local TR = CV.TRAFFIC or {}
local BB = CV.BILLBOARD or {}

local function num(v: any, d: number): number
	local n = tonumber(v)
	return if n == nil then d else n
end

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

-- each kit part's colour and material (the vehicle bodies are per car)
local PART_LOOK = {
	CTY_SDN_Glass = { rgb(26, 32, 42), "SmoothPlastic", 0.12 }, CTY_SDN_Trim = { rgb(30, 31, 34) },
	CTY_SDN_Lamps = { rgb(178, 36, 36) },
	CTY_CAB_Glass = { rgb(26, 32, 42), "SmoothPlastic", 0.12 }, CTY_CAB_Trim = { rgb(30, 31, 34) },
	CTY_CAB_Lamps = { rgb(178, 36, 36) }, CTY_CAB_Sign = { rgb(240, 236, 222) },
	CTY_VAN_Glass = { rgb(26, 32, 42), "SmoothPlastic", 0.12 }, CTY_VAN_Trim = { rgb(30, 31, 34) },
	CTY_VAN_Lamps = { rgb(178, 36, 36) },
	CTY_BUS_Glass = { rgb(26, 32, 42), "SmoothPlastic", 0.12 }, CTY_BUS_Trim = { rgb(30, 31, 34) },
	CTY_BUS_Band = { rgb(34, 84, 160) },
	CTY_LMP_Pole = { rgb(46, 54, 52), "Metal" }, CTY_LMP_Head = { rgb(122, 128, 132), "Metal" },
	CTY_LMP_Lens = { rgb(255, 240, 200) },
	CTY_TRE_Pit = { rgb(62, 50, 40) }, CTY_TRE_Trunk = { rgb(84, 66, 52), "Wood" }, CTY_TRE_Crown = { rgb(86, 124, 68) },
	CTY_SHP_Stone = { rgb(206, 198, 182) }, CTY_SHP_Glass = { rgb(34, 44, 56), "SmoothPlastic", 0.1 },
	CTY_SHP_Sign = { rgb(28, 30, 36) }, CTY_SHP_Awning = { rgb(120, 34, 38), "Fabric" },
	CTY_DSH_Paint = { rgb(226, 226, 216) }, CTY_ZEB_Paint = { rgb(226, 226, 216) },
	CTY_WTR_Tank = { rgb(122, 86, 60), "Wood" }, CTY_WTR_Roof = { rgb(58, 52, 48) }, CTY_WTR_Steel = { rgb(64, 66, 70), "Metal" },
	CTY_BBD_Face = { rgb(18, 20, 26) }, CTY_BBD_Steel = { rgb(64, 66, 70), "Metal" }, CTY_BBD_Lamps = { rgb(122, 128, 132) },
	CTY_FTN_Stone = { rgb(196, 190, 178) }, CTY_FTN_Water = { rgb(150, 200, 225), "SmoothPlastic", 0.15 },
}
local BODY = { CTY_Sedan = "CTY_SDN_Body", CTY_Cab = "CTY_CAB_Body", CTY_Van = "CTY_VAN_Body", CTY_Bus = "CTY_BUS_Body" }

local stats = { parts = 0, meshes = 0, fallbacks = 0, vehicles = 0 }

local function inert(p: BasePart)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
end

local function newPart(name: string, size: Vector3, cf: CFrame, color: Color3, material: string?, parent: Instance?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = (material and (Enum.Material :: any)[material]) or Enum.Material.SmoothPlastic
	inert(p)
	p.Parent = parent
	stats.parts += 1
	return p
end

-- ── the Parts stand-ins, in each model's authored frame ──────────────
-- { name, size, centre, colour, shape? } — the part names match the
-- kit's so the colouring and the vehicle bodies work the same way
local FALLBACK = {}
local function car(pre: string, cab: boolean)
	local t = {
		{ pre .. "Body", Vector3.new(3.7, 1.2, 9.0), Vector3.new(0, 1.15, 0) },
		{ pre .. "Glass", Vector3.new(3.4, 1.1, 3.9), Vector3.new(0, 2.27, 0.2) },
		{ pre .. "Trim", Vector3.new(3.9, 0.9, 6.8), Vector3.new(0, 0.5, 0) },
	}
	if cab then table.insert(t, { pre .. "Sign", Vector3.new(1.3, 0.4, 0.5), Vector3.new(0, 3.1, 0.45) }) end
	return t
end
FALLBACK.CTY_Sedan = car("CTY_SDN_", false)
FALLBACK.CTY_Cab = car("CTY_CAB_", true)
FALLBACK.CTY_Van = {
	{ "CTY_VAN_Body", Vector3.new(3.96, 4.1, 7.7), Vector3.new(0, 3.15, 1.65) },
	{ "CTY_VAN_Trim", Vector3.new(3.9, 3.0, 3.1), Vector3.new(0, 2.2, -3.95) },
	{ "CTY_VAN_Glass", Vector3.new(3.5, 1.2, 0.1), Vector3.new(0, 3.0, -5.52) },
}
FALLBACK.CTY_Bus = {
	{ "CTY_BUS_Body", Vector3.new(4.2, 4.8, 22), Vector3.new(0, 3.0, 0) },
	{ "CTY_BUS_Glass", Vector3.new(4.26, 1.8, 18.6), Vector3.new(0, 3.75, 0.6) },
	{ "CTY_BUS_Band", Vector3.new(4.24, 0.55, 21.6), Vector3.new(0, 2.35, 0) },
}
FALLBACK.CTY_Streetlight = {
	{ "CTY_LMP_Pole", Vector3.new(0.35, 17.2, 0.35), Vector3.new(0, 8.6, 0) },
	{ "CTY_LMP_Pole", Vector3.new(0.2, 0.2, 5.2), Vector3.new(0, 17.3, -2.6) },
	{ "CTY_LMP_Head", Vector3.new(0.9, 0.5, 1.9), Vector3.new(0, 17.5, -5.2) },
}
FALLBACK.CTY_Tree = {
	{ "CTY_TRE_Pit", Vector3.new(3, 0.08, 3), Vector3.new(0, 0.04, 0) },
	{ "CTY_TRE_Trunk", Vector3.new(0.5, 7, 0.5), Vector3.new(0, 3.5, 0) },
	{ "CTY_TRE_Crown", Vector3.new(7.5, 6.5, 7.5), Vector3.new(0, 9.6, 0), Enum.PartType.Ball },
}
FALLBACK.CTY_Storefront = {
	{ "CTY_SHP_Stone", Vector3.new(24, 9.5, 0.6), Vector3.new(0, 4.75, -0.3) },
	{ "CTY_SHP_Glass", Vector3.new(22.2, 6, 0.1), Vector3.new(0, 3.55, -0.65) },
	{ "CTY_SHP_Awning", Vector3.new(22, 0.3, 2.2), Vector3.new(0, 6.1, -1.6) },
}
FALLBACK.CTY_RoadDash = { { "CTY_DSH_Paint", Vector3.new(76, 0.04, 0.32), Vector3.new(0, 0.02, 0) } }
FALLBACK.CTY_Crosswalk = {}
for i = 0, 6 do
	table.insert(FALLBACK.CTY_Crosswalk, { "CTY_ZEB_Paint", Vector3.new(1.3, 0.04, 1), Vector3.new(-6.6 + 2.2 * i, 0.02, 0) })
end
FALLBACK.CTY_WaterTower = {
	{ "CTY_WTR_Tank", Vector3.new(4.4, 4.5, 4.4), Vector3.new(0, 5.35, 0) },
	{ "CTY_WTR_Roof", Vector3.new(3.4, 1.4, 3.4), Vector3.new(0, 8.3, 0) },
	{ "CTY_WTR_Steel", Vector3.new(4.6, 3.1, 4.6), Vector3.new(0, 1.55, 0) },
}
FALLBACK.CTY_Billboard = {
	{ "CTY_BBD_Face", Vector3.new(32, 14, 0.5), Vector3.new(0, 18, -0.25) },
	{ "CTY_BBD_Steel", Vector3.new(32, 0.2, 1.7), Vector3.new(0, 10.4, -1.2) },
	{ "CTY_BBD_Steel", Vector3.new(0.5, 11, 0.5), Vector3.new(-13.5, 5.5, 0.8) },
	{ "CTY_BBD_Steel", Vector3.new(0.5, 11, 0.5), Vector3.new(13.5, 5.5, 0.8) },
}
FALLBACK.CTY_Fountain = {
	{ "CTY_FTN_Stone", Vector3.new(13, 1.3, 13), Vector3.new(0, 0.65, 0) },
	{ "CTY_FTN_Water", Vector3.new(10.6, 0.1, 10.6), Vector3.new(0, 1.32, 0) },
	{ "CTY_FTN_Stone", Vector3.new(1, 3.2, 1), Vector3.new(0, 2.9, 0) },
}

local kit: Folder? = nil

-- one copy of `name`, its pivot at the authored origin, at the origin
local function makeModel(name: string): (Model?, boolean)
	local spec = CityPlan.KIT[name]
	local tpl = kit and kit:FindFirstChild(name)
	if tpl and tpl:IsA("Model") and spec then
		local m = tpl:Clone()
		local ref = m:FindFirstChild(spec.ref, true)
		if ref and ref:IsA("BasePart") then
			m.WorldPivot = CFrame.new(ref.Position) * CFrame.new(-spec.at)
			m:PivotTo(CFrame.identity)
			return m, false
		end
		m:Destroy()
	end
	local list = FALLBACK[name]
	if not list then return nil, true end
	local m = Instance.new("Model")
	m.Name = name
	for _, f in ipairs(list) do
		local p = Instance.new("Part")
		p.Name = f[1]
		p.Size = f[2]
		p.CFrame = CFrame.new(f[3])
		if f[5] then p.Shape = f[5] end
		p.Parent = m
	end
	m.WorldPivot = CFrame.identity
	return m, true
end

local function dress(m: Model, colors: any?, bodyName: string?, bodyColor: Color3?)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			inert(d)
			local look = PART_LOOK[d.Name]
			if bodyName and d.Name == bodyName and bodyColor then
				d.Color = bodyColor
				d.Material = Enum.Material.SmoothPlastic
				d.Reflectance = 0.05
			elseif colors and colors[d.Name] then
				d.Color = colors[d.Name]
			elseif look then
				d.Color = look[1]
			end
			if look then
				if look[2] then d.Material = (Enum.Material :: any)[look[2]] or Enum.Material.SmoothPlastic
				elseif not (bodyName and d.Name == bodyName) then d.Material = Enum.Material.SmoothPlastic end
				if look[3] then d.Reflectance = look[3] end
			end
			stats.parts += 1
		end
	end
end

local function placeMesh(entry: any, parent: Instance): Model?
	local m, fell = makeModel(entry.mesh)
	if not m then return nil end
	if entry.scale then PropMesh.scale(m, entry.scale) end
	m:PivotTo(entry.at)
	dress(m, entry.colors)
	m.Parent = parent
	stats.meshes += 1
	if fell then stats.fallbacks += 1 end
	return m
end

-- ── the skyline, measured ─────────────────────────────────────────────
local function measureSkyline(map: Instance?): ({ any }, number?)
	local out, bottom = {}, nil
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

-- ── build ──────────────────────────────────────────────────────────────
local root = Instance.new("Folder")
root.Name = "BS_CityView"

local map = Workspace:WaitForChild("BrokeStreet_Map", 30)
if map then map:WaitForChild("Skyline", 10) end
local towers, bottom = measureSkyline(map)
-- the street is where the towers stand (measured); the Config value is the
-- fallback for a place without a skyline
local ground = num(CV.GROUND_Y, CityPlan.GROUND_Y)
if bottom and bottom > -400 and bottom < -5 then ground = bottom end

local atmos = Lighting:FindFirstChildOfClass("Atmosphere")
local haze = (atmos and atmos.Color) or Color3.fromRGB(196, 212, 230)

local plan = CityPlan.build({ ground = ground, towers = towers, haze = haze, traffic = TR })

kit = ReplicatedStorage:WaitForChild("BS_CityKit", num(CV.KIT_WAIT, 10)) :: Folder?

local t0 = os.clock()
root.Parent = Workspace
local groups = {}
local function group(name: string): Folder
	local g = groups[name]
	if not g then
		g = Instance.new("Folder")
		g.Name = name
		g.Parent = root
		groups[name] = g
	end
	return g
end

local CHUNK = num(CV.BUILD_CHUNK, 150)
local made = 0
local function tick(n: number)
	made += n
	if made >= CHUNK then
		made = 0
		task.wait()
	end
end

--[[
	PRELIVE (2026-10-22): LOW EFFECTS (UI/Quality) builds less, not just
	steps the traffic slower: no hazy fourth layer (LOW_SKIP groups) and no
	moving traffic. The ring stays (it hides the ground's edge) and so do the
	parked cars (static). Switching LOW EFFECTS mid-session drops or builds
	those parts then (Quality.onChanged, below).
]]
local Quality: any = nil
pcall(function()
	Quality = require(script.Parent:WaitForChild("UI"):WaitForChild("Quality", 5) :: ModuleScript)
end)
local LOW_SKIP = { layer4 = true }
local function isLow(): boolean
	return Quality ~= nil and Quality.isLow() == true
end
local lowBuilt = isLow()

local function buildBoxes(far: boolean)
	for _, b in ipairs(plan.boxes) do
		if (LOW_SKIP[b.group] == true) == far then
			newPart(b.name, b.size, b.cf, b.color, b.material, group(b.group))
			tick(1)
		end
	end
	for _, m in ipairs(plan.meshes) do
		if (LOW_SKIP[m.group] == true) == far then
			placeMesh(m, group(m.group))
			tick(3)
		end
	end
end
buildBoxes(false)
if not lowBuilt then buildBoxes(true) end

-- ── vehicles ──────────────────────────────────────────────────────────
-- every client agrees where each car is: the server clock
local function serverNow(): number
	local ok, t = pcall(function() return Workspace:GetServerTimeNow() end)
	return if ok then t else os.clock()
end

type Vehicle = { root: BasePart, rel: CFrame, lane: any, phase: number, last: number }
local vehicles: { Vehicle } = {}

local function makeVehicle(kind: string, color: Color3, parent: Instance, at: CFrame): (BasePart?, CFrame?)
	local m, fell = makeModel(kind)
	if not m then return nil, nil end
	local bodyName = BODY[kind]
	dress(m, nil, bodyName, color)
	if fell then stats.fallbacks += 1 end
	local body = m:FindFirstChild(bodyName, true) :: BasePart?
	if not body then
		m:Destroy()
		return nil, nil
	end
	-- the body is the root; the rest ride on it
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and d ~= body then
			d.Anchored = false
			d.Massless = true
			local w = Instance.new("WeldConstraint")
			w.Part0 = body
			w.Part1 = d
			w.Parent = d
		end
	end
	-- the model is at the origin frame here: that is the body's offset
	local rel = body.CFrame
	m:PivotTo(at)
	m.Parent = parent
	return body, rel
end

local laneRot = {}
for _, L in ipairs(plan.lanes) do
	laneRot[L] = CFrame.lookAt(Vector3.zero, Vector3.new(L.dir, 0, 0))
end
-- PRELIVE (2026-10-22): a function, so LOW EFFECTS can skip it and build it later
local function buildTraffic()
	for _, L in ipairs(plan.lanes) do
		for _, v in ipairs(L.vehicles) do
			-- built where it is now, so a car nobody looks at is still on its lane
			local len = L.x1 - L.x0
			local x = L.x0 + ((v.phase * len + L.dir * L.speed * serverNow()) % len)
			local body, rel = makeVehicle(v.kind, v.color, group("traffic"), CFrame.new(x, L.y, L.z) * laneRot[L])
			if body and rel then
				table.insert(vehicles, { root = body, rel = rel, lane = L, phase = v.phase, last = -math.huge })
				stats.vehicles += 1
			end
			tick(4)
		end
	end
end
if not lowBuilt then buildTraffic() end
for _, p in ipairs(plan.parked) do
	local body = makeVehicle(p.kind, p.color, group("parked"), p.at)
	if body then stats.vehicles += 1 end
end

-- ── the billboard's ticker ────────────────────────────────────────────
local board: any = nil
if plan.billboard and BB.ENABLED ~= false then
	local host = newPart("CTY_BillboardScreen", Vector3.new(plan.billboard.size.X, plan.billboard.size.Y, 0.1),
		plan.billboard.cf, Color3.new(0, 0, 0), nil, group("billboard"))
	host.Transparency = 1
	local gui = Instance.new("SurfaceGui")
	gui.Name = "CTY_Ticker"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = num(BB.PPS, 16)
	gui.LightInfluence = 0
	gui.Brightness = num(BB.BRIGHTNESS, 1.3)
	gui.ClipsDescendants = true
	gui.Parent = host

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = rgb(10, 14, 24)
	bg.BorderSizePixel = 0
	bg.Parent = gui

	local FACE = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Heavy)
	local word = Instance.new("TextLabel")
	word.Name = "Wordmark"
	word.BackgroundTransparency = 1
	word.Position = UDim2.fromScale(0.04, 0.06)
	word.Size = UDim2.fromScale(0.92, 0.5)
	word.FontFace = FACE
	word.RichText = true
	-- gold stays rare: only STREET, as on the menu's logo
	word.Text = 'STONK <font color="#F5C542">STREET</font>'
	word.TextColor3 = rgb(245, 245, 242)
	word.TextScaled = true
	word.Parent = bg

	local rule = Instance.new("Frame")
	rule.BackgroundColor3 = rgb(245, 245, 242)
	rule.BackgroundTransparency = 0.7
	rule.BorderSizePixel = 0
	rule.Position = UDim2.fromScale(0.04, 0.62)
	rule.Size = UDim2.fromScale(0.92, 0.012)
	rule.Parent = bg

	local clip = Instance.new("Frame")
	clip.Name = "TickerClip"
	clip.BackgroundTransparency = 1
	clip.ClipsDescendants = true
	clip.Position = UDim2.fromScale(0, 0.68)
	clip.Size = UDim2.fromScale(1, 0.26)
	clip.Parent = bg

	local strips = {}
	for i = 1, 2 do
		local s = Instance.new("TextLabel")
		s.Name = "Strip" .. i
		s.BackgroundTransparency = 1
		s.AutomaticSize = Enum.AutomaticSize.X
		s.Size = UDim2.fromScale(0, 1)
		s.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
		s.RichText = true
		s.TextColor3 = rgb(225, 228, 235)
		s.TextSize = math.floor(plan.billboard.size.Y * num(BB.PPS, 16) * 0.26 * 0.72)
		s.TextXAlignment = Enum.TextXAlignment.Left
		s.Text = ""
		s.Parent = clip
		strips[i] = s
	end
	board = { host = host, gui = gui, strips = strips, offset = 0, width = 0, lastText = -math.huge, text = "" }
end

-- LOW EFFECTS (UI/Quality): the traffic steps at TRAFFIC.LOW_HZ (Quality is
-- required above, before the build: PRELIVE 2026-10-22)

-- PRELIVE (2026-10-22): LOW EFFECTS switched mid-session: drop the far layer
-- and the traffic, or build them back
local function dropGroup(name: string)
	local g = groups[name]
	if g then
		g:Destroy()
		groups[name] = nil
	end
end
if Quality and Quality.onChanged then
	Quality.onChanged(function(low: boolean)
		if low == lowBuilt then return end
		lowBuilt = low
		if low then
			for name in pairs(LOW_SKIP) do dropGroup(name) end
			dropGroup("traffic")
			table.clear(vehicles)
		else
			task.spawn(function()
				buildBoxes(true)
				if #vehicles == 0 then buildTraffic() end
			end)
		end
		root:SetAttribute("BSLow", low)
	end)
end

local MarketStore: any = nil
task.spawn(function()
	local ok, mod = pcall(function()
		local ui = script.Parent:WaitForChild("UI", 10)
		return require(ui:WaitForChild("MarketStore", 10) :: ModuleScript)
	end)
	if ok then MarketStore = mod end
end)

local function tickerText(): string
	local parts = {}
	for i, a in ipairs(Config.ASSETS or {}) do
		local price = MarketStore and MarketStore.price and MarketStore.price(i)
		local pct = 0
		if price and MarketStore.changePct then pct = MarketStore.changePct(i) or 0 end
		local p = price or a.startPrice or 0
		local up = pct >= 0
		local arrow = if up then "▲" else "▼"
		local col = if up then "#4CC27E" else "#E5584A"
		table.insert(parts, ('%s  %s  <font color="%s">%s %.2f%%</font>'):format(
			string.upper(a.id), string.format("%.2f", p), col, arrow, math.abs(pct)))
	end
	return table.concat(parts, "      ") .. "      "
end

-- ── the step ──────────────────────────────────────────────────────────
local HZ = num(TR.HZ, 30)
local FAR_HZ = num(TR.FAR_HZ, 10)
local FAR = num(TR.FAR, 450)
local MAX_DIST = num(TR.MAX_DIST, 1400)
local traffic = TR.ENABLED ~= false
local acc = 0
local parts: { BasePart } = {}
local cfs: { CFrame } = {}

local function viewLimit(cam: Camera): number
	local vp = cam.ViewportSize
	local aspect = if vp.Y > 0 then vp.X / vp.Y else 16 / 9
	local tv = math.tan(math.rad(cam.FieldOfView / 2))
	local half = math.atan(math.sqrt(tv * tv * (1 + aspect * aspect)))
	return math.cos(math.min(half + math.rad(6), math.pi * 0.49))
end

local function inView(camPos: Vector3, look: Vector3, limit: number, at: Vector3, radius: number): (boolean, number)
	local d = at - camPos
	local dist = d.Magnitude
	if dist < radius + 1 then return true, dist end
	if dist > MAX_DIST then return false, dist end
	-- widen the cone by the thing's own size at that distance
	local widen = math.min(radius / dist, 0.5)
	return d:Dot(look) / dist > limit - widen, dist
end

local LOW_HZ = num(TR.LOW_HZ, 15)
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	local hz = if Quality and Quality.isLow() then math.min(HZ, LOW_HZ) else HZ
	if acc < 1 / hz then return end
	local step = acc
	acc = 0
	local cam = Workspace.CurrentCamera
	if not cam then return end
	local camPos, look = cam.CFrame.Position, cam.CFrame.LookVector
	local limit = viewLimit(cam)
	local now = serverNow()

	if traffic then
		table.clear(parts)
		table.clear(cfs)
		for _, v in ipairs(vehicles) do
			local L = v.lane
			local len = L.x1 - L.x0
			local x = L.x0 + ((v.phase * len + L.dir * L.speed * now) % len)
			local pos = Vector3.new(x, L.y, L.z)
			local seen, dist = inView(camPos, look, limit, pos, 12)
			if seen and (dist <= FAR or now - v.last >= 1 / FAR_HZ) then
				v.last = now
				table.insert(parts, v.root)
				table.insert(cfs, CFrame.new(pos) * laneRot[L] * v.rel)
			end
		end
		if #parts > 0 then
			Workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end

	if board then
		local seen = inView(camPos, look, limit, board.host.Position, 18)
		if seen then
			if now - board.lastText >= num(BB.TEXT_EVERY, 3) then
				board.lastText = now
				local text = tickerText()
				if text ~= board.text then
					board.text = text
					board.strips[1].Text = text
					board.strips[2].Text = text
				end
				board.width = board.strips[1].AbsoluteSize.X
			end
			local w = board.width
			if w > 0 then
				board.offset = (board.offset + num(BB.SCROLL, 40) * step) % w
				local x = -math.floor(board.offset)
				board.strips[1].Position = UDim2.fromOffset(x, 0)
				board.strips[2].Position = UDim2.fromOffset(x + w, 0)
			end
		end
	end
end)

root:SetAttribute("BSLow", lowBuilt) -- PRELIVE (2026-10-22)
root:SetAttribute("BSParts", stats.parts)
root:SetAttribute("BSMeshes", stats.meshes)
root:SetAttribute("BSFallbacks", stats.fallbacks)
root:SetAttribute("BSVehicles", stats.vehicles)
root:SetAttribute("BSTris", plan.counts.tris)
root:SetAttribute("BSGround", ground)
root:SetAttribute("BSKit", kit ~= nil and not kit:GetAttribute("BSMissing"))
root:SetAttribute("BSBuildMs", math.floor((os.clock() - t0) * 1000))
print(("[CityView] %d parts (%d meshes, %d Parts stand-ins), %d vehicles, ~%d tris, ground y %.1f"):format(
	stats.parts, stats.meshes, stats.fallbacks, stats.vehicles, plan.counts.tris, ground))
