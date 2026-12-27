--!strict
--[[
	Main — the single server entry point.

	Services are ModuleScripts required and wired here, in order. They talk to
	each other through references handed over at construction, or through small
	handler functions registered here — never through _G (which does not even
	cross script contexts) and never by reaching into Workspace for each other.

	Every service carries a "WIRED BY MAIN AS:" block in its own header. Those
	blocks are the contract; this file is the only place they are honoured. If
	you add a service, write that block first.

	── Why the order below is what it is ──────────────────────────────────────

	Construction order is forced by real dependencies:

	    market  (none)
	    bank    (none)
	    trade   (bank, market)
	    round   (bank, trade, market)
	    news    (none — emits price impulses through a handler)
	    events  (trade, for "held" scope and for squeezing shorts)
	    heat    (bank, because a seizure is a Bank mutation and C3 says every
	             one of those goes through Bank)
	    shop    (bank, heat)
	    save    (none)
	    party   (round, save)
	    arrest  (none — reads the placed geometry)

	Shop and Heat genuinely need each other: Heat has to know whether the party
	bought an Offshore Account before it seizes anything, and Shop has to add
	Heat when a shady item is bought. That cycle is broken the same way News and
	Events avoid owning Market — with a provider function registered after both
	exist, rather than a sideways require. Nothing in src/server requires a
	sibling service.

	── The two guards on trading ──────────────────────────────────────────────

	An order is refused if the exchange is out (EXCHANGE_OUTAGE) or if the
	player is in a cell. Both are checked HERE rather than inside Trade, because
	Trade's job is margin and PnL and it should not have to know that a police
	procedural is happening. Both are checked on open, close and closeAll — an
	outage you can close through is not an outage, and that panic is the point.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local PlaceRole = require(Shared.PlaceRole)

local Services = script.Parent:WaitForChild("Services")
local Market = require(Services.Market)
local Bank = require(Services.Bank)
local Trade = require(Services.Trade)
local Round = require(Services.Round)
local News = require(Services.News)
local Events = require(Services.Events)
local Heat = require(Services.Heat)
local Fortune = require(Services.Fortune)
local DeskCalls = require(Services.DeskCalls)
local Shop = require(Services.Shop)
local Save = require(Services.Save)
local Party = require(Services.Party)
local ArrestStaging = require(Services.ArrestStaging)
local Wardrobe = require(Services.Wardrobe)
local Purchases = require(Services.Purchases)

-- ── construction ───────────────────────────────────────────────────────
local market = Market.new()
market:warmUp()

local bank = Bank.new(Config.STARTING_BANK)
local trade = Trade.new(Config, bank, market)
local round = Round.new(bank, trade, market)

local news = News.new()
local events = Events.new(trade)
local heat = Heat.new(bank)
local shop = Shop.new(bank, heat)
local save = Save.new({})

--[[
	V8 PAYDAY (2026-10-09): the end-of-run paycheck (Services/Payday). It
	watches the run (closes, arrests, the Heat meter, Retention's counted
	moments) and prices it per player at COLLAPSE / CASHOUT; Save pays the
	sheet. Guarded: without it the old single-formula payout stands.
]]
local payday: any = nil
do
	local ok, err = pcall(function()
		payday = (require(Services:WaitForChild("Payday")) :: any).new({ round = round, heat = heat })
		local origStart = round.startRun
		round.startRun = function(r: any, roster: any, ...: any)
			pcall(function() payday:reset(roster) end)
			return origStart(r, roster, ...)
		end
		trade:onClosed(function(closed) payday:onTradeClosed(closed) end)
		heat:onStep(function(step, data) payday:onArrestStep(step, data) end)
		RunService.Heartbeat:Connect(function(dt) payday:tick(dt) end)
	end)
	if not ok then
		warn("[Main] Payday failed to start: " .. tostring(err))
		payday = nil
	end
end
local paydayRemote = Remotes.get("Payday")
-- hand each roster player their own sheet (the menu shows it)
local function sendPaydays(sheets: any)
	if typeof(sheets) ~= "table" then return end
	for name, sheet in pairs(sheets) do
		local plr = game:GetService("Players"):FindFirstChild(name)
		if plr and plr:IsA("Player") then paydayRemote:FireClient(plr, sheet) end
	end
end
local party = Party.new({ round = round, save = save })
local arrest = ArrestStaging.new()

--[[
	The thing that makes a cosmetic visible. Before this, thirty items could be
	bought, persisted correctly by slot, and changed nothing about how anybody
	looked. Guarded for the same reason Interactables is: a wardrobe that fails
	to load must cost the floor its props, not its market.
]]
local wardrobe = nil
do
	local ok, result = pcall(function() return Wardrobe.new() end)
	if ok then
		wardrobe = result
	else
		warn("[Main] Wardrobe failed to load, continuing undressed: " .. tostring(result))
	end
end

--[[
	The interactables are toys: a money gun, a counting machine, a basketball.
	None of them may touch price, Bank or a trading outcome, which means none of
	them is allowed to take the floor down either. So this one require is
	guarded — if the module is missing or throws on load, the office loses its
	props and keeps its market. Every other service above is load-bearing and
	deliberately unguarded: if Bank fails to load there is no game to protect.
]]
local interactables = nil
do
	local module = Services:FindFirstChild("Interactables")
	if module then
		local ok, result = pcall(function()
			return (require(module) :: any).new({ heat = heat, round = round })
		end)
		if ok then
			interactables = result
		else
			warn("[Main] Interactables failed to load, continuing without props: " .. tostring(result))
		end
	else
		warn("[Main] Services.Interactables not present — no prop interactions this session")
	end
end

-- Fortune events and the bull. Built after Interactables so the bull can be
-- handed to it; see Fortune.luau's header for the wiring contract.
local fortune = Fortune.new({ bank = bank, trade = trade, heat = heat, round = round })
if interactables and (interactables :: any).setBullHandler then
	(interactables :: any):setBullHandler(function(plr: Player)
		return fortune:rubBull(plr.Name)
	end)
end
-- 2026-10-11: a made shot "just provides better luck" (the owner). The hoop
-- decides how many seconds (distance, trading only, per-player decay);
-- Fortune owns the window. Returns the luck left so the stamp can say it.
if interactables and (interactables :: any).setLuckHandler then
	(interactables :: any):setLuckHandler(function(seconds: number): number?
		fortune:addLuck(seconds)
		return fortune:luckLeft()
	end)
end

--[[
	SELL ME THIS PEN and THE COFFEE RUN. Fortune rolls both as
	kind = "cosmetic" and announces them; Interactables puts the pens and the
	tray on the floor on the `land` beat, because what they pay depends on
	WHO pressed the prompt. The three handlers are the only way either event
	touches a number — Interactables still requires no sibling service.

	Held in a plain local, because a statement starting with `(` right after
	a line ending in `)` is the Luau ambiguous-syntax error.
]]
if interactables and (interactables :: any).onFortune then
	local it = interactables :: any
	fortune:onEvent(function(payload)
		it:onFortune(payload)
	end)
	-- the pen's commission and the coffee bonus, attributed per player
	it:setPayoutHandler(function(amount: number, reason: string, who: string)
		bank:credit(amount, reason, who)
	end)
	-- nobody went for the coffee: COFFEE_SPITE, floor-wide, unattributed
	it:setSpiteHandler(function(sourceKey: string)
		heat:add(sourceKey, nil)
	end)
	-- the coffee runner's lockout; Trade enforces it, seconds <= 0 releases
	it:setAwayHandler(function(who: string, seconds: number, message: string)
		trade:sendAway(who, seconds, message)
	end)
end

--[[
	Set pieces: the fortune events that get a body in the room. Guarded for the
	same reason Interactables is — a visitor who fails to spawn must not take
	the market down with them.

	Listeners rather than sibling requires: SetPieces never sees Fortune, News
	or ArrestStaging, it only ever receives their payloads. So the failure mode
	of anything in here is a missing actor, never a missing event.
]]
--[[
	THE CAST. NpcFactory builds every NPC (the SEC agent, the officers, the
	interns, the waiter, the bodyguards, the pitchman...) in one house style —
	the blocky R6 officer the owner signed off on — and installs them as the
	templates in ServerStorage.SetPieces under the names SetPieces, Stunts and
	ArrestStaging already clone. Runtime only; the place's originals are left
	untouched in Edit. Guarded: without it, the old templates are used.
]]
do
	local module = Services:FindFirstChild("NpcFactory")
	if module then
		local ok, err = pcall(function()
			local factory = require(module) :: any
			factory.install()
			--[[
				The tutorial film's cast (UI/TutorialFilm, client side): the
				three interns and the pizza box, copied into
				ReplicatedStorage.SetPieceModels.Tutorial once the factory has
				built them. The client cannot see ServerStorage; the film falls
				back to a lone slip if this never arrives.
			]]
			task.spawn(function()
				local t0 = os.clock()
				while not factory.isDone() and os.clock() - t0 < 90 do task.wait(0.5) end
				local RS = game:GetService("ReplicatedStorage")
				local SS = game:GetService("ServerStorage")
				local models = RS:FindFirstChild("SetPieceModels")
				if not models then
					models = Instance.new("Folder")
					models.Name = "SetPieceModels"
					models.Parent = RS
				end
				local kit = models:FindFirstChild("Tutorial")
				if kit then kit:Destroy() end
				kit = Instance.new("Folder")
				kit.Name = "Tutorial"
				local rigs = SS:FindFirstChild("SetPieces")
				local n = 0
				for _, name in ipairs({ "INT_Intern", "INT_Intern_2", "INT_Intern_3" }) do
					local tpl = rigs and rigs:FindFirstChild(name)
					if tpl then
						local c = tpl:Clone()
						for _, d in ipairs(c:GetDescendants()) do
							if d:IsA("BaseScript") then d:Destroy() end
						end
						c.Parent = kit
						n += 1
					end
				end
				local lib = SS:FindFirstChild("PropLibrary")
				local box = lib and lib:FindFirstChild("PIZ_PizzaBox")
				if box then box:Clone().Parent = kit end
				kit.Parent = models
				print(("[Main] tutorial kit published: %d intern(s)%s"):format(n, if box then " + the pizza" else ""))
			end)
		end)
		if not ok then
			warn("[Main] NpcFactory failed, keeping the place's own rigs: " .. tostring(err))
		end
	end
end

local setPieces = nil
do
	local module = Services:FindFirstChild("SetPieces")
	if module then
		local ok, result = pcall(function()
			return (require(module) :: any).new()
		end)
		if ok then
			-- Held as a plain local as well as on `setPieces`, because a
			-- statement starting with `(` right after a `)` is the Luau
			-- ambiguous-syntax error and these three lines walked straight
			-- into it.
			local sp = result :: any
			setPieces = sp
			fortune:onEvent(function(payload)
				sp:onFortune(payload)
			end)
			news:onPost(function(record)
				sp:onNewsPost(record)
			end)
			-- ArrestStaging owns the lift doors and the ding. The visitors get
			-- the doors, silently, and only while no arrest is running: see
			-- ArrestStaging:borrowDoors.
			sp:setDoorHandler(function(open: boolean)
				return arrest:borrowDoors(open)
			end)
			-- THE WIRE has two outcomes and only SetPieces knows which: the
			-- courier is caught if the SEC agent happens to be on the floor
			-- when she crosses. Fortune asks; SetPieces answers. One way, no
			-- scene state stored in Fortune.
			-- WHAT I LOOKED LIKE WHEN (2026-10-02): today's closes, per
			-- player, so the TV can caption a headshot with the worst one
			if sp.setDayTradesProvider then
				sp:setDayTradesProvider(function()
					return round.dayTrades or {}
				end)
			end
			-- OCT3 LANE C1: OfficeComedy rolls its own (banner-free) events;
			-- it holds them while Fortune is held quiet (the test runner)
			if sp.setOfficeQuietProvider then
				sp:setOfficeQuietProvider(function()
					return (tonumber(fortune.elapsed) or 0) < 0
				end)
			end
			-- OCT3 LANE C2: OfficeDrills rolls its own (banner-free) day too;
			-- held while Fortune is held quiet. Trade lets the fire drill's
			-- carry record that nothing sent the carried player away.
			if sp.setDrillTrade then
				sp:setDrillTrade(trade)
				sp:setDrillQuietProvider(function()
					return (tonumber(fortune.elapsed) or 0) < 0
				end)
			end
			fortune:setCaughtHook(function()
				return sp.scene == "SEC"
			end)
			-- The cone and the sign follow the NEWSPAPER surface, not the banner:
			-- News is the one authority on whether the bathroom is shut, and it
			-- reopens at PREP, which is exactly when the props should go.
			news:onSurfaceChanged(function(name: string, on: boolean)
				if name == "NEWSPAPER" and sp.setBathroomShut then
					sp:setBathroomShut(not on)
				end
			end)
		else
			warn("[Main] SetPieces failed to load, continuing without them: " .. tostring(result))
		end
	end
end

--[[
	Stunts: the once-a-day cosmetics (confetti, the entourage, the lobster
	lunch, the PA). Guarded like SetPieces — a waiter who fails to spawn must
	not take the market down. Providers only; Stunts requires no service.

	The door handler is the same silent `borrowDoors` SetPieces uses (NO DING,
	and an arrest always wins). `sceneBusy` keeps the waiter off the doors
	while a SetPieces visitor is using them, so two scenes never fight over
	one pair. The Bank handler is used by exactly one thing, the waiter's tip.
]]
local stunts: any = nil
do
	local module = Services:FindFirstChild("Stunts")
	if module then
		local ok, result = pcall(function()
			return (require(module) :: any).new()
		end)
		if ok then
			local st = result :: any
			stunts = st
			st:setEquippedProvider(function(plr: Player)
				return save:equippedOf(plr)
			end)
			st:setBankHandler(function(amount: number, reason: string, who: string?)
				return bank:debit(amount, reason, who)
			end)
			st:setQuotaProvider(function()
				return round.quota
			end)
			-- THE SCREENSHOT's small print: the real day, per player
			st:setDayResultsProvider(function()
				local by: { [string]: number } = {}
				for _, t in ipairs(round.dayTrades or {}) do
					if typeof(t.who) == "string" then
						by[t.who] = (by[t.who] or 0) + (tonumber(t.net) or 0)
					end
				end
				return by
			end)
			-- THE FOLLOWERS clap when this goes up
			st:setBalanceProvider(function()
				return bank:balance()
			end)
			st:setDoorHandler(function(open: boolean)
				return arrest:borrowDoors(open)
			end)
			st:setSceneBusyProvider(function()
				return (setPieces ~= nil and (setPieces :: any):doorsBusy())
					or (interactables ~= nil and (interactables :: any).liftBusy ~= nil and (interactables :: any):liftBusy())
			end)
			-- equipping in the shop lights the chip with no extra remote
			save:onChanged(function(plr: Player)
				st:refresh(plr)
			end)
			st:start()
			print("[Main] " .. st:describe())
		else
			warn("[Main] Stunts failed to load, continuing without them: " .. tostring(result))
		end
	else
		warn("[Main] Services.Stunts not present — stunts do nothing this session")
	end
end

--[[
	PRANKS (2026-09-30): the things that happen TO the players — costumes,
	the balloon, the goblin on the bull, the chain for yesterday's worst day.
	Guarded like SetPieces: a costume that fails must not take the market
	down. Providers only; Pranks requires NpcFactory (no service) and nothing
	else. Its Fortune rows are QUIET (Fortune draws no land banner), because
	only Pranks knows whose name goes on it.
]]
local pranks: any = nil
do
	local module = Services:FindFirstChild("Pranks")
	if module then
		local ok, result = pcall(function()
			return (require(module) :: any).new()
		end)
		if ok then
			local pr = result :: any
			pranks = pr
			fortune:onEvent(function(payload)
				pr:onFortune(payload)
			end)
			-- the day's P&L per player, from the closes Round has recorded today
			pr:setDayResultsProvider(function()
				local by: { [string]: number } = {}
				for _, t in ipairs(round.dayTrades or {}) do
					if typeof(t.who) == "string" then
						by[t.who] = (by[t.who] or 0) + (tonumber(t.net) or 0)
					end
				end
				return by
			end)
			if setPieces then
				local spx = setPieces :: any
				pr:setBullSitterHandler(function(dress)
					return spx:bullSitter(dress)
				end)
				-- the trousers victim is SetPieces' to dress; nobody stacks on them
				pr:setBusyProvider(function(name: string)
					local st = spx.trouserState
					return st ~= nil and st.victim == name and not st.undone
				end)
			end
			pr:start()
		else
			warn("[Main] Pranks failed to load, continuing without them: " .. tostring(result))
		end
	end
end

--[[
	SELL ME THIS PEN is a pitchman who comes up in the lift (Interactables
	section 10). He borrows the doors the same silent way SetPieces and
	Stunts do — NO DING, and an arrest always wins because borrowDoors
	refuses during one — and stays off them while a SetPieces visitor or
	the Stunts waiter has them. Here, after both are built, because the busy
	check reads `setPieces` and `stunts`. Held in a plain local: a
	statement opening with `(` after a `)` is the Luau trap.
]]
if interactables and (interactables :: any).setDoorHandler then
	local it = interactables :: any
	it:setDoorHandler(function(open: boolean)
		return arrest:borrowDoors(open)
	end)
	it:setDoorsBusyProvider(function()
		return (setPieces ~= nil and (setPieces :: any):doorsBusy())
			or (stunts ~= nil and (stunts :: any).doorsHeld == true)
	end)
end

--[[
	The colour scenes (the chimp, the band, Gerald's intern, the intern on the
	bull) borrow the lift doors too. They stay off them while the Stunts
	waiter or the pen pitchman holds them. Here, after all three are built.
]]
if setPieces and (setPieces :: any).setDoorsBusyProvider then
	local spd = setPieces :: any
	spd:setDoorsBusyProvider(function()
		return (stunts ~= nil and (stunts :: any).doorsHeld == true)
			or (interactables ~= nil and (interactables :: any).liftBusy ~= nil and (interactables :: any):liftBusy())
	end)
end

-- The desk phone: rings, a shady guy talks, the server rolls the outcome.
local calls = DeskCalls.new({
	bank = bank, round = round, heat = heat, fortune = fortune, interactables = interactables,
	shock = function(assetId: string, fraction: number)
		market:shock(assetId, fraction)
	end,
})
if interactables and (interactables :: any).setAnswerHandler then
	(interactables :: any):setAnswerHandler(function(plr: Player, slot: number)
		return calls:answer(plr, slot)
	end)
end

--[[
	The service table: every constructed service by one short name. Built in
	every server now (it used to live inside the Studio-only block), because
	the dev panel and the test runner need it live too. Holding references is
	harmless; what is REACHABLE from a client is decided by DevPanel's own
	allow-list and nothing else.
]]
local svc: { [string]: any } = {
	fortune = fortune, calls = calls, trade = trade, bank = bank,
	round = round, market = market, heat = heat,
	-- set pieces and news, so a visitor or a broadcast can be staged
	-- without waiting for a real day to roll one:
	--   Invoke("setPieces", "onPhase", "TRADING")
	--   Invoke("fortune", "trigger", "SEC_LOBBY")
	news = news, setPieces = setPieces, events = events,
	-- added 2026-09-28: the desk shop and the wardrobe both need driving
	-- from a probe, and "shop" being absent cost a verification round.
	shop = shop, save = save, wardrobe = wardrobe,
	-- added 2026-09-29: the pen and the coffee run are driven and read
	-- through Interactables (debugTake / eventState)
	interact = interactables,
	-- added 2026-09-29: the four stunts. devFire/devTip stage them with
	-- no DataStore write; the *Report methods return strings to measure.
	stunts = stunts,
	-- added 2026-09-29: matchmaking and the lift, for the dev panel
	party = party, arrest = arrest,
	-- added 2026-09-30: the costumes, the balloon, the goblin (devFire)
	pranks = pranks,
}

-- Studio-only test hook: a BindableFunction in ServerStorage, because the
-- command bar / MCP run in a different Lua VM and cannot see this script's
-- locals or _G. Invoke("fortune", "trigger", "YACHT_BILL") calls
-- fortune:trigger("YACHT_BILL"); Invoke("round", "__get", "phase") reads a
-- field. Never created in a live server.
--
-- Any method call through it marks the current run DEV-TAINTED (see
-- Round:markDevTainted): a run a probe has touched never pays Cash, never
-- writes history and never reaches a leaderboard. That is the fix for probes
-- writing fake runs into the owner's real profile, which happened three
-- times on 2026-09-29 alone.
if RunService:IsStudio() then
	local hook = Instance.new("BindableFunction")
	hook.Name = "BS_Debug"
	hook.OnInvoke = function(target: string, method: string, ...)
		local obj = (svc :: any)[target]
		if not obj then return "no service " .. tostring(target) end
		if method == "__get" then
			local key = ...
			return obj[key]
		end
		local result = table.pack(obj[method](obj, ...))
		round:markDevTainted("BS_Debug " .. tostring(target) .. ":" .. tostring(method))
		return table.unpack(result, 1, result.n)
	end
	hook.Parent = game:GetService("ServerStorage")
end

--[[
	The dev panel and the test runner. Both guarded: developer tooling must
	never be the reason a live server fails to boot.

	The runner lives in ServerScriptService.Server.Dev (ModuleScripts, so
	nothing there runs unless required). DevPanel is the ONLY way a client can
	reach either, and it authorises every request server-side against
	Config.DEV — see DevPanel.luau's header.
]]
local testRunner: any = nil
do
	local devFolder = script.Parent:FindFirstChild("Dev")
	local module = devFolder and devFolder:FindFirstChild("TestRunner")
	if module then
		local ok, result = pcall(function()
			return (require(module) :: any).new(svc)
		end)
		if ok then
			testRunner = result
		else
			warn("[Main] TestRunner failed to load: " .. tostring(result))
		end
	end
end
local devPanel: any = nil
do
	local module = Services:FindFirstChild("DevPanel")
	if module then
		local ok, result = pcall(function()
			return (require(module) :: any).new({ svc = svc, runner = testRunner })
		end)
		if ok then
			devPanel = result
		else
			warn("[Main] DevPanel failed to load, continuing without it: " .. tostring(result))
		end
	end
end
local svcAny = svc :: any
svcAny.devPanel = devPanel
svcAny.tests = testRunner

--[[
	OCT3 LANE A — BODIES: RAGDOLL, THE CRAWL, BULLET TIME, THE SNEEZE
	(Services/Bodies). Guarded: a body that will not go limp must not take
	the market down. Bodies is its own singleton, so other lanes can
	`require(Services.Bodies):ragdoll(player, seconds)` with no wiring; this
	block gives it the interns (SetPieces), the vending machine, the day's
	losses, the liquidation and the bell. LIQUIDATION FACE (Pranks) is
	untouched: it hears the same close on its own listener.
]]
do
	local module = Services:FindFirstChild("Bodies")
	if module then
		local ok, err = pcall(function()
			local bd = (require(module) :: any).new()
			svcAny.bodies = bd
			if setPieces then bd:setStage(setPieces) end
			bd:setDayLossesProvider(function(username: string)
				local out = {}
				for _, t in ipairs(round.dayTrades or {}) do
					local net = tonumber(t.net) or 0
					if t.who == username and net < 0 then table.insert(out, net) end
				end
				return out
			end)
			-- the random rolls stay off while the test runner is measuring
			bd:setQuietProvider(function()
				return testRunner ~= nil and testRunner.isRunning ~= nil and testRunner:isRunning()
			end)
			if interactables and (interactables :: any).setSnackHooks then
				local it = interactables :: any
				it:setSnackHooks(function(plr, snack)
					bd:onVend(plr, snack)
				end, function(plr, attrs)
					bd:onEat(plr, attrs)
				end)
			end
			trade:onClosed(function(closed)
				bd:onTradeClosed(closed)
			end)
			round:addPhaseListener(function(phase, payload)
				bd:onPhase(phase, payload)
			end)
			bd:onPhase(round.phase)
		end)
		if not ok then
			warn("[Main] Bodies failed to load, continuing without them: " .. tostring(err))
		end
	end
end

--[[
	── THE WARDROBE JOINS ─────────────────────────────────────────────
	Registered here rather than required by either side, like every other
	cross-service join in this file. Save must not know what a Wardrobe is.

	`Save:onChanged` fires on every `sync`, which is already the one place
	every profile edit funnels through on its way to the client — so equipping
	something in the shop re-dresses the character with no extra remote and no
	polling.
]]
if wardrobe then
	wardrobe:setEquippedProvider(function(plr)
		return save:equippedOf(plr)
	end)
	save:onChanged(function(plr)
		wardrobe:apply(plr)
	end)
	wardrobe:start()
	print("[Main] " .. wardrobe:describe())
end

-- OCT6 ITEM ART: copy the models the shop / CAREER cards photograph into
-- ReplicatedStorage.BS_ItemArt (the client cannot see ServerStorage).
-- Guarded: a failure costs the cards their photos, nothing else.
do
	local module = Services:FindFirstChild("ItemArt")
	if module then
		task.spawn(function()
			local ok, err = pcall(function()
				local art = require(module) :: any
				art.publish({ wardrobe = wardrobe, interactables = interactables })
			end)
			if not ok then warn("[Main] ItemArt failed, the cards keep their stand-ins: " .. tostring(err)) end
		end)
	end
end

--[[
	── OWNERSHIP, FINALLY WIRED ───────────────────────────────────────
	This hook has been sitting commented out in Interactables' header since
	the toys were built, calling a `Save:ownsCosmetic` that did not exist. It
	does now.

	`Config.ENFORCE_COSMETIC_OWNERSHIP` is FALSE by default and that is
	deliberate — Andrew's call, 2026-09-27: build the plumbing, leave the
	switch off until real gamepasses exist, so nothing a playtester can reach
	gets worse. Flipping it is one line and the whole path is exercised.
]]
-- The oversized cheque prints the holder's own best bank on itself. Nothing
-- else reads this, and if it is not wired the cheque prints $0.
if interactables then
	interactables:setStatsProvider(function(plr)
		local p = save:get(plr)
		return p and p.stats or nil
	end)
end

--[[
	── ROBUX (2026-10-02) ─────────────────────────────────────────────
	Purchases owns ProcessReceipt and pass ownership; what each row GIVES is
	decided here, through providers, so Purchases requires no sibling and
	Save and Interactables never learn that Robux exists. Every id in
	Config.ROBUX is 0 today, so all of this is inert until real ids land.
]]
local purchases = Purchases.new({ save = save })
svc.purchases = purchases

-- BUNDLE_SIGNING_BONUS (and any future pass with `contents`): unlock those
-- Cash cosmetics outright. Runs on every join and after every purchase;
-- Save:grantCosmetics skips what is already owned.
purchases:setPassHandler(function(plr, sku, _row)
	save:grantCosmetics(plr, purchases:passCosmetics(sku), "pass " .. sku)
end)

purchases:setProductHandler("PROD_SNACK", function(plr, _receipt, _row)
	if not interactables then return false end
	return interactables:giveSnack(plr, purchases:snackFor(plr))
end)

purchases:setProductHandler("PROD_ROUND", function(plr, _receipt, _row)
	if not interactables then return false end
	interactables:giveRound(plr)
	-- the banner says who bought it: the PA banner Stunts already draws
	local display = string.upper(plr.DisplayName ~= "" and plr.DisplayName or plr.Name)
	Remotes.get("StuntEvent"):FireAllClients({
		kind = "banner", kicker = "A ROUND FOR THE FLOOR",
		by = "BOUGHT BY " .. display,
		text = "Everyone on the floor has a bottle of cider.",   -- THE RESKIN (2026-10-11): say it is cider
		who = plr.Name, display = display, hold = 6,
	})
	return true
end)
purchases:start()
print("[Main] " .. purchases:describe())

--[[
	The §4 switch. Config.cosmeticOwnershipEnforced() is true when
	ENFORCE_COSMETIC_OWNERSHIP is true OR every gamepass has a real id — so
	it turns itself on the day real passes exist, and is off today. The check
	is the proposal's shape: Cash tier OR Robux tier.
]]
if interactables and Config.cosmeticOwnershipEnforced() then
	interactables:setOwnershipCheck(function(plr, cosmeticId)
		return save:ownsCosmetic(plr, cosmeticId) or purchases:passOwnsCosmetic(plr, cosmeticId)
	end)
	print("[Main] cosmetic ownership ENFORCED — tools are earned")
	-- 2026-10-06: a tool bought (Cash shop) or granted (a pass's contents)
	-- arrives at once. Only NEW ownership gives: an eaten snack or a thrown
	-- bottle is not handed back on the next sync.
	local ownedTools: { [number]: { [string]: boolean } } = {}
	local function toolIdsOwned(plr): { [string]: boolean }
		local set = {}
		local p = save:get(plr)
		for _, c in ipairs(Config.COSMETICS or {}) do
			if c.kind == "tool" and p and p.cosmetics and p.cosmetics[c.id] then set[c.id] = true end
		end
		return set
	end
	save:onChanged(function(plr: Player)
		local now = toolIdsOwned(plr)
		local before = ownedTools[plr.UserId]
		ownedTools[plr.UserId] = now
		if not before then
			--[[
				FAULT HUNT 2026-10-11: "the spawn kit handles it" only when the
				profile had loaded BEFORE the kit ran (CharacterAdded + 0.4 s).
				Characters spawn on join, and a load takes at least one
				DataStore round trip (much longer while a lock is waited out),
				so the kit often ran on "owns nothing" and this first sync then
				gave nothing either: an empty hotbar until the next respawn.
				Run the kit again now; it skips anything already carried.
			]]
			if plr.Character and next(now) ~= nil then
				task.defer(function()
					if plr.Parent and plr.Character then
						pcall(function() interactables:_giveTools(plr) end)
					end
				end)
			end
			return
		end
		for id in pairs(now) do
			if not before[id] then
				pcall(function() interactables:giveOwnedTool(plr, id) end)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(plr) ownedTools[plr.UserId] = nil end)
else
	print("[Main] cosmetic ownership not enforced (no real gamepass ids yet) — everybody owns everything")
end

--[[
	L3a (2026-10-04) — Services/Passes: what PASS_WARDROBE, PASS_GOLD_FLEX,
	PASS_LOADOUT and PASS_FLOOR_BOSS give (the Robux suits worn, the gold
	gun and the face on the notes, the loadouts' gate, the corner desk and
	its filtered nameplate). Guarded: if it fails, nothing Robux-only is
	worn or saved (Save's hooks stay unset, which answers no) and the rest
	of the floor is untouched.
]]
do
	local module = Services:FindFirstChild("Passes")
	if module then
		local ok, err = pcall(function()
			-- M1 (2026-10-05): + interactables, so Gold Flex can lend the money gun
			local passes = (require(module) :: any).new({ purchases = purchases, save = save, wardrobe = wardrobe,
				interactables = interactables })
			svc.passes = passes
			passes:start()
			if devPanel then passes:registerDevActions(devPanel) end
			print("[Main] " .. passes:describe())
		end)
		if not ok then
			warn("[Main] Passes failed to load, continuing without the four passes: " .. tostring(err))
		end
	end
end

-- GOLF v2 (2026-10-21): THE BACK NINE's looks (Cash skins equipped through
-- Save, PASS_COURSE through Purchases; paint only, the sim never reads them),
-- and the intermission activities hear every phase (IntermissionActivities)
do
	local golf = interactables and (interactables :: any).golf
	if golf and golf.setLooks then
		golf:setLooks({
			equipped = function(plr) return save:equippedOf(plr) end,
			ownsPass = function(plr, sku) return purchases:ownsPassCached(plr, sku) end,
		})
		save:onChanged(function(plr)
			pcall(function() golf:refreshLooks(plr) end)
		end)
	end
	local okA, Activities = pcall(function() return require(Shared:WaitForChild("IntermissionActivities", 5) :: ModuleScript) :: any end)
	if okA and Activities then
		round:addPhaseListener(function(phase, payload) Activities.notify(phase, payload) end)
	end
end

-- PAPER TOSS (2026-10-22): the second intermission sport (Services/PaperToss;
-- docs/PAPER_TOSS_2026-10-22.md). It registers its TOSS row with
-- IntermissionActivities (the notify above opens and closes it); Interactables
-- routes kind TOSS to `interactables.toss`. Guarded: a failure leaves golf and
-- every toy as they were.
do
	local module = Services:FindFirstChild("PaperToss")
	if module and interactables then
		local ok, err = pcall(function()
			local toss = (require(module) :: any).new({ interactables = interactables, round = round })
			toss:setLooks({ equipped = function(plr) return save:equippedOf(plr) end })
			;(interactables :: any).toss = toss
			svc.paperToss = toss
			print(toss:describe())
		end)
		if not ok then
			warn("[Main] PaperToss failed to load, continuing without it: " .. tostring(err))
		end
	end
end

-- ── break the Shop <-> Heat cycle, and keep price impulses one-way ──────
heat:setInventoryProvider(function(itemId)
	return shop:has(itemId)
end)

--[[
	THE SHADY TICKERS. Holding one earns Heat per second, scaled by how much
	of the Bank is in the position — sitting on it is the crime, not buying it.

	A provider, for the same reason every other cross-service link here is one:
	Heat must not know what a position is and Trade must not know what Heat is.
	Heat calls this once a second, and only while the market is open.
]]
heat:setExposureProvider(function()
	return trade:shadyHeatRate()
end)

--[[
	THE ENDINGS. Round decides which card a run ends on, and one of them — the
	FBI boat — depends on how hot the firm was when it went under. Round must
	not know what Heat is, so it asks through this, once per ending, before
	the terminal phase wakes the listeners (which are allowed to change Heat).
]]
round:setHeatProvider(function()
	return heat:get()
end)

shop:setPeekProvider(function()
	return news:peekNext()
end)

-- Pump kit / spoofing bot / boiler room ride the Events pipeline, so a bought
-- candle looks exactly like a natural one and the party can argue about who
-- paid for it.
shop:setManipulator(function(assetId, fraction, duration, recover, label)
	return events:manipulate(assetId, fraction, duration, recover, label)
end)

-- Market:shock() already multiplies by the asset's newsSensitivity, which is
-- the scaling DESIGN.md §5 asks for. BNN lurching harder than GOLD on the same
-- headline is character, not a bug.
news:setShockHandler(function(assetId, fraction)
	market:shock(assetId, fraction)
end)
events:setShockHandler(function(assetId, fraction)
	market:shock(assetId, fraction)
end)
-- TEXT FROM A (2026-10-02): A's tip comes true, or does not, through here
fortune:setShockHandler(function(assetId, fraction)
	market:shock(assetId, fraction)
end)

if interactables and (interactables :: any).setHeadlineProvider then
	-- The toilet newspaper reads the real feed. That is the whole joke: you can
	-- genuinely trade off the loo, and somebody will.
	-- B13 (2026-10-04): honour the count the paper asks for (it asks for 9,
	-- three pages of three; this used to hand back 3 and pages 2-3 were dashes)
	(interactables :: any):setHeadlineProvider(function(count)
		return news:recentHeadlines(tonumber(count) or Config.INTERACT.NEWSPAPER.HEADLINES_SHOWN)
	end)
end
-- THE BATHROOM shuts the toilet newspaper for the rest of the day. Fortune
-- asks; News owns the surface and puts it back at the next PREP on its own.
fortune:setSurfaceHandler(function(name: string, on: boolean)
	news:setSurfaceEnabled(name, on)
end)
if interactables and (interactables :: any).setHeatHandler then
	-- Shredding evidence genuinely helps, a little.
	(interactables :: any):setHeatHandler(function(amount, who)
		heat:reduce(amount, "Shredded documents", who)
	end)
end

-- ── phase fan-out ──────────────────────────────────────────────────────
-- Round is the only authority on phase (C4). Everything that cares subscribes;
-- nothing else is allowed to decide what phase it is.
round:addPhaseListener(function(phase, payload)
	--[[
		The market needs the difficulty, and not just for volatility: difficulty
		now decides how HONEST the chart is — how firmly price holds to its
		pattern, how often a formation betrays you partway through, and how
		tightly every asset moves together (DESIGN.md §4).

		Set on every PREP rather than once at run start, because that is the
		beat where the day's patterns are rolled, and because it costs nothing
		to be certain. Guarded so this file does not break if the market module
		is rolled back to one without the method.
	]]
	if phase == Config.PHASE.PREP and (market :: any).setDifficulty then
		(market :: any):setDifficulty(round.difficulty)
	end

	news:onPhase(phase, payload)
	events:onPhase(phase, payload)
	heat:onPhase(phase, payload)
	fortune:onPhase(phase, payload)
	calls:onPhase(phase, payload)
	shop:onPhase(phase, payload)
	if interactables and (interactables :: any).onPhase then
		(interactables :: any):onPhase(phase, payload)
	end
	if setPieces then
		(setPieces :: any):onPhase(phase, payload)
	end
	-- the bell tears the stunts down; the next TRADING re-arms everybody
	if stunts then
		stunts:onPhase(phase, payload)
	end
	-- the bell takes every costume off; the next opening bell puts the chain on
	if pranks then
		pranks:onPhase(phase, payload)
	end

	--[[
		A run has TWO endings now, and both pay.

		COLLAPSE: a quota beat you. Persistent Cash is still awarded on the way
		out, so a losing run leaves you with something (DESIGN.md §3).
		CASHOUT: you passed the last day. Same payout path, better rate — Save
		reads `survived` and applies Config.RUN.SURVIVED_MULT.

		Overflow and daysSurvived both come from the summary Round built rather
		than being recomputed here. They differ between the two endings (a
		collapse survived day-1, a cash-out survived all of them) and having one
		place decide that is the difference between a correct payout and a
		payout that is quietly short by a day on every winning run.
	]]
	-- GAME place: the run is over and the card has had its time (Round drops
	-- to LOBBY after DEBRIEF / the cash-out card). Everyone goes back to the
	-- menu. Not on an abort (stopRun, dev tools): that is not the end of a run.
	if phase == Config.PHASE.LOBBY and PlaceRole.isGame() and not (payload and payload.aborted) then
		task.delay(Config.PARTY.RETURN_HOLD or 4, function()
			if not round.running then
				party:returnToMenu(nil, "run over")
			end
		end)
	end

	if (phase == Config.PHASE.COLLAPSE or phase == Config.PHASE.CASHOUT) and round.devTainted then
		-- A dev tool touched this run (Round:markDevTainted). It does not count.
		print(("[Main] run ended DEV-TAINTED (%s) — no Cash, no history, no leaderboard")
			:format(tostring(round.devTaintReason)))
		-- V8 PAYDAY: still priced and shown, marked NOT PAID (a playtest sees it)
		if payday then
			local ok, sheets = pcall(function() return payday:issue(round:runSummary(), false) end)
			if ok then sendPaydays(sheets) end
		end
		party:runEnded()
	elseif phase == Config.PHASE.COLLAPSE or phase == Config.PHASE.CASHOUT then
		local summary = round:runSummary()
		local sheets = nil
		if payday then
			local ok, res = pcall(function() return payday:issue(summary, true) end)
			if ok then sheets = res else warn("[Main] Payday: " .. tostring(res)) end
		end
		save:awardRunToAll({
			paydays = sheets, -- V8 PAYDAY: each player's sheet is their payout
			survived = phase == Config.PHASE.CASHOUT,
			daysSurvived = (summary and summary.daysSurvived) or payload.daysSurvived or 0,
			overflow = (summary and summary.overflow) or 0,
			difficultyId = round.difficulty.id,
			finalBank = bank:balance(),
			-- S1 (2026-10-05): pay and rank the run's roster, not the server
			roster = round.roster,
			partySize = if typeof(round.roster) == "table" and #round.roster > 0 then #round.roster else nil,
		})
		sendPaydays(sheets)
		party:runEnded()
	end
end)

-- The room reacts to an arrest on the same beat the UI does.
heat:onStep(function(step, payload)
	arrest:handleStep(step, payload)
end)

--[[
	THE HEAT LADDER (merge2/heat.md). The room polls Heat for how many officers
	should be walking the floor (patrolState is already zero outside TRADING,
	so the bell clears them), and Heat waits on the room at the ding, cuff and
	jail beats so the walk and the escort are actually seen. Both are
	providers: neither service requires the other.
]]
arrest:setPatrolProvider(function()
	return heat:patrolState()
end)
heat:setArrestPacer(function(step: string, target: string)
	return arrest:readyFor(step, target)
end)

--[[
	Starting a run. There are exactly two ways in, and they are wired to the
	same function on purpose.

	  onLocalLaunch  the party pressed START in a server that cannot teleport —
	                 Studio, or any time the GAME place is unpublished. The run
	                 begins right here. See docs/PUBLISH_SECOND_PLACE.md.
	  onArrival      this server IS the reserved one and a teleported party has
	                 just landed, carrying its difficulty and roster.

	The second is completely inert until the second place exists, which is
	exactly why it is easy to leave out — and leaving it out means that on the
	day the place is published, players teleport in and nobody's run ever
	starts. Wiring both to one function is what stops the single-place build and
	the two-place build from drifting apart.

	The first argument is an array of NAMES (Party resolves its roster of
	{userId, name} down for us), which is what Round wants.
]]
local function beginRun(names, difficultyId)
	if not round.running then
		round:startRun(names, difficultyId)
	end
end

party:onLocalLaunch(beginRun)
party:onArrival(beginRun)

-- ── remotes ────────────────────────────────────────────────────────────
local TradeRequest = Remotes.get("TradeRequest")
local TradeResult = Remotes.get("TradeResult")

local function stateFor(p: Player)
	local s = round:snapshot()
	s.positions = trade:snapshotFor(p.Name)
	s.openProfit = math.floor(trade:openProfit())
	s.heat = heat:snapshot()
	s.jailed = heat:isJailed(p.Name)
	s.tradingLocked = events:isTradingLocked()
	-- L1b (B17): the coffee runner's terminal greys out. awayUntil is
	-- in workspace server time (the client compares GetServerTimeNow);
	-- 0 when at the desk — always sent, because the client merges keys
	local away = trade:awayMessage(p.Name) and (trade :: any).away[p.Name]
	s.awayUntil = away and (workspace:GetServerTimeNow() + math.max(away.untilAt - os.clock(), 0)) or 0
	s.awayMsg = away and away.message or ""
	return s
end
-- L1b: the Terminal suite reads the exact state a player is sent
svc.stateFor = stateFor

local function pushState(plr: Player?)
	if plr then
		TradeResult:FireClient(plr, { kind = "state", state = stateFor(plr) })
	else
		for _, p in ipairs(Players:GetPlayers()) do
			TradeResult:FireClient(p, { kind = "state", state = stateFor(p) })
		end
	end
end

--[[
	Can this player send an order at all? Returns a deadpan reason if not
	(DESIGN_SYSTEM §8 — the game takes itself completely seriously).
]]
local function orderBlocked(plr: Player): string?
	if events:isTradingLocked() then
		return events:lockMessage()
	end
	if fortune:isTradingLocked() then
		return fortune:lockMessage()
	end
	-- The coffee run: the volunteer is not at their desk. Trade:openPosition
	-- refuses them on its own; this is what refuses close and closeAll.
	-- Liquidations never pass through here, on purpose.
	local away = trade:awayMessage(plr.Name)
	if away then
		return away
	end
	if heat:isJailed(plr.Name) then
		return heat:jailMessage(plr.Name)
	end
	return nil
end

-- S1 (2026-10-05): the shared remote guard (rate limit + value checks).
local RemoteGuard = require(Services.RemoteGuard)

TradeRequest.OnServerEvent:Connect(RemoteGuard.expose("TradeRequest", function(plr, req) -- S1: exposed for RemoteFuzz
	if typeof(req) ~= "table" then return end
	if not RemoteGuard.allow(plr, "TradeRequest") then return end -- S1: ~8/s
	if typeof(req.action) ~= "string" or #req.action > 16 then return end
	local who = plr.Name

	if req.action == "open" then
		if not round:isTrading() then
			TradeResult:FireClient(plr, { kind = "error", message = "Market is closed" })
			return
		end
		local blocked = orderBlocked(plr)
		if blocked then
			TradeResult:FireClient(plr, { kind = "error", message = blocked })
			return
		end

		-- validate everything server-side; the client is never trusted
		-- S1 (2026-10-05): finite, in range, right type — a 0/0 margin used to
		-- pass every `<= 0` check below and turn the shared Bank into NaN.
		local assetId = RemoteGuard.str(req.asset, 24)
		local side = RemoteGuard.int(tonumber(req.side), -1, 1)
		local marginN = RemoteGuard.num(tonumber(req.margin), 1, 1e9)
		local levN = RemoteGuard.num(tonumber(req.leverage), 1, 1000)
		if not assetId or not side or not marginN or not levN then
			TradeResult:FireClient(plr, { kind = "error", message = "rejected" })
			return
		end
		local margin = math.floor(marginN)
		local lev = math.floor(levN)

		local pos, err = trade:openPosition(who, assetId, side, margin, lev)
		if not pos then
			TradeResult:FireClient(plr, { kind = "error", message = err or "rejected" })
		else
			TradeResult:FireClient(plr, {
				kind = "opened",
				id = pos.id, asset = pos.assetId, side = pos.side,
				margin = pos.margin, leverage = pos.leverage, entry = pos.entry,
			})
			pushState()
		end

	elseif req.action == "close" then
		local blocked = orderBlocked(plr)
		if blocked then
			TradeResult:FireClient(plr, { kind = "error", message = blocked })
			return
		end
		local id = RemoteGuard.int(tonumber(req.id), 1, 1e9) -- S1
		if not id then return end
		local p = trade.open[id]
		if not p or p.openedBy ~= who then
			TradeResult:FireClient(plr, { kind = "error", message = "Not your position" })
			return
		end
		local closed = trade:closePosition(id)
		if closed then
			TradeResult:FireClient(plr, {
				kind = "closed",
				asset = closed.position.assetId,
				net = math.floor(closed.net),
				pct = closed.pctOnMargin,
				liquidated = closed.liquidated,
			})
			pushState()
		end

	elseif req.action == "closeAll" then
		local blocked = orderBlocked(plr)
		if blocked then
			TradeResult:FireClient(plr, { kind = "error", message = blocked })
			return
		end
		-- S1 (2026-10-05): only tell everybody when something actually closed
		if trade:closeAllFor(who) > 0 then pushState() end

	elseif req.action == "bail" then
		-- Bailing a teammate out is a party decision spent from the shared Bank
		-- (DESIGN.md Q-C). Heat validates affordability and who is actually in.
		-- `target` is the username the HUD's bail card is showing; Heat checks
		-- it is really in the cell, so a stale or forged name is just refused.
		local target = if typeof(req.target) == "string" and #req.target > 0 and #req.target <= 40
			then req.target else nil
		local ok, err = heat:bail(who, target)
		if not ok then
			-- tagged so the HUD can tell a bail refusal from an order refusal
			TradeResult:FireClient(plr, { kind = "error", action = "bail", message = err or "Cannot post bail" })
			pushState(plr) -- S1 (2026-10-05): a refusal refreshes only the asker
		else
			pushState()
		end
	end
	-- NOTE: "startRun" is deliberately NOT handled here any more. Starting a run
	-- is Party's job, through the lobby, so that a client cannot start one by
	-- firing a remote and so the roster and difficulty come from one place.
end))

-- S1 (2026-10-05): both shop remotes go through RemoteGuard (rate + pcall)
Remotes.fn("ShopPurchase").OnServerInvoke = RemoteGuard.wrapInvoke("ShopPurchase", function(plr, req)
	return shop:handlePurchase(plr, req)
end, { ok = false, message = "Slow down." })
Remotes.get("ShopRequest").OnServerEvent:Connect(RemoteGuard.wrap("ShopRequest", function(plr, req)
	shop:handleRequest(plr, req)
end))

-- ── cross-service reactions ────────────────────────────────────────────
-- Liquidation is checked on the market's own cadence, not per frame.
market:onTick(function()
	local n = trade:checkLiquidations()
	if n > 0 then pushState() end
end)

-- Every close feeds the day's record, so DEBRIEF can name the best and worst
-- trade and say whose fault the afternoon was.
trade:onClosed(function(closed)
	round:recordTrade(closed)
end)
-- LIQUIDATION FACE: a liquidation puts it on, the next profitable close takes it off
if pranks then
	local pr = pranks
	trade:onClosed(function(closed)
		pr:onTradeClosed(closed)
	end)
end

--[[
	OCT3 LANE B — Services/Mechanics: GG FRICKING EZ, BOSS FIGHT, IT'S ME
	IT'S VERA, THE CHEST THUMP and the PASS_CHANT emotes. Guarded: if it
	fails to load, the floor keeps its market and every other lane's events.
	Here, after orderBlocked and pushState exist, because a followed VERA tip
	and ADD MARGIN pass the same gates as an order from the terminal.
]]
do
	local module = Services:FindFirstChild("Mechanics")
	if module then
		local ok, err = pcall(function()
			local mech = (require(module) :: any).new({
				trade = trade, bank = bank, round = round, fortune = fortune,
				purchases = purchases, setPieces = setPieces,
			})
			mech:setShockHandler(function(assetId: string, fraction: number)
				market:shock(assetId, fraction)
			end)
			mech:setOrderGate(function(plr: Player)
				return orderBlocked(plr)
			end)
			mech:setStatePusher(function(plr: Player?)
				pushState(plr)
			end)
			round:addPhaseListener(function(phase, payload)
				mech:onPhase(phase, payload)
			end)
			fortune:onEvent(function(payload)
				mech:onFortune(payload)
			end)
			trade:onClosed(function(closed)
				mech:onTradeClosed(closed)
			end)
			svc.mechanics = mech
			if devPanel then mech:registerDevActions(devPanel) end
			mech:start()
		end)
		if not ok then
			warn("[Main] Mechanics failed to load, continuing without it: " .. tostring(err))
		end
	end
end

--[[
	MEME TRADES (2026-10-15) — Services/MemeTrades: DIAMOND HANDS and BUY THE
	DIP, the bodies of two quiet Fortune rows. Guarded: if it fails, the rows
	land as plain Fortune beats and nothing moves.
]]
do
	local module = Services:FindFirstChild("MemeTrades")
	if module then
		local ok, err = pcall(function()
			local mt = (require(module) :: any).new({
				trade = trade, bank = bank, round = round, fortune = fortune, setPieces = setPieces,
			})
			mt:setShockHandler(function(assetId: string, fraction: number)
				market:shock(assetId, fraction)
			end)
			round:addPhaseListener(function(phase, payload)
				mt:onPhase(phase, payload)
			end)
			fortune:onEvent(function(payload)
				mt:onFortune(payload)
			end)
			trade:onClosed(function(closed)
				mt:onTradeClosed(closed)
			end)
			svc.memeTrades = mt
			if devPanel then mt:registerDevActions(devPanel) end
			mt:start()
		end)
		if not ok then
			warn("[Main] MemeTrades failed to load, continuing without it: " .. tostring(err))
		end
	end
end

--[[
	OFFICE GAMES (2026-10-15) — Services/OfficeGames: THE JELLY, THE SHAKE,
	THE CORNER and THE BRIEFCASE (docs/OFFICE_GAMES_2026-10-15.md). Here,
	after the desk phone's answer handler is set (it wraps it) and after
	Bodies (the tip's ragdoll). Guarded: if it fails, the rows land as plain
	quiet Fortune beats, the vending machine and the phones work as before.
]]
do
	local module = Services:FindFirstChild("OfficeGames")
	if module then
		local ok, err = pcall(function()
			local og = (require(module) :: any).new({
				trade = trade, bank = bank, round = round, fortune = fortune, heat = heat,
				setPieces = setPieces, interactables = interactables, calls = calls,
				bodies = svcAny.bodies, arrest = arrest,
			})
			round:addPhaseListener(function(phase, payload)
				og:onPhase(phase, payload)
			end)
			fortune:onEvent(function(payload)
				og:onFortune(payload)
			end)
			svc.officeGames = og
			if devPanel then og:registerDevActions(devPanel) end
			og:start()
			og:onPhase(round.phase)
		end)
		if not ok then
			warn("[Main] OfficeGames failed to load, continuing without it: " .. tostring(err))
		end
	end
end

--[[
	BATHROOM GAGS (2026-10-21) — Services/BathroomGags: the executive
	washroom door, the hand dryer, the terminal, the soap, the KEVIN sign
	and stall one (docs/WORLD_2026-10-21.md). After Interactables (the
	toilet seats). Guarded: a failure leaves the bathroom as it was.
]]
do
	local module = Services:FindFirstChild("BathroomGags")
	if module then
		local ok, err = pcall(function()
			local bg = (require(module) :: any).new({ round = round, setPieces = setPieces })
			round:addPhaseListener(function(phase, payload)
				bg:onPhase(phase, payload)
			end)
			svc.bathroomGags = bg
			if devPanel then bg:registerDevActions(devPanel) end
			bg:start()
			print("[Main] " .. bg:describe())
		end)
		if not ok then
			warn("[Main] BathroomGags failed to load, continuing without it: " .. tostring(err))
		end
	end
end

--[[
	EVENTS R2 (2026-10-17) — Services/OfficeEvents2: THE PRINTER GOES BRRR,
	THE TRUST FALL and THE MAIN CHARACTER (docs/EVENTS_ROUND2_2026-10-17.md).
	After Bodies (the trust fall's ragdoll). Guarded: if it fails, the rows
	land as plain quiet Fortune beats and nothing else moves.
]]
do
	local module = Services:FindFirstChild("OfficeEvents2")
	if module then
		local ok, err = pcall(function()
			local oe = (require(module) :: any).new({
				trade = trade, bank = bank, round = round, fortune = fortune,
				setPieces = setPieces, bodies = svcAny.bodies,
			})
			oe:setShockHandler(function(assetId: string, fraction: number)
				market:shock(assetId, fraction)
			end)
			round:addPhaseListener(function(phase, payload)
				oe:onPhase(phase, payload)
			end)
			fortune:onEvent(function(payload)
				oe:onFortune(payload)
			end)
			trade:onClosed(function(closed)
				oe:onTradeClosed(closed)
			end)
			svc.officeEvents2 = oe
			if devPanel then oe:registerDevActions(devPanel) end
			oe:start()
			oe:onPhase(round.phase)
		end)
		if not ok then
			warn("[Main] OfficeEvents2 failed to load, continuing without it: " .. tostring(err))
		end
	end
end

--[[
	OCT3 LANE D2 — Services/Spectacle: THE MONEY PILE, THE ASSEMBLE SHOT,
	THE GROUP PHOTO (THE BURN is a stunt, installed inside Stunts). Guarded:
	a forklift that will not start must not take the market down. It reads
	the Bank, the open positions and the day's closes; the only number it
	ever changes is the market, through the same shock everything uses.
]]
do
	local module = Services:FindFirstChild("Spectacle")
	if module then
		local ok, err = pcall(function()
			local sp = (require(module) :: any).new({
				bank = bank, trade = trade, round = round, market = market,
				doors = function(open: boolean)
					return arrest:borrowDoors(open)
				end,
				doorsBusy = function()
					return (setPieces ~= nil and (setPieces :: any):doorsBusy())
						or (stunts ~= nil and (stunts :: any).doorsHeld == true)
						or (interactables ~= nil and (interactables :: any).liftBusy ~= nil and (interactables :: any):liftBusy())
				end,
				testsRunning = function()
					return testRunner ~= nil and testRunner.isRunning ~= nil and testRunner:isRunning()
				end,
			})
			round:addPhaseListener(function(phase, payload)
				sp:onPhase(phase, payload)
			end)
			sp:start()
			svc.spectacle = sp
			print("[Main] " .. sp:describe())
		end)
		if not ok then
			warn("[Main] Spectacle failed to load, continuing without it: " .. tostring(err))
		end
	end
end

--[[
	OCT4 P2 — THE EVENT DIRECTOR (Services/EventDirector). Every random
	scheduler asks it before starting anything (they find the singleton
	themselves); this block gives it the day (Round), the bad moments, the
	liquidations, the bypass (the test runner) and its Heartbeat. Guarded:
	an unwired director grants everything, so a failure here costs the
	pacing, never the events.
]]
do
	local module = Services:FindFirstChild("EventDirector")
	if module then
		local ok, err = pcall(function()
			local dir = (require(module) :: any).get()
			dir:setBypass(function()
				return testRunner ~= nil and testRunner.isRunning ~= nil and testRunner:isRunning()
			end)
			-- a truthy token while it is a bad moment; a new token restarts
			-- the maxHold clock (a record nobody closed cannot block forever)
			local function rec(r: any): any
				if typeof(r) == "table" and not r.done and not r.ended then return r end
				return nil
			end
			dir:addBlocker("margin call", function()
				local m = svcAny.mechanics
				if not m or typeof(m.fights) ~= "table" then return nil end
				local _, f = next(m.fights)
				return f
			end, 60)
			dir:addBlocker("liquidation", function()
				local bd = svcAny.bodies
				return bd and typeof(bd.liquidating) == "table" and (next(bd.liquidating)) or nil
			end, 45)
			dir:addBlocker("arrest", function()
				return (arrest.active == true or heat._arresting == true) or nil
			end, 120)
			dir:addBlocker("scene", function()
				return setPieces and (setPieces :: any).scene or nil
			end, 120)
			dir:addBlocker("elevator", function()
				return setPieces and rec((setPieces :: any).elvRec) or nil
			end, 90)
			dir:addBlocker("fire drill", function()
				return setPieces and rec((setPieces :: any).drillRec) or nil
			end, 90)
			dir:addBlocker("hr meeting", function()
				return setPieces and rec((setPieces :: any).hrRec) or nil
			end, 90)
			dir:addBlocker("office comedy", function()
				local s = setPieces :: any
				if not s then return nil end
				return rec(s.grrRec) or rec(s.mangoRec) or rec(s.replyRec)
			end, 90)
			dir:addBlocker("group photo", function()
				return svcAny.spectacle and svcAny.spectacle.photo or nil
			end, 60)
			dir:addBlocker("assemble shot", function()
				return svcAny.spectacle and svcAny.spectacle.assemble or nil
			end, 30)
			dir:addBlocker("chant", function()
				local m = svcAny.mechanics
				local c = m and m.chant
				return if c and c.state ~= "done" then c else nil
			end, 40)
			trade:onClosed(function(closed)
				if typeof(closed) == "table" and closed.liquidated then dir:noteLiquidation() end
			end)
			dir:wire(function()
				return round.phase, round.day, round.timeLeft, round.difficulty and round.difficulty.id
			end)
			round:addPhaseListener(function(phase, payload)
				dir:onPhase(phase, payload)
			end)
			RunService.Heartbeat:Connect(function(dt)
				dir:tick(dt)
			end)
			svcAny.director = dir
			if devPanel and devPanel._add then
				devPanel:_add({ id = "dir.report", group = "EVENTS", label = "EVENT DIRECTOR",
					sub = "today's budget, starts and refusals", mutates = false, service = "director",
					run = function(ctx, _plr, _a)
						return true, ctx.svc.director:report()
					end })
			end
		end)
		if not ok then
			warn("[Main] EventDirector failed to wire, events run unpaced: " .. tostring(err))
		end
	end
end

--[[
	OCT6 F1 — the liquidation rules (Services/Bodies, shared/LiquidationRules)
	need the Bank (BIG / DRAG are shares of it) and "is a camera beat holding
	this player" (never a liquidation beat during THE ELEVATOR, THE GROUP
	PHOTO, THE ASSEMBLE SHOT or an arrest). Guarded: without it the rules
	still run, on leverage alone and without the camera check.
]]
do
	local bd = svcAny.bodies
	if bd and bd.setBankProvider and bd.setCameraBusyProvider then
		local ok, err = pcall(function()
			bd:setBankProvider(function() return bank:balance() end)
			bd:setCameraBusyProvider(function(plr: Player): string?
				local sp = setPieces :: any
				local elv = sp and sp.elvRec
				if typeof(elv) == "table" and not elv.done and elv.victim == plr.Name then return "the elevator" end
				local spec = svcAny.spectacle
				if spec and spec.photo then return "the group photo" end
				if spec and spec.assemble then return "the assemble shot" end
				if arrest.active == true or heat._arresting == true then return "an arrest" end
				return nil
			end)
		end)
		if not ok then warn("[Main] liquidation rules not wired: " .. tostring(err)) end
	end
end

--[[
	OCT3 LANE L3b — THE LEAVING DO's lights (Stunts' show), the POOL costume
	(Pranks' stack, restored at the bell), the stations and the FBI agents'
	dev rows, and the BUILD STAMP. Guarded: none of it may stop the boot.
]]
do
	local ok, err = pcall(function()
		local spx = setPieces :: any
		if spx and spx.setLightShowHost and stunts then spx:setLightShowHost(stunts) end
		if spx and spx.setCostumeHandler and pranks then
			local pr = pranks
			spx:setCostumeHandler(function(plr: Player, kind: string, source: string)
				return pr:wear(plr, kind, source)
			end)
		end
		if devPanel and devPanel._add then
			local dp = devPanel
			dp:_add({ id = "end.leavingDo", group = "ENDINGS", label = "THE LEAVING DO (THE PARTY ONLY)",
				sub = "the cash-out party on the floor, 22 s; the run goes on", mutates = true, service = "setPieces",
				run = function(ctx, _plr, _a)
					local sp = ctx.svc.setPieces
					if not sp.leavingDo then return false, "SetPiecesParty is not installed." end
					local okL, why = sp:leavingDo(22)
					return okL == true, "The leaving do: " .. tostring(why)
				end })
			dp:_add({ id = "end.leavingDoEnd", group = "ENDINGS", label = "TAKE THE PARTY DOWN",
				sub = "interns, cake, lights, glasses", mutates = false, service = "setPieces",
				run = function(ctx, _plr, _a)
					local sp = ctx.svc.setPieces
					if not sp.leavingRec then return true, "No party on." end
					sp:_endLeavingDo()
					return true, "Taken down."
				end })
			dp:_add({ id = "end.fbiAgents", group = "ENDINGS", label = "THE FBI AGENTS ON THE BOAT",
				sub = "republish the two posed rigs the boat card stands on its deck", mutates = false,
				service = "setPieces",
				run = function(ctx, _plr, _a)
					local sp = ctx.svc.setPieces
					if not sp.publishFbiAgents then return false, "SetPiecesParty is not installed." end
					local okA, msg = sp:publishFbiAgents()
					return okA == true, tostring(msg) .. ". Fire HIGH-HEAT COLLAPSE to see the card."
				end })
			dp:_add({ id = "prank.poolCostume", group = "PRANKS", section = "ON YOU", label = "THE POOL COSTUME",
				sub = "what the pool party's water does: sunglasses over what you wear, till the bell",
				mutates = true, studioOnly = true, service = "pranks",
				run = function(ctx, plr, _a)
					local on = ctx.svc.pranks:wear(plr, "POOL", "POOL_PARTY")
					return on == true, if on then "On until the bell (PRANKS · TAKE IT ALL OFF takes it off)." else "Could not dress you."
				end })
			for _, row in ipairs({ { "CIGAR", "TAKE A CIGAR (IT IS CHOCOLATE)" }, { "CHAMPAGNE", "TAKE A BOTTLE (IT IS CIDER)" } }) do
				local id, label = row[1], row[2]
				dp:_add({ id = "scene.station" .. id, group = "SCENES", section = "THE BOSS'S DESK", label = label,
					sub = "the station's own take, from anywhere: borrowed till the bell", mutates = false,
					studioOnly = true, service = "interact",
					run = function(ctx, plr, _a)
						local it = ctx.svc.interact
						if not it.takeFromStation then return false, "Stations are not installed." end
						local okT, what = it:takeFromStation(plr, id)
						return okT == true, ("%s: %s."):format(label, tostring(what))
					end })
			end
			dp:_add({ id = "info.build", group = "INFO", label = "BUILD STAMP", mutates = false,
				run = function(_ctx, _plr, _a)
					local BI = require(Shared:WaitForChild("BuildInfo", 5) :: ModuleScript) :: any
					local state, disk = BI.checkDisk()
					return true, ("%s · disk: %s%s"):format(BI.line(), state,
						if disk and state == "STALE" then " (" .. disk .. ")" else "")
				end })
		end
	end)
	if not ok then
		warn("[Main] lane L3b wiring failed: " .. tostring(err))
	end
	local okB, errB = pcall(function()
		local BI = require(Shared:WaitForChild("BuildInfo", 5) :: ModuleScript) :: any
		BI.announce("Main")
	end)
	if not okB then warn("[Main] build stamp: " .. tostring(errB)) end
end

--[[
	S3 — ANALYTICS AND ERROR REPORTING (Services/Analytics, docs/ANALYTICS.md).
	Round phases (progression, first run, day 1), trade closes (first close,
	liquidations), arrest steps (arrest, bail), ScriptContext.Error, the
	ClientTelemetry remote and two INFO rows (ERROR LOG, ANALYTICS). In Studio
	it sends nothing. Guarded: analytics can never stop the boot.
]]
do
	local module = Services:FindFirstChild("Analytics")
	if module then
		local ok, err = pcall(function()
			local A = (require(module) :: any).get()
			A:install({ round = round, trade = trade, heat = heat, save = save, devPanel = devPanel,
				placeTag = PlaceRole.get() })
			svcAny.analytics = A
		end)
		if not ok then
			warn("[Main] Analytics failed to install, continuing without it: " .. tostring(err))
		end
	end
end

--[[
	S2 (2026-10-05) — RETENTION (Services/Retention): badges, the daily login
	streak and the three daily challenges, the career rank, the group
	lanyard, the weekly boards, invites into a lobby. Here, after Passes
	(it wraps the pass-ownership hook Passes set) and after Mechanics (it
	wraps three of its methods). Guarded: a failure costs the reasons to
	come back, never the floor.
]]
do
	local module = Services:FindFirstChild("Retention")
	if module then
		local ok, err = pcall(function()
			local ret = (require(module) :: any).new({
				save = save, party = party, round = round,
				isMenu = function() return PlaceRole.isMenu() end,
			})
			trade:onClosed(function(closed) ret:onTradeClosed(closed) end)
			heat:onStep(function(step, payload) ret:onArrestStep(step, payload) end)
			round:addPhaseListener(function(phase, payload) ret:onPhase(phase, payload) end)
			ret:hookMechanics(svcAny.mechanics)
			-- V8 PAYDAY: every moment Retention counts also counts toward the
			-- run's side jobs and the Margin Call line
			if payday then
				local origRecord = ret.record
				-- (trade closes are counted by Payday itself, off trade:onClosed,
				-- so a Studio run counts them too: skip them here)
				local FROM_TRADES = { closeGreen = true, closeShortGreen = true, bigClose = true,
					highLeverGreen = true, liquidated = true }
				ret.record = function(r: any, plr: any, event: any, amount: any, batch: any)
					if not FROM_TRADES[tostring(event)] then
						pcall(function() payday:onPlayerEvent(plr, tostring(event), amount) end)
					end
					return origRecord(r, plr, event, amount, batch)
				end
			end
			ret:hookBull(interactables)
			ret:start()
			RunService.Heartbeat:Connect(function(dt) ret:tick(dt) end)
			svcAny.retention = ret
			if devPanel and devPanel._add then
				devPanel:_add({ id = "ret.report", group = "INFO", label = "RETENTION",
					sub = "badges with ids, the ISO week, recent streak and challenge lines", mutates = false,
					service = "retention",
					run = function(ctx, _plr, _a)
						return true, ctx.svc.retention:report()
					end })
			end
			print("[Main] " .. ret:describe())
		end)
		if not ok then
			warn("[Main] Retention failed to install, continuing without it: " .. tostring(err))
		end
	end
end

--[[
	M1 (2026-10-05) — Services/MoneyMoments: MAKE IT RAIN, THE BAND, RING THE
	BELL (product handlers, one queue, the bell stand built at boot) and the
	one-time first-purchase card. Late, so SetPieces (the band), Mechanics
	(the dev panel's emote rows) and every Main product handler exist (it
	wraps them to notice a purchase). Guarded: a failure costs the three
	moments (their receipts stay NotProcessedYet), never the floor.
]]
do
	local module = Services:FindFirstChild("MoneyMoments")
	if module then
		local ok, err = pcall(function()
			local mm = (require(module) :: any).new({
				purchases = purchases, save = save, round = round, setPieces = setPieces,
				interactables = interactables, mechanics = svcAny.mechanics,
			})
			svcAny.moneyMoments = mm
			mm:start()
			if devPanel then mm:registerDevActions(devPanel) end
			print("[Main] " .. mm:describe())
		end)
		if not ok then
			warn("[Main] MoneyMoments failed to load, continuing without the floor-wide moments: " .. tostring(err))
		end
	end
end

--[[
	TESTER (2026-10-18): Server.Dev.Tester, docs/TESTER_2026-10-18.md. The dev
	panel's TESTER tab and PLAYTEST "12 · GOLF & TOYS": session-only cosmetic
	loans, the golf and hoop shortcuts, the QUALITY ASSURANCE corner (built
	here in Studio only). Last, so every STUNTS row it aliases exists. Guarded:
	developer tooling never stops a live server booting.
]]
do
	local devFolder = script.Parent:FindFirstChild("Dev")
	local module = devFolder and devFolder:FindFirstChild("Tester")
	if module and devPanel then
		local ok, err = pcall(function()
			local tester = (require(module) :: any).new({ svc = svc, devPanel = devPanel })
			svcAny.tester = tester
			tester:registerDevActions(devPanel)
			task.defer(function()
				local okC, errC = pcall(function() tester:buildCorner() end)
				if not okC then warn("[Main] Tester corner failed: " .. tostring(errC)) end
			end)
			print("[Main] " .. tester:describe())
		end)
		if not ok then
			warn("[Main] Tester failed to load, continuing without it: " .. tostring(err))
		end
	end
end

--[[
	THE SHOWROOM (2026-10-21): Services/Showroom. The bank room's displays
	(watch box, humidor, ice bucket) become a boutique: LOOK CLOSER, TRY ON
	(a session-only loan), BUY (Cash, Save:buyCosmetic). Guarded: a showroom
	that fails never stops a server booting. Wherever the floor runs.
]]
-- PRELIVE (2026-10-22): whenFloor, so a live MENU's local fallback run gets it too
PlaceRole.whenFloor(function()
	local okS, errS = pcall(function()
		local Showroom = require(script.Parent:WaitForChild("Services"):WaitForChild("Showroom")) :: any
		local showroom = Showroom.new({ save = save, wardrobe = wardrobe, interact = interactables })
		svcAny.showroom = showroom
		task.spawn(function()
			local ok, err = pcall(function() showroom:start() end)
			if not ok then warn("[Main] Showroom failed to start: " .. tostring(err)) end
		end)
	end)
	if not okS then warn("[Main] Showroom failed to load, continuing without it: " .. tostring(errS)) end
end)

Players.PlayerAdded:Connect(function(plr)
	market:sendInit(plr)
	task.wait(0.5)
	pushState(plr)
end)
for _, plr in ipairs(Players:GetPlayers()) do
	market:sendInit(plr)
	task.defer(pushState, plr)
end

Players.PlayerRemoving:Connect(function(plr)
	arrest:playerLeaving(plr)
end)

-- ── main loop ──────────────────────────────────────────────────────────
local stateAccum = 0
RunService.Heartbeat:Connect(function(dt)
	market:step(dt)
	round:tick(dt)
	news:tick(dt)
	events:tick(dt)
	heat:tick(dt)
	fortune:tick(dt)
	calls:tick(dt)
	arrest:tick(dt)
	party:tick(dt)
	save:tick(dt)
	if interactables and (interactables :: any).tick then
		(interactables :: any):tick(dt)
	end

	stateAccum += dt
	if stateAccum >= 0.5 then     -- positions/PnL refresh; charts run at 6Hz
		stateAccum = 0
		pushState()
	end
end)

--[[
	Auto-start.

	This exists so a GAME server is never a dead room while somebody is testing.
	It must NOT run in the MENU role: a run starting underneath the menu would
	race the lobby and drop players into a day they never agreed to.

	And since 2026-09-29 it is STUDIO ONLY. With the second place live, a
	reserved GAME server boots when the first teleport begins and the party
	lands a few seconds later — after this 2-second timer. An auto-started run
	then made `beginRun` see round.running and silently discard the difficulty
	and roster the lobby agreed on. Live, the run is started by Party's
	arrival (ticket, then teleport data, then its own ARRIVAL_WAIT fallback).
]]
if PlaceRole.isGame() and RunService:IsStudio() then
	task.delay(2, function()
		if not round.running then
			round:startRun()
			-- A Studio playtest writes to the REAL DataStore; a run nobody
			-- launched is a test, so it never pays or reaches a leaderboard.
			round:markDevTainted("Studio auto-start")
			print("[Main] run auto-started (GAME role, no party launched one)")
		end
	end)
end

print(("[Main] services up — %d assets, bank $%d, %ds days | %s | party: %s")
	:format(#Config.ASSETS, bank:balance(), Config.PHASE_DURATION.TRADING,
		PlaceRole.describe(), party:launchModeName()))
