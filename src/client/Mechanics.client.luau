--!strict
--[[
	Mechanics (client) — OCT3 LANE B. Wiring only: the MechanicsEvent remote
	in, four bits of screen out. Every decision is the server's
	(Services/Mechanics); this file asks and draws.

	  GG FRICKING EZ   the SAY IT card, on the real terminal's chart (under
	                   the trade splash), or on the overlay if the terminal is
	                   shut
	  BOSS FIGHT       UI/BossBar, on the overlay above the terminal
	  VERA             UI/Vera, inside the real terminal (its scrim)
	  THE CHEST THUMP  UI/ChantPad: the beat, and the PASS_CHANT emotes
	The banner and the toasts go through the house Alerts on MarketEvent, the
	same as every other event.
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local UI = script.Parent:WaitForChild("UI")
local Theme = require(UI:WaitForChild("Theme"))
local Terminal = require(UI:WaitForChild("Terminal"))
local BossBar = require(UI:WaitForChild("BossBar"))
local Vera = require(UI:WaitForChild("Vera"))
local ChantPad = require(UI:WaitForChild("ChantPad"))
local InputHints = require(UI:WaitForChild("InputHints")) -- S4: touch pads
local HudQueue = require(UI:WaitForChild("HudQueue")) -- ONE HUD (2026-10-15): SAY IT waits its turn off the terminal
local Poses = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("EmotePoses"))
-- 2026-10-04: BOSS FIGHT's music, looped while the bar is up (Config.SOUND_USE
-- .BOSS_MUSIC -> the bank's BOSS_MUSIC slot; silent while its id is 0)
local SoundBank: any = (function()
	local ok, mod = pcall(function()
		return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SoundBank", 5) :: ModuleScript)
	end)
	return if ok and mod then mod else nil
end)()
local bossMusic: Sound? = nil
local function bossMusicOn(on: boolean)
	if not SoundBank then return end
	if on then
		if bossMusic and bossMusic.Parent then return end
		local ok, s = pcall(SoundBank.playUse, "BOSS_MUSIC", nil, { looped = true, exclusive = "BOSS_MUSIC" })
		bossMusic = if ok then s else nil
	elseif bossMusic then
		pcall(SoundBank.stop, bossMusic, 1.0)
		bossMusic = nil
	end
end

local C = Theme.C

local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("MechanicsEvent", 60) :: RemoteEvent?
if not remote then
	warn("[Mechanics] no MechanicsEvent remote — the server module did not load")
	return
end
local ev = remote :: RemoteEvent

local function ask(req: any)
	ev:FireServer(req)
end

-- ── the overlay: above the terminal (20), under nothing ──────────────
local gui = Theme.screenGui("BrokeStreetMechanics", 21)
gui.Parent = player:WaitForChild("PlayerGui")

local boss = BossBar.new(gui)
boss:setAddHandler(function() ask({ kind = "boss_add" }) end)
-- L1a (B2): the bar keeps out from under the house event banner and the
-- LIQUIDATED slam (Alerts, on the overlay below this layer). Both are found
-- by name; if Alerts never builds them the bar just stays home.
task.spawn(function()
	local pg = player:WaitForChild("PlayerGui")
	local overlay = pg:WaitForChild("BrokeStreetOverlay", 60)
	local alerts = overlay and overlay:WaitForChild("Alerts", 30)
	if not alerts then return end
	local objs = {}
	for _, n in ipairs({ "EventBanner", "Slam" }) do
		local o = alerts:WaitForChild(n, 10)
		if o and o:IsA("GuiObject") then table.insert(objs, o) end
	end
	boss:avoid(objs, function()
		local t = Terminal.get()
		return t ~= nil and t:isVisible()
	end)
end)

local pad = ChantPad.new(gui)
pad:setHandlers(function(beat: number)
	ask({ kind = "chant_hit", beat = beat })
end, function(id: string)
	ask({ kind = "emote", id = id })
end)

-- T: thump while the beat is on, otherwise open THE CHANT (if owned)
ContextActionService:BindAction("BrokeStreetChant", function(_, state)
	if state ~= Enum.UserInputState.Begin then return Enum.ContextActionResult.Pass end
	if pad:beatActive() then
		pad:press()
		return Enum.ContextActionResult.Sink
	elseif pad.owned then
		pad:toggle()
		return Enum.ContextActionResult.Sink
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.T, Enum.KeyCode.ButtonL1) -- S4: LB on a pad (UI/InputHints THUMP)

