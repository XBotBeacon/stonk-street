--[[
	build_golf.luau — MINI GOLF (2026-10-16). Paste into execute_luau in the
	EDIT datamodel (after a resync, holding the Studio lock) to build THE
	BACK NINE where it will stand, for a look or a screen_capture. Optional:
	Services/Golf builds the same course at boot every time
	(Services/GolfCourseBuild.luau), so nothing here needs saving. Delete
	Workspace.BrokeStreet_Map.Furnishings.GLF_Course afterwards if the place
	is going to be saved (the boot build replaces it anyway).
]]
local Build = require(game:GetService("ServerScriptService").Server.Services.GolfCourseBuild)
local _, report = Build.build()
return report
