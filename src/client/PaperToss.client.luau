--!strict
--[[
	PaperToss — PAPER TOSS, the client half (2026-10-22;
	docs/PAPER_TOSS_2026-10-22.md). The server decides every toss
	(Services/PaperToss); this script:

	  1. THE METER. With a memo in the hand (TAKE A MEMO at THE MEMO DESK),
	     the hoop's meter (UI/ShotMeter) is up: the green for the bin you look
	     at (the nearest in range when you look at none), moved by YOUR fan
	     (a headwind later, a tailwind earlier; a crosswind narrows it). A
	     thin tick marks where the green would sit with the fan off. Over the
	     meter, the wind chip (an arrow as the fan blows across your screen,
	     FAN n); under it the bin and its distance. Mock first:
	     docs/mockups/papertoss/hud.html (+ PNGs).
	  2. THE HOLD. Hold click / R2 / the TOSS key on touch; let go in the
	     green. Held to the end it lets go by itself, long. A tap is no toss.
	     The body turns to the bin while you hold; prompts wait (PromptGate).
	  3. THE FLIGHT, for everyone: FX.TOSS_THROW carries the outcome and a
	     seed; shared/PaperToss.arc turns them into the same flight on every
	     machine (bowed upwind, a flutter, the bin, the rim, the floor), on a
	     copy of the server's ball (ReplicatedStorage.BS_TossKit, per look).
	     A make stays in its bin (IN_BIN_MAX), a miss lies on the floor for
	     LITTER_T; all of it goes when the bins are put away.
	  4. THE RESULT (FX.TOSS_SCORE, the thrower): ShotFX's title card.
	     NOTHING BUT BIN / FILED (makes) and the quiet grey REJECTED / SHORT /
	     LONG / GONE WITH THE FAN; a chip for the streak and the luck banked
	     to the bell. Gold only on the far swish's rule and the luck value.
	  5. THE FAN: every client turns THE MEMO DESK's fan to its OWN wind,
	     spins the blades by the level and streams three ribbons off the cage.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Defs = require(Shared.InteractDefs)
local Toss = require(Shared:WaitForChild("PaperToss")) :: any

local UIFolder = script.Parent:WaitForChild("UI")
local Theme = require(UIFolder:WaitForChild("Theme"))
local Sfx = require(UIFolder:WaitForChild("Sfx"))
local InputHints = require(UIFolder:WaitForChild("InputHints"))
local Screen = require(UIFolder:WaitForChild("Screen"))
local ShotFX = require(UIFolder:WaitForChild("ShotFX"))
local ShotMeter = require(UIFolder:WaitForChild("ShotMeter"))
local PromptGate: any = (function()
	local ok, mod = pcall(function() return require(UIFolder:WaitForChild("PromptGate", 5) :: ModuleScript) end)
	return if ok then mod else nil
end)()

local P = ((Config :: any).PAPER_TOSS or Toss.DEFAULT) :: any
if P.ENABLED == false then return end

local player = Players.LocalPlayer
local C = Theme.C
local FX = Defs.FX
local ID = Defs.ID
local GREY = Theme.V8.SOFT
local LABEL_GREY = Color3.fromRGB(154, 166, 196)
local WHITE = Color3.fromRGB(255, 255, 255)
local MEMO = "TOSS_MEMO"
local SET_NAME = "BS_PaperToss"

local InteractRequest = Remotes.get("InteractRequest")
local InteractEffect = Remotes.get("InteractEffect")

local METER_TIME, OVERHOLD, TAP_TIME = Toss.meter()
local MAX_HOLD = METER_TIME + OVERHOLD
local FROZEN_T = 0.7

local localFX = Instance.new("Folder")
localFX.Name = "BS_TossFX"
localFX.Parent = Workspace

-- ═══════════════════════════════════════════════════════════════════════
-- THE SCREEN: the hoop's meter, the TOSS key, the wind chip, the calm tick
-- ═══════════════════════════════════════════════════════════════════════
local gui = Theme.screenGui("BS_PaperToss", 10)
gui.Parent = player:WaitForChild("PlayerGui")
local root = Theme.group(gui, "Root")
Screen.fitRoot(gui, root)
Screen.onChanged(gui, function() Screen.fitRoot(gui, root) end)

local Meter = ShotMeter.new(root)
local key = ShotMeter.actionKey(root, "TOSS")

-- the calm tick: where the green sits with the fan off (stands proud of the track: decoration)
local calmTick = Instance.new("Frame")
calmTick.Name = "CalmTick"
calmTick.AnchorPoint = Vector2.new(0.5, 0.5)
calmTick.Size = UDim2.fromScale(0.005, 1.9)
calmTick.BackgroundColor3 = Color3.fromRGB(200, 208, 228)
calmTick.BackgroundTransparency = 0.35
calmTick.BorderSizePixel = 0
calmTick.ZIndex = 5
calmTick.Visible = false
calmTick.Parent = Meter.frame

-- the wind chip: a navy pill; the arrow in a ring, FAN (grey label) n (white value)
local chip = Instance.new("Frame")
chip.Name = "WindChip"
chip.AnchorPoint = Vector2.new(0.5, 0.5)
chip.BackgroundColor3 = Color3.fromRGB(10, 16, 32)
chip.BackgroundTransparency = 0.12
chip.BorderSizePixel = 0
chip.Visible = false
chip.Parent = root
ShotMeter.corner(chip, 0.5)
do
	local st = Instance.new("UIStroke")
	st.Color = Color3.fromRGB(42, 55, 96)
	st.Thickness = 1
	st.Parent = chip
end
local ring = Instance.new("Frame")
ring.Name = "Ring"
ring.AnchorPoint = Vector2.new(0.5, 0.5)
ring.Position = UDim2.fromScale(0.2, 0.5)
ring.Size = UDim2.fromScale(0.74, 0.74)
ring.SizeConstraint = Enum.SizeConstraint.RelativeYY
ring.BackgroundTransparency = 1
ring.Parent = chip
ShotMeter.corner(ring, 0.5)
do
	local st = Instance.new("UIStroke")
	st.Color = Color3.fromRGB(200, 208, 228)
	st.Thickness = 1.5
	st.Transparency = 0.45
	st.Parent = ring
end
local function bar(name: string): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.BackgroundColor3 = WHITE
	f.BorderSizePixel = 0
	f.Parent = ring
	return f
end
local shaft, barbL, barbR = bar("Shaft"), bar("BarbL"), bar("BarbR")
local fanWord = ShotMeter.scaledText(chip, "Label", UDim2.fromScale(0.56, 0.5), UDim2.fromScale(0.34, 0.62), Theme.FACE.BOLD, LABEL_GREY, 17, 13)
local fanValue = ShotMeter.scaledText(chip, "Value", UDim2.fromScale(0.84, 0.5), UDim2.fromScale(0.22, 0.62), Theme.FACE.BOLD, WHITE, 17, 13)
fanWord.Text = "FAN"

-- the arrow at phi (degrees clockwise from up = blowing away from you), drawn from bars
local function setArrow(phi: number?)
	local on = phi ~= nil
	shaft.Visible, barbL.Visible, barbR.Visible = on, on, on
	if not phi then return end
	local a = math.rad(phi)
	local dx, dy = math.sin(a), -math.cos(a)
	local cx, cy = 0.5 - dx * 0.06, 0.5 - dy * 0.06
	shaft.Size = UDim2.fromScale(0.1, 0.56)
	shaft.Position = UDim2.fromScale(cx, cy)
	shaft.Rotation = phi
	local tx, ty = 0.5 + dx * 0.26, 0.5 + dy * 0.26
	for k, b in ipairs({ barbL, barbR }) do
		local s = if k == 1 then 1 else -1
		local ba = a + math.rad(180 + s * 40)
		local bx, by = math.sin(ba), -math.cos(ba)
		b.Size = UDim2.fromScale(0.1, 0.3)
		b.Position = UDim2.fromScale(tx + bx * 0.13, ty + by * 0.13)
		b.Rotation = phi + 180 + s * 40
	end
end

local function fit()
	ShotMeter.fit(gui, Meter, key)
	if Screen.isCompact(gui) then
		chip.Size = UDim2.fromScale(0.15, 0.075)
		chip.Position = UDim2.fromScale(0.5, 0.60 - 0.17)
	else
		chip.Size = UDim2.fromScale(0.105, 0.036)
		chip.Position = UDim2.fromScale(0.5, 0.60 - 0.098)
	end
end
fit()
Screen.onChanged(gui, fit)

local function frac(seconds: number): number
	return math.clamp(seconds / METER_TIME, 0, 1)
end

local function hintText(): string
	if InputHints.isTouch() then return "HOLD TOSS  ·  LET GO IN THE GREEN" end
	local k = if InputHints.isGamepad() then "R2" else "CLICK"
	return ("HOLD %s  ·  LET GO IN THE GREEN"):format(k)
end

local GRADE_COLOUR: { [string]: Color3 } = { PERFECT = WHITE, GOOD = WHITE, EARLY = GREY, LATE = GREY }

-- ═══════════════════════════════════════════════════════════════════════
-- THE TARGET AND THE WIND (mine)
-- ═══════════════════════════════════════════════════════════════════════
type Target = { i: number, dist: number, rim: Vector3, name: string, yaw: number, along: number, cross: number }

local function binsNow(): { { i: number, rim: Vector3, name: string } }
	local set = Workspace:FindFirstChild(SET_NAME)
	local out = {}
	if not set then return out end
	for _, m in ipairs(set:GetChildren()) do
		local i = m:GetAttribute("BSTossBin")
		local rimPart = m:FindFirstChild("PTS_Rim")
		if typeof(i) == "number" and rimPart and rimPart:IsA("BasePart") then
			table.insert(out, { i = i, rim = rimPart.Position, name = tostring(m:GetAttribute("BSTossName") or "THE BIN") })
		end
	end
	table.sort(out, function(a, b) return a.i < b.i end)
	return out
end

local function myWind(): any
	return {
		level = tonumber(player:GetAttribute("BSTossWindLevel")) or 0,
		yaw = tonumber(player:GetAttribute("BSTossWindYaw")) or 0,
	}
end

local function feetOf(): Vector3?
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (hrp and hrp:IsA("BasePart") and hum) then return nil end
	return hrp.Position - Vector3.new(0, hrp.Size.Y / 2 + hum.HipHeight, 0)
end

local function camYaw(): number?
	local cam = Workspace.CurrentCamera
	if not cam then return nil end
	local l = cam.CFrame.LookVector
	if Vector3.new(l.X, 0, l.Z).Magnitude < 1e-3 then return nil end
	return Toss.yawOf(l.X, l.Z)
end

local lastWhy: string? = nil
local function target(): Target?
	local feet = feetOf()
	if not feet then return nil end
	local bins = binsNow()
	if #bins == 0 then return nil end
	local rims = {}
	for k, b in ipairs(bins) do rims[k] = { b.rim.X, b.rim.Y, b.rim.Z } end
	local k, dist, why = Toss.pick({ feet.X, feet.Y, feet.Z }, rims, nil, nil, camYaw())
	lastWhy = why
	if not k then return nil end
	local b = bins[k]
	local yaw = Toss.yawOf(b.rim.X - feet.X, b.rim.Z - feet.Z)
	local along, cross = Toss.windParts(myWind(), yaw)
	return { i = b.i, dist = dist, rim = b.rim, name = b.name, yaw = yaw, along = along, cross = cross }
end

local function holdingMemo(): Tool?
	local char = player.Character
	local t = char and char:FindFirstChild(MEMO)
	if t and t:IsA("Tool") then return t end
	return nil
end

-- ═══════════════════════════════════════════════════════════════════════
-- THE HOLD
-- ═══════════════════════════════════════════════════════════════════════
local charging: { t0: number, tg: Target }? = nil
local frozen: { at: number, held: number }? = nil
local cur: Target? = nil
local autoRotateBack: number? = nil

local function request(act: string, extra: { [string]: any }?)
	local payload: { [string]: any } = { kind = ID.TOSS, slot = 1, act = act }
	if extra then
		for k, v in pairs(extra) do payload[k] = v end
	end
	InteractRequest:FireServer(payload)
end

local function faceBin(at: Vector3)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (hrp and hrp:IsA("BasePart") and hum) then return end
	hum.AutoRotate = false
	autoRotateBack = nil
	local p = hrp.Position
	local flat = Vector3.new(at.X, p.Y, at.Z)
	if (flat - p).Magnitude > 0.1 then hrp.CFrame = CFrame.lookAt(p, flat) end
end

local function startCharge()
	if charging or not holdingMemo() then return end
	local tg = cur or target()
	if not tg then
		ShotMeter.showFlash(Meter, if lastWhy == "near" then "STEP BACK" else "NO BIN IN RANGE", GREY, 1.0)
		return
	end
	ShotFX.dismiss(root)
	charging = { t0 = os.clock(), tg = tg }
	frozen = nil
	faceBin(tg.rim)
	if PromptGate then PromptGate.hold("PaperToss") end
	request("charge")
end

local function release()
	local c = charging
	charging = nil
	if PromptGate then PromptGate.release("PaperToss", 0.35) end
	autoRotateBack = os.clock() + 0.35
	if not c then return end
	local held = math.min(os.clock() - c.t0, MAX_HOLD)
	if held < TAP_TIME then
		request("cancel")
		return
	end
	request("toss", { held = held, bin = c.tg.i, aim = camYaw() })
	frozen = { at = os.clock(), held = held }
	local grade = Toss.grade(held, c.tg.dist, c.tg.along, c.tg.cross)
	ShotMeter.showFlash(Meter, grade, GRADE_COLOUR[grade] or GREY)
	ShotMeter.setCursor(Meter, frac(held))
	Sfx.play("TOSS_THROW", 0.7)
end

local mouseHeld = false
UserInputService.InputBegan:Connect(function(io: InputObject, processed: boolean)
	if not holdingMemo() then return end
	if io.UserInputType == Enum.UserInputType.MouseButton1 then
		if processed or InputHints.isTouch() then return end
		mouseHeld = true
		startCharge()
	elseif io.KeyCode == Enum.KeyCode.ButtonR2 then
		startCharge()
	end
end)
UserInputService.InputEnded:Connect(function(io: InputObject)
	if io.UserInputType == Enum.UserInputType.MouseButton1 and mouseHeld then
		mouseHeld = false
		if charging then release() end
	elseif io.KeyCode == Enum.KeyCode.ButtonR2 then
		if charging then release() end
	end
end)

-- touch: the TOSS key; the SAME touch ending (wherever the thumb slid) throws
local keyInput: InputObject? = nil
key.InputBegan:Connect(function(io: InputObject)
	local t = io.UserInputType
	if t ~= Enum.UserInputType.Touch and t ~= Enum.UserInputType.MouseButton1 then return end
	if keyInput or not holdingMemo() then return end
	keyInput = io
	startCharge()
	key.BackgroundColor3 = C.FIELD
end)
UserInputService.InputEnded:Connect(function(io: InputObject)
	if io ~= keyInput then return end
	keyInput = nil
	key.BackgroundColor3 = C.PANEL
	if charging then release() end
end)

local function placeBands(tg: Target)
	local centre = Toss.greenAt(tg.along)
	local half = Toss.greenHalf(tg.dist, tg.cross)
	local g = half * Toss.goodMult()
	ShotMeter.setBands(Meter, frac(centre - half), frac(centre + half), frac(centre - g), frac(centre + g))
	local calm = Toss.calmAt()
	calmTick.Visible = math.abs(centre - calm) > 0.012
	calmTick.Position = UDim2.fromScale(frac(calm), 0.5)
end

local function windPhi(): number?
	local w = myWind()
	if w.level <= 0 then return nil end
	local cam = Workspace.CurrentCamera
	if not cam then return 0 end
	local l = cam.CFrame.LookVector
	local fl = Vector3.new(l.X, 0, l.Z)
	if fl.Magnitude < 1e-3 then return 0 end
	fl = fl.Unit
	local rx, rz = -fl.Z, fl.X -- right of forward
	local wx, wz = Toss.dirOf(w.yaw)
	return math.deg(math.atan2(wx * rx + wz * rz, wx * fl.X + wz * fl.Z))
end

local lastTargetAt = 0
RunService.RenderStepped:Connect(function()
	local now = os.clock()
	local memo = holdingMemo()
	if autoRotateBack and now >= autoRotateBack and not charging then
		autoRotateBack = nil
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if hum then hum.AutoRotate = true end
	end
	if memo and not charging and now - lastTargetAt > 0.1 then
		lastTargetAt = now
		cur = target()
	elseif not memo and not charging then
		cur = nil
	end
	local c = charging
	if c then
		if not memo then
			charging = nil
			if PromptGate then PromptGate.release("PaperToss") end
			autoRotateBack = now
		else
			local held = now - c.t0
			ShotMeter.setCursor(Meter, frac(held))
			faceBin(c.tg.rim)
			if held >= MAX_HOLD then release() end
		end
	elseif frozen and now - frozen.at < FROZEN_T then
		ShotMeter.setCursor(Meter, frac(frozen.held))
	else
		ShotMeter.setCursor(Meter, 0)
	end
	local tg = if charging then (charging :: any).tg else cur
	if tg then placeBands(tg) end
	local justLet = frozen ~= nil and now - (frozen :: any).at < FROZEN_T
	local card = ShotFX.calloutUp(root) and charging == nil and not justLet
	local up = memo ~= nil and not card
	Meter.frame.Visible = (up and tg ~= nil) or (justLet and not card)
	Meter.hint.Visible = up
	chip.Visible = up
	key.Visible = up and InputHints.isTouch()
	if chip.Visible then
		local w = myWind()
		fanValue.Text = Toss.windText(w.level)
		setArrow(windPhi())
	end
	if Meter.hint.Visible then
		if tg then
			Meter.hint.Text = Theme.tracked(("%s  ·  %d STUDS"):format(tg.name, math.floor(tg.dist + 0.5)))
		else
			Meter.hint.Text = Theme.tracked(if lastWhy == "near" then "STEP BACK FROM THE BIN" else "WALK TO THE BINS  ·  " .. hintText())
		end
	end
end)

player.CharacterRemoving:Connect(function()
	charging = nil
	mouseHeld = false
	if PromptGate then PromptGate.release("PaperToss") end
end)

-- ═══════════════════════════════════════════════════════════════════════
-- THE FLIGHT (everyone): a copy of the server's ball on PaperToss.arc
-- ═══════════════════════════════════════════════════════════════════════
local MAX_FLIGHTS = 10
local SEE_DIST = tonumber(P.SEE_DIST) or 120

local function v3(a: any): Vector3
	return Vector3.new(a[1], a[2], a[3])
end
local function arr(v: Vector3): { number }
	return { v.X, v.Y, v.Z }
end

local function makeBall(skin: any): BasePart
	local kit = ReplicatedStorage:FindFirstChild("BS_TossKit")
	local src = kit and ((typeof(skin) == "string" and kit:FindFirstChild("Ball_" .. skin)) or kit:FindFirstChild("Ball"))
	local b: BasePart? = nil
	if src and src:IsA("BasePart") then
		local ok, copy = pcall(function() return src:Clone() end)
		if ok and copy then b = copy :: BasePart end
	end
	if not b then
		local s = Instance.new("Part")
		s.Shape = Enum.PartType.Ball
		s.Size = Vector3.one * 0.4
		s.Color = Color3.fromRGB(246, 244, 236)
		s.Material = Enum.Material.SmoothPlastic
		b = s
	end
	local ball = b :: BasePart
	ball.Name = "TossBall"
	ball.Anchored = true
	ball.CanCollide, ball.CanQuery, ball.CanTouch = false, false, false
	ball.Parent = localFX
	return ball
end

type Flight = {
	p: any,
	arc: any,
	ball: BasePart,
	t0: number,
	fired: number,
	mine: boolean,
	axis: Vector3,
	spin: number,
	rate: number,
}
local flights: { Flight } = {}
local inBins: { [number]: { BasePart } } = {}
local floorLitter: { { ball: BasePart, untilT: number } } = {}

local function volumeAt(at: Vector3): number
	local cam = Workspace.CurrentCamera
	if not cam then return 1 end
	return math.clamp(1 - (cam.CFrame.Position - at).Magnitude / 60, 0.15, 1)
end

local function onThrow(p: any)
	if typeof(p.from) ~= "Vector3" or typeof(p.rim) ~= "Vector3" then return end
	local mine = p.who == player.Name
	local cam = Workspace.CurrentCamera
	if not mine and cam and (cam.CFrame.Position - p.from).Magnitude > SEE_DIST then return end
	local seed = tonumber(p.seed) or 1
	local a = Toss.arc(arr(p.from), arr(p.rim), tostring(p.outcome), tostring(p.side or ""), seed, {
		ceilingY = tonumber(p.ceilingY), floorY = tonumber(p.floorY), cross = tonumber(p.cross), stand = tonumber(p.stand),
	})
	local rnd = Toss.rng(seed + 17)
	local ball = makeBall(p.skin)
	ball.CFrame = CFrame.new(p.from)
	table.insert(flights, {
		p = p,
		arc = a,
		ball = ball,
		t0 = os.clock() + (tonumber(p.windup) or 0.15),
		fired = 0,
		mine = mine,
		axis = Vector3.new(rnd() - 0.5, rnd() - 0.5, rnd() - 0.5).Unit,
		spin = 0,
		rate = 9 + rnd() * 6,
	})
	while #flights > MAX_FLIGHTS do
		local old = table.remove(flights, 1) :: Flight
		old.ball:Destroy()
	end
end

local function clearLitter()
	for _, list in pairs(inBins) do
		for _, b in ipairs(list) do b:Destroy() end
	end
	table.clear(inBins)
	for _, l in ipairs(floorLitter) do l.ball:Destroy() end
	table.clear(floorLitter)
	for _, f in ipairs(flights) do f.ball:Destroy() end
	table.clear(flights)
end

local function rest(f: Flight)
	local a = f.arc
	local ball = f.ball
	local bin = tonumber(f.p.bin) or 0
	if a.inBin then
		local list = inBins[bin] or {}
		inBins[bin] = list
		table.insert(list, ball)
		-- a little pile: each one a bit higher, a bit off the middle
		local k = #list
		local rnd = Toss.rng((tonumber(f.p.seed) or 1) + 3)
		local r = v3(a.rest) + Vector3.new((rnd() - 0.5) * 0.5, (k - 1) * 0.12, (rnd() - 0.5) * 0.5)
		ball.CFrame = CFrame.new(r) * CFrame.fromAxisAngle(f.axis, f.spin)
		while #list > (tonumber(P.IN_BIN_MAX) or 6) do
			local old = table.remove(list, 1) :: BasePart
			old:Destroy()
		end
	else
		table.insert(floorLitter, { ball = ball, untilT = os.clock() + (tonumber(P.LITTER_T) or 25) })
	end
end

RunService.Heartbeat:Connect(function()
	local now = os.clock()
	local set = Workspace:FindFirstChild(SET_NAME)
	if not set then
		if #flights > 0 or #floorLitter > 0 or next(inBins) ~= nil then clearLitter() end
	end
	for i = #floorLitter, 1, -1 do
		local l = floorLitter[i]
		if now >= l.untilT or not l.ball.Parent then
			l.ball:Destroy()
			table.remove(floorLitter, i)
		end
	end
	for i = #flights, 1, -1 do
		local f = flights[i]
		local t = now - f.t0
		if not f.ball.Parent then
			table.remove(flights, i)
			continue
		end
		if t < 0 then
			-- the wind-up: the memo is over the shoulder
			f.ball.CFrame = CFrame.new(f.p.from)
			continue
		end
		local a = f.arc
		local pos = v3(a.at(t))
		local flying = t < a.flight
		f.spin += (if flying then f.rate else f.rate * 0.3) * (1 / 60)
		f.ball.CFrame = CFrame.new(pos) * CFrame.fromAxisAngle(f.axis, f.spin)
		while f.fired < #a.events and a.events[f.fired + 1].t <= t do
			f.fired += 1
			local e = a.events[f.fired]
			local at = v3(e.at)
			if e.kind == "rim" then
				Sfx.play("TOSS_RIM", volumeAt(at))
			elseif e.kind == "in" then
				Sfx.play("TOSS_IN", volumeAt(at))
				if f.p.outcome == "SWISH" then
					-- a little white puff out of the bin: paper, not gold
					ShotFX.sparkle(at, { puff = true, dir = "up", radius = 0.5, count = 6, size = 0.18, speed = 1.2, life = 0.45 })
				end
			elseif e.kind == "floor" then
				Sfx.play("TOSS_FLOOR", volumeAt(at))
			end
		end
		if t >= a.total then
			table.remove(flights, i)
			rest(f)
		end
	end
end)

-- the thrower's card (FX.TOSS_SCORE: when it lands)
local function onScore(p: any)
	local outcome = tostring(p.outcome)
	local words = Toss.WORDS
	local dist = tonumber(p.dist) or 0
	local where = if typeof(p.where) == "string" then p.where else ""
	local make = Toss.isMake(outcome)
	ShotMeter.hideFlash(Meter)
	if make then
		local ch: { any } = {}
		local n = tonumber(p.streak) or 0
		if n >= 2 then
			table.insert(ch, { text = "IN A ROW", tone = "label" })
			table.insert(ch, { text = tostring(n), tone = "value" })
		end
		local luck = tonumber(p.luck) or 0
		if luck > 0 then
			if #ch > 0 then table.insert(ch, { text = "·", tone = "dot" }) end
			table.insert(ch, { text = if p.why == "bell" then "LUCK AT THE BELL" else "LUCK", tone = "label" })
			table.insert(ch, { text = ("+%ds"):format(math.floor(luck + 0.5)), tone = "gold" })
		end
		ShotFX.callout(gui, root, {
			title = words[outcome] or "IN",
			sub = ("%d STUDS  ·  %s"):format(math.floor(dist + 0.5), where),
			gold = outcome == "SWISH" and dist >= 25, -- the far swish's rule; nothing else is gold
			chip = if #ch > 0 then ch else nil,
		})
		local K = P.SHAKE or {}
		ShotFX.shake(K.AMP or 0.04, K.ROT or 0.3, K.TIME or 0.18)
	else
		local sub = ("%d STUDS"):format(math.floor(dist + 0.5))
		if outcome == "BLOWN" then
			sub ..= "  ·  FAN " .. tostring(Toss.windText(math.floor(math.abs(tonumber(p.level) or 0) + 0.5)))
		end
		ShotFX.callout(gui, root, { title = words[outcome] or "MISSED", sub = sub, quiet = true, hold = 1.3 })
	end
end

local NOPE_WORD: { [string]: string } = {
	far = "NO BIN IN RANGE",
	sight = "NO CLEAR LOOK AT A BIN",
	near = "STEP BACK",
	held = "NOT NOW",
	closed = "THE BINS ARE PUT AWAY",
}

local lastLevel: number? = nil
InteractEffect.OnClientEvent:Connect(function(payload)
	if typeof(payload) ~= "table" then return end
	local fx = payload.fx
	if fx == FX.TOSS_THROW then
		if payload.who == player.Name then lastLevel = tonumber(payload.level) end
		local ok, err = pcall(onThrow, payload)
		if not ok then warn("[PaperToss] throw: " .. tostring(err)) end
	elseif fx == FX.TOSS_SCORE then
		if lastLevel then payload.level = lastLevel end
		local ok, err = pcall(onScore, payload)
		if not ok then warn("[PaperToss] score: " .. tostring(err)) end
	elseif fx == FX.TOSS_NOPE then
		ShotMeter.showFlash(Meter, NOPE_WORD[tostring(payload.why)] or "NOT NOW", GREY, 1.3)
	end
end)

-- ═══════════════════════════════════════════════════════════════════════
-- THE FAN: turned to MY wind, blades by the level, three ribbons
-- ═══════════════════════════════════════════════════════════════════════
type FanState = { model: Model, home: CFrame, blades: BasePart?, bladesRel: CFrame?, ribbons: { BasePart }, spin: number, speed: number }
local fan: FanState? = nil

local function adoptFan(): FanState?
	local set = Workspace:FindFirstChild(SET_NAME)
	local m = set and set:FindFirstChild("PTS_Fan")
	if not (m and m:IsA("Model")) then return nil end
	local home = m:GetPivot()
	local blades = m:FindFirstChild("FAN_Blades", true)
	local bp = if blades and blades:IsA("BasePart") then blades else nil
	local ribbons = {}
	for k, colour in ipairs({ Color3.fromRGB(205, 50, 45), Color3.fromRGB(245, 245, 242), Color3.fromRGB(205, 50, 45) }) do
		local r = Instance.new("Part")
		r.Name = "FanRibbon" .. k
		r.Size = Vector3.new(0.07, 0.015, 0.75)
		r.Color = colour
		r.Material = Enum.Material.Fabric
		r.Anchored = true
		r.CanCollide, r.CanQuery, r.CanTouch, r.CastShadow = false, false, false, false
		r.Parent = localFX
		table.insert(ribbons, r)
	end
	return {
		model = m,
		home = home,
		blades = bp,
		bladesRel = if bp then home:ToObjectSpace(bp.CFrame) else nil,
		ribbons = ribbons,
		spin = 0,
		speed = 0,
	}
end

local RIB_AT = { Vector3.new(0.38, 0.22, 0), Vector3.new(0, -0.42, 0), Vector3.new(-0.38, 0.22, 0) }
local fanAcc = 0
RunService.Heartbeat:Connect(function(dt)
	fanAcc += dt
	if fanAcc < 1 / 30 then return end
	local step = fanAcc
	fanAcc = 0
	local f = fan
	if f and (f.model.Parent == nil) then
		for _, r in ipairs(f.ribbons) do r:Destroy() end
		fan, f = nil, nil
	end
	if not f then
		fan = adoptFan()
		f = fan
		if not f then return end
	end
	local fs = f :: FanState
	local cam = Workspace.CurrentCamera
	if cam and (cam.CFrame.Position - fs.home.Position).Magnitude > 90 then return end
	local w = myWind()
	local wx, wz = Toss.dirOf(w.yaw)
	local dir = Vector3.new(wx, 0, wz)
	local pivot = CFrame.lookAt(fs.home.Position, fs.home.Position + dir)
	pcall(function() fs.model:PivotTo(pivot) end)
	local want = w.level * 9
	fs.speed += (want - fs.speed) * math.clamp(step * 2.5, 0, 1)
	fs.spin += fs.speed * step
	local centre = if fs.bladesRel then pivot * CFrame.new(fs.bladesRel.Position) else pivot * CFrame.new(0, 1.3, 0)
	if fs.blades and fs.bladesRel then
		fs.blades.CFrame = centre * CFrame.fromAxisAngle(Vector3.zAxis, fs.spin) * fs.bladesRel.Rotation
	end
	local t = os.clock()
	for k, r in ipairs(fs.ribbons) do
		local anchor = (centre * CFrame.new(RIB_AT[k] + Vector3.new(0, 0, -0.12))).Position
		local side = pivot.RightVector
		local flow = dir * (w.level * 0.7) + Vector3.new(0, -(1.15 - w.level * 0.32), 0)
			+ side * math.sin(t * 13 + k * 2) * 0.16 * w.level + Vector3.new(0, math.sin(t * 17 + k) * 0.08 * w.level, 0)
		if flow.Magnitude < 1e-3 then flow = Vector3.new(0, -1, 0) end
		r.CFrame = CFrame.lookAt(anchor, anchor + flow.Unit) * CFrame.new(0, 0, -r.Size.Z / 2)
	end
end)

--[[
	Studio only: BS_TossProbe drives the client's OWN press and release (as
	BS_HoopProbe and BS_PuttProbe do) and reads what the HUD shows:
	    local f = game.Players.LocalPlayer:WaitForChild("BS_TossProbe")
	    f:Invoke("take")  f:Invoke("press")  task.wait(0.63)  f:Invoke("release")
	    f:Invoke("state")
]]
if RunService:IsStudio() then
	local probe = Instance.new("BindableFunction")
	probe.Name = "BS_TossProbe"
	probe.OnInvoke = function(cmd: string?, arg: any): any
		if cmd == "take" then
			request("use")
			return true
		elseif cmd == "press" then
			if not holdingMemo() then return "no memo in the hand" end
			cur = target()
			startCharge()
			return charging ~= nil
		elseif cmd == "release" then
			if not charging then return "not charging" end
			release()
			return true
		elseif cmd == "pose" then
			return ShotMeter.pose(Meter, arg)
		elseif cmd == "callout" then
			onScore({ outcome = arg or "SWISH", dist = 18, where = "ON THE FILING CABINET", streak = 3, luck = 4, why = "bell" })
			return ShotFX.calloutState(root)
		end
		local tg = cur
		local n = 0
		for _, list in pairs(inBins) do n += #list end
		return {
			memo = holdingMemo() ~= nil,
			charging = charging ~= nil,
			target = tg and { i = tg.i, dist = tg.dist, name = tg.name, along = tg.along, cross = tg.cross },
			why = lastWhy,
			wind = myWind(),
			phi = windPhi(),
			green = { Meter.green.Position.X.Scale, Meter.green.Position.X.Scale + Meter.green.Size.X.Scale },
			good = { Meter.good.Position.X.Scale, Meter.good.Position.X.Scale + Meter.good.Size.X.Scale },
			calm = if calmTick.Visible then calmTick.Position.X.Scale else nil,
			cursor = Meter.cursor.Position.X.Scale,
			meter = Meter.frame.Visible,
			chip = chip.Visible,
			fan = fanValue.Text,
			flash = if Meter.flash.Visible then Meter.flash.Text else "",
			hint = if Meter.hint.Visible then Meter.hint.Text else "",
			flights = #flights,
			inBins = n,
			litter = #floorLitter,
			callout = ShotFX.calloutState(root),
			fanModel = fan ~= nil,
		}
	end
	probe.Parent = player
end
