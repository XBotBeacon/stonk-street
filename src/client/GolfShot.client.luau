--!nonstrict
--[[
	GolfShot — THE BACK NINE, the client half (MINI GOLF, 2026-10-16;
	docs/MINIGOLF_DESIGN_2026-10-16.md §3, §5; docs/MINIGOLF_CODE_2026-10-16.md).
	The server decides every roll (Services/Golf); this script:

	  1. ADDRESS. The PUTT prompt (E) on your own ball (only you see it), or
	     a click within ADDRESS_DIST of it with the putter, asks the server;
	     FX.GOLF_READY puts you over it: the body side-on at the stance spot
	     (WalkSpeed 0, AutoRotate off, the HRP set each frame so the body
	     orbits the ball as the aim turns), the putter face measured onto the
	     ball (PTR_HeadCentre), the camera over the ball (CameraBeat,
	     Scriptable, 7 back / 4.2 up, pulled in against the walls).
	  2. AIM. Mouse X (cursor locked; Shift fine), A/D or arrows, the left
	     stick (cubic; L1 fine), a touch drag anywhere but the PUTT key. The
	     aim line: white dots to the FIRST rail hit (LINE_MAX at most) and ONE
	     bounce stub at half alpha (GolfCourse.preview: the server's walls).
	  3. POWER. Hold click / R2 / the PUTT key: UI/ShotMeter in its POWER mode
	     (the cursor ping-pongs 0 -> 1 -> 0 over PERIOD, the hatched FORCED
	     end past FORCED_FROM; the hoop and the desk putt are untouched).
	     Release sends { held, aim, at = the server clock }. A tap is no
	     stroke. The back-swing follows the cursor live (GolfPoses).
	  4. THE ROLL, on every screen: FX.GOLF_STROKE carries the 30 Hz samples;
	     a local copy of the ball rolls along them (Catmull-Rom, timed by t0
	     on the server clock; a late packet starts mid-path, never slower),
	     its alignment line turning with the distance, the event sounds.
	     BALL CAM (C / Y / the card's footer): your own roll is the camera's
	     subject, zoom clamped, back 0.6 s after rest.
	  5. THE WORDS. ShotFX's title card on a hole (HOLE IN ONE / EAGLE /
	     BIRDIE / PAR / BOGEY / DOUBLE BOGEY), TAKE THE MULLIGAN and the round
	     card; the quiet grey lines for the obstacles; the cup's sparkle and
	     the flag's lift for everyone; a hole in one nearby goes to the phone.
	  6. THE COURSE, alive on the server clock: the windmill's hub, the lift
	     doors and their LED, the chair, the ticker; the flags go see-through
	     while your ball is near; the board, plaques, flags, signs
	     (SurfaceGuis). The scorecard (UI/Scorecard) on the right rail.

	Studio only: LocalPlayer.BS_GolfProbe (see the bottom).

	GOLF v2 (2026-10-21; docs/MINIGOLF_V2_2026-10-21.md):
	  * The course comes and goes with the phase (out between trading days):
	    it is looked for every second, and when it goes every roll, dot,
	    mover and face goes with it. A parked round: THE FIRM's push on the
	    phone ("PUTTERS DOWN ...").
	  * The holes are spread out: every world point is GolfCourse.at(hole, ...);
	    the aim (addr.yaw) is a WORLD yaw and the preview / the server turn it
	    into the hole's own. The movers' culling is per hole (PERF §26 kept).
	  * Finding the next hole: the NEXT signs at each cup end (an arrow turned
	    toward the next tee) and, while your ball is far, a marker over it
	    (HOLE 3, studs-sized, never screen-sized).
	  * THE METER: a "64%" readout over the cursor and a fill that runs grey ->
	    yellow -> orange -> bright red (ShotMeter POWER mode; GolfCourse.
	    meterColour). The pass's LAST tick shows your previous stroke's power.
	  * Looks: the roll copy carries the ball's trail; a pass holder's make
	    lifts a gold flag.
	  * E near your own ball with the putter in hand: the Putt lane's seat
	    guard already disables empty seats near a held GOLF_PUTTER (reused).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Defs = require(Shared:WaitForChild("InteractDefs"))
local GolfCourse = require(Shared:WaitForChild("GolfCourse"))
local CameraBeat = require(Shared:WaitForChild("CameraBeat"))

local UIFolder = script.Parent:WaitForChild("UI")
local Theme = require(UIFolder:WaitForChild("Theme"))
local Sfx = require(UIFolder:WaitForChild("Sfx"))
local InputHints = require(UIFolder:WaitForChild("InputHints"))
local Screen = require(UIFolder:WaitForChild("Screen"))
local ShotFX = require(UIFolder:WaitForChild("ShotFX"))
local ShotMeter = require(UIFolder:WaitForChild("ShotMeter"))
local HudQueue = require(UIFolder:WaitForChild("HudQueue"))
local Scorecard = require(UIFolder:WaitForChild("Scorecard"))

local GC = (Config.INTERACT :: any).GOLF
if not GC or GC.ENABLED == false then return end

local player = Players.LocalPlayer
local C = Theme.C
local FX = Defs.FX
local ID = Defs.ID
local K = GolfCourse.K
local WHITE = Color3.fromRGB(255, 255, 255)
local GREY = Theme.V8.SOFT
local GOLD = Color3.fromRGB(232, 184, 74)
local NAVY = Color3.fromRGB(27, 39, 80)
local LUCKY = Font.fromEnum(Enum.Font.LuckiestGuy)
local OSWALD = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
local OSWALD_M = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Medium)
local MONO = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Bold)

local AIM = GC.AIM or {}
local CAM = GC.CAMERA or {}
local METER = GC.METER or {}
local PUTTER_CFG = GC.PUTTER or {}
local PERIOD = tonumber(METER.PERIOD) or 2.2
local TAP_TIME = tonumber(METER.TAP_TIME) or 0.12
local FORCED_FROM = tonumber(METER.FORCED_FROM) or 0.88
local ADDRESS_DIST = tonumber(GC.ADDRESS_DIST) or 5
local SEE_DIST = tonumber(GC.SEE_DIST) or 80
local PUTTER = "GOLF_PUTTER"
local BEAT = "golfAddress"

local InteractRequest = Remotes.get("InteractRequest")
local InteractEffect = Remotes.get("InteractEffect")

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

local localFX = Instance.new("Folder")
localFX.Name = "BS_GolfFX"
localFX.Parent = Workspace

local function request(act: string, extra: { [string]: any }?)
	local payload: { [string]: any } = { kind = ID.GOLF_BALL, slot = 2, act = act }
	if extra then
		for k, v in pairs(extra) do payload[k] = v end
	end
	InteractRequest:FireServer(payload)
end

-- ═══════════════════════════════════════════════════════════════════════
-- THE SCREEN: the meter (POWER mode), the PUTT key, the scorecard
-- ═══════════════════════════════════════════════════════════════════════
local gui = Theme.screenGui("BS_GolfShot", 10)
gui.Parent = player:WaitForChild("PlayerGui")
local root = Theme.group(gui, "Root")
Screen.fitRoot(gui, root)
Screen.onChanged(gui, function() Screen.fitRoot(gui, root) end)

local Meter = ShotMeter.new(root)
ShotMeter.setMode(Meter, "power")
ShotMeter.setForced(Meter, FORCED_FROM)
-- GOLF v2 (2026-10-21): the fill goes grey -> yellow -> orange -> bright red with the power
ShotMeter.setRamp(Meter, GolfCourse.meterColour)
local lastStrokeP: number? = nil -- the pass's LAST tick
local ghostShown: number? = nil
local key = ShotMeter.actionKey(root, "PUTT")
key.Name = "PuttKey"
-- touch: a small STEP AWAY under the hint
local away = Instance.new("TextButton")
away.Name = "StepAway"
away.AnchorPoint = Vector2.new(0.5, 0.5)
away.BackgroundColor3 = C.PANEL
away.BackgroundTransparency = 0.2
away.AutoButtonColor = false
away.Text = ""
away.Visible = false
away.Parent = root
do
	local cr = Instance.new("UICorner")
	cr.CornerRadius = UDim.new(0.5, 0)
	cr.Parent = away
	local w = ShotMeter.scaledText(away, "Word", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.86, 0.7), OSWALD, C.INK, 14, 11)
	w.Text = Theme.tracked("STEP AWAY")
end

local card = Scorecard.new(gui, root)
local function fit()
	ShotMeter.fit(gui, Meter, key)
	local mp = Meter.hint.Position
	away.Position = UDim2.fromScale(0.5, mp.Y.Scale + 0.07)
	away.Size = UDim2.fromScale(0.16, 0.06)
	card:fit()
end
fit()
Screen.onChanged(gui, fit)

local asideNow = false
HudQueue.onAside(function(a: boolean) asideNow = a end)

local function toast(text: string)
	if not HudQueue.toast(text, 2.5) then
		ShotFX.callout(gui, root, { title = text, quiet = true, hold = 1.6 })
	end
end

-- ═══════════════════════════════════════════════════════════════════════
-- THE COURSE (found once it is built; the server builds it at boot)
-- ═══════════════════════════════════════════════════════════════════════
local course: Model? = nil
local movers: { any } = {}
local flags: { [number]: any } = {}
local faces: { [Instance]: boolean } = {}
local flagLift: { [number]: number } = {}
local tickerLabel: TextLabel? = nil
local ledLabel: TextLabel? = nil
local courseCentre: Vector3? = nil -- PERF (2026-10-18): set by findCourse
local courseRadius = 0
local lastLedFloor: number? = nil -- PERF (2026-10-18): the LED's last written floor
-- GOLF v2 (2026-10-21): the holes are spread out, so each has its own sphere for the view test
local holeSpheres: { [number]: { c: Vector3, r: number } } = {}
local nextSigns: { any } = {}

local function surface(part: BasePart, dir: Vector3?, pps: number, bg: Color3?, back: boolean?): Frame
	local name = if back then "BS_GolfGuiBack" else "BS_GolfGui"
	local old = part:FindFirstChild(name)
	if old then old:Destroy() end
	local g = Instance.new("SurfaceGui")
	g.Name = name
	g.Face = Defs.bestFace(part, if back and dir then -dir else dir)
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = pps
	g.MaxDistance = 90
	g.LightInfluence = 0
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.ResetOnSpawn = false
	g.Parent = part
	local f = Instance.new("Frame")
	f.Name = "BG"
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = bg or NAVY
	f.BackgroundTransparency = if bg then 0 else 0
	f.BorderSizePixel = 0
	f.Parent = g
	return f
end

