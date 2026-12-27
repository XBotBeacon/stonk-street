--!nonstrict
--[[
	OfficeComedy (client) — OCT3 LANE C1 (2026-10-03). The parts of
	Services/OfficeComedy only a client can draw. No banners.

	  officeBubble  a line over an NPC's head in the platform's own chat bubble
	                (ANOTHER MANGO: the ask, the laughing, the thank-you).
	  replyAll      an email on YOUR trading terminal (REPLY ALL): drawn INTO
	                the real terminal's shell (UI/Terminal's live instance,
	                Terminal.get()) with Theme's own pieces — the gold box, the
	                caption/value rule, the ghost pill. Not a look-alike
	                window. The mail, then the recall, then a reply; each one
	                replaces the card and bumps the unread count. Once on
	                screen it stays `hold` seconds, or until CLOSE.
	                Playtest 2026-10-03 (W2): with the terminal SHUT — the
	                usual case, and always the case when you press the dev
	                button — the card used to wait, invisible, for the
	                terminal to open, then time out unseen: "REPLY ALL appears
	                to not do anything". Now the same card (same builder)
	                drops in at the top right of the screen as an email
	                toast, with a ping, for `hold` seconds; opening the
	                terminal moves it onto the terminal.
	  faceplate     GRR MONDAYS (W2): the teddy bear's post, on your phone
	                (UI/Faceplate, drawn into UI/Phone).
	  TEXT FROM A   (W2) Fortune's tip packets (MarketEvent, id
	                FORTUNE_TEXT_FROM_A) become real texts from "A" in the
	                phone's MESSAGES, with a buzz: the ticker and direction,
	                then after the move the follow-up (A WAS RIGHT / WRONG,
	                and the move). The phone is lifted over the terminal while
	                it buzzes (its ScreenGui sits under the terminal's).

	The bell's clearFx takes the card, the toast and the post down.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
-- 2026-10-04: the owner's sounds (Config.SOUND_USE: REPLY_ALL, TEXT_FROM_A)
local SoundBank: any = (function()
	local ok, mod = pcall(function() return require(Shared:WaitForChild("SoundBank", 5) :: ModuleScript) end)
	return if ok and mod then mod else nil
end)()
local function sfx(key: string): Sound?
	if not SoundBank then return nil end
	local ok, s = pcall(SoundBank.playUse, key)
	return if ok then s else nil
end

local UI = script.Parent:WaitForChild("UI")
local Theme = require(UI:WaitForChild("Theme"))
local Terminal = require(UI:WaitForChild("Terminal"))
local Phone = require(UI:WaitForChild("Phone"))
local Faceplate = require(UI:WaitForChild("Faceplate"))
local Sfx = require(UI:WaitForChild("Sfx"))
local HudQueue = require(UI:WaitForChild("HudQueue")) -- MOBILE HUD (2026-10-14): emails go to the phone on a phone

local C = Theme.C
local SetPiece = Remotes.get("SetPiece")
local MarketEvent = Remotes.get("MarketEvent")

local MIN_PX = 14        -- the owner's floor at 1393x841
local RAISED = 24        -- over the terminal (20), under the menus
-- the REPLY ALL toast's layer, and its layer while the dev panel (200) is open
local TOAST_ORDER, TOAST_OVER_PANEL = 23, 201

-- ── the chat bubble ────────────────────────────────────────────────
local function bubble(part: Instance?, text: string)
	if typeof(part) ~= "Instance" or not part:IsA("BasePart") or type(text) ~= "string" then return end
	local ok = pcall(function()
		TextChatService:DisplayBubble(part, text)
	end)
	if not ok then
		pcall(function() game:GetService("Chat"):Chat(part, text) end)
	end
end

-- ── the phone over the terminal ────────────────────────────────────
-- The phone lives in the HUD overlay (DisplayOrder 8); the terminal is 20
-- and covers 92% of the screen. While the bear's post or A's buzz is up, the
-- overlay is lifted above it; put back when nothing needs it.
local raisedBy: { [string]: boolean } = {}
local savedOrder: number? = nil
local function phoneGui(): ScreenGui?
	local ph = Phone.get()
	return ph and ph.body and ph.body:FindFirstAncestorOfClass("ScreenGui")
end
local function raise(key: string, on: boolean)
	raisedBy[key] = if on then true else nil
	local gui = phoneGui()
	if not gui then return end
	if next(raisedBy) ~= nil then
		if savedOrder == nil then savedOrder = gui.DisplayOrder end
		gui.DisplayOrder = math.max(savedOrder :: number, RAISED)
	elseif savedOrder ~= nil then
		gui.DisplayOrder = savedOrder :: number
		savedOrder = nil
	end
end

-- ── the email: one builder, two homes (terminal card / screen toast) ──
local mail = {
	card = nil :: Frame?,
	cardUi = nil :: any,
	term = nil :: any,
	toast = nil :: Frame?,
	toastUi = nil :: any,
	packet = nil :: any,
	arrived = 0,
	seenAt = nil :: number?,     -- first on the terminal
	toastAt = nil :: number?,    -- first as a toast
	unread = 0,
	pings = 0,
}

local function hide()
	mail.packet = nil
	mail.unread = 0
	mail.seenAt = nil
	mail.toastAt = nil
	if mail.card then mail.card.Visible = false end
	if mail.toast then mail.toast.Visible = false end
end

local function label(parent: Instance, kind: string, colour: Color3, pos: UDim2, size: UDim2, maxPx: number): TextLabel
	local t = Theme.text(parent, kind, "", colour)
	t.Position = pos
	t.Size = size
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.ZIndex = 72
	Theme.maxSize(t, maxPx, MIN_PX)
	return t
end

-- One caption / value row: the caption small and grey, the value white.
local function row(parent: Instance, y: number, h: number, caption: string): TextLabel
	local cap = label(parent, "label", C.DIM, UDim2.fromScale(0.04, y), UDim2.fromScale(0.17, h), 15)
	cap.Text = caption
	return label(parent, "label", C.INK, UDim2.fromScale(0.22, y), UDim2.fromScale(0.74, h), 19)
end

local function buildMail(parent: Instance, name: string): (Frame, any)
	local card = Theme.goldBox(parent, false, 10)
	card.Name = name
	card.AnchorPoint = Vector2.new(1, 0)
	card.ZIndex = 70
	card.Visible = false
	local ui = {}
	-- the header: INBOX, the unread chip, CLOSE
	local inbox = label(card, "label", C.ACCENT, UDim2.fromScale(0.04, 0.03), UDim2.fromScale(0.3, 0.12), 22)
	inbox.Text = "INBOX"
	local chip = Theme.goldBox(card, true, 999)
	chip.Position = UDim2.fromScale(0.3, 0.045)
	chip.Size = UDim2.fromScale(0.2, 0.09)
	chip.ZIndex = 71
	local chipText = label(chip, "label", C.GOLD_INK, UDim2.fromScale(0.08, 0.05), UDim2.fromScale(0.84, 0.9), 17)
	chipText.TextXAlignment = Enum.TextXAlignment.Center
	ui.unread = chipText
	local close = Theme.pill(card, "ghost", "CLOSE")
	close.Position = UDim2.fromScale(0.74, 0.035)
	close.Size = UDim2.fromScale(0.22, 0.1)
	close.ZIndex = 72
	Theme.maxSize(close, 17, MIN_PX)
	close.MouseButton1Click:Connect(hide)
	ui.close = close
	local rule = Instance.new("Frame")
	rule.BorderSizePixel = 0
	rule.BackgroundColor3 = C.GOLD_DEEP
	rule.Position = UDim2.fromScale(0.04, 0.17)
	rule.Size = UDim2.fromScale(0.92, 0.006)
	rule.ZIndex = 71
	rule.Parent = card
	ui.from = row(card, 0.2, 0.1, "FROM")
	ui.to = row(card, 0.31, 0.1, "TO")
	ui.subject = row(card, 0.42, 0.1, "SUBJECT")
	local rule2 = rule:Clone()
	rule2.Position = UDim2.fromScale(0.04, 0.545)
	rule2.BackgroundColor3 = C.LINE
	rule2.Parent = card
	local body = label(card, "body", C.INK, UDim2.fromScale(0.04, 0.58), UDim2.fromScale(0.92, 0.38), 21)
	body.TextWrapped = true
	body.TextYAlignment = Enum.TextYAlignment.Top
	body.RichText = false
	ui.body = body
	return card, ui
end

local function ensureCard(): Frame?
	local term = Terminal.get()
	if not term or not term.shell then return nil end
	if mail.card and mail.card.Parent and mail.term == term then return mail.card end
	mail.term = term
	local card, ui = buildMail(term.shell, "BS_ReplyAll")
	card.Position = UDim2.fromScale(0.99, 0.1)
	card.Size = UDim2.fromScale(0.36, 0.42)
	mail.card, mail.cardUi = card, ui
	return card
end

-- The toast: the same card, on its own layer at the top right, over the
-- terminal's scrim and the HUD but under the menus.
local function ensureToast(): Frame?
	if mail.toast and mail.toast.Parent then return mail.toast end
	local pg = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not pg then return nil end
	local gui = pg:FindFirstChild("BS_ReplyAllToast") :: ScreenGui?
	if not gui then
		gui = Theme.screenGui("BS_ReplyAllToast", TOAST_ORDER)
		gui.Parent = pg
	end
	local card, ui = buildMail(gui :: ScreenGui, "BS_ReplyAllToastCard")
	card.Position = UDim2.fromScale(0.985, 0.1)
	card.Size = UDim2.fromScale(0.27, 0.26)
	mail.toast, mail.toastUi = card, ui
	return card
end

local function fill(ui: any, p: any)
	if not ui then return end
	ui.from.Text = tostring(p.from or "")
	ui.to.Text = tostring(p.to or "")
	ui.subject.Text = tostring(p.subject or "")
	ui.body.Text = tostring(p.body or "")
	ui.unread.Text = ("%d NEW"):format(math.max(mail.unread, 1))
end

local function draw()
	local p = mail.packet
	if not p then return end
	ensureCard()
	ensureToast()
	fill(mail.cardUi, p)
	fill(mail.toastUi, p)
end

local function onMail(p: any)
	--[[
		MOBILE HUD (2026-10-14): on a phone an email never pops up (her
		screenshot had the INBOX card under Roblox's own buttons, over the
		HUD). It goes into the phone's MESSAGES as INBOX, with the badge on
		the put-away strip and its own sound. Desktop as before.
	]]
	if HudQueue.active() then
		sfx("REPLY_ALL")
		local subject = tostring(p.subject or "")
		local body = tostring(p.body or "")
		local text = if subject ~= "" and body ~= "" then subject .. ". " .. body else subject .. body
		HudQueue.flavour({ from = "INBOX · " .. tostring(p.from or "OFFICE"), text = text })
		return
	end
	mail.packet = p
	mail.arrived = os.clock()
	mail.seenAt = nil
	mail.toastAt = nil
	mail.unread += 1
	-- the email arriving: its own sound (the toast's ping is then skipped)
	mail.sound = sfx("REPLY_ALL") ~= nil
	draw()
end

--[[
	The dev panel (BS_DevPanel, DisplayOrder 200) used to sit over the toast
	(23), so pressing REPLY ALL from the panel showed nothing until it was
	closed (L1a, 2026-10-04: B3). While the panel is OPEN the toast's layer
	goes one above it; closed, it drops back under the menus. Dev-only in
	practice: players never have the panel.
]]
local function devPanelOpen(): boolean
	local pg = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local dev = pg and pg:FindFirstChild("BS_DevPanel")
	local canvas = dev and dev:FindFirstChild("Canvas")
	local panel = canvas and canvas:FindFirstChild("Panel")
	return panel ~= nil and panel:IsA("GuiObject") and panel.Visible
end
local function toastLayer(toast: Frame?)
	local gui = toast and toast:FindFirstAncestorOfClass("ScreenGui")
	if not gui then return end
	local want = if devPanelOpen() then TOAST_OVER_PANEL else TOAST_ORDER
	if gui.DisplayOrder ~= want then gui.DisplayOrder = want end
end

-- the email's clock: on the terminal if it is open, else a toast
RunService.Heartbeat:Connect(function()
	local p = mail.packet
	if not p then return end
	local card = ensureCard()
	local toast = ensureToast()
	toastLayer(toast)
	local ui = mail.cardUi or mail.toastUi
	if ui and ui.from.Text ~= tostring(p.from or "") then draw() end
	local term = mail.term
	local open = card ~= nil and term ~= nil and term:isVisible()
	local now = os.clock()
	local hold = math.clamp(tonumber(p.hold) or 14, 3, 40)
	if open then
		if not mail.seenAt then mail.seenAt = now end
		card.Visible = true
		if toast then toast.Visible = false end
		if now - mail.seenAt > hold then hide() end
	elseif mail.seenAt then
		-- closed the terminal after seeing it: it has been read
		hide()
	else
		if card then card.Visible = false end
		if toast then
			if not mail.toastAt then
				mail.toastAt = now
				mail.pings += 1
				if not mail.sound then pcall(Sfx.play, "NEWS") end
			end
			toast.Visible = true
			if now - mail.toastAt > hold then hide() end
		end
	end
end)

-- ── the phone: buzz, and A ─────────────────────────────────────────
-- A buzz: the handset shakes and lifts a little out of its pocket, with the
-- phone's ping, and stays up over the terminal for `secs`.
local buzzToken = 0
local function buzz(secs: number, soundKey: string?)
	local ph = Phone.get()
	if not ph or not ph.body then return end
	buzzToken += 1
	local mine = buzzToken
	raise("buzz", true)
	if not (soundKey and sfx(soundKey)) then pcall(Sfx.play, "NEWS") end
	local body = ph.body
	task.spawn(function()
		if not ph.open then
			ph.lift = 26
			TweenService:Create(body, Theme.TWEEN.FAST, { Position = ph:_target() }):Play()
		end
		for _ = 1, 2 do
			for i = 1, 8 do
				if buzzToken ~= mine then break end
				body.Rotation = (if i % 2 == 0 then 1 else -1) * 3
				task.wait(0.035)
			end
			body.Rotation = 0
			task.wait(0.25)
		end
		body.Rotation = 0
		task.wait(math.max(secs - 1, 0.5))
		if buzzToken ~= mine then return end
		if not ph.open and ph.lift ~= 0 then
			ph.lift = 0
			TweenService:Create(body, Theme.TWEEN.FAST, { Position = ph:_target() }):Play()
		end
		raise("buzz", false)
	end)
end

local A_TINT = Color3.fromRGB(70, 74, 86)
local aLog = {}   -- probes: the texts A sent this session

local function textFromA(text: string)
	local ph = Phone.get()
	if not ph then return end
	ph:message({ from = "A", text = text, tint = A_TINT, timestamp = os.time() })
	table.insert(aLog, { at = os.clock(), text = text })
	if #aLog > 10 then table.remove(aLog, 1) end
	buzz(6, "TEXT_FROM_A")
end

MarketEvent.OnClientEvent:Connect(function(p)
	if type(p) ~= "table" or p.id ~= "FORTUNE_TEXT_FROM_A" or type(p.tip) ~= "table" then return end
	local tip = p.tip
	local asset = tostring(tip.asset or "?")
	local phase = string.lower(tostring(p.phase or ""))
	if phase == "land" then
		textFromA(("%s is going %s. -A"):format(asset, if tip.up then "UP" else "DOWN"))
	elseif phase == "end" then
		local pct = tonumber(tip.pct) or 0
		local moved = ("%s %s %.1f%%"):format(asset, if pct >= 0 then "UP" else "DOWN", math.abs(pct) * 100)
		if tip.right then
			textFromA(("A WAS RIGHT. %s. A has not been in touch since."):format(moved))
		else
			textFromA(("A WAS WRONG. %s. A has changed their number."):format(moved))
		end
	end
end)

-- ── GRR MONDAYS: the bear's post ───────────────────────────────────
local function faceplate(p: any)
	local ph = Phone.get()
	if not ph then return end
	raise("faceplate", true)
	Faceplate.play(ph, p, function() raise("faceplate", false) end)
end

SetPiece.OnClientEvent:Connect(function(p)
	if type(p) ~= "table" then return end
	if p.kind == "officeBubble" then
		bubble(p.part, p.text)
	elseif p.kind == "replyAll" then
		onMail(p)
	elseif p.kind == "faceplate" then
		faceplate(p)
	elseif p.kind == "clearFx" then
		hide()
		local ph = Phone.get()
		if ph then Faceplate.stop(ph) end
		raise("faceplate", false)
	end
end)

-- probes (dev / tests): what the card says right now
local function labels(ui: any): any
	local out = {}
	if not ui then return out end
	for _, k in ipairs({ "from", "to", "subject", "body", "unread" }) do
		local t = ui[k]
		out[k] = { text = t.Text, textSize = t.TextBounds.Y, bounds = t.TextBounds, box = t.AbsoluteSize, fits = t.TextFits }
	end
	return out
end

local probe = Instance.new("BindableFunction")
probe.Name = "BS_ReplyAllProbe"
probe.OnInvoke = function(cmd: string?)
	-- "open" / "close": the real terminal, for a probe that has no desk
	local term = Terminal.get()
	if cmd == "open" and term then term:setVisible(true) end
	if cmd == "close" and term then term:setVisible(false) end
	if cmd ~= nil then task.wait(0.2) end
	local card, toast = mail.card, mail.toast
	if not card and not toast then return { built = false } end
	return {
		built = card ~= nil,
		visible = card ~= nil and card.Visible,
		size = card and card.AbsoluteSize,
		labels = labels(mail.cardUi),
		terminalOpen = term ~= nil and term:isVisible(),
		toast = toast and {
			visible = toast.Visible, onScreen = toast.Visible and (toast:FindFirstAncestorOfClass("ScreenGui") :: ScreenGui).Enabled,
			pos = toast.AbsolutePosition, size = toast.AbsoluteSize, labels = labels(mail.toastUi),
			displayOrder = (toast:FindFirstAncestorOfClass("ScreenGui") :: ScreenGui).DisplayOrder,
		},
		pings = mail.pings,
		pending = mail.packet ~= nil,
	}
end
probe.Parent = Players.LocalPlayer

-- the phone's side: the bear's post and A's texts, as drawn
local phoneProbe = Instance.new("BindableFunction")
phoneProbe.Name = "BS_OfficePhoneProbe"
phoneProbe.OnInvoke = function()
	local ph = Phone.get()
	if not ph then return { phone = false } end
	local rows = {}
	for i = #ph.msgRows, math.max(#ph.msgRows - 3, 1), -1 do
		local r = ph.msgRows[i]
		local body = r and r:FindFirstChild("Body", true) :: TextLabel?
		if body then
			table.insert(rows, { text = body.Text, size = body.TextSize, fits = body.TextFits, box = body.AbsoluteSize })
		end
	end
	local gui = phoneGui()
	return {
		phone = true,
		open = ph.open, app = ph.app, lift = ph.lift, unreadMessages = ph.unread.MESSAGES,
		peekLine = ph.peekLine and ph.peekLine.Text, peekVisible = ph.peekUnread and ph.peekUnread.Visible,
		peekSize = ph.peekLine and ph.peekLine.TextSize,
		bodyPos = ph.body.AbsolutePosition, bodySize = ph.body.AbsoluteSize,
		displayOrder = gui and gui.DisplayOrder,
		messages = rows,
		aLog = aLog,
		faceplate = Faceplate.state(ph),
	}
end
phoneProbe.Parent = Players.LocalPlayer
