# Asset audit, 2026-10-15

I checked the saved place in Studio (Edit, read-only), then ran one Play session: every asset id, a solo BROKER run, the full test suite and spot checks of the props fixed on 10-14 and 10-15 (those were "code only, not run" until today). I changed nothing in the place and uploaded nothing. I made no code changes, because I found no wrong mesh names, no fallbacks caused by bugs and no stale duplicate ids.

## All good
- **Libraries:** PropLibrary has 162 models, Props_Drinks has 9 and SetPieces has 4 (the NPC rigs are added at runtime).
- **Names the code looks up:** I checked about 550 names used in `PropMesh.clone/attach/has/template`, `findImported`, `_eventProp`, `_dress`, `_libProp`, the `FindFirstChild` lookups, `ITEM_ART_MODEL` and HeadFit against the place. Every library model the code asks for exists. The one exception is `CHM_Champagne`, which is expected: the bottle falls back to `Props_Drinks.DRK_Bottle_3` on purpose. The other "missing" names are parts the code builds itself.
- **Imports from HANDOFF §6b, §6c, §6d and §6f:** all present.
  - Watches and their displays: WCH_ObnoxiousWatch, WCH_TheWatch (with WCH_TheGasket), WRD_WATCH_DISPLAY and WRD_THE_WATCH_DISPLAY.
  - 13 ART_* card models, including ART_THE_BURN, ART_MONEY_PILE, ART_LOBSTER_LUNCH, ART_SNAP and ART_SNAP_Top. ART_MONEY_BELT and ART_PASS_LOADOUT are absent on purpose: she turned them down on 10-11 (§6c) and nothing references them.
  - All 13 WRD_* desk props and 9 WRD_*_DISPLAY card models, SNK_Can, SNK_ChipsBag, SNK_Bar and SWF_Wayfarer.
  - Furnishings has CanCollide on 467 of 865 parts.
  - StarterGui.ScreenOrientation is LandscapeSensor.
- **Card art:** all 33 `ITEM_ART_MODEL` entries resolve, and 66 card photos are published. Every shop item has a real picture: 58 models, 4 catalogue thumbnails and 1 image.
- **Asset ids:** I collected 246 numeric ids from src/ and checked each one.
  - 26 referenced images load.
  - 63 of 66 sounds load.
  - 4 of 4 animations load.
  - 125 catalogue items load with InsertService (accessories, clothing, body parts and animation packs, including `SLICKBACK_HAIR_ID` 88628972815271).
  - 9 animation and body bundles resolve as bundles.
  - The rest are not assets: place, group and user ids, a build hash and number constants.
- **A real run:** a solo BROKER run plus the whole suite showed **0** `BSPlaceholder` parts in Workspace. I scanned every 3 s for about 37 min. Prop resolution reported "16 entries, 0 fell back to placeholders".
- **Fixes from 10-14 and 10-15, now seen in Play:**
  - The second monitor uses the CRT mesh on all 4 desks.
  - The bought snack wears SNK_ChipsBag or SNK_Bar.
  - The shredded document wears SNZ_PaperSheet, lying the right way.
  - The Money Gun (10 mesh parts), Brick Phone (12) and Big Cheque are meshes.
  - The corner desk has 6 Blender meshes, including the keyboard and the phone.
  - The Entourage shades are the wayfarer mesh. The thin arms are still bars by design: the mesh has no arms.
  - The EZ crown is the mesh on a normal head (see the placeholder list for wide heads).

## Missing from the place
Nothing that the code uses.

## Ids that don't load
| Id | Where | What | Why |
|---|---|---|---|
| 127318813311835 | ConfigLate.luau:459 `elevator-music` | lift ride music | "not approved for the requester". Already unwired; re-upload under the group |
| 72465535925123 | ConfigLate.luau:488 `typing` | the bear typing in FACEPLATE | same. Already unwired; re-upload under the group |
| 92520857791590 | ConfigLate.luau:526 `rihanna-rude-boy` | soundboard only | same. A commercial song: never wire it |
| 114110200543520 | ConfigLate.luau:1540 `HELD.CAESARS_BOX` | — | "not approved". Held, not wired: no effect |

Three ids appear only in comments: 89791724285590, 138489456992337 and 77432562433764. They are decal ids, not image ids, and nothing uses them. Two quarantined icons are also mentioned only in comments, and nothing loads them: the cigar 96502512520082 and the money gun 72549907391987.

## Placeholders players can still see
Updated 2026-10-17, after Blender batch 19 (docs/notes/BLENDER_BATCH19_2026-10-17.md; HANDOFF_2026-10-10 §22). Each item is still primitive Parts in a normal run. After each one: what would replace it.

**Worn**
- **EZ crown on wide or odd heads**, her avatar included: the outline-following Parts crown (MechanicsEmotes.luau:196, on purpose since 10-15). Replace with a crown mesh that can stretch to a non-oval head (Blender).

