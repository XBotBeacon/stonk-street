--!nonstrict
--[[
	ErrorReport (S3, 2026-10-05). Client script errors -> the server's error
	log (dev panel INFO · ERROR LOG) and, outside Studio, a deduplicated
	ClientError analytics event. Capped in UI/Telemetry and again on the
	server; this script only listens.
]]

local ScriptContext = game:GetService("ScriptContext")

local ok, Telemetry = pcall(function()
	return require(script.Parent:WaitForChild("UI", 10):WaitForChild("Telemetry", 10))
end)
if not ok or not Telemetry then return end

ScriptContext.Error:Connect(function(message, trace, scr)
	pcall(function()
		local name = "?"
		if scr then name = scr:GetFullName() end
		Telemetry.error(message, trace, name)
	end)
end)
