--!strict
--[[
	ChantPad — OCT3 LANE B. Two small things, both in the kit's navy and gold:

	  THE BEAT   THE CHEST THUMP's prompt. Eight pips and a THUMP button (or T).
	             A pip flashes gold on its beat, from the server's clock
	             (workspace:GetServerTimeNow, the same clock the server judges
	             with). A pip you pressed on turns white. Whether a press
	             counted is the server's call (Services/Mechanics:chantHit);
	             the verdict comes back as a toast and as KEPT n OF 8 here.
	  THE CHANT  the PASS_CHANT emotes: one pill, bottom left, only for
	             somebody who owns the pass (the server says so). T or the
	             pill opens four buttons. Nobody else ever sees it.

	Scale throughout; nothing under 14 px at 1393x841.
]]

local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Theme = require(script.Parent.Theme)
local InputHints = require(script.Parent.InputHints) -- S4: touch / gamepad
local HudZones = require(script.Parent.HudZones) -- ONE HUD (2026-10-14): the desktop hotbar dock

local C = Theme.C

local ChantPad = {}
ChantPad.__index = ChantPad

local function label(parent: Instance, kind: string, text: string, size: UDim2, pos: UDim2, colour: Color3, maxPx: number, align: Enum.TextXAlignment?): TextLabel
	local t = Theme.text(parent, kind, text, colour)
	t.Size = size
	t.Position = pos
	t.TextXAlignment = align or Enum.TextXAlignment.Center
	Theme.maxSize(t, maxPx, 14)
	return t
end

function ChantPad.new(parent: Instance)
	local self = setmetatable({}, ChantPad)
	self.beat = nil :: any
	self.onHit = nil :: ((number) -> ())?
	self.onEmote = nil :: ((string) -> ())?
	self.owned = false
	self.open = false

	-- ── the beat card ────────────────────────────────────────────────
	local card = Theme.panel(parent, "MECH_Beat")
	card.AnchorPoint = Vector2.new(0.5, 1)
	card.Position = UDim2.fromScale(0.5, 0.955)
	card.Size = UDim2.fromScale(0.3, 0.155)
	card.BackgroundColor3 = C.BG
	card.BackgroundTransparency = 0.05
	card.Visible = false
	card.ZIndex = 30
	local edge = card:FindFirstChildOfClass("UIStroke")
	if edge then edge.Color = C.GOLD_DEEP edge.Thickness = 1.6 end
	self.card = card

	self.kicker = label(card, "label", Theme.tracked("THE CHEST THUMP"), UDim2.fromScale(0.92, 0.16), UDim2.fromScale(0.04, 0.05), C.DIM, 15)
	self.head = label(card, "big", "KEEP THE BEAT", UDim2.fromScale(0.92, 0.22), UDim2.fromScale(0.04, 0.2), C.INK, 24)
	local row = Instance.new("Frame")
	row.Name = "Pips"
	row.BackgroundTransparency = 1
	row.Position = UDim2.fromScale(0.06, 0.45)
	row.Size = UDim2.fromScale(0.88, 0.12)
	row.ZIndex = 31
	row.Parent = card
	self.row = row
	self.pips = {} :: { Frame }

	local btn = Theme.button(card, "primary", "THUMP   T", 8)
	btn.Position = UDim2.fromScale(0.2, 0.64)
	btn.Size = UDim2.fromScale(0.6, 0.28)
	btn.ZIndex = 32
	Theme.maxSize(btn, 20, 14)
	self.btn = btn
	btn.MouseButton1Click:Connect(function() self:press() end)
	-- S4: "THUMP   T" / "THUMP   LB" / "THUMP"; a 44 px pad on touch
	InputHints.bindText(btn, "THUMP", "THUMP")
	InputHints.hitPad(btn, function() self:press() end)
	for _, o in ipairs({ self.kicker, self.head }) do o.ZIndex = 31 end

	-- ── the chant pill and its four emotes ──────────────────────────
	local pill = Theme.pill(parent, "gold", "THE CHANT   T")
	pill.Name = "MECH_ChantPill"
	pill.AnchorPoint = Vector2.new(0, 1)
	pill.Position = UDim2.fromScale(0.012, 0.985)
	pill.Size = UDim2.fromScale(0.12, 0.046)
	pill.Visible = false
	pill.ZIndex = 30
	Theme.maxSize(pill, 17, 14)
	self.pill = pill
	pill.MouseButton1Click:Connect(function() self:toggle() end)
	InputHints.bindText(pill, "THUMP", "THE CHANT") -- S4
	InputHints.hitPad(pill, function() self:toggle() end) -- S4

	local list = Instance.new("Frame")
	list.Name = "MECH_ChantList"
	list.BackgroundTransparency = 1
	list.AnchorPoint = Vector2.new(0, 1)
	list.Position = UDim2.fromScale(0.012, 0.93)
	list.Size = UDim2.fromScale(0.15, 0.24)
	list.Visible = false
	list.ZIndex = 30
	list.Parent = parent
	self.list = list
	self.emoteBtns = {} :: { TextButton }

	-- S4: bottom-left is the touch thumbstick. On touch the pill and its list
	-- go to the right edge, just above the jump button, where the right thumb
	-- already is. Everything stays in Scale of the screen.
	local function place()
		local zones = InputHints.thumbZones()
		local cam = Workspace.CurrentCamera
		local vpY = cam and cam.ViewportSize.Y or 841
		if zones and vpY > 1 then
			local top = math.clamp((zones.right.y0 - 10) / vpY, 0.3, 0.985)
			pill.AnchorPoint = Vector2.new(1, 1)
			pill.Position = UDim2.fromScale(0.988, top)
			list.AnchorPoint = Vector2.new(1, 1)
			list.Position = UDim2.fromScale(0.988, top - 0.06)
			-- four emotes at >= 44 px each on a 390-tall phone
			list.Size = UDim2.fromScale(0.2, math.min(0.5, top - 0.08))
		else
			-- HOTBAR LEFT (2026-10-12): on a short screen (under 600 px, the
			-- compact rule) the hotbar docks bottom-left, so the pill sits
			-- above it (its 54 px keys + margin are ~0.21 of a 390 screen)
			local up = if vpY < 600 then 0.22 else 0
			-- ONE HUD (2026-10-14): a desktop bar docked left too (52 + 14 of
			-- 841 is ~0.08), so the pill sits above it there as well
			local mh = HudZones.cfg()
			if up == 0 and HudZones.oneHud(nil) and mh.DESKTOP_HOTBAR_LEFT == true then up = 0.1 end
			list.Size = UDim2.fromScale(0.15, 0.24)
			pill.AnchorPoint = Vector2.new(0, 1)
			pill.Position = UDim2.fromScale(0.012, 0.985 - up)
			list.AnchorPoint = Vector2.new(0, 1)
			list.Position = UDim2.fromScale(0.012, 0.93 - up)
		end
	end
	place()
	InputHints.onChanged(place)
	return self
