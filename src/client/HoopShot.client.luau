--!strict
--[[
	HoopShot — the basketball, the client half (2026-10-11; HOOP v2 2026-10-14).

	The owner: "a really, really cool cinematic thing on actually being able
	to shoot the basketball and to put it in the trajectory, and then if you
	score, it has a cool animation that shows how it was scored, like from
	how far away." The bonus "just provides better luck".

	HOOP v2 (2026-10-14; docs/BASKETBALL_REDESIGN_2026-10-14.md): "it
	doesn't even work as intended... look at how Basketball Zero does it...
	copy it". No camera aim, no physics ball, no dotted arc. The server
	still decides everything (Interactables section 4); this script:

	  1. THE METER. With the ball in hand, HOLD (click / R2 / the SHOOT key
	     on touch) and the meter fills ONCE over METER_TIME. A green band
	     (narrower the further out you stand) and a wider white "good" band
	     sit on it; let go in the green. Held to the end, it lets go by
	     itself (OVERHOLD), late. A release quicker than TAP_TIME is no shot.
	     The release flashes PERFECT (gold, the only gold) / GOOD / EARLY /
	     LATE over the meter. While charging, the body turns to the rim.
	  2. THE TARGET. The nearest rim in range that can be seen, picked
	     by Defs.hoopPick here only for the hint and the turn; the server
	     picks again and its pick is the one that counts. (2026-10-21) Past
	     MAX_RANGE it is a DEEP shot with a tiny window, up to DEEP_RANGE;
	     only past that: TOO FAR. Blocked: NO CLEAR LOOK AT THE RIM.
	  3. THE FLIGHT, for everyone. FX.HOOP_SHOT carries the outcome and a
	     seed; Defs.hoopArc turns them into the same scripted arc on every
	     machine: a swish, a rim-in, a rim-out, an airball, then a pass
	     back to the shooter's hands. A local anchored ball; the Tool's own
	     ball is hidden by the server while it flies.
	  4. THE MAKE. The rim's swish and the net kick come from the flight;
	     FX.HOOP_SCORE still brings the tape, the stamp (THREE-POINTER, 21
	     STUDS, + LUCK 52s), the toast for everyone else, and, only for a
	     long make and not every time (the server says `replay`), the slow
	     side replay of the arc through CameraBeat.

	Interact.client still plays the rim PING and the confetti on a make and
	still owns the streak board; it does not wire the ball's Activated.

	HOOP v3 (2026-10-15), the owner's next list:
	  * "the ball is not a basketball, it is an orange": every ball here
	    (over the head, in flight, a watcher's, the replay's ghost) is the
	    hoop's real ball mesh with its seams (ReplicatedStorage.BS_HoopBall,
	    published by the server), the sphere only as a fallback.
	  * "it has to leave the person": the server takes the Tool away on the
	    shot (off the body and out of the hotbar) and gives a fresh one back
	    after the pass; this script no longer hides a Tool that stays.
	  * "the text for scoring should be nicer": the stamp (THREE-POINTER /
	    21 STUDS / + LUCK / THE FLOOR IS LUCKY) is replaced by UI/ShotFX's
	    title card (SWISH / DEEP THREE, a rule, "37 STUDS · SWISH", one
	    LUCK chip), under HudQueue's centre slot.
	  * "more screen shake and some VFX to the net": the shooter's camera
	    jolts on a make (Config SHOT.SHAKE), and every machine sees the net
	    stretch and spring back, sparkles off the rim, a puff through the
	    net, and on a PERFECT or a deep three a gold glow round the rim.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Debris = game:GetService("Debris")
local CollectionService = game:GetService("CollectionService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Names = require(Shared.Names)
local Remotes = require(Shared.Remotes)
local Defs = require(Shared.InteractDefs)
local CameraBeat = require(Shared.CameraBeat)

local UIFolder = script.Parent:WaitForChild("UI")
local Theme = require(UIFolder:WaitForChild("Theme"))
local Sfx = require(UIFolder:WaitForChild("Sfx"))
local InputHints = require(UIFolder:WaitForChild("InputHints"))
local Screen = require(UIFolder:WaitForChild("Screen")) -- PHONE: probe emulation, touch
local ShotFX = require(UIFolder:WaitForChild("ShotFX")) -- HOOP v3 (2026-10-15): the callout, the shake, the sparkle
local ShotMeter = require(UIFolder:WaitForChild("ShotMeter")) -- PUTT (2026-10-15): the meter, shared with the desk putt
local HudQueue = require(UIFolder:WaitForChild("HudQueue")) -- (2026-10-22): the HUD's light-glass toast lane

local player = Players.LocalPlayer
local H = Config.INTERACT.HOOP :: any
local S = (H.SHOT or {}) :: any -- HOOP v2: Config.INTERACT.HOOP.SHOT (ConfigLate)
local C = Theme.C
local FX = Defs.FX
local ID = Defs.ID

local InteractRequest = Remotes.get("InteractRequest")
local InteractEffect = Remotes.get("InteractEffect")

local BALL_TOOL = "BBH_Basketball"
local FLYING = "BSHoopFlying" -- set by the server on the Tool while its ball is in the air
local BEAT = "hoopShot"
local ORANGE = Color3.fromRGB(230, 113, 35)   -- the ball (PropColors BBH_Ball); the fallback sphere's colour
-- HOOP v2: the meter's colours. Navy and white; green is the target; gold
-- is PERFECT's word and nothing else (the UI-taste rule: gold stays rare).
local GREEN = ShotMeter.GREEN       -- PUTT (2026-10-15): the same two greens, now in UI/ShotMeter
local GREEN_HI = ShotMeter.GREEN_HI
local GOLD = Theme.V8.GOLD
local GREY = Theme.V8.SOFT

local METER_TIME = S.METER_TIME or 0.85
local MAX_HOLD = METER_TIME + (S.OVERHOLD or 0.25)
local TAP_TIME = S.TAP_TIME or 0.12
local WINDUP = S.WINDUP or 0.18

local localFX = Instance.new("Folder")
localFX.Name = "BS_HoopShotFX"
localFX.Parent = Workspace

local function anchoredPart(name: string, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	if shape then p.Shape = shape end
	return p
end

local function heldBall(): Tool?
	local char = player.Character
	local t = char and char:FindFirstChild(BALL_TOOL)
	if t and t:IsA("Tool") then return t end
	return nil
end

-- the Tool's ball, hidden on THIS machine only (the server hides it for
-- everyone a round-trip later; this covers the gap between)
local function hideLocally(tool: Tool?, hidden: boolean)
	if not tool then return end
	for _, d in ipairs(tool:GetDescendants()) do
		if d:IsA("BasePart") then d.LocalTransparencyModifier = if hidden then 1 else 0 end
	end
end

-- distance-scaled volume for the non-positional Sfx (a clank across the
-- floor is quieter than one beside you)
local function volumeAt(at: Vector3): number
	local cam = Workspace.CurrentCamera
	if not cam then return 1 end
	return math.clamp(1 - (cam.CFrame.Position - at).Magnitude / 90, 0.15, 1)
end

-- ═══════════════════════════════════════════════════════════════════════
-- THE SCREEN: the meter + flash + hint, the shooter's stamp, everyone's toast.
-- Everything is sized and placed in Scale; the text boxes are Scale with a
-- size constraint so nothing reads under 13 px at 1393x841 or on a phone.
-- ═══════════════════════════════════════════════════════════════════════

local gui = Theme.screenGui("BS_HoopShot", 10)
gui.Parent = player:WaitForChild("PlayerGui")
-- PHONE (2026-10-11): one full-screen root, so a probe's BS_EmulateViewport
-- (UI/Screen) lays this out as on a phone; on a real screen it is the gui
local root = Theme.group(gui, "Root")
Screen.fitRoot(gui, root)
Screen.onChanged(gui, function() Screen.fitRoot(gui, root) end)

-- PUTT (2026-10-15): the meter, the flash, the hint, the touch key and their
-- fit moved verbatim into UI/ShotMeter (the desk putt uses the same meter);
-- these locals keep every line below reading as it did.
local scaledText, outline = ShotMeter.scaledText, ShotMeter.outline

-- ── the meter (HOOP v2; mocked in docs/mockups/hoop_v2/meter.html) ──
local Meter = ShotMeter.new(root)
local meter = Meter.frame
local goodBand = Meter.good
local greenBand = Meter.green
local cursor = Meter.cursor
-- the release flash over the meter: PERFECT / GOOD / EARLY / LATE / AIRBALL
local flash = Meter.flash
local hint = Meter.hint

--[[
	PHONE (2026-10-11): THE SHOOT KEY. On touch the charge was unreachable:
	Tool.Activated is a tap, and a thumb held on the world turns the camera.
	So while the ball is in hand on a touch screen there is a round SHOOT key
	bottom right, a fifth of the screen tall (78 px on a 390-tall phone),
	beside the jump button with a thumb's width between them: hold it
	to charge, let go to throw. HOOP v2: a tap on it is no shot, and a tap
	on the world never shoots on touch. Scale-sized and Scale-placed
	(ShotMeter.fit, PUTT 2026-10-15).
]]
local shootBtn = ShotMeter.actionKey(root, "SHOOT")

local function fitShootKey()
	ShotMeter.fit(gui, Meter, shootBtn)
end
fitShootKey()
Screen.onChanged(gui, fitShootKey)

local function hintText(): string
	if InputHints.isTouch() then return "HOLD SHOOT  ·  LET GO IN THE GREEN" end
	local key = if InputHints.isGamepad() then "R2" else "CLICK"
	return ("HOLD %s  ·  RELEASE IN THE GREEN"):format(key)
end

-- ── the shooter's make callout (HOOP v3, 2026-10-15) ──
-- The 10-11 stamp (THREE-POINTER / 21 STUDS / + LUCK 52s / THE FLOOR IS
-- LUCKY FOR 34s, four floating lines) is gone. UI/ShotFX draws the title
-- card: the word, a rule (gold only on a PERFECT or from DEEP THREE out), a
-- mono line, and ONE chip that holds the luck and the floor's window (the
-- floor's line was said nowhere else on the HUD, so it moved into the chip).
-- Mock: docs/mockups/hoop_v3/callout_*.png.

local function clock(seconds: number): string
	local s = math.max(0, math.floor(seconds + 0.5))
	if s < 60 then return ("%ds"):format(s) end
	return ("%d:%02d"):format(s // 60, s % 60)
end

local function luckChip(p: any): { any }
	local luck = tonumber(p.luck) or 0
	if luck > 0 then
		local chip = { { text = "LUCK", tone = "label" }, { text = "+" .. clock(luck), tone = "gold" } }
		local left = tonumber(p.luckLeft)
		if left and left > luck + 1 then
			table.insert(chip, { text = "·", tone = "dot" })
			table.insert(chip, { text = "FLOOR", tone = "label" })
			table.insert(chip, { text = clock(left), tone = "value" })
		end
		return chip
	end
	local why = p.noLuck
	if why == "layup" then
		return { { text = "NO LUCK", tone = "label" }, { text = "·", tone = "dot" },
			{ text = ("FROM %d+ STUDS"):format(H.LUCK_MIN_DIST or 8), tone = "label" } }
	elseif why == "offclock" then
		return { { text = "NO LUCK", tone = "label" }, { text = "·", tone = "dot" }, { text = "ONLY WHILE TRADING", tone = "label" } }
	elseif why == "cooldown" then
		return { { text = "LUCK COOLING", tone = "label" }, { text = "·", tone = "dot" }, { text = "TRY FURTHER OUT", tone = "label" } }
	end
	return {}
end

local GLOW_TIER = ((S.NET or {}) :: any).GLOW_TIER or 4

-- what the card says for a make: (title, sub, gold)
local function calloutWords(p: any): (string, string, boolean)
	local dist = math.floor((tonumber(p.dist) or 0) + 0.5)
	local tierIndex, tier = Defs.hoopTier(tonumber(p.dist) or 0)
	local how = if p.outcome == "RIM_IN" then "ROLLED IN" else "SWISH"
	local title, sub
	if tierIndex >= GLOW_TIER then
		title, sub = tier.label, ("%d STUDS · %s"):format(dist, how)
	else
		title = if p.outcome == "RIM_IN" then "ROLLS IN" else "SWISH"
		sub = ("%d STUDS · %s"):format(dist, tier.label)
	end
	return title, sub, (p.grade == "PERFECT" or tierIndex >= GLOW_TIER)
end

-- the shake for a make from `dist`, harder on a PERFECT (Config SHOT.SHAKE)
local function shakeFor(dist: number, perfect: boolean)
	local K = (S.SHAKE or {}) :: any
	local near, far = S.NEAR_DIST or 8, S.FAR_DIST or 40
	local u = math.clamp((dist - near) / math.max(far - near, 1), 0, 1)
	local mult = (1 + ((K.FAR_MULT or 2) - 1) * u) * (if perfect then (K.PERFECT or 1.35) else 1)
	local time = math.min((K.TIME or 0.22) + 0.1 * u, K.MAX_TIME or 0.32)
	ShotFX.shake((K.AMP or 0.09) * mult, (K.ROT or 0.6) * mult, time)
end

-- (the release flash; PUTT 2026-10-15: its token lives on the shared Meter)
local function hideFlash()
	ShotMeter.hideFlash(Meter)
end

local function showCallout(p: any)
	local title, sub, gold = calloutWords(p)
	hideFlash() -- the release's PERFECT / GOOD has had its moment
	ShotFX.callout(gui, root, { title = title, sub = sub, gold = gold, chip = luckChip(p) })
	Sfx.play("HOOP_STAMP")
end

-- ── everyone else's toast ──
local toast = Instance.new("Frame")
toast.Name = "Toast"
toast.AnchorPoint = Vector2.new(0.5, 0.5)
toast.Position = UDim2.fromScale(0.5, 0.235)
toast.Size = UDim2.fromScale(0.42, 0.075)
toast.BackgroundColor3 = C.BG
toast.BackgroundTransparency = 1
toast.BorderSizePixel = 0
toast.Visible = false
toast.Parent = root
do
	local cr = Instance.new("UICorner")
	cr.CornerRadius = UDim.new(0.3, 0)
	cr.Parent = toast
end
local toastStroke = Instance.new("UIStroke")
toastStroke.Color = C.EDGE
toastStroke.Thickness = 1
toastStroke.Transparency = 1
toastStroke.Parent = toast
local toastMain = scaledText(toast, "Main", UDim2.fromScale(0.5, 0.36), UDim2.fromScale(0.92, 0.46),
	Theme.FACE.BOLD, C.INK, 22, 14)
local toastSub = scaledText(toast, "Sub", UDim2.fromScale(0.5, 0.76), UDim2.fromScale(0.92, 0.3),
	Theme.FACE.MED, C.ACCENT, 16, 13)
local toastToken = 0

local function showToast(p: any)
	toastToken += 1
	local mine = toastToken
	local name = Names.upperForUser(if typeof(p.who) == "string" then p.who else "")
	if name == "" then name = "SOMEBODY" end
	local _, tier = Defs.hoopTier(tonumber(p.dist) or 0)
	toastMain.Text = ("%s %s FROM %d STUDS"):format(name, tier.say, math.floor((tonumber(p.dist) or 0) + 0.5))
	local luck = tonumber(p.luck) or 0
	-- (2026-10-22): on ONE HUD this rides the Alerts toast lane (light glass, navy
	-- words, a tone dot) like every other toast; the old pill is the fallback
	local line = toastMain.Text .. (if luck > 0 then ("  ·  THE FLOOR IS LUCKY + " .. clock(luck)) else "")
	if HudQueue.toast(line, 3.4, if luck > 0 then C.UP else nil) then
		toast.Visible = false
		return
	end
	toastSub.Text = if luck > 0 then ("THE FLOOR IS LUCKY  + " .. clock(luck)) else ""
	toastSub.Visible = luck > 0
	toast.Visible = true
	toast.BackgroundTransparency = 1
	toastStroke.Transparency = 1
	toastMain.TextTransparency = 1
	toastSub.TextTransparency = 1
	local tin = TweenInfo.new(0.18)
	TweenService:Create(toast, tin, { BackgroundTransparency = 0.15 }):Play()
	TweenService:Create(toastStroke, tin, { Transparency = 0.3 }):Play()
	TweenService:Create(toastMain, tin, { TextTransparency = 0 }):Play()
	TweenService:Create(toastSub, tin, { TextTransparency = 0 }):Play()
	task.delay(3.4, function()
		if toastToken ~= mine then return end
		local tout = TweenInfo.new(0.35)
		TweenService:Create(toast, tout, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(toastStroke, tout, { Transparency = 1 }):Play()
		TweenService:Create(toastMain, tout, { TextTransparency = 1 }):Play()
		TweenService:Create(toastSub, tout, { TextTransparency = 1 }):Play()
		task.delay(0.4, function()
			if toastToken == mine then toast.Visible = false end
		end)
	end)
end

-- ═══════════════════════════════════════════════════════════════════════
-- THE SHOT (HOOP v2, 2026-10-14): the target, the hold, the release
-- ═══════════════════════════════════════════════════════════════════════

-- every hoop's rim in the place (the server tags the hoop model HOOP)
local function rims(): { { rim: BasePart, model: Instance } }
	local out = {}
	for _, inst in ipairs(CollectionService:GetTagged(Defs.TAG)) do
		if inst:GetAttribute(Defs.ATTR_KIND) == ID.HOOP then
			local rim = inst:FindFirstChild("BBH_Rim", true)
			if rim and rim:IsA("BasePart") then table.insert(out, { rim = rim, model = inst }) end
		end
	end
	return out
end

local sightParams = RaycastParams.new()
sightParams.FilterType = Enum.RaycastFilterType.Exclude
sightParams.RespectCanCollide = true   -- the rim mesh, the net and the dressing are non-colliding on purpose
sightParams.IgnoreWater = true

local function feetOf(hrp: BasePart): Vector3
	local hum = hrp.Parent and hrp.Parent:FindFirstChildOfClass("Humanoid")
	local drop = hrp.Size.Y / 2 + (if hum then hum.HipHeight else 2)
	return hrp.Position - Vector3.new(0, drop, 0)
end

-- What a shot from here would go to: (rim part, horizontal studs) or (nil,
-- studs, "far" | "sight"). The same rule as the server (Defs.hoopPick and
-- a chest -> rim ray that ignores characters and the hoop itself); the
-- server's answer is the one that counts.
local target: { rim: BasePart?, dist: number, why: string? } = { rim = nil, dist = math.huge, why = "far" }
local lastTargetAt = 0
local function refreshTarget(hrp: BasePart)
	local list = rims()
	local pts: { Vector3 } = {}
	for i, r in ipairs(list) do pts[i] = r.rim.Position end
	local chest = hrp.Position + Vector3.new(0, 1.5, 0)
	local i, d, why = Defs.hoopPick(feetOf(hrp), pts, function(k: number): boolean
		local ex: { Instance } = { localFX, list[k].model }
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr.Character then table.insert(ex, plr.Character) end
		end
		for _, name in ipairs({ "BrokeStreet_Interact", "BrokeStreet_LocalFX" }) do
			local f = Workspace:FindFirstChild(name)
			if f then table.insert(ex, f) end
		end
		sightParams.FilterDescendantsInstances = ex
		local rp = list[k].rim.Position
		return Workspace:Raycast(chest, rp - chest, sightParams) == nil
	end)
	target.rim = if i then list[i].rim else nil
	target.dist = d
	target.why = why
end

local function whyText(why: string?): string
	if why == "sight" then return "NO CLEAR LOOK AT THE RIM" end
	return "TOO FAR"
end

local function frac(seconds: number): number
	return math.clamp(seconds / METER_TIME, 0, 1)
end

-- the bands for a shot from `dist` studs, placed on the meter
local function placeBands(dist: number)
	local centre = Defs.hoopGreenAt()
	local half = Defs.hoopGreenHalf(dist)
	local g = half * Defs.hoopGoodMult(dist) -- (2026-10-21): shrinks on a deep shot, as the server grades it
	ShotMeter.setBands(Meter, frac(centre - half), frac(centre + half), frac(centre - g), frac(centre + g))
end

local function setCursor(held: number)
	ShotMeter.setCursor(Meter, frac(held))
end

local function showFlash(text: string, colour: Color3, hold: number?)
	ShotMeter.showFlash(Meter, text, colour, hold)
end

local GRADE_COLOUR: { [string]: Color3 } = {
	PERFECT = GOLD,
	GOOD = Color3.fromRGB(255, 255, 255),
	EARLY = GREY,
	LATE = GREY,
}

-- a PERFECT release: the green band lights, the camera leans in a touch
local function perfectBeat()
	greenBand.BackgroundColor3 = GREEN_HI
	task.delay(0.45, function() greenBand.BackgroundColor3 = GREEN end)
	Sfx.play("HOOP_PERFECT")
	local cam = Workspace.CurrentCamera
	if cam and cam.CameraType ~= Enum.CameraType.Scriptable and not CameraBeat.held() then
		local base = cam.FieldOfView
		local punch = S.PERFECT_FOV or 4
		local t1 = TweenService:Create(cam, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { FieldOfView = base - punch })
		t1.Completed:Once(function()
			TweenService:Create(cam, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { FieldOfView = base }):Play()
		end)
		t1:Play()
	end
end

-- the shot this client just let go of (the shooter's ball leaves the hand
-- WINDUP after the release, not after the server's packet comes back); the
-- charge in progress is `charging`, below
local pending: { at: number, tool: Tool, ball: BasePart? }? = nil
-- HOOP v2 (2026-10-15): the meter stays up, its cursor frozen where you let
-- go, for FROZEN_T after a release (it used to vanish with the server's
-- packet, a frame later, so you never saw where in the band you released)
local FROZEN_T = 0.7
local frozen: { at: number, held: number }? = nil

local function request(act: string, held: number?)
	local payload: { [string]: any } = { kind = ID.HOOP, slot = 1, act = act }
	if held then payload.held = held end
	InteractRequest:FireServer(payload)
end

-- the body turns to the rim while charging (AutoRotate off, given back)
-- HOOP v2 (2026-10-15): the player's own AutoRotate is saved ONCE and given
-- back after the WINDUP (the ball leaves the hand facing the rim; before,
-- it was given back on release and the body swung to the camera mid-hop).
local savedRotate: boolean? = nil
local function faceRim(_c: any)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local rim = target.rim
	if not (hum and hrp and hrp:IsA("BasePart") and rim) or hum.SeatPart then return end
	if savedRotate == nil then
		savedRotate = hum.AutoRotate
		hum.AutoRotate = false
	end
	local p = hrp.Position
	local to = Vector3.new(rim.Position.X, p.Y, rim.Position.Z)
	if (to - p).Magnitude > 0.2 then hrp.CFrame = CFrame.lookAt(p, to) end
end

local charging: { t0: number, tool: Tool }? = nil
local function giveBackRotate(_c: any)
	if savedRotate == nil or charging then return end -- a new charge keeps it until its own release
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then hum.AutoRotate = savedRotate end
	savedRotate = nil
end

-- where the shooter's ball sits from the release until it leaves: over the
-- head (the server's `from` is the same point: feet + hip + 2.6, +0.5 out)
local function overHead(who: Player?): Vector3?
	local char = (who or player).Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not (hrp and hrp:IsA("BasePart")) then return nil end
	return hrp.Position + Vector3.new(0, 2.6, 0) + hrp.CFrame.LookVector * 0.5
end

local function startCharge(tool: Tool)
	if charging or pending or tool:GetAttribute(FLYING) then return end
	charging = { t0 = os.clock(), tool = tool }
	ShotFX.dismiss(root) -- HOOP v3: the last make's card makes way for the meter
	request("charge")
end

local function cancelCharge()
	local c = charging
	charging = nil
	if not c then return end
	giveBackRotate(c)
	request("cancel")
end

-- the over-the-head ball the shooter sees from the release until the
-- arc takes it (made in the flight section below)
local makeBall: () -> BasePart

local function release()
	local c = charging
	charging = nil
	if not c then return end
	local held = math.min(os.clock() - c.t0, MAX_HOLD)
	if held < TAP_TIME then
		giveBackRotate(c)
		request("cancel")
		return
	end
	if not target.rim then
		giveBackRotate(c)
		request("cancel")
		showFlash(whyText(target.why), GREY, 1.2)
		return
	end
	task.delay(WINDUP, giveBackRotate, c)
	request("shoot", held)
	frozen = { at = os.clock(), held = held }
	local grade = Defs.hoopGrade(held, target.dist)
	showFlash(grade, GRADE_COLOUR[grade] or GREY)
	if grade == "PERFECT" then perfectBeat() end
	setCursor(held)

	-- the hop, and the ball goes over the head. HOOP v2 (2026-10-15): the
	-- office's JumpHeight is 0, so ChangeState(Jumping) never left the
	-- floor; the hop is a push up (HOP_SPEED), and the body's sideways run
	-- is damped so the shot is a set shot, not a slide.
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if hum and hrp and hrp:IsA("BasePart") and not hum.SeatPart and hum.FloorMaterial ~= Enum.Material.Air then
		local v = hrp.AssemblyLinearVelocity
		hrp.AssemblyLinearVelocity = Vector3.new(v.X * 0.3, S.HOP_SPEED or 24, v.Z * 0.3)
	end
	hideLocally(c.tool, true) -- until the server takes the Tool away (HOOP v3)
	ShotFX.dismiss(root)      -- HOOP v3: a new shot clears the last make's card
	local ball = makeBall()
	local head = overHead()
	if head then ball.CFrame = CFrame.new(head) end
	pending = { at = os.clock(), tool = c.tool, ball = ball }
end

-- the server said no (HOOP_NOPE), or never answered: the ball is still yours
local function unpend()
	local p = pending
	pending = nil
	if not p then return end
	if p.ball then p.ball:Destroy() end
	hideLocally(p.tool, false)
end

local wired: { [Tool]: boolean } = {}
local function wireBall(tool: Tool)
	if wired[tool] then return end
	wired[tool] = true
	-- HOOP v2: on touch only the SHOOT key shoots (a tap on the world turned
	-- into a weak accidental shot); mouse and gamepad hold the Tool itself
	tool.Activated:Connect(function()
		if InputHints.isTouch() then return end
		startCharge(tool)
	end)
	tool.Deactivated:Connect(function()
		if charging and charging.tool == tool then release() end
	end)
	tool.Unequipped:Connect(function()
		if charging and charging.tool == tool then cancelCharge() end
	end)
	tool.Destroying:Connect(function()
		wired[tool] = nil
	end)
end

local function watch(container: Instance)
	for _, c in ipairs(container:GetChildren()) do
		if c:IsA("Tool") and c.Name == BALL_TOOL then wireBall(c) end
	end
	container.ChildAdded:Connect(function(c)
		if c:IsA("Tool") and c.Name == BALL_TOOL then wireBall(c) end
	end)
end
player.CharacterAdded:Connect(function(char)
	charging = nil
	pending = nil
	watch(char)
end)
if player.Character then watch(player.Character) end
player.ChildAdded:Connect(function(c)
	if c:IsA("Backpack") then watch(c) end
end)
do
	local bp = player:FindFirstChildOfClass("Backpack")
	if bp then watch(bp) end
end

-- PHONE: the SHOOT key. Press starts the charge; the SAME touch ending
-- (wherever the thumb slid to) throws, so a thumb that drifts off the key
-- still shoots instead of leaving the meter running.
local keyInput: InputObject? = nil
shootBtn.InputBegan:Connect(function(io: InputObject)
	local t = io.UserInputType
	if t ~= Enum.UserInputType.Touch and t ~= Enum.UserInputType.MouseButton1 then return end
	local tool = heldBall()
	if keyInput or not tool then return end
	keyInput = io
	startCharge(tool)
	shootBtn.BackgroundColor3 = C.FIELD
end)
UserInputService.InputEnded:Connect(function(io: InputObject)
	if io ~= keyInput then return end
	keyInput = nil
	shootBtn.BackgroundColor3 = C.PANEL
	if charging then release() end
end)

RunService.RenderStepped:Connect(function()
	local tool = heldBall()
	local flying = tool ~= nil and tool:GetAttribute(FLYING) == true
	shootBtn.Visible = tool ~= nil and InputHints.isTouch() and not flying and pending == nil
	if pending and os.clock() - pending.at > 2 then unpend() end -- no HOOP_SHOT came back
	if pending and pending.ball then
		-- HOOP v2 (2026-10-15): the ball rides the hop until the server's packet
		local head = overHead()
		if head then pending.ball.CFrame = CFrame.new(head) end
	end
	if not tool or flying then
		keyInput = nil
		if charging then cancelCharge() end
		local fz = frozen
		-- HOOP v3 (2026-10-15): the Tool is gone the moment the server takes
		-- the shot, so the frozen cursor no longer needs a Tool to show on
		if fz and os.clock() - fz.at < FROZEN_T then
			setCursor(fz.held)
			meter.Visible = true
			hint.Visible = false
			return
		end
		if meter.Visible or hint.Visible then
			meter.Visible = false
			hint.Visible = false
		end
		return
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") and (charging or os.clock() - lastTargetAt > 0.1) then
		lastTargetAt = os.clock()
		refreshTarget(hrp)
	end
	local c = charging
	if c then
		local held = os.clock() - c.t0
		setCursor(held)
		faceRim(c)
		-- held to the end: it lets go by itself, late
		if held >= MAX_HOLD then release() end
	elseif frozen and os.clock() - frozen.at < FROZEN_T then
		setCursor(frozen.held)
	elseif not pending then
		setCursor(0)
	end
	local inRange = target.rim ~= nil
	if inRange then placeBands(target.dist) end
	goodBand.Visible = inRange
	greenBand.Visible = inRange
	-- THE BAG opens over the middle of a short screen: the hint steps aside
	local bag = player:GetAttribute("BS_BagOpen") == true
	local justLet = frozen ~= nil and os.clock() - frozen.at < FROZEN_T
	-- HOOP v3 (2026-10-15): while the make's card is up the idle meter and
	-- the hint wait under it (the card sits where they are); a press shows
	-- them at once (and clears the card, in release)
	local card = ShotFX.calloutUp(root) and c == nil and not justLet
	meter.Visible = (not InputHints.isTouch() or c ~= nil or pending ~= nil or justLet) and not (bag and c == nil) and not card
	hint.Visible = not bag and not card
	if hint.Visible then
		if not inRange then
			hint.Text = whyText(target.why)
		elseif c then
			local _, tier = Defs.hoopTier(target.dist)
			hint.Text = ("%d STUDS  ·  %s"):format(math.floor(target.dist + 0.5), tier.label)
			-- (2026-10-21): past MAX_RANGE the shot happens, with a tiny window
			if Defs.hoopDeepK(target.dist) > 0 then
				hint.Text = ("%d STUDS  ·  DEEP  ·  TINY WINDOW"):format(math.floor(target.dist + 0.5))
			end
		else
			hint.Text = hintText()
		end
	end
end)

-- ═══════════════════════════════════════════════════════════════════════
-- THE MAKE: floor tape, swish, net kick (everyone)
-- ═══════════════════════════════════════════════════════════════════════

local function floorTape(origin: Vector3, rim: Vector3, dist: number, grow: number)
	local base = Vector3.new(rim.X, origin.Y, rim.Z)
	local span = base - origin
	local len = span.Magnitude
	if len < 1 then return end
	local folder = Instance.new("Folder")
	folder.Name = "HoopTape"
	folder.Parent = localFX
	Debris:AddItem(folder, grow + 4.5)

	local y = origin.Y + 0.06
	local from = Vector3.new(origin.X, y, origin.Z)
	local dirn = span.Unit
	local tape = anchoredPart("Tape")
	tape.Material = Enum.Material.Neon
	tape.Color = Color3.fromRGB(255, 255, 255)
	tape.Transparency = 0.25
	tape.Size = Vector3.new(0.18, 0.04, 0.05)
	tape.CFrame = CFrame.lookAt(from, from + dirn)
	tape.Parent = folder

	local spot = anchoredPart("Spot", Enum.PartType.Cylinder)
	spot.Material = Enum.Material.Neon
	spot.Color = ORANGE
	spot.Transparency = 0.2
	spot.Size = Vector3.new(0.05, 1.3, 1.3)
	spot.CFrame = CFrame.new(from) * CFrame.Angles(0, 0, math.rad(90))
	spot.Parent = folder

	-- the distance, at the middle, a fixed pixel size on screen (no
	-- zoom-scaling billboards)
	local mid = from + dirn * (len / 2) + Vector3.new(0, 0.9, 0)
	local holder = anchoredPart("Label")
	holder.Transparency = 1
	holder.Size = Vector3.one * 0.2
	holder.CFrame = CFrame.new(mid)
	holder.Parent = folder
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(150, 34)
	bb.MaxDistance = 90
	bb.LightInfluence = 0
	bb.Adornee = holder
	bb.Parent = holder
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.FontFace = Theme.FACE.BOLD
	t.TextSize = 22
	t.TextColor3 = C.INK
	t.Text = Theme.tracked(("%d STUDS"):format(math.floor(dist + 0.5)))
	t.TextTransparency = 1
	t.Parent = bb
	outline(t, 1.5, 0.2)

	-- the tape runs out from the shooter's spot to the hoop
	local t0 = os.clock()
	local conn: RBXScriptConnection? = nil
	conn = RunService.Heartbeat:Connect(function()
		if not tape.Parent then
			if conn then conn:Disconnect() end
			return
		end
		local a = math.clamp((os.clock() - t0) / math.max(grow, 0.05), 0, 1)
		local e = 1 - (1 - a) * (1 - a)
		local l = math.max(len * e, 0.05)
		tape.Size = Vector3.new(0.18, 0.04, l)
		tape.CFrame = CFrame.lookAt(from, from + dirn) * CFrame.new(0, 0, -l / 2)
		if a >= 1 then
			if conn then conn:Disconnect() end
			t.TextTransparency = 0
			task.delay(3, function()
				if not tape.Parent then return end
				local out = TweenInfo.new(0.8)
				TweenService:Create(tape, out, { Transparency = 1 }):Play()
				TweenService:Create(spot, out, { Transparency = 1 }):Play()
				TweenService:Create(t, out, { TextTransparency = 1 }):Play()
			end)
		end
	end)
end

local function swish(at: Vector3, big: boolean, gold: boolean?)
	local host = anchoredPart("Swish")
	host.Transparency = 1
	host.Size = Vector3.one * 0.2
	host.CFrame = CFrame.new(at - Vector3.new(0, 0.3, 0))
	host.Parent = localFX
	Debris:AddItem(host, 2.5)
	local att = Instance.new("Attachment")
	att.Parent = host
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255))
	e.LightEmission = 0.6
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.35, 0.7)
	e.Speed = NumberRange.new(4, 9)
	e.SpreadAngle = Vector2.new(35, 35)
	e.EmissionDirection = Enum.NormalId.Bottom
	e.Acceleration = Vector3.new(0, -12, 0)
	e.Rate = 0
	e.Parent = att
	e:Emit(if big then 28 else 14)
	Sfx.play("HOOP_SWISH")

	if big or gold then
		-- a ring that opens out of the rim for anything from three-point range
		local ring = anchoredPart("Ring", Enum.PartType.Cylinder)
		ring.Material = Enum.Material.Neon
		ring.Color = if gold then Color3.fromRGB(255, 200, 90) else Color3.fromRGB(255, 255, 255) -- HOOP v3: gold on the big ones
		ring.Transparency = 0.35
		ring.Size = Vector3.new(0.05, 1.8, 1.8)
		ring.CFrame = CFrame.new(at) * CFrame.Angles(0, 0, math.rad(90))
		ring.Parent = localFX
		Debris:AddItem(ring, 1)
		TweenService:Create(ring, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Size = Vector3.new(0.05, 7, 7), Transparency = 1 }):Play()
	end
end

-- The net kicks down and swings back. Only an ANCHORED net is moved (a
-- welded one would drag its assembly with it), always from the home CFrame
-- read the first time, and always put back exactly there.
-- HOOP v3 (2026-10-15), the owner: "add some VFX to the net so it is cooler
-- when scored". The net now STRETCHES down (its height grows by
-- NET.STRETCH and it narrows by NET.SQUEEZE, the top held at the rim) and
-- springs back over NET.TIME, as well as kicking. MeshPart.Size scales the
-- mesh; the home Size is read once and always put back.
local netHome: { [BasePart]: CFrame } = {}
local netSize: { [BasePart]: Vector3 } = {}
local netToken: { [BasePart]: number } = {}
local netPeak: { [BasePart]: { stretch: number, drop: number, at: number } } = {} -- probes: what it really did
local function kickNet(net: any, strength: number?)
	if typeof(net) ~= "Instance" or not net:IsA("BasePart") or not net.Anchored then return end
	local part = net :: BasePart
	local home = netHome[part]
	if not home then
		home = part.CFrame
		netHome[part] = home
		netSize[part] = part.Size
	end
	local h = home :: CFrame
	local size0 = netSize[part] or part.Size
	-- which of the net's own axes is up in the world (imported meshes carry
	-- baked rotations): that one stretches, the other two squeeze
	local upL = h:VectorToObjectSpace(Vector3.yAxis)
	local ax = if math.abs(upL.X) >= math.abs(upL.Y) and math.abs(upL.X) >= math.abs(upL.Z) then "X"
		elseif math.abs(upL.Y) >= math.abs(upL.Z) then "Y" else "Z"
	local tall = if ax == "X" then size0.X elseif ax == "Y" then size0.Y else size0.Z
	local N = (S.NET or {}) :: any
	local k = math.clamp(strength or 1, 0.3, 2)
	local stretchMax = (N.STRETCH or 0.38) * k
	local squeezeMax = (N.SQUEEZE or 0.12) * k
	local life = N.TIME or 0.42
	netToken[part] = (netToken[part] or 0) + 1
	local mine = netToken[part]
	netPeak[part] = { stretch = 0, drop = 0, at = os.clock() }
	local t0 = os.clock()
	local conn: RBXScriptConnection? = nil
	conn = RunService.Heartbeat:Connect(function()
		if netToken[part] ~= mine or not part.Parent then
			if conn then conn:Disconnect() end
			return
		end
		local t = os.clock() - t0
		if t >= math.max(life, 0.5) then
			part.Size = size0
			part.CFrame = h
			if conn then conn:Disconnect() end
			return
		end
		-- the stretch: in fast (a quarter wave over 0.06 s), then a damped
		-- spring back through rest over `life`
		local st
		if t < 0.06 then
			st = math.sin(t / 0.06 * math.pi / 2)
		else
			local u = (t - 0.06) / math.max(life - 0.06, 0.05)
			st = if u >= 1 then 0 else math.exp(-4.2 * u) * math.cos(u * math.pi * 2.6)
		end
		local grow = stretchMax * st
		local narrow = 1 - squeezeMax * math.max(st, 0)
		local sx = if ax == "X" then size0.X * (1 + grow) else size0.X * narrow
		local sy = if ax == "Y" then size0.Y * (1 + grow) else size0.Y * narrow
		local sz = if ax == "Z" then size0.Z * (1 + grow) else size0.Z * narrow
		part.Size = Vector3.new(sx, sy, sz)
		-- the top stays at the rim: the centre goes down by half the growth
		local down = tall * grow / 2
		local damp = math.exp(-6 * t)
		local sway = math.rad(4) * damp * math.sin(t * 22)
		part.CFrame = CFrame.new(0, -down, 0) * h * CFrame.Angles(sway, 0, sway * 0.6)
		local pk = netPeak[part]
		if pk and grow > pk.stretch then pk.stretch = grow; pk.drop = down end
	end)
