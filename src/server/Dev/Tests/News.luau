--!nonstrict
--[[
	News — OCT3 PLAYTEST W5: the Floor Desk (the TV's LIVE segment).

	  pool       60+ bulletins; unique; no "!"; none of the banned words;
	             ALL CAPS; short enough for the LIVE card; never in a feed pool
	  cadence    a fresh News instance (its remote stubbed, so no client is
	             spammed) driven through 20 simulated 300 s trading days at
	             30 Hz: every bulletin gap inside MIN..MAX, the first one by
	             MAX, every two posts at least GAP apart, a podium-source post
	             at least TV_GAP from any bulletin, the feed still posting, and
	             every feed countdown kept exactly once it was set
	  live       the real service in a real (tainted) run: a bulletin airs
	             within MAX seconds of trading and SetPieces cuts the TV for it
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BANNED = { "bet", "wager", "gamble", "jackpot", "spin", "casino" }

local function newsClass(t)
	local live = t.svc.news
	t.assert(live, "no news service")
	return getmetatable(live)
end

return {
	suite = "News",
	order = 95,
	tests = {
		{
			name = "pool: the Floor Desk bulletins",
			run = function(t)
				local Headlines = require(ReplicatedStorage.Shared.Headlines)
				local list = Headlines.BULLETIN
				t.assert(type(list) == "table", "Headlines.BULLETIN missing")
				t.assert(#list >= 60, "only " .. #list .. " bulletins")
				local seen = {}
				local longest = 0
				for i, s in ipairs(list) do
					t.assert(type(s) == "string" and #s > 10, "bulletin " .. i .. " is not a line")
					t.assert(not seen[s], "duplicate: " .. s)
					seen[s] = true
					t.assert(not s:find("!"), "an exclamation mark: " .. s)
					t.assert(s == string.upper(s), "not ALL CAPS: " .. s)
					local low = string.lower(s)
					for _, w in ipairs(BANNED) do
						t.assert(not low:find("%f[%a]" .. w .. "%f[%A]"), "banned word '" .. w .. "': " .. s)
					end
					longest = math.max(longest, #s)
				end
				t.assert(longest <= 80, "longest bulletin is " .. longest .. " chars (card holds ~80 on two lines)")
				t.assert(Headlines.pool("SIGNAL", "DESK") == nil and Headlines.pool("NOISE", "DESK") == nil,
					"the Floor Desk leaked into a feed pool")
				local desk
				for _, s in ipairs(t.Config.NEWS_SOURCES) do
					if s.id == "DESK" then desk = s end
				end
				t.assert(desk and (desk.weight or 1) == 0, "Config.NEWS_SOURCES has no weight-0 DESK row")
				t.log(("%d bulletins, longest %d chars"):format(#list, longest))
			end,
		},
		{
			name = "cadence: 20-35 s, never on top of each other",
			timeout = 60,
			run = function(t)
				local News = newsClass(t)
				local NB = t.Config.NEWS_BULLETIN
				t.assert(NB and NB.MIN == 20 and NB.MAX == 35, "Config.NEWS_BULLETIN is not 20-35")
				local podium = t.Config.SET_PIECES.BROADCAST.SOURCE
				local DT = 1 / 30
				local DAY = 300
				local EPS = DT * 1.5

				local gaps, minPair, minPodium = {}, math.huge, math.huge
				local bulletins, feeds, podiumFeeds = 0, 0, 0
				local promiseErr, promises = 0, 0
				local tradingSeconds = 0

				for day = 1, 20 do
					local n = News.new()
					n.postEvent = { FireAllClients = function() end }   -- no client sees the simulation
					n:onPhase(t.Config.PHASE.TRADING, { timeLeft = DAY })
					local promised = n._elapsed + n._timer
					local seenLog = 0
					local elapsed = 0
					while elapsed < DAY do
						n:tick(DT)
						elapsed += DT
						while seenLog < #n.airLog do
							seenLog += 1
							local e = n.airLog[seenLog]
							if e.kind == "feed" then
								promises += 1
								promiseErr = math.max(promiseErr, math.abs(e.at - promised))
								promised = n._elapsed + n._timer
							end
						end
						if n._tradingLeft <= t.Config.NEWS_LEAD_TIME + 1 then break end
					end
					tradingSeconds += elapsed

					local log = n.airLog
					local lastB = nil
					local bTimes = {}
					for _, e in ipairs(log) do
						if e.kind == "bulletin" then
							bulletins += 1
							table.insert(bTimes, e.at)
							if lastB then table.insert(gaps, e.at - lastB)
							else t.assert(e.at <= NB.MAX + EPS, ("day %d: first bulletin at %.2f s"):format(day, e.at)) end
							lastB = e.at
						else
							feeds += 1
							if e.source == podium then podiumFeeds += 1 end
						end
					end
					for i = 2, #log do
						minPair = math.min(minPair, log[i].at - log[i - 1].at)
					end
					for _, e in ipairs(log) do
						if e.kind == "feed" and e.source == podium then
							for _, b in ipairs(bTimes) do
								minPodium = math.min(minPodium, math.abs(e.at - b))
							end
						end
					end
				end

				local lo, hi = math.huge, -math.huge
				for _, g in ipairs(gaps) do lo = math.min(lo, g) hi = math.max(hi, g) end
				t.log(("%d bulletins over %.0f s: gaps %.2f-%.2f s; %d feed posts (%d podium source); closest pair %.2f s; podium post to bulletin %.2f s; %d feed countdowns, worst drift %.3f s")
					:format(bulletins, tradingSeconds, lo, hi, feeds, podiumFeeds, minPair, minPodium, promises, promiseErr))
				t.assert(#gaps >= 150, "too few bulletin gaps: " .. #gaps)
				t.assert(lo >= NB.MIN - EPS and hi <= NB.MAX + EPS, ("bulletin gaps %.2f-%.2f, want %d-%d"):format(lo, hi, NB.MIN, NB.MAX))
				t.assert(minPair >= NB.GAP - EPS, ("two posts %.2f s apart (GAP %d)"):format(minPair, NB.GAP))
				t.assert(minPodium >= NB.TV_GAP - EPS, ("a %s post %.2f s from a bulletin (TV_GAP %d)"):format(podium, minPodium, NB.TV_GAP))
				t.assert(promiseErr <= EPS, ("a feed countdown moved by %.3f s"):format(promiseErr))
				-- the feed yields but keeps going: at least 60% of its nominal rate
				local nominal = tradingSeconds / ((t.Config.NEWS_INTERVAL.MIN + t.Config.NEWS_INTERVAL.MAX) / 2)
				t.assert(feeds >= nominal * 0.6, ("feed posted %d, nominal %.0f"):format(feeds, nominal))
			end,
		},
		{
			name = "live: a bulletin airs on the real floor and the TV cuts",
			slow = true,
			timeout = 75,
			run = function(t)
				t.startRun()
				local news, sp = t.svc.news, t.svc.setPieces
				local NB = t.Config.NEWS_BULLETIN
				local fxBefore = #(sp.fxLog or {})
				local e = t.waitFor(function()
					for _, x in ipairs(news.airLog) do
						if x.kind == "bulletin" then return x end
					end
					return nil
				end, NB.MAX + 5, "no bulletin within MAX seconds of trading")
				t.log(("first bulletin at %.2f s of trading"):format(e.at))
				local cut = false
				for i = fxBefore + 1, #(sp.fxLog or {}) do
					if sp.fxLog[i].kind == "bulletin" then cut = true end
				end
				t.assert(cut, "SetPieces did not cut the TV to the podium for it")
				local rec
				for _, r in ipairs(news:recentHeadlines(4)) do
					if r.source == "DESK" then rec = r break end
				end
				t.assert(rec and rec.signal == nil and rec.bulletin == nil and rec.handle == "@FloorDeskLive",
					"the client view of a bulletin is wrong")
			end,
		},
	},
}
