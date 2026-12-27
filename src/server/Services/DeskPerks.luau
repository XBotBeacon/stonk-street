--!nonstrict
--[[
	DeskPerks — OCT6 DESK SHOP (2026-10-07). The two clean desk-shop items
	the owner kept, made to do something (MONETIZATION_PROPOSAL §3.1).

	  COFFEE          Terrible Coffee. Consumable. At the next opening bell
	                  (PREP) one is poured: a cup on every trading desk and
	                  every player walks Config.DESK_PERKS.COFFEE.WALK_MULT
	                  faster until the closing bell. Bought twice = two days.
	  SECOND_MONITOR  Permanent for the run. From the next PREP every desk
	                  has a second screen beside the first. The screen part
	                  is named CRT_Screen and carries BS_SecondMonitor, so
	                  client/TerminalUI draws a live chart on it, of the asset
	                  after the one its neighbour shows.

	Both are floor-wide, because the Bank they are bought from is.
	The HUD gets a banner at PREP (MarketEvent, the event banner) and
	Workspace attribute BS_DeskPerks ("COFFEE,SECOND_MONITOR") drives the
	terminal's session title. Everything is cleared at run end (COLLAPSE,
	CASHOUT, LOBBY) and on a new run.

	An extension of Shop (installed by Shop's last lines, guarded): Shop's
	onPhase calls `_perksOnPhase` inside a pcall, so nothing here can break
	the shop.

	WALK SPEED, carefully. Half the game sets WalkSpeed to 0 and back (stunts,
	drills, the arrest). So the boost only touches a humanoid that is at the
	base speed, and the un-boost only touches one that is exactly at the
	boosted speed; anything else belongs to someone else. A few sweeps after
	the bell catch a stunt that restored the boosted value late.

	The props are built from Parts at runtime, placed off each station's
	DSK_Top / CRT_Screen / seat, MEASURED (bounds + a box query), and parked
	in BrokeStreet_Map.BS_DeskPerks, never inside a station (Wardrobe's note
	on station pivots). CanQuery / CanCollide / CanTouch are off.

	Read-outs for tests: shop.perks = { coffee = bool, monitor = bool,
	cups = n, monitors = n, poured = n, log = { ... } }.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Remotes = require(Shared:WaitForChild("Remotes")) :: any

-- PLACEHOLDERS (2026-10-14): the second monitor is the office's Blender
-- CRT (shared/PropMesh); guarded — the Parts monitor stays as the fallback
local PropMesh: any = (function()
	local ok, mod = pcall(function() return require(Shared:WaitForChild("PropMesh", 5) :: ModuleScript) end)
	return if ok then mod else nil
end)()

local FOLDER = "BS_DeskPerks"
local ATTR = "BS_DeskPerks"

local function num(v: any, d: number): number
	local n = tonumber(v)
	return if n then n else d
end

local function tune(id: string): any
	local t = Config.DESK_PERKS
	return (typeof(t) == "table" and typeof(t[id]) == "table") and t[id] or {}
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function baseWalk(): number
	return if StarterPlayer.CharacterWalkSpeed > 0 then StarterPlayer.CharacterWalkSpeed else 16
end

local function boostedWalk(): number
	return baseWalk() * num(tune("COFFEE").WALK_MULT, 1.25)
end

local function stations(): { Model }
	local list = {}
	for _, d in ipairs(Workspace:GetDescendants()) do
		if d:IsA("Model") and d.Name:match("^TraderStation_") then table.insert(list, d) end
	end
	table.sort(list, function(a, b) return a.Name < b.Name end)
	return list
end

local function folder(): Instance
	local map = Workspace:FindFirstChild("BrokeStreet_Map")
	local parent = map or Workspace
	local f = parent:FindFirstChild(FOLDER)
	if not f then
		f = Instance.new("Folder")
		f.Name = FOLDER
		f.Parent = parent
	end
	return f
end

local function part(parent: Instance, name: string, size: Vector3, colour: Color3, cf: CFrame, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	if shape then p.Shape = shape end
	p.Size = size
	p.Color = colour
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.CFrame = cf
	p.Parent = parent
	return p
end

--[[
	A station's frame: the desk top, the first screen, which way the trader
	faces it (f points from the screen toward the seat), the trader's right,
	and the desk's surface height. nil if the station is not a desk.
]]
local function frameOf(st: Model): any?
	local top = st:FindFirstChild("DSK_Top", true)
	local screen = st:FindFirstChild("CRT_Screen", true)
	if not (top and top:IsA("BasePart") and screen and screen:IsA("BasePart")) then return nil end
	local seat: BasePart? = nil
	for _, d in ipairs(st:GetDescendants()) do
		if d:IsA("Seat") or d:IsA("VehicleSeat") then seat = d break end
	end
	local toward = seat and flat(seat.Position - screen.Position) or Vector3.zero
	if toward.Magnitude < 0.1 then toward = flat(top.Position - screen.Position) end
	if toward.Magnitude < 0.1 then return nil end
	local f = toward.Unit
	local right = (-f):Cross(Vector3.yAxis).Unit
	local surface = top.CFrame:PointToWorldSpace(Vector3.new(0, top.Size.Y / 2, 0)).Y
	return { station = st, top = top, screen = screen, f = f, right = right, surface = surface }
end

-- Is `p` over the desk top (in its own space), `margin` in from the edge?
local function onDesk(fr: any, p: Vector3, margin: number): boolean
	local rel = fr.top.CFrame:PointToObjectSpace(p)
	local half = fr.top.Size / 2
	return math.abs(rel.X) <= half.X - margin and math.abs(rel.Z) <= half.Z - margin
end

-- How many solid desk things are inside a box. Our own props and the desk
-- top itself do not count; neither do characters.
local function blockers(cf: CFrame, size: Vector3, fr: any): number
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ex: { Instance } = { fr.top, folder() }
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr.Character then table.insert(ex, plr.Character) end
	end
	params.FilterDescendantsInstances = ex
	local n = 0
	for _, p in ipairs(Workspace:GetPartBoundsInBox(cf, size, params)) do
		if p.Transparency < 0.95 then n += 1 end
	end
	return n
end

-- How far the first monitor reaches to each side of its screen's centre.
local function reach(fr: any): (number, number)
	local st, screen, right = fr.station, fr.screen, fr.right
	local mon = st:FindFirstChild("CRT_Monitor", true)
	local cf, size
	if mon and mon:IsA("Model") then
		cf, size = mon:GetBoundingBox()
	elseif mon and mon:IsA("BasePart") then
		cf, size = mon.CFrame, mon.Size
	else
		cf, size = screen.CFrame, screen.Size
	end
	local lo, hi = 0, 0
	for sx = -1, 1, 2 do
		for sy = -1, 1, 2 do
			for sz = -1, 1, 2 do
				local p = cf:PointToWorldSpace(Vector3.new(sx * size.X / 2, sy * size.Y / 2, sz * size.Z / 2))
				local r = (p - screen.Position):Dot(right)
				lo, hi = math.min(lo, r), math.max(hi, r)
			end
		end
	end
	-- never trust a bounding box that swallowed the desk
	local floor = screen.Size.X / 2
	return math.clamp(-lo, floor, 3), math.clamp(hi, floor, 3)
end

-- ── the second monitor ─────────────────────────────────────────────

-- the bounds of one part in the frame `pv`: (centre, size)
local function partBounds(p: BasePart, pv: CFrame): (Vector3, Vector3)
	local rel = pv:ToObjectSpace(p.CFrame)
	local h = p.Size / 2
	local r, u, l = rel.RightVector, rel.UpVector, rel.LookVector
	local ext = Vector3.new(
		math.abs(r.X) * h.X + math.abs(u.X) * h.Y + math.abs(l.X) * h.Z,
		math.abs(r.Y) * h.X + math.abs(u.Y) * h.Y + math.abs(l.Y) * h.Z,
		math.abs(r.Z) * h.X + math.abs(u.Z) * h.Y + math.abs(l.Z) * h.Z)
	return rel.Position, ext * 2
end

--[[
	PLACEHOLDERS (2026-10-14): the Blender CRT_Monitor, scaled whole to `W`
	across (the panel's width), its pivot on the bottom centre of its front
	face; with its size. nil: no PropLibrary, the Parts monitor shows. Its
	own CRT_Screen is renamed: client/TerminalUI draws on every part of that
	name, and the second monitor's chart belongs on the tagged glass.
]]
local function monitorMesh(W: number): (Model?, Vector3?)
	if not PropMesh then return nil, nil end
	local ok, mesh = pcall(PropMesh.clone, "CRT_Monitor")
	if not (ok and mesh) then return nil, nil end
	local _, have = PropMesh.localBounds(mesh)
	PropMesh.scale(mesh, W / math.max(have.X, 1e-4))
	local c, size = PropMesh.localBounds(mesh)
	mesh.WorldPivot = mesh:GetPivot() * CFrame.new(c.X, c.Y - size.Y / 2, c.Z - size.Z / 2)
	local scr = PropMesh.part(mesh, "CRT_Screen")
	if scr then scr.Name = "BS2_MeshScreen" end
	mesh.Name = "BS2_Mesh"
	return mesh, size
end

local function buildMonitor(fr: any, index: number): (Model?, string?)
	local T = tune("SECOND_MONITOR")
	local W, H, D = num(T.WIDTH, 2.5), num(T.HEIGHT, 1.75), num(T.DEPTH, 0.18)
	local gap = num(T.GAP, 0.3)
	local leftReach, rightReach = reach(fr)
	local first = if T.SIDE == "right" then 1 else -1
	local screen = fr.screen
	local mesh, msize = monitorMesh(W)

	-- measured, not assumed: try both sides, keep the emptier one that is
	-- over the desk
	local best, bestScore = nil, math.huge
	for _, side in ipairs({ first, -first }) do
		local lateral = (if side < 0 then leftReach else rightReach) + gap + W / 2
		local pos = screen.Position + fr.right * side * lateral
		local bottom = pos.Y - H / 2
		if bottom < fr.surface + 0.3 then pos += Vector3.new(0, fr.surface + 0.3 - bottom, 0) end
		local viewer = screen.Position + fr.f * num(T.TOE_IN_DIST, 5)
		local look = flat(viewer - pos)
		if look.Magnitude < 0.1 then look = fr.f end
		local cf = CFrame.lookAt(pos, pos + look.Unit)
		local footing = Vector3.new(pos.X, fr.surface, pos.Z)
		local score
		if mesh and msize then
			-- the CRT stands on the desk, its face where the panel's was,
			-- and runs back from there: measure that box instead
			local base = CFrame.new(footing) * cf.Rotation * CFrame.new(0, 0, -D / 2)
			score = blockers(base * CFrame.new(0, msize.Y / 2 + 0.05, msize.Z / 2),
				Vector3.new(msize.X, msize.Y - 0.1, msize.Z + 0.2), fr)
			if not onDesk(fr, base:PointToWorldSpace(Vector3.new(0, 0, msize.Z)), 0) then score += 10 end
		else
			score = blockers(cf, Vector3.new(W, H, D + 0.2), fr)
		end
		if not onDesk(fr, footing, 0.2) then score += 100 end
		if score < bestScore then best, bestScore = { cf = cf, side = side }, score end
		if score == 0 then break end
	end
	if not best then
		if mesh then mesh:Destroy() end
		return nil, "no spot"
	end

	local cf: CFrame = best.cf
	local m = Instance.new("Model")
	m.Name = ("BS_SecondMonitor_%d"):format(index)
	m:SetAttribute("Station", fr.station.Name)
	local dark = Color3.fromRGB(28, 31, 38)
	local body = part(m, "BS2_Body", Vector3.new(W, H, D), dark, cf)
	local glass = part(m, "CRT_Screen", Vector3.new(W - 0.22, H - 0.22, 0.04), Color3.fromRGB(14, 18, 26),
		cf * CFrame.new(0, 0, -(D / 2 + 0.021)))
	glass:SetAttribute("BS_SecondMonitor", true)
	local bottomY = (cf.Position.Y - H / 2)
	local neckH = math.max(bottomY - fr.surface, 0.05)
	local neck = part(m, "BS2_Neck", Vector3.new(0.18, neckH + 0.1, 0.12), dark,
		CFrame.new(cf.Position.X, fr.surface + (neckH + 0.1) / 2, cf.Position.Z) * cf.Rotation * CFrame.new(0, 0, D / 2 + 0.02))
	local foot = part(m, "BS2_Foot", Vector3.new(0.9, 0.06, 0.55), dark,
		CFrame.new(cf.Position.X, fr.surface + 0.03, cf.Position.Z) * cf.Rotation * CFrame.new(0, 0, 0.05))
	m.PrimaryPart = body
	if mesh then
		-- PLACEHOLDERS (2026-10-14): the CRT over the panel. BS2_Body stays
		-- as the invisible PrimaryPart (the tests measure it); the tagged
		-- glass moves onto the CRT's own screen, just proud of it
		local base = CFrame.new(cf.Position.X, fr.surface, cf.Position.Z) * cf.Rotation * CFrame.new(0, 0, -D / 2)
		mesh:PivotTo(base)
		mesh.Parent = m
		for _, p in ipairs({ body, neck, foot }) do
			p.Transparency = 1
			p:SetAttribute("BSMeshHost", "CRT_Monitor")
		end
		local scr = PropMesh.part(mesh, "BS2_MeshScreen")
		if scr then
			local c, size = partBounds(scr, base)
			glass.Size = Vector3.new(size.X, size.Y, 0.04)
			glass.CFrame = base * CFrame.new(c.X, c.Y, c.Z - size.Z / 2 - 0.021)
		end
	end
	m.Parent = folder()
	return m, ("%s side %s, %d in the way"):format(fr.station.Name, best.side < 0 and "left" or "right", bestScore)
end

-- ── the coffee ─────────────────────────────────────────────────────

-- Wardrobe's desk slot (Wardrobe.luau SPOT.desk, off DSK_Top): the cup keeps
-- clear of it, since desk cosmetics are CanQuery = false and invisible to
-- the box query.
local WARDROBE_DESK = Vector3.new(2.108, 0.125, 0.913)

local CUP_SPOTS = {
	{ 1.5, 1.3 }, { -1.5, 1.3 }, { 1.9, 0.9 }, { -1.9, 0.9 },
	{ 1.2, 1.7 }, { -1.2, 1.7 }, { 2.4, 1.4 }, { -2.4, 1.4 }, { 0.9, 2.1 }, { -0.9, 2.1 },
}

local function buildCup(fr: any, index: number): Model?
	local base = Vector3.new(fr.screen.Position.X, fr.surface, fr.screen.Position.Z)
	local avoid = fr.top.CFrame:PointToWorldSpace(WARDROBE_DESK)
	local size = Vector3.new(0.45, 0.45, 0.45)
	local pick, fallback = nil, nil
	for _, s in ipairs(CUP_SPOTS) do
		local p = base + fr.right * s[1] + fr.f * s[2]
		if onDesk(fr, p, 0.3) and flat(p - avoid).Magnitude > 0.8 then
			fallback = fallback or p
			if blockers(CFrame.new(p + Vector3.new(0, 0.25, 0)), size, fr) == 0 then
				pick = p
				break
			end
		end
	end
	pick = pick or fallback
	if not pick then return nil end

	local m = Instance.new("Model")
	m.Name = ("BS_DeskCoffee_%d"):format(index)
	m:SetAttribute("Station", fr.station.Name)
	local mugH, mugD = 0.42, 0.32
	local up = CFrame.Angles(0, 0, math.rad(90)) -- a cylinder's axis is X; stand it up
	local yaw = CFrame.lookAt(Vector3.zero, fr.right).Rotation -- the handle on the trader's right
	local at = CFrame.new(pick + Vector3.new(0, mugH / 2, 0)) * yaw
	local mug = part(m, "MUG_Body", Vector3.new(mugH, mugD, mugD), Color3.fromRGB(236, 232, 222), at * up, Enum.PartType.Cylinder)
	part(m, "MUG_Coffee", Vector3.new(0.02, mugD - 0.05, mugD - 0.05), Color3.fromRGB(58, 36, 22),
		at * CFrame.new(0, mugH / 2 - 0.04, 0) * up, Enum.PartType.Cylinder)
	part(m, "MUG_Band", Vector3.new(0.05, mugD + 0.005, mugD + 0.005), Color3.fromRGB(201, 162, 39),
		at * CFrame.new(0, 0.06, 0) * up, Enum.PartType.Cylinder)
	part(m, "MUG_Handle", Vector3.new(0.06, 0.22, 0.1), Color3.fromRGB(236, 232, 222),
		at * CFrame.new(0, 0, -(mugD / 2 + 0.04)))
	m.PrimaryPart = mug
	-- BLENDER 17 (2026-10-16): the diner mug (navy band, drip, yesterday's
	-- ring). The mesh's frame is `at` (upright, handle -Z); the Parts body is
	-- at * up. The MUG_ Parts stay, invisible.
	if PropMesh then
		local ok, mesh = pcall(PropMesh.attach, "TCM_Mug", mug, { ref = "TCM_Body", at = up:Inverse(), anchored = true })
		if ok and mesh then
			for _, p in ipairs(m:GetChildren()) do
				if p:IsA("BasePart") then p.Transparency = 1 end
			end
		end
	end
	m.Parent = folder()
	return m
end

-- ── install ────────────────────────────────────────────────────────

return function(Shop: any)
	function Shop:_perkState(): any
		if not self.perks then
			self.perks = { coffee = false, monitor = false, cups = 0, monitors = 0, poured = 0, log = {}, conns = {}, boosted = {} }
		end
		return self.perks
	end

	function Shop:_perkLog(line: string)
		local s = self:_perkState()
		table.insert(s.log, line)
		while #s.log > 40 do table.remove(s.log, 1) end
	end

	function Shop:_perkAttr()
		local s = self:_perkState()
		local list = {}
		if s.coffee then table.insert(list, "COFFEE") end
		if s.monitor then table.insert(list, "SECOND_MONITOR") end
		Workspace:SetAttribute(ATTR, table.concat(list, ","))
	end

	function Shop:_perkClear(kind: string)
		local f = folder()
		local prefix = if kind == "COFFEE" then "BS_DeskCoffee_" else "BS_SecondMonitor_"
		for _, c in ipairs(f:GetChildren()) do
			if string.sub(c.Name, 1, #prefix) == prefix then c:Destroy() end
		end
	end

	-- one humanoid: base -> boosted, and remembered
	function Shop:_coffeeBoost(hum: Humanoid)
		local s = self:_perkState()
		if math.abs(hum.WalkSpeed - baseWalk()) < 0.01 then
			hum.WalkSpeed = boostedWalk()
			s.boosted[hum] = true
		end
	end

	-- every humanoid exactly at the boosted speed goes back to base
	function Shop:_coffeeSweep(): number
		local s = self:_perkState()
		local n = 0
		local hi, lo = boostedWalk(), baseWalk()
		local seen = {}
		for hum in pairs(s.boosted) do seen[hum] = true end
		for _, plr in ipairs(Players:GetPlayers()) do
			local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
			if hum then seen[hum] = true end
		end
		for hum in pairs(seen) do
			if hum.Parent and math.abs(hum.WalkSpeed - hi) < 0.01 then
				hum.WalkSpeed = lo
				n += 1
			end
		end
		table.clear(s.boosted)
		return n
	end

	function Shop:_coffeeStart()
		local s = self:_perkState()
		s.coffee = true
		s.coffeeToken = (s.coffeeToken or 0) + 1
		self:_perkClear("COFFEE")
		local cups = 0
		for i, st in ipairs(stations()) do
			local fr = frameOf(st)
			local ok, m = pcall(function() return fr and buildCup(fr, i) end)
			if ok and m then cups += 1 elseif not ok then warn("[DeskPerks] cup: " .. tostring(m)) end
		end
		s.cups = cups
		local function onChar(char: Model)
			task.delay(0.5, function()
				if not s.coffee then return end
				local hum = char:FindFirstChildOfClass("Humanoid")
				if hum then self:_coffeeBoost(hum) end
			end)
		end
		for _, plr in ipairs(Players:GetPlayers()) do
			local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
			if hum then self:_coffeeBoost(hum) end
			table.insert(s.conns, plr.CharacterAdded:Connect(onChar))
		end
		table.insert(s.conns, Players.PlayerAdded:Connect(function(plr)
			table.insert(s.conns, plr.CharacterAdded:Connect(onChar))
		end))
		self:_perkLog(("coffee poured: %d cups, walk %.1f"):format(cups, boostedWalk()))
	end

	function Shop:_coffeeEnd()
		local s = self:_perkState()
		if not s.coffee then return end
		s.coffee = false
		for _, c in ipairs(s.conns) do c:Disconnect() end
		table.clear(s.conns)
		local n = self:_coffeeSweep()
		self:_perkClear("COFFEE")
		s.cups = 0
		local token = s.coffeeToken
		for _, secs in ipairs(tune("COFFEE").SWEEP_AFTER or {}) do
			task.delay(num(secs, 5), function()
				if s.coffee or s.coffeeToken ~= token then return end
				self:_coffeeSweep()
			end)
		end
		self:_perkLog(("coffee over: %d walk speeds put back"):format(n))
	end

	function Shop:_monitorStart()
		local s = self:_perkState()
		if s.monitor and s.monitors > 0 then return end
		s.monitor = true
		self:_perkClear("SECOND_MONITOR")
		local n = 0
		for i, st in ipairs(stations()) do
			local fr = frameOf(st)
			local ok, m, how = pcall(function()
				if not fr then return nil, "no frame" end
				return buildMonitor(fr, i)
			end)
			if ok and m then
				n += 1
				self:_perkLog("monitor: " .. tostring(how))
			elseif not ok then
				warn("[DeskPerks] monitor: " .. tostring(m))
			end
		end
		s.monitors = n
		self:_perkLog(("second monitors up: %d"):format(n))
	end

	function Shop:_monitorEnd()
		local s = self:_perkState()
		s.monitor = false
		s.monitors = 0
		self:_perkClear("SECOND_MONITOR")
	end

	function Shop:_perksBanner(coffee: boolean, monitor: boolean)
		if not (coffee or monitor) then return end
		local text, blurb
		local pct = ("%d%%"):format(math.floor((num(tune("COFFEE").WALK_MULT, 1.25) - 1) * 100 + 0.5))
		if coffee and monitor then
			text = "COFFEE AND A SECOND SCREEN ON EVERY DESK"
			blurb = "Everyone walks " .. pct .. " faster today. The coffee tastes like the carpet."
		elseif coffee then
			text = "TERRIBLE COFFEE ON EVERY DESK"
			blurb = "Everyone walks " .. pct .. " faster today. It tastes like the carpet."
		else
			text = "A SECOND SCREEN ON EVERY DESK"
			blurb = "It charts the asset after the one beside it."
		end
		local s = self:_perkState()
		s.lastBanner = text
		local P = Config.PHASE
		task.delay(num(tune("COFFEE").BANNER_DELAY, 1.5), function()
			if self.phase ~= P.PREP and self.phase ~= P.TRADING then return end
			pcall(function()
				Remotes.get("MarketEvent"):FireAllClients({
					phase = "land", id = "DESK_SHOP_PERKS", label = "THE DESK SHOP",
					text = text, blurb = blurb, tint = "up", good = true, tier = 1, source = "THE FIRM",
				})
			end)
		end)
	end

	function Shop:_perksEndRun()
		self:_coffeeEnd()
		self:_monitorEnd()
		self:_perkAttr()
	end

	function Shop:_perksOnPhase(phase: string, payload: any)
		local P = Config.PHASE
		if payload and payload.newRun then
			self:_perksEndRun()
			return
		end
		if phase == P.PREP then
			local coffeeNow, monitorNew = false, false
			if Config.shopItemLive("COFFEE") and self:has("COFFEE") and self:consume("COFFEE") then
				local s = self:_perkState()
				s.poured += 1
				self:_coffeeStart()
				coffeeNow = true
				self:_broadcast({ kind = "poured", itemId = "COFFEE", itemName = "Terrible Coffee" })
			end
			if Config.shopItemLive("SECOND_MONITOR") and self:has("SECOND_MONITOR") then
				local s = self:_perkState()
				monitorNew = not s.monitor
				self:_monitorStart()
			end
			self:_perkAttr()
			self:_perksBanner(coffeeNow, monitorNew)
		elseif phase == P.TRADING then
			-- nothing new: the day was set up at PREP
		elseif phase == P.COLLAPSE or phase == P.CASHOUT or phase == P.LOBBY then
			self:_perksEndRun()
		else
			-- SETTLEMENT / DEBRIEF / SHOP: the coffee is over at the bell
			self:_coffeeEnd()
			self:_perkAttr()
		end
	end

	-- The coffee is poured at the opening bell, never by hand: a "use" would
	-- spend it for nothing.
	local baseUse = Shop.use
	function Shop:use(who: string, itemId: string, params: any)
		if itemId == "COFFEE" then
			return false, "It is poured at the next opening bell.", nil
		end
		return baseUse(self, who, itemId, params)
	end
end
