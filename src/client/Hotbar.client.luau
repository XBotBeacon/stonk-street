--!strict
--[[
	Hotbar (client) — OCT6 F4 (2026-10-06). The owner's playtest: the Roblox
	backpack "does not work the best". This replaces it.

	THREE SLOTS, bottom centre, navy + gold, sized in Scale. Each slot shows
	the tool's name (BSLabel), a little picture of it (a ViewportFrame of the
	tool's own parts) and, when there is more than one, the stack count. The
	held one is the gold-filled one.

	  keyboard   1 / 2 / 3 hold / put down that slot · B the bag ·
	             BACKSPACE puts the held stack in the bag
	  touch      tap a slot · tap BAG
	  gamepad    D-pad down: next slot (then empty hands) · D-pad left: the
	             bag (B closes it) — S4's InputHints ACTIONS HOTBAR_*
	             (LB/RB are THUMP and the stunt, so the bumpers are not ours)

	What is in which slot is the SERVER's (Services/Inventory sets BSSlot,
	BSStackCount, BSLabel on the top Tool of each stack). Equipping is local
	(Humanoid:EquipTool replicates for your own tools, as Roblox's own
	backpack did). The bag and HOTBAR FULL come over Remotes.HotbarEvent.

	The CoreGui Backpack is switched off here and kept off (the menu and the
	tutorial restore CoreGui states; this re-asserts every 2 s).
	Hidden while the menu, the tutorial or a dev preview is up.

	HOOP v3 (2026-10-15): a thing can be AWAY (the basketball in the air:
	the server took the Tool and keeps its slot, Inventory.hold). The
	player's BSHotbarAway attribute names that slot. The slot shows its
	last picture faded, as an empty key; nothing that arrives without a
	slot of its own is drawn into it; the fresh Tool that comes back
	lands in it (the server gives it that BSSlot).
]]

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local UI = script.Parent:WaitForChild("UI")
local Theme = require(UI:WaitForChild("Theme"))
local InputHints = require(UI:WaitForChild("InputHints"))
local Screen = require(UI:WaitForChild("Screen")) -- PHONE: compact rule + probe emulation
local HudZones = require(UI:WaitForChild("HudZones")) -- ONE HUD (2026-10-14): the desktop dock
local HudQueue = require(UI:WaitForChild("HudQueue")) -- (2026-10-22): the HUD's light-glass toast lane
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any

local C = Theme.C
local HB = Config.HOTBAR or {}
local SLOTS = math.clamp(math.floor(tonumber(HB.SLOTS) or 3), 1, 9)
local TOAST_SECONDS = tonumber(HB.TOAST_SECONDS) or 2.6

-- ─────────────────────────────────────────────────────────────────────
-- the Roblox backpack: off, and kept off
-- ─────────────────────────────────────────────────────────────────────
local function coreOff()
	pcall(function()
		if StarterGui:GetCoreGuiEnabled(Enum.CoreGuiType.Backpack) then
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
		end
	end)
end
coreOff()
task.spawn(function()
	while true do
		task.wait(2)
		coreOff()
	end
end)

-- ─────────────────────────────────────────────────────────────────────
-- layout (logical px at an 841-tall window; everything is Scale)
--
-- HOTBAR v2 (2026-10-11), the owner: "make the stuff a lot smaller, make
-- the actual boxes look way nicer"; the B for bag "not even centered";
-- THE BAG and its PUT AWAY BACKSPACE pill "awful". Now: small square V8
-- keys (the menu's navy slab), a flat icon in each (Config.HOTBAR_ICONS,
-- the 3D picture only when an item has none), the held one is the menu's
-- "active" key lifted a little, and its NAME floats above the bar instead
-- of being squeezed into the slot. The bag is the same key with a sack on
-- it and a count badge. THE BAG panel is the menu's glass with plain rows.
-- No gold anywhere.
-- ─────────────────────────────────────────────────────────────────────
local V8 = Theme.V8
local REF_H = 841
local SLOT, GAP, BAG_GAP = 52, 6, 14
local SLOT_W, SLOT_H, BAG_W = SLOT, SLOT, SLOT
local BAR_W = SLOTS * SLOT_W + (SLOTS - 1) * GAP + BAG_GAP + BAG_W
local LIFT = 4              -- the held key rises this much
local BOTTOM = 14
local MIN_TOUCH_SLOT = 48   -- real px: a thumb, with room
-- PHONE EDGES (2026-10-12): the owner, of her iPhone: the bar was "sometimes
-- small [three tiny squares + BAG] and sometimes big for no reason -- I like
-- big better". Big rode on InputHints.isTouch() alone, which is the
-- PreferredInput guess and can say keyboard on a phone until the first
-- touch; small was the desktop Scale (52/841 of 390 = 24 px keys). Now a
-- short screen (UI/Screen's compact rule, every landscape phone) is ALWAYS
-- the big bar, whatever the input guess says.
local MIN_COMPACT_SLOT = 54 -- real px on a phone, touch or not
local ICONS: { [string]: string } = (Config :: any).HOTBAR_ICONS or {}
local BLUE = (V8.BAR.A :: { Color3 })[2]   -- the menu's bar blue, for the bag's count

local gui = Theme.screenGui("BS_Hotbar", 6)
gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild("PlayerGui")
Screen.screenSpace(gui) -- PHONE EDGES (2026-10-12): the safe inset is added once, in fitBar

-- PHONE (2026-10-11): one full-screen root, so a probe's BS_EmulateViewport
-- (UI/Screen) lays the bar out as on a phone; on a real screen it is the gui
local root = Theme.group(gui, "Root")
Screen.fitRoot(gui, root)

local bar = Theme.group(root, "Bar")
bar.SizeConstraint = Enum.SizeConstraint.RelativeYY
bar.AnchorPoint = Vector2.new(0.5, 1)
bar.Position = UDim2.fromScale(0.5, 1 - BOTTOM / REF_H)

-- the one size, in Scale of the screen height; bigger on touch so a slot
-- is at least MIN_TOUCH_SLOT real pixels tall
local function screenSize(): Vector2
	-- a disabled ScreenGui reports a stale 800x600; the camera never lies
	-- (IgnoreGuiInset, so the gui IS the viewport). PHONE EDGES (2026-10-12):
	-- the camera ALWAYS, enabled or not -- a just-enabled gui's AbsoluteSize
	-- can still be the stale one for a frame, which sized the bar small.
	return Screen.viewport(gui)
end
local DOCK_EDGE = 8 -- real px in from the safe left edge, docked on a phone
local docked = false
local dockKids: (() -> ())? = nil -- set once the caption / toast / bag panel exist
local function fitBar()
	local h = screenSize().Y
	local k = 1
	local minSlot = if Screen.isCompact(gui) then MIN_COMPACT_SLOT
		elseif InputHints.isTouch() then MIN_TOUCH_SLOT else 0
	if minSlot > 0 and h > 0 then
		k = math.max(1, minSlot / (SLOT_H / REF_H * h))
	end
	local bottom = BOTTOM / REF_H
	local ok, insets = pcall(InputHints.safeInsets)
	if ok and typeof(insets) == "table" and h > 0 then
		local b = tonumber((insets :: any).bottom) or 0
		bottom += b / h
	end
	-- never wider than 96% of the screen (a narrow portrait phone)
	local w = screenSize().X
	if w > 0 and h > 0 then
		local maxK = 0.96 * w / (BAR_W / REF_H * h)
		k = math.min(k, maxK)
	end
	bar.Size = UDim2.fromScale(BAR_W / REF_H * k, SLOT_H / REF_H * k)
	-- HOTBAR LEFT (2026-10-12, her pick "A"): on a phone the bar docks in
	-- the bottom-left corner, in from the notch, so the bottom-right is the
	-- phone's and the middle stays clear. Desktop and iPad stay centred.
	-- ONE HUD (2026-10-14): desktop and iPad dock bottom-left too, like a
	-- phone, while MOBILE_HUD.DESKTOP_HOTBAR_LEFT is on (one switch back)
	local mh = (Config :: any).MOBILE_HUD or {}
	local deskLeft = HudZones.oneHud(gui) and mh.DESKTOP_HOTBAR_LEFT == true
	docked = (Screen.isCompact(gui) or deskLeft) and w > 0
	if docked then
		bar.AnchorPoint = Vector2.new(0, 1)
		bar.Position = UDim2.fromScale((Screen.safeX(gui) + DOCK_EDGE * HudZones.scale(gui)) / w, 1 - bottom)
	else
		bar.AnchorPoint = Vector2.new(0.5, 1)
		bar.Position = UDim2.fromScale(0.5, 1 - bottom)
	end
	if dockKids then dockKids() end
end
fitBar()
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitBar)
InputHints.onChanged(function() fitBar() end)
Screen.onChanged(gui, function()
	Screen.screenSpace(gui)
	Screen.fitRoot(gui, root)
	fitBar()
end)

