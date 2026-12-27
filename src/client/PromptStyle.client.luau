--!strict
--[[
	PromptStyle (client) — 2026-10-06, the owner's pick "C" from
	docs/mockups/ui_directions.html, "for everything".

	Every ProximityPrompt in the game is drawn as THE GOLD HOLD RING: a
	navy disc with the key on it, inside a gold ring that fills clockwise
	from the top while the key is held (a tap prompt shows it full), and the
	action under it in white with a black edge (Fredoka One, the owner's
	"sweet, minimal" Spin a Kitten look; no studs). The object line sits
	smaller above the action.

	How: each prompt is switched to Style = Custom on this client and drawn
	here on PromptShown / PromptHidden (the engine still owns range, line of
	sight, the hold timer and the trigger; we only draw). Sized from the
	screen height (the Scale rule: the billboard's pixel size is a fraction
	of the viewport, recomputed on resize). Touch: the ring is a button
	(InputHoldBegin / InputHoldEnd). Pad: the key shows the pad button.

	Config.PROMPT_STYLE.ENABLED = false hands every prompt back to Roblox's
	default. A prompt with the attribute BSDefaultPrompt = true is left alone.
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any
local PS = Config.PROMPT_STYLE or {}
if PS.ENABLED == false then return end

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local NAVY = Color3.fromRGB(16, 27, 62)
local GOLD = Color3.fromRGB(245, 197, 66)
local INK = Color3.fromRGB(5, 8, 26)
local TRACK = Color3.fromRGB(40, 48, 78)
local SOFT = Color3.fromRGB(214, 222, 245)
-- 2026-10-07 the owner: "too loud, the E is too big" — a calmer, formal face
local FACE = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
local KEY_FACE = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)

local RING_OF_SCREEN = tonumber(PS.RING_OF_SCREEN) or 0.07   -- ring diameter / screen height
local MIN_RING = tonumber(PS.MIN_RING) or 44                  -- px: a thumb on a phone

local PAD_NAMES = {
	ButtonA = "A", ButtonB = "B", ButtonX = "X", ButtonY = "Y",
	ButtonL1 = "LB", ButtonR1 = "RB", ButtonL2 = "LT", ButtonR2 = "RT",
	DPadUp = "↑", DPadDown = "↓", DPadLeft = "←", DPadRight = "→",
}

-- (2026-10-22): a respawn clears every Folder in PlayerGui, and every ring
-- after it was parented to the dead folder (no prompt drew at all after a
-- reset); promptFolder() makes a fresh one whenever it is gone
local folder: Folder? = nil
local function promptFolder(): Folder
	local f = folder
	if f and f.Parent == playerGui then return f end
	local nf = Instance.new("Folder")
	nf.Name = "BS_Prompts"
	nf.Parent = playerGui
	folder = nf
	return nf
end
promptFolder()

local function ringPx(): number
	local vp = (Workspace.CurrentCamera and Workspace.CurrentCamera.ViewportSize) or Vector2.new(1393, 841)
	return math.max(MIN_RING, math.floor(vp.Y * RING_OF_SCREEN + 0.5))
end

local function keyText(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType): string
	if inputType == Enum.ProximityPromptInputType.Gamepad then
		return PAD_NAMES[prompt.GamepadKeyCode.Name] or prompt.GamepadKeyCode.Name
	elseif inputType == Enum.ProximityPromptInputType.Touch then
		return "TAP"
	end
	local n = prompt.KeyboardKeyCode.Name
	return if #n <= 2 then n else (string.sub(n, 1, 3))
end

local function stroke(parent: Instance, thick: number, mode: Enum.ApplyStrokeMode?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = INK
	s.Thickness = thick
	s.LineJoinMode = Enum.LineJoinMode.Round
	if mode then s.ApplyStrokeMode = mode end
	s.Parent = parent
	return s
end

local function circle(parent: Instance, name: string, size: number, colour: Color3): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromScale(size, size)
	f.BackgroundColor3 = colour
	f.BorderSizePixel = 0
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = f
	f.Parent = parent
	return f
end

--[[
	The radial fill: two clipped halves, each holding a full gold disc whose
	UIGradient is opaque on one side of a line through the centre; turning
	the gradient sweeps that line. Right half: 0..180 deg for p 0..0.5;
	left half: 180..360 deg for p 0.5..1 (clockwise from 12 o'clock).
]]
local function makeFill(ring: Frame): (number) -> ()
	local grads = {}
	for i, side in ipairs({ "R", "L" }) do
		local clip = Instance.new("Frame")
		clip.Name = "Clip" .. side
		clip.BackgroundTransparency = 1
		clip.ClipsDescendants = true
		clip.Size = UDim2.fromScale(0.5, 1)
		clip.Position = if side == "R" then UDim2.fromScale(0.5, 0) else UDim2.fromScale(0, 0)
		clip.ZIndex = 2
		clip.Parent = ring
		local disc = Instance.new("Frame")
		disc.Name = "Disc"
		disc.BackgroundColor3 = GOLD
		disc.BorderSizePixel = 0
		disc.Size = UDim2.fromScale(2, 1)
		disc.Position = if side == "R" then UDim2.fromScale(-1, 0) else UDim2.fromScale(0, 0)
		disc.ZIndex = 2
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = disc
		local g = Instance.new("UIGradient")
		g.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(0.501, 1), NumberSequenceKeypoint.new(1, 1),
		})
		-- a little light on the metal
		g.Color = ColorSequence.new(Color3.fromRGB(255, 236, 160), Color3.fromRGB(214, 150, 40))
		g.Parent = disc
		disc.Parent = clip
		grads[i] = g
	end
	return function(p: number)
		p = math.clamp(p, 0, 1)
		grads[1].Rotation = 180 * math.min(p * 2, 1)
		grads[2].Rotation = 180 + 180 * math.clamp(p * 2 - 1, 0, 1)
	end
end

type View = {
	gui: BillboardGui,
	scale: UIScale,
	setFill: (number) -> (),
	key: TextLabel,
	action: TextLabel,
	object: TextLabel,
	fillTween: Tween?,
	progress: NumberValue,
	conns: { RBXScriptConnection },
}

local views: { [ProximityPrompt]: View } = {}

--[[
	(2026-10-21) STACKING. Every ring is drawn on its prompt's parent, so two
	prompts on ONE part were drawn on the same spot, the newer on top: live,
	the vending machine's BROWSE sat exactly under TAKE A JELLY (both on
	VM_Keypad) and only the jelly could be seen or tapped. Prompts that share
	a parent now stand side by side, centred on it, in BSStackOrder (then
	name). STACK_STEP is a fraction of the billboard's width.

	FOCUS. A prompt with BSPromptPriority above another's hides that one's
	ring while the two overlap on screen, so a tap lands on the one that
	matters (PUTT over the desk's PC / FLIP rings beside a green). On touch a
	prompt marked BSTouchAlways is AlwaysShow: OnePerButton shows ONE prompt
	on a phone, whatever the keys (a keyboard keeps its own rule, where two
	AlwaysShow prompts on one key would both fire).
]]
local STACK_STEP = tonumber(PS.STACK_STEP) or 0.7

local function stackOrder(p: ProximityPrompt): number
	return tonumber(p:GetAttribute("BSStackOrder")) or 50
end

local function restack(adornee: Instance?)
	if not adornee then return end
	local list: { ProximityPrompt } = {}
	for p, v in pairs(views) do
		if v.gui.Adornee == adornee then table.insert(list, p) end
	end
	table.sort(list, function(a, b)
		local oa, ob = stackOrder(a), stackOrder(b)
		if oa ~= ob then return oa < ob end
		return a.Name < b.Name
	end)
	local n = #list
	for i, p in ipairs(list) do
		local v = views[p]
		-- REAL DEVICE (2026-10-21): on a short (phone) screen the rings stand
		-- 2.6 rings apart (94 px at 36), not 0.7 of a 160-px billboard (112):
		-- three rings span 224 px, not 260, and the labels still clear
		local step = STACK_STEP
		local ring = tonumber(v and v.gui:GetAttribute("RingPx"))
		local vpY = (Workspace.CurrentCamera and Workspace.CurrentCamera.ViewportSize.Y) or 841
		if v and ring and vpY < 600 and v.gui.Size.X.Offset > 0 then
			step = math.min(STACK_STEP, ring * 2.6 / v.gui.Size.X.Offset)
		end
		if v then v.gui.SizeOffset = Vector2.new((i - (n + 1) / 2) * step, 0) end
		-- (2026-10-22): one object line per stack; two "VENDING MACHINE"s ran
		-- into each other on a phone (the Text is blanked, so the rows keep their height)
		if v then
			v.object.Text = if i > 1 and p.ObjectText == list[1].ObjectText then "" else p.ObjectText
		end
	end
end

local function layout(v: View, prompt: ProximityPrompt)
	local d = ringPx()
	local labelH = math.floor(d * 0.36)
	local objH = if prompt.ObjectText ~= "" then math.floor(d * 0.28) else 0
	local w = math.max(d * 4, 160)
	v.gui.Size = UDim2.fromOffset(w, d + labelH + objH + 6)
	v.gui:SetAttribute("RingPx", d)
end

local function build(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType): View
	local gui = Instance.new("BillboardGui")
	gui.Name = "BS_Prompt"
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false
	gui.Active = true
	gui.ClipsDescendants = false
	local adornee = prompt.Parent
	gui.Adornee = if adornee and (adornee:IsA("BasePart") or adornee:IsA("Attachment") or adornee:IsA("Model")) then adornee :: any else nil

	local root = Instance.new("Frame")
	root.Name = "Root"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Scale = 0.6
	scale.Parent = root

	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Vertical
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Bottom
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 2)
	list.Parent = root

	-- the ring (a button, so a thumb can hold it)
	local ringBtn = Instance.new("TextButton")
	ringBtn.Name = "Ring"
	ringBtn.Text = ""
	ringBtn.AutoButtonColor = false
	ringBtn.BackgroundColor3 = TRACK
	ringBtn.BorderSizePixel = 0
	ringBtn.LayoutOrder = 1
	ringBtn.SizeConstraint = Enum.SizeConstraint.RelativeYY
	ringBtn.Parent = root
	local rc = Instance.new("UICorner")
	rc.CornerRadius = UDim.new(0.5, 0)
	rc.Parent = ringBtn
	stroke(ringBtn, 1.5, Enum.ApplyStrokeMode.Border)
	local setFill = makeFill(ringBtn :: any)

	local disc = circle(ringBtn, "Key", 0.8, NAVY)   -- a thinner gold ring
	disc.ZIndex = 3
	stroke(disc, 1, Enum.ApplyStrokeMode.Border)
	local shine = Instance.new("UIGradient")
	shine.Color = ColorSequence.new(Color3.fromRGB(40, 58, 120), NAVY)
	shine.Rotation = 90
	shine.Parent = disc
	local key = Instance.new("TextLabel")
	key.Name = "KeyText"
	key.BackgroundTransparency = 1
	key.Size = UDim2.fromScale(0.5, 0.5)   -- the E was too big
	key.AnchorPoint = Vector2.new(0.5, 0.5)
	key.Position = UDim2.fromScale(0.5, 0.52)
	key.FontFace = KEY_FACE
	key.TextColor3 = Color3.new(1, 1, 1)
	key.TextScaled = true
	key.ZIndex = 4
	key.Text = keyText(prompt, inputType)
	key.Parent = disc
	stroke(key, 1)

	local object = Instance.new("TextLabel")
	object.Name = "Object"
	object.BackgroundTransparency = 1
	object.FontFace = FACE
	object.TextColor3 = SOFT
	object.TextScaled = true
	object.LayoutOrder = 2
	object.Text = prompt.ObjectText
	object.Visible = prompt.ObjectText ~= ""
	object.Parent = root
	stroke(object, 1)

	local action = Instance.new("TextLabel")
	action.Name = "Action"
	action.BackgroundTransparency = 1
	action.FontFace = FACE
	action.TextColor3 = Color3.new(1, 1, 1)
	action.TextScaled = true
	action.LayoutOrder = 3
	action.Text = prompt.ActionText
	action.Parent = root
	stroke(action, 1.5)

	local progress = Instance.new("NumberValue")
	progress.Value = if prompt.HoldDuration > 0 then 0 else 1
	local v: View = {
		gui = gui, scale = scale, setFill = setFill, key = key, action = action, object = object,
		fillTween = nil, progress = progress, conns = {},
	}
	setFill(progress.Value)
	table.insert(v.conns, progress.Changed:Connect(function(p) setFill(p) end))

	local function size()
		layout(v, prompt)
		local d = gui:GetAttribute("RingPx") :: number
		local total = gui.Size.Y.Offset
		ringBtn.Size = UDim2.fromScale(d / total, d / total)
		local objH = if prompt.ObjectText ~= "" then math.floor(d * 0.28) else 0
		object.Size = UDim2.new(1, 0, objH / total, 0)
		action.Size = UDim2.new(1, 0, math.floor(d * 0.36) / total, 0)
	end
	size()
	if Workspace.CurrentCamera then
		table.insert(v.conns, Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(size))
	end
	for _, prop in ipairs({ "ActionText", "ObjectText" }) do
		table.insert(v.conns, prompt:GetPropertyChangedSignal(prop):Connect(function()
			action.Text = prompt.ActionText
			object.Text = prompt.ObjectText
			object.Visible = prompt.ObjectText ~= ""
			size()
			if views[prompt] then restack(gui.Adornee) end -- (2026-10-22): keep one object line per stack
		end))
	end

	-- touch / click: hold the ring
	table.insert(v.conns, ringBtn.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			prompt:InputHoldBegin()
		end
	end))
	table.insert(v.conns, ringBtn.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			prompt:InputHoldEnd()
		end
	end))

	gui.Parent = promptFolder()
	TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	return v
