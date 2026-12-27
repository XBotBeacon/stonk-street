# What pictures and ids the game still needs (2026-10-07)

Drop pictures in `assets/icons/` named exactly as below (PNG, square, 512×512
is plenty; transparent background for item art). Send ids in chat. Anything
you already have from my Roblox dice card game that fits (a cash stack, a basket, a gift,
a lock) is welcome — the new shop is colourful, so the old "navy background,
gold rim" rule in IMAGE_STYLE_GUIDE.md no longer has to hold; bright and
chunky like your other game is fine. No text inside the pictures (the game
prints names and prices).

## 1. UI icons (most useful first — you probably have these)

| File | Where it shows |
|---|---|
| `ICON_CASH.png` | a stack of bills: every Cash price, the wallet, Cash buy buttons |
| `ICON_ROBUX.png` | optional — Roblox's white hexagon is already used; send yours only if you prefer it |
| `ICON_SHOP.png` | the SHOP tab / header (your basket style) |
| `ICON_CAREER.png` | the CAREER tab (a briefcase or ID badge) |
| `ICON_LEADERBOARD.png` | the LEADERBOARD tab (trophy / podium) |
| `ICON_PLAY.png` | PLAY / START RUN |
| `ICON_SETTINGS.png` | settings |
| `ICON_CLOSE.png` | the X close button (your red X) |
| `ICON_GIFT.png` | gifting / the starter pack |
| `ICON_LOCK.png` | locked career rewards and items |
| `ICON_CHECK.png` | owned / claimed |
| `ICON_STREAK.png` | the daily streak (a flame) |
| `ICON_QUOTA.png` | the quota (a target) |
| `ICON_HEAT.png` | Heat (a siren / police light) |
| `ICON_BANK.png` | the shared bank (a vault) |
| Shop tab icons: `TAB_PASSES.png`, `TAB_WEAR.png`, `TAB_DESK.png`, `TAB_STUNTS.png` | the shop's tab bar |

## 2. Item pictures (shop + career cards) — `<ID>.png`

Held: `MONEY_GUN` `CIGAR` `CHAMPAGNE` `BIG_CHEQUE` `BRICK_PHONE`
Suits: `SUIT_NAVY` `SUIT_CREAM`
Worn / wrist / neck / nameplate: `SHADES` `WATCH` `SUSPENDERS` `SLICKBACK`
`THE_WATCH` `THE_ICE` `NAMEPLATE_GOLD` `NAMEPLATE_BRASS`
Desk: `FERN` `WATCH_TRAY` `TROPHY` `GOLD_KEYBOARD` `DESK_BULL` `SECOND_PHONE`
Behind you: `OWN_HUMIDOR` `OWN_ICE_BUCKET` `AWARD_WALL` `MODEL_YACHT`
Beside the desk: `SUPERCAR` `PUTTING_GREEN` `SAFE`
Once a day (stunts): `CONFETTI_CANNON` `ENTOURAGE` `LOBSTER_LUNCH`
`PA_ANNOUNCEMENT` `SCREENSHOT` `JET_SET` `RENTAL` `BOXES` `COURSE` `FOLLOWERS`
`PARTY` `THE_EDIT` `GLOW_UP` `SNAP` `MONEY_BELT` `THE_PUMP` `THE_BURN`
Loadouts: `LOADOUT_1` `LOADOUT_2` `LOADOUT_3`
Group reward: `GROUP_LANYARD`