local function sx(px: number): number return px / BAR_W end   -- of the bar's width
local function sy(px: number): number return px / SLOT_H end  -- of the bar's height

local function scaledText(parent: Instance, role: string, colour: Color3, maxPx: number, minPx: number?): TextLabel
	local t = Theme.fixed(parent, role, maxPx, colour, "")
	t.TextWrapped = true
	t.TextScaled = true
	Theme.maxSize(t, maxPx, minPx or 11)
	return t
end

-- A label that never shrinks to fit: a set size (logical px, scaled with
-- the bar) that cuts off with "…" when the words are longer than the box.
-- For names and sentences; TextScaled would quietly drop them under 13 px.
local fitted: { [TextLabel]: number } = setmetatable({}, { __mode = "k" }) :: any
local function fitK(): number
	local h = bar.AbsoluteSize.Y
	return if h > 1 then h / SLOT_H else 1
end
local function fitText(parent: Instance, role: string, colour: Color3, px: number): TextLabel
	local t = Theme.fixed(parent, role, px, colour, "")
	t.TextScaled = false
	t.TextWrapped = false
	t.TextTruncate = Enum.TextTruncate.AtEnd
	t.TextSize = math.max(1, math.floor(px * fitK() + 0.5))
	fitted[t] = px
	return t
end
bar:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
	local k = fitK()
	for t, px in pairs(fitted) do t.TextSize = math.max(1, math.floor(px * k + 0.5)) end
end)

-- "BACKSPACE" -> "Backspace" (a key name in a sentence or a chip)
local function keyWord(g: string): string
	return (string.gsub(string.lower(g), "^%l", string.upper))
end

-- the flat icon for a tool name / bag key, or nil (then the 3D picture)
local function iconId(key: string?): string?
	if not key then return nil end
	local id = ICONS[key]
	if typeof(id) == "string" and id ~= "" then return id end
	return nil
end

-- ─────────────────────────────────────────────────────────────────────
-- the slots
-- ─────────────────────────────────────────────────────────────────────
type Slot = {
	button: TextButton, face: Frame, shadow: Frame?, key: TextLabel,
	count: TextLabel, view: ViewportFrame, image: ImageLabel,
	tool: Tool?, iconOf: Tool?, x: number,
}
local slots: { Slot } = {}

local onSlotPressed: (number) -> ()

local function slotX(i: number): number return (i - 1) * (SLOT_W + GAP) end

for i = 1, SLOTS do
	local b = Instance.new("TextButton")
	b.Name = "Slot" .. i
	b.Text = ""
	b.AutoButtonColor = false
	b.BackgroundTransparency = 1
	b.BorderSizePixel = 0
	b.Size = UDim2.fromScale(sx(SLOT_W), 1)
	b.Position = UDim2.fromScale(sx(slotX(i)), 0)
	b.ZIndex = 1
	b.Parent = bar

	local face = Theme.slab(b, "navy", 10, 2)
	Theme.slabPress(b, face)

	-- the 3D picture: only for an item with no flat icon (or until it loads)
	local view = Instance.new("ViewportFrame")
	view.Name = "Icon3D"
	view.BackgroundTransparency = 1
	view.BorderSizePixel = 0
	view.Ambient = Color3.fromRGB(170, 170, 180)
	view.LightColor = Color3.fromRGB(255, 244, 220)
	view.LightDirection = Vector3.new(-1, -1.4, -0.6)
	view.AnchorPoint = Vector2.new(0.5, 0.5)
	view.Size = UDim2.fromScale(0.78, 0.78)
	view.Position = UDim2.fromScale(0.5, 0.48)
	view.ZIndex = 2
	view.Visible = false
	view.Parent = face

	local image = Instance.new("ImageLabel")
	image.Name = "Icon"
	image.BackgroundTransparency = 1
	image.BorderSizePixel = 0
	image.ScaleType = Enum.ScaleType.Fit
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.Size = UDim2.fromScale(0.8, 0.8)
	image.Position = UDim2.fromScale(0.53, 0.53)
	image.ZIndex = 3
	image.Visible = false
	image.Parent = face

	-- the keyboard number, small, top-left
	-- ONE HUD (2026-10-14): 14, not 13: the 14 px desktop floor at 1393x841
	local key = scaledText(face, "TONE_X", V8.SOFT, 14, 9)
	key.Name = "Key"
	key.Text = tostring(i)
	key.Size = UDim2.fromScale(14 / SLOT_W, 15 / SLOT_H)
	key.Position = UDim2.fromScale(5 / SLOT_W, 3 / SLOT_H)
	key.ZIndex = 4

	-- the stack count, bottom-right, over the icon
	local count = scaledText(face, "TONE_X", C.INK, 13, 9)
	count.Name = "Count"
	count.TextXAlignment = Enum.TextXAlignment.Right
	count.Size = UDim2.fromScale(30 / SLOT_W, 15 / SLOT_H)
	count.Position = UDim2.fromScale((SLOT_W - 34) / SLOT_W, (SLOT_H - 19) / SLOT_H)
	count.ZIndex = 4
	Theme.inkStroke(count, 1.5)

	b.Activated:Connect(function() onSlotPressed(i) end)

	slots[i] = {
		button = b, face = face, shadow = b:FindFirstChild("SlabShadow") :: Frame?, key = key,
		count = count, view = view, image = image, tool = nil, iconOf = nil, x = slotX(i),
	}
