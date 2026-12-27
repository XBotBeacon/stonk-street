--!nonstrict
--[[
	Outfits — OCT6 F6: the owner's catalog outfits (Config.OUTFITS,
	docs/OUTFITS.md). Written while Studio was the owner's: NOT RUN YET.

	  config      every id a positive integer; no HELD id wired anywhere in
	              NPC_LOOK; CASUAL_KINDS all real kinds; THE PYJAMAS row is
	              cosmetic, quiet, tier 0; AMBIENT_INTERN is SOFT
	  rigs        SET_Officer wears the hat + vest + classic shirt/trousers,
	              no Parts cap/badge; FIR_Firefighter carries the suit and,
	              spawned, keeps the HeadFit helmet and drops the Parts bands;
	              NPC_TeddyBear is the bundle (applied Torso/Head ids), 3.2
	              +-0.25 studs; the hazmat pair wear their suits with a
	              dynamic head; the pack interns resolved a WalkAnim and the
	              track LOADS (Length > 0: the permission check)
	  costumes    every F6 kind goes on the test player and the restore puts
	              back the EXACT applied description (head, limbs, classic
	              clothes, accessory id list) and the accessory count
	  capes       THE GLOW UP: the gold cape on, off with the glow
	  hazmat      two crew out of the lift, at the printer, mop + meter, back
	              down, nothing left; the bell mid-beat clears them in 3 s
	  ambient     each resolved pack: out, across (> 8 studs), the pack's
	              walk is the playing track, back down, gone; under the test
	              runner's quiet the day's roll never fires
	  OCT6 OWNER (NOT RUN YET):
	  owner ids   the Caesars box still HELD, wired nowhere
	  BLENDER 17 (2026-10-16):
	  chest fit   the suit fronts, braces, lanyard and THE ICE, fitted by
	              Wardrobe fitChest on the test player and a default R15:
	              never inside the chest or shoulders (rays)
]]

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

local function sp(t) return t.needService("setPieces") end

local function factory()
	return require(game:GetService("ServerScriptService").Server.Services.NpcFactory)
end

local function folder(t)
	local F = factory()
	F.install()
	t.waitFor(function()
		local f = ServerStorage:FindFirstChild("SetPieces")
		return f and f:GetAttribute("NpcFactoryDone") == true
	end, 30, "NpcFactory never finished")
	return ServerStorage:FindFirstChild("SetPieces")
end

local function accessories(m: Instance): number
	local n = 0
	for _, c in ipairs(m:GetChildren()) do
		if c:IsA("Accessory") then n += 1 end
	end
	return n
end

local function dynamicHead(m: Model): boolean
	local h = m:FindFirstChild("Head")
	return h ~= nil and h:IsA("MeshPart") and h:FindFirstChildOfClass("FaceControls") ~= nil
end

local function snapshot(hum: Humanoid): any
	local d = hum:GetAppliedDescription()
	local ids = {}
	for _, e in ipairs(d:GetAccessories(true)) do table.insert(ids, tostring(e.AssetId)) end
	table.sort(ids)
	return {
		Head = d.Head, Torso = d.Torso, LeftArm = d.LeftArm, RightArm = d.RightArm,
		LeftLeg = d.LeftLeg, RightLeg = d.RightLeg, Shirt = d.Shirt, Pants = d.Pants,
		acc = table.concat(ids, ","), count = accessories(hum.Parent),
	}
end

local function hasAsset(hum: Humanoid, id: number): boolean
	for _, e in ipairs(hum:GetAppliedDescription():GetAccessories(true)) do
		if e.AssetId == id then return true end
	end
	return false
end