end

local function drop(prompt: ProximityPrompt)
	local v = views[prompt]
	if not v then return end
	views[prompt] = nil
	restack(v.gui.Adornee) -- (2026-10-21): the rest close up
	for _, c in ipairs(v.conns) do c:Disconnect() end
	if v.fillTween then v.fillTween:Cancel() end
	local t = TweenService:Create(v.scale, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.5 })
	t:Play()
	local gui = v.gui
	task.delay(0.13, function() gui:Destroy() end)
	v.progress:Destroy()
end

local function wants(prompt: ProximityPrompt): boolean
	return prompt:GetAttribute("BSDefaultPrompt") ~= true
end

-- (2026-10-21): touch shows one prompt per "button" (all of them) unless AlwaysShow
local UIS = game:GetService("UserInputService")
local function touchFirst(): boolean
	return UIS.TouchEnabled and not UIS.KeyboardEnabled
end
local touchAlways: { [ProximityPrompt]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local function applyTouchAlways(p: ProximityPrompt)
	if p:GetAttribute("BSTouchAlways") ~= true then return end
	touchAlways[p] = true
	if touchFirst() and p.Exclusivity ~= Enum.ProximityPromptExclusivity.AlwaysShow then
		p.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
	end
end

local function claim(prompt: Instance)
	if prompt:IsA("ProximityPrompt") and wants(prompt) and prompt.Style ~= Enum.ProximityPromptStyle.Custom then
		prompt.Style = Enum.ProximityPromptStyle.Custom
	end
	if prompt:IsA("ProximityPrompt") then
		applyTouchAlways(prompt)
		prompt:GetAttributeChangedSignal("BSTouchAlways"):Connect(function() applyTouchAlways(prompt) end)
	end
end

for _, d in ipairs(Workspace:GetDescendants()) do claim(d) end
Workspace.DescendantAdded:Connect(claim)

ProximityPromptService.PromptShown:Connect(function(prompt, inputType)
	if prompt.Style ~= Enum.ProximityPromptStyle.Custom or not wants(prompt) then return end
	drop(prompt)
	views[prompt] = build(prompt, inputType)
	restack(views[prompt].gui.Adornee) -- (2026-10-21)
end)
ProximityPromptService.PromptHidden:Connect(function(prompt)
	drop(prompt)
end)

ProximityPromptService.PromptButtonHoldBegan:Connect(function(prompt)
	local v = views[prompt]
	if not v or prompt.HoldDuration <= 0 then return end
	if v.fillTween then v.fillTween:Cancel() end
	v.progress.Value = 0
	v.fillTween = TweenService:Create(v.progress, TweenInfo.new(prompt.HoldDuration, Enum.EasingStyle.Linear), { Value = 1 })
	v.fillTween:Play()
end)
ProximityPromptService.PromptButtonHoldEnded:Connect(function(prompt)
	local v = views[prompt]
	if not v or prompt.HoldDuration <= 0 then return end
	if v.fillTween then v.fillTween:Cancel() end
	v.fillTween = TweenService:Create(v.progress, TweenInfo.new(0.15, Enum.EasingStyle.Quad), { Value = 0 })
	v.fillTween:Play()
end)
ProximityPromptService.PromptTriggered:Connect(function(prompt)
	local v = views[prompt]
	if not v then return end
	-- a pop on the trigger
	v.scale.Scale = 1.18
	TweenService:Create(v.scale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end)

-- (2026-10-21) FOCUS: a higher BSPromptPriority hides an overlapping lower
-- ring (and its button), ten times a second; nothing is written unless it changes
do
	local acc = 0
	game:GetService("RunService").Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.1 then return end
		acc = 0
		local cam = Workspace.CurrentCamera
		if not cam then return end
		local shown: { { p: ProximityPrompt, v: View, at: Vector2?, pri: number } } = {}
		local any = false
		for p, v in pairs(views) do
			local pri = tonumber(p:GetAttribute("BSPromptPriority")) or 0
			if pri > 0 then any = true end
			local a = v.gui.Adornee
			local pos: Vector3? = nil
			if a and a:IsA("BasePart") then pos = a.Position
			elseif a and a:IsA("Attachment") then pos = a.WorldPosition
			elseif a and a:IsA("Model") then pos = a:GetPivot().Position end
			local at: Vector2? = nil
			if pos then
				local sp, on = cam:WorldToViewportPoint(pos)
				if on then at = Vector2.new(sp.X, sp.Y) end
			end
			table.insert(shown, { p = p, v = v, at = at, pri = pri })
		end
		local reach = ringPx() * 1.6
		for _, me in ipairs(shown) do
			local hide = false
			if any and me.at then
				for _, other in ipairs(shown) do
					if other.pri > me.pri and other.at and (other.at - (me.at :: Vector2)).Magnitude < reach then
						hide = true
						break
					end
				end
			end
			if me.v.gui.Enabled == hide then me.v.gui.Enabled = not hide end
		end
	end)
	-- the input type can change (a phone with a keyboard attached)
	UIS.LastInputTypeChanged:Connect(function()
		for p in pairs(touchAlways) do
			if p.Parent then
				p.Exclusivity = if touchFirst() then Enum.ProximityPromptExclusivity.AlwaysShow
					else Enum.ProximityPromptExclusivity.OnePerButton
			end
		end
	end)
end

-- tests / the dev panel read this
script:SetAttribute("Ready", true)

-- Measuring without the engine (Studio only): draws `prompt` as if shown on
-- a keyboard, returns its pieces' sizes, then takes it down. The engine only
-- fires PromptShown for a focused window with a live camera.
if game:GetService("RunService"):IsStudio() then
	local preview = Instance.new("BindableFunction")
	preview.Name = "Preview"
	preview.OnInvoke = function(prompt: ProximityPrompt, holdTo: number?)
		drop(prompt)
		local v = build(prompt, Enum.ProximityPromptInputType.Keyboard)
		views[prompt] = v
		v.scale.Scale = 1
		if holdTo then v.progress.Value = holdTo end
		task.wait(0.1)
		local out = { gui = v.gui.Size, ring = 0, key = v.key.Text, action = v.action.TextBounds,
			actionText = v.action.Text, keyBounds = v.key.TextBounds }
		local ring = v.gui:FindFirstChild("Ring", true) :: GuiObject?
		if ring then out.ring = ring.AbsoluteSize end
		return out
	end
	preview.Parent = script
end