end

-- the BAG key, right of the slots, a little apart
local BAG_X = SLOTS * SLOT_W + (SLOTS - 1) * GAP + BAG_GAP
local bagButton = Instance.new("TextButton")
bagButton.Name = "Bag"
bagButton.Text = ""
bagButton.AutoButtonColor = false
bagButton.BackgroundTransparency = 1
bagButton.Size = UDim2.fromScale(sx(BAG_W), 1)
bagButton.Position = UDim2.fromScale(sx(BAG_X), 0)
bagButton.ZIndex = 1
bagButton.Parent = bar
local bagFace = Theme.slab(bagButton, "navy", 10, 2)
Theme.slabPress(bagButton, bagFace)
local bagGlyph = Instance.new("ImageLabel")
bagGlyph.Name = "Glyph"
bagGlyph.BackgroundTransparency = 1
bagGlyph.ScaleType = Enum.ScaleType.Fit
bagGlyph.AnchorPoint = Vector2.new(0.5, 0.5)
bagGlyph.Size = UDim2.fromScale(0.56, 0.56)
bagGlyph.Position = UDim2.fromScale(0.5, 0.5)
bagGlyph.ImageColor3 = V8.ICON
bagGlyph.ZIndex = 3
bagGlyph.Image = iconId("BAG") or ""
bagGlyph.Visible = bagGlyph.Image ~= ""
bagGlyph.Parent = bagFace
-- no sack art: the word, dead centre of the key
local bagWord = scaledText(bagFace, "TONE_X", C.INK, 14, 10)
bagWord.Name = "Word"
bagWord.Text = "BAG"
bagWord.TextXAlignment = Enum.TextXAlignment.Center
bagWord.TextYAlignment = Enum.TextYAlignment.Center
bagWord.AnchorPoint = Vector2.new(0.5, 0.5)
bagWord.Size = UDim2.fromScale(0.8, 17 / SLOT_H)
bagWord.Position = UDim2.fromScale(0.5, 0.5)
bagWord.ZIndex = 3
bagWord.Visible = not bagGlyph.Visible
local bagKey = scaledText(bagFace, "TONE_X", V8.SOFT, 13, 9)
bagKey.Name = "Key"
bagKey.Size = UDim2.fromScale(14 / BAG_W, 15 / SLOT_H)
bagKey.Position = UDim2.fromScale(5 / BAG_W, 3 / SLOT_H)
bagKey.ZIndex = 4
-- how many things are in it: a small blue badge on the top-right corner
local bagBadge = Instance.new("Frame")
bagBadge.Name = "Badge"
bagBadge.BackgroundColor3 = BLUE
bagBadge.BorderSizePixel = 0
bagBadge.AnchorPoint = Vector2.new(0.5, 0.5)
bagBadge.Size = UDim2.fromScale(20 / BAG_W, 18 / SLOT_H)
bagBadge.Position = UDim2.fromScale((BAG_W - 4) / BAG_W, 4 / SLOT_H)
bagBadge.ZIndex = 6
bagBadge.Visible = false
bagBadge.Parent = bagButton
do
	local cr = Instance.new("UICorner")
	cr.CornerRadius = UDim.new(0.5, 0)
	cr.Parent = bagBadge
	local s = Instance.new("UIStroke")
	s.Color = V8.OUTLINE
	s.Thickness = 1.5
	s.Parent = bagBadge
end
local bagCount = scaledText(bagBadge, "TONE_X", C.INK, 13, 9)
bagCount.Name = "Count"
bagCount.TextXAlignment = Enum.TextXAlignment.Center
bagCount.Size = UDim2.fromScale(1, 1)
bagCount.ZIndex = 7

-- the held thing's name, floating over the bar (not crammed into a slot)
local caption = fitText(bar, "TONE_X", C.INK, 15)
caption.Name = "Held"
caption.TextXAlignment = Enum.TextXAlignment.Center
caption.AnchorPoint = Vector2.new(0.5, 1)
caption.Size = UDim2.fromScale(sx(320), sy(19))
caption.Position = UDim2.fromScale(0.5, -sy(LIFT + 6))
caption.ZIndex = 5
caption.Visible = false
Theme.textDrop(caption, 2, V8.OUTLINE, 0.35)

-- ─────────────────────────────────────────────────────────────────────
-- the toast ("HOTBAR FULL" / "Three things. You have two hands.")
-- ─────────────────────────────────────────────────────────────────────
local TOAST_W, TOAST_H = 320, 52
local toast = Instance.new("Frame")
toast.Name = "Toast"
toast.BorderSizePixel = 0
toast.AnchorPoint = Vector2.new(0.5, 1)
toast.Size = UDim2.fromScale(sx(TOAST_W), sy(TOAST_H))
toast.Position = UDim2.fromScale(0.5, -sy(LIFT + 8))
toast.ZIndex = 20
toast.Visible = false
toast.Parent = bar
Theme.slab(toast, "panel", 12, 0)
local toastHead = fitText(toast, "TONE_X", C.INK, 16)
toastHead.Name = "Head"
toastHead.TextXAlignment = Enum.TextXAlignment.Center
toastHead.Size = UDim2.fromScale(1 - 28 / TOAST_W, 20 / TOAST_H)
toastHead.Position = UDim2.fromScale(14 / TOAST_W, 7 / TOAST_H)
toastHead.ZIndex = 21
local toastSub = fitText(toast, "TONE_M", V8.SOFT, 14)
toastSub.Name = "Sub"
toastSub.TextXAlignment = Enum.TextXAlignment.Center
toastSub.Size = UDim2.fromScale(1 - 28 / TOAST_W, 17 / TOAST_H)
toastSub.Position = UDim2.fromScale(14 / TOAST_W, 28 / TOAST_H)
toastSub.ZIndex = 21

