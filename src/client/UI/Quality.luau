--!strict
--[[
	Quality — S4 (2026-10-05). Whether this client is in LOW EFFECTS mode.

	Low when EITHER
	  * the player turned LOW EFFECTS on in the Menu's SETTINGS (saved as the
	    profile setting `lowFx` = 1, the same path as the volume sliders), or
	  * Roblox's own graphics slider is set by hand to 1-3 of 10
	    (UserGameSettings.SavedQualityLevel). "Automatic" counts as NOT low:
	    the engine already scales itself there and we cannot read what it chose.

	What low does is InputPolish.client's job (particles thinned, light
	shadows off, every other laser beam, duplicate crowd extras hidden). All of
	it is LOCAL and visual: no gameplay object, prompt, collision or remote
	changes. This module only holds the answer.
]]

local Quality = {}

-- Tunables (client only; not in Config so lanes that own Config are untouched).
Quality.PARTICLE_RATE = 0.35   -- emitters run at this share of their rate
Quality.AUTO_LOW_AT = 3        -- SavedQualityLevel 1..this counts as low
-- NPC roles whose DUPLICATES (name ending _2, _3 …) are hidden on low. Only
-- background crowd: never anyone a mechanic or a joke's punchline needs.
Quality.CROWD_ROLES = { hypeman = true, sunbather = true }

local changed = Instance.new("BindableEvent")
local manual = false
local autoLow = false
local low = false

local function savedLevel(): number?
	local ok, lvl = pcall(function()
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel
	end)
	if not ok or typeof(lvl) ~= "EnumItem" then return nil end
	local n = tonumber(string.match((lvl :: EnumItem).Name, "%d+"))
	return n -- nil for "Automatic"
end

local function recompute()
	local lvl = savedLevel()
	autoLow = lvl ~= nil and lvl <= Quality.AUTO_LOW_AT
	local v = manual or autoLow
	if v ~= low then
		low = v
		changed:Fire(low)
	end
end

pcall(function()
	UserSettings():GetService("UserGameSettings"):GetPropertyChangedSignal("SavedQualityLevel"):Connect(recompute)
end)
recompute()

function Quality.isLow(): boolean
	return low
end

-- Why it is low, for the dev panel / a probe.
function Quality.reason(): string
	if manual then return "setting" end
	if autoLow then return "graphics level" end
	return "off"
end

function Quality.setManual(on: boolean)
	manual = on == true
	recompute()
end

function Quality.manual(): boolean
	return manual
end

function Quality.onChanged(fn: (boolean) -> ()): RBXScriptConnection
	return changed.Event:Connect(fn)
end

return Quality
