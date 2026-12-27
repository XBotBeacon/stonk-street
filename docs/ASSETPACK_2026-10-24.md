# Asset pack integrated — 2026-10-24

Her art pack (`Stonk_Street_Asset_Pack`, the download was truncated) is now in the game: 10 shop icons and the 7 tie rank emblems. All of it is in Studio only (not saved, not published). She reviews it and swaps anything that looks bad.

## 1. What went in

### Shop icons (`assets/icons/robux/<SKU>.png`, 512x512)
- Pick per SKU: the approved file first, else the pending one. FLOOR_BOSS and EXECUTIVE use the approved file, not the v2.
- Export: transparent outside the disc, alpha 253 inside raised to 255 (opaque), and a high-quality premultiplied Lanczos downscale. Every disc is centred and spans 94% of the canvas (481–482 px), which leaves a 3% crop-safe margin.
- Contact sheet (navy and white, at 200/64/40/28 px): `docs/mockups/assetpack/shop_icons.png`.
- **These 512 PNGs are the files to use as the icons when she creates each pass and product on the Creator Dashboard.**

| SKU | Source | Status | Image id | Decal id |
|---|---|---|---|---|
| PASS_FLOOR_BOSS | approved/shop | approved | 126538657290888 | 96095520897779 |
| PROD_BELL | approved/shop | approved | 136946067724488 | 85682022414226 |
| BUNDLE_EXECUTIVE | approved/shop | approved | 74447555868882 | 77904663038350 |
| BUNDLE_SIGNING_BONUS | pending_review/shop | **pending** | 107387100251326 | 78637794631809 |
| PASS_CHANT | pending_review/shop | **pending** | 79112955448374 | 89999188156172 |
| PASS_DESK_MOVES | pending_review/shop | **pending** | 73634707359384 | 97111558639980 |
| PASS_GOLD_FLEX | pending_review/shop | **pending** | 126770416423252 | 70533907495366 |
| PASS_LOADOUT | pending_review/shop | **pending** | 131604088893107 | 78322140963131 |
| PASS_WARDROBE | alternates/PASS_WARDROBE_v2 (the first one was cut off) | **pending** | 84939922167787 | 133982501170106 |
| PROD_RAIN | alternates/PROD_RAIN_v2 (the first one was cut off) | **pending** | 103944534125481 | 138520196250477 |

### Rank emblems (`assets/icons/ranks/RANK_<ID>.png` 256 final, `assets/icons/ranks/512/RANK_<ID>.png` 512 working)
- Split from `approved/ranks/RANKS_TIE_APPROVED_SHEET.png` (left to right: Intern … Partner).
- How the background was removed:
  - the navy (9, 29, 55) was sampled from the border;
  - the open background was flooded from the sheet's edge (colour distance < 8), then grown 6 px into near-navy fringe (< 16) and majority-smoothed;
  - in a 3 px edge band, alpha was solved by projecting each pixel between the navy and the nearest solid colour, with the colour unmixed. Result: no navy halo on white, red or black.
- **Enclosed navy pockets are kept:** the suit lining between the lapels (Analyst to Director) and behind the Partner laurels. Keying them left ragged holes, so they stay as part of the emblem. On a light backdrop they show as dark lining.
- Each emblem is centred and fitted to 88% of its square (each fills its own square, so Intern is as big as Partner). The 512 working copies are upscaled from about 170–410 px source crops.
- Readability sheet (24/32/40/48/128 px on navy and on white): `docs/mockups/assetpack/ranks.png`. Colour (charcoal, silver, bronze, gold) and outline tell the tiers apart down to 24 px. Intern's cream tie fades on pure white, but the game's backdrops are navy.
- **As approved:** STATUS.md notes extra stacked shapes above the upper-rank tie knots (Director, MD, Partner). The art was left as she approved it.

| Rank | Image id | Decal id |
|---|---|---|
| INTERN | 91048180139584 | 110493674506679 |
| ANALYST | 89568842000107 | 119503399083545 |
| ASSOCIATE | 131415870399055 | 127388088814424 |
| VP | 130933414708020 | 117232780212610 |
| DIRECTOR | 73688656217881 | 80868519960172 |
| MD | 78081940184540 | 120493361283393 |
| PARTNER | 77157740690356 | 112432350849352 |

### Uploads
- All 17 were uploaded under the group (OWNER_GROUP_ID) with `tools/roblox_assets.py upload`; `check` ran first.
- `assets/uploaded.json` has the decal id (`assetId`) and the IMAGE id (`imageId`), resolved in Studio with `InsertService:LoadAsset(decal)` → `Decal.Texture`.
- Open Cloud reports every decal as moderation **Approved**, and the thumbnail API answers **Completed** for every image id.

## 2. Where it is wired

- **Config:** `src/shared/ConfigLate2.luau`, the `ASSET PACK (2026-10-24)` block before the final `end`:
  - `Config.ROBUX_ART` (sku → image), copied into `Config.ITEM_ART`. The `ITEM_ART_ALIAS` entries for those SKUs are cleared, because the alias is resolved before the image lookup (PASS_WARDROBE → SUIT_LAME, PASS_GOLD_FLEX → MONEY_GUN, BUNDLE_SIGNING_BONUS → SUIT_NAVY, BUNDLE_EXECUTIVE → PASS_FLOOR_BOSS).
  - `Config.RANK_EMBLEMS` (rank id → image).
  - `Config.rankEmblem(idOrName)`.
  - `Config.MENU_V8.RANK_MEDALS = RANK_EMBLEMS`.
