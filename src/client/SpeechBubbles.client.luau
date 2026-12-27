--!strict
--[[
	SpeechBubbles (client) — 2026-10-11. Runs Shared/SpeechBubble's client
	half: every NPC line bubble (tagged BS_SpeechBubble, built on the
	server) is fitted to its canvas and popped in / bumped / faded out HERE,
	on each client, because a server-side tween replicates as a stutter.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SpeechBubble = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SpeechBubble")) :: any
SpeechBubble.bindClient()
