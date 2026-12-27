--!nonstrict
--[[
	MechanicsVera — the little VERA that actually comes in (owner's playtest,
	2026-10-03, W1). IT'S ME, IT'S VERA was only a face in the corner of the
	terminal; now, while her tips are live, a small smiley yellow sphere
	comes out of the lift and bounces around the floor:

	  wander   little hops along the floor; a wall (anything still there 5
	           studs up) bounces her back the way a ball would; low things
	           (desks, chairs, bins) she hops over; now and then she hops up
	           onto a desk, sits a moment, hops down
	  visit    the moment a player has a tip up she hops across to THAT
	           player's desk, up onto it, and sits there facing them until
	           the tip is followed, ignored or runs out
	  wrong    when anybody's VERA has gone wrong today the sphere's face goes
	           wrong too, the same way the terminal face does (UI/Vera): the
	           yellow sours, the eyes go long, the grin too wide, a tilt, and
	           she shudders when she lands
	  gone     at the bell (not trading) she is removed; nothing to restore

	No banner: a body on the floor. Server-built and server-moved (anchored,
	CFrame each Heartbeat), so every player sees the same VERA. She never
	collides with anything (CanCollide/CanQuery/CanTouch off, BS_Actors), so
	she can never trap or shove a player. Her face is a SurfaceGui on the
	sphere's front, laid out in Scale. Parts now; a Blender VERA is a TODO.

	Reads Mechanics' own state (mech.trading, mech.vera[name].greeted/.tip/
	.wrong) and needs no other wiring: Mechanics creates one in start()
	inside a guarded pcall and calls :remove() from _clearAll.
	Tests read: ball.model, ball.state, ball.target, ball.wrong, ball.log,
	ball.hops, ball.walls, ball.seat (the desk top she is sitting on).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local PathfindingService = game:GetService("PathfindingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ActorCollision = require(Shared.ActorCollision) :: any
-- 2026-10-04: her greeting is the bank's (Config.SOUND_USE.VERA_ARRIVAL)
local SoundBank: any = (function()
	local ok, mod = pcall(function() return require(Shared:WaitForChild("SoundBank", 5) :: ModuleScript) end)
	return if ok and mod then mod else nil
end)()

-- Batch 12 (2026-10-04): the Blender VERA (shared/PropMesh). Guarded: no
-- module or no PropLibrary.VER_Vera and she is the Part + SurfaceGui face.
local PropMesh: any = (function()
	local ok, mod = pcall(function() return require(Shared:WaitForChild("PropMesh", 5) :: ModuleScript) end)
	return if ok then mod else nil
end)()

local YELLOW = Color3.fromRGB(255, 214, 10)
local YELLOW_SOUR = Color3.fromRGB(214, 196, 52)
local FACE_INK = Color3.fromRGB(10, 18, 34)

local SIZE = 2.0          -- studs: a little one
local R = SIZE / 2
local HOP = 3.2           -- studs per wander hop
local HOP_T = 0.42        -- seconds per hop
local HOP_H = 1.3         -- studs high
local HIGH_H = 4.6        -- over a desk
local WALL_AT = 5         -- a ray still blocked this high up is a wall
local FAR = 80            -- never wanders further than this from where she came in

local NAME = "MECH_VeraBall"

-- P3 (2026-10-04): "it just looks like he's walking around". She carries a
-- sign with her name on it (world-scaled: a SurfaceGui on a small placard on
-- a stick, both faces, never a pixel BillboardGui), says "It's me. It's
-- VERA." in a chat bubble when she comes in, and plays MECHANICS.VERA.
-- SONG_ID from her body if the owner has set one (0 = nothing).
local NAVY = Color3.fromRGB(16, 28, 50)
local GOLD = Color3.fromRGB(245, 179, 1)
local WHITE = Color3.fromRGB(245, 245, 242)
local SIGN_W, SIGN_H, SIGN_D = 1.9, 0.72, 0.08
local STICK = 0.9           -- studs of stick from the top of the ball to the sign's bottom

local VeraBall = {}
VeraBall.__index = VeraBall

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function frame(parent: Instance, name: string, size: UDim2, pos: UDim2, colour: Color3?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Size = size
	f.Position = pos
	f.BorderSizePixel = 0
	f.BackgroundColor3 = colour or Color3.new()
	f.BackgroundTransparency = if colour then 0 else 1
	f.Parent = parent
	return f
end

local function round(f: Instance)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = f
end

function VeraBall.new(mech: any)
	local self = setmetatable({}, VeraBall)
	self.mech = mech
	self.model = nil :: Model?
	self.ball = nil :: BasePart?
	self.state = "gone"
	self.target = nil :: string?
	self.wrong = false
	self.seat = nil :: BasePart?
	self.log = {} :: { any }
	self.hops = 0
	self.walls = 0
	self.rng = Random.new()
	self.pos = Vector3.zero
	self.heading = Vector3.new(0, 0, -1)
	self.faceTo = nil :: Vector3?
	self.hop = nil :: any       -- the hop in the air now
	self.restUntil = 0
	self.wanderDesk = 0         -- hops until she visits a random desk
	self.params = RaycastParams.new()
	self.params.CollisionGroup = ActorCollision.ACTORS  -- only what an actor would hit: no players, no actors
	self.params.FilterType = Enum.RaycastFilterType.Exclude
	self.params.RespectCanCollide = true
	self.conn = RunService.Heartbeat:Connect(function(dt)
		local ok, err = pcall(function() self:step(dt) end)
		if not ok and os.clock() - (self._warned or 0) > 2 then
			self._warned = os.clock()
			warn("[VeraBall] " .. tostring(err))
		end
	end)
	return self
end

function VeraBall:_note(what: string, extra: any?)
	table.insert(self.log, { at = os.clock(), what = what, extra = extra })
	if #self.log > 80 then table.remove(self.log, 1) end
end

-- ── the body ──────────────────────────────────────────────────────────
function VeraBall:_build(at: Vector3)
	local m = Instance.new("Model")
	m.Name = NAME
	local b = Instance.new("Part")
	b.Name = "Body"
	b.Shape = Enum.PartType.Ball
	b.Size = Vector3.new(SIZE, SIZE, SIZE)
	b.Color = YELLOW
	b.Material = Enum.Material.SmoothPlastic
	b.TopSurface = Enum.SurfaceType.Smooth
	b.BottomSurface = Enum.SurfaceType.Smooth
	b.Anchored = true
	b.CanCollide = false
	b.CanQuery = false
	b.CanTouch = false
	b.CastShadow = true
	b.CollisionGroup = ActorCollision.ACTORS
	b.CFrame = CFrame.new(at)
	b.Parent = m
	m.PrimaryPart = b

	-- the face: the terminal VERA's, on the sphere's front, all in Scale
	local sg = Instance.new("SurfaceGui")
	sg.Name = "Face"
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 64
	sg.LightInfluence = 0.6
	sg.Parent = b
	local root = frame(sg, "Root", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), nil)
	local eyeL = frame(root, "EyeL", UDim2.fromScale(0.11, 0.17), UDim2.fromScale(0.36, 0.4), FACE_INK)
	local eyeR = frame(root, "EyeR", UDim2.fromScale(0.11, 0.17), UDim2.fromScale(0.64, 0.4), FACE_INK)
	for _, e in ipairs({ eyeL, eyeR }) do
		e.AnchorPoint = Vector2.new(0.5, 0.5)
		round(e)
	end
	local clip = frame(root, "Smile", UDim2.fromScale(0.46, 0.2), UDim2.fromScale(0.5, 0.56), nil)
	clip.AnchorPoint = Vector2.new(0.5, 0)
	clip.ClipsDescendants = true
	local ring = frame(clip, "Ring", UDim2.fromScale(1, 2), UDim2.fromScale(0, -1), nil)
	round(ring)
	local ink = Instance.new("UIStroke")
	ink.Color = FACE_INK
	ink.Thickness = 5
	ink.Parent = ring
	self.face = { gui = sg, root = root, eyes = { eyeL, eyeR }, smile = clip, ink = ink }

	-- Batch 12: the Blender VERA welded over the ball. The Body stays (the
	-- hops, the tests and the chat bubble use it) but goes invisible; her
	-- face is modelled, the normal one and the wrong one, swapped by
	-- _applyWrong. The SurfaceGui face stays as the record of her face (its
	-- frames still change) but is not drawn over the modelled one.
	self.skin = PropMesh and PropMesh.attach("VER_Vera", b, { ref = "VER_Body" })
	if self.skin then
		self.skin.Name = "VeraMesh"
		b.Transparency = 1
		b.CastShadow = false
		sg.Enabled = false
	end

	-- (2026-10-04) No sign: the owner had it removed. She says her name
	-- in a chat bubble as she arrives (V.ARRIVE) instead.
	self.sign, self.stick = nil, nil

	-- her song, if the owner has made one
	local V = self:_cfg()
	local song = tonumber(V.SONG_ID) or 0
	-- SONG_ID is the bank's greeting: played through the bank (trim, volume,
	-- the SFX group) once she is in the room, below
	local bankName = SoundBank and SoundBank.use("VERA_ARRIVAL")
	local bankDef = bankName and SoundBank.def(bankName)
	self.songFromBank = song > 0 and bankDef ~= nil and tonumber(bankDef.id) == song
	if self.songFromBank then
		self.song = nil
	elseif song > 0 then
		local snd = Instance.new("Sound")
		snd.Name = "Song"
		snd.SoundId = "rbxassetid://" .. tostring(math.floor(song))
		snd.Volume = 0.6
		snd.Looped = false
		snd.RollOffMaxDistance = 70
		snd.Parent = b
		self.song = snd
	else
		self.song = nil
	end

	m:SetAttribute("BSVera", true)
	m.Parent = workspace
	self.model, self.ball = m, b
	self.pos = at
	self:_applyWrong(self.wrong, true)
	self:_placeSign(at)
	if self.songFromBank then
		local ok, snd = pcall(SoundBank.play, bankName, b, { name = "Song" })
		self.song = if ok then snd else nil
	elseif self.song then
		pcall(function() self.song:Play() end)
	end
	-- she says who she is, in a chat bubble over her
	self:say(tostring(V.ARRIVE or "It's me. It's Verity."))
end

function VeraBall:_cfg(): any
	local ok, Config = pcall(function() return require(Shared:WaitForChild("Config")) end)
	return (ok and Config and Config.MECHANICS and Config.MECHANICS.VERA) or {}
end

-- A chat bubble over the ball on every screen (the clients call
-- TextChatService:DisplayBubble; Mechanics.client). Kept for the tests.
function VeraBall:say(text: string)
	self.said = self.said or {}
	table.insert(self.said, { text = text, at = os.clock() })
	local remote = self.mech and self.mech.remote
	if remote and self.ball then
		pcall(function() remote:FireAllClients({ kind = "vera_say", part = self.ball, text = text }) end)
	end
	self:_note("say", text)
end

-- the sign stays upright over the ball, turned the way she faces
function VeraBall:_placeSign(at: Vector3)
	if not self.sign or not self.stick then return end
	local look = self.faceTo and flat(self.faceTo - at) or self.heading
	look = if look.Magnitude > 0.05 then look.Unit else Vector3.new(0, 0, -1)
	local base = CFrame.lookAt(at, at + look)
	local top = R
	self.stick.CFrame = base * CFrame.new(0, top + (STICK + SIGN_H * 0.5) / 2, 0)
	self.sign.CFrame = base * CFrame.new(0, top + STICK + SIGN_H / 2, 0)
end

function VeraBall:_applyWrong(on: boolean, force: boolean?)
	if self.wrong == on and not force then return end
	self.wrong = on
	local f = self.face
	if not self.ball or not f then return end
	self.ball.Color = if on then YELLOW_SOUR else YELLOW
	if self.skin then
		local skin = self.skin
		local body = skin:FindFirstChild("VER_Body", true)
		if body then body.Color = self.ball.Color end
		for _, n in ipairs({ "VER_Eyes", "VER_Smile" }) do
			local p = skin:FindFirstChild(n, true)
			if p then p.Transparency = if on then 1 else 0 end
		end
		for _, n in ipairs({ "VER_EyesWrong", "VER_GrinWrong", "VER_TeethWrong" }) do
			local p = skin:FindFirstChild(n, true)
			if p then p.Transparency = if on then 0 else 1 end
		end
	end
	f.root.Rotation = if on then -9 else 0
	for _, e in ipairs(f.eyes) do
		e.Size = if on then UDim2.fromScale(0.07, 0.3) else UDim2.fromScale(0.11, 0.17)
	end
	f.smile.Size = if on then UDim2.fromScale(0.7, 0.26) else UDim2.fromScale(0.46, 0.2)
	f.smile.Position = if on then UDim2.fromScale(0.5, 0.52) else UDim2.fromScale(0.5, 0.56)
	f.ink.Thickness = if on then 6 else 5
	self.model:SetAttribute("Wrong", on)
	if on then self:_note("wrong") end
end

-- ── the world ─────────────────────────────────────────────────────────
function VeraBall:_exclude()
	local ex = {}
	if self.model then table.insert(ex, self.model) end
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then table.insert(ex, p.Character) end
	end
	self.params.FilterDescendantsInstances = ex
end

-- the surface under a point: (y, part)
function VeraBall:_ground(at: Vector3): (number?, BasePart?)
	local r = workspace:Raycast(Vector3.new(at.X, at.Y + 5, at.Z), Vector3.new(0, -25, 0), self.params)
	if r then return r.Position.Y, r.Instance :: BasePart end
	return nil, nil
end

--[[
	2026-10-04 (L2, OPEN_ITEMS B6): she landed on whatever the ray hit first
	(a monitor, a keyboard) and nothing checked the hop's arc, so a hop could
	pass through a desk. Now every hop is checked before she takes it:

	  landing  only on the FLOOR (the level she came in on, within FLOOR_TOL)
	           or on a DSK_Top, and only where her sphere is clear of every
	           other part (no monitor, keyboard, phone, chair)
	  arc      her sphere (CLEAR_R) is overlap-tested along the whole arc,
	           every ARC_STEP studs, against everything solid on the map

	A hop that fails is turned (other headings, a higher arc) or dropped;
	she bobs in place a beat rather than take it.
]]
local FLOOR_TOL = 0.6
local CLEAR_R = R * 0.86      -- sitting on a surface leaves 0.14 under her
local ARC_STEP = 0.4

function VeraBall:_overlapParams(): OverlapParams
	local op = self._op
	if not op then
		op = OverlapParams.new()
		op.FilterType = Enum.RaycastFilterType.Exclude
		self._op = op
	end
	op.FilterDescendantsInstances = self.params.FilterDescendantsInstances
	return op
end

-- the solid things inside her sphere at `c` (not actors, not invisible).
-- Real geometry (a ball probe, GetPartsInPart), not bounding boxes: a trader
-- desk's monitor, fan, phone and calculator boxes cover the whole top, and
-- measured 2026-10-05 not one 2-stud patch was box-clear on any station.
function VeraBall:_blockers(c: Vector3, rad: number?): { BasePart }
	local out = {}
	local probe = self._probe
	if not probe then
		probe = Instance.new("Part")
		probe.Name = "VeraProbe"
		probe.Shape = Enum.PartType.Ball
		probe.Anchored = true
		probe.CanCollide = false
		probe.CanTouch = false
		probe.CanQuery = false
		self._probe = probe
	end
	local r = rad or CLEAR_R
	if probe.Size.X ~= r * 2 then probe.Size = Vector3.one * (r * 2) end
	probe.CFrame = CFrame.new(c)
	for _, p in ipairs(workspace:GetPartsInPart(probe, self:_overlapParams())) do
		if p.Transparency < 0.95 and p.CollisionGroup ~= ActorCollision.ACTORS
			and not p:FindFirstAncestorOfClass("Tool") then
			table.insert(out, p)
		end
	end
	return out
end

function VeraBall:_floorY(): number
	return if self.home then self.home.Y - R else 0
end

-- may she land with her centre at `c`, sitting on `on`?
function VeraBall:landOk(c: Vector3, on: BasePart?): (boolean, string?)
	if not on then return false, "nothing under" end
	local onFloor = math.abs((c.Y - R) - self:_floorY()) <= FLOOR_TOL
	if not onFloor and on.Name ~= "DSK_Top" then return false, "not floor or desk: " .. on.Name end
	local hits = self:_blockers(c)
	if #hits > 0 then return false, "occupied: " .. hits[1].Name end
	return true, nil
end

-- the arc a hop takes: from:Lerp(to, a) + up * sin(a pi) * h
local function arcAt(from: Vector3, to: Vector3, h: number, a: number): Vector3
	return from:Lerp(to, a) + Vector3.new(0, math.sin(a * math.pi) * h, 0)
end
VeraBall.arcAt = arcAt

function VeraBall:arcClear(from: Vector3, to: Vector3, h: number): (boolean, string?)
	local len = (to - from).Magnitude + 2 * h
	local n = math.max(math.ceil(len / ARC_STEP), 6)
	for i = 1, n - 1 do
		local hits = self:_blockers(arcAt(from, to, h, i / n))
		if #hits > 0 then return false, hits[1].Name end
	end
	return true, nil
end

-- try a hop of `dist` along each heading in turn (each at each height);
-- the first that lands well along a clear arc is taken
function VeraBall:_tryHops(dirs: { Vector3 }, dist: number, heights: { number }, secs: number, why: string): boolean
	for _, d in ipairs(dirs) do
		local land = self.pos + d * dist
		local gy, on = self:_ground(land)
		if gy then
			local c = Vector3.new(land.X, gy + R, land.Z)
			if self:landOk(c, on) then
				for _, h in ipairs(heights) do
					if self:arcClear(self.pos, c, h) then
						self.heading = d
						self:_jump(c, h, secs * (if h > HOP_H + 0.1 then 1.5 else 1), why)
						return true
					end
				end
			end
		end
	end
	self.refused = (self.refused or 0) + 1
	return false
end

local function turned(d: Vector3, degs: { number }): { Vector3 }
	local out = {}
	for _, a in ipairs(degs) do
		table.insert(out, CFrame.Angles(0, math.rad(a), 0):VectorToWorldSpace(d))
	end
	return out
end

function VeraBall:_desks(): { BasePart }
	local map = workspace:FindFirstChild("BrokeStreet_Map")
	local furn = map and map:FindFirstChild("Furnishings")
	local out = {}
	if not furn then return out end
	for _, d in ipairs(furn:GetDescendants()) do
		if d:IsA("BasePart") and d.Name == "DSK_Top" then
			local st: Instance = d
			while st.Parent and st.Parent ~= furn do st = st.Parent end
			-- THE SNEEZE has this one upside down
			if not st:GetAttribute("BS_SneezeFlipped") then table.insert(out, d) end
		end
	end
	return out
end

function VeraBall:deskOf(name: string): BasePart?
	local plr = Players:FindFirstChild(name)
	local char = plr and (plr :: Player).Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local best, bd = nil, math.huge
	for _, t in ipairs(self:_desks()) do
		local d = if root then flat(t.Position - root.Position).Magnitude else 0
		if d < bd then best, bd = t, d end
	end
	return best
end

-- a clear patch of a desk top for her to sit on (nothing inside her
-- sphere), nearest the end the player is at; nil when the top has none
function VeraBall:seatOn(top: BasePart, toward: Vector3?): Vector3?
	return self:_seats(top, toward)[1]
end

-- every clear patch of the top, best (nearest `toward`) first
function VeraBall:_seats(top: BasePart, toward: Vector3?): { Vector3 }
	local up = top.Position.Y + top.Size.Y / 2
	local list = {}
	local hx, hz = top.Size.X / 2 - R * 0.9, top.Size.Z / 2 - R * 0.9
	-- every 0.3 studs over the top (a crowded desk has only a corner free)
	local nx, nz = math.max(math.floor(hx * 2 / 0.3), 1), math.max(math.floor(hz * 2 / 0.3), 1)
	for ix = 0, nx do
		for iz = 0, nz do
			local w = top.CFrame:PointToWorldSpace(Vector3.new(-hx + ix * (2 * hx / nx), 0, -hz + iz * (2 * hz / nz)))
			local c = Vector3.new(w.X, up + R, w.Z)
			-- B6 (2026-10-04): a CLEAR patch only; never a monitor or keyboard
			if #self:_blockers(c) == 0 then
				table.insert(list, { c = c, score = if toward then flat(c - toward).Magnitude else 0 })
			end
		end
	end
	table.sort(list, function(a, b) return a.score < b.score end)
	local out = {}
	for _, e in ipairs(list) do table.insert(out, e.c) end
	return out
end

--[[
	B6: how she gets up onto a top: a clear seat, a clear patch of floor just
	past the nearest free edge of the desk (the "approach"), and an arc from
	there to the seat that touches nothing. The front edge usually has the
	chair and the player in the way, so all four edges are tried, nearest
	first. nil when the desk has no way up.
]]
local UP_HEIGHTS = { HIGH_H - 1, HIGH_H, HIGH_H + 1.4, HIGH_H + 2.6 }
function VeraBall:_planSeat(top: BasePart, toward: Vector3?): any?
	local seats = self:_seats(top, toward)
	local hx, hz = top.Size.X / 2, top.Size.Z / 2
	for k = 1, math.min(#seats, 6) do
		local seat = seats[k]
		local lp = top.CFrame:PointToObjectSpace(seat)
		local edges = {
			{ Vector3.new(1, 0, 0), hx - lp.X }, { Vector3.new(-1, 0, 0), hx + lp.X },
			{ Vector3.new(0, 0, 1), hz - lp.Z }, { Vector3.new(0, 0, -1), hz + lp.Z },
		}
		table.sort(edges, function(a, b) return a[2] < b[2] end)
		for _, e in ipairs(edges) do
			local n = flat(top.CFrame:VectorToWorldSpace(e[1]))
			if n.Magnitude > 0.1 then
				for _, out in ipairs({ R + 0.7, R + 1.6 }) do
					local p = seat + n.Unit * (e[2] + out)
					local gy, on = self:_ground(p)
					if gy then
						local c = Vector3.new(p.X, gy + R, p.Z)
						if self:landOk(c, on) then
							for _, h in ipairs(UP_HEIGHTS) do
								if self:arcClear(c, seat, h) then
									return { top = top, seat = seat, approach = c, h = h, at = os.clock() }
								end
							end
						end
					end
				end
			end
		end
	end
	return nil
end

-- ── moving ────────────────────────────────────────────────────────────
function VeraBall:_place(at: Vector3, tilt: number?)
	if not self.ball then return end
	local look = self.faceTo and flat(self.faceTo - at) or self.heading
	look = if look.Magnitude > 0.05 then look.Unit else Vector3.new(0, 0, -1)
	local cf = CFrame.lookAt(at, at + look) * CFrame.Angles(tilt or 0, 0, 0)
	self.ball.CFrame = cf
	self:_placeSign(at)
end

function VeraBall:_jump(to: Vector3, height: number, secs: number, why: string)
	self.hop = { from = self.pos, to = to, h = height, t0 = os.clock(), T = secs, why = why }
end

-- the next wander hop: on, or off a wall, or over something low
function VeraBall:_wanderHop()
	local dir = self.heading
	if self.rng:NextNumber() < 0.25 then
		dir = CFrame.Angles(0, self.rng:NextNumber(-0.7, 0.7), 0):VectorToWorldSpace(dir)
	end
	-- too far from home: turn back towards it
	if self.home and flat(self.pos - self.home).Magnitude > FAR then
		dir = flat(self.home - self.pos).Unit
	end
	local foot = self:_ground(self.pos) or (self.pos.Y - R)
	local low = workspace:Raycast(Vector3.new(self.pos.X, foot + 1, self.pos.Z), dir * (HOP + R), self.params)
	local height = HOP_H
	if low then
		local high = workspace:Raycast(Vector3.new(self.pos.X, foot + WALL_AT, self.pos.Z), dir * (HOP + R), self.params)
		if high then
			-- a wall: bounce off it like a ball
			local n = flat(low.Normal)
			n = if n.Magnitude > 0.05 then n.Unit else -dir
			dir = (dir - 2 * dir:Dot(n) * n)
			dir = if flat(dir).Magnitude > 0.05 then flat(dir).Unit else n
			self.walls += 1
			self:_note("wall", low.Instance.Name)
		else
			height = HIGH_H
		end
	end
	self.heading = dir
	-- B6: the hop is checked (landing, arc); turned or dropped if it fails
	local heights = if height > HOP_H then { HIGH_H, HIGH_H + 1.4 } else { HOP_H, HIGH_H, HIGH_H + 1.4 }
	if not self:_tryHops(turned(dir, { 0, 35, -35, 75, -75, 120, -120, 180 }), HOP, heights, HOP_T, "wander") then
		self.heading = -dir
		self.restUntil = os.clock() + 0.3
	end
end

-- towards a desk top: hop along the floor, then up
--[[
	B6: the way across the floor to a point, round walls and through doors
	(a straight line of hops met the glass side rooms and bounced there for
	good). The path is computed off the Heartbeat (ComputeAsync yields) and
	re-computed every 5 s or for a new goal; nil means "wait a beat".
]]
function VeraBall:_waypoint(goal: Vector3): Vector3?
	local P = self.path
	local fresh = P and (P.goal - goal).Magnitude <= 1 and os.clock() - P.at <= 5
	if not fresh and not self.pathing then
		self.pathing = true
		local from = self.pos
		task.spawn(function()
			local pts = nil
			pcall(function()
				local path = PathfindingService:CreatePath({ AgentRadius = 1.2, AgentHeight = 2.5, AgentCanJump = false, WaypointSpacing = 3 })
				path:ComputeAsync(from - Vector3.new(0, R, 0), goal - Vector3.new(0, R, 0))
				if path.Status == Enum.PathStatus.Success then
					pts = {}
					for _, w in ipairs(path:GetWaypoints()) do table.insert(pts, w.Position) end
				end
			end)
			self.path = { goal = goal, at = os.clock(), pts = pts, i = 1 }
			self.pathing = false
		end)
	end
	P = self.path
	if not P or (P.goal - goal).Magnitude > 1 then return nil end
	if not P.pts then return goal end
	while P.i < #P.pts and flat(P.pts[P.i] - self.pos).Magnitude < 1.5 do P.i += 1 end
	return P.pts[P.i]
end

function VeraBall:_toward(top: BasePart, why: string)
	-- B6: plan the way up once (re-planned every few seconds or for a new desk)
	local toward = self.target and self:_rootOf(self.target) or nil
	local plan = self.plan
	if not plan or plan.top ~= top or os.clock() - plan.at > 6 then
		plan = self:_planSeat(top, toward)
		self.plan = plan
	end
	if not plan then
		-- no clear patch, or no clear way up: she does not go up
		self.refused = (self.refused or 0) + 1
		if why == "desk" then self.goDesk = nil end
		self:_wanderHop()
		return
	end
	local seat = plan.seat
	-- close enough: straight up from here if the arc is clear
	local ds = flat(seat - self.pos)
	local atApproach = flat(plan.approach - self.pos).Magnitude <= 0.5
	if ds.Magnitude <= HOP + 1.2 or atApproach then
		for _, h in ipairs(UP_HEIGHTS) do
			if self:arcClear(self.pos, seat, h) then
				self.heading = if ds.Magnitude > 0.05 then ds.Unit else self.heading
				self:_jump(seat, h, HOP_T * 1.4, why .. ":up")
				self.seatPlan = top
				self.plan = nil
				return
			end
		end
	end
	-- otherwise to the approach point, then up from there
	local d = flat(plan.approach - self.pos)
	if atApproach then
		-- at the approach and the arc is no longer clear (something moved)
		self.plan = nil
		self.refused = (self.refused or 0) + 1
		self.restUntil = os.clock() + 0.3
		return
	end
	if d.Magnitude <= HOP + 0.5 then
		local c = plan.approach
		for _, h in ipairs({ HOP_H, HIGH_H, HIGH_H + 1.4 }) do
			if self:arcClear(self.pos, c, h) then
				self.heading = d.Unit
				self:_jump(c, h, HOP_T * (if h > HOP_H + 0.1 then 1.5 else 1), why)
				return
			end
		end
	end
	-- along the floor path to the approach
	local wp = self:_waypoint(plan.approach)
	if not wp then
		self.restUntil = os.clock() + 0.15
		return
	end
	local dw = flat(wp - self.pos)
	if dw.Magnitude < 0.2 then dw = d end
	local foot = self:_ground(self.pos) or (self.pos.Y - R)
	local low = workspace:Raycast(Vector3.new(self.pos.X, foot + 1, self.pos.Z), dw.Unit * (HOP + R), self.params)
	local heights = if low then { HIGH_H, HIGH_H + 1.4 } else { HOP_H, HIGH_H, HIGH_H + 1.4 }
	if not self:_tryHops(turned(dw.Unit, { 0, 25, -25, 55, -55, 100, -100 }), math.min(HOP, math.max(dw.Magnitude, 1)), heights, HOP_T, why) then
		self.plan = nil
		self.path = nil
		self.restUntil = os.clock() + 0.3
	end
end

-- hop down off the desk she sits on, to the side away from its centre
function VeraBall:_hopDown()
	local top = self.seat
	if not top then return end
	local off = flat(self.pos - top.Position)
	off = if off.Magnitude > 0.1 then off.Unit else top.CFrame.RightVector
	-- B6: off the side, onto clear floor, along a clear arc
	local dist = math.max(top.Size.X, top.Size.Z) / 2 + 1.5
	local dirs = turned(off, { 0, 40, -40, 90, -90, 140, -140, 180 })
	if self:_tryHops(dirs, dist, { HOP_H, HOP_H + 1.2, HIGH_H }, HOP_T * 1.3, "down")
		or self:_tryHops(dirs, dist + 1.5, { HOP_H, HOP_H + 1.2, HIGH_H }, HOP_T * 1.3, "down") then
		self.seat = nil
	else
		self.restUntil = os.clock() + 0.5   -- nowhere clear to go yet: she sits on
	end
end

function VeraBall:_rootOf(name: string): Vector3?
	local plr = Players:FindFirstChild(name)
	local char = plr and (plr :: Player).Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root and root.Position
end

-- ── what she should be doing, from Mechanics' own state ───────────────
function VeraBall:_wanted(): (boolean, string?, boolean)
	local m = self.mech
	if not m or not m.trading then return false, nil, false end
	local live, who, newest, wrong = false, nil, -math.huge, false
	for name, v in pairs(m.vera or {}) do
		if v.day == m.dayToken and Players:FindFirstChild(name) then
			if v.greeted or v.tip or v.nextTip > 1 then live = true end
			if v.wrong then wrong = true end
			if v.tip and os.clock() <= v.tip.expires and not v.tip.followed then
				live = true
				if v.tip.token > newest then who, newest = name, v.tip.token end
			end
		end
	end
	return live, who, wrong
end

function VeraBall:_spawnAt(): Vector3
	local sp = self.mech and self.mech.setPieces
	local out = sp and sp.liftOut or Vector3.new(0.69, 0, 45.27)
	local gy = self:_ground(Vector3.new(out.X, 2, out.Z)) or 0
	return Vector3.new(out.X, gy + R, out.Z)
end

function VeraBall:step(_dt: number)
	local live, who, wrong = self:_wanted()
	if not live then
		if self.model then self:remove("not live") end
		return
	end
	self:_exclude()
	if not self.model then
		local at = self:_spawnAt()
		self.home = at
		self:_build(at)
		self.state = "wander"
		self.heading = Vector3.new(0, 0, -1)
		local floorC = Vector3.new(3, at.Y, 0)
		if flat(floorC - at).Magnitude > 1 then self.heading = flat(floorC - at).Unit end
		self.wanderDesk = self.rng:NextInteger(4, 8)
		self:_note("in")
	end
	self:_applyWrong(wrong)

	-- a hop in the air
	local h = self.hop
	if h then
		local a = math.clamp((os.clock() - h.t0) / h.T, 0, 1)
		local p = h.from:Lerp(h.to, a) + Vector3.new(0, math.sin(a * math.pi) * h.h, 0)
		self.pos = p
		self:_place(p, -math.sin(a * math.pi) * 0.35)
		if a < 1 then return end
		self.hop = nil
		self.pos = h.to
		self.hops += 1
		-- the landing: a little shudder when she is wrong
		self:_place(h.to, if self.wrong then self.rng:NextNumber(-0.25, 0.25) else 0)
		if self.seatPlan and string.find(h.why, ":up", 1, true) then
			self.seat = self.seatPlan
			self.seatPlan = nil
			self:_note("sat", self.seat:GetFullName())
		end
	end

	-- who she is tipping now
	if who ~= self.target then
		self.target = who
		self.seat = nil
		self.seatPlan = nil
		if who then
			self.state = "visit"
			self:_note("visit", who)
		else
			self.state = "wander"
			self.restUntil = os.clock() + 1.5   -- a beat on the desk before she hops off
		end
	end

	if self.state == "visit" and self.target then
		local root = self:_rootOf(self.target)
		self.faceTo = root
		if self.seat and self.seat.Parent then
			-- sitting: a small bounce in place, facing them
			local bob = math.abs(math.sin(os.clock() * 5)) * 0.25
			self:_place(self.pos + Vector3.new(0, bob, 0), 0)
			return
		end
		local top = self:deskOf(self.target)
		if top then self:_toward(top, "visit") end
		return
	end

	-- wandering
	self.faceTo = nil
	if os.clock() < self.restUntil then
		local bob = math.abs(math.sin(os.clock() * 4)) * 0.2
		self:_place(self.pos + Vector3.new(0, bob, 0), 0)
		return
	end
	if self.seat then
		self:_hopDown()
		return
	end
	self.wanderDesk -= 1
	if self.wanderDesk <= 0 then
		local desks = self:_desks()
		if #desks > 0 then
			self.goDesk = desks[self.rng:NextInteger(1, #desks)]
			self.wanderDesk = self.rng:NextInteger(5, 10)
		end
	end
	if self.goDesk then
		if self.seatPlan == nil and self.seat == nil then
			self:_toward(self.goDesk, "desk")
			if self.seatPlan then
				self.goDesk = nil
				self.restUntil = os.clock() + HOP_T * 1.4 + self.rng:NextNumber(1.5, 3)
			end
			return
		end
	end
	self:_wanderHop()
end

function VeraBall:remove(why: string?)
	if self.model then
		self.model:Destroy()
		self:_note("gone", why)
	end
	self.model, self.ball, self.face, self.skin = nil, nil, nil, nil
	self.sign, self.stick, self.song = nil, nil, nil
	self.state = "gone"
	self.target, self.seat, self.seatPlan, self.hop, self.goDesk = nil, nil, nil, nil, nil
	self.plan, self.path = nil, nil
	self.wrong = false
end

function VeraBall:destroy()
	self:remove("destroy")
	if self.conn then self.conn:Disconnect() end
end

return VeraBall
