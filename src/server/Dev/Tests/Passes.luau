--!nonstrict
--[[
	Passes — the four Robux passes that deliver as of 2026-10-04 (lane L3a):
	PASS_WARDROBE, PASS_GOLD_FLEX, PASS_LOADOUT, PASS_FLOOR_BOSS.

	Two kinds of test, kept apart on purpose:

	  OVER FAKES  ownership, Save's loadouts and nameplate, the save path and
	              the filter. A Purchases with a fake market and a fake
	              Studio switch; a Save built bare over a FAKE DataStore (a
	              table), never Save.new — so no profile lock is taken, no
	              real key is read or written and no fake data reaches a
	              real profile. The round trip is the real `_write` payload
	              and the real `_acquire` + sanitise, against the fake store.

	  LIVE        the things that only exist in the world: the gilded gun,
	              the suit on the body, the corner desk. They use the live
	              Purchases' Studio-only grant (in memory, nothing saved), and
	              Wardrobe:_applyWorn with an explicit map instead of equipping
	              anything into the real profile. Every grant is taken back in
	              cleanup. Every Studio run is dev-tainted anyway.
]]

local ServerScriptService = game:GetService("ServerScriptService")
local Remotes0 = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Remotes"))

local SKUS = { "PASS_WARDROBE", "PASS_GOLD_FLEX", "PASS_LOADOUT", "PASS_FLOOR_BOSS" }
local WARDROBE_ID, LOADOUT_ID = 3330001, 3330002

local function services()
	return ServerScriptService.Server.Services
end

local function fakePlayer(userId)
	return { UserId = userId, Name = "Fake" .. userId, DisplayName = "Fakey", Parent = true }
end

-- A Purchases over fakes. `studio` is a box so a test can flip it.
local function fakePurchases(t, studio)
	local Purchases = require(services().Purchases)
	local market = { calls = 0, owned = {} }
	function market:UserOwnsGamePassAsync(_u, passId)
		self.calls += 1
		return self.owned[passId] == true
	end
	local rows = {}
	for _, r in ipairs(t.Config.ROBUX) do
		local copy = table.clone(r)
		if copy.sku == "PASS_WARDROBE" then copy.id = WARDROBE_ID end
		if copy.sku == "PASS_LOADOUT" then copy.id = LOADOUT_ID end
		table.insert(rows, copy)
	end
	local now = 0
	local p = Purchases.new({
		save = { get = function() return {} end },
		market = market,
		players = { GetPlayerByUserId = function() return nil end },
		rows = rows,
		wait = function(s) now += (s or 0.03) end,
		clock = function() return now end,
		isStudio = function() return studio.on end,
	})
	return p, market
end

-- A DataStore that is a table. UpdateAsync behaves like the real one
-- (transform returns nil = abort).
local function fakeStore()
	local st = { data = {}, writes = 0 }
	function st:UpdateAsync(key, fn)
		local old = self.data[key]
		local new = fn(old and table.clone(old) or nil)
		if new == nil then return nil end
		self.data[key] = new
		self.writes += 1
		return new
	end
	return st
end

