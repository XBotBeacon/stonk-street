--!nonstrict
--[[
	Bathroom — THE BATHROOM, the only event that takes a News surface off
	the floor and the only one with a second beat.

	Four separate claims, and each has a way to be quietly wrong:

	  * the paper shuts and PRINTS the closed edition (a blank page reads as a
	    bug), and reopens only at the next PREP;
	  * the bathroom is really SHUT (owner, 2026-09-29: "Make it add a
	    barrier. You can't use the bathroom."): a row of cones with hazard tape
	    across the doorway, a sign that actually says something, an invisible
	    collidable barrier in the gap that a ray walking in hits, a banner on
	    the shut and another on the reopen — all of it outlasting the bell
	    (it follows the NEWSPAPER surface, not the banner) and gone at PREP;
	  * nobody is locked in: a player inside when it shuts is put outside the
	    doorway;
	  * the accusation lands `accuse` seconds later and names somebody who is
	    actually on the roster, by username, rendered as the display name —
	    and a bell inside those seconds cancels it, including when the NEXT
	    day is already trading, which is what the day token is for.

	Doorway geometry (measured in Edit, 2026-09-29): the gap in the
	bathroom's south wall, x 38..44 at z 13..15, lintel from y 8.2; the office
	is the -z side.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PhysicsService = game:GetService("PhysicsService")
local Names = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Names"))

local SIGN_AT = Vector3.new(36.5, 3.6, 12.965)
local DOOR_X0, DOOR_X1, DOOR_FACE = 38, 44, 13
local HOLD = (tonumber(require(ReplicatedStorage.Shared.Config).EVENT_BANNER_HOLD) or 4) + 0.5

local function row(t, id)
	for _, e in ipairs(t.Config.FORTUNE_EVENTS) do
		if e.id == id then return e end
	end
	t.fail("no FORTUNE_EVENTS row " .. id)
end

local function stageOne(t, name)
	return t.geo.stageNamed(name)[1]
end

local function bannerSince(sp, id, since)
	for _, e in ipairs(sp.bannerLog or {}) do
		if e.id == id and e.at >= since then return e end
	end
	return nil
end

-- A ray walking into the doorway from the office, 3 studs up: what does it hit?
local function doorwayRay(t)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local list = {}
	for _, p in ipairs(t.players()) do
		if p.Character then table.insert(list, p.Character) end
	end
	params.FilterDescendantsInstances = list
	return workspace:Raycast(Vector3.new((DOOR_X0 + DOOR_X1) / 2, 3, DOOR_FACE - 4), Vector3.new(0, 0, 8), params)
end

return {
	suite = "Bathroom",
	order = 40,
	tests = {
		{
			name = "the paper shuts, prints the closed edition, and reopens at PREP",
			run = function(t)
				local news = t.needService("news")
				local bank, round = t.svc.bank, t.svc.round
				t.startRun()
				t.assert(news:isSurfaceEnabled("NEWSPAPER"), "the paper was already shut at the start of a run")
				local def = row(t, "BATHROOM")
				t.eq(def.shuts, "NEWSPAPER", "BATHROOM.shuts")

				local before = bank:balance()
				local land = t.fortuneLand("BATHROOM")
				t.eq(land.shuts, "NEWSPAPER", "the land payload names the surface")
				t.eq(news:isSurfaceEnabled("NEWSPAPER"), false, "NEWSPAPER enabled after the bathroom landed")
				t.eq(news:isSurfaceEnabled("PHONE"), true, "the bathroom shut the PHONE too")

				local heads = news:recentHeadlines(3)
				t.eq(#heads, 3, "closed edition length")
				t.eq(heads[1].text, "OUT OF ORDER", "headline 1")
				t.eq(heads[2].text, "THIS EDITION HAS BEEN WITHDRAWN", "headline 2")
				t.eq(heads[3].text, "BACK TOMORROW", "headline 3")
				t.eq(heads[1].closed, true, "closed flag")
				local it = t.svc.interact
				if it and it.headlineProvider then
					local viaPaper = it.headlineProvider()
					t.eq(viaPaper[1] and viaPaper[1].text, "OUT OF ORDER", "what the toilet newspaper itself pulls")
				end

				-- the plumber's bill, the same arithmetic Fortune:_land does
				local quota = math.max(tonumber(round.quota) or 0, 20_000)
				local amt = math.floor(quota * def.amount / 100) * 100
				local take = math.min(-amt, before)
				t.eq(bank:balance(), before - take, "Bank after the plumber's bill")

				t.bell()
				t.eq(news:isSurfaceEnabled("NEWSPAPER"), false, "the paper reopened at the bell, not at PREP")
				t.nextDay()
				t.eq(news:isSurfaceEnabled("NEWSPAPER"), true, "NEWSPAPER after the next PREP")
				local open = news:recentHeadlines(3)
				t.assert(#open == 0 or open[1].closed ~= true, "the paper still prints the closed edition on day 2")
			end,
		},
		{
			-- B13 (2026-10-04, L2): the paper asks for three pages of headlines;
			-- Main's provider ignored the count and handed back 3, so pages 2
			-- and 3 were always dashes
			name = "the toilet paper's provider honours the count it asks for (pages 2 and 3 are not dashes)",
			run = function(t)
				local news = t.needService("news")
				local it = t.svc.interact or t.svc.interactables
				t.assert(it and it.headlineProvider, "the toilet paper has no provider")
				t.startRun()
				local saved = news._history
				local fake = {}
				for i = 1, 12 do
					table.insert(fake, { id = "B13_" .. i, source = "BNN", handle = "@b13", display = "B13", text = "HEADLINE " .. i, timestamp = i })
				end
				news._history = fake
				t.cleanup(function() news._history = saved end)
				local wanted = t.Config.INTERACT.NEWSPAPER.HEADLINES_SHOWN * 3
				local got = it.headlineProvider(wanted)
				t.eq(#got, wanted, "headlines handed to the paper")
				t.eq(got[1].text, "HEADLINE 12", "newest first")
				local printed = it:_headlines(wanted)
				t.eq(#printed, wanted, "headlines the paper prints")
				t.log(("asked %d, got %d: %s ... %s"):format(wanted, #printed, printed[1], printed[#printed]))
			end,
		},
		{
			name = "the bathroom is really shut: cones, tape, a printed sign, a barrier and a banner",
			slow = true,
			run = function(t)
				local news = t.needService("news")
				local sp = t.needService("setPieces")
				t.startRun()
				local landedAt = os.clock()
				t.fortuneLand("BATHROOM")
				landedAt = os.clock()

				-- the sign, where it was measured, and it SAYS something
				local sign = t.waitFor(function() return stageOne(t, "SGN_OutOfOrder") end, 1, "no SGN_OutOfOrder")
				t.near((sign:GetPivot().Position - SIGN_AT).Magnitude, 0, 0.01, "sign position")
				local lines, smallest = {}, math.huge
				for _, d in ipairs(sign:GetDescendants()) do
					if d:IsA("TextLabel") and d.Text ~= "" then
						table.insert(lines, d.Text)
						smallest = math.min(smallest, d.TextSize)
					end
				end
				local words = table.concat(lines, " / ")
				t.log("the sign reads: " .. words .. (" (smallest TextSize %d)"):format(smallest))
				t.assert(words:find("OUT OF") and words:find("ORDER"), "the sign does not say OUT OF ORDER: " .. words)
				t.assert(#lines >= 3, "the sign has no second line: " .. words)
				t.assert(smallest >= 20, "sign text at TextSize " .. smallest .. " will not read")
				local gui = sign:FindFirstChildWhichIsA("SurfaceGui", true)
				t.assert(gui and gui.Face == Enum.NormalId.Front, "the sign's text is not on its printed (-Z) face")

				-- a row of cones across the doorway, on the office side
				local cones = t.geo.stageNamed("CON_Cone")
				t.assert(#cones >= 4, "only " .. #cones .. " cones")
				for _, c in ipairs(cones) do
					local cf, size = c:GetBoundingBox()
					local p = cf.Position
					t.near(t.geo.minY(c), 0, 0.05, "cone bottom")
					t.assert(p.X >= DOOR_X0 - 0.8 and p.X <= DOOR_X1 + 0.8, ("a cone at x %.2f is not across the doorway"):format(p.X))
					t.assert(p.Z + size.Z / 2 <= DOOR_FACE + 0.3, ("a cone at z %.2f is in the wall"):format(p.Z))
				end
				local tape = stageOne(t, "BTH_Tape")
				t.assert(tape and #tape:GetChildren() >= 8, "no hazard tape across the doorway")

				-- the barrier: a ray walking in hits it, and it blocks players
				local hit = doorwayRay(t)
				t.assert(hit, "a ray into the doorway hit nothing at all")
				t.eq(hit.Instance.Name, "BTH_Barrier", "what a ray into the doorway hits first")
				local b = hit.Instance
				t.assert(b.CanCollide and b.Anchored, "the barrier does not block")
				t.assert(PhysicsService:CollisionGroupsAreCollidable(b.CollisionGroup, "BS_Players"),
					"players do not collide with the barrier's group " .. b.CollisionGroup)
				local bx0, bx1 = b.Position.X - b.Size.X / 2, b.Position.X + b.Size.X / 2
				local by0, by1 = t.geo.minY(b), t.geo.maxY(b)
				t.log(("barrier x %.2f..%.2f, y %.2f..%.2f, z %.2f..%.2f"):format(bx0, bx1, by0, by1,
					b.Position.Z - b.Size.Z / 2, b.Position.Z + b.Size.Z / 2))
				t.assert(bx0 <= DOOR_X0 and bx1 >= DOOR_X1, "the barrier does not span the doorway")
				t.assert(by0 <= 0.5 and by1 >= 8, "the barrier leaves a gap above or below")

				-- the banner, and not on top of Fortune's own (the bill is on that one)
				local ban = t.waitFor(function() return bannerSince(sp, "SETPIECE_BATHROOM_SHUT", landedAt - 1) end,
					HOLD + 8, "no THE BATHROOM IS CLOSED banner")
				t.eq(ban.text, "THE BATHROOM IS CLOSED", "shut banner")
				t.log(("closed banner %.2fs after Fortune's"):format(ban.at - landedAt))
				t.assert(ban.at - landedAt >= HOLD - 1, "the closed banner landed on top of Fortune's")

				-- it outlasts the bell (it follows the paper), and goes at PREP
				t.bell()
				t.wait(0.3)
				t.assert(sign.Parent and b.Parent and tape.Parent, "the bathroom reopened at the bell")
				t.eq(news:isSurfaceEnabled("NEWSPAPER"), false, "the paper reopened at the bell, not at PREP")
				local reopenFrom = os.clock()
				t.nextDay()
				t.waitFor(function() return sign.Parent == nil and b.Parent == nil and tape.Parent == nil end, 2,
					"the bathroom is still shut after News reopened")
				t.eq(#sp.bathroomProps, 0, "bathroomProps after the reopen")
				for _, c in ipairs(cones) do
					t.eq(c.Parent, nil, "a cone after the reopen")
				end
				local reopened = t.waitFor(function() return bannerSince(sp, "SETPIECE_BATHROOM_OPEN", reopenFrom) end,
					HOLD * 2 + 4, "no THE BATHROOM HAS REOPENED banner")
				t.eq(reopened.text, "THE BATHROOM HAS REOPENED", "reopen banner")
				t.assert(doorwayRay(t) == nil or doorwayRay(t).Instance.Name ~= "BTH_Barrier", "the barrier is still there")
			end,
		},
		{
			name = "somebody in the bathroom when it shuts is let out, not locked in",
			slow = true,
			run = function(t)
				local news = t.needService("news")
				local sp = t.needService("setPieces")
				local _, char, root = t.needCharacter()
				t.startRun()
				local home = char:GetPivot()
				t.cleanup(function()
					news:setSurfaceEnabled("NEWSPAPER", true)
					if char.Parent then char:PivotTo(home) end
				end)
				-- stand them in the doorway gap itself, which is inside the barrier
				local y = char:GetPivot().Position.Y
				char:PivotTo(CFrame.new((DOOR_X0 + DOOR_X1) / 2, y, DOOR_FACE + 1.3))
				t.wait(0.2)
				t.assert(root.Position.Z > DOOR_FACE, ("could not put the tester in the doorway (z %.2f)"):format(root.Position.Z))

				local mark = os.clock()
				news:setSurfaceEnabled("NEWSPAPER", false)
				t.assert(sp.bathroomShut == true, "setBathroomShut did not follow the paper")
				t.wait(0.3)
				t.log("after the shut the tester is at " .. t.fmt(root.Position))
				t.assert(root.Position.Z < DOOR_FACE - 1, ("the tester is still in the doorway (z %.2f)"):format(root.Position.Z))
				t.assert(math.abs(root.Position.X - (DOOR_X0 + DOOR_X1) / 2) <= 5, "the tester was put somewhere else entirely")
				-- the shut banner came up straight away: no Fortune banner to wait for
				local ban = t.waitFor(function() return bannerSince(sp, "SETPIECE_BATHROOM_SHUT", mark) end, HOLD + 2,
					"no THE BATHROOM IS CLOSED banner from a shut that was not Fortune's")
				t.log(("closed banner after %.2fs"):format(ban.at - mark))

				local openMark = os.clock()
				news:setSurfaceEnabled("NEWSPAPER", true)
				t.eq(sp.bathroomShut, false, "the bathroom did not reopen with the paper")
				t.eq(stageOne(t, "BTH_Barrier"), nil, "the barrier after the reopen")
				t.waitFor(function() return bannerSince(sp, "SETPIECE_BATHROOM_OPEN", openMark) end, HOLD * 2 + 2,
					"no THE BATHROOM HAS REOPENED banner")
			end,
		},
		{
			name = "the accusation names somebody on the roster",
			slow = true,
			run = function(t)
				local fortune = t.svc.fortune
				local roster = t.startRun()
				local def = row(t, "BATHROOM")
				t.assert(typeof(def.accuse) == "number", "BATHROOM has no accuse delay")
				local mark = t.tapMark()
				t.fortuneLand("BATHROOM")
				local landed = os.clock()
				local acc = t.waitEvent("FORTUNE_BATHROOM_ACCUSED", "land", def.accuse + 4, mark)
				local after = os.clock() - landed
				t.log(("accused %s after %.2fs: %s"):format(tostring(acc.who), after, tostring(acc.text)))
				t.near(after, def.accuse, 1.0, "seconds from landing to the accusation")
				local ok = table.find(roster, acc.who) ~= nil
				for _, p in ipairs(t.players()) do
					if p.Name == acc.who then ok = true end
				end
				t.assert(ok, "accused " .. t.fmt(acc.who) .. ", who is not on the roster " .. t.fmt(roster))
				t.eq(acc.text, ("IT WAS %s."):format(Names.upperForUser(acc.who)), "banner text")
				t.eq(fortune.accused, acc.who, "fortune.accused")
			end,
		},
		{
			-- B24 (2026-10-04, L2): a colour telegraph landing in the same second
			-- overwrote the accusation. It is queued now: it waits for the
			-- colour row to land and hold the screen, and nothing random starts
			-- while it is queued or up.
			name = "the accusation waits for a colour telegraph to clear, and holds the floor while it is up",
			slow = true,
			timeout = 60,
			run = function(t)
				local fortune = t.svc.fortune
				t.startRun()
				local def = row(t, "BATHROOM")
				local colour = nil
				for _, e in ipairs(t.Config.COLOUR_EVENTS) do
					if e.id == "THROWBACK" then colour = e end
				end
				colour = colour or t.Config.COLOUR_EVENTS[1]
				local mark = t.tapMark()
				t.fortuneLand("BATHROOM")
				local landed = os.clock()
				-- just before the accusation: the queue already holds the floor
				t.wait(def.accuse - 1.2)
				t.assert(os.clock() < (fortune.accuseHoldUntil or 0), "nothing holds the floor before the accusation")
				local d = require(game:GetService("ServerScriptService").Server.Services.EventDirector).get()
				local blocked = false
				for _, b in ipairs(d.blockers or {}) do
					if b.name == "accusation" and b.fn() ~= nil then blocked = true end
				end
				t.assert(blocked, "the EventDirector is not told to hold the floor")
				local waitingBefore = fortune.waitingColour
				fortune:_autoColour()
				t.eq(fortune.waitingColour, waitingBefore, "a random colour roll started while the accusation was queued")
				-- a colour row telegraphed by hand anyway, 0.6 s before the accusation
				t.wait(0.6)
				fortune:triggerColour(colour.id)
				t.waitEvent("FORTUNE_" .. colour.id, "land", 8, mark)
				local colourAt = os.clock()
				t.eq(t.findEvent("FORTUNE_BATHROOM_ACCUSED", "land", mark), nil, "the accusation landed under the colour row")
				t.waitEvent("FORTUNE_BATHROOM_ACCUSED", "land", 16, mark)
				local accAt = os.clock()
				t.log(("colour %s landed %.2f s after the bathroom; the accusation %.2f s after that (asked for %d s after the bathroom)"):format(
					colour.id, colourAt - landed, accAt - colourAt, def.accuse))
				t.assert(accAt - colourAt >= 4.5 - 0.3, ("the accusation went up %.2f s after the colour row"):format(accAt - colourAt))
				t.assert(os.clock() < (fortune.accuseHoldUntil or 0), "the floor is not held while it is up")
				local before = fortune.waitingColour
				fortune:_autoColour()
				t.eq(fortune.waitingColour, before, "a random colour roll started while the accusation was up")
			end,
		},
		{
			name = "a bell inside the delay cancels it, even into the next day",
			slow = true,
			run = function(t)
				local fortune = t.svc.fortune
				t.startRun()
				local def = row(t, "BATHROOM")
				local accusedBefore = fortune.accused
				local mark = t.tapMark()
				t.fortuneLand("BATHROOM")
				local landed = os.clock()
				local token = fortune.dayToken
				t.wait(2)
				t.bell()
				-- day 2 is TRADING again: only the token can stop day 1's beat now
				t.nextDay()
				t.assert(fortune.dayToken > token, "dayToken did not move at the bell")
				t.assert(fortune.trading, "Fortune is not trading on day 2")
				local wait = def.accuse + 2 - (os.clock() - landed)
				if wait > 0 then t.wait(wait) end
				t.eq(t.findEvent("FORTUNE_BATHROOM_ACCUSED", nil, mark), nil, "an accusation landed after the bell")
				t.eq(fortune.accused, accusedBefore, "fortune.accused changed")
			end,
		},
	},
}
