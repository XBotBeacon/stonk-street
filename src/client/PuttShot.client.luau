--!strict
--[[
	PuttShot — the desk putt, the client half (PUTT, 2026-10-15;
	docs/PUTT_2026-10-15.md). The owner: "golf works in a similar way" to the
	basketball. The server decides everything (Services/Putt); this script:

	  1. THE ADDRESS. The PUTT prompt (E) on a putting green (Interact.client
	     builds it from Defs.PROMPTS) asks the server; FX.PUTT_READY, to the
	     putter only, puts the hoop's meter up (UI/ShotMeter, the same one).
	     The camera stays where it is. A Tool in the hand is put away.
	  2. THE HOLD. Hold click / R2 / the PUTT key on touch; let go in the
	     green. The green band is wide from the near tee and tight from the
	     back of the green (Defs.puttGreenHalf). Held to the end, it lets go
	     by itself, long. A tap is no putt. One putt per press of PUTT.
	  3. THE ROLL, for everyone nearby. FX.PUTT_ROLL carries the outcome and a
	     seed; Defs.puttPath turns them into the same roll on every machine,
	     on a local copy of the green's own ball (the server hides the real
	     one until it is back on the tee, about 2 s after the strike).
	  4. THE RESULT. A make: a gold sparkle puff out of the cup for everyone,
	     and for the putter ShotFX's title card (IN THE HOLE, the rule in
	     gold, "DESK 3 · 2.0 FT", a chip for the streak / the luck) and a
	     small shake. A miss: the putter gets a small grey card (LIP OUT /
	     SHORT / LONG), no shake.
	  5. THE STREAK. Over each green, "3 IN A ROW" (the model's BSPuttStreak,
	     the desk's makes in a row today), a fixed pixel size.

	No gold anywhere but the make's sparkle and its rule.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Defs = require(Shared.InteractDefs)

local UIFolder = script.Parent:WaitForChild("UI")
local Theme = require(UIFolder:WaitForChild("Theme"))
local Sfx = require(UIFolder:WaitForChild("Sfx"))
local InputHints = require(UIFolder:WaitForChild("InputHints"))
local Screen = require(UIFolder:WaitForChild("Screen"))
local ShotFX = require(UIFolder:WaitForChild("ShotFX"))
local ShotMeter = require(UIFolder:WaitForChild("ShotMeter"))

local P = ((Config.INTERACT :: any).PUTT or {}) :: any
if P.ENABLED == false then return end

local player = Players.LocalPlayer
local C = Theme.C
local FX = Defs.FX
local ID = Defs.ID
local GREY = Theme.V8.SOFT
local WHITE = Color3.fromRGB(255, 255, 255)

local InteractRequest = Remotes.get("InteractRequest")
local InteractEffect = Remotes.get("InteractEffect")

local METER_TIME, OVERHOLD, TAP_TIME = Defs.puttMeter()
local MAX_HOLD = METER_TIME + OVERHOLD
local FROZEN_T = 0.7
local LEAVE_DIST = ((Defs.PROMPTS[ID.PUTT] or {}) :: any).dist or 6
LEAVE_DIST += 4 -- studs from the green before the meter lets you go

local localFX = Instance.new("Folder")
localFX.Name = "BS_PuttFX"
localFX.Parent = Workspace

-- ═══════════════════════════════════════════════════════════════════════
-- THE SCREEN: the hoop's meter (UI/ShotMeter), the PUTT key on touch
-- ═══════════════════════════════════════════════════════════════════════

local gui = Theme.screenGui("BS_PuttShot", 10)
gui.Parent = player:WaitForChild("PlayerGui")
local root = Theme.group(gui, "Root")
Screen.fitRoot(gui, root)
Screen.onChanged(gui, function() Screen.fitRoot(gui, root) end)

local Meter = ShotMeter.new(root)
local key = ShotMeter.actionKey(root, "PUTT")
local function fit()
	ShotMeter.fit(gui, Meter, key)
end
fit()
Screen.onChanged(gui, fit)

local function frac(seconds: number): number
	return math.clamp(seconds / METER_TIME, 0, 1)
end

local function placeBands(dist: number)
	local centre = Defs.puttGreenAt()
	local half = Defs.puttGreenHalf(dist)
	local g = half * Defs.puttGoodMult()
	ShotMeter.setBands(Meter, frac(centre - half), frac(centre + half), frac(centre - g), frac(centre + g))
end

local function setCursor(held: number)
	ShotMeter.setCursor(Meter, frac(held))
end

local function hintText(): string
	if InputHints.isTouch() then return "HOLD PUTT  ·  LET GO IN THE GREEN" end
	local k = if InputHints.isGamepad() then "R2" else "CLICK"
	return ("HOLD %s  ·  RELEASE IN THE GREEN"):format(k)
end

-- the release's word: no gold here (the make's rule is the putt's one gold)
local GRADE_COLOUR: { [string]: Color3 } = { PERFECT = WHITE, GOOD = WHITE, EARLY = GREY, LATE = GREY }

-- ═══════════════════════════════════════════════════════════════════════
-- THE ADDRESS AND THE HOLD
-- ═══════════════════════════════════════════════════════════════════════

type Addr = { slot: number, model: Instance, dist: number, ft: number, place: string, untilT: number }
local addr: Addr? = nil
local charging: { t0: number }? = nil
local frozen: { at: number, held: number }? = nil

local function request(act: string, held: number?)
	local a = addr
	local payload: { [string]: any } = { kind = ID.PUTT, slot = if a then a.slot else 1, act = act }
	if held then payload.held = held end
	InteractRequest:FireServer(payload)
end

local function leave(silent: boolean?)
	if not addr then return end
	if not silent then request("leave") end
	addr = nil
	charging = nil
end

local function startCharge()
	local a = addr
	if not a or charging then return end
	ShotFX.dismiss(root)
	charging = { t0 = os.clock() }
	a.untilT = os.clock() + (P.ADDRESS_TIME or 12)
	request("charge")
end

local function release()
	local c = charging
	charging = nil
	local a = addr
	if not c or not a then return end
	local held = math.min(os.clock() - c.t0, MAX_HOLD)
	if held < TAP_TIME then
		request("cancel") -- a tap: still over the ball
		return
	end
	request("putt", held)
	frozen = { at = os.clock(), held = held }
	local grade = Defs.puttGrade(held, a.dist)
	ShotMeter.showFlash(Meter, grade, GRADE_COLOUR[grade] or GREY)
	setCursor(held)
	addr = nil -- one putt per PUTT
end

-- mouse and gamepad: a hold anywhere on the world while over the ball
local mouseHeld = false
UserInputService.InputBegan:Connect(function(io: InputObject, processed: boolean)
	if not addr then return end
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

-- touch: the PUTT key; the SAME touch ending (wherever the thumb slid) putts
local keyInput: InputObject? = nil
key.InputBegan:Connect(function(io: InputObject)
	local t = io.UserInputType
	if t ~= Enum.UserInputType.Touch and t ~= Enum.UserInputType.MouseButton1 then return end
	if keyInput or not addr then return end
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

local function onReady(p: any)
	if typeof(p.model) ~= "Instance" then return end
	addr = {
		slot = tonumber(p.slot) or 1,
		model = p.model,
		dist = tonumber(p.dist) or 2,
		ft = tonumber(p.ft) or 0,
		place = if typeof(p.place) == "string" then p.place else "",
		untilT = os.clock() + (tonumber(p.time) or 12),
	}
	frozen = nil
	charging = nil
	ShotFX.dismiss(root)
	placeBands(tonumber(p.dist) or 2)
	-- the hand is for the putter: a ball (or anything) goes back in the bag
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then hum:UnequipTools() end
end

RunService.RenderStepped:Connect(function()
	local now = os.clock()
	local a = addr
	if a then
		local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local model = a.model
		local far = true
		if hrp and hrp:IsA("BasePart") and model.Parent and model:IsA("Model") then
			far = (hrp.Position - model:GetPivot().Position).Magnitude > LEAVE_DIST
		end
		if far or (now > a.untilT and not charging) then leave() end
	end
	local c = charging
	if c then
		local held = now - c.t0
		setCursor(held)
		if held >= MAX_HOLD then release() end -- held to the end: it lets go by itself, long
	elseif frozen and now - frozen.at < FROZEN_T then
		setCursor(frozen.held)
	else
		setCursor(0)
	end
	local justLet = frozen ~= nil and now - frozen.at < FROZEN_T
	local card = ShotFX.calloutUp(root) and c == nil and not justLet
	local over = addr ~= nil
	Meter.frame.Visible = (over or justLet) and not card
	Meter.hint.Visible = over and not card
	key.Visible = over and InputHints.isTouch()
	if Meter.hint.Visible then
		local aa = addr :: Addr
		Meter.hint.Text = if c then ("%.1f FT  ·  %s"):format(aa.ft, aa.place) else hintText()
	end
end)

-- ═══════════════════════════════════════════════════════════════════════
-- THE ROLL (everyone nearby): a local copy of the green's ball on
-- Defs.puttPath, the sparkle out of the cup, the putter's card
-- ═══════════════════════════════════════════════════════════════════════

local MAX_ROLLS = 6
local SEE_DIST = P.SEE_DIST or 80

local function makeBall(src: any, r: number): BasePart
	local b: BasePart? = nil
	if typeof(src) == "Instance" and src:IsA("BasePart") then
		local ok, copy = pcall(function() return src:Clone() end)
		if ok and copy then
			b = copy :: BasePart
			for _, d in ipairs((copy :: BasePart):GetChildren()) do d:Destroy() end
		end
	end
	if not b then
		local s = Instance.new("Part")
		s.Shape = Enum.PartType.Ball
		s.Size = Vector3.one * (r * 2)
		s.Color = Color3.fromRGB(245, 245, 242)
		s.Material = Enum.Material.SmoothPlastic
		b = s
	end
	local ball = b :: BasePart
	ball.Name = "PuttBall"
	ball.Anchored = true
	ball.CanCollide = false
	ball.CanQuery = false
	ball.CanTouch = false
	ball.Transparency = 0
	ball.LocalTransparencyModifier = 0
	ball.Parent = localFX
	return ball
end

type Roll = {
	p: any,
	path: Defs.PuttPath,
	ball: BasePart,
	t0: number,
	ends: number,
	fired: number,
	mine: boolean,
	spin: number,
	last: Vector3,
	axis: Vector3,
	told: boolean,
}
local rolls: { Roll } = {}

local MISS_WORD: { [string]: string } = { LIP_OUT = "LIP OUT", SHORT = "SHORT", LONG = "LONG" }

local function volumeAt(at: Vector3): number
	local cam = Workspace.CurrentCamera
	if not cam then return 1 end
	return math.clamp(1 - (cam.CFrame.Position - at).Magnitude / 60, 0.15, 1)
end

local function playEvent(r: Roll, kind: string, at: Vector3)
	if kind == "tap" then
		Sfx.play("PUTT_TAP", volumeAt(at))
	elseif kind == "lip" then
		Sfx.play("PUTT_TAP", volumeAt(at) * 0.5)
	elseif kind == "drop" then
		Sfx.play("PUTT_CUP", volumeAt(at))
		-- the gold puff out of the cup, for everyone who can see it
		local cupR = tonumber(r.p.cupR) or 0.17
		ShotFX.sparkle(at, { gold = true, dir = "up", radius = cupR, count = P.SPARKS or 16, size = 0.07, speed = 3, life = 0.5 })
		ShotFX.sparkle(at, { puff = true, gold = true, dir = "up", radius = cupR * 0.6, count = 5, size = 0.2, speed = 1, life = 0.5 })
	end
end

local function onRoll(p: any)
	for _, k in ipairs({ "tee", "cup" }) do
		if typeof(p[k]) ~= "Vector3" then return end
	end
	local mine = p.who == player.Name
	local cam = Workspace.CurrentCamera
	if not mine and cam and (cam.CFrame.Position - p.tee).Magnitude > SEE_DIST then return end
	local path = Defs.puttPath(p.tee, p.cup, tostring(p.outcome), tonumber(p.seed) or 0, {
		ballR = tonumber(p.ballR), cupR = tonumber(p.cupR), edge = tonumber(p.edge),
		halfW = tonumber(p.halfW), floorY = tonumber(p.floorY),
		surf = if typeof(p.surf) == "table" then p.surf else nil, -- (2026-10-16): the felt's height
	})
	local ballR = tonumber(p.ballR) or 0.065
	local ball = makeBall(p.ball, ballR)
	ball.CFrame = CFrame.new(p.tee)
	local flat = Vector3.new(p.cup.X - p.tee.X, 0, p.cup.Z - p.tee.Z)
	local now = os.clock()
	table.insert(rolls, {
		p = p,
		path = path,
		ball = ball,
		t0 = now + (tonumber(p.windup) or 0.15),
		ends = now + math.clamp(tonumber(p.back) or 2, 0.5, 6),
		fired = 0,
		mine = mine,
		spin = 0,
		last = p.tee,
		axis = if flat.Magnitude > 1e-3 then flat.Unit:Cross(Vector3.yAxis) else Vector3.xAxis,
		told = false,
	})
	while #rolls > MAX_ROLLS do
		local old = table.remove(rolls, 1) :: Roll
		old.ball:Destroy()
	end
end

RunService.Heartbeat:Connect(function()
	if #rolls == 0 then return end
	local now = os.clock()
	for i = #rolls, 1, -1 do
		local r = rolls[i]
		local model = r.p.model
		if now >= r.ends or not r.ball.Parent or typeof(model) ~= "Instance" or model.Parent == nil then
			r.ball:Destroy()
			table.remove(rolls, i)
			continue
		end
		local t = now - r.t0
		if t < 0 then continue end -- the backswing
		local path = r.path
		local pos = path.at(t)
		local ballR = tonumber(r.p.ballR) or 0.065
		r.spin += (pos - r.last).Magnitude / math.max(ballR, 0.02)
		r.last = pos
		r.ball.CFrame = CFrame.new(pos) * CFrame.fromAxisAngle(r.axis, -r.spin)
		while r.fired < #path.events and path.events[r.fired + 1].t <= t do
			r.fired += 1
			local e = path.events[r.fired]
			playEvent(r, e.kind, e.at)
		end
		-- a make: the ball is down the cup, gone from view
		if path.through and t > (path.through :: number) + 0.14 then r.ball.Transparency = 1 end
		-- a miss: the putter hears it when the ball stops (or leaves the felt)
		if r.mine and not r.told and r.p.outcome ~= "IN" and t >= path.roll then
			r.told = true
			local ft = tonumber(r.p.ft) or 0
			ShotFX.callout(gui, root, {
				title = MISS_WORD[tostring(r.p.outcome)] or "MISSED",
				sub = ("%.1f FT"):format(ft),
				quiet = true,
				hold = 1.2,
			})
		end
	end
end)

-- the putter's make card (FX.PUTT_SCORE comes when the ball is over the cup)
local function onScore(p: any)
	if p.who ~= player.Name then return end
	local chip: { any } = {}
	local n = tonumber(p.streak) or 0
	if n >= (P.STREAK_MIN or 2) then
		table.insert(chip, { text = "IN A ROW", tone = "label" })
		table.insert(chip, { text = tostring(n), tone = "value" })
	end
	local luck = tonumber(p.luck) or 0
	if luck > 0 then
		if #chip > 0 then table.insert(chip, { text = "·", tone = "dot" }) end
		table.insert(chip, { text = "LUCK", tone = "label" })
		table.insert(chip, { text = ("+%ds"):format(math.floor(luck + 0.5)), tone = "value" })
	end
	local place = if typeof(p.place) == "string" and p.place ~= "" then p.place .. "  ·  " else ""
	ShotMeter.hideFlash(Meter)
	ShotFX.callout(gui, root, {
		title = "IN THE HOLE",
		sub = ("%s%.1f FT"):format(place, tonumber(p.ft) or 0),
		gold = true,
		chip = chip,
	})
	local K = P.SHAKE or {}
	ShotFX.shake(K.AMP or 0.03, K.ROT or 0.25, K.TIME or 0.16)
end

local NOPE_WORD: { [string]: string } = { rolling = "BALL IN PLAY", busy = "SOMEONE IS PUTTING" }

InteractEffect.OnClientEvent:Connect(function(payload)
	if typeof(payload) ~= "table" then return end
	local fx = payload.fx
	if fx == FX.PUTT_READY then
		local ok, err = pcall(onReady, payload)
		if not ok then warn("[PuttShot] ready: " .. tostring(err)) end
	elseif fx == FX.PUTT_NOPE then
		ShotMeter.showFlash(Meter, NOPE_WORD[tostring(payload.why)] or "NOT NOW", GREY, 1.2)
	elseif fx == FX.PUTT_ROLL then
		local ok, err = pcall(onRoll, payload)
		if not ok then warn("[PuttShot] roll: " .. tostring(err)) end
	elseif fx == FX.PUTT_SCORE then
		local ok, err = pcall(onScore, payload)
		if not ok then warn("[PuttShot] score: " .. tostring(err)) end
	end
end)

player.CharacterRemoving:Connect(function()
	leave(true)
	charging = nil
	mouseHeld = false
end)

-- ═══════════════════════════════════════════════════════════════════════
-- THE STREAK over each green: "3 IN A ROW", a fixed pixel size on screen
-- (no zoom-scaling billboards), from STREAK_MIN in a row
-- ═══════════════════════════════════════════════════════════════════════

local boards: { [Instance]: BillboardGui } = {}

local function cupOf(m: Instance): BasePart?
	for _, suf in ipairs({ "Hole", "Cup" }) do
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") and (d.Name == suf or d.Name:sub(-(#suf + 1)) == "_" .. suf) then return d end
		end
	end
	return nil
end

local function buildBoard(m: Instance)
	if boards[m] or m:GetAttribute(Defs.ATTR_KIND) ~= ID.PUTT then return end
	local cup = cupOf(m)
	if not cup then return end
	local bb = Instance.new("BillboardGui")
	bb.Name = "BS_PuttStreak"
	bb.Adornee = cup
	bb.Size = UDim2.fromOffset(170, 26)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 1.5, 0)
	bb.MaxDistance = 45
	bb.LightInfluence = 0
	bb.ResetOnSpawn = false
	local t = ShotMeter.scaledText(bb, "Count", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), Theme.FACE.BOLD, C.INK, 15, 13)
	ShotMeter.outline(t, 1.5, 0.25)
	bb.Parent = localFX
	boards[m] = bb
	local function sync()
		local n = tonumber(m:GetAttribute("BSPuttStreak")) or 0
		bb.Enabled = n >= (P.STREAK_MIN or 2)
		t.Text = Theme.tracked(("%d IN A ROW"):format(n))
	end
	m:GetAttributeChangedSignal("BSPuttStreak"):Connect(sync)
	m.AncestryChanged:Connect(function()
		if not m:IsDescendantOf(game) then
			bb:Destroy()
			boards[m] = nil
		end
	end)
	sync()
end

for _, inst in ipairs(CollectionService:GetTagged(Defs.TAG)) do task.spawn(buildBoard, inst) end
CollectionService:GetInstanceAddedSignal(Defs.TAG):Connect(function(inst) task.defer(buildBoard, inst) end)

--[[
	Studio only: BS_PuttProbe drives the client's OWN press and release (as
	BS_HoopProbe does: Studio's simulated mouse never reached the game), and
	reads what the meter shows:
	    local f = game.Players.LocalPlayer:WaitForChild("BS_PuttProbe")
	    f:Invoke("press")  task.wait(0.68)  f:Invoke("release")
	    f:Invoke("state")
	("press" needs the PUTT prompt first, or f:Invoke("use", slot).)
]]
if RunService:IsStudio() then
	local probe = Instance.new("BindableFunction")
	probe.Name = "BS_PuttProbe"
	probe.OnInvoke = function(cmd: string?, arg: any): any
		if cmd == "use" then
			InteractRequest:FireServer({ kind = ID.PUTT, slot = tonumber(arg) or 1, act = "use" })
			return true
		elseif cmd == "press" then
			if not addr then return "not over a ball (press PUTT first)" end
			startCharge()
			return charging ~= nil
		elseif cmd == "release" then
			if not charging then return "not charging" end
			release()
			return true
		elseif cmd == "pose" then
			-- (2026-10-18): hold the meter in a test state (UiCorners); nil lets go
			return ShotMeter.pose(Meter, arg)
		elseif cmd == "callout" then
			onScore({ who = player.Name, streak = 3, ft = 2.0, place = "DESK 3", luck = 5 })
			return ShotFX.calloutState(root)
		end
		local a = addr
		return {
			over = a ~= nil,
			slot = a and a.slot,
			dist = a and a.dist,
			charging = charging ~= nil,
			green = { Meter.green.Position.X.Scale, Meter.green.Position.X.Scale + Meter.green.Size.X.Scale },
			good = { Meter.good.Position.X.Scale, Meter.good.Position.X.Scale + Meter.good.Size.X.Scale },
			cursor = Meter.cursor.Position.X.Scale,
			meter = Meter.frame.Visible,
			flash = if Meter.flash.Visible then Meter.flash.Text else "",
			hint = if Meter.hint.Visible then Meter.hint.Text else "",
			rolls = #rolls,
			callout = ShotFX.calloutState(root),
			-- (2026-10-16): what the make fired (the shake's plan, the cup's bursts)
			shake = ShotFX.lastShake(),
			bursts = (function()
				local out = {}
				for _, x in ipairs(ShotFX.bursts()) do
					table.insert(out, { at = x.at, count = x.count, gold = x.gold, puff = x.puff, age = os.clock() - x.t })
				end
				return out
			end)(),
		}
	end
	probe.Parent = player
end