**Not needed** (the game uses Roblox's catalog picture): Money Spread, Money
Stacks, Black Polo, the Wardrobe pass suits that are Marketplace items, the
arm cast, the police set.

## 3. Robux passes and products — picture + the id once you create it

Create these on the Creator Dashboard at these prices (docs/notes/MONETIZATION_SETUP.md
§0), upload the picture as its icon, then send me the id:

| SKU | Name | Price | Kind | Picture |
|---|---|---|---|---|
| PASS_FLOOR_BOSS | The Floor Boss | 99 | pass | `PASS_FLOOR_BOSS.png` |
| PASS_WARDROBE | The Wardrobe | 79 | pass | `PASS_WARDROBE.png` |
| PASS_GOLD_FLEX | Gold Flex Kit | 49 | pass | `PASS_GOLD_FLEX.png` |
| PASS_CHANT | The Chant | 35 | pass | `PASS_CHANT.png` |
| PASS_LOADOUT | Three Loadout Slots | 25 | pass | `PASS_LOADOUT.png` |
| PASS_DESK_MOVES | The Desk Moves | 25 | pass | `PASS_DESK_MOVES.png` |
| BUNDLE_SIGNING_BONUS | The Signing Bonus | 49 | pass | `BUNDLE_SIGNING_BONUS.png` |
| BUNDLE_EXECUTIVE | The Executive Package | 179 | pass | `BUNDLE_EXECUTIVE.png` |
| PROD_SNACK | A Snack From The Machine | 5 | product | `PROD_SNACK.png` |
| PROD_BELL | Ring The Bell | 10 | product | `PROD_BELL.png` |
| PROD_ROUND | A Round For The Floor | 15 | product | `PROD_ROUND.png` |
| PROD_RAIN | Make It Rain | 25 | product | `PROD_RAIN.png` |
| PROD_BAND | The Band | 39 | product | `PROD_BAND.png` |

## 4. Badges (13) — picture + the badge id

`BADGE_WELCOME` (First Day of Work) · `BADGE_FIRST_DAY` (Made Quota) ·
`BADGE_SEVEN_QUOTAS` (A Full Week) · `BADGE_LIQUIDATED` (Margin of Error) ·
`BADGE_ARRESTED` (Assisting With Enquiries) · `BADGE_LEAVING_DO` (The Leaving
Do) · `BADGE_HUNDRED_X` (Times One Hundred) · `BADGE_GG_EZ` (Somebody Said It) ·
`BADGE_MET_VERA` (It's Me) · `BADGE_BOSS_DEFEATED` (Margin Call Defeated) ·
`BADGE_BULL_RUB` (For Luck) · `BADGE_STREAK_7` (Seven Mornings) ·
`BADGE_RANK_VP` (Vice President). Steps: docs/notes/BADGES_SETUP.md.

## 5. Career rank emblems (7) — `RANK_<id>.png`

`RANK_INTERN` `RANK_ANALYST` `RANK_ASSOCIATE` `RANK_VP` `RANK_DIRECTOR`
`RANK_MD` `RANK_PARTNER` — a medal/emblem that gets fancier each rank; shown on
the staff badge and the reward strip.

## 6. Store page

`GAME_ICON.png` (512×512) and up to 6 thumbnails `THUMB_*.png` (1920×1080);
ideas in IMAGE_STYLE_GUIDE.md §3.13–3.14.

## 7. Sound ids

| What | Where | Status |
|---|---|---|
| A slow clap | THE DESK MOVES slow clap (`CLAP_ID`) | missing |
| A bell | RING THE BELL (now the "ding" placeholder) | missing |
| Boss-fight music (optional) | the MARGIN CALL boss bar | missing |
| Thunder | THE SNAP's storm | silent |
| A sad air hiss | THE PUMP deflating | silent |
| Elevator music | THE ELEVATOR | uploaded id 127318813311835 never loads — re-upload |
| Keyboard typing | the terminal / faceplate | uploaded id 72465535925123 never loads — re-upload |
| Shop buy sound (optional) | buying in the shop | uses CLICK now |

Also tell me what these existing clips are for: "ding", "censored-name"
(95095657357688), "pvz-newspaper".

## 8. Not pictures or ids, but still yours

- **File → Save to Roblox** (Edit mode, not Publish) after the imports.
- One look in Studio with the window focused: the ring prompt popping up,
  the desk slump, the shop and the CAREER tab.
- The shop's own buy sound: on hold until you send one (it plays the click now;
  the "applepay" clip is the fallback idea).