end

-- the rim part of the hoop a shot went to (the nearest tagged rim)
local function rimNear(at: Vector3): BasePart?
	local best, bestD = nil, math.huge
	for _, r in ipairs(rims()) do
		local d = (r.rim.Position - at).Magnitude
		if d < bestD then best, bestD = r.rim, d end
	end
	return if bestD < 3 then best else nil
end

-- HOOP v3 (2026-10-15): the make at the net, for everyone: sparkles off the
-- rim (gold and more of them on a PERFECT or a deep three), a soft puff
-- down through the net, and on those big ones a gold glow round the rim
local NET_GOLD = Color3.fromRGB(255, 200, 90)
local function netFX(at: Vector3, p: any)
	local N = (S.NET or {}) :: any
	local tierIndex = Defs.hoopTier(tonumber(p.dist) or 0)
	local big = p.grade == "PERFECT" or tierIndex >= GLOW_TIER
	local ring = tonumber(p.ring) or 0.81
	ShotFX.sparkle(at + Vector3.new(0, 0.05, 0), {
		count = math.floor((N.SPARKS or 22) * (if big then 1.6 else 1) + 0.5),
		gold = big,
		radius = ring,
		dir = "down",
	})
	ShotFX.sparkle(at - Vector3.new(0, 0.7, 0), { puff = true, count = N.PUFF or 10, radius = ring * 0.6 })
	if big then ShotFX.glow(rimNear(at), NET_GOLD, N.GLOW_TIME or 0.6) end
	return big