local function text(parent: Instance, name: string, s: string, face: Font, colour: Color3, pos: UDim2, size: UDim2,
	maxPx: number, align: Enum.TextXAlignment?): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.Position = pos
	t.Size = size
	t.FontFace = face
	t.TextColor3 = colour
	t.TextWrapped = false
	t.TextScaled = true
	t.Text = s
	t.TextXAlignment = align or Enum.TextXAlignment.Center
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = maxPx
	c.MinTextSize = 6
	c.Parent = t
	t.Parent = parent
	return t
end

-- the board (design §5.4): 504 x 300 on the face, the header above it
local boardFace: { [string]: TextLabel } = {}
local function buildBoard(faceP: BasePart, headerP: BasePart?, dir: Vector3)
	if headerP then
		local h = surface(headerP, dir, 137)
		text(h, "Title", "THE BACK NINE", LUCKY, WHITE, UDim2.fromScale(0.05, 0.08), UDim2.fromScale(0.9, 0.56), 60)
		-- GOLF v2 (2026-10-21): the line says how it works now (the LEGAL joke kept)
		text(h, "Line", Theme.tracked("FIVE HOLES ROUND THE OFFICE. THE OTHER FOUR ARE WITH LEGAL."), OSWALD_M, WHITE,
			UDim2.fromScale(0.05, 0.66), UDim2.fromScale(0.9, 0.26), 18)
	end
	local f = surface(faceP, dir, 137)
	local L = Enum.TextXAlignment.Left
	local function block(x: number, y: number, title: string, key0: string)
		text(f, key0 .. "Cap", Theme.tracked(title), OSWALD, GREY, UDim2.fromScale(x, y), UDim2.fromScale(0.42, 0.08), 16, L)
		boardFace[key0 .. "Num"] = text(f, key0 .. "Num", "-", LUCKY, WHITE, UDim2.fromScale(x, y + 0.09), UDim2.fromScale(0.42, 0.16), 44, L)
		boardFace[key0 .. "Sub"] = text(f, key0 .. "Sub", "", OSWALD, WHITE, UDim2.fromScale(x, y + 0.26), UDim2.fromScale(0.42, 0.08), 18, L)
	end
	block(0.06, 0.05, "BEST ROUND TODAY", "Best")
	block(0.54, 0.05, "HOLES IN ONE TODAY", "Aces")
	block(0.06, 0.45, "ON THE COURSE", "On")
	block(0.54, 0.45, "LAST ROUND", "Last")
	-- GOLF v2 (2026-10-21): the footer tells you the rules of the place
	text(f, "Footer", Theme.tracked("OPEN BETWEEN TRADING DAYS · FOLLOW THE NEXT SIGNS"), OSWALD_M, WHITE,
		UDim2.fromScale(0.05, 0.88), UDim2.fromScale(0.9, 0.07), 14)
	-- the board's own frame line
	local st = Instance.new("UIStroke")
	st.Color = Color3.fromRGB(92, 58, 34)
	st.Thickness = 4
	st.Parent = f
end

local function syncBoard()
	local b = course and course:FindFirstChild("GLF_Board", true)
	if not b or not boardFace.BestNum then return end
	local best = tonumber(b:GetAttribute("BSGolfBest")) or 0
	if best > 0 then
		boardFace.BestNum.Text = tostring(best)
		boardFace.BestNum.TextColor3 = GOLD -- the board's one gold: today's best
		boardFace.BestSub.Text = Theme.tracked(("%s · %s"):format(string.upper(tostring(b:GetAttribute("BSGolfBestLabel") or "")),
			GolfCourse.roundTitle(tonumber(b:GetAttribute("BSGolfBestRel")) or 0)))
	else
		boardFace.BestNum.Text = "-"
		boardFace.BestNum.TextColor3 = WHITE
		boardFace.BestSub.Text = Theme.tracked("NOBODY YET")
	end
	local aces = tonumber(b:GetAttribute("BSGolfAces")) or 0
	boardFace.AcesNum.Text = tostring(aces)
	local last = tostring(b:GetAttribute("BSGolfAceLast") or "")
	boardFace.AcesSub.Text = if aces > 0 and last ~= "" then Theme.tracked("LAST: " .. last) else ""
	local on = tonumber(b:GetAttribute("BSGolfOn")) or 0
	boardFace.OnNum.Text = tostring(on)
	local holes = tostring(b:GetAttribute("BSGolfOnHoles") or "")
	boardFace.OnSub.Text = if on > 0 and holes ~= "" then Theme.tracked("THRU " .. holes) else Theme.tracked("THE COURSE IS FREE")
	local lastN = tonumber(b:GetAttribute("BSGolfLast")) or 0
	if lastN > 0 then
		boardFace.LastNum.Text = tostring(lastN)
		local rel = tonumber(b:GetAttribute("BSGolfLastRel")) or 0
		boardFace.LastSub.Text = Theme.tracked(("%s · %s"):format(string.upper(tostring(b:GetAttribute("BSGolfLastLabel") or "")),
			GolfCourse.roundTitle(rel)))
	else
		boardFace.LastNum.Text = "-"
		boardFace.LastSub.Text = ""
	end
end

local function buildFace(p: BasePart)
	if faces[p] then return end
	faces[p] = true
	local kind = p:GetAttribute("BSGolfFace")
	local dir = p:GetAttribute("BSFaceDir")
	if typeof(dir) ~= "Vector3" then dir = nil end
	local hole = tonumber(p:GetAttribute("BSGolfHole"))
	local h = hole and GolfCourse.HOLES[hole]
	if kind == "board" then
		-- MINI GOLF (2026-10-17): the mesh board's header is an overlay Part (GolfCourseBuild)
		local header = p.Parent and (p.Parent:FindFirstChild("GLF_BoardHeaderGui", true) or p.Parent:FindFirstChild("GLF_BoardHeader", true))
		buildBoard(p, if header and header:IsA("BasePart") then header else nil, dir or Vector3.xAxis)
		syncBoard()
	elseif kind == "plaque" and h then
		local f = surface(p, dir, 200)
		local st = Instance.new("UIStroke")
		st.Color = WHITE
		st.Thickness = 3
		st.Parent = f
		text(f, "Num", tostring(hole), LUCKY, WHITE, UDim2.fromScale(0.05, 0.02), UDim2.fromScale(0.9, 0.36), 60)
		text(f, "Name", Theme.tracked(h.name), OSWALD, WHITE, UDim2.fromScale(0.05, 0.38), UDim2.fromScale(0.9, 0.18), 30)
		text(f, "Par", Theme.tracked(("PAR %d · %.1f STUDS"):format(h.par, GolfCourse.length(hole))), OSWALD, WHITE,
			UDim2.fromScale(0.05, 0.58), UDim2.fromScale(0.9, 0.14), 22)
		-- GOLF v2 (2026-10-21): the plain instruction, white (she read the old jokes as riddles)
		text(f, "How", Theme.tracked(h.how or h.line), OSWALD, WHITE, UDim2.fromScale(0.05, 0.76), UDim2.fromScale(0.9, 0.14), 20)
	elseif kind == "flag" and hole then
		for _, back in ipairs({ false, true }) do
			local f = surface(p, dir, 200, NAVY, back)
			text(f, "Num", tostring(hole), LUCKY, WHITE, UDim2.fromScale(0.1, 0.08), UDim2.fromScale(0.8, 0.84), 70)
		end
	elseif kind == "ticker" then
		local f = surface(p, dir, 120, Color3.fromRGB(8, 10, 16))
		f.ClipsDescendants = true
		-- GOLF v2 (2026-10-21): the ticker says the rule between the prices
		tickerLabel = text(f, "Ticker", "CASH FLOW +2.4%     WAIT FOR THE GAP     STONK +0.8%     WAIT FOR THE GAP     CASH FLOW +2.4%",
			MONO, Color3.fromRGB(94, 242, 154), UDim2.fromScale(0, 0.1), UDim2.fromScale(3, 0.8), 30, Enum.TextXAlignment.Left)
	elseif kind == "led" then
		local f = surface(p, dir, 120, Color3.fromRGB(8, 10, 16))
		-- GOLF v2 (2026-10-21): "UP 34" while shut, GO while the gap lets a ball through
		-- (the ▲ glyph was a risk in RobotoMono)
		ledLabel = text(f, "Floor", "UP 34", MONO, Color3.fromRGB(255, 176, 60), UDim2.fromScale(0.05, 0.1), UDim2.fromScale(0.9, 0.8), 40)
		lastLedFloor = nil -- PERF (2026-10-18): a new label is written on the next frame
	elseif kind == "hr" then
		local f = surface(p, dir, 160, WHITE)
		text(f, "HR", "HR", LUCKY, NAVY, UDim2.fromScale(0.1, 0.04), UDim2.fromScale(0.8, 0.58), 60)
		text(f, "Mind", Theme.tracked("MIND THE CHAIR"), OSWALD, NAVY, UDim2.fromScale(0.04, 0.64), UDim2.fromScale(0.92, 0.3), 20)
	elseif kind == "loopsign" then
		-- GOLF v2 (2026-10-21): "=A1+1" confused her. The hole's name and what to do.
		local f = surface(p, dir, 160, NAVY)
		text(f, "Name", Theme.tracked(("%d · %s"):format(hole or 3, if h then h.name else "CIRCULAR REFERENCE")), OSWALD, WHITE,
			UDim2.fromScale(0.04, 0.06), UDim2.fromScale(0.92, 0.44), 30)
		text(f, "How", Theme.tracked("LOOP THE LOOP · DON'T GO SOFT"), OSWALD, WHITE,
			UDim2.fromScale(0.04, 0.54), UDim2.fromScale(0.92, 0.38), 24)
	elseif kind == "next" and hole then
		-- GOLF v2 (2026-10-21): NEXT · HOLE n · NAME, WHERE, and an arrow toward its tee
		local n = tonumber(p:GetAttribute("BSGolfNext")) or (hole + 1)
		local nh = GolfCourse.HOLES[n]
		if nh then
			local f = surface(p, dir, 160, NAVY)
			local st = Instance.new("UIStroke")
			st.Color = WHITE
			st.Thickness = 3
			st.Parent = f
			text(f, "Next", Theme.tracked("NEXT"), OSWALD, WHITE, UDim2.fromScale(0.06, 0.06), UDim2.fromScale(0.5, 0.22), 22,
				Enum.TextXAlignment.Left)
			text(f, "Hole", Theme.tracked(("HOLE %d · %s"):format(n, nh.name)), OSWALD, WHITE, UDim2.fromScale(0.06, 0.32),
				UDim2.fromScale(0.62, 0.3), 26, Enum.TextXAlignment.Left)
			text(f, "Where", Theme.tracked(nh.where or ""), OSWALD_M, WHITE, UDim2.fromScale(0.06, 0.66), UDim2.fromScale(0.62, 0.24), 20,
				Enum.TextXAlignment.Left)
			-- the arrow: a shaft and a two-stroke head in a holder turned toward the next tee,
			-- as seen by someone reading the sign (the reader looks along -dir)
			local holder = Instance.new("Frame")
			holder.Name = "Arrow"
			holder.AnchorPoint = Vector2.new(0.5, 0.5)
			holder.Position = UDim2.fromScale(0.83, 0.5)
			holder.SizeConstraint = Enum.SizeConstraint.RelativeYY
			holder.Size = UDim2.fromScale(0.8, 0.8)
			holder.BackgroundTransparency = 1
			holder.Parent = f
			local function bar(name: string, pos: UDim2, size: UDim2, rot: number)
				local b = Instance.new("Frame")
				b.Name = name
				b.AnchorPoint = Vector2.new(0.5, 0.5)
				b.Position = pos
				b.Size = size
				b.Rotation = rot
				b.BackgroundColor3 = WHITE
				b.BorderSizePixel = 0
				b.Parent = holder
			end
			bar("Shaft", UDim2.fromScale(0.42, 0.5), UDim2.fromScale(0.7, 0.14), 0)
			bar("HeadA", UDim2.fromScale(0.7, 0.36), UDim2.fromScale(0.42, 0.14), 40)
			bar("HeadB", UDim2.fromScale(0.7, 0.64), UDim2.fromScale(0.42, 0.14), -40)
			local face0 = dir or p.CFrame.LookVector
			local tx, tz = GolfCourse.nextTeeXZ(hole)
			if tx and tz then
				local to = Vector3.new(tx - p.Position.X, 0, tz - p.Position.Z)
				local look = Vector3.new(-face0.X, 0, -face0.Z)
				if look.Magnitude > 1e-3 and to.Magnitude > 1e-3 then
					look = look.Unit
					local right = look:Cross(Vector3.yAxis) -- the reader's right
					local fwd = to.Unit:Dot(look) -- away from the reader: up the sign
					local rgt = to.Unit:Dot(right)
					holder.Rotation = -math.deg(math.atan2(fwd, rgt))
				end
			end
			table.insert(nextSigns, { part = p, hole = hole, next = n })
		end
	elseif kind == "mail" then
		local f = surface(p, dir, 120, Color3.fromRGB(163, 170, 182))
		text(f, "Mail", Theme.tracked("INTERNAL MAIL"), OSWALD, NAVY, UDim2.fromScale(0.08, 0.35), UDim2.fromScale(0.84, 0.25), 30)
	end
