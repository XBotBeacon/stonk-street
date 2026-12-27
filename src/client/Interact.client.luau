--!strict
--[[
	Interact — the client half of "the funny stuff".

	The server decides WHETHER something happens. This file decides what it
	LOOKS like. That split is the whole architecture: a client here can make
	as much confetti as it likes and it still cannot move a price, seat a
	player, score a basket or add a note to the counter's total.

	Three jobs, in order of how much they matter:

	  1. PROMPTS. Every interactable is found by TAG, never by name. The
	     server runs find-or-build and half the props in the room are
	     placeholders tonight; this file cannot tell and must not care. When
	     the real meshes land, the tag arrives on a different instance and
	     nothing here changes.

	  2. EFFECTS. InteractEffect arrives for everyone, so everyone sees the
	     same burst of money out of the same person's gun. Comedy that only
	     the person doing it can see is not comedy, it is a toy.

	  3. POOLS. Bills and confetti are the only things in this project that
	     can realistically tank a frame, so neither is ever "spawned". Both
	     live in fixed-size rings of ANCHORED, collision-free, query-free
	     parts that are moved by hand at Heartbeat. There is no physics
	     engine involvement and no replication at all: 220 bills cost 220
	     CFrame writes a frame and nothing else, forever, no matter how long
	     four people hold their triggers.

	Why hand-animated instead of real physics: 220 unanchored parts is a
	network and solver bill the game cannot afford, and real bills do not
	behave like rigid bodies anyway — they need drag and a lateral wobble,
	which is four lines of maths and zero solver.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")
local ContextActionService = game:GetService("ContextActionService")
local Workspace = game:GetService("Workspace")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Names = require(Shared.Names)
local Remotes = require(Shared.Remotes)
local Format = require(Shared.Format)
local Defs = require(Shared.InteractDefs)
local Textures = require(Shared.Textures)

local ID = Defs.ID
local FX = Defs.FX
local TUNE = Config.INTERACT
local UI = Config.UI
-- S4: the right key / button / tap for this device
local InputHints = require(script.Parent:WaitForChild("UI"):WaitForChild("InputHints"))

local player = Players.LocalPlayer

-- aimVector() moved to HoopShot.client with the ball (2026-10-11); the ball
-- was its only user.

local InteractRequest = Remotes.get("InteractRequest")
local InteractEffect = Remotes.get("InteractEffect")
local TradeResult = Remotes.get("TradeResult")

-- Local-only visual parts. Created on the client, so nothing in here ever
-- replicates, ever collides, and ever appears in anybody else's Workspace.
local fxRoot = Instance.new("Folder")
fxRoot.Name = "BrokeStreet_LocalFX"
fxRoot.Parent = Workspace

local PARK = CFrame.new(0, -500, 0)

local function request(kind: string, slot: number?, act: string?, extra: { [string]: any }?)
	local payload: { [string]: any } = { kind = kind, slot = slot or 1, act = act or "use" }
	if extra then
		for k, v in pairs(extra) do payload[k] = v end
	end
	InteractRequest:FireServer(payload)
end

-- Every sound in the game is an engine built-in for now (InteractDefs.SOUNDS
-- explains why), and a dead id must never be able to error out a whole
-- effect, so playing one is always best-effort.
local function playAt(where: Instance?, id: string, pitch: number?, volume: number?)
	if not where then return end
	pcall(function()
		local s = Instance.new("Sound")
		s.SoundId = id
		s.PlaybackSpeed = pitch or 1
		s.Volume = volume or 0.5
		s.RollOffMaxDistance = 70
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.Parent = where
		s:Play()
		Debris:AddItem(s, 5)
	end)
end

local function soundHost(at: Vector3): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.one
	p.CFrame = CFrame.new(at)
	p.Parent = fxRoot
	Debris:AddItem(p, 6)
	return p
end

local function biggestPart(root: Instance): BasePart?
	if root:IsA("BasePart") then return root end
	local best, bestVol = nil, -1
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") then
			local v = d.Size.X * d.Size.Y * d.Size.Z
			if v > bestVol then best, bestVol = d, v end
		end
	end
	return best
end

-- ═══════════════════════════════════════════════════════════════════════
-- FLUTTER POOL
-- One driver for bills and confetti. A pool is a fixed ring: asking for a
-- particle when the ring is full RECYCLES the oldest rather than allocating,
-- which is what makes the cap absolute instead of aspirational.
-- ═══════════════════════════════════════════════════════════════════════

type Flake = {
	part: BasePart,
	vel: Vector3,
	spin: Vector3,
	phase: number,
	born: number,
	life: number,
	groundY: number,
	alive: boolean,
	settled: boolean,
	rot: CFrame,
}

type Pool = {
	flakes: { Flake },
	head: number,
	cap: number,
	make: () -> BasePart,
	gravity: number,
	drag: number,
	wobble: number,
	settles: boolean,
	cardLike: boolean,
}

local pools: { Pool } = {}

local function newPool(cap: number, make: () -> BasePart, gravity: number, drag: number, wobble: number,
	settles: boolean, cardLike: boolean?): Pool
	local p: Pool = {
		flakes = table.create(cap),
		head = 0,
		cap = cap,
		make = make,
		gravity = gravity,
		drag = drag,
		wobble = wobble,
		settles = settles,
		cardLike = cardLike == true,
	}
	table.insert(pools, p)
	return p
end

local function emit(pool: Pool, at: Vector3, vel: Vector3, life: number): Flake
	pool.head = (pool.head % pool.cap) + 1
	local f = pool.flakes[pool.head]
	if not f then
		local part = pool.make()
		part.CFrame = PARK
		part.Parent = fxRoot
		f = {
			part = part, vel = Vector3.zero, spin = Vector3.zero, phase = 0,
			born = 0, life = life, groundY = 0, alive = false, settled = false,
			rot = CFrame.new(),
		}
		pool.flakes[pool.head] = f
	end

	-- One raycast per flake, once, at birth: where does this land? Doing it
	-- now rather than per frame is the difference between 25 rays a second
	-- and 5,500. Confetti never settles, so it never pays for one at all.
	if pool.settles then
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		local ignore: { Instance } = { fxRoot }
		if player.Character then table.insert(ignore, player.Character) end
		params.FilterDescendantsInstances = ignore
		local hit = Workspace:Raycast(at, Vector3.new(0, -60, 0), params)
		f.groundY = hit and (hit.Position.Y + 0.03) or 0.03
	else
		f.groundY = -1e6
	end

	f.vel = vel
	f.phase = math.random() * 6.283

	--[[
		THIS is what made the old spray read as flickering grit rather than as
		money, and it is worth being explicit about.

		A bill is 0.72 x 0.02 x 0.32 — the printed faces are its TOP and BOTTOM,
		so its flat normal is its own Y axis. The old code gave every bill a
		uniformly random birth orientation and a uniformly random spin about all
		three axes. A bill rotating about its own Y is a 0.02-stud sliver for the
		whole rotation: invisible. So roughly a third of the spin budget was
		spent making bills disappear, and the random birth orientation meant a
		burst left the muzzle as unrelated specks instead of as a stack coming
		apart.

		Card-like flakes now start broadside — flat, random yaw, slight tilt, so
		the face is toward a camera sitting behind the shooter — and tumble
		mainly about their LONG axis (local X) with a secondary roll about Z.
		The yaw rate is kept small deliberately: it is the axis that hides the
		face, so it is the one that gets the least.
	]]
	if pool.cardLike then
		f.rot = CFrame.Angles(0, math.random() * 6.283, 0)
			* CFrame.Angles((math.random() - 0.5) * 0.7, 0, (math.random() - 0.5) * 0.7)
		local sgn = function() return if math.random() < 0.5 then -1 else 1 end
		f.spin = Vector3.new(
			sgn() * (4.5 + math.random() * 5.0),   -- tumble: the face flashes
			sgn() * (0.5 + math.random() * 1.1),   -- yaw: least, it hides the face
			sgn() * (2.5 + math.random() * 3.5)    -- roll: stops it looking mechanical
		)
	else
		f.spin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 9
		f.rot = CFrame.Angles(math.random() * 6.283, math.random() * 6.283, math.random() * 6.283)
	end
	f.born = os.clock()
	f.life = life
	f.alive = true
	f.settled = false
	f.part.Transparency = 0
	f.part.CFrame = CFrame.new(at) * f.rot
	-- a recycled note forgets whose face it carried (GOLD FLEX, below);
	-- the money gun puts one back if this shot has one
	local faces = f.part:FindFirstChild("BS_Faces")
	if faces then
		for _, g in ipairs(faces:GetChildren()) do
			if g:IsA("SurfaceGui") then g.Enabled = false end
		end
	end
	return f
end

local function stepPools(dt: number, now: number)
	for _, pool in ipairs(pools) do
		for _, f in ipairs(pool.flakes) do
			if not f.alive then continue end
			local age = now - f.born
			if age >= f.life then
				f.alive = false
				f.part.Transparency = 1
				f.part.CFrame = PARK
				continue
			end

			-- An airborne flake used to vanish on its last frame. At the money
			-- gun's fire rate the pool recycles well before a bill has landed,
			-- so that blink was happening constantly and mid-air.
			local left = f.life - age
			if left < 0.7 then
				f.part.Transparency = 1 - left / 0.7
			elseif f.part.Transparency ~= 0 then
				f.part.Transparency = 0
			end

			if f.settled then
				-- lying on the floor; the fade above already runs it out
				continue
			end

			f.vel = f.vel + Vector3.new(0, -pool.gravity * dt, 0)
			f.vel = f.vel * math.max(0, 1 - pool.drag * dt)
			-- the lateral wobble IS the flutter; without it a bill reads as a
			-- falling brick and the whole effect dies
			local w = pool.wobble
			local sway = Vector3.new(
				math.sin(now * 7.1 + f.phase) * w,
				0,
				math.cos(now * 6.3 + f.phase) * w
			)
			local pos = f.part.Position + (f.vel + sway) * dt

			if pool.settles and pos.Y <= f.groundY then
				f.settled = true
				-- flat on the floor, random yaw: a pile, not a stack
				f.part.CFrame = CFrame.new(pos.X, f.groundY, pos.Z)
					* CFrame.Angles(0, math.random() * 6.283, 0)
			else
				f.rot = f.rot * CFrame.Angles(f.spin.X * dt, f.spin.Y * dt, f.spin.Z * dt)
				f.part.CFrame = CFrame.new(pos) * f.rot
			end
		end
	end
end

-- ── the two pools ──────────────────────────────────────────────────────

-- OCT6 OWNER: Config.MONEY_GUN_NOTE (ConfigLate), read once, with defaults
local NOTE = (function()
	local n = (Config :: any).MONEY_GUN_NOTE or {}
	return {
		EDGE = if typeof(n.EDGE) == "Color3" then n.EDGE else nil,
		LIFT = math.clamp(tonumber(n.LIFT) or 1, 0.5, 3),
		IMAGE = if typeof(n.IMAGE) == "string" then n.IMAGE else "",
	}
end)()

local function makeBill(): BasePart
	local p = Instance.new("Part")
	p.Name = "BS_Bill"
	p.Size = Defs.SIZE.BILL
	-- OCT6 OWNER: "weird black bars" on the money gun's bills. The body's
	-- only visible part is its 0.02-stud edge, and in money_green that edge
	-- was a dark sliver on every note that tumbled edge-on. Paper now.
	p.Color = NOTE.EDGE or Defs.COLOR.money_green
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	-- The note artwork is uploaded, so the money gun fires actual currency
	-- rather than green rectangles. `Note` is the LOOSE note: no printed
	-- strap, because these are single bills in the air. The strapped version
	-- (Textures.NoteBundle) is for static bricks only.
	for _, face in ipairs({ Enum.NormalId.Top, Enum.NormalId.Bottom }) do
		local d = Instance.new("Decal")
		-- OCT6 OWNER: the bar-free art once it is uploaded (NOTE.IMAGE), and
		-- a brightness lift so the ink title bar of the current art and the
		-- note's unlit underside stop reading as black (Color3 above 1
		-- brightens a Decal)
		d.Texture = if NOTE.IMAGE ~= "" then NOTE.IMAGE else Textures.Note
		d.Color3 = Color3.new(NOTE.LIFT, NOTE.LIFT, NOTE.LIFT)
		d.Face = face
		d.Parent = p
	end
	return p
end

local function makeConfetti(): BasePart
	local p = Instance.new("Part")
	p.Name = "BS_Confetti"
	p.Size = Defs.SIZE.CONFETTI
	p.Color = Defs.COLOR.white
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	return p
end

--[[
	GOLD FLEX KIT (L3a, 2026-10-04): "the notes it fires carry your face".
	A shooter whose Player has BSGoldFlex (set by Services/Passes while the
	pass is owned) prints their avatar headshot in an oval on both faces of
	every note, where a banknote keeps its portrait. Built lazily on a pooled
	note the first time it carries a face, then just switched on and off, so
	nobody who never meets a Gold Flex owner pays for 440 SurfaceGuis.
]]
local FACE_PX = tonumber(((Config :: any).PASSES or {}).FACE_PX) or 150

local function faceUrl(userId: number): string
	return ("rbxthumb://type=AvatarHeadShot&id=%d&w=%d&h=%d"):format(userId, FACE_PX, FACE_PX)
end

local function setBillFace(bill: BasePart, userId: number?)
	local guis = bill:FindFirstChild("BS_Faces")
	if not userId then
		if guis then
			for _, g in ipairs(guis:GetChildren()) do
				if g:IsA("SurfaceGui") then g.Enabled = false end
			end
		end
		return
	end
	if not guis then
		guis = Instance.new("Folder")
		guis.Name = "BS_Faces"
		for _, face in ipairs({ Enum.NormalId.Top, Enum.NormalId.Bottom }) do
			local g = Instance.new("SurfaceGui")
			g.Name = "Face" .. face.Name
			g.Face = face
			g.Adornee = bill
			g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			g.PixelsPerStud = 200
			g.LightInfluence = 1
			g.Enabled = false
			local oval = Instance.new("ImageLabel")
			oval.Name = "Portrait"
			oval.AnchorPoint = Vector2.new(0.5, 0.5)
			oval.Position = UDim2.fromScale(0.5, 0.5)
			oval.Size = UDim2.fromScale(0.34, 0.8)
			oval.BackgroundColor3 = Color3.fromRGB(214, 222, 196)
			oval.BorderSizePixel = 0
			oval.ScaleType = Enum.ScaleType.Crop
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(0.5, 0)
			c.Parent = oval
			local ring = Instance.new("UIStroke")
			ring.Color = Color3.fromRGB(196, 150, 40)
			ring.Thickness = 2
			ring.Parent = oval
			oval.Parent = g
			g.Parent = guis
		end
		guis.Parent = bill
	end
	local url = faceUrl(userId)
	for _, g in ipairs(guis:GetChildren()) do
		if g:IsA("SurfaceGui") then
			local img = g:FindFirstChild("Portrait") :: ImageLabel?
			if img and img.Image ~= url then img.Image = url end
			g.Enabled = true
		end
	end
end

-- Bills fall at about a seventh of real gravity with heavy drag: that is what
-- makes them hang in the air long enough to be seen.
local billPool = newPool(Defs.CAPS.BILLS, makeBill, 26, 1.7, 2.4, true, true)
local confettiPool = newPool(Defs.CAPS.CONFETTI, makeConfetti, 48, 2.2, 3.1, false)

-- ═══════════════════════════════════════════════════════════════════════
-- GUI HELPERS  (DESIGN_SYSTEM §3: every changing number is monospace)
-- ═══════════════════════════════════════════════════════════════════════

local function label(parent: Instance, size: UDim2, pos: UDim2, font: Enum.Font, colour: Color3): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = size
	t.Position = pos
	t.Font = font
	t.TextColor3 = colour
	--[[
		TextScaled and nothing after it.

		There was a `t.TextWrapped = false` on the next line, and it silently
		switched TextScaled back OFF for every label this helper has ever
		built. Roblox couples the two: setting TextWrapped false after
		TextScaled true clears TextScaled, and this place's default TextSize is
		8. Measured before the fix — the bull plaque read "TIMES RUBBED  0" at
		5.1 screen pixels and the cash counter read "$0" at 4.7.

		You cannot have TextScaled and no wrapping; they are the same switch.
		These labels are short and their boxes are wide, so nothing wraps in
		practice — verified live after the change.

		Third instance of this exact trap in the codebase (the quota board's
		DAY counter was the other). If you are about to type TextWrapped, put
		it BEFORE TextScaled or not at all.
	]]
	t.TextScaled = true
	t.Text = ""
	t.Parent = parent
	return t
end

-- ISSUES.md: LED-sized glyphs in the Code font render hairline. A stroke in
-- the glyph's own colour thickens the strokes without changing the letterform.
local function fatten(t: TextLabel, thickness: number?): TextLabel
	local s = Instance.new("UIStroke")
	s.Color = t.TextColor3
	s.Thickness = thickness or 1.6
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.Parent = t
	t:GetPropertyChangedSignal("TextColor3"):Connect(function() s.Color = t.TextColor3 end)
	return t
end

-- Returns the backing Frame rather than the SurfaceGui: every caller wants
-- somewhere to put labels, and nobody wants to index a child by name.
local function surface(part: BasePart, away: Vector3?, pps: number, maxDist: number): Frame
	local old = part:FindFirstChild("BS_InteractGui")
	if old then old:Destroy() end
	local g = Instance.new("SurfaceGui")
	g.Name = "BS_InteractGui"
	-- Largest OUTWARD-FACING AREA, not direction. See InteractDefs.bestFace
	-- and the "quota board rendered black" entry in ISSUES.md.
	g.Face = Defs.bestFace(part, away)
	-- A SurfaceGui defaults to FixedSize with an 800x600 canvas and IGNORES
	-- PixelsPerStud. Every surface built through here was stretching that
	-- canvas onto its face — 3.75x on the bull plaque, 2.08x on the cash
	-- display, 1.62x on the streak board. See WallDisplays.makeGui.
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = pps
	g.MaxDistance = maxDist
	g.LightInfluence = 0
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.ResetOnSpawn = false
	g.Parent = part

	local bg = Instance.new("Frame")
	bg.Name = "BG"
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = UI.BG
	bg.BorderSizePixel = 0
	bg.Parent = g
	return bg
end

-- ═══════════════════════════════════════════════════════════════════════
-- PROMPTS
-- ═══════════════════════════════════════════════════════════════════════

local promptsByKind: { [string]: { ProximityPrompt } } = {}

local function anchorFor(container: Instance): BasePart?
	local named = container:GetAttribute(Defs.ATTR_PROMPT_PART)
	if typeof(named) == "string" then
		if container:IsA("BasePart") and container.Name == named then return container end
		local found = container:FindFirstChild(named, true)
		if found and found:IsA("BasePart") then return found end
	end
	return biggestPart(container)
end

--[[
	The event props (the coffee tray — Interactables section 10) have no
	row in InteractDefs.PROMPTS: they only exist while an event is live.
	(SELL ME THIS PEN is a pitchman now, and his one prompt is built on the
	server, on him; nothing for it is tagged and nothing here builds it.) The server writes their copy, reach and key onto the instance
	instead, under these five names, and this reads them. Same one-number rule as
	Defs.PROMPTS: the distance drawn here is the distance the server checks,
	because the server wrote it. The names are also in Interactables.luau.
]]
local ATTR_PROMPT_ACTION = "BSPromptAction"
local ATTR_PROMPT_OBJECT = "BSPromptObject"
local ATTR_PROMPT_DIST   = "BSPromptDist"
local ATTR_PROMPT_HOLD   = "BSPromptHold"
local ATTR_PROMPT_KEY    = "BSPromptKey"

local function attributeSpec(container: Instance): Defs.PromptSpec?
	local action = container:GetAttribute(ATTR_PROMPT_ACTION)
	if typeof(action) ~= "string" or action == "" then return nil end
	local object = container:GetAttribute(ATTR_PROMPT_OBJECT)
	-- a key NAME; anything that is not a real KeyCode falls back to E
	local keyName = container:GetAttribute(ATTR_PROMPT_KEY)
	local key: Enum.KeyCode? = nil
	if typeof(keyName) == "string" then
		local ok, k = pcall(function() return (Enum.KeyCode :: any)[keyName] end)
		if ok and typeof(k) == "EnumItem" then key = k end
	end
	return {
		action = action,
		object = typeof(object) == "string" and object or "",
		dist = tonumber(container:GetAttribute(ATTR_PROMPT_DIST)) or 8,
		hold = tonumber(container:GetAttribute(ATTR_PROMPT_HOLD)) or 0,
		key = key,
	}
end

local function buildPrompt(container: Instance, kind: string)
	-- 2026-10-11: the vending machine's one prompt (BROWSE) opens its menu
	-- and is built by Purchases.client with the menu; a second E prompt
	-- here would vend on every press, menu or not.
	if kind == ID.VENDING then return end
	local spec = Defs.PROMPTS[kind] or attributeSpec(container)
	if not spec then
		-- Not a known toy and its copy has not arrived yet. The server sets
		-- the attributes before the tag, so this should never happen; if a
		-- packet ever does reorder them, build when the copy lands rather
		-- than leave a tray on the floor that cannot be taken.
		if not Defs.isKind(kind) then
			container:GetAttributeChangedSignal(ATTR_PROMPT_ACTION):Once(function()
				buildPrompt(container, kind)
			end)
		end
		return
	end
	local anchor = anchorFor(container)
	if not anchor then return end
	if anchor:FindFirstChild("BS_Prompt") then return end

	local p = Instance.new("ProximityPrompt")
	p.Name = "BS_Prompt"
	p.ActionText = spec.action
	p.ObjectText = spec.object
	-- OCT3 lane A: one thing of a known kind may carry its own words (the
	-- vending machine's expired energy drink is still a SNACK)
	if Defs.PROMPTS[kind] then
		local oa, oo = container:GetAttribute(ATTR_PROMPT_ACTION), container:GetAttribute(ATTR_PROMPT_OBJECT)
		if typeof(oa) == "string" and oa ~= "" then p.ActionText = oa end
		if typeof(oo) == "string" and oo ~= "" then p.ObjectText = oo end
	end
	p.MaxActivationDistance = spec.dist
	p.HoldDuration = spec.hold
	p.RequiresLineOfSight = false
	p.KeyboardKeyCode = spec.key or Enum.KeyCode.E
	-- A prompt moved off E for keyboard is moved off X on a pad too, for the
	-- same OnePerButton reason (see EVENT_PROMPTS in Interactables).
	if spec.key and spec.key ~= Enum.KeyCode.E then
		p.GamepadKeyCode = Enum.KeyCode.ButtonY
	end
	p.Parent = anchor
	-- MINI GOLF (2026-10-16): `ownerOnly` names an attribute holding a
	-- Player.Name; only that player sees (and can press) the prompt
	if spec.ownerOnly then
		local attr = spec.ownerOnly
		local function syncOwner()
			p.Enabled = container:GetAttribute(attr) == player.Name
		end
		container:GetAttributeChangedSignal(attr):Connect(syncOwner)
		syncOwner()
	end

	-- (2026-10-21): on her phone, tapping PUTT at a desk green kept sitting
	-- her in the chair. PUTT (and a golf ball's PUTT) win focus: on touch
	-- they always show (OnePerButton would pick ONE prompt of everything in
	-- reach), and PromptStyle hides an overlapping lower ring (the desk's PC /
	-- FLIP) so the tap lands on PUTT. The seat side is Services/Putt's guard.
	if kind == ID.PUTT or kind == ID.GOLF_BALL then
		p:SetAttribute("BSPromptPriority", 10)
		p:SetAttribute("BSTouchAlways", true)
	end

	p.Triggered:Connect(function()
		local slot = tonumber(container:GetAttribute(Defs.ATTR_SLOT)) or 1
		local act = "use"
		if kind == ID.NEWSPAPER then act = "sit" end
		if kind == ID.HOOP then act = "take" end
		if kind == ID.GOLF then act = "take" end -- MINI GOLF (2026-10-16): the rack
		if kind == ID.GOLF_BALL then act = "address" end -- MINI GOLF (2026-10-16): your own ball
		request(kind, slot, act)
	end)

	promptsByKind[kind] = promptsByKind[kind] or {}
	table.insert(promptsByKind[kind], p)

	-- A ringing desk phone (DeskCalls sets BSRinging on the model) is
	-- answered, not slammed: the prompt says so and the handset rattles.
	if kind == ID.PHONE_SLAM then
		local handset = container:FindFirstChild("PHN_Handset", true)
		local rattle: thread? = nil
		local function sync()
			local ringing = container:GetAttribute("BSRinging") == true
			p.ActionText = ringing and "ANSWER THE PHONE" or spec.action
			p.ObjectText = ringing and "INCOMING CALL" or spec.object
			p.HoldDuration = ringing and 0 or spec.hold
			if ringing and handset and handset:IsA("BasePart") and not rattle then
				local home = handset.CFrame
				rattle = task.spawn(function()
					local t = 0
					while container:GetAttribute("BSRinging") == true do
						t += 1
						-- two short buzzes, a pause: a desk phone, not a vibrator
						local on = (t % 8) < 4
						handset.CFrame = on and home * CFrame.Angles(0, 0, math.rad((t % 2 == 0) and 4 or -4)) or home
						task.wait(0.05)
					end
					handset.CFrame = home
					rattle = nil
				end)
			end
		end
		container:GetAttributeChangedSignal("BSRinging"):Connect(sync)
		sync()
	end
end

-- ═══════════════════════════════════════════════════════════════════════
-- 2. CASH COUNTER — the display that really counts
-- ═══════════════════════════════════════════════════════════════════════

type Counter = {
	model: Instance,
	shown: number,        -- what the digits currently read
	startTotal: number,   -- where this bundle started, for the stack animation
	target: number,       -- where the server says it will end
	rate: number,         -- NOTES_PER_SECOND * NOTE_VALUE
	progress: number,     -- 0..1 through the current bundle
	counting: boolean,
	digits: TextLabel?,
	big: TextLabel?,
	caption: TextLabel?,
	bigBack: TextLabel?, -- OCT6 F3b
	bills: BasePart?,
	outBills: BasePart?,
	billsHome: CFrame?,
	outHome: CFrame?,
	riffleAt: number,
	body: BasePart?,
}

local counters: { [number]: Counter } = {}

local function buildCounter(model: Instance)
	local slot = tonumber(model:GetAttribute(Defs.ATTR_SLOT)) or 1
	local body = (model:FindFirstChild("CSH_Body", true) :: BasePart?) or biggestPart(model)
	if not body then return end
	local display = model:FindFirstChild("CSH_Display", true) :: BasePart?

	local c: Counter = {
		model = model, shown = 0, startTotal = 0, target = 0, rate = 0,
		progress = 0, counting = false,
		digits = nil, big = nil, caption = nil,
		bills = model:FindFirstChild("CSH_Bills", true) :: BasePart?,
		outBills = model:FindFirstChild("CSH_OutBills", true) :: BasePart?,
		billsHome = nil, outHome = nil, riffleAt = 0, body = body,
	}
	if c.bills then c.billsHome = c.bills.CFrame end
	if c.outBills then c.outHome = c.outBills.CFrame end

	-- The machine's own readout. Tiny (0.85 x 0.31 studs on the real mesh),
	-- so it runs at a high PixelsPerStud and is only legible at the machine —
	-- which is correct: it is a counting machine, not a scoreboard.
	if display then
		-- The operator side of this machine is the side the keypad is on, and
		-- the display sits on it, so "away from the body" is the right hint.
		local away = display.Position - body.Position
		away = Vector3.new(away.X, 0, away.Z)
		local bg = surface(display, away.Magnitude > 0.05 and away.Unit or nil, 320, 30)
		c.digits = fatten(label(bg, UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), Enum.Font.Code, UI.LED_UP), 1.2)
	end

	-- And the readout the ROOM can see, because the joke is watching somebody
	-- else's number climb.
	-- OCT6 F3b: it was a 7 x 2.4 BillboardGui floating 2.6 studs over the
	-- machine — a dark plate in the air (the owner's screenshot 14). Now it
	-- is a proper customer display ON the machine: a navy screen on a short
	-- chrome stem rising out of the display housing, facing the operator
	-- side, lettered on both faces (gold caption, white count, gold keyline).
	-- Local Parts, so they never replicate; they follow the body if it moves.
	local mount = display or body
	local away = mount.Position - body.Position
	away = Vector3.new(away.X, 0, away.Z)
	away = if away.Magnitude > 0.05 then away.Unit else Vector3.new(0, 0, -1)
	-- face the way the machine's own screen faces (the display sits off to
	-- the right of the body, so "body -> display" is ~60 deg off square)
	if display then
		local n = display.CFrame:VectorToWorldSpace(Vector3.FromNormalId(Defs.bestFace(display, away)))
		n = Vector3.new(n.X, 0, n.Z)
		if n.Magnitude > 0.5 then away = n.Unit end
	end
	local topY = -math.huge
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 1 then
			-- the AABB half-height of a rotated box: sum of |axis.Y| * half
			local cf = d.CFrame
			local hy = math.abs(cf.RightVector.Y) * d.Size.X / 2 + math.abs(cf.UpVector.Y) * d.Size.Y / 2
				+ math.abs(cf.LookVector.Y) * d.Size.Z / 2
			topY = math.max(topY, d.Position.Y + hy)
		end
	end
	if topY == -math.huge then topY = body.Position.Y + body.Size.Y / 2 end
	local PW, PH, PT = 2.7, 1.05, 0.14        -- the screen: width, height, depth
	local base = mount.Position - away * 0.18  -- just behind the display face
	local bottom = topY + 0.3
	local centre = Vector3.new(base.X, bottom + PH / 2, base.Z)
	-- tipped 8 deg down: it sits a little above a standing eye line
	local panelCF = CFrame.lookAt(centre, centre + away) * CFrame.Angles(math.rad(-8), 0, 0)
	local stemLen = math.max(bottom - mount.Position.Y + 0.05, 0.3)
	local function localPart(name: string, size: Vector3, cf: CFrame, colour: Color3, mat: Enum.Material, shape: Enum.PartType?): Part
		local p = Instance.new("Part")
		p.Name = name
		if shape then p.Shape = shape end
		p.Size = size
		p.CFrame = cf
		p.Color = colour
		p.Material = mat
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		return p
	end
	local screen = localPart("BS_CounterScreen", Vector3.new(PW, PH, PT), panelCF, Color3.fromRGB(10, 18, 34), Enum.Material.SmoothPlastic)
	local stem = localPart("BS_CounterStem", Vector3.new(stemLen, 0.12, 0.12),
		CFrame.new(Vector3.new(base.X, bottom - stemLen / 2 + 0.02, base.Z)) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(196, 202, 212), Enum.Material.Metal, Enum.PartType.Cylinder)
	local foot = localPart("BS_CounterCollar", Vector3.new(0.5, 0.08, 0.3), CFrame.new(Vector3.new(base.X, bottom + 0.02, base.Z))
		* CFrame.lookAt(Vector3.zero, away).Rotation, Color3.fromRGB(196, 202, 212), Enum.Material.Metal)
	local rig = Instance.new("Model")
	rig.Name = "BS_CounterBoard"
	screen.Parent, stem.Parent, foot.Parent = rig, rig, rig
	rig.Parent = fxRoot
	local offsets = {}
	for _, p in ipairs({ screen, stem, foot }) do offsets[p] = body.CFrame:ToObjectSpace(p.CFrame) end
	body:GetPropertyChangedSignal("CFrame"):Connect(function()
		for p, off in pairs(offsets) do p.CFrame = body.CFrame * off end
	end)
	model.AncestryChanged:Connect(function(_, parent)
		if parent == nil then rig:Destroy() end
	end)

	local function face(normal: Enum.NormalId): (TextLabel, TextLabel)
		local g = Instance.new("SurfaceGui")
		g.Face = normal
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 100
		g.MaxDistance = 64
		g.LightInfluence = 0
		g.ResetOnSpawn = false
		g.Parent = screen
		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = Color3.fromRGB(14, 24, 44)
		bg.BorderSizePixel = 0
		bg.Parent = g
		local edge = Instance.new("UIStroke")
		edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		edge.Color = UI.ACCENT
		edge.Thickness = 4
		edge.Parent = bg
		local cap = label(bg, UDim2.fromScale(0.9, 0.26), UDim2.fromScale(0.05, 0.08), Enum.Font.GothamBold, UI.ACCENT)
		cap.Text = "COUNTED TODAY"
		local rule = Instance.new("Frame")
		rule.Size = UDim2.fromScale(0.9, 0.025)
		rule.Position = UDim2.fromScale(0.05, 0.37)
		rule.BackgroundColor3 = UI.ACCENT
		rule.BackgroundTransparency = 0.35
		rule.BorderSizePixel = 0
		rule.Parent = bg
		local big = fatten(label(bg, UDim2.fromScale(0.9, 0.5), UDim2.fromScale(0.05, 0.43), Enum.Font.GothamBlack,
			Color3.fromRGB(246, 249, 255)), 1.2)
		return cap, big
	end
	c.caption, c.big = face(Enum.NormalId.Front)
	local _, backBig = face(Enum.NormalId.Back)
	c.bigBack = backBig

	counters[slot] = c

	local function refresh()
		if c.counting then return end
		c.shown = tonumber(model:GetAttribute("BSCountTotal")) or 0
		c.target = c.shown
	end
	model:GetAttributeChangedSignal("BSCountTotal"):Connect(refresh)
	refresh()
end

local function drawCounter(c: Counter)
	-- FAULT HUNT 2026-10-11: drawn every Heartbeat for every counter, idle
	-- ones included (three text writes and a money format each); skip
	-- when the whole-dollar number has not moved
	local whole = math.floor(c.shown)
	if (c :: any).drawn == whole then return end
	;(c :: any).drawn = whole
	local text = Format.money(whole)
	if c.digits then c.digits.Text = text end
	if c.big then c.big.Text = text end
	if c.bigBack then c.bigBack.Text = text end -- OCT6 F3b: the display's back face
end

local function stepCounters(dt: number, now: number)
	for _, c in pairs(counters) do
		if c.counting then
			c.shown = math.min(c.shown + c.rate * dt, c.target)

			local span = c.target - c.startTotal
			c.progress = span > 0 and math.clamp((c.shown - c.startTotal) / span, 0, 1) or 1

			-- the riffle: rapid clicks, pitch varied inside RIFFLE_PITCH so it
			-- sounds like paper moving rather than a metronome
			if now >= c.riffleAt then
				local lo, hi = TUNE.CASH_COUNTER.RIFFLE_PITCH[1], TUNE.CASH_COUNTER.RIFFLE_PITCH[2]
				c.riffleAt = now + 0.075
				playAt(c.body, Defs.SOUNDS.RIFFLE, lo + math.random() * (hi - lo), 0.18)
			end

			-- a couple of notes visibly flicking out of the hopper, so the
			-- machine looks like it is doing the thing the number claims
			if c.bills and math.random() < dt * 9 then
				emit(billPool, c.bills.Position, Vector3.new(
					(math.random() - 0.5) * 2, 1.4, (math.random() - 0.5) * 2), 1.1)
			end

			-- the real stacks move: the hopper drains, the output tray fills.
			-- These are the prop's own CSH_Bills / CSH_OutBills meshes, which
			-- is why it reads as a machine rather than a screen with a number.
			if c.bills and c.billsHome then
				c.bills.CFrame = c.billsHome * CFrame.new(0, -0.32 * c.progress, 0)
			end
			if c.outBills and c.outHome then
				c.outBills.CFrame = c.outHome * CFrame.new(0, 0.26 * c.progress, 0)
			end

			if c.shown >= c.target then
				c.counting = false
			end
		end
		drawCounter(c)
	end
end

-- ═══════════════════════════════════════════════════════════════════════
-- 4. HOOP STREAK BOARD
-- Wide and short, so shallow horizontal bands (DESIGN_SYSTEM §4).
-- ═══════════════════════════════════════════════════════════════════════

--[[
	HOOP v3 (2026-10-15), the owner: "the screen does not say anything next
	to the basketball net". It was BLACK because of the face it was drawn
	on: `surface(face, nil, ...)` let InteractDefs.bestFace guess "out" from
	the board model's pivot, and the mesh board is pivoted at its BOTTOM
	(1.65 under the screen), so "out" came out as UP. BBH_StreakFace is a
	0.02-thick sheet; its Front faces the room, but only 0.12 of that guess,
	under bestFace's 0.2 floor, so the gui went on its TOP edge, a 0.02 stud
	strip nobody can see, and the dark screen mesh showed through. The face
	is now given explicitly: the sheet's own LookVector (the server builds it
	with CFrame.lookAt(screen, screen + outward), the Parts board the same).

	And the board says more, in the menu's navy and gold, big enough to read
	from the three-point line:
	  ON A RUN   the floor's live streak (any make keeps it going; it drops
	             after STREAK_RESET with no make) and whose run it is
	  BEST TODAY the day's best run and who set it (gold: the one gold thing;
	             PREP resets it)
	  YOU        your own run of makes (a miss resets it): each client reads
	             its own player's BSHoopStreak, so everyone sees their own
	  LAST       the last shot by anyone: "37 STUDS · SWISH · NAME"
	All live for everyone: attributes on the board model and the player.
]]
local BOARD_NAVY = Color3.fromRGB(10, 18, 34)
local BOARD_BAND = Color3.fromRGB(16, 28, 50)
local BOARD_LINE = Color3.fromRGB(44, 68, 108)
local BOARD_LABEL = Color3.fromRGB(154, 166, 196) -- grey the label, never the value
local BOARD_GOLD = Color3.fromRGB(242, 193, 78)
local BOARD_DIM = Color3.fromRGB(90, 103, 136)
local BOARD_LUCKY = Font.fromEnum(Enum.Font.LuckiestGuy)
local BOARD_OSWALD = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
local BOARD_MONO = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Bold)