end

-- ═══════════════════════════════════════════════════════════════════════
-- THE FLIGHT (HOOP v2, 2026-10-14): everyone, a local anchored ball on
-- the scripted arc (Defs.hoopArc), its tail, and the pass back
-- ═══════════════════════════════════════════════════════════════════════

local MAX_FLIGHTS = 8 -- local balls in the air at once on this machine

--[[
	HOOP v3 (2026-10-15), the owner: "the ball is not a basketball, it is an
	orange". The ball every machine flies is the hoop's own: the server
	publishes ReplicatedStorage.BS_HoopBall (BBH_Ball, the orange body, with
	BBH_BallSeams, the black lines, welded inside it). Its root "Ball" is
	anchored and moved by CFrame; the seams ride the weld. Fallbacks: the
	hoop model's own BBH_Ball (+ seams), then a plain orange sphere.
]]
local function ballSource(): BasePart?
	local m = ReplicatedStorage:FindFirstChild("BS_HoopBall")
	local b = m and m:FindFirstChild("Ball")
	if b and b:IsA("BasePart") then return b end
	return nil
end

makeBall = function(): BasePart
	local b: BasePart
	local src = ballSource()
	local okC, copy = false, nil
	if src then okC, copy = pcall(function() return src:Clone() end) end
	if okC and copy then
		b = copy :: BasePart
	else
		-- the hoop on the floor: its decorative ball and seams
		local body, seams = nil, nil
		for _, r in ipairs(rims()) do
			local x = r.model:FindFirstChild("BBH_Ball", true)
			local y = r.model:FindFirstChild("BBH_BallSeams", true)
			if x and x:IsA("BasePart") then body = x; seams = if y and y:IsA("BasePart") then y else nil break end
		end
		if body then
			b = (body :: BasePart):Clone()
			for _, d in ipairs(b:GetChildren()) do d:Destroy() end
			if seams then
				local sc = (seams :: BasePart):Clone()
				for _, d in ipairs(sc:GetChildren()) do d:Destroy() end
				sc.Name = "Seams"
				sc.Anchored = false
				sc.CanCollide = false
				sc.CanQuery = false
				sc.CanTouch = false
				sc.Massless = true
				sc.CFrame = b.CFrame * (body :: BasePart).CFrame:ToObjectSpace((seams :: BasePart).CFrame)
				local w = Instance.new("WeldConstraint")
				w.Part0 = b
				w.Part1 = sc
				w.Parent = sc
				sc.Parent = b
			end
		else
			b = anchoredPart("HoopBall", Enum.PartType.Ball)
			b.Size = Vector3.one * (Defs.SIZE.BALL or 0.84)
			b.Color = ORANGE
			b.Material = Enum.Material.SmoothPlastic
		end
	end
	b.Name = "HoopBall"
	b.Anchored = true
	b.CanCollide = false
	b.CanQuery = false
	b.CanTouch = false
	b.CastShadow = true
	b.Transparency = 0
	b.LocalTransparencyModifier = 0
	for _, d in ipairs(b:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Transparency = 0
		end
	end
	b.Parent = localFX
	return b
end

type Flight = {
	p: any,
	arc: any,
	ball: BasePart,
	t0: number,          -- os.clock() the ball leaves the hand
	fired: number,       -- events played so far
	mine: boolean,
	big: boolean,
	tool: Tool?,
	backFrom: Vector3?,  -- the pass back's start (the arc's rest)
	blend: Vector3?,     -- HOOP v2 (2026-10-15): the shooter's real ball -> the arc's start, eased out over BLEND_T
}
local flights: { Flight } = {}
-- the arcs this machine flew, by seed, for the slow replay (the shooter's)
local flown: { [number]: { arc: any, at: number } } = {}

local function endFlight(f: Flight)
	f.ball:Destroy()
	if f.mine then hideLocally(f.tool, false) end
end

local function shooterHand(who: string): Vector3?
	local plr = Players:FindFirstChild(who)
	local char = plr and (plr :: Player).Character
	if not char then return nil end
	local hand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
	if hand and hand:IsA("BasePart") then return hand.Position end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then return hrp.Position + hrp.CFrame.LookVector * 1 end
	return nil
end

local function playEvent(f: Flight, kind: string, at: Vector3)
	if kind == "swish" then
		local gold = netFX(at, f.p)  -- HOOP v3 (2026-10-15): sparkles, puff, the gold glow
		swish(at, f.big, gold)       -- the drops, the ring past three-point range, HOOP_SWISH
		kickNet(f.p.net, if gold then 1.25 else 1)
	elseif kind == "rim" then
		Sfx.play("HOOP_CLANK", volumeAt(at))
	elseif kind == "board" then
		Sfx.play("HOOP_BOARD", volumeAt(at))
	elseif kind == "bounce" then
		Sfx.play("HOOP_BOUNCE", volumeAt(at))
	end
end

local function onShot(p: any)
	for _, k in ipairs({ "from", "rim" }) do
		if typeof(p[k]) ~= "Vector3" then return end
	end
	local seed = tonumber(p.seed) or 0
	local arc = Defs.hoopArc(p.from, p.rim, tostring(p.outcome), tostring(p.side), seed, {
		ceilingY = tonumber(p.ceilingY),
		floorY = tonumber(p.floorY),
		outward = p.outward,
		ring = tonumber(p.ring),   -- HOOP v2 (2026-10-15): the server's measured ring and board
		tube = tonumber(p.tube),
		board = tonumber(p.board),
	})
	local mine = p.who == player.Name
	local windup = tonumber(p.windup) or WINDUP
	local delay = windup
	local ball: BasePart? = nil
	local tool: Tool? = nil
	if mine and pending then
		-- the shooter's own ball is already over the head: it leaves WINDUP
		-- after the RELEASE (the server's packet took a round-trip of that)
		delay = math.max(0, pending.at + windup - os.clock())
		ball = pending.ball
		tool = pending.tool
		pending = nil
	end
	if not ball then
		local fresh = makeBall()
		fresh.CFrame = CFrame.new(p.from)
		ball = fresh
	end
	local tierIndex = Defs.hoopTier(tonumber(p.dist) or 0)
	local f: Flight = {
		p = p,
		arc = arc,
		ball = ball :: BasePart,
		t0 = os.clock() + delay,
		fired = 0,
		mine = mine,
		big = tierIndex >= 3,
		tool = tool,
	}
	table.insert(flights, f)
	while #flights > MAX_FLIGHTS do
		endFlight(table.remove(flights, 1) :: Flight)
	end
	if mine then
		flown[seed] = { arc = arc, at = os.clock() }
		for k, v in pairs(flown) do
			if os.clock() - v.at > 30 then flown[k] = nil end
		end
	end
	-- the shooter hears about an airball in words; everyone sees it
	if mine and p.outcome == "AIRBALL" then
		task.delay(delay + arc.flight, function() showFlash("AIRBALL", GREY, 1.1) end)
	end
end

RunService.Heartbeat:Connect(function()
	if #flights == 0 then return end
	local now = os.clock()
	local back = S.RETURN_TIME or 0.6
	for i = #flights, 1, -1 do
		local f = flights[i]
		local t = now - f.t0
		local arc = f.arc
		if not f.ball.Parent then
			table.remove(flights, i)
			if f.mine then hideLocally(f.tool, false) end
			continue
		end
		if t < 0 then
			-- over the head, waiting for the hop's top (riding the hop; on
			-- everyone's screen, so a watcher sees it leave the shooter's hands)
			local shooter = Players:FindFirstChild(tostring(f.p.who))
			local head = overHead(if shooter and shooter:IsA("Player") then shooter else nil)
			if head and (f.mine or shooter) then f.ball.CFrame = CFrame.new(head) end
			continue
		end
		if t <= arc.total then
			local pos = arc.at(t)
			-- HOOP v2 (2026-10-15): the ball leaves from where it really is (the
			-- hop, a step) and eases onto the shared arc, no pop
			if not f.blend then
				local off = f.ball.Position - arc.at(0)
				f.blend = if off.Magnitude < 6 then off else Vector3.zero
			end
			local bt = S.BLEND_T or 0.15
			if f.blend and t < bt then
				local k = 1 - t / bt
				pos += (f.blend :: Vector3) * (k * k * (3 - 2 * k))
			end
			local spin = CFrame.Angles(-t * 9, 0, 0)
			f.ball.CFrame = CFrame.new(pos) * spin
			while f.fired < #arc.events and arc.events[f.fired + 1].t <= t do
				f.fired += 1
				local e = arc.events[f.fired]
				playEvent(f, e.kind, e.at)
			end
			continue
		end
		-- THE RETURN: a pass from where it stopped back to the shooter's hand
		local u = (t - arc.total) / math.max(back, 0.05)
		local hand = shooterHand(tostring(f.p.who))
		if u >= 1 or not hand then
			table.remove(flights, i)
			endFlight(f)
			continue
		end
		local from = arc.rest
		local to = hand :: Vector3
		local pos = from:Lerp(to, u) + Vector3.new(0, 4 * (S.RETURN_APEX or 2.5) * u * (1 - u), 0)
		f.ball.CFrame = CFrame.new(pos) * CFrame.Angles(-(arc.total + u) * 9, 0, 0)
	end
end)

-- ═══════════════════════════════════════════════════════════════════════
-- THE MAKE: the shooter's replay
-- ═══════════════════════════════════════════════════════════════════════

local replay: { done: boolean, finish: (boolean?) -> () }? = nil

local function canTakeCamera(): boolean
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return false end
	if hum.SeatPart ~= nil then return false end           -- at a desk / the terminal / a chair
	if player:GetAttribute("BSBulletTime") == true then return false end
	if CameraBeat.held() then return false end               -- another beat has it
	local cam = Workspace.CurrentCamera
	if not cam or cam.CameraType == Enum.CameraType.Scriptable then return false end
	return true
end

local function pathAt(path: { Vector3 }, u: number): Vector3
	local n = #path
	local x = math.clamp(u, 0, 1) * (n - 1) + 1
	local i = math.clamp(math.floor(x), 1, n - 1)
	return path[i]:Lerp(path[i + 1], x - i)
end

-- Somewhere beside the flight to watch it from, inside the room: cast from
-- the middle of the shot out to the wanted spot and stop short of anything
-- solid. Both sides are tried; the roomier one wins, the camera's own side
-- breaking a tie.
local function camSpot(mid: Vector3, side: Vector3, back: Vector3, want: number, exclude: { Instance }): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude
	params.RespectCanCollide = false
	params.IgnoreWater = true
	local best, bestRoom = mid + side * 4, -1
	for _, sgn in ipairs({ 1, -1 }) do
		local target = mid + side * (want * sgn) + back + Vector3.new(0, 2.5, 0)
		local dir = target - mid
		local hit = Workspace:Raycast(mid, dir, params)
		local spot = target
		if hit then spot = hit.Position - dir.Unit * 0.9 end
		local room = (spot - mid).Magnitude
		if room > bestRoom + 1.5 then best, bestRoom = spot, room end
	end
	return best
end

-- HOOP v3 (2026-10-15): onLanded(skipped): `skipped` when the replay never
-- took the camera (the flight's own swish already played the net's VFX)
local function playReplay(p: any, onLanded: (boolean?) -> ())
	local path: { Vector3 } = {}
	if typeof(p.path) == "table" then
		for _, v in ipairs(p.path) do
			if typeof(v) == "Vector3" then table.insert(path, v) end
		end
	end
	local rim = p.at :: Vector3
	if #path < 3 or not canTakeCamera() then
		onLanded(true)
		return
	end
	if replay then replay.finish(true) end

	local flight = math.clamp(tonumber(p.flight) or 1, 0.2, 4)
	local dur = math.clamp(flight * (H.CINE_SLOWMO or 1.7), H.CINE_MIN_TIME or 1, H.CINE_MAX_TIME or 1.8)
	local hold = H.CINE_HOLD or 0.35

	-- geometry of the shot
	local a = path[1]
	local flat = Vector3.new(rim.X - a.X, 0, rim.Z - a.Z)
	local span = flat.Magnitude
	local fwd = if span > 0.5 then flat.Unit else (if typeof(p.outward) == "Vector3" then -(p.outward :: Vector3) else Vector3.zAxis)
	local side = fwd:Cross(Vector3.yAxis)
	if side.Magnitude < 0.05 then side = Vector3.xAxis end
	side = side.Unit
	local apex = a
	for _, v in ipairs(path) do
		if v.Y > apex.Y then apex = v end
	end
	local mid = Vector3.new((a.X + rim.X) / 2, (math.max(a.Y, rim.Y) + apex.Y) / 2, (a.Z + rim.Z) / 2)

	local exclude: { Instance } = { localFX }
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr.Character then table.insert(exclude, plr.Character) end
	end
	local interact = Workspace:FindFirstChild("BrokeStreet_Interact")
	if interact then table.insert(exclude, interact) end
	local lfx = Workspace:FindFirstChild("BrokeStreet_LocalFX")
	if lfx then table.insert(exclude, lfx) end
	-- try the side the player's camera is already on first (less of a swing)
	local nowCam = Workspace.CurrentCamera
	if nowCam and (nowCam.CFrame.Position - mid):Dot(side) < 0 then side = -side end
	local want = math.clamp(span * 0.6 + 6, 8, 28)
	local camFrom = camSpot(mid, side, -fwd * (span * 0.12), want, exclude)
	-- the push: a third of the way from the side spot toward the rim's front
	local camTo = camFrom:Lerp(rim - fwd * 4 + Vector3.new(0, 1.2, 0), 0.35)

	-- the ghost: the shot's own scripted path (HOOP v2), slowed, with a trail
	local ghost = makeBall() -- HOOP v3 (2026-10-15): the real ball, not an orange
	ghost.Name = "HoopGhost"
	ghost.CFrame = CFrame.new(a)
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.28, 0)
	a0.Parent = ghost
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -0.28, 0)
	a1.Parent = ghost
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 0.45
	trail.LightEmission = 0.5
	trail.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), ORANGE)
	trail.Transparency = NumberSequence.new(0.2, 1)
	trail.FaceCamera = true
	trail.Parent = ghost

	local state = { done = false, finish = function(_: boolean?) end }
	local landed = false
	local diedConn: RBXScriptConnection? = nil
	local function finish(_quiet: boolean?)
		if state.done then return end
		state.done = true
		pcall(function() RunService:UnbindFromRenderStep("BS_HoopReplay") end)
		if diedConn then diedConn:Disconnect() end
		ghost:Destroy()
		CameraBeat.release(BEAT)
		if replay == state then replay = nil end
		if not landed then
			landed = true
			onLanded()
		end
	end
	state.finish = finish
	replay = state

	local cam = CameraBeat.take(BEAT, dur + hold + 2, function() finish(true) end)
	if not cam then
		ghost:Destroy()
		replay = nil
		onLanded(true)
		return
	end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then diedConn = hum.Died:Connect(function() finish(true) end) end
	local baseFov = cam.FieldOfView

	local t0 = os.clock()
	RunService:BindToRenderStep("BS_HoopReplay", Enum.RenderPriority.Camera.Value + 5, function()
		if state.done then return end
		local c = Workspace.CurrentCamera
		if not c or not player.Character or player:GetAttribute("BSBulletTime") == true then
			finish(true)
			return
		end
		local t = os.clock() - t0
		local u = math.clamp(t / dur, 0, 1)
		-- the samples are evenly spaced in time, so the arc's hang at the
		-- top and its drop into the net come through as they flew
		local ballAt = pathAt(path, u)
		ghost.CFrame = CFrame.new(ballAt)
		if u >= 1 and not landed then
			landed = true
			onLanded()
		end
		local k = math.clamp(t / (dur + hold), 0, 1)
		local ke = k * k * (3 - 2 * k)
		local camPos = camFrom:Lerp(camTo, ke)
		local look = ballAt:Lerp(rim, 0.3 + 0.5 * ke)
		c.CameraType = Enum.CameraType.Scriptable
		c.CFrame = CFrame.lookAt(camPos, look)
		c.Focus = CFrame.new(look)
		c.FieldOfView = baseFov - 12 * ke
		if t >= dur + hold then finish() end
	end)
