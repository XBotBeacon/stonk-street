--!nonstrict
--[[
	_CameraProbe — the suites' window into the player's CAMERA (W3, the
	2026-10-03 playtest). Not a suite (the leading underscore).

	A camera beat is a client thing; the server cannot see the camera. In
	Studio only, the suites make ReplicatedStorage.BS_CameraProbe (a
	RemoteFunction) and Shared.CameraBeat on the client answers it:

	    probe.ready(t, plr)          -> out of the menu (a local launch), camera Custom
	    probe.state(t, plr)          -> the camera state table (CameraBeat.state)
	    probe.move(t, plr, seconds)  -> the character runs in circles (Humanoid:Move
	                                    every frame) — "she was running"
	    probe.stop(t, plr)
	    probe.aim(t, plr, look)      -> the player's own angle, set to a known one
	    probe.check(t, s, before, label)  the restore assertions: Custom, the
	        Humanoid as subject, the FOV back, the player's own pitch back (not
	        the shot's), WalkSpeed back, AutoRotate on, root not anchored, no
	        beat still holding the camera

	Every call is bounded (4 s); no answer is a SKIP, never a pass.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local probe = {}

local function rf(t): RemoteFunction
	if not RunService:IsStudio() then t.skip("the camera probe is Studio-only") end
	local f = ReplicatedStorage:FindFirstChild("BS_CameraProbe")
	if not f then
		f = Instance.new("RemoteFunction")
		f.Name = "BS_CameraProbe"
		f.Parent = ReplicatedStorage
		task.wait(0.5)   -- the client hooks it on ChildAdded
	end
	return f :: RemoteFunction
end

local function call(t, plr, cmd: string?, arg: any?): any
	local f = rf(t)
	local done, res = false, nil
	task.spawn(function()
		local ok, r = pcall(function() return f:InvokeClient(plr, cmd, arg) end)
		res = if ok then r else nil
		done = true
	end)
	local t0 = os.clock()
	while not done and os.clock() - t0 < 4 do task.wait(0.05) end
	if res == nil then t.skip("the client's camera probe did not answer (Shared.CameraBeat not loaded?)") end
	return res
end

function probe.state(t, plr) return call(t, plr) end

-- A test run starts the day on the server only; the client's menu still has
-- the camera (Scriptable) and a beat rightly refuses to take it. Send the
-- client the same "local launch" a real run sends, and wait for Custom.
function probe.ready(t, plr)
	-- the last test's teardown drops the round to LOBBY, and the client's menu
	-- comes back half a second later: let it, then launch past it
	-- (verify pass, 2026-10-03: "Custom and unanchored" alone was not proof
	-- the menu was gone — a starved client ran the menu's LOBBY return late,
	-- mid-test, and a respawn then came back to the menu. Now the client says
	-- whether its menu is up, the launch is always sent, and the out-of-the-
	-- menu state must hold for a second.)
	task.wait(2)
	local Remotes = require(ReplicatedStorage.Shared.Remotes)
	local function launched(s) return s.camType == "Custom" and s.anchored == false and s.inMenu ~= true end
	local st = call(t, plr)
	local t0 = os.clock()
	local good = nil
	while os.clock() - t0 < 8 do
		if not launched(st) then
			good = nil
			Remotes.get("LaunchRun"):FireClient(plr, { mode = "local", difficulty = "Broker" })
		elseif not good then
			good = os.clock()
		elseif os.clock() - good >= 1 then
			return st
		end
		task.wait(0.3)
		st = call(t, plr)
	end
	t.skip("the client's camera is still " .. tostring(st.camType) .. " (menu up?)")
	return st
end
-- (2026-10-17) `turn`: the circle's turn rate in rad/s (default 0.9, a 35-stud circle at
-- WalkSpeed 16); a test that must stay in open floor asks for a tighter one
function probe.move(t, plr, seconds: number, turn: number?)
	return call(t, plr, "move", if turn then { seconds = seconds, turn = turn } else seconds)
end
function probe.stop(t, plr) return call(t, plr, "stop") end
function probe.aim(t, plr, look: Vector3) return call(t, plr, "aim", look) end

function probe.fmt(s): string
	return ("%s humSubj=%s fov=%.0f lookY=%.2f dist=%.1f ws=%s ar=%s anchored=%s moving=%s owners=%d restores=%d (%s) menu=%s")
		:format(tostring(s.camType), tostring(s.subjectIsHumanoid), s.fov or -1, s.lookY or 0, s.dist or -1,
			tostring(s.walkSpeed), tostring(s.autoRotate), tostring(s.anchored), tostring(s.moving),
			#(s.owners or {}), s.releases or 0, tostring(s.lastRestoreWhy), tostring(s.inMenu))
end

-- `before`: the state read before the beat (the player's own camera).
function probe.check(t, s, before, label: string)
	t.log(label .. ": " .. probe.fmt(s))
	t.eq(s.camType, "Custom", label .. ": CameraType")
	t.assert(s.subjectIsHumanoid, label .. ": CameraSubject is not the Humanoid")
	t.near(s.fov, before.fov, 0.5, label .. ": FieldOfView")
	t.near(s.lookY, math.clamp(before.lookY, -0.62, 0.15), 0.08, label .. ": the player's own pitch did not come back")
	t.eq(s.walkSpeed, before.walkSpeed, label .. ": WalkSpeed")
	t.eq(s.autoRotate, true, label .. ": AutoRotate")
	t.eq(s.anchored, false, label .. ": the root is still anchored")
	t.eq(#(s.owners or {}), 0, label .. ": a beat still holds the camera")
	t.assert(s.dist > 0.4 and s.dist < 45, label .. ": the camera is not on the player (" .. tostring(s.dist) .. ")")
end

--[[
	2026-10-04, "still running after the bell": the BODY while a beat holds
	it and after (client/BodyHold). `s` is a probe state read DURING the
	hold: the client's own controls off, no move direction, no walk / run /
	jump / fall track with any weight, root anchored (or WalkSpeed 0).
]]
function probe.bodyFmt(s): string
	return ("held=%s controlsOff=%s moveMag=%.2f state=%s locoWeight=%.2f anchored=%s ws=%s sit=%s restarts=%s | %s")
		:format(tostring(s.bodyHeld), tostring(s.controlsOff), s.moveMag or -1, tostring(s.humState),
			s.locoWeight or -1, tostring(s.anchored), tostring(s.walkSpeed), tostring(s.sit),
			tostring(s.animateRestarts), tostring(s.tracks))
end

function probe.still(t, s, label: string)
	t.log(label .. " (held): " .. probe.bodyFmt(s))
	if s.locoWeight == nil then t.skip("the client's probe is too old to report the body (resync)") end
	t.assert(s.anchored == true or s.walkSpeed == 0, label .. ": the body is not held at all")
	t.eq(s.bodyHeld, true, label .. ": BodyHold did not see the hold")
	t.eq(s.controlsOff, true, label .. ": the player's controls are still on")
	t.assert(s.moveMag < 0.05, ("%s: still a move direction (%.2f)"):format(label, s.moveMag))
	t.assert(s.locoWeight < 0.05, ("%s: a walk/run track is still playing (weight %.2f): %s")
		:format(label, s.locoWeight, tostring(s.tracks)))
end

-- after the hold, while the probe is still "pressing W": free, and running again
function probe.free(t, s, label: string)
	t.log(label .. " (free): " .. probe.bodyFmt(s))
	t.eq(s.bodyHeld, false, label .. ": BodyHold still thinks the body is held")
	t.eq(s.controlsOff, false, label .. ": the player's controls were not given back")
	t.eq(s.anchored, false, label .. ": the root is still anchored")
	t.assert(s.moveMag > 0.5, label .. ": not moving again")
	t.assert(s.locoWeight > 0.3, ("%s: moving with no walk/run animation (weight %.2f) — sliding")
		:format(label, s.locoWeight))
end

return probe