local function boardText(parent: Instance, name: string, face: Font, colour: Color3, pos: UDim2, size: UDim2, align: Enum.TextXAlignment?): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.BorderSizePixel = 0
	t.FontFace = face
	t.TextColor3 = colour
	t.Position = pos
	t.Size = size
	t.TextXAlignment = align or Enum.TextXAlignment.Left
	t.TextYAlignment = Enum.TextYAlignment.Center
	t.RichText = false
	t.TextScaled = true -- (and no TextWrapped after it: see `label` above)
	t.Text = ""
	t.Parent = parent
	return t
end

local boardsBuilt: { [Instance]: TextLabel } = {} -- probes: the board's big number, by model

local function buildStreakBoard(model: Instance)
	local face = (model:FindFirstChild("BBH_StreakFace", true) :: BasePart?)
		or (model:FindFirstChild("BBH_StreakBack", true) :: BasePart?)
		or biggestPart(model)
	if not face then return end

	-- 90, not 48: the board is read from about ten studs, where a stud is ~81
	-- screen pixels, and 48 px/stud undersampled it. PixelsPerStud only started
	-- meaning anything once SizingMode was fixed, so this was never visible.
	-- HOOP v3 (2026-10-15): the face's own front, never a guess (see above)
	local out = if face.Name == "BBH_StreakFace" then face.CFrame.LookVector else nil
	local bg = surface(face, out, 90, 110)
	bg.BackgroundColor3 = BOARD_NAVY
	local gui = bg.Parent :: SurfaceGui
	gui.Brightness = 1.4 -- a lit screen, not a printed sign

	-- the bottom band, and the hairline over it
	local band = Instance.new("Frame")
	band.Name = "Band"
	band.BorderSizePixel = 0
	band.BackgroundColor3 = BOARD_BAND
	band.Position = UDim2.fromScale(0, 0.74)
	band.Size = UDim2.fromScale(1, 0.26)
	band.Parent = bg
	local line = Instance.new("Frame")
	line.Name = "Line"
	line.BorderSizePixel = 0
	line.BackgroundColor3 = BOARD_LINE
	line.Position = UDim2.fromScale(0, 0.74)
	line.Size = UDim2.fromScale(1, 0.012)
	line.Parent = bg
	-- a hairline down the middle of the top half
	local mid = Instance.new("Frame")
	mid.Name = "Mid"
	mid.BorderSizePixel = 0
	mid.BackgroundColor3 = BOARD_LINE
	mid.Position = UDim2.fromScale(0.5, 0.08)
	mid.Size = UDim2.fromScale(0.004, 0.58)
	mid.Parent = bg

	local L, R = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right
	-- left: the floor's run
	boardText(bg, "RunLabel", BOARD_OSWALD, BOARD_LABEL, UDim2.fromScale(0.05, 0.06), UDim2.fromScale(0.4, 0.11)).Text = "ON A RUN"
	local run = boardText(bg, "Run", BOARD_LUCKY, UI.INK, UDim2.fromScale(0.05, 0.18), UDim2.fromScale(0.4, 0.36))
	local runWho = boardText(bg, "RunWho", BOARD_OSWALD, UI.INK, UDim2.fromScale(0.05, 0.56), UDim2.fromScale(0.42, 0.12))
	-- right: today's best
	boardText(bg, "BestLabel", BOARD_OSWALD, BOARD_LABEL, UDim2.fromScale(0.55, 0.06), UDim2.fromScale(0.4, 0.11), R).Text = "BEST TODAY"
	local best = boardText(bg, "Best", BOARD_LUCKY, BOARD_GOLD, UDim2.fromScale(0.55, 0.18), UDim2.fromScale(0.4, 0.36), R)
	local bestWho = boardText(bg, "BestWho", BOARD_OSWALD, UI.INK, UDim2.fromScale(0.53, 0.56), UDim2.fromScale(0.42, 0.12), R)
	-- the band: you, and the last shot (small grey labels over big values)
	boardText(bg, "YouLabel", BOARD_OSWALD, BOARD_LABEL, UDim2.fromScale(0.05, 0.765), UDim2.fromScale(0.12, 0.075)).Text = "YOU"
	local you = boardText(bg, "You", BOARD_MONO, UI.INK, UDim2.fromScale(0.05, 0.845), UDim2.fromScale(0.12, 0.13))
	boardText(bg, "LastLabel", BOARD_OSWALD, BOARD_LABEL, UDim2.fromScale(0.2, 0.765), UDim2.fromScale(0.3, 0.075)).Text = "LAST SHOT"
	local last = boardText(bg, "Last", BOARD_MONO, UI.INK, UDim2.fromScale(0.2, 0.845), UDim2.fromScale(0.76, 0.13))
	for _, t in ipairs({ run, best }) do
		-- the hard navy drop the DAY card has
		local st = Instance.new("UIStroke")
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		st.Color = Color3.fromRGB(4, 8, 18)
		st.Thickness = 2
		st.Transparency = 0.2
		st.Parent = t
	end
	boardsBuilt[model] = run

	local function name(raw: any): string
		local n = tostring(raw or "")
		if n == "" then return "" end
		return Names.upperForUser(n)
	end
	local function redraw()
		local streak = tonumber(model:GetAttribute("BSStreak")) or 0
		local top = tonumber(model:GetAttribute("BSStreakBest")) or 0
		run.Text = tostring(streak)
		run.TextColor3 = if streak > 0 then UI.INK else BOARD_DIM
		local who = name(model:GetAttribute("BSStreakWho"))
		runWho.Text = if streak > 0 and who ~= "" then who else "NOBODY. YET."
		runWho.TextColor3 = if streak > 0 then UI.INK else BOARD_DIM
		best.Text = tostring(top)
		best.TextColor3 = if top > 0 then BOARD_GOLD else BOARD_DIM
		local holder = name(model:GetAttribute("BSStreakBestWho"))
		bestWho.Text = if top > 0 and holder ~= "" then holder else "UP FOR GRABS"
		bestWho.TextColor3 = if top > 0 then UI.INK else BOARD_DIM
		you.Text = tostring(tonumber(player:GetAttribute("BSHoopStreak")) or 0)
		local shot = tostring(model:GetAttribute("BSLastShot") or "")
		local by = name(model:GetAttribute("BSLastWho"))
		last.Text = if shot == "" then "NO SHOTS TODAY" elseif by ~= "" then (shot .. " · " .. by) else shot
		last.TextColor3 = if shot == "" then BOARD_DIM else UI.INK
	end
	for _, a in ipairs({ "BSStreak", "BSStreakBest", "BSStreakWho", "BSStreakBestWho", "BSLastShot", "BSLastWho" }) do
		model:GetAttributeChangedSignal(a):Connect(redraw)
	end
	player:GetAttributeChangedSignal("BSHoopStreak"):Connect(redraw)
	redraw()
