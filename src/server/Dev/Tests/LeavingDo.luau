--!nonstrict
--[[
	LeavingDo — OCT3 LANE L3b (2026-10-04): THE LEAVING DO scene, the FBI
	agents for the boat card, the POOL costume, the humidor and ice bucket
	stations, the build stamp. Everything MEASURED off the datamodel.

	The one ending this walks into (CASHOUT) is preceded by an assert that
	the run is dev-tainted, like the Endings suite.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local function sp(t)
	local s = t.needService("setPieces")
	if not s.leavingDo then t.fail("SetPiecesParty is not installed on SetPieces") end
	return s
end

local function stage(name)
	local f = workspace:FindFirstChild("BrokeStreet_Stage")
	return f and f:FindFirstChild(name)
end

local function accessoryIds(hum)
	local ok, desc = pcall(function() return hum:GetAppliedDescription() end)
	if not ok or not desc then return {} end
	local ids = {}
	for _, e in ipairs(desc:GetAccessories(true)) do table.insert(ids, e.AssetId) end
	table.sort(ids)
	return ids
end

local function countAccessories(char)
	local n = 0
	for _, c in ipairs(char:GetChildren()) do
		if c:IsA("Accessory") then n += 1 end
	end
	return n
end

return {
	suite = "LeavingDo",
	order = 82,
	tests = {
		{
			name = "the FBI agents are published, posed, anchored, feet on y = 0",
			run = function(t)
				local s = sp(t)
				local ok, msg = s:publishFbiAgents()
				t.assert(ok, "publishFbiAgents: " .. tostring(msg))
				t.log(msg)
				local pair = ReplicatedStorage:FindFirstChild("SetPieceModels")
					and ReplicatedStorage.SetPieceModels:FindFirstChild("BOT_FBIAgents")
				t.assert(pair and pair:IsA("Model"), "no SetPieceModels.BOT_FBIAgents")
				local a1, a2 = pair:FindFirstChild("Agent1"), pair:FindFirstChild("Agent2")
				t.assert(a1 and a2, "the pair is not two agents")
				for _, d in ipairs(pair:GetDescendants()) do
					if d:IsA("BasePart") then t.assert(d.Anchored, d:GetFullName() .. " is not anchored") end
					t.assert(not d:IsA("BaseScript"), "a script in the agents: " .. d:GetFullName())
				end
				for _, a in ipairs({ a1, a2 }) do
					local low = math.huge
					for _, n in ipairs({ "LeftFoot", "RightFoot", "Left Leg", "Right Leg" }) do
						local p = a:FindFirstChild(n)
						if p then low = math.min(low, p.Position.Y - p.Size.Y / 2) end
					end
					t.near(low, 0, 0.35, a.Name .. "'s soles")
					local head = a:FindFirstChild("Head")
					t.assert(head and head.Position.Y > 3.5, a.Name .. "'s head is not up where a head goes")
					t.assert((a:GetAttribute("Placed") or 0) >= 10, a.Name .. " posed only "
						.. tostring(a:GetAttribute("Placed")) .. " parts")
				end
				-- Agent1 points at the lens: his right hand well forward (-Z) of his chest
				local torso1 = a1:FindFirstChild("UpperTorso") or a1:FindFirstChild("Torso")
				local hand1 = a1:FindFirstChild("RightHand") or a1:FindFirstChild("Right Arm")
				t.assert(torso1 and hand1, "Agent1 has no torso / right hand")
				local rel1 = torso1.CFrame:PointToObjectSpace(hand1.Position)
				t.log(("Agent1 right hand in torso space %.2f, %.2f, %.2f"):format(rel1.X, rel1.Y, rel1.Z))
				t.assert(rel1.Z < -1.2, "Agent1 is not pointing forward (hand z " .. ("%.2f"):format(rel1.Z) .. ")")
				-- Agent2's arms are folded: both hands in front of the chest, near the middle
				local torso2 = a2:FindFirstChild("UpperTorso")
				local rh, lh = a2:FindFirstChild("RightHand"), a2:FindFirstChild("LeftHand")
				if torso2 and rh and lh then
					local r = torso2.CFrame:PointToObjectSpace(rh.Position)
					local l = torso2.CFrame:PointToObjectSpace(lh.Position)
					t.log(("Agent2 hands in torso space R %.2f,%.2f,%.2f  L %.2f,%.2f,%.2f"):format(r.X, r.Y, r.Z, l.X, l.Y, l.Z))
					t.assert(r.Z < -0.2 and l.Z < -0.2, "Agent2's hands are not in front of his chest")
					t.assert(math.abs(r.X) < 1.0 and math.abs(l.X) < 1.0, "Agent2's hands are not across his chest")
				end
			end,
		},
		{
			name = "the leaving do: interns, cake, banner, ball, lasers, confetti, shades; all gone after",
			slow = true,
			timeout = 60,
			run = function(t)
				local s = sp(t)
				t.startRun()
				local ok, why = s:leavingDo(7)
				t.assert(ok, "leavingDo: " .. tostring(why))
				t.log(why)
				local rec = s.leavingRec
				t.assert(rec and rec.alive, "no live leavingRec")
				t.assert(#rec.interns >= 3, ("only %d interns came"):format(#rec.interns))
				for _, it in ipairs(rec.interns) do
					t.assert(it.Parent == workspace, "an intern is not on the floor")
					t.assert(it:GetAttribute("BSLeavingDo") == true, "an intern not marked BSLeavingDo")
					local d = (it:GetPivot().Position - rec.centre)
					t.assert(Vector3.new(d.X, 0, d.Z).Magnitude < 12, "an intern is not round the cake")
				end
				local m = rec.model
				t.assert(m and m.Parent, "no LVD_Party on the floor")
				t.assert(m:FindFirstChild("LVD_Cake1") and m:FindFirstChild("LVD_Cake2"), "no cake")
				local top = m:FindFirstChild("LVD_TableTop")
				t.assert(top and top.Position.Y > 2 and top.Position.Y < 3, "the table top is not at table height")
				local banner = m:FindFirstChild("LVD_Banner")
				local label = banner and banner:FindFirstChildWhichIsA("SurfaceGui")
				label = label and label:FindFirstChildWhichIsA("TextLabel")
				t.assert(label and label.Text == t.Config.LEAVING_DO_SCENE.BANNER, "the banner does not say "
					.. tostring(t.Config.LEAVING_DO_SCENE.BANNER))
				t.assert(rec.glasses and rec.glasses.Parent, "the bull has no sunglasses")
				if t.svc.stunts then
					t.assert(rec.show, "no light show (Stunts is loaded)")
					local beams = 0
					for _, d in ipairs(m:GetDescendants()) do
						if d:IsA("Beam") then beams += 1 end
					end
					t.eq(beams, t.Config.LEAVING_DO_SCENE.BEAMS, "laser beams in the party")
				end
				t.log("ball: " .. tostring(rec.ball ~= nil))
				t.wait(4)
				t.assert(rec.confettiBursts >= 1, "no confetti burst in 4 s")
				t.assert(rec.hops >= #rec.interns, ("only %d hops in 4 s"):format(rec.hops))
				t.waitFor(function() return s.leavingRec == nil end, 8, "the party outlived its seconds")
				t.assert(not m.Parent, "LVD_Party still on the floor")
				for _, it in ipairs(rec.interns) do
					t.assert(not it.Parent, "a party intern is still on the floor")
				end
				t.assert(not (rec.ball and rec.ball.Parent), "the disco ball is still up")
			end,
		},
		{
			name = "a real CASHOUT throws the party; LOBBY takes it down",
			slow = true,
			timeout = 60,
			run = function(t)
				local s = sp(t)
				local round = t.needService("round")
				t.startRun("Broker")
				t.assert(round.devTainted == true, "REFUSING to cash out an untainted run")
				round:_cashOut()
				t.eq(round.lastSummary and round.lastSummary.ending, "LEAVING_DO", "ending")
				local rec = t.waitFor(function() return s.leavingRec end, 5, "CASHOUT did not throw the party")
				t.assert(#rec.interns >= 1, "a party with nobody at it")
				round:_enter(t.Config.PHASE.LOBBY, 0)
				t.waitFor(function() return s.leavingRec == nil end, 3, "LOBBY did not take the party down")
				t.assert(not (rec.model and rec.model.Parent), "LVD_Party after LOBBY")
			end,
		},
		{
			name = "pool party: into the water, the POOL costume on; the bell takes it off exactly",
			slow = true,
			timeout = 90,
			run = function(t)
				local s = sp(t)
				local pr = t.needService("pranks")
				local plr, char, root, hum = t.needCharacter()
				local beforeIds = accessoryIds(hum)
				local beforeCount = countAccessories(char)
				t.startRun()
				s:poolParty(30)
				local flood = s.flood
				t.assert(flood, "no flood")
				local rec = s.poolCostumeRec
				t.assert(rec and rec.flood == flood, "the pool costume watcher did not start")
				-- a puddle comes to the player rather than the player to it
				local w = t.waitFor(function()
					for _, p in ipairs(flood.parts) do
						if p.Name == "WTR_Puddle" and p.Parent then return p end
					end
					return nil
				end, 15, "no puddle")
				local at = root.Position
				w.CFrame = CFrame.new(at.X, w.Position.Y, at.Z) * (w.CFrame - w.CFrame.Position)
				t.assert(CollectionService:HasTag(w, "BS_Water"), "the puddle is not BS_Water")
				t.assert(s:_inWater(w, root.Position), "the root does not test as in the water")
				t.waitFor(function() return rec.dressed[plr.Name] == true end, 15, "the POOL costume never went on")
				t.assert(table.find(pr:wearing(plr.Name), "POOL@POOL_PARTY"), "Pranks does not list POOL@POOL_PARTY")
				local char2 = plr.Character
				t.assert(countAccessories(char2) > beforeCount, "no new accessory on")
				t.bell()
				t.waitFor(function() return #pr:wearing(plr.Name) == 0 end, 15, "still wearing it after the bell")
				t.wait(0.5)
				local _, _, hum3 = t.character(plr)
				t.eq(countAccessories(plr.Character), beforeCount, "accessories after the bell")
				local afterIds = accessoryIds(hum3)
				t.eq(table.concat(afterIds, ","), table.concat(beforeIds, ","), "the description's accessories after the bell")
			end,
		},
		{
			name = "stations: prompts on the humidor and ice bucket; one borrowed cigar; an owner's lent bottle stacks and only it goes at the bell",
			slow = true,
			timeout = 45,
			run = function(t)
				local it = t.needService("interact")
				t.assert(it.takeFromStation, "Stations is not installed on Interactables")
				for _, id in ipairs({ "CIGAR", "CHAMPAGNE" }) do
					local st = it.stations and it.stations[id]
					t.assert(st, "no " .. id .. " station (is the prop on the map?)")
					t.assert(st.prompt and st.prompt.Parent == st.host, id .. " has no prompt")
					t.eq(st.prompt.KeyboardKeyCode, Enum.KeyCode.F, id .. " prompt key")
				end
				local plr, char, _, hum = t.needCharacter()
				local name = it.toolTemplates.CIGAR.Name
				-- your own cigar first, out of the way, so the borrow is tested
				local own = {}
				for _, where in ipairs({ char, plr:FindFirstChildOfClass("Backpack") }) do
					local c = where and where:FindFirstChild(name)
					if c then table.insert(own, c) c.Parent = nil end
				end
				-- OCT6 F4: and out of the bag (the spawn kit puts the cigar there)
				local inv = it.inventory
				local bagged = if inv then inv.detach(plr, name) else {}
				t.cleanup(function()
					for _, c in ipairs(bagged) do inv.give(plr, c, { quiet = true, overflow = "bag" }) end
				end)
				t.cleanup(function()
					for _, c in ipairs(own) do
						if not (plr:FindFirstChildOfClass("Backpack") and plr.Backpack:FindFirstChild(name)) then
							c.Parent = plr:FindFirstChildOfClass("Backpack")
						end
					end
				end)
				t.startRun()
				it.stationTaken[plr.Name] = nil
				local ok, what = it:takeFromStation(plr, "CIGAR")
				t.assert(ok, "take: " .. tostring(what))
				t.eq(what, "borrowed", "the first take")
				local tool = t.waitFor(function() return plr.Character and plr.Character:FindFirstChild(name) end, 3,
					"the cigar is not in the hand")
				t.eq(tool:GetAttribute("BSBorrowed"), true, "BSBorrowed on the cigar")
				t.assert(it:_owns(plr, "CIGAR"), "_owns is not true while holding the borrowed cigar")
				-- a second take puts the same one in the hand; a third after losing it is refused
				hum:UnequipTools()
				local ok2, what2 = it:takeFromStation(plr, "CIGAR")
				t.assert(ok2 and what2 == "borrowed", "second take: " .. tostring(what2))
				tool:Destroy()
				local ok3, what3 = it:takeFromStation(plr, "CIGAR")
				t.assert(not ok3 and what3 == "already", "a second cigar the same day: " .. tostring(what3))
				-- OCT6 STATIONS (2026-10-07): an OWNER takes a bottle too. Their
				-- own bottle is in the hotbar; the lent one stacks on it; the bell
				-- takes only the lent one.
				local bname = it.toolTemplates.CHAMPAGNE.Name
				local ownBottles = if inv then inv.detach(plr, bname) else {}
				t.cleanup(function()
					if inv then inv.remove(plr, bname) end
					for _, c in ipairs(ownBottles) do inv.give(plr, c, { quiet = true, overflow = "bag" }) end
				end)
				-- room for it: the hotbar's other stacks into the bag, back after
				if inv then
					local keys = {}
					for _, sl in pairs(inv.snapshot(plr).slots) do table.insert(keys, sl.key) end
					for _, k in ipairs(keys) do inv.stash(plr, k) end
					t.cleanup(function()
						for _, k in ipairs(keys) do pcall(inv.unstash, plr, k, false) end
					end)
				end
				local mine = it.toolTemplates.CHAMPAGNE:Clone()
				if inv then
					local okG, whyG = inv.give(plr, mine, { quiet = true, overflow = "bag" })
					t.assert(okG, "own bottle: " .. tostring(whyG))
				else
					mine.Parent = plr.Backpack
				end
				local ok4, what4 = it:takeFromStation(plr, "CHAMPAGNE")
				t.assert(ok4, "bottle: " .. tostring(what4))
				t.eq(what4, "borrowed", "an owner still gets today's bottle")
				local lent = it.borrowed[plr.Name] and it.borrowed[plr.Name].CHAMPAGNE
				t.assert(lent and lent ~= mine, "no lent bottle on the books")
				t.eq(lent:GetAttribute("BSBorrowed"), true, "BSBorrowed on the lent bottle")
				if inv then t.eq(inv.count(plr, bname), 2, "the lent bottle stacks on the own one") end
				t.bell()
				t.waitFor(function() return lent.Parent == nil end, 3, "the lent bottle outlived the bell")
				t.assert(mine.Parent ~= nil, "the bell took the owner's own bottle")
				t.eq(mine:GetAttribute("BSBorrowed"), nil, "the own bottle is not marked lent")
				if inv then t.eq(inv.count(plr, bname), 1, "the owner keeps exactly their own") end
			end,
		},
		{
			name = "stations (OCT6): a non-owner gets a lent cigar; the bell takes it back even from the bag",
			slow = true,
			timeout = 45,
			run = function(t)
				local it = t.needService("interact")
				local inv = it.inventory
				t.assert(it.takeFromStation and inv, "Stations / Inventory not installed")
				local plr = t.needCharacter()
				local name = it.toolTemplates.CIGAR.Name
				local own = inv.detach(plr, name)
				local takenBefore = it.stationTaken[plr.Name]
				t.cleanup(function()
					inv.remove(plr, name)
					for _, c in ipairs(own) do inv.give(plr, c, { quiet = true, overflow = "bag" }) end
					it.stationTaken[plr.Name] = takenBefore
				end)
				t.eq(inv.count(plr, name), 0, "no cigar of any kind before the take")
				t.startRun()
				it.stationTaken[plr.Name] = nil
				local ok, what = it:takeFromStation(plr, "CIGAR")
				t.assert(ok, "take: " .. tostring(what))
				t.eq(what, "borrowed", "a non-owner gets one")
				local lent = it.borrowed[plr.Name] and it.borrowed[plr.Name].CIGAR
				t.assert(lent, "no lent cigar on the books")
				t.assert(it:_owns(plr, "CIGAR"), "_owns is not true while holding the lent cigar")
				-- put away in the bag: the bell still finds it
				local okS, whyS = inv.stash(plr, name)
				t.assert(okS, "stash: " .. tostring(whyS))
				t.eq((inv.has(plr, name)), "bag", "the lent cigar is in the bag")
				t.bell()
				t.waitFor(function() return lent.Parent == nil end, 3, "the lent cigar outlived the bell (bag)")
				t.eq(inv.count(plr, name), 0, "nothing of it left: hand, backpack, stack or bag")
			end,
		},
		{
			name = "the build stamp: an 8-hex hash, a line, a disk check that answers",
			run = function(t)
				local BI = require(ReplicatedStorage.Shared:WaitForChild("BuildInfo") :: ModuleScript)
				local s = BI.stamp()
				t.assert(type(s.hash) == "string" and s.hash:match("^%x%x%x%x%x%x%x%x$"), "hash " .. tostring(s.hash))
				t.assert((tonumber(s.files) or 0) > 50, "files " .. tostring(s.files))
				local line = BI.line()
				t.assert(line:find(s.hash, 1, true), "the line has no hash: " .. line)
				local state, disk = BI.checkDisk()
				t.log(line .. " · disk check: " .. tostring(state) .. " " .. tostring(disk))
				t.assert(state == "CURRENT" or state == "STALE" or state:sub(1, 7) == "UNKNOWN", "state " .. tostring(state))
			end,
		},
	},
}