end

function ChantPad:setHandlers(onHit: (number) -> (), onEmote: (string) -> ())
	self.onHit = onHit
	self.onEmote = onEmote
end

-- ── the beat ─────────────────────────────────────────────────────────
function ChantPad:startBeat(p: any)
	local beats = math.clamp(math.floor(tonumber(p.beats) or 8), 1, 16)
	for _, x in ipairs(self.pips) do x:Destroy() end
	table.clear(self.pips)
	for i = 1, beats do
		local pip = Instance.new("Frame")
		pip.Name = "Pip" .. i
		pip.AnchorPoint = Vector2.new(0.5, 0.5)
		pip.Position = UDim2.fromScale((i - 0.5) / beats, 0.5)
		pip.Size = UDim2.fromScale(0.6 / beats, 1)
		pip.BackgroundColor3 = C.FIELD
		pip.BorderSizePixel = 0
		pip.ZIndex = 32
		pip.Parent = self.row
		local asp = Instance.new("UIAspectRatioConstraint")
		asp.AspectRatio = 1
		asp.DominantAxis = Enum.DominantAxis.Height
		asp.Parent = pip
		Theme.corner(pip, 999)
		local st = Instance.new("UIStroke")
		st.Color = C.GOLD_DEEP
		st.Thickness = 1.5
		st.Parent = pip
		self.pips[i] = pip
	end
	self.beat = { t0 = tonumber(p.t0) or 0, period = tonumber(p.period) or 0.62, beats = beats,
		window = tonumber(p.window) or 0.22, pressed = {}, id = p.id, lit = 0 }
	self.kicker.Text = Theme.tracked("THE CHEST THUMP")
	self.head.Text = "KEEP THE BEAT"
	self.head.TextColor3 = C.INK
	self.btn.Visible = true
	Theme.setEnabled(self.btn, true)
	self.card.Visible = true
	local b = self.beat
	task.spawn(function()
		while self.beat == b do
			local t = Workspace:GetServerTimeNow()
			local k = math.floor((t - b.t0) / b.period + 0.5) + 1
			if k >= 1 and k <= b.beats and k ~= b.lit and math.abs(t - (b.t0 + (k - 1) * b.period)) < 0.08 then
				b.lit = k
				local pip = self.pips[k]
				if pip and not b.pressed[k] then
					pip.BackgroundColor3 = C.ACCENT
					TweenService:Create(pip, TweenInfo.new(b.period * 0.7, Enum.EasingStyle.Quad),
						{ BackgroundColor3 = C.FIELD }):Play()
				end
			end
			if t > b.t0 + b.beats * b.period + 0.6 then
				Theme.setEnabled(self.btn, false)
				break
			end
			task.wait()
		end
	end)
