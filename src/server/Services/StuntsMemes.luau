--!nonstrict
--[[
	StuntsMemes — EVENTS BATCH (2026-10-02). Two more LARP stunts, from this
	month's memes (docs/MEMES_2026_09.md). An extension of Stunts' own class
	(installed by the bottom of Stunts.luau, which hands over the helpers it
	keeps local), so the gate, the ledger, the folder, the bell and the
	light show are all Stunts' own.

	  THE_EDIT  The polyester edit: a character posed still in front while
	            clips flash behind them. You stand still (WalkSpeed 0 for
	            SECONDS, put back after, at the bell, on leaving); behind you a
	            curved wall of PANELS screens cuts every FLASH seconds between
	            your name, the tickers, made-up leverage and your real day; a
	            neon laser show; a neon wash on every screen. "It is 100%
	            polyester."
	  GLOW_UP   Morty in designer clothes, the anxious kid suddenly the coolest
	            person in the room: shades on your face, a gold aura and light
	            on you, a gold laser show that follows you, a gold wash, and an
	            intern walking backwards in front of you holding a desk fan at
	            your face, for SECONDS. "The aura is rented."

	Both are once a day, during TRADING, through Stunts:_perform, and gone at
	the bell like the rest. Records the tests read: self.edits[name],
	self.glows[name].
]]

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

-- Batch 14 (2026-10-05): THE EDIT's screens as Blender meshes (shared/
-- PropMesh); guarded — the Parts frames stay as the fallback
local PropMesh: any = (function()
	local ok, mod = pcall(function()
		return require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("PropMesh", 5) :: ModuleScript)
	end)
	return if ok then mod else nil
end)()

