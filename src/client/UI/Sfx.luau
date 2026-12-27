--!strict
--[[
	Sfx — interface and trading one-shots.

	The ids and per-sound volumes live in Config.UI_SOUNDS; this module only
	plays them. Everything is non-positional (SoundService:PlayLocalSound), so
	rapid clicks overlap instead of cutting each other off, and everything is
	scaled by the player's SOUND EFFECTS setting.

	    local Sfx = require(UI.Sfx)
	    Sfx.play("CLICK")
	    Sfx.setVolume(0.8)   -- MenuController, from the saved profile

	A slot whose id is 0 is silent, never an error. So is a sound that failed
	to load: a dead id must not be able to break the button it is attached to.
]]

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Sfx = {}

local DEFS = (Config :: any).UI_SOUNDS or {}

-- Two presses of the same button inside this window play once. Hover in
-- particular fires on every pixel of a fast mouse sweep across a button row.
local MIN_GAP = 0.045

local master = 1
local sounds: { [string]: Sound } = {}
local lastAt: { [string]: number } = {}

local folder = Instance.new("Folder")
folder.Name = "UISounds"
folder.Parent = SoundService

local preload = {}
for name, def in pairs(DEFS) do
	local id = tonumber(def.id) or 0
	if id > 0 then
		local s = Instance.new("Sound")
		s.Name = name
		s.SoundId = "rbxassetid://" .. tostring(id)
		s.Volume = def.volume or 0.5
		s.Parent = folder
		sounds[name] = s
		table.insert(preload, s)
	end
end

-- Preload so the first click of a session is not silent while the asset
-- streams in.
task.spawn(function()
	pcall(function()
		ContentProvider:PreloadAsync(preload)
	end)
end)

function Sfx.play(name: string, volumeScale: number?)
	local s = sounds[name]
	if not s or master <= 0 then
		return
	end
	local now = os.clock()
	if now - (lastAt[name] or 0) < MIN_GAP then
		return
	end
	lastAt[name] = now
	local def = DEFS[name]
	local gain = tonumber(((Config :: any).AUDIO_GAIN or {}).SFX) or 1
	s.Volume = (def and def.volume or 0.5) * master * (volumeScale or 1) * gain
	pcall(function()
		SoundService:PlayLocalSound(s)
	end)
end

-- 0..1, from the saved SOUND EFFECTS setting. Also the bank's sounds
-- (shared/SoundBank: SoundService.BS_SFX, which server-played world sounds
-- are in too, so this player's slider turns those down on this machine).
local okBank, SoundBank = pcall(function() return require(ReplicatedStorage.Shared:WaitForChild("SoundBank", 5) :: ModuleScript) end)
function Sfx.setVolume(v: number)
	master = math.clamp(tonumber(v) or 1, 0, 1)
	if okBank and SoundBank then pcall((SoundBank :: any).setSfxVolume, master) end
end

function Sfx.volume(): number
	return master
end

-- 0..1, from the saved MUSIC setting: SoundService.BS_Music, a group made
-- on this machine only (client/Audio puts the music in it).
local musicVolume = 1
function Sfx.musicGroup(): SoundGroup
	local g = SoundService:FindFirstChild("BS_Music")
	if not g then
		g = Instance.new("SoundGroup")
		g.Name = "BS_Music"
		g.Volume = musicVolume
		g.Parent = SoundService
	end
	return g :: SoundGroup
end
function Sfx.setMusicVolume(v: number)
	musicVolume = math.clamp(tonumber(v) or 1, 0, 1)
	Sfx.musicGroup().Volume = musicVolume
end
function Sfx.musicVolume(): number
	return musicVolume
end

-- Wire click (and hover) sounds onto a button. Idempotent per button.
function Sfx.attach(button: GuiButton, clickName: string?)
	if button:GetAttribute("SfxAttached") then
		return
	end
	button:SetAttribute("SfxAttached", true)
	button.MouseEnter:Connect(function()
		if button.Active then
			Sfx.play("HOVER")
		end
	end)
	button.MouseButton1Click:Connect(function()
		if button.Active then
			Sfx.play(clickName or "CLICK")
		end
	end)
end

-- Attach hover + click to every GuiButton under `root`, now and as they are
-- created. Per-button attach (Theme, Menu) came first and missed anything
-- built by hand — the phone was silent (playtest 2026-09-27). Idempotent, so
-- buttons already wired are left alone. Opt out with SetAttribute("NoSfx").
function Sfx.autoAttach(root: Instance)
	local function consider(d: Instance)
		if d:IsA("GuiButton") and not d:GetAttribute("NoSfx") then
			Sfx.attach(d)
		end
	end
	for _, d in ipairs(root:GetDescendants()) do
		consider(d)
	end
	root.DescendantAdded:Connect(function(d)
		-- deferred so a builder that sets NoSfx right after creating the
		-- button gets the chance to
		task.defer(consider, d)
	end)
end

-- For the sound test: which slots actually loaded.
function Sfx.status(): { [string]: string }
	local out = {}
	for name in pairs(DEFS) do
		local s = sounds[name]
		if not s then
			out[name] = "empty slot"
		else
			out[name] = s.IsLoaded and ("ok %.2fs"):format(s.TimeLength) or "NOT LOADED"
		end
	end
	return out
end

return Sfx
