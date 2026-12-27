# Placeholders: what is fake and what replaces it (2026-10-14)

A placeholder here means primitive Parts that stand in for a real model or accessory, or a picture/id that is still missing.
"Mesh first" means the code already loads the real Blender mesh from ServerStorage.PropLibrary. The Parts only show if that mesh is not in the place.

Not finished: the full sweep of Interactables, the event set pieces, and the 0-ids in Config ran out of time. The rows marked (grep) come from comments in the code and still need a line-by-line check.

## 1. Fixed tonight

| Id | Name | File:line | Was | Now |
|---|---|---|---|---|
| SLICKBACK | The Slickback | Wardrobe.luau:354 (note), ConfigLate.luau:2265 | 3 SmoothPlastic blocks floating over the head | Catalogue hair `Config.SLICKBACK_HAIR_ID = 88628972815271` (NpcFactory's long_slickback), loaded by the existing MARKET lane. If the load fails, nothing is worn and one warning is logged. Her own hair is put away while it is worn and put back when she takes it off (`stashHair`, Wardrobe.luau:1244). |
| SHADES | The Shades | Wardrobe.luau:342, `fitShades` :550 | 5 blocks (2 lenses, bridge, 2 arms) | On the body: the Blender wayfarer `SWF_Wayfarer` fitted to the head by shared/HeadFit, the same pair THE GLOW UP uses. The blocks stay only in the shop-card template. |

## 2. Real asset exists in the repo, needs wiring or a check in Studio

| Id | Name | File:line | Looks like now | Real asset |
|---|---|---|---|---|
| FERN, WATCH_TRAY, TROPHY, GOLD_KEYBOARD, DESK_BULL, SECOND_PHONE, OWN_HUMIDOR, OWN_ICE_BUCKET, AWARD_WALL, MODEL_YACHT, SUPERCAR, PUTTING_GREEN, SAFE | 13 desk / shelf / floor props | Wardrobe.luau:777-1000 | Parts copies (blocks and cylinders) | Mesh first: `WRD_<ID>`. Every one has an .fbx in assets/export. Check in Studio that all 13 are in PropLibrary. Any that are missing still show as Parts. |
| WATCH, THE_WATCH | Obnoxious Watch / The Watch | Wardrobe.luau:382 | Mesh first, else a block band and a block dial | WCH_ObnoxiousWatch / WCH_TheWatch .fbx |
| SUIT_NAVY, SUIT_CREAM, SUIT_VELVET, SUIT_LAME, SUIT_PYJAMAS, SUIT_VELOUR | The suits | Wardrobe.luau:689 | Body colours plus a block lapel and tie | `LAP_Lapels` and `TIE_Tie` meshes exist (StuntsFlex / SetPieces already use them). The proper fix is a real Shirt + Pants catalogue id per suit. |
| SUSPENDERS | The Suspenders | Wardrobe.luau:596 | 2 strap blocks + 2 clip blocks | Only a card model (`WRD_SUSPENDERS_DISPLAY`). The worn version needs a catalogue accessory id or a fitted mesh. |
| GROUP_LANYARD | Company Lanyard | Wardrobe.luau:729 | Strap blocks + a card block | Only a card model (`WRD_GROUP_LANYARD_DISPLAY`) |
| NAMEPLATE_GOLD / BRASS | Nameplates | Wardrobe.luau:618 | A plate block with the name on it | Only a card model (`WRD_NAMEPLATE_*_DISPLAY`). A block reads fine as a plate, so this is low priority. |
| BRICK_PHONE | The Brick Phone | Interactables.luau:1980 | **FIXED 10-15 (code only, not run):** the stale "no mesh exists" text is gone; BRK_BrickPhone is tried first (it is in PropLibrary), a MeshPart source works too, and a mesh without BRK_Shell keeps the mesh with the grip from its bounds. Parts only if no BRK_BrickPhone at all. | `BRK_BrickPhone` (in PropLibrary, 10-14) |
| MONEY_GUN / BIG_CHEQUE / CHAMPAGNE (cider) | Held tools | Interactables.luau:1497, :1943, :1704 | Parts, used only when the mesh is missing. **Money Gun FIXED 10-15 (code only, not run):** a MGN_MoneyGun without MGN_Grip / MGN_Muzzle keeps the mesh; grip and muzzle come from its bounds (placeholder proportions) instead of the 3-block Parts gun. | MGN_MoneyGun, CHQ_Cheque .fbx exist. (grep) |
| EZ crown | GG EZ emote | MechanicsEmotes.luau:139 | Gold block crown | `EZC_Crown.fbx` exists and the mesh path is at :159. (grep) |
| Firefighter helmet | Fire drill | OfficeDrills.luau:484 | Parts helmet + bands | `FIR_HelmetMesh` exists and HeadFit.helmet uses it. (grep) |
| Chimp suit | Chimp set piece | SetPieces.luau:1857 | Parts / cloned meshes | `CSU_ChimpSuit.fbx` exists (grep) |
| Leaving-do table + cake | Party set piece | SetPiecesParty.luau:329 | Box table, cylinder cake | `LVD_MeshTable` / `LVD_MeshCake` .fbx exist (grep) |
| Mango table | Office comedy | OfficeComedy.luau:979 | Parts table | `MNG_Table.fbx` exists (grep) |
| Bear | Office comedy | OfficeComedy.luau:531 | Parts bear | `GRR_Bear.fbx` exists (grep) |

## 3. Needs a new asset (from her, or from Blender)

| Id | Name | File:line | Looks like now | Needs |
|---|---|---|---|---|
| THE_ICE | The Ice | Wardrobe.luau:574 | 15 glass cubes + a cube pendant | A Blender chain, or a catalogue necklace id |
| SHADES card | The Shades (shop card) | Wardrobe.luau:342 | Block shades, unless `WRD_SHADES_DISPLAY` is in PropLibrary | Import WRD_SHADES_DISPLAY (the .fbx exists) |
| Ted 2 scene props | Office comedy | OfficeComedy.luau:18, :316 | Parts ("Blender TODO") | Blender (grep) |
| Meme set-piece prop | SetPiecesMemes | SetPiecesMemes.luau:389 | Parts, about 1.6 x 2.1 studs ("Blender TODO") | Blender (grep) |
| Stunt items | Confetti Cannon, Entourage, Lobster Lunch, PA Announcement and the rest | Config.luau:1711+ | Shop cards use drawn stand-ins, unless an ITEM_ART model exists | Item pictures per docs/notes/ASSETS_NEEDED.md §2 |
| Robux passes / products (13) | Floor Boss, Wardrobe, Gold Flex, Chant, Loadout, Desk Moves, Signing Bonus, Executive, Snack, Bell, Round, Rain, Band | Config PASSES/PRODUCTS | id 0 until she creates them (per ASSETS_NEEDED §3, not re-verified tonight) | Creator Dashboard id + icon |
| Badges (13) | Welcome ... Rank VP | Config BADGES | id 0 (per ASSETS_NEEDED §4, not re-verified) | Badge id + picture |
| Rank emblems (7) | RANK_INTERN ... RANK_PARTNER | UI | Drawn stand-in | Pictures |
| HOTBAR_ICONS | Hotbar | ConfigLate.luau (HOTBAR: 3D PICTURES ONLY) | Empty on purpose: 3D pictures only | Nothing. This is intended. |

Rule for every row: never upload or choose tobacco, alcohol, drug or weapon imagery.

## Added later on 10-14: props, tools and ids (the audit helpers' results)

How world props work: `Interactables:_findOrBuild` (Interactables.luau:635) uses the map's model, then PropLibrary / Props_Drinks, and only then builds from Parts. When it does, it tags the build `BSPlaceholder` and prints "PLACEHOLDER built from Parts". Next Studio session: count the `BSPlaceholder` tags in Play to see which ones players actually get.

**Parts only, no mesh is even tried (the true placeholders):**
| What | file:line | looks like | real mesh in repo? |
|---|---|---|---|
| Bought snack (giveSnack) | Interactables.luau:3524 | one coloured block | **FIXED 10-15 (code only, not run):** PropMesh skins the Handle with SNK_ChipsBag (crisps, pretzels, peanuts) or SNK_Bar (chocolate, mints, gum) via `boughtSnackModel` (:3507); a row's own `model` wins; the block is the fallback, Handle size unchanged |
| Newspaper (reading) | Interactables.luau:2533 | 2 slabs | no |
| Shredded document | Interactables.luau:3073 | 1 sheet | **FIXED 10-15 (code only, not run):** SNZ_PaperSheet skins the SHR_Document block (ref SNZ_PaperPage, as Bodies does) and fades as it feeds in; the white block is the fallback |
| Cider cork | Interactables.luau:3307 | 1 block (an effect) | no |
| Cash counter readout | Interact.client.luau:750 | screen block + stem (deliberate) | n/a |
| **Bell stand** | MoneyMoments.luau:439-517 | ~12 Parts | **no: needs Blender** |
| Second monitor (desk perk) | DeskPerks.luau:219 | 4 blocks | **FIXED 10-14 (code only, not run):** mesh first, CRT_Monitor scaled to the panel width (`monitorMesh`, DeskPerks.luau:216); the blocks are the fallback |
| Terrible Coffee mug (desk perk) | DeskPerks.luau:268 | cylinders | no |
| Gold balloon prank | Pranks.luau:657 | sphere + knot | no |
| Corner desk keyboard + phone | CornerDesk.luau:232 | 3 black blocks | **FIXED 10-14 (code only, not run):** `dress()` puts KBD_Keyboard / PHN_DeskPhone on (KIT, CornerDesk.luau:88), renamed FBD_MeshKeyboard / FBD_MeshPhone so Interactables does not take it for a phone; the blocks are the fallback |

**A mesh is tried first and Parts are only the fallback** (fine if the mesh is in PropLibrary; check in Studio): Money Gun, Chocolate Cigar, Big Cheque, Brick Phone (the stale "no mesh exists" text FIXED 10-15), basketball, free snacks, cash counter, toilet, hoop, streak board, shredder, vending machine, pen, coffee tray, VERA, energy drink, sneeze papers, corner desk. The **Celebration Cider bottle** has no fbx at all; it depends on her DRK_Bottle_* uploads.

**Ids that are 0 (need her Creator Dashboard):** all 13 Robux passes/products (Config.luau:1782-1820, ConfigLate.luau:1048-1069) and all 13 badges (ConfigLate.luau:915-939). No real ids exist anywhere in the repo. Rank emblems (7) and badge pictures have no image ids. UI_ICONS has no cash/lock/streak/quota/heat/bank/close icons (ASSETS_NEEDED §1).

## Checked in Studio, 10-14: what players actually see
PropLibrary in the saved place has **68 of the 69** meshes that "mesh first, Parts fallback" code tries; the only one missing is CHM_Champagne, and DRK_Bottle_1 is there, so the cider still gets a real bottle. **So every "mesh tried first" row above shows its real model.** Desk-prop displays (WRD_*: watch tray, gold keyboard, second phone, humidor, award wall, putting green, ...) are all in the library too.

**The real placeholders players see (Parts only, no mesh path), event props included:**
- Worn: the suits (lapel + tie blocks), The Ice, Suspenders, Company Lanyard, Brass/Gold Nameplates (Wardrobe), ~~the Entourage's sunglasses bars~~ (FIXED 10-14, code only, not run: HeadFit.shades, so SWF_Wayfarer, Stunts.luau:894), the Lobster Lunch waiter's box waistcoat + bow tie (Stunts.luau:1316), the Money Belt's tape (StuntsFlex.luau:1064), The Burn's firefighter coat (StuntsSpectacle.luau:286), the Trousers boxers (SetPieces.luau:3230).
- Props: the **bell stand** (MoneyMoments.luau:439), ~~the bought snack~~ (FIXED 10-15, code only, not run: SNK_* via PropMesh), ~~the shredded document~~ (FIXED 10-15, code only, not run: SNZ_PaperSheet), the newspaper, ~~the second monitor~~ and ~~the corner desk keyboard + phone~~ (FIXED 10-14, code only, not run), the Terrible Coffee mug, the gold balloon, the banana peel (SetPieces.luau:2089), ~~the Burn's cash stacks and loose notes~~ (FIXED 10-14, code only, not run: BNK_NoteStack, StuntsSpectacle.luau:190), the Course's table/board/stools (Stunts.luau:2762), JET_Post, the rental ribbons, the sprinkler head, the hazard tape, the GERALD plate, VERA's sign.
- **Quick wins (a real mesh is already in PropLibrary, only the code needs pointing at it):** ~~the bought snack → SNK_*, shredded document → SNZ_PaperSheet~~ (FIXED 10-15, code only, not run), ~~second monitor → CRT_Monitor, corner desk keyboard/phone → KBD_Keyboard / PHN_DeskPhone, Entourage shades → SWF_Wayfarer, Burn cash → BNK_NoteStack~~ (these four FIXED 10-14 in code, not yet run in Studio).
- **10-15 (code only, not run):** HeadFit.luau's header no longer says "Parts for now"; it says SWF_Wayfarer is used (HeadFit.shades) with Parts as the fallback.