end

-- ═══════════════════════════════════════════════════════════════════════
-- THE PACKETS
-- ═══════════════════════════════════════════════════════════════════════

-- HOOP v2: the slow replay re-flies THIS shot's scripted arc (the one this
-- machine already drew), from the hand to just through the net
local function replayPath(seed: number): { Vector3 }?
	local rec = flown[seed]
	if not rec or not rec.arc.through then return nil end
	local arc = rec.arc
	local stop = (arc.through :: number) + (S.SWISH_DROP_T or 0.22) * 0.6
	local path: { Vector3 } = {}
	for i = 0, 40 do
		table.insert(path, arc.at(stop * i / 40))
	end
	return path
end

local function onScore(p: any)
	local rim = p.at
	if typeof(rim) ~= "Vector3" then return end
	local dist = tonumber(p.dist) or 0
	local tierIndex = Defs.hoopTier(dist)
	local mine = p.who == player.Name
	local far = dist >= (H.CINE_MIN_DIST or 8)
	-- the swish and the net kick already happened on the flight (HOOP_SHOT);
	-- this packet is the make's paperwork: tape, stamp, toast, the replay
	local path = if mine and p.replay == true then replayPath(tonumber(p.seed) or 0) else nil

	if typeof(p.origin) == "Vector3" and far then
		local grow = if path then math.clamp((tonumber(p.flight) or 1) * (H.CINE_SLOWMO or 1.7), 0.5, 1.8) else 0.5
		floorTape(p.origin, rim, dist, grow)
	end

	local perfect = p.grade == "PERFECT"
	if path then
		p.path = path
		playReplay(p, function(skipped: boolean?)
			if not skipped then
				local gold = netFX(rim, p)
				swish(rim, tierIndex >= 3, gold)
				kickNet(p.net, if gold then 1.25 else 1)
			end
			shakeFor(dist, perfect)
			showCallout(p)
		end)
	else
		if mine then
			shakeFor(dist, perfect) -- HOOP v3 (2026-10-15): the shooter's jolt
			showCallout(p)
		end
		if not mine and far then showToast(p) end
	end
