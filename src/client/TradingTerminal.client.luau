--!strict
--[[
	TradingTerminal — the desk terminal, opened with E at a PC.

	This script is now only plumbing. Every pixel lives in UI/Terminal.luau; what
	remains here is the part that has to know about the world: which remotes
	exist, how candles are rebuilt from the price stream, which ProximityPrompt
	opened us, and which key closes us.

	That split is deliberate. The terminal's visual design will be argued with
	again, and a visual change must not be able to break order submission.

	Interaction notes worth keeping, because all three were bugs:
	  * Closing is bound through ContextActionService at High priority, not a raw
	    InputBegan check. The ProximityPrompt owns E too, so a plain listener
	    fought it and lost, and E-to-close simply did not work.
	  * The prompts are disabled while the terminal is open, so E cannot
	    re-trigger the prompt underneath the UI.
	Candles are rebuilt client-side from the price stream rather than replicated
	as OHLC — that is how Market.luau ships them (one flat price array at
	MARKET_BROADCAST_HZ) and it is far cheaper than sending candles.

	── WHERE THE DATA COMES FROM ──────────────────────────────────────
	UI/MarketStore. The market intake that used to sit in this file — the two
	remote handlers, the prices / opens / candles / working tables, the
	candleClock, and the opens rebase at the bell — was one of four private
	copies of the same logic, and it moved there entire.

	`view` still points at prices / opens / candles / working, and Terminal.luau
	still reads them the same way, because the store's tables are stable objects
	rather than ones it swaps out. What changed underneath is that the desk
	monitors, the wall ticker and the phone are now reading those same tables,
	so a bar closes at one moment for the whole client instead of at two
	different moments on two surfaces.
]]

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Defs = require(Shared.InteractDefs)

local UI = script.Parent:WaitForChild("UI")
local Theme = require(UI:WaitForChild("Theme"))
local Terminal = require(UI:WaitForChild("Terminal"))
local MarketStore = require(UI:WaitForChild("MarketStore"))

local MarketEvent = Remotes.get("MarketEvent")
local TradeRequest = Remotes.get("TradeRequest")
local TradeResult = Remotes.get("TradeResult")
local PhaseChanged = Remotes.get("PhaseChanged")

local player = Players.LocalPlayer

-- TODO(config): PROMPT_SCAN_TIMEOUT — seconds to wait for the map to exist
local PROMPT_SCAN_TIMEOUT = 30

-- ── local view of the world ────────────────────────────────────────
-- Market data is the store's; everything in `view.state` is this file's, fed
-- from the trade and phase remotes below.
local view = {
	state = {
		phase = Config.PHASE.LOBBY,
		day = 0,
		timeLeft = 0,
		quota = 0,
		bank = 0,
		openProfit = 0,
		positions = {},
		tradingLocked = false,
	},
	prices = MarketStore.prices,
	opens = MarketStore.opens,
	candles = MarketStore.candles,
	working = MarketStore.working,
	lastTrade = 0,
}

-- ── ui ─────────────────────────────────────────────────────────────
local gui = Theme.screenGui("TradingTerminal", 20)
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local term = Terminal.new(gui)

local prompts: { ProximityPrompt } = {}
local CLOSE_ACTION = "BrokeStreetCloseTerminal"

--[[
	PC OR FLIP, BY WHERE YOU LOOK (2026-10-11). "Your PC" and FLIP THE DESK
	are both E prompts on the same desk, and ProximityPrompts are
	OnePerButton, so Roblox picked one and it was usually the flip: the
	owner had to look at the ceiling to reach her PC. Now, while both are in
	reach, the camera's pitch decides (InteractDefs.deskPromptFor, knob
	Config.DESK_LOOK_DOWN_DEG): level or up is the PC, looking down at the
	desk top is the flip. When only one is in reach it is left alone, so a
	desk with no PC beside you still flips.

	This file is the ONE writer of both prompts' Enabled (the PC prompts are
	the map's, the flip prompts are Interact.client's BS_Prompt on DSK_Top;
	Interact.client only touches their hold and reach). Enabled is local, so
	this changes what THIS player sees and nobody else's prompts. Seated in
	your chair it is the same rule: the PC unless you look down. While the
	terminal is open both stay off (E closes the terminal; it must not also
	flip the desk on the way out).
]]
local deskGate = { warned = false }
local flipPrompts: { ProximityPrompt } = {}
local flipScanAt = 0