-- ── the real terminal: VERA in its corner, SAY IT on its chart ───────
local term: any = nil
local vera: any = nil
local pendingVera: { any } = {}

local function withTerminal(fn: (any) -> ())
	if term then fn(term) return end
	task.spawn(function()
		local t0 = os.clock()
		while not Terminal.get() and os.clock() - t0 < 60 do task.wait(0.25) end
		term = Terminal.get()
		if term then fn(term) end
	end)
end

withTerminal(function(t)
	vera = Vera.new(t.scrim)
	vera:setHandlers(function(token)
		ask({ kind = "vera_follow", token = token })
	end, function(token)
		ask({ kind = "vera_ignore", token = token })
	end)
	for _, p in ipairs(pendingVera) do
		if p.state == "tip" then vera:tip(p) else vera:say(tostring(p.text or ""), p.mood, p.glitch) end
	end
	table.clear(pendingVera)
end)

-- the SAY IT card
local gg: any = nil
local function buildGG(host: Instance): any
	local card = Theme.goldBox(host, false, 12)
	card.Name = "MECH_SayIt"
	card.AnchorPoint = Vector2.new(0.5, 0)
	card.BackgroundColor3 = C.BG
	card.ZIndex = 40
	local kick = Theme.text(card, "label", Theme.tracked("THE FLOOR IS LISTENING"), C.DIM)
	kick.Position = UDim2.fromScale(0.05, 0.06)
	kick.Size = UDim2.fromScale(0.9, 0.24)
	kick.ZIndex = 41
	Theme.maxSize(kick, 16, 14)
	local btn = Theme.button(card, "primary", "SAY IT", 8)
	btn.Position = UDim2.fromScale(0.05, 0.36)
	btn.Size = UDim2.fromScale(0.9, 0.48)
	btn.ZIndex = 41
	Theme.maxSize(btn, 24, 14)
	local timer = Instance.new("Frame")
	timer.Name = "Timer"
	timer.BorderSizePixel = 0
	timer.BackgroundColor3 = C.ACCENT
	timer.Position = UDim2.fromScale(0.05, 0.9)
	timer.Size = UDim2.fromScale(0.9, 0.04)
	timer.ZIndex = 41
	timer.Parent = card
	return { card = card, btn = btn, timer = timer, kick = kick }
end

local function hideGG()
	if gg then
		gg.card:Destroy()
		gg = nil
	end
end

