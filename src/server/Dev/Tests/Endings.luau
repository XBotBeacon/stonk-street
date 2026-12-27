--!nonstrict
--[[
	Endings — which card a run ends on (Round:_ending), on TAINTED runs only.

	This is the one suite that walks a run into a terminal phase, and a
	terminal phase is exactly where Main pays Cash, writes history and pushes
	both leaderboards. So every ending is preceded, on the line before, by
	t.assert(round.devTainted == true) — and the runner's own phase listener
	re-taints on every phase besides. Belt and braces, because the thing
	being protected is Andrew's real profile.

	And it is CHECKED, not assumed: when the player's profile is loaded, its
	cash, run count and history length are read before the ending and again
	after it (read-only — nothing here calls a Save method that writes), and
	must not have moved.

	Heat is set through Heat:accrue with no `who`, so there is no largest
	contributor and it can never turn into an arrest of a real player.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local function profileSnapshot(t)
	local save, plr = t.svc.save, t.player()
	if not (save and plr and save.get) then return nil end
	local p = save:get(plr)
	if not p then return nil end
	return {
		cash = p.cash,
		history = p.history and #p.history or nil,
		runs = p.stats and p.stats.runs or nil,
		lifetime = p.stats and p.stats.lifetimeCash or nil,
		won = p.stats and p.stats.runsWon or nil, -- OCT6 RUNS WON
	}
end

local function assertProfileUntouched(t, before)
	if not before then
		t.log("no loaded profile to compare (no player, or Save degraded)")
		return
	end
	t.wait(1.5)   -- Main's award path runs synchronously in the listener; give it slack anyway
	local after = profileSnapshot(t)
	t.assert(after, "the profile vanished")
	t.eq(after.cash, before.cash, "profile cash after a tainted ending")
	t.eq(after.history, before.history, "profile history length after a tainted ending")
	t.eq(after.runs, before.runs, "profile run count after a tainted ending")
	t.eq(after.lifetime, before.lifetime, "profile lifetimeCash after a tainted ending")
	t.eq(after.won, before.won, "profile runsWon after a tainted ending (a tainted CASHOUT is no win)") -- OCT6 RUNS WON
end

-- Heat to exactly `value` on a fresh run (Broker heatMult is 1.0).
local function heatTo(t, value)
	local heat = t.needService("heat")
	local mult = heat.difficulty and heat.difficulty.heatMult or 1
	heat:accrue(value / mult, "TestRunner", nil)
	t.near(heat:get(), value, 0.01, "Heat before the ending")
end

return {
	suite = "Endings",
	order = 80,
	tests = {
		{
			name = "a hot collapse gets the FBI boat",
			run = function(t)
				local round = t.svc.round
				local line = t.Config.ENDINGS.FBI_BOAT_HEAT
				t.startRun("Broker")
				heatTo(t, line + 10)
				local before = profileSnapshot(t)
				t.assert(round.devTainted == true, "REFUSING to collapse an untainted run")
				round:_collapse()
				local s = round.lastSummary
				t.assert(s, "no summary")
				t.eq(s.ending, "FBI_BOAT", "ending")
				t.eq(s.heatAtEnd, line + 10, "heatAtEnd")
				t.eq(s.survived, false, "survived")
				t.eq(s.daysSurvived, 0, "daysSurvived on day 1")
				t.eq(round.phase, t.Config.PHASE.COLLAPSE, "phase")
				t.eq(round.running, false, "running after the collapse")
				assertProfileUntouched(t, before)
			end,
		},
		{
			name = "a cool collapse is a plain collapse",
			run = function(t)
				local round = t.svc.round
				local line = t.Config.ENDINGS.FBI_BOAT_HEAT
				t.startRun("Broker")
				heatTo(t, line - 1)
				local before = profileSnapshot(t)
				t.assert(round.devTainted == true, "REFUSING to collapse an untainted run")
				round:_collapse()
				t.eq(round.lastSummary.ending, "COLLAPSE", "ending one point under the line")
				t.eq(round.lastSummary.heatAtEnd, line - 1, "heatAtEnd")
				assertProfileUntouched(t, before)
			end,
		},
		{
			name = "the line itself gets the boat",
			run = function(t)
				local round = t.svc.round
				local line = t.Config.ENDINGS.FBI_BOAT_HEAT
				t.startRun("Broker")
				heatTo(t, line)
				t.assert(round.devTainted == true, "REFUSING to collapse an untainted run")
				round:_collapse()
				t.eq(round.lastSummary.ending, "FBI_BOAT", "ending exactly at FBI_BOAT_HEAT")
			end,
		},
		{
			name = "cashing out is the leaving do",
			run = function(t)
				local round = t.svc.round
				t.startRun("Broker")
				heatTo(t, 90)   -- hot, and it must not matter on the winning path
				local before = profileSnapshot(t)
				t.assert(round.devTainted == true, "REFUSING to cash out an untainted run")
				round:_cashOut()
				local s = round.lastSummary
				local want = if t.Config.ENDINGS.LEAVING_DO == false then "CASHOUT" else "LEAVING_DO"
				t.eq(s.ending, want, "ending")
				t.eq(s.survived, true, "survived")
				t.eq(s.daysSurvived, round.day, "daysSurvived on a cash-out")
				t.eq(round.phase, t.Config.PHASE.CASHOUT, "phase")
				t.eq(t.svc.market.frozen, true, "market after the cash-out")
				assertProfileUntouched(t, before)
			end,
		},
		{
			name = "the FBI boat is published for the card",
			run = function(t)
				local out = ReplicatedStorage:FindFirstChild("SetPieceModels")
				t.assert(out, "ReplicatedStorage.SetPieceModels missing")
				local boat = out:FindFirstChild("BOT_FBIBoat")
				t.assert(boat and boat:IsA("Model"), "BOT_FBIBoat is not in SetPieceModels")
				t.assert(#boat:GetDescendants() > 5, "BOT_FBIBoat is nearly empty")
			end,
		},
	},
}