end

-- ═══════════════════════════════════════════════════════════════════════
-- 9b. BULL PLAQUE
-- It keeps an honest count of how many times it has done nothing.
-- ═══════════════════════════════════════════════════════════════════════

local function buildBullPlaque(model: Instance)
	local plaque = model:FindFirstChild("BUL_Plaque", true) :: BasePart?
	if not plaque then return end
	local centre = (model:IsA("Model") and model:GetPivot().Position) or plaque.Position
	local away = plaque.Position - centre
	away = Vector3.new(away.X, 0, away.Z)
	local bg = surface(plaque, away.Magnitude > 0.05 and away.Unit or nil, 220, 40)
	local t = fatten(label(bg, UDim2.fromScale(0.94, 0.8), UDim2.fromScale(0.03, 0.1), Enum.Font.Code, UI.ACCENT), 1.2)
	local function redraw()
		t.Text = ("TIMES RUBBED  %d"):format(tonumber(model:GetAttribute("BSRubs")) or 0)
	end
	model:GetAttributeChangedSignal("BSRubs"):Connect(redraw)
	redraw()
end

-- ═══════════════════════════════════════════════════════════════════════
-- 3. NEWSPAPER
-- The text on this page is the same wire the TV and the phone feed read.
-- That is the entire gag: it is a real information channel that happens to
-- be in a toilet stall, so trading off the loo genuinely works.
-- ═══════════════════════════════════════════════════════════════════════