end

InteractEffect.OnClientEvent:Connect(function(payload)
	if typeof(payload) ~= "table" then return end
	local fx = payload.fx
	if fx == FX.HOOP_SHOT then
		local ok, err = pcall(onShot, payload)
		if not ok then warn("[HoopShot] shot fx: " .. tostring(err)) end
	elseif fx == FX.HOOP_NOPE then
		unpend()
		showFlash(whyText(payload.why), GREY, 1.2)
	elseif fx == FX.HOOP_SCORE then
		local ok, err = pcall(onScore, payload)
		if not ok then
			warn("[HoopShot] score fx: " .. tostring(err))
			if replay then replay.finish(true) end
		end
	end
end)

player.CharacterRemoving:Connect(function()
	if replay then replay.finish(true) end
	charging = nil
	savedRotate = nil -- the next body has its own
	unpend()
end)

--[[
	HOOP v2 (2026-10-15): BS_HoopProbe, Studio only. Studio's simulated mouse
	and touch never reached the Tool or the SHOOT key in a playtest, so the
	end-to-end check drives the client's OWN press and release (the same
	functions the click / R2 / SHOOT key call: the meter, the turn, the hop,
	the over-head ball and the two remotes all run as for a player):
	    local f = game.Players.LocalPlayer:WaitForChild("BS_HoopProbe")
	    f:Invoke("press")  task.wait(0.68)  f:Invoke("release")
	    f:Invoke("state")  -- what the meter shows: bands, cursor, flash, hint
]]
if RunService:IsStudio() then
	local probe = Instance.new("BindableFunction")
	probe.Name = "BS_HoopProbe"
	probe.OnInvoke = function(cmd: string?, arg: any?): any
		if cmd == "press" then
			local tool = heldBall()
			if not tool then return "no ball in hand" end
			-- HOOP v3 (2026-10-15): the target is normally refreshed on
			-- RenderStepped, which an occluded Studio view never runs
			local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if hrp and hrp:IsA("BasePart") then refreshTarget(hrp) end
			startCharge(tool)
			return charging ~= nil
		elseif cmd == "release" then
			if not charging then return "not charging" end
			release()
			return true
		elseif cmd == "pose" then
			-- (2026-10-18): hold the meter in a test state (UiCorners); nil lets go
			return ShotMeter.pose(Meter, arg)
		elseif cmd == "callout" then
			-- HOOP v3 (2026-10-15): the card on its own, for GuiDump (no shot)
			showCallout({ dist = 37, outcome = "SWISH", grade = "PERFECT", luck = 23, luckLeft = 34 })
			return ShotFX.calloutState(root)
		elseif cmd == "callout2" then
			showCallout({ dist = 21, outcome = "RIM_IN", grade = "GOOD", luck = 0, noLuck = "offclock" })
			return ShotFX.calloutState(root)
		elseif cmd == "v3" then
			-- what the make really did on this machine
			local nets = {}
			for part, pk in pairs(netPeak) do
				nets[part:GetFullName()] = { stretch = pk.stretch, drop = pk.drop, ago = os.clock() - pk.at,
					size = tostring(part.Size), home = tostring(netSize[part]) }
			end
			local burst = {}
			for _, b in ipairs(ShotFX.bursts()) do
				table.insert(burst, { count = b.count, gold = b.gold, puff = b.puff, texture = b.texture,
					alive = b.emitter.Parent ~= nil, ago = os.clock() - b.t })
			end
			local balls = {}
			for _, b in ipairs(localFX:GetChildren()) do
				if b:IsA("BasePart") then
					local mesh = if b:IsA("MeshPart") then b.MeshId else "sphere"
					local seams = b:FindFirstChild("Seams")
					table.insert(balls, { name = b.Name, mesh = mesh, size = tostring(b.Size),
						seams = if seams and seams:IsA("MeshPart") then seams.MeshId else "none" })
				end
			end
			return {
				callout = ShotFX.calloutState(root),
				shake = ShotFX.lastShake(),
				bursts = burst,
				nets = nets,
				balls = balls,
				flights = #flights,
			}
		end
		local function box(g: GuiObject): string
			return ("%d,%d %dx%d"):format(g.AbsolutePosition.X, g.AbsolutePosition.Y, g.AbsoluteSize.X, g.AbsoluteSize.Y)
		end
		return {
			charging = charging ~= nil,
			pending = pending ~= nil,
			dist = target.dist,
			why = target.why,
			greenAt = Defs.hoopGreenAt(),
			greenHalf = Defs.hoopGreenHalf(target.dist),
			green = { greenBand.Position.X.Scale, greenBand.Position.X.Scale + greenBand.Size.X.Scale },
			good = { goodBand.Position.X.Scale, goodBand.Position.X.Scale + goodBand.Size.X.Scale },
			cursor = cursor.Position.X.Scale,
			meter = meter.Visible and box(meter) or "hidden",
			flash = if flash.Visible then flash.Text else "",
			hint = if hint.Visible then hint.Text else "",
			key = if shootBtn.Visible then box(shootBtn) else "hidden",
			autoRotate = (function()
				local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
				return hum and hum.AutoRotate
			end)(),
		}
	end
	probe.Parent = player
end
