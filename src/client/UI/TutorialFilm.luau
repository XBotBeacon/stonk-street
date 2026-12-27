--!strict
--[[
	TutorialFilm — the cutscenes around the first-run tutorial.

	The owner, 2026-10-01: when they load in, it is as if the main screen is
	not there; black fades up on THEIR character walking to the computer and
	going into the screen; then the lesson; then it cuts to some stupid event;
	then black, like now.

	So, around UI/Tutorial's lesson:

	  intro    the lift doors open, you walk out (a local copy of your own
	           avatar), across the floor to a desk whose screen faces you;
	           over the shoulder; the camera pushes into the CRT, and the
	           tutorial's terminal takes over from there
	  pullOut  out of the screen, back over your shoulder
	  event    THE INTERNS: the lift dings, six knee-high interns burst out
	           and swarm you, one of them with a pizza on his head; you go
	           over; the pizza lands on you; they leave

	Everything here is LOCAL: the copy of you, the interns, the door slide,
	the camera. Nobody else sees any of it, nothing is sent anywhere, and
	`destroy` puts every door and the camera back. The interns and the pizza
	come from ReplicatedStorage.SetPieceModels.Tutorial, which Main publishes
	once NpcFactory has built them; without them the event falls back to you
	slipping on nothing.

	Movement is a GLIDE, not physics: each body's root is anchored and moved
	along its path every frame while its walk animation plays. A walk you can
	measure, that cannot fall through the floor, trip on a chair or be pushed
	by the real (hidden, anchored) you standing in the office.
]]