type Paper = {
	model: Model?,
	gui: SurfaceGui?,
	lines: { TextLabel },
	foot: TextLabel?,
	masthead: TextLabel?,
	headlines: { string },
	shown: number,
	page: number,
	live: boolean,
}

local papers: { [number]: Paper } = {}
local myPaperOpen = false
-- how many pages the server is cycling through; it tells us on PAPER_OPEN
local paperPages = 3

local function findNewspaper(userId: number): Model?
	local plr = Players:GetPlayerByUserId(userId)
	local char = plr and plr.Character
	if not char then return nil end
	-- The server welds the paper to the character but parents it to its own
	-- folder, so look for the page welded to this character's root.
	local interactFolder = Workspace:FindFirstChild("BrokeStreet_Interact")
	if not interactFolder then return nil end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp then return nil end
	for _, m in ipairs(interactFolder:GetChildren()) do
		if m:IsA("Model") and m.Name == "NWS_Newspaper" then
			local page = m:FindFirstChild("NWS_Page")
			if page and page:IsA("BasePart") then
				for _, w in ipairs(page:GetChildren()) do
					if w:IsA("WeldConstraint") and (w.Part0 == hrp or w.Part1 == hrp) then
						return m
					end
				end
			end
		end
	end
	return nil
end

local function drawPaper(p: Paper)
	if not p.gui then return end
	local start = (p.page - 1) * p.shown
	for i, line in ipairs(p.lines) do
		local h = p.headlines[start + i]
		line.Text = h or "—"
		line.TextColor3 = h and Color3.fromRGB(28, 30, 34) or Color3.fromRGB(150, 150, 150)
	end
	if p.foot then
		-- S4: R / D-PAD RIGHT / the on-screen PAGE button on touch
		local g = InputHints.glyph("PAPER")
		p.foot.Text = if g ~= ""
			then ("PAGE %d / %d      %s — TURN PAGE"):format(p.page, paperPages, g)
			else ("PAGE %d / %d      TAP PAGE TO TURN"):format(p.page, paperPages)
	end
	if p.masthead then
		p.masthead.Text = p.live and Defs.PAPER_MASTHEAD or (Defs.PAPER_MASTHEAD .. "  ·  NO WIRE")
	end
