--!nonstrict
--[[
	Config — the tuning surface, checked for the mistakes that fail silently.

	Every rule here is one Config's own comments say will bite if broken:
	an event with no EVENT_TIERS row is ungated and can land on day one; a
	HEAT_SOURCES key with a typo makes Heat:add warn and add nothing while
	the banner still fires; a cosmetic whose `kind` is not a slot is sold
	and can never be equipped anywhere the shop shows. None of these throw.
	All of them are one table lookup to catch.

	No run, no world, no players: this suite is pure data and runs anywhere.
]]

local function allEvents(C)
	local out = {}
	for _, e in ipairs(C.FORTUNE_EVENTS or {}) do table.insert(out, { src = "FORTUNE_EVENTS", e = e }) end
	for _, e in ipairs(C.COLOUR_EVENTS or {}) do table.insert(out, { src = "COLOUR_EVENTS", e = e }) end
	for _, e in ipairs(C.EVENTS or {}) do table.insert(out, { src = "EVENTS", e = e }) end
	return out
end

return {
	suite = "Config",
	order = 10,
	tests = {
		{
			name = "every fortune, colour and market event has a tier",
			run = function(t)
				local C = t.Config
				local missing = {}
				local count = 0
				for _, row in ipairs(allEvents(C)) do
					count += 1
					local tier = C.eventTierOf(row.e.id)
					if tier == nil then
						table.insert(missing, row.src .. "." .. tostring(row.e.id))
					elseif typeof(tier) ~= "number" or tier ~= math.floor(tier) or tier < 0 or tier > 3 then
						table.insert(missing, ("%s.%s has tier %s (want an integer 0..3)"):format(row.src, row.e.id, tostring(tier)))
					end
				end
				t.log(("%d events checked"):format(count))
				t.assert(count > 20, "suspiciously few events: " .. count)
				t.assert(#missing == 0, "unclassified: " .. table.concat(missing, ", "))
			end,
		},
		{
			name = "event ids are unique across all three tables",
			run = function(t)
				local seen, dup = {}, {}
				for _, row in ipairs(allEvents(t.Config)) do
					local id = row.e.id
					t.assert(typeof(id) == "string" and id ~= "", "an event in " .. row.src .. " has no id")
					if seen[id] then
						table.insert(dup, ("%s (%s and %s)"):format(id, seen[id], row.src))
					end
					seen[id] = row.src
				end
				-- fortune:trigger resolves FORTUNE_EVENTS before COLOUR_EVENTS, so a
				-- duplicate would silently shadow one of them
				t.assert(#dup == 0, "duplicate ids: " .. table.concat(dup, ", "))
			end,
		},
		{
			name = "colour events are cosmetic and ungated",
			run = function(t)
				local C = t.Config
				local bad = {}
				for _, e in ipairs(C.COLOUR_EVENTS or {}) do
					if e.kind ~= "cosmetic" then table.insert(bad, e.id .. " kind=" .. tostring(e.kind)) end
					if C.eventTierOf(e.id) ~= 0 then table.insert(bad, e.id .. " tier=" .. tostring(C.eventTierOf(e.id))) end
				end
				t.assert(#bad == 0, "colour rows must be cosmetic and tier 0: " .. table.concat(bad, ", "))
			end,
		},
		{
			name = "day one is safe on every difficulty",
			run = function(t)
				local C = t.Config
				for _, d in ipairs(C.DIFFICULTIES) do
					t.eq(C.maxEventTier(1, d.id), 0, "maxEventTier(1, " .. d.id .. ")")
					-- and the ramp never goes backwards across a run
					local last = 0
					local cap = (C.RUN and C.RUN.DAYS and C.RUN.DAYS[d.id]) or 7
					for day = 1, cap do
						local tier = C.maxEventTier(day, d.id)
						t.assert(tier >= last, ("%s: tier fell from %d to %d on day %d"):format(d.id, last, tier, day))
						last = tier
					end
				end
			end,
		},
		{
			name = "every heat key an event names is a real HEAT_SOURCES key",
			run = function(t)
				local C = t.Config
				local H = C.HEAT_SOURCES
				local bad = {}
				local function need(key, where)
					if typeof(key) == "string" and typeof(H[key]) ~= "number" then
						table.insert(bad, where .. " -> " .. key)
					end
				end
				for _, e in ipairs(C.FORTUNE_EVENTS) do
					if e.kind == "heat" or e.kind == "lock" then need(e.amount, e.id) end
				end
				need(C.WIRE and C.WIRE.HEAT_OK, "WIRE.HEAT_OK")
				need(C.WIRE and C.WIRE.HEAT_CAUGHT, "WIRE.HEAT_CAUGHT")
				need(C.COFFEE and C.COFFEE.SPITE, "COFFEE.SPITE")
				-- Heat:add ignores unknown keys with a warning and adds nothing
				t.assert(#bad == 0, "unknown heat sources (a silent no-op): " .. table.concat(bad, ", "))
			end,
		},
		{
			name = "margin tiers are ordered and maxLeverageForStake is monotonic",
			run = function(t)
				local C = t.Config
				local tiers = C.MARGIN_TIERS
				for i = 2, #tiers do
					t.assert(tiers[i].maxNotional > tiers[i - 1].maxNotional,
						("tier %d maxNotional %s is not above tier %d's %s"):format(i, t.fmt(tiers[i].maxNotional), i - 1, t.fmt(tiers[i - 1].maxNotional)))
					t.assert(tiers[i].maxLeverage <= tiers[i - 1].maxLeverage,
						("tier %d allows MORE leverage (x%d) than tier %d (x%d)"):format(i, tiers[i].maxLeverage, i - 1, tiers[i - 1].maxLeverage))
				end
				t.eq(tiers[#tiers].maxNotional, math.huge, "last tier must be open-ended")

				local ladder = {}
				for _, l in ipairs(C.LEVERAGE_LADDER) do ladder[l] = true end
				-- a log grid from $100 to $10M, plus every stake chip
				local stakes = {}
				local s = 100
				while s <= 10_000_000 do
					table.insert(stakes, s)
					s = math.floor(s * 1.17) + 1
				end
				for _, chip in ipairs(C.STAKE_STEPS) do table.insert(stakes, chip) end
				table.sort(stakes)
				local prev = math.huge
				for _, stake in ipairs(stakes) do
					local lev = C.maxLeverageForStake(stake)
					t.assert(ladder[lev], ("maxLeverageForStake(%d) = %s, not a ladder rung"):format(stake, t.fmt(lev)))
					t.assert(lev <= prev, ("not monotonic: $%d -> x%d after x%d"):format(stake, lev, prev))
					prev = lev
					-- and the answer is actually legal under the tiers
					local notional = stake * lev
					for _, tier in ipairs(tiers) do
						if notional <= tier.maxNotional then
							t.assert(lev <= tier.maxLeverage or lev == C.LEVERAGE_LADDER[1],
								("$%d x%d = $%d notional exceeds its tier's x%d"):format(stake, lev, notional, tier.maxLeverage))
							break
						end
					end
				end
				t.eq(C.maxLeverageForStake(1_000), 100, "a $1,000 stake gets the top rung")
				t.log(("%d stakes, $1k -> x%d, $20k -> x%d, $1M -> x%d"):format(#stakes,
					C.maxLeverageForStake(1_000), C.maxLeverageForStake(20_000), C.maxLeverageForStake(1_000_000)))
			end,
		},
		{
			name = "quota formula is STARTING_BANK + 40000 * day^1.55 * mult",
			run = function(t)
				local C = t.Config
				for _, d in ipairs(C.DIFFICULTIES) do
					local cap = (C.RUN and C.RUN.DAYS and C.RUN.DAYS[d.id]) or 7
					local prev = -math.huge
					for day = 1, cap + 2 do
						local want = math.floor((C.STARTING_BANK + 40_000 * day ^ 1.55 * d.quotaMult) / 1000 + 0.5) * 1000
						local got = C.getQuota(day, d.quotaMult)
						t.eq(got, want, ("getQuota(%d, %s)"):format(day, d.id))
						t.assert(got > prev, ("%s day %d quota %d does not climb from %d"):format(d.id, day, got, prev))
						prev = got
					end
					-- the bug this anchoring fixed: day one must demand real profit
					t.assert(C.getQuota(1, d.quotaMult) > C.STARTING_BANK,
						d.id .. " day 1 quota is passable by doing nothing")
				end
				t.log("Broker day 1 = " .. C.getQuota(1, 1) .. ", day 7 = " .. C.getQuota(7, 1))
			end,
		},
		{
			name = "every difficulty has a day cap",
			run = function(t)
				local C = t.Config
				for _, d in ipairs(C.DIFFICULTIES) do
					local n = C.RUN.DAYS[d.id]
					t.assert(typeof(n) == "number" and n >= 1, d.id .. " has no RUN.DAYS entry (falls back to DEFAULT_DAYS)")
				end
			end,
		},
		{
			name = "every cosmetic kind is a slot, and ids are unique",
			run = function(t)
				local C = t.Config
				local slots = {}
				for _, s in ipairs(C.COSMETIC_SLOTS) do slots[s.kind] = true end
				local seen, bad = {}, {}
				for _, c in ipairs(C.COSMETICS) do
					if not slots[c.kind] then table.insert(bad, c.id .. " kind=" .. tostring(c.kind)) end
					if seen[c.id] then table.insert(bad, "duplicate id " .. c.id) end
					seen[c.id] = true
					if typeof(c.cost) ~= "number" or c.cost <= 0 then table.insert(bad, c.id .. " cost=" .. tostring(c.cost)) end
				end
				t.log(#C.COSMETICS .. " cosmetics across " .. #C.COSMETIC_SLOTS .. " slots")
				t.assert(#bad == 0, table.concat(bad, ", "))
			end,
		},
		{
			name = "the two places are set and different",
			run = function(t)
				local P = t.Config.PLACES
				t.assert(typeof(P.MENU) == "number" and P.MENU ~= 0, "PLACES.MENU is " .. t.fmt(P.MENU))
				t.assert(typeof(P.GAME) == "number" and P.GAME ~= 0, "PLACES.GAME is " .. t.fmt(P.GAME))
				t.assert(P.GAME ~= P.MENU, "GAME and MENU are the same place: " .. t.fmt(P.GAME))
			end,
		},
		{
			name = "the PA has exactly six lines",
			run = function(t)
				local lines = t.Config.STUNTS and t.Config.STUNTS.PA and t.Config.STUNTS.PA.LINES
				t.assert(typeof(lines) == "table", "Config.STUNTS.PA.LINES missing")
				t.eq(#lines, 6, "PA line count (the shop copy says six)")
				for i, l in ipairs(lines) do
					t.assert(typeof(l) == "string" and #l > 10, ("line %d is %s"):format(i, t.fmt(l)))
				end
			end,
		},
		{
			name = "the FBI boat line sits below the arrest threshold",
			run = function(t)
				local C = t.Config
				local line = C.ENDINGS and C.ENDINGS.FBI_BOAT_HEAT
				t.assert(typeof(line) == "number", "Config.ENDINGS.FBI_BOAT_HEAT missing")
				-- Heat resets at ARREST_THRESHOLD, so a line at or above it can never be met
				t.assert(line > 0 and line < C.ARREST_THRESHOLD,
					("FBI_BOAT_HEAT %s must be inside (0, %s)"):format(t.fmt(line), t.fmt(C.ARREST_THRESHOLD)))
			end,
		},
		{
			name = "the pen and the coffee are priced between the free blessings",
			run = function(t)
				local C = t.Config
				t.assert(C.PEN and typeof(C.PEN.CREDIT) == "number", "Config.PEN.CREDIT missing")
				t.assert(C.COFFEE and typeof(C.COFFEE.BONUS) == "number", "Config.COFFEE.BONUS missing")
				local tip
				for _, e in ipairs(C.FORTUNE_EVENTS) do
					if e.id == "CLIENT_TIP" then tip = e.amount end
				end
				-- the reasoning in Config: coffee (costs somebody 15s) < pen (a reflex) < CLIENT_TIP (free)
				t.assert(C.COFFEE.BONUS <= C.PEN.CREDIT, ("coffee %s > pen %s"):format(t.fmt(C.COFFEE.BONUS), t.fmt(C.PEN.CREDIT)))
				if tip then
					t.assert(C.PEN.CREDIT < tip, ("pen %s is not under CLIENT_TIP %s"):format(t.fmt(C.PEN.CREDIT), t.fmt(tip)))
				end
			end,
		},
	},
}