end

-- Which beat is nearest right now; send it if it has not been sent.
function ChantPad:press()
	local b = self.beat
	if not b then return end
	local t = Workspace:GetServerTimeNow()
	local k = math.floor((t - b.t0) / b.period + 0.5) + 1
	if k < 1 or k > b.beats or b.pressed[k] then return end
	b.pressed[k] = true
	local pip = self.pips[k]
	if pip then pip.BackgroundColor3 = C.INK end
	if self.onHit then self.onHit(k) end
end

function ChantPad:beatActive(): boolean
	local b = self.beat
	return b ~= nil and Workspace:GetServerTimeNow() < b.t0 + b.beats * b.period + 0.6
end

function ChantPad:result(p: any)
	local b = self.beat
	if not b then return end
	self.beat = nil
	self.btn.Visible = false
	local mine = tonumber(p.mine)
	self.kicker.Text = if mine then Theme.tracked(("YOU KEPT %d OF %d"):format(mine, b.beats)) else Theme.tracked("THE CHEST THUMP")
	self.head.Text = if p.won then "THE FLOOR KEPT THE BEAT" else "THE FLOOR LOST THE BEAT"
	self.head.TextColor3 = if p.won then C.ACCENT else C.INK
	task.delay(3.5, function()
		if self.beat == nil then self.card.Visible = false end
	end)
end

-- ── the chant pass ──────────────────────────────────────────────────
function ChantPad:setEmotes(owned: boolean, list: { any }?)
	self.owned = owned
	self.pill.Visible = owned
	if not owned then
		self.list.Visible = false
		self.open = false
		return
	end
	-- M1 (2026-10-05): the list changes when THE DESK MOVES (or THE
	-- EXECUTIVE PACKAGE) lands, so rebuild whenever the ids differ. The
	-- column grows 0.06 of the screen per emote (four is the old 0.24).
	local key = ""
	if list then
		for _, e in ipairs(list) do key ..= tostring(e.id) .. "," end
	end
	if list and key ~= self.emoteKey then
		for _, old in ipairs(self.emoteBtns) do old:Destroy() end
		table.clear(self.emoteBtns)
		self.emoteKey = key
		self.list.Size = UDim2.fromScale(0.15, 0.06 * math.max(#list, 1))
	end
	if list and #self.emoteBtns == 0 then
		local n = #list
		for i, e in ipairs(list) do
			local b = Theme.pill(self.list, "ghost", tostring(e.label or e.id))
			b.Name = "Emote_" .. tostring(e.id)
			b.AnchorPoint = Vector2.new(0, 0)
			b.Size = UDim2.fromScale(1, 0.88 / math.max(n, 1))   -- M1: was 0.22 (of four)
			b.Position = UDim2.fromScale(0, (i - 1) / n)
			b.BackgroundColor3 = C.BG
			b.ZIndex = 31
			Theme.maxSize(b, 17, 14)
			b.MouseButton1Click:Connect(function()
				if self.onEmote then self.onEmote(tostring(e.id)) end
				self:toggle(false)
			end)
			table.insert(self.emoteBtns, b)
		end
	end
end

function ChantPad:toggle(force: boolean?)
	if not self.owned then return end
	if force ~= nil then self.open = force else self.open = not self.open end
	self.list.Visible = self.open
end

function ChantPad:clear()
	self.beat = nil
	self.card.Visible = false
	self:toggle(false)
end

return ChantPad