end

local openPaper
function openPaper(payload: any)
	local userId = payload.userId
	if typeof(userId) ~= "number" then return end
	local model = findNewspaper(userId)
	if not model then
		-- The effect can beat the welded model across the wire. Retry a
		-- handful of times and then give up quietly — a missing paper is a
		-- missing prop, not a reason to spin forever.
		local tries = (tonumber(payload._tries) or 0) + 1
		if tries > 12 then return end
		payload._tries = tries
		task.delay(0.15, function()
			if papers[userId] then return end
			openPaper(payload)
		end)
		return
	end
	local page = model:FindFirstChild("NWS_Page")
	if not page or not page:IsA("BasePart") then return end

	paperPages = tonumber(payload.pages) or 3

	local old = page:FindFirstChild("BS_Paper")
	if old then old:Destroy() end
	local g = Instance.new("SurfaceGui")
	g.Name = "BS_Paper"
	-- The page is a Part this script did not import, built with a known
	-- orientation: its local +Z faces the reader. No baked mesh rotation to
	-- work around here, so the face is stated rather than searched for.
	g.Face = Enum.NormalId.Back
	-- Same fix as the other three surfaces; see WallDisplays.makeGui.
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 220
	g.MaxDistance = 40
	g.LightInfluence = 0.2
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.Parent = page

	local sheet = Instance.new("Frame")
	sheet.Size = UDim2.fromScale(1, 1)
	sheet.BackgroundColor3 = Defs.COLOR.cream
	sheet.BorderSizePixel = 0
	sheet.Parent = g

	local masthead = label(sheet, UDim2.fromScale(0.92, 0.13), UDim2.fromScale(0.04, 0.03),
		Enum.Font.GothamBlack, Color3.fromRGB(22, 24, 28))
	local rule = Instance.new("Frame")
	rule.Size = UDim2.fromScale(0.92, 0.008)
	rule.Position = UDim2.fromScale(0.04, 0.175)
	rule.BackgroundColor3 = Color3.fromRGB(40, 42, 46)
	rule.BorderSizePixel = 0
	rule.Parent = sheet

	local shown = payload.shown or TUNE.NEWSPAPER.HEADLINES_SHOWN
	local lines: { TextLabel } = {}
	local top, gap = 0.21, 0.205
	for i = 1, shown do
		local t = label(sheet, UDim2.fromScale(0.92, 0.155),
			UDim2.fromScale(0.04, top + (i - 1) * gap), Enum.Font.GothamBold, Color3.fromRGB(28, 30, 34))
		t.TextXAlignment = Enum.TextXAlignment.Left
		t.TextWrapped = true
		table.insert(lines, t)
	end
	local foot = label(sheet, UDim2.fromScale(0.92, 0.07), UDim2.fromScale(0.04, 0.9),
		Enum.Font.Gotham, Color3.fromRGB(110, 112, 118))
	foot.TextXAlignment = Enum.TextXAlignment.Left

	local p: Paper = {
		model = model, gui = g, lines = lines, foot = foot, masthead = masthead,
		headlines = payload.headlines or {}, shown = shown, page = payload.page or 1,
		live = payload.live == true,
	}
	papers[userId] = p
	drawPaper(p)

	playAt(page, Defs.SOUNDS.PAPER, 1.1, 0.4)

	if userId == player.UserId then
		myPaperOpen = true
		ContextActionService:BindAction("BS_PaperPage", function(_, state)
			if state == Enum.UserInputState.Begin then
				request(ID.NEWSPAPER, 1, "page")
			end
			return Enum.ContextActionResult.Sink
		end, true, Enum.KeyCode.R, Enum.KeyCode.DPadRight) -- S4: + touch button, + D-pad right
		InputHints.styleTouchButton("BS_PaperPage", "PAGE")
	end