local render: () -> ()
local toastToken = 0
local function showToast(head: string, sub: string)
	toastToken += 1
	local mine = toastToken
	-- (2026-10-22): on ONE HUD the line goes to the Alerts toast lane (the new
	-- light-glass look); the old pill over the bar is only the fallback
	if HudQueue.toast(string.upper(head) .. (if sub ~= "" then ("  ·  " .. sub) else ""), TOAST_SECONDS) then
		if toast.Visible then
			toast.Visible = false
			render()
		end
		return
	end
	toastHead.Text = string.upper(head)
	toastSub.Text = sub
	toast.Visible = true
	local home = UDim2.fromScale(if docked then 0 else 0.5, -sy(LIFT + 8))
	toast.Position = home + UDim2.fromScale(0, sy(6))
	TweenService:Create(toast, Theme.TWEEN.FAST, { Position = home }):Play()
	render()
	task.delay(TOAST_SECONDS, function()
		if toastToken == mine then
			toast.Visible = false
			render()
		end
	end)
end

-- ─────────────────────────────────────────────────────────────────────
-- (2026-10-21) IN THE BAG: a small dark-glass chip over the BAG key, the
-- thing's name under it, and the badge pops. A full hotbar never refuses
-- now (Services/Inventory): what does not fit goes in the bag and says so
-- here, quietly, instead of the big HOTBAR FULL card.
-- ─────────────────────────────────────────────────────────────────────
local CHIP_W, CHIP_H = 132, 38
local bagChip = Instance.new("Frame")
bagChip.Name = "BagChip"
bagChip.BorderSizePixel = 0
bagChip.BackgroundTransparency = 1
bagChip.AnchorPoint = Vector2.new(0.5, 1)
bagChip.Size = UDim2.fromScale(sx(CHIP_W), sy(CHIP_H))
bagChip.ZIndex = 20
bagChip.Visible = false
bagChip.Parent = bar
Theme.slab(bagChip, "panel", 10, 0)
local chipHead = fitText(bagChip, "TONE_X", C.INK, 13)
chipHead.Name = "Head"
chipHead.TextXAlignment = Enum.TextXAlignment.Center
chipHead.Size = UDim2.fromScale(1 - 16 / CHIP_W, 15 / CHIP_H)
chipHead.Position = UDim2.fromScale(8 / CHIP_W, 4 / CHIP_H)
chipHead.ZIndex = 21
local chipSub = fitText(bagChip, "TONE_M", V8.SOFT, 13)
chipSub.Name = "Sub"
chipSub.TextXAlignment = Enum.TextXAlignment.Center
chipSub.Size = UDim2.fromScale(1 - 16 / CHIP_W, 15 / CHIP_H)
chipSub.Position = UDim2.fromScale(8 / CHIP_W, 20 / CHIP_H)
chipSub.ZIndex = 21

local chipToken = 0
local function showBagChip(head: string, sub: string)
	chipToken += 1
	local mine = chipToken
	chipHead.Text = string.upper(head ~= "" and head or "IN THE BAG")
	chipSub.Text = string.upper(sub)
	chipSub.Visible = sub ~= ""
	-- over the BAG key; inside the screen when the bar is docked left
	local cx = (BAG_X + BAG_W / 2) / BAR_W
	local home = UDim2.fromScale(cx, -sy(LIFT + 6))
	bagChip.Position = home + UDim2.fromScale(0, sy(6))
	bagChip.Visible = true
	TweenService:Create(bagChip, Theme.TWEEN.FAST, { Position = home }):Play()
	-- the badge pops once
	local base = bagBadge.Size
	bagBadge.Size = UDim2.fromScale(base.X.Scale * 1.35, base.Y.Scale * 1.35)
	TweenService:Create(bagBadge, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = base }):Play()
	task.delay(math.min(TOAST_SECONDS, 2), function()
		if chipToken == mine then bagChip.Visible = false end
	end)
end

-- ─────────────────────────────────────────────────────────────────────
-- THE BAG (above the bar): the menu's dark glass, plain rows
-- ─────────────────────────────────────────────────────────────────────
local PANEL_W = 320
local PAD, HEAD_H, ROW_H, EMPTY_H, FOOT_H = 12, 26, 44, 46, 34
local bagItems: { any } = {}
local panel = Instance.new("Frame")
panel.Name = "BagPanel"
panel.BorderSizePixel = 0
panel.AnchorPoint = Vector2.new(0.5, 1)
panel.Position = UDim2.fromScale(0.5, -sy(LIFT + 8))
panel.ZIndex = 10
panel.Visible = false
panel.Parent = bar
Theme.slab(panel, "panel", 14, 0)

-- HOTBAR LEFT: the caption, toast and bag panel are wider than the bar and
-- centred on it; docked in the corner they would hang into the notch, so
-- there they line up with the bar's left edge instead
dockKids = function()
	local ax = if docked then 0 else 0.5
	for _, g in ipairs({ caption, toast, panel } :: { GuiObject }) do
		g.AnchorPoint = Vector2.new(ax, 1)
		g.Position = UDim2.new(ax, 0, g.Position.Y.Scale, g.Position.Y.Offset)
	end
	caption.TextXAlignment = if docked then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
end
dockKids()

local panelTitle = scaledText(panel, "TONE_X", C.INK, 18, 12)
panelTitle.Name = "Title"
panelTitle.Text = "The Bag"
panelTitle.ZIndex = 12
local panelNote = fitText(panel, "TONE_B", V8.MUTE, 13)
panelNote.Name = "Note"
panelNote.TextXAlignment = Enum.TextXAlignment.Right
panelNote.ZIndex = 12

