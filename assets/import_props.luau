--[[
	PASTE THIS INTO THE STUDIO COMMAND BAR, IN EDIT MODE, AFTER A 3D IMPORT.

	It is a tool, not game code. It lives in assets/ rather than src/ on
	purpose, so Rojo never syncs it into the place.

	WHAT IT DOES
	  1. finds the flat Model the 3D Importer dropped into Workspace
	  2. splits it into one Model per prop, by object-name prefix
	  3. anchors everything, kills collisions on the loose props
	  4. sets each Model's WorldPivot to its bottom-centre
	  5. colours every part from PropColors
	  6. puts the cash art on every cash face, and the certificate art on
	     every framed certificate, from Textures
	  7. parks the lot in ServerStorage.PropLibrary and deletes the husk

	It does NOT place anything in the world. Placement is a design decision
	per event — where the flamingo stands, where the boat sits — and belongs
	in SetPieces, not in an import script. PropLibrary holds clean templates
	to clone, which is what Batches 1-5 did.

	It is SAFE TO RE-RUN. Anything it is about to create in PropLibrary is
	removed first, so a second run replaces rather than duplicates.

	── THE FOUR TRAPS, ALL OF WHICH HAVE ALREADY COST THIS PROJECT TIME ──

	1. EDIT MODE ONLY. Anything created in the Server datamodel during a
	   playtest is discarded the moment play stops. This script refuses to run
	   anywhere but Edit.

	2. LEAVE PrimaryPart NIL. Model.WorldPivot is slaved to PrimaryPart when
	   one is set, and the imported MeshParts each carry a baked -90 deg X
	   rotation. Setting a PrimaryPart and calling PivotTo laid every prop on
	   its back the first time this was done by hand.

	3. require() CACHES BY MODULESCRIPT IDENTITY. If this Studio session has
	   already required an older PropColors — which it has, if anyone ran a
	   colour pass before Rojo synced the new one — the old table is what you
	   get, and the pass reports "0 coloured / N missed". Both modules are
	   CLONED before requiring, which gives a fresh identity and forces
	   re-evaluation.

	4. DELETE BEFORE IMPORTING. Re-importing on top of an existing set gives
	   you two of everything at the same coordinates, and the second one is
	   invisible until you move the first. This script removes the old
	   PropLibrary entries for the props it is importing, but it cannot clean
	   up copies you left lying in Workspace.
]]