- **Shop (every Robux card, the PASSES tab, the starter-deal featured card, the bundle contents tiles):** this needs no code. `UI/ItemArt` puts an IMAGE first, so every card using that SKU shows the icon (Fit, inside the existing art box). PROD_SNACK, PROD_ROUND and PROD_BAND have no image, so they keep their 3D photo or alias as before.
  - Fix: `client/UI/ShopKit.luau` `placeholderArt` `fitInitials`. A resize re-showed the stand-in's initials ("BU") beside a real picture (measured on the featured Signing Bonus card). They now stay hidden once `BSItemArt` is set.
- **Title screen, THIS WEEK** (`client/UI/Menu.luau` `_buildFeature`, `_paintFeature`, new `_layoutFeaturePic`):
  - the BUNDLE_EXECUTIVE icon sits at the left, at 74% of the card height (70 px at 1393x841, 73 at 844x390);
  - the words move to x 100, and the title may shrink to a minimum of 18 to stay whole;
  - a card under 460 logical px wide (667x375) keeps the old words-only layout.
- **Menu career pill (HOME, TODAY row):** existing code (`MenuRetention` `RANK_MEDALS`). The medal slot (24 logical, 26.6 px at 1393x841) now shows the emblem, and the pill widens by 22 as designed.
- **CAREER staff ID badge** (`client/UI/MenuCareer.luau`): the emblem leads the words inside the navy rank pill (31 px at 1393x841; a 6 px gap; the pill still hugs its contents and measures 157 px wide with the text inside).
- **CAREER reward strip:** each rank's card has its emblem pinned at the plate's top-left (30% of the card width, about 30 px at 1393x841). It fades to 0.45 while that rank is locked, like the card.
- **Worn nameplate** (`server/Services/Wardrobe.luau`, the S2 rank engraving): the emblem sits in the margin left of the engraved rank line.
  - It is square on the plate (the plate gui is PixelsPerStud 64): about 0.16 studs, measured at 10x10 of the 166x33 gui, with the rank text centred to its right.
  - The lanyard card's engraving is unchanged (text only).
- The layouts are otherwise identical.

## 3. Verification (Studio, Play, measured)
- Synced with `tools/syncserve.py` (8777) and the `tools/resync.luau` body. Rojo was not syncing.
- **Studio was not drawing for this whole session** (RenderStepped 0/s, Heartbeat 60/s; the viewport frame frozen even when brought to the front). So:
  - `ContentProvider:PreloadAsync` never called back, even for a known-good old id (`ICON_CHECK`);
  - `IsLoaded` stayed false everywhere;
  - load is therefore confirmed off-Studio instead (Approved + thumbnail Completed for every id).
  - **She should glance at the shop and CAREER in Studio, or live, once.**
- GuiDump + `tools/guirender.py` (the 17 new ids are now in its IMAGES table, so it draws them):
  - `docs/mockups/assetpack/title_1393x841.png`, `title_844x390.png`;
  - `shop_robux_1393x841.png`, `shop_robux_844x390.png`;
  - `career_1393x841.png`, `career_844x390.png`;
  - dumps in `docs/mockups/_dumps/ap_*.json`.
  - The renders use web stand-in fonts (wider than Builder Sans), so a few labels look cut in the PNGs. Studio's own `TextFits` is true for the THIS WEEK title at 1393 and 844.
- Measured: every Robux ItemPic is 115x115 at 1393x841, transparency 0, with no stand-in sibling showing.
- Suites (one Play session): **Config 13/13, ShopHelp 6/6, Purchases 15/15, Retention 14/14, Monetization 14/14, UiCorners 11/11, Tester 10/10, CardArt 2/2**. 0 failed, 0 skipped. UiCorners took about 6 minutes with Studio not drawing, but passed.

## 4. Still missing
- **Shop images:** PROD_SNACK and PROD_ROUND (cut off by the truncated download), and PROD_BAND (rejected; remake). They keep their 3D photos.
- **The 13 badges** (deferred), **the game icon**, **the thumbnails** (up to 6), **the sounds** (11), and the optional UI icons.
- **Robux ids:** the passes and products still have no ids (`Purchases: on sale []`).

## 5. Her review list
1. **Pending icons, now live in the shop:** BUNDLE_SIGNING_BONUS, PASS_CHANT, PASS_DESK_MOVES, PASS_GOLD_FLEX (STATUS notes more than five notes), PASS_LOADOUT, PASS_WARDROBE (the v2), PROD_RAIN (the v2). Approve each, or say swap.
2. **Alternates available** (not used): PASS_FLOOR_BOSS_v2 (has the stanchion the brief asked for), BUNDLE_EXECUTIVE_v2, BUNDLE_SIGNING_BONUS_v2. Swapping one means one re-export, one upload and one id in `Config.ROBUX_ART`.
3. **Rank emblems:**
   - the kept navy lining (Partner laurel pockets) on light backgrounds;
   - the stacked shapes above the Director/MD/Partner knots;
   - whether every emblem should fill its square, or Intern should stay smaller.
4. **Placement taste:**
   - the THIS WEEK icon at the left;
   - the emblem leading the CAREER pill;
   - the emblem in the reward cards' top-left corner;
   - the nameplate emblem in the left margin.