end

local function closePaper(userId: number)
	papers[userId] = nil
	if userId == player.UserId then
		myPaperOpen = false
		ContextActionService:UnbindAction("BS_PaperPage")
	end
end

local function turnPage(userId: number, page: number, turn: number)
	local p = papers[userId]
	if not p or not p.model then return end
	p.page = page
	local sheet = p.gui and p.gui:FindFirstChildOfClass("Frame")
	local pagePart = p.model:FindFirstChild("NWS_Page")
	if pagePart and pagePart:IsA("BasePart") then
		playAt(pagePart, Defs.SOUNDS.PAPER, 0.9 + math.random() * 0.3, 0.45)
	end
	-- the page-turn: the sheet wipes across, the new page is behind it
	if sheet then
		sheet.Position = UDim2.fromScale(-1, 0)
		TweenService:Create(sheet, TweenInfo.new(turn or TUNE.NEWSPAPER.PAGE_TURN_TIME,
			Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0, 0) }):Play()
	end
	drawPaper(p)
end

-- ═══════════════════════════════════════════════════════════════════════
-- TAG ROUTING
-- ═══════════════════════════════════════════════════════════════════════

local handled: { [Instance]: boolean } = {}

local function onTagged(inst: Instance)
	if handled[inst] then return end
	handled[inst] = true
	local kind = inst:GetAttribute(Defs.ATTR_KIND)
	if typeof(kind) ~= "string" then return end

	buildPrompt(inst, kind)

	if kind == ID.CASH_COUNTER then
		buildCounter(inst)
	elseif kind == ID.HOOP_BOARD then
		buildStreakBoard(inst)
	elseif kind == ID.BULL_RUB then
		buildBullPlaque(inst)
	end
end

local function onUntagged(inst: Instance)
	handled[inst] = nil
	-- An event prop is destroyed every time its event ends, several times a
	-- day, so its prompts must not pile up in the list forever. The toys are
	-- never untagged and are unaffected.
	local kind = inst:GetAttribute(Defs.ATTR_KIND)
	local list = typeof(kind) == "string" and promptsByKind[kind] or nil
	if list then
		for i = #list, 1, -1 do
			local p = list[i]
			if not p.Parent or p:IsDescendantOf(inst) then
				table.remove(list, i)
			end
		end
	end
end

for _, inst in ipairs(CollectionService:GetTagged(Defs.TAG)) do
	task.spawn(onTagged, inst)
end
CollectionService:GetInstanceAddedSignal(Defs.TAG):Connect(function(inst)
	task.defer(onTagged, inst)
end)
CollectionService:GetInstanceRemovedSignal(Defs.TAG):Connect(onUntagged)

-- ═══════════════════════════════════════════════════════════════════════
-- TOOLS
-- Activation is intent, nothing more. The server decides whether a shot
-- happens, works out the muzzle from the character it can see, and tells
-- everybody. Nothing this file sends can be forged into an advantage
-- because none of these tools has an advantage to forge.
-- ═══════════════════════════════════════════════════════════════════════

local wiredTools: { [Tool]: boolean } = {}

local function wireTool(tool: Tool)
	if wiredTools[tool] then return end
	wiredTools[tool] = true
	local name = tool.Name

	if name == "MGN_MoneyGun" then
		tool.Activated:Connect(function() request(ID.MONEY_GUN, 1, "down") end)
		tool.Deactivated:Connect(function() request(ID.MONEY_GUN, 1, "up") end)
		tool.Unequipped:Connect(function() request(ID.MONEY_GUN, 1, "up") end)
	-- BBH_Basketball (2026-10-11): HoopShot.client owns the ball now — a
	-- shot is a press (charge) AND a release (shoot), with the dotted arc.
	-- Wiring Activated here as well would throw the ball on the press.
	elseif name == "CGR_Cigar" then
		tool.Activated:Connect(function() request(ID.CIGAR, 1, "use") end)
	elseif name == "CHM_Champagne" or name == "CDR_Cider" then
		-- OCT6 CIDER: the round's cider pops through the same request
		tool.Activated:Connect(function() request(ID.CHAMPAGNE, 1, "use") end)
	end
end

local function watchContainer(container: Instance)
	for _, c in ipairs(container:GetChildren()) do
		if c:IsA("Tool") then wireTool(c) end
	end
	container.ChildAdded:Connect(function(c)
		if c:IsA("Tool") then wireTool(c) end
	end)
end

local function onCharacter(char: Model)
	watchContainer(char)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if backpack then watchContainer(backpack) end
end

player.CharacterAdded:Connect(onCharacter)
if player.Character then onCharacter(player.Character) end
player.ChildAdded:Connect(function(c)
	if c:IsA("Backpack") then watchContainer(c) end
end)
local bp = player:FindFirstChildOfClass("Backpack")
if bp then watchContainer(bp) end

-- ═══════════════════════════════════════════════════════════════════════
-- PARTICLE EFFECTS  (the chocolate cigar, the cider)
-- Emitters, not parts: a spray of 90 particles costs one instance.
-- ═══════════════════════════════════════════════════════════════════════

local function emitterOn(attachTo: Instance?, colour: ColorSequence, rate: number, speed: NumberRange,
	size: NumberSequence, lifetime: NumberRange, duration: number, spread: number)
	if not attachTo then return end
	local e = Instance.new("ParticleEmitter")
	e.Color = colour
	e.Rate = rate
	e.Speed = speed
	e.Size = size
	e.Lifetime = lifetime
	e.SpreadAngle = Vector2.new(spread, spread)
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.LightEmission = 0.2
	e.Parent = attachTo
	task.delay(duration, function()
		e.Enabled = false
		Debris:AddItem(e, 4)
	end)
end

