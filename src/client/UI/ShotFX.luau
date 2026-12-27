--!strict
--[[
	ShotFX — HOOP v3 (2026-10-15). The feel of a make, shared by anything that
	is a shot at a target (the hoop now; a putt, a toss, later).

	The owner, of the hoop: "the text for scoring should be nicer, it is quite
	lame now" and "add more screen shake and some VFX to the net so it is
	cooler when scored". Mock: docs/mockups/hoop_v3/callout.html (+ PNGs).

	  ShotFX.callout(gui, root, spec)   the boxless TITLE CARD (her pick for
	        the DAY card, docs/mockups/mobile_hud/notify.png option A): a big
	        Luckiest Guy word with a hard navy drop, a thin rule (white; gold
	        only when spec.gold), a small mono line, and one chip of
	        label / value pairs (labels grey, values white, a gold value only
	        for luck). A slight scale-pop in, a fade out.
	        It is a SHORT SELF-OWNED overlay: it never enters HudQueue and sits
	        in its own lane, GAP under HudZones' centre slot, so a DAY card, a
	        call or an event above it is never covered or delayed.
	        spec = { title, sub?, gold?, chip? = { { text, tone = "label" |
	        "value" | "gold" } }, hold?, quiet? }
	        PUTT (2026-10-15): `quiet` is the small grey miss card (LIP OUT /
	        SHORT / LONG): the word in the label grey at QUIET_SCALE of its
	        size, no rule. Every call without it draws exactly as before.
	  ShotFX.calloutUp(root)             is one showing (the meter waits for it)
	  ShotFX.dismiss(root)               fade it now (a new shot starts)
	  ShotFX.shake(amp, rotDeg, time)    a short camera jolt: translation and
	        a little rotation, decaying to nothing over `time`. The camera's
	        own CFrame is put back before the camera scripts run each frame,
	        so nothing drifts (the default camera reads its own look).
	  ShotFX.lastShake()                 the peak it really applied (probes)
	  ShotFX.sparkle(at, opts)           a one-shot burst of the default
	        sparkle texture from a ring (a rim, a cup): no uploads.
	  ShotFX.glow(part, colour, time)    a Highlight on a part that fades out.

	Everything on screen is placed and sized in Scale of `root` (a
	Screen.fitRoot root: the gui IS the screen); only the chip's text size
	and padding are px, worked out from HudZones' k on every show.
]]

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any
local Theme = require(script.Parent:WaitForChild("Theme"))
local HudZones = require(script.Parent:WaitForChild("HudZones"))

local ShotFX = {}

local C = Theme.C
local LUCKY = Font.fromEnum(Enum.Font.LuckiestGuy) -- the game's display face (the menu's wordmark, the DAY card)
local MONO = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Bold)
local OSWALD = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
local GOLD = Color3.fromRGB(232, 184, 74)    -- the mock's #e8b84a (the DAY card's rule)
local SUB_INK = Color3.fromRGB(200, 208, 228) -- #c8d0e4
local LABEL_INK = Color3.fromRGB(154, 166, 196) -- #9aa6c4: grey the label, never the value
local DOT_INK = Color3.fromRGB(90, 103, 136)
local CHIP_BG = Color3.fromRGB(10, 16, 32)
local CHIP_EDGE = Color3.fromRGB(42, 55, 96)
local DROP = Color3.fromRGB(10, 16, 32)

local function cfg(): any
	return (Config.INTERACT.HOOP :: any).CALLOUT or {}
end

-- design px of the card (phone px; x k on a bigger screen)
local function layout(): any
	local K = cfg()
	local title = tonumber(K.TITLE_PX) or 34
	local sub = tonumber(K.SUB_PX) or 12
	local chip = tonumber(K.CHIP_PX) or 22
	local ruleY = title + 5
	local subY = ruleY + 2 + 5
	local chipY = subY + sub + 2 + 6
	return { title = title, sub = sub, chip = chip, ruleY = ruleY, subY = subY, chipY = chipY, h = chipY + chip }
end

type Fadeable = { inst: Instance, prop: string, rest: number }
type Card = {
	frame: Frame,
	scale: UIScale,
	title: TextLabel,
	drop: TextLabel,
	rule: Frame,
	sub: TextLabel,
	chip: Frame,
	chipPad: UIPadding,
	fades: { Fadeable },
	chipFades: { Fadeable },
	token: number,
	up: boolean,
	shownAt: number,
}
local cards: { [Instance]: Card } = {}