local function flipPromptsNow(): { ProximityPrompt }
	local now = os.clock()
	if now < flipScanAt then return flipPrompts end
	flipScanAt = now + 1   -- desks are few and do not move; once a second is plenty
	local out = {}
	for _, inst in ipairs(CollectionService:GetTagged(Defs.TAG)) do
		if inst:GetAttribute(Defs.ATTR_KIND) == Defs.ID.DESK_FLIP and inst:IsDescendantOf(Workspace) then
			-- the prompt hangs on the named part (DSK_Top), not anywhere in
			-- the station: the station's phone carries a BS_Prompt too
			local named = inst:GetAttribute(Defs.ATTR_PROMPT_PART)
			local anchor = if typeof(named) == "string" then inst:FindFirstChild(named, true) else nil
			local p = anchor and anchor:FindFirstChild("BS_Prompt")
			if p and p:IsA("ProximityPrompt") then table.insert(out, p) end
		end
	end
	flipPrompts = out
	return out
end

local function promptPos(p: ProximityPrompt): Vector3?
	local par = p.Parent
	if not par then return nil end
	if par:IsA("BasePart") then return par.Position end
	if par:IsA("Attachment") then return par.WorldPosition end
	if par:IsA("Model") then return par:GetPivot().Position end
	return nil
end

local function firstInReach(list: { ProximityPrompt }, at: Vector3): ProximityPrompt?
	for _, p in ipairs(list) do
		local pos = promptPos(p)
		-- +1: decide a moment before Roblox would show it, never after
		if pos and (pos - at).Magnitude <= p.MaxActivationDistance + 1 then return p end
	end
	return nil
end

local function applyDeskGate()
	local open = term:isVisible()
	local flips = flipPromptsNow()
	local wantPC, wantFlip = not open, not open
	if not open then
		local char = player.Character
		local root = char and (char.PrimaryPart or char:FindFirstChild("HumanoidRootPart")) :: BasePart?
		local cam = Workspace.CurrentCamera
		local pc = root and firstInReach(prompts, root.Position)
		local flip = root and firstInReach(flips, root.Position)
		-- only a clash on the SAME key needs settling (a PC prompt moved off
		-- E in the place file would not fight the flip at all)
		if cam and pc and flip and pc.KeyboardKeyCode == flip.KeyboardKeyCode then
			local pick = Defs.deskPromptFor(Defs.pitchOf(cam.CFrame.LookVector))
			wantPC, wantFlip = pick == "PC", pick == "FLIP"
		end
	end
	for _, p in ipairs(prompts) do
		if p.Enabled ~= wantPC then p.Enabled = wantPC end
	end
	for _, p in ipairs(flips) do
		if p.Enabled ~= wantFlip then p.Enabled = wantFlip end
	end
end

