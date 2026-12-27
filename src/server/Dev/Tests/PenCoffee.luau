--!nonstrict
--[[
	PenCoffee — SELL ME THIS PEN and THE COFFEE RUN (Interactables section 10).

	The claims:

	  pen     (2026-09-29, second version) NOT a pen on every desk any more —
	          the owner did not know what the pen was. A pitchman comes up
	          in the lift, stands within PITCH_NEAR studs of FLOOR_CENTRE
	          facing the desks, holding PEN_Pen in his right hand (pen
	          within HAND_NEAR studs of the hand, and above it), with
	          EXACTLY ONE prompt, on him, server-built ("SELL HIM THE PEN" /
	          "THE PITCHMAN", reach 10, E), and a Shared/SpeechBubble (white,
	          navy ink, studs+px sized, MaxDistance <= 60; 2026-10-11) at
	          TextSize >= 18 saying SELL ME THIS PEN. No desk carries a pen.
	          He walks through players (BS_Actors). The first taker credits
	          the Bank exactly floor(quota * PEN.CREDIT / 100) * 100,
	          attributed to them, once; the bubble says SOLD. and he leaves
	          through the lift and is gone. Nobody inside the row's duration:
	          the sale closes on time, the bubble says NOBODY. INCREDIBLE.,
	          he leaves, the Bank does not move. The bell removes him on the
	          spot, silently, and lets go of the lift doors; the next day's
	          land brings exactly one back.
	  coffee  the tray on the floor beside the lift; the volunteer cannot
	          open a position while away; the bonus is paid ONCE and split
	          (solo: nothing, there is nobody to pay); the bell releases the
	          runner; and the event is not rollable with one person.

	debugTake is Studio-only (it skips the reach check), so the tests that
	take a prop skip outside Studio.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")

local FLOOR_CENTRE = Vector3.new(3, 0, 0)   -- Interactables / SetPieces staging
local PITCH_NEAR = 6.5                     -- PITCH_RING tops out at 6
local HAND_NEAR = 2
local LINES = {
	["SELL ME THIS PEN."] = true, ["Anyone."] = true, ["It is a very good pen."] = true,
	["It writes."] = true, ["I will wait."] = true,
}

local function interact(t)
	return t.needService("interact")
end

local function interactTag()
	local defs = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("InteractDefs"))
	return defs.TAG
end

-- Whatever desk pens the OLD version would have left: anything stamped
-- with the BSDesk attribute in the Interact folder. There must be none.
local function deskPens(it)
	local out = {}
	for _, c in ipairs(it.fx:GetChildren()) do
		if c:GetAttribute("BSDesk") ~= nil then table.insert(out, c) end
	end
	return out
end

local function pitchmen(it)
	local out = {}
	for _, c in ipairs(it.fx:GetChildren()) do
		if c:GetAttribute("BSPitchman") == true then table.insert(out, c) end
	end
	return out
end

local function descendantsOf(root, pred)
	local out = {}
	for _, d in ipairs(root:GetDescendants()) do
		if pred(d) then table.insert(out, d) end
	end
	return out
end

local function row(t, id)
	for _, e in ipairs(t.Config.FORTUNE_EVENTS) do
		if e.id == id then return e end
	end
	t.fail("no FORTUNE_EVENTS row " .. id)
end

local function quota(t)
	return math.max(tonumber(t.svc.round.quota) or 0, 20_000)
end

-- Land the pitch and wait for him to be on the floor with the pen in hand.
local function landPitch(t, it)
	t.fortuneLand("PEN_PITCH")
	t.waitFor(function() return it:eventState().pens > 0 end, 5, "the pitchman never came out holding a pen")
	return it.pitchman
end

return {
	suite = "PenCoffee",
	order = 60,
	tests = {
		{
			name = "the pitchman comes out of the lift and stands mid-floor, pen held up",
			timeout = 40,
			run = function(t)
				local it = interact(t)
				t.startRun()
				local v = landPitch(t, it)
				t.assert(v and v.model, "no pitchman record")
				local m = v.model
				t.eq(m.Parent, it.fx, "pitchman parent (Workspace.BrokeStreet_Interact)")
				t.eq(#pitchmen(it), 1, "pitchmen on the floor")
				t.eq(#deskPens(it), 0, "pens on desks (the desk pens are gone)")

				-- where he came from: in front of the lift doors
				if it.liftMid then
					local first = it:eventState().pitchmanAt
					local d = t.geo.flat(first, it.liftMid)
					t.log(("first sample %.2f studs from the doors"):format(d))
					t.assert(d <= 12, ("he appeared %.2f studs from the lift doors, not out of the lift"):format(d))
				end

				local st = t.waitFor(function()
					local s = it:eventState()
					return s.pitchmanStanding and s
				end, 20, "he never got to his spot")
				local at = m:GetPivot().Position
				local fromMid = t.geo.flat(at, FLOOR_CENTRE)
				t.log(("standing at %s, %.2f from FLOOR_CENTRE, nearest other E prompt %.2f, says %q, %.1fs left")
					:format(t.fmt(at), fromMid, st.pitchmanClearance or -1, tostring(st.pitchmanSays), st.penLeft))
				t.assert(fromMid <= PITCH_NEAR, ("he stands %.2f studs from the middle of the floor"):format(fromMid))
				t.near(t.geo.flat(at, st.pitchmanSpot), 0, 0.3, "pivot vs his chosen spot")
				-- cast from just above his spot's floor height, not from his root
				-- (a ray from chest height could land on a chair seat)
				local floorY = t.geo.floorAt(Vector3.new(at.X, st.pitchmanSpot.Y, at.Z), nil, 1)
				if floorY then
					t.near(t.geo.minY(m), floorY, 0.35, "his feet vs the floor")
				end

				-- the pen: exactly one, in his right hand, held up
				local pens = descendantsOf(m, function(d) return d.Name == "PEN_Pen" end)
				t.eq(#pens, 1, "PEN_Pen models in his hand")
				local pen = pens[1]
				local hand = m:FindFirstChild("RightHand") or m:FindFirstChild("Right Arm")
				t.assert(hand and hand:IsA("BasePart"), "no RightHand / Right Arm on the rig")
				local penAt = t.geo.box(pen).Position
				local gap = (penAt - hand.Position).Magnitude
				t.log(("pen %.2f from %s; pen top %.2f vs hand %.2f"):format(gap, hand.Name, t.geo.maxY(pen), hand.Position.Y))
				t.assert(gap <= HAND_NEAR, ("the pen is %.2f studs from his %s"):format(gap, hand.Name))
				t.assert(t.geo.maxY(pen) > hand.Position.Y, "the pen is not held up (its top is below the hand)")
				for _, p in ipairs(t.geo.parts(pen)) do
					t.eq(p.Anchored, false, "pen part " .. p.Name .. " anchored (it would not follow the hand)")
				end

				-- exactly one prompt, on him, server-built, and nothing for the client to double
				local prompts = descendantsOf(m, function(d) return d:IsA("ProximityPrompt") end)
				t.eq(#prompts, 1, "ProximityPrompts on the pitchman")
				local p = prompts[1]
				t.eq(p.ActionText, "SELL HIM THE PEN", "prompt action")
				t.eq(p.ObjectText, "THE PITCHMAN", "prompt object")
				t.eq(p.KeyboardKeyCode, Enum.KeyCode.E, "prompt key")
				t.assert(p.MaxActivationDistance >= 10, "prompt reach " .. p.MaxActivationDistance)
				t.eq(p.HoldDuration, 0, "prompt hold (it is a race)")
				t.eq(CollectionService:HasTag(m, interactTag()), false, "the pitchman is tagged for a client-built prompt too")

				-- the bubble
				local bubble = m:FindFirstChild("PEN_Bubble", true)
				t.assert(bubble and bubble:IsA("BillboardGui"), "no PEN_Bubble")
				local line = bubble:FindFirstChild("Line", true)
				t.assert(line and line:IsA("TextLabel"), "no bubble text")
				t.assert(line.TextSize >= 18, "bubble TextSize " .. line.TextSize)
				t.eq(line.TextScaled, false, "bubble TextScaled")
				-- 2026-10-11: Shared/SpeechBubble — navy ink on a white bubble, half
				-- studs so it is not a pixel-sized world billboard
				t.eq(line.TextColor3, Color3.fromRGB(22, 34, 74), "bubble text colour (navy ink)")
				t.assert(bubble.Size.X.Scale > 0, "bubble has a stud share " .. tostring(bubble.Size))
				t.assert(bubble.MaxDistance > 0 and bubble.MaxDistance <= 60, "bubble MaxDistance " .. bubble.MaxDistance)
				t.assert(LINES[line.Text], "bubble says " .. t.fmt(line.Text))

				-- walks through players
				local solid = {}
				for _, part in ipairs(t.geo.parts(m)) do
					if part.CanCollide and PhysicsService:CollisionGroupsAreCollidable(part.CollisionGroup, "BS_Players") then
						table.insert(solid, part.Name .. "@" .. part.CollisionGroup)
					end
				end
				t.assert(#solid == 0, "parts that would block a player: " .. table.concat(solid, ", "))

				-- the bell: gone, on the spot, doors let go
				t.bell()
				local after = it:eventState()
				t.eq(after.penLive, false, "sale still open after the bell")
				t.eq(after.pitchman, false, "pitchman still on the floor after the bell")
				t.eq(m.Parent, nil, "pitchman model after the bell")
				t.eq(#pitchmen(it), 0, "pitchmen left in BrokeStreet_Interact")
				t.eq(after.liftHeld, false, "lift doors still held after the bell")
			end,
		},
		{
			name = "selling the pen credits exactly PEN.CREDIT of quota, once, and he leaves",
			timeout = 50,
			run = function(t)
				local it = interact(t)
				t.needStudio("Interactables:debugTake")
				local plr = t.needPlayer()
				local bank = t.svc.bank
				t.startRun()
				local v = landPitch(t, it)
				local m = v.model
				local want = math.floor(quota(t) * t.Config.PEN.CREDIT / 100) * 100
				local b0 = bank:balance()
				t.eq(it:debugTake("PEN_PITCH", plr.Name, 1), "ok " .. plr.Name, "debugTake")
				t.eq(bank:balance(), b0 + want, "Bank after the sale (quota " .. quota(t) .. ")")
				local last = bank:history(1)[1]
				t.eq(last.amount, want, "ledger amount")
				t.eq(last.who, plr.Name, "the sale is attributed to the seller")
				local st = it:eventState()
				t.eq(st.penLive, false, "penLive after the sale")
				t.eq(st.pens, 0, "sellable pens after the sale")
				t.eq(st.pitchmanSays, "SOLD.", "the bubble after the sale")
				t.eq(#descendantsOf(m, function(d) return d:IsA("ProximityPrompt") end), 0, "prompts left on him after the sale")
				t.eq(st.lastPen and st.lastPen.soldBy, plr.Name, "lastPen.soldBy")
				t.eq(st.lastPen and st.lastPen.paid, want, "lastPen.paid")
				-- a second press on a stale prompt pays nothing
				it:debugTake("PEN_PITCH", plr.Name, 1)
				t.eq(bank:balance(), b0 + want, "Bank after a second press")

				local t0 = os.clock()
				t.waitFor(function() return not it:eventState().pitchman end, 30, "he never left after the sale")
				t.log(("gone %.1fs after SOLD."):format(os.clock() - t0))
				t.eq(m.Parent, nil, "pitchman model after he left")
				t.eq(#pitchmen(it), 0, "pitchmen left in BrokeStreet_Interact")
				t.waitFor(function() return not it:eventState().liftHeld end, 2, "he left the lift doors held")
				t.eq(bank:balance(), b0 + want, "Bank after he left (paid once)")
				t.bell()
			end,
		},
		{
			name = "nobody sells the pen: the sale closes on time and he leaves",
			slow = true,
			run = function(t)
				local it = interact(t)
				local bank = t.svc.bank
				t.startRun()
				local secs = row(t, "PEN_PITCH").duration or 20
				t.fortuneLand("PEN_PITCH")
				local t0 = os.clock()
				t.waitFor(function() return it:eventState().pens > 0 end, 5, "no pitchman")
				local m = it.pitchman.model
				local b0 = bank:balance()
				t.waitFor(function() return not it:eventState().penLive end, secs + 3, "the sale outlived its row")
				t.near(os.clock() - t0, secs, 1.5, "seconds the pen was for sale")
				local st = it:eventState()
				t.eq(st.pitchmanSays, "NOBODY. INCREDIBLE.", "the bubble when nobody sold it")
				t.eq(st.lastPen and st.lastPen.soldBy, nil, "lastPen.soldBy on a timeout")
				t.eq(st.lastPen and st.lastPen.paid, 0, "lastPen.paid on a timeout")
				t.eq(#descendantsOf(m, function(d) return d:IsA("ProximityPrompt") end), 0, "prompts left on him after the row")
				t.waitFor(function() return not it:eventState().pitchman end, 30, "he never left after nobody sold it")
				t.eq(m.Parent, nil, "pitchman model after he left")
				t.eq(#pitchmen(it), 0, "pitchmen left in BrokeStreet_Interact")
				t.eq(bank:balance(), b0, "an unsold pen moved the Bank")
				t.bell()
			end,
		},
		{
			name = "the pitchman re-arms on the next day",
			timeout = 45,
			run = function(t)
				local it = interact(t)
				t.startRun()
				landPitch(t, it)
				t.bell()
				t.eq(#pitchmen(it), 0, "pitchmen after the bell")
				t.nextDay()
				landPitch(t, it)
				t.eq(#pitchmen(it), 1, "pitchmen on the second day")
				t.eq(it:eventState().penLive, true, "the second day's sale is open")
				t.bell()
				t.eq(#pitchmen(it), 0, "pitchmen after the second bell")
			end,
		},
		{
			name = "the coffee tray goes on the floor beside the lift",
			run = function(t)
				local it = interact(t)
				t.startRun()
				t.fortuneLand("COFFEE_RUN")
				local st = t.waitFor(function()
					local s = it:eventState()
					return s.coffeeLive and s
				end, 2, "no tray appeared")
				local tray = it.coffee.model
				local p = tray:GetPivot().Position
				local floorY = t.geo.floorAt(p, nil, 1)
				t.assert(floorY, "nothing under the tray")
				local bottom = t.geo.minY(tray)
				t.log(("tray at %s, bottom %.3f, floor %.3f, %.1fs left"):format(t.fmt(p), bottom, floorY, st.coffeeLeft))
				t.near(bottom, floorY, 0.05, "tray bottom vs the floor")
				if it.liftMid then
					local d = t.geo.flat(p, it.liftMid)
					t.assert(d <= 6.5, ("the tray is %.2f studs from the lift doors (offsets allow 6.4)"):format(d))
				end
				local hits = t.geo.overlaps(tray, nil, 0.05)
				t.assert(#hits == 0, "the tray intersects: " .. table.concat(hits, "; "))
				t.eq(tray.Parent, it.fx, "tray parent")
				t.bell()
				t.eq(it:eventState().coffeeLive, false, "tray live after the bell")
				t.eq(tray.Parent, nil, "tray after the bell")
			end,
		},
		{
			name = "the coffee runner is locked out and the stayers are paid once",
			run = function(t)
				local it = interact(t)
				t.needStudio("Interactables:debugTake")
				local plr = t.needPlayer()
				local bank, trade = t.svc.bank, t.svc.trade
				t.startRun()
				t.fortuneLand("COFFEE_RUN")
				t.waitFor(function() return it:eventState().coffeeLive end, 2, "no tray")
				local b0 = bank:balance()
				t.eq(it:debugTake("COFFEE_RUN", plr.Name), "ok " .. plr.Name, "debugTake")
				local st = it:eventState()
				t.eq(st.runner, plr.Name, "the runner")
				t.eq(st.coffeeLive, false, "tray still live after somebody went")
				t.near(st.runnerBackIn, t.Config.COFFEE.AWAY, 0.5, "seconds until the runner is back")

				local away = trade:awayMessage(plr.Name)
				t.assert(away and away:find("YOU ARE GETTING THE COFFEE", 1, true), "awayMessage: " .. t.fmt(away))
				local pos, err = trade:openPosition(plr.Name, t.Config.ASSETS[1].id, 1, 1_000, 5)
				t.eq(pos, nil, "the coffee runner opened a position")
				t.assert(tostring(err):find("YOU ARE GETTING THE COFFEE", 1, true), "refusal: " .. t.fmt(err))

				local others = #t.players() - 1
				if others == 0 then
					t.eq(bank:balance(), b0, "solo: nobody stayed, so nothing is paid")
					t.eq(st.lastCoffee.paid, 0, "lastCoffee.paid solo")
				else
					local total = math.floor(quota(t) * t.Config.COFFEE.BONUS / 100) * 100
					t.eq(bank:balance(), b0 + total, "the bonus, paid once")
					local sum = 0
					for _, v in pairs(st.lastCoffee.slices) do sum += v end
					t.eq(sum, total, "the slices sum to the bonus")
					t.eq(st.lastCoffee.slices[plr.Name], nil, "the runner was paid")
				end

				t.bell()
				t.eq(trade:awayMessage(plr.Name), nil, "the bell did not release the runner")
				t.eq(it:eventState().runner, nil, "runner after the bell")
			end,
		},
		{
			name = "the coffee run is only rollable with two people in the room",
			run = function(t)
				local fortune = t.needService("fortune")
				local def = row(t, "COFFEE_RUN")
				local n = #t.players()
				t.eq(fortune:_applicable(def), n >= 2, ("_applicable(COFFEE_RUN) with %d player(s)"):format(n))
			end,
		},
	},
}
