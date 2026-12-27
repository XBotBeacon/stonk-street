--!nonstrict
--[[
	OfficeComedy — OCT3 LANE C1 (2026-10-03). Three office situations, none of
	them announced. An extension of SetPieces' own class, installed by a
	guarded block at the end of SetPieces.luau (the SetPiecesMemes pattern),
	so it uses SetPieces' machinery: _visitor / _visitorLeave for the lift,
	_nav / _plan / _standOff for the floor, _track and dressToken for the
	bell, `remote` for the clients.

	  GRR MONDAYS   (day 1 of a run only; scheduled here, no banner) the
	                printer at the back (PRN_Printer) jams and sprays
	                WHITE-OUT (correction fluid; P1 2026-10-04, the owner's
	                call over cyan ink): a glob of it flies across the room
	                onto one player, who is coated off-white and matte head
	                to toe (clothes, body, accessories; the face left alone)
	                for the rest of the day, shedding white flecks, while a
	                little WHITE-OUT bottle rolls away across the floor. A teddy bear (playtest
	                2026-10-03, W2: it is the Ted 2 scene; Parts, Blender TODO)
	                comes up in the lift, walks up and photographs them (two
	                flashes); every player's phone slides up into FACEPLATE
	                (an original, unbranded feed: UI/Faceplate on UI/Phone)
	                where the bear types GRR MONDAYS over their photo,
	                presses SEND, and the likes come in; then every TV cuts to
	                their headshot, covered, under #GRRMONDAYS (UI/Throwback).
	                The tint comes off exactly as it went on (every saved
	                value written back) at the bell, at the run's end, on a
	                respawn and on leaving.
	  ANOTHER MANGO (rolled once a run, from day 2; no banner) the intern sits
	                down at the spare desk and fails to cut a mango. It shoots
	                off the desk. He asks, politely, for another. The whole
	                floor (NPCS rigs out of the lift) laughs: bent double,
	                holding their stomachs, leaning back, for LAUGH seconds,
	                which is far too long. The waiter brings him another one.
	  REPLY ALL     (rolled per day; no banner) an email lands on every
	                player's trading terminal, as if one of them had replied
	                all: scripted lines only (Config.OFFICE_COMEDY.REPLY_ALL),
	                never chat text. Then the recall, then the replies.

	Rolls: own schedule, set at each opening bell (Fortune's colour budget
	telegraphs with a banner, and these must not have one). Nothing rolls
	while `quietProvider()` says the day is quiet (the test runner's t.quiet).

	Records the tests read: grrRec, mangoRec, replyRec, officePlan.
	Parts props here (the mango, the knife, the phone, the toner cloud) are
	Blender TODOs in ISSUES.md.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
-- (2026-10-21): an NPC going to a moving player follows her LIVE position
local Chase = require(script.Parent:WaitForChild("Chase"))
-- integration pass: server poses held visible on every machine (shared/PoseTag)
local PoseTag: any = (function()
	local m = game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("PoseTag", 5)
	local ok, mod = pcall(function() return require(m :: ModuleScript) end)
	return if ok and mod then mod else { mark = function() end }
end)()

local PHASE = Config.PHASE
-- Batch 12 (2026-10-04): Blender meshes over the Parts props (shared/PropMesh);
-- each builder keeps its Parts version as the fallback
local PropMesh: any = (function()
	local ok, mod = pcall(function()
		return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PropMesh", 5) :: ModuleScript)
	end)
	return if ok then mod else nil
end)()
-- 2026-10-04: the owner's sounds (shared/SoundBank, Config.SOUND_USE)
local SoundBank: any = (function()
	local m = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SoundBank", 5)
	local ok, mod = pcall(function() return require(m :: ModuleScript) end)
	return if ok and mod then mod else nil
end)()
local function sfx(key: string, where: any?, opts: any?): Sound?
	if not SoundBank then return nil end
	local ok, s = pcall(SoundBank.playUse, key, where, opts)
	return if ok then s else nil
end
local function mogFor(event: string): boolean
	local u = (Config :: any).SOUND_USE
	return u ~= nil and type(u.MOG_EVENTS) == "table" and u.MOG_EVENTS[event] == true
end
local OC = (Config :: any).OFFICE_COMEDY or {}

return function(SetPieces: any, H: any)
	local part, flat, num = H.part, H.flat, H.num
	local FLOOR_CENTRE: Vector3 = H.FLOOR_CENTRE
	local Names = H.Names

	local G = OC.GRR_MONDAYS or {}
	local M = OC.MANGO or {}
	local R = OC.REPLY_ALL or {}

	local function rootOf(plr: Player): BasePart?
		local c = plr.Character
		local hum = c and c:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then return nil end
		return c:FindFirstChild("HumanoidRootPart") :: BasePart?
	end

	local function anyone(target: Player?): Player?
		if target then return if rootOf(target) then target else nil end
		local pool = {}
		for _, p in ipairs(Players:GetPlayers()) do
			if rootOf(p) then table.insert(pool, p) end
		end
		if #pool == 0 then return nil end
		return pool[math.random(1, #pool)]
	end

	-- A line over somebody's head, in the platform's own chat bubble (the
	-- client draws it; OfficeComedy.client). Logged for the tests.
	function SetPieces:_say(host: BasePart?, text: string)
		if not host then return end
		self.remote:FireAllClients({ kind = "officeBubble", part = host, text = text })
		self.sayLog = self.sayLog or {}
		table.insert(self.sayLog, { at = os.clock(), text = text, who = host.Parent and host.Parent.Name or "?" })
		if #self.sayLog > 60 then table.remove(self.sayLog, 1) end
	end

	function SetPieces:setOfficeQuietProvider(fn: () -> boolean)
		self.officeQuiet = fn
	end

	function SetPieces:_officeQuiet(): boolean
		if self.officeQuiet then
			local ok, q = pcall(self.officeQuiet)
			return ok and q == true
		end
		return false
	end

	-- ═══════════════════════════════════════════════════════════════════
	-- POSES. NpcFactory's catalog R15 rigs joint every limb with an
	-- AnimationConstraint whose rest frame is its Attachment0 (in the parent
	-- part); a pose is that frame times a turn. Saved first, written back on
	-- `rest`. (Measured: +X on a hip/shoulder swings the limb forward; +X on
	-- the Waist swings the upper body BACK, so a bow is negative.)
	-- ═══════════════════════════════════════════════════════════════════
	local function joints(m: Model): any
		local j = {}
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("AnimationConstraint") and d.Attachment0 then
				j[d.Name] = { att = d.Attachment0, base = d.Attachment0.CFrame }
			elseif d:IsA("Motor6D") then
				j[d.Name] = j[d.Name] or { motor = d, base = d.C0 }
			end
		end
		return j
	end

	local function setJoint(j: any, name: string, turn: CFrame)
		local e = j[name]
		if not e then return end
		if e.att then
			if e.att.Parent then
				PoseTag.mark(e.att, e.base)
				e.att.CFrame = e.base * turn
			end
		elseif e.motor and e.motor.Parent then
			e.motor.C0 = e.base * turn
		end
	end

	local function rest(j: any)
		for _, e in pairs(j) do
			if e.att and e.att.Parent then e.att.CFrame = e.base end
			if e.motor and e.motor.Parent then e.motor.C0 = e.base end
		end
	end

	-- Stop whatever the server Animator is playing on a rig, so a pose holds.
	local function still(m: Model)
		local hum = m:FindFirstChildOfClass("Humanoid")
		local animator = hum and hum:FindFirstChildOfClass("Animator")
		if animator then
			for _, tr in ipairs(animator:GetPlayingAnimationTracks()) do tr:Stop(0) end
		end
		m:SetAttribute("BSSeated", true)   -- _spawn's Running hook leaves it alone
	end

	local function unstill(m: Model)
		m:SetAttribute("BSSeated", nil)
	end

	local function weldTo(host: BasePart, p: BasePart)
		p.Anchored = false
		p.Massless = true
		p.CanCollide = false
		local w = Instance.new("Weld")
		w.Part0 = host
		w.Part1 = p
		w.C0 = host.CFrame:ToObjectSpace(p.CFrame)
		w.Parent = p
	end

	-- ═══════════════════════════════════════════════════════════════════
	-- GRR MONDAYS
	-- ═══════════════════════════════════════════════════════════════════
	-- WHITE-OUT (P1, 2026-10-04: the owner's call, over cyan ink and over a
	-- dry powder). The printer jams and sprays correction fluid: the victim
	-- goes off-white and matte head to toe (clothes, body, accessories),
	-- white flecks come off them, a little WHITE-OUT bottle rolls away.
	-- Nothing lingers on the face: the face decal is left exactly as it was.
	-- (Internal names stay "toner": DevPanel, tests and records use them.)
	local TONER = Color3.fromRGB(246, 244, 236)        -- correction-fluid off-white
	local FLECK = Color3.fromRGB(255, 255, 252)
	local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

	-- White flecks (small, quick, falling): correction fluid, not a cloud.
	local function tonerEmitter(parent: Instance, name: string, size: number, speed: number): ParticleEmitter
		local e = Instance.new("ParticleEmitter")
		e.Name = name
		e.Texture = SMOKE
		e.Color = ColorSequence.new(FLECK, TONER)
		e.LightEmission = 0
		e.LightInfluence = 1
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.18), NumberSequenceKeypoint.new(1, size * 0.3) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.75, 0.1), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(0.6, 1.2)
		e.Speed = NumberRange.new(speed * 0.5, speed)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Acceleration = Vector3.new(0, -workspace.Gravity * 0.35, 0)
		e.Drag = 1.5
		e.Rate = 0
		e.RotSpeed = NumberRange.new(-60, 60)
		e.Rotation = NumberRange.new(0, 360)
		e.Enabled = false
		e.Parent = parent
		return e
	end

	-- Enabled for `secs` at `rate` (a server-side Emit is not reliably seen
	-- by every client; an emitter switched on is).
	local function puff(e: ParticleEmitter, rate: number, secs: number)
		e.Rate = rate
		e.Enabled = true
		task.delay(secs, function()
			if e.Parent then e.Enabled = false end
		end)
	end

	function SetPieces:_printer(): Model?
		local map = workspace:FindFirstChild("BrokeStreet_Map")
		local furn = map and map:FindFirstChild("Furnishings")
		local p = furn and furn:FindFirstChild("PRN_Printer", true)
		return if p and p:IsA("Model") then p else nil
	end

	-- A SurfaceAppearance (PBR clothing / layered skin) can only tint darker,
	-- so it is parked here while the white-out lasts and put back by the same
	-- saved-value restore (its Parent is the saved value).
	local function parkFolder(): Folder
		local ss = game:GetService("ServerStorage")
		local f = ss:FindFirstChild("GRR_WhiteOutParked")
		if not f then
			f = Instance.new("Folder")
			f.Name = "GRR_WhiteOutParked"
			f.Parent = ss
		end
		return f :: Folder
	end

	-- Coat a character in white-out: every part off-white and matte, clothing
	-- templates and mesh textures off (Color3 on clothing only ever darkens,
	-- so white clothes = the white body showing through), accessories white,
	-- each value saved before it is written. The FACE is left alone. Anything
	-- put on while it lasts is coated (and saved) too.
	local function tintOne(st: any, d: Instance)
		local function save(prop: string, value: any)
			local ok, old = pcall(function() return (d :: any)[prop] end)
			if not ok or old == value then return end
			local wrote = pcall(function() (d :: any)[prop] = value end)
			if wrote then table.insert(st.saved, { inst = d, prop = prop, value = old }) end
		end
		if d:IsA("BasePart") then
			if d.Name == "HumanoidRootPart" then return end
			save("Color", TONER)
			save("Material", Enum.Material.SmoothPlastic)
			save("Reflectance", 0)
			if d:IsA("MeshPart") and d.TextureID ~= "" then save("TextureID", "") end
		elseif d:IsA("Decal") then
			-- the face stays as it is (PG: nothing on the face); any other
			-- decal / texture on the body is covered
			local face = d.Parent ~= nil and d.Parent.Name == "Head" and string.lower(d.Name) == "face"
			if not face then save("Transparency", 1) end
		elseif d:IsA("Shirt") then
			save("ShirtTemplate", "")
		elseif d:IsA("Pants") then
			save("PantsTemplate", "")
		elseif d:IsA("ShirtGraphic") then
			save("Graphic", "")
		elseif d:IsA("SpecialMesh") then
			if d.TextureId ~= "" then save("TextureId", "") end
			save("VertexColor", Vector3.new(TONER.R, TONER.G, TONER.B))
		elseif d:IsA("SurfaceAppearance") then
			-- a dynamic head's SurfaceAppearance IS its face: it stays
			if not (d.Parent and d.Parent.Name == "Head") then save("Parent", parkFolder()) end
		elseif d:IsA("BodyColors") then
			for _, k in ipairs({ "HeadColor3", "TorsoColor3", "LeftArmColor3", "RightArmColor3", "LeftLegColor3", "RightLegColor3" }) do
				save(k, TONER)
			end
		end
	end

	-- After a restore: anything still parked (its body was destroyed) goes.
	local function unpark(saved: { any })
		local f = game:GetService("ServerStorage"):FindFirstChild("GRR_WhiteOutParked")
		if not f then return end
		for _, e in ipairs(saved) do
			if e.prop == "Parent" and e.inst.Parent == f then pcall(function() e.inst:Destroy() end) end
		end
	end

	-- The bottle: a little WHITE-OUT bottle that drops off them and rolls
	-- away across the floor (Parts; Blender TODO). Gone at the bell (tracked)
	-- or after BOTTLE_LIFE seconds.
	function SetPieces:_whiteOutBottle(plr: Player): Model?
		local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then return nil end
		local m = Instance.new("Model")
		m.Name = "GRR_WhiteOutBottle"
		local look = root.CFrame.LookVector
		local at = root.Position + look * 1.4 + Vector3.new(0, -1.2, 0)
		-- lying on its side: a cylinder's long axis is its X, which lookAt
		-- puts across the roll direction
		local cf = CFrame.lookAt(at, at + look)
		local body = part({ Name = "GRR_BottleBody", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.62, 0.34, 0.34),
			Color = Color3.fromRGB(250, 250, 246), Material = Enum.Material.SmoothPlastic, CFrame = cf })
		body.Anchored = false
		body.CanCollide = true
		body.Parent = m
		local band = part({ Name = "GRR_BottleLabel", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 0.355, 0.355),
			Color = Color3.fromRGB(26, 44, 92), Material = Enum.Material.SmoothPlastic, CFrame = cf })
		band.Parent = m
		local cap = part({ Name = "GRR_BottleCap", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 0.22, 0.22),
			Color = Color3.fromRGB(28, 28, 32), Material = Enum.Material.SmoothPlastic, CFrame = cf * CFrame.new(0.4, 0, 0) })
		cap.Parent = m
		for _, p in ipairs({ band, cap }) do weldTo(body, p) end
		-- Batch 12: the Blender bottle (shoulders, the navy label, a ribbed
		-- cap) welded over the Parts, which stay for the roll and the words
		if PropMesh and PropMesh.attach("WOB_WhiteOut", body, { ref = "WOB_Body", at = CFrame.Angles(0, math.pi, 0) }) then
			for _, p in ipairs({ body, band, cap }) do p.Transparency = 1 end
		end
		-- the words, on a flat face of the band (a world label, not a billboard)
		for _, face in ipairs({ Enum.NormalId.Top, Enum.NormalId.Bottom }) do
			local sg = Instance.new("SurfaceGui")
			sg.Name = "GRR_BottleWords"
			sg.Face = face
			sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			sg.PixelsPerStud = 200
			sg.LightInfluence = 1
			sg.Parent = band
			local t = Instance.new("TextLabel")
			t.BackgroundTransparency = 1
			t.Size = UDim2.fromScale(1, 1)
			t.Font = Enum.Font.GothamBlack
			t.TextColor3 = Color3.fromRGB(255, 255, 255)
			t.TextWrapped = false
			t.TextScaled = true
			t.Text = "WHITE-OUT"
			t.Parent = sg
		end
		m.PrimaryPart = body
		m.Parent = self:_stageFolder()
		self:_track(m)
		pcall(function() body:SetNetworkOwner(nil) end)
		-- off it goes: forward and a little sideways, rolling
		local side = root.CFrame.RightVector * (if math.random() < 0.5 then -1 else 1)
		body.AssemblyLinearVelocity = look * 7 + side * 2.5 + Vector3.new(0, 3, 0)
		body.AssemblyAngularVelocity = Vector3.yAxis:Cross(look) * 20
		task.delay(num(G.BOTTLE_LIFE, 14), function()
			if m.Parent then m:Destroy() end
			self:_untrack(m)
		end)
		return m
	end

	function SetPieces:_tonerOn(plr: Player): any?
		local char = plr.Character
		if not char then return nil end
		local had = self.toner and self.toner[plr.Name]
		if had and had.char == char then return had end
		if had then self:_tonerOff(plr.Name, "new body") end
		local st = { victim = plr.Name, char = char, saved = {}, conns = {}, on = true }
		for _, d in ipairs(char:GetDescendants()) do tintOne(st, d) end
		-- what goes on later (a hat) goes on white (a costume: see liftToner)
		table.insert(st.conns, char.DescendantAdded:Connect(function(d)
			if st.on and not st.lifted then
				task.defer(function() if st.on and not st.lifted and d.Parent then tintOne(st, d) end end)
			end
		end))
		-- a respawn is a clean body; leaving is leaving
		table.insert(st.conns, plr.CharacterAdded:Connect(function()
			self:_tonerOff(plr.Name, "respawn")
		end))
		-- a little toner keeps coming off them all day
		local host = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
		if host then
			local dust = tonerEmitter(host, "GRR_Dust", 0.7, 1.2)
			dust.Lifetime = NumberRange.new(0.8, 1.4)
			dust.Rate = num(G.DUST_RATE, 3)
			dust.Acceleration = Vector3.new(0, -4, 0)
			dust.Enabled = true
			st.dust = dust
		end
		self.toner = self.toner or {}
		self.toner[plr.Name] = st
		return st
	end

	-- Every saved value back, newest first (a value saved twice restores to
	-- the first one). Safe to call twice.
	function SetPieces:_tonerOff(name: string, why: string?)
		local st = self.toner and self.toner[name]
		if not st then return false end
		st.on = false
		self.toner[name] = nil
		for _, c in ipairs(st.conns) do c:Disconnect() end
		for i = #st.saved, 1, -1 do
			local e = st.saved[i]
			if e.inst.Parent then
				pcall(function() (e.inst :: any)[e.prop] = e.value end)
			end
		end
		unpark(st.saved)
		if st.dust and st.dust.Parent then st.dust:Destroy() end
		st.offBecause = why
		if self.grrRec and self.grrRec.victim == name then self.grrRec.restored = why or "?" end
		return true
	end

	-- A costume (NpcFactory.applyCostume: Pranks, the stunts' suits) rebuilds
	-- the body from a description: it rewrites BodyColors and part colours
	-- without adding descendants, and snapshots the accessories it may take
	-- off. Applied over the ink, it would capture tinted values and undo part
	-- of the tint. So the ink is always the OUTERMOST layer: lifted (every
	-- saved value written back) before a costume goes on or comes off, and
	-- put back on (fresh saves) straight after. (Integration pass.)
	local function liftToner(st: any)
		st.lifted = true
		for i = #st.saved, 1, -1 do
			local e = st.saved[i]
			if e.inst.Parent then pcall(function() (e.inst :: any)[e.prop] = e.value end) end
		end
		unpark(st.saved)
		table.clear(st.saved)
	end
	local function retintToner(st: any)
		st.lifted = false
		if not st.on or not st.char or not st.char.Parent then return end
		for _, d in ipairs(st.char:GetDescendants()) do tintOne(st, d) end
		st.retints = (st.retints or 0) + 1
	end
	local liveSetPieces: any = nil
	local function inkedFor(hum: any): any?
		local sp = liveSetPieces
		if not sp or not sp.toner or typeof(hum) ~= "Instance" then return nil end
		local plr = Players:GetPlayerFromCharacter(hum.Parent)
		local st = plr and sp.toner[plr.Name]
		if st and st.on and st.char == hum.Parent then return st end
		return nil
	end
	local NpcFactory = H.NpcFactory
	if not NpcFactory then
		local ok, mod = pcall(function() return require(script.Parent:WaitForChild("NpcFactory", 5) :: ModuleScript) end)
		NpcFactory = if ok then mod else nil
	end
	if NpcFactory and type(NpcFactory.applyCostume) == "function" and not NpcFactory.__inkWrapped then
		local baseApply = NpcFactory.applyCostume
		NpcFactory.__inkWrapped = true
		NpcFactory.applyCostume = function(hum: any, kind: string, ...)
			local st = inkedFor(hum)
			if not st then return baseApply(hum, kind, ...) end
			liftToner(st)
			local ok, restore = pcall(baseApply, hum, kind, ...)
			retintToner(st)
			if not ok then error(restore, 0) end
			if not restore then return restore end
			return function(...)
				local now = inkedFor(hum)
				if now then liftToner(now) end
				local r = restore(...)
				if now then retintToner(now) end
				return r
			end
		end
	end

	function SetPieces:_tonerOffAll(why: string)
		for name in pairs(self.toner or {}) do self:_tonerOff(name, why) end
	end

	function SetPieces:isTonered(name: string): boolean
		return self.toner ~= nil and self.toner[name] ~= nil
	end

	-- The cloud: a ball of toner on an arc from the printer to `plr`'s head,
	-- smoking all the way. Returns when it lands.
	function SetPieces:_tonerShot(from: Vector3, plr: Player, alive: () -> boolean): boolean
		local ball = part({ Name = "GRR_Toner", Shape = Enum.PartType.Ball, Size = Vector3.new(0.9, 0.9, 0.9),
			Color = TONER, Material = Enum.Material.SmoothPlastic, CFrame = CFrame.new(from) })
		ball.Parent = self:_stageFolder()
		self:_track(ball)
		-- Batch 14: the Blender toner blob (lumpy black, dusty) over the ball
		if PropMesh then pcall(PropMesh.attach, "GRR_TonerBlob", ball, { ref = "GRR_TonerCore", hide = true }) end
		local trail = tonerEmitter(ball, "GRR_Trail", 1.6, 2)
		trail.Rate = 70
		trail.Enabled = true
		local t0 = os.clock()
		local secs = num(G.FLIGHT, 1.1)
		local landed = false
		while alive() do
			local root = rootOf(plr)
			local head = plr.Character and plr.Character:FindFirstChild("Head") :: BasePart?
			local to = if head then head.Position elseif root then root.Position + Vector3.new(0, 1.5, 0) else nil
			if not to then break end
			local a = math.clamp((os.clock() - t0) / secs, 0, 1)
			local p = from:Lerp(to, a) + Vector3.new(0, math.sin(a * math.pi) * num(G.ARC, 7), 0)
			ball.CFrame = CFrame.new(p)
			if a >= 1 then landed = true break end
			task.wait()
		end
		if ball.Parent then ball:Destroy() end
		self:_untrack(ball)
		return landed
	end

	-- ── the teddy bear (playtest 2026-10-03, W2) ─────────────────────
	-- GRR MONDAYS is the Ted 2 scene, so the photographer is a teddy bear,
	-- not an intern. Parts for now (a Blender TODO in ISSUES.md): honey fur,
	-- a pale belly and muzzle, round ears, button eyes. About 3.2 studs tall,
	-- facing -Z, soles at y = 0, anchored and moved by PivotTo (the raccoon's
	-- way: no Humanoid to fight). The right arm swings at the shoulder.
	local BEAR_FUR = Color3.fromRGB(176, 118, 62)
	local BEAR_LIGHT = Color3.fromRGB(232, 196, 148)
	local BEAR_DARK = Color3.fromRGB(36, 24, 18)
	local ARM_DROP = CFrame.new(0, -0.36, 0)   -- shoulder to the arm's centre

	local function blob(m: Model, name: string, size: Vector3, colour: Color3, cf: CFrame): Part
		local p = part({ Name = name, Size = size, CFrame = cf, Color = colour, Material = Enum.Material.Fabric })
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
		p.Parent = m
		return p
	end

	local function buildBear(): (Model, any)
		-- Batch 12: the Blender teddy, in this builder's frame (GRR_BearHead
		-- is centred where the Parts head was). The right arm still swings:
		-- an invisible GRR_BearArmR where the Parts arm was, the mesh arm
		-- welded to it. (The importer mirrors X, so the mesh arm on +X is
		-- found by where it is, not by its name.)
		local mesh = PropMesh and PropMesh.clone("GRR_Bear", "GRR_BearHead", Vector3.new(0, 2.28, 0))
		if mesh then
			mesh.Name = "GRR_Bear"
			PropMesh.material(mesh, Enum.Material.Fabric, { "Eye", "Nose" })
			local rig = { shoulder = {}, arm = {} }
			for side, x in pairs({ L = -0.64, R = 0.64 }) do
				rig.shoulder[side] = CFrame.new(x, 1.62, 0) * CFrame.Angles(0, 0, if x < 0 then -0.18 else 0.18)
			end
			local right, left = nil, nil
			for _, n in ipairs({ "GRR_BearArmR", "GRR_BearArmL" }) do
				local a = mesh:FindFirstChild(n)
				if a and a:IsA("BasePart") then
					if a.Position.X > 0 then right = a else left = a end
				end
			end
			if left then left.Name = "GRR_BearArmLMesh" end
			local carrier = part({ Name = "GRR_BearArmR", Size = Vector3.new(0.34, 0.85, 0.38), Transparency = 1,
				CFrame = rig.shoulder.R * ARM_DROP })
			carrier.Parent = mesh
			if right then
				right.Name = "GRR_BearArmRMesh"
				weldTo(carrier, right)
				right.Parent = carrier
			end
			rig.arm.R = carrier
			rig.arm.L = left
			return mesh, rig
		end
		local m = Instance.new("Model")
		m.Name = "GRR_Bear"
		for _, x in ipairs({ -0.3, 0.3 }) do
			blob(m, "GRR_BearLeg", Vector3.new(0.55, 0.62, 0.6), BEAR_FUR, CFrame.new(x, 0.31, 0))
			blob(m, "GRR_BearPad", Vector3.new(0.4, 0.3, 0.1), BEAR_LIGHT, CFrame.new(x, 0.26, -0.3))
		end
		blob(m, "GRR_BearBody", Vector3.new(1.25, 1.35, 1.0), BEAR_FUR, CFrame.new(0, 1.18, 0))
		blob(m, "GRR_BearBelly", Vector3.new(0.78, 0.85, 0.3), BEAR_LIGHT, CFrame.new(0, 1.1, -0.38))
		local head = blob(m, "GRR_BearHead", Vector3.new(1.05, 0.95, 0.95), BEAR_FUR, CFrame.new(0, 2.28, 0))
		blob(m, "GRR_BearMuzzle", Vector3.new(0.5, 0.36, 0.3), BEAR_LIGHT, head.CFrame * CFrame.new(0, -0.12, -0.4))
		blob(m, "GRR_BearNose", Vector3.new(0.18, 0.12, 0.1), BEAR_DARK, head.CFrame * CFrame.new(0, -0.03, -0.56))
		for _, x in ipairs({ -0.2, 0.2 }) do
			blob(m, "GRR_BearEye", Vector3.new(0.11, 0.13, 0.06), BEAR_DARK, head.CFrame * CFrame.new(x, 0.14, -0.44))
		end
		for _, x in ipairs({ -0.4, 0.4 }) do
			blob(m, "GRR_BearEar", Vector3.new(0.36, 0.36, 0.16), BEAR_FUR, head.CFrame * CFrame.new(x, 0.42, 0.05))
			blob(m, "GRR_BearEarIn", Vector3.new(0.2, 0.2, 0.08), BEAR_LIGHT, head.CFrame * CFrame.new(x, 0.42, -0.03))
		end
		blob(m, "GRR_BearTail", Vector3.new(0.24, 0.24, 0.24), BEAR_FUR, CFrame.new(0, 0.75, 0.5))
		local rig = { shoulder = {}, arm = {} }
		for side, x in pairs({ L = -0.64, R = 0.64 }) do
			local sh = CFrame.new(x, 1.62, 0) * CFrame.Angles(0, 0, if x < 0 then -0.18 else 0.18)
			rig.shoulder[side] = sh
			rig.arm[side] = blob(m, "GRR_BearArm" .. side, Vector3.new(0.34, 0.85, 0.38), BEAR_FUR, sh * ARM_DROP)
		end
		m.WorldPivot = CFrame.new()
		return m, rig
	end
	SetPieces.buildBear = buildBear

	--[[
		OCT6 F6: the owner's "exact one for GRR Mondays" — the catalog Teddy
		Bear body bundle, built by NpcFactory as ServerStorage.SetPieces.
		NPC_TeddyBear. Same contract as buildBear: named GRR_Bear, pivot at
		the soles, facing the pivot's -Z, every part anchored and moved by
		PivotTo. The right arm swings rigidly about the shoulder (its joints
		are switched off so nothing pulls it back); the phone goes in the
		right hand. nil when the template is not built: the old bear runs.
	]]
	local ServerStorage = game:GetService("ServerStorage")
	local function buildTeddy(): (Model?, any)
		if OC.TEDDY_RIG == false then return nil, nil end
		local folder = ServerStorage:FindFirstChild("SetPieces")
		local tpl = folder and folder:FindFirstChild("NPC_TeddyBear")
		if not (tpl and tpl:IsA("Model")) then return nil, nil end
		local m = tpl:Clone()
		m.Name = "GRR_Bear"
		m:SetAttribute("Teddy", true)
		local hum = m:FindFirstChildOfClass("Humanoid")
		if hum then pcall(function() hum.EvaluateStateMachine = false end) end
		local root = m:FindFirstChild("HumanoidRootPart") :: BasePart?
		local lo = math.huge
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanTouch = false
				d.CanQuery = false
				if d.Name == "LeftFoot" or d.Name == "RightFoot" then
					local cf, h = d.CFrame, d.Size / 2
					for _, sx in ipairs({ -1, 1 }) do
						for _, sy in ipairs({ -1, 1 }) do
							for _, sz in ipairs({ -1, 1 }) do
								lo = math.min(lo, (cf * Vector3.new(sx * h.X, sy * h.Y, sz * h.Z)).Y)
							end
						end
					end
				end
			end
		end
		local rcf = if root then root.CFrame else m:GetPivot()
		if lo == math.huge then
			local bcf, bsize = m:GetBoundingBox()
			lo = bcf.Position.Y - bsize.Y / 2
		end
		m.PrimaryPart = nil
		m.WorldPivot = CFrame.new(rcf.X, lo, rcf.Z) * rcf.Rotation
		-- the right arm: its joints off, its parts kept in shoulder space
		for _, d in ipairs(m:GetDescendants()) do
			if (d:IsA("Motor6D") or d:IsA("AnimationConstraint"))
				and (d.Name == "RightShoulder" or d.Name == "RightElbow" or d.Name == "RightWrist") then
				pcall(function() (d :: any).Enabled = false end)
			end
		end
		local upper = m:FindFirstChild("RightUpperArm") :: BasePart?
		local hand = m:FindFirstChild("RightHand") :: BasePart?
		if not (upper and hand) then m:Destroy() return nil, nil end
		local pivot = m:GetPivot()
		local shoulderWorld = CFrame.new((upper.CFrame * CFrame.new(0, upper.Size.Y / 2 - 0.08, 0)).Position) * pivot.Rotation
		local shoulderLocal = pivot:ToObjectSpace(shoulderWorld)
		local offs = {}
		for _, n in ipairs({ "RightUpperArm", "RightLowerArm", "RightHand" }) do
			local p = m:FindFirstChild(n)
			if p and p:IsA("BasePart") then offs[p] = shoulderWorld:ToObjectSpace(p.CFrame) end
		end
		local rig = { teddy = true, arm = { R = hand } }
		function rig.setArm(model: Model, angle: number)
			local sh = model:GetPivot() * shoulderLocal * CFrame.Angles(angle, 0, 0)
			for p, o in pairs(offs) do
				if p.Parent then p.CFrame = sh * o end
			end
		end
		function rig.paw(): Vector3
			return (hand.CFrame * CFrame.new(0, -hand.Size.Y / 2, 0)).Position
		end
		return m, rig
	end

	-- The right arm at `angle` (0 hangs, ~1.75 is up in front, holding a phone).
	local function bearArm(m: Model, rig: any, angle: number)
		if rig.setArm then rig.setArm(m, angle) return end   -- OCT6 F6: the teddy rig
		local arm = rig.arm.R
		if not arm or not arm.Parent then return end
		arm.CFrame = m:GetPivot() * rig.shoulder.R * CFrame.Angles(angle, 0, 0) * ARM_DROP
	end

	-- Along `pts` at `speed`, with a little bob: a small bear walking.
	local function bearWalk(sp: any, m: Model, pts: { Vector3 }, speed: number, alive: () -> boolean): boolean
		return sp:_glide(m, pts, speed, alive, nil, function(cf)
			local bob = math.abs(math.sin(os.clock() * 9)) * 0.1
			m:PivotTo(cf * CFrame.new(0, bob, 0))
		end)
	end

	-- Arm up, the phone in the paw, screen to him, flash to them. Returns the flash.
	local function bearPhoneUp(m: Model, rig: any): BasePart?
		local steps = 6
		for i = 1, steps do
			if not m.Parent then return nil end
			bearArm(m, rig, math.rad(100) * i / steps)
			task.wait(0.04)
		end
		local arm = rig.arm.R
		if not arm or not arm.Parent then return nil end
		local paw = if rig.paw then rig.paw() else (arm.CFrame * CFrame.new(0, -0.4, 0)).Position   -- OCT6 F6
		local phone = part({ Name = "GRR_Phone", Size = Vector3.new(0.34, 0.6, 0.06), Color = Color3.fromRGB(20, 22, 28),
			CFrame = CFrame.new(paw + Vector3.new(0, 0.12, 0)) * m:GetPivot().Rotation })
		phone.Parent = m
		-- Batch 12: the Blender phone, screen to him, camera to them
		if PropMesh and PropMesh.attach("SPH_Phone", phone, { at = CFrame.Angles(0, math.pi, 0) }) then
			phone.Transparency = 1
		end
		local flash = part({ Name = "GRR_Flash", Size = Vector3.new(0.1, 0.1, 0.03), Color = Color3.fromRGB(255, 255, 250),
			Material = Enum.Material.Neon, Transparency = 1, CFrame = phone.CFrame * CFrame.new(0.09, 0.2, -0.04) })
		flash.Parent = m
		local light = Instance.new("PointLight")
		light.Name = "GRR_FlashLight"
		light.Range = 14
		light.Brightness = 0
		light.Color = Color3.fromRGB(255, 255, 250)
		light.Parent = flash
		return flash
	end

	local function bearPhoneDown(m: Model, rig: any)
		for _, n in ipairs({ "GRR_Phone", "GRR_Flash" }) do
			local p = m:FindFirstChild(n)
			if p then p:Destroy() end
		end
		bearArm(m, rig, 0)
	end

	local function flashOnce(flash: BasePart)
		local light = flash:FindFirstChild("GRR_FlashLight") :: PointLight?
		flash.Transparency = 0
		if light then light.Brightness = 9 end
		task.wait(0.12)
		if flash.Parent then flash.Transparency = 1 end
		if light and light.Parent then light.Brightness = 0 end
	end

	function SetPieces:grrMondays(target: Player?): Player?
		local cur = self.grrRec
		if cur and not cur.done and cur.token == self.dressToken then return nil end
		local plr = anyone(target)
		if not plr then return nil end
		local printer = self:_printer()
		local token = self.dressToken
		local rec = { victim = plr.Name, token = token, burst = false, hit = false, photographed = 0,
			tv = false, done = false, reached = nil, printer = printer ~= nil }
		self.grrRec = rec
		task.spawn(function()
			local alive = function() return self.dressToken == token and self.grrRec == rec end
			-- the printer goes off
			local from: Vector3
			if printer then
				local cf, size = printer:GetBoundingBox()
				from = cf.Position + Vector3.new(0, size.Y / 2 + 0.3, 0)
				local core = part({ Name = "GRR_PrinterBurst", Size = Vector3.new(0.4, 0.4, 0.4), Transparency = 1,
					CFrame = CFrame.new(from) })
				core.Parent = self:_stageFolder()
				self:_track(core)
				local e = tonerEmitter(core, "GRR_Burst", 3.2, 16)
				rec.burstEmitter = e
				puff(e, num(G.BURST_RATE, 260), 0.45)
				rec.burst = true
				rec.burstAt = os.clock()
				-- the printer sulks for a while after
				task.delay(6, function()
					if core.Parent then
						local s = tonerEmitter(core, "GRR_Smoulder", 1.4, 2)
						puff(s, 6, 8)
					end
				end)
			else
				local r = rootOf(plr)
				from = (if r then r.Position else FLOOR_CENTRE) + Vector3.new(0, 12, 0)
				warn("[OfficeComedy] PRN_Printer not found; the toner comes from the ceiling")
			end
			task.wait(0.25)
			if not alive() then return end
			if not self:_tonerShot(from, plr, alive) then rec.done = true return end
			-- it lands
			local char = plr.Character
			-- the splat: flecks off the chest (not the face), then the coat
			local head = char and (char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso") or char:FindFirstChild("Head")) :: BasePart?
			if head then
				local e = tonerEmitter(head, "GRR_Splat", 2.6, 10)
				puff(e, 240, 0.35)
				task.delay(4, function() if e.Parent then e:Destroy() end end)
			end
			if not self:_tonerOn(plr) then rec.done = true return end
			rec.hit = true
			rec.hitAt = os.clock()
			-- and the bottle drops off them and rolls away
			rec.bottle = self:_whiteOutBottle(plr)
			rec.bottleFrom = rec.bottle and rec.bottle:GetPivot().Position
			-- the photographer: the teddy bear (playtest 2026-10-03, W2: it is
			-- the Ted 2 scene). Out of the lift, up to them, two flashes.
			task.wait(num(G.PHOTO_DELAY, 2))
			if not alive() then return end
			self:_liftPulse(2.5)
			task.wait(1.1)
			if not alive() then return end
			-- OCT6 F6: the owner's catalog teddy when it is built, else the old bear
			local m: any, rig: any = buildTeddy()
			if not m then m, rig = buildBear() end
			rec.teddy = m:GetAttribute("Teddy") == true
			m:SetAttribute("BSVictim", plr.Name)
			m:PivotTo(CFrame.lookAt(self.liftOut, Vector3.new(FLOOR_CENTRE.X, 0, FLOOR_CENTRE.Z)))
			m.Parent = self:_stageFolder()
			self:_track(m)
			rec.photographer = m
			rec.bear = true
			local aliveM = function() return alive() and m.Parent ~= nil end
			local reach = num(G.PHOTO_REACH, 4.5)
			local speed = num(G.BEAR_SPEED, 5)
			-- (2026-10-21): he went to where she stood when the event started,
			-- then to later stale spots (one whole path per look, four looks).
			-- Chase re-plans to her LIVE position every CHECK_EVERY s while he
			-- walks, never finishes a leg to an old spot, and gives up after
			-- MAX_FAILS unreachable looks (he photographs from where he is).
			rec.chase = {}
			local _, why = Chase.run(self, m, {
				target = function()
					local r = rootOf(plr)
					return if r then r.Position else nil
				end,
				alive = aliveM,
				reach = reach + 0.2,
				slack = 0.6,
				radii = { reach - 1, reach, reach + 1.5, reach + 3 },
				move = function(path, legAlive) return bearWalk(self, m, path, speed, legAlive) end,
				deadline = num(G.CHASE_SECONDS, 25),
				stats = rec.chase,
			})
			rec.chaseWhy = why
			if not aliveM() then return end
			local root = rootOf(plr)
			if root then
				rec.reached = flat(root.Position - m:GetPivot().Position).Magnitude
				self:_face(m, root.Position, 0.3)
			end
			local flash = bearPhoneUp(m, rig)
			task.wait(0.6)
			for _ = 1, 2 do
				if not aliveM() or not flash then break end
				if sfx("PHOTO_FLASH", flash) then rec.flashSounds = (rec.flashSounds or 0) + 1 end
				flashOnce(flash)
				rec.photographed += 1
				task.wait(0.45)
			end
			if not aliveM() then return end
			-- every screen: the bear's phone. He types GRR MONDAYS into
			-- FACEPLATE (an original, unbranded feed) with their photo, and
			-- presses SEND; the post goes up and the likes come in. Drawn on
			-- the game's own phone (OfficeComedy.client -> UI/Phone). No banner.
			local display = Names.upperForUser(plr.Name)
			local fpHold = num(G.FACEPLATE_HOLD, 11)
			local post = { kind = "faceplate", userId = plr.UserId, display = display, who = plr.Name,
				text = G.POST or "GRR MONDAYS", poster = G.POSTER or "the bear", handle = G.HANDLE or "@bear_from_marketing",
				likes = math.random(1800, 9400), comments = G.COMMENTS or { "who is this", "printer 1, new guy 0", "seen." },
				hold = fpHold }
			self.remote:FireAllClients(post)
			table.insert(self.fxLog, { at = os.clock(), kind = "faceplate", p = { who = plr.Name, text = post.text } })
			rec.faceplate = true
			rec.faceplateAt = os.clock()
			task.wait(fpHold)
			if not aliveM() then return end
			-- then the TV: their face, covered, captioned. No banner.
			local hold = num(G.TV_HOLD, 12)
			local packet = { kind = "throwback", userId = plr.UserId, display = display,
				-- P1 (2026-10-04): a shorter caption and footer, so the TV's
				-- TextScaled lines measure 14+ px on screen from a desk (the
				-- old ones measured ~14 and ~9; ISSUES). Config.CAPTION is
				-- the old long line, kept for reference only.
				head = "#GRRMONDAYS", caption = G.TV_CAPTION or "First day. The printer was waiting.",
				foot = G.BEAR_FOOT or "BY THE BEAR", toner = true, hold = hold }
			self.remote:FireAllClients(packet)
			table.insert(self.fxLog, { at = os.clock(), kind = "throwback", p = { who = plr.Name, head = packet.head, toner = true } })
			rec.tv = true
			rec.tvAt = os.clock()
			task.wait(2.5)
			if not aliveM() then return end
			-- he puts the phone away and goes back down
			bearPhoneDown(m, rig)
			local nav = self:_nav(1.6)
			local here = flat(m:GetPivot().Position)
			local path = self:_plan(nav, here, self.liftOut) or { here, self.liftOut }
			if not bearWalk(self, m, path, speed, aliveM) then return end
			self:_liftPulse(2.0)
			task.wait(0.9)
			if not aliveM() then return end
			bearWalk(self, m, { flat(m:GetPivot().Position), self.liftIn }, speed, aliveM)
			if m.Parent then m:Destroy() end
			self:_untrack(m)
			rec.done = true
		end)
		return plr
	end

	-- ═══════════════════════════════════════════════════════════════════
	-- ANOTHER MANGO
	-- ═══════════════════════════════════════════════════════════════════
	local MANGO_SKIN = Color3.fromRGB(236, 150, 40)
	local MANGO_BLUSH = Color3.fromRGB(196, 74, 46)

	local function buildMango(): Model
		-- Batch 12: the Blender mango (kidney shape, blush, stem, a leaf)
		local mesh = PropMesh and PropMesh.clone("MNG_Mango")
		if mesh then
			mesh.Name = "MNG_Mango"
			return mesh
		end
		local m = Instance.new("Model")
		m.Name = "MNG_Mango"
		local body = part({ Name = "MNG_Body", Size = Vector3.new(0.62, 0.5, 0.82), Color = MANGO_SKIN,
			Material = Enum.Material.SmoothPlastic, CFrame = CFrame.new(0, 0.25, 0) })
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = body
		body.Parent = m
		local blush = part({ Name = "MNG_Blush", Size = Vector3.new(0.5, 0.36, 0.5), Color = MANGO_BLUSH,
			Material = Enum.Material.SmoothPlastic, CFrame = CFrame.new(0.1, 0.33, 0.12) })
		local mesh2 = Instance.new("SpecialMesh")
		mesh2.MeshType = Enum.MeshType.Sphere
		mesh2.Parent = blush
		blush.Parent = m
		part({ Name = "MNG_Stem", Size = Vector3.new(0.06, 0.1, 0.06), Color = Color3.fromRGB(86, 70, 40),
			CFrame = CFrame.new(0, 0.52, -0.3) }).Parent = m
		m.PrimaryPart = body
		m.WorldPivot = CFrame.new()
		return m
	end
	SetPieces.buildMango = buildMango

	local function buildKnife(): BasePart
		local blade = part({ Name = "MNG_Knife", Size = Vector3.new(0.05, 0.12, 0.9), Color = Color3.fromRGB(200, 204, 210),
			Material = Enum.Material.Metal, Reflectance = 0.3 })
		local handle = part({ Name = "MNG_KnifeHandle", Size = Vector3.new(0.09, 0.16, 0.5), Color = Color3.fromRGB(30, 30, 34),
			CFrame = blade.CFrame * CFrame.new(0, 0, 0.68) })
		handle.Parent = blade
		weldTo(blade, handle)
		-- Batch 12: the Blender knife over the two Parts (tip to -Z)
		if PropMesh and PropMesh.attach("MNG_Knife", blade, { ref = "MNG_KnifeBlade" }) then
			blade.Transparency = 1
			handle.Transparency = 1
		end
		return blade
	end

	-- The spare desk: not a trader's station, not the printer's. Falls back
	-- to any desk.
	function SetPieces:_spareDesk(): any?
		local desks = self:_desks()
		local printer = self:_printer()
		local pPos = printer and printer:GetPivot().Position
		local pick = nil
		for _, d in ipairs(desks) do
			local station = d.model.Parent and string.find(d.model.Parent.Name, "TraderStation") ~= nil
			local printerDesk = pPos ~= nil and flat(d.top.Position - pPos).Magnitude < 4
			if not station and not printerDesk then pick = d break end
		end
		return pick or desks[1]
	end

	--[[
		W3 (playtest 2026-10-03): ANOTHER MANGO in the MIDDLE of the open
		floor. The spare desk was in a side room and the crowd's walk-ins fell
		back to a straight line when the planner found no route — through the
		wall. Now a small table is put out on the open floor (the clearest
		spot nearest the floor's centre that the lift can route to, with room
		round it for the crowd), and nobody walks without a planned route.
		The table is Parts (MNG_Table: a Blender TODO), parented OUTSIDE the
		stage folder so the route planner treats it as an obstacle; tracked,
		so it goes at the bell with the mango.
	]]
	function SetPieces:_mangoTable(): any?
		local params, rparams = self:_overlapParams(), self:_rayParams()
		-- the table's height: a real desk's surface if there is one
		local surface = 2.5
		local real = self:_desks()[1]
		if real then surface = real.top.Position.Y + real.top.Size.Y / 2 end
		local nav = self:_nav(1.6)
		local cands = {}
		for _, r in ipairs({ 0, 2, 4, 6, 8, 10, 12, 14, 16, 18 }) do
			local n = if r == 0 then 1 else math.floor(r * 1.6)
			for i = 0, n - 1 do
				local a = i / math.max(n, 1) * math.pi * 2
				table.insert(cands, FLOOR_CENTRE + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r))
			end
		end
		local at = nil
		for _, c in ipairs(cands) do
			-- the table plus a ring for the intern and the front of the crowd
			local box = CFrame.new(c.X, 0.35 + 1.8, c.Z)
			if self:_boxClear(box, Vector3.new(9, 3.6, 9), params) and self:_floorUnder(c.X, c.Z, rparams)
				and self:_plan(nav, self.liftOut, c + Vector3.new(0, 0, 3)) then
				at = c
				break
			end
		end
		if not at then return nil end
		local m = Instance.new("Model")
		m.Name = "MNG_Table"
		local wood = Color3.fromRGB(92, 66, 46)
		local top = part({ Name = "MNG_TableTop", Size = Vector3.new(3.2, 0.18, 2.0), Color = wood,
			Material = Enum.Material.WoodPlanks, CanCollide = true, CanQuery = true,
			CFrame = CFrame.new(at.X, surface - 0.09, at.Z) })
		top.Parent = m
		for _, sx in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				local leg = part({ Name = "MNG_TableLeg", Size = Vector3.new(0.16, surface - 0.18, 0.16),
					Color = Color3.fromRGB(40, 40, 44), Material = Enum.Material.Metal, CanCollide = true, CanQuery = true,
					CFrame = CFrame.new(at.X + sx * 1.45, (surface - 0.18) / 2, at.Z + sz * 0.85) })
				leg.Parent = m
			end
		end
		m.PrimaryPart = top
		-- Batch 12: the Blender table, fitted to this height; the Parts stay
		-- as its (invisible) colliders, which the route planner walks round
		local mesh = PropMesh and PropMesh.clone("MNG_Table")
		if mesh then
			PropMesh.fit(mesh, Vector3.new(3.2, surface, 2.0))
			mesh:PivotTo(CFrame.new(at.X, 0, at.Z))
			mesh.Name = "MNG_TableMesh"
			mesh.Parent = m
			for _, p in ipairs(m:GetChildren()) do
				if p:IsA("BasePart") then p.Transparency = 1 end
			end
		end
		m.Parent = workspace
		self:_track(m)
		return { model = m, top = top, centre = at }
	end

	-- Clear floor `dist` studs off the desk's edge, the side nearest the room.
	function SetPieces:_besideDesk(top: BasePart, dist: number): (Vector3?, Vector3?)
		local params, rparams = self:_overlapParams(), self:_rayParams()
		local c = flat(top.Position)
		local half = math.max(top.Size.X, top.Size.Z) / 2
		local opts = {}
		for i = 0, 15 do
			local a = i * math.pi / 8
			local dir = Vector3.new(math.cos(a), 0, math.sin(a))
			local p = c + dir * (half + dist)
			table.insert(opts, { p = p, d = (p - flat(FLOOR_CENTRE)).Magnitude })
		end
		table.sort(opts, function(x, y) return x.d < y.d end)
		for _, o in ipairs(opts) do
			if self:_spotClear(o.p, 1.4, params, rparams) then return o.p, c end
		end
		return opts[1].p, c
	end

	-- Clear spots in an arc round `centre`, on the side `away` points to.
	function SetPieces:_arc(centre: Vector3, away: Vector3, n: number): { Vector3 }
		local params, rparams = self:_overlapParams(), self:_rayParams()
		local out = {}
		local base = math.atan2(away.Z, away.X)
		for _, r in ipairs({ 5, 6.8, 8.6, 10.4 }) do
			local steps = math.max(5, math.floor(r * 1.4))
			for i = 0, steps - 1 do
				local a = base + (i / (steps - 1) - 0.5) * math.rad(200)
				local p = centre + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
				local ok = true
				for _, q in ipairs(out) do
					if (q - p).Magnitude < 2.2 then ok = false break end
				end
				if ok and self:_spotClear(p, 1.6, params, rparams) then table.insert(out, p) end
				if #out >= n then return out end
			end
		end
		return out
	end

	local LAUGH_KINDS = { "double", "back", "double", "stagger" }

	-- One frame of a laugh. `k` is the kind, `t` the time, `ph` this rig's phase.
	local function laughPose(j: any, k: string, t: number, ph: number)
		local s = math.sin(t * 11 + ph)          -- the shake
		local slow = math.sin(t * 1.3 + ph)      -- the sway
		-- hands on the stomach: upper arms twisted in, forearms folded across
		-- (measured on NPC_Waiter: these put both hands 0.13 off the middle,
		-- just in front of the stomach; the Y twist is what brings them in)
		setJoint(j, "RightShoulder", CFrame.Angles(math.rad(4 * s), math.rad(80), math.rad(-10)))
		setJoint(j, "LeftShoulder", CFrame.Angles(math.rad(4 * s), math.rad(-80), math.rad(10)))
		setJoint(j, "RightElbow", CFrame.Angles(math.rad(100), 0, 0))
		setJoint(j, "LeftElbow", CFrame.Angles(math.rad(100), 0, 0))
		if k == "back" then
			setJoint(j, "Waist", CFrame.Angles(math.rad(18 + 5 * s), 0, math.rad(4 * slow)))
			setJoint(j, "Neck", CFrame.Angles(math.rad(22 + 4 * s), 0, 0))
		elseif k == "stagger" then
			setJoint(j, "Waist", CFrame.Angles(math.rad(-30 - 8 * s), 0, math.rad(12 * slow)))
			setJoint(j, "Neck", CFrame.Angles(math.rad(10), 0, 0))
			setJoint(j, "RightKnee", CFrame.Angles(math.rad(-18), 0, 0))
			setJoint(j, "LeftKnee", CFrame.Angles(math.rad(-10), 0, 0))
		else
			-- bent double
			setJoint(j, "Waist", CFrame.Angles(math.rad(-48 - 9 * s), 0, math.rad(5 * slow)))
			setJoint(j, "Neck", CFrame.Angles(math.rad(18 + 3 * s), 0, 0))
		end
	end

	function SetPieces:anotherMango(): boolean
		local cur = self.mangoRec
		if cur and not cur.done and cur.token == self.dressToken then return false end
		local desk = self:_mangoTable() or self:_spareDesk()
		if not desk then
			warn("[OfficeComedy] ANOTHER MANGO: no desk")
			return false
		end
		local token = self.dressToken
		local laughFor = num(M.LAUGH, 12)
		local rec = { token = token, desk = desk.model, intern = nil, crowd = {}, cut = 0, asked = false,
			laughing = false, laughStart = nil, laughEnd = nil, maxBend = {}, second = false, done = false,
			lines = {} }
		self.mangoRec = rec
		task.spawn(function()
			local alive = function() return self.dressToken == token and self.mangoRec == rec end
			local spot, deskC = self:_besideDesk(desk.top, num(M.STAND_OFF, 1.1))
			if not spot or not deskC then rec.done = true return end
			-- the mango, on the desk, near his side
			local mango = buildMango()
			local mcf = self:_deskSpot(desk.top, mango, spot)
			mango:PivotTo(mcf)
			mango.Parent = self:_stageFolder()
			self:_track(mango)
			rec.mango = mango
			-- the crowd and the intern come up together; he goes first
			local away = flat(spot - deskC)
			away = if away.Magnitude > 0.1 then away.Unit else Vector3.new(0, 0, 1)
			-- every walk-in is planned BEFORE anybody spawns; a spot the lift
			-- cannot route to is dropped (no straight-line fallback through walls)
			local nav = self:_nav(1.6)
			local internPath = self:_plan(nav, self.liftOut, spot)
			if not internPath then rec.done = true return end
			local crowdSpots, crowdRoutes = {}, {}
			for _, p in ipairs(self:_arc(spot, away, math.floor(num(M.CROWD, 8)) + 4)) do
				if #crowdSpots >= math.floor(num(M.CROWD, 8)) then break end
				local path = self:_plan(nav, self.liftOut, p)
				if path then
					table.insert(crowdSpots, p)
					table.insert(crowdRoutes, path)
				end
			end
			rec.routes = { internPath }
			for _, r in ipairs(crowdRoutes) do table.insert(rec.routes, r) end
			rec.tableAt = desk.centre
			local cast = M.CAST or { "NPC_Waiter", "INT_Intern", "NPC_BottleGirl", "NPC_Pitchman", "INT_Intern",
				"NPC_BottleGirl_2", "SEC_Agent", "NPC_Bodyguard" }
			local arrived = 0
			local function bring(tpl: string, path: { Vector3 }, look: Vector3, onIn: (Model) -> ())
				local m = self:_visitor(tpl, alive, num(M.WALK_SPEED, 12))
				if not m then return end
				onIn(m)
				local aliveM = function() return alive() and m.Parent ~= nil end
				if not self:_walkPath(m, path, aliveM) then return end
				self:_face(m, look, 0.3)
				arrived += 1
			end
			task.spawn(bring, "INT_Intern", internPath, deskC, function(m)
				rec.intern = m
				m:SetAttribute("MangoIntern", true)
				-- his walk-up music (stopped before his line)
				if mogFor("ANOTHER_MANGO") then rec.mog = sfx("MOG", m, { exclusive = "MOG" }) end
			end)
			for i, p in ipairs(crowdSpots) do
				local tpl = cast[(i - 1) % #cast + 1]
				task.spawn(function()
					task.wait(0.35 * i)
					bring(tpl, crowdRoutes[i], spot, function(m) table.insert(rec.crowd, m) end)
				end)
			end
			-- everybody in place (or a deadline)
			local want = #crowdSpots + 1
			local dl = os.clock() + 30
			while alive() and arrived < want and os.clock() < dl do task.wait(0.25) end
			if not alive() or not rec.intern or not rec.intern.Parent then rec.done = true return end
			local m = rec.intern
			-- the attempt: knife in the right hand, a sawing arm
			local j = joints(m)
			still(m)
			local hand = m:FindFirstChild("RightHand") :: BasePart?
			setJoint(j, "RightShoulder", CFrame.Angles(math.rad(70), 0, 0))
			setJoint(j, "LeftShoulder", CFrame.Angles(math.rad(55), 0, math.rad(20)))
			setJoint(j, "Waist", CFrame.Angles(math.rad(-14), 0, 0))
			task.wait()
			if hand then
				local knife = buildKnife()
				knife.CFrame = hand.CFrame * CFrame.new(0, -0.2, -0.45)
				knife.Parent = m
				weldTo(hand, knife)
				rec.knife = knife
			end
			local sawFor = num(M.SAW, 5)
			local t0 = os.clock()
			while alive() and m.Parent and os.clock() - t0 < sawFor do
				local t = os.clock() - t0
				setJoint(j, "RightElbow", CFrame.Angles(math.rad(45 + 30 * math.sin(t * 9)), 0, 0))
				rec.cut += 1
				task.wait(0.05)
			end
			if not alive() then return end
			-- it shoots off the desk
			local from = mango:GetPivot()
			local rp = self:_rayParams()
			local land = flat(from.Position) + away * 2.6
			local hit = workspace:Raycast(land + Vector3.new(0, 4, 0), Vector3.new(0, -10, 0), rp)
			local floorY = if hit then hit.Position.Y else 0
			local to = CFrame.new(land.X, floorY, land.Z) * CFrame.Angles(0, 1.1, math.rad(80))
			local s0 = os.clock()
			while mango.Parent do
				local a = math.clamp((os.clock() - s0) / 0.5, 0, 1)
				mango:PivotTo(from:Lerp(to, a) * CFrame.new(0, math.sin(a * math.pi) * 1.2, 0))
				if a >= 1 then break end
				task.wait()
			end
			rec.mangoOnFloor = true
			setJoint(j, "RightElbow", CFrame.Angles(math.rad(40), 0, 0))
			task.wait(1.4)
			if not alive() then return end
			-- he asks, nicely
			local head = m:FindFirstChild("Head") :: BasePart?
			local nearest = rec.crowd[1]
			if nearest then self:_face(m, nearest:GetPivot().Position, 0.3) end
			if rec.mog then
				if SoundBank then SoundBank.stop(rec.mog, 0.4) end
				rec.mogStoppedAt = os.clock()
				task.wait(0.4)
				if not alive() then return end
			end
			-- his line: the sound, and the bubble as it starts
			local line = sfx("MANGO_LINE", head)
			rec.lineSound = line ~= nil
			rec.lineAt = os.clock()
			if line then
				task.wait(tonumber(((Config :: any).SOUND_USE or {}).MANGO_BUBBLE_AT) or 0.15)
				if not alive() then return end
			end
			self:_say(head, M.ASK or "Can I get another mango?")
			rec.asked = true
			table.insert(rec.lines, M.ASK or "Can I get another mango?")
			task.wait(num(M.BEAT, 1.3))
			if not alive() then return end
			-- the floor collapses
			local laughers = {}
			for i, c in ipairs(rec.crowd) do
				if c.Parent then
					still(c)
					table.insert(laughers, { m = c, j = joints(c), k = LAUGH_KINDS[(i - 1) % #LAUGH_KINDS + 1],
						ph = math.random() * 6, waist = nil })
				end
			end
			rec.laughers = #laughers
			rec.laughing = true
			rec.laughStart = os.clock()
			-- the crowd's laugh: staggered, each from a different NPC, each a
			-- slightly different pitch (the bank's pitchVar)
			rec.laughSounds = 0
			for k, at in ipairs(((Config :: any).SOUND_USE or {}).MANGO_LAUGH_AT or { 0, 3.2, 7.0 }) do
				task.delay(at, function()
					if not alive() or #laughers == 0 then return end
					local L = laughers[(k - 1) % #laughers + 1]
					if L.m.Parent and sfx("MANGO_LAUGH", L.m) then rec.laughSounds += 1 end
				end)
			end
			local lines = M.LAUGH_LINES or { "HAHAHAHA" }
			local nextLine = os.clock() + 0.3
			local li = 0
			while alive() and os.clock() - rec.laughStart < laughFor do
				local t = os.clock() - rec.laughStart
				for _, L in ipairs(laughers) do
					if L.m.Parent then
						laughPose(L.j, L.k, t, L.ph)
						local w = L.j.Waist
						if w and w.att then
							local rx = w.att.CFrame:ToObjectSpace(w.base):ToEulerAnglesXYZ()
							L.bend = math.max(L.bend or 0, math.abs(rx))
						end
					end
				end
				if os.clock() >= nextLine and #laughers > 0 then
					li += 1
					local L = laughers[math.random(1, #laughers)]
					local line = lines[(li - 1) % #lines + 1]
					self:_say(L.m:FindFirstChild("Head") :: BasePart?, line)
					table.insert(rec.lines, line)
					nextLine = os.clock() + num(M.LINE_GAP, 1.1)
				end
				task.wait(0.06)
			end
			rec.laughEnd = os.clock()
			rec.laughing = false
			for _, L in ipairs(laughers) do
				table.insert(rec.maxBend, L.bend or 0)
				rest(L.j)
				unstill(L.m)
			end
			if not alive() then return end
			-- quiet. Then the waiter brings him another one.
			task.wait(1.6)
			if not alive() then return end
			local waiter = nil
			for _, c in ipairs(rec.crowd) do
				if c.Parent and c.Name == "NPC_Waiter" then waiter = c break end
			end
			local mango2 = buildMango()
			mango2.Name = "MNG_Mango2"
			if waiter then
				local aliveW = function() return alive() and waiter.Parent ~= nil end
				local nav = self:_nav(1.6)
				local here = waiter:GetPivot().Position
				local stand = spot + (flat(here - spot).Unit * 2.0)
				local path = self:_plan(nav, here, stand)
				-- no route, no walk: he hands it over from where he stands
				if path then self:_walkPath(waiter, path, aliveW) end
				if aliveW() then self:_face(waiter, deskC, 0.3) end
			end
			if not alive() then return end
			local cf2 = self:_deskSpot(desk.top, mango2, spot)
			mango2:PivotTo(cf2)
			mango2.Parent = self:_stageFolder()
			self:_track(mango2)
			rec.mango2 = mango2
			rec.second = true
			if m.Parent then
				self:_face(m, (waiter and waiter.Parent and waiter:GetPivot().Position) or deskC, 0.3)
				self:_say(head, M.THANKS or "Thank you.")
				table.insert(rec.lines, M.THANKS or "Thank you.")
			end
			task.wait(1.5)
			if not alive() then return end
			-- everybody goes back to work; he goes back to the mango
			local leaving = 0
			for _, c in ipairs(rec.crowd) do
				if c.Parent then
					leaving += 1
					task.spawn(function()
						self:_visitorLeave(c, function() return alive() and c.Parent ~= nil end)
						leaving -= 1
					end)
				end
			end
			if m.Parent then self:_face(m, deskC, 0.3) end
			local t1 = os.clock()
			while alive() and m.Parent and os.clock() - t1 < num(M.SECOND_SAW, 8) do
				setJoint(j, "RightElbow", CFrame.Angles(math.rad(45 + 30 * math.sin((os.clock() - t1) * 9)), 0, 0))
				task.wait(0.05)
			end
			if not alive() then return end
			if rec.knife and rec.knife.Parent then rec.knife:Destroy() end
			rest(j)
			unstill(m)
			self:_visitorLeave(m, function() return alive() and m.Parent ~= nil end)
			rec.done = true
		end)
		return true
	end

	-- ═══════════════════════════════════════════════════════════════════
	-- REPLY ALL
	-- ═══════════════════════════════════════════════════════════════════
	function SetPieces:replyAll(sender: Player?, lineIndex: number?): Player?
		local plr = sender
		if not plr then
			local pool = Players:GetPlayers()
			if #pool == 0 then return nil end
			plr = pool[math.random(1, #pool)]
		end
		if not plr then return nil end
		local lines = R.LINES or {}
		if #lines == 0 then return nil end
		-- not the same line twice in a run, while there are lines left
		self.replyUsed = self.replyUsed or {}
		local idx = lineIndex
		if not idx then
			local fresh = {}
			for i = 1, #lines do if not self.replyUsed[i] then table.insert(fresh, i) end end
			if #fresh == 0 then table.clear(self.replyUsed) for i = 1, #lines do table.insert(fresh, i) end end
			idx = fresh[math.random(1, #fresh)]
		end
		idx = math.clamp(math.floor(idx :: number), 1, #lines)
		self.replyUsed[idx] = true
		local row = lines[idx]
		local token = self.dressToken
		self.replyMail = (self.replyMail or 0) + 1
		local mailId = self.replyMail
		local from = Names.upperForUser(plr.Name)
		local rec = { sender = plr.Name, line = idx, subject = row[1], body = row[2], token = token,
			sent = {}, done = false }
		self.replyRec = rec
		local function send(p: any)
			p.kind = "replyAll"
			p.mail = mailId
			p.hold = num(R.HOLD, 14)
			self.remote:FireAllClients(p)
			table.insert(rec.sent, p)
			table.insert(self.fxLog, { at = os.clock(), kind = "replyAll", p = p })
			if #self.fxLog > 40 then table.remove(self.fxLog, 1) end
		end
		send({ step = "mail", from = from, to = R.TO or "ALL STAFF (214)", subject = row[1], body = row[2],
			who = plr.Name })
		task.spawn(function()
			local alive = function() return self.dressToken == token and self.replyRec == rec end
			task.wait(num(R.RECALL_AFTER, 5))
			if not alive() then return end
			send({ step = "recall", from = from, to = R.TO or "ALL STAFF (214)", subject = "RECALL: " .. row[1],
				body = (R.RECALL or "%s would like to recall the message."):format(from), who = plr.Name })
			-- somebody else replies all too, if there is somebody else
			local others = {}
			for _, p in ipairs(Players:GetPlayers()) do if p ~= plr then table.insert(others, p) end end
			task.wait(num(R.REPLY_AFTER, 4))
			if not alive() then return end
			local replies = R.REPLIES or { "Please remove me from this list." }
			local other = if #others > 0 then others[math.random(1, #others)] else nil
			send({ step = "reply", from = if other then Names.upperForUser(other.Name) else (R.IT or "IT SUPPORT"),
				to = R.TO or "ALL STAFF (214)", subject = if string.sub(row[1], 1, 3) == "RE:" then row[1] else "RE: " .. row[1],
				body = if other then replies[math.random(1, #replies)] else (R.IT_LINE or "Please stop replying all."),
				who = if other then other.Name else nil })
			rec.done = true
		end)
		return plr
	end

	-- ═══════════════════════════════════════════════════════════════════
	-- the schedule, and the restores
	-- ═══════════════════════════════════════════════════════════════════
	function SetPieces:_officeSchedule(day: number)
		self.officeDayToken = (self.officeDayToken or 0) + 1
		local dayToken = self.officeDayToken
		local plan = { day = day }
		self.officePlan = plan
		local dayLen = Config.PHASE_DURATION.TRADING or 300
		--[[
			OCT4 P2: at the planned time each one ASKS the EventDirector
			(Services/EventDirector) and waits its turn if refused (another
			event on the floor, a margin call, the quiet minute...), for at
			most EVENT_DIRECTOR.MAX_DEFER. GRR MONDAYS reserves its budget
			slot when it is planned: it is day 1's signature. With no
			director module it fires on time, as before.
		]]
		local function director(): any?
			local ok, d = pcall(function()
				local m = script.Parent:FindFirstChild("EventDirector")
				return if m then (require(m) :: any).get() else nil
			end)
			return if ok then d else nil
		end
		local function at(t: number, fn: () -> (), kind: string?, opts: any?)
			task.delay(t, function()
				if self.officeDayToken ~= dayToken or not self.trading then return end
				if self:_officeQuiet() then
					if opts and opts.onDrop then opts.onDrop("quiet") end
					return
				end
				local function run()
					local ok, err = pcall(fn)
					if not ok then warn("[OfficeComedy] " .. tostring(err)) end
				end
				local d = kind and director()
				if not d then run() return end
				d:defer(kind :: string, nil, opts, function()
					return self.officeDayToken == dayToken and self.trading and not self:_officeQuiet()
				end, run)
			end)
		end
		-- GRR MONDAYS: the first day of a run, and only then.
		-- OCT6 F1: and only on SOME runs. The EventDirector rolls it once per
		-- run (RUN_BEATS.GRR_CHANCE, never two runs in a row); it was every
		-- run, which is half of "the same events". The toner never lands on
		-- last run's victim when anyone else is on the floor.
		local d0 = day == 1 and director() or nil
		local runPlan = d0 and (d0 :: any):runPlan() or nil
		local grrThisRun = if runPlan then runPlan.grr == true
			else self.rng:NextNumber() < num((((Config :: any).EVENT_DIRECTOR or {}).RUN_BEATS or {}).GRR_CHANCE, 1)
		if day == 1 and G.ENABLED ~= false and grrThisRun then
			plan.grr = self.rng:NextNumber(num(G.AT_MIN, 25), num(G.AT_MAX, 55))
			local d = director()
			local reserved = d ~= nil and d:reserve("GRR_MONDAYS")
			at(plan.grr, function()
				local pool = {}
				for _, p in ipairs(Players:GetPlayers()) do
					if rootOf(p) and not (p.Name == self.grrLastVictim and #Players:GetPlayers() > 1) then
						table.insert(pool, p)
					end
				end
				local pick = if #pool > 0 then pool[self.rng:NextInteger(1, #pool)] else nil
				local got = self:grrMondays(pick)
				if got then self.grrLastVictim = got.Name end
			end, "GRR_MONDAYS", { reserved = reserved or nil })
		end
		-- ANOTHER MANGO: once a run, not on day 1 (the printer has that one)
		if day >= num(M.MIN_DAY, 2) and not self.mangoThisRun and M.ENABLED ~= false
			and self.rng:NextNumber() < num(M.CHANCE, 0.45) then
			self.mangoThisRun = true
			plan.mango = self.rng:NextNumber(num(M.AT_MIN, 60), math.min(num(M.AT_MAX, 180), dayLen - 60))
			-- refused all day: it may roll again on a later day
			at(plan.mango, function() self:anotherMango() end, "ANOTHER_MANGO",
				{ onDrop = function() self.mangoThisRun = false end })
		end
		-- REPLY ALL: any day
		if R.ENABLED ~= false and self.rng:NextNumber() < num(R.CHANCE, 0.5) then
			plan.reply = self.rng:NextNumber(num(R.AT_MIN, 40), math.min(num(R.AT_MAX, 230), dayLen - 30))
			at(plan.reply, function() self:replyAll() end, "REPLY_ALL")
		end
	end

	local baseOnPhase = SetPieces.onPhase
	function SetPieces:onPhase(phase: string, payload: any)
		local was = self.trading
		baseOnPhase(self, phase, payload)
		if was and not self.trading then
			-- the bell: the toner comes off with everything else
			self.officeDayToken = (self.officeDayToken or 0) + 1
			self:_tonerOffAll("bell")
		end
		if phase == PHASE.LOBBY or phase == PHASE.COLLAPSE or phase == ((PHASE :: any).CASHOUT or "CASHOUT") then
			self.officeDayToken = (self.officeDayToken or 0) + 1
			self:_tonerOffAll("run end")
			self.mangoThisRun = false
			self.replyUsed = nil
		end
		if phase == PHASE.PREP and typeof(payload) == "table" and payload.newRun then
			self.mangoThisRun = false
			self.replyUsed = nil
			self:_tonerOffAll("run end")
		end
		if self.trading and not was then
			local day = if typeof(payload) == "table" then tonumber(payload.day) else nil
			self:_officeSchedule(day or 0)
		end
	end

	-- leaving: the instance hooks this on first use (the class cannot know
	-- the instance), so it is connected with the first toner
	local baseTonerOn = SetPieces._tonerOn
	function SetPieces:_tonerOn(plr: Player): any?
		if not self._tonerLeaveConn then
			self._tonerLeaveConn = Players.PlayerRemoving:Connect(function(p)
				self:_tonerOff(p.Name, "left")
			end)
		end
		liveSetPieces = self
		return baseTonerOn(self, plr)
	end
end