local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- ── what to expect in the import ────────────────────────────────────
-- prefix -> the Model name it becomes. Extend this for future batches;
-- everything else here is generic.
local PROPS = {
	PEN_ = "PEN_Pen",          FSH_ = "FSH_Goldfish",
	SUN_ = "SUN_Sunglasses",   FLM_ = "FLM_Flamingo",
	RNG_ = "RNG_RingFloat",    BAL_ = "BAL_BeachBall",
	UMB_ = "UMB_Parasol",      LNG_ = "LNG_Lounger",
	COO_ = "COO_Cooler",       CHM_ = "CHM_Chimp",
	SOU_ = "SOU_Sousaphone",   SNR_ = "SNR_SnareDrum",
	TPT_ = "TPT_Trumpet",      CYM_ = "CYM_Cymbals",
	SHK_ = "SHK_Shako",        BOT_ = "BOT_FBIBoat",
	WIR_ = "WIR_CashTape",
	-- Batch 7, the second slate's props
	CON_ = "CON_Cone",         SGN_ = "SGN_OutOfOrder",
	MOP_ = "MOP_Mop",          WET_ = "WET_Sign",
	TRY_ = "TRY_CoffeeTray",   PIZ_ = "PIZ_PizzaBox",
	TIE_ = "TIE_Tie",
	-- Batch 8, the money gun and the nightlife / flex kit. Three of these
	-- share their first four characters with an older prop (SGN_OutOfOrder,
	-- WCH_WatchBox) or are shorter than four (DJ_), which is why the split
	-- below takes the LONGEST matching key rather than the first four chars.
	MGN_ = "MGN_MoneyGun",     SGN_Buy = "SGN_BuyBuyBuy",
	DJ_ = "DJ_Booth",          DSC_ = "DSC_DiscoBall",
	BTL_ = "BTL_Sparkler",     WCH_The = "WCH_TheWatch",
	CAR_ = "CAR_RentedSaloon",
	-- Batch 9 (2026-09-30): the owner's rental and the hype men's placard
	-- (Batch 10 rebuilt both under the same names and prefixes.)
	SUV_ = "SUV_Rental",       HSG_ = "HSG_HypeSign",
	-- Batch 11 (2026-10-01): the last four Parts placeholders
	CGR_ = "CGR_Cigar",        CHQ_ = "CHQ_Cheque",
	BRK_ = "BRK_BrickPhone",   BBH_Streak = "BBH_StreakBoard",
	-- Batch 12 (2026-10-04): the October build's Parts placeholders
	-- (asset 101305507484239, assets/blender/props/batch12.py)
	VER_ = "VER_Vera",         RCN_ = "RCN_Raccoon",
	GRR_Bear = "GRR_Bear",     SPH_ = "SPH_Phone",
	EZC_ = "EZC_Crown",        CUF_ = "CUF_Cuff",
	FLK_ = "FLK_Forklift",     MNG_Mango = "MNG_Mango",
	MNG_Knife = "MNG_Knife",   MNG_Table = "MNG_Table",
	SNK_ = "SNK_Can",          WOB_ = "WOB_WhiteOut",
	SHD_Rim = "SHD_Rim",       SHD_Bridge = "SHD_Bridge",
	BNK_ = "BNK_NoteStack",    SPK_ = "SPK_Pumpkin",
	TTS_ = "TTS_Easel",
	-- Batch 13 (2026-10-04, asset 81633293156405, batch13.py)
	GAL_ = "GAL_Frame",        PHO_Cam = "PHO_Camera",
	HRS_ = "HRS_Sticker",      FIR_Helmet = "FIR_HelmetMesh",
	-- Batch 14 (2026-10-05, asset 121339334142227, batch14.py + batch15.py)
	SNP_Cloud = "SNP_StormCloud", SNP_Plat = "SNP_Platform",
	RSS_ = "RSS_Sign",         LAP_ = "LAP_Lapels",
	PMP_ = "PMP_TickerBoard",  SWB_ = "SWB_Band",
	BRN_Aerial = "BRN_Aerial", BRN_Balcony = "BRN_Balcony",
	HRM_ = "HRM_Room",         LFT_ = "LFT_Car",
	PHO_Tri = "PHO_TripodLegs", GRR_Toner = "GRR_TonerBlob",
	SNZ_ = "SNZ_PaperSheet",   GHO_ = "GHO_Sheet",
	EDT_ = "EDT_Screen",       CSU_ = "CSU_ChimpSuit",
	-- Batch 16 (2026-10-05, asset 77204388447064, batch16.py): the corner
	-- desk, the leaving do, the old stunts, the Wardrobe desk cosmetics
	FBD_DK_ = "FBD_MeshDesk",  FBD_CH_ = "FBD_MeshChair",
	FBD_MN_ = "FBD_MeshMonitor", FBD_LP_ = "FBD_MeshLamp",
	LVD_TB_ = "LVD_MeshTable", LVD_CK_ = "LVD_MeshCake",
	LVD_BN_ = "LVD_MeshBanner", JET_M_ = "JET_MeshCabin",
	BAG_M_ = "BAG_MeshBag",    LUN_ = "LUN_Cloche",
	COV_M_ = "COV_MeshSheet",  COV_B_ = "COV_MeshBow",
	CRS_M_ = "CRS_MeshRingLight", DSL_ = "DSL_Camera",
	WRD_DESK_BULL_ = "WRD_DESK_BULL", WRD_TROPHY_ = "WRD_TROPHY",
	WRD_SUPERCAR_ = "WRD_SUPERCAR", WRD_MODEL_YACHT_ = "WRD_MODEL_YACHT",
	WRD_SAFE_ = "WRD_SAFE",    WRD_OWN_ICE_BUCKET_ = "WRD_OWN_ICE_BUCKET",
	WRD_FERN_ = "WRD_FERN",
	WRD_SUIT_DISPLAY_ZIP_ = "WRD_SUIT_DISPLAY_ZIP", WRD_SUIT_DISPLAY_ = "WRD_SUIT_DISPLAY", -- V8 suit card photos
	-- V8 batch 2 (wrd_cosmetics2.py): desk props + card display models + snacks
	WRD_PUTTING_GREEN_ = "WRD_PUTTING_GREEN", WRD_GOLD_KEYBOARD_ = "WRD_GOLD_KEYBOARD",
	WRD_OWN_HUMIDOR_ = "WRD_OWN_HUMIDOR", WRD_SECOND_PHONE_ = "WRD_SECOND_PHONE",
	WRD_WATCH_TRAY_ = "WRD_WATCH_TRAY", WRD_AWARD_WALL_ = "WRD_AWARD_WALL",
	WRD_SHADES_DISPLAY_ = "WRD_SHADES_DISPLAY", WRD_WATCH_DISPLAY_ = "WRD_WATCH_DISPLAY",
	WRD_SUSPENDERS_DISPLAY_ = "WRD_SUSPENDERS_DISPLAY", WRD_SLICKBACK_DISPLAY_ = "WRD_SLICKBACK_DISPLAY",
	WRD_NAMEPLATE_GOLD_DISPLAY_ = "WRD_NAMEPLATE_GOLD_DISPLAY", WRD_NAMEPLATE_BRASS_DISPLAY_ = "WRD_NAMEPLATE_BRASS_DISPLAY",
	WRD_GROUP_LANYARD_DISPLAY_ = "WRD_GROUP_LANYARD_DISPLAY",
	SNK_ChipsBag = "SNK_ChipsBag", SNK_Bar = "SNK_Bar",
	-- OCT6 F3a (2026-10-06, asset 135157710799941, batch_oct6_f3a.py): the
	-- angular wayfarer shades (HeadFit.shades fits each piece on its own)
	SWF_ = "SWF_Wayfarer",
	-- 2026-10-10 (watches.py): both worn watches rebuilt to fit a measured
	-- wrist (Wardrobe.fitWrist), and their card photos. WCH_The* replaces
	-- the batch-8 mesh. Ids: Obnoxious 103248077067954, The Watch
	-- 109824656738172, WRD_WATCH_DISPLAY 122979827515903,
	-- WRD_THE_WATCH_DISPLAY 124605236144028
	WCH_Obn = "WCH_ObnoxiousWatch",
	WRD_THE_WATCH_DISPLAY_ = "WRD_THE_WATCH_DISPLAY",
	-- 2026-10-10 (card_art.py): shop-card photo models for the stunts and
	-- Robux rows the card-art audit found blank or unreadable; one FBX each,
	-- loaded into _BrokeStreet_CardArt
	ART_CONFETTI_CANNON_ = "ART_CONFETTI_CANNON",
	ART_PA_ANNOUNCEMENT_ = "ART_PA_ANNOUNCEMENT",
	ART_GLOW_UP_ = "ART_GLOW_UP",
	ART_THE_BURN_ = "ART_THE_BURN",
	ART_SNAP_ = "ART_SNAP",
	ART_THE_PUMP_ = "ART_THE_PUMP",
	ART_THE_EDIT_ = "ART_THE_EDIT",
	ART_FOLLOWERS_ = "ART_FOLLOWERS",
	ART_MONEY_PILE_ = "ART_MONEY_PILE",
	ART_PASS_CHANT_ = "ART_PASS_CHANT",
	ART_PASS_DESK_MOVES_ = "ART_PASS_DESK_MOVES",
	ART_PROD_BELL_ = "ART_PROD_BELL",
	ART_LOBSTER_LUNCH_ = "ART_LOBSTER_LUNCH",
	-- Batch 17 (2026-10-16, asset 101159520751912, batch17.py): the worn
	-- placeholders (suits, suspenders, lanyard, nameplate, THE ICE) and the
	-- bell stand, the coffee mug, the balloon, the banana peel.
	-- docs/notes/BLENDER_BATCH_2026-10-16.md. "SUT_Zip" must out-match "SUT_" and
	-- "BLS_Bell" "BLS_" (the split takes the LONGEST matching key).
	SUT_Zip = "SUT_ZipFront",  SUT_ = "SUT_SuitFront",
	SPD_ = "SPD_Suspenders",   LAN_ = "LAN_Lanyard",
	NPL_ = "NPL_Nameplate",    ICE_ = "ICE_Chain",
	BLS_Bell = "BLS_Bell",     BLS_ = "BLS_Stand",
	TCM_ = "TCM_Mug",          BLN_ = "BLN_Balloon",
	PEL_ = "PEL_Peel",
	-- Batch 18 (2026-10-16, asset 77801111414593, golf_course.py): THE BACK
	-- NINE, the mini golf course. docs/notes/MINIGOLF_MODELS_2026-10-16.md. Every
	-- GLF_ key is longer than any shorter GLF_ key it could be mistaken for,
	-- and the split takes the LONGEST matching key ("GLF_RailSlot" is the
	-- chair rail, "GLF_RailStraight"/"GLF_RailCap"/"GLF_RailScrews" the rail).
	GLF_WM_ = "GLF_Windmill",  PTR_ = "GLF_Putter",
	GLF_Ball = "GLF_Ball",     GLF_Cup = "GLF_Cup",
	GLF_Flag = "GLF_Flag",
	GLF_RailStraight = "GLF_RailStraight", GLF_RailCap = "GLF_RailStraight",
	GLF_RailScrews = "GLF_RailStraight",
	GLF_RailPost = "GLF_RailPost", GLF_RailBend = "GLF_RailBend45",
	GLF_TeeMat = "GLF_TeeMat", GLF_Plaque = "GLF_TeePlaque",
	GLF_Ramp = "GLF_Ramp",     GLF_Pit = "GLF_ShredPit",
	GLF_Loop = "GLF_Loop",     GLF_Funnel = "GLF_Funnel",
	GLF_LF_ = "GLF_LiftFront", GLF_RailSlot = "GLF_ChairRail",
	GLF_HR = "GLF_ChairRail",  GLF_Rack = "GLF_ProShop",
	GLF_Board = "GLF_Board",   GLF_Return = "GLF_BallReturn",
	-- Batch 19 (2026-10-17, asset 130269878483064, batch19.py): the last
	-- visible placeholders, docs/notes/BLENDER_BATCH19_2026-10-17.md. The bundle
	-- also carries the right-handed GLF_Putter (PTR_, above), which replaces
	-- the batch 18 one. "MBT_BandSq" must out-match "MBT_Band"; "CRS_T_" /
	-- "CRS_B_" / "CRS_S_", "JET_P_" and "COV_R_" sit beside batch 16's
	-- "CRS_M_", "JET_M_" and "COV_M_"/"COV_B_".
	WST_ = "WST_Waistcoat",    MBT_BandSq = "MBT_BandSq",
	MBT_Band = "MBT_Band",     NWP_ = "NWP_Newspaper",
	CRS_T_ = "CRS_MeshTable",  CRS_B_ = "CRS_MeshBoard",
	CRS_S_ = "CRS_MeshStool",  JET_P_ = "JET_MeshPost",
	COV_R_ = "COV_MeshRibbon", SPR_M_ = "SPR_MeshHead",
	HZT_ = "HZT_Tape",         GNP_ = "GNP_Nameplate",
	SDC_ = "SDC_Cap",
	-- World batch (2026-10-21, asset 109012018410377, world21.py): the street
	-- under the office windows (CityView.client builds it from
	-- ReplicatedStorage.BS_CityKit, which CityKit.server copies from here)
	-- and the bathroom gags (Services/BathroomGags). docs/notes/WORLD_2026-10-21.md
	CTY_SDN_ = "CTY_Sedan",    CTY_CAB_ = "CTY_Cab",
	CTY_VAN_ = "CTY_Van",      CTY_BUS_ = "CTY_Bus",
	CTY_LMP_ = "CTY_Streetlight", CTY_TRE_ = "CTY_Tree",
	CTY_SHP_ = "CTY_Storefront", CTY_DSH_ = "CTY_RoadDash",
	CTY_ZEB_ = "CTY_Crosswalk", CTY_WTR_ = "CTY_WaterTower",
	CTY_BBD_ = "CTY_Billboard", CTY_FTN_ = "CTY_Fountain",
	BGG_DOR_ = "BGG_ExecDoor", BGG_DRY_ = "BGG_Dryer",
	BGG_TRM_ = "BGG_Terminal", BGG_SOP_ = "BGG_Soap",
	-- PAPER TOSS (2026-10-22, asset 94333259308035, papertoss22.py): the
	-- wastebasket, the crumpled memo and the memo stack (Services/PaperToss;
	-- each has a Parts fallback). docs/notes/PAPER_TOSS_2026-10-22.md
	PTB_ = "PTB_Bin",          PTP_ = "PTP_Ball",
	PTM_ = "PTM_Memos",
}