local Players = game:GetService("Players")
local PathfindingService = game:GetService("PathfindingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local ANIM_WALK = "rbxassetid://507777826"   -- the R15 defaults SetPieces uses
local ANIM_IDLE = "rbxassetid://507766666"
local WALK_SPEED = 11       -- studs/s: an unhurried first-day walk
local INTERN_SPEED = 19
local INTERNS = 6
local DOOR_SLIDE = 2.45     -- one door's width
local RENDER_NAME = "BS_TutorialCam"

export type Film = {
	ok: boolean,
	destroy: (Film) -> (),
	[string]: any,
}

local Film = {}
Film.__index = Film

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function strip(m: Model)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BaseScript") or d:IsA("ModuleScript") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.LocalTransparencyModifier = 0
		elseif d:IsA("Decal") then
			d.LocalTransparencyModifier = 0
		end
	end
	local hum = m:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	end
end

local function track(m: Model, id: string, looped: boolean): AnimationTrack?
	local hum = m:FindFirstChildOfClass("Humanoid")
	if not hum then return nil end
	local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = hum
	local a = Instance.new("Animation")
	a.AnimationId = id
	local ok, t = pcall(function() return animator:LoadAnimation(a) end)
	if not ok or not t then return nil end
	t.Looped = looped
	return t
end

-- ─────────────────────────────────────────────────────────────────────
function Film.new(): Film
	local self = setmetatable({}, Film) :: any
	self.ok = false
	self.bodies = {} :: { Model }
	self.doors = {} :: { { part: BasePart, cf: CFrame } }
	self.conns = {} :: { RBXScriptConnection }
	self.shot = nil :: ((number) -> (CFrame, number?))?
	self.camera = workspace.CurrentCamera

	local map = workspace:FindFirstChild("BrokeStreet_Map")
	local furn = map and map:FindFirstChild("Furnishings")
	if not furn then return self end

	-- the lift: the doors' midpoint, out onto the floor
	local elv = furn:FindFirstChild("ELV_Elevator")
	local l = elv and elv:FindFirstChild("ELV_DoorL", true) :: BasePart?
	local r = elv and elv:FindFirstChild("ELV_DoorR", true) :: BasePart?
	local mid = if l and r then l.Position:Lerp(r.Position, 0.5) else Vector3.new(0.69, 3.6, 47.67)
	self.doorL, self.doorR = l, r
	self.liftMid = mid

	-- the floor under it
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { map :: Instance }
	local hit = workspace:Raycast(Vector3.new(mid.X, mid.Y + 2, mid.Z - 2.4), Vector3.new(0, -20, 0), params)
	self.floorY = if hit then hit.Position.Y else 0
	self.liftOut = Vector3.new(mid.X, self.floorY, mid.Z - 2.4)
	self.liftIn = Vector3.new(mid.X, self.floorY, mid.Z + 0.6)
	-- just in front of the doors. The lift is a solid block behind them, not a
	-- room (the owner: "I am halfway inside of it and not visible"), so
	-- nobody ever starts or ends inside it: they appear and vanish here.
	self.doorFront = Vector3.new(mid.X, self.floorY, mid.Z - 0.5)

	-- the desk: the nearest whose screen faces the lift, so you walk up to it
	local best, bestD = nil, math.huge
	for _, st in ipairs(furn:GetChildren()) do
		if st:IsA("Model") and st.Name:match("^TraderStation") then
			local scr = st:FindFirstChild("CRT_Screen", true) :: BasePart?
			local seat = (st:FindFirstChildWhichIsA("VehicleSeat", true) or st:FindFirstChildWhichIsA("Seat", true)) :: BasePart?
			if scr and seat then
				local toLift = flat(self.liftOut - scr.Position)
				local facing = flat(seat.Position - scr.Position)
				if facing.Magnitude > 0.1 and toLift:Dot(facing) > 0 then
					local d = toLift.Magnitude
					if d < bestD then best, bestD = { screen = scr, seat = seat }, d end
				end
			end
		end
	end
	if not best then return self end
	self.screen = best.screen
	local out = flat(best.seat.Position - best.screen.Position).Unit   -- from the screen, out into the room
	self.out = out
	local side = out:Cross(Vector3.yAxis).Unit
	self.side = side
	-- BESIDE the chair, not behind it: behind it, your own body and the chair
	-- covered the screen in the shot that is meant to show the screen
	local seatFloor = Vector3.new(best.seat.Position.X, self.floorY, best.seat.Position.Z)
	self.stand = seatFloor + side * 2.4 + out * 0.4
	-- the view of the screen: from the far side of the chair, high, so the
	-- screen is clear of you (to one side of frame) and of the chair (below)
	self.view = seatFloor + out * 3.4 - side * 1.4 + Vector3.new(0, 5.6, 0)

	-- you: a local copy of your own avatar
	local char = Players.LocalPlayer.Character
	if char then
		local was = char.Archivable
		char.Archivable = true
		local okc, c = pcall(function() return char:Clone() end)
		char.Archivable = was
		if okc and c then
			strip(c)
			c.Name = "BS_TutorialYou"
			self.you = c
		end
	end
	if not self.you then return self end
	self.ok = true
	return self
end

-- The camera is ours for the length of the film: bound after Roblox's own
-- camera so nothing overwrites a shot, and handed back by `destroy`.
function Film:start()
	local cam = self.camera
	self.saved = { type = cam.CameraType, subject = cam.CameraSubject, fov = cam.FieldOfView, cf = cam.CFrame }
	cam.CameraType = Enum.CameraType.Scriptable
	local fov = cam.FieldOfView
	RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 1, function(dt)
		local f = self.shot
		if not f then return end
		local cf, want = f(dt)
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = cf
		if want then
			fov += (want - fov) * math.min(dt * 4, 1)
			cam.FieldOfView = fov
		end
	end)
end

-- a shot that eases toward wherever `goal()` says, every frame
function Film:follow(goal: () -> (CFrame, number?), stiffness: number?)
	local cur: CFrame? = nil
	local k = stiffness or 3
	self.shot = function(dt: number)
		local g, fov = goal()
		cur = if cur then (cur :: CFrame):Lerp(g, math.min(dt * k, 1)) else g
		return cur :: CFrame, fov
	end
end

function Film:cut(cf: CFrame, fov: number?)
	self.shot = function() return cf, fov end
end

-- Place a body standing at `at`, facing `toward`, its soles on the floor.
function Film:_place(m: Model, at: Vector3, toward: Vector3)
	local root = m:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then return end
	root.Anchored = true
	if not m.Parent then m.Parent = workspace end
	local dir = flat(toward - at)
	if dir.Magnitude < 0.01 then dir = Vector3.new(0, 0, -1) end
	local function pose(y: number)
		root.CFrame = CFrame.lookAt(Vector3.new(at.X, y, at.Z), Vector3.new(at.X, y, at.Z) + dir.Unit)
	end
	if m:GetAttribute("BS_RootLift") == nil then
		pose(self.floorY + 10)
		-- one step for the joints to put the limbs where the root is
		RunService.Heartbeat:Wait()
		local lo = math.huge
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") and d ~= root and not d:FindFirstAncestorOfClass("Accessory") then
				lo = math.min(lo, d.Position.Y - d.Size.Y / 2)
			end
		end
		local lift = if lo < math.huge then (self.floorY + 10) - lo else 3
		m:SetAttribute("BS_RootLift", lift)
	end
	pose(self.floorY + (m:GetAttribute("BS_RootLift") :: number))
