--!nonstrict
-- Integration pass (2026-10-03): hold the server's joint poses on this
-- client. See shared/PoseTag.luau for why (catalog bodies undo a turned
-- Attachment0 while any animation plays; a PreSimulation Transform wins).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ok, err = pcall(function()
	local PoseTag = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PoseTag"))
	PoseTag.start()
end)
if not ok then warn("[PoseHold] " .. tostring(err)) end
