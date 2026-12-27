--!nonstrict
--[[
	StuntsSpectacle — OCT3 LANE D2. THE BURN, a LARP stunt (The Dark Knight's
	money fire, made a stunt). An extension of Stunts' own class, installed by
	a guarded block at the bottom of Stunts.luau exactly like StuntsMemes, so
	the gate, the ledger, the folder, the bell and the light show are Stunts'.

	THE BURN
	  OCT6 F2 (the owner's 2026-10-06 playtest): YOU STAY INSIDE. You are
	  stood at the window, just inside the glass (INSIDE_GAP), at the first
	  clear spot along it nearest you; the balcony, the pile and the fire are
	  OUTSIDE in front of you; the aerial ladder's bucket comes up beside the
	  balcony at the glass and the firefighter in it looks IN at you (he turns
	  to the pile to spray it, and back to you when it is out). The older
	  text below described you standing out on the balcony.

	  There is no roof anybody can reach (the ceiling slab at y 12-13 is the
	  top of the building and nothing leads up to it, measured 2026-10-03).
	  So the stunt builds a BALCONY for itself outside the south window wall
	  (the glass at z = -49, 110 studs of it), at floor level, in line with
	  you, and the whole floor watches through the glass:

	    0 s      you are stood on the balcony beside a pile of prop money
	             (banded stacks and loose notes; every note says PROP), it
	             catches: Fire instances, flame / ember / smoke emitters, an
	             orange light that flickers, notes curling up off the top and
	             blackening as they go. Gold lasers sweep the sky behind it.
	    LADDER_AT  an aerial ladder rises up past the balcony edge from the
	             street with a firefighter in the bucket, lights flashing.
	    SPRAY_AT the foam goes on.
	    OUT_AT   the fire is out. Smoke. The notes are black. They still say
	             PROP.
	    SECONDS  you are put back where you were, the balcony goes.

	  You stand still on the balcony (WalkSpeed 0, put back after, at the
	  bell, on leaving, on respawn). One balcony on the floor at a time.

	  "X IS SETTING FIRE TO A PILE OF MONEY / It is prop money. Somebody
	  called the fire department anyway." — the banner IS the joke here.

	Hooks: Stunts' local STUNT_IDS gets THE_BURN through the helper table;
	_perform, _clearAll, _playerLeaving and start are wrapped (the original
	always runs), so Stunts.luau carries only the install block. Records the
	tests read: self.burns[name], Stunts:burnReport(name).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
-- OCT6 F2: the clear spot along the window, nearest you first
local StagingRules: any = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("StagingRules"))

-- Batch 14 (2026-10-05): Blender meshes over the balcony and the aerial
-- ladder (shared/PropMesh); guarded — the Parts stay as the fallback
local PropMesh: any = (function()
	local ok, mod = pcall(function()
		return require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("PropMesh", 5) :: ModuleScript)
	end)
	return if ok then mod else nil
end)()

return function(Stunts: any, H: any)
	local brick, faceText, weldAt = H.brick, H.faceText, H.weldAt
	local num, flat = H.num, H.flat
	local Names = H.Names
	local FLEX = H.FLEX or {}
	local IDS = H.STUNT_IDS

	if IDS then IDS.THE_BURN = true end

	local GOLD = Color3.fromRGB(245, 179, 1)
	local NAVY = Color3.fromRGB(16, 28, 50)
	local CASH = Color3.fromRGB(71, 115, 81)
	local PAPER = Color3.fromRGB(232, 226, 213)
	local CHAR = Color3.fromRGB(30, 26, 22)
	local CONCRETE = Color3.fromRGB(150, 148, 142)
	local RAIL = Color3.fromRGB(60, 62, 68)
	local RED = Color3.fromRGB(196, 32, 28)
	local YELLOW = Color3.fromRGB(232, 190, 40)

	-- the window wall, measured: glass at z -49.2 .. -48.8, outer face of the
	-- sill/mullions at z -50.1, the room x -55 .. 55, floor top y 0
	local WALL_OUT = -50.15
	local DECK_DEPTH = 10
	local DECK_WIDTH = 16
	-- OCT6 F2: the glass's inner face (you stand inside it, INSIDE_GAP back)
	local INNER_GLASS = -48.8
	Stunts.BURN_INNER_GLASS = INNER_GLASS
	Stunts.BURN_WALL_OUT = WALL_OUT

	-- OCT6 F2: nothing solid of the map where you would stand at the window
	-- (a desk or chair against the glass): a 2.4 x 5 x 2.4 box from just
	-- above the floor; characters and the stunts' own folders are ignored
	function Stunts:_burnSpotClear(at: Vector3, char: Instance?): boolean
		local map = workspace:FindFirstChild("BrokeStreet_Map")
		if not map then return true end
		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { map }
		params.RespectCanCollide = true
		local box = CFrame.new(at.X, at.Y + 0.4 + 2.5, at.Z)
		local hits = workspace:GetPartBoundsInBox(box, Vector3.new(2.4, 5, 2.4), params)
		for _, p in ipairs(hits) do
			if not (char and p:IsDescendantOf(char)) then return false end
		end
		return true
	end

	local function B(): any
		return FLEX.THE_BURN or {}
	end

	local function rootOf(plr: Player): (BasePart?, Humanoid?)
		local c = plr.Character
		local hum = c and c:FindFirstChildOfClass("Humanoid")
		local root = c and c:FindFirstChild("HumanoidRootPart")
		if not hum or hum.Health <= 0 or not root then return nil, nil end
		return root :: BasePart, hum
	end

	-- "PROP" on the top of a note (or a stack's top note)
	local function prop(p: BasePart)
		local t = faceText(p, Enum.NormalId.Top, "PROP", 22, NAVY, nil)
		t.Name = "BRN_PropText"
		t.Parent.Name = "BRN_Prop"
		return t
	end

	local function emitter(parent: Instance, name: string, props: { [string]: any }): ParticleEmitter
		local pe = Instance.new("ParticleEmitter")
		pe.Name = name
		for k, v in pairs(props) do (pe :: any)[k] = v end
		pe.Parent = parent
		return pe
	end

	-- ── the set ────────────────────────────────────────────────────────
	local function buildBalcony(model: Model, x: number, y: number): any
		local z0 = WALL_OUT - DECK_DEPTH / 2
		local deck = brick(model, "BRN_Deck", Vector3.new(DECK_WIDTH, 0.6, DECK_DEPTH), CONCRETE,
			CFrame.new(x, y - 0.3, z0))
		deck.Material = Enum.Material.Concrete
		deck.CanCollide = true
		-- railings: the two sides and the far edge (a gap at the far edge's
		-- middle where the ladder comes up), plus invisible walls so nobody
		-- walks off a skyscraper
		local function rail(name: string, size: Vector3, cf: CFrame)
			local r = brick(model, name, size, RAIL, cf)
			r.Material = Enum.Material.Metal
			local wall = brick(model, name .. "Guard", Vector3.new(size.X, 8, size.Z), RAIL, cf * CFrame.new(0, 3.5, 0))
			wall.Transparency = 1
			wall.CanCollide = true
		end
		local half = DECK_WIDTH / 2
		local zFar = WALL_OUT - DECK_DEPTH
		rail("BRN_RailW", Vector3.new(0.2, 3.2, DECK_DEPTH), CFrame.new(x - half + 0.1, y + 1.6, z0))
		rail("BRN_RailE", Vector3.new(0.2, 3.2, DECK_DEPTH), CFrame.new(x + half - 0.1, y + 1.6, z0))
		rail("BRN_RailS1", Vector3.new(half - 2, 3.2, 0.2), CFrame.new(x - half / 2 - 1, y + 1.6, zFar + 0.1))
		rail("BRN_RailS2", Vector3.new(half - 2, 3.2, 0.2), CFrame.new(x + half / 2 + 1, y + 1.6, zFar + 0.1))
		-- the gap the ladder fills is guarded too (invisibly)
		local gap = brick(model, "BRN_GapGuard", Vector3.new(4, 8, 0.2), RAIL, CFrame.new(x, y + 4, zFar + 0.1))
		gap.Transparency = 1
		gap.CanCollide = true
		-- Batch 14: the Blender balcony (deck, nosing, glass balustrade on
		-- posts, handrail; BRN_BalconyDeck on the Parts deck). The Parts keep
		-- their collisions and guards, invisible.
		if PropMesh then
			local okM, m = pcall(PropMesh.clone, "BRN_Balcony", "BRN_BalconyDeck", Vector3.new(0, -0.3, 0))
			if okM and m then
				m.Name = "BRN_BalconyMesh"
				m:PivotTo(CFrame.new(x, y, z0))
				m.Parent = model
				deck.Transparency = 1
				for _, n in ipairs({ "BRN_RailW", "BRN_RailE", "BRN_RailS1", "BRN_RailS2" }) do
					local r = model:FindFirstChild(n)
					if r and r:IsA("BasePart") then r.Transparency = 1 end
				end
				local g = PropMesh.part(m, "BRN_BalconyGlass")
				if g then g.Transparency = 0.55 end
			end
		end
		return { deck = deck, zFar = zFar, z0 = z0 }
	end

	-- PLACEHOLDERS (2026-10-14): the stacks and the loose notes wear the
	-- Blender BNK_NoteStack (as MONEY_BELT does), fitted to each brick. The
	-- bricks stay as invisible hosts: they keep the names, the PROP label
	-- (a SurfaceGui shows on an invisible part) and the weld; the mesh's
	-- parts go in `skins` with their own colours, so the fire chars them.
	-- No mesh in PropLibrary: the bricks show, as before.
	local function skin(host: BasePart, size: Vector3, skins: { any }): boolean
		if not PropMesh then return false end
		local okM, m = pcall(PropMesh.attach, "BNK_NoteStack", host, { fit = size, hide = true })
		if not (okM and m) then return false end
		for _, p in ipairs(PropMesh.parts(m)) do
			table.insert(skins, { part = p, colour = p.Color })
		end
		return true
	end

	-- the money, on the deck at `at`; also the mesh parts to char
	local function buildPile(model: Model, at: Vector3, rng: Random): ({ BasePart }, { any })
		local B_ = B()
		local notes = {}
		local skins = {}
		local stacks = math.floor(num(B_.STACKS, 10))
		for i = 1, stacks do
			local a = (i / stacks) * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
			local r = if i <= 3 then 0.3 else rng:NextNumber(0.7, 1.5)
			local layer = if i <= 3 then 1 else 0
			local pos = at + Vector3.new(math.cos(a) * r, 0.18 + layer * 0.36, math.sin(a) * r)
			local cf = CFrame.new(pos) * CFrame.Angles(rng:NextNumber(-0.1, 0.1), rng:NextNumber(0, math.pi), rng:NextNumber(-0.1, 0.1))
			local stack = brick(model, "BRN_Stack", Vector3.new(2, 0.34, 0.9), PAPER, cf)
			local face = brick(model, "BRN_Note", Vector3.new(1.86, 0.03, 0.8), CASH, cf * CFrame.new(0, 0.18, 0))
			local strap = brick(model, "BRN_Strap", Vector3.new(0.44, 0.38, 0.96), Color3.fromRGB(205, 50, 45), cf)
			prop(face)
			table.insert(notes, face)
			stack.Name = "BRN_StackPaper"
			strap.Name = "BRN_StackStrap"
			if skin(stack, stack.Size, skins) then
				-- the mesh has its own top note and paper band
				face.Transparency = 1
				strap.Transparency = 1
			end
		end
		for _ = 1, math.floor(num(B_.SINGLES, 14)) do
			local a = rng:NextNumber(0, math.pi * 2)
			local r = rng:NextNumber(1.2, 2.6)
			local cf = CFrame.new(at + Vector3.new(math.cos(a) * r, 0.04, math.sin(a) * r))
				* CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
			local note = brick(model, "BRN_Note", Vector3.new(2.1, 0.05, 1.15), CASH, cf)
			prop(note)
			table.insert(notes, note)
			skin(note, note.Size, skins)
		end
		return notes, skins
	end

	local function buildFire(model: Model, at: Vector3): any
		local core = brick(model, "BRN_FireCore", Vector3.new(3.2, 0.4, 3.2), Color3.new(0, 0, 0), CFrame.new(at + Vector3.new(0, 0.6, 0)))
		core.Transparency = 1
		local fires = {}
		for i, off in ipairs({ Vector3.new(0, 0, 0), Vector3.new(0.9, 0, 0.4), Vector3.new(-0.8, 0, -0.5) }) do
			local holder = brick(model, "BRN_FireHolder" .. i, Vector3.new(0.4, 0.4, 0.4), Color3.new(0, 0, 0),
				CFrame.new(at + off + Vector3.new(0, 0.5, 0)))
			holder.Transparency = 1
			local f = Instance.new("Fire")
			f.Name = "BRN_Fire"
			f.Size = if i == 1 then 9 else 6
			f.Heat = if i == 1 then 14 else 10
			f.Color = Color3.fromRGB(255, 120, 30)
			f.SecondaryColor = Color3.fromRGB(255, 210, 80)
			f.Parent = holder
			table.insert(fires, { fire = f, size = f.Size })
		end
		local att = Instance.new("Attachment")
		att.Parent = core
		local flames = emitter(att, "BRN_Flames", {
			Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 230, 120)),
				ColorSequenceKeypoint.new(0.4, Color3.fromRGB(255, 120, 30)), ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 30, 10)) }),
			LightEmission = 1,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(1, 0.2) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(0.6, 1.1),
			Rate = 60,
			Speed = NumberRange.new(4, 7),
			SpreadAngle = Vector2.new(18, 18),
			EmissionDirection = Enum.NormalId.Top,
			Shape = Enum.ParticleEmitterShape.Box,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		})
		local embers = emitter(att, "BRN_Embers", {
			Color = ColorSequence.new(Color3.fromRGB(255, 170, 60)),
			LightEmission = 1,
			Size = NumberSequence.new(0.12),
			Lifetime = NumberRange.new(1.5, 3),
			Rate = 30,
			Speed = NumberRange.new(5, 11),
			SpreadAngle = Vector2.new(35, 35),
			Acceleration = Vector3.new(0.6, 1.5, 0),
			EmissionDirection = Enum.NormalId.Top,
		})
		local smoke = emitter(att, "BRN_Smoke", {
			Color = ColorSequence.new(Color3.fromRGB(70, 66, 62), Color3.fromRGB(130, 128, 124)),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 6) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(3, 5),
			Rate = 10,
			Speed = NumberRange.new(4, 6),
			SpreadAngle = Vector2.new(15, 15),
			RotSpeed = NumberRange.new(-30, 30),
			EmissionDirection = Enum.NormalId.Top,
		})
		local light = Instance.new("PointLight")
		light.Name = "BRN_Glow"
		light.Color = Color3.fromRGB(255, 140, 50)
		light.Range = 22
		light.Brightness = 3
		light.Shadows = false
		light.Parent = core
		return { core = core, fires = fires, flames = flames, embers = embers, smoke = smoke, light = light }
	end

	-- the aerial ladder's bucket, a firefighter in it, the ladder below it
	local function dressFirefighter(model: Model)
		if model:GetAttribute("BSFirefighter") then return end
		local torso = (model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso")) :: BasePart?
		local head = model:FindFirstChild("Head") :: BasePart?
		if torso then
			local coat = brick(model, "FF_Coat", torso.Size + Vector3.new(0.12, 0.1, 0.12), YELLOW, torso.CFrame)
			coat.Material = Enum.Material.Fabric
			weldAt(torso, coat)
			for _, y in ipairs({ -0.25, 0.15 }) do
				local s = brick(model, "FF_Stripe", Vector3.new(torso.Size.X + 0.16, 0.12, torso.Size.Z + 0.16),
					Color3.fromRGB(225, 230, 232), torso.CFrame * CFrame.new(0, y * torso.Size.Y, 0))
				s.Material = Enum.Material.Neon
				weldAt(torso, s)
			end
		end
		if head then
			-- B9 (2026-10-04, L2): fitted with Shared.HeadFit (measured outline
			-- and crown), the box-sized fallback only if that fails
			local fitted = pcall(function()
				local HeadFit = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("HeadFit", 2) :: ModuleScript) :: any
				HeadFit.helmet(head, model, { name = "FF_Helmet", brimName = "FF_Brim", colour = RED })
				model:SetAttribute("HelmetFit", true)
			end)
			if not fitted then
				local hs = head.Size
				local dome = brick(model, "FF_Helmet", Vector3.new(hs.X * 1.15, hs.Y * 0.55, hs.Z * 1.15), RED,
					head.CFrame * CFrame.new(0, hs.Y * 0.38, 0))
				weldAt(head, dome)
				local brim = brick(model, "FF_Brim", Vector3.new(hs.X * 1.5, 0.08, hs.Z * 1.6), RED,
					head.CFrame * CFrame.new(0, hs.Y * 0.14, hs.Z * 0.12))
				weldAt(head, brim)
			end
		end
	end

	-- B9: the tests fit the fallback kit on a stand-in
	Stunts._ffDressFallback = dressFirefighter

	--[[
		BURN SUIT (2026-10-15): the owner's turnout suit on a borrowed rig.
		THE BURN's firefighter is the fire drill's FIR_Firefighter (OfficeDrills
		buildRig: Config.OUTFITS.FIRE_SUIT, 78731897442387, worn through a
		HumanoidDescription, kitted by SetPieces._dressFirefighter), the same
		man the drill sends. Only when that template is missing (its catalogue
		load failed, or a run fires before the boot build lands) does the
		bucket get a borrowed rig, and then the yellow Parts coat goes on AT
		ONCE (the ladder is already rising; nothing here may yield on the
		stunt's step) and this tries the same catalogue suit behind it. If the
		suit lands, the Parts coat and its stripes come off; if not, the coat
		stays. Returns at once; the work is task.spawned.
	]]
	local function wearFireSuit(model: Model)
		local O = (H.Config and H.Config.OUTFITS) or {}
		local id = tonumber(O.FIRE_SUIT)
		local hum = model:FindFirstChildOfClass("Humanoid")
		if not id or not hum then return end
		task.spawn(function()
			local ok, err = pcall(function()
				local desc = hum:GetAppliedDescription()
				local list = desc:GetAccessories(true)
				table.insert(list, { AssetId = id, AccessoryType = Enum.AccessoryType.Jacket, IsLayered = true, Order = 11 })
				desc:SetAccessories(list, true)
				hum:ApplyDescription(desc)
			end)
			if not model.Parent then return end
			local suited = false
			for _, a in ipairs(model:GetChildren()) do
				if a:IsA("Accessory") and a.AccessoryType == Enum.AccessoryType.Jacket then
					suited = true
					for _, p in ipairs(a:GetDescendants()) do
						if p:IsA("BasePart") then
							p.CanCollide = false
							p.CanTouch = false
							p.CanQuery = false
							p.Massless = true
						end
					end
				end
			end
			model:SetAttribute("FireSuit", suited)
			if not suited then
				warn("[Stunts] THE BURN: the fire suit did not load, the Parts coat stays: " .. tostring(if ok then "no jacket" else err))
				return
			end
			for _, d in ipairs(model:GetChildren()) do
				if d.Name == "FF_Coat" or d.Name == "FF_Stripe" then d:Destroy() end
			end
		end)
	end
	Stunts._ffWearSuit = wearFireSuit

	-- OCT6 F2: the bucket comes up beside the balcony, right at the glass, on
	-- the side toward the middle of the building, so the firefighter in it is
	-- a few studs from the player inside and looks IN at them
	local function bucketCFFor(x: number, y: number): CFrame
		local side = if x > 0 then -1 else 1
		return CFrame.new(x + side * (DECK_WIDTH / 2 + 1.9), y - 0.1, WALL_OUT - 2.2)
	end
	Stunts._burnBucketCF = bucketCFFor

	local function buildLadder(model: Model, x: number, y: number, zFar: number): any
		local _ = zFar
		local bucketCF = bucketCFFor(x, y)
		local lift = Instance.new("Model")
		lift.Name = "BRN_Ladder"
		lift.Parent = model
		local floor = brick(lift, "BRN_Bucket", Vector3.new(3.2, 0.3, 2.6), RED, bucketCF)
		local function side(name: string, size: Vector3, off: Vector3)
			brick(lift, name, size, RED, bucketCF * CFrame.new(off))
		end
		side("BRN_BucketS", Vector3.new(3.2, 1.6, 0.15), Vector3.new(0, 0.8, -1.25))
		side("BRN_BucketW", Vector3.new(0.15, 1.6, 2.6), Vector3.new(-1.55, 0.8, 0))
		side("BRN_BucketE", Vector3.new(0.15, 1.6, 2.6), Vector3.new(1.55, 0.8, 0))
		-- the ladder down to the street (well, down out of sight)
		for _, dx in ipairs({ -0.7, 0.7 }) do
			local rl = brick(lift, "BRN_LadderRail", Vector3.new(0.18, 30, 0.18), Color3.fromRGB(200, 200, 205),
				bucketCF * CFrame.new(dx, -15, -2.4) * CFrame.Angles(math.rad(-12), 0, 0))
			rl.Material = Enum.Material.Metal
		end
		for k = 0, 14 do
			local rung = brick(lift, "BRN_Rung", Vector3.new(1.4, 0.12, 0.12), Color3.fromRGB(200, 200, 205),
				bucketCF * CFrame.new(0, -15, -2.4) * CFrame.Angles(math.rad(-12), 0, 0) * CFrame.new(0, -14 + k * 2, 0))
			rung.Material = Enum.Material.Metal
		end
		-- the lights: red and blue, alternating
		local lights = {}
		for i, dx in ipairs({ -1.4, 1.4 }) do
			local bulb = brick(lift, "BRN_Beacon", Vector3.new(0.35, 0.35, 0.35), if i == 1 then RED else Color3.fromRGB(40, 90, 255),
				bucketCF * CFrame.new(dx, 1.75, -1.25))
			bulb.Material = Enum.Material.Neon
			local l = Instance.new("PointLight")
			l.Color = bulb.Color
			l.Range = 14
			l.Brightness = 0
			l.Parent = bulb
			table.insert(lights, l)
		end
		-- Batch 14: the Blender bucket, rail, console and truss ladder
		-- (BRN_AerialFloor on the Parts floor); it rides in `lift`, so the
		-- ladder's PivotTo moves it. The Parts stay, invisible (not the beacons).
		if PropMesh then
			local okM, m = pcall(PropMesh.clone, "BRN_Aerial", "BRN_AerialFloor", Vector3.zero)
			if okM and m then
				m.Name = "BRN_AerialMesh"
				m:PivotTo(bucketCF)
				m.Parent = lift
				for _, p in ipairs(lift:GetChildren()) do
					if p:IsA("BasePart") and p.Name ~= "BRN_Beacon" then p.Transparency = 1 end
				end
			end
		end
		lift.PrimaryPart = floor
		return { model = lift, top = bucketCF, lights = lights }
	end

	-- ── the stunt ──────────────────────────────────────────────────────
	function Stunts:_theBurn(plr: Player): (boolean, string?)
		self.burns = self.burns or {}
		for _, other in pairs(self.burns) do
			if other then return false, "THE BALCONY IS IN USE" end
		end
		local root, hum = rootOf(plr)
		if not root or not hum then return false, "YOU ARE NOT ON THE FLOOR" end
		local B_ = B()
		local secs = num(B_.SECONDS, 24)
		local token = self.dayToken
		local display = Names.upperForUser(plr.Name)
		local y = self:_floorY()
		-- OCT6 F2 (the owner: "keep the player INSIDE the building"): you stand
		-- at the window, inside, at the first clear spot along the glass nearest
		-- you; the balcony and the burning pile are OUTSIDE, straight in front
		local lo, hi = -55 + DECK_WIDTH / 2 + 1, 55 - DECK_WIDTH / 2 - 1
		local insideZ = INNER_GLASS + num(B_.INSIDE_GAP, 1.6)
		local x = math.clamp(root.Position.X, lo, hi)
		for _, cx in ipairs(StagingRules.nearestOrder(root.Position.X, lo, hi, 1.5)) do
			if self:_burnSpotClear(Vector3.new(cx, y, insideZ), plr.Character) then
				x = cx
				break
			end
		end

		local model = Instance.new("Model")
		model.Name = "STN_Burn_" .. plr.Name
		model:SetAttribute("BSOwner", plr.Name)
		local deck = buildBalcony(model, x, y)
		-- the pile: on the deck right in front of you, through the glass
		local pileAt = Vector3.new(x + 0.4, y, WALL_OUT - 3.0)
		local notes, skins = buildPile(model, pileAt, self.rng)
		local fire = buildFire(model, pileAt)
		model.Parent = self:_folder()

		-- you, INSIDE at the glass, facing the fire
		local standAt = Vector3.new(x, y, insideZ)
		local char = plr.Character
		local feet = if hum.RigType == Enum.HumanoidRigType.R15 then hum.HipHeight + root.Size.Y / 2 else 3
		-- 2026-10-05: through SeatSafe (Sit = false until the seat is empty);
		-- the old weld:Destroy() could leave hum.SeatPart stuck on the chair
		require(script.Parent:WaitForChild("SeatSafe")).standUp(hum)
		local saved = root.CFrame
		local savedGround = saved
		pcall(function()
			local c = char :: Model
			local ground = Vector3.new(standAt.X, y + feet + 0.1, standAt.Z)
			c:PivotTo(CFrame.lookAt(ground, Vector3.new(pileAt.X, ground.Y, pileAt.Z)))
		end)
		local rec = {
			owner = plr.Name, model = model, notes = notes, skins = skins, fire = fire, deck = deck, token = token,
			char = char, hum = hum, walk = hum.WalkSpeed, jump = hum.JumpPower, jumpH = hum.JumpHeight,
			saved = savedGround, t0 = os.clock(), secs = secs, x = x, y = y, pileAt = pileAt,
			stage = "burning", flying = {}, nextFly = 0, sprayed = false,
			standAt = standAt, inside = true,   -- OCT6 F2
		}
		self.burns[plr.Name] = rec
		hum.WalkSpeed = 0
		hum.JumpPower = 0
		hum.JumpHeight = 0

		-- the light show: gold lasers from behind the pile, up into the sky
		rec.show = self:_lightShow(model, "gold", CFrame.lookAt(pileAt + Vector3.new(0, 1, -3), pileAt + Vector3.new(0, 1, -30)),
			{ beams = 6, sweep = math.rad(55), range = 60, tilt = math.rad(28), speed = 0.9 })

		self:_floorBanner("THE_BURN", "THE BURN",
			("%s IS SETTING FIRE TO A PILE OF MONEY"):format(display),
			"It is prop money. Somebody called the fire department anyway.", plr.Name)
		self:_log("THE_BURN", plr.Name, { notes = #notes, x = x })
		task.delay(secs, function()
			if self.dayToken ~= token or (self.burns and self.burns[plr.Name]) ~= rec then return end
			self:_endBurn(plr.Name, true)
		end)
		return true
	end

	-- the fire department, at LADDER_AT
	function Stunts:_burnLadder(rec: any)
		local ladder = buildLadder(rec.model, rec.x + 0.0, rec.y, rec.deck.zFar)
		rec.ladder = ladder
		rec.ladderTop = ladder.top
		local depth = 26
		ladder.model:PivotTo(ladder.top * CFrame.new(0, -depth, 0))
		rec.ladderDepth = depth
		-- the firefighter stands in the bucket
		-- Integration pass: lane C2 builds FIR_Firefighter into
		-- ServerStorage.SetPieces at boot; that is the fire department. The
		-- dressed NPC_Plumber stays as the fallback.
		local tpl = self.templates and (self.templates:FindFirstChild("FIR_Firefighter")
			or self.templates:FindFirstChild("NPC_Firefighter") or self.templates:FindFirstChild("NPC_Plumber"))
		local rigName = if tpl then tpl.Name else "INT_Intern"
		local at = (ladder.top * CFrame.new(0, 0.15, 0.2)).Position
		-- OCT6 F2: he comes up LOOKING IN at you through the glass
		local lookIn = rec.standAt or rec.pileAt
		local rig = self:_rig(rigName, "STN_Firefighter_" .. rec.owner, Vector3.new(at.X, at.Y - depth, at.Z), lookIn)
		if rig then
			rig.model:SetAttribute("BSOwner", rec.owner)
			rig.model.Parent = rec.model
			local kitted = false
			if rigName == "FIR_Firefighter" then
				-- C2's own kit (helmet, brim, shield, reflective bands), so the
				-- two fire departments match; ours if that is unavailable
				local okK = pcall(function()
					local SP = require(script.Parent:FindFirstChild("SetPieces") :: ModuleScript) :: any
					SP._dressFirefighter(nil, rig.model)
				end)
				kitted = okK and rig.model:FindFirstChild("FIR_Helmet") ~= nil
			elseif rigName == "NPC_Firefighter" then
				kitted = true
			end
			if not kitted then
				-- BURN SUIT (2026-10-15): the Parts coat now, the catalogue suit over it
				dressFirefighter(rig.model)
				wearFireSuit(rig.model)
			end
			-- the hose: a nozzle in front of him
			local torso = (rig.model:FindFirstChild("UpperTorso") or rig.model:FindFirstChild("Torso") or rig.root) :: BasePart
			local nozzle = brick(rig.model, "FF_Nozzle", Vector3.new(0.3, 0.3, 1.2), Color3.fromRGB(40, 40, 44),
				torso.CFrame * CFrame.new(0.4, -0.2, -0.9))
			weldAt(torso, nozzle)
			rec.nozzle = nozzle
			rec.rig = rig
			rig.baseY = at.Y
		end
		-- the fire department arriving (2026-10-04: Config.SOUND_USE.BURN_FIRE_DEPT),
		-- at the top of the ladder; it goes with the stunt's model
		pcall(function()
			local SB = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("SoundBank", 5) :: ModuleScript) :: any
			local host = rec.rig and rec.rig.root
			rec.siren = SB.playUse("BURN_FIRE_DEPT", host or ladder.top.Position)
		end)
		self:_log("THE_BURN:ladder", rec.owner, { rig = rigName })
	end

	-- OCT6 F2: the firefighter turns (flat) to face `at`
	function Stunts:_burnFace(rec: any, at: Vector3)
		local rig = rec.rig
		if not (rig and rig.model.Parent) then return end
		local d = flat(at - rig.pos)
		if d.Magnitude < 0.05 then return end
		rig.look = d.Unit
		rec.ffLook = d.Unit
		self:_place(rig)
	end

	function Stunts:_burnSpray(rec: any)
		rec.sprayed = true
		local n = rec.nozzle
		if not n then return end
		local att = Instance.new("Attachment")
		att.Name = "FF_SprayAtt"
		att.Position = Vector3.new(0, 0, -0.6)
		att.Parent = n
		local dir = rec.pileAt - n.Position
		att.WorldCFrame = CFrame.lookAt(att.WorldPosition, rec.pileAt)
		local _ = dir
		emitter(att, "FF_Foam", {
			Color = ColorSequence.new(Color3.fromRGB(250, 250, 250)),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1.6) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 0.8) }),
			Lifetime = NumberRange.new(0.6, 0.9),
			Rate = 120,
			Speed = NumberRange.new(14, 18),
			SpreadAngle = Vector2.new(6, 6),
			Acceleration = Vector3.new(0, -12, 0),
			EmissionDirection = Enum.NormalId.Front,
		})
	end

	function Stunts:_endBurn(name: string, putBack: boolean?)
		local rec = self.burns and self.burns[name]
		if not rec then return end
		self.burns[name] = nil
		local hum = rec.hum
		local plr = Players:FindFirstChild(name)
		if hum and hum.Parent then
			hum.WalkSpeed = rec.walk
			hum.JumpPower = rec.jump
			hum.JumpHeight = rec.jumpH
		end
		-- back inside, where you were, if it is still the same body
		if plr and (plr :: Player).Character == rec.char and rec.char and rec.char.Parent then
			local c = rec.char :: Model
			pcall(function() c:PivotTo(rec.saved + Vector3.new(0, 0.5, 0)) end)
		end
		rec.restored = true
		self.lastBurn = rec
		if rec.model and rec.model.Parent then rec.model:Destroy() end
	end

	-- every Heartbeat while trading
	function Stunts:_stepBurns(dt: number)
		if not self.burns then return end
		local now = os.clock()
		local B_ = B()
		for name, rec in pairs(self.burns) do
			local plr = Players:FindFirstChild(name)
			if not rec.model.Parent or not plr or (plr :: Player).Character ~= rec.char then
				self:_endBurn(name, false)
				continue
			end
			local t = now - rec.t0
			local outAt = num(B_.OUT_AT, 19)
			local f = rec.fire
			if t < outAt then
				-- burning: flicker, the notes blacken, a note curls up now and then
				f.light.Brightness = 2.6 + math.sin(now * 17) * 0.6 + math.sin(now * 5.3) * 0.5
				local burnt = math.clamp(t / outAt, 0, 1)
				for _, n in ipairs(rec.notes) do
					if n.Parent then n.Color = CASH:Lerp(CHAR, burnt * 0.85) end
				end
				for _, sk in ipairs(rec.skins or {}) do
					if sk.part.Parent then sk.part.Color = sk.colour:Lerp(CHAR, burnt * 0.85) end
				end
				if rec.stage == "burning" and now >= rec.nextFly then
					rec.nextFly = now + 0.7
					local p = brick(rec.model, "BRN_Note", Vector3.new(1.05, 0.03, 0.58), CASH,
						CFrame.new(rec.pileAt + Vector3.new(self.rng:NextNumber(-0.8, 0.8), 1.2, self.rng:NextNumber(-0.8, 0.8)))
							* CFrame.Angles(self.rng:NextNumber(0, 3), self.rng:NextNumber(0, 3), 0))
					local txt = prop(p)
					txt.TextSize = 12
					table.insert(rec.notes, p)
					table.insert(rec.flying, { part = p, born = now, spin = self.rng:NextNumber(-3, 3),
						drift = Vector3.new(self.rng:NextNumber(-1, 1), 0, self.rng:NextNumber(-1, 1)) })
				end
			end
			for i = #rec.flying, 1, -1 do
				local fl = rec.flying[i]
				local age = now - fl.born
				if age > 3 or not fl.part.Parent then
					if fl.part.Parent then fl.part:Destroy() end
					table.remove(rec.flying, i)
				else
					fl.part.CFrame = fl.part.CFrame * CFrame.Angles(fl.spin * dt, fl.spin * 0.6 * dt, 0) + (Vector3.new(0, 3, 0) + fl.drift) * dt
					fl.part.Transparency = math.clamp(age / 3, 0, 1)
					fl.part.Color = CASH:Lerp(CHAR, math.clamp(age / 1.5, 0, 1))
				end
			end
			-- the fire department
			if t >= num(B_.LADDER_AT, 10) and not rec.ladder then
				self:_burnLadder(rec)
				rec.stage = "ladder"
			end
			if rec.ladder then
				local rise = math.clamp((t - num(B_.LADDER_AT, 10)) / 3.2, 0, 1)
				local eased = 1 - (1 - rise) ^ 3
				local off = -rec.ladderDepth * (1 - eased)
				rec.ladder.model:PivotTo(rec.ladderTop * CFrame.new(0, off, 0))
				rec.ladderRise = eased
				if rec.rig and rec.rig.model.Parent then
					local p = rec.rig.pos
					rec.rig.pos = Vector3.new(p.X, rec.rig.baseY + off, p.Z)
					self:_place(rec.rig)
				end
				for i, l in ipairs(rec.ladder.lights) do
					l.Brightness = if (math.floor(now * 4) + i) % 2 == 0 then 6 else 0
				end
			end
			if t >= num(B_.SPRAY_AT, 14) and not rec.sprayed then
				-- OCT6 F2: he turns from you to the pile to spray it
				self:_burnFace(rec, rec.pileAt)
				self:_burnSpray(rec)
				rec.stage = "spraying"
			end
			if rec.sprayed and t < outAt then
				local k = 1 - math.clamp((t - num(B_.SPRAY_AT, 14)) / math.max(outAt - num(B_.SPRAY_AT, 14), 0.1), 0, 1)
				for _, fr in ipairs(f.fires) do fr.fire.Size = math.max(fr.size * k, 2) end
				f.flames.Rate = 60 * k
			end
			if t >= outAt and rec.stage ~= "out" then
				rec.stage = "out"
				-- OCT6 F2: the fire is out; he looks back in at you
				if rec.standAt then self:_burnFace(rec, rec.standAt) end
				for _, fr in ipairs(f.fires) do fr.fire.Enabled = false end
				f.flames.Enabled = false
				f.embers.Enabled = false
				f.light.Enabled = false
				f.smoke.Rate = 24
				f.smoke.Color = ColorSequence.new(Color3.fromRGB(150, 150, 150), Color3.fromRGB(200, 200, 200))
				local foam = rec.nozzle and rec.nozzle:FindFirstChild("FF_Foam", true)
				if foam then (foam :: ParticleEmitter).Enabled = false end
				if rec.show and rec.show.host.Parent then
					-- the lasers go off with the fire
					for _, d in ipairs(rec.show.host:GetChildren()) do
						if d:IsA("Beam") then d.Enabled = false end
					end
				end
			end
		end
	end

	function Stunts:_clearBurns()
		for name in pairs(self.burns or {}) do self:_endBurn(name, true) end
	end

	-- probes: strings, never tables (BindableFunction copies tables)
	function Stunts:burnReport(name: string?): string
		local plr = if name then Players:FindFirstChild(name) else Players:GetPlayers()[1]
		if not plr then return "no player" end
		local rec = self.burns and self.burns[plr.Name]
		if not rec then
			local last = self.lastBurn
			if last and last.owner == plr.Name then return "ended restored=" .. tostring(last.restored) end
			return "none"
		end
		local root, hum = rootOf(plr)
		local labelled = 0
		for _, n in ipairs(rec.notes) do
			if n.Parent and n:FindFirstChild("BRN_Prop") then labelled += 1 end
		end
		local live = 0
		for _, n in ipairs(rec.notes) do if n.Parent then live += 1 end end
		local fires = 0
		for _, fr in ipairs(rec.fire.fires) do if fr.fire.Enabled then fires += 1 end end
		return ("stage=%s notes=%d prop=%d fires=%d ladder=%s rise=%.2f rig=%s sprayed=%s walk=%s z=%.2f outside=%s inside=%s")
			:format(rec.stage, live, labelled, fires, tostring(rec.ladder ~= nil), rec.ladderRise or 0,
				tostring(rec.rig ~= nil), tostring(rec.sprayed), tostring(hum and hum.WalkSpeed),
				root and root.Position.Z or 0, tostring(root ~= nil and root.Position.Z < WALL_OUT),
				tostring(root ~= nil and root.Position.Z > INNER_GLASS))
	end

	-- ── the hooks (the originals always run) ───────────────────────────
	local basePerform = Stunts._perform
	function Stunts:_perform(plr: Player, id: string, line: any, checkLedger: boolean): (boolean, string?)
		if id ~= "THE_BURN" then return basePerform(self, plr, id, line, checkLedger) end
		if not self.trading then return false, "THE MARKET IS CLOSED" end
		if checkLedger and self.ledger[plr.Name] ~= nil then return false, "ALREADY DONE TODAY" end
		local ok, why = self:_theBurn(plr)
		if ok then
			self.ledger[plr.Name] = id
			print(("[Stunts] %s fired %s"):format(plr.Name, id))
			pcall(function() require(script.Parent.Analytics).stuntUsed(plr, id) end) -- S3
		end
		return ok == true, why
	end

	local baseClear = Stunts._clearAll
	function Stunts:_clearAll(...)
		pcall(self._clearBurns, self)
		return baseClear(self, ...)
	end

	local baseLeaving = Stunts._playerLeaving
	function Stunts:_playerLeaving(plr: Player, ...)
		if self.burns and self.burns[plr.Name] then pcall(self._endBurn, self, plr.Name, false) end
		return baseLeaving(self, plr, ...)
	end

	local baseStart = Stunts.start
	function Stunts:start(...)
		local first = not self.started
		local r = baseStart(self, ...)
		if first and not self._burnStep then
			self._burnStep = RunService.Heartbeat:Connect(function(dt)
				if not self.burns or next(self.burns) == nil then return end
				local ok, err = pcall(self._stepBurns, self, dt)
				if not ok then warn("[Stunts] the burn step: " .. tostring(err)) end
			end)
		end
		return r
	end
end
