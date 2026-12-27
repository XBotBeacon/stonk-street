--!nonstrict
--[[
	Audio (2026-10-04) — this player's volumes and the background music.

	  volumes  ProfileSync's saved settings, in BOTH roles: SOUND EFFECTS ->
	           UI/Sfx (the UI one-shots) and SoundService.BS_SFX (every bank
	           sound, server-played world sounds included); MUSIC ->
	           SoundService.BS_Music. Before this, the GAME place never read
	           the SFX setting at all (MenuController is dormant there).
	  music    MENU role: Config.SOUND_USE.BGM_MENU (woofWoof), looped, low.
	           GAME role: BGM_FLOOR (corporate-lofi), looped, low; faded out
	           in Config.MUSIC.SILENT_IN phases (settlement, the day's card,
	           the end) and ducked by MUSIC.DUCK while any `duck` bank sound
	           (tag BS_Duck: the mog song, the LARP song, the drums, VERA's
	           greeting, the chest-thump, the lift music) is playing.

	Probe (dev / tests): Players.LocalPlayer.BS_AudioProbe:Invoke()
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Remotes = require(Shared:WaitForChild("Remotes")) :: any
local PlaceRole = require(Shared:WaitForChild("PlaceRole")) :: any
local SoundBank = require(Shared:WaitForChild("SoundBank")) :: any
local Sfx = require(script.Parent:WaitForChild("UI"):WaitForChild("Sfx")) :: any

local player = Players.LocalPlayer
local MUSIC = Config.MUSIC or {}
local USE = Config.SOUND_USE or {}

local function num(v: any, d: number): number
	local n = tonumber(v)
	return if n then n else d
end

-- ── volumes ──────────────────────────────────────────────────────────
local settingsSeen = false
Remotes.get("ProfileSync").OnClientEvent:Connect(function(view)
	if typeof(view) ~= "table" or typeof(view.settings) ~= "table" then return end
	local st = view.settings
	if tonumber(st.sfx) then Sfx.setVolume(tonumber(st.sfx)) end
	if tonumber(st.music) then Sfx.setMusicVolume(tonumber(st.music)) end
	settingsSeen = true
end)
-- the bank group gets whatever Sfx has now (1 until the profile lands)
SoundBank.setSfxVolume(Sfx.volume())
Sfx.musicGroup()

-- ── the music ────────────────────────────────────────────────────────
local isMenu = PlaceRole.isMenu()
local trackName = if isMenu then USE.BGM_MENU else USE.BGM_FLOOR
local baseVolume = (if isMenu then num(MUSIC.MENU_VOLUME, 0.3) else num(MUSIC.FLOOR_VOLUME, 0.25))
	* num(((Config :: any).AUDIO_GAIN or {}).MUSIC, 1)

local music: Sound? = nil
local def = trackName and SoundBank.def(trackName)
if def and num(def.id, 0) > 0 then
	local s = Instance.new("Sound")
	s.Name = "BS_Music_" .. tostring(trackName)
	s.SoundId = "rbxassetid://" .. tostring(math.floor(num(def.id, 0)))
	s.Looped = true
	s.Volume = 0
	s.SoundGroup = Sfx.musicGroup()
	s:SetAttribute("BSBank", trackName)
	s.Parent = SoundService
	s:Play()
	music = s
end

local phase: string? = nil
if not isMenu then
	Remotes.get("PhaseChanged").OnClientEvent:Connect(function(p)
		if typeof(p) == "table" and typeof(p.phase) == "string" then phase = p.phase end
	end)
end

local function duckers(): number
	local n = 0
	for _, s in ipairs(CollectionService:GetTagged(SoundBank.DUCK_TAG)) do
		if s:IsA("Sound") and s.IsPlaying and s.Volume > 0.01 and s:IsDescendantOf(game) then n += 1 end
	end
	return n
end

local state = { target = 0, current = 0, ducked = false, silent = false }
RunService.Heartbeat:Connect(function(dt)
	if not music then return end
	local silent = (not isMenu) and phase ~= nil and type(MUSIC.SILENT_IN) == "table" and MUSIC.SILENT_IN[phase] == true
	local ducked = duckers() > 0
	state.silent, state.ducked = silent, ducked
	local target = if silent then 0 else baseVolume * (if ducked then num(MUSIC.DUCK, 0.5) else 1)
	state.target = target
	-- the rate: a duck takes DUCK_TIME, a phase fade FADE_TIME (of the full volume)
	local span = if silent or (state.current < 0.001 and target > 0) then num(MUSIC.FADE_TIME, 2.5) else num(MUSIC.DUCK_TIME, 0.6)
	local step = baseVolume * dt / math.max(span, 0.05)
	local cur = state.current
	if cur < target then cur = math.min(cur + step, target) elseif cur > target then cur = math.max(cur - step, target) end
	state.current = cur
	-- PERF (2026-10-18): the volume rests at its target almost all the time: write on change
	if state.wrote ~= cur or state.wroteTo ~= music then
		state.wrote, state.wroteTo = cur, music
		music.Volume = cur
	end
end)

-- ── probe ────────────────────────────────────────────────────────────
local probe = Instance.new("BindableFunction")
probe.Name = "BS_AudioProbe"
probe.OnInvoke = function(cmd: any, a: any, b: any)
	if cmd == "play" then
		-- dev: play a bank sound here, as a client would
		local s = SoundBank.play(a, nil, b)
		return s ~= nil
	end
	local hist = {}
	for _, h in ipairs(SoundBank.history()) do
		table.insert(hist, { name = h.name, at = h.at, region = h.region, volume = h.volume, server = h.server })
	end
	local live = {}
	for _, l in ipairs(SoundBank.live()) do
		table.insert(live, { name = l.name, playing = l.playing, region = l.region, parent = l.parent })
	end
	local g = SoundService:FindFirstChild("BS_SFX")
	return {
		role = if isMenu then "MENU" else "GAME",
		track = trackName, music = music ~= nil, playing = music ~= nil and music.IsPlaying,
		loaded = music ~= nil and music.IsLoaded, length = music and music.TimeLength,
		volume = music and music.Volume, target = state.target, ducked = state.ducked, silent = state.silent,
		phase = phase, base = baseVolume, duckers = duckers(),
		sfxSetting = Sfx.volume(), musicSetting = Sfx.musicVolume(), settingsSeen = settingsSeen,
		sfxGroup = g and (g :: SoundGroup).Volume, musicGroup = Sfx.musicGroup().Volume,
		history = hist, live = live, now = os.clock(),
	}
end
probe.Parent = player
