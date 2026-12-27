--!strict
--[[
	SetPieceFX — the colour events that happen to YOUR SCREEN.

	Most of the comedy slate is a thing that walks into the room, and the
	server puts those on the floor. These are not: they are done to the
	player, and only the client can do them.

	  wetFloor    the floor has just been mopped. You slide, everywhere.
	  flood       the pool party: the floor is under water in places. You
	              slide, but ONLY while you are standing over the water.
	  lightsOut   the office lights cut. The terminals still work.
	  lowGravity  the building has lost some of its gravity for a while.
	  clearFx     the closing bell: every one of the above ends now.
	  (trousers is NOT here — it is a change to a character, which is the
	   server's to make, so it lives in SetPieces.)

	WHAT THIS FILE WILL NOT DO. None of these may touch a price, an order, the
	bank, or the terminal. You can still trade through every one of them — the
	joke is that the room is difficult, never that the game is. QUAALUDE HOUR
	is specced the same way and for the same reason (HANDOFF_EVENTS §6.3):
	display lags, prices stay honest.

	EVERY EFFECT RESTORES FROM A SAVED VALUE, not from a constant. Writing
	Lighting.Brightness back to "1" because that is what it looked like is how
	one lane's temporary effect permanently changes another lane's setting.
	Each effect captures what it found, and a second event landing while the
	first is still running never captures the already-modified value — see the
	`active` guards and `savedGravity`.
]]

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)

local player = Players.LocalPlayer
local SetPiece = Remotes.get("SetPiece")

