--!nonstrict
--[[
	StuntsFlex — OCT3 LANE D1 (docs/OCT3_BUILD_PLAN.md). Three LARP flex
	stunts, bought with Cash like every other `stunt` row, fired once a day
	through Stunts' own gate. An extension of Stunts' class, installed by a
	guarded block at the bottom of Stunts.luau (the StuntsMemes pattern): the
	ledger, the folder, the bell, the light show and the washes are Stunts'.
	If this file fails to load, the other stunts still work and these three
	refuse as NO SUCH STUNT.

	  SNAP        The cologne-ad finger snap, no brand. You rise from behind
	              your desk on a platform in a rented storm (sprinkler rain
	              out of a cloud, lightning, the storm light show and wash),
	              snap, and your outfit changes; three suits, then a gold one.
	              Three interns film it on their phones. A sign on the floor:
	              THE STORM WAS RENTED. No banner: the storm is the event.
	              The gold suit stays on until the bell.
	  MONEY_BELT  The Swiss smuggling scene. An intern mummified in prop cash
	              waddles from the lift to your desk (slow, rolling side to
	              side) and peels it off onto your desk one stack at a time.
	              Every stack says PROP. Banner: THE DEPOSIT HAS ARRIVED /
	              Switzerland was closed. The pile stays until the bell.
	  THE_PUMP    Gym pump x pump-and-dump. A gym-bro NPC walks over and puts
	              you on the floor for push-ups beside your desk. A ticker
	              named after you rallies on a board over the desk and your
	              arms inflate with it; when it dumps they deflate (an air
	              puff, a hiss if Config gives one). No banner.

	THE PUMP'S TICKER IS NOT A MARKET TICKER. It is drawn on the board and
	nowhere else. A stunt bought with Cash that moved a tradable price would
	break DESIGN.md §10a rule 3 ("cosmetics never touch the market") and rule
	5 (no purchased market advantage: the buyer would know a rally is coming).
	So the market APIs are deliberately not called.

	Everything is restored: the outfit (the original description, Wardrobe's
	welded cosmetics re-added, materials put back), the arm sizes (written
	back exactly), the shoulder poses (the base C0s), anchoring, WalkSpeed and
	friends, at the stunt's end, at the bell, on respawn and on leaving.

	Records the tests read: self.snaps[name], self.belts[name],
	self.pumps[name]. flexReport(name) returns a string.
]]

local Players = game:GetService("Players")
-- Batch 12 (2026-10-04): Blender meshes over the Parts props (shared/PropMesh);
-- the Parts version stays as the fallback
local PropMesh: any = (function()
	local ok, mod = pcall(function()
		return require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("PropMesh", 5) :: ModuleScript)
	end)
	return if ok then mod else nil
end)()

-- 2026-10-04: the owner's sounds (shared/SoundBank, Config.SOUND_USE)
local SoundBank: any = (function()
	local ok, mod = pcall(function()
		return require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("SoundBank", 5) :: ModuleScript)
	end)
	return if ok and mod then mod else nil
end)()
local function sfx(key: string, where: any?, opts: any?): Sound?
	if not SoundBank then return nil end
	local ok, s = pcall(SoundBank.playUse, key, where, opts)
	return if ok then s else nil
end