-- `secs`: how long it has left; `onDone`: said or timed out (the queue's item)
local function drawGG(p: any, secs: number, onDone: (() -> ())?)
	hideGG()
	local onTerminal = term ~= nil and term:isVisible()
	local host: Instance = if onTerminal then term.chart else gui
	local g = buildGG(host)
	if onTerminal then
		-- under the trade splash, on the chart
		g.card.Position = UDim2.fromScale(0.5, 0.775)
		g.card.Size = UDim2.fromScale(0.3, 0.19)
	else
		g.card.Position = UDim2.fromScale(0.5, 0.58)
		g.card.Size = UDim2.fromScale(0.2, 0.12)
	end
	g.token = p.token
	gg = g
	TweenService:Create(g.timer, TweenInfo.new(secs, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(0, 0.04) }):Play()
	local function say()
		if gg ~= g then return end
		ask({ kind = "gg_say", token = g.token })
		hideGG()
		if onDone then onDone() end
	end
	g.btn.MouseButton1Click:Connect(say)
	InputHints.hitPad(g.btn, say) -- S4: the button is ~30 px tall

	task.delay(secs, function()
		if gg == g then
			hideGG()
			if onDone then onDone() end
		end
	end)
end

--[[
	ONE HUD (2026-10-15): SAY IT changes play (a timed choice), so off the
	terminal it is a HudQueue item, CALL priority, for the seconds it has:
	it waits for the DAY card or a call instead of landing on top of them,
	and if its time runs out while it waits it never shows. On the terminal
	(its chart) and on the old desktop HUD it draws at once, as before.
]]
local function showGG(p: any)
	local secs = math.max(tonumber(p.seconds) or 9, 1)
	local onTerminal = term ~= nil and term:isVisible()
	if onTerminal or not HudQueue.active() then
		drawGG(p, secs, nil)
		return
	end
	local deadline = os.clock() + secs
	HudQueue.push({
		key = "gg", pri = HudQueue.PRI.CALL, hold = secs,
		overTerminal = true, -- its layer (21) is over the terminal: no pause if the terminal opens
		show = function(it)
			local left = deadline - os.clock()
			if left < 1 then
				task.defer(HudQueue.done, it)
				return
			end
			drawGG(p, left, function() HudQueue.done(it) end)
		end,
		hide = function() hideGG() end,
	})
end

-- ── the remote ───────────────────────────────────────────────────────
local driving: { [number]: any } = {}

ev.OnClientEvent:Connect(function(p)
	if typeof(p) ~= "table" then return end
	local k = p.kind
	if k == "gg_offer" then
		showGG(p)
	elseif k == "gg_gone" then
		hideGG()
		HudQueue.remove("gg") -- ONE HUD (2026-10-15)
	elseif k == "boss" then
		local st = p.state
		if st == "start" then
			boss:start(p)
			bossMusicOn(true)
		elseif st == "update" then
			boss:update(p)
		elseif st == "won" then
			boss:finish(p, true)
			bossMusicOn(false)
		elseif st == "lost" then
			boss:finish(p, false)
			bossMusicOn(false)
		elseif st == "refused" then
			boss:refused(tostring(p.text or "NO"))
		elseif st == "clear" then
			boss:clear()
			bossMusicOn(false)
		end
	elseif k == "vera" then
		if not vera then
			table.insert(pendingVera, p)
			if #pendingVera > 4 then table.remove(pendingVera, 1) end
		elseif p.state == "tip" then
			vera:tip(p)
		else
			vera:say(tostring(p.text or ""), p.mood, p.glitch == true)
		end
	elseif k == "vera_say" then
		-- P3 (2026-10-04): the ball says who she is, in a real chat bubble
		local part = p.part
		if typeof(part) == "Instance" and part:IsA("BasePart") and type(p.text) == "string" then
			local ok = pcall(function()
				game:GetService("TextChatService"):DisplayBubble(part, p.text)
			end)
			if not ok then
				pcall(function() game:GetService("Chat"):Chat(part, p.text) end)
			end
		end
	elseif k == "chant" then
		if p.state == "start" then
			pad:startBeat(p)
		elseif p.state == "result" then
			pad:result(p)
		end
	elseif k == "emote_drive" then
		-- the server keeps the beat and the sound; every client moves the rig
		-- itself, because a Transform written anywhere else is not seen here
		local model = p.model
		local serial = tonumber(p.serial) or 0
		if p.stop then
			local h = driving[serial]
			if h then h.stop() end
			driving[serial] = nil
		elseif typeof(model) == "Instance" and model:IsA("Model") and typeof(p.id) == "string" then
			for s, h in pairs(driving) do
				if h.model == model or not h.alive then h.stop() driving[s] = nil end
			end
			driving[serial] = Poses.drive(model, p.id, math.clamp(tonumber(p.seconds) or 5, 0.5, 20), { write = true })
		end
	elseif k == "emotes" then
		pad:setEmotes(p.owned == true, p.list)
	elseif k == "clear" then
		for _, h in pairs(driving) do h.stop() end
		table.clear(driving)
		hideGG()
		HudQueue.remove("gg") -- ONE HUD (2026-10-15)
		boss:clear()
		bossMusicOn(false)
		pad:clear()
		if vera then vera:clear() end
	end
end)

-- a pass bought mid-session: ask again what is owned
local pu = ReplicatedStorage:WaitForChild("Remotes"):FindFirstChild("PurchaseUpdate")
if pu and pu:IsA("RemoteEvent") then
	pu.OnClientEvent:Connect(function(p)
		-- M1 (2026-10-05): THE DESK MOVES and THE EXECUTIVE PACKAGE carry emotes too
		if typeof(p) == "table" and (p.kind == "granted" or p.kind == "owned")
			and (p.sku == "PASS_CHANT" or p.sku == "PASS_DESK_MOVES" or p.sku == "BUNDLE_EXECUTIVE")
		then
			ask({ kind = "hello" })
		end
	end)
end

ask({ kind = "hello" })
print("[Mechanics] client ready")
