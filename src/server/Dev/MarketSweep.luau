--[[
	MarketSweep — measures MarketModel the way a player sees it.

	Dev-only ModuleScript; nothing in the game requires it. From Edit mode,
	clone ServerScriptService.Server.Dev.MarketSweep, require the clone,
	and call it with overrides:

		f({ seeds = 6, market = { MOMENTUM_GAIN = 0.2 }, tuning = { NOISE_SIGMA = 0.002 } })

	It refreshes the cached Config first, so it always measures the synced files,
	and it SIMULATES THE NEWS FEED (Config.NEWS_INTERVAL, NEWS_SIGNAL_RATIO,
	real Headlines effect sizes x newsSensitivity). Measuring the model without
	news is how the first retune looked healthy on paper and still shipped
	"flat, flat, flat, 6% spike" charts — the news steps were the chart.

	Every number is computed over 30-candle windows, which is exactly what the
	terminal shows (150s of 5s candles).

	  spike  max |candle| / median |candle| in the window. Real 5-minute charts
	         sit around 4-6. Flat-then-spike charts read 15+.
	  span   window range / median |candle|. A random walk of 30 candles is
	         ~10. Much higher means the candles are too small to see next to
	         the moves (the "flat line with a cliff" look).
	  flat   share of candles whose body is under a quarter of the window's
	         mean body. Real ~15%.
	  run    longest same-direction run, avg/max, over the whole day.
	  ac8    lag-8 return autocorrelation. Above ~+0.2 is a cycle.
	  range  whole-day high-low, % of open.
]]
return function(P)
	local RS = game:GetService("ReplicatedStorage")
	local Config = require(RS.Shared.Config)
	do
		local fc = RS.Shared.Config:Clone(); fc.Parent = RS.Shared
		local fresh = require(fc); fc:Destroy()
		for k, v in pairs(fresh) do Config[k] = v end
		Config.MARKET = table.clone(fresh.MARKET)
	end
	if P.patch then P.patch(Config) end
	local saved = {}
	for k, v in pairs(P.market or {}) do saved[k] = Config.MARKET[k]; Config.MARKET[k] = v end
	local c = RS.Shared.MarketModel:Clone(); c.Parent = RS.Shared
	local ok, MM = pcall(require, c); c:Destroy()
	for k, v in pairs(saved) do Config.MARKET[k] = v end
	if not ok then return "require failed: " .. tostring(MM) end
	for k, v in pairs(P.tuning or {}) do MM.TUNING[k] = v end

	-- the real headline pool, flattened to effect lists
	local H = RS.Shared:FindFirstChild("Headlines")
	local pool = {}
	if H and P.news ~= false then
		local hc = H:Clone(); hc.Parent = RS.Shared
		local okH, Heads = pcall(require, hc); hc:Destroy()
		local function scan(t)
			if typeof(t) ~= "table" then return end
			if typeof(t.effects) == "table" then table.insert(pool, t.effects); return end
			for _, v in pairs(t) do scan(v) end
		end
		if okH then scan(Heads) end
		if #pool == 0 then for _, e in ipairs(Config.NEWS_SIGNAL or {}) do table.insert(pool, e.effects) end end
	end
	local idx = {}
	for i, a in ipairs(Config.ASSETS) do idx[a.id] = i end
	local newsMult = P.newsMult or 1

	local HZ, DAY, WARM = 6, 300, 150
	local CS = P.candle or Config.CANDLE_SECONDS
	local WIN = P.window or Config.CHART_VISIBLE_CANDLES
	local out = {}
	for _, di in ipairs(P.diffs or { 1, 2, 3, 4 }) do
		local diff = Config.DIFFICULTIES[di]
		local A = { run = 0, maxrun = 0, range = 0, n = 0, ac8 = 0, spike = 0, span = 0, flat = 0, wn = 0, maxSpike = 0, wave = 0 }
		for seed = 1, (P.seeds or 6) do
			local m = MM.new(Config.ASSETS, seed * 7919 + 13)
			local rng = Random.new(seed)
			m:setDifficulty(diff); m:setDayLength(DAY)
			for _ = 1, WARM * HZ do m:step(1 / HZ) end
			m:startDay()
			local closes, opens, his, los = {}, {}, {}, {}
			for i = 1, #Config.ASSETS do closes[i] = { m.state[i].price } end
			local nextNews = rng:NextNumber(Config.NEWS_INTERVAL.MIN, Config.NEWS_INTERVAL.MAX)
			local pending = {}
			for t = 1, DAY * HZ do
				local now = t / HZ
				if #pool > 0 and now >= nextNews then
					nextNews = now + rng:NextNumber(Config.NEWS_INTERVAL.MIN, Config.NEWS_INTERVAL.MAX) / (diff.eventChanceMult or 1)
					if rng:NextNumber() < Config.NEWS_SIGNAL_RATIO then
						table.insert(pending, { at = now + (Config.NEWS_LEAD_TIME or 4), fx = pool[rng:NextInteger(1, #pool)] })
					end
				end
				for k = #pending, 1, -1 do
					if now >= pending[k].at then
						for id, f in pairs(pending[k].fx) do
							local i = idx[id]
							if i then m:applyShock(i, f * newsMult * (Config.ASSETS[i].newsSensitivity or 1)) end
						end
						table.remove(pending, k)
					end
				end
				m:step(1 / HZ)
				if t % (CS * HZ) == 0 then
					for i, s in ipairs(m.state) do table.insert(closes[i], s.price) end
				end
			end
			for i = 1, #Config.ASSETS do
				local cl = closes[i]
				local n = #cl
				local r = {}
				for k = 2, n do r[k - 1] = math.log(cl[k] / cl[k - 1]) end
				local run, best, lastDir = 0, 0, 0
				for k = 1, #r do
					local dir = r[k] > 0 and 1 or -1
					if dir == lastDir then run += 1 else run = 1 end
					lastDir = dir
					best = math.max(best, run)
				end
				local mean = 0
				for k = 1, #r do mean += r[k] end
				mean /= #r
				local num, den = 0, 0
				for k = 1, #r do den += (r[k] - mean) ^ 2; if k > 8 then num += (r[k] - mean) * (r[k - 8] - mean) end end
				A.ac8 += num / math.max(den, 1e-12)
				local hi, lo = -math.huge, math.huge
				for k = 1, n do hi = math.max(hi, cl[k]); lo = math.min(lo, cl[k]) end
				A.range += (hi - lo) / cl[1] * 100
				A.run += best; A.maxrun = math.max(A.maxrun, best)
				A.n += 1
				-- windows, stepping 10 candles
				for w0 = 1, math.max(#r - WIN + 1, 1), 10 do
					local abs, sum = {}, 0
					local lvl, whi, wlo = 0, 0, 0
					for k = w0, w0 + WIN - 1 do
						local a = math.abs(r[k]); table.insert(abs, a); sum += a
						lvl += r[k]; whi = math.max(whi, lvl); wlo = math.min(wlo, lvl)
					end
					table.sort(abs)
					local med = math.max(abs[math.floor(WIN / 2)], 1e-7)
					local meanAbs = sum / WIN
					local fl = 0
					for _, a in ipairs(abs) do if a < 0.25 * meanAbs then fl += 1 end end
					-- wave: how far the 20-candle average travels, in median
					-- candles. Big means the chart has shape; small means it is
					-- a band of noise however the candles look.
					local cum, lv = {}, 0
					for k = w0, w0 + WIN - 1 do lv += r[k]; table.insert(cum, lv) end
					local smaHi, smaLo = -math.huge, math.huge
					for k = 20, #cum do
						local sm = 0
						for q = k - 19, k do sm += cum[q] end
						sm /= 20
						smaHi = math.max(smaHi, sm); smaLo = math.min(smaLo, sm)
					end
					if smaHi > -math.huge then A.wave += (smaHi - smaLo) / med end
					local sp = abs[WIN] / med
					A.spike += sp; A.maxSpike = math.max(A.maxSpike, sp)
					A.span += (whi - wlo) / med
					A.flat += fl / WIN
					A.wn += 1
				end
			end
		end
		local n, w = A.n, A.wn
		table.insert(out, string.format("%-6s spike %.1f (max %.0f) span %.1f wave %.1f flat %d%% | run %.1f/%d ac8 %+.2f range %.1f%%",
			string.sub(diff.id, 1, 6), A.spike / w, A.maxSpike, A.span / w, A.wave / w, math.floor(A.flat / w * 100), A.run / n, A.maxrun, A.ac8 / n, A.range / n))
	end
	return table.concat(out, "\n")
end