-- PUT AWAY: a navy key across the bottom, only while you hold something
local putAway = Instance.new("TextButton")
putAway.Name = "PutAway"
putAway.Text = ""
putAway.AutoButtonColor = false
putAway.BackgroundTransparency = 1
putAway.ZIndex = 12
putAway.Parent = panel
local putFace = Theme.slab(putAway, "navy", 10, 2)
Theme.slabPress(putAway, putFace)
local putWord = fitText(putFace, "TONE_X", C.INK, 14)
putWord.Name = "Word"
putWord.ZIndex = 14
-- the key chip on its right ("Backspace"); hidden on touch / pad
local putChip = Instance.new("Frame")
putChip.Name = "KeyChip"
putChip.BackgroundColor3 = V8.OUTLINE
putChip.BackgroundTransparency = 0.45
putChip.BorderSizePixel = 0
putChip.AnchorPoint = Vector2.new(1, 0.5)
putChip.ZIndex = 14
putChip.Parent = putFace
do
	local cr = Instance.new("UICorner")
	cr.CornerRadius = UDim.new(0, 6)
	cr.Parent = putChip
end
local putKey = scaledText(putChip, "TONE_B", V8.SOFT, 13, 9)
putKey.Name = "Key"
putKey.TextXAlignment = Enum.TextXAlignment.Center
putKey.Size = UDim2.fromScale(1, 1)
putKey.ZIndex = 15

local rowsHolder = Theme.group(panel, "Rows")
rowsHolder.ZIndex = 11

local remote: RemoteEvent? = nil
local function send(msg: any)
	local r = remote
	if r then r:FireServer(msg) end
end

local function heldTool(): Tool?
	local char = player.Character
	return char and char:FindFirstChildOfClass("Tool") or nil
end

local function labelOf(t: Tool): string
	local l = t:GetAttribute("BSLabel")
	if typeof(l) == "string" and l ~= "" then return l end
	if t.ToolTip ~= "" then return t.ToolTip end
	return t.Name
end

local function toolIcon(t: Tool): string?
	local sk = t:GetAttribute("BSStackKey")
	return iconId(t.Name) or iconId(if typeof(sk) == "string" then sk else nil)
end

local bagOpen = false
local layoutPanel: () -> ()
local panelHeld: Tool? = nil   -- the held tool the panel was laid out for

local function setBagOpen(on: boolean)
	if on == bagOpen then return end
	bagOpen = on
	panel.Visible = on
	-- PHONE: HoopShot's charge hint sits where the bag opens on a short
	-- screen; it steps aside while this is set (local attribute)
	player:SetAttribute("BS_BagOpen", if on then true else nil)
	if on then
		layoutPanel()
		InputHints.focus(panel)
		-- B on a pad closes it, like every other screen (S4)
		ContextActionService:BindActionAtPriority("BS_HotbarBagClose", function(_n, st)
			if st == Enum.UserInputState.Begin then setBagOpen(false) end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.ButtonB)
	else
		InputHints.unfocus(panel)
		ContextActionService:UnbindAction("BS_HotbarBagClose")
	end
	render()
end

-- probe hook (PHONE pass, 2026-10-11): a Studio probe opens / shuts THE BAG
-- with the gui attribute BS_ProbeBag, to lay it out and dump it
gui:GetAttributeChangedSignal("BS_ProbeBag"):Connect(function()
	setBagOpen(gui:GetAttribute("BS_ProbeBag") == true)
end)

-- the little picture on a bag row: the flat icon, or the item's initial
local function rowIcon(parent: Instance, key: string, label: string, x: number, size: number, px: (number) -> number, rowH: number)
	local id = iconId(key)
	if id then
		local im = Instance.new("ImageLabel")
		im.Name = "Icon"
		im.BackgroundTransparency = 1
		im.ScaleType = Enum.ScaleType.Fit
		im.Image = id
		im.Size = UDim2.fromScale(px(size), size / rowH)
		im.Position = UDim2.fromScale(px(x), (rowH - size) / 2 / rowH)
		im.ZIndex = 13
		im.Parent = parent
		return
	end
	local tile = Instance.new("Frame")
	tile.Name = "Icon"
	tile.BackgroundColor3 = Color3.fromRGB(46, 65, 112)
	tile.BorderSizePixel = 0
	tile.Size = UDim2.fromScale(px(size), size / rowH)
	tile.Position = UDim2.fromScale(px(x), (rowH - size) / 2 / rowH)
	tile.ZIndex = 13
	tile.Parent = parent
	local cr = Instance.new("UICorner")
	cr.CornerRadius = UDim.new(0, 8)
	cr.Parent = tile
	-- a snack's label starts with its button ("A1  Salted Crisps"): skip it
	local word = string.match(label, "^%u%d%s+(.+)$") or label
	word = string.match(word, "^[Tt]he%s+(.+)$") or string.match(word, "^[Aa]n?%s+(.+)$") or word
	local first = string.match(word, "%a") or "?"
	local t = scaledText(tile, "TONE_X", V8.SOFT, 16, 10)
	t.Text = string.upper(first)
	t.TextXAlignment = Enum.TextXAlignment.Center
	t.Size = UDim2.fromScale(1, 0.6)
	t.Position = UDim2.fromScale(0, 0.2)
	t.ZIndex = 14
end