return function(Stunts: any, H: any)
	local brick, faceText, weldAt = H.brick, H.faceText, H.weldAt
	local armJoints, poseArms, still = H.armJoints, H.poseArms, H.still
	local num, flat = H.num, H.flat
	local Names, Config = H.Names, H.Config
	local FLEX = H.FLEX or {}
	local STUNT_IDS = H.STUNT_IDS
	local SHOW_COLOURS = H.SHOW_COLOURS
	local FLOOR_CENTRE = H.FLOOR_CENTRE or Vector3.new(3, 0, 0)

	local NAVY = Color3.fromRGB(16, 28, 50)
	local GOLD = Color3.fromRGB(245, 179, 1)
	local SUIT_GOLD = Color3.fromRGB(212, 175, 55)
	local WHITE = Color3.fromRGB(245, 245, 242)
	local UP = Color3.fromRGB(46, 204, 64)
	local DOWN = Color3.fromRGB(231, 76, 60)

	-- ── registration ──────────────────────────────────────────────────
	local MINE = { SNAP = "_snap", MONEY_BELT = "_moneyBelt", THE_PUMP = "_pump" }
	if STUNT_IDS then
		for id in pairs(MINE) do STUNT_IDS[id] = true end
	end
	if SHOW_COLOURS then
		SHOW_COLOURS.storm = { Color3.fromRGB(200, 225, 255), Color3.fromRGB(110, 160, 255), Color3.fromRGB(255, 255, 255) }
		SHOW_COLOURS.pump = { Color3.fromRGB(46, 204, 64), Color3.fromRGB(160, 255, 120), Color3.fromRGB(245, 179, 1) }
	end

	local function F(id: string): any
		return FLEX[id] or {}
	end

	local function rootOf(plr: Player): (BasePart?, Humanoid?)
		local c = plr.Character
		local hum = c and c:FindFirstChildOfClass("Humanoid")
		local root = c and c:FindFirstChild("HumanoidRootPart")
		if not hum or hum.Health <= 0 or not root then return nil, nil end
		return root :: BasePart, hum
	end

	local function smooth(x: number): number
		x = math.clamp(x, 0, 1)
		return x * x * (3 - 2 * x)
	end

	-- A SurfaceGui label sized in Scale (never a zoom-scaling billboard).
	local function scaleLabel(parent: Instance, text: string, pos: UDim2, size: UDim2, colour: Color3,
		align: Enum.TextXAlignment?, bg: Color3?): TextLabel
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = if bg then 0 else 1
		if bg then t.BackgroundColor3 = bg end
		t.BorderSizePixel = 0
		t.Position = pos
		t.Size = size
		t.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
		t.TextColor3 = colour
		t.TextXAlignment = align or Enum.TextXAlignment.Center
		t.TextWrapped = true   -- before TextScaled (the Luau trap list)
		t.TextScaled = true
		t.Text = text
		t.Parent = parent
		return t
	end

	local function surface(p: BasePart, face: Enum.NormalId, ppst: number?): SurfaceGui
		local g = Instance.new("SurfaceGui")
		g.Face = face
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = ppst or 60
		g.LightInfluence = 0
		g.Parent = p
		return g
	end

	-- ── holding a player still (anchored root, no walking) ────────────
	-- 2026-10-05: through SeatSafe (Sit = false until the seat is empty);
	-- the old weld:Destroy() could leave hum.SeatPart stuck on the chair
	local SeatSafe = require(script.Parent:WaitForChild("SeatSafe"))
	local function unseat(hum: Humanoid)
		SeatSafe.standUp(hum)
	end

	local function liftOf(hum: Humanoid, root: BasePart): number
		if hum.RigType == Enum.HumanoidRigType.R15 then
			return hum.HipHeight + root.Size.Y / 2
		end
		return root.Size.Y / 2 + 2
	end

	local function hold(hum: Humanoid, root: BasePart): any
		unseat(hum)
		local h = {
			hum = hum, root = root, walk = hum.WalkSpeed, jump = hum.JumpPower, jumpH = hum.JumpHeight,
			auto = hum.AutoRotate, stand = hum.PlatformStand, anchored = root.Anchored,
			lift = liftOf(hum, root),
		}
		hum.WalkSpeed = 0
		hum.JumpPower = 0
		hum.JumpHeight = 0
		hum.AutoRotate = false
		root.Anchored = true
		return h
	end

	-- Let go, standing upright on `at` (floor level) facing `look`.
	local function release(h: any, at: Vector3?, look: Vector3?)
		if not h or h.released then return end
		h.released = true
		local hum, root = h.hum, h.root
		if root and root.Parent then
			if at then
				local l = flat(look or root.CFrame.LookVector)
				if l.Magnitude < 0.1 then l = Vector3.new(0, 0, -1) end
				local p = at + Vector3.new(0, h.lift + 0.05, 0)
				root.CFrame = CFrame.lookAt(p, p + l.Unit)
			end
			root.Anchored = h.anchored
			root.AssemblyLinearVelocity = Vector3.zero
		end
		if hum and hum.Parent then
			hum.WalkSpeed = h.walk
			hum.JumpPower = h.jump
			hum.JumpHeight = h.jumpH
			hum.AutoRotate = h.auto
			hum.PlatformStand = h.stand
		end
	end

	-- Shoulder / elbow C0s of a player (Motor6D) or rig (AnimationConstraint).
	local function restoreArms(joints: { any }?)
		for _, j in ipairs(joints or {}) do
			if j.obj and j.obj.Parent then
				if j.kind == "att" then j.obj.CFrame = j.base else j.obj.C0 = j.base end
			end
		end
	end

	-- ── the wash, shared with the edit, the glow up and the party ─────
	-- one of ours that is still lit: its tint and seconds left
	function Stunts:_flexWash(): (string?, number?)
		local now = os.clock()
		for _, r in pairs(self.snaps or {}) do
			if r.stage ~= "done" then return "storm", math.max(r.until_ - now, 1) end
		end
		for _, r in pairs(self.belts or {}) do
			if r.washOn then return "gold", math.max((r.washUntil or now) - now, 1) end
		end
		return nil, nil
	end

	-- the wash goes off only when nobody's show still wants it
	function Stunts:_flexWashOff()
		local tint, secs = self:_flexWash()
		if tint then
			self.event:FireAllClients({ kind = "party", on = true, seconds = secs, tint = tint })
			return
		end
		if self.party ~= nil or next(self.edits or {}) ~= nil or next(self.glows or {}) ~= nil then return end
		self.event:FireAllClients({ kind = "party", on = false })
	end

	-- ═════════════════════════════════════════════════════════════════
	-- THE SNAP
	-- ═════════════════════════════════════════════════════════════════
	-- Layered clothing a suit replaces (shoes stay on).
	local CLOTHES = { Shirt = true, TShirt = true, Sweater = true, Jacket = true, Pants = true, Shorts = true, DressSkirt = true }
	local LAYER_ORDER = { Pants = 5, Shorts = 6, DressSkirt = 7, TShirt = 8, Shirt = 9, Sweater = 10, Jacket = 11 }
	local GOLD_PARTS = { "UpperTorso", "LowerTorso", "LeftUpperArm", "LeftLowerArm", "RightUpperArm", "RightLowerArm",
		"LeftUpperLeg", "LeftLowerLeg", "RightUpperLeg", "RightLowerLeg", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }

	-- The default wardrobe: NpcFactory's own catalog ids (classic shirt and
	-- pants, layered jackets), so nothing new has to load-test. Config wins.
	local DEFAULT_SUITS = {
		{ name = "PINSTRIPE", shirt = 5026215989, pants = 6829823768, layered = { { id = 12847660432, type = "Jacket" } } },
		{ name = "GREY", shirt = 15965613221, pants = 0, classicPants = 110129781473480,
		  layered = { { id = 8516648620, type = "Jacket" }, { id = 107959573733395, type = "Pants" } } },
		{ name = "BLACK TIE", shirt = 15498234102, pants = 110129781473480, layered = {} },
		{ name = "GOLD", shirt = 0, pants = 0, layered = {}, gold = true },
	}

	local function suits(): { any }
		local s = F("SNAP").SUITS
		if typeof(s) == "table" and #s > 0 then return s end
		return DEFAULT_SUITS
	end

	local function suitDesc(orig: HumanoidDescription, suit: any, rigid: boolean): HumanoidDescription
		local d = orig:Clone()
		local keep = {}
		for _, e in ipairs(d:GetAccessories(true)) do
			local tn = e.AccessoryType and e.AccessoryType.Name or ""
			if not (e.IsLayered and CLOTHES[tn]) then table.insert(keep, e) end
		end
		if not rigid then
			for _, l in ipairs(suit.layered or {}) do
				local ok, at = pcall(function() return (Enum.AccessoryType :: any)[l.type] end)
				if ok and at then
					table.insert(keep, { AssetId = l.id, AccessoryType = at, IsLayered = true, Order = LAYER_ORDER[l.type] or 10 })
				end
			end
		end
		d:SetAccessories(keep, true)
		d.Shirt = tonumber(suit.shirt) or 0
		d.Pants = tonumber(suit.pants) or 0
		-- OCT6 F3a: no layered trousers in a rigid (classic-only) snap
		if rigid and d.Pants == 0 and tonumber(suit.classicPants) then d.Pants = tonumber(suit.classicPants) :: number end
		d.GraphicTShirt = 0
		if suit.gold then
			d.TorsoColor = SUIT_GOLD
			d.LeftArmColor = SUIT_GOLD
			d.RightArmColor = SUIT_GOLD
			d.LeftLegColor = SUIT_GOLD
			d.RightLegColor = SUIT_GOLD
		end
		return d
	end

	-- White shirt front, black tie, gold lapels: what makes gold paint a suit.
	local function goldLapels(): Accessory
		local acc = Instance.new("Accessory")
		acc.Name = "SNP_GoldLapels"
		local h = Instance.new("Part")
		h.Name = "Handle"
		h.Size = Vector3.new(0.2, 0.2, 0.2)
		h.Transparency = 1
		h.CanCollide = false
		h.CanQuery = false
		h.CanTouch = false
		h.Massless = true
		h.Parent = acc
		local a = Instance.new("Attachment")
		a.Name = "NeckAttachment"
		a.CFrame = CFrame.new(0, 0.34, 0.26)
		a.Parent = h
		local function on(name: string, size: Vector3, colour: Color3, cf: CFrame, mat: Enum.Material?)
			local p = Instance.new("Part")
			p.Name = name
			p.Size = size
			p.Color = colour
			p.Material = mat or Enum.Material.SmoothPlastic
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.Massless = true
			p.CastShadow = false
			p.CFrame = cf
			p.Parent = h
			local w = Instance.new("Weld")
			w.Part0 = h
			w.Part1 = p
			w.C0 = cf
			w.Parent = p
		end
		on("Shirt", Vector3.new(0.62, 0.86, 0.10), WHITE, CFrame.new())
		on("Tie", Vector3.new(0.20, 0.74, 0.06), Color3.fromRGB(20, 20, 24), CFrame.new(0, -0.06, -0.06), Enum.Material.Fabric)
		on("Knot", Vector3.new(0.24, 0.18, 0.10), Color3.fromRGB(20, 20, 24), CFrame.new(0, 0.36, -0.05), Enum.Material.Fabric)
		for _, x in ipairs({ -0.52, 0.52 }) do
			on("Lapel", Vector3.new(0.44, 0.96, 0.10), SUIT_GOLD,
				CFrame.new(x, -0.04, 0.02) * CFrame.Angles(0, 0, math.rad(if x < 0 then 9 else -9)), Enum.Material.Foil)
		end
		-- Batch 14: the Blender shirt front / tie / shawl lapels over the Parts
		-- (LAP_Shirt on the Parts shirt); the Parts stay, invisible
		if PropMesh then
			local okM, m = pcall(PropMesh.attach, "LAP_Lapels", h, { ref = "LAP_Shirt" })
			if okM and m then
				for _, p in ipairs(h:GetChildren()) do
					if p:IsA("BasePart") then p.Transparency = 1 end
				end
				local gold = PropMesh.part(m, "LAP_GoldLapels")
				if gold then gold.Material = Enum.Material.Foil gold.Color = SUIT_GOLD end
			end
		end
		return acc
	end

	-- What the description does not know about: Wardrobe's welded cosmetics.
	local function snapshotAccessories(char: Model): { Accessory }
		local out = {}
		for _, c in ipairs(char:GetChildren()) do
			if c:IsA("Accessory") and c.Name ~= "SNP_GoldLapels" then
				local was = c.Archivable
				c.Archivable = true
				local copy = c:Clone()
				c.Archivable = was
				if copy then table.insert(out, copy) end
			end
		end
		return out
	end

	-- Put back any snapshot accessory that is not on (by name, counted).
	local function readd(hum: Humanoid, char: Model, snapshot: { Accessory }, skipSuits: boolean)
		local have = {}
		for _, c in ipairs(char:GetChildren()) do
			if c:IsA("Accessory") then have[c.Name] = (have[c.Name] or 0) + 1 end
		end
		for _, s in ipairs(snapshot) do
			if (have[s.Name] or 0) > 0 then
				have[s.Name] -= 1
			elseif not (skipSuits and string.sub(s.Name, 1, 5) == "SUIT_") then
				local copy = s:Clone()
				pcall(function() hum:AddAccessory(copy) end)
			end
		end
	end

	-- Dress `rec`'s character in suits()[i]. Yields (ApplyDescription).
	function Stunts:_snapDress(rec: any, i: number): boolean
		local hum, char = rec.hum, rec.char
		if not hum.Parent or hum.Parent ~= char or rec.restored then return false end
		local suit = suits()[i]
		if not suit then return false end
		--[[
			OCT6 F3a (the owner's playtest, 2026-10-06): "the suits get
			extrapolated over my face". The layered jackets wrap over whatever
			layered things the avatar already wears — on her avatar the fur
			goes over the head, so the jacket was stretched over her face.
			Classic shirts and trousers only paint the torso, arms and legs,
			so the snap is classic-only unless Config SNAP.LAYERED is true
			(the head, the face and every head accessory are never touched:
			the suit is the original description with only the clothes
			changed). The gold at the end is body colours + Foil, as before.
		]]
		local rigid = hum.RigType ~= Enum.HumanoidRigType.R15 or F("SNAP").LAYERED ~= true
		local lap = char:FindFirstChild("SNP_GoldLapels")
		if lap then lap:Destroy() end
		local d = suitDesc(rec.orig, suit, rigid)
		local ok, err = pcall(function() hum:ApplyDescription(d) end)
		d:Destroy()
		if rec.restored then
			-- the bell came while it loaded: the restore wins
			self:_snapUndress(rec, true)
			return false
		end
		if not ok then
			warn("[StuntsFlex] the snap could not change " .. rec.owner .. "'s outfit: " .. tostring(err))
			return false
		end
		readd(hum, char, rec.snapshot, true)
		if suit.gold then
			pcall(function() hum:AddAccessory(goldLapels()) end)
			for _, n in ipairs(GOLD_PARTS) do
				local p = char:FindFirstChild(n)
				if p and p:IsA("BasePart") then
					if not rec.mats[p] then rec.mats[p] = { p.Material, p.Reflectance } end
					p.Material = Enum.Material.Foil
					p.Reflectance = 0.18
				end
			end
		end
		rec.suit = i
		table.insert(rec.worn, suit.name or tostring(i))
		return true
	end

	-- Back into what they came in. `force` re-applies even if already done.
	function Stunts:_snapUndress(rec: any, force: boolean?)
		if rec.undressed and not force then return end
		rec.undressed = true
		rec.restored = true
		local hum, char = rec.hum, rec.char
		for p, m in pairs(rec.mats or {}) do
			if p.Parent then
				p.Material = m[1]
				p.Reflectance = m[2]
			end
		end
		table.clear(rec.mats)
		if not hum.Parent or hum.Parent ~= char or not rec.orig then return end
		local lap = char:FindFirstChild("SNP_GoldLapels")
		if lap then lap:Destroy() end
		if rec.suit == 0 and not force then return end   -- never changed
		task.spawn(function()
			local ok = pcall(function() hum:ApplyDescription(rec.orig) end)
			if hum.Parent == char then readd(hum, char, rec.snapshot, false) end
			rec.undressOk = ok
		end)
	end

	-- A phone held up at the platform: black slab, lit screen toward the
	-- intern, a camera dot and a red light toward the platform.
	local function phone(model: Model, cf: CFrame, s: number): BasePart
		local body = brick(model, "SNP_Phone", Vector3.new(0.34, 0.66, 0.06) * s, Color3.fromRGB(18, 18, 22), cf)
		-- Batch 12: the Blender phone (screen lit, toward -Z) over the Parts
		if PropMesh and PropMesh.attach("SPH_Phone", body, { fit = Vector3.new(0.34, 0.66, 0.09) * s }) then
			body.Transparency = 1
			local rec = brick(model, "SNP_PhoneRec", Vector3.new(0.05, 0.05, 0.02) * s, Color3.fromRGB(255, 40, 40),
				cf * CFrame.new(0.1 * s, 0.26 * s, 0.05 * s))
			rec.Material = Enum.Material.Neon
			return body
		end
		local screen = brick(model, "SNP_PhoneScreen", Vector3.new(0.3, 0.58, 0.02) * s, Color3.fromRGB(205, 225, 255),
			cf * CFrame.new(0, 0, -0.035 * s))
		screen.Material = Enum.Material.Neon
		local rec = brick(model, "SNP_PhoneRec", Vector3.new(0.05, 0.05, 0.02) * s, Color3.fromRGB(255, 40, 40),
			cf * CFrame.new(0.1 * s, 0.26 * s, 0.035 * s))
		rec.Material = Enum.Material.Neon
		return body
	end

	-- A jagged bolt from `a` to `b`, gone in a moment.
	local function bolt(model: Model, a: Vector3, b: Vector3, rng: Random)
		local pts = { a }
		local n = 5
		for k = 1, n - 1 do
			local p = a:Lerp(b, k / n)
			table.insert(pts, p + Vector3.new(rng:NextNumber(-0.9, 0.9), 0, rng:NextNumber(-0.9, 0.9)))
		end
		table.insert(pts, b)
		local parts = {}
		for k = 1, #pts - 1 do
			local p0, p1 = pts[k], pts[k + 1]
			local len = (p1 - p0).Magnitude
			local seg = brick(model, "SNP_Bolt", Vector3.new(0.16, 0.16, len), Color3.fromRGB(225, 238, 255),
				CFrame.lookAt((p0 + p1) / 2, p1))
			seg.Material = Enum.Material.Neon
			table.insert(parts, seg)
		end
		task.delay(0.14, function()
			for _, p in ipairs(parts) do p:Destroy() end
		end)
	end

	function Stunts:_snapFlash(rec: any)
		if not rec.model.Parent then return end
		local top = rec.cloudAt
		local tgt = rec.centre + Vector3.new(self.rng:NextNumber(-3, 3), 0, self.rng:NextNumber(-3, 3))
		bolt(rec.model, top, tgt, self.rng)
		if rec.flashLight then
			rec.flashLight.Brightness = 9
			task.delay(0.12, function()
				if rec.flashLight and rec.flashLight.Parent then rec.flashLight.Brightness = 0 end
			end)
		end
		rec.flashes += 1
		-- SOUNDS (2026-10-18): the thunder's volume travels with the bolt (SNAP.THUNDER_VOLUME)
		self.event:FireAllClients({ kind = "flexFlash", thunder = num(F("SNAP").THUNDER_ID, 0),
			thunderVolume = num(F("SNAP").THUNDER_VOLUME, 0.6) })
	end

	function Stunts:_snap(plr: Player): (boolean, string?)
		self.snaps = self.snaps or {}
		local old = self.snaps[plr.Name]
		if old and old.stage ~= "done" then return false, "THE STORM IS ALREADY HERE" end
		local root, hum = rootOf(plr)
		local char = plr.Character
		if not root or not hum or not char then return false, "YOU ARE NOT ON THE FLOOR" end
		local S = F("SNAP")
		local secs = num(S.SECONDS, 17)
		local token = self.dayToken
		local y = self:_floorY()

		-- behind your desk: the far side from your chair, if there is floor
		local facing = flat(root.CFrame.LookVector)
		if facing.Magnitude < 0.1 then facing = Vector3.new(0, 0, -1) end
		facing = facing.Unit
		local near = flat(root.Position)
		local _, top, seatPos = self:_deskFor(plr, root)
		if top and seatPos then
			local away = flat(seatPos - top.Position)
			if away.Magnitude > 0.1 then
				away = away.Unit
				facing = away
				local depth = math.max(top.Size.X, top.Size.Z) / 2
				near = flat(top.Position) - away * (math.min(depth, 3) + 2.6)
			end
		end
		local spot = self:_clearSpot(Vector3.new(4.6, 7, 4.6), Vector3.new(near.X, y, near.Z), 9, { 0 })
		local at = if spot then spot.Position else Vector3.new(root.Position.X, y, root.Position.Z)
		local centre = Vector3.new(at.X, y, at.Z)

		local model = Instance.new("Model")
		model.Name = "STN_Snap_" .. plr.Name
		model:SetAttribute("BSOwner", plr.Name)
		model.Parent = self:_folder()
		local rise = num(S.RISE, 4)
		local disc = brick(model, "SNP_Platform", Vector3.new(0.5, 4.4, 4.4), NAVY,
			CFrame.new(centre + Vector3.new(0, 0.25, 0)) * CFrame.Angles(0, 0, math.pi / 2), Enum.PartType.Cylinder)
		disc.Material = Enum.Material.SmoothPlastic
		local ring = brick(model, "SNP_Ring", Vector3.new(0.12, 4.6, 4.6), GOLD,
			disc.CFrame * CFrame.new(0.2, 0, 0), Enum.PartType.Cylinder)
		ring.Material = Enum.Material.Neon
		local column = brick(model, "SNP_Column", Vector3.new(0.1, 2.4, 2.4), Color3.fromRGB(28, 34, 48),
			CFrame.new(centre) * CFrame.Angles(0, 0, math.pi / 2), Enum.PartType.Cylinder)
		-- Batch 14: the Blender platform (disc, gold glow ring, inlay, skirt)
		-- welded over the Parts disc, which keeps moving it; Z is its axis
		if PropMesh then
			local okM, m = pcall(PropMesh.attach, "SNP_Platform", disc,
				{ ref = "SNP_PlatformDisc", at = CFrame.Angles(0, 0, -math.pi / 2) })
			if okM and m then
				disc.Transparency = 1
				ring.Transparency = 1
			end
		end

		-- the rented cloud, the rain out of it, the flash light. Under the
		-- real ceiling (a ray up, as the sprinkler does), and the rise cut
		-- down if that is what it takes to keep your head out of the cloud.
		local ceiling = y + 30
		do
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = self:_rayIgnore()
			local hit = workspace:Raycast(centre + Vector3.new(0, 3, 0), Vector3.new(0, 40, 0), params)
			if hit then ceiling = hit.Position.Y end
		end
		local head = char:FindFirstChild("Head")
		local tall = liftOf(hum, root) + (if head and head:IsA("BasePart")
			then head.Position.Y + head.Size.Y / 2 - root.Position.Y else 1.6)
		-- a flat storm cloud pressed against the ceiling (measured: the office
		-- is 12 studs high and an avatar 6.2 tall, so a round cloud left a
		-- 1-stud rise)
		local cloudY = math.min(y + rise + tall + 2.2, ceiling - 0.9)
		local cloudBottom = cloudY - 0.7
		rise = math.clamp(math.min(rise, cloudBottom - 0.4 - tall - (y + 0.5)), 1, rise)
		local cloudAt = Vector3.new(centre.X, cloudY, centre.Z)
		local cloud = brick(model, "SNP_Cloud", Vector3.new(4.4, 1.4, 4.4), Color3.fromRGB(70, 74, 84),
			CFrame.new(cloudAt), Enum.PartType.Ball)
		cloud.Material = Enum.Material.SmoothPlastic
		for _, o in ipairs({ Vector3.new(-2.6, 0.1, 0.5), Vector3.new(2.5, 0.05, -0.4), Vector3.new(0.3, 0.15, 2.3),
			Vector3.new(-0.4, 0.1, -2.4) }) do
			brick(model, "SNP_Cloud", Vector3.new(3.4, 1.1, 3.4), Color3.fromRGB(62, 66, 76),
				CFrame.new(cloudAt + o), Enum.PartType.Ball)
		end
		-- Batch 14: the Blender storm cloud (SNP_CloudCore on the Parts
		-- centre ball); the balls stay as invisible hosts (light, nozzle)
		if PropMesh then
			local okM, m = pcall(PropMesh.clone, "SNP_StormCloud", "SNP_CloudCore", Vector3.zero)
			if okM and m then
				m.Name = "SNP_CloudMesh"
				m:PivotTo(CFrame.new(cloudAt))
				m.Parent = model
				for _, p in ipairs(model:GetChildren()) do
					if p:IsA("BasePart") and p.Name == "SNP_Cloud" then p.Transparency = 1 end
				end
			end
		end
		local flashLight = Instance.new("PointLight")
		flashLight.Name = "SNP_Flash"
		flashLight.Color = Color3.fromRGB(210, 228, 255)
		flashLight.Range = 40
		flashLight.Brightness = 0
		flashLight.Parent = cloud
		-- the sprinkler's own spray (SetPieces.sprinkler), widened to the disc
		local att = Instance.new("Attachment")
		att.Name = "SNP_Nozzle"
		att.Parent = cloud
		att.WorldCFrame = CFrame.new(cloudAt - Vector3.new(0, 0.6, 0))
		local height = cloudAt.Y - 0.6 - (y + 0.5)
		local v, gdrop = 16, 40
		local life = (-v + math.sqrt(v * v + 2 * gdrop * height)) / gdrop
		local spread = math.deg(math.atan(2.6 / height))
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "SNP_Rain"
		pe.EmissionDirection = Enum.NormalId.Bottom
		pe.SpreadAngle = Vector2.new(spread, spread)
		pe.Speed = NumberRange.new(v * 0.85, v * 1.15)
		pe.Acceleration = Vector3.new(0, -gdrop, 0)
		pe.Lifetime = NumberRange.new(life * 0.9, life * 1.02)
		pe.Rate = num(S.RAIN_RATE, 420)
		pe.Size = NumberSequence.new(0.1)
		pe.Squash = NumberSequence.new(2)
		pe.Orientation = Enum.ParticleOrientation.VelocityParallel
		pe.Color = ColorSequence.new(Color3.fromRGB(200, 228, 255))
		pe.Transparency = NumberSequence.new(0.25, 0.55)
		pe.LightEmission = 0.25
		pe.Enabled = true
		pe.Parent = att

		-- the sign on the floor beside it
		local side = facing:Cross(Vector3.yAxis).Unit
		local signAt = centre + side * 3.4 + facing * 1.2
		local signCF = CFrame.lookAt(signAt + Vector3.new(0, 1.9, 0), signAt + Vector3.new(0, 1.9, 0) + facing)
		brick(model, "SNP_SignPole", Vector3.new(0.12, 1.9, 0.12), Color3.fromRGB(30, 30, 34),
			CFrame.new(signAt + Vector3.new(0, 0.95, 0)))
		local sign = brick(model, "SNP_Sign", Vector3.new(2.4, 1.1, 0.08), NAVY, signCF)
		for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
			local g = surface(sign, face, 80)
			local frame = Instance.new("Frame")
			frame.BackgroundColor3 = NAVY
			frame.BorderSizePixel = 0
			frame.Size = UDim2.fromScale(1, 1)
			frame.Parent = g
			local stroke = Instance.new("UIStroke")
			stroke.Color = GOLD
			stroke.Thickness = 3
			stroke.Parent = frame
			scaleLabel(frame, "THE STORM WAS RENTED.", UDim2.fromScale(0.06, 0.12), UDim2.fromScale(0.88, 0.5), WHITE)
			scaleLabel(frame, "RETURN BY 5PM", UDim2.fromScale(0.2, 0.66), UDim2.fromScale(0.6, 0.22), GOLD)
		end
		-- Batch 14: the Blender sign (gold frame, pole, weighted base, rental
		-- tag); the words stay on the board, now invisible behind them
		if PropMesh then
			local okM, m = pcall(PropMesh.clone, "RSS_Sign", "RSS_SignFrame", Vector3.new(0, 1.9, 0))
			if okM and m then
				m:PivotTo(CFrame.new(signAt) * signCF.Rotation)
				m.Parent = model
				sign.Transparency = 1
				local pole = model:FindFirstChild("SNP_SignPole")
				if pole and pole:IsA("BasePart") then pole.Transparency = 1 end
			end
		end

		-- the lasers out of the cloud, all the way round
		local show = self:_lightShow(model, "storm", CFrame.new(cloudAt - Vector3.new(0, 1.2, 0)),
			{ beams = 8, around = true, range = 26, tilt = math.rad(-38), spots = 3, target = centre + Vector3.new(0, rise, 0),
				spotHeight = 10, speed = 1.3 })

		-- the interns, filming
		local interns = {}
		local n = math.floor(num(S.INTERNS, 3))
		local names = { "INT_Intern", "INT_Intern_2", "INT_Intern_3" }
		for i = 1, n do
			local a = ((i - 1) / math.max(n - 1, 1) - 0.5) * math.rad(80)
			local dir = (CFrame.Angles(0, a, 0)):VectorToWorldSpace(facing)
			local want = centre + dir * num(S.INTERN_DIST, 6.5)
			local cf = self:_clearSpot(Vector3.new(1.6, 3, 1.6), want, 4, { 0 })
			local p = if cf then cf.Position else want
			local tname = names[(i - 1) % #names + 1]
			if not (self.templates and self.templates:FindFirstChild(tname)) then tname = "INT_Intern" end
			local rig = self:_rig(tname, "STN_SnapIntern_" .. plr.Name .. "_" .. i, Vector3.new(p.X, y, p.Z), centre)
			if rig then
				rig.model:SetAttribute("BSOwner", plr.Name)
				rig.model.Parent = model
				rig.arms = armJoints(rig.model)
				poseArms(rig.arms, math.rad(95), math.rad(14))
				local _, size = rig.model:GetBoundingBox()
				local s = math.clamp(size.Y / 5, 0.5, 1.2)
				-- held up in front of the face, screen toward him
				local headY = size.Y * 0.78
				local pcf = rig.root.CFrame * CFrame.new(0.15 * s, headY - rig.feet, -0.9 * s) * CFrame.Angles(math.rad(8), math.pi, 0)
				local body = phone(model, pcf, s * 1.6)
				table.insert(interns, { rig = rig, phone = body })
			end
		end

		-- you, on the platform
		local h = hold(hum, root)
		local rec = {
			owner = plr.Name, model = model, char = char, hum = hum, root = root, hold = h,
			disc = disc, ring = ring, column = column, cloud = cloud, cloudAt = cloudAt, flashLight = flashLight,
			rain = pe, show = show, interns = interns, centre = centre, facing = facing, floorY = y,
			rise = rise, riseTime = num(S.RISE_TIME, 2.5), t0 = os.clock(), until_ = os.clock() + secs, secs = secs,
			token = token, stage = "rising", flashes = 0, nextFlash = os.clock() + 1.2, snapsDone = 0,
			suit = 0, worn = {}, mats = {}, topY = y + 0.5, peakRoot = root.Position.Y, startRoot = root.Position.Y,
			armJ = nil, sign = sign, home = Vector3.new(root.Position.X, y, root.Position.Z),
		}
		-- the outfit you came in, unless it is already the gold one from an
		-- earlier snap (then the original is that record's)
		if old and old.stage == "done" and old.char == char and not old.restored then
			rec.orig = old.orig
			rec.snapshot = old.snapshot
			rec.mats = old.mats
			rec.suit = old.suit
			old.restored = true
			old.undressed = true
			if old.model and old.model.Parent then old.model:Destroy() end
		else
			local okGet, orig = pcall(function() return hum:GetAppliedDescription() end)
			rec.orig = if okGet then orig else nil
			rec.snapshot = snapshotAccessories(char)
		end
		if not rec.orig then
			release(h)
			model:Destroy()
			return false, "THE TAILOR IS NOT IN"
		end
		self.snaps[plr.Name] = rec
		self:_placeSnap(rec)
		-- the rise, to the walk-up music
		local use = (Config :: any).SOUND_USE
		if use and type(use.MOG_EVENTS) == "table" and use.MOG_EVENTS.SNAP then
			rec.mog = sfx("MOG", disc, { exclusive = "MOG" })
		end
		rec.wooshes = 0
		self.event:FireAllClients({ kind = "party", on = true, seconds = secs, tint = "storm" })
		self:_log("SNAP", plr.Name, { interns = #interns, at = centre })

		-- the snaps, in order, on their own thread (each one yields to load)
		local times = S.SNAP_AT or { 4, 6.6, 9.2, 11.8 }
		task.spawn(function()
			for i, t in ipairs(times) do
				local wait = rec.t0 + t - os.clock()
				if wait > 0 then task.wait(wait) end
				if self.dayToken ~= token or self.snaps[plr.Name] ~= rec or rec.restored then return end
				self:_snapFlash(rec)
				self:_snapArm(rec)
				if sfx("SNAP_CHANGE", rec.root) then rec.wooshes += 1 end
				self:_snapDress(rec, i)
				rec.snapsDone = i
			end
		end)
		task.delay(secs, function()
			if self.dayToken ~= token or self.snaps[plr.Name] ~= rec then return end
			self:_endSnap(plr.Name, false)
		end)
		return true
	end

	-- the right hand up, a snap, and down again
	function Stunts:_snapArm(rec: any)
		local joints = {}
		for _, j in ipairs(armJoints(rec.char)) do
			if j.right then table.insert(joints, j) end
		end
		if #joints == 0 then return end
		rec.armJ = joints
		poseArms(joints, math.rad(150), math.rad(-10))
		task.delay(0.5, function()
			if rec.armJ == joints then
				restoreArms(joints)
				rec.armJ = nil
			end
		end)
	end

	-- where the platform is now (0..1 of the rise), and you on it
	function Stunts:_placeSnap(rec: any)
		local now = os.clock()
		local k
		local downAt = rec.until_ - rec.riseTime
		if now >= downAt then
			k = 1 - smooth((now - downAt) / rec.riseTime)
			if rec.stage == "up" or rec.stage == "rising" then rec.stage = "lowering" end
		else
			k = smooth((now - rec.t0) / rec.riseTime)
			if k >= 1 and rec.stage == "rising" then rec.stage = "up" end
		end
		local h = rec.rise * k
		local base = CFrame.new(rec.centre) * CFrame.Angles(0, 0, math.pi / 2)
		rec.disc.CFrame = base * CFrame.new(h + 0.25, 0, 0)
		rec.ring.CFrame = rec.disc.CFrame * CFrame.new(0.2, 0, 0)
		local colH = math.max(h, 0.1)
		rec.column.Size = Vector3.new(colH, 2.4, 2.4)
		rec.column.CFrame = base * CFrame.new(colH / 2, 0, 0)
		rec.topY = rec.floorY + 0.5 + h
		if rec.root.Parent and rec.hold and not rec.hold.released then
			local p = Vector3.new(rec.centre.X, rec.topY + rec.hold.lift, rec.centre.Z)
			rec.root.CFrame = CFrame.lookAt(p, p + rec.facing)
			rec.peakRoot = math.max(rec.peakRoot, p.Y)
		end
	end

	-- the platform's ending (`all`: the bell, a respawn, leaving — the suit goes too)
	function Stunts:_endSnap(name: string, all: boolean)
		local rec = self.snaps and self.snaps[name]
		if not rec then return end
		if rec.stage ~= "done" then
			rec.stage = "done"
			restoreArms(rec.armJ)
			rec.armJ = nil
			-- back where you were standing (or sitting) before the storm
			local alive = rec.hum.Parent == rec.char and rec.root.Parent ~= nil
			release(rec.hold, if alive then rec.home else nil, rec.facing)
			if rec.model and rec.model.Parent then rec.model:Destroy() end
			self:_flexWashOff()
		end
		local keep = F("SNAP").KEEP_GOLD ~= false
		if all or not keep then
			self:_snapUndress(rec)
			self.snaps[name] = nil
		end
	end

	-- ═════════════════════════════════════════════════════════════════
	-- THE MONEY BELT
	-- ═════════════════════════════════════════════════════════════════
	--[[
		W4 (2026-10-03 playtest, image 5): the intern read as "green, blocky
		PROP slabs" — every body part was in a bill-coloured shell 1.12 x its
		Size and the stacks were 0.8 x 0.44 bricks (on an intern whose chest
		is 0.81 across). Now he is TAPED: small banknote stacks, sized off his
		own chest (bill proportions: 0.36 x 0.155 of his chest width, 0.07
		thick), flat against his chest, back, hips, thighs and upper arms, a
		second layer shingled over the first, held on by straps of grey tape;
		his own outfit shows round the edges and between the rows.
	]]
	local STACK = Vector3.new(0.62, 0.12, 0.27)   -- the largest a stack gets (the desk probe)
	local NOTE_GREEN = Color3.fromRGB(122, 168, 96)
	local NOTE_INK = Color3.fromRGB(58, 98, 52)
	local STRAP = Color3.fromRGB(236, 226, 196)
	local TAPE = Color3.fromRGB(158, 162, 168)

	-- a stack for this body: bill proportions off the chest width
	local function stackFor(rig: Model): Vector3
		local chest = rig:FindFirstChild("UpperTorso") or rig:FindFirstChild("Torso")
		local unit = if chest and chest:IsA("BasePart") then chest.Size.X else 2
		local l = math.clamp(unit * 0.36, 0.22, STACK.X)
		return Vector3.new(l, math.clamp(unit * 0.07, 0.05, STACK.Y), l * 0.43)
	end

	-- The PROP band round a stack, on one face, sized in Scale: an ivory
	-- currency strap with PROP on it in navy.
	local function propBand(p: BasePart, face: Enum.NormalId): SurfaceGui
		local g = surface(p, face, math.floor(120 / p.Size.X))
		g.Name = "PROP_" .. face.Name
		local t = scaleLabel(g, "PROP", UDim2.fromScale(0.31, 0), UDim2.fromScale(0.38, 1), NAVY, nil, STRAP)
		t.ZIndex = 2
		return g
	end

	-- The face of the top note, under the strap: a darker inked border and
	-- two portrait ovals, so the stack reads as money and not a green brick.
	local function noteFace(g: SurfaceGui)
		local border = Instance.new("Frame")
		border.Name = "NoteBorder"
		border.BackgroundTransparency = 1
		border.Position = UDim2.fromScale(0.05, 0.1)
		border.Size = UDim2.fromScale(0.9, 0.8)
		border.Parent = g
		local stroke = Instance.new("UIStroke")
		stroke.Color = NOTE_INK
		stroke.Thickness = 2
		stroke.Parent = border
		for _, x in ipairs({ 0.15, 0.85 }) do
			local oval = Instance.new("Frame")
			oval.Name = "NotePortrait"
			oval.AnchorPoint = Vector2.new(0.5, 0.5)
			oval.Position = UDim2.fromScale(x, 0.5)
			oval.Size = UDim2.fromScale(0.13, 0.56)
			oval.BackgroundColor3 = NOTE_INK
			oval.BorderSizePixel = 0
			oval.Parent = g
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(0.5, 0)
			c.Parent = oval
		end
	end

	local function stack(model: Model, name: string, size: Vector3, cf: CFrame): BasePart
		local s = brick(model, name, size, NOTE_GREEN, cf)
		s.Material = Enum.Material.Fabric
		-- Batch 12: the Blender stack (shingled notes, pale page edges, an
		-- ivory paper band) fitted over the brick; the PROP labels stay on it
		if PropMesh and PropMesh.attach("BNK_NoteStack", s, { fit = size }) then
			s.Transparency = 1
		end
		noteFace(propBand(s, Enum.NormalId.Top))
		propBand(s, Enum.NormalId.Front)
		propBand(s, Enum.NormalId.Back)
		return s
	end

	--[[
		Where the stacks go on a body: { part, cf (the stack's frame in the
		part, its Top face outward), side }. Torso stacks lie across the
		body in rows of two, front and back; limb stacks lie along the limb.
		Layer 1 first, then layer 2 shingled over it.
	]]
	local function wrapSpots(rig: Model, st: Vector3): { any }
		local out = {}
		local OUT_FRONT = CFrame.Angles(-math.pi / 2, 0, 0)
		local OUT_BACK = CFrame.Angles(math.pi / 2, 0, 0) * CFrame.Angles(0, math.pi, 0)
		local OUT_LEFT = CFrame.Angles(0, 0, math.pi / 2)
		local OUT_RIGHT = CFrame.Angles(0, 0, -math.pi / 2)
		local ALONG = CFrame.Angles(0, math.pi / 2, 0)
		local proud = st.Y / 2 + 0.004
		local function add(n: string, f: (Vector3) -> { any })
			local p = rig:FindFirstChild(n)
			if p and p:IsA("BasePart") then
				for _, e in ipairs(f(p.Size)) do
					e.part = p
					table.insert(out, e)
				end
			end
		end
		-- rows of two across the chest and the back, as many as fit
		local function torso(s: Vector3)
			local list = {}
			local dz = s.Z / 2 + proud
			local pitch = st.Z + 0.012
			local rows = math.clamp(math.floor((s.Y * 0.8) / pitch), 1, 3)
			for r = 1, rows do
				local y = ((rows + 1) / 2 - r) * pitch + s.Y * 0.04
				for _, k in ipairs({ -1, 1 }) do
					local x = k * (st.X / 2 + 0.012)
					table.insert(list, { cf = CFrame.new(x, y, -dz) * OUT_FRONT, side = "front", row = r, rows = rows, y = y })
					table.insert(list, { cf = CFrame.new(x, y, dz) * OUT_BACK, side = "back", row = r, rows = rows, y = y })
				end
			end
			return list
		end
		add("UpperTorso", torso)
		add("Torso", torso)
		add("LowerTorso", function(s)
			return { { cf = CFrame.new(0, 0, -(s.Z / 2 + proud)) * OUT_FRONT, side = "front", y = 0 } }
		end)
		for _, n in ipairs({ "LeftUpperLeg", "RightUpperLeg", "Left Leg", "Right Leg" }) do
			add(n, function(s)
				return { { cf = CFrame.new(0, s.Y * 0.1, -(s.Z / 2 + proud)) * OUT_FRONT * ALONG, side = "front",
					y = s.Y * 0.1 + st.X * 0.3 } }
			end)
		end
		for _, n in ipairs({ "LeftUpperArm", "Left Arm" }) do
			add(n, function(s)
				return { { cf = CFrame.new(-(s.X / 2 + proud), s.Y * 0.05, 0) * OUT_LEFT * ALONG, side = "left",
					y = s.Y * 0.05 + st.X * 0.3 } }
			end)
		end
		for _, n in ipairs({ "RightUpperArm", "Right Arm" }) do
			add(n, function(s)
				return { { cf = CFrame.new(s.X / 2 + proud, s.Y * 0.05, 0) * OUT_RIGHT * ALONG, side = "right",
					y = s.Y * 0.05 + st.X * 0.3 } }
			end)
		end
		return out
	end

	function Stunts:_mummify(model: Model, rig: any, want: number): ({ BasePart }, { BasePart })
		local stacks = {}
		local st = stackFor(rig.model)
		local spots = wrapSpots(rig.model, st)
		-- OCT6 OWNER (the five new items): the carrier may wear the owner's
		-- Money Stacks Pile round her waist (NpcFactory NPC_BeltIntern). It
		-- sits where the hip stack would, so with a Waist accessory on, the
		-- hip stack is left off; the thighs, chest and arms take the rest.
		local waisted = false
		for _, c in ipairs(rig.model:GetChildren()) do
			if c:IsA("Accessory") then
				if c.AccessoryType == Enum.AccessoryType.Waist then waisted = true end
				-- (and by where a rigid one hangs, in case the type was not set
				-- on it; layered shorts hang off the waist too, so not those)
				local h = c:FindFirstChild("Handle")
				local rigid = h ~= nil and h:FindFirstChildOfClass("WrapLayer") == nil
				for _, a in ipairs(if rigid and h then h:GetChildren() else {}) do
					if a:IsA("Attachment") and string.sub(a.Name, 1, 5) == "Waist" then waisted = true end
				end
			end
		end
		if waisted then
			local kept = {}
			for _, sp in ipairs(spots) do
				if sp.part.Name ~= "LowerTorso" then table.insert(kept, sp) end
			end
			if #kept > 0 then spots = kept end
			rig.model:SetAttribute("BLT_HipStackOff", true)
		end
		--[[
			OCT6 F3a (image 13: "the cash wrapped round his FACE"): nothing
			goes on above the neck. Every spot whose stack (two layers deep,
			upright) would reach above the bottom of the head, in the rig's own
			upright frame, is dropped — chest, back, hips, thighs and upper
			arms only. Measured in the torso's frame (the body's parts agree
			with each other even before a freshly placed rig's joints have
			carried them to the root).
		]]
		local head = rig.model:FindFirstChild("Head")
		local ref = rig.model:FindFirstChild("UpperTorso") or rig.model:FindFirstChild("Torso")
		if head and head:IsA("BasePart") and ref and ref:IsA("BasePart") then
			local rootCF = ref.CFrame
			local neckY = rootCF:PointToObjectSpace(head.Position).Y - head.Size.Y / 2
			local kept = {}
			for _, sp in ipairs(spots) do
				local cf = rootCF:ToObjectSpace(sp.part.CFrame * sp.cf)
				local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
				local ext = math.abs(r.Y) * st.X / 2 + math.abs(u.Y) * st.Y + math.abs(l.Y) * st.Z / 2
				if cf.Position.Y + ext < neckY - 0.02 then table.insert(kept, sp) end
			end
			if #kept > 0 then spots = kept end
			rig.model:SetAttribute("BLT_NeckY", neckY)
		end
		local depth = {}
		local tapeY = {}
		for i = 1, math.min(want, #spots * 2) do
			local s = spots[(i - 1) % #spots + 1]
			local layer = math.floor((i - 1) / #spots)
			local cf = s.cf
			if layer > 0 then
				-- shingled: proud of the first, nudged and turned a touch
				cf = cf * CFrame.new(0, layer * st.Y, 0)
					* CFrame.new(self.rng:NextNumber(-0.08, 0.08) * st.X, 0, self.rng:NextNumber(-0.2, 0.05) * st.Z)
					* CFrame.Angles(0, self.rng:NextNumber(-0.14, 0.14), 0)
			end
			local piece = stack(model, "BLT_Stack", st, s.part.CFrame * cf)
			weldAt(s.part, piece)
			table.insert(stacks, piece)
			depth[s.part] = depth[s.part] or {}
			depth[s.part][s.side] = math.max(depth[s.part][s.side] or 0, (layer + 1) * st.Y + 0.006)
			-- the tape runs across the gaps between the torso's rows, and over
			-- the top end of a limb's stack
			if layer == 0 then
				tapeY[s.part] = tapeY[s.part] or {}
				local y = s.y
				if s.rows then
					if s.row < s.rows then tapeY[s.part][string.format("%.4f", y - (st.Z + 0.012) / 2)] = true end
				else
					tapeY[s.part][string.format("%.4f", y)] = true
				end
			end
		end
		-- the tape: a strap round the part, as proud as its stacks on each side
		local wraps = {}
		local th = math.max(st.Z * 0.32, 0.035)
		for p, d in pairs(depth) do
			local s = p.Size
			local f, bk, l, r = d.front or 0, d.back or 0, d.left or 0, d.right or 0
			for key in pairs(tapeY[p] or {}) do
				local y = tonumber(key) :: number
				local size = Vector3.new(s.X + l + r + 0.02, th, s.Z + f + bk + 0.02)
				local centre = CFrame.new((r - l) / 2, y, (bk - f) / 2)
				local w = brick(model, "BLT_Wrap", size, TAPE, p.CFrame * centre)
				w.Material = Enum.Material.Fabric
				weldAt(p, w)
				-- Blender batch 19 (2026-10-17): the tape mesh over the box. MBT_Band is
				-- authored 2 x 0.12 x 1 (a torso), MBT_BandSq 1 x 0.12 x 1 (a limb).
				if PropMesh then
					local wide = size.X > size.Z * 1.4
					local nm = if wide then "MBT_Band" else "MBT_BandSq"
					local a = if wide then Vector3.new(2, 0.12, 1) else Vector3.new(1, 0.12, 1)
					local okT, tm = pcall(PropMesh.attach, nm, w, { ref = nm, scale = size / a })
					if okT and tm then
						w.Transparency = 1
						PropMesh.material(tm, Enum.Material.Fabric)
					end
				end
				table.insert(wraps, w)
			end
		end
		return wraps, stacks
	end

	-- Walk like a man wearing his savings: slow, rolling side to side.
	function Stunts:_waddleTo(rec: any, to: Vector3, speed: number, token: number): boolean
		local rig = rec.rig
		local B = F("MONEY_BELT")
		local rollAmp, hz = num(B.ROLL, 0.2), num(B.ROLL_HZ, 1.5)
		local deadline = os.clock() + flat(to - rig.pos).Magnitude / math.max(speed, 0.5) * 2 + 3
		while rig.model.Parent and self.dayToken == token do
			local dt = task.wait()
			local delta = flat(to - rig.pos)
			local dist = delta.Magnitude
			if dist < 0.1 or os.clock() > deadline then
				rig.pos = Vector3.new(to.X, rig.pos.Y, to.Z)
				self:_gait(rig, 0)
				self:_place(rig)
				return true
			end
			local step = math.min(dist, speed * dt)
			rig.pos = rig.pos + delta.Unit * step
			local want = delta.Unit
			rig.look = rig.look:Lerp(want, math.clamp(6 * dt, 0, 1))
			if rig.look.Magnitude < 0.01 then rig.look = want end
			rig.look = rig.look.Unit
			self:_gait(rig, step / math.max(dt, 1e-3))
			self:_place(rig)
			local roll = math.sin((os.clock() - rec.t0) * hz * 2 * math.pi) * rollAmp
			rig.root.CFrame = rig.root.CFrame * CFrame.Angles(0, 0, roll)
			rec.maxRoll = math.max(rec.maxRoll, math.abs(roll))
			rec.walked += step
			rec.walkTime += dt
		end
		return false
	end

	function Stunts:_moneyBelt(plr: Player): (boolean, string?)
		self.belts = self.belts or {}
		if self.belts[plr.Name] then return false, "THE DEPOSIT IS ALREADY HERE" end
		local root = rootOf(plr)
		if not root then return false, "YOU ARE NOT ON THE FLOOR" end
		local station, top, seatPos = self:_deskFor(plr, root)
		if not station or not top or not seatPos then return false, "NO DESK TO DEPOSIT AT" end
		local B = F("MONEY_BELT")
		-- OCT6 F3a (image 13): a woman intern on the slim body carries it
		-- (NpcFactory's NPC_BeltIntern); the old intern if she is not built
		local carrier = if typeof(B.RIG) == "string" then B.RIG else "NPC_BeltIntern"
		if not (self.templates and self.templates:FindFirstChild(carrier)) then carrier = "INT_Intern" end
		if not (self.templates and self.templates:FindFirstChild(carrier)) then return false, "THE INTERNS ARE AT LUNCH" end
		local token = self.dayToken
		local display = Names.upperForUser(plr.Name)
		local y = self:_floorY()

		local toward = flat(seatPos - top.Position)
		if toward.Magnitude < 0.1 then toward = Vector3.new(0, 0, 1) end
		toward = toward.Unit
		local side = toward:Cross(Vector3.yAxis)
		local standXZ = flat(seatPos) + toward * 1.2 - side * 2.2
		local stand = Vector3.new(standXZ.X, y, standXZ.Z)
		local aisle = stand + toward * 3
		local pileAt = self:_clearPlateSpot(top, seatPos, Vector3.new(STACK.X * 2 + 0.1, 0.8, STACK.Z * 2 + 0.1))

		local model = Instance.new("Model")
		model.Name = "STN_MoneyBelt_" .. plr.Name
		model:SetAttribute("BSOwner", plr.Name)
		model.Parent = self:_folder()
		local rec = {
			owner = plr.Name, display = display, model = model, token = token, state = "coming",
			stand = stand, aisle = aisle, pileAt = pileAt, top = top, pile = {}, peeled = 0, stacks = {}, wraps = {},
			t0 = os.clock(), maxRoll = 0, walked = 0, walkTime = 0, station = station.Name,
			carrier = carrier,
		}
		self.belts[plr.Name] = rec
		self:_log("MONEY_BELT", plr.Name, { station = station.Name })

		task.spawn(function()
			local usedDoors = false
			if self:_doorsFree() then
				usedDoors = self:_doors(true)
				if usedDoors then self.doorsHeld = true end
				task.wait(1.1)
			end
			local alive = function() return self.dayToken == token and self.belts[plr.Name] == rec and model.Parent ~= nil end
			if not alive() then
				if usedDoors and self.doorsHeld then self:_doors(false) self.doorsHeld = false end
				return
			end
			local from = Vector3.new(self.liftOut.X, y, self.liftOut.Z)
			local rig = self:_rig(carrier, "STN_BeltIntern_" .. plr.Name, from, FLOOR_CENTRE)
			if not rig then
				if usedDoors then self:_doors(false) self.doorsHeld = false end
				self:_endBelt(plr.Name)
				return
			end
			rig.model:SetAttribute("BSOwner", plr.Name)
			rig.model.Parent = model
			rig.arms = armJoints(rig.model)
			-- arms out a little: he cannot put them down
			poseArms(rig.arms, math.rad(10), math.rad(-28))
			rec.rig = rig
			rec.wraps, rec.stacks = self:_mummify(model, rig, math.floor(num(B.STACKS, 10)))
			rec.total = #rec.stacks
			if usedDoors then
				task.delay(1.6, function()
					if self.dayToken == token and self.doorsHeld then
						self:_doors(false)
						self.doorsHeld = false
					end
				end)
			end

			rec.state = "waddling"
			local speed = num(B.WADDLE_SPEED, 3)
			for _, wp in ipairs({ Vector3.new(FLOOR_CENTRE.X, y, FLOOR_CENTRE.Z), aisle, stand }) do
				if not self:_waddleTo(rec, wp, speed, token) then return end
			end
			if not alive() then return end
			self:_turn(rig, pileAt.Position, 0.5, token)
			if not alive() then return end

			-- the deposit: the banner (the joke is the announcement), gold
			-- light on the desk, and the stacks off one at a time
			rec.state = "peeling"
			local peelEvery = num(B.PEEL_EVERY, 0.7)
			local lightSecs = rec.total * peelEvery + 3
			rec.show = self:_lightShow(model, "gold",
				CFrame.lookAt(stand + Vector3.new(0, 7.5, 0) + toward * 2, pileAt.Position),
				{ beams = 6, sweep = math.rad(45), range = 20, tilt = math.rad(-20), spots = 2, target = pileAt.Position,
					spotHeight = 8, speed = 1.0 })
			rec.washOn = true
			rec.washUntil = os.clock() + lightSecs
			self.event:FireAllClients({ kind = "party", on = true, seconds = lightSecs, tint = "gold" })
			self:_floorBanner("MONEY_BELT", "THE MONEY BELT", "THE DEPOSIT HAS ARRIVED",
				"Switzerland was closed.", plr.Name)
			still(rig)
			for i = #rec.stacks, 1, -1 do
				if not alive() then return end
				local st = rec.stacks[i]
				poseArms(rig.arms, math.rad(70), math.rad(-10))
				for _, w in ipairs(st:GetChildren()) do
					if w:IsA("Weld") then w:Destroy() end
				end
				st.Anchored = true
				local slot = #rec.pile
				local layer = math.floor(slot / 4)
				local idx = slot % 4
				local sz = st.Size
				local dest = pileAt * CFrame.new((idx % 2 - 0.5) * (sz.X + 0.03), sz.Y / 2 + layer * sz.Y,
					(math.floor(idx / 2) - 0.5) * (sz.Z + 0.03)) * CFrame.Angles(0, (self.rng:NextNumber() - 0.5) * 0.12, 0)
				local start = st.CFrame
				for k = 1, 8 do
					if not alive() then return end
					local a = k / 8
					local arc = math.sin(a * math.pi) * 0.8
					st.CFrame = start:Lerp(dest, a) + Vector3.new(0, arc, 0)
					task.wait(0.035)
				end
				st.CFrame = dest
				st.Name = "BLT_Pile"
				table.insert(rec.pile, st)
				table.remove(rec.stacks, i)
				rec.peeled += 1
				if #rec.stacks == 0 then
					-- the last stack lands: it went through
					rec.lastSound = sfx("MONEY_BELT_LAST", st) ~= nil
				end
				poseArms(rig.arms, math.rad(10), math.rad(-28))
				task.wait(peelEvery * 0.6)
			end
			if not alive() then return end
			-- unwrapped, and off he goes at a normal pace
			for _, w in ipairs(rec.wraps) do w:Destroy() end
			table.clear(rec.wraps)
			restoreArms(rig.arms)
			rec.state = "leaving"
			rec.washOn = false
			if rec.show and rec.show.host.Parent then
				for _, d in ipairs(model:GetChildren()) do
					if d.Name == "SHOW_Emitter" or d.Name == "SHOW_Spot" then d:Destroy() end
				end
			end
			self:_flexWashOff()
			for _, wp in ipairs({ aisle, Vector3.new(FLOOR_CENTRE.X, y, FLOOR_CENTRE.Z), from }) do
				if not self:_glide(rig, wp, num(B.WALK_OFF, 10), token) then return end
			end
			if rig.model.Parent then rig.model:Destroy() end
			rec.state = "done"   -- the pile stays on the desk until the bell
		end)
		return true
	end

	function Stunts:_endBelt(name: string)
		local rec = self.belts and self.belts[name]
		if not rec then return end
		self.belts[name] = nil
		if rec.model and rec.model.Parent then rec.model:Destroy() end
		if rec.washOn then
			rec.washOn = false
			self:_flexWashOff()
		end
	end

	-- ═════════════════════════════════════════════════════════════════
	-- THE PUMP
	-- ═════════════════════════════════════════════════════════════════
	local ARMS = { "LeftUpperArm", "LeftLowerArm", "RightUpperArm", "RightLowerArm", "Left Arm", "Right Arm" }

	local function armParts(char: Model): { any }
		local out = {}
		for _, n in ipairs(ARMS) do
			local p = char:FindFirstChild(n)
			if p and p:IsA("BasePart") then
				table.insert(out, { part = p, size = p.Size, last = p.Size })
			end
		end
		return out
	end

	-- Thickness only (X and Z): the joints sit on the arm's length (Y), so
	-- they do not move and nothing comes apart.
	local function inflate(arms: { any }, k: number)
		for _, a in ipairs(arms) do
			local p = a.part
			if p.Parent then
				-- OCT6 F3a: an arm that is already wide grows MORE (on her bulky
				-- avatar the old growth did not show): up to 1.6x the growth
				-- for an arm as thick as it is long
				local boost = 1 + math.clamp(a.size.X / math.max(a.size.Y, 0.1) - 0.8, 0, 0.6)
				local kk = 1 + (k - 1) * boost
				local s = Vector3.new(a.size.X * kk, a.size.Y, a.size.Z * kk)
				p.Size = s
				a.last = s
			end
		end
	end

	local function deflate(arms: { any }): number
		local back = 0
		for _, a in ipairs(arms) do
			local p = a.part
			-- written back only if nobody else has resized it since (a prank
			-- costume rescales the whole body; then that one owns the size)
			if p.Parent and (p.Size - a.last).Magnitude < 1e-3 then
				p.Size = a.size
				back += 1
			end
		end
		return back
	end

	-- A plank: feet on `feet`, body along `dir`, raised `theta` off the floor.
	local function plankCF(feet: Vector3, dir: Vector3, theta: number, lift: number, depth: number): CFrame
		local up = (dir * math.cos(theta) + Vector3.yAxis * math.sin(theta)).Unit
		local look = (-Vector3.yAxis * math.cos(theta) + dir * math.sin(theta)).Unit
		local back = -look
		local right = up:Cross(back)
		return CFrame.fromMatrix(feet + up * lift + back * depth, right, up, back)
	end

	-- The angle at which straight arms just reach the floor.
	-- Clamped to 10..28 degrees: measured on a catalog avatar (arm 3.71 studs,
	-- shoulder 4.42 from the toes) straight arms reach the floor at 49.5,
	-- which is not a plank; past 28 the hands go a little into the floor.
	local function plankAngle(shoulderD: number, armLen: number, depth: number): number
		for deg = 10, 28, 0.5 do
			local th = math.rad(deg)
			if shoulderD * math.sin(th) + depth * math.cos(th) >= armLen then return th end
		end
		return math.rad(28)
	end

	-- ── OCT6 F3a: a real push-up (elbows bend, the body goes down and up)
	-- and a pump you can see on any avatar (a bicep that bursts out of the
	-- arm, neon veins, a red glow that throbs with every rep) ──────────
	local function elbowJoints(m: Model): { any }
		local out = {}
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("Motor6D") and (d.Name == "RightElbow" or d.Name == "LeftElbow") then
				table.insert(out, { kind = "motor", obj = d, base = d.C0 })
			end
		end
		return out
	end

	local function poseElbows(joints: { any }?, beta: number)
		for _, j in ipairs(joints or {}) do
			if j.obj.Parent then j.obj.C0 = j.base * CFrame.Angles(beta, 0, 0) end
		end
	end

	-- upper arm, and forearm + hand
	local function armSegs(m: Model): (number, number)
		local function y(n: string): number
			local p = m:FindFirstChild(n)
			return if p and p:IsA("BasePart") then p.Size.Y else 0
		end
		return y("RightUpperArm"), y("RightLowerArm") + y("RightHand")
	end

	--[[
		One push-up at `phase` (1 = the top, arms straight; 0 = the bottom,
		`dip` radians lower). Returns the body's angle off the floor, how far
		the upper arm swings back toward the feet (alpha) and the elbow's
		bend (beta) so the hand stays under the shoulder on the floor: the
		two-bone triangle shoulder-elbow-hand with the shoulder `h` above the
		floor. Without elbows (R6) the old small rock.
	]]
	local function pushupPose(theta: number, phase: number, dip: number, shoulderD: number, depth: number,
		l1: number, l2: number, bends: boolean): (number, number, number)
		if not bends or l1 <= 0 or l2 <= 0 then
			return theta + math.rad(5) * (phase - 0.5) * 2, 0, 0
		end
		local th = math.max(theta - dip * (1 - phase), math.rad(3))
		local h = shoulderD * math.sin(th) + depth * math.cos(th)
		if h >= l1 + l2 - 1e-3 then return th, 0, 0 end
		h = math.max(h, math.abs(l1 - l2) + 0.05)
		local alpha = math.acos(math.clamp((l1 * l1 + h * h - l2 * l2) / (2 * l1 * h), -1, 1))
		local beta = math.pi - math.acos(math.clamp((l1 * l1 + l2 * l2 - h * h) / (2 * l1 * l2), -1, 1))
		return th, alpha, beta
	end

	local VEIN = Color3.fromRGB(255, 64, 72)

	-- the bicep kit on each upper arm, parented to the stunt's model (the
	-- bell takes it), welded to the arm
	local function bicepKit(model: Model, arms: { any }): { any }
		local out = {}
		for _, a in ipairs(arms) do
			local n = a.part.Name
			if n == "RightUpperArm" or n == "LeftUpperArm" or n == "Right Arm" or n == "Left Arm" then
				local ball = brick(model, "PMP_Bicep", Vector3.one * 0.1, a.part.Color, a.part.CFrame, Enum.PartType.Ball)
				ball.Transparency = 1
				ball.CastShadow = false
				local w = Instance.new("Weld")
				w.Part0 = a.part
				w.Part1 = ball
				w.Parent = ball
				ball.Anchored = false
				ball.Massless = true
				local veins = {}
				for i, ang in ipairs({ -0.45, 0.2, 0.7 }) do
					local v = brick(model, "PMP_Vein", Vector3.new(0.05, 0.05, 0.3), VEIN, a.part.CFrame)
					v.Material = Enum.Material.Neon
					v.Transparency = 1
					v.CastShadow = false
					local vw = Instance.new("Weld")
					vw.Part0 = ball
					vw.Part1 = v
					vw.Parent = v
					v.Anchored = false
					v.Massless = true
					veins[i] = { part = v, weld = vw, ang = ang }
				end
				local light = Instance.new("PointLight")
				light.Name = "PMP_Glow"
				light.Color = VEIN
				light.Brightness = 0
				light.Range = 4
				light.Shadows = false
				light.Parent = ball
				table.insert(out, { arm = a, ball = ball, weld = w, veins = veins, light = light })
			end
		end
		return out
	end

	-- k: the arms' scale now; bump: 0..1, the top of a rep (the throb)
	local function bicepStep(kit: { any }?, k: number, bump: number)
		for _, b in ipairs(kit or {}) do
			local arm = b.arm.part
			if b.ball.Parent and arm.Parent then
				local grow = math.max(k - 1, 0)
				if grow < 0.05 then
					b.ball.Transparency = 1
					for _, v in ipairs(b.veins) do v.part.Transparency = 1 end
					b.light.Brightness = 0
				else
					local s = arm.Size
					local thick = math.min(s.X, s.Z)
					-- a ball on the front of the upper arm, a third of it out
					-- past the arm's front face, bigger as the stock goes up
					local d = thick * (0.55 + 0.75 * grow) * (1 + 0.12 * bump)
					b.ball.Size = Vector3.one * d
					b.ball.Transparency = 0
					b.weld.C0 = CFrame.new(0, s.Y * 0.12, -s.Z / 2 + d * 0.16)
					for _, v in ipairs(b.veins) do
						-- across the front of the ball, on its surface, tilted
						-- (the bar's length is its Z; turned upright, then tilted
						-- round the ball's front normal)
						v.part.Size = Vector3.new(0.045, 0.045, d * 0.45)
						v.weld.C0 = CFrame.Angles(0, 0, v.ang) * CFrame.new(0, d * 0.1, -d * 0.46)
							* CFrame.Angles(math.rad(90), 0, 0)
						v.part.Transparency = math.clamp(0.75 - grow * 0.4 - bump * 0.6, 0, 1)
					end
					b.light.Brightness = 0.6 + 2.2 * bump
					b.light.Range = 3 + 3 * bump
				end
			end
		end
	end

	local function armLength(char: Model): number
		local total = 0
		for _, n in ipairs({ "RightUpperArm", "RightLowerArm", "RightHand", "Right Arm" }) do
			local p = char:FindFirstChild(n)
			if p and p:IsA("BasePart") then total += p.Size.Y end
		end
		return if total > 0 then total else 2
	end

	local function shoulderDist(char: Model, rootY: number, lift: number): number
		local ua = char:FindFirstChild("RightUpperArm") or char:FindFirstChild("Right Arm")
		if ua and ua:IsA("BasePart") then
			return (ua.Position.Y + ua.Size.Y / 2) - (rootY - lift)
		end
		return lift + 1.5
	end

	-- the ticker's name: the display name, upper case, as a ticker
	local function tickerName(display: string): string
		local s = string.gsub(display, "[^%w]", "")
		if #s == 0 then s = "YOU" end
		return "$" .. string.sub(s, 1, 10)
	end

	local CHART_N = 40

	--[[
		OCT6 F3a (the owner's playtest, image 11): "$BEACON / NOT A REAL
		TICKER" confused her. The board now says what it is and whose it is:
		  PUMP AND DUMP                      +35.00%
		  $BEACON                              135.00
		  BEACON'S STOCK · BACKED BY BICEPS
		  (the chart)
		and on the owner's own screen the third line reads YOUR STOCK ·
		$BEACON (client/StuntsFlex swaps it: the label carries PMP_Owner /
		PMP_Yours attributes). White text; gold for the kicker and ticker.
	]]
	function Stunts:_pumpBoard(model: Model, cf: CFrame, ticker: string, display: string?, owner: string?): any
		local board = brick(model, "PMP_Board", Vector3.new(4.6, 2.5, 0.14), NAVY, cf)
		local trim = brick(model, "PMP_Trim", Vector3.new(4.8, 2.7, 0.08), GOLD, cf * CFrame.new(0, 0, 0.06))
		trim.Material = Enum.Material.Neon
		brick(model, "PMP_Wire", Vector3.new(0.05, 3, 0.05), Color3.fromRGB(30, 30, 34), cf * CFrame.new(-1.8, 2.75, 0))
		brick(model, "PMP_Wire", Vector3.new(0.05, 3, 0.05), Color3.fromRGB(30, 30, 34), cf * CFrame.new(1.8, 2.75, 0))
		-- Batch 14: the Blender ticker (gold frame + glow lip, bolts, eye
		-- bolts, cables); the board and its SurfaceGuis stay as they are
		if PropMesh then
			local okM, m = pcall(PropMesh.attach, "PMP_TickerBoard", board, { ref = "PMP_FrameRing" })
			if okM and m then
				for _, p in ipairs(model:GetChildren()) do
					if p:IsA("BasePart") and (p.Name == "PMP_Trim" or p.Name == "PMP_Wire") then p.Transparency = 1 end
				end
			end
		end
		local faces = {}
		for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
			local g = surface(board, face, 60)
			local root = Instance.new("Frame")
			root.BackgroundColor3 = NAVY
			root.BorderSizePixel = 0
			root.Size = UDim2.fromScale(1, 1)
			root.Parent = g
			local kicker = scaleLabel(root, "PUMP AND DUMP", UDim2.fromScale(0.04, 0.05), UDim2.fromScale(0.56, 0.14), GOLD,
				Enum.TextXAlignment.Left)
			kicker.Name = "Kicker"
			local chgL = scaleLabel(root, "+0.00%", UDim2.fromScale(0.6, 0.05), UDim2.fromScale(0.36, 0.14), UP, Enum.TextXAlignment.Right)
			local nameL = scaleLabel(root, ticker, UDim2.fromScale(0.04, 0.2), UDim2.fromScale(0.56, 0.22), WHITE, Enum.TextXAlignment.Left)
			nameL.Name = "Ticker"
			local priceL = scaleLabel(root, "100.00", UDim2.fromScale(0.6, 0.2), UDim2.fromScale(0.36, 0.22), WHITE, Enum.TextXAlignment.Right)
			local whose = if display and display ~= "" then display .. "'S STOCK" else "A STOCK"
			local tag = scaleLabel(root, whose .. " · BACKED BY BICEPS", UDim2.fromScale(0.04, 0.43), UDim2.fromScale(0.92, 0.1),
				WHITE, Enum.TextXAlignment.Left)
			tag.Name = "Owner"
			if owner then
				tag:SetAttribute("PMP_Owner", owner)
				tag:SetAttribute("PMP_Yours", "YOUR STOCK · " .. ticker)
			end
			local chart = Instance.new("Frame")
			chart.Name = "Chart"
			chart.BackgroundTransparency = 1
			chart.Position = UDim2.fromScale(0.04, 0.56)
			chart.Size = UDim2.fromScale(0.92, 0.38)
			chart.ClipsDescendants = false
			chart.Parent = root
			local segs = {}
			for i = 1, CHART_N - 1 do
				local s = Instance.new("Frame")
				s.BorderSizePixel = 0
				s.AnchorPoint = Vector2.new(0.5, 0.5)
				s.BackgroundColor3 = UP
				s.Visible = false
				s.Parent = chart
				segs[i] = s
			end
			table.insert(faces, { name = nameL, price = priceL, chg = chgL, chart = chart, segs = segs, owner = tag,
				kicker = kicker })
		end
		-- the chart's size in canvas pixels (60 px per stud)
		return { part = board, faces = faces, w = 4.6 * 60 * 0.92, h = 2.5 * 60 * 0.38 }
	end

	function Stunts:_drawPump(rec: any)
		local hist = rec.hist
		local n = #hist
		if n < 2 then return end
		local lo, hi = math.huge, -math.huge
		for _, v in ipairs(hist) do
			lo = math.min(lo, v)
			hi = math.max(hi, v)
		end
		lo = math.min(lo, 95)
		hi = math.max(hi, 105)
		local W, Hh = rec.board.w, rec.board.h
		local price = hist[n]
		local pct = (price / 100 - 1) * 100
		local colour = if rec.dumping or pct < 0 then DOWN else UP
		for _, f in ipairs(rec.board.faces) do
			f.price.Text = ("%.2f"):format(price)
			f.chg.Text = ("%s%.2f%%"):format(if pct >= 0 then "+" else "", pct)
			f.chg.TextColor3 = colour
			for i = 1, CHART_N - 1 do
				local s = f.segs[i]
				if i < n then
					local x0 = (i - 1) / (CHART_N - 1) * W
					local x1 = i / (CHART_N - 1) * W
					local y0 = (1 - (hist[i] - lo) / (hi - lo)) * Hh
					local y1 = (1 - (hist[i + 1] - lo) / (hi - lo)) * Hh
					local dx, dy = x1 - x0, y1 - y0
					local len = math.sqrt(dx * dx + dy * dy)
					s.Position = UDim2.fromScale((x0 + x1) / 2 / W, (y0 + y1) / 2 / Hh)
					s.Size = UDim2.fromScale((len + 1) / W, 3 / Hh)
					s.Rotation = math.deg(math.atan2(dy, dx))
					s.BackgroundColor3 = colour
					s.Visible = true
				else
					s.Visible = false
				end
			end
		end
	end

	-- the price at `t` seconds in: up to the peak by `rally`, then the dump
	function Stunts:_pumpPrice(rec: any, t: number): number
		local wig = math.sin(t * 2.3) * 1.4 + math.sin(t * 5.1 + 1) * 0.8
		if t < rec.rally then
			return 100 * (1 + rec.peak * smooth(t / rec.rally)) + wig
		end
		local k = smooth((t - rec.rally) / rec.dumpTime)
		local top = 100 * (1 + rec.peak)
		local bottom = 100 * (1 + rec.dumpTo)
		return top + (bottom - top) * k + wig * (1 - k) * 0.3
	end

	function Stunts:_pump(plr: Player): (boolean, string?)
		self.pumps = self.pumps or {}
		if self.pumps[plr.Name] then return false, "YOU ARE ALREADY PUMPING" end
		local root, hum = rootOf(plr)
		local char = plr.Character
		if not root or not hum or not char then return false, "YOU ARE NOT ON THE FLOOR" end
		local station, top, seatPos = self:_deskFor(plr, root)
		if not station or not top or not seatPos then return false, "NO DESK TO PUMP AT" end
		local P = F("THE_PUMP")
		local token = self.dayToken
		local display = Names.upperForUser(plr.Name)
		local y = self:_floorY()

		local toward = flat(seatPos - top.Position)
		if toward.Magnitude < 0.1 then toward = Vector3.new(0, 0, 1) end
		toward = toward.Unit
		local side = toward:Cross(Vector3.yAxis).Unit
		-- the floor behind your chair: your feet here, your head along the desk
		local feet = Vector3.new(seatPos.X, y, seatPos.Z) + toward * num(P.BEHIND, 2.6) - side * 2.2
		local broFeet = feet + toward * 2.4

		local model = Instance.new("Model")
		model.Name = "STN_Pump_" .. plr.Name
		model:SetAttribute("BSOwner", plr.Name)
		model.Parent = self:_folder()
		local boardAt = top.Position + Vector3.new(0, top.Size.Y / 2 + num(P.BOARD_HEIGHT, 4.6), 0)
		local ticker = tickerName(display)
		local board = self:_pumpBoard(model, CFrame.lookAt(boardAt, boardAt + toward), ticker, display, plr.Name)
		local rng = self.rng
		local rec = {
			owner = plr.Name, display = display, ticker = ticker, model = model, char = char, hum = hum, root = root,
			token = token, state = "coming", board = board, hist = { 100 }, feet = feet, broFeet = broFeet,
			dir = side, toward = toward, arms = armParts(char), scale = 1, maxScale = 1,
			rally = rng:NextNumber(num(P.RALLY_MIN, 12), num(P.RALLY_MAX, 22)),
			peak = rng:NextNumber(num(P.PEAK_MIN, 0.6), num(P.PEAK_MAX, 1.4)),
			dumpTime = num(P.DUMP, 2.5), dumpTo = num(P.DUMP_TO, -0.35),
			price = 100, nextSample = 0, dumping = false, deflated = false, pushups = 0, puffs = {},
		}
		self.pumps[plr.Name] = rec
		self:_drawPump(rec)
		self:_log("THE_PUMP", plr.Name, { ticker = ticker, rally = rec.rally, peak = rec.peak })

		task.spawn(function()
			local alive = function() return self.dayToken == token and self.pumps[plr.Name] == rec and model.Parent ~= nil end
			local from = Vector3.new(self.liftOut.X, y, self.liftOut.Z)
			local tname = "NPC_HypeMan"
			if not (self.templates and self.templates:FindFirstChild(tname)) then tname = "INT_Intern" end
			local rig = self:_rig(tname, "STN_GymBro_" .. plr.Name, from, FLOOR_CENTRE)
			if rig then
				rig.model:SetAttribute("BSOwner", plr.Name)
				rig.model.Parent = model
				-- the hype man's sign stays at home; a sweatband goes on
				for _, d in ipairs(rig.model:GetDescendants()) do
					if d:IsA("BasePart") and string.find(string.lower(d.Name), "sign") then d.Transparency = 1 end
				end
				local head = rig.model:FindFirstChild("Head")
				if head and head:IsA("BasePart") then
					-- W4 (2026-10-03 playtest): the old band was a box 1.06 x the
					-- head's Size, which on a mesh head sat across his eyes. Now a
					-- ring on the forehead, at hairline height, round the head's
					-- measured outline (Shared/HeadFit).
					local okFit, err = pcall(function()
						local HeadFit = require(game:GetService("ReplicatedStorage").Shared.HeadFit)
						local by, bh = HeadFit.foreheadY(head)
						local segs = HeadFit.band(head, model, "PMP_Sweatband", by, bh, 0.06, Color3.fromRGB(240, 240, 236), 16)
						for _, sg in ipairs(segs) do sg.Material = Enum.Material.Fabric end
						rec.band = { y = by, height = bh, parts = segs, head = head }
						-- Batch 14: the Blender terry band (inner radius 1, 1 tall)
						-- scaled to the ellipse through the measured ring, as the
						-- EZ crown is; the fitted segments stay (invisible)
						if PropMesh and PropMesh.has("SWB_Band") then pcall(function()
							local ring = HeadFit.ring(head, by, 24)
							local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
							for _, e in ipairs(ring) do
								local px, pz = math.sin(e.a) * e.r, -math.cos(e.a) * e.r
								x0, x1, z0, z1 = math.min(x0, px), math.max(x1, px), math.min(z0, pz), math.max(z1, pz)
							end
							local m = PropMesh.clone("SWB_Band", "SWB_Terry", Vector3.zero)
							if m then
								m.Name = "PMP_SweatbandMesh"
								PropMesh.scale(m, Vector3.new((x1 - x0) / 2 + 0.01, bh, (z1 - z0) / 2 + 0.01))
								m:PivotTo(head.CFrame * CFrame.new((x0 + x1) / 2, by, (z0 + z1) / 2))
								PropMesh.material(m, Enum.Material.Fabric)
								PropMesh.weld(m, head)
								m.Parent = model
								for _, sg in ipairs(segs) do sg.Transparency = 1 end
								rec.band.mesh = m
							end
						end) end
					end)
					if not okFit then
						warn("[StuntsFlex] sweatband did not fit: " .. tostring(err))
						local band = brick(model, "PMP_Sweatband", Vector3.new(head.Size.X * 1.04, head.Size.Y * 0.12, head.Size.Z * 1.04),
							Color3.fromRGB(240, 240, 236), head.CFrame * CFrame.new(0, head.Size.Y * 0.3, 0))
						band.Material = Enum.Material.Fabric
						weldAt(head, band)
					end
				end
				rig.arms = armJoints(rig.model)
				rec.rig = rig
				local aisle = broFeet + toward * 2
				for _, wp in ipairs({ Vector3.new(FLOOR_CENTRE.X, y, FLOOR_CENTRE.Z), aisle, broFeet }) do
					if not self:_glide(rig, wp, num(P.BRO_SPEED, 12), token) then return end
				end
			end
			if not alive() then return end
			local r2 = rootOf(plr)
			if not r2 or plr.Character ~= char then
				self:_endPump(plr.Name)
				return
			end
			-- down you go
			rec.hold = hold(hum, root)
			hum.PlatformStand = true
			rec.lift = rec.hold.lift
			rec.depth = num(P.DEPTH, 0.55)
			rec.theta = plankAngle(shoulderDist(char, root.Position.Y, rec.lift), armLength(char), rec.depth)
			rec.joints = armJoints(char)
			-- OCT6 F3a: the elbows, for a push-up you can see
			rec.shoulderD = shoulderDist(char, root.Position.Y, rec.lift)
			rec.elbows = elbowJoints(char)
			rec.l1, rec.l2 = armSegs(char)
			rec.kit = bicepKit(model, rec.arms)
			if rig then
				still(rig)
				rec.broShoulderD = shoulderDist(rig.model, rig.root.Position.Y, rig.feet)
				rec.broTheta = plankAngle(rec.broShoulderD, armLength(rig.model), rec.depth)
				rig.elbows = elbowJoints(rig.model)
				rig.l1, rig.l2 = armSegs(rig.model)
			end
			rec.state = "pumping"
			rec.t0 = os.clock()
			rec.show = self:_lightShow(model, "pump", CFrame.lookAt(boardAt + Vector3.new(0, 2.2, 0), feet),
				{ beams = 6, sweep = math.rad(50), range = 18, tilt = math.rad(-25), speed = 1.4 })
		end)
		return true
	end

	-- every Heartbeat: the push-ups, the price, the arms
	function Stunts:_stepPump(name: string, rec: any, now: number)
		local plr = Players:FindFirstChild(name)
		if not plr or (plr :: Player).Character ~= rec.char or rec.hum.Health <= 0 then
			self:_endPump(name)
			return
		end
		if rec.state ~= "pumping" and rec.state ~= "dumped" then return end
		local t = now - rec.t0
		local P = F("THE_PUMP")
		-- the push-up: the body rocks on the toes, arms straight down
		local per = num(P.PUSHUP_PERIOD, 1.3)
		local phase = (math.sin(t / per * 2 * math.pi) + 1) / 2
		-- OCT6 F3a: a real push-up — down by PUSHUP_DIP degrees, elbows
		-- bending to keep the hands on the floor, and up again (was a 5 degree
		-- rock on straight arms)
		local dip = math.rad(num(P.PUSHUP_DIP, 14))
		if rec.state == "pumping" then
			local th, alpha, beta = pushupPose(rec.theta, phase, dip, rec.shoulderD or 0, rec.depth, rec.l1 or 0,
				rec.l2 or 0, rec.elbows ~= nil and #rec.elbows > 0)
			local cf = plankCF(rec.feet, rec.dir, th, rec.lift, rec.depth)
			rec.root.CFrame = cf
			poseArms(rec.joints, math.pi / 2 - th - alpha, 0)
			poseElbows(rec.elbows, beta)
			rec.thLo = math.min(rec.thLo or th, th)
			rec.thHi = math.max(rec.thHi or th, th)
			rec.maxBend = math.max(rec.maxBend or 0, beta)
			if t / per > rec.pushups + 1 then rec.pushups += 1 end
			local rig = rec.rig
			if rig and rig.model.Parent then
				local bth, ba, bb = pushupPose(rec.broTheta or rec.theta, 1 - phase, dip, rec.broShoulderD or 0, rec.depth,
					rig.l1 or 0, rig.l2 or 0, rig.elbows ~= nil and #rig.elbows > 0)
				rig.root.CFrame = plankCF(rec.broFeet, rec.dir, bth, rig.feet, rec.depth)
				if rig.arms then poseArms(rig.arms, math.pi / 2 - bth - ba, 0) end
				poseElbows(rig.elbows, bb)
			end
		end
		-- the price, and the arms with it
		local price = self:_pumpPrice(rec, t)
		rec.price = price
		local gain = math.max(price / 100 - 1, 0)
		local k = math.min(1 + num(P.ARM_GAIN, 0.85) * gain, num(P.ARM_MAX, 2.3))
		if not rec.dumping and t >= rec.rally then
			rec.dumping = true
			self:_pumpDump(rec)
		end
		if rec.dumping then
			-- the arms go down with the price, never below their own size
			k = math.min(k, rec.scale)
		end
		-- OCT6 F3a: the throb at the top of every rep while it rallies
		local bump = 0
		if rec.state == "pumping" and not rec.dumping and k > 1.05 then
			bump = math.clamp((phase - 0.7) / 0.3, 0, 1) ^ 2
		end
		if not rec.deflated then
			local kp = k * (1 + num(P.PULSE, 0.1) * bump)
			if math.abs(kp - (rec.applied or 1)) > 0.004 then
				inflate(rec.arms, kp)
				rec.applied = kp
				rec.maxScale = math.max(rec.maxScale, kp)
			end
			rec.scale = k
			bicepStep(rec.kit, k, bump)
			rec.maxBump = math.max(rec.maxBump or 0, bump)
		end
		if now >= rec.nextSample then
			rec.nextSample = now + num(P.SAMPLE, 0.45)
			table.insert(rec.hist, price)
			if #rec.hist > CHART_N then table.remove(rec.hist, 1) end
			self:_drawPump(rec)
		end
		if rec.state == "pumping" and t >= rec.rally + rec.dumpTime then
			-- deflated: exactly back to the arms you came in with
			deflate(rec.arms)
			rec.scale = 1
			rec.applied = 1
			bicepStep(rec.kit, 1, 0)
			rec.deflated = true
			rec.state = "dumped"
			rec.finishAt = now + num(P.AFTER, 3)
		end
		if rec.state == "dumped" and now >= (rec.finishAt or now) then
			self:_pumpFinish(name, rec)
		end
	end

	-- the dump: lasers to red, an air puff off each arm, the hiss
	function Stunts:_pumpDump(rec: any)
		-- the top of the rally: the horn, then the dump
		rec.hornSound = sfx("PUMP_PEAK", rec.board and rec.board.part) ~= nil
		if rec.show and rec.show.host.Parent then
			for _, d in ipairs(rec.show.host:GetChildren()) do
				if d:IsA("Beam") then d.Color = ColorSequence.new(DOWN) end
			end
			rec.show.colours = { DOWN }
		end
		for _, a in ipairs(rec.arms) do
			if a.part.Parent then
				local att = Instance.new("Attachment")
				att.Name = "PMP_Puff"
				att.Parent = a.part
				local pe = Instance.new("ParticleEmitter")
				pe.Name = "PMP_Air"
				pe.Color = ColorSequence.new(Color3.fromRGB(240, 240, 240))
				pe.Transparency = NumberSequence.new(0.4, 1)
				pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0.7) })
				pe.Lifetime = NumberRange.new(0.4, 0.8)
				pe.Speed = NumberRange.new(2, 5)
				pe.SpreadAngle = Vector2.new(60, 60)
				pe.Rate = 40
				pe.Parent = att
				task.delay(rec.dumpTime, function()
					if att.Parent then att:Destroy() end
				end)
				table.insert(rec.puffs, att)
			end
		end
		local id = num(F("THE_PUMP").HISS_ID, 0)
		if id > 0 and rec.board.part.Parent then
			local s = Instance.new("Sound")
			s.Name = "PMP_Hiss"
			s.SoundId = "rbxassetid://" .. math.floor(id)
			s.Volume = num(F("THE_PUMP").HISS_VOLUME, 0.7)
			s.RollOffMaxDistance = 60
			s.Parent = rec.board.part
			s:Play()
		end
	end

	-- back on your feet; the gym bro leaves; the sad chart stays till the bell
	function Stunts:_pumpFinish(name: string, rec: any)
		rec.state = "done"
		restoreArms(rec.joints)
		restoreArms(rec.elbows)
		release(rec.hold, rec.feet + rec.toward * 0.5, -rec.toward)
		if rec.show and rec.show.host.Parent then rec.show.host:Destroy() end
		local rig = rec.rig
		if rig and rig.model.Parent then
			restoreArms(rig.arms)
			restoreArms(rig.elbows)
			local token = rec.token
			task.spawn(function()
				local from = Vector3.new(self.liftOut.X, self:_floorY(), self.liftOut.Z)
				rig.pos = Vector3.new(rec.broFeet.X, self:_floorY(), rec.broFeet.Z)
				rig.look = rec.toward
				self:_place(rig)
				for _, wp in ipairs({ rec.broFeet + rec.toward * 2, Vector3.new(FLOOR_CENTRE.X, from.Y, FLOOR_CENTRE.Z), from }) do
					if not self:_glide(rig, wp, num(F("THE_PUMP").BRO_SPEED, 12), token) then return end
				end
				if rig.model.Parent then rig.model:Destroy() end
			end)
		end
		local _ = name
	end

	-- the bell, a respawn, leaving: everything back
	function Stunts:_endPump(name: string)
		local rec = self.pumps and self.pumps[name]
		if not rec then return end
		self.pumps[name] = nil
		if not rec.deflated then
			deflate(rec.arms)
			rec.deflated = true
		end
		for _, a in ipairs(rec.puffs or {}) do
			if a.Parent then a:Destroy() end
		end
		restoreArms(rec.joints)
		restoreArms(rec.elbows)
		if rec.hold and not rec.hold.released then
			local alive = rec.hum.Parent == rec.char and rec.root.Parent ~= nil
			release(rec.hold, if alive then rec.feet + rec.toward * 0.5 else nil, -rec.toward)
		end
		if rec.model and rec.model.Parent then rec.model:Destroy() end
		rec.state = "ended"
	end

	-- ═════════════════════════════════════════════════════════════════
	-- the hooks into Stunts (wrapping what is there, so StuntsMemes and any
	-- later extension keep theirs)
	-- ═════════════════════════════════════════════════════════════════
	local prevPerform = Stunts._perform
	function Stunts:_perform(plr: Player, id: string, line: any, checkLedger: boolean): (boolean, string?)
		local method = MINE[id]
		if not method then return prevPerform(self, plr, id, line, checkLedger) end
		if not self.trading then return false, "THE MARKET IS CLOSED" end
		if checkLedger and self.ledger[plr.Name] ~= nil then return false, "ALREADY DONE TODAY" end
		local ok, why = self[method](self, plr)
		if ok then
			self.ledger[plr.Name] = id
			print(("[Stunts] %s fired %s"):format(plr.Name, id))
			pcall(function() require(script.Parent.Analytics).stuntUsed(plr, id) end) -- S3
		end
		return ok == true, why
	end

	function Stunts:_stepFlex(dt: number)
		local now = os.clock()
		for name, rec in pairs(self.snaps or {}) do
			if rec.stage ~= "done" then
				local plr = Players:FindFirstChild(name)
				if not plr or (plr :: Player).Character ~= rec.char or rec.hum.Health <= 0 or not rec.model.Parent then
					self:_endSnap(name, true)
				else
					self:_placeSnap(rec)
					if now >= rec.nextFlash then
						rec.nextFlash = now + self.rng:NextNumber(1.4, 3.2)
						self:_snapFlash(rec)
					end
				end
			else
				local plr = Players:FindFirstChild(name)
				if not plr or (plr :: Player).Character ~= rec.char then
					-- a new body is a new outfit: the gold suit went with the old one
					rec.restored = true
					self.snaps[name] = nil
				end
			end
		end
		for name, rec in pairs(self.pumps or {}) do
			if rec.state ~= "done" then self:_stepPump(name, rec, now) end
		end
		for name, rec in pairs(self.belts or {}) do
			if not rec.model.Parent then self.belts[name] = nil end
		end
		local _ = dt
	end

	function Stunts:_clearFlex()
		for name in pairs(self.snaps or {}) do self:_endSnap(name, true) end
		for name in pairs(self.belts or {}) do self:_endBelt(name) end
		for name in pairs(self.pumps or {}) do self:_endPump(name) end
	end

	function Stunts:_flexLeaving(plr: Player)
		if self.snaps and self.snaps[plr.Name] then self:_endSnap(plr.Name, true) end
		if self.belts and self.belts[plr.Name] then self:_endBelt(plr.Name) end
		if self.pumps and self.pumps[plr.Name] then self:_endPump(plr.Name) end
	end

	local prevClear = Stunts._clearMemes
	function Stunts:_clearMemes()
		if prevClear then pcall(prevClear, self) end
		local ok, err = pcall(self._clearFlex, self)
		if not ok then warn("[StuntsFlex] clear: " .. tostring(err)) end
	end

	local prevStep = Stunts._stepMemes
	function Stunts:_stepMemes(dt: number)
		if prevStep then
			local ok, err = pcall(prevStep, self, dt)
			if not ok then warn("[Stunts] edit / glow up step: " .. tostring(err)) end
		end
		local ok, err = pcall(self._stepFlex, self, dt)
		if not ok then warn("[StuntsFlex] step: " .. tostring(err)) end
	end

	local prevLeaving = Stunts._memesLeaving
	function Stunts:_memesLeaving(plr: Player)
		if prevLeaving then pcall(prevLeaving, self, plr) end
		pcall(self._flexLeaving, self, plr)
	end

	-- an edit or a glow up ending must not switch off a storm still raining
	for _, m in ipairs({ "_endEdit", "_endGlow" }) do
		local prev = Stunts[m]
		if prev then
			Stunts[m] = function(self, name)
				prev(self, name)
				local tint, secs = self:_flexWash()
				if tint then self.event:FireAllClients({ kind = "party", on = true, seconds = secs, tint = tint }) end
			end
		end
	end

	-- probe: a string, never a table (BindableFunction copies tables)
	function Stunts:flexReport(name: string?): string
		local plr = if name then Players:FindFirstChild(name) else Players:GetPlayers()[1]
		if not plr then return "no player" end
		local out = {}
		local s = self.snaps and self.snaps[plr.Name]
		if s then
			table.insert(out, ("snap: stage=%s suit=%d worn=%s flashes=%d rise=%.2f"):format(s.stage, s.suit,
				table.concat(s.worn, ","), s.flashes, s.peakRoot - s.startRoot))
		end
		local b = self.belts and self.belts[plr.Name]
		if b then
			table.insert(out, ("belt: state=%s peeled=%d/%s roll=%.2f speed=%.2f"):format(b.state, b.peeled,
				tostring(b.total), b.maxRoll, b.walked / math.max(b.walkTime, 1e-3)))
		end
		local p = self.pumps and self.pumps[plr.Name]
		if p then
			table.insert(out, ("pump: %s state=%s price=%.2f scale=%.2f max=%.2f pushups=%d"):format(p.ticker, p.state,
				p.price, p.scale, p.maxScale, p.pushups))
		end
		return if #out == 0 then "none" else table.concat(out, " | ")
	end

	local _ = Config
end
