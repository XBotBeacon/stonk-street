--!strict
--[[
	Tester (client) — TESTER (2026-10-18; docs/TESTER_2026-10-18.md). The
	developer's own-screen half of the dev panel's TESTER tab. Required by
	DevPanel.client ONLY after the server's authorised hello, so an ordinary
	player's client never builds any of this (and the server never sends a
	`tester` DevEvent to anyone it has not authorised).

	  THE LOAN CHIP  under the DEV chip, top right: LOAN · THE PUTTING GREEN
	                 (+n), while the Player attribute BSLoans (set by the
	                 server's Dev/Tester) names anything lent. A loan is never
	                 an owned item, and this is how it never looks like one.
	  BALL CAM       DevEvent { kind = "tester", op = "ballCam" }: flips
	                 GolfShot's ball cam through the LOCAL attribute
	                 BS_DevBallCamFlip (a client attribute never replicates).
	  THE OVERLAY    op = "overlay": over THE BACK NINE's windmill, lift doors
	                 and HR chair, a fixed-size label (OPEN / SHUT and the
	                 seconds to the next change, from shared/GolfCourse on the
	                 server clock, exactly what the sim uses) and a strip on the
	                 felt at the gap: green while a ball would pass, red while
	                 not. Local parts, no collision, no query.
	  THE QA CORNER  (2026-10-21) STUDIO ONLY, and built by the server there.
	                 The owner asked why it existed in live: it is never built
	                 in a live server now, not even on her own screen (the
	                 live look-alike green and its prompt are gone with it).
	                 The panel's TRY ON / THE GREEN, NOW stay.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local GolfCourse = require(Shared:WaitForChild("GolfCourse"))
local TesterCorner = require(Shared:WaitForChild("TesterCorner"))

local Theme = require(script.Parent:WaitForChild("Theme"))
local C = Theme.C
local FACE = Theme.FACE

local player = Players.LocalPlayer

local Tester = {}

local opts: any = nil
local chip: Frame? = nil
local chipValue: TextLabel? = nil
local overlay: any = nil

local function log(tone: string, msg: string)
	if opts and opts.log then opts.log("TESTER", tone, msg) end
end

-- ─────────────────────────────────────────────────────────────────────
-- THE LOAN CHIP
-- ─────────────────────────────────────────────────────────────────────
local function nameOf(id: string): string
	for _, list in ipairs({ Config.COSMETICS or {}, (Config :: any).PASS_COSMETICS or {} }) do
		for _, it in ipairs(list) do
			if it.id == id then return string.upper(tostring(it.name or id)) end
		end
	end
	local g = (Config :: any).GROUP_REWARD and (Config :: any).GROUP_REWARD.ITEM
	if g and g.id == id then return string.upper(tostring(g.name or id)) end
	return id
end

local function syncChip()
	if not (chip and chipValue) then return end
	local raw = player:GetAttribute("BSLoans")
	local ids = {}
	if typeof(raw) == "string" then
		for id in string.gmatch(raw, "[^,]+") do table.insert(ids, id) end
	end
	if #ids == 0 then
		chip.Visible = false
		return
	end
	chipValue.Text = nameOf(ids[1]) .. (if #ids > 1 then ("  +%d"):format(#ids - 1) else "")
	chip.Visible = true
end

local function buildChip(root: Instance, devChip: GuiObject)
	local f = Instance.new("Frame")
	f.Name = "LoanChip"
	f.AnchorPoint = Vector2.new(1, 0)
	f.AutomaticSize = Enum.AutomaticSize.X
	f.Size = UDim2.fromOffset(0, 28)
	f.BackgroundColor3 = C.PANEL
	f.BorderSizePixel = 0
	f.Visible = false
	Theme.corner(f, 8)
	Theme.stroke(f, C.EDGE, 1)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.Parent = f
	local l = Instance.new("UIListLayout")
	l.FillDirection = Enum.FillDirection.Horizontal
	l.VerticalAlignment = Enum.VerticalAlignment.Center
	l.Padding = UDim.new(0, 8)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = f
	-- grey the label, never the value
	local tag = Instance.new("TextLabel")
	tag.Name = "Tag"
	tag.BackgroundTransparency = 1
	tag.AutomaticSize = Enum.AutomaticSize.X
	tag.Size = UDim2.fromOffset(0, 28)
	tag.FontFace = FACE.MED
	tag.TextSize = 16
	tag.TextColor3 = C.DIM
	tag.Text = "LOAN"
	tag.LayoutOrder = 1
	tag.Parent = f
	local v = Instance.new("TextLabel")
	v.Name = "Value"
	v.BackgroundTransparency = 1
	v.AutomaticSize = Enum.AutomaticSize.X
	v.Size = UDim2.fromOffset(0, 28)
	v.FontFace = FACE.BOLD
	v.TextSize = 16
	v.TextColor3 = C.INK
	v.Text = ""
	v.LayoutOrder = 2
	v.Parent = f
	f.Parent = root
	chip, chipValue = f, v
	-- under the DEV chip, wherever the panel's fit puts it
	local function place()
		local p = devChip.Position
		f.Position = UDim2.new(p.X.Scale, p.X.Offset, p.Y.Scale, p.Y.Offset + 36)
	end
	place()
	devChip:GetPropertyChangedSignal("Position"):Connect(place)
	player:GetAttributeChangedSignal("BSLoans"):Connect(syncChip)
	syncChip()
end

-- ─────────────────────────────────────────────────────────────────────
-- THE OBSTACLE OVERLAY
-- ─────────────────────────────────────────────────────────────────────
local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

-- seconds from T until `fn(t)` changes, searched in 0.05 s steps over `span`
local function untilChange(fn: (number) -> boolean, T: number, span: number): number
	local now = fn(T)
	local t = 0.05
	while t <= span do
		if fn(T + t) ~= now then return t end
		t += 0.05
	end
	return span
end

local function marker(folder: Instance, name: string, at: Vector3): (Part, TextLabel)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Transparency = 1
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.CFrame = CFrame.new(at)
	p.Parent = folder
	local bb = Instance.new("BillboardGui")
	bb.Name = "Timing"
	bb.Size = UDim2.fromOffset(250, 34) -- fixed pixels: never scales with zoom
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.MaxDistance = 90
	bb.Parent = p
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = C.BG
	bg.BackgroundTransparency = 0.15
	bg.BorderSizePixel = 0
	bg.Parent = bb
	Theme.corner(bg, 6)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.new(1, -12, 1, 0)
	t.Position = UDim2.fromOffset(6, 0)
	t.FontFace = FACE.NUM
	t.TextSize = 16
	t.TextColor3 = C.INK
	t.Text = ""
	t.Parent = bg
	return p, t
end

local function strip(folder: Instance, name: string, cf: CFrame, size: Vector3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Material = Enum.Material.Neon
	p.Transparency = 0.25
	p.Size = size
	p.CFrame = cf
	p.CastShadow = false
	p.Parent = folder
	return p
end

local PASS = Color3.fromRGB(46, 200, 110)
local STOP = Color3.fromRGB(220, 60, 60)

local function overlayOn()
	local folder = Instance.new("Folder")
	folder.Name = "BS_DevGolfOverlay"
	folder.Parent = Workspace
	overlay = { folder = folder, conn = nil }
	local h2, h4 = GolfCourse.HOLES[2], GolfCourse.HOLES[4]
	local wm, lift = h2.windmill, h4.lift
	local FY = GolfCourse.K(nil, "FELT_Y") + 0.03
	-- the windmill: the label over the hub, the strip across the tunnel mouth (just south of the blade plane)
	local _, wLabel = marker(folder, "Windmill", GolfCourse.at(2, wm.hub[1], wm.plane, nil, wm.hub[2] + 3.4))
	local tw = wm.tunnel[2] - wm.tunnel[1]
	local wStrip = strip(folder, "WindmillGap",
		CFrame.new(GolfCourse.at(2, (wm.tunnel[1] + wm.tunnel[2]) / 2, wm.plane - 0.35, nil, FY)) * GolfCourse.rotCF(2), Vector3.new(tw, 0.04, 0.3)) -- GOLF v2: turned with its hole
	-- the lift: the label over the door plane, the strip along the gap, just west of it
	local _, lLabel = marker(folder, "Lift", GolfCourse.at(4, lift.plane, lift.meet, nil, 4.4))
	local gl = lift.gapV[2] - lift.gapV[1]
	local lStrip = strip(folder, "LiftGap",
		CFrame.new(GolfCourse.at(4, lift.plane - 0.45, lift.meet, nil, FY)) * GolfCourse.rotCF(4), Vector3.new(0.3, 0.04, gl))
	-- the chair: the label rides with it
	local cPart, cLabel = marker(folder, "Chair", GolfCourse.at(5, GolfCourse.HOLES[5].chair.u, 2.25, nil, 3.4))
	local acc = 0
	local conn = RunService.RenderStepped:Connect(function(dt)
		acc += dt
		local T = serverNow()
		local v, dv = GolfCourse.chairAt(T)
		cPart.CFrame = CFrame.new(GolfCourse.at(5, GolfCourse.HOLES[5].chair.u, v, nil, 3.4))
		if acc < 0.1 then return end
		acc = 0
		local shut = GolfCourse.windmillShut(T)
		local wNext = untilChange(GolfCourse.windmillShut, T, 6)
		wLabel.Text = ("WINDMILL  %s  %s in %.1f s"):format(if shut then "SHUT" else "OPEN", if shut then "opens" else "shuts", wNext)
		wStrip.Color = if shut then STOP else PASS
		local minGap = GolfCourse.obst("LIFT", "MIN_GAP")
		local function doorsPass(t: number): boolean return GolfCourse.doorGap(t) >= minGap end
		local open = doorsPass(T)
		local lNext = untilChange(doorsPass, T, 6)
		lLabel.Text = ("DOORS  %s %.2f  %s in %.1f s"):format(if open then "OPEN" else "SHUT", GolfCourse.doorGap(T),
			if open then "shut" else "open", lNext)
		lStrip.Color = if open then PASS else STOP
		cLabel.Text = ("HR CHAIR  v %.2f  heading %s"):format(v, if dv >= 0 then "north" else "south")
	end)
	overlay.conn = conn
end

local function overlayOff()
	if not overlay then return end
	if overlay.conn then overlay.conn:Disconnect() end
	overlay.folder:Destroy()
	overlay = nil
end

-- ─────────────────────────────────────────────────────────────────────
-- THE QA CORNER (live servers: this screen only)
-- ─────────────────────────────────────────────────────────────────────
local function buildLiveCorner()
	local QA = ((Config :: any).TESTER or {}).QA or {}
	-- (2026-10-21): Studio only, and Studio's corner is the server's
	if not RunService:IsStudio() or QA.LIVE_CLIENT ~= true then return end
	if QA.ENABLED == false then return end
	-- wait for the map, and for the corner's floor to stream in
	local map = Workspace:WaitForChild("BrokeStreet_Map", 60)
	if not map then return end
	if Workspace.StreamingEnabled then
		pcall(function() player:RequestStreamAroundAsync(TesterCorner.centre(), 10) end)
	end
	task.wait(3)
	local ex: { Instance } = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then table.insert(ex, p.Character) end
	end
	local old = Workspace:FindFirstChild(TesterCorner.MODEL)
	if old then table.insert(ex, old) end
	local clear, why = TesterCorner.clear(ex)
	if not clear then
		log("info", "QUALITY ASSURANCE not drawn here: " .. tostring(why))
		return
	end
	local model = TesterCorner.build(Workspace)
	-- the green: the shop card's model if published, else the Parts look-alike
	local art = ReplicatedStorage:FindFirstChild("BS_ItemArt")
	local src = art and art:FindFirstChild("PUTTING_GREEN")
	local g: Model
	if src and src:IsA("Model") then
		g = src:Clone()
		for _, d in ipairs(g:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch = true, false, false, false
			end
		end
	else
		g = TesterCorner.lookAlikeGreen()
	end
	g.Name = "QA_Green"
	g:PivotTo(TesterCorner.greenAt())
	g.Parent = model
	-- the prompt: THE GREEN, NOW (the server lends the real one at a real desk)
	local host = Instance.new("Part")
	host.Name = "QA_Prompt"
	host.Anchored, host.CanCollide, host.CanQuery, host.CanTouch = true, false, false, false
	host.Transparency = 1
	host.Size = Vector3.new(0.4, 0.4, 0.4)
	host.CFrame = TesterCorner.greenAt() + Vector3.new(0, 0.6, 0)
	host.Parent = model
	local pr = Instance.new("ProximityPrompt")
	pr.Name = "QA_TryGreen"
	pr.ActionText = "TRY THE GREEN"
	pr.ObjectText = "QUALITY ASSURANCE"
	pr.KeyboardKeyCode = Enum.KeyCode.E
	pr.MaxActivationDistance = 7
	pr.RequiresLineOfSight = false
	pr.Parent = host
	pr.Triggered:Connect(function()
		if not (opts and opts.run) then return end
		local res = opts.run("tester.greenNow")
		if typeof(res) == "table" then
			log(if res.ok then "ok" else "refused", "THE GREEN, NOW: " .. tostring(res.message))
		end
	end)
	log("info", "QUALITY ASSURANCE is on your screen only (by the vending machine).")
end

-- ─────────────────────────────────────────────────────────────────────
-- the panel's calls
-- ─────────────────────────────────────────────────────────────────────
function Tester.start(o: any)
	opts = o
	if o.root and o.chip then
		local ok, err = pcall(buildChip, o.root, o.chip)
		if not ok then log("refused", "LOAN chip: " .. tostring(err)) end
	end
	local hello = o.hello or {}
	if hello.studio ~= true then
		task.spawn(function()
			local ok, err = pcall(buildLiveCorner)
			if not ok then log("refused", "QUALITY ASSURANCE: " .. tostring(err)) end
		end)
	end
end

function Tester.onEvent(p: any)
	if typeof(p) ~= "table" then return end
	if p.op == "ballCam" then
		local n = tonumber(player:GetAttribute("BS_DevBallCamFlip")) or 0
		player:SetAttribute("BS_DevBallCamFlip", n + 1)
		task.defer(function()
			local on = player:GetAttribute("BS_GolfBallCam")
			log("info", if on == nil then "Ball cam flipped (GolfShot did not answer: is it running?)."
				else ("Ball cam is %s."):format(if on then "ON" else "OFF"))
		end)
	elseif p.op == "overlay" then
		if overlay then
			overlayOff()
			log("info", "Obstacle overlay OFF.")
		else
			local ok, err = pcall(overlayOn)
			if not ok then
				overlayOff()
				log("refused", "Overlay failed: " .. tostring(err))
			else
				log("info", "Obstacle overlay ON: the windmill, the lift doors and the HR chair.")
			end
		end
	end
end

function Tester.state(): any
	return { chip = chip ~= nil and chip.Visible, overlay = overlay ~= nil,
		corner = Workspace:FindFirstChild(TesterCorner.MODEL) ~= nil }
end

return Tester