That is the whole list. Everything else from the 10-15 list is a mesh now, or was never a placeholder:
- **The Lobster Lunch waiter** was never a placeholder in a normal run. The waiter is NpcFactory's `NPC_Waiter` (a catalogue waiter shirt and trousers). The box waistcoat appeared only on the fallback path (`dressWaiter` dresses a SEC_Agent when NPC_Waiter is missing), and that path now wears `WST_Waistcoat`.
- **VERA's sign** was removed on 2026-10-04 (`MechanicsVera.luau:204-206`). The row was stale.

**Her uploads that SafeProps cannot recolour by name**
- `Props_Drinks.CGR_CigarBox` and `CHM_IceBucket` are anonymous MeshParts, so "chocolate humidor" and "cider bucket" may still look like the originals. These need her look in Studio, or new models. (Still open; not Parts, but the same kind of "not what the game says it is".)

**Flat on purpose (Parts are honest here)**
- THE TRUST FALL's X of floor tape (events round 2) and the Entourage shades' thin arms.

**No longer placeholders**
Blender batch 19 (2026-10-17, docs/notes/BLENDER_BATCH19_2026-10-17.md; HANDOFF_2026-10-10 §22): the Money Belt tape (MBT_Band / MBT_BandSq), the newspaper (NWP_Newspaper), THE COURSE's table, easel board and stools (CRS_MeshTable / CRS_MeshBoard / CRS_MeshStool), the Jet Set post (JET_MeshPost), the rental cover's ribbons (COV_MeshRibbon), the sprinkler head (SPR_MeshHead), the bathroom hazard tape (HZT_Tape), GERALD's nameplate (GNP_Nameplate), the cider's popped cap (SDC_Cap, a soda screw cap on purpose) and the fallback waiter's waistcoat (WST_Waistcoat). Each was measured in Play where the game uses it. The Parts stay as invisible fallbacks. The 13 new PropLibrary models (and the right-handed GLF_Putter) are **live only after she saves the place**.

Blender batch 17 (2026-10-16, docs/notes/BLENDER_BATCH_2026-10-16.md; HANDOFF_2026-10-10 §19) replaced the most visible rows above. All are meshes in Play now, with the Parts kept invisible as the fallback. They are imported in her open Studio only, so they are **live only after she saves the place** (and publishes, when the hold lifts):
- the suits (SUT_SuitFront for the four tie suits, SUT_ZipFront for the pyjamas and the velour), recoloured per suit;
- the suspenders (SPD_Suspenders), THE ICE (ICE_Chain) and the Company Lanyard (LAN_Lanyard, its name and rank still drawn on the card);
- the Gold and Brass Nameplates (NPL_Nameplate);
- the bell stand and its bell (BLS_Stand, BLS_Bell; the bell still swings);
- the Terrible Coffee mug (TCM_Mug), the gold balloon (BLN_Balloon) and the chimp's banana peels (PEL_Peel).

The chest pieces are fitted to the torso that is actually there (Wardrobe `fitChest`), so they sit on her avatar's chest as well as on the default R15.

Some rows in PLACEHOLDERS_2026-10-14 are now meshes in play:
- the Ted 2 bear and the white-out bottle;
- the raccoon;
- the mango table;
- the leaving-do table and cake;
- the firefighter helmet;
- the Burn firefighter's coat (10-15, checked in Play): he is the fire drill's FIR_Firefighter in the catalogue suit 78731897442387, with no `FF_Coat`. The yellow Parts coat shows only if the drill's template is missing and the suit then fails to load on the borrowed rig (StuntsSpectacle.luau `wearFireSuit`);
- the chimp suit.

The Trousers boxers are a catalogue item (Heart boxers). Their Parts appear only if ApplyDescription fails.

## Waiting on the owner
- **Robux:** 13 pass and product ids are 0. Passes and bundles are in Config.luau:1782-1808 and ConfigLate.luau:1048-1053; products are in Config.luau:1815-1820 and ConfigLate.luau:1061-1069.
- **Badges:** 13 badge ids are 0 (ConfigLate.luau:915-939). The rank emblems and badge pictures have no images yet.
- **Silent sound slots (id 0):**
  - the storm's thunder and hiss (ConfigLate.luau:233, :256);
  - the chant's thump, drum, hum and bell (ConfigLate.luau:327-330);
  - VERA's song (ConfigLate.luau:367);
  - BOSS_MUSIC and BGM (ConfigLate.luau:529-530);
  - the hoop's swish, clank, bounce, perfect and board (Config.luau:1061, ConfigLate.luau:2339-2342).
- **To re-upload under the group:** the elevator music and the typing clip.

## Test results
- **Full suite** in one Play session: **447 passed, 0 failed, 0 skipped**, in 2223.5 s (37 min). The order-sensitive Spectacle "bell while RUNNING" and Memes easel tests both passed this time.
- **Console:** no script errors and no warnings repeated every frame on the server or the client. Every warning came from a test faking a failure: save 502s, locks, fuzzing, a missing officer and the ghost.
- **Studio-only notes:**
  - The loading screen preload stopped at 507 of 512 because Play does not render while Studio is in the background.
  - "EditableImage is not accessible" came from my own image check, not from the game.
