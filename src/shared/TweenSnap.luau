--!strict
--[[
	TweenSnap — FLAKES (2026-10-22). TweenService:Create, except while the Studio
	test probe asks for snapped tweens.

	Measured in Play with Studio's window covered (2026-10-22): RenderStepped 0/s,
	Heartbeat 60/s, and EVERY tween frozen at its start (a GUI frame's and a Part's
	Transparency both still 0.00 after 2 s of a 1 s tween, PlaybackState Playing).
	A hidden Studio (another window in front, as it is for most of a 45-minute run)
	therefore stalls anything that waits on Completed: the tutorial's film never got
	past its first fade, and UiCorners had to skip "the tutorial's cards".

	    TweenSnap.create(inst, info, props) -> Tween (or a finished stand-in)

	Normally exactly TweenService:Create. In Studio, with the LocalPlayer attribute
	BS_ProbeSnapTweens = true (set only by UI/CornerProbe's "snap" command, for a
	test), the goal is written at once and the stand-in is already Completed:
	Play/Pause/Cancel do nothing, Completed:Wait() returns at once, and
	Completed:Connect(fn) calls fn on the next resumption. Live servers never set it.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local TweenSnap = {}

local IS_STUDIO = RunService:IsStudio()

function TweenSnap.snapping(): boolean
	if not IS_STUDIO then return false end
	local lp = Players.LocalPlayer
	return lp ~= nil and lp:GetAttribute("BS_ProbeSnapTweens") == true
end

local function noop() end

local completed = {
	Wait = function(_self: any)
		return Enum.PlaybackState.Completed
	end,
	Connect = function(_self: any, fn: (Enum.PlaybackState) -> ())
		task.defer(fn, Enum.PlaybackState.Completed)
		return { Connected = false, Disconnect = noop }
	end,
	Once = function(_self: any, fn: (Enum.PlaybackState) -> ())
		task.defer(fn, Enum.PlaybackState.Completed)
		return { Connected = false, Disconnect = noop }
	end,
}

function TweenSnap.create(inst: Instance, info: TweenInfo, props: { [string]: any }): any
	if not TweenSnap.snapping() then
		return TweenService:Create(inst, info, props)
	end
	for k, v in pairs(props) do
		pcall(function() (inst :: any)[k] = v end)
	end
	return {
		Instance = inst,
		TweenInfo = info,
		PlaybackState = Enum.PlaybackState.Completed,
		Play = noop,
		Pause = noop,
		Cancel = noop,
		Destroy = noop,
		Completed = completed,
	}
end

return TweenSnap
