--!strict
--[[
	CameraBeat — the one way a scripted camera beat borrows the player's
	camera and gives it back (client only). W3, the 2026-10-03 playtest.

	THE BUG IT FIXES. The owner: after THE ELEVATOR, and at the bell after
	THE GROUP PHOTO, "the camera stayed jammed on her". Measured in Studio
	(Client datamodel, character running in circles via Humanoid:Move):
	CameraType, CameraSubject, FieldOfView, WalkSpeed and AutoRotate all came
	back correctly — but the ANGLE did not. Every beat handed back
	CameraType = Custom and left the camera's CFrame where the shot ended,
	and Roblox's Classic camera resumes from the camera's current look
	vector. So the player inherited the shot's angle:

	    after the elevator  look.Y -0.68 (the lift shot's steep look down),
	                        Popper pulling the camera in under the ceiling /
	                        against the boss: image 2
	    after the photo     look.Y -0.05 (the photographer's eye-level lens),
	                        flat behind her at head height, pulled in against
	                        whatever is behind: image 3

	and the Classic camera never re-aims itself, so it stayed that way until
	she right-dragged — which reads as "stuck".

	THE RULE NOW. Every beat goes through take/release here:

	    CameraBeat.take(owner, maxSeconds?, onLost?) -> Camera?
	        nil when something that is not a beat already has the camera
	        Scriptable (the menu, the tutorial film, the dev preview) — the
	        beat then simply does not take it. The first taker snapshots the
	        camera: type, subject, FOV, and the player's own ANGLE and zoom
	        relative to the subject. Nested beats share the one snapshot.
	    CameraBeat.release(owner, behind?)
	        when the last owner lets go the camera gets back: a non-Scriptable
	        type, the CURRENT character's Humanoid as subject (a respawn or a
	        dead saved subject cannot strand it), the FOV, and the player's
	        own angle re-aimed at where the body is NOW (the beat may have
	        moved it), with the CFrame lock cleared. `behind`: the beat put
	        the body somewhere new (the lift doors), so the camera sits
	        behind them the way they face, at the player's own pitch.
	        `onLost` of every owner is called so a render step bound by the
	        beat is unbound too.
	    CameraBeat.held(owner?) -> boolean
	    CameraBeat.releaseAll(why)

	Bulletproofing: every take has a watchdog (maxSeconds, default 30); a
	respawn releases everything; release is idempotent and pcall-guarded.

	STUDIO PROBE. In Studio only, if ReplicatedStorage gets a RemoteFunction
	named BS_CameraProbe (the test suites make it), this answers it with the
	camera state and can drive the character (Humanoid:Move every frame) so a
	server test can start a beat WHILE the player is running and read the
	camera afterwards. It does nothing in a live game.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CameraBeat = {}

type Snapshot = {
	camType: Enum.CameraType,
	subject: Instance?,
	fov: number,
	look: Vector3,
	dist: number,
}

local player = Players.LocalPlayer
local owners: { [string]: { token: number, onLost: (() -> ())? } } = {}
local snap: Snapshot? = nil
local token = 0
local releases = 0
local lastRestore: { at: number, look: Vector3, why: string }? = nil

-- the player's own pitch, kept inside something a person would choose
local MIN_PITCH_Y, MAX_PITCH_Y = -0.62, 0.15
local DEFAULT_LOOK = Vector3.new(0, -0.32, -0.95).Unit
local DEFAULT_DIST = 12.5

local function humanoid(): Humanoid?
	local char = player and player.Character
	return char and char:FindFirstChildOfClass("Humanoid")
end

local function subjectPoint(cam: Camera): Vector3?
	local hum = humanoid()
	local char = player and player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		local off = if hum then hum.CameraOffset else Vector3.zero
		return root.Position + Vector3.new(0, 1.5, 0) + off
	end
	return nil
end

local function restore(why: string, behind: boolean?)
	local s = snap
	snap = nil
	local cam = Workspace.CurrentCamera
	if not cam then return end
	pcall(function()
		local camType = if s then s.camType else Enum.CameraType.Custom
		if camType == Enum.CameraType.Scriptable then camType = Enum.CameraType.Custom end
		cam.CameraType = camType
		-- the subject is the body as it is NOW: a respawn mid-beat, or a saved
		-- subject that has since died, must not strand the camera
		local hum = humanoid()
		local subject = if s then s.subject else nil
		local char = player and player.Character
		if not (subject and subject.Parent and char and (subject == hum or subject:IsDescendantOf(char))) then
			subject = hum
		end
		if subject then cam.CameraSubject = subject end
		cam.FieldOfView = if s then s.fov else 70
		-- the angle: the player's own, re-aimed at where the body is now
		local look = if s then s.look else DEFAULT_LOOK
		if look.Magnitude < 0.5 then look = DEFAULT_LOOK end
		local flat = Vector3.new(look.X, 0, look.Z)
		if behind then
			-- the beat moved the body (out of the lift doors): the old compass
			-- heading means nothing here, so sit behind them, the way they face
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then flat = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z) end
		end
		if flat.Magnitude < 0.05 then flat = Vector3.new(0, 0, -1) end
		local y = math.clamp(look.Y, MIN_PITCH_Y, MAX_PITCH_Y)
		local h = math.sqrt(1 - y * y)
		look = (flat.Unit * h + Vector3.new(0, y, 0)).Unit
		local dist = math.clamp(if s then s.dist else DEFAULT_DIST, 0.5, 40)
		local at = subjectPoint(cam)
		if at then
			cam.CFrame = CFrame.lookAt(at - look * dist, at)
			cam.Focus = CFrame.new(at)
		end
		lastRestore = { at = os.clock(), look = look, why = why }
		-- (verify pass, 2026-10-03) the server often puts the body back a
		-- moment AFTER the client let go (the photo: off the photo spot, 40+
		-- studs). The default camera follows on its next render step; a
		-- window that is not rendering (Studio behind another window) never
		-- runs it, and the camera was left at the old spot. For a second,
		-- carry the restored angle and zoom along with the body ourselves.
		local myRelease = releases + 1
		local t0 = os.clock()
		local conn: RBXScriptConnection? = nil
		conn = RunService.Heartbeat:Connect(function()
			local c = Workspace.CurrentCamera
			if os.clock() - t0 > 1.2 or releases ~= myRelease or next(owners) ~= nil
				or not c or c.CameraType == Enum.CameraType.Scriptable then
				if conn then conn:Disconnect() end
				return
			end
			local p = subjectPoint(c)
			if p and (c.Focus.Position - p).Magnitude > 2 then
				c.CFrame = CFrame.lookAt(p - look * dist, p)
				c.Focus = CFrame.new(p)
			end
		end)
	end)
	releases += 1
end

function CameraBeat.held(owner: string?): boolean
	if owner then return owners[owner] ~= nil end
	return next(owners) ~= nil
end

function CameraBeat.take(owner: string, maxSeconds: number?, onLost: (() -> ())?): Camera?
	local cam = Workspace.CurrentCamera
	if not cam or not player then return nil end
	if next(owners) == nil then
		-- something that is not a beat has it (menu, tutorial film, preview)
		if cam.CameraType == Enum.CameraType.Scriptable then return nil end
		-- the ANGLE is the camera's own look (reliable even if the body was
		-- just teleported and the camera has not caught up); the zoom is the
		-- camera's distance from its Focus, which the default camera keeps on
		-- the subject
		local dist = (cam.CFrame.Position - cam.Focus.Position).Magnitude
		snap = {
			camType = cam.CameraType,
			subject = cam.CameraSubject,
			fov = cam.FieldOfView,
			look = cam.CFrame.LookVector,
			dist = if dist > 0.3 and dist < 60 then dist else DEFAULT_DIST,
		}
	end
	local prev = owners[owner]
	token += 1
	local mine = token
	owners[owner] = { token = mine, onLost = onLost or (prev and prev.onLost) }
	cam.CameraType = Enum.CameraType.Scriptable
	task.delay(maxSeconds or 30, function()
		local o = owners[owner]
		if o and o.token == mine then
			warn("[CameraBeat] watchdog gave the camera back from " .. owner)
			CameraBeat.release(owner)
		end
	end)
	return cam
end

function CameraBeat.release(owner: string, behind: boolean?)
	local o = owners[owner]
	if not o then return end
	owners[owner] = nil
	if o.onLost then pcall(o.onLost) end
	if next(owners) == nil then restore(owner, behind) end
end

function CameraBeat.releaseAll(why: string)
	local list = {}
	for name, o in pairs(owners) do table.insert(list, o) end
	table.clear(owners)
	for _, o in ipairs(list) do
		if o.onLost then pcall(o.onLost) end
	end
	if snap or #list > 0 then restore(why) end
end

-- the heaviest walk / run / jump / fall / climb / swim track playing (Animate's)
local LOCO = { walk = true, run = true, jump = true, fall = true, climb = true, swim = true, swimidle = true }
local function playing(hum: Humanoid?): { AnimationTrack }
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	return if animator then animator:GetPlayingAnimationTracks() else {}
end
local function locoWeight(hum: Humanoid?): number
	local w = 0
	for _, tr in ipairs(playing(hum)) do
		local folder = tr.Animation and tr.Animation.Parent
		if folder and LOCO[folder.Name] then w = math.max(w, tr.WeightCurrent) end
	end
	return w
end
local function trackList(hum: Humanoid?): string
	local out = {}
	for _, tr in ipairs(playing(hum)) do
		local folder = tr.Animation and tr.Animation.Parent
		table.insert(out, ("%s/%s w%.2f s%.2f"):format(folder and folder.Name or "?", tr.Name, tr.WeightCurrent, tr.Speed))
	end
	return table.concat(out, ", ")
end

function CameraBeat.state(): { [string]: any }
	local cam = Workspace.CurrentCamera
	local char = player and player.Character
	local hum = humanoid()
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local names = {}
	for n in pairs(owners) do table.insert(names, n) end
	return {
		camType = cam and cam.CameraType.Name,
		subjectIsHumanoid = cam ~= nil and hum ~= nil and cam.CameraSubject == hum,
		fov = cam and cam.FieldOfView,
		lookY = cam and cam.CFrame.LookVector.Y,
		dist = if cam and root then (cam.CFrame.Position - root.Position).Magnitude else -1,
		walkSpeed = hum and hum.WalkSpeed,
		autoRotate = hum and hum.AutoRotate,
		anchored = root and root.Anchored,
		platformStand = hum and hum.PlatformStand,
		moving = hum and hum.MoveDirection.Magnitude > 0.1,
		owners = names,
		releases = releases,
		lastRestoreAgo = if lastRestore then os.clock() - lastRestore.at else -1,
		lastRestoreWhy = lastRestore and lastRestore.why,
		inMenu = player ~= nil and player:GetAttribute("BS_InMenu") == true,
		-- 2026-10-04 (still running after the bell): the body itself
		moveMag = hum and hum.MoveDirection.Magnitude,
		humState = hum and hum:GetState().Name,
		sit = hum ~= nil and hum.Sit and hum.SeatPart ~= nil,
		locoWeight = locoWeight(hum),
		tracks = trackList(hum),
		bodyHeld = player ~= nil and player:GetAttribute("BS_BodyHeld") == true,
		controlsOff = player ~= nil and player:GetAttribute("BS_ControlsOff") == true,
		animateRestarts = player and player:GetAttribute("BS_AnimateRestarts") or -1,
	}
end

-- ── lifecycle ──────────────────────────────────────────────────────────
if player and RunService:IsClient() then
	player.CharacterAdded:Connect(function()
		if next(owners) ~= nil or snap then
			-- the new body's Humanoid exists once CharacterAdded fires; give it a frame
			task.defer(CameraBeat.releaseAll, "respawn")
		end
	end)

	-- ── the Studio probe ───────────────────────────────────────────────
	if RunService:IsStudio() then
		local moveUntil = 0
		local moveBound = false
		-- (2026-10-17) the circle's turn rate, rad/s. 0.9 at WalkSpeed 16 is a 35-stud
		-- circle, which ran the Spectacle bell test into the lift and the north wall; a
		-- test can ask for a tighter one ({ seconds, turn })
		local moveTurn = 0.9
		local function bindMove()
			if moveBound then return end
			moveBound = true
			local seatOff: Humanoid? = nil
			local function step()
				local hum = humanoid()
				if os.clock() > moveUntil then
					if seatOff then
						pcall(function() (seatOff :: Humanoid):SetStateEnabled(Enum.HumanoidStateType.Seated, true) end)
						seatOff = nil
					end
					return
				end
				-- running in circles must not drop them into a desk chair
				if hum and seatOff ~= hum then
					pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Seated, false) end)
					seatOff = hum
				end
				-- the probe stands in for the player's keys, i.e. the
				-- ControlModule — which client/BodyHold switches off while
				-- a beat holds the body (2026-10-04); so does this
				if hum and player:GetAttribute("BS_BodyHeld") ~= true then
					local a = os.clock() * moveTurn
					hum:Move(Vector3.new(math.cos(a), 0, math.sin(a)), false)
				end
			end
			-- after the control script when the window renders; on Heartbeat too,
			-- because a Studio window driven through the MCP often does not
			-- render at all (no RenderStepped, no control script either)
			RunService:BindToRenderStep("BS_CameraProbeMove", Enum.RenderPriority.Last.Value, step)
			RunService.Heartbeat:Connect(step)
		end
		local function hook(rf: Instance)
			if not rf:IsA("RemoteFunction") then return end
			rf.OnClientInvoke = function(cmd: any, arg: any)
				if cmd == "move" then
					local secs = if typeof(arg) == "table" then arg.seconds else arg
					moveTurn = if typeof(arg) == "table" and tonumber(arg.turn) then tonumber(arg.turn) :: number else 0.9
					moveUntil = os.clock() + (tonumber(secs) or 5)
					bindMove()
					return true
				elseif cmd == "stop" then
					moveUntil = 0
					return true
				elseif cmd == "aim" then
					-- point the player's camera somewhere known (a test's "before")
					local cam = Workspace.CurrentCamera
					local at = cam and subjectPoint(cam)
					if cam and at and typeof(arg) == "Vector3" then
						cam.CFrame = CFrame.lookAt(at - arg.Unit * 12, at)
					end
					return true
				elseif cmd == "reset" then
					-- FLAKES (2026-10-22): TestRunner's reset between suites. Puts the
					-- client's leftovers back and SAYS what it had to fix: a beat still
					-- holding the camera, BSNoBounds left on, snapped tweens, a paycheck
					-- open or pending (UI/Payday.dismissAll); a PromptGate key still held
					-- is reported only.
					local fixed = {}
					moveUntil = 0
					local names = {}
					for n in pairs(owners) do table.insert(names, n) end
					if #names > 0 or snap then
						table.sort(names)
						table.insert(fixed, "camera held by " .. (if #names > 0 then table.concat(names, ",") else "a snap"))
						CameraBeat.releaseAll("test reset")
					end
					local cam = Workspace.CurrentCamera
					if cam and cam:GetAttribute("BSNoBounds") ~= nil then
						cam:SetAttribute("BSNoBounds", nil)
						table.insert(fixed, "BSNoBounds left on the camera")
					end
					if player:GetAttribute("BS_ProbeSnapTweens") ~= nil then
						player:SetAttribute("BS_ProbeSnapTweens", nil)
						table.insert(fixed, "snapped tweens left on (shared/TweenSnap)")
					end
					local ps = player:FindFirstChildOfClass("PlayerScripts")
					-- a paycheck from the last suite's run end, open or still pending
					local payMod = ps and ps:FindFirstChild("Payday", true)
					if payMod and payMod:IsA("ModuleScript") then
						local okP, Pay = pcall(require, payMod)
						if okP and Pay and Pay.dismissAll then
							local okD, dropped = pcall(Pay.dismissAll)
							if okD and typeof(dropped) == "table" then
								for _, d in ipairs(dropped) do table.insert(fixed, tostring(d)) end
							end
						end
					end
					local gateMod = ps and ps:FindFirstChild("PromptGate", true)
					if gateMod and gateMod:IsA("ModuleScript") then
						local okG, Gate = pcall(require, gateMod)
						if okG and Gate and Gate.keys then
							-- reported, not released: "menu" is held for as long as the
							-- menu is up (it is, at LOBBY), and the paycheck's key went
							-- with it above; anything else held here is a leak to look at
							for _, k in ipairs(Gate.keys()) do
								if not (k == "menu" and player:GetAttribute("BS_InMenu") == true) then
									table.insert(fixed, "PromptGate still held: " .. k .. " (not released)")
								end
							end
						end
					end
					return fixed
				end
				return CameraBeat.state()
			end
		end
		local existing = ReplicatedStorage:FindFirstChild("BS_CameraProbe")
		if existing then hook(existing) end
		ReplicatedStorage.ChildAdded:Connect(function(c)
			if c.Name == "BS_CameraProbe" then hook(c) end
		end)
	end
end

return CameraBeat
