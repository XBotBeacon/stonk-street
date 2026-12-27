--!nonstrict
--[[
	Mechanics — OCT3 LANE B. GG FRICKING EZ, BOSS FIGHT, IT'S ME IT'S VERA,
	THE CHEST THUMP and the PASS_CHANT emotes, measured on the real thing:
	the shocks the market was actually sent, the Bank before and after, the
	real position's deficit, the joint frames on the real character and on
	the mentor, the crown on the real head.

	  rows        the block exists, no "!", PASS_CHANT delivers with four emotes
	  gg drop     a big win offers SAY IT, the banner names you, the jinxed
	              position's drop is a shock AGAINST your side; once a day
	  gg crown    it survives: the EZ crown on your head; the bull is luck;
	              off at the bell
	  boss        HP = the real deficit; ADD MARGIN posts Bank money and hits
	              by exactly that; the line moves; closing wins; the top-up
	              comes back
	  boss lost   liquidated in the fight: the margin call wins
	  vera        x5, then 100x, then wrong: her name, the face; the move
	              follows her luck; the bull makes her luckier
	  chant       kept beats open the no-miss window; a loss in it is a
	              break-even; a press off the beat does not count
	  mentor      HOT_HAND brings him up and his fist meets his chest
	  emotes      refused without the pass; all four sent to every client to
	              drive, beats on the server clock, a stop (pose: Client datamodel)
	  bell        crown, fight, chant window, emotes: all gone
	  vera run    OCT6 F1: a run without her says nothing all day; a run with
	              her on day 1 at 70 s says nothing before 70 s, HELLO at it,
	              and her first tip waits ARRIVE_LEAD after
]]

local Players = game:GetService("Players")

local function mech(t) return t.needService("mechanics") end

local function recordShocks(t, m)
	local got = {}
	local orig = m.shockHandler
	m.shockHandler = function(assetId, fraction)
		got[assetId] = (got[assetId] or 0) + fraction
		table.insert(got, { assetId, fraction })
	end
	t.cleanup(function() m.shockHandler = orig end)
	return got
end

local function override(t, tbl, key, value)
	local was = tbl[key]
	tbl[key] = value
	t.cleanup(function() tbl[key] = was end)
end

local function lastSent(m, to, kind, state)
	for i = #m.sent, 1, -1 do
		local e = m.sent[i]
		if e.to == to and e.packet.kind == kind and (state == nil or e.packet.state == state) then
			return e.packet
		end
	end
	return nil
end

-- `mark` is an os.clock(): the log is capped, so indices shift
local function sentSince(m, to, kind, mark)
	local out = {}
	for _, e in ipairs(m.sent) do
		if e.clock >= mark and e.to == to and e.packet.kind == kind then table.insert(out, e.packet) end
	end
	return out
end

-- A real position, then its entry moved so it is `lossFrac` of margin down.
local function openDown(t, m, who, lossFrac, lev)
	local trade = t.svc.trade
	local a = t.Config.ASSETS[1]
	local pos, err = trade:openPosition(who, a.id, 1, 1000, lev or 5)
	t.assert(pos, "could not open: " .. tostring(err))
	local exit = trade:_exitPrice(pos)
	pos.entry = exit / (1 - lossFrac / pos.leverage)
	pos.units = (pos.margin * pos.leverage) / pos.entry
	t.cleanup(function() if trade.open[pos.id] then trade:closePosition(pos.id) end end)
	return pos
end

local function fistToChest(char)
	local hand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
	local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
	if not hand or not torso then return math.huge end
	local chest = torso.CFrame * Vector3.new(0, torso.Size.Y * 0.15, -torso.Size.Z / 2)
	return (hand.Position - chest).Magnitude
end

local function fresh(t, m)
	t.startRun()
	m:_clearAll("test")
	table.clear(m.ggSaid)
	table.clear(m.vera)
	m.devChant = {}
	local f = t.svc.fortune
	if f then
		local was = f.bullRubbed
		f.bullRubbed = false
		t.cleanup(function() f.bullRubbed = was end)
	end
	t.cleanup(function() m:_clearAll("test") end)
end

local function hasBang(v, seen)
	seen = seen or {}
	if typeof(v) == "string" then return string.find(v, "!", 1, true) ~= nil end
	if typeof(v) ~= "table" or seen[v] then return false end
	seen[v] = true
	for _, x in pairs(v) do
		if hasBang(x, seen) then return true end
	end
	return false
end

