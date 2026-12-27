--!strict
--[[
	HUD — the always-on client. Wiring only.

	Before this existed, phase and quota lived inside the terminal and on the
	wall board, so walking around the office meant losing track of the clock. In
	a five-minute day that is the single worst thing you can not-know.

	This script owns no pixels. It owns the remote connections and hands the
	payloads to three modules:

	  UI/HUDPanel  the permanent readout, in two clusters — a left rail holding
	               the shared Bank and Heat, and a top-centre bar holding day,
	               beat, clock, phase and quota. The Bank moved off the top bar
	               because dead top-centre is where a number goes when nobody
	               has decided where it belongs, and because the trading
	               terminal owns the right of the screen when it is open, which
	               leaves the left rail as the only free side. Reasoning in
	               full at the top of UI/HUDPanel.
	  UI/Alerts    the moments — events, news, liquidation, the phase cards and
	               the arrest sequence
	  UI/Phone     the feed, which is a real information channel and not set
	               dressing

	Everything below reads its payload defensively. The servers that send these
	are written by other lanes and the shapes will drift; a field going missing
	must make the UI less specific, never make the client throw. Nothing here
	assumes a service has started either — the menu can hold a player in a
	pre-run state for minutes and the HUD has to look deliberate the whole time.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Format = require(Shared:WaitForChild("Format"))
local Names = require(Shared:WaitForChild("Names"))

local UI = script.Parent:WaitForChild("UI")
local Theme = require(UI:WaitForChild("Theme"))
local HUDPanel = require(UI:WaitForChild("HUDPanel"))
local Alerts = require(UI:WaitForChild("Alerts"))
local Phone = require(UI:WaitForChild("Phone"))
local CallCard = require(UI:WaitForChild("CallCard"))
local Sfx = require(UI:WaitForChild("Sfx"))
local MarketStore = require(UI:WaitForChild("MarketStore"))
local DeskShop = require(UI:WaitForChild("DeskShop"))
local HudQueue = require(UI:WaitForChild("HudQueue")) -- MOBILE HUD (2026-10-14): one pop-up at a time on a phone
local HudZones = require(UI:WaitForChild("HudZones")) -- MOBILE HUD (2026-10-14): the probe reads the zones

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- every button in every GUI hovers and clicks, including ones built later
-- (the phone, the terminal, lobby rows)
Sfx.autoAttach(playerGui)

-- Two layers. The readout sits under the Roblox topbar inset so it never
-- collides with it; the alert and phone layer is full-bleed because a slam is
-- supposed to own the screen.
local hudGui = Theme.screenGui("BrokeStreetHUD", 5)
hudGui.IgnoreGuiInset = false
hudGui.Parent = playerGui

local overlayGui = Theme.screenGui("BrokeStreetOverlay", 8)
overlayGui.Parent = playerGui
-- PHONE EDGES (2026-10-12): the alerts and the phone place themselves in true
-- screen px (notch included); on a phone the layer must not inset them again
do
	local Screen = require(UI:WaitForChild("Screen"))
	Screen.screenSpace(overlayGui)
	Screen.onChanged(overlayGui, function() Screen.screenSpace(overlayGui) end)
end

-- REAL DEVICE (2026-10-21): the GAME place has no menu, so the paycheck shows
-- here, 2 s after the run ends, instead of after the teleport back (UI/Payday)
if not require(Shared:WaitForChild("PlaceRole")).isMenu() then
	task.spawn(function()
		local ok, err = pcall(function() require(UI:WaitForChild("Payday")).installStandalone() end)
		if not ok then warn("[HUD] Payday: " .. tostring(err)) end
	end)
end

local hud = HUDPanel.new(hudGui)
local alerts = Alerts.new(overlayGui)
local phone = Phone.new(overlayGui)
-- MOBILE HUD (2026-10-14): flavour on a phone (emails, the PA, the floor's
-- jokes, save status) goes into this phone with a badge, never on screen
HudQueue.setPhone(phone)
-- ONE HUD (2026-10-15): the HUD's toast lane for modules that drew their own (MoneyCard)
HudQueue.setToaster(function(text: string, seconds: number?, colour: Color3?)
	alerts:toast(text, colour or Theme.C.INK, seconds or 3.6)
end)

--[[
	ONE HUD (2026-10-15): with the desk terminal open the HUD steps aside
	(the mock's note): the strip goes, the put-away phone slides down off
	the screen, and the hotbar's gui is switched off; all three come back on
	close. HudQueue.onAside is called by Terminal:setVisible (the desk
	terminal only). The hotbar is Hotbar.client's, so this only switches its
	ScreenGui, keeps it off if Hotbar.client switches it on meanwhile, and on
	close puts it back by Hotbar.client's own rule (its hidden(): menu,
	tutorial, preview).
]]
-- (2026-10-16): the DeskShop is open (set below); the phone stays aside for it too
local shopOpen = false
do
	local hotbarOff = false -- we switched BS_Hotbar off
	local guard: RBXScriptConnection? = nil
	local function hotbarWanted(): boolean
		return not (player:GetAttribute("BS_InMenu") == true
			or player:GetAttribute("BS_Tutorial") == true
			or player:GetAttribute("BS_InPreview") == true)
	end
	local function hotbarAside(aside: boolean)
		local hb = playerGui:FindFirstChild("BS_Hotbar")
		if not (hb and hb:IsA("ScreenGui")) then return end
		local bar = hb :: ScreenGui
		if aside then
			if bar.Enabled then
				bar.Enabled = false
				hotbarOff = true
			end
			if guard then guard:Disconnect() end
			guard = bar:GetPropertyChangedSignal("Enabled"):Connect(function()
				if bar.Enabled then
					hotbarOff = true
					bar.Enabled = false
				end
			end)
		else
			if guard then
				guard:Disconnect()
				guard = nil
			end
			if hotbarOff then bar.Enabled = hotbarWanted() end
			hotbarOff = false
		end
	end
	HudQueue.onAside(function(aside: boolean)
		-- the hotbar first: the phone reads the bar's right edge to place itself
		hotbarAside(aside)
		hud:setAside(aside)
		phone:setAside(aside or shopOpen)
	end)
end

--[[
	The between-days shop. `Config.PHASE_DURATION.SHOP` has been 75 seconds
	since the phase was written and `Alerts` has been announcing THE SHOP IS
	OPEN for just as long, but no client ever drew one — `ShopRequest`,
	`ShopUpdate` and `ShopPurchase` had no consumer anywhere in src/client.
	See UI/DeskShop's header.
]]
local deskShop = DeskShop.new(overlayGui)
-- (2026-10-16): the put-away phone's tab covered the bottom of the shop's
-- panel (21 px at 1393x841). The shop is a full-screen modal, so the phone
-- steps aside while it is open, the way it does for the desk terminal
-- (an open phone is put away), and comes back when it closes.
deskShop.onVisible = function(open: boolean)
	shopOpen = open
	phone:setAside(open or HudQueue.aside())
end

-- ── remotes ────────────────────────────────────────────────────────
local PhaseChanged = Remotes.get("PhaseChanged")
local TradeResult = Remotes.get("TradeResult")
local HeatChanged = Remotes.get("HeatChanged")
local MarketEvent = Remotes.get("MarketEvent")
local NewsPost = Remotes.get("NewsPost")
local ArrestEvent = Remotes.get("ArrestEvent")
local PhoneCall = Remotes.get("PhoneCall")
local PhoneCallReply = Remotes.get("PhoneCallReply")
local ShopUpdate = Remotes.get("ShopUpdate")
local ShopPurchase = Remotes.fn("ShopPurchase")
local TradeRequest = Remotes.get("TradeRequest")

--[[
	Bail. HUDPanel draws the card (who is in the cell, the price, POST BAIL)
	and calls this with the username it is showing. Main routes
	{ action = "bail" } on the trade remote to Heat:bail, which checks the cell,
	the payer and the Bank; a refusal comes back as TradeResult kind="error"
	and is handed to the card below. Success needs no reply of its own: the
	release beat and the Heat snapshot both clear the card.
]]
hud:setBailHandler(function(target)
	hud:noteLocalAction()
	TradeRequest:FireServer({ action = "bail", target = target })
end)

-- the desk-phone card; the server rolls what the choice turns into
--[[
	MOBILE HUD (2026-10-14): on a phone the call is a HudQueue item: it waits
	behind a cut-in and the DAY card, holds the centre slot until tapped or
	MOBILE_HUD.QUEUE.CALL (8) s, and then (or after waiting 20 s) becomes a
	MISSED call in the phone's CALLS app. It is logged when it resolves
	there, not on arrival, so a missed call is one row. Desktop as before.
]]
local callItem: any = nil
local function logCall(p: any, status: string?)
	phone:logCall({ caller = p.caller, lines = p.lines, status = status, timestamp = os.time() })
end
local callCard = CallCard.new(overlayGui, function(id, act)
	PhoneCallReply:FireServer({ id = id, act = act })
	local item = callItem
	if item then
		callItem = nil
		logCall(item.p)
		HudQueue.done(item)
	end
end)
local function onCall(p: any)
	if type(p) ~= "table" then return end
	if p.close then
		callCard:hide()
		local item = callItem
		if item then
			callItem = nil
			logCall(item.p, "missed")
			HudQueue.done(item)
		end
	elseif HudQueue.active() then
		local item: any = nil
		local function missed()
			if callItem == item then
				callItem = nil
				logCall(p, "missed")
			end
		end
		item = HudQueue.push({
			key = "call", pri = HudQueue.PRI.CALL, maxHold = HudQueue.seconds("CALL", 8),
			show = function(it) callCard:show(p, it.endsAt) end,
			hide = function() callCard:hide() end,
			expired = missed,
			stale = missed,
		})
		item.p = p
		callItem = item
	else
		callCard:show(p)
		-- The card is the moment; the phone's CALLS app is the record of it.
		-- Logged on arrival rather than on resolution so a call the player
		-- let time out still appears — that is the one they most want to
		-- look back at.
		phone:logCall({ caller = p.caller, lines = p.lines, timestamp = os.time() })
	end
end
PhoneCall.OnClientEvent:Connect(onCall)

local prevPhase = Config.PHASE.LOBBY

-- Quota-met plays once per day, the moment the Bank crosses the line during
-- trading. Tracked here rather than in HUDPanel so the panel stays a view.
local quotaChimedDay = -1
local function checkQuotaChime()
	local st = hud.state
	local quota = tonumber(st.quota) or 0
	local bank = tonumber(st.bank) or 0
	local day = tonumber(st.day) or 0
	if st.phase == Config.PHASE.TRADING and quota > 0 and bank >= quota and quotaChimedDay ~= day then
		quotaChimedDay = day
		Sfx.play("QUOTA_MET")
	end
end

PhaseChanged.OnClientEvent:Connect(function(p)
	if type(p) ~= "table" then return end
	hud:setState(p)
	-- the phone runs on MARKET time, not the player's clock; it needs the
	-- phase and the seconds left to know where in the day it is
	phone:setClock(p)
	if p.phase == Config.PHASE.SETTLEMENT and p.passed == true and prevPhase ~= Config.PHASE.SETTLEMENT then
		Sfx.play("DAY_WON")
	end
	checkQuotaChime()
	alerts:phase(p, prevPhase)
	deskShop:setPhase(p.phase, p)
	if type(p.phase) == "string" then
		prevPhase = p.phase
	end
end)

TradeResult.OnClientEvent:Connect(function(msg)
	if type(msg) ~= "table" then return end

	if msg.kind == "state" then
		if type(msg.state) == "table" then
			hud:setState(msg.state)
			-- so a player joining mid-day gets the right time of day rather
			-- than sitting on the opening bell until the next phase boundary
			phone:setClock(msg.state)
			-- The state push carries a Heat snapshot. HeatChanged only fires
			-- when Heat MOVES, so without this a player joining a run already
			-- under investigation would see a clean meter until someone did
			-- something shady.
			if type(msg.state.heat) == "table" then
				hud:setHeat(msg.state.heat)
			end
			checkQuotaChime()
		end

	elseif msg.kind == "opened" then
		-- so the next Bank move is attributed to the player, not the room
		hud:noteLocalAction()
		Sfx.play("OPEN_TRADE")

	elseif msg.kind == "closed" then
		hud:noteLocalAction()
		local net = tonumber(msg.net) or 0
		if msg.liquidated then
			Sfx.play("LIQUIDATED")
			Sfx.play("LOSS_L", 0.8)
		else
			-- tier by size against today's quota, so a $2k scalp and a
			-- quota-making trade do not sound the same
			local T = Config.MONEY_SOUND_TIERS
			local frac = math.abs(net) / math.max(tonumber(hud.state.quota) or 0, 20_000)
			if net > 0 then
				if frac < T.S_MAX then Sfx.play("WIN_S")
				elseif frac < T.M_MAX then Sfx.play("WIN_M")
				elseif frac < T.L_MAX then Sfx.play("WIN_L")
				else Sfx.play("WIN_L"); Sfx.play("WIN_XL") end
			else
				if frac < T.S_MAX then Sfx.play("LOSS_S")
				elseif frac < T.M_MAX then Sfx.play("LOSS_M")
				else Sfx.play("LOSS_L") end
			end
		end
		if msg.liquidated then
			alerts:liquidation({
				asset = msg.asset,
				net = tonumber(msg.net) or 0,
				leverage = tonumber(msg.leverage) or 0,
			})
		end

	elseif msg.kind == "error" then
		-- The terminal shows every order refusal on its own message line; the
		-- only one that belongs to the HUD is a bail refusal. Tagged
		-- `action = "bail"` once Main sends it; until then, an untagged error
		-- that lands while a bail click is still waiting is that click's.
		if msg.action == "bail" or (msg.action == nil and hud:bailPending()) then
			hud:bailError(tostring(msg.message or "Bail refused."))
		end
	end
end)

-- Heat is party-wide with personal attribution: { value, max, contributions }.
HeatChanged.OnClientEvent:Connect(function(p)
	hud:setHeat(p)
end)

-- Events fire to everyone at once. That simultaneity is the co-op payoff, so
-- this handler does nothing clever — it draws the moment the packet lands.
MarketEvent.OnClientEvent:Connect(function(p)
	-- one sound per event, when it LANDS (it used to play on the warning, the
	-- landing and the all-clear). Fortune events say whether they are good.
	if type(p) == "table" and string.lower(tostring(p.phase or "")) == "land" then
		if p.id == "BULL_RUBBED" then
			Sfx.play("BULL")
		elseif p.good == true then
			Sfx.play("FORTUNE_GOOD")
		elseif p.good == false then
			Sfx.play("FORTUNE_BAD")
		else
			Sfx.play("MARKET_EVENT")
		end
	end
	alerts:marketEvent(p)
end)

-- The feed. The phone is the archive you can scroll; the toast is the glance
-- you get for free while you are looking at the chart. Neither knows, or is
-- told, whether a post is signal or noise.
NewsPost.OnClientEvent:Connect(function(p)
	phone:post(p)
	Sfx.play("NEWS")
	alerts:news(p)
end)

ArrestEvent.OnClientEvent:Connect(function(p)
	alerts:arrest(p)
	-- The arrest strip says who is back on the floor; it does not say who
	-- paid, and in a game with one wallet that is the part people ask about.
	if type(p) == "table" and p.step == "release" and type(p.bailedBy) == "string"
		and type(p.target) == "string" then
		-- Short on purpose: the toast is one TextScaled line 460 wide, and two
		-- 20-character display names plus a longer sentence would scale it
		-- under 14px. Gold says money; the Bank card's delta chip says whose.
		local paid = tonumber(p.paid)
		local line = if paid
			then ("%s IS OUT. %s PAID %s BAIL."):format(
				Names.upperForUser(p.target), Names.upperForUser(p.bailedBy), Format.money(paid))
			else ("%s IS OUT. %s POSTED BAIL."):format(
				Names.upperForUser(p.target), Names.upperForUser(p.bailedBy))
		alerts:toast(line, Theme.C.ACCENT, 3.6)
	end
end)

-- The phone's MARKET app. It used to connect the two market remotes itself —
-- the fourth private copy of the same intake — and it caught the MarketInit
-- one-shot about as often as anything else did, which is to say rarely. One
-- subscription to the shared store instead; the phone throws the samples away
-- unless somebody is looking at that app.
MarketStore.subscribe(function(kind)
	phone:marketChanged(kind)
end)

-- ── tick ───────────────────────────────────────────────────────────
-- HUDPanel runs the clock down between packets and throttles its own redraw to
-- the 8–12 Hz the design system asks for, so calling it per frame is correct.
--[[
	Shop traffic. `ShopUpdate` is fired to EVERYONE on every purchase, which is
	deliberate on the server's side — four players spend one shared balance and
	the game is better when they can see each other do it. DeskShop turns that
	into the purchase log at the bottom of the panel.
]]
ShopUpdate.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then return end
	deskShop:onShopUpdate(payload)
end)

--[[
	Buying. `ShopPurchase` is a RemoteFunction so a refusal comes straight
	back — the shop phase is 75 seconds and finding out through the next
	broadcast that you could not afford something is too late to do anything
	about it.

	Wrapped in pcall: an InvokeServer that throws (a shutdown mid-call, a
	server-side error) must not take the HUD's whole action path down with it.
]]
deskShop:setBuyHandler(function(itemId)
	task.spawn(function()
		local ok, res = pcall(function()
			-- `item`, not `id`. Shop:handlePurchase reads `req.item` and
			-- `req.action`, and an unknown field means itemId comes out as ""
			-- and the server answers a bare "Rejected." — which looks like a
			-- permissions problem rather than a typo.
			return ShopPurchase:InvokeServer({ action = "buy", item = itemId })
		end)
		if not ok or type(res) ~= "table" then
			alerts:toast("The desk could not reach the shop")
			return
		end
		if res.ok == false and type(res.message) == "string" then
			alerts:toast(res.message)
		end
	end)
end)

-- POST BAIL in the desk shop (L1a, B18): the shop covers the HUD's bail
-- card for the whole SHOP phase, so it draws the same view and clicks
-- through the same path (HUDPanel:postBail -> setBailHandler above).
deskShop:setBailHandler(function()
	hud:postBail()
end)

RunService.Heartbeat:Connect(function(dt)
	hud:tick(dt)
	deskShop:tick(dt)
	if deskShop:isOpen() then
		deskShop:setBail(hud:bailView())
	end
end)

--[[
	MOBILE HUD (2026-10-14): a client probe, for checking the phone layout
	without a server. From a CLIENT execute_luau:
	    local f = game.Players.LocalPlayer:WaitForChild("BS_MobileHudProbe")
	    f:Invoke("zones")   -- HudZones in real px (strip, toast, centre, ...)
	    f:Invoke("queue")   -- what HudQueue shows, what waits, the last events
	    f:Invoke("busy")    -- her busiest moment: DAY + event + email + call
	    f:Invoke("day" | "event" | "call" | "inbox" | "arrest" | "liq" | "quota" | "news")
	    f:Invoke("termOpen" | "termClose" | "toast")  -- ONE HUD (2026-10-15)
	Each fake goes through the same entry point the remote would use.
	Set BS_EmulateViewport (and BS_ForceInput = "touch") first. Studio only.
]]
if game:GetService("RunService"):IsStudio() then
	local probe = Instance.new("BindableFunction")
	probe.Name = "BS_MobileHudProbe"
	local fakes: { [string]: () -> () } = {
		day = function()
			alerts:phase({ phase = Config.PHASE.PREP, day = 2, quota = 90_000, bank = 50_000, timeLeft = 10 }, Config.PHASE.SHOP)
		end,
		event = function()
			alerts:marketEvent({ phase = "land", id = "PROBE_RATES", label = "RATES RUMOUR",
				text = "Rates rumour. Banks -4% for 60 s", blurb = "Open your terminal to trade it.",
				tint = "down", source = "THE MARKET", tier = 2 })
		end,
		call = function()
			onCall({ id = 999, caller = "Kev, desk 4", lines = { "Says it is about the fax machine. It never is." },
				options = { { label = "ANSWER", act = "answer" }, { label = "IGNORE", act = "ignore" } }, seconds = 20 })
		end,
		inbox = function()
			-- what OfficeComedy does with a REPLY ALL email on a phone
			HudQueue.flavour({ from = "INBOX · HR", text = "Re: the fish in the microwave. We know it was someone on this floor." })
		end,
		arrest = function()
			alerts:arrest({ step = "cuff", target = player.Name })
		end,
		liq = function()
			alerts:liquidation({ asset = "ACME", net = -12_000, leverage = 50 })
		end,
		quota = function()
			alerts:quotaWarning("BEHIND QUOTA. $40,000 SHORT")
		end,
		news = function()
			local p = { src = "TheTicker", display = "@TheTicker", text = "Rates rumour moves the board. Banks wobble." }
			phone:post(p)
			alerts:news(p)
		end,
		-- ONE HUD (2026-10-15): the desk terminal opened / closed as the desk
		-- does it (its gui on, Terminal:setVisible), and MoneyCard's toast
		termOpen = function()
			local tg = playerGui:FindFirstChild("TradingTerminal")
			if tg and tg:IsA("ScreenGui") then tg.Enabled = true end
			local t = (require(UI:WaitForChild("Terminal")) :: any).get()
			if t then t:setVisible(true) end
		end,
		termClose = function()
			local t = (require(UI:WaitForChild("Terminal")) :: any).get()
			if t then t:setVisible(false) end
			local tg = playerGui:FindFirstChild("TradingTerminal")
			if tg and tg:IsA("ScreenGui") then tg.Enabled = false end
		end,
		toast = function()
			HudQueue.toast("Paid. You are next.", 4)
		end,
	}
	probe.OnInvoke = function(cmd: string?)
		if cmd == "zones" then return HudZones.describe(overlayGui) end
		if cmd == "queue" then return HudQueue.snapshot() end
		if cmd == "busy" then
			for _, k in ipairs({ "day", "event", "inbox", "call" }) do fakes[k]() end
			return HudQueue.snapshot()
		end
		local f = cmd and fakes[cmd]
		if not f then return "unknown: " .. tostring(cmd) end
		f()
		return HudQueue.snapshot()
	end
	probe.Parent = player
	-- CORNERS (2026-10-18): the UiCorners suite's client half (BS_UiProbe)
	require(UI:WaitForChild("CornerProbe")).start({ phone = phone, deskShop = deskShop, fakes = fakes })
end

print("[HUD] ready — panel, alerts, phone, desk shop")