--[[
	(2026-10-21) THE CHOCOLATE CIGAR: "take a bite". The holder's right arm
	comes up to the mouth and back (the shoulder's C0, eased, on every
	screen; nothing replicates), and a small puff of COCOA POWDER (brown
	dust that falls; never grey smoke) comes off the tip. PG: it is a sweet.
]]
local biting: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local function biteArm(char: Model?)
	if not char or biting[char] then return end
	-- (2026-10-22), verify pass: the place runs the Avatar Joint Upgrade, so the
	-- shoulder is an AnimationConstraint and the old Motor6D-only C0 tween never
	-- moved the arm (EmotePoses: a turned rest frame is undone by the Animator
	-- on those bodies anyway). Either joint's Transform is written on
	-- PreSimulation, after the Animator, for the bite's second: up, hold, down.
	local arm = char:FindFirstChild("RightUpperArm")
	local j = arm and arm:FindFirstChild("RightShoulder")
	if not (j and (j:IsA("Motor6D") or j:IsA("AnimationConstraint"))) then
		local torso = char:FindFirstChild("Torso")
		j = torso and torso:FindFirstChild("Right Shoulder")
		if not (j and j:IsA("Motor6D")) then return end
	end
	local m = j :: any
	biting[char] = true
	local t0 = os.clock()
	local conn: RBXScriptConnection? = nil
	conn = RunService.PreSimulation:Connect(function()
		local e = os.clock() - t0
		if e > 1.02 or not m.Parent then
			if conn then conn:Disconnect() end
			biting[char] = nil
			return
		end
		local k = if e < 0.28 then 1 - (1 - e / 0.28) ^ 2 elseif e < 0.7 then 1 else 1 - math.clamp((e - 0.7) / 0.3, 0, 1)
		m.Transform = m.Transform * CFrame.Angles(math.rad(115) * k, 0, math.rad(-25) * k)
	end)
end

local function cocoaPuff(at: Instance?)
	if not at then return end
	local e = Instance.new("ParticleEmitter")
	e.Name = "BS_CocoaPuff"
	e.Color = ColorSequence.new(Color3.fromRGB(110, 72, 44), Color3.fromRGB(78, 50, 30))
	e.Rate = 0
	e.Speed = NumberRange.new(0.6, 1.6)
	e.SpreadAngle = Vector2.new(70, 70)
	e.Acceleration = Vector3.new(0, -6, 0) -- powder falls; smoke would rise
	e.Drag = 2
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(1, 0.16) })
	e.Lifetime = NumberRange.new(0.5, 0.9)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	e.LightEmission = 0
	e.Parent = at
	task.delay(0.3, function()
		if e.Parent then e:Emit(18) end
		Debris:AddItem(e, 2)
	end)
end

local function toolOf(userId: number, toolName: string): Instance?
	local plr = Players:GetPlayerByUserId(userId)
	local char = plr and plr.Character
	if not char then return nil end
	return char:FindFirstChild(toolName)
end

-- ═══════════════════════════════════════════════════════════════════════
-- EFFECT ROUTING
-- ═══════════════════════════════════════════════════════════════════════

-- Throttle for the money gun's paper layer; see the MONEY_SHOT branch.
local lastBillRiffle = 0