return {
	suite = "Mechanics",
	order = 60,
	tests = {
		{
			name = "rows: the block exists, no exclamation marks, PASS_CHANT delivers with four emotes",
			run = function(t)
				local MC = t.Config.MECHANICS
				t.assert(MC and MC.GG and MC.BOSS and MC.VERA and MC.CHANT, "Config.MECHANICS is incomplete")
				t.assert(not hasBang(MC), "a line in Config.MECHANICS has a '!'")
				t.assert(MC.BOSS.CALL_AT < t.Config.LIQUIDATION_THRESHOLD, "the margin call must come before liquidation")
				t.assert(MC.GG.BULL_DROP_CHANCE < MC.GG.DROP_CHANCE, "the bull must make the jinx kinder")
				local E = require(game:GetService("ServerScriptService").Server.Services.MechanicsEmotes)
				t.eq(#E.ORDER, 4, "four emotes")
				for _, id in ipairs(E.ORDER) do
					local d = E.EMOTES[id]
					t.assert(d and #d.steps >= 2, id .. " has no steps")
					for _, st in ipairs(d.steps) do
						t.assert(E.POSES[st[1]], id .. " names a missing pose " .. tostring(st[1]))
					end
				end
				t.eq(t.Config.robuxDelivers("PASS_CHANT"), true, "PASS_CHANT delivers")
				mech(t)
			end,
		},
		{
			name = "gg: a big win offers SAY IT, the banner names you, and the jinxed drop is a shock against your side",
			timeout = 30,
			run = function(t)
				local m = mech(t)
				local plr = t.needPlayer()
				fresh(t, m)
				local G = t.Config.MECHANICS.GG
				override(t, G, "HIT_FROM", 0.5)
				override(t, G, "HIT_TO", 1.0)
				local shocks = recordShocks(t, m)
				-- a small win is not a big win
				m:onTradeClosed({ position = { openedBy = plr.Name, id = -1 }, net = m:bigWin() - 1, liquidated = false })
				t.assert(m.offers[plr.Name] == nil, "a small win offered SAY IT")
				m:onTradeClosed({ position = { openedBy = plr.Name, id = -1 }, net = m:bigWin(), liquidated = false })
				local o = m.offers[plr.Name]
				t.assert(o, "no offer after a big win")
				local pk = lastSent(m, plr.Name, "gg_offer")
				t.assert(pk and pk.token == o.token, "the SAY IT packet did not go out")
				t.eq(m:ggSay(plr, o.token + 1), false, "a wrong token was accepted")
				m:onTradeClosed({ position = { openedBy = plr.Name, id = -1 }, net = m:bigWin(), liquidated = false })
				o = m.offers[plr.Name]
				local ok = m:ggSay(plr, o.token)
				t.assert(ok, "SAY IT refused")
				local b = m.bannerLog[#m.bannerLog]
				t.log(b.text .. " / " .. b.blurb)
				t.assert(string.match(b.text, "^.+ SAID GG FRICKING EZ$"), "banner: " .. b.text)
				t.eq(b.blurb, "Somebody told them not to say that.", "blurb")
				local j = m.jinx[plr.Name]
				t.assert(j, "no jinx")
				j.force = true
				local pos = openDown(t, m, plr.Name, 0, 5)
				t.waitFor(function() return j.resolved == "dropped" end, 6, "the jinx never dropped")
				t.eq(j.pos.id, pos.id, "the jinx took a different position")
				t.near(j.chance, G.DROP_CHANCE, 1e-9, "chance, no bull")
				t.near(shocks[pos.assetId] or 0, -pos.side * G.DROP_MOVE, 1e-9, "the drop")
				-- once a day
				m:onTradeClosed({ position = { openedBy = plr.Name, id = -1 }, net = m:bigWin() * 2, liquidated = false })
				t.assert(m.offers[plr.Name] == nil, "SAY IT offered twice in one day")
			end,
		},
		{
			name = "gg: it survives, the EZ crown sits on your head, the bull is luck, and it comes off at the bell",
			timeout = 30,
			run = function(t)
				local m = mech(t)
				local plr, char = t.needCharacter()
				fresh(t, m)
				local G = t.Config.MECHANICS.GG
				override(t, G, "JINX_SECONDS", 1.5)
				m:onTradeClosed({ position = { openedBy = plr.Name, id = -1 }, net = m:bigWin(), liquidated = false })
				t.assert(m:ggSay(plr, m.offers[plr.Name].token), "SAY IT refused")
				local j = m.jinx[plr.Name]
				j.force = false
				t.svc.fortune.bullRubbed = true
				openDown(t, m, plr.Name, 0, 5)
				t.waitFor(function() return j.resolved == "held" end, 6, "the jinx never resolved")
				t.near(j.chance, G.BULL_DROP_CHANCE, 1e-9, "chance with the bull")
				local c = m.crowns[plr.Name]
				t.assert(c and c.model and c.model.Parent == char, "no crown on the character")
				local head = char:FindFirstChild("Head")
				local cf, size = c.model:GetBoundingBox()
				t.log(("crown centre %.2f above the head centre, %.2f across (head %.2f)"):format(
					cf.Position.Y - head.Position.Y, size.X, head.Size.X))
				t.assert(cf.Position.Y > head.Position.Y + head.Size.Y * 0.3, "the crown is not on top of the head")
				t.assert(((cf.Position - head.Position) * Vector3.new(1, 0, 1)).Magnitude < 0.5, "the crown is off-centre")
				-- W4 (2026-10-03 playtest): it sits ON the head that is there —
				-- low on the crown of the head, each band segment on its outline
				do
					local HeadFit = require(game:GetService("ReplicatedStorage").Shared.HeadFit)
					local L = HeadFit.landmarks(head)
					local worst, lo = 0, math.huge
					-- batch 12: the Blender crown — its band's inner wall is the
					-- ellipse through the measured outline; measure that ellipse
					-- against the outline all round, and the band's real bottom
					if c.model:GetAttribute("BSMesh") then
						local band = c.model:FindFirstChild("EZC_Band", true) :: BasePart
						t.assert(band, "the mesh crown has no band")
						local lp = head.CFrame:PointToObjectSpace(band.Position)
						lo = lp.Y - band.Size.Y / 2
						local fc, fr = c.model:GetAttribute("FitCentre"), c.model:GetAttribute("FitRadii")
						for _, e in ipairs(HeadFit.ring(head, fc.Y, 48)) do
							local dx, dz = math.sin(e.a), -math.cos(e.a)
							-- the ellipse's distance from the head's axis along this direction
							local px, pz = dx * e.r, dz * e.r
							local ex, ez = (px - fc.X) / fr.X, (pz - fc.Z) / fr.Z
							local k = 1 / math.sqrt(ex * ex + ez * ez)   -- the outline point scaled onto the ellipse
							local gap = (k - 1) * Vector3.new(px - fc.X, 0, pz - fc.Z).Magnitude
							worst = math.max(worst, math.abs(gap))
						end
						t.log(("mesh crown: radii %.2f x %.2f, band %.2f"):format(fr.X, fr.Z, fr.Y))
					end
					for _, p in ipairs(c.model:GetChildren()) do
						if p:IsA("BasePart") and p.Name == "Band" then
							local lp = head.CFrame:PointToObjectSpace(p.Position)
							lo = math.min(lo, lp.Y - p.Size.Y / 2)
							local a = math.atan2(lp.X, -lp.Z)
							local ring = HeadFit.ring(head, lp.Y - p.Size.Y * 0.2, 48)
							local k = math.floor((a % (2 * math.pi)) / (2 * math.pi) * 48 + 0.5) % 48 + 1
							local gap = Vector3.new(lp.X, 0, lp.Z).Magnitude - p.Size.Z / 2 - ring[k].r
							worst = math.max(worst, math.abs(gap))
						end
					end
					t.log(("crown band bottom %.2f (head top %.2f, eyes %.2f), worst gap to the head %.3f"):format(lo, L.topY, L.eyeY, worst))
					t.assert(lo < L.topY and lo > L.eyeY + (L.topY - L.eyeY) * 0.3, "the crown does not sit on the crown of the head")
					t.assert(worst < 0.12, ("a crown segment stands %.3f off the head"):format(worst))
				end
				local plate = c.model:FindFirstChild("Plate")
				t.eq(plate and plate.EZ.Text.Text, "EZ", "the plate")
				local model = c.model
				t.bell()
				t.assert(model.Parent == nil, "the crown survived the bell")
				t.assert(m.crowns[plr.Name] == nil, "the crown record survived the bell")
			end,
		},
		{
			name = "boss: HP is the real deficit, ADD MARGIN posts Bank money and hits by exactly that, closing wins",
			timeout = 30,
			run = function(t)
				local m = mech(t)
				local plr = t.needPlayer()
				fresh(t, m)
				local trade, bank = t.svc.trade, t.svc.bank
				local B = t.Config.MECHANICS.BOSS
				local pos = openDown(t, m, plr.Name, 0.72, 5)
				local f = t.waitFor(function() return m.fights[plr.Name] end, 3, "no margin call at -72%")
				local st = lastSent(m, plr.Name, "boss", "start")
				t.assert(st, "the boss bar was not sent")
				local hp, loss, c = m:deficitOf(pos)
				t.log(("loss $%d on $%d collateral: HP $%d (sent $%d)"):format(loss, c, hp, st.hp))
				t.near(hp, loss / B.MAINT - c, 1e-6, "HP formula")
				t.near(st.hp, hp, 0.08 * c, "the HP sent is the deficit")
				-- ADD MARGIN
				local before = bank:balance()
				local amount = m:addAmount(plr.Name)
				t.assert(amount > 0, "nothing to add")
				local h0 = m:deficitOf(pos)
				local ok, msg = m:addMargin(plr)
				local h1 = m:deficitOf(pos)
				t.assert(ok, "ADD MARGIN: " .. tostring(msg))
				t.eq(bank:balance(), before - amount, "the Bank paid it")
				t.eq(pos.topUp, amount, "the position holds it")
				t.near(h0 - h1, amount, 1, "the hit is what was posted")
				local hit = lastSent(m, plr.Name, "boss", nil)
				t.assert(hit and (hit.state == "update" or hit.state == "won") and hit.why == "MARGIN", "no MARGIN hit sent")
				-- the line really moved: at a loss of 0.9 x margin the old line would have gone
				local exit = trade:_exitPrice(pos)
				pos.entry = exit / (1 - 0.95 / pos.leverage)
				t.eq(trade:checkLiquidations(), 0, "liquidated although the top-up covers it")
				-- close: the fight is won, and the top-up comes back with what is left
				local b0 = bank:balance()
				local closed = trade:closePosition(pos.id)
				t.near(bank:balance() - b0, math.max(1000 + amount + closed.net, 0), 1, "the close paid back margin + top-up + net")
				t.waitFor(function() return f.state == "won" end, 3, "the fight did not end")
				local won = lastSent(m, plr.Name, "boss", "won")
				t.eq(won and won.text, "MARGIN CALL HAS BEEN DEFEATED", "won text")
				t.eq(won and won.blurb, "It will be back.", "won blurb")
			end,
		},
		{
			name = "boss: liquidated in the fight means the margin call wins",
			timeout = 20,
			run = function(t)
				local m = mech(t)
				local plr = t.needPlayer()
				fresh(t, m)
				local trade = t.svc.trade
				local pos = openDown(t, m, plr.Name, 0.7, 5)
				local f = t.waitFor(function() return m.fights[plr.Name] end, 3, "no margin call")
				local exit = trade:_exitPrice(pos)
				pos.entry = exit / (1 - 0.97 / pos.leverage)
				t.assert(trade:checkLiquidations() >= 1, "it was not liquidated")
				t.waitFor(function() return f.state == "lost" end, 3, "the fight did not end as lost")
				t.assert(lastSent(m, plr.Name, "boss", "lost"), "no lost card sent")
			end,
		},
		{
			name = "vera: x5, then 100x, then wrong with her name; the move follows her luck; the bull makes her luckier",
			slow = true,
			timeout = 45,
			run = function(t)
				local m = mech(t)
				local plr = t.needPlayer()
				fresh(t, m)
				local V = t.Config.MECHANICS.VERA
				override(t, V, "DELAY", 1)
				local shocks = recordShocks(t, m)
				t.cleanup(function() t.svc.trade:closeAllFor(plr.Name) end)
				-- 1: helpful
				local tip = m:veraTip(plr, 1)
				local pk = lastSent(m, plr.Name, "vera", "tip")
				t.log("1: " .. pk.text)
				t.eq(pk.mood, "ok", "stage 1 mood")
				t.assert(string.find(pk.text, "x5", 1, true), "stage 1 is not x5: " .. pk.text)
				local ok, msg = m:veraAnswer(plr, tip.token, true, true)
				t.assert(ok, "follow 1: " .. tostring(msg))
				local p1 = t.svc.trade.open[tip.position]
				t.assert(p1 and p1.assetId == tip.asset and p1.side == tip.side and p1.leverage == 5, "the position is not the tip")
				t.near(tip.chance, V.STAGES[1].RIGHT, 1e-9, "stage 1 chance")
				t.waitFor(function() return tip.landed end, 4, "tip 1 never moved")
				t.near(shocks[tip.asset] or 0, tip.side * V.STAGES[1].MOVE, 1e-9, "right: the move goes her way")
				-- 2: worse
				local tip2 = m:veraTip(plr, 2)
				pk = lastSent(m, plr.Name, "vera", "tip")
				t.log("2: " .. pk.text)
				t.assert(string.find(pk.text, "100x", 1, true), "stage 2 is not 100x")
				local before = shocks[tip2.asset] or 0
				t.svc.fortune.bullRubbed = true
				t.assert(m:veraAnswer(plr, tip2.token, true, false), "follow 2")
				t.near(tip2.chance, V.STAGES[2].RIGHT + V.BULL_BONUS, 1e-9, "the bull makes her luckier")
				local _, lev = m:tipOrder(tip2)
				t.eq(t.svc.trade.open[tip2.position].leverage, lev, "stage 2 leverage")
				t.log(("stage 2 opened x%d at $%d"):format(lev, tip2.stake))
				t.waitFor(function() return tip2.landed end, 4, "tip 2 never moved")
				t.near((shocks[tip2.asset] or 0) - before, -tip2.side * V.STAGES[2].MOVE, 1e-9, "wrong: the move goes against")
				-- 3: wrong
				local mark = os.clock()
				local tip3 = m:veraTip(plr, 3)
				t.waitFor(function() return lastSent(m, plr.Name, "vera", "tip") and lastSent(m, plr.Name, "vera", "tip").token == tip3.token end,
					5, "the third tip never came")
				local lines = {}
				for _, p in ipairs(sentSince(m, plr.Name, "vera", mark)) do
					table.insert(lines, p.text)
					t.eq(p.mood, "wrong", "stage 3 mood")
				end
				t.log("3: " .. table.concat(lines, " | "))
				t.eq(lines[1], "It's me.", "she says it")
				t.eq(lines[2], "It's Verity.", "she says her name")
				t.assert(m:_veraOf(plr.Name).wrong, "her face did not go wrong")
				t.assert(m:veraAnswer(plr, tip3.token, false), "ignore 3")
				t.eq(m:_veraOf(plr.Name).said[#m:_veraOf(plr.Name).said], "I'll ask again.", "ignored, wrong")
			end,
		},
		{
			name = "chant: kept beats open the no-miss window, a loss in it books at break-even, a press off the beat does not count",
			timeout = 30,
			run = function(t)
				local m = mech(t)
				local plr = t.needPlayer()
				fresh(t, m)
				local trade, bank = t.svc.trade, t.svc.bank
				local CH = t.Config.MECHANICS.CHANT
				-- a losing position held from before the window
				local pos = openDown(t, m, plr.Name, 0.3, 5)
				task.spawn(function() m:startChant(true) end)
				local c = t.waitFor(function() return m.chant and m.chant.state == "beats" and m.chant end, 3, "no beat")
				local start = lastSent(m, plr.Name, "chant", "start")
				t.assert(start and start.beats == CH.BEATS, "the beat packet")
				t.eq(m:chantHit(plr, 1, c.t0 - 1), false, "a press a second early counted")
				for k = 1, CH.BEATS do
					t.eq(m:chantHit(plr, k, c.t0 + (k - 1) * c.period + 0.05), true, "beat " .. k)
				end
				t.eq(m:chantHit(plr, 2, c.t0 + c.period), false, "the same beat counted twice")
				t.waitFor(function() return c.state == "done" end, CH.LEAD + CH.BEATS * CH.PERIOD + 3, "never judged")
				t.assert(c.won, ("kept %d of %d"):format(c.kept or -1, c.total or -1))
				t.assert(trade.mods.noMiss, "no window")
				local res = lastSent(m, plr.Name, "chant", "result")
				t.eq(res.mine, CH.BEATS, "your count")
				local b0 = bank:balance()
				local closed = trade:closePosition(pos.id)
				t.eq(closed.net, 0, "a loss in the window is not a break-even")
				t.eq(closed.noMiss, true, "the close is not marked")
				t.near(bank:balance() - b0, 1000, 0.5, "the margin came back whole")
				-- nobody keeps it: no window
				trade.mods.noMiss = nil
				task.spawn(function() m:startChant(true) end)
				local c2 = t.waitFor(function() return m.chant ~= c and m.chant and m.chant.state == "beats" and m.chant end, 3, "no second beat")
				t.waitFor(function() return c2.state == "done" end, CH.LEAD + CH.BEATS * CH.PERIOD + 3, "never judged")
				t.eq(c2.won, false, "won with no beats")
				t.assert(trade.mods.noMiss == nil, "a window with no beats")
			end,
		},
		{
			name = "mentor: HOT_HAND brings him up for the chest thump, and his fist meets his chest",
			slow = true,
			timeout = 60,
			run = function(t)
				local m = mech(t)
				t.needService("setPieces")
				fresh(t, m)
				t.svc.fortune:trigger("HOT_HAND")
				local c = t.waitFor(function() return m.chant and m.chant.state == "beats" and m.chant end, 25, "the beat never started")
				t.assert(c.mentor and c.mentor.Parent, "no mentor on the floor")
				local best = math.huge
				for _ = 1, 30 do
					best = math.min(best, fistToChest(c.mentor))
					task.wait(0.1)
				end
				t.log(("the mentor's fist came within %.2f studs of his chest"):format(best))
				t.assert(best < 1.0, ("the fist never reached the chest (%.2f)"):format(best))
				t.waitFor(function() return c.state == "done" end, 15, "never judged")
			end,
		},
		{
			name = "emotes: refused without the pass; all four are driven on every client, beat, and stop",
			slow = true,
			timeout = 60,
			run = function(t)
				local m = mech(t)
				local plr, char = t.needCharacter()
				fresh(t, m)
				local E = require(game:GetService("ServerScriptService").Server.Services.MechanicsEmotes)
				local CH = t.Config.MECHANICS.CHANT
				override(t, CH, "EMOTE_SECONDS", 2.5)
				m.devChant[plr.Name] = nil
				t.eq((m:emote(plr, "CHEST_THUMP")), false, "an emote played without the pass")
				m.devChant[plr.Name] = true
				--[[
					A player's pose is drawn by every CLIENT (a Transform does not
					replicate), so the server cannot see the arm move. What it can
					measure: every client was told to drive this body with this
					emote, the server's clock landed its beats, and the stop went
					out. The pose itself is measured in the Client datamodel
					(ISSUES.md) and on the mentor, whom the server also drives.
				]]
				for _, id in ipairs(E.ORDER) do
					local mark = os.clock()
					t.assert(m:emote(plr, id), id .. " refused")
					local h = m.emoting[plr.Name]
					local go = sentSince(m, plr.Name, "emote_drive", mark)
					t.assert(#go >= 1 and go[#go].id == id and go[#go].model == char, id .. ": the clients were not told to drive this body")
					t.wait(1.5)
					t.log(("%s: %d beats in 1.5 s"):format(id, h.beats))
					-- B20 (2026-10-04): a player joining now is told to drive it too
					local joinMark = os.clock()
					t.assert(m:_sendLiveEmotes(plr) >= 1, id .. ": nothing re-sent for a joiner")
					local re = sentSince(m, plr.Name, "emote_drive", joinMark)
					local mine = nil
					for _, pk in ipairs(re) do if pk.serial == h.serial then mine = pk end end
					t.assert(mine and mine.id == id and mine.model == char and mine.rejoin == true, id .. ": the joiner's packet is wrong")
					t.assert(mine.seconds < (go[#go].seconds or 0) - 1, id .. ": the joiner's packet does not carry the time left")
					if E.EMOTES[id].steps[1].beat or E.EMOTES[id].steps[2].beat then
						t.assert(h.beats >= 1, id .. " landed no beat")
					end
					local stopMark = os.clock()
					h.stop()
					local st = sentSince(m, plr.Name, "emote_drive", stopMark)
					t.assert(#st >= 1 and st[#st].stop == true and st[#st].serial == h.serial, id .. ": no stop sent")
					local after = os.clock()
					m:_sendLiveEmotes(plr)
					for _, pk in ipairs(sentSince(m, plr.Name, "emote_drive", after)) do
						t.assert(pk.serial ~= h.serial, id .. ": a stopped emote is still sent to joiners")
					end
				end
			end,
		},
		{
			name = "bell: the crown, the fight, the window and an emote are all gone",
			timeout = 30,
			run = function(t)
				local m = mech(t)
				local plr, char = t.needCharacter()
				fresh(t, m)
				m:crown(plr.Name)
				openDown(t, m, plr.Name, 0.72, 5)
				t.waitFor(function() return m.fights[plr.Name] end, 3, "no fight")
				t.svc.trade.mods.noMiss = { untilAt = os.clock() + 60, from = os.clock() }
				m.devChant[plr.Name] = true
				t.assert(m:emote(plr, "THE_BELL"), "no emote")
				local h = m.emoting[plr.Name]
				local mark = os.clock()
				t.bell()
				t.assert(char:FindFirstChild("MECH_EZCrown") == nil, "crown")
				t.assert(next(m.fights) == nil, "fight")
				t.assert(t.svc.trade.mods.noMiss == nil, "window")
				t.assert(not h.alive, "emote")
				t.assert(#sentSince(m, plr.Name, "clear", mark) >= 1, "no clear packet")
			end,
		},
		{
			name = "vera run: not every run, never the first minute, HELLO when she arrives, tips after",
			timeout = 30,
			run = function(t)
				local m = mech(t)
				local dir = t.svc.director
				if not (dir and dir.forceRun) then t.skip("no live director") end
				local plr = t.needPlayer()
				local V = t.Config.MECHANICS.VERA
				t.cleanup(function() dir.runForce = nil end)
				local function said(mark: number): { string }
					local out = {}
					for _, p in ipairs(sentSince(m, plr.Name, "vera", mark)) do
						if p.state == "say" then table.insert(out, tostring(p.text)) end
					end
					return out
				end
				-- 1. a run she is not in: 200 s into day 1, not a word, no ball
				dir:forceRun({ vera = false })
				t.startRun()
				t.eq(dir:runPlan().vera, nil, "the forced plan has VERA")
				local mark = os.clock()
				m.dayStart = os.clock() - 200
				m:_tickVera()
				local v = m:_veraOf(plr.Name)
				t.assert(v.absent, "her record does not know she is not here")
				t.eq(#said(mark), 0, "she spoke on a run she is not in: " .. table.concat(said(mark), " / "))
				t.assert(not v.greeted and v.tip == nil, "greeted or tipped on a run she is not in")
				t.bell()
				-- 2. a run she arrives on day 1 at 70 s
				dir:forceRun({ vera = { day = 1, at = 70 } })
				t.startRun()
				local pv = dir:runPlan().vera
				t.assert(pv and pv.day == 1 and pv.at == 70, "the forced arrival was not planned")
				mark = os.clock()
				m.dayStart = os.clock() - 40
				m:_tickVera()
				v = m:_veraOf(plr.Name)
				t.eq(v.arriveAt, 70, "her arrival time")
				t.assert(not v.greeted and #said(mark) == 0, "she spoke before she arrived")
				t.assert(v.at[1] >= 70 + V.ARRIVE_LEAD - 0.01, ("her first tip is due at %.0f s, before arrival + lead"):format(v.at[1]))
				m.dayStart = os.clock() - 71
				m:_tickVera()
				t.assert(v.greeted, "she did not arrive at her time")
				local lines = said(mark)
				t.eq(lines[1], V.HELLO, "her first line")
				t.eq(v.tip, nil, "a tip came with the greeting")
				t.bell()
			end,
		},
		{
			name = "vera ball: comes in from the lift, hops, bounces off a wall, sits on the tipped player's desk, goes wrong, gone at the bell",
			slow = true,
			timeout = 75,
			run = function(t)
				local m = mech(t)
				local plr, char, root = t.needCharacter()
				fresh(t, m)
				local V = t.Config.MECHANICS.VERA
				override(t, V, "TIP_SECONDS", 60)
				t.cleanup(function() t.svc.trade:closeAllFor(plr.Name) end)
				local ball = m.veraBall
				t.assert(ball, "no VERA ball installed")
				t.assert(m.trading, "not trading")
				-- a player at a desk
				local sp = t.svc.setPieces
				local desks = sp and sp:_desks() or {}
				if #desks == 0 then t.skip("no desks") end
				local top = desks[#desks].top
				local stand = top.Position + top.CFrame.LookVector * (top.Size.Z / 2 + 2.2)
				root.CFrame = CFrame.lookAt(Vector3.new(stand.X, root.Position.Y, stand.Z), Vector3.new(top.Position.X, root.Position.Y, top.Position.Z))
				-- greeted: she comes in
				local v = m:_veraOf(plr.Name)
				v.greeted = true
				v.at = { 1e9, 1e9, 1e9 }   -- no tip of her own in the middle of this
				local model = t.waitFor(function() return ball.model end, 2, "she never came in")
				local body = model:FindFirstChild("Body")
				t.eq(body.Shape, Enum.PartType.Ball, "not a sphere")
				t.assert(not body.CanCollide and not body.CanTouch and not body.CanQuery and body.Anchored, "she can touch people")
				t.eq(body.CollisionGroup, "BS_Actors", "collision group")
				local face = body:FindFirstChild("Face")
				t.assert(face and face:IsA("SurfaceGui"), "no face")
				for _, d in ipairs(face:GetDescendants()) do
					if d:IsA("GuiObject") then
						t.eq(d.Size.X.Offset + d.Size.Y.Offset + d.Position.X.Offset + d.Position.Y.Offset, 0, d.Name .. " sized in offset")
					end
				end
				local lift = sp and sp.liftOut
				if lift then
					t.assert((Vector3.new(body.Position.X, 0, body.Position.Z) - Vector3.new(lift.X, 0, lift.Z)).Magnitude < 4, "she did not come out of the lift")
				end
				-- 2026-10-04 (owner): she is VERITY and carries NO sign. Her name
				-- comes in a bubble as she arrives. Nothing pixel-sized on her.
				for _, d in ipairs(model:GetDescendants()) do
					t.assert(not d:IsA("BillboardGui"), "a pixel BillboardGui on her: " .. d.Name)
				end
				t.assert(model:FindFirstChild("NameSign") == nil and model:FindFirstChild("SignStick") == nil, "she still carries a sign")
				local said = ball.said or {}
				t.assert(#said >= 1 and said[#said].text == "It's me. It's Verity.", "she did not say her name as she came in")
				-- 2026-10-04: SONG_ID is the bank's verity-greeting, played through
				-- the bank as she arrives (trimmed). 2026-10-05: global, not on
				-- her ball (the owner: sounds came "from random places")
				local song = ball.song
				t.assert(song and song:IsA("Sound") and song.Parent, "no greeting as she arrived")
				t.assert(not song:FindFirstAncestorWhichIsA("BasePart"), "her greeting is positional: " .. song:GetFullName())
				t.eq(V.SONG_ID, t.Config.SOUND_BANK["verity-greeting"].id, "the song slot")
				t.eq(song:GetAttribute("BSBank"), "verity-greeting", "the greeting is the bank's")
				t.assert(song.PlaybackRegionsEnabled, "the greeting is not trimmed")
				-- (2026-10-04 L2: the sign checks went with the sign; they read an
				-- undefined `sign` every frame)
				local h0 = ball.hops
				t.wait(2.5)
				t.assert(ball.hops >= h0 + 3, ("she is not hopping (%d hops)"):format(ball.hops - h0))
				-- a wall: put her 3 studs off the east wall, heading into it
				local ray = workspace:Raycast(Vector3.new(3, 1.2, 0), Vector3.new(120, 0, 0), ball.params)
				if ray then
					local w0 = ball.walls
					ball.hop, ball.seat, ball.seatPlan, ball.goDesk, ball.restUntil = nil, nil, nil, nil, 0
					ball.wanderDesk = 99
					ball.pos = Vector3.new(ray.Position.X - 3, (ball:_ground(Vector3.new(ray.Position.X - 3, 1, 0)) or 0) + 1, 0)
					ball.heading = Vector3.new(1, 0, 0)
					t.waitFor(function() return ball.walls > w0 end, 3, "she never met the wall")
					t.wait(1.2)
					t.assert(ball.pos.X < ray.Position.X - 0.5, ("she went through the wall (x %.1f, wall %.1f)"):format(ball.pos.X, ray.Position.X))
					t.assert(ball.heading.X < 0, "she did not bounce back")
					t.log(("wall %s at x %.1f: bounced, now x %.1f heading %.2f"):format(ray.Instance.Name, ray.Position.X, ball.pos.X, ball.heading.X))
				end
				-- a tip: she goes and sits on that player's desk
				local tip = m:veraTip(plr, 1)
				t.waitFor(function() return ball.target == plr.Name end, 2, "she did not take the tip")
				local seat = t.waitFor(function() return ball.seat end, 25, "she never sat on the desk")
				local want = ball:deskOf(plr.Name)
				t.eq(seat, want, "she sat on the wrong desk")
				local lp = seat.CFrame:PointToObjectSpace(body.Position)
				t.assert(math.abs(lp.X) <= seat.Size.X / 2 and math.abs(lp.Z) <= seat.Size.Z / 2, "she is not over the desk top")
				local bottom = ball.pos.Y - body.Size.Y / 2
				t.near(bottom, seat.Position.Y + seat.Size.Y / 2, 0.12, "she is not sitting on the top")
				local look = body.CFrame.LookVector
				local toPlr = Vector3.new(root.Position.X - body.Position.X, 0, root.Position.Z - body.Position.Z).Unit
				t.assert(Vector3.new(look.X, 0, look.Z).Unit:Dot(toPlr) > 0.8, "she is not facing them")
				t.log(("sat on %s at (%.2f, %.2f) of the top, %d hops so far"):format(seat.Parent.Parent.Name, lp.X, lp.Z, ball.hops))
				t.assert(m:veraAnswer(plr, tip.token, false), "ignore")
				t.waitFor(function() return ball.target == nil end, 2, "she stayed after the tip")
				t.waitFor(function() return ball.seat == nil end, 6, "she never hopped down")
				-- wrong: the sphere's face goes wrong with hers
				t.eq(ball.wrong, false, "wrong too early")
				local tip3 = m:veraTip(plr, 3)
				t.waitFor(function() return ball.wrong end, 2, "her sphere face did not go wrong")
				t.assert(body.Color ~= Color3.fromRGB(255, 214, 10), "the yellow did not sour")
				local eye = face:FindFirstChild("EyeL", true)
				t.assert(eye.Size.Y.Scale > 0.25, "the eyes did not go long")
				t.eq(model:GetAttribute("Wrong"), true, "Wrong attribute")
				-- batch 12: the modelled face swapped with her
				local skin = model:FindFirstChild("VeraMesh", true)
				if skin then
					t.eq(skin:FindFirstChild("VER_EyesWrong", true).Transparency, 0, "the wrong eyes are not showing")
					t.eq(skin:FindFirstChild("VER_Eyes", true).Transparency, 1, "the normal eyes still show")
					t.eq(skin:FindFirstChild("VER_Body", true).Color, body.Color, "the mesh did not sour")
					t.log("VERA is the Blender mesh; the wrong face is showing")
				end
				t.waitFor(function() return ball.seat end, 25, "she never sat for the wrong tip")
				-- the bell
				t.bell()
				t.wait(0.2)
				t.assert(ball.model == nil and model.Parent == nil, "still there after the bell")
				t.assert(workspace:FindFirstChild("MECH_VeraBall") == nil, "a sphere is left in the workspace")
				t.wait(0.6)
				t.assert(workspace:FindFirstChild("MECH_VeraBall") == nil, "she came back after the bell")
				local _ = tip3
			end,
		},
		{
			-- B6 (2026-10-04, L2): she landed on whatever a ray hit first (a
			-- monitor, a keyboard) and nothing checked the hop's arc. 200 hops
			-- PLANNED by her own code on the real map (wander, to a random desk,
			-- down off it), each one checked independently: what is under the
			-- landing, what is inside her sphere there, and a spherecast along
			-- every segment of the arc.
			name = "vera ball: 200 hops on the real map, 0 landings on a monitor/keyboard, 0 arcs through a part",
			timeout = 120,
			run = function(t)
				local m = mech(t)
				local VB = require(game:GetService("ServerScriptService").Server.Services.MechanicsVera)
				local ball = VB.new({ trading = false, setPieces = m.setPieces or t.svc.setPieces })
				t.cleanup(function() ball:destroy() end)
				ball:_exclude()
				local home = ball:_spawnAt()
				ball.home, ball.pos = home, home
				ball.heading = Vector3.new(0, 0, -1)
				local floorY = home.Y - 1
				local desks = ball:_desks()
				t.assert(#desks > 0, "no desks")
				local params = RaycastParams.new()
				params.FilterType = Enum.RaycastFilterType.Exclude
				params.FilterDescendantsInstances = ball.params.FilterDescendantsInstances
				local op = OverlapParams.new()
				op.FilterType = Enum.RaycastFilterType.Exclude
				op.FilterDescendantsInstances = ball.params.FilterDescendantsInstances
				-- what is really inside her sphere (geometry, not bounding boxes)
				local probe = Instance.new("Part")
				probe.Shape = Enum.PartType.Ball
				probe.Size = Vector3.one * 1.7
				probe.Anchored, probe.CanCollide, probe.CanQuery = true, false, false
				local function solid(p: BasePart): boolean
					return p.Transparency < 0.95 and p.CollisionGroup ~= "BS_Actors"
				end
				local rng = Random.new(20261004)
				local hops, bad, arcs, deskLandings, up = 0, {}, {}, 0, 0
				local onTop = nil
				local goal, goalTries = nil, 0
				local i = 0
				while hops < 200 and i < 4000 do
					i += 1
					ball.hop, ball.seatPlan, ball.restUntil = nil, nil, 0
					if onTop and rng:NextNumber() < 0.7 then
						ball.seat = onTop
						ball:_hopDown()
					elseif goal then
						-- heading for a desk, as she does: hop by hop until she is up
						goalTries += 1
						ball.goDesk = goal
						ball:_toward(goal, "desk")
						if goalTries > 60 or ball.goDesk == nil then goal = nil end
					else
						ball:_wanderHop()
						if i % 4 == 0 then
							-- the nearest desk she is not on, as she would pick one to visit
							local best, bd = nil, math.huge
							for _, dk in ipairs(desks) do
								local dd = (Vector3.new(dk.Position.X, 0, dk.Position.Z) - Vector3.new(ball.pos.X, 0, ball.pos.Z)).Magnitude
								if dd < bd and rng:NextNumber() < 0.8 then best, bd = dk, dd end
							end
							goal, goalTries = best, 0
						end
					end
					if ball.hop and string.find(ball.hop.why, ":up", 1, true) then goal = nil end
					-- her floor path is computed off the Heartbeat: let it land
					if not ball.hop and ball.pathing then t.wait(0.05) end
					local h = ball.hop
					if h then
						hops += 1
						local to = h.to
						-- what she lands on
						local r = workspace:Raycast(to + Vector3.new(0, 0.5, 0), Vector3.new(0, -3, 0), params)
						local under = r and r.Instance
						local name = under and under.Name or "nothing"
						if name:match("^CRT_") or name:match("^KBD_") then
							table.insert(bad, ("hop %d on %s"):format(hops, under:GetFullName()))
						elseif name ~= "DSK_Top" and math.abs((to.Y - 1) - floorY) > 0.6 then
							table.insert(bad, ("hop %d on %s at y %.2f"):format(hops, name, to.Y - 1))
						end
						probe.CFrame = CFrame.new(to)
						for _, p in ipairs(workspace:GetPartsInPart(probe, op)) do
							if solid(p) then
								table.insert(bad, ("hop %d lands inside %s"):format(hops, p:GetFullName()))
								break
							end
						end
						-- the arc, segment by segment
						local n = 24
						local prev = h.from
						for k = 1, n do
							local nxt = VB.arcAt(h.from, h.to, h.h, k / n)
							local dir = nxt - prev
							if dir.Magnitude > 1e-3 then
								local hit = workspace:Spherecast(prev, 0.8, dir, params)
								if hit and solid(hit.Instance) then
									table.insert(arcs, ("hop %d (%s) passes through %s"):format(hops, h.why, hit.Instance:GetFullName()))
									break
								end
							end
							prev = nxt
						end
						onTop = if name == "DSK_Top" then under else nil
						if onTop then deskLandings += 1 end
						if string.find(h.why, ":up", 1, true) then up += 1 end
						ball.pos = h.to
					end
				end
				t.log(("%d hops in %d plans (%d refused), %d on desk tops (%d up-hops); %d bad landings, %d arcs through parts"):format(
					hops, i, ball.refused or 0, deskLandings, up, #bad, #arcs))
				for k = 1, math.min(#bad, 5) do t.log(bad[k]) end
				for k = 1, math.min(#arcs, 5) do t.log(arcs[k]) end
				t.assert(hops >= 200, "she could not find 200 hops")
				t.assert(deskLandings >= 5, "she never got up onto a desk")
				t.eq(#bad, 0, "landings on a monitor, keyboard or something solid")
				t.eq(#arcs, 0, "hop arcs through a part")
			end,
		},
	},
}