end

local function adopt(d: Instance)
	local mk = d:GetAttribute("BSGolfMover")
	if typeof(mk) == "string" then
		local home = d:GetAttribute("BSGolfHome")
		if typeof(home) == "CFrame" then
			local m = { inst = d, kind = mk, home = home, hole = tonumber(d:GetAttribute("BSGolfHole")) or 0,
				axle = d:GetAttribute("BSGolfAxle"), phase = tonumber(d:GetAttribute("BSGolfPhase")) or 0 }
			-- PERF (2026-10-18): each part's frame relative to the mover's pivot, so the
			-- frame step can move every mover in ONE Workspace:BulkMoveTo instead of a
			-- PivotTo per mover (measured: PivotTo was 10.8 ms/s of client Lua idle)
			-- (the server never moves a mover: a part as replicated sits at BSGolfHome)
			m.parts, m.rels, m.has = {}, {}, {}
			for _, p in ipairs(if d:IsA("BasePart") then { d } else d:GetDescendants()) do
				if p:IsA("BasePart") then
					m.has[p] = true
					table.insert(m.parts, p)
					table.insert(m.rels, home:ToObjectSpace(p.CFrame))
				end
			end
			table.insert(movers, m)
			if mk == "flag" then flags[m.hole] = m end
		end
	end
	-- PERF (2026-10-18): a part that replicates in after its mover was adopted joins it
	if d:IsA("BasePart") then
		for _, m in ipairs(movers) do
			if m.has and not m.has[d] and d:IsDescendantOf(m.inst) then
				m.has[d] = true
				table.insert(m.parts, d)
				table.insert(m.rels, m.home:ToObjectSpace(d.CFrame))
			end
		end
	end
	if d:IsA("BasePart") and typeof(d:GetAttribute("BSGolfFace")) == "string" then
		local ok, err = pcall(buildFace, d)
		if not ok then warn("[GolfShot] face: " .. tostring(err)) end
	end
end

-- GOLF v2 (2026-10-21): the course comes and goes with the phase; everything
-- this script made for it goes with it (the rolls, the dots, the movers)
local onCourseGone: (() -> ())? = nil
local function findCourse()
	if course and not course:IsDescendantOf(Workspace) then
		course = nil
		courseCentre, courseRadius = nil, 0
		table.clear(movers)
		table.clear(flags)
		table.clear(faces)
		table.clear(holeSpheres)
		table.clear(nextSigns)
		table.clear(boardFace)
		tickerLabel, ledLabel, lastLedFloor = nil, nil, nil
		if onCourseGone then pcall(onCourseGone) end
	end
	local map = Workspace:FindFirstChild("BrokeStreet_Map")
	-- not a deep search every second: the builder parents it to Furnishings (or the map)
	local furn = map and map:FindFirstChild("Furnishings")
	local m = (furn and furn:FindFirstChild("GLF_Course")) or (map and map:FindFirstChild("GLF_Course"))
	if m and m:IsA("Model") and m ~= course then
		course = m
		-- PERF (2026-10-18): the course's bounding sphere, for the view test in stepCourse
		local okB, cf, size = pcall(function() return m:GetBoundingBox() end)
		if okB then
			courseCentre, courseRadius = cf.Position, size.Magnitude / 2
		end
		-- GOLF v2 (2026-10-21): and one per hole (the course now spans the office)
		table.clear(holeSpheres)
		for _, hm in ipairs(m:GetChildren()) do
			local i = tonumber(hm:GetAttribute("BSGolfHole"))
			if i and hm:IsA("Model") then
				local okH, hcf, hsize = pcall(function() return hm:GetBoundingBox() end)
				if okH then holeSpheres[i] = { c = hcf.Position, r = hsize.Magnitude / 2 } end
			end
		end
		table.clear(movers)
		table.clear(flags)
		for _, d in ipairs(m:GetDescendants()) do adopt(d) end
		m.DescendantAdded:Connect(function(d) task.defer(adopt, d) end)
		local b = m:FindFirstChild("GLF_Board", true)
		if b then
			b.AttributeChanged:Connect(syncBoard)
			syncBoard()
		end
	end
end
task.spawn(function()
	while true do
		local ok, err = pcall(findCourse)
		if not ok then warn("[GolfShot] findCourse: " .. tostring(err)) end
		task.wait(1)
	end
end)

local function setPivot(inst: Instance, cf: CFrame)
	if inst:IsA("Model") then
		inst:PivotTo(cf)
	elseif inst:IsA("BasePart") then
		inst.CFrame = cf
	end
end

-- the movers on the server clock (every screen agrees, nothing replicates)
local chairMid = (GolfCourse.obst("CHAIR", "V0") + GolfCourse.obst("CHAIR", "V1")) / 2
-- GOLF v2 (2026-10-21): the doors and the chair slide along their hole's v, wherever it points
local function vAxis(hole: number): Vector3
	if not GolfCourse.HOLES[hole] then return Vector3.zAxis end
	return GolfCourse.vec(hole, 0, 0, 1)
end
--[[
	PERF (2026-10-18): the course is in view? A cone round the camera's look
	that holds the whole view (the half-diagonal of the frustum) against the
	course's bounding sphere, plus a far cut past the office's own diagonal.
	Every mover is a pure function of the server clock, so a course that comes
	back into view is drawn right on that very frame: nothing pops.
]]
local CULL_FAR = 170
local function sphereInView(centre: Vector3?, radius: number): boolean
	local cam = Workspace.CurrentCamera
	if not centre or not cam then return true end
	local cf = cam.CFrame
	local rel = centre - cf.Position
	local dist = rel.Magnitude
	local r = radius + 4
	if dist <= r then return true end
	if dist > CULL_FAR + r then return false end
	local vp = cam.ViewportSize
	local aspect = if vp.Y > 0 then vp.X / vp.Y else 1.78
	local halfV = math.rad(cam.FieldOfView) / 2
	local halfDiag = math.atan(math.tan(halfV) * math.sqrt(1 + aspect * aspect))
	local ang = math.acos(math.clamp(cf.LookVector:Dot(rel / dist), -1, 1))
	return ang <= halfDiag + math.asin(math.min(r / dist, 1)) + 0.05
end
local function courseInView(): boolean
	return sphereInView(courseCentre, courseRadius)
end

-- PERF (2026-10-18): one batch per frame (parts, frames) for Workspace:BulkMoveTo
local bulkParts: { BasePart } = {}
local bulkFrames: { CFrame } = {}
local function movePivot(m: any, cf: CFrame)
	local parts = m.parts
	if not parts or #parts == 0 then
		setPivot(m.inst, cf)
		return
	end
	for i, p in ipairs(parts) do
		if p.Parent then
			table.insert(bulkParts, p)
			table.insert(bulkFrames, cf * m.rels[i])
		end
	end
end

