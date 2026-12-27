--!nonstrict
--[[
	Shady — the unlisted tickers' three small dishonesties (2026-10-04,
	HANDOFF §2 item 7; shared/ShadyTape).

	  lie        the phone list's sparkline for BLDG / NRML: same length, ends
	             on the real price, smoother, rosier, never far off; an honest
	             ticker's line is returned untouched
	  gap        a fresh Market closing 4000 bars: honest tickers never lose
	             one; shady ones do, at about GAP_CHANCE, never two running;
	             the bar keeps its slot and real numbers (nothing shifts, the
	             SMA has a close to read); every client packet names exactly
	             the bars that went; the join payload carries the flag
	  live gap   the real market: devGap makes NRML's next bar go missing
	  withheld   every headline naming BLDG / NRML (and only those) goes out
	             as [SOURCE WITHHELD] — the feed packet, the Insider Tip, the
	             podium — and the real voice never reaches a client

	The client half (the hole in the overlay chart and on the desk monitors,
	the lie on the phone) is measured in the Client datamodel, see ISSUES.md.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local function tape()
	return require(ReplicatedStorage.Shared.ShadyTape)
end

local function shadyIndices(t)
	local out = {}
	for i, a in ipairs(t.Config.ASSETS) do
		if a.shady then table.insert(out, i) end
	end
	return out
end

local function roughness(s)
	local r = 0
	for k = 2, #s - 1 do r += math.abs(s[k + 1] - 2 * s[k] + s[k - 1]) end
	return r
end

return {
	suite = "Shady",
	order = 97,
	tests = {
		{
			name = "the list sparkline lies a little, and only for the unlisted two",
			run = function(t)
				local T = tape()
				local idx = shadyIndices(t)
				t.eq(#idx, 2, "shady tickers in Config.ASSETS")
				local rng = Random.new(20261004)
				for _, shade in ipairs({ 1, 2 }) do
					local smoother, rosier, worst, meanDev, runs = 0, 0, 0, 0, 300
					for _ = 1, runs do
						local s, v = {}, 100
						for k = 1, 30 do
							v += rng:NextNumber(-1, 1) + (rng:NextNumber() < 0.05 and rng:NextNumber(-6, 6) or 0)
							s[k] = v
						end
						local out = T.lie(s, shade)
						t.eq(#out, #s, "length")
						t.eq(out[#out], s[#s], "the last point is the real price")
						local lo, hi = math.huge, -math.huge
						for _, x in ipairs(s) do lo = math.min(lo, x); hi = math.max(hi, x) end
						local dev = 0
						for k = 1, #s do
							dev = math.max(dev, math.abs(out[k] - s[k]))
							meanDev += math.abs(out[k] - s[k]) / (hi - lo) / #s / runs
						end
						worst = math.max(worst, dev / (hi - lo))
						if roughness(out) < roughness(s) then smoother += 1 end
						if (out[#out] - out[1]) > (s[#s] - s[1]) then rosier += 1 end
					end
					t.log(("shade %d: smoother %d/%d, rosier %d/%d, mean lie %.1f%% of the range, worst point %.0f%%")
						:format(shade, smoother, runs, rosier, runs, meanDev * 100, worst * 100))
					t.assert(smoother >= runs * 0.95, "not smoother often enough: " .. smoother)
					t.eq(rosier, runs, "the minute looked better than it was")
					t.assert(meanDev > 0.02, "it does not lie at all")
					t.assert(worst <= t.Config.SHADY.LIE[shade].MAX + 1e-9,
						("a point lies by %.0f%% of the range — that is not 'a little'"):format(worst * 100))
				end
				-- an honest ticker: the very same table back
				local s = { 1, 2, 3, 2, 1 }
				t.eq(T.lie(s, nil), s, "an honest sparkline is the real one")
				t.eq(T.lie(s, T.shadeOf(1)), s, "asset 1 (" .. t.Config.ASSETS[1].id .. ") is honest")
			end,
		},
		{
			name = "a shady bar goes missing in place: one bar, never two, never an honest one",
			timeout = 60,
			run = function(t)
				local T = tape()
				local live = t.needService("market")
				local Market = getmetatable(live)
				local m = Market.new()
				local packets = {}
				m.phaseEvent = { FireAllClients = function(_, p) table.insert(packets, p) end }
				m:warmUp()
				t.eq(#packets, 0, "the warm-up told the clients about gaps")
				local N = #t.Config.ASSETS
				local BARS = 4000
				local gaps, flagged, twoRunning, lenErr = {}, {}, 0, 0
				for i = 1, N do gaps[i] = 0 end
				local prevGap = {}
				for b = 1, BARS do
					m.model:step(1 / t.Config.MARKET_TICK_RATE)
					m:_accumulate()
					local before = {}
					for i = 1, N do before[i] = #m.candles[i] end
					local nPackets = #packets
					m:_pushCandles()
					local sent = {}
					if #packets > nPackets then
						for _, i in ipairs(packets[#packets].gap) do sent[i] = true end
					end
					for i = 1, N do
						local list = m.candles[i]
						local keep = t.Config.CHART_VISIBLE_CANDLES * 4
						if #list ~= math.min(before[i] + 1, keep) then lenErr += 1 end
						local c = list[#list]
						local g = T.isGap(c)
						if g then
							gaps[i] += 1
							if prevGap[i] then twoRunning += 1 end
							if not (tonumber(c.o) and tonumber(c.h) and tonumber(c.l) and tonumber(c.c)) then
								t.fail("a missing bar lost its numbers (the SMA reads them)")
							end
						end
						if g ~= (sent[i] == true) then flagged[#flagged + 1] = ("bar %d asset %d"):format(b, i) end
						prevGap[i] = g
					end
				end
				for i, a in ipairs(t.Config.ASSETS) do
					local want = T.gapChance(a.shady) * BARS
					t.log(("%-5s shade %s: %d missing bars in %d (expected ~%.0f)"):format(a.id, tostring(a.shady), gaps[i], BARS, want))
					if a.shady then
						t.assert(gaps[i] > 0, a.id .. " never lost a bar")
						local sd = math.sqrt(want)
						t.assert(math.abs(gaps[i] - want) < 4 * sd + 2, a.id .. " rate is off: " .. gaps[i])
					else
						t.eq(gaps[i], 0, a.id .. " (honest) lost a bar")
					end
				end
				t.eq(twoRunning, 0, "two missing bars in a row")
				t.eq(lenErr, 0, "a push that did not add exactly one bar (a gap must not remove or shift one)")
				t.assert(#flagged == 0, "packets disagree with the flags: " .. table.concat(flagged, ", ", 1, math.min(#flagged, 5)))
				-- a joiner's history carries the flag
				local payload = m:initPayload()
				local nrml = live:indexOf("NRML")
				local inPayload = 0
				for _, c in ipairs(payload.assets[nrml].candles) do
					if c.gap == true then inPayload += 1 end
				end
				t.log(("NRML: %d missing bars in the join payload's %d"):format(inPayload, #payload.assets[nrml].candles))
				t.assert(inPayload > 0, "the join payload carries no missing bars")
				-- dev: forced, and refused on an honest ticker
				t.eq(m:devGap(1), "refused: NOT A SHADY TICKER", "devGap on an honest ticker")
				t.eq(m:devGap("NRML"), "the next NRML bar goes missing", "devGap NRML")
				m:_accumulate()
				local last = m.candles[nrml][#m.candles[nrml]]
				m:_pushCandles()
				local now = m.candles[nrml][#m.candles[nrml]]
				t.assert(T.isGap(now) or T.isGap(last), "devGap did not take the next bar")
			end,
		},
		{
			name = "live: NRML's next bar goes missing on the real market",
			run = function(t)
				local T = tape()
				local market = t.needService("market")
				t.startRun()
				local i = market:indexOf("NRML")
				local list = market.candles[i]
				local n0 = #market.gapLog
				t.eq(market:devGap("NRML"), "the next NRML bar goes missing", "devGap")
				t.waitFor(function() return #market.gapLog > n0 end, t.Config.CANDLE_SECONDS * 3 + 2, "no bar went missing")
				local e = market.gapLog[#market.gapLog]
				t.eq(e.asset, i, "the bar that went")
				t.assert(T.isGap(list[#list]) or T.isGap(list[#list - 1]), "the newest NRML bar is not flagged")
				t.log(("NRML bar %d of %d went missing"):format(e.n, #list))
			end,
		},
		{
			name = "every headline naming BLDG or NRML goes out as [SOURCE WITHHELD]",
			run = function(t)
				local T = tape()
				local Headlines = require(ReplicatedStorage.Shared.Headlines)
				local live = t.needService("news")
				local News = getmetatable(live)
				t.eq(T.WITHHELD, "[SOURCE WITHHELD]", "the words")

				-- which entries name them, and no false alarms on the honest ten
				local shady, honest = {}, 0
				for _, class in ipairs({ "SIGNAL", "NOISE" }) do
					for _, e in ipairs(Headlines[class]) do
						local hit = T.namesShady(e.text, e.effects)
						if hit then
							table.insert(shady, { class = class, e = e, id = hit })
						else
							honest += 1
							local up = string.upper(e.text)
							t.assert(not (up:find("BLDG") or up:find("NRML") or up:find("STEADMAN") or up:find("NORMAL INDUSTRIES")),
								"missed: " .. e.text)
						end
					end
				end
				local sig = 0
				for _, s in ipairs(shady) do if s.class == "SIGNAL" then sig += 1 end end
				t.log(("%d headlines name a shady ticker (%d signal), %d do not"):format(#shady, sig, honest))
				t.assert(sig >= 4 and #shady - sig >= 3, "too few headlines about the unlisted two")
				for _, s in ipairs(shady) do
					t.assert(not s.e.text:find("!"), "an exclamation mark: " .. s.e.text)
				end

				-- through a real (stubbed) News: the decided post, the Insider
				-- Tip, and the packet every client gets
				local sent = {}
				local function newsWith(entry)
					local n = News.new()
					n.postEvent = { FireAllClients = function(_, p) table.insert(sent, p) end }
					n._draw = function() return entry end
					n._drawSource = function(self) return self:_sourceById(entry.src) end
					n._active = true
					n._timer = 5
					n:_prepareNext()
					return n
				end
				for _, s in ipairs(shady) do
					local n = newsWith(s.e)
					local rec = n._next
					t.eq(rec.display, T.WITHHELD, "display: " .. s.e.text)
					t.eq(rec.source, "WITHHELD", "source id: " .. s.e.text)
					t.eq(rec.handle, "", "handle: " .. s.e.text)
					t.eq(rec.trueSource, s.e.src, "the server keeps the real voice")
					local tip = n:peekNext()
					t.eq(tip.display, T.WITHHELD, "the Insider Tip reveals the source")
					n:_post()
					local p = sent[#sent]
					t.eq(p.display, T.WITHHELD, "client packet display")
					t.eq(p.source, "WITHHELD", "client packet source")
					t.eq(p.trueSource, nil, "the real voice reached a client")
					t.eq(p.text, s.e.text, "the words themselves are printed")
				end
				-- an honest post keeps its voice
				local plain = Headlines.SIGNAL[1]
				local n = newsWith(plain)
				t.eq(n._next.source, plain.src, "an honest headline's source")
				t.assert(n._next.display ~= T.WITHHELD, "an honest headline was withheld")
				-- the podium never takes a withheld post (it only cuts for TRAMP)
				t.assert(t.Config.SET_PIECES.BROADCAST.SOURCE ~= "WITHHELD", "the podium source is WITHHELD")
			end,
		},
	},
}