return {
	suite = "Outfits",
	order = 75,
	tests = {
		{
			name = "config: ids, the held list, the pool, the pyjamas row",
			run = function(t)
				local C = t.Config
				local O = C.OUTFITS
				t.assert(type(O) == "table", "no Config.OUTFITS")
				local bad = {}
				local function id(path: string, v: any)
					if type(v) ~= "number" or v <= 0 or v ~= math.floor(v) then table.insert(bad, path .. "=" .. tostring(v)) end
				end
				for k, v in pairs(O.POLICE) do id("POLICE." .. k, v) end
				id("FIRE_SUIT", O.FIRE_SUIT)
				for _, k in ipairs({ "BUNDLE", "Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }) do
					id("TEDDY." .. k, O.TEDDY[k])
				end
				for k, v in pairs(O.HAZMAT) do id("HAZMAT." .. k, v) end
				for k, v in pairs(O.COSTUME) do
					if type(v) == "table" then
						for kk, vv in pairs(v) do id("COSTUME." .. k .. "." .. kk, vv) end
					else
						id("COSTUME." .. k, v)
					end
				end
				for k, v in pairs(O.CAPES) do id("CAPES." .. k, v) end
				for k, v in pairs(O.ANIM_PACKS) do
					for kk, vv in pairs(v) do id("ANIM_PACKS." .. k .. "." .. kk, vv) end
				end
				t.assert(#bad == 0, "not an asset id: " .. table.concat(bad, ", "))
				-- nothing held is wired
				local held = {}
				for _, id in pairs(O.HELD) do held[id] = true end
				for k, it in pairs(C.NPC_LOOK.ITEMS) do
					t.assert(not held[it.id], "HELD id wired as NPC_LOOK.ITEMS." .. k)
				end
				for k, id in pairs(C.NPC_LOOK.CLASSIC) do t.assert(not held[id], "HELD id in CLASSIC." .. k) end
				for k, id in pairs(C.NPC_LOOK.HEADS) do t.assert(not held[id], "HELD id in HEADS." .. k) end
				-- the pool is real
				local F = factory()
				for _, kind in ipairs(C.PRANKS.CASUAL_KINDS) do
					t.assert(F.costume(kind) ~= nil, "CASUAL_KINDS has " .. kind .. ", which is not a costume")
				end
				for _, kind in ipairs(F.F6_COSTUMES) do
					local c = F.costume(kind)
					t.assert(c and (#c.accessories > 0 or next(c.bodyParts) ~= nil or c.shirt or c.pants),
						kind .. " describes nothing (an id missing from NPC_LOOK?)")
				end
				local row = nil
				for _, e in ipairs(C.COLOUR_EVENTS) do if e.id == "PRANK_PYJAMAS" then row = e end end
				t.assert(row and row.kind == "cosmetic" and row.quiet == true, "no quiet cosmetic PRANK_PYJAMAS row")
				t.eq(C.eventTierOf("PRANK_PYJAMAS"), 0, "PRANK_PYJAMAS tier")
				t.assert(C.EVENT_DIRECTOR.SOFT.AMBIENT_INTERN == true, "the ambient intern is not SOFT")
			end,
		},
		{
			name = "rigs: the officer, the teddy, the hazmat pair, the pack interns",
			timeout = 60,
			run = function(t)
				local f = folder(t)
				local O = t.Config.OUTFITS
				-- the officer
				local cop = f:FindFirstChild("SET_Officer")
				t.assert(cop and cop:GetAttribute("NpcFactory"), "SET_Officer is not NpcFactory's")
				t.eq(accessories(cop), 2, "SET_Officer accessories (hat + vest)")
				t.assert(cop:GetAttribute("CopHat") == true and cop:GetAttribute("CopVest") == true, "hat/vest not seen by copKit")
				t.assert(cop:FindFirstChildOfClass("Shirt") and cop:FindFirstChildOfClass("Pants"), "no police shirt / trousers")
				t.eq(cop:FindFirstChild("COP_Cap"), nil, "the Parts cap is still on under the hat")
				t.eq(cop:FindFirstChild("COP_Badge"), nil, "the Parts badge is on the vest")
				t.assert(cop:FindFirstChild("COP_Cuffs"), "the cuffs went")
				t.assert(ServerStorage:FindFirstChild("COP_Officer"), "COP_Officer (R6, untouched) is missing")
				-- the teddy
				local ted = f:FindFirstChild("NPC_TeddyBear")
				t.assert(ted, "NPC_TeddyBear not built")
				local hum = ted:FindFirstChildOfClass("Humanoid")
				local d = hum and hum:GetAppliedDescription()
				t.assert(d and d.Torso == O.TEDDY.Torso and d.Head == O.TEDDY.Head, "the teddy is not the bundle")
				local h = factory().bodyHeight(ted)
				t.log(("teddy %.2f studs"):format(h))
				t.near(h, O.TEDDY.HEIGHT, 0.25, "the teddy's height")
				-- the hazmat pair
				for name, suit in pairs({ NPC_Hazmat = O.HAZMAT.YELLOW, NPC_Hazmat_2 = O.HAZMAT.RED }) do
					local m = f:FindFirstChild(name)
					t.assert(m, name .. " not built")
					local hd = m:FindFirstChildOfClass("Humanoid"):GetAppliedDescription()
					local found = false
					for _, e in ipairs(hd:GetAccessories(true)) do if e.AssetId == suit then found = true end end
					t.assert(found, name .. " is not in its suit")
					t.eq(accessories(m), 1, name .. " accessories")
					t.assert(dynamicHead(m), name .. " has no face")
				end
				-- the pack interns: resolved, and the walk LOADS here
				for _, pack in ipairs(O.AMBIENT.PACKS) do
					local m = f:FindFirstChild(O.AMBIENT.RIGS[pack])
					t.assert(m, O.AMBIENT.RIGS[pack] .. " not built")
					local walk = m:GetAttribute("WalkAnim")
					t.log(("%s: resolved via %s, walk %s idle %s"):format(pack, tostring(m:GetAttribute("AnimResolved")),
						tostring(walk), tostring(m:GetAttribute("IdleAnim"))))
					t.assert(walk, pack .. ": the walk did not resolve")
					local clone = m:Clone()
					clone.Parent = workspace
					t.cleanup(function() clone:Destroy() end)
					local animator = clone:FindFirstChildOfClass("Humanoid"):FindFirstChildOfClass("Animator")
						or Instance.new("Animator", clone:FindFirstChildOfClass("Humanoid"))
					local a = Instance.new("Animation")
					a.AnimationId = walk
					local track = animator:LoadAnimation(a)
					track:Play()
					t.waitFor(function() return track.Length > 0 end, 6,
						pack .. ": the walk never loaded (another creator's animation blocked here? set OUTFITS.AMBIENT.ENABLED = false)")
					track:Stop()
					clone:Destroy()
				end
			end,
		},
		{
			name = "the firefighter: the suit on, the helmet on, no Parts bands",
			timeout = 60,
			run = function(t)
				local s = sp(t)
				folder(t)
				local f = ServerStorage:FindFirstChild("SetPieces")
				local tpl = f and f:FindFirstChild("FIR_Firefighter")
				t.assert(tpl, "FIR_Firefighter not built")
				local suit = t.Config.OUTFITS.FIRE_SUIT
				local found = false
				for _, e in ipairs(tpl:FindFirstChildOfClass("Humanoid"):GetAppliedDescription():GetAccessories(true)) do
					if e.AssetId == suit then found = true end
				end
				t.assert(found, "FIR_Firefighter is not in the turnout suit")
				local m = tpl:Clone()
				m.Parent = workspace
				t.cleanup(function() m:Destroy() end)
				s:_dressFirefighter(m)
				t.eq(m:GetAttribute("FireSuit"), true, "the suit was not seen")
				t.assert(m:FindFirstChild("FIR_Helmet", true), "no helmet")
				t.eq(m:FindFirstChild("FIR_Band"), nil, "Parts bands over the suit's own")
			end,
		},
		{
			name = "costumes: every one of hers on, and back EXACTLY",
			slow = true,
			timeout = 240,
			run = function(t)
				local pr = t.needService("pranks")
				local plr, char, _root, hum = t.needCharacter()
				t.assert(hum.RigType == Enum.HumanoidRigType.R15, "this needs an R15 test avatar")
				local F = factory()
				local before = snapshot(hum)
				t.cleanup(function() pr:clearAll() end)
				for _, kind in ipairs(F.F6_COSTUMES) do
					local c = F.costume(kind)
					t.assert(pr:wear(plr, kind, "TEST_F6"), kind .. " did not go on")
					local d = hum:GetAppliedDescription()
					for _, e in ipairs(c.accessories) do
						t.assert(hasAsset(hum, e.AssetId), kind .. ": " .. tostring(e.AssetId) .. " not on")
					end
					for p, id in pairs(c.bodyParts) do t.eq((d :: any)[p], id, kind .. " " .. p) end
					if c.shirt then t.eq(d.Shirt, c.shirt, kind .. " shirt") end
					if c.pants then t.eq(d.Pants, c.pants, kind .. " trousers") end
					t.assert(pr:take(plr.Name, "TEST_F6"), kind .. " did not come off")
					t.wait(0.3)
					local after = snapshot(hum)
					for k, v in pairs(before) do
						t.eq(after[k], v, kind .. ": " .. k .. " not restored")
					end
					t.assert(plr.Character == char, "respawned during " .. kind)
				end
			end,
		},
		{
			name = "capes: the glow up's gold cape",
			slow = true,
			timeout = 150,
			run = function(t)
				local plr, _char, _root, hum = t.needCharacter()
				local O = t.Config.OUTFITS
				-- the glow up
				local st = t.needService("stunts")
				t.startRun()
				t.assert(st:_glowUp(plr), "the glow up refused")
				local g = st.glows[plr.Name]
				t.waitFor(function() return g.cape == true end, 8, "no gold cape")
				t.assert(hasAsset(hum, O.CAPES.GOLD), "the gold cape is not on")
				st:_endGlow(plr.Name)
				t.waitFor(function() return not hasAsset(hum, O.CAPES.GOLD) end, 6, "the gold cape outlived the glow")
				t.bell()
			end,
		},
		{
			name = "hazmat: up the lift, mop + meter at the printer, back down, nothing left",
			slow = true,
			timeout = 120,
			run = function(t)
				local s = sp(t)
				folder(t)
				t.startRun()
				t.assert(s:hazmatCrew("test"), "refused")
				local rec = s.hazmatRec
				t.waitFor(function() return rec.arrived >= 2 end, 30, "the crew never reached the printer")
				t.waitFor(function() return rec.mopped and rec.metered end, 5, "no mop / no meter")
				for _, m in ipairs(rec.models) do
					t.assert(m:FindFirstChild("HAZ_MopHead") or m:FindFirstChild("HAZ_Meter"), m.Name .. " holds nothing")
					local d = (m:GetPivot().Position - rec.at)
					t.log(("%s %.1f studs from the target"):format(m:GetAttribute("HazmatJob"), Vector3.new(d.X, 0, d.Z).Magnitude))
				end
				t.waitFor(function() return rec.done end, 60, "the crew never finished")
				t.eq(rec.left, 2, "not both went back down")
				for _, m in ipairs(rec.models) do t.eq(m.Parent, nil, m.Name .. " is still here") end
				for _, d in ipairs(workspace:GetDescendants()) do
					t.assert(not string.find(d.Name, "^HAZ_"), d:GetFullName() .. " left behind")
				end
				-- the bell mid-beat
				t.assert(s:hazmatCrew("test"), "refused the second time")
				local rec2 = s.hazmatRec
				t.waitFor(function() return #rec2.models >= 1 end, 10, "nobody came the second time")
				t.bell()
				t.waitFor(function()
					for _, m in ipairs(rec2.models) do if m.Parent then return false end end
					return true
				end, 3, "the crew outlived the bell")
			end,
		},
		{
			name = "grr mondays brings the hazmat crew after the bear",
			slow = true,
			timeout = 180,
			run = function(t)
				local s = sp(t)
				local plr = t.needCharacter()
				folder(t)
				t.startRun()
				t.assert(s:grrMondays(plr), "GRR MONDAYS refused")
				local rec = s.grrRec
				t.waitFor(function() return rec.done end, 120, "GRR MONDAYS never finished")
				t.assert(rec.burst, "the printer never went off")
				t.waitFor(function() return rec.hazmat == true end, 15, "no hazmat crew after the bear")
				t.waitFor(function() return s.hazmatRec and s.hazmatRec.arrived >= 1 end, 30, "the crew never arrived")
				t.bell()
			end,
		},
		{
			name = "ambient: each pack's intern crosses the floor on the pack's walk and leaves",
			slow = true,
			timeout = 240,
			run = function(t)
				local s = sp(t)
				folder(t)
				t.startRun()
				-- under the test runner's quiet the day's roll never fires
				-- startRun enters TRADING before it goes quiet, so the day's roll
				-- may plan one; the delayed fire re-checks the quiet and stands down
				local plan = s.ambientPlan
				t.log(("the day's roll: %s"):format(if plan then (if plan.fires then ("planned at " .. tostring(plan.at)) else "none") else "no plan"))
				local packs = s:ambientPacks()
				t.log("resolved packs: " .. table.concat(packs, ", "))
				t.assert(#packs > 0, "no pack resolved: the animations are blocked or did not build (AMBIENT.ENABLED = false to park it)")
				for _, pack in ipairs(packs) do
					local ok, why = s:ambientIntern(pack)
					t.assert(ok, pack .. ": " .. tostring(why))
					local rec = s.ambientRec
					t.waitFor(function() return rec.model ~= nil end, 8, pack .. ": nobody came out")
					local m = rec.model
					local walkId = m:GetAttribute("WalkAnim")
					local playing = t.waitFor(function()
						local hum = m:FindFirstChildOfClass("Humanoid")
						local an = hum and hum:FindFirstChildOfClass("Animator")
						for _, tr in ipairs(an and an:GetPlayingAnimationTracks() or {}) do
							if tr.Animation and tr.Animation.AnimationId == walkId then return true end
						end
						return false
					end, 8, pack .. ": the pack's walk is not what is playing")
					t.assert(playing, pack .. " walk")
					t.waitFor(function() return rec.crossed end, 30, pack .. ": never got across")
					t.log(("%s crossed %.1f studs"):format(pack, rec.distance))
					t.assert(rec.distance > 8, pack .. ": barely moved")
					t.waitFor(function() return rec.done end, 40, pack .. ": never left")
					t.assert(rec.left, pack .. ": did not go back down")
					t.eq(m.Parent, nil, pack .. ": still on the floor")
				end
				t.bell()
			end,
		},
		{
			name = "owner ids: the Caesars box still held",
			run = function(t)
				local C = t.Config
				local O = C.OUTFITS
				local L = C.NPC_LOOK
				t.eq(O.HELD.CAESARS_BOX, 114110200543520, "the Caesars box left HELD")
				for k, it in pairs(L.ITEMS) do
					t.assert(it.id ~= 114110200543520, "the Caesars box is wired as ITEMS." .. k)
				end
			end,
		},
		-- OCT6 OWNER: the five new items (arm cast, money belt look, wardrobe)
		{
			name = "five new items: ids, the arm cast costume, the belt intern in the shorts and the pile",
			timeout = 60,
			run = function(t)
				local O = t.Config.OUTFITS
				local NI = O.NEW_ITEMS
				t.assert(type(NI) == "table", "no Config.OUTFITS.NEW_ITEMS")
				for k, v in pairs(NI) do
					t.assert(type(v) == "number" and v > 0 and v == math.floor(v), "NEW_ITEMS." .. k .. " is not an asset id")
				end
				t.eq(O.INJURY.ARM_CAST, NI.ARM_CAST, "INJURY.ARM_CAST")
				local F = factory()
				local c = F.costume("ARM_CAST")
				t.assert(c and #c.accessories == 1 and c.accessories[1].AssetId == NI.ARM_CAST, "ARM_CAST describes the cast")
				t.assert(c.accessories[1].IsLayered, "the cast is layered clothing")
				-- the belt intern, built
				local f = folder(t)
				local m = f:FindFirstChild("NPC_BeltIntern")
				t.assert(m and m:GetAttribute("NpcFactory"), "NPC_BeltIntern is not NpcFactory's")
				local d = m:FindFirstChildOfClass("Humanoid"):GetAppliedDescription()
				local has = {}
				for _, e in ipairs(d:GetAccessories(true)) do has[e.AssetId] = true end
				-- the shorts never arrive through a description; NpcFactory adds
				-- them from InsertService and tags them (OCT6 LEAD, measured)
				for _, a in ipairs(m:GetChildren()) do
					local id = a:IsA("Accessory") and a:GetAttribute("BSAssetId")
					if id then has[id] = true end
				end
				t.assert(has[NI.MONEY_SHORTS], "she is not in the money shorts")
				t.assert(has[NI.MONEY_PILE], "she is not wearing the Money Stacks Pile")
				t.assert(m:FindFirstChildOfClass("Shirt"), "the tie shirt went")
				t.eq(m:GetAttribute("NpcHead"), "woman", "her head")
				local n = accessories(m)
				t.log(("NPC_BeltIntern: %d accessories, %d asked for"):format(n, tonumber(m:GetAttribute("NpcAccessories")) or -1))
				t.eq(n, m:GetAttribute("NpcAccessories"), "every accessory she asked for is on")
			end,
		},
		{
			name = "wardrobe: the Money Spread, the Black Polo and the Money Stacks are fetched and worn by their owner, and come off",
			slow = true,
			timeout = 60,
			run = function(t)
				local wr = t.needService("wardrobe")
				local plr, char, _root, hum = t.needCharacter()
				local NI = t.Config.OUTFITS.NEW_ITEMS
				local items = { MONEY_SPREAD = NI.MONEY_SPREAD, BLACK_POLO = NI.BLACK_POLO, MONEY_PILE = NI.MONEY_PILE }
				t.waitFor(function()
					for id in pairs(items) do
						local s = wr.marketState and wr.marketState[id]
						if s ~= "ok" and s ~= "failed" then return false end
					end
					return true
				end, 30, "the Marketplace templates never finished loading")
				for id, asset in pairs(items) do
					t.eq(wr.marketState[id], "ok", id .. " was not fetched")
					t.eq(wr.worn[id]:GetAttribute("BSMarketAsset"), asset, id .. " template asset")
				end
				t.cleanup(function() wr:apply(plr) end)
				local r15 = hum.RigType == Enum.HumanoidRigType.R15
				for _, outfit in ipairs({ "MONEY_SPREAD", "BLACK_POLO" }) do
					wr:_applyWorn(plr, { outfit = outfit, waist = "MONEY_PILE" })
					t.wait(0.3)
					local acc = char:FindFirstChild(outfit)
					if r15 then
						t.assert(acc and acc:IsA("Accessory") and acc:GetAttribute("BSWardrobe") == outfit, outfit .. " is not worn")
						local h = acc:FindFirstChild("Handle")
						local torso = char:FindFirstChild("UpperTorso")
						local dist = (h.Position - torso.Position).Magnitude
						t.log(("%s: handle %.2f studs from the chest"):format(outfit, dist))
						t.assert(dist < 3, outfit .. " is not on the body")
					else
						t.eq(acc, nil, outfit .. " (layered) went on an R6 body")
					end
					local pile = char:FindFirstChild("MONEY_PILE")
					t.assert(pile and pile:GetAttribute("BSWardrobe") == "MONEY_PILE", "the Money Stacks are not worn")
				end
				-- with a suit: the pile stays, the polo / jacket go
				wr:_applyWorn(plr, { outfit = "SUIT_NAVY", waist = "MONEY_PILE" })
				t.eq(char:FindFirstChild("BLACK_POLO"), nil, "the polo stayed on under the suit")
				t.eq(char:FindFirstChild("MONEY_SPREAD"), nil, "the jacket stayed on")
				t.assert(char:FindFirstChild("MONEY_PILE"), "the pile came off with a suit on")
				-- nothing equipped: all three gone
				wr:_applyWorn(plr, {})
				for id in pairs(items) do t.eq(char:FindFirstChild(id), nil, id .. " outlived the unequip") end
				-- ownership: equippedOf never names an item the player does not own
				local save = t.svc.save
				if save and save.equippedOf then
					local eq = save:equippedOf(plr)
					for kind, id in pairs(eq) do
						if items[id] then t.assert(save:ownsCosmetic(plr, id), id .. " equipped but not owned") end
					end
				end
			end,
		},
		{
			-- BLENDER 17 (2026-10-16): the chest meshes are fitted to the torso
			-- that is there (Wardrobe fitChest). Measured with rays, on the
			-- test player and on a default R15: nothing inside the chest or the
			-- shoulders, the suit's shirt on the chest (not floating off it)
			name = "BLENDER 17: the suit fronts, braces, lanyard and THE ICE sit on the body, never inside it",
			timeout = 60,
			run = function(t)
				local W = require(game:GetService("ServerScriptService").Server.Services.Wardrobe)
				local lib = ServerStorage:FindFirstChild("BS_Wardrobe")
				t.assert(lib, "no BS_Wardrobe templates")
				local ids = { "SUIT_NAVY", "SUIT_PYJAMAS", "SUSPENDERS", "GROUP_LANYARD", "THE_ICE" }
				for _, id in ipairs(ids) do
					local tpl = lib:FindFirstChild(id)
					t.assert(tpl, "no template " .. id)
					if not tpl:GetAttribute("BSMesh") then
						t.log(id .. ": no Blender mesh in this place (Parts fallback); skipped")
						return
					end
				end
				local rig = Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
				rig.Name = "_BS_ChestFitRig"
				rig.Parent = workspace
				rig:PivotTo(CFrame.new(0, 80, 260))
				rig.HumanoidRootPart.Anchored = true
				local bodies = { rig }
				local _plr, char = t.needCharacter()
				if char and char:FindFirstChild("UpperTorso") then table.insert(bodies, char) end
				local function cast(from: Vector3, dir: Vector3, inc: { Instance })
					local rp = RaycastParams.new()
					rp.FilterType = Enum.RaycastFilterType.Include
					rp.FilterDescendantsInstances = inc
					return workspace:Raycast(from, dir, rp)
				end
				local worn = {}
				local ok, err = pcall(function()
					for _, body in ipairs(bodies) do
						local ut = body:FindFirstChild("UpperTorso") :: BasePart
						for _, id in ipairs(ids) do
							local acc = lib[id]:Clone()
							acc.Name = "_BS_ChestFit_" .. id
							body:FindFirstChildOfClass("Humanoid"):AddAccessory(acc)
							table.insert(worn, acc)
							t.assert(W.fitChest(acc, body), id .. " was not fitted on " .. body.Name)
							task.wait(0.2)
							local cf = ut.CFrame
							local worstF, worstT, shirt = math.huge, math.huge, nil
							for _, p in ipairs(acc:GetChildren()) do
								if p:IsA("BasePart") and p.Name ~= "Handle" and p.Transparency < 1 then
									p.CanQuery = true
									local rel = cf:ToObjectSpace(p.CFrame)
									for i = -4, 4 do
										for j = -5, 5 do
											local x = rel.Position.X + i * 0.11
											local y = rel.Position.Y + j * 0.15
											local ht = cast(cf:PointToWorldSpace(Vector3.new(x, y, -4)), cf:VectorToWorldSpace(Vector3.new(0, 0, 8)), { ut })
											local hm = cast(cf:PointToWorldSpace(Vector3.new(x, y, 4)), cf:VectorToWorldSpace(Vector3.new(0, 0, -8)), { p })
											if ht and hm then
												local g = cf:PointToObjectSpace(ht.Position).Z - cf:PointToObjectSpace(hm.Position).Z
												if g > -0.25 then -- the chest side, not a piece over the top
													worstF = math.min(worstF, g)
													if p.Name == "SUT_Shirt" then shirt = math.min(shirt or math.huge, g) end
												end
											end
											local z = rel.Position.Z + j * 0.04
											local tt = cast(cf:PointToWorldSpace(Vector3.new(x, 4, z)), cf:VectorToWorldSpace(Vector3.new(0, -8, 0)), { ut })
											local tm = cast(cf:PointToWorldSpace(Vector3.new(x, -4, z)), cf:VectorToWorldSpace(Vector3.new(0, 8, 0)), { p })
											if tt and tm then
												local g = cf:PointToObjectSpace(tm.Position).Y - cf:PointToObjectSpace(tt.Position).Y
												if g > -0.25 then worstT = math.min(worstT, g) end
											end
										end
									end
									p.CanQuery = false
								end
							end
							t.log(("%s on %s: %s; worst chest gap %.3f, shoulder %.3f%s"):format(id, body.Name,
								tostring(acc:GetAttribute("BSChestFit")), worstF, worstT,
								if shirt then (", shirt %.3f"):format(shirt) else ""))
							t.assert(worstF >= -0.03, ("%s is %.3f inside %s's chest"):format(id, -worstF, body.Name))
							t.assert(worstT >= -0.03, ("%s is %.3f inside %s's shoulders"):format(id, -worstT, body.Name))
							if shirt then t.assert(shirt <= 0.08, ("the shirt floats %.3f off %s's chest"):format(shirt, body.Name)) end
							acc:Destroy()
						end
					end
				end)
				for _, a in ipairs(worn) do a:Destroy() end
				rig:Destroy()
				if not ok then error(err, 0) end
			end,
		},
	},
}