-- A Save that is the real module's methods over a fake store, built without
-- Save.new (which would connect PlayerAdded, take real locks and load the
-- real player's profile).
local function bareSave(store)
	local Save = require(services().Save)
	local synced = 0
	local s = setmetatable({
		changeListeners = {},
		profiles = {}, dirty = {}, loading = {}, nameCache = {},
		live = true, fails = 0, autosaveAccum = 0, closing = false,
		store = store,
		profileSync = { FireClient = function() synced += 1 end },
	}, Save)
	return s, Save, function() return synced end
end

return {
	suite = "Passes",
	order = 96,
	tests = {
		{
			name = "rows: the four passes deliver, say no more than is built, and the suits are Robux-only",
			run = function(t)
				local C = t.Config
				for _, sku in ipairs(SKUS) do
					local row = C.robuxBySku(sku)
					t.assert(row, sku .. " missing from Config.ROBUX")
					t.eq(C.robuxDelivers(sku), true, sku .. " DELIVERS")
					t.assert(not tostring(row.desc):find("!", 1, true), sku .. " desc has an exclamation mark")
					t.log(sku .. ": " .. row.desc)
				end
				t.eq(C.robuxBySku("PASS_LOADOUT").desc:find("at the desk", 1, true), nil,
					"PASS_LOADOUT still promises a switcher at the desk")
				t.eq(#C.PASS_COSMETICS, 4, "THE WARDROBE's suits")
				local cash = {}
				for _, c in ipairs(C.COSMETICS) do cash[c.id] = true end
				local wardrobe = t.svc.wardrobe
				for _, s in ipairs(C.PASS_COSMETICS) do
					t.eq(s.kind, "outfit", s.id .. ".kind")
					t.eq(s.pass, "PASS_WARDROBE", s.id .. ".pass")
					t.eq(cash[s.id], nil, s.id .. " is also in the Cash catalogue")
					t.eq(s.cost, nil, s.id .. " has a Cash price")
					t.assert(not tostring(s.desc):find("!", 1, true), s.id .. " desc has an exclamation mark")
					if wardrobe then
						t.assert(wardrobe.worn[s.id], s.id .. " has no Wardrobe template")
					end
				end
				t.eq(C.PASSES.LOADOUT_SLOTS, 3, "three loadouts")
			end,
		},
		{
			name = "ownership: nothing without the pass, a Studio grant counts everywhere, never on a live server",
			run = function(t)
				local studio = { on = true }
				local p, market = fakePurchases(t, studio)
				local plr = fakePlayer(9100001)
				for _, sku in ipairs(SKUS) do
					t.eq(p:ownsPassCached(plr, sku), false, sku .. " before")
				end
				t.eq(p:passOwnsCosmetic(plr, "SUIT_VELVET"), false, "a Robux suit without the pass")

				local heard = {}
				p:addPassListener(function(_who, sku) table.insert(heard, sku) end)
				t.eq((p:devGrantPass(plr, "PASS_WARDROBE")), true, "Studio grant")
				t.eq(p:ownsPassCached(plr, "PASS_WARDROBE"), true, "owns after the grant")
				t.eq(p:ownsPass(plr, "PASS_WARDROBE"), true, "ownsPass after the grant")
				t.eq(market.calls, 0, "web calls for a granted pass")
				t.eq(p:passOwnsCosmetic(plr, "SUIT_LAME"), true, "the suit follows the pass")
				t.eq(p:passOwnsCosmetic(plr, "SUIT_NAVY"), false, "a Cash suit is not the pass's")
				t.eq(table.concat(heard, ","), "PASS_WARDROBE", "listeners ran")
				t.eq(p:_state(plr).owned.PASS_WARDROBE, true, "the client's owned list")
				t.eq((p:devGrantPass(plr, "BUNDLE_SIGNING_BONUS")), false, "a bundle (writes Cash items) has no Studio grant")

				-- taken back
				p:devGrantPass(plr, "PASS_WARDROBE", false)
				t.eq(p:ownsPassCached(plr, "PASS_WARDROBE"), false, "after taking it back")

				-- a live server: no grant, and an old grant is not honoured
				p:devGrantPass(plr, "PASS_LOADOUT")
				studio.on = false
				t.eq(p:ownsPassCached(plr, "PASS_LOADOUT"), false, "a Studio grant on a live server")
				t.eq((p:devGrantPass(plr, "PASS_GOLD_FLEX")), false, "granting on a live server")

				-- the real path: a real id, the market says yes
				market.owned[WARDROBE_ID] = true
				t.eq(p:ownsPass(plr, "PASS_WARDROBE"), true, "owns through UserOwnsGamePassAsync")
				t.eq(p:passOwnsCosmetic(plr, "SUIT_VELOUR"), true, "suit owned through the real pass")
				t.eq(market.calls, 1, "one lookup")
			end,
		},
		{
			name = "Save: a Robux suit is worn only while its pass is owned, and Cash can never buy or grant it",
			run = function(t)
				local s = bareSave(fakeStore())
				local plr = fakePlayer(9100002)
				s.profiles[plr.UserId] = { version = 1, cash = 10_000_000, cosmetics = { SUIT_NAVY = true }, equipped = {},
					redeemed = {}, receipts = {}, loadouts = {}, plate = "", settings = {}, stats = { lifetimeCash = 0 }, history = {} }
				local owns = false
				t.eq((s:equip(plr, "SUIT_VELVET")), false, "equip with no ownership hook")
				s:setPassOwnership(function(_p, id) return owns and id == "SUIT_VELVET" end)
				t.eq((s:equip(plr, "SUIT_VELVET")), false, "equip without the pass")
				owns = true
				t.eq((s:equip(plr, "SUIT_VELVET")), true, "equip with the pass")
				t.eq(s:equippedOf(plr).outfit, "SUIT_VELVET", "worn")
				owns = false
				t.eq(s:equippedOf(plr).outfit, nil, "not worn once the pass is gone")
				local ok, msg = s:buyCosmetic(plr, "SUIT_VELVET")
				t.eq(ok, false, "Cash buys a Robux suit: " .. tostring(msg))
				t.eq(s:grantCosmetics(plr, { "SUIT_VELVET", "SUIT_LAME" }, "test"), 0, "grantCosmetics writes a Robux suit into cosmetics")
				t.eq(s.profiles[plr.UserId].cosmetics.SUIT_VELVET, nil, "cosmetics holds a Robux suit")
				t.eq(s.profiles[plr.UserId].cash, 10_000_000, "cash moved")
			end,
		},
		{
			name = "Save: three loadouts save, switch and refuse without the pass, and survive a write and a load (fake store)",
			run = function(t)
				local store = fakeStore()
				local s = bareSave(store)
				local plr = fakePlayer(9100003)
				local key = "p_" .. plr.UserId
				local p = s:_acquire(plr.UserId)
				t.assert(p, "a fresh profile from the fake store")
				s.profiles[plr.UserId] = p
				p.cosmetics.SUIT_NAVY = true
				p.cosmetics.SUIT_CREAM = true
				p.cosmetics.SHADES = true
				p.cosmetics.FERN = true
				local gate, suitOwned = false, true
				s:setLoadoutGate(function() return gate end)
				s:setPassOwnership(function(_p, id) return suitOwned and id == "SUIT_LAME" end)

				p.equipped = { outfit = "SUIT_NAVY", accessory = "SHADES" }
				t.eq((s:saveLoadout(plr, 1)), false, "save without the pass")
				gate = true
				t.eq((s:saveLoadout(plr, 1)), true, "save loadout 1")
				p.equipped = { outfit = "SUIT_CREAM", desk = "FERN" }
				t.eq((s:saveLoadout(plr, 2)), true, "save loadout 2")
				p.equipped = { outfit = "SUIT_LAME" }
				t.eq((s:saveLoadout(plr, 3)), true, "save loadout 3 (a Robux suit)")
				t.eq((s:saveLoadout(plr, 4)), false, "a fourth slot")
				t.eq((s:saveLoadout(plr, 0)), false, "slot 0")
				p.equipped = {}
				t.eq((s:saveLoadout(plr, 2)), false, "saving nothing over a loadout")

				t.eq((s:wearLoadout(plr, 1)), true, "wear 1")
				t.eq(p.equipped.outfit, "SUIT_NAVY", "loadout 1 outfit")
				t.eq(p.equipped.accessory, "SHADES", "loadout 1 accessory")
				t.eq((s:wearLoadout(plr, 2)), true, "wear 2")
				t.eq(p.equipped.accessory, nil, "wearing 2 replaced 1 (no leftover accessory)")
				t.eq(p.equipped.desk, "FERN", "loadout 2 desk")
				suitOwned = false
				local ok3, msg3 = s:wearLoadout(plr, 3)
				t.eq(ok3, true, "wear 3 with its suit's pass gone")
				t.eq(p.equipped.outfit, nil, "a suit you no longer own is left off, not granted")
				t.log(msg3)
				gate = false
				t.eq((s:wearLoadout(plr, 1)), false, "wear without the pass")

				-- the nameplate field rides the same write
				s:setPlate(plr, "  The\tBoss\n ")
				t.eq(p.plate, "The Boss", "plate cleaned of control characters and spaces")
				s:setPlate(plr, string.rep("W", 60))
				t.eq(#p.plate, t.Config.PASSES.PLATE_MAX, "plate capped")
				s:setPlate(plr, "Corner Office")

				-- the write: every profile field is in the payload
				t.eq(s:_write(plr.UserId, true), true, "write to the fake store")
				local rec = store.data[key]
				t.assert(rec and rec.profile, "nothing in the fake store")
				for field in pairs(p) do
					if typeof(field) == "string" and field:sub(1, 2) ~= "__" then
						t.assert(rec.profile[field] ~= nil, "_write's payload is missing `" .. field .. "`")
					end
				end
				t.eq(rec.lock, nil, "released")

				-- junk in the stored record is dropped on load, never guessed at
				rec.profile.loadouts["2"].outfit = "NOT_A_SUIT"
				rec.profile.loadouts["9"] = { outfit = "SUIT_NAVY" }
				rec.profile.loadouts["1"].desk = "SHADES"   -- right id, wrong slot

				-- the load: a second server reads it back
				local s2 = bareSave(store)
				local back = s2:_acquire(plr.UserId)
				t.assert(back, "load from the fake store")
				t.eq(back.plate, "Corner Office", "plate after the round trip")
				t.eq(back.loadouts["1"].outfit, "SUIT_NAVY", "loadout 1 outfit after the round trip")
				t.eq(back.loadouts["1"].accessory, "SHADES", "loadout 1 accessory after the round trip")
				t.eq(back.loadouts["1"].desk, nil, "an item in the wrong slot survived the load")
				t.eq(back.loadouts["2"].outfit, nil, "an unknown id survived the load")
				t.eq(back.loadouts["2"].desk, "FERN", "loadout 2 desk after the round trip")
				t.eq(back.loadouts["3"].outfit, "SUIT_LAME", "a Robux suit stays saved (worn only with the pass)")
				t.eq(back.loadouts["9"], nil, "a slot past three survived the load")
				t.eq(back.cosmetics.SUIT_NAVY, true, "cosmetics after the round trip")
				t.log(("fake store writes %d; key %s; no real DataStore touched"):format(store.writes, key))
			end,
		},
		{
			name = "the nameplate: owner only, filtered before it is stored, refused text never stored, never shown raw",
			run = function(t)
				local Passes = require(services().Passes)
				local Save = require(services().Save)
				local owns, broken = false, false
				local plr = fakePlayer(9100004)
				local stored = ""
				local fakeSave = {
					cleanPlate = Save.cleanPlate,
					setPlate = function(_self, _p, text) stored = Save.cleanPlate(text) return true, "OK" end,
					plateOf = function() return stored end,
					sync = function() end,
				}
				local now = 0
				local calls = 0
				local p = Passes.new({
					purchases = {
						ownsPassCached = function(_s, _p, sku) return owns and sku == "PASS_FLOOR_BOSS" end,
						ownsPass = function(_s, _p, sku) return owns and sku == "PASS_FLOOR_BOSS" end,
					},
					save = fakeSave,
					filter = function(text, userId)
						calls += 1
						assert(userId == plr.UserId, "filtered as the wrong user")
						if broken then error("TextService is down (fake)") end
						return (text:gsub("[Bb]adword", "#######"))
					end,
					isStudio = function() return true end,
					clock = function() return now end,
				})

				t.eq(p:setPlate(plr, "Hello").ok, false, "without the pass")
				t.eq(stored, "", "stored without the pass")
				owns = true
				local r = p:setPlate(plr, "Big Desk")
				t.eq(r.ok, true, "owner: " .. tostring(r.message))
				t.eq(stored, "Big Desk", "raw text stored")
				t.eq(r.shown, "BIG DESK", "shown = the filtered text")
				t.eq(p:setPlate(plr, "Again").ok, false, "a second edit inside the cooldown")
				now += 10

				r = p:setPlate(plr, "badword")
				t.eq(r.ok, false, "text the filter refuses outright")
				t.eq(stored, "Big Desk", "refused text replaced the stored plate")
				now += 10
				r = p:setPlate(plr, "the badword desk")
				t.eq(r.ok, true, "partly filtered text is engraved as filtered")
				t.eq(r.shown, "THE ####### DESK", "shown with the filter's hashes")
				t.assert(not p:plateFor(plr):lower():find("badword", 1, true), "the raw word reached the desk")

				now += 10
				broken = true
				r = p:setPlate(plr, "Anything")
				t.eq(r.ok, false, "filter down: nothing engraved")
				t.eq(stored, "the badword desk", "filter down: stored text changed")
				p.plateCache[plr.UserId] = nil
				t.eq(p:plateFor(plr), "FAKEY", "filter down: the desk shows the DisplayName, not the raw text")
				broken = false
				now += 10
				t.eq(p:setPlate(plr, "").ok, true, "clearing")
				t.eq(p:plateFor(plr), "FAKEY", "cleared: the DisplayName")
				t.assert(calls >= 4, "the filter was not asked: " .. calls)

				-- the real TextService call, on the real player (Studio may refuse it)
				local live = t.player()
				if live then
					local real = Passes.new({ purchases = {}, save = fakeSave })
					local ok, shown = real:filter("Corner Office", live.UserId)
					t.log(("TextService on %s: ok=%s shown=%s"):format(live.Name, tostring(ok), t.fmt(shown)))
					if ok then t.assert(typeof(shown) == "string", "filter returned " .. t.fmt(shown)) end
				end
			end,
		},
		{
			name = "gold flex: the gun is gilded with the pass, put back exactly without it, and the face flag follows",
			run = function(t)
				local passes = t.needService("passes")
				local purchases = t.needService("purchases")
				local interact = t.needService("interact")
				local plr = t.needCharacter()
				t.needStudio("the Studio pass grant")
				local tpl = interact.toolTemplates and interact.toolTemplates.MONEY_GUN
				t.assert(tpl, "no MONEY_GUN tool template")
				local gun = tpl:Clone()
				t.cleanup(function()
					gun:Destroy()
					purchases:devGrantPass(plr, "PASS_GOLD_FLEX", false)
					passes:refreshGoldFlex(plr)
				end)
				local before = {}
				for _, d in ipairs(gun:GetDescendants()) do
					if d:IsA("BasePart") then before[d] = { d.Color, d.Material, d.Reflectance } end
				end
				passes:_finishGun(gun, true)
				local gilt, kept = 0, 0
				for d in pairs(before) do
					if d:GetAttribute("BSGilt") then
						gilt += 1
						t.eq(d.Color, t.Config.PASSES.GOLD, d.Name .. " colour")
						t.eq(d.Material, Enum.Material.Foil, d.Name .. " material")
					else
						kept += 1
					end
				end
				t.assert(gilt >= 3, "parts gilded: " .. gilt)
				t.log(("gilded %d, kept %d (notes, bore, muzzle, invisible)"):format(gilt, kept))
				t.assert(gun:FindFirstChild("BS_GoldGlint", true), "no glint")
				passes:_finishGun(gun, false)
				for d, v in pairs(before) do
					t.eq(d.Color, v[1], d.Name .. " colour restored")
					t.eq(d.Material, v[2], d.Name .. " material restored")
					t.eq(d.Reflectance, v[3], d.Name .. " reflectance restored")
				end
				t.eq(gun:FindFirstChild("BS_GoldGlint", true), nil, "glint left behind")

				-- the face flag the clients read
				t.eq(plr:GetAttribute("BSGoldFlex"), nil, "BSGoldFlex before the grant")
				purchases:devGrantPass(plr, "PASS_GOLD_FLEX")
				t.eq(plr:GetAttribute("BSGoldFlex"), true, "BSGoldFlex with the pass")
				local held = 0
				for _, where in ipairs({ plr:FindFirstChildOfClass("Backpack"), plr.Character }) do
					for _, c in ipairs(where and where:GetChildren() or {}) do
						if c:IsA("Tool") and c:GetAttribute("BSCosmetic") == "MONEY_GUN" then
							held += 1
							t.eq(c:GetAttribute("BSGoldFlex"), true, "the player's own gun is gold")
						end
					end
				end
				t.log("money guns the player carries: " .. held)
				purchases:devGrantPass(plr, "PASS_GOLD_FLEX", false)
				t.eq(plr:GetAttribute("BSGoldFlex"), nil, "BSGoldFlex after taking it back")
			end,
		},
		{
			name = "the wardrobe: each Robux suit goes on the body like SUIT_NAVY",
			run = function(t)
				local wardrobe = t.needService("wardrobe")
				local plr, char = t.needCharacter()
				t.cleanup(function() wardrobe:apply(plr) end)
				local body = char:FindFirstChildOfClass("BodyColors")
				for _, s in ipairs(t.Config.PASS_COSMETICS) do
					wardrobe:_applyWorn(plr, { outfit = s.id })
					local acc = t.waitFor(function()
						for _, c in ipairs(char:GetChildren()) do
							if c:IsA("Accessory") and c.Name == s.id then return c end
						end
						return nil
					end, 2, s.id .. " never went on")
					local handle = acc:FindFirstChild("Handle")
					local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
					t.assert(handle and torso and (handle.Position - torso.Position).Magnitude < 2.5,
						s.id .. " is not on the body")
					if body then
						t.eq(body.TorsoColor3, wardrobe.SUITS and wardrobe.SUITS[s.id] and wardrobe.SUITS[s.id].cloth or body.TorsoColor3, s.id .. " torso colour")
					end
				end
			end,
		},
		{
			name = "the corner desk: placed clear, reserved, gold for the Floor Boss, filtered nameplate, back to rest",
			run = function(t)
				local passes = t.needService("passes")
				local purchases = t.needService("purchases")
				local desk = passes.desk
				if not desk then t.fail("no FBD_CornerDesk in the map (Services/CornerDesk should build it at boot)") end
				local C = t.Config

				-- placed clear: inside the shell, apart from every other piece of furniture
				local cf, size = desk:GetBoundingBox()
				t.assert(math.abs(cf.X) + size.X / 2 < 55 and math.abs(cf.Z) + size.Z / 2 < 48, "outside the shell")
				local furn = desk.Parent
				-- (2026-10-22): GOLF v2 spread the course round the office, so its
				-- one box covers most of the floor; measure its holes and props one by one
				local others: { Instance } = {}
				local function expand(m: Instance)
					if m.Name == "GLF_Course" or m.Name == "GLF_Props" then
						for _, c in ipairs(m:GetChildren()) do
							if c:IsA("Model") then expand(c) end
						end
					else
						table.insert(others, m)
					end
				end
				for _, m in ipairs(furn:GetChildren()) do expand(m) end
				for _, other in ipairs(others) do
					if other ~= desk and other:IsA("Model") then
						local ocf, os = other:GetBoundingBox()
						local gapX = math.abs(ocf.X - cf.X) - (os.X + size.X) / 2
						local gapZ = math.abs(ocf.Z - cf.Z) - (os.Z + size.Z) / 2
						t.assert(gapX > 0.5 or gapZ > 0.5 or (ocf.Y - os.Y / 2) > 5.5,
							("the corner desk overlaps %s (gaps x %.2f z %.2f)"):format(other.Name, gapX, gapZ))
					end
				end
				t.log(("desk box centre (%.1f, %.1f) size (%.1f, %.1f)"):format(cf.X, cf.Z, size.X, size.Z))

				t.needStudio("the Studio pass grant")
				-- on the floor, not behind the menu: the menu's client anchors
				-- the character, and an anchored character does not stay seated
				-- (the client anchors it locally, which also stops its humanoid's
				-- state machine, so a seat weld leaves a stale SeatPart behind).
				-- A local launch is what lets the body go (as _CameraProbe does).
				if not (t.svc.round and t.svc.round.running) then t.startRun() end
				local plr, char, root, hum = t.needCharacter()
				do
					-- (BS_InMenu is set by the client and does not replicate, so
					-- the server cannot wait on it: fire, then give it a moment)
					Remotes0.get("LaunchRun"):FireClient(plr, { mode = "local", difficulty = "Broker" })
					task.wait(1)
				end
				-- and a fresh body: a SeatPart left stale by an earlier run sticks
				plr:LoadCharacter()
				task.wait(1.5)
				char, root, hum = plr.Character, plr.Character:WaitForChild("HumanoidRootPart"), plr.Character:WaitForChild("Humanoid")
				Remotes0.get("LaunchRun"):FireClient(plr, { mode = "local", difficulty = "Broker" })
				task.wait(1)
				local seat = passes.seat
				t.assert(seat, "no FBD_Seat")
				-- the visible top: the Blender mesh when it is on (FBD_Top is then its invisible host)
				local top = desk:FindFirstChild("FBD_DK_Top", true) or desk:FindFirstChild("FBD_Top", true)
				t.log("the top that shows: " .. top.Name)
				local screen = desk:FindFirstChild("FBD_Screen", true)
				local topColour = top.Color
				local home = root.CFrame
				t.cleanup(function()
					hum.Sit = false
					purchases:devGrantPass(plr, "PASS_FLOOR_BOSS", false)
					task.wait(0.2)
					root.CFrame = home
				end)

				-- reserved: without the pass you are stood up beside it
				purchases:devGrantPass(plr, "PASS_FLOOR_BOSS", false)
				seat.Disabled = false
				passes:devSitAtDesk(plr)
				t.waitFor(function() return seat.Occupant == nil and not hum.Sit end, 3, "a non-owner stayed in the Floor Boss's chair")
				t.eq(passes.boss, nil, "a non-owner became the boss")
				t.eq(top:GetAttribute("BSGilt"), nil, "gilded for a non-owner")
				local plateLabels = {}
				for _, g in ipairs(desk:GetDescendants()) do
					if g:IsA("TextLabel") and g.Parent and g.Parent.Name == "FBD_Engraving" then table.insert(plateLabels, g) end
				end
				t.eq(#plateLabels, 2, "engravings (the wedge and the plaque)")
				local restTexts = {}
				for _, l in ipairs(plateLabels) do restTexts[l.Text] = true end
				t.assert(restTexts[C.PASSES.PLATE_REST] and restTexts[C.PASSES.PLAQUE_REST], "at rest the desk reads RESERVED / THE CORNER DESK")

				-- the Floor Boss sits: gold on everything, the nameplate
				task.wait(2.2)   -- the seat's bounce cooldown
				purchases:devGrantPass(plr, "PASS_FLOOR_BOSS")
				passes:devSitAtDesk(plr)
				t.waitFor(function() return passes.boss == plr end, 4, "the owner never became the boss")
				local gilt, total = 0, 0
				for _, d in ipairs(desk:GetDescendants()) do
					if d:IsA("BasePart") and not d:GetAttribute("BSNoGild") then
						total += 1
						if d:GetAttribute("BSGilt") then gilt += 1 end
					end
				end
				t.eq(gilt, total, "gold on everything (gilded / gildable parts)")
				t.eq(top.Color, C.PASSES.GOLD, "the top is gold")
				t.eq(screen and screen:GetAttribute("BSGilt"), nil, "the screen stays a screen")
				local expect = passes:plateFor(plr)
				t.waitFor(function()
					for _, l in ipairs(plateLabels) do if l.Text ~= expect then return false end end
					return true
				end, 4, "the nameplate never said " .. t.fmt(expect))
				t.log("nameplate: " .. expect)
				t.assert(plateLabels[1].TextScaled and plateLabels[1].TextFits, "the nameplate does not fit its plate")

				-- stands up: back to rest, exactly
				hum.Sit = false   -- (not the weld: see Passes:_standUp)
				t.waitFor(function() return passes.boss == nil end, 3, "the desk kept its boss after they stood up")
				t.waitFor(function() return top:GetAttribute("BSGilt") == nil end, 3, "still gold after the boss left")
				t.eq(top.Color, topColour, "the top's own colour is back")
				t.waitFor(function()
					for _, l in ipairs(plateLabels) do
						if l.Text ~= C.PASSES.PLATE_REST and l.Text ~= C.PASSES.PLAQUE_REST then return false end
					end
					return true
				end, 3, "the plates never went back to rest")
			end,
		},
	},
}
