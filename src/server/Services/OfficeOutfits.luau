--!nonstrict
--[[
	OfficeOutfits — OCT6 F6 (the owner's playtest, 2026-10-06): her catalog
	outfits, on the people who come up in the lift and on the player. An
	extension of SetPieces (installed by the bottom of SetPieces.luau, like
	OfficeComedy / OfficeDrills): the lift, the nav, the walkers, the bell.
	Ids: Config.OUTFITS (ConfigLate). Rigs: NpcFactory. docs/OUTFITS.md.

	  THE HAZMAT CREW   no banner. After GRR MONDAYS' printer has gone off
	                    (and the bear has gone back down), and after THE
	                    SNEEZE's desk flip (Bodies calls hazmatAfterSneeze,
	                    SNEEZE_CHANCE of the time): two people in hazmat
	                    suits (NPC_Hazmat yellow, NPC_Hazmat_2 red, faces
	                    on) come up in the lift, one mops round the printer /
	                    the desk, the other sweeps it with a meter, WORK
	                    seconds, and they go back down. Part of the scene that
	                    caused it, so it does not ask the EventDirector.
	  THE AMBIENT INTERN  "just there", no banner: an intern whose walk is an
	                    animation pack (the worm, the handstand walk, the
	                    frolic, the furry walk — NpcFactory's INT_Worm /
	                    INT_Handstand / INT_Frolic / INT_Furry) comes out of
	                    the lift, crosses the floor that way, pauses, and goes
	                    back down. At most once a trading day (CHANCE), at a
	                    random time, asked of the EventDirector as an AMBIENT
	                    kind that spends a SOFT slot (F1's pacing: it never
	                    takes a big event's slot and never lands on another
	                    scene). A pack whose walk did not resolve (NpcFactory
	                    sets AnimResolved = "none") is never picked.
	  THE CAPES         on the PLAYER, through Pranks.live so they stack with
	                    the pranks and come off at the bell (_f6Cape /
	                    _f6CapeOff). THE GLOW UP's gold cape is StuntsMemes'
	                    (same route, Pranks.live).

	Records the tests read: hazmatRec, ambientRec, ambientPlan.
	Dev: hazmatCrew(reason, at?), ambientIntern(pack?).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any
local PoseTag: any = (function()
	local m = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PoseTag", 5)
	local ok, mod = pcall(function() return require(m :: ModuleScript) end)
	return if ok and mod then mod else { mark = function() end }
end)()

local PHASE = Config.PHASE

return function(SetPieces: any, H: any)
	local part, flat, num = H.part, H.flat, H.num
	local FLOOR_CENTRE: Vector3 = H.FLOOR_CENTRE
	local O = Config.OUTFITS or {}
	local HZ = O.HAZMAT_BEAT or {}
	local A = O.AMBIENT or {}

	-- ═══════════════════════════════════════════════════════════════════
	-- helpers
	-- ═══════════════════════════════════════════════════════════════════
	local function prankLive(): any?
		local ok, P = pcall(function()
			local m = script.Parent:FindFirstChild("Pranks")
			return m and (require(m) :: any).live
		end)
		return if ok then P else nil
	end

	local function director(): any?
		local ok, d = pcall(function()
			local m = script.Parent:FindFirstChild("EventDirector")
			return if m then (require(m) :: any).get() else nil
		end)
		return if ok then d else nil
	end

	-- joints of a catalog rig (AnimationConstraint rest frames) or a Motor6D rig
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

	-- stop the walk/idle so a pose holds (_spawn's Running hook skips BSSeated)
	local function still(m: Model)
		local hum = m:FindFirstChildOfClass("Humanoid")
		local animator = hum and hum:FindFirstChildOfClass("Animator")
		if animator then
			for _, tr in ipairs(animator:GetPlayingAnimationTracks()) do tr:Stop(0.1) end
		end
		m:SetAttribute("BSSeated", true)
	end

	local function unstill(m: Model)
		m:SetAttribute("BSSeated", nil)
	end

	-- a prop welded to a hand (explicit Weld with C0: see NpcFactory's header)
	local function inHand(m: Model, hand: BasePart, props: any, offset: CFrame): Part
		local p = part(props)
		p.Anchored = false
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Massless = true
		p.CFrame = hand.CFrame * offset
		local w = Instance.new("Weld")
		w.Part0 = hand
		w.Part1 = p
		w.C0 = offset
		w.Parent = p
		p.Parent = m
		return p
	end

	-- ═══════════════════════════════════════════════════════════════════
	-- THE CAPES (on the player; stacked by Pranks, off at the bell)
	-- ═══════════════════════════════════════════════════════════════════
	-- Yields. True if it is on. Without a running Pranks it applies the
	-- costume itself and the bell (onPhase below) takes it off.
	function SetPieces:_f6Cape(plr: Player, kind: string, source: string): boolean
		local P = prankLive()
		if P then
			local ok, on = pcall(function() return P:wear(plr, kind, source) end)
			return ok and on == true
		end
		local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
		if not hum then return false end
		local okF, NpcFactory = pcall(function() return require(script.Parent:FindFirstChild("NpcFactory") :: any) end)
		if not okF or not NpcFactory then return false end
		local restore = NpcFactory.applyCostume(hum, kind)
		if not restore then return false end
		self.f6Restores = self.f6Restores or {}
		self.f6Restores[plr.Name .. "@" .. source] = restore
		return true
	end

	function SetPieces:_f6CapeOff(name: string, source: string): boolean
		local P = prankLive()
		if P then
			local ok, took = pcall(function() return P:take(name, source) end)
			return ok and took == true
		end
		local key = name .. "@" .. source
		local r = self.f6Restores and self.f6Restores[key]
		if not r then return false end
		self.f6Restores[key] = nil
		pcall(r)
		return true
	end

	-- ═══════════════════════════════════════════════════════════════════
	-- THE HAZMAT CREW
	-- ═══════════════════════════════════════════════════════════════════
	local YELLOW = Color3.fromRGB(240, 196, 30)
	local MOP_WOOD = Color3.fromRGB(150, 116, 74)
	local MOP_HEAD = Color3.fromRGB(226, 222, 206)
	local METER = Color3.fromRGB(40, 42, 48)

	-- the mop: a handle and a head, held low in both hands, head on the floor ahead
	local function giveMop(m: Model): boolean
		local hand = m:FindFirstChild("RightHand") :: BasePart?
		if not hand then return false end
		local tilt = CFrame.Angles(math.rad(55), 0, 0)   -- (0,-1,0) tips toward the hand's -Z, ahead
		local handle = inHand(m, hand, { Name = "HAZ_MopHandle", Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(4.2, 0.14, 0.14), Color = MOP_WOOD, Material = Enum.Material.Wood },
			tilt * CFrame.new(0, -1.2, 0) * CFrame.Angles(0, 0, math.pi / 2))
		inHand(m, hand, { Name = "HAZ_MopHead", Size = Vector3.new(1.1, 0.22, 0.5), Color = MOP_HEAD,
			Material = Enum.Material.Fabric }, tilt * CFrame.new(0, -3.25, 0) * CFrame.Angles(math.rad(-55), 0, 0))
		return handle ~= nil
	end

	-- the meter: a small box with a green light, held out in front
	local function giveMeter(m: Model): boolean
		local hand = m:FindFirstChild("RightHand") :: BasePart?
		if not hand then return false end
		local box = inHand(m, hand, { Name = "HAZ_Meter", Size = Vector3.new(0.42, 0.28, 0.62), Color = YELLOW },
			CFrame.new(0, -0.2, -0.3))
		inHand(m, hand, { Name = "HAZ_MeterProbe", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.7, 0.1, 0.1),
			Color = METER }, CFrame.new(0, -0.2, -0.9) * CFrame.Angles(0, math.pi / 2, 0))
		local lamp = inHand(m, hand, { Name = "HAZ_MeterLamp", Size = Vector3.new(0.1, 0.06, 0.1),
			Color = Color3.fromRGB(80, 255, 120), Material = Enum.Material.Neon }, CFrame.new(0.1, -0.04, -0.4))
		return box ~= nil and lamp ~= nil
	end

	--[[
		hazmatCrew(reason, at?) -> boolean. `at` is what they clean (default:
		the printer, else the middle of the floor). Refused while a crew is
		out. Everything they bring is in their models; the bell despawns them
		with every other visitor.
	]]
	function SetPieces:hazmatCrew(reason: string?, at: Vector3?): boolean
		if HZ.ENABLED == false then return false end
		local cur = self.hazmatRec
		if cur and not cur.done and cur.token == self.dressToken then return false end
		local where = at
		if not where and self._printer then
			local printer = self:_printer()
			if printer then where = printer:GetBoundingBox().Position end
		end
		where = flat(where or FLOOR_CENTRE)
		local token = self.dressToken
		local rec = { reason = reason or "dev", token = token, at = where, models = {}, arrived = 0,
			mopped = false, metered = false, worked = 0, left = 0, done = false, mops = 0 }
		self.hazmatRec = rec
		task.spawn(function()
			local alive = function() return self.dressToken == token and self.hazmatRec == rec end
			local speed = num(HZ.WALK_SPEED, 9)
			local crew = { { name = "NPC_Hazmat", radii = { 2.4, 3.2, 4.2 }, job = "mop" },
				{ name = "NPC_Hazmat_2", radii = { 4.2, 5.2, 6.5 }, job = "meter" } }
			local finished = 0
			for i, c in ipairs(crew) do
				task.spawn(function()
					if i == 2 then task.wait(0.7) end
					local m = if alive() then self:_visitor(c.name, alive, speed) else nil
					if not m then finished += 1 return end
					m:SetAttribute("HazmatJob", c.job)
					table.insert(rec.models, m)
					local aliveM = function() return alive() and m.Parent ~= nil end
					local nav = self:_nav(1.6)
					local here = flat(m:GetPivot().Position)
					local path = self:_standOff(nav, here, where, c.radii, 8)
						or self:_plan(nav, here, where)
						or { here, where }
					if not self:_walkPath(m, path, aliveM) then finished += 1 return end
					rec.arrived += 1
					self:_face(m, where, 0.35)
					if not aliveM() then finished += 1 return end
					still(m)
					local j = joints(m)
					local base = m:GetPivot()
					local work = num(HZ.WORK, 9)
					if c.job == "mop" then
						rec.mopped = giveMop(m)
						setJoint(j, "RightShoulder", CFrame.Angles(math.rad(35), 0, 0))
						setJoint(j, "LeftShoulder", CFrame.Angles(math.rad(45), 0, math.rad(-20)))
						setJoint(j, "Waist", CFrame.Angles(math.rad(-12), 0, 0))
					else
						rec.metered = giveMeter(m)
						setJoint(j, "RightShoulder", CFrame.Angles(math.rad(70), 0, 0))
					end
					local t0 = os.clock()
					while aliveM() and os.clock() - t0 < work do
						local t = os.clock() - t0
						if c.job == "mop" then
							-- side to side, a step back now and then
							m:PivotTo(base * CFrame.Angles(0, math.sin(t * 3.2) * 0.38, 0)
								* CFrame.new(0, 0, math.floor(t / 3) * 0.5))
							rec.mops += 1
						else
							-- slow sweep with the meter, bent at the waist toward it
							m:PivotTo(base * CFrame.Angles(0, math.sin(t * 0.9) * 0.6, 0))
							setJoint(j, "Waist", CFrame.Angles(math.rad(-10 - 8 * math.sin(t * 1.3)), 0, 0))
						end
						task.wait(0.05)
					end
					rec.worked += 1
					rest(j)
					for _, n in ipairs({ "HAZ_MopHandle", "HAZ_MopHead", "HAZ_Meter", "HAZ_MeterProbe", "HAZ_MeterLamp" }) do
						local p = m:FindFirstChild(n)
						if p then p:Destroy() end
					end
					unstill(m)
					if not aliveM() then finished += 1 return end
					if self:_visitorLeave(m, aliveM) then rec.left += 1 end
					finished += 1
				end)
			end
			local deadline = os.clock() + 90
			while finished < #crew and os.clock() < deadline and alive() do task.wait(0.25) end
			rec.done = true
		end)
		return true
	end

	-- THE SNEEZE (Bodies): sometimes the crew comes for the desk too
	function SetPieces:hazmatAfterSneeze(at: Vector3?): boolean
		if HZ.ENABLED == false or HZ.AFTER_SNEEZE == false then return false end
		if (self.rng and self.rng:NextNumber() or math.random()) >= num(HZ.SNEEZE_CHANCE, 0.5) then return false end
		local token = self.dressToken
		task.delay(num(HZ.DELAY, 3), function()
			if self.dressToken ~= token or not self.trading then return end
			self:hazmatCrew("SNEEZE", at)
		end)
		return true
	end

	-- GRR MONDAYS: after the printer has gone off and the bear is gone
	local baseGrr = SetPieces.grrMondays
	if baseGrr then
		function SetPieces:grrMondays(target: Player?): Player?
			local plr = baseGrr(self, target)
			if plr and HZ.ENABLED ~= false and HZ.AFTER_GRR ~= false then
				local rec = self.grrRec
				local token = self.dressToken
				task.spawn(function()
					local deadline = os.clock() + 150
					while rec and self.grrRec == rec and not rec.done and self.dressToken == token
						and os.clock() < deadline do
						task.wait(0.5)
					end
					if not (rec and rec.done and rec.burst and self.dressToken == token) then return end
					task.wait(num(HZ.DELAY, 3))
					if self.dressToken ~= token then return end
					rec.hazmat = self:hazmatCrew("GRR")
				end)
			end
			return plr
		end
	end

	-- ═══════════════════════════════════════════════════════════════════
	-- THE AMBIENT INTERN
	-- ═══════════════════════════════════════════════════════════════════
	-- The packs whose rig is built and whose walk resolved.
	function SetPieces:ambientPacks(): { string }
		local out = {}
		for _, pack in ipairs(A.PACKS or {}) do
			local name = (A.RIGS or {})[pack]
			local tpl = name and self.folder and self.folder:FindFirstChild(name)
			if tpl and tpl:GetAttribute("WalkAnim") then table.insert(out, pack) end
		end
		return out
	end

	-- ambientIntern(pack?) -> (boolean, why?)
	function SetPieces:ambientIntern(pack: string?): (boolean, string?)
		if A.ENABLED == false then return false, "AMBIENT.ENABLED is false" end
		local cur = self.ambientRec
		if cur and not cur.done and cur.token == self.dressToken then return false, "one is already out" end
		local ready = self:ambientPacks()
		if pack and not table.find(ready, pack) then
			return false, pack .. ": rig not built or its walk did not resolve (NpcFactory AnimResolved)"
		end
		if #ready == 0 then return false, "no pack resolved" end
		pack = pack or ready[(self.rng and self.rng:NextInteger(1, #ready)) or math.random(1, #ready)]
		local rigName = A.RIGS[pack]
		local token = self.dressToken
		local rec = { pack = pack, rig = rigName, token = token, model = nil, crossed = false, distance = 0,
			left = false, done = false }
		self.ambientRec = rec
		task.spawn(function()
			local alive = function() return self.dressToken == token and self.ambientRec == rec end
			local m = self:_visitor(rigName, alive, num((A.SPEED or {})[pack], 7))
			if not m then rec.done = true return end
			rec.model = m
			m:SetAttribute("AmbientPack", pack)
			local aliveM = function() return alive() and m.Parent ~= nil end
			local from = flat(m:GetPivot().Position)
			local toward = flat(FLOOR_CENTRE) - from
			local dir = if toward.Magnitude > 0.1 then toward.Unit else Vector3.new(0, 0, -1)
			local nav = self:_nav(1.6)
			local path = nil
			for _, f in ipairs({ 1, 0.8, 0.6, 0.4 }) do
				path = self:_plan(nav, from, from + dir * num(A.ACROSS, 34) * f)
				if path then break end
			end
			path = path or self:_plan(nav, from, flat(FLOOR_CENTRE)) or { from, flat(FLOOR_CENTRE) }
			if not self:_walkPath(m, path, aliveM) then rec.done = true return end
			rec.crossed = true
			rec.distance = (flat(m:GetPivot().Position) - from).Magnitude
			task.wait(num(A.PAUSE, 2.5))
			if not aliveM() then rec.done = true return end
			rec.left = self:_visitorLeave(m, aliveM)
			rec.done = true
		end)
		return true, pack
	end

	-- the day's roll: once, at a random time, through the director
	local baseOnPhase = SetPieces.onPhase
	function SetPieces:onPhase(phase: string, payload: any)
		local was = self.trading
		baseOnPhase(self, phase, payload)
		if self.trading ~= was then self.f6DayToken = (self.f6DayToken or 0) + 1 end
		-- the fallback capes (no Pranks running) come off at the bell
		if was and not self.trading and self.f6Restores then
			local restores = self.f6Restores
			self.f6Restores = nil
			task.spawn(function()
				for _, r in pairs(restores) do pcall(r) end
			end)
		end
		if self.trading and not was and A.ENABLED ~= false then
			local dayToken = self.f6DayToken
			local quiet = self._officeQuiet and self:_officeQuiet()
			local roll = if self.rng then self.rng:NextNumber() else math.random()
			local plan = { rolled = roll, fires = false }
			self.ambientPlan = plan
			if quiet or roll >= num(A.CHANCE, 0.4) then return end
			local dayLen = (Config.PHASE_DURATION or {}).TRADING or 300
			local hi = math.max(num(A.AT_MIN, 50), math.min(num(A.AT_MAX, 220), dayLen - 40))
			local at = if self.rng then self.rng:NextNumber(num(A.AT_MIN, 50), hi) else num(A.AT_MIN, 50)
			plan.fires = true
			plan.at = at
			task.delay(at, function()
				if self.f6DayToken ~= dayToken or not self.trading then return end
				if self._officeQuiet and self:_officeQuiet() then return end
				local function fire()
					local ok, why = self:ambientIntern()
					plan.result = if ok then ("fired " .. tostring(why)) else ("refused: " .. tostring(why))
				end
				local d = director()
				if not d then fire() return end
				d:defer("AMBIENT_INTERN", 0, { ambient = true, maxDefer = 45 }, function()
					return self.f6DayToken == dayToken and self.trading
				end, fire)
			end)
		end
	end

	-- PHASE is read so a renamed phase table fails loudly at install
	assert(PHASE ~= nil, "Config.PHASE missing")
	SetPieces.F6_OUTFITS = true
	local _ = Players
end
