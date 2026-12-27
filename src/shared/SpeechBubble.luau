--!strict
--[[
	SpeechBubble (2026-10-11) — a line over an NPC's head, the one way to
	draw it. The owner on the pitchman's old navy box with the gold outline
	and the rotated gold square for a tail: "I really hate that dialogue
	box. It looks so ugly."

	What it is: a white rounded bubble, navy Builder Sans, a soft navy drop
	shadow, and a tail that is the same white as the bubble (a rotated,
	round-tipped square half-tucked under the body, so it reads as one
	shape). Sized to its line: measured, never TextScaled. Pops in, bumps
	when the line changes, fades out.

	SIZE, and why (NPC & FX taste, 2026-09-30: "no pixel-sized billboards",
	they change size against the world as you zoom): the billboard is HALF
	studs, half pixels. The stud half makes it shrink with distance like
	the man it belongs to; the pixel half is a floor, so the text never
	drops under ~13 px before MaxDistance (40 studs) hides it. Pure studs
	went unreadable at 20 studs; pure pixels is the thing she hates. Close
	up it stops growing at 1.3x (MAX_FIT). Measured in Play at 1393x841:
	text 25 px up close, 22 px at 20 studs, 16 px at 39.
	The client keeps the drawing in step with that size (a UIScale fed
	from the canvas's AbsoluteSize, see bindClient), so corners, padding
	and text all scale together instead of the text being re-fitted.

	Server or client:
	    local b = SpeechBubble.build(head, "SELL ME THIS PEN.", { above = 2.5, name = "PEN_Bubble" })
	    SpeechBubble.say(b, "Anyone.")     -- re-measures, bumps
	    SpeechBubble.hide(b, true)         -- fades out, then destroys
	Client, once (SpeechBubbles.client.luau): SpeechBubble.bindClient()
	— the animation is local to each client; a server-side tween would
	replicate as a stutter. Without the binder the bubble simply shows.
]]

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")

local SpeechBubble = {}

SpeechBubble.TAG = "BS_SpeechBubble"

-- design px (the drawing at UIScale 1)
local TEXT = 19
local PAD_X, PAD_Y = 18, 11
local MAX_TEXT_W = 236
local MIN_W = 60
local RADIUS = 14
local TAIL = 16          -- the tail square's side; ~11 px shows below the body
local TAIL_DROP = 11     -- how far the tail tip hangs under the body
local SHADOW = 3         -- the drop shadow's offset
-- half studs, half pixels (see the header): px per stud for the stud half
local PPS = 40
local STUD_SHARE = 0.5
local MAX_FIT = 1.3      -- the largest the drawing gets (text ~25 px), however close

local BODY = Color3.fromRGB(250, 251, 254)
local BODY_LO = Color3.fromRGB(232, 237, 247)    -- the bottom of the body's gloss
local INK = Color3.fromRGB(22, 34, 74)           -- Theme.V8.NAVY_INK
local SHADE = Color3.fromRGB(5, 8, 26)           -- Theme.V8.OUTLINE
local SHADE_ALPHA = 0.72
local FACE = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)

export type Bubble = {
	gui: BillboardGui,
	design: Frame,
	label: TextLabel,
}

