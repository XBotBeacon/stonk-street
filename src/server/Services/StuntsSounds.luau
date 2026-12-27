--!nonstrict
--[[
	StuntsSounds (2026-10-04) — the stunts' music, installed into Stunts last
	(after StuntsMemes / StuntsSpectacle / StuntsFlex), by wrapping _perform.
	Guarded like the others: if it fails, every stunt still works, silently.

	  the LARP song   under the LARP stunts listed in Config.SOUND_USE.LARP_STUNTS,
	                  positional on the performer, one at a time (a new one
	                  stops the old), cut to the stunt's length (never looped)
	  THE GLOW UP     the walk-up music (MOG_EVENTS.GLOW_UP) and the aura's
	                  sparkle (GLOW_UP_AURA)

	THE SNAP's music and wooshes, the belt's last stack, the pump's horn and
	the burn's siren are inline in their own files (their moments are inside
	the stunt). Record for the tests: self.stuntSoundLog[name] = { id, larp,
	mog, aura, at }.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SoundBank = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SoundBank")) :: any

return function(Stunts: any, H: any)
	local Config = H.Config

	local function use(): any
		return (Config :: any).SOUND_USE or {}
	end

	local function track(self: any, name: string, s: Sound?)
		if not s then return end
		self.stuntSounds = self.stuntSounds or {}
		self.stuntSounds[name] = self.stuntSounds[name] or {}
		table.insert(self.stuntSounds[name], s)
	end

	local function onStunt(self: any, plr: Player, id: string)
		local char = plr.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local log = { id = id, at = os.clock(), larp = false, mog = false, aura = false }
		self.stuntSoundLog = self.stuntSoundLog or {}
		self.stuntSoundLog[plr.Name] = log
		local U = use()
		local secs = type(U.LARP_STUNTS) == "table" and tonumber(U.LARP_STUNTS[id]) or nil
		if secs then
			local s = SoundBank.playUse("LARP", root, { exclusive = "LARP", duration = secs })
			log.larp = s ~= nil
			track(self, plr.Name, s)
		end
		if id == "GLOW_UP" then
			if type(U.MOG_EVENTS) == "table" and U.MOG_EVENTS.GLOW_UP then
				local s = SoundBank.playUse("MOG", root, { exclusive = "MOG" })
				log.mog = s ~= nil
				track(self, plr.Name, s)
			end
			local a = SoundBank.playUse("GLOW_UP_AURA", root)
			log.aura = a ~= nil
			track(self, plr.Name, a)
		end
	end

	local function stopFor(self: any, name: string?)
		if not self.stuntSounds then return end
		for who, list in pairs(self.stuntSounds) do
			if name == nil or who == name then
				for _, s in ipairs(list) do pcall(SoundBank.stop, s, 0.3) end
				self.stuntSounds[who] = nil
			end
		end
	end

	local prevPerform = Stunts._perform
	function Stunts:_perform(plr: Player, id: string, line: any, checkLedger: boolean): (boolean, string?)
		local ok, why = prevPerform(self, plr, id, line, checkLedger)
		if ok then
			local okS, err = pcall(onStunt, self, plr, id)
			if not okS then warn("[StuntsSounds] " .. tostring(err)) end
		end
		return ok, why
	end

	-- the bell / a reset: the music goes with the stunts
	local prevClear = Stunts._clearAll
	function Stunts:_clearAll(...)
		pcall(stopFor, self, nil)
		return prevClear(self, ...)
	end

	local prevLeaving = Stunts._playerLeaving
	function Stunts:_playerLeaving(plr: Player, ...)
		pcall(stopFor, self, plr.Name)
		return prevLeaving(self, plr, ...)
	end
end