layoutPanel = function()
	for _, c in ipairs(rowsHolder:GetChildren()) do c:Destroy() end
	local held = heldTool()
	panelHeld = held
	local n = #bagItems
	local body = if n > 0 then n * ROW_H else EMPTY_H
	local foot = if held then 8 + FOOT_H else 0
	local H = PAD + HEAD_H + 4 + body + foot + PAD
	panel.Size = UDim2.fromScale(sx(PANEL_W), sy(H))
	local function py(v: number): number return v / H end
	local function px(v: number): number return v / PANEL_W end
	local inner = PANEL_W - 2 * PAD

	panelTitle.Size = UDim2.fromScale(px(160), py(22))
	panelTitle.Position = UDim2.fromScale(px(PAD + 2), py(PAD + 2))
	local total = 0
	for _, it in ipairs(bagItems) do total += tonumber(it.count) or 1 end
	panelNote.Text = if total == 1 then "1 thing" elseif total > 1 then ("%d things"):format(total) else ""
	panelNote.Size = UDim2.fromScale(px(120), py(16))
	panelNote.Position = UDim2.fromScale(px(PANEL_W - PAD - 2 - 120), py(PAD + 5))

	local top = PAD + HEAD_H + 4
	rowsHolder.Size = UDim2.fromScale(px(inner), py(body))
	rowsHolder.Position = UDim2.fromScale(px(PAD), py(top))

	-- the put-away key
	putAway.Visible = held ~= nil
	if held then
		putAway.Size = UDim2.fromScale(px(inner), py(FOOT_H))
		putAway.Position = UDim2.fromScale(px(PAD), py(top + body + 8))
		local g = InputHints.glyph("HOTBAR_PUTAWAY")
		putChip.Visible = g ~= ""
		local chipW = if g ~= "" then math.max(28, 7 * #g + 16) else 0
		putKey.Text = if g ~= "" then keyWord(g) else ""
		putChip.Size = UDim2.fromScale(chipW / inner, 20 / (FOOT_H - 2))
		putChip.Position = UDim2.fromScale(1 - 8 / inner, 0.5)
		putWord.Text = "Put away " .. labelOf(held)
		putWord.Size = UDim2.fromScale((inner - 24 - chipW - 8) / inner, 17 / (FOOT_H - 2))
		putWord.Position = UDim2.fromScale(12 / inner, (FOOT_H - 2 - 17) / 2 / (FOOT_H - 2))
	end

	local function rx(v: number): number return v / inner end
	if n == 0 then
		local empty = fitText(rowsHolder, "TONE_B", C.INK, 15)
		empty.Name = "Empty"
		empty.Text = "Nothing in the bag."
		empty.TextXAlignment = Enum.TextXAlignment.Center
		empty.Size = UDim2.fromScale(1, 19 / EMPTY_H)
		empty.Position = UDim2.fromScale(0, (if held then 13 else 4) / EMPTY_H)
		empty.ZIndex = 12
		if not held then
			local g = InputHints.glyph("HOTBAR_PUTAWAY")
			local how = fitText(rowsHolder, "TONE_M", V8.MUTE, 13)
			how.Name = "How"
			how.Text = if g ~= "" then ("Hold something, press %s to stash it."):format(keyWord(g))
				else "Hold something to stash it here."
			how.TextXAlignment = Enum.TextXAlignment.Center
			how.Size = UDim2.fromScale(1, 16 / EMPTY_H)
			how.Position = UDim2.fromScale(0, 26 / EMPTY_H)
			how.ZIndex = 12
		end
		return
	end
	for i, it in ipairs(bagItems) do
		local row = Theme.group(rowsHolder, "Row" .. i)
		row.Size = UDim2.fromScale(1, 1 / n)
		row.Position = UDim2.fromScale(0, (i - 1) / n)
		row.ZIndex = 11
		if i > 1 then
			local rule = Instance.new("Frame")
			rule.Name = "Rule"
			rule.BackgroundColor3 = Color3.new(1, 1, 1)
			rule.BackgroundTransparency = 0.92
			rule.BorderSizePixel = 0
			rule.Size = UDim2.fromScale(1, 0)
			rule.ZIndex = 12
			rule.Parent = row
			local rh = Instance.new("UISizeConstraint")
			rh.MinSize = Vector2.new(0, 1)
			rh.Parent = rule
		end
		local key = tostring(it.key)
		local label = tostring(it.label or it.key)
		rowIcon(row, key, label, 2, 32, rx, ROW_H)
		local cnt = tonumber(it.count) or 1
		local BTN_W = 78
		local CNT_W = if cnt > 1 then 28 else 0
		local name = fitText(row, "TONE_B", C.INK, 15)
		name.Name = "Name"
		name.Text = label
		name.Size = UDim2.fromScale(rx(inner - 44 - BTN_W - CNT_W - 10), 19 / ROW_H)
		name.Position = UDim2.fromScale(rx(44), (ROW_H - 19) / 2 / ROW_H)
		name.ZIndex = 12
		if cnt > 1 then
			local c = scaledText(row, "TONE_X", V8.SOFT, 14, 10)
			c.Name = "Count"
			c.Text = ("x%d"):format(cnt)
			c.TextXAlignment = Enum.TextXAlignment.Right
			c.Size = UDim2.fromScale(rx(CNT_W), 18 / ROW_H)
			c.Position = UDim2.fromScale(rx(inner - BTN_W - 8 - CNT_W), (ROW_H - 18) / 2 / ROW_H)
			c.ZIndex = 12
		end
		local take = Instance.new("TextButton")
		take.Name = "Take"
		take.Text = ""
		take.AutoButtonColor = false
		take.BackgroundTransparency = 1
		take.Size = UDim2.fromScale(rx(BTN_W), 30 / ROW_H)
		take.Position = UDim2.fromScale(rx(inner - BTN_W), (ROW_H - 30) / 2 / ROW_H)
		take.ZIndex = 12
		take.Parent = row
		local tf = Theme.slab(take, "navy", 9, 2)
		Theme.slabPress(take, tf)
		local tw = scaledText(tf, "TONE_X", C.INK, 13, 10)
		tw.Name = "Word"
		tw.Text = "Take out"
		tw.TextXAlignment = Enum.TextXAlignment.Center
		tw.Size = UDim2.fromScale(1, 16 / 28)
		tw.Position = UDim2.fromScale(0, 6 / 28)
		tw.ZIndex = 14
		local function doTake() send({ act = "take", key = key }) end
		take.Activated:Connect(doTake)
		InputHints.hitPad(take, doTake)
	end
end

putAway.Activated:Connect(function()
	if heldTool() then send({ act = "stash" }) end
end)
InputHints.hitPad(putAway, function()
	if heldTool() then send({ act = "stash" }) end
end)

-- ─────────────────────────────────────────────────────────────────────
-- reading the hotbar off the Backpack + Character
-- ─────────────────────────────────────────────────────────────────────
local function tools(): { Tool }
	local out = {}
	local bp = player:FindFirstChildOfClass("Backpack")
	if bp then
		for _, c in ipairs(bp:GetChildren()) do
			if c:IsA("Tool") then table.insert(out, c) end
		end
	end
	local char = player.Character
	if char then
		for _, c in ipairs(char:GetChildren()) do
			if c:IsA("Tool") then table.insert(out, c) end
		end
	end
	return out
end

-- HOOP v3 (2026-10-15): the slot whose thing is away (or nil)
local function awaySlot(): number?
	local a = tonumber(player:GetAttribute("BSHotbarAway"))
	if a and a >= 1 and a <= SLOTS then return math.floor(a) end
	return nil
end

-- slot -> tool. The server's BSSlot first; anything without one (for the
-- moment before the server admits it) takes the first free slot that is
-- not kept for a thing that is away.
local function bySlot(): { [number]: Tool }
	local map: { [number]: Tool } = {}
	local loose: { Tool } = {}
	local away = awaySlot()
	for _, t in ipairs(tools()) do
		local s = tonumber(t:GetAttribute("BSSlot"))
		if s and s >= 1 and s <= SLOTS and not map[s] then
			map[s] = t
		else
			table.insert(loose, t)
		end
	end
	table.sort(loose, function(a, b) return a.Name < b.Name end)
	for _, t in ipairs(loose) do
		for i = 1, SLOTS do
			if not map[i] and i ~= away then map[i] = t break end
		end
	end
	return map