--[[
	Where each Model's WorldPivot goes. Default (not listed) is the
	BOTTOM-CENTRE of the bounding box, which is right for anything that
	stands on the floor or a desk. The exceptions are props whose natural
	attachment point is not their underside:
	    "top"          top-centre: a thing that HANGS (the disco ball's
	                   chain top goes against the ceiling, y = 12)
	    "<part name>"  that part's Position, which for an imported MeshPart
	                   is the centre of its own bounds (the watch: the centre
	                   of the bracelet loop, i.e. the wrist)
	Orientation is always axis-aligned, so trap 2 still cannot bite.
]]
local PIVOTS = {
	DSC_DiscoBall = "top",
	WCH_TheWatch = "WCH_TheBracelet",
	WCH_ObnoxiousWatch = "WCH_ObnBracelet",
	-- Batch 17: each pivots on its reference part (the code passes the same
	-- part as PropMesh's `ref`, so the pivot is only for anyone using GetPivot)
	SUT_SuitFront = "SUT_Shirt", SUT_ZipFront = "SUT_ZipBody",
	LAN_Lanyard = "LAN_Card", NPL_Nameplate = "NPL_Face", ICE_Chain = "ICE_Pendant",
	BLS_Stand = "BLS_Plinth", BLS_Bell = "BLS_BellPin", TCM_Mug = "TCM_Body",
	BLN_Balloon = "BLN_Body", PEL_Peel = "PEL_Hub",
	-- Batch 18 (golf): each pivot is the model's authoring origin
	-- (docs/notes/MINIGOLF_MODELS_2026-10-16.md §1). "<part>@bottom" / "<part>@top"
	-- = that part's bottom / top centre; a Vector3 = an offset from the
	-- default bottom-centre of the whole model.
	GLF_Windmill = "GLF_WM_Base@bottom", GLF_Putter = "PTR_Hand", GLF_Ball = "GLF_BallBody",
	GLF_Cup = "GLF_CupCollar@top", GLF_Flag = "GLF_FlagPole@bottom",
	GLF_RailBend45 = Vector3.new(-0.2185, 0, 0.447), GLF_TeePlaque = "GLF_PlaqueStake@bottom",
	GLF_Ramp = Vector3.new(0, 0, 0.659), GLF_ShredPit = "GLF_PitTray@top",
	GLF_Loop = "GLF_LoopStand@bottom", GLF_Funnel = Vector3.new(0, 0, -0.6475),
	GLF_ChairRail = "GLF_RailSlot@bottom", GLF_ProShop = Vector3.new(-0.0415, 0, -0.0115),
	-- Batch 19: each pivots on its reference part (the code passes the same
	-- part as PropMesh's `ref`); the ribbon on its authoring origin (the
	-- unit cover's floor centre: the band stops 0.03 above it); the
	-- sprinkler on the ceiling point (the escutcheon's top)
	WST_Waistcoat = "WST_Vest", MBT_Band = "MBT_Band", MBT_BandSq = "MBT_BandSq",
	NWP_Newspaper = "NWP_Sheet", CRS_MeshTable = "CRS_T_Top", CRS_MeshBoard = "CRS_B_Face",
	CRS_MeshStool = "CRS_S_Seat", JET_MeshPost = "JET_P_Body", COV_MeshRibbon = Vector3.new(0, -0.03, 0),
	SPR_MeshHead = "SPR_M_Plate@top", HZT_Tape = "HZT_Band", GNP_Nameplate = "GNP_Face", SDC_Cap = "SDC_Cap",
	-- World batch (2026-10-21): each pivots on its reference part (the code
	-- re-pivots every copy on the same part, so this is only for GetPivot)
	CTY_Sedan = "CTY_SDN_Body", CTY_Cab = "CTY_CAB_Body", CTY_Van = "CTY_VAN_Body", CTY_Bus = "CTY_BUS_Body",
	CTY_Streetlight = "CTY_LMP_Pole", CTY_Tree = "CTY_TRE_Pit", CTY_Storefront = "CTY_SHP_Stone",
	CTY_RoadDash = "CTY_DSH_Paint", CTY_Crosswalk = "CTY_ZEB_Paint", CTY_WaterTower = "CTY_WTR_Tank",
	CTY_Billboard = "CTY_BBD_Face", CTY_Fountain = "CTY_FTN_Stone",
	BGG_ExecDoor = "BGG_DOR_Frame", BGG_Dryer = "BGG_DRY_Plate", BGG_Terminal = "BGG_TRM_Screen", BGG_Soap = "BGG_SOP_Body",
}

-- longest key first, so "SGN_Buy" wins over "SGN_" and "WCH_The" is never
-- mistaken for the watch box
local PREFIXES = {}
for k in pairs(PROPS) do
	table.insert(PREFIXES, k)
end
table.sort(PREFIXES, function(a, b)
	return #a > #b
end)
local function claim(partName: string): string?
	for _, k in ipairs(PREFIXES) do
		if partName:sub(1, #k) == k then
			return PROPS[k]
		end
	end
	return nil
end

-- The importer names the Model after the FBX. It also happily appends a
-- number if one is already there, so match on a prefix rather than equality.
--[[
	The importer names the Model after the FBX. Set this to whichever bundle
	you just imported:
	    _BrokeStreet_EventProps   Batch 6, the 17 event props
	    _BrokeStreet_EventKit     Batch 7, the second slate's 7 props
	    _BrokeStreet_Batch8       Batch 8, money gun + nightlife / flex kit
	                              (assets/export/Batch8/_BrokeStreet_Batch8.fbx)
	    _BrokeStreet_Batch12      Batch 12: no Import 3D click needed —
	                              local m = game:GetService("InsertService")
	                                  :LoadAsset(101305507484239)
	                              m.Name = "_BrokeStreet_Batch12"
	                              m.Parent = workspace
	                              then run this. (The game finds each
	                              prop's frame from a reference part; see
	                              shared/PropMesh.luau.)
	Matched as a PREFIX, because Studio appends a number when a model of that
	name is already there.
]]
local IMPORT_NAME = "_BrokeStreet_Batch12"
-- 2026-10-05: every bundle named here that is in Workspace is split in one
-- run (batch 12 = 101305507484239, 13 = 81633293156405, 14 = 121339334142227,
-- 16 = 77204388447064)
-- OCT6 F3b: BatchF3b = 130012012804448 (the new raccoon + the easel with
-- the right lean; both replace their batch-12 templates)
local IMPORT_NAMES = { IMPORT_NAME, "_BrokeStreet_Batch13", "_BrokeStreet_Batch14", "_BrokeStreet_Batch16",
	"_BrokeStreet_BatchF3b",
	-- OCT6 F3a: BatchOct6F3a = 135157710799941 (THE GLOW UP's wayfarers)
	"_BrokeStreet_BatchOct6F3a",
	-- V8 (2026-10-09): the rebuilt Wardrobe cosmetics + suit displays, one FBX
	-- each (wrd_cosmetics.py), loaded into one model
	"_BrokeStreet_V8Props",
	-- 2026-10-10: the four watch FBX (watches.py), loaded into one model
	"_BrokeStreet_Watches",
	-- 2026-10-10: the 14 card-art FBX (card_art.py)
	"_BrokeStreet_CardArt",
	-- 2026-10-16: Blender batch 17 = 101159520751912 (one bundle; LoadAsset it
	-- and name the model _BrokeStreet_Batch17)
	"_BrokeStreet_Batch17",
	-- 2026-10-16: Blender batch 18, THE BACK NINE = 77801111414593 (LoadAsset
	-- it and name the model _BrokeStreet_Golf)
	"_BrokeStreet_Golf",
	-- 2026-10-17: Blender batch 19 = 130269878483064 (LoadAsset it and name
	-- the model _BrokeStreet_Batch19; it re-splits GLF_Putter too)
	"_BrokeStreet_Batch19",
	-- 2026-10-21: the world batch = 109012018410377 (LoadAsset it and name the
	-- model _BrokeStreet_World21): 12 CTY_ street models + 4 BGG_ bathroom props
	"_BrokeStreet_World21",
	-- PAPER TOSS (2026-10-23): the paper toss bundle = 94333259308035 (LoadAsset
	-- it; its model is already named _BrokeStreet_Toss22): PTB_ / PTP_ / PTM_.
	-- The 10-22 lane added the prefixes but not this name, so the split refused.
	"_BrokeStreet_Toss22" }

-- ── guards ──────────────────────────────────────────────────────────
assert(not RunService:IsRunning(),
	"Run this in EDIT mode. Anything built during a playtest is discarded "
	.. "when you stop.")

local sources = {}
for _, d in ipairs(workspace:GetChildren()) do
	for _, nm in ipairs(IMPORT_NAMES) do
		if d:IsA("Model") and d.Name:sub(1, #nm) == nm then
			table.insert(sources, d)
			break
		end
	end
end
local source = sources[1]
assert(source, "Could not find a Model named " .. IMPORT_NAME .. "* in "
	.. "Workspace. Import the matching bundle first (Home > Import 3D), "
	.. "e.g. assets/export/Batch8/_BrokeStreet_Batch8.fbx.")

local library = ServerStorage:FindFirstChild("PropLibrary")
if not library then
	library = Instance.new("Folder")
	library.Name = "PropLibrary"
	library.Parent = ServerStorage
end

-- ── fresh copies of the two data modules (trap 3) ───────────────────
local function freshRequire(name)
	local original = ReplicatedStorage:WaitForChild("Shared"):FindFirstChild(name)
	assert(original, "ReplicatedStorage.Shared." .. name .. " is missing. "
		.. "Is Rojo connected and synced?")
	local copy = original:Clone()
	copy.Parent = ReplicatedStorage
	local ok, result = pcall(require, copy)
	copy:Destroy()
	assert(ok, "require(" .. name .. ") failed: " .. tostring(result))
	return result
end

local PropColors = freshRequire("PropColors")
local Textures = freshRequire("Textures")

-- ── split by prefix ─────────────────────────────────────────────────
local buckets, orphans = {}, {}
local all = {}
for _, src in ipairs(sources) do
	for _, d in ipairs(src:GetDescendants()) do table.insert(all, d) end
end
for _, d in ipairs(all) do
	if d:IsA("BasePart") then
		local name = claim(d.Name)
		if name then
			buckets[name] = buckets[name] or {}
			table.insert(buckets[name], d)
		else
			table.insert(orphans, d.Name)
		end
	end
end

local made, parts = {}, 0
for name, list in pairs(buckets) do
	local old = library:FindFirstChild(name)
	if old then
		old:Destroy()
	end

	local model = Instance.new("Model")
	model.Name = name

	local minV, maxV
	for _, p in ipairs(list) do
		p.Anchored = true
		p.CanCollide = false   -- templates; SetPieces decides per scene
		p.CanQuery = false
		p.CanTouch = false
		p.Parent = model
		-- The WORLD extent of the part. Every imported MeshPart carries the
		-- baked -90 deg X rotation (trap 2), so its Size is in Blender's Z-up
		-- axes: Size.Y is the prop's DEPTH and Size.Z its HEIGHT. Using Size
		-- straight on world axes (as this did until Batch 8) put the
		-- "bottom" of a 4.3-stud placard stick 2.1 studs off the floor.
		local c, h = p.Position, p.Size * 0.5
		local cf = p.CFrame
		local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
		local ext = Vector3.new(
			math.abs(r.X) * h.X + math.abs(u.X) * h.Y + math.abs(l.X) * h.Z,
			math.abs(r.Y) * h.X + math.abs(u.Y) * h.Y + math.abs(l.Y) * h.Z,
			math.abs(r.Z) * h.X + math.abs(u.Z) * h.Y + math.abs(l.Z) * h.Z)
		local lo, hi = c - ext, c + ext
		minV = minV and Vector3.new(math.min(minV.X, lo.X), math.min(minV.Y, lo.Y),
			math.min(minV.Z, lo.Z)) or lo
		maxV = maxV and Vector3.new(math.max(maxV.X, hi.X), math.max(maxV.Y, hi.Y),
			math.max(maxV.Z, hi.Z)) or hi
		parts += 1
	end

	-- trap 2: PrimaryPart stays nil, WorldPivot set explicitly to the
	-- bottom-centre so PivotTo() is a pure move.
	model.PrimaryPart = nil
	local rule = PIVOTS[name]
	local pivotAt = Vector3.new((minV.X + maxV.X) / 2, minV.Y, (minV.Z + maxV.Z) / 2)
	if rule == "top" then
		pivotAt = Vector3.new(pivotAt.X, maxV.Y, pivotAt.Z)
	elseif typeof(rule) == "Vector3" then
		pivotAt += rule
	elseif rule then
		local partName, edge = string.match(rule, "^(.-)@(%a+)$")
		partName = partName or rule
		local anchor = model:FindFirstChild(partName)
		if anchor and anchor:IsA("BasePart") then
			pivotAt = anchor.Position
			if edge then
				-- the part's world half-height (its CFrame carries the baked
				-- -90 deg X rotation, trap 2)
				local cf, h = anchor.CFrame, anchor.Size * 0.5
				local hy = math.abs(cf.RightVector.Y) * h.X + math.abs(cf.UpVector.Y) * h.Y
					+ math.abs(cf.LookVector.Y) * h.Z
				pivotAt += Vector3.new(0, if edge == "top" then hy else -hy, 0)
			end
		else
			warn("  PIVOT: " .. name .. " has no part " .. partName .. "; left at bottom-centre")
		end
	end
	model.WorldPivot = CFrame.new(pivotAt)
	model.Parent = library
	table.insert(made, string.format("%s (%d parts, %.1f x %.1f x %.1f)",
		name, #list, maxV.X - minV.X, maxV.Y - minV.Y, maxV.Z - minV.Z))
end

-- ── dress ───────────────────────────────────────────────────────────
local coloured, missed = PropColors.apply(library)
local dressed = Textures.applyCash(library)
local certs = Textures.applyCertificates(library)

-- ── tidy ────────────────────────────────────────────────────────────
for _, src in ipairs(sources) do
	local left = 0
	for _, d in ipairs(src:GetDescendants()) do
		if d:IsA("BasePart") then left += 1 end
	end
	if left == 0 then src:Destroy() end
end

table.sort(made)
print("── IMPORT ──────────────────────────────────────────────")
for _, line in ipairs(made) do
	print("  " .. line)
end
print(string.format("  %d props, %d parts", #made, parts))
print(string.format("  coloured %d, MISSED %d", coloured, missed))
print(string.format("  cash faces dressed %d", dressed))
print(string.format("  certificates dressed %d", certs))
if #orphans > 0 then
	local uniq, list = {}, {}
	for _, n in ipairs(orphans) do
		if not uniq[n] then
			uniq[n] = true
			table.insert(list, n)
		end
	end
	table.sort(list)
	warn("  UNCLAIMED (no prefix in PROPS): " .. table.concat(list, ", "))
end
if missed > 0 then
	warn("  " .. missed .. " parts had no colour. Regenerate PropColors "
		.. "(python assets/propcolors.py) and make sure Rojo has synced.")
end
print("────────────────────────────────────────────────────────")
