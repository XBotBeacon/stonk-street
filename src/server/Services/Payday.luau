--!strict
--[[
	Payday — V8 (2026-10-09): the end-of-run PAYCHECK.

	The owner: "when the game ends we need a screen that discerns what cash
	is actually earned, with multipliers for surviving events, difficulty,
	side quests (kind of like Phasmophobia)". Mock: docs/mockups/payout_v1.html.

	This service watches a run and, at its end, prices it per player as a
	sheet of lines (what you did, each worth Cash, missed ones kept and
	marked) and multipliers. Save:awardRun pays the sheet's total (it IS the
	run payout now) and keeps it on the profile as `lastPay`; the menu shows
	it once (client UI/Payday). A Studio / dev-tainted run is priced and
	shown too, marked NOT PAID, so the screen can be seen in a playtest.

	Nothing here touches the Bank. Config.PAYDAY holds every amount.

	  TEAM lines (everyone in the roster): days survived, over the quota,
	  beat a Margin Call, ran hot and stayed free; multipliers difficulty,
	  made it to the bell, nobody went bust.
	  PERSONAL lines: one side job drawn at the opening bell, clean hands
	  (your own share of the Heat meter), best trader (parties of 2+),
	  legal fees (arrested).

	Wiring (Main): startRun is wrapped to call reset; trade:onClosed,
	heat:onStep and Retention:record feed it; tick samples the Heat meter;
	issue(summary, paid) builds the sheets at COLLAPSE / CASHOUT.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Format = require(Shared:WaitForChild("Format")) :: any

local Payday = {}
Payday.__index = Payday

local function P(): any return Config.PAYDAY or {} end
local function threshold(): number return math.max(tonumber(Config.ARREST_THRESHOLD) or 100, 1) end

export type Run = {
	roster: { string },
	boss: boolean,
	bossDay: number?,
	arrested: { [string]: number },      -- name -> day
	liquidated: { [string]: number },    -- name -> day
	net: { [string]: number },           -- realised P&L closed this run
	heatPeak: number,
	contribPeak: { [string]: number },
	side: { [string]: any },             -- name -> the drawn job row
	prog: { [string]: number },          -- name -> progress on it
}

function Payday.new(deps: any)
	local self = setmetatable({}, Payday)
	self.round = deps.round
	self.heat = deps.heat
	self.run = nil :: Run?
	self._acc = 0
	self.rng = Random.new()
	return self
end

-- a new run: forget the last one, draw everyone's side job
function Payday:reset(roster: { string }?)
	local names = {}
	if typeof(roster) == "table" and #roster > 0 then
		for _, n in ipairs(roster) do table.insert(names, tostring(n)) end
	else
		for _, plr in ipairs(Players:GetPlayers()) do table.insert(names, plr.Name) end
	end
	local run: Run = {
		roster = names, boss = false, bossDay = nil, arrested = {}, liquidated = {}, net = {},
		heatPeak = 0, contribPeak = {}, side = {}, prog = {},
	}
	local jobs = P().SIDE_JOBS or {}
	for _, n in ipairs(names) do
		if #jobs > 0 then
			run.side[n] = jobs[self.rng:NextInteger(1, #jobs)]
			run.prog[n] = 0
		end
	end
	self.run = run
end

function Payday:_day(): number
	return tonumber(self.round and self.round.day) or 0
end

-- a counted moment (Retention:record's events, and the ones derived below)
function Payday:onEvent(name: string, event: string, amount: number?)
	local run = self.run
	if not run then return end
	if event == "bossWon" and not run.boss then
		run.boss = true
		run.bossDay = self:_day()
	end
	local job = run.side[name]
	if job and job.event == event then
		run.prog[name] = (run.prog[name] or 0) + math.max(math.floor(tonumber(amount) or 1), 1)
	end
end

function Payday:onPlayerEvent(plr: Player?, event: string, amount: number?)
	if plr then self:onEvent(plr.Name, event, amount) end
end

-- every closed trade: P&L, liquidations, and the side-job events (the same
-- definitions as Retention:onTradeClosed, so a Studio run counts them too)
function Payday:onTradeClosed(closed: any)
	local run = self.run
	if not run or typeof(closed) ~= "table" or typeof(closed.position) ~= "table" then return end
	local pos = closed.position
	local name = tostring(pos.openedBy or "")
	if name == "" then return end
	local net = tonumber(closed.net) or 0
	run.net[name] = (run.net[name] or 0) + net
	if closed.liquidated then
		run.liquidated[name] = run.liquidated[name] or self:_day()
		return
	end
	if net <= 0 then return end
	local R = Config.RETENTION or {}
	self:onEvent(name, "closeGreen", 1)
	if pos.side == -1 then self:onEvent(name, "closeShortGreen", 1) end
	if (tonumber(closed.pctOnMargin) or 0) >= (tonumber(R.BIG_CLOSE_PCT) or 50) then self:onEvent(name, "bigClose", 1) end
	if (tonumber(pos.leverage) or 1) >= (tonumber(R.HIGH_LEVER) or 50) then self:onEvent(name, "highLeverGreen", 1) end
end

function Payday:onArrestStep(step: string, payload: any)
	local run = self.run
	if not run or step ~= "jail" or typeof(payload) ~= "table" then return end
	local name = tostring(payload.target or "")
	if name ~= "" then run.arrested[name] = run.arrested[name] or self:_day() end
end

-- sample the meter (and everyone's share of it) a few times a second
function Payday:tick(dt: number)
	local run = self.run
	if not run or not (self.round and self.round.running) then return end
	self._acc += dt
	if self._acc < 0.5 then return end
	self._acc = 0
	local heat = self.heat
	if not heat then return end
	local v = tonumber(heat:get()) or 0
	if v > run.heatPeak then run.heatPeak = v end
	if typeof(heat.contrib) == "table" then
		for name, n in pairs(heat.contrib) do
			local x = tonumber(n) or 0
			if x > (run.contribPeak[name] or 0) then run.contribPeak[name] = x end
		end
	end
end

-- ─────────────────────────────────────────────────────────────────────
-- the sheet
-- ─────────────────────────────────────────────────────────────────────
local function pct(v: number): number
	return math.floor(v / threshold() * 100 + 0.5)
end

local function nameList(set: { [string]: any }): string
	local out = {}
	for n in pairs(set) do table.insert(out, n) end
	table.sort(out)
	return table.concat(out, ", ")
end

function Payday:sheetFor(name: string, summary: any, paid: boolean): any
	local run = self.run or ({ roster = {}, boss = false, arrested = {}, liquidated = {}, net = {},
		heatPeak = 0, contribPeak = {}, side = {}, prog = {} } :: any)
	local cfg = P()
	local survived = summary.survived == true
	local days = math.max(math.floor(tonumber(summary.daysSurvived) or 0), 0)
	local overflow = math.max(math.floor(tonumber(summary.overflow) or 0), 0)
	local cashPerDay = tonumber(Config.CASH_PER_DAY) or 2500
	local rate = tonumber(Config.CASH_OVERFLOW_RATE) or 0.04
	local diff = (self.round and self.round.difficulty) or {}
	local lines, mults = {}, {}
	local function line(id: string, icon: string, text: string, detail: string, cash: number, ok: boolean, kind: string?)
		table.insert(lines, { id = id, icon = icon, text = text, detail = detail,
			cash = math.floor(cash), ok = ok, kind = kind or (if icon == "+" then "bonus" else "base") })
	end

	-- the work
	local finalDay = math.floor(tonumber(summary.finalDay) or days)
	line("days", tostring(days), "Days survived",
		("%d × %s%s"):format(days, Format.money(cashPerDay),
			if survived or days == 0 then "" else (". Day %d does not count."):format(finalDay)),
		days * cashPerDay, days > 0, "base")
	line("over", "%", "Over the quota",
		if overflow > 0 then ("%d%% of %s left over on the last day"):format(math.floor(rate * 100 + 0.5), Format.money(overflow))
			else "Nothing left over on the last day",
		overflow * rate, overflow > 0, "base")
	line("boss", "+", "Beat the Margin Call",
		if run.boss then ("Day %d."):format(run.bossDay or 0) else "Nobody beat one this run.",
		tonumber(cfg.BOSS_CASH) or 0, run.boss)
	local anyArrest = next(run.arrested) ~= nil
	local hotAt = (tonumber(cfg.HOT_AT) or 0.6) * threshold()
	line("hot", "+", "Ran hot, stayed free",
		if anyArrest then ("%s was arrested."):format(nameList(run.arrested))
			elseif run.heatPeak >= hotAt then ("Heat reached %d%%. Nobody was arrested."):format(pct(run.heatPeak))
			else ("Heat peaked at %d%%. It pays from %d%%."):format(pct(run.heatPeak), pct(hotAt)),
		tonumber(cfg.HOT_FREE_CASH) or 0, (not anyArrest) and run.heatPeak >= hotAt)
	local job = run.side[name]
	if job then
		local got = run.prog[name] or 0
		local target = math.max(tonumber(job.target) or 1, 1)
		line("side", "+", "Side job: " .. tostring(job.text),
			if got >= target then "Personal. Done." else ("Personal. %d of %d."):format(math.min(got, target), target),
			tonumber(job.cash) or 0, got >= target)
	end
	local mine = run.contribPeak[name] or 0
	local cleanUnder = (tonumber(cfg.CLEAN_UNDER) or 0.5) * threshold()
	line("clean", "+", "Clean hands",
		if mine < cleanUnder then ("Personal. Your Heat never passed %d%%."):format(pct(cleanUnder))
			else ("Personal. Your Heat reached %d%%."):format(pct(mine)),
		tonumber(cfg.CLEAN_CASH) or 0, days > 0 and mine < cleanUnder)
	if #run.roster >= 2 then
		local best, bestNet = nil, 0
		for _, n in ipairs(run.roster) do
			local v = run.net[n] or 0
			if v > bestNet then best, bestNet = n, v end
		end
		line("mvp", "+", "Best trader on the floor",
			if best == name then ("Personal. Most profit closed: %s."):format(Format.money(bestNet))
				elseif best then ("Personal. %s closed the most: %s."):format(best, Format.money(bestNet))
				else "Personal. Nobody closed in profit.",
			tonumber(cfg.MVP_CASH) or 0, best == name)
	end
	if run.arrested[name] then
		line("legal", "−", "Legal fees",
			("Arrested on day %d. The lawyer bills you, not the firm."):format(run.arrested[name]),
			-(tonumber(cfg.LEGAL_FEES) or 0), true, "neg")
	end

	local subtotal = 0
	for _, l in ipairs(lines) do
		if l.ok then subtotal += l.cash end
	end
	subtotal = math.max(subtotal, 0)

	-- the multipliers
	local diffMult = tonumber(diff.payoutMult) or 1
	table.insert(mults, { id = "difficulty", text = tostring(diff.label or diff.id or "Difficulty"),
		detail = "Difficulty", x = diffMult, ok = true })
	local bell = tonumber(((Config :: any).RUN or {}).SURVIVED_MULT) or 1.6
	table.insert(mults, { id = "bell", text = "Made it to the bell",
		detail = if survived then "Survived every day of the run" else ("The firm folded on day %d"):format(finalDay),
		x = bell, ok = survived })
	local anyBust = next(run.liquidated) ~= nil
	table.insert(mults, { id = "nobust", text = "Nobody went bust",
		detail = if anyBust then ("%s was liquidated"):format(nameList(run.liquidated)) else "No one was liquidated",
		x = tonumber(cfg.NO_BUST_MULT) or 1, ok = (not anyBust) and days > 0 })

	local product = 1
	local eq = { Format.money(subtotal) }
	for _, m in ipairs(mults) do
		if m.ok then
			product *= m.x
			local xs = string.format("%.2f", m.x)
			xs = string.gsub(xs, "0+$", "")
			xs = string.gsub(xs, "%.$", "")
			table.insert(eq, "× " .. xs)
		end
	end
	local total = math.max(math.floor(subtotal * product), 0)

	return {
		v = 1,
		at = os.time(),
		paid = paid,
		player = name,
		survived = survived,
		ending = summary.ending,
		day = finalDay,
		dayCap = math.floor(tonumber(summary.dayCap) or finalDay),
		daysSurvived = days,
		finalBank = math.floor(tonumber(summary.bank) or 0),
		quota = math.floor(tonumber(summary.quota) or 0),
		shortfall = math.floor(tonumber(summary.shortfall) or 0),
		difficulty = tostring(diff.label or diff.id or ""),
		partySize = #run.roster,
		lines = lines,
		subtotal = subtotal,
		mults = mults,
		total = total,
		equation = table.concat(eq, " "),
	}
end

-- every roster player's sheet, by name. Ends the run's tracking.
function Payday:issue(summary: any, paid: boolean): { [string]: any }
	local out = {}
	if typeof(summary) ~= "table" then return out end
	local names = (self.run and self.run.roster) or {}
	if #names == 0 then
		for _, plr in ipairs(Players:GetPlayers()) do table.insert(names, plr.Name) end
	end
	for _, n in ipairs(names) do
		local ok, sheet = pcall(function() return self:sheetFor(n, summary, paid) end)
		if ok then out[n] = sheet else warn("[Payday] " .. n .. ": " .. tostring(sheet)) end
	end
	self.run = nil
	return out
end

return Payday
