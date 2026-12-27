# Art we can reuse from my Roblox dice card game (2026-10-07)

Source: `C:\Users\you\Desktop\my Roblox dice card game\images\` (read only, nothing
there was changed). Needs come from `docs/notes/ASSETS_NEEDED.md`. Dice, the spin
wheel, anime characters, pets and eggs were skipped on purpose: dice and wheels
are banned here, and the rest has nothing to do with an office.

## Can the old ids be used here?

Both games belong to the same group, **Beacon Productions (OWNER_GROUP_ID)**. An image
the group uploaded will load in both. An image uploaded from Andrew's own
account (the owner) loads in **neither** game. My Roblox dice card game's code says so
itself (`PetEggShopController.luau`, `LockBadge.luau`, `PetConfig.luau` §egg art).
So for every id below, the first test is simple: drop it into an ImageLabel in
Studio. If it shows up, keep it. If it's blank, upload the PNG again through
Asset Manager under the group.

Copies of the good matches are in `assets/icons/from_spin/`, already renamed
for this game.

## Matches

| STONK STREET need | my Roblox dice card game file | Uploaded id (from my Roblox dice card game code/docs) | Fit | Note |
|---|---|---|---|---|
| `ICON_CHECK` | `images/check.png` | `104047110829572` probably (`CHECK_ICON`, BackpackController) | **good** | Glossy green round button with a white tick. Transparent background. **Copied.** |
| `ICON_GIFT` | `images/presentForCode.png` | maybe `75024253925169` (the Codes icon; not confirmed to be this file) | **good** | Red box with a green bow and gold trim, no text. A bit Christmassy, but it reads instantly as a gift. **Copied.** |
| `TAB_PASSES` (or `PASS_FLOOR_BOSS`) | `images/gamepasses/ChatGPT Image Sep 8, 2026, 07_05_29 PM.png` | none found | **good** | Chunky gold ticket with a star, no text. Gold suits the brand. **Copied as TAB_PASSES.png.** |
| `THE_ICE` | `images/threeGems.png` | `121238950038621` (threeGems, HANDOFF.md) | **good (stand-in)** | Three blue diamonds read as "ice". There's no chain, but it works as a card icon. **Copied.** |
| `ICON_CASH` | none clean; closest is `images/gamepasses/new/money2x-removebg-preview.png` | **`129463261909582`**, the dice game's own `CASH_ICON` (a "locked design decision", ENGAGEMENT_PLAN.md) | good if the id loads | The id is the fastest route: it's the stack-of-bills icon used in 15+ places there. The local PNGs all carry "2x" or "$10K" text, or a clock. A clean bill stack with a gold "$" band does exist on the sheet `gamepasses/ChatGPT Image Sep 16, 2026, 05_34_34 PM - Copy (2).png` (top left), but it sits on a dark glow and would need cutting out. |
| `PROD_RAIN` / `BUNDLE_SIGNING_BONUS` | `images/gamepasses/money2x.png` / `new/money2x-removebg-preview.png` | `84673822359352` (2X Cash pass) | needs edit | A big green bill stack with gold coins. The "2x" lettering has to come off (no text in pictures). |
| `BUNDLE_SIGNING_BONUS` (alt) | `images/gamepasses/cashPouch.png` | none found | needs edit | A money sack overflowing with bills, with a "$" on it. The green clock badge has to come off. |
| `ICON_BANK` / `BUNDLE_EXECUTIVE` | `images/gamepasses/studio/ChatGPT Image Sep 3, 2026, 03_28_22 PM - Copy (4).png` | none found | needs edit | A treasure chest packed with cash on a blue disc. The "$100M" pill has to go. A chest, not a vault, but close. |
| `ICON_CASH` (alt bill stack) | `images/gamepasses/studio/ChatGPT Image Sep 3, 2026, 03_28_22 PM.png` (and its Copy 1–3) | none found | needs edit | A banded bill stack on a blue disc with a "$10K" pill. The copies are the same set at other amounts. |
| `PASS_GOLD_FLEX` / `RANK_PARTNER` | `images/gamepasses/vip.png`, `new/vip-removebg-v2.png` | `76017257920832` (VIP pass icon) | needs edit | A gold crown with a pink gem. Strong art, but "VIP" is printed under it. |
| `THE_SNAP` (storm stunt) | `images/mutationEvent.png` | maybe `127202557507844` ("Start A Global Event") | needs recolour | A gold lightning bolt over a fire/ice/space swirl. Too cosmic as it stands. Usable if the swirl goes storm-grey. |
| `BADGE_*` silver tier | `images/gamepasses/ChatGPT Image Sep 8, 2026, 07_05_26 PM.png` | none found | needs recolour | The silver twin of the gold ticket. Could be a lower-tier badge or rank base. |
| `ICON_CAREER` | `images/backpack.png` | none found | no (inspiration only) | A brown leather backpack with a gold buckle. Right style and colours, wrong object (need a briefcase). |
| `PASS_*` icon layout | `images/gamepasses/studio/*` (blue sunburst disc + item + pill) | various | inspiration | This blue-disc-with-rays sticker format works well for STONK STREET pass icons in navy. |

**Skipped:** `images/machines/*` (3D mutation/fuse machines, renders and FBX
files), `dailyWheelFace.png` (a wheel, banned), every `*Roll*`/dice pass,
`megaStarter`/`starter` (dice and a cat), the lucky/hatch/paw eggs, the
mutation shards, `speed.png`, the `feedback-trello-*` screenshots, and the
characters, pets and dice folders.

## Still missing (nothing in my Roblox dice card game fits)

- UI: `ICON_SHOP` (no basket image in the folder; the basket was probably
  built in Studio, not saved as a PNG), `ICON_CLOSE` (no red X PNG either),
  `ICON_LOCK` (the old lock/heart was a personal upload that never loaded),
  `ICON_LEADERBOARD` (trophy), `ICON_PLAY`, `ICON_SETTINGS`, `ICON_STREAK`
  (flame), `ICON_QUOTA` (target), `ICON_HEAT` (siren), `ICON_CAREER`
  (briefcase), `ICON_ROBUX`, and `TAB_WEAR`, `TAB_DESK`, `TAB_STUNTS`.
- Every item picture: money gun, cigar, champagne, cheque, brick phone,
  suits, shades, watch, suspenders, nameplates, fern, trophy, gold keyboard,
  desk bull, humidor, ice bucket, award wall, yacht, supercar, putting green,
  safe, every stunt (confetti cannon, party, lobster, ...), the loadouts, the
  group lanyard.
- Pass and product icons other than the cash ones above: Floor Boss,
  Wardrobe, Chant, Loadout, Desk Moves, Snack, Bell, Round, Band.
- All 13 badges, all 7 rank emblems, the game icon and the thumbnails.

## Uploaded to the group and wired (2026-10-07)

| File | Decal id | Image id | Wired as |
|---|---|---|---|
| ICON_CHECK.png | 88329883825876 | 101806551099675 | Config.UI_ICONS.CHECK |
| ICON_GIFT.png | 94040723716755 | 125314868045737 | Config.UI_ICONS.GIFT |
| TAB_PASSES.png | 138912640830802 | 122361487948049 | Config.UI_ICONS.TAB_PASSES |
| THE_ICE.png | 124090967713453 | 98889821795715 | Config.ITEM_ART.THE_ICE |

The dice game's cash icon 129463261909582 belongs to the user account, not the group:
it will not load here — re-upload it under the group and send the id.