local function onEffect(payload: any)
	if typeof(payload) ~= "table" then return end
	local fx = payload.fx

	-- ── 1. money gun ──
	if fx == FX.MONEY_SHOT then
		local origin = payload.p
		local dir = payload.d
		if typeof(origin) ~= "Vector3" or typeof(dir) ~= "Vector3" or dir.Magnitude < 1e-4 then return end
		local n = math.min(tonumber(payload.n) or 1, TUNE.MONEY_GUN.BILLS_PER_SHOT)

		--[[
			A FAN, not a cone.

			The old burst added a uniform random vector to the aim direction,
			which is a cube of jitter: every bill in a shot left on its own
			unrelated heading and the three of them arrived as a clump. A money
			gun throws a sheet — bills leave side by side, spread across an arc,
			lifted so the whole sheet arcs up and rains back down.

			So: build a frame from the aim direction, lay the shot's bills
			evenly across the arc (evenly, then jittered — even first is what
			makes it read as a fan at all), lift every one of them, and vary the
			speed so the sheet stretches instead of travelling as a wall.
		]]
		local fwd = dir.Unit
		local right = fwd:Cross(Vector3.yAxis)
		right = if right.Magnitude < 1e-3 then Vector3.xAxis else right.Unit
		local lift = right:Cross(fwd).Unit

		-- GOLD FLEX: whose face goes on these notes (nil: the plain note)
		local faceOf: number? = nil
		do
			local who = typeof(payload.who) == "string" and Players:FindFirstChild(payload.who)
			if who and who:IsA("Player") and who:GetAttribute("BSGoldFlex") == true then
				faceOf = who.UserId
			end
		end

		local FAN = TUNE.MONEY_GUN.SPREAD * 2.4   -- total arc, radians (~48 deg)
		local LIFT = 0.30                          -- upward bias, as a fraction of forward
		local speed = TUNE.MONEY_GUN.MUZZLE_SPEED
		for k = 1, n do
			local t = if n > 1 then (k - 1) / (n - 1) - 0.5 else 0
			local yaw = t * FAN + (math.random() - 0.5) * FAN * 0.3
			local up = LIFT + (math.random() - 0.5) * 0.26
			local v = (fwd + right * math.tan(yaw) + lift * up).Unit * speed * (0.76 + math.random() * 0.46)
			-- start them side by side too, so the sheet has width at the muzzle
			local f = emit(billPool, origin + right * (t * 0.55) + lift * ((math.random() - 0.5) * 0.2),
				v, TUNE.MONEY_GUN.BILL_LIFETIME * (0.82 + math.random() * 0.36))
			setBillFace(f.part, faceOf)
		end

		-- The gun fires ~8 times a second per player, so the sound rides on the
		-- shooter's own character rather than creating a throwaway part per
		-- shot. Two layers: the pneumatic pfft on every shot (quiet, so eight a
		-- second is a whirr and not a machine gun) and a paper layer throttled
		-- to a few times a second on top, which is where the "money" is.
		local shooter = typeof(payload.who) == "string" and Players:FindFirstChild(payload.who)
		local host = shooter and (shooter :: Player).Character
			and (shooter :: Player).Character:FindFirstChild("HumanoidRootPart")
		host = host or soundHost(origin)
		playAt(host, Defs.SOUNDS.PFFT, 1.45 + math.random() * 0.35, 0.22)
		local now = os.clock()
		if now - lastBillRiffle > 0.24 then
			lastBillRiffle = now
			playAt(host, Defs.SOUNDS.RIFFLE_L, 0.82 + math.random() * 0.24, 0.16)
		end

	-- ── 1b. MAKE IT RAIN (M1, 2026-10-05) ──
	-- The money gun's notes, from the same pool, falling from the ceiling:
	-- one at each point the server sent (one per desk per beat), each with
	-- the buyer's headshot in the portrait oval (the Gold Flex face code).
	-- Silent here: the server plays the one global cash register.
	elseif fx == FX.MONEY_RAIN then
		local pts = payload.pts
		if typeof(pts) ~= "table" then return end
		local face = tonumber(payload.face)
		local fall = math.clamp(tonumber(payload.fall) or 3.5, 0.5, 20)
		local life = math.clamp(tonumber(payload.life) or 7, 1, TUNE.MONEY_GUN.BILL_LIFETIME)
		for i = 1, math.min(#pts, 40) do
			local at = pts[i]
			if typeof(at) == "Vector3" then
				local v = Vector3.new((math.random() - 0.5) * 1.6, -fall * (0.8 + math.random() * 0.4), (math.random() - 0.5) * 1.6)
				local f = emit(billPool, at, v, life * (0.85 + math.random() * 0.3))
				setBillFace(f.part, if face and face > 0 then face else nil)
			end
		end

	-- ── 2. cash counter ──
	elseif fx == FX.COUNT_BEGIN then
		local c = counters[payload.slot]
		if c then
			c.shown = tonumber(payload.startTotal) or c.shown
			c.startTotal = c.shown
			c.target = c.shown + (tonumber(payload.notes) or 0) * (tonumber(payload.noteValue) or 0)
			c.rate = TUNE.CASH_COUNTER.NOTES_PER_SECOND * (tonumber(payload.noteValue) or 0)
			c.counting = true
			c.progress = 0
			playAt(c.body, Defs.SOUNDS.PING, 1.0, 0.4)
		end

	elseif fx == FX.COUNT_DONE then
		local c = counters[payload.slot]
		if c then
			-- The server's arithmetic wins. Whatever the local animation had
			-- reached, the number that lands is the true one.
			c.shown = tonumber(payload.total) or c.shown
			c.target = c.shown
			c.startTotal = c.shown
			c.counting = false
			c.progress = 0
			if c.bills and c.billsHome then c.bills.CFrame = c.billsHome end
			if c.outBills and c.outHome then c.outBills.CFrame = c.outHome end
			drawCounter(c)
			playAt(c.body, Defs.SOUNDS.PING, 1.35, 0.5)
		end

	-- ── 3. newspaper ──
	elseif fx == FX.PAPER_OPEN then
		openPaper(payload)
	elseif fx == FX.PAPER_CLOSE then
		closePaper(payload.userId)
	elseif fx == FX.PAPER_PAGE then
		turnPage(payload.userId, payload.page or 1, payload.turn or TUNE.NEWSPAPER.PAGE_TURN_TIME)
	elseif fx == FX.PAPER_NEWS then
		local p = papers[payload.userId]
		if p then
			p.headlines = payload.headlines or p.headlines
			p.live = true
			drawPaper(p)
		end

	-- ── 4. hoop ──
	elseif fx == FX.HOOP_SCORE then
		local at = payload.at
		if typeof(at) == "Vector3" then
			local function burstNow()
				local host = soundHost(at)
				playAt(host, Defs.SOUNDS.PING, 1.2, 0.6)
				local burst = math.min(10 + (payload.streak or 1) * 4, 34)
				for _ = 1, burst do
					emit(confettiPool, at + Vector3.new(0, -0.4, 0), Vector3.new(
						(math.random() - 0.5) * 9, math.random() * 7, (math.random() - 0.5) * 9), 2.4)
				end
			end
			-- 2026-10-11: the shooter watching HoopShot.client's slowed
			-- replay gets the confetti when the replayed ball reaches the net
			-- (same clamp as the replay). HOOP v2 (2026-10-14): the replay is
			-- only for long makes and rate-limited, so the server says when
			-- (`replay`); every other make bursts now.
			local H = TUNE.HOOP :: any
			if payload.who == player.Name and payload.replay == true then
				local wait = math.clamp((tonumber(payload.flight) or 1) * (H.CINE_SLOWMO or 1.7),
					H.CINE_MIN_TIME or 1, H.CINE_MAX_TIME or 1.8)
				task.delay(wait, burstNow)
			else
				burstNow()
			end
		end
	elseif fx == FX.HOOP_STREAK then
		-- the board reads its own attributes; nothing to do but the sound
		if (payload.streak or 0) == 0 then
			-- a streak expiring is not an event worth a noise
		end

	-- ── 5. shredder ──
	elseif fx == FX.SHRED then
		local at = payload.at
		if typeof(at) == "Vector3" then
			local host = soundHost(at)
			playAt(host, Defs.SOUNDS.RIFFLE, 0.6, 0.55)
			local n = math.min(tonumber(payload.confetti) or TUNE.SHREDDER.CONFETTI, Defs.CAPS.CONFETTI)
			-- spread the burst across the shred so it looks like a machine
			-- working rather than a party popper
			local dur = tonumber(payload.duration) or TUNE.SHREDDER.SHRED_TIME
			task.spawn(function()
				for i = 1, n do
					emit(confettiPool, at + Vector3.new(0, 0.1, 0), Vector3.new(
						(math.random() - 0.5) * 5, 3 + math.random() * 4, (math.random() - 0.5) * 5), 2.2)
					if i % 4 == 0 then task.wait(dur / (n / 4)) end
				end
			end)
		end

	-- ── 6. desk flip ──
	elseif fx == FX.DESK_FLIP then
		local at = payload.at
		if typeof(at) == "Vector3" then
			playAt(soundHost(at), Defs.SOUNDS.THUD, 0.7, 0.8)
		end
	elseif fx == FX.DESK_RESET then
		local at = payload.at
		if typeof(at) == "Vector3" then
			playAt(soundHost(at), Defs.SOUNDS.LAND, 1.0, 0.35)
		end

	-- ── 7. vending ──
	elseif fx == FX.VEND then
		local at = payload.at
		if typeof(at) == "Vector3" then
			playAt(soundHost(at), Defs.SOUNDS.THUD, 1.4, 0.5)
		end
	elseif fx == FX.SNACK_EAT then
		local at = payload.at
		if typeof(at) == "Vector3" then
			playAt(soundHost(at), Defs.SOUNDS.POP, 1.6, 0.35)
		end

	-- ── 8. cigar + champagne ──
	--[[
		Both of these used to be ONE emitter each, which is why neither read as
		anything. A puff and a spray are both two-part events: a short violent
		burst, then a slow thing that hangs around afterwards. One emitter can
		only be one of those, so each now runs two or three with different
		rates, speeds, lifetimes and spreads layered on the same attachment.
		They are still emitters, so the cost is still instances-not-parts.
	]]
	elseif fx == FX.CIGAR_PUFF then
		--[[
			THE RESKIN (2026-10-11, docs/RESKIN_2026-10-11.md): the cigar is a
			gold-foil CHOCOLATE cigar. The two grey smoke emitters and the
			ember brightening are gone: nothing is lit, nothing is exhaled. What
			is left is the flourish: a small spit of gold-foil glints off the
			foil twist at the tip, and the foil crinkles (the money gun's airy
			riffle, pitched UP and quiet, where the exhale had it pitched down).
			FX.CIGAR_PUFF keeps its name: it is a wire id, not a label.
		]]
		local tool = toolOf(payload.userId, "CGR_Cigar")
		local ember = tool and tool:FindFirstChild("CGR_Ember")
		local tip = ember and ember:FindFirstChild("Tip")
		if tip then
			emitterOn(tip,
				ColorSequence.new(Color3.fromRGB(255, 224, 120), Color3.fromRGB(212, 175, 55)),
				36, NumberRange.new(0.8, 1.6),
				NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.06),
					NumberSequenceKeypoint.new(1, 0),
				}),
				NumberRange.new(0.25, 0.5), 0.3, 40)
		end
		if ember and ember:IsA("BasePart") then
			playAt(ember, Defs.SOUNDS.RIFFLE_L, 1.35, 0.16)
		end
		-- (2026-10-21): a bite: the arm to the mouth, a puff of cocoa powder
		local biter = Players:GetPlayerByUserId(tonumber(payload.userId) or 0)
		biteArm(biter and biter.Character)
		cocoaPuff(tip or ember or (tool and tool:FindFirstChild("Handle")))

	elseif fx == FX.CHAMPAGNE then
		-- OCT6 CIDER: the server names the bottle (CHM_Champagne / CDR_Cider)
		local which = if payload.tool == "CDR_Cider" then "CDR_Cider" else "CHM_Champagne"
		local tool = toolOf(payload.userId, which)
		local neck = tool and tool:FindFirstChild("CHM_Neck")
		local spout = neck and neck:FindFirstChild("Spout")
		if spout then
			local dur = tonumber(payload.duration) or TUNE.CHAMPAGNE.SPRAY_TIME
			local rate = math.min(tonumber(payload.particles) or TUNE.CHAMPAGNE.PARTICLES, 140)

			-- 1. THE POP. Everything that was under pressure leaves at once:
			--    a quarter of a second, very fast, very wide.
			emitterOn(spout,
				ColorSequence.new(Color3.fromRGB(255, 253, 244)),
				rate * 8, NumberRange.new(30, 52),
				NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.10),
					NumberSequenceKeypoint.new(1, 0.62),
				}),
				NumberRange.new(0.30, 0.75), 0.22, 36)

			-- 2. the pour behind it: narrower, slower, for the whole spray
			emitterOn(spout,
				-- OCT6 CIDER: the cider pours apple-gold. THE RESKIN (2026-10-11):
				-- so does CHM_Champagne, which is Celebration Cider now
				ColorSequence.new(Color3.fromRGB(240, 200, 110)),
				rate, NumberRange.new(15, 25),
				NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.18),
					NumberSequenceKeypoint.new(1, 0.55),
				}),
				NumberRange.new(0.7, 1.4), dur, 13)

			-- 3. the mist that hangs in the air afterwards. This is the layer
			--    that makes it look wet rather than like sparks.
			emitterOn(spout,
				ColorSequence.new(Color3.fromRGB(244, 244, 238)),
				math.floor(rate * 0.45), NumberRange.new(2, 8),
				NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.30),
					NumberSequenceKeypoint.new(1, 1.20),
				}),
				NumberRange.new(1.3, 2.4), dur * 0.7, 70)

			-- cork first, fizz a beat behind it, because that is the order
			playAt(neck, Defs.SOUNDS.CORK, 1.28, 0.9)
			task.delay(0.07, function()
				if neck and (neck :: Instance).Parent then
					playAt(neck, Defs.SOUNDS.FIZZ, 1.0, 0.5)
				end
			end)
		end

	-- ── 9. phone + bull ──
	elseif fx == FX.PHONE_SLAM then
		local at = payload.at
		if typeof(at) == "Vector3" then
			playAt(soundHost(at), Defs.SOUNDS.CLICK, 0.55, 0.75)
		end
	elseif fx == FX.BULL_RUB then
		local at = payload.at
		if typeof(at) == "Vector3" then
			playAt(soundHost(at), Defs.SOUNDS.CLICK, 1.8, 0.25)
		end

	elseif fx == FX.DENIED then
		playAt(player.Character and player.Character:FindFirstChild("Head"),
			Defs.SOUNDS.CLICK, 0.5, 0.2)
	end
end

InteractEffect.OnClientEvent:Connect(function(payload)
	local ok, err = pcall(onEffect, payload)
	if not ok then
		warn("[Interact] effect failed: " .. tostring(err))
	end
end)

-- ═══════════════════════════════════════════════════════════════════════
-- 6b. THE DESK, AFTER A LIQUIDATION
-- The rage action is most wanted in the ten seconds after the market has
-- just taken your position off you, so for a window afterwards the desk
-- prompt stops asking you to hold the key and reaches further. It is the
-- same action; it is just easier to get at when you want it most.
-- This is presentation only — the server neither knows nor cares.
-- ═══════════════════════════════════════════════════════════════════════

local rageUntil = 0

TradeResult.OnClientEvent:Connect(function(msg)
	if typeof(msg) == "table" and msg.kind == "closed" and msg.liquidated then
		rageUntil = os.clock() + Defs.DESK_RAGE_WINDOW
	end
end)

local function updateDeskPrompts(now: number)
	local list = promptsByKind[ID.DESK_FLIP]
	if not list then return end
	local hot = now < rageUntil
	local spec = Defs.PROMPTS[ID.DESK_FLIP]
	for _, p in ipairs(list) do
		if p.Parent then
			local wantHold = hot and 0 or spec.hold
			local wantDist = hot and (spec.dist + 4) or spec.dist
			if p.HoldDuration ~= wantHold then p.HoldDuration = wantHold end
			if p.MaxActivationDistance ~= wantDist then p.MaxActivationDistance = wantDist end
		end
	end
end

-- ═══════════════════════════════════════════════════════════════════════
-- MAIN LOOP
-- One Heartbeat connection for the whole system. Everything time-based
-- shares it so there is one cadence and one place to look.
-- ═══════════════════════════════════════════════════════════════════════

local deskCheck = 0

RunService.Heartbeat:Connect(function(dt)
	local now = os.clock()
	stepPools(dt, now)
	stepCounters(dt, now)

	deskCheck += dt
	if deskCheck >= 0.25 then
		deskCheck = 0
		updateDeskPrompts(now)
	end
end)

print("[Interact] client ready — bill pool " .. Defs.CAPS.BILLS ..
	", confetti pool " .. Defs.CAPS.CONFETTI)
