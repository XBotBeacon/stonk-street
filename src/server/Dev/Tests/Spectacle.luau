--!nonstrict
--[[
	Spectacle — OCT3 LANE D2: THE MONEY PILE, THE BURN, THE ASSEMBLE SHOT,
	THE GROUP PHOTO. Each one measured on the real thing in the Play session.

	  rows       THE_BURN is a stunt priced with the others; SPECTACLE tuning
	  pile size  the brick count follows the real Bank; a bad day is small
	  pile       the forklift drives in, the heap is the count, in the break
	             room, the driver sits on top; the bell takes it all away
	  burn       you are out on the balcony, still; every note says PROP; the
	             ladder comes up with a firefighter; the fire goes out; you
	             are back inside with your legs; once a day
	  assemble   fires when everybody is in profit (and not when somebody is
	             not), one stand-in and one tie each, every ticker dips as it
	             lands, gone after, once a day
	  photo      the real bell (TRADING -> SETTLEMENT) poses everybody in the
	             lobby, frozen; the caption is the worst close; everybody is
	             put back; next morning the frame is on the gallery wall with
	             the stand-ins in it; the run's end takes it down

	  framing    (W3) the photo lens and the assemble orbit are fitted to the
	             group's bounding box: 1, 4 and 8 people all in frame, the
	             distance grows with the crowd; the packets carry the feet
	  camera     (W3) photo and assemble taken while RUNNING: the client's
	             camera read through the Studio probe after (Custom, Humanoid,
	             FOV, the player's own pitch, WalkSpeed, AutoRotate)

	The camera moves' FRAMING (Spectacle.client) is RenderStepped and is not
	measured; the maths it runs (Shared.ShotFraming) and the camera STATE
	after each shot are.
]]

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

local function sp(t) return t.needService("spectacle") end

-- Every shock the market is sent while the test runs.
local function recordShocks(t, market)
	local got = {}
	local own = rawget(market, "shock")
	local orig = market.shock
	market.shock = function(self, assetId, fraction)
		got[assetId] = (got[assetId] or 0) + fraction
		got._n = (got._n or 0) + 1
		return orig(self, assetId, fraction)
	end
	t.cleanup(function() market.shock = own end)
	return got
end

-- P3 (2026-10-04): the shots use the REAL bodies. Every joint frame of a
-- character, to compare after it is handed back.
local function jointFrames(char: Model): { [Instance]: string }
	local out = {}
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("Motor6D") then
			out[d] = tostring(d.C0) .. "|" .. tostring(d.C1)
		elseif d:IsA("Attachment") then
			out[d] = tostring(d.CFrame)
		end
	end
	return out
end
local function jointDiff(a, b): { string }
	local bad = {}
	for inst, v in pairs(a) do
		if inst.Parent and b[inst] ~= v then table.insert(bad, inst:GetFullName()) end
	end
	return bad
end
-- Anything in the world that looks like a copy of this player: a model with
-- a Humanoid, named after them (ASM_/PHO_ prefixes included), that is not
-- their character.
local function copiesOf(plr: Player): number
	local n = 0
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("Humanoid") then
			local m = d.Parent
			if m and m ~= plr.Character and m:IsA("Model") and string.find(m.Name, plr.Name, 1, true) then n += 1 end
		end
	end
	return n
end
local function freeSeat(): Instance?
	local map = workspace:FindFirstChild("BrokeStreet_Map")
	if not map then return nil end
	for _, d in ipairs(map:GetDescendants()) do
		if d:IsA("VehicleSeat") and not d.Occupant and not d.Disabled then return d end
	end
	return nil
end

--[[
	FLAKE (2026-10-12): "the bell while RUNNING" passed alone and in the 132
	batch but failed its precondition ("the character is not running") in the
	full suite: it ran the probe from wherever the last scene left the body
	and read the client once, 0.8 s later. Anything an earlier test leaves
	(a chair or a stale SeatPart, an anchored root, PlatformStand, WalkSpeed
	0, a shot still holding the body, a wall or a corner the circle stalls
	in, a slow client) reads as "not running". This puts the body back on
	its feet in the open lift lobby, re-walks, and polls the client (bounded)
	until it is really running. The test's own check is unchanged.
]]
local RUN_TURN = 3 -- rad/s: a 10.7-stud circle at WalkSpeed 16 (see below)
local function freeAndRunning(t, s, Probe, plr, root: BasePart, hum: Humanoid, seconds: number)
	-- no shot of ours still holding the body (they end on their own)
	t.waitFor(function() return s.photo == nil and s.assemble == nil end, 12, "setup: a shot is still running from an earlier test")
	local SeatSafe = require(game:GetService("ServerScriptService").Server.Services.SeatSafe)
	if hum.SeatPart then SeatSafe.standUp(hum) else SeatSafe.clearStale(hum) end
	hum.Sit = false
	hum.PlatformStand = false
	root.Anchored = false
	if hum.WalkSpeed < 1 then
		hum.WalkSpeed = if game:GetService("StarterPlayer").CharacterWalkSpeed > 0 then game:GetService("StarterPlayer").CharacterWalkSpeed else 16
	end
	-- THE REAL CAUSE (2026-10-17, measured with a 0.25 s sampler): the probe ran a
	-- 35-stud circle (turn 0.9 rad/s at WalkSpeed 16) from (0, 30), 17 studs from the
	-- north wall. Where the circle's phase (the clock) sent her north, she hit the lift
	-- frame and Wall_N_R_Low; each hold put her back there and the "free" read found her
	-- pushing a wall at 0.1 studs/s, so Animate idled: "sliding" (weight 0.17, 0.06,
	-- 0.00 in the failed runs). Now: a 10.7-stud circle (turn 3) from (0, 20), which is
	-- clear for 25 studs every way, so she always has floor to run on.
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = { plr.Character }
	local floor = workspace:Raycast(Vector3.new(0, 5, 20), Vector3.new(0, -20, 0), rp)
	local y = if floor then floor.Position.Y + hum.HipHeight + root.Size.Y / 2 + 0.3 else root.Position.Y + 0.5
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = CFrame.new(0, y, 20)
	t.wait(0.3)   -- settle: let the client see it standing
	Probe.ready(t, plr)
	Probe.move(t, plr, seconds, RUN_TURN)
	t.cleanup(function() pcall(Probe.stop, t, plr) end)
	-- poll the client (bounded): the run track needs a moment to weigh in,
	-- and a circle that starts against a wall picks up speed as it turns
	t.wait(0.8)
	local st = Probe.state(t, plr)
	local deadline = os.clock() + 5
	local rewalked = false
	while not (st.moving and (st.locoWeight or 0) > 0.5) and os.clock() < deadline do
		if not rewalked and os.clock() > deadline - 2.5 then
			rewalked = true
			if hum.SeatPart then SeatSafe.standUp(hum) end
			root.Anchored = false
			Probe.move(t, plr, seconds, RUN_TURN)
		end
		t.wait(0.25)
		st = Probe.state(t, plr)
	end
	if not (st.moving and (st.locoWeight or 0) > 0.5) then
		t.log("setup: " .. SeatSafe.describe(hum))
	end
	return st
end

local function allowAuto(t, s)
	s.allowDuringTests = true
	t.cleanup(function() s.allowDuringTests = false end)
end

local function fakeClose(t, round, who, net, extra)
	local rec = { who = who, asset = "BTC", net = net, pct = 0, liquidated = false, day = round.day, leverage = 25, side = 1 }
	if extra then for k, v in pairs(extra) do rec[k] = v end end
	table.insert(round.dayTrades, rec)
	return rec
end

return {
	suite = "Spectacle",
	order = 84,
	tests = {
		{
			name = "the rows: THE_BURN is a stunt priced with the others; the tuning is there",
			run = function(t)
				local C = t.Config
				local row = nil
				for _, c in ipairs(C.COSMETICS) do if c.id == "THE_BURN" then row = c end end
				t.assert(row, "no THE_BURN cosmetic")
				t.eq(row.kind, "stunt", "kind")
				t.assert(row.cost >= 24000 and row.cost <= 34000, "price " .. tostring(row.cost))
				t.assert(not row.desc:find("!"), "desc has an exclamation mark")
				t.assert(row.desc:find("PROP"), "desc does not say PROP")
				local B = C.STUNTS.FLEX.THE_BURN
				t.assert(B and B.LADDER_AT < B.SPRAY_AT and B.SPRAY_AT < B.OUT_AT and B.OUT_AT < B.SECONDS, "burn timings out of order")
				t.assert(C.SPECTACLE and C.SPECTACLE.MONEY_PILE and C.SPECTACLE.ASSEMBLE and C.SPECTACLE.GROUP_PHOTO, "SPECTACLE tuning")
			end,
		},
		{
			name = "the money pile's size is the firm's real money, and a bad day is small",
			run = function(t)
				local s = sp(t)
				local bank = t.needService("bank")
				local round = t.needService("round")
				t.startRun()
				local M = t.Config.SPECTACLE.MONEY_PILE
				local n0, firm0, open0 = s:pileBricks()
				t.log(("open %d firm %d -> %d bricks"):format(open0, firm0, n0))
				t.eq(firm0, bank:balance(), "firm = bank with nothing open")
				t.eq(n0, math.clamp(math.floor(firm0 / M.PER_BRICK + 0.5), M.MIN_BRICKS, M.MAX_BRICKS), "bricks at the open")
				-- a good day: more
				bank:credit(60000, "TEST spectacle", nil)
				local n1 = s:pileBricks()
				t.assert(n1 > n0, ("a richer firm is not a bigger pile: %d -> %d"):format(n0, n1))
				-- a bad day: well under the open, and it shrinks harder than linear
				local ok = bank:debit(bank:balance() - math.floor(round.dayStartBank * 0.5), "TEST spectacle", nil)
				t.assert(ok, "debit refused")
				local n2, firm2 = s:pileBricks()
				local linear = math.floor(firm2 / M.PER_BRICK + 0.5)
				t.log(("half the open: firm %d -> %d bricks (linear would be %d)"):format(firm2, n2, linear))
				t.assert(n2 < linear, "a bad day is not sadder than its money")
				t.assert(n2 <= math.max(M.MIN_BRICKS, math.ceil(linear * 0.2)), "a bad day is not a sad little stack: " .. n2)
				t.assert(n2 >= M.MIN_BRICKS, "below the minimum")
			end,
		},
		{
			name = "the money pile: forklift in, the heap is the count, in the break room, a man sits on it, the bell clears it",
			slow = true,
			timeout = 70,
			run = function(t)
				local s = sp(t)
				t.startRun()
				local want = s:pileBricks()
				t.assert(s:moneyPile(), "moneyPile refused")
				local pile = s.pile
				t.assert(pile.fork and pile.fork.Parent, "no forklift")
				-- it leaves the lift
				local f0 = pile.forkCF.Position
				t.assert(f0.Z > 40, ("the forklift did not start at the lift: z=%.1f"):format(f0.Z))
				t.waitFor(function() return pile.state == "sitting" or pile.state == "done" end, 55, "never finished: " .. s:pileReport())
				t.log(s:pileReport())
				t.eq(pile.bricks, want, "bricks")
				t.eq(#pile.heap:GetChildren(), want, "the heap is not the count")
				-- the heap sits in the break room and clear of the vending machine
				local mn, mx = Vector3.new(1e9, 1e9, 1e9), Vector3.new(-1e9, -1e9, -1e9)
				for _, d in ipairs(pile.heap:GetDescendants()) do
					if d:IsA("BasePart") then
						mn = mn:Min(d.Position - d.Size / 2)
						mx = mx:Max(d.Position + d.Size / 2)
					end
				end
				t.log(("heap %.1f,%.1f,%.1f .. %.1f,%.1f,%.1f"):format(mn.X, mn.Y, mn.Z, mx.X, mx.Y, mx.Z))
				t.assert(mn.X > -50.4 and mx.X < -33.5 and mn.Z > -8 and mx.Z < 11, "the heap is out of the break room")
				t.assert(mn.Y > -0.2, "the heap is in the floor")
				-- the driver is on top of it, over the middle
				local r = pile.rig and pile.rig.root
				t.assert(r, "no driver")
				local c = pile.centre
				local flatD = ((r.Position - c) * Vector3.new(1, 0, 1)).Magnitude
				t.assert(flatD < 1.5, ("the driver is not over the pile: %.2f"):format(flatD))
				t.assert(r.Position.Y > mx.Y - 0.2 and r.Position.Y < mx.Y + 2.6, ("the driver is not sitting on top: root %.2f top %.2f"):format(r.Position.Y, mx.Y))
				t.bell()
				t.eq(s.pile, nil, "the bell did not take the pile")
				t.eq(pile.model.Parent, nil, "the pile is still on the floor")
			end,
		},
		{
			-- OCT6 F2: you stay INSIDE at the window; the fire is outside; the
			-- firefighter comes up beside the glass and looks in at you
			name = "the burn: you watch from INSIDE the glass, every note says PROP, the firefighter looks in, put back after",
			slow = true,
			timeout = 60,
			run = function(t)
				t.needStudio("Stunts:devFire")
				local st = t.needService("stunts")
				local plr, char, root, hum = t.needCharacter()
				local B = t.Config.STUNTS.FLEX.THE_BURN
				local walk = hum.WalkSpeed
				local before = root.Position
				t.startRun()
				t.eq(st:devFire(plr.Name, "THE_BURN", nil, false), "fired THE_BURN for " .. plr.Name, "devFire")
				local rec = st.burns[plr.Name]
				t.assert(rec, "no burn record")
				local rep = st:burnReport(plr.Name)
				t.log(rep)
				t.eq(hum.WalkSpeed, 0, "you are not standing still")
				local inner = st.BURN_INNER_GLASS or -48.8
				t.assert(root.Position.Z > inner + 0.8, ("you are not INSIDE the glass: z=%.2f (glass %.2f)"):format(root.Position.Z, inner))
				t.assert(root.Position.Z < inner + 3.5, ("you are not at the window: z=%.2f"):format(root.Position.Z))
				t.assert(math.abs(root.Position.Y - before.Y) < 1.5, "you are not at floor height")
				-- facing out, at the fire
				t.assert(root.CFrame.LookVector.Z < -0.8, ("you are not facing the window: look.Z %.2f"):format(root.CFrame.LookVector.Z))
				-- the fire and the pile are OUTSIDE
				t.assert(rec.pileAt.Z < (st.BURN_WALL_OUT or -50.15), ("the pile is not outside: z=%.2f"):format(rec.pileAt.Z))
				-- nothing of the map where you stand (no desk / chair in you)
				t.assert(st:_burnSpotClear(rec.standAt, plr.Character), "you were stood in something")
				local deck = rec.deck.deck
				t.assert(math.abs((deck.Position.Y + deck.Size.Y / 2) - st:_floorY()) < 0.05, "the deck is not level with the floor")
				-- every note says PROP
				local notes, prop = 0, 0
				for _, d in ipairs(rec.model:GetDescendants()) do
					if d:IsA("BasePart") and d.Name == "BRN_Note" then
						notes += 1
						local g = d:FindFirstChild("BRN_Prop")
						local lbl = g and g:FindFirstChildOfClass("TextLabel")
						if lbl and lbl.Text == "PROP" then prop += 1 end
					end
				end
				t.assert(notes >= B.STACKS + B.SINGLES, "notes " .. notes)
				t.eq(prop, notes, "a note does not say PROP")
				t.assert(#rec.fire.fires >= 1 and rec.fire.fires[1].fire.Enabled, "no fire")
				t.assert(rec.show and #rec.show.beams > 0, "no lasers")
				-- the banner says what it is
				local b = nil
				for _, e in ipairs(st.flexLog) do if e.id == "banner:THE_BURN" then b = e end end
				t.assert(b and b.text:find("FIRE") and not (b.text .. b.blurb):find("!"), "banner")
				t.log(b.text .. " / " .. b.blurb)
				-- the fire department
				t.waitFor(function() return rec.ladder ~= nil end, B.LADDER_AT + 2, "no ladder")
				t.waitFor(function() return (rec.ladderRise or 0) >= 0.999 end, 6, "the ladder never came up")
				t.assert(rec.rig and rec.rig.model.Parent, "nobody in the bucket")
				-- integration pass: lane C2's firefighter when it was built
				if game:GetService("ServerStorage"):FindFirstChild("SetPieces")
					and game:GetService("ServerStorage").SetPieces:FindFirstChild("FIR_Firefighter") then
					t.eq(rec.rig.model:GetAttribute("NpcRole"), "FIR_Firefighter", "not lane C2's FIR_Firefighter")
					t.assert(rec.rig.model:FindFirstChild("FIR_Helmet", true), "the firefighter has no helmet")
					-- BURN SUIT (2026-10-15): the drill's catalogue suit, never the Parts coat
					local suit = nil
					for _, a in ipairs(rec.rig.model:GetChildren()) do
						if a:IsA("Accessory") and a.AccessoryType == Enum.AccessoryType.Jacket then suit = a end
					end
					local tplSuit = false
					for _, a in ipairs(game:GetService("ServerStorage").SetPieces.FIR_Firefighter:GetChildren()) do
						if a:IsA("Accessory") and a.AccessoryType == Enum.AccessoryType.Jacket then tplSuit = true end
					end
					if not tplSuit then
						t.log("the FIR_Firefighter template has no suit (catalogue load failed?): the Parts bands are the drill's own fallback")
					else
						t.assert(suit ~= nil, "the firefighter is not in the catalogue fire suit")
						t.log("the firefighter wears " .. suit.Name)
					end
					t.eq(rec.rig.model:FindFirstChild("FF_Coat"), nil, "the yellow Parts coat is on")
					t.eq(rec.rig.model:FindFirstChild("FF_Stripe"), nil, "the Parts coat's neon stripes are on")
				end
				local bucket = rec.ladder.model.PrimaryPart
				local wallOut = st.BURN_WALL_OUT or -50.15
				t.assert(math.abs(bucket.Position.Y - st:_floorY()) < 0.6, ("the bucket is not at the balcony: y=%.2f"):format(bucket.Position.Y))
				t.assert(bucket.Position.Z < wallOut and bucket.Position.Z > wallOut - 4, ("the bucket is not at the glass: z=%.2f"):format(bucket.Position.Z))
				local ffRoot = rec.rig.root
				t.assert(math.abs(ffRoot.Position.Y - (bucket.Position.Y + rec.rig.feet)) < 0.8, "the firefighter is not standing in the bucket")
				-- OCT6 F2: he looks IN at you (before he sprays)
				local toYou = (root.Position - ffRoot.Position) * Vector3.new(1, 0, 1)
				local lookDot = ffRoot.CFrame.LookVector:Dot(toYou.Unit)
				t.log(("firefighter %.1f studs from you, looking at you %.2f"):format(toYou.Magnitude, lookDot))
				if not rec.sprayed then
					t.assert(lookDot > 0.9, ("the firefighter does not look in at you: %.2f"):format(lookDot))
				end
				t.assert(toYou.Magnitude < 14, ("the firefighter is too far from the glass: %.1f"):format(toYou.Magnitude))
				t.waitFor(function() return rec.sprayed end, 6, "no foam")
				t.waitFor(function() return rec.stage == "out" end, B.OUT_AT - B.SPRAY_AT + 3, "the fire never went out")
				local burning = 0
				for _, fr in ipairs(rec.fire.fires) do if fr.fire.Enabled then burning += 1 end end
				t.eq(burning, 0, "still burning")
				-- OCT6 F2: out, he looks back in at you
				t.wait(0.1)
				local toYou2 = ((root.Position - ffRoot.Position) * Vector3.new(1, 0, 1)).Unit
				t.assert(ffRoot.CFrame.LookVector:Dot(toYou2) > 0.9, "after the fire he does not look back in at you")
				t.log(st:burnReport(plr.Name))
				t.waitFor(function() return st.burns[plr.Name] == nil end, B.SECONDS - B.OUT_AT + 3, "the burn never ended")
				t.eq(hum.WalkSpeed, walk, "your legs did not come back")
				t.eq(rec.model.Parent, nil, "the balcony is still there")
				local back = (root.Position - before) * Vector3.new(1, 0, 1)
				t.assert(back.Magnitude < 2, ("you were not put back: %.2f studs off"):format(back.Magnitude))
				t.assert(root.Position.Z > -48.8, "you are outside")
				-- once a day
				t.eq(st:devFire(plr.Name, "THE_BURN", nil, true), "refused: ALREADY DONE TODAY", "twice in a day")
				local _ = char
			end,
		},
		{
			-- BURN SUIT (2026-10-15): with no FIR_Firefighter template, the bucket's
			-- borrowed rig gets the Parts coat at once and the catalogue suit over
			-- it; when the suit lands, the coat comes off
			name = "the burn: a borrowed firefighter swaps the Parts coat for the catalogue suit",
			timeout = 30,
			run = function(t)
				local Stunts = require(game:GetService("ServerScriptService").Server.Services.Stunts) :: any
				t.assert(Stunts._ffWearSuit and Stunts._ffDressFallback, "THE BURN's suit path is not exposed")
				local folder = game:GetService("ServerStorage"):FindFirstChild("SetPieces")
				local tpl = folder and (folder:FindFirstChild("NPC_Plumber") or folder:FindFirstChild("INT_Intern"))
				if not tpl then t.skip("no NPC_Plumber / INT_Intern template to borrow") end
				local m = tpl:Clone()
				m.Name = "TEST_BurnSuit"
				for _, d in ipairs(m:GetDescendants()) do
					if d:IsA("BasePart") then d.Anchored = true end
				end
				m:PivotTo(CFrame.new(0, 300, 0))
				m.Parent = workspace
				t.cleanup(function() m:Destroy() end)
				Stunts._ffDressFallback(m)
				t.assert(m:FindFirstChild("FF_Coat"), "the fallback coat did not go on first")
				Stunts._ffWearSuit(m)
				t.waitFor(function() return m:GetAttribute("FireSuit") ~= nil end, 20, "the suit never finished loading")
				if m:GetAttribute("FireSuit") ~= true then
					t.assert(m:FindFirstChild("FF_Coat"), "the suit failed AND the coat came off")
					t.skip("the catalogue suit did not load here; the Parts coat stayed (the fallback)")
				end
				local suit = nil
				for _, a in ipairs(m:GetChildren()) do
					if a:IsA("Accessory") and a.AccessoryType == Enum.AccessoryType.Jacket then suit = a end
				end
				t.assert(suit ~= nil, "no jacket accessory")
				t.eq(m:FindFirstChild("FF_Coat"), nil, "the Parts coat is still on under the suit")
				t.eq(m:FindFirstChild("FF_Stripe"), nil, "the Parts stripes are still on")
				t.assert(m:FindFirstChild("FF_Helmet", true) or m:GetAttribute("HelmetFit"), "the helmet went with the coat")
			end,
		},
		{
			name = "the burn: the bell puts you back inside with your legs",
			slow = true,
			timeout = 30,
			run = function(t)
				t.needStudio("Stunts:devFire")
				local st = t.needService("stunts")
				local plr, _, root, hum = t.needCharacter()
				local walk = hum.WalkSpeed
				t.startRun()
				t.eq(st:devFire(plr.Name, "THE_BURN", nil, false), "fired THE_BURN for " .. plr.Name, "devFire")
				t.assert(root.Position.Z > (st.BURN_INNER_GLASS or -48.8), "OCT6 F2: not inside")
				t.wait(1)
				t.bell()
				t.eq(st.burns[plr.Name], nil, "the bell left the burn")
				t.eq(hum.WalkSpeed, walk, "legs")
				t.assert(root.Position.Z > -48.8, ("the bell left you outside: z=%.2f"):format(root.Position.Z))
			end,
		},
		{
			name = "the assemble shot: everybody in profit, a stand-in and a tie each, the dip, once a day",
			slow = true,
			timeout = 40,
			run = function(t)
				local s = sp(t)
				local round = t.needService("round")
				local market = t.needService("market")
				local plr = t.needCharacter()
				t.startRun()
				allowAuto(t, s)
				s.tradingSince = os.clock() - 120
				-- somebody down: nothing
				local loss = fakeClose(t, round, plr.Name, -900)
				t.wait(2.5)
				t.eq(s.assemble, nil, "fired with somebody down")
				t.eq(s.assembleDone, false, "spent with somebody down")
				-- everybody up
				loss.net = 5000
				local shocks = recordShocks(t, market)
				local all, n = s:allInProfit()
				t.assert(all, "allInProfit says no")
				local _, char0, root0, hum0 = t.needCharacter()
				local saved = root0.CFrame
				local joints0 = jointFrames(char0)
				local display0 = hum0.DisplayDistanceType
				t.waitFor(function() return s.assemble ~= nil and s.assemble.ready end, 4, "the shot never fired")
				local a = s.assemble
				t.log(s:assembleReport())
				t.eq(#a.figures, n, "one body each")
				t.eq(#a.ties, #a.figures, "one tie each")
				-- P3: the REAL character is in the ring, and there is no copy of it
				t.assert(table.find(a.figures, plr.Character) ~= nil, "your own body is not in the shot")
				t.eq(copiesOf(plr), 0, "a stand-in copy of you is in the world")
				t.assert(root0.Anchored, "your body is not held in the ring")
				for _, fig in ipairs(a.figures) do
					local r = fig.PrimaryPart
					local d = ((r.Position - a.centre) * Vector3.new(1, 0, 1)).Magnitude
					t.near(d, a.radius, 0.3, "a body is off the ring")
					t.assert(r.CFrame.LookVector:Dot(((r.Position - a.centre) * Vector3.new(1, 0, 1)).Unit) > 0.95, "a body is not facing out")
					local hum = fig:FindFirstChildOfClass("Humanoid")
					t.eq(hum and hum.DisplayDistanceType, Enum.HumanoidDisplayDistanceType.None, "a name shows")
				end
				for _, tie in ipairs(a.ties) do
					local fig = a.tieOf[tie]
					t.assert(fig and tie.Parent == a.model, "a tie is not in the shot's own model")
					local torso = fig:FindFirstChild("UpperTorso") or fig:FindFirstChild("Torso")
					local off = torso.CFrame:PointToObjectSpace(tie:GetPivot().Position)
					t.assert(off.Z < -torso.Size.Z / 2 + 0.05 and math.abs(off.X) < 0.3, "a tie is not on the front of the shirt")
				end
				t.eq(shocks._n, nil, "dipped before it landed")
				t.waitFor(function() return a.dipped end, a.secs + 1, "never dipped")
				local dip = t.Config.SPECTACLE.ASSEMBLE.DIP
				for _, asset in ipairs(t.Config.ASSETS) do
					t.near(shocks[asset.id] or 0, -dip, 1e-9, asset.id .. " dip")
				end
				t.waitFor(function() return s.assemble == nil end, 3, "never ended")
				t.eq(a.model.Parent, nil, "the shot's ties are still there")
				-- handed back exactly
				t.assert(plr.Character == char0, "respawned")
				local off = (root0.Position - saved.Position).Magnitude
				local turn = math.deg(math.acos(math.clamp(root0.CFrame.LookVector:Dot(saved.LookVector), -1, 1)))
				t.log(("handed back %.3f studs, %.2f deg from where it was taken"):format(off, turn))
				t.assert(off < 0.15 and turn < 2, ("not put back exactly: %.3f studs, %.2f deg"):format(off, turn))
				t.eq(root0.Anchored, false, "still held")
				t.eq(hum0.DisplayDistanceType, display0, "name display")
				local bad = jointDiff(joints0, jointFrames(char0))
				t.assert(#bad == 0, "joints not restored: " .. table.concat(bad, ", "))
				t.eq(copiesOf(plr), 0, "a stand-in is left over")
				t.wait(2)
				t.eq(s.assemble, nil, "fired twice in a day")
				t.eq(shocks._n, #t.Config.ASSETS, "more dips than one per ticker")
			end,
		},
		{
			name = "the group photo: the real bell poses everybody, the worst close is the caption, the frame goes up next morning",
			slow = true,
			timeout = 60,
			run = function(t)
				local s = sp(t)
				local round = t.needService("round")
				local plr, _, root = t.needCharacter()
				t.startRun()
				allowAuto(t, s)
				fakeClose(t, round, plr.Name, 1200, { asset = "OIL" })
				fakeClose(t, round, plr.Name, -4200, { asset = "BTC", leverage = 25, side = 1 })
				fakeClose(t, round, plr.Name, -800, { asset = "STONK", leverage = 5, side = -1 })
				local before = root.Position
				local savedCF = root.CFrame
				local char0 = plr.Character
				local joints0 = jointFrames(char0)
				-- the real bell's phase change
				round:_enter(t.Config.PHASE.SETTLEMENT, 999, { passed = false })   -- OCT6 OWNER: the photo is for a failed run
				t.taint("settlement")
				t.waitFor(function() return s.photo ~= nil end, 3, "no photo at the bell")
				local rec = s.photo
				local me = nil
				for _, e in ipairs(rec.people) do if e.name == plr.Name then me = e end end
				t.assert(me, "you are not in the photo")
				t.assert(root.Anchored, "you are not frozen")
				local toSpot = ((root.Position - Vector3.new(0, 0, 33)) * Vector3.new(1, 0, 1)).Magnitude
				t.assert(toSpot < 6, ("you are not in the lobby: %.2f"):format(toSpot))
				t.assert(root.CFrame.LookVector.Z < -0.95, "you are not facing the camera")
				t.assert(rec.rig and rec.rig.model.Parent, "no photographer")
				-- P3: it is your own body in the shot, posed; no copy anywhere
				t.assert(me.char == plr.Character, "the photo is not using your body")
				t.eq(copiesOf(plr), 0, "a stand-in copy of you is in the world")
				t.waitFor(function() return #jointDiff(joints0, jointFrames(char0)) > 0 end, 2, "your body never struck the pose")
				t.log(("%d joint frames turned for the pose"):format(#jointDiff(joints0, jointFrames(char0))))
				t.waitFor(function() return rec.result ~= nil end, 6, "no flash")
				t.eq(copiesOf(plr), 0, "the flash left a copy of you in the world")
				local photo = rec.result
				local mine = nil
				for _, e in ipairs(photo.entries) do if e.name == plr.Name then mine = e end end
				t.assert(mine, "you are not in the picture")
				t.eq(mine.caption, "-$4,200 · BTC 25X LONG", "caption")
				t.eq(mine.pose, "head", "pose")
				t.log(mine.display .. " / " .. mine.caption)
				t.waitFor(function() return s.photo == nil end, 5, "never let go")
				t.assert(not root.Anchored, "still frozen")
				local back = (root.Position - before).Magnitude
				local turn = math.deg(math.acos(math.clamp(root.CFrame.LookVector:Dot(savedCF.LookVector), -1, 1)))
				t.log(("put back %.3f studs, %.2f deg from where it was taken"):format(back, turn))
				t.assert(back < 0.15 and turn < 2, ("not put back exactly: %.3f studs, %.2f deg"):format(back, turn))
				local bad = jointDiff(joints0, jointFrames(char0))
				t.assert(#bad == 0, "joints not restored: " .. table.concat(bad, ", "))
				t.eq(copiesOf(plr), 0, "a stand-in is left over")
				t.eq(#s.pending, 1, "the photo is not waiting for the morning")
				t.eq(#s.gallery, 0, "hung before the morning")
				-- the next morning
				t.bell()
				t.nextDay()
				t.eq(#s.gallery, 1, "not on the wall")
				local frame = s.gallery[1].frame
				t.log(s:galleryReport())
				local pos = frame:GetPivot().Position
				t.assert(pos.X > -25 and pos.X < -24.5, ("not on the wall: x=%.2f"):format(pos.X))
				t.assert(pos.Z > 14.5 and pos.Z < 47.5 and pos.Y > 2 and pos.Y < 11, "off the gallery wall")
				local vpf = frame:FindFirstChild("Shot", true)
				t.assert(vpf and vpf:IsA("ViewportFrame") and vpf.CurrentCamera, "no viewport")
				local shot = vpf:FindFirstChildOfClass("Model")
				t.assert(shot and #shot:GetChildren() == #photo.entries, "the stand-ins are not in the photo")
				-- the stand-ins are in front of the lens
				local cam = vpf.CurrentCamera
				for _, fig in ipairs(shot:GetChildren()) do
					local p = fig:GetPivot().Position
					local v = cam.CFrame:PointToObjectSpace(p)
					t.assert(v.Z < -2, "a stand-in is behind the lens")
					local half = math.tan(math.rad(cam.FieldOfView) / 2) * -v.Z
					t.assert(math.abs(v.Y) < half, "a stand-in is out of frame vertically")
				end
				-- every caption fits its cell
				for _, d in ipairs(frame:GetDescendants()) do
					if d:IsA("TextLabel") then
						t.assert(d.TextFits, ("%s does not fit: %q"):format(d.Name, d.Text))
						t.assert(d.TextSize >= 14, d.Name .. " under 14")
					end
				end
				-- the run ends: down it comes
				round:stopRun()
				t.eq(#s.gallery, 0, "still up after the run")
				t.eq(#workspace:FindFirstChild("BrokeStreet_Gallery"):GetChildren(), 0, "a frame is left on the wall")
				local store = ServerStorage:FindFirstChild("BS_GroupPhotoStore")
				t.assert(not store or #store:GetChildren() == 0, "a photo is left in storage")
				local _ = Players
			end,
		},
		{
			-- P3 (2026-10-04): her real body stayed at the desk and a copy was
			-- in the shot. Both shots now take the seated body out of its
			-- chair and put it back IN that chair, joints exactly as they were.
			name = "the owner (2026-10-06): a bell that makes the quota takes no group photo",
			slow = true,
			timeout = 30,
			run = function(t)
				local s = sp(t)
				local round = t.needService("round")
				t.needCharacter()
				t.startRun()
				allowAuto(t, s)
				t.eq(t.Config.SPECTACLE.GROUP_PHOTO.ONLY_ON_FAIL, true, "ONLY_ON_FAIL")
				round:_enter(t.Config.PHASE.SETTLEMENT, 999, { passed = true })
				t.taint("settlement")
				t.wait((t.Config.SPECTACLE.GROUP_PHOTO.DELAY or 0.8) + 1.5)
				t.eq(s.photo, nil, "a photo on a passed bell")
			end,
		},
		{
			name = "real bodies: the photo and the assemble shot take you from your chair and put you back in it, no copies",
			slow = true,
			timeout = 60,
			run = function(t)
				local s = sp(t)
				local plr, char, root, hum = t.needCharacter()
				t.startRun()
				local seat = freeSeat()
				if not seat then
					t.skip("no free chair on the map")
					return
				end
				local function sit()
					t.sitIn(seat, hum, root, 3, "could not sit in the chair")
					t.wait(0.5)
				end
				for _, which in ipairs({ "photo", "assemble" }) do
					sit()
					local joints0 = jointFrames(char)
					local seatAt = root.Position
					if which == "photo" then
						t.assert(s:devPhoto() ~= "refused", "no photo")
					else
						t.assert(s:devAssemble() ~= "refused: nobody", "no assemble")
					end
					-- out of the chair (a client that had not yet seen the stand-up
					-- can re-report the seat for a moment; SeatSafe's watch clears it)
					t.waitFor(function() return hum.SeatPart == nil end, 1.5, which .. ": still in the chair")
					t.assert(root.Anchored, which .. ": not held")
					t.assert((root.Position - seatAt).Magnitude > 5, which .. ": your body did not go to the shot")
					t.eq(copiesOf(plr), 0, which .. ": a copy of you is in the world")
					if which == "photo" then
						t.waitFor(function() return s.photo == nil end, 10, "the photo never ended")
					else
						t.waitFor(function() return s.assemble == nil end, 12, "the assemble never ended")
					end
					t.waitFor(function() return hum.SeatPart == seat end, 2, which .. ": not back in your chair")
					t.wait(0.3)
					local d = (root.Position - seatAt).Magnitude
					t.log(("%s: back in the chair, %.3f studs from where you sat"):format(which, d))
					t.assert(d < 0.5, ("%s: %.3f studs from where you sat"):format(which, d))
					t.eq(seat.Disabled, false, which .. ": the chair was left disabled")
					t.eq(root.Anchored, false, which .. ": still anchored")
					local bad = jointDiff(joints0, jointFrames(char))
					t.assert(#bad == 0, which .. ": joints not restored: " .. table.concat(bad, ", "))
					t.eq(copiesOf(plr), 0, which .. ": a stand-in is left over")
				end
				-- out of the chair and well away from it (the next test runs the
				-- player in circles; next to a chair they sit back down in it)
				-- 2026-10-05: SeatSafe (Sit = false until empty, THEN Disabled).
				-- This used to Disable the occupied seat and destroy its weld,
				-- the pattern that can leave hum.SeatPart stuck for later tests.
				local sr = require(game:GetService("ServerScriptService").Server.Services.SeatSafe).standUp(hum, { disable = true })
				t.assert(hum.SeatPart == nil, "still in the chair after standing up")
				t.wait(0.2)
				root.CFrame = CFrame.new(0, root.Position.Y + 0.5, 30)
				t.wait(0.3)
				require(game:GetService("ServerScriptService").Server.Services.SeatSafe).restore(sr)
			end,
		},
		{
			name = "the group photo: the test harness's bell (straight to SHOP) does not take one",
			run = function(t)
				local s = sp(t)
				t.needCharacter()
				t.startRun()
				allowAuto(t, s)
				t.bell()
				t.wait(1.5)
				t.eq(s.photo, nil, "a photo at the harness bell")
				t.eq(#s.pending, 0, "a pending photo from the harness bell")
			end,
		},
		{
			-- W3 (playtest 2026-10-03): the framing grows with the crowd. Pure
			-- maths on the real layouts, checked corner by corner against the
			-- frustum, for 1, 4 and 8 people.
			name = "framing: the photo lens and the assemble orbit fit 1, 4 and 8 people (bounding box, not a fixed offset)",
			run = function(t)
				local Spectacle = require(game:GetService("ServerScriptService").Server.Services.Spectacle)
				local SF = require(game:GetService("ReplicatedStorage").Shared.ShotFraming)
				local spot = Vector3.new(0, 0, 33)
				local bull = Vector3.new(-2.6, 0, -6.75)
				local lastD, lastR = 0, 0
				for _, n in ipairs({ 1, 4, 8 }) do
					-- THE GROUP PHOTO
					local feet = {}
					for _, off in ipairs(Spectacle.photoLayout(n)) do
						table.insert(feet, Vector3.new(spot.X + off.X, off.Y, spot.Z + off.Z))
					end
					local cf, d = Spectacle.photoLens(feet)
					local pts = SF.corners(feet)
					for _, asp in ipairs({ SF.SAFE_ASPECT, SF.REF_ASPECT, 16 / 9 }) do
						local ok, fill = SF.inFrame(cf, 48, asp, pts)
						t.assert(ok, ("photo n=%d aspect %.2f: somebody is out of frame (fill %.2f)"):format(n, asp, fill))
						-- and after the client's push, with the FOV it picks (OCT6 F2:
						-- the push now ends LENS_CLEAR + PUSH in front of the
						-- camcorder, which is 0.4 behind the lens CFrame)
						local G = t.Config.SPECTACLE.GROUP_PHOTO
						local pushed = cf * CFrame.new(0, 0, -((G.LENS_CLEAR or 1.3) + (G.PUSH or 0.6) - 0.4))
						local fov = SF.fitFov(pushed, asp, pts, 48, 80)
						t.assert((SF.inFrame(pushed, fov, asp, pts)), ("photo n=%d: the pushed shot crops at FOV %d"):format(n, fov))
					end
					t.assert(cf.Position.Z > 14 and cf.Position.Z < spot.Z, ("photo n=%d: the lens left the lobby (z %.1f)"):format(n, cf.Position.Z))
					t.assert(d >= lastD - 1e-6, ("photo: %d people sit closer (%.2f) than fewer (%.2f)"):format(n, d, lastD))
					-- THE ASSEMBLE SHOT
					local ring = {}
					local radius = Spectacle.assembleRadius(n)
					for _, out in ipairs(Spectacle.assembleRing(n)) do table.insert(ring, bull + out * radius) end
					local r = math.max(SF.orbitRadius(bull, ring, 62, SF.REF_ASPECT, 1.4, 3.4),
						SF.orbitRadius(bull, ring, 62, SF.REF_ASPECT, 3.0, 3.4))
					local rpts = SF.corners(ring)
					for k = 0, 11 do
						local a = k / 12 * math.pi * 2
						for _, h in ipairs({ 1.4, 3.0 }) do
							local pos = bull + Vector3.new(math.cos(a) * r, h, math.sin(a) * r)
							t.assert((SF.inFrame(CFrame.lookAt(pos, bull + Vector3.new(0, 3.4, 0)), 62, SF.REF_ASPECT, rpts)),
								("assemble n=%d: out of frame at %d deg, h %.1f"):format(n, k * 30, h))
						end
					end
					t.assert(r > lastR, ("assemble: %d people orbit no wider (%.2f) than fewer (%.2f)"):format(n, r, lastR))
					t.log(("n=%d: photo lens %.2f studs out, assemble orbit radius %.2f (ring %.2f)"):format(n, d, r, radius))
					lastD, lastR = d, r
				end
			end,
		},
		{
			-- B7 (2026-10-04, L2): the orbit (up to ~15 studs) went through walls
			-- and desks. The client pulls the lens in to just inside the first
			-- map hit on the line from the group to the camera
			-- (ShotFraming.clearOrbit). The maths, on the real map: 8 stand-ins
			-- 4 studs off the east wall, every 15 degrees of the orbit.
			name = "framing: the assemble orbit next to a wall pulls in, never through the wall or a desk (8 stand-ins)",
			run = function(t)
				local Spectacle = require(game:GetService("ServerScriptService").Server.Services.Spectacle)
				local SF = require(game:GetService("ReplicatedStorage").Shared.ShotFraming)
				local map = workspace:FindFirstChild("BrokeStreet_Map")
				t.assert(map, "no map")
				local params = SF.orbitParams()
				local wall = workspace:Raycast(Vector3.new(3, 3.4, 0), Vector3.new(120, 0, 0), params)
				t.assert(wall, "no east wall found")
				-- a clear spot 4-8 studs off the wall: the group's chest-height
				-- centre must not itself be inside a desk or a pillar
				local op0 = OverlapParams.new()
				op0.FilterType = Enum.RaycastFilterType.Include
				op0.FilterDescendantsInstances = { map }
				op0.RespectCanCollide = true
				local centre = nil
				for _, off in ipairs({ 4, 5, 6, 7, 8 }) do
					for _, z in ipairs({ 0, 3, -3, 6, -6 }) do
						local x = wall.Position.X - off
						local floor = workspace:Raycast(Vector3.new(x, 6, z), Vector3.new(0, -20, 0), params)
						local fy = floor and floor.Position.Y or 0
						if floor and floor.Position.Y < 1 and #workspace:GetPartBoundsInRadius(Vector3.new(x, fy + 3.4, z), 0.8, op0) == 0 then
							centre = Vector3.new(x, fy, z)
							break
						end
					end
					if centre then break end
				end
				t.assert(centre, "no clear spot near the east wall")
				local ring = {}
				local radius = Spectacle.assembleRadius(8)
				for _, out in ipairs(Spectacle.assembleRing(8)) do table.insert(ring, centre + out * radius) end
				local r = math.max(SF.orbitRadius(centre, ring, 62, SF.REF_ASPECT, 1.4, 3.4),
					SF.orbitRadius(centre, ring, 62, SF.REF_ASPECT, 3.0, 3.4)) + 2.5
				local look = centre + Vector3.new(0, 3.4, 0)
				local probe = Instance.new("Part")
				probe.Shape = Enum.PartType.Ball
				probe.Size = Vector3.one * 0.6
				probe.Anchored, probe.CanCollide, probe.CanQuery = true, false, false
				local blocked, pulled, through, inside, nearest = 0, 0, {}, {}, math.huge
				local op = OverlapParams.new()
				op.FilterType = Enum.RaycastFilterType.Include
				op.FilterDescendantsInstances = { map }
				op.RespectCanCollide = true
				for k = 0, 23 do
					local a = k / 24 * math.pi * 2
					for _, h in ipairs({ 1.4, 3.0 }) do
						local pos = centre + Vector3.new(math.cos(a) * r, h, math.sin(a) * r)
						local straight = workspace:Raycast(look, pos - look, params)
						local clear, did = SF.clearOrbit(look, pos, params, 0.45, 2.5)
						if straight then
							blocked += 1
							t.assert(did, ("%d deg h %.1f: the line hits %s and the lens did not come in"):format(k * 15, h, straight.Instance.Name))
						end
						if did then pulled += 1 end
						nearest = math.min(nearest, (clear - look).Magnitude)
						-- nothing of the map between the group and the lens
						local hit = workspace:Spherecast(look, 0.3, clear - look, params)
						if hit then table.insert(through, ("%d deg h %.1f: %s"):format(k * 15, h, hit.Instance:GetFullName())) end
						-- and the lens is not inside anything
						probe.CFrame = CFrame.new(clear)
						local ins = workspace:GetPartsInPart(probe, op)   -- real geometry, not bounding boxes
						if #ins > 0 then table.insert(inside, ("%d deg h %.1f: in %s"):format(k * 15, h, ins[1]:GetFullName())) end
					end
				end
				t.log(("group at (%.1f, %.1f); "):format(centre.X, centre.Z) .. ("wall %s at x %.2f; orbit %.2f; %d of 48 lens spots blocked, %d pulled in, nearest %.2f studs from the group"):format(
					wall.Instance.Name, wall.Position.X, r, blocked, pulled, nearest))
				for i = 1, math.min(#through, 4) do t.log(through[i]) end
				for i = 1, math.min(#inside, 4) do t.log(inside[i]) end
				t.assert(blocked >= 6, "the test orbit never met the wall (" .. blocked .. ")")
				t.eq(#through, 0, "lens spots behind a wall or desk")
				t.eq(#inside, 0, "lens spots inside a part")
				t.assert(nearest >= 0.3 - 1e-3, "the lens came closer than 0.3 studs")
			end,
		},
		{
			name = "framing: the live packets carry everybody's feet (assemble and photo)",
			slow = true,
			timeout = 40,
			run = function(t)
				local s = sp(t)
				t.needCharacter()
				t.startRun()
				t.assert(s:devAssemble() ~= "refused: nobody", "no assemble")
				local a = s.assemble or s.lastAssemble
				t.assert(a.packet and typeof(a.packet.points) == "table", "the assemble packet has no points")
				t.eq(#a.packet.points, #a.figures, "a point per stand-in")
				t.waitFor(function() return s.assemble == nil end, a.secs + 3, "the assemble never ended")
				t.assert(s:devPhoto() ~= "refused", "no photo")
				local ph = s.photo or s.lastPhoto
				t.assert(ph.packet and typeof(ph.packet.points) == "table", "the photo packet has no points")
				t.eq(#ph.packet.points, #ph.people, "a point per person")
				t.assert(typeof(ph.packet.cam) == "CFrame", "no lens")
				t.log(("photo lens %.2f studs out for %d"):format(ph.camDist or -1, #ph.people))
				t.waitFor(function() return s.photo == nil end, 10, "the photo never ended")
			end,
		},
		{
			-- OCT6 F2 (the owner: "a navy circle whooshes in and out before the
			-- flash"). The client's camera started 0.4 in front of the camcorder's
			-- pivot, inside its lens hood (0.88 long). Now: every point of the
			-- push is outside every part of the tripod set, with the near plane.
			name = "the group photo (OCT6 F2): the camera's whole push is outside the camcorder and tripod",
			slow = true,
			timeout = 30,
			run = function(t)
				local s = sp(t)
				t.needCharacter()
				t.startRun()
				t.assert(s:devPhoto() ~= "refused", "no photo")
				local ph = s.photo
				t.assert(ph and ph.packet, "no photo record")
				local pk = ph.packet
				t.assert(typeof(pk.lensClear) == "number" and typeof(pk.push) == "number", "the packet has no lens clearance")
				local tripod = ph.model:FindFirstChild("PHO_Tripod")
				t.assert(tripod, "no tripod")
				local function inside(p: Vector3, pad: number): string?
					for _, d in ipairs(tripod:GetDescendants()) do
						if d:IsA("BasePart") then
							local l = d.CFrame:PointToObjectSpace(p)
							local h = d.Size / 2 + Vector3.one * pad
							if math.abs(l.X) <= h.X and math.abs(l.Y) <= h.Y and math.abs(l.Z) <= h.Z then return d:GetFullName() end
						end
					end
					return nil
				end
				-- the cause, measured: the old start
				t.log("the old start (the lens CFrame) is inside: " .. tostring(inside(pk.cam.Position, 0)))
				local a, b = pk.lensClear - 0.4, pk.lensClear + pk.push - 0.4
				local bad = {}
				for k = 0, 10 do
					local d = a + (b - a) * k / 10
					local where = inside((pk.cam * CFrame.new(0, 0, -d)).Position, 0.12)
					if where then table.insert(bad, ("%.2f in front: %s"):format(d, where)) end
				end
				for i = 1, math.min(#bad, 4) do t.log(bad[i]) end
				t.eq(#bad, 0, "camera positions inside the camcorder / tripod")
				-- the group is still in frame from the end of the push
				local SF = require(game:GetService("ReplicatedStorage").Shared.ShotFraming)
				local pts = SF.corners(pk.points)
				local endCF = pk.cam * CFrame.new(0, 0, -b)
				local fov = SF.fitFov(endCF, SF.REF_ASPECT, pts, 48, 80)
				t.assert((SF.inFrame(endCF, fov, SF.REF_ASPECT, pts)), "the pushed-in shot crops somebody")
				t.log(("push %.2f -> %.2f studs in front of the lens CFrame, FOV %d"):format(a, b, fov))
				t.waitFor(function() return s.photo == nil end, 10, "the photo never ended")
			end,
		},
		{
			-- OCT6 F2 (the owner: THE ASSEMBLE SHOT "puts the camera inside the
			-- bull"). On the real map, round the real bull, 1 / 4 / 8 people:
			-- the client's orbit (open side, cast from the ring, the rise) never
			-- puts the lens inside a part of the map (real geometry).
			name = "the assemble shot (OCT6 F2): the orbit round the bull never puts the lens inside the bull or anything",
			run = function(t)
				local Spectacle = require(game:GetService("ServerScriptService").Server.Services.Spectacle)
				local SF = require(game:GetService("ReplicatedStorage").Shared.ShotFraming)
				local SR = require(game:GetService("ReplicatedStorage").Shared.StagingRules)
				local A = t.Config.SPECTACLE.ASSEMBLE
				local map = workspace:FindFirstChild("BrokeStreet_Map")
				t.assert(map, "no map")
				local bull = map:FindFirstChild("BUL_BullStatue", true)
				t.assert(bull, "no bull")
				local centre = Vector3.new(-2.6, 0, -6.75)
				local params = SF.orbitParams()
				local op = OverlapParams.new()
				op.FilterType = Enum.RaycastFilterType.Include
				op.FilterDescendantsInstances = { map }
				local probe = Instance.new("Part")
				probe.Shape = Enum.PartType.Ball
				probe.Size = Vector3.one * 0.5
				probe.Anchored, probe.CanCollide, probe.CanQuery = true, false, false
				local look = centre + Vector3.new(0, 3.4, 0)
				local sweep = math.rad(A.SWEEP_DEG or 220)
				for _, n in ipairs({ 1, 4, 8 }) do
					local ringR = Spectacle.assembleRadius(n)
					local feet = {}
					for _, out in ipairs(Spectacle.assembleRing(n)) do table.insert(feet, centre + out * ringR) end
					local r = math.max(SF.orbitRadius(centre, feet, 62, SF.REF_ASPECT, 1.4, 3.4),
						SF.orbitRadius(centre, feet, 62, SF.REF_ASPECT, 3.0, 3.4)) + 2.5
					local clear = SF.clearanceAround(centre, 3.4, 2.2, r, ringR, 24, params, 0.45)
					local best = SR.bestSweepStart(clear, math.ceil((A.SWEEP_DEG or 220) / 15))
					local start = (best - 1) / 24 * math.pi * 2
					local inBull, inAny, oldInBull = 0, {}, 0
					for k = 0, 30 do
						local e = k / 30
						local eased = e * e * (3 - 2 * e)
						local a = start + sweep * eased
						local rr = r - 2.5 * eased
						local pos = centre + Vector3.new(math.cos(a) * rr, 1.4 + 1.6 * eased, math.sin(a) * rr)
						local full = (pos - look).Magnitude
						local _, want = SF.clearOrbitFrom(look, pos, params, ringR, 0.45)
						local rise = SR.orbitLift(full, want, A.MAX_LIFT or 3.5)
						pos = centre + Vector3.new(math.cos(a) * rr, 1.4 + 1.6 * eased + rise, math.sin(a) * rr)
						local _, want2 = SF.clearOrbitFrom(look, pos, params, ringR, 0.45)
						local lens = look + (pos - look).Unit * want2
						probe.CFrame = CFrame.new(lens)
						for _, hit in ipairs(workspace:GetPartsInPart(probe, op)) do
							if hit:IsDescendantOf(bull) then inBull += 1 end
							table.insert(inAny, ("%d deg: %s"):format(math.floor(math.deg(a)) % 360, hit:GetFullName()))
						end
						-- the old way (cast from the centre, inside the bull), for the log
						local old = SF.clearOrbit(look, pos, params, 0.45, 2.5)
						probe.CFrame = CFrame.new(old)
						for _, hit in ipairs(workspace:GetPartsInPart(probe, op)) do
							if hit:IsDescendantOf(bull) then oldInBull += 1 break end
						end
					end
					t.log(("n=%d: ring %.2f, orbit %.2f, open side starts at %d deg; lens in the bull %d of 31 (the old cast: %d)"):format(
						n, ringR, r, (best - 1) * 15, inBull, oldInBull))
					for i = 1, math.min(#inAny, 3) do t.log("  " .. inAny[i]) end
					t.eq(inBull, 0, ("n=%d: the lens went inside the bull"):format(n))
					t.eq(#inAny, 0, ("n=%d: the lens went inside part of the map"):format(n))
				end
			end,
		},
		{
			-- OCT6 F2 (the owner: the forklift dumps "a green translucent box").
			name = "the money pile (OCT6 F2): real cash bricks ride in on the forks and come off one by one; no placeholder box",
			slow = true,
			timeout = 70,
			run = function(t)
				local s = sp(t)
				t.startRun()
				t.assert(s:moneyPile(), "moneyPile refused")
				local pile = s.pile
				local loads = {}
				for _, b in ipairs(pile.loadBricks) do table.insert(loads, b) end
				t.assert(#loads >= 1 and #loads == pile.loadCount, ("load bricks %d, count %s"):format(#loads, tostring(pile.loadCount)))
				t.eq(#loads, math.min(pile.bricks, 20), "one load brick per heap brick, up to 20")
				local carrier = pile.parts.load
				t.eq(carrier.Transparency, 1, "the PIL_Load carrier is visible")
				local fork = pile.fork
				for _, d in ipairs(fork:GetDescendants()) do
					if d:IsA("BasePart") and d.Transparency < 1 then
						t.assert(d.Material ~= Enum.Material.Glass, "a glass part on the forklift: " .. d.Name)
					end
				end
				-- the bricks sit on the pallet, inside its footprint
				t.wait(0.3)
				for _, b in ipairs(loads) do
					t.assert(b.Name == "PIL_LoadBrick" and b.Parent == fork, "a load brick is not on the forklift")
					local l = carrier.CFrame:PointToObjectSpace(b:GetPivot().Position)
					t.assert(math.abs(l.X) < 1.8 and math.abs(l.Z) < 1.8, ("a load brick is off the pallet: %s"):format(t.fmt(l)))
					for _, p in ipairs(b:GetDescendants()) do
						if p:IsA("BasePart") then t.assert(p.Transparency < 0.5, "a load brick is see-through: " .. p.Name) end
					end
				end
				t.waitFor(function() return pile.state == "sitting" or pile.state == "done" end, 55, "never finished: " .. s:pileReport())
				t.log(s:pileReport())
				t.eq(pile.loadLeft, 0, "bricks left on the forks after the dump")
				for _, b in ipairs(loads) do t.eq(b.Parent, nil, "a load brick stayed on the forks") end
				t.eq(#pile.heap:GetChildren(), pile.bricks, "the heap is not the count")
				t.bell()
			end,
		},
		{
			-- W3: the camera stayed jammed on her after the photo when she was
			-- running. Measured on the CLIENT through the probe.
			name = "camera: the photo and the assemble shot taken while RUNNING give the camera back as it was",
			slow = true,
			timeout = 60,
			run = function(t)
				local Probe = require(game:GetService("ServerScriptService").Server.Dev.Tests._CameraProbe)
				local s = sp(t)
				local plr = t.needCharacter()
				t.startRun()
				Probe.ready(t, plr)
				Probe.aim(t, plr, Vector3.new(0.4, -0.28, -0.87))
				Probe.move(t, plr, 50)
				t.cleanup(function() pcall(Probe.stop, t, plr) end)
				t.wait(0.6)
				local before = Probe.state(t, plr)
				t.log("before: " .. Probe.fmt(before))
				t.assert(before.moving, "the character is not running")
				-- the photo
				t.assert(s:devPhoto() ~= "refused", "no photo")
				t.wait(1)
				local mid = Probe.state(t, plr)
				t.log("photo: " .. Probe.fmt(mid))
				t.eq(mid.camType, "Scriptable", "the photo did not take the camera")
				t.eq(#mid.owners, 1, "the photo is not holding the camera")
				t.assert(mid.fov >= 48, "the photo's FOV is under 48")
				t.waitFor(function() return s.photo == nil end, 10, "the photo never ended")
				t.wait(0.6)
				Probe.check(t, Probe.state(t, plr), before, "after the photo")
				-- the assemble shot, still running
				local before2 = Probe.state(t, plr)
				t.assert(s:devAssemble() ~= "refused: nobody", "no assemble")
				t.wait(1)
				local mid2 = Probe.state(t, plr)
				t.eq(mid2.camType, "Scriptable", "the assemble shot did not take the camera")
				t.eq(#mid2.owners, 1, "the assemble shot is not holding the camera")
				t.waitFor(function() return s.assemble == nil end, 12, "the assemble never ended")
				t.wait(0.6)
				Probe.check(t, Probe.state(t, plr), before2, "after the assemble")
				t.assert(Probe.state(t, plr).moving, "they stopped running")
			end,
		},
		{
			-- 2026-10-04, the owner: "I am still running for some reason when
			-- the things end." The bell's photo held her body mid-stride: root
			-- anchored, MoveDirection (0.02, 0, 1.00), RunAnim weight 1.00 for
			-- the whole settlement card. Measured on the CLIENT (client/BodyHold).
			name = "the bell while RUNNING: she stands still for the photo (no run track, controls off), runs again after; seated stays seated",
			slow = true,
			timeout = 90,
			run = function(t)
				local Probe = require(game:GetService("ServerScriptService").Server.Dev.Tests._CameraProbe)
				local s = sp(t)
				local round = t.needService("round")
				local plr, _, root, hum = t.needCharacter()
				t.startRun()
				allowAuto(t, s)
				-- FLAKE (2026-10-12): the setup puts the body back on its feet
				-- and waits (bounded) for a real run; the check below is as it was
				local before = freeAndRunning(t, s, Probe, plr, root, hum, 60)
				t.log("running: " .. Probe.bodyFmt(before))
				t.assert(before.moving and (before.locoWeight or 0) > 0.5, "the character is not running")
				-- the REAL bell (TRADING -> SETTLEMENT): the photo
				round:_enter(t.Config.PHASE.SETTLEMENT, 999, { passed = false })   -- OCT6 OWNER: the photo is for a failed run
				t.taint("settlement")
				t.waitFor(function() return s.photo ~= nil and root.Anchored end, 4, "no photo at the bell")
				t.wait(0.6)
				Probe.still(t, Probe.state(t, plr), "the photo, 0.6 s in")
				t.wait(1.2)
				Probe.still(t, Probe.state(t, plr), "the photo, 1.8 s in")
				-- the assemble shot holds the same way
				t.waitFor(function() return s.photo == nil end, 8, "the photo never ended")
				t.wait(1)
				Probe.free(t, Probe.state(t, plr), "after the photo")
				t.assert(s:devAssemble() ~= "refused: nobody", "no assemble")
				t.waitFor(function() return s.assemble ~= nil and root.Anchored end, 3, "the assemble did not hold the body")
				t.wait(0.8)
				Probe.still(t, Probe.state(t, plr), "the assemble shot")
				t.waitFor(function() return s.assemble == nil end, 12, "the assemble never ended")
				t.wait(1)
				Probe.free(t, Probe.state(t, plr), "after the assemble")
				-- seated at the bell: back in the chair, sitting on her client too
				Probe.stop(t, plr)
				t.wait(0.5)
				local seat = freeSeat()
				if not seat then t.skip("no free chair to sit in") end
				plr.Character:PivotTo(seat.CFrame + Vector3.new(0, 3, 0))
				t.wait(0.3)
				t.sitIn(seat, hum, root, 3, "could not sit down")
				t.wait(0.8)
				t.assert(s:devPhoto() ~= "refused", "no seated photo")
				t.waitFor(function() return s.photo == nil end, 8, "the seated photo never ended")
				t.wait(1.2)
				local sat = Probe.state(t, plr)
				t.log("after the seated photo: " .. Probe.bodyFmt(sat))
				t.eq(hum.SeatPart, seat, "not back in the chair (server)")
				t.eq(sat.sit, true, "not sitting on her own client")
				t.eq(sat.humState, "Seated", "her client's Humanoid is not Seated")
				t.assert(tostring(sat.tracks):find("sit/", 1, true), "no sit animation: " .. tostring(sat.tracks))
				t.eq(sat.controlsOff, false, "controls not given back in the chair")
				hum.Sit = false
			end,
		},
	},
}