-- ── the slide ──────────────────────────────────────────────────────
--[[
	FRICTION DOES NOTHING HERE. Measured 2026-09-29: the first version set
	friction 0.06 / weight 0.2 on every character part, the values landed, and
	the stop from a 16 stud/s walk was 0.14 studs wet and 0.14 studs dry. The
	Humanoid controller drives velocity directly and never consults friction.

	So the puddle is INERTIA instead. The character's horizontal velocity is
	carried from frame to frame and only eased toward what the Humanoid wants,
	at GRIP per second — set before the physics step (so the controller starts
	from the carried velocity rather than braking from scratch) and again
	after it. Steering, jumping and trading are all untouched; you are still
	driving, you just cannot stop or turn on a coin.

	    GRIP   stop from 16 st/s   speed 0.4s after setting off
	    dry          0.14                  16
	    2.5          2.25                   9.4
	    1.5          2.98                   6.3      <- this

	Two sources share the one driver. The mopped floor is slippery EVERYWHERE
	until it dries. The flood is slippery only where there is water: every
	water part the server builds is tagged BS_Water, and each frame your root
	is tested against them (horizontally inside the part's footprint, and no
	more than a body's height above it). Off the water you have full grip
	again that same frame — and the carried velocity is kept equal to your
	real one while you are dry, so stepping INTO water starts the slide from
	the speed you arrived at, not from a standstill.

	No PlatformStand, no ragdoll: nothing in this slate takes a player's
	control away (HANDOFF_EVENTS_2 §3).
]]
local GRIP = 1.5
local WATER_TAG = "BS_Water"

local wetUntil = 0
local floodUntil = 0
local slidePre: RBXScriptConnection? = nil
local slidePost: RBXScriptConnection? = nil

-- the water parts, kept in step with the tag rather than re-read per frame
local water: { [BasePart]: boolean } = {}
local function addWater(inst: Instance)
	if inst:IsA("BasePart") then water[inst] = true end
end
for _, inst in ipairs(CollectionService:GetTagged(WATER_TAG)) do addWater(inst) end
CollectionService:GetInstanceAddedSignal(WATER_TAG):Connect(addWater)
CollectionService:GetInstanceRemovedSignal(WATER_TAG):Connect(function(inst)
	water[inst :: BasePart] = nil
end)

-- Is `pos` standing over any water part? A disc (Cylinder, axis vertical)
-- by radius; a sheet by its footprint in its own space.
local function overWater(pos: Vector3): boolean
	for p in pairs(water) do
		if p.Parent then
			local dy = pos.Y - p.Position.Y
			if dy > -1 and dy < 7 then
				if p.Shape == Enum.PartType.Cylinder then
					local r = math.max(p.Size.Y, p.Size.Z) / 2
					local d = Vector3.new(pos.X - p.Position.X, 0, pos.Z - p.Position.Z)
					if d.Magnitude <= r then return true end
				else
					local l = p.CFrame:PointToObjectSpace(pos)
					if math.abs(l.X) <= p.Size.X / 2 and math.abs(l.Z) <= p.Size.Z / 2 then
						return true
					end
				end
			end
		end
	end
	return false
end

local function stopSlide()
	if slidePre then slidePre:Disconnect() slidePre = nil end
	if slidePost then slidePost:Disconnect() slidePost = nil end
end

local function startSlide()
	if slidePre then return end
	local carried = Vector3.zero
	local lastRoot: BasePart? = nil
	local function body(): (BasePart?, Humanoid?)
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		-- a respawned body starts dry: the puddle is not worth dying over
		if root ~= lastRoot then
			carried = Vector3.zero
			lastRoot = root
		end
		-- the menu anchors you and a chair carries you: neither is on the floor
		if not root or not hum or root.Anchored or hum.SeatPart then
			return nil, nil
		end
		return root, hum
	end
	local function slippery(root: BasePart): boolean
		local now = os.clock()
		if now < wetUntil then return true end
		return now < floodUntil and overWater(root.Position)
	end

	slidePre = RunService.PreSimulation:Connect(function()
		local now = os.clock()
		if now >= wetUntil and now >= floodUntil then
			stopSlide()
			return
		end
		local root = body()
		if not root or not slippery(root) then return end
		local v = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(carried.X, v.Y, carried.Z)
	end)
	slidePost = RunService.PostSimulation:Connect(function(dt)
		local root = body()
		if not root then
			carried = Vector3.zero
			return
		end
		local v = root.AssemblyLinearVelocity
		local want = Vector3.new(v.X, 0, v.Z)
		if slippery(root) then
			carried = carried:Lerp(want, 1 - math.exp(-GRIP * dt))
			root.AssemblyLinearVelocity = Vector3.new(carried.X, v.Y, carried.Z)
		else
			carried = want   -- dry: full grip, and ready to slide from here
		end
	end)
end

local function wetFloor(seconds: number)
	wetUntil = math.max(wetUntil, os.clock() + seconds)
	startSlide()
end

local function flood(seconds: number)
	floodUntil = math.max(floodUntil, os.clock() + seconds)
	startSlide()
end

-- ── lights out ─────────────────────────────────────────────────────
--[[
	A ColorCorrectionEffect rather than rewriting Lighting.Brightness and the
	ambients.

	Three reasons. It is one instance to add and remove, so there is nothing to
	restore wrongly. It darkens the NEON ceiling panels too, which a Lighting
	change does not — neon ignores ambient, and an office whose ceiling is still
	glowing has not had its lights go out. And the menu already owns a Lighting
	BlurEffect, so staying out of Lighting's own properties keeps the two lanes
	from overwriting each other.

	The terminals stay readable because they are ScreenGuis and SurfaceGuis,
	which this does dim but not extinguish — you can still trade. That is the
	point of the event.
]]
local lightsActive = false
local lightsToken = 0

local function lightsOff()
	lightsToken += 1
	local cc = Lighting:FindFirstChild("BS_LightsOut")
	if cc then cc:Destroy() end
	lightsActive = false
end

local function lightsOut(seconds: number)
	if lightsActive then return end
	lightsActive = true
	lightsToken += 1
	local mine = lightsToken

	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "BS_LightsOut"
	cc.Brightness = 0
	cc.Contrast = 0
	cc.Saturation = 0
	cc.Parent = Lighting

	local DIP, RISE = 0.45, 0.8
	local function ramp(from: number, to: number, dur: number)
		local t0 = os.clock()
		while os.clock() - t0 < dur do
			if not cc.Parent or lightsToken ~= mine then return end
			local a = (os.clock() - t0) / dur
			cc.Brightness = from + (to - from) * a
			cc.Saturation = -0.75 * (cc.Brightness / -0.82)
			task.wait()
		end
	end

	task.spawn(function()
		ramp(0, -0.82, DIP)
		task.wait(math.max(seconds - DIP - RISE, 0))
		ramp(-0.82, 0, RISE)
		if lightsToken ~= mine then return end
		cc:Destroy()
		lightsActive = false
	end)
end

-- ── low gravity ────────────────────────────────────────────────────
--[[
	workspace.Gravity, on THIS client only. The character is simulated by its
	own client, so a lower local gravity is exactly "you come down slower" for
	you, and every other player sees you float because their replication shows
	where you actually are. Nothing on the server changes.

	Restored from the value it found (savedGravity), never from 196.2. A second
	event while the first is still running extends it and does NOT capture the
	already-lowered value.
]]
local savedGravity: number? = nil
local gravityToken = 0

local function restoreGravity()
	gravityToken += 1
	if savedGravity then
		workspace.Gravity = savedGravity
		savedGravity = nil
	end
end

local function lowGravity(seconds: number, factor: number)
	gravityToken += 1
	local mine = gravityToken
	if savedGravity == nil then savedGravity = workspace.Gravity end
	workspace.Gravity = (savedGravity :: number) * math.clamp(factor, 0.1, 1)
	task.delay(seconds, function()
		if gravityToken == mine then restoreGravity() end
	end)
end

-- ── spooky season (EVENTS BATCH 2026-10-02) ─────────────────────────
--[[
	Halloween a month early: a warm orange, slightly dimmed wash for the
	length of the decorations, eased in and out. Its own effect, so taking it
	away puts the room back exactly; the bell (clearFx) takes it too.
]]
local spookyToken = 0
-- OCT6 F2: deeper (the owner could not tell it had started): a stronger
-- orange and a darker room
local SPOOKY_ON = { TintColor = Color3.fromRGB(255, 196, 140), Brightness = -0.1, Contrast = 0.14, Saturation = -0.05 }
local SPOOKY_OFF = { TintColor = Color3.new(1, 1, 1), Brightness = 0, Contrast = 0, Saturation = 0 }

local function spookyOff()
	spookyToken += 1
	local cc = Lighting:FindFirstChild("BS_Spooky")
	if cc then cc:Destroy() end
end

local function spooky(seconds: number)
	spookyToken += 1
	local mine = spookyToken
	local cc = Lighting:FindFirstChild("BS_Spooky") :: ColorCorrectionEffect?
	if not cc then
		local made = Instance.new("ColorCorrectionEffect")
		made.Name = "BS_Spooky"
		local a: any = made
		for k, v in pairs(SPOOKY_OFF) do a[k] = v end
		made.Parent = Lighting
		cc = made
	end
	TweenService:Create(cc :: any, TweenInfo.new(1.5), SPOOKY_ON):Play()
	task.delay(math.max(seconds, 2), function()
		if spookyToken ~= mine or not cc or not cc.Parent then return end
		local fade = TweenService:Create(cc, TweenInfo.new(1.5), SPOOKY_OFF)
		fade:Play()
		fade.Completed:Connect(function()
			if spookyToken == mine and cc then cc:Destroy() end
		end)
	end)
end

-- ── in ─────────────────────────────────────────────────────────────
SetPiece.OnClientEvent:Connect(function(p)
	if type(p) ~= "table" then return end
	if p.kind == "wetFloor" then
		wetFloor(tonumber(p.seconds) or 20)
	elseif p.kind == "flood" then
		flood(tonumber(p.seconds) or 30)
	elseif p.kind == "lightsOut" then
		lightsOut(tonumber(p.seconds) or 8)
	elseif p.kind == "lowGravity" then
		lowGravity(tonumber(p.seconds) or 14, tonumber(p.factor) or 0.3)
	elseif p.kind == "spooky" then
		spooky(tonumber(p.seconds) or 50)
	elseif p.kind == "clearFx" then
		-- the bell: the day's effects end with the day
		wetUntil, floodUntil = 0, 0
		stopSlide()
		lightsOff()
		restoreGravity()
		spookyOff()
	end
end)