-- PHONE (2026-10-11): the thumbstick and the jump button go while the
-- terminal is open. MOBILE HUD (2026-10-14): Terminal:setVisible does it
-- now (UI/Terminal's setTouchControls), so every way in hides them.

local function setOpen(v: boolean)
	if term:isVisible() == v then return end
	gui.Enabled = v
	term:setVisible(v)

	-- E belongs to the ProximityPrompt; disable it or it re-fires under the UI
	-- (2026-10-11: through the desk gate, the one writer of Enabled)
	applyDeskGate()

	if v then
		ContextActionService:BindActionAtPriority(CLOSE_ACTION, function(_, st)
			if st == Enum.UserInputState.Begin then
				setOpen(false)
				return Enum.ContextActionResult.Sink
			end
			return Enum.ContextActionResult.Pass
		end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.E, Enum.KeyCode.Escape,
			Enum.KeyCode.ButtonB) -- S4: B closes on a pad
	else
		ContextActionService:UnbindAction(CLOSE_ACTION)
	end
end

term:setCallbacks({
	onOrder = function(assetId: string, side: number, margin: number, leverage: number)
		-- The stepper is already clamped to the bank, but the server is the
		-- authority and will say no if this is wrong. That is the design.
		TradeRequest:FireServer({
			action = "open",
			asset = assetId,
			side = side,
			margin = margin,
			leverage = leverage,
		})
	end,
	onClose = function(id: number)
		TradeRequest:FireServer({ action = "close", id = id })
	end,
	onCloseAll = function()
		TradeRequest:FireServer({ action = "closeAll" })
	end,
	onDismiss = function()
		setOpen(false)
	end,
})

-- ── desk prompts ───────────────────────────────────────────────────
task.spawn(function()
	local map = Workspace:WaitForChild("BrokeStreet_Map", PROMPT_SCAN_TIMEOUT)
	if not map then
		warn("[TradingTerminal] no BrokeStreet_Map — terminal can only be opened by script")
		return
	end
	task.wait(0.6)
	for _, d in ipairs(map:GetDescendants()) do
		if d:IsA("ProximityPrompt") and d.ObjectText == "Your PC" then
			table.insert(prompts, d)
			d.Triggered:Connect(function()
				setOpen(true)
			end)
		end
	end
	print(("[TradingTerminal] hooked %d desk prompts"):format(#prompts))
end)

-- the desk gate runs every frame: a handful of distance checks, and Enabled
-- is only written when it changes. Every frame so the swap follows the
-- camera as you tilt it, not a quarter second behind.
RunService.RenderStepped:Connect(function()
	local ok, err = pcall(applyDeskGate)
	if not ok and not deskGate.warned then
		deskGate.warned = true
		warn("[TradingTerminal] desk gate: " .. tostring(err))
	end
end)

-- ── data ───────────────────────────────────────────────────────────
TradeResult.OnClientEvent:Connect(function(msg)
	if type(msg) ~= "table" then return end

	if msg.kind == "state" then
		if type(msg.state) == "table" then
			for k, v in pairs(msg.state) do
				view.state[k] = v
			end
		end

	elseif msg.kind == "opened" then
		term:setMessage(("OPEN %s %s %s"):format(
			tostring(msg.asset or "?"),
			(tonumber(msg.side) == 1) and "LONG" or "SHORT",
			"x" .. tostring(math.floor(tonumber(msg.leverage) or 1))), false)

	elseif msg.kind == "closed" then
		view.lastTrade = tonumber(msg.net) or 0
		term:splashResult(tonumber(msg.net) or 0, tonumber(msg.pct) or 0, msg.liquidated and true or false)

	elseif msg.kind == "error" then
		term:setMessage(tostring(msg.message or "REJECTED"), true)
	end
end)

PhaseChanged.OnClientEvent:Connect(function(p)
	if type(p) ~= "table" then return end
	local wasTrading = (view.state.phase == Config.PHASE.TRADING)
	for k, v in pairs(p) do
		view.state[k] = v
	end
	-- The rail's % change is "since the bell", which is what the numbers in
	-- reference frame 05 are: a day's move, not an all-time one. The rebase
	-- itself is the store's job, because the wall ticker needs the same
	-- baseline and used to have a different one.
	if p.phase == Config.PHASE.TRADING and not wasTrading then
		view.state.tradingLocked = false
	end
end)

-- An outage locks the order entry. The server already sends `tradingLocked` on
-- every state push and is the authority on whether an order is accepted; this
-- only closes the half-second gap between the banner landing and the next push,
-- so the buttons never invite an order the exchange is going to refuse.
MarketEvent.OnClientEvent:Connect(function(p)
	if type(p) ~= "table" then return end
	if (p.id or p.event) ~= "EXCHANGE_OUTAGE" then return end
	local stage = string.lower(tostring(p.phase or p.stage or p.step or ""))
	if stage == "land" or stage == "hit" or stage == "fire" or stage == "start" then
		view.state.tradingLocked = true
	elseif stage == "end" or stage == "over" or stage == "clear" then
		view.state.tradingLocked = false
	end
end)

-- ── interface scale (L1b, D9) ──────────────────────────────────────
-- The Settings INTERFACE SCALE multiplies the terminal's canvas fit, as it
-- does the Menu's. It arrives with the profile (Save clamps it 0.75–1.5).
local ProfileSync = Remotes.get("ProfileSync")
ProfileSync.OnClientEvent:Connect(function(v)
	if type(v) == "table" and type(v.settings) == "table" and tonumber(v.settings.uiScale) then
		term:setUserScale(tonumber(v.settings.uiScale))
	end
end)

-- ── probe (L1b) ────────────────────────────────────────────────────
-- A Studio probe runs in its own require cache, so Terminal.get() is nil
-- there. This hands it the live terminal: open/close it, lay it out as if
-- the window were a given size, or fake the coffee run's awayUntil.
local probe = Instance.new("BindableFunction")
probe.Name = "BS_TerminalProbe"
probe.OnInvoke = function(cmd: string, a: any, b: any, c: any, d: any)
	if cmd == "open" then setOpen(true)
	elseif cmd == "close" then setOpen(false)
	elseif cmd == "vp" then
		term.userScale = tonumber(c) or 1
		term:debugViewport(a and Vector2.new(a, b) or nil, d)
	elseif cmd == "away" then
		view.state.awayUntil = (tonumber(a) or 0) > 0 and (Workspace:GetServerTimeNow() + a) or 0
		view.state.awayMsg = "YOU ARE GETTING THE COFFEE"
	elseif cmd == "posview" then
		term.posView = a == true
		term:_relayout()
	elseif cmd == "state" then
		for k, v in pairs(a or {}) do view.state[k] = v end
	end
	term._lastDraw = 0
	return { mode = term.mode, scale = term.canvasScale.Scale, posView = term.posView }
end
probe.Parent = gui

-- OCT6 DESK SHOP: the session card's title says what the desk shop bought
-- for today (Services/DeskPerks sets Workspace.BS_DeskPerks). Terminal never
-- writes sessTitle after building it, so this is the only writer.
local function deskPerkTitle()
	local perks = tostring(Workspace:GetAttribute("BS_DeskPerks") or "")
	local title = "NY SESSION"
	if string.find(perks, "COFFEE", 1, true) then
		title = "COFFEE DAY"
	elseif string.find(perks, "SECOND_MONITOR", 1, true) then
		title = "TWO SCREENS"
	end
	pcall(function()
		if term.sessTitle and term.sessTitle.Text ~= title then term.sessTitle.Text = title end
	end)
end
Workspace:GetAttributeChangedSignal("BS_DeskPerks"):Connect(deskPerkTitle)
deskPerkTitle()

-- ── render ─────────────────────────────────────────────────────────
-- Candles accumulate in the store whether or not the terminal is open, so
-- opening it shows history rather than an empty box. Terminal:render throttles
-- itself to the 8–12 Hz the design system asks for, so calling it per frame is
-- safe.
RunService.Heartbeat:Connect(function(dt)
	view.state.marketPhase = MarketStore.marketPhase()

	-- run the clock down between packets so the header does not stutter
	if view.state.phase ~= Config.PHASE.LOBBY then
		view.state.timeLeft = math.max((tonumber(view.state.timeLeft) or 0) - dt, 0)
	end

	term:render(view)
end)

print("[TradingTerminal] ready")