local function textLabel(parent: Instance, name: string, face: Font, colour: Color3): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.BorderSizePixel = 0
	t.FontFace = face
	t.TextColor3 = colour
	t.RichText = false
	t.TextWrapped = false
	t.Text = ""
	t.Parent = parent
	return t
end

local function build(root: GuiObject): Card
	local L = layout()
	local frame = Instance.new("Frame")
	frame.Name = "ShotCallout"
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Visible = false
	frame.ZIndex = 30
	frame.Parent = root
	local scale = Instance.new("UIScale")
	scale.Parent = frame

	local function sy(px: number): number return px / L.h end

	-- the word, and the hard navy drop under it (the DAY card's text-shadow)
	local drop = textLabel(frame, "TitleDrop", LUCKY, DROP)
	drop.AnchorPoint = Vector2.new(0.5, 0)
	drop.Position = UDim2.fromScale(0.5, sy(3))
	drop.Size = UDim2.fromScale(1, sy(L.title))
	drop.TextScaled = true
	drop.ZIndex = 31
	local title = textLabel(frame, "Title", LUCKY, C.INK)
	title.AnchorPoint = Vector2.new(0.5, 0)
	title.Position = UDim2.fromScale(0.5, 0)
	title.Size = UDim2.fromScale(1, sy(L.title))
	title.TextScaled = true
	title.ZIndex = 32
	for _, l in ipairs({ drop, title }) do
		local c = Instance.new("UITextSizeConstraint")
		c.MinTextSize = 11
		c.MaxTextSize = 100
		c.Parent = l
	end
	-- a soft edge for a bright wall behind it
	local st = Instance.new("UIStroke")
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	st.Color = DROP
	st.Thickness = 1
	st.Transparency = 0.55
	st.Parent = title

	local rule = Instance.new("Frame")
	rule.Name = "Rule"
	rule.AnchorPoint = Vector2.new(0.5, 0)
	rule.BorderSizePixel = 0
	rule.BackgroundColor3 = C.INK
	rule.Position = UDim2.fromScale(0.5, sy(L.ruleY))
	rule.Size = UDim2.fromScale(0.24, sy(2))
	rule.ZIndex = 32
	rule.Parent = frame
	Theme.corner(rule, 1)

	local sub = textLabel(frame, "Sub", MONO, SUB_INK)
	sub.AnchorPoint = Vector2.new(0.5, 0)
	sub.Position = UDim2.fromScale(0.5, sy(L.subY))
	sub.Size = UDim2.fromScale(1, sy(L.sub + 2))
	sub.TextScaled = true
	sub.ZIndex = 32
	do
		local c = Instance.new("UITextSizeConstraint")
		c.MinTextSize = 11
		c.MaxTextSize = 40
		c.Parent = sub
		local s2 = Instance.new("UIStroke")
		s2.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		s2.Color = DROP
		s2.Thickness = 1
		s2.Transparency = 0.45
		s2.Parent = sub
	end

	-- the chip: one row of label / value pairs on a navy pill
	local chip = Instance.new("Frame")
	chip.Name = "Chip"
	chip.AnchorPoint = Vector2.new(0.5, 0)
	chip.Position = UDim2.fromScale(0.5, sy(L.chipY))
	chip.Size = UDim2.fromScale(0, sy(L.chip))
	chip.AutomaticSize = Enum.AutomaticSize.X
	chip.BackgroundColor3 = CHIP_BG
	chip.BackgroundTransparency = 0.2
	chip.BorderSizePixel = 0
	chip.ZIndex = 31
	chip.Parent = frame
	do
		local cr = Instance.new("UICorner")
		cr.CornerRadius = UDim.new(0.5, 0)
		cr.Parent = chip
		local cs = Instance.new("UIStroke")
		cs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		cs.Color = CHIP_EDGE
		cs.Thickness = 1
		cs.Parent = chip
		local list = Instance.new("UIListLayout")
		list.FillDirection = Enum.FillDirection.Horizontal
		list.HorizontalAlignment = Enum.HorizontalAlignment.Center
		list.VerticalAlignment = Enum.VerticalAlignment.Center
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Padding = UDim.new(0, 6)
		list.Parent = chip
	end
	local pad = Instance.new("UIPadding")
	pad.Parent = chip

	local card: Card = {
		frame = frame,
		scale = scale,
		title = title,
		drop = drop,
		rule = rule,
		sub = sub,
		chip = chip,
		chipPad = pad,
		fades = {
			{ inst = title, prop = "TextTransparency", rest = 0 },
			{ inst = st, prop = "Transparency", rest = 0.55 },
			{ inst = drop, prop = "TextTransparency", rest = 0.2 },
			{ inst = rule, prop = "BackgroundTransparency", rest = 0 },
			{ inst = sub, prop = "TextTransparency", rest = 0 },
			{ inst = sub:FindFirstChildOfClass("UIStroke") :: Instance, prop = "Transparency", rest = 0.45 },
			{ inst = chip, prop = "BackgroundTransparency", rest = 0.2 },
			{ inst = chip:FindFirstChildOfClass("UIStroke") :: Instance, prop = "Transparency", rest = 0 },
		},
		chipFades = {},
		token = 0,
		up = false,
		shownAt = 0,
	}
	cards[root] = card
	return card
end

-- the card's box on this screen: GAP under the centre slot, centred on the
-- safe area, as wide as the centre slot
local function place(gui: Instance, root: GuiObject, card: Card): number
	local z = HudZones.get(gui)
	local k = z.k or 1
	local L = layout()
	local vp = z.vp
	local W, H = math.max(vp.X, 1), math.max(vp.Y, 1)
	local c = z.centre
	local top = c.y + c.h + (tonumber(cfg().GAP) or 8) * k
	local h = L.h * k
	-- never under the screen's bottom (a very short screen): lift it
	if top + h > H - 4 then top = math.max(H - 4 - h, 0) end
	-- the root starts at the screen's left edge (Screen.fitRoot); its own
	-- size can be wider than the viewport by the notch insets
	local rw = math.max(root.AbsoluteSize.X, W)
	local ox = (rw - W) / 2
	card.frame.Position = UDim2.fromScale((z.cx + ox) / rw, top / H)
	card.frame.Size = UDim2.fromScale(math.min(c.w, W - 16) / rw, h / H)
	card.chipPad.PaddingLeft = UDim.new(0, math.floor(10 * k + 0.5))
	card.chipPad.PaddingRight = UDim.new(0, math.floor(10 * k + 0.5))
	local list = card.chip:FindFirstChildOfClass("UIListLayout")
	if list then list.Padding = UDim.new(0, math.floor(6 * k + 0.5)) end
	return k
end

local function tone(t: string?): (Font, Color3, number)
	if t == "gold" then return MONO, GOLD, 12 end
	if t == "value" then return MONO, C.INK, 12 end
	if t == "dot" then return OSWALD, DOT_INK, 11 end
	return OSWALD, LABEL_INK, 11
end

local function fill(card: Card, chip: { any }?, k: number)
	for _, ch in ipairs(card.chip:GetChildren()) do
		if ch:IsA("TextLabel") then ch:Destroy() end
	end
	table.clear(card.chipFades)
	local items = chip or {}
	card.chip.Visible = #items > 0
	for i, it in ipairs(items) do
		local face, colour, px = tone(it.tone)
		local l = textLabel(card.chip, "Part" .. i, face, colour)
		l.LayoutOrder = i
		l.AutomaticSize = Enum.AutomaticSize.X
		l.Size = UDim2.fromScale(0, 1)
		l.TextSize = math.max(11, math.floor(px * k + 0.5))
		l.Text = if it.tone == "label" or it.tone == "dot" or it.tone == nil then Theme.tracked(tostring(it.text)) else tostring(it.text)
		l.ZIndex = 32
		table.insert(card.chipFades, { inst = l, prop = "TextTransparency", rest = 0 })
	end
end

local function setAll(list: { Fadeable }, alpha: number?)
	for _, f in ipairs(list) do
		pcall(function() (f.inst :: any)[f.prop] = if alpha then alpha else f.rest end)
	end
end

local function tweenAll(list: { Fadeable }, info: TweenInfo, out: boolean)
	for _, f in ipairs(list) do
		local goal = {}
		goal[f.prop] = if out then 1 else f.rest
		TweenService:Create(f.inst, info, goal):Play()
	end
end

function ShotFX.callout(gui: Instance, root: GuiObject, spec: any)
	local card = cards[root] or build(root)
	card.token += 1
	local mine = card.token
	local K = cfg()
	local k = place(gui, root, card)
	local L = layout()
	card.title.Text = string.upper(tostring(spec.title or ""))
	card.drop.Text = card.title.Text
	-- PUTT (2026-10-15): a quiet card is a smaller grey word with no rule
	local quiet = spec.quiet == true
	local titleK = if quiet then (tonumber(K.QUIET_SCALE) or 0.6) else 1
	card.title.TextColor3 = if quiet then LABEL_INK else C.INK
	card.rule.Visible = not quiet
	for _, l in ipairs({ card.title, card.drop }) do
		local c = l:FindFirstChildOfClass("UITextSizeConstraint")
		if c then c.MaxTextSize = math.max(12, math.floor(L.title * k * titleK + 0.5)) end
	end
	local sc = card.sub:FindFirstChildOfClass("UITextSizeConstraint")
	if sc then sc.MaxTextSize = math.max(11, math.floor(L.sub * k + 0.5)) end
	-- (mono is spaced already: Theme.tracked's thin spaces are a full cell in
	-- Roboto Mono and read "3 7  S T U D S")
	card.sub.Text = string.upper(tostring(spec.sub or ""))
	card.sub.Visible = card.sub.Text ~= ""
	card.rule.BackgroundColor3 = if spec.gold == true then GOLD else C.INK
	fill(card, spec.chip, k)

	-- in: the word pops (her stamp's Back-out, gentler), the rule draws out
	-- from the middle, the rest fades up a beat later
	setAll(card.fades, 1)
	setAll(card.chipFades, 1)
	card.frame.Visible = true
	card.up = true
	card.shownAt = os.clock()
	card.scale.Scale = tonumber(K.POP) or 1.22
	TweenService:Create(card.scale, TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	card.rule.Size = UDim2.fromScale(0, 2 / L.h)
	TweenService:Create(card.rule, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = UDim2.fromScale(0.24, 2 / L.h) }):Play()
	tweenAll({ card.fades[1], card.fades[2], card.fades[3], card.fades[4] }, TweenInfo.new(0.1), false)
	task.delay(0.08, function()
		if card.token ~= mine then return end
		tweenAll({ card.fades[5], card.fades[6], card.fades[7], card.fades[8] }, TweenInfo.new(0.16), false)
		tweenAll(card.chipFades, TweenInfo.new(0.16), false)
	end)
	local hold = tonumber(spec.hold) or tonumber(K.HOLD) or 1.9
	local fade = tonumber(K.FADE) or 0.35
	task.delay(hold, function()
		if card.token ~= mine then return end
		ShotFX.dismiss(root, fade)
	end)
end

function ShotFX.calloutUp(root: GuiObject): boolean
	local card = cards[root]
	return card ~= nil and card.up
end

-- what is on the card now (probes)
function ShotFX.calloutState(root: GuiObject): any
	local card = cards[root]
	if not card then return nil end
	local chip = {}
	for _, f in ipairs(card.chipFades) do table.insert(chip, (f.inst :: TextLabel).Text) end
	return {
		up = card.up,
		title = card.title.Text,
		sub = card.sub.Text,
		gold = card.rule.BackgroundColor3 == GOLD,
		chip = chip,
		box = card.frame.AbsolutePosition,
		size = card.frame.AbsoluteSize,
		titlePx = card.title.TextBounds.Y,
		subPx = card.sub.TextBounds.Y,
	}
end

function ShotFX.dismiss(root: GuiObject, fade: number?)
	local card = cards[root]
	if not card or not card.up then return end
	card.token += 1
	local mine = card.token
	card.up = false
	local f = fade or 0.12
	tweenAll(card.fades, TweenInfo.new(f), true)
	tweenAll(card.chipFades, TweenInfo.new(f), true)
	task.delay(f + 0.03, function()
		if card.token == mine then card.frame.Visible = false end
	end)
end

-- ═══════════════════════════════════════════════════════════════════════
-- THE SHAKE
-- ═══════════════════════════════════════════════════════════════════════

type Shake = { t0: number, amp: number, rot: number, time: number, seed: number }
local shaking: Shake? = nil
local base: CFrame? = nil       -- the camera's own CFrame, before this frame's jolt
local bound = false
local peak: any = { studs = 0, deg = 0, time = 0, at = 0, frames = 0 }

-- the jolt `t` seconds into shake `s`: (sideways, up, pitch, yaw, roll),
-- studs and radians, decaying to nothing at s.time
local function offsetAt(s: Shake, t: number): (number, number, number, number, number)
	if t >= s.time then return 0, 0, 0, 0, 0 end
	local u = t / s.time
	local damp = (1 - u) * (1 - u)
	local f = 26
	local nx = math.noise(t * f, s.seed, 0.5)
	local ny = math.noise(s.seed, t * f, 1.5)
	local nr = math.noise(t * f, 2.5, s.seed)
	-- the first frames kick hardest (noise starts near 0): a little bias
	local kick = if t < 0.03 then 0.6 else 0
	local dx = (nx * 2 + kick) * s.amp * damp
	local dy = (ny * 2 - kick) * s.amp * damp
	local pitch = math.rad(ny * 2 * s.rot * damp)
	local yawR = math.rad(nx * 2 * s.rot * damp)
	local roll = math.rad(nr * 2 * s.rot * 0.6 * damp)
	return dx, dy, pitch, yawR, roll
end

-- the peak a shake will reach, sampled at 60 Hz without touching the camera
-- (a probe's measure when Studio's view is not drawing frames)
local function plan(s: Shake): (number, number)
	local studs, deg = 0, 0
	local t = 0
	while t < s.time do
		local dx, dy, p, y, r = offsetAt(s, t)
		studs = math.max(studs, Vector3.new(dx, dy, 0).Magnitude)
		deg = math.max(deg, math.deg(math.max(math.abs(p), math.abs(y), math.abs(r))))
		t += 1 / 60
	end
	return studs, deg
end

local function unbind()
	if not bound then return end
	bound = false
	pcall(function() RunService:UnbindFromRenderStep("BS_ShotShakePre") end)
	pcall(function() RunService:UnbindFromRenderStep("BS_ShotShake") end)
end

local function bindShake()
	if bound then return end
	bound = true
	-- before the camera scripts: put the camera back where they left it, so
	-- the jolt never feeds into their next frame
	RunService:BindToRenderStep("BS_ShotShakePre", Enum.RenderPriority.Camera.Value - 1, function()
		local cam = Workspace.CurrentCamera
		if cam and base then cam.CFrame = base end
		base = nil
		if not shaking then unbind() end
	end)
	RunService:BindToRenderStep("BS_ShotShake", Enum.RenderPriority.Camera.Value + 6, function()
		local s = shaking
		local cam = Workspace.CurrentCamera
		if not s or not cam then return end
		local t = os.clock() - s.t0
		if t >= s.time then
			shaking = nil
			return
		end
		local dx, dy, pitch, yawR, roll = offsetAt(s, t)
		local cf = cam.CFrame
		base = cf
		cam.CFrame = cf * CFrame.new(dx, dy, 0) * CFrame.Angles(pitch, yawR, roll)
		local studs = Vector3.new(dx, dy, 0).Magnitude
		local deg = math.deg(math.max(math.abs(pitch), math.abs(yawR), math.abs(roll)))
		peak.frames += 1
		if studs > peak.studs then peak.studs = studs end
		if deg > peak.deg then peak.deg = deg end
	end)
end

function ShotFX.shake(amp: number, rotDeg: number, time: number)
	local cam = Workspace.CurrentCamera
	if not cam then return end
	local s: Shake = { t0 = os.clock(), amp = math.max(amp, 0), rot = math.max(rotDeg, 0), time = math.clamp(time, 0.05, 0.6),
		seed = math.random() * 100 }
	shaking = s
	local ps, pd = plan(s)
	-- `studs` / `deg` / `frames`: what the camera really got (needs drawn
	-- frames); `planStuds` / `planDeg`: the peak this shake reaches
	peak = { studs = 0, deg = 0, time = s.time, at = os.clock(), frames = 0, amp = amp, rot = rotDeg,
		planStuds = ps, planDeg = pd }
	bindShake()
end

function ShotFX.lastShake(): any
	return peak
end

-- ═══════════════════════════════════════════════════════════════════════
-- THE SPARKLE AND THE GLOW (default textures only: nothing uploaded)
-- ═══════════════════════════════════════════════════════════════════════

local fxFolder: Folder? = nil
local function folder(): Folder
	if fxFolder and fxFolder.Parent then return fxFolder end
	local f = Workspace:FindFirstChild("BS_ShotFX")
	if not f then
		f = Instance.new("Folder")
		f.Name = "BS_ShotFX"
		f.Parent = Workspace
	end
	fxFolder = f :: Folder
	return f :: Folder
end

-- the last few bursts' numbers (probes)
local bursts: { any } = {}

--[[
	A one-shot burst. opts = { count, gold, radius (the ring it comes off),
	dir ("down" | "up"), speed, size, life, puff (a soft white puff instead
	of sparkles) }. The default ParticleEmitter texture IS a sparkle.
]]
function ShotFX.sparkle(at: Vector3, opts: any?): ParticleEmitter
	local o = opts or {}
	local host = Instance.new("Part")
	host.Name = if o.puff then "Puff" else "Sparkle"
	host.Anchored = true
	host.CanCollide = false
	host.CanQuery = false
	host.CanTouch = false
	host.CastShadow = false
	host.Transparency = 1
	local r = tonumber(o.radius) or 0.8
	host.Size = Vector3.new(r * 2, 0.05, r * 2)
	host.CFrame = CFrame.new(at)
	host.Parent = folder()
	Debris:AddItem(host, 2.5)
	local e = Instance.new("ParticleEmitter")
	e.Shape = Enum.ParticleEmitterShape.Cylinder
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	e.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	e.ShapePartial = 1
	e.EmissionDirection = if o.dir == "up" then Enum.NormalId.Top else Enum.NormalId.Bottom
	local gold = o.gold == true
	local tint = if gold then Color3.fromRGB(255, 214, 120) else Color3.fromRGB(255, 255, 255)
	e.Color = if gold then ColorSequence.new(Color3.fromRGB(255, 240, 190), tint) else ColorSequence.new(tint)
	e.LightEmission = if o.puff then 0.2 else 0.8
	e.LightInfluence = 0
	local sz = tonumber(o.size) or (if o.puff then 0.5 else 0.22)
	e.Size = if o.puff
		then NumberSequence.new({ NumberSequenceKeypoint.new(0, sz * 0.5), NumberSequenceKeypoint.new(1, sz * 1.6) })
		else NumberSequence.new({ NumberSequenceKeypoint.new(0, sz), NumberSequenceKeypoint.new(0.6, sz * 0.7), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = if o.puff
		then NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
		else NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.7, 0.2), NumberSequenceKeypoint.new(1, 1) })
	local life = tonumber(o.life) or (if o.puff then 0.7 else 0.55)
	e.Lifetime = NumberRange.new(life * 0.6, life)
	local sp = tonumber(o.speed) or (if o.puff then 2.5 else 6)
	e.Speed = NumberRange.new(sp * 0.5, sp)
	e.SpreadAngle = Vector2.new(if o.puff then 25 else 40, if o.puff then 25 else 40)
	e.Acceleration = if o.puff then Vector3.new(0, -1, 0) else Vector3.new(0, -14, 0)
	e.Drag = if o.puff then 2 else 1.2
	e.RotSpeed = NumberRange.new(-180, 180)
	e.Rotation = NumberRange.new(0, 360)
	e.Rate = 0
	if o.puff then e.Texture = "rbxasset://textures/particles/smoke_main.dds" end
	e.Parent = host
	local n = math.max(1, math.floor(tonumber(o.count) or 20))
	e:Emit(n)
	table.insert(bursts, { at = at, count = n, gold = gold, puff = o.puff == true, texture = e.Texture, emitter = e, t = os.clock() })
	while #bursts > 6 do table.remove(bursts, 1) end
	return e
end

function ShotFX.bursts(): { any }
	return bursts
end

-- A gold (or any) glow on a part that fades out over `time`.
function ShotFX.glow(part: Instance?, colour: Color3, time: number): Highlight?
	if not (part and part:IsA("BasePart") and part.Parent) then return nil end
	local h = Instance.new("Highlight")
	h.Name = "BS_ShotGlow"
	h.Adornee = part
	h.FillColor = colour
	h.OutlineColor = colour
	h.FillTransparency = 0.35
	h.OutlineTransparency = 0
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Parent = folder()
	Debris:AddItem(h, time + 0.2)
	TweenService:Create(h, TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ FillTransparency = 1, OutlineTransparency = 1 }):Play()
	return h
end

return ShotFX
