--!nonstrict
--[[
	NpcFactory — THE CAST, built from catalog items at boot.

	The owner, on the Studio-built rigs: they look bad. What she supplied
	instead (scratchpad catalog_map.md, every id VERIFIED with
	GetProductInfo / GetBundleDetailsAsync on 2026-09-29) is a list of real
	catalog clothing, dynamic heads and accessories. This module turns that
	list into the rigs every scene already clones, so nothing that spawns a
	visitor has to change: same names, same folder, better people.

	── HOW (proven by the lead in a Studio playtest, 2026-09-29) ─────────
	Players:CreateHumanoidModelFromDescription(desc, R15), on the SERVER,
	builds a full R15 rig from catalog ids in ~0.4 s:
	  * desc.Head      = the HEAD asset id of a dynamic-head bundle (NOT the
	                     bundle id — a bundle is not a head). desc.Face = 0,
	                     the dynamic head carries its own face.
	  * desc.Shirt / desc.Pants   classic clothing (asset types 11 / 12)
	  * desc:SetAccessories(list, true)   everything else, layered AND rigid
	    in ONE list. The gotcha the lead measured: SetAccessories(list, true)
	    REPLACES the rigid accessories set through the string properties
	    (HairAccessory, FaceAccessory, ...), so setting HairAccessory and then
	    calling SetAccessories silently bald-heads the rig. Here the hair, the
	    glasses, the fedora and the chains are entries in the same list
	    (IsLayered = false), and the built rig's Accessory children are
	    COUNTED against that list and the count stored as NpcAccessories.

	It yields (network), so install() never builds on the caller's thread:
	Main calls it at boot, inside a pcall, BEFORE SetPieces and Stunts are
	constructed, and a boot that waited on the catalog would be a boot that
	waited on the catalog. Three worker threads take templates off a queue;
	each one is PUBLISHED into ServerStorage.SetPieces the moment it is
	built, replacing the place's own rig of that name in the same frame (no
	yield between the Destroy and the Parent, so a consumer's FindFirstChild
	never sees a gap). A consumer clones whatever is there at spawn time: a
	template that is not ready yet is simply the old one, and a template
	that FAILS to build leaves the old one where it was.

	── WHAT EVERY RIG GETS ───────────────────────────────────────────
	  * no scripts (the Animate LocalScript would fight the server's tracks)
	  * Humanoid name and health hidden (DisplayDistanceType None,
	    HealthDisplayType AlwaysOff)
	  * HumanoidRootPart transparent; every accessory handle CanCollide /
	    CanTouch / CanQuery off and Massless
	  * BodyColors REMOVED after the part colours are written. The Humanoid
	    re-applies a BodyColors every time the model enters the world, and
	    a BodyColors colours a limb as one piece — it would glove every
	    officer's hands in navy (Interactables' dressPitchman found the same).
	    So colours are written per part: hands always skin.
	  * NO WalkAnim / IdleAnim attributes. These are R15 rigs; SetPieces,
	    Stunts and Interactables all fall back to their R15 default ids.
	  * attributes: NpcFactory, NpcRole, NpcAccessories (the count the
	    description asked for), NpcDynamicHead, NpcSkin, NpcHair, NpcHead,
	    NpcBodyHeight (head top to soles, studs).
	  * extra props are Parts with an explicit Weld and a C0 computed at
	    build time — NOT WeldConstraints, which record their offset when they
	    activate and were left 45 studs behind a rig placed root-first
	    (Interactables' suitPanel, measured 2026-09-29).

	── THE CAST (ServerStorage.SetPieces) ────────────────────────────
	  SEC_Agent        grey striped business coat, grey pinstripe trousers,
	                   the "professional" tie-and-shirt, silver glasses, the
	                   serious head, short slickback, and an ID-card lanyard
	                   (parts, named SEC_Lanyard* — Stunts' stripSec strips
	                   "lanyard" when it borrows him for the entourage)
	  SET_Officer      the approved cop (ServerStorage.COP_Officer, R6, which
	                   stays exactly as it is) redone on R15: navy uniform
	                   colours, a cap built from parts welded to the head
	                   (COP_Cap/CapBand/CapPeak/CapBadge — no cap id was
	                   supplied), a chest badge, a belt, cuffs, the serious
	                   head
	  INT_Intern       x3 (INT_Intern, INT_Intern_2, INT_Intern_3): the three
	                   intern heads shuffled across the three, the tie shirt,
	                   plain trousers, glasses sometimes, a head a size too
	                   big (HeadScale) and scaled with Model:ScaleTo AFTER
	                   creation to exactly INTERN_HEIGHT (2.35) head-to-sole,
	                   measured first. SetPieces keeps cloning "INT_Intern";
	                   the variants are there for a one-line random pick.
	  NPC_Waiter       waiter shirt + trousers, the annoyed head, short slickback
	  NPC_Bodyguard    black pinstripe suit (layered), sunglasses, serious head,
	                   long or short slickback
	  NPC_Pitchman     pinstripe shirt, fedora, long slickback, iced money
	                   chain, annoyed head. Comes dressed and holding NOTHING:
	                   Interactables' _pitchRig skips dressPitchman for this
	                   name, lifts RightUpperArm.RightShoulder and welds the
	                   pen to RightHand — both are standard R15 parts here.
	  NPC_Plumber      overalls shirt + overalls trousers, the ugly man face
	  NPC_Courier      the grey coat
	                   worn as the trench that does not fit, grey pinstripe
	                   trousers, WIR_CashTape welded to the torso when the
	                   PropLibrary has it
	  NPC_HypeMan      one per chain (iced, iced amex, lion, goat, money wings)
	                   baggy trousers, a plain tee, a hair from {dreads, short
	                   slickback, long slickback, none}, a picket sign
	                   (HYP_SignBoard, attribute SignText, default "BUY BUY BUY";
	                   change it with NpcFactory.setSign)
	  NPC_BottleGirl   x3: the black dress (open back, so the body is skin),
	                   the leopard tracksuit top with the pink flared trousers,
	                   the leopard top with the NIGHT CLUB trousers
	  NPC_BeltIntern   (OCT6 F3a) THE MONEY BELT's carrier: the woman head
	                   and slim body, the tie shirt, trousers, full height
	  NPC_Sunbather    x3: the leopard tracksuit top with the pink trousers,
	                   pool-party guests. Nothing clones it until a pool scene does.
	  OCT6 F6 (the owner's outfits, Config.OUTFITS, docs/OUTFITS.md):
	  SET_Officer      now wears her police hat, vest, shirt and trousers;
	                   copKit leaves out the Parts cap / badge when they are on
	  NPC_TeddyBear    GRR MONDAYS' photographer: the Teddy Bear body bundle,
	                   one fur colour (spec.skinFixed), 3.2 studs
	  NPC_Hazmat x2    the cleanup crew: yellow / red suit, a dynamic head
	  INT_Worm, INT_Handstand, INT_Frolic, INT_Furry   interns whose
	                   description carries an animation pack (spec.anims);
	                   finish() resolves the pack into WalkAnim / IdleAnim /
	                   RunAnim attributes (the only R15 rigs that set them)

	Hair and skin are chosen INDEPENDENTLY, per rig, across the whole cast
	(catalog_map rules): a hairstyle, an outfit or a role is never tied to a
	skin tone. SKIN is a realistic palette of eight, numbered, not named.

	── COSTUMES (for PLAYERS, not rigs) ──────────────────────────────
	  NpcFactory.costume(kind) -> { kind, accessories = { entry }, bodyParts =
	      { Head = id, Torso = id, ... }, stripPants = bool }?   (a copy)
	  NpcFactory.applyCostume(humanoid, kind) -> restore?   yields
	      Saves GetAppliedDescription(), applies description + costume, and
	      returns a restore function (call it once; it returns true when the
	      original description went back on). nil on any failure, with the
	      character put back if the apply half-happened. An R6 humanoid gets
	      the rigid entries only (layered clothing and dynamic heads need R15).
	      Accessories that were NOT from the description (Wardrobe's welded
	      cosmetics) are snapshotted and re-added by the restore if the apply
	      took them off, so the restore's accessory count is the original's.
	  Kinds: FAT_SUIT HOT_DOG HORSE UNICORN_CENTAUR GOBLIN CAT_TAIL POOP_CHAIN
	      CLOWN_FEET UGLY_FACE HEART_BOXERS POOP_UNDIES MEME_HEAD POOL SHRUNK
	      BIG_HEAD STRETCHED. The last three are body-scale multipliers (R15 only).
	      HEART_BOXERS and POOP_UNDIES take the trousers off first (classic
	      Pants and any layered Pants / Shorts / DressSkirt): they are the
	      lost-trousers gag. POOL adds sunglasses over whatever is worn.
	  OCT6 F6 kinds: DINO CRASH_DUMMY FAT_CARTOON KITTEN SPIDER SKELETON
	      BAT_HERO PYJAMAS GOLD_CAPE. A def may name a
	      body table (`body = "KITTEN_BODY"`: a body bundle's limbs) and
	      classic `shirt` / `pants` (CLASSIC keys); `stripLayered` takes the
	      layered clothes off first (the bat suit is classic clothing).
	  A def may also set `stripHeadwear` (hats, hair and face accessories
	      off) and `hideHead` (the real head hidden; the restore shows it
	      again exactly), for a head accessory worn over the real head.

	── API ───────────────────────────────────────────────────────────
	  install() -> boolean          start the background build (idempotent)
	  rebuild() -> boolean          build everything again (dev)
	  isDone() / status()           status() = { started, done, built, failed, ms }
	  names() -> { string }         every template name, in build order
	  CAST                          the spec rows (read-only by convention)
	  COSTUME_KINDS                 the kinds, in order
	  build(name) -> Model?         one template, NOT published (yields)
	  describe(name) -> HumanoidDescription?, expectedAccessories
	  dressDescription(desc, kind, rigidOnly?) -> boolean   costume onto a desc
	  mannequin(kind) -> Model?     a plain R15 wearing one costume (yields)
	  buildMannequins() -> Folder   all of them, ServerStorage.BS_CostumeMannequins
	  setSign(model, text)          a hype man's sign
	  bodyHeight(model) -> number   head top to soles, body parts only
	  countAccessories(model) -> number
	ServerStorage.SetPieces carries NpcFactoryDone / NpcFactoryBuilt /
	NpcFactoryFailed / NpcFactoryMs, readable from any module instance (the
	MCP executor's require is a fresh one).

	The look table is Config.NPC_LOOK when the lead has appended it (merge2/
	npc.md) and the DEFAULT below otherwise, key by key, so tuning an id is a
	Config edit and this module still works without the append.

	Nonstrict: the description API takes loosely-typed tables and a strict
	file would be a page of casts that say nothing.
]]

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = nil
do
	local ok, c = pcall(function()
		return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
	end)
	if ok and type(c) == "table" then Config = c end
end

local NpcFactory = {}

NpcFactory.FOLDER = "SetPieces"
NpcFactory.MANNEQUIN_FOLDER = "BS_CostumeMannequins"

-- ═════════════════════════════════════════════════════════════════════
-- THE LOOK TABLE (mirrored as Config.NPC_LOOK in merge2/npc.md)
-- ═════════════════════════════════════════════════════════════════════
local DEFAULT = {
	-- dynamic HEAD asset ids (not bundle ids)
	HEADS = {
		intern_a = 118322809032056,   -- "Silly Face"
		intern_b = 103203186229518,   -- "Hopeful (Cheeks)"
		intern_c = 83730807344511,    -- "Smiling Tooth Buck"
		serious  = 72457329282324,    -- "Shedletsky's Slightly Annoyed"
		annoyed  = 135299624924848,   -- "Slightly Annoyed Face" (owner: "pretty versatile")
		ugly     = 104082181136709,   -- "Manliest Meme Face (Recolorable)"
		goblin   = 83988657800478,    -- "Goofy Guy"
		meme     = 14641417577,       -- bundle 4340, the funny meme head
	},
	-- "Goofy Guy" body parts, for the GOBLIN costume
	GOBLIN_BODY = {
		Torso = 118913483275755,
		LeftArm = 120570802002564,
		RightArm = 114402150001422,
		LeftLeg = 140083807662397,
		RightLeg = 103004759723328,
	},
	-- accessories: id + Enum.AccessoryType name
	ITEMS = {
		heart_boxers       = { id = 86889724419514, type = "Shorts" },
		poop_undies        = { id = 110776939170691, type = "Pants" },
		fedora             = { id = 127183560491183, type = "Hat" },
		pinstripe_bodysuit = { id = 12847660432, type = "Jacket" },
		gray_coat          = { id = 8516648620, type = "Jacket" },
		gray_pants         = { id = 107959573733395, type = "Pants" },
		nerd_glasses       = { id = 9186842626, type = "Face" },
		bodyguard_glasses  = { id = 13395221180, type = "Face" },
		unicorn_centaur    = { id = 9559105009, type = "Pants" },
		big_feet           = { id = 12868498984, type = "Pants" },
		baggy_pants        = { id = 90275420952638, type = "Pants" },
		iced_chain         = { id = 5270699726, type = "Neck" },
		amex_chain         = { id = 131531918811055, type = "Neck", branded = true },
		lion_chain         = { id = 17046226633, type = "Neck" },
		goat_chain         = { id = 73595395146543, type = "Neck" },
		money_chain        = { id = 15237969727, type = "Neck" },
		pink_track_pants   = { id = 104723699407414, type = "Pants" },
		leopard_track_top  = { id = 87080820900824, type = "Jacket" },
		nightlife_dress    = { id = 128457765521307, type = "DressSkirt" },
		brunette           = { id = 15615476915, type = "Hair" },
		blond              = { id = 17209489998, type = "Hair" },
		dreads             = { id = 123157352376419, type = "Hair" },
		short_slickback    = { id = 91371384982660, type = "Hair" },
		long_slickback     = { id = 88628972815271, type = "Hair" },
		-- PRELIVE (2026-10-22): was 131236055012882, gone from the catalogue
		-- (the asset API: "invalid"). Roblox's own Grey Cat Tail, a Waist piece
		cat_tail           = { id = 170892848, type = "Waist" },
		poop_chain         = { id = 75235145555387, type = "Neck" },
		fat_suit           = { id = 15847012534, type = "Pants" },
		hot_dog            = { id = 82824821205570, type = "Back" },
		horse              = { id = 14375767508, type = "Pants" },
	},
	-- classic clothing (asset types 11 Shirt / 12 Pants)
	CLASSIC = {
		pinstripe_shirt = 5026215989,
		tie_and_shirt   = 15965613221,
		overalls_shirt  = 16698742476,
		overalls_pants  = 16284393816,
		nightclub_pants = 6829823768,
		waiter_shirt    = 15498234102,
		waiter_pants    = 110129781473480,
	},
	-- A realistic range, light to deep. Numbered, never named: nothing in
	-- this module may read a tone as a kind of person.
	SKIN = {
		Color3.fromRGB(255, 220, 190),
		Color3.fromRGB(241, 196, 160),
		Color3.fromRGB(226, 178, 138),
		Color3.fromRGB(204, 146, 104),
		Color3.fromRGB(176, 118, 80),
		Color3.fromRGB(146, 94, 62),
		Color3.fromRGB(114, 72, 48),
		Color3.fromRGB(86, 56, 38),
	},
	INTERN_HEIGHT = 2.35,      -- head top to soles, the knee-high interns
	INTERN_HEAD_SCALE = 1.25,  -- a head a size too big: they stay cute
	SIGN_TEXT = "BUY BUY BUY",
	ALLOW_BRANDED = true,      -- the owner put the iced amex chain in (2026-09-29); false drops it
	WORKERS = 3,               -- templates built at once
}

local LOOK = (Config and type(Config.NPC_LOOK) == "table") and Config.NPC_LOOK or {}

local function look(key: string): any
	local v = LOOK[key]
	if v == nil then return DEFAULT[key] end
	return v
end

local function lookIn(key: string, sub: string): any
	local t = LOOK[key]
	if type(t) == "table" and t[sub] ~= nil then return t[sub] end
	local d = DEFAULT[key]
	return d and d[sub]
end

-- ── colours (DESIGN_SYSTEM §2 and the approved cop, rig_dump.txt) ──────
local C = {
	navy      = Color3.fromRGB(38, 50, 74),
	navyDark  = Color3.fromRGB(28, 37, 56),
	capBand   = Color3.fromRGB(20, 26, 40),
	brass     = Color3.fromRGB(180, 141, 69),
	gold      = Color3.fromRGB(212, 175, 55),
	silver    = Color3.fromRGB(176, 182, 190),
	belt      = Color3.fromRGB(32, 35, 42),
	shoes     = Color3.fromRGB(32, 35, 42),
	trousers  = Color3.fromRGB(44, 48, 60),   -- the intern's, from the R6 one
	charcoal  = Color3.fromRGB(52, 55, 62),
	black     = Color3.fromRGB(24, 24, 28),
	white     = Color3.fromRGB(245, 245, 242),
	wood      = Color3.fromRGB(122, 90, 62),
}
-- a hype man's plain tee
local TEES = { C.white, C.black, C.navy, Color3.fromRGB(230, 113, 35) }

-- ═════════════════════════════════════════════════════════════════════
-- THE CAST SPEC
-- ═════════════════════════════════════════════════════════════════════
--[[
	One row per template:
	  name, role, row (1 the floor, 2 the crowd — the contact sheet's rows)
	  head      HEADS key
	  shirt / pants   CLASSIC keys
	  wear      ITEMS keys, always worn
	  maybe     { { key, p } } worn with probability p
	  hair      a pool of ITEMS keys (and "none"), ONE picked per build
	  paint     { torso, arms, hips, legs, feet } colour, or "skin"; hands
	            and head are always skin
	  headScale, height   the interns
	  kit       a function name in KITS
]]
local HAIR_ANY = { "dreads", "short_slickback", "long_slickback", "brunette", "blond" }
local HAIR_HYPE = { "dreads", "short_slickback", "long_slickback", "none" }
local HAIR_GIRL = { "brunette", "blond" }
local HAIR_COURIER = { "brunette", "blond", "short_slickback", "long_slickback", "dreads", "none" }

local function castSpec(): { any }
	local cast = {}
	local function add(row)
		table.insert(cast, row)
	end

	add({ name = "SEC_Agent", role = "sec", row = 1, head = "serious", shirt = "tie_and_shirt",
		wear = { "gray_coat", "gray_pants", "nerd_glasses" }, hair = { "short_slickback" },
		paint = { legs = C.charcoal, hips = C.charcoal }, kit = "secLanyard" })

	-- OCT6 F6: the owner's police items (Config.OUTFITS.POLICE): the hat, the
	-- vest, the shirt and the trousers. copKit drops its Parts cap and badge
	-- when the hat / vest are on, and keeps the belt and cuffs.
	add({ name = "SET_Officer", role = "officer", row = 1, head = "serious",
		shirt = "police_shirt", pants = "police_pants", wear = { "police_hat", "police_vest" }, hair = { "none" },
		paint = { torso = C.navy, arms = C.navy, hips = C.navyDark, legs = C.navyDark, feet = C.shoes },
		kit = "copKit" })

	-- the three intern heads, shuffled across the three variants
	local heads = { "intern_a", "intern_b", "intern_c" }
	local rng = Random.new()
	for i = #heads, 2, -1 do
		local j = rng:NextInteger(1, i)
		heads[i], heads[j] = heads[j], heads[i]
	end
	for i = 1, 3 do
		add({ name = if i == 1 then "INT_Intern" else ("INT_Intern_" .. i), role = "intern", row = 1,
			head = heads[i], shirt = "tie_and_shirt", wear = {},
			maybe = { { key = "nerd_glasses", p = 0.4 } }, hair = HAIR_ANY,
			paint = { legs = C.trousers, hips = C.trousers },
			headScale = look("INTERN_HEAD_SCALE"), height = look("INTERN_HEIGHT") })
	end

	add({ name = "NPC_Waiter", role = "waiter", row = 1, head = "annoyed",
		shirt = "waiter_shirt", pants = "waiter_pants", wear = {}, hair = { "short_slickback" } })

	add({ name = "NPC_Bodyguard", role = "bodyguard", row = 1, head = "serious",
		wear = { "pinstripe_bodysuit", "bodyguard_glasses" }, hair = { "short_slickback", "long_slickback" },
		paint = { torso = C.black, arms = C.black, hips = C.black, legs = C.black, feet = C.shoes } })

	add({ name = "NPC_Pitchman", role = "pitchman", row = 1, head = "annoyed", shirt = "pinstripe_shirt",
		wear = { "fedora", "money_chain" }, hair = { "long_slickback" },
		paint = { legs = C.charcoal, hips = C.charcoal } })

	add({ name = "NPC_Plumber", role = "plumber", row = 1, head = "ugly",
		shirt = "overalls_shirt", pants = "overalls_pants", wear = {}, hair = { "none" } })

	add({ name = "NPC_Courier", role = "courier", row = 1, head = "annoyed", shirt = "tie_and_shirt",
		wear = { "gray_coat", "gray_pants" }, hair = HAIR_COURIER,
		paint = { legs = C.charcoal, hips = C.charcoal }, kit = "courierCash" })

	-- one hype man per chain
	local chains = { "iced_chain", "amex_chain", "lion_chain", "goat_chain", "money_chain" }
	local n = 0
	for _, chain in ipairs(chains) do
		local it = lookIn("ITEMS", chain)
		if it and (look("ALLOW_BRANDED") or not it.branded) then
			n += 1
			add({ name = if n == 1 then "NPC_HypeMan" else ("NPC_HypeMan_" .. n), role = "hypeman", row = 2,
				head = "annoyed", wear = { "baggy_pants", chain }, hair = HAIR_HYPE,
				tee = true, paint = { legs = C.black, hips = C.black }, kit = "hypeSign" })
		end
	end

	-- the nightlife: fully covered
	-- The women get the slimmer body (the owner, 2026-09-30: on the blocky
	-- body "the girls look really weird… they look like dudes"; the men stay
	-- on the normal blocky one). `body` is a Config.NPC_LOOK key of body-part
	-- asset ids: WOMAN_BODY is Roblox's own free "Woman" package (bundle 239).
	local skinAll = { torso = "skin", arms = "skin", hips = "skin", legs = "skin", feet = C.black }
	add({ name = "NPC_BottleGirl", role = "bottlegirl", row = 2, head = "woman", body = "WOMAN_BODY",
		wear = { "nightlife_dress" }, hair = HAIR_GIRL, paint = skinAll })
	add({ name = "NPC_BottleGirl_2", role = "bottlegirl", row = 2, head = "woman", body = "WOMAN_BODY",
		wear = { "leopard_track_top", "pink_track_pants" }, hair = HAIR_GIRL, paint = skinAll })
	add({ name = "NPC_BottleGirl_3", role = "bottlegirl", row = 2, head = "woman", body = "WOMAN_BODY",
		pants = "nightclub_pants", wear = { "leopard_track_top" }, hair = HAIR_GIRL, paint = skinAll })

	-- OCT6 F3a (the owner's playtest, 2026-10-06, image 13): THE MONEY BELT's
	-- carrier. She expected a woman intern, and on the 2.35-stud intern with
	-- the big head the cash round his chest read as round his face. Full
	-- height, the women's slim body, the interns' tie shirt and trousers.
	add({ name = "NPC_BeltIntern", role = "intern", row = 1, head = "woman", body = "WOMAN_BODY",
		shirt = "tie_and_shirt", wear = {}, maybe = { { key = "nerd_glasses", p = 0.3 } }, hair = HAIR_GIRL,
		paint = { legs = C.trousers, hips = C.trousers, feet = C.shoes } })

	-- OCT6 F6 — the owner's outfits (Config.OUTFITS; docs/OUTFITS.md).
	-- GRR MONDAYS' photographer: the Teddy Bear body bundle (head + limbs),
	-- one fur colour (skinFixed), bear-sized. OfficeComedy clones it and
	-- moves it anchored, like the old bear.
	local O = (Config and Config.OUTFITS) or {}
	local teddy = O.TEDDY or {}
	add({ name = "NPC_TeddyBear", role = "teddy", row = 2, head = "teddy", body = "TEDDY_BODY", wear = {},
		hair = { "none" }, skinFixed = teddy.FUR or Color3.fromRGB(196, 150, 104), height = teddy.HEIGHT or 3.2,
		paint = { torso = "skin", arms = "skin", hips = "skin", legs = "skin", feet = "skin" } })
	-- the cleanup crew (OfficeOutfits' hazmat beat): the suits, and a face
	add({ name = "NPC_Hazmat", role = "hazmat", row = 2, head = "serious", wear = { "hazmat_yellow" },
		hair = { "none" }, paint = { legs = C.trousers, hips = C.trousers, feet = C.black } })
	add({ name = "NPC_Hazmat_2", role = "hazmat", row = 2, head = "annoyed", wear = { "hazmat_red" },
		hair = { "none" }, paint = { legs = C.trousers, hips = C.trousers, feet = C.black } })
	-- the "just there" interns: an intern whose description carries an
	-- animation pack; finish() reads the pack's walk / idle / run out of the
	-- built rig's Animate script into WalkAnim / IdleAnim / RunAnim before
	-- the scripts go, so SetPieces' _spawn plays them.
	local amb = O.AMBIENT or {}
	local k = 0
	for _, pack in ipairs(amb.PACKS or {}) do
		local rigName = (amb.RIGS or {})[pack]
		local ids = (O.ANIM_PACKS or {})[pack]
		if rigName and ids then
			k += 1
			add({ name = rigName, role = "intern", row = 1, head = heads[(k - 1) % 3 + 1], shirt = "tie_and_shirt", wear = {},
				hair = HAIR_ANY, paint = { legs = C.trousers, hips = C.trousers },
				headScale = look("INTERN_HEAD_SCALE"), height = look("INTERN_HEIGHT"),
				anims = { pack = pack, Idle = ids.Idle, Walk = ids.Walk, Run = ids.Run } })
		end
	end

	-- pool-party context only (owner, 2026-09-29)
	for i = 1, 3 do
		add({ name = if i == 1 then "NPC_Sunbather" else ("NPC_Sunbather_" .. i), role = "sunbather", row = 2,
			head = "woman", body = "WOMAN_BODY", wear = { "leopard_track_top", "pink_track_pants" }, hair = HAIR_ANY,
			paint = { torso = "skin", arms = "skin", hips = "skin", legs = "skin", feet = "skin" } })
	end
	return cast
end

NpcFactory.CAST = castSpec()

-- OCT6 OWNER (the five new items): THE MONEY BELT's carrier wears the
-- owner's money shorts and the Money Stacks Pile (a Waist accessory); the
-- tie shirt stays. Legs under the shorts: Config.OUTFITS.BELT_LOOK.LEGS.
-- StuntsFlex's mummy wrap leaves its hip stack off when a Waist accessory
-- is on her (the pile sits there).
do
	local bl = ((Config and Config.OUTFITS) or {}).BELT_LOOK
	if type(bl) == "table" and bl.ENABLED ~= false then
		for _, s in ipairs(NpcFactory.CAST) do
			if s.name == "NPC_BeltIntern" then
				s.wear = table.clone(s.wear or {})
				if bl.SHORTS ~= false and lookIn("ITEMS", "money_shorts") then
					table.insert(s.wear, "money_shorts")
					if bl.LEGS == "skin" then
						s.paint = table.clone(s.paint or {})
						s.paint.legs = "skin"
					end
				end
				if bl.PILE ~= false and lookIn("ITEMS", "money_pile") then
					table.insert(s.wear, "money_pile")
				end
			end
		end
	end
end

function NpcFactory.names(): { string }
	local out = {}
	for _, s in ipairs(NpcFactory.CAST) do table.insert(out, s.name) end
	return out
end

local function specOf(name: string): any
	for _, s in ipairs(NpcFactory.CAST) do
		if s.name == name then return s end
	end
	return nil
end

-- ═════════════════════════════════════════════════════════════════════
-- COSTUMES
-- ═════════════════════════════════════════════════════════════════════
-- Layered order: trousers under shirts under jackets; a costume goes over
-- the lot (the fat suit and the horse over the suit, the clown feet over
-- the horse).
local LAYER_ORDER = { LeftShoe = 1, RightShoe = 1, Pants = 5, Shorts = 6, DressSkirt = 7,
	TShirt = 8, Shirt = 9, Sweater = 10, Jacket = 11 }
local LAYERED = { LeftShoe = true, RightShoe = true, Pants = true, Shorts = true, DressSkirt = true,
	TShirt = true, Shirt = true, Sweater = true, Jacket = true }
local TROUSER_TYPES = { Pants = true, Shorts = true, DressSkirt = true }

local COSTUMES = {
	FAT_SUIT        = { wear = { { "fat_suit", 13 } } },
	HOT_DOG         = { wear = { { "hot_dog" } } },
	HORSE           = { wear = { { "horse", 13 } } },
	UNICORN_CENTAUR = { wear = { { "unicorn_centaur", 13 } } },
	GOBLIN          = { head = "goblin", body = true },
	CAT_TAIL        = { wear = { { "cat_tail" } } },
	POOP_CHAIN      = { wear = { { "poop_chain" } } },
	CLOWN_FEET      = { wear = { { "big_feet", 14 } } },
	UGLY_FACE       = { head = "ugly" },
	HEART_BOXERS    = { wear = { { "heart_boxers", 12 } }, stripPants = true },
	POOP_UNDIES     = { wear = { { "poop_undies", 6 } }, stripPants = true },
	MEME_HEAD       = { head = "meme" },
	POOL            = { wear = { { "bodyguard_glasses" } } },   -- the pool party's sunglasses
	-- Pranks (2026-09-30): body SCALES, multiplied onto whatever the wearer
	-- already has. R15 only (an R6 body has no scales). SHRUNK is the
	-- demotion; BIG_HEAD is yesterday's best trader. Measured on a player:
	-- HeightScale 0.3 takes 6.24 studs to 3.06 and leaves the head its own
	-- size, which is the interns' too-big head for free (an extra HeadScale
	-- of 1.35 put it back up to 4.41). Width/Depth barely move a catalog body.
	SHRUNK          = { scale = { HeightScale = 0.3, WidthScale = 0.75, DepthScale = 0.75 } },
	BIG_HEAD        = { scale = { HeadScale = 2.4 } },
	-- LONG AND NARROW (2026-10-02, the month's shape memes): very tall and
	-- very thin. The head keeps its size, which is the joke's other half.
	STRETCHED       = { scale = { HeightScale = 1.7, WidthScale = 0.45, DepthScale = 0.55 } },
	-- OCT6 F6 — the owner's costume pool (Config.OUTFITS.COSTUME / CAPES).
	-- `body` names a Config.NPC_LOOK body table (the five limbs of a body
	-- bundle), `head` a HEADS key (its dynamic head); `shirt` / `pants` are
	-- CLASSIC keys. The restore is the saved description, as for the rest.
	DINO            = { wear = { { "dino_suit", 13 } } },
	CRASH_DUMMY     = { wear = { { "crash_dummy", 12 } } },
	FAT_CARTOON     = { head = "fat_cartoon", body = "FAT_CARTOON_BODY" },
	KITTEN          = { head = "kitten", body = "KITTEN_BODY" },
	SPIDER          = { head = "spider", body = "SPIDER_BODY" },
	SKELETON        = { head = "skeleton", body = "SKELETON_BODY" },
	BAT_HERO        = { wear = { { "bat_head" } }, shirt = "bat_shirt", pants = "bat_pants", stripLayered = true },
	PYJAMAS         = { pants = "pyjamas", stripPants = true },
	GOLD_CAPE       = { wear = { { "gold_cape" } } },
}
NpcFactory.COSTUME_KINDS = { "FAT_SUIT", "HOT_DOG", "HORSE", "UNICORN_CENTAUR", "GOBLIN", "CAT_TAIL",
	"POOP_CHAIN", "CLOWN_FEET", "UGLY_FACE", "HEART_BOXERS", "POOP_UNDIES", "MEME_HEAD", "POOL",
	"SHRUNK", "BIG_HEAD", "STRETCHED",
	-- OCT6 F6
	"DINO", "CRASH_DUMMY", "FAT_CARTOON", "KITTEN", "SPIDER", "SKELETON", "BAT_HERO", "PYJAMAS",
	"GOLD_CAPE" }
-- OCT6 F6: the ones that are the owner's prank pool (dev panel rows, tests)
NpcFactory.F6_COSTUMES = { "DINO", "CRASH_DUMMY", "FAT_CARTOON", "KITTEN", "SPIDER", "SKELETON", "BAT_HERO",
	"PYJAMAS", "GOLD_CAPE" }

-- OCT6 OWNER (the five new items): the arm cast, a layered shirt, over
-- everything (order 12, past a jacket's 11). Bodies puts it on after a BIG
-- or DRAG liquidation, till the bell (Config.OUTFITS.INJURY).
COSTUMES.ARM_CAST = { wear = { { "arm_cast", 12 } } }
table.insert(NpcFactory.COSTUME_KINDS, "ARM_CAST")
table.insert(NpcFactory.F6_COSTUMES, "ARM_CAST")
-- the accessory types that sit on a head (stripHeadwear)
local HEADWEAR = { Hat = true, Hair = true, Face = true, Eyebrow = true, Eyelash = true }

-- One description entry for an ITEMS key. Layered entries need an Order.
local function entry(key: string, order: number?): any
	local it = lookIn("ITEMS", key)
	if type(it) ~= "table" or not it.id then return nil end
	local ok, accType = pcall(function()
		return (Enum.AccessoryType :: any)[it.type]
	end)
	if not ok or not accType then
		warn("[NpcFactory] unknown AccessoryType " .. tostring(it.type) .. " for " .. key)
		return nil
	end
	local e: any = { AssetId = it.id, AccessoryType = accType, IsLayered = LAYERED[it.type] == true }
	if e.IsLayered then
		e.Order = order or LAYER_ORDER[it.type] or 10
	end
	return e
end

function NpcFactory.costume(kind: string): any
	local def = COSTUMES[kind]
	if not def then return nil end
	local out = { kind = kind, accessories = {}, bodyParts = {}, stripPants = def.stripPants == true, scale = {},
		stripLayered = def.stripLayered == true,   -- OCT6 F6: layered tops off too (the bat suit is classic)
		stripHeadwear = def.stripHeadwear == true, hideHead = def.hideHead == true,   -- a head accessory over a hidden head
		shirt = def.shirt and lookIn("CLASSIC", def.shirt) or nil,
		pants = def.pants and lookIn("CLASSIC", def.pants) or nil }
	for prop, mult in pairs(def.scale or {}) do out.scale[prop] = mult end
	for _, w in ipairs(def.wear or {}) do
		local e = entry(w[1], w[2])
		if e then table.insert(out.accessories, e) end
	end
	if def.head then
		out.bodyParts.Head = lookIn("HEADS", def.head)
	end
	if def.body then
		-- OCT6 F6: `body` may name a body table; `true` is the goblin's
		local body = look(if type(def.body) == "string" then def.body else "GOBLIN_BODY")
		for part, id in pairs(type(body) == "table" and body or {}) do
			if part ~= "Head" then out.bodyParts[part] = id end
		end
	end
	return out
end

--[[
	Put a costume onto a description (mutates it). rigidOnly: an R6 body,
	which can wear neither layered clothing nor a dynamic head, gets the
	rigid entries and the trouser strip. Returns false when there is
	nothing it could do.
]]
function NpcFactory.dressDescription(desc: HumanoidDescription, kind: string, rigidOnly: boolean?): boolean
	local c = NpcFactory.costume(kind)
	if not c then return false end
	local did = false
	local list = desc:GetAccessories(true)
	if c.stripPants then
		desc.Pants = 0
		local kept = {}
		for _, e in ipairs(list) do
			local name = e.AccessoryType and e.AccessoryType.Name or ""
			if not (e.IsLayered and TROUSER_TYPES[name]) then table.insert(kept, e) end
		end
		list = kept
		did = true
	end
	-- OCT6 F6: a classic costume (the bat suit) shows only with the layered
	-- clothes off; the classic shirt / trousers go on (R6 wears them too)
	if c.stripLayered then
		local kept = {}
		for _, e in ipairs(list) do
			if not e.IsLayered then table.insert(kept, e) end
		end
		list = kept
		did = true
	end
	-- stripHeadwear: a head accessory goes on a bare head (hats, hair, glasses off)
	if c.stripHeadwear then
		local kept = {}
		for _, e in ipairs(list) do
			local name = e.AccessoryType and e.AccessoryType.Name or ""
			if not HEADWEAR[name] then table.insert(kept, e) end
		end
		list = kept
		did = true
	end
	if c.shirt then
		desc.Shirt = c.shirt
		did = true
	end
	if c.pants then
		desc.Pants = c.pants
		did = true
	end
	for _, e in ipairs(c.accessories) do
		if not (rigidOnly and e.IsLayered) then
			table.insert(list, e)
			did = true
		end
	end
	desc:SetAccessories(list, true)
	if not rigidOnly then
		local d: any = desc
		for part, id in pairs(c.bodyParts) do
			d[part] = id
			did = true
		end
		if c.bodyParts.Head then desc.Face = 0 end
		for prop, mult in pairs(c.scale) do
			d[prop] = (tonumber(d[prop]) or 1) * mult
			did = true
		end
	end
	return did
end

-- ═════════════════════════════════════════════════════════════════════
-- measuring
-- ═════════════════════════════════════════════════════════════════════
local BODY = { "Head", "UpperTorso", "LowerTorso", "LeftUpperArm", "LeftLowerArm", "LeftHand",
	"RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
	"RightUpperLeg", "RightLowerLeg", "RightFoot" }
local PART_ROLE = {
	Head = "head", UpperTorso = "torso", LowerTorso = "hips",
	LeftUpperArm = "arms", LeftLowerArm = "arms", RightUpperArm = "arms", RightLowerArm = "arms",
	LeftHand = "hands", RightHand = "hands",
	LeftUpperLeg = "legs", LeftLowerLeg = "legs", RightUpperLeg = "legs", RightLowerLeg = "legs",
	LeftFoot = "feet", RightFoot = "feet",
}

local function yRange(p: BasePart): (number, number)
	local cf, h = p.CFrame, p.Size / 2
	local lo, hi = math.huge, -math.huge
	for _, sx in ipairs({ -1, 1 }) do
		for _, sy in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				local y = (cf * Vector3.new(sx * h.X, sy * h.Y, sz * h.Z)).Y
				if y < lo then lo = y end
				if y > hi then hi = y end
			end
		end
	end
	return lo, hi
end

-- Lowest and highest Y of the BODY parts (no hair, no hat, no sign).
local function bodySpan(model: Model): (number?, number?)
	local lo, hi = math.huge, -math.huge
	for _, n in ipairs(BODY) do
		local p = model:FindFirstChild(n)
		if p and p:IsA("BasePart") then
			local a, b = yRange(p)
			lo = math.min(lo, a)
			hi = math.max(hi, b)
		end
	end
	if lo == math.huge then return nil, nil end
	return lo, hi
end

function NpcFactory.bodyHeight(model: Model): number
	local lo, hi = bodySpan(model)
	if not lo then return 0 end
	return hi - lo
end

function NpcFactory.countAccessories(model: Instance): number
	local n = 0
	for _, c in ipairs(model:GetChildren()) do
		if c:IsA("Accessory") then n += 1 end
	end
	return n
end

local function feetBottom(model: Model): number?
	local lo = math.huge
	for _, n in ipairs({ "LeftFoot", "RightFoot" }) do
		local p = model:FindFirstChild(n)
		if p and p:IsA("BasePart") then
			local a = yRange(p)
			lo = math.min(lo, a)
		end
	end
	if lo == math.huge then return nil end
	return lo
end

--[[
	Scale a rig to exactly `height` (head top to soles) and give it the hip
	height its legs actually have. Yields a frame or two.

	MEASURED IN THE WORKSPACE. These rigs are jointed with
	AnimationConstraints, which only take up their real pose in the Workspace:
	in ServerStorage, or parented to nil mid-build, the limbs sit wherever the
	build left them and a measurement there is fiction. Measuring there is how
	the three interns came out 2.35 in storage and 1.41 / 3.30 / 3.27 on the
	floor (2026-09-30), so a rig that is not in the Workspace is put there for
	the measurement — root anchored, far above the map — and put back.

	Automatic scaling goes off first, so the Humanoid cannot re-derive the
	body from its scale values later and undo the ScaleTo. A rig already in
	the world keeps its soles where they were (the goblin on his way out of
	the lift would otherwise be scaled through the floor).
]]
function NpcFactory.fitHeight(model: Model, height: number): boolean
	local hum = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not (hum and root and root:IsA("BasePart")) then return false end
	local inWorld = model:IsDescendantOf(workspace)
	local parent, pivot, anchored = model.Parent, model:GetPivot(), root.Anchored
	if not inWorld then
		root.Anchored = true
		model:PivotTo(CFrame.new(0, 900, 0) * pivot.Rotation)
		model.Parent = workspace
		task.wait()
	end
	local feet0 = feetBottom(model)
	hum.AutomaticScalingEnabled = false
	for _ = 1, 3 do
		local h = NpcFactory.bodyHeight(model)
		if h <= 0.2 or math.abs(h - height) <= 0.01 then break end
		model:ScaleTo(model:GetScale() * height / h)
		task.wait()
	end
	local feet = feetBottom(model)
	if inWorld and feet and feet0 then
		model:PivotTo(model:GetPivot() + Vector3.new(0, feet0 - feet, 0))
		feet = feetBottom(model)
	end
	if feet then
		hum.HipHeight = math.max((root.Position.Y - root.Size.Y / 2) - feet, 0.05)
	end
	local ok = math.abs(NpcFactory.bodyHeight(model) - height) <= 0.05
	if not inWorld then
		model.Parent = parent
		model:PivotTo(pivot)
		root.Anchored = anchored
	end
	return ok
end

-- ═════════════════════════════════════════════════════════════════════
-- building
-- ═════════════════════════════════════════════════════════════════════
local rng = Random.new()

local function pick(list: { any }): any
	if not list or #list == 0 then return nil end
	return list[rng:NextInteger(1, #list)]
end

local function skinPalette(): { Color3 }
	local s = look("SKIN")
	if type(s) ~= "table" or #s == 0 then return DEFAULT.SKIN end
	return s
end

local function colourFor(v: any, skin: Color3, fallback: Color3): Color3
	if v == "skin" then return skin end
	if typeof(v) == "Color3" then return v end
	return fallback
end

--[[
	The description for a spec, plus what was chosen. `bare` builds without
	any accessory (the last-resort attempt when the full one keeps failing).
]]
local function describeSpec(spec: any, bare: boolean?): (HumanoidDescription, number, any)
	local desc = Instance.new("HumanoidDescription")
	-- OCT6 F6: a costume body is one colour (the teddy's fur), not a skin tone
	local skin = if typeof(spec.skinFixed) == "Color3" then spec.skinFixed else pick(skinPalette())
	-- OCT6 F6: an animation pack, carried by the description (resolved in finish)
	if spec.anims then
		local d: any = desc
		if spec.anims.Idle then d.IdleAnimation = spec.anims.Idle end
		if spec.anims.Walk then d.WalkAnimation = spec.anims.Walk end
		if spec.anims.Run then d.RunAnimation = spec.anims.Run end
	end
	local info = { skin = skin, hair = "none", tee = nil }
	local list = {}
	if not bare then
		for _, key in ipairs(spec.wear or {}) do
			local e = entry(key)
			if e then table.insert(list, e) end
		end
		for _, m in ipairs(spec.maybe or {}) do
			if rng:NextNumber() < (m.p or 0.5) then
				local e = entry(m.key)
				if e then table.insert(list, e) end
			end
		end
		local hair = pick(spec.hair or { "none" })
		if hair and hair ~= "none" then
			local e = entry(hair)
			if e then
				table.insert(list, e)
				info.hair = hair
			end
		end
	end
	desc:SetAccessories(list, true)

	local head = spec.head and lookIn("HEADS", spec.head)
	if head then
		desc.Head = head
		desc.Face = 0
	end
	local shirt = spec.shirt and lookIn("CLASSIC", spec.shirt)
	if shirt then desc.Shirt = shirt end
	local pants = spec.pants and lookIn("CLASSIC", spec.pants)
	if pants then desc.Pants = pants end
	if spec.headScale then desc.HeadScale = spec.headScale end
	-- a body package (the women's slimmer one); the dynamic head stays
	if spec.body then
		local parts = look(spec.body)
		if type(parts) == "table" then
			local d: any = desc
			for part, id in pairs(parts) do
				if part ~= "Head" then d[part] = id end
			end
			info.body = spec.body
		end
	end

	-- BodyColors for the build itself; the per-part paint overrides it after
	local paint = spec.paint or {}
	local tee = if spec.tee then pick(TEES) else nil
	info.tee = tee
	local torso = tee or colourFor(paint.torso, skin, skin)
	desc.HeadColor = skin
	desc.TorsoColor = torso
	desc.LeftArmColor = colourFor(paint.arms, skin, skin)
	desc.RightArmColor = colourFor(paint.arms, skin, skin)
	desc.LeftLegColor = colourFor(paint.legs, skin, C.trousers)
	desc.RightLegColor = colourFor(paint.legs, skin, C.trousers)
	return desc, #list, info
end

function NpcFactory.describe(name: string): (HumanoidDescription?, number)
	local spec = specOf(name)
	if not spec then return nil, 0 end
	local desc, n = describeSpec(spec)
	return desc, n
end

local function createModel(desc: HumanoidDescription): (Model?, string?)
	local ok, res = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if ok and typeof(res) == "Instance" and res:IsA("Model") then
		return res, nil
	end
	return nil, tostring(res)
end

local function newPart(model: Instance, name: string, size: Vector3, colour: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = colour
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = false
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Massless = true
	p.CastShadow = false
	p.Parent = model
	return p
end

-- An explicit Weld with the offset written as C0 (see the header).
local function weldTo(host: BasePart, p: BasePart, offset: CFrame)
	p.CFrame = host.CFrame * offset
	local w = Instance.new("Weld")
	w.Name = "NpcWeld"
	w.Part0 = host
	w.Part1 = p
	w.C0 = offset
	w.C1 = CFrame.identity
	w.Parent = p
end

-- A thin strap from a to b, both in host space.
local function strap(model: Instance, host: BasePart, name: string, a: Vector3, b: Vector3, width: number, colour: Color3)
	local len = (b - a).Magnitude
	if len < 0.01 then return end
	local p = newPart(model, name, Vector3.new(width, width * 0.5, len), colour, Enum.Material.Fabric)
	weldTo(host, p, CFrame.lookAt((a + b) / 2, b))
end

local function cylinder(model: Instance, name: string, height: number, diameter: number, colour: Color3, material: Enum.Material?): Part
	local p = newPart(model, name, Vector3.new(height, diameter, diameter), colour, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- ── kits: the things no catalog id was supplied for ────────────────────
local KITS = {}

-- The SEC's ID card on a lanyard, over the coat. Every part is named
-- SEC_Lanyard* so Stunts' stripSec takes it off an entourage clone.
function KITS.secLanyard(model: Model)
	local torso = model:FindFirstChild("UpperTorso")
	if not (torso and torso:IsA("BasePart")) then return end
	local s = torso.Size
	-- 0.16 clear of the torso: the layered coat sits over the body cage
	local front = -(s.Z / 2 + 0.16)
	local cardY = -s.Y * 0.08
	local card = newPart(model, "SEC_LanyardCard", Vector3.new(0.34, 0.46, 0.04), C.white)
	weldTo(torso, card, CFrame.new(0, cardY, front - 0.02))
	local band = newPart(model, "SEC_LanyardBand", Vector3.new(0.34, 0.12, 0.045), C.navy)
	weldTo(torso, band, CFrame.new(0, cardY + 0.17, front - 0.025))
	local sg = Instance.new("SurfaceGui")
	sg.Name = "SEC_LanyardText"
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 200
	sg.LightInfluence = 0
	sg.Parent = card
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.new(1, 0, 0.5, 0)
	t.Position = UDim2.fromScale(0, 0.4)
	t.Font = Enum.Font.GothamBlack
	t.TextWrapped = false
	t.TextSize = 24
	t.Text = "SEC"
	t.TextColor3 = C.navy
	t.Parent = sg
	for _, side in ipairs({ -1, 1 }) do
		strap(model, torso, "SEC_LanyardStrap",
			Vector3.new(side * s.X * 0.16, s.Y * 0.5, front + 0.04),
			Vector3.new(side * 0.1, cardY + 0.23, front - 0.02), 0.06, C.navy)
	end
end

-- The approved cop's kit (rig_dump: Cap/CapPeak/CapBadge, Badge, Belt,
-- Cuffs, same colours), sized off the parts it sits on.
function KITS.copKit(model: Model)
	-- OCT6 F6: the owner's police hat / vest (Config.OUTFITS.POLICE) replace
	-- the Parts cap / chest badge when they are on the rig
	local hasHat, hasVest = false, false
	for _, c in ipairs(model:GetChildren()) do
		if c:IsA("Accessory") then
			local n = string.lower(c.Name)
			if c.AccessoryType == Enum.AccessoryType.Hat or string.find(n, "hat") then hasHat = true end
			if c.AccessoryType == Enum.AccessoryType.Front or string.find(n, "vest") then hasVest = true end
		end
	end
	model:SetAttribute("CopHat", hasHat)
	model:SetAttribute("CopVest", hasVest)
	local head = model:FindFirstChild("Head")
	if head and head:IsA("BasePart") and not hasHat then
		local hs = head.Size
		local d = math.max(hs.X, hs.Z) * 1.04
		local h = hs.Y * 0.30
		local capY = hs.Y * 0.5 - h * 0.2
		local up = CFrame.Angles(0, 0, math.rad(90))   -- a cylinder's axis is X; stand it up
		local cap = cylinder(model, "COP_Cap", h, d, C.navyDark, Enum.Material.Fabric)
		weldTo(head, cap, CFrame.new(0, capY, 0) * up)
		local band = cylinder(model, "COP_CapBand", h * 0.34, d * 1.02, C.capBand, Enum.Material.Fabric)
		weldTo(head, band, CFrame.new(0, capY - h * 0.33, 0) * up)
		local peak = newPart(model, "COP_CapPeak", Vector3.new(d * 0.78, 0.06, hs.Z * 0.42), C.navyDark, Enum.Material.Fabric)
		-- negative X tilt drops the front edge (-Z) of the peak
		weldTo(head, peak, CFrame.new(0, capY - h * 0.45, -(d * 0.5 + hs.Z * 0.1)) * CFrame.Angles(math.rad(-14), 0, 0))
		local capBadge = newPart(model, "COP_CapBadge", Vector3.new(d * 0.2, h * 0.5, 0.05), C.brass, Enum.Material.Metal)
		weldTo(head, capBadge, CFrame.new(0, capY + h * 0.05, -(d * 0.5 + 0.01)))
	end
	local torso = model:FindFirstChild("UpperTorso")
	if torso and torso:IsA("BasePart") and not hasVest then
		local s = torso.Size
		local badge = newPart(model, "COP_Badge", Vector3.new(0.3, 0.38, 0.06), C.brass, Enum.Material.Metal)
		-- the wearer's left chest is -X (the R6 cop's badge is at x -0.72)
		weldTo(torso, badge, CFrame.new(-s.X * 0.24, s.Y * 0.18, -(s.Z / 2 + 0.02)))
	end
	local hips = model:FindFirstChild("LowerTorso")
	if hips and hips:IsA("BasePart") then
		local s = hips.Size
		local bh = math.min(s.Y * 0.5, 0.3)
		local belt = newPart(model, "COP_Belt", Vector3.new(s.X * 1.06, bh, s.Z * 1.1), C.belt)
		weldTo(hips, belt, CFrame.new(0, s.Y * 0.2, 0))
		local buckle = newPart(model, "COP_Buckle", Vector3.new(0.28, bh * 0.8, 0.05), C.brass, Enum.Material.Metal)
		weldTo(hips, buckle, CFrame.new(0, s.Y * 0.2, -(s.Z * 0.55 + 0.02)))
		local cuffs = newPart(model, "COP_Cuffs", Vector3.new(0.3, 0.3, 0.12), C.silver, Enum.Material.Metal)
		weldTo(hips, cuffs, CFrame.new(s.X * 0.4, s.Y * 0.2, s.Z * 0.45))
	end
end

-- WIR_CashTape from the PropLibrary, at the torso, where the handoff says
-- its origin was made to go (HANDOFF_EVENTS_2 §5.3).
function KITS.courierCash(model: Model)
	local lib = ServerStorage:FindFirstChild("PropLibrary")
	local src = lib and lib:FindFirstChild("WIR_CashTape")
	local torso = model:FindFirstChild("UpperTorso")
	if not src or not (torso and torso:IsA("BasePart")) then return end
	local tape = src:Clone()
	tape.Name = "WIR_CashTape"
	for _, d in ipairs(tape:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("JointInstance") or d:IsA("WeldConstraint") then d:Destroy() end
	end
	local parts = {}
	if tape:IsA("BasePart") then table.insert(parts, tape) end
	for _, d in ipairs(tape:GetDescendants()) do
		if d:IsA("BasePart") then table.insert(parts, d) end
	end
	if tape:IsA("Model") then
		tape:PivotTo(torso.CFrame * CFrame.new(0, 0.2, 0))
	elseif tape:IsA("BasePart") then
		tape.CFrame = torso.CFrame * CFrame.new(0, 0.2, 0)
	end
	for _, p in ipairs(parts) do
		p.Anchored = false
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Massless = true
		local w = Instance.new("Weld")
		w.Name = "NpcWeld"
		w.Part0 = torso
		w.Part1 = p
		w.C0 = torso.CFrame:ToObjectSpace(p.CFrame)
		w.C1 = CFrame.identity
		w.Parent = p
	end
	tape.Parent = model
	model:SetAttribute("NpcKit", "WIR_CashTape")
end

-- A picket sign: a stick at the right of the chest, the board over his
-- head. Welded to the torso rather than the hand, so the walk swings his
-- arm and not the sign.
--
-- The owner, 2026-09-30, on the parts-built one: "make a custom blender asset
-- for that, it looks really bad". So it is ServerStorage.PropLibrary
-- .HSG_HypeSign (Blender, batch 10: a lit nightclub marquee after her
-- bottle-service reference -- a gold frame of Neon bulbs, a white letterboard
-- with BUY / BUY / BUY in black, an arched STONK crest; both faces), scaled
-- to SIGN_HEIGHT and stood so the board clears his head. Its board and stick
-- are renamed HYP_SignBoard / HYP_SignStick so everything that looks for the
-- sign by name still finds it. The words are geometry, so setSign only
-- changes the attribute on it; the parts-built navy sign below is the
-- fallback when the mesh is missing, and its text CAN be changed.
local SIGN_HEIGHT = 4.6        -- stick bottom to board top, studs
local SIGN_LIFT = 0.7          -- stick bottom, above the torso's centre: the board clears his head

local function meshSign(model: Model, torso: BasePart): boolean
	local lib = ServerStorage:FindFirstChild("PropLibrary")
	local src = lib and lib:FindFirstChild("HSG_HypeSign")
	if not (src and src:IsA("Model")) then return false end
	local sign = src:Clone()
	local _, size0 = sign:GetBoundingBox()
	if size0.Y > 0 then sign:ScaleTo(sign:GetScale() * SIGN_HEIGHT / size0.Y) end
	local s = torso.Size
	-- the bounding box's bottom centre goes to the hand side of the chest,
	-- in front of him, facing where he faces
	local bcf, bsize = sign:GetBoundingBox()
	local target = torso.CFrame * CFrame.new(s.X * 0.55, SIGN_LIFT, -(s.Z / 2 + 0.35))
	local bottom = (bcf * CFrame.new(0, -bsize.Y / 2, 0)).Position
	local rel = sign:GetPivot():ToObjectSpace(CFrame.new(bottom))
	sign:PivotTo(target * rel:Inverse())
	for _, d in ipairs(sign:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.Massless = true
			if d.Name == "HSG_Board" then d.Name = "HYP_SignBoard" end
			if d.Name == "HSG_Stick" then d.Name = "HYP_SignStick" end
			local w = Instance.new("Weld")
			w.Name = "NpcWeld"
			w.Part0 = torso
			w.Part1 = d
			w.C0 = torso.CFrame:ToObjectSpace(d.CFrame)
			w.Parent = d
		end
	end
	sign.Name = "HYP_Sign"
	sign.Parent = model
	local board = sign:FindFirstChild("HYP_SignBoard", true)
	local text = "BUY BUY BUY"
	if board then
		board:SetAttribute("SignText", text)
		-- since batch 10 it is a lit marquee (Neon bulbs); the bulbs light
		-- the crowd under it, warm
		local glow = Instance.new("PointLight")
		glow.Name = "HYP_SignGlow"
		glow.Color = Color3.fromRGB(255, 196, 110)
		glow.Range = 9
		glow.Brightness = 1.4
		glow.Shadows = false
		glow.Parent = board
	end
	model:SetAttribute("SignText", text)
	model:SetAttribute("SignMesh", true)
	return true
end

function KITS.hypeSign(model: Model)
	local torso = model:FindFirstChild("UpperTorso")
	if not (torso and torso:IsA("BasePart")) then return end
	if meshSign(model, torso) then return end
	local s = torso.Size
	local x = s.X * 0.55
	local z = -(s.Z / 2 + 0.35)
	local stick = newPart(model, "HYP_SignStick", Vector3.new(0.14, 3.6, 0.14), C.wood, Enum.Material.Wood)
	weldTo(torso, stick, CFrame.new(x, 1.3, z))
	local edge = newPart(model, "HYP_SignEdge", Vector3.new(2.96, 1.76, 0.1), C.gold, Enum.Material.SmoothPlastic)
	weldTo(torso, edge, CFrame.new(x, 3.25, z - 0.02))
	local board = newPart(model, "HYP_SignBoard", Vector3.new(2.8, 1.6, 0.14), C.navy, Enum.Material.SmoothPlastic)
	weldTo(torso, board, CFrame.new(x, 3.25, z - 0.02))
	local text = look("SIGN_TEXT")
	board:SetAttribute("SignText", text)
	model:SetAttribute("SignText", text)
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local sg = Instance.new("SurfaceGui")
		sg.Name = "HYP_SignGui"
		sg.Face = face
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 100
		sg.LightInfluence = 0
		sg.Parent = board
		local t = Instance.new("TextLabel")
		t.Name = "HYP_SignText"
		t.BackgroundTransparency = 1
		t.Size = UDim2.new(1, -16, 1, -12)
		t.Position = UDim2.fromOffset(8, 6)
		t.Font = Enum.Font.GothamBlack
		t.TextColor3 = C.white
		-- TextWrapped BEFORE TextScaled (HANDOFF §2); capped so a short
		-- word does not fill the board
		t.TextWrapped = true
		t.TextScaled = true
		local cap = Instance.new("UITextSizeConstraint")
		cap.MaxTextSize = 64
		cap.MinTextSize = 14
		cap.Parent = t
		t.Text = text
		t.Parent = sg
	end
end

function NpcFactory.setSign(model: Instance, text: string)
	local s = tostring(text)
	model:SetAttribute("SignText", s)
	for _, d in ipairs(model:GetDescendants()) do
		if d.Name == "HYP_SignBoard" then d:SetAttribute("SignText", s) end
		if d:IsA("TextLabel") and d.Name == "HYP_SignText" then d.Text = s end
	end
end

-- ── the finish every rig gets ─────────────────────────────────────────
--[[
	OCT6 F6: an animation pack's playable ids. The description carried the
	pack's catalog ids; the built rig's Animate script holds the Animation
	objects they resolve to (walk.WalkAnim, idle.Animation1, run.RunAnim).
	Read BEFORE the scripts are destroyed. Fallback: InsertService loads the
	catalog asset and the first Animation inside it is used. Sets WalkAnim /
	IdleAnim / RunAnim (strings) and AnimPack / AnimResolved on the model.
]]
local function firstAnim(root: Instance?, slot: string): string?
	local holder = root and root:FindFirstChild(slot)
	if not holder then return nil end
	for _, d in ipairs(holder:GetDescendants()) do
		if d:IsA("Animation") and d.AnimationId ~= "" then return d.AnimationId end
	end
	return nil
end

local function resolveAnims(model: Model, spec: any)
	local a = spec.anims
	if not a then return end
	local animate = model:FindFirstChild("Animate", true)
	local how = "animate"
	local out = {}
	for slot, attr in pairs({ walk = "WalkAnim", idle = "IdleAnim", run = "RunAnim" }) do
		out[attr] = firstAnim(animate, slot)
	end
	if not out.WalkAnim then
		how = "insert"
		local InsertService = game:GetService("InsertService")
		for attr, id in pairs({ WalkAnim = a.Walk, IdleAnim = a.Idle, RunAnim = a.Run }) do
			if id and not out[attr] then
				local ok, asset = pcall(function() return InsertService:LoadAsset(id) end)
				if ok and asset then
					for _, d in ipairs(asset:GetDescendants()) do
						if d:IsA("Animation") and d.AnimationId ~= "" then out[attr] = d.AnimationId break end
					end
					asset:Destroy()
				end
			end
		end
	end
	for attr, id in pairs(out) do model:SetAttribute(attr, id) end
	model:SetAttribute("AnimPack", a.pack or "")
	model:SetAttribute("AnimResolved", if out.WalkAnim then how else "none")
	if not out.WalkAnim then warn("[NpcFactory] " .. model.Name .. ": the " .. tostring(a.pack) .. " walk did not resolve") end
end

local function finish(model: Model, name: string, spec: any, info: any, expected: number)
	model.Name = name
	pcall(resolveAnims, model, spec)   -- OCT6 F6
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("LuaSourceContainer") then d:Destroy() end
	end
	local skin: Color3 = info.skin
	local paint = spec.paint or {}
	local roleColour = {
		head = skin,
		torso = info.tee or colourFor(paint.torso, skin, skin),
		arms = colourFor(paint.arms, skin, skin),
		hands = skin,
		hips = colourFor(paint.hips, skin, colourFor(paint.legs, skin, C.trousers)),
		legs = colourFor(paint.legs, skin, C.trousers),
		feet = colourFor(paint.feet, skin, C.shoes),
	}
	for _, d in ipairs(model:GetChildren()) do
		if d:IsA("BodyColors") then d:Destroy() end
	end
	for partName, role in pairs(PART_ROLE) do
		local p = model:FindFirstChild(partName)
		if p and p:IsA("BasePart") then p.Color = roleColour[role] end
	end

	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		hum.NameDisplayDistance = 0
		hum.HealthDisplayDistance = 0
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		root.Transparency = 1
		model.PrimaryPart = root
	end
	--[[
		The interns: measured, then scaled to exactly the height. Automatic
		scaling goes off FIRST, so the Humanoid cannot re-derive the body
		from its scale values later and undo the ScaleTo; HipHeight is then
		written from the measured legs (R15: root bottom above the soles),
		or a 2.35-stud intern would hover on a full-size hip height.
	]]
	if spec.height and hum and root and root:IsA("BasePart") then
		NpcFactory.fitHeight(model, spec.height)
	end

	-- after the fit: a spell in the Workspace lets the Humanoid re-enable
	-- the accessory handles' collision
	for _, acc in ipairs(model:GetChildren()) do
		if acc:IsA("Accessory") then
			for _, p in ipairs(acc:GetDescendants()) do
				if p:IsA("BasePart") then
					p.CanCollide = false
					p.CanTouch = false
					p.CanQuery = false
					p.Massless = true
				end
			end
		end
	end


	if spec.kit and KITS[spec.kit] then
		local ok, err = pcall(KITS[spec.kit], model)
		if not ok then warn("[NpcFactory] " .. name .. " kit " .. spec.kit .. ": " .. tostring(err)) end
	end

	local head = model:FindFirstChild("Head")
	local dynamic = head ~= nil and head:IsA("MeshPart") and head:FindFirstChildOfClass("FaceControls") ~= nil
	model:SetAttribute("NpcFactory", true)
	model:SetAttribute("NpcRole", spec.role or "")
	model:SetAttribute("NpcAccessories", expected)
	model:SetAttribute("NpcDynamicHead", dynamic)
	model:SetAttribute("NpcSkin", skin)
	model:SetAttribute("NpcHair", info.hair or "none")
	model:SetAttribute("NpcHead", spec.head or "")
	model:SetAttribute("NpcBodyHeight", math.floor(NpcFactory.bodyHeight(model) * 1000 + 0.5) / 1000)
end

-- One template, not published. Two full attempts (a missing accessory is
-- usually a slow fetch), then a bare one so there is still a body.
local function buildSpec(spec: any): (Model?, string?)
	local lastErr = nil
	for attempt = 1, 3 do
		local bare = attempt == 3
		local desc, expected, info = describeSpec(spec, bare)
		local wanted = desc:GetAccessories(true)
		local model, err = createModel(desc)
		desc:Destroy()
		-- OCT6 LEAD (measured 2026-10-06): some catalog items never arrive
		-- through a description (the money shorts 117775991629010: 0
		-- accessories, no error) but load fine as an asset. Anything the
		-- description dropped is fetched directly and added.
		if model then
			pcall(function()
				local hum = model:FindFirstChildOfClass("Humanoid")
				if not hum then return end
				local got = {}
				for _, e in ipairs(hum:GetAppliedDescription():GetAccessories(true)) do got[e.AssetId] = true end
				for _, e in ipairs(wanted) do
					if not got[e.AssetId] then
						local okL, asset = pcall(function() return game:GetService("InsertService"):LoadAsset(e.AssetId) end)
						local acc = okL and asset and asset:FindFirstChildWhichIsA("Accessory", true)
						if acc then
							acc.Parent = nil
							acc:SetAttribute("BSAssetId", e.AssetId)   -- not in the applied description
							hum:AddAccessory(acc)
						end
						if asset then asset:Destroy() end
					end
				end
			end)
		end
		if model then
			finish(model, spec.name, spec, info, expected)
			local have = NpcFactory.countAccessories(model)
			if have == expected or attempt >= 2 then
				if have ~= expected then
					model:SetAttribute("NpcAccessoryMismatch", ("%d of %d"):format(have, expected))
					warn(("[NpcFactory] %s built with %d of %d accessories"):format(spec.name, have, expected))
				end
				if bare then model:SetAttribute("NpcDegraded", true) end
				return model, nil
			end
			model:Destroy()
			lastErr = ("%d of %d accessories"):format(have, expected)
		else
			lastErr = err
		end
		task.wait(1)
	end
	return nil, lastErr
end

function NpcFactory.build(name: string): Model?
	local spec = specOf(name)
	if not spec then return nil end
	local m = buildSpec(spec)
	return m
end

-- ═════════════════════════════════════════════════════════════════════
-- install
-- ═════════════════════════════════════════════════════════════════════
local state = { started = false, running = false, done = false, built = {}, failed = {}, ms = 0 }

local function setPiecesFolder(): Folder
	local f = ServerStorage:FindFirstChild(NpcFactory.FOLDER)
	if not f then
		f = Instance.new("Folder")
		f.Name = NpcFactory.FOLDER
		f.Parent = ServerStorage
	end
	return f :: Folder
end

-- Swap in the same frame: nothing yields between the Destroy and the Parent.
local function publish(model: Model)
	local folder = setPiecesFolder()
	local old = folder:FindFirstChild(model.Name)
	while old do
		old:Destroy()
		old = folder:FindFirstChild(model.Name)
	end
	model.Parent = folder
end

local function publishStatus()
	local folder = setPiecesFolder()
	local failed = {}
	for name, err in pairs(state.failed) do
		table.insert(failed, name .. ": " .. tostring(err))
	end
	table.sort(failed)
	folder:SetAttribute("NpcFactoryDone", state.done)
	folder:SetAttribute("NpcFactoryBuilt", #state.built)
	folder:SetAttribute("NpcFactoryFailed", table.concat(failed, "; "))
	folder:SetAttribute("NpcFactoryMs", state.ms)
end

local function runAll()
	state.running = true
	state.done = false
	state.built = {}
	state.failed = {}
	publishStatus()
	local t0 = os.clock()
	local queue = NpcFactory.CAST
	local nextIndex = 1
	local workers = math.clamp(math.floor(tonumber(look("WORKERS")) or 3), 1, 6)
	local finished = 0
	local allDone = Instance.new("BindableEvent")
	for _ = 1, workers do
		task.spawn(function()
			while true do
				local i = nextIndex
				nextIndex += 1
				local spec = queue[i]
				if not spec then break end
				local ok, model, err = pcall(buildSpec, spec)
				if ok and model then
					publish(model)
					table.insert(state.built, spec.name)
				else
					state.failed[spec.name] = if ok then err else model
					warn("[NpcFactory] " .. spec.name .. " not built, keeping the old template: "
						.. tostring(if ok then err else model))
				end
			end
			finished += 1
			if finished == workers then allDone:Fire() end
		end)
	end
	if finished < workers then allDone.Event:Wait() end
	allDone:Destroy()
	state.ms = math.floor((os.clock() - t0) * 1000)
	state.done = true
	state.running = false
	publishStatus()
	print(("[NpcFactory] %d of %d templates built in %d ms"):format(#state.built, #queue, state.ms))
	-- the costume mannequins are for the contact sheet / preview room only
	if RunService:IsStudio() then
		local ok, err = pcall(NpcFactory.buildMannequins)
		if not ok then warn("[NpcFactory] mannequins: " .. tostring(err)) end
	end
end

function NpcFactory.install(): boolean
	if state.started then return false end
	state.started = true
	task.spawn(runAll)
	return true
end

function NpcFactory.rebuild(): boolean
	if state.running then return false end
	state.started = true
	task.spawn(runAll)
	return true
end

function NpcFactory.isDone(): boolean
	if state.done then return true end
	local f = ServerStorage:FindFirstChild(NpcFactory.FOLDER)
	return f ~= nil and f:GetAttribute("NpcFactoryDone") == true
end

function NpcFactory.status(): any
	local built = table.clone(state.built)
	local failed = table.clone(state.failed)
	return { started = state.started, done = state.done, running = state.running,
		built = built, failed = failed, ms = state.ms }
end

-- ═════════════════════════════════════════════════════════════════════
-- applying a costume to a player
-- ═════════════════════════════════════════════════════════════════════
--[[
	hideHead costumes hide the real head under a Marketplace head accessory.
	Every part / decal this touches is remembered with its old Transparency
	and put back exactly by the returned undo. While hidden, a head that is
	swapped in by something stacked on top (UGLY_FACE, a respawn-free
	re-apply) and any face decal added to it are hidden too, so the real
	head never shows through the worn one.
]]
local function hideHeadOf(char: Model): () -> ()
	local prior: { [Instance]: number } = {}
	local conns: { RBXScriptConnection } = {}
	local function hide(inst: Instance)
		if inst:IsA("BasePart") or inst:IsA("Decal") then
			local x: any = inst
			if prior[inst] == nil then prior[inst] = x.Transparency end
			x.Transparency = 1
		end
	end
	local function watchHead(head: Instance)
		hide(head)
		for _, d in ipairs(head:GetChildren()) do hide(d) end
		table.insert(conns, head.ChildAdded:Connect(hide))
	end
	local head = char:FindFirstChild("Head")
	if head then watchHead(head) end
	table.insert(conns, char.ChildAdded:Connect(function(c)
		if c.Name == "Head" and c:IsA("BasePart") then watchHead(c) end
	end))
	return function()
		for _, c in ipairs(conns) do c:Disconnect() end
		table.clear(conns)
		for inst, t in pairs(prior) do
			if inst.Parent then
				pcall(function() (inst :: any).Transparency = t end)
			end
		end
		table.clear(prior)
	end
end
NpcFactory._hideHeadOf = hideHeadOf

function NpcFactory.applyCostume(humanoid: Humanoid, kind: string): (() -> boolean)?
	if typeof(humanoid) ~= "Instance" or not humanoid:IsA("Humanoid") then return nil end
	if not COSTUMES[kind] then return nil end
	local char = humanoid.Parent
	if not char then return nil end
	local okGet, orig = pcall(function()
		return humanoid:GetAppliedDescription()
	end)
	if not okGet or not orig then return nil end
	local desc = orig:Clone()
	local rigidOnly = humanoid.RigType ~= Enum.HumanoidRigType.R15
	local okDress, did = pcall(NpcFactory.dressDescription, desc, kind, rigidOnly)
	if not okDress or not did then
		desc:Destroy()
		return nil
	end

	-- what the description does not know about (Wardrobe's welded
	-- cosmetics): kept so the restore can put them back if the apply
	-- takes them off
	local snapshot = {}
	for _, c in ipairs(char:GetChildren()) do
		if c:IsA("Accessory") then
			local was = c.Archivable
			c.Archivable = true
			local copy = c:Clone()
			c.Archivable = was
			if copy then table.insert(snapshot, copy) end
		end
	end
	local bodyColors = char:FindFirstChildOfClass("BodyColors")
	local colours = nil
	if bodyColors then
		colours = {}
		for _, prop in ipairs({ "HeadColor3", "TorsoColor3", "LeftArmColor3", "RightArmColor3", "LeftLegColor3", "RightLegColor3" }) do
			colours[prop] = (bodyColors :: any)[prop]
		end
	end

	local okApply = pcall(function()
		humanoid:ApplyDescription(desc)
	end)
	desc:Destroy()
	if not okApply then
		pcall(function()
			humanoid:ApplyDescription(orig)
		end)
		for _, s in ipairs(snapshot) do s:Destroy() end
		return nil
	end

	-- a hideHead costume hides the real head until the restore
	local unhide: (() -> ())? = if COSTUMES[kind].hideHead then hideHeadOf(char :: Model) else nil

	local restored = false
	return function(): boolean
		if restored then return true end
		restored = true
		if not humanoid.Parent or humanoid.Parent ~= char then
			if unhide then unhide() end   -- OCT6 OWNER: drop the watchers
			for _, s in ipairs(snapshot) do s:Destroy() end
			return false
		end
		local ok = pcall(function()
			humanoid:ApplyDescription(orig)
		end)
		if unhide then unhide() end   -- OCT6 OWNER: the real head back, exactly
		-- anything that was on before and is not on now goes back on
		local have = {}
		for _, c in ipairs(char:GetChildren()) do
			if c:IsA("Accessory") then have[c.Name] = (have[c.Name] or 0) + 1 end
		end
		for _, s in ipairs(snapshot) do
			if (have[s.Name] or 0) > 0 then
				have[s.Name] -= 1
				s:Destroy()
			else
				pcall(function()
					humanoid:AddAccessory(s)
				end)
			end
		end
		local bc = char:FindFirstChildOfClass("BodyColors")
		if bc and colours then
			local target: any = bc
			for prop, v in pairs(colours) do
				pcall(function()
					target[prop] = v
				end)
			end
		end
		return ok
	end
end

-- ═════════════════════════════════════════════════════════════════════
-- mannequins (the contact sheet's costume row)
-- ═════════════════════════════════════════════════════════════════════
local MANNEQUIN_SPEC = { name = "COS_", role = "mannequin", head = "annoyed", shirt = "tie_and_shirt",
	wear = {}, hair = { "none" }, paint = { legs = C.trousers, hips = C.trousers } }

function NpcFactory.mannequin(kind: string): Model?
	if not COSTUMES[kind] then return nil end
	local desc, _, info = describeSpec(MANNEQUIN_SPEC)
	NpcFactory.dressDescription(desc, kind, false)
	local expected = #desc:GetAccessories(true)
	local model = createModel(desc)
	desc:Destroy()
	if not model then return nil end
	local spec = table.clone(MANNEQUIN_SPEC)
	spec.head = kind == "UGLY_FACE" and "ugly" or (kind == "GOBLIN" and "goblin" or (kind == "MEME_HEAD" and "meme" or "annoyed"))
	finish(model, "COS_" .. kind, spec, info, expected)
	model:SetAttribute("NpcCostume", kind)
	return model
end

local mannequinsBusy = false

function NpcFactory.buildMannequins(): Folder
	local folder = ServerStorage:FindFirstChild(NpcFactory.MANNEQUIN_FOLDER)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = NpcFactory.MANNEQUIN_FOLDER
		folder.Parent = ServerStorage
	end
	if mannequinsBusy then
		local deadline = os.clock() + 30
		while mannequinsBusy and os.clock() < deadline do task.wait(0.2) end
		return folder
	end
	mannequinsBusy = true
	for _, kind in ipairs(NpcFactory.COSTUME_KINDS) do
		if not folder:FindFirstChild("COS_" .. kind) then
			local ok, m = pcall(NpcFactory.mannequin, kind)
			if ok and m then
				m.Parent = folder
			else
				warn("[NpcFactory] mannequin " .. kind .. " not built: " .. tostring(m))
			end
		end
	end
	mannequinsBusy = false
	return folder
end

return NpcFactory