end

-- a little picture of the tool: the flat icon when it has one; else its own
-- parts in a ViewportFrame. The 3D stays under the icon until the image
-- has loaded, so an icon that never loads still shows something.
local function drawIcon(slot: Slot, t: Tool?)
	if slot.iconOf == t then return end
	slot.iconOf = t
	for _, c in ipairs(slot.view:GetChildren()) do c:Destroy() end
	slot.view.Visible = t ~= nil
	local id = t and toolIcon(t)
	slot.image.Image = id or ""
	slot.image.Visible = id ~= nil
	if not t then return end
	if id then
		task.spawn(function()
			for _ = 1, 240 do   -- a minute
				if slot.iconOf ~= t then return end
				if slot.image.IsLoaded then
					slot.view.Visible = false
					return
				end
				task.wait(0.25)
			end
		end)
	end
	pcall(function()
		local model = Instance.new("Model")
		for _, d in ipairs(t:GetChildren()) do
			if d:IsA("BasePart") or d:IsA("Model") or d:IsA("Folder") then
				local ok, copy = pcall(function() return d:Clone() end)
				if ok and copy then copy.Parent = model end
			end
		end
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("Sound")
				or d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("BillboardGui") then
				d:Destroy()
			end
		end
		local any = model:FindFirstChildWhichIsA("BasePart", true)
		if not any then model:Destroy() return end
		model.Parent = slot.view
		local cf, size = model:GetBoundingBox()
		local r = math.max(size.Magnitude / 2, 0.2)
		local cam = Instance.new("Camera")
		cam.FieldOfView = 30
		local dir = Vector3.new(0.9, 0.55, 1).Unit
		local dist = r / math.sin(math.rad(cam.FieldOfView / 2)) * 1.02
		cam.CFrame = CFrame.lookAt(cf.Position + dir * dist, cf.Position)
		cam.Parent = slot.view
		slot.view.CurrentCamera = cam
	end)
end

-- a slot's look: "held" (the menu's active key, lifted), "full", "empty"
local function paintSlot(face: Frame, shadow: Frame?, state: string)
	if state == "held" then
		Theme.paintSlab(face, "active")
	elseif state == "full" then
		Theme.paintSlab(face, "navy")
	else
		Theme.paintSlab(face, "panel")
		face.BackgroundTransparency = 0.35
	end
	if shadow then shadow.BackgroundTransparency = if state == "empty" then 0.6 else 0 end
	-- the 1 px gloss line reads as a scratch on an empty, see-through key
	local hi = face:FindFirstChild("SlabHi")
	if hi and hi:IsA("Frame") and state == "empty" then hi.BackgroundTransparency = 1 end
end

render = function()
	local map = bySlot()
	local held = heldTool()
	local touch = InputHints.isTouch()
	local pad = InputHints.isGamepad()
	local ink = V8.activeInk()
	local away = awaySlot()
	for i, slot in ipairs(slots) do
		local t = map[i]
		slot.tool = t
		local on = t ~= nil and t == held
		paintSlot(slot.face, slot.shadow, if on then "held" elseif t then "full" else "empty")
		-- HOOP v3 (2026-10-15): away, its picture stays, faded, until it is back
		local gone = t == nil and i == away and slot.iconOf ~= nil and slot.iconOf.Parent == nil
		slot.view.ImageTransparency = if gone then 0.65 else 0
		slot.image.ImageTransparency = if gone then 0.65 else 0
		slot.button.Position = UDim2.fromScale(sx(slot.x), if on then -sy(LIFT) else 0)
		slot.key.Visible = not touch and not pad
		slot.key.TextColor3 = if on then ink else (if t then V8.SOFT else V8.MUTE)
		local n = if t then tonumber(t:GetAttribute("BSStackCount")) or 1 else 1
		slot.count.Text = if n > 1 then ("x%d"):format(n) else ""
		slot.count.TextColor3 = if on then ink else C.INK
		local st = slot.count:FindFirstChild("InkStroke")
		if st and st:IsA("UIStroke") then st.Enabled = not on end
		if not gone then drawIcon(slot, t) end
	end
	caption.Text = if held then labelOf(held) else ""
	caption.Visible = held ~= nil and not bagOpen and not toast.Visible
	local total = 0
	for _, it in ipairs(bagItems) do total += tonumber(it.count) or 1 end
	bagCount.Text = tostring(total)
	bagBadge.Visible = total > 0
	bagBadge.Size = UDim2.fromScale((if total > 9 then 26 else 20) / BAG_W, 18 / SLOT_H)
	paintSlot(bagFace, bagButton:FindFirstChild("SlabShadow") :: Frame?, if bagOpen then "held" else "full")
	bagButton.Position = UDim2.fromScale(sx(BAG_X), if bagOpen then -sy(LIFT) else 0)
	bagGlyph.ImageColor3 = if bagOpen then ink else V8.ICON
	bagWord.TextColor3 = if bagOpen then ink else C.INK
	-- the corner key only beside the sack; without it the word is the key
	bagKey.Text = if touch or pad or not bagGlyph.Visible then "" else InputHints.glyph("HOTBAR_BAG")
	bagKey.TextColor3 = if bagOpen then ink else V8.SOFT
	if bagOpen and held ~= panelHeld then layoutPanel() end
end

-- re-render on anything that can move a slot; coalesced to once a frame
local dirty = false
local function markDirty()
	if dirty then return end
	dirty = true
	task.defer(function()
		dirty = false
		render()
	end)
end

