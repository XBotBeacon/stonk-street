--!strict
--[[
	Showroom (client, 2026-10-21) — THE SHOWROOM's card and camera.
	Services/Showroom is the authority; docs/GAMEPLAY_FIXES_2026-10-21.md §7.

	LOOK CLOSER (G) on a display (the watch box, the humidor, the ice bucket)
	opens this:
	  * INSPECT: the camera eases to a close-up of the display (Scriptable,
	    put back exactly on close), and a card at the bottom: THE SHOWROOM ·
	    the display, the item's name, its price in Cash (or OWNED), what kind
	    of thing it is, < > to step through the case.
	  * TRY ON / HOLD ONE / ON YOUR DESK: a free preview (the server lends,
	    nothing is bought or saved). A TRYING ON chip at the top says what
	    and how long, until it is taken back.
	  * BUY: press twice (BUY, then CONFIRM $x). Cash only; the server's
	    Save:buyCosmetic, the same path as the MENU shop.
	  * CLOSE (Esc / B / the button), or walk away.
	Everything in Scale (the UI rule); no gold except the price's Cash mark.
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PlaceRole = require(Shared:WaitForChild("PlaceRole"))
PlaceRole.waitForFloor() -- PRELIVE (2026-10-22): also wakes for a live MENU's local run
local Format = require(Shared:WaitForChild("Format")) :: any
local CameraBeat = require(Shared:WaitForChild("CameraBeat")) :: any -- (2026-10-22): the one way a beat borrows the camera

local UI = script.Parent:WaitForChild("UI")
local Theme = require(UI:WaitForChild("Theme")) :: any
local Screen = require(UI:WaitForChild("Screen")) :: any
local PromptGate = require(UI:WaitForChild("PromptGate")) :: any -- PRELIVE (2026-10-22)

local player = Players.LocalPlayer
local V8 = Theme.V8
local WHITE = Color3.new(1, 1, 1)
local SOFT, MUTE = V8.SOFT, V8.MUTE
local GOOD = Color3.fromRGB(94, 242, 154)
local WARN = Color3.fromRGB(255, 170, 110)
local HEAVY: Font = Theme.FACE.TONE_X
local BOLD: Font = Theme.FACE.TONE_B
local BODY: Font = Theme.FACE.TONE_M
local CLOSE_ACTION = "BS_ShowroomClose"

local remote: RemoteEvent? = nil

local KIND_LINE: { [string]: string } = {
	wrist = "ON YOUR WRIST", accessory = "YOU WEAR IT", neck = "ROUND YOUR NECK", outfit = "A SUIT",
	flair = "ON YOUR DESK'S NAMEPLATE", waist = "AT YOUR WAIST", desk = "ON YOUR DESK", shelf = "ON YOUR SHELF",
	floor = "BESIDE YOUR DESK", tool = "IN YOUR HAND",
}
local TRY_WORD: { [string]: string } = { wear = "TRY ON", desk = "TRY ON (DESK)", hold = "HOLD ONE" }

-- ── the gui ──
local gui = Theme.screenGui("BS_Showroom", 34)
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")
local root = Instance.new("Frame")
root.Name = "Root"
root.BackgroundTransparency = 1
root.Size = UDim2.fromScale(1, 1)
root.Parent = gui
Screen.fitRoot(gui, root)

local function label(parent: Instance, name: string, colour: Color3, face: Font, maxPx: number, align: Enum.TextXAlignment?): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.FontFace = face
	t.TextColor3 = colour
	t.TextScaled = true
	t.TextWrapped = true
	t.TextXAlignment = align or Enum.TextXAlignment.Left
	t.ZIndex = 4
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = maxPx
	c.MinTextSize = 11
	c.Parent = t
	t.Parent = parent
	return t
end

local function button(parent: Instance, name: string, fill: string, text: string): (TextButton, TextLabel, Frame)
	local b = Instance.new("TextButton")
	b.Name = name
	b.Text = ""
	b.AutoButtonColor = false
	b.BackgroundTransparency = 1
	b.ZIndex = 3
	b.Parent = parent
	local face = Theme.slab(b, fill, 10)
	Theme.slabPress(b, face)
	local t = label(face, "Text", WHITE, HEAVY, 17, Enum.TextXAlignment.Center)
	t.Size = UDim2.fromScale(1, 1)
	t.Text = text
	return b, t, face
end

local card = Instance.new("Frame")
card.Name = "Card"
card.BackgroundTransparency = 1
card.AnchorPoint = Vector2.new(0.5, 1)
card.Position = UDim2.fromScale(0.5, 0.96)
card.Size = UDim2.fromScale(0.46, 0.3)
card.Active = true
card.Parent = root
local cardAr = Instance.new("UIAspectRatioConstraint")
cardAr.AspectRatio = 2.6
cardAr.Parent = card
local face = Theme.slab(card, "panel", 14, 2)

local kicker = label(face, "Kicker", MUTE, HEAVY, 13)
kicker.Position = UDim2.fromScale(0.04, 0.06)
kicker.Size = UDim2.fromScale(0.92, 0.1)
local title = label(face, "Title", WHITE, HEAVY, 30)
title.Position = UDim2.fromScale(0.04, 0.17)
title.Size = UDim2.fromScale(0.62, 0.2)
local price = label(face, "Price", WHITE, BOLD, 24, Enum.TextXAlignment.Right)
price.Position = UDim2.fromScale(0.66, 0.17)
price.Size = UDim2.fromScale(0.3, 0.2)
local kindLine = label(face, "Kind", SOFT, BODY, 15)
kindLine.Position = UDim2.fromScale(0.04, 0.39)
kindLine.Size = UDim2.fromScale(0.92, 0.11)
local status = label(face, "Status", WHITE, BOLD, 15)
status.Position = UDim2.fromScale(0.04, 0.52)
status.Size = UDim2.fromScale(0.92, 0.11)

local prev, _, _ = button(face, "Prev", "navy", "<")
prev.Position = UDim2.fromScale(0.04, 0.69)
prev.Size = UDim2.fromScale(0.08, 0.24)
local nextB, _, _ = button(face, "Next", "navy", ">")
nextB.Position = UDim2.fromScale(0.13, 0.69)
nextB.Size = UDim2.fromScale(0.08, 0.24)
local tryB, tryT, _ = button(face, "Try", "navy", "TRY ON")
tryB.Position = UDim2.fromScale(0.23, 0.69)
tryB.Size = UDim2.fromScale(0.25, 0.24)
local buyB, buyT, buyFace = button(face, "Buy", "green", "BUY")
buyB.Position = UDim2.fromScale(0.5, 0.69)
buyB.Size = UDim2.fromScale(0.26, 0.24)
local closeB, _, _ = button(face, "Close", "navy", "CLOSE")
closeB.Position = UDim2.fromScale(0.78, 0.69)
closeB.Size = UDim2.fromScale(0.18, 0.24)

-- the TRYING ON chip: top centre, clearly marked, with the time left
local chip = Instance.new("Frame")
chip.Name = "TryChip"
chip.BackgroundTransparency = 1
chip.AnchorPoint = Vector2.new(0.5, 0)
chip.Position = UDim2.fromScale(0.5, 0.12)
chip.Size = UDim2.fromScale(0.3, 0.05)
chip.Visible = false
chip.Parent = root
local chipAr = Instance.new("UIAspectRatioConstraint")
chipAr.AspectRatio = 7
chipAr.Parent = chip
local chipFace = Theme.slab(chip, "panel", 10, 0)
local chipText = label(chipFace, "Text", WHITE, HEAVY, 15, Enum.TextXAlignment.Center)
chipText.Position = UDim2.fromScale(0.04, 0.1)
chipText.Size = UDim2.fromScale(0.92, 0.8)
local chipGui = Theme.screenGui("BS_ShowroomChip", 33)
chipGui.Parent = player:WaitForChild("PlayerGui")
chip.Parent = chipGui

-- ── state ──
type Item = { id: string, name: string, cost: number, kind: string, owned: boolean, try: string?, robux: boolean }
local open: { display: number, title: string, items: { Item }, i: number, at: BasePart?, room: string }? = nil
local confirmUntil = 0
local trying: { id: string, name: string, untilT: number }? = nil
local savedCam: { type: Enum.CameraType, cf: CFrame, fov: number }? = nil

local function send(msg: any)
	local r = remote
	if r then r:FireServer(msg) end
end

local function say(text: string, tone: string?)
	status.Text = text
	status.TextColor3 = if tone == "good" then GOOD elseif tone == "warn" then WARN else WHITE
end

local function paint()
	local o = open
	if not o then return end
	local it = o.items[o.i]
	kicker.Text = Theme.tracked(("%s · %s"):format(o.room, o.title))
	if not it then
		title.Text = "EMPTY CASE"
		price.Text, kindLine.Text = "", ""
		tryB.Visible, buyB.Visible = false, false
		return
	end
	title.Text = string.upper(it.name)
	price.Text = if it.owned then "OWNED" elseif it.robux then "ROBUX" else Format.money(it.cost)
	price.TextColor3 = if it.owned then GOOD else WHITE
	kindLine.Text = (KIND_LINE[it.kind] or string.upper(it.kind)) .. (if #o.items > 1 then ("  ·  %d OF %d"):format(o.i, #o.items) else "")
	prev.Visible, nextB.Visible = #o.items > 1, #o.items > 1
	tryB.Visible = it.try ~= nil
	tryT.Text = if trying and trying.id == it.id then "TAKE OFF" else (TRY_WORD[it.try or ""] or "TRY ON")
	buyB.Visible = not it.owned and not it.robux
	local confirming = os.clock() < confirmUntil
	buyT.Text = if confirming then ("CONFIRM %s"):format(Format.money(it.cost)) else "BUY"
	Theme.paintSlab(buyFace, if confirming then "robux" else "green")
end

-- ── the close-up ──
-- (2026-10-22), verify pass: the eye, 3.6 from the case, sat inside a player
-- standing 4 away (her costume filled the shot), so her own body is hidden
-- (LocalTransparencyModifier) while the card is up; and the close-up now
-- borrows the camera through CameraBeat (the codebase's rule for every beat)
-- instead of setting Scriptable on its own.
local hidden: { [Instance]: number } = {}
local function hideBody(on: boolean)
	if on then
		local char = player.Character
		if not char then return end
		for _, d in ipairs(char:GetDescendants()) do
			if (d:IsA("BasePart") or d:IsA("Decal")) and hidden[d] == nil then
				hidden[d] = d.LocalTransparencyModifier
				d.LocalTransparencyModifier = 1
			end
		end
	else
		for d, was in pairs(hidden) do
			if d.Parent then (d :: any).LocalTransparencyModifier = was end
		end
		table.clear(hidden)
	end
end

local function camTo(at: BasePart?)
	if not at then return end
	if not savedCam then
		local c = CameraBeat.take("showroom", 600, function()
			savedCam = nil
			hideBody(false)
			local c1 = Workspace.CurrentCamera
			if c1 then c1:SetAttribute("BSNoBounds", nil) end
		end)
		if not c then return end -- the menu / a film has the camera: no close-up
		savedCam = { type = c.CameraType, cf = c.CFrame, fov = c.FieldOfView }
	end
	local cam = Workspace.CurrentCamera
	if not cam then return end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local target = at.Position
	local from = if hrp then hrp.Position else cam.CFrame.Position
	local away = Vector3.new(from.X - target.X, 0, from.Z - target.Z)
	away = if away.Magnitude > 0.1 then away.Unit else Vector3.new(0, 0, 1)
	local eye = target + away * 3.6 + Vector3.new(0, 1.8, 0)
	-- (2026-10-22): the close-up opts out of CameraBounds (below), so it keeps
	-- itself off the walls: stop the eye short of anything between it and the case
	do
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		local skip: { Instance } = { at:FindFirstAncestorWhichIsA("Model") or at }
		if char then table.insert(skip, char) end
		rp.FilterDescendantsInstances = skip
		local d = eye - target
		local hit = Workspace:Raycast(target, d, rp)
		if hit then eye = target + d.Unit * math.max(1.2, hit.Distance - 0.4) end
	end
	hideBody(true)
	-- (2026-10-22): CameraBounds pulled this lens in along a stale Focus every
	-- frame (measured: the shot ended under the floor, looking at the sky); the
	-- close-up opts out (the raycast above keeps it off the walls) and focuses the case
	cam:SetAttribute("BSNoBounds", true)
	cam.Focus = CFrame.new(target)
	TweenService:Create(cam, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ CFrame = CFrame.lookAt(eye, target), FieldOfView = 50 }):Play()
end

local function camBack()
	local s = savedCam
	savedCam = nil
	hideBody(false)
	local c0 = Workspace.CurrentCamera
	if c0 then c0:SetAttribute("BSNoBounds", nil) end
	if not s then return end
	CameraBeat.release("showroom") -- type, subject, FOV and her own angle come back
end

-- (2026-10-22): no prompt rings over the close-up (and no F / E firing a station
-- under the card); back a beat after it closes, as the vending panel does
-- PRELIVE (2026-10-22): through PromptGate (one ref-counted switch shared with
-- the menu, the vending panel and the paycheck), so an out-of-order close can
-- never leave every prompt off
local function promptsOff(on: boolean)
	if on then
		PromptGate.hold("showroom")
	else
		PromptGate.release("showroom", 0.3)
	end
end

local function setOpen(on: boolean)
	gui.Enabled = on
	promptsOff(on)
	if on then
		ContextActionService:BindActionAtPriority(CLOSE_ACTION, function(_, st)
			if st ~= Enum.UserInputState.Begin then return Enum.ContextActionResult.Pass end
			open = nil
			setOpen(false)
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.Escape, Enum.KeyCode.ButtonB)
	else
		ContextActionService:UnbindAction(CLOSE_ACTION)
		open = nil
		camBack()
		send({ act = "close" })
	end
end

prev.Activated:Connect(function()
	local o = open
	if not o then return end
	o.i = (o.i - 2) % #o.items + 1
	confirmUntil = 0
	say("")
	paint()
end)
nextB.Activated:Connect(function()
	local o = open
	if not o then return end
	o.i = o.i % #o.items + 1
	confirmUntil = 0
	say("")
	paint()
end)
tryB.Activated:Connect(function()
	local o = open
	local it = o and o.items[o.i]
	if not o or not it then return end
	if trying and trying.id == it.id then
		send({ act = "untry" })
	else
		send({ act = "try", display = o.display, id = it.id })
	end
end)
buyB.Activated:Connect(function()
	local o = open
	local it = o and o.items[o.i]
	if not o or not it then return end
	if os.clock() < confirmUntil then
		confirmUntil = 0
		say("Buying...")
		send({ act = "buy", display = o.display, id = it.id })
	else
		confirmUntil = os.clock() + 4
		say(("Cash, not the Bank. Press again to pay %s."):format(Format.money(it.cost)))
	end
	paint()
end)
closeB.Activated:Connect(function() setOpen(false) end)

-- walking off closes it; the confirm runs out; the chip counts down
RunService.Heartbeat:Connect(function()
	local o = open
	if o then
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hrp or not o.at or not o.at.Parent or (hrp.Position - o.at.Position).Magnitude > 16 then
			setOpen(false)
		elseif confirmUntil > 0 and os.clock() >= confirmUntil then
			confirmUntil = 0
			paint()
		end
	end
	local tr = trying
	if tr then
		local left = math.max(0, math.ceil(tr.untilT - Workspace:GetServerTimeNow()))
		chipText.Text = ("TRYING ON · %s · %d:%02d · NOT YOURS YET"):format(string.upper(tr.name), left // 60, left % 60)
		chip.Visible = true
	elseif chip.Visible then
		chip.Visible = false
	end
end)

-- ── the server ──
task.spawn(function()
	local folder = ReplicatedStorage:WaitForChild("Remotes", 30)
	local ev = folder and folder:WaitForChild("ShowroomEvent", 60)
	if not ev or not ev:IsA("RemoteEvent") then return end
	remote = ev
	ev.OnClientEvent:Connect(function(msg: any)
		if typeof(msg) ~= "table" then return end
		if msg.kind == "open" then
			local items: { Item } = {}
			for _, it in ipairs(if typeof(msg.items) == "table" then msg.items else {}) do
				table.insert(items, it)
			end
			open = {
				display = tonumber(msg.display) or 1, title = tostring(msg.title or ""), items = items, i = 1,
				at = if typeof(msg.at) == "Instance" and msg.at:IsA("BasePart") then msg.at else nil,
				room = tostring(msg.room or "THE SHOWROOM"),
			}
			confirmUntil = 0
			say(if typeof(msg.cash) == "number" then ("Your Cash: %s"):format(Format.money(msg.cash)) else "")
			paint()
			setOpen(true)
			camTo(open.at)
		elseif msg.kind == "say" then
			say(tostring(msg.text or ""), msg.tone)
		elseif msg.kind == "try" then
			trying = { id = tostring(msg.id), name = tostring(msg.name or msg.id), untilT = tonumber(msg.untilT) or 0 }
			paint()
		elseif msg.kind == "untry" then
			trying = nil
			paint()
		elseif msg.kind == "owned" then
			local o = open
			if o then
				for _, it in ipairs(o.items) do
					if it.id == msg.id then it.owned = true end
				end
			end
			if trying and trying.id == msg.id then trying = nil end
			paint()
		end
	end)
end)
