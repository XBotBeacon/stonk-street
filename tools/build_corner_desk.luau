--[[
	build_corner_desk.luau — paste into execute_luau in the EDIT datamodel
	(after a resync, holding the Studio lock) to build THE FLOOR BOSS's
	corner desk into the place file. Optional: Services/Passes builds the
	same desk at boot whenever it is missing (Services/CornerDesk.luau).
]]
local CornerDesk = require(game:GetService("ServerScriptService").Server.Services.CornerDesk)
local _, report = CornerDesk.build()
return report
