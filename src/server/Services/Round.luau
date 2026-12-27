--!strict
--[[
	Round — the day loop, and the only authority on what phase it is.

	    PREP (0:12)  ->  TRADING (5:00)  ->  SETTLEMENT (0:10)
	                                              |
	                          pass ---------------+--------------- fail
	                            |                                    |
	              last day? ----+---- no                        COLLAPSE
	                  |                |
	              CASHOUT         DEBRIEF (0:14)
	                                   |
	                               SHOP (1:15)  ->  next day

	A RUN ENDS. That sentence was not true until 2026-09-27.

	The loop above used to have no exit but COLLAPSE: pass a day and you went
	round again, forever, until a quota finally beat you. Every run any player
	could have ended in a loss, because losing was the only ending that
	existed. Difficulty now sets a day cap (Config.RUN.DAYS), and passing the
	last day goes to CASHOUT instead of DEBRIEF: you got out with the money,
	which is the entire fantasy the game is named after.

	Both endings are terminal and both are treated the same way by everything
	downstream. `running` goes false, the market freezes, RunSummary goes out
	on its own remote, and the phase returns to LOBBY when the card is done.
	The ONLY difference is `survived`, which Save reads to pay a better rate
	and which Alerts reads to decide whether to commiserate or congratulate.

	The in-between stages carry the run. Trading is where you act, but PREP,
	SETTLEMENT and DEBRIEF are where you FEEL it — and in a shared-bank co-op,
	feeling it together is the whole point.

	  * PREP puts the day's quota on the board before anyone can trade, so the
	    number is something the room reacts to rather than discovers.
	  * SETTLEMENT force-closes everything first. You cannot hide a losing trade
	    from the quota by simply not closing it; the day is scored on realised
	    money. Then the result lands on its own, with nothing else happening.
	  * DEBRIEF is the payoff: who made what, who lost what, the single best and
	    worst trade of the day. This is where "it was YOUR pump kit" happens.
	  * Trading is split into named beats (opening bell, midday, closing bell,
	    final seconds) so a five-minute block has a shape. Volatility is already
	    U-shaped in MarketModel; the beats let the UI say so out loud.

	PHASE LISTENERS (added for Lane A)

	News, Events, Heat and Shop all need to know what phase it is, and Round is
	the only authority allowed to tell them (C4). It does that by broadcast, not
	by reference: `addPhaseListener` takes a function, and Round never requires
	any of those modules. That direction matters — the moment Round requires the
	services that depend on it, the dependency graph has a cycle and the wiring
	order in Main stops being a choice.

	Listeners are called on every `_enter`, with the same payload the clients
	get. They are called in pcall: a service that throws must not be able to
	stop the day advancing, because a stuck phase is an unrecoverable run.

	THE ENDINGS HAVE RENDERINGS (added 2026-09-29)

	Two endings, three ways to draw them, still exactly two code paths. The
	summary carries `ending`, decided once in `_ending`:

	    COLLAPSE, Heat below Config.ENDINGS.FBI_BOAT_HEAT   "COLLAPSE"
	    COLLAPSE, Heat at or above it                       "FBI_BOAT"
	    CASHOUT                                             "LEAVING_DO"
	    CASHOUT, Config.ENDINGS.LEAVING_DO = false          "CASHOUT"

	Nothing mechanical reads it. Save still pays on `survived`, Heat still
	releases the cell on the phase; `ending` is only which card Alerts draws.
	Round does not know what Heat is, so the value arrives through
	`setHeatProvider` and is read BEFORE the terminal phase is entered — the
	listeners that phase wakes are allowed to change it.

	The boat is BOT_FBIBoat, which lives in ServerStorage.PropLibrary where the
	client cannot see it. Round publishes a copy to
	ReplicatedStorage.SetPieceModels at construction, the same folder and the
	same move SetPieces makes for the TV's broadcast set, because the ending is
	Round's and so is the prop it needs.

	WIRED BY MAIN AS:
	    local round = Round.new(bank, trade, market)
	    round:addPhaseListener(function(phase, payload) news:onPhase(phase, payload) end)
	    round:addPhaseListener(function(phase, payload) events:onPhase(phase, payload) end)
	    round:addPhaseListener(function(phase, payload) heat:onPhase(phase, payload) end)
	    round:addPhaseListener(function(phase, payload) shop:onPhase(phase, payload) end)
	    round:setHeatProvider(function() return heat:get() end)
	    round:startRun({ "PlayerA", "PlayerB" }, "Broker")   -- both args optional
	    round:stopRun()                                      -- Party/menu abort
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local Round = {}
Round.__index = Round

-- The ending props the client has to be able to see. Published, not moved:
-- PropLibrary stays the one place the prop is authored.
local ENDING_PROPS = { "BOT_FBIBoat" }

local function publishEndingProps()
	local lib = ServerStorage:FindFirstChild("PropLibrary")
	local out = ReplicatedStorage:FindFirstChild("SetPieceModels")
	if not out then
		out = Instance.new("Folder")
		out.Name = "SetPieceModels"
		out.Parent = ReplicatedStorage
	end
	for _, name in ipairs(ENDING_PROPS) do
		local tpl = lib and lib:FindFirstChild(name)
		if tpl then
			local old = out:FindFirstChild(name)
			if old then old:Destroy() end
			tpl:Clone().Parent = out
		else
			-- the card still renders without it; it just has no boat in it
			warn("[Round] PropLibrary." .. name .. " missing — that ending renders without its prop")
		end
	end
end

function Round.new(bank, trade, market)
	local self = setmetatable({}, Round)
	self.bank = bank
	self.trade = trade
	self.market = market
	self.phaseEvent = Remotes.get("PhaseChanged")
	self.summaryEvent = Remotes.get("RunSummary")

	self.day = 0
	self.phase = Config.PHASE.LOBBY
	self.timeLeft = 0
	self.difficulty = Config.DIFFICULTIES[2]
	self.quota = 0
	self.running = false
	self.beat = nil :: string?
	self.warned = false
	self.history = {}
	self.dayStartBank = 0
	self.dayTrades = {}

	-- the whole run, not just today. The collapse screen is where the
	-- shared-bank comedy pays off, and it cannot pay off from one day's data.
	self.runTrades = {}
	self.roster = {}
	self.listeners = {}
	self.lastSummary = nil :: any
	self.heatProvider = nil :: (() -> number)?

	publishEndingProps()
	return self
end

-- Main hands Round a way to read the Heat meter. A provider, not a reference:
-- Round never requires Heat, and Heat already listens to Round.
function Round:setHeatProvider(fn: () -> number)
	self.heatProvider = fn
end

-- The meter as the run ended, or nil if nobody wired a provider. nil, not 0:
-- "we do not know" must not be written down as "the firm was clean".
function Round:_heatAtEnd(): number?
	local fn = self.heatProvider
	if not fn then
		warn("[Round] no heat provider wired — the FBI boat cannot come")
		return nil
	end
	local ok, v = pcall(fn)
	if not ok then
		warn("[Round] heat provider failed: " .. tostring(v))
		return nil
	end
	local n = tonumber(v)
	return if n then math.floor(n + 0.5) else nil
end

--[[
	Which card the ending gets. The only place this is decided.

	The threshold is below the HUD's red band on purpose. Heat resets to zero
	the moment it reaches ARREST_THRESHOLD, so "high at the bell" can only
	ever mean somewhere under 100; a threshold at the meter's alarm line would
	leave a window so narrow the boat would almost never come.
]]
function Round:_ending(survived: boolean, heatAtEnd: number?): string
	local E = (Config :: any).ENDINGS or {}
	if survived then
		return if E.LEAVING_DO == false then "CASHOUT" else "LEAVING_DO"
	end
	local line = tonumber(E.FBI_BOAT_HEAT) or 60
	if heatAtEnd and heatAtEnd >= line then
		return "FBI_BOAT"
	end
	return "COLLAPSE"
end

-- Services register here instead of being required. Round tells; it never asks.
function Round:addPhaseListener(fn: (string, { [string]: any }) -> ())
	table.insert(self.listeners, fn)
	return fn
end

function Round:removePhaseListener(fn)
	for i, existing in ipairs(self.listeners) do
		if existing == fn then
			table.remove(self.listeners, i)
			return true
		end
	end
	return false
end

function Round:_notify(payload)
	for _, fn in ipairs(self.listeners) do
		-- a listener that throws must not be able to freeze the day
		local ok, err = pcall(fn, payload.phase, payload)
		if not ok then
			warn(("[Round] phase listener failed on %s: %s"):format(tostring(payload.phase), tostring(err)))
		end
	end
end

--[[
	How many days this run lasts, from the chosen difficulty.

	Read through Config.RUN rather than off the difficulty row because that
	table is owned by another lane; this keeps the two independent. An id with
	no entry falls back to DEFAULT_DAYS rather than to infinity: a run with no
	finish line is the bug this replaced, and it must not be reachable by
	adding a difficulty and forgetting a number.
]]
function Round:dayCap(): number
	local R = (Config :: any).RUN or {}
	local byId = R.DAYS or {}
	local n = tonumber(byId[self.difficulty.id]) or tonumber(R.DEFAULT_DAYS) or 7
	return math.max(math.floor(n), 1)
end

-- True once the day currently being played is the last one.
function Round:isFinalDay(): boolean
	return self.day >= self:dayCap()
end

function Round:setDifficulty(id: string): boolean
	for _, d in ipairs(Config.DIFFICULTIES) do
		if d.id == id then self.difficulty = d return true end
	end
	return false
end

-- Trade calls this on every close so DEBRIEF has something to talk about, and
-- so COLLAPSE can name the single best and worst trade of the entire run.
function Round:recordTrade(closed)
	local record = {
		who = closed.position.openedBy,
		asset = closed.position.assetId,
		net = math.floor(closed.net),
		pct = closed.pctOnMargin,
		liquidated = closed.liquidated,
		day = self.day,
		leverage = closed.position.leverage,
		side = closed.position.side,
	}
	table.insert(self.dayTrades, record)
	table.insert(self.runTrades, record)
end

function Round:_broadcast(extra: { [string]: any }?)
	local payload = {
		phase = self.phase,
		day = self.day,
		timeLeft = math.max(self.timeLeft, 0),
		quota = self.quota,
		bank = self.bank:balance(),
		difficulty = self.difficulty.id,
		beat = self.beat,
		-- The finish line, on every packet AND in the late-joiner snapshot.
		-- A player who cannot see how many days are left cannot decide
		-- whether to push or protect what they have, which is the whole
		-- decision the back half of a run is made of.
		dayCap = self:dayCap(),
		finalDay = self.day > 0 and self:isFinalDay() or nil,
	}
	if extra then for k, v in pairs(extra) do payload[k] = v end end
	self.phaseEvent:FireAllClients(payload)
	return payload
end

function Round:_enter(phase: string, seconds: number, extra: { [string]: any }?)
	self.phase = phase
	self.timeLeft = seconds
	local payload = self:_broadcast(extra)
	self:_notify(payload)
end

-- `roster` is the party that launched this run (names). `difficultyId` is the
-- lobby's choice. Both are optional so a Studio playtest and Main's fallback
-- auto-start keep working with no arguments at all.
function Round:startRun(roster: { string }?, difficultyId: string?)
	if difficultyId then self:setDifficulty(tostring(difficultyId)) end

	self.roster = {}
	if typeof(roster) == "table" then
		for _, name in ipairs(roster) do
			if typeof(name) == "string" then table.insert(self.roster, name) end
		end
	end

	self.day = 0
	self.bank:reset(Config.STARTING_BANK)
	self.trade:closeEverything()
	self.history = {}
	self.runTrades = {}
	self.dayTrades = {}
	self.lastSummary = nil
	-- a fresh run starts clean; see markDevTainted
	self.devTainted = false
	self.devTaintReason = nil
	self.running = true
	-- Every Studio run writes to the REAL DataStore, so by default none of
	-- them count. Config.DEV.STUDIO_RUNS_COUNT = true is for testing payouts.
	local dev = (Config :: any).DEV
	if game:GetService("RunService"):IsStudio() and not (dev and dev.STUDIO_RUNS_COUNT) then
		self:markDevTainted("Studio run")
	end
	self:_beginPrep()
end

--[[
	DEV-TAINTED. Any run a developer tool has touched — the dev panel, the
	test runner, the Studio BS_Debug hook — is marked, and Main's award path
	skips a tainted run entirely: no Cash, no history, no leaderboard. It is
	one-way for the life of the run and reset by the next startRun.

	This exists because a Studio playtest writes to the REAL DataStore, and
	verification probes kept ending runs into the owner's profile. Marking is
	cheaper and more honest than cleaning up afterwards: the run simply does
	not count, and the console says why.
]]
function Round:markDevTainted(reason: string?)
	if not self.devTainted then
		self.devTainted = true
		self.devTaintReason = reason or "dev tool"
		if self.running then
			print("[Round] run marked DEV-TAINTED (" .. tostring(self.devTaintReason) ..
				") — it will not pay out or reach a leaderboard")
		end
	end
end

-- Abort. Used when the party dissolves or the menu pulls everyone out; the run
-- ends without a collapse summary because nothing was survived.
function Round:stopRun()
	if not self.running and self.phase == Config.PHASE.LOBBY then return end
	self.running = false
	self.trade:closeEverything()
	self.market:setFrozen(true)
	self.beat = nil
	self.timeLeft = 0
	self:_enter(Config.PHASE.LOBBY, 0, { aborted = true })
end

function Round:_beginPrep()
	--[[
		Defensive: nothing should reach PREP on a finished run, but a stray
		SHOP tick after a cash-out would otherwise start day 8 of a 7-day run
		with the market already frozen and no way out. Cheaper to refuse here
		than to debug a run that is alive and unplayable.
	]]
	if not self.running then return end
	if self.day >= self:dayCap() then
		warn(("[Round] refusing to start day %d of a %d-day run"):format(self.day + 1, self:dayCap()))
		return
	end
	self.day += 1
	self.quota = Config.getQuota(self.day, self.difficulty.quotaMult)
	self.beat = nil
	self.warned = false
	self.dayTrades = {}
	self.dayStartBank = self.bank:balance()
	self.market:setFrozen(true)     -- no trading before the bell
	self:_enter(Config.PHASE.PREP, Config.PHASE_DURATION.PREP, {
		headline = if self:isFinalDay()
			then ("FINAL DAY — QUOTA $%d"):format(self.quota)
			else ("DAY %d OF %d — QUOTA $%d"):format(self.day, self:dayCap(), self.quota),
		startBank = self.dayStartBank,
		-- day 1's PREP is the signal every service uses to wipe run state
		-- (inventory, heat, headline history). Nothing else marks a new run.
		newRun = if self.day == 1 then true else nil,
		roster = if self.day == 1 then self.roster else nil,
	})
end

function Round:_beginTrading()
	self.market:startDay()
	self.market:setFrozen(false)
	self.beat = Config.TRADING_BEATS.OPEN.label
	self:_enter(Config.PHASE.TRADING, Config.PHASE_DURATION.TRADING)
end

function Round:_updateBeat()
	local left = self.timeLeft
	local label
	if left <= Config.TRADING_BEATS.FINAL.fromEnd then
		label = Config.TRADING_BEATS.FINAL.label
	elseif left <= Config.TRADING_BEATS.CLOSING.fromEnd then
		label = Config.TRADING_BEATS.CLOSING.label
	elseif left <= Config.TRADING_BEATS.MID.fromEnd then
		label = Config.TRADING_BEATS.MID.label
	else
		label = Config.TRADING_BEATS.OPEN.label
	end
	if label ~= self.beat then
		self.beat = label
		self:_broadcast({ beatChanged = true })
	end

	-- one warning, once, when the quota is not going to make itself
	if not self.warned and left <= Config.QUOTA_WARN_AT and self.bank:balance() < self.quota then
		self.warned = true
		self:_broadcast({
			warning = ("BEHIND QUOTA — SHORT $%d"):format(self.quota - self.bank:balance()),
		})
	end
end

function Round:_settle()
	self.market:setFrozen(true)
	local forced = self.trade:closeEverything()

	local bank = self.bank:balance()
	local passed = bank >= self.quota
	table.insert(self.history, {
		day = self.day, bank = bank, quota = self.quota,
		passed = passed, profit = bank - self.dayStartBank,
	})

	self:_enter(Config.PHASE.SETTLEMENT, Config.PHASE_DURATION.SETTLEMENT, {
		passed = passed,
		forcedClosed = forced,
		shortfall = math.max(self.quota - bank, 0),
		surplus = math.max(bank - self.quota, 0),
		dayProfit = bank - self.dayStartBank,
	})
	return passed
end

function Round:_debrief()
	-- best and worst trade of the day: the two facts people will argue about
	local best, worst
	for _, t in ipairs(self.dayTrades) do
		if not best or t.net > best.net then best = t end
		if not worst or t.net < worst.net then worst = t end
	end
	local liquidations = 0
	for _, t in ipairs(self.dayTrades) do
		if t.liquidated then liquidations += 1 end
	end

	self:_enter(Config.PHASE.DEBRIEF, Config.PHASE_DURATION.DEBRIEF, {
		contributions = self.bank:contributions(),
		trades = #self.dayTrades,
		liquidations = liquidations,
		best = best,
		worst = worst,
		dayProfit = self.bank:balance() - self.dayStartBank,
	})
end

-- The run summary. This is the payoff screen: four people find out, in order,
-- exactly whose idea the firm died of (DESIGN.md Q-F). Two different "best"
-- questions get answered because they have different answers and people argue
-- about both:
--   best / worst      — by dollars. The trade that actually moved the Bank.
--   biggestWin / Loss — by percent on margin. The trade that was insane.
function Round:_buildSummary(survived: boolean?)
	local best, worst, biggestWin, biggestLoss
	local liquidations = 0
	local wins, losses = 0, 0

	for _, t in ipairs(self.runTrades) do
		if not best or t.net > best.net then best = t end
		if not worst or t.net < worst.net then worst = t end
		if not biggestWin or t.pct > biggestWin.pct then biggestWin = t end
		if not biggestLoss or t.pct < biggestLoss.pct then biggestLoss = t end
		if t.liquidated then liquidations += 1 end
		if t.net > 0 then wins += 1 elseif t.net < 0 then losses += 1 end
	end

	local contributions = self.bank:contributions()   -- already sorted, best first
	local costliest = contributions[#contributions]
	if costliest and costliest.net >= 0 then
		-- everybody finished up. Nobody cost the firm anything, and the summary
		-- should say so rather than blaming whoever made the least.
		costliest = nil
	end

	local totalProfit = 0
	local bestDay, worstDay
	for _, h in ipairs(self.history) do
		totalProfit += h.profit
		if not bestDay or h.profit > bestDay.profit then bestDay = h end
		if not worstDay or h.profit < worstDay.profit then worstDay = h end
	end

	--[[
		Days survived differs by ending, and getting it wrong is a payout bug.

		On a COLLAPSE the current day is the one that killed you, so you
		survived `day - 1`. On a CASHOUT the current day was PASSED, so you
		survived all of them. Save pays per day survived, so this single
		expression is the difference between a winning run paying for its last
		day and silently not.
	]]
	local daysSurvived = if survived then self.day else math.max(self.day - 1, 0)

	-- Quota overflow on completed days: money made ABOVE what was demanded.
	-- Computed here rather than in Main because Main only had the collapse
	-- path and would have had to grow a second copy for the cash-out.
	local overflow = 0
	for i = #self.history, 1, -1 do
		local h = self.history[i]
		if h.passed then
			overflow = math.max(h.bank - h.quota, 0)
			break
		end
	end

	-- Read here, which both endings reach before _enter wakes the listeners.
	local heatAtEnd = self:_heatAtEnd()

	return {
		survived = survived == true,
		-- which card this ending gets, and the number that chose it. Added
		-- fields only; nothing above or below changed meaning (Save reads them).
		ending = self:_ending(survived == true, heatAtEnd),
		heatAtEnd = heatAtEnd,
		dayCap = self:dayCap(),
		overflow = overflow,
		daysSurvived = daysSurvived,
		finalDay = self.day,
		difficulty = self.difficulty.id,
		roster = self.roster,
		bank = self.bank:balance(),
		quota = self.quota,
		shortfall = math.max(self.quota - self.bank:balance(), 0),
		history = self.history,
		contributions = contributions,
		costliest = costliest,
		totalProfit = totalProfit,
		trades = #self.runTrades,
		wins = wins,
		losses = losses,
		liquidations = liquidations,
		best = best,
		worst = worst,
		biggestWin = biggestWin,
		biggestLoss = biggestLoss,
		bestDay = bestDay,
		worstDay = worstDay,
	}
end

function Round:_collapse()
	self.running = false
	local summary = self:_buildSummary(false)
	self.lastSummary = summary

	-- COLLAPSE goes out on PhaseChanged like every other phase (C4), and the
	-- full breakdown goes out on its own remote so the summary screen is not
	-- parsing a phase packet.
	self:_enter(Config.PHASE.COLLAPSE, Config.PHASE_DURATION.COLLAPSE, {
		daysSurvived = summary.daysSurvived,
		contributions = summary.contributions,
		history = self.history,
		totalProfit = summary.totalProfit,
		ending = summary.ending,
		heatAtEnd = summary.heatAtEnd,
	})
	self.summaryEvent:FireAllClients(summary)
end

--[[
	CASHOUT. The last day was passed, so the firm is wound up while it is still
	worth something and everybody walks.

	Deliberately parallel to _collapse in every mechanical respect: same
	terminal `running = false`, same frozen market, same RunSummary on the same
	remote, same return to LOBBY on the tick after the card. Anything that
	treats the two differently is reading `survived`, and there is exactly one
	of those in each of Save and Alerts. Keeping the shapes identical is what
	stops "we won" becoming a second, half-maintained code path.

	There is no DEBRIEF before it. The cash-out screen IS the debrief, with the
	whole run in it instead of one day, and stacking two summary screens back to
	back would bury the one that matters.
]]
function Round:_cashOut()
	self.running = false
	self.market:setFrozen(true)
	self.trade:closeEverything()
	local summary = self:_buildSummary(true)
	self.lastSummary = summary

	self:_enter(Config.PHASE.CASHOUT, Config.PHASE_DURATION.CASHOUT, {
		survived = true,
		daysSurvived = summary.daysSurvived,
		dayCap = summary.dayCap,
		contributions = summary.contributions,
		history = self.history,
		totalProfit = summary.totalProfit,
		bank = self.bank:balance(),
		ending = summary.ending,
		heatAtEnd = summary.heatAtEnd,
	})
	self.summaryEvent:FireAllClients(summary)
end

function Round:tick(dt: number)
	if self.phase == Config.PHASE.LOBBY then return end

	self.timeLeft -= dt

	if self.phase == Config.PHASE.TRADING and self.timeLeft > 0 then
		self:_updateBeat()
		return
	end
	if self.timeLeft > 0 then return end

	local P = Config.PHASE
	if self.phase == P.PREP then
		self:_beginTrading()

	elseif self.phase == P.TRADING then
		local passed = self:_settle()
		if not passed then
			task.delay(Config.PHASE_DURATION.SETTLEMENT, function()
				if self.phase == P.SETTLEMENT then self:_collapse() end
			end)
		end

	elseif self.phase == P.SETTLEMENT then
		local last = self.history[#self.history]
		if last and last.passed then
			-- Passing the LAST day is the only way to win. Checked here rather
			-- than in _settle so the settlement card still lands on its own
			-- first: you find out you made the number, and then you find out
			-- that was the last one.
			if self:isFinalDay() then
				self:_cashOut()
			else
				self:_debrief()
			end
		end
		-- a failed day is handled by the delayed collapse above

	elseif self.phase == P.DEBRIEF then
		self:_enter(P.SHOP, Config.PHASE_DURATION.SHOP)

	elseif self.phase == P.SHOP then
		self:_beginPrep()

	elseif self.phase == P.COLLAPSE or self.phase == P.CASHOUT then
		-- back to the lobby through _enter, not a bare broadcast, so the
		-- services hear it too and stop whatever they were doing
		self:_enter(P.LOBBY, 0)
	end
end

function Round:isTrading(): boolean
	return self.phase == Config.PHASE.TRADING
end

function Round:canShop(): boolean
	return self.phase == Config.PHASE.SHOP
end

-- Lane B's Save service wants the same breakdown the summary screen gets, so
-- it can bank persistent Cash and write a run-history row.
--[[
	The summary of the run that just ended.

	Returns the one the ENDING built, not a fresh one. Rebuilding it here would
	re-derive `survived` from nothing and call every winning run a loss, which
	is exactly the shape of bug that pays people the wrong amount and is never
	noticed because the number is plausible.
]]
function Round:runSummary()
	return self.lastSummary or self:_buildSummary(false)
end

function Round:snapshot()
	return {
		phase = self.phase,
		day = self.day,
		timeLeft = math.max(self.timeLeft, 0),
		quota = self.quota,
		bank = self.bank:balance(),
		difficulty = self.difficulty.id,
		beat = self.beat,
		-- The finish line, on every packet AND in the late-joiner snapshot.
		-- A player who cannot see how many days are left cannot decide
		-- whether to push or protect what they have, which is the whole
		-- decision the back half of a run is made of.
		dayCap = self:dayCap(),
		finalDay = self.day > 0 and self:isFinalDay() or nil,
	}
end

return Round
