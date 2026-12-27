--!strict
--[[
	Broadcast — the office TV cuts away to a podium.

	The wall TV normally shows the BNN studio card and a headline crawl. When
	the loudest source on the feed says something big, SetPieces (server) fires
	the `SetPiece` remote and every TV in the room cuts, together, to a live
	address: a figure behind a podium, a lower third carrying the post, and a
	LIVE badge. After HOLD seconds it cuts back.

	Three things this deliberately is NOT:

	  * NOT a likeness. The figure is a suit, a gold tie and grey hair with a
	    blank head — no face, no crest, no wording on the seal. It reads as
	    "a politician at a podium" and as nobody in particular, which is the
	    only version of this joke worth shipping.
	  * NOT a signal. Whether a post gets the podium is decided server-side so
	    that a noise post is aired at exactly the rate a signal post is; see
	    the bigShare comment in SetPieces. Nothing on this side may add
	    information, which is why the lower third shows the post's own text and
	    handle and nothing about how far anything is about to move.
	  * NOT a new screen. It is an overlay on the TV that already exists, so
	    everything WallDisplays knows about facing, distance and write budget
	    still applies: a broadcast on a TV nobody can see costs nothing.

	The set is a real 3D model (ServerStorage.SetPieces.BROADCAST_Set, copied
	to ReplicatedStorage.SetPieceModels by the server) shown in a ViewportFrame
	rather than drawn as flat rectangles, because a podium built out of Frames
	looks exactly like a podium built out of Frames. The camera comes from the
	model via its own CamRig part, so the shot can be re-aimed in Studio
	without touching this file.

	USED BY WallDisplays AS:
	    local bc = Broadcast.new(bgFrame)     -- one per TV, built with the TV
	    bc:show({ display = ..., handle = ..., text = ..., hold = 9 })
	    bc:hide()
	    bc:step(dt, visible)                  -- from the existing Heartbeat
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Broadcast = {}
Broadcast.__index = Broadcast

local NAVY_DEEP = Color3.fromRGB(8, 13, 26)
local NAVY_BAR  = Color3.fromRGB(14, 22, 44)
local GOLD      = Color3.fromRGB(212, 168, 62)
local WHITE     = Color3.fromRGB(240, 244, 252)
local RED       = Color3.fromRGB(205, 40, 40)

local CUT_TIME  = 0.18   -- the cut itself: fast, because a TV cut is not a fade

-- The set, fetched once and shared. Every TV clones it — a ViewportFrame will
-- not render a model it does not own.
local template: Model? = nil
local function setTemplate(): Model?
	if template then return template end
	local folder = ReplicatedStorage:FindFirstChild("SetPieceModels")
	local m = folder and folder:FindFirstChild("BROADCAST_Set")
	if m and m:IsA("Model") then template = m end
	return template
end

local function text(parent: Instance, size: UDim2, pos: UDim2, font: Enum.Font, colour: Color3): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size, t.Position = size, pos
	t.Font, t.TextColor3 = font, colour
	t.TextScaled = true
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.Text = ""
	t.Parent = parent
	return t
end

function Broadcast.new(bg: Frame)
	local self = setmetatable({}, Broadcast)

	-- Above the studio card and the lower third, both of which keep running
	-- underneath; cutting back is then just hiding this.
	local root = Instance.new("Frame")
	root.Name = "Broadcast"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundColor3 = NAVY_DEEP
	root.BorderSizePixel = 0
	root.ClipsDescendants = true
	root.Visible = false
	root.ZIndex = 20
	root.Parent = bg
	self.root = root

	local vp = Instance.new("ViewportFrame")
	vp.Size = UDim2.fromScale(1, 1)
	vp.BackgroundColor3 = NAVY_DEEP
	vp.BorderSizePixel = 0
	vp.Ambient = Color3.fromRGB(150, 150, 160)
	vp.LightColor = Color3.fromRGB(255, 250, 238)
	vp.LightDirection = Vector3.new(-0.4, -1, -0.6)
	vp.ZIndex = 20
	vp.Parent = root
	self.vp = vp

	self.figure = nil :: Model?
	self.figureHome = nil :: CFrame?
	self.set = nil :: Model?

	local src = setTemplate()
	if src then
		local set = src:Clone()
		set.Parent = vp
		local cam = Instance.new("Camera")
		local rig = set:FindFirstChild("CamRig") :: BasePart?
		cam.CFrame = rig and rig.CFrame or CFrame.lookAt(Vector3.new(0, 5.6, -15.5), Vector3.new(0, 4.9, -1.5))
		cam.FieldOfView = 42
		cam.Parent = vp
		vp.CurrentCamera = cam
		if rig then rig:Destroy() end
		local fig = set:FindFirstChild("Figure")
		if fig and fig:IsA("Model") then
			self.figure = fig
			self.figureHome = fig:GetPivot()
		end
		self.set = set
	else
		-- No set replicated. Say so on the screen rather than cutting to a
		-- blank navy rectangle that looks like a bug, because it is one.
		local warnT = text(vp, UDim2.fromScale(0.9, 0.2), UDim2.fromScale(0.05, 0.36),
			Enum.Font.GothamBold, Color3.fromRGB(150, 160, 180))
		warnT.TextXAlignment = Enum.TextXAlignment.Center
		warnT.Text = "SIGNAL LOST"
	end

	-- ── LIVE badge, top left ──
	local liveBox = Instance.new("Frame")
	liveBox.Size = UDim2.fromScale(0.13, 0.10)
	liveBox.Position = UDim2.fromScale(0.035, 0.06)
	liveBox.BackgroundColor3 = RED
	liveBox.BorderSizePixel = 0
	liveBox.ZIndex = 22
	liveBox.Parent = root
	local liveT = text(liveBox, UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), Enum.Font.GothamBlack, WHITE)
	liveT.TextXAlignment = Enum.TextXAlignment.Center
	liveT.ZIndex = 22
	liveT.Text = "LIVE"

	-- ── lower third ──
	local lower = Instance.new("Frame")
	lower.Size = UDim2.fromScale(1, 0.30)
	lower.Position = UDim2.fromScale(0, 0.70)
	lower.BackgroundColor3 = NAVY_BAR
	lower.BorderSizePixel = 0
	lower.ZIndex = 22
	lower.Parent = root

	local rule = Instance.new("Frame")
	rule.Size = UDim2.fromScale(1, 0.06)
	rule.Position = UDim2.fromScale(0, 0)
	rule.BackgroundColor3 = GOLD
	rule.BorderSizePixel = 0
	rule.ZIndex = 23
	rule.Parent = lower

	-- The name plate is gold-on-navy and the headline is WHITE. Grey here
	-- would read as a placeholder; see docs/DESIGN_SYSTEM.md.
	local who = text(lower, UDim2.fromScale(0.60, 0.28), UDim2.fromScale(0.035, 0.14),
		Enum.Font.GothamBlack, GOLD)
	who.ZIndex = 23
	self.who = who

	local body = text(lower, UDim2.fromScale(0.93, 0.44), UDim2.fromScale(0.035, 0.46),
		Enum.Font.GothamBold, WHITE)
	body.TextWrapped = true
	body.ZIndex = 23
	self.body = body

	self.endsAt = 0
	self.bob = 0
	return self
end

--[[
	Cut to the podium. `p` is the SetPiece payload: display, handle, text and
	hold. Every field is read defensively — a broadcast that throws would take
	the whole wall-display Heartbeat with it.
]]
function Broadcast:show(p: any)
	local display = tostring((typeof(p) == "table" and p.display) or "")
	local handle = tostring((typeof(p) == "table" and p.handle) or "")
	local body = (typeof(p) == "table" and type(p.text) == "string") and p.text or ""
	if display == "" and handle == "" then display = "LIVE ADDRESS" end

	self.who.Text = handle ~= "" and (string.upper(display) .. "   " .. handle) or string.upper(display)
	self.body.Text = body
	self.endsAt = os.clock() + (tonumber(typeof(p) == "table" and p.hold) or 9)

	if not self.root.Visible then
		self.root.Visible = true
		self.root.BackgroundTransparency = 1
		self.vp.ImageTransparency = 1
		TweenService:Create(self.vp, TweenInfo.new(CUT_TIME), { ImageTransparency = 0 }):Play()
		TweenService:Create(self.root, TweenInfo.new(CUT_TIME), { BackgroundTransparency = 0 }):Play()
	end
end

function Broadcast:hide()
	self.endsAt = 0
	if not self.root.Visible then return end
	TweenService:Create(self.vp, TweenInfo.new(CUT_TIME), { ImageTransparency = 1 }):Play()
	local t = TweenService:Create(self.root, TweenInfo.new(CUT_TIME), { BackgroundTransparency = 1 })
	t.Completed:Connect(function()
		-- a second broadcast can land inside the 0.18s cut-back; if one has,
		-- endsAt is non-zero again and the screen stays up
		if self.endsAt == 0 then self.root.Visible = false end
	end)
	t:Play()
end

function Broadcast:isOn(): boolean
	return self.root.Visible
end

--[[
	The idle bob. He is giving a speech, so he rocks very slightly and shifts
	his weight; anything more would need a rig and an animation, and anything
	less reads as a photograph of a podium.

	Only stepped when the TV is actually visible — this is one CFrame write per
	frame per TV, which is exactly the kind of thing that made the header of
	WallDisplays what it is.
]]
function Broadcast:step(dt: number, visible: boolean)
	if self.endsAt > 0 and os.clock() >= self.endsAt then
		self:hide()
		return
	end
	if not visible or not self.root.Visible then return end
	local fig, home = self.figure, self.figureHome
	if not fig or not home then return end
	self.bob += dt
	-- PERF (2026-10-18): the bob is a few hundredths of a stud on a 31-part figure
	-- inside a ViewportFrame; measured 5-9 ms/s of client Lua at 60 Hz. 30 Hz
	-- halves it and reads the same (the sway's fastest term is 2.3 rad/s).
	self.bobAcc = (self.bobAcc or 0) + dt
	if self.bobAcc < 1 / 30 then return end
	self.bobAcc = 0
	local t = self.bob
	fig:PivotTo(home
		* CFrame.new(math.sin(t * 0.9) * 0.10, math.sin(t * 2.3) * 0.045, 0)
		* CFrame.Angles(0, math.sin(t * 0.7) * 0.05, math.sin(t * 1.3) * 0.012))
end

return Broadcast
