--[[
	ConfigLate2 (2026-10-22). The third part of Config.

	ConfigLate.luau reached 194,357 bytes, close to Studio's 200,000-byte
	limit for a script's Source. Applied right after ConfigLate (see the end
	of Config.luau), in order. NEW BLOCKS GO HERE, at the end of the
	function, just before its final `end`.
]]
return function(Config: any)

	-- REAL DEVICE (2026-10-21): the menu's cash icon (UI/Menu, the Cash key
	-- top-right). The game's own banded $100 brick top for now
	-- (Shared.Textures.NoteBundle, assets/textures/bundle_100.png: its green
	-- strap reads as cash at 20 px); she may make her own: one id. "" = drawn.
	Config.MENU_CASH_ICON = "rbxassetid://140367103316385"
	-- REAL DEVICE (2026-10-21): the paycheck (UI/Payday) shows DELAY s after the
	-- server hands it over (it waited ~18 s for the COLLAPSE card and the menu)
	Config.PAYDAY_SCREEN = { DELAY = 2 }

	-- PRELIVE (2026-10-22): the halftone burst behind a winning trade's splash
	-- (UI/Terminal). The old image (104439319075808) is owned by the owner's
	-- personal account, so it drew BLANK in the group-owned places. She
	-- re-uploads the PNG under the group and pastes the IMAGE id here, e.g.
	-- "rbxassetid://123...". "" = no halftone drawn; the splash is just the numbers.
	Config.WIN_HALFTONE_IMAGE = ""

	-- PRELIVE (2026-10-22): the live dev panel is OWNER-ONLY. Config.luau's
	-- DEV.MIN_RANK was 254, which let every group ADMIN open it live (the
	-- TESTER loans, teleports, the INFO reads). 255 is the group's owner, her.
	-- DevGate.rankAllowed also refuses anything below 255, whatever this says.
	-- Studio is unchanged (everyone is a dev there). USER_IDS still lets her in.
	Config.DEV.MIN_RANK = 255

	-- PRELIVE (2026-10-22): THE TAIL prank's cat tail. 131236055012882 is gone
	-- from the catalogue (the asset API answers "invalid"), so the prank put
	-- nothing on. Roblox's own Grey Cat Tail (170892848, a Waist accessory,
	-- made by Roblox, so it will not vanish). A piece that fails to load still
	-- never breaks the outfit: NpcFactory.applyCostume puts the old look back.
	if typeof(Config.NPC_LOOK) == "table" and typeof(Config.NPC_LOOK.ITEMS) == "table" then
		Config.NPC_LOOK.ITEMS.cat_tail = { id = 170892848, type = "Waist" }
	end

	-- PAPER TOSS (2026-10-22): the second intermission sport (docs/PAPER_TOSS_2026-10-22.md;
	-- shared/PaperToss, Services/PaperToss, client/PaperToss). Out only between
	-- trading days (IntermissionActivities' TOSS row). The numbers mirror
	-- PaperToss.DEFAULT (lune runs on that); this table wins in the game.
	Config.PAPER_TOSS = {
		ENABLED = true,
		OPEN_PHASES = { LOBBY = true, DEBRIEF = true, SHOP = true, PREP = true },
		METER_TIME = 0.90, OVERHOLD = 0.25, TAP_TIME = 0.12,
		GREEN_AT = 0.70, -- the calm green's middle (0.63 s)
		GREEN_HALF_NEAR = 0.085, GREEN_HALF_FAR = 0.035, HALF_MIN = 0.025, -- s
		GOOD_MULT = 2.4, NEAR_DIST = 6, FAR_DIST = 36,
		MIN_RANGE = 2.5, MAX_RANGE = 40, CONE_DEG = 35, HOLD_SLACK = 0.20,
		GOOD_MAKE_NEAR = 0.75, GOOD_MAKE_FAR = 0.30, BAD_MAKE = 0.03, AIR_ERR = 0.16,
		WIND = { LEVELS = 3, CALM_CHANCE = 0.15, SHIFT = 0.045, SHRINK = 0.12,
			BLOWN_MIN = 1.2, BLOWN_CHANCE = 0.75, DRIFT = 0.45, BLOWN_DIST = 4.5 },
		WINDUP = 0.15, FLIGHT_BASE = 0.45, FLIGHT_PER_STUD = 0.024, FLIGHT_MAX = 1.35,
		APEX_BASE = 2.0, APEX_PER_STUD = 0.16, APEX_MAX = 9.0, CEILING_CLEAR = 1.2,
		WOBBLE = 0.10, WOBBLE_HZ = 3.0, BALL_R = 0.2,
		SWISH_T = 0.16, RIM_POP = 0.45, RIM_T = 0.30, RIM_KICK = 1.6,
		MISS_SHORT = 2.0, MISS_LONG = 2.4, HOP = 0.22, HOP_T = 0.22, HOP_DIST = 0.5,
		RETURN_TIME = 0.45, RETURN_MAX_DIST = 55,
		-- luck: a swish at the far / cabinet bin (3 / 4 s), +4 s every 5th in a row; banked to the bell
		LUCK = { ENABLED = true, STREAK_AT = 5, STREAK = 4, DECAY = 0.5, WINDOW = 300, MIN_GRANT = 2 },
		-- the client: litter kept (a make stays in its bin; a miss lies there LITTER_T s)
		IN_BIN_MAX = 6, LITTER_T = 25, SEE_DIST = 120,
		SHAKE = { AMP = 0.04, ROT = 0.3, TIME = 0.18 },
		-- looks (Cash, kind tossball): paint only; the roll never reads them
		SKINS = {
			TOSS_BALL_GOLD = { body = { 212, 172, 64 }, metal = true, reflect = 0.2 },
			TOSS_BALL_REVIEW = { body = { 246, 244, 236 }, ink = { 196, 38, 38 } },
		},
	}
	if Config.COSMETIC_SLOTS then
		local have = false
		for _, s in ipairs(Config.COSMETIC_SLOTS) do
			if s.kind == "tossball" then have = true end
		end
		if not have then table.insert(Config.COSMETIC_SLOTS, { kind = "tossball", label = "THE PAPER BALL", order = 15, worn = false }) end
	end
	if Config.COSMETICS then
		local have = {}
		for _, c in ipairs(Config.COSMETICS) do have[c.id] = true end
		for _, it in ipairs({
			{ id = "TOSS_BALL_REVIEW", name = "The Performance Review", cost = 2_000, kind = "tossball",
				desc = "Every memo you throw at PAPER TOSS is your performance review, red ink and all. It flies exactly the same." },
			{ id = "TOSS_BALL_GOLD", name = "The Gold Memo", cost = 12_000, kind = "tossball",
				desc = "A crumpled memo in gold leaf for PAPER TOSS. It flies exactly the same. The bin is impressed anyway." },
		}) do
			if not have[it.id] then table.insert(Config.COSMETICS, it) end
		end
	end
	if Config.HOW_TO_USE then
		Config.HOW_TO_USE.SLOT = Config.HOW_TO_USE.SLOT or {}
		Config.HOW_TO_USE.SLOT.tossball = { cap = "PAPER TOSS", text = "EQUIP. Every memo you throw", steps = { "Equip it here (Shop > My Wardrobe).", "Between trading days, TAKE A MEMO at THE MEMO DESK by the printer.", "Every memo you crumple is this one. It flies exactly the same." }, action = "WARDROBE" }
	end
	Config.ITEM_ART_MODEL = Config.ITEM_ART_MODEL or {}
	Config.ITEM_ART_MODEL.TOSS_BALL_REVIEW = Config.ITEM_ART_MODEL.TOSS_BALL_REVIEW or { "PTP_Ball" }
	Config.ITEM_ART_MODEL.TOSS_BALL_GOLD = Config.ITEM_ART_MODEL.TOSS_BALL_GOLD or { "PTP_Ball" }
	-- the sounds: existing clips at low trims until she picks (the sound-feedback loop)
	if Config.UI_SOUNDS then
		Config.UI_SOUNDS.TOSS_THROW = Config.UI_SOUNDS.TOSS_THROW or { id = 9114409576, volume = 0.30, from = "PAPER (shuffling) as the crumple - ask her" }
		Config.UI_SOUNDS.TOSS_RIM = Config.UI_SOUNDS.TOSS_RIM or { id = 9114626660, volume = 0.30, from = "PSE: Golf Ball Impact On Concrete 1 as the wire rim - ask her" }
		Config.UI_SOUNDS.TOSS_IN = Config.UI_SOUNDS.TOSS_IN or { id = 9114409576, volume = 0.45, from = "PAPER (shuffling) as the memo landing in the bin - ask her" }
		Config.UI_SOUNDS.TOSS_FLOOR = Config.UI_SOUNDS.TOSS_FLOOR or { id = 9114409576, volume = 0.18, from = "PAPER (shuffling), quiet, as the floor - ask her" }
	end

	-- ASSET PACK (2026-10-24): her shop icons and rank emblems, uploaded to the
	-- group (assets/icons/robux, assets/icons/ranks; docs/ASSETPACK_2026-10-24.md).
	-- IMAGE ids (not the decal ids; assets/uploaded.json has both).
	-- Shop: ITEM_ART wins over the 3D photo (UI/ItemArt), so every Robux card,
	-- the bundle's contents tiles and the THIS WEEK card show the picture.
	-- PROD_SNACK, PROD_ROUND, PROD_BAND have no image yet: they keep their 3D
	-- photo / alias. Pending her review: all but FLOOR_BOSS, BELL, EXECUTIVE.
	Config.ROBUX_ART = {
		PASS_FLOOR_BOSS = "rbxassetid://126538657290888",      -- approved
		PROD_BELL = "rbxassetid://136946067724488",            -- approved
		BUNDLE_EXECUTIVE = "rbxassetid://74447555868882",      -- approved
		BUNDLE_SIGNING_BONUS = "rbxassetid://107387100251326", -- pending
		PASS_CHANT = "rbxassetid://79112955448374",            -- pending
		PASS_DESK_MOVES = "rbxassetid://73634707359384",       -- pending
		PASS_GOLD_FLEX = "rbxassetid://126770416423252",       -- pending
		PASS_LOADOUT = "rbxassetid://131604088893107",         -- pending
		PASS_WARDROBE = "rbxassetid://84939922167787",         -- pending (her _v2)
		PROD_RAIN = "rbxassetid://103944534125481",            -- pending (her _v2)
	}
	Config.ITEM_ART = Config.ITEM_ART or {}
	Config.ITEM_ART_ALIAS = Config.ITEM_ART_ALIAS or {}
	for sku, img in pairs(Config.ROBUX_ART) do
		Config.ITEM_ART[sku] = img
		Config.ITEM_ART_ALIAS[sku] = nil -- the alias is resolved BEFORE the image lookup
	end
	-- Ranks: the tie insignia, keyed by CAREER_RANKS id. Shown in the menu's
	-- career pill (MENU_V8.RANK_MEDALS), the CAREER badge's rank pill, the
	-- reward strip's corners and the worn nameplate's rank line.
	Config.RANK_EMBLEMS = {
		INTERN = "rbxassetid://91048180139584",
		ANALYST = "rbxassetid://89568842000107",
		ASSOCIATE = "rbxassetid://131415870399055",
		VP = "rbxassetid://130933414708020",
		DIRECTOR = "rbxassetid://73688656217881",
		MD = "rbxassetid://78081940184540",
		PARTNER = "rbxassetid://77157740690356",
	}
	-- the emblem for a rank id ("VP") or name ("Vice President"); "" = none
	function Config.rankEmblem(key: any): string
		if typeof(key) ~= "string" or key == "" then return "" end
		local id = key
		for _, r in ipairs(Config.CAREER_RANKS or {}) do
			if r.id == key or r.name == key or string.upper(r.name) == string.upper(key) then id = r.id end
		end
		local img = (Config.RANK_EMBLEMS or {})[id]
		return if typeof(img) == "string" then img else ""
	end
	if typeof(Config.MENU_V8) == "table" then
		Config.MENU_V8.RANK_MEDALS = Config.RANK_EMBLEMS
	end

	-- ── ROBUX IDS (2026-10-24) ─────────────────────────────────────────
	-- All 14 created on Open Cloud by tools/create_products.py --create, on
	-- sale at the OCT6 PRICES, after the owner said go (email, 2026-10-24).
	-- Here, not in Config.luau: PASS_DESK_MOVES, BUNDLE_EXECUTIVE, the three
	-- MoneyMoments products and PASS_COURSE are only added by ConfigLate.
	local ROBUX_IDS = {
		PASS_FLOOR_BOSS      = 2052365623,
		PASS_WARDROBE        = 2052839520,
		PASS_GOLD_FLEX       = 2053739616,
		BUNDLE_SIGNING_BONUS = 2052671540,
		PASS_COURSE          = 2055395476,
		PASS_CHANT           = 2052503528,
		PASS_LOADOUT         = 2052821584,
		PASS_DESK_MOVES      = 2053991582,
		BUNDLE_EXECUTIVE     = 2054051542,
		PROD_BAND            = 3721943599,
		PROD_RAIN            = 3721943612,
		PROD_ROUND           = 3721943619,
		PROD_BELL            = 3721943631,
		PROD_SNACK           = 3721943635,
	}
	for sku, id in pairs(ROBUX_IDS) do
		local row = Config.robuxBySku(sku)
		assert(row ~= nil, ("ROBUX IDS: %s is not in Config.ROBUX"):format(sku))
		row.id = id
	end
end