end

-- Glide a body along `pts` at `speed`, walk animation on, turning into the
-- way it is going. Returns when it arrives, or false if `alive()` went false.
function Film:_glide(m: Model, pts: { Vector3 }, speed: number, alive: () -> boolean): boolean
	local root = m:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then return false end
	local lift = (m:GetAttribute("BS_RootLift") :: number?) or 3
	self.walks = self.walks or {}
	local walk = self.walks[m]
	if walk == nil then
		walk = track(m, ANIM_WALK, true)
		self.walks[m] = walk or false
	end
	if walk == false then walk = nil end
	if walk then
		walk:Play(0.15)
		walk:AdjustSpeed(speed / 12)
	end
	local yaw = root.CFrame.LookVector
	for i = 2, #pts do
		local a, b = pts[i - 1], pts[i]
		local seg = flat(b - a)
		local len = seg.Magnitude
		if len > 0.05 then
			local t = 0
			while t < len do
				if not (alive() and m.Parent) then
					if walk then walk:Stop(0.1) end
					return false
				end
				local dt = RunService.Heartbeat:Wait()
				t = math.min(t + speed * dt, len)
				local p = a + seg.Unit * t
				yaw = yaw:Lerp(seg.Unit, math.min(dt * 10, 1))
				local y = self.floorY + lift
				root.CFrame = CFrame.lookAt(Vector3.new(p.X, y, p.Z), Vector3.new(p.X, y, p.Z) + flat(yaw))
			end
		end
	end
	if walk then walk:Stop(0.2) end
	return true
end

-- a walkable route between two floor points; a straight line if the
-- pathfinder will not give one
function Film:_route(from: Vector3, to: Vector3): { Vector3 }
	local ok, pts = pcall(function()
		local path = PathfindingService:CreatePath({ AgentRadius = 1.6, AgentHeight = 5, AgentCanJump = false })
		path:ComputeAsync(from + Vector3.new(0, 1, 0), to + Vector3.new(0, 1, 0))
		if path.Status ~= Enum.PathStatus.Success then return nil end
		local out = {}
		for _, w in ipairs(path:GetWaypoints()) do table.insert(out, w.Position) end
		return out
	end)
	if ok and pts and #pts >= 2 then
		pts[1] = from
		pts[#pts] = to
		return pts
	end
	return { from, to }
end

function Film:_doors(open: boolean, seconds: number)
	for _, d in ipairs({ { self.doorL, 1 }, { self.doorR, -1 } }) do
		local part, sx = d[1] :: BasePart?, d[2] :: number
		if part then
			local rec = nil
			for _, r in ipairs(self.doors) do if r.part == part then rec = r end end
			if not rec then
				rec = { part = part, cf = part.CFrame }
				table.insert(self.doors, rec)
			end
			-- the left door is the +X one (measured); each slides its own width
			local goal = if open then rec.cf * CFrame.new(sx * DOOR_SLIDE, 0, 0) else rec.cf
			TweenService:Create(part, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut),
				{ CFrame = goal }):Play()
		end
	end
end

-- ── the intro: out of the lift, to the desk, into the screen ──
-- `caption(text, sub)` puts the time-of-day line up; `dive()` is called at
-- the moment the camera reaches the glass.
function Film:intro(alive: () -> boolean, caption: (string, string) -> (), dive: (BasePart) -> ()): boolean
	local you = self.you
	local mid = self.liftMid
	-- the opening shot: the lift, from the floor
	local wide = CFrame.lookAt(self.liftOut + Vector3.new(7, 6.5, -13), self.liftOut + Vector3.new(0, 2.5, 0))
	self:cut(wide, 62)
	self:_place(you, self.liftOut, self.stand)
	local idle = track(you, ANIM_IDLE, true)
	if idle then idle:Play() end
	caption("9:29 AM", "Your first day at the firm.")
	task.wait(1.6)
	if not alive() then return false end

	-- out and across, the camera trailing over the shoulder
	local root = you:FindFirstChild("HumanoidRootPart") :: BasePart
	self:follow(function()
		local p = root.Position
		local back = -flat(root.CFrame.LookVector)
		if back.Magnitude < 0.1 then back = Vector3.new(0, 0, 1) end
		local eye = p + back.Unit * 9 + Vector3.new(0, 4.5, 0) + root.CFrame.RightVector * 3
		return CFrame.lookAt(eye, p + Vector3.new(0, 1.2, 0) + flat(root.CFrame.LookVector) * 4), 62
	end, 2.2)
	local route = self:_route(self.liftOut, self.stand)
	if not self:_glide(you, route, WALK_SPEED, alive) then return false end

	-- face the screen, over the shoulder
	self:_place(you, self.stand, self.screen.Position)
	if idle then idle:Play() end
	local scr = self.screen
	local view = self.view
	self:follow(function() return CFrame.lookAt(view, scr.Position), 58 end, 3)
	task.wait(1.1)
	if not alive() then return false end

	-- in, to where the whole monitor fills the middle of the frame (NOT into
	-- the glass: a metre from a CRT is a wall of candles, the owner's
	-- screenshot), then the screen itself grows out into the terminal
	self:follow(function() return self:nearShot(), 44 end, 4.5)
	local give = os.clock() + 1.1
	while alive() and os.clock() < give do
		if (self.camera.CFrame.Position - self:nearShot().Position).Magnitude < 0.12 then break end
		RunService.Heartbeat:Wait()
	end
	if not alive() then return false end
	dive(scr)
	return true