local function frame(parent: Instance, name: string, colour: Color3, alpha: number, z: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = colour
	f.BackgroundTransparency = alpha
	f.BorderSizePixel = 0
	f.ZIndex = z
	f.Parent = parent
	return f
end

local function corner(parent: Instance, px: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, px)
	c.Parent = parent
end

-- GothamBold is a touch WIDER than Builder Sans ExtraBold (Theme's
-- TONE_MEASURE_FONT note), so a box measured with it never clips.
local function measure(text: string): Vector2
	local ok, v = pcall(function()
		return TextService:GetTextSize(text, TEXT, Enum.Font.GothamBold, Vector2.new(MAX_TEXT_W, 1000))
	end)
	if ok and typeof(v) == "Vector2" then return v end
	return Vector2.new(math.min(#text * TEXT * 0.62, MAX_TEXT_W), TEXT * 1.3 * math.ceil(#text * TEXT * 0.62 / MAX_TEXT_W))
end

local function fit(b: Bubble, text: string)
	local tb = measure(text)
	local w = math.max(math.ceil(tb.X) + PAD_X * 2, MIN_W)
	local bodyH = math.ceil(tb.Y) + PAD_Y * 2
	local h = bodyH + TAIL_DROP + SHADOW
	b.design.Size = UDim2.fromOffset(w, h)
	local pop = b.design:FindFirstChild("Pop")
	if not pop then return end
	local body = pop:FindFirstChild("Body")
	if body then (body :: Frame).Size = UDim2.new(1, 0, 0, bodyH) end
	local shadow = pop:FindFirstChild("Shadow")
	if shadow then (shadow :: Frame).Size = UDim2.new(1, 0, 0, bodyH) end
	for _, n in ipairs({ "Tail", "TailShadow" }) do
		local t = pop:FindFirstChild(n)
		if t then
			-- centre so the tip (half the diagonal down) lands TAIL_DROP under the body
			local cy = bodyH + TAIL_DROP - TAIL * math.sqrt(2) / 2
			;(t :: Frame).Position = UDim2.fromOffset(w / 2, cy + (if n == "TailShadow" then SHADOW else 0))
		end
	end
	local h2 = h * 2
	b.gui.Size = UDim2.new(w * STUD_SHARE / PPS, math.floor(w * (1 - STUD_SHARE)), h2 * STUD_SHARE / PPS, math.floor(h2 * (1 - STUD_SHARE)))
	b.gui:SetAttribute("SB_W", w)
	b.label.Text = text
end

--[[
	Build a bubble over `host`. opts:
	  above        studs over the host's centre for the tail tip (default 2.6)
	  name         the BillboardGui's name (default "SpeechBubble")
	  maxDistance  studs (default 40)
	  alwaysOnTop  default true: a line is the point of the moment
]]
function SpeechBubble.build(host: BasePart, text: string?, opts: { [string]: any }?): Bubble
	local o = opts or {}
	local g = Instance.new("BillboardGui")
	g.Name = tostring(o.name or "SpeechBubble")
	g.Adornee = host
	g.StudsOffsetWorldSpace = Vector3.new(0, tonumber(o.above) or 2.6, 0)
	-- the canvas is twice the drawing's height and the drawing stands on
	-- its middle line, which is the anchor point: the tail tip lands there
	-- whatever the size (no SizeOffset sign to get wrong)
	g.MaxDistance = tonumber(o.maxDistance) or 40
	g.AlwaysOnTop = if o.alwaysOnTop == nil then true else o.alwaysOnTop == true
	g.LightInfluence = 0
	g.ResetOnSpawn = false
	g.ClipsDescendants = false
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g:SetAttribute("SB_Seq", 0)
	g:SetAttribute("SB_Shown", true)

	-- the drawing, in design px, bottom-centre on the canvas; bindClient
	-- scales it to the canvas
	local design = Instance.new("Frame")
	design.Name = "Design"
	design.BackgroundTransparency = 1
	design.AnchorPoint = Vector2.new(0.5, 1)
	design.Position = UDim2.fromScale(0.5, 0.5)
	design.Parent = g
	local fitScale = Instance.new("UIScale")
	fitScale.Name = "Fit"
	fitScale.Parent = design

	-- Pop: the pop-in / bump scale, pivoting on the tail tip
	local pop = Instance.new("Frame")
	pop.Name = "Pop"
	pop.BackgroundTransparency = 1
	pop.AnchorPoint = Vector2.new(0.5, 1)
	pop.Position = UDim2.fromScale(0.5, 1)
	pop.Size = UDim2.fromScale(1, 1)
	pop.Parent = design
	local popScale = Instance.new("UIScale")
	popScale.Name = "PopScale"
	popScale.Parent = pop

	-- the shadow: the body's shape, SHADOW px lower, in translucent navy
	local shadow = frame(pop, "Shadow", SHADE, SHADE_ALPHA, 1)
	shadow.Position = UDim2.fromOffset(0, SHADOW)
	corner(shadow, RADIUS)
	local tailShadow = frame(pop, "TailShadow", SHADE, SHADE_ALPHA, 1)
	tailShadow.AnchorPoint = Vector2.new(0.5, 0.5)
	tailShadow.Size = UDim2.fromOffset(TAIL, TAIL)
	tailShadow.Rotation = 45
	corner(tailShadow, 3)

	-- the tail: body-white, half under the body, round-tipped
	local tail = frame(pop, "Tail", BODY_LO, 0, 2)
	tail.AnchorPoint = Vector2.new(0.5, 0.5)
	tail.Size = UDim2.fromOffset(TAIL, TAIL)
	tail.Rotation = 45
	corner(tail, 3)

	local body = frame(pop, "Body", BODY, 0, 3)
	corner(body, RADIUS)
	-- a soft top-to-bottom gloss on the FRAME (never on the text label)
	local gloss = Instance.new("UIGradient")
	gloss.Rotation = 90
	gloss.Color = ColorSequence.new(BODY, BODY_LO)
	gloss.Parent = body

	local label = Instance.new("TextLabel")
	label.Name = "Line"
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromOffset(PAD_X, PAD_Y)
	label.Size = UDim2.new(1, -PAD_X * 2, 1, -PAD_Y * 2)
	label.FontFace = FACE
	-- TextWrapped before anything to do with size, and a fixed size: this
	-- place's default TextSize is 8
	label.TextWrapped = true
	label.TextScaled = false
	label.TextSize = TEXT
	label.TextColor3 = INK
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.RichText = false
	label.Text = ""
	label.ZIndex = 4
	label.Parent = body

	local b: Bubble = { gui = g, design = design, label = label }
	fit(b, text or "")
	CollectionService:AddTag(g, SpeechBubble.TAG)
	g.Parent = host
	return b
end

-- A new line: re-measured and bumped (on clients that run bindClient).
function SpeechBubble.say(b: Bubble, text: string)
	if not b.gui.Parent then return end
	if b.label.Text == text and b.gui:GetAttribute("SB_Shown") == true then return end
	fit(b, text)
	b.gui:SetAttribute("SB_Shown", true)
	b.gui:SetAttribute("SB_Seq", (tonumber(b.gui:GetAttribute("SB_Seq")) or 0) + 1)
end

-- Fade it out; `destroy` removes it once the fade is done.
function SpeechBubble.hide(b: Bubble, destroy: boolean?)
	if not b.gui.Parent then return end
	b.gui:SetAttribute("SB_Shown", false)
	if destroy then
		task.delay(0.35, function()
			if b.gui.Parent then b.gui:Destroy() end
		end)
	end
end

-- ─────────────────────────────────────────────────────────────────────
-- the client half: fit to the canvas, pop in, bump, fade out
-- ─────────────────────────────────────────────────────────────────────
local FADE_PARTS = {
	-- name, property
	{ "Shadow", "BackgroundTransparency" },
	{ "TailShadow", "BackgroundTransparency" },
	{ "Tail", "BackgroundTransparency" },
	{ "Body", "BackgroundTransparency" },
	{ "Line", "TextTransparency" },
}

local function animate(g: BillboardGui)
	local design = g:WaitForChild("Design", 5) :: Frame?
	if not design then return end
	local pop = design:WaitForChild("Pop", 5) :: Frame?
	if not pop then return end
	local fitScale = design:FindFirstChild("Fit") :: UIScale?
	local popScale = pop:FindFirstChild("PopScale") :: UIScale?
	if not (fitScale and popScale) then return end

	local parts: { { any } } = {}
	for _, spec in ipairs(FADE_PARTS) do
		local inst = pop:FindFirstChild(spec[1], true)
		if inst then table.insert(parts, { inst, spec[2], (inst :: any)[spec[2]] }) end
	end

	local function refit()
		local w = tonumber(g:GetAttribute("SB_W")) or 0
		if w > 0 and g.AbsoluteSize.X > 0 then
			-- capped: right next to him the stud half would make a 50 px
			-- line; past ~14 studs it shrinks with the world as designed
			fitScale.Scale = math.min(g.AbsoluteSize.X / w, MAX_FIT)
		end
	end
	refit()
	g:GetPropertyChangedSignal("AbsoluteSize"):Connect(refit)
	g:GetAttributeChangedSignal("SB_W"):Connect(refit)

	local function fade(shown: boolean, t: number)
		for _, p in ipairs(parts) do
			local goal = if shown then p[3] else 1
			TweenService:Create(p[1], TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { [p[2]] = goal }):Play()
		end
	end
	local function setAll(alpha: number?)
		for _, p in ipairs(parts) do (p[1] :: any)[p[2]] = alpha or p[3] end
	end

	-- pop in: from 60 %, transparent, with a little overshoot
	local function popIn()
		setAll(1)
		popScale.Scale = 0.6
		fade(true, 0.16)
		TweenService:Create(popScale, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
	if g:GetAttribute("SB_Shown") ~= false then popIn() else setAll(1) end

	local shown = g:GetAttribute("SB_Shown") ~= false
	g:GetAttributeChangedSignal("SB_Shown"):Connect(function()
		local now = g:GetAttribute("SB_Shown") ~= false
		if now == shown then return end
		shown = now
		if now then
			popIn()
		else
			fade(false, 0.22)
			TweenService:Create(popScale, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.85 }):Play()
		end
	end)
	-- a new line: a small bump, so the eye notices the text changed
	g:GetAttributeChangedSignal("SB_Seq"):Connect(function()
		if not shown then return end
		popScale.Scale = 0.9
		TweenService:Create(popScale, TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end)
end

local bound = false
function SpeechBubble.bindClient()
	if bound or not RunService:IsClient() then return end
	bound = true
	CollectionService:GetInstanceAddedSignal(SpeechBubble.TAG):Connect(function(g)
		if g:IsA("BillboardGui") then task.spawn(animate, g) end
	end)
	for _, g in ipairs(CollectionService:GetTagged(SpeechBubble.TAG)) do
		if g:IsA("BillboardGui") then task.spawn(animate, g) end
	end
end

return SpeechBubble