return function(Stunts: any, H: any)
	local brick, faceText, weldAt = H.brick, H.faceText, H.weldAt
	local armJoints, poseArms = H.armJoints, H.poseArms
	local num, flat = H.num, H.flat
	local Names, Format, Config = H.Names, H.Format, H.Config
	local FLEX = H.FLEX or {}

	local NAVY = Color3.fromRGB(16, 28, 50)
	local GOLD = Color3.fromRGB(245, 179, 1)
	local WHITE = Color3.fromRGB(245, 245, 242)
	local UP = Color3.fromRGB(46, 204, 64)
	local DOWN = Color3.fromRGB(231, 76, 60)

	local function rootOf(plr: Player): (BasePart?, Humanoid?)
		local c = plr.Character
		local hum = c and c:FindFirstChildOfClass("Humanoid")
		local root = c and c:FindFirstChild("HumanoidRootPart")
		if not hum or hum.Health <= 0 or not root then return nil, nil end
		return root :: BasePart, hum
	end

	local function realDay(self, name: string): number
		if not self.dayResultsProvider then return 0 end
		local ok, res = pcall(self.dayResultsProvider)
		if ok and typeof(res) == "table" then return math.floor(tonumber(res[name]) or 0) end
		return 0
	end

	-- ═════════════════════════════════════════════════════════════════
	-- THE EDIT
	-- ═════════════════════════════════════════════════════════════════
	-- One clip: a big word in a colour on a colour.
	local function clips(display: string, real: number): { any }
		local out = {
			{ display, GOLD, NAVY },
			{ "@" .. display, WHITE, NAVY },
			{ "NO LOSSES", WHITE, Color3.fromRGB(20, 20, 24) },
			{ "x100", NAVY, GOLD },
			{ "x50", WHITE, Color3.fromRGB(120, 40, 200) },
			{ "DAY " .. (if real >= 0 then "+" else "-") .. Format.money(math.abs(real)), if real >= 0 then UP else DOWN, NAVY },
		}
		for _, a in ipairs(Config.ASSETS) do
			table.insert(out, { "▲ " .. a.id, UP, NAVY })
		end
		return out
	end

	local function paint(panel: any, clip: any)
		panel.text.Text = clip[1]
		panel.text.TextColor3 = clip[2]
		panel.bg.BackgroundColor3 = clip[3]
	end

	function Stunts:_theEdit(plr: Player): (boolean, string?)
		self.edits = self.edits or {}
		if self.edits[plr.Name] then return false, "THE EDIT IS ALREADY RUNNING" end
		local root, hum = rootOf(plr)
		if not root or not hum then return false, "YOU ARE NOT ON THE FLOOR" end
		local E = FLEX.THE_EDIT or {}
		local secs = num(E.SECONDS, 15)
		local n = math.floor(num(E.PANELS, 7))
		local token = self.dayToken
		local display = Names.upperForUser(plr.Name)
		local look = flat(root.CFrame.LookVector)
		if look.Magnitude < 0.1 then look = Vector3.new(0, 0, -1) end
		look = look.Unit
		local y = self:_floorY()
		local at = Vector3.new(root.Position.X, y, root.Position.Z)
		-- the wall stands behind you in an arc, 4.5 studs back, facing you
		local model = Instance.new("Model")
		model.Name = "STN_Edit_" .. plr.Name
		model:SetAttribute("BSOwner", plr.Name)
		local centre = CFrame.lookAt(at, at + look)   -- -Z = your front
		local panels = {}
		for i = 1, n do
			local a = ((i - 1) / math.max(n - 1, 1) - 0.5) * math.rad(120)
			local row = if i % 2 == 0 then 1 else 0
			local cf = centre * CFrame.Angles(0, a, 0) * CFrame.new(0, 3.4 + row * 1.9, 4.6)
			local face = CFrame.lookAt(cf.Position, Vector3.new(at.X, cf.Position.Y, at.Z))
			local frame = brick(model, "EDT_Frame", Vector3.new(2.9, 1.8, 0.12), GOLD, face * CFrame.new(0, 0, 0.05))
			frame.Material = Enum.Material.Neon
			local screen = brick(model, "EDT_Panel", Vector3.new(2.7, 1.6, 0.1), NAVY, face)
			-- Batch 14: black bezel, gold glow rim, back housing round the panel
			if PropMesh then
				local okM, m = pcall(PropMesh.attach, "EDT_Screen", frame, { ref = "EDT_BezelRing", at = CFrame.new(0, 0, -0.05) })
				if okM and m then
					frame.Transparency = 1
					local glow = PropMesh.part(m, "EDT_Glow")
					if glow then glow.Material = Enum.Material.Neon glow.Color = GOLD end
				end
			end
			local t = faceText(screen, Enum.NormalId.Front, "", 24, WHITE, NAVY)
			local bg = t
			table.insert(panels, { part = screen, text = t, bg = bg })
		end
		model.Parent = self:_folder()
		local list = clips(display, realDay(self, plr.Name))
		for _, p in ipairs(panels) do paint(p, list[self.rng:NextInteger(1, #list)]) end
		local rec = { owner = plr.Name, model = model, panels = panels, cuts = 0, token = token,
			hum = hum, walk = hum.WalkSpeed, jump = hum.JumpPower, jumpH = hum.JumpHeight, until_ = os.clock() + secs,
			nextCut = os.clock() + num(E.FLASH, 0.22), list = list }
		self.edits[plr.Name] = rec
		-- you stand very still
		hum.WalkSpeed = 0
		hum.JumpPower = 0
		hum.JumpHeight = 0
		rec.show = self:_lightShow(model, "neon", centre * CFrame.new(0, 7.2, 4.2) * CFrame.Angles(0, math.pi, 0),
			{ beams = 8, sweep = math.rad(60), range = 26, tilt = math.rad(-22), spots = 3, target = at,
				spotHeight = 9, speed = 1.6 })
		self.event:FireAllClients({ kind = "party", on = true, seconds = secs, tint = "neon" })
		self:_floorBanner("THE_EDIT", "THE EDIT",
			("%s HAS COMMISSIONED AN EDIT"):format(display),
			"It is 100% polyester.", plr.Name)
		self:_log("THE_EDIT", plr.Name, { panels = #panels })
		task.delay(secs, function()
			if self.dayToken ~= token or self.edits[plr.Name] ~= rec then return end
			self:_endEdit(plr.Name)
		end)
		return true
	end

	function Stunts:_endEdit(name: string)
		local rec = self.edits and self.edits[name]
		if not rec then return end
		self.edits[name] = nil
		local hum = rec.hum
		if hum and hum.Parent then
			hum.WalkSpeed = rec.walk
			hum.JumpPower = rec.jump
			hum.JumpHeight = rec.jumpH
		end
		if rec.model and rec.model.Parent then rec.model:Destroy() end
		local anyParty = self.party ~= nil
		for _ in pairs(self.edits) do anyParty = true end
		for _ in pairs(self.glows or {}) do anyParty = true end
		if not anyParty then self.event:FireAllClients({ kind = "party", on = false }) end
	end

	-- ═════════════════════════════════════════════════════════════════
	-- THE GLOW UP
	-- ═════════════════════════════════════════════════════════════════
	-- Shades from parts, fitted to the head that is there (Shared/HeadFit:
	-- measured from the face attachment and rays round the head, so a big
	-- furry cat's head gets shades that fit it — W4, 2026-10-03 playtest:
	-- "grey slabs in a gold frame"). OCT6 F3a (image 10, "too circular"):
	-- angular wayfarers now, dark trapezoid lenses in a thick black frame,
	-- gold studs and brow lines, thick arms round the side of the head.
	-- Welded (Weld + C0).
	local HeadFit = nil
	do
		local ok, mod = pcall(function()
			return require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("HeadFit", 5))
		end)
		if ok then HeadFit = mod else warn("[StuntsMemes] HeadFit: " .. tostring(mod)) end
	end

	local function shades(model: Model, head: BasePart): BasePart
		if HeadFit then
			local ok, res = pcall(HeadFit.shades, head, model, "GLW_Lens", "GLW_Frame")
			if ok and res and res.lenses[1] then
				model:SetAttribute("GLW_Fit", game:GetService("HttpService"):JSONEncode(res.frame))
				return res.lenses[1]
			end
			warn("[StuntsMemes] shades did not fit: " .. tostring(res))
		end
		-- the fallback: off the head's Size, as before
		local hs = head.Size
		local w = math.clamp(hs.X * 0.95, 0.9, 2.4)
		local front = head.CFrame * CFrame.new(0, hs.Y * 0.08, -hs.Z / 2 - 0.04)
		local lw = w * 0.36
		local first = nil
		for _, x in ipairs({ -w * 0.22, w * 0.22 }) do
			local l = brick(model, "GLW_Lens", Vector3.new(lw, lw * 0.7, 0.05), Color3.fromRGB(14, 15, 20), front * CFrame.new(x, 0, 0))
			l.Reflectance = 0.12
			weldAt(head, l)
			first = first or l
		end
		weldAt(head, brick(model, "GLW_Frame", Vector3.new(w * 0.1, 0.04, 0.04), GOLD, front * CFrame.new(0, lw * 0.15, 0)))
		return first :: BasePart
	end

	function Stunts:_glowUp(plr: Player): (boolean, string?)
		self.glows = self.glows or {}
		if self.glows[plr.Name] then return false, "YOU ARE ALREADY GLOWING" end
		local root = rootOf(plr)
		local char = plr.Character
		local head = char and char:FindFirstChild("Head") :: BasePart?
		if not root or not head then return false, "YOU ARE NOT ON THE FLOOR" end
		local G = FLEX.GLOW_UP or {}
		local secs = num(G.SECONDS, 45)
		local token = self.dayToken
		local display = Names.upperForUser(plr.Name)
		local model = Instance.new("Model")
		model.Name = "STN_GlowUp_" .. plr.Name
		model:SetAttribute("BSOwner", plr.Name)
		model.Parent = self:_folder()
		local lens = shades(model, head)
		-- the aura: gold sparkle and a warm light on you
		local core = brick(model, "GLW_Aura", Vector3.new(0.4, 0.4, 0.4), GOLD, root.CFrame)
		core.Transparency = 1
		weldAt(root, core)
		local att = Instance.new("Attachment")
		att.Parent = core
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "GLW_Sparkle"
		pe.Color = ColorSequence.new(Color3.fromRGB(255, 214, 90), Color3.fromRGB(255, 250, 230))
		pe.LightEmission = 1
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.18), NumberSequenceKeypoint.new(1, 0) })
		pe.Transparency = NumberSequence.new(0.1, 1)
		pe.Lifetime = NumberRange.new(0.8, 1.4)
		pe.Rate = 26
		pe.Speed = NumberRange.new(0.6, 1.6)
		pe.SpreadAngle = Vector2.new(180, 180)
		pe.Shape = Enum.ParticleEmitterShape.Cylinder
		pe.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		pe.Parent = att
		local light = Instance.new("PointLight")
		light.Name = "GLW_Light"
		light.Color = Color3.fromRGB(255, 210, 120)
		light.Range = 10
		light.Brightness = 2.2
		light.Parent = core
		-- the lasers, above and behind you, following you about
		local show = self:_lightShow(model, "gold", root.CFrame * CFrame.new(0, 7, 3),
			{ beams = 6, sweep = math.rad(50), range = 22, tilt = math.rad(-30), speed = 1.1 })
		show.host.Anchored = true
		-- the wind machine: an intern with a desk fan, walking backwards
		local look = flat(root.CFrame.LookVector)
		if look.Magnitude < 0.1 then look = Vector3.new(0, 0, -1) end
		local ahead = num(G.FAN_AHEAD, 3.4)
		local p0 = flat(root.Position) + look.Unit * ahead
		local y = self:_floorY()
		local rig = self:_rig("INT_Intern", "STN_FanIntern_" .. plr.Name, Vector3.new(p0.X, y, p0.Z), root.Position)
		local fan = nil
		if rig then
			rig.model:SetAttribute("BSOwner", plr.Name)
			rig.arms = armJoints(rig.model)
			poseArms(rig.arms, math.rad(80), math.rad(10))
			fan = self:_libProp("FAN_DeskFan", 0.6)
			if fan then
				fan.Name = "GLW_Fan"
				-- held out at chest height, facing the player (the rig's front)
				local torso = rig.model:FindFirstChild("UpperTorso") or rig.model:FindFirstChild("Torso")
				local host = (torso or rig.root) :: BasePart
				local _, fsize = fan:GetBoundingBox()
				fan:PivotTo(host.CFrame * CFrame.new(0, -fsize.Y * 0.2, -0.9 - fsize.Z / 2))
				fan.Parent = model
				for _, d in ipairs(fan:GetDescendants()) do
					if d:IsA("BasePart") then weldAt(host, d) end
				end
			end
		end
		local rec = { owner = plr.Name, model = model, rig = rig, fan = fan, show = show, lens = lens,
			token = token, char = char, until_ = os.clock() + secs, fanDist = {} }
		self.glows[plr.Name] = rec
		-- OCT6 F6: the owner's gold cape (Config.OUTFITS.CAPES.GOLD) for the
		-- stunt, through Pranks.live so it stacks with the pranks; _endGlow
		-- takes it off (and the bell's clearAll, whatever happens)
		task.spawn(function()
			local okP, P = pcall(function() return (require(script.Parent:FindFirstChild("Pranks") :: any) :: any).live end)
			if okP and P and G.CAPE ~= false then
				rec.cape = P:wear(plr, "GOLD_CAPE", "GLOW_UP")
			end
		end)
		self.event:FireAllClients({ kind = "party", on = true, seconds = secs, tint = "gold" })
		self:_floorBanner("GLOW_UP", "THE GLOW UP",
			("%s HAS HAD A GLOW UP"):format(display),
			"The aura is rented. It goes back at five.", plr.Name)
		self:_log("GLOW_UP", plr.Name, { fan = fan ~= nil })
		task.delay(secs, function()
			if self.dayToken ~= token or self.glows[plr.Name] ~= rec then return end
			self:_endGlow(plr.Name)
		end)
		return true
	end

	function Stunts:_endGlow(name: string)
		local rec = self.glows and self.glows[name]
		if not rec then return end
		self.glows[name] = nil
		-- OCT6 F6: the gold cape comes off with the glow
		task.spawn(function()
			local okP, P = pcall(function() return (require(script.Parent:FindFirstChild("Pranks") :: any) :: any).live end)
			if okP and P then P:take(name, "GLOW_UP") end
		end)
		if rec.model and rec.model.Parent then rec.model:Destroy() end
		if rec.rig and rec.rig.model.Parent then rec.rig.model:Destroy() end
		local anyParty = self.party ~= nil
		for _ in pairs(self.edits or {}) do anyParty = true end
		for _ in pairs(self.glows) do anyParty = true end
		if not anyParty then self.event:FireAllClients({ kind = "party", on = false }) end
	end

	-- Every Heartbeat while trading: the edit's cuts, and the glow up's
	-- fan intern and lasers following their owner.
	function Stunts:_stepMemes(dt: number)
		local now = os.clock()
		for name, rec in pairs(self.edits or {}) do
			if not rec.model.Parent then
				self:_endEdit(name)
			elseif now >= rec.nextCut then
				rec.nextCut = now + num((FLEX.THE_EDIT or {}).FLASH, 0.22)
				local k = self.rng:NextInteger(1, #rec.panels)
				paint(rec.panels[k], rec.list[self.rng:NextInteger(1, #rec.list)])
				rec.cuts += 1
			end
		end
		for name, rec in pairs(self.glows or {}) do
			local plr = Players:FindFirstChild(name)
			local root = plr and rootOf(plr :: Player)
			if not root or not plr or (plr :: Player).Character ~= rec.char then
				-- left, died or respawned: the glow goes with the old body
				self:_endGlow(name)
			else
				local look = flat(root.CFrame.LookVector)
				if look.Magnitude < 0.1 then look = Vector3.new(0, 0, -1) end
				look = look.Unit
				if rec.show and rec.show.host.Parent then
					rec.show.host.CFrame = CFrame.lookAt(root.Position + Vector3.new(0, 7, 0) - look * 3,
						root.Position + look * 6)
				end
				local rig = rec.rig
				if rig and rig.model.Parent then
					local want = flat(root.Position) + look * num((FLEX.GLOW_UP or {}).FAN_AHEAD, 3.4)
					local here = rig.pos
					local d = flat(want - here)
					local step = math.min(d.Magnitude, 18 * dt)
					local moved = if d.Magnitude > 0.01 then d.Unit * step else Vector3.zero
					rig.pos = Vector3.new(here.X + moved.X, self:_floorY(), here.Z + moved.Z)
					-- always facing you, so a walk forward is him walking backwards
					local face = flat(root.Position - rig.pos)
					if face.Magnitude > 0.1 then rig.look = face.Unit end
					self:_gait(rig, step / math.max(dt, 1e-3))
					self:_place(rig)
					rec.lastDist = flat(root.Position - rig.pos).Magnitude
				end
			end
		end
	end

	-- the bell, the end of the run
	function Stunts:_clearMemes()
		for name in pairs(self.edits or {}) do self:_endEdit(name) end
		for name in pairs(self.glows or {}) do self:_endGlow(name) end
	end

	function Stunts:_memesLeaving(plr: Player)
		if self.edits and self.edits[plr.Name] then self:_endEdit(plr.Name) end
		if self.glows and self.glows[plr.Name] then self:_endGlow(plr.Name) end
	end

	-- probes: strings, never tables (BindableFunction copies tables)
	function Stunts:memesReport(name: string?): string
		local plr = if name then Players:FindFirstChild(name) else Players:GetPlayers()[1]
		if not plr then return "no player" end
		local out = {}
		local e = self.edits and self.edits[plr.Name]
		if e then
			local _, hum = rootOf(plr)
			table.insert(out, ("edit: panels=%d cuts=%d walk=%s"):format(#e.panels, e.cuts, tostring(hum and hum.WalkSpeed)))
		end
		local g = self.glows and self.glows[plr.Name]
		if g then
			table.insert(out, ("glow: fan=%s dist=%s"):format(tostring(g.fan ~= nil), tostring(g.lastDist)))
		end
		return if #out == 0 then "none" else table.concat(out, " | ")
	end

	local _ = ServerStorage
end
