--!nonstrict
--[[
	Tester — TESTER (2026-10-18; docs/TESTER_2026-10-18.md). The dev panel's
	TESTER tab (Dev/Tester) and its PLAYTEST rows "12 · GOLF & TOYS".

	  list      every cosmetic in Config (COSMETICS, PASS_COSMETICS, the group
	            lanyard) has a TRY ON row and a TAKE OFF row; every PLAYTEST
	            "12" row resolves.
	  refused   a request from a non-player gets "Not authorised." from the
	            panel, and every tester action refuses on its own second
	            check when DevPanel:_authorised says no (nothing is lent,
	            nobody moves, no round starts).
	  persist   a loan writes nothing: no Save:_dirty / _saveSoon / _write
	            while lending and ending, the profile's equipped, cosmetics
	            and loadouts are unchanged, equippedOf and ownsCosmetic never
	            name the loan, and a leave clears it.
	  restore   END LOAN puts back the exact look (accessories, BodyColors,
	            clothes, desk props), and loaned pieces carry BSLoan.
	  putt      the loaned green after SIT/STAND: adopted, BSLoan, a held
	            PERFECT scores once, and luck answers "loan" (Studio).
	  course    TELEPORT TO THE BACK NINE lands off the felt and outside the
	            course box, on the floor, within the rack's prompt.
	  dev round START AT HOLE 5 then SKIP: the round ends, the board is untouched.

	    hook:Invoke("tests", "run", "Tester")
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local function shared(name: string): any
	return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild(name))
end

local function testerOf(t)
	local tester = t.needService("tester")
	local dp = t.needService("devPanel")
	return tester, dp
end

-- every cosmetic id the game knows (the same three lists the Wardrobe builds)
local function allIds(C): { string }
	local out, seen = {}, {}
	local function add(it)
		if typeof(it) == "table" and typeof(it.id) == "string" and not seen[it.id] then
			seen[it.id] = true
			table.insert(out, it.id)
		end
	end
	for _, it in ipairs(C.COSMETICS or {}) do add(it) end
	for _, it in ipairs(C.PASS_COSMETICS or {}) do add(it) end
	if C.GROUP_REWARD and C.GROUP_REWARD.ITEM then add(C.GROUP_REWARD.ITEM) end
	return out
end

local function deepCopy(v: any): any
	if typeof(v) ~= "table" then return v end
	local o = {}
	for k, x in pairs(v) do o[k] = deepCopy(x) end
	return o
end

local function sameTable(a: any, b: any): boolean
	if typeof(a) ~= "table" or typeof(b) ~= "table" then return a == b end
	for k, v in pairs(a) do
		if not sameTable(v, b[k]) then return false end
	end
	for k in pairs(b) do
		if a[k] == nil then return false end
	end
	return true
end

-- the look, as data: every accessory (name + wardrobe id), BodyColors, the
-- clothes, and this player's desk props
local function lookOf(plr: Player, char: Model): string
	local parts = {}
	for _, d in ipairs(char:GetChildren()) do
		if d:IsA("Accessory") then
			table.insert(parts, ("acc:%s/%s/%s"):format(d.Name, tostring(d:GetAttribute("BSWardrobe")),
				tostring(d:GetAttribute("BSLoan"))))
		elseif d:IsA("Shirt") then
			table.insert(parts, "shirt:" .. d.ShirtTemplate)
		elseif d:IsA("Pants") then
			table.insert(parts, "pants:" .. d.PantsTemplate)
		elseif d:IsA("BodyColors") then
			table.insert(parts, ("body:%s/%s/%s/%s/%s"):format(tostring(d.TorsoColor3), tostring(d.LeftArmColor3),
				tostring(d.RightArmColor3), tostring(d.LeftLegColor3), tostring(d.RightLegColor3)))
		end
	end
	local f = Workspace:FindFirstChild("BS_DeskProps")
	if f then
		for _, d in ipairs(f:GetChildren()) do
			if d:GetAttribute("BSOwner") == plr.UserId then
				table.insert(parts, ("prop:%s@%s"):format(tostring(d:GetAttribute("BSWardrobe")), tostring(d:GetAttribute("BSStation"))))
			end
		end
	end
	table.sort(parts)
	return table.concat(parts, "\n")
end

-- the first cosmetic of a kind the Wardrobe has a template for
local function firstOfKind(C, wardrobe, kind: string): string?
	for _, list in ipairs({ C.COSMETICS or {}, C.PASS_COSMETICS or {} }) do
		for _, it in ipairs(list) do
			if it.kind == kind and (wardrobe.worn[it.id] or wardrobe.props[it.id]) then return it.id end
		end
	end
	return nil
end

return {
	suite = "Tester",
	order = 91,
	tests = {
		{
			name = "QA (2026-10-21): the QUALITY ASSURANCE corner is Studio-only; a live server never builds it",
			run = function(t)
				local Tester = require(ServerScriptService.Server.Dev.Tester)
				t.eq(Tester.qaAllowed(false), false, "a live server")
				t.eq(Tester.qaAllowed(true), true, "Studio")
				local tester = testerOf(t)
				-- the panel row stays (it refuses in live), the TRY ON / GREEN rows too
				t.assert(typeof(tester.toQA) == "function" and typeof(tester.lend) == "function", "tester API")
			end,
		},
		{
			name = "PUTT SEAT GUARD (2026-10-21): an empty seat by a putting player is disabled, and given back",
			run = function(t)
				local Putt = require(ServerScriptService.Server.Services.Putt)
				t.eq(Putt.guards({ addressed = true }), true, "over a ball")
				t.eq(Putt.guards({ holdingPutter = true }), true, "holding a putter")
				t.eq(Putt.guards({ onGreen = true }), true, "on a green")
				t.eq(Putt.guards({ onGreen = true, seated = true }), false, "already seated")
				t.eq(Putt.guards({}), false, "just walking by")
				local it = t.needService("interact")
				local putt = it.putt
				if not putt or not putt._guardTick then t.skip("Putt is not loaded") end
				local plr, _char, root = t.needCharacter()
				local folder = Instance.new("Folder")
				folder.Name = "BS_TEST_SeatGuard"
				folder.Parent = Workspace
				t.cleanup(function()
					folder:Destroy()
					putt.addr[plr.Name] = nil
				end)
				local seat = Instance.new("Seat")
				seat.Name = "BS_TEST_Seat"
				seat.Anchored = true
				seat.CanCollide = false
				seat.CanTouch = false -- never actually seats her
				seat.Transparency = 1
				seat.Position = root.Position + Vector3.new(0, -2, 3)
				seat.Parent = folder
				local far = seat:Clone()
				far.Position = root.Position + Vector3.new(0, -2, 40)
				far.Parent = folder
				-- (2026-10-22): a desk chair's sunk seat, 4.5 across and 4 down (6.0 in 3D)
				local sunk = seat:Clone()
				sunk.Position = root.Position + Vector3.new(4.5, -4, 0)
				sunk.Parent = folder
				-- a fake green record she is "over"
				local gm = Instance.new("Model")
				local ball = Instance.new("Part")
				ball.Anchored = true
				ball.CanCollide = false
				ball.Position = root.Position + Vector3.new(0, -100, 0)
				ball.Parent = gm
				gm.Parent = folder
				putt.addr[plr.Name] = { model = gm, ball = ball, addr = { who = plr.Name, at = os.clock() } }
				task.wait() -- DescendantAdded reaches the seat list
				putt:_guardTick()
				t.eq(seat.Disabled, true, "the seat beside a putting player is disabled")
				t.eq(seat:GetAttribute("BSPuttGuard"), true, "marked as the guard's")
				t.eq(far.Disabled, false, "a seat 40 studs away is left alone")
				t.eq(sunk.Disabled, true, "a sunk desk-chair seat 4.5 studs across is disabled (flat distance)")
				putt.addr[plr.Name] = nil
				putt:_guardTick()
				t.eq(seat.Disabled, false, "given back when she stops putting")
				t.eq(seat:GetAttribute("BSPuttGuard"), nil, "the mark is cleared")
				-- a seat something else disabled is never re-enabled by the guard
				seat.Disabled = true
				putt:_guardTick()
				t.eq(seat.Disabled, true, "someone else's Disabled is kept")
				-- PRELIVE (2026-10-22): nobody putting and none of ours disabled:
				-- the tick returns before it walks the seats
				t.eq(next(putt.guarded or {}), nil, "the guard still tracks a seat it gave back")
				local walked = 0
				local origList = putt._seatList
				putt._seatList = function(self2)
					walked += 1
					return origList(self2)
				end
				local okT, errT = pcall(putt._guardTick, putt)
				putt._seatList = nil
				t.assert(okT, tostring(errT))
				t.eq(walked, 0, "the seat list was walked with nobody putting")
			end,
		},
		{
			name = "TESTER: every Config cosmetic has a TRY ON and a TAKE OFF row; every PLAYTEST 12 row resolves",
			run = function(t)
				local tester, dp = testerOf(t)
				local ids = allIds(t.Config)
				t.assert(#ids > 0, "no cosmetics in Config")
				local res = dp:_list()
				local listed = {}
				for _, a in ipairs(res.actions) do listed[a.id] = a end
				local missing = {}
				for _, id in ipairs(ids) do
					local try, off = listed["tester.try." .. id], listed["tester.off." .. id]
					if not (try and off) then
						table.insert(missing, id)
					else
						t.eq(try.group, "TESTER", id .. ": TRY ON is not in the TESTER tab")
						t.assert(not try.hidden, id .. ": the TRY ON row is hidden")
						t.assert(off.hidden == true, id .. ": the TAKE OFF row is drawn on its own")
						t.assert(try.mutates == false, id .. ": a try-on is marked mutating")
					end
				end
				t.assert(#missing == 0, "no row for: " .. table.concat(missing, ", "))
				t.eq(#tester.items(), #ids, "Tester.items() and Config disagree")
				-- the panel's PLAYTEST section 12
				local n12 = 0
				for i, row in ipairs(dp.PLAYTEST_LIST) do
					if typeof(row) == "table" and row[1] == "12 · GOLF & TOYS" then
						n12 += 1
						t.assert(dp:_newTarget(i) ~= nil, row[2] .. ": does not resolve")
					end
				end
				t.assert(n12 >= 13, ("only %d rows in 12 · GOLF & TOYS"):format(n12))
				t.assert(table.find(res.groups, "TESTER") ~= nil, "no TESTER tab")
				-- the worn and desk kinds have something to wear (a Marketplace one fetches later)
				local noTemplate = {}
				local w = t.svc.wardrobe
				if w then
					for _, it in ipairs(tester.items()) do
						local k = it.kind
						if k ~= "tool" and k ~= "stunt" and not (w.worn[it.id] or w.props[it.id]) then
							table.insert(noTemplate, it.id)
						end
					end
				end
				t.log(("%d cosmetics listed; no wardrobe template (yet): %s"):format(#ids,
					if #noTemplate > 0 then table.concat(noTemplate, ", ") else "none"))
			end,
		},
		{
			name = "TESTER: a non-developer's request is refused, by the panel and by every tester action",
			timeout = 30,
			run = function(t)
				local tester, dp = testerOf(t)
				-- 1. the panel's own door: a caller that is not a player in this server
				local fake = { Name = "NotADev", UserId = -77, DisplayName = "NotADev" }
				for _, id in ipairs({ "tester.lendGreen", "tester.toCourse", "tester.startHole", "tester.endLoan" }) do
					local r = dp:_handle(fake, { op = "run", id = id })
					t.assert(typeof(r) == "table" and r.ok == false, id .. ": not refused")
					t.eq(r.message, "Not authorised.", id .. ": the refusal")
				end
				t.eq(dp:_handle(fake, { op = "hello" }), nil, "hello answered a non-developer")
				-- 2. the second check: DevPanel says no, every action refuses on its own
				local plr, _char, root, _hum = t.needCharacter()
				local w = t.needService("wardrobe")
				local before = w:loansOf(plr)
				local at = root.CFrame
				local golf = t.svc.interact and t.svc.interact.golf
				local hadRound = golf and golf:_rec(plr.Name) ~= nil
				dp._authorised = function() return false, "test: not on the allow-list" end
				t.cleanup(function()
					dp._authorised = nil
					dp.refusedLogged[plr.UserId] = nil -- (the panel logs a refusal once per player)
					dp.refusedLogged[fake.UserId] = nil
				end)
				local ids = { "tester.greenNow", "tester.lendGreen", "tester.endLoan", "tester.sitDesk", "tester.toCourse",
					"tester.putter", "tester.startHole", "tester.skipHole", "tester.resetBall", "tester.ballCam",
					"tester.overlay", "tester.toHoop", "tester.ball", "tester.toQA", "tester.state", "tester.offAll" }
				local items = tester.items()
				for _, it in ipairs(items) do
					if it.kind ~= "stunt" then
						table.insert(ids, "tester.try." .. it.id)
						table.insert(ids, "tester.off." .. it.id)
					end
				end
				for _, id in ipairs(ids) do
					local def = dp.byId[id]
					t.assert(def, id .. " is not registered")
					local okCall, ok, msg = pcall(def.run, dp, plr, { hole = 1 })
					t.assert(okCall, id .. " errored: " .. tostring(ok))
					t.assert(ok == false, id .. " ran for a non-developer")
					t.eq(msg, "Not authorised.", id .. ": the refusal")
				end
				-- and through the panel's door, as the remote would
				local r = dp:_handle(plr, { op = "run", id = "tester.lendGreen" })
				t.eq(r and r.message, "Not authorised.", "the panel let a refused player through")
				dp._authorised = nil
				t.assert(sameTable(w:loansOf(plr), before), "something was lent")
				t.assert((root.Position - at.Position).Magnitude < 0.5, "the refused player was moved")
				if golf then
					t.eq(golf:_rec(plr.Name) ~= nil, hadRound, "a refused START A ROUND changed the course")
				end
			end,
		},
		{
			name = "TESTER: a loan writes nothing (no Save write, profile unchanged, never owned, gone on leave)",
			timeout = 30,
			run = function(t)
				local tester, _dp = testerOf(t)
				local save = t.needService("save")
				local w = t.needService("wardrobe")
				local plr = t.needCharacter()
				local p = save.profiles and save.profiles[plr.UserId]
				if not p then t.skip("the profile has not loaded") end
				local snap = { equipped = deepCopy(p.equipped), cosmetics = deepCopy(p.cosmetics), loadouts = deepCopy(p.loadouts) }
				local writes = {}
				local real = {}
				for _, m in ipairs({ "_dirty", "_saveSoon", "_write", "_writeBackup" }) do
					if typeof(save[m]) == "function" then
						real[m] = save[m]
						save[m] = function(self, ...)
							table.insert(writes, m)
							return real[m](self, ...)
						end
					end
				end
				t.cleanup(function()
					for m in pairs(real) do save[m] = nil end
					tester:unlend(plr, nil)
				end)
				local C = t.Config
				local lendIds = { "PUTTING_GREEN" }
				for _, k in ipairs({ "outfit", "accessory", "neck", "desk" }) do
					local id = firstOfKind(C, w, k)
					if id then table.insert(lendIds, id) end
				end
				for _, id in ipairs(lendIds) do
					local ok, msg = tester:lend(plr, id)
					t.assert(ok, id .. ": " .. tostring(msg))
				end
				local eq = save:equippedOf(plr)
				for _, id in ipairs(lendIds) do
					if snap.cosmetics[id] ~= true then
						t.assert(save:ownsCosmetic(plr, id) == false, id .. ": a loan counts as owned")
						for kind, worn in pairs(eq) do
							t.assert(worn ~= id, ("%s: equippedOf names the loan (%s)"):format(id, kind))
						end
					end
				end
				t.assert(typeof(plr:GetAttribute("BSLoans")) == "string", "no LOAN chip attribute while lent")
				tester:unlend(plr, nil)
				t.eq(plr:GetAttribute("BSLoans"), nil, "the LOAN chip attribute outlived END LOAN")
				t.eq(#writes, 0, "Save was asked to write: " .. table.concat(writes, ", "))
				t.assert(sameTable(p.equipped, snap.equipped), "profile.equipped changed")
				t.assert(sameTable(p.cosmetics, snap.cosmetics), "profile.cosmetics changed")
				t.assert(sameTable(p.loadouts, snap.loadouts), "profile.loadouts changed")
				-- a leave clears the loan (a stand-in player: the real one stays)
				local ghost = { UserId = -1918 }
				w.devLent[ghost.UserId] = { floor = "PUTTING_GREEN" }
				w:_onPlayerRemoving(ghost)
				t.eq(w.devLent[ghost.UserId], nil, "a loan outlived its player")
			end,
		},
		{
			-- PRELIVE (2026-10-22): a loan that overflowed into the BAG survived
			-- END LOAN and a respawn (the bag is kept across a respawn)
			name = "PRELIVE 7. a loaned tool in the BAG goes on END LOAN (an owned copy is never touched)",
			run = function(t)
				local tester = testerOf(t)
				local it = t.needService("interact")
				local inv = it.inventory
				if not (inv and inv.giveToBag and inv.has and it.toolTemplates) then t.skip("no Inventory bag here") end
				local plr = t.needCharacter()
				local id, template
				for tid, tpl in pairs(it.toolTemplates) do
					if not inv.has(plr, inv.keyOf(tpl)) then id, template = tid, tpl break end
				end
				if not id then t.skip("she already carries every tool") end
				local key = inv.keyOf(template)
				t.cleanup(function()
					local where, tool = inv.has(plr, key)
					if where and tool and tool:GetAttribute("BSLoan") == true then pcall(inv.remove, plr, key) end
					if tester.toolLoans[plr.UserId] then tester.toolLoans[plr.UserId][id] = nil end
				end)
				local clone = template:Clone()
				clone:SetAttribute("BSLoan", true)
				t.assert(inv.giveToBag(plr, clone), "giveToBag refused")
				t.eq((inv.has(plr, key)), "bag", "the loan is in the bag")
				tester.toolLoans[plr.UserId] = tester.toolLoans[plr.UserId] or {}
				tester.toolLoans[plr.UserId][id] = true
				tester:_returnTool(plr, id)
				t.eq((inv.has(plr, key)), nil, "the bagged loan outlived END LOAN")
				t.eq((tester.toolLoans[plr.UserId] or {})[id], nil, "the loan is still listed")
				-- an OWNED copy in the bag (no BSLoan) is left alone
				local owned = template:Clone()
				t.assert(inv.giveToBag(plr, owned), "giveToBag refused (owned)")
				tester:_returnTool(plr, id)
				t.eq((inv.has(plr, key)), "bag", "END LOAN took an owned copy out of the bag")
				pcall(inv.remove, plr, key)
			end,
		},
		{
			name = "TESTER: END LOAN restores the exact previous look",
			timeout = 30,
			run = function(t)
				local tester, _dp = testerOf(t)
				local w = t.needService("wardrobe")
				local plr, char = t.needCharacter()
				t.cleanup(function() tester:unlend(plr, nil) end)
				tester:unlend(plr, nil)
				task.wait(0.5)
				local before = lookOf(plr, char)
				local C = t.Config
				local lent = {}
				for _, k in ipairs({ "outfit", "accessory", "neck", "flair", "floor" }) do
					local id = if k == "floor" then "PUTTING_GREEN" else firstOfKind(C, w, k)
					if id then
						local ok, msg = tester:lend(plr, id)
						t.assert(ok, id .. ": " .. tostring(msg))
						table.insert(lent, id)
					end
				end
				task.wait(0.5)
				-- the worn loans carry BSLoan
				local tagged = 0
				for _, d in ipairs(char:GetChildren()) do
					if d:IsA("Accessory") and d:GetAttribute("BSLoan") == true then tagged += 1 end
				end
				t.assert(tagged > 0, "no worn loan carries BSLoan")
				t.log(("lent %s; %d accessory(ies) tagged BSLoan"):format(table.concat(lent, ", "), tagged))
				local ok = tester:unlend(plr, nil)
				t.assert(ok, "END LOAN refused")
				task.wait(0.5)
				local after = lookOf(plr, char)
				if after ~= before then
					t.fail("the look did not come back.\nBEFORE:\n" .. before .. "\nAFTER:\n" .. after)
				end
			end,
		},
		{
			name = "TESTER: a loaned green after SIT/STAND takes a putt (once), and pays no luck",
			timeout = 60,
			run = function(t)
				t.needStudio("sits the tester at a desk and putts")
				local Defs = shared("InteractDefs")
				local P = t.Config.INTERACT.PUTT
				if not P or P.ENABLED == false then t.skip("PUTT is off") end
				local tester, _dp = testerOf(t)
				local it = t.needService("interact")
				local putt = it.putt
				if not putt then t.skip("Interactables has no putt") end
				local plr, _char, root, hum = t.needCharacter()
				local home = root.CFrame
				local SeatSafe = require(ServerScriptService.Server.Services.SeatSafe)
				t.cleanup(function()
					pcall(function() SeatSafe.standUp(hum) end)
					tester:unlend(plr, nil)
					if root.Parent then root.CFrame = home end
				end)
				local okL, msgL = tester:lend(plr, "PUTTING_GREEN")
				t.assert(okL, tostring(msgL))
				local ok, msg, rec = tester:sitAndStand(plr)
				t.assert(ok and rec, "SIT/STAND: " .. tostring(msg))
				t.eq(hum.SeatPart, nil, "still seated")
				t.assert(rec.model.Parent ~= nil and not rec.dead, "the green went when she stood")
				t.eq(rec.model:GetAttribute("BSLoan"), true, "the loaned green is not marked BSLoan")
				local scores, luckWhy = 0, {}
				local realScore, realLuck = putt._score, putt._luck
				putt._score = function(self, ...)
					scores += 1
					return realScore(self, ...)
				end
				putt._luck = function(self, ...)
					local a, b, c = realLuck(self, ...)
					table.insert(luckWhy, tostring(b))
					return a, b, c
				end
				t.cleanup(function() putt._score, putt._luck = nil, nil end)
				putt:_toTee(rec)
				it.cooldowns[tostring(plr.UserId) .. ":" .. Defs.ID.PUTT] = nil
				putt.lastPutt[plr.Name] = nil
				putt:request(plr, rec.slot, "use", nil)
				t.eq(putt.addr[plr.Name], rec, "PUTT did not put her over the ball (stood too far?)")
				local held = Defs.puttGreenAt()
				putt:request(plr, rec.slot, "charge", nil)
				putt.chargeAt[plr.Name] = os.clock() - held
				putt:request(plr, rec.slot, "putt", held)
				t.assert(rec.rolling ~= nil, "a held PERFECT did not roll")
				t.waitFor(function() return scores > 0 end, 4, "the PERFECT never scored")
				t.waitFor(function() return rec.rolling == nil end, 5, "the ball never came back")
				t.eq(scores, 1, "one putt scored more than once")
				if P.LUCK and P.LUCK.ENABLED == true then
					t.eq(luckWhy[1], "loan", "a loaned green paid luck")
				end
			end,
		},
		{
			name = "TESTER: TELEPORT TO THE BACK NINE lands on the floor, off the felt, by the rack",
			timeout = 20,
			run = function(t)
				local GolfCourse = shared("GolfCourse")
				local Defs = shared("InteractDefs")
				local tester, _dp = testerOf(t)
				local Tester = getmetatable(tester).__index
				-- the configured spots, pure
				local reach = (Defs.PROMPTS[Defs.ID.GOLF] and Defs.PROMPTS[Defs.ID.GOLF].dist) or 6
				for _, s in ipairs(t.Config.TESTER.COURSE_SPOTS) do
					t.assert(not Tester.onFelt(s[1], s[2]), ("spot (%.1f, %.1f) is on the felt"):format(s[1], s[2]))
					t.assert(not Tester.inFootprint(s[1], s[2]), ("spot (%.1f, %.1f) is inside the course box"):format(s[1], s[2]))
					local d = math.sqrt((s[1] - GolfCourse.RACK[1]) ^ 2 + (s[2] - GolfCourse.RACK[2]) ^ 2)
					t.assert(d <= reach, ("spot (%.1f, %.1f) is %.1f from the rack (prompt %.1f)"):format(s[1], s[2], d, reach))
				end
				-- the check itself knows the felt
				-- GOLF v2 (2026-10-21): each tee in its own hole's frame, read back in the old one
				for _, h in ipairs(GolfCourse.HOLES) do
					local lu, lv = GolfCourse.legacyLocal(GolfCourse.at(h.id, h.tee[1], h.tee[2], nil, 0))
					t.assert(Tester.onFelt(lu, lv), "onFelt misses tee " .. h.id)
				end
				-- the real thing
				local golf = t.svc.interact and t.svc.interact.golf
				if not (golf and golf.course) then t.skip("the course is not built") end
				local plr, char, root = t.needCharacter()
				local home = root.CFrame
				t.cleanup(function() if root.Parent then root.CFrame = home end end)
				local ok, msg = tester:toCourse(plr)
				t.assert(ok, "TELEPORT: " .. tostring(msg))
				task.wait(0.3)
				local u, v = GolfCourse.legacyLocal(root.Position)
				t.assert(not Tester.onFelt(u, v), ("landed on the felt at (%.2f, %.2f)"):format(u, v))
				t.assert(not Tester.inFootprint(u, v), ("landed inside the course box at (%.2f, %.2f)"):format(u, v))
				local params = RaycastParams.new()
				params.FilterType = Enum.RaycastFilterType.Exclude
				params.FilterDescendantsInstances = { char }
				params.RespectCanCollide = true
				local hit = Workspace:Raycast(root.Position, Vector3.new(0, -10, 0), params)
				t.assert(hit ~= nil, "nothing under her feet")
				t.assert(not hit.Instance:IsDescendantOf(golf.course), "standing on the course: " .. hit.Instance:GetFullName())
				t.near(hit.Position.Y, 0, 0.3, "not on the office floor")
				if golf.rack then
					local d = (golf.rack:GetPivot().Position - root.Position) * Vector3.new(1, 0, 1)
					t.assert(d.Magnitude <= reach + Defs.REACH_SLACK, ("%.1f from the rack"):format(d.Magnitude))
				end
				t.log(msg)
			end,
		},
		{
			name = "TESTER: a DEV round (START AT HOLE 5, SKIP) never reaches the board",
			timeout = 20,
			run = function(t)
				local _tester, _dp = testerOf(t)
				local golf = t.svc.interact and t.svc.interact.golf
				if not (golf and golf.course) then t.skip("the course is not built") end
				local plr = t.needCharacter()
				if golf:_rec(plr.Name) then t.skip("the tester is on the course; finish or quit first") end
				local today = deepCopy(golf.today)
				t.cleanup(function()
					local rec = golf:_rec(plr.Name)
					if rec then golf:_abandon(rec, "closed") end
					golf:_takePutterBack(plr)
				end)
				local ok, msg = golf:devStart(plr, 5)
				t.assert(ok, "devStart: " .. tostring(msg))
				local rec = golf:_rec(plr.Name)
				t.assert(rec and rec.dev == true and rec.hole == 5, "not a DEV round on hole 5")
				local ok2 = golf:devSkip(plr)
				t.assert(ok2, "devSkip refused")
				t.eq(golf:_rec(plr.Name), nil, "SKIP on the last hole did not end the round")
				t.assert(sameTable(golf.today, today), "the board changed for a DEV round")
			end,
		},
	},
}
