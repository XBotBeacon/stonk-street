--!nonstrict
--[[
	Stations — OCT3 LANE L3b (2026-10-04), OPEN_ITEMS D13. The humidor and
	the ice bucket on the boss's desk become "take one" stations.

	The 2026-09-27 note that left them as set dressing said why: the cigar
	and the bottle are SOLD (Config.COSMETICS CIGAR 5,000, CHAMPAGNE 9,000),
	and once ownership is enforced a free "take one" would give the shop's
	tools away. So a station LENDS: one cigar / one bottle per player per day
	(Config.STATIONS.PER_DAY), tagged BSBorrowed, which works exactly like
	the bought one (the puff, the spray: `_owns` says yes while you hold the
	borrowed tool) and goes back at the bell. OCT6 STATIONS (2026-10-07):
	an owner may take today's one too; it stacks on their own and only the
	lent one goes back (hand, backpack, stack, bag), at the bell or the
	run's end.

	An extension of Interactables (installed by its last lines, guarded):
	  * `_resolveWorld` also finds CGR_CigarBox and CHM_IceBucket (placed in
	    BrokeStreet_Map.Furnishings, by name or through the resolver's
	    libraries) and hangs a server ProximityPrompt on each — the same
	    pattern as the pitchman's pen: built here, Triggered arrives with
	    the player. Key F: the cash counter's E prompt sits between the
	    two, and prompts are OnePerButton.
	  * `_owns` is true for a cosmetic you are holding a borrowed copy of
	  * `onPhase`: leaving TRADING takes every borrowed tool back

	API: interact:takeFromStation(plr, "CIGAR" | "CHAMPAGNE") -> (ok, what)
	     interact.stations (the records), interact.stationLog (what happened)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any
local SafeProps: any = (function()
	local ok, mod = pcall(function()
		return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SafeProps", 5) :: ModuleScript)
	end)
	return if ok then mod else nil
end)()

--[[
	THE RESKIN (2026-10-11): the boss's humidor / ice bucket and any of the
	owner's DRK_ bottles standing on the map are her uploads, and their part
	names are not known from here. SafeProps.reskinLoose recolours by name
	(cigar -> chocolate, band -> gold foil, bottle / wine -> cider) and this
	prints what it did, so a "0 parts" line is the cue for a Studio look.
]]
local function reskin(m: Instance, why: string)
	if not SafeProps then return end
	local ok, n, seen = pcall(SafeProps.reskinLoose, m)
	if not ok then
		warn("[SafeProps] " .. m.Name .. ": " .. tostring(n))
	elseif n == 0 then
		warn(("[SafeProps] %s (%s): nothing matched by name; needs a Studio look. Parts: %s")
			:format(m.Name, why, table.concat(seen or {}, ", ")))
	else
		print(("[SafeProps] %s (%s): %d parts reskinned"):format(m.Name, why, n))
	end
end

-- THE RESKIN (2026-10-11, docs/RESKIN_2026-10-11.md): the cigar is a
-- gold-foil chocolate cigar and the bottle is sparkling cider. The prompt's
-- second line says so, deadpan, in the space the object's name used to
-- take (PromptStyle scales the text, so it stays short).
local DEFS = {
	{ id = "CIGAR", model = "CGR_CigarBox", action = "TAKE A CIGAR", object = "IT IS CHOCOLATE" },
	{ id = "CHAMPAGNE", model = "CHM_IceBucket", action = "TAKE A BOTTLE", object = "IT IS CIDER" },
}

local function num(v: any, d: number): number
	local n = tonumber(v)
	return if n then n else d
end

local function biggest(m: Instance): BasePart?
	if m:IsA("BasePart") then return m end
	local best, vol = nil, -1
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			local v = d.Size.X * d.Size.Y * d.Size.Z
			if v > vol then best, vol = d, v end
		end
	end
	return best
end

return function(Interactables: any)
	local ST = Config.STATIONS or {}

	function Interactables:_setupStations()
		self.stations = {}
		self.borrowed = self.borrowed or {}
		self.stationTaken = self.stationTaken or {}
		self.stationLog = self.stationLog or {}
		if ST.ON == false then return end
		local map = Workspace:FindFirstChild("BrokeStreet_Map")
		-- THE RESKIN: any DRK_ bottle placed as set dressing pours cider too
		if map and SafeProps then
			for _, d in ipairs(map:GetDescendants()) do
				if d:IsA("Model") and string.sub(d.Name, 1, 4) == "DRK_" then
					pcall(SafeProps.cider, d)
				end
			end
		end
		for _, def in ipairs(DEFS) do
			local m = map and map:FindFirstChild(def.model, true)
			if not m then
				warn("[Stations] " .. def.model .. " is not on the map — no " .. def.object)
				continue
			end
			reskin(m, def.object)
			local host = biggest(m)
			if not host then continue end
			local p = Instance.new("ProximityPrompt")
			p.Name = "BS_StationPrompt"
			p.ActionText = def.action
			p.ObjectText = def.object
			p.MaxActivationDistance = num(ST.DIST, 8)
			p.HoldDuration = num(ST.HOLD, 0.3)
			p.RequiresLineOfSight = false
			local ok, key = pcall(function() return (Enum.KeyCode :: any)[ST.KEY or "F"] end)
			p.KeyboardKeyCode = if ok and typeof(key) == "EnumItem" then key else Enum.KeyCode.F
			-- S4: off E on the keyboard -> off X on a pad (OnePerButton; see client InputPolish)
			if p.KeyboardKeyCode ~= Enum.KeyCode.E then p.GamepadKeyCode = Enum.KeyCode.ButtonY end
			-- (2026-10-21): THE SHOWROOM's LOOK CLOSER (G) hangs on the same part:
			-- stacked after it, and both shown on a phone (PromptStyle)
			p.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
			p:SetAttribute("BSStackOrder", 2)
			p.Parent = host
			p.Triggered:Connect(function(plr: Player)
				local fine, err = pcall(function()
					if self:_spend(plr) then self:takeFromStation(plr, def.id) end
				end)
				if not fine then warn("[Stations] " .. def.id .. ": " .. tostring(err)) end
			end)
			self.stations[def.id] = { id = def.id, model = m, host = host, prompt = p, def = def }
		end
	end

	-- The borrowed copy `plr` has of cosmetic `id`, if it still exists.
	function Interactables:_borrowedTool(plr: Player, id: string): Tool?
		local b = self.borrowed and self.borrowed[plr.Name]
		local t = b and b[id]
		if t and t.Parent and (t.Parent == plr:FindFirstChildOfClass("Backpack") or t.Parent == plr.Character) then
			return t
		end
		return nil
	end

	--[[
		Take one. (ok, what): what is "borrowed" (today's one, lent, or the
		lent one you already have put in your hand), "yours" (today's has
		been taken and you carry your own: in your hand), "already", "full",
		or why not.

		OCT6 CIDER / STATIONS (the owner, 2026-10-07): the hotbar starts
		empty and tools are owned, so a station LENDS till the bell. Anyone
		may take today's one, owners too: the lent one STACKS on your own
		(unique = false) and only the lent one (BSBorrowed) goes back at the
		bell. Ownership enforcement does not block it: `_owns` says yes
		while the lent one is in your hand (below).
	]]
	function Interactables:takeFromStation(plr: Player, id: string): (boolean, string)
		local tpl = self.toolTemplates and self.toolTemplates[id]
		if not tpl then return false, "no " .. tostring(id) .. " tool" end
		local backpack = plr:FindFirstChildOfClass("Backpack")
		local char = plr.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not backpack or not hum then return false, "no body" end
		local function log(what: string)
			table.insert(self.stationLog, { at = os.clock(), who = plr.Name, id = id, what = what })
			if #self.stationLog > 40 then table.remove(self.stationLog, 1) end
		end
		local inv = self.inventory
		-- today's lent one is still with you: into your hand (out of the bag
		-- if it is there; the whole stack comes with it)
		local lent = self.borrowed[plr.Name] and self.borrowed[plr.Name][id]
		if lent and lent.Parent then
			if lent.Parent == backpack or lent.Parent == char then
				pcall(function() hum:EquipTool(lent) end)
				log("borrowed")
				return true, "borrowed"
			end
			if inv then
				local okH, where = pcall(inv.has, plr, tpl.Name)
				if okH and where == "bag" then
					local okU, took = pcall(inv.unstash, plr, tpl.Name, true)
					if okU and took then
						log("borrowed")
						return true, "borrowed"
					end
					log("full")
					return false, "full"
				end
			end
			-- a spare under your own in the hotbar: your own in your hand
			local have = char:FindFirstChild(tpl.Name) or backpack:FindFirstChild(tpl.Name)
			if have and have:IsA("Tool") then pcall(function() hum:EquipTool(have) end) end
			log("borrowed")
			return true, "borrowed"
		end
		self.stationTaken[plr.Name] = self.stationTaken[plr.Name] or {}
		local taken = self.stationTaken[plr.Name]
		if (taken[id] or 0) >= num(ST.PER_DAY, 1) then
			-- today's has gone; your own, if you carry one, into your hand
			local have = char:FindFirstChild(tpl.Name) or backpack:FindFirstChild(tpl.Name)
			if have and have:IsA("Tool") and not have:GetAttribute("BSBorrowed") then
				pcall(function() hum:EquipTool(have) end)
				log("yours")
				return true, "yours"
			end
			log("already")
			return false, "already"
		end
		-- OCT6 F4: a full hotbar says HOTBAR FULL and today's one stays on
		-- the desk (one more of a stack you hold always fits).
		-- (2026-10-21): only with Config.HOTBAR.AUTO_BAG off. Otherwise the
		-- give below (equip) swaps the held thing into THE BAG.
		if inv and inv.autoBag and inv.autoBag() == false then
			local okC, can = pcall(inv.canTake, plr, tpl.Name)
			if okC and can == false then
				pcall(inv.toastFull, plr)
				log("full")
				return false, "full"
			end
		end
		local t = tpl:Clone()
		t:SetAttribute("BSBorrowed", true)
		t.ToolTip = tostring(ST.LENT_TIP or "Borrowed from the boss. Back at the bell.")
		if self._giveTool then
			-- unique = false: an owner's lent one stacks on their own
			local okG, why = self:_giveTool(plr, t, { equip = true, unique = false })
			if not okG then
				log(tostring(why))
				return false, tostring(why)
			end
		else
			t.Parent = backpack
			pcall(function() hum:EquipTool(t) end)
		end
		taken[id] = (taken[id] or 0) + 1
		self.borrowed[plr.Name] = self.borrowed[plr.Name] or {}
		self.borrowed[plr.Name][id] = t
		log("borrowed")
		return true, "borrowed"
	end

	--[[
		Take one lent tool back from `plr`, wherever it is: the hand, the
		backpack, a spare under the player's own in a stack, or the bag.
		Only the lent instance goes; the player's own stays (and its stack
		count is put right). true if something was taken.
	]]
	function Interactables:_collectLent(plr: Player?, t: Tool): boolean
		if not t or not t.Parent then return false end
		local inv = self.inventory
		if not plr or not plr.Parent or not inv then
			t:Destroy()
			return true
		end
		local key = inv.keyOf(t)
		local backpack = plr:FindFirstChildOfClass("Backpack")
		if t.Parent == backpack or (plr.Character ~= nil and t.Parent == plr.Character) then
			-- the top of its stack: Inventory steps the next one up
			t:Destroy()
			return true
		end
		local okH, where = pcall(inv.has, plr, key)
		if okH and where == "bag" then
			-- in the bag: take the stack out, drop the lent one, the rest
			-- goes back in (Inventory tells the client the new bag)
			local okD, tools = pcall(inv.detach, plr, key)
			if okD and typeof(tools) == "table" then
				for _, x in ipairs(tools) do
					if x == t or x:GetAttribute("BSBorrowed") then
						x:Destroy()
					else
						pcall(inv.giveToBag, plr, x)
					end
				end
				return true
			end
		end
		-- a spare under the player's own: gone, and the count says so
		t:Destroy()
		if okH and where == "hotbar" then
			local okT, _, top = pcall(inv.has, plr, key)
			if okT and top then
				local okN, n = pcall(inv.count, plr, key)
				if okN and tonumber(n) then top:SetAttribute("BSStackCount", math.max(1, n)) end
			end
		end
		return true
	end

	-- Everything lent goes back (the bell, the run's end). Returns how many.
	function Interactables:returnBorrowed(): number
		local n = 0
		for name, by in pairs(self.borrowed or {}) do
			local plr = Players:FindFirstChild(name)
			for id, t in pairs(by) do
				local ok, took = pcall(function()
					return self:_collectLent(if plr and plr:IsA("Player") then plr else nil, t)
				end)
				if not ok then
					warn("[Stations] taking back " .. tostring(id) .. ": " .. tostring(took))
					if t and t.Parent then t:Destroy() end
					n += 1
				elseif took then
					n += 1
				end
				by[id] = nil
			end
			self.borrowed[name] = nil
		end
		-- a stray lent tool the books lost (respawn, a re-give): hand and backpack
		for _, plr in ipairs(Players:GetPlayers()) do
			for _, where in ipairs({ plr:FindFirstChildOfClass("Backpack"), plr.Character }) do
				if where then
					for _, c in ipairs(where:GetChildren()) do
						if c:IsA("Tool") and c:GetAttribute("BSBorrowed") == true then
							c:Destroy()
							n += 1
						end
					end
				end
			end
		end
		table.clear(self.stationTaken or {})
		return n
	end

	local baseResolve = Interactables._resolveWorld
	function Interactables:_resolveWorld(...)
		baseResolve(self, ...)
		local ok, err = pcall(function() self:_setupStations() end)
		if not ok then warn("[Stations] setup failed: " .. tostring(err)) end
	end

	local baseOwns = Interactables._owns
	function Interactables:_owns(plr: Player, cosmeticId: string): boolean
		if self.borrowed and self:_borrowedTool(plr, cosmeticId) then return true end
		return baseOwns(self, plr, cosmeticId)
	end

	local baseOnPhase = Interactables.onPhase
	function Interactables:onPhase(phase: string, payload: any?)
		local was = self.phase
		baseOnPhase(self, phase, payload)
		if was == Config.PHASE.TRADING and phase ~= Config.PHASE.TRADING then
			self:returnBorrowed()
		elseif was ~= phase and (phase == Config.PHASE.COLLAPSE or phase == Config.PHASE.LOBBY) then
			-- OCT6 STATIONS: the run's end takes back one lent between days
			self:returnBorrowed()
		end
	end

	Players.PlayerRemoving:Connect(function(plr)
		-- the instance is gone with the player; only the books need clearing.
		-- (One connection per install, which is once per server.)
		for _, svc in ipairs(Interactables.__stationInstances or {}) do
			if svc.borrowed then svc.borrowed[plr.Name] = nil end
			if svc.stationTaken then svc.stationTaken[plr.Name] = nil end
		end
	end)
	local baseNew = Interactables.new
	function Interactables.new(...)
		local self = baseNew(...)
		Interactables.__stationInstances = Interactables.__stationInstances or {}
		table.insert(Interactables.__stationInstances, self)
		return self
	end
end