local watchedTools: { [Tool]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local function watchTool(t: Instance)
	if not t:IsA("Tool") or watchedTools[t :: Tool] then return end
	watchedTools[t :: Tool] = true
	t.AttributeChanged:Connect(markDirty)
end
local function watchContainer(where: Instance)
	for _, c in ipairs(where:GetChildren()) do watchTool(c) end
	where.ChildAdded:Connect(function(c) watchTool(c) markDirty() end)
	where.ChildRemoved:Connect(markDirty)
	markDirty()
end
player.CharacterAdded:Connect(watchContainer)
if player.Character then watchContainer(player.Character) end
player.ChildAdded:Connect(function(c)
	if c:IsA("Backpack") then watchContainer(c) end
end)
do
	local bp = player:FindFirstChildOfClass("Backpack")
	if bp then watchContainer(bp) end
end
InputHints.onChanged(function() markDirty() end)
player:GetAttributeChangedSignal("BSHotbarAway"):Connect(markDirty) -- HOOP v3 (2026-10-15)

-- ─────────────────────────────────────────────────────────────────────
-- input
-- ─────────────────────────────────────────────────────────────────────
local function humanoid(): Humanoid?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 then return hum end
	return nil
end

local function hidden(): boolean
	return player:GetAttribute("BS_InMenu") == true
		or player:GetAttribute("BS_Tutorial") == true
		or player:GetAttribute("BS_InPreview") == true
end

onSlotPressed = function(i: number)
	if hidden() then return end
	local hum = humanoid()
	if not hum then return end
	local t = bySlot()[i]
	if not t then return end
	if t.Parent == player.Character then
		hum:UnequipTools()
	else
		hum:EquipTool(t)
	end
	markDirty()
end

local function nextSlot()
	local hum = humanoid()
	if not hum then return end
	local map = bySlot()
	local held = heldTool()
	local from = 0
	for i = 1, SLOTS do
		if map[i] and map[i] == held then from = i end
	end
	for i = from + 1, SLOTS do
		if map[i] then
			hum:EquipTool(map[i])
			return
		end
	end
	hum:UnequipTools()  -- past the last: empty hands
end

bagButton.Activated:Connect(function()
	if hidden() then return end
	setBagOpen(not bagOpen)
end)

local NUMBER_KEYS = {
	[Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four] = 4, [Enum.KeyCode.Five] = 5, [Enum.KeyCode.Six] = 6,
	[Enum.KeyCode.Seven] = 7, [Enum.KeyCode.Eight] = 8, [Enum.KeyCode.Nine] = 9,
}
local BAG_KEY = InputHints.ACTIONS.HOTBAR_BAG and InputHints.ACTIONS.HOTBAR_BAG.key or Enum.KeyCode.B
local PUT_KEY = InputHints.ACTIONS.HOTBAR_PUTAWAY and InputHints.ACTIONS.HOTBAR_PUTAWAY.key or Enum.KeyCode.Backspace

UserInputService.InputBegan:Connect(function(input, processed)
	if processed or hidden() then return end
	if UserInputService:GetFocusedTextBox() then return end
	local kc = input.KeyCode
	local n = NUMBER_KEYS[kc]
	if n and n <= SLOTS then
		onSlotPressed(n)
	elseif kc == BAG_KEY then
		setBagOpen(not bagOpen)
	elseif kc == PUT_KEY then
		if heldTool() then send({ act = "stash" }) end
	elseif kc == Enum.KeyCode.Escape or kc == Enum.KeyCode.ButtonB then
		if bagOpen then setBagOpen(false) end
	end
end)

-- the pad: D-pad down cycles, D-pad left is the bag. Pass when a menu owns
-- the selection (the D-pad is moving it) or the screen is hidden.
local function padAction(name: string, state: Enum.UserInputState, _input: InputObject): Enum.ContextActionResult
	if state ~= Enum.UserInputState.Begin then return Enum.ContextActionResult.Pass end
	if hidden() then return Enum.ContextActionResult.Pass end
	local sel = GuiService.SelectedObject
	if sel and not (bagOpen and sel:IsDescendantOf(panel)) then return Enum.ContextActionResult.Pass end
	if name == "BS_HotbarNext" then
		if bagOpen then return Enum.ContextActionResult.Pass end
		nextSlot()
		return Enum.ContextActionResult.Sink
	elseif name == "BS_HotbarBag" then
		if bagOpen and sel then return Enum.ContextActionResult.Pass end -- navigating inside it
		setBagOpen(not bagOpen)
		return Enum.ContextActionResult.Sink
	end
	return Enum.ContextActionResult.Pass
end
do
	local nextPad = InputHints.ACTIONS.HOTBAR_NEXT and InputHints.ACTIONS.HOTBAR_NEXT.pad or Enum.KeyCode.DPadDown
	local bagPad = InputHints.ACTIONS.HOTBAR_BAG and InputHints.ACTIONS.HOTBAR_BAG.pad or Enum.KeyCode.DPadLeft
	ContextActionService:BindAction("BS_HotbarNext", padAction, false, nextPad)
	ContextActionService:BindAction("BS_HotbarBag", padAction, false, bagPad)
end

-- ─────────────────────────────────────────────────────────────────────
-- visibility
-- ─────────────────────────────────────────────────────────────────────
local function applyVisible()
	local on = not hidden()
	gui.Enabled = on
	if on then
		-- a disabled ScreenGui can hold a stale AbsoluteSize (the loading
		-- screen's): size the bar again now it shows
		fitBar()
		task.defer(fitBar)
	else
		setBagOpen(false)
	end
end
for _, a in ipairs({ "BS_InMenu", "BS_Tutorial", "BS_InPreview" }) do
	player:GetAttributeChangedSignal(a):Connect(applyVisible)
end
applyVisible()

-- ─────────────────────────────────────────────────────────────────────
-- the server
-- ─────────────────────────────────────────────────────────────────────
task.spawn(function()
	local folder = ReplicatedStorage:WaitForChild("Remotes", 30)
	local ev = folder and folder:WaitForChild("HotbarEvent", 30)
	if not ev or not ev:IsA("RemoteEvent") then
		warn("[Hotbar] no HotbarEvent remote: the bag and HOTBAR FULL are off (Services/Inventory did not start)")
		return
	end
	remote = ev
	ev.OnClientEvent:Connect(function(msg: any)
		if typeof(msg) ~= "table" then return end
		if msg.kind == "toast" and msg.style == "bag" then
			showBagChip(tostring(msg.head or ""), tostring(msg.sub or "")) -- (2026-10-21)
		elseif msg.kind == "toast" then
			showToast(tostring(msg.head or ""), tostring(msg.sub or ""))
		elseif msg.kind == "bag" then
			bagItems = if typeof(msg.items) == "table" then msg.items else {}
			if bagOpen then layoutPanel() end
			markDirty()
		end
	end)
	send({ act = "hello" })
end)

render()
