# STONK STREET — the owner's outfits (OCT6 F6)

Every catalog id the owner supplied on 2026-10-06, checked against Roblox's
public web APIs on 2026-10-06 (no Studio):
`economy.roblox.com/v2/assets/<id>/details` (name, AssetTypeId, creator, on sale)
and `catalog.roblox.com/v1/bundles/<id>/details` (bundle items). Thumbnails
were looked at for each item.

All ids live in **`Config.OUTFITS`** (end of `src/shared/ConfigLate.luau`).
Swap an id there; the `Config.NPC_LOOK` entries are built from it.
Lune check: `lune run tools/outfits_check.luau`. Studio suite: `Dev/Tests/Outfits.luau`.

Asset type numbers: 8 Hat · 11 classic Shirt · 12 classic Pants · 41 Hair ·
44 Shoulder · 45 Front · 46 Back · 47 Waist · 65 layered Shirt · 66 layered
Pants · 67 layered Jacket · 79 Dynamic head. Everything below is on sale.

## Wired

| Id | Verified name (creator) | Type | The owner said | Where it is used |
|---|---|---|---|---|
| 122897770780809 | Black Police Hat (Shadow Revenants) | 8 Hat | head acc | `SET_Officer` (THE CUFFS, the NOISE COPS pair). Replaces the Parts cap |
| 129735699670242 | South Korean police vest 1.0 (1UYUl) | 45 Front | front acc | `SET_Officer`. Replaces the Parts chest badge (the vest has one) |
| 16311871726 | Police shirt | 11 Shirt | classic shirt | `SET_Officer` |
| 4944607821 | Police Pants (Clay's Country Clothing) | 12 Pants | classic pants | `SET_Officer` |
| 78731897442387 | Firefighter Fire Protection Suit Uniform (Layered Clothing UGC) | 67 Jacket (full suit) | bodysuit | `FIR_Firefighter` (FIRE DRILL, THE BURN). No helmet in it, so the HeadFit helmet stays; the Parts reflective bands are dropped when the suit is on |
| 78763821673645 | Teddy Bear (Jo.) | **body-parts bundle** | full-body costume | `NPC_TeddyBear` = GRR MONDAYS' photographer. Parts: head 72721313288792, torso 110189624120634, L arm 119254605054334, R arm 134240098862950, L leg 138085376336864, R leg 106291868995616. Phone in the right hand |
| 12632572946 | Yellow Hazmat Science Suit (Protopoly) | 67 Jacket | bodysuit | `NPC_Hazmat` (face: the "serious" dynamic head) — the hazmat crew |
| 11698958726 | Red Space Hazmat Suit (Protopoly) | 67 Jacket | bodysuit | `NPC_Hazmat_2` (face: "annoyed") — the hazmat crew |
| 11941741105 | Orange Giant Dinosaur Inflatable Suit Dino (Protopoly) | 67 Jacket | blow-up dinosaur | costume `DINO` — CASUAL FRIDAY pool |
| 12306775481 | Normal Test Dummy Suit (Protopoly) | 65 layered Shirt | crash-test suit | costume `CRASH_DUMMY` — CASUAL FRIDAY pool |
| 17659261740109 | fat cartoon (Barb Studio) | **body-parts bundle** | fat Cartman-style | costume `FAT_CARTOON` (its head + 5 limbs) — CASUAL FRIDAY pool |
| 41371572578363 | Little Kitten (XAO UGC) | **body-parts bundle** | little kitten | costume `KITTEN` — CASUAL FRIDAY pool |
| 6045808799025 | spider jumping (BarbSnazer) | **body-parts bundle** | full-body spider | costume `SPIDER` — CASUAL FRIDAY pool |
| 175363092789834 | Brick Skeleton [Recolorable] (Tilted Tree Studios) | **body-parts bundle** | brick skeleton | costume `SKELETON` — CASUAL FRIDAY pool |
| 127788745429250 | Batman Head (Brісk) | 8 Hat | bat-hero head | costume `BAT_HERO` — CASUAL FRIDAY pool |
| 11057744650 | Batman Shirt (AnimePanda) | 11 Shirt | bat-hero shirt | costume `BAT_HERO` |
| **11057778886** | Batman Pants (AnimePanda) | 12 Pants | — | costume `BAT_HERO` (see "did not match") |
| 16092670534 | black and white pajamas (Tq's Qt's) | 12 Pants | pyjama pants | costume `PYJAMAS` — new prank THE PYJAMAS (quiet colour row `PRANK_PYJAMAS`) |
| 77801570678203 | Tung Tung Sahur God Cape (rubencantswim) | 46 Back | TTT golden cape | costume `GOLD_CAPE` — THE GLOW UP, on for the stunt, off with it |
| 222352108593375 | 🐛 Worm Animation Pack (Juno's Animations) | animation bundle | worm | `INT_Worm`: idle 78488419976707, walk 139084919449716, run 132205783157536 |
| 54114110658153 | 🤸 Handstand Animation Pack (Parwaz UGC) | animation bundle | handstand | `INT_Handstand`: idle 119718678619654, walk 120779828540112, run 74743923335305 |
| 187220161497039 | 🐾 Furry Animal Frolic (Tail Wag) (BUCKBARK) | animation bundle | furry animal frolic | `INT_Frolic`: idle 78600194872183, walk 84897656536327, run 111979474495160 |
| 145077181619782 | Furry Animation Pack (VM Animation Packs) | animation bundle | furry | `INT_Furry`: idle 122017321744523, walk 124732270095091, run 78822241982559 |

The animation ids are the packs' catalog animation assets. NpcFactory puts
them on the intern's HumanoidDescription and reads the playable AnimationIds
out of the built rig's Animate script (fallback: InsertService) into
WalkAnim / IdleAnim / RunAnim; SetPieces' walker plays them. Whether another
creator's pack animation plays on an NPC in this experience must be measured
in Studio (`Outfits/rigs` loads each walk and waits for Length > 0). If it is
blocked, `AnimResolved`/the load fails, the pack is skipped, and
`Config.OUTFITS.AMBIENT.ENABLED = false` parks the beat.

## Did not match what the owner described

- **110776939170691** (given as the bat-hero pants) is **"💥Poop Stained
  Hearts💥"** (CRINGE Co., 66 layered Pants) — it is the POOP_UNDIES item the
  game already uses. Used instead: **11057778886 "Batman Pants"**, the match
  the Batman Shirt's own description links to.
- **78763821673645 Teddy Bear, 17659261740109 fat cartoon, 41371572578363
  Little Kitten, 6045808799025 spider jumping, 175363092789834 Brick
  Skeleton** are **body-part bundles** (a dynamic head + five limbs), not
  bodysuits/accessories. Wired as body swaps (the description's Head/Torso/
  arms/legs); the restore puts the player's own body back.
- **77801570678203** "TTT golden cape" is the "Tung Tung Sahur God Cape" —
  the same meme, as described; fine.

## Checked and NOT wired (`Config.OUTFITS.HELD`)

| Id | Verified name | Why not |
|---|---|---|
| 114110200543520 | Caesars Pizza Box (Double P ENT.) | Lead's decision: a real brand, and not a fit for the game |

## Where each thing happens

- **THE CUFFS / the NOISE COPS pair**: `SET_Officer` (NpcFactory cast row,
  `KITS.copKit` keeps the belt and cuffs). **`COP_Officer` (the R6 arrest
  cop) is untouched — and the Heat patrol clones COP_Officer too**
  (ArrestStaging `_spawnOfficer`), so the patrol is not in the new uniform.
  The SEC agent stays in his suit: a police uniform is the wrong costume for
  the SEC.
- **FIRE DRILL / THE BURN**: `FIR_Firefighter` (OfficeDrills `SPECS`,
  `_dressFirefighter`).
- **GRR MONDAYS**: OfficeComedy `buildTeddy` clones `NPC_TeddyBear`; the old
  Blender/Parts bear is the fallback.
- **The hazmat crew** (no banner): `Services/OfficeOutfits.luau`
  `hazmatCrew` — after GRR MONDAYS' printer (once the bear has gone) and,
  `SNEEZE_CHANCE` of the time, after THE SNEEZE's desk flip (Bodies).
- **The ambient intern** (no banner): `OfficeOutfits.ambientIntern` — at most
  once a trading day (`AMBIENT.CHANCE`), asked of the EventDirector as an
  ambient kind `AMBIENT_INTERN` that spends a SOFT slot.
- **Costumes on players**: NpcFactory kinds `DINO CRASH_DUMMY FAT_CARTOON
  KITTEN SPIDER SKELETON BAT_HERO PYJAMAS GOLD_CAPE`,
  applied through Pranks' stack (restored exactly, newest first, all off at
  the bell). CASUAL FRIDAY's pool: `Config.PRANKS.CASUAL_KINDS`.
- **Dev panel**: PLAYTEST tab section "9 · OUTFITS"; PRANKS · THE OWNER'S
  OUTFITS (each costume on you); SCENES · THE HAZMAT CREW,
  JUST THERE.

## OCT6 OWNER: the five new items (2026-10-06)

Checked on the economy API (AssetTypeId). Ids: `Config.OUTFITS.NEW_ITEMS`
(ConfigLate, block "OCT6 OWNER: the five new items"). Her words: "anything you
deem good, people can get fake injured too... think of ideas and do them".

| Id | Verified name | Type | Where it is used |
|---|---|---|---|
| 112255513946974 | Arm Cast By AllStar | 65 layered Shirt | costume `ARM_CAST` (order 12, over a jacket). **The fake injury**: after a BIG or DRAG liquidation, once the player is back up, they wear it till the bell. `Services/Bodies.luau` `_injure` -> `Pranks.live:wear(plr, "ARM_CAST", "INJURY")`: restored exactly, off at the bell / run end, gone with a respawn or leave. No banner. R6: skipped quietly. Switch: `Config.OUTFITS.INJURY` (`ENABLED`, `ON = { big, drag }`, `UP_WAIT`). Log: `bodies.injuryLog`. Also a dev-panel costume row (it is in `F6_COSTUMES`) |
| 117775991629010 | Money Flex Y2K Dollar Cash Black Leather Shorts | 66 layered Shorts | `NPC_BeltIntern` (THE MONEY BELT's carrier), over bare legs (`BELT_LOOK.LEGS = "skin"`); her tie shirt stays |
| 70444946854077 | Money Stacks Pile | 47 Waist | `NPC_BeltIntern`, round her waist. It sat where the mummy wrap's hip stack went, so `StuntsFlex _mummify` leaves the LowerTorso stack off whenever the rig wears a Waist accessory (attribute `BLT_HipStackOff`); the ten stacks go on the chest, back, thighs and arms. Also a Wardrobe item, below |
| 133629496141460 | Money Spread | 67 layered Jacket | Wardrobe cosmetic `MONEY_SPREAD`, "The Money Spread", 7,000 Cash, slot `outfit` (worn instead of a suit) |
| 137824447866948 | Black Polo Shirt | 65 layered Shirt | Wardrobe cosmetic `BLACK_POLO`, "The Black Polo", 3,000 Cash, slot `outfit` (worn instead of a suit) |
| 70444946854077 | Money Stacks Pile | 47 Waist | Wardrobe cosmetic `MONEY_PILE`, "The Money Stacks", 5,000 Cash, new slot `waist` ("ROUND YOUR WAIST", worn with a suit) |

**The Wardrobe's MARKET lane** (`Services/Wardrobe.luau`, `fetchMarket` /
`_loadMarket`): a Cash cosmetic with `asset` (+ `accessoryType`, `layered`)
is a Marketplace accessory. Its Accessory is fetched once in the background
(a HumanoidDescription with just that item, built into a throwaway R15 rig;
InsertService as the fallback), cached, and worn like every other WORN
template (cloned, tagged `BSWardrobe`, `AddAccessory`, torn down by
`clearWorn`, snapshotted by Pranks' costumes). Layered items are skipped on
R6 bodies. `wardrobe.marketState[id]` = loading / ok / failed; a failure
warns loudly. Owner-only by construction (`Save:equippedOf`). Shop HOW rows:
`HOW_TO_USE.ITEM.<id>` and `HOW_TO_USE.SLOT.waist`.

Lune: `tools/outfits_check.luau`, `tools/howtouse_check.luau` (now also reads
HOW rows added by assignment). Studio: Outfits ("five new items...",
"wardrobe: ..."), Bodies ("a BIG liquidation puts the arm cast on..."),
StuntsFlex (the money belt test: no hip stack under the pile), ShopHelp
("the Money Spread, the Black Polo and the Money Stacks...").
