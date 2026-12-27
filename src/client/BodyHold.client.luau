--!nonstrict
--[[
	BodyHold — a held body stops RUNNING (2026-10-04, "still running after
	the bell"). Client only, this player's own character.

	THE BUG. The owner: "I am still running for some reason when the things
	end." Measured in Studio (Client datamodel, the character running via
	Humanoid:Move, then THE GROUP PHOTO fired at the bell):

	    during the photo   root Anchored = true, Humanoid state Running,
	                       MoveDirection (0.02, 0, 1.00), RunAnim weight 1.00
	                       speed 1.02 — a statue frozen mid-stride for the
	                       whole settlement card

	Every beat that holds a body (the photo, the assemble shot, the lift, the
	arrest, the stunt platforms, the HR meeting, the fire drill, the menu)
	does it by anchoring the root and/or WalkSpeed 0. Nothing told THIS
	client. Its ControlModule kept feeding the Humanoid her keys, so
	MoveDirection stayed non-zero; and an anchored Humanoid stops stepping its
	state machine, so the default Animate never got the Running(0) that
	switches it to idle — the run track it had looped on, untouched, until
	the root was let go.

	THE RULE NOW. One watcher here, so no beat has to remember it. The body
	is HELD while (alive and) any of:
	    the root is Anchored
	    WalkSpeed is 0 (and not sitting: a seat does not set it, but a held
	        body may be put back in a chair)
	    PlatformStand (a ragdoll, a carried body)
	On the edge into HELD:
	    the ControlModule is disabled (it zeroes Humanoid:Move itself), Move
	    is zeroed and Jump cleared;
	    if any of Animate's own LOCOMOTION tracks (walk, run, jump, fall,
	    climb, swim) is still playing and the body is not limp
	    (PlatformStand — Animate already stops everything for that), every
	    track Animate loaded (except the engine's face "mood") fades out and
	    Animate is restarted: a fresh
	    Animate starts in idle (pose Standing), and that is the only way to
	    reset its notion of "currently playing walk" — merely stopping the
	    run track would leave it believing walk is still on, and it would
	    never replay it when she moves again (she would slide);
	    an anchored body caught mid-jump is put back in Running (standing).
	On the edge out of HELD the ControlModule is enabled again (only if it
	was this script that disabled it). Animate is already the fresh one, so
	the first step plays walk exactly as normal.
	Server poses (shared/PoseTag, Motor6D C0 turns) are not animation
	tracks of Animate and are never touched.

	For the Studio probe (shared/CameraBeat) the LocalPlayer carries local
	(non-replicating) attributes: BS_BodyHeld, BS_ControlsOff,
	BS_AnimateRestarts.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer

-- Animate's folders whose tracks mean "moving" (the ones that must not loop on a statue)
local LOCO = { walk = true, run = true, jump = true, fall = true, climb = true, swim = true, swimidle = true }

--[[
	The ControlModule. Two layouts exist: the classic one (PlayerScripts.
	PlayerModule, whose require returns an API with :GetControls()) and the
	2025 one this place runs (StarterPlayer.PlayerModule, loaded in place by
	its own PlayerScriptsLoader; PlayerModule has no public API, but its
	ControlModule child returns the singleton, with :Enable / :Disable —
	measured 2026-10-04: PlayerScripts holds only RbxCharacterSounds and
	Client). Either way the same :Disable(), which also calls Move(0).
]]
local controls: any = nil
local function getControls(): any
	if controls then return controls end
	local ps = player:FindFirstChildOfClass("PlayerScripts")
	local classic = ps and ps:FindFirstChild("PlayerModule")
	if classic and classic:IsA("ModuleScript") then
		local ok, c = pcall(function() return (require(classic) :: any):GetControls() end)
		if ok and c then controls = c return c end
	end
	local sp = game:GetService("StarterPlayer"):FindFirstChild("PlayerModule")
	local cm = sp and sp:FindFirstChild("ControlModule")
	if cm and cm:IsA("ModuleScript") then
		local ok, c = pcall(require, cm)
		if ok and type(c) == "table" and type(c.Disable) == "function" and type(c.Enable) == "function" then
			controls = c
		end
	end
	return controls
end

local held = false
local controlsOff = false
local restarts = 0
local heldChar: Model? = nil

local function setAttr(k: string, v: any)
	pcall(function() player:SetAttribute(k, v) end)
end

local function animateOf(char: Model): Instance?
	local a = char:FindFirstChild("Animate")
	if a and (a:IsA("LocalScript") or a:IsA("Script")) then return a end
	return nil
end

-- Animate's own tracks: { track, loco }
local function animateTracks(hum: Humanoid, animate: Instance): { any }
	local out = {}
	local animator = hum:FindFirstChildOfClass("Animator")
	if not animator then return out end
	for _, tr in ipairs(animator:GetPlayingAnimationTracks()) do
		local anim = tr.Animation
		if anim and anim:IsDescendantOf(animate) then
			local folder = anim.Parent
			table.insert(out, { track = tr, loco = folder ~= nil and LOCO[folder.Name] == true,
				mood = folder ~= nil and folder.Name == "mood" })
		end
	end
	return out
end

local function stopLocomotion(char: Model, hum: Humanoid)
	local animate = animateOf(char)
	if not animate then return end
	local list = animateTracks(hum, animate)
	local moving = false
	for _, e in ipairs(list) do
		if e.loco and e.track.WeightTarget > 0.01 then moving = true end
	end
	if not moving then return end
	for _, e in ipairs(list) do
		-- not the face: "mood" is played by the engine, not by Animate,
		-- and a restarted Animate would never put it back (measured)
		if not e.mood then pcall(function() e.track:Stop(0.15) end) end
	end
	local hadMood = false
	for _, e in ipairs(list) do
		if e.mood then hadMood = true end
	end
	-- a fresh Animate starts in idle and forgets it was running
	local s: any = animate
	s.Enabled = false
	task.defer(function()
		if s.Parent == char then s.Enabled = true end
	end)
	-- ...but a starting Animate also stops every track on the Animator,
	-- the engine's face "mood" with it, and nothing plays that again
	-- (measured: a blank face for the rest of the life). Put it back.
	if hadMood then
		task.delay(0.25, function()
			if s.Parent ~= char or not hum.Parent then return end
			local animator = hum:FindFirstChildOfClass("Animator")
			if not animator then return end
			for _, e in ipairs(animateTracks(hum, animate)) do
				if e.mood then return end
			end
			local folder = animate:FindFirstChild("mood")
			local anim = folder and folder:FindFirstChildOfClass("Animation")
			if not anim then return end
			pcall(function()
				local tr = animator:LoadAnimation(anim)
				tr.Priority = Enum.AnimationPriority.Idle
				tr.Looped = true
				tr:Play(0.2)
			end)
		end)
	end
	restarts += 1
	setAttr("BS_AnimateRestarts", restarts)
end

local function controlsSet(on: boolean)
	local c = getControls()
	if not c then return end
	if on then
		if controlsOff then
			pcall(function() c:Enable() end)
			controlsOff = false
		end
	else
		if not controlsOff then
			pcall(function() c:Disable() end)
			controlsOff = true
		end
	end
	setAttr("BS_ControlsOff", controlsOff)
end

local function isHeld(char: Model?, hum: Humanoid?, root: BasePart?): boolean
	if not char or not hum or not root or hum.Health <= 0 then return false end
	if root.Anchored or hum.PlatformStand then return true end
	if hum.WalkSpeed <= 0 and not hum.Sit then return true end
	return false
end

local function enter(char: Model, hum: Humanoid, root: BasePart)
	held = true
	heldChar = char
	setAttr("BS_BodyHeld", true)
	controlsSet(false)
	pcall(function() hum:Move(Vector3.zero, false) end)
	hum.Jump = false
	if not hum.PlatformStand then
		stopLocomotion(char, hum)
		if root.Anchored then
			local st = hum:GetState()
			if st == Enum.HumanoidStateType.Jumping or st == Enum.HumanoidStateType.Freefall
				or st == Enum.HumanoidStateType.Landed or st == Enum.HumanoidStateType.Climbing then
				pcall(function() hum:ChangeState(Enum.HumanoidStateType.Running) end)
			end
		end
	end
end

local function leave()
	held = false
	heldChar = nil
	setAttr("BS_BodyHeld", false)
	controlsSet(true)
end

RunService.Heartbeat:Connect(function()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local now = isHeld(char, hum, root)
	if held and heldChar ~= char then
		-- a respawn while held: the new body starts free
		leave()
	end
	if now and not held then
		enter(char :: Model, hum :: Humanoid, root :: BasePart)
	elseif not now and held then
		leave()
	elseif now and held and hum and not hum.PlatformStand then
		-- held: nothing feeds it a direction (a gamepad's last vector, a
		-- stray script), and a run track that comes back is put down again
		if hum.MoveDirection.Magnitude > 0.01 then
			pcall(function() hum:Move(Vector3.zero, false) end)
		end
		stopLocomotion(char :: Model, hum)
	end
end)

player.CharacterRemoving:Connect(function()
	if held then leave() end
end)

setAttr("BS_BodyHeld", false)
setAttr("BS_ControlsOff", false)
setAttr("BS_AnimateRestarts", 0)