end

-- the monitor, framed whole: square on, a little above the glass
function Film:nearShot(): CFrame
	local scr = self.screen
	-- 3.6 studs at 44 deg: the 2.65-tall case fits, the glass is half the frame
	return CFrame.lookAt(scr.Position + self.out * 3.6 + Vector3.new(0, 0.25, 0), scr.Position)
end

-- hold on the monitor (while the terminal is up, and while it shrinks back)
function Film:holdNear()
	self:cut(self:nearShot(), 44)
end

-- back out from the monitor to the view of the desk
function Film:pullOut()
	local scr = self.screen
	self:cut(self:nearShot(), 44)
	local view = self.view
	self:follow(function() return CFrame.lookAt(view, scr.Position), 62 end, 2.4)
end

-- ── THE INTERNS ──
-- `banner(head, body)` puts the event's banner up. Returns false if skipped.
function Film:event(alive: () -> boolean, banner: (string, string) -> ()): boolean
	local you = self.you
	local root = you:FindFirstChild("HumanoidRootPart") :: BasePart
	-- you turn round at the ding
	task.wait(0.6)
	if not alive() then return false end
	-- the shot: from the desk side, past you, down the floor to the lift
	local side = self.out:Cross(Vector3.yAxis).Unit
	local eye = self.stand - self.out * 1.0 + side * 2.6 + Vector3.new(0, 5.4, 0)
	local look = self.stand + self.out * 14 + Vector3.new(0, 1.5, 0)
	self:follow(function() return CFrame.lookAt(eye, look), 64 end, 2.5)
	self:_place(you, self.stand, self.stand + self.out * 5)
	local idle = track(you, ANIM_IDLE, true)
	if idle then idle:Play() end
	self:_doors(true, 0.6)
	banner("THE INTERNS HAVE BEEN LET OUT", "Nobody let them out.")

	local kit = ReplicatedStorage:FindFirstChild("SetPieceModels")
	kit = kit and kit:FindFirstChild("Tutorial")
	local rigs = {}
	if kit then
		for _, c in ipairs(kit:GetChildren()) do
			if c:IsA("Model") and c.Name:match("^INT_Intern") then table.insert(rigs, c) end
		end
	end
	local rng = Random.new()
	local runners = {}
	if #rigs > 0 then
		for i = 1, INTERNS do
			local m = rigs[(i - 1) % #rigs + 1]:Clone()
			strip(m)
			m.Name = "BS_TutorialIntern"
			table.insert(self.bodies, m)
			self:_place(m, self.doorFront + Vector3.new(rng:NextNumber(-1.2, 1.2), 0, 0), self.stand)
			table.insert(runners, m)
		end
		-- one of them has brought a pizza. Nobody ordered a pizza.
		local box = kit and kit:FindFirstChild("PIZ_PizzaBox")
		if box and runners[1] then
			local b = (box :: Model):Clone()
			b:ScaleTo(b:GetScale() * 0.55)
			for _, d in ipairs(b:GetDescendants()) do
				if d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanQuery = false end
			end
			b.Parent = workspace
			table.insert(self.bodies, b :: any)
			self.pizza = b
			local carrier = runners[1]
			local head = carrier:FindFirstChild("Head") :: BasePart?
			table.insert(self.conns, RunService.Heartbeat:Connect(function()
				if self.pizzaFree or not (head and head.Parent and b.Parent) then return end
				local _, s = b:GetBoundingBox()
				b:PivotTo(CFrame.new(head.Position + Vector3.new(0, head.Size.Y / 2 + s.Y / 2 + 0.02, 0)))
			end))
		end
	end

	-- out they come and round you; the first one, with the pizza, goes
	-- straight at you, and that is the hit
	local hit = false
	for i, m in ipairs(runners) do
		task.spawn(function()
			task.wait((i - 1) * 0.18)
			if i == 1 then
				local route = self:_route(self.liftOut, self.stand + self.out * 0.8)
				table.insert(route, 1, self.doorFront)
				self:_glide(m, route, INTERN_SPEED, alive)
				hit = true
			end
			local pts = { if i == 1 then self.stand + self.out * 0.8 else self.doorFront }
			if i ~= 1 then table.insert(pts, self.liftOut) end
			for _ = 1, 4 do
				local a = rng:NextNumber(0, math.pi * 2)
				local r = rng:NextNumber(2.2, 4.5)
				table.insert(pts, self.stand + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r))
			end
			self:_glide(m, pts, INTERN_SPEED + rng:NextNumber(-2, 2), alive)
		end)
	end
	-- over you go, backwards, the moment he arrives
	local give = os.clock() + (if #runners > 0 then 6 else 1.2)
	while alive() and not hit and os.clock() < give do task.wait() end
	if not alive() then return false end
	if idle then idle:Stop(0.05) end
	local base = root.CFrame
	local lying = CFrame.new(base.Position.X, self.floorY + 0.55, base.Position.Z)
		* (base - base.Position) * CFrame.new(0, 0, 1.2) * CFrame.Angles(math.rad(88), 0, 0)
	local s0 = os.clock()
	while os.clock() - s0 < 0.38 do
		local a = (os.clock() - s0) / 0.38
		root.CFrame = base:Lerp(lying, a * a)
		RunService.Heartbeat:Wait()
	end
	root.CFrame = lying
	-- and the pizza lands on you
	if self.pizza then
		self.pizzaFree = true
		local b = self.pizza :: Model
		local from = b:GetPivot()
		local torso = (you:FindFirstChild("UpperTorso") or you:FindFirstChild("Torso")) :: BasePart?
		local to = CFrame.new((torso and torso.Position or root.Position) + Vector3.new(0, 0.55, 0))
			* CFrame.Angles(0, math.rad(rng:NextNumber(-30, 30)), 0)
		local s1 = os.clock()
		while os.clock() - s1 < 0.45 do
			local a = (os.clock() - s1) / 0.45
			local p = from.Position:Lerp(to.Position, a) + Vector3.new(0, math.sin(a * math.pi) * 2.2, 0)
			b:PivotTo(CFrame.new(p) * from.Rotation:Lerp(to.Rotation, a))
			RunService.Heartbeat:Wait()
		end
		b:PivotTo(to)
	end
	-- the shot: straight down on you, on the floor, with the pizza
	local tp = (root.Position)
	local over = tp + self.out * 3.2 + Vector3.new(0, 8.5, 0)
	self:follow(function() return CFrame.lookAt(over, tp), 58 end, 2.6)
	-- they leave the way they came
	for _, m in ipairs(runners) do
		task.spawn(function()
			local r = m:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not r then return end
			self:_glide(m, { flat(r.Position) + Vector3.new(0, self.floorY, 0), self.liftOut, self.doorFront }, INTERN_SPEED, alive)
			if m.Parent then m:Destroy() end
		end)
	end
	task.wait(2.2)
	self:_doors(false, 0.8)
	return alive()
end

function Film:destroy()
	pcall(function() RunService:UnbindFromRenderStep(RENDER_NAME) end)
	for _, c in ipairs(self.conns) do c:Disconnect() end
	for _, m in ipairs(self.bodies) do
		if m.Parent then m:Destroy() end
	end
	if self.you and self.you.Parent then self.you:Destroy() end
	for _, r in ipairs(self.doors) do
		if r.part.Parent then r.part.CFrame = r.cf end
	end
	local s = self.saved
	if s then
		local cam = self.camera
		cam.FieldOfView = s.fov
		cam.CFrame = s.cf
		cam.CameraType = if s.type == Enum.CameraType.Scriptable then Enum.CameraType.Custom else s.type
		cam.CameraSubject = s.subject
	end
end

return Film
