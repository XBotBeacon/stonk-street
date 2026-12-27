--!nonstrict
--[[
	Pranks — the things that happen TO the players (Services/Pranks.luau).

	Everything is measured on the real character in the Play session: the
	applied HumanoidDescription (does it carry the costume's asset id, the
	head, the scale) and what is left after the bell. Rolled rows go through
	t.fortuneLand, so Fortune's telegraph, the quiet land and Main's wiring
	are all under test; the trade-driven face goes through Trade's own
	closed listeners, so Main's wiring is under test there too.

	  rows        seven PRANK_* colour rows, cosmetic, quiet, tier 0
	  clown       the row lands quiet; the big feet go on; the banner names
	              the victim; the bell takes them off
	  laundry     trousers off, poop undies on, all back at the bell
	  tail        the banner goes to everybody but the victim (alone: the
	              victim gets NOTHING IS WRONG WITH YOUR BACK)
	  casual      everybody in a costume, off on its own timer
	  stack       three at once; the middle one comes off and the other two
	              stay; the bell leaves the original description
	  face        a liquidation puts it on (and toasts the victim), a
	              profitable close takes it off
	  morning     the best day gets the big head at the next opening bell;
	              alone, nobody gets the chain; the chain itself goes on
	  demoted     intern-sized, then back on its timer
	  balloon     over its owner's head, on a string, inert, readable; gone
	              at the bell
	  goblin      an intern in the goblin head, intern-sized, on the bull,
	              till the bell
	  respawn     a new body is a clean body
	  run end     stopping the run takes everything off
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local ROW_IDS = { "PRANK_CASUAL_FRIDAY", "PRANK_TAIL", "PRANK_CLOWN_SHOES", "PRANK_LAUNDRY_DAY",
	"PRANK_GOBLIN_BULL", "PRANK_DEMOTED", "PRANK_BALLOON" }

local function pr(t)
	return t.needService("pranks")
end

local function factory()
	local Services = game:GetService("ServerScriptService").Server.Services
	return require(Services.NpcFactory)
end

local function item(t, key)
	local it = t.Config.NPC_LOOK.ITEMS[key]
	return it and it.id
end

local function desc(hum)
	return hum:GetAppliedDescription()
end

local function hasAsset(hum, id)
	for _, e in ipairs(desc(hum):GetAccessories(true)) do
		if e.AssetId == id then return true end
	end
	return false
end

local function bannerSince(p, id, since)
	for _, e in ipairs(p.bannerLog or {}) do
		if e.id == id and e.at >= since then return e end
	end
	return nil
end

local function wearingHas(p, name, tag)
	return table.find(p:wearing(name), tag) ~= nil
end

local function fresh(t)
	local plr, char, root, hum = t.needCharacter()
	return plr, char, root, hum
end

return {
	suite = "Pranks",
	order = 75,
	tests = {
		{
			name = "the seven prank rows are quiet tier-0 colour rows",
			run = function(t)
				local rows = {}
				for _, e in ipairs(t.Config.COLOUR_EVENTS) do rows[e.id] = e end
				for _, id in ipairs(ROW_IDS) do
					local e = rows[id]
					t.assert(e, "no " .. id .. " in Config.COLOUR_EVENTS")
					t.eq(e.kind, "cosmetic", id .. " kind")
					t.eq(e.quiet, true, id .. " quiet")
					t.eq(e.once, true, id .. " once")
					t.eq(t.Config.EVENT_TIERS[id], 0, id .. " tier")
					t.assert(type(e.telegraph) == "string" and not e.telegraph:find("!"), id .. " telegraph")
					t.assert(type(e.blurb) == "string" and not e.blurb:find("!"), id .. " blurb")
				end
			end,
		},
		{
			name = "clown shoes: a quiet land, the big feet on, a named banner, off at the bell",
			slow = true,
			run = function(t)
				local p = pr(t)
				local plr, _, _, hum = fresh(t)
				t.startRun()
				local mark = os.clock()
				local land = t.fortuneLand("PRANK_CLOWN_SHOES")
				t.eq(land.quiet, true, "the land beat is quiet (Fortune draws no banner)")
				t.waitFor(function() return wearingHas(p, plr.Name, "CLOWN_FEET@CLOWN_SHOES") end, 10, "the shoes never went on")
				t.assert(hasAsset(hum, item(t, "big_feet")), "the applied description has no big feet")
				local b = t.waitFor(function() return bannerSince(p, "PRANK_CLOWN_SHOES", mark) end, 3, "no banner")
				t.log(b.text .. " / " .. b.blurb)
				t.assert(b.text:find("'S SHOES HAVE ARRIVED", 1, true), "banner: " .. b.text)
				t.eq(b.blurb, "They were expensive.", "blurb")
				t.bell()
				t.waitFor(function() return #p:wearing(plr.Name) == 0 end, 10, "still wearing after the bell")
				t.waitFor(function() return not hasAsset(hum, item(t, "big_feet")) end, 5, "the big feet survived the bell")
			end,
		},
		{
			name = "laundry day: trousers off, poop undies on, all back at the bell",
			slow = true,
			run = function(t)
				local p = pr(t)
				local plr, _, _, hum = fresh(t)
				local before = desc(hum)
				local pants, nAcc = before.Pants, #before:GetAccessories(true)
				t.startRun()
				p:laundryDay(plr)
				t.waitFor(function() return wearingHas(p, plr.Name, "POOP_UNDIES@LAUNDRY_DAY") end, 10, "the undies never went on")
				t.assert(hasAsset(hum, item(t, "poop_undies")), "no poop undies in the description")
				t.eq(desc(hum).Pants, 0, "classic trousers while worn")
				t.bell()
				t.waitFor(function() return #p:wearing(plr.Name) == 0 end, 10, "still wearing after the bell")
				t.waitFor(function() return not hasAsset(hum, item(t, "poop_undies")) end, 5, "the undies survived the bell")
				t.eq(desc(hum).Pants, pants, "classic trousers after the bell")
				t.eq(#desc(hum):GetAccessories(true), nAcc, "accessory count after the bell")
			end,
		},
		{
			name = "the tail's banner goes to everybody except the victim",
			slow = true,
			run = function(t)
				local p = pr(t)
				local plr, _, _, hum = fresh(t)
				t.startRun()
				local mark = os.clock()
				p:tail(plr)
				t.waitFor(function() return wearingHas(p, plr.Name, "CAT_TAIL@TAIL") end, 10, "the tail never went on")
				t.assert(hasAsset(hum, item(t, "cat_tail")), "no cat tail in the description")
				local b = t.waitFor(function() return bannerSince(p, "PRANK_TAIL", mark) end, 3, "no banner")
				t.log(("%s / %s -> %s (except %s)"):format(b.text, b.blurb, table.concat(b.to, ","), tostring(b.except)))
				if #Players:GetPlayers() <= 1 then
					t.eq(b.text, "NOTHING IS WRONG WITH YOUR BACK", "the solo banner")
					t.assert(table.find(b.to, plr.Name), "the solo victim was not told nothing is wrong")
				else
					t.eq(b.except, plr.Name, "the banner's exception")
					t.assert(not table.find(b.to, plr.Name), "the victim was told")
					t.eq(#b.to, #Players:GetPlayers() - 1, "everybody else was told")
					t.assert(b.text:find("SOMEBODY HAS PINNED A TAIL ON", 1, true), "banner: " .. b.text)
				end
				t.bell()
				t.waitFor(function() return not hasAsset(hum, item(t, "cat_tail")) end, 10, "the tail survived the bell")
			end,
		},
		{
			name = "casual friday dresses everybody and undresses on its timer",
			slow = true,
			run = function(t)
				local p = pr(t)
				local plr = fresh(t)
				t.startRun()
				local mark = os.clock()
				local n = p:casualFriday(3)
				t.assert(n >= 1, "casualFriday dressed nobody")
				t.waitFor(function()
					for _, w in ipairs(p:wearing(plr.Name)) do
						if w:find("@CASUAL_FRIDAY", 1, true) then return true end
					end
					return false
				end, 10, "nothing went on for casual friday")
				t.log(table.concat(p:wearing(plr.Name), ", "))
				local b = bannerSince(p, "PRANK_CASUAL_FRIDAY", mark)
				t.assert(b and b.text == "IT IS CASUAL FRIDAY", "no IT IS CASUAL FRIDAY banner")
				-- "It is Tuesday." most days; "It is, for once, actually Friday." on a (UTC) Friday
				t.assert(b.blurb:match("^It is[ ,]") ~= nil, "blurb: " .. tostring(b.blurb))
				t.waitFor(function() return #p:wearing(plr.Name) == 0 end, 12, "casual friday never ended")
			end,
		},
		{
			name = "three at once: the middle one comes off, the others stay, the bell leaves the original",
			slow = true,
			timeout = 60,
			run = function(t)
				local p = pr(t)
				local plr, _, _, hum = fresh(t)
				local base = desc(hum)
				local baseHead, baseAcc = base.Head, #base:GetAccessories(true)
				t.startRun()
				t.assert(p:wear(plr, "POOP_CHAIN", "CHAIN"), "the chain did not go on")
				t.assert(p:wear(plr, "CLOWN_FEET", "CLOWN_SHOES"), "the shoes did not go on")
				t.assert(p:wear(plr, "UGLY_FACE", "FACE"), "the face did not go on")
				t.eq(table.concat(p:wearing(plr.Name), ","), "POOP_CHAIN@CHAIN,CLOWN_FEET@CLOWN_SHOES,UGLY_FACE@FACE", "stack")
				t.assert(p:take(plr.Name, "CLOWN_SHOES"), "take(CLOWN_SHOES) took nothing")
				t.eq(table.concat(p:wearing(plr.Name), ","), "POOP_CHAIN@CHAIN,UGLY_FACE@FACE", "stack after the middle came off")
				t.assert(not hasAsset(hum, item(t, "big_feet")), "the shoes are still on")
				t.assert(hasAsset(hum, item(t, "poop_chain")), "the chain came off with the shoes")
				t.eq(desc(hum).Head, t.Config.NPC_LOOK.HEADS.ugly, "the face came off with the shoes")
				t.bell()
				t.waitFor(function() return #p:wearing(plr.Name) == 0 end, 10, "still wearing after the bell")
				t.waitFor(function() return desc(hum).Head == baseHead end, 5, "the head is not the original")
				t.eq(#desc(hum):GetAccessories(true), baseAcc, "accessories after the bell")
			end,
		},
		{
			name = "liquidation face: on at a liquidation with a toast, off at the next profitable close",
			slow = true,
			run = function(t)
				local p = pr(t)
				local plr, _, _, hum = fresh(t)
				local trade = t.needService("trade")
				local baseHead = desc(hum).Head
				t.startRun()
				local mark = os.clock()
				local function close(net, liq)
					local c = { position = { openedBy = plr.Name, assetId = "BTC", leverage = 50, side = 1 },
						net = net, pctOnMargin = -1, liquidated = liq }
					for _, fn in ipairs(trade.closedListeners) do fn(c) end
				end
				close(-1000, true)
				t.waitFor(function() return wearingHas(p, plr.Name, "UGLY_FACE@FACE") or wearingHas(p, plr.Name, "MEME_HEAD@FACE") end,
					10, "no face after a liquidation")
				local head = desc(hum).Head
				t.assert(head == t.Config.NPC_LOOK.HEADS.ugly or head == t.Config.NPC_LOOK.HEADS.meme,
					"the head is " .. tostring(head))
				local toast = nil
				for _, e in ipairs(p.toastLog) do
					if e.at >= mark and e.to == plr.Name then toast = e end
				end
				t.assert(toast and toast.text == "YOU LOOK HOW THAT FELT.", "no YOU LOOK HOW THAT FELT. toast")
				close(-200, false)
				t.wait(0.5)
				t.assert(#p:wearing(plr.Name) == 1, "a losing close took the face off")
				close(500, false)
				t.waitFor(function() return #p:wearing(plr.Name) == 0 end, 10, "a profitable close left the face on")
				t.waitFor(function() return desc(hum).Head == baseHead end, 5, "the head is not the original")
			end,
		},
		{
			name = "the best day gets the big head next morning; alone, nobody gets the chain",
			slow = true,
			timeout = 60,
			run = function(t)
				local p = pr(t)
				local plr, _, _, hum = fresh(t)
				local round = t.needService("round")
				local baseHead = desc(hum).HeadScale
				-- OCT6 F1: the debrief is a chance each morning, at a time in a
				-- window; this test wants it certain and at MORNING_DELAY
				local PRC = t.Config.PRANKS
				local saved = { PRC.BIG_HEAD_CHANCE, PRC.MORNING_CHANCE, PRC.MORNING_WINDOW }
				t.cleanup(function() PRC.BIG_HEAD_CHANCE, PRC.MORNING_CHANCE, PRC.MORNING_WINDOW = saved[1], saved[2], saved[3] end)
				PRC.BIG_HEAD_CHANCE, PRC.MORNING_CHANCE, PRC.MORNING_WINDOW = 1, 1, nil
				t.startRun()
				round.dayTrades = { { who = plr.Name, net = 4200 } }
				t.bell()
				t.eq(p.bigHeadFor, plr.Name, "tomorrow's big head")
				if #Players:GetPlayers() <= 1 then
					t.eq(p.chainFor, nil, "a chain for a room of one")
				end
				local mark = os.clock()
				t.nextDay()
				t.waitFor(function() return wearingHas(p, plr.Name, "BIG_HEAD@BIG_HEAD") end,
					t.Config.PRANKS.MORNING_DELAY + 10, "the big head never went on")
				local scale = desc(hum).HeadScale
				t.log(("head scale %.2f -> %.2f"):format(baseHead, scale))
				t.near(scale / baseHead, 2.4, 0.05, "head scale ratio (NpcFactory BIG_HEAD)")
				local b = bannerSince(p, "PRANK_BIG_HEAD", mark)
				t.assert(b and b.text:find("'S HEAD HAS GOT BIGGER", 1, true), "no big head banner")
				-- the chain itself (the room-of-two half cannot be staged with one player)
				mark = os.clock()
				t.assert(p:chain(plr.Name), "chain() did not go on")
				t.assert(hasAsset(hum, item(t, "poop_chain")), "no poop chain in the description")
				local c = bannerSince(p, "PRANK_CHAIN", mark)
				t.assert(c and c.text:find("IS WEARING THE CHAIN TODAY", 1, true) and c.blurb == "Yesterday was noted.",
					"chain banner: " .. tostring(c and c.text))
				t.bell()
				t.waitFor(function() return #p:wearing(plr.Name) == 0 end, 10, "still wearing after the bell")
				t.waitFor(function() return math.abs(desc(hum).HeadScale - baseHead) < 0.01 end, 5, "the head stayed big")
			end,
		},
		{
			name = "demoted: intern-sized, then promoted back on its timer",
			slow = true,
			run = function(t)
				local p = pr(t)
				local plr, char, _, hum = fresh(t)
				local F = factory()
				local h0 = F.bodyHeight(char)
				local s0 = desc(hum).HeightScale
				t.startRun()
				p:demoted(plr, 2.5)
				t.waitFor(function() return wearingHas(p, plr.Name, "SHRUNK@DEMOTED") end, 10, "never demoted")
				t.wait(0.3)
				local h1 = F.bodyHeight(char)
				t.log(("%.2f -> %.2f studs"):format(h0, h1))
				t.assert(h1 < h0 * 0.65, ("demoted to %.2f of %.2f studs; want under 65%%"):format(h1, h0))
				t.waitFor(function() return #p:wearing(plr.Name) == 0 end, 10, "never promoted back")
				t.wait(0.3)
				-- the scale is exact; the measured height is not, because the idle
				-- animation moves the head and feet (measured 6.27-6.55 standing still)
				t.eq(desc(hum).HeightScale, s0, "HeightScale after the promotion")
				t.near(F.bodyHeight(char), h0, 0.45, "height after the promotion")
			end,
		},
		{
			name = "the balloon floats over its owner on a string, inert and readable, gone at the bell",
			slow = true,
			run = function(t)
				local p = pr(t)
				local plr, char, root = fresh(t)
				t.startRun()
				t.assert(p:balloon(plr), "balloon() sent nothing")
				local m = p.balloons[plr.Name]
				t.assert(m and m.Parent, "no balloon model")
				t.wait(2.5)
				local ball = m:FindFirstChild("PRK_BalloonBody")
				local hand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
				t.log(("ball %s, hand %s, root %s"):format(t.fmt(ball.Position), t.fmt(hand.Position), t.fmt(root.Position)))
				t.assert(ball.Position.Y > hand.Position.Y + 2, "the balloon is not floating above the hand")
				t.assert(t.geo.flat(ball.Position, root.Position) < 6, "the balloon has drifted off")
				t.assert(ball:FindFirstChildOfClass("RopeConstraint"), "no string")
				for _, d in ipairs(m:GetDescendants()) do
					if d:IsA("BasePart") then
						t.assert(not d.CanCollide and not d.CanQuery and not d.CanTouch, d.Name .. " is not inert")
					end
				end
				local label = m:FindFirstChild("Text", true)
				t.assert(label and label.Text == t.Config.PRANKS.BALLOON.TEXT, "the balloon says " .. tostring(label and label.Text))
				t.assert(label.TextSize >= 14 and not label.TextScaled, "the balloon's words are too small")
				t.eq(p:balloon(plr), nil, "a second balloon for the same person")
				t.bell()
				t.waitFor(function() return m.Parent == nil end, 5, "the balloon outlived the bell")
			end,
		},
		{
			name = "the goblin climbs the bull, intern-sized, and stays till the bell",
			slow = true,
			timeout = 70,
			run = function(t)
				local p = pr(t)
				local s = t.needService("setPieces")
				local F = factory()
				local tpl = game:GetService("ServerStorage").SetPieces:FindFirstChild("INT_Intern")
				t.startRun()
				t.fortuneLand("PRANK_GOBLIN_BULL")
				local rec = t.waitFor(function() return s.sitter end, 3, "no sitter staged")
				t.waitFor(function() return rec.sat end, 45, "the goblin never got onto the bull")
				local m = rec.model
				t.assert(rec.dressed and m:GetAttribute("Goblin") == true, "he is not dressed as a goblin")
				local hum = m:FindFirstChildOfClass("Humanoid")
				t.eq(desc(hum).Head, t.Config.NPC_LOOK.HEADS.goblin, "the goblin head")
				-- measured against an undressed intern standing in the same world
				local probe = tpl:Clone()
				probe:PivotTo(CFrame.new(0, 200, 0))
				probe.Parent = workspace
				local want = F.bodyHeight(probe)
				probe:Destroy()
				local legsFolded = F.bodyHeight(m)
				t.log(("goblin %.2f studs seated, intern %.2f standing"):format(legsFolded, want))
				t.assert(legsFolded <= want + 0.15, ("the goblin is %.2f studs, bigger than an intern (%.2f)"):format(legsFolded, want))
				t.wait(2)
				t.assert(m.Parent, "he got down before the bell")
				t.bell()
				t.waitFor(function() return m.Parent == nil end, 3, "he outlived the bell")
				t.eq(p.goblin, nil, "the goblin record after the bell")
			end,
		},
		{
			name = "a new body is a clean body",
			slow = true,
			timeout = 45,
			run = function(t)
				local p = pr(t)
				local plr, char = fresh(t)
				t.startRun()
				t.assert(p:wear(plr, "CLOWN_FEET", "CLOWN_SHOES"), "the shoes did not go on")
				t.assert(p:balloon(plr), "no balloon")
				plr:LoadCharacter()
				t.waitFor(function() return plr.Character ~= char and plr.Character and plr.Character:FindFirstChildOfClass("Humanoid") end,
					10, "no new character")
				t.waitFor(function() return #p:wearing(plr.Name) == 0 end, 3, "the stack followed the respawn")
				t.eq(p:hasBalloon(plr.Name), false, "the balloon followed the respawn")
				local hum = plr.Character:FindFirstChildOfClass("Humanoid")
				t.wait(1)
				t.assert(not hasAsset(hum, item(t, "big_feet")), "the new body has the big feet")
			end,
		},
		{
			name = "stopping the run takes everything off",
			slow = true,
			run = function(t)
				local p = pr(t)
				local plr, _, _, hum = fresh(t)
				t.startRun()
				t.assert(p:wear(plr, "POOP_UNDIES", "LAUNDRY_DAY"), "the undies did not go on")
				t.assert(p:balloon(plr), "no balloon")
				t.svc.round:stopRun()
				t.waitFor(function() return #p:wearing(plr.Name) == 0 end, 10, "still wearing after stopRun")
				t.waitFor(function() return not p:hasBalloon(plr.Name) end, 3, "the balloon outlived the run")
				t.waitFor(function() return not hasAsset(hum, item(t, "poop_undies")) end, 5, "the undies outlived the run")
				t.eq(p.chainFor, nil, "a chain left over for a run that has ended")
			end,
		},
	},
}
