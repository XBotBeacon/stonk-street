--!nonstrict
--[[
	Telemetry (S3, 2026-10-05) — the client half of Services/Analytics.

	Roblox only accepts AnalyticsService events from the server, so the client
	reports two things over the ClientTelemetry remote and the server decides
	(validates, rate-limits, dedupes, sends):

	  Telemetry.step("menu" | "tutorial_start")
	  Telemetry.tutorialStep(stepText)     -- "YOUR FIRST DAY  ·  3 / 7" -> 3
	  Telemetry.tutorialEnd(skipped)
	  Telemetry.error(message, trace, scriptName)   -- ErrorReport.client.luau

	Every call is pcall'd and fire-and-forget; nothing here can break a screen.
	Steps are sent once per session; errors are capped (distinct, per session
	and spaced) on this side too, so a loop that throws every frame costs one
	remote call, not sixty a second.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Telemetry = {}

local sentSteps: { [string]: boolean } = {}
local errSeen: { [string]: boolean } = {}
local errCount = 0
local lastErrAt = -math.huge
local ERR_MAX, ERR_GAP = 10, 3

local remote: RemoteEvent? = nil
local function fire(payload: any)
	task.spawn(function()
		pcall(function()
			if not remote then
				local folder = ReplicatedStorage:WaitForChild("Remotes", 10)
				local r = folder and folder:WaitForChild("ClientTelemetry", 10)
				if r and r:IsA("RemoteEvent") then remote = r end
			end
			if remote then (remote :: RemoteEvent):FireServer(payload) end
		end)
	end)
end

function Telemetry.step(name: string, n: number?, extra: any?)
	pcall(function()
		local key = name .. ":" .. tostring(n or "")
		if sentSteps[key] then return end
		sentSteps[key] = true
		local p = { kind = "step", step = name, n = n }
		if typeof(extra) == "table" then p.skipped = extra.skipped == true end
		fire(p)
	end)
end

function Telemetry.tutorialStep(stepText: any)
	pcall(function()
		if typeof(stepText) ~= "string" then return end
		local k = stepText:match("(%d+)%s*/%s*%d+")
		if k then Telemetry.step("tutorial", tonumber(k)) end
	end)
end

function Telemetry.tutorialEnd(skipped: any)
	Telemetry.step("tutorial_end", nil, { skipped = skipped == true })
end

function Telemetry.error(message: any, trace: any?, scriptName: any?)
	pcall(function()
		local msg = tostring(message or ""):sub(1, 300)
		if msg == "" or errSeen[msg] or errCount >= ERR_MAX then return end
		local now = os.clock()
		if now - lastErrAt < ERR_GAP then return end
		errSeen[msg] = true
		errCount += 1
		lastErrAt = now
		fire({
			kind = "error",
			message = msg,
			trace = if typeof(trace) == "string" then trace:sub(1, 400) else nil,
			script = if typeof(scriptName) == "string" then scriptName:sub(1, 120) else nil,
		})
	end)
end

return Telemetry
