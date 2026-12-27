-- lune run tools/emote_fk_check.luau
-- M1 (2026-10-05): THE DESK MOVES' poses (src/shared/EmotePoses.luau),
-- measured by forward kinematics on a standard R15 block rig in
-- UpperTorso space (shoulder joint (±1, 0.563, 0), upper arm 0.728 to the
-- elbow, forearm + hand 0.985, the arm's axis 0.5 outside the joint).
-- The chant's THUMP_IN is the reference: on NPC_Pitchman it was measured
-- 0.10 studs from the chest in Studio; here it lands on the chest front.
-- A catalog body differs; Dev/Tests/Monetization logs the real hands.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local CFrame, V = roblox.CFrame, roblox.Vector3

local env = setmetatable({
	game = { GetService = function() return { PreSimulation = { Connect = function() end } } end },
	CFrame = CFrame, task = require("@lune/task"),
}, { __index = _G })
local P = luau.load(fs.readFile("src/shared/EmotePoses.luau"), { debugName = "EmotePoses", environment = env })()

local function hand(side: string, pose: any): (any, any)
	local L = side == "L"
	local sx = if L then -1 else 1
	local sh = pose[if L then "LeftShoulder" else "RightShoulder"] or {}
	local el = pose[if L then "LeftElbow" else "RightElbow"] or {}
	local S = CFrame.new(sx, 0.563, 0) * P.rot(if L then "LeftShoulder" else "RightShoulder", false, sh)
	local elbow = V.new(sx * 0.5, -0.728, 0)
	local E = S * CFrame.new(elbow) * P.rot(if L then "LeftElbow" else "RightElbow", false, el)
	return E * V.new(0, -0.985, 0), S * elbow
end

local fails = 0
local function near(label, got, want, tol)
	local d = (got - want).Magnitude
	if d > tol then
		fails += 1
		print(("FAIL %s: (%.2f, %.2f, %.2f) is %.2f from (%.2f, %.2f, %.2f)"):format(label, got.X, got.Y, got.Z, d, want.X, want.Y, want.Z))
	else
		print(("ok   %s (%.2f studs)"):format(label, d))
	end
end
local function far(label, got, from, minD)
	local d = (got - from).Magnitude
	if d < minD then
		fails += 1
		print(("FAIL %s: %.2f studs, want at least %.2f"):format(label, d, minD))
	else
		print(("ok   %s (%.2f studs)"):format(label, d))
	end
end

local HEAD = V.new(0, 1.3, 0)
near("the chant's THUMP_IN fist on the chest (reference)", (hand("R", P.POSES.THUMP_IN)), V.new(0, 0.28, -0.55), 0.2)
near("SELL: the right hand at the right ear", (hand("R", P.POSES.PHONE_EAR)), V.new(0.62, 1.3, -0.05), 0.15)
far("SELL: the phone hand is not inside the head", (hand("R", P.POSES.PHONE_EAR)), HEAD, 0.55)
local sellL = hand("L", P.POSES.PHONE_SELL)
if sellL.Z < -0.6 and sellL.Y > -0.6 then print("ok   SELL: the free hand is out in front") else fails += 1 print("FAIL SELL: the free hand is not out in front") end
local r, l = hand("R", P.POSES.CLAP_SHUT), hand("L", P.POSES.CLAP_SHUT)
near("THE SLOW CLAP: palms together (0.32 apart = one hand width)", r - l, V.new(0.32, 0, 0), 0.12)
if r.Z < -0.8 then print("ok   THE SLOW CLAP: in front of the chest") else fails += 1 print("FAIL THE SLOW CLAP: not in front") end
local ro, lo = hand("R", P.POSES.CLAP_OPEN), hand("L", P.POSES.CLAP_OPEN)
if (ro - lo).Magnitude > 0.9 then print("ok   THE SLOW CLAP: open is a real gap") else fails += 1 print("FAIL THE SLOW CLAP: open too narrow") end
near("THE DESK LEAN: right hand behind the head", (hand("R", P.POSES.LEAN_A)), V.new(0.3, 1.55, 0.45), 0.2)
near("THE DESK LEAN: left hand behind the head", (hand("L", P.POSES.LEAN_A)), V.new(-0.3, 1.55, 0.45), 0.2)
far("THE DESK LEAN: hands not inside the head", (hand("R", P.POSES.LEAN_A)), HEAD, 0.5)
local g = hand("R", P.POSES.GUNS_AIM)
if g.Z < -1.4 and math.abs(g.Y - 0.56) < 0.5 then print("ok   FINGER GUNS: arms out in front at chest height") else fails += 1 print("FAIL FINGER GUNS: not pointing forward") end
local k = hand("R", P.POSES.GUNS_KICK)
if k.Y > g.Y + 0.2 then print("ok   FINGER GUNS: the kick lifts the hands") else fails += 1 print("FAIL FINGER GUNS: no kick") end
for _, id in ipairs(P.DESK_MOVES) do
	local def = P.EMOTES[id]
	if def and def.pass == "PASS_DESK_MOVES" and #def.steps > 0 then print("ok   " .. id .. " is a DESK MOVES emote") else fails += 1 print("FAIL " .. id) end
	for _, st in ipairs(def.steps) do
		if not P.POSES[st[1]] then fails += 1 print("FAIL " .. id .. " uses a missing pose " .. tostring(st[1])) end
	end
end
if P.passOf("CHEST_THUMP") == "PASS_CHANT" then print("ok   the chant's emotes still ask PASS_CHANT") else fails += 1 print("FAIL passOf") end

print(("\n%d failed"):format(fails))
process.exit(if fails > 0 then 1 else 0)
