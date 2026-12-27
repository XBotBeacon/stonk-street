--!nonstrict
--[[
	BuildInfo — OCT3 LANE L3b (2026-10-04), OPEN_ITEMS D16. So a stale
	Studio announces itself.

	shared/BuildStamp is GENERATED (tools/stamp.py; syncserve.py rewrites it
	on every /manifest and every few seconds while it runs, so both the
	resync and Rojo's live sync carry it): the short hash of every other
	.luau under src/, the date it was written and the file count.

	    BuildInfo.stamp()         -> { hash, date, files }   ("none" if missing)
	    BuildInfo.line()          -> "build 7a4de54f · 2026-10-04 21:11 · 134 files"
	    BuildInfo.checkDisk()     -> (state, diskHash?)   Studio only: asks the
	        local syncserve (127.0.0.1:8777/stamp) for the hash of the code on
	        disk NOW. state = "CURRENT" | "STALE" | "UNKNOWN (why)". Yields.
	    BuildInfo.announce(who)   prints the line, then (Studio, spawned) the
	        check; a STALE result is a warn() so it is orange in the output.

	Comparing the same two hashes by hand: `python tools/stamp.py --check`.
]]

local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local BuildInfo = {}
BuildInfo.URL = "http://127.0.0.1:8777/stamp"

function BuildInfo.stamp(): any
	local ok, s = pcall(function()
		local m = script.Parent:FindFirstChild("BuildStamp")
		return if m then require(m :: ModuleScript) else nil
	end)
	if ok and typeof(s) == "table" and typeof(s.hash) == "string" then return s end
	return { hash = "none", date = "?", files = 0 }
end

function BuildInfo.line(): string
	local s = BuildInfo.stamp()
	return ("build %s · %s · %d files"):format(tostring(s.hash), tostring(s.date), tonumber(s.files) or 0)
end

BuildInfo.lastCheck = nil :: any

function BuildInfo.checkDisk(): (string, string?)
	if not RunService:IsStudio() then return "UNKNOWN (not Studio)", nil end
	local ok, body = pcall(function()
		return HttpService:GetAsync(BuildInfo.URL, true)
	end)
	if not ok then
		local why = tostring(body)
		local state = "UNKNOWN (" .. (if #why > 80 then why:sub(1, 80) .. "..." else why) .. ")"
		BuildInfo.lastCheck = { state = state, at = os.clock() }
		return state, nil
	end
	local okJ, data = pcall(function() return HttpService:JSONDecode(body) end)
	local disk = okJ and typeof(data) == "table" and tostring(data.hash) or nil
	if not disk then
		BuildInfo.lastCheck = { state = "UNKNOWN (bad reply)", at = os.clock() }
		return "UNKNOWN (bad reply)", nil
	end
	local state = if disk == BuildInfo.stamp().hash then "CURRENT" else "STALE"
	BuildInfo.lastCheck = { state = state, disk = disk, at = os.clock() }
	return state, disk
end

function BuildInfo.announce(who: string)
	print(("[%s] %s"):format(who, BuildInfo.line()))
	if not RunService:IsStudio() then return end
	task.spawn(function()
		local state, disk = BuildInfo.checkDisk()
		if state == "STALE" then
			warn(("[%s] STALE BUILD: this Studio runs %s, the code on disk is %s. Resync (tools/resync.luau)."):format(
				who, BuildInfo.stamp().hash, tostring(disk)))
		else
			print(("[%s] build check: %s"):format(who, state))
		end
	end)
end

return BuildInfo
