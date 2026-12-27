--!nonstrict
--[[
	SoundBank (2026-10-04) — every sound the owner uploaded, by name, played
	the same way from the server and the client. The ids, trims, volumes and
	fades live in Config.SOUND_BANK; which moment plays which sound lives in
	Config.SOUND_USE. Nothing here is tuned: tune the Config.

	    local SoundBank = require(Shared.SoundBank)
	    SoundBank.play("sneeze", head)              -- global; `head` is only the source (logged)
	    SoundBank.play("grr-mondays")               -- global (server: Workspace folder, client: SoundService)
	    SoundBank.play("forklift", seat)            -- positional: the bank says `positional = true`
	    SoundBank.play("camera", Vector3.new(...), { positional = true }) -- positional at a point
	    SoundBank.playUse("CHIMP", chimp)           -- Config.SOUND_USE.CHIMP (a name, or a weighted pick)
	    SoundBank.stop(sound) / SoundBank.stop("forklift")

	GLOBAL BY DEFAULT (2026-10-05, the owner: "the sounds seem like they're
	coming from random places"). A Sound under a BasePart / Attachment is
	panned by direction and rolled off by distance, so a punchline behind
	the camera or across the floor was faint or one-sided. Now `where` is
	only the SOURCE (logged, for tests) unless the bank entry or opts says
	`positional = true`; everything else plays with no 3D at all (server:
	Workspace.BS_BankSounds, client: SoundService.BS_BankSounds). A
	positional sound gets RollOffMinDistance = `near` (default
	SOUND_PLAY.NEAR), so it is never faint inside the office.

	PERSONAL sounds (Config.SOUND_PLAY.PERSONAL, by SOUND_USE key: your
	liquidation, your slip, your body hitting the floor): server-played
	into the owner's PlayerGui at full volume, and into every other
	player's PlayerGui at x SOUND_PLAY.OTHERS (quieter, still global).
	PRIVATE ones (SOUND_PLAY.PRIVATE) reach the owner only. The owner is
	opts.owner, else the player whose character `where` is in. A Sound in
	a PlayerGui exists on that one client only, so nobody hears two.
	Client-played sounds (phone texts, a purchase, FACEPLATE) are already
	that player's alone.

	opts: positional (true/false: overrides the bank), owner (a Player),
	personal ("personal" / "private": playUse sets it from SOUND_PLAY),
	untrimmed (play the whole file, no fade), volume (x the bank's),
	pitch (exact PlaybackSpeed), looped, gap, duration (play this long then
	fade and stop), fadeOut, range, name (the Sound's Name), exclusive (a
	key: starting this stops any other live sound with the same key — for
	"never two long sounds over each other").

	Trim: Sound.PlaybackRegionsEnabled + PlaybackRegion = start..stop.
	Fade: the volume tweens to 0 over fadeOut before the stop.
	Every Sound is destroyed when it ends or is stopped (and its point
	Attachment with it): nothing is left in Workspace or SoundService.

	Volume: every bank Sound is in SoundService.BS_SFX. The server makes the
	group; each client sets ITS copy's Volume from the player's SOUND
	EFFECTS setting (SoundBank.setSfxVolume, client/Audio), so a server-
	played world sound obeys each listener's slider.

	An id of 0 is a silent slot: play returns nil, never an error.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = require(script.Parent:WaitForChild("Config")) :: any

local SoundBank = {}

local IS_SERVER = RunService:IsServer()
local GROUP = "BS_SFX"
local FOLDER = "BS_BankSounds"
SoundBank.TAG = "BS_BankSound"
SoundBank.DUCK_TAG = "BS_Duck"

local rng = Random.new()
local live: { [Sound]: any } = {}
local history: { any } = {}
local sfxVolume = 1

local function bank(): any
	return Config.SOUND_BANK or {}
end

local function num(v: any, d: number): number
	local n = tonumber(v)
	return if n then n else d
end

-- ── the group and the folder ─────────────────────────────────────────
local groupCache: SoundGroup? = nil
function SoundBank.group(): SoundGroup?
	if groupCache and groupCache.Parent then return groupCache end
	local g = SoundService:FindFirstChild(GROUP)
	if not g then
		if IS_SERVER then
			g = Instance.new("SoundGroup")
			g.Name = GROUP
			g.Volume = 1
			g.Parent = SoundService
		else
			return nil
		end
	end
	groupCache = g :: SoundGroup
	if not IS_SERVER then (g :: SoundGroup).Volume = sfxVolume end
	return groupCache
end

-- client: the player's SOUND EFFECTS setting (0..1)
function SoundBank.setSfxVolume(v: number)
	sfxVolume = math.clamp(num(v, 1), 0, 1)
	local g = SoundBank.group()
	if g and not IS_SERVER then g.Volume = sfxVolume end
end

function SoundBank.sfxVolume(): number
	return sfxVolume
end

if not IS_SERVER then
	-- the server's group replicates in after us: give it this player's volume
	SoundService.ChildAdded:Connect(function(c)
		if c.Name == GROUP and c:IsA("SoundGroup") then
			groupCache = c
			c.Volume = sfxVolume
		end
	end)
else
	SoundBank.group()
end

local function folder(): Instance
	local root: Instance = if IS_SERVER then workspace else SoundService
	local f = root:FindFirstChild(FOLDER)
	if not f then
		f = Instance.new("Folder")
		f.Name = FOLDER
		f.Parent = root
	end
	return f
end

-- server: a player's own folder (in their PlayerGui: only their client has it)
local function playerFolder(plr: Player?): Instance?
	if not IS_SERVER or not plr or not plr.Parent then return nil end
	local pg = plr:FindFirstChildOfClass("PlayerGui")
	if not pg then return nil end
	local f = pg:FindFirstChild(FOLDER)
	if not f then
		f = Instance.new("Folder")
		f.Name = FOLDER
		f.Parent = pg
	end
	return f
end

-- the player a `where` belongs to (their character or a part of it)
local function playerOf(where: any): Player?
	if typeof(where) ~= "Instance" then return nil end
	if where:IsA("Player") then return where end
	local node: Instance? = where
	while node and node ~= workspace and node ~= game do
		if node:IsA("Model") then
			local p = Players:GetPlayerFromCharacter(node)
			if p then return p end
		end
		node = node.Parent
	end
	return nil
end
SoundBank.playerOf = playerOf

local function playCfg(): any
	return (Config :: any).SOUND_PLAY or {}
end

-- ── the bank ─────────────────────────────────────────────────────────
function SoundBank.def(name: any): any?
	if typeof(name) == "number" then
		return if name > 0 then { id = name, volume = 0.7 } else nil
	end
	return bank()[name]
end

-- an id > 0: there is something to play
function SoundBank.has(name: any): boolean
	local d = SoundBank.def(name)
	return d ~= nil and num(d.id, 0) > 0
end

local function trimOf(def: any): (number?, number?)
	local s, e = tonumber(def.start), tonumber(def.stop)
	if not s and not e then return nil, nil end
	s = s or 0
	e = e or tonumber(def.length)
	if not e or e <= s then return nil, nil end
	return s, e
end
SoundBank.trimOf = trimOf

-- seconds one play lasts (trimmed), or nil if unknown
function SoundBank.length(name: any): number?
	local d = SoundBank.def(name)
	if not d then return nil end
	local s, e = trimOf(d)
	if s and e then return e - s end
	local l = tonumber(d.length)
	return if l and l > 0 then l else nil
end

-- Config.SOUND_USE[key]: a name, a list of { name, weight }, or false
function SoundBank.use(key: string): string?
	local u = (Config.SOUND_USE or {})[key]
	if typeof(u) == "string" then return u end
	if typeof(u) == "table" and #u > 0 then
		local total = 0
		for _, row in ipairs(u) do total += num(row[2], 1) end
		local r = rng:NextNumber() * total
		for _, row in ipairs(u) do
			r -= num(row[2], 1)
			if r <= 0 then return row[1] end
		end
		return u[#u][1]
	end
	return nil
end

local function record(r: any)
	table.insert(history, r)
	if #history > 120 then table.remove(history, 1) end
end

local function cleanup(s: Sound)
	local rec = live[s]
	live[s] = nil
	if rec then
		rec.stopped = true
		rec.endedAt = os.clock()
		if rec.log then rec.log.endedAt = rec.endedAt end
		if rec.anchor and rec.anchor.Parent then rec.anchor:Destroy() end
		for _, c in ipairs(rec.copies or {}) do
			if c.Parent then c:Destroy() end
		end
	end
	if s.Parent then s:Destroy() end
end

-- the Sound and its per-player copies (a personal sound)
local function each(rec: any, s: Sound, fn: (Sound) -> ())
	fn(s)
	if rec then
		for _, c in ipairs(rec.copies or {}) do
			if c.Parent then pcall(fn, c) end
		end
	end
end

local function fadeAndCleanup(s: Sound, fade: number)
	local rec = live[s]
	if rec then
		if rec.fading then return end
		rec.fading = true
		rec.stopped = true
		if rec.log then rec.log.fadedAt = os.clock() end
	end
	if fade > 0 and s.Parent and s.IsPlaying then
		each(rec, s, function(x)
			TweenService:Create(x, TweenInfo.new(fade, Enum.EasingStyle.Linear), { Volume = 0 }):Play()
		end)
		task.delay(fade + 0.05, function() cleanup(s) end)
	else
		cleanup(s)
	end
end

local function resolveWhere(where: any): (Instance?, Attachment?)
	if typeof(where) == "Instance" then
		if where:IsA("Model") then
			where = where:FindFirstChild("Head") or where.PrimaryPart or where:FindFirstChildWhichIsA("BasePart", true)
		end
		if where and (where:IsA("BasePart") or where:IsA("Attachment")) then return where, nil end
		return nil, nil
	elseif typeof(where) == "Vector3" then
		local a = Instance.new("Attachment")
		a.Name = "BS_SoundAt"
		a.Parent = workspace.Terrain
		a.WorldPosition = where
		return a, a
	end
	return nil, nil
end

function SoundBank.play(name: any, where: any?, opts: any?): Sound?
	opts = opts or {}
	local def = SoundBank.def(name)
	if not def then return nil end
	local id = math.floor(num(def.id, 0))
	if id <= 0 then return nil end
	local label = if typeof(name) == "number" then tostring(name) else name
	local untrimmed = opts.untrimmed == true
	local pc = playCfg()

	-- where it is heard: positional only by opt-in (the bank or opts)
	local positional = opts.positional
	if positional == nil then positional = def.positional == true end
	local mode = if IS_SERVER then opts.personal else nil
	local owner: Player? = nil
	if mode == "personal" or mode == "private" then
		owner = opts.owner or playerOf(where)
		if not playerFolder(owner) then mode, owner = nil, nil end
	else
		mode = nil
	end
	if mode then positional = false end

	-- AUDIO_GAIN.SFX: the owner's "everything a bit louder" (2026-10-04), one knob
	local gain = num(((Config :: any).AUDIO_GAIN or {}).SFX, 1)
	local baseVolume = num(def.volume, 0.7) * num(opts.volume, 1) * gain
	if not positional then baseVolume *= num(pc.GLOBAL, 1) end
	local speed = num(opts.pitch, 1)
	local pv = num(opts.pitchVar or def.pitchVar, 0)
	if not opts.pitch and pv > 0 then speed = 1 + (rng:NextNumber() * 2 - 1) * pv end
	local start, stop = nil, nil
	if not untrimmed then start, stop = trimOf(def) end
	local looped = opts.looped
	if looped == nil then looped = def.looped == true end
	if untrimmed then looped = false end
	local gap = if looped then num(opts.gap or def.gap, 0) else 0
	local g = SoundBank.group()

	local function make(volMul: number): Sound
		local x = Instance.new("Sound")
		x.Name = opts.name or ("BS_" .. label)
		x.SoundId = "rbxassetid://" .. tostring(id)
		x.Volume = baseVolume * volMul
		x.PlaybackSpeed = speed
		if start and stop then
			x.PlaybackRegionsEnabled = true
			x.PlaybackRegion = NumberRange.new(start, stop)
			x.LoopRegion = NumberRange.new(start, stop)
		end
		x.Looped = looped and gap <= 0
		x:SetAttribute("BSBank", label)
		CollectionService:AddTag(x, SoundBank.TAG)
		if def.duck and not untrimmed then CollectionService:AddTag(x, SoundBank.DUCK_TAG) end
		if g then x.SoundGroup = g end
		return x
	end

	local s = make(1)
	local parent, anchor = nil, nil
	if positional then parent, anchor = resolveWhere(where) end
	local isPositional = parent ~= nil
	if parent then
		-- never faint inside the office: full volume out to `near`, then a
		-- gentle taper to `range`
		local range = num(opts.range or def.range, 80)
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMaxDistance = range
		s.RollOffMinDistance = math.clamp(num(opts.near or def.near, num(pc.NEAR, 30)), 1, range)
	elseif mode then
		parent = playerFolder(owner)
	else
		parent = folder()
	end
	s.Parent = parent

	-- a personal sound: everyone else hears it quieter (a private one: nobody)
	local copies = {}
	if mode == "personal" then
		local others = num(pc.OTHERS, 0.45)
		if others > 0 then
			for _, p in ipairs(Players:GetPlayers()) do
				if p ~= owner then
					local f = playerFolder(p)
					if f then
						local c = make(others)
						c:SetAttribute("BSCopyOf", owner and owner.Name or "")
						c.Parent = f
						table.insert(copies, c)
					end
				end
			end
		end
	end

	local fade = if untrimmed then 0 else num(opts.fadeOut or def.fadeOut, 0)
	local source = nil
	if typeof(where) == "Instance" then
		source = where:GetFullName()
	elseif typeof(where) == "Vector3" then
		source = tostring(where)
	end
	local log = {
		name = label, at = os.clock(), parent = parent and parent:GetFullName(), positional = isPositional,
		source = source, optIn = opts.positional == true, personal = mode, owner = owner and owner.Name,
		copies = #copies,
		region = if start then { start, stop } else nil, volume = s.Volume, speed = speed, looped = looped, gap = gap,
		duration = opts.duration, server = IS_SERVER,
	}
	record(log)
	local rec = { name = label, def = def, sound = s, anchor = anchor, stopped = false, startedAt = os.clock(),
		log = log, exclusive = opts.exclusive, fade = fade, copies = copies }
	live[s] = rec
	if opts.exclusive then
		for other, r in pairs(live) do
			if other ~= s and r.exclusive == opts.exclusive then fadeAndCleanup(other, 0.3) end
		end
	end
	each(rec, s, function(x)
		if start then x.TimePosition = start end
		x:Play()
	end)

	-- how long a play lasts
	local playLen = if start and stop then stop - start else (if num(def.length, 0) > 0 then num(def.length, 0) else nil)
	local dur = tonumber(opts.duration)
	task.spawn(function()
		if not playLen then
			local t0 = os.clock()
			while s.Parent and s.TimeLength <= 0 and os.clock() - t0 < 5 do task.wait(0.1) end
			playLen = if s.TimeLength > 0 then s.TimeLength else 10
		end
		local one = (playLen :: number) / math.max(speed, 0.05)
		if looped and gap > 0 then
			-- looped with a gap of silence between plays
			local untilAt = if dur then rec.startedAt + dur else math.huge
			while live[s] == rec and not rec.stopped do
				task.wait(one)
				if live[s] ~= rec or rec.stopped then break end
				each(rec, s, function(x) x:Stop() end)
				if os.clock() + gap >= untilAt then break end
				task.wait(gap)
				if live[s] ~= rec or rec.stopped then break end
				each(rec, s, function(x)
					if start then x.TimePosition = start end
					x:Play()
				end)
			end
			if live[s] == rec then cleanup(s) end
		elseif looped then
			if dur then
				task.wait(math.max(dur - fade, 0))
				if live[s] == rec then fadeAndCleanup(s, fade) end
			end
		else
			local total = if dur then math.min(one, dur) else one
			task.wait(math.max(total - fade, 0))
			if live[s] == rec and not rec.stopped then
				if fade > 0 then fadeAndCleanup(s, fade) else
					task.wait(0.1)
					if live[s] == rec then cleanup(s) end
				end
			end
		end
	end)
	-- belt and braces: a one-shot that ends early is gone too
	if not looped then
		s.Ended:Connect(function()
			if live[s] == rec then cleanup(s) end
		end)
	end
	return s
end

-- Config.SOUND_USE[key] played; returns the Sound and the name picked.
-- SOUND_PLAY.PERSONAL / PRIVATE[key] make it a personal / private sound
-- (server only; the owner is opts.owner or whoever `where` belongs to).
function SoundBank.playUse(key: string, where: any?, opts: any?): (Sound?, string?)
	local name = SoundBank.use(key)
	if not name then return nil, nil end
	if IS_SERVER and (opts == nil or opts.personal == nil) then
		local pc = playCfg()
		local mode = if (pc.PRIVATE or {})[key] then "private" elseif (pc.PERSONAL or {})[key] then "personal" else nil
		if mode then
			local o = table.clone(opts or {})
			o.personal = mode
			opts = o
		end
	end
	return SoundBank.play(name, where, opts), name
end

-- Stop a Sound (or every live Sound of a name), fading over `fade`
-- (default: a quick 0.25 s; 0 = at once).
function SoundBank.stop(what: any, fade: number?)
	if typeof(what) == "Instance" then
		if what:IsA("Sound") then
			if live[what] then fadeAndCleanup(what, num(fade, 0.25)) elseif what.Parent then what:Destroy() end
		end
		return
	end
	if typeof(what) == "string" then
		for s, r in pairs(live) do
			if r.name == what then fadeAndCleanup(s, num(fade, 0.25)) end
		end
	end
end

-- Stop everything that has an exclusive key (or a given key)
function SoundBank.stopKey(key: string, fade: number?)
	for s, r in pairs(live) do
		if r.exclusive == key then fadeAndCleanup(s, num(fade, 0.25)) end
	end
end

-- probes / tests
function SoundBank.live(name: string?): { any }
	local out = {}
	for s, r in pairs(live) do
		if not name or r.name == name then
			table.insert(out, { name = r.name, sound = s, playing = s.IsPlaying, region = r.log.region,
				parent = s.Parent and s.Parent:GetFullName(), volume = s.Volume, looped = s.Looped, fading = r.fading == true,
				copies = r.copies or {}, personal = r.log.personal, owner = r.log.owner })
		end
	end
	return out
end

function SoundBank.history(): { any }
	return history
end

function SoundBank.lastPlay(name: string, since: number?): any?
	for i = #history, 1, -1 do
		local h = history[i]
		if h.name == name and (not since or h.at >= since) then return h end
	end
	return nil
end

-- every bank Sound in the place right now (orphan check)
function SoundBank.allInstances(): { Sound }
	local out = {}
	for _, s in ipairs(CollectionService:GetTagged(SoundBank.TAG)) do
		if s:IsA("Sound") and s.Parent then table.insert(out, s) end
	end
	return out
end

function SoundBank.stopAll()
	for s in pairs(live) do cleanup(s) end
end

return SoundBank