local NEAR_PAD = 20 -- PERF (2026-10-18): inside the course's sphere + this, every frame
local farAcc = 0
local holeSeen: { [number]: boolean } = {}
local function stepCourse(T: number, myBall: Vector3?, dt: number?)
	if not course then return end
	-- PERF (2026-10-18): nothing to move or write while the course is out of view
	-- GOLF v2 (2026-10-21): per hole now (the five are spread round the office)
	local cam = Workspace.CurrentCamera
	local anySeen, anyNear = false, false
	for i = 1, #GolfCourse.HOLES do
		local s = holeSpheres[i]
		local seen = if s then sphereInView(s.c, s.r) else courseInView()
		holeSeen[i] = seen
		if seen then
			anySeen = true
			local c = if s then s.c else courseCentre
			local r = if s then s.r else courseRadius
			if not (cam and c) or (cam.CFrame.Position - c).Magnitude <= r + NEAR_PAD then anyNear = true end
		end
	end
	if not anySeen then return end
	-- PERF (2026-10-18): seen from across the office (not playing, not watching from
	-- the rail) the movers step at 30 Hz: a move costs ~25 us + ~3 us a part per
	-- call on desktop, a whole frame's batch ~150 us (measured), and the windmill
	-- and the chair read the same at 30 Hz from 30+ studs
	if not anyNear then
		farAcc += dt or (1 / 60)
		if farAcc < 1 / 30 then return end
		farAcc = 0
	end
	table.clear(bulkParts)
	table.clear(bulkFrames)
	for _, m in ipairs(movers) do
		local inst = m.inst
		if not inst.Parent then continue end
		if holeSeen[m.hole] == false then continue end -- GOLF v2: this hole is out of view
		if m.kind == "hub" then
			local axle = if typeof(m.axle) == "CFrame" then m.axle else CFrame.new(m.home.Position)
			-- MINI GOLF (2026-10-17): + phase (the mesh's blades are authored as an X: -pi/4)
			movePivot(m, axle * CFrame.Angles(0, 0, GolfCourse.bladeAngle(T) + m.phase) * axle:Inverse() * m.home)
		elseif m.kind == "doorL" or m.kind == "doorR" then
			local g = GolfCourse.doorGap(T)
			local s = if m.kind == "doorL" then -1 else 1
			-- PERF (2026-10-18): the doors rest shut or open most of the cycle: write on change
			if m.lastG ~= g then
				m.lastG = g
				movePivot(m, m.home + vAxis(m.hole) * (s * g / 2))
			end
		elseif m.kind == "chair" then
			local v = GolfCourse.chairAt(T)
			if m.lastV ~= v then
				m.lastV = v
				movePivot(m, m.home + vAxis(m.hole) * (v - chairMid))
			end
		elseif m.kind == "flag" then
			local lift = 0
			local at = flagLift[m.hole]
			if at then
				local x = os.clock() - at
				if x < 1.2 then
					lift = 0.6 * math.sin(math.min(x / 0.15, 1) * math.pi / 2) * math.max(0, 1 - math.max(x - 0.35, 0) / 0.85)
				else
					flagLift[m.hole] = nil
				end
			end
			-- PERF (2026-10-18): a flag stands still except for its 1.2 s lift: write on change
			if m.lastLift ~= lift then
				m.lastLift = lift
				movePivot(m, m.home + Vector3.new(0, lift, 0))
			end
			-- see-through while your own ball is near its cup
			local h = GolfCourse.HOLES[m.hole]
			local near = false
			if myBall and h then
				local cup = GolfCourse.at(m.hole, h.cup[1], h.cup[2], 0)
				near = Vector3.new(myBall.X - cup.X, 0, myBall.Z - cup.Z).Magnitude < 3
			end
			local alpha = if near then 0.5 else 0
			if m.alpha ~= alpha then
				m.alpha = alpha
				for _, p in ipairs(if inst:IsA("BasePart") then { inst } else inst:GetDescendants()) do
					if p:IsA("BasePart") then p.LocalTransparencyModifier = alpha end
				end
			end
		end
	end
	if #bulkParts > 0 then
		Workspace:BulkMoveTo(bulkParts, bulkFrames, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(bulkParts)
		table.clear(bulkFrames)
	end
	-- PERF (2026-10-18): the lift's floor changes a few times a cycle: write on change
	-- GOLF v2 (2026-10-21): GO (green) while a ball would get through, else UP n (amber)
	local go = GolfCourse.doorGap(T) >= GolfCourse.obst("LIFT", "MIN_GAP")
	local floor = if go then -1 else GolfCourse.liftFloor(T)
	if ledLabel and holeSeen[4] ~= false and floor ~= lastLedFloor then
		lastLedFloor = floor
		ledLabel.Text = if go then "GO" else ("UP %d"):format(floor)
		ledLabel.TextColor3 = if go then Color3.fromRGB(94, 242, 154) else Color3.fromRGB(255, 176, 60)
	end
	if tickerLabel and holeSeen[2] ~= false then
		local x = (T * 0.08) % 1
		tickerLabel.Position = UDim2.fromScale(-x * 1.5, 0.1)
	end
end

-- ═══════════════════════════════════════════════════════════════════════
-- THE AIM LINE: pooled dots
-- ═══════════════════════════════════════════════════════════════════════
local dots: { BasePart } = {}
local function dot(i: number): BasePart
	local d = dots[i]
	if d then return d end
	local p = Instance.new("Part")
	p.Name = "AimDot"
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.one * 0.12
	p.Color = WHITE
	p.Material = Enum.Material.Neon
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Parent = localFX
	dots[i] = p
	return p
end
local function hideDots(from: number)
	for i = from, #dots do dots[i].Transparency = 1 end
end
local dotCount = 0
-- GOLF v2 (2026-10-21): `yaw` is the world aim; the preview runs in the hole's frame
local function drawLine(hole: number, u: number, v: number, yaw: number)
	local pre = GolfCourse.preview(hole, { u, v }, GolfCourse.yawToLocal(hole, yaw))
	local n = 0
	local step = 0.42
	local function run(a: { number }, b: { number }, alpha: number)
		local du, dv = b[1] - a[1], b[2] - a[2]
		local len = math.sqrt(du * du + dv * dv)
		local k = math.floor(len / step)
		for j = 1, k do
			n += 1
			local d = dot(n)
			local f = j * step / len
			d.CFrame = CFrame.new(GolfCourse.at(hole, a[1] + du * f, a[2] + dv * f, -0.12))
			d.Transparency = alpha
		end
	end
	run(pre.from, pre.to, 0)
	if pre.bounce then run(pre.to, pre.bounce, 0.55) end
	hideDots(n + 1)
	dotCount = n
	return pre
end

-- ═══════════════════════════════════════════════════════════════════════
-- ADDRESS, AIM, POWER
-- ═══════════════════════════════════════════════════════════════════════
type Addr = {
	hole: number, u: number, v: number, ball: Vector3, yaw: number, stroke: number, par: number, name: string,
	cap: number, lie: string, at: number, corr: Vector3, frames: number, saved: any,
}
local addr: Addr? = nil
local charging: { t0: number, at: number }? = nil
local frozen: { at: number, p: number }? = nil
local ballCam = CAM.BALL_CAM ~= false
-- (2026-10-18): one source of truth. Every flip (C / ButtonY, the card's
-- camera button, the dev panel, the probe) goes through flipBallCam, which
-- writes the local AND BS_GolfBallCam; a write to the attribute from
-- anywhere else is read back into the local.
local function setBallCam(on: boolean)
	ballCam = on
	if player:GetAttribute("BS_GolfBallCam") ~= on then player:SetAttribute("BS_GolfBallCam", on) end
end
local function flipBallCam(): boolean
	setBallCam(not ballCam)
	return ballCam
end
setBallCam(ballCam)
player:GetAttributeChangedSignal("BS_GolfBallCam"):Connect(function()
	local v = player:GetAttribute("BS_GolfBallCam")
	if type(v) == "boolean" then ballCam = v end
end)
local camCF: CFrame? = nil

local function myChar(): (Model?, BasePart?, Humanoid?)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return char, (if hrp and hrp:IsA("BasePart") then hrp else nil), hum
end

local function setLocalPose(pose: string?, p: number?)
	local char = player.Character
	if not char then return end
	char:SetAttribute("BS_GolfLocalPose", pose)
	char:SetAttribute("BS_GolfLocalAt", if pose then serverNow() else nil)
	char:SetAttribute("BS_GolfLocalP", p)
end

local function myBallPart(): BasePart?
	local f = Workspace:FindFirstChild("BS_Golf")
	local balls = f and f:FindFirstChild("Balls")
	local b = balls and balls:FindFirstChild("Ball_" .. player.Name)
	return if b and b:IsA("BasePart") then b else nil
end

local function leave(silent: boolean?)
	local a = addr
	if not a then return end
	addr = nil
	charging = nil
	if not silent then request("leave") end
	local _, _, hum = myChar()
	if hum and a.saved then
		hum.WalkSpeed = a.saved.walk
		hum.AutoRotate = a.saved.rotate
	end
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	CameraBeat.release(BEAT)
	camCF = nil
	hideDots(1)
	setLocalPose(nil)
end

local function onReady(p: any)
	if typeof(p.ball) ~= "Vector3" then return end
	local _, _, hum = myChar()
	if not hum then return end
	local cam = CameraBeat.take(BEAT, 900, function() leave(false) end)
	if not cam then
		request("leave")
		return
	end
	cam.CameraType = Enum.CameraType.Scriptable
	local prev = addr
	addr = {
		hole = tonumber(p.hole) or 1,
		u = tonumber(p.u) or 0,
		v = tonumber(p.v) or 0,
		ball = p.ball,
		yaw = tonumber(p.aim) or 0,
		stroke = tonumber(p.stroke) or 1,
		par = tonumber(p.par) or 2,
		name = tostring(p.name or ""),
		cap = tonumber(p.cap) or 1,
		lie = tostring(p.lie or "FELT"),
		at = os.clock(),
		corr = if prev then prev.corr else Vector3.zero,
		frames = 0,
		saved = if prev then prev.saved else { walk = hum.WalkSpeed, rotate = hum.AutoRotate },
	}
	charging, frozen = nil, nil
	hum.WalkSpeed = 0
	hum.AutoRotate = false
	ShotFX.dismiss(root)
	setLocalPose("ADDRESS")
end

local function startCharge()
	local a = addr
	if not a or charging then return end
	ShotFX.dismiss(root)
	charging = { t0 = os.clock(), at = serverNow() }
	request("charge")
	setLocalPose("CHARGE")
end

local function release()
	local c = charging
	charging = nil
	local a = addr
	if not c or not a then return end
	local held = os.clock() - c.t0
	if held < TAP_TIME then
		request("cancel")
		setLocalPose("ADDRESS")
		return
	end
	local p = ShotMeter.pingPong(held, PERIOD) * a.cap
	request("stroke", { held = held, aim = a.yaw, at = serverNow() })
	setLocalPose("STRIKE", p)
	frozen = { at = os.clock(), p = p }
	-- GOLF v2 (2026-10-21): the readout over the cursor holds the % for the 0.7 s
	-- freeze, so no second "64%" flash above it
	lastStrokeP = p
	-- off the ball: the server has it now (it set addressed = false)
	local saved = a.saved
	addr = nil
	local _, _, hum = myChar()
	if hum and saved then
		hum.WalkSpeed = saved.walk
		hum.AutoRotate = saved.rotate
	end
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	CameraBeat.release(BEAT)
	camCF = nil
	hideDots(1)
end

local function hintText(): string
	if InputHints.isTouch() then return "DRAG TO AIM  ·  HOLD PUTT  ·  LET GO TO STRIKE" end
	if InputHints.isGamepad() then return "STICK TO AIM (L1: FINE)  ·  HOLD R2  ·  B TO STEP AWAY" end
	return "MOUSE TO AIM (SHIFT: FINE)  ·  HOLD CLICK  ·  RIGHT-CLICK TO STEP AWAY"
end

-- input
local mouseHeld = false
local keyInput: InputObject? = nil
local stick = Vector2.zero
local fineHeld = false

local function rot(deg: number)
	local a = addr
	if a then a.yaw += math.rad(deg) end
end

local function isMine(b: Instance?): boolean
	return b ~= nil and b:GetAttribute("BSGolfOwner") == player.Name
end

-- GOLF v2 (2026-10-21): a mesh-skinned ball's own part is invisible (PropMesh hide);
-- it is shown when any of its parts is (the server hides them all for a roll)
local function ballShown(b: BasePart): boolean
	if b.Transparency < 1 then return true end
	for _, d in ipairs(b:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 1 then return true end
	end
	return false
end

UserInputService.InputBegan:Connect(function(io: InputObject, processed: boolean)
	local kc = io.KeyCode
	if kc == Enum.KeyCode.C or kc == Enum.KeyCode.ButtonY then
		if not processed and player:GetAttribute("BSGolfOn") then
			flipBallCam() -- (2026-10-18): through the one setter
		end
		return
	end
	if kc == Enum.KeyCode.ButtonL1 or kc == Enum.KeyCode.LeftShift or kc == Enum.KeyCode.RightShift then
		fineHeld = true
	end
	if not addr then
		-- a click near your own ball, putter in hand: step up to it
		if io.UserInputType == Enum.UserInputType.MouseButton1 and not processed and not InputHints.isTouch() then
			local char, hrp = myChar()
			local b = myBallPart()
			if char and hrp and b and isMine(b) and char:FindFirstChild(PUTTER) and ballShown(b) then
				if Vector3.new(hrp.Position.X - b.Position.X, 0, hrp.Position.Z - b.Position.Z).Magnitude <= ADDRESS_DIST then
					request("address")
				end
			end
		end
		return
	end
	if io.UserInputType == Enum.UserInputType.MouseButton1 then
		if processed or InputHints.isTouch() then return end
		mouseHeld = true
		startCharge()
	elseif kc == Enum.KeyCode.ButtonR2 then
		startCharge()
	elseif io.UserInputType == Enum.UserInputType.MouseButton2 then
		leave()
	elseif (kc == Enum.KeyCode.ButtonB or kc == Enum.KeyCode.W or kc == Enum.KeyCode.S) and not processed then
		leave() -- a walking key steps away (A / D aim)
	end
end)

UserInputService.InputEnded:Connect(function(io: InputObject)
	local kc = io.KeyCode
	if kc == Enum.KeyCode.ButtonL1 or kc == Enum.KeyCode.LeftShift or kc == Enum.KeyCode.RightShift then
		fineHeld = false
	end
	if io.UserInputType == Enum.UserInputType.MouseButton1 and mouseHeld then
		mouseHeld = false
		if charging then release() end
	elseif kc == Enum.KeyCode.ButtonR2 then
		if charging then release() end
	elseif io == keyInput then
		keyInput = nil
		key.BackgroundColor3 = C.PANEL
		if charging then release() end
	end
end)

UserInputService.InputChanged:Connect(function(io: InputObject, processed: boolean)
	if not addr then return end
	local t = io.UserInputType
	if t == Enum.UserInputType.MouseMovement then
		local rate = (tonumber(AIM.MOUSE_DEG_PX) or 0.25) * (if fineHeld then (tonumber(AIM.FINE) or 0.25) else 1)
		rot(io.Delta.X * rate)
	elseif t == Enum.UserInputType.Touch then
		if io == keyInput or processed then return end
		rot(io.Delta.X * (tonumber(AIM.TOUCH_DEG_PX) or 0.3))
	elseif io.KeyCode == Enum.KeyCode.Thumbstick1 then
		stick = Vector2.new(io.Position.X, io.Position.Y)
	end
end)

key.InputBegan:Connect(function(io: InputObject)
	local t = io.UserInputType
	if t ~= Enum.UserInputType.Touch and t ~= Enum.UserInputType.MouseButton1 then return end
	if keyInput or not addr then return end
	keyInput = io
	key.BackgroundColor3 = C.FIELD
	startCharge()
end)
away.Activated:Connect(function() leave() end)

card.onQuit = function()
	leave(true)
	request("quit")
end
card.onCam = function() flipBallCam() end -- (2026-10-18): through the one setter
-- TESTER (2026-10-18): the dev panel's TOGGLE BALL CAM (UI/Tester bumps a
-- LOCAL attribute; a client attribute never replicates). BS_GolfBallCam is
-- read back for the panel's log.
player:GetAttributeChangedSignal("BS_DevBallCamFlip"):Connect(function()
	flipBallCam()
end)

-- ═══════════════════════════════════════════════════════════════════════
-- THE ROLLS (every client): a local copy along the server's samples
-- ═══════════════════════════════════════════════════════════════════════
type Roll = {
	p: any, ball: BasePart, mine: boolean, spin: number, last: Vector3, fired: number,
	ends: number, told: boolean, res: any, real: BasePart?,
}
local rolls: { Roll } = {}
local camBack: { at: number, zoom: number }? = nil
local savedZoom: number? = nil

local function tintOf(order: number): Color3
	local t = GolfCourse.BALL_TINTS[((order - 1) % #GolfCourse.BALL_TINTS) + 1]
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function copyBall(p: any): BasePart
	local f = Workspace:FindFirstChild("BS_Golf")
	local balls = f and f:FindFirstChild("Balls")
	local real = balls and balls:FindFirstChild("Ball_" .. tostring(p.who))
	local b: BasePart? = nil
	if real and real:IsA("BasePart") then
		local ok, c = pcall(function() return real:Clone() end)
		if ok and c then
			b = c :: BasePart
			CollectionService:RemoveTag(c, Defs.TAG)
			for _, d in ipairs(c:GetDescendants()) do
				if d:IsA("ProximityPrompt") or d:IsA("BaseScript") or d:IsA("SurfaceGui") then d:Destroy() end
				if d:IsA("BasePart") then d.LocalTransparencyModifier = 0 end
			end
			for _, k in ipairs({ Defs.ATTR_KIND, "BSGolfOwner", "BSGolfRole", Defs.ATTR_PROMPT_PART }) do c:SetAttribute(k, nil) end
		end
	end
	if not b then
		local s = Instance.new("Part")
		s.Shape = Enum.PartType.Ball
		s.Size = Vector3.one * (K(nil, "BALL_R") * 2)
		s.Color = tintOf(tonumber(p.order) or 1)
		s.Material = Enum.Material.SmoothPlastic
		b = s
	end
	local ball = b :: BasePart
	-- the copy shows whatever the real ball's skin was; the real one may be mid-hide
	local hasSkin = ball:FindFirstChildWhichIsA("Model") ~= nil
	ball.Transparency = if hasSkin then 1 else 0
	if not hasSkin then
		for _, d in ipairs(ball:GetChildren()) do
			if d:IsA("BasePart") then d.Transparency = 0 end
		end
	else
		for _, d in ipairs(ball:GetDescendants()) do
			if d:IsA("BasePart") and d ~= ball then d.Transparency = 0 end
		end
	end
	ball.Name = "Roll_" .. tostring(p.who)
	ball.LocalTransparencyModifier = 0
	ball.Anchored = true
	ball.CanCollide, ball.CanQuery, ball.CanTouch = false, false, false
	ball.Parent = localFX
	return ball
end

-- the samples: (u, v, h) at index i (0-based), clamped
local function sampleAt(pts: { number }, i: number): Vector3
	local n = #pts // 3
	i = math.clamp(i, 0, n - 1)
	return Vector3.new(pts[i * 3 + 1], pts[i * 3 + 3], pts[i * 3 + 2]) -- (u, h, v)
end

local function catmull(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: number): Vector3
	local t2, t3 = t * t, t * t * t
	return 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3)
end

local function posAt(pts: { number }, tau: number, hole: number): Vector3
	local hz = K("PHYS", "SAMPLE_HZ")
	local f = math.max(tau, 0) * hz
	local i = math.floor(f)
	local q = catmull(sampleAt(pts, i - 1), sampleAt(pts, i), sampleAt(pts, i + 1), sampleAt(pts, i + 2), f - i)
	return GolfCourse.at(hole, q.X, q.Z, q.Y) -- GOLF v2: the roll's own hole frame
end

local function volumeAt(at: Vector3): number
	local cam = Workspace.CurrentCamera
	if not cam then return 1 end
	return math.clamp(1 - (cam.CFrame.Position - at).Magnitude / 60, 0.15, 1)
end

local EV_SOUND = { rail = "GOLF_RAIL", blade = "GOLF_BLADE", door = "GOLF_RAIL", chair = "GOLF_CHAIR", loop = "GOLF_LOOP",
	loopfail = "GOLF_LOOP", pit = "GOLF_SHRED", land = "GOLF_TAP", lip = "GOLF_RAIL", cup = "GOLF_CUP", ramp = "GOLF_TAP" }

-- GOLF v2 (2026-10-21): THE CORNER OFFICE COURSE PASS's gold flag: the pennant
-- goes gold for its lift when a pass holder holes out, then back to navy
local GOLD_FLAG = Color3.fromRGB(232, 184, 74)
local function goldFlag(hole: number)
	local m = flags[hole]
	if not m then return end
	local guis = {}
	for _, d in ipairs(m.inst:GetDescendants()) do
		if d:IsA("SurfaceGui") then
			local bg = d:FindFirstChild("BG")
			if bg and bg:IsA("Frame") then
				table.insert(guis, bg)
				bg.BackgroundColor3 = GOLD_FLAG
				local num = bg:FindFirstChild("Num")
				if num and num:IsA("TextLabel") then num.TextColor3 = NAVY end
			end
		end
	end
	task.delay(1.4, function()
		for _, bg in ipairs(guis) do
			if bg.Parent then
				bg.BackgroundColor3 = NAVY
				local num = bg:FindFirstChild("Num")
				if num and num:IsA("TextLabel") then num.TextColor3 = WHITE end
			end
		end
	end)
end

local function cupBurst(hole: number, gold: boolean, goldenFlag: boolean?)
	local h = GolfCourse.HOLES[hole]
	if not h then return end
	local at = GolfCourse.at(hole, h.cup[1], h.cup[2], 0, K(nil, "FELT_Y") + 0.02)
	local r = K(nil, "CUP_R")
	ShotFX.sparkle(at, { gold = gold, dir = "up", radius = r, count = 18, size = 0.08, speed = 3.5, life = 0.55 })
	ShotFX.sparkle(at, { puff = true, gold = gold, dir = "up", radius = r * 0.6, count = 5, size = 0.25, speed = 1, life = 0.5 })
	flagLift[hole] = os.clock()
	if goldenFlag then goldFlag(hole) end
	Sfx.play("GOLF_FLAG", volumeAt(at) * 0.6)
end

-- GOLF v2 (2026-10-21): a skin's trail on the rolling copy (Config.INTERACT.GOLF.SKINS)
local function addTrail(ball: BasePart, id: any)
	local S = typeof(id) == "string" and (GC.SKINS or {})[id]
	if not S or not S.trail then return end
	local r = K(nil, "BALL_R")
	local a0 = Instance.new("Attachment")
	a0.Name = "TrailA"
	a0.Position = Vector3.new(0, r * 0.6, 0)
	a0.Parent = ball
	local a1 = Instance.new("Attachment")
	a1.Name = "TrailB"
	a1.Position = Vector3.new(0, -r * 0.6, 0)
	a1.Parent = ball
	local tr = Instance.new("Trail")
	tr.Name = "GolfTrail"
	tr.Attachment0, tr.Attachment1 = a0, a1
	local c0 = S.trail[1] or { 255, 255, 255 }
	local c1 = S.trail[2] or c0
	tr.Color = ColorSequence.new(Color3.fromRGB(c0[1], c0[2], c0[3]), Color3.fromRGB(c1[1], c1[2], c1[3]))
	tr.Transparency = NumberSequence.new(tonumber(S.alpha) or 0.25, 1)
	tr.Lifetime = tonumber(S.life) or 0.45
	tr.MinLength = 0.05
	tr.FaceCamera = true
	tr.LightEmission = tonumber(S.glow) or 0
	tr.WidthScale = NumberSequence.new(1, 0.2)
	tr.Parent = ball
end

local function onStroke(p: any)
	if typeof(p.pts) ~= "table" or #p.pts < 3 then return end
	if not course then return end -- GOLF v2: the course went (the bell) before the packet came
	local mine = p.who == player.Name
	local cam = Workspace.CurrentCamera
	local hole = tonumber(p.hole) or 1
	local start = GolfCourse.at(hole, p.pts[1], p.pts[2], p.pts[3])
	if not mine and cam and (cam.CFrame.Position - start).Magnitude > SEE_DIST then return end
	-- one roll per golfer
	for i = #rolls, 1, -1 do
		if rolls[i].p.who == p.who then
			rolls[i].ball:Destroy()
			table.remove(rolls, i)
		end
	end
	local ball = copyBall(p)
	ball.CFrame = CFrame.new(start)
	pcall(addTrail, ball, ball:GetAttribute("BSGolfTrail"))
	local real = myBallPart()
	if not mine then
		local f = Workspace:FindFirstChild("BS_Golf")
		local balls = f and f:FindFirstChild("Balls")
		local r = balls and balls:FindFirstChild("Ball_" .. tostring(p.who))
		real = if r and r:IsA("BasePart") then r else nil
	end
	-- the real ball, hidden here at once (the server hides it a round trip later)
	if real then
		real.LocalTransparencyModifier = 1
		for _, d in ipairs(real:GetDescendants()) do
			if d:IsA("BasePart") then d.LocalTransparencyModifier = 1 end
		end
	end
	local dur = tonumber(p.dur) or 2
	local res = { ev = p.ev or {}, outcome = p.outcome, rest = p.rest or { 0, 0 }, lip = p.lip == true }
	table.insert(rolls, {
		p = p, ball = ball, mine = mine, spin = 0, last = start, fired = 0,
		ends = (tonumber(p.t0) or serverNow()) + dur, told = false, res = res, real = real,
	})
	if mine and ballCam and cam and not CameraBeat.held() then
		savedZoom = savedZoom or player.CameraMaxZoomDistance
		player.CameraMaxZoomDistance = math.min(player.CameraMaxZoomDistance, tonumber(CAM.ZOOM_MAX) or 14)
		cam.CameraSubject = ball
		camBack = nil
	end
end

local function endRoll(r: Roll)
	if r.real and r.real.Parent then
		r.real.LocalTransparencyModifier = 0
		for _, d in ipairs(r.real:GetDescendants()) do
			if d:IsA("BasePart") then d.LocalTransparencyModifier = 0 end
		end
	end
	if r.mine then camBack = { at = os.clock() + 0.6, zoom = savedZoom or 0 } end
	r.ball:Destroy()
end

local function stepRolls()
	if #rolls == 0 then return end
	local T = serverNow()
	for i = #rolls, 1, -1 do
		local r = rolls[i]
		local p = r.p
		local tau = T - (tonumber(p.t0) or T)
		if not r.ball.Parent or T > r.ends + 0.35 then
			endRoll(r)
			table.remove(rolls, i)
			continue
		end
		local pos = posAt(p.pts, tau, tonumber(p.hole) or 1)
		local rr = K(nil, "BALL_R")
		local mv = pos - r.last
		local flat = Vector3.new(mv.X, 0, mv.Z)
		if flat.Magnitude > 1e-4 then
			r.spin += flat.Magnitude / rr
			local axis = flat.Unit:Cross(Vector3.yAxis)
			r.ball.CFrame = CFrame.new(pos) * CFrame.fromAxisAngle(axis, -r.spin)
		else
			r.ball.CFrame = CFrame.new(pos) * (r.ball.CFrame - r.ball.CFrame.Position)
		end
		r.last = pos
		-- the events: sounds, the cup
		local ev = p.ev or {}
		while r.fired < #ev and (tonumber(ev[r.fired + 1].t) or 0) <= tau do
			r.fired += 1
			local e = ev[r.fired]
			local snd = EV_SOUND[tostring(e.kind)]
			if snd then Sfx.play(snd, volumeAt(pos)) end
			if e.kind == "cup" then
				-- the cup's burst for everyone who sees the roll: gold only on a hole in one
				cupBurst(tonumber(p.hole) or 1, tonumber(p.stroke) == 1, r.ball:GetAttribute("BSGolfGoldFlag") == true)
			end
		end
		-- the striker's quiet line when it stops
		if r.mine and not r.told and tau >= (tonumber(p.dur) or 0) then
			r.told = true
			local title, sub = GolfCourse.quietLine(tonumber(p.hole) or 1, r.res)
			if title then
				ShotFX.callout(gui, root, { title = title, sub = sub, quiet = true, hold = 1.4 })
			end
		end
	end
end

-- the hole's word (design §5.2)
local function onHoled(p: any)
	local hole = tonumber(p.hole) or 1
	local gold = p.gold == true
	-- (the cup's burst and the flag's lift came with the roll's own "cup" event)
	if p.who ~= player.Name then
		-- a hole in one nearby: one line, into the phone (the flavour lane)
		if p.word == "HOLE IN ONE" then
			local cam = Workspace.CurrentCamera
			local cup = p.cup
			if cam and typeof(cup) == "Vector3" and (cam.CFrame.Position - cup).Magnitude <= SEE_DIST then
				HudQueue.flavour({ from = "THE BACK NINE",
					text = ("%s MADE A HOLE IN ONE ON %s."):format(string.upper(tostring(p.label or "SOMEONE")), tostring(p.name or "THE COURSE")) })
			end
		end
		return
	end
	local strokes = tonumber(p.strokes) or 0
	local chip: { any } = {}
	local luck = tonumber(p.luck) or 0
	if luck > 0 then
		-- GOLF v2 (2026-10-21): luck earned between days is paid at the bell
		table.insert(chip, { text = if p.noLuck == "bell" then "LUCK AT THE BELL" else "LUCK", tone = "label" })
		table.insert(chip, { text = ("+%ds"):format(luck), tone = "gold" })
		table.insert(chip, { text = "·", tone = "dot" })
	end
	if p.capped then
		chip = { { text = tostring(p.villain or "THE COURSE"), tone = "label" }, { text = "·", tone = "dot" }, { text = "UNDEFEATED", tone = "value" } }
		ShotFX.callout(gui, root, {
			title = "TAKE THE MULLIGAN",
			sub = ("HOLE %d  ·  %s  ·  SCORED %d"):format(hole, tostring(p.name or ""), strokes),
			quiet = true,
			chip = chip,
			hold = 2.2,
		})
		return
	end
	table.insert(chip, { text = "ROUND", tone = "label" })
	table.insert(chip, { text = GolfCourse.relLabel(tonumber(p.rel) or 0), tone = "value" })
	table.insert(chip, { text = "·", tone = "dot" })
	table.insert(chip, { text = "THRU", tone = "label" })
	table.insert(chip, { text = tostring(tonumber(p.thru) or hole), tone = "value" })
	ShotMeter.hideFlash(Meter)
	lastStrokeP = nil -- GOLF v2: a new hole, a new LAST
	ShotFX.callout(gui, root, {
		title = tostring(p.word or "PAR"),
		sub = ("HOLE %d  ·  %s  ·  %d STROKE%s"):format(hole, tostring(p.name or ""), strokes, if strokes == 1 then "" else "S"),
		gold = gold,
		chip = chip,
	})
	local par = tonumber(p.par) or 2
	if strokes <= par then
		local S = GC.SHAKE or {}
		local m = if p.word == "HOLE IN ONE" then (tonumber(S.ACE) or 1.6) else 1
		ShotFX.shake((tonumber(S.AMP) or 0.06) * m, (tonumber(S.ROT) or 0.4) * m, tonumber(S.TIME) or 0.22)
	end
end

local function onRound(p: any)
	if p.who ~= player.Name then return end
	local chip: { any } = {
		{ text = "BEST TODAY", tone = "label" },
		{ text = tostring(tonumber(p.best) or 0), tone = if p.isBest then "gold" else "value" },
		{ text = "·", tone = "dot" },
		{ text = string.upper(tostring(p.bestLabel or "")), tone = "value" },
	}
	local luck = tonumber(p.luck) or 0
	if luck > 0 then
		table.insert(chip, { text = "·", tone = "dot" })
		table.insert(chip, { text = if p.noLuck == "bell" then "LUCK AT THE BELL" else "LUCK", tone = "label" })
		table.insert(chip, { text = ("+%ds"):format(luck), tone = "gold" })
	end
	task.delay(1.6, function()
		ShotFX.callout(gui, root, {
			title = GolfCourse.roundTitle(tonumber(p.rel) or 0),
			sub = ("THE BACK NINE  ·  %d STROKES"):format(tonumber(p.strokes) or 0),
			gold = p.isBest == true,
			chip = chip,
			hold = 3,
		})
	end)
end

local NOPE: { [string]: string } = {
	far = "WALK TO YOUR BALL", rolling = "BALL IN PLAY", held = "NOT NOW", noputter = "NO PUTTER",
	noround = "TAKE A PUTTER AT THE PRO SHOP",
	closed = "THE COURSE IS CLOSED. THE MARKET IS OPEN.", -- GOLF v2 (2026-10-21)
}

InteractEffect.OnClientEvent:Connect(function(payload)
	if typeof(payload) ~= "table" then return end
	local fx = payload.fx
	local ok, err = true, nil
	if fx == FX.GOLF_READY then
		ok, err = pcall(onReady, payload)
	elseif fx == FX.GOLF_STROKE then
		ok, err = pcall(onStroke, payload)
	elseif fx == FX.GOLF_HOLED then
		ok, err = pcall(onHoled, payload)
	elseif fx == FX.GOLF_ROUND then
		ok, err = pcall(onRound, payload)
	elseif fx == FX.GOLF_NOPE then
		local t = if typeof(payload.text) == "string" then payload.text else (NOPE[tostring(payload.why)] or "NOT NOW")
		if Meter.frame.Visible then ShotMeter.showFlash(Meter, t, GREY, 1.2) else toast(t) end
	elseif fx == FX.GOLF_QUIT then
		if payload.who == player.Name then
			leave(true)
			setLocalPose(nil) -- MINI GOLF (2026-10-17): leave() skips it when not over the ball
			if payload.why == "parked" then
				-- GOLF v2 (2026-10-21): the bell took the putter. THE FIRM says so, deadpan.
				HudQueue.flavour({ from = "THE FIRM",
					text = ("PUTTERS DOWN. THE MARKET IS OPEN. YOUR BALL IS SAVED ON HOLE %d."):format(tonumber(payload.hole) or 1) })
			end
		end
	end
	if not ok then warn("[GolfShot] " .. tostring(fx) .. ": " .. tostring(err)) end
end)

player.CharacterRemoving:Connect(function()
	leave(true)
	charging = nil
	mouseHeld = false
end)

-- GOLF v2 (2026-10-21): the course went (the bell): nothing of it stays on this screen
onCourseGone = function()
	leave(true)
	setLocalPose(nil)
	for i = #rolls, 1, -1 do
		local r = rolls[i]
		pcall(endRoll, r)
		table.remove(rolls, i)
	end
	hideDots(1)
	ShotFX.dismiss(root)
end

-- ═══════════════════════════════════════════════════════════════════════
-- EVERY FRAME
-- ═══════════════════════════════════════════════════════════════════════
local wallParams = RaycastParams.new()
wallParams.FilterType = Enum.RaycastFilterType.Exclude
wallParams.RespectCanCollide = false

local function stepAddress(dt: number)
	local a = addr
	if not a then return end
	local char, hrp, hum = myChar()
	if not (char and hrp and hum) or hum.Health <= 0 then
		leave(true)
		return
	end
	-- a beat that holds the body takes it off the ball
	if hrp.Anchored or hum.PlatformStand then
		leave()
		return
	end
	-- keys and the stick
	local fine = if fineHeld then (tonumber(AIM.FINE) or 0.25) else 1
	local kd = 0
	if UserInputService:IsKeyDown(Enum.KeyCode.D) or UserInputService:IsKeyDown(Enum.KeyCode.Right) then kd += 1 end
	if UserInputService:IsKeyDown(Enum.KeyCode.A) or UserInputService:IsKeyDown(Enum.KeyCode.Left) then kd -= 1 end
	if kd ~= 0 then rot(kd * (tonumber(AIM.KEY_DEG_S) or 40) * fine * dt) end
	if math.abs(stick.X) > 0.12 then
		rot((stick.X ^ 3) * (tonumber(AIM.STICK_DEG_S) or 90) * fine * dt)
	end
	if not InputHints.isTouch() then UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter end

	local A = Vector3.new(math.cos(a.yaw), 0, math.sin(a.yaw))
	local F = Vector3.new(-A.Z, 0, A.X)
	-- the stance: side-on, the target on the left; the measured face correction
	local back = tonumber(PUTTER_CFG.STANCE_BACK) or 1.45
	local along = tonumber(PUTTER_CFG.STANCE_ALONG) or 0.15
	local spot = a.ball - F * back + A * along + a.corr
	local pos = Vector3.new(spot.X, hrp.Position.Y, spot.Z)
	hrp.CFrame = CFrame.lookAt(pos, pos + F)
	hrp.AssemblyLinearVelocity = Vector3.new(0, hrp.AssemblyLinearVelocity.Y, 0)
	a.frames += 1
	-- after the ADDRESS pose has drawn a few frames: slide the body so the
	-- putter's face sits FACE_GAP behind the ball on -A (measured, no IK)
	-- MINI GOLF (2026-10-17): not only for the first second. GolfPoses.client solves the
	-- arms at the 20th frame and then lifts them onto the felt, which moves the face;
	-- measured on a default R15 the slide had stopped 0.23 off. It now follows the
	-- face whenever the body stands at ADDRESS (never during the swing).
	if a.frames > 6 and charging == nil and char:GetAttribute("BS_GolfLocalPose") == "ADDRESS" then
		local tool = char:FindFirstChild(PUTTER)
		local att = tool and tool:FindFirstChild("PTR_HeadCentre", true)
		if att and att:IsA("Attachment") then
			local gap = (tonumber(PUTTER_CFG.FACE_GAP) or 0.05) + K(nil, "BALL_R")
			local want = a.ball - A * gap
			local err = Vector3.new(want.X - att.WorldPosition.X, 0, want.Z - att.WorldPosition.Z)
			local c = a.corr + err * 0.35
			if c.Magnitude > 1.5 then c = c.Unit * 1.5 end
			a.corr = c
		end
	end
	-- the camera over the ball
	local cam = Workspace.CurrentCamera
	if cam and CameraBeat.held(BEAT) then
		local want = a.ball - A * (tonumber(CAM.BACK) or 7) + Vector3.yAxis * (tonumber(CAM.UP) or 4.2)
		local look = a.ball + A * (tonumber(CAM.AHEAD) or 5)
		local ex: { Instance } = { localFX }
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr.Character then table.insert(ex, plr.Character) end
		end
		local gf = Workspace:FindFirstChild("BS_Golf")
		if gf then table.insert(ex, gf) end
		wallParams.FilterDescendantsInstances = ex
		local from = a.ball + Vector3.yAxis * 0.5
		local hit = Workspace:Raycast(from, want - from, wallParams)
		if hit and hit.Instance and hit.Instance.Transparency < 0.9 then
			local d = (hit.Position - from).Magnitude - 0.5
			want = from + (want - from).Unit * math.max(d, 1.5)
		end
		want = Vector3.new(want.X, math.min(want.Y, tonumber(CAM.CEIL) or 10.8), want.Z)
		local target = CFrame.lookAt(want, look)
		local ease = tonumber(CAM.EASE) or 0.25
		local k = 1 - math.exp(-dt * 3 / math.max(ease, 0.01))
		camCF = if camCF then (camCF :: CFrame):Lerp(target, k) else cam.CFrame:Lerp(target, k)
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = camCF :: CFrame
	end
	-- the line (GOLF v2: the pass's second bounce was considered and refused: an aid on the board)
	drawLine(a.hole, a.u, a.v, a.yaw)
	-- walked away (pushed, teleported)
	if Vector3.new(hrp.Position.X - a.ball.X, 0, hrp.Position.Z - a.ball.Z).Magnitude > ADDRESS_DIST + 3 then
		leave()
	end
end

local lastCard = 0
local function syncCard()
	local on = player:GetAttribute("BSGolfOn") == true
	card:setShown(on and not asideNow)
	if not on then return end
	local rows: { any } = {}
	local others: { any } = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr:GetAttribute("BSGolfOn") == true then
			local row = {
				label = tostring(plr:GetAttribute("BSGolfLabel") or plr.DisplayName),
				card = GolfCourse.parseCard(plr:GetAttribute("BSGolfCard")),
				me = plr == player,
				order = tonumber(plr:GetAttribute("BSGolfOrder")) or 99,
			}
			if row.me then table.insert(rows, row) else table.insert(others, row) end
		end
	end
	table.sort(others, function(x, y) return x.order < y.order end)
	for _, r in ipairs(others) do table.insert(rows, r) end
	local more = math.max(#rows - 4, 0)
	local stroke = (tonumber(player:GetAttribute("BSGolfStroke")) or 0) + 1
	local hole = tonumber(player:GetAttribute("BSGolfHole")) or 1
	card:update({
		hole = hole,
		stroke = if addr then (addr :: Addr).stroke else stroke,
		ballCam = ballCam,
		rows = rows,
		more = more,
		-- GOLF v2 (2026-10-21): the holes are spread out: say where this one is
		where = GolfCourse.HOLES[hole] and GolfCourse.HOLES[hole].where or nil,
	})
end

--[[
	GOLF v2 (2026-10-21): FINDING YOUR BALL. While your ball waits more than
	MARKER_FROM studs away (a new tee across the office, the course back
	after the bell), a marker stands over it: HOLE 3 and WHERE, sized in
	studs (it shrinks with distance like any object, never screen-sized) and
	on top so it reads across the floor. Only you see yours.
]]
local MARKER_FROM = 14
local marker: BillboardGui? = nil
local markerAnchor: Part? = nil
local function stepMarker()
	local on = player:GetAttribute("BSGolfOn") == true and course ~= nil and addr == nil
	local b = if on then myBallPart() else nil
	local _, hrp = myChar()
	local far = b ~= nil and hrp ~= nil and b.Parent ~= nil
		and Vector3.new(b.Position.X - hrp.Position.X, 0, b.Position.Z - hrp.Position.Z).Magnitude > MARKER_FROM
	if not far then
		if marker then marker.Enabled = false end
		return
	end
	if not markerAnchor then
		local a = Instance.new("Part")
		a.Name = "GolfMarker"
		a.Anchored, a.CanCollide, a.CanQuery, a.CanTouch = true, false, false, false
		a.Transparency = 1
		a.Size = Vector3.one * 0.2
		a.Parent = localFX
		markerAnchor = a
		local g = Instance.new("BillboardGui")
		g.Name = "GolfMarker"
		g.Size = UDim2.new(5, 0, 1.9, 0) -- studs
		g.StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0)
		g.AlwaysOnTop = true
		g.LightInfluence = 0
		g.MaxDistance = 220
		g.ResetOnSpawn = false
		g.Adornee = a
		g.Parent = player:WaitForChild("PlayerGui")
		local bg = Instance.new("Frame")
		bg.Name = "BG"
		bg.Size = UDim2.fromScale(1, 0.72)
		bg.BackgroundColor3 = NAVY
		bg.BackgroundTransparency = 0.08
		bg.BorderSizePixel = 0
		bg.Parent = g
		local cr = Instance.new("UICorner")
		cr.CornerRadius = UDim.new(0.25, 0)
		cr.Parent = bg
		local st = Instance.new("UIStroke")
		st.Color = WHITE
		st.Thickness = 2
		st.Parent = bg
		text(bg, "Hole", "HOLE 1", OSWALD, WHITE, UDim2.fromScale(0.06, 0.06), UDim2.fromScale(0.88, 0.5), 40)
		text(bg, "Where", "YOUR BALL", OSWALD_M, WHITE, UDim2.fromScale(0.06, 0.56), UDim2.fromScale(0.88, 0.36), 26)
		-- a small pointer under the card, toward the ball (a turned square, half hidden)
		local tip = Instance.new("Frame")
		tip.Name = "Tip"
		tip.AnchorPoint = Vector2.new(0.5, 0.5)
		tip.Position = UDim2.fromScale(0.5, 0.72)
		tip.SizeConstraint = Enum.SizeConstraint.RelativeYY
		tip.Size = UDim2.fromScale(0.26, 0.26)
		tip.Rotation = 45
		tip.BackgroundColor3 = NAVY
		tip.BorderSizePixel = 0
		tip.ZIndex = 0
		tip.Parent = g
		marker = g
	end
	local m = marker :: BillboardGui
	local a = markerAnchor :: Part
	a.CFrame = CFrame.new(b.Position)
	local hole = tonumber(player:GetAttribute("BSGolfHole")) or 1
	local h = GolfCourse.HOLES[hole]
	local bg = m:FindFirstChild("BG")
	local t1 = bg and bg:FindFirstChild("Hole")
	local t2 = bg and bg:FindFirstChild("Where")
	local s1 = ("HOLE %d · YOUR BALL"):format(hole)
	if t1 and t1:IsA("TextLabel") and t1.Text ~= s1 then t1.Text = s1 end
	local s2 = if h then h.where else ""
	if t2 and t2:IsA("TextLabel") and t2.Text ~= s2 then t2.Text = s2 end
	m.Enabled = true
end

-- GOLF v2 (2026-10-21): THE PUTT'S E near a chair is the Putt lane's seat guard
-- (Services/Putt, Config.INTERACT.PUTT.SEAT_GUARD): it disables empty seats within
-- RADIUS of anyone holding GOLF_PUTTER, so golf adds nothing of its own here.

-- MINI GOLF (2026-10-17): one frame, run on RenderStepped (and see the Studio fallback below)
local lastRender = os.clock()
local function frame(dt: number)
	local T = serverNow()
	-- the course
	local myBall: Vector3? = nil
	for _, r in ipairs(rolls) do
		if r.mine and r.ball.Parent then myBall = r.ball.Position end
	end
	if not myBall then
		local b = myBallPart()
		if b then myBall = b.Position end
	end
	local okC, errC = pcall(stepCourse, T, myBall, dt)
	if not okC then warn("[GolfShot] course: " .. tostring(errC)) end
	local okR, errR = pcall(stepRolls)
	if not okR then warn("[GolfShot] rolls: " .. tostring(errR)) end
	local okA, errA = pcall(stepAddress, dt)
	if not okA then warn("[GolfShot] address: " .. tostring(errA)) end
	-- the ball cam's way back
	local cb = camBack
	if cb and os.clock() >= cb.at then
		camBack = nil
		local cam = Workspace.CurrentCamera
		local _, _, hum = myChar()
		if cam and hum and not CameraBeat.held() then
			if cam.CameraSubject == nil or not cam.CameraSubject:IsDescendantOf(Workspace) or cam.CameraSubject:IsDescendantOf(localFX) then
				cam.CameraSubject = hum
			end
		end
		if savedZoom then
			player.CameraMaxZoomDistance = savedZoom
			savedZoom = nil
		end
	end
	-- the meter
	local c = charging
	local now = os.clock()
	if c then
		local held = now - c.t0
		local a = addr
		ShotMeter.setCursor(Meter, ShotMeter.pingPong(held, PERIOD) * (if a then a.cap else 1))
	elseif frozen and now - frozen.at < 0.7 then
		ShotMeter.setCursor(Meter, frozen.p)
	else
		ShotMeter.setCursor(Meter, 0)
	end
	local justLet = frozen ~= nil and now - frozen.at < 0.7
	local over = addr ~= nil
	local cardUp = ShotFX.calloutUp(root) and c == nil and not justLet
	Meter.frame.Visible = (over or justLet) and not cardUp
	Meter.hint.Visible = over and not cardUp
	if Meter.hint.Visible then
		local a = addr :: Addr
		-- PERF (2026-10-18): built first, written only when it changes
		local hint = if c then ("HOLE %d  ·  %s  ·  STROKE %d"):format(a.hole, a.name, a.stroke) else hintText()
		if a.cap < 1 and not c then hint = "IN THE SHREDDER  ·  55% AT MOST  ·  " .. hintText() end
		if Meter.hint.Text ~= hint then Meter.hint.Text = hint end
	end
	key.Visible = over and InputHints.isTouch()
	away.Visible = over and InputHints.isTouch() and c == nil
	-- GOLF v2 (2026-10-21): the pass's LAST tick (written on change only)
	local ghost = if player:GetAttribute("BSGolfPro") == true and over then lastStrokeP else nil
	if ghost ~= ghostShown then
		ghostShown = ghost
		ShotMeter.setGhost(Meter, ghost)
	end
	local okM, errM = pcall(stepMarker)
	if not okM then warn("[GolfShot] marker: " .. tostring(errM)) end
	-- the card, four times a second
	if now - lastCard > 0.25 then
		lastCard = now
		local ok, err = pcall(syncCard)
		if not ok then warn("[GolfShot] card: " .. tostring(err)) end
	end
end
RunService.RenderStepped:Connect(function(dt)
	lastRender = os.clock()
	frame(dt)
end)
-- MINI GOLF (2026-10-17): Studio only. An occluded Studio viewport (camera 1x1)
-- runs no RenderStepped at all, so nothing above ran for the probes (HANDOFF
-- §16-17). There the same frame runs on Heartbeat once RenderStepped has been
-- quiet for 0.5 s. A live client always renders, so this never fires there.
if RunService:IsStudio() then
	RunService.Heartbeat:Connect(function(dt)
		if os.clock() - lastRender > 0.5 then frame(dt) end
	end)
end

--[[
	Studio only: BS_GolfProbe drives the golfer's OWN inputs (Studio's
	simulated mouse does not reach the game, as with BS_HoopProbe /
	BS_PuttProbe) and reads what the screen shows:
	    local f = game.Players.LocalPlayer:WaitForChild("BS_GolfProbe")
	    f:Invoke("take")              -- TAKE A PUTTER (stand by the rack)
	    f:Invoke("address")           -- step up to your ball (within 5 studs)
	    f:Invoke("aim", 90)           -- world yaw in degrees (0 = +X, 90 = +Z)
	    f:Invoke("aimcup")            -- aim straight at this hole's cup
	    f:Invoke("press")  task.wait(0.7)  f:Invoke("release")   -- 0.7 s = 64%
	    f:Invoke("state")             -- addr, meter, line, rolls, card, callout
	    f:Invoke("callout", "BIRDIE") -- draw a hole's card without playing it
	    f:Invoke("cam")               -- toggle the ball cam
	    f:Invoke("quit")
]]
if RunService:IsStudio() then
	local probe = Instance.new("BindableFunction")
	probe.Name = "BS_GolfProbe"
	probe.OnInvoke = function(cmd: string?, arg: any): any
		if cmd == "take" then
			InteractRequest:FireServer({ kind = ID.GOLF, slot = 1, act = "take" })
			return true
		elseif cmd == "address" then
			request("address")
			return true
		elseif cmd == "aim" then
			if not addr then return "not over the ball" end
			(addr :: Addr).yaw = math.rad(tonumber(arg) or 0)
			return math.deg((addr :: Addr).yaw)
		elseif cmd == "aimcup" then
			local a = addr
			if not a then return "not over the ball" end
			local h = GolfCourse.HOLES[a.hole]
			-- GOLF v2 (2026-10-21): the hole's own yaw, turned into the world's
			a.yaw = GolfCourse.yawToWorld(a.hole, GolfCourse.yawOf(h.cup[1] - a.u, h.cup[2] - a.v))
			return math.deg(a.yaw)
		elseif cmd == "press" then
			if not addr then return "not over the ball (address first)" end
			startCharge()
			return charging ~= nil
		elseif cmd == "release" then
			if not charging then return "not charging" end
			release()
			return true
		elseif cmd == "cam" then
			return flipBallCam() -- (2026-10-18)
		elseif cmd == "cardcam" then
			-- (2026-10-18): the scorecard's camera button, as a click calls it
			card.onCam()
			return ballCam
		elseif cmd == "pose" then
			-- (2026-10-18): hold the meter in a test state (UiCorners); nil lets go
			return ShotMeter.pose(Meter, arg)
		elseif cmd == "quit" then
			card.onQuit()
			return true
		elseif cmd == "callout" then
			local word = tostring(arg or "BIRDIE")
			onHoled({ who = player.Name, label = player.DisplayName, hole = 2, name = "CASH FLOW", villain = "THE WINDMILL",
				par = 3, strokes = if word == "HOLE IN ONE" then 1 else 2, word = word, gold = GolfCourse.wordGold(word),
				capped = word == "TAKE THE MULLIGAN", rel = -1, thru = 2, luck = if word == "HOLE IN ONE" then 15 else 0 })
			return ShotFX.calloutState(root)
		end
		local a = addr
		local list = {}
		for _, r in ipairs(rolls) do
			table.insert(list, { who = r.p.who, outcome = r.p.outcome, tau = serverNow() - (tonumber(r.p.t0) or 0), at = r.ball.Position })
		end
		return {
			over = a ~= nil,
			hole = a and a.hole,
			ball = a and a.ball,
			yawDeg = a and math.deg(a.yaw),
			corr = a and a.corr,
			charging = charging ~= nil,
			power = if charging then ShotMeter.pingPong(os.clock() - (charging :: any).t0, PERIOD) else nil,
			cursor = Meter.cursor.Position.X.Scale,
			meter = Meter.frame.Visible,
			flash = if Meter.flash.Visible then Meter.flash.Text else "",
			hint = if Meter.hint.Visible then Meter.hint.Text else "",
			dots = dotCount,
			rolls = list,
			ballCam = ballCam,
			card = card:state(),
			callout = ShotFX.calloutState(root),
			shake = ShotFX.lastShake(),
			movers = #movers,
			course = course ~= nil,
			poses = (function()
				local f = player:FindFirstChild("BS_GolfPoses")
				if f and f:IsA("BindableFunction") then
					local ok, r = pcall(function() return f:Invoke() end)
					if ok then return r end
				end
				return nil
			end)(),
		}
	end
	probe.Parent = player
end
